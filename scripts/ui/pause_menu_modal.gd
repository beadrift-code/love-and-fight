class_name PauseMenuModal
extends CanvasLayer
## 局内系统暂停 / 退出菜单（严格复用 InventorySkin 原生像素框体与配色，Esc 或点击左下角「菜单」呼出）

signal closed

var is_raid_mode: bool = false

var _info_lbl: Label = null
var _menu_btn: Button = null
var _quit_btn: Button = null
var _bgm_val_lbl: Label = null
var _sfx_val_lbl: Label = null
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

	# 音乐 / 音效独立音量条（原生像素步进按钮）
	var bgm_row := InventorySkin.row(body, 4)
	InventorySkin.label(bgm_row, "音乐", InventorySkin.SILVER)
	var sp_bgm := Control.new()
	sp_bgm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_row.add_child(sp_bgm)
	InventorySkin.action(bgm_row, "−", func(): _step_volume("bgm", -0.15))
	_bgm_val_lbl = InventorySkin.label(bgm_row, "85%", InventorySkin.GOLD)
	_bgm_val_lbl.custom_minimum_size = Vector2(36, 0)
	_bgm_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InventorySkin.action(bgm_row, "+", func(): _step_volume("bgm", 0.15))

	var sfx_row := InventorySkin.row(body, 4)
	InventorySkin.label(sfx_row, "音效", InventorySkin.SILVER)
	var sp_sfx := Control.new()
	sp_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_row.add_child(sp_sfx)
	InventorySkin.action(sfx_row, "−", func(): _step_volume("sfx", -0.15))
	_sfx_val_lbl = InventorySkin.label(sfx_row, "90%", InventorySkin.GOLD)
	_sfx_val_lbl.custom_minimum_size = Vector2(36, 0)
	_sfx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InventorySkin.action(sfx_row, "+", func(): _step_volume("sfx", 0.15))

	InventorySkin.rule(body)

	var resume_btn := InventorySkin.action(body, "继续游戏  [Esc]", close_modal)
	resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_btn.custom_minimum_size = Vector2(0, 22)

	_menu_btn = InventorySkin.action(body, "保存并返回主菜单", _on_return_main_menu)
	_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_btn.custom_minimum_size = Vector2(0, 22)

	_quit_btn = InventorySkin.action(body, "退出游戏", _on_quit_game)
	_quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quit_btn.custom_minimum_size = Vector2(0, 22)


func _exit_tree() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false


func open_modal(raid_mode: bool = false) -> void:
	is_raid_mode = raid_mode
	_confirm_action = ""
	_refresh_labels()
	show()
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
	closed.emit()


func _refresh_labels() -> void:
	if _bgm_val_lbl != null:
		_bgm_val_lbl.text = "%d%%" % int(roundf(AudioManager.bgm_vol * 100.0))
	if _sfx_val_lbl != null:
		_sfx_val_lbl.text = "%d%%" % int(roundf(AudioManager.sfx_vol * 100.0))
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
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()
