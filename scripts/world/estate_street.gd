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
const RIDGE := [21,21,20,18,16,14,12,11,9,8,6,5,4,3,2,1]
const STOREY := 4
const AUCTION_DOOR := Vector2i(24, 2)
const GATEHOUSE_DOOR := Vector2i(18, 0)
const ACCOUNTS_DOOR := Vector2i(22, 1)
# Left/right tile edges and height in storeys. The same coordinates drive art and collision.
const DECKS := [Vector3i(16,33,1), Vector3i(17,31,2), Vector3i(43,55,1)]
# Upper landing, floor, and horizontal direction toward the foot of the stair.
const STAIRS := [Vector3i(33,1,1), Vector3i(28,2,-1), Vector3i(55,1,1)]
const FRONTS := preload("res://assets/sprites/furniture/estate_buildings.png")
const GUILDHALL := preload("res://assets/sprites/furniture/estate_guildhall.png")
const SKYLINE := preload("res://assets/sprites/backgrounds/estate_skyline.png")
const BOUNDARY := preload("res://assets/sprites/furniture/estate_boundary.png")
const GATE := preload("res://assets/sprites/furniture/estate_gate.png")
const FITTINGS := preload("res://assets/sprites/furniture/estate_fittings.png")
const WORKERS := preload("res://assets/sprites/characters/estate_workers.png")
const SMOKE := preload("res://assets/sprites/furniture/estate_chimney.png")
const SCENERY_MATERIAL := preload("res://scripts/effects/materials/estate_background.tres")
const ACTOR_MATERIAL := preload("res://scripts/effects/materials/street_actor.tres")
const TILE := TileWorld.TILE_SIZE
enum Fitting { WELL, COACH, BOARD, CARGO, CAGE, RACK }

var walker: PlayerSide
var _stairs: Dictionary[StaticBody2D, bool] = {}
var _rear_street := Node2D.new()
var _half_domain: float
var _square_worker: Sprite2D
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
		wall.material = SCENERY_MATERIAL
		wall.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wall.region_enabled = true
		wall.region_rect = Rect2(0, 0, (span.y - span.x) * TILE, BOUNDARY.get_height())
		wall.centered = false
		wall.position = Vector2(span.x * TILE, floor_y - BOUNDARY.get_height())
		wall.z_index = -8
		add_child(wall)
	var hall := _sprite(self, GUILDHALL, Vector2i.ONE, 0, Vector2(23 * TILE, floor_y), -4)
	hall.self_modulate = Color("#eee5e2")
	for deck: Vector3i in DECKS:
		_balcony(deck.x*TILE, deck.y*TILE, floor_y-deck.z*STOREY*TILE)
	for landing: Vector3i in STAIRS:
		_stair(Vector2(landing.x*TILE,floor_y-landing.y*STOREY*TILE),landing.z)
	for shop: Dictionary in SHOPS:
		var facade := _sprite(self, FRONTS, Vector2i(3, 2), shop.front, Vector2(shop.x * TILE, floor_y), -3)
		facade.self_modulate = Color("#e7e2e5")
	_sprite(self, GATE, Vector2i(3, 1), 0, Vector2((WEST_GATE_X-7) * TILE, floor_y), -5)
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
	_square_worker = _sprite(self,WORKERS,Vector2i(4,2),0,Vector2(0,floor_y),-1)
	_porter = _sprite(self, WORKERS, Vector2i(4, 2), 4, Vector2(0, floor_y), -1)
	_hauler = _sprite(self, WORKERS, Vector2i(4, 2), 0, Vector2(0, floor_y), -1)
	_process(0.0)


static func shop_rise(shop: Dictionary) -> int:
	return STOREY * TILE if shop.id == "furniture" else 0


static func door_feet(door: Vector2i, ground_row: int) -> Vector2:
	return Vector2(door.x, ground_row-door.y*STOREY)*TILE


func _balcony(left: int, right: int, y: int) -> void:
	var rail := Node2D.new()
	rail.position = Vector2(left,y)
	rail.z_index = -1
	add_child(rail)
	var width := right-left
	rail.draw.connect(func():
		rail.draw_rect(Rect2(0,-15,width,2),Color("#927e67"))
		rail.draw_rect(Rect2(0,1,width,5),Color("#534447"))
		for x in range(0,width,12):
			rail.draw_rect(Rect2(x,-14,2,15),Color("#5c534f"))
			if x%48 == 0:
				rail.draw_rect(Rect2(x-1,-17,4,3),Color("#b9976e"))
				rail.draw_line(Vector2(x,12),Vector2(x+12,4),Color("#594843"),3))


func _stair(top: Vector2, direction: int) -> void:
	var run := Vector2(8*TILE*direction,STOREY*TILE)
	var stair := StaticBody2D.new()
	stair.position = top
	stair.z_index = -1
	stair.collision_layer = 2
	stair.collision_mask = 0
	add_child(stair)
	_stairs[stair] = false
	var surface := CollisionShape2D.new()
	var tread := RectangleShape2D.new()
	tread.size = Vector2(run.length(),4)
	surface.shape = tread
	surface.rotation = atan(run.y/run.x)
	surface.position = run/2 + Vector2.DOWN.rotated(surface.rotation)*2
	surface.one_way_collision = true
	stair.add_child(surface)
	# Matching brass keycap under the newel arrow, only on approach.
	var climb := Node2D.new()
	climb.position=run+Vector2(0,-5)
	climb.visible=false
	stair.add_child(climb)
	climb.draw.connect(func():
		climb.draw_rect(Rect2(-6,-4,12,9),Color("#332434"))
		climb.draw_rect(Rect2(-6,-4,12,9),Color("#bf8754"),false)
		var ink := Color("#ffe59d")
		for side in [-1,1]:
			climb.draw_rect(Rect2(side*3,-2,1,4),ink)
			climb.draw_rect(Rect2(side*2,2,1,1),ink)
			climb.draw_rect(Rect2(side,1,1,1),ink)
		climb.draw_rect(Rect2(0,0,1,1),ink))
	stair.set_meta("climb_key",climb)
	stair.draw.connect(func():
		stair.draw_line(Vector2(0,5),run+Vector2(0,5),Color("#4e3e40"),5)
		for i in range(16):
			var step := Vector2(i*8*direction,i*4)
			stair.draw_rect(Rect2(step+Vector2(mini(0,8*direction),0),Vector2(9,4)),Color("#85664e"))
			stair.draw_rect(Rect2(step+Vector2(mini(0,8*direction),0),Vector2(9,1)),Color("#c4a482"))
			if i%4==0: stair.draw_rect(Rect2(step-Vector2(0,16),Vector2(2,18)),Color("#78685b"))
		stair.draw_line(Vector2(0,-16),run-Vector2(0,16),Color("#a78c6c"),2)
		# Brass up-arrow plaque on the newel, also visible outside the tutorial.
		var plate := run - Vector2(0,18)
		stair.draw_rect(Rect2(plate-Vector2(7,8),Vector2(14,16)),Color("#332434"))
		stair.draw_rect(Rect2(plate-Vector2(6,7),Vector2(12,14)),Color("#bf8754"),false)
		stair.draw_rect(Rect2(plate-Vector2(1,4),Vector2(2,9)),Color("#ffe59d"))
		for i in 4:
			for side in [-1,1]:
				stair.draw_rect(Rect2(plate+Vector2(side*i-1,i-4),Vector2(2,2)),Color("#ffe59d")))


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
	if texture == WORKERS:
		sprite.material = ACTOR_MATERIAL
	elif texture == FRONTS or texture == GUILDHALL or texture == GATE or texture == FITTINGS:
		sprite.material = SCENERY_MATERIAL
	parent.add_child(sprite)
	return sprite


func near_stair_foot() -> bool:
	if not is_instance_valid(walker): return false
	for stair in _stairs:
		var at_floor := walker.position.y >= stair.position.y + STOREY*TILE - 1.0
		var key: Node2D = stair.get_meta("climb_key")
		if at_floor and key.global_position.distance_to(walker.global_position) < 78.0:
			return true
	return false


# Ignore only the ramp at the current street level. Never disable the
# horizontal landing beneath the player, including on the upper switchback.
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(walker): return
	var up := Input.is_action_pressed("move_up") or UiFeedback.pad_button(JOY_BUTTON_DPAD_UP) or UiFeedback.pad_axis(JOY_AXIS_LEFT_Y) < -0.5
	for stair in _stairs:
		var at_floor := walker.position.y >= stair.position.y + STOREY*TILE - 1.0
		var bypass := at_floor and not up
		var key: Node2D = stair.get_meta("climb_key")
		key.visible = at_floor and UiFeedback.active_pad<0 and key.global_position.distance_to(walker.global_position)<78.0
		if bypass == _stairs[stair]: continue
		_stairs[stair] = bypass
		if bypass:
			walker.add_collision_exception_with(stair)
		else:
			walker.remove_collision_exception_with(stair)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		_rear_street.position.x = roundf(_half_domain + (camera.get_screen_center_position().x - _half_domain) * 0.52)
	_chimney.frame = int(_time * 3.0) % 6
	_square_worker.visible=GameState.Journal.town()>=3
	if _square_worker.visible: _walk_shift(_square_worker,0,73,86,14,_time)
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
