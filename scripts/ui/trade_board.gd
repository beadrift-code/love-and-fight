extends RefCounted
## Presentation for the two counters. Prices, stock and settlement belong to
## EstateBusiness. The lit room and its passing crowd live in auction_floor.gd.
var booth: RefCounted
const Salon := preload("res://scripts/data/estate_salon.gd")
const Seal := preload("res://scripts/ui/clock_seal.gd")
const Trim := preload("res://scripts/ui/ledger_trim.gd")
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const Metal := Color("#a99776")
const Paper := Color("#e8d6b3")
const Muted := Color("#abb0bd")
const Slate := Color("#2d303c")
const Well := Color("#12141b")
const Mint := Color("#87d9ad")
const Amber := Color("#f0b86b")
const Red := Color("#fa8989")
const Pixel := preload("res://scripts/ui/gatehouse_pixels.gd")
var brass: Pixel
var choose: Button
var shown_since := 0.0
var last_item := -1
var m
var preview := 0
var stock := 0
var empty_hint := ""
var supply := {}
var gallery := {}
var focus_id := -1
var catalog := false
var last_stage := -1
var shadow_item: TextureRect
var held_action: Button
var held_code := 0
var held_phase := -1
var held_quote := 0


func setup(host) -> void:
	m = host
	m._painting.material = m.CounterSkin.ink_material()
	for plaque in [m._day,m._wallet,m._balance_slip,m._speech]:
		plaque.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		plaque.clip_text = true
	if m.gatehouse:
		shadow_item = TextureRect.new()
		shadow_item.material = m._card._material
		shadow_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow_item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow_item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m._stage.add_child(shadow_item)
		booth = preload("res://scripts/ui/gatehouse_board.gd").new()
		booth.setup(m)
		m._board_title.clip_text = true
		m._advice.clip_text = true
	else:
		for layer in [m._painting,m._stage,m._props,m._ledger]:
			layer.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
			layer.material=null
		frame(m._ledger,416,134,210,96)
		m._shelf_note.clip_text = true
		choose=m._button("设置起拍价",Rect2(),func(): m._select_lot(preview))
		choose.hide()


func skin(b: Button, role := 0) -> void:
	if brass==null: brass=Pixel.new(false)
	brass.style_button(b,role)


func frame(node: Control,x: int,y: int,w: int,h: int,px := 12) -> void:
	if node is Label or node is Button:
		var length := FONT.get_multiline_string_size(Loc.t(node.text),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if node is Button or node.autowrap_mode == TextServer.AUTOWRAP_OFF:
			px = clampi(floori(px*(w-6)/maxf(1,length)),9,px)
		node.add_theme_font_size_override("font_size",px)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)


func key(node: Button,x: int,y: int,w: int,role := 0,h := 22) -> void:
	if not node.visible: return
	skin(node,role)
	frame(node,x,y,w,h,15 if role==1 else 12)


func layout() -> void:
	catalog = not m.gatehouse and m.phase in [m.Phase.WELCOME,m.Phase.PREPARE]
	if last_stage!=m.phase:
		held_action = null
		last_stage = m.phase
	m._painting.queue_redraw()
	m._props.queue_redraw()
	if m.gatehouse:
		layout_shop()
		return
	m._museum.hide()
	var right := 440 if catalog else 402
	m._leave.text="×"
	m._leave.tooltip_text=Loc.t("离席")
	key(m._leave,right-33,6,26,3,26)
	m._wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	frame(m._wallet,right-152,6,114,25)
	m._day.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var n := int(EstateBusiness.auction().get("number",0))+int(catalog)
	m._day.text=("Auction" if Loc.lang=="en" else Loc.t("拍卖行"))+"   %d / %d" % [maxi(1,n),1 if FirstDay.special_auction() else EstateBusiness.LOTS_PER_SESSION]
	frame(m._day,10,6,111,25,13 if Loc.lang=="en" else 14)
	frame(m._balance_slip,123,6,right-277,25,11)
	m._welcome.visible=catalog
	m._shelf_note.visible=m.phase==m.Phase.WELCOME
	m._pages.visible=catalog and m._lots.size()>m.LOT_PAGE_SIZE
	m._catalogue.visible=catalog and not m._pages.visible
	m._floor.arrange(catalog,m._ledger.visible)
	choose.visible=m.phase==m.Phase.WELCOME and m.result.is_empty() and not m._lots.is_empty()
	if catalog:
		if m.phase==m.Phase.WELCOME:
			m._speech.hide()
			m._ledger.hide()
			m._slip.hide()
			m._card.hide()
		frame(m._price,454,44,172,70)
		key(m._price_label,451,116,178,3,28)
		m._price_label.add_theme_color_override("font_disabled_color",Paper)
		frame(m._speech,451,231,178,40,11)
		m._speech.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		m._speech.add_theme_color_override("font_color",Red if m._main.disabled or not m._warning.is_empty() else Mint)
		m._main.tooltip_text=m._speech.text if m._main.disabled else ""
		key(m._hold_lot,450,273,89,0,32)
		key(m._change_lot,541,273,89,0,32)
		key(m._close_session,450,273,180,2,32)
		key(m._main,450,308,180,1,40)
		key(choose,450,308,180,1,40)
		for b in m._shelf.get_children(): b.queue_redraw()
		focus_id=-1
		cache_lot()
	else:
		last_item=-1
		m._floor.mount(m._props.object)
		m._shill10.text="试探 +10%"
		m._shill25.text="追高 +25%"
		key(m._shill10,414,272,103,0,34)
		key(m._shill25,521 if m._shill10.visible else 414,272,107 if m._shill10.visible else 214,2,34)
		key(m._close_session,414,272,214,2,34)
		key(m._main,414,309,214,1,41)


func layout_shop() -> void:
	var inspecting: bool = m.phase==m.Phase.OFFER and m._parcel_mode()
	var selling: bool = m.phase==m.Phase.OFFER and m.guest==5
	var v := EstateBusiness.visitor()
	var card = m._card
	shadow_item.visible = m._props.wrapped() or (inspecting and not card.visible) or (m.phase==m.Phase.ARRIVING and m._parcel_mode())
	if shadow_item.visible or inspecting:
		card._sync_lens()
		card._material.set_shader_parameter("unseal",0.0)
		if m._props.wrapped(): card._material.set_shader_parameter("obscured",true)
		shadow_item.texture = card._art.texture
		shadow_item.size = card._art.size
		if inspecting and m._main.disabled: m._main.tooltip_text = m._props.aside
	elif selling:
		for grid in GameState.owned_grids(true,false):
			if not grid.changed.is_connected(sync_stock): grid.changed.connect(sync_stock)
		sync_stock()
		var step := EstateBusiness.buyer_round(v)
		m._haggle.visible = step<3
		m._haggle.text = Loc.t("抬价 +%d%% · 风险") % EstateBusiness.RAISES[mini(2,step)]
		m._haggle.tooltip_text = Loc.t("议价未成 · 客人离开")
		m._pass.text = "婉拒"
	elif m._hold_lot.visible and m._hold_lot.text=="标为待拍":
		m._hold_lot.text = "预留上拍"
	booth.layout(inspecting,selling)


func sync_stock() -> void:
	if not is_instance_valid(m) or not m.visible or m.phase!=m.Phase.OFFER or m.guest!=5: return
	supply = EstateBusiness.request_supply(m._card.item_id)
	stock = int(supply.count_available)
	m._haggle.disabled = stock==0
	m._main.disabled = stock==0
	m._main.text = "同意出售" if stock>0 else "缺少已鉴定的求购物品"
	if stock==0 and supply.held>0: m._main.text = "仅剩待拍藏品"
	m._main.tooltip_text = Loc.t(m._main.text) if stock==0 else Loc.t(supply.source)
	m._painting.queue_redraw()


func scan(index: int) -> void:
	var card = m._card
	if m._experts or m._negotiated or card.spinning or not card.unknown or index in card.found: return
	if not card.visible: m._toggle_observation()
	card.examine(card._site(index))


func peek(index: int) -> void:
	if m.phase!=m.Phase.WELCOME: return
	preview = index
	for b in m._shelf.get_children(): b.queue_redraw()
	cache_lot()
	m._painting.queue_redraw()


func cache_lot() -> void:
	var index: int = m._selected if m._selected>=0 else preview
	if index==focus_id and not gallery.is_empty(): return
	gallery.clear()
	m._museum.hide()
	focus_id = index
	if index<0 or index>=m._lots.size():
		m._floor.mount(null)
		return
	var item: ItemInstance = m._lots[index]
	if catalog and Salon.eligible(item) and Salon.unlocked() and not Salon.originals().has(item.def_id):
		var gain:=Salon.strength(item.finish)+(Salon.TRIO if Salon.originals().size()==2 else 0)
		m._museum.text=Loc.t("陈列")+"  +%.1f kg"%(gain*.1) if Salon.owned("museum") else Loc.t("私人博物馆")
		m._museum.tooltip_text=Loc.t("铭文原作厅")
		m._museum.show()
		if m._balance_slip.visible: key(m._museum,316,191,120,0,24)
		else: key(m._museum,126,6,154,0,25)
	if last_item!=item.uid:
		last_item=item.uid
		shown_since=m._clock
	var base := EstateBusiness.valuation(item)
	var info := ItemDB.get_item(item.def_id)
	gallery = {"art":InventorySkin.item_preview(item.def_id),"title":info.name,
		"direct":EstateBusiness.direct_offer(item),"rate":EstateBusiness.commission_percent(item),
		"fee":EstateBusiness.fee(base,item.display_grade()),"wants":[info.get("buyback_tag",""),info.get("museum_source","")],
		"opening":EstateBusiness.suggested_opening(item),"featured":EstateBusiness.is_featured(item.def_id),
		"specialists":[]}
	gallery.finish=item.finish
	gallery.id=item.def_id
	gallery.charge = EstateBusiness.opening_cost()
	gallery.parity = EstateBusiness.parity_price(gallery.direct,gallery.rate,gallery.charge)
	gallery.resale = EstateBusiness.is_resale(item.def_id,item.trade_basis())
	m._floor.mount(gallery.art,shown_since)
	if not FirstDay.special_auction():
		var show := EstateBusiness.exhibit(EstateBusiness.next_auction_day())
		if item.def_id==show.output: gallery.specialists=show.seats


func line(c: Control,s: String,x: int,y: int,w: int,ink := Paper,px := 12,align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if s.is_empty(): return
	var words := Loc.t(s)
	var width := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var font_size := clampi(floori(px*w/maxf(width,1)),9,px)
	c.draw_string(FONT,Vector2(x,y),words,align,w,font_size,ink)


func pair(c: Control,k: String,s: String,y: int,ink := Paper,x := 410,w := 204) -> void:
	var label:= "Buyback" if Loc.lang=="en" and k=="商人回收" else Loc.t(k)
	var amount_width:=clampi(ceili(FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+3,46,w-55)
	line(c,label,x,y,w-amount_width-4,Muted,11,HORIZONTAL_ALIGNMENT_LEFT)
	line(c,s,x+w-amount_width,y,amount_width,ink,12,HORIZONTAL_ALIGNMENT_RIGHT)


func picture(c: Control,tex: Texture2D,r: Rect2,shade := Color.WHITE) -> void:
	if tex==null: return
	var dims := tex.get_size().max(Vector2.ONE)
	var size := (dims*minf(r.size.x/dims.x,r.size.y/dims.y)).round()
	c.draw_texture_rect(tex,Rect2((r.get_center()-size*.5).round(),size),false,shade)


func tile(b: Button,i: int,art: Texture2D) -> void:
	if i>=m._lots.size(): return
	var item: ItemInstance = m._lots[i]
	var hot: bool = m._selected==i or (m._selected<0 and i==preview)
	cavity(b,Vector2.ZERO)
	if hot: b.draw_rect(Rect2(2,2,44,44),Color("#463429"))
	picture(b,art,Rect2(3,5 if b.button_pressed else 3,42,42))
	if hot or (b.has_focus() and m._selected>=0) or b.is_hovered():
		var rim:=Pixel.LIGHT if hot else Metal
		b.draw_rect(Rect2(0,0,48,48),rim,false,1)
		for x in [0,40]:
			for y in [0,46]: b.draw_rect(Rect2(x,y,8,2),rim)
		for x in [0,46]:
			for y in [0,40]: b.draw_rect(Rect2(x,y,2,8),rim)
	if item.for_auction:
		b.draw_rect(Rect2(2,2,14,14),Well)
		b.draw_line(Vector2(5,13),Vector2(11,6),Amber,2)
		b.draw_line(Vector2(6,4),Vector2(13,10),Amber,5)
	if not item.finish.is_empty(): Seal.badge(b,Vector2(37,37),item.def_id,item.finish)
	if item.count>1: line(b,"×%d"%item.count,10,44,34,Paper,10,HORIZONTAL_ALIGNMENT_RIGHT)


func cavity(c: Control,at: Vector2) -> void:
	c.draw_rect(Rect2(at,Vector2(48,48)),Color("#564137"))
	c.draw_rect(Rect2(at+Vector2.ONE,Vector2(46,46)),Well)
	c.draw_rect(Rect2(at+Vector2(1,46),Vector2(46,1)),Color("#8f6b48"))
	c.draw_rect(Rect2(at+Vector2(2,2),Vector2(44,3)),Color("#0b0b13"))
	Trim.diamond(c,at+Vector2(24,24),5,Color("#242637"))
	Trim.diamond(c,at+Vector2(24,24),3,Well)


func _divider(c: Control,x: int,y: int,w: int) -> void:
	c.draw_rect(Rect2(x,y,w,1),Color("#826449"))
	Trim.diamond(c,Vector2(x+w/2,y),5,Pixel.PANEL)
	Trim.diamond(c,Vector2(x+w/2,y),3,Pixel.GOLD)


func _ledger_frame(c: Control,x: int) -> void:
	c.draw_rect(Rect2(x,0,640-x,360),Pixel.INK)
	c.draw_rect(Rect2(x+2,2,636-x,356),Pixel.GOLD)
	c.draw_rect(Rect2(x+4,4,632-x,352),Pixel.PANEL)
	for edge in [x+5,634]:
		var dx := 1 if edge<600 else -1
		for y in [5,354]:
			var dy := 1 if y<100 else -1
			for i in 11:
				c.draw_rect(Rect2(edge+dx*i,y+dy*(10-i),1,1),Pixel.GOLD)
				c.draw_rect(Rect2(edge+dx*i,y+dy*3,1,1),Pixel.GOLD)
				c.draw_rect(Rect2(edge+dx*3,y+dy*i,1,1),Pixel.GOLD)


func draw(c: Control) -> void:
	if m.gatehouse:
		booth.draw(c)
		return
	c.draw_rect(Rect2(0,0,640,360),Pixel.PANEL)
	var edge := 440 if catalog else 402
	_ledger_frame(c,edge)
	c.draw_rect(Rect2(0,0,edge,36),Color("#211c26"))
	c.draw_rect(Rect2(0,35,edge,1),Pixel.GOLD)
	c.draw_rect(Rect2(0,36,edge,2),Well)
	if not m._balance_slip.visible and not m._museum.visible:
		Trim.wings(c,Vector2(edge/2,18),15,49)
		Trim.diamond(c,Vector2(edge/2,18),7,Metal)
		Trim.diamond(c,Vector2(edge/2,18),5,Well)
		Trim.diamond(c,Vector2(edge/2,18),3,Pixel.LIGHT)
	if catalog:
		draw_shelf(c)
		return
	draw_hall(c)


func draw_shelf(c: Control) -> void:
	c.draw_rect(Rect2(0,38,190,322),Color("#201922"))
	c.draw_rect(Rect2(188,38,2,322),Metal)
	line(c,"待拍货架",14,58,160,Paper,14)
	if Loc.lang!="en": Trim.wings(c,Vector2(94,53),35,38)
	for i in 12: cavity(c,Vector2(16+54*(i%3),68+53*(i/3)))
	c.draw_rect(Rect2(190,188,250,30),Color("#100e18ef"))
	c.draw_rect(Rect2(190,218,250,1),Metal)
	line(c,"席位偏好",197,236,236)
	Trim.wings(c,Vector2(315,232),56 if Loc.lang=="en" else 35,47)
	line(c,"起拍价" if m._price.visible else "起拍建议",453,30,174,Paper,17)
	_divider(c,455,40,170)
	if gallery.is_empty():
		line(c,"暂无合格拍品",451,118,178,Paper,14)
		line(c,empty_hint,451,152,178,Amber)
		return
	line(c,gallery.title,194,208,119 if m._museum.visible and m._balance_slip.visible else 242,Pixel.LIGHT,14)
	var order := []
	var interest := []
	for i in EstateBusiness.PREFERENCES.size():
		if EstateBusiness.PREFERENCES[i] in gallery.wants or i in gallery.specialists: interest.append(i)
		else: order.append(i)
	order=interest+order
	for j in order.size():
		var i: int = order[j]
		var hit: bool = i in interest
		var x:=197+(j%3)*79
		var y:=244+(j/3)*54
		var ink:=Mint if hit else Metal
		var badge:=InventorySkin.symbol(["stash","pickaxe","lantern","armor","rig","bag"][i])
		c.draw_rect(Rect2(x+3,y+3,70,42),Color("#193638") if hit else Color("#181720"))
		c.draw_rect(Rect2(x+5,y+43,66,1),ink if hit else Slate)
		if badge: c.draw_texture_rect(badge,Rect2(x+13,y+8,15,15),false,ink)
		line(c,"%02d"%EstateBusiness.Patrons.paddle(i),x+28,y+20,33,ink,12)
		line(c,["古董","矿石","教会","军械","工具","民俗"][i],x+3,y+37,70,Mint if hit else Muted,11)
	pair(c,"商人回收",GameState.format_money(gallery.direct),155,Paper,457,166)
	var commission: String="%d%%"%gallery.rate
	if gallery.resale and gallery.rate==5 and not FirstDay.special_auction() and int(EstateBusiness.auction().get("number",0))<EstateBusiness.LOTS_PER_SESSION-1:
		commission+=" · "+Loc.t("转售下件15%")
	pair(c,"佣金",commission,171,Amber if gallery.resale else Muted,457,166)
	pair(c,"流拍费",GameState.format_money(gallery.fee),187,Amber,457,166)
	_divider(c,455,225,170)
	if m._price.visible:
		var entered: int = m._price.value()
		if FirstDay.special_auction() or gallery.direct<=0:
			line(c,EstateBusiness.AUCTION_VALUE_NOTICE,9,332,169,Muted,11)
		elif entered>=0:
			var diff:int=entered-EstateBusiness.commission_due({"commission_pct":gallery.rate},entered)-gallery.charge-gallery.direct
			pair(c,"直售持平价",GameState.format_money(gallery.parity),203,Metal,457,166)
			pair(c,"起拍比直售",("+" if diff>0 else "")+GameState.format_money(diff),219,Mint if diff>=0 else Red,457,166)
	if not m._price.visible:
		line(c,GameState.format_money(gallery.opening),451,91,178,Pixel.LIGHT,24)
		line(c,EstateBusiness.AUCTION_VALUE_NOTICE,451,248,178,Amber,12)
		if gallery.featured:
			line(c,"今日热门",451,122,178,Mint,12)



func shop_title() -> String:
	if m.phase==m.Phase.OFFER: return "求购单" if m.guest==5 else "鉴定账本"
	if m.phase==m.Phase.DONE or m.phase==m.Phase.LEAVING: return "交易回执"
	return "访客簿"


func risk(v: Dictionary) -> int:
	if v.get("first",false) or m._bid*100>=m.offer*85: return 0
	return 1 if m._bid*100>=m.offer*72 else 2


func draw_hall(c: Control) -> void:
	var a := EstateBusiness.auction()
	var settled: Dictionary = a.get("settlement",{})
	var closed: bool = not m._shill_reply and not settled.is_empty() and not a.get("active",false)
	# A matched house call is persisted before the next quote appears.
	# Keep the top quote in step with the visible feed during that transition.
	var bid := {}
	for i in range(m._ledger.entries.size()-1,-1,-1):
		if not m._ledger.entries[i].shill:
			bid=m._ledger.entries[i]
			break
	var current: int = bid.get("amount",m.opening)
	var heading := "起拍价" if bid.is_empty() else "最高出价"
	var heat := EstateBusiness.room_interest(a) if not closed and not bid.is_empty() else "新一轮开价"
	if m._shill_reply: heat="等待跟价"
	elif a.get("last_call_declined",false): heat="无人跟价，保留上一口报价"
	var testing: bool=m._shill10.visible and (m._shill10.has_focus() or m._shill10.is_hovered())
	var pushing: bool=m._shill25.visible and (m._shill25.has_focus() or m._shill25.is_hovered())
	if m._shill10.is_hovered(): pushing=false
	if testing or pushing:
		var target:=EstateBusiness.shill_target(a,.25 if pushing else .10)
		heat=Loc.t("目标价")+"  "+GameState.format_money(target)
	if closed:
		heat = "成交" if settled.sold else "流拍"
		heading = "成交价" if settled.sold else "流拍费"
		current = settled.price if settled.sold else settled.fee
	line(c,heading,416,30,210,Paper,16)
	_divider(c,418,41,206)
	line(c,GameState.format_money(current),416,72,210,Pixel.LIGHT if not closed or settled.sold else Red,24)
	var direct := int(a.get("direct",0))
	if closed:
		var receipt:String=m._props.price_line
		if not settled.sold:
			receipt=Loc.t("撤标流拍" if settled.get("shill_failed",false) else "流拍")+" · "+Loc.t(receipt.get_slice(" · ",1))
		line(c,receipt,416,98,210,Mint if settled.sold else Red,13)
		_divider(c,418,114,206)
		var entry := maxi(0,int(settled.get("opening",0)))
		var arrears := maxi(0,int(settled.get("old_debt",0)))
		var cash := int(settled.cash)-entry-arrears
		var basis := int(settled.get("basis",0))
		var profit := int(settled.price)-int(settled.fee)-entry-basis
		var row := 132
		if settled.sold:
			pair(c,"佣金",GameState.format_money(settled.fee),row,Amber,418,206)
			row+=17
			arrears+=int(settled.price)-int(settled.fee)-int(settled.cash)
		else:
			var owed := int(settled.fee)+int(settled.cash)
			if owed>0:
				pair(c,"另欠",GameState.format_money(owed),row,Amber,418,206)
				row+=17
		if entry>0:
			pair(c,"开场净支",GameState.format_money(entry),row,Amber,418,206)
			row+=17
		if arrears>0:
			pair(c,"抵扣欠款",GameState.format_money(arrears),row,Amber,418,206)
			row+=17
		if basis>0:
			pair(c,"货物成本",GameState.format_money(basis),row,Paper,418,206)
		_divider(c,418,193,206)
		pair(c,"本件净收" if cash>=0 else "本件扣款",GameState.format_money(absi(cash)),208,Mint if cash>=0 else Red,418,206)
		line(c,Loc.t("本件净利")+"  "+("+" if profit>0 else "")+GameState.format_money(profit),416,234,210,Mint if profit>=0 else Red,17)
		if settled.sold:
			line(c,m._props.terms,416,255,210,Red if profit+basis<direct else Mint)
	else:
		if direct>0 and not bid.is_empty():
			var net := current-EstateBusiness.commission_due(a,current)-int(a.get("opening_charge",0))
			var delta := roundi((net-direct)*100.0/direct)
			line(c,Loc.t("比直售")+"  %+d%%"%delta,416,95,210,Mint if delta>=0 else Red,13)
		c.draw_rect(Rect2(416,105,210,24),Color("#302633"))
		line(c,heat,421,122,200,Amber)
		var net_line: String="" if m._shill_reply else m._props.secondary
		if not m._shill_reply and not bid.is_empty() and not a.get("first",false):
			var debt:=int(GameState.business.get("fees",0))
			var cash:=maxi(0,current-EstateBusiness.commission_due(a,current)-debt)
			var cost := int(a.item.get("cost_basis",0))
			if cost>0 and debt==0:
				var margin := cash-cost-int(a.get("opening_charge",0))
				net_line=Loc.t("净利预估")+"  "+("+" if margin>0 else "")+GameState.format_money(margin)
			else:
				net_line=Loc.t("抵欠后实收" if debt>0 else "扣佣后")+"  "+GameState.format_money(cash)
		line(c,net_line,416,245,210,Paper,13)
		var warning:String=m._props.terms
		if (testing or pushing) and not a.get("first",false):
			warning=Loc.t("无人跟价必流拍" if pushing or not a.get("live_floor",false) else "无人跟价12%撤标")+" · "+GameState.format_money(int(a.fee))
		if m._warning.is_empty(): line(c,warning,416,263,210,Red if pushing else Amber,11)
	if not m._warning.is_empty(): line(c,m._warning,416,264,210,Red,11)


func foreground(c: Control) -> void:
	if catalog:
		if gallery.is_empty(): return
		if not gallery.finish.is_empty():
			c.draw_rect(Rect2(191,39,248,21),Color("#110f1abd"))
			line(c,ItemInstance.Finish.caption(gallery.id,gallery.finish),195,54,240,Seal.ink(gallery.finish),13)
		if Loc.t("仅剩一颗，真结局需陈列") in m._props.terms:
			c.draw_rect(Rect2(190,166,250,22),Well)
			line(c,"仅剩一颗，真结局需陈列",194,182,242,Red,12)
		return
	var props = m._props
	if not m.gatehouse:
		# Leave the light path open. A one-pixel shadow keeps the caption legible.
		var active:Dictionary=EstateBusiness.auction().get("item",{})
		if active.has("finish"):
			var f:=ItemInstance.Finish.read(active.def_id,active.finish)
			var tag:=ItemInstance.Finish.caption(active.def_id,f)
			line(c,tag,110,62,182,Well,12)
			line(c,tag,110,60,182,Seal.ink(f),12)
		line(c,props.lot,110,84,182,Well,14)
		line(c,props.lot,110,82,182,Pixel.LIGHT,14)
		return
	booth.foreground(c)


func shortcut(e: InputEvent) -> bool:
	if e.is_echo(): return false
	var code: int = e.keycode if e is InputEventKey else (-1-e.button_index if e is InputEventJoypadButton else 0)
	if not e.is_pressed():
		if held_action==null or code!=held_code: return false
		var target := held_action
		held_action = null
		if target.has_focus() and target.is_visible_in_tree() and not target.disabled and m.phase==held_phase and held_quote==quote():
			target.pressed.emit()
		return true
	if code!=0 and held_action!=null:
		held_action = null
	var keycode: int = e.keycode if e is InputEventKey else 0
	var pad: int = e.button_index if e is InputEventJoypadButton else -1
	var focus: Control = m.get_viewport().gui_get_focus_owner()
	var confirm := keycode in [KEY_E,KEY_ENTER,KEY_KP_ENTER]
	if catalog and confirm and focus==m._museum: return arm(code,m._museum)
	# Confirm the visible choice. Never remap a focused decline / raise to a sale.
	if (confirm or keycode==KEY_SPACE) and focus is Button and m.is_ancestor_of(focus):
		if (m.gatehouse and m.phase in [m.Phase.OFFER,m.Phase.DONE]) or (not m.gatehouse and m.phase==m.Phase.DECIDE):
			return arm(code,focus)
	if m.gatehouse and m.phase==m.Phase.OFFER:
		if m._parcel_mode():
			if pad==JOY_BUTTON_Y:
				m._toggle_lens()
				return true
			if m._experts and focus is LineEdit and e is InputEventKey:
				# Let LineEdit own digits, arrows and Enter. Enter only focuses confirmation.
				return false
			if not m._experts and keycode in [KEY_1,KEY_2,KEY_3]:
				scan(keycode-KEY_1)
				return true
			if m._experts:
				if confirm:
					if focus is Button and (focus in [m._junior,m._senior,booth.cancel,m._evidence] or focus in booth.arrows): return arm(code,focus)
					return arm(code,m._main)
				var direction := 0
				if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
					direction=1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1
				if keycode==KEY_LEFT or pad==JOY_BUTTON_LEFT_SHOULDER: direction=-1
				if keycode==KEY_RIGHT or pad==JOY_BUTTON_RIGHT_SHOULDER: direction=1
				if direction!=0:
					var unit: int=m._price.active_unit
					if e is InputEventMouseButton:
						var local: Vector2=m._price.get_local_mouse_position()
						if Rect2(Vector2.ZERO,m._price.size).has_point(local):
							unit=0 if local.x<70 else (1 if local.x<122 else 2)
					booth.adjust(unit,direction)
					UiFeedback.focus_tick()
					return true
			elif (keycode in [KEY_LEFT,KEY_RIGHT] and not m._card.visible) or pad in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
				m._toggle_lens()
				booth.adjust(1,-1 if keycode==KEY_LEFT or pad==JOY_BUTTON_LEFT_SHOULDER else 1)
				return true
			elif confirm:
				if focus==m._card:
					if keycode==KEY_E: m._toggle_observation()
					else: return false
					return true
				if focus in [m._look,m._lens,m._pass]: return arm(code,focus)
				return arm(code,m._main)
		elif keycode==KEY_H and m._haggle.visible:
			return arm(code,m._haggle)
		if confirm and not m._experts: return arm(code,m._main)
	if m.gatehouse and m.phase==m.Phase.DONE:
		if confirm and focus==m._hold_lot and m._hold_lot.visible: return arm(code,m._hold_lot)
		if confirm and focus==m._close_session and m._close_session.visible: return arm(code,m._close_session)
		if confirm or keycode==KEY_SPACE or pad in [JOY_BUTTON_X,JOY_BUTTON_B]: return arm(code,m._main)
	if catalog:
		if pad==JOY_BUTTON_Y and m._hold_lot.visible: return arm(code,m._hold_lot)
		if focus is LineEdit and keycode!=KEY_E: return false
		if keycode in [KEY_W,KEY_A,KEY_S,KEY_D] and m._shelf.get_child_count()>0:
			var step: int = {KEY_W:-3,KEY_A:-1,KEY_S:3,KEY_D:1}[keycode]
			var at := focus.get_index() if focus!=null and focus.get_parent()==m._shelf else 0
			m._shelf.get_child(clampi(at+step,0,m._shelf.get_child_count()-1)).grab_focus()
			return true
		if confirm and m.phase==m.Phase.WELCOME and m.result.is_empty() and (focus==choose or (focus!=null and focus.get_parent()==m._shelf)):
			m._select_lot(preview)
			return true
		if confirm and m.phase==m.Phase.PREPARE and (keycode==KEY_E or focus==m._main): return arm(code,m._main)
	if not m.gatehouse and m.phase==m.Phase.DECIDE:
		if keycode==KEY_1 or pad==JOY_BUTTON_X: return arm(code,m._shill10)
		if keycode==KEY_2 or pad==JOY_BUTTON_Y: return arm(code,m._shill25)
		if confirm or keycode==KEY_SPACE: return arm(code,m._main)
	return false


func quote() -> int:
	if m._price.visible: return m._price.value()
	return m._bid if m._parcel_mode() else m.offer


func arm(code: int, button: Button) -> bool:
	# An incoming bidder, edited quote or cancelled input invalidates a held action.
	if button.is_visible_in_tree() and not button.disabled:
		held_action = button
		held_code = code
		held_phase = m.phase
		held_quote = quote()
		button.grab_focus()
		UiFeedback.press_tick()
	return true
