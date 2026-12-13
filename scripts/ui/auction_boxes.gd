extends RefCounted
## The printed number, callout and sound use the same accepted bid.
const Patrons := preload("res://scripts/data/counter_patrons.gd")
const FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const PEOPLE := preload("res://assets/sprites/auction/buyers.png")
const POSITIONS := [Vector2(22,83),Vector2(618,83),Vector2(63,78),Vector2(577,78),Vector2(42,66),Vector2(598,66)]
const ENAMEL := ["#853447","#215463","#664080","#934728","#326855","#6a4944"]


static func shadows(stage: Control, clock: float, active: int, age: float) -> void:
	for side in 2:
		var mirror := 1 if side == 0 else -1
		var origin := 0 if side == 0 else 640
		for i in 3:
			var drift := sin(clock*(0.36+i*0.08)+side*1.9+i*2.61)
			var x: float = [22,63,42][i]+drift*(7 if i==2 else 5)
			var h: int = [43,48,58][i]
			if active==i*2+side and age<1.3:
				var lean := sin(PI*clampf(age/.82,0,1))
				h += roundi(4*lean)
				x += roundi(3*lean)
			var tint := Color("#191622") if i!=2 else Color("#221c25")
			var src := Rect2([3,2,1,2,1,0][side*3+i]*180,0,180,212)
			var w := roundf(h*180.0/212)
			stage.draw_texture_rect_region(PEOPLE,Rect2(roundf(origin+x*mirror-w/2),150-h,w,h),src,tint)


static func number(stage: Control, seat: int, age: float) -> void:
	if seat<0 or age>=1.65: return
	var pos: Vector2 = POSITIONS[seat]
	var visibility := smoothstep(0.0,0.115,age)*(1.0-smoothstep(1.18,1.65,age))
	pos.y += roundf(18*(1.0-visibility)-3*sin(PI*clampf(age/.22,0,1)))
	var fade := Color(1,1,1,visibility)
	var elbow := Vector2(pos.x+(8 if seat%2==0 else -8),137)
	var hand := pos+Vector2(0,33)
	stage.draw_line(elbow,hand,Color("#291e28")*fade,7)
	stage.draw_line(hand,hand+Vector2(0,4),Color("#8c6542")*fade,7)
	stage.draw_rect(Rect2(pos.x-3,pos.y+13,6,26),Color("#160e16")*fade)
	stage.draw_rect(Rect2(pos.x-1,pos.y+13,2,26),Color("#be8341")*fade)
	stage.draw_rect(Rect2(pos.x-5,pos.y+30,10,7),Color("#231826")*fade)
	for band in [[18,"#120f18"],[17,"#915023"],[16,"#eeb66d"],[15,"#492033"],[14,ENAMEL[seat]]]:
		stage.draw_circle(pos,band[0],Color(band[1])*fade)
	stage.draw_string(FONT,pos+Vector2(-16,6),"%02d" % Patrons.paddle(seat),HORIZONTAL_ALIGNMENT_CENTER,32,17,Color("#fff1ca")*fade)
