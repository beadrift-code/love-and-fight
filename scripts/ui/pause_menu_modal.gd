class_name PauseMenuModal
extends CanvasLayer
## 局内系统暂停 / 退出菜单（严格复用 InventorySkin 原生像素框体与配色，Esc 或点击左下角「菜单」呼出）

signal closed

var is_raid_mode: bool = false

var _info_lbl: Label = null
var _resume_btn: Button
var _previous_focus: Control
var _menu_btn: Button = null
var _quit_btn: Button = null
var _volume_labels: Dictionary = {}
var _meters: Dictionary = {}
var _confirm_action: String = ""  # "" | "menu" | "quit"


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.08, 0.52)
	dim.gui_input.connect(_on_backdrop_input)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := InventorySkin.panel()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -132
	panel.offset_right = 132
	panel.offset_top = -104
	panel.offset_bottom = 104

	var body := InventorySkin.column(panel, 6)

	var header := InventorySkin.row(body, 5)
	InventorySkin.label(header, "系统菜单", InventorySkin.GOLD)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	var x_btn := InventorySkin.action(header, "×", close_modal)
	x_btn.tooltip_text = "继续游戏 · Esc"

	InventorySkin.rule(body)

	_info_lbl = InventorySkin.label(body, "", InventorySkin.SILVER)
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_volume_row(body, "音乐", "bgm")
	_volume_row(body, "音效", "sfx")

	InventorySkin.rule(body)

	_resume_btn = InventorySkin.action(body, "继续游戏", close_modal)
	_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume_btn.custom_minimum_size = Vector2(0, 22)

	_menu_btn = InventorySkin.action(body, "保存并返回主菜单", _on_return_main_menu)
	_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_btn.custom_minimum_size = Vector2(0, 22)

	_quit_btn = InventorySkin.action(body, "退出游戏", _on_quit_game)
	_quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quit_btn.custom_minimum_size = Vector2(0, 22)


	for caption in body.find_children("*", "Label", true, false) + body.find_children("*", "Button", true, false):
		InventorySkin.menu_caption(caption)


func _volume_row(body: Control, caption: String, channel: String) -> void:
	var row := InventorySkin.row(body, 4)
	var label := InventorySkin.label(row, caption, InventorySkin.SILVER)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var meter := Control.new()
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.custom_minimum_size = Vector2(79, 8)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(meter)
	_meters[channel] = meter
	meter.draw.connect(_draw_meter.bind(meter, channel))
	_volume_key(row, "−", "降低" + caption, channel, -0.15)
	var value := InventorySkin.label(row, "", InventorySkin.GOLD)
	value.custom_minimum_size.x = 32
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_volume_labels[channel] = value
	_volume_key(row, "+", "提高" + caption, channel, 0.15)


func _volume_key(row: Control, glyph: String, caption: String, channel: String, step: float) -> void:
	var button := InventorySkin.action(row, glyph, _step_volume.bind(channel, step))
	button.custom_minimum_size = Vector2(24, 18)
	button.accessibility_name = caption
	button.tooltip_text = caption


func _draw_meter(meter: Control, channel: String) -> void:
	var level := AudioManager.bgm_vol if channel == "bgm" else AudioManager.sfx_vol
	for i in 10:
		var rect := Rect2(i * 8, 1, 7, 6)
		meter.draw_rect(rect, InventorySkin.WELL)
		var filled := roundi(7 * clampf(level * 10 - i, 0.0, 1.0))
		if filled > 0:
			meter.draw_rect(Rect2(rect.position, Vector2(filled, 6)), Color("#a0805d"))
			meter.draw_rect(Rect2(rect.position, Vector2(filled, 1)), InventorySkin.GOLD)


func _exit_tree() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false


func open_modal(raid_mode: bool = false) -> void:
	is_raid_mode = raid_mode
	_confirm_action = ""
	_refresh_labels()
	_previous_focus = get_viewport().gui_get_focus_owner()
	show()
	_resume_btn.grab_focus()
	if not DisplayServer.get_name().contains("headless"):
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	if get_tree() != null:
		get_tree().paused = true


func close_modal() -> void:
	if not visible:
		return
	_confirm_action = ""
	hide()
	if get_tree() != null:
		get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func _refresh_labels() -> void:
	for channel: String in _volume_labels:
		var level := AudioManager.bgm_vol if channel == "bgm" else AudioManager.sfx_vol
		_volume_labels[channel].text = "%d%%" % roundi(level * 100)
		_meters[channel].queue_redraw()
	if _info_lbl == null:
		return
	if is_raid_mode:
		_info_lbl.text = "第 %d 夜 · 永夜矿渊（直接离开将放弃本趟探险）" % GameState.day
		_info_lbl.add_theme_color_override("font_color", InventorySkin.DANGER)
		_menu_btn.text = "确认放弃矿渊并返回主菜单？" if _confirm_action == "menu" else "放弃矿渊 · 返回主菜单"
		_quit_btn.text = "确认放弃矿渊并退出桌面？" if _confirm_action == "quit" else "放弃矿渊 · 退出游戏"
	else:
		_info_lbl.text = "第 %d 天 · 灰鸦领地（离开时将自动存档）" % GameState.day
		_info_lbl.add_theme_color_override("font_color", InventorySkin.SAFE)
		_menu_btn.text = "保存并返回主菜单"
		_quit_btn.text = "保存并退出游戏"


func _step_volume(channel: String, delta: float) -> void:
	if channel == "bgm":
		AudioManager.set_volumes(AudioManager.master_vol, AudioManager.bgm_vol + delta, AudioManager.sfx_vol)
	else:
		AudioManager.set_volumes(AudioManager.master_vol, AudioManager.bgm_vol, AudioManager.sfx_vol + delta)
		AudioManager.play_sfx("sfx_ui_click", -5.0, 0.04, 0)
	_refresh_labels()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_modal()


func _on_return_main_menu() -> void:
	if is_raid_mode and _confirm_action != "menu":
		_confirm_action = "menu"
		_refresh_labels()
		return
	if not is_raid_mode:
		SaveSystem.save_game()
	if get_tree() != null:
		get_tree().paused = false
		get_tree().call_deferred("change_scene_to_file", "res://scenes/ui/main_menu.tscn")


func _on_quit_game() -> void:
	if is_raid_mode and _confirm_action != "quit":
		_confirm_action = "quit"
		_refresh_labels()
		return
	if not is_raid_mode:
		SaveSystem.save_game()
	if get_tree() != null:
		get_tree().paused = false
		AudioManager.quit_game()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
