extends RefCounted
## Each row follows an authored pose, in pixels within one frame. Points are
## root, hinge, tip, then the two influence radii. Phase two uses a separate rig.
const RIGS := {
	"mini_spider_queen": [
		[76,35,94,40,108,59,15,11, 43,33,29,40,19,59,14,11, 61,36,72,46,71,57,11,8],
		[78,34,94,10,107,13,17,10, 79,38,106,25,118,32,16,10, 43,34,28,42,19,59,13,11],
		[76,30,99,27,111,36,13,9, 74,39,104,37,119,46,12,9, 43,33,29,40,19,59,14,11],
		# Left and right scythes, then the rear leg arch.
		[79,68,36,94,58,157,42,36, 145,68,181,94,124,157,43,38, 141,46,162,7,223,61,32,36],
	],
	"mini_fungal_colossus": [
		[62,47,53,60,69,69,19,15, 101,46,112,56,119,65,16,13, 84,48,92,21,124,29,32,23],
		[67,45,51,26,64,15,20,15, 92,45,104,58,94,63,20,16, 85,46,95,31,128,48,27,25],
		[107,45,127,42,153,42,19,15, 69,47,52,58,71,63,21,16, 83,42,93,22,128,28,30,23],
		# Stalks bend first, cap edges and trailing gills follow.
		[107,88,66,54,19,69,44,32, 127,96,171,63,225,76,43,33, 119,79,120,27,177,31,47,31],
	],
	"mini_crimson_duke": [
		[87,27,85,41,95,50,12,10, 89,49,103,60,121,68,12,9, 84,31,73,54,62,75,18,14],
		[86,30,72,28,45,42,13,10, 98,33,107,47,120,47,10,9, 81,36,62,51,48,72,15,14],
		[93,36,114,36,128,35,12,9, 115,36,136,36,161,36,10,9, 81,43,60,56,43,65,16,13],
		# Cloak wings and the crescent staff.
		[77,53,34,101,4,168,48,40, 116,53,160,101,187,168,48,40, 114,49,145,27,171,11,28,20],
	],
	"boss_warden": [
		[111,45,107,62,119,73,17,12, 111,66,138,83,163,102,19,13, 110,49,92,79,85,105,22,15],
		[129,44,115,31,104,27,15,12, 113,28,92,34,72,49,14,11, 125,52,105,77,85,104,23,18],
		[128,43,148,52,164,54,15,12, 153,54,181,55,225,55,17,14, 114,45,78,64,41,79,29,23],
		# Sword arm, gauntlet and antlers. The floor and weak point stay fixed.
		[180,84,212,48,204,38,30,19, 207,52,244,28,275,5,28,19, 128,59,110,30,90,8,31,22],
	],
}
var material: ShaderMaterial
var enemy: CaveEnemy
var angles := PackedFloat32Array([0,0,0,0,0,0])
var speed := PackedFloat32Array([0,0,0,0,0,0])
var profile := -1
var stride := 0.0
var age := 0.0

func bind(body: Sprite2D, owner: CaveEnemy) -> void:
	enemy = owner
	material = body.material as ShaderMaterial
	material.set_shader_parameter("sheet",Vector2(body.hframes,body.vframes))

func _layout(index: int) -> void:
	if index == profile: return
	profile = index
	var data: Array = RIGS[enemy.kind][index]
	var joints := PackedVector4Array()
	var radii := PackedFloat32Array()
	for start in [0,8,16]:
		for k in 2:
			var i: int = start + k*2
			joints.append(Vector4(data[i],data[i+1],data[i+2],data[i+3]))
			radii.append(data[start+6+k])
	material.set_shader_parameter("joints",joints)
	material.set_shader_parameter("widths",radii)

func advance(delta: float, body: Sprite2D, awakened: bool, draw_back: float, recoil: float, tired: bool) -> void:
	if enemy._hitstop_t > 0.0: return
	var key := body.frame_coords.x
	var ready := key in [CaveEnemy.Pose.PREPARE,CaveEnemy.Pose.COIL,CaveEnemy.Pose.LOCK]
	var striking := key in [CaveEnemy.Pose.STRIKE,CaveEnemy.Pose.FOLLOW]
	_layout(3 if awakened else (1 if ready else (2 if striking else 0)))
	age += delta
	var walk := 0.0
	if not awakened:
		if striking: recoil = maxf(float(enemy._queen_airborne),enemy._strike_pose / enemy.strike_pose_time())
		if enemy.is_on_floor() and key <= CaveEnemy.Pose.WALK_C:
			stride += enemy.velocity.x * delta * .116
			walk = sin(stride)*minf(1.,absf(enemy.velocity.x)/80.)
	var breath := sin(age*3.1)
	var drag := sin(age*3.1-1.2)
	var force := draw_back*(1.0-clampf(recoil*2,0,1)) - 1.35*recoil
	var sag := 1.0 if tired else 0.0
	var target: Array
	match enemy.kind:
		"mini_spider_queen":
			var claw := .125*force + .038*breath - .07*sag
			target = [claw+.12*walk, -.10*force+.07*drag, -claw+.12*walk, .10*force-.07*drag, .085*force-.095*walk, .072*drag]
		"mini_fungal_colossus":
			var sway := .042*breath + .078*walk
			target = [sway-.125*force, -.105*force+.04*drag, -sway+.092*force, .105*force, .036*drag-.04*force, .075*breath+.05*sag]
		"mini_crimson_duke":
			var spread := .10*force + .05*breath - .08*sag
			target = [spread+.095*walk, .071*drag+.074*force, -spread-.07*walk, -.068*drag-.05*force, .085*force+.049*drag, .09*breath-.07*walk]
		"boss_warden":
			var heave := -.093*force+.029*breath+.061*walk+.07*sag
			target = [heave, -.075*force+.038*drag, heave*.76, -.05*force+.026*drag, .042*breath-.08*walk, .062*drag-.073*force]
	# Damped hinges trail the larger joints. Substeps keep impacts stable at low FPS.
	var steps := maxi(1,ceili(delta*120.0))
	var dt := delta/steps
	for i in 6:
		var frequency := 26.0 if i%2 else 40.0
		for j in steps:
			speed[i] += ((target[i]-angles[i])*frequency-1.48*speed[i])*frequency*dt
			angles[i] += speed[i]*dt
	material.set_shader_parameter("turns",angles)
