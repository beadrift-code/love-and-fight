extends Control
## 《Love and Fight》暗黑奇幻主菜单（640×360 严格整数缩放）

func _ready() -> void:
	AudioManager.play_bgm("bgm_hub", -9.0)
	_build_menu()


func _build_menu() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/sprites/backgrounds/bg_day_sky.png") as Texture2D
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)

	# Decorative Vivian Portrait & Hunter Showcase on Right
	var v_card := TextureRect.new()
	var vat := AtlasTexture.new()
	vat.atlas = load("res://assets/sprites/portraits/vivian_portraits.png") as Texture2D
	vat.region = Rect2(128, 0, 128, 160)
	v_card.texture = vat
	v_card.position = Vector2(454, 108)
	v_card.custom_minimum_size = Vector2(128, 160)
	add_child(v_card)

	var card := PanelContainer.new()
	card.position = Vector2(44, 48)
	card.size = Vector2(376, 268)
	add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "LOVE AND FIGHT"
	title.add_theme_color_override("font_color", Color("#fae078"))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "暗黑奇幻横版挖掘 × 塔科夫地底搜打撤 × 怪物娘筑巢恋爱"
	sub.add_theme_color_override("font_color", Color("#e85d68"))
	vbox.add_child(sub)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text = "• 白昼横版领地：逛集市三铺、用战利品金币买哥特家具装修主题窝点、与每月到访的怪物娘恋爱缔结契约。\n• 夜晚随机深渊：挥镐破墙、炸开青砖密室、搭木平台甩钩爪、拼塔科夫旋转背包并在固定撤离点突围上浮！"
	desc.add_theme_color_override("font_color", Color("#ded5d8"))
	vbox.add_child(desc)

	var btn_box := HBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_box)

	var new_btn := Button.new()
	new_btn.text = "✦ 开启新征程"
	new_btn.custom_minimum_size = Vector2(130, 32)
	new_btn.pressed.connect(_on_new_game)
	btn_box.add_child(new_btn)

	if SaveSystem.has_save():
		var cont_btn := Button.new()
		cont_btn.text = "▶ 继续领地存档"
		cont_btn.custom_minimum_size = Vector2(130, 32)
		cont_btn.pressed.connect(_on_continue)
		btn_box.add_child(cont_btn)

	var quit_btn := Button.new()
	quit_btn.text = "退出"
	quit_btn.custom_minimum_size = Vector2(68, 32)
	quit_btn.pressed.connect(func(): get_tree().quit())
	btn_box.add_child(quit_btn)


func _on_new_game() -> void:
	AudioManager.play_sfx("sfx_bell", -4.0, 0.05)
	GameState.reset_new_game()
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")


func _on_continue() -> void:
	AudioManager.play_sfx("sfx_bell", -4.0, 0.05)
	if not SaveSystem.load_game():
		GameState.reset_new_game()
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")
