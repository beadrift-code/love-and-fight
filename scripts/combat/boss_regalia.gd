extends Node2D
## Back layer anchored to one sprite cell. Hidden with that body on transformation.
## No hitboxes, tweens, timers, gameplay RNG or absolute screen coordinates.
var species: String
var awakened := false
var clock := 0.0
var radius := 0.0
var power := 0.0
var resting := false
var recoil := 0.0
var rig: RefCounted


func mount(body: Sprite2D, kind: String, transformed := false) -> void:
	species = kind
	awakened = transformed
	var bounds := body.get_rect()
	position = bounds.get_center() - Vector2(0, bounds.size.y * 0.13)
	radius = minf(bounds.size.x * 0.54, bounds.size.y * 0.69)
	show_behind_parent = true
	body.add_child(self)
	if body.material is ShaderMaterial and species in preload("res://scripts/combat/arena_joints.gd").RIGS:
		rig = preload("res://scripts/combat/arena_joints.gd").new()
		rig.bind(body,body.get_parent().boss if awakened else body.get_parent())


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if rig != null and rig.enemy._hitstop_t > 0.0: return
	clock += delta
	var body := get_parent() as Sprite2D
	if not awakened:
		# Columns follow CaveEnemy.Pose. Pose selection already respects hit-stop.
		var key := body.frame_coords.x
		power = move_toward(power, 1.0 if key in [4,7,8,9] else 0.0, 5.0*delta)
		resting = key == 6
	if rig != null: rig.advance(delta,body,awakened,power,recoil,resting)
	queue_redraw()


func _draw() -> void:
	var r := radius * (1.0 + 0.055 * power + sin(clock * 2.2) * 0.012)
	var opacity := (0.76 if awakened else 0.53) + 0.17*power
	if resting: opacity *= 0.26
	match species:
		"mini_spider_queen": _silk(r,opacity)
		"mini_fungal_colossus": _spores(r,opacity)
		"mini_crimson_duke": _eclipse(r,opacity)
		"boss_warden": _orrery(r,opacity)


func _jewel(p: Vector2, side: float, color: Color) -> void:
	var x := Vector2(side,0)
	var y := Vector2(0,side*1.75)
	draw_colored_polygon(PackedVector2Array([p-x,p-y,p+x,p+y]),color)


func _silk(r: float, a: float) -> void:
	# Sagging cross-threads tighten only when the queen prepares to strike.
	var n := 10 if awakened else 8
	var color := Color("c493ea",0.79*a)
	var step := PI*1.21/n
	for i in n+1:
		var angle := -PI*1.105 + i*step
		var axis := Vector2.from_angle(angle)
		var point := axis*r
		draw_line(Vector2.ZERO,point,color)
		_jewel(point,1.3 if i%2 else 2.3,Color("f0d1ff",a))
		if i == n: continue
		for layer in [0.62,0.79,0.96]:
			var ring: float = layer*r
			var next := Vector2.from_angle(angle+step)*ring
			var mid := Vector2.from_angle(angle+step*.5)*ring*(.89+.06*power)
			draw_polyline(PackedVector2Array([axis*ring,mid,next]),color)
			if layer == 0.96:
				var t := fmod(clock*.28+i*.217,1.0)
				var dew := mid.lerp(next,t)
				draw_circle(dew,1.35,Color("e3faff",sin(t*PI)*a))


func _spores(r: float, a: float) -> void:
	for sign_x in [-1,1]:
		for i in 3:
			var base := Vector2(sign_x*r*0.52,r*0.36)
			var stem := base
			for j in 9:
				var u := float(j+1)/9
				var bow := 0.11*sin(PI*u) + 0.052*sin(clock*1.9+u*5+i)*u
				var x: float = (0.52+u*(0.66-i*0.21)+bow)*sign_x
				var p := Vector2(x,0.36-u*(0.65+i*0.27))*r
				draw_line(stem,p,Color("98b248",a*.76),2)
				if j%2 == 0:
					var dir := Vector2(sign_x*r*0.075,-r*0.065)
					var bud := p+dir*0.85
					draw_line(p,bud,Color("d4d461",a),1)
					draw_circle(bud,1.7,Color("fff6a3",a*.83))
				stem = p
			draw_circle(stem,3.0,Color("f6c448",a))
			draw_circle(stem,1.4,Color("faffae",a))
	for i in (34 if awakened else 15):
		var t := fmod(clock*(.23+.03*(i%4))+i*.381,1.0)
		var p := Vector2(sin(17*i+t*.92)*1.20,0.34-1.45*t)*r
		var fade := a*sin(PI*t)
		draw_circle(p,3.5,Color("ebec65",fade*.18))
		draw_circle(p,1.0+i%3*.38,Color("fff984",fade))


func _eclipse(r: float, a: float) -> void:
	# A crescent made of narrow, non-intersecting quads stays behind the cape.
	for j in 2:
		var start := -PI*1.18+0.09*sin(clock)+j*.12
		var outer := r*(1.0-j*.074)
		var red := Color("fc4d75" if j==0 else "ffc493",a)
		for i in 40:
			var u := i/40.0
			var v := (i+1)/40.0
			var d := Vector2.from_angle(start+u*PI*1.21)
			var e := Vector2.from_angle(start+v*PI*1.21)
			var w := outer*(.12 if j==0 else .025)
			draw_colored_polygon(PackedVector2Array([d*outer,e*outer,e*(outer-0.5-w*sin(PI*v)),d*(outer-0.5-w*sin(PI*u))]),red)
	for j in (7 if awakened else 3):
		var t := fmod(.13*clock+j*.381,1.0)
		var center := Vector2.from_angle(-PI*1.13+t*PI*1.26)*r*(1.05+.09*sin(t*15+j))
		var wing := sin(clock*13+j*8)*.53
		var size := r*.095
		var silhouette := Color("ff91ab",a*sin(t*PI))
		draw_circle(center,size*.19,silhouette)
		for side in [-1,1]:
			var points := PackedVector2Array()
			for v in [Vector2(0,-.04),Vector2(.46,wing*.55-.43),Vector2(1,wing-.28),
					Vector2(.79,wing+.09),Vector2(.51,wing*.56+.02),Vector2(.4,wing*.42+.28),
					Vector2(.22,.19),Vector2(0,.46)]:
				points.append(center+Vector2(v.x*side,v.y)*size)
			draw_colored_polygon(points,silhouette)


func _orrery(r: float, a: float) -> void:
	var gold := Color("ffc469",a)
	var white := Color("fff2ad",a)
	r *= 0.90
	var phase := clock*.17
	for i in 12:
		var angle := i*TAU/12+phase
		draw_arc(Vector2.ZERO,r,angle+.035,angle+.48,9,gold,1.5)
		var dir := Vector2.from_angle(angle)
		var cross_axis := dir.orthogonal()
		var tip := dir*r
		var w := r*(.08 if i%3==0 else .042)
		draw_colored_polygon(PackedVector2Array([tip-dir*w,tip+cross_axis*w*.46,tip+dir*w*2.2,tip-cross_axis*w*.46]),gold)
		draw_circle(tip,1.15,white)
	draw_arc(Vector2.ZERO,r*.84,0,TAU,64,Color("f38739",a))
	for i in 36:
		var axis := Vector2.from_angle(i*TAU/36-2*phase)
		draw_line(axis*r*.87,axis*r*(.94 if i%3 == 0 else .90),white)
