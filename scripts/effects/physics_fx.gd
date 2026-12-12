class_name PhysicsFx
extends Node2D
## 轻量级高性能 2D 像素物理效果引擎（单节点批量模拟与绘制，零碎片节点开销）：
## - 岩石/矿脉/木板挖掘与爆炸物理碎块（重力抛物线、墙壁/地面弹性碰撞反弹、摩擦滚动、发光矿渣）
## - 火器黄铜弹壳/火帽抛射物理（旋转抛落、石地叮当弹跳静止）與黑火药浮力白烟
## - 弓箭/弩箭射入岩壁的实体残留与箭尾阻尼弹簧颤动（若附着方块被挖空则自动受重力掉落！）
## - 护甲崩裂金属甲片、跳弹火星反射、不同怪物受击血液/黏液/骨渣飞溅与重落地扬尘

const MAX_PARTICLES := 240
const MAX_STUCK_ARROWS := 48
const PHYS_GRAVITY := 560.0

enum PKind { DEBRIS, SPARK, CASING, GORE, SMOKE, ARMOR_SHARD, DUST }

var tile_world: TileWorld = null
var _particles: Array[Dictionary] = []
var _stuck_arrows: Array[Dictionary] = []
var _ragdolls: Array[Dictionary] = []


static func _ensure(parent: Node, world: TileWorld = null) -> PhysicsFx:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return null
	var existing := parent.get_node_or_null("__PhysicsFx") as PhysicsFx
	if existing != null:
		if world != null and existing.tile_world == null:
			existing.tile_world = world
		return existing
	var mgr := PhysicsFx.new()
	mgr.name = "__PhysicsFx"
	mgr.z_index = 11
	mgr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mgr.tile_world = world
	parent.add_child(mgr)
	return mgr


static func _add_body(mgr: PhysicsFx, d: Dictionary) -> void:
	if mgr == null:
		return
	if mgr._particles.size() >= MAX_PARTICLES:
		mgr._particles.pop_front()
	mgr._particles.append(d)


## 挖掘或炸碎地形方块时的材质物理碎块迸射
static func spawn_tile_debris(parent: Node, world: TileWorld, wpos: Vector2, tile_id: int,
		count: int = 7, impact_dir: Vector2 = Vector2.ZERO) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	var cols: Array[Color] = [Color("#6e6578"), Color("#4c4454")]
	var glow := false
	match tile_id:
		TileWorld.T_DIRT, TileWorld.T_GRASS:
			cols = [Color("#7a5542"), Color("#593c2e"), Color("#966c54")]
		TileWorld.T_STONE, TileWorld.T_CRACKED_FLOOR:
			cols = [Color("#737082"), Color("#524e61"), Color("#9693a6")]
		TileWorld.T_MOSS_COBBLE, TileWorld.T_FUNGAL_ROCK:
			cols = [Color("#4b8f8c"), Color("#56d6c4"), Color("#3e3b4f")]
			glow = (tile_id == TileWorld.T_FUNGAL_ROCK)
		TileWorld.T_DUNGEON_BRICK, TileWorld.T_ABYSS_OBSIDIAN:
			cols = [Color("#7a3b4e"), Color("#47394f"), Color("#a84c63")]
		TileWorld.T_PLATFORM, TileWorld.T_WOOD_BEAM, TileWorld.T_TORCH:
			cols = [Color("#9e7248"), Color("#704e2e"), Color("#bd8e5e")]
		TileWorld.T_WEB:
			cols = [Color("#ded5e8"), Color("#b8aec4")]
		TileWorld.T_ORE_COPPER:
			cols = [Color("#d97c45"), Color("#f2a663"), Color("#635c70")]
		TileWorld.T_ORE_IRON:
			cols = [Color("#a4adba"), Color("#687080"), Color("#d6dfeb")]
		TileWorld.T_ORE_MITHRIL:
			cols = [Color("#6ee0eb"), Color("#c7f9ff"), Color("#4b6e82")]
			glow = true
		TileWorld.T_ORE_GOLD:
			cols = [Color("#f2c249"), Color("#fff099"), Color("#8c6b2b")]
			glow = true
		TileWorld.T_ORE_BLOODSTONE:
			cols = [Color("#ff4760"), Color("#ff9aa8"), Color("#5c1f2c")]
			glow = true

	var bias: Vector2 = -impact_dir.normalized() * 55.0 if impact_dir.length_squared() > 0.01 else Vector2.ZERO
	for i in range(count):
		var ang: float = randf_range(-PI * 0.92, -PI * 0.08)
		var spd: float = randf_range(55.0, 165.0)
		var v: Vector2 = Vector2(cos(ang), sin(ang) * 1.15) * spd + bias
		_add_body(mgr, {
			"kind": PKind.DEBRIS,
			"pos": wpos + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)),
			"vel": v,
			"rot": randf() * TAU,
			"avel": randf_range(-14.0, 14.0),
			"size": Vector2(randf_range(2.2, 4.4), randf_range(2.0, 3.8)),
			"col": cols[i % cols.size()],
			"bounce": randf_range(0.35, 0.56),
			"friction": 220.0,
			"grav": 1.0,
			"life": 0.0,
			"max_life": randf_range(0.75, 1.45),
			"glow": glow,
		})


## 火器开火抛射旋转黄铜弹壳 + 枪口热浪白烟
static func spawn_shell_casing(parent: Node, world: TileWorld, pos: Vector2, eject_dir_x: float, is_heavy: bool = false) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	_add_body(mgr, {
		"kind": PKind.CASING,
		"pos": pos,
		"vel": Vector2(eject_dir_x * randf_range(52.0, 95.0), randf_range(-145.0, -105.0)),
		"rot": randf() * TAU,
		"avel": eject_dir_x * randf_range(16.0, 26.0),
		"size": Vector2(3.8 if is_heavy else 3.0, 2.0 if is_heavy else 1.5),
		"col": Color("#e85d68") if is_heavy else Color("#edc774"),
		"bounce": 0.54,
		"friction": 175.0,
		"grav": 0.95,
		"life": 0.0,
		"max_life": 1.85,
		"bounced": false,
	})
	# 黑火药浮力热烟（受负重力向上袅袅飘散）
	var smoke_cnt: int = 4 if is_heavy else 2
	for i in range(smoke_cnt):
		_add_body(mgr, {
			"kind": PKind.SMOKE,
			"pos": pos + Vector2(-eject_dir_x * 10.0 + randf_range(-3.0, 3.0), randf_range(-3.0, 2.0)),
			"vel": Vector2(-eject_dir_x * randf_range(18.0, 42.0), randf_range(-28.0, -10.0)),
			"rot": 0.0,
			"avel": 0.0,
			"size": Vector2.ONE * randf_range(3.2, 5.4),
			"col": Color(0.84, 0.82, 0.88, 0.48),
			"bounce": 0.0,
			"friction": 45.0,
			"grav": -0.08,
			"life": 0.0,
			"max_life": randf_range(0.45, 0.78),
		})


## 金属跳弹 / 格挡打铁火星（高速反射 + 重力下坠二次弹跳）
static func spawn_impact_sparks(parent: Node, world: TileWorld, pos: Vector2, reflect_dir: Vector2,
		count: int = 6, base_col: Color = Color("#fae078")) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	var base_a: float = reflect_dir.angle() if reflect_dir.length_squared() > 0.001 else -PI * 0.5
	for i in range(count):
		var a: float = base_a + randf_range(-0.78, 0.78)
		var spd: float = randf_range(95.0, 235.0)
		_add_body(mgr, {
			"kind": PKind.SPARK,
			"pos": pos,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"prev_pos": pos,
			"rot": a,
			"avel": 0.0,
			"size": Vector2(2.0, 1.5),
			"col": base_col if i % 2 == 0 else Color("#ffffff"),
			"bounce": 0.62,
			"friction": 80.0,
			"grav": 0.72,
			"life": 0.0,
			"max_life": randf_range(0.24, 0.48),
		})


## 怪物受击物理血液 / 荧光菌液 / 骨渣 / 熔岩渣飞溅
static func spawn_hit_gore(parent: Node, world: TileWorld, pos: Vector2, hit_dir: Vector2,
		mob_kind: String, count: int = 6) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	var col_a := Color("#d93848")
	var col_b := Color("#8f1d2c")
	var bounce_v := 0.25
	if mob_kind in ["slime", "spore_bomber", "mini_fungal_colossus"]:
		col_a = Color("#6ee08a")
		col_b = Color("#3ca370")
		bounce_v = 0.48
	elif mob_kind in ["skeleton", "sniper_skeleton", "abyss_shieldbearer"]:
		col_a = Color("#e3dcd6")
		col_b = Color("#a89f99")
		bounce_v = 0.52
	elif mob_kind in ["shadow_assassin","crimson_warlock"]:
		col_a = Color("#c0a0f4") if mob_kind == "shadow_assassin" else Color("#ed476a")
		col_b = Color("#624579")
		bounce_v = 0.05
	elif mob_kind == "lava_golem":
		col_a = Color("#ff8a3d")
		col_b = Color("#3b3342")
		bounce_v = 0.45

	var base_a: float = hit_dir.angle() if hit_dir.length_squared() > 0.001 else -PI * 0.5
	for i in range(count):
		var a: float = base_a + randf_range(-0.68, 0.68)
		var spd: float = randf_range(65.0, 175.0)
		_add_body(mgr, {
			"kind": PKind.GORE, "body":mob_kind,
			"pos": pos + Vector2(randf_range(-4.0, 4.0), randf_range(-6.0, 4.0)),
			"vel": Vector2(cos(a), sin(a)) * spd + Vector2(0, -45.0),
			"rot": randf() * TAU,
			"avel": randf_range(-10.0, 10.0),
			"size": Vector2.ONE * randf_range(2.0, 3.6),
			"col": col_a if i % 2 == 0 else col_b,
			"bounce": bounce_v,
			"friction": 260.0,
			"grav": 0.95,
			"life": 0.0,
			"max_life": randf_range(0.50, 0.95),
		})


## 护甲破碎飞散金属残片
static func spawn_armor_shards(parent: Node, world: TileWorld, pos: Vector2, count: int = 8) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	for i in range(count):
		var a: float = randf_range(-PI * 0.95, -PI * 0.05)
		var spd: float = randf_range(85.0, 195.0)
		_add_body(mgr, {
			"kind": PKind.ARMOR_SHARD,
			"pos": pos + Vector2(randf_range(-5.0, 5.0), randf_range(-8.0, 4.0)),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"rot": randf() * TAU,
			"avel": randf_range(-18.0, 18.0),
			"size": Vector2(randf_range(3.2, 5.0), randf_range(2.0, 3.2)),
			"col": Color("#c8d6e5") if i % 2 == 0 else Color("#7f8fa6"),
			"bounce": 0.55,
			"friction": 180.0,
			"grav": 1.0,
			"life": 0.0,
			"max_life": randf_range(0.85, 1.45),
		})


## 角色重落地、怪物撞墙或重武器砸地扬尘颗粒
static func spawn_dust_burst(parent: Node, world: TileWorld, pos: Vector2, normal: Vector2 = Vector2.UP, count: int = 6) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	var tang := Vector2(-normal.y, normal.x)
	for i in range(count):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var v: Vector2 = tang * side * randf_range(28.0, 88.0) + normal * randf_range(14.0, 52.0)
		_add_body(mgr, {
			"kind": PKind.DUST,
			"pos": pos + tang * side * randf_range(1.0, 5.0),
			"vel": v,
			"rot": 0.0,
			"avel": 0.0,
			"size": Vector2.ONE * randf_range(2.6, 4.6),
			"col": Color(0.76, 0.72, 0.78, 0.55),
			"bounce": 0.0,
			"friction": 120.0,
			"grav": -0.04,
			"life": 0.0,
			"max_life": randf_range(0.32, 0.56),
		})


## 弓箭/弩箭射入实心岩壁后斜插在墙上，箭尾做阻尼弹簧高频颤动（若岩块被挖掉则受重力坠落！）
static func spawn_stuck_arrow(parent: Node, world: TileWorld, hit_pos: Vector2, impact_angle: float,
		embedded_tile: Vector2i, is_bolt: bool = false, tint: Color = Color("#ded5d8")) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null:
		return
	if mgr._stuck_arrows.size() >= MAX_STUCK_ARROWS:
		mgr._stuck_arrows.pop_front()
	mgr._stuck_arrows.append({
		"pos": hit_pos,
		"angle": impact_angle,
		"tile": embedded_tile,
		"is_bolt": is_bolt,
		"col": tint,
		"wobble": 0.26,
		"phase": 0.0,
		"life": 0.0,
		"max_life": 3.4,
		"falling": false,
		"vel": Vector2.ZERO,
	})


## 怪物击杀尸体抛物线翻滚、撞墙反弹与落地弹跳物理演出
static func spawn_corpse_ragdoll(parent: Node, world: TileWorld, tex: Texture2D, region: Rect2,
		start_pos: Vector2, launch_vel: Vector2, spr_scale: Vector2, flip_h: bool, is_boss_body: bool = false) -> void:
	var mgr := _ensure(parent, world)
	if mgr == null or tex == null:
		return
	if mgr._ragdolls.size() >= 18:
		mgr._ragdolls.pop_front()
	var dir_s: float = signf(launch_vel.x) if absf(launch_vel.x) > 4.0 else (-1.0 if flip_h else 1.0)
	var spd_x: float = clampf(absf(launch_vel.x) * (0.45 if is_boss_body else 0.78), 55.0, 220.0)
	var spd_y: float = clampf(launch_vel.y * 0.55 - 85.0, -210.0, -65.0)
	mgr._ragdolls.append({
		"tex": tex,
		"region": region,
		"pos": start_pos,
		"vel": Vector2(dir_s * spd_x, spd_y),
		"rot": 0.0,
		"avel": dir_s * (3.2 if is_boss_body else 8.8),
		"scale": spr_scale,
		"flip_h": flip_h,
		"life": 0.0,
		"max_life": 0.68 if is_boss_body else 0.58,
		"bounced": false,
	})


## 爆炸冲击波推飞周围所有物理碎块、弹壳、烟尘与地面掉落物！
static func apply_blast_impulse(parent: Node, center: Vector2, radius: float, force: float = 280.0) -> void:
	if parent == null:
		return
	for ch in parent.get_children():
		if ch is WorldDrop or ch is ThrownBomb:
			var n2d := ch as Node2D
			var diff: Vector2 = n2d.global_position - center
			var dist: float = diff.length()
			if dist > 1.0 and dist <= radius * 1.25:
				var push: Vector2 = (diff.normalized() + Vector2(0, -0.45)).normalized() * force * (1.0 - dist / (radius * 1.35))
				ch.set("vel", (ch.get("vel") as Vector2) + push)
	if DisplayServer.get_name().contains("headless"):
		return
	var mgr := parent.get_node_or_null("__PhysicsFx") as PhysicsFx
	if mgr == null:
		return
	for pt in mgr._particles:
		var diff2: Vector2 = (pt["pos"] as Vector2) - center
		var d2: float = diff2.length()
		if d2 > 1.0 and d2 <= radius * 1.4:
			var push2: Vector2 = (diff2.normalized() + Vector2(0, -0.35)).normalized() * force * (1.0 - d2 / (radius * 1.5))
			pt["vel"] = (pt["vel"] as Vector2) + push2


func _physics_process(delta: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		var life_now: float = float(pt["life"]) + delta
		var m_life: float = float(pt["max_life"])
		if life_now >= m_life:
			_particles.remove_at(i)
			continue
		pt["life"] = life_now
		var pos: Vector2 = pt["pos"]
		var vel: Vector2 = pt["vel"]
		if pt.has("prev_pos"):
			pt["prev_pos"] = pos
		vel.y = clampf(vel.y + PHYS_GRAVITY * float(pt["grav"]) * delta, -220.0, 420.0)
		var next_p: Vector2 = pos + vel * delta
		var bounce: float = float(pt["bounce"])
		if bounce > 0.0 and tile_world != null:
			var tcx: Vector2i = tile_world.world_to_tile(Vector2(next_p.x, pos.y))
			if tile_world.is_solid(tcx.x, tcx.y):
				vel.x = -vel.x * bounce
				next_p.x = pos.x
			var tcy: Vector2i = tile_world.world_to_tile(Vector2(next_p.x, next_p.y))
			if tile_world.is_solid(tcy.x, tcy.y) or (vel.y > 0.0 and tile_world.is_platform(tcy.x, tcy.y)):
				if absf(vel.y) > 38.0:
					vel.y = -vel.y * bounce
					pt["avel"] = float(pt["avel"]) * 0.65
					if int(pt["kind"]) == PKind.CASING and not bool(pt.get("bounced", false)):
						pt["bounced"] = true
						AudioManager.play_sfx("sfx_ricochet", -18.0, 0.28)
				else:
					vel.y = 0.0
					pt["avel"] = move_toward(float(pt["avel"]), 0.0, 35.0 * delta)
				vel.x = move_toward(vel.x, 0.0, float(pt["friction"]) * delta)
				next_p.y = pos.y
		else:
			vel = vel.move_toward(Vector2.ZERO, float(pt["friction"]) * delta)
		pt["pos"] = next_p
		pt["vel"] = vel
		pt["rot"] = float(pt["rot"]) + float(pt["avel"]) * delta

	for j in range(_stuck_arrows.size() - 1, -1, -1):
		var ar: Dictionary = _stuck_arrows[j]
		var alife: float = float(ar["life"]) + delta
		if alife >= float(ar["max_life"]):
			_stuck_arrows.remove_at(j)
			continue
		ar["life"] = alife
		ar["phase"] = float(ar["phase"]) + delta * 46.0
		ar["wobble"] = move_toward(float(ar["wobble"]), 0.0, 0.65 * delta)
		if not bool(ar["falling"]) and tile_world != null:
			var tc: Vector2i = ar["tile"]
			if not tile_world.is_solid(tc.x, tc.y):
				ar["falling"] = true
				ar["vel"] = Vector2(randf_range(-24.0, 24.0), -35.0)
		if bool(ar["falling"]):
			var avel: Vector2 = ar["vel"]
			avel.y = minf(avel.y + PHYS_GRAVITY * 0.85 * delta, 320.0)
			ar["pos"] = (ar["pos"] as Vector2) + avel * delta
			ar["angle"] = float(ar["angle"]) + 4.5 * delta
			ar["vel"] = avel

	for k in range(_ragdolls.size() - 1, -1, -1):
		var rg: Dictionary = _ragdolls[k]
		var rlife: float = float(rg["life"]) + delta
		if rlife >= float(rg["max_life"]):
			_ragdolls.remove_at(k)
			continue
		rg["life"] = rlife
		var rpos: Vector2 = rg["pos"]
		var rvel: Vector2 = rg["vel"]
		rvel.y = minf(rvel.y + PHYS_GRAVITY * 0.92 * delta, 360.0)
		var rnext: Vector2 = rpos + rvel * delta
		if tile_world != null:
			var rtcx: Vector2i = tile_world.world_to_tile(Vector2(rnext.x, rpos.y))
			if tile_world.is_solid(rtcx.x, rtcx.y):
				rvel.x = -rvel.x * 0.45
				rg["avel"] = -float(rg["avel"]) * 0.6
				rnext.x = rpos.x
			var rtcy: Vector2i = tile_world.world_to_tile(Vector2(rnext.x, rnext.y + 8.0))
			if rvel.y > 0.0 and (tile_world.is_solid(rtcy.x, rtcy.y) or tile_world.is_platform(rtcy.x, rtcy.y)):
				if rvel.y > 55.0:
					rvel.y = -rvel.y * 0.38
					rvel.x *= 0.68
					rg["avel"] = float(rg["avel"]) * 0.55
					if not bool(rg["bounced"]):
						rg["bounced"] = true
						spawn_dust_burst(get_parent(), tile_world, rpos + Vector2(0, 6.0), Vector2.UP, 4)
				else:
					rvel.y = 0.0
					rvel.x = move_toward(rvel.x, 0.0, 260.0 * delta)
					rg["avel"] = move_toward(float(rg["avel"]), 0.0, 25.0 * delta)
				rnext.y = rpos.y
		rg["pos"] = rnext
		rg["vel"] = rvel
		rg["rot"] = float(rg["rot"]) + float(rg["avel"]) * delta

	if not _particles.is_empty() or not _stuck_arrows.is_empty() or not _ragdolls.is_empty():
		queue_redraw()


func _draw() -> void:
	for rg in _ragdolls:
		var r_ratio: float = float(rg["life"]) / maxf(0.01, float(rg["max_life"]))
		var r_alpha: float = clampf(1.0 - pow(maxf(0.0, r_ratio - 0.35) / 0.65, 1.5), 0.0, 0.92)
		var r_tex: Texture2D = rg["tex"]
		var r_reg: Rect2 = rg["region"]
		var r_sc: Vector2 = rg["scale"]
		var sx: float = -r_sc.x if bool(rg["flip_h"]) else r_sc.x
		draw_set_transform(to_local(rg["pos"] as Vector2), float(rg["rot"]), Vector2(sx, r_sc.y))
		draw_texture_rect_region(r_tex, Rect2(-r_reg.size * 0.5, r_reg.size), r_reg, Color(0.82, 0.68, 0.74, r_alpha))

	for ar in _stuck_arrows:
		var fade_a: float = clampf((float(ar["max_life"]) - float(ar["life"])) / 0.65, 0.0, 1.0)
		var ang: float = float(ar["angle"]) + sin(float(ar["phase"])) * float(ar["wobble"])
		var apos: Vector2 = to_local(ar["pos"] as Vector2)
		var len_px: float = 11.0 if bool(ar["is_bolt"]) else 14.5
		var c: Color = ar["col"]
		draw_set_transform(apos, ang, Vector2.ONE)
		# 箭尖深入岩缝 2px，箭杆与尾羽在墙外振动
		draw_line(Vector2(-len_px, 0), Vector2(1.5, 0), Color(0.08, 0.06, 0.11, fade_a), 2.8)
		draw_line(Vector2(-len_px, 0), Vector2(1.0, 0), Color(0.68, 0.56, 0.42, fade_a), 1.4)
		draw_line(Vector2(-len_px, -2.0), Vector2(-len_px + 3.5, 0.0), Color(c.r, c.g, c.b, fade_a), 1.4)
		draw_line(Vector2(-len_px, 2.0), Vector2(-len_px + 3.5, 0.0), Color(c.r, c.g, c.b, fade_a), 1.4)

	for pt in _particles:
		var p_ratio: float = float(pt["life"]) / maxf(0.01, float(pt["max_life"]))
		var alpha: float = clampf(1.0 - p_ratio * p_ratio, 0.0, 1.0)
		var col: Color = pt["col"]
		var draw_c := Color(col.r, col.g, col.b, col.a * alpha)
		var lpos: Vector2 = to_local(pt["pos"] as Vector2)
		var sz: Vector2 = pt["size"]
		var k: int = int(pt["kind"])
		if k == PKind.SPARK:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var prev_l: Vector2 = to_local(pt.get("prev_pos", pt["pos"]) as Vector2)
			draw_line(prev_l, lpos, draw_c, 1.6)
			draw_rect(Rect2(lpos - Vector2.ONE, Vector2(2.0, 2.0)), Color(1.0, 1.0, 1.0, alpha))
		elif k == PKind.GORE:
			draw_set_transform(lpos, float(pt["rot"]), Vector2.ONE)
			_draw_fragment(pt.body,sz.x,draw_c,p_ratio)
		elif k in [PKind.SMOKE, PKind.DUST]:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var rad: float = sz.x * (0.8 + p_ratio * 0.95)
			draw_circle(lpos, rad, draw_c)
		else:
			draw_set_transform(lpos, float(pt["rot"]), Vector2.ONE)
			draw_rect(Rect2(-sz * 0.5 - Vector2(0.5, 0.5), sz + Vector2.ONE), Color(0.07, 0.05, 0.10, alpha * 0.85))
			draw_rect(Rect2(-sz * 0.5, sz), draw_c)
			if bool(pt.get("glow", false)):
				draw_rect(Rect2(-sz * 0.25, sz * 0.5), Color(1.0, 1.0, 1.0, alpha * 0.65))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fragment(body: String, radius: float, tint: Color, age: float) -> void:
	var white := Color(1,0.95,0.8,tint.a*0.75)
	match body:
		"slime", "spore_bomber", "mini_fungal_colossus":
			draw_circle(Vector2.ZERO,radius*0.8,tint.darkened(0.32))
			draw_circle(Vector2.ZERO,radius*0.61,tint)
			draw_rect(Rect2(-1,-1,1,1),white)
		"skeleton", "sniper_skeleton", "abyss_shieldbearer":
			draw_line(Vector2(-radius,0),Vector2(radius,0),tint,1.6)
			for x in [-radius,radius]:
				draw_rect(Rect2(Vector2(x,-1.5),Vector2(2,3)),tint)
		"shadow_assassin", "crimson_warlock", "lava_golem":
			var r := radius*(1.0-age)
			draw_colored_polygon(PackedVector2Array([Vector2(-r,0),Vector2(0,-2*r),Vector2(r,0),Vector2(0,r)]),tint)
			draw_rect(Rect2(-0.5,-0.5,1,1),white)
		_:
			draw_rect(Rect2(-radius/2,-radius/2,radius,radius),tint)
