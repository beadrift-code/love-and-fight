extends Node

var failures := 0
var preview := OS.get_environment("LAF_UI_PREVIEW")
var recording := not OS.get_environment("LAF_FIELD_UI_MOVIE").is_empty() or not preview.is_empty()


func snap(file: String) -> void:
	if preview.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(preview.path_join(file)) == OK, file)


func hold(frames: int) -> void:
	for i in (frames if recording else 2):
		await get_tree().process_frame


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func key(code: Key, down: bool, viewport: Viewport = null) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	if viewport is Window:
		event.window_id = (viewport as Window).get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		get_viewport().push_input(event, true)


func pad(code: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = down
	get_viewport().push_input(event, true)


func mouse(button: Control, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.pressed = down
	get_viewport().push_input(event, true)


func move_to(button: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = button.get_global_rect().get_center()
	event.relative = Vector2(3, 0)
	get_viewport().push_input(event, true)


func _ready() -> void:
	SaveSystem.save_path = "user://field_ui_test_%d.json" % OS.get_process_id()
	AudioManager.master_vol = 1
	AudioManager.sfx_vol = 0.9
	AudioManager.muted = false
	GameState.reset_new_game()
	GameState.prologue_seen = true
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	GameState.equip_item_instance("primary", gun)
	GameState.stash.add_item_auto("ore_iron", 3)
	GameState.gold = 3000
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await hold(12)
	estate.inv_modal.open_modal(false)
	var slot: EquipmentSlot = estate.inv_modal._slot_widgets.primary
	slot.grab_focus()
	key(KEY_ENTER, true)
	await hold(15)
	check(slot.item == gun and slot.find_children("*", "PopupMenu", false, false).is_empty(), "Hold should leave the weapon equipped")
	key(KEY_ENTER, false)
	await hold(36)
	check(estate.inv_modal._weapon_page.visible and estate.inv_modal._page_weapon == gun,
		"Release opens the equipped weapon's socket page")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	estate.inv_modal._unequip_slot("primary")
	await hold(35)
	check(GameState.equip_slots.primary == null and GameState.backpack.get_by_uid(gun.uid) == gun, "Unequip should transfer the same weapon")
	estate.inv_modal.close_modal()
	var shop := estate.shop_modal
	shop.open_shop("alchemy")
	if shop._section != "stock": shop._set_section("stock")
	await hold(32)
	var goods: ShopOfferTile = shop._tiles["pot_heal"]
	move_to(goods)
	await hold(12)
	mouse(goods, true)
	await hold(9)
	mouse(goods, false)
	await hold(27)
	await snap("merchant-tabs.png")
	var balance := GameState.gold
	var price := int(goods.offer.price)
	var stock := GameState.count_all_owned("pot_heal")
	move_to(shop._action)
	mouse(shop._action, true)
	await hold(10)
	check(GameState.gold == balance, "Holding Buy must not charge")
	mouse(shop._action, false)
	await hold(35)
	check(GameState.gold == balance - price and GameState.count_all_owned("pot_heal") == stock + 1, "One release buys exactly one potion")
	shop.close_modal()
	var bench := estate.workbench_modal
	bench._gear_uid = gun.uid
	bench.open_tab(0)
	await hold(32)
	var reforge: Button
	for button: Button in bench.find_children("*", "Button", true, false):
		if Loc.t(button.text) == Loc.t("普通重铸"): reforge = button
	check(reforge != null and not reforge.disabled, "Reforge is offered")
	if reforge:
		check(bench._forge_footer.is_ancestor_of(reforge) and not bench._scroll.is_ancestor_of(reforge), "Reforge controls stay outside the scroll view")
		reforge.grab_focus()
		await hold(18)
		await snap("workshop-tabs.png")
		var ore := GameState.count_all_owned("ore_iron")
		key(KEY_ENTER, true)
		await hold(10)
		check(GameState.count_all_owned("ore_iron") == ore, "Starting the hold must not spend")
		key(KEY_ENTER, false)
		check(GameState.count_all_owned("ore_iron") == ore, "A quick press and release must not spend")
		if recording: print("REFORGE HOLD FRAME ",Engine.get_process_frames())
		key(KEY_ENTER, true)
		await get_tree().create_timer(0.65).timeout
		key(KEY_ENTER, false)
		var focus := get_viewport().gui_get_focus_owner() as Button
		check(GameState.count_all_owned("ore_iron") == ore - 1 and not gun.affixes.is_empty() and focus != null and Loc.t(focus.text) == Loc.t("普通重铸"), "A complete hold reforges exactly once and preserves the active recipe")
		check(AudioManager._last_play_ms.has("sfx_reforge"), "Confirmed reforging plays its own recorded impact")
		await hold(56)
	bench.close_modal()
	estate.queue_free()
	await hold(2)
	GameState.current_raid_seed = 460541
	var raid: AbyssRaidScene = preload("res://scenes/world/abyss_raid.tscn").instantiate()
	add_child(raid)
	await hold(10)
	var chest: Dictionary
	for candidate: Dictionary in raid.chests:
		var contents: GridInventory = candidate.container
		if candidate.cat == "normal" and contents.items.size() >= 2:
			chest = candidate
			break
	if chest.is_empty(): chest = raid.chests.front()
	raid.player.position = chest.pos + Vector2(0, -8)
	raid.cam.reset_smoothing()
	raid._open_container(chest)
	var view = raid.loot_modal._box_view
	await hold(24)
	await hold(3)
	check(get_viewport().get_visible_rect().encloses(raid.loot_modal._panel.get_rect()), "The chest panel should settle inside the viewport after text wraps")
	view.grab_focus()
	var first: ItemInstance = view.selected_item()
	var other: ItemInstance = view.inventory.items[1]
	var offset: Vector2 = view.item_screen_center(other) - view.item_screen_center(first)
	var horizontal := JOY_BUTTON_DPAD_RIGHT if offset.x > 0 else JOY_BUTTON_DPAD_LEFT
	var vertical := JOY_BUTTON_DPAD_DOWN if offset.y > 0 else JOY_BUTTON_DPAD_UP
	var direction := horizontal if absf(offset.x) > absf(offset.y) else vertical
	pad(direction, true)
	pad(direction, false)
	var target: ItemInstance = view.selected_item()
	check(view.has_focus() and target != first, "D-pad should select another item inside the chest")
	if not target.searched:
		pad(JOY_BUTTON_A, true)
		pad(JOY_BUTTON_A, false)
	for i in 300:
		if target.searched: break
		await get_tree().process_frame
	await hold(14)
	var previous := target.count
	pad(JOY_BUTTON_A, true)
	await hold(9)
	check(view.inventory.get_by_uid(target.uid) == target, "Hold should keep the selected find in the chest")
	pad(JOY_BUTTON_A, false)
	await hold(32)
	check(view.inventory.get_by_uid(target.uid) == null or target.count < previous, "Release takes the selected find")
	raid.loot_modal.close_modal()
	var contents := GridInventory.new(1,1)
	var ore_stack := ItemInstance.create("ore_copper",3)
	contents.try_place_instance_auto(ore_stack)
	GameState.backpack = GridInventory.new(1,1)
	GameState.backpack.add_item_auto("ore_iron",1)
	GameState.rig_inv = GridInventory.new(1,1)
	var stack_limit := int(ItemDB.get_item(ore_stack.def_id).max_stack)
	GameState.rig_inv.add_item_auto(ore_stack.def_id,stack_limit-1)
	var loot := raid.loot_modal
	loot.open_container(contents,"测试容器")
	loot._take_all.pressed.emit()
	check(ore_stack.count == 2 and GameState.rig_inv.count_def(ore_stack.def_id)==stack_limit
		and "已取 1 件" in loot._notice.text and "剩 2 件" in loot._notice.text and view.has_focus(),
		"Collect all can partially fill the rig and reports both counts")
	loot._help.grab_focus()
	key(KEY_E,true)
	key(KEY_E,false)
	check(loot.visible,"An untargeted E press cannot close search")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(not loot.visible,"Cancel closes the search")
	GameState.equip_item_instance("primary",gun)
	var fitting := ItemInstance.create("mod_brass_shroud")
	var armory := GridInventory.new(3,2)
	armory.try_place_instance_auto(fitting)
	loot.open_container(armory,"军械箱")
	await hold(21)
	var chest_point := loot._box_view.item_screen_center(fitting)
	var held_gun := loot._weapons[0]
	if recording: print("CHEST FITTING FRAME ",Engine.get_process_frames())
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = chest_point
	get_viewport().push_input(down,true)
	await hold(9)
	check(TarkovGridView.drag_state.get("inst")==fitting,"Mouse press carries the identified fitting")
	move_to(held_gun)
	await hold(9)
	mouse(held_gun,false)
	await hold(32)
	check(gun.sockets.get("muzzle",{}).get("uid")==fitting.uid and armory.items.is_empty(),
		"One drag-release from army chest to gun attaches the same fitting without using pack space")
	if recording and loot._pointer._card.visible:
		check(not loot._pointer._card.get_global_rect().intersects(loot._panel.get_global_rect()),
			"Gun inspection remains beside the search panel")
	await snap("chest-fitting.png")
	await hold(53)
	loot.close_modal()
	SaveSystem.delete_save()
	if DisplayServer.get_name() == "headless":
		for voice in AudioManager.get_children():
			if voice is AudioStreamPlayer or voice is AudioStreamPlayer2D:
				voice.stop()
		await get_tree().create_timer(0.45, true, false, true).timeout
	print("FIELD UI: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)
