extends Control
## 《Love and Fight》暗黑奇幻主菜单（640×360 严格整数缩放）

func _ready() -> void:
	AudioManager.play_bgm("bgm_hub", -9.0)
	_build_menu()


func _build_menu() -> void:
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/sprites/backgrounds/manor_valley.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var card := PanelContainer.new()
	card.position = Vector2(32, 88)
	card.custom_minimum_size.x = 200
	add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	card.add_child(margin)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	margin.add_child(actions)
	var title := Label.new()
	title.text = "鸦 巢"
	InventorySkin.menu_caption(title, 24)
	title.add_theme_color_override("font_color", Color("#edc586"))
	actions.add_child(title)
	if SaveSystem.has_save():
		_menu_button(actions, "继续游戏", _on_continue).grab_focus()
	var new_game := _menu_button(actions, "新的领地", _on_new_game)
	_menu_button(actions, "退出", AudioManager.quit_game)
	if get_viewport().gui_get_focus_owner() == null:
		new_game.grab_focus()


func _menu_button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	InventorySkin.menu_caption(button)
	button.text = caption
	button.custom_minimum_size.y = 24
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _on_new_game() -> void:
	GameState.reset_new_game()
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")


func _on_continue() -> void:
	if not SaveSystem.load_game():
		GameState.reset_new_game()
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")
