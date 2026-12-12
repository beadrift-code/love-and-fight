extends "res://scripts/ui/gatehouse_day_report.gd"


func present(book: Dictionary) -> void:
	_begin("灰鸦拍卖行 · 收盘报告",int(book.day))
	var estimate := int(book.estimate) if int(book.valued_lots)==EstateBusiness.LOTS_PER_SESSION else -1
	_headline("上拍拍品总估值",estimate,book.verdict,false,"未完整留档")
	_result_line("本场净利",_signed(book.profit) if book.complete else "缺录","成交 %d　流拍 %d" % [book.sold,book.rows.size()-int(book.sold)])
	var table := GridContainer.new()
	table.columns = 5
	table.add_theme_constant_override("h_separation",8)
	table.add_theme_constant_override("v_separation",2)
	_details.add_child(table)
	for caption in ["","拍品","结果","落槌价","本件费用"]:
		CounterSkin.label(table,caption,CounterSkin.FADED)
	for row: Dictionary in book.rows:
		InventorySkin.picture(table,InventorySkin.item_icon(row.id),Vector2(19,19))
		var title := str(ItemDB.get_item(row.id).get("name",row.id))
		if int(row.qty)>1: title += " ×%d" % row.qty
		var name_tag := CounterSkin.label(table,title,CounterSkin.INK)
		name_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CounterSkin.label(table,"成交" if row.sold else ("追价流拍" if row.shill_failed else "流拍"),CounterSkin.INK if row.sold else CounterSkin.RUBRIC)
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
