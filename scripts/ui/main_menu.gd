extends Control

const Pages := preload("res://scripts/ui/system_menu_pages.gd")
var _pages: Pages
var _first: Button


func _ready() -> void:
	AudioManager.set_menu_muffle(false)
	AudioManager.set_low_hp_tension(false)
	AudioManager.stop_ambience()
	AudioManager.play_bgm("bgm_title", -8.5)
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/sprites/backgrounds/manor_valley.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	center.offset_left = 32
	center.offset_right = 272
	var card := InventorySkin.panel()
	center.add_child(card)
	card.custom_minimum_size = Vector2(240,188)
	var body := InventorySkin.column(card,8)
	var title := InventorySkin.heading(body,"lantern","鸦 巢")
	InventorySkin.menu_caption(title,24)

	_pages = Pages.new()
	body.add_child(_pages)
	_pages.build("主菜单")
	if SaveSystem.has_save():
		_first = _menu_button("继续游戏",_on_continue,true)
	var new_game := _menu_button("新的领地",_on_new_game,_first == null)
	_menu_button("退出游戏",AudioManager.quit_game)
	if _first == null: _first = new_game
	_first.grab_focus()


func _menu_button(caption: String, action: Callable, primary := false) -> Button:
	var button := InventorySkin.action(_pages.actions,caption,action,primary)
	InventorySkin.menu_caption(button)
	button.custom_minimum_size.y = 24
	return button


func _unhandled_input(event: InputEvent) -> void:
	if _pages.settings_open and event.is_action_pressed("ui_cancel"):
		_pages.set_page(false)
		_pages.restore_front(_first)
		get_viewport().set_input_as_handled()


func _on_new_game() -> void:
	if SaveSystem.has_save():
		var confirm := ConfirmationDialog.new()
		confirm.dialog_text = "另建领地？当前存档会单独归档。"
		confirm.ok_button_text = "另建领地"
		confirm.cancel_button_text = "取消"
		confirm.confirmed.connect(func():
			if SaveSystem.archive_for_new_game(): _start_new_game()
			else: _save_notice("无法归档当前进度，请检查存储空间后重试。"))
		add_child(confirm)
		confirm.popup_centered()
		confirm.get_cancel_button().grab_focus()
		confirm.canceled.connect(confirm.queue_free)
		confirm.confirmed.connect(confirm.queue_free)
		return
	_start_new_game()


func _start_new_game() -> void:
	FirstDay.start()
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")


func _on_continue() -> void:
	if not SaveSystem.load_game():
		_save_notice("当前存档无法读取，原文件已保留。")
		return
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")

func _save_notice(message: String) -> void:
	var notice := AcceptDialog.new()
	notice.title = "存档"
	notice.dialog_text = message
	notice.ok_button_text = "返回"
	if SaveSystem.has_backup():
		notice.add_button("恢复上次备份", true, "restore")
		notice.custom_action.connect(func(action):
			if action != "restore": return
			if SaveSystem.restore_backup(): get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")
			else: notice.dialog_text = "恢复失败，备份仍保留。请检查存储空间后重试。")
	add_child(notice)
	notice.confirmed.connect(notice.queue_free)
	notice.canceled.connect(notice.queue_free)
	notice.popup_centered()
