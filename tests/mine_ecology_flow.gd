extends "res://tests/rivals_flow.gd"
## Isolated rule and collision fixtures. Title-menu replays have their own driver.
const Habitat := preload("res://scripts/world/mine_ecology.gd")
const Behaviour := preload("res://scripts/entities/mine_habit.gd")
const Harvest := preload("res://scripts/data/mine_harvest.gd")
const M := Behaviour.Mutation

func _census() -> void:
	var posts := {}
	var profiles := {}
	var wild := {}
	for n in 9:
		_build(55,"abyss",416333+n*127)
		var eco := mine.ecology
		var route := mine.rivals.routes
		for dx in range(2,6):
			var lip := AbyssRaidScene.DEEP_ROPE_FOOT + Vector2i(dx,0)
			_check(mine.tile_world.get_tile(lip.x,lip.y)!=TileWorld.T_EMPTY,"Landing covers the roll from the rope")
		_check(eco!=null and not eco.dens.is_empty(),"Existing strata have visible mouths")
		_check(route.size()<=5,"No extra population budget for the third unit")
		for plan in route:
			profiles[plan.profile] = true
			if plan.has("squad"): posts[plan.origin] = true
		for trap in mine.dart_traps:
			_check(not mine.extractions.any(func(e):return e.pos.distance_to(trap.pos)<96),"Trap clear of the final exit layout")
		for den in eco.dens:
			_check(eco._clear(den.cell) and not mine._is_in_safe_zone(den.cell.x,den.cell.y) and not mine._on_exit_platform(den.at),"Nest floor free and off all landings")
			_check(not mine._boss_gates.values().any(func(g):return den.at.distance_to(g.pos)<116),"Boss doors stay clear")
		for mob in eco.residents:
			_check(mob.habit!=null and not mob.is_boss() and mob.crew==0,"Ecology applies once to natives only")
			wild[mob.kind] = true
		await _remove()
	_check(posts.size()>=3 and profiles.size()>=3,"Routes and teams vary between layouts")
	_check(wild.size()==12,"All twelve resident species receive a behaviour")
	_check(Habitat.mutation_rate(3,3,true)==0 and Habitat.mutation_rate(1,6,false)==0,"Starter protection overrides the blood moon")
	print("ECOLOGY CENSUS | ",posts.keys()," / ",profiles.keys())

func _outriders() -> void:
	_build(55,"abyss",250761)
	var plans := mine.rivals.routes
	if plans.is_empty() or plans[0].profile!="outriders":
		_check(false,"Expected a three-member team on this reference map")
		await _remove()
		return
	for mob in mine.ecology.residents: mob.queue_free()
	var team = plans[0].squad
	for i in 155: await get_tree().physics_frame
	_check(team.members.size()==3 and plans.size()<=5,"Rare third member uses an existing itinerary slot")
	if team.members.size()==3:
		var carrier = team.members[2]
		var guard = team.members[0]
		_check(carrier.role==0 and not carrier._guarding and guard._guarding,"Only the actual shield bearer raises a shield")
		guard.body.crossfire(800,150,6,Vector2.ZERO)
		_check(carrier._leaving and mine.rivals.history.any(func(h):return h.event=="rout"),"A nearby picker breaks on losing its guard")
		print("OUTRIDERS | ",mine.raid_seed)
	await _remove()

func _den_rules() -> void:
	_build(18,"crypt",416333)
	var eco := mine.ecology
	var world := mine.tile_world
	for mob in eco.residents: mob.free()
	eco.residents.clear()
	var den: Dictionary = eco.dens[0]
	for d in eco.dens:
		if d.tier==2 and d.at.x<45*16: den=d; break
	var step := Vector2(110,0)
	for offset: Vector2 in [step,-step,step*1.5,-step*1.5,Vector2(0,110),Vector2(0,-110)]:
		mine.player.position = den.at+offset
		var t := world.world_to_tile(mine.player.position)
		if not mine._is_in_safe_zone(t.x,t.y) and not mine._on_exit_platform(mine.player.position): break
	eco.tick(90.0)
	_check(eco.spawned==0,"Elapsed time cannot create a patrol")
	var home := Vector2(mine.landing_tile())*16
	for i in 6: world.noise_emitted.emit(home,360)
	_check(eco.alarm_count==0,"Spawn protection cannot charge dens")
	for i in 4: world.noise_emitted.emit(den.at,130)
	_check(den.pulse>0 and not den.spent,"Local disturbance first shakes the nest")
	eco.tick(1)
	_check(eco.spawned==0,"No damage during the audible cue")
	eco.tick(.2)
	_check(den.spent and eco.spawned==1 and eco.residents[0].habit!=null,"One resident arrives from a real opening")
	eco.tick(30)
	for i in 6: world.noise_emitted.emit(den.at,120)
	_check(den.pulse==0,"Exhausted nests cannot be farmed")
	var second: Dictionary = eco.dens.filter(func(d):return not d.spent)[0]
	for i in 4: world.noise_emitted.emit(second.at,110)
	var cell: Vector2i = second.cell
	var dug := world.damage_tile(cell.x,cell.y,10000,8)
	_check(dug.broken and second.spent and not second.sprite.visible and second.pulse==0,"Mining the keystone cancels the wave")
	await _remove()

func _creature(kind: String, trait_id: int, at: Vector2) -> CaveEnemy:
	var mob := CaveEnemy.spawn(mine.entity_layer,mine.tile_world,at,kind,2)
	var habit := Behaviour.new()
	mob.habit = habit
	mob.add_child(habit)
	mine.ecology.residents.append(mob)
	habit.start(mine.ecology,mob,trait_id,false)
	return mob

func _encounters() -> void:
	# Three resident guards converged immediately on this early crypt approach.
	_build(9,"crypt",739541)
	var posts: Array[Vector2] = []
	var shared := true
	for mob in mine.ecology.residents:
		if mob.depth_tier != 2 or mob.kind not in ["skeleton","sniper_skeleton"]: continue
		for at in posts:
			if at.distance_to(mob.position) < 192.0: shared = false
		posts.append(mob.position)
	_check(shared and not posts.is_empty(),"Neighbouring early crypt caches share sentries")
	await _remove()
	_build(57,"crypt",464344)
	_check(not mine.dart_traps.any(func(t):return mine.extractions.any(func(e):return t.pos.distance_to(e.pos)<96)),"No repeated darts on the paid cart")
	await _remove()
	_build(19,"crypt",118991)
	var eco := mine.ecology
	var floor_at := Vector2(60.5,78)*16
	var plate := _creature("skeleton",M.CRYSTAL,floor_at)
	mine.player.position = floor_at+Vector2(19,0)
	plate._spr.flip_h = false
	var second := _creature("skeleton",M.BLOOD,floor_at)
	plate._close_target = mine.player.get_instance_id()
	plate._close_cast = true
	_check(second._yield_melee(mine.player),"Melee tells on the same target do not stack")
	plate._close_cast = false
	plate._recover_left = 0.40
	_check(second._yield_melee(mine.player),"A counter window after the first release")
	plate._recover_left = 0.0
	_check(not second._yield_melee(mine.player),"Next resident can now strike")
	second.queue_free()
	_check(plate.habit.release_step(mine.player)<0,"Recovery opens space opposite the attack")
	mine.player.position = floor_at-Vector2(19,0)
	_check(plate.habit.release_step(mine.player)==0,"Recovery cannot chase a roll through the attacker")
	var shell: int = plate.habit.shell
	var hp := plate.hp
	plate.crossfire(6,0,1,Vector2.ZERO)
	_check(plate.hp==hp and plate.habit.shell<shell,"Crystal absorbs a hit before HP")
	plate.crossfire(700,60,6,Vector2.ZERO)
	_check(eco.samples==0 and plate.is_queued_for_deletion(),"No hero reward for crossfire")
	var blood := _creature("skeleton",M.BLOOD,floor_at)
	blood.hp -= 10
	hp = blood.hp
	blood.habit.landed()
	var after := blood.hp
	blood.habit.landed()
	_check(after>hp and after==blood.hp,"One sip per hit window")
	var guard := _creature("abyss_shieldbearer",M.VETERAN,floor_at)
	_check(guard.habit.intercept(22,false,false)==22 and guard.habit.intercept(22,false,true)==11 and guard.habit.intercept(22,false,true)==22,"Front parry spends precisely one guard")
	var phantom := _creature("goblin_bomber",M.WRAITH,floor_at)
	phantom.habit.intercept(4,false,true)
	_check(phantom.habit._shimmer>0 and phantom.habit._cool>0,"Visible evasive phase with cooldown")
	var fungus := _creature("skeleton",M.FUNGUS,floor_at)
	fungus.hp -= 10
	hp = fungus.hp
	fungus.habit.consider(null,4.0)
	_check(fungus.hp>hp and fungus.hp<=fungus.max_hp,"Fungal regeneration stays within max HP")
	fungus.take_combat_hit(500,50,5,Vector2.ZERO)
	_check(fungus._rupturing and fungus._fuse_t>0 and eco.samples==0,"Fungal death waits for the flash")
	var rage := _creature("sniper_skeleton",M.RAGE,floor_at)
	rage.hp = 1
	rage._act_cd = 1
	rage.habit.consider(null,.4)
	_check(rage._act_cd<1 and rage._telegraph_t==0,"Rage speeds up recovery without removing the windup")
	var slime := _creature("slime",M.NONE,floor_at)
	var drop := WorldDrop.spawn(mine.entity_layer,mine.tile_world,floor_at-Vector2(0,6),"ore_copper",3)
	var item := drop._original
	drop._grounded = true
	slime.habit.consider(null,.4)
	_check(slime.habit.stomach==item and drop.is_queued_for_deletion(),"Slime takes a real loose stack")
	slime.crossfire(500,50,5,Vector2.ZERO)
	var returned := mine.entity_layer.get_children().filter(func(n):return n is WorldDrop and not n.is_queued_for_deletion() and n._original==item)
	_check(returned.size()==1 and item.count==3 and item.raid_count==3,"Swallowed stack returns once with its origin")
	for i in 8:
		var mob := _creature("skeleton",M.CRYSTAL,floor_at)
		mob.take_combat_hit(900,100,6,Vector2.ZERO)
	_check(eco.samples==6,"Harvest supply per run is bounded")
	var stock := GridInventory.new(4,4)
	stock.stock_loot("ore_copper")
	mine._spawn_loot_bag(floor_at+Vector2(-320,0),stock,"test")
	var bag: Dictionary = mine.chests.back()
	_check(not mine.rivals.available(bag),"A player bag is never a target")
	mine.rivals.mark_salvage(bag,1)
	_check(not mine.rivals.available(bag),"Recovering a bag takes priority")
	mine.rivals._clock += 6.1
	_check(mine.rivals.available(bag),"Abandoned non-player cargo becomes contestable")
	mine._open_chest = bag
	_check(not mine.rivals.available(bag),"Player opening a bag wins a tie")
	await _remove()

func _cargo() -> void:
	GameState.reset_new_game()
	var heart := ItemInstance.create("relic_heart_of_moon")
	GameState.backpack.items.append(heart)
	_check(not AbyssRaidScene.red_exposed(),"Old red does not change the return cue")
	heart.raid_count = 1
	heart.searched = false
	_check(not AbyssRaidScene.red_exposed(),"No reveal before inspection")
	heart.searched = true
	_check(AbyssRaidScene.red_exposed(),"New exposed red starts pulse")
	GameState.backpack.items.erase(heart)
	GameState.safe_box.items.append(heart)
	_check(not AbyssRaidScene.red_exposed(),"Securing a red ends pulse")
	GameState.safe_box.items.erase(heart)
	GameState.rig_inv.items.append(heart)
	_check(AbyssRaidScene.red_exposed(),"Moving to rig resumes pulse")
	heart.insured = true
	_check(not AbyssRaidScene.red_exposed(),"Insured red is safe")
	GameState.rig_inv.items.erase(heart)
	var core := ItemInstance.create("relic_abyss_core")
	core.raid_count = 1
	GameState.backpack.items.append(core)
	_check(not AbyssRaidScene.red_exposed(),"Gold alone does not start pulse")


func _economy() -> void:
	GameState.reset_new_game()
	var gold := GameState.gold
	var recipes := 0
	for id: String in Harvest.items():
		var data := ItemDB.get_item(id)
		_check(ItemCardStats.has_details(data) and StashCases.accepts(id,"case_parts") and not StashCases.accepts(id,"case_curios"),"Material is inspectable and stores in the right case")
		_check(data.cat=="material" and data.weight>0 and data.w*data.h<=2 and data.sell_value<=22,"Compact and inexpensive material")
		_check(InventorySkin.item_preview(id).get_width()==144 and InventorySkin.item_icon(id).get_width()==48,"Two distinct art masters")
		_check(GameState.loot_buyback_price(id,"alchemy")==-1 and GameState.merchant_buyback_price(id,"smith")>0,"Sell individually, exclude from antique buyback")
	for id: String in GameState.ORE_RECIPES:
		if not id.begins_with("recover_"): continue
		var recipe: Dictionary = GameState.ORE_RECIPES[id]
		var material: String = recipe.ores.keys()[0]
		var expected := GameState.count_all_owned(recipe.out)+int(recipe.qty)
		GameState.stash.add_item_auto(material,recipe.ores[material])
		_check(GameState.craft_supply_from_ores(id).ok and GameState.count_all_owned(recipe.out)==expected,"Craft output reconciles with input")
		_check(not GameState.craft_supply_from_ores(id).ok,"No double spend")
		recipes+=1
	_check(recipes==11 and GameState.gold==gold,"Processing never grants coins")
	GameState.stash.add_item_auto("harvest_plate",1)
	var armor := ItemInstance.create("arm_hunter_coat")
	GameState.equip_slots.armor = armor
	armor.durability -= 15
	_check(GameState.patch_equipped().ok and is_equal_approx(armor.get_max_durability()-armor.durability,3.0) and GameState.count_all_owned("harvest_plate")==0,"Repair consumes one plate with no overflow")
	GameState.stash.add_item_auto("harvest_resin",1)
	GameState.stash.add_item_auto("harvest_gland",1)
	_check(GameState.trade_collectibles("alchemy","alchemy_extract").ok and GameState.count_all_owned("harvest_resin")==0,"Apothecary takes extracts")
	GameState.consume_any_owned("ore_bloodstone",GameState.count_all_owned("ore_bloodstone"))
	GameState.stash.add_item_auto("harvest_shade",1)
	_check(GameState.reforge_material(true)=="harvest_shade","Only substitute when bloodstone is absent")
	_check(GameState.reforge_gear(armor,true).ok and GameState.count_all_owned("harvest_shade")==0,"Master service spends the selected alternative")

func _run() -> void:
	SaveSystem.save_path = "user://ecology_%s.json"%OS.get_process_id()
	_cargo()
	_economy()
	await _den_rules()
	await _encounters()
	await _census()
	await _outriders()
	print("MINE ECOLOGY | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)
