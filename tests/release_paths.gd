extends Node

var failures := 0
var checks := 0
var path := "user://release_paths_%d.json" % OS.get_process_id()
var bad := path.path_join("blocked.json")

func check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)

func _ready() -> void:
	await get_tree().process_frame
	SaveSystem.save_path = path
	GameState.reset_new_game()
	GameState.guide_state.story = {"stage":"done"}
	GameState.day = 19
	GameState.prologue_seen = true
	GameState.gold = 3200
	GameState.finale.kills.boss_warden = true
	var F := GameState.Finale
	GameState.prepare_night_raid(22)
	GameState.fail_raid_death("test",0,0,0)
	check(SaveSystem.load_game() and not F.commit("normal"),"Unlooted heart, failed expedition")
	GameState.safe_box.resize_grid(3,2)
	GameState.prepare_night_raid(23)
	check(GameState.safe_box.place_instance(ItemInstance.create(F.HEART,1,false,true),0,0,true), "Rotated heart fits the upgraded case")
	GameState.fail_raid_death("test",0,0,0)
	check(SaveSystem.load_game() and GameState.safe_box.count_def(F.HEART)==1 and not F.options().normal,"Defeat keeps the heart but cannot trigger an ending")
	GameState.prepare_night_raid(24)
	GameState.backpack.add_item_auto(FirstDay.CORE,1,false,true,true)
	GameState.complete_raid_extraction("test",0,0,0)
	check(SaveSystem.load_game() and F.options().normal,"Recovered heart and successful return")
	await verify_shortcuts()
	GameState.girls_state.vivian.affection = 800
	GameState.girls_state.vivian.status = "away"
	check(not F.options().vow,"An absent partner cannot qualify")
	GameState.last_raid_report = {}
	GameState.manor_decor.clear()
	GameState.placed_furniture.clear()
	var room := 0
	for girl in ["vivian","arachne","luna","ignis","celine"]:
		room+=1
		GameState.girls_state[girl].status="settled"
		GameState.girls_state[girl].lair_idx=room
		GameState.lair_rooms[room].unlocked=true
		GameState.lair_rooms[room].resident_id=girl
		for j in 5:
			GameState.manor_decor.append({"uid":-500-room*10-j,"furn_id":"furn_candelabra" if j==4 else "furn_coffin_bed","room_idx":room,"mx":[2,7,2,7,4][j],"my":[2,2,6,6,4][j],"turn":0})
	check(F.options().vow and not F.options()["true"],"Resident with her own five-star room")
	GameState.lair_rooms[1].resident_id="arachne"
	check(not F.options().vow,"Room occupancy must match")
	GameState.lair_rooms[1].resident_id="vivian"
	for kind in RaidRoutes.BOSS_OPEN_DAY: GameState.finale.kills[kind]=true
	check(not F.options()["true"],"Cannot skip the pedestal")
	check(GameState.mount_trophy_to_pedestal(F.HEART).ok and F.options()["true"],"Four kills, five rooms and the heart")
	var good := GameState.to_save_dict()
	GameState.business.arrears=2100
	check(not F.commit("true") and GameState.business.arrears==2100,"No automatic debt forgiveness")
	GameState.load_save_dict(good)
	SaveSystem.save_path = bad
	check(not F.commit("normal") and not GameState.seen_ending and GameState.gold==3200,"Rejected ending is retryable")
	SaveSystem.save_path = path
	for k in ["normal","vow","true"]:
		GameState.load_save_dict(good)
		var home := preload("res://scenes/world/homestead.tscn").instantiate()
		add_child(home)
		await get_tree().process_frame
		home.workbench_modal.open_gallery()
		check(not home.story_modal.visible and not GameState.seen_ending,"Choice is deferred until confirmation")
		check(press_action(home.workbench_modal._list_box,"终章") and home.workbench_modal.current_tab==5,"Open separate finale")
		var label := str({"normal":"买断债契","vow":"永夜誓约","true":"暗月庇护所"}[k])
		check(press_action(home.workbench_modal._list_box,label) and not GameState.seen_ending,"Select "+k)
		check(press_action(home.workbench_modal._list_box,"确认 · "),"Confirm "+k)
		check(home.story_modal.visible,"Explicit ending "+k)
		home.story_modal._finish_now()
		check(SaveSystem.load_game() and GameState.seen_ending and GameState.finale.choice==k and not F.commit(k),"Exactly one durable ending "+k)
		check(GameState.gold==(1700 if k=="normal" else 3200) and EstateBusiness.current_tax_target()==0,"Buyout and exemption")
		home.queue_free()
		await get_tree().process_frame
	GameState.reset_new_game()
	GameState.day=3
	GameState.gold=900
	GameState.stash.add_item_auto("ore_iron",2)
	var shop := ShopModal.new()
	add_child(shop)
	shop.open_shop("alchemy")
	shop._select("pot_heal")
	var count := GameState.count_all_owned("pot_heal")
	SaveSystem.save_path = bad
	shop._transact()
	check(GameState.gold==900 and GameState.count_all_owned("pot_heal")==count,"No partial purchase")
	var prior: Dictionary = GameState.equip_slots.primary.to_dict()
	check(not GameState.reforge_gear(GameState.equip_slots.primary,false).ok and GameState.gold==900 and GameState.equip_slots.primary.to_dict()==prior and GameState.count_all_owned("ore_iron")==2,"Forge rolls back")
	SaveSystem.save_path=path
	shop._select("pot_heal")
	shop._transact()
	check(SaveSystem.load_game() and GameState.gold==855 and GameState.count_all_owned("pot_heal")==count+1,"Purchased items committed")
	check(GameState.reforge_gear(GameState.equip_slots.primary,false).ok,"Forge commits")
	var roll: Dictionary = GameState.equip_slots.primary.to_dict()
	check(SaveSystem.load_game() and GameState.count_all_owned("ore_iron")==1 and GameState.equip_slots.primary.to_dict()==roll,"Reload keeps the roll")
	shop.queue_free()
	GameState.lair_rooms[1].unlocked = true
	GameState.lair_rooms[1].resident_id = "vivian"
	var old_comfort := int(GameState.evaluate_room(1).comfort)
	GameState.stash.add_item_auto(FirstDay.EGG,1)
	check(GameState.mount_trophy_to_pedestal(FirstDay.EGG).ok and SaveSystem.load_game() and GameState.evaluate_room(1).comfort==old_comfort+10,"Displayed egg improves Vivian's room")
	GameState.lair_rooms[1].resident_id="luna"
	check(GameState.evaluate_room(1).comfort==old_comfort and GameState.count_all_owned(FirstDay.EGG)==0,"No duplicate egg and no unrelated benefit")
	var ids := ItemDB.get_items_by_cat("loot")
	for i in 19: GameState.museum_collection[ids[i]]=1
	var radius := float(GameState.get_accessory_modifiers().fog_radius_bonus)
	GameState.museum_collection[ids[19]]=1
	check(is_equal_approx(GameState.get_accessory_modifiers().fog_radius_bonus,radius+0.05),"Survey milestone at 20 different finds")
	verify_demand()
	await old_chest()
	SaveSystem.delete_save()
	print("RELEASE PATHS | %d checks | %d failures" % [checks,failures])
	AudioManager.quit_game(1 if failures else 0)


func press_action(panel: Control, label: String) -> bool:
	for button: Button in panel.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and not button.disabled and button.text.begins_with(label):
			button.pressed.emit()
			return true
	return false


func verify_shortcuts() -> void:
	var snapshot := GameState.to_save_dict()
	for route in ["return","depart","auction"]:
		GameState.load_save_dict(snapshot)
		var home := preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
		add_child(home)
		await get_tree().process_frame
		var report := home.report_modal
		report._finish_reveal()
		if route=="depart":
			report._redeploy_btn.pressed.emit()
			check(home.departure_modal.visible,"Return shortcut reaches lift")
		elif route=="auction":
			check(report._auction_btn.is_visible_in_tree(),"Recovered auction item eligible")
			report._auction_btn.pressed.emit()
			check(home.auction_modal.visible,"Return shortcut reaches auction")
		else:
			report.close_modal()
		check(not report.visible and not home.story_modal.visible and SaveSystem.load_game()
			and not GameState.seen_ending and GameState.Finale.options().normal and EstateBusiness.current_tax_target()>0,
			"Ending stays pending after "+route)
		home.queue_free()
		await get_tree().process_frame


func verify_demand() -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(32)
	var sample := ""
	for id: String in ItemDB.get_items_by_cat("loot"):
		if id.begins_with("find_") and GameState.loot_buyback_price(id,"smith")>=10 and not EstateBusiness.is_featured(id):
			sample = id
			break
	check(not sample.is_empty() and GameState.backpack.add_item_auto(sample,1,false,true,true)==0,"Recovered sale specimen")
	if sample.is_empty(): return
	GameState.complete_raid_extraction("test",0,0,0)
	var amount := GameState.loot_buyback_price(sample,"smith")
	var shown := GameState.handle_return_finds(true)
	SaveSystem.save_path = bad
	check(not GameState.handle_return_finds(true,true,shown).saved and not GameState.business.has("recent_sales"),"Rejected receipt preserves demand")
	SaveSystem.save_path = path
	check(GameState.handle_return_finds(true,true,shown).saved and SaveSystem.load_game()
		and GameState.business.get("recent_sales",{}).get(sample,0)==1 and GameState.loot_buyback_price(sample,"smith")<amount,
		"Quick sale updates the same demand as shop sales")


func old_chest() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.prepare_night_raid(461406)
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame
	var chest: Dictionary = raid.chests[0]
	var full := GridInventory.new(5,3)
	for y in 3:
		for x in 5: full.place_instance(ItemInstance.create("ore_copper",1,false,false),x,y,false)
	chest.container = full
	raid._open_container(chest)
	check(raid.loot_modal.visible and full.count_def("ore_copper")==15 and full.count_def(FirstDay.CORE)==1,"Legacy full chest opens at once without losing items")
	raid.queue_free()
	get_tree().paused = false
	await get_tree().process_frame
