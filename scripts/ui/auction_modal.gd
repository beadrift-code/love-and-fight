class_name AuctionModal
extends CanvasLayer

signal closed

enum Phase { PREPARE, CALLING, ARRIVING, OFFER, LEAVING, DECIDE, DONE, VERIFY, WELCOME }

const COUNTER := preload("res://assets/sprites/auction/counter.png")
const GATE := preload("res://assets/sprites/auction/gatehouse.png")
const BUYERS := preload("res://assets/sprites/auction/buyers.png")
const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT
const CANVAS := Vector2(640, 360)
const APPRAISER_Y := 153.0
const DIAL := Vector2(9,38)
const PODIUM := Vector2(238,33)
const BUYER_ENTRY_TIME := 1.35
const SELLER_ENTRY_TIME := 2.85
const EXIT_TIME := 1.7
const BIDDER_EXIT_TIME := 0.92
# Trace the inside of each painted window, including the lintel and the sill.
const HALL_OPENING := [Vector2(179,202),Vector2(179,60),Vector2(187,48),Vector2(205,31),Vector2(232,16),Vector2(406,16),Vector2(433,32),Vector2(452,48),Vector2(461,60),Vector2(461,202)]
const GATE_OPENING := [Vector2(173,228),Vector2(173,114),Vector2(179,100),Vector2(188,87),Vector2(204,73),Vector2(431,73),Vector2(448,85),Vector2(458,100),Vector2(462,114),Vector2(462,228)]
const Bust := preload("res://scripts/ui/counter_patron_bust.gd")
const SHOP_LINES := ["早年收来的老物件，您掌掌眼？", "家里翻出来的旧物，您瞧瞧？", "有人托我出手，价格好商量。", "换点路费，您给看一眼？"]
const NEGOTIATED_LINES := [
	"行吧，就按这个数，真不能再低了。",
	"您眼光真毒……就这口价，成交吧。",
	"算交个朋友，就这个价，快点儿。",
	"急着用钱换药，这价我认了。",
	"导师催账呢，这个数就给您拿走。",
	"顶多再加到这儿，成不成就一句话。",
]
const LOT_PAGE_SIZE := 6
var _leave: Button
var _change_lot: Button
var _welcome: PanelContainer
var _shelf: GridContainer
var _shelf_note: Label
var _pages: HBoxContainer
var _page_label: Label
var _previous: Button
var _next: Button
var _page := 0
var _selected := -1
var _lots: Array[ItemInstance] = []
var _return_lot_uids: Array[int] = []
var _warning := ""

var gatehouse := false
var phase := Phase.PREPARE
var _patrons: Array = []
var _seller := {}
var _appraiser_slot: VBoxContainer
var _appraiser_text: Label
const DayReport := preload("res://scripts/ui/gatehouse_day_report.gd")
var _day_report: DayReport
var _candidate_panel: PanelContainer
var _appraisal_tween: Tween
var _bust := Bust.new()
var _crowd_pattern := 0
var _entry_from_right := false
var guest := -1
var offer := 0
var result := ""
var recommended := 0
var _merchant_quote := 0
var opening := 0
var _lead := -1
var _clock := 0.0
var _walk := 0.0
var _remaining := 0.0
var _negotiated := false
var _accepted := false
var _shill_reply := false
var _shade := ColorRect.new()
var _stage := Control.new()
var _painting := Control.new()
var _props := preload("res://scripts/ui/counter_stage.gd").new()
var _card := preload("res://scripts/ui/counter_item_card.gd").new()
var _ledger := preload("res://scripts/ui/auction_bid_feed.gd").new()
var _price := preload("res://scripts/ui/counter_price_input.gd").new()
var _price_label: Label
var _day: Label
var _wallet: Label
var _speech: Label
var _slip := preload("res://scripts/ui/counter_quote_bar.gd").new()
var _main: Button
var _pass: Button
var _haggle: Button
var _shill10: Button
var _shill25: Button
var _lens: Button


func _ready() -> void:
	layer = 39
	hide()
	add_child(_shade)
	_shade.color = Color("#19151b")
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(_stage)
	_stage.size = CANVAS
	_stage.clip_contents = true
	_stage.add_child(_painting)
	_painting.size = CANVAS
	_painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painting.draw.connect(_draw_counter)
	var window := Polygon2D.new()
	window.polygon = PackedVector2Array(GATE_OPENING if gatehouse else HALL_OPENING)
	window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_painting.add_child(window)
	window.add_child(_bust)
	_bust.hide()
	_shade.resized.connect(_fit)
	_fit()
	_props.appraisal = gatehouse
	_stage.add_child(_props)
	_props.size = CANVAS
	var mast := InventorySkin.row(_stage,0)
	mast.position = Vector2(5,3)
	mast.size.x = CANVAS.x-10
	mast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var signboard := CounterSkin.panel(mast,CounterSkin.MOSS if gatehouse else CounterSkin.WINE,7,2)
	var title_row := InventorySkin.row(signboard,6)
	InventorySkin.picture(title_row,CounterSkin.seal(gatehouse),Vector2(20,23))
	CounterSkin.label(title_row,"回收小屋" if gatehouse else "灰鸦拍卖行",CounterSkin.GOLD)
	_day = CounterSkin.label(title_row,"",Desk.CREAM)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mast.add_child(gap)
	var till := InventorySkin.row(CounterSkin.panel(mast,CounterSkin.OAK,6,2),6)
	InventorySkin.picture(till,InventorySkin.symbol("coin"),Vector2(13,13)).self_modulate = CounterSkin.GOLD
	_wallet = CounterSkin.label(till,"")
	_leave = CounterSkin.action(till,"离席",close_modal)
	_speech = _label(_stage,"",Rect2(193,211,266,25))
	_slip.gatehouse = gatehouse
	_stage.add_child(_slip)
	_slip.position = Vector2(194,247)
	_slip.size = Vector2(438,102)
	_stage.add_child(_card)
	_card.compact = gatehouse
	_card.position = DIAL if gatehouse else PODIUM
	_card.size = Vector2(178,242) if gatehouse else Vector2(156,170)
	_card.verification_finished.connect(func():
		phase = Phase.LEAVING
		_refresh()
		_lift_card(_card))
	if gatehouse:
		_appraiser_slot = InventorySkin.column(_stage,0)
		_appraiser_slot.position = Vector2(468,APPRAISER_Y)
		_appraiser_slot.size.x = 164
		_candidate_panel = CounterSkin.panel(_appraiser_slot,CounterSkin.VELLUM,8,7)
		var column := InventorySkin.column(_candidate_panel,5)
		var heading := InventorySkin.row(CounterSkin.panel(column,CounterSkin.MOSS,4,3),5)
		InventorySkin.picture(heading,CounterSkin.seal(true),Vector2(15,17))
		CounterSkin.label(heading,"驻店鉴定师",Desk.BRASS)
		_appraiser_text = CounterSkin.label(column,"",CounterSkin.INK)
		_appraiser_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_card.candidates_changed.connect(func():
			_refresh_candidates()
			if _candidate_panel.visible and not _card.opinion.is_empty(): _lift_card(_appraiser_slot))
	_stage.add_child(_ledger)
	_ledger.position = Vector2(465,63)
	_ledger.size = Vector2(171,108)
	_price_label = _label(_stage,"起拍价",Rect2(202,310,49,25))
	_stage.add_child(_price)
	_price.position = Vector2(255,310)
	_price.changed.connect(_on_price_changed)
	_price.submitted.connect(_finish_price_edit)
	_main = _button("",Rect2(515,309,105,27),_activate,true)
	_pass = _button("送客",Rect2(203,309,68,27),_decline)
	_haggle = _button("议价一次",Rect2(414,309,91,27),_negotiate)
	_shill10 = _button("暗托 +10%",Rect2(203,309,106,27),_shill.bind(0.10))
	_shill25 = _button("暗托 +25%",Rect2(319,309,106,27),_shill.bind(0.25))
	_lens = _button("放大镜",Rect2(9,321,178,27),_toggle_lens)
	_card.lens_changed.connect(func(active: bool): _lens.text = "收起放大镜" if active else "放大镜")
	if gatehouse:
		GameState.gold_changed.connect(func(coins: int):
			if visible and phase == Phase.OFFER:
				_wallet.text = GameState.format_money(coins)
				_refresh_guest_quote())
	if not gatehouse:
		_change_lot = _button("重选拍品",Rect2(8,290,178,27),_prepare_lots)
		_build_welcome()
	_day_report = DayReport.new() if gatehouse else preload("res://scripts/ui/auction_session_report.gd").new()
	_stage.add_child(_day_report)
	_day_report.dismissed.connect(_close_day_report)
	_card.observed.connect(func():
		var visit := EstateBusiness.visitor()
		if not visit.is_empty():
			visit.found = _card.found.duplicate()
			if not SaveSystem.save_game(): _warning = "线索尚未保存"
			if visit.get("first",false): _refresh()
	)


func _fit() -> void:
	var zoom := minf(_shade.size.x / CANVAS.x, _shade.size.y / CANVAS.y)
	_stage.scale = Vector2.ONE * zoom
	_stage.position = ((_shade.size - CANVAS * zoom) * 0.5).floor()


func _label(host: Control, words: String, rect: Rect2) -> Label:
	var label := Label.new()
	host.add_child(label)
	label.text = words
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", CounterSkin.INK)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	label.add_theme_stylebox_override("normal", CounterSkin.frame(CounterSkin.VELLUM,4,2))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(words: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var b := CounterSkin.action(_stage,words,callback,CounterSkin.BRASS if primary else (CounterSkin.MOSS if gatehouse else CounterSkin.WINE))
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 12)
	b.position = rect.position
	b.size = rect.size
	return b


func open_modal(return_lot_uids: Array[int] = []) -> void:
	_return_lot_uids = return_lot_uids.duplicate()
	show()
	if not gatehouse:
		AudioManager.play_bgm("bgm_auction", -8.5, 0.9)
	_start()
	if not gatehouse and _return_lot_uids.is_empty() and not _day_report.visible and phase==Phase.WELCOME:
		_show_unread_auction_report()
	if phase == Phase.WELCOME or _day_report.visible: return
	if _price.visible and not FirstDay.special_auction(): _price.fields[0].grab_focus()
	elif _main.visible: _main.grab_focus()


func close_modal() -> void:
	_card.stop_scan()
	hide()
	if not gatehouse:
		AudioManager.play_bgm("bgm_hub", -9.0, 1.0)
	closed.emit()


func _start() -> void:
	_props.reset_lot()
	_day_report.hide()
	_crowd_pattern = ("%d/%d" % [GameState.patron_seed,GameState.day]).hash()
	_patrons = []
	_seller = {}
	phase = Phase.PREPARE
	_lead = -1
	guest = -1
	offer = 0
	_walk = 0
	_warning = ""
	result = ""
	_accepted = false
	_negotiated = false
	_shill_reply = false
	_ledger.clear()
	_selected = -1
	_lots.clear()
	if gatehouse:
		var v := EstateBusiness.visitor()
		if v.is_empty(): result = "明日开始接客"
		elif v.done or v.get("welcomed",false): _show_visitor(v)
	else:
		var a := EstateBusiness.auction()
		if a.get("first",false) or a.get("active",false) or (_return_lot_uids.is_empty() and int(a.get("number",0)) >= EstateBusiness.LOTS_PER_SESSION):
			_show_lot(a)
		else:
			_prepare_lots()
			return
	_refresh()


func _build_welcome() -> void:
	_welcome = CounterSkin.panel(_stage,CounterSkin.VELLUM,9,6)
	var binding := CounterSkin.frame(CounterSkin.VELLUM,9,6).duplicate() as StyleBoxTexture
	binding.set_content_margin(SIDE_LEFT,18)
	_welcome.add_theme_stylebox_override("panel",binding)
	_welcome.draw.connect(_draw_book_binding)
	_welcome.position = Vector2(49,66)
	_welcome.size = Vector2(542,224)
	var body := InventorySkin.column(_welcome,5)
	var header := InventorySkin.row(CounterSkin.panel(body,CounterSkin.WINE,8,3),8)
	InventorySkin.picture(header,CounterSkin.seal(false),Vector2(26,29))
	var greeting := CounterSkin.label(header,"领主，您今天要拍卖什么好货？",CounterSkin.CREAM)
	greeting.add_theme_font_size_override("font_size",16)
	var rule := InventorySkin.row(body,4)
	InventorySkin.picture(rule,preload("res://assets/sprites/ui/ui_coin_icon.png"),Vector2(14,14))
	CounterSkin.label(rule,EstateBusiness.AUCTION_VALUE_NOTICE + "（1 金整不收）",CounterSkin.RUBRIC)
	_shelf = GridContainer.new()
	_shelf.columns = 3
	_shelf.add_theme_constant_override("h_separation",6)
	_shelf.add_theme_constant_override("v_separation",5)
	body.add_child(_shelf)
	var footer := InventorySkin.row(body,4)
	_shelf_note = CounterSkin.label(footer,"",CounterSkin.FADED)
	_shelf_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pages = InventorySkin.row(footer,4)
	_previous = CounterSkin.action(_pages,"上一页",_turn_page.bind(-1))
	_page_label = CounterSkin.label(_pages,"",CounterSkin.INK)
	_next = CounterSkin.action(_pages,"下一页",_turn_page.bind(1))


func _draw_book_binding() -> void:
	var height := floori(_welcome.size.y)
	_welcome.draw_rect(Rect2(3,2,9,height-4),Color("#57323a"))
	_welcome.draw_rect(Rect2(11,3,2,height-6),Color("#ae8057"))
	for y in range(12,height-8,12):
		_welcome.draw_line(Vector2(6,y),Vector2(8,y-2),Color("#b39366"))
	for y in [5,height-10]:
		_welcome.draw_rect(Rect2(2,y,12,5),Color("#a07b4c"))
		_welcome.draw_rect(Rect2(4,y+1,8,1),CounterSkin.GOLD)


func _prepare_lots() -> void:
	_props.reset_lot()
	phase = Phase.WELCOME
	_lead = -1
	guest = -1
	_selected = -1
	_warning = ""
	result = ""
	var next_day := EstateBusiness.next_auction_day()
	if EstateBusiness.is_overdue(): result = "税账逾期，请先到庄园账本补缴"
	elif next_day != GameState.day: result = "下次开拍 · 第 %d 天" % next_day
	_ledger.clear()
	_lots = EstateBusiness.lots()
	if not _return_lot_uids.is_empty():
		var featured: Array[ItemInstance] = []
		var other: Array[ItemInstance] = []
		for item in _lots:
			if item.uid in _return_lot_uids: featured.append(item)
			else: other.append(item)
		_lots = featured + other
	_page = 0
	_refresh()
	_show_shelf()
	if FirstDay.special_auction() and not _lots.is_empty() and result.is_empty():
		_select_lot(0)


func _turn_page(step: int) -> void:
	_page += step
	AudioManager.play_sfx("sfx_page", -12, 0.04)
	_show_shelf()


func _show_shelf() -> void:
	for child in _shelf.get_children():
		_shelf.remove_child(child)
		child.queue_free()
	var start := _page * LOT_PAGE_SIZE
	var rows := ceili(mini(LOT_PAGE_SIZE,_lots.size()-start)/3.0)
	_welcome.size.y = 110 + rows * 63
	_welcome.position.y = floorf((CANVAS.y - _welcome.size.y) * 0.5 + 13)
	for i in range(start,mini(start+LOT_PAGE_SIZE,_lots.size())):
		var item := _lots[i]
		var title: String = ItemDB.get_item(item.def_id).name
		if item.count > 1: title += " ×%d" % item.count
		var card := CounterSkin.action(_shelf,"",_select_lot.bind(i),CounterSkin.WINE)
		card.custom_minimum_size = Vector2(164,58)
		card.disabled = not result.is_empty()
		var price := GameState.format_money(EstateBusiness.valuation(item))
		card.accessibility_name = title + "，估价 " + price
		if item.uid in _return_lot_uids: card.accessibility_name += " · 本趟带回"
		card.tooltip_text = card.accessibility_name
		var row := InventorySkin.row(card,5)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 5
		row.offset_right = -5
		card.draw.connect(_position_card_contents.bind(card, row))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mount := CounterSkin.panel(row,CounterSkin.SLATE,2,2)
		mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		InventorySkin.picture(mount,InventorySkin.item_preview(item.def_id),Vector2(44,42))
		var info := InventorySkin.column(row,2)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var name_tag := CounterSkin.label(info,title)
		name_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var price_caption := price + " · 本趟" if item.uid in _return_lot_uids else price
		CounterSkin.label(info,price_caption,CounterSkin.GOLD)
	var instructions := "选择拍品，填写起拍价" if not _lots.is_empty() else "暂无合格拍品，可从矿井带回更贵的已鉴定物品"
	_shelf_note.text = instructions if result.is_empty() else (result + ("　·　暂无合格拍品" if _lots.is_empty() else "　·　可预览拍品"))
	var count := ceili(float(_lots.size()) / LOT_PAGE_SIZE)
	_pages.visible = count > 1
	_previous.disabled = _page <= 0
	_next.disabled = _page+1 >= count
	_page_label.text = "%d / %d" % [_page+1,count]
	if result.is_empty() and _shelf.get_child_count() > 0:
		_shelf.get_child(0).grab_focus()
	else:
		_leave.grab_focus()


func _position_card_contents(card: Button, row: Control) -> void:
	var down := card.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	row.offset_top = 1 if down else 0
	row.offset_bottom = row.offset_top


func _select_lot(index: int) -> void:
	if phase != Phase.WELCOME or not result.is_empty() or index < 0 or index >= _lots.size(): return
	_selected = index
	AudioManager.play_sfx("sfx_page", -7, 0.045)
	phase = Phase.PREPARE
	var item := _lots[index]
	var base := EstateBusiness.valuation(item)
	recommended = maxi(EstateBusiness.min_opening(base),roundi(base*0.8))
	_merchant_quote = 0
	for shop in ["smith","alchemy","furniture"]:
		_merchant_quote = maxi(_merchant_quote,GameState.merchant_buyback_price(item.def_id,shop,item)*item.count)
	_card.display(item.def_id)
	var hot := " · 今日热门" if EstateBusiness.level("clock") > 0 and EstateBusiness.is_featured(item.def_id) else ""
	_card.caption = ("参考价  " if FirstDay.special_auction() else "商人回收  ") + GameState.format_money(_merchant_quote)
	_card.note = "流拍费  " + GameState.format_money(EstateBusiness.fee(base,item.display_grade())) + hot
	result = ""
	_price.fill(recommended)
	_refresh()
	_lift_card(_card)
	if FirstDay.special_auction(): _main.grab_focus()
	else: _price.fields[0].grab_focus()


func _show_lot(a: Dictionary) -> void:
	_patrons = a.patrons
	_card.display(a.item.def_id)
	opening = int(a.opening)
	_card.caption = "基础估价  " + GameState.format_money(a.base)
	_card.note = "本场第 %d / %d 件" % [int(a.number),EstateBusiness.LOTS_PER_SESSION]
	if a.get("first",false): _card.note = "仅限首拍 · 随身安全箱"
	_lead = -1
	offer = 0
	_ledger.clear()
	for entry: Dictionary in a.bids:
		var is_shill := bool(entry.get("shill", false)) or int(entry.get("buyer", -1)) < 0
		if is_shill:
			_ledger.record(-1, "暗托", int(entry.amount), true)
		else:
			_lead = int(entry.buyer)
			offer = int(entry.amount)
			_ledger.record(_lead, str(_patrons[_lead].name), offer, false)
	if bool(a.get("shill_failed", false)):
		_lead = -1
		_ledger.set_leader(-1, true)
	elif _lead >= 0:
		_ledger.set_leader(_lead, not a.active)
	if not a.active:
		phase = Phase.DONE
	elif EstateBusiness.next_bid(a).is_empty() and _lead >= 0:
		phase = Phase.DECIDE
		guest = _lead
		_walk = 1.0
	else:
		phase = Phase.CALLING
		_remaining = 0.6
	result = a.result


func _show_visitor(v: Dictionary) -> void:
	_seller = v.patron
	guest = int(v.who)
	offer = int(v.offer)
	_negotiated = v.haggled
	_accepted = v.accepted
	var sample := _card.IDS.find(str(v.id))
	_card.display(v.id,-1 if guest==5 else sample,int(v.qty),int(v.get("opinion_seed",0)))
	_card.caption = "来客求购" if guest==5 else ""
	_card.note = "数量 ×%d" % int(v.qty)
	_card.restore_marks(v.found)
	if v.accepted: _card.reveal()
	result = v.result
	phase = Phase.DONE if v.done else Phase.OFFER
	_walk = 1


func _refresh_candidates() -> void:
	if not gatehouse: return
	_candidate_panel.visible = _card.unknown and (phase in [Phase.OFFER,Phase.VERIFY] or (_accepted and phase in [Phase.LEAVING,Phase.DONE]))
	_props.advising = _candidate_panel.visible
	if not _candidate_panel.visible: return
	if phase == Phase.VERIFY:
		_appraiser_text.text = "让我核对一下物痕……"
		return
	if _card.revealed:
		var gap := EstateBusiness.resale_value(_card.item_id)*_card.quantity - offer
		_props.bargain = gap > 0
		if gap > 0:
			_appraiser_text.text = "按最高回收价转手，税前可多收 %s。" % GameState.format_money(gap)
		elif gap < 0:
			_appraiser_text.text = "即便按最高回收价转手，税前也会亏 %s。" % GameState.format_money(-gap)
		else:
			_appraiser_text.text = "按最高回收价转手，税前刚好回本。"
		return
	if FirstDay.stage() == "visitor":
		_appraiser_text.text = "用放大镜看亮点，点一下查验。" if _card.found.is_empty() else "五成是珐琅卵，约七金。\n若是三分钟沙漏，约四银。"
		return
	var report := _card.opinion
	if _card.found.is_empty(): _appraiser_text.text = "先翻翻边角，那里藏不住磨痕。"
	elif report.is_empty(): _appraiser_text.text = "单凭这一处，我可不敢说。"
	elif report.has("hint"): _appraiser_text.text = report.hint
	elif report.unsure: _appraiser_text.text = "抱歉，领主。这件我看不准。"
	else:
		var odds := "零一二三四五六七八九十"[int(report.confidence)]
		_appraiser_text.text = "有点像%s。我只有%s成把握。" % [ItemDB.get_item(report.id).name,odds]


func _show_first_receipt() -> bool:
	if not visible or phase != Phase.DONE: return false
	if gatehouse and FirstDay.stage() == "reveal":
		if not _day_report.visible: _day_report.present_first_purchase(EstateBusiness.visitor())
		return true
	if not gatehouse and FirstDay.stage() == "receipt":
		if not _day_report.visible: _day_report.present_first_sale(EstateBusiness.auction())
		return true
	return false


func _show_unread_auction_report() -> void:
	var a: Dictionary = GameState.business.get("auction",{})
	if a.get("book_seen",false) or _day_report.visible: return
	var book := EstateBusiness.auction_report()
	if not book.is_empty(): _day_report.present(book)


func _close_day_report() -> void:
	if (gatehouse and FirstDay.stage() == "reveal") or (not gatehouse and FirstDay.stage() == "receipt"):
		if not FirstDay.finish_dialogue(FirstDay.stage()):
			_day_report.show_error("存档写入失败，请重试")
			return
		_day_report.hide()
		close_modal()
		return
	var v: Dictionary = EstateBusiness.visitor() if gatehouse else GameState.business.auction
	if not v.get("book_seen",false):
		var before := GameState.to_save_dict()
		v.book_seen = true
		var error := EstateBusiness.receipt(before,"")
		if not error.is_empty():
			_day_report.show_error(error)
			return
	_day_report.hide()
	close_modal()


func _lift_card(card: Control) -> void:
	if _appraisal_tween:
		_appraisal_tween.kill()
		if gatehouse: _appraiser_slot.position.y = APPRAISER_Y
		_card.position = DIAL if gatehouse else PODIUM
	var rest := (DIAL.y if gatehouse else PODIUM.y) if card==_card else APPRAISER_Y
	card.position.y = rest+7
	_appraisal_tween = create_tween()
	_appraisal_tween.tween_method(func(y: float): card.position.y = roundf(y), rest + 7, rest, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _has_next_guest() -> bool:
	var current := EstateBusiness.visitor()
	return current.get("done",false) and int(current.get("number",1)) < EstateBusiness.VISITS_PER_DAY


func _activate() -> void:
	if _show_first_receipt(): return
	_warning = ""
	if phase == Phase.DONE:
		if gatehouse and not _has_next_guest():
			_day_report.present(EstateBusiness.gatehouse_book())
			return
		if gatehouse:
			_warning = EstateBusiness.next_visitor()
			if _warning.is_empty():
				_show_visitor(EstateBusiness.visitor())
				phase = Phase.ARRIVING
				_walk = 0
			_refresh()
			return
		if not gatehouse and EstateBusiness.auction().get("active",false):
			_start()
			return
		if int(EstateBusiness.auction().get("number",0)) < EstateBusiness.LOTS_PER_SESSION:
			_prepare_lots()
		else: _day_report.present(EstateBusiness.auction_report())
	elif phase == Phase.DECIDE and not gatehouse:
		var a := EstateBusiness.auction()
		_warning = EstateBusiness.settle_lot(true)
		if _warning.is_empty():
			result = a.result
			phase = Phase.LEAVING
			_props.hammer = 0
		_refresh()
	elif phase == Phase.PREPARE and gatehouse:
		var v := EstateBusiness.visitor()
		if v.is_empty(): return
		var before := GameState.to_save_dict()
		v.welcomed = true
		_warning = EstateBusiness.receipt(before,"")
		if not _warning.is_empty():
			_refresh()
			return
		AudioManager.play_sfx("sfx_bell",-14,0.04)
		_show_visitor(v)
		phase = Phase.ARRIVING
		_walk = 0
		_refresh()
	elif phase == Phase.PREPARE and not _lots.is_empty() and _price.value()>0:
		_warning = EstateBusiness.start_lot(_lots[_selected],_price.value())
		if _warning.is_empty():
			_show_lot(EstateBusiness.auction())
			AudioManager.play_sfx("sfx_auction_open", -8, 0.02)
			_slip.stamp()
		else:
			# A failed save reconstructs the grids, invalidating the selected instance.
			if FirstDay.special_auction(): _lots = EstateBusiness.lots()
			UiFeedback.result(_price, false, "")
		_refresh()
	elif gatehouse and phase == Phase.OFFER: _trade("deal")


func _shill(rate: float) -> void:
	if gatehouse or phase != Phase.DECIDE: return
	_warning = ""
	var res := EstateBusiness.shill_bid(rate)
	if not res.ok:
		_warning = res.msg
		_refresh()
		return
	_ledger.record(-1, "暗托", int(res.amount), true)
	if res.accepted:
		_shill_reply = true
		if int(res.buyer) == guest:
			_finish_bid_arrival()
		else:
			phase = Phase.LEAVING
	else:
		_lead = -1
		_ledger.set_leader(-1, true)
		result = EstateBusiness.auction().result
		phase = Phase.LEAVING
		AudioManager.play_sfx("sfx_unsold", -7, 0.03)
	_refresh()


func _finish_price_edit() -> void:
	if not _price.is_visible_in_tree() or phase != Phase.PREPARE: return
	if _main.disabled:
		UiFeedback.result(_price, false, "")
	else:
		_main.grab_focus()
		UiFeedback.focus_tick()


func _on_price_changed() -> void:
	if gatehouse or phase != Phase.PREPARE or _lots.is_empty(): return
	var total := _price.value()
	var base := EstateBusiness.valuation(_lots[_selected])
	var floor_price := EstateBusiness.min_opening(base)
	var due := EstateBusiness.opening_cost()+(int(GameState.business.get("fees",0)) if EstateBusiness.auction().is_empty() else 0)
	_main.disabled = total < floor_price or GameState.gold < due
	# Net proceeds are floor(gross * 95 / 100). Existing debt is common to both channels.
	var first_profitable_bid := ((_merchant_quote + EstateBusiness.opening_cost() + 1) * 100 + 94) / 95
	var note := "开场应付 %s · 超过商人需落槌 %s" % [GameState.format_money(due),GameState.format_money(first_profitable_bid)]
	if GameState.gold < due:
		note = "开场还差 %s · 可去集市出售散货" % GameState.format_money(due-GameState.gold)
	if total < 0: note = "请输入有效的金银铜整数"
	elif total < floor_price: note = "起拍价不得低于六成估价（%s）" % GameState.format_money(floor_price)
	_slip.present("建议起拍",recommended,_warning if not _warning.is_empty() else note)


func _next_bid() -> void:
	var a := EstateBusiness.auction()
	var next := EstateBusiness.next_bid(a)
	if not next.is_empty():
		guest = int(next.buyer)
		offer = int(next.amount)
		_walk = 0
		phase = Phase.ARRIVING
	elif _lead >= 0:
		guest = _lead
		_walk = 1.0
		phase = Phase.DECIDE
	else:
		_warning = EstateBusiness.settle_lot()
		if not _warning.is_empty():
			phase = Phase.DONE
			_refresh()
			return
		result = a.result
		phase = Phase.DONE
		if _lead>=0: _ledger.set_leader(_lead,true)
		AudioManager.play_sfx("sfx_unsold", -7, 0.03)
	_refresh()


func _toggle_lens() -> void:
	_card.toggle_lens()
	if not _card.lens and _lens.is_visible_in_tree(): _lens.grab_focus()


func _trade(action: String) -> void:
	_warning = EstateBusiness.visit_action(action)
	var v := EstateBusiness.visitor()
	if v.get("first",false) and action == "pass" and _warning.is_empty():
		_card.stop_scan()
		_start()
		_slip.present("鉴定师 · 搬运工还在门外，摇铃可再请他进来")
		return
	if _warning.is_empty():
		offer = int(v.offer)
		_negotiated = v.haggled
		_accepted = v.accepted
		result = v.result
		if action == "deal" and v.done and _accepted:
			AudioManager.play_sfx("sfx_coin" if guest == 5 else "sfx_counter_seal", -4.5, 0.025)
			_slip.stamp()
		if v.done:
			_card.stop_scan()
			if _accepted and guest!=5:
				phase = Phase.VERIFY
				_card._begin_scan(true)
			else: phase = Phase.LEAVING
	elif action == "deal": UiFeedback.result(_wallet, false, "")
	_refresh()


func _negotiate() -> void:
	if gatehouse and phase==Phase.OFFER: _trade("haggle")


func _decline() -> void:
	if gatehouse and phase==Phase.OFFER: _trade("pass")


func _finish_bid_arrival() -> void:
	if _shill_reply:
		_shill_reply = false
		offer = int(EstateBusiness.last_real_bid(EstateBusiness.auction()).amount)
	else:
		_warning = EstateBusiness.record_bid()
		if not _warning.is_empty():
			phase = Phase.DONE
			return
	_lead = guest
	_ledger.record(guest,str(_patrons[guest].name),offer,false)
	AudioManager.play_sfx("sfx_bid", -10, 0.06)
	_props.announce_bid()
	_ledger.set_leader(guest)
	phase = Phase.OFFER
	_remaining = 1.05


func _process(delta: float) -> void:
	if not visible: return
	_clock += delta
	if _props.advance(delta):
		# The transaction is already durable. Reveal the receipt only on impact.
		if _lead >= 0: _ledger.set_leader(_lead,true)
		_refresh()
		_slip.stamp()
	match phase:
		Phase.CALLING:
			_remaining -= delta
			if _remaining <= 0: _next_bid()
		Phase.ARRIVING:
			_walk = minf(1,_walk + delta / (SELLER_ENTRY_TIME if gatehouse else BUYER_ENTRY_TIME))
			if _walk >= 1:
				if gatehouse:
					phase = Phase.OFFER
					AudioManager.play_sfx("sfx_counter_unfold", -10, 0.04)
					_lift_card(_card)
				else: _finish_bid_arrival()
				_refresh()
				if gatehouse:
					if _lens.visible: _lens.grab_focus()
					else: _main.grab_focus()
		Phase.OFFER:
			if not gatehouse:
				_remaining -= delta
				if _remaining <= 0:
					# The leading bidder stays in the light to await the hammer.
					phase = Phase.DECIDE if EstateBusiness.next_bid(EstateBusiness.auction()).is_empty() else Phase.LEAVING
					_refresh()
		Phase.LEAVING:
			if _props.hammer >= 0 and not _props.sold: return
			var exiting_bid := not gatehouse and result.is_empty()
			_walk = maxf(0,_walk-delta / (BIDDER_EXIT_TIME if exiting_bid else EXIT_TIME))
			if _walk <= 0:
				if gatehouse or not EstateBusiness.auction().get("active",false):
					phase = Phase.DONE
				elif _shill_reply:
					guest = int(EstateBusiness.last_real_bid(EstateBusiness.auction()).buyer)
					phase = Phase.ARRIVING
				else:
					phase = Phase.CALLING
					_remaining = 0.32
				_refresh()
	_pose_bust()
	if gatehouse:
		_props.examining = _card.lens or _card.spinning
	else:
		_props.lift = smoothstep(0.77,1,_walk) if _bust.visible else 0.0
		_props.bidder = guest
		if _card.visible: _card.float_lot(_clock)
	_painting.queue_redraw()


func _draw_crowd() -> void:
	# Three staggered rows share the visitors' silhouettes. The centre aisle
	# remains open for the bidder who approaches the window.
	for row in range(3):
		for seat in range(10):
			var t := _clock*(0.48+0.05*(seat%3)) + seat*1.83 + row*3.1 + (_crowd_pattern%29)*0.27
			var x := 189.0 + seat*25.5 + (row%2)*5 + sin(t)*4 + sin(seat*4.3+row)*6
			if row == 0 and seat in [2,7]:
				x = 320 + sin(_clock*0.18 + seat)*104
			if row > 0 and absf(x-320) < 13.0: continue
			var height := 34.0 + row*13 + (seat%3)*3
			var bottom := 158.0 + row*18 + sin(seat*2.6+row)*5 + sin(t*1.35)*1.5
			var w := height*180.0/448.0
			var tex := Rect2(((row*3+seat+(_crowd_pattern >> (seat%12)))%4)*180,0,180,448)
			_painting.draw_texture_rect_region(BUYERS,Rect2(x-w/2,bottom-height,w,height),tex,Color(0.16+row*.035,0.22+row*.025,0.29+row*.025,0.84))


func _draw_counter() -> void:
	_painting.draw_texture_rect(GATE if gatehouse else COUNTER, Rect2(Vector2.ZERO,CANVAS), false)
	if not gatehouse:
		_draw_crowd()
	elif _card.lens:
		_painting.draw_rect(Rect2(Vector2.ZERO,CANVAS),Color("#21151844"))


func _pose_bust() -> void:
	if not _bust.visible: return
	# Sellers cross from either side. Every bidder uses the aisle left of the lot.
	var outside := 4.0
	if gatehouse: outside = 536.0 if _entry_from_right else 104.0
	var travel := smoothstep(-0.12,0.96,_walk)
	var footfall := sin(_walk*TAU*2.5)*sin(_walk*PI)
	var y := 75.0 if gatehouse else 37.0
	_bust.position = Vector2(lerpf(outside,320 if gatehouse else 220,travel),y + footfall).round()
	var light := smoothstep(0.34,0.97,_walk)
	_bust.modulate = Color(0.065,0.08,0.12).lerp(Color.WHITE,light)
	_bust.react(_clock,guest,_negotiated if gatehouse else phase == Phase.DECIDE,travel)


func _refresh_guest_quote() -> void:
	var buyer := guest == 5
	var cash_after := GameState.gold + offer if buyer else GameState.gold - offer
	_main.disabled = cash_after < 0 or (FirstDay.stage() == "visitor" and _card.found.is_empty())
	var balance := "交货后余 %s" if buyer else "付款后余 %s"
	var detail := balance % GameState.format_money(maxi(0,cash_after))
	if cash_after < 0: detail = "钱币不足 · 还差 %s" % GameState.format_money(-cash_after)
	_main.tooltip_text = detail
	var seller := str(_seller.name)+" · "+str(_seller.trade)
	_slip.present("求购出价" if buyer else "来客要价",offer,detail+" · "+seller)


func _refresh() -> void:
	_refresh_candidates()
	_bust.visible = guest >= 0 and phase in [Phase.ARRIVING,Phase.OFFER,Phase.LEAVING,Phase.DECIDE,Phase.VERIFY]
	if _bust.visible:
		_entry_from_right = (GameState.day + int(EstateBusiness.visitor().get("number",1)) - 1) % 2 == 0 if gatehouse else (guest + int(EstateBusiness.auction().number)) % 2 == 0
		_bust.dress(_seller if gatehouse else _patrons[guest])
		_pose_bust()
	_day.text = "第 %d 天" % GameState.day
	if gatehouse and GameState.day >= 2:
		_day.text += "   来客 %d / %d" % [int(EstateBusiness.visitor().get("number",1)),EstateBusiness.VISITS_PER_DAY]
	_wallet.text = GameState.format_money(GameState.gold)
	var prep := phase == Phase.PREPARE
	var trading := gatehouse and phase == Phase.OFFER
	var deciding := not gatehouse and phase == Phase.DECIDE
	var picking := prep and not gatehouse and _selected >= 0
	var welcome := phase == Phase.WELCOME
	if not gatehouse:
		_welcome.visible = welcome
		_change_lot.visible = picking and not FirstDay.special_auction()
	var available := not prep or result.is_empty()
	_card.visible = (not gatehouse and available and not welcome) or trading or (phase==Phase.VERIFY or (_accepted and phase in [Phase.LEAVING,Phase.DONE] and EstateBusiness._counter_collectible(_card.item_id)))
	_price.visible = picking
	_price_label.visible = picking
	if picking:
		_price.set_disabled(FirstDay.special_auction())
	_main.visible = (prep and available) or phase==Phase.DONE or trading or deciding
	_main.disabled = trading and guest != 5 and offer > GameState.gold
	_main.tooltip_text = ""
	if phase==Phase.DONE:
		_main.text = "下一件" if not gatehouse and int(EstateBusiness.auction().get("number",0)) < EstateBusiness.LOTS_PER_SESSION else "查看拍卖报告"
		if gatehouse: _main.text = "接下一位" if _has_next_guest() else "查看日结"
		if not gatehouse and EstateBusiness.auction().get("active",false): _main.text = "重试本件"
	elif deciding:
		_main.text = "落槌成交"
	elif trading: _main.text = "交货收款" if guest==5 else "确认回收"
	else: _main.text = "摇铃接客" if gatehouse else "发起拍卖"
	if picking and FirstDay.special_auction():
		_main.text = "用建议价开拍"
		_card.note = "单件专场 · 随身安全箱"
	_haggle.visible = trading and not _negotiated and not FirstDay.special_guest()
	_pass.visible = trading
	_pass.text = "稍后再谈" if FirstDay.special_guest() else "送客"
	var can_raise := deciding and (not FirstDay.special_auction() or int(EstateBusiness.auction().shills) == 0)
	_shill10.visible = can_raise
	_shill25.visible = can_raise
	if deciding:
		var a := EstateBusiness.auction()
		var t10 := EstateBusiness.shill_target(a, 0.10)
		var t25 := EstateBusiness.shill_target(a, 0.25)
		_shill10.tooltip_text = "让暗托喊到 %s；若无人接价将流拍" % GameState.format_money(t10)
		_shill25.tooltip_text = "让暗托喊到 %s；若无人接价将流拍" % GameState.format_money(t25)
	_lens.visible = trading and _card.unknown
	_lens.text = "收起放大镜" if _card.lens else "放大镜"
	_slip.visible = not welcome and not (gatehouse and phase==Phase.ARRIVING)
	_slip.size.y = 102 if _main.visible else 54
	_speech.visible = phase in [Phase.OFFER, Phase.DECIDE]
	_props.pressure = deciding
	_props.glow = gatehouse and _card.revealed
	_props.lot = str(ItemDB.get_item(_card.item_id).name) if not gatehouse and _card.visible and not _card.item_id.is_empty() else ""
	_props.valuation = _card.caption
	_props.terms = _card.note
	if welcome: return
	if not _warning.is_empty(): _slip.present(_warning)
	elif _props.hammer >= 0 and not _props.sold: _slip.present("最后一次",offer)
	elif prep and not available: _slip.present(result)
	elif picking: _on_price_changed()
	elif prep: _slip.present("门房待客")
	elif phase==Phase.VERIFY: _slip.present("封签已收 · 正在核验",offer)
	elif phase == Phase.DONE or (phase == Phase.LEAVING and not result.is_empty()):
		var note := result.get_slice("\n",1) if "\n" in result else ""
		if gatehouse and _accepted and guest!=5:
			note = ("商人最高回收价 " + GameState.format_money(EstateBusiness.resale_value(_card.item_id)*_card.quantity) + "　" + note).strip_edges()
		_slip.present(result.get_slice("\n",0),offer if _accepted or _lead>=0 else -1,note)
	elif deciding:
		var a := EstateBusiness.auction()
		var shills := int(a.get("shills", 0))
		var net := offer - ceili(offer * 0.05)
		var heading := "等待落槌" if shills == 0 else "对方接价 · 第 %d 次抬价" % shills
		var detail := "落槌净收 %s · 无人接价扣 %s" % [GameState.format_money(net), GameState.format_money(int(a.fee))]
		if a.get("first",false):
			detail = "管家 · 可暗托一次，也可落槌。正式场无人接价会流拍。" if shills == 0 else "管家 · 藏家已经接价，请落槌。"
		_slip.present(heading, offer, detail, preload(EstateSteward.PORTRAIT) if a.get("first",false) else null)
		_speech.text = (str(_patrons[_lead].name) + " 咬牙接价 " + GameState.format_money(offer)) if shills > 0 else (str(_patrons[_lead].name) + " · " + str(_patrons[_lead].trade) + "　领先")
	elif trading:
		_refresh_guest_quote()
		if FirstDay.special_guest():
			_speech.text = "替旧宅清仓翻出来的。两银八铜，您收吗？"
		elif _negotiated:
			_speech.text = NEGOTIATED_LINES[guest % NEGOTIATED_LINES.size()]
		elif guest == 5:
			var want_name := str(ItemDB.get_item(str(EstateBusiness.visitor().id)).get("name", "物件"))
			_speech.text = "奉命收一件 %s，按这个数现结。" % want_name
		else:
			_speech.text = SHOP_LINES[guest % SHOP_LINES.size()]
	elif not gatehouse:
		var latest := EstateBusiness.last_real_bid(EstateBusiness.auction())
		if _shill_reply: _slip.present("暗托叫价",int(latest.amount))
		elif latest.is_empty(): _slip.present("起拍",opening)
		else: _slip.present("当前最高",int(latest.amount),str(_patrons[int(latest.buyer)].name))
		if phase==Phase.OFFER: _speech.text = str(_patrons[guest].name) + " · " + str(_patrons[guest].trade) + "　" + GameState.format_money(offer)
	_painting.queue_redraw()
	if _show_first_receipt(): return
	if visible and phase in [Phase.DECIDE, Phase.DONE]:
		if gatehouse and phase==Phase.DONE and not _has_next_guest() and not EstateBusiness.visitor().get("book_seen",false):
			if not _day_report.visible: _day_report.present(EstateBusiness.gatehouse_book())
		elif not gatehouse and phase==Phase.DONE:
			_show_unread_auction_report()
			if not _day_report.visible: _main.grab_focus()
		else: _main.grab_focus()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _day_report.visible: _close_day_report()
		elif not gatehouse and phase == Phase.PREPARE and not FirstDay.special_auction(): _prepare_lots()
		elif gatehouse and _card.lens and phase == Phase.OFFER:
			_card.stop_scan()
			_toggle_lens()
		else: close_modal()
