extends "res://tests/people_playthrough.gd"
## Title-menu save replay. No seed, progress, inventory, clock or position writes.
## Only the observer reads the itinerary. Steering uses visible mobs and fixtures.
var _route := OS.get_environment("LAF_DEEP")
var _tempo := OS.get_environment("LAF_TEMPO")
var _logged := 0
var _logged_eco := Vector3i.ZERO
var _started := -1
var _seen := {}
var _wild_seen := {}
var _in_arena := false
var _hits := {}
var _rolling := false

func _on_damage(amount: int, cause: String) -> void:
	if not is_instance_valid(raid) or raid._arena!=null: return
	_hits[cause] = _hits.get(cause,0)+amount
	trace("hit %s %d hp%d at %s"%[cause,amount,GameState.hp,p.position/16])

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(raid) or not is_instance_valid(p) or raid.rivals==null: return
	if Engine.get_physics_frames()%12==0 and raid._arena==null and not raid.raid_finished:
		var danger = threat(220)
		trace("field "+(str(danger.get_instance_id()) if danger else "-"))
	var group := raid.rivals
	if _started<0:
		_started = Engine.get_physics_frames()
		if _route=="forage":
			raid.tile_world.noise_emitted.connect(func(at: Vector2,radius: float):
				if is_instance_valid(p) and p.position.distance_to(at)<20: trace("noise %.1f at %s"%[radius,at/16]))
		p.damage_received.connect(_on_damage)
		if raid.ecology!=null:
			var eco := raid.ecology
			trace("ecology %d dens %d residents %d mutants"%[eco.dens.size(),eco.residents.size(),eco.residents.filter(func(e):return is_instance_valid(e) and e.habit.mutation!=0).size()])
			for den in eco.dens:
				if den.tier>=2 and (absf(den.at.y/16-78)<12 or absf(den.at.y/16-166)<12 or absf(den.at.y/16-130)<12):
					trace("nest %s %s"%[den.kind,den.at/16])
		for plan in group.routes:
			trace("plan crew%d role%d %s to %s time%.1f"%[plan.crew,plan.role,plan.origin/16,plan.site.pos/16,plan.time]+" "+str(plan.get("profile","")))
	if raid.ecology!=null and _logged_eco!=Vector3i(raid.ecology.alarm_count,raid.ecology.spawned,raid.ecology.samples):
		_logged_eco = Vector3i(raid.ecology.alarm_count,raid.ecology.spawned,raid.ecology.samples)
		trace("ecology alarms/spawned/harvest %s"%_logged_eco)
	if raid._arena!=null:
		if not _in_arena:
			trace("gate hp%d hits %s ammo%d"%[GameState.hp,_hits,GameState.count_carried_item("ammo_lead")])
		_in_arena = true
		return
	_in_arena=false
	if raid.ecology!=null:
		for mob in raid.ecology.residents:
			if not is_instance_valid(mob) or not mob.visible or _wild_seen.has(mob.get_instance_id()): continue
			if not raid.tile_world.sight.sees(raid.tile_world,mob.position-Vector2(0,12),2): continue
			_wild_seen[mob.get_instance_id()] = true
			trace("resident %s mutation %d pos %s hunter %s"%[mob.kind,mob.habit.mutation,mob.position/16,p.position/16])
	for body in raid.tile_world.rivals:
		if not is_instance_valid(body) or not body.visible or _seen.has(body.get_instance_id()): continue
		if not raid.tile_world.sight.sees(raid.tile_world,body.position-Vector2(0,15),6): continue
		_seen[body.get_instance_id()] = Engine.get_physics_frames()
		trace("saw %s at %s hero %s"%[body.scavenger.title,body.position/16,p.position/16])
	if _rolling:
		key(KEY_SHIFT,false)
		_rolling = false
	elif _tempo=="dodge" and p.is_on_floor() and p.roll_timer<=0 and p._roll_cd<=0:
		for mob in raid.tile_world.rivals:
			if not mob.visible or p.position.distance_to(mob.position)>72: continue
			if mob.scavenger._wind>0.0 and mob.scavenger._wind<.17:
				key(KEY_SHIFT,true)
				_rolling = true
				trace("dodge during windup")
				break
	while _logged<group.history.size():
		var h: Dictionary=group.history[_logged]
		_logged+=1
		trace("rival %.2f team%d role%d %s %s uid%d hero %s"%[h.time,h.crew,h.role,h.event,h.pos/16,h.uid,p.position/16])

func threat(r: float):
	var best: CaveEnemy
	for mob in get_tree().get_nodes_in_group("enemy"):
		if not mob is CaveEnemy or mob.is_boss() or mob.hp<=0 or not mob.visible or mob.is_queued_for_deletion() or mob.dormant_mimic: continue
		if mob.crew>0 and Engine.get_physics_frames()-int(_seen.get(mob.get_instance_id(),Engine.get_physics_frames()))<13: continue
		var d: float=p.position.distance_to(mob.position)
		if d<r and p.can_reach_enemy(mob):
			r=d
			best=mob
	return best

func descend(col: int,y: int) -> void:
	if col==100 and y==166 and _tempo in ["wait","pursue"]: await tap(KEY_L)
	await super.descend(col,y)
	if col==100 and y==166 and _tempo in ["wait","pursue"]:
		for i in (454 if _tempo=="pursue" else 510):
			if threat(97): break
			await frames(1)
		await tap(KEY_L)

func bridge(to_x: int,y: int) -> void:
	var crossing := (y==166 and to_x==89) or (y==130 and to_x==47)
	if crossing and _tempo!="direct":
		await super.bridge(94 if y==166 else 53,y)
		await gather(y)
		if y==166 and _tempo=="pursue":
			await super.bridge(85,166)
			await gather(166)
	await super.bridge(to_x,y)

func gather(y: int) -> void:
	await fight(218)
	# Search reachable containers along the lit stretch, including fallen packs.
	var shelf: Array[Dictionary] = []
	for site in raid.chests:
		if site.locked or site.opened or not site.spr.visible or absf(site.pos.y-y*16)>3: continue
		if site.cat not in ["corpse","normal","special","high"]: continue
		if absf(site.pos.x-p.position.x)>78: continue
		if raid.tile_world.first_wall(p.position-Vector2(0,14),site.pos-Vector2(0,14))!=TileWorld.NO_WALL: continue
		shelf.append(site)
	shelf.sort_custom(func(a,b):return a.pos.x>b.pos.x)
	for site in shelf:
		if site.opened: continue
		await walk(site.pos.x)
		var choice := raid._nearby_interaction(p.position-Vector2(0,14))
		if choice.kind=="chest" and is_same(choice.data,site):
			var uids := {}
			for item in site.container.items: uids[item.uid] = item.count
			await search()
			if site.cat=="corpse":
				for uid in uids:
					if not site.container.get_by_uid(uid): trace("removed from fallen pack uid%d"%uid)

func leave() -> void:
	trace("red cargo %s platforms %d"%[raid.red_exposed(),GameState.count_carried_item("item_platform")])
	await super.leave()

func campaign() -> void:
	if home.report_modal.visible:
		home.report_modal.close_modal()
		await frames(10)
	await talk()
	if home.lord_book.visible: await tap(KEY_J)
	var day:=GameState.day
	if _route=="shallow":
		await enter("shallow")
		await gallery(29)
		await gallery(35)
		await rope(40.6)
		await walk(79.3*16)
		await frames(24)
		await leave()
	elif _route=="forage":
		await enter("crypt")
		await bridge(79,78)
		await gather(78)
		# Fire a short burst down the open gallery. No director calls, movement
		# shortcuts, spawned supplies or artificial timing on the nests.
		if _tempo=="loud":
			p.set_hotbar_slot(0)
			for n in 6:
				if threat(170)!=null: break
				p.perform_primary_action(p.position+Vector2(200,-16))
				await frames(48)
		await frames(90)
		await fight(222)
		await bridge(86,78)
		await descend(88,87)
		await walk(80*16)
		await fight(188)
		await leave()
	elif _route=="crypt":
		await enter("crypt")
		await bridge(43,78)
		await gather(78)
		await depart_west()
	elif _route=="duke": await hunt("mini_crimson_duke")
	else: await hunt("boss_warden")
	if GameState.day!=day+1: await fail("no settlement")
	trace("complete encounters %d field_damage %s"%[_seen.size(),_hits])
