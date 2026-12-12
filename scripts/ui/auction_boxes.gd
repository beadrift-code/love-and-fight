extends RefCounted
## The printed number, callout and sound use the same accepted bid.
const Patrons := preload("res://scripts/data/counter_patrons.gd")
const FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const PEOPLE := preload("res://assets/sprites/auction/buyers.png")
const POSITIONS := [Vector2(47,78),Vector2(62,108),Vector2(34,99),Vector2(59,64),Vector2(38,115)]


static func shadows(stage: Control, clock: float) -> void:
	for side in 2:
		var mirror := 1 if side == 0 else -1
		var origin := 0 if side == 0 else 640
		for i in 3:
			var drift := sin(clock*(0.36+i*0.08)+side*1.9+i*2.61)
			var x: float = [22,63,42][i]+drift*(7 if i==2 else 5)
			var h: int = [43,48,58][i]
			var tint := Color("#191622") if i!=2 else Color("#221c25")
			var src := Rect2([3,2,1,2,1,0][side*3+i]*180,0,180,212)
			var w := roundf(h*180.0/212)
			stage.draw_texture_rect_region(PEOPLE,Rect2(roundf(origin+x*mirror-w/2),150-h,w,h),src,tint)


static func number(stage: Control, seat: int, call: int, age: float) -> void:
	if seat<0 or age>=1.65: return
	var pos: Vector2 = POSITIONS[call%POSITIONS.size()]
	if seat%2==1: pos.x = 640-pos.x
	var visibility := smoothstep(0.0,0.115,age)*(1.0-smoothstep(1.18,1.65,age))
	pos.y += roundf(4*(1.0-visibility))
	var fade := Color(1,1,1,visibility)
	for band in [[18,"#120f18"],[17,"#915023"],[16,"#eeb66d"],[15,"#492033"],[14,"#793245"]]:
		stage.draw_circle(pos,band[0],Color(band[1])*fade)
	stage.draw_string(FONT,pos+Vector2(-16,6),"%02d" % Patrons.paddle(seat),HORIZONTAL_ALIGNMENT_CENTER,32,17,Color("#fff1ca")*fade)
