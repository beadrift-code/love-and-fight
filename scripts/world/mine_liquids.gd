extends Node2D
## Finite-volume cellular solver. 64 units fill one tile. Water is positive,
## lava negative. Only changed cells and their face neighbours wake up.
const FULL := 64
const STEP := 1.0/24.0
const SIDES := [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]
var world: TileWorld
var basins: Array[Rect2i] = []
var levels: Dictionary[Vector2i,int] = {}
var _active: Dictionary[Vector2i,bool] = {}
var _pressure := {}
var _time := 0.0
var _tick := 0
var _view
var _audio_until := {}
var reacted := 0

func install(map: TileWorld) -> void:
	world = map
	world.liquids = self
	world.add_child(self)
	world.topology_changed.connect(_terrain)


# Read the final solid mask after deferred world generation. During generation
# set_tile does not emit topology_changed, even for newly carved pockets.
func present() -> void:
	if DisplayServer.get_name()!="headless":
		_view = preload("res://scripts/world/mine_ripples.gd").new()
		add_child(_view)
		_view.setup(world)
		for p: Vector2i in levels: _view.paint(p,levels[p])

func bind_reflections(material: ShaderMaterial) -> void:
	if _view==null: return
	material.set_shader_parameter("fluids",_view.tex)
	material.set_shader_parameter("illumination",world._light_map_tex)


func level(p: Vector2i) -> int:
	return levels.get(p,0)

func _wake(p: Vector2i) -> void:
	if levels.has(p): _active[p] = true
	_pressure[p] = true
	for d: Vector2i in SIDES:
		if levels.has(p+d): _active[p+d] = true

func set_level(p: Vector2i, v: int) -> void:
	var before := level(p)
	if v==before: return
	assert(absi(v)<=FULL)
	if v==0: levels.erase(p)
	else: levels[p] = v
	_wake(p)
	if _view!=null: _view.paint(p,v)
	# Quantise brightness so tiny ripples don't invalidate the light map.
	if _strength(before)!=_strength(v):
		if _strength(v)==0: world.liquid_lights.erase(p)
		else:
			var tint := Color(1.35,.58,.19)
			world.liquid_lights[p] = tint*(1.0 if absi(v)>=24 else .57)
		world._dirty_lighting(p)

func _strength(v: int) -> int:
	return 2 if v<=-24 else (1 if v<=-4 else 0)

func _terrain(p: Vector2i) -> void:
	if world.is_solid(p.x,p.y) and levels.has(p):
		# Push displaced volume towards the nearest free surface, never
		# through a wall. A completely sealed pocket absorbs the excess.
		var left := level(p)
		set_level(p,0)
		var queue := [p]
		var seen := {p:true}
		while left!=0 and not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			for d: Vector2i in SIDES:
				var next := cell+d
				if seen.has(next) or world.is_solid(next.x,next.y): continue
				seen[next] = true
				var other := level(next)
				if other*left<0: continue
				var give := signi(left)*mini(absi(left),FULL-absi(other))
				set_level(next,other+give)
				left-=give
				if left==0: break
				queue.append(next)
	_wake(p)

func _physics_process(delta: float) -> void:
	_time+=delta
	while _time>=STEP:
		_time-=STEP
		step()

func step() -> void:
	_tick+=1
	if _active.is_empty(): return
	var todo := _active.keys()
	_active.clear()
	# Bottom first. Material falling into the next row can't fall twice.
	todo.sort_custom(func(a: Vector2i,b: Vector2i):
		if a.y!=b.y: return a.y>b.y
		return a.x>b.x if _tick%2 else a.x<b.x)
	for p: Vector2i in todo:
		var v := level(p)
		if v==0: continue
		if v<0 and _tick%3:
			_active[p]=true
			continue
		var below := p+Vector2i.DOWN
		if _transfer(p,below,true): continue
		var dir := Vector2i.RIGHT if (p.y+_tick)%2 else Vector2i.LEFT
		_transfer(p,p+dir,false)
		if level(p)!=0: _transfer(p,p-dir,false)
	if _active.is_empty() or _tick%12==0: _balance_columns()

# Displace fluid through submerged bends. Only a continuous chain of FULL
# cells can transmit head. Transfer between exposed surfaces, never diagonally
# across rock or between different liquids.
func _balance_columns() -> void:
	var pending := _pressure
	_pressure = {}
	var seen := {}
	for origin: Vector2i in pending:
		for offset: Vector2i in [Vector2i.ZERO,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP]:
			var root := origin+offset
			var v := level(root)
			if absi(v)!=FULL or seen.has(root): continue
			var queue: Array[Vector2i] = [root]
			seen[root] = true
			var high := Vector2i.ZERO
			var low := Vector2i.ZERO
			var min_head := 2147483647
			var max_head := -2147483647
			while not queue.is_empty():
				var p := queue.pop_back() as Vector2i
				for d: Vector2i in SIDES:
					var other := p+d
					if seen.has(other): continue
					var units := level(other)
					if units==v:
						queue.append(other)
						seen[other] = true
					elif d==Vector2i.UP and units*v>=0 and not world.is_solid(other.x,other.y):
						var head := absi(units)-p.y*FULL
						if head<min_head:
							min_head=head
							low=other
						if head>max_head:
							max_head=head
							high=other if units!=0 else p
			if max_head-min_head<2 or high==low: continue
			var amount := mini(14 if v>0 else 5,(max_head-min_head)>>1)
			amount = mini(amount,mini(absi(level(high)),FULL-absi(level(low))))*signi(v)
			set_level(high,level(high)-amount)
			set_level(low,level(low)+amount)

func _transfer(p: Vector2i,q: Vector2i,fall: bool) -> bool:
	if world.is_solid(q.x,q.y): return false
	var a := level(p)
	var b := level(q)
	if a*b<0:
		_quench(p if a<0 else q,q if a<0 else p)
		return true
	var amount := mini(absi(a),FULL-absi(b)) if fall else mini(22 if a>0 else 12,(absi(a)-absi(b))>>1)
	if amount<=0: return false
	amount*=signi(a)
	set_level(q,b+amount)
	set_level(p,a-amount)
	if fall and absi(amount)>=6:
		if _view!=null: _view.fall(q,amount)
		if absi(b)<48 and (world.is_solid(q.x,q.y+1) or absi(level(q+Vector2i.DOWN))==FULL):
			event(q,"pour" if a>0 else "magma",.55)
	return fall

func _blocked(p: Vector2i) -> bool:
	if world.get_tile(p.x,p.y)!=TileWorld.T_EMPTY: return true
	var box := Rect2(Vector2(p*16),Vector2(16,16))
	for group in [&"player",&"enemy"]:
		for body in get_tree().get_nodes_in_group(group):
			if body.tile_world!=world or body.is_queued_for_deletion(): continue
			if box.intersects(Rect2(body.global_position-Vector2(10,36),Vector2(20,36))): return true
	return false

func _quench(hot: Vector2i,cold: Vector2i) -> void:
	var lava := -level(hot)
	var amount := mini(lava,level(cold))
	set_level(cold,level(cold)-amount)
	var crust := lava>=16 and amount>=8 and not _blocked(hot)
	set_level(hot,0 if crust else amount-lava)
	reacted+=1
	if crust: world.set_tile(hot.x,hot.y,TileWorld.T_STONE)
	event(hot,"steam",1.0)

func event(cell: Vector2i,cue: String,power: float) -> void:
	if _view==null: return
	var pos := world.tile_to_world_center(cell.x,cell.y)
	if not _view.nearby(pos): return
	_view.spray(pos,cue,power)
	if _audio_until.get(cue,0)>_tick: return
	_audio_until[cue]=_tick+(10 if cue in ["pour","magma"] else 5)
	AudioManager.play_sfx_at("sfx_cave_"+cue,pos,-6 if power>=.8 else -10,.09,330)

## Sample feet, trunk and head independently. Shallow films should not grant
## swimming, fall protection or full immersion damage.
func contact(feet: Vector2,height: float) -> int:
	var result := 0
	for i in 3:
		var pos := feet-Vector2(0,1.+i*(height-2.)*.5)
		var p := world.world_to_tile(pos)
		var v := level(p)
		if absi(v)<3 or (16.-fposmod(pos.y,16.))*4>absi(v): continue
		if result*v<0: return -1
		result+=signi(v)
	return result
