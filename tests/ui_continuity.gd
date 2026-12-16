extends "res://tests/field_ui_rehearsal.gd"
## Disposable layout fixtures and input safety checks. No writes to campaign slots.
func _ready() -> void:
	SaveSystem.save_path="user://ui_continuity_%s.json"%OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen=true
	_protected_cargo()
	await _hud_rest()
	await _inventory_safety()
	_receipt_safety()
	await _large_dialogue()
	await _guide_and_lift()
	await _gatehouse_end()
	await _return_choices()
	_treasure()
	await _return_layout()
	await _cover_layout()
	print("UI CONTINUITY | %d failures" % failures)
	await AudioManager.quit_game(1 if failures else 0)


func _hud_rest() -> void:
	print("Physical joypads: ",Input.get_connected_joypads().size())
	var hud:=HudBar.new()
	add_child(hud)
	hud.bind_player(null,true)
	hud.raid_time_left=300
	hud.set_field_controls_visible(true)
	var reduced:=AudioManager.reduce_flash
	AudioManager.reduce_flash=false
	GameState.hp=GameState.get_max_hp()
	GameState.stamina=GameState.get_max_stamina()
	hud._condition_row.hide()
	hud._update_field_rest(4)
	check(hud._help_panel.modulate.a==0 and hud._hotbar.modulate.a>=.6 and hud._route_clock.modulate.a==1,"Only routine HUD recedes")
	hud._on_hotbar_changed(1)
	check(hud._rest_blend==0 and hud._hotbar.modulate.a==1,"Tool swap restores the bar immediately")
	hud._update_field_rest(4)
	hud.set_field_controls_visible(true,false,true)
	hud._update_field_rest(.01)
	check(hud._hotbar.modulate.a==1 and hud._vitals.modulate.a==1,"Combat restores HUD in the same frame")
	hud.set_field_controls_visible(true)
	hud.raid_time_left=89
	hud._update_field_rest(4)
	check(hud._rest_blend==0,"Late extraction keeps full opacity")
	AudioManager.reduce_flash=reduced
	hud.queue_free()
	await hold(2)


func _inventory_safety() -> void:
	var inv := InventoryModal.new()
	add_child(inv)
	GameState.safe_box.add_item_auto("ore_iron",1)
	GameState.stash.add_item_auto("ore_copper",3)
	inv.open_modal(true)
	await hold(6)
	key(KEY_F1,true)
	key(KEY_F1,false)
	check(inv._manual.visible,"Pack manual available")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(inv.visible and not inv._manual.visible,"Cancel dismisses help first")
	var snapshot := {}
	for view: TarkovGridView in [inv._bp_view,inv._rig_view,inv._sb_view,inv._kc_view,inv._stash_view]:
		var grid := view.inventory
		var item: ItemInstance = grid.items.front()
		snapshot[item.uid]=item.to_dict()
		var motion := InputEventMouseMotion.new()
		motion.position=view.item_screen_center(item)
		get_viewport().push_input(motion,true)
		for code in [KEY_X,KEY_DELETE]:
			for drag in [false,true]:
				if drag:
					view._handle_left_click(item.gx,item.gy)
					check(not TarkovGridView.drag_state.is_empty(),"Started drag in "+view.name)
				key(code,true)
				key(code,false)
				check(TarkovGridView.drag_state.is_empty() and grid.get_by_uid(item.uid)==item and item.to_dict()==snapshot[item.uid],"Estate keeps "+item.def_id)
	inv.close_modal()
	check(SaveSystem.save_game() and SaveSystem.load_game(),"Safe reload")
	for grid in [GameState.backpack,GameState.rig_inv,GameState.safe_box,GameState.keychain,GameState.stash]:
		var item: ItemInstance=grid.items.front()
		check(snapshot.get(item.uid)==item.to_dict(),"Reloaded "+item.def_id)
	inv.open_modal(false)
	await hold(4)
	var orphan: ItemInstance=GameState.backpack.items.front()
	inv._bp_view._handle_left_click(orphan.gx,orphan.gy)
	inv._bp_view.discard_hovered_item()
	check(GameState.backpack.get_by_uid(orphan.uid)==orphan and TarkovGridView.drag_state.is_empty(),"No receiver keeps drag in bag")
	var moved: Array = []
	inv.item_dropped_to_world.connect(func(it): moved.append(it))
	var carried: ItemInstance=GameState.backpack.items.front()
	inv._bp_view._handle_left_click(carried.gx,carried.gy)
	key(KEY_DELETE,true)
	key(KEY_DELETE,false)
	check(moved==[carried] and GameState.backpack.get_by_uid(carried.uid)==null,"Field drop has exactly one receiver")
	inv.close_modal()
	inv.queue_free()
	GameState.reset_new_game()
	GameState.prologue_seen=true


func _receipt_safety() -> void:
	GameState.day=3
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("ore_iron",3,false,true,true)
	var ore: ItemInstance=GameState.backpack.items[0]
	GameState.last_raid_report={"extracted":true,"finds":[{"id":ore.def_id,"qty":3,"uid":ore.uid,"remaining":3}]}
	var warehouse := GameState.stash
	GameState.stash=GridInventory.new(1,1,true)
	GameState.stash.add_item_auto("ore_copper",1)
	var blocked := GameState.handle_return_finds(false,true)
	check(blocked.left==3 and blocked.count==0 and ore.count==3,"Full stash keeps cargo")
	GameState.stash=warehouse
	check(GameState.handle_return_finds(false,true,blocked).get("changed",false),"Reject stale storage quote")
	var coins := GameState.gold
	var path := SaveSystem.save_path
	SaveSystem.save_path="user://missing_%d/t.json"%OS.get_process_id()
	for sell in [false,true]:
		var preview := GameState.handle_return_finds(sell)
		var failed := GameState.handle_return_finds(sell,true,preview)
		check(preview.count==3 and not failed.get("saved",true) and GameState.gold==coins and GameState.backpack.get_by_uid(ore.uid)==ore and ore.count==3 and GameState.last_raid_report.finds[0].remaining==3,"Write failure keeps money and cargo")
	SaveSystem.save_path=path
	var quote := GameState.handle_return_finds(true)
	var sold := GameState.handle_return_finds(true,true,quote)
	check(sold.get("saved",false) and sold.coins>0 and GameState.handle_return_finds(true,true,quote).count==0,"Single sale on retry")
	check(SaveSystem.load_game() and GameState.gold==coins+sold.coins and GameState.backpack.get_by_uid(ore.uid)==null and GameState.last_raid_report.finds[0].remaining==0,"Reload matches sale")
	GameState.reset_new_game()
	GameState.prologue_seen=true


func _gatehouse_end() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.guide_state.story={"stage":"done"}
	GameState.day=6
	GameState.patron_seed=104729
	check(not EstateBusiness.close_gatehouse().is_empty(),"Cannot close before first visitor")
	for i in 3:
		if i>0: check(EstateBusiness.next_visitor().is_empty(),"Next guest")
		check(EstateBusiness.visit_action("pass").is_empty(),"Send off guest")
	var path := SaveSystem.save_path
	SaveSystem.save_path="user://missing_%d/t.json"%OS.get_process_id()
	check(not EstateBusiness.close_gatehouse().is_empty() and not EstateBusiness.gatehouse_closed(EstateBusiness.visitor()),"Failed save rolls back early close")
	SaveSystem.save_path=path
	var counter := AuctionModal.new()
	counter.gatehouse=true
	add_child(counter)
	counter.open_modal()
	await hold(4)
	check(counter._close_session.visible and counter._has_next_guest(),"Close between visitors")
	counter._close_session.pressed.emit()
	check(counter._has_next_guest(),"First press does not close")
	counter.close_modal()
	counter.open_modal()
	check(counter._has_next_guest() and int(EstateBusiness.visitor().number)==3,"Leave preserves queue")
	counter._close_session.pressed.emit()
	check(counter._close_session.has_focus() and "7" in counter._close_session.text,"Confirmation shows remaining queue")
	await snap("closing.png")
	counter._close_session.pressed.emit()
	await hold(6)
	check(counter._day_report.visible and not counter._has_next_guest() and EstateBusiness.gatehouse_book().passed==3,"Early report counts only visitors seen")
	check(SaveSystem.load_game() and not EstateBusiness.next_visitor().is_empty() and EstateBusiness.close_gatehouse().is_empty(),"Close persists and cannot double settle")
	counter._close_day_report()
	counter.open_modal()
	check(not counter._day_report.visible and not counter._has_next_guest(),"No repeated report or extra arrivals")
	counter.close_modal()
	counter.queue_free()
	GameState.day+=1
	check(EstateBusiness.visitor().number==1 and EstateBusiness.gatehouse_book().is_empty(),"Next day reopens")
	GameState.reset_new_game()
	GameState.prologue_seen=true


func _return_choices() -> void:
	GameState.guide_state.story={"stage":"done"}
	GameState.day=30
	GameState.gold=0
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("ore_iron",3,false,true,true)
	GameState.backpack.add_item_auto("find_rail_regulator",1,false,true,true)
	var finds := []
	for item in GameState.backpack.items:
		finds.append({"id":item.def_id,"qty":item.count,"uid":item.uid,"remaining":item.count,"value":item.count*item.unit_value()})
	GameState.last_raid_report={"extracted":true,"route":"crypt","day_completed":29,"finds":finds,"finds_value":0}
	for entry in finds: GameState.last_raid_report.finds_value+=entry.value
	var slip := RaidReportModal.new()
	add_child(slip)
	slip.open_modal()
	await hold(3)
	check(slip._recommended==slip._sell and not slip._sell.has_focus() and GameState.gold==0,"Tax shortfall recommends a preview without confirming the sale")
	await snap("tax-sale.png")
	slip._lead_find.grab_focus()
	pad(JOY_BUTTON_DPAD_DOWN,true)
	pad(JOY_BUTTON_DPAD_DOWN,false)
	check(slip._sell.has_focus() and GameState.gold==0 and not slip.has_node("SaleConfirmation"),"Down reaches preview only")
	pad(JOY_BUTTON_DPAD_UP,true)
	pad(JOY_BUTTON_DPAD_UP,false)
	check(slip._lead_find.has_focus(),"Up restores the inspected find")
	GameState.gold=100000
	slip.open_modal()
	check(slip._recommended==slip._auction_btn,"Recommend eligible lot on auction day")
	GameState.day=31
	slip.open_modal()
	check(slip._recommended==slip._store,"Store between sessions")
	check(slip._flow.get_children()==[slip._back_button,slip._store,slip._redeploy_btn],"Fixed return, storage and loadout order")
	check(slip._store.get_meta("primary") and not slip._back_button.get_meta("primary") and not slip._redeploy_btn.get_meta("primary"),"Storage alone has primary emphasis")
	check(slip._sale_value.get_parent()==slip._actions,"Price returns with the secondary sell action")
	GameState.guide_state.story={"stage":"reunion"}
	slip.open_modal()
	check(slip._recommended==slip._back_button,"Return to Vivian before other prompts")
	slip.queue_free()
	GameState.reset_new_game()
	GameState.prologue_seen=true


func _return_layout() -> void:
	GameState.day=3
	var slip := RaidReportModal.new()
	add_child(slip)
	var ids := ItemDB.get_items_by_cat("loot")
	ids.erase("find_oldmoon_astrolabe")
	ids.push_front("find_oldmoon_astrolabe")
	for n in [1,9,24,48,76,100]:
		var finds := []
		var estimate := 0
		for i in n:
			var value := int(ItemDB.get_item(ids[i]).sell_value)
			var amount := 9 if i%3==1 else 1
			finds.append({"id":ids[i],"qty":amount,"uid":0,"remaining":0,"value":amount*value})
			estimate+=value*amount
		GameState.last_raid_report={"extracted":true,"route":"crypt","day_completed":2,"max_depth_m":89,"blocks_mined":17,"kills":11,"finds":finds,"finds_value":estimate,"first_reds":[ids[0]]}
		slip.open_modal()
		slip._notice.text=Loc.t("已入库 %d 件")%finds.reduce(func(total:int,entry:Dictionary):return total+int(entry.qty),0)
		slip._notice.visible=n>24
		await hold(6)
		var frame := slip._body.get_viewport_rect()
		var bounds: Rect2 = slip._body.get_parent().get_global_rect()
		print("RETURN ",n," bounds ",bounds)
		check(frame.encloses(bounds) and slip._sale_cells.size()==n,"All %d finds fit on screen" % n)
		for cell: Button in slip._sale_cells.values():
			check(cell.is_visible_in_tree() and bounds.encloses(cell.get_global_rect()),"Cell outside report")
		if n>2:
			var peak:=0
			for e in finds: peak=maxi(peak,e.value)
			var id: String=slip._prize.get_meta("prize_id")
			check(id==ids[0] and slip._lead_find==slip._sale_cells[id],"First red leads both plinth and grid")
			var fallback:=RaidReportModal._spotlight(["ore_copper","ore_iron"],{"ore_copper":peak,"ore_iron":peak+1},[],[])
			check(fallback=="ore_iron","Within a category use actual stack value")
			check(bounds.encloses(slip._prize.get_global_rect()),"Spotlight contained")
		else: check(slip._prize==null,"Single find gets no duplicate plate")
		await snap("haul%d.png"%n)
		var grid:=slip._lead_find.get_parent() as GridContainer
		var end:=grid.get_child(grid.get_child_count()-1) as Button
		end.grab_focus()
		pad(JOY_BUTTON_DPAD_DOWN,true)
		pad(JOY_BUTTON_DPAD_DOWN,false)
		check(slip._back_button.has_focus(),"Return below final row %d"%n)
		pad(JOY_BUTTON_DPAD_UP,true)
		pad(JOY_BUTTON_DPAD_UP,false)
		check(end.has_focus(),"Back to exact slot %d"%n)
		pad(JOY_BUTTON_RIGHT_SHOULDER,true)
		pad(JOY_BUTTON_RIGHT_SHOULDER,false)
		check(slip._recommended.has_focus(),"Jump straight to next action")
		pad(JOY_BUTTON_RIGHT_SHOULDER,true)
		pad(JOY_BUTTON_RIGHT_SHOULDER,false)
		check(end.has_focus(),"Shoulder restores slot")
	var lang := Loc.lang
	for locale in Loc.SUPPORTED_LANGS:
		Loc.set_language(locale,false)
		await _loss_layout(slip,ids)
	Loc.set_language(lang,false)
	slip.queue_free()


func _loss_layout(slip: RaidReportModal,ids: Array) -> void:
	var shipped := {"id":ids[0],"count":2}
	var kept := slip.Cargo.kept_manifest({"protected_items":{"safe":{ids[0]:1}},"shipment":{"id":ids[0],"count":3,"earlier":[shipped]}})
	check(kept[ids[0]].qty==6 and kept[ids[0]].sources.size()==2,"Combine shipments and safe storage, preserving custody")
	for counts in [Vector2i.ZERO,Vector2i(0,7),Vector2i(1,20),Vector2i(11,13),Vector2i(24,12),Vector2i(76,24),Vector2i(100,0)]:
		var losses := {}
		var safe := {}
		var value := 0
		for i in counts.x:
			var worth := int(ItemDB.get_item(ids[i]).sell_value)
			losses[ids[i]]={"qty":1,"value":worth}
			value+=worth
		for i in counts.y: safe[ids[i]]=2
		GameState.last_raid_report={"extracted":false,"route":"crypt","day_completed":2,"loss_cause":"矿坑哥布林投弹手",
			"lost_items":counts.x,"lost_value":value,"losses":losses,"protected_items":{"safe":safe},"finds":[]}
		slip.open_modal()
		await hold(6)
		var bounds: Rect2 = slip._body.get_parent().get_global_rect()
		print("LOSS ",counts," bounds ",bounds)
		check(slip._recommended==slip._redeploy_btn,"Failure leads to loadout")
		check(slip._body.get_viewport_rect().encloses(bounds),"Loss receipt fits %s"%counts)
		var left := slip.find_child("LostGrid",true,false) as GridContainer
		var right := slip.find_child("KeptGrid",true,false) as GridContainer
		if counts==Vector2i.ZERO:
			check(not left and not right and slip._back_button.has_focus(),"Empty rescue offers safe return")
		if left and right:
			check(slip._lead_find.get_parent()==left,"Inspect the greatest loss first")
			check(not left.get_global_rect().intersects(right.get_global_rect()),"Separate loss and protection")
			right.get_child(0).grab_focus()
			check(right.get_child(0).button_pressed and not left.get_child(0).button_pressed,"Exclusive focus between grids")
			slip._lead_find.grab_focus()
		for side in 2:
			var grid := left if side==0 else right
			check((grid.get_child_count() if grid else 0)==counts[side],"Exactly one cell per item type")
			if not grid: continue
			for cell: Button in grid.get_children():
				check(cell.is_visible_in_tree() and bounds.encloses(cell.get_global_rect()),"Loss cell outside receipt")
		await snap("loss%d-%d-%s.png"%[counts.x,counts.y,Loc.lang])
	GameState.last_raid_report.erase("losses")
	slip.open_modal()
	await hold(4)
	check(not slip.find_child("LostGrid",true,false) and slip._estimate>0,"Legacy report retains total without fabricating details")

func _large_dialogue() -> void:
	var story := StoryCutsceneModal.new()
	add_child(story)
	var locale := Loc.lang
	var size := UiFeedback.reading_level
	UiFeedback.set_reading_level(2,false)
	for lang in Loc.SUPPORTED_LANGS:
		Loc.set_language(lang,false)
		for stage in ["briefing","reunion","tax"]:
			GameState.guide_state.story = {"stage":stage,"gain":6}
			var pages := FirstDay.dialogue()
			for step in pages:
				story.play_sequence("",[step])
				await hold(3)
				var bounds := story._panel.get_global_rect()
				check(story._panel.get_viewport_rect().encloses(bounds) and bounds.encloses(story._next_btn.get_global_rect()) and bounds.encloses(story._body_lbl.get_global_rect()),"Large dialogue %s %s %s"%[lang,stage,bounds])
				if stage=="briefing" and step==pages.back(): await snap("dialogue-"+lang+".png")
	story.queue_free()
	UiFeedback.set_reading_level(size,false)
	Loc.set_language(locale,false)
	GameState.reset_new_game()
	GameState.prologue_seen=true


func _guide_and_lift() -> void:
	var guide := GuideTracker.new()
	add_child(guide)
	var pause := PauseMenuModal.new()
	add_child(pause)
	var step := GameState.current_guide_step_id()
	guide._fold_btn.pressed.emit()
	check(GameState.guide_folded and not GameState.guide_state.dismissed and not guide._title_lbl.visible,"Fold is temporary")
	pause.open_modal()
	pause._moves_focus.grab_focus()
	pause._pages.set_page(true)
	var banner := StoryBanner.new()
	banner.compact=true
	add_child(banner)
	var level := UiFeedback.reading_level
	for i in 3:
		UiFeedback.set_reading_level(i,false)
		await hold(3)
		check(pause._panel.get_viewport_rect().encloses(pause._panel.get_global_rect()) and guide._title_lbl.get_theme_font_size("font_size")==10+2*i,"Settings and live reading size %d"%i)
		await snap("reading%d.png"%i)
	UiFeedback.set_reading_level(level,false)
	pause._pages.set_page(false)
	check(pause._moves_focus.has_focus(),"Back restores exact action")
	banner.show_line("","a")
	banner.show_line("","b")
	banner.defer_routine(true)
	banner._process(8)
	check(not banner._panel.visible and banner._timer==4.6,"Freeze quiet caption during danger")
	banner.show_line("","!", "#ffcccc",1,"",true)
	check(banner._panel.visible and banner._text_lbl.text=="!","Urgent message takes priority")
	banner._process(2)
	banner.defer_routine(false)
	check(banner._panel.visible and banner._text_lbl.text=="a","Interrupted line resumes")
	banner._process(6)
	check(banner._text_lbl.text=="b","No lost second line")
	banner.queue_free()
	check(pause._guide_button.visible,"Resume in pause")
	pause._guide_button.pressed.emit()
	check(guide._title_lbl.visible and GameState.current_guide_step_id()==step,"Unfold without changing the objective")
	UiFeedback.set_reading_level(2,false)
	guide._expand_btn.pressed.emit()
	await hold(4)
	check(guide._list_panel.visible and not guide._list_panel.get_global_rect().intersects(guide._bar_panel.get_global_rect()),"Expanded guide follows large text")
	guide._expand_btn.pressed.emit()
	UiFeedback.set_reading_level(level,false)
	GameState.dismiss_guide()
	check(SaveSystem.save_game() and SaveSystem.load_game(),"Older hidden guide save")
	pause.open_modal()
	pause._guide_button.pressed.emit()
	check(GameState.current_guide_step_id()==step,"Restore old hidden guide")
	guide.queue_free()
	pause.queue_free()
	var lift := DepartureModal.new()
	add_child(lift)
	GameState.day=30
	GameState.gold=820
	await _map_layout(lift)
	lift.open_modal()
	lift._select_route("crypt")
	lift._open_loadout()
	lift.open_modal()
	var fee := int(GameState.departure_quote("crypt").fee)
	var gap := EstateBusiness.current_tax_target()+fee-GameState.gold
	check(lift._selected_route=="crypt" and not lift._launch.disabled,"Restore route after equipment")
	check(lift._tax_line.visible and GameState.format_money(gap) in lift._tax_line.text,"Tax considers fare")
	lift._buttons.shallow.grab_focus()
	check(lift._preview_id=="shallow" and lift._selected_route=="crypt","Preview does not change the ticket")
	lift._launch.grab_focus()
	check(lift._preview_id=="crypt","Lever always shows booked route")
	lift._open_loadout()
	GameState.gold=0
	GameState.equip_slots.primary=null
	lift.open_modal()
	check(lift._selected_route=="" and lift._launch.disabled and lift._destination.text==lift._buttons.crypt.text,"No substitute route")
	var previous := GameState.business.duplicate(true)
	check(not lift._deadline_icon.visible and not lift._arrears_warning.visible,"No empty alert on a normal departure")
	GameState.business.merge({"foreclosure_armed":true,"deadline":GameState.day},true)
	lift.open_modal()
	check(lift._deadline_icon.is_visible_in_tree() and lift._arrears_warning.visible,"Last-day calendar")
	GameState.business.foreclosure_armed=false
	GameState.business.auction={"day":GameState.day,"active":true,"patrons":[]}
	lift.open_modal()
	check(not lift._deadline_icon.visible and lift._arrears_warning.visible,"Auction alone has no foreclosure icon")
	GameState.business.merge({"foreclosure_armed":true,"deadline":GameState.day,"auction":{"day":GameState.day,"active":true,"patrons":[]}},true)
	lift.open_modal()
	check(lift._arrears_warning.visible and lift._arrears_warning.text==Loc.t("明日欠税查封 · 下矿结拍，流拍扣费"),"Pending auction and foreclosure both visible")
	await hold(5)
	check(lift._panel.get_viewport_rect().encloses(lift._panel.get_global_rect()),"Dual-risk ticket fits")
	await snap("dual-risk.png")
	GameState.business=previous
	lift.close_modal()
	GameState.equip_slots.primary=ItemInstance.create("wpn_mlock_t6_abyss")
	GameState.equip_slots.secondary=ItemInstance.create("wpn_sword_t6_sovereign")
	lift.open_modal()
	await hold(4)
	move_to(lift._buttons.abyss)
	mouse(lift._buttons.abyss,true)
	mouse(lift._buttons.abyss,false)
	for i in 24: await get_tree().process_frame
	check(lift._selected_route=="abyss" and not lift._launch.disabled,"Abyss available with sufficient readiness")
	await snap("map-deep.png")
	lift.close_modal()
	lift.queue_free()
	GameState.reset_new_game()
	GameState.prologue_seen=true

func _map_layout(lift: DepartureModal) -> void:
	var lang := Loc.lang
	var balance := GameState.gold
	for locale in Loc.SUPPORTED_LANGS:
		Loc.set_language(locale,false)
		lift.open_modal()
		await hold(5)
		check(lift._launch.disabled and lift._selected_route.is_empty(),"Preview cannot book a route")
		for tile: Button in lift._buttons.values():
			var f:=tile.get_theme_font("font")
			var width:=f.get_string_size(tile.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tile.get_theme_font_size("font_size")).x
			var room:=tile.size.x-tile.get_theme_stylebox("normal").get_minimum_size().x
			check(width<=room,"%s %s fare %.1f / %.1f"%[locale,tile.name,width,room])
		for id in ["crypt","abyss"]:
			key(KEY_RIGHT,true)
			key(KEY_RIGHT,false)
			await hold(3)
			check(lift._buttons[id].has_focus() and lift._preview_id==id,"Keyboard can inspect "+id)
		pad(JOY_BUTTON_A,true)
		pad(JOY_BUTTON_A,false)
		check(lift._launch.disabled and lift._selected_route.is_empty(),"Controller cannot select locked abyss")
		for id: String in ["shallow","crypt","abyss"]:
			var at: Vector2=lift._routes.global_position+lift.Chart.STOPS[id][2].get_center()
			var motion := InputEventMouseMotion.new()
			motion.position=at
			motion.relative=Vector2(2,0)
			get_viewport().push_input(motion,true)
			await hold(4)
			check(lift._preview_id==id,"Preview landmark "+id)
			var title: Label=lift._title
			var needed:=title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x
			check(needed<=title.size.x+1 and title.get_global_rect().end.x<=lift._danger.global_position.x,"%s route title %s needs %.0f of %.0f"%[locale,id,needed,title.size.x])
			for down in [true,false]:
				var click := InputEventMouseButton.new()
				click.button_index=MOUSE_BUTTON_LEFT
				click.position=at
				click.pressed=down
				get_viewport().push_input(click,true)
			await hold(5)
			var expected := "crypt" if id=="abyss" else id
			check(lift._selected_route==expected and balance==GameState.gold,"No charge or locked selection "+id)
			check(lift._panel.get_viewport_rect().encloses(lift._panel.get_global_rect()),"Map fits "+locale+" "+id)
			for item_id: String in lift.FINDS[id]:
				var depth := RaidRoutes.ROUTES.keys().find(id)+1
				check(depth in ItemDB.get_item(item_id).museum_depths and InventorySkin.item_icon(item_id)!=null,"Sample belongs on this floor "+item_id)
			await snap("map-%s-%s.png"%[id,locale])
		lift._select_route("shallow")
		lift._buttons.shallow.grab_focus()
		pad(JOY_BUTTON_DPAD_DOWN,true)
		pad(JOY_BUTTON_DPAD_DOWN,false)
		check(lift._buttons.crypt.has_focus() and lift._selected_route=="shallow","Down previews the next level after booking")
		pad(JOY_BUTTON_DPAD_RIGHT,true)
		pad(JOY_BUTTON_DPAD_RIGHT,false)
		check(lift._launch.has_focus() and lift._preview_id=="shallow","Right previews booked route before launch")
		lift.close_modal()
	Loc.set_language(lang,false)


func _treasure() -> void:
	var card := TreasureRevealCard.attach(self)
	var chest := GridInventory.new(8,8)
	var id := "find_oldmoon_astrolabe"
	var find := ItemInstance.create(id)
	chest.try_place_instance_auto(find)
	card.reveal(find)
	check(card.visible and card.custody()=="stash","Appraisal does not transfer ownership")
	var pack := GameState.backpack
	GameState.backpack=GridInventory.new(1,1)
	GameState.backpack.add_item_auto("ore_iron",1)
	check(chest.transfer_to(find,GameState.backpack)==0 and card.custody()=="stash" and chest.get_by_uid(find.uid)==find,"Full pack keeps discovery in its chest")
	GameState.backpack=pack
	GameState.backpack.add_item_auto(id,1)
	check(card.custody()=="stash","Identical curio is not the discovered one")
	check(chest.transfer_to(find,GameState.backpack)==1 and card.custody()=="bag","Carried treasure")
	var carried := GameState.backpack.get_by_uid(find.uid)
	check(GameState.backpack.transfer_to(carried,GameState.safe_box)==1 and card.custody()=="safe","Secured treasure")
	var secured := GameState.safe_box.get_by_uid(find.uid)
	check(GameState.safe_box.transfer_to(secured,GameState.backpack)==1,"Retrieve secured cargo")
	GameState.gold=1000
	carried=GameState.backpack.get_by_uid(find.uid)
	var order := MineCamp.offer(carried)
	check(MineCamp.dispatch(carried,order).ok and card.custody()=="freight","Same instance dispatched to estate")
	check(not MineCamp.dispatch(carried,order).ok and GameState.gold==1000-int(order.fee),"No duplicate dispatch")
	card.dismiss()
	card.reveal(find)
	check(not card.visible,"Reopening never repeats appraisal")
	var another := ItemInstance.create(id)
	card.reveal(another)
	card.dropped(another)
	check(not card.visible,"No stale custody on discard")
	card.get_parent().queue_free()
	GameState.reset_new_game()
	GameState.prologue_seen=true


func _cover_layout() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.day=30
	GameState.gold=3000
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	gun.sockets.muzzle=ItemInstance.create("mod_brass_shroud").to_dict()
	GameState.equip_slots.primary=gun
	var quote := GameState.Cover.quote(GameState.equip_slots)
	var shop := ShopModal.new()
	add_child(shop)
	shop.open_shop("smith")
	shop._set_section("service")
	shop._select("insure")
	await hold(5)
	await snap("smith_cover.png")
	pad(JOY_BUTTON_DPAD_DOWN,true)
	pad(JOY_BUTTON_DPAD_DOWN,false)
	check(shop._tiles.insure.has_focus() and shop._selection=="insure","Service tab remembers coverage")
	shop._action.pressed.emit()
	await hold(5)
	check(shop.has_node("CoverDialog"),"Smith opens the loss preview")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await hold(3)
	check(shop.visible and not shop.has_node("CoverDialog") and GameState.gold==3000,"Cancel only the quote, with no purchase")
	shop.close_modal()
	shop.queue_free()
	var lift := DepartureModal.new()
	add_child(lift)
	var original := Loc.lang
	for locale in Loc.SUPPORTED_LANGS:
		Loc.set_language(locale,false)
		lift.open_modal()
		lift._select_route("crypt")
		lift._open_cover()
		var dialog := lift.get_node("CoverDialog")
		dialog._parts.button_pressed=true
		await hold(6)
		check(not dialog._gear.button_pressed and not dialog._buy.disabled and not gun.sockets.muzzle.insured,"Preview without binding "+locale)
		check(get_viewport().get_visible_rect().encloses(dialog._buy.get_global_rect()) and dialog._back.get_global_rect().position.y>=0,"Quote fits "+locale)
		await snap("cover_"+locale+".png")
		if locale==Loc.SUPPORTED_LANGS[-1]: dialog._buy.pressed.emit()
		dialog.close_dialog()
		await hold(3)
		check(lift._selected_route=="crypt" and not lift._launch.disabled,"Review preserves available route "+locale)
		lift.close_modal()
	Loc.set_language(original,false)
	lift.queue_free()
	check(SaveSystem.load_game() and GameState.gold==3000-int(quote.part_cost) and not GameState.equip_slots.primary.insured
		and GameState.equip_slots.primary.sockets.muzzle.insured,"Parts-only cover and exact price persist")


func _protected_cargo() -> void:
	for day in [63,66,69]:
		GameState.reset_new_game()
		GameState.prologue_seen=true
		GameState.guide_state.story={"stage":"done"}
		GameState.day=day
		GameState.business.closed_season=60
		GameState.business.facilities={"clock":1}
		GameState.gold=2400
		var job:=EstateBusiness.exhibit(day)
		GameState.backpack.clear()
		var finds:=[]
		for id in [job.part,job.mate,"ore_iron","ore_copper"]:
			GameState.backpack.add_item_auto(id,1,false,true,true)
		for item in GameState.backpack.items:
			item.for_auction=item.def_id=="ore_copper"
			finds.append({"id":item.def_id,"qty":1,"uid":item.uid,"remaining":1,"value":item.unit_value()})
		GameState.last_raid_report={"extracted":true,"route":"crypt","day_completed":day-1,"finds":finds,"finds_value":0}
		var quote:=GameState.handle_return_finds(true)
		var shop:=EstateBuyback.quote("smith",EstateBuyback.BACKPACK)
		check(quote.count==1 and quote.lines[0].item.def_id=="ore_iron" and shop.count==1 and shop.gold==quote.coins,"Same protections and proceeds")
		var iron:=GameState.backpack.get_by_uid(quote.lines[0].item.uid)
		iron.for_auction=true
		check(GameState.handle_return_finds(true,true,quote).get("changed",false),"Reject obsolete bulk confirmation")
		iron.for_auction=false
		check(GameState.handle_return_finds(true,true,quote).get("saved",false) and SaveSystem.load_game(),"Persist sale")
		check(GameState.gold==2400+quote.coins and GameState.backpack.count_def("ore_copper")==1 and EstateBusiness.has_material(job.part) and EstateBusiness.has_material(job.mate),"Materials and reserved lot survive reload")
		check(EstateBusiness.restore_curio(day).is_empty(),"Still craftable")
	SaveSystem.delete_save()
	GameState.reset_new_game()
	GameState.prologue_seen=true
