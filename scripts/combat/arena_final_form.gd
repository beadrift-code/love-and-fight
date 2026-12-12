extends Node2D
const BURST := preload("res://scripts/combat/arena_burst.gd")
## Transformed arena bosses share the timeline. Each move owns its attack geometry.

enum Beat { MORPH, WINDUP, ACTIVE, OPEN }
enum Move { WEB_RAIN, LEG_STAMPS, BLOOD_GATES, MOON_HEW, RUNE_CEILING, THUNDER_MARK }

const CORE_RADIUS := 16.0
const ART := preload("res://scripts/combat/arena_spell_art.gd")
const WARNING := preload("res://scripts/combat/arena_warning.gd")
const POSE_SHADER := preload("res://scripts/effects/arena_final_form.gdshader")
const SILK := "mini_spider_queen"
const BLOOD := "mini_crimson_duke"
const STORM := "boss_warden"
const PROFILES := {
	SILK: {
		"style": 0.0, "tint": Color("#d5aeff"), "title": "垂巢形态", "opening": "毒囊外露",
		"moves": [Move.WEB_RAIN, Move.LEG_STAMPS], "open_time": 2.03, "strike": WeaponVfx.Strike.WEB,
		"flight": Projectile.Flight.WEB,
	},
	BLOOD: {
		"style": 1.0, "tint": Color("#ff7a99"), "title": "血月化身", "opening": "血核坠地",
		"moves": [Move.BLOOD_GATES, Move.MOON_HEW], "open_time": 2.10, "strike": WeaponVfx.Strike.ROSE,
		"flight": Projectile.Flight.CRESCENT,
	},
	STORM: {
		"style": 2.0, "tint": Color("#b9e5ff"), "title": "祭坛化身", "opening": "祭心外露",
		"moves": [Move.RUNE_CEILING, Move.THUNDER_MARK, Move.THUNDER_MARK], "open_time": 2.00,
		"strike": WeaponVfx.Strike.STORM, "flight": Projectile.Flight.RUNE,
	},
}
const MOVES := {
	Move.WEB_RAIN: [0.60, 1.38, "蛛后 · 丝幕", "sfx_brood_call", "sfx_brood_web"],
	Move.LEG_STAMPS: [0.47, 1.68, "蛛后 · 蛛足穿刺", "sfx_beast_coil", "sfx_heavy_shatter"],
	Move.BLOOD_GATES: [0.55, 1.28, "大公爵 · 血门剑潮", "sfx_duke_draw", "sfx_duke_crescent"],
	Move.MOON_HEW: [0.52, 1.28, "大公爵 · 血月处刑", "sfx_duke_draw", "sfx_heavy_hit"],
	Move.RUNE_CEILING: [0.60, 1.44, "守坛骑士 · 符文天幕", "sfx_warden_draw", "sfx_warden_rune"],
	Move.THUNDER_MARK: [0.51, 0.41, "守坛骑士 · 裁决雷柱", "sfx_storm_warning", "sfx_storm_strike"],
}
const MORPH := preload("res://scripts/combat/arena_form_morph.gd")
const CLAW_RELOCKS := [0.26, 0.82]
const CLAW_WARNING := 0.46
const HEW_RELOCK := 0.32
const HEW_WARNING := 0.48

class Shot:
	var at: Vector2
	var speed: Vector2
	var path: PackedVector2Array
	var delay: float
	var life: float
	var cover: bool
	var damage: int
	var fired := false


class Hazard:
	var box := Rect2()
	var axis := PackedVector2Array()
	var width := 0.0
	var delay := 0.0
	var warned_at := 0.0
	var damage := 0
	var fired := false

	func contains(at: Vector2) -> bool:
		if axis.is_empty(): return box.has_point(at)
		var line := axis[1] - axis[0]
		var along := line.normalized()
		var relative := at - axis[0]
		return relative.dot(along) >= 0.0 and relative.dot(along) < line.length() \
			and absf(relative.cross(along)) <= width * 0.5


var _regalia := preload("res://scripts/combat/boss_regalia.gd").new()
var boss: CaveEnemy
var beat := Beat.MORPH
var move := Move.WEB_RAIN
var elapsed := 0.0
var cycle := 0
var _move_index := 0
var _duration := MORPH.DURATION
var _room: Rect2
var _profile: Dictionary
var _tint: Color
var _moves: Array
var _sprite: Sprite2D
var _pose: ShaderMaterial
var _shots: Array[Shot] = []
var _marks: Array[Hazard] = []
var _live: Array[Projectile] = []
var _focus := Vector2.ZERO
var _counter_x := 0.0
var _glide_from := 0.0
var _glide_to := 0.0
var _glide_length := 0.0
var _glide_elapsed := 0.0
var _counter_side := 1.0
var _charged_lane := Rect2()


func awaken(source: CaveEnemy, texture: Texture2D) -> void:
	boss = source
	_profile = PROFILES[boss.kind]
	_tint = _profile.tint
	_moves = _profile.moves
	_room = Rect2(boss.arena_bounds.position - boss.global_position, boss.arena_bounds.size)
	z_as_relative = false
	z_index = 17
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.centered = false
	_sprite.z_as_relative = false
	_sprite.z_index = 7
	_pose = ShaderMaterial.new()
	_pose.shader = POSE_SHADER
	_pose.set_shader_parameter("style", _profile.style)
	_pose.set_shader_parameter("accent", _tint)
	_sprite.material = _pose
	add_child(_sprite)
	_regalia.mount(_sprite,boss.kind,true)
	_pose_art()


func opening_left() -> float:
	return maxf(0.0, _duration - elapsed) if beat == Beat.OPEN else 0.0


func caption() -> String:
	if opening_left() > 0.0: return _profile.opening
	if beat in [Beat.WINDUP,Beat.ACTIVE]: return str(MOVES[move][2]).get_slice(" · ",1)
	return _profile.title


func can_take_damage() -> bool:
	return beat != Beat.MORPH


func _core_center() -> Vector2:
	var vertical := -39.0
	if boss.kind == SILK:
		vertical = -34.0 - _silk_lift()
	elif boss.kind == BLOOD:
		vertical = -64.0 - _blood_lift()
	return Vector2(_body_x(), vertical)


func core_near(_at: Vector2) -> Vector2:
	return to_global(_core_center())


func projectile_reaches(at: Vector2, padding: float) -> bool:
	return can_take_damage() and to_local(at).distance_to(_core_center()) <= CORE_RADIUS + padding


func _silk_lift() -> float:
	if beat == Beat.OPEN:
		return 102.0 * (1.0 - smoothstep(0.0, 0.17, elapsed))
	if cycle > 0 and beat == Beat.WINDUP and _move_index == 0:
		return 102.0 * smoothstep(0,.33,elapsed)
	return 102.0 - (_action_pulse() * 18.0 if move == Move.LEG_STAMPS else 0.0)


func _blood_lift() -> float:
	if beat == Beat.OPEN:
		return 66.0 * (1.0 - smoothstep(0.0, 0.16, elapsed))
	var rise := smoothstep(0,.29,elapsed) if cycle > 0 and beat == Beat.WINDUP and _move_index == 0 else 1.0
	return (66.0 + sin(elapsed * 8.0) * 5.0)*rise


func _body_x() -> float:
	return _counter_x


func _swoop(destination: float, duration: float) -> void:
	_glide_from = _counter_x
	_glide_to = clampf(destination,_room.position.x+114.0,_room.end.x-114.0)
	_glide_elapsed = 0.0
	_glide_length = duration


func _glide(delta: float) -> void:
	if _glide_elapsed >= _glide_length: return
	_glide_elapsed = minf(_glide_length,_glide_elapsed+delta)
	_counter_x = lerpf(_glide_from,_glide_to,smoothstep(0.0,_glide_length,_glide_elapsed))


func _clear_shots() -> void:
	for shot in _live:
		if is_instance_valid(shot) and not shot.from_player:
			shot.set_physics_process(false)
			shot.queue_free()
	_live.clear()


func dissolve() -> void:
	_clear_shots()
	var remains := Sprite2D.new()
	remains.texture = _sprite.texture
	remains.centered = false
	remains.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	remains.z_as_relative = false
	remains.z_index = 7
	boss.get_parent().add_child(remains)
	remains.global_transform = _sprite.global_transform
	var tween := remains.create_tween().set_parallel(true)
	tween.tween_property(remains, "modulate", Color(_tint, 0.0), 0.69)
	tween.tween_property(remains, "position:y", remains.position.y + (22.0 if boss.kind == STORM else -25.0), 0.69)
	tween.chain().tween_callback(remains.queue_free)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or boss.hp <= 0: return
	_glide(delta)
	var previous := elapsed
	elapsed += delta
	if beat == Beat.ACTIVE:
		_queue_followup(previous)
		_advance_attack()
	if _charged_lane.has_area(): _tick_charged_lane()
	if elapsed >= _duration:
		match beat:
			Beat.MORPH, Beat.OPEN:
				_move_index = 0
				_arm_move()
			Beat.WINDUP:
				beat = Beat.ACTIVE
				elapsed = 0.0
				_duration = MOVES[move][1]
				AudioManager.play_sfx_at(MOVES[move][4], to_global(_focus), -3.0, 0.045, 540.0)
				Fx.directional_shake(get_tree(), _axis(), 4.8, 0.15)
			Beat.ACTIVE:
				_move_index += 1
				if _move_index < _moves.size():
					_arm_move()
				else:
					_expose_core()
	_pose_art()
	queue_redraw()


func _queue_followup(previous: float) -> void:
	if move == Move.LEG_STAMPS:
		for lock_at: float in CLAW_RELOCKS:
			if previous < lock_at and elapsed >= lock_at:
				var target := _hunter_at()
				_plan_leg(target, elapsed + CLAW_WARNING, elapsed)
				AudioManager.play_sfx_at("sfx_beast_coil", to_global(target), -6.0, 0.03)
	elif move == Move.MOON_HEW and previous < HEW_RELOCK and elapsed >= HEW_RELOCK:
		var target := _hunter_at()
		_add_hew(target, _counter_side * 0.62, elapsed + HEW_WARNING, elapsed)
		AudioManager.play_sfx_at("sfx_duke_draw", to_global(target), -4.0, 0.03)


func _tick_charged_lane() -> void:
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	if hunter == null or not _charged_lane.has_point(to_local(hunter.global_position - Vector2(0, 14))): return
	hunter.take_ballistic_damage(roundi(23.0 * boss._arena_damage), 9.0, boss.attack_pen,
		Vector2(signf(hunter.global_position.x - to_global(_charged_lane.get_center()).x) * 145.0, -100),
		"守坛骑士 · 雷柱余电", null, PlayerSide.Impact.NORMAL, Vector2.UP, WeaponVfx.Strike.STORM)


func _axis() -> Vector2:
	if move == Move.BLOOD_GATES or move == Move.MOON_HEW:
		return Vector2(_counter_side, 0.12)
	return Vector2.DOWN


func _hunter_at() -> Vector2:
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	return to_local(hunter.global_position) if hunter != null else Vector2(-84, 0)


func _arm_move() -> void:
	move = _moves[_move_index]
	beat = Beat.WINDUP
	elapsed = 0.0
	_duration = MOVES[move][0]
	_shots.clear()
	_marks.clear()
	_focus = _hunter_at()
	_counter_side = 1.0 if _focus.x >= 0.0 else -1.0
	match move:
		Move.WEB_RAIN:
			_swoop(_counter_side * 58.0,1.45)
			_plan_ceiling(true)
			_plan_snare()
		Move.LEG_STAMPS: _plan_leg(_focus, 0.08)
		Move.BLOOD_GATES: _plan_gates()
		Move.MOON_HEW: _plan_hew()
		Move.RUNE_CEILING: _plan_ceiling(false)
		Move.THUNDER_MARK:
			var last := _move_index == _moves.size() - 1
			if last and boss.hp <= boss.max_hp * 0.36: _duration = 0.45
			var half_width := 34.0 if last else 30.0
			var x := clampf(_focus.x, _room.position.x + half_width, _room.end.x - half_width)
			_add_box(Rect2(x - half_width, _room.position.y, half_width * 2.0, _room.size.y + 1.0),
				0.0, 43 if last else 39)
	AudioManager.play_sfx_at(MOVES[move][3], to_global(_focus), -4.5, 0.028, 540.0)


func _expose_core() -> void:
	beat = Beat.OPEN
	cycle += 1
	elapsed = 0.0
	_duration = _profile.open_time
	_charged_lane = Rect2()
	_clear_shots()
	_shots.clear()
	_marks.clear()
	var at := core_near(global_position)
	AudioManager.play_sfx_at("sfx_armor_break", at, -4.0, 0.03, 520.0)
	PhysicsFx.spawn_impact_sparks(boss.get_parent(), boss.tile_world, at, Vector2.UP, 9, _tint)


func _plan_ceiling(silk: bool) -> void:
	var stride := 29.0 if silk else 37.0
	var left := maxf(_room.position.x + 9.0, _focus.x - 270.0)
	var right := minf(_room.end.x - 8.0, _focus.x + 270.0)
	# Reverse the sweep on the next cycle. Keep one continuous break in the curtain.
	var sweep := _counter_side if cycle%2 == 0 else -_counter_side
	var gap := clampf(_focus.x - sweep * (78.0 if silk else 69.0),left+36,right-36)
	for wave in (4 if silk else 3):
		var x := left + fposmod(cycle * 9.0 + wave * (13.0 if silk else 24.0), stride)
		while x < right:
			if absf(gap - x) > (31.0 if silk else 34.0):
				var across := inverse_lerp(left,right,x)
				var lag := (across if sweep>0 else 1.0-across)*0.18 if silk else absf(across-.5)*0.36
				_add_shot(Vector2(x, _room.position.y + 6.0), Vector2(0, 305.0 + wave * 36.0),
					wave * 0.17 + lag, 1.20, 19 if silk else 25, true)
			x += stride
	if not silk:
		var side := _counter_side
		var pitch := clampf(_focus.y - 14.0, _room.position.y + 30.0, -15.0)
		for flank: float in [-side, side]:
			var mouth := Vector2(flank * 59.0, -105.0)
			var line := mouth.direction_to(Vector2(_focus.x + flank * 54.0, pitch))
			for offset: float in [-0.39, -0.25, -0.12, 0.0, 0.14, 0.26, 0.40]:
				var speed := line.rotated(offset) * 263.0
				_add_shot(mouth, speed, 0.34 if flank == -side else 0.54, 0.96, 24, false)


func _plan_snare() -> void:
	var body := _focus - Vector2(0, 14.0)
	var world := boss.tile_world
	var under := world.world_to_tile(to_global(body))
	var left := body.x - 42.0
	var right := body.x + 42.0
	var low := minf(1.0, body.y + 14.0)
	var high := maxf(_room.position.y, low - 31.0)
	# Trace upwards to the nearest actual brick row the hunter is sheltering beneath.
	for y in range(under.y - 1, 1, -1):
		if world.get_tile(under.x, y) != TileWorld.T_BRICK_PLATFORM: continue
		var first := under.x
		var last := under.x + 1
		while world.get_tile(first - 1, y) == TileWorld.T_BRICK_PLATFORM: first -= 1
		while world.get_tile(last, y) == TileWorld.T_BRICK_PLATFORM: last += 1
		var size := float(TileWorld.TILE_SIZE)
		var brick := to_local(world.tile_to_world_center(first, y)) - Vector2.ONE * (size * 0.5)
		left = brick.x
		right = brick.x + (last - first) * size
		break
	var area := Rect2(left, high, right - left, low - high).intersection(_room.grow_individual(0, 0, 0, 1))
	_add_box(area, 0.58, 30)


func _plan_leg(at: Vector2, impact_at: float, warned_at := 0.0) -> void:
	var x := clampf(at.x, _room.position.x + 36.0, _room.end.x - 36.0)
	var bottom := clampf(at.y + 16.0, _room.position.y + 49.0, 1.0)
	# Swing on the ceiling rig towards each committed strike. The mark stays fixed.
	_swoop(clampf(x*.62,-124,124),.40)
	_add_box(Rect2(x - 36.0, bottom - 56.0, 72.0, 56.0), impact_at, 33, warned_at)
	for side: float in [-1.0, 1.0]:
		var origin := Vector2(x + side * 17.0, bottom - 17.0)
		_add_shot(origin, Vector2(side * 207, -130.0), impact_at + 0.05, 0.43, 19, false)
		_add_shot(origin, Vector2(side * 168, -222.0), impact_at + 0.13, 0.42, 17, false)


func _plan_gates() -> void:
	var x := clampf(_focus.x, _room.position.x + 110.0, _room.end.x - 110.0)
	var hunter_y := clampf(_focus.y - 14.0, _room.position.y + 22.0, -14.0)
	for gate in 3:
		var side := _counter_side if gate % 2 == 0 else -_counter_side
		var origin := clampf(x + side * 179.0, _room.position.x + 12.0, _room.end.x - 12.0)
		var base := hunter_y + [-8.0, -65.0, 36.0][gate] as float
		var drift := [0.0, 104.0, -93.0][gate] as float
		for i in 5:
			var height := clampf(base - i * 22.0, _room.position.y + 7.0, -10.0)
			if i > 0 and is_equal_approx(height, _room.position.y + 7.0): break
			_add_shot(Vector2(origin, height), Vector2(-side * (315.0 + gate * 22.0), drift),
				gate * 0.20 + (i if gate%2==cycle%2 else 4-i)*0.026, 1.04, 25, false)


func _plan_hew() -> void:
	var destination := clampf(_focus.x, -145.0, 145.0)
	if absf(destination - _counter_x) > 14.0:
		EnemyAttackCue.arena_burst(get_parent(), to_global(Vector2(_counter_x, -69)), EnemyAttackCue.ArenaBurst.BLOOD_GATE)
		EnemyAttackCue.arena_burst(get_parent(), to_global(Vector2(destination, -69)), EnemyAttackCue.ArenaBurst.BLOOD_GATE)
	_swoop(destination,0.29)
	_add_hew(_focus, -_counter_side * 0.55, 0.08)


func _add_hew(at: Vector2, slope: float, impact_at: float, warned_at := 0.0) -> void:
	if warned_at > 0.0:
		_swoop(clampf(at.x+signf(slope)*48,-152,152),.34)
	var y := clampf(at.y - 14.0, _room.position.y + 9.0, -5.0)
	var ceiling := at.x + (_room.position.y + 4.0 - y) / slope
	var floor := at.x + (4.0 - y) / slope
	var a := maxf(_room.position.x, minf(ceiling, floor))
	var b := minf(_room.end.x, maxf(ceiling, floor))
	if b <= a: return
	var mark := Hazard.new()
	mark.axis = PackedVector2Array([Vector2(a, y + slope * (a - at.x)), Vector2(b, y + slope * (b - at.x))])
	mark.width = 30.0 if warned_at <= 0.0 else 32.0
	mark.delay = impact_at
	mark.warned_at = warned_at
	mark.damage = 39 if warned_at <= 0.0 else 35
	_marks.append(mark)


func _add_box(area: Rect2, delay: float, damage: int, warned_at := 0.0) -> void:
	var mark := Hazard.new()
	mark.box = area
	mark.delay = delay
	mark.warned_at = warned_at
	mark.damage = damage
	_marks.append(mark)


func _add_shot(at: Vector2, speed: Vector2, delay: float, life: float, damage: int, cover: bool) -> void:
	var s := Shot.new()
	s.at = at
	s.speed = speed
	s.delay = delay
	s.life = life
	s.damage = damage
	s.cover = cover
	var actual := PackedVector2Array([at])
	var step := 1.0 / Engine.physics_ticks_per_second
	var end := at
	for n in range(1, ceili(life / step)):
		var next := at + speed * (n * step)
		if cover:
			var stop := boss.tile_world.arena_platform_contact(to_global(end), to_global(next))
			if stop.is_finite():
				end = to_local(stop)
				break
		var cell := boss.tile_world.world_to_tile(to_global(next))
		if boss.tile_world.is_solid(cell.x, cell.y): break
		end = next
	if at.distance_to(end) <= 2.0: return
	actual.append(end)
	s.path = actual
	_shots.append(s)


func _advance_attack() -> void:
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	for shot in _shots:
		if not shot.fired and elapsed >= shot.delay:
			shot.fired = true
			_fire_shot(shot)
	for mark in _marks:
		if mark.fired or elapsed < mark.delay: continue
		mark.fired = true
		if move == Move.THUNDER_MARK and _move_index == 1:
			_charged_lane = mark.box
		elif mark.warned_at > 0.0:
			var at := mark.box.get_center() if mark.axis.is_empty() else mark.axis[0].lerp(mark.axis[1], 0.5)
			AudioManager.play_sfx_at(MOVES[move][4], to_global(at), -4.0, 0.045, 540.0)
		if move != Move.THUNDER_MARK:
			Fx.directional_shake(get_tree(), _axis(), 5.0, 0.13)
		if hunter == null or not mark.contains(to_local(hunter.global_position - Vector2(0, 14))): continue
		var center := mark.box.get_center().x if mark.axis.is_empty() else _focus.x
		var push := signf(to_local(hunter.global_position).x - center)
		var hit := hunter.take_ballistic_damage(roundi(mark.damage * boss._arena_damage), 14.0, boss.attack_pen,
			Vector2(push * 145.0, -151.0), MOVES[move][2], null, PlayerSide.Impact.NORMAL, _axis(), _profile.strike)
		if hit: CombatFeedback.apply_local_hitstop(boss, [hunter], 0.052)


func _fire_shot(plan: Shot) -> void:
	var shot := Projectile.spawn(boss.get_parent(), boss.tile_world, to_global(plan.at), plan.speed,
		roundi(plan.damage * boss._arena_damage), 83.0, _tint, false, 0, 0, false, boss.attack_pen, 7.0, 0.0)
	shot.flight = _profile.flight
	shot.strike = _profile.strike
	shot.hit_cause = MOVES[move][2]
	shot.life = plan.life
	shot.blocked_by_arena_platform = plan.cover
	shot.final_form_trail = true
	shot.is_web_slow = boss.kind == SILK
	shot.mark_arena_shot(boss)
	_live.append(shot)


func _action_pulse() -> float:
	if beat == Beat.WINDUP: return smoothstep(0.18, 1.0, elapsed / _duration)
	if beat != Beat.ACTIVE: return 0.0
	var last := 0.0
	for mark in _marks:
		if mark.fired: last = maxf(last, mark.delay)
	for shot in _shots:
		if shot.fired: last = maxf(last, shot.delay)
	return 1.0 - smoothstep(0.03, 0.26, elapsed - last)


func _pose_art() -> void:
	var life := MORPH.reveal(elapsed) if beat == Beat.MORPH else 1.0
	var kick := _action_pulse()
	var lift := _silk_lift() if boss.kind == SILK else (_blood_lift() if boss.kind == BLOOD else 0.0)
	var size := _sprite.texture.get_size()
	var base_scale := Vector2(0.84, 0.25)
	var entry_lift := lift * life
	if boss.kind == SILK:
		base_scale = Vector2(0.51, 0.62)
		entry_lift = lift + (1.0 - life) * 52.0
	elif boss.kind == BLOOD:
		base_scale = Vector2(0.43, 0.91)
	_sprite.scale = base_scale.lerp(Vector2.ONE, life)
	_sprite.position = (Vector2(_body_x(), -entry_lift) - size * _sprite.scale * Vector2(0.5, 1.0)).round()
	var flare := 1.13 + minf(boss._hurt_flash * 5.0, 0.28)
	_sprite.modulate = Color(flare, flare, flare, life)
	_regalia.resting = beat == Beat.OPEN
	_regalia.power = kick if beat == Beat.WINDUP else 0.0
	_regalia.recoil = kick if beat == Beat.ACTIVE else 0.0
	_pose.set_shader_parameter("energy", kick if beat != Beat.OPEN else 0.35)


func _draw() -> void:
	if not is_instance_valid(boss): return
	if beat == Beat.MORPH: return
	if boss.kind == SILK: _draw_silk_threads()
	if boss.kind == BLOOD and _glide_elapsed < _glide_length:
		# The trail ends at the moving shoulders, well above the diagonal danger band.
		var shoulder := Vector2(_body_x(),-_blood_lift()-114)
		var progress := _glide_elapsed/_glide_length
		for i in 5:
			var wing := shoulder + Vector2(0,12*i)
			var tail := wing + Vector2((_glide_from-_glide_to)*.40,(i-2)*12)
			var bend := wing.lerp(tail,.42)+Vector2(0,12*sin(i+progress*PI))
			draw_polyline(PackedVector2Array([tail,bend,wing]),Color(_tint,sin(progress*PI)*.63),2)
	if boss.kind == STORM and beat != Beat.OPEN: _draw_totem_links()
	if _charged_lane.has_area(): _draw_charged_lane()
	if beat == Beat.WINDUP or beat == Beat.ACTIVE:
		_draw_shot_marks()
		for mark in _marks: _draw_hazard(mark)
		_draw_cast()
	_draw_core()


func _draw_silk_threads() -> void:
	var lift := _silk_lift()
	for i in 7:
		var side := i - 3
		var base := Vector2(_body_x() + float(side) * 32.0, -lift - 102.0 + absf(side) * 12.0)
		var ceiling := Vector2(float(side) * 57.0, _room.position.y)
		var knots := PackedVector2Array([ceiling, ceiling.lerp(base, 0.70) + Vector2(8, 0), base])
		draw_polyline(knots, Color("#342340", 0.74), 4)
		draw_polyline(knots, Color(_tint, 0.47), 1.5)


func _draw_totem_links() -> void:
	for node in boss._active_boss_nodes:
		if not is_instance_valid(node): continue
		var target := to_local((node as ShootableProp).hit_position())
		var head := Vector2(signf(target.x) * 23.0, -54.0)
		var bend := head.lerp(target, 0.52) + Vector2(0.0, -7.0)
		var line := PackedVector2Array([head, bend, target])
		draw_polyline(line, Color("#27344c", 0.82), 3.0)
		draw_polyline(line, Color(_tint, 0.42), 1.5)
		var at := head.lerp(target, 1.0 - fposmod(elapsed * 0.88, 1.0))
		draw_circle(at, 2.0, Color("#eaf4ff", 0.8))


func _time_before_release(delay: float) -> float:
	return _duration - elapsed + delay if beat == Beat.WINDUP else delay - elapsed


func _draw_shot_marks() -> void:
	for shot in _shots:
		if shot.fired: continue
		var pulse := WARNING.intensity(_time_before_release(shot.delay), 0.20)
		if pulse <= 0.0: continue
		var from := shot.path[0]
		var to := shot.path[-1]
		if move == Move.BLOOD_GATES:
			glow_gate(from,pulse)
		var head := from.move_toward(to, 20.0)
		WARNING.band(self, from, head, 10.0, pulse * 0.86)
		if shot.cover:
			WARNING.oval(self, to, Vector2(9, 5), pulse * 0.72)


func _draw_hazard(mark: Hazard) -> void:
	if not mark.fired:
		var pulse := WARNING.intensity(_time_before_release(mark.delay))
		if mark.axis.is_empty():
			WARNING.area(self, mark.box, pulse)
		else:
			WARNING.band(self, mark.axis[0], mark.axis[1], mark.width, pulse)
		return
	var fade := 1.0 - clampf((elapsed - mark.delay) / 0.31, 0.0, 1.0)
	if fade <= 0.0: return
	if not mark.axis.is_empty():
		var a := mark.axis[0]
		var b := mark.axis[1]
		BURST.cut(self,a,b,mark.width,fade)
		return
	if move == Move.WEB_RAIN:
		_draw_snare(mark.box, fade)
		return
	ART.paint(self, boss.kind, 2 if move == Move.THUNDER_MARK else 1, mark.box, fade*.65)
	BURST.impact(self,boss.kind,mark.box,fade)
	if move == Move.THUNDER_MARK:
		var shock := Rect2(mark.box.position.x, -30.0, mark.box.size.x, 30.0)
		ART.paint(self, boss.kind, 3, shock, fade)


func _draw_snare(area: Rect2, energy: float) -> void:
	var at := area.get_center().round()
	var ink := Color(_tint, energy)
	for row in 3:
		var y := area.position.y + (row + 1) * area.size.y / 4.0
		var knots := PackedVector2Array([Vector2(area.position.x, y), Vector2(at.x, y + (row - 1) * 4.0), Vector2(area.end.x, y)])
		draw_polyline(knots, Color("#38203d", energy), 4)
		draw_polyline(knots, ink, 2)
		draw_circle(knots[1], 3.0, ink)
	ART.paint(self, boss.kind, 1, area, energy * 0.84)


func _draw_charged_lane() -> void:
	var ink := Color("#bdeaff")
	var width := _charged_lane.size.x
	var base := Vector2(_charged_lane.get_center().x, _charged_lane.end.y - 1.0)
	for i in 3:
		var pieces := PackedVector2Array()
		for point in 10:
			var x := base.x + (i - 1) * width * 0.28 + sin(elapsed * 31.0 + point * 7.0 + i) * 6.0
			pieces.append(Vector2(x, lerpf(base.y, _charged_lane.position.y, point / 9.0)).round())
		draw_polyline(pieces, Color("#476ea9", 0.68), 4)
		draw_polyline(pieces, Color(ink, 0.42), 1)
	ART.paint(self, boss.kind, 3, Rect2(base - Vector2(width * 0.5, 24), Vector2(width, 24)), 0.72)


func _draw_cast() -> void:
	var pulse := _action_pulse()
	if pulse <= 0.0: return
	var at := Vector2(_body_x(), -114.0)
	if boss.kind == SILK:
		at.y = -_silk_lift() - 82.0
	elif boss.kind == BLOOD and move == Move.BLOOD_GATES:
		for shot in _shots:
			if shot.fired and elapsed - shot.delay < 0.19:
				var gate := Rect2(shot.at - Vector2(10, 19), Vector2(20, 38))
				ART.paint(self, boss.kind, 1, gate, pulse)
		return
	elif boss.kind == BLOOD:
		at.y = -143.0
	BURST.gather(self,boss.kind,at,pulse if beat==Beat.WINDUP else 1.0-pulse,beat==Beat.ACTIVE)
	var size := Vector2(55, 57) * (0.68 + pulse * 0.43)
	ART.paint(self, boss.kind, 0 if beat == Beat.WINDUP else 1, Rect2(at - size * 0.5, size), pulse * 0.88)


func _draw_core() -> void:
	if beat == Beat.MORPH: return
	var at := _core_center().round()
	if beat == Beat.OPEN:
		var light := smoothstep(0.0, 0.17, elapsed) * (0.85 + sin(elapsed * TAU * 2.0) * 0.15)
		ART.paint(self, boss.kind, 0, Rect2(at - Vector2(14, 14), Vector2(28, 28)), light * 0.78)
		draw_circle(at, CORE_RADIUS + 6.0, Color(_tint, 0.19 * light))
		draw_arc(at, CORE_RADIUS, 0, TAU, 24, Color(_tint.lightened(0.55), light), 2.0)
		for side: float in [-1.0, 1.0]:
			var corner := at + Vector2(side * (CORE_RADIUS + 5.0), 0)
			draw_line(corner - Vector2(0, 5), corner + Vector2(0, 5), Color(_tint, light), 2.0)
	else:
		draw_arc(at, CORE_RADIUS - 3.0, 0.24, PI - 0.24, 12, Color(_tint, 0.33), 1.0)


func glow_gate(at: Vector2, pulse: float) -> void:
	BURST.glow(self,at,Vector2(38,36),_tint,pulse)
	draw_arc(at,9,0,TAU,12,Color("ffb284",pulse),2)
