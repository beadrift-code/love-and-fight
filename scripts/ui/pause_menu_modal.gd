class_name PauseMenuModal
extends CanvasLayer

signal closed

const GearUI := preload("res://scripts/ui/gear_ui.gd")
const Pages := preload("res://scripts/ui/system_menu_pages.gd")
var is_raid_mode := false
var _header: HBoxContainer
var _panel: PanelContainer
var _pages: Pages
var _moves: VBoxContainer
var _direct_moves := false
var _guide_button: Button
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
	layer = 50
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
	_panel = InventorySkin.panel()
	center.add_child(_panel)
	_panel.custom_minimum_size = Vector2(256,184)
	var body := InventorySkin.column(_panel,8)
	_header = InventorySkin.row(body,8)
	var heading := InventorySkin.heading(_header,"lantern","暂停")
	InventorySkin.menu_caption(heading)
	heading.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_place = InventorySkin.label(_header,"",InventorySkin.SILVER)
	InventorySkin.menu_caption(_place)

	_pages = Pages.new()
	body.add_child(_pages)
	_pages.build("游戏")
	_resume_btn = _action(_pages.actions,"继续游戏",close_modal,true)
	_moves_focus = _action(_pages.actions,"武器招式表　K",_show_moves)
	UiFeedback.input_family_changed.connect(_device_moves)
	_device_moves(UiFeedback.active_pad >= 0)
	_guide_button = _action(_pages.actions,"恢复指引",func():
		GameState.fold_guide(false)
		close_modal())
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


func _device_moves(pad: bool) -> void:
	_moves_focus.text = Loc.t("武器招式表" if pad else "武器招式表　K")


func _action(parent: Control, caption: String, callback: Callable, primary := false) -> Button:
	var button := InventorySkin.action(parent,caption,callback,primary)
	InventorySkin.menu_caption(button)
	button.custom_minimum_size.y = 24
	preload("res://scripts/ui/style_c.gd").nav(button,false,true)
	button.focus_entered.connect(func(): preload("res://scripts/ui/style_c.gd").nav(button,true,true))
	button.focus_exited.connect(func(): preload("res://scripts/ui/style_c.gd").nav(button,false,true))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func open_modal(raid_mode := false) -> void:
	if visible: return
	is_raid_mode = raid_mode
	_direct_moves = false
	_moves.hide()
	_header.show()
	_panel.add_theme_stylebox_override("panel",InventorySkin.frame_style())
	_leaving = false
	_guide_button.visible = (GameState.guide_folded or GameState.guide_state.dismissed) and not GameState.GUIDE_STEP_ORDER.all(GameState.is_guide_step_done) and (FirstDay.stage()!="done" or (is_raid_mode and GameState.day==2 and not GameState.is_guide_step_done("extract_loot")))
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


func _show_moves(other := false, advanced := false) -> void:
	for child in _moves.get_children():
		_moves.remove_child(child)
		child.queue_free()
	_pages.hide()
	_header.hide()
	_panel.add_theme_stylebox_override("panel",InventorySkin.Chrome.panel(16,12))
	_moves.show()
	var current: ItemInstance = GameState.equip_slots.get("secondary" if other else "primary")
	var data := current.combat_definition() if current != null else {}
	var top := InventorySkin.row(_moves,8)
	var heading := "副手" if other else "主手"
	InventorySkin.menu_caption(InventorySkin.heading(top,"secondary" if other else "primary",Loc.t(heading) + "　·　" + Loc.t(str(data.get("name","徒手")))))
	GearUI.spring(top)
	if GameState.equip_slots.secondary != null or other:
		GearUI.action(top,"查看主手" if other else "查看副手",_show_moves.bind(not other,advanced))
	var back := GearUI.action(top,"返回",_back)
	if data.is_empty():
		back.grab_focus()
		advanced = false
	else:
		var band := GearUI.inset(_moves,8,4)
		var info := InventorySkin.row(band,8)
		InventorySkin.picture(info,InventorySkin.item_preview(data.id),Vector2(54,42))
		var identity := InventorySkin.column(info,2)
		var family := InventorySkin.row(identity,4)
		InventorySkin.picture(family,CombatMarks.texture(ItemCardStats.FAMILY_MARKS[data.subtype]),Vector2(16,16))
		InventorySkin.menu_caption(InventorySkin.label(family,ItemCardStats.category(data),GearUI.GOLD))
		InventorySkin.label(identity,Loc.t(data.combat_risk),GearUI.SOFT)
		GearUI.spring(info)
		for tab in [false,true]:
			var button := GearUI.action(info,"进阶" if tab else "常用",_show_moves.bind(other,tab))
			GearUI.style_tab(button,tab == advanced)
			button.custom_minimum_size.x = 58
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if tab == advanced: button.grab_focus()
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation",12)
	table.add_theme_constant_override("v_separation",3)
	_moves.add_child(table)
	var rows := PlayerSide.Moves.advanced_rows(data) if advanced else PlayerSide.Moves.core_rows(data)
	rows.push_front(["按键","招式","体力"])
	for index in rows.size():
		var info: Array = rows[index]
		for col in 3:
			var ink: Color = InventorySkin.GOLD if index == 0 else [InventorySkin.SILVER,InventorySkin.PAPER,InventorySkin.SAFE][col]
			var words := Loc.t(str(info[col]))
			if index > 0 and col == 2 and not info[col] is String:
				words = PlayerSide.Moves.stamina_text(float(info[col])) if info[col] > 0 else "—"
			var cell: Control = table
			if index > 0 and col == 0:
				cell = GearUI.inset(table,6,2)
				cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			var label := InventorySkin.label(cell,words,ink)
			InventorySkin.menu_caption(label)
			label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if index == 0: label.custom_minimum_size.x = [164,174,58][col]
			if col == 1: label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if col == 2: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	InventorySkin.rule(_moves)
	var hint := "命中后 0.58 秒内按 X 瞬切追击　·　F 挂钩消耗 6 体力" if advanced else PlayerSide.Moves.hint(data)
	var footer := InventorySkin.label(_moves,Loc.t(hint),InventorySkin.SAFE)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.custom_minimum_size.x = 420
	InventorySkin.menu_caption(footer)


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
	if is_raid_mode and GameState.paid_crypt_day == GameState.day:
		_consequence.text += "\n"+Loc.t("今日重返古墓免维护费。")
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
			_header.show()
			_panel.add_theme_stylebox_override("panel",InventorySkin.frame_style())
			_pages.show()
			_moves_focus.grab_focus()
	elif _confirm.visible: _cancel()
	elif _pages.settings_open:
		_pages.set_page(false)
		_pages.restore_front(_resume_btn)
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
