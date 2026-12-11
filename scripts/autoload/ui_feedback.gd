extends Node
## Tactile cues follow native button events, including controls built after a modal opens.

var navigating := false
var active_pad := -1
var _hovered_id := 0
var _navigation_frame := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_pad_binding(&"ui_accept", JOY_BUTTON_A)
	_ensure_pad_binding(&"ui_cancel", JOY_BUTTON_B)
	get_tree().node_added.connect(_on_node_added)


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
		button.gui_input.connect(_on_gui_input.bind(button))
		button.mouse_exited.connect(_leave_button.bind(button))
		button.focus_entered.connect(_on_focus_entered.bind(button))
		button.button_down.connect(_on_down.bind(button))


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.22):
		active_pad = event.device
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length_squared() > 0):
		active_pad = -1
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
