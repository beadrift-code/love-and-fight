extends ColorRect

signal dismissed

const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const Brass := preload("res://scripts/ui/gatehouse_pixels.gd")
var plates := Brass.new(false)
const Reveal := preload("res://scripts/ui/settlement_reveal.gd")
var _paper: PanelContainer
var _body: VBoxContainer
var _overview: VBoxContainer
var _details: VBoxContainer
var _error: Label
var _close: Button
var _more: Button
var _estimate: int
var _total: Label
var _stamp: VBoxContainer
var _reveal: Tween


func _ready() -> void:
	color = Color(0.08,0.06,0.08,0.73)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper = CounterSkin.panel(center,CounterSkin.VELLUM,12,8)
	_body = InventorySkin.column(_paper,6)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): _settle_reveal())
	hide()


func present_first_sale(a: Dictionary) -> void:
	var slip: Dictionary = a.settlement
	_begin("灰鸦拍卖行 · 封渊晶核",int(a.day))
	_headline("钱袋净变化",int(slip.cash)-int(slip.opening)-int(slip.old_debt),"慧眼识珍",false,"")
	_result_line("成交价",GameState.format_money(slip.price),"佣金 " + GameState.format_money(slip.fee))
	_result_line("落槌净入账",_signed(int(slip.cash)),"开场净支 " + GameState.format_money(slip.opening))
	_finish("")


func present_first_purchase(v: Dictionary) -> void:
	_begin("回收小屋 · 首单藏品",int(v.day))
	var row := InventorySkin.row(_overview,12)
	var mount := CounterSkin.panel(row,CounterSkin.OAK,8,6)
	var art := InventorySkin.picture(mount,InventorySkin.item_preview(v.id),Vector2(76,96))
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var detail := InventorySkin.column(row,5)
	detail.custom_minimum_size.x = 366
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CounterSkin.label(detail,ItemDB.get_item(v.id).name,CounterSkin.RUBRIC).add_theme_font_size_override("font_size",18)
	CounterSkin.label(detail,"壳里藏着一座空酒窖。转动底座，小门就开了。",CounterSkin.INK).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var quote := GameState.merchant_buyback_price(v.id,"furniture")
	var paid := int(v.offer)+int(v.get("expert_fee",0))
	CounterSkin.label(detail,"总支出 %s　基础估值 %s" % [GameState.format_money(paid),GameState.format_money(v.worth)],CounterSkin.INK)
	CounterSkin.label(detail,"家具商回收 %s · 陈列可为薇薇安的房间加 10 舒适度" % GameState.format_money(quote),CounterSkin.RUBRIC).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var remaining := GameState.gold + quote - EstateBusiness.current_tax_target(quote - int(v.offer))
	var outcome := "可余" if remaining >= 0 else "尚缺"
	CounterSkin.label(detail,"若现在卖出，预留税款后%s %s" % [outcome,GameState.format_money(absi(remaining))],CounterSkin.INK).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_headline("基础差价（未变现）",int(v.worth)-paid,"捡漏",true,"")
	_finish("")
	_close.text = "收起藏品卡"


func present(book: Dictionary) -> void:
	_begin("回收小屋 · 日结",GameState.day)
	var recorded := not book.is_empty()
	var partial := recorded and int(book.first)>1
	var caption := "已记收货总估值" if partial else "收进藏品总估值"
	var value := int(book.stock_in) if recorded else -1
	_headline(caption,value,EstateBusiness.gatehouse_verdict(book),true,"未留账")
	if recorded:
		var net := int(book.received)-int(book.spent)+int(book.stock_in)-int(book.stock_out)
		_result_line("钱袋净变化",_signed(int(book.received)-int(book.spent)),"")
		_result_line("预估盈亏 · 未兑现",_signed(net),"收货 %d　供货 %d　送客 %d" % [book.bought,book.sold,book.passed])
		if partial: CounterSkin.label(_overview,"旧账缺页 · 从第 %d 位来客起计" % book.first,CounterSkin.RUBRIC)
		CounterSkin.label(_details,"盈利  %s　　亏损及费用  %s" % [GameState.format_money(book.gain),GameState.format_money(book.loss)],CounterSkin.INK)
		InventorySkin.rule(_details)
		var fees := int(book.get("expert_fees",0))
		_amount("收货花费",int(book.spent)-fees)
		if fees > 0: _amount("鉴定费用",fees)
		_amount("供货收款",int(book.received))
		_amount("收进货估值",int(book.stock_in))
		_amount("交出货估值",int(book.stock_out))
		CounterSkin.label(_details,"货值按交易当时最高商人回收价估算。",CounterSkin.FADED)
	_finish("收支明细" if recorded else "")


func _begin(caption: String, day: int) -> void:
	_settle_reveal()
	_paper.custom_minimum_size.x = 432
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var head := InventorySkin.row(_body,8)
	CounterSkin.label(head,caption,CounterSkin.INK).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CounterSkin.label(head,"第 %d 天" % day,CounterSkin.FADED)
	_overview = InventorySkin.column(_body,8)
	_details = InventorySkin.column(_body,4)
	_details.hide()


func _headline(caption: String, amount: int, verdict: String, gatehouse: bool, missing: String) -> void:
	var row := InventorySkin.row(_overview,10)
	var mount := CounterSkin.panel(row,CounterSkin.MOSS if gatehouse else CounterSkin.WINE,12,9)
	mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount_box := InventorySkin.column(mount,4)
	CounterSkin.label(amount_box,caption,CounterSkin.CREAM)
	_estimate = amount
	_total = CounterSkin.label(amount_box,missing if amount < 0 else GameState.format_money(0),CounterSkin.GOLD)
	_total.add_theme_font_size_override("font_size",24)
	_total.accessibility_name = caption + " · " + (missing if amount < 0 else GameState.format_money(amount))

	# Reserve the seal's footprint while its face moves independently of the row.
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slot)
	_stamp = InventorySkin.column(slot,2)
	var stamp := InventorySkin.picture(_stamp,CounterSkin.seal(gatehouse),Vector2(26,29))
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var words := CounterSkin.label(_stamp,verdict,CounterSkin.RUBRIC)
	words.accessibility_name = "本场评语 · %s" % verdict
	Reveal.reserve_stamp(slot, _stamp, words, verdict, 150)
	_stamp.modulate.a = 0.0


func _start_reveal() -> void:
	_reveal = Reveal.play(self,_estimate,_total,_stamp)


func _settle_reveal() -> void:
	if _reveal == null: return
	_reveal.kill()
	_reveal = null
	Reveal.finish(_estimate,_total,_stamp)


func _result_line(caption: String, amount: String, activity: String) -> void:
	var line := InventorySkin.row(_overview,8)
	CounterSkin.label(line,caption+"　"+amount,CounterSkin.INK).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CounterSkin.label(line,activity,CounterSkin.FADED)


func _finish(detail_caption: String) -> void:
	InventorySkin.rule(_body)
	_error = CounterSkin.label(_body,"",CounterSkin.RUBRIC)
	_error.hide()
	var actions := InventorySkin.row(_body,8)
	_more = null
	if not detail_caption.is_empty():
		_more = CounterSkin.action(actions,detail_caption,func():
			_settle_reveal()
			_details.visible = not _details.visible
			_overview.visible = not _details.visible
			_more.text = "返回总览" if _details.visible else detail_caption)
		_more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = CounterSkin.action(actions,"收账离席",func(): dismissed.emit(),CounterSkin.BRASS)
	_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Keep navigation within the receipt while it covers the counter.
	for button: Button in actions.get_children():
		var other := _more if button==_close and _more!=null else _close
		for side in [SIDE_LEFT,SIDE_RIGHT]: button.set_focus_neighbor(side,button.get_path_to(other))
		for side in [SIDE_TOP,SIDE_BOTTOM]: button.set_focus_neighbor(side,NodePath("."))
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.focus_next
	_style_receipt()
	show()
	_close.grab_focus()
	_start_reveal()
	AudioManager.play_sfx("sfx_page",-6.0,0.03)


func _style_receipt() -> void:
	_paper.custom_minimum_size.x=468
	_paper.add_theme_stylebox_override("panel",plates.plate(3,"normal").duplicate())
	var rim := _paper.get_theme_stylebox("panel")
	rim.set_content_margin_all(16)
	for parent in [_overview,_details]:
		for panel in parent.find_children("*","PanelContainer",true,false):
			if panel.has_meta("lot_card"): continue
			panel.add_theme_stylebox_override("panel",InventorySkin.flat(Color("#111623"),Color("#745d46"),10,6))
	for label: Label in _body.find_children("*","Label",true,false):
		label.material=null
		var ink := label.get_theme_color("font_color")
		if ink==CounterSkin.INK: label.add_theme_color_override("font_color",Color("#f7e5c5"))
		if ink==CounterSkin.FADED: label.add_theme_color_override("font_color",Color("#c0bac0"))
		if ink==CounterSkin.RUBRIC: label.add_theme_color_override("font_color",Color("#ff998d") if label==_error else Brass.LIGHT)
	for button in [_more,_close]:
		if button==null: continue
		plates.style_button(button,int(button==_close))
		button.custom_minimum_size=Vector2(128,34)


func _signed(amount: int) -> String:
	return ("+" if amount>0 else "") + GameState.format_money(amount)


func _amount(caption: String, coins: int) -> void:
	var row := InventorySkin.row(_details,8)
	CounterSkin.label(row,caption,CounterSkin.FADED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CounterSkin.label(row,GameState.format_money(coins),CounterSkin.INK)


func show_error(message: String) -> void:
	_error.text = message
	_error.show()
