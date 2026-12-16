class_name TileWorld
extends Node2D
## 统一 16×16 横版瓦片世界：支持可破坏地形、镐力门槛、4 阶裂纹叠加、单向木平台、火把动态照明与炸药破墙。

signal topology_changed(cell: Vector2i)
signal tile_mined(tx: int, ty: int, tile_id: int, world_pos: Vector2)
signal noise_emitted(world_pos: Vector2, radius: float)

const TILE_SIZE: int = 16
const TORCH_LIGHT := Color(1.32, 0.89, 0.46)
const WORLD_ZOOM := Vector2(0.5, 0.5)
const CAVE_WALL_MATERIAL := preload("res://scripts/effects/materials/cave_background.tres")
const CORNER_SIDES := [3, 6, 12, 9]
const CORNERS := [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

enum {
	T_EMPTY = 0,
	T_GRASS = 1,
	T_DIRT = 2,
	T_STONE = 3,
	T_MOSS_COBBLE = 4,
	T_MANOR_BRICK = 5,
	T_DUNGEON_BRICK = 6,
	T_FUNGAL_ROCK = 7,
	T_ABYSS_OBSIDIAN = 8,
	T_PLATFORM = 9,
	T_BEDROCK = 10,
	T_SPIKE = 11,
	T_WOOD_BEAM = 12,
	T_ORE_COPPER = 13,
	T_ORE_IRON = 14,
	T_ORE_MITHRIL = 15,
	T_ORE_GOLD = 16,
	T_ORE_BLOODSTONE = 17,
	T_TORCH = 18,
	T_LANTERN = 19,
	T_ROPE = 20,
	T_CRACKED_FLOOR = 21,
	T_WEB = 22,
	T_BRICK_PLATFORM = 23,
}

enum {
	BG_NONE = 0,
	BG_MANOR_STONE = 1,
	BG_CRIMSON_VELVET = 2,
	BG_DARK_TIMBER = 3,
	BG_CAVE_EARTH = 4,
	BG_CAVE_ROCK = 5,
	BG_DUNGEON_WALL = 6,
	BG_ALCH_WALL = 7,
	BG_ASTRAL_WALL = 8,
}

const TILE_META: Dictionary = {
	T_GRASS: {"atlas": Vector2i(0, 0), "solid": true, "hp": 26.0, "power": 1, "drop": ""},
	T_DIRT: {"atlas": Vector2i(1, 0), "solid": true, "hp": 24.0, "power": 1, "drop": ""},
	T_STONE: {"atlas": Vector2i(2, 0), "solid": true, "hp": 42.0, "power": 1, "drop": ""},
	T_MOSS_COBBLE: {"atlas": Vector2i(3, 0), "solid": true, "hp": 52.0, "power": 1, "drop": ""},
	T_MANOR_BRICK: {"atlas": Vector2i(4, 0), "solid": true, "hp": 9999.0, "power": 9, "drop": ""},
	T_DUNGEON_BRICK: {"atlas": Vector2i(5, 0), "solid": true, "hp": 88.0, "power": 2, "drop": ""},
	T_FUNGAL_ROCK: {"atlas": Vector2i(6, 0), "solid": true, "hp": 66.0, "power": 2, "drop": "", "glow": Color(0.28, 0.78, 0.92, 0.45), "glow_r": 44.0},
	T_ABYSS_OBSIDIAN: {"atlas": Vector2i(7, 0), "solid": true, "hp": 125.0, "power": 3, "drop": ""},
	T_PLATFORM: {"atlas": Vector2i(8, 0), "solid": false, "platform": true, "hp": 16.0, "power": 1, "drop": "item_platform"},
	T_BEDROCK: {"atlas": Vector2i(9, 0), "solid": true, "hp": 99999.0, "power": 99, "drop": ""},
	T_SPIKE: {"atlas": Vector2i(10, 0), "solid": false, "spike": true, "hp": 36.0, "power": 1, "drop": ""},
	T_WOOD_BEAM: {"atlas": Vector2i(11, 0), "solid": false, "hp": 30.0, "power": 1, "drop": ""},
	T_ORE_COPPER: {"atlas": Vector2i(0, 1), "solid": true, "hp": 48.0, "power": 1, "drop": "ore_copper"},
	T_ORE_IRON: {"atlas": Vector2i(1, 1), "solid": true, "hp": 60.0, "power": 1, "drop": "ore_iron"},
	T_ORE_MITHRIL: {"atlas": Vector2i(2, 1), "solid": true, "hp": 92.0, "power": 2, "drop": "ore_mithril", "glow": Color(0.35, 0.85, 0.95, 0.55), "glow_r": 48.0},
	T_ORE_GOLD: {"atlas": Vector2i(3, 1), "solid": true, "hp": 85.0, "power": 2, "drop": "ore_gold"},
	T_ORE_BLOODSTONE: {"atlas": Vector2i(4, 1), "solid": true, "hp": 135.0, "power": 3, "drop": "ore_bloodstone", "glow": Color(0.92, 0.32, 0.42, 0.6), "glow_r": 54.0},
	T_TORCH: {"atlas": Vector2i(5, 1), "solid": false, "hp": 8.0, "power": 1, "drop": "item_torch", "light": true, "glow": Color(1.0, 0.82, 0.45, 1.0), "glow_r": 128.0},
	T_LANTERN: {"atlas": Vector2i(6, 1), "solid": false, "hp": 9999.0, "power": 9, "drop": "", "light": true, "glow": Color(1.0, 0.86, 0.52, 1.0), "glow_r": 150.0},
	T_ROPE: {"atlas": Vector2i(7, 1), "solid": false, "rope": true, "hp": 10.0, "power": 1, "drop": "item_rope"},
	T_CRACKED_FLOOR: {"atlas": Vector2i(12, 0), "solid": true, "cracked": true, "hp": 14.0, "power": 1, "drop": ""},
	T_WEB: {"atlas": Vector2i(13, 0), "solid": false, "web": true, "hp": 8.0, "power": 1, "drop": ""},
	T_BRICK_PLATFORM: {"atlas": Vector2i(14, 0), "solid": false, "platform": true, "hp": 60.0, "power": 2, "drop": ""},
}

const BG_ATLAS: Dictionary = {
	BG_MANOR_STONE: Vector2i(0, 2),
	BG_CRIMSON_VELVET: Vector2i(1, 2),
	BG_DARK_TIMBER: Vector2i(2, 2),
	BG_CAVE_EARTH: Vector2i(3, 2),
	BG_CAVE_ROCK: Vector2i(4, 2),
	BG_DUNGEON_WALL: Vector2i(5, 2),
	BG_ALCH_WALL: Vector2i(6, 2),
	BG_ASTRAL_WALL: Vector2i(7, 2),
}

var width: int = 160
var height: int = 180
var destructible: bool = true
var grapple_anchors: Dictionary[Vector2i, bool] = {}
var ambient_light_floor := Color.BLACK
const MineSight := preload("res://scripts/world/mine_sight.gd")
var sight: MineSight
# Crews belong to this physical space, never to a suspended boss room.
var rivals: Array[CaveEnemy] = []
var viaduct := false  # Solid backing beneath the bridge is drawn by the arcade instead.
var enable_lighting: bool = false

var _fg_grid := PackedByteArray()
var _effect_tiles: ImageTexture
var terrain_revision := 0
var _effect_tiles_dirty := true
var _terrain_materials: Dictionary[bool, ShaderMaterial] = {}
var _bg_grid := PackedByteArray()
var _building := false
# Planned natural cuts have lowest priority. Authored rooms and routes claim
# their cells even when writing air over air during the generation pass.
var natural_cuts: Dictionary[Vector2i,int] = {}
static var _frames := PackedInt32Array()
static var _solid := PackedByteArray()
var _damage_map: Dictionary = {}  # key: int(ty * width + tx) -> current damage float
var _light_nodes: Dictionary = {} # key: int(ty * width + tx) -> PointLight2D
var _cracking_tiles: Dictionary = {}  # key: Vector2i -> remaining seconds before collapse

var bg_layer: TileMapLayer = null
var fg_layer: TileMapLayer = null
var crack_layer: TileMapLayer = null
var light_container: Node2D = null

# Terraria-style per-tile RGB flood-fill lightmap (4-pass sweep + BLEND_MODE_MUL)
var use_terraria_lighting: bool = false
var _light_r: PackedFloat32Array = PackedFloat32Array()
var _light_g: PackedFloat32Array = PackedFloat32Array()
var _light_b: PackedFloat32Array = PackedFloat32Array()
var _light_img: Image = null
var _light_map_tex: ImageTexture = null
var _light_sprite: Sprite2D = null
var liquids: Node2D
var liquid_lights: Dictionary[Vector2i, Color] = {}
var growth_lights: Dictionary[Vector2i, Color] = {}
var _fixture_lights: Dictionary[Vector2i, Color] = {}
var _dynamic_lights: Array[Dictionary] = []
var _actor_lights := {}
const PATROL_RANGE := 206.0
const PATROL_ANGLE := .29
# World x, world y, bearing, power. Both the fog pass and the lightmap use the same pose.
var patrol_beams: Array[Vector4] = []
var _light_dirty := true
var _fixed_light: Image
var _relight := Rect2i()
var _last_floor := Color.BLACK
var _last_light_player := Vector2i.ZERO
var _last_light_rgb := Color.BLACK
var _torch_tile := NO_WALL
var _beam_origin := Vector2.ZERO
var _beam_direction := Vector2.RIGHT
var _beam_strength := 0.0
const BEAM_HALF_ANGLE := 0.32

var lantern_colors: Dictionary[Vector2i, Color] = {}
var _surface_y_light: int = 8

static var _tileset: TileSet = null
var _light_tex: Texture2D = null
var blocks_mined_count: int = 0


static func make_radial_light_texture(sz: int = 128) -> Texture2D:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center: float = float(sz) * 0.5
	var max_r: float = center
	for y in range(sz):
		for x in range(sz):
			var dist: float = Vector2(float(x) - center + 0.5, float(y) - center + 0.5).length() / max_r
			var a: float = clampf(1.0 - dist, 0.0, 1.0)
			# Smooth quadratic falloff with bright warm core
			var intensity: float = a * a * (1.25 if dist < 0.35 else 1.0)
			intensity = clampf(intensity, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, intensity))
	return ImageTexture.create_from_image(img)


func trigger_cracked_floor(tx: int, ty: int) -> void:
	if get_tile(tx, ty) != T_CRACKED_FLOOR:
		return
	var k := Vector2i(tx, ty)
	if not _cracking_tiles.has(k):
		_cracking_tiles[k] = 0.55
		AudioManager.play_sfx_at("sfx_mine_rock", tile_to_world_center(tx, ty), -5.5, 0.05, 280.0)
		if crack_layer != null:
			crack_layer.set_cell(k, 0, Vector2i(2, 3))


func _process(delta: float) -> void:
	if not _dynamic_lights.is_empty():
		for di in range(_dynamic_lights.size() - 1, -1, -1):
			var dl: Dictionary = _dynamic_lights[di]
			dl["ttl"] = float(dl["ttl"]) - delta
			if float(dl["ttl"]) <= 0.0:
				_dynamic_lights.remove_at(di)
		_light_dirty = true
	if _cracking_tiles.is_empty():
		return
	var to_break: Array[Vector2i] = []
	for k in _cracking_tiles.keys():
		var rem: float = float(_cracking_tiles[k]) - delta
		if rem <= 0.0:
			to_break.append(k)
		else:
			_cracking_tiles[k] = rem
	for bk in to_break:
		_cracking_tiles.erase(bk)
		if get_tile(bk.x, bk.y) == T_CRACKED_FLOOR:
			set_tile(bk.x, bk.y, T_EMPTY)
			AudioManager.play_sfx_at("sfx_mine_break", tile_to_world_center(bk.x, bk.y), -5.5, 0.07, 320.0)
			Fx.play_vfx(self, "poof", tile_to_world_center(bk.x, bk.y), 0.34)


func setup_world(w: int, h: int, is_destructible: bool, use_lights: bool, defer_drawing: bool = false) -> void:
	width = w
	height = h
	destructible = is_destructible
	viaduct = false
	enable_lighting = use_lights and DisplayServer.get_name() != "headless"
	_fg_grid.resize(width * height)
	_building = defer_drawing
	_fg_grid.fill(T_EMPTY)
	_invalidate_effect_tiles()
	_bg_grid.resize(width * height)
	_bg_grid.fill(BG_NONE)
	_damage_map.clear()
	_cracking_tiles.clear()
	lantern_colors.clear()
	grapple_anchors.clear()
	natural_cuts.clear()
	growth_lights.clear()
	liquid_lights.clear()
	if is_instance_valid(liquids):
		liquids.free()
		liquids = null
	_fixture_lights.clear()
	_dynamic_lights.clear()
	_actor_lights.clear()
	patrol_beams.clear()
	_light_dirty = true
	blocks_mined_count = 0

	if _light_tex == null:
		_light_tex = make_radial_light_texture(128)
	if _tileset == null:
		_tileset = _build_tileset()

	if bg_layer == null:
		bg_layer = TileMapLayer.new()
		bg_layer.tile_set = _tileset
		bg_layer.z_index = -5
		bg_layer.collision_enabled = false
		add_child(bg_layer)
	else:
		bg_layer.clear()
	bg_layer.material = CAVE_WALL_MATERIAL if is_destructible and use_lights else null

	if fg_layer == null:
		fg_layer = TileMapLayer.new()
		fg_layer.tile_set = _tileset
		fg_layer.z_index = 0
		add_child(fg_layer)
	else:
		fg_layer.clear()

	if crack_layer == null:
		crack_layer = TileMapLayer.new()
		crack_layer.tile_set = _tileset
		crack_layer.z_index = 2
		crack_layer.collision_enabled = false
		add_child(crack_layer)
	else:
		crack_layer.clear()

	if light_container == null:
		light_container = Node2D.new()
		add_child(light_container)
	else:
		for c in light_container.get_children():
			c.queue_free()
	_light_nodes.clear()

	# Initialize Terraria tile-grid light buffers when lighting is enabled
	use_terraria_lighting = use_lights
	if use_terraria_lighting:
		var total: int = width * height
		_light_r.resize(total); _light_r.fill(0.0)
		_light_g.resize(total); _light_g.fill(0.0)
		_light_b.resize(total); _light_b.fill(0.0)
		_light_img = Image.create(width, height, false, Image.FORMAT_RGB8)
		_light_img.fill(Color.BLACK)
		_fixed_light = Image.create(width, height, false, Image.FORMAT_RGB8)
		_relight = Rect2i(0, 0, width, height)
		_light_map_tex = ImageTexture.create_from_image(_light_img)
		if _light_sprite == null:
			_light_sprite = Sprite2D.new()
			_light_sprite.centered = false
			_light_sprite.z_index = 18
			_light_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/effects/mine_light.gdshader")
			_light_sprite.material = mat
			add_child(_light_sprite)
		_light_sprite.texture = _light_map_tex
		_light_sprite.scale = Vector2(float(TILE_SIZE), float(TILE_SIZE))
		_light_sprite.visible = true
	elif _light_sprite != null:
		_light_sprite.visible = false


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	# Physics Layer 0 -> collision layer 1 (world solids)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	# Physics Layer 1 -> collision layer 2 (one-way platforms)
	ts.add_physics_layer(1)
	ts.set_physics_layer_collision_layer(1, 2)
	ts.set_physics_layer_collision_mask(1, 0)

	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/sprites/tiles/tileset_atlas.png") as Texture2D
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(src, 0)

	var full_box := PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	])
	var plat_box := PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, -3), Vector2(-8, -3)
	])

	_frames.resize(256)
	var count := 0
	for code in range(256):
		var valid := true
		for i in range(4):
			if (code & (16 << i)) and (code & int(CORNER_SIDES[i])):
				valid = false
				break
		if valid:
			_frames[code] = count
			count += 1
	_solid.resize(256)
	for tid in TILE_META.keys():
		var m: Dictionary = TILE_META[tid]
		var ac: Vector2i = m["atlas"]
		src.create_tile(ac)
		_solid[tid] = int(bool(m.get("solid", false)))
		var one_way := bool(m.get("platform", false))
		if not _solid[tid] and not one_way: continue
		for v in range(3):
			for column in range(count):
				ac = Vector2i(column, 4 + int(tid) * 3 + v)
				src.create_tile(ac)
				var data := src.get_tile_data(ac, 0)
				var layer := 1 if one_way else 0
				data.add_collision_polygon(layer)
				data.set_collision_polygon_points(layer, 0, plat_box if one_way else full_box)
				if one_way:
					data.set_collision_polygon_one_way(layer, 0, true)
					data.set_collision_polygon_one_way_margin(layer, 0, 2.0)

	# The arcade artwork replaces only the pixels. Erasing these cells also
	# removes the collision polygons at both bridge ends and below the deck.
	var rock: Vector2i = TILE_META[T_BEDROCK].atlas
	src.create_alternative_tile(rock, 1)
	var backing := src.get_tile_data(rock, 1)
	backing.modulate = Color.TRANSPARENT
	backing.add_collision_polygon(0)
	backing.set_collision_polygon_points(0, 0, full_box)

	# Register background walls (no collision)
	for bg_id in BG_ATLAS.keys():
		var ac2: Vector2i = BG_ATLAS[bg_id]
		if not src.has_tile(ac2):
			src.create_tile(ac2)

	# Register 4 crack overlay tiles (row 3, cols 0..3)
	for c_idx in range(4):
		var ac3 := Vector2i(c_idx, 3)
		if not src.has_tile(ac3):
			src.create_tile(ac3)

	return ts


func in_bounds(tx: int, ty: int) -> bool:
	return tx >= 0 and tx < width and ty >= 0 and ty < height


func get_tile(tx: int, ty: int) -> int:
	if not in_bounds(tx, ty):
		return T_BEDROCK
	return _fg_grid[ty * width + tx]


func get_bg(tx: int, ty: int) -> int:
	if not in_bounds(tx, ty):
		return BG_NONE
	return _bg_grid[ty * width + tx]


func is_solid(tx: int, ty: int) -> bool:
	return bool(_solid[get_tile(tx, ty)])


## Exact traversal of the foreground grid. One-way ledges and background walls remain open.
## Return the first blocking cell even when a fast move crosses it between physics ticks.
const NO_WALL := Vector2i(-2147483647,-2147483647)


func first_wall(start: Vector2, finish: Vector2) -> Vector2i:
	var a := to_local(start) / TILE_SIZE
	var b := to_local(finish) / TILE_SIZE
	var cell := Vector2i(a.floor())
	var last := Vector2i(b.floor())
	var step := (last - cell).sign()
	if is_solid(cell.x,cell.y): return cell
	if cell == last: return NO_WALL
	var ray := b - a
	var dx := absf(1.0 / ray.x) if step.x else INF
	var dy := absf(1.0 / ray.y) if step.y else INF
	var tx := absf(cell.x + (1 if step.x > 0 else 0) - a.x) * dx if step.x else INF
	var ty := absf(cell.y + (1 if step.y > 0 else 0) - a.y) * dy if step.y else INF
	while cell != last:
		if cell.x == last.x: tx = INF
		if cell.y == last.y: ty = INF
		if absf(tx-ty) < 0.000001:
			# Do not squeeze diagonally through the seam of two touching blocks.
			if is_solid(cell.x + step.x,cell.y) and is_solid(cell.x,cell.y + step.y):
				return cell + Vector2i(step.x,0)
			cell += step
			tx += dx
			ty += dy
		elif tx < ty:
			cell.x += step.x
			tx += dx
		else:
			cell.y += step.y
			ty += dy
		if is_solid(cell.x,cell.y): return cell
	return NO_WALL


func can_reach_enemy(origin: Vector2, target: Node2D) -> bool:
	var point := target.global_position - Vector2(0,14)
	if target is CaveEnemy:
		if target.tile_world != null and target.tile_world != self: return false
		point = target.melee_target(origin,clampf(target.hit_radius*0.8,6.0,16.0))
	return first_wall(origin,point) == NO_WALL


func is_grapple_surface(cell: Vector2i) -> bool:
	return grapple_anchors.has(cell) or is_solid(cell.x, cell.y)


func is_platform(tx: int, ty: int) -> bool:
	var tile := get_tile(tx, ty)
	return tile == T_PLATFORM or tile == T_BRICK_PLATFORM


# A two-cell prop can straddle a ledge. Ignore the empty space between its feet.
func prop_floor_y(foot: Vector2) -> float:
	var left := floori((foot.x - 6.0) / TILE_SIZE)
	var right := floori((foot.x + 6.0) / TILE_SIZE)
	for y in range(maxi(0, floori(foot.y / TILE_SIZE)), height):
		if is_solid(left, y) or is_platform(left, y) or is_solid(right, y) or is_platform(right, y):
			return float(y * TILE_SIZE)
	return foot.y


# Use the space between the native wall (-5) and the mine's foreground (0).
static func seat_prop(art: Sprite2D, to_floor: float, half_width: float) -> void:
	art.z_as_relative = false
	art.z_index = -1
	var shadow := Polygon2D.new()
	shadow.show_behind_parent = true
	shadow.position.y = to_floor
	shadow.color = Color(0.025, 0.014, 0.042, 0.54)
	shadow.polygon = PackedVector2Array([
		Vector2(-half_width, 0), Vector2(-half_width * 0.7, -2), Vector2(half_width * 0.7, -2),
		Vector2(half_width, 0), Vector2(half_width * 0.7, 1), Vector2(-half_width * 0.7, 1)])
	art.add_child(shadow)


func grapple_target(cell: Vector2i) -> Vector2:
	var at := tile_to_world_center(cell.x, cell.y)
	if get_tile(cell.x, cell.y) == T_BRICK_PLATFORM: at.y -= 6.0
	return at


func arena_platform_contact(from: Vector2, to: Vector2) -> Vector2:
	var a := to_local(from)
	var b := to_local(to)
	if b.y <= a.y: return Vector2.INF
	var first := maxi(0, floori(a.y / TILE_SIZE) + 1)
	var last := mini(height - 1, floori(b.y / TILE_SIZE))
	for row in range(first, last + 1):
		var y := float(row * TILE_SIZE)
		var x := lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
		if get_tile(floori(x / TILE_SIZE), row) == T_BRICK_PLATFORM:
			return to_global(Vector2(x, y))
	return Vector2.INF


func finish_generation() -> void:
	if not _building: return
	_building = false
	for y in range(height):
		for x in range(width):
			var pos := Vector2i(x, y)
			var wall := get_bg(x, y)
			if wall != BG_NONE:
				bg_layer.set_cell(pos, 0, BG_ATLAS[wall])
			var tile := get_tile(x, y)
			if tile != T_EMPTY:
				_draw_foreground(pos, tile)
				_add_light(pos, tile)


func _draw_foreground(pos: Vector2i, tid: int) -> void:
	if viaduct and tid == T_BEDROCK:
		fg_layer.set_cell(pos, 0, TILE_META[T_BEDROCK].atlas, 1)
		return
	if tid == T_EMPTY:
		fg_layer.erase_cell(pos)
		return
	var ac: Vector2i = TILE_META[tid]["atlas"]
	var one_way := tid == T_PLATFORM or tid == T_BRICK_PLATFORM
	if _solid[tid] or one_way:
		var x := pos.x
		var y := pos.y
		var code := 0
		if one_way:
			for dx in [-1, 1]:
				var nx: int = x + dx
				if not is_solid(nx, y) and not is_platform(nx, y):
					code |= 8 if dx == -1 else 2
		else:
			if not is_solid(x, y - 1): code |= 1
			if not is_solid(x + 1, y): code |= 2
			if not is_solid(x, y + 1): code |= 4
			if not is_solid(x - 1, y): code |= 8
			for i in range(4):
				if not (code & int(CORNER_SIDES[i])):
					var corner: Vector2i = pos + CORNERS[i]
					if not is_solid(corner.x, corner.y): code |= 16 << i
		var variant := absi(hash(pos)) % 3
		ac = Vector2i(_frames[code], 4 + tid * 3 + variant)
	fg_layer.set_cell(pos, 0, ac)


func _remove_light(key: int) -> void:
	if _light_nodes.has(key):
		var old: PointLight2D = _light_nodes[key]
		_light_nodes.erase(key)
		old.enabled = false
		old.queue_free()


func _add_light(pos: Vector2i, tid: int) -> void:
	# When Terraria per-tile lightmap is active, skip PointLight2D so solid walls truly occlude light!
	if not enable_lighting or use_terraria_lighting: return
	var meta: Dictionary = TILE_META[tid]
	if not meta.has("glow"): return
	var lamp := bool(meta.get("light", false))
	if not lamp and hash(pos) % 23 != 0: return
	var light := PointLight2D.new()
	light.texture = _light_tex
	light.color = meta["glow"]
	light.energy = 1.25 if lamp else 0.65
	light.texture_scale = float(meta["glow_r"]) * 2.0 / 128.0
	light.position = Vector2(pos * TILE_SIZE) + Vector2(8, 8)
	light_container.add_child(light)
	_light_nodes[pos.y * width + pos.x] = light


func set_bg(tx: int, ty: int, bg_id: int) -> void:
	if not in_bounds(tx, ty): return
	var key := ty * width + tx
	if not _building and _bg_grid[key] != bg_id: _dirty_lighting(Vector2i(tx,ty))
	_bg_grid[key] = bg_id
	if _building: return
	if bg_id == BG_NONE: bg_layer.erase_cell(Vector2i(tx, ty))
	else: bg_layer.set_cell(Vector2i(tx, ty), 0, BG_ATLAS[bg_id])


func set_tile(tx: int, ty: int, tid: int) -> void:
	if not in_bounds(tx, ty): return
	var key := ty * width + tx
	var old := get_tile(tx, ty)
	var pos := Vector2i(tx, ty)
	if _building: natural_cuts.erase(pos)
	_fg_grid[key] = tid
	if old != tid: _invalidate_effect_tiles()
	_damage_map.erase(key)
	_cracking_tiles.erase(pos)
	if _building: return
	crack_layer.erase_cell(pos)
	if old == tid: return
	terrain_revision += 1
	topology_changed.emit(pos)
	_dirty_lighting(pos)
	_remove_light(key)
	if tid != T_EMPTY: _add_light(pos, tid)
	for y in range(maxi(ty - 1, 0), mini(ty + 2, height)):
		for x in range(maxi(tx - 1, 0), mini(tx + 2, width)):
			_draw_foreground(Vector2i(x, y), get_tile(x, y))


func _invalidate_effect_tiles() -> void:
	if _effect_tiles_dirty: return
	_effect_tiles_dirty = true
	if _effect_tiles != null: _refresh_effect_tiles.call_deferred()


func _refresh_effect_tiles() -> void:
	if not _effect_tiles_dirty: return
	var grid := Image.create_from_data(width, height, false, Image.FORMAT_R8, _fg_grid)
	if _effect_tiles == null: _effect_tiles = ImageTexture.create_from_image(grid)
	elif _effect_tiles.get_size() == Vector2(width, height): _effect_tiles.update(grid)
	else: _effect_tiles.set_image(grid)
	_effect_tiles_dirty = false


## Both the base ink and its highlights use the same live foreground as mining and collisions.
func terrain_effect_material(edge_only: bool) -> ShaderMaterial:
	_refresh_effect_tiles()
	if not _terrain_materials.has(edge_only):
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://scripts/effects/mine_motion.gdshader")
		bind_effect_terrain(ink)
		ink.set_shader_parameter("edge_only", edge_only)
		_terrain_materials[edge_only] = ink
	return _terrain_materials[edge_only]


func bind_effect_terrain(ink: ShaderMaterial) -> void:
	_refresh_effect_tiles()
	var solid_ids := 0
	for id: int in TILE_META:
		if TILE_META[id].solid: solid_ids |= 1 << id
	ink.set_shader_parameter("foreground", _effect_tiles)
	ink.set_shader_parameter("tile_size", float(TILE_SIZE))
	ink.set_shader_parameter("solid_ids", solid_ids)
	ink.set_shader_parameter("platform_ids", (1 << T_PLATFORM) | (1 << T_BRICK_PLATFORM))


func world_to_tile(wpos: Vector2) -> Vector2i:
	return Vector2i((to_local(wpos) / TILE_SIZE).floor())


func tile_to_world_center(tx: int, ty: int) -> Vector2:
	return to_global((Vector2(tx, ty) + Vector2(0.5, 0.5)) * TILE_SIZE)


## 挖掘指定格子：检查镐力门槛、累加裂纹、发射噪音、破碎后触发掉落信号
func damage_tile(tx: int, ty: int, dmg: float, pick_power: int, emit_noise_r: float = 64.0) -> Dictionary:
	if not destructible or not in_bounds(tx, ty):
		return {"hit": false, "broken": false}
	var tid: int = get_tile(tx, ty)
	if tid == T_EMPTY or not TILE_META.has(tid) or (viaduct and tid in [T_MOSS_COBBLE, T_BEDROCK]):
		return {"hit": false, "broken": false}
	var m: Dictionary = TILE_META[tid]
	var req_p: int = int(m.get("power", 1))
	var wpos: Vector2 = tile_to_world_center(tx, ty)
	if pick_power < req_p:
		if emit_noise_r > 0.0:
			noise_emitted.emit(wpos, emit_noise_r * 0.8)
		return {"hit": true, "broken": false, "blocked_by_power": true, "req_power": req_p}

	var key: int = ty * width + tx
	var cur_d: float = float(_damage_map.get(key, 0.0)) + dmg
	var max_hp: float = float(m.get("hp", 30.0))
	if emit_noise_r > 0.0:
		noise_emitted.emit(wpos, emit_noise_r)

	var fx_parent: Node = get_parent() if get_parent() != null else self
	if cur_d >= max_hp:
		var drop_id: String = str(m.get("drop", ""))
		set_tile(tx, ty, T_EMPTY)
		blocks_mined_count += 1
		Fx.play_vfx(self, "poof", wpos, 0.30, 0.0, false, false, 9)
		PhysicsFx.spawn_tile_debris(fx_parent, self, wpos, tid, 7)
		tile_mined.emit(tx, ty, tid, wpos)
		return {"hit": true, "broken": true, "tile_id": tid, "drop": drop_id, "pos": wpos}
	else:
		_damage_map[key] = cur_d
		var ratio: float = clampf(cur_d / maxf(1.0, max_hp), 0.0, 0.99)
		var stage: int = clampi(int(floor(ratio * 4.0)), 0, 3)
		crack_layer.set_cell(Vector2i(tx, ty), 0, Vector2i(stage, 3))
		PhysicsFx.spawn_tile_debris(fx_parent, self, wpos, tid, 2)
		return {"hit": true, "broken": false, "ratio": ratio}


## 炸弹爆破圆形地形（blast_power=2 可直接炸穿地牢青砖！）
func explode_at(world_pos: Vector2, radius_tiles: float = 3.2, blast_power: int = 2) -> int:
	if not destructible:
		return 0
	var center: Vector2i = world_to_tile(world_pos)
	var ir: int = int(ceil(radius_tiles))
	var broken_cnt: int = 0
	for dy in range(-ir, ir + 1):
		for dx in range(-ir, ir + 1):
			if float(dx * dx + dy * dy) <= radius_tiles * radius_tiles:
				var tx: int = center.x + dx
				var ty: int = center.y + dy
				if not in_bounds(tx, ty):
					continue
				var tid: int = get_tile(tx, ty)
				if tid == T_EMPTY or tid == T_BEDROCK or tid == T_MANOR_BRICK or (viaduct and tid == T_MOSS_COBBLE):
					continue
				var res: Dictionary = damage_tile(tx, ty, 180.0, blast_power, 0.0)
				if bool(res.get("broken", false)):
					broken_cnt += 1
	noise_emitted.emit(world_pos, 220.0)
	return broken_cnt


## 快捷放置火把或单向木平台（需相邻有实心方块或背景墙支撑）
func can_place_support_tile(tx: int, ty: int, player_rect_world: Rect2, is_solid_place: bool = false) -> bool:
	if not destructible or not in_bounds(tx, ty):
		return false
	if get_tile(tx, ty) != T_EMPTY:
		return false
	if is_solid_place:
		var tile_rect := Rect2(to_global(Vector2(tx * TILE_SIZE, ty * TILE_SIZE)), Vector2(TILE_SIZE, TILE_SIZE))
		if tile_rect.intersects(player_rect_world):
			return false
	# Supported if background wall exists OR any 4-neighbor foreground tile is non-empty
	if get_bg(tx, ty) != BG_NONE:
		return true
	for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		if get_tile(tx + off.x, ty + off.y) != T_EMPTY:
			return true
	return false


# Continuous emitters do not consume the limited pool of transient combat flashes.
static func beam_length(strength: float) -> float:
	return 148.0 + strength * 156.0


func set_personal_lights(torch: Vector2i, lens: Vector2, direction: Vector2, strength: float) -> void:
	# Keep the three emitters independent. Turning in place or removing gear invalidates the map.
	lens = lens.snapped(Vector2(2, 2)) if strength > 0 else Vector2.ZERO
	direction = direction.normalized() if strength > 0 else Vector2.RIGHT
	if _torch_tile == torch and _beam_origin == lens and _beam_direction == direction and _beam_strength == strength: return
	_torch_tile = torch
	_beam_origin = lens
	_beam_direction = direction
	_beam_strength = strength
	_light_dirty = true


func _project_beam(bounds: Rect2i, origin: Vector2, direction: Vector2, distance: float, angle: float, power: float, tint: Color) -> void:
	# Project after diffuse propagation. Stop on the first solid surface.
	var slope := tan(angle)
	var region := Rect2i(world_to_tile(origin), Vector2i.ONE).grow(ceili(distance / TILE_SIZE)).intersection(bounds)
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var point := tile_to_world_center(x, y)
			var offset := point - origin
			var along := offset.dot(direction)
			if along <= 0 or along >= distance: continue
			var width_here := 8.0 + along * slope
			var across := absf(offset.cross(direction))
			if across >= width_here: continue
			var wall := first_wall(origin, point)
			if wall != NO_WALL and wall != Vector2i(x, y): continue
			var intensity := power * (1.0 - smoothstep(0.28, 1.0, along / distance))
			intensity *= 1.0 - smoothstep(0.5, 1.0, across / width_here)
			var base := _light_img.get_pixel(x, y)
			_light_img.set_pixel(x, y, Color(maxf(base.r,intensity),maxf(base.g,intensity*tint.g),maxf(base.b,intensity*tint.b)))


func set_actor_lights(sources: Dictionary, beams: Array[Vector4] = []) -> void:
	if sources == _actor_lights and beams == patrol_beams: return
	patrol_beams = beams
	_actor_lights = sources
	_light_dirty = true


func _seed_lamps(lights: Dictionary, x0: int, x1: int, y0: int, y1: int) -> void:
	for tile: Vector2i in lights:
		if tile.x < x0 or tile.x > x1 or tile.y < y0 or tile.y > y1: continue
		var lamp: Color = lights[tile]
		var idx := tile.y * width + tile.x
		_light_r[idx] = maxf(_light_r[idx], lamp.r)
		_light_g[idx] = maxf(_light_g[idx], lamp.g)
		_light_b[idx] = maxf(_light_b[idx], lamp.b)


func set_fixture_light(tile: Vector2i, color: Color) -> void:
	_fixture_lights[tile] = color
	_dirty_lighting(tile)


func _dirty_lighting(tile: Vector2i) -> void:
	if not use_terraria_lighting: return
	_light_dirty = true
	# Keep a dark boundary outside even the brightest unoccluded torch.
	var radius := ceili(log(0.035 / TORCH_LIGHT.r) / log(0.87)) + 1
	var patch := Rect2i(tile, Vector2i.ONE).grow(radius)
	_relight = _relight.merge(patch) if _relight.has_area() else patch


## 注入瞬态动态战斗光源（开枪爆闪、炸药、剑气、法球照亮真实岩壁，持续 ttl 秒后自动衰减消失）
func add_dynamic_light(world_pos: Vector2, rgb: Color, ttl: float = 0.14) -> void:
	if not use_terraria_lighting:
		return
	var tc: Vector2i = world_to_tile(world_pos)
	if not in_bounds(tc.x, tc.y):
		return
	if _dynamic_lights.size() >= 24:
		_dynamic_lights.pop_front()
	_dynamic_lights.append({"tile": tc, "rgb": rgb, "ttl": maxf(0.03, ttl), "max_ttl": maxf(0.03, ttl)})
	_light_dirty = true


# Per-channel maxima and attenuation let static and moving sources be swept separately.
# Walking never changes the light cast by the walls, torches or moon.
func update_terraria_lighting(_cam_tile: Vector2i, player_tile: Vector2i, player_rgb: Color, surface_y: int = 8) -> void:
	if not use_terraria_lighting or _light_img == null: return
	var bounds := Rect2i(0, 0, width, height)
	if _surface_y_light != surface_y or _last_floor != ambient_light_floor:
		_relight = bounds
		_surface_y_light = surface_y
		_last_floor = ambient_light_floor
	var passive := maxf(player_rgb.r,maxf(player_rgb.g,player_rgb.b)) < .035
	if not _light_dirty and not _relight.has_area() and (passive or player_tile == _last_light_player) and player_rgb == _last_light_rgb:
		return
	_light_dirty = false
	_last_light_player = player_tile
	_last_light_rgb = player_rgb
	if ambient_light_floor == Color.WHITE:
		if _relight.has_area():
			_light_img.fill(Color.WHITE)
			_light_map_tex.update(_light_img)
			_relight = Rect2i()
		return
	if _relight.has_area():
		var rect := _relight.intersection(bounds)
		if rect.has_area():
			_rebuild_fixed_light(rect.position.x, rect.end.x - 1, rect.position.y, rect.end.y - 1)
		_relight = Rect2i()

	_light_img.blit_rect(_fixed_light, bounds, Vector2i.ZERO)
	_light_r.fill(0.0)
	_light_g.fill(0.0)
	_light_b.fill(0.0)
	var area := _moving_lamp(Rect2i(), player_tile, player_rgb)
	if _torch_tile != NO_WALL:
		area = _moving_lamp(area, _torch_tile, TORCH_LIGHT)
	for tile: Vector2i in _actor_lights:
		area = _moving_lamp(area, tile, _actor_lights[tile])
	for dl in _dynamic_lights:
		var fade := clampf(float(dl.ttl) / float(dl.max_ttl), 0.0, 1.0)
		area = _moving_lamp(area, dl.tile, dl.rgb * fade)
	area = area.intersection(bounds)
	if area.has_area():
		_spread_light(area.position.x, area.end.x-1, area.position.y, area.end.y-1)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var idx := y * width + x
				if maxf(_light_r[idx], maxf(_light_g[idx], _light_b[idx])) < 0.035: continue
				var base := _fixed_light.get_pixel(x, y)
				_light_img.set_pixel(x, y, Color(maxf(base.r, _light_r[idx]), maxf(base.g, _light_g[idx]), maxf(base.b, _light_b[idx])))
	if _beam_strength>0:
		_project_beam(bounds,_beam_origin,_beam_direction,beam_length(_beam_strength),BEAM_HALF_ANGLE,.83+_beam_strength*.55,Color(1,.91,.72))
	for beam in patrol_beams:
		_project_beam(bounds,Vector2(beam.x,beam.y),Vector2.from_angle(beam.z),PATROL_RANGE,PATROL_ANGLE,beam.w,Color(1,.58,.26))
	_light_map_tex.update(_light_img)


func _moving_lamp(area: Rect2i, tile: Vector2i, rgb: Color) -> Rect2i:
	if not in_bounds(tile.x,tile.y): return area
	var peak := maxf(rgb.r, maxf(rgb.g, rgb.b))
	if peak < 0.035: return area
	var idx := tile.y * width + tile.x
	_light_r[idx] = maxf(_light_r[idx],rgb.r)
	_light_g[idx] = maxf(_light_g[idx],rgb.g)
	_light_b[idx] = maxf(_light_b[idx],rgb.b)
	var radius := ceili(log(0.035 / peak) / log(.835 if sight!=null else .87))
	var footprint := Rect2i(tile, Vector2i.ONE).grow(radius)
	return area.merge(footprint) if area.has_area() else footprint


func _rebuild_fixed_light(x0: int, x1: int, y0: int, y1: int) -> void:
	# Only terrain and fixtures belong to the persistent lightmap.
	for y in range(y0, y1 + 1):
		var row_off: int = y * width
		for x in range(x0, x1 + 1):
			var idx: int = row_off + x
			var tid: int = _fg_grid[idx]
			var r: float = 0.0
			var g: float = 0.0
			var b: float = 0.0
			# Night surface moonlight penetrates open sky tiles!
			if y <= _surface_y_light + 1 and _solid[tid] == 0 and _bg_grid[idx] == BG_NONE:
				r = 0.64; g = 0.66; b = 0.84
			match tid:
				T_TORCH:
					r = maxf(r, TORCH_LIGHT.r); g = maxf(g, TORCH_LIGHT.g); b = maxf(b, TORCH_LIGHT.b)
				T_LANTERN:
					var lamp: Color = lantern_colors.get(Vector2i(x, y), Color(0.68, 0.56, 0.34))
					r = maxf(r, lamp.r)
					g = maxf(g, lamp.g)
					b = maxf(b, lamp.b)
				T_FUNGAL_ROCK:
					r = maxf(r, 0.05); g = maxf(g, 0.16); b = maxf(b, 0.21)
				T_ORE_MITHRIL:
					r = maxf(r, 0.08); g = maxf(g, 0.22); b = maxf(b, 0.28)
				T_ORE_BLOODSTONE:
					r = maxf(r, 0.24); g = maxf(g, 0.05); b = maxf(b, 0.09)
			# Carry light from unchanged terrain into a patch after digging.
			if (x == x0 and x0 > 0) or (x == x1 and x1 < width-1) or (y == y0 and y0 > 0) or (y == y1 and y1 < height-1):
				var boundary := _fixed_light.get_pixel(x, y)
				r = maxf(r, boundary.r)
				g = maxf(g, boundary.g)
				b = maxf(b, boundary.b)
			_light_r[idx] = r
			_light_g[idx] = g
			_light_b[idx] = b

	_seed_lamps(growth_lights,x0,x1,y0,y1)
	_seed_lamps(liquid_lights,x0,x1,y0,y1)
	_seed_lamps(_fixture_lights,x0,x1,y0,y1)
	_spread_light(x0,x1,y0,y1)
	# Keep the original black cutoff in unlit rock.
	for y in range(y0, y1 + 1):
		var row_off: int = y * width
		for x in range(x0, x1 + 1):
			var idx: int = row_off + x
			var r_out: float = clampf(_light_r[idx], ambient_light_floor.r, 1.0)
			var g_out: float = clampf(_light_g[idx], ambient_light_floor.g, 1.0)
			var b_out: float = clampf(_light_b[idx], ambient_light_floor.b, 1.0)
			# Crisp darkness cutoff so unlit rock interiors are pure black like Terraria!
			if r_out < 0.035 and g_out < 0.035 and b_out < 0.035:
				_fixed_light.set_pixel(x, y, Color.BLACK)
			else:
				_fixed_light.set_pixel(x, y, Color(r_out, g_out, b_out))


func _spread_light(x0: int, x1: int, y0: int, y1: int) -> void:
	# A wall receives light on its front but cannot relay it. Diagonal
	# propagation needs at least one open neighbour to turn the corner.
	var rock := 0.0 if sight!=null else .48
	var air := .835 if sight!=null else .87
	var diagonal := pow(air,sqrt(2.))
	for _pass in range(2):
		# Horizontal L -> R and R -> L
		for y in range(y0, y1 + 1):
			var row_off: int = y * width
			var cr: float = 0.0; var cg: float = 0.0; var cb: float = 0.0
			for x in range(x0, x1 + 1):
				var idx: int = row_off + x
				if _light_r[idx] > cr: cr = _light_r[idx]
				else: _light_r[idx] = cr
				if _light_g[idx] > cg: cg = _light_g[idx]
				else: _light_g[idx] = cg
				if _light_b[idx] > cb: cb = _light_b[idx]
				else: _light_b[idx] = cb
				var dec: float = rock if _solid[_fg_grid[idx]] != 0 else air
				cr *= dec; cg *= dec; cb *= dec
			cr = 0.0; cg = 0.0; cb = 0.0
			for x in range(x1, x0 - 1, -1):
				var idx2: int = row_off + x
				if _light_r[idx2] > cr: cr = _light_r[idx2]
				else: _light_r[idx2] = cr
				if _light_g[idx2] > cg: cg = _light_g[idx2]
				else: _light_g[idx2] = cg
				if _light_b[idx2] > cb: cb = _light_b[idx2]
				else: _light_b[idx2] = cb
				var dec2: float = rock if _solid[_fg_grid[idx2]] != 0 else air
				cr *= dec2; cg *= dec2; cb *= dec2

		# Vertical T -> B and B -> T + diagonal smoothing
		for x in range(x0, x1 + 1):
			var cr2: float = 0.0; var cg2: float = 0.0; var cb2: float = 0.0
			for y in range(y0, y1 + 1):
				var idx3: int = y * width + x
				if _light_r[idx3] > cr2: cr2 = _light_r[idx3]
				else: _light_r[idx3] = cr2
				if _light_g[idx3] > cg2: cg2 = _light_g[idx3]
				else: _light_g[idx3] = cg2
				if _light_b[idx3] > cb2: cb2 = _light_b[idx3]
				else: _light_b[idx3] = cb2
				var is_sol: bool = (_solid[_fg_grid[idx3]] != 0)
				var dec3: float = rock if is_sol else air
				cr2 *= dec3; cg2 *= dec3; cb2 *= dec3
				if not is_sol and y + 1 <= y1:
					var d_air: float = diagonal
					if x + 1 <= x1 and _solid[_fg_grid[(y + 1) * width + x + 1]] == 0 \
							and (_solid[_fg_grid[idx3 + 1]] == 0 or _solid[_fg_grid[idx3 + width]] == 0):
						var di1: int = (y + 1) * width + x + 1
						_light_r[di1] = maxf(_light_r[di1], _light_r[idx3] * d_air)
						_light_g[di1] = maxf(_light_g[di1], _light_g[idx3] * d_air)
						_light_b[di1] = maxf(_light_b[di1], _light_b[idx3] * d_air)
					if x - 1 >= x0 and _solid[_fg_grid[(y + 1) * width + x - 1]] == 0 \
							and (_solid[_fg_grid[idx3 - 1]] == 0 or _solid[_fg_grid[idx3 + width]] == 0):
						var di2: int = (y + 1) * width + x - 1
						_light_r[di2] = maxf(_light_r[di2], _light_r[idx3] * d_air)
						_light_g[di2] = maxf(_light_g[di2], _light_g[idx3] * d_air)
						_light_b[di2] = maxf(_light_b[di2], _light_b[idx3] * d_air)
			cr2 = 0.0; cg2 = 0.0; cb2 = 0.0
			for y in range(y1, y0 - 1, -1):
				var idx4: int = y * width + x
				if _light_r[idx4] > cr2: cr2 = _light_r[idx4]
				else: _light_r[idx4] = cr2
				if _light_g[idx4] > cg2: cg2 = _light_g[idx4]
				else: _light_g[idx4] = cg2
				if _light_b[idx4] > cb2: cb2 = _light_b[idx4]
				else: _light_b[idx4] = cb2
				var is_sol4: bool = (_solid[_fg_grid[idx4]] != 0)
				var dec4: float = rock if is_sol4 else air
				cr2 *= dec4; cg2 *= dec4; cb2 *= dec4
				if not is_sol4 and y - 1 >= y0:
					var d_air4: float = diagonal
					if x + 1 <= x1 and _solid[_fg_grid[(y - 1) * width + x + 1]] == 0 \
							and (_solid[_fg_grid[idx4 + 1]] == 0 or _solid[_fg_grid[idx4 - width]] == 0):
						var di3: int = (y - 1) * width + x + 1
						_light_r[di3] = maxf(_light_r[di3], _light_r[idx4] * d_air4)
						_light_g[di3] = maxf(_light_g[di3], _light_g[idx4] * d_air4)
						_light_b[di3] = maxf(_light_b[di3], _light_b[idx4] * d_air4)
					if x - 1 >= x0 and _solid[_fg_grid[(y - 1) * width + x - 1]] == 0 \
							and (_solid[_fg_grid[idx4 - 1]] == 0 or _solid[_fg_grid[idx4 - width]] == 0):
						var di4: int = (y - 1) * width + x - 1
						_light_r[di4] = maxf(_light_r[di4], _light_r[idx4] * d_air4)
						_light_g[di4] = maxf(_light_g[di4], _light_g[idx4] * d_air4)
						_light_b[di4] = maxf(_light_b[di4], _light_b[idx4] * d_air4)

func get_tile_light_rgb(tx: int, ty: int) -> Color:
	if not use_terraria_lighting or not in_bounds(tx, ty):
		return Color.WHITE
	return _light_img.get_pixel(tx, ty)
