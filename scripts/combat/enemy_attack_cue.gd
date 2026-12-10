class_name EnemyAttackCue
extends Node2D
## Small emissive details sit above the RGB darkness. The creature itself retains its mine lighting.

enum Mark { SIGHT, SILK, SPORE, EMBER, KNIFE, CRESCENT, BLINK, STORM, RIVET, ORB, LEAP, HILT }
enum Flourish { WEB, GILLS, ROSE, OATH, WING, POUNCE, STRING, BONE, EMBER, SHADOW, IRON, ORB, BOMB, GEL, JAW }
const ATLAS := preload("res://assets/vfx/enemy_cast_marks.png")
const FLOURISH_SHEET := preload("res://assets/vfx/enemy_flourish.png")
const MATTER := preload("res://assets/vfx/enemy_matter.png")
const MATTER_CELL := Vector2(40,40)
const FLOURISH_CELL := Vector2(96,96)
const BLINK_SEAM := Flourish.JAW + 1
const MEND_MARK := BLINK_SEAM + 1
const GLINT := preload("res://scripts/effects/enemy_attack_glint.gdshader")
const CELL := Vector2(30, 30)
const DARK := Color("#322935")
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
# Detached burst instances use the same field outline as the warning.
var _burst := false
var _age := 0.0
var _storm := false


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
	if _flourish in TELL_RIMS:
		mat.set_shader_parameter("contour", 0.68)
		if _enemy.tile_world != null and _enemy.tile_world.use_terraria_lighting and DisplayServer.get_name() != "headless":
			material = _enemy.tile_world.terrain_effect_material(false)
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
		_draw_matter(Flourish.OATH, target - Vector2(0, height + 9.0), PI/2, progress, 1.0 + 0.3 * progress)
	if _enemy._blink_pending:
		var entry := to_local(_enemy._blink_destination)
		var progress := 1.0 - (_enemy._telegraph_t - EnemyAttackPattern.BLINK_STRIKE) / EnemyAttackPattern.BLINK_TRAVEL
		if _enemy.kind == "shadow_assassin":
			var eyes := _enemy._observer.global_position + Vector2(0,-16)
			if EnemyAttackPattern.clear_segment(_enemy.tile_world, eyes, _enemy._blink_destination + Vector2(0,-12)):
				var side := -1.0 if eyes.x < _enemy._blink_destination.x else 1.0
				_flourish_at(BLINK_SEAM,clampi(int(progress*4),0,3),entry,0,Vector2(side,1))
		else:
			_stamp(Mark.BLINK, entry - Vector2(0, 18), progress, 0.0)
			var gap := lerpf(16, 6, clampf(progress, 0, 1))
			for side in [-1, 1]:
				var foot := entry + Vector2(side * gap, -2)
				_stroke(foot, foot + Vector2(side * 6, -5), COLORS[Mark.BLINK])
	if _enemy._fuse_t > 0.0:
		var fuse := 1.0 - _enemy._fuse_t / EnemyAttackPattern.FUSE_TIME
		_field(Vector2.ZERO, EnemyAttackPattern.FUSE_RADIUS, fuse, Mark.SPORE)
		if _sees_body:
			for side in [-1,1]:
				_draw_matter(Flourish.GILLS, Vector2(side*(6.0+3.0*fuse),-8.0-4.0*fuse), 0, fuse, 0.42+fuse*0.36)
	if not _sees_body: return
	if _enemy._shell_heal_t > 0.0 or (_enemy.kind == "boss_warden" and not _enemy._active_boss_nodes.is_empty()):
		_draw_links()
	if _enemy._telegraph_t > 0.0 and not _enemy._blink_pending:
		var progress := 1.0 - _enemy._telegraph_t / _enemy._windup_total
		if _enemy.kind in EnemyAttackPattern.HOPPERS:
			var side := -1 if _enemy._spr.flip_h else 1
			if _flourish == Flourish.GEL:
				_paint_flourish(clampi(int(progress*4),0,3))
			elif _enemy._fuse_t <= 0.0:
				var row := Flourish.GILLS if _enemy.kind == "spore_bomber" else _flourish
				_draw_matter(row, Vector2(side * 10, -4), 0, progress, 0.55 + 0.23 * progress)
		else:
			_draw_paths(progress)
	elif _enemy._bat_windup > 0.0:
		var dir := _enemy._bat_heading
		var progress := 1.0 - _enemy._bat_windup / EnemyAttackPattern.BAT_WINDUP
		var start := Vector2(0, _enemy._rest_y)
		_trace(start, dir * 155.0, 0.0, 0.36, progress, progress > 0.52)
		_paint_flourish(clampi(int(progress*4),0,3))
	elif _enemy._bat_dive > 0.0:
		_paint_flourish(4 + clampi(int((1.0-_enemy._bat_dive/0.38)*6),0,5))
	elif _enemy._strike_pose > 0.0:
		_paint_flourish(4 + clampi(int((1.0-_enemy._strike_pose/CaveEnemy.STRIKE_TIME)*6),0,5))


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


func _draw_matter(row: Flourish, at: Vector2, angle: float, progress: float, size_factor: float, opacity := 1.0) -> void:
	var frame := clampi(int(progress * 4.0), 0, 3)
	draw_set_transform(at.round(), angle, Vector2.ONE * size_factor)
	draw_texture_rect_region(MATTER, Rect2(-MATTER_CELL * 0.5, MATTER_CELL),
		Rect2(Vector2(frame, row) * MATTER_CELL, MATTER_CELL), Color(1, 1, 1, opacity))
	draw_set_transform(Vector2.ZERO)


func _flourish_at(row: int, key: int, at: Vector2, angle: float, size_factor: Vector2) -> void:
	draw_set_transform(at.round(), angle, size_factor)
	draw_texture_rect_region(FLOURISH_SHEET, Rect2(-FLOURISH_CELL*0.5,FLOURISH_CELL),
		Rect2(Vector2(key,row)*FLOURISH_CELL,FLOURISH_CELL))
	draw_set_transform(Vector2.ZERO)


func _draw_paths(progress: float) -> void:
	if _flourish in [Flourish.SHADOW, Flourish.IRON, Flourish.ORB]:
		_paint_flourish(clampi(int(progress*4),0,3))
		if _flourish == Flourish.ORB and is_instance_valid(_enemy._heal_target):
			_draw_mending(progress, _enemy._heal_target)
		return
	var horizon := 0.32
	match _enemy.kind:
		"sniper_skeleton": horizon = 0.55
		"mini_spider_queen", "mini_crimson_duke":
			if _enemy.boss_phase == 2: horizon = 0.62
		"mini_fungal_colossus", "goblin_bomber": horizon = 0.43
	for vel in _enemy._shot_velocities:
		var start := _enemy.muzzle_offset(vel)
		_trace(start, vel, EnemyAttackPattern.gravity_scale(_enemy.kind), horizon, progress, _enemy._aim_locked)
	if _enemy.is_boss():
		_paint_flourish(clampi(int(progress*4.0),0,3))
	else:
		_draw_muzzle(progress)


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


func _draw_muzzle(progress: float) -> void:
	if _enemy.kind == "lava_golem":
		for direction in [Vector2.LEFT, Vector2.RIGHT]:
			var palm := EnemyAttackPattern.origin(_enemy.kind, direction)
			_draw_matter(_flourish, palm, 0, progress, lerpf(0.50, 0.90, progress))
	else:
		var dir := _enemy._attack_dir
		var start := EnemyAttackPattern.origin(_enemy.kind)
		if _enemy.kind == "sniper_skeleton":
			_stamp(_mark, start, progress, dir.angle())
		elif _enemy.kind == "cave_spider":
			var spread := lerpf(12, 6, progress)
			for side in [-1, 1]:
				var claw := start + Vector2(side * spread, 4)
				draw_polyline(PackedVector2Array([claw, claw.lerp(start, 0.42) + Vector2(0, (1.0-progress)*4), start]), COLORS[_mark], 2.0)
			_draw_matter(_flourish, start, dir.angle(), progress, 0.55 + progress*0.45)
		else:
			_draw_matter(_flourish, start, dir.angle(), progress, lerpf(0.55, 0.92, progress))


func _trace(origin: Vector2, vel: Vector2, gravity: float, horizon: float, progress: float, locked: bool) -> void:
	var tip := origin
	var count := maxi(2, ceili(vel.length() * horizon / 6.0))
	var duration := horizon * (1.0 if locked else lerpf(0.55, 1.0, progress))
	var color: Color = COLORS[_mark]
	if not locked: color = color.darkened(0.28)
	var sight := _enemy.kind == "sniper_skeleton"
	var marks := 2 if _enemy.is_boss() or not locked else 3
	var painted := 0
	for i in range(1, count + 1):
		var t := duration * float(i) / count
		var point := origin + vel * t + Vector2.DOWN * (0.5 * EnemyAttackPattern.GRAVITY * gravity * t * t)
		if not EnemyAttackPattern.clear_segment(_enemy.tile_world, to_global(tip), to_global(point)): break
		var dash := (i % 3 != 0) if locked else (i % 4 == 1)
		if sight and dash:
			_stroke(tip, point, color)
		elif not sight and i * marks >= (painted + 1) * count:
			var tangent := vel + Vector2.DOWN * EnemyAttackPattern.GRAVITY * gravity * t
			_draw_matter(_flourish, point, tangent.angle(), fposmod(progress + 0.25 * painted, 1.0),
				0.43 if locked else 0.32, 0.88 if locked else 0.62)
			painted += 1
		tip = point
	if sight and locked and tip.distance_squared_to(origin) > 100:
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
