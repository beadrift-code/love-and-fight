extends Node

var failures := 0
var preview := OS.get_environment("LAF_UI_PREVIEW")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _hold(frames: int) -> void:
	for i in (frames if DisplayServer.get_name() != "headless" else 2):
		await get_tree().process_frame


func _snap(name_: String) -> void:
	if preview.is_empty(): return
	await RenderingServer.frame_post_draw
	if name_ == "menu": print("UI CAPTURE | window ", DisplayServer.window_get_size(), " | viewport ", get_viewport().get_visible_rect().size)
	_check(get_viewport().get_texture().get_image().save_png(preview.path_join(name_ + ".png")) == OK, name_)


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = at
	event.pressed = down
	get_viewport().push_input(event, true)


func _motion(at: Vector2, held := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.relative = Vector2(2, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	get_viewport().push_input(motion, true)


func _pad(code: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = down
	get_viewport().push_input(event, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path = "user://ui_rehearsal_%d.json" % OS.get_process_id()
	AudioManager.master_vol = 1.0
	AudioManager.sfx_vol = 0.9
	AudioManager.muted = false
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.day = 3
	var menu := preload("res://scenes/ui/main_menu.tscn").instantiate()
	add_child(menu)
	await _hold(20)
	var first := get_viewport().gui_get_focus_owner() as Button
	_check(first != null and first.text == "新的领地", "Opening focus should land on the first available action")
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	await _hold(12)
	_check(get_viewport().gui_get_focus_owner() != first, "D-pad should move menu focus")
	_check(AudioManager._last_play_ms.has("sfx_ui_focus"), "Focus should play a tick")
	_pad(JOY_BUTTON_DPAD_UP, true)
	_pad(JOY_BUTTON_DPAD_UP, false)
	await _hold(12)
	await _snap("menu")
	menu.queue_free()
	await _hold(2)
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await _hold(20)
	estate.inv_modal.open_modal(true)
	await _hold(22)
	var pack_grid := estate.inv_modal._bp_view
	_check(pack_grid.has_focus() and pack_grid.selected_item() != null, "Opening the pack selects the first carried item")
	var help := estate.inv_modal._help
	var center := help.get_global_rect().get_center()
	help.disabled = true
	_mouse(center, true)
	_mouse(center, false)
	_check(not AudioManager._last_play_ms.has("sfx_ui_detent") and not help.button_pressed, "Disabled buttons should be silent and inert")
	help.disabled = false
	_motion(center)
	_mouse(center, true)
	await _hold(7)
	_check(not help.button_pressed, "Toggle must wait for release")
	_check(AudioManager._last_play_ms.has("sfx_ui_detent"), "Down should engage the detent")
	_mouse(center, false)
	_check(help.button_pressed, "Mouse release should activate help")
	await _hold(14)
	await _snap("pack")
	_mouse(center, true)
	var outside := help.get_global_rect().end + Vector2(12, 12)
	_motion(outside, true)
	_mouse(outside, false)
	_check(help.button_pressed, "Dragging off the button should cancel")
	help.button_pressed = false
	pack_grid.grab_focus()
	var selected := pack_grid.selected_item()
	_pad(JOY_BUTTON_A, true)
	_pad(JOY_BUTTON_A, false)
	await _hold(3)
	var items_menu: PopupMenu
	for child in pack_grid.get_children():
		if child is PopupMenu: items_menu = child
	_check(items_menu != null and items_menu.visible, "Confirm opens the focused item's actions")
	if items_menu != null:
		items_menu.hide()
		await _hold(3)
		_check(pack_grid.has_focus() and pack_grid.selected_item() == selected, "Closing item actions restores the same grid slot")
	await _snap("pack-slot-focus")
	_pad(JOY_BUTTON_B, true)
	_pad(JOY_BUTTON_B, false)
	_check(not estate.inv_modal.visible, "Pad back should close inventory")
	estate.pause_modal.open_modal()
	await _hold(22)
	_check(estate.pause_modal._resume_btn.has_focus(), "Pause should focus resume")
	_check("LB" in estate.pause_modal._pages.tabs[0].text and not "K" in estate.pause_modal._moves_focus.text, "Pause labels follow controller")
	var drift := InputEventMouseMotion.new()
	drift.relative = Vector2(1,0)
	get_viewport().push_input(drift, true)
	_check(UiFeedback.active_pad >= 0, "A one-pixel drift does not steal controller focus")
	await _snap("pause")
	estate.pause_modal._pages.set_page(true)
	await _hold(15)
	await _snap("settings")
	estate.pause_modal._pages.set_page(false)
	estate.pause_modal._resume_btn.grab_focus()
	await _hold(12)
	_pad(JOY_BUTTON_A, true)
	await _hold(8)
	_check(estate.pause_modal.visible, "Holding accept should keep the pause menu open")
	_pad(JOY_BUTTON_A, false)
	await _hold(8)
	_check(not estate.pause_modal.visible, "Releasing accept should resume")
	GameState.stash.add_item_auto("find_royal_orrery", 1)
	estate.auction_modal.open_modal()
	await _hold(30)
	var card := estate.auction_modal._shelf.get_child(0) as Button
	center = card.get_global_rect().get_center()
	_motion(center)
	_check(not "LB" in estate.pause_modal._pages.tabs[0].text and UiFeedback.active_pad < 0, "Pointer restores keyboard labels")
	await _hold(10)
	var before: Image
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		before=get_viewport().get_texture().get_image()
	var selections: Array[int]=[]
	card.pressed.connect(func():selections.append(1))
	_mouse(center, true)
	await _hold(10)
	_check(estate.auction_modal.phase == AuctionModal.Phase.WELCOME, "Holding auction card should not select yet")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var held := get_viewport().get_texture().get_image()
		var rect := Rect2i(card.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,card.size))
		var k := float(held.get_width())/get_viewport().get_visible_rect().size.x
		var area := Rect2i(Vector2(rect.position)*k,Vector2(rect.size)*k).grow(-roundi(7*k))
		var shifted := 0
		var still := 0
		for x in range(area.position.x,area.end.x):
			for y in range(area.position.y,area.end.y):
				var px := before.get_pixel(x,y)
				var down := held.get_pixel(x,y+roundi(2*k))
				var here := held.get_pixel(x,y)
				var a := Vector3(px.r,px.g,px.b)
				var d := a.distance_squared_to(Vector3(down.r,down.g,down.b))
				var zero := a.distance_squared_to(Vector3(here.r,here.g,here.b))
				if d+.003<zero: shifted+=1
				if zero+.003<d: still+=1
		print("CARD SHIFT ",shifted," static ",still)
		_check(shifted>20 and shifted>still, "Card art should travel with the pressed face")
	await _snap("counter")
	_check(selections.is_empty() and card.button_pressed,"Still held before mouse up")
	_motion(center,true)
	_mouse(center, false)
	await _hold(30)
	print("CARD RELEASE ",selections.size()," phase ",estate.auction_modal.phase)
	_check(selections.size()==1 and estate.auction_modal.phase == AuctionModal.Phase.PREPARE, "Release should open pricing once")
	await _snap("price")
	estate.auction_modal.close_modal()
	SaveSystem.delete_save()
	if DisplayServer.get_name() == "headless":
		for voice: AudioStreamPlayer in AudioManager.get_children():
			voice.stop()
		await get_tree().create_timer(0.4, true, false, true).timeout
	print("UI CONTROLS: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)
