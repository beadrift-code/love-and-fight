extends RefCounted
## The survey, silhouettes and tactical vision use the excavated foreground.
## This pass is installed on regular mines only. A lamp never obscures a close landing.
const RADIUS := 20
const SIDE := RADIUS * 2 + 1
var _center := TileWorld.NO_WALL
var _revision := -1
var _mask: Image
var _texture: ImageTexture
var lamp := true
var carrying_flame := false
var observer := Vector2.ZERO
var reveal_radius := 12.0
var signature := 1.0

func update(world: TileWorld, eye: Vector2, strength: float, flame: bool) -> void:
	observer = eye
	carrying_flame = flame
	reveal_radius = 13.0 if flame else (10.5 + minf(5.5, strength * 8.0) if lamp else 5.0)
	signature = 1.16 if flame else (1.0 + minf(0.2, strength * 0.25) if lamp else 0.61)
	if DisplayServer.get_name() == "headless": return
	var mat := world._light_sprite.material as ShaderMaterial
	var origin := world.world_to_tile(eye)
	mat.set_shader_parameter("eye",world.to_local(eye) / TileWorld.TILE_SIZE)
	mat.set_shader_parameter("reach",reveal_radius)
	if origin == _center and world.terrain_revision == _revision: return
	_center = origin
	_revision = world.terrain_revision
	if _mask == null:
		_mask = Image.create(SIDE,SIDE,false,Image.FORMAT_R8)
	_mask.fill(Color.BLACK)
	var start := world.tile_to_world_center(origin.x,origin.y)
	for dy in range(-RADIUS,RADIUS+1):
		var end := floori(sqrt(float(RADIUS*RADIUS - dy*dy)))
		for dx in range(-end,end+1):
			var offset := Vector2i(dx,dy)
			var blocked := world.first_wall(start,start + Vector2(offset * TileWorld.TILE_SIZE))
			if blocked == TileWorld.NO_WALL or blocked == origin + offset:
				_mask.set_pixel(dx+RADIUS,dy+RADIUS,Color.WHITE)
	if _texture == null:
		_texture = ImageTexture.create_from_image(_mask)
		mat.set_shader_parameter("sight",_texture)
	else:
		_texture.update(_mask)
	mat.set_shader_parameter("sight_origin", Vector2(origin - Vector2i(RADIUS,RADIUS)))

func surveys(world: TileWorld, origin: Vector2i, at: Vector2i) -> bool:
	if _mask != null and origin == _center and world.terrain_revision == _revision:
		var offset := at-origin+Vector2i(RADIUS,RADIUS)
		if Rect2i(0,0,SIDE,SIDE).has_point(offset): return _mask.get_pixelv(offset).r > 0.5
	var first := world.first_wall(world.tile_to_world_center(origin.x,origin.y), world.tile_to_world_center(at.x,at.y))
	return first == TileWorld.NO_WALL or first == at

func sees(world: TileWorld, point: Vector2, extra_tiles := 0.0) -> bool:
	return observer.distance_squared_to(point) <= pow((reveal_radius+extra_tiles)*TileWorld.TILE_SIZE,2) \
		and world.first_wall(observer,point) == TileWorld.NO_WALL
