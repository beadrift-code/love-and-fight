extends Control
## Display only. The receipt and physical item were committed before this opens.
const Seal := preload("res://scripts/ui/clock_seal.gd")
const Finish := ItemInstance.Finish
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const BRASS := Color("#c49b5e")
const IVORY := Color("#fff0cc")
const INK := Color("#10101b")
const AT := Vector2(320,159)
const STRIKE := .56
const ETCH := 1.68
var _settled_at := -1.0
var elapsed := 0.0
var duration := 0.0
var finish: Dictionary
var id: String
var direct: int
var art: Array[Texture2D]=[]
var quiet: bool
var _return_focus: Control


func start(job: Dictionary, receipt: Dictionary) -> void:
	id=job.output
	finish=receipt.finish
	direct=int(receipt.direct)
	quiet=AudioManager.reduce_flash or AudioManager.reduce_shake
	duration=4.5 if finish.mark else (2.7 if finish.grade==2 else 2.25)
	for key in [job.part,job.mate,id]: art.append(InventorySkin.item_preview(key))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter=TEXTURE_FILTER_NEAREST
	mouse_filter=MOUSE_FILTER_STOP
	_return_focus=get_viewport().gui_get_focus_owner()
	focus_mode=FOCUS_ALL
	grab_focus()
	AudioManager.play_sfx("sfx_safe_lock",-12,.02,0,1.19)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if elapsed<.22 or not event.is_pressed() or event.is_echo():return
		if event.is_action_pressed("ui_cancel"):
			_end()
			return
		if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode in [KEY_E,KEY_SPACE]) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
			var hold := ETCH+.48 if finish.mark else 1.16
			if elapsed<hold:
				if finish.mark and elapsed<ETCH: AudioManager.play_sfx("sfx_clock_seal",-4,0,0)
				elif finish.grade>1 and elapsed<.76: AudioManager.play_sfx("sfx_clock_glass",-8,0,0)
				elapsed=hold
				_settled_at=elapsed
				duration=maxf(duration,elapsed+1.35)
				queue_redraw()
			elif elapsed-_settled_at>.2:
				_end()


func _end() -> void:
	hide()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree(): _return_focus.grab_focus()
	queue_free()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_end()
		return
	var prev:=elapsed
	elapsed+=delta
	if prev<STRIKE and elapsed>=STRIKE: AudioManager.play_sfx("sfx_clock_latch",-5,0,0)
	if finish.grade>1 and prev<.76 and elapsed>=.76: AudioManager.play_sfx("sfx_clock_glass",-8,0,0)
	if finish.mark and prev<1.4 and elapsed>=1.4: AudioManager.play_sfx("sfx_fit",-11,.01,0,.8)
	if finish.mark and prev<ETCH and elapsed>=ETCH: AudioManager.play_sfx("sfx_clock_seal",-4,0,0)
	if elapsed>=duration:
		_end()
		return
	modulate.a=minf(smoothstep(0.,.12,elapsed),1.-smoothstep(duration-.22,duration,elapsed))
	queue_redraw()


func _words(s: String,y: int,px: int,color: Color) -> void:
	var span:=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var k:=mini(px,floori(390*px/maxf(1,span)))
	draw_string_outline(FONT,Vector2(120,y),s,HORIZONTAL_ALIGNMENT_CENTER,400,k,3,INK)
	draw_string(FONT,Vector2(120,y),s,HORIZONTAL_ALIGNMENT_CENTER,400,k,color)


func _star(p: Vector2,r: int,col: Color) -> void:
	var center:=p.round()
	draw_rect(Rect2(center-Vector2(r,0),Vector2(2*r+1,1)),col)
	draw_rect(Rect2(center-Vector2(0,r),Vector2(1,r*2+1)),col)
	if r>=4:draw_rect(Rect2(center-Vector2.ONE,Vector2(3,3)),IVORY)


func _dial(p: Vector2,r: int,t: float,hue: Color) -> void:
	draw_circle(p,r+2,Color("#090a13"))
	draw_circle(p,r,Color("#40303a"))
	draw_circle(p,r-2,Color("#141524"))
	for j in 16:
		draw_circle(p,r-5-j*4,Color(hue,.018))
	for side: int in [-1,1]:
		if side>0 and p.x<310: continue
		for k in 4:
			var x:=p.x+side*(r+7+k*7)
			draw_rect(Rect2(x,p.y-15+k*4,3,31-k*8),BRASS.darkened(.1*k))
	for i in 120:
		var u:=Vector2.from_angle(i*TAU/120)
		var a:=(p+u*(r-1)).round()
		draw_line(a,(a-u*(10 if i%10==0 else 4 if i%2==0 else 2)).round(),BRASS if i%10==0 else Color("#6f5041"),2 if i%10==0 else 1)
	for i in 12:
		var u:=Vector2.from_angle(i*TAU/12+t)
		_star(p+u*(r-12),3 if i%3==0 else 1,hue)
		var b:=Vector2.from_angle((i+1)*TAU/12+t)
		draw_line((p+u*(r-16)).round(),(p+b*(r-16)).round(),Color(hue,.28))


func _image(tex: Texture2D,p: Vector2,span: float,alpha:=1.) -> void:
	var wh:=(tex.get_size()*span/maxf(tex.get_width(),tex.get_height())).round()
	var rect:=Rect2((p-wh*.5).round(),wh)
	draw_texture_rect(tex,Rect2(rect.position+Vector2(1,4),wh),false,Color(0,0,0,.6*alpha))
	draw_texture_rect(tex,rect,false,Color(1,1,1,alpha))


func _draw() -> void:
	if finish.is_empty():return
	var marked:bool=finish.mark and elapsed>=ETCH
	var hue:=Seal.ink(finish) if marked or finish.grade<3 else Color("#76eadc")
	var t:=elapsed-STRIKE
	var unlock:=smoothstep(ETCH,ETCH+.34,elapsed) if marked else 0.
	var p:=AT-Vector2(roundf(unlock*60),0)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#060710f4"))
	for side: int in [-1,1]:
		for k in 3:
			var y:=180+side*(146+k*3)
			draw_rect(Rect2(96+k*9,y,448-k*18,1),Color(BRASS,.68-k*.2))
		for k in 4:
			_star(Vector2(320+side*(99+k*17),57),5-k,BRASS)
		for i in 28:
			var angle:=i*.11-1.48
			var ray:=Vector2(cos(angle)*side,sin(angle))
			var pulse:=0. if quiet else .16*sin(i*6.7+elapsed*2.)
			var length:float=minf(190.,104.+(i%7)*12.)+pulse*52
			draw_line((AT+ray*52).round(),(AT+ray*Vector2(length,93)).round(),Color(hue,.10+pulse*.23),2 if i%4==0 else 1)
	_dial(p,82,0. if quiet else .42*smoothstep(0.,STRIKE,elapsed)+elapsed*.08,hue)
	if t<0.:
		_words(Loc.t("钟楼修复"),64,17,BRASS)
		var f:=smoothstep(.09,STRIKE,elapsed)
		for i in 2:
			var dx:float=(2*i-1)*(46 if quiet else 104*(1.-f))
			_image(art[i],AT+Vector2(dx,0 if quiet else -18*sin(f*PI)),62-25*f,1.-f*.5)
		return
	var flash:=elapsed-ETCH if marked else t
	if marked and not quiet:
		for i in 24:
			var pulse:=fmod(flash*.78+i*.618,1.)
			var pt:=Vector2(124+posmod(i*131,391),242-pulse*169)
			_star(pt,1+int(i%4==0),Color(hue,.86*sin(PI*pulse)))
	if not quiet:
		for i in (44 if marked else 22):
			var a:=Vector2.from_angle(i*2.4)
			var phase:=clampf((flash-.012*(i%8))/.88,0.,1.)
			var end:=a*Vector2(128+i%7*14,74+i%5*8)
			var pt:=AT+end*(1.-pow(1.-phase,3))+Vector2(0,phase*phase*25)
			_star(pt,roundi((1.-phase)*(2+i%5)),Color(hue,1.-phase))
	var peak:=0. if quiet else sin(PI*clampf(t/.42,0,1))
	_image(art[2],p,111+peak*15)
	if finish.mark and not quiet:
		var gleam:=clampf((elapsed-1.28)/.4,0.,1.)
		if gleam>0. and gleam<1.:
			var glint:=p+Vector2(-36+72*gleam,-29-9*sin(gleam*PI))
			_star(glint,roundi(12*sin(gleam*PI)),IVORY)
			for j in 5: draw_circle(glint,4+3*j,Color(IVORY,.13*sin(gleam*PI)))
	if not quiet and flash<.22: draw_circle(p,62,Color(IVORY,.38*(1.-flash/.22)))
	var title:=Loc.t(Finish.TITLES[int(finish.grade)]) if finish.grade<3 or marked else Loc.t("精工")
	_words(title if not marked else title+"  ·  "+Loc.t(Finish.SIGNS[id][0]),64,19,hue)
	_words(Loc.t(ItemDB.get_item(id).name),264,17,IVORY)
	if marked:
		var q:=AT+Vector2(81,0)
		var radius:=roundi(39*unlock)
		if radius>34:
			for side: int in [-1,1]:
				var foot:=q+Vector2(side*15,48)
				draw_rect(Rect2(foot-Vector2(10,18),Vector2(20,25)),Color("#60203a"))
				draw_rect(Rect2(foot-Vector2(7,17),Vector2(14,24)),Color("#923644"))
				for i in 7:
					draw_rect(Rect2(foot+Vector2(-10,7+i),Vector2(8-i,1)),Color("#60203a"))
					draw_rect(Rect2(foot+Vector2(3+i,7+i),Vector2(7-i,1)),Color("#60203a"))
		draw_circle(q,radius+3,Color("#412234"))
		draw_circle(q,radius+1,BRASS)
		draw_circle(q,radius,Color("#441f32"))
		if radius>=37:
			draw_circle(q,radius-7,Color("#a85e46"),false,1.)
			Seal.stamp(self,q-Vector2.ONE,id,finish,4,smoothstep(.26,.65,flash))
			if not quiet and flash<.73:_star(q+Vector2(0,-26+50*smoothstep(.26,.65,flash)),6,IVORY)
			for i in 8: _star(q+Vector2.from_angle(i*TAU/8)*35,2,BRASS)
		if flash>.55: _words(Loc.t(Finish.SIGNS[id][1]),285,12,IVORY)
	if not finish.mark or (marked and flash>.55):
		var pct:=Finish.bonus(finish)
		_words(Loc.t("商人回收")+"  "+GameState.format_money(direct)+("   +%d%%"%pct if pct else ""),306,14,hue)
