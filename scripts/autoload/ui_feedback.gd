extends Node
## Tactile cues follow native button events, including controls built after a modal opens.

signal reading_changed
signal input_family_changed(pad: bool)
var reading_level := 0
var navigating := false
var active_pad := -1:
	set(value):
		var switched := (active_pad >= 0) != (value >= 0)
		active_pad = value
		if switched: input_family_changed.emit(value >= 0)
var _hovered_id := 0
var _navigation_frame := -1
const SIZE_FILE := "user://display.cfg"
# One, two and three physical pixels per 640×360 game pixel.
const WINDOW_SIZES := [Vector2i(640,360), Vector2i(1280,720), Vector2i(1920,1080)]


func _ready() -> void:
	preload("res://scripts/ui/pixel_chrome.gd").install()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(SIZE_FILE) == OK:
		set_reading_level(int(cfg.get_value("display","reading",0)),false)
		var saved = cfg.get_value("display","size",Vector2i.ZERO)
		if saved is Vector2i and saved in WINDOW_SIZES:
			apply_window_size(saved, false)
	_ensure_pad_binding(&"ui_accept", JOY_BUTTON_A)
	_ensure_pad_binding(&"ui_cancel", JOY_BUTTON_B)
	get_tree().node_added.connect(_on_node_added)
	Input.joy_connection_changed.connect(_pad_connection_changed)
	get_viewport().window_input.connect(_remember_device)


func _pad_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == active_pad:
		active_pad = -1
		if TarkovGridView.drag_state.has("pad_grid"): TarkovGridView.cancel_drag_restore()


func fits_screen(size: Vector2i) -> bool:
	if DisplayServer.get_name() == "headless": return true
	var bounds := DisplayServer.screen_get_size(get_window().current_screen)
	return size.x <= bounds.x and size.y <= bounds.y


func apply_window_size(size: Vector2i, remember := true) -> bool:
	if size not in WINDOW_SIZES or DisplayServer.get_name() == "headless" or not fits_screen(size):
		return false
	var window := get_window()
	var screen := window.current_screen
	var work := DisplayServer.screen_get_usable_rect(screen)
	if size == DisplayServer.screen_get_size(screen) and "--wid" not in OS.get_cmdline_args():
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = size
		var frame := window.get_size_with_decorations()
		var border := window.position - window.get_position_with_decorations()
		window.position = work.position + ((work.size - frame) / 2).max(Vector2i.ZERO) + border
	if remember:
		_remember("size",size)
	return true


func _remember(key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SIZE_FILE)
	cfg.set_value("display",key,value)
	if cfg.save(SIZE_FILE) != OK: push_warning("Display setting could not be saved")


func reading_size(base: int) -> int:
	return base + 2*reading_level


func set_reading_level(index: int, remember := true) -> void:
	reading_level = clampi(index,0,2)
	if remember: _remember("reading",reading_level)
	reading_changed.emit()


func _ensure_pad_binding(action: StringName, code: JoyButton) -> void:
	for binding in InputMap.action_get_events(action):
		if binding is InputEventJoypadButton: return
	var binding := InputEventJoypadButton.new()
	binding.device = -1
	binding.button_index = code
	InputMap.action_add_event(action, binding)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		if button.gui_input.is_connected(_on_gui_input.bind(button)): return
		button.gui_input.connect(_on_gui_input.bind(button))
		button.mouse_exited.connect(_leave_button.bind(button))
		button.focus_entered.connect(_on_focus_entered.bind(button))
		button.button_down.connect(_on_down.bind(button))


# Ignore single-pixel drift when a controller owns a virtual cursor.
func pointer_intent(event: InputEvent) -> bool:
	return (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.relative.length_squared() > 1)


func _remember_device(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.22):
		active_pad = event.device
	elif pointer_intent(event):
		active_pad = -1


func _input(event: InputEvent) -> void:
	_remember_device(event)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var large: Vector2i = WINDOW_SIZES.back()
		if fits_screen(large):
			apply_window_size(WINDOW_SIZES[1] if get_window().size == large else large)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event.is_action_pressed("ui_accept"): navigating = true
		for action in [&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_focus_next", &"ui_focus_prev"]:
			if event.is_action_pressed(action, true):
				navigating = true
				_navigation_frame = Engine.get_process_frames()
				return
	elif event is InputEventMouse or event is InputEventScreenTouch:
		navigating = false
		_navigation_frame = -1


func _on_gui_input(event: InputEvent, button: BaseButton) -> void:
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO and event.button_mask == 0:
		if not button.disabled and _hovered_id != button.get_instance_id():
			_hovered_id = button.get_instance_id()
			focus_tick()


func _leave_button(button: BaseButton) -> void:
	if _hovered_id == button.get_instance_id():
		_hovered_id = 0


func _on_focus_entered(button: BaseButton) -> void:
	if not button.disabled and Engine.get_process_frames() == _navigation_frame:
		focus_tick()


func _on_down(button: BaseButton) -> void:
	if not button.disabled:
		press_tick()


func focus_tick() -> void:
	AudioManager.play_sfx("sfx_ui_focus", -15.0, 0.025, 110)


func press_tick() -> void:
	AudioManager.play_sfx("sfx_ui_detent", -8.0, 0.035, 25)


func mark_result(target: Control, ok: bool) -> void:
	if target.is_visible_in_tree():
		preload("res://scripts/ui/ui_receipt.gd").new().show_on(target, ok)


func result(target: Control, ok: bool, success_sound: String, volume := -5.0) -> void:
	AudioManager.play_sfx(success_sound if ok else "sfx_reject", volume if ok else -9.0, 0.06)
	mark_result(target, ok)

func pad_axis(axis: JoyAxis) -> float:
	if active_pad < 0: return 0.0
	var value := Input.get_joy_axis(active_pad,axis)
	return value if absf(value) > 0.22 else 0.0


func pad_button(button: JoyButton) -> bool:
	return active_pad >= 0 and Input.is_joy_button_pressed(active_pad, button)


func interaction_hint(text: String) -> String:
	return text.replace("E  ", "A  ") if active_pad >= 0 else text
