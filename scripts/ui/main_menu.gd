extends Control

const Pages := preload("res://scripts/ui/system_menu_pages.gd")
const Trim := preload("res://scripts/ui/ledger_trim.gd")
var _pages: Pages
var _dusk: Control
var _wind:=0.0
var _beat:=-1
var _first: Button
var _dialog: CenterContainer
var _previous_focus: Control
const GearUI := preload("res://scripts/ui/gear_ui.gd")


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

	_dusk=Control.new()
	add_child(_dusk)
	_dusk.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_dusk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dusk.draw.connect(_paint_dusk)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	center.offset_left = 40
	center.offset_right = 246
	var body := InventorySkin.column(center,10)
	body.custom_minimum_size.x=206
	var title := InventorySkin.label(body,"鸦 巢",Color("#ffdf9f"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InventorySkin.menu_caption(title,26 if Loc.is_english() else 36)
	title.add_theme_color_override("font_shadow_color",Color("#180e19"))
	title.add_theme_constant_override("shadow_offset_y",3)
	var crest := Control.new()
	crest.custom_minimum_size.y=12
	body.add_child(crest)
	crest.draw.connect(func():
		var at:=Vector2(floorf(crest.size.x*.5),6)
		Trim.wings(crest,at,11,79)
		Trim.diamond(crest,at,5,Trim.BRASS)
		Trim.diamond(crest,at,3,Trim.DARK)
		Trim.diamond(crest,at,1,Trim.LIT))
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
	preload("res://scripts/ui/style_c.gd").nav(button,false,true)
	button.focus_entered.connect(func(): preload("res://scripts/ui/style_c.gd").nav(button,true,true))
	button.focus_exited.connect(func(): preload("res://scripts/ui/style_c.gd").nav(button,false,true))
	return button


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialog):
		if event.is_action_pressed("ui_cancel"):
			_close_dialog()
			get_viewport().set_input_as_handled()
		return
	if _pages.settings_open and event.is_action_pressed("ui_cancel"):
		_pages.set_page(false)
		_pages.restore_front(_first)
		get_viewport().set_input_as_handled()


func _close_dialog() -> void:
	if not is_instance_valid(_dialog): return
	_dialog.hide()
	_dialog.queue_free()
	_dialog = null
	_pages.show()
	if is_instance_valid(_previous_focus): _previous_focus.grab_focus()
	else: _first.grab_focus()


func _save_dialog(message: String, action := "", callback := Callable()) -> void:
	if is_instance_valid(_dialog): _close_dialog()
	_previous_focus = get_viewport().gui_get_focus_owner()
	_pages.hide()
	_dialog = CenterContainer.new()
	add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := GearUI.panel()
	_dialog.add_child(panel)
	var body := InventorySkin.column(panel,8)
	GearUI.title(body,"stash","存档")
	GearUI.rule(body)
	var words := InventorySkin.label(body,message)
	words.custom_minimum_size.x = 264
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := InventorySkin.row(body,8)
	var back := GearUI.action(actions,"取消" if callback.is_valid() else "返回",_close_dialog)
	GearUI.spring(actions)
	if callback.is_valid():
		var confirm := GearUI.action(actions,action,func():
			_close_dialog()
			callback.call(),true)
		if action=="恢复上次备份": confirm.name="RestoreBackup"
		back.focus_neighbor_right = back.get_path_to(confirm)
		confirm.focus_neighbor_left = confirm.get_path_to(back)
	back.grab_focus()


func _on_new_game() -> void:
	if SaveSystem.has_save():
		_save_dialog("另建领地？当前存档会单独归档。","另建领地",func():
			if SaveSystem.archive_for_new_game(): _start_new_game()
			else: _save_notice("无法归档当前进度，请检查存储空间后重试。"))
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
	if not SaveSystem.has_backup():
		_save_dialog(message)
		return
	_save_dialog(message,"恢复上次备份",func():
		if SaveSystem.restore_backup(): get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")
		else: _save_notice("恢复失败，备份仍保留。请检查存储空间后重试。"))


func _process(delta: float) -> void:
	if AudioManager.reduce_flash or not visible: return
	_wind+=delta
	var frame:=floori(_wind*10)
	if frame!=_beat:
		_beat=frame
		_dusk.queue_redraw()


func _paint_dusk() -> void:
	var width:=_dusk.size.x
	var height:=_dusk.size.y
	for i in 48:
		var k:=smoothstep(.42,.98,i/48.0)
		var left:=floorf(width*.79*i/48)
		_dusk.draw_rect(Rect2(left,0,floorf(width*.79*(i+1)/48)-left,height),Color("#11101e",.93*(1.0-k)))
	for i in 6:
		var x:=roundf(fposmod(_wind*8+width*.64+i*15,width+90)-20)
		var y:=roundf(62+sin(i*2.0)*14+sin(_wind*.9+i)*4)
		var flap:=roundf(sin(_wind*5+i*2))
		for side in [-1,1]:
			for j in 4:
				_dusk.draw_rect(Rect2(x+side*j,y+roundf(j*flap*.7),1,1 if j>=2 else 2),Color("#2a2135"))
