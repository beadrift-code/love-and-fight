extends Node2D
## Unified Pixel-Art Shader + Native Pixel-Particle Combat VFX System
## (Built on Godot 4 Pixel Slash Shader + pixelfx-godot principles: ZERO smooth vector circles/lines!)
## - Curved Blade Slashes, 360 Spin Sweeps, Iaido Rifts & Ground Shockwaves via pixel_slash_vfx.gdshader
## - Sekiro Clash/Deflect Starbursts, Ranged Bolt-Slice & Execution Flashes via pixel_impact_vfx.gdshader
## - Gravity-bouncing 1x1/2x2 integer-snapped pixel sparks, stone shards, blood-mist & blood-siphon wisps

enum Kind { SLASH, CLASH, DEFLECT, IAIDO_RIFT, SHOCKWAVE, RANGED_DEFLECT, EXECUTION, BLOOD_MIST, SPIN_SLASH, BLOOD_SIPHON }

const SLASH_SHADER := preload("res://scripts/effects/pixel_slash_vfx.gdshader")
const IMPACT_SHADER := preload("res://scripts/effects/pixel_impact_vfx.gdshader")

var kind: int = Kind.CLASH
var duration: float = 0.24
var age: float = 0.0
var accent: Color = Color("#ffcf68")
var secondary: Color = Color("#ff3b6b")
var target_world: Vector2 = Vector2.ZERO
var _quad: ColorRect = null
var _mat: ShaderMaterial = null
var _sparks: Array[Dictionary] = []
var _shards: Array[Dictionary] = []


func _setup_shader_quad(shader: Shader, quad_size: Vector2, rot: float = 0.0, grid: float = 48.0) -> ShaderMaterial:
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("pixel_grid", grid)
	_quad = ColorRect.new()
	_quad.size = quad_size
	_quad.position = -quad_size * 0.5
	_quad.pivot_offset = quad_size * 0.5
	_quad.rotation = rot
	_quad.material = _mat
	_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_quad)
	return _mat


static func spawn_slash_arc(parent: Node, world_pos: Vector2, aim_dir: Vector2, reach: float = 72.0,
		col_mid: Color = Color("#ff2e54"), col_edge: Color = Color("#6e0d24"),
		flip_y: bool = false, style_idx: int = 0) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.SLASH
	fx.global_position = world_pos.round()
	fx.duration = 0.17 if style_idx == 0 else 0.20
	fx.accent = col_mid
	fx.secondary = Color("#fff8e0")
	fx.z_as_relative = false
	fx.z_index = 14
	var sz := maxf(88.0, reach * 1.85)
	var quad_sz := Vector2(sz, sz * 0.42) if style_idx == 2 else Vector2(sz, sz)
	var m := fx._setup_shader_quad(SLASH_SHADER, quad_sz, aim_dir.angle(), clampf(sz * 0.68, 44.0, 68.0))
	m.set_shader_parameter("style", style_idx)
	m.set_shader_parameter("col_core", Color("#fffbe8"))
	m.set_shader_parameter("col_mid", col_mid)
	m.set_shader_parameter("col_edge", col_edge)
	m.set_shader_parameter("flip_y", -1.0 if flip_y else 1.0)
	# Crisp sparse directional pixel embers along the cut
	var base_ang := aim_dir.angle()
	for i in 7:
		var a := base_ang + randf_range(-0.85, 0.85)
		var r := randf_range(reach * 0.45, reach * 0.92)
		fx._sparks.append({
			"p": Vector2.from_angle(a) * r * 0.55,
			"v": Vector2.from_angle(a) * randf_range(55.0, 145.0),
			"sz": 2.0 if i % 3 == 0 else 1.0,
			"hot": i % 3 == 0,
		})
	parent.add_child(fx)


static func spawn_clash_burst(parent: Node, world_pos: Vector2, streak: int = 1) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.CLASH
	fx.global_position = world_pos.round()
	fx.duration = 0.28
	fx.accent = Color("#ffcf4a") if streak < 3 else Color("#ff7238")
	fx.secondary = Color("#fffdf0")
	fx.z_as_relative = false
	fx.z_index = 15
	var sz := clampf(68.0 + float(streak) * 8.0, 68.0, 92.0)
	var m := fx._setup_shader_quad(IMPACT_SHADER, Vector2(sz, sz), randf_range(-0.4, 0.4), 48.0)
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("col_core", Color("#ffffff"))
	m.set_shader_parameter("col_mid", fx.accent)
	m.set_shader_parameter("col_edge", Color("#e83424"))
	var count := mini(26, 18 + streak * 3)
	for i in count:
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(95.0, 265.0)
		fx._sparks.append({
			"p": Vector2.ZERO,
			"v": Vector2.from_angle(ang) * spd + Vector2(0.0, -55.0),
			"sz": 2.0 if i % 2 == 0 else 1.0,
			"hot": i % 3 == 0,
		})
	parent.add_child(fx)


# One short steel impact at the blade. Keep the broad deflect wave for bosses.
static func spawn_blade_parry(parent: Node, contact: Vector2, side: int) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.DEFLECT
	fx.global_position = contact.round()
	fx.duration = 0.20
	fx.accent = Color("#ffb749")
	fx.secondary = Color("#fff8d4")
	fx.z_as_relative = false
	fx.z_index = 21
	var m := fx._setup_shader_quad(IMPACT_SHADER, Vector2(31, 31), 0.0, 31.0)
	m.set_shader_parameter("mode", 1)
	m.set_shader_parameter("col_core", Color.WHITE)
	m.set_shader_parameter("col_mid", Color("#ffe995"))
	m.set_shader_parameter("col_edge", Color("#efa139"))
	for i in 11:
		var angle := randf_range(-1.25, 0.70)
		var velocity := Vector2.from_angle(angle) * randf_range(70.0, 205.0)
		velocity.x *= side
		fx._sparks.append({
			"p": Vector2.ZERO, "v": velocity,
			"sz": 2.0 if i % 4 == 0 else 1.0, "hot": i % 3 != 2,
		})
	parent.add_child(fx)


static func spawn_deflect_burst(parent: Node, world_pos: Vector2, push_dir: Vector2) -> void:
	# Nine Sols / Sekiro-grade Perfect Parry burst: explosive golden jagged sunburst + directional shockwave crescent + 24 bouncing sparks!
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.DEFLECT
	fx.global_position = world_pos.round()
	fx.duration = 0.30
	fx.accent = Color("#ffcf42")
	fx.secondary = Color("#ffffff")
	fx.z_as_relative = false
	fx.z_index = 15
	var dir := push_dir.normalized() if push_dir.length_squared() > 0.01 else Vector2.RIGHT
	var m := fx._setup_shader_quad(IMPACT_SHADER, Vector2(82.0, 82.0), dir.angle(), 52.0)
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("col_core", Color("#ffffff"))
	m.set_shader_parameter("col_mid", Color("#ffd448"))
	m.set_shader_parameter("col_edge", Color("#ff5a28"))
	var base_ang := dir.angle()
	for i in 24:
		var fan := randf_range(-1.15, 1.15) if i < 18 else randf_range(-PI, PI)
		var ang := base_ang + fan
		var spd := randf_range(105.0, 290.0)
		fx._sparks.append({
			"p": Vector2.ZERO,
			"v": Vector2.from_angle(ang) * spd + Vector2(0.0, -58.0),
			"sz": 2.0 if i % 2 == 0 else 1.0,
			"hot": i % 3 != 2,
		})
	parent.add_child(fx)


static func spawn_iaido_rift(parent: Node, from_world: Vector2, to_world: Vector2) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.IAIDO_RIFT
	var delta_v := to_world - from_world
	var mid := (from_world + to_world) * 0.5
	fx.global_position = mid.round()
	fx.duration = 0.24
	fx.accent = Color("#ff2850")
	fx.secondary = Color("#fff6dc")
	fx.z_as_relative = false
	fx.z_index = 14
	var length := maxf(84.0, delta_v.length())
	var m := fx._setup_shader_quad(SLASH_SHADER, Vector2(length, 32.0), delta_v.angle(), 64.0)
	m.set_shader_parameter("style", 2)
	m.set_shader_parameter("col_core", Color("#fffbe8"))
	m.set_shader_parameter("col_mid", Color("#ff2850"))
	m.set_shader_parameter("col_edge", Color("#6e0a24"))
	var axis := delta_v.normalized() if delta_v.length_squared() > 1.0 else Vector2.RIGHT
	var perp := axis.orthogonal()
	for i in 14:
		var offset := axis * randf_range(-length * 0.45, length * 0.45)
		fx._sparks.append({
			"p": offset,
			"v": perp * randf_range(-42.0, 42.0) + axis * randf_range(25.0, 85.0),
			"sz": 2.0 if i % 3 == 0 else 1.0,
			"hot": i % 3 == 0,
		})
	parent.add_child(fx)


static func spawn_ground_shockwave(parent: Node, world_pos: Vector2, rad: float = 84.0, col: Color = Color("#ff2e58")) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.SHOCKWAVE
	fx.global_position = world_pos.round()
	fx.duration = 0.34
	fx.accent = col
	fx.secondary = Color("#ffda82")
	fx.z_as_relative = false
	fx.z_index = 14
	var m := fx._setup_shader_quad(SLASH_SHADER, Vector2(rad * 2.1, rad * 0.9), 0.0, 56.0)
	m.set_shader_parameter("style", 3)
	m.set_shader_parameter("col_core", Color("#ffefc2"))
	m.set_shader_parameter("col_mid", col)
	m.set_shader_parameter("col_edge", Color("#5c0e22"))
	for i in 14:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		fx._shards.append({
			"p": Vector2(side * randf_range(4.0, 16.0), -2.0),
			"v": Vector2(side * randf_range(55.0, 175.0), randf_range(-175.0, -65.0)),
			"sz": 3.0 if i % 4 == 0 else 2.0,
			"hot": i % 3 == 0,
		})
	parent.add_child(fx)


static func spawn_spin_slash(parent: Node, world_pos: Vector2, rad: float = 78.0, facing_dir: float = 1.0) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.SPIN_SLASH
	fx.global_position = world_pos.round()
	fx.duration = 0.24
	fx.accent = Color("#ff2854")
	fx.secondary = Color("#ffe596")
	fx.z_as_relative = false
	fx.z_index = 14
	var m := fx._setup_shader_quad(SLASH_SHADER, Vector2(rad * 2.1, rad * 1.05), 0.0, 58.0)
	m.set_shader_parameter("style", 1)
	m.set_shader_parameter("col_core", Color("#fffbe8"))
	m.set_shader_parameter("col_mid", Color("#ff2854"))
	m.set_shader_parameter("col_edge", Color("#690a22"))
	m.set_shader_parameter("flip_y", 1.0 if facing_dir >= 0.0 else -1.0)
	for i in 10:
		var ang := randf_range(0.0, TAU)
		var r := randf_range(rad * 0.55, rad * 0.95)
		fx._sparks.append({
			"p": Vector2(cos(ang) * r, sin(ang) * r * 0.34),
			"v": Vector2(-sin(ang) * facing_dir, cos(ang) * facing_dir * 0.34) * randf_range(90.0, 170.0),
			"sz": 2.0 if i % 3 == 0 else 1.0,
			"hot": i % 3 == 0,
		})
	parent.add_child(fx)


static func spawn_ranged_deflect(parent: Node, world_pos: Vector2, normal_dir: Vector2) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.RANGED_DEFLECT
	fx.global_position = world_pos.round()
	fx.duration = 0.22
	fx.accent = Color("#ff466e")
	fx.secondary = Color("#ffffff")
	fx.z_as_relative = false
	fx.z_index = 15
	var dir := normal_dir.normalized() if normal_dir.length_squared() > 0.01 else Vector2.LEFT
	var m := fx._setup_shader_quad(IMPACT_SHADER, Vector2(46.0, 46.0), dir.angle(), 34.0)
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("col_core", Color("#ffffff"))
	m.set_shader_parameter("col_mid", Color("#ff5078"))
	m.set_shader_parameter("col_edge", Color("#ffd57a"))
	var base := dir.angle()
	for i in 10:
		var ang := base + randf_range(-0.85, 0.85)
		fx._sparks.append({
			"p": Vector2.ZERO,
			"v": Vector2.from_angle(ang) * randf_range(95.0, 210.0),
			"sz": 2.0 if i % 2 == 0 else 1.0,
			"hot": i % 2 == 0,
		})
	parent.add_child(fx)


static func spawn_execution_flash(parent: Node, world_pos: Vector2, cut_dir: Vector2) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.EXECUTION
	fx.global_position = world_pos.round()
	fx.duration = 0.34
	fx.accent = Color("#ff244e")
	fx.secondary = Color("#ffec9c")
	fx.z_as_relative = false
	fx.z_index = 16
	var dir := cut_dir.normalized() if cut_dir.length_squared() > 0.01 else Vector2(1.0, -0.45).normalized()
	var m := fx._setup_shader_quad(IMPACT_SHADER, Vector2(116.0, 116.0), dir.angle(), 56.0)
	m.set_shader_parameter("mode", 3)
	m.set_shader_parameter("col_core", Color("#ffffff"))
	m.set_shader_parameter("col_mid", Color("#ff244e"))
	m.set_shader_parameter("col_edge", Color("#ffdd78"))
	for i in 18:
		var ang := randf_range(0.0, TAU)
		fx._sparks.append({
			"p": Vector2.ZERO,
			"v": Vector2.from_angle(ang) * randf_range(80.0, 240.0) + Vector2(0, -35),
			"sz": 2.0 if i % 2 == 0 else 1.0,
			"hot": i % 2 == 0,
		})
	parent.add_child(fx)


static func spawn_blood_mist(parent: Node, world_pos: Vector2) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.BLOOD_MIST
	fx.global_position = world_pos.round()
	fx.duration = 0.48
	fx.accent = Color("#c81d3d")
	fx.secondary = Color("#ff5072")
	fx.z_as_relative = false
	fx.z_index = 11
	for i in 5:
		fx._shards.append({
			"p": Vector2(randf_range(-10.0, 10.0), randf_range(-18.0, 6.0)),
			"v": Vector2(randf_range(-16.0, 16.0), randf_range(12.0, 38.0)),
			"sz": 2.0 if i % 2 == 0 else 1.0,
			"hot": i == 0,
		})
	parent.add_child(fx)


static func spawn_blood_siphon(parent: Node, from_world: Vector2, to_world: Vector2) -> void:
	# Subtle gothic crimson wisps arcing into Crimson Duke on lifesteal (replaces ugly green fire-ring!)
	if parent == null or DisplayServer.get_name().contains("headless"): return
	var fx := new()
	fx.kind = Kind.BLOOD_SIPHON
	fx.global_position = from_world.round()
	fx.target_world = to_world
	fx.duration = 0.30
	fx.accent = Color("#d91e46")
	fx.secondary = Color("#ff7a92")
	fx.z_as_relative = false
	fx.z_index = 12
	for i in 6:
		fx._shards.append({
			"p": Vector2(randf_range(-8.0, 8.0), randf_range(-10.0, 8.0)),
			"arc": randf_range(-22.0, 22.0),
			"sz": 2.0 if i % 2 == 0 else 1.0,
			"hot": i % 3 == 0,
		})
	parent.add_child(fx)


func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	var u := clampf(age / duration, 0.0, 1.0)
	if _mat != null:
		_mat.set_shader_parameter("progress", u)
	for s: Dictionary in _sparks:
		var v: Vector2 = s["v"]
		var p: Vector2 = s["p"]
		v.y += 420.0 * delta
		v *= (1.0 - 2.6 * delta)
		p += v * delta
		s["v"] = v
		s["p"] = p
	for sh: Dictionary in _shards:
		if kind == Kind.BLOOD_SIPHON:
			continue
		var v: Vector2 = sh["v"]
		var p: Vector2 = sh["p"]
		v.y += (520.0 if kind == Kind.SHOCKWAVE else 90.0) * delta
		p += v * delta
		if kind == Kind.SHOCKWAVE and p.y > 2.0:
			p.y = 2.0
			v.y = -absf(v.y) * 0.38
			v.x *= 0.65
		sh["v"] = v
		sh["p"] = p
	queue_redraw()


func _draw() -> void:
	var u := clampf(age / duration, 0.0, 1.0)
	var fade := clampf(1.0 - smoothstep(0.35, 1.0, u), 0.0, 1.0)
	# Strictly integer-snapped native pixel particles with velocity-stretched hot spark tails!
	for s: Dictionary in _sparks:
		var p: Vector2 = (s["p"] as Vector2).round()
		var sz := float(s["sz"])
		var col := Color(secondary if (bool(s["hot"]) and u < 0.45) else accent, fade)
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col)
		if u < 0.68:
			var v: Vector2 = s["v"]
			var vn := v.normalized()
			var t1 := (p - vn * 2.0).round()
			var t2 := (p - vn * 4.0).round()
			draw_rect(Rect2(t1, Vector2(sz, sz)), Color(accent, fade * 0.82))
			if u < 0.45:
				draw_rect(Rect2(t2, Vector2(1.0, 1.0)), Color(Color("#e83c24"), fade * 0.65))

	if kind == Kind.BLOOD_SIPHON:
		var dst := target_world - global_position
		for sh: Dictionary in _shards:
			var start_p: Vector2 = sh["p"]
			var ctrl := start_p.lerp(dst, 0.5) + Vector2(0.0, float(sh["arc"]))
			var p1 := start_p.lerp(ctrl, u)
			var p2 := ctrl.lerp(dst, u)
			var pos := p1.lerp(p2, u).round()
			var sz := float(sh["sz"])
			draw_rect(Rect2(pos, Vector2(sz, sz)), Color(secondary if bool(sh["hot"]) else accent, fade * 0.90))
		return

	for sh: Dictionary in _shards:
		var p: Vector2 = (sh["p"] as Vector2).round()
		var sz := float(sh["sz"])
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(secondary if bool(sh["hot"]) else accent, fade * 0.88))
