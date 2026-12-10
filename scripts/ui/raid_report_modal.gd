class_name RaidReportModal
extends CanvasLayer

signal closed
signal go_auction_requested
signal redeploy_requested

const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const Reveal := preload("res://scripts/ui/settlement_reveal.gd")

var _reveal: Tween
var _estimate: int
var _total: Label
var _stamp: HBoxContainer
var _lead_find: Control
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
var _auction_btn: Button
var _redeploy_btn: Button


func _ready() -> void:
	visibility_changed.connect(func():
		if not visible: _finish_reveal())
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
	_finish_reveal()
	for node in _body.get_children():
		_body.remove_child(node)
		node.queue_free()
	_lead_find = null
	var success: bool = report.get("extracted",false)
	var reveal_return := GameState.pending_return_chime
	GameState.pending_return_chime = false
	var route_id := str(report.get("route",""))
	var head := InventorySkin.row(_body,8)
	if RaidRoutes.ROUTES.has(route_id):
		var route: Dictionary = RaidRoutes.ROUTES[route_id]
		InventorySkin.picture(head,load("res://assets/sprites/ui/lift_%s.png" % route_id),Vector2(72,34),route.name)
	var heading := InventorySkin.column(head,2)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := InventorySkin.label(heading,"安全撤离" if success else "紧急救回",InventorySkin.GOLD if success else InventorySkin.DANGER)
	InventorySkin.menu_caption(title)
	var night := "第 %d 夜" % int(report.get("day_completed",1))
	if RaidRoutes.ROUTES.has(route_id):
		night += " · " + str(RaidRoutes.ROUTES[route_id].name)
	InventorySkin.label(heading,night,InventorySkin.SILVER)
	InventorySkin.rule(_body)
	var overview := InventorySkin.column(_body,4)
	var has_loss := not success and report.has("lost_value")
	var has_harvest := success and report.has("finds")
	if has_harvest:
		if report.has("finds_value"):
			_estimate = int(report.finds_value)
		else:
			_estimate = 0
			for entry: Dictionary in report.finds:
				_estimate += int(entry.get("value",int(ItemDB.get_item(entry.id).sell_value)*int(entry.qty)))
		_value_headline(overview,"带出物资总估值",_harvest_verdict(report,_estimate),CounterSkin.INK)
	elif has_loss:
		_estimate = int(report.lost_value)
		_value_headline(overview,"损失物资总估值",_loss_verdict(_estimate,int(report.lost_items)),CounterSkin.RUBRIC)
	var stats := InventorySkin.row(overview,8)
	if not has_harvest and not has_loss:
		InventorySkin.label(stats,"保全估值" if report.has("finds") else "携具总值",InventorySkin.SILVER)
		var money := InventorySkin.money_box(stats,int(report.get("finds_value",report.get("loot_value",0))))
		money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metric(stats,"lantern","最深","%d m" % int(report.get("max_depth_m",0)))
	_metric(stats,"pickaxe","采掘",str(int(report.get("blocks_mined",0))))
	_metric(stats,"primary","讨伐",str(int(report.get("kills",0))))
	if not success:
		if not has_loss: InventorySkin.label(overview,"损失估值未留档",InventorySkin.MUTED)
		var loss := InventorySkin.label(overview,"%s · 遗失 %d 件" % [str(report.get("subtitle","")).get_slice("（",0),int(report.get("lost_items",0))],InventorySkin.DANGER)
		loss.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if has_loss:
		_protected_list(overview,report)
	else:
		_gallery(overview,report,success and reveal_return)
	_receipt = ScrollContainer.new()
	_receipt.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_receipt.custom_minimum_size.y = 116
	_receipt.focus_mode = Control.FOCUS_ALL
	_receipt.accessibility_name = "撤离明细"
	_body.add_child(_receipt)
	var paper := InventorySkin.column(_receipt,4)
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_button = InventorySkin.disclosure(head,"明细",_receipt,"查看撤离记录、费用与托运回执")
	_details_button.toggled.connect(func(on: bool):
		_finish_reveal()
		overview.visible = not on)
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
	var back := InventorySkin.action(actions,"返回庄园",close_modal)
	var flow_row := InventorySkin.row(_body, 6)
	var flow_lbl := InventorySkin.label(flow_row, "快捷流转", InventorySkin.MUTED)
	flow_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var flow_spacer := Control.new()
	flow_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow_row.add_child(flow_spacer)
	_auction_btn = InventorySkin.action(flow_row, "前往拍卖搏高价", func():
		if _close_and_save():
			go_auction_requested.emit(), true)
	_auction_btn.tooltip_text = "保留的金红秘宝可直接带去拍卖会竞价出售"
	_redeploy_btn = InventorySkin.action(flow_row, "快速再下一趟", func():
		if _close_and_save():
			redeploy_requested.emit())
	_redeploy_btn.tooltip_text = "免跑图，直接打开竖井出征界面准备下一趟下矿"
	_refresh_flow_shortcuts()
	_notice = InventorySkin.label(_body,"",InventorySkin.SAFE)
	_notice.hide()
	show()
	if _lead_find != null: _lead_find.grab_focus()
	else: back.grab_focus()
	if has_harvest or has_loss:
		if reveal_return:
			_reveal = Reveal.play(self,_estimate,_total,_stamp)
			AudioManager.play_sfx("sfx_counter_unfold",-6.0,0.03)
		else: Reveal.finish(_estimate,_total,_stamp)


func _value_headline(parent: Control, caption: String, verdict: String, ink: Color) -> void:
	var row := InventorySkin.row(CounterSkin.panel(parent,CounterSkin.VELLUM,10,4),10)
	var ledger := InventorySkin.column(row,0)
	ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CounterSkin.label(ledger,caption,CounterSkin.FADED)
	_total = CounterSkin.label(ledger,GameState.format_money(0),ink)
	_total.add_theme_font_size_override("font_size",24)
	_total.accessibility_name = caption + " · " + GameState.format_money(_estimate)
	var slot := Control.new()
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slot)
	_stamp = InventorySkin.row(slot,4)
	InventorySkin.picture(_stamp,CounterSkin.seal(false),Vector2(24,27))
	var title := CounterSkin.label(_stamp,verdict,CounterSkin.RUBRIC)
	title.add_theme_font_size_override("font_size",24)
	title.accessibility_name = "本趟评语 · " + verdict
	slot.custom_minimum_size = _stamp.get_combined_minimum_size()
	_stamp.size = slot.custom_minimum_size
	_stamp.pivot_offset = (_stamp.size * Vector2(0.5,1)).round()


func _harvest_verdict(report: Dictionary, value: int) -> String:
	if not report.get("first_reds",[]).is_empty(): return "首获赤珍"
	for entry: Dictionary in report.finds:
		var item := ItemDB.get_item(entry.id)
		if item.get("cat")=="loot" and int(item.get("rarity",0))==6: return "携珍而归"
	if value >= 1000: return "满载而归"
	if value >= 450: return "大有斩获"
	if value > 0: return "小有所获"
	return "平安是福"


func _loss_verdict(value: int, count: int) -> String:
	if count == 0: return "货物无损"
	if value >= 1000: return "损失惨重"
	if value >= 450: return "伤筋动骨"
	if value >= 100: return "折了本钱"
	return "略有折损"


func _protected_list(parent: Control, report: Dictionary) -> void:
	var groups: Dictionary = report.protected_items.duplicate(true)
	var freight := {}
	var last: Dictionary = report.get("shipment",{})
	if not last.is_empty():
		var receipts: Array = last.get("earlier",[]).duplicate()
		receipts.append(last)
		for entry: Dictionary in receipts:
			freight[entry.id] = int(freight.get(entry.id,0)) + int(entry.count)
	groups["freight"] = freight
	InventorySkin.heading(parent,"safe","已保全物资",InventorySkin.SAFE)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",2)
	scroll.add_child(grid)
	var headings := {"safe":"安全箱","keys":"钥匙串","fittings":"配件返还","freight":"索道已送达","insured":"投保保全"}
	for kind: String in headings:
		var items: Dictionary = groups.get(kind,{})
		for id: String in items:
			var title := "%s ×%d" % [ItemDB.get_item(id).name,items[id]]
			var tile := PanelContainer.new()
			grid.add_child(tile)
			tile.focus_mode = Control.FOCUS_ALL
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var normal := InventorySkin.flat(InventorySkin.WELL,InventorySkin.LINE,1,2)
			var focused := InventorySkin.flat(InventorySkin.WELL,InventorySkin.SAFE,1,2)
			tile.add_theme_stylebox_override("panel",normal)
			tile.focus_entered.connect(func(): tile.add_theme_stylebox_override("panel",focused))
			tile.focus_exited.connect(func(): tile.add_theme_stylebox_override("panel",normal))
			var row := InventorySkin.row(tile,5)
			InventorySkin.picture(row,InventorySkin.item_icon(id),Vector2(26,26))
			var text := InventorySkin.column(row,0)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var name_tag := InventorySkin.label(text,title)
			InventorySkin.menu_caption(name_tag)
			name_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			InventorySkin.label(text,headings[kind],InventorySkin.SAFE)
			tile.tooltip_text = title + " · " + headings[kind]
			tile.accessibility_name = tile.tooltip_text
			if _lead_find == null: _lead_find = tile
	if grid.get_child_count()==0:
		scroll.hide()
		InventorySkin.label(parent,"没有保住物资",InventorySkin.MUTED)
	else:
		var rows := mini(3,ceili(grid.get_child_count()/2.0))
		var tile := grid.get_child(0) as Control
		scroll.custom_minimum_size.y = rows * tile.get_combined_minimum_size().y + (rows-1)*2


func _finish_reveal() -> void:
	if _reveal == null: return
	_reveal.kill()
	_reveal = null
	Reveal.finish(_estimate,_total,_stamp)


func _metric(parent: Control, mark: String, caption: String, value: String) -> void:
	var cell := InventorySkin.row(parent,2)
	cell.tooltip_text = caption + " " + value
	cell.accessibility_name = cell.tooltip_text
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	InventorySkin.picture(cell,InventorySkin.symbol(mark),Vector2(12,12))
	InventorySkin.label(cell,value)


func _gallery(parent: Control, report: Dictionary, celebrate: bool) -> void:
	var counts := {}
	for item: Dictionary in report.get("finds",[]): counts[item.id] = int(counts.get(item.id,0)) + int(item.qty)
	var values := {}
	for entry: Dictionary in report.get("finds",[]):
		values[entry.id] = int(values.get(entry.id,0)) + int(entry.get("value",int(ItemDB.get_item(entry.id).sell_value)*int(entry.qty)))
	var reds: Array = report.get("first_reds",[])
	if not report.has("finds"):
		for id: String in reds: counts[id] = 1
	if counts.is_empty():
		if report.has("finds"): InventorySkin.label(parent,"本趟没有带回新物资",InventorySkin.MUTED)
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
	InventorySkin.menu_caption(caption)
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
		var highlighted := InventorySkin.flat(InventorySkin.TILE,color,2,2)
		cell.add_theme_stylebox_override("pressed",highlighted)
		cell.add_theme_stylebox_override("hover_pressed",highlighted)
		cell.add_theme_stylebox_override("hover",InventorySkin.flat(InventorySkin.TILE,InventorySkin.SILVER,2,2))
		cell.tooltip_text = "%s ×%d · %s" % [item.name,counts[id],GameState.format_money(int(values.get(id,int(item.sell_value)*int(counts[id]))))]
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
			caption.text = cell.tooltip_text
			caption.add_theme_color_override("font_color",color)
		cell.pressed.connect(select)
		cell.focus_entered.connect(select)
		if _lead_find == null:
			_lead_find = cell
			select.call()
		var index := cell.get_index()
		if celebrate and index < 4:
			art.modulate = Color(0.38,0.33,0.31)
			art.offset_top += 4
			art.offset_bottom += 4
			var reveal := art.create_tween()
			reveal.tween_interval(0.06 + 0.1 * index)
			reveal.tween_property(art,"modulate",Color.WHITE,0.16)
			reveal.parallel().tween_property(art,"offset_top",4,0.16)
			reveal.parallel().tween_property(art,"offset_bottom",-4,0.16)


func _refresh_actions() -> void:
	_store_quote = GameState.handle_return_finds(false)
	_cash_quote = GameState.handle_return_finds(true)
	_store.disabled = _store_quote.count == 0
	_sell.disabled = _cash_quote.count == 0
	InventorySkin.set_money_box(_sale_value,int(_cash_quote.coins))
	_sale_value.visible = not _sell.disabled


func _has_auction_treasures() -> bool:
	for inv in [GameState.backpack, GameState.safe_box, GameState.stash]:
		if inv == null: continue
		for inst in inv.items:
			var r := ItemDB.get_item_rarity(inst.def_id)
			var cat := str(ItemDB.get_item(inst.def_id).get("cat", ""))
			if cat == "loot" and (r == 0 or r >= 5):
				return true
	return false


func _refresh_flow_shortcuts() -> void:
	if _auction_btn != null:
		_auction_btn.visible = GameState.day >= 2 and _has_auction_treasures()
	if _redeploy_btn != null:
		_redeploy_btn.visible = true


func _handle(sell: bool) -> void:
	var result := GameState.handle_return_finds(sell, true, _cash_quote if sell else _store_quote)
	if result.get("changed", false): _notice.text = "货品或收件位置已变化，请核对新回执"
	elif not result.get("saved", true): _notice.text = "存档写入失败，物品已保留，可重试"
	else:
		_notice.text = ("已出售 %d 件 · %s" % [result.count,GameState.format_money(result.coins)]) if sell else "已入库 %d 件" % result.count
		if result.left > 0:
			_notice.text += "　金红/礼物已留 %d 件" % result.left if (sell and _has_auction_treasures()) else ("　随身保留 %d 件" % result.left)
	_notice.show()
	_refresh_actions()
	_refresh_flow_shortcuts()
	var committed: bool = int(result.count)>0 and not result.get("changed",false) and result.get("saved",true)
	UiFeedback.result(_sell if sell else _store,committed,"sfx_coin" if sell else "sfx_pack")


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


func _close_and_save() -> bool:
	if not visible: return false
	var report := GameState.last_raid_report
	GameState.last_raid_report = {}
	if not SaveSystem.save_game():
		GameState.last_raid_report = report
		_notice.text = "存档写入失败，请重试"
		_notice.show()
		return false
	hide()
	return true


func close_modal() -> void:
	if not _close_and_save():
		return
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
