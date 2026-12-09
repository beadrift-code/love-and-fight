class_name EnemyAttackCue
extends Node2D
## Small emissive details sit above the RGB darkness. The creature itself retains its mine lighting.

enum Mark { SIGHT, SILK, SPORE, EMBER, KNIFE, CRESCENT, BLINK, STORM, RIVET, ORB, LEAP }
const ATLAS := preload("res://assets/vfx/enemy_cast_marks.png")
const GLINT := preload("res://scripts/effects/enemy_attack_glint.gdshader")
const CELL := Vector2(30, 30)
const DARK := Color("#322935")
const COLORS := [Color("#df927b"), Color("#c4a9cf"), Color("#accc8e"), Color("#eea371"),
	Color("#c895b4"), Color("#df99a0"), Color("#c7aad9"), Color("#efc982"),
	Color("#c4b39a"), Color("#c59bc0"), Color("#cfbda4")]

var _rim: Sprite2D
var _source: Sprite2D
var _enemy: CaveEnemy
var _sees_body := false
var _mark := Mark.SIGHT
# Detached burst instances use the same field outline as the warning.
var _burst := false
var _age := 0.0
var _storm := false


func setup(source: Sprite2D) -> void:
	_source = source
	_enemy = get_parent() as CaveEnemy
	_mark = _mark_for(_enemy.kind)
	z_as_relative = false
	z_index = 19
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rim = Sprite2D.new()
	_rim.texture = source.texture
	_rim.hframes = source.hframes
	_rim.vframes = source.vframes
	var mat := ShaderMaterial.new()
	mat.shader = GLINT
	mat.set_shader_parameter("glint", COLORS[_mark])
	mat.set_shader_parameter("midtone", 0.23)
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
		"mini_crimson_duke", "boss_warden": return Mark.CRESCENT
		_: return Mark.SIGHT


func refresh(enemy: CaveEnemy) -> void:
	var charging := enemy._telegraph_t > 0.0 or enemy._bat_windup > 0.0
	var striking := enemy._strike_pose > 0.0 or enemy._bat_dive > 0.0
	var channel := enemy._shell_heal_t > 0.0 or (enemy.kind == "boss_warden" and not enemy._active_boss_nodes.is_empty())
	var field := enemy._fuse_t > 0.0 or enemy._lightning_t > 0.0
	visible = (charging or striking or channel or field) and not enemy.dormant_mimic and is_instance_valid(enemy._observer)
	if not visible: return
	var eyes := enemy._observer.global_position + Vector2(0, -16)
	_sees_body = EnemyAttackPattern.clear_segment(enemy.tile_world, eyes, enemy.global_position + Vector2(0, enemy._rest_y))
	_rim.visible = _sees_body
	_rim.transform = _source.transform
	_rim.flip_h = _source.flip_h
	_rim.frame_coords = _source.frame_coords
	var strength := 0.92 if enemy._aim_locked or striking else 0.60
	(_rim.material as ShaderMaterial).set_shader_parameter("strength", strength)
	queue_redraw()


func _draw() -> void:
	if _burst:
		_draw_impact()
		return
	if not is_instance_valid(_enemy) or not is_instance_valid(_enemy._observer): return
	if _enemy._lightning_t > 0.0:
		var target := to_local(_enemy._lightning_target)
		var progress := 1.0 - _enemy._lightning_t / EnemyAttackPattern.LIGHTNING_TIME
		_field(target, EnemyAttackPattern.LIGHTNING_RADIUS, progress, Mark.STORM)
		var height := lerpf(78, 9, progress)
		_stamp(Mark.STORM, target - Vector2(0, height), progress, 0.0)
	if _enemy._blink_pending:
		var entry := to_local(_enemy._blink_destination)
		var progress := 1.0 - (_enemy._telegraph_t - EnemyAttackPattern.BLINK_STRIKE) / EnemyAttackPattern.BLINK_TRAVEL
		_stamp(Mark.BLINK, entry - Vector2(0, 18), progress, 0.0)
		var gap := lerpf(16, 6, clampf(progress, 0, 1))
		for side in [-1, 1]:
			var foot := entry + Vector2(side * gap, -2)
			_stroke(foot, foot + Vector2(side * 6, -5), COLORS[Mark.BLINK])
	if _enemy._fuse_t > 0.0:
		_field(Vector2.ZERO, EnemyAttackPattern.FUSE_RADIUS, 1.0 - _enemy._fuse_t / EnemyAttackPattern.FUSE_TIME, Mark.SPORE)
	if not _sees_body: return
	if _enemy._shell_heal_t > 0.0 or (_enemy.kind == "boss_warden" and not _enemy._active_boss_nodes.is_empty()):
		_draw_links()
	if _enemy._telegraph_t > 0.0 and not _enemy._blink_pending:
		var progress := 1.0 - _enemy._telegraph_t / _enemy._windup_total
		if _enemy.kind in EnemyAttackPattern.HOPPERS:
			var side := -1 if _enemy._spr.flip_h else 1
			if _enemy._fuse_t <= 0.0: _stamp(Mark.LEAP, Vector2(side * 12, -3), progress, 0, side)
		else:
			_draw_paths(progress)
	elif _enemy._bat_windup > 0.0:
		var dir := _enemy._bat_heading
		var progress := 1.0 - _enemy._bat_windup / EnemyAttackPattern.BAT_WINDUP
		var start := Vector2(0, _enemy._rest_y)
		_trace(start, dir * 155.0, 0.0, 0.36, progress, progress > 0.52)
	elif _enemy._strike_pose > 0.14 and _enemy.kind not in EnemyAttackPattern.HOPPERS:
		_draw_muzzle(0.75, 8.0)


func _draw_paths(progress: float) -> void:
	var horizon := 0.32
	match _enemy.kind:
		"sniper_skeleton": horizon = 0.55
		"mini_spider_queen", "mini_crimson_duke":
			if _enemy.boss_phase == 2: horizon = 0.62
		"mini_fungal_colossus", "goblin_bomber": horizon = 0.43
		"crimson_warlock": horizon = 0.17 # Only the launch tangent is fixed; the orb then homes.
	for vel in _enemy._shot_velocities:
		var start := EnemyAttackPattern.origin(_enemy.kind, vel)
		_trace(start, vel, EnemyAttackPattern.gravity_scale(_enemy.kind), horizon, progress, _enemy._aim_locked)
	_draw_muzzle(progress, 0.0)


func _draw_muzzle(progress: float, distance: float) -> void:
	if _enemy.kind == "lava_golem":
		for direction in [Vector2.LEFT, Vector2.RIGHT]:
			var palm := EnemyAttackPattern.origin(_enemy.kind, direction)
			_stamp(_mark, palm + direction * distance, progress, direction.angle())
	else:
		var dir := _enemy._attack_dir
		_stamp(_mark, EnemyAttackPattern.origin(_enemy.kind) + dir * distance, progress, dir.angle())


func _trace(origin: Vector2, vel: Vector2, gravity: float, horizon: float, progress: float, locked: bool) -> void:
	var tip := origin
	var count := maxi(2, ceili(vel.length() * horizon / 6.0))
	var duration := horizon * (1.0 if locked else lerpf(0.55, 1.0, progress))
	var color: Color = COLORS[_mark]
	if not locked: color = color.darkened(0.28)
	for i in range(1, count + 1):
		var t := duration * float(i) / count
		var point := origin + vel * t + Vector2.DOWN * (0.5 * EnemyAttackPattern.GRAVITY * gravity * t * t)
		if not EnemyAttackPattern.clear_segment(_enemy.tile_world, to_global(tip), to_global(point)): break
		var dash := (i % 3 != 0) if locked else (i % 4 == 1)
		if dash:
			_stroke(tip, point, color)
		tip = point
	if locked and tip.distance_squared_to(origin) > 100:
		var n := (vel + Vector2.DOWN * EnemyAttackPattern.GRAVITY * gravity * duration).normalized()
		_stroke(tip - n * 5 + n.orthogonal() * 3, tip, color.lightened(0.24))


func _field(at: Vector2, radius: float, progress: float, mark: Mark) -> void:
	var color: Color = COLORS[mark]
	var t := clampf(progress, 0.0, 1.0)
	if mark == Mark.STORM:
		draw_circle(at.round(), radius, Color(color, 0.06 + 0.15 * t * t))
		var inner := maxf(2.0, (1.0 - t) * radius)
		draw_arc(at.round(), inner, 0, TAU, 24, Color(color, 0.65), 2.0)
	for i in 12:
		var angle := TAU * i / 12.0
		var span := lerpf(0.24, 0.47, t)
		draw_arc(at, radius, angle, angle + span, 4, DARK, 4.0)
		draw_arc(at, radius, angle, angle + span, 4, color, 2.0)
	for i in 4:
		var n := Vector2.from_angle(i * PI / 2.0)
		var edge := at + n * radius
		_stroke(edge - n.orthogonal() * 3, edge + n.orthogonal() * 3, color.lightened(0.2))
		var moving := at + n * lerpf(radius * 0.45, radius - 3.0, t)
		_stroke(moving - n * 3, moving, color)


func _draw_links() -> void:
	var shell := _enemy.kind == "mini_fungal_colossus"
	var mark := Mark.SPORE if shell else Mark.BLINK
	var body := Vector2(0, _enemy._rest_y)
	for node in _enemy._active_boss_nodes:
		if not is_instance_valid(node) or node.is_queued_for_deletion(): continue
		var source := to_local((node as Node2D).global_position) + Vector2(0, -16)
		var near := body + (source - body).limit_length(160.0)
		var time := -_enemy._shell_heal_t if shell else _enemy._anim_t * 0.15
		for i in 3:
			var u := fposmod(time * 0.85 + i / 3.0, 1.0)
			var point := near.lerp(body, u) + Vector2(0, -sin(PI * u) * 5.0)
			if EnemyAttackPattern.clear_segment(_enemy.tile_world, _enemy.global_position + body, to_global(point)):
				_stroke(point, point + near.direction_to(body) * 3.0, COLORS[mark])


func _stamp(mark: Mark, at: Vector2, progress: float, angle: float, side := 1) -> void:
	var key := clampi(int(progress * 4), 0, 3)
	draw_set_transform(at.round(), angle, Vector2(side, 1))
	draw_texture_rect_region(ATLAS, Rect2(-CELL * 0.5, CELL), Rect2(Vector2(key, mark) * CELL, CELL))
	draw_set_transform(Vector2.ZERO)


func _stroke(a: Vector2, b: Vector2, color: Color) -> void:
	if a.round() == b.round(): return
	draw_line(a.round(), b.round(), DARK, 4.0)
	draw_line(a.round(), b.round(), color, 2.0)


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
	if _age >= 0.22: queue_free()
	else: queue_redraw()


func _draw_impact() -> void:
	var u := _age / 0.22
	if _storm:
		if u < 0.65:
			var bolt := PackedVector2Array([Vector2(-6,-94),Vector2(6,-72),Vector2(-4,-53),Vector2(4,-36),Vector2(-3,-18),Vector2.ZERO])
			draw_polyline(bolt, DARK, 6)
			draw_polyline(bolt, Color("#ffe8b7"), 3)
			_stroke(Vector2(-4,-53), Vector2(-17,-65), COLORS[Mark.STORM])
		for s in [-1,1]:
			var edge := Vector2(s * EnemyAttackPattern.LIGHTNING_RADIUS * u, -1)
			_stroke(edge, edge + Vector2(-s*7, -3), COLORS[Mark.STORM])
	else:
		for i in 12:
			var n := Vector2.from_angle(i * TAU / 12.0)
			var at := n * lerpf(8.0, EnemyAttackPattern.FUSE_RADIUS, u)
			at.y -= sin(u * PI) * (4.0 + i % 3)
			_stamp(Mark.SPORE, at, 1.0-u, n.angle())
