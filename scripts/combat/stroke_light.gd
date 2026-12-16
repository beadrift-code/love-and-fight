extends Node2D
## Procedural ink and sparks. Sampled by WeaponVfx on the same clock as the hit,
## including slow motion, pauses and the short freeze on impact.
enum Mode { ARC, CONTACT, POINT, BURST, WHIRL, GROUND }
var tip := Vector2.ZERO
var mode: Mode
var strong := false
var grade := 0
var hue: Color
var t := 0.0
const HOT := Color("fffce5")


func set_grade(value: int) -> void:
	grade = value
	if grade >= 5:
		hue = Color("ff527f") if grade >= 6 else Color("ffbe39")
		queue_redraw()


func sample(progress: float, reverse: bool) -> void:
	t = clampf(progress,0,1)
	scale.y = -1 if reverse else 1
	queue_redraw()


func _draw() -> void:
	match mode:
		Mode.ARC: _arc()
		Mode.WHIRL: _whirl()
		Mode.GROUND: _ground()
		Mode.POINT: _thrust()
		Mode.CONTACT, Mode.BURST: _impact()


func _filigree() -> void:
	# Glints fall away from the outer edge. Keep the centre clear for the hit cue.
	var fade := 1.0-smoothstep(0.42,1.0,t)
	for i in (9 if grade >= 6 else 5):
		var u := i/8.0
		var angle := lerpf(-1.52,1.04,u) if mode == Mode.ARC else sin(i*3.9)*.38
		var radius := 40.0+12.0*sin(17.0*i)+t*19.0
		if mode == Mode.ARC: radius += 10
		var pos := Vector2.from_angle(angle)*radius
		pos.y += 8*t*t
		var length := (1.6+3.0*absf(sin(4.6*t+i*11)))*fade
		if length < .4: continue
		var edge := Color(hue,fade)
		for side in [-1.0,1.0]:
			_wedge(pos,pos+Vector2(0,side*length*1.65),1.35*fade,edge)
			_wedge(pos,pos+Vector2(side*length,0),1.2*fade,Color(HOT,fade))



func _wedge(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	if a.distance_squared_to(b)<0.15: return
	var normal := a.direction_to(b).orthogonal() * width
	draw_colored_polygon(PackedVector2Array([a+normal,a-normal,b]),color)


func _arc() -> void:
	# Restrained, crisp 2-layer leading razor highlight (lets the pixel slash art shine cleanly!)
	var advance := ease(clampf((0.16 + 0.80*t)/0.56,0.0,1.0),0.32)
	var end := lerpf(-1.55,1.28,advance)
	var extent := 49.0
	if not tip.is_zero_approx():
		end = clampf(tip.angle(),-1.15,1.50)
		extent = clampf(tip.length(),28.0,58.0)
	var start := lerpf(maxf(-1.85,end-1.95),end,smoothstep(.30,1.0,t))
	var alpha := (1.0-smoothstep(.45,1.0,t)) * 0.72
	var width := (7.5 if strong else 5.0)*alpha
	if end - start <= 0.08 or width <= 0.25:
		return
	for layer in 2:
		var pts := PackedVector2Array()
		var tint := Color(hue, alpha * 0.65) if layer == 0 else Color(HOT, alpha * 0.92)
		var band := width if layer == 0 else width * 0.36
		for i in 19:
			var u := i/18.0
			var angle := lerpf(start,end,u)
			var direction := Vector2.from_angle(angle)
			var length := extent*(0.84+u*0.16)
			var brush := pow(maxf(0,sin(u*PI)),.70)*(.42+u*0.75)
			pts.append((direction*length).round())
			if i>0 and i<18: pts.insert(0,(direction*maxf(0.5,length-band*brush)).round())
		if not Geometry2D.triangulate_polygon(pts).is_empty():
			draw_colored_polygon(pts,tint)
	# Sparse integer-snapped pixel sparks along the cutting edge
	for i in 5:
		var angle := end-0.25-i*0.32
		var d := Vector2.from_angle(angle)
		var p := (d*(extent+i%3*2+t*5)).round()
		draw_rect(Rect2(p, Vector2(2.0, 2.0) if i % 2 == 0 else Vector2(1.0, 1.0)), Color(HOT if i == 0 else hue, alpha))


func _thrust() -> void:
	var head := Vector2(52.0-15.0*pow(1.0-minf(1,t*3),2),0)
	var tail := Vector2(10+37*t,0)
	var alpha := 1-smoothstep(.33,1,t)
	_wedge(head,tail,4.5,Color(hue,alpha*.46))
	_wedge(head,tail,1.6,Color(HOT,alpha))
	for sign_y in [-1,1]:
		_wedge(head-Vector2(7,2*sign_y),tail+Vector2(1,9*sign_y),1.2,Color(hue,alpha))


func _impact() -> void:
	var flash := 1.0-smoothstep(0.0,0.42,t)
	var size := 1.15 if strong else 0.85
	var radial := mode == Mode.CONTACT
	for i in (10 if strong else 6):
		var theta := i*2.4 if radial else sin(17.0*i)*.57
		var dir := Vector2.from_angle(theta)
		var speed := (16+posmod(i*23,24))*size
		var p := (dir*speed*(1.0-pow(1.0-t,2.0)) + Vector2(0, 14*t*t)).round()
		var sz := 2.0 if i % 3 == 0 else 1.0
		draw_rect(Rect2(p, Vector2(sz, sz)), Color(HOT if i%3==0 else hue, 1.0-t*t))
	if flash < .04: return
	# Compact pixel cross flash (no oversized spiky wedges!)
	var len_r := roundf(12.0 * size * flash)
	draw_rect(Rect2(-len_r, -1.0, len_r * 2.0, 2.0), Color(hue, 0.85 * flash))
	draw_rect(Rect2(-1.0, -len_r, 2.0, len_r * 2.0), Color(HOT, 0.92 * flash))

func _whirl() -> void:
	var fade := 1.0-smoothstep(.32,1.0,t)
	if fade < .05: return
	for blade in 2:
		var head := blade*PI + 3.6*(1.0-(1.0-t)*(1.0-t))
		for i in 10:
			var u := i/10.0
			var angle := head-u*1.3
			var ring := 44.0-u*6.0
			var p := (Vector2.from_angle(angle)*ring).round()
			var sz := 2.0 if i < 4 else 1.0
			draw_rect(Rect2(p, Vector2(sz, sz)), Color(HOT if i < 2 else hue, fade*(1.0-u)))


func _ground() -> void:
	var fade := 1.0-smoothstep(.34,1.0,t)
	if fade < .02: return
	for side in [-1.0,1.0]:
		var x: float = (1.0-pow(1.0-t,3))*49.0*side
		_wedge(Vector2(x,-2),Vector2(x*.26,0),2*fade,Color(hue,fade))
		for i in 8:
			var p := Vector2(x*(.25+i*.1),-1-(7+i%4*5)*4*t*(1-t))
			_wedge(p,p+Vector2(-side*3,5-9*t),1.45*fade,Color(HOT if i%3==0 else hue,fade))
