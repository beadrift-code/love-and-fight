class_name BossArena
extends Node2D

const TILE := TileWorld.TILE_SIZE

@export var boss_kind: String
@export var title: String
@export var depth: int
@export var biome: String
@export var room_tiles := Vector2i(38, 20)
@export var wall_tile: int = TileWorld.T_DUNGEON_BRICK
@export var background_tile: int = TileWorld.BG_DUNGEON_WALL
@export var stone := Color("#433b55")
@export var trim := Color("#877396")
@export var light := Color("#dfa4ed")
@export var shelves: Array[Vector3i] = []
@export var grapple_points: Array[Vector2i] = []
@export var objective_tiles: Array[Vector2i] = []
@export var recovery := 0.7
@export var illustration: Texture2D
@export var boss_frames: Texture2D
@export var phase_two_art: Texture2D
@export var boss_size := 1.4
@export var base_hp := 330
@export var contact_damage := 25
@export var damage_scale := 1.10

var world: TileWorld
var fighters: Node2D
var props: Node2D
var boss: CaveEnemy
var cleared := false
var chests: Array[Dictionary] = []
var exits: Array[Dictionary] = []
var _bar: ProgressBar
var _posture_strip: Control
var _phase_two_bar: ProgressBar
var _opening_strip: Control
var _caption: Label
var combat_hud: CanvasLayer
var _eclipse: Node2D
var _portals: Node2D
var _artwork: Node2D
var _time := 0.0
var _arrival := -1.0
var _summon_at := Vector2.ZERO


func _ready() -> void:
	if world != null: return
	_build_surround()
	world = TileWorld.new()
	add_child(world)
	world.setup_world(room_tiles.x, room_tiles.y, false, true, true)
	world.ambient_light_floor = Color(0.57, 0.58, 0.64)
	for y in room_tiles.y:
		for x in room_tiles.x:
			world.set_bg(x, y, background_tile)
			if x < 2 or x >= room_tiles.x - 2 or y <= 1 or y >= floor_row():
				world.set_tile(x, y, wall_tile)
	for shelf in shelves:
		for x in range(shelf.x, shelf.x + shelf.z):
			_set_brick_platform(Vector2i(x, floor_row() - shelf.y))
	_build_upper_platforms()
	for x in range(5, room_tiles.x - 3, 7):
		var lamp := Vector2i(x, floor_row() - 4)
		world.set_fixture_light(lamp, light.lerp(Color.WHITE, 0.42))
	world.finish_generation()

	_artwork = Node2D.new()
	_artwork.z_index = -4
	_artwork.draw.connect(_draw_room.bind(_artwork))
	add_child(_artwork)
	props = Node2D.new()
	props.z_index = 2
	add_child(props)
	fighters = Node2D.new()
	fighters.z_index = 4
	add_child(fighters)
	_portals = Node2D.new()
	_portals.z_index = 3
	_portals.draw.connect(_draw_portals)
	add_child(_portals)
	if DisplayServer.get_name() != "headless": preload("res://scripts/world/arena_air.gd").new().install(self)
	if boss_kind == "mini_crimson_duke" and DisplayServer.get_name() != "headless":
		_eclipse = preload("res://scripts/world/duke_eclipse.gd").new()
		_eclipse.install(self)
	_build_hud()


func _build_upper_platforms() -> void:
	for point in grapple_points:
		var height := clampi(point.y - 2, 4, 6)
		var row := floor_row() - height
		var half_width := 2 if point.x % 3 == 0 else 1
		for x in range(point.x - half_width, point.x + half_width + 1):
			_set_brick_platform(Vector2i(x, row))


func _set_brick_platform(cell: Vector2i) -> void:
	world.set_tile(cell.x, cell.y, TileWorld.T_BRICK_PLATFORM)
	world.grapple_anchors[cell] = true
	world.set_fixture_light(cell + Vector2i(0, 1), light.darkened(0.28))


func floor_row() -> int:
	return room_tiles.y - 3


func feet(column: float, height := 0) -> Vector2:
	return Vector2((column + 0.5) * TILE, (floor_row() - height) * TILE)


func loot_landing(at: Vector2) -> Vector2:
	var cell := world.world_to_tile(at - Vector2(0, 1))
	for y in range(maxi(2, cell.y), floor_row()):
		if world.is_platform(cell.x, y):
			return Vector2(at.x, y * TILE)
	return Vector2(at.x, floor_row() * TILE)


func start() -> void:
	boss = CaveEnemy.spawn(fighters, world, feet(room_tiles.x * 0.5 + 4), boss_kind, depth, {
		"size":boss_size, "hp":base_hp, "contact":contact_damage, "damage":damage_scale,
		"texture":boss_frames, "accent":light, "phase_two_texture":phase_two_art,
	})
	_summon_at = boss.position
	_arrival = _time
	boss.arena_recovery = recovery
	boss.arena_bounds = Rect2(3 * TILE, 2 * TILE, (room_tiles.x - 6) * TILE, (floor_row() - 2) * TILE)
	for spot in objective_tiles:
		boss.arena_objectives.append(feet(spot.x, spot.y))


func _build_surround() -> void:
	var backdrop := CanvasLayer.new()
	backdrop.layer = -8
	add_child(backdrop)
	var field := ColorRect.new()
	field.color = stone.darkened(0.84)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_hud() -> void:
	combat_hud = CanvasLayer.new()
	combat_hud.layer = 11
	add_child(combat_hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(174, 7)
	panel.custom_minimum_size.x = 208
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", InventorySkin.flat(Color("#16111df0"), trim.lerp(InventorySkin.GILT, 0.35), 8, 5))
	panel.draw.connect(func():
		var area := Rect2(Vector2.ZERO, panel.size)
		var gilt := trim.lerp(InventorySkin.GILT, 0.52)
		InventorySkin.step_frame(panel, area.grow(-2), gilt)
		# Ornate top center diamond & subtle themed crest highlight
		var cx := floorf(area.size.x * 0.5)
		panel.draw_line(Vector2(14, 2), Vector2(area.size.x - 14, 2), Color(light, 0.38), 1.0)
		panel.draw_colored_polygon(PackedVector2Array([
			Vector2(cx, 0), Vector2(cx + 3, 3), Vector2(cx, 6), Vector2(cx - 3, 3)
		]), light.lerp(Color.WHITE, 0.35))
	)
	combat_hud.add_child(panel)
	var column := InventorySkin.column(panel, 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption = InventorySkin.label(column, title, light.lightened(0.58))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_constant_override("outline_size", 2)
	_caption.add_theme_color_override("font_outline_color", Color("#0d0912"))
	_bar = _create_bar(column, light)
	_posture_strip = Control.new()
	_posture_strip.custom_minimum_size = Vector2(192, 4)
	_posture_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_posture_strip.hide()
	_posture_strip.draw.connect(_draw_posture)
	column.add_child(_posture_strip)
	if phase_two_art != null:
		_phase_two_bar = _create_bar(column, Color("#e3df8d") if boss_kind == "mini_fungal_colossus" else light.lightened(0.26))
		_phase_two_bar.hide()
		_opening_strip = Control.new()
		_opening_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_phase_two_bar.add_child(_opening_strip)
		_opening_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_opening_strip.offset_top = 2
		_opening_strip.offset_bottom = 6
		_opening_strip.draw.connect(_draw_opening)


func _draw_posture() -> void:
	if not is_instance_valid(boss) or boss.duelist == null or not boss.duelist.is_active_duelist(): return
	var ratio: float = clampf(boss.duelist.posture_ratio(), 0.0, 1.0)
	var w := _posture_strip.size.x
	var h := _posture_strip.size.y
	_posture_strip.draw_rect(Rect2(0, 0, w, h), Color("#0d0912"))
	_posture_strip.draw_rect(Rect2(0, 0, w, h), trim.darkened(0.35), false, 1.0)
	if ratio > 0.005:
		var half := w * 0.5
		var fill_w := ceilf(ratio * half)
		var col := Color("#ff6859") if boss.duelist.is_staggered() or ratio > 0.78 else Color("#f2c86b")
		_posture_strip.draw_rect(Rect2(half - fill_w, 1, fill_w * 2.0, h - 2.0), col)
		_posture_strip.draw_rect(Rect2(half - fill_w, 1, fill_w * 2.0, 1.0), col.lightened(0.42))


func _draw_opening() -> void:
	if not is_instance_valid(boss) or not is_instance_valid(boss.arena_form): return
	var ratio: float = boss.arena_form.opening_fraction()
	if ratio <= 0: return
	# Two bright ends meet at the center when the exposed core closes.
	var half := floorf(_opening_strip.size.x / 2)
	var reach := ceilf(ratio * half)
	_opening_strip.draw_rect(Rect2(half - reach, 0, reach * 2, 2), CombatMarks.GOLD)
	for x in [half - reach, half + reach - 1]:
		_opening_strip.draw_rect(Rect2(x, 0, 1, 3), CombatMarks.PAPER)


func _create_bar(column: VBoxContainer, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(192, 8)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := InventorySkin.flat(tint.darkened(0.18), tint.lightened(0.28), 0, 0)
	fill.border_width_bottom = 1
	fill.border_width_top = 1
	fill.border_color = tint.lightened(0.42)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", InventorySkin.flat(Color("#0e0a14"), trim.darkened(0.22), 0, 0))
	bar.draw.connect(func():
		# Specular top bevel + subtle quarter-mark ticks for boss phase readability
		var w := bar.size.x
		var h := bar.size.y
		bar.draw_line(Vector2(1, 1), Vector2(w - 1, 1), Color(1, 1, 1, 0.14), 1.0)
		for q: float in [0.25, 0.5, 0.75]:
			var tx := floorf(w * q)
			bar.draw_line(Vector2(tx, 1), Vector2(tx, h - 1), Color(0.06, 0.04, 0.09, 0.45), 1.0)
	)
	column.add_child(bar)
	return bar


# Follow the rendered body, including airborne forms. Keep the floor markings readable.
func light_actor() -> void:
	var lamps := {}
	if is_instance_valid(boss) and boss.hp > 0:
		if boss.duelist != null and boss.duelist.is_active_duelist():
			var center := boss.global_position + Vector2(0, -24)
			var tint := light.lerp(Color.WHITE, 0.62)
			if boss.duelist.is_staggered():
				tint = tint.lerp(Color("#fff0bb"), 0.74)
			for offset: Vector2 in [Vector2(-14, -10), Vector2(14, -10), Vector2(0, 10)]:
				lamps[world.world_to_tile(center + offset)] = tint
			world.set_actor_lights(lamps)
			return
		var body := boss._spr
		if is_instance_valid(boss.arena_form):
			body = boss.arena_form._tower if boss_kind == "mini_fungal_colossus" else boss.arena_form._sprite
		if body.is_visible_in_tree() and body.modulate.a > 0.5:
			var rect := body.get_rect()
			var tint := light.lerp(Color.WHITE,0.62)
			# Three discrete states keep stable lightmap frames between cues.
			if is_instance_valid(boss.arena_form) and boss.arena_form.opening_left()>0.0:
				tint = tint.lerp(Color("#fff0bb"),.74)
			elif boss._telegraph_t>0:
				tint = light.lerp(Color("#ffb5a8"),.48)
			for offset in [Vector2(-0.27,-0.20),Vector2(0.27,-0.20),Vector2(0,0.24)]:
				var point := body.to_global(rect.get_center()+rect.size*offset)
				lamps[world.world_to_tile(point)] = tint
	world.set_actor_lights(lamps)


func _process(delta: float) -> void:
	_time += delta
	_portals.queue_redraw()
	if boss_kind == "mini_crimson_duke":
		var charging: bool = is_instance_valid(boss) and is_instance_valid(boss.arena_form) and boss.arena_form.beat == boss.arena_form.Beat.WINDUP
		# Reduce the red backdrop only. The player, platforms and warnings keep their contrast.
		var tint := Color(0.44,0.55,0.72) if charging else Color.WHITE
		if is_instance_valid(_eclipse):
			tint = tint.lerp(Color(.72,.76,.90),_eclipse.moon*.62)
			tint = tint.darkened(_eclipse.pulse*.77)
		_artwork.modulate = _artwork.modulate.lerp(tint,1.0-exp(-delta*23.0))
	if not is_instance_valid(boss):
		_bar.hide()
		if _posture_strip != null: _posture_strip.hide()
		if _phase_two_bar != null: _phase_two_bar.hide()
		_caption.text = title + " · " + ("已讨伐" if cleared else "")
		return
	var phase_two := _phase_two_bar != null and boss.boss_phase == 2
	var active := _phase_two_bar if phase_two else _bar
	_bar.visible = not phase_two
	if _posture_strip != null:
		_posture_strip.visible = not phase_two and boss.duelist != null and boss.duelist.is_active_duelist()
		if _posture_strip.visible: _posture_strip.queue_redraw()
	if _phase_two_bar != null: _phase_two_bar.visible = phase_two
	active.max_value = boss.max_hp
	active.value = boss.hp
	var boss_name: String = NarrativeDB.get_boss_data(boss_kind).name
	if phase_two:
		_opening_strip.visible = boss.arena_form.opening_left() > 0.0
		if _opening_strip.visible: _opening_strip.queue_redraw()
		var state: String = boss.arena_form.caption()
		_caption.text = Loc.t(boss_name) + " · " + Loc.t(state)
	elif boss.duelist != null and boss.duelist.is_active_duelist():
		_caption.text = Loc.t(boss_name) + " · " + Loc.t(boss.duelist.caption())
	else:
		_caption.text = "%s   ·   阶段 %d" % [boss_name, boss.boss_phase]


func _draw_portals() -> void:
	var age := _time - _arrival
	if _arrival >= 0 and age < 1.25 and is_instance_valid(boss):
		var t := age/1.25
		var ink := light
		ink.a = (1.0-t)*0.76
		_portals.draw_set_transform(_summon_at,0,Vector2(1,0.31))
		for radius in [36,44]:
			_portals.draw_arc(Vector2.ZERO,radius+24*t,0,TAU,48,ink,2)
		for i in 16:
			var v := Vector2.RIGHT.rotated(i*PI/8+t)
			_portals.draw_line(v*(36+24*t),v*(44+24*t),ink,1)
		_portals.draw_set_transform(Vector2.ZERO)
		for i in 28:
			var pos := _summon_at+Vector2(sin(i*71.4)*(38+14*t),-t*(32+i%6*15))
			_portals.draw_line(pos,pos+Vector2(0,5),ink,1.5)
	draw_gate(_portals, feet(4), stone, trim, light, cleared, _time)
	if cleared and boss_kind != "boss_warden":
		draw_gate(_portals, feet(room_tiles.x - 4), stone, trim, light, true, _time)


static func draw_gate(canvas: Node2D, foot: Vector2, base: Color, edge: Color, glow: Color, open: bool, time: float) -> void:
	var dark := base.darkened(0.68)
	var stone_hi := edge.lightened(0.18)
	var stone_mid := base.lerp(edge, 0.35)
	var pulse := sin(time * 2.8) * 0.5 + 0.5
	# Ground contact shadow & carved stone threshold steps
	canvas.draw_rect(Rect2(foot + Vector2(-24, -1), Vector2(48, 3)), Color(0.03, 0.02, 0.05, 0.72))
	canvas.draw_rect(Rect2(foot + Vector2(-22, -4), Vector2(44, 4)), base.darkened(0.35))
	canvas.draw_rect(Rect2(foot + Vector2(-20, -5), Vector2(40, 2)), edge)
	canvas.draw_line(foot + Vector2(-20, -5), foot + Vector2(20, -5), stone_hi, 1.0)
	# Outer sculpted gothic arch silhouette
	var outer := PackedVector2Array()
	for pt: Vector2 in [
		Vector2(-19, -4), Vector2(-19, -34), Vector2(-14, -45), Vector2(-6, -52),
		Vector2(0, -56), Vector2(6, -52), Vector2(14, -45), Vector2(19, -34), Vector2(19, -4)
	]:
		outer.append(foot + pt)
	canvas.draw_colored_polygon(outer, base.darkened(0.22))
	canvas.draw_polyline(outer, dark, 2.0)
	# Inner bevel molding
	var mid_arch := PackedVector2Array()
	for v in outer:
		mid_arch.append(foot + (v - foot) * Vector2(0.86, 0.92))
	canvas.draw_colored_polygon(mid_arch, stone_mid)
	canvas.draw_polyline(mid_arch, stone_hi, 1.0)
	# Deep recessed doorway void
	var inner := PackedVector2Array()
	for v in outer:
		inner.append(foot + (v - foot) * Vector2(0.68, 0.82))
	canvas.draw_colored_polygon(inner, Color(dark.r * 0.45, dark.g * 0.45, dark.b * 0.52, 0.96))
	# Stone voussoir joint notches on the arch frame
	for side: float in [-1.0, 1.0]:
		for y in [-14, -24, -34]:
			canvas.draw_line(foot + Vector2(side * 14, y), foot + Vector2(side * 19, y), dark, 1.0)
			canvas.draw_line(foot + Vector2(side * 14, y + 1), foot + Vector2(side * 18, y + 1), Color(stone_hi, 0.35), 1.0)
	# Interior: luminous portal veil when open, ornate iron portcullis when sealed
	if open:
		for layer in 3:
			var sc := Vector2(0.62 - layer * 0.14, 0.78 - layer * 0.08)
			var veil := PackedVector2Array()
			for v in outer:
				veil.append(foot + (v - foot) * sc)
			var a := (0.14 + layer * 0.11) * (0.78 + 0.22 * pulse)
			canvas.draw_colored_polygon(veil, Color(glow.lightened(layer * 0.18), a))
		for i in 5:
			var px := -8.0 + i * 4.0
			var rise := fmod(time * 18.0 + i * 9.7, 36.0)
			var pa := sin(rise / 36.0 * PI) * 0.72
			canvas.draw_rect(Rect2(foot + Vector2(px, -6.0 - rise), Vector2(1.5, 3.0)), Color(glow.lightened(0.55), pa))
		canvas.draw_rect(Rect2(foot + Vector2(-14, -5), Vector2(28, 2)), Color(glow.lightened(0.35), 0.55 + 0.25 * pulse))
	else:
		var bar_col := edge.darkened(0.18)
		var bar_hi := stone_hi.darkened(0.25)
		for x in [-9, -4, 0, 4, 9]:
			var h := 38.0 - absf(x) * 0.65
			canvas.draw_line(foot + Vector2(x, -5), foot + Vector2(x, -5 - h), bar_col, 2.0)
			canvas.draw_line(foot + Vector2(x - 0.5, -6), foot + Vector2(x - 0.5, -5 - h), bar_hi, 1.0)
		for y in [-14, -26]:
			canvas.draw_line(foot + Vector2(-12, y), foot + Vector2(12, y), bar_col, 2.0)
			canvas.draw_line(foot + Vector2(-12, y - 1), foot + Vector2(12, y - 1), bar_hi, 1.0)
	# Flanking mini-braziers on stone plinths
	for side: float in [-1.0, 1.0]:
		var bx := side * 21.0
		canvas.draw_rect(Rect2(foot + Vector2(bx - 2, -11), Vector2(4, 7)), base.darkened(0.3))
		canvas.draw_rect(Rect2(foot + Vector2(bx - 3, -13), Vector2(6, 2)), edge)
		var flame_c := glow.lightened(0.35) if open else Color("#ffbe6b")
		var fa := 0.85 if open else 0.55
		canvas.draw_circle(foot + Vector2(bx, -16), 5.0 + pulse * 1.5, Color(flame_c, fa * 0.22))
		canvas.draw_rect(Rect2(foot + Vector2(bx - 1.5, -17), Vector2(3, 4)), Color(flame_c, fa))
		canvas.draw_rect(Rect2(foot + Vector2(bx - 0.5, -18), Vector2(1, 2)), Color(1.0, 0.96, 0.86, fa))
	# Sculpted keystone gem at apex
	var key := foot + Vector2(0, -47)
	var gem_col := glow.lightened(0.3) if open else edge.darkened(0.1)
	if open:
		canvas.draw_circle(key, 7.0 + pulse * 2.0, Color(glow, 0.24))
	canvas.draw_colored_polygon(PackedVector2Array([key + Vector2(0, -6), key + Vector2(5, 0), key + Vector2(0, 6), key - Vector2(5, 0)]), dark)
	canvas.draw_colored_polygon(PackedVector2Array([key + Vector2(0, -4), key + Vector2(3, 0), key + Vector2(0, 4), key - Vector2(3, 0)]), gem_col)
	canvas.draw_rect(Rect2(key + Vector2(-1, -2), Vector2(1, 2)), Color(1, 1, 1, 0.65 if open else 0.25))


func _draw_room(art: Node2D) -> void:
	var floor_y := float(floor_row() * TILE)
	var interior := Rect2(Vector2(2, 2) * TILE, Vector2(room_tiles.x - 4, floor_row() - 2) * TILE)
	var art_size := illustration.get_size()
	var cover := maxf(interior.size.x / art_size.x, interior.size.y / art_size.y)
	var visible_art := interior.size / cover
	var crop := Rect2(Vector2((art_size.x - visible_art.x) * 0.5, art_size.y - visible_art.y), visible_art)
	art.draw_texture_rect_region(illustration, interior, crop)
	# Soft gothic architectural vignette so the backdrop merges cleanly into stone walls and floor
	var shadow_col := stone.darkened(0.82)
	for i in 5:
		var t := 1.0 - float(i) / 5.0
		var a := t * t * 0.44
		var h := 6.0 + i * 5.0
		art.draw_rect(Rect2(interior.position.x, floor_y - h, interior.size.x, 6.0), Color(shadow_col, a))
		art.draw_rect(Rect2(interior.position.x, interior.position.y + i * 5.0, interior.size.x, 5.0), Color(shadow_col, a * 0.85))
		art.draw_rect(Rect2(interior.position.x + i * 4.0, interior.position.y, 4.0, interior.size.y), Color(shadow_col, a * 0.75))
		art.draw_rect(Rect2(interior.end.x - (i + 1) * 4.0, interior.position.y, 4.0, interior.size.y), Color(shadow_col, a * 0.75))
	# Sculpted floor molding / dado trim along the arena ground line
	var trim_dark := stone.darkened(0.45)
	var trim_hi := trim.lightened(0.15)
	art.draw_rect(Rect2(Vector2(interior.position.x, floor_y - 5), Vector2(interior.size.x, 5)), trim_dark)
	art.draw_line(Vector2(interior.position.x, floor_y - 5), Vector2(interior.end.x, floor_y - 5), Color(trim_hi, 0.65), 1.0)
	art.draw_line(Vector2(interior.position.x, floor_y - 1), Vector2(interior.end.x, floor_y - 1), Color(light, 0.25), 1.0)
	var x_step := interior.position.x + 12.0
	while x_step < interior.end.x - 12.0:
		art.draw_rect(Rect2(Vector2(x_step, floor_y - 4), Vector2(2, 3)), Color(trim, 0.45))
		x_step += 24.0
	# Carved altar plinths beneath objective markers (totems / cores)
	for spot in objective_tiles:
		var at := feet(spot.x, spot.y)
		art.draw_rect(Rect2(at + Vector2(-24, -6), Vector2(48, 6)), trim_dark)
		art.draw_rect(Rect2(at + Vector2(-20, -8), Vector2(40, 2)), trim.darkened(0.15))
		art.draw_line(at + Vector2(-20, -8), at + Vector2(20, -8), light.lerp(Color.WHITE, 0.25), 1.0)
		art.draw_rect(Rect2(at + Vector2(-2, -6), Vector2(4, 4)), Color(light, 0.65))
