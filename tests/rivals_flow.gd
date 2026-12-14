extends "res://tests/expedition_flow.gd"
## Deterministic world and collision fixtures. For unmodified title-menu saves
## see rivals_playthrough, which never writes a seed, inventory or task event.
var mine: AbyssRaidScene

func _build(day: int, level: String, site_seed: int) -> void:
	GameState.reset_new_game()
	GameState.day = day
	GameState.prepare_night_raid(site_seed,level)
	mine = AbyssRaidScene.new()
	add_child(mine)
	mine.player.set_physics_process(false)

func _remove() -> void:
	mine.queue_free()
	await get_tree().process_frame

func _survey() -> void:
	_build(2,"shallow",416333)
	_check(mine.rivals==null,"No competitors during the first independent descent")
	var tracker := mine.guide_tracker
	GameState.guide_state.story = {"stage":"done"}
	tracker._refresh()
	mine._update_extractions_and_prompts(0.0)
	_check(tracker.guiding_exit() and tracker._point==mine._first_cache.pos,"Only the west cache is marked on the first independent trip")
	GameState.journal.pinned = "smith"
	tracker._refresh()
	_check(not tracker.guiding_exit() and not tracker.visible,"A pinned commission takes precedence over the starter directions")
	GameState.journal.pinned = ""
	GameState.day = 3
	tracker._refresh()
	_check(not tracker.guiding_exit(),"No stale day-two arrow on day three")
	var w := mine.tile_world
	var foot := Vector2i(72,29)
	var eye := foot+Vector2i.UP
	for x in range(72,79): w.set_tile(x,28,TileWorld.T_EMPTY)
	w.set_tile(75,28,TileWorld.T_STONE)
	mine.player.position = Vector2(foot*16)+Vector2(8,0)
	mine._update_terraria_cave_lighting()
	mine._refresh_survey()
	var seen := 28*w.width
	_check(mine.map_overlay.explored[seen+75]>0 and mine.map_overlay.explored[seen+76]==0,"Stop survey memory at the first rock face")
	var foe := CaveEnemy.spawn(mine.entity_layer,w,Vector2(78.5,29)*16,"skeleton")
	foe.on_noise_heard(mine.player.position,190)
	_check(foe._scan_quarry(.5,mine.player)==null,"Noise through a wall does not grant sight")
	w.set_tile(75,28,TileWorld.T_EMPTY)
	mine._refresh_survey()
	_check(mine.map_overlay.explored[seen+76]>0 and w.sight.surveys(w,eye,Vector2i(76,28)),"Digging opens the sightline")
	_check(foe._scan_quarry(.5,mine.player)==mine.player,"Creature acquires a visible target")
	var signature := w.sight.signature
	var reach := w.sight.reveal_radius
	var light := InputEventKey.new()
	light.keycode = KEY_L
	light.pressed = true
	mine._unhandled_input(light)
	_check(not w.sight.lamp and w.sight.signature<signature and w.sight.reveal_radius<reach,"Shutter reduces both vision and detection range")
	var stick := InputEventJoypadButton.new()
	stick.button_index = JOY_BUTTON_RIGHT_STICK
	stick.pressed = true
	mine._unhandled_input(stick)
	_check(w.sight.lamp and w.sight.reveal_radius==reach,"The stick button restores the same range as the keyboard")
	w.sight.lamp = false
	w.sight.update(w,w.sight.observer,0,true)
	_check(w.sight.signature>=1.0 and w.sight.reveal_radius>=12,"Carrying a torch defeats stealth")
	w.set_tile(75,28,TileWorld.T_STONE)
	mine._refresh_survey()
	_check(mine.map_overlay.explored[seen+76]>0,"Closing a passage does not erase memory")
	await _remove()

func _crossfire() -> void:
	_build(6,"shallow",416333)
	var world := mine.tile_world
	for mob in mine.entity_layer.get_children():
		if mob is CaveEnemy: mob.queue_free()
	for x in range(67,81):
		for y in range(26,29): world.set_tile(x,y,TileWorld.T_EMPTY)
		world.set_tile(x,29,TileWorld.T_STONE)
	mine.player.position = Vector2(77.5,29)*16
	var hero_hp := GameState.hp
	var scout := CaveEnemy.spawn(mine.entity_layer,world,Vector2(70.5,29)*16,"mine_rogue")
	scout.crew = 1
	world.rivals.append(scout)
	var guard := CaveEnemy.spawn(mine.entity_layer,world,Vector2(73.5,29)*16,"skeleton")
	var origin := Vector2(68.5,28)*16
	_check(guard._scan_quarry(.3,mine.player)==scout,"The closest visible opponent attracts the monster")
	var bolt := Projectile.spawn(mine.entity_layer,world,origin,Vector2(800,0),15,0,Color.WHITE,false)
	bolt.crew = 1
	bolt._physics_process(.20)
	_check(bolt.is_queued_for_deletion() and scout.hp==scout.max_hp and guard.hp<guard.max_hp,"An allied body lets the shot through to the creature in front of the player")
	var stone := Projectile.spawn(mine.entity_layer,world,origin,Vector2(800,0),12,0,Color.WHITE,false)
	stone.from_mob = true
	stone._physics_process(.20)
	_check(stone.is_queued_for_deletion() and scout.hp<scout.max_hp and GameState.hp==hero_hp,"A monster shot is intercepted before reaching the hero")
	var old_hp := scout.hp
	var hostile := Projectile.spawn(mine.entity_layer,world,origin,Vector2(800,0),12,0,Color.WHITE,false)
	hostile.crew = 2
	hostile._physics_process(.20)
	_check(scout.hp<old_hp and GameState.hp==hero_hp,"Independent parties can intercept one another")
	guard.position = Vector2(79.5,29)*16
	var spore := CaveEnemy.spawn(mine.entity_layer,world,Vector2(70.5,29)*16,"spore_bomber")
	scout.position = Vector2(72.5,29)*16
	mine.player.position = Vector2(73.5,29)*16
	spore._physics_process(.016)
	_check(spore._fuse_t>0 and spore._wild_death,"A scavenger can trigger an uncredited spore burst")
	world.set_tile(71,28,TileWorld.T_STONE)
	var hp := scout.hp
	spore._trigger_spore_self_destruct()
	_check(scout.hp==hp and GameState.hp==hero_hp and mine.kills_count==0,"Rock stops the spore burst and rival combat grants no kill")
	var site := mine._first_cache
	var bag := mine._bag_foot(site.pos)
	_check(bag.distance_to(site.pos)>=12 and bag.distance_to(site.pos)<=20 and bag.y==site.pos.y,"A fallen pack lands beside the cache on the same shelf")
	await _remove()


func _generation() -> void:
	for route in ["shallow","crypt","abyss"]:
		var slots := []
		var cap: int = {"shallow":3,"crypt":4,"abyss":5}[route]
		for i in 8:
			_build(23,route,416333+i*99)
			var director := mine.rivals
			var plans := director.routes
			if route=="abyss":
				var foot := mine.DEEP_ROPE_FOOT
				_check(mine.tile_world.get_tile(foot.x-1,foot.y-3)==TileWorld.T_LANTERN,"The bottom of the deep shaft is lit")
				var occupied := false
				for mob in mine.entity_layer.get_children():
					if mob is CaveEnemy and mine.tile_world.world_to_tile(mob.position).distance_squared_to(foot)<=25: occupied = true
				_check(not occupied,"No enemy spawns on the deep landing")
			slots.append(plans.size())
			_check(not plans.is_empty() and plans.size()<=cap,"Population respects depth")
			for plan in plans:
				var site: Dictionary = plan.site
				_check(director.available(site) and not director.path(plan.origin,site.pos).is_empty(),"A walkable, non-reserved cache")
			for site in mine.chests:
				if site.locked or site.cat in ["boss_room","puzzle_vault"] or mine.tile_world.world_to_tile(site.pos)==mine.FIRST_MINE_CHEST:
					_check(not director.available(site),"Reserved loot cannot be contested")
			await _remove()
		print("ROUTES ",route," ",slots)

func _until(event: String, frames: int) -> bool:
	for i in frames:
		if mine.rivals.history.any(func(h):return h.event==event): return true
		await get_tree().physics_frame
	return false

func _race(result: String) -> void:
	_build(4,"shallow",392573)
	var group := mine.rivals
	# Isolate inventory ownership in this fixture. The ecosystem test below
	# leaves the wildlife in place and lets a full three-way encounter play out.
	for creature in mine.entity_layer.get_children():
		if creature is CaveEnemy: creature.queue_free()
	if not await _until("search",1500):
		_check(false,"Rival did not physically reach the site "+str(group.history))
		await _remove()
		return
	var rogue := mine.tile_world.rivals[0]
	var plan: Dictionary = rogue.scavenger.plan
	var site: Dictionary = plan.site
	var original := {}
	for item in site.container.items: original[item.uid] = item.to_dict()
	_check(site.pos.distance_to(rogue.position)<24 and not site.opened,"Searching within arm's reach does not count as a player discovery")
	if result=="tie":
		GameState.mark_guide_hint("first_chest_gold")
		mine.player.position = site.pos
		mine._open_container(site)
		await _until("took",180)
		_check(mine.loot_modal.visible and not group.history.any(func(e):return e.event=="took"),"Player opening a chest interrupts a rival's search")
		_check(site.container.items.size()==original.size(),"No transfer from a live player inventory")
		mine.loot_modal.close_modal()
		await _remove()
		return
	if not await _until("took",240):
		_check(false,"Rival never removed a physical stack "+str(group.history))
		await _remove()
		return
	var id: int = group.history.back().uid
	var packed: ItemInstance = rogue.scavenger.pack.get_by_uid(id)
	_check(packed!=null and original.has(id) and site.container.get_by_uid(id)==null,"One owner after transfer")
	_check(packed!=null and packed.raid_count==original[id].raid_count and not packed.searched,"Found-in-raid and appraisal flags retained")
	if result=="down":
		var before := mine.kills_count
		rogue.crossfire(500,120,6,Vector2.ZERO)
		await get_tree().physics_frame
		_check(mine.kills_count==before and group.history.back().event=="fallen","Fauna kill grants no credit")
		var bags := mine.chests.filter(func(c):return c.cat=="corpse" and c.container.get_by_uid(id)!=null)
		_check(bags.size()==1 and bags[0].container.get_by_uid(id)==packed,"Death leaves the same physical cargo exactly once")
		if not bags.is_empty():
			mine.player.position = bags[0].pos
			mine._try_interact_in_raid()
			_check(mine.loot_modal.visible and is_same(mine._open_chest,bags[0]),"The player can search the pack at the death site")
			if mine.loot_modal.visible: mine.loot_modal.close_modal()
	else:
		_check(await _until("escaped",780),"Escape requires reaching the passage and waiting")
		_check(plan.done and mine.tile_world.rivals.is_empty() and not site.opened and site.get("picked_over",false),"Departure leaves traces, not discovery credit")
		_check(not mine.chests.any(func(c):return c.container.get_by_uid(id)!=null),"Escaped loot is absent from the mine")
	await _remove()

func _ecosystem() -> void:
	_build(9,"shallow",975106)
	var hp := GameState.hp
	var value := GameState.gold
	var history := mine.rivals.history
	await _until("fallen",2460)
	_check(history.any(func(h):return h.event in ["windup","aim"]),"Rival fights in the simulated gallery with the player still at the landing")
	_check(GameState.hp==hp and GameState.gold==value and mine.kills_count==0,"Offscreen combat does not reward or hurt the player")
	var entry: Vector2 = mine.rivals.routes[0].origin
	var cell := mine.tile_world.world_to_tile(entry)
	mine.tile_world.set_tile(cell.x,cell.y-1,TileWorld.T_STONE)
	for i in 18: await get_tree().physics_frame
	_check(mine.rivals.nearest(entry,3)<0,"A sealed tunnel is removed from the live navigation graph")
	await _remove()

func _run() -> void:
	SaveSystem.save_path = "user://rival_checks_%s.json"%OS.get_process_id()
	await _survey()
	await _crossfire()
	await _generation()
	for result in ["down","escape","tie"]: await _race(result)
	await _ecosystem()
	print("RIVALS | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)
