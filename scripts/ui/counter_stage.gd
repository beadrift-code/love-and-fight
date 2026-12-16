extends Control

## Only presentation lives here. A sale is durable before its closing chime.
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const DEAL_DURATION := 0.90
const DEAL_SIZE := 60
enum HostPose { LISTEN, CALL, NOD }
var _call_left := 0.0
var deal_time := -1.0
var premium_deal := false
var appraisal := false
var examining := false
var advising := false
var bargain := false
var glow := false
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
	deal_time = -1.0
	premium_deal=false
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
	if deal_time >= 0 and deal_time < 0.62: return HostPose.NOD
	if _call_left > 0.38 or (_call_left > 0 and _call_left < 0.24): return HostPose.CALL
	return HostPose.LISTEN


func show_deal(high := false) -> void:
	premium_deal=high
	deal_time = 0.0
	_call_left = 0.0
	AudioManager.play_sfx("sfx_sold",-4,0.02)
	queue_redraw()


func deal_caption() -> String:
	# The English ledger keeps its "Sold" status, only the celebration says "Deal".
	if premium_deal: return Loc.t("高价成交")
	return "Deal" if Loc.lang == "en" else Loc.t("成交")


func advance(delta: float) -> void:
	if unveil>=0:
		unveil += delta
		if unveil>=FINISH: unveil = -1
	_call_left = maxf(0,_call_left-delta)
	if deal_time >= 0:
		deal_time += delta
		if deal_time >= DEAL_DURATION: deal_time = -1.0
	queue_redraw()


# Rise from the plinth, overshoot once, then hold on the pixel grid.
func _draw_deal() -> void:
	if deal_time < 0: return
	var rise := 1.0 - pow(1.0 - minf(deal_time / .13, 1.0), 3)
	var settle := smoothstep(.13, .25, deal_time)
	var fade := smoothstep(.66, DEAL_DURATION, deal_time)
	var zoom := .54 + .58 * rise - .12 * settle
	var center := Vector2(201, roundf(211 - 36 * rise + 5 * settle - 10 * fade))
	var words := deal_caption()
	if AudioManager.reduce_shake:
		zoom=1.
		center.y=180
	var px:=DEAL_SIZE
	if premium_deal:
		px=46
		while px>21 and FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>268: px-=1
	var width := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var baseline := roundf((FONT.get_ascent(px) - FONT.get_descent(px)) * .5)
	var pos := Vector2(-roundf(width * .5), baseline)
	var opacity := Color(1,1,1,1.0-fade)
	draw_set_transform(center,0,Vector2.ONE*zoom)
	# Deep ink silhouette, then a copper bevel and a warm flash on the face.
	# Fusion Pixel has no outline glyphs. Offset the bitmap itself.
	for offset in [Vector2(-2,-3),Vector2(2,-3),Vector2(-3,1),Vector2(3,1),Vector2(-2,6),Vector2(2,6)]:
		draw_string(FONT,pos+offset,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("#210e1b")*opacity)
	for layer in [[4,"#81341f"],[2,"#d87427"],[-1,"#fff6cc"]]:
		draw_string(FONT,pos+Vector2(0,layer[0]),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(layer[1])*opacity)
	var gold := Color("#ffcf63").lerp(Color("#fffbe2"),1.0-smoothstep(.12,.38,deal_time))
	draw_string(FONT,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,gold*opacity)
	draw_set_transform(Vector2.ZERO)
	# Paired glints frame the word without obscuring the receipt above it.
	var spread := 1. if AudioManager.reduce_shake else smoothstep(.04,.33,deal_time)
	for side in [-1,1]:
		var at := center + Vector2(side * roundf(width*.5*zoom + 9 + 12*spread), 0)
		var tip := roundi(7 + 4 * sin(PI * spread))
		for j in tip:
			var half := roundi(5 * pow(1.0 - float(j)/tip,3))
			draw_rect(Rect2(at + Vector2(-half,-j),Vector2(2*half+1,1)),gold*opacity)
			if j: draw_rect(Rect2(at + Vector2(-half,j),Vector2(2*half+1,1)),gold*opacity)


func _burst(at: Vector2, t: float, color: Color, distance: float) -> void:
	for n in 22:
		var dir := Vector2.from_angle(-.05-3.04*float(n)/22)
		var speed := distance*(.46+.16*(n%4))
		var p := at+dir*(6+speed*(1-pow(1.0-t,3)))+Vector2(0,15*t*t)
		var tint := color.lerp(Color.WHITE,float(n%3)*.25)*Color(1,1,1,1-t)
		for axis in [Vector2(1,4),Vector2(4,1)]:
			draw_rect(Rect2((p-axis*.5).round(),axis),tint)


var renderer: Callable


func _draw() -> void:
	if renderer.is_valid(): renderer.call(self)
	_draw_deal()
