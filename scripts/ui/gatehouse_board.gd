extends RefCounted
## The counter and the offer slip share one coordinate system (640 x 360).
## The only item on the felt is the same parcel before and after a bid.
const Art := preload("res://scripts/ui/gatehouse_pixels.gd")
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const PAPER := Color("#f7e5c5")
const DIM := Color("#b6b0aa")
const MINT := Color("#8adbb8")
const RED := Color("#ff998d")
const HUES := ["#b1b3bf","#be965b","#8bc59c","#85bde7","#c491ed","#ffce70","#ef776f"]
var art := Art.new()
var m
var arrows: Array[Button]=[]
var cancel: Button
var last_cost := 0
var hue := PAPER
var item_name := ""
var popup := false
var center_x := 219.0
var find := {}
var reveal_at := -10.0
var glint_at := -10.0
var held_day := 0
var draft := 0
var focus_box := StyleBoxFlat.new()


# Relative to the instant the wrapping opens. A restored receipt has no clock.
const GLINT := .57
const SECOND := .93
const TURN := .62
const IMPACT := .33
enum Beat { NORMAL, TWINS, FLIP, LOSS }
var beat := Beat.NORMAL
var first_quote := 0
var pieces := 1
var last_time := -1.0


func receive(v: Dictionary) -> void:
	reveal_at = -10.0
	last_time = -1.0
	beat = Beat.NORMAL
	glint_at = -10.0
	find = EstateBusiness.find_result(v) if not v.get("first",false) else {}
	pieces = 1 if find.is_empty() else int(v.get("qty",1))
	first_quote = int(v.get("first_resale_at_sale",0))
	if find.is_empty(): return
	if find.gain<=-300: beat=Beat.LOSS
	elif find.gain>0 and find.saved>=find.gain: beat=Beat.FLIP
	elif find.gain>0 and pieces==2: beat=Beat.TWINS


func reveal(now: float) -> void:
	if find.is_empty(): return
	reveal_at = now
	if beat==Beat.TWINS: AudioManager.play_sfx("sfx_coin",-12,0.,0,.86)
	elif beat==Beat.NORMAL:
		if find.big: AudioManager.play_sfx("sfx_curio",-7,.02)
		elif find.gain>0: AudioManager.play_sfx("sfx_coin",-10,.015)


func revealing(now: float) -> bool:
	if reveal_at<0: return false
	match beat:
		Beat.TWINS: return now-reveal_at < SECOND+.87
		Beat.FLIP: return now-reveal_at < TURN+.69
		Beat.LOSS: return now-reveal_at < IMPACT+.62
	return false


# Keep cues out of drawing. Crossing a beat plays it once, even at low FPS.
func advance_reveal(now: float) -> void:
	if reveal_at<0: return
	var t:=now-reveal_at
	match beat:
		Beat.TWINS:
			if last_time<SECOND and t>=SECOND: AudioManager.play_sfx("sfx_counter_twins",-4,0.)
			elif last_time<GLINT and t>=GLINT: AudioManager.play_sfx("sfx_counter_glint",-6,0.)
		Beat.FLIP:
			if last_time<TURN and t>=TURN: AudioManager.play_sfx("sfx_counter_flip",-4,0.)
		Beat.LOSS:
			if last_time<IMPACT and t>=IMPACT: AudioManager.play_sfx("sfx_counter_loss",-4,0.)
	last_time=t


func _quote(t: float) -> int:
	if beat!=Beat.TWINS or t>=SECOND+.38: return find.worth
	return roundi(lerpf(first_quote,find.worth,smoothstep(SECOND,SECOND+.38,t)))


func setup(host) -> void:
	m=host
	m._look.draw.connect(_glint)
	for canvas in [m._stage,m._painting,m._props,m._card,m._view.shadow_item]:
		canvas.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		canvas.material=null
	m._view.shadow_item.material=m._card._material
	m._view.shadow_item.gui_input.connect(_touch)
	m._view.shadow_item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	m._card.size=Vector2(200,188)
	m._advice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	m._advice.add_theme_font_override("font",FONT)
	m._advice.add_theme_color_override("font_color",MINT)
	m._advice.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	m._advice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	m._leave.text="×"
	m._leave.tooltip_text=Loc.t("离席")
	focus_box.bg_color=Color.TRANSPARENT
	focus_box.border_color=Color("#ffde9699")
	focus_box.set_border_width_all(1)
	focus_box.set_corner_radius_all(5)
	m._price.minimum=1
	m._price.position=Vector2(254,130)
	for unit in 3:
		arrows.append(m._price.up[unit])
		arrows.append(m._price.down[unit])
	cancel=m._button("×",Rect2(),m._toggle_lens)
	cancel.tooltip_text=Loc.t("取消")


func _glint() -> void:
	var t:float=m._clock-glint_at
	if t<0 or t>=1.0 or AudioManager.reduce_flash: return
	var extent:=roundi(6*sin(t*PI))
	var at:=Vector2(19,11)
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		m._look.draw_rect(Rect2(at-axis*extent,Vector2.ONE+axis*extent*2),Art.LIGHT)


func _touch(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		var at: Vector2=m._card._art.position+e.position
		m._toggle_observation()
		m._card.examine(at)
		m.get_viewport().set_input_as_handled()


func adjust(unit: int, direction: int) -> void:
	if popup: m._price.adjust(unit,direction)


func _button(b: Button, x: int,y: int,w: int,h: int,role:=0,px:=13) -> void:
	if not b.visible: return
	b.material=null
	b.custom_minimum_size=Vector2.ZERO
	b.clip_text=true
	b.add_theme_font_override("font",FONT)
	b.add_theme_constant_override("outline_size",0)
	b.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	b.add_theme_stylebox_override("focus",focus_box)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var face: String = "pressed" if state=="hover_pressed" else state
		b.add_theme_stylebox_override(state,art.plate(role,face) if role>=0 else StyleBoxEmpty.new())
		var ink := DIM if state=="disabled" else (Color("#271613") if role==1 else PAPER)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",ink)
	b.add_theme_color_override("font_focus_color",Color("#271613") if role==1 else PAPER)
	b.accessibility_name=Loc.t(b.text) if not b.text.is_empty() else b.accessibility_name
	m._view.frame(b,x,y,w,h,px)


func animate(delta: float) -> void:
	var shadow=m._view.shadow_item
	if m._look.visible and m._clock-glint_at<1.: m._look.queue_redraw()
	if not shadow.visible: return
	if m._props.wrapped():
		var t:=clampf(m._props.unveil/m._props.BREAK,0.,1.)
		shadow.material.set_shader_parameter("unseal",t)
		var shake:=0. if AudioManager.reduce_shake else sin(t*TAU*2.)*(1.-t)*3.
		shadow.position.x=roundf(219-100+m._card._art.position.x+shake)
		return
	var target:=126.0 if popup else 219.0
	if m.phase==m.Phase.ARRIVING:
		center_x=target
		shadow.position.y=roundf(m._card.position.y+m._card._art.position.y-96*pow(1.0-m._walk,3))
		shadow.modulate.a=smoothstep(0.0,.65,m._walk)
	else:
		center_x=move_toward(center_x,target,delta*850)
		shadow.position.x=roundf(center_x-100+m._card._art.position.x)
		shadow.modulate.a=1.0


func layout(inspecting: bool, selling: bool) -> void:
	var v:=EstateBusiness.visitor()
	var done: bool=m.phase==m.Phase.DONE
	popup=inspecting and m._experts
	m._speech.hide()
	m._board_title.hide()
	m._day.hide()
	m._board.position=Vector2(447,4)
	m._board.size=Vector2(185,350)
	m._wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	m._view.frame(m._wallet,273,10,124,22,13)
	_button(m._leave,405,10,24,24,3,14)
	m._balance_slip.visible=done and m._balance_slip.visible
	m._view.frame(m._balance_slip,138,320,164,24)
	var card=m._card
	var shadow=m._view.shadow_item
	card.position=Vector2(26 if popup else 119,84)
	if not popup: center_x=219
	shadow.position=card.position+card._art.position
	animate(0.0)
	shadow.mouse_filter=Control.MOUSE_FILTER_STOP if inspecting and not popup and not m._negotiated and card.found.size()<3 else Control.MOUSE_FILTER_IGNORE
	cancel.visible=popup
	_button(cancel,397,98,24,24,3)
	if not v.is_empty() and (selling or m._accepted or m.guest==5):
		item_name=Loc.t(ItemDB.get_item(v.id).name)
		hue=Color(HUES[clampi(ItemDB.get_item_rarity(v.id),0,6)])
		last_cost=int(v.resale_at_sale) if v.has("resale_at_sale") else EstateBusiness.resale_value(v.id)
	if inspecting:
		_offer(v)
	elif selling:
		m._haggle.disabled=m._view.stock==0
		_button(m._haggle,458,253,164,34,2)
		_button(m._pass,458,297,58,38)
		_button(m._main,520,297,102,38,1)
	elif done:
		held_day = EstateBusiness.next_auction_day() if m._hold_lot.visible and m._hold_lot.text=="取消待拍" else 0
		m._main.text="下一件" if m._has_next_guest() else "查看日结"
		_button(m._close_session,458,260,164,32,2)
		_button(m._hold_lot,458,301,82,38)
		_button(m._main,544 if m._hold_lot.visible else 458,301,78 if m._hold_lot.visible else 164,38,1)
	else:
		m._main.text="查看来货"
		_button(m._main,458,276,164,42,1,16)
		_button(m._skip_entry,458,276,164,42)


func _offer(v: Dictionary) -> void:
	var card=m._card
	m._look.visible=not popup and not m._negotiated and card.found.size()<3
	m._look.text=""
	m._look.icon=art.icons[0]
	m._look.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	m._look.accessibility_name=Loc.t("查验物痕")
	var first_look: bool = m._look.visible and card.found.is_empty()
	_button(m._look,352,225,48,48,1 if first_look else 3)
	m._look.add_theme_constant_override("icon_max_width",28)
	m._pass.visible=not popup
	m._pass.text="放弃"
	m._lens.visible=not popup
	m._lens.text="出价"
	m._lens.tooltip_text=Loc.t("我的出价")
	m._main.text="照价收下"
	if popup: m._main.text="确认出价" if m._bid==m.offer else "递交还价"
	m._evidence.visible=popup and m._evidence.visible
	_button(m._evidence,275,266,134,25,3,11)
	if popup:
		_button(m._main,268,223,147,39,1,16)
		for i in 2:
			var b: Button=[m._junior,m._senior][i]
			b.icon=art.icons[2+i]
			b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("h_separation",4)
			var fee:=EstateBusiness.appraisal_fee(m.offer,i+1)
			var costly: bool=fee>m.offer and not v.get("first",false)
			b.disabled=m._negotiated or GameState.gold<fee or (i==0 and card.found.size()>=3)
			var caption: String=["初级鉴定","高级鉴定"][i]
			if m._confirm_tier==i+1: caption="确认付费"
			b.text=Loc.t(caption)+"  "+GameState.format_money(fee)
			b.tooltip_text=Loc.t("物痕已查完" if i==0 and card.found.size()>=3 else ("钱币不足" if GameState.gold<fee else ("定位下一处物痕" if i==0 else "估算回收区间")))
			_button(b,456,224+56*i,168,36,2 if costly else 0,12)
		if m._main.disabled: m._main.tooltip_text=m._props.aside
	else:
		_button(m._main,458,229,164,44,0 if m._look.visible else 1,15)
		_button(m._lens,458,284,80,42,1 if m._look.visible and not first_look else 0,15)
		_button(m._pass,542 if m._lens.visible else 458,284,80 if m._lens.visible else 164,42,0,15)
	m._advice.visible=int(v.get("expert",0))>0
	if m._advice.visible:
		m._advice.text=m._insight(v)
		m._advice.position=Vector2(4,223 if popup else 185)
		m._advice.size=Vector2(177,69 if popup else 38)
		m._advice.add_theme_font_size_override("font_size",11 if popup else 10)


func _text(c: Control,s: String,y: int,px:=12,ink:=PAPER) -> void:
	m._view.line(c,s,454,y,172,ink,px)


func _divider(c: Control, y: int) -> void:
	c.draw_rect(Rect2(455,y,170,1),Color("#92714d"))
	c.draw_rect(Rect2(532,y-1,16,3),Art.PANEL)
	for i in 4: c.draw_rect(Rect2(540-i,y+i-3,i*2+1,7-i*2),Art.GOLD)


func _price(c: Control,x: int,y: int,amount: int,spacing: int,scale: int) -> void:
	var digits: Array[int]=[amount/100,amount/10%10,amount%10]
	for i in 3:
		var cx:=x+spacing*i
		var side:=13*scale
		c.draw_texture_rect(art.coins[i],Rect2(cx-side,y-7*scale,side,14*scale),false)
		m._view.line(c,str(digits[i]),cx+1,y+scale*4,spacing-side-1,PAPER,12*scale,HORIZONTAL_ALIGNMENT_LEFT)


func draw(c: Control) -> void:
	c.draw_texture(art.table,Vector2.ZERO)
	for info in [[2,35,19],[1,66,5],[0,81,16],[2,139,18],[1,181,10]]:
		c.draw_texture_rect(art.coins[info[0]],Rect2(info[1],info[2],26,28),false)
	var v:=EstateBusiness.visitor()
	_text(c,"回收小屋",38,20)
	var n:=int(v.get("number",1))
	_text(c,Loc.t("第 %d 件 / 共 %d 件")%[n,1 if v.get("first",false) else EstateBusiness.VISITS_PER_DAY],61,12)
	_divider(c,75)
	if m.phase==m.Phase.OFFER:
		if m.guest==5: _request(c,v)
		else: _appraisal(c,v)
	elif m.phase==m.Phase.DONE or (m.phase==m.Phase.LEAVING and not m._props.wrapped() and not find.is_empty()):
		_receipt(c,v)
	elif m.phase==m.Phase.PREPARE:
		_text(c,m._warning if not m._warning.is_empty() else m.result,190,12,RED)


func _appraisal(c: Control,v: Dictionary) -> void:
	_text(c,"还价" if m._negotiated else "要价",106,15)
	_price(c,486,131,m.offer,54,2)
	var n: int=m._card.found.size()
	_text(c,"剩余查验",163,13,DIM)
	for i in 3:
		var filled: bool=i>=n and not m._negotiated
		var x:=516+24*i
		for j in range(-6,7):
			var w:=6-absi(j)
			c.draw_rect(Rect2(x-w,181+j,w*2+1,1),Art.GOLD if filled else Color("#465365"))
			if w>1: c.draw_rect(Rect2(x-w+1,181+j,w*2-1,1),Color("#ffdf68") if filled else Art.PANEL)
	var expert:=int(v.get("expert",0))
	if popup:
		c.draw_rect(Rect2(256,100,177,205 if m._evidence.visible else 179),Color("#060912aa"))
		c.draw_style_box(art.plate(3,"normal"),Rect2(251,91,178,208 if m._evidence.visible else 182))
		m._view.line(c,"我的出价",263,120,135,PAPER,16)
		if m._negotiated and not expert:
			_text(c,"最后报价",250,14,Art.LIGHT)
		elif expert==0:
			_text(c,"费用高于要价" if m._confirm_tier else "每件限鉴定一次，费用不退",211,10,RED if m._confirm_tier else DIM)
			_text(c,"物痕已查完" if n>=3 else "定位下一处物痕",273,10,DIM)
			_text(c,"估算回收区间",330,10,DIM)
		else:
			_text(c,Loc.t("已付鉴定费")+"  "+GameState.format_money(int(v.get("expert_fee",0))),215,12,Art.LIGHT)
		if not v.get("first",false) and m._bid>0:
			var risk: int=m._view.risk(v)
			if m._negotiated and m._bid<m.offer:
				m._view.line(c,"最后还价 · 不接受就离开",258,217,164,RED,10)
			elif m._bid<m.offer:
				var tint: Color=[MINT,Art.LIGHT,RED][risk]
				m._view.line(c,Loc.t("走单风险")+" · "+Loc.t(["低","中","高"][risk]),262,218,110,tint,10)
				for i in 7:
					var filled: bool = i<clampi(ceili(20.*(1.-float(m._bid)/maxi(1,m.offer))),1,7)
					c.draw_rect(Rect2(375+i*5,217-i,4,2+i),tint if filled else DIM.darkened(.62))
	if n>=2 and EstateBusiness.keep_component(v.id):
		m._view.line(c,"修复图上有这件",36,72,182 if popup else 364,Art.LIGHT,12)
	# Keep clues on the felt, even while the offer slip is open.
	if n>0:
		var hints:=PackedStringArray()
		for i in m._card.found: hints.append(Loc.t(m._card.clue_for(i)))
		m._view.line(c," · ".join(hints),36,288,182 if popup else 314,MINT,11)
	if expert==0 and not popup and n==2 and not m._negotiated:
		var patient:=float(v.get("patience",.515))
		var change: String="可能涨价" if patient>.55 else ("可能松口" if patient<.47 else "要价稳定")
		_text(c,Loc.t("再查")+" · "+Loc.t(change),211,11,RED if patient>.55 else MINT)
	var note: String=m._warning
	if note.is_empty() and v.get("creditable",false): note=m._props.aside
	if note.is_empty() and m._main.disabled: note=m._props.aside
	if note.is_empty(): note=m._props.caution
	if note.is_empty() and v.has("old_offer") and v.old_offer!=m.offer:
		note=GameState.format_money(v.old_offer)+" → "+GameState.format_money(m.offer)
	if note.is_empty() and n>=2 and v.qty>1: note=Loc.t("成对 · ×2")
	if not note.is_empty(): m._view.line(c,note,62,335,310,Art.LIGHT,12)


func _request(c: Control,v: Dictionary) -> void:
	_text(c,"来客求购",101,14,DIM)
	_text(c,item_name,125,15,hue)
	var supply: Dictionary=m._view.supply
	var from := Loc.t(supply.source if m._view.stock>0 else "库存")+" ×%d"%m._view.stock
	if supply.held>0: from+="   "+Loc.t("待拍")+" ×%d"%supply.held
	_text(c,from,146,12,Art.LIGHT if supply.held>0 else PAPER)
	_price(c,486,173,m.offer,54,2)
	var rate:=roundi((m.offer-last_cost)*100.0/maxi(last_cost,1))
	_text(c,Loc.t("比直售")+" %+d%%"%rate,205,13,MINT if rate>=0 else RED)
	_text(c,m._warning if not m._warning.is_empty() else Loc.t("耐心")+"  %d/3"%(3-EstateBusiness.buyer_round(v)),234,12,DIM)


func _receipt(c: Control,v: Dictionary) -> void:
	if not m._accepted:
		if m._has_next_guest() and not v.get("first",false):
			var remaining:=maxi(0,EstateBusiness.VISITS_PER_DAY-int(v.get("number",1)))
			# A torn queue ticket on the felt. No button bevel here.
			c.draw_rect(Rect2(149,141,148,68),Color("#07141688"))
			c.draw_rect(Rect2(146,137,148,68),Color("#b3986d"))
			c.draw_rect(Rect2(147,138,146,65),Color("#e1c89d"))
			for i in range(0,148,4):
				c.draw_rect(Rect2(146+i,203,2,2),Color("#112e2b"))
				c.draw_rect(Rect2(146+i,166,2,1),Color("#a38158"))
			InventorySkin.corners(c,Rect2(150,141,140,58),Color("#85653f"))
			m._view.line(c,m.result,152,158,136,Color("#574331"),12)
			m._view.line(c,Loc.t("余 %d 位")%remaining,152,190,136,Color("#402c20"),16)
		else: _text(c,m.result,157,13)
		if v.get("expert_fee",0)>0: _text(c,Loc.t("鉴定费")+" −"+GameState.format_money(v.expert_fee),188,12,RED)
		_text(c,m._warning,226,11,RED)
		return
	var fee:=int(v.get("expert_fee",0))
	var bought: bool=m.guest!=5
	var worth:=int(v.get("resale_at_sale",0)) if bought else last_cost
	var delta: int=worth-m.offer-fee if bought else m.offer-worth
	var accent:=MINT if delta>=0 else RED
	var t:float=m._clock-reveal_at
	var single:=beat==Beat.TWINS and t<SECOND
	if beat==Beat.TWINS: worth=_quote(t)
	_text(c,item_name+(" ×2" if v.qty>1 and not single else ""),102,15,hue)
	var valuation:="单件估值" if single else "商人回收"
	for i in 3:
		if i==1 and fee==0: continue
		if i==2 and beat==Beat.LOSS and t<IMPACT: continue
		m._view.pair(c,["成交价","鉴定费",valuation][i],GameState.format_money([m.offer,fee,worth][i]),127+19*i,PAPER,462,156)
	_divider(c,176)
	if bought and not find.is_empty():
		_text(c,"总支出",197,12,DIM)
		_text(c,GameState.format_money(find.paid),225,18,Art.LIGHT)
	else:
		_text(c,"预估差额" if bought else "比直售",197,12,DIM)
		_text(c,("+" if delta>=0 else "−")+GameState.format_money(absi(delta)),225,20,accent)
	var note:=Loc.t("已收入仓库" if bought else "已收款")
	for item in GameState.home_parcels:
		if item.uid in v.get("delivered",[]): note=Loc.t("已送至包裹架")
	if m.phase==m.Phase.DONE and held_day>0: note+=" · "+Loc.t("第 %d 天上拍")%held_day
	_text(c,note if m._warning.is_empty() else m._warning,248,11,DIM if m._warning.is_empty() else RED)


func foreground(c: Control) -> void:
	if m.phase==m.Phase.PREPARE:
		if m.result.is_empty(): m._view.picture(c,m.PARCEL,Rect2(170,129,100,100))
		return
	if (m.phase==m.Phase.OFFER and m.guest==5) or m._accepted:
		var props=m._props
		if props.wrapped(): return
		var t:float = m._clock-reveal_at
		var calm:bool = AudioManager.reduce_flash or AudioManager.reduce_shake
		match beat:
			Beat.TWINS:
				_twins(c,t,calm)
				return
			Beat.FLIP:
				_flip(c,t,calm)
				return
			Beat.LOSS:
				_loss(c,t,calm)
				return
		var pop:float = 0.0 if calm else sin(PI*clampf(t/.32,0.,1.))
		var good:bool = not find.is_empty() and find.gain>0
		var rich:bool = good and find.big
		var tint:Color = Art.GOLD if rich else hue
		var size:=roundi((155 if good else 180)+pop*(16 if rich else 6))
		var r:=Rect2(220-size/2,175-size/2,size,size)
		var center:=Vector2(220,175)
		for i in 10:
			c.draw_circle(center,101-i*9,Color(tint,.058 if rich else .033))
		if rich: _sun(c,center,t,calm)
		if pieces==2: _pair(c,1.,0.)
		else: m._view.picture(c,props.object,r)
		if good:
			if not calm and t<.56: props._burst(center,clampf(t/.56,0.,1.),tint,130 if rich else 96)
			_seal(c,t,calm,rich)
		elif not find.is_empty():
			var change:=Loc.t("预估差额")+"  "+GameState.format_money(find.gain)
			m._view.line(c,change,70,286,300,RED if find.gain<0 else PAPER,15)
		if not find.is_empty() and pieces==1 and m._card.stock>=0 and m._card.found.size()>0 and t>.61:
			# Echo one inspected mark after identification. No extra input or popup.
			var tag:=Loc.t(m._card.clue_for(m._card.found.back()))
			m._view.line(c,tag,26,183,102,DIM,11)
			if find.saved>0:
				m._view.line(c,Loc.t("省下")+" "+GameState.format_money(find.saved),311,183,97,MINT,11)


# The halo is timed from the persisted reveal, never from the incoming item's rarity.
func _sun(c: Control,center: Vector2,t: float,calm: bool) -> void:
	var progress:=1. if calm else smoothstep(.0,.23,t)
	var arc:=0. if calm else .24*smoothstep(0.,1.2,t)
	var strength:=.13 if calm else .13+.21*(1.-smoothstep(.16,.82,t))
	for i in 28:
		var angle:=i*TAU/28.+arc
		var axis:=Vector2.from_angle(angle)
		var edge:=axis.orthogonal()
		var length:float=(104 if i%2==0 else 82)*progress
		if length<3: return
		var tip:=center+axis*length
		var base:=center+axis*10
		var pts:=PackedVector2Array([base,(tip+edge*5).round(),(tip-edge*5).round()])
		c.draw_colored_polygon(pts,Color(Art.GOLD,strength))
	if calm or t>=1.32: return
	for i in 14:
		var flight:=clampf((t-.10-(i%4)*.052)/.98,0.,1.)
		var x:=roundi(center.x+(1 if i%2 else -1)*(25+(77+i*3)*sqrt(flight)))
		var y:=roundi(195+flight*76-sin(PI*flight)*(80+i%5*21))
		var w:=2+roundi(11*absf(cos(flight*TAU*2+i)))
		c.draw_texture_rect(art.coins[1 if i%3==0 else 0],Rect2(x-w/2,y,w,14),false,Color(1,1,1,1.-smoothstep(.65,1.,flight)))


func _seal(c: Control,t: float,calm: bool,rich: bool) -> void:
	if not calm and t<.12: return
	var progress:=1.0 if calm else smoothstep(.12,.52,t)
	var amount:=roundi(int(find.gain)*progress)
	var ink:Color=Art.LIGHT if rich else MINT
	var baseline:=284 if calm else 284+roundi((1.-progress)*8)
	var label:=Loc.t("预估差额")+"  +"+GameState.format_money(amount)
	_band(c,label,baseline,ink)
	_stamp(c,t,calm,rich,find.stamp,ink)


func _band(c: Control,label: String,baseline: int,ink: Color) -> void:
	c.draw_rect(Rect2(126,baseline-20,188,26),Color("#0c191dee"))
	for y in [baseline-20,baseline+6]:
		c.draw_rect(Rect2(127,y,186,1),ink)
	m._view.line(c,label,128,baseline,184,ink,17)


func _stamp(c: Control,t: float,calm: bool,rich: bool,caption: String,ink: Color) -> void:
	if not calm and t<.46: return
	var drop:=0. if calm else 1.-smoothstep(.46,.62,t)
	var px:=roundi((21 if rich else 17)+drop*8.)
	var y:=88-roundi(drop*6)
	var stamp:=Loc.t(caption)
	var span:=mini(160,roundi(FONT.get_string_size(stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5))
	for side in [-1,1]:
		var x:int=220+side*(span+15)
		for i in 6:
			c.draw_rect(Rect2(x-i,y-14+i,i*2+1,11-2*i),ink)
	m._view.line(c,stamp,43,y+2,354,Color("#101015"),px)
	m._view.line(c,stamp,43,y,354,ink,px)


func _piece(c: Control,at: Vector2,side: int,shade:=Color.WHITE) -> void:
	var r:=Rect2((at-Vector2.ONE*side*.5).round(),Vector2.ONE*side)
	m._view.picture(c,m._props.object,Rect2(r.position+Vector2(1,4),r.size),Color("#0a0c1699"))
	m._view.picture(c,m._props.object,r,shade)


func _pair(c: Control,spread: float,lift: float) -> void:
	# The new piece comes out from behind the first and lands on its right.
	var right:=Vector2(220+85*spread,177-40*lift).round()
	var left:=Vector2(220-85*spread,177+4*lift).round()
	_piece(c,right,roundi(148+13*lift))
	_piece(c,left,148)


func _spark(c: Control,at: Vector2,radius: int,ink: Color) -> void:
	for i in radius:
		var half:=roundi(radius*.32*pow(1.-float(i)/radius,3))
		c.draw_rect(Rect2(at.x-half,at.y-i,half*2+1,2*i+1),ink)


func _twins(c: Control,t: float,calm: bool) -> void:
	var center:=Vector2(220,177)
	var elapsed:=t-SECOND
	if elapsed<0:
		var light:=smoothstep(GLINT,SECOND,t)
		for i in 9:
			c.draw_circle(center,90-9*i,Color(hue.lerp(Art.LIGHT,light),.035+.055*light))
		if light>0 and not calm:
			for i in 12:
				var axis:=Vector2.from_angle(i*TAU/12.)
				var tip:=center+axis*(49+light*(33+i%3*7))
				c.draw_line((center+axis*24).round(),tip.round(),Color(Art.LIGHT,light*.65),2.)
		_piece(c,center,148 if calm else 148+roundi(7*sin(PI*clampf(t/.3,0.,1.))-8*light))
		if not calm: _spark(c,Vector2(259,128),roundi(17*light),Art.LIGHT)
		if t>.12: _band(c,Loc.t("单件估值")+"  "+GameState.format_money(first_quote),284,PAPER)
		return
	var spread:=1. if calm else 1.-pow(1.-clampf(elapsed/.36,0.,1.),3.)
	var lift:=0. if calm else sin(PI*clampf(elapsed/.36,0.,1.))
	for side in [-1,1]:
		var pos:=center+Vector2(roundf(side*85*spread),0)
		for i in 8: c.draw_circle(pos,84-i*10,Color(Art.GOLD,.068))
	_sun(c,center,elapsed,calm)
	_pair(c,spread,lift)
	if not calm and elapsed<.88:
		for side in [-1,1]:
			var crest:=Vector2(220+side*85,177)
			if elapsed<.53: m._props._burst(crest,elapsed/.53,Art.LIGHT,92)
			for i in 5:
				var u:=clampf((elapsed-.1*i)/.47,0.,1.)
				var angle:=i*2.4+.23
				_spark(c,(crest+Vector2.from_angle(angle)*(60+u*25)).round(),roundi(9*sin(u*PI)),Art.LIGHT)
	if elapsed<.62:
		_band(c,Loc.t("合计估值")+"  "+GameState.format_money(_quote(t)),284,Art.LIGHT)
	else:
		_band(c,Loc.t("预估差额")+"  +"+GameState.format_money(find.gain),284,Art.LIGHT)
		_stamp(c,elapsed-.16,calm,true,find.stamp,Art.LIGHT)


func _flip(c: Control,t: float,calm: bool) -> void:
	var elapsed:=t-TURN
	var sweep:=smoothstep(0.,.3,elapsed)
	var ink:=RED.lerp(MINT,sweep)
	var center:=Vector2(220,184)
	for i in 10: c.draw_circle(center,94-8*i,Color(ink,.053))
	if pieces==2: _pair(c,1.,0.)
	else: _piece(c,center,137 if calm else 137+roundi(14*sin(sweep*PI)))
	if elapsed<.27:
		var original:int=find.gain-find.saved
		_band(c,Loc.t("按原价收")+"  "+GameState.format_money(original),284,RED if original<0 else PAPER)
		if calm or elapsed<0: return
	if not calm and elapsed<.46:
		var u:=clampf(elapsed/.23,0.,1.)
		var x:=roundi(130+180*u)
		if elapsed<.27:
			c.draw_rect(Rect2(130,276,x-130,2),MINT)
			_spark(c,Vector2(x,276),7,Art.LIGHT)
		for i in 9:
			var path:=clampf((elapsed-i*.018)/.29,0.,1.)
			var y:=roundi(258-138*sin(PI*path))
			var width:=roundi(14*absf(sin(path*TAU)))
			if width>0:
				c.draw_texture_rect(art.coins[i%2],Rect2(roundi(105+222*path),y,width,15),false)
	if not calm and elapsed<.27: return
	var amount:=roundi(find.gain*(1. if calm else smoothstep(.27,.49,elapsed)))
	_band(c,Loc.t("预估差额")+"  +"+GameState.format_money(amount),284,MINT)
	_stamp(c,elapsed,calm,false,find.stamp,MINT)
	var saved:=Loc.t("省下")+" "+GameState.format_money(find.saved)
	m._view.line(c,saved,102,108,236,Art.INK,12)
	m._view.line(c,saved,102,106,236,Art.LIGHT,12)


func _loss(c: Control,t: float,calm: bool) -> void:
	var elapsed:=t-IMPACT
	var drop:=1. if calm else pow(clampf(t/IMPACT,0.,1.),3.)
	var kick:=0. if calm else sin(PI*clampf(elapsed/.21,0.,1.))
	var center:=Vector2(220,roundf(144+33*drop-9*kick))
	var strength:=.0 if elapsed<0 else .06
	if not calm and elapsed>=0: strength+=.08*(1.-smoothstep(0.,.35,elapsed))
	for i in 9: c.draw_circle(center,96-9*i,Color(Color("#c24838"),strength))
	if pieces==2: _pair(c,1.,0.)
	else: _piece(c,center,143+roundi(13*(1.-drop)),Color.WHITE.lerp(Color("#dda6a1"),drop))
	if elapsed<0: return
	if not calm and elapsed<.64:
		# The coin splits, the merchandise stays intact.
		var u:=clampf(elapsed/.64,0.,1.)
		for side in [-1,1]:
			var x:=roundi(220+side*(84+56*sqrt(u)))
			var y:=roundi(208+u*51-64*sin(PI*u))
			var src:=Rect2(0 if side<0 else 6,0,6 if side<0 else 7,14)
			c.draw_texture_rect_region(art.coins[0],Rect2(x-10,y,src.size.x*3,42),src,Color(1,1,1,1.-smoothstep(.56,1.,u)))
			for i in 11:
				var dx:int=side*roundi(62+(35+6*i)*sqrt(u))
				var dy:=roundi(219+42*u-(28+i%5*14)*sin(PI*u))
				c.draw_rect(Rect2(220+dx,dy,2+i%3,3),Color(RED if i%2 else Art.LIGHT,1.-u))
	var amount:=roundi(find.gain*(1. if calm else smoothstep(0.,.32,elapsed)))
	_band(c,Loc.t("预估差额")+"  "+GameState.format_money(amount),284+roundi(5*kick),RED)
	_stamp(c,elapsed+.13,calm,true,"看走眼",RED)
