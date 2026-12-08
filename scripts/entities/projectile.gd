class_name Projectile
extends Node2D
## 通用横版弹道 v2：支持暗区穿甲等级(pen_level)、甲伤(armor_dmg)、暴击率、绯月剑气穿透与洞穴岩壁反弹

var vel: Vector2 = Vector2.RIGHT * 320.0
var damage: int = 18
var armor_dmg: float = 10.0
var pen_level: int = 1
var crit_chance: float = 0.10
var knockback: float = 120.0
var bounces_left: int = 0
var pierce_left: int = 0
var from_player: bool = true
var is_crescent_beam: bool = false
var gravity_scale: float = 0.0
var blast_radius: float = 0.0
var crit_mult: float = 1.5
var bounce_dmg_bonus: float = 0.0
var is_web_slow: bool = false
var is_homing: bool = false
var proj_color: Color = Color("#fae078")
var tile_world: TileWorld = null
var life: float = 2.4
var _hit_uids: Dictionary = {}


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_vel: Vector2,
		p_dmg: int, p_kb: float, p_col: Color, p_from_player: bool = true,
		p_bounces: int = 0, p_pierce: int = 0, p_beam: bool = false,
		p_pen: int = 1, p_armor_dmg: float = 10.0, p_crit: float = 0.10,
		p_grav: float = 0.0, p_blast: float = 0.0, p_crit_mult: float = 1.5,
		p_bounce_dmg_bonus: float = 0.0) -> Projectile:
	var pr := Projectile.new()
	pr.tile_world = world
	pr.position = pos
	pr.vel = p_vel
	pr.damage = p_dmg
	pr.knockback = p_kb
	pr.proj_color = p_col
	pr.from_player = p_from_player
	pr.bounces_left = p_bounces
	pr.pierce_left = p_pierce
	pr.is_crescent_beam = p_beam
	pr.pen_level = p_pen
	pr.armor_dmg = p_armor_dmg
	pr.crit_chance = p_crit
	pr.gravity_scale = p_grav
	pr.blast_radius = p_blast
	pr.crit_mult = minf(2.25, p_crit_mult)
	pr.bounce_dmg_bonus = p_bounce_dmg_bonus
	pr.rotation = p_vel.angle()
	parent.add_child(pr)
	return pr


func _ready() -> void:
	z_index = 10


func _draw() -> void:
	if is_crescent_beam:
		draw_arc(Vector2.ZERO, 9.0, -1.05, 1.05, 10, Color("#100c16"), 4.0)
		draw_arc(Vector2.ZERO, 9.0, -0.95, 0.95, 10, proj_color, 2.5)
		draw_arc(Vector2(-1.5, 0), 8.5, -0.65, 0.65, 8, Color("#f7f2f5"), 1.2)
	elif bounces_left > 0:
		draw_circle(Vector2.ZERO, 5.0, Color("#100c16"))
		draw_circle(Vector2.ZERO, 3.8, proj_color)
		draw_circle(Vector2(-1.0, -1.0), 1.6, Color("#f7f2f5"))
	else:
		draw_rect(Rect2(-6, -2, 12, 4), Color("#100c16"))
		draw_rect(Rect2(-5, -1, 10, 2), proj_color)
		draw_rect(Rect2(2, -1, 3, 2), Color("#f7f2f5"))


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if gravity_scale > 0.0:
		vel.y += 520.0 * gravity_scale * delta
		rotation = vel.angle()
	if is_homing and not from_player:
		var pns: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pns.is_empty():
			var tgt: Vector2 = (pns[0] as Node2D).global_position + Vector2(0, -16)
			var want: Vector2 = (tgt - global_position).normalized() * vel.length()
			vel = vel.lerp(want, clampf(delta * 3.2, 0.0, 1.0))
			rotation = vel.angle()

	var next_pos: Vector2 = position + vel * delta
	if tile_world != null:
		var tc_next: Vector2i = tile_world.world_to_tile(next_pos)
		if tile_world.is_solid(tc_next.x, tc_next.y):
			if bounces_left > 0:
				bounces_left -= 1
				if bounce_dmg_bonus > 0.0:
					damage = int(round(float(damage) * (1.0 + bounce_dmg_bonus)))
				var tc_x: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, position.y))
				var tc_y: Vector2i = tile_world.world_to_tile(Vector2(position.x, next_pos.y))
				var hit_x: bool = tile_world.is_solid(tc_x.x, tc_x.y)
				var hit_y: bool = tile_world.is_solid(tc_y.x, tc_y.y)
				if hit_x:
					vel.x = -vel.x
				if hit_y or not hit_x:
					vel.y = -vel.y
				rotation = vel.angle()
				AudioManager.play_sfx("sfx_ricochet", -9.0, 0.12)
				Fx.play_vfx(get_parent(), "ricochet", position, 0.28, rotation)
				next_pos = position + vel * delta
			else:
				if blast_radius > 0.0 and from_player:
					_trigger_blast()
				Fx.play_vfx(get_parent(), "bullet-impact", position, 0.30, rotation)
				queue_free()
				return

	position = next_pos

	if from_player:
		# Check shootable world targets (Explosive Powder Barrels & Crystal Puzzle Targets!)
		for st in get_tree().get_nodes_in_group("shootable_prop"):
			if not is_instance_valid(st): continue
			var s2d := st as Node2D
			if global_position.distance_to(s2d.global_position) <= 15.0:
				if st.has_method("on_shot_hit"):
					st.call("on_shot_hit")
				Fx.play_vfx(get_parent(), "hit-spark", global_position, 0.32)
				queue_free()
				return

		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e):
				continue
			var eid: int = e.get_instance_id()
			if _hit_uids.has(eid):
				continue
			var e2d := e as Node2D
			var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0
			if global_position.distance_to(e2d.global_position + Vector2(0, -hit_r * 0.7)) <= hit_r + (8.0 if is_crescent_beam else 4.5):
				_hit_uids[eid] = true
				var is_crit: bool = randf() < crit_chance
				var final_d: int = int(round(float(damage) * (crit_mult if is_crit else 1.0)))
				if e.has_method("take_ballistic_hit"):
					e.call("take_ballistic_hit", final_d, armor_dmg, pen_level, vel.normalized() * knockback, is_crit, true)
				elif e.has_method("take_damage"):
					e.call("take_damage", final_d, vel.normalized() * knockback, true)
				if blast_radius > 0.0:
					_trigger_blast(eid)
				Fx.play_vfx(get_parent(), "crit-hit" if is_crit else ("zap-hit" if bounces_left > 0 else "hit-spark"), global_position, 0.36)
				if pierce_left > 0:
					pierce_left -= 1
				else:
					queue_free()
					return
	else:
		for p in get_tree().get_nodes_in_group("player"):
			var p2d := p as Node2D
			if global_position.distance_to(p2d.global_position + Vector2(0, -16)) <= 13.0:
				# Perfect Parry reflects enemy projectiles back at 2x damage!
				if p.has_method("is_parry_active") and bool(p.call("is_parry_active")):
					p.call("on_parry_success", null)
					from_player = true
					vel = -vel * 1.45
					damage = maxi(20, damage * 2)
					pen_level = maxi(4, pen_level + 1)
					proj_color = Color("#fae078")
					rotation = vel.angle()
					life = 2.0
					return
				if is_web_slow and p.get("slow_timer") != null:
					p.set("slow_timer", 3.5)
					Fx.float_text(get_parent(), p2d.global_position + Vector2(0, -24), "蛛网减速!", Color("#cfa8f5"))
				if p.has_method("take_ballistic_damage"):
					p.call("take_ballistic_damage", damage, armor_dmg, pen_level, vel.normalized() * knockback, "怪物投射物")
				elif p.has_method("take_damage"):
					p.call("take_damage", damage, vel.normalized() * knockback, "怪物投射物")
				Fx.play_vfx(get_parent(), "hit-spark", global_position, 0.34)
				queue_free()
				return


func _trigger_blast(skip_eid: int = -1) -> void:
	Fx.play_vfx(get_parent(), "explosion", global_position, 0.55)
	Fx.camera_shake(get_tree(), 4.5, 0.14)
	AudioManager.play_sfx("sfx_explosion", -5.0, 0.12)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.get_instance_id() == skip_eid:
			continue
		var e2d := e as Node2D
		if global_position.distance_to(e2d.global_position + Vector2(0, -14)) <= blast_radius:
			var kb_v: Vector2 = (e2d.global_position - global_position).normalized() * knockback * 1.1
			if e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", int(round(float(damage) * 0.75)), armor_dmg * 0.9, pen_level, kb_v, false, true)
			elif e.has_method("take_damage"):
				e.call("take_damage", int(round(float(damage) * 0.75)), kb_v, true)
