class_name WeaponVfx
extends Node2D
## 13 类武器程序化高辨识度刀光、枪芒、重砸震波、居合斩线与瞬步残影渲染器
## 动态贴合每把武器的真实攻击距离(reach)、朝向(aim_dir)、连击段数方向与武器品质色彩！

enum Kind { SLASH_ARC, THRUST_LANCE, SLAM_SHOCK, SPIN_RING, IAIDO_CUT, BLAST_CONE, AFTERIMAGE }

var kind: int = Kind.SLASH_ARC
var life: float = 0.0
var max_life: float = 0.16
var radius: float = 44.0
var base_angle: float = 0.0
var sweep_from: float = -1.25
var sweep_to: float = 1.15
var core_col: Color = Color("#8ce6eb")
var edge_col: Color = Color("#ffffff")
var dark_col: Color = Color("#120c1c")
var thickness: float = 11.0
var is_double: bool = false
var ghost_facing: int = 1
var sparks: Array[Dictionary] = []


static func palette_for(subtype: String, tier: int = 1, is_finisher: bool = false) -> Dictionary:
	var core := Color("#9be8f0")
	var edge := Color("#ffffff")
	match subtype:
		"blade":
			core = Color("#ff4d6d") if tier >= 3 or is_finisher else Color("#e87a90")
			edge = Color("#fff0f3")
		"sword":
			core = Color("#fae078") if (tier >= 5 or is_finisher) else Color("#7ee0f5")
			edge = Color("#ffffff")
		"dagger":
			core = Color("#cfa8f5") if not is_finisher else Color("#ff5c8a")
			edge = Color("#f8f0ff")
		"axe":
			core = Color("#ff784f") if not is_finisher else Color("#ff3b56")
			edge = Color("#ffe7b8")
		"mace":
			core = Color("#f5c85c")
			edge = Color("#fff9dc")
		"flail":
			core = Color("#ff8a5c")
			edge = Color("#ffe8c2")
		"spear":
			core = Color("#74e3ff") if tier < 5 else Color("#fae078")
			edge = Color("#ffffff")
		"shield":
			core = Color("#6ad4e8")
			edge = Color("#eaffff")
		"shortbow", "longbow":
			core = Color("#84f0a8")
			edge = Color("#f2fff6")
		"crossbow":
			core = Color("#74d8ff")
			edge = Color("#ffffff")
		"matchlock", "handcannon":
			core = Color("#ff944d")
			edge = Color("#fff3c4")
	return {"core": core, "edge": edge}


## 生成挥砍弧形刀光（支持正劈 dir_sign=1、反撩 dir_sign=-1、终结双层重斩 is_finisher=true）
static func spawn_slash(parent: Node, pos: Vector2, aim_dir: Vector2, reach: float,
		subtype: String, combo_step: int = 0, is_finisher: bool = false, tier: int = 1) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.SLASH_ARC
	node.global_position = pos
	node.z_index = 14
	node.radius = clampf(reach * 0.96, 26.0, 96.0)
	node.base_angle = aim_dir.angle()
	var pal: Dictionary = palette_for(subtype, tier, is_finisher)
	node.core_col = pal["core"]
	node.edge_col = pal["edge"]

	var dir_sign: float = -1.0 if (combo_step % 2 == 1) else 1.0
	if aim_dir.x < -0.05:
		dir_sign = -dir_sign
	var half_span: float = 1.18
	match subtype:
		"dagger":
			half_span = 0.95 if not is_finisher else 1.65
			node.thickness = 8.0 if not is_finisher else 12.0
			node.max_life = 0.12 if not is_finisher else 0.18
		"blade":
			half_span = 1.38 if not is_finisher else 1.72
			node.thickness = 10.5 if not is_finisher else 15.0
			node.max_life = 0.15 if not is_finisher else 0.22
		"axe":
			half_span = 1.32 if not is_finisher else 1.58
			node.thickness = 16.5 if not is_finisher else 22.0
			node.max_life = 0.19 if not is_finisher else 0.25
		"mace":
			half_span = 1.24
			node.thickness = 17.5 if not is_finisher else 23.0
			node.max_life = 0.20 if not is_finisher else 0.26
		"flail":
			half_span = 1.55
			node.thickness = 14.0
			node.max_life = 0.20
		"shield":
			half_span = 0.88
			node.thickness = 15.0
			node.max_life = 0.15
		_:
			half_span = 1.26 if not is_finisher else 1.62
			node.thickness = 12.5 if not is_finisher else 17.5
			node.max_life = 0.16 if not is_finisher else 0.22

	node.sweep_from = -half_span * dir_sign
	node.sweep_to = half_span * dir_sign
	node.is_double = is_finisher
	node._seed_sparks(7 if is_finisher else 4, node.radius)
	parent.add_child(node)


## 生成突刺枪芒 / 匕首疾刺锋线（长枪破风锥 + 气环 / 匕首寒芒针）
static func spawn_thrust(parent: Node, pos: Vector2, aim_dir: Vector2, reach: float,
		subtype: String, combo_step: int = 0, is_finisher: bool = false, tier: int = 1) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.THRUST_LANCE
	node.global_position = pos
	node.z_index = 14
	node.radius = clampf(reach * 1.12, 32.0, 112.0)
	var jitter: float = 0.0
	if subtype == "dagger" and not is_finisher:
		jitter = [-0.10, 0.11, -0.05, 0.0][combo_step % 4]
	node.base_angle = aim_dir.angle() + jitter
	var pal: Dictionary = palette_for(subtype, tier, is_finisher)
	node.core_col = pal["core"]
	node.edge_col = pal["edge"]
	node.thickness = (9.5 if subtype == "spear" else 6.8) * (1.35 if is_finisher else 1.0)
	node.max_life = 0.16 if is_finisher else 0.12
	node.is_double = is_finisher or (subtype == "spear")
	node._seed_sparks(6 if is_finisher else 3, node.radius * 0.85)
	parent.add_child(node)


## 生成重武器砸地震波 / 盾击冲击波
static func spawn_slam_shock(parent: Node, pos: Vector2, radius_px: float, subtype: String = "mace") -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.SLAM_SHOCK
	node.global_position = pos
	node.z_index = 13
	node.radius = clampf(radius_px, 32.0, 96.0)
	var pal: Dictionary = palette_for(subtype, 4, true)
	node.core_col = pal["core"]
	node.edge_col = pal["edge"]
	node.max_life = 0.24
	node._seed_sparks(9, node.radius)
	parent.add_child(node)


## 生成 360° 旋风斩环（匕首 4 段终结回旋 / 连枷横扫 / 蓄力旋斩）
static func spawn_spin_ring(parent: Node, pos: Vector2, radius_px: float, subtype: String = "dagger") -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.SPIN_RING
	node.global_position = pos
	node.z_index = 14
	node.radius = clampf(radius_px, 30.0, 88.0)
	var pal: Dictionary = palette_for(subtype, 4, true)
	node.core_col = pal["core"]
	node.edge_col = pal["edge"]
	node.thickness = 12.0
	node.max_life = 0.20
	node._seed_sparks(8, node.radius)
	parent.add_child(node)


## 生成居合拔刀一闪横斩线 / 狙击破空束
static func spawn_iaido_line(parent: Node, start_pos: Vector2, end_pos: Vector2, subtype: String = "blade") -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.IAIDO_CUT
	node.global_position = start_pos
	node.z_index = 15
	var diff: Vector2 = end_pos - start_pos
	node.radius = maxf(36.0, diff.length())
	node.base_angle = diff.angle()
	var pal: Dictionary = palette_for(subtype, 5, true)
	node.core_col = pal["core"]
	node.edge_col = pal["edge"]
	node.max_life = 0.24
	node._seed_sparks(8, node.radius * 0.7)
	parent.add_child(node)


## 生成火器/短筒炮喷射扇面或长弓破风气锥
static func spawn_muzzle_cone(parent: Node, pos: Vector2, aim_dir: Vector2, length_px: float, spread_rad: float, subtype: String) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.BLAST_CONE
	node.global_position = pos
	node.z_index = 14
	node.radius = length_px
	node.base_angle = aim_dir.angle()
	node.sweep_from = -spread_rad
	node.sweep_to = spread_rad
	var pal: Dictionary = palette_for(subtype, 4, true)
	node.core_col = pal["core"]
	node.edge_col = pal["edge"]
	node.max_life = 0.16
	node._seed_sparks(6, length_px)
	parent.add_child(node)


## 生成瞬步 / 侧闪 / 瞬切突袭 / 处决冲刺残影
static func spawn_afterimage(parent: Node, pos: Vector2, facing_dir: int, tint: Color = Color(0.55, 0.90, 0.96, 0.52)) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var node := WeaponVfx.new()
	node.kind = Kind.AFTERIMAGE
	node.global_position = pos
	node.z_index = 3
	node.ghost_facing = facing_dir
	node.core_col = tint
	node.max_life = 0.18
	parent.add_child(node)


func _seed_sparks(cnt: int, span: float) -> void:
	sparks.clear()
	for i in range(cnt):
		var a: float = base_angle + randf_range(-0.95, 0.95)
		var spd: float = randf_range(span * 1.4, span * 3.1)
		sparks.append({
			"pos": Vector2(cos(a), sin(a)) * randf_range(6.0, span * 0.55),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"sz": randf_range(1.6, 3.2),
		})


func _process(delta: float) -> void:
	life += delta
	if life >= max_life:
		queue_free()
		return
	for sp in sparks:
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
		sp["vel"] = (sp["vel"] as Vector2) * (1.0 - minf(0.9, delta * 9.0))
	queue_redraw()


func _draw() -> void:
	var p: float = clampf(life / maxf(0.01, max_life), 0.0, 1.0)
	var fade: float = 1.0 - p * p

	match kind:
		Kind.SLASH_ARC:
			_draw_crescent_slash(p, fade)
		Kind.THRUST_LANCE:
			_draw_thrust_lance(p, fade)
		Kind.SLAM_SHOCK:
			_draw_slam_shock(p, fade)
		Kind.SPIN_RING:
			_draw_spin_ring(p, fade)
		Kind.IAIDO_CUT:
			_draw_iaido_cut(p, fade)
		Kind.BLAST_CONE:
			_draw_blast_cone(p, fade)
		Kind.AFTERIMAGE:
			_draw_afterimage(p, fade)

	for sp in sparks:
		var spos: Vector2 = sp["pos"]
		var ssz: float = float(sp["sz"]) * fade
		if ssz > 0.4:
			draw_rect(Rect2(spos - Vector2(ssz * 0.5, ssz * 0.5), Vector2(ssz, ssz)), Color(edge_col.r, edge_col.g, edge_col.b, fade * 0.9))


func _draw_crescent_slash(p: float, fade: float) -> void:
	# 刀光前 45% 极速挥展，后 55% 尾部收束消散，呈现凌厉新月弧带！
	var head_t: float = clampf(p / 0.42, 0.0, 1.0)
	var tail_t: float = clampf((p - 0.14) / 0.86, 0.0, 1.0)
	var a0: float = base_angle + lerpf(sweep_from, sweep_to, tail_t * 0.68)
	var a1: float = base_angle + lerpf(sweep_from, sweep_to, ease(head_t, 0.35))
	var steps: int = 16
	if absf(a1 - a0) < 0.05:
		return

	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	var edge_pts := PackedVector2Array()
	var cur_r: float = radius * (0.92 + 0.12 * head_t)
	var cur_w: float = thickness * (1.0 - p * 0.52)

	for i in range(steps + 1):
		var u: float = float(i) / float(steps)
		var ang: float = lerpf(a0, a1, u)
		# 两端尖锐收窄、中前段饱满的新月刀肚曲线
		var belly: float = sin(pow(u, 0.72) * PI)
		var dir_v := Vector2(cos(ang), sin(ang))
		outer_pts.append(dir_v * (cur_r + belly * 2.5))
		inner_pts.append(dir_v * maxf(4.0, cur_r - cur_w * belly))
		edge_pts.append(dir_v * (cur_r + belly * 2.5))

	var poly := PackedVector2Array()
	poly.append_array(outer_pts)
	for j in range(inner_pts.size() - 1, -1, -1):
		poly.append(inner_pts[j])

	if poly.size() >= 6:
		draw_colored_polygon(poly, Color(core_col.r, core_col.g, core_col.b, 0.82 * fade))
	if edge_pts.size() >= 2:
		draw_polyline(edge_pts, Color(edge_col.r, edge_col.g, edge_col.b, 0.96 * fade), 2.4 * fade + 0.8)
	# 终结技双层交叉内弧与残光斩痕
	if is_double:
		draw_arc(Vector2.ZERO, cur_r * 0.72, minf(a0, a1), maxf(a0, a1), 14,
			Color(edge_col.r, edge_col.g, edge_col.b, 0.65 * fade), 2.2 * fade)


func _draw_thrust_lance(p: float, fade: float) -> void:
	var ext: float = ease(clampf(p / 0.38, 0.0, 1.0), 0.3)
	var dir_v := Vector2(cos(base_angle), sin(base_angle))
	var perp := Vector2(-dir_v.y, dir_v.x)
	var start_d: float = lerpf(2.0, radius * 0.32, p)
	var tip_d: float = radius * (0.70 + 0.36 * ext)
	var half_w: float = thickness * 0.5 * (1.0 - p * 0.55)

	var lance := PackedVector2Array([
		dir_v * start_d,
		dir_v * lerpf(start_d, tip_d, 0.28) + perp * half_w,
		dir_v * tip_d,
		dir_v * lerpf(start_d, tip_d, 0.28) - perp * half_w,
	])
	draw_colored_polygon(lance, Color(core_col.r, core_col.g, core_col.b, 0.84 * fade))
	draw_line(dir_v * start_d, dir_v * (tip_d + 4.0), Color(edge_col.r, edge_col.g, edge_col.b, 0.98 * fade), 2.2 * fade + 0.6)
	# 枪杆破风气环
	if is_double:
		var ring_c: Vector2 = dir_v * (radius * (0.38 + p * 0.24))
		draw_arc(ring_c, half_w * 1.45 + p * 5.0, base_angle - 1.35, base_angle + 1.35, 10,
			Color(edge_col.r, edge_col.g, edge_col.b, 0.72 * fade), 1.6)


func _draw_slam_shock(p: float, fade: float) -> void:
	var r_now: float = lerpf(10.0, radius, ease(p, 0.35))
	draw_arc(Vector2.ZERO, r_now, PI + 0.15, TAU - 0.15, 16, Color(core_col.r, core_col.g, core_col.b, 0.85 * fade), 3.6 * fade + 1.0)
	draw_line(Vector2(-r_now, 0), Vector2(r_now, 0), Color(edge_col.r, edge_col.g, edge_col.b, 0.92 * fade), 2.4 * fade)
	for side in [-1.0, 1.0]:
		var spike_x: float = side * r_now * 0.78
		var tri := PackedVector2Array([
			Vector2(spike_x - 4.0, 0.0),
			Vector2(spike_x + 4.0, 0.0),
			Vector2(spike_x + side * 5.0, -14.0 * fade),
		])
		draw_colored_polygon(tri, Color(core_col.r, core_col.g, core_col.b, 0.80 * fade))


func _draw_spin_ring(p: float, fade: float) -> void:
	var r_now: float = radius * (0.86 + 0.18 * p)
	var rot_off: float = p * TAU * 0.85
	draw_arc(Vector2.ZERO, r_now, rot_off, rot_off + PI * 1.65, 22, Color(core_col.r, core_col.g, core_col.b, 0.84 * fade), thickness * 0.55 * fade + 1.5)
	draw_arc(Vector2.ZERO, r_now + 1.5, rot_off + 0.3, rot_off + PI * 1.55, 18, Color(edge_col.r, edge_col.g, edge_col.b, 0.95 * fade), 2.2 * fade)


func _draw_iaido_cut(p: float, fade: float) -> void:
	var dir_v := Vector2(cos(base_angle), sin(base_angle))
	var perp := Vector2(-dir_v.y, dir_v.x)
	var end_v: Vector2 = dir_v * radius
	var w: float = (5.5 if p < 0.35 else 3.2) * fade
	var quad := PackedVector2Array([
		Vector2.ZERO,
		end_v * 0.45 + perp * w,
		end_v,
		end_v * 0.45 - perp * w,
	])
	draw_colored_polygon(quad, Color(core_col.r, core_col.g, core_col.b, 0.86 * fade))
	draw_line(Vector2.ZERO, end_v, Color(edge_col.r, edge_col.g, edge_col.b, 0.98 * fade), 2.2 * fade + 0.5)
	# 十字寒星闪光点
	var mid: Vector2 = end_v * 0.62
	var star_r: float = 11.0 * fade
	draw_line(mid - Vector2(star_r, 0), mid + Vector2(star_r, 0), Color(edge_col.r, edge_col.g, edge_col.b, fade), 1.6)
	draw_line(mid - Vector2(0, star_r * 0.7), mid + Vector2(0, star_r * 0.7), Color(edge_col.r, edge_col.g, edge_col.b, fade), 1.6)


func _draw_blast_cone(p: float, fade: float) -> void:
	var r_now: float = radius * ease(clampf(p / 0.45, 0.0, 1.0), 0.35)
	var pts := PackedVector2Array([Vector2.ZERO])
	var steps: int = 8
	for i in range(steps + 1):
		var ang: float = base_angle + lerpf(sweep_from, sweep_to, float(i) / float(steps))
		pts.append(Vector2(cos(ang), sin(ang)) * r_now)
	if pts.size() >= 3:
		draw_colored_polygon(pts, Color(core_col.r, core_col.g, core_col.b, 0.52 * fade))
	draw_arc(Vector2.ZERO, r_now, base_angle + sweep_from, base_angle + sweep_to, 10,
		Color(edge_col.r, edge_col.g, edge_col.b, 0.90 * fade), 2.2 * fade)


func _draw_afterimage(p: float, fade: float) -> void:
	var a: float = core_col.a * fade
	var c := Color(core_col.r, core_col.g, core_col.b, a)
	# 猎人像素剪影残像（披风 + 兜帽/礼帽 + 前冲躯干）
	draw_rect(Rect2(-5.0, -28.0, 10.0, 18.0), c)
	draw_rect(Rect2(-4.0, -35.0, 8.0, 7.0), c)
	draw_rect(Rect2(-6.0 * ghost_facing - 3.0, -25.0, 7.0, 14.0), Color(core_col.r, core_col.g, core_col.b, a * 0.65))
	draw_rect(Rect2(-4.0, -10.0, 3.0, 10.0), c)
	draw_rect(Rect2(1.0, -10.0, 3.0, 10.0), c)
