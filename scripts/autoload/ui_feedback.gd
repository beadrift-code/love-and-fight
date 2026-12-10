extends Node
## Tactile cues follow native button events, including controls built after a modal opens.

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
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		for action in [&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_focus_next", &"ui_focus_prev"]:
			if event.is_action_pressed(action, true):
				_navigation_frame = Engine.get_process_frames()
				return
	elif event is InputEventMouse or event is InputEventScreenTouch:
		_navigation_frame = -1


func _on_gui_input(event: InputEvent, button: BaseButton) -> void:
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO and event.button_mask == 0:
		if not button.disabled and _hovered_id != button.get_instance_id():
			_hovered_id = button.get_instance_id()
			AudioManager.play_sfx("sfx_ui_focus", -15.0, 0.025, 110)


func _leave_button(button: BaseButton) -> void:
	if _hovered_id == button.get_instance_id():
		_hovered_id = 0


func _on_focus_entered(button: BaseButton) -> void:
	if not button.disabled and Engine.get_process_frames() == _navigation_frame:
		AudioManager.play_sfx("sfx_ui_focus", -15.0, 0.025, 110)


func _on_down(button: BaseButton) -> void:
	if not button.disabled:
		AudioManager.play_sfx("sfx_ui_detent", -8.0, 0.035, 25)
