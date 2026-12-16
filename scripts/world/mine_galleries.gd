extends RefCounted
## Main crossings before vaults, routes and encounters are installed.
## Centre, traversable sill, half-span, crown height (in tiles).
const HALLS := [Vector4i(58,31,20,17), Vector4i(106,115,24,19), Vector4i(80,150,25,23)]
const ROCK := [TileWorld.T_MOSS_COBBLE, TileWorld.T_FUNGAL_ROCK, TileWorld.T_ABYSS_OBSIDIAN]
const NAMES := ["hanging_garden","lantern_grotto","ember_caldera"]

static func plan(world: TileWorld, layout_seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = layout_seed ^ 0x4c73
	noise.frequency = .125
	noise.fractal_octaves = 3
	for tier in HALLS.size():
		var hall: Vector4i = HALLS[tier]
		for dx in range(-hall.z,hall.z+1):
			var x := hall.x+dx
			var u := float(dx)/hall.z
			var arch := sqrt(maxf(0.,1.-u*u))
			var ripple := noise.get_noise_2d(x,hall.y)
			var high := float(hall.w)*arch
			match tier:
				0: high *= .91+.09*sin(5.*u)
				1: high *= .85-.15*cos(u*8.) # A saddle between two chimneys.
				2: high *= .68+.32*pow(1.-absf(u),.6)
			var tooth := maxi(0,roundi(4.*noise.get_noise_2d(x*2.4,hall.y+38)))
			var roof := hall.y-clampi(roundi(high+ripple*3.)-tooth,5,hall.w+1)
			var lip := hall.y+roundi(1.45*noise.get_noise_2d(x*.6,hall.y-25))
			# Do not plug a pre-existing shaft. Leaves a drop-through span
			# over hollows and solid footings wherever the ledge meets rock.
			for y in range(roof,lip):
				world.natural_cuts[Vector2i(x,y)] = TileWorld.T_EMPTY
			if world.is_solid(x,lip) or world.is_solid(x,lip+1):
				world.natural_cuts[Vector2i(x,lip)] = ROCK[tier]
			else:
				world.natural_cuts[Vector2i(x,lip)] = TileWorld.T_PLATFORM
			# Broken natural shelves along the sides. Keep the central vista open.
			if abs(dx)>hall.z-7 and lip-roof>11:
				world.natural_cuts[Vector2i(x,hall.y-6)] = ROCK[tier]
				if abs(dx)>hall.z-4: world.natural_cuts[Vector2i(x,hall.y-5)] = ROCK[tier]
			elif abs(dx)>=8 and abs(dx)<=12 and lip-roof>14:
				world.natural_cuts[Vector2i(x,hall.y-9 if dx<0 else hall.y-7)] = TileWorld.T_PLATFORM

static func reserve(world: TileWorld, foot: Vector2) -> void:
	var pos := world.world_to_tile(foot)
	for x in range(pos.x-1,pos.x+2):
		for y in range(pos.y-3,pos.y+2):
			world.natural_cuts.erase(Vector2i(x,y))

static func excavate(world: TileWorld) -> void:
	var cuts := world.natural_cuts
	world.natural_cuts = {}
	for cell: Vector2i in cuts:
		if world.get_tile(cell.x,cell.y) in [TileWorld.T_BEDROCK,TileWorld.T_ROPE,TileWorld.T_LANTERN,TileWorld.T_TORCH]: continue
		world.set_tile(cell.x,cell.y,cuts[cell])

static func bind(ink: ShaderMaterial) -> void:
	var openings := PackedVector4Array()
	for hall: Vector4i in HALLS:
		openings.append(Vector4(hall))
	ink.set_shader_parameter("openings",openings)
