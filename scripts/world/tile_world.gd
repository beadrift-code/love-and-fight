class_name TileWorld
extends Node2D
## 统一 16×16 横版瓦片世界：支持可破坏地形、镐力门槛、4 阶裂纹叠加、单向木平台、火把动态照明与炸药破墙。

signal tile_mined(tx: int, ty: int, tile_id: int, world_pos: Vector2)
signal noise_emitted(world_pos: Vector2, radius: float)

const TILE_SIZE: int = 16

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
	T_CRACKED_FLOOR: {"atlas": Vector2i(3, 0), "solid": true, "cracked": true, "hp": 14.0, "power": 1, "drop": ""},
	T_WEB: {"atlas": Vector2i(11, 0), "solid": false, "web": true, "hp": 8.0, "power": 1, "drop": ""},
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
var enable_lighting: bool = false

var _fg_grid: PackedInt32Array = PackedInt32Array()
var _bg_grid: PackedInt32Array = PackedInt32Array()
var _damage_map: Dictionary = {}  # key: int(ty * width + tx) -> current damage float
var _light_nodes: Dictionary = {} # key: int(ty * width + tx) -> PointLight2D
var _cracking_tiles: Dictionary = {}  # key: Vector2i -> remaining seconds before collapse

var bg_layer: TileMapLayer = null
var fg_layer: TileMapLayer = null
var crack_layer: TileMapLayer = null
var light_container: Node2D = null

var _tileset: TileSet = null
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
		AudioManager.play_sfx("sfx_hit", -8.0, 0.2)
		if crack_layer != null:
			crack_layer.set_cell(k, 0, Vector2i(2, 3))


func _process(delta: float) -> void:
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
			AudioManager.play_sfx("sfx_crate_smash", -6.0, 0.15)
			Fx.play_vfx(self, "poof", tile_to_world_center(bk.x, bk.y), 0.34)


func setup_world(w: int, h: int, is_destructible: bool, use_lights: bool) -> void:
	width = w
	height = h
	destructible = is_destructible
	enable_lighting = use_lights
	_fg_grid.resize(width * height)
	_fg_grid.fill(T_EMPTY)
	_bg_grid.resize(width * height)
	_bg_grid.fill(BG_NONE)
	_damage_map.clear()
	_cracking_tiles.clear()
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


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	# Physics Layer 0 -> collision layer 1 (world solids)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	# Physics Layer 1 -> collision layer 2 (one-way wooden platforms)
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

	# Register all foreground tiles
	for tid in TILE_META.keys():
		var m: Dictionary = TILE_META[tid]
		var ac: Vector2i = m["atlas"]
		if not src.has_tile(ac):
			src.create_tile(ac)
		var tdata: TileData = src.get_tile_data(ac, 0)
		if bool(m.get("solid", false)):
			tdata.add_collision_polygon(0)
			tdata.set_collision_polygon_points(0, 0, full_box)
		elif bool(m.get("platform", false)):
			tdata.add_collision_polygon(1)
			tdata.set_collision_polygon_points(1, 0, plat_box)
			tdata.set_collision_polygon_one_way(1, 0, true)
			tdata.set_collision_polygon_one_way_margin(1, 0, 2.0)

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
	var tid: int = get_tile(tx, ty)
	if tid == T_EMPTY:
		return false
	var m: Dictionary = TILE_META.get(tid, {})
	return bool(m.get("solid", false))


func is_platform(tx: int, ty: int) -> bool:
	return get_tile(tx, ty) == T_PLATFORM


func set_bg(tx: int, ty: int, bg_id: int) -> void:
	if not in_bounds(tx, ty):
		return
	_bg_grid[ty * width + tx] = bg_id
	if bg_id == BG_NONE or not BG_ATLAS.has(bg_id):
		bg_layer.erase_cell(Vector2i(tx, ty))
	else:
		bg_layer.set_cell(Vector2i(tx, ty), 0, BG_ATLAS[bg_id])


func set_tile(tx: int, ty: int, tid: int) -> void:
	if not in_bounds(tx, ty):
		return
	var key: int = ty * width + tx
	_fg_grid[key] = tid
	_damage_map.erase(key)
	crack_layer.erase_cell(Vector2i(tx, ty))

	if _light_nodes.has(key):
		var old_l: Node = _light_nodes[key]
		if is_instance_valid(old_l):
			old_l.queue_free()
		_light_nodes.erase(key)

	if tid == T_EMPTY or not TILE_META.has(tid):
		fg_layer.erase_cell(Vector2i(tx, ty))
		return

	var m: Dictionary = TILE_META[tid]
	fg_layer.set_cell(Vector2i(tx, ty), 0, m["atlas"])

	if enable_lighting and m.has("glow") and not DisplayServer.get_name().contains("headless"):
		# Spawn PointLight2D for torches, lanterns, and glowing crystals!
		# Keep ore glows sparse (every other tile) for crisp performance while every torch gets full warm light
		var is_torch_like: bool = bool(m.get("light", false))
		if is_torch_like or ((tx + ty) % 3 == 0):
			var pl := PointLight2D.new()
			pl.texture = _light_tex
			var gcol: Color = m["glow"]
			pl.color = Color(gcol.r, gcol.g, gcol.b, 1.0)
			pl.energy = 1.25 if is_torch_like else 0.65
			var rad: float = float(m.get("glow_r", 96.0))
			pl.texture_scale = (rad * 2.0) / 128.0
			pl.position = tile_to_world_center(tx, ty)
			light_container.add_child(pl)
			_light_nodes[key] = pl


func world_to_tile(wpos: Vector2) -> Vector2i:
	return Vector2i(int(floor(wpos.x / float(TILE_SIZE))), int(floor(wpos.y / float(TILE_SIZE))))


func tile_to_world_center(tx: int, ty: int) -> Vector2:
	return Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))


## 挖掘指定格子：检查镐力门槛、累加裂纹、发射噪音、破碎后触发掉落信号
func damage_tile(tx: int, ty: int, dmg: float, pick_power: int, emit_noise_r: float = 64.0) -> Dictionary:
	if not destructible or not in_bounds(tx, ty):
		return {"hit": false, "broken": false}
	var tid: int = get_tile(tx, ty)
	if tid == T_EMPTY or not TILE_META.has(tid):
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

	if cur_d >= max_hp:
		var drop_id: String = str(m.get("drop", ""))
		set_tile(tx, ty, T_EMPTY)
		blocks_mined_count += 1
		Fx.play_vfx(self, "poof", wpos, 0.30, 0.0, false, false, 9)
		tile_mined.emit(tx, ty, tid, wpos)
		return {"hit": true, "broken": true, "tile_id": tid, "drop": drop_id, "pos": wpos}
	else:
		_damage_map[key] = cur_d
		var ratio: float = clampf(cur_d / maxf(1.0, max_hp), 0.0, 0.99)
		var stage: int = clampi(int(floor(ratio * 4.0)), 0, 3)
		crack_layer.set_cell(Vector2i(tx, ty), 0, Vector2i(stage, 3))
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
				if tid == T_EMPTY or tid == T_BEDROCK or tid == T_MANOR_BRICK:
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
		var tile_rect := Rect2(Vector2(tx * TILE_SIZE, ty * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
		if tile_rect.intersects(player_rect_world):
			return false
	# Supported if background wall exists OR any 4-neighbor foreground tile is non-empty
	if get_bg(tx, ty) != BG_NONE:
		return true
	for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		if get_tile(tx + off.x, ty + off.y) != T_EMPTY:
			return true
	return false
