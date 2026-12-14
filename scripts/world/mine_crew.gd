extends RefCounted
## Shared by a small party. Coordinates heard from a partner expire, and are
## never sufficient to release an attack. Each actor must see its own target.
const CELL := TileWorld.TILE_SIZE
var manager: Node2D
var members: Array[Node2D] = []
var haul_at := 0.0
var contact := Vector2.INF
var expires := -1.0
var surprise_until := -1.0
var next_move := -1.0
var attacks := 0
var last_role := -1
var last_report := -10.0
var carrying_out := false
var direction := 1
var profile := "hirelings"
var _variation := RandomNumberGenerator.new()
var _allow_third := false

# Stock is placed once, before the player reaches the contested gallery.
# Reuse an open shelf in the approach where possible. Move only an ordinary
# loose prop from the same stratum, never a vaulted, buried or tracked item.
func station(owner: Node2D, candidates: Array[Dictionary], floor_tier: int) -> bool:
	manager = owner
	var raid: AbyssRaidScene = manager.raid
	_variation.seed = raid.raid_seed ^ 0xf32ca
	_allow_third = floor_tier==3 and GameState.day>=30
	var flank := _variation.randf()
	if floor_tier==3:
		# The sanctum has two approaches. The outer patrol only takes
		# the west when a connected shelf there can support the whole crew.
		if flank<.11 and _try_post(raid,candidates,166,[76,74,75,73]): return true
		if flank<.3 and _try_post(raid,candidates,166,[85,84]): return true
		return _try_post(raid,candidates,166,[92,93,91,94]) or _try_post(raid,candidates,166,[85,84])
	if flank<.26 and raid._journal_gate=="":
		direction = -1
		if _try_post(raid,candidates,78,[81,82,83,84]): return true
		direction = 1
	if raid._journal_gate=="mini_crimson_duke":
		return _try_post(raid,candidates,130,[51,52,50,53])
	# When a western hatch or switch occupies the passage, use the opposite
	# gallery. Keep the retreat path and the player's exit distinct.
	if raid._journal_gate!="mini_fungal_colossus" and _try_post(raid,candidates,78,[42,43,41,40]):
		return true
	direction = -1
	return _try_post(raid,candidates,78,[81,82,83,84])

func _try_post(raid: AbyssRaidScene, candidates: Array[Dictionary], floor_y: int, columns: Array) -> bool:
	var depth := raid._depth_tier_for_ty(floor_y)
	var site := {}
	var destination := Vector2.INF
	for pick in candidates:
		if pick.depth!=depth: continue
		var chest: Dictionary = pick.site
		if absf(chest.pos.y-floor_y*CELL)<2 and roundi(chest.pos.x/CELL) in columns:
			site = chest
			destination = chest.pos
			break
		var idx := int(chest.get("profile",-1))
		if idx<0 or idx>=30 or chest.get("tier",0)!=depth: continue
		if site.is_empty() or (site.cat=="normal" and chest.cat=="special"): site = chest
	if site.is_empty(): return false
	if not destination.is_finite():
		var start: int = manager.rng.randi_range(0,columns.size()-1)
		for i in columns.size():
			var x: int = columns[(i+start)%columns.size()]
			var spot := Vector2(x,floor_y)*CELL
			if raid.chests.any(func(c):return spot.distance_to(c.pos)<45): continue
			if raid._is_in_safe_zone(x,floor_y) or raid._power_pos.distance_to(spot)<50: continue
			if raid.extractions.any(func(e):return e.pos.distance_to(spot)<62): continue
			if raid._boss_gates.values().any(func(g):return g.pos.distance_to(spot)<45): continue
			if manager.nearest(spot+Vector2(8,0),2)<0 or manager.nearest(spot-Vector2(8,0),2)<0: continue
			destination = spot
			break
	if not destination.is_finite(): return false
	# The first crypt visits use starter kit. Avoid staging an organised pair
	# over a resident guard post. Other sites and roaming scavengers still roll.
	if depth==2 and GameState.day<RaidRoutes.BOSS_OPEN_DAY["mini_crimson_duke"]:
		for resident in raid.entity_layer.get_children():
			if not resident is CaveEnemy or resident.is_boss() or resident.dormant_mimic: continue
			if resident.position.distance_squared_to(destination) < 144*144: return false
	var origin := Vector2.INF
	var reach := _variation.randi_range(7,11)
	for span in [reach,9,8,10,7,11,6,5]:
		var spot := destination-Vector2(direction*(span-.5)*CELL,0)
		if manager.nearest(spot,3)<0 or manager.path(spot,destination).is_empty(): continue
		var tile := raid.tile_world.world_to_tile(spot)
		if raid.tile_world.is_solid(tile.x,tile.y-3) or raid.tile_world.get_tile(tile.x,tile.y-1)==TileWorld.T_ROPE: continue
		if raid.extractions.any(func(e):return e.pos.distance_to(spot)<50): continue
		if raid.chests.any(func(c):return not is_same(c,site) and c.pos.distance_to(spot)<32): continue
		if raid._power_pos.distance_to(spot)<38: continue
		if raid._boss_gates.values().any(func(g):return g.pos.distance_to(spot)<36): continue
		origin = spot
		break
	if not origin.is_finite(): return false
	if site.pos!=destination:
		site.spr.position += destination-site.pos
		site.pos = destination
		var props := Sprite2D.new()
		props.texture = MineContainerCatalog.BACKDROPS
		props.hframes = MineContainerCatalog.THEMES.size()
		props.frame = MineContainerCatalog.family(site.profile)
		props.position = destination-Vector2(0,32)
		props.z_index = -1
		props.modulate = Color("bda59b")
		raid.prop_layer.add_child(props)
	# The blood hall has a second rope. Let the party enter while the player
	# descends, leaving time for wildlife to intervene on either side.
	var delay: float = manager.rng.randf_range(.3,.8)
	if floor_y==130: delay += 4.4
	deploy(manager,site,origin,depth,delay)
	return true

func deploy(owner: Node2D, site: Dictionary, origin: Vector2, depth: int, start: float) -> void:
	manager = owner
	direction = 1 if site.pos.x>origin.x else -1
	var team: int = manager.routes.size()+1
	haul_at = start+manager.rng.randf_range(5.6,8.0)
	var roll := _variation.randf() if _allow_third or start<6.0 else .6
	profile = "outriders" if _allow_third and roll<.14 else ("fence" if roll<.47 else "hirelings")
	if profile=="fence": haul_at -= 1.2
	var roles := [1,2,0] if profile=="outriders" else [1,2]
	for role in roles:
		var delay := [1.42,0.0,.68][role] as float
		var plan := {"origin":origin,"site":site,"time":start+delay,"profile":profile,
			"depth":depth,"crew":team,"role":role,"entered":false,"done":false,"squad":self}
		manager.routes.append(plan)
		manager._hang_lamp(plan,role!=1)

func partner(actor: Node2D) -> Node2D:
	var backup: Node2D
	for other in members:
		if other==actor or other.plan.done or other.body.hp<=0: continue
		if other._taken>0: return other
		if backup==null: backup = other
	return backup

func report(actor: Node2D, at: Vector2) -> void:
	var now: float = manager._clock
	var first := now>expires
	contact = at
	expires = now+2.6
	if first:
		surprise_until = now+.35
		attacks = 0
		next_move = surprise_until
		last_role = -1
		actor.signal_contact(true)
		manager.record(actor,"alert")
	if not first and now-last_report<.25: return
	last_report = now
	for mate in members:
		if mate==actor or mate.plan.done: continue
		var distance: float = mate.body.position.distance_to(actor.body.position)
		if distance>245 or (distance>115 and manager.world.first_wall(mate.body.position-Vector2(0,14),actor.body.position-Vector2(0,14))!=TileWorld.NO_WALL): continue
		mate._interest = contact
		mate._sound_left = 2.6
		if first: mate.signal_contact(false)

func lost(actor: Node2D) -> void:
	for mate in members:
		if mate==actor or mate.body.hp<=0 or mate.plan.done: continue
		var distance: float = actor.body.position.distance_to(mate.body.position)
		if distance>170 or (distance>68 and not manager.world.can_reach_enemy(mate.body.position-Vector2(0,14),actor.body)): continue
		mate.interrupt()
		mate.signal_contact(false)
		mate._settle = .64
		if actor._taken>0 or mate._taken>0 or mate.role==0 or mate.body.hp<mate.body.max_hp*.5 or profile=="fence":
			mate._leaving = true
			manager.record(mate,"rout")
		else:
			mate._interest = actor.body.position
			mate._sound_left = 2.4
			manager.record(mate,"regroup")

# Reserve the next attack only after local reach and sight have been checked.
# A short beat separates hits. Both fighters leave a larger gap after a pair.
func commit(actor: Node2D, duration: float) -> bool:
	var now: float = manager._clock
	if now<next_move: return false
	var mate := partner(actor)
	if mate!=null and last_role==actor.role and now<next_move+.28 and not mate._leaving: return false
	attacks += 1
	last_role = actor.role
	var respite := 1.08 if actor.body.depth_tier==3 else 1.24
	next_move = now+duration+(respite if attacks%2==0 else .24)
	return true
