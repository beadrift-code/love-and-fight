extends "res://tests/expedition_flow.gd"

const HOME := "res://scenes/world/homestead.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"
const MINE := "res://scenes/world/abyss_raid.tscn"
const Layout := preload("res://scripts/world/manor_layout.gd")


func _pad_tap(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		get_viewport().push_input(event,true)


func _verify_supply_and_gear() -> void:
	var tools := GridInventory.new(6,4)
	_check(tools.issue_lockpicks(3)==0 and tools.split_stack(tools.items[0].uid),"Split issued supplies")
	var stash := GameState.stash
	var piece: ItemInstance = tools.items.back()
	_check(tools.transfer_to(piece,stash)==1,"Warehouse transfer preserves the issued stack")
	var stored := stash.get_by_uid(piece.uid)
	_check(stored.issued and EstateBuyback.quote("smith",0,stored.uid).is_empty(),"No warehouse buyback for issued supplies")
	var restored := ItemInstance.from_dict(stored.to_dict())
	_check(restored.issued and restored.unit_value()==0,"Save preserves supply origin")
	tools.add_item_auto("item_lockpick",1,true)
	var retail: ItemInstance = tools.items.back()
	_check(not retail.issued and retail.count==1 and not retail.can_stack_with(restored),"Insured retail stock stays separate")
	_check(GameState.merchant_buyback_price(retail.def_id,"smith",retail)>0,"Retail buyback remains available")
	stash.remove_by_uid(stored.uid)
	var gear := GameState.equip_slots
	var coat: ItemInstance = gear.armor
	var initial := coat.durability
	coat.durability = coat.get_max_durability()*0.21
	_check(not GameState.apply_armor_wear(coat.get_max_durability()*0.03).is_empty(),"Warn on low condition")
	_check(GameState.apply_armor_wear(0.01).is_empty(),"Do not repeat the warning every hit")
	_check("身甲破损" in GameState.apply_armor_wear(9999),"Name the damaged piece")
	coat.durability = initial
	_check(InventorySkin.item_icon("wpn_scattergun") != InventorySkin.item_icon("wpn_hcan_t4_mortar"),"Separate inventory art for tier four variants")


func _run() -> void:
	reparent(get_tree().root)
	SaveSystem.save_path = "user://audit_regression_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	_verify_supply_and_gear()
	for binding in [["jump",JOY_BUTTON_X],["use_medicine",JOY_BUTTON_DPAD_DOWN],["grapple",JOY_BUTTON_DPAD_LEFT],["reload",JOY_BUTTON_DPAD_UP],["swap_weapon",JOY_BUTTON_DPAD_RIGHT],["place_rope",JOY_BUTTON_LEFT_STICK]]:
		var sample := InputEventJoypadButton.new()
		sample.device=2
		sample.button_index=binding[1]
		sample.pressed=true
		_check(sample.is_action_pressed(binding[0]),"Controller mapping: "+binding[0])
	for binding in [["move_left",KEY_LEFT],["move_right",KEY_RIGHT],["move_up",KEY_UP],["move_down",KEY_DOWN],["jump",KEY_SPACE]]:
		var key := InputEventKey.new()
		key.keycode=binding[1]
		_check(InputMap.event_is_action(key,binding[0]),"Mapped action "+binding[0])
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.day = 12
	GameState.gold = 3100
	_check(SaveSystem.save_game(),"Seed a readable day-12 save")
	GameState.gold += 100
	_check(SaveSystem.save_game() and SaveSystem.has_backup(),"Retain the previous checkpoint")
	var original := GameState.to_save_dict()
	var backup := FileAccess.get_file_as_string(SaveSystem.save_path+".bak")
	var legacy := original.duplicate(true)
	legacy.erase("contracts")
	_check(GameState.load_save_dict(legacy) and GameState.contracts.size()==6,"Legacy save without jobs migrates")
	var older := GameState.to_save_dict()
	for mutation in [{"version":999}, {"guide_state":{"completed_steps":"damaged"}}, {"contracts":[]},
			{"contracts":{"smith0":[]}}, {"contracts":{"smith0":{"progress":[]}}}, {"business":{"auction":{"active":true}}},
			{"stash":[{"def_id":"case_medical","contents":[false]}]}, {"tax_checkpoint":{"bill_day":30,"state":{"day":1}}},
			{"stash":[{"def_id":"case_medical","contents":[{"def_id":"pot_heal","count":9999}]}]},
			{"business":{"visitor":{"found":true}}}, {"business":{"visitor":{"patron":{"portrait":9999}}}},
			{"manor_decor":[{"mx":{}}]}, {"last_raid_report":{"finds":[false]}},
			{"guide_state":{"story":{"stage":"missing"}}}, {"date_bonuses":{"speed_bonus":[]}},
			{"last_raid_report":{"finds":[{"auction_received":{"8":[]}}]}}, {"business":{"visitor":{"found":[8]}}},
			{"merchant_spent":{"smith":[]}}, {"safe_box_size":[0,{}]}, {"stash":original.backpack}]:
		var invalid := original.duplicate(true)
		invalid.merge(mutation,true)
		invalid.day = 20
		invalid.gold = 4213
		var file := FileAccess.open(SaveSystem.save_path,FileAccess.WRITE)
		file.store_string(JSON.stringify(invalid))
		file.close()
		_check(not SaveSystem.load_game() and not SaveSystem.save_game(),"Unsupported or malformed progress cannot be loaded or overwritten")
		_check(not SaveSystem.save_game() and FileAccess.get_file_as_string(SaveSystem.save_path)==JSON.stringify(invalid)
			and FileAccess.get_file_as_string(SaveSystem.save_path+".bak")==backup and GameState.to_save_dict()==older,
			"Rejected save preserves live state, main and backup on repeated attempts")
	var corrupt := FileAccess.open(SaveSystem.save_path,FileAccess.WRITE)
	corrupt.store_string('{"day":12,')
	corrupt.close()
	get_tree().change_scene_to_file(MENU)
	var menu := await _wait_scene(MENU)
	_pad_tap(JOY_BUTTON_A)
	var notice := menu.get_child(-1) as CenterContainer
	_check(notice != null and notice.visible and get_tree().current_scene == menu,"Continue explains failure and stays on the menu")
	_check(not SaveSystem.save_game() and FileAccess.get_file_as_string(SaveSystem.save_path)=='{"day":12,',"Automatic writes leave the damaged file byte-for-byte intact")
	if notice == null: return _finish()
	var restore := notice.find_child("RestoreBackup",true,false) as Button
	_check(restore != null and not restore.has_focus(),"Backup restoration requires an explicit choice")
	if restore==null: return _finish()
	restore.grab_focus()
	_pad_tap(JOY_BUTTON_A)
	var home := await _wait_scene(HOME) as HomesteadScene
	if home == null: return _finish()
	_check(GameState.day == 12 and GameState.gold == 3100 and SaveSystem.load_game(),"Restore the real backup from the menu")
	var path := SaveSystem.save_path
	var archived := DirAccess.open(path.get_base_dir()).get_files()
	var has_original := false
	for name in archived:
		if name.begins_with(path.get_file()+".archived-"):
			has_original = FileAccess.get_file_as_string(path.get_base_dir().path_join(name)) == '{"day":12,'
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path.get_base_dir().path_join(name)))
	_check(has_original,"Recovery archives the exact damaged bytes")
	_daytime(home)
	var disk := FileAccess.get_file_as_string(path)
	for hs in home._hotspots:
		if hs.kind == "raid_elevator": home.player.position = hs.pos + Vector2(0,16)
	home._process(0)
	_pad_tap(JOY_BUTTON_A)
	_check(home.departure_modal.visible,"Gamepad opens the elevator in the world")
	GameState.equip_slots.primary = null
	var fare := GameState.departure_quote("crypt")
	var wallet := GameState.gold
	SaveSystem.save_path = path.path_join("blocked.json")
	home.launch_night_raid(7301,"crypt")
	await get_tree().process_frame
	_check(get_tree().current_scene == home and home.departure_modal.visible and "存档失败" in home.departure_modal._readiness.text,"Failed departure stays at the lift with a visible error")
	_check(GameState.gold == wallet and FileAccess.get_file_as_string(path) == disk,"Failed departure preserves fare and disk")
	SaveSystem.save_path = path
	home.launch_night_raid(7301,"crypt")
	var raid := await _wait_scene(MINE) as AbyssRaidScene
	if raid == null: return _finish()
	_check(GameState.gold == wallet-int(fare.fee) and is_equal_approx(GameState.raid_run_buffs.speed_bonus,0.10),"Deployment charges once and activates the date bonus")
	var slime := CaveEnemy.new()
	slime.kind="slime"
	slime.tile_world=raid.tile_world
	_check(slime.can_split(),"Slimes still split outside the rescue bridge")
	slime.is_split_child=true
	_check(not slime.can_split(),"Split offspring cannot split again")
	slime.free()
	_test_trap(raid)
	_test_pad_chest(raid)
	_set_up_rounds()
	GameState.backpack.add_item_auto("ore_iron",3,false,true,true)
	var checkpoint := FileAccess.get_file_as_string(path)
	SaveSystem.save_path = path.path_join("blocked.json")
	var cart: Dictionary = raid.extractions.filter(func(site): return site.id == "ext_rail")[0]
	raid.player.position = cart.pos
	AudioManager._last_play_ms.erase("sfx_extract_done")
	var boarding_coins := GameState.gold
	_pad_tap(JOY_BUTTON_A)
	_check(cart.active,"Gamepad starts the real cart countdown")
	raid._update_extractions_and_prompts(float(cart.duration)+0.1)
	await _retry_return(raid,true,path,checkpoint)
	home = await _wait_scene(HOME) as HomesteadScene
	if home == null: return _finish()
	var report := GameState.last_raid_report
	_check(report.exit_fee == cart.fare and GameState.gold == boarding_coins-int(cart.fare),"Repeated saving does not charge the cart twice")
	_check(home.report_modal.visible and GameState.day == 13 and report.extracted,"The saved success receipt advances one day")
	var bullets := 0
	for entry in report.finds:
		if entry.id == "ammo_lead": bullets += int(entry.qty)
	_check(bullets == 2,"Only the two recovered mine rounds appear in the appraisal")
	_check(GameState.blood_feast_hp_bonus == 0 and GameState.date_bonuses.is_empty(),"Daily assistance and date bonus expire after the raid")
	var before := GameState.gold
	home.report_modal._sell.grab_focus()
	_pad_tap(JOY_BUTTON_A)
	_check(home.report_modal.has_node("SaleConfirmation") and GameState.gold == before,"Gamepad opens a sale without transferring goods")
	_pad_tap(JOY_BUTTON_DPAD_RIGHT)
	_pad_tap(JOY_BUTTON_A)
	_check(GameState.gold > before and SaveSystem.load_game() and GameState.is_guide_step_done("sell_loot"),"Selling on the receipt saves money and tutorial progress together")
	_pad_tap(JOY_BUTTON_B)
	_check(not home.report_modal.visible,"Gamepad acknowledges the saved return")
	home.launch_night_raid(7301,"shallow")
	raid = await _wait_scene(MINE) as AbyssRaidScene
	if raid == null: return _finish()
	GameState.backpack.add_item_auto("ore_iron",4,false,true,true)
	GameState.safe_box.clear()
	GameState.safe_box.add_item_auto("find_spur_gear",1,false,true,true)
	checkpoint = FileAccess.get_file_as_string(path)
	SaveSystem.save_path = path.path_join("blocked.json")
	GameState.hp = 1
	raid.player._invuln_timer = 0
	raid.player.take_ballistic_damage(1000,0,6,Vector2.ZERO,"致命毒镖",null,PlayerSide.Impact.NORMAL,Vector2.LEFT,WeaponVfx.Strike.PLAIN,12.0)
	await _retry_return(raid,false,path,checkpoint)
	home = await _wait_scene(HOME) as HomesteadScene
	if home == null: return _finish()
	_check(home.report_modal.visible and SaveSystem.load_game() and GameState.day == 14 and not GameState.last_raid_report.extracted
		and GameState.poison_time == 0 and GameState.last_raid_report.lost_value > 0 and GameState.safe_box.count_def("find_spur_gear") == 1 and GameState.backpack.count_def("ore_iron") == 0,
		"Reload preserves one defeat, its losses and protected valuables")
	print("AUDIT REGRESSION | %d checks | %d failures" % [_checks,_failures])
	_finish()


func _retry_return(raid: AbyssRaidScene, success: bool, path: String, checkpoint: String) -> void:
	var day := 12 if success else 13
	var retry := raid.get_child(-1) as AcceptDialog
	_check(get_tree().paused and get_tree().current_scene == raid and retry != null and retry.visible and GameState.day == day and GameState.last_raid_report.is_empty(),"Saving failure blocks display of the result and advancement")
	if retry == null: return
	if success:
		_check(not AudioManager._last_play_ms.has("sfx_extract_done") and not GameState.is_guide_step_done("extract_loot"),"Failed extraction save cannot grant the step or play a success chime")
	retry.confirmed.emit()
	_check(GameState.day == day and retry.visible and FileAccess.get_file_as_string(path) == checkpoint,"A second failed write leaves the checkpoint intact")
	SaveSystem.save_path = path
	retry.confirmed.emit()
	_check(not get_tree().paused and GameState.pending_raid_settlement.is_empty(),"Successful retry consumes the deferred result")
	await get_tree().process_frame


func _daytime(home: HomesteadScene) -> void:
	home.manor.open()
	_pad_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(home.inv_modal.visible and home.manor.visible,"Manor pack via shoulder")
	_pad_tap(JOY_BUTTON_B)
	_check(not home.inv_modal.visible and home.manor.visible,"Return to room without leaving house")
	_pad_tap(JOY_BUTTON_BACK)
	_check(home.map_overlay.full_map_open,"Manor map via Back")
	_pad_tap(JOY_BUTTON_B)
	_pad_tap(JOY_BUTTON_START)
	_check(home.pause_modal.visible and not home.map_overlay.full_map_open,"Manor pause after map closes")
	_pad_tap(JOY_BUTTON_B)
	home.manor.close()
	var bed: Dictionary = Layout.pieces(1).filter(func(piece): return piece.furn_id == Layout.BED)[0]
	_check(GameState.evaluate_room(1).has_bed and GameState.can_girl_move_into_room("vivian",1).ok,"The visible guest bed counts at invitation time")
	bed.room_idx = 0
	_check(not GameState.evaluate_room(1).has_bed,"Moving the fixture changes the original room's eligibility")
	bed.room_idx = 1
	GameState.invite_girl_to_settle("vivian")
	var date := GameState.trigger_furniture_date("vivian",true)
	var aid := GameState.claim_girl_daily_assist("vivian")
	var hp := GameState.get_max_hp()
	SaveSystem.save_game()
	GameState.reset_new_game()
	_check(SaveSystem.load_game() and date.ok and aid.ok and GameState.get_max_hp() == hp and not GameState.claim_girl_daily_assist("vivian").ok and GameState.evaluate_room(1).has_bed,"Room, assistance and the claimed flag survive reloading")
	GameState.girls_state.vivian.affection = 900
	GameState.girls_state.ignis.pact_unlocked = true
	GameState.set_secondary_partner("ignis")
	home.romance_modal.open_for_girl("ignis")
	home.romance_modal._set_mode(2)
	_press(home.romance_modal,"设为主契约")
	home.romance_modal.close_modal()
	_check(GameState.active_partner_id=="ignis" and GameState.secondary_partner_id=="vivian","Promoting the secondary pact exchanges both partners")
	var state := GameState.to_save_dict()
	GameState.day = 7
	var visitor := EstateBusiness.visitor()
	GameState.safe_box.add_item_auto(visitor.id,1)
	var initial := GameState.gold
	EstateBusiness.visit_action("deal")
	_check(GameState.gold == initial+int(visitor.offer) and GameState.safe_box.count_def(visitor.id)==0,"A buyer takes the identified item from the safe and pays once")
	GameState.load_save_dict(state)
	SaveSystem.save_game()


func _set_up_rounds() -> void:
	GameState.equip_slots.primary = ItemInstance.create("wpn_mlock_t5_dragoon",1,true)
	GameState.rig_inv.clear()
	GameState.backpack.clear()
	GameState.primary_mag = {"count":0,"ammo_id":"ammo_lead"}
	GameState.rig_inv.add_item_auto("ammo_lead",2)
	GameState.rig_inv.add_item_auto("ammo_lead",3,false,true,true)
	var loaded := GameState.reload_primary_weapon()
	_check(loaded.ok and GameState.primary_mag.raid_count == 3,"Mixed home and mine rounds keep their origin when loaded")
	GameState.take_magazine_rounds(GameState.primary_mag,1)
	var swap := GameState.change_equipped("primary",null)
	_check(swap.ok and GameState.rig_inv.count_def("ammo_lead")==4 and GameState.rig_inv.items[0].raid_count==2,"Firing and unloading conserve the remaining mine rounds")
	var loose := GameState.rig_inv.items[0]
	var one := loose.split_off(1)
	GameState.rig_inv.remove_by_uid(loose.uid)
	GameState.rig_inv.try_place_instance_auto(one)
	GameState.change_equipped("primary", swap.previous)
	GameState.reload_primary_weapon()
	GameState.rig_inv.try_place_instance_auto(loose)
	_check(GameState.primary_mag.raid_count == 1 and loose.raid_count == 1,"The final receipt includes a found round in the magazine and another still loose")


func _test_pad_chest(raid: AbyssRaidScene) -> void:
	var locked := {"kind":"chest","data":{"locked":true}}
	_check(raid._costly(locked) and not raid._costly({"kind":"chest","data":{"locked":false}}),"Only unlocking a chest spends a resource")
	_check(raid._costly({"kind":"exit","data":{"kind":"paid_cart"}}) and not raid._costly({"kind":"exit","data":{"kind":"vent"}}),"Free exits do not incur the paid interaction hold")
	raid._risk_hold={"kind":"chest","data":locked.data,"device":-1,"elapsed":.33}
	_check(not raid._advance_risk_hold(locked,.05) and raid._risk_hold.is_empty(),"Release before confirmation cancels the charge")
	GameState.backpack.clear()
	for chest in raid.chests:
		if chest.locked or chest.container.items.is_empty(): continue
		raid.player.position = chest.pos + Vector2(0,14)
		if raid._nearby_interaction(chest.pos).kind != "chest": continue
		_pad_tap(JOY_BUTTON_A)
		_check(raid.loot_modal.visible,"Gamepad opens a physical mine chest")
		var target := raid.loot_modal._box_view.selected_item()
		if target == null: return
		_pad_tap(JOY_BUTTON_A)
		raid.loot_modal._process(raid.loot_modal._search_dur+0.1)
		if chest.container.get_by_uid(target.uid) != null: _pad_tap(JOY_BUTTON_A)
		_check(chest.container.get_by_uid(target.uid)==null and GameState.count_carried_item(target.def_id)>0,"Gamepad confirms and collects an identified item")
		var carried: ItemInstance = GameState.backpack.items.front()
		var grid := raid.loot_modal._bp_view
		_check(grid is LootContentsView and grid.focus_mode==Control.FOCUS_ALL and raid.loot_modal._sb_view.focus_mode==Control.FOCUS_ALL,"Pack and secure grids are navigable in loot view")
		var original := carried.to_dict()
		grid.grab_focus()
		grid.select_item(carried)
		_pad_tap(JOY_BUTTON_RIGHT_STICK)
		_check(TarkovGridView.drag_state.get("inst")==carried,"Pad carries from the real chest panel")
		raid._show_incoming(Vector2.LEFT)
		_check(TarkovGridView.drag_state.is_empty() and original==carried.to_dict(),"Damage safely releases pad carry for one-tap exit")
		grid._handle_left_click(carried.gx,carried.gy)
		raid._show_incoming(Vector2.LEFT)
		_check(not TarkovGridView.drag_state.is_empty() and raid._flash_time>0 and raid._flash_direction==Vector2.LEFT,"Hit shows direction without swallowing drag")
		_pad_tap(JOY_BUTTON_B)
		raid._sync_locks()
		_check(not raid.loot_modal.visible and not raid.player.controls_locked and TarkovGridView.drag_state.is_empty(),"One cancel returns control after a hit")
		_check(GameState.backpack.get_by_uid(carried.uid)==carried and original==carried.to_dict(),"Dragged item remains intact after hit and close")
		return
	_check(false,"Missing accessible chest fixture")


func _test_trap(raid: AbyssRaidScene) -> void:
	var trap: Dictionary = raid.dart_traps[0]
	raid.player.position = trap.pos
	GameState.poison_time = 0.0
	raid._process(0.01)
	_check(GameState.poison_time==0,"Triggering the dart plate does not apply poison")
	for child in raid.entity_layer.get_children():
		if child is Projectile and child.poison_seconds > 0:
			child.tile_world = null
			child.position = raid.player.position+Vector2(0,-16)
			raid.player._invuln_timer = 0.0
			child._physics_process(0)
			_check(GameState.poison_time==12.0,"A damaging dart hit applies twelve seconds of poison")
			return
	_check(false,"The pressure plate did not spawn a dart")
