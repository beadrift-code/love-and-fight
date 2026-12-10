class_name DepartureModal
extends CanvasLayer

signal closed
signal chosen(route: String)
signal loadout_requested

const Desk := preload("res://scripts/ui/estate_desk.gd")
var _panel: PanelContainer
var _routes: HBoxContainer
var _head: HBoxContainer
var _tax_cash: Label
var _tax_total: Label
var pledges: Array = []
var tax_confirmed := false
var _tax: VBoxContainer
var _tax_route := ""
var _tax_note: Label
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
	_panel = InventorySkin.panel()
	center.add_child(_panel)
	var body := InventorySkin.column(_panel,6)
	_head = InventorySkin.row(body,8)
	var head := _head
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

	_tax = InventorySkin.column(body,4)
	_tax.hide()
	_routes = InventorySkin.row(body,6)
	var cards := _routes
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
		var threshold := "无战备门槛" if requirement == 0 else "战备 %s%s" % [GameState.format_money(requirement), " 或付维护费" if id == "crypt" else ""]
		InventorySkin.label(notes,threshold,InventorySkin.MUTED)
		_buttons[id] = InventorySkin.action(column,"",_choose.bind(id),true)


func open_modal() -> void:
	pledges.clear()
	tax_confirmed = false
	_tax.hide()
	_routes.show()
	_head.show()
	_panel.add_theme_stylebox_override("panel",InventorySkin.frame_style())
	_panel.custom_minimum_size.x = 0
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
	if EstateBusiness.tax_due_today() and EstateBusiness.auction().get("active",false):
		var error := EstateBusiness.settle_lot(true)
		if not error.is_empty():
			_readiness.text = error
			return
		if not GameState.departure_quote(id).ok:
			open_modal()
			return
	if EstateBusiness.tax_due_today() and not tax_confirmed:
		_show_tax(id)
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



func _show_tax(id: String) -> void:
	_tax_route = id
	pledges.clear()
	for child in _tax.get_children():
		_tax.remove_child(child)
		child.queue_free()
	_head.hide()
	_routes.hide()
	_panel.add_theme_stylebox_override("panel",Desk.surface())
	_panel.custom_minimum_size.x = 420
	Desk.place_header(_tax,"clock","教会税单","第 %d 天" % GameState.day)
	var amounts := InventorySkin.row(_tax,5)
	_tax_total = Desk.metric(amounts,"应缴合计","")
	_tax_cash = Desk.metric(amounts,"可付现金","")
	_tax_note = Desk.metric(amounts,"结算后","")
	Desk.label(_tax,"出发矿层 · "+str(RaidRoutes.ROUTES[id].name),Desk.QUIET)
	var row := InventorySkin.row(_tax,6)
	var pick := MenuButton.new()
	pick.text = "选藏品抵扣"
	Desk.button_style(pick)
	row.add_child(pick)
	var menu := pick.get_popup()
	Desk.popup_style(menu)
	menu.hide_on_checkable_item_selection = false
	for item in EstateBusiness.collateral():
		var value := maxi(1,EstateBusiness.valuation(item)*60/100)
		menu.add_check_item("%s ×%d　%s" % [ItemDB.get_item(item.def_id).name,item.count,GameState.format_money(value)])
		menu.set_item_metadata(menu.item_count-1,item.uid)
	pick.disabled = menu.item_count == 0
	pick.tooltip_text = "仓库已鉴定藏品按估价六成抵税，多余找零"
	menu.index_pressed.connect(func(index: int):
		var uid := int(menu.get_item_metadata(index))
		var checked := not menu.is_item_checked(index)
		menu.set_item_checked(index,checked)
		if checked: pledges.append(uid)
		else: pledges.erase(uid)
		_update_tax())
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	Desk.button(row,"重选矿层",open_modal)
	Desk.button(row,"返回筹款",close_modal)
	Desk.button(row,"确认并下井",func():
		tax_confirmed = true
		_choose(_tax_route),true)
	_tax.show()
	_update_tax()


func _update_tax() -> void:
	var total := EstateBusiness.tax()+int(GameState.business.get("arrears",0))
	var cash := mini(total,maxi(0,GameState.gold-int(GameState.departure_quote(_tax_route).fee)))
	var rest := total-cash
	for uid in pledges:
		if rest<=0: break
		var item := GameState.stash.get_by_uid(int(uid))
		if item!=null: rest -= maxi(1,EstateBusiness.valuation(item)*60/100)
	_tax_total.text = GameState.format_money(total)
	_tax_cash.text = GameState.format_money(cash)
	_tax_note.text = "欠 "+GameState.format_money(rest) if rest>0 else "找零 "+GameState.format_money(-rest) if rest<0 else "结清"
	_tax_note.add_theme_color_override("font_color",Desk.RED if rest>0 else Desk.CREAM)
