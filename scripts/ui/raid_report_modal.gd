class_name RaidReportModal
extends CanvasLayer

signal closed

var _body: VBoxContainer
var _store: Button
var _sell: Button
var _legacy_quote := {}
var _store_quote := {}
var _cash_quote := {}
var _notice: Label
var _receipt: ScrollContainer
var _details_button: Button
var _sale_value: HBoxContainer


func _ready() -> void:
	layer = 35
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.05,0.045,0.08,0.65)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	panel.custom_minimum_size.x = 400
	center.add_child(panel)
	_body = InventorySkin.column(panel,4)


func open_modal() -> void:
	var report := GameState.last_raid_report
	if report.is_empty(): return
	for node in _body.get_children():
		_body.remove_child(node)
		node.queue_free()
	var success: bool = report.get("extracted",false)
	var route_id := str(report.get("route",""))
	var head := InventorySkin.row(_body,8)
	if RaidRoutes.ROUTES.has(route_id):
		var route: Dictionary = RaidRoutes.ROUTES[route_id]
		InventorySkin.picture(head,load("res://assets/sprites/ui/lift_%s.png" % route_id),Vector2(72,34),route.name)
	var heading := InventorySkin.column(head,2)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := InventorySkin.label(heading,"安全撤离" if success else "紧急救回",InventorySkin.GOLD if success else InventorySkin.DANGER)
	title.add_theme_font_size_override("font_size",12)
	var night := "第 %d 夜" % int(report.get("day_completed",1))
	if RaidRoutes.ROUTES.has(route_id):
		night += " · " + str(RaidRoutes.ROUTES[route_id].name)
	InventorySkin.label(heading,night,InventorySkin.SILVER)
	InventorySkin.rule(_body)
	var overview := InventorySkin.column(_body,4)
	var stats := InventorySkin.row(overview,8)
	var worth := ("带回估值" if success else "保全估值") if report.has("finds") else "携具总值"
	InventorySkin.label(stats,worth,InventorySkin.SILVER)
	var money := InventorySkin.money_box(stats,int(report.get("finds_value",report.get("loot_value",0))))
	money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metric(stats,"lantern","最深","%d m" % int(report.get("max_depth_m",0)))
	_metric(stats,"pickaxe","采掘",str(int(report.get("blocks_mined",0))))
	_metric(stats,"primary","讨伐",str(int(report.get("kills",0))))
	if not success:
		var loss := InventorySkin.label(overview,"%s · 遗失 %d 件" % [str(report.get("subtitle","")).get_slice("（",0),int(report.get("lost_items",0))],InventorySkin.DANGER)
		loss.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gallery(overview, report)
	_receipt = ScrollContainer.new()
	_receipt.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_receipt.custom_minimum_size.y = 116
	_receipt.focus_mode = Control.FOCUS_ALL
	_receipt.accessibility_name = "撤离明细"
	_body.add_child(_receipt)
	var paper := InventorySkin.column(_receipt,4)
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_button = InventorySkin.disclosure(head,"明细",_receipt,"查看撤离记录、费用与托运回执")
	_details_button.toggled.connect(func(on: bool): overview.visible = not on)
	var details := InventorySkin.label(paper,str(report.get("subtitle","")),InventorySkin.SILVER)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.label(paper,"最深 %d m　采掘 %d　讨伐 %d" % [int(report.get("max_depth_m",0)),int(report.get("blocks_mined",0)),int(report.get("kills",0))],InventorySkin.SILVER)
	if report.has("entry_fee"):
		var fares := InventorySkin.row(paper,6)
		InventorySkin.label(fares,"入井费",InventorySkin.MUTED)
		InventorySkin.money_box(fares,int(report.entry_fee))
		if success:
			InventorySkin.label(fares,"撤离费",InventorySkin.MUTED)
			InventorySkin.money_box(fares,int(report.exit_fee))
	if int(report.get("home_recovered",0)) > 0:
		InventorySkin.heading(overview,"safe","救回 %d 件" % int(report.home_recovered),InventorySkin.SAFE)
		InventorySkin.heading(paper,"safe","救援已送回 %d 件 · 请查收仓库或待领包裹" % int(report.home_recovered),InventorySkin.SAFE)
	var last: Dictionary = report.get("shipment",{})
	var receipts: Array = last.get("earlier",[]).duplicate()
	if not last.is_empty(): receipts.append(last)
	for receipt: Dictionary in receipts:
		var posted := InventorySkin.row(paper,6)
		InventorySkin.heading(posted,"stash","索道已送达",InventorySkin.SAFE)
		var location := PackedStringArray()
		for place in receipt.places: location.append("%s ×%d" % [place.place,place.count])
		InventorySkin.picture(posted,InventorySkin.item_icon(receipt.id),Vector2(22,18))
		InventorySkin.label(posted,"%s ×%d" % [ItemDB.get_item(receipt.id).name,receipt.count])
		InventorySkin.label(posted,"运费",InventorySkin.MUTED)
		InventorySkin.money_box(posted,int(receipt.fee))
		var places := InventorySkin.label(paper,"、".join(location),InventorySkin.SILVER)
		places.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_details_button.icon = InventorySkin.symbol("stash")
	var partner := GameState.active_partner_id
	var profile := ItemDB.get_girl(partner)
	if not profile.is_empty():
		var row := InventorySkin.row(paper,6)
		var portrait := AtlasTexture.new()
		portrait.atlas = load(profile.portrait)
		portrait.region = Rect2(0,0,portrait.atlas.get_width()/4.0,portrait.atlas.get_height())
		InventorySkin.picture(row,portrait,Vector2(26,30),profile.name)
		var topic := "injured" if not success else ("big_loot" if int(report.get("finds_value",report.get("loot_value",0))) >= 450 else "daily")
		var quote := InventorySkin.label(row,NarrativeDB.get_girl_line(partner,topic),InventorySkin.SILVER)
		quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.rule(_body)
	var actions := InventorySkin.row(_body,6)
	_sale_value = InventorySkin.money_box(actions)
	if report.has("finds"):
		_store = InventorySkin.action(actions,"分类入库",_handle.bind(false),true)
		_store.tooltip_text = "把本趟带回的矿石与藏品优先送入相应专箱，余下放入仓库"
		_sell = InventorySkin.action(actions,"出售散货",_handle.bind(true))
		_sell.tooltip_text = "出售本趟背包内的白至紫色散货。礼物和金红藏品留给你单独处置。"
		_refresh_actions()
	else:
		# Reports from earlier saves have a total and no per-stack records.
		_sell = InventorySkin.action(actions,"出售散货",_sell_legacy)
		_sell.tooltip_text = EstateBuyback.BULK_HINT
		_quote_legacy()
	actions.move_child(_sale_value,-1)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(space)
	InventorySkin.action(actions,"返回庄园",close_modal)
	_notice = InventorySkin.label(_body,"",InventorySkin.SAFE)
	_notice.hide()
	show()


func _metric(parent: Control, mark: String, caption: String, value: String) -> void:
	var cell := InventorySkin.row(parent,2)
	cell.tooltip_text = caption + " " + value
	cell.accessibility_name = cell.tooltip_text
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	InventorySkin.picture(cell,InventorySkin.symbol(mark),Vector2(12,12))
	InventorySkin.label(cell,value)


func _gallery(parent: Control, report: Dictionary) -> void:
	var counts := {}
	for item: Dictionary in report.get("finds",[]): counts[item.id] = int(counts.get(item.id,0)) + int(item.qty)
	var reds: Array = report.get("first_reds",[])
	if not report.has("finds"):
		for id: String in reds: counts[id] = 1
	if counts.is_empty():
		if report.has("finds"): InventorySkin.label(parent,"本趟没有带回矿石或藏品",InventorySkin.MUTED)
		return
	var ids := counts.keys()
	ids.sort_custom(func(a: String,b: String):
		var qa := ItemDB.get_item_rarity(a)
		var qb := ItemDB.get_item_rarity(b)
		if qa != qb: return qa > qb
		return int(ItemDB.get_item(a).sell_value)*int(counts[a]) > int(ItemDB.get_item(b).sell_value)*int(counts[b]))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 87 if ids.size()>4 else 63
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = mini(4,ids.size())
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL if ids.size() > 1 else Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",3)
	scroll.add_child(grid)
	var caption := InventorySkin.label(parent,"")
	var group := ButtonGroup.new()
	for id: String in ids:
		var item := ItemDB.get_item(id)
		var color: Color = ItemDB.get_rarity_info(ItemDB.get_item_rarity(id)).color
		var cell := InventorySkin.action(grid,"")
		cell.custom_minimum_size = Vector2(82,60)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.toggle_mode = true
		cell.button_group = group
		cell.add_theme_stylebox_override("normal",InventorySkin.flat(InventorySkin.WELL,InventorySkin.LINE.lerp(color,0.60),2,2))
		cell.add_theme_stylebox_override("pressed",InventorySkin.flat(InventorySkin.TILE,color,2,2))
		cell.tooltip_text = "%s ×%d · %s" % [item.name,counts[id],GameState.format_money(int(item.sell_value)*int(counts[id]))]
		if id in reds: cell.tooltip_text += " · 首次带回"
		cell.accessibility_name = cell.tooltip_text
		var art := InventorySkin.picture(cell,InventorySkin.item_preview(id),Vector2.ZERO)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_top = 4
		art.offset_bottom = -4
		if counts[id] > 1:
			var quantity := InventorySkin.label(cell,"×%d" % counts[id])
			quantity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			quantity.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			quantity.offset_right = -3
			quantity.offset_bottom = -2
		if id in reds:
			var seal := InventorySkin.label(cell,"新",Color("#ffe0b1"))
			seal.position = Vector2(3,3)
			seal.add_theme_stylebox_override("normal",InventorySkin.flat(Color("#693247"),Color("#d58786"),2,0))
		var select := func():
			cell.button_pressed = true
			caption.text = item.name
			caption.add_theme_color_override("font_color",color)
		cell.pressed.connect(select)
		cell.focus_entered.connect(select)
		if id == ids[0]: select.call()


func _refresh_actions() -> void:
	_store_quote = GameState.handle_return_finds(false)
	_cash_quote = GameState.handle_return_finds(true)
	_store.disabled = _store_quote.count == 0
	_sell.disabled = _cash_quote.count == 0
	InventorySkin.set_money_box(_sale_value,int(_cash_quote.coins))
	_sale_value.visible = not _sell.disabled


func _handle(sell: bool) -> void:
	var result := GameState.handle_return_finds(sell, true, _cash_quote if sell else _store_quote)
	if result.get("changed", false): _notice.text = "货品或收件位置已变化，请核对新回执"
	elif not result.get("saved", true): _notice.text = "存档写入失败，物品已保留，可重试"
	else:
		_notice.text = ("已出售 %d 件 · %s" % [result.count,GameState.format_money(result.coins)]) if sell else "已入库 %d 件" % result.count
		if result.left > 0: _notice.text += "　随身保留 %d 件" % result.left
	_notice.show()
	_refresh_actions()
	if result.count > 0: AudioManager.play_sfx("sfx_coin" if sell else "sfx_rummage",-5.0)


func _quote_legacy() -> void:
	_legacy_quote = EstateBuyback.quote("smith", EstateBuyback.BACKPACK)
	_sell.disabled = _legacy_quote.count == 0
	InventorySkin.set_money_box(_sale_value,int(_legacy_quote.gold))
	_sale_value.visible = not _sell.disabled


func _sell_legacy() -> void:
	var result := EstateBuyback.settle(_legacy_quote)
	if not result.ok:
		_notice.text = result.msg
		_notice.show()
		_quote_legacy()
		return
	close_modal()


func close_modal() -> void:
	if not visible: return
	var report := GameState.last_raid_report
	GameState.last_raid_report = {}
	if not SaveSystem.save_game():
		GameState.last_raid_report = report
		_notice.text = "存档写入失败，请重试"
		_notice.show()
		return
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()
