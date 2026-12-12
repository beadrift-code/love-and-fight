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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func reset_lot() -> void:
	hammer = -1.0
	sold = false
	_call_left = 0.0
	object = null
	price_line = ""
	secondary = ""


func announce_bid() -> void:
	_call_left = 0.65


func expression() -> int:
	if hammer >= IMPACT and hammer < IMPACT + 0.62: return HostPose.NOD
	if hammer >= 0 and hammer < IMPACT: return HostPose.CALL
	if _call_left > 0.38 or (_call_left > 0 and _call_left < 0.24): return HostPose.CALL
	return HostPose.LISTEN


func advance(delta: float) -> bool:
	var struck := false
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
	var measured := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if measured > width: px = maxi(9,floori(px*width/measured))
	var pos := Vector2(x-width*0.5,y)
	draw_string(FONT,pos+Vector2(1,1),words,HORIZONTAL_ALIGNMENT_CENTER,width,px,Color("#160e14"))
	draw_string(FONT,pos,words,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)


func _draw() -> void:
	if object:
		var foot := Vector2(314,284) if appraisal else Vector2(320,217)
		var size_max := Vector2(128,89) if appraisal else Vector2(122,109)
		var tex := object.get_size()
		var extent := (tex*minf(size_max.x/tex.x,size_max.y/tex.y)).round()
		draw_set_transform(foot-Vector2(0,10 if appraisal else 4),0,Vector2(1,0.26 if appraisal else 0.13))
		draw_circle(Vector2.ZERO,minf(59,extent.x*0.46),Color("#170c15a8"))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(object,Rect2(foot-Vector2(roundf(extent.x/2),extent.y),extent),false)
	if appraisal:
		if not sealed: return
		_line(cash,538,269,72,14)
		if not aside.is_empty():
			var w := clampi(ceili(FONT.get_string_size(aside,HORIZONTAL_ALIGNMENT_CENTER,-1,12).x*0.5)+12,48,138)
			draw_style_box(Trim.frame(Trim.WALNUT),Rect2(315-w,290,w*2,25))
			_line(aside,315,308,w*2-16,12)
		return
	if lot.is_empty(): return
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
