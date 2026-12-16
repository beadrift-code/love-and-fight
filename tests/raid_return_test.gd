extends RefCounted


# Exercise the production exit and death handlers while keeping the test scene mounted.
class TestRaid extends AbyssRaidScene:
	var returned := false

	func _return_to_estate() -> void:
		returned = true


static func run(host: Node, check: Callable) -> void:
	_cart_and_camp(host,check)
	_full_warehouse(check)
	_partial_boxes_first(check)
	_partial_return_and_reload(host,check)
	_death_and_next_run(host,check)
	_insured_overflow(check)
	_loss_appraisal(host,check)
	_cover_contract(check)
	_equipment_appraisal(check)
	_overlapping_interactions(host,check)
	_museum_milestones(check)
	_reveal_every_red(host,check)
	_loose_finds_and_splits(host,check)
	_route_fixtures(host,check)
	GameState.reset_new_game()


static func _cart_and_camp(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.gold = 900
	for slot in ["primary","secondary","helmet","armor","legs","acc1","acc2","acc3"]:
		GameState.equip_slots[slot] = null
	var fare := GameState.begin_deployment("crypt",7451)
	var raid := TestRaid.new()
	host.add_child(raid)
	raid.set_process(false)
	raid.player.set_physics_process(false)
	GameState.backpack.clear()
	GameState.stash.clear()
	GameState.safe_box.clear()
	GameState.backpack.add_item_auto("ore_iron",1)
	GameState.backpack.add_item_auto("med_bandage",1)
	var curio_case := ItemInstance.create("case_curios")
	GameState.stash.try_place_instance_auto(curio_case)
	var chest: Dictionary = raid.chests.filter(func(c): return c.cat == "boss_room")[0]
	chest.container.clear()
	for id in ["find_oldmoon_astrolabe","relic_heart_of_moon","ore_iron"]:
		chest.container.stock_loot(id,2 if id == "ore_iron" else 1)
	raid._open_container(chest)
	for i in chest.container.items.size(): raid.loot_modal._process(20)
	raid.loot_modal._take_all.pressed.emit()
	raid.loot_modal.close_modal()
	check.call(fare.ok and fare.fee == 80 and GameState.backpack.count_def("ore_iron") == 3 and chest.container.items.is_empty(),
		"The crypt entry charge and identified finds pass through the actual mine chest and take-all button")
	var map := raid.map_overlay
	# The crypt landing can already survey a nearby camp. Use an unseen camp position to check fog.
	var real_pos: Vector2 = raid.underground_camp.pos
	raid.underground_camp.pos = Vector2(20,160) * TileWorld.TILE_SIZE
	raid._refresh_survey(1)
	var hidden := not map._routes.has("mine_camp")
	raid.underground_camp.pos = real_pos
	raid.player.position = real_pos + Vector2(0,14)
	raid._refresh_survey()
	map._track("mine_camp")
	var marked := map._guide_id == "mine_camp" and map._compass.visible
	map._track("mine_camp")
	check.call(hidden and marked and map._guide_id != "mine_camp","Exploration reveals the camp, hand tracking points to it and automatic navigation still recommends an exit")
	var initial := GameState.gold
	var state := GameState.to_save_dict()
	var cursor := ItemInstance._next_uid
	raid._try_interact_in_raid()
	var counter := raid.camp_modal
	var heart: ItemInstance
	for item in GameState.backpack.items:
		if item.def_id == "relic_heart_of_moon": heart = item
	for tile: ShopOfferTile in counter._slots.get_children():
		if tile.get_meta("uid") == heart.uid: tile.pressed.emit()
	check.call(counter.visible and raid.player.controls_locked and counter._selected_uid == heart.uid and counter._quote.places[0].uid == curio_case.uid
		and state == GameState.to_save_dict() and ItemInstance._next_uid == cursor,
		"Choosing a less valuable group previews the unopened physical display case without moving stock, reserving IDs or paying")
	var quoted := counter._quote
	heart.insured = true
	var stale := MineCamp.dispatch(heart,quoted)
	check.call(not stale.ok and GameState.gold == initial and GameState.raid_shipment.is_empty() and GameState.backpack.get_by_uid(heart.uid) == heart,
		"Changing insurance on the selected physical object invalidates a displayed freight quote without consuming the berth")
	counter._select(heart.uid)
	var bandages := GameState.count_carried_item("med_bandage")
	counter._buy.pressed.emit()
	check.call(GameState.gold == initial - MineCamp.KIT_PRICE and GameState.count_carried_item("med_bandage") == bandages+2
		and GameState.raid_shipment.is_empty() and counter._selected_uid == heart.uid,"Buying field supplies preserves the chosen parcel and the unused berth")
	counter._send.button_down.emit()
	counter._held=counter.POST_HOLD
	counter._send.pressed.emit()
	var delivered := curio_case.case_inventory().get_by_uid(heart.uid)
	check.call(delivered != null and delivered.insured and delivered.treasure_revealed and delivered.raid_count == 0
		and GameState.backpack.count_def("find_oldmoon_astrolabe")==1 and counter._send.disabled,
		"Freight delivers exactly the chosen red with its appraisal, reveal, identity and insurance")
	var after_post := GameState.gold
	counter._send.pressed.emit()
	check.call(GameState.gold == after_post and after_post == initial-MineCamp.KIT_PRICE-MineCamp.POSTAGE and curio_case.case_inventory().count_def(heart.def_id) == 1,
		"Pressing the spent dispatch button cannot repeat a shipment, purchase a kit or charge again")
	counter.close_modal()
	var cart: Dictionary = raid.extractions.filter(func(e): return e.kind == "paid_cart")[0]
	raid.player.position = cart.pos + Vector2(0,14)
	raid._try_interact_in_raid()
	raid._update_extractions_and_prompts(2.1)
	var report := GameState.last_raid_report
	check.call(raid.returned and report.get("route") == "crypt" and report.entry_fee == 80 and report.exit_fee == cart.fare and GameState.gold == after_post-int(cart.fare),
		"The paid cart returns through normal settlement with exactly the actual entry charge and ticket")
	check.call(report.first_reds == ["find_oldmoon_astrolabe"] and report.shipment.id == heart.def_id and not GameState.museum_collection.has(heart.def_id)
		and report.finds_value == int(ItemDB.get_item("find_oldmoon_astrolabe").sell_value)+2*int(ItemDB.get_item("ore_iron").sell_value),
		"The receipt stamps the personally extracted red, excludes the shipped one, starter ore and medical supplies, and counts only the two new ore units")
	raid.free()
	var home := HomesteadScene.new()
	host.add_child(home)
	var slip := home.report_modal
	var sell_price := 2*GameState.loot_buyback_price("ore_iron","smith")
	var estate_coins := GameState.gold
	check.call(slip.visible and home.player.controls_locked and not slip._sell.disabled and GameState.handle_return_finds(true).coins == sell_price,
		"The real return screen quotes only newly found loose ore and keeps the red eligible for the gallery")
	slip._sell.pressed.emit()
	slip.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(GameState.gold == estate_coins+sell_price and GameState.backpack.count_def("ore_iron")==1 and GameState.backpack.count_def("find_oldmoon_astrolabe")==1
		and slip._sell.disabled and GameState.museum_collection.ore_iron == 2, "Selling a mixed stack retains the original unit, collection record and unsold treasure")
	slip._store.pressed.emit()
	check.call(curio_case.case_inventory().count_def("find_oldmoon_astrolabe")==1 and GameState.backpack.count_def("ore_iron")==1 and slip._store.disabled,
		"Categorized deposit puts the remaining physical red in the display case without touching pre-departure goods")
	slip.close_modal()
	home.free()
	check.call(SaveSystem.load_game() and GameState.last_raid_report.is_empty() and GameState.stash.get_by_uid(curio_case.uid).case_inventory().items.size()==2,
		"Acknowledging the return persists both distinct treasures and prevents the same receipt from reopening")


static func _full_warehouse(check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(55)
	GameState.gold = 1000
	GameState.stash = GridInventory.new(4,2,true)
	GameState.backpack.clear()
	var cases: Array[ItemInstance] = []
	for i in 2:
		var holder := ItemInstance.create("case_ammo")
		GameState.stash.try_place_instance_auto(holder)
		var grid := holder.case_inventory()
		grid.add_item_auto("ammo_silver_ap",58)
		while grid.has_space_for("ammo_lead",60): grid.add_item_auto("ammo_lead",60)
		cases.append(holder)
	GameState.backpack.add_item_auto("ammo_silver_ap",30)
	var ammo := GameState.backpack.items[0]
	var before := GameState.to_save_dict()
	var offer := MineCamp.offer(ammo)
	check.call(not offer.ok and offer.places.size()==2 and not MineCamp.dispatch(ammo,offer).ok and before == GameState.to_save_dict(),
		"Four spare rounds across two cases cannot silently split or charge a 30-round parcel when the rest will not fit")
	# Make exactly twenty-eight spaces in case two; no loose warehouse cells remain.
	cases[1].case_inventory().consume_def("ammo_silver_ap",26)
	offer = MineCamp.offer(ammo)
	var ok := MineCamp.dispatch(ammo,offer)
	check.call(offer.ok and offer.places[0].count == 2 and offer.places[1].count == 28 and ok.ok and GameState.backpack.items.is_empty()
		and cases[0].case_inventory().count_def("ammo_silver_ap")==60 and cases[1].case_inventory().count_def("ammo_silver_ap")==60,
		"One full parcel can span two partly filled ammunition cases without exceeding either box's 60-round limit")
	GameState.rig_inv = GridInventory.new(1,1)
	GameState.backpack = GridInventory.new(1,1)
	GameState.backpack.add_item_auto("ore_iron")
	GameState.rig_inv.add_item_auto("ore_iron")
	var cash := GameState.gold
	check.call(not MineCamp.buy_supplies().ok and cash==GameState.gold and GameState.count_carried_item("med_bandage")==0,
		"A full chest rig and pack refuse the whole emergency kit without charging")
	GameState.reset_new_game()
	GameState.prepare_night_raid(56)
	GameState.backpack.clear()
	GameState.stash.clear()
	GameState.backpack.add_item_auto("ammo_silver_ap",19)
	ammo = GameState.backpack.items[0]
	GameState.gold = MineCamp.POSTAGE
	check.call(not MineCamp.offer(ammo).ok and GameState.gold==MineCamp.POSTAGE,"A 76-copper group is below the minimum freight value")
	GameState.backpack.add_item_auto("ammo_silver_ap",1)
	ammo.searched = false
	check.call(not MineCamp.offer(ammo).ok,"A sealed 80-copper parcel cannot bypass appraisal")
	ammo.searched = true
	GameState.gold = MineCamp.postage(80)-1
	check.call(not MineCamp.offer(ammo).ok and GameState.backpack.get_by_uid(ammo.uid)==ammo,"Being one copper short leaves the shipment unused")
	GameState.gold += 1
	offer = MineCamp.offer(ammo)
	check.call(offer.ok and offer.value==80 and offer.fee==36 and MineCamp.dispatch(ammo,offer).ok and GameState.gold==0 and GameState.stash.count_def("ammo_silver_ap")==20,
		"At the exact 80-copper freight minimum and with 36 copper on hand, the whole parcel fits and ships")


static func _partial_boxes_first(check: Callable) -> void:
	GameState.reset_new_game()
	GameState.stash.clear()
	GameState.backpack.clear()
	GameState.gold = MineCamp.POSTAGE
	var empty := ItemInstance.create("case_ammo")
	var used := ItemInstance.create("case_ammo")
	GameState.stash.try_place_instance_auto(empty)
	GameState.stash.try_place_instance_auto(used)
	used.case_inventory().add_item_auto("ammo_silver_ap",35)
	GameState.backpack.add_item_auto("ammo_silver_ap",30)
	var cargo := GameState.backpack.items[0]
	var saved := GameState.to_save_dict()
	var uid := ItemInstance._next_uid
	var offer := MineCamp.offer(cargo)
	var refund := GameState.plan_ammo_return(cargo.def_id,cargo.count,true)
	check.call(offer.places.size()==2 and offer.places[0].uid==used.uid and offer.places[0].count==25 and offer.places[1].uid==empty.uid and offer.places[1].count==5 and uid==ItemInstance._next_uid and GameState.to_save_dict()==saved,
		"Freight fills the later case's 25-round gap before opening the earlier case and a quote leaves both untouched")
	check.call(refund.returns.size()==2 and refund.returns[0].destination==used and refund.returns[0].count==25 and refund.returns[1].destination==empty,"Loaded-round returns and the freight clerk agree on the partial boxes")
	cargo.insured = true
	var insured := MineCamp.offer(cargo)
	check.call(insured.places.size()==1 and insured.places[0].uid==empty.uid and not MineCamp.dispatch(cargo,offer).ok,"An insured parcel cannot merge with uninsured rounds or use the outdated freight quote")
	cargo.insured = false
	check.call(MineCamp.dispatch(cargo,offer).ok and used.case_inventory().items.size()==1 and used.case_inventory().count_def(cargo.def_id)==60 and empty.case_inventory().count_def(cargo.def_id)==5,"The actual delivery completes the existing box and opens only five rounds in the other case")


static func _partial_return_and_reload(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.begin_deployment("shallow",81)
	GameState.stash.clear()
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("ore_iron",3,false,true,true)
	GameState.complete_raid_extraction("竖井闸门",0,0,10)
	var limit := int(ItemDB.get_item("ore_iron").max_stack)
	GameState.stash.add_item_auto("ore_iron",limit-1)
	while GameState.stash.free_cells()>0:
		GameState.stash.try_place_instance_auto(ItemInstance.create("mod_lead_pommel"))
	var state := GameState.to_save_dict()
	var cursor := ItemInstance._next_uid
	var preview := GameState.handle_return_finds(false)
	check.call(preview.count==1 and preview.left==2 and state==GameState.to_save_dict() and cursor==ItemInstance._next_uid,
		"A full warehouse accepts only the final matching stack unit and previewing leaves all physical IDs untouched")
	var result := GameState.handle_return_finds(false,true)
	check.call(result.saved and result.count==1 and GameState.backpack.count_def("ore_iron")==2 and GameState.handle_return_finds(false,true).count==0,
		"A partial deposit saves only what fitted and leaves the rest in the bag")
	var loaded := SaveSystem.load_game()
	var home := HomesteadScene.new()
	host.add_child(home)
	check.call(loaded and home.report_modal.visible and home.report_modal._store.disabled and int(GameState.last_raid_report.finds[0].remaining)==2
		and GameState.stash.count_def("ore_iron")==limit,"Reopening the estate with a pending slip never replays the completed portion")
	GameState.stash.consume_def("ore_iron",2)
	home.report_modal._refresh_actions()
	home.report_modal._store.pressed.emit()
	check.call(GameState.stash.count_def("ore_iron")==limit and GameState.backpack.items.is_empty() and GameState.handle_return_finds(false,true).count==0,
		"Freeing two spaces lets the same pending receipt deliver just the outstanding two units")
	var before_close := FileAccess.get_file_as_string(SaveSystem.save_path)
	var blocked_path := ProjectSettings.globalize_path(SaveSystem.save_path)+".%d.tmp" % OS.get_process_id()
	if DirAccess.make_dir_absolute(blocked_path)==OK:
		home.report_modal.close_modal()
		check.call(home.report_modal.visible and not GameState.last_raid_report.is_empty() and FileAccess.get_file_as_string(SaveSystem.save_path)==before_close,
			"A failed disk write keeps the receipt open and preserves the last complete on-disk estate")
		DirAccess.remove_absolute(blocked_path)
	else: check.call(false,"Could not create the isolated write-failure fixture")
	home.report_modal.close_modal()
	home.free()
	GameState.last_raid_report = {"extracted":true,"title":"归来","loot_value":375,"first_reds":[]}
	var legacy := GameState.to_save_dict()
	legacy.erase("raid_shipment")
	legacy.erase("raid_entry_fee")
	GameState.load_save_dict(legacy)
	var old_home := HomesteadScene.new()
	host.add_child(old_home)
	check.call(GameState.raid_shipment.is_empty() and GameState.raid_entry_fee==0 and old_home.report_modal.visible and not GameState.last_raid_report.has("finds"),
		"A legacy total-only report can still be opened and acknowledged without fabricated finds or fares")
	old_home.report_modal.close_modal()
	old_home.free()


static func _death_and_next_run(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.gold = 30000
	GameState.merchant_spent.smith = 3000
	GameState.merchant_spent.alchemy = 3000
	var parts_box := ItemInstance.create("case_parts")
	GameState.stash.try_place_instance_auto(parts_box)
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	var gear := RaidLoadout.prepare("siege",false,true)
	var entrance := GameState.begin_deployment("abyss",127)
	var raid := TestRaid.new()
	host.add_child(raid)
	GameState.backpack.clear()
	GameState.safe_box.clear()
	GameState.backpack.add_item_auto("relic_heart_of_moon",1,false,true,true)
	var heart := GameState.backpack.items[0]
	var sent := MineCamp.dispatch(heart,MineCamp.offer(heart))
	GameState.safe_box.add_item_auto("find_shift_tally",1,false,true,true)
	GameState.backpack.add_item_auto("ore_iron",1,true,true,true)
	GameState.backpack.add_item_auto("find_oldmoon_astrolabe",1,false,true,true)
	GameState.equip_slots.primary.insured = false
	var fitting := ItemInstance.create("mod_brass_shroud",1,true)
	GameState.equip_slots.primary.sockets.muzzle = fitting.to_dict()
	GameState.equip_slots.pickaxe = ItemInstance.create("pick_mithril")
	raid._on_player_died("守坛骑士")
	var report := GameState.last_raid_report
	var returned_part := GameState.stash.get_by_uid(parts_box.uid).case_inventory().get_by_uid(fitting.uid)
	check.call(GameState.equip_slots.pickaxe.def_id=="pick_copper" and GameState.equip_slots.pickaxe.insured and returned_part != null and not returned_part.insured,
		"Defeat replaces an uninsured mithril pick with the starter pick and recovers the individually insured fitting from the lost gun")
	check.call(gear.ok and entrance.ok and sent.ok and raid.returned and not report.extracted and report.route=="abyss" and report.entry_fee==0 and report.exit_fee==0
		and report.finds.size()==2 and report.first_reds.is_empty() and GameState.museum_collection.is_empty(),
		"Deep-route defeat records only protected personal finds and the separate freight, without a museum stamp or return fare")
	check.call(GameState.backpack.count_def("find_oldmoon_astrolabe")==0 and GameState.primary_mag.count==0 and GameState.stash.count_def(heart.def_id)==1
		and report.finds_value==int(ItemDB.get_item("find_shift_tally").sell_value)+int(ItemDB.get_item("ore_iron").sell_value),
		"The lost gun and its loaded rounds are gone, while the prepaid parcel and insured ore survive")
	raid.free()
	check.call(SaveSystem.load_game() and GameState.last_raid_report.shipment.id==heart.def_id and GameState.stash.count_def(heart.def_id)==1,
		"The freight and death receipt survive an actual disk reload")
	GameState.begin_deployment("shallow",128)
	var covered_pick := ItemInstance.create("pick_mithril",1,true)
	GameState.equip_slots.pickaxe = covered_pick
	GameState.fail_raid_death("塌方",0,0,5)
	check.call(GameState.equip_slots.pickaxe == covered_pick and SaveSystem.load_game() and GameState.equip_slots.pickaxe.uid == covered_pick.uid and GameState.stash.get_by_uid(parts_box.uid).case_inventory().get_by_uid(fitting.uid) != null,"An insured high-grade pick and the returned fitting retain their physical identities through another defeat and reload")
	GameState.begin_deployment("shallow",129)
	var empty := GameState.complete_raid_extraction("竖井闸门",0,0,3)
	check.call(empty.route=="shallow" and empty.shipment.is_empty() and empty.finds.is_empty() and empty.finds_value==0 and empty.entry_fee==0 and empty.exit_fee==0
		and GameState.museum_collection.is_empty(),"Returning with only inherited gear on the next free descent grants zero new finds and a fresh freight berth")


static func _museum_milestones(check: Callable) -> void:
	GameState.reset_new_game()
	var ids := ItemDB.get_items_by_cat("loot")
	for n in [19,20,79,80,179,180,299,300]:
		while GameState.museum_collection.size()<n:
			var id: String = ids[GameState.museum_collection.size()]
			GameState.museum_collection[id] = 1
		GameState._refresh_container_capacities()
		var correct := GameState.stash.rows == (16 if n>=80 else 14) and GameState.safe_box.rows == (3 if n>=180 else 2)
		correct = correct and is_equal_approx(GameState.get_accessory_modifiers().shop_discount,0.05 if n>=300 else 0.0)
		for id in ["find_shift_tally","find_tide_clock","relic_painting"]:
			var item := ItemInstance.create(id)
			var seconds := ItemDB.calc_search_duration(item)
			correct = correct and is_equal_approx(seconds, ItemDB.get_rarity_info(item.display_grade()).search_sec)
		check.call(correct,"At %d distinct returns, appraisal times stay fixed and warehouse, safe and shop rewards match their milestones" % n)


static func _loss_appraisal(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(31)
	for grid in [GameState.backpack,GameState.rig_inv,GameState.keychain,GameState.safe_box]: grid.clear()
	for slot in GameState.equip_slots: GameState.equip_slots[slot] = null
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	var insured := ItemInstance.create("mod_brass_shroud",1,true)
	var lost_mod := ItemInstance.create("mod_rotary_mag")
	gun.sockets.muzzle = insured.to_dict()
	gun.sockets.breech = lost_mod.to_dict()
	GameState.equip_slots.primary = gun
	GameState.primary_mag = {"count":3,"ammo_id":"ammo_lead"}
	GameState.safe_box.add_item_auto("ore_iron",2)
	GameState.rig_inv.add_item_auto("ore_iron",1,true)
	GameState.keychain.add_item_auto("key_dungeon_gold",1)
	GameState.backpack.add_item_auto("ore_iron",3)
	var expected := gun.unit_value()-insured.unit_value()+3*int(ItemDB.get_item("ore_iron").sell_value)+3
	var report := GameState.fail_raid_death("试验",0,0,12)
	var kept: Dictionary = report.protected_items
	var losses: Dictionary = report.losses
	var total := 0
	for line: Dictionary in losses.values(): total+=int(line.value)
	check.call(losses.size()==4 and losses[gun.def_id].qty==1 and losses[lost_mod.def_id].value==lost_mod.unit_value()
		and losses.ammo_lead.qty==3 and losses.ore_iron.qty==3 and not losses.has(insured.def_id) and total==expected,
		"Loss lines split fitted parts and loaded rounds without double counting insured returns")
	check.call(report.lost_value==expected and report.lost_items==8 and kept.safe.ore_iron==2 and kept.claimed.ore_iron==1
		and kept.fittings[insured.def_id]==1 and kept.keys.key_dungeon_gold==1 and not kept.starter.has("wpn_shortsword"),
		"Death snapshot prices actual lost gun, attached uninsured fitting, ammo and ore, with protected stock and replacements separated")
	var slip := RaidReportModal.new()
	host.add_child(slip)
	slip.open_modal()
	var lost_grid := slip.find_child("LostGrid",true,false)
	var kept_grid := slip.find_child("KeptGrid",true,false)
	check.call(lost_grid!=null and lost_grid.get_child_count()==4 and kept_grid!=null and kept_grid.get_child_count()==3,
		"One cell per distinct item, including ore on both sides")
	check.call(slip._total.text==GameState.format_money(0) and slip._stamp.modulate.a==0,"Live loss receipt begins with the number alone")
	slip._reveal.custom_step(0.92)
	check.call(slip._stamp.modulate.a==0 and slip._total.text==GameState.format_money(expected),"Loss amount settles before verdict is visible")
	slip._reveal.custom_step(0.55)
	check.call(slip._stamp.modulate.a==1 and not GameState.pending_return_chime,"Loss verdict lands once")
	check.call(SaveSystem.load_game() and GameState.last_raid_report.lost_value==expected and GameState.last_raid_report.protected_items==JSON.parse_string(JSON.stringify(kept))
		and GameState.last_raid_report.losses==JSON.parse_string(JSON.stringify(losses)),
		"Death valuations and kept manifest survive save/load")
	slip.open_modal()
	check.call(slip._reveal==null and slip._total.text==GameState.format_money(expected) and slip._stamp.modulate.a==1,"Reviewing the saved loss receipt shows final values immediately")
	slip.free()
	var next := GameState.fail_raid_death("试验",0,0,0)
	check.call(next.lost_items==1 and next.losses.ore_iron.qty==1 and next.protected_items.safe.ore_iron==2,"A prior payout expires, while safe storage remains protected")


static func _cover_contract(check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.gold=10000
	GameState.rig_inv.clear()
	GameState.backpack.clear()
	GameState.safe_box.clear()
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	GameState.equip_slots.primary=gun
	var bare := GameState.get_insure_all_cost()
	var part := ItemInstance.create("mod_brass_shroud")
	gun.sockets.muzzle=part.to_dict()
	var quote := GameState.Cover.quote(GameState.equip_slots)
	var cash := GameState.gold
	var before := GameState.to_save_dict()
	var forecast := GameState.Cover.new().resolve(false,true,false)
	check.call(bare==quote.gear_cost and quote.part_cost>0 and forecast.losses.has(part.def_id) and not forecast.losses.has(gun.def_id)
		and GameState.to_save_dict()==before,"Quote separates the attachment and does not consume or modify gear")
	gun.sockets.muzzle=ItemInstance.create(part.def_id).to_dict()
	check.call(not GameState.buy_cover(quote,false,true).ok and GameState.gold==cash,"An identical replacement cannot use a stale policy quote")
	gun.sockets.muzzle=part.to_dict()
	check.call(GameState.insure_all_equipped().ok and not gun.sockets.muzzle.insured and gun.insured
		and GameState.gold==cash-bare,"Gear-only policy leaves a mounted part uninsured")
	GameState.begin_deployment("shallow",4321)
	GameState.complete_raid_extraction("竖井闸门",0,0,5)
	check.call(SaveSystem.load_game() and GameState.equip_slots.primary.insured,"Successful extraction and reload do not consume coverage")
	GameState.begin_deployment("shallow",4322)
	GameState.primary_mag={"count":3,"ammo_id":"ammo_lead"}
	GameState.rig_inv.add_item_auto("ammo_lead",2,true)
	GameState.backpack.add_item_auto("pot_heal",1,true)
	var spare := ItemInstance.create("mod_rotary_mag",1,true)
	GameState.safe_box.try_place_instance_auto(spare)
	var preview := GameState.Cover.new().resolve()
	var report := GameState.fail_raid_death("试验",0,0,5)
	check.call(report.losses==preview.losses and report.protected_items==preview.protected_items and report.losses.ammo_lead.qty==5
		and report.losses.pot_heal.qty==1 and report.losses[part.def_id].qty==1 and GameState.primary_mag.count==0,
		"Death matches the forecast, losing carried and loaded ammo, supplies and uncovered parts")
	check.call(report.claims==1 and GameState.equip_slots.primary.uid==gun.uid and GameState.equip_slots.primary.sockets.is_empty()
		and not GameState.equip_slots.primary.insured and GameState.safe_box.get_by_uid(spare.uid).insured,
		"One payout preserves the physical weapon, never spending safe-box coverage")
	GameState.begin_deployment("shallow",4323)
	var again := GameState.fail_raid_death("试验",0,0,5)
	check.call(again.losses.has(gun.def_id) and again.claims==0 and GameState.equip_slots.primary.starter_cover
		and GameState.equip_slots.armor.starter_cover,"Second loss without renewal drops the weapon and keeps starter protection")
	var copy := ItemInstance.create("arm_hunter_coat",1,true)
	GameState.equip_slots.armor=copy
	check.call(SaveSystem.save_game() and SaveSystem.load_game() and not GameState.equip_slots.armor.starter_cover,
		"A purchased copy never inherits starter cover by its definition")
	GameState.reset_new_game()
	GameState.equip_slots.armor.cost_basis=100
	var duplicate := ItemInstance.create("arm_hunter_coat",1,true)
	GameState.stash.try_place_instance_auto(duplicate)
	var legacy := GameState.to_save_dict()
	legacy.erase("cover_version")
	for slot: Variant in legacy.equip_slots.values():
		if slot!=null: slot.erase("starter_cover")
	GameState.load_save_dict(legacy)
	check.call(GameState.equip_slots.armor.starter_cover and not GameState.stash.get_by_uid(duplicate.uid).starter_cover,
		"Legacy repairs do not transfer the starter policy to a newer identical item")


static func _equipment_appraisal(check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(146)
	var chest := GridInventory.new(10,6)
	var sword := ItemInstance.create("wpn_shortsword")
	chest.stock_equipment(sword)
	chest.stock_loot("med_bandage",3)
	var bandages: ItemInstance = chest.items[1]
	bandages.searched = true
	sword.searched = true
	chest.remove_by_uid(sword.uid)
	GameState.equip_item_instance("primary",sword)
	var old_part := ItemInstance.create("mod_lead_pommel")
	sword.sockets.grip = old_part.to_dict()
	chest.transfer_to(bandages,GameState.backpack)
	GameState.backpack.consume_def("med_bandage",1,true)
	var value := sword.unit_value()-old_part.unit_value()+2*bandages.unit_value()
	var report := GameState.complete_raid_extraction("竖井",0,0,10)
	check.call(report.finds_value==value and report.finds.size()==2 and GameState.museum_collection.is_empty()
		and GameState.handle_return_finds(false).count==0,"Equipped loot and remaining field supplies count once, excluding a packed fitting and consumed units")
	GameState.prepare_night_raid(147)
	report = GameState.complete_raid_extraction("竖井",0,0,10)
	check.call(report.finds_value==0,"Returning with yesterday's weapon and bandages cannot repeat their appraisal")


static func _insured_overflow(check: Callable) -> void:
	GameState.reset_new_game()
	GameState.equip_slots.bag = ItemInstance.create("bag_t6_void_pack")
	GameState.equip_slots.rig = ItemInstance.create("rig_t6_sovereign")
	GameState.prepare_night_raid(60)
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	GameState.stash.clear()
	var small_bag := ItemDB.get_item("bag_delver")
	var small_rig := ItemDB.get_item("rig_scout")
	# Each starter carrier will be full on rescue; only the old insured ore stack can absorb two new units.
	for carrier: Array in [[GameState.backpack,small_bag],[GameState.rig_inv,small_rig]]:
		var grid: GridInventory = carrier[0]
		for y in int(carrier[1].grid_rows):
			for x in int(carrier[1].grid_cols):
				var id := "ore_iron" if grid==GameState.backpack and Vector2i(x,y)==Vector2i.ZERO else "mod_lead_pommel"
				grid.place_instance(ItemInstance.create(id,1,true),x,y,false)
	var watch := ItemInstance.create("find_founder_watch",1,true)
	watch.raid_count = 1
	GameState.backpack.try_place_instance_auto(watch)
	GameState.rig_inv.add_item_auto("ore_iron",2,true,true,true)
	while GameState.stash.free_cells()>0:
		GameState.stash.try_place_instance_auto(ItemInstance.create("mod_lead_pommel"))
	var report := GameState.fail_raid_death("塌方",0,1,80)
	check.call(report.home_recovered==1 and GameState.home_parcels.has(watch) and watch.raid_count==0 and report.finds.size()==2
		and report.finds_value==watch.unit_value()+2*int(ItemDB.get_item("ore_iron").sell_value),
		"After losing the larger carriers, insured overflow in estate parcels and newly merged ore both appear on the rescue receipt")
	var result := GameState.handle_return_finds(true,true)
	check.call(result.count==2 and GameState.backpack.count_def("ore_iron")==1 and GameState.museum_collection.is_empty() and SaveSystem.load_game()
		and GameState.home_parcels[0].uid==watch.uid and GameState.handle_return_finds(false).count==0,
		"The new carrier stack UID is actionable, while the old ore and the already returned parcel cannot be sold or delivered twice")


static func _overlapping_interactions(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(7451)
	var raid := TestRaid.new()
	host.add_child(raid)
	var chest: Dictionary = raid.chests[0]
	var camp: Vector2 = raid.underground_camp.pos
	var cart: Dictionary = raid.extractions.filter(func(e): return e.id=="ext_rail")[0]
	chest.pos = camp + Vector2(17,0)
	chest.locked = true
	cart.pos = camp + Vector2(-18,0)
	GameState.backpack.clear()
	GameState.keychain.clear()
	GameState.rig_inv.clear()
	GameState.rig_inv.add_item_auto("item_lockpick",3,true)
	raid.player.position = camp + Vector2(0,14)
	raid._update_extractions_and_prompts(0)
	var camp_hint := raid.hud.context_prompt.contains("营地")
	raid._try_interact_in_raid()
	check.call(camp_hint and raid.camp_modal.visible and GameState.count_carried_item("item_lockpick")==3,
		"The camp prompt and interaction choose the same closest target even with a locked chest and cart in range")
	raid.camp_modal.close_modal()
	raid.player.position = chest.pos + Vector2(0,14)
	raid._update_extractions_and_prompts(0)
	var chest_hint := raid.hud.context_prompt.contains(chest.title)
	raid._try_interact_in_raid()
	raid._try_interact_in_raid()
	check.call(chest_hint and not raid._active_lock_target.is_empty() and GameState.count_carried_item("item_lockpick")==2,
		"The nearby chest takes one lockpick per attempt even when the interaction key is pressed again mid-channel")
	raid._update_active_lockpicking(3.0)
	if raid.loot_modal.visible: raid.loot_modal.close_modal()
	raid.player.position = cart.pos + Vector2(0,14)
	raid._update_extractions_and_prompts(0)
	var cart_hint := raid.hud.context_prompt.contains("矿车")
	raid._try_interact_in_raid()
	check.call(cart_hint and cart.active and not raid.camp_modal.visible,"Moving up to the adjacent cart changes the prompt and boards the requested exit")
	raid.free()


static func _route_fixtures(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	for route: String in RaidRoutes.ROUTES:
		var blocked := PackedStringArray()
		for world_seed in [83,130,7451,202699,202922,203145,203368,203591]:
			GameState.prepare_night_raid(world_seed,route)
			var raid := TestRaid.new()
			host.add_child(raid)
			if not _standing_spot(raid,raid.underground_camp.pos,"camp"):
				blocked.append("%d/camp" % world_seed)
			if not _standing_spot(raid,raid._power_pos,"power"):
				blocked.append("%d/power" % world_seed)
			for exit in raid.extractions:
				if not _standing_spot(raid,exit.pos,"exit",exit.id): blocked.append("%d/%s" % [world_seed,exit.id])
			raid.free()
		check.call(blocked.is_empty(),"Eight %s mine layouts let a standing hunter interact with every exit, camp and relay: %s" % [route,", ".join(blocked)])


static func _reveal_every_red(host: Node, check: Callable) -> void:
	var search := LootContainerModal.new()
	host.add_child(search)
	for id: String in EstateCollection.AURAS:
		var box := GridInventory.new(4,4)
		box.stock_loot(id)
		search.open_container(box,"鉴定回归")
		search._process(search._search_dur+0.01)
		var card := search.treasure_card
		var displayed := card.visible and card.item_id==id and card._art==InventorySkin.item_preview(id) and box.items[0].treasure_revealed
		search.close_modal()
		search.open_container(box,"鉴定回归")
		check.call(displayed and not card.visible,"The appraisal frame opens the matching illustrated discovery for %s exactly once per physical item" % id)
		search.close_modal()
	search.free()


static func _loose_finds_and_splits(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(1709)
	var raid := TestRaid.new()
	host.add_child(raid)
	var player := raid.player
	var at := player.global_position + Vector2(0,-14)
	GameState.backpack.clear()
	var ore := WorldDrop.spawn(raid.entity_layer,raid.tile_world,at,"ore_gold")
	ore._physics_process(0.25)
	check.call(ore.is_queued_for_deletion() and GameState.discovered_items.has("ore_gold") and GameState.backpack.items[0].raid_count==1 and GameState.museum_collection.is_empty(),"Picking up physical ore discovers it while the extraction stamp is still pending")
	var sealed := ItemInstance.create("find_printer_slug",1,false,false)
	var drop := WorldDrop.spawn(raid.entity_layer,raid.tile_world,at+Vector2(70,0),sealed.def_id,1,sealed)
	drop._physics_process(0.25)
	drop.position = at
	drop._physics_process(0.01)
	check.call(drop.is_queued_for_deletion() and GameState.backpack.get_by_uid(sealed.uid)==sealed and not GameState.discovered_items.has(sealed.def_id) and not GameState.count_all_owned(sealed.def_id),"A sealed item reclaimed from the ground keeps its identity and stays unavailable for crafting")
	var red := ItemInstance.create("find_founder_watch")
	raid._field_treasure.reveal(red)
	check.call(red.treasure_revealed and GameState.discovered_items.has(red.def_id) and GameState.museum_collection.is_empty(),"Recognizing a field treasure grants discovery immediately and reserves its first-return stamp for extraction")
	var report := GameState.complete_raid_extraction("闸门",0,1,20)
	var saved := GameState.to_save_dict()
	saved.discovered_items.erase("ore_gold")
	GameState.load_save_dict(saved)
	check.call(report.finds.size()==1 and GameState.museum_collection.get("ore_gold")==1 and GameState.discovered_items.has("ore_gold") and not GameState.museum_collection.has(red.def_id),"An old museum entry restores discovery on load, while a seen treasure left in the mine keeps no stamp")
	seed(1709)
	var child: CaveEnemy
	for attempt in 24:
		var slime := CaveEnemy.spawn(raid.entity_layer,raid.tile_world,at+Vector2(72,0),"slime")
		slime.take_combat_hit(1000,0,6,Vector2.ZERO)
		for node in raid.entity_layer.get_children():
			if node is CaveEnemy and node.is_split_child:
				child = node
				break
		if child != null: break
	var before := raid.kills_count
	if child != null:
		child.take_combat_hit(1000,0,6,Vector2.ZERO)
		child._die()
	check.call(child != null and raid.kills_count==before+1,"A naturally split slime counts once in the raid even if the same death is processed twice")
	raid.free()


static func _standing_spot(raid: AbyssRaidScene, pos: Vector2, kind: String, id := "") -> bool:
	var cell := raid.tile_world.world_to_tile(pos)
	for y in range(cell.y-2,cell.y+4):
		for x in range(cell.x-3,cell.x+4):
			if not raid.tile_world.is_solid(x,y) and not raid.tile_world.is_platform(x,y): continue
			if raid.tile_world.is_solid(x,y-1) or raid.tile_world.is_solid(x,y-2): continue
			var torso := Vector2((x+0.5)*TileWorld.TILE_SIZE,y*TileWorld.TILE_SIZE-14)
			var target := raid._nearby_interaction(torso)
			if target.kind==kind and (id.is_empty() or target.data.get("id","")==id): return true
	return false
