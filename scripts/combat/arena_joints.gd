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
# The Sprite2D still owns the frame and facing. A shared grid of triangles lets
# the shoulders carry their elbows beyond the original rectangular silhouette.
var skin: MeshInstance2D
var gesture := &""
var side := 1.0
var _frame_size := Vector2.ZERO
var _sag := 0.0

static func _grid(size: Vector2) -> ArrayMesh:
	var cols := ceili(size.x / 4.0)
	var rows := ceili(size.y / 4.0)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in rows + 1:
		for x in cols + 1:
			var at := Vector2(x, y) / Vector2(cols, rows)
			uv.append(at)
			points.append(at * size)
			if x == 0 or y == 0: continue
			var d := points.size() - 1
			var a := d - cols - 2
			indices.append_array(PackedInt32Array([a, a + 1, d, a, d, d - 1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


func _cell(body: Sprite2D) -> void:
	skin.position = body.get_rect().position
	skin.scale.x = -1.0 if body.flip_h else 1.0
	if body.flip_h: skin.position.x += _frame_size.x
	material.set_shader_parameter("cell", Vector2(body.frame_coords))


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
	if body.hframes == 1:
		material.set_shader_parameter("anatomy",{"mini_spider_queen":1,"mini_crimson_duke":2,"boss_warden":3}.get(enemy.kind,0))
	_frame_size = body.get_rect().size
	skin = MeshInstance2D.new()
	skin.texture = body.texture
	skin.mesh = _grid(_frame_size)
	skin.material = material
	skin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(skin)
	body.self_modulate.a = 0.0
	_cell(body)
	_layout(3 if body.hframes == 1 else 0)


# Freeze the actual last pose, including the current cloak/hand positions.
# No reference to the enemy is kept alive after rewards have dropped.
func dissolve(parent: Node, ink: Color, sink: bool) -> void:
	var remains := MeshInstance2D.new()
	remains.mesh = skin.mesh
	remains.texture = skin.texture
	remains.material = material.duplicate()
	remains.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	remains.z_as_relative = false
	remains.z_index = 7
	parent.add_child(remains)
	remains.global_transform = skin.global_transform
	var effect := remains.material as ShaderMaterial
	effect.set_shader_parameter("ember",ink)
	if enemy.kind=="mini_crimson_duke" and is_instance_valid(enemy.arena_form):
		# Only the detached mesh survives. Damage, drops and portal access
		# still resolve on the lethal tick.
		effect.set_shader_parameter("ember",Color("ffbf64"))
		effect.set_shader_parameter("quiet",AudioManager.reduce_flash)
		var part := remains.create_tween().set_parallel()
		part.tween_method(func(v: float): effect.set_shader_parameter("parting",v),0.0,1.0,1.34)
		part.tween_method(func(v: float): effect.set_shader_parameter("crumble",v),0.0,1.0,.95).set_delay(.52)
		part.tween_property(remains,"position:y",remains.position.y-23,.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		part.chain().tween_callback(remains.queue_free)
		return
	var t := remains.create_tween().set_parallel()
	t.tween_method(func(progress: float): effect.set_shader_parameter("crumble",progress),0.0,1.0,.82)
	t.tween_property(remains,"position:y",remains.position.y+(21.0 if sink else -31.0),.82).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(remains.queue_free)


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
	_cell(body)
	var ready := key in [CaveEnemy.Pose.PREPARE,CaveEnemy.Pose.COIL,CaveEnemy.Pose.LOCK,CaveEnemy.Pose.CHANNEL]
	var striking := key in [CaveEnemy.Pose.STRIKE,CaveEnemy.Pose.FOLLOW]
	_layout(3 if awakened else (1 if ready else (2 if striking else 0)))
	age += delta
	var walk := 0.0
	var swing := 0.0
	if not awakened:
		if ready and enemy._windup_total > 0.0:
			draw_back = smoothstep(0.0, .75, 1.0 - enemy._telegraph_t / enemy._windup_total)
		else:
			draw_back = 0.0
		if striking: recoil = maxf(float(enemy._queen_airborne),enemy._strike_pose / enemy.strike_pose_time())
		if enemy.is_on_floor() and key <= CaveEnemy.Pose.WALK_C:
			stride += enemy.velocity.x * delta * .116
			var pace := minf(1.,absf(enemy.velocity.x)/80.)
			walk = sin(stride)*pace
			swing = cos(stride)*pace
	var breath := sin(age*3.1)
	var drag := sin(age*3.1-1.2)
	var force := draw_back*(1.0-clampf(recoil*2,0,1)) - 1.35*recoil
	_sag = move_toward(_sag, 1.0 if tired else 0.0, 6.0 * delta)
	var sag := smoothstep(0.0, 1.0, _sag)
	var bow := Vector2(.85 * breath, 1.4 * breath + sag * 4.0)
	if not awakened:
		bow += Vector2(2.5 * walk - 3.5 * force, -2.1 * absf(swing) + 1.7 * draw_back)
		if key == CaveEnemy.Pose.HURT: bow.x -= 3.0
		if key == CaveEnemy.Pose.SETTLE: bow.y += 2.0
	else:
		bow.x += side * (-4.0 * draw_back + 6.0 * recoil)
		bow.y += -4.0 * draw_back + 6.0 * recoil + 5.0 * sag
	material.set_shader_parameter("weight_shift", Vector4(bow.x,bow.y,walk,swing))
	material.set_shader_parameter("shield_gap", 10.0 * sag if awakened and enemy.kind == "boss_warden" else 0.0)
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
	if awakened:
		# Near and far limbs lead on different beats. Use the committed side,
		# never the changing player position, even on a second lock.
		match gesture:
			&"claw", &"pinch":
				var left := 1.0 if side < 0.0 or gesture == &"pinch" else .24
				var right := 1.0 if side > 0.0 or gesture == &"pinch" else .24
				target = [.16*force*left, .08*force*left-.06*sag, -.16*force*right, -.08*force*right+.06*sag, .064*drag, -.07*breath]
			&"curtain":
				target = [.11*force+.04*breath, .07*drag, -.11*force-.04*breath, -.07*drag, -.10*force, .08*breath]
			&"gates":
				target = [.18*force+.05*breath,.08*drag,-.18*force-.05*breath,-.08*drag,-.12*force,.07*drag]
			&"diagonal":
				target = [.19*force*side, .09*drag,.19*force*side,.09*drag,-.20*force,.10*recoil]
			&"sweep":
				target = [-.14*force,.10*drag,.23*force,.12*drag,.24*force,.12*force]
			&"plunge":
				target = [-.18*force,-.10*force,.18*force,.10*force,-.23*force,-.12*force]
			&"thunder":
				target = [-.18*force,-.08*force,-.16*force,-.10*force,.07*force,.04*drag]
			&"root":
				target = [-.20*force,-.06*drag,.20*force,.06*drag,.07*breath,.13*force]
			&"fan":
				target = [.16*force*side,.08*drag,.16*force*side,-.08*drag,-.14*force*side,.11*breath]
	# Damped hinges trail the larger joints. Substeps keep impacts stable at low FPS.
	var steps := maxi(1,ceili(delta*120.0))
	var dt := delta/steps
	for i in 6:
		var frequency := (45.0 if i%2 else 68.0) if recoil > .65 else (26.0 if i%2 else 40.0)
		for j in steps:
			speed[i] += ((target[i]-angles[i])*frequency-1.48*speed[i])*frequency*dt
			angles[i] += speed[i]*dt
	material.set_shader_parameter("turns",angles)
