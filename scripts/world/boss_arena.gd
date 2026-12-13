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
var _phase_two_bar: ProgressBar
var _opening_strip: Control
var _caption: Label
var combat_hud: CanvasLayer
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
		if world.get_tile(lamp.x, lamp.y) == TileWorld.T_EMPTY:
			world.set_tile(lamp.x, lamp.y, TileWorld.T_LANTERN)
			world.lantern_colors[lamp] = light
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
	panel.position = Vector2(210, 9)
	panel.custom_minimum_size.x = 188
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", InventorySkin.flat(Color("#211925"), trim, 1, 4))
	combat_hud.add_child(panel)
	var column := InventorySkin.column(panel, 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption = InventorySkin.label(column, title, light.lightened(0.45))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = _create_bar(column, light)
	if phase_two_art != null:
		_phase_two_bar = _create_bar(column, Color("#e3df8d") if boss_kind == "mini_fungal_colossus" else light.lightened(0.26))
		_phase_two_bar.hide()
		_opening_strip = Control.new()
		_opening_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_phase_two_bar.add_child(_opening_strip)
		_opening_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_opening_strip.offset_top = 1
		_opening_strip.offset_bottom = 4
		_opening_strip.draw.connect(_draw_opening)


func _draw_opening() -> void:
	if not is_instance_valid(boss) or not is_instance_valid(boss.arena_form): return
	var ratio: float = boss.arena_form.opening_fraction()
	if ratio <= 0: return
	# Two bright ends meet at the center when the exposed core closes.
	var half := floorf(_opening_strip.size.x / 2)
	var reach := ceilf(ratio * half)
	_opening_strip.draw_rect(Rect2(half-reach,0,reach*2,2),CombatMarks.GOLD)
	for x in [half-reach,half+reach-1]:
		_opening_strip.draw_rect(Rect2(x,0,1,3),CombatMarks.PAPER)


func _create_bar(column: VBoxContainer, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(180, 5)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("fill", InventorySkin.flat(tint.darkened(0.28), tint, 1, 0))
	bar.add_theme_stylebox_override("background", InventorySkin.flat(Color("#1c1421"), trim.darkened(0.25), 1, 0))
	column.add_child(bar)
	return bar


# Follow the rendered body, including airborne forms. Keep the floor markings readable.
func light_actor() -> void:
	var lamps := {}
	if is_instance_valid(boss) and boss.hp > 0:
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
		_artwork.modulate = _artwork.modulate.lerp(Color(0.54,0.64,0.72) if charging else Color.WHITE,1.0-exp(-delta*14.0))
	if not is_instance_valid(boss):
		_bar.hide()
		if _phase_two_bar != null: _phase_two_bar.hide()
		_caption.text = title + " · " + ("已讨伐" if cleared else "")
		return
	var phase_two := _phase_two_bar != null and boss.boss_phase == 2
	var active := _phase_two_bar if phase_two else _bar
	_bar.visible = not phase_two
	if _phase_two_bar != null: _phase_two_bar.visible = phase_two
	active.max_value = boss.max_hp
	active.value = boss.hp
	var boss_name: String = NarrativeDB.get_boss_data(boss_kind).name
	if phase_two:
		_opening_strip.visible = boss.arena_form.opening_left() > 0.0
		if _opening_strip.visible: _opening_strip.queue_redraw()
		var state: String = boss.arena_form.caption()
		_caption.text = Loc.t(boss_name) + " · " + Loc.t(state)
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
	var arch := PackedVector2Array()
	for point: Vector2 in [Vector2(-16,0), Vector2(-16,-33), Vector2(-11,-43), Vector2(0,-51), Vector2(11,-43), Vector2(16,-33), Vector2(16,0)]:
		arch.append(foot + point)
	canvas.draw_colored_polygon(arch, base)
	canvas.draw_polyline(arch, edge, 2)
	var opening := PackedVector2Array()
	for v in arch:
		opening.append(foot + (v - foot) * Vector2(0.72, 0.86))
	canvas.draw_colored_polygon(opening, base.darkened(0.65))
	for x in [-10,-5,0,5,10]:
		var height := 34.0 - absf(x) * 0.55
		var offset := Vector2(x, 0)
		if open:
			var alpha := 0.16 + 0.16 * (sin(time * 2.6 + x) * 0.5 + 0.5)
			canvas.draw_rect(Rect2(foot + offset - Vector2(1,height), Vector2(2,height)), Color(glow, alpha))
		else:
			canvas.draw_line(foot + offset, foot + offset - Vector2(0,height), edge.darkened(0.24), 2)
	canvas.draw_rect(Rect2(foot + Vector2(-18,-3), Vector2(36,4)), edge)
	var key := foot + Vector2(0, -40)
	canvas.draw_colored_polygon(PackedVector2Array([key + Vector2(0,-5), key + Vector2(4,0), key + Vector2(0,5), key - Vector2(4,0)]), glow if open else edge)


func _draw_room(art: Node2D) -> void:
	var floor_y := float(floor_row() * TILE)
	var interior := Rect2(Vector2(2, 2) * TILE, Vector2(room_tiles.x - 4, floor_row() - 2) * TILE)
	var art_size := illustration.get_size()
	var cover := maxf(interior.size.x / art_size.x, interior.size.y / art_size.y)
	var visible_art := interior.size / cover
	var crop := Rect2(Vector2((art_size.x - visible_art.x) * 0.5, art_size.y - visible_art.y), visible_art)
	art.draw_texture_rect_region(illustration, interior, crop)
	for spot in objective_tiles:
		var at := feet(spot.x, spot.y)
		art.draw_line(at + Vector2(-23,-3), at + Vector2(23,-3), light.darkened(0.28), 2)
	art.draw_rect(Rect2(Vector2(33,floor_y-3), Vector2(interior.size.x-2,3)), trim.darkened(0.43))
