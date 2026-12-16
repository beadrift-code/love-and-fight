extends RefCounted
## Pick natural, sealed basins. Keep all existing routes, ores, footings and
## set pieces intact. A thin wall facing a lower cave makes a good outlet.
const ROCK := [TileWorld.T_DIRT,TileWorld.T_STONE,TileWorld.T_MOSS_COBBLE,TileWorld.T_FUNGAL_ROCK,TileWorld.T_ABYSS_OBSIDIAN]
const BANDS := [Vector2i(17,54),Vector2i(64,115),Vector2i(123,172)]

static func fill(raid: AbyssRaidScene, fluid, layout_seed: int) -> void:
	var w := raid.tile_world
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed ^ 0x528c
	var protected: Array[Rect2i] = []
	for site in raid.chests + raid.dart_traps + raid.extractions + raid.blessing_altars + raid._boss_gates.values():
		protected.append(Rect2i(w.world_to_tile(site.pos)-Vector2i(3,4),Vector2i(7,8)))
	for door in raid.locked_doors+raid.red_card_doors+raid.puzzle_vaults:
		var at := w.world_to_tile(door.get("gate_pos",door.get("pos")))
		protected.append(Rect2i(at-Vector2i(4,10),Vector2i(16,14)))
	for body in raid.entity_layer.get_children():
		if body is Node2D: protected.append(Rect2i(w.world_to_tile(body.position)-Vector2i(1,2),Vector2i(3,4)))
	for tier in 3:
		var band: Vector2i = BANDS[tier]
		var choices: Array = []
		_shelf(raid,fluid,tier,protected,layout_seed)
		_ponds(raid,fluid,tier,protected)
		for y in range(band.x,band.y):
			for x in range(5,151):
				if not w.is_solid(x-1,y) or not w.is_solid(x,y+1): continue
				if raid._is_in_safe_zone(x,y): continue
				for height in [3,2]:
					var r := Rect2i(x,y-height+1,rng.randi_range(5,9),height)
					if not _fits(w,r): continue
					var access := 0
					for i in range(r.position.x,r.end.x):
						if not w.is_solid(i,r.position.y-1): access+=1
						if not w.is_solid(i,r.end.y+1): access+=2
						if raid._is_in_safe_zone(i,y) or raid._is_in_safe_zone(i,r.position.y): access=-100
					for i in [x-2,r.end.x+1]:
						if not w.is_solid(i,y) and not w.is_solid(i,y-1): access+=8
					if access<2 or protected.any(func(area):return area.intersects(r)): continue
					choices.append([access+height*2+rng.randf_range(0,5)+(9 if tier==2 and r.size.x>=8 else 0),r])
					break
		choices.sort_custom(func(a,b):return a[0]>b[0])
		var count := 0
		var paired := false
		for choice in choices:
			var r: Rect2i = choice[1]
			if protected.any(func(area):return area.intersects(r)): continue
			var hot := tier==2 and count%4!=3
			var divide := -1
			if hot and not paired and r.size.x>=7:
				var mid := r.position.x+3
				if w.is_solid(mid,r.position.y) and w.is_solid(mid,r.end.y-1) and w.is_solid(mid,r.position.y+1):
					divide = mid
					paired = true
			for x in range(r.position.x,r.end.x):
				if x==divide: continue
				var start := r.position.y
				var edge := mini(x-r.position.x,r.end.x-1-x)
				var bottom := r.end.y
				if edge==0 and r.size.y>2 and w.is_solid(x,bottom-1): bottom-=1
				for y in range(start,bottom):
					w.set_tile(x,y,TileWorld.T_EMPTY)
					fluid.set_level(Vector2i(x,y),(-1 if hot and x>divide else 1)*(49 if y==start else 64))
			protected.append(r.grow(6))
			fluid.basins.append(r)
			count+=1
			if count==6: break

static func _fits(w: TileWorld,r: Rect2i) -> bool:
	for y in range(r.position.y,r.end.y):
		if not w.is_solid(r.position.x-1,y) or not w.is_solid(r.end.x,y): return false
	for x in range(r.position.x,r.end.x):
		if w.get_tile(x,r.end.y) not in ROCK: return false
		for y in range(r.position.y,r.end.y):
			var id := w.get_tile(x,y)
			if id==TileWorld.T_EMPTY: continue
			if id not in ROCK: return false
			# Never cut the floor out from under a path. Where a pool opens
			# to air, only occupy naturally empty spaces.
			if not w.is_solid(x,y-1): return false
	return true

## Fill only naturally enclosed, open-topped hollows. Reject a connection
## to any shaft, landmark, constructed room or previously placed pocket.
static func _ponds(raid: AbyssRaidScene,fluid,tier: int,protected: Array[Rect2i]) -> void:
	var w := raid.tile_world
	var band: Vector2i = BANDS[tier]
	var count := 0
	for y in range(band.x,band.y):
		for x in range(5,150):
			if w.get_tile(x,y)!=0 or w.get_tile(x-1,y) not in ROCK: continue
			if w.get_tile(x,y-1)!=0 or raid._is_in_safe_zone(x,y): continue
			var queue := [Vector2i(x,y)]
			var wet := {}
			var bounds := Rect2i(x,y,1,1)
			while not queue.is_empty() and wet.size()<=38:
				var p: Vector2i = queue.pop_back()
				if wet.has(p) or p.y<y: continue
				var id := w.get_tile(p.x,p.y)
				if id in ROCK or (id>=TileWorld.T_ORE_COPPER and id<=TileWorld.T_ORE_BLOODSTONE): continue
				if id!=0 or p.y>y+3 or p.x<x-2 or p.x>x+12 or raid._is_in_safe_zone(p.x,p.y):
					wet.clear()
					break
				wet[p] = true
				bounds = bounds.merge(Rect2i(p,Vector2i.ONE))
				for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
					queue.append(p+d)
			if wet.size()<4 or wet.size()>38 or bounds.size.x<3: continue
			if protected.any(func(area):return area.intersects(bounds)): continue
			for p: Vector2i in wet:
				fluid.set_level(p,(-1 if tier==2 else 1)*(45 if p.y==y else 64))
			protected.append(bounds.grow(4))
			fluid.basins.append(bounds)
			count+=1
			if count>=4: return

## A perched travertine lip extending from an existing rock shelf. Leave
## headroom for a jump underneath it. Never cover ropes or a set piece.
static func _shelf(raid: AbyssRaidScene,fluid,tier: int,protected: Array[Rect2i],layout_seed: int) -> void:
	var w := raid.tile_world
	var hall: Vector4i = preload("res://scripts/world/mine_galleries.gd").HALLS[tier]
	var rock: int = ROCK[2+tier]
	for side in 2:
		var d := 1 if (layout_seed+side+tier)%2==0 else -1
		for inset in range(2,9):
			var x := hall.x-d*(hall.z-inset)
			var y := hall.y-6
			if w.get_tile(x,y) not in ROCK: continue
			for span: int in [10,8,6]:
				var area := Rect2i(mini(x,x+span*d),y-3,span+1,5)
				if protected.any(func(rect):return rect.intersects(area)): continue
				var valid := true
				for i in range(span+1):
					var col := x+i*d
					if raid._is_in_safe_zone(col,y) or raid._is_in_safe_zone(col,y-3): valid=false
					for row in range(y-3,y+1):
						var id := w.get_tile(col,row)
						if id!=0 and not (row==y and id in ROCK): valid=false
				if not valid: continue
				var split := 4 if tier==2 and span>=8 else -1
				for i in range(span+1):
					var col := x+i*d
					w.set_tile(col,y,rock)
					if i==0 or i==span or i==split:
						w.set_tile(col,y-1,rock)
						w.set_tile(col,y-2,rock)
						continue
					var signum := -1 if tier==2 and i>split else 1
					var lip := i==1 or (i==span-1 and span>=8)
					if lip: w.set_tile(col,y-1,rock)
					else: fluid.set_level(Vector2i(col,y-1),signum*64)
					fluid.set_level(Vector2i(col,y-2),signum*43)
				protected.append(area.grow(2))
				fluid.basins.append(Rect2i(area.position+Vector2i.ONE,Vector2i(span-1,2)))
				return
