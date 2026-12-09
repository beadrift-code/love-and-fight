extends Node2D
## Public buildings and street activity stand behind the walkable terrain and residents.

const SHOPS := [
	{"x": 34, "front": 0, "id": "smith", "npc": "npc_smith", "name": "巴林军械维修铺", "map_name": "铁匠铺"},
	{"x": 50, "front": 1, "id": "furniture", "npc": "npc_carpenter", "name": "薇尔莉特家具地产行", "map_name": "木作行"},
	{"x": 66, "front": 2, "id": "alchemy", "npc": "npc_alchemist", "name": "鸦羽炼金黑市铺", "map_name": "炼金铺"},
]
const COACH_X := 135.0
const SHAFT_X := 154.5
const WEST_GATE_X := 21
const FRONTS := preload("res://assets/sprites/furniture/estate_buildings.png")
const SKYLINE := preload("res://assets/sprites/backgrounds/estate_skyline.png")
const BOUNDARY := preload("res://assets/sprites/furniture/estate_boundary.png")
const GATE := preload("res://assets/sprites/furniture/estate_gate.png")
const FITTINGS := preload("res://assets/sprites/furniture/estate_fittings.png")
const WORKERS := preload("res://assets/sprites/characters/estate_workers.png")
const SMOKE := preload("res://assets/sprites/furniture/estate_chimney.png")
const TILE := TileWorld.TILE_SIZE
enum Fitting { WELL, COACH, BOARD, CARGO, CAGE, RACK }

var _rear_street := Node2D.new()
var _half_domain: float
var _porter: Sprite2D
var _hauler: Sprite2D
var _chimney: Sprite2D
var _time := 0.0


func build(map_width: int, ground_row: int) -> void:
	var floor_y := ground_row * TILE
	_half_domain = map_width * TILE * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rear_street.z_index = -18
	_rear_street.position.y = floor_y + 40
	_rear_street.modulate = Color(0.90, 0.84, 0.94, 0.74)
	add_child(_rear_street)
	# Mirrored ends join the cut rooftops when the player uses the wide camera.
	for copy in range(-1, 2):
		var houses := _sprite(_rear_street, SKYLINE, Vector2i.ONE, 0, Vector2(copy * SKYLINE.get_width(), 0), 0)
		houses.flip_h = copy != 0

	for span: Vector2i in [Vector2i(25, 82), Vector2i(120, 171)]:
		var wall := Sprite2D.new()
		wall.texture = BOUNDARY
		wall.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wall.region_enabled = true
		wall.region_rect = Rect2(0, 0, (span.y - span.x) * TILE, BOUNDARY.get_height())
		wall.centered = false
		wall.position = Vector2(span.x * TILE, floor_y - BOUNDARY.get_height())
		wall.z_index = -8
		add_child(wall)
	for shop: Dictionary in SHOPS:
		var facade := _sprite(self, FRONTS, Vector2i(3, 2), shop.front, Vector2(shop.x * TILE, floor_y), -3)
		facade.self_modulate = Color(0.79, 0.81, 0.87)
	_sprite(self, GATE, Vector2i(3, 1), 0, Vector2(WEST_GATE_X * TILE, floor_y), -3)
	for x in [28, 79, 141]:
		_sprite(self, GATE, Vector2i(3, 1), 1, Vector2(x * TILE, floor_y), -2)
	_sprite(self, GATE, Vector2i(3, 1), 2, Vector2(170 * TILE, floor_y), -3)
	_sprite(self, FRONTS, Vector2i(3, 2), 3, Vector2(100.6 * TILE, floor_y), -9)
	_sprite(self, FRONTS, Vector2i(3, 2), 4, Vector2((COACH_X - 3) * TILE, floor_y), -3)
	# The open hoist bay lies to the right of the winding house's centre.
	_sprite(self, FRONTS, Vector2i(3, 2), 5, Vector2((SHAFT_X - 2.2) * TILE, floor_y), -3)

	_sprite(self, FITTINGS, Vector2i(3, 2), Fitting.WELL, Vector2(77 * TILE, floor_y), -1)
	_sprite(self, FITTINGS, Vector2i(3, 2), Fitting.BOARD, Vector2(122.3 * TILE, floor_y), -1)
	_sprite(self, FITTINGS, Vector2i(3, 2), Fitting.COACH, Vector2(COACH_X * TILE, floor_y), -1)
	_sprite(self, FITTINGS, Vector2i(3, 2), Fitting.CARGO, Vector2(146 * TILE, floor_y), -1)
	_sprite(self, FITTINGS, Vector2i(3, 2), Fitting.CAGE, Vector2(SHAFT_X * TILE, floor_y), -1)
	_sprite(self, FITTINGS, Vector2i(3, 2), Fitting.RACK, Vector2(161 * TILE, floor_y), -1)
	_chimney = _sprite(self, SMOKE, Vector2i(6, 1), 0, Vector2(SHOPS[0].x * TILE - 67, floor_y - 176), -4)
	_porter = _sprite(self, WORKERS, Vector2i(4, 2), 4, Vector2(0, floor_y), -1)
	_hauler = _sprite(self, WORKERS, Vector2i(4, 2), 0, Vector2(0, floor_y), -1)
	_process(0.0)


func _sprite(parent: Node2D, texture: Texture2D, frames: Vector2i, index: int, feet: Vector2, depth: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = frames.x
	sprite.vframes = frames.y
	sprite.frame = index
	var frame_size := texture.get_size() / Vector2(frames)
	sprite.centered = false
	sprite.offset = Vector2(-frame_size.x / 2, -frame_size.y)
	sprite.position = feet.round()
	sprite.z_index = depth
	parent.add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		_rear_street.position.x = roundf(_half_domain + (camera.get_screen_center_position().x - _half_domain) * 0.52)
	_chimney.frame = int(_time * 3.0) % 6
	_walk_shift(_porter, 1, 41.5, 47.0, 19.0, _time + 2.0)
	_walk_shift(_hauler, 0, 143.0, 150.2, 16.0, _time + 4.0)


func _walk_shift(worker: Sprite2D, row: int, from_tile: float, to_tile: float, speed: float, elapsed: float) -> void:
	var distance := (to_tile - from_tile) * TILE
	var travel := distance / speed
	var half_cycle := travel + 2.0
	var phase := fmod(elapsed, half_cycle * 2.0)
	var returning := phase >= half_cycle
	var progress := fmod(phase, half_cycle)
	var offset_x := minf(progress * speed, distance)
	worker.position.x = roundf(from_tile * TILE + (distance - offset_x if returning else offset_x))
	worker.flip_h = returning
	worker.frame_coords = Vector2i(int(progress * 5.0) % 4 if progress < travel else 0, row)
