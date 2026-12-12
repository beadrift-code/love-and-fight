extends Node2D
## Two fabric panels behind the pack. The clasp and hat trim are in front of
## the coat, below the weapon hand. Coordinates are local to the drawn shoulder.
const INK := Color("24152d")
const SHADOW := Color("551c3a")
const WINE := Color("932442")
const RED := Color("ce3945")
const SILK := Color("f07051")
const GOLD := Color("e1a74d")
const GLEAM := Color("fff0ad")
var _front := Node2D.new()
var _flow := 0.0
var _lift := 0.0
var _clock := 0.0
var _hat := false
var _coat := false


func install(art: Node2D) -> void:
	art.add_child(self)
	art.move_child(self,0)
	art.add_child(_front)
	_front.draw.connect(_trim)


func pose(shoulder: Vector2, hat: bool, coat: bool, stream: float, lift: float, delta: float) -> void:
	position = shoulder
	_front.position = shoulder
	_front.visible = hat or coat
	visible = coat
	if not _front.visible: return
	_clock += delta
	_flow = lerpf(_flow,stream,1.0-exp(-13.0*delta))
	_lift = lerpf(_lift,lift,1.0-exp(-16.0*delta))
	_hat = hat
	_coat = coat
	_front.queue_redraw()
	if coat: queue_redraw()


func _draw() -> void:
	# Sample a curved seam from neck to free hem. The lower panel lags the upper one.
	for panel in 2:
		var last := Vector2(-6,0)
		for i in range(1,20):
			var u := i/19.0
			var wave := sin(5.1*_clock - u*5.7 - panel)*u
			var lateral := (13+panel*3 + _flow*12)*u
			var y := (17.0-panel*7.0-12.0*_flow-_lift*13.0)*u + wave*(1.6+1.6*_flow)
			var point := Vector2(-6-lateral, y).round()
			var span := roundf((1.0-pow(u,4))*(6.0-panel*2.0))+1.0
			var w := maxf(1,last.x-point.x+1)
			draw_rect(Rect2(point.x,point.y-1,w,span+3),INK)
			draw_rect(Rect2(point.x,point.y,w,span+1),WINE if panel else SHADOW)
			draw_rect(Rect2(point.x,point.y,w,1),SILK if panel else RED)
			if i < 17:
				draw_rect(Rect2(point.x,point.y+2,w,1),RED if panel else WINE)
				if not panel: draw_rect(Rect2(point.x,point.y+span-1,w,1),GOLD.darkened(.25))
			last = point


func _trim() -> void:
	if _coat:
		# Folded scarf, gilt clasp and red stone.
		_front.draw_rect(Rect2(-9,-5,17,5),SHADOW)
		_front.draw_rect(Rect2(-7,-4,14,4),WINE)
		_front.draw_line(Vector2(-8,-5),Vector2(3,-2),RED,2)
		_front.draw_rect(Rect2(-7,-5,4,1),SILK)
		_front.draw_rect(Rect2(3,-3,5,4),INK)
		_front.draw_rect(Rect2(4,-4,3,5),GOLD)
		_front.draw_rect(Rect2(3,-3,5,3),GOLD)
		_front.draw_rect(Rect2(4,-3,3,3),SHADOW)
		_front.draw_rect(Rect2(4,-3,2,2),SILK)
		_front.draw_rect(Rect2(3,-3,1,1),GLEAM)
	if not _hat: return
	# A copper pin and swept scarlet feather, attached to the brim of the starter hat.
	var sway := roundf(sin(_clock*3.5) + _flow*3.0)
	for i in 13:
		var t := i/12.0
		var tip := Vector2(-3-i,roundf(-14-9*t-2*sin(t*PI)+sway*t))
		var w := 1.0+roundf(1.8*sin(PI*t))
		_front.draw_rect(Rect2(tip-Vector2(0,w),Vector2(1,2*w+1)),INK)
		_front.draw_rect(Rect2(tip-Vector2(0,w-1),Vector2(1,2*w-1)),WINE if i<8 else RED)
		if i%4 != 1: _front.draw_rect(Rect2(tip-Vector2(0,w-1),Vector2.ONE),SILK)
		_front.draw_rect(Rect2(tip,Vector2.ONE),RED)
	_front.draw_rect(Rect2(-6,-16,5,4),INK)
	_front.draw_rect(Rect2(-5,-16,3,4),GOLD)
	_front.draw_rect(Rect2(-5,-16,2,1),GLEAM)
	_front.draw_rect(Rect2(-4,-15,1,2),SHADOW)
