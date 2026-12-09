class_name DepartureModal
extends CanvasLayer

signal closed
signal chosen(route: String)
signal loadout_requested

var _balance: HBoxContainer
var _readiness: Label
var _buttons := {}
var _briefing: Button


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
	var panel := InventorySkin.panel()
	center.add_child(panel)
	var body := InventorySkin.column(panel,7)
	var head := InventorySkin.row(body,8)
	InventorySkin.heading(head,"lantern","竖井调度室").get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	InventorySkin.rule(body)
	var cards := InventorySkin.row(body,6)
	for id: String in RaidRoutes.ROUTES:
		var route: Dictionary = RaidRoutes.ROUTES[id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.WELL,route.color.darkened(0.35),5,5))
		cards.add_child(card)
		var column := InventorySkin.column(card,4)
		var art := load("res://assets/sprites/ui/lift_%s.png" % id) as Texture2D
		InventorySkin.picture(column,art,Vector2(152,68),route.landmark)
		var title := InventorySkin.row(column,3)
		InventorySkin.label(title,route.name,route.color).size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		var threshold := "无战备门槛" if requirement == 0 else "战备 %s%s" % [GameState.format_money(requirement), " 或付 8 银" if id == "crypt" else ""]
		InventorySkin.label(notes,threshold,InventorySkin.MUTED)
		_buttons[id] = InventorySkin.action(column,"",_choose.bind(id),true)


func open_modal() -> void:
	_briefing.button_pressed = false
	var value := RaidRoutes.readiness(GameState.equip_slots)
	_readiness.text = "战备 %s" % GameState.format_money(value)
	InventorySkin.set_money_box(_balance, GameState.gold)
	for id: String in _buttons:
		var fare := GameState.departure_quote(id)
		var button: Button = _buttons[id]
		button.text = "付 %s 入井" % GameState.format_money(fare.fee) if fare.fee > 0 and fare.ok else fare.msg
		button.disabled = not fare.ok
	show()


func _open_loadout() -> void:
	if not visible: return
	hide()
	loadout_requested.emit()


func _choose(id: String) -> void:
	if not visible: return
	if not GameState.departure_quote(id).ok:
		open_modal()
		return
	hide()
	chosen.emit(id)


func close_modal() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()

