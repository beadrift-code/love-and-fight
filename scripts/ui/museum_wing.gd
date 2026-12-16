extends "res://scripts/ui/terrace_stage.gd"
## The replica salon never owns an ItemInstance. This room moves a selected UID
## into a physical case only after the visitor confirms the trade-off.
const Room := preload("res://scripts/ui/salon_stage.gd")
const Salon := Room.Salon
const Desk := preload("res://scripts/ui/estate_desk.gd")
const Seal := preload("res://scripts/ui/clock_seal.gd")
const Finish := ItemInstance.Finish
const GOLD := Color("#ffcf76")
const PAPER := Color("#ffedcd")
const MINT := Color("#87e4d1")
const SHADOW := Color("#11121ef5")
const MID := [135,320,505]
const TONES := [Color("#77d6fd"),Color("#ffba69"),Color("#cb9fff")]
var art:Array[Texture2D]=[]
var cases:Array[Button]=[]
var back_button:Button
var inspect:Button
signal consign_requested(uid: int)
var consign:Button
var action:Button
var previous:Button
var following:Button
var choice:=0
var copies:Array=[]
var index:=0
var mounted:=false
var looking:=false
var selected_work:ItemInstance
var offer:=0
var extra:=0
var total:=0
var note:=""
var burst:=-1.
var lifting:=false
var calm:=false
var case_items:Dictionary
var last_case:=-1
var preview:Control
@onready var hall=get_parent()


func _ready()->void:
	super._ready()
	mouse_filter=MOUSE_FILTER_STOP
	size=Vector2(640,360)
	var host=hall.host
	for i in 3:
		art.append(InventorySkin.item_preview(Salon.ORIGINALS[i]))
		var b:Button=host._invisible(self,Rect2(MID[i]-84,66,168,221),_select.bind(i))
		b.accessibility_name=Loc.t(ItemDB.get_item(Salon.ORIGINALS[i]).name)
		b.focus_mode=FOCUS_ALL
		b.focus_entered.connect(func():
			if UiFeedback.navigating and not looking and choice!=i: _select(i))
		cases.append(b)
	back_button=host._button(self,"返回",Rect2(557,13,65,24),back)
	consign=host._button(self,"送拍",Rect2(310,308,76,32),_consign)
	previous=host._button(self,"‹",Rect2(235,308,30,32),_step.bind(-1))
	following=host._button(self,"›",Rect2(271,308,30,32),_step.bind(1))
	inspect=host._button(self,"检视",Rect2(394,308,89,32),_inspect)
	action=host._button(self,"陈列原作",Rect2(490,308,130,32),_action,true)
	preview=Control.new()
	preview.mouse_filter=MOUSE_FILTER_IGNORE
	preview.size=size
	add_child(preview)
	preview.draw.connect(_paint_detail)
	hide()


func enter(id:="",uid:=0)->void:
	if not Salon.owned("museum"):return
	calm=AudioManager.reduce_flash or AudioManager.reduce_shake
	burst=-1
	last_case=-1
	looking=false
	hall.bars.hide()
	hall.stage.hide()
	show()
	var slot:=Salon.ORIGINALS.find(id)
	if slot<0:
		for i in 3:
			var key:String=Salon.ORIGINALS[i]
			if not Salon.originals().has(key) and not Salon.candidates(key).is_empty():
				slot=i
				break
	_select(maxi(slot,0),uid)
	cases[choice].grab_focus()
	if uid>0 and not mounted and selected_work!=null and selected_work.uid==uid: _inspect()


func _select(i:int,uid:=0)->void:
	if looking:return
	choice=i
	case_items=Salon.originals().duplicate(true)
	total=Salon.load_bonus()
	var id:String=Salon.ORIGINALS[i]
	mounted=case_items.has(id)
	copies=[ItemInstance.from_dict(case_items[id])] if mounted else Salon.candidates(id)
	index=0
	for k in copies.size():
		if copies[k].uid==uid:index=k
	note=""
	_refresh()


func _step(direction:int)->void:
	if copies.size()<2:return
	index=posmod(index+direction,copies.size())
	AudioManager.play_sfx("sfx_page",-8)
	_refresh()


func _refresh()->void:
	selected_work=null if copies.is_empty() else copies[index]
	offer=EstateBusiness.direct_offer(selected_work) if selected_work!=null else 0
	extra=Salon.strength(selected_work.finish) if selected_work!=null else 0
	if selected_work!=null and case_items.size()==(3 if mounted else 2): extra+=Salon.TRIO
	for b in cases: b.visible=not looking
	previous.visible=copies.size()>1
	following.visible=previous.visible
	consign.visible=not mounted and selected_work!=null and EstateBusiness.is_auctionable(selected_work) and not EstateBusiness.auction().get("active",false) and not EstateBusiness.is_foreclosed()
	inspect.text="取消" if looking else "检视"
	inspect.disabled=selected_work==null
	action.text=("确认取回" if mounted else "确认陈列") if looking else ("取回原作" if mounted else "陈列原作")
	action.disabled=selected_work==null
	preview.visible=looking
	preview.queue_redraw()
	queue_redraw()


func _consign()->void:
	if not consign.is_visible_in_tree() or selected_work==null or mounted:return
	var uid:=selected_work.uid
	if EstateBusiness.lots().any(func(item):return item.uid==uid):
		consign_requested.emit(uid)
	else:
		_select(choice)
		note=Loc.t("展品已变动")


func _inspect()->void:
	if selected_work==null:return
	looking=not looking
	_refresh()
	AudioManager.play_sfx("sfx_page",-6)
	if looking: inspect.grab_focus()
	else: cases[choice].grab_focus()


func back()->void:
	if looking:
		_inspect()
		return
	hide()
	hall.stage.show()
	hall.bars.show()
	hall._refresh()
	hall.wing_button.grab_focus()


func _action()->void:
	if selected_work==null:return
	if not looking:
		_inspect()
		return
	var uid:=selected_work.uid
	var remove:=mounted
	var error:=Salon.change_display(selected_work.def_id,uid,remove)
	looking=false
	_select(choice,uid)
	cases[choice].grab_focus()
	if not error.is_empty():
		note=Loc.t(error)
		AudioManager.play_sfx("sfx_reject",-6)
		return
	last_case=choice
	lifting=not remove
	burst=0.
	if remove:
		var mailed:=GameState.home_parcels.any(func(it):return it.uid==uid)
		note=Loc.t("已送至包裹架" if mailed else "已收入仓库")+" · "+Loc.t("已标为待拍")
	AudioManager.play_sfx("sfx_clock_latch",-6,.01,0,.84 if remove else 1.)


func _process(delta:float)->void:
	if not is_visible_in_tree():return
	t+=delta
	if burst>=0:
		var a:=burst
		burst+=delta
		if lifting:
			if a<.44 and burst>=.44: AudioManager.play_sfx("sfx_clock_glass",-7,0,0,[.89,1.,1.19][last_case])
			if case_items.size()==3 and a<1.25 and burst>=1.25: AudioManager.play_sfx("sfx_clock_seal",-4,0,0)
		if burst>3.7:burst=-1.
	queue_redraw()


func _text(c:Control,s:String,x:int,y:int,w:int,px:int,ink:Color,align:=HORIZONTAL_ALIGNMENT_CENTER)->void:
	var width:=Desk.FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var k:=mini(px,floori(w*px/maxf(1,width)))
	c.draw_string_outline(Desk.FONT,Vector2(x,y),s,align,w,k,3,Color("#0a0814"))
	c.draw_string(Desk.FONT,Vector2(x,y),s,align,w,k,ink)


func _rail(c:Control,r:Rect2)->void:
	c.draw_rect(r,SHADOW)
	InventorySkin.step_frame(c,r.grow(-1),Color("#926a41"))
	c.draw_rect(r.grow(-4),Color("#464054"),false,1)


func _kg(amount:int)->String:
	return Loc.t("负重")+" %+.1f kg"%(amount*.1)


func _draw()->void:
	draw_texture_rect(Room.ROOM,Rect2(0,0,640,360),false,Color("#b6acda"))
	draw_rect(Rect2(0,0,640,360),Color("#0c0e2480"))
	for x in [44,595]: _halo(Vector2(x,130),80,Color(1,.58,.26,.29))
	for i in 3:_cabinet(i)
	if case_items.size()==3:_constellation()
	_rail(self,Rect2(8,5,624,40))
	_text(self,Loc.t("铭文原作厅"),21,31,132,17,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	_text(self,"%d / 3"%case_items.size(),152,30,49,13,PAPER)
	var complete:=case_items.size()==3
	_text(self,Loc.t("三印共鸣" if complete else "集齐三印")+"  +0.5 kg",206,30,184,12,GOLD if complete else Desk.QUIET)
	_text(self,_kg(total),393,31,152,14,MINT)
	_rail(self,Rect2(8,296,624,56))
	var id:String=Salon.ORIGINALS[choice]
	var caption:=Loc.t(ItemDB.get_item(id).name)
	if selected_work!=null:caption+=" · "+Loc.t(Finish.TITLES[int(selected_work.finish.grade)])
	if copies.size()>1:caption+="   %d/%d"%[index+1,copies.size()]
	var width:=205 if copies.size()>1 else 281
	_text(self,caption,21,319,width,15,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	var hint:=Loc.t("钟楼修复 · 寻找隐藏铭文")
	if selected_work!=null:
		var delta:=(-extra if mounted else extra)*.1
		if looking:
			var current:=GameState.get_max_carry_kg()
			hint=Loc.t("负重上限")+"  %.1f → %.1f kg"%[current,current+delta]
		else:
			hint=Loc.t("商人回收")+" "+GameState.format_money(offer)+"    "+Loc.t("取回" if mounted else "陈列")+" %+.1f kg"%delta
	_text(self,note if note!="" and not looking else hint,21,339,width,12,Desk.QUIET if selected_work==null else MINT,HORIZONTAL_ALIGNMENT_LEFT)


func _cabinet(i:int)->void:
	var id:String=Salon.ORIGINALS[i]
	var occupied:=case_items.has(id)
	var x:int=MID[i]
	var focus:=i==choice
	var pulse:=0. if calm else sin(t*2+i)
	var tone:Color=TONES[i]
	var age:float=burst if i==last_case and burst>=0. else 8.
	var lift:=smoothstep(.02,.56,age) if lifting else 1.
	var base:=Vector2(x,254)
	var center:=Vector2(x,166)
	var tint:=GOLD if focus else Color("#77667a")
	if occupied or focus:
		draw_colored_polygon(PackedVector2Array([Vector2(x-9,45),Vector2(x+9,45),base+Vector2(68,0),base-Vector2(68,0)]),Color(tone,.12 if focus else .066))
		_halo(center,106,Color(tone,.46 if occupied else .13))
	draw_texture_rect_region(SHEET,Rect2(x-92,74,184,184),Rect2(336,0,336,336),Color.WHITE if occupied else Color("#948aa9"))
	var a:Texture2D=art[i]
	var span:=(a.get_size()*86/maxf(a.get_width(),a.get_height())).round()
	if not calm:center.y+=roundf(2*pulse+30*(1-lift))
	if occupied:
		_halo(center,58,Color(tone,.49))
		draw_texture_rect(a,Rect2((center-span*.5).round(),span),false,Color(Color.WHITE,lift))
		for j in 13:
			var angle:=j*2.4+t*.35
			_spark(center+Vector2(48*cos(angle),36*sin(angle)),Color(tone,.55+.35*sin(t*3+j)),j%3)
		if not calm and age<1.4:
			_halo(center,90,Color(GOLD,.64*sin(age/1.4*PI)))
			for j in 26:
				var u:=clampf((age-.22-j*.009)/.9,0.,1.)
				_spark(center+Vector2.from_angle(j*2.4)*(19+u*64),Color(GOLD,sin(u*PI)),3)
	else:
		draw_texture_rect(a,Rect2((center-span*.5).round(),span),false,Color("#100d1abc"))
		if not lifting and age<.45: _halo(center,66,Color(tone,.55*(1.-age/.45)))
	var at:=Vector2(x,85)
	draw_circle(at,20,Color("#100f1b"))
	draw_circle(at,18,tint,false,2)
	if occupied:
		Seal.stamp(self,at-Vector2.ONE,id,case_items[id].finish,2,lift)
	else:
		for j in 3: _spark(at+Vector2(0,(j-1)*6),tint,2 if j==1 else 1)
	draw_rect(Rect2(x-71,257,142,25),SHADOW)
	draw_rect(Rect2(x-71,257,142,25),tint,false,1)
	_text(self,Loc.t(Finish.SIGNS[id][0]),x-67,275,134,14,GOLD if occupied else Desk.QUIET)
	if focus:_spark(Vector2(x,288),GOLD,5)


func _constellation()->void:
	var reveal:=smoothstep(.48,1.25,burst) if burst>=0. and lifting else 1.
	for side: int in [-1,1]:
		var prev:=Vector2(320+side*20,85)
		for i in 18:
			var u:=minf(reveal,(i+1.)/18.)
			var at:=Vector2(320+side*(20+145*u),85-24*sin(PI*u)).round()
			if mounted and looking:
				if i%2==0:draw_line(prev,at,Color(GOLD,.32))
			else:
				draw_line(prev,at,Color(GOLD,.67))
				if i%3==1 and u<reveal:_spark(at,GOLD,2)
			prev=at
		if not calm:_spark(prev,PAPER,4)
	if not calm and burst>=1.25 and burst<3.55:
		for i in 60:
			var u:=clampf((burst-1.25-i*.009)/1.7,0.,1.)
			var pos:=Vector2(320,65).lerp(Vector2(42+(i*89)%554,261),u)
			_spark(pos,Color(GOLD,sin(u*PI)),2)


func _paint_detail()->void:
	if selected_work==null:return
	var id:=selected_work.def_id
	var f:=selected_work.finish
	preview.draw_rect(Rect2(0,45,640,251),Color("#080817ba"))
	_rail(preview,Rect2(62,57,516,228))
	var a:Texture2D=art[choice]
	var span:=(a.get_size()*144/maxf(a.get_width(),a.get_height())).round()
	preview.draw_texture_rect(glow,Rect2(74,74,190,190),false,Color(TONES[choice],.34))
	preview.draw_texture_rect(a,Rect2((Vector2(169,169)-span*.5).round(),span),false)
	Seal.badge(preview,Vector2(96,89),id,f)
	_text(preview,Finish.caption(id,f),266,99,290,19,GOLD)
	_text(preview,Loc.t(Finish.SIGNS[id][1]),266,127,290,12,PAPER)
	preview.draw_rect(Rect2(274,143,275,1),Desk.BRASS)
	_text(preview,Loc.t("商人回收")+"    "+GameState.format_money(offer),266,171,290,14,PAPER)
	_text(preview,Loc.t("取回" if mounted else "陈列")+"    "+_kg(-extra if mounted else extra),266,201,290,15,Desk.RED if mounted else MINT)
	if extra>Salon.strength(f):
		var signum: int=-1 if mounted else 1
		var split:=Loc.t("原件")+" %+.1f"%(signum*Salon.strength(f)*.1)+"    "+Loc.t("共鸣")+" %+.1f kg"%(signum*Salon.TRIO*.1)
		_text(preview,split,266,224,290,12,GOLD)
	_text(preview,Loc.t("取回后标为待拍" if mounted else "陈列期间暂停出售，可随时取回"),266,248,290,12,Desk.QUIET)
