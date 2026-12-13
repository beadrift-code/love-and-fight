class_name DepartureModal
extends CanvasLayer

signal closed
signal chosen(route: String)
signal loadout_requested

var _panel: PanelContainer
var _routes: HBoxContainer
var _arrears_warning: Label
var _balance: HBoxContainer
var _readiness: Label
var _buttons := {}
var _briefing: Button
var _cards := {}
var _selected_route := ""
var _ticket: HBoxContainer
var _destination: Label
var _launch: Button

class LiftLever extends Control:
	var engaged := false
	var armed := false

	func _draw() -> void:
		var base := Vector2i(10,12)
		var grip := Vector2i(14,12) if engaged else Vector2i(5,4)
		var edge := InventorySkin.GOLD if armed else InventorySkin.MUTED
		draw_rect(Rect2(3,12,14,5),InventorySkin.INK)
		draw_rect(Rect2(4,13,12,2),InventorySkin.LINE)
		var steps := maxi(absi(grip.x-base.x),absi(grip.y-base.y))
		for step in range(steps+1):
			var at := Vector2(base).lerp(Vector2(grip),float(step)/steps).round()
			draw_rect(Rect2(at,Vector2(2,2)),edge)
		draw_rect(Rect2(Vector2(grip)-Vector2(2,2),Vector2(6,4)),InventorySkin.INK)
		draw_rect(Rect2(Vector2(grip)-Vector2(1,1),Vector2(4,2)),edge)


	func set_engaged(value: bool) -> void:
		engaged = value
		queue_redraw()

var _lever: LiftLever


func _ready() -> void:
	layer = 35
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.045,0.04,0.07,0.70)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = InventorySkin.panel()
	center.add_child(_panel)
	var body := InventorySkin.column(_panel,6)
	var head := InventorySkin.row(body,8)
	var heading := InventorySkin.heading(head,"lantern","竖井调度室")
	InventorySkin.menu_caption(heading)
	heading.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_readiness = InventorySkin.label(head,"",InventorySkin.SILVER)
	_readiness.tooltip_text = "战备按穿戴装备的估值合计，含词条与配件。损毁装备不计入。"
	_readiness.mouse_filter = Control.MOUSE_FILTER_PASS
	_balance = InventorySkin.money_box(head)
	_briefing = InventorySkin.action(head,"情报")
	_briefing.toggle_mode = true
	_briefing.tooltip_text = "查看各矿层的地标、物资与战备门槛"
	_briefing.accessibility_name = _briefing.tooltip_text
	InventorySkin.action(head,"战前配装",_open_loadout).tooltip_text = "查看三套预设、补购费用和配后可去的矿层"
	InventorySkin.close_button(head,close_modal,"返回庄园 · Esc")

	_routes = InventorySkin.row(body,6)
	var cards := _routes
	for id: String in RaidRoutes.ROUTES:
		var route: Dictionary = RaidRoutes.ROUTES[id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.WELL,route.color.darkened(0.35),5,5))
		cards.add_child(card)
		_cards[id] = card
		var column := InventorySkin.column(card,4)
		var art := load("res://assets/sprites/ui/lift_%s.png" % id) as Texture2D
		InventorySkin.picture(column,art,Vector2(152,68),route.landmark)
		var title := InventorySkin.row(column,3)
		var nameplate := InventorySkin.label(title,route.name,route.color)
		InventorySkin.menu_caption(nameplate)
		nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.label(title,route.label,InventorySkin.MUTED)
		InventorySkin.rule(column)
		var way := InventorySkin.label(column,route.exit,InventorySkin.SILVER)
		way.custom_minimum_size = Vector2(150,26)
		way.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var notes := InventorySkin.column(column,3)
		notes.hide()
		_briefing.toggled.connect(notes.set_visible)
		InventorySkin.label(notes,route.landmark)
		InventorySkin.label(notes,route.reward,route.color)
		var requirement := int(route.requirement)
		var threshold := "无战备门槛" if requirement == 0 else ("战备 %s 或付维护费" if id == "crypt" else "战备 %s") % GameState.format_money(requirement)
		InventorySkin.label(notes,threshold,InventorySkin.MUTED)
		var button := InventorySkin.action(column,"",_select_route.bind(id))
		button.toggle_mode = true
		_buttons[id] = button

	_arrears_warning = InventorySkin.label(body,"",InventorySkin.DANGER)
	_arrears_warning.hide()
	_ticket = InventorySkin.row(body,8)
	_destination = InventorySkin.heading(_ticket,"pickaxe","请选择矿层",InventorySkin.SILVER)
	_destination.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch = InventorySkin.action(_ticket,"下矿",func(): _choose(_selected_route),true)
	InventorySkin.menu_caption(_launch)
	_launch.custom_minimum_size = Vector2(96,24)
	_launch.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lever = LiftLever.new()
	_lever.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_launch.add_child(_lever)
	_lever.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_lever.offset_left = 4
	_lever.offset_top = -10
	_lever.offset_right = 24
	_lever.offset_bottom = 10
	_launch.button_down.connect(_lever.set_engaged.bind(true))
	_launch.button_up.connect(_lever.set_engaged.bind(false))


func open_modal(message := "") -> void:
	_selected_route = ""
	_ticket.show()
	_launch.disabled = true
	_lever.armed = false
	_lever.set_engaged(false)
	_destination.text = "请选择矿层"
	_launch.text = "下矿"
	_launch.tooltip_text = "税款在下矿时结算，可先去庄园账本处理" if EstateBusiness.tax_due_today() else ""
	var pending_lot := bool(EstateBusiness.auction().get("active",false)) and FirstDay.stage() != "auction"
	if pending_lot: _launch.tooltip_text += "\n出发会结算当前拍品，流拍将扣费。"
	var closing := bool(GameState.business.get("foreclosure_armed", false)) and GameState.day == int(GameState.business.get("deadline", 0))
	_arrears_warning.visible = closing or pending_lot
	if pending_lot: _arrears_warning.text = "出发会结算当前拍品，流拍将扣费。"
	if closing:
		_arrears_warning.text = "今日是最后宽限日。欠税未清，翌日庄园将被查封。"
		_launch.text = "仍然下矿"
	_panel.add_theme_stylebox_override("panel",InventorySkin.frame_style())
	_panel.custom_minimum_size.x = 0
	_briefing.button_pressed = false
	var value := RaidRoutes.readiness(GameState.equip_slots)
	_readiness.text = message if not message.is_empty() else "战备 %s" % GameState.format_money(value)
	InventorySkin.set_money_box(_balance, GameState.gold)
	for id: String in _buttons:
		var fare := GameState.departure_quote(id)
		var button: Button = _buttons[id]
		button.text = "选择 · %s" % GameState.format_money(fare.fee) if fare.fee > 0 and fare.ok else fare.msg
		button.disabled = not fare.ok
		if FirstDay.stage() == "rescue" and id != "shallow":
			button.disabled = true
			button.text = "先完成救援"
		InventorySkin.Chrome.key(button,false,true)
		button.set_pressed_no_signal(false)
		_cards[id].add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.WELL,InventorySkin.LINE,5,5))
	show()
	for button: Button in _buttons.values():
		if not button.disabled:
			button.grab_focus()
			break


func _select_route(id: String) -> void:
	if not visible or not _routes.visible or not GameState.departure_quote(id).ok: return
	var changed := id != _selected_route
	_selected_route = id
	var route: Dictionary = RaidRoutes.ROUTES[id]
	var fee := int(GameState.departure_quote(id).fee)
	for key: String in _cards:
		var active := key == id
		InventorySkin.Chrome.key(_buttons[key],active,true)
		_buttons[key].set_pressed_no_signal(active)
		_cards[key].add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.TILE if active else InventorySkin.WELL,route.color if active else InventorySkin.LINE,5,5))
	_destination.text = "%s　·　%s" % [route.name,GameState.format_money(fee) + " 入井" if fee else "免入井费"]
	if id=="shallow" and GameState.Finale.guild_cache_available():
		_destination.text = "浅层 · 井口右下有商会封蜡匣"
	elif id == "crypt" and fee > 0:
		var gap := int(route.requirement) - RaidRoutes.readiness(GameState.equip_slots)
		_destination.text = "维护费 %s · 再添 %s 战备可免" % [GameState.format_money(fee),GameState.format_money(gap)]
	elif FirstDay.stage() == "rescue" and EstateBusiness.tax_due_today():
		_destination.text = "先核对税单，再下浅层救援"
	elif GameState.Journal.tracking()!="":
		var task := GameState.Journal.tracking()
		var note := GameState.Journal.field_note()
		var title: String=note[0] if not GameState.Journal.ready(task) else Loc.t("可领取")
		_destination.text="%s  ·  %s" % [Loc.t(route.name),title]
	elif GameState.seen_ending:
		_destination.text = GameState.Journey.tour_title()
	elif not GameState.Journey.target().is_empty():
		var goal := ItemDB.get_item(GameState.Journey.target())
		_destination.text = "%s · %s" % [goal.name,ItemDB.MineCollectibles.SOURCES[goal.museum_source]]
	_launch.disabled = false
	_lever.armed = true
	_lever.queue_redraw()
	if changed: AudioManager.play_sfx("sfx_lift_selector",-5.0,0.02)
	_launch.focus_neighbor_top = _launch.get_path_to(_buttons[id])
	for button: Button in _buttons.values():
		button.focus_neighbor_bottom = button.get_path_to(_launch)



func _open_loadout() -> void:
	if not visible: return
	hide()
	loadout_requested.emit()


func _choose(id: String) -> void:
	if not visible or not RaidRoutes.ROUTES.has(id): return
	if not GameState.departure_quote(id).ok:
		open_modal()
		return
	AudioManager.play_sfx("sfx_lift_latch",-4.5,0.02)
	hide()
	chosen.emit(id)


func close_modal() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
