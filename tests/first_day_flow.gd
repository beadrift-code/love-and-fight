extends Node

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FIRST DAY: " + message)


func _ready() -> void:
	await get_tree().process_frame
	var campaign := OS.get_environment("LAF_CAMPAIGN_DIR")
	SaveSystem.save_path = "user://first_day_%d.json" % OS.get_process_id() if campaign.is_empty() else campaign.path_join("campaign.json")
	var path := SaveSystem.save_path
	if not campaign.is_empty(): seed(460541)
	GameState.reset_new_game()
	var legacy := GameState.to_save_dict()
	FirstDay.start()
	GameState.load_save_dict(legacy)
	check(FirstDay.stage() == "" and GameState.backpack.count_def("mod_brass_shroud") == 0,"legacy save")
	GameState.day = 2
	var old_home := preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(old_home)
	check(old_home._steward != null and not old_home.story_modal.visible,"legacy steward without scripted handover")
	old_home.player.position.x = 102*16
	for i in 2: await get_tree().process_frame
	check(not old_home._steward.flip_h,"steward turns to face the player")
	GameState.day = 30
	check("今日缴税" in EstateSteward.ledger(false).text,"tax day")
	GameState.business.merge({"arrears":800,"deadline":35},true)
	GameState.day = 34
	var grace := EstateSteward.ledger(false)
	check("宽限至第 35 天" in grace.text and GameState.format_money(800) in grace.text,"grace period")
	GameState.day = 36
	check("已逾期" in EstateSteward.ledger(false).text,"overdue debt")
	GameState.load_save_dict(legacy)
	old_home.queue_free()
	await get_tree().process_frame
	var tree := get_tree()
	reparent(tree.root)
	tree.change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await tree.scene_changed
	var menu := tree.current_scene
	check(Loc.t(menu._first.text) == Loc.t("新的领地"),"fresh menu")
	menu._first.pressed.emit()
	await tree.scene_changed
	var home := tree.current_scene as HomesteadScene
	check(FirstDay.stage()=="briefing","new campaign from menu")
	await tree.process_frame
	if home.prologue_cinematic.visible: home.prologue_cinematic._finish_immediately()
	var opening := home.story_modal
	check(opening.visible and not home._girl_ai.has("vivian"),"briefing precedes rescue")
	check(opening._steps.size()==3,"Open directly on a three-line conversation")
	var lines := ["领主大人，薇薇安小姐下矿三天了，还没回来……","我会去看看。","领主大人，请带上这套装备吧，矿下太危险了。"]
	for turn in 3:
		var speaker := "领主" if turn==1 else "巴林 · 老铁匠"
		check(Loc.t(opening._speaker_lbl.text)==Loc.t(speaker) and Loc.t(opening._body_lbl.text)==Loc.t(lines[turn]),"Opening line %d"%turn)
		check(opening._portrait_rect.is_visible_in_tree() and opening._portrait_rect.flip_h==(turn==1),"Portrait faces speaker %d"%turn)
		check(not home.inv_modal.visible and FirstDay.stage()=="briefing","No early handoff")
		await capture(["briefing","reply","offer"][turn])
		opening._next_btn.pressed.emit()
	check(not opening.visible and GameState.backpack.count_def("mod_brass_shroud")==1,"Handoff exactly once")
	await capture("first_pack")
	check(home.inv_modal.visible and FirstDay.stage() == "rescue","briefing opens inventory")
	check(home.inv_modal._gift and not home.inv_modal._stash_box.visible,"Only the gift handoff hides the warehouse")
	check(home.inv_modal._bp_view.selected_item().def_id=="mod_brass_shroud","Controller starts on gift")
	check(home.inv_modal._socket_widgets[0].guided,"Matching destination highlighted")
	check(not home.inv_modal._pack.get_global_rect().intersects(home.inv_modal._equipment.get_global_rect()),"Tutorial panels do not overlap")
	check(home.inv_modal._weapon_page.visible,"primary details")
	await capture("gear")
	var pack: LootContentsView = home.inv_modal._bp_view
	var part: ItemInstance = GameState.backpack.items.back()
	var cell := Vector2i(part.gx,part.gy)
	pack._handle_left_click(cell.x,cell.y)
	var socket: WeaponSocketSlot = home.inv_modal._socket_widgets[0]
	socket.drop_held_item()
	check(socket.item != null and socket.item.uid==part.uid and "55%" in socket.get_meta("effect").text and not "55%" in home.inv_modal._weapon_notice.text and not socket.guided,"drag fitting")
	await capture("fitted")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	socket._gui_input(press)
	pack._handle_left_click(cell.x,cell.y)
	check(GameState.backpack.get_by_uid(part.uid)!=null and socket.item==null,"drag back")
	pack._quick_transfer_at(cell.x,cell.y)
	check(GameState.backpack.get_by_uid(part.uid)!=null and GameState.backpack.count_def(part.def_id)==1 and GameState.stash.get_by_uid(part.uid)==null,"No transfer into hidden warehouse")
	pack.grab_focus()
	for down in [true,false]:
		var accept := InputEventAction.new()
		accept.action = "ui_accept"
		accept.pressed = down
		pack._gui_input(accept)
	check(socket.item!=null and socket.item.uid==part.uid,"Confirm on selected gift fits the same part")
	socket._gui_input(press)
	pack._handle_left_click(cell.x,cell.y)
	home.inv_modal._close_weapon_page()
	check(home.inv_modal._stash_box.visible and not pack.quick_transfer_override.is_valid(),"Back restores full inventory")
	home.inv_modal.close_modal()
	home.inv_modal.open_modal(true)
	check(not home.inv_modal._gift and home.inv_modal._stash_box.visible and home.inv_modal._equipment_overview.visible,"Tab stays in full mode")
	home.inv_modal.close_modal()
	home._update_guide_target()
	home.guide_tracker._rebuild_list()
	await capture("home")
	check(SaveSystem.load_game() and GameState.backpack.count_def("mod_brass_shroud")==1,"kit persists once")
	var walk := DisplayServer.get_name()=="headless"
	if walk:
		GameState.dismiss_guide()
		await walk_east(home.player,home.STREET.SHAFT_X * TileWorld.TILE_SIZE)
		check(home._nearest_hotspot.get("kind")=="raid_elevator","walk from house to shaft")
		home._activate_hotspot(home._nearest_hotspot)
	else:
		home._activate_hotspot({"kind":"raid_elevator"})
	check(not home.departure_modal.visible,"direct deployment")
	await tree.scene_changed
	var raid := tree.current_scene as AbyssRaidScene
	await tree.process_frame
	check(raid.cam.zoom == TileWorld.WORLD_ZOOM and raid.cam.zoom == Vector2.ONE * 0.5, "Rescue keeps normal exploration zoom")
	check(raid.chests.size()==1 and raid.extractions.size()==1,"station and gate")
	var enemies := tree.get_nodes_in_group("enemy")
	check(enemies.size()==1 and enemies[0] is CaveEnemy and enemies[0].kind=="slime","Single bridge encounter")
	if enemies.size()==1:
		var slime := enemies[0] as CaveEnemy
		check(not slime.can_split(),"No second wave while learning to secure the core")
		slime.take_damage(slime.max_hp*10,Vector2.ZERO)
		await tree.process_frame
		check(raid.kills_count==1 and tree.get_nodes_in_group("enemy").is_empty(),"Clear path after bridge combat")
	var gate: Dictionary = raid.extractions[0]
	var landing := raid.player.global_position
	raid.player.global_position = gate.pos
	raid._try_interact_in_raid()
	check(not gate.active and not raid._escort,"gate needs protected core")
	var station: Dictionary = raid.chests[0]
	check(station.title=="旧测站遗物箱" and GameState.safe_box.cols==2 and GameState.safe_box.rows==2,"distinct station and four personal slots")
	check(station.spr.texture == raid.ROSE_COFFER and station.spr.frame == 0,"closed rose coffer")
	if walk:
		check("旧测站遗物箱" in raid.hud.context_prompt or "旧测站遗物箱" in raid._interaction_hint(raid._nearby_interaction(gate.pos-Vector2(0,14)),1.),"Missing core points to the station")
		await hold_direction(KEY_A,123)
		print("BRIDGE | return west ",raid.player.position/16.0)
		check(raid.player.position.x <= station.pos.x+32,"Can walk back to the coffer without jumping")
		raid.player.global_position = landing
		raid.player.velocity = Vector2.ZERO
		await hold_direction(KEY_A,75)
		check(raid.player.is_on_floor() and raid.player.position.x>76*16 and raid.player.position.x<77*16,"West arch stops the player")
		check(not raid.tile_world.damage_tile(134,16,1000,4).broken,"Pick cannot open a hole under Vivian")
		raid.tile_world.explode_at(gate.pos,3.0)
		check(raid.tile_world.get_tile(134,16)==TileWorld.T_MOSS_COBBLE,"Explosion cannot undermine the gate")
		raid.player.global_position = Vector2(gate.pos.x,430*16)
		raid.player.velocity = Vector2(0,500)
		for i in 10: await tree.physics_frame
		check(absf(raid.player.position.y-gate.pos.y)<2 and raid.player.is_on_floor(),"Recover out-of-bounds feet on the bridge")
		raid.player.global_position = landing
		raid.player.velocity = Vector2.ZERO
		await walk_east(raid.player,station.pos.x)
	else:
		raid.player.global_position = station.pos
	raid._try_interact_in_raid()
	var core: ItemInstance = station.container.items[0]
	check(not core.searched and raid.loot_modal.visible,"unidentified core")
	check(station.spr.frame == 1,"open rose coffer")
	var uid := core.uid
	for i in 360:
		if core.searched: break
		await get_tree().process_frame
	check(core.searched,"search")
	await capture("vault")
	var modal: LootContainerModal = raid.loot_modal
	check(modal._box_view.guide_cells.has_point(Vector2i(core.gx,core.gy)) and modal._sb_view.guide_cells.has_area(),"Identified core and destination are both marked")
	for i in 4:
		GameState.safe_box.place_instance(ItemInstance.create("med_bandage"),i%2,i/2,false)
	check(modal._sb_view.highlight_core(core),"no space")
	GameState.safe_box.clear()
	check(not modal._sb_view.highlight_core(core),"space cleared")
	var was_muted := AudioManager.muted
	AudioManager.muted = false
	modal._box_view._handle_left_click(core.gx,core.gy)
	modal._sb_view._handle_left_click(0,0)
	check(AudioManager._last_play_ms.has("sfx_safe_lock"),"safe lock cue")
	AudioManager.muted = was_muted
	check(FirstDay.secured() and station.container.items.is_empty(),"drag into safe")
	check(not modal._box_view.guide_cells.has_area() and not modal._sb_view.guide_cells.has_area(),"Guidance clears after lock")
	await capture("secured")
	check(station.spr.frame == 2,"empty rose coffer")
	modal.close_modal()
	var dropped := GridInventory.new(6,4)
	var bag_pos := Vector2(1584,192)
	raid._spawn_loot_bag(bag_pos,dropped,"怪物遗物")
	check(GameState.safe_box.transfer_to(GameState.safe_box.get_by_uid(uid),dropped)==1,"move core out of safe")
	raid._update_rescue_target()
	check(raid.guide_tracker._point == bag_pos,"guide follows actual container")
	check(dropped.transfer_to(dropped.get_by_uid(uid),GameState.safe_box)==1,"recover original core")
	raid._update_rescue_target()
	check(FirstDay.secured() and raid.guide_tracker._point==raid._vivian.position,"resume escort")
	if walk:
		raid._on_item_dropped(GameState.safe_box.remove_by_uid(uid))
		for i in 90:
			await get_tree().physics_frame
			if GameState.backpack.get_by_uid(uid) != null: break
		var recovered := GameState.backpack.get_by_uid(uid)
		check(recovered != null,"recover core without walking away")
		raid._update_rescue_target()
		check(not raid.guide_tracker._point.is_finite() and "Tab" in raid.guide_tracker._objective,"Secure cargo before pointing at Vivian")
		if recovered != null:
			await hold_direction(KEY_D,220)
			print("BRIDGE | past Vivian ",raid.player.position/16.0," floor ",raid.player.is_on_floor())
			check(raid.player.is_on_floor() and raid.player.position.x>gate.pos.x and raid.player.position.x<139*16 and absf(raid.player.position.y-gate.pos.y)<1,"Hold right past Vivian with the core still in the backpack")
			raid._try_interact_in_raid()
			var bag := raid.inv_modal
			check(bag.visible and not raid._escort and not gate.active,"At the wall, interaction opens inventory without skipping rescue")
			check(bag._bp_view.guide_cells.has_point(Vector2i(recovered.gx,recovered.gy)) and bag._sb_view.guide_cells.has_area(),"Show both source and destination")
			bag._bp_view._handle_left_click(recovered.gx,recovered.gy)
			bag._sb_view._handle_left_click(0,0)
			bag.close_modal()
			check(FirstDay.secured(),"Secure the same core through inventory")
	else: raid.player.global_position = gate.pos
	raid._try_interact_in_raid()
	check(raid._escort and not gate.active,"escort before exit")
	if DisplayServer.get_name() != "headless":
		for tick in 16: await tree.physics_frame
	await capture("gate")
	raid._try_interact_in_raid()
	check(gate.active,"normal extraction")
	for i in 10: await tree.physics_frame
	check(gate.active and gate.progress>0,"Boarding continues at the right wall")
	check(raid.hud.exit_meter.visible and not raid.guide_tracker.visible and raid.hud.context_prompt.is_empty(),"One boarding signal replaces the open-gate objective")
	raid.queue_free()
	await get_tree().process_frame
	var protected_state := GameState.to_save_dict()
	SaveSystem.save_path = "user://missing_%d/no.json" % OS.get_process_id()
	check(GameState.complete_raid_extraction("test",0,0,6,0,true).is_empty(),"failed write")
	check(FirstDay.stage()=="rescue" and GameState.day==1,"rollback")
	SaveSystem.save_path = path
	check(not GameState.retry_raid_settlement().is_empty(),"retry")
	check(FirstDay.stage()=="reunion" and GameState.day==2 and GameState.safe_box.get_by_uid(uid)!=null,"same core")
	var rescue := GameState.to_save_dict()
	GameState.load_save_dict(protected_state)
	GameState.fail_raid_death("test",0,0,6)
	var retry := GridInventory.new(4,3)
	FirstDay.stock_station(retry)
	check(retry.items.is_empty() and FirstDay.secured(),"no duplicate after death")
	GameState.load_save_dict(protected_state)
	GameState.safe_box.transfer_to(GameState.safe_box.get_by_uid(uid),GameState.backpack)
	GameState.fail_raid_death("test",0,0,6)
	FirstDay.stock_station(retry)
	check(retry.items.size()==1 and GameState.backpack.count_def(FirstDay.CORE)==0,"replace lost core")
	GameState.load_save_dict(rescue)
	home = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(home)
	await get_tree().process_frame
	check(not home.report_modal._tax_progress.visible and not home.report_modal._redeploy_btn.is_visible_in_tree(),"report waits for steward")
	await capture("return")
	home.report_modal.close_modal()
	check(home.story_modal.visible and FirstDay.stage()=="reunion","reunion even without hints")
	home.story_modal._finish_now()
	check(FirstDay.stage()=="tax" and GameState.get_affection("vivian")==14,"affection")
	await capture("affection")
	home.story_modal._advance()
	check(home.player.controls_locked and home._steward != null,"steward enters before tax")
	var origin_x: float = home._steward.position.x
	for i in 90:
		await get_tree().process_frame
		if home._steward.position.x < origin_x: break
	check(home._steward.position.x < origin_x and home._steward.frame in [1,2,3,4],"steward walking")
	await capture("steward")
	for i in 90:
		if home.story_modal.visible: break
		await get_tree().process_frame
	check(home._steward.frame == 5 and home.story_modal.visible,"handover")
	check(Loc.t(home.story_modal._speaker_lbl.text)==Loc.t("领主") and not home.story_modal._accounts.visible,"dialogue before tax")
	home.story_modal._advance()
	check(home._steward.texture.get_size()==Vector2(300,54) and home.story_modal._portrait_atlas.region.size==Vector2(104,104),"steward assets")
	await capture("steward_talk")
	home.story_modal._advance()
	home.story_modal._advance()
	check(home.story_modal._accounts.visible and home.story_modal._accounts.get_child_count()==8 and FirstDay.stage()=="tax","separate receipt waits for confirmation")
	await capture("tax")
	home.story_modal._finish_now()
	check(FirstDay.stage()=="auction","tax before auction")
	check(home._steward.frame == 0 and not home.player.controls_locked,"returns to idle")
	check(SaveSystem.load_game() and FirstDay.stage()=="auction" and FirstDay.secured(),"reload after handover")
	# Captures resume after drawing. Allow one complete process tick for proximity.
	for i in 2: await get_tree().process_frame
	check(home._nearest_hotspot.get("kind")=="steward","talk hotspot")
	await capture("post")
	home._activate_hotspot(home._nearest_hotspot)
	home.story_modal._finish_now()
	check(home.story_modal._accounts.visible,"skipping a conversation still opens the receipt")
	check(home.story_modal.visible and GameState.format_money(EstateBusiness.funding_gap()) in home.story_modal._body_lbl.text,"repeat live tax lookup")
	home.story_modal._finish_now()
	check(FirstDay.stage()=="auction" and GameState.get_affection("vivian")==14,"no repeat rewards")
	home._rebuild_placed_furniture_and_npcs()
	check(home._hotspots.filter(func(spot): return spot.kind == "steward").size() == 1,"one steward after rebuild")
	check(GameState.count_carried_item(FirstDay.CORE)==0,"protected from consumption")
	check(GameState.consume_any_owned(FirstDay.CORE,1)==0,"reserved before sale")
	check(GameState.handle_return_finds(false).count==0,"reserved on return")
	var origin := home.player.position
	var street_y := home.GROUND_Y*16
	var height := home.STREET.STOREY*16
	for point in [[Vector2(60*16,street_y),41],[Vector2(41*16,street_y),33],[Vector2(33*16,street_y-height),20],[Vector2(20*16,street_y-height),28]]:
		home.player.position = point[0]
		check(home._guide_auction_stairs() and home.guide_tracker._point.x==point[1]*16,"auction stair waypoint")
	home.player.position = Vector2(28*16,street_y-2*height)
	check(not home._guide_auction_stairs(),"on auction level")
	for x in [28,29,30]:
		check(home.tile_world.get_tile(x,home.GROUND_Y-2*home.STREET.STOREY)==TileWorld.T_PLATFORM,"Upper landing supports a running stop")
	home.player.position = origin
	home.queue_free()
	await get_tree().process_frame
	await _business()
	if campaign.is_empty(): SaveSystem.delete_save()
	else:
		check(SaveSystem.load_game() and GameState.day==2 and FirstDay.stage()=="done" and GameState.gold==1597,"Cold campaign handoff")
		print("STORY HANDOFF | ",GameState.day," | ",GameState.gold," | ",GameState.business.profit)
	print("FIRST DAY: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)


func _business() -> void:
	if not OS.get_environment("LAF_CAMPAIGN_DIR").is_empty():
		# Match the queue and purses between strategies, vary them between maps.
		var sample := maxi(1, int(OS.get_environment("LAF_COUNTER_SERIES")))
		GameState.patron_seed = 104729*sample
	var checkpoint := GameState.to_save_dict()
	for choice in [[0.0,587],[0.10,645],[0.25,734]]:
		GameState.load_save_dict(checkpoint)
		var starting := GameState.gold
		var lots := EstateBusiness.lots()
		check(lots.size()==1 and lots[0].uid==FirstDay.core_uid(),"preselect core")
		check(EstateBusiness.start_lot(lots[0],384).is_empty(),"start special sale")
		check(EstateBusiness.record_bid().is_empty(),"first offer")
		check(SaveSystem.load_game() and int(EstateBusiness.last_real_bid(EstateBusiness.auction()).amount)==384,"restore bid")
		for amount in [468,545,620]:
			check(EstateBusiness.record_bid().is_empty() and int(EstateBusiness.last_real_bid(EstateBusiness.auction()).amount)==amount,"Collector rivalry")
		check(not EstateBusiness.record_bid().is_empty(),"waiting never spends a player raise")
		if choice[0]>0:
			check(EstateBusiness.shill_bid(choice[0]).accepted,"collector")
		check(EstateBusiness.settle_lot().is_empty(),"hammer")
		check(SaveSystem.load_game() and GameState.gold==starting+choice[1],"net price")
		EstateBusiness.settle_lot()
		check(GameState.gold==starting+choice[1] and not FirstDay.secured(),"no duplicate sale")
	GameState.load_save_dict(checkpoint)
	var hall := AuctionModal.new()
	add_child(hall)
	hall.open_modal()
	check(hall._selected==0 and hall._price.value()==384,"selected special lot")
	await capture("open")
	var path := SaveSystem.save_path
	SaveSystem.save_path = "user://missing_%d/no.json" % OS.get_process_id()
	hall._activate()
	check(hall.phase==AuctionModal.Phase.PREPARE and FirstDay.secured(),"failed auction write")
	SaveSystem.save_path = path
	hall._activate()
	for i in 32:
		hall._process(4)
		if hall.phase==AuctionModal.Phase.DECIDE: break
	check(hall.phase==AuctionModal.Phase.DECIDE and hall.offer==620,"hammer decision")
	check("首拍保底" in hall._props.secondary and "号喊价" in hall._props.price_line and not hall._slip.visible,"first bid shows protection and paddle without a portrait")
	await capture("decision")
	check(hall._ledger.is_visible_in_tree() and hall._ledger.entries.size()==4,"Anonymous bid history")
	for expected in [775]:
		hall._shill(0.25)
		for i in 5:
			hall._process(4)
			if hall.phase == AuctionModal.Phase.DECIDE: break
		check(hall.offer==expected and hall._shill25.visible,"a real counteroffer requires a fresh decision")
	await capture("raise")
	hall._shill(0.25)
	check(hall.offer==775 and not hall._shill25.visible and FirstDay.stage()=="auction","tutorial protects the last offer")
	check(SaveSystem.load_game() and EstateBusiness.raises_left(EstateBusiness.auction())==0,"declined call survives reload")
	SaveSystem.save_path = "user://missing_%d/no.json" % OS.get_process_id()
	hall._activate()
	check(hall.phase == AuctionModal.Phase.DECIDE and hall._props.deal_time < 0 and not hall._ledger.settled,"failed save must not celebrate a sale")
	SaveSystem.save_path = path
	hall._activate()
	check(hall._props.deal_time == 0 and hall._ledger.settled and hall._props.expression()==hall._props.HostPose.NOD,"successful sale immediately celebrates and settles the ledger")
	check(hall._props.price_line == hall.result.get_slice("\n",0),"receipt appears with the deal")
	hall._process(0.18)
	await capture("deal")
	check(hall._props.deal_time >= 0 and not hall._day_report.visible,"deal readable before report")
	hall._process(4)
	check(hall._props.deal_time < 0,"deal finished before receipt")
	check(hall._day_report.visible and FirstDay.stage()=="receipt","receipt")
	hall._day_report._settle_reveal()
	await capture("receipt")
	hall._close_day_report()
	check(FirstDay.stage()=="visitor" and EstateBusiness.next_auction_day()==3,"normal calendar")
	hall.queue_free()
	var shop := AuctionModal.new()
	shop.gatehouse = true
	add_child(shop)
	shop.open_modal()
	shop._activate()
	shop._process(4)
	check(shop._props.object==AuctionModal.PARCEL and not shop._main.disabled and shop.offer==28,"hidden egg, blind purchase available")
	await capture("parcel")
	shop._decline()
	shop._activate()
	shop._process(4)
	shop._toggle_observation()
	shop._card.examine(shop._card._site(0))
	shop._card._process(1.0)
	check(shop._card.found.size()==1 and shop._card.unknown and not shop._evidence.visible,"Free observation keeps the fixed first price")
	await capture("free_lens")
	shop._toggle_lens()
	var unopened_gold := GameState.gold
	check(shop._junior.visible and shop._senior.visible and not shop._card.revealed,"optional appraisal with both prices")
	await capture("appraisal")
	for tier in [1,2]:
		var fee := 20 if tier==1 else 100
		GameState.gold = fee + shop.offer - 1
		check(EstateBusiness.appraise_parcel(tier)=="请先留足首单货款" and GameState.gold==fee+shop.offer-1 and not EstateBusiness.visitor().has("expert"),"Keep first parcel affordable")
	GameState.gold = unopened_gold
	shop._toggle_lens()
	shop.close_modal()
	check(SaveSystem.load_game() and not EstateBusiness.visitor().done and GameState.gold==unopened_gold,"declining appraisal preserves the first parcel")
	var actual_path := SaveSystem.save_path
	SaveSystem.save_path = "user://missing_%d/purchase.json" % OS.get_process_id()
	var before_purchase := GameState.gold
	check(not EstateBusiness.visit_action("deal").is_empty() and GameState.gold==before_purchase and GameState.stash.count_def(FirstDay.EGG)==0,"failed purchase rolls back")
	SaveSystem.save_path = actual_path
	shop.open_modal()
	check(shop._props.object==AuctionModal.PARCEL and shop._bid==28,"the first quote survives reopening the counter")
	var was_muted := AudioManager.muted
	AudioManager.muted = false
	var balance := GameState.gold
	shop._activate()
	shop._card._process(2)
	check(AudioManager._last_play_ms.has("sfx_curio"),"first appraisal cue")
	AudioManager.muted = was_muted
	# Vary only the displayed cost. The recorded purchase must remain intact.
	var paid := shop.offer
	var best := EstateBusiness.resale_value(shop._card.item_id)*shop._card.quantity
	check(shop._card.revealed and "预计赚" in shop._speech.text and shop._speech.text.contains(GameState.format_money(best-paid)), "favourable estimate uses the buyback margin")
	shop.offer = best
	shop._layout_parcel()
	check("预计回本" in shop._speech.text,"neutral on break-even")
	shop.offer = best+1
	shop._layout_parcel()
	check("预计亏" in shop._speech.text,"no favourable reaction on a loss")
	shop.offer = paid
	shop._layout_parcel()
	shop._process(4)
	check(shop._day_report.visible and FirstDay.stage()=="reveal","show card")
	shop._day_report._settle_reveal()
	check(GameState.gold==balance-28 and GameState.stash.count_def(FirstDay.EGG)==1,"paid once")
	check(not EstateBusiness.visit_action("deal").is_empty(),"no duplicate purchase")
	await capture("egg")
	shop._close_day_report()
	check(SaveSystem.load_game() and FirstDay.stage()=="done" and GameState.current_guide_step_id()=="","complete")
	check(EstateBusiness.next_visitor().is_empty() and int(EstateBusiness.visitor().number)==2,"ordinary visitors")
	var projected := GameState.gold + 441 - EstateBusiness.current_tax_target(441-28)
	# 775 less 39 commission and 2 opening. The local trader offers half at level one.
	check(projected==-75 and EstateBusiness.current_tax_target(441-28)==1672,"first resale includes incremental tax")
	for item in GameState.stash.items.duplicate():
		if item.def_id != FirstDay.EGG: continue
		var quote := EstateBuyback.quote("furniture",0,item.uid)
		check(EstateBuyback.settle(quote).ok and GameState.gold-EstateBusiness.current_tax_target()==projected,"projected cash matches settlement")
		break
	shop.queue_free()
	await get_tree().process_frame


# Exercise collision and proximity on the authored route. The screenshot
# runner positions the camera directly to avoid hundreds of rendered frames.
func hold_direction(code: Key, ticks: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	for i in ticks: await get_tree().physics_frame
	event.pressed = false
	Input.parse_input_event(event)
	for i in 8: await get_tree().physics_frame


func walk_east(body: PlayerSide, destination: float) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_D
	event.pressed = true
	Input.parse_input_event(event)
	for i in 600:
		await get_tree().physics_frame
		if body.position.x >= destination - 5: break
	event.pressed = false
	Input.parse_input_event(event)
	for i in 8: await get_tree().physics_frame
	check(absf(body.position.x - destination) < 32,"unobstructed eastbound route")


func capture(label: String) -> void:
	var folder := OS.get_environment("LAF_GUIDE_CAPTURE")
	if DisplayServer.get_name() == "headless" or folder.is_empty(): return
	for i in 14: await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))
