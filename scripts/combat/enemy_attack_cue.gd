class_name EnemyAttackCue
extends Node2D
const BURST := preload("res://scripts/combat/arena_burst.gd")
## Small emissive details sit above the RGB darkness. The creature itself retains its mine lighting.

enum Mark { SIGHT, SILK, SPORE, EMBER, KNIFE, CRESCENT, BLINK, STORM, RIVET, ORB, LEAP, HILT }
enum Flourish { WEB, GILLS, ROSE, OATH, WING, POUNCE, STRING, BONE, EMBER, SHADOW, IRON, ORB, BOMB, GEL, JAW }
const ARENA_ART := preload("res://scripts/combat/arena_spell_art.gd")
const WARNING := preload("res://scripts/combat/arena_warning.gd")
enum ArenaBurst { SILK, SPORE, BLOOD_GATE, CRESCENT, THUNDER_FIRST, THUNDER_SECOND }
const ARENA_COLORS := [Color("#ebbcf5"), Color("#dbec91"), Color("#ff929d"), Color("#ff9ba4"),
	Color("#f7bd73"), Color("#bde4ff")]
const ARENA_BURST_TIME := 0.38
const ATLAS := preload("res://assets/vfx/enemy_cast_marks.png")
const FLOURISH_SHEET := preload("res://assets/vfx/enemy_flourish.png")
const MATTER := preload("res://assets/vfx/enemy_matter.png")
const MATTER_CELL := Vector2(40,40)
const FLOURISH_CELL := Vector2(96,96)
const MEND_MARK := Flourish.JAW + 2
const GLINT := preload("res://scripts/effects/enemy_attack_glint.gdshader")
const CELL := Vector2(30, 30)
const COLORS := [Color("#df927b"), Color("#c4a9cf"), Color("#accc8e"), Color("#eea371"),
	Color("#c895b4"), Color("#df99a0"), Color("#c7aad9"), Color("#efc982"),
	Color("#c4b39a"), Color("#c59bc0"), Color("#cfbda4"), Color("#efcf95")]
const TELL_RIMS := {
	Flourish.SHADOW: Color("#c79dcf"), Flourish.IRON: Color("#e4bd83"),
	Flourish.ORB: Color("#e5a0a9"), Flourish.WING: Color("#d3a1b9"), Flourish.GEL: Color("#a4d6c1"),
}

var _rim: Sprite2D
var _source: Sprite2D
var _enemy: CaveEnemy
var _sees_body := false
var _mark := Mark.SIGHT
var _flourish := Flourish.STRING
# Detached burst instances render the strike's impact.
var _burst := false
var _age := 0.0
var _storm := false
var _arena_burst := -1
var _burst_direction := Vector2.RIGHT


func setup(source: Sprite2D) -> void:
	_source = source
	_enemy = get_parent() as CaveEnemy
	_mark = _mark_for(_enemy.kind)
	_flourish = _flourish_for(_enemy.kind)
	z_as_relative = false
	z_index = 19
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rim = Sprite2D.new()
	_rim.texture = source.texture
	_rim.hframes = source.hframes
	_rim.vframes = source.vframes
	var mat := ShaderMaterial.new()
	mat.shader = GLINT
	mat.set_shader_parameter("glint", TELL_RIMS.get(_flourish, COLORS[_mark]))
	mat.set_shader_parameter("midtone", 0.23)
	var clips_to_mine := _enemy.tile_world != null and _enemy.tile_world.use_terraria_lighting and DisplayServer.get_name() != "headless"
	if clips_to_mine and not _enemy.is_boss():
		material = _enemy.tile_world.terrain_effect_material(false)
	if _flourish in TELL_RIMS:
		mat.set_shader_parameter("contour", 0.68)
		if clips_to_mine:
			_enemy.tile_world.bind_effect_terrain(mat)
			mat.set_shader_parameter("clip_to_terrain", true)
	_rim.material = mat
	add_child(_rim)
	set_physics_process(false)
	hide()


static func _mark_for(kind: String) -> Mark:
	match kind:
		"bat", "slime", "mimic": return Mark.LEAP
		"cave_spider", "mini_spider_queen": return Mark.SILK
		"spore_bomber", "mini_fungal_colossus": return Mark.SPORE
		"goblin_bomber", "lava_golem": return Mark.EMBER
		"crimson_warlock": return Mark.ORB
		"shadow_assassin": return Mark.BLINK
		"skeleton": return Mark.KNIFE
		"abyss_shieldbearer": return Mark.RIVET
		"mini_crimson_duke": return Mark.CRESCENT
		"boss_warden": return Mark.HILT
		_: return Mark.SIGHT


static func _flourish_for(kind: String) -> Flourish:
	match kind:
		"mini_spider_queen", "cave_spider": return Flourish.WEB
		"mini_fungal_colossus": return Flourish.GILLS
		"mini_crimson_duke": return Flourish.ROSE
		"boss_warden": return Flourish.OATH
		"bat": return Flourish.WING
		"spore_bomber": return Flourish.POUNCE
		"slime": return Flourish.GEL
		"mimic": return Flourish.JAW
		"skeleton": return Flourish.BONE
		"goblin_bomber": return Flourish.BOMB
		"lava_golem": return Flourish.EMBER
		"shadow_assassin": return Flourish.SHADOW
		"abyss_shieldbearer": return Flourish.IRON
		"crimson_warlock": return Flourish.ORB
		_: return Flourish.STRING


func refresh(enemy: CaveEnemy) -> void:
	var recovery := enemy._arena_recovery_left > 0.0
	var charging := enemy._telegraph_t > 0.0 or enemy._bat_windup > 0.0
	var striking := enemy._strike_pose > 0.0 or enemy._bat_dive > 0.0
	var channel := enemy._shell_heal_t > 0.0 or (enemy.kind == "boss_warden" and not enemy._active_boss_nodes.is_empty())
	var field := enemy._fuse_t > 0.0 or enemy._lightning_t > 0.0 or enemy._queen_landing.is_finite()
	visible = (charging or striking or field or channel or recovery or enemy._swing_left>0) and not enemy.dormant_mimic and is_instance_valid(enemy._observer)
	if not visible: return
	var eyes := enemy._observer.global_position + Vector2(0, -16)
	_sees_body = EnemyAttackPattern.clear_segment(enemy.tile_world, eyes, enemy.global_position + Vector2(0, enemy._rest_y))
	if not enemy.is_boss() and not _sees_body and not enemy._blink_pending:
		hide()
		return
	_rim.visible = _sees_body and (striking or (enemy.is_boss() and (charging or channel)))
	_rim.transform = _source.transform
	_rim.flip_h = _source.flip_h
	_rim.frame_coords = _source.frame_coords
	var strength := 0.92 if enemy._aim_locked or striking else 0.60
	(_rim.material as ShaderMaterial).set_shader_parameter("strength", strength)
	queue_redraw()


func _draw() -> void:
	if _arena_burst >= 0:
		_draw_arena_burst()
		return
	if _burst:
		_draw_impact()
		return
	if not is_instance_valid(_enemy) or not is_instance_valid(_enemy._observer): return
	if _enemy._close_cast or _enemy._swing_left>0:
		var flash := WARNING.intensity(_enemy._telegraph_t,.21) if _enemy._close_cast else _enemy._swing_left/.14
		WARNING.oval(self,_enemy.swing_center(),Vector2.ONE*_enemy.swing_radius(),flash*.85)
		if _enemy._swing_left>0: _paint_flourish(4+clampi(int((.14-_enemy._swing_left)*40),0,5))
		return
	if _enemy._queen_landing.is_finite():
		var landing := to_local(_enemy._queen_landing)
		var progress := 1.0 - _enemy._telegraph_t / CaveEnemy.QUEEN_POUNCE_TIME
		if _enemy._queen_airborne:
			var down := _enemy.velocity.y
			var height := maxf(0.0, _enemy._queen_landing.y - _enemy.global_position.y)
			var landing_left := (sqrt(down * down + 2.0 * CaveEnemy.QUEEN_POUNCE_GRAVITY * height) - down) / CaveEnemy.QUEEN_POUNCE_GRAVITY
			WARNING.oval(self, landing, Vector2.ONE * CaveEnemy.QUEEN_LANDING_RADIUS, WARNING.intensity(landing_left))
		elif _sees_body:
			_draw_arena_opener(progress, false)
		return
	if _enemy._lightning_t > 0.0:
		var target := to_local(_enemy._lightning_target)
		WARNING.oval(self, target, Vector2.ONE * EnemyAttackPattern.LIGHTNING_RADIUS,
			WARNING.intensity(_enemy._lightning_t))
	if _enemy._blink_pending and _enemy.is_boss():
		var entry := to_local(_enemy._blink_destination)
		var reveal := _enemy.blink_reveal_time()
		var progress := clampf(1.0 - (_enemy._telegraph_t - reveal) / maxf(0.01, _enemy._windup_total - reveal), 0, 1)
		if _enemy.arena_bounds.has_area():
			WARNING.oval(self, entry + Vector2(0, -24), Vector2(18, 29),
				WARNING.intensity(_enemy._telegraph_t - reveal, 0.20))
			if _sees_body and _enemy.has_arena_opener():
				_draw_arena_opener(0.20 + progress * 0.58, false)
		else:
			_stamp(Mark.BLINK, entry - Vector2(0, 18), progress, 0.0)
			var gap := lerpf(16, 6, clampf(progress, 0, 1))
			for side in [-1, 1]:
				var foot := entry + Vector2(side * gap, -2)
				_stroke(foot, foot + Vector2(side * 6, -5), COLORS[Mark.BLINK])
	if _enemy._fuse_t > 0.0:
		var fuse := 1.0 - _enemy._fuse_t / EnemyAttackPattern.FUSE_TIME
		WARNING.oval(self, Vector2.ZERO, Vector2.ONE * EnemyAttackPattern.FUSE_RADIUS,
			WARNING.intensity(_enemy._fuse_t, 0.20) * 0.88)
		if _sees_body:
			for side in [-1,1]:
				_draw_matter(Flourish.GILLS, Vector2(side*(6.0+3.0*fuse),-8.0-4.0*fuse), 0, fuse, 0.42+fuse*0.36)
	if not _sees_body: return
	if _enemy._arena_recovery_left > 0.0 and _enemy._strike_pose <= 0.0:
		var at := Vector2(0, _enemy._rest_y * 2 - 16)
		for i in 3:
			var dim := 1.0 if _enemy._arena_recovery_left > i * 0.30 else 0.23
			_diamond(at + Vector2((i - 1) * 7, abs(i - 1) * 2), Vector2(2, 3), Color("#a8eada", dim))
	if _enemy._shell_heal_t > 0.0 or (_enemy.kind == "boss_warden" and not _enemy._active_boss_nodes.is_empty()):
		_draw_links()
	if _enemy._telegraph_t > 0.0 and not _enemy._blink_pending:
		var progress := 1.0 - _enemy._telegraph_t / _enemy._windup_total
		if _enemy.kind in EnemyAttackPattern.HOPPERS:
			var pulse := _locked_flash()
			_draw_contact_path(_enemy.hop_launch_velocity(), EnemyAttackPattern.GROUND_GRAVITY, 0.22, pulse)
		else:
			_draw_paths(progress)
	elif _enemy._bat_windup > 0.0:
		var pulse := WARNING.intensity(_enemy._bat_windup, 0.18)
		_draw_contact_path(_enemy._bat_heading * EnemyAttackPattern.BAT_DIVE_SPEED, 0.0, EnemyAttackPattern.BAT_DIVE_TIME, pulse)
	elif _enemy._bat_dive > 0.0:
		_paint_flourish(4 + clampi(int((1.0-_enemy._bat_dive/EnemyAttackPattern.BAT_DIVE_TIME)*6),0,5))
	elif _enemy._strike_pose > 0.0:
		var progress := 1.0 - _enemy._strike_pose / _enemy.strike_pose_time()
		if _enemy.has_arena_opener():
			_draw_arena_opener(progress, true)
		else:
			_paint_flourish(4 + clampi(int(progress * 6), 0, 5))


func _paint_flourish(key: int) -> void:
	var origin := _enemy.muzzle_offset(_enemy._attack_dir)
	var dir := _enemy._attack_dir
	var angle := 0.0
	var size_factor := 1.0
	var side := -1.0 if _source.flip_h else 1.0
	var upright := 1.0
	if not _enemy.is_boss():
		size_factor = 0.65
		if _flourish in TELL_RIMS:
			size_factor = 0.90
		if _enemy.kind in EnemyAttackPattern.HOPPERS:
			origin = Vector2(0,-2)
			if key >= 4: origin += to_local(_enemy._takeoff_at)
		elif _flourish == Flourish.WING:
			origin = Vector2(0,_enemy._rest_y)
			dir = _enemy._bat_heading
		if _enemy.kind not in EnemyAttackPattern.HOPPERS and _flourish != Flourish.ORB:
			angle = dir.angle()
			side = 1.0
			if dir.x < 0 and _flourish in [Flourish.SHADOW,Flourish.IRON,Flourish.WING]: upright = -1.0
	if _enemy.kind == "lava_golem":
		for palm in [-1,1]:
			_flourish_at(_flourish, key, _enemy.muzzle_offset(Vector2(palm,0)), 0, Vector2(palm,1)*size_factor)
	else:
		_flourish_at(_flourish, key, origin, angle, Vector2(side,upright)*size_factor)
	if key >= 4 and key <= 8 and _flourish in [Flourish.BONE, Flourish.EMBER, Flourish.WEB]:
		var t := (key - 4) / 5.0
		for i in 3:
			var reach := (4.0 + i * 7.0) * t
			var lift := -sin(t * PI) * (7.0 + i * 4.0)
			if _enemy.kind == "lava_golem":
				for palm in [-1, 1]:
					var start := EnemyAttackPattern.origin(_enemy.kind, Vector2(palm, 0))
					_draw_matter(_flourish, start + Vector2(palm * reach, lift), 0, t, 0.36 if i % 2 == 0 else 0.52)
			else:
				var offset := dir * reach + Vector2(0, lift)
				_draw_matter(_flourish, origin + offset, dir.angle(), t, 0.32)


func _draw_matter(row: Flourish, at: Vector2, angle: float, progress: float, size_factor: float,
		opacity := 1.0, ink := Color.WHITE) -> void:
	var frame := clampi(int(progress * 4.0), 0, 3)
	draw_set_transform(at.round(), angle, Vector2.ONE * size_factor)
	draw_texture_rect_region(MATTER, Rect2(-MATTER_CELL * 0.5, MATTER_CELL),
		Rect2(Vector2(frame, row) * MATTER_CELL, MATTER_CELL), Color(ink, opacity))
	draw_set_transform(Vector2.ZERO)


func _flourish_at(row: int, key: int, at: Vector2, angle: float, size_factor: Vector2) -> void:
	draw_set_transform(at.round(), angle, size_factor)
	draw_texture_rect_region(FLOURISH_SHEET, Rect2(-FLOURISH_CELL*0.5,FLOURISH_CELL),
		Rect2(Vector2(key,row)*FLOURISH_CELL,FLOURISH_CELL))
	draw_set_transform(Vector2.ZERO)


func _draw_paths(progress: float) -> void:
	if _enemy.arena_bounds.has_area() and _enemy.is_boss():
		_draw_arena_shot_flash()
		if _enemy.has_arena_opener(): _draw_arena_opener(progress, false)
		return
	if _flourish == Flourish.ORB and is_instance_valid(_enemy._heal_target):
		_draw_mending(progress, _enemy._heal_target)
	var pulse := _locked_flash()
	if pulse <= 0.0: return
	for velocity in _enemy._shot_velocities:
		_draw_projectile_path(velocity, pulse)


func _locked_flash() -> float:
	if not _enemy._aim_locked: return 0.0
	return WARNING.intensity(_enemy._telegraph_t, minf(0.20, _enemy.aim_lock_time()))


func _draw_projectile_path(vel: Vector2, pulse: float) -> void:
	if vel.is_zero_approx(): return
	var start := _enemy.muzzle_offset(vel)
	var target := to_local(_enemy._observer.global_position + Projectile.HOSTILE_TARGET_OFFSET)
	var duration := clampf((target - start).dot(vel) / vel.length_squared(), 0.18, 0.96)
	if _enemy.kind == "crimson_warlock":
		# The orb can turn after release, so only show its initial approach.
		duration = minf(duration, 0.26)
	var gravity := EnemyAttackPattern.GRAVITY * EnemyAttackPattern.gravity_scale(_enemy.kind)
	var tick := 1.0 / Engine.physics_ticks_per_second
	var path := PackedVector2Array([start])
	var point := start
	for i in range(1, maxi(1, roundi(duration / tick)) + 1):
		var t := i * tick
		var next := start + vel * t + Vector2.DOWN * (0.5 * gravity * t * (t + tick))
		if not EnemyAttackPattern.clear_segment(_enemy.tile_world, to_global(point), to_global(next)): break
		point = next
		if gravity > 0.0 and i % 4 == 0: path.append(point)
	if not point.is_equal_approx(path[-1]): path.append(point)
	if path.size() > 1: WARNING.trail(self, path, Projectile.HOSTILE_HIT_RADIUS, pulse * 0.76)


func _draw_contact_path(vel: Vector2, gravity: float, duration: float, pulse: float) -> void:
	if pulse <= 0.0 or vel.is_zero_approx(): return
	var body := _enemy.global_transform
	var tick := 1.0 / Engine.physics_ticks_per_second
	var path := PackedVector2Array([CaveEnemy.CONTACT_CENTER])
	for i in maxi(1, roundi(duration / tick)):
		var motion := vel * tick
		if _enemy.test_move(body, motion): break
		body.origin += motion
		vel.y += gravity * tick
		if i % 3 == 2: path.append(to_local(body.origin) + CaveEnemy.CONTACT_CENTER)
	var finish := to_local(body.origin) + CaveEnemy.CONTACT_CENTER
	if not finish.is_equal_approx(path[-1]): path.append(finish)
	WARNING.trail(self, path, _enemy.hit_radius + CaveEnemy.CONTACT_PADDING, pulse * 0.80)


func _draw_arena_shot_flash() -> void:
	var pulse := WARNING.intensity(_enemy._telegraph_t, 0.19)
	if pulse <= 0.0: return
	var gravity := EnemyAttackPattern.GRAVITY * EnemyAttackPattern.gravity_scale(_enemy.kind)
	for velocity in _enemy._shot_velocities:
		var start := _enemy.muzzle_offset(velocity)
		var tip := start + velocity * 0.18 + Vector2.DOWN * (0.5 * gravity * 0.18 * 0.18)
		if not EnemyAttackPattern.clear_segment(_enemy.tile_world, to_global(start), to_global(tip)): continue
		var at := start.move_toward(tip, maxf(0.0, start.distance_to(tip) - 13.0))
		WARNING.band(self, at, tip, 8.0, pulse * 0.82)


func _draw_arena_opener(progress: float, fired: bool) -> void:
	var kind := _enemy.kind
	var axis := _enemy._attack_dir
	var side := -1.0 if _source.flip_h else 1.0
	var muzzle := _enemy.muzzle_offset(axis)
	var scale_for_boss := _enemy._arena_size
	var charge := smoothstep(0.05, 0.94, progress)
	var opacity := lerpf(0.62, 0.96, charge)
	BURST.gather(self,kind,muzzle,progress if fired else charge,fired)
	if fired:
		var size := Vector2(38, 32) * (0.87 + progress * 0.65)
		var angle := 0.0 if _flourish == Flourish.GILLS else axis.angle() * 0.26
		ARENA_ART.paint(self, kind, 1, Rect2(muzzle - size * 0.5, size), 0.88 * (1.0 - progress), side < 0.0, angle)
		return
	match _flourish:
		Flourish.WEB:
			var span := lerpf(30.0, 16.0, charge) * scale_for_boss
			var silk := Color("#e9cbff", opacity)
			for n in [-1, 1]:
				var leg := _source.position + Vector2(n * span, 8)
				var knot := muzzle + Vector2(n * 5, 2)
				var elbow := leg.lerp(knot, 0.48) + Vector2(0, lerpf(12.0, 0.0, charge))
				var thread := PackedVector2Array([leg.round(), elbow.round(), knot.round()])
				draw_polyline(thread, Color(silk, opacity * 0.15), 3)
				draw_polyline(thread, silk, 2)
				_diamond(elbow, Vector2(2, 3), silk)
			_diamond(muzzle, Vector2(3, 3), silk)
		Flourish.GILLS:
			var cap := _source.position + Vector2(0, -13 * scale_for_boss)
			var ink := Color("#f5d483", opacity)
			for i in 7:
				var x := float(i - 3)
				var at := cap + Vector2(x * lerpf(9.0, 6.0, charge), absf(x) * 3)
				draw_rect(Rect2(at.round(), Vector2(3, 2 + charge * 4)), ink)
				var mote := at + Vector2(x * 2, -5.0 - fposmod(progress * 29.0 + i * 6.0, 17.0))
				_diamond(mote.round(), Vector2(2, 2), Color("#dff29d", opacity * 0.74))
			_draw_matter(Flourish.GILLS, muzzle, axis.angle(), progress, 0.57 + charge * 0.27)
		Flourish.ROSE:
			var hilt := _source.position + Vector2(side * lerpf(-16.0, 12.0, charge), 8)
			var point := hilt + Vector2(side * lerpf(10.0, 33.0, charge), lerpf(-20.0, -8.0, charge))
			draw_line(hilt.round(), point.round(), Color("#6e2946", opacity), 6)
			draw_line(hilt.round(), point.round(), Color("#ffb2bc", opacity), 2)
			_diamond(point.round(), Vector2(3 + charge * 2, 4), Color("#fff5eb", opacity))
		Flourish.OATH:
			var guard := _source.position + Vector2(side * 19, 14)
			var tip := guard + Vector2(side * lerpf(15.0, 5.0, charge), -41)
			draw_line(guard.round(), tip.round(), Color("#624759", opacity), 6)
			draw_line(guard.round(), tip.round(), Color("#ffdfa0", opacity), 3)
			for i in 4:
				var rune := guard.lerp(tip, (i + 1) * 0.23).round()
				var lit := smoothstep(i * 0.18, (i + 1) * 0.19, progress)
				_diamond(rune, Vector2(3, 4), Color("#d7f6ff", opacity * lit))


func _draw_mending(progress: float, ally: CaveEnemy) -> void:
	if ally.hp <= 0 or ally.hp >= ally.max_hp or ally.is_queued_for_deletion(): return
	var receiver := ally.global_position + Vector2(0,ally._rest_y)
	var eyes := _enemy._observer.global_position + Vector2(0,-16)
	var start := _enemy.muzzle_offset(_enemy._attack_dir)
	if not EnemyAttackPattern.clear_segment(_enemy.tile_world, eyes, receiver): return
	if not EnemyAttackPattern.clear_segment(_enemy.tile_world, to_global(start), receiver): return
	var end := to_local(receiver)
	_flourish_at(MEND_MARK, clampi(int(progress*4),0,3), end, 0, Vector2.ONE*0.82)
	for i in 3:
		var u := fposmod(i / 3.0 + progress * 0.60, 1.0)
		var p := (start.lerp(end,u) + Vector2(0,-8.0*sin(u*PI))).round()
		if not EnemyAttackPattern.clear_segment(_enemy.tile_world, eyes, to_global(p)): continue
		draw_colored_polygon(PackedVector2Array([p+Vector2(-3,0),p+Vector2(0,-3),p+Vector2(3,-3),p+Vector2(1,1)]),Color("#9ed5ac"))


func _draw_links() -> void:
	var shell := _enemy.kind == "mini_fungal_colossus"
	var mark := Mark.SPORE if shell else Mark.BLINK
	var body := Vector2(0, _enemy._rest_y)
	if shell:
		var breath := (1.0 + cos(_enemy._shell_heal_t * TAU * 0.85)) * 0.5
		var radius := lerpf(22, 37, clampf((7.0 - _enemy._shell_heal_t) * 4.0, 0, 1)) + breath * 1.5
		for i in 8:
			var a := PI + PI * i / 8.0
			var b := a + PI * 0.105
			var left := body + Vector2(cos(a) * radius, sin(a) * radius * 0.88 + 5)
			var right := body + Vector2(cos(b) * radius, sin(b) * radius * 0.88 + 5)
			var rib := body.lerp(left.lerp(right, 0.50), 0.70) + Vector2(0,3)
			draw_colored_polygon(PackedVector2Array([left.round(),right.round(),rib.round()]), Color(0.48, 0.80, 0.56, 0.20 + 0.14*breath))
			_stroke(left.round(),right.round(),COLORS[mark])
	for node in _enemy._active_boss_nodes:
		if not is_instance_valid(node) or node.is_queued_for_deletion(): continue
		var source := to_local((node as Node2D).global_position) + Vector2(0, -16)
		var near := body + (source - body).limit_length(160.0)
		var time := -_enemy._shell_heal_t if shell else _enemy._anim_t * 0.15
		for i in 3:
			var u := fposmod(time * 0.85 + i / 3.0, 1.0)
			var point := near.lerp(body, u) + Vector2(0, -sin(PI * u) * 5.0)
			if EnemyAttackPattern.clear_segment(_enemy.tile_world, _enemy.global_position + body, to_global(point)):
				if shell:
					_draw_matter(Flourish.GILLS, point, 0, u, 0.36)
				else:
					_stroke(point, point + near.direction_to(body) * 3.0, COLORS[mark])


func _stamp(mark: Mark, at: Vector2, progress: float, angle: float, side := 1) -> void:
	var key := clampi(int(progress * 4), 0, 3)
	draw_set_transform(at.round(), angle, Vector2(side, 1))
	draw_texture_rect_region(ATLAS, Rect2(-CELL * 0.5, CELL), Rect2(Vector2(key, mark) * CELL, CELL))
	draw_set_transform(Vector2.ZERO)


func _stroke(a: Vector2, b: Vector2, color: Color) -> void:
	if a.round() == b.round(): return
	draw_line(a.round(), b.round(), Color(color,color.a * 0.19), 4.0)
	draw_line(a.round(), b.round(), color, 2.0)


# The floor marks use the same centre and radius as the hit tests.
func _diamond(at: Vector2, size: Vector2, ink: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -size.y), at + Vector2(size.x, 0),
		at + Vector2(0, size.y), at - Vector2(size.x, 0),
	]), ink)


func _silk_impact(at: Vector2, progress: float) -> void:
	var color: Color = ARENA_COLORS[ArenaBurst.SILK]
	var opacity := 1.0 - progress
	var radius := CaveEnemy.QUEEN_LANDING_RADIUS
	var rim := Vector2(radius, 9.0)
	draw_arc(at, radius, PI, TAU, 20, Color(color, opacity * 0.72), 2.0)
	rim *= lerpf(0.72, 1.0, sqrt(progress))
	for layer in [0.38, 0.67, 1.0]:
		var web := PackedVector2Array()
		for i in 13:
			var n := Vector2.from_angle(i * TAU / 12.0)
			web.append((at + n * rim * layer).round())
		if layer == 1.0:
			draw_colored_polygon(web, Color(color, opacity * 0.16))
			draw_polyline(web, Color(color, opacity * 0.18), 3.0)
		draw_polyline(web, Color(color, opacity * (0.85 if layer == 1.0 else 0.47)), 2.0)
	for i in 12:
		var end := at + Vector2.from_angle(i * TAU / 12.0) * rim
		draw_line(at.round(), end.round(), Color(color, opacity * 0.68), 1.0)
		end.y -= sin(progress * PI) * (8 + i % 4 * 7)
		_diamond(end.round(), Vector2(2, 3), Color(color, opacity))
	_diamond(at, Vector2(4, 3), Color("#ffe7fa", opacity * (0.5 + progress * 0.5)))


func _blood_gate(at: Vector2, progress: float, opacity: float) -> void:
	var color: Color = ARENA_COLORS[ArenaBurst.BLOOD_GATE]
	var height := lerpf(27, 66, progress)
	var width := lerpf(7, 16, progress)
	var crown := at - Vector2(0, height)
	var outline := PackedVector2Array([at + Vector2(-width, 0), at + Vector2(-width + 3, -height * 0.70),
		crown, at + Vector2(width - 3, -height * 0.70), at + Vector2(width, 0)])
	draw_colored_polygon(outline, Color("#571938", opacity * 0.75))
	draw_polyline(outline, Color(color, opacity * 0.21), 4)
	draw_polyline(outline, Color(color, opacity), 2)
	for i in 5:
		var point := at + Vector2(0, -height * (0.15 + i * 0.15))
		_diamond(point, Vector2(3 + i % 2, 5), Color(color, opacity * 0.75))
	_diamond(crown, Vector2(4, 6), Color("#ffe5cd", opacity))


static func arena_burst(parent: Node, at: Vector2, style: ArenaBurst, direction := Vector2.RIGHT, layer := 19) -> void:
	if parent == null or DisplayServer.get_name() == "headless": return
	var burst := EnemyAttackCue.new()
	burst._arena_burst = style
	burst._burst_direction = direction
	burst.z_as_relative = false
	burst.z_index = layer
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(burst)
	burst.global_position = at
	burst.queue_redraw()


func _draw_arena_burst() -> void:
	var u := clampf(_age / ARENA_BURST_TIME, 0.0, 1.0)
	var color: Color = ARENA_COLORS[_arena_burst]
	var fade := 1.0 - u
	match _arena_burst:
		ArenaBurst.SILK:
			var radius := CaveEnemy.QUEEN_LANDING_RADIUS
			_silk_impact(Vector2.ZERO, u)
			ARENA_ART.paint(self, "mini_spider_queen", 1, Rect2(-radius, -radius, radius * 2.0, radius), fade)
		ArenaBurst.BLOOD_GATE:
			_blood_gate(Vector2.ZERO, 1.0, fade * 0.53)
			ARENA_ART.paint(self, "mini_crimson_duke", 0, Rect2(-27,-74,54,79), fade)
		ArenaBurst.CRESCENT:
			var at := _burst_direction * lerpf(14.0, 32.0, u)
			var size := Vector2(79, 64) * lerpf(0.80, 1.09, u)
			ARENA_ART.paint(self, "mini_crimson_duke", 1, Rect2(at - size * 0.5, size), fade, _burst_direction.x < 0.0)
		ArenaBurst.SPORE:
			var size := Vector2(83, 60) * lerpf(0.65, 1.22, u)
			ARENA_ART.paint(self, "mini_fungal_colossus", 1, Rect2(-size * 0.5, size), fade)
		ArenaBurst.THUNDER_FIRST, ArenaBurst.THUNDER_SECOND:
			var radius := EnemyAttackPattern.LIGHTNING_RADIUS
			var core := 24.0 if _arena_burst == ArenaBurst.THUNDER_SECOND else 16.0
			ARENA_ART.paint(self, "boss_warden", 2, Rect2(-core, -142, core * 2.0, 142), fade)
			ARENA_ART.paint(self, "boss_warden", 3, Rect2(-radius, -radius * 0.60, radius * 2.0, radius), fade * 0.75)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 18,
				Color(color, fade * 0.70), 2)


static func blink_echo(body: Sprite2D) -> void:
	if DisplayServer.get_name() == "headless": return
	var echo := Sprite2D.new()
	echo.texture = body.texture
	echo.hframes = body.hframes
	echo.vframes = body.vframes
	echo.frame = body.frame
	echo.flip_h = body.flip_h
	body.get_parent().get_parent().add_child(echo)
	echo.global_transform = body.global_transform
	echo.z_index = body.z_index
	echo.modulate = Color(0.76, 0.57, 0.80, 0.68)
	var tween := echo.create_tween()
	tween.tween_property(echo, "modulate:a", 0.0, 0.19)
	tween.tween_callback(echo.queue_free)


static func impact(parent: Node, at: Vector2, lightning: bool) -> void:
	if parent == null or DisplayServer.get_name() == "headless": return
	var burst := EnemyAttackCue.new()
	burst._burst = true
	burst._storm = lightning
	burst.z_as_relative = false
	burst.z_index = 19
	parent.add_child(burst)
	burst.global_position = at


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= (ARENA_BURST_TIME if _arena_burst >= 0 else 0.22): queue_free()
	else: queue_redraw()


func _draw_impact() -> void:
	var u := _age / 0.22
	if _storm:
		if u < 0.56:
			# Broad first key, split white-hot edge, then the brief impression at the feet.
			var width := 1.0 if u < 0.27 else 0.58
			draw_set_transform(Vector2.ZERO, 0, Vector2(width, 1))
			var blade := PackedVector2Array([Vector2(-7,-104),Vector2(4,-82),Vector2(1,-66),Vector2(12,-71),Vector2(4,-40),Vector2(9,-44),Vector2.ZERO,Vector2(-5,-28),Vector2(-1,-45),Vector2(-8,-40),Vector2(-2,-70)])
			draw_colored_polygon(blade, Color("#d49c68"))
			draw_polyline(PackedVector2Array([Vector2(-6,-101),Vector2(2,-73),Vector2(-3,-54),Vector2(6,-60),Vector2(1,-33),Vector2.ZERO]),Color("#fff3cb"),3)
			draw_set_transform(Vector2.ZERO)
			for side in [-1,1]:
				draw_polyline(PackedVector2Array([Vector2(side*3,-30),Vector2(side*14,-49),Vector2(side*13,-57),Vector2(side*21,-71)]),Color("#ceb1df"),2)
		for s in [-1,1]:
			var edge := Vector2(s * EnemyAttackPattern.LIGHTNING_RADIUS * u, -1)
			var tooth := PackedVector2Array([edge,edge+Vector2(-s*7,-2),edge+Vector2(-s*12,-13*(1-u)),edge+Vector2(-s*3,-6)])
			draw_colored_polygon(tooth,Color("#e6bc80",1.0-u))
			for i in 3:
				var spark := Vector2(s*(4+i*6)*u, -sin(u*PI)*(8+i*6))
				_stroke(spark, spark + Vector2(s*2,-3)*(1.0-u), Color("#edd7ae"))
	else:
		for i in 12:
			var n := Vector2.from_angle(i * TAU / 12.0)
			var at := n * lerpf(8.0, EnemyAttackPattern.FUSE_RADIUS, u)
			at.y -= sin(u * PI) * (4.0 + i % 3)
			_draw_matter(Flourish.GILLS, at, n.angle(), u, 0.80-0.26*u, 1.0-u*0.70)
