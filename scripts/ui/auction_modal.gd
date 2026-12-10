class_name AuctionModal
extends CanvasLayer

signal closed

enum Phase { PREPARE, CALLING, ARRIVING, OFFER, LEAVING, DECIDE, DONE }

const COUNTER := preload("res://assets/sprites/auction/counter.png")
const GATE := preload("res://assets/sprites/auction/gatehouse.png")
const BUYERS := preload("res://assets/sprites/auction/buyers.png")
const Desk := preload("res://scripts/ui/estate_desk.gd")
const FONT := Desk.FONT
const CANVAS := Vector2(640, 360)
const BUYER_ENTRY_TIME := 2.5
const SELLER_ENTRY_TIME := 2.85
const EXIT_TIME := 1.7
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
var _picker := OptionButton.new()
var _lots: Array[ItemInstance] = []
var _warning := ""

var gatehouse := false
var phase := Phase.PREPARE
var _patrons: Array = []
var _seller := {}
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
	var mast := Desk.panel(_stage)
	mast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mast.size = Vector2(CANVAS.x,34)
	var title_row := InventorySkin.row(mast,8)
	InventorySkin.picture(title_row,InventorySkin.item_icon("find_lens_loupe" if gatehouse else "find_auction_gavel"),Vector2(23,20))
	Desk.label(title_row,"庄园门房" if gatehouse else "灰鸦拍卖行",Desk.BRASS)
	_day = Desk.label(title_row,"",Desk.QUIET)
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wallet = Desk.label(title_row,"")
	Desk.button(title_row,"离席",close_modal)
	_speech = _label(_stage,"",Rect2(193,211,266,25))
	_stage.add_child(_slip)
	_slip.position = Vector2(194,247)
	_slip.size = Vector2(438,102)
	_stage.add_child(_card)
	_card.position = Vector2(8,45)
	_card.size = Vector2(178,239)
	_stage.add_child(_ledger)
	_ledger.position = Vector2(462,73)
	_ledger.size = Vector2(171,108)
	_price_label = _label(_stage,"起拍价",Rect2(202,310,49,25))
	_stage.add_child(_price)
	_price.position = Vector2(255,310)
	_price.changed.connect(_on_price_changed)
	_price.submitted.connect(_activate)
	_main = _button("",Rect2(515,309,105,27),_activate,true)
	_pass = _button("送客",Rect2(203,309,68,27),_decline)
	_haggle = _button("议价一次",Rect2(414,309,91,27),_negotiate)
	_shill10 = _button("暗托 +10%",Rect2(203,309,106,27),_shill.bind(0.10))
	_shill25 = _button("暗托 +25%",Rect2(319,309,106,27),_shill.bind(0.25))
	_lens = _button("放大镜",Rect2(8,290,178,27),_toggle_lens)
	_card.lens_changed.connect(func(active: bool): _lens.text = "收起放大镜" if active else "放大镜")
	_stage.add_child(_picker)
	_picker.position = Vector2(8,290)
	_picker.size = Vector2(178,27)
	_picker.fit_to_longest_item = false
	_picker.clip_text = true
	Desk.button_style(_picker)
	Desk.popup_style(_picker.get_popup())
	_picker.item_selected.connect(_select_lot)
	_card.observed.connect(func():
		var visit := EstateBusiness.visitor()
		if not visit.is_empty():
			visit.found = _card.found.duplicate()
			if not SaveSystem.save_game(): _warning = "线索尚未保存"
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
	label.add_theme_color_override("font_color", InventorySkin.PAPER)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_stylebox_override("normal", Desk.surface(Desk.INK,Desk.EDGE,3,1))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(words: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var b := Desk.button(_stage,words,callback,primary)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 12)
	b.position = rect.position
	b.size = rect.size
	return b


func open_modal() -> void:
	show()
	_start()
	if _price.visible: _price.fields[0].grab_focus()
	elif _main.visible: _main.grab_focus()


func close_modal() -> void:
	hide()
	closed.emit()


func _start() -> void:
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
	_picker.clear()
	_lots.clear()
	if gatehouse:
		var v := EstateBusiness.visitor()
		if v.is_empty(): result = "明日开始接客"
		elif v.done or v.get("welcomed",false): _show_visitor(v)
	else:
		var a := EstateBusiness.auction()
		if not a.is_empty():
			_show_lot(a)
		elif EstateBusiness.is_overdue():
			result = "税账逾期 · 教会暂禁入席拍卖，请先到庄园账本补缴"
		elif GameState.day % 3 != 0:
			result = "下次开拍 · 第 %d 天" % (GameState.day + 3-GameState.day%3)
		else: _prepare_lots()
	_refresh()


func _prepare_lots() -> void:
	phase = Phase.PREPARE
	_lead = -1
	_ledger.clear()
	_picker.clear()
	result = ""
	_lots = EstateBusiness.lots()
	for item in _lots:
		_picker.add_item("%s ×%d" % [ItemDB.get_item(item.def_id).name,item.count])
	if _lots.is_empty(): result = "请从矿里带回拍品，放入背包或主仓"
	else:
		_picker.select(0)
		_select_lot(0)


func _select_lot(index: int) -> void:
	var item := _lots[index]
	var base := EstateBusiness.valuation(item)
	recommended = maxi(EstateBusiness.min_opening(base),roundi(base*0.8))
	_merchant_quote = 0
	for shop in ["smith","alchemy","furniture"]:
		_merchant_quote = maxi(_merchant_quote,GameState.merchant_buyback_price(item.def_id,shop,item)*item.count)
	_card.display(item.def_id)
	var hot := " · 今日热门" if EstateBusiness.level("clock") > 0 and EstateBusiness.is_featured(item.def_id) else ""
	_card.caption = "商人回收  " + GameState.format_money(_merchant_quote)
	_card.note = "流拍费  " + GameState.format_money(EstateBusiness.fee(base,item.display_grade())) + hot
	result = ""
	_price.fill(recommended)
	_refresh()


func _show_lot(a: Dictionary) -> void:
	_patrons = a.patrons
	_card.display(a.item.def_id)
	opening = int(a.opening)
	_card.caption = "基础估价  " + GameState.format_money(a.base)
	_card.note = "本场第 %d / 3 件" % int(a.number)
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
	var bundle_range := Vector2i.ZERO
	var bundle_tag := ""
	if guest == 0 and v.get("contents", []).size() > 1:
		var lo_ore := int(ItemDB.get_item("ore_copper").sell_value)
		var hi_ore := int(ItemDB.get_item("ore_iron").sell_value)
		bundle_range = Vector2i(lo_ore, hi_ore)
		bundle_tag = "含矿"
	_card.display(v.id,-1 if guest==5 else sample,int(v.qty),0.6 if guest==3 else 1.0,bundle_range,bundle_tag)
	_card.caption = "来客求购" if guest==5 else ""
	_card.note = "数量 ×%d" % int(v.qty)
	_card.restore_marks(v.found)
	if v.accepted: _card.reveal()
	result = v.result
	phase = Phase.DONE if v.done else Phase.OFFER
	_walk = 1


func _activate() -> void:
	_warning = ""
	if phase == Phase.DONE:
		if not gatehouse and EstateBusiness.auction().get("active",false):
			_start()
			return
		if not gatehouse and int(EstateBusiness.auction().get("number",3))<3:
			_prepare_lots()
			_refresh()
		else: close_modal()
	elif phase == Phase.DECIDE and not gatehouse:
		var a := EstateBusiness.auction()
		_warning = EstateBusiness.settle_lot(true)
		if _warning.is_empty():
			result = a.result
			phase = Phase.LEAVING
			if _lead >= 0: _ledger.set_leader(_lead, true)
			AudioManager.play_sfx("sfx_place_wood", -5)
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
		_show_visitor(v)
		phase = Phase.ARRIVING
		_walk = 0
		_refresh()
	elif phase == Phase.PREPARE and not _lots.is_empty() and _price.value()>0:
		_warning = EstateBusiness.start_lot(_lots[_picker.selected],_price.value())
		if _warning.is_empty():
			_show_lot(EstateBusiness.auction())
			AudioManager.play_sfx("sfx_bell",-12)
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
		AudioManager.play_sfx("sfx_bell", -10)
	else:
		_lead = -1
		_ledger.set_leader(-1, true)
		result = EstateBusiness.auction().result
		phase = Phase.LEAVING
		AudioManager.play_sfx("sfx_place_wood", -4)
	_refresh()


func _on_price_changed() -> void:
	if gatehouse or phase != Phase.PREPARE or _lots.is_empty(): return
	var total := _price.value()
	var base := EstateBusiness.valuation(_lots[_picker.selected])
	var floor_price := EstateBusiness.min_opening(base)
	var due := EstateBusiness.opening_cost()+(int(GameState.business.get("fees",0)) if EstateBusiness.auction().is_empty() else 0)
	_main.disabled = total < floor_price or GameState.gold < due
	# Net proceeds are floor(gross * 95 / 100). Existing debt is common to both channels.
	var first_profitable_bid := ((_merchant_quote + EstateBusiness.opening_cost() + 1) * 100 + 94) / 95
	var note := "开场应付 %s · 超过商人需落槌 %s" % [GameState.format_money(due),GameState.format_money(first_profitable_bid)]
	if GameState.gold<due: note += " · 钱币不足"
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
		AudioManager.play_sfx("sfx_place_wood",-5)
	_refresh()


func _toggle_lens() -> void:
	_card.toggle_lens()


func _trade(action: String) -> void:
	_warning = EstateBusiness.visit_action(action)
	var v := EstateBusiness.visitor()
	if _warning.is_empty():
		offer = int(v.offer)
		_negotiated = v.haggled
		_accepted = v.accepted
		result = v.result
		if v.done:
			if _accepted: _card.reveal()
			phase = Phase.LEAVING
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
	_ledger.set_leader(guest)
	phase = Phase.OFFER
	_remaining = 1.05


func _process(delta: float) -> void:
	if not visible: return
	_clock += delta
	match phase:
		Phase.CALLING:
			_remaining -= delta
			if _remaining <= 0: _next_bid()
		Phase.ARRIVING:
			_walk = minf(1,_walk + delta / (SELLER_ENTRY_TIME if gatehouse else BUYER_ENTRY_TIME))
			if _walk >= 1:
				if gatehouse: phase = Phase.OFFER
				else: _finish_bid_arrival()
				AudioManager.play_sfx("sfx_rummage",-12)
				_refresh()
		Phase.OFFER:
			if not gatehouse:
				_remaining -= delta
				if _remaining <= 0:
					# The leading bidder stays in the light to await the hammer.
					phase = Phase.DECIDE if EstateBusiness.next_bid(EstateBusiness.auction()).is_empty() else Phase.LEAVING
					_refresh()
		Phase.LEAVING:
			_walk = maxf(0,_walk-delta / EXIT_TIME)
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
	if not gatehouse: _draw_crowd()


func _pose_bust() -> void:
	if not _bust.visible: return
	# Each patron uses their own side. The torso always extends below the sill.
	var outside := 536.0 if _entry_from_right else 104.0
	var travel := smoothstep(-0.12,0.96,_walk)
	var footfall := sin(_walk*TAU*2.5)*sin(_walk*PI)
	var y := 75.0 if gatehouse else 37.0
	_bust.position = Vector2(lerpf(outside,320,travel),y + footfall).round()
	var light := smoothstep(0.34,0.97,_walk)
	_bust.modulate = Color(0.065,0.08,0.12).lerp(Color.WHITE,light)


func _refresh() -> void:
	_bust.visible = guest >= 0 and phase in [Phase.ARRIVING,Phase.OFFER,Phase.LEAVING,Phase.DECIDE]
	if _bust.visible:
		_entry_from_right = GameState.day % 2 == 0 if gatehouse else (guest + int(EstateBusiness.auction().number)) % 2 == 0
		_bust.dress(_seller if gatehouse else _patrons[guest])
		_pose_bust()
	_day.text = "第 %d 天" % GameState.day
	_wallet.text = GameState.format_money(GameState.gold)
	var prep := phase == Phase.PREPARE
	var trading := gatehouse and phase == Phase.OFFER
	var deciding := not gatehouse and phase == Phase.DECIDE
	var picking := prep and not gatehouse and not _lots.is_empty()
	var available := not prep or result.is_empty()
	_card.visible = (not gatehouse and available) or trading or (_accepted and phase in [Phase.LEAVING,Phase.DONE])
	_picker.visible = picking
	_price.visible = picking
	_price_label.visible = picking
	_main.visible = (prep and available) or phase==Phase.DONE or trading or deciding
	_main.disabled = false
	if phase==Phase.DONE:
		_main.text = "下一件" if not gatehouse and int(EstateBusiness.auction().get("number",3))<3 else "离席"
		if not gatehouse and EstateBusiness.auction().get("active",false): _main.text = "重试本件"
	elif deciding:
		_main.text = "落槌成交"
	elif trading: _main.text = "交货收款" if guest==5 else "收货"
	else: _main.text = "摇铃接客" if gatehouse else "发起拍卖"
	_haggle.visible = trading and not _negotiated
	_pass.visible = trading
	_shill10.visible = deciding
	_shill25.visible = deciding
	if deciding:
		var a := EstateBusiness.auction()
		var t10 := EstateBusiness.shill_target(a, 0.10)
		var t25 := EstateBusiness.shill_target(a, 0.25)
		_shill10.tooltip_text = "让暗托喊到 %s；若无人接价将流拍" % GameState.format_money(t10)
		_shill25.tooltip_text = "让暗托喊到 %s；若无人接价将流拍" % GameState.format_money(t25)
	_lens.visible = trading and _card.unknown
	_lens.text = "收起放大镜" if _card.lens else "放大镜"
	_slip.visible = not (gatehouse and phase==Phase.ARRIVING)
	_slip.size.y = 102 if _main.visible else 54
	_speech.visible = phase in [Phase.OFFER, Phase.DECIDE]
	if not _warning.is_empty(): _slip.present(_warning)
	elif prep and not available: _slip.present(result)
	elif picking: _on_price_changed()
	elif prep: _slip.present("门房待客")
	elif phase == Phase.DONE or (phase == Phase.LEAVING and not result.is_empty()):
		var note := result.get_slice("\n",1)
		if gatehouse and _accepted and guest!=5:
			note = ("核验估值 " + GameState.format_money(EstateBusiness.visitor().worth) + "　" + note).strip_edges()
		_slip.present(result.get_slice("\n",0),offer if _accepted or _lead>=0 else -1,note)
	elif deciding:
		var a := EstateBusiness.auction()
		var shills := int(a.get("shills", 0))
		var net := offer - ceili(offer * 0.05)
		var heading := "等待落槌" if shills == 0 else "对方接价 · 第 %d 次抬价" % shills
		var detail := "落槌净收 %s · 抬爆扣费 %s" % [GameState.format_money(net), GameState.format_money(int(a.fee))]
		_slip.present(heading, offer, detail)
		_speech.text = (str(_patrons[_lead].name) + " 咬牙接价 " + GameState.format_money(offer)) if shills > 0 else (str(_patrons[_lead].name) + " · " + str(_patrons[_lead].trade) + "　领先")
	elif trading:
		_slip.present("收购出价" if guest==5 else "来客要价",offer,str(_seller.name)+" · "+str(_seller.trade))
		if _negotiated:
			_speech.text = NEGOTIATED_LINES[guest % NEGOTIATED_LINES.size()]
		elif guest == 0:
			_speech.text = "矿匣里夹了块矿石，连物件一起算。"
		elif guest == 2:
			_speech.text = "这批货一块走，合共 %d 件，拆不开。" % int(EstateBusiness.visitor().qty)
		elif guest == 3:
			_speech.text = "撤下来时磕损了，甲还剩约四成新。"
		elif guest == 4:
			_speech.text = "刚封好的 %d 份，打包便宜出给您。" % int(EstateBusiness.visitor().qty)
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
	if visible and phase in [Phase.DECIDE, Phase.DONE]: _main.grab_focus()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if gatehouse and _card.lens and phase == Phase.OFFER: _toggle_lens()
		else: close_modal()
