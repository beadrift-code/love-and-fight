extends Control
## Only presentation lives here. A sale is durable before its closing chime.
const Trim := preload("res://scripts/ui/counter_trim.gd")
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const IMPACT := 0.32
enum HostPose { LISTEN, CALL, NOD }
var _call_left := 0.0
var hammer := -1.0
var appraisal := false
var examining := false
var advising := false
var bargain := false
var glow := false
var sold := false
var lot := ""
var valuation := ""
var terms := ""
var object: Texture2D
var price_line := ""
var secondary := ""
var sealed := false
var cash := ""
var aside := ""
var caution := ""
var funded := -1.0
var marker := Vector2(-1,-1)
var trace := ""
var unveil := -1.0
var parcel := false
var _ribbon: Texture2D
var _seal := preload("res://scripts/ui/counter_skin.gd").seal(true)
var _ink := Color("#ffe387")
const BREAK := .28
const FINISH := .72


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func reset_lot() -> void:
	unveil = -1
	_ribbon = null
	terms = ""
	caution = ""
	trace = ""
	hammer = -1.0
	sold = false
	_call_left = 0.0
	object = null
	price_line = ""
	secondary = ""


func open_parcel(box: Texture2D, margin: int) -> void:
	_ribbon = box
	unveil = 0.0
	_ink = Color("#ef8367") if margin<=-300 else (Color("#ffcf58") if margin>=300 else Color("#a5ebdb"))


func wrapped() -> bool:
	return unveil>=0 and unveil<BREAK


func announce_bid() -> void:
	_call_left = 0.65


func expression() -> int:
	if hammer >= IMPACT and hammer < IMPACT + 0.62: return HostPose.NOD
	if hammer >= 0 and hammer < IMPACT: return HostPose.CALL
	if _call_left > 0.38 or (_call_left > 0 and _call_left < 0.24): return HostPose.CALL
	return HostPose.LISTEN


func advance(delta: float) -> bool:
	var struck := false
	if unveil>=0:
		unveil += delta
		if unveil>=FINISH: unveil = -1
	_call_left = maxf(0,_call_left-delta)
	if hammer >= 0:
		var before := hammer
		hammer += delta
		if before < IMPACT and hammer >= IMPACT:
			AudioManager.play_sfx("sfx_sold",-4,0.02)
			sold = true
			struck = true
		if hammer > 1.4: hammer = -1
	queue_redraw()
	return struck


func _line(words: String, x: int, y: int, width: int, px := 12, tint := Color("#ffe6b8")) -> void:
	if words.is_empty(): return
	words = Loc.t(words)
	var measured := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if measured > width: px = maxi(9,floori(px*width/measured))
	var pos := Vector2(x-width*0.5,y)
	draw_string(FONT,pos+Vector2(1,1),words,HORIZONTAL_ALIGNMENT_CENTER,width,px,Color("#160e14"))
	draw_string(FONT,pos,words,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)


# A short arc, contact, rebound and rest. The contact frame is shared with
# the saved receipt and the one hammer sound in advance().
func _gavel() -> void:
	if hammer<0 or hammer>.88: return
	var fade := 1.0-smoothstep(.58,.88,hammer)
	var impact := Vector2(373,216)
	var t := hammer-IMPACT
	for strip in [[-20,1,40,4,"#26101b"],[-19,0,38,4,"#5c241a"],[-18,1,36,1,"#a05a2d"],
			[-17,-2,34,4,"#32171b"],[-16,-4,32,4,"#94512d"],[-13,-5,26,1,"#db9250"],
			[-16,-2,32,1,"#f3b85f"],[-14,0,28,1,"#8e4828"]]:
		draw_rect(Rect2(impact+Vector2(strip[0],strip[1]),Vector2(strip[2],strip[3])),Color(strip[4])*Color(1,1,1,fade))
	var angle := .93*sin(PI*pow(clampf(hammer/IMPACT,0,1),2)) if t<0 else .26*sin(PI*minf(1,t/.20))
	var hinge := impact+Vector2(43,-15)
	draw_set_transform(hinge,angle)
	for band in [[-48,-3,49,7,"#211220"],[-42,-2,43,5,"#8f422a"],[-40,-2,39,1,"#eca94f"],
		[-52,-10,18,20,"#231522"],[-50,-9,14,17,"#874027"],[-49,-7,12,13,"#ba5b2c"],
		[-48,-6,3,10,"#ee9243"],[-53,-11,20,4,"#65341f"],[-53,6,20,4,"#65341f"],
		[-52,-10,18,2,"#ffcc68"],[-52,7,18,2,"#fdb456"],[-33,-3,3,7,"#ffcc68"],[-29,-2,1,5,"#ecc178"],[-45,-3,5,5,"#5e2e22"],[-44,-2,3,3,"#fcbd56"],[-10,-3,2,6,"#eea74a"],[-7,-3,2,6,"#bc722e"],[-4,-3,6,7,"#492026"],[-3,-2,5,2,"#d99446"]]:
		draw_rect(Rect2(band[0],band[1],band[2],band[3]),Color(band[4])*Color(1,1,1,fade))
	draw_set_transform(Vector2.ZERO)
	if t>=0 and t<.28:
		_burst(impact,t/.28,Color("#ffce68"),34.0)


func _burst(at: Vector2, t: float, color: Color, distance: float) -> void:
	for n in 22:
		var dir := Vector2.from_angle(-.05-3.04*float(n)/22)
		var speed := distance*(.46+.16*(n%4))
		var p := at+dir*(6+speed*(1-pow(1.0-t,3)))+Vector2(0,15*t*t)
		var tint := color.lerp(Color.WHITE,float(n%3)*.25)*Color(1,1,1-t)
		for axis in [Vector2(1,4),Vector2(4,1)]:
			draw_rect(Rect2((p-axis*.5).round(),axis),tint)


func _detail(rect: Rect2) -> void:
	if marker.x<0 or trace.is_empty(): return
	var point := (rect.position+rect.size*marker).round()
	var end := Vector2(223,244)
	var tint := Color("#eacf91")
	draw_line(end,Vector2(point.x-10,end.y),Color("#38201d"),3)
	draw_line(end,Vector2(point.x-10,end.y),tint,1)
	draw_line(Vector2(point.x-10,end.y),point,tint,1)
	draw_rect(Rect2(point-Vector2(3,3),Vector2(7,7)),Color("#3e2623"))
	draw_rect(Rect2(point-Vector2(2,2),Vector2(5,5)),tint)
	draw_style_box(Trim.frame(Trim.WALNUT),Rect2(140,232,86,23))
	_line(trace,183,248,75,11,tint)


func _draw() -> void:
	if object:
		var foot := Vector2(314,284) if appraisal else Vector2(320,217)
		var size_max := Vector2(128,89) if appraisal else Vector2(122,109)
		var image := _ribbon if wrapped() else object
		var tex := image.get_size()
		if wrapped():
			foot.x += roundf(2*sin(unveil*85))
			foot.y -= roundf(6*smoothstep(0,BREAK,unveil))
		elif unveil>=BREAK:
			var f := (unveil-BREAK)/(FINISH-BREAK)
			foot.y -= roundf(10*sin(PI*f))
			for i in 15:
				var radius := 14+4*i
				draw_circle(foot-Vector2(0,40),radius,_ink*Color(1,1,1,.042*(1-f)))
			_burst(foot-Vector2(0,19),f,_ink,108)
			size_max *= 1.0-.23*pow(1.0-f,5)+.06*sin(PI*f)
		var extent := (tex*minf(size_max.x/tex.x,size_max.y/tex.y)).round()
		draw_set_transform(foot-Vector2(0,10 if appraisal else 4),0,Vector2(1,0.26 if appraisal else 0.13))
		draw_circle(Vector2.ZERO,minf(59,extent.x*0.46),Color("#170c15a8"))
		draw_set_transform(Vector2.ZERO)
		var rect := Rect2(foot-Vector2(roundf(extent.x/2),extent.y),extent)
		draw_texture_rect(image,rect,false)
		if appraisal and unveil<0: _detail(rect)
		if appraisal and (wrapped() or parcel):
			var pin := (rect.position+rect.size*Vector2(.46,.59)).round()
			var part := clampf(unveil/BREAK,0,1)
			for side in [-1,1]:
				var start := pin + Vector2(side*roundf(part*11),0)
				var end := pin + Vector2(side*roundf(rect.size.x*.34),-9 if side>0 else 6)
				draw_line(start,end,Color("#412125"),3)
				draw_line(start,end,Color("#d69955"),1)
			draw_texture_rect(_seal,Rect2(pin-Vector2(10,11+roundf(part*10)),Vector2(20,22)),false,Color(1,1,1,1-part))
	if appraisal:
		if not sealed or wrapped(): return
		if not caution.is_empty():
			draw_style_box(InventorySkin.Chrome.panel(0,0,true),Rect2(464,279,150,32))
			_line(caution,539,296,136,12,InventorySkin.DANGER)
			if funded>=0:
				draw_rect(Rect2(474,301,130,4),InventorySkin.INK)
				draw_rect(Rect2(474,301,roundi(130*clampf(funded,0,1)),4),InventorySkin.GOLD)
		_line(cash,538,269,72,14)
		if not aside.is_empty():
			var w := clampi(ceili(FONT.get_string_size(Loc.t(aside),HORIZONTAL_ALIGNMENT_CENTER,-1,12).x*0.5)+12,48,138)
			draw_style_box(Trim.frame(Trim.WALNUT),Rect2(315-w,290,w*2,25))
			_line(aside,315,308,w*2-16,12)
		return
	if lot.is_empty(): return
	_gavel()
	if not terms.is_empty():
		var width := clampi(ceili(FONT.get_string_size(Loc.t(terms),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x*.5)+15,68,140)
		draw_style_box(Trim.frame(Trim.WALNUT),Rect2(320-width,243,width*2,25))
		_line(terms,320,260,width*2-18,12,Color("#ffda96"))
	var board := Rect2(212,47,216,61)
	# Two short brass hangers attach the price board to the curtain rail.
	for hook in [230,410]:
		for link in range(32,49,4):
			draw_rect(Rect2(hook-2,link,4,5),Color("#261313"))
			draw_rect(Rect2(hook-1,link,2,4),Color("#a35826"))
			draw_rect(Rect2(hook-1,link,1,2),Color("#edb264"))
	draw_style_box(Trim.frame(Trim.VELVET,true),board)
	if secondary.is_empty():
		_line(price_line,320,84,188,16)
	else:
		_line(price_line,320,73,188,16)
		Trim.divider(self,Vector2(320,79),81)
		_line(secondary,320,97,190,12,Color("#f2c888"))
