extends "res://scripts/combat/arena_form_layers.gd"
const BURST := preload("res://scripts/combat/arena_burst.gd")
## Stationary second form. Every spawn and warning uses the same local coordinates.

enum Beat { GROW, RAIN_WARNING, RAIN, ROOT_WARNING, ROOT_SWEEP, FAN_WARNING, FAN, OPEN }

const OPEN_TIME := 1.84
var _open_duration := OPEN_TIME
const MORPH := preload("res://scripts/combat/arena_form_morph.gd")
const DURATIONS := [MORPH.DURATION, 0.60, 1.15, 0.53, 0.51, 0.43, 1.60, OPEN_TIME]
const RAIN_INTERVAL := 0.19
const RAIN_VOLLEYS := 4
const LEAK_SPACING := 13.0
const LEAK_COLOR := Color("#ff947b")
const SHELF_EXPOSURE := 28.0
const ORBIT_INTERVAL := 0.21
const ORBIT_VOLLEYS := 4
const ORBIT_FAN := [-1.04, -0.83, -0.63, -0.39, -0.18, 0.02, 0.22, 0.42, 0.63, 0.84, 1.04]
const ORBIT_ART := preload("res://assets/vfx/boss_spells/fungal_orbital.png")
const CROWN_SHADER := preload("res://scripts/effects/fungal_crown.gdshader")
const CELL := Vector2(24, 24)
const ROOT_HEIGHT := 42.0
const RAIN_COLOR := Color("#ffc46e")
const FAN_COLOR := Color("#d9f99c")
const CORE_OFFSETS := [Vector2(-48, -32), Vector2(50, -32)]
const CORE_RADIUS := 13.0
const WARNING := preload("res://scripts/combat/arena_warning.gd")
class OrbitalShot:
	var origin: Vector2
	var velocity: Vector2
	var curve: float
	var lifetime: float
	var preview: PackedVector2Array

var _regalia := preload("res://scripts/combat/boss_regalia.gd").new()
var boss: CaveEnemy
var beat := Beat.GROW
var elapsed := 0.0
var volley_count := 0
var cycle := 0
var _fan_first := false
var _room: Rect2
var _tower: Sprite2D
var _crown: ShaderMaterial
var _rain_side := 1.0
var _orbit_side := 1.0
var _counter_gap := Rect2()
var _root_ledge := Rect2()
var _brick_shelves: Array[Rect2] = []
var _rain_shelf := Rect2()
var _shelf_drips := PackedVector2Array()
var _ledge_struck := false
var _fan_rows: Array[Array] = []
var _rain_rows: Array[PackedVector2Array] = []
var _shots: Array[Projectile] = []
var _swept := false


func awaken(source: CaveEnemy, texture: Texture2D) -> void:
	boss = source
	_room = Rect2(boss.arena_bounds.position - boss.global_position, boss.arena_bounds.size)
	_read_brick_shelves()
	_mount_layers(_draw_indicators)
	_tower = Sprite2D.new()
	_tower.texture = texture
	_tower.z_as_relative = false
	_tower.z_index = 5
	_tower.centered = false
	_crown = ShaderMaterial.new()
	_crown.shader = CROWN_SHADER
	_tower.material = _crown
	add_child(_tower)
	_regalia.mount(_tower,boss.kind,true)
	_pose_tower()


func opening_left() -> float:
	return maxf(0.0, _open_duration - elapsed) if beat == Beat.OPEN else 0.0


func opening_fraction() -> float:
	return clampf(opening_left()/maxf(0.001,_open_duration),0.0,1.0)


func caption() -> String:
	match beat:
		Beat.GROW: return "破壳扎根"
		Beat.OPEN: return "菌核外露 · 反击"
		Beat.RAIN_WARNING, Beat.RAIN: return "菌盖落雨"
		Beat.ROOT_WARNING, Beat.ROOT_SWEEP: return "根须震浪"
		_: return "菌褶扇射"


func can_take_damage() -> bool:
	return beat != Beat.GROW


func core_near(at: Vector2) -> Vector2:
	var a := to_global(CORE_OFFSETS[0])
	var b := to_global(CORE_OFFSETS[1])
	return a if a.distance_squared_to(at) <= b.distance_squared_to(at) else b


func projectile_reaches(at: Vector2, padding: float) -> bool:
	return can_take_damage() and at.distance_to(core_near(at)) <= CORE_RADIUS + padding


func clear_spores() -> void:
	for shot in _shots:
		if is_instance_valid(shot) and not shot.from_player:
			shot.set_physics_process(false)
			shot.queue_free()
	_shots.clear()


func dissolve() -> void:
	clear_spores()
	_regalia.rig.dissolve(boss.get_parent(),FAN_COLOR,true)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or boss.hp <= 0 or boss._hitstop_t > 0.0: return
	elapsed += delta
	match beat:
		Beat.RAIN:
			if volley_count < _rain_rows.size() and elapsed >= volley_count * RAIN_INTERVAL:
				_drop_rain(_rain_rows[volley_count], volley_count)
				volley_count += 1
		Beat.ROOT_SWEEP:
			_hit_roots()
		Beat.FAN:
			if volley_count < _fan_rows.size() and elapsed >= volley_count * ORBIT_INTERVAL:
				_spout_fans(volley_count)
				volley_count += 1
	if elapsed >= _beat_length():
		_enter_beat(_next_beat())
	_pose_tower()
	_refresh_layers(beat == Beat.OPEN)


func _next_beat() -> Beat:
	match beat:
		Beat.OPEN: return Beat.RAIN_WARNING
		Beat.RAIN:
			# A high perch draws a sideways volley. Staying low draws roots.
			_fan_first = cycle > 0 and _hunter_body().y < -55.0
			clear_spores()
			return Beat.FAN_WARNING if _fan_first else Beat.ROOT_WARNING
		Beat.FAN:
			clear_spores()
			return Beat.ROOT_WARNING if _fan_first else Beat.OPEN
		Beat.ROOT_SWEEP:
			return Beat.OPEN if _fan_first else Beat.FAN_WARNING
		_: return (beat+1) as Beat


func _beat_length() -> float:
	return _open_duration if beat==Beat.OPEN else float(DURATIONS[beat])


func _enter_beat(next: Beat) -> void:
	beat = next
	elapsed = 0.0
	volley_count = 0
	_swept = false
	match beat:
		Beat.RAIN_WARNING:
			_build_rain_rows()
			AudioManager.play_sfx_at("sfx_spore_fuse", to_global(_mouth(_rain_side)), -4.5, 0.035)
			if _rain_shelf.has_area():
				AudioManager.play_sfx_at("sfx_beast_coil", to_global(_rain_shelf.get_center()), -5.0, 0.025)
		Beat.RAIN:
			Fx.directional_shake(get_tree(), Vector2(_rain_side * 0.35, 1.0), 4.8, 0.15)
		Beat.ROOT_WARNING:
			_plan_root_ledge()
			AudioManager.play_sfx_at("sfx_colossus_draw", global_position, -4.0, 0.03)
		Beat.ROOT_SWEEP:
			AudioManager.play_sfx_at("sfx_arena_strike_spore", global_position, -3.5, 0.035, 640.0)
			PhysicsFx.spawn_dust_burst(boss.get_parent(), boss.tile_world, global_position, Vector2.UP, 12)
			Fx.directional_shake(get_tree(), Vector2.UP, 8.2, 0.23)
		Beat.FAN_WARNING:
			_plan_fan()
			AudioManager.play_sfx_at("sfx_armor_graze", to_global(_mouth(_orbit_side)), -4.0, 0.028)
		Beat.OPEN:
			clear_spores()
			_open_duration = OPEN_TIME + _approach_time(core_near(to_global(_hunter_body())),CORE_RADIUS)
			cycle += 1
			AudioManager.play_sfx_at("sfx_core_open", core_near(to_global(_hunter_body())), -4.0, 0.012, 600.0)
			for core: Vector2 in CORE_OFFSETS:
				PhysicsFx.spawn_impact_sparks(boss.get_parent(), boss.tile_world, to_global(core), Vector2.UP, 7, FAN_COLOR)


func _hunter_body() -> Vector2:
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	return to_local(hunter.global_position - Vector2(0, 16)) if hunter != null else Vector2(112, -16)


func _flank(at: Vector2) -> float:
	if absf(at.x) > 8.0: return signf(at.x)
	return 1.0 if cycle % 2 == 0 else -1.0


func _mouth(side: float) -> Vector2:
	return Vector2(side * 88.0, -114.0)


func _read_brick_shelves() -> void:
	var world := boss.tile_world
	for cell: Vector2i in world.grapple_anchors:
		if world.get_tile(cell.x, cell.y) != TileWorld.T_BRICK_PLATFORM: continue
		if world.get_tile(cell.x - 1, cell.y) == TileWorld.T_BRICK_PLATFORM: continue
		var span := 1
		while world.get_tile(cell.x + span, cell.y) == TileWorld.T_BRICK_PLATFORM:
			span += 1
		var size := float(TileWorld.TILE_SIZE)
		var corner := to_local(world.tile_to_world_center(cell.x, cell.y)) - Vector2.ONE * size * 0.5
		_brick_shelves.append(Rect2(corner, Vector2(span * size, size)))


func _plan_shelf_drips(target: Vector2) -> void:
	_rain_shelf = Rect2()
	_shelf_drips.clear()
	var clearance := INF
	for shelf in _brick_shelves:
		if target.x < shelf.position.x or target.x >= shelf.end.x: continue
		var gap := target.y - shelf.end.y
		if gap < -4.0 or gap >= clearance: continue
		clearance = gap
		_rain_shelf = shelf
	if not _rain_shelf.has_area(): return
	var count := ceili(_rain_shelf.size.x / LEAK_SPACING)
	for i in count:
		var x := lerpf(_rain_shelf.position.x, _rain_shelf.end.x, (float(i) + 0.5) / count)
		_shelf_drips.append(Vector2(x, _rain_landing(Vector2(x, _rain_shelf.end.y + 1.0))))


func _rain_landing(start: Vector2) -> float:
	var stop := boss.tile_world.arena_platform_contact(to_global(start), to_global(Vector2(start.x, 0.0)))
	return to_local(stop).y if stop.is_finite() else 0.0


func _build_rain_rows() -> void:
	var target := _hunter_body()
	_rain_side = _flank(target)
	_plan_shelf_drips(target)
	var focus_x := clampf(target.x + _rain_side * 36.0, _room.position.x + 144.0, _room.end.x - 144.0)
	var gap := clampf(target.x - _rain_side * 106.0, _room.position.x + 43.0, _room.end.x - 43.0)
	_rain_rows.clear()
	var grid := 24.0
	for row in RAIN_VOLLEYS:
		var drops := PackedVector2Array()
		var x := maxf(focus_x - 259.0, _room.position.x + 8.0) + fposmod(float(row) * 13.0 + cycle * 7.0, grid)
		while x < minf(focus_x + 259.0, _room.end.x - 6.0):
			if absf(x - gap) > 28.0:
				drops.append(Vector2(x, _rain_landing(Vector2(x, _room.position.y + 7.0))))
			x += grid
		_rain_rows.append(drops)


func _drop_rain(row: PackedVector2Array, index: int) -> void:
	for drop in row:
		_fire(Vector2(drop.x, _room.position.y + 7.0), Vector2.DOWN * (310.0 + index * 24.0),
			RAIN_COLOR, 26, "腐菌巨像 · 孢子豪雨", 1.35, Projectile.FungalSpore.RAIN)
	AudioManager.play_sfx_at("sfx_colossus_spores", to_global(_mouth(_rain_side)), -3.0 - index * 1.5, 0.04)
	if index not in [1, 2] or _shelf_drips.is_empty(): return
	var start_y := _rain_shelf.end.y + 1.0
	for drop in _shelf_drips:
		_fire(Vector2(drop.x, start_y), Vector2.DOWN * (322.0 + index * 34.0),
			LEAK_COLOR, 34, "腐菌巨像 · 檐下孢雨", 0.66, Projectile.FungalSpore.RAIN)
	if index == 1:
		var release := Vector2(_rain_shelf.get_center().x, start_y)
		AudioManager.play_sfx_at("sfx_spore_burst", to_global(release), -2.0, 0.035)
		PhysicsFx.spawn_impact_sparks(boss.get_parent(), boss.tile_world, to_global(release), Vector2.DOWN, 12, LEAK_COLOR)


func _plan_root_ledge() -> void:
	_root_ledge = Rect2()
	_ledge_struck = false
	var target := _hunter_body()
	var nearest := INF
	var selected := Rect2()
	for shelf in _brick_shelves:
		var across := absf(target.x - clampf(target.x, shelf.position.x, shelf.end.x))
		var height := absf(target.y - (shelf.position.y - 15.0))
		if across > 96.0 or height > 116.0: continue
		var score := across * 1.6 + height
		if score >= nearest: continue
		nearest = score
		selected = shelf
	if selected.has_area():
		_root_ledge = Rect2(selected.position - Vector2(0.0, SHELF_EXPOSURE),
			Vector2(selected.size.x, SHELF_EXPOSURE + selected.size.y + 36.0))
		# The lowest ledge's downward reach can otherwise cross the floor.
		_root_ledge.size.y = minf(_root_ledge.size.y,-_root_ledge.position.y)


func _plan_fan() -> void:
	var target := _hunter_body()
	_orbit_side = _flank(target)
	# Leave one marked landing lane a short move toward the core from the current flank.
	var refuge_x := clampf(target.x - _orbit_side * 69.0, _room.position.x + 41.0, _room.end.x - 41.0)
	_counter_gap = Rect2(refuge_x - 28.0, -62.0, 56.0, 55.0)
	var gap_clearance := _counter_gap.grow(12.0)
	_fan_rows.clear()
	for row in ORBIT_VOLLEYS:
		var side := _orbit_side if row < 2 else -_orbit_side
		var aim := target if row < 2 else Vector2(-target.x * 0.72, clampf(target.y - (row - 2) * 38.0, -145.0, -16.0))
		var mouth := _mouth(side)
		var speed := 262.0 + float(row) * 28.0
		var orbit_rate := side * (0.80 if (row+cycle) % 2 == 0 else -0.92)
		var base_angle := mouth.angle_to_point(aim) - orbit_rate * minf(0.48, mouth.distance_to(aim) / speed * 0.5)
		var paths: Array[OrbitalShot] = []
		for offset: float in ORBIT_FAN:
			var shot := OrbitalShot.new()
			var ray := Vector2.from_angle(base_angle + offset * side + (0.13 * side if row == 1 else 0.0))
			shot.origin = mouth + ray * 12.0
			shot.velocity = ray * speed
			shot.curve = orbit_rate
			shot.lifetime = 1.03 if row == 0 else 0.93
			shot.preview = _trace_orbit(shot)
			var playable := true
			for point: Vector2 in shot.preview:
				if gap_clearance.has_point(point):
					playable = false
					break
			if playable: paths.append(shot)
		_fan_rows.append(paths)


func _trace_orbit(shot: OrbitalShot) -> PackedVector2Array:
	var path := PackedVector2Array([shot.origin])
	var step := 1.0 / Engine.physics_ticks_per_second
	var at := shot.origin
	var dir := shot.velocity
	for frame in range(1, ceili(shot.lifetime / step)):
		dir = dir.rotated(shot.curve * step)
		var next := at + dir * step
		var cell := boss.tile_world.world_to_tile(to_global(next))
		if boss.tile_world.is_solid(cell.x, cell.y): break
		at = next
		if frame % 3 == 0: path.append(at)
	if not path[-1].is_equal_approx(at): path.append(at)
	return path


func _spout_fans(row: int) -> void:
	for shot: OrbitalShot in _fan_rows[row]:
		_fire(shot.origin, shot.velocity, FAN_COLOR, 28, "腐菌巨像 · 轨道孢弹",
			shot.lifetime, Projectile.FungalSpore.ORBIT, shot.curve)
	var side := _orbit_side if row < 2 else -_orbit_side
	AudioManager.play_sfx_at("sfx_spore_burst", to_global(_mouth(side)), -1.5, 0.04)
	Fx.directional_shake(get_tree(), Vector2(side, -0.16), 4.8 if row == 0 else 3.4, 0.12)


func _fire(at: Vector2, velocity: Vector2, color: Color, raw: int, cause: String,
		lifetime: float, style: Projectile.FungalSpore, curve := 0.0) -> void:
	var shot := Projectile.spawn(boss.get_parent(), boss.tile_world, to_global(at), velocity,
		roundi(raw * boss._arena_damage), 92.0, color, false, 0, 0, false, 4, 9.0, 0.0)
	shot.flight = Projectile.Flight.SPORE
	shot.strike = WeaponVfx.Strike.SPORE
	shot.hit_cause = cause
	shot.life = lifetime
	shot.fungal_spore = style
	shot.curve_speed = curve
	shot.blocked_by_arena_platform = style == Projectile.FungalSpore.RAIN
	shot.poison_seconds = 2.5 if shot.blocked_by_arena_platform else 3.5
	shot.mark_arena_shot(boss)
	_shots.append(shot)


func _root_bounds() -> Rect2:
	return Rect2(_room.position.x, -ROOT_HEIGHT, _room.size.x, ROOT_HEIGHT)


func _sweep_reach() -> float:
	return lerpf(28.0, maxf(absf(_room.position.x), _room.end.x),
		ease(clampf(elapsed / DURATIONS[Beat.ROOT_SWEEP], 0.0, 1.0), 0.86))


func _ledge_progress() -> float:
	if not _root_ledge.has_area(): return 0.0
	var center := absf(_root_ledge.get_center().x)
	return clampf((_sweep_reach() - center + 25.0) / 48.0, 0.0, 1.0)


func _ground_tip_height(x: float, reach: float) -> float:
	return lerpf(16.0, ROOT_HEIGHT, clampf((reach - absf(x)) / 51.0, 0.0, 1.0))


func _ledge_hitbox(rise: float) -> Rect2:
	var active := _root_ledge
	active.size.y *= rise
	active.position.y = _root_ledge.end.y - active.size.y
	return active


func _hit_roots() -> void:
	if not _ledge_struck and _ledge_progress() >= 0.60:
		_ledge_struck = true
		var impact := to_global(Vector2(_root_ledge.get_center().x, _root_ledge.position.y + SHELF_EXPOSURE))
		PhysicsFx.spawn_tile_debris(boss.get_parent(), boss.tile_world, impact, TileWorld.T_BRICK_PLATFORM, 10, Vector2(0, -100))
		PhysicsFx.spawn_dust_burst(boss.get_parent(), boss.tile_world, impact, Vector2.UP, 9)
		AudioManager.play_sfx_at("sfx_crate_smash", impact, -3.0, 0.035)
	if _swept: return
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	if hunter == null: return
	var body := to_local(hunter.global_position - Vector2(0, 13))
	var reach := _sweep_reach()
	var on_ground := _root_bounds().has_point(body) and absf(body.x) <= reach and body.y >= -_ground_tip_height(body.x, reach)
	var rise := _ledge_progress()
	var on_ledge := rise >= 0.60 and _ledge_hitbox(rise).has_point(body)
	if not (on_ground or on_ledge): return
	_swept = true
	if hunter.take_ballistic_damage(roundi(48.0 * boss._arena_damage), 18.0, 4,
			Vector2(signf(body.x) * 170.0, -138.0), "腐菌巨像 · 根须震浪", null,
			PlayerSide.Impact.NORMAL, Vector2.UP, WeaponVfx.Strike.SPORE,0.0,false,boss.combat_rank()):
		CombatFeedback.apply_local_hitstop(boss, [hunter], 0.075)


func _pose_tower() -> void:
	var t := clampf(elapsed / _beat_length(), 0.0, 1.0)
	var lift := MORPH.reveal(elapsed) if beat == Beat.GROW else 1.0
	var size := _tower.texture.get_size()
	_tower.scale = Vector2(lerpf(0.82, 1.0, lift), lerpf(0.12, 1.0, lift))
	_tower.position = (-size * _tower.scale * Vector2(0.5, 1.0)).round()
	var shine := 1.10 + minf(boss._hurt_flash * 4.0, 0.24)
	_tower.modulate = Color(shine, shine, shine, lift)
	var motion := 0.0
	var light := 0.0
	var side := 0.0
	match beat:
		Beat.RAIN_WARNING:
			motion = 8.0 * smoothstep(0.0, 1.0, t)
			light = 0.26 + t * 1.05
			side = _rain_side
		Beat.RAIN:
			motion = -10.0 * exp(-elapsed * 8.0)
			light = 0.9 * exp(-elapsed * 4.0)
			side = _rain_side
		Beat.ROOT_WARNING:
			motion = 2.1 * sin(t * TAU * 2.0) * t
		Beat.ROOT_SWEEP:
			motion = 5.5 * sin(t * PI)
		Beat.FAN_WARNING:
			motion = 10.0 * smoothstep(0.1, 1.0, t)
			light = t * 1.40
			side = _orbit_side
		Beat.FAN:
			motion = -9.0 * _fan_recoil()
			light = _fan_recoil()
			side = _orbit_side if volley_count < 3 else -_orbit_side
		Beat.OPEN:
			motion = 3.0 * (1.0 - smoothstep(0.0, 0.28, t))
	_regalia.resting = beat == Beat.OPEN
	_regalia.power = clampf(light,0.0,1.0) if motion >= 0 else 0.0
	_regalia.recoil = clampf(-motion/9.0,0.0,1.0)
	_regalia.rig.gesture = &""
	_regalia.rig.side = side
	if beat in [Beat.FAN_WARNING,Beat.FAN]:
		_regalia.rig.gesture = &"fan"
	elif beat in [Beat.ROOT_WARNING,Beat.ROOT_SWEEP]:
		_regalia.rig.gesture = &"root"
		_regalia.power = smoothstep(.05,.78,t) if beat == Beat.ROOT_WARNING else 0.0
		_regalia.recoil = 1.0 - smoothstep(.10,.83,t) if beat == Beat.ROOT_SWEEP else 0.0
	elif beat == Beat.RAIN and volley_count > 0:
		_regalia.recoil = 1.0 - smoothstep(0.0,RAIN_INTERVAL,elapsed - (volley_count-1)*RAIN_INTERVAL)
	_crown.set_shader_parameter("crown_motion", motion)
	_crown.set_shader_parameter("crown_light", light)
	_crown.set_shader_parameter("crown_side", side)
	_crown.set_shader_parameter("open_core", _core_open(t) if beat == Beat.OPEN else 0.0)


func _fan_recoil() -> float:
	if elapsed > ORBIT_INTERVAL * (ORBIT_VOLLEYS - 1) + 0.19: return 0.0
	return 1.0 - clampf(fmod(elapsed, ORBIT_INTERVAL) / 0.19, 0.0, 1.0)


func _atlas(row: int, frame: int, area: Rect2, ink := Color.WHITE) -> void:
	draw_texture_rect_region(ORBIT_ART, area, Rect2(Vector2(posmod(frame, 4), row) * CELL, CELL), ink)


func _draw_indicators() -> void:
	if not is_instance_valid(boss): return
	match beat:
		Beat.RAIN_WARNING: _draw_rain_warning(DURATIONS[beat] - elapsed)
		Beat.RAIN: _draw_rain_warning(-elapsed)
		Beat.ROOT_WARNING:
			var pulse := WARNING.intensity(DURATIONS[beat] - elapsed)
			WARNING.area(indicators, _root_bounds(), pulse)
			WARNING.area(indicators, _root_ledge, pulse)
		Beat.FAN_WARNING: _draw_fan_warning(DURATIONS[beat] - elapsed)
		Beat.FAN: _draw_fan_warning(-elapsed)
		Beat.OPEN:
			var progress := clampf(elapsed / _open_duration, 0.0, 1.0)
			for core: Vector2 in CORE_OFFSETS:
				_core_ticks(core, CORE_RADIUS + 4.0, 4.0, Color("#c7f993", _core_shine(progress)))


func _draw() -> void:
	if not is_instance_valid(boss): return
	var progress := clampf(elapsed / _beat_length(), 0.0, 1.0)
	match beat:
		Beat.RAIN_WARNING:
			_draw_crown_charge(_mouth(_rain_side), progress, false)
			BURST.gather(self,boss.kind,_mouth(_rain_side),progress,false)
		Beat.RAIN:
			_draw_crown_charge(_mouth(_rain_side), maxf(0.0, 1.0 - elapsed * 2.6), false)
		Beat.ROOT_WARNING:
			for side: float in [-1.0,1.0]:
				var limit := _room.end.x if side>0.0 else -_room.position.x
				for i in 12:
					var u := (i+.5)/12.0
					var rise := smoothstep(u*.68,u*.68+.26,progress)
					if rise <= 0.0: continue
					var at := Vector2(u*side*limit,-1.0)
					var tip := at + Vector2(4*side,-rise*(5.0+2.0*sin(i*17)))
					draw_colored_polygon(PackedVector2Array([at-Vector2(8,0),tip,at+Vector2(8,0)]),Color("92b642",rise*.88))
					draw_circle(tip,1.2,Color("ffec83",rise))
		Beat.ROOT_SWEEP:
			_draw_root_sweep(progress)
		Beat.FAN_WARNING:
			_draw_crown_charge(_mouth(_orbit_side), progress, true)
			_draw_crown_charge(_mouth(-_orbit_side), progress * 0.66, true)
		Beat.FAN:
			var kick := _fan_recoil()
			var side := _orbit_side if volley_count < 3 else -_orbit_side
			var mouth := _mouth(side)
			BURST.gather(self,boss.kind,mouth,1-kick,true)
			_atlas(3, int(elapsed * 32.0), Rect2(mouth - Vector2(27, 23), Vector2(54, 46)), Color(1, 1, 1, kick))
	_draw_cores(progress)


func _draw_root_sweep(progress: float) -> void:
	var reach := _sweep_reach()
	var area := _root_bounds().intersection(Rect2(-reach, -ROOT_HEIGHT, reach * 2.0, ROOT_HEIGHT))
	for x in range(roundi(area.position.x), roundi(area.end.x), 26):
		var height := _ground_tip_height(x + 13.0, reach)
		var size := Vector2(minf(28.0, area.end.x - x), height)
		_atlas(2, floori(float(x) / 26.0), Rect2(Vector2(x, -height), size), Color(1.24, 1.43, 1.08, 0.86 - progress * 0.40))
	if not _root_ledge.has_area(): return
	var rise := _ledge_progress()
	if rise <= 0.0: return
	var left := roundi(_root_ledge.position.x)
	var limit := roundi(_root_ledge.end.x)
	var foot := Vector2(_root_ledge.get_center().x, 0.0)
	var top := Vector2(foot.x + 5.0, lerpf(0.0, _root_ledge.end.y, rise))
	draw_polyline(PackedVector2Array([foot, (foot + top) * 0.5 + Vector2(-12, 0), top]), Color("#7d5138", 0.85), 6.0)
	var ledge := _ledge_hitbox(rise)
	for x in range(left, limit, 24):
		var cap := Rect2(x, ledge.position.y, minf(26.0, limit - x), ledge.size.y)
		_atlas(2, floori(float(x) / 24.0), cap, Color(1.12, 1.43, .9, rise*.82))
		BURST.flare(self,cap.position+Vector2(cap.size.x*.6,5),2.5,Color("fcff83"),rise)


func _draw_rain_warning(first_wave_left: float) -> void:
	for i in range(volley_count, _rain_rows.size()):
		var remaining := first_wave_left + i * RAIN_INTERVAL
		var pulse := WARNING.intensity(remaining, 0.20)
		if pulse > 0.0:
			for drop in _rain_rows[i]:
				WARNING.oval(indicators, drop - Vector2(0, 4), Vector2(9, 7), pulse)
		if i in [1, 2] and _rain_shelf.has_area():
			var eave := Rect2(Vector2(_rain_shelf.position.x, _rain_shelf.end.y - 2.0),
				Vector2(_rain_shelf.size.x, 12.0))
			WARNING.area(indicators, eave, WARNING.intensity(remaining, 0.28))


func _draw_fan_warning(first_wave_left: float) -> void:
	for row in range(volley_count, _fan_rows.size()):
		var pulse := WARNING.intensity(first_wave_left + row * ORBIT_INTERVAL, 0.21)
		if pulse <= 0.0: continue
		for shot: OrbitalShot in _fan_rows[row]:
			if shot.preview.size() < 2: continue
			var aim := shot.preview[0].move_toward(shot.preview[1], 15.0)
			WARNING.band(indicators, shot.preview[0], aim, 9.0, pulse)
			var index := mini(4, shot.preview.size() - 1)
			WARNING.oval(indicators, shot.preview[index], Vector2(7, 5), pulse * 0.8)


func _draw_crown_charge(mouth: Vector2, amount: float, orbital: bool) -> void:
	if amount <= 0.0: return
	var color := FAN_COLOR if orbital else RAIN_COLOR
	var radius := lerpf(39.0, 17.0, amount) if orbital else lerpf(32.0, 12.0, amount)
	if orbital:
		draw_arc(mouth, radius, elapsed * 2.6, elapsed * 2.6 + TAU * 0.80, 20, Color(color, amount * 0.72), 2.0)
	for i in (8 if orbital else 5):
		var angle := i * TAU / (8.0 if orbital else 5.0) + elapsed * (4.5 if orbital else 2.0)
		var offset := Vector2.from_angle(angle) * Vector2(radius, radius * (0.64 if orbital else 0.35))
		_atlas(1 if orbital else 0, i + int(elapsed * 20.0), Rect2(mouth + offset - Vector2(6, 6), Vector2(12, 12)),
			Color(1.0, 1.0, 1.0, (0.27 + amount * 0.68) * amount))


func _core_open(progress: float) -> float:
	return smoothstep(0.0, 0.11, progress) * (1.0 - smoothstep(0.84, 1.0, progress))


func _core_shine(progress: float) -> float:
	return (0.85 + sin(progress * TAU * 2.0) * 0.15) * _core_open(progress)


func _draw_cores(progress: float) -> void:
	if beat == Beat.GROW: return
	for core: Vector2 in CORE_OFFSETS:
		if beat == Beat.OPEN:
			var opening := _core_open(progress)
			var shine := _core_shine(progress)
			for side: float in [-1.0, 1.0]:
				var plate := core + Vector2(side * (5.0 + opening * 13.0), -4.0 - opening * 6.0)
				_atlas(2, 1 if side < 0 else 2, Rect2(plate - Vector2(9, 11), Vector2(18, 20)),
					Color(0.75, 0.83, 0.72, 0.84))
			draw_circle(core, CORE_RADIUS + 4.0, Color("#f0ff94", 0.24))
			draw_arc(core, CORE_RADIUS, 0.0, TAU, 20, Color("#efffc4", shine), 2.0)
		else:
			draw_circle(core, CORE_RADIUS, Color("#20261c", 0.71))
			draw_arc(core, CORE_RADIUS, 0.18, 2.96, 8, Color("#a39751"), 2.0)
