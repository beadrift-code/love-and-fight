extends RefCounted
## This texture describes occlusion, never distance falloff. Its padded
## rectangle follows the viewport, even when the camera stops at a map edge.
const RADIUS := 48 # half width for standalone mask probes without a camera
const STEPS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const FALLOFF := [.76,.52,.31,.16,.07,.025]
var _center := TileWorld.NO_WALL
var _revision := -1
var _mask: Image
var _texture: ImageTexture
var _region := Rect2i()
var strata: ShaderMaterial
var lamp := true
var carrying_flame := false
var observer := Vector2.ZERO
var reveal_radius := 12.0 # map survey only
var signature := 1.0

func update(world: TileWorld, eye: Vector2, strength: float, flame: bool) -> void:
	observer = eye
	carrying_flame = flame
	reveal_radius = 13.0 if flame else (10.5 + minf(5.5, strength * 8.0) if lamp else 5.0)
	signature = 1.16 if flame else (1.0 + minf(0.2, strength * 0.25) if lamp else 0.61)
	if DisplayServer.get_name() == "headless": return
	var mat := world._light_sprite.material as ShaderMaterial
	var origin := world.world_to_tile(eye)
	var depth := world.to_local(eye).y / TileWorld.TILE_SIZE
	mat.set_shader_parameter("eye_depth",depth)
	if strata: strata.set_shader_parameter("eye_depth",depth)
	var viewport := world.get_canvas_transform().affine_inverse()*world.get_viewport_rect()
	var area := Rect2i(world.world_to_tile(viewport.position),Vector2i((viewport.size/TileWorld.TILE_SIZE).ceil())+Vector2i.ONE)
	area = area.expand(origin).grow(FALLOFF.size()+1)
	if origin == _center and world.terrain_revision == _revision and _region.encloses(area): return
	_build_mask(world,origin,area.grow(3))
	if _texture==null or _texture.get_size()!=Vector2(_region.size):
		_texture = ImageTexture.create_from_image(_mask)
		mat.set_shader_parameter("sight",_texture)
		if strata: strata.set_shader_parameter("sight",_texture)
	else:
		_texture.update(_mask)
	mat.set_shader_parameter("sight_origin",Vector2(_region.position))
	if strata: strata.set_shader_parameter("sight_origin",Vector2(_region.position))

# Flood visible air up to the first surface. Trace only the expanding front:
# a large region of sealed stone costs no rays. Red is direct visibility,
# green is a rock face and blue is diffuse light turning a corner.
func _build_mask(world: TileWorld, origin: Vector2i, area := Rect2i()) -> void:
	_center = origin
	_revision = world.terrain_revision
	_region = area if area.has_area() else Rect2i(origin,Vector2i.ONE).grow(RADIUS)
	var size := _region.size
	if _mask==null or _mask.get_size()!=size:
		_mask = Image.create(size.x,size.y,false,Image.FORMAT_RGB8)
	_mask.fill(Color.BLACK)
	var seen := PackedByteArray()
	seen.resize(size.x*size.y)
	var front: Array[Vector2i] = []
	var start := world.tile_to_world_center(origin.x,origin.y)
	var queue: Array[Vector2i] = [origin]
	var cursor := 0
	var bounds := Rect2i(Vector2i.ZERO,size)
	while cursor<queue.size():
		var at := queue[cursor]
		cursor+=1
		var cell := at-_region.position
		if not bounds.has_point(cell): continue
		var index := cell.y*size.x+cell.x
		if seen[index]!=0: continue
		seen[index]=1
		var blocked := world.first_wall(start,world.tile_to_world_center(at.x,at.y))
		if blocked!=TileWorld.NO_WALL and blocked!=at: continue
		var solid := world.is_solid(at.x,at.y)
		_mask.set_pixelv(cell,Color(1,float(solid),1))
		front.append(cell)
		if not solid:
			for step: Vector2i in STEPS: queue.append(at+step)
	var begin := 0
	for intensity: float in FALLOFF:
		var stop := front.size()
		for i in range(begin,stop):
			var cell := front[i]
			var stone := _mask.get_pixelv(cell).g > .5
			for step: Vector2i in STEPS:
				var next := cell+step
				if not bounds.has_point(next) or _mask.get_pixelv(next).b > 0: continue
				var at := next+_region.position
				var solid := world.is_solid(at.x,at.y)
				if stone and not solid: continue
				var tile := world.get_tile(at.x,at.y)
				if tile >= TileWorld.T_ORE_COPPER and tile <= TileWorld.T_ORE_BLOODSTONE: continue
				_mask.set_pixelv(next,Color(0,float(solid),intensity))
				front.append(next)
		begin = stop

func surveys(world: TileWorld, origin: Vector2i, at: Vector2i) -> bool:
	if _mask!=null and origin==_center and world.terrain_revision==_revision and _region.has_point(at):
		return _mask.get_pixelv(at-_region.position).r>.5
	var first := world.first_wall(world.tile_to_world_center(origin.x,origin.y),world.tile_to_world_center(at.x,at.y))
	return first==TileWorld.NO_WALL or first==at

func luminance(world: TileWorld, point: Vector2) -> float:
	var at := world.world_to_tile(point)
	var c := world.get_tile_light_rgb(at.x,at.y)
	return c.r*.30+c.g*.55+c.b*.15

# Shuttering a lamp helps in darkness. A wandering beam, a torch or a
# brief flash can still expose a hunter standing in the open.
func exposure(world: TileWorld, chest: Vector2) -> float:
	if signature>=1.: return signature
	return lerpf(signature,1.06,smoothstep(.11,.48,luminance(world,chest)))

func sees(world: TileWorld, point: Vector2, extra_tiles := 0.0) -> bool:
	if world.first_wall(observer,point)!=TileWorld.NO_WALL: return false
	# Nearby hazards remain readable. Distant silhouettes depend on local
	# illumination, including a passing lantern or the flash of a strike.
	var close := (3.+extra_tiles)*TileWorld.TILE_SIZE
	return observer.distance_squared_to(point)<=close*close or luminance(world,point)>.16
