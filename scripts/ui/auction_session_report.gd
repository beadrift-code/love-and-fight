extends "res://scripts/ui/gatehouse_day_report.gd"


const GREEN := Color("#89dfb7")
const RED := Color("#ff998d")


func present(book: Dictionary) -> void:
	_begin("灰鸦拍卖行 · 收盘报告",int(book.day))
	var estimate := int(book.estimate) if int(book.valued_lots)==book.rows.size() else -1
	_headline("本场拍品总估值",estimate,book.verdict,false,"未完整留档")
	_result_line("实际到账",_signed(book.cash) if book.complete else "缺录","成交 %d　流拍 %d" % [book.sold,book.rows.size()-int(book.sold)])
	if book.complete:
		_result_line("本场净利",_signed(book.profit),"")
	var ribbon := InventorySkin.row(_overview,6)
	ribbon.alignment=BoxContainer.ALIGNMENT_CENTER
	for i in book.rows.size():
		_lot_card(ribbon,book.rows[i],i+1)
	var table := GridContainer.new()
	table.columns = 5
	table.add_theme_constant_override("h_separation",8)
	table.add_theme_constant_override("v_separation",2)
	_details.add_child(table)
	for caption in ["","拍品","结果","落槌价","本件费用"]:
		CounterSkin.label(table,caption,CounterSkin.FADED)
	for i in book.rows.size():
		var row: Dictionary=book.rows[i]
		InventorySkin.picture(table,InventorySkin.item_icon(row.id),Vector2(19,19))
		var title := str(ItemDB.get_item(row.id).get("name",row.id))
		if not row.get("finish",{}).is_empty(): title=Loc.t(title)+" · "+ItemInstance.Finish.caption(row.id,row.finish)
		if int(row.qty)>1: title += " ×%d" % row.qty
		var name_tag := CounterSkin.label(table,"%02d  "%(i+1)+title,CounterSkin.INK)
		name_tag.custom_minimum_size.x=118
		name_tag.clip_text=true
		name_tag.tooltip_text=title
		name_tag.mouse_filter=Control.MOUSE_FILTER_PASS
		name_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CounterSkin.label(table,"成交" if row.sold else ("追价流拍" if row.shill_failed else "流拍"),GREEN if row.sold else RED)
		CounterSkin.label(table,GameState.format_money(row.price) if row.sold else "—",CounterSkin.INK)
		CounterSkin.label(table,GameState.format_money(row.fee) if int(row.fee)>=0 else "缺录",CounterSkin.FADED)
	InventorySkin.rule(_details)
	if book.complete:
		var fees := "佣金 %s　流拍费 %s　开场净支 %s" % [GameState.format_money(book.commission),GameState.format_money(book.unsold_fee),GameState.format_money(book.opening)]
		CounterSkin.label(_details,fees,CounterSkin.FADED)
		CounterSkin.label(_details,"成交总额 %s　已售货成本 %s" % [GameState.format_money(book.gross),GameState.format_money(book.basis)],CounterSkin.INK)
		var total := InventorySkin.row(CounterSkin.panel(_details,CounterSkin.WINE,6,3),8)
		CounterSkin.label(total,"本场净利　"+_signed(book.profit),CounterSkin.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CounterSkin.label(total,"钱袋净变化　"+_signed(book.cash))
	else:
		CounterSkin.label(_details,"旧账缺少费用或成本，本场净利无法核算。",CounterSkin.RUBRIC)
	_finish("拍品明细")


func _lot_card(ribbon: HBoxContainer,row: Dictionary,number: int) -> void:
	var border := Color("#497265") if row.sold else Color("#834752")
	var panel := PanelContainer.new()
	panel.set_meta("lot_card",true)
	ribbon.add_child(panel)
	panel.add_theme_stylebox_override("panel",InventorySkin.flat(Color("#10141e"),border,4,4))
	var box := InventorySkin.column(panel,2)
	var title := str(ItemDB.get_item(row.id).get("name",row.id))
	var thumb:=InventorySkin.picture(box,InventorySkin.item_preview(row.id),Vector2(74,53),title)
	if not row.get("finish",{}).is_empty():
		thumb.draw.connect(func():preload("res://scripts/ui/clock_seal.gd").badge(thumb,Vector2(63,42),row.id,row.finish))
	var caption := CounterSkin.label(box,"%02d "%number+Loc.t("成交" if row.sold else "流拍"),GREEN if row.sold else RED)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
