extends Control
## Foreground props only. The modal owns all offers, inventory and settlement.
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const IMPACT := 0.32
const APPRAISER := preload("res://assets/sprites/auction/appraiser.png")
const HOST := preload("res://assets/sprites/auction/auctioneer.png")
enum HostPose { LISTEN, CALL, NOD }
var _call_left := 0.0
var _portrait := Sprite2D.new()
var hammer := -1.0
var elapsed := 0.0
var bidder := -1
var lift := 0.0
var pressure := false
var appraisal := false
var examining := false
var advising := false
var bargain := false
var glow := false
var sold := false
var lot := ""
var valuation := ""
var terms := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.texture = APPRAISER if appraisal else HOST
	_portrait.hframes = 3
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_portrait.scale = Vector2.ONE * (0.193 if appraisal else 0.185)
	_portrait.flip_h = appraisal
	_portrait.show_behind_parent = true
	_portrait.hide()
	add_child(_portrait)


func reset_lot() -> void:
	hammer = -1.0
	sold = false
	_call_left = 0.0
	_portrait.hide()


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
	elapsed += delta
	if hammer >= 0:
		var before := hammer
		hammer += delta
		if before < IMPACT and hammer >= IMPACT:
			AudioManager.play_sfx("sfx_sold",-4,0.02)
			sold = true
			struck = true
		if hammer > 1.4: hammer = -1
	_portrait.visible = advising if appraisal else not lot.is_empty()
	if appraisal:
		_portrait.frame = (2 if bargain else 0) if glow else (1 if examining else 0)
		_portrait.position = Vector2(550,92+roundf(sin(elapsed*2.2)))
	elif _portrait.visible:
		_portrait.frame = expression()
		# Align the collar across differently posed atlas cells.
		var shift: int = [0,4,5][_portrait.frame]
		_portrait.position = Vector2(419+shift,118+roundf(sin(elapsed*2.6)))
	queue_redraw()
	return struck


func _draw() -> void:
	if appraisal:
		_motes(Vector2(518,64),56,120)
		if advising:
			draw_style_box(CounterSkin.frame(CounterSkin.OAK),Rect2(483,147,134,12))
			if glow and bargain: _motes(Vector2(548,95),76,99)
		return
	if lot.is_empty(): return
	_motes(Vector2(316,97),65,154)
	var paper := Rect2(9,174,167,108)
	draw_style_box(CounterSkin.frame(CounterSkin.OAK),paper)
	draw_style_box(CounterSkin.frame(CounterSkin.VELLUM),paper.grow(-4))
	draw_style_box(CounterSkin.frame(CounterSkin.WINE),Rect2(17,183,151,27))
	draw_string(FONT,Vector2(20,201),Loc.t(lot),HORIZONTAL_ALIGNMENT_CENTER,145,12,CounterSkin.CREAM)
	draw_string(FONT,Vector2(15,232),Loc.t(valuation),HORIZONTAL_ALIGNMENT_CENTER,155,12,CounterSkin.INK)
	draw_line(Vector2(25,242),Vector2(160,242),CounterSkin.FADED)
	draw_string(FONT,Vector2(15,263),Loc.t(terms),HORIZONTAL_ALIGNMENT_CENTER,155,12,CounterSkin.RUBRIC)
	if lift > 0 and bidder >= 0: _paddle()
	_gavel()


func _motes(center: Vector2, radius: float, height: float) -> void:
	for i in 32:
		var t := fmod(i*0.372+elapsed*(0.12+i%4*0.029),1.0)
		var at := center+Vector2(sin(i*72.17+elapsed*0.45)*radius*(0.22+i%5*0.17),(0.5-t)*height)
		var color := Color(1.0,0.8,0.48,sin(PI*t)*0.74)
		draw_rect(Rect2(at.floor(),Vector2.ONE),color)
		if i%7==0 and t>0.42 and t<0.55:
			draw_rect(Rect2(at.floor()-Vector2(2,0),Vector2(5,1)),color)
			draw_rect(Rect2(at.floor()-Vector2(0,2),Vector2(1,5)),color)


func _paddle() -> void:
	var p := Vector2(188,roundf(224-98*lift))
	draw_set_transform(p,-0.12)
	draw_rect(Rect2(-4,12,8,68),Color("#240f17"))
	draw_rect(Rect2(-2,12,4,66),Color("#ad6940"))
	draw_rect(Rect2(-1,15,1,58),CounterSkin.GOLD)
	# Glove closes around the handle, with the cuff disappearing below the sill.
	draw_style_box(CounterSkin.frame(CounterSkin.SLATE),Rect2(-8,54,20,29))
	draw_rect(Rect2(-9,50,20,6),CounterSkin.GOLD)
	draw_rect(Rect2(-10,32,19,19),CounterSkin.INK)
	for j in 4:
		draw_rect(Rect2(-8,33+j*4,14-j,3),Color("#97705c"))
		draw_rect(Rect2(-8,33+j*4,11-j,1),Color("#deb085"))
	draw_rect(Rect2(3,31,5,12),Color("#c6946e"))
	for band in [[19,"#210f17"],[18,"#b27541"],[17,"#f8d88e"],[15,"#552134"],[13,"#782438"]]:
		draw_circle(Vector2.ZERO,band[0],Color(band[1]))
	draw_set_transform(p)
	draw_string(FONT,Vector2(-14,5),"%02d" % (bidder+1),HORIZONTAL_ALIGNMENT_CENTER,28,14,CounterSkin.CREAM)
	draw_set_transform(Vector2.ZERO)


func _gavel() -> void:
	var base := Vector2(402,201)
	draw_style_box(CounterSkin.frame(CounterSkin.OAK),Rect2(374,198,94,11))
	draw_rect(Rect2(378,199,86,1),CounterSkin.GOLD)
	draw_rect(Rect2(386,195,33,4),Color("#582e20"))
	draw_rect(Rect2(388,195,29,1),Color("#ffc688"))
	# The hand pivots above the sounding block. Rest, anticipation, impact and rebound.
	var angle := 0.32 if pressure else 0.06
	if hammer >= 0:
		angle = 0.32+0.53*smoothstep(0,0.20,hammer)-0.85*smoothstep(0.20,IMPACT,hammer)
		angle += 0.12*sin(PI*clampf((hammer-IMPACT)/0.16,0,1))
	elif sold: angle = 0
	draw_set_transform(base+Vector2(46,-16),angle)
	draw_rect(Rect2(-46,-3,54,6),Color("#240f17"))
	draw_rect(Rect2(-46,-2,53,4),Color("#95462c"))
	draw_rect(Rect2(-46,-2,52,1),CounterSkin.GOLD)
	draw_rect(Rect2(-37,-4,5,8),Color("#dc9852"))
	draw_style_box(CounterSkin.frame(CounterSkin.OAK),Rect2(-54,-9,16,18))
	for y in [-11,6]:
		draw_rect(Rect2(-55,y,18,5),CounterSkin.INK)
		draw_rect(Rect2(-54,y+1,16,3),Color("#ad542c"))
		draw_rect(Rect2(-53,y+1,14,1),CounterSkin.GOLD)
	draw_rect(Rect2(-7,-7,15,14),Color("#251324"))
	for j in 4:
		draw_rect(Rect2(j*3-6,-6+j,3,10),Color("#ac8773"))
		draw_rect(Rect2(j*3-6,-6+j,2,8),Color("#fff0cf"))
	draw_rect(Rect2(-8,4,16,3),Color("#deb58a"))
	draw_set_transform(Vector2.ZERO)
	var label := "成交" if sold else "灰鸦拍卖师"
	if hammer >= 0 and not sold: label = "最后一次"
	if sold or pressure or hammer >= 0:
		draw_style_box(CounterSkin.frame(CounterSkin.WINE),Rect2(502,190,100,26))
		draw_string(FONT,Vector2(502,207),Loc.t(label),HORIZONTAL_ALIGNMENT_CENTER,100,12,CounterSkin.GOLD)
	var t := (hammer-IMPACT)/0.48
	if t >= 0 and t < 1:
		for i in 17:
			var v := Vector2.RIGHT.rotated(-PI*i/16.0)
			var pt := base+v*(9+25*t)+Vector2(0,-6+12*t*t)
			draw_rect(Rect2(pt.round(),Vector2(2,2)),Color(1,0.8,0.41,1-t))
