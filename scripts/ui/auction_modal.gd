class_name AuctionModal
extends CanvasLayer

const Ledger := preload("res://scripts/ui/style_c.gd")

signal closed
signal restoration_requested
signal museum_requested(id: String, uid: int)
var _museum: Button

enum Phase { PREPARE, CALLING, ARRIVING, OFFER, LEAVING, DECIDE, DONE, VERIFY, WELCOME }

var _view := preload("res://scripts/ui/trade_board.gd").new()
const PARCEL := preload("res://assets/sprites/items/inspection/case_parts.png")
const Patrons := preload("res://scripts/data/counter_patrons.gd")
const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT
const CANVAS := Vector2(640, 360)
const BUYER_ENTRY_TIME := 0.46
const SELLER_ENTRY_TIME := 0.36
const EXIT_TIME := 0.65
const BIDDER_EXIT_TIME := 0.31
var _desk: Control
var _bid := 0
var _experts := false
var _confirm_tier := 0
var _confirm_until := 0.0
var _junior: Button
var _senior: Button
const LOT_PAGE_SIZE := 12
var _leave: Button
var _change_lot: Button
var _close_session: Button
var _close_until := 0.0
var _hold_lot: Button
var _catalogue: Label
var _welcome: PanelContainer
var _shelf: GridContainer
var _shelf_note: Label
var _pages: HBoxContainer
var _balance_slip: Label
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
const DayReport := preload("res://scripts/ui/gatehouse_day_report.gd")
var _day_report: DayReport
var guest := -1
var offer := 0
var result := ""
var recommended := 0
var _merchant_quote := 0
var opening := 0
var _lead := -1
var _clock := 0.0
var _call_time := -5.0
var _walk := 0.0
var _remaining := 0.0
var _negotiated := false
var _accepted := false
var _shill_reply := false
var _shade := ColorRect.new()
var _stage := Control.new()
var _painting := Control.new()
const Floor := preload("res://scripts/ui/auction_floor.gd")
var _floor: Floor
var _props := preload("res://scripts/ui/counter_stage.gd").new()
var _card := preload("res://scripts/ui/counter_item_card.gd").new()
var _ledger := preload("res://scripts/ui/auction_bid_feed.gd").new()
var _price := preload("res://scripts/ui/counter_price_input.gd").new()
var _price_label: Button
var _day: Label
var _wallet: Label
var _board: Panel
var _board_title: Label
var _advice: Label
var _speech: Label
var _slip := preload("res://scripts/ui/counter_quote_bar.gd").new()
var _main: Button
var _pass: Button
var _haggle: Button
var _shill10: Button
var _shill25: Button
var _lens: Button
var _look: Button
var _evidence: Button
var _skip_entry: Button


func _ready() -> void:
	layer = 39
	hide()
	add_child(_shade)
	_shade.color = Color("#161821",.62)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(_stage)
	_stage.size = CANVAS
	_stage.clip_contents = true
	_stage.add_child(_painting)
	_painting.size = CANVAS
	_painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painting.draw.connect(_view.draw.bind(_painting))
	_props.renderer = _view.foreground
	if not gatehouse:
		_floor = Floor.new()
		_painting.add_child(_floor)
	_shade.resized.connect(_fit)
	_fit()
	_props.appraisal = gatehouse
	_props.material = CounterSkin.ink_material()
	_slip.material = CounterSkin.ink_material()
	_stage.add_child(_props)
	_props.size = CANVAS
	_desk = Control.new()
	_desk.size = CANVAS
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_desk)
	_day = _label(_desk,"",Rect2(62 if gatehouse else 13,3,174 if gatehouse else 74,24))
	_wallet = _label(_desk,"",Rect2(456,3,109,24))
	_balance_slip = _label(_desk,"",Rect2(242,3,208,24))
	for plaque in [_day,_wallet,_balance_slip]:
		plaque.add_theme_stylebox_override("normal",InventorySkin.flat(Ledger.FACE,InventorySkin.GILT.darkened(.3),3,1))
		plaque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_leave = _button("离席",Rect2(573,3,54,24),close_modal)
	if gatehouse:
		_board = Panel.new()
		_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_board.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		_board.position = Vector2(396,34)
		_board.size = Vector2(201,133)
		_stage.add_child(_board)
		_board_title = _label(_board,"",Rect2(10,9,181,19))
		_board_title.add_theme_color_override("font_color",Color("#f9c87e"))
		_advice = _label(_board,"",Rect2(13,82,175,38))
		_advice.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_advice.add_theme_color_override("font_color",Color("#b9dcb5"))
		_advice.add_theme_constant_override("line_spacing",1)
		_advice.hide()
	_speech = _label(_stage,"",Rect2(193,211,266,25))
	_speech.add_theme_constant_override("line_spacing",1)
	_speech.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not gatehouse:
		_speech.add_theme_stylebox_override("normal",InventorySkin.flat(Ledger.FACE,Ledger.EDGE,4,2))
	_slip.gatehouse = gatehouse
	_stage.add_child(_slip)
	_slip.position = Vector2(194,247)
	_slip.size = Vector2(438,102)
	_stage.add_child(_card)
	_card.compact = gatehouse
	_card.hide()
	_slip.hide()
	_stage.add_child(_ledger)
	_ledger.hide()
	_ledger.material = CounterSkin.ink_material()
	_ledger.position = Vector2(463,149)
	_ledger.size = Vector2(171,108)
	_price_label = _button("",Rect2(141,321,96,27),_restore_opening)
	if gatehouse: _price.caption = "我的出价"
	_stage.add_child(_price)
	_price.position = Vector2(242,322)
	_price.changed.connect(_on_price_changed)
	_price.submitted.connect(_finish_price_edit)
	_main = _button("",Rect2(478,326,116,27),_activate,true)
	_pass = _button("送客",Rect2(269,326,90,27),_decline)
	_haggle = _button("提价 20%",Rect2(260,326,110,27),_negotiate)
	_haggle.tooltip_text = "只能提一次价，对方可能离开。"
	_shill10 = _button("试探 +10%",Rect2(66,326,134,27),_shill.bind(0.10))
	_shill25 = _button("追高 +25%",Rect2(248,326,134,27),_shill.bind(0.25))
	_lens = _button("请人鉴定",Rect2(11,320,174,27),_toggle_lens)
	if gatehouse:
		_hold_lot = _button("标为待拍",Rect2(26,326,100,27),_earmark)
		_skip_entry = _button("略过入场",Rect2(270,291,100,25),_seat_visitor)
		_skip_entry.hide()
		_card.position = Vector2(177,163)
		_card.size = Vector2(104,104)
		_card.observed.connect(_save_mark)
		_look = _button("开镜",Rect2(12,326,86,27),_toggle_observation)
		_look.tooltip_text = "查验免费。看到第三处物痕时，客人可能会改价。"
		_evidence = _button("",Rect2(368,326,99,27),_trade.bind("evidence"))
		_evidence.tooltip_text = "凭物痕压价，客人不会走。定价后不能再查验或请人鉴定。"
		_junior = _button("初级",Rect2(65,326,78,27),_appraise.bind(1))
		_senior = _button("高级",Rect2(149,326,78,27),_appraise.bind(2))
		_junior.tooltip_text = "开镜后，下一处物痕会泛金光。"
		_senior.tooltip_text = "指出物痕并估算回收价。"
	if gatehouse:
		GameState.gold_changed.connect(func(coins: int):
			if visible and phase == Phase.OFFER:
				_wallet.text = GameState.format_money(coins)
				if _parcel_mode(): _layout_parcel()
				elif guest==5: _layout_request()
				_view.layout())
	if not gatehouse:
		_hold_lot = _button("标为待拍",Rect2(94,3,88,24),_toggle_lot)
		_close_session = _button("结束本场",Rect2(93,3,82,24),_end_session)
		_close_session.tooltip_text = "现在收盘，本场剩余的拍卖名额作废。"
		_change_lot = _button("重选拍品",Rect2(31,321,105,27),_prepare_lots)
		_museum = _button("陈列原作",Rect2(126,6,154,25),_visit_museum)
		_museum.hide()
		_build_welcome()
	else:
		_close_session = _button("提前打烊",Rect2(145,3,90,24),_end_session)
		_close_session.tooltip_text = "今日不再接客。暂时离开请选离席。"
		_close_session.draw.connect(func():
			if _close_until>_clock:
				var width:=floorf((_close_session.size.x-8)*clampf((_close_until-_clock)/3.,0.,1.))
				_close_session.draw_rect(Rect2(4,_close_session.size.y-5,width,2),InventorySkin.DANGER))
	_view.setup(self)
	_day_report = DayReport.new() if gatehouse else preload("res://scripts/ui/auction_session_report.gd").new()
	_stage.add_child(_day_report)
	_day_report.dismissed.connect(_close_day_report)


func _fit() -> void:
	var zoom := minf(_shade.size.x / CANVAS.x, _shade.size.y / CANVAS.y)
	_stage.scale = Vector2.ONE * zoom
	_stage.position = ((_shade.size - CANVAS * zoom) * 0.5).floor()


func _label(host: Control, words: String, rect: Rect2) -> Label:
	var label := Label.new()
	label.material = CounterSkin.ink_material()
	host.add_child(label)
	label.text = words
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", CounterSkin.CREAM)
	label.add_theme_color_override("font_shadow_color", Color("#160f14"))
	label.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(words: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var b := Desk.button(_stage,words,callback,primary)
	b.position = rect.position
	b.custom_minimum_size = Vector2.ZERO
	InventorySkin.Chrome.key(b,primary,false,2,1)
	b.size = rect.size
	return b


func open_modal(return_lot_uids: Array[int] = []) -> void:
	_return_lot_uids = return_lot_uids.duplicate()
	show()
	if not gatehouse:
		AudioManager.play_bgm("bgm_auction", -8.5, 0.9)
	_start()
	if gatehouse and phase==Phase.PREPARE and result.is_empty():
		_activate()
	if not gatehouse and _return_lot_uids.is_empty() and not _day_report.visible and phase==Phase.WELCOME:
		_show_unread_auction_report()
	if phase == Phase.WELCOME or _day_report.visible: return
	if _price.visible and not FirstDay.special_auction(): _price.fields[0].grab_focus()
	elif gatehouse and phase==Phase.OFFER and _lens.visible: _lens.grab_focus()
	elif _hold_lot.visible and gatehouse: _hold_lot.grab_focus()
	elif _main.visible: _main.grab_focus()


func _visit_museum() -> void:
	if gatehouse or phase not in [Phase.WELCOME,Phase.PREPARE] or _day_report.visible or not _museum.is_visible_in_tree(): return
	var i: int = _selected if _selected>=0 else _view.preview
	if i<0 or i>=_lots.size(): return
	var item: ItemInstance = _lots[i]
	close_modal()
	museum_requested.emit(item.def_id,item.uid)


func close_modal() -> void:
	_view.held_action = null
	_card.stop_scan()
	hide()
	if not gatehouse:
		_floor.murmur.stop()
		AudioManager.play_bgm("bgm_hub", -9.0, 1.0)
	closed.emit()


func _start() -> void:
	_confirm_tier=0
	_experts=false
	_close_until = 0.0
	_close_observation()
	_props.reset_lot()
	_day_report.hide()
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
		if v.is_empty(): result = "明日开始收货"
		elif v.done or v.get("welcomed",false): _show_visitor(v)
	else:
		var a := EstateBusiness.auction()
		if a.get("first",false) or a.get("active",false) or (_return_lot_uids.is_empty() and EstateBusiness.session_closed(a)):
			_show_lot(a)
		else:
			_prepare_lots()
			return
	_refresh()


func _build_welcome() -> void:
	_welcome = PanelContainer.new()
	_welcome.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_stage.add_child(_welcome)
	_welcome.position = Vector2(16,68)
	_shelf = GridContainer.new()
	_shelf.columns = 3
	_shelf.add_theme_constant_override("h_separation",6)
	_shelf.add_theme_constant_override("v_separation",5)
	_welcome.add_child(_shelf)
	_catalogue = _label(_stage,"",Rect2(7,280,174,22))
	_shelf_note = _label(_stage,"",Rect2(8,308,172,42))
	_shelf_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pages = InventorySkin.row(_stage,4)
	_pages.position = Vector2(18,280)
	_previous = CounterSkin.action(_pages,"<",_turn_page.bind(-1))
	_page_label = CounterSkin.label(_pages,"",CounterSkin.GOLD)
	_page_label.custom_minimum_size.x = 76
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next = CounterSkin.action(_pages,">",_turn_page.bind(1))
	for arrow in [_previous,_next]:
		_view.skin(arrow)
		arrow.custom_minimum_size = Vector2(34,22)


func _prepare_lots() -> void:
	_props.reset_lot()
	phase = Phase.WELCOME
	_lead = -1
	guest = -1
	_selected = -1
	_warning = ""
	result = ""
	var next_day := EstateBusiness.next_auction_day()
	if EstateBusiness.is_overdue(): result = "税账逾期，请先到二楼账房补缴"
	elif next_day != GameState.day: result = "下次开拍 · 第 %d 天" % next_day
	_ledger.clear()
	_lots = EstateBusiness.lots()
	_view.empty_hint = EstateBusiness.empty_lot_reason() if _lots.is_empty() else ""
	if not _return_lot_uids.is_empty():
		var featured: Array[ItemInstance] = []
		var other: Array[ItemInstance] = []
		for item in _lots:
			if item.uid in _return_lot_uids: featured.append(item)
			else: other.append(item)
		_lots = featured + other
	_page = 0
	_catalogue.text = ""
	if not FirstDay.special_auction() and (next_day==GameState.day or EstateBusiness.level("clock")>0):
		_catalogue.text = EstateBusiness.exhibit(next_day).title
	_refresh()
	_show_shelf()
	if FirstDay.special_auction() and not _lots.is_empty() and result.is_empty():
		_select_lot(0)


func _turn_page(step: int) -> void:
	if _page + step < 0 or (_page + step)*LOT_PAGE_SIZE >= _lots.size(): return
	if phase==Phase.PREPARE:
		phase = Phase.WELCOME
		_selected = -1
		_warning = ""
		_refresh()
	_page += step
	AudioManager.play_sfx("sfx_page", -12, 0.04)
	_show_shelf()


func _show_shelf() -> void:
	for child in _shelf.get_children():
		_shelf.remove_child(child)
		child.queue_free()
	var start := _page * LOT_PAGE_SIZE
	_view.preview = start
	_welcome.size = Vector2.ZERO
	for i in range(start,mini(start+LOT_PAGE_SIZE,_lots.size())):
		var item := _lots[i]
		var card := CounterSkin.action(_shelf,"",_select_lot.bind(i),CounterSkin.WINE)
		_view.skin(card)
		card.custom_minimum_size = Vector2(48,48)
		card.accessibility_name = Loc.t(ItemDB.get_item(item.def_id).name)+"  "+GameState.format_money(EstateBusiness.valuation(item))
		card.tooltip_text = card.accessibility_name
		card.draw.connect(_view.tile.bind(card,i,InventorySkin.item_preview(item.def_id)))
		card.focus_entered.connect(_view.peek.bind(i))
		card.mouse_entered.connect(_view.peek.bind(i))
	var instructions := "选中拍品后设置起拍价" if not _lots.is_empty() else "暂无合格拍品，请先带回藏品"
	_shelf_note.text = instructions if result.is_empty() else (result + ("　·　暂无合格拍品" if _lots.is_empty() else "　·　可预览拍品"))
	var count := ceili(float(_lots.size()) / LOT_PAGE_SIZE)
	_pages.visible = count > 1
	_previous.disabled = _page <= 0
	_next.disabled = _page+1 >= count
	_page_label.text = "%d / %d" % [_page+1,count]
	_view.layout()
	if result.is_empty() and _shelf.get_child_count() > 0:
		_shelf.get_child(0).grab_focus()
	else:
		_leave.grab_focus()


func _select_lot(index: int) -> void:
	if phase not in [Phase.WELCOME,Phase.PREPARE] or (phase==Phase.PREPARE and FirstDay.special_auction()) or not result.is_empty() or index < 0 or index >= _lots.size(): return
	_warning = ""
	_selected = index
	AudioManager.play_sfx("sfx_page", -7, 0.045)
	phase = Phase.PREPARE
	var item := _lots[index]
	var base := EstateBusiness.valuation(item)
	recommended = EstateBusiness.suggested_opening(item)
	_merchant_quote = EstateBusiness.direct_offer(item)
	_card.display(item.def_id)
	var hot := " · 今日热门" if EstateBusiness.is_featured(item.def_id) else ""
	_card.caption = "基础估值  " + GameState.format_money(base) if FirstDay.special_auction() else "商人回收  " + GameState.format_money(_merchant_quote)
	_card.note = "流拍费  " + GameState.format_money(EstateBusiness.fee(base,item.display_grade())) + hot
	result = ""
	_price.fill(recommended)
	_refresh()
	if FirstDay.special_auction(): _main.grab_focus()
	else: _price.fields[0].grab_focus()


func _show_lot(a: Dictionary) -> void:
	_floor.reset_calls()
	_patrons = a.patrons
	_card.display(a.item.def_id)
	opening = int(a.opening)
	_card.caption = "基础估值  " + GameState.format_money(a.base)
	_card.note = "本场第 %d / %d 件" % [int(a.number),EstateBusiness.LOTS_PER_SESSION]
	if a.get("first",false): _card.note = "仅限首拍 · 随身安全箱"
	_lead = -1
	_call_time = -5.0
	offer = 0
	_ledger.clear()
	for entry: Dictionary in a.bids:
		var is_shill := bool(entry.get("shill", false)) or int(entry.get("buyer", -1)) < 0
		if is_shill:
			_ledger.record(-1, "叫价", int(entry.amount), true)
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
	elif _lead >= 0 and EstateBusiness.next_bid(a).is_empty():
		phase = Phase.DECIDE
		guest = _lead
		_walk = 1.0
	else:
		phase = Phase.CALLING
		_remaining = 0.6
	result = preload("res://scripts/ui/coin_glyphs.gd").receipt_text(a.result)


func _show_visitor(v: Dictionary) -> void:
	_confirm_tier = 0
	_view.booth.receive(v)
	_view.booth.draft = 0
	_close_observation()
	_seller = v.patron if v.get("patron",{}).has("portrait") else Patrons.seller(GameState.day,int(v.who),int(v.get("number",1)))
	_bid = int(v.offer)
	_experts = false
	guest = int(v.who)
	offer = int(v.offer)
	_negotiated = v.haggled
	_accepted = v.accepted
	var sample := _card.IDS.find(str(v.id))
	_card.display(v.id,-1 if guest==5 else sample,int(v.qty),int(v.get("opinion_seed",0)))
	_card.wear = clampi(int(v.get("wear",0)),0,3)
	_card.restore_marks(v.get("found",[]),v.get("windows",[]))
	_card.caption = "来客求购" if guest==5 else ""
	_card.note = "数量 ×%d" % int(v.qty) if v.accepted or guest==5 else ""
	if v.accepted: _card.reveal()
	result = v.result
	phase = Phase.DONE if v.done else Phase.OFFER
	_walk = 1


func _show_first_receipt() -> bool:
	if not visible or phase != Phase.DONE: return false
	if gatehouse and FirstDay.stage() == "reveal":
		if not _day_report.visible: _day_report.present_first_purchase(EstateBusiness.visitor())
		return true
	if not gatehouse and FirstDay.stage() == "receipt":
		if not _day_report.visible: _day_report.present_first_sale(EstateBusiness.auction())
		return true
	return false


func _end_session() -> void:
	if phase not in [Phase.DONE,Phase.WELCOME] or _day_report.visible: return
	if gatehouse:
		if phase != Phase.DONE or not _close_session.visible: return
		if _close_until <= _clock:
			_close_until = _clock + 3.0
			_close_session.text = _closing_caption()
			_close_session.grab_focus()
			AudioManager.play_sfx("sfx_ui_detent",-9,.02,45,.8)
			return
		_close_until = 0.0
		_warning = EstateBusiness.close_gatehouse()
		_refresh()
		return
	_warning = EstateBusiness.close_session()
	if not _warning.is_empty():
		if phase==Phase.WELCOME: _shelf_note.text = _warning
		else: _refresh()
		return
	_show_lot(EstateBusiness.auction())
	_refresh()


func _label_hold(marked: bool) -> void:
	_hold_lot.text = "取消待拍" if marked else "标为待拍"
	_hold_lot.tooltip_text = "取消待拍后，不再优先列出。商店批售时可能会卖掉它。" if marked else "物品留在原处，优先列入拍品清单。商店批售时会留着它。"


func _toggle_lot() -> void:
	if gatehouse or phase!=Phase.PREPARE or _selected<0 or FirstDay.special_auction(): return
	var item := _lots[_selected]
	_warning = EstateBusiness.toggle_lot(item)
	if _warning.is_empty():
		AudioManager.play_sfx("sfx_page",-10)
		if not item.for_auction and item in GameState.home_parcels:
			_prepare_lots()
			return
	else:
		# A failed receipt rebuilds the inventory, so forget old references.
		_lots = EstateBusiness.lots()
		_selected = _lots.find_custom(func(entry): return entry.uid==item.uid)
		if _selected<0:
			_prepare_lots()
			return
	_refresh()


func _earmark() -> void:
	if not gatehouse or phase!=Phase.DONE: return
	var v := EstateBusiness.visitor()
	if EstateBusiness.can_restore_delivery(v):
		close_modal()
		restoration_requested.emit()
		return
	_warning = EstateBusiness.earmark(v)
	if _warning.is_empty(): AudioManager.play_sfx("sfx_page",-10)
	_refresh()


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
	# Reading the previous session must not dismiss today's open catalogue.
	if not gatehouse and phase==Phase.WELCOME and int(v.get("day",0))<GameState.day and EstateBusiness.next_auction_day()==GameState.day:
		_prepare_lots()
		return
	close_modal()


func _has_next_guest() -> bool:
	var current := EstateBusiness.visitor()
	return current.get("done",false) and not EstateBusiness.gatehouse_closed(current)


func _activate() -> void:
	_close_until = 0.0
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
		if not EstateBusiness.session_closed(EstateBusiness.auction()):
			_prepare_lots()
		else: _day_report.present(EstateBusiness.auction_report())
	elif phase == Phase.DECIDE and not gatehouse:
		var a := EstateBusiness.auction()
		_warning = EstateBusiness.settle_lot()
		if _warning.is_empty():
			result = a.result
			phase = Phase.LEAVING
			if a.get("settlement",{}).get("sold",false):
				_floor.close_sale(_clock,a)
				_props.show_deal(_floor.beat==Floor.Beat.PREMIUM)
				if _lead >= 0: _ledger.set_leader(_lead,true)
			else:
				_floor.unsold(_clock,false)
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
			var uid := _lots[_selected].uid
			_lots = EstateBusiness.lots()
			_selected = _lots.find_custom(func(lot): return lot.uid==uid)
			if _selected<0:
				_prepare_lots()
				return
			_page = _selected / LOT_PAGE_SIZE
			_show_shelf()
			UiFeedback.result(_price, false, "")
		_refresh()
	elif gatehouse and phase == Phase.OFFER:
		if _parcel_mode(): _bid_parcel()
		else: _trade("deal")


func _shill(rate: float) -> void:
	if gatehouse or phase != Phase.DECIDE: return
	_warning = ""
	var res := EstateBusiness.shill_bid(rate)
	if not res.ok:
		_warning = res.msg
		_refresh()
		return
	_ledger.record(-1, "叫价", int(res.amount), true)
	# The model has saved the decision. Show the same pause whatever the outcome.
	var book:=EstateBusiness.auction()
	if res.get("protected",false) and book.get("first",false):
		_ledger.set_leader(_lead)
		_floor.keep_offer(_clock)
	else:
		_shill_reply=true
		phase=Phase.LEAVING
		_floor.invite(_clock,int(res.amount))
		if book.get("shill_failed",false): result=book.result
	_refresh()


func _answer_invitation() -> void:
	var book:=EstateBusiness.auction()
	if book.get("shill_failed",false):
		_shill_reply=false
		_lead=-1
		_ledger.set_leader(-1,true)
		_floor.unsold(_clock,true)
	elif book.get("last_call_declined",false):
		_shill_reply=false
		phase=Phase.DECIDE
		_ledger.set_leader(_lead)
		_floor.keep_offer(_clock)
	else:
		guest=int(EstateBusiness.last_real_bid(book).buyer)
		_finish_bid_arrival()
	_refresh()


func _finish_price_edit() -> void:
	if not _price.is_visible_in_tree(): return
	if phase != (Phase.OFFER if gatehouse else Phase.PREPARE): return
	if _main.disabled:
		UiFeedback.result(_price, false, "")
	else:
		_main.grab_focus()
		UiFeedback.focus_tick()


func _restore_opening() -> void:
	if phase != Phase.PREPARE or gatehouse or FirstDay.special_auction() or _lots.is_empty(): return
	_warning = ""
	_price.fill(recommended)
	_price.fields[0].grab_focus()


func _on_price_changed() -> void:
	if gatehouse:
		if not _experts or phase!=Phase.OFFER or not _price.visible: return
		var value := _price.value()
		if value==_bid: return
		_bid = value
		_view.held_action = null
		_confirm_tier = 0
		_warning = ""
		_refresh()
		return
	if phase != Phase.PREPARE or _lots.is_empty(): return
	var total := _price.value()
	_price_label.text = Loc.t("起拍参考") + " " + GameState.format_money(recommended)
	_price_label.accessibility_name = Loc.t("起拍建议") + " " + GameState.format_money(recommended)
	_price_label.tooltip_text = _price_label.accessibility_name
	_price_label.disabled = FirstDay.special_auction() or total == recommended
	var label_width := FONT.get_string_size(_price_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	_price_label.add_theme_font_size_override("font_size",clampi(floori(12.0*88/maxf(1,label_width)),9,12))
	var base := EstateBusiness.valuation(_lots[_selected])
	var floor_price := EstateBusiness.min_opening(base)
	var due := EstateBusiness.opening_cost()+(int(GameState.business.get("fees",0)) if EstateBusiness.auction().is_empty() else 0)
	_main.disabled = total < floor_price or GameState.gold < due
	# Show the cost and consequence before committing a lot.
	var rate := EstateBusiness.commission_percent(_lots[_selected])
	# Quote the same rounded commission as settlement. Upfront costs and
	# old debt are already shown separately and do not change the hammer price.
	var at_floor := maxi(0,total)
	var receipt := at_floor - EstateBusiness.commission_due({"commission_pct":rate},at_floor)
	if not EstateBusiness.auction().is_empty():
		receipt = maxi(0, receipt - int(GameState.business.get("fees",0)))
	var note := Loc.t("按起拍价实收")+"  "+GameState.format_money(receipt)
	if due>0: note = Loc.t("开场应付")+"  "+GameState.format_money(due)+"\n"+note
	if GameState.gold < due:
		note = "开场还差 %s · 可去集市出售散货" % GameState.format_money(due-GameState.gold)
	if total < 0: note = "各栏请填写整数"
	elif total < floor_price: note = "起拍价不得低于基础估值六成（%s）" % GameState.format_money(floor_price)
	_slip.present("起拍建议",recommended,_warning if not _warning.is_empty() else note)
	_speech.text = Loc.t(_slip.detail)
	var width := FONT.get_string_size(_speech.text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	_speech.add_theme_font_size_override("font_size",clampi(floori(12.0*326/maxf(width,1.0)),9,12))
	_view.layout()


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
		_walk = 1.0
		phase = Phase.LEAVING
		if _lead>=0: _ledger.set_leader(_lead,true)
		_floor.unsold(_clock,false)
	_refresh()


func _close_observation() -> void:
	_card.stop_scan()
	if _card.lens: _card.toggle_lens()
	_card.hide()


func _toggle_observation() -> void:
	if not _parcel_mode() or phase!=Phase.OFFER or _negotiated or _experts or not _card.unknown: return
	if _card.visible:
		_close_observation()
	else:
		_card.show()
		_card.toggle_lens()
	_refresh()
	if _card.visible: _card.grab_focus()
	elif _look.is_visible_in_tree(): _look.grab_focus()
	elif _lens.visible: _lens.grab_focus()


func _save_mark() -> void:
	if not _card.visible or _card.found.is_empty(): return
	_warning = EstateBusiness.inspect_mark(_card.item_id, _card.opinion_seed, int(_card.found.back()),_card.windows)
	if not _warning.is_empty():
		_card.found.pop_back()
		_card.windows.pop_back()
		_card._sync_lens()
		_card._appraise()
	else:
		var v := EstateBusiness.visitor()
		if _card.found.size()==3:
			_close_observation()
		if offer!=int(v.offer):
			offer = int(v.offer)
			_bid = offer
			AudioManager.play_sfx("sfx_lens",-9,.08)
	_refresh()
	if _card.found.size()==3 and _lens.visible: _lens.grab_focus()


func _toggle_lens() -> void:
	if not _parcel_mode() or phase!=Phase.OFFER: return
	_close_observation()
	_view.held_action=null
	_confirm_tier=0
	_experts=not _experts
	_warning=""
	# The outside button always pays the displayed ask. Keep edits local to this parcel.
	if _experts:
		_price.maximum=offer
		_price.active_unit=1
		_bid=mini(offer,_view.booth.draft) if _view.booth.draft>0 else offer
		_price.fill(_bid)
	else:
		if _bid>0 and _bid<=offer:
			_view.booth.draft=_bid if _bid!=offer else 0
		_bid=offer
	_refresh()
	if _experts:
		_view.booth.cancel.grab_focus()
	else:
		_lens.grab_focus()


func _trade(action: String) -> void:
	_warning = EstateBusiness.visit_action(action)
	var v := EstateBusiness.visitor()
	if v.get("first",false) and action=="pass" and _warning.is_empty():
		_start()
		return
	if _warning.is_empty():
		_show_visitor(v)
		if v.done:
			if v.accepted: AudioManager.play_sfx("sfx_coin",-4.5,0.025)
			phase = Phase.LEAVING
	_refresh()


func _negotiate() -> void:
	if gatehouse and phase==Phase.OFFER and guest==5:
		_trade("haggle")
		if phase==Phase.OFFER:
			if _main.disabled: _pass.grab_focus()
			else: _main.grab_focus()


func _decline() -> void:
	if gatehouse and phase==Phase.OFFER: _trade("pass")


func _finish_bid_arrival() -> void:
	var reply:=_shill_reply
	var previous:=offer
	if reply:
		_shill_reply = false
		offer = int(EstateBusiness.last_real_bid(EstateBusiness.auction()).amount)
	else:
		_warning = EstateBusiness.record_bid()
		if not _warning.is_empty():
			phase = Phase.DONE
			return
	_lead = guest
	_call_time = _clock
	_ledger.record(guest,str(_patrons[guest].name),offer,false)
	_floor.announce(guest,offer,_clock)
	# Count real bids, including a successful counterbid, but never the house call.
	var real_bids:=0
	var seats:={}
	for bid: Dictionary in EstateBusiness.auction().bids:
		var seat:=int(bid.get("buyer",-1))
		if seat>=0:
			real_bids+=1
			seats[seat]=true
	if reply:
		_floor.response(_clock,offer-previous)
	else:
		AudioManager.play_sfx("sfx_bid",-10,.012,60,.96+.04*clampi(real_bids-1,0,5))
		# A sustained exchange, not a count of buyers who might have bid.
		if real_bids>=3 and seats.size()>=2: _floor.contest(_clock,seats.size())
	_props.announce_bid()
	_ledger.set_leader(guest)
	phase = Phase.OFFER
	_remaining = .68 if reply else .46


func _seat_visitor() -> void:
	if not gatehouse or phase!=Phase.ARRIVING: return
	_walk = 1.0
	phase = Phase.OFFER
	if _parcel_mode() and EstateBusiness.visitor().get("number",1)==1:
		_view.booth.glint_at = _clock
	AudioManager.play_sfx("sfx_counter_unfold", -10, 0.04)
	_refresh()
	if _lens.visible: _lens.grab_focus()
	elif _main.disabled: _pass.grab_focus()
	else: _main.grab_focus()


func _process(delta: float) -> void:
	if not visible: return
	_clock += delta
	if _confirm_tier and _clock>=_confirm_until:
		_confirm_tier = 0
		_refresh()
	if gatehouse and _close_until>0: _close_session.queue_redraw()
	if _close_until > 0 and _clock >= _close_until:
		_close_until = 0.0
		_close_session.text = "提前打烊"
	var was_wrapped := _props.wrapped()
	_props.advance(delta)
	if was_wrapped and not _props.wrapped():
		_view.booth.reveal(_clock)
		_refresh()
	match phase:
		Phase.CALLING:
			_remaining -= delta
			if _remaining <= 0: _next_bid()
		Phase.ARRIVING:
			_walk = minf(1,_walk + delta / (SELLER_ENTRY_TIME if gatehouse else BUYER_ENTRY_TIME))
			if _walk >= 1:
				if gatehouse: _seat_visitor()
				else:
					_finish_bid_arrival()
					_refresh()
		Phase.OFFER:
			if not gatehouse:
				_remaining -= delta
				if _remaining <= 0:
					if not EstateBusiness.next_bid(EstateBusiness.auction()).is_empty():
						_next_bid()
					else:
						phase = Phase.DECIDE
						_refresh()
		Phase.LEAVING:
			if _props.wrapped(): return
			if _shill_reply:
				if _clock-_floor.beat_at>=Floor.WAIT_TIME: _answer_invitation()
			elif gatehouse: _view.booth.advance_reveal(_clock)
			var exiting_bid := not gatehouse and result.is_empty()
			_walk = maxf(0,_walk-delta / (BIDDER_EXIT_TIME if exiting_bid else EXIT_TIME))
			var presenting:bool=_view.booth.revealing(_clock) if gatehouse else (_shill_reply or _floor.closing(_clock))
			if phase==Phase.LEAVING and _walk<=0 and _props.deal_time<0 and not presenting:
				if gatehouse or not EstateBusiness.auction().get("active",false):
					phase = Phase.DONE
				else:
					phase = Phase.CALLING
					_remaining = 0.16
				_refresh()
	if gatehouse:
		_props.examining = _card.lens or _card.spinning
		_view.booth.animate(delta)
	else:
		_floor.advance(_clock)
		_floor.mix_room(delta,phase==Phase.DONE or (phase==Phase.LEAVING and not _shill_reply and not result.is_empty()),_day_report.visible)
	_painting.queue_redraw()


func _layout_request() -> void:
	var trading := phase==Phase.OFFER
	_layout_counter_text()
	_haggle.visible = trading and not _negotiated
	_pass.position = Vector2(57,326)
	_main.disabled = false
	_props.object = InventorySkin.item_preview(_card.item_id) if trading or _accepted else null
	_props.cash = GameState.format_money(offer) if trading else ""
	_props.aside = _warning


func _show_running_total() -> void:
	_balance_slip.hide()
	if FirstDay.stage() not in ["","done"]: return
	var cash := 0
	var count := 0
	if gatehouse:
		var book := EstateBusiness.gatehouse_book()
		if book.is_empty(): return
		cash=int(book.received)-int(book.spent)
		count=int(book.bought)+int(book.sold)+int(book.passed)
	else:
		var a := EstateBusiness.auction()
		if int(a.get("day",-1))!=GameState.day: return
		var lots: Array = a.get("history",[]).duplicate()
		if a.has("settlement"): lots.append(a)
		for lot: Dictionary in lots:
			var receipt: Dictionary = lot.get("settlement",{})
			if not receipt.has("opening"): return
			cash += int(receipt.cash)-int(receipt.opening)-int(receipt.old_debt)
			count+=1
	if count<1: return
	_balance_slip.text = Loc.t("已结净收支")+" "+("−" if cash<0 else "+")+GameState.format_money(absi(cash))
	_balance_slip.show()


func _refresh() -> void:
	if gatehouse:
		_close_session.visible = phase==Phase.DONE and _has_next_guest() and not EstateBusiness.visitor().get("first",false) and not EstateBusiness.gatehouse_book().is_empty()
		_close_session.text = _closing_caption() if _close_until > _clock else "提前打烊"
	if not _shill_reply:
		_wallet.text = GameState.format_money(GameState.gold)
		_show_running_total()
	var prep := phase == Phase.PREPARE
	var trading := gatehouse and phase == Phase.OFFER
	var deciding := not gatehouse and phase == Phase.DECIDE
	var picking := prep and not gatehouse and _selected >= 0
	var welcome := phase == Phase.WELCOME
	if not gatehouse:
		_welcome.visible = welcome
		_change_lot.visible = picking and not FirstDay.special_auction()
		_hold_lot.visible = _change_lot.visible
		if _hold_lot.visible:
			_label_hold(_lots[_selected].for_auction)
		var book := EstateBusiness.auction()
		_close_session.visible = (welcome or phase==Phase.DONE) and book.has("settlement") and not book.get("first",false) and not EstateBusiness.session_closed(book)
	var available := not prep or result.is_empty()

	_price.visible = picking or (trading and _parcel_mode() and _experts)
	_price_label.visible = picking
	if picking:
		_price.set_disabled(FirstDay.special_auction())
	_main.visible = (prep and available) or phase==Phase.DONE or trading or deciding
	_main.position = Vector2(505,321)
	_main.disabled = trading and guest != 5 and offer > GameState.gold
	_main.tooltip_text = ""
	_main.accessibility_name = ""
	_main.remove_theme_font_size_override("font_size")
	if phase==Phase.DONE:
		_main.text = "下一件" if not gatehouse and not EstateBusiness.session_closed(EstateBusiness.auction()) else "查看拍卖报告"
		if gatehouse: _main.text = "接下一位" if _has_next_guest() else "查看日结"
		if not gatehouse and EstateBusiness.auction().get("active",false): _main.text = "重试本件"
	elif deciding:
		_main.text = "落槌成交"
	elif trading: _main.text = "交货收款" if guest==5 else "确认回收"
	else: _main.text = "摇铃迎客" if gatehouse else "发起拍卖"
	if picking and FirstDay.special_auction():
		_main.text = "开始首拍"
		_card.note = "单件专场 · 随身安全箱"
	_haggle.hide()
	_pass.visible = trading
	_pass.text = "稍后再谈" if FirstDay.special_guest() else "送客"
	var can_raise := deciding and EstateBusiness.raises_left(EstateBusiness.auction()) > 0
	_shill10.visible = can_raise and EstateBusiness.can_invite(EstateBusiness.auction())
	_shill25.visible = can_raise
	if deciding:
		var a := EstateBusiness.auction()
		var t10 := EstateBusiness.shill_target(a, 0.10)
		var t25 := EstateBusiness.shill_target(a, 0.25)
		_shill10.text = "试探 +10%  " + GameState.format_money(t10)
		_shill25.text = "追高 +25%  " + GameState.format_money(t25)
		for button: Button in [_shill10,_shill25]:
			var width := FONT.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			button.add_theme_font_size_override("font_size",clampi(floori(12.0*114.0/maxf(width,1.0)),9,12))
		if can_raise:
			_card.note = "还能追价 %d 次" % EstateBusiness.raises_left(a)
		var risk := "首拍无人接价保留上次报价" if a.get("first",false) else "无人接价将流拍，收取 %s" % GameState.format_money(a.fee)
		_shill10.tooltip_text = "叫到 %s，%s" % [GameState.format_money(t10),Loc.t("无人跟价时，买家有 12% 概率撤标") if a.get("live_floor",false) else risk]
		_shill25.tooltip_text = "叫到 %s，%s" % [GameState.format_money(t25),risk]
		if not can_raise:
			_card.note = "最后报价"
	_lens.hide()
	_speech.visible = trading
	_props.object = null
	_props.sealed = false
	_props.price_line = ""
	_props.secondary = ""
	_props.glow = gatehouse and _card.revealed
	_props.lot = str(ItemDB.get_item(_card.item_id).name) if not gatehouse and not welcome and not _card.item_id.is_empty() else ""
	_props.valuation = _card.caption
	_props.terms = _card.note if picking else ""
	# An auction chapter can come due just as the last heart comes home.
	# Keep the fee visible and flag the consequence without blocking a sale.
	if picking and _card.item_id==GameState.Finale.HEART and not GameState.seen_ending \
			and _card.item_id not in GameState.displayed_trophies and GameState.count_all_owned(_card.item_id)==1:
		_props.terms=Loc.t(_card.note.get_slice(" · ",0))+"  ·  "+Loc.t("仅剩一颗，真结局需陈列")
	_props.caution = ""
	_props.funded = -1.0
	_props.marker = Vector2(-1,-1)
	_props.trace = ""
	if deciding and can_raise and not gatehouse and not EstateBusiness.auction().get("first",false):
		_props.terms = "追高流拍扣 %s" % GameState.format_money(EstateBusiness.auction().fee)
	if deciding and can_raise and EstateBusiness.auction().get("live_floor",false):
		_props.terms = ("试探也可能撤标 · 流拍扣 %s" if _shill10.visible else "已试探 · 追高流拍扣 %s") % GameState.format_money(EstateBusiness.auction().fee)
	if gatehouse:
		_reset_desk()
		_hold_lot.hide()
		_skip_entry.visible = phase==Phase.ARRIVING and int(EstateBusiness.visitor().get("number",1))>1 and not FirstDay.special_guest()
		if visible and _skip_entry.visible: _skip_entry.grab_focus()
	if welcome:
		_view.layout()
		return
	if not gatehouse:
		if picking: _on_price_changed()
		_layout_salon()
	elif _parcel_mode():
		_layout_parcel()
	elif guest==5:
		_layout_request()
	elif prep:
		_slip.hide()
		_layout_counter_text()
		_board_title.text = "回收小屋"
		_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_speech.text = result if not result.is_empty() else "摇铃，请下一位进来。"
		if not _warning.is_empty(): _speech.text = _warning
	_view.layout()
	_painting.queue_redraw()
	if _show_first_receipt(): return
	if visible and phase in [Phase.DECIDE, Phase.DONE]:
		if gatehouse and phase==Phase.DONE and not _has_next_guest() and not EstateBusiness.visitor().get("book_seen",false):
			if not _day_report.visible: _day_report.present(EstateBusiness.gatehouse_book())
		elif not gatehouse and phase==Phase.DONE:
			_show_unread_auction_report()
			if not _day_report.visible: _main.grab_focus()
		elif gatehouse and _hold_lot.visible: _hold_lot.grab_focus()
		else: _main.grab_focus()


func _input(event: InputEvent) -> void:
	if not visible: return
	if not _day_report.visible and _view.shortcut(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if gatehouse and guest==5 and phase==Phase.OFFER:
			_decline()
		elif gatehouse and _card.visible:
			_toggle_observation()
		elif _experts:
			_toggle_lens()
		elif _day_report.visible: _close_day_report()
		elif not gatehouse and phase == Phase.PREPARE and not FirstDay.special_auction(): _prepare_lots()
		else: close_modal()



func _layout_salon() -> void:
	_ledger.visible = (_shill_reply or EstateBusiness.auction().get("active",false)) and phase!=Phase.DONE and not _ledger.entries.is_empty()
	# The physical plinth is in the background. The player sees the accepted
	# number and price together only after the offer has been recorded.
	_props.object = InventorySkin.item_preview(_card.item_id)
	_card.hide()
	_speech.hide()
	_slip.hide()
	if phase == Phase.PREPARE:
		_props.price_line = _props.lot
		_props.secondary = _props.valuation
		_speech.visible = true
		_speech.position = Vector2(149,279)
		_speech.size = Vector2(342,25)
		_speech.text = Loc.t(_slip.detail)
		return
	_main.position = Vector2(447,326)
	_shill10.position = Vector2(66,326)
	_shill25.position = Vector2(248,326)
	if not _warning.is_empty():
		_props.price_line = _warning
	elif phase == Phase.DONE or (phase == Phase.LEAVING and not result.is_empty()):
		_props.price_line = result.get_slice("\n",0)
		_props.secondary = result.get_slice("\n",1)
		var done := EstateBusiness.auction()
		var sale: Dictionary = done.get("settlement",{})
		if sale.get("sold",false) and int(done.get("direct",0))>0:
			var diff := int(sale.price)-int(sale.fee)-int(done.direct)-int(done.get("opening_charge",0))
			if diff==0:
				_props.terms = "与直售所得相同"
			else:
				_props.terms = Loc.t("比直售多收 " if diff>0 else "比直售少收 ")+GameState.format_money(absi(diff))
	elif phase in [Phase.DECIDE,Phase.OFFER] and _lead>=0:
		_props.price_line = "%02d号喊价  %s" % [Patrons.paddle(_lead), GameState.format_money(offer)]
		var lot := EstateBusiness.auction()
		var net := offer-EstateBusiness.commission_due(lot,offer)
		_props.secondary = "扣佣后  " + GameState.format_money(net)
		if phase == Phase.DECIDE:
			if lot.get("first",false): _props.secondary += " · 首拍保底"
			elif int(GameState.business.get("fees",0)) > 0:
				_props.secondary = "抵欠后实收 " + GameState.format_money(maxi(0,net-int(GameState.business.fees)))
			else: _props.secondary += " · "+EstateBusiness.room_interest(lot)
			if EstateBusiness.auction().get("last_call_declined",false): _props.secondary = "无人跟价，保留上一口报价"
	else:
		_props.price_line = _props.lot
		_props.secondary = "起拍  "+GameState.format_money(opening) if _lead < 0 else "等待跟价"


func _parcel_mode() -> bool:
	return gatehouse and guest>=0 and guest!=5


func _reset_desk() -> void:
	_props.parcel = false
	_board.hide()
	_props.aside = ""
	_props.cash = ""
	for b in [_junior,_senior]: b.hide()
	_look.visible = false
	_evidence.visible = false
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.autowrap_mode = TextServer.AUTOWRAP_OFF
	_main.position = Vector2(479,326)
	_pass.position = Vector2(269,326)


func _layout_counter_text() -> void:
	_props.sealed = true
	_board.visible = phase!=Phase.ARRIVING
	_advice.hide()
	_board.queue_redraw()
	_board_title.text = (str(_seller.trade)+" · "+str(_seller.name)) if phase==Phase.OFFER else ("交易完成" if _accepted else "客人离席")
	_speech.position = Vector2(409,70)
	_speech.size = Vector2(175,84)
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.visible = _board.visible


func _appraise(tier: int) -> void:
	if not _experts or _negotiated or not _parcel_mode() or phase!=Phase.OFFER: return
	# Use public prices only. A warning based on hidden worth would identify bargains.
	if EstateBusiness.appraisal_fee(offer,tier)>offer and not FirstDay.special_guest() and (_confirm_tier!=tier or _clock>=_confirm_until):
		_confirm_tier=tier
		_confirm_until=_clock+3.5
		_warning=""
		_refresh()
		return
	_confirm_tier=0
	_warning = EstateBusiness.appraise_parcel(tier)
	if _warning.is_empty():
		AudioManager.play_sfx("sfx_appraised",-8)
	_refresh()
	if _warning.is_empty():
		_view.booth.cancel.grab_focus()


func _bid_parcel() -> void:
	if _main.disabled: return
	_warning = EstateBusiness.parcel_bid(_bid)
	if _warning.is_empty():
		var visit := EstateBusiness.visitor()
		_show_visitor(visit)
		if visit.done:
			phase = Phase.LEAVING
			if visit.accepted and not visit.get("first",false):
				_props.open_parcel(PARCEL,int(_view.booth.find.gain))
			var cue := "sfx_curio" if visit.get("first",false) else "sfx_chest_open"
			AudioManager.play_sfx(cue if visit.accepted else "sfx_reject",-7)
		elif not _main.disabled: _main.grab_focus()
	_refresh()


func _insight(v: Dictionary) -> String:
	var level := int(v.get("expert",0))
	if level == 0:
		var idea := _card.opinion
		if idea.is_empty() or not _card.visible: return ""
		if idea.has("hint"):
			if _card.found.size()==2 and EstateBusiness.keep_component(v.id): return "钟楼的图纸上也有这花纹。"
			return idea.hint
		if idea.get("unsure",false): return "痕迹太杂，认不准。"
		return "把握 %d%%\n%s" % [int(idea.confidence) * 10,ItemDB.get_item(idea.id).name]
	var seed_value := absi(int(v.get("opinion_seed",0)))
	if level==1 and _card.guide_site()>=0:
		var guidance:=Loc.t("初级鉴定师")+" · "+Loc.t("寻找金光")
		if _card.stock>=0: guidance+="\n"+Loc.t(_card.MARKS[_card.stock][_card.guide_site()])
		return guidance
	var index := _card.IDS.find(str(v.id))
	var clues: Array = _card.MARKS[index] if index>=0 else ["有金属件","旧式工艺","见了年头"]
	var start := seed_value % clues.size()
	if v.get("first",false): clues = FirstDay.EGG_MARKS
	if level==1: return "初级鉴定师 · %s" % str(clues[start])
	var band := EstateBusiness.appraisal_range(v)
	var tag: String = ItemDB.get_item(v.id).get("buyback_tag","")
	var vendor := "家具商" if tag=="antique" else ("炼金商" if tag=="ore" else "铁匠")
	var trace: String = _card.WEAR[_card.wear]
	if v.id in EstateBusiness.SIGNED: trace = "旧印对得上"
	if EstateBusiness.keep_component(v.id): trace = "修复图上有这件"
	if v.get("first",false): trace = clues[start]
	return "%s，%s\n预计回收 %s 至 %s" % [trace,vendor,GameState.format_money(band.x),GameState.format_money(band.y)]


func _layout_parcel() -> void:
	var v := EstateBusiness.visitor()
	var trading := phase == Phase.OFFER
	var advice := int(v.get("expert",0))
	_layout_counter_text()
	_card.guided = advice==1 and not _negotiated
	var rate := EstateBusiness.evidence_rate(v)
	var cut := int(v.offer)-maxi(1,roundi(int(v.offer)*(1-rate*0.01)))
	_evidence.visible = trading and not _negotiated and cut>0
	_evidence.text = "锁价 −%d%%" % rate
	_junior.visible = trading and _experts and not _negotiated and advice==0
	_senior.visible = _junior.visible
	var invalid := _bid<1 or _bid>offer
	var credit := EstateBusiness.appraisal_credit(v,_bid)
	var due := 0 if invalid else _bid-credit
	_main.position = Vector2(479,326)
	_pass.position = Vector2(269,326)
	_main.disabled = trading and (invalid or due > GameState.gold)
	_props.aside = ""
	_props.cash = GameState.format_money(_bid) if trading and not invalid else ""
	if trading:
		_main.tooltip_text = "对方点头即付款开箱，报价太低会把客人气走\n付款后余 " + GameState.format_money(maxi(0,GameState.gold-due))
		_props.object = PARCEL
		_props.parcel = true
		if not _main.disabled and not v.get("first",false):
			var shortfall := EstateBusiness.funding_gap(-due,credit)
			if shortfall>0:
				_props.caution=Loc.t("买后税款还差 ")+GameState.format_money(shortfall)
				_props.funded=float(GameState.gold-due)/maxi(1,EstateBusiness.current_tax_target(credit))
				_main.tooltip_text+="\n"+_props.caution
		_props.aside = _warning if not _warning.is_empty() else ("钱币不足 · 还差 "+GameState.format_money(due-GameState.gold) if _main.disabled else "")
		if invalid: _props.aside = "出价须在 1 铜与要价之间"
		if _props.aside.is_empty():
			if credit>0: _props.aside = Loc.t("鉴定费抵扣 %s") % GameState.format_money(credit) + ("  ×2" if int(v.qty)>1 else "")
			elif _experts: _props.aside = "每件限鉴定一次，费用不退"
			elif not v.get("first",false):
				if v.get("found",[]).size()>=2 or advice>0:
					_props.aside = "成对 · ×2" if int(v.qty)>1 else "单件 · ×1"
				elif _card.visible: _props.aside = "查两处，辨件数"
		_speech.text=""
	elif _accepted:
		_props.object = InventorySkin.item_preview(_card.item_id)
		if phase==Phase.DONE:
			if EstateBusiness.can_restore_delivery(v):
				_hold_lot.visible = true
				_hold_lot.text = "去修复"
				_hold_lot.tooltip_text = Loc.t("第 %d 天 · %s") % [EstateBusiness.commission_day(),Loc.t(EstateBusiness.exhibit(EstateBusiness.commission_day()).title)]
			else:
				var keep := EstateBusiness.delivery(v)
				if not keep.is_empty():
					_hold_lot.visible = true
					_label_hold(keep[0].for_auction)
		if _card.stock>=0 and not v.get("first",false):
			_props.marker = _card._mark_uv(2)
			_props.trace = _card.MARKS[_card.stock][2]
		var sale := int(v.resale_at_sale) if v.has("resale_at_sale") else EstateBusiness.resale_value(v.id,int(v.qty))
		var margin := sale-offer-int(v.get("expert_fee",0))
		if _view.booth.find.get("big",false):
			_board_title.text = "慧眼捡漏"
		_props.aside = str(ItemDB.get_item(v.id).name)+(" ×2" if int(v.qty)>1 else "")
		_speech.text = "成交  "+GameState.format_money(offer)
		if advice>0: _speech.text += "\n鉴定费  "+GameState.format_money(int(v.expert_fee))
		_speech.text += "\n商人回收  "+GameState.format_money(sale)+"\n\n"
		_speech.text += "预计回本" if margin==0 else ("预计赚  " if margin>0 else "预计亏  ")+GameState.format_money(absi(margin))
	else:
		_speech.text = result
	if _props.wrapped():
		_board.hide()
		_speech.hide()
	if phase == Phase.DONE and not _warning.is_empty(): _props.aside = _warning


func _closing_caption() -> String:
	return Loc.t("打烊 · 余 %d 位")%maxi(0,EstateBusiness.VISITS_PER_DAY-int(EstateBusiness.visitor().get("number",1)))
