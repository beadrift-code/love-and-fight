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
	if grade >= 5 and mode not in [Mode.WHIRL, Mode.GROUND]: _filigree()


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
	# CharacterRig starts its active pose at .16 and finishes at .56.
	# WeaponVfx maps the same interval to 0..0.5.
	var advance := ease(clampf((0.16 + 0.80*t)/0.56,0.0,1.0),0.32)
	var end := lerpf(-1.60,1.32,advance)
	var extent := 51.0
	if not tip.is_zero_approx():
		end = clampf(tip.angle(),-1.15,1.54)
		extent = clampf(tip.length(),28.0,63.0)
	var start := lerpf(maxf(-1.94,end-2.46),end,smoothstep(.35,1.0,t))
	var alpha := 1.0-smoothstep(.54,1.0,t)
	var width := (14.0 if strong else 9.0)*alpha
	for layer in 5:
		var pts := PackedVector2Array()
		var tint := Color(hue,alpha)
		var radius := extent
		var band := width
		match layer:
			0:
				tint.a *= 0.20
				band *= 2.15
				radius += 2.0
			1: tint.a *= 0.86
			2:
				tint = Color(HOT,alpha)
				band *= 0.44
			3,4:
				radius += 4.0 if layer == 3 else -14.0
				tint.a *= 0.82
				band = 1.45
		for i in 29:
			var u := i/28.0
			var angle := lerpf(start,end,u)
			if layer >= 3: angle -= 0.27*layer-0.5
			var direction := Vector2.from_angle(angle)
			var length := radius*(0.80+u*0.20)
			var brush := pow(maxf(0,sin(u*PI)),.74)*(.45+u)
			pts.append(direction*length)
			if i>0 and i<28: pts.insert(0,direction*maxf(0.5,length-band*brush))
		if end-start > .08 and width > 0.2:
			# At the last subpixel of a swing the two edges can coincide.
			if Geometry2D.triangulate_polygon(pts).is_empty():
				draw_polyline(pts.slice(27),tint,1)
			else:
				draw_colored_polygon(pts,tint)
	# Short separated streaks shear away from the outside of the cutting edge.
	for i in 9:
		var angle := end-0.3-i*0.28
		var d := Vector2.from_angle(angle)
		var p := d*(extent+i%4*2+t*6)
		_wedge(p,p+d.orthogonal()*(3+i%3*2),.9,Color(hue,alpha*.83))


func _thrust() -> void:
	var head := Vector2(52.0-15.0*pow(1.0-minf(1,t*3),2),0)
	var tail := Vector2(10+37*t,0)
	var alpha := 1-smoothstep(.33,1,t)
	_wedge(head,tail,4.5,Color(hue,alpha*.46))
	_wedge(head,tail,1.6,Color(HOT,alpha))
	for sign_y in [-1,1]:
		_wedge(head-Vector2(7,2*sign_y),tail+Vector2(1,9*sign_y),1.2,Color(hue,alpha))


func _impact() -> void:
	var flash := 1.0-smoothstep(0.0,0.49,t)
	var size := 1.30 if strong else 1.0
	var radial := mode == Mode.CONTACT
	# Specks are deterministic, with no draws from gameplay's random sequence.
	for i in (15 if strong else 10):
		var theta := i*2.4 if radial else sin(17.0*i)*.57
		var dir := Vector2.from_angle(theta)
		var speed := (18+posmod(i*29,31))*size
		var p := dir*speed*(1.0-pow(1.0-t,2.0))
		p.y += 15*t*t
		_wedge(p,p+dir*(speed*.55*(1-t)+1),(.55+i%3*.65)*(1-t),Color(HOT if i%4==0 else hue,1-t*t))
	if flash < .015: return
	for i in 4:
		var d := Vector2.from_angle(i*PI/2-.71)
		var ray := d*(38.0 if i%2==0 else 22.0)*size
		_wedge(Vector2.ZERO,ray*sqrt(flash),5.8*flash,Color(hue,.88))
		_wedge(Vector2.ZERO,ray*flash,2.6*flash,HOT)

func _whirl() -> void:
	var fade := 1.0-smoothstep(.32,1.0,t)
	if fade < .03: return
	for blade in 3:
		var head := blade*TAU/3.0+3.8*(1.0-(1.0-t)*(1.0-t))
		for i in 14:
			var u := i/14.0
			var angle := head-u*1.45
			var ring := 49.0-u*9.0
			var a := Vector2.from_angle(angle)*ring
			var b := Vector2.from_angle(angle-.11)*(ring-.65)
			draw_line(a,b,Color(hue,fade*(1-u)),(1-u)*3.6+.45)
			if i < 6: draw_line(a*.98,b*.98,Color(HOT,fade),1.0)


func _ground() -> void:
	var fade := 1.0-smoothstep(.34,1.0,t)
	if fade < .02: return
	for side in [-1.0,1.0]:
		var x: float = (1.0-pow(1.0-t,3))*49.0*side
		_wedge(Vector2(x,-2),Vector2(x*.26,0),2*fade,Color(hue,fade))
		for i in 8:
			var p := Vector2(x*(.25+i*.1),-1-(7+i%4*5)*4*t*(1-t))
			_wedge(p,p+Vector2(-side*3,5-9*t),1.45*fade,Color(HOT if i%3==0 else hue,fade))
