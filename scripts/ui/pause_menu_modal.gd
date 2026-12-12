class_name PauseMenuModal
extends CanvasLayer

signal closed

const Pages := preload("res://scripts/ui/system_menu_pages.gd")
var is_raid_mode := false
var _pages: Pages
var _moves: VBoxContainer
var _direct_moves := false
var _moves_focus: Button
var _resume_btn: Button
var _menu_btn: Button
var _quit_btn: Button
var _previous_focus: Control
var _place: Label
var _confirm: VBoxContainer
var _question: Label
var _consequence: Label
var _cancel_btn: Button
var _commit_btn: Button
var _confirm_action := ""
var _leaving := false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.05,0.04,0.08,0.62)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_backdrop_input)
	var center := CenterContainer.new()
	dim.add_child(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	center.add_child(panel)
	panel.custom_minimum_size = Vector2(256,184)
	var body := InventorySkin.column(panel,8)
	var head := InventorySkin.row(body,8)
	var heading := InventorySkin.heading(head,"lantern","暂停")
	InventorySkin.menu_caption(heading)
	heading.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_place = InventorySkin.label(head,"",InventorySkin.SILVER)
	InventorySkin.menu_caption(_place)

	_pages = Pages.new()
	body.add_child(_pages)
	_pages.build("游戏")
	_resume_btn = _action(_pages.actions,"继续游戏",close_modal,true)
	_moves_focus = _action(_pages.actions,"武器招式表　K",_show_moves)
	_menu_btn = _action(_pages.actions,"返回主菜单",_ask.bind("menu"))
	_quit_btn = _action(_pages.actions,"退出游戏",_ask.bind("quit"))

	_confirm = InventorySkin.column(body,8)
	_moves = InventorySkin.column(body,4)
	_moves.hide()
	InventorySkin.rule(_confirm)
	_question = InventorySkin.heading(_confirm,"sealed","")
	InventorySkin.menu_caption(_question)
	_consequence = InventorySkin.label(_confirm,"")
	InventorySkin.menu_caption(_consequence)
	_consequence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var choices := InventorySkin.row(_confirm,8)
	_cancel_btn = _action(choices,"留下",_cancel)
	_commit_btn = _action(choices,"确认返回",_commit,true)
	_confirm.hide()


func _action(parent: Control, caption: String, callback: Callable, primary := false) -> Button:
	var button := InventorySkin.action(parent,caption,callback,primary)
	InventorySkin.menu_caption(button)
	button.custom_minimum_size.y = 24
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func open_modal(raid_mode := false) -> void:
	if visible: return
	is_raid_mode = raid_mode
	_direct_moves = false
	_moves.hide()
	_leaving = false
	_confirm_action = ""
	_confirm.hide()
	_pages.show()
	_pages.set_page(false,false)
	_place.text = ("永夜矿渊 · 第 %d 夜" if raid_mode else "灰鸦领地 · 第 %d 天") % GameState.day
	_previous_focus = get_viewport().gui_get_focus_owner()
	show()
	_resume_btn.grab_focus()
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(null,Input.CURSOR_ARROW)
	get_tree().paused = true


func open_moves(raid_mode: bool) -> void:
	open_modal(raid_mode)
	_direct_moves = true
	_show_moves()


func _show_moves(other := false) -> void:
	for child in _moves.get_children():
		_moves.remove_child(child)
		child.queue_free()
	_pages.hide()
	_moves.show()
	var current: ItemInstance = GameState.equip_slots.get("secondary" if other else "primary")
	var data := current.combat_definition() if current != null else {}
	var top := InventorySkin.row(_moves,8)
	var title := InventorySkin.heading(top,"primary","招式表  ·  " + str(data.get("name","徒手")))
	InventorySkin.menu_caption(title)
	title.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if GameState.equip_slots.secondary != null:
		InventorySkin.action(top,"查看主手" if other else "查看副手",_show_moves.bind(not other))
	var back := InventorySkin.action(top,"返回",_back)
	back.grab_focus()
	InventorySkin.rule(_moves)
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation",14)
	table.add_theme_constant_override("v_separation",3)
	_moves.add_child(table)
	var rows := PlayerSide.Moves.rows(data)
	rows.push_front(["按键","招式","体力"])
	for i in rows.size():
		var info: Array = rows[i]
		for col in 3:
			var ink: Color = InventorySkin.GOLD if i == 0 else [InventorySkin.SILVER,InventorySkin.PAPER,InventorySkin.SAFE][col]
			var words := str(info[col])
			if i > 0 and col == 2 and not info[col] is String:
				words = str(roundi(float(info[col])))
				if i == rows.size()-1: words += " / %d" % (int(info[col])+8)
			var label := InventorySkin.label(table,words,ink)
			InventorySkin.menu_caption(label)
			label.custom_minimum_size.x = [170,174,58][col]
			if col == 2: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	InventorySkin.rule(_moves)
	InventorySkin.label(_moves,"空格跳跃　·　W / ↑ 攀绳　·　A / D 或 ← / → 移动　·　X 切换　·　F 钩爪消耗 6",InventorySkin.SILVER)
	InventorySkin.label(_moves,PlayerSide.Moves.hint(data),InventorySkin.MUTED)


func close_modal() -> void:
	if not visible or _leaving: return
	hide()
	get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree(): _previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func _exit_tree() -> void:
	if visible and get_tree() != null: get_tree().paused = false


func _ask(action: String) -> void:
	_confirm_action = action
	_pages.hide()
	_confirm.show()
	_question.text = "返回主菜单？" if action == "menu" else "退出游戏？"
	_consequence.text = "本趟探险将被放弃，未撤离的收获不会带回。" if is_raid_mode else "将保存当前领地进度。"
	_consequence.add_theme_color_override("font_color",InventorySkin.DANGER if is_raid_mode else InventorySkin.SILVER)
	_commit_btn.text = "确认返回" if action == "menu" else "确认退出"
	_cancel_btn.grab_focus()


func _cancel() -> void:
	var origin := _menu_btn if _confirm_action=="menu" else _quit_btn
	_confirm_action = ""
	_confirm.hide()
	_pages.show()
	origin.grab_focus()


func _commit() -> void:
	if _leaving or _confirm_action.is_empty(): return
	if not is_raid_mode and not SaveSystem.save_game():
		_consequence.text = "存档写入失败，请重试。"
		_consequence.add_theme_color_override("font_color",InventorySkin.DANGER)
		UiFeedback.result(_commit_btn,false,"")
		return
	_leaving = true
	if _confirm_action == "menu":
		AudioManager.play_sfx("sfx_menu_return",-4,0)
		get_tree().call_deferred("change_scene_to_file","res://scenes/ui/main_menu.tscn")
	else:
		AudioManager.quit_game()


func _back() -> void:
	if _leaving: return
	if _moves.visible:
		if _direct_moves: close_modal()
		else:
			_moves.hide()
			_pages.show()
			_moves_focus.grab_focus()
	elif _confirm.visible: _cancel()
	elif _pages.settings_open:
		_pages.set_page(false)
		_resume_btn.grab_focus()
	else: close_modal()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_K and not _confirm.visible:
		if _moves.visible: _back()
		else: _show_moves()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
