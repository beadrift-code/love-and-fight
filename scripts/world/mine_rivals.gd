extends Node2D
## One director per mine. Nothing in this node is saved or advanced in a boss arena.
const Crew := preload("res://scripts/world/mine_crew.gd")
const Scavenger := preload("res://scripts/entities/mine_scavenger.gd")
const CELL := TileWorld.TILE_SIZE
const FRAME := preload("res://assets/sprites/furniture/prop_mine_timber_frame.png")
const LAMP := preload("res://assets/sprites/furniture/furn_amber_lamp.png")
var raid: AbyssRaidScene
var world: TileWorld
var graph := AStar2D.new()
var _changed := Rect2i()
var _clock := 0.0
var _next := 0.0
var _lamp_tick := 0.0
var routes: Array[Dictionary] = []
var history: Array[Dictionary] = []
var _tracks: Array[Vector2] = []
var _deep_visited := false
var noise_crew := 0
var salvage: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func start(scene: AbyssRaidScene) -> void:
	raid = scene
	world = raid.tile_world
	z_index = 1
	rng.seed = raid.raid_seed ^ 0x4b9c7
	var floor_tier := raid._depth_tier_for_ty(raid.landing_tile().y)
	var count := rng.randi_range(floor_tier, floor_tier+1)
	if GameState.day < 6: count = 1
	elif GameState.day >= 9: count = mini(5,count+1)
	_build(Rect2i(2,3,world.width-4,world.height-4))
	world.topology_changed.connect(_schedule_update)
	var candidates: Array[Dictionary] = []
	for chest in raid.chests:
		if chest.get("city",false) or not available(chest): continue
		var foot: Vector2 = chest.pos
		var tile := world.world_to_tile(foot)
		var depth := raid._depth_tier_for_ty(tile.y)
		if depth < floor_tier or depth > floor_tier+1: continue
		var distance := float(absi(tile.x-raid.landing_tile().x)) + absf(tile.y-raid.landing_tile().y-20)
		# Choose by visible site type and approach, never by reading its sealed contents.
		var score := distance + rng.randf_range(0,17) - (13 if chest.cat=="high" else 0)
		candidates.append({"site":chest,"score":score,"depth":depth})
	candidates.sort_custom(func(a,b):return a.score<b.score)
	if floor_tier>=2 and GameState.day>=9:
		Crew.new().station(self,candidates,floor_tier)
	_deep_visited = floor_tier==3 or (not routes.is_empty() and routes[0].depth==3)
	for option in candidates:
		if routes.size()>=count: break
		var site: Dictionary = option.site
		if routes.any(func(p):return is_same(p.site,site)): continue
		var goal := nearest(site.pos,25)
		if goal<0: continue
		var portal := _entry(goal)
		if portal<0: continue
		var origin := graph.get_point_position(portal)
		var idx := routes.size()
		var role := (rng.randi_range(0,2)+idx)%3
		if GameState.day<6: role = 0
		var crew_id := idx+1
		if idx>0 and option.depth>1 and not routes.back().has("squad") and origin.distance_to(routes.back().origin)<280 and rng.randf()<.5:
			crew_id = routes.back().crew
			role = 1 if routes.back().role==2 else 2
		var delay := (8.5 if idx==0 else 19.0+float(idx-1)*24.0) + rng.randf_range(0,4.5)
		if idx>0 and crew_id==routes.back().crew:
			delay = routes.back().time + rng.randf_range(1.6,3.4)
		if option.depth>floor_tier: delay += 36.0
		var plan := {"origin":origin,"site":site,"time":delay,"depth":option.depth,
			"crew":crew_id,"role":role,"entered":false,"done":false}
		plan.profile = "scrounger" if role==0 else ("prospector" if site.cat=="high" or idx%2==0 else "hirelings")
		routes.append(plan)
		_hang_lamp(plan)

# A player can descend on foot from either of the upper lifts. Wake the deep
# party once at that boundary without moving any already generated chests.
func _visit_deep_floor() -> void:
	_deep_visited = true
	if GameState.day<9 or routes.filter(func(plan):return not plan.done).size()>3: return
	var options: Array[Dictionary] = []
	for site in raid.chests:
		if site.get("city",false) or site.pos.y<raid.ABYSS_Y*CELL or not available(site): continue
		if routes.any(func(p):return is_same(p.site,site)): continue
		options.append(site)
	var entry := raid.player.position
	options.sort_custom(func(a,b):return a.pos.distance_squared_to(entry)<b.pos.distance_squared_to(entry))
	for site in options:
		var goal := nearest(site.pos,25)
		if goal<0: continue
		var door := _entry(goal)
		if door<0: continue
		var mouth := graph.get_point_position(door)
		if mouth.distance_to(raid.player.position)<150: continue
		Crew.new().deploy(self,site,mouth,3,_clock+1.8)
		return

func contest_near(at: Vector2) -> bool:
	for body in world.rivals:
		if is_instance_valid(body) and body.scavenger.squad!=null and body.position.distance_to(at)<236: return true
	return false

func _process(dt: float) -> void:
	if raid.raid_finished or raid._arena_switching: return
	_clock += dt
	if _clock<_next:
		if _clock>=_lamp_tick: refresh_lamps()
		return
	_next = _clock+.18
	if _changed.has_area():
		_build(_changed.intersection(Rect2i(2,3,world.width-4,world.height-4)))
		_changed = Rect2i()
	if not _deep_visited and raid.player.position.y>=(raid.ABYSS_Y-3)*CELL:
		_visit_deep_floor()
	for plan in routes:
		if plan.entered or plan.done or _clock<plan.time: continue
		var origin: Vector2 = plan.origin
		# The same side passage is signalled before arrival. Never pop in beside a player.
		if origin.distance_to(raid.player.position)<108.0: continue
		if nearest(origin,3)<0 or (not plan.get("home_guard",false) and not available(plan.site)) or (not plan.get("grappler",false) and path(origin,plan.site.pos).is_empty()):
			_extinguish(plan)
			continue
		plan.entered = true
		var body := CaveEnemy.spawn(raid.entity_layer,world,origin,"mine_rogue",plan.depth)
		body.crew = plan.crew
		var actor := Scavenger.new()
		body.scavenger = actor
		body.add_child(actor)
		body.visible = world.sight.sees(world,origin-Vector2(0,15),10)
		actor.begin(self,plan,body)
		world.rivals.append(body)
		record(actor,"arrival")
	refresh_lamps()

func refresh_lamps() -> void:
	_lamp_tick = _clock+.05
	var lights := {}
	var beams: Array[Vector4] = []
	# Cull outside the view plus the maximum light reach, never by the
	# hunter's line of sight. Light can enter a passage before its owner.
	var view := (world.get_canvas_transform().affine_inverse()*world.get_viewport_rect()).grow(22*CELL)
	for body in world.rivals:
		if not is_instance_valid(body) or body.is_queued_for_deletion(): continue
		if not is_instance_valid(body.scavenger): continue
		if not view.has_point(body.global_position) and body.global_position.distance_to(raid.player.global_position)>32*CELL: continue
		var pose: Vector4 = body.scavenger.patrol_pose()
		var tile := world.world_to_tile(Vector2(pose.x,pose.y))
		var power := maxf(pose.w,lights.get(tile,Color.BLACK).r)
		lights[tile] = Color(power,power*.5,power*.2)
		beams.append(pose)
	world.set_actor_lights(lights,beams)

func make_noise(actor: Node2D, at: Vector2, radius: float) -> void:
	# The world dispatches synchronously. A lookout recognises their own
	# partner's rummaging, but the other parties and wildlife still hear it.
	var prior := noise_crew
	noise_crew = actor.body.crew
	world.noise_emitted.emit(at,radius)
	noise_crew = prior

func record(actor: Node2D, action: String, uid := 0) -> void:
	if action=="alert" and actor.plan.get("garrison",false) and raid.city!=null:
		raid.city.challenge(actor.body)
	history.append({"time":snappedf(_clock,.01),"crew":actor.plan.crew,"role":actor.plan.role,
		"event":action,"pos":actor.global_position.round(),"uid":uid})
	if history.size()>128: history.pop_front()

func mark_salvage(site: Dictionary, team: int) -> void:
	if site.cat!="corpse": return
	site.salvage_after = _clock+6.0
	site.old_team = team
	salvage.append(site)

func nearby_salvage(actor: Node2D) -> Dictionary:
	var best := {}
	var distance := 150.0
	for site in salvage:
		if site.old_team==actor.body.crew or not available(site): continue
		var d: float = actor.body.position.distance_to(site.pos)
		if d>=distance or world.first_wall(actor.body.position-Vector2(0,16),site.pos-Vector2(0,12))!=TileWorld.NO_WALL: continue
		if path(actor.body.position,site.pos).is_empty(): continue
		distance = d
		best = site
	return best

func available(site: Dictionary) -> bool:
	if site.is_empty() or site.opened or site.locked: return false
	if site.cat=="corpse":
		if not site.has("salvage_after") or _clock<site.salvage_after: return false
	elif site.cat not in ["normal","special","high"]: return false
	if site.get("guild",false) or site.get("lead_bay",false) or site.get("picked_over",false): return false
	if is_same(site,raid._lead) or is_same(site,raid._open_chest) or site.spr.texture==raid.ROSE_COFFER: return false
	var tile := world.world_to_tile(site.pos)
	if is_same(site,raid._first_cache) or raid._is_in_safe_zone(tile.x,tile.y): return false
	var profile := int(site.get("profile",-1))
	if profile==31 or (profile>=0 and profile==GameState.Journal.trail()): return false
	return not site.container.items.is_empty()

func protected(item: ItemInstance) -> bool:
	for quest in GameState.active_quests:
		if not quest.get("claimed",false) and quest.get("item","")==item.def_id: return true
	return item.insured or item.issued or FirstDay.reserved(item) or item.def_id.begins_with("key_") \
		or item.def_id in [FirstDay.CORE,GameState.Journal.wanted(),GameState.Journey.target()] \
		or item.def_id in raid.BOSS_RED_REWARDS.values()

func abandoned(actor: Node2D, site: Dictionary) -> void:
	site.picked_over = true
	raid._set_lid(site,true)
	var sign_dir := signf(actor.plan.origin.x-site.pos.x)
	for step in 4:
		var at: Vector2 = site.pos + Vector2(sign_dir*(14+step*8),0)
		if absf(world.prop_floor_y(at)-at.y)<3: _tracks.append(at)
	queue_redraw()

func _hang_lamp(plan: Dictionary, paired := false) -> void:
	if plan.site.get("city",false): return # The guardhouse has permanent lamps.
	var at: Vector2 = plan.origin
	if not paired:
		var frame := Sprite2D.new()
		frame.texture = FRAME
		frame.position = at - Vector2(0,23)
		frame.scale = Vector2.ONE * 46.0/FRAME.get_height()
		frame.modulate = Color("947966")
		add_child(frame)
		if plan.has("squad"):
			var ashes := Sprite2D.new()
			ashes.texture = preload("res://assets/sprites/monsters/mine_dens.png")
			ashes.hframes = 6
			ashes.frame = 5
			ashes.offset.y = -28
			ashes.position = at
			ashes.scale = Vector2.ONE*.7
			add_child(ashes)
			plan.fire = ashes
			for i in range(1,4):
				var foot := at+Vector2(plan.squad.direction*i*11,0)
				if absf(world.prop_floor_y(foot)-foot.y)<3: _tracks.append(foot)
			queue_redraw()
	var lamp := Sprite2D.new()
	lamp.texture = LAMP
	lamp.position = at-Vector2(-9 if paired else 9,32)
	lamp.scale = Vector2.ONE * 16.0/LAMP.get_height()
	add_child(lamp)
	plan.lamp = lamp
	world.set_fixture_light(world.world_to_tile(lamp.position),Color(.69,.35,.16))

func depart(actor: Node2D, escaped: bool) -> void:
	var plan: Dictionary = actor.plan
	if plan.done: return
	world.rivals.erase(actor.body)
	if actor.squad!=null:
		if not escaped: actor.squad.lost(actor)
		actor.squad.members.erase(actor)
	record(actor,"escaped" if escaped else "fallen")
	_extinguish(plan)

func _extinguish(plan: Dictionary) -> void:
	plan.done = true
	if not plan.has("lamp"): return
	plan.lamp.modulate = Color("675352")
	if plan.has("fire"): plan.fire.modulate = Color(.45,.4,.49)
	world.set_fixture_light(world.world_to_tile(plan.lamp.position),Color.BLACK)

func _draw() -> void:
	for i in _tracks.size():
		var foot := _tracks[i] - Vector2(0,3+(i%2)*2)
		draw_rect(Rect2(foot,Vector2(4,2)),Color("c5915c"))
		draw_rect(Rect2(foot-Vector2(3,0),Vector2(2,2)),Color("966249"))

# Nodes are real foot positions. Only connect walkable shelves, one-step rises and
# vertical ropes. When digging changes a cell, combatants must find a new route.
func _schedule_update(tile: Vector2i) -> void:
	var around := Rect2i(tile-Vector2i(1,1),Vector2i(3,6))
	_changed = around if not _changed.has_area() else _changed.merge(around)

func _build(rect: Rect2i) -> void:
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var id := y*world.width+x
			if graph.has_point(id): graph.remove_point(id)
			if not (world.is_solid(x,y) or world.is_platform(x,y) or world.get_tile(x,y-1)==TileWorld.T_ROPE): continue
			if world.is_solid(x,y-1) or world.is_solid(x,y-2) or raid._is_in_safe_zone(x,y): continue
			graph.add_point(id,Vector2(x*CELL+CELL/2,y*CELL))
	# Reconnect both edges of a repaired patch, including nodes just outside it.
	var patch := rect.grow(1)
	for y in range(patch.position.y,patch.end.y):
		for x in range(patch.position.x,patch.end.x):
			var id := y*world.width+x
			if not graph.has_point(id): continue
			if graph.has_point(id-1): graph.connect_points(id,id-1)
			if graph.has_point(id-world.width) and world.get_tile(x,y-1)==TileWorld.T_ROPE:
				graph.connect_points(id,id-world.width)
			for side in [-1,1]:
				var above: int = id-world.width+side
				if graph.has_point(above) and not world.is_solid(x,y-3) and not world.is_solid(x+side,y-3):
					graph.connect_points(id,above)

func nearest(at: Vector2, tolerance := 40.0) -> int:
	var id := graph.get_closest_point(at)
	if id<0 or graph.get_point_position(id).distance_to(at)>tolerance: return -1
	return id

func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := nearest(from)
	var end := nearest(to)
	if start<0 or end<0: return PackedVector2Array()
	return graph.get_point_path(start,end)

func _entry(goal: int) -> int:
	var seen := {goal:true}
	var queue: Array[int] = [goal]
	var best := -1
	var score := 0.0
	while not queue.is_empty() and seen.size()<130:
		var id: int = queue.pop_front()
		var at := graph.get_point_position(id)
		var tile := world.world_to_tile(at)
		var d := at.distance_to(graph.get_point_position(goal))
		if d>275: continue
		for next in graph.get_point_connections(id):
			if seen.has(next): continue
			seen[next] = true
			queue.append(next)
		if d<58 or world.get_tile(tile.x,tile.y-1)==TileWorld.T_ROPE or world.is_solid(tile.x,tile.y-3): continue
		if raid.extractions.any(func(e):return e.pos.distance_to(at)<64): continue
		if raid.chests.any(func(c):return c.pos.distance_to(at)<33): continue
		if routes.any(func(r):return r.origin.distance_to(at)<64): continue
		var value := 180 - absf(175-d) + rng.randf_range(0,26)
		if absf(tile.x-raid.landing_tile().x)<5: value *= .50
		if value>score:
			score = value
			best = id
	return best
