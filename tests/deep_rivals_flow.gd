extends "res://tests/rivals_flow.gd"
## Controlled geometry and timing checks only. The title-menu campaign driver
## in deep_rivals_playthrough.gd runs separately on unmodified save copies.
func _setup_lane() -> bool:
	_build(23,"abyss",416333)
	for creature in mine.entity_layer.get_children():
		if creature is CaveEnemy: creature.queue_free()
	var crew := mine.rivals.routes
	if crew.size()<2 or not crew[0].has("squad"):
		_check(false,"No crew on the lit gallery")
		await _remove()
		return false
	for i in 205: await get_tree().physics_frame
	var pair: Array = crew[0].squad.members
	if pair.size()!=2:
		_check(false,"Crew failed to take its posts")
		await _remove()
		return false
	_check(pair[0]._guarding and not pair[1]._guarding,"Only the front guard holds the shield")
	_check(pair[0].body.position.distance_to(pair[1].body.position)>44,"The sentry stays behind the carrier")
	_check(not crew[0].site.opened and not crew[0].site.get("picked_over",false),"Taking positions leaves the stock intact")
	return true

func _escort() -> void:
	if not await _setup_lane(): return
	var group := mine.rivals
	var plan: Dictionary = group.routes[0]
	var uid_map := {}
	for item in plan.site.container.items: uid_map[item.uid] = item.count
	_check(await _until("took",600),"The guard leaves ambush to loot")
	var team: Array = plan.squad.members
	_check(not group.history.any(func(h):return h.event in ["heard","alert","aim"]),"Partners recognise each other's footsteps and rummaging")
	_check(team.size()==2 and team[1].action==team[1].Action.WATCH,"Lookout covers an exposed partner")
	var loot := group.history.filter(func(h):return h.event=="took")
	if not loot.is_empty() and team.size()==2:
		var id: int = loot[0].uid
		_check(uid_map.has(id) and team[0].pack.get_by_uid(id)!=null and plan.site.container.get_by_uid(id)==null,"Actual stack now belongs to the carrier")
	_check(await _until("escaped",650),"Carrier reaches a way out")
	_check(plan.squad.carrying_out and plan.done and group.routes[1].entered,"A living escort stays while the carrier leaves")
	for i in 360:
		if group.routes[1].done: break
		await get_tree().physics_frame
	_check(group.routes[1].done and team.is_empty(),"Last member can withdraw independently")
	_check(not mine.extractions.any(func(e):return e.active),"NPCs cannot claim a player exit timer")
	await _remove()

func _recover() -> void:
	if not await _setup_lane(): return
	var team = mine.rivals.routes[0].squad
	var site: Dictionary = mine.rivals.routes[0].site
	if not await _until("took",600):
		_check(false,"No recoverable goods")
		await _remove()
		return
	var id: int = mine.rivals.history.back().uid
	var carrier = team.members[0]
	var loot: ItemInstance = carrier.pack.get_by_uid(id)
	_check(carrier._pocket_time>0 and not carrier._guarding,"A successful theft has one visible tell and an open guard")
	carrier.body.crossfire(500,120,6,Vector2.ZERO)
	await get_tree().physics_frame
	var bags := mine.chests.filter(func(c):return c.cat=="corpse" and c.container.get_by_uid(id)!=null)
	_check(loot!=null and bags.size()==1 and bags[0].container.get_by_uid(id)==loot,"The stolen item survives on the body exactly once")
	_check(team.members.size()==1 and site.get("picked_over",false) and site.container.get_by_uid(id)==null,"The lookout cannot duplicate its fallen partner's haul")
	_check(await _until("escaped",660),"A surviving sentry leaves instead of waiting for a dead partner")
	await _remove()

func _timing() -> void:
	if not await _setup_lane(): return
	var group := mine.rivals
	var squad = group.routes[0].squad
	var front = squad.members[0]
	var back = squad.members[1]
	var hp := GameState.hp
	mine.player.position = front.body.position+Vector2(29*squad.direction,0)
	mine._update_terraria_cave_lighting()
	_check(await _until("alert",30),"Approach triggers the audible signal")
	_check(front._call>0 and back._call>0 and GameState.hp==hp,"Both respond before damage")
	var warn_at: float = squad.surprise_until
	_check(await _until("swing",230),"Guard commits to a melee swing")
	_check(await _until("bolt",230),"Lookout contributes a shot")
	var cues := group.history.filter(func(h):return h.event in ["windup","rush","aim"])
	if cues.size()>=2:
		_check(cues[0].time+.012>=warn_at and cues[0].role!=cues[1].role,"Distinct contributors after the initial cue")
		_check(cues[1].time-cues[0].time>=.54,"Attack cues are staggered")
		_check(squad.next_move-group._clock>.82,"Both give the player a counter window")
	else:
		_check(false,"Missing pair of cues")
	await _remove()

func _blocked() -> void:
	if not await _setup_lane(): return
	var director := mine.rivals
	var squad = director.routes[0].squad
	var front = squad.members[0]
	var back = squad.members[1]
	var stone_x := floori((front.body.position.x+back.body.position.x)/32.0)
	var floor_y := roundi(front.body.position.y/16)
	for y in range(floor_y-4,floor_y): mine.tile_world.set_tile(stone_x,y,TileWorld.T_STONE)
	mine.player.position = front.body.position+Vector2(29*squad.direction,0)
	mine._update_terraria_cave_lighting()
	_check(await _until("alert",25),"Near fighter can still see the hunter")
	for i in 64: await get_tree().physics_frame
	_check(not director.history.any(func(h):return h.event in ["aim","bolt"]),"A shared lead cannot give a shot through rock")
	_check(back.pack.count_def("ammo_bolt")==9,"No ammo spent without a clear view")
	await _remove()

func _shield() -> void:
	if not await _setup_lane(): return
	var squad = mine.rivals.routes[0].squad
	var front = squad.members[0]
	var behind = squad.members[1]
	var start: Vector2 = front.body.position+Vector2(26,-14)
	var shot := Projectile.spawn(mine.entity_layer,mine.tile_world,start,Vector2(-720,0),24,55,Color.WHITE,true,0,2)
	shot._physics_process(.19)
	_check(not front._guarding and shot.is_queued_for_deletion() and front.body.hp<front.body.max_hp,"An opening frontal hit damages and lowers the shield")
	_check(behind.body.hp==behind.body.max_hp,"Shield stops penetration for that single hit")
	_check(front.catch_front_hit(Vector2(-100,0))==0,"Immediate follow-up does not meet another shield")
	await _remove()

func _schedule() -> void:
	_build(8,"crypt",416333)
	_check(not mine.rivals.routes.any(func(p):return p.has("squad")),"No paired ambush on early mine trips")
	await _remove()
	_build(23,"shallow",416333)
	var director := mine.rivals
	var initial := director.routes.size()
	mine.player.position = Vector2(60,118)*16
	for i in 35: await get_tree().physics_frame
	_check(director._deep_visited and director.routes.size()==initial+2 and director.routes.size()<=5,"One deep party can meet a player descending on foot")
	await _remove()

func _handoff() -> void:
	if not await _setup_lane(): return
	var director := mine.rivals
	var outside := mine.tile_world
	mine.player.position = director.routes[0].site.pos+Vector2(8,0)
	mine._update_terraria_cave_lighting()
	director.refresh_lamps()
	_check(outside._actor_lights.size()==2,"Each visible member carries a light")
	var before: float = director._clock
	mine._enter_boss_space(mine._boss_gates["boss_warden"])
	_check(outside._actor_lights.is_empty(),"Detached gallery clears mobile lights")
	for i in 12: await get_tree().physics_frame
	_check(director._clock==before,"Leaving the mine pauses both the ambush and the loot clock")
	mine._leave_boss_space()
	_check(outside._actor_lights.size()==2,"Returning to a visible party restores the lamps")
	await _remove()

func _exit_space() -> void:
	for seed_id in [487955,416333,973570]:
		_build(9,"crypt",seed_id)
		var clear := true
		for creature in mine.entity_layer.get_children():
			if not creature is CaveEnemy: continue
			for e in mine.extractions:
				if e.pos.y>=mine.CAVERN_Y*16 and creature.position.distance_to(e.pos)<48:
					clear = false
		_check(clear,"An exit should not start with a monster on its platform, seed %d"%seed_id)
		await _remove()

func _run() -> void:
	SaveSystem.save_path = "user://squad_tests_%s.json"%OS.get_process_id()
	await _exit_space()
	await _handoff()
	await _schedule()
	await _escort()
	await _recover()
	await _timing()
	await _blocked()
	await _shield()
	print("DEEP CREWS | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)
