extends Node2D
const BURST := preload("res://scripts/combat/arena_burst.gd")
## A short sequence of arena-wide strikes. Every wave publishes its own safe space.

enum Pattern { CURTAIN, FLOOR, CANOPY, BLOOM, BLADE, JUDGMENT }
const ART := preload("res://scripts/combat/arena_spell_art.gd")
const WARNING := preload("res://scripts/combat/arena_warning.gd")
const PROFILES := {
	"mini_spider_queen": {
		"color": Color("#cc9cf8"), "name": "蛛后 · 封巢", "strike": WeaponVfx.Strike.WEB,
		"damage": 28, "spacing": 27, "waves": [Pattern.CURTAIN, Pattern.FLOOR, Pattern.CURTAIN],
	},
	"mini_fungal_colossus": {
		"color": Color("#cce998"), "name": "巨像 · 孢潮", "strike": WeaponVfx.Strike.SPORE,
		"damage": 34, "spacing": 28, "waves": [Pattern.BLOOM, Pattern.FLOOR, Pattern.BLOOM],
	},
	"mini_crimson_duke": {
		"color": Color("#ff8ba2"), "name": "大公爵 · 血月处刑", "strike": WeaponVfx.Strike.ROSE,
		"damage": 41, "spacing": 31, "waves": [Pattern.BLADE, Pattern.CANOPY, Pattern.BLADE, Pattern.BLADE],
	},
	"boss_warden": {
		"color": Color("#afdeff"), "name": "守坛骑士 · 封渊天罚", "strike": WeaponVfx.Strike.STORM,
		"damage": 45, "spacing": 32, "waves": [Pattern.CURTAIN, Pattern.JUDGMENT, Pattern.JUDGMENT, Pattern.CURTAIN],
	},
}
const RELEASE_TIME := 0.24
const WARNING_TIME := 0.90
const FIRST_WARNING := 1.05
const FINISH_RECOVERY := 1.40

var caster: CaveEnemy
var pattern := Pattern.CURTAIN
var warning_left := 0.0
var hazards: Array[Rect2] = []
var safe_columns: Array[Rect2] = []
var _room: Rect2
var _color: Color
var _name: String
var _strike: int
var _damage: int
var _spacing: int
var _sequence: Array
var _wave := -1
var _release_left := 0.0
var _floor_top := 0.0
var _blade_axis := PackedVector2Array()
var _blade_width := 0.0


func start(source: CaveEnemy, hunter: PlayerSide) -> void:
	caster = source
	var room := source.arena_bounds
	_room = Rect2(room.position - Vector2(16, 1), room.size + Vector2(32, 1))
	var profile: Dictionary = PROFILES[caster.kind]
	_color = profile.color
	_name = profile.name
	_strike = profile.strike
	_damage = roundi(profile.damage * caster._arena_damage)
	_spacing = profile.spacing
	_sequence = profile.waves
	z_index = 17
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	source.get_parent().add_child(self)
	add_to_group("arena_boss_assault")
	_arm_wave(hunter)


func _arm_wave(hunter: PlayerSide) -> void:
	_wave += 1
	pattern = _sequence[_wave]
	warning_left = FIRST_WARNING if _wave == 0 else WARNING_TIME
	hazards.clear()
	safe_columns.clear()
	_blade_axis.clear()
	_floor_top = _room.end.y - (56.0 if caster.kind == "mini_fungal_colossus" else 52.0)
	match pattern:
		Pattern.CURTAIN:
			var step := 202.0
			var shift := 52.0 if _wave % 2 == 0 else -51.0
			var safe_width := 88.0 if caster.kind == "mini_spider_queen" else 78.0
			var edge := _room.position.x
			var pivot := hunter.global_position.x if hunter != null else _room.get_center().x
			var grid := fposmod(pivot + shift - edge, step)
			if grid < safe_width * 0.5: grid += step
			if grid > step - safe_width * 0.5: grid -= step
			var centers := _room.position.x + grid
			while centers <= _room.end.x + safe_width * 0.5:
				var start := clampf(centers - safe_width * 0.5, _room.position.x, _room.end.x)
				var finish_at := clampf(centers + safe_width * 0.5, _room.position.x, _room.end.x)
				if start > edge: hazards.append(Rect2(edge, _room.position.y, start - edge, _room.size.y))
				if finish_at > start:
					safe_columns.append(Rect2(start, _room.position.y, finish_at - start, _room.size.y))
				edge = finish_at
				centers += step
			if edge < _room.end.x: hazards.append(Rect2(edge, _room.position.y, _room.end.x - edge, _room.size.y))
			_clip_curtains_at_platforms()
		Pattern.FLOOR:
			hazards.append(Rect2(_room.position.x, _floor_top, _room.size.x, _room.end.y - _floor_top + 3.0))
		Pattern.CANOPY:
			var bottom := _room.end.y - 42.0
			hazards.append(Rect2(_room.position, Vector2(_room.size.x, bottom - _room.position.y)))
		Pattern.BLOOM:
			_mark_spore_pockets(hunter)
		Pattern.BLADE:
			_mark_blade_path(hunter)
		Pattern.JUDGMENT:
			_mark_lightning_pillars(hunter)
	AudioManager.play_sfx_at("sfx_storm_warning" if caster.kind == "boss_warden" else "sfx_arcane",
		caster.global_position, -4.0, 0.04)
	Fx.camera_shake(get_tree(), 2.4, 0.20)
	queue_redraw()


func _clip_curtains_at_platforms() -> void:
	var exposed: Array[Rect2] = []
	for area in hazards:
		var x := area.position.x
		while x < area.end.x:
			var next_x := minf(float((floori(x / TileWorld.TILE_SIZE) + 1) * TileWorld.TILE_SIZE), area.end.x)
			var ray := Vector2((x + next_x) * 0.5, area.position.y)
			var contact := caster.tile_world.arena_platform_contact(ray, Vector2(ray.x, area.end.y))
			var bottom := area.end.y if contact == Vector2.INF else contact.y
			if not exposed.is_empty() and is_equal_approx(exposed[-1].end.x, x) and is_equal_approx(exposed[-1].end.y, bottom):
				exposed[-1].size.x += next_x - x
			else:
				exposed.append(Rect2(x, area.position.y, next_x - x, bottom - area.position.y))
			x = next_x
	hazards = exposed


func _mark_spore_pockets(hunter: PlayerSide) -> void:
	var stride := 132.0
	var half := 38.0
	var pivot := hunter.global_position.x if hunter != null else _room.get_center().x
	var x := _room.position.x + fposmod(pivot - _room.position.x + (30.0 if _wave > 0 else 0.0), stride)
	while x < _room.end.x:
		hazards.append(Rect2(x - half, _room.end.y - 82, half * 2.0, 102))
		x += stride


func _mark_blade_path(hunter: PlayerSide) -> void:
	var pivot := hunter.global_position.x if hunter != null else _room.get_center().x
	var slope := -0.36 if _wave % 2 == 0 else 0.36
	if _wave == 3: slope = 0.29
	_blade_width = 32.0 if _wave < 3 else 40.0
	var player_level := _room.end.y - 23.0
	var above := pivot + (_room.position.y + _blade_width * 0.5 - player_level) / slope
	var below := pivot + (_room.end.y - _blade_width * 0.5 - player_level) / slope
	var left := maxf(_room.position.x, minf(above, below))
	var right := minf(_room.end.x, maxf(above, below))
	if right > left:
		_blade_axis.append(Vector2(left, player_level + (left - pivot) * slope))
		_blade_axis.append(Vector2(right, player_level + (right - pivot) * slope))


func _mark_lightning_pillars(hunter: PlayerSide) -> void:
	var pivot := hunter.global_position.x if hunter != null else _room.get_center().x
	var stride := 154.0
	var width := 58.0 if _wave == 1 else 72.0
	var x := _room.position.x + fposmod(pivot - _room.position.x + (0.0 if _wave == 1 else 40.0), stride)
	while x < _room.end.x:
		hazards.append(Rect2(x - width * 0.5, _room.position.y, width, _room.size.y))
		x += stride


func release_progress() -> float:
	return 1.0 - clampf(_release_left / RELEASE_TIME, 0.0, 1.0) if warning_left == 0.0 else -1.0


func threatens(feet: Vector2) -> bool:
	var body := feet - Vector2(0, 13)
	if pattern == Pattern.BLADE:
		if _blade_axis.size() != 2: return false
		var axis := _blade_axis[1] - _blade_axis[0]
		var direction := axis.normalized()
		var offset := body - _blade_axis[0]
		var along := offset.dot(direction)
		return along >= 0.0 and along < axis.length() and absf(offset.cross(direction)) < _blade_width * 0.5
	for area in hazards:
		if pattern == Pattern.BLOOM:
			var axis := (body - area.get_center()) / (area.size * 0.5)
			if axis.length_squared() < 1.0: return true
		elif area.has_point(body): return true
	return false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster) or caster.hp <= 0:
		queue_free()
		return
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	if warning_left > 0.0:
		warning_left = maxf(0.0, warning_left - delta)
		if warning_left == 0.0:
			_release_left = RELEASE_TIME
			_release_wave(hunter)
	elif _release_left > 0.0:
		_release_left -= delta
		if _release_left <= 0.0:
			if _wave + 1 == _sequence.size():
				caster.end_arena_assault(FINISH_RECOVERY)
				queue_free()
				return
			_arm_wave(hunter)
	queue_redraw()


func _release_wave(hunter: PlayerSide) -> void:
	var final := _wave == _sequence.size() - 1
	var hit := false
	if is_instance_valid(hunter) and threatens(hunter.global_position):
		var impulse := Vector2(signf(hunter.global_position.x - caster.global_position.x) * 145.0, -145.0)
		hit = hunter.take_ballistic_damage(_damage, _damage * 0.34, caster.attack_pen, impulse, _name, null,
			PlayerSide.Impact.NORMAL, Vector2.UP, _strike,0.0,false,caster.combat_rank())
		if hit:
			if pattern == Pattern.BLOOM:
				GameState.poison_time = maxf(GameState.poison_time, 6.0)
			elif pattern == Pattern.BLADE:
				caster.restore_arena_health(roundi(caster.max_hp * 0.04))
	var stop := (0.108 if final else 0.075) if hit else (0.064 if final else 0.042)
	caster._hit_recoil = (4.5 if final else 3.0) * (1 if _wave % 2 == 0 else -1)
	CombatFeedback.apply_local_hitstop(caster, [hunter] if hit else [], stop)
	var axis := Vector2.UP if pattern in [Pattern.FLOOR, Pattern.BLOOM] else Vector2.DOWN
	if pattern == Pattern.BLADE: axis = Vector2(0.9, -0.30 if _wave % 2 == 0 else 0.30)
	Fx.directional_shake(get_tree(), axis, (10.2 if final else 7.2) + (1.8 if hit else 0.0), 0.22)
	Fx.camera_punch_zoom(get_tree(), 1.026 if final else 1.013, 0.18)
	var audio := "sfx_storm_strike" if caster.kind == "boss_warden" else "sfx_explosion"
	AudioManager.play_sfx(audio, -5.0 if final else -7.0, 0.035)
	if caster.kind == "mini_spider_queen" and pattern == Pattern.FLOOR:
		for x in range(roundi(_room.position.x) + 60, roundi(_room.end.x), 150):
			caster._leave_pounce_web(Vector2(x, _room.end.y))
	# Rain bolts and the instantaneous strike both stop at the first brick platform.
	if pattern == Pattern.CURTAIN:
		var flight := Projectile.Flight.RUNE
		match caster.kind:
			"mini_spider_queen": flight = Projectile.Flight.WEB
			"mini_fungal_colossus": flight = Projectile.Flight.SPORE
			"mini_crimson_duke": flight = Projectile.Flight.CRESCENT
		for area in hazards:
			for x in range(roundi(area.position.x) + 8, roundi(area.end.x) - 6, _spacing):
				var offset := (x / 3) % 32
				var tip := Vector2(x, _room.position.y + 8 + offset)
				var tile := caster.tile_world.world_to_tile(tip)
				while caster.tile_world.is_solid(tile.x, tile.y) and tip.y < _room.end.y - 48:
					tip.y += TileWorld.TILE_SIZE
					tile.y += 1
				if caster.tile_world.is_solid(tile.x, tile.y) or tip.y >= area.end.y: continue
				var shot := Projectile.spawn(get_parent(), caster.tile_world, tip,
					Vector2(0, 265 + offset * 2), roundi(_damage * 0.46), 60.0, _color, false, 0, 0, false,
					maxi(1, caster.attack_pen - 1), 5.0, 0.0)
				shot.flight = flight
				shot.strike = _strike
				shot.hit_cause = _name
				shot.blocked_by_arena_platform = true
				shot.mark_arena_shot(caster)


func _draw() -> void:
	if not is_instance_valid(caster): return
	if warning_left > 0.0:
		var pulse := WARNING.intensity(warning_left)
		if pulse <= 0.0: return
		if pattern == Pattern.BLADE:
			if _blade_axis.size() == 2:
				WARNING.band(self, _blade_axis[0], _blade_axis[1], _blade_width, pulse)
			return
		for area in hazards:
			if pattern == Pattern.BLOOM:
				WARNING.oval(self, area.get_center(), area.size * 0.5, pulse)
			else:
				WARNING.area(self, area, pulse)
		return
	var energy := clampf(_release_left / RELEASE_TIME, 0.0, 1.0)
	if pattern == Pattern.BLADE:
		_draw_blade(energy)
		if _blade_axis.size()==2: BURST.cut(self,_blade_axis[0],_blade_axis[1],_blade_width,energy)
		return
	for area in hazards:
		_draw_release(area, energy)
		BURST.impact(self,caster.kind,area,energy)


func _draw_blade(energy: float) -> void:
	if _blade_axis.size() != 2: return
	var start := _blade_axis[0]
	var finish := _blade_axis[1]
	var axis := finish - start
	var length := axis.length()
	var direction := axis / length
	var spacing := 70.0
	var shift := minf(length, spacing) * 0.5
	while shift < length:
		var width := minf(spacing, minf(shift, length - shift) * 2.0)
		var size := Vector2(width, _blade_width)
		var center := start + direction * shift
		ART.paint(self, caster.kind, 2 if _wave < 3 else 3, Rect2(center - size * 0.5, size),
			energy, _wave == 0, direction.angle())
		shift += spacing


func _draw_bloom_zone(area: Rect2, ink: Color, fill: float, edge: float) -> void:
	var outline := PackedVector2Array()
	for i in 24:
		outline.append(area.get_center() + Vector2.from_angle(i * TAU / 24.0) * area.size * 0.5)
	draw_colored_polygon(outline, Color(ink, fill))
	outline.append(outline[0])
	draw_polyline(outline, Color(ink, edge), 2.0)


func _draw_release(area: Rect2, energy: float) -> void:
	if energy <= 0.0: return
	match pattern:
		Pattern.BLOOM:
			_draw_bloom_zone(area, _color, 0.16 * energy, 0.74 * energy)
			ART.paint(self, caster.kind, 3 if _wave == 2 else 2, area, energy)
		Pattern.CURTAIN, Pattern.JUDGMENT:
			draw_rect(area, Color(_color, energy * 0.18))
			ART.paint(self, caster.kind, 2, area, energy, _wave % 2 == 1)
			if caster.kind == "boss_warden":
				var foot_height := minf(46.0, area.size.y)
				var foot := Rect2(area.position.x, area.end.y - foot_height, area.size.x, foot_height)
				ART.paint(self, caster.kind, 3, foot, energy * 0.82)
		Pattern.FLOOR, Pattern.CANOPY:
			draw_rect(area, Color(_color, energy * 0.13))
			var height := minf(54.0, area.size.y)
			var y := area.position.y if pattern == Pattern.FLOOR else area.end.y - height
			for x in range(roundi(area.position.x), roundi(area.end.x), 88):
				var bank := Rect2(x, y, minf(88.0, area.end.x - x), height)
				ART.paint(self, caster.kind, 3 if caster.kind == "mini_spider_queen" else 2, bank, energy, x % 3 == 0)
