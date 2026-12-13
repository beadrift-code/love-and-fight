class_name RaidReportModal
extends CanvasLayer

const SALE := preload("res://scripts/ui/sale_confirmation.gd")

signal closed
signal go_auction_requested(item_uids: Array[int])
signal journal_requested
signal stories_requested(person: String)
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
var _tax_progress: Label
var _auction_btn: Button
var _auction_items := {}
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
	if report.has("finds") and not EstateBusiness.is_foreclosed() and not GameState.ready_bounties().is_empty():
		var claim := InventorySkin.action(head,"领取",Callable(),true)
		claim.name = "CollectBounty"
		var reward := 0
		var titles := PackedStringArray()
		for i in GameState.ready_bounties():
			var q := GameState.active_quests[i]
			reward+=int(q.reward_gold)
			titles.append(Loc.t(q.title))
		claim.text=Loc.t("领赏")+" "+GameState.format_money(reward)
		claim.tooltip_text="\n".join(titles)
		claim.pressed.connect(_claim_bounty.bind(claim))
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
	if report.has("rescue_core"):
		InventorySkin.heading(overview,"safe","薇薇安已获救 · 随身安全箱保全封渊晶核",InventorySkin.SAFE)
		InventorySkin.heading(paper,"safe","与薇薇安共同撤离 · 随身安全箱保全封渊晶核",InventorySkin.SAFE)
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
		var topic := "injured" if not success else ("big_loot" if int(report.get("finds_value",report.get("loot_value",0))) >= 450 else "return_safe")
		var quote := InventorySkin.label(row,NarrativeDB.get_girl_line(partner,topic),InventorySkin.SILVER)
		quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.rule(_body)
	var actions := InventorySkin.row(_body,6)
	_sale_value = InventorySkin.money_box(actions)
	_tax_progress = InventorySkin.label(_body, "", InventorySkin.GOLD)
	if report.has("finds"):
		_store = InventorySkin.action(actions,"分类入库",_handle.bind(false),true)
		_store.tooltip_text = "把本趟带回的矿石与藏品优先送入相应专箱，余下放入仓库"
		_sell = InventorySkin.action(actions,"出售散货",_handle.bind(true))
		_sell.tooltip_text = "修复材料也会卖掉。出售本趟放进背包的白色至紫色散货，保留礼物、金色和红色藏品。"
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
	if GameState.day>=2 and FirstDay.stage() in ["","done"] and not EstateBusiness.is_foreclosed():
		var journal_title := "庄园志"
		if report.has("tour_clear"): journal_title = "巡展达成"
		elif GameState.seen_ending: journal_title = "巡展"
		elif GameState.Journey.available("vivian")!=null: journal_title = "薇薇安的心愿"
		var journal := InventorySkin.action(flow_row,journal_title,func():
			if _close_and_save(): journal_requested.emit())
		journal.name = "EstateJournal"
		journal.tooltip_text = "住客心愿 · 纹章 · 终章"
		var person := GameState.Journal.first_ready()
		if not person.is_empty():
			var link := InventorySkin.action(flow_row,"    "+Loc.t(GameState.Journal.PATHS.get(person,["领主手记"])[0]),func():
				if _close_and_save(): stories_requested.emit(person))
			link.name="LordJournal"
			link.tooltip_text=Loc.t("领主手记")+"  ·  "+GameState.Journal.goal(person)
			link.accessibility_name=link.tooltip_text
			link.custom_minimum_size=Vector2(72,21)
			link.clip_text=true
			link.draw.connect(func(): preload("res://scripts/ui/journal_ink.gd").glyph(link,Vector2(11,10),"seal",InventorySkin.SAFE))
	var flow_spacer := Control.new()
	flow_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow_row.add_child(flow_spacer)
	_auction_btn = InventorySkin.action(flow_row, "前往拍卖行", func():
		var item_uids: Array[int] = []
		item_uids.assign(_auction_items.keys())
		if _close_and_save():
			go_auction_requested.emit(item_uids), true)
	_redeploy_btn = InventorySkin.action(flow_row, "准备再下井", func():
		if _close_and_save():
			redeploy_requested.emit())
	_redeploy_btn.tooltip_text = "打开出征准备页"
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
	title.accessibility_name = "本趟评语 · %s" % verdict
	Reveal.reserve_stamp(slot, _stamp, title, verdict, 122)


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


func _claim_bounty(claim: Button) -> void:
	if claim.disabled or not visible: return
	var result := GameState.claim_return_bounties()
	if result.ok:
		claim.disabled=true
		claim.text="已领取"
		_notice.hide()
		_refresh_actions()
	else:
		_notice.text=result.msg
		_notice.show()
	UiFeedback.result(claim,result.ok,"sfx_coin")


func _refresh_actions() -> void:
	_store_quote = GameState.handle_return_finds(false)
	_cash_quote = GameState.handle_return_finds(true)
	_store.disabled = EstateBusiness.is_foreclosed() or _store_quote.count == 0
	_sell.disabled = _cash_quote.count == 0
	InventorySkin.set_money_box(_sale_value,int(_cash_quote.coins))
	_sale_value.visible = not _sell.disabled
	_show_tax_progress(int(_cash_quote.coins),int(_cash_quote.basis))
	if EstateBusiness.is_foreclosed(): _sell.disabled = true


func _show_tax_progress(proceeds: int, basis: int) -> void:
	_tax_progress.visible = not GameState.seen_ending and FirstDay.stage() not in ["rescue","reunion","tax"]
	var gap := EstateBusiness.funding_gap()
	if EstateBusiness.is_foreclosed():
		_tax_progress.text = "教会已查封庄园"
	elif gap == 0:
		_tax_progress.text = "税款已备足"
	else:
		_tax_progress.text = "税款还差 %s" % GameState.format_money(gap)
		if proceeds > 0:
			var after_sale := EstateBusiness.funding_gap(proceeds,proceeds-basis)
			_tax_progress.text += " · 卖出散货后还差 %s" % GameState.format_money(after_sale) if after_sale > 0 else " · 卖出散货即可筹足"

	var earned := int(GameState.last_raid_report.get("freight_earned",0))
	if earned>0 and EstateBusiness.freight_cap()>0 and int(GameState.business.get("freight_day",0))==int(GameState.last_raid_report.get("day_completed",-1)):
		_tax_progress.text += " · 本趟抵税 %s" % GameState.format_money(earned)


func _return_auction_items() -> Dictionary:
	var report := GameState.last_raid_report
	var found := {}
	for entry: Dictionary in report.get("finds",[]):
		var qty := int(entry.qty)
		var received: Dictionary = entry.get("auction_received",{})
		for uid: String in received:
			var units := mini(qty,int(received[uid]))
			found[int(uid)] = int(found.get(int(uid),0)) + units
			qty -= units
		if qty > 0 and int(entry.uid) > 0:
			found[int(entry.uid)] = int(found.get(int(entry.uid),0)) + qty
	var available := {}
	for item in EstateBusiness.lots():
		var count := mini(item.count,int(found.get(item.uid,0))) if report.has("finds") else item.count
		if count > 0: available[item.uid] = count
	return available


func _refresh_flow_shortcuts() -> void:
	if _auction_btn != null:
		_auction_items = _return_auction_items()
		_auction_btn.visible = FirstDay.stage() not in ["rescue","reunion","tax"] and not EstateBusiness.is_foreclosed() and GameState.day >= 2 and not _auction_items.is_empty()
		var count := 0
		for qty: int in _auction_items.values(): count += qty
		var heading := "本趟 %d 件可上拍" % count if GameState.last_raid_report.has("finds") else "%d 件可上拍" % count
		var next_day := EstateBusiness.next_auction_day()
		_auction_btn.text = heading
		if EstateBusiness.is_overdue(): _auction_btn.text += " · 先补缴欠税"
		elif next_day != GameState.day: _auction_btn.text += " · 第 %d 天开拍" % next_day
		_auction_btn.tooltip_text = "查看符合拍卖条件的物品"
		_auction_btn.accessibility_name = _auction_btn.text
	if _redeploy_btn != null:
		_redeploy_btn.visible = FirstDay.stage() not in ["reunion","tax"] and not EstateBusiness.is_foreclosed()
		_redeploy_btn.get_parent().visible = _redeploy_btn.visible or _auction_btn.visible


func _handle(sell: bool) -> void:
	if sell: SALE.ask(self, _cash_quote, _settle_return.bind(true))
	else: _settle_return(_store_quote,false)


func _settle_return(shown: Dictionary, sell: bool) -> void:
	var result := GameState.handle_return_finds(sell, true, shown)
	if result.get("changed", false): _notice.text = "货品或收件位置已变化，请核对新回执"
	elif not result.get("saved", true): _notice.text = "存档写入失败，物品已保留，可重试"
	else:
		_notice.text = ("已出售 %d 件 · %s" % [result.count,GameState.format_money(result.coins)]) if sell else "已入库 %d 件" % result.count
		if result.left > 0:
			_notice.text += " · " + "随身保留 %d 件" % result.left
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
	_show_tax_progress(int(_legacy_quote.gold),int(_legacy_quote.basis))
	if EstateBusiness.is_foreclosed(): _sell.disabled = true


func _sell_legacy() -> void:
	SALE.ask(self, _legacy_quote, _settle_legacy)


func _settle_legacy(shown: Dictionary) -> void:
	var result := EstateBuyback.settle(shown)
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
	if has_node("SaleConfirmation"):
		$SaleConfirmation._finish(false)
		return
	if not _close_and_save():
		return
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
