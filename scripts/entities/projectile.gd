class_name Projectile
extends Node2D
## 通用横版弹道 v2：支持暗区穿甲等级(pen_level)、甲伤(armor_dmg)、暴击率、绯月剑气穿透与洞穴岩壁反弹

enum Flight { ROUND, ARROW, BOLT, PELLET, SPELL, CRESCENT, WEB, SPORE, BOMB, CINDER, DART, BONE, KNIFE, RIVET, RUNE }
enum FungalSpore { NONE, RAIN, ORBIT }
const FINAL_FORM_ART := preload("res://assets/vfx/boss_spells/final_form_projectiles.png")
const FUNGAL_ART := preload("res://assets/vfx/boss_spells/fungal_orbital.png")
const FUNGAL_CELL := Vector2(24, 24)

const FLIGHT_ART := preload("res://assets/vfx/projectile_flight.png")
const FLIGHT_SIZE := Vector2(48, 26)
const HOSTILE_TARGET_OFFSET := Vector2(0, -16)
const HOSTILE_HIT_RADIUS := 13.0
var flight: Flight = Flight.ROUND:
	set(value):
		flight = value
		if _flight_light != null: _refresh_flight_light()
		queue_redraw()
var _flight_light: Sprite2D
var _viewer: PlayerSide
var _cast_by_enemy := false
static var _light_material: ShaderMaterial
var _flight_frame := 0
var _orb_wake := PackedVector2Array()
var _wake_elapsed := 0.0

var vel: Vector2 = Vector2.RIGHT * 320.0
var damage: int = 18
var armor_dmg: float = 10.0
var pen_level: int = 1
var from_mob := false
var crew := 0
var prey: CharacterBody2D
var attack_rank := 0
var hit_cause := "怪物投射物"
var _arena_shot := false
var _arena_kind := ""
var blocked_by_arena_platform := false
var fungal_spore := FungalSpore.NONE
var curve_speed := 0.0
var final_form_trail := false
var _heal_shooter_on_hit := 0
var crit_chance: float = 0.10
var knockback: float = 120.0
var bounces_left: int = 0
var pierce_left: int = 0
var strike := WeaponVfx.Strike.PLAIN
var poison_seconds := 0.0
var from_player: bool = true
var is_crescent_beam: bool = false
var gravity_scale: float = 0.0
var air_drag: float = 0.0
var blast_radius: float = 0.0
var crit_mult: float = 1.5
var bounce_dmg_bonus: float = 0.0
var is_web_slow: bool = false
var is_homing: bool = false
var poise_dmg: float = 16.0
var hitstop_dur: float = 0.024
var shake_base: float = 2.0
var gear: ItemInstance
var spent_round := {}  # Shared across pellets from the same cartridge.
var shooter: Node = null:
	set(value):
		if shooter == value: return
		shooter = value
		if value is PlayerSide:
			var shoulder := (value as PlayerSide).global_position - Vector2(0,19)
			if not is_crescent_beam and (global_position - shoulder).dot(vel) > 0.0 and global_position.distance_squared_to(shoulder) <= 64.0*64.0:
				_launch_from = shoulder
			if gear == null: gear = GameState.equip_slots.primary
			if gear != null and not value.is_on_floor() and ItemDB.get_item(gear.def_id).get("wtype") == "ranged":
				if gear.bonus("falcon")>0:
					CombatReadout.trigger_trait(value,gear,"falcon")
					damage = maxi(1,roundi(damage * (1 + gear.bonus("falcon") * 0.01)))
var applies_mark: bool = false
var applies_powder: bool = false
var applies_wall_pin: bool = false
var point_blank_falloff: bool = false
var spawn_origin: Vector2 = Vector2.ZERO
var proj_color: Color = Color("#fae078")
var tile_world: TileWorld = null
var life: float = 2.4
var _hit_uids: Dictionary = {}
var _launch_from := Vector2.INF


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_vel: Vector2,
		p_dmg: int, p_kb: float, p_col: Color, p_from_player: bool = true,
		p_bounces: int = 0, p_pierce: int = 0, p_beam: bool = false,
		p_pen: int = 1, p_armor_dmg: float = 10.0, p_crit: float = 0.10,
		p_grav: float = 0.0, p_blast: float = 0.0, p_crit_mult: float = 1.5,
		p_bounce_dmg_bonus: float = 0.0) -> Projectile:
	var pr := Projectile.new()
	pr.tile_world = world
	pr.position = pos
	pr.spawn_origin = pos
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
	pr.flight = Flight.CRESCENT if p_beam else (Flight.SPELL if p_bounces > 0 else Flight.ROUND)
	parent.add_child(pr)
	return pr


func mark_arena_shot(source: CaveEnemy, heal_on_hit := 0) -> void:
	shooter = source
	_arena_shot = true
	attack_rank = source.combat_rank()
	_arena_kind = source.kind
	_heal_shooter_on_hit = heal_on_hit
	add_to_group("arena_projectile")
	queue_redraw()


## Skill projectiles have their own muzzle speed and critical chance. Apply the
## equipped bowstring and sight to those values before adding grappling momentum.
func apply_ranged_skill_gear(player: PlayerSide, momentum := Vector2.ZERO, cartridge := "", tether_crit := false, found := false) -> void:
	shooter = player
	var mods := GameState.get_accessory_modifiers()
	var string_speed := gear.bonus("velocity") * 0.01 if gear != null else 0.0
	var lens_crit := gear.bonus("crit") * 0.01 if gear != null else 0.0
	vel = vel * (1.0 + string_speed) * (1.0 + float(mods.proj_speed_bonus)) + momentum
	crit_chance = minf(1.0, crit_chance + lens_crit + float(mods.all_crit_bonus) + float(mods.ranged_crit_bonus))
	if tether_crit: crit_chance = 1.0
	crit_mult = minf(2.25, crit_mult + float(mods.crit_mult_bonus))
	armor_dmg *= 1.0 + float(mods.armor_dmg_bonus)
	pierce_left += int(mods.pierce_bonus)
	bounces_left += int(mods.bounce_bonus)
	bounce_dmg_bonus += float(mods.bounce_dmg_bonus)
	if not cartridge.is_empty() and gear != null:
		var ammo := ItemDB.get_item(cartridge)
		damage = maxi(1, roundi(damage * float(ammo.get("dmg_mult",1))))
		armor_dmg *= float(ammo.get("armor_dmg_mult",1))
		pen_level += gear.ammo_penetration_bonus(ammo)
		spent_round = {"ammo":cartridge, "spent":true, "found":found}


func _ready() -> void:
	z_index = 10
	_cast_by_enemy = not from_player
	if from_player or DisplayServer.get_name() == "headless": return
	_viewer = get_tree().get_first_node_in_group("player") as PlayerSide
	_flight_light = Sprite2D.new()
	_flight_light.texture = FLIGHT_ART
	_flight_light.hframes = 4
	_flight_light.vframes = Flight.size()
	_flight_light.centered = false
	_flight_light.offset = Vector2(-34, -12)
	_flight_light.z_as_relative = false
	_flight_light.z_index = 19
	if _light_material == null:
		_light_material = ShaderMaterial.new()
		_light_material.shader = EnemyAttackCue.GLINT
		_light_material.set_shader_parameter("strength", 0.82)
	_flight_light.material = _light_material
	add_child(_flight_light)
	_refresh_flight_light()


func _refresh_flight_light() -> void:
	var matter := _enemy_matter()
	if matter >= 0:
		if _flight_light.texture != EnemyAttackCue.MATTER:
			_flight_light.texture = EnemyAttackCue.MATTER
			_flight_light.vframes = EnemyAttackCue.Flourish.size()
			_flight_light.centered = true
			_flight_light.offset = Vector2.ZERO
			_flight_light.position = Vector2(-5, 0)
		_flight_light.scale = _matter_scale()
		_flight_light.frame_coords = Vector2i(_flight_frame, matter)
	else:
		if _flight_light.texture != FLIGHT_ART:
			_flight_light.texture = FLIGHT_ART
			_flight_light.vframes = Flight.size()
			_flight_light.centered = false
			_flight_light.offset = Vector2(-34, -12)
			_flight_light.position = Vector2.ZERO
			_flight_light.scale = Vector2.ONE
		_flight_light.frame_coords = Vector2i(_flight_frame, flight)
	_flight_light.visible = is_instance_valid(_viewer) and EnemyAttackPattern.clear_segment(
		tile_world, _viewer.global_position + Vector2(0, -16), global_position)


static func weapon_flight(subtype: String) -> Flight:
	match subtype:
		"shortbow", "longbow": return Flight.ARROW
		"crossbow": return Flight.BOLT
		"handcannon": return Flight.PELLET
		_: return Flight.ROUND


## 五类远程武器的默认物理弹道参数（重力下坠系数 + 空气阻力衰减 + 近距归零微仰角）
static func default_ballistics(subtype: String, pellets: int = 1, has_blast: bool = false) -> Dictionary:
	match subtype:
		"shortbow":
			return {"gravity_scale": 0.42, "air_drag": 0.36, "aim_lift": 0.042}
		"longbow":
			return {"gravity_scale": 0.22, "air_drag": 0.20, "aim_lift": 0.024}
		"crossbow":
			return {"gravity_scale": 0.25, "air_drag": 0.28, "aim_lift": 0.022}
		"matchlock":
			return {"gravity_scale": 0.13, "air_drag": 0.34, "aim_lift": 0.010}
		"handcannon":
			if has_blast and pellets <= 1:
				return {"gravity_scale": 0.54, "air_drag": 0.38, "aim_lift": 0.055}
			return {"gravity_scale": 0.38, "air_drag": 1.22, "aim_lift": 0.018}
		_:
			return {"gravity_scale": 0.0, "air_drag": 0.0, "aim_lift": 0.0}


func _enemy_matter() -> int:
	if not _cast_by_enemy: return -1
	match flight:
		Flight.BOMB: return EnemyAttackCue.Flourish.BOMB
		Flight.BONE: return EnemyAttackCue.Flourish.BONE
		Flight.CINDER: return EnemyAttackCue.Flourish.EMBER
		Flight.WEB: return EnemyAttackCue.Flourish.WEB
		Flight.SPORE: return EnemyAttackCue.Flourish.GILLS
		Flight.KNIFE: return EnemyAttackCue.Flourish.SHADOW
		Flight.RIVET: return EnemyAttackCue.Flourish.IRON
		Flight.RUNE: return EnemyAttackCue.Flourish.OATH
		Flight.CRESCENT: return EnemyAttackCue.Flourish.ROSE
		Flight.SPELL: return EnemyAttackCue.Flourish.ORB
	return -1


func _matter_scale() -> Vector2:
	var size_factor := 1.0 if flight in [Flight.CINDER, Flight.CRESCENT, Flight.RUNE, Flight.KNIFE, Flight.RIVET, Flight.SPELL] else 0.78
	return Vector2(size_factor, -size_factor if vel.x < 0 else size_factor)


func _draw() -> void:
	if not from_player and _arena_kind in preload("res://scripts/combat/arena_burst.gd").COLORS:
		if not _orb_wake.is_empty():
			var last := Vector2.ZERO
			for i in range(_orb_wake.size()-1,-1,-1):
				var point := to_local(_orb_wake[i])
				var w := (i+1.0)/_orb_wake.size()
				draw_line(last,point,Color(proj_color,w*.56),1+w*3)
				last = point
		preload("res://scripts/combat/arena_burst.gd").missile(self,_arena_kind,_flight_frame,flight==Flight.WEB)
		return
	if final_form_trail and not from_player:
		_draw_final_form_shot()
		return
	if fungal_spore != FungalSpore.NONE and not from_player:
		_draw_fungal_spore()
		return
	var matter := _enemy_matter()
	if matter >= 0:
		if _arena_shot and not from_player:
			var length := 26.0 if flight in [Flight.CRESCENT, Flight.RUNE] else 18.0
			draw_colored_polygon(PackedVector2Array([Vector2(-length,0), Vector2(-12,-4), Vector2(4,0), Vector2(-12,4)]),
				Color(proj_color, 0.54))
			draw_line(Vector2(-length - 6,0), Vector2(-length + 1,0), Color(proj_color, 0.52), 2)
		for i in _orb_wake.size():
			var center := to_local(_orb_wake[i])
			var fade := float(i + 1) / _orb_wake.size()
			var radius := 1.0 + fade * 1.8
			var tint := Color("#e985ae")
			tint.a = fade * 0.80
			draw_circle(center, radius, tint)
		var cell := EnemyAttackCue.MATTER_CELL
		draw_set_transform(Vector2(-5, 0), 0, _matter_scale())
		var tint := Color("#ffe3a1") if from_player else Color.WHITE
		draw_texture_rect_region(EnemyAttackCue.MATTER, Rect2(-cell * 0.5, cell),
			Rect2(Vector2(_flight_frame, matter) * cell, cell), tint)
		if _arena_shot and not from_player:
			draw_set_transform(Vector2.ZERO)
			draw_rect(Rect2(-3,-1,6,2), Color("#fff1cd", 0.85))
		return
	var source := Rect2(Vector2(_flight_frame, flight) * FLIGHT_SIZE, FLIGHT_SIZE)
	# The point of an arrow is registered at the simulated collision point.
	var chroma := 0.65 if flight in [Flight.SPELL, Flight.CRESCENT, Flight.RUNE] else 0.30
	draw_texture_rect_region(FLIGHT_ART, Rect2(Vector2(-34, -12), FLIGHT_SIZE), source, Color.WHITE.lerp(proj_color, chroma))


func _draw_final_form_shot() -> void:
	var row := 0 if flight == Flight.WEB else (1 if flight == Flight.CRESCENT else 2)
	var id_hash := absi(get_instance_id())
	var frame := (_flight_frame + id_hash) % 4
	var scale_var := 0.90 + float(id_hash % 5) * 0.055
	var start := Vector2.ZERO
	for i in range(_orb_wake.size() - 1, -1, -1):
		var end := to_local(_orb_wake[i]).round()
		var weight := float(i + 1) / _orb_wake.size()
		var ink := proj_color.lightened(0.32)
		if row == 1:
			draw_line(start, end, Color(ink, 0.44 * weight), maxf(1.0, 4.5 * weight))
			draw_line(start, end, Color(1.0, 0.92, 0.94, 0.25 * weight), maxf(1.0, 1.5 * weight))
		else:
			draw_line(start, end, Color(ink, 0.26 * weight), maxf(1.0, 2.2 * weight))
			draw_rect(Rect2(end, Vector2.ONE * (2 if weight > 0.55 else 1)), Color(ink, 0.72 * weight))
		start = end
	var halo_r := (12.0 if row == 0 else (15.0 if row == 1 else 14.0)) * scale_var
	draw_circle(Vector2.ZERO, halo_r, Color(proj_color, 0.16))
	draw_circle(Vector2.ZERO, halo_r * 0.55, Color(proj_color.lightened(0.45), 0.18))
	var size := (Vector2(20, 17) if row == 0 else (Vector2(22, 30) if row == 1 else Vector2(29, 17))) * scale_var
	draw_texture_rect_region(FINAL_FORM_ART, Rect2(-size * 0.5, size),
		Rect2(Vector2(frame, row) * FUNGAL_CELL, FUNGAL_CELL))


func _draw_fungal_spore() -> void:
	var orbital := fungal_spore == FungalSpore.ORBIT
	var id_hash := absi(get_instance_id())
	var frame := (_flight_frame + id_hash) % 4
	var scale_var := 0.86 + float(id_hash % 5) * 0.065
	var previous := Vector2.ZERO
	for i in range(_orb_wake.size() - 1, -1, -1):
		var point := to_local(_orb_wake[i]).round()
		var weight := float(i + 1) / _orb_wake.size()
		draw_line(previous, point, Color(proj_color.lightened(0.18), weight * 0.46), lerpf(1.0, 2.4, weight))
		if orbital and i % 2 == 0:
			draw_rect(Rect2(point - Vector2(1, 1), Vector2(2, 2)), Color("#f5aeca", weight * 0.78))
		previous = point
	var halo_r := (13.0 if orbital else 11.5) * scale_var
	draw_circle(Vector2.ZERO, halo_r, Color(proj_color, 0.16))
	draw_circle(Vector2.ZERO, halo_r * 0.52, Color("#f2ffd6", 0.16))
	var size := (Vector2(26, 26) if orbital else Vector2(29, 21)) * scale_var
	var row := 1 if orbital else 0
	draw_texture_rect_region(FUNGAL_ART, Rect2(-size * 0.5, size),
		Rect2(Vector2(frame, row) * FUNGAL_CELL, FUNGAL_CELL))


func _physics_process(delta: float) -> void:
	life -= delta
	var next_frame := posmod(floori((2.4 - life) * 15.0), 4)
	if next_frame != _flight_frame:
		_flight_frame = next_frame
		queue_redraw()
	if life <= 0.0:
		queue_free()
		return

	if not is_zero_approx(curve_speed):
		vel = vel.rotated(curve_speed * delta)
		rotation = vel.angle()
	if not is_homing:
		if air_drag > 0.0:
			vel *= maxf(0.25, 1.0 - air_drag * delta)
		if gravity_scale > 0.0:
			vel.y += EnemyAttackPattern.GRAVITY * gravity_scale * delta
			rotation = vel.angle()
	if is_homing and not from_player:
		var focus := prey if is_instance_valid(prey) else null
		if focus == null and (tile_world==null or tile_world.sight==null):
			focus = get_tree().get_first_node_in_group("player") as PlayerSide
		if focus != null and (tile_world==null or tile_world.sight==null or tile_world.first_wall(global_position,focus.global_position+HOSTILE_TARGET_OFFSET)==TileWorld.NO_WALL):
			var tgt: Vector2 = focus.global_position + HOSTILE_TARGET_OFFSET
			var want: Vector2 = (tgt - global_position).normalized() * vel.length()
			vel = vel.lerp(want, clampf(delta * 3.2, 0.0, 1.0))
			rotation = vel.angle()
	elif is_homing and from_player:
		var best_enemy: Node2D = null
		var best_dist_sq: float = 280.0 * 280.0
		for en: Node in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(en) and en is Node2D and int(en.get("hp")) > 0:
				var d2: float = ((en as Node2D).global_position + Vector2(0, -12)).distance_squared_to(global_position)
				if d2 < best_dist_sq and (tile_world == null or tile_world.can_reach_enemy(global_position,en)):
					best_dist_sq = d2
					best_enemy = en as Node2D
		if best_enemy != null:
			var etgt: Vector2 = best_enemy.global_position + Vector2(0, -12)
			var ewant: Vector2 = (etgt - global_position).normalized() * vel.length()
			vel = vel.lerp(ewant, clampf(delta * 6.5, 0.0, 1.0))
			rotation = vel.angle()

	var next_pos: Vector2 = position + vel * delta
	if not from_player and (final_form_trail or fungal_spore != FungalSpore.NONE or (flight == Flight.SPELL and is_homing and _flight_light != null)):
		var interval := 0.025 if fungal_spore == FungalSpore.ORBIT else 0.04
		_wake_elapsed += delta
		if _wake_elapsed >= interval:
			_wake_elapsed = fmod(_wake_elapsed, interval)
			if _orb_wake.size() >= (4 if fungal_spore == FungalSpore.ORBIT else 3): _orb_wake.remove_at(0)
			_orb_wake.append(global_position)
		queue_redraw()
	if tile_world != null:
		if blocked_by_arena_platform:
			var stop := tile_world.arena_platform_contact(global_position, global_position + vel * delta)
			if stop.is_finite():
				if fungal_spore == FungalSpore.RAIN:
					PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, stop, Vector2.UP, 4, proj_color)
				else:
					Fx.play_vfx(get_parent(), "bullet-impact", stop, 0.24, rotation)
				queue_free()
				return
		var tc_next := tile_world.first_wall(global_position, global_position + vel * delta)
		if tc_next != TileWorld.NO_WALL:
			if bounces_left > 0:
				bounces_left -= 1
				if bounce_dmg_bonus > 0.0:
					damage = int(round(float(damage) * (1.0 + bounce_dmg_bonus)))
				var tc_x: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, position.y))
				var tc_y: Vector2i = tile_world.world_to_tile(Vector2(position.x, next_pos.y))
				var hit_x: bool = tile_world.is_solid(tc_x.x, tc_x.y)
				var hit_y: bool = tile_world.is_solid(tc_y.x, tc_y.y)
				if hit_x:
					vel.x = -vel.x * 0.92
				if hit_y or not hit_x:
					vel.y = -vel.y * 0.92
				rotation = vel.angle()
				AudioManager.play_sfx("sfx_ricochet", -9.0, 0.12)
				Fx.play_vfx(get_parent(), "ricochet", position, 0.28, rotation)
				PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, position, vel.normalized(), 5, proj_color)
				next_pos = position + vel * delta
				if not EnemyAttackPattern.clear_segment(tile_world,global_position,global_position + vel * delta): return
			else:
				if blast_radius > 0.0 and from_player:
					_trigger_blast()
				elif from_player:
					if flight in [Flight.ARROW, Flight.BOLT]:
						PhysicsFx.spawn_stuck_arrow(get_parent(), tile_world, next_pos.lerp(position, 0.35),
							rotation, tc_next, flight == Flight.BOLT, proj_color)
					elif flight in [Flight.ROUND, Flight.PELLET]:
						PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, position, -vel.normalized(), 6, proj_color)
						PhysicsFx.spawn_tile_debris(get_parent(), tile_world, tile_world.tile_to_world_center(tc_next.x, tc_next.y),
							tile_world.get_tile(tc_next.x, tc_next.y), 2, vel)
				Fx.play_vfx(get_parent(), "bullet-impact", position, 0.30, rotation)
				queue_free()
				return

	var previous := _launch_from if _launch_from.is_finite() else global_position
	_launch_from = Vector2.INF
	position = next_pos
	if tile_world != null and tile_world.use_terraria_lighting and flight in [Flight.SPELL, Flight.CRESCENT, Flight.CINDER, Flight.RUNE]:
		tile_world.add_dynamic_light(position, Color(proj_color.r * 0.72, proj_color.g * 0.72, proj_color.b * 0.72), 0.06)
	if _flight_light != null: _refresh_flight_light()

	if from_player:
		# Check shootable world targets (Explosive Powder Barrels & Crystal Puzzle Targets!)
		for st in get_tree().get_nodes_in_group("shootable_prop"):
			if not is_instance_valid(st): continue
			var s2d := st as Node2D
			var prop_center := (st as ShootableProp).hit_position() if st is ShootableProp else s2d.global_position
			if Geometry2D.get_closest_point_to_segment(prop_center,previous,global_position).distance_to(prop_center) <= 15.0 and EnemyAttackPattern.clear_segment(tile_world,global_position,prop_center):
				if st.has_method("on_shot_hit"):
					st.call("on_shot_hit")
				if not (st is ShootableProp and st.kind in ["fungal_core", "shadow_totem"]):
					Fx.play_vfx(get_parent(), "hunter-impact", global_position, 0.32)
				queue_free()
				return

		for hit in _enemy_contacts(previous):
			var e: Node2D = hit.target
			if not is_instance_valid(e): continue
			var eid := e.get_instance_id()
			# An earlier hit in this frame can already have dealt splash damage here.
			if _hit_uids.has(eid): continue
			var nearest: Vector2 = hit.point
			_hit_uids[eid] = true
			var is_crit: bool = randf() < crit_chance
			var raw_d: float = float(damage)
			if point_blank_falloff:
				var dist_traveled := nearest.distance_to(spawn_origin)
				if dist_traveled <= 68.0:
					raw_d *= 1.35
				elif dist_traveled > 135.0:
					raw_d *= clampf(1.0 - (dist_traveled - 135.0) / 145.0, 0.38, 1.0)
			var final_d: int = maxi(1, int(round(raw_d * (crit_mult if is_crit else 1.0))))
			if applies_mark and e.has_method("apply_hunter_mark"):
				e.call("apply_hunter_mark", 6.0)
			if applies_powder and e.has_method("apply_powder_coat"):
				e.call("apply_powder_coat", 5.5, gear.bonus("powder") if gear != null else 0)
			if e.has_method("take_combat_hit"):
				var hres: Dictionary = e.call("take_combat_hit", final_d, armor_dmg, pen_level,
					vel.normalized() * knockback, is_crit, true, poise_dmg, false, shake_base, gear, spent_round, strike, nearest)
				if hres.get("outcome") == "dead": continue
				if hres.get("caught",false): pierce_left = 0
				if applies_wall_pin and not bool(hres.get("killed", false)) and e.has_method("try_apply_wall_pin"):
					e.call("try_apply_wall_pin", vel.x, 1.60)
				if shooter != null and is_instance_valid(shooter) and shooter.has_method("notify_landed_hit"):
					shooter.call("notify_landed_hit", "ranged")
				if hitstop_dur > 0.015:
					CombatFeedback.apply_local_hitstop(null, [e], hitstop_dur + (0.02 if is_crit else 0.0), bool(hres.get("killed", false)))
			elif e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", final_d, armor_dmg, pen_level, vel.normalized() * knockback, is_crit, true)
			elif e.has_method("take_damage"):
				e.call("take_damage", final_d, vel.normalized() * knockback, true)
			if blast_radius > 0.0:
				_trigger_blast(nearest)
				blast_radius = 0.0
			if pierce_left > 0:
				pierce_left -= 1
			else:
				queue_free()
				return
	else:
		var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
		var player_hit := Vector2.INF
		if hunter!=null:
			var center := hunter.global_position+HOSTILE_TARGET_OFFSET
			var nearest := global_position
			if tile_world != null and tile_world.sight != null:
				nearest = Geometry2D.get_closest_point_to_segment(center,previous,global_position)
			if center.distance_squared_to(nearest) <= HOSTILE_HIT_RADIUS*HOSTILE_HIT_RADIUS:
				player_hit = nearest
		if (from_mob or crew>0) and tile_world!=null and tile_world.sight!=null and _hit_competitor(previous,player_hit): return
		if player_hit.is_finite():
			var p: Node = hunter
			var p2d := hunter
			if tile_world==null or tile_world.sight==null or tile_world.first_wall(player_hit,p2d.global_position+HOSTILE_TARGET_OFFSET)==TileWorld.NO_WALL:
				# Perfect Parry reflects enemy projectiles back at 2x damage!
				if p.has_method("is_parry_active") and bool(p.call("is_parry_active")):
					hunter.on_parry_success(null, player_hit)
					from_player = true
					strike = WeaponVfx.Strike.PLAIN
					_orb_wake.clear()
					curve_speed = 0.0
					if _flight_light != null:
						_flight_light.queue_free()
						_flight_light = null
					vel = -vel * 1.45
					damage = maxi(20, damage * 2)
					pen_level = maxi(4, pen_level + 1)
					proj_color = Color("#fae078")
					rotation = vel.angle()
					life = 2.0
					queue_redraw()
					return
				var landed := true
				if p.has_method("take_ballistic_damage"):
					landed = p.call("take_ballistic_damage", damage, armor_dmg, pen_level, vel.normalized() * knockback, hit_cause, null, PlayerSide.Impact.NORMAL, -vel.normalized(), strike, poison_seconds, from_mob, attack_rank)
				elif p.has_method("take_damage"):
					p.call("take_damage", damage, vel.normalized() * knockback, hit_cause)
				if landed:
					if is_instance_valid(shooter) and shooter is CaveEnemy and shooter.habit!=null:
						shooter.habit.landed()
					if _heal_shooter_on_hit > 0 and is_instance_valid(shooter) and shooter is CaveEnemy and shooter.hp > 0:
						shooter.restore_arena_health(_heal_shooter_on_hit)
					if is_web_slow and p.get("slow_timer") != null: p.set("slow_timer", 3.5)
					if strike == WeaponVfx.Strike.PLAIN: Fx.play_vfx(get_parent(), "hunter-impact", global_position, 0.34)
				queue_free()
				return


# The first opposing body on the swept segment intercepts the shot. A party
# retains its identity even if the shooter has already left the scene.
func _hit_competitor(previous: Vector2, player_hit: Vector2) -> bool:
	var closest: CaveEnemy
	var distance := previous.distance_squared_to(player_hit)
	var candidates: Array = tile_world.rivals if crew==0 else get_tree().get_nodes_in_group("enemy")
	for body in candidates:
		var other := body as CaveEnemy
		if other==null or other.hp<=0 or other.crew==crew or other.is_boss() or other.tile_world!=tile_world or other.is_queued_for_deletion(): continue
		var hit := other.closest_projectile_point(previous,global_position,1.0)
		var d := hit.distance_squared_to(previous)
		if d>=distance or not other.projectile_reaches(hit,1.0) or not tile_world.can_reach_enemy(hit,other): continue
		distance = d
		closest = other
	if closest==null: return false
	closest.crossfire(damage,armor_dmg,pen_level,vel.normalized()*knockback)
	queue_free()
	return true


# Multiple enemies can intersect the first frame or a long frame. Resolve them
# along the flight path, independently of the order in which the map spawned them.
func _enemy_contacts(previous: Vector2) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var padding := 8.0 if is_crescent_beam else 4.5
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or _hit_uids.has(enemy.get_instance_id()): continue
		var nearest: Vector2
		if enemy is CaveEnemy:
			if enemy.hp <= 0: continue
			nearest = enemy.closest_projectile_point(previous,global_position,padding)
			if not enemy.projectile_reaches(nearest,padding): continue
		else:
			var radius := float(enemy.get("hit_radius")) if enemy.get("hit_radius") != null else 16.0
			var center := (enemy as Node2D).global_position - Vector2(0,radius * 0.7)
			nearest = Geometry2D.get_closest_point_to_segment(center,previous,global_position)
			if nearest.distance_to(center) > radius + padding: continue
		if tile_world != null and not tile_world.can_reach_enemy(nearest,enemy): continue
		hits.append({"target":enemy,"point":nearest,"distance":previous.distance_squared_to(nearest)})
	if hits.size() > 1:
		hits.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.distance < b.distance)
	return hits


func _trigger_blast(at := Vector2.INF) -> void:
	if blast_radius <= 0.0: return
	var origin := at if at.is_finite() else global_position
	Fx.play_vfx(get_parent(), "explosion", origin, 0.55)
	Fx.camera_shake(get_tree(), 4.5, 0.14)
	AudioManager.play_sfx_at("sfx_explosion", origin, -5.0, 0.12, 520.0)
	AtmosphereEngine.flash(get_parent(), origin, Color(1.0, 0.62, 0.26, 0.72), maxf(115.0, blast_radius * 2.4), 0.26)
	PhysicsFx.apply_blast_impulse(get_parent(), origin, blast_radius * 1.4, 240.0)
	PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, origin, Vector2.UP, 9, Color("#ff944d"))
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or _hit_uids.has(e.get_instance_id()):
			continue
		var e2d := e as Node2D
		var target := (e as CaveEnemy).melee_target(origin,14.0) if e is CaveEnemy else e2d.global_position - Vector2(0,14)
		if origin.distance_to(target) <= blast_radius:
			if tile_world != null and not tile_world.can_reach_enemy(origin,e2d): continue
			_hit_uids[e.get_instance_id()] = true
			if applies_powder and e.has_method("apply_powder_coat"):
				e.call("apply_powder_coat", 5.5, gear.bonus("powder") if gear != null else 0)
			var kb_v: Vector2 = (target - origin).normalized() * knockback * 1.1
			if e.has_method("take_combat_hit"):
				e.call("take_combat_hit", roundi(damage * 0.75), armor_dmg * 0.9, pen_level, kb_v, false, true, minf(18.0,poise_dmg), false, 2.6, gear, spent_round, strike, origin)
			elif e.has_method("take_damage"):
				e.call("take_damage", int(round(float(damage) * 0.75)), kb_v, true)
