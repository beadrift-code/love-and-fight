extends Node
## Static encounters for reproducible comparisons. Run boss_arena_flow for moving targets.

const SCENARIOS := [
	["bat",1,48,3],
	["shadow_assassin",2,48,1],
	["shadow_assassin",2,168,1],
	["lava_golem",3,58,1],
	["mini_fungal_colossus",2,78,1],
]
const TRIALS := 4
const STEP := 1.0 / 60
const METRICS := ["首击命中","首击伤害","循环伤害","击杀","动作数","耗体","耗弹","磨甲","破韧窗口","打断","首击削韧","首击磨甲"]
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _reset_loadout() -> void:
	GameState.reset_new_game()
	GameState.active_partner_id = ""
	GameState.prologue_seen = true
	GameState.rig_inv.clear()
	GameState.backpack.clear()


func _loot_regressions() -> void:
	var world := RandomNumberGenerator.new()
	var legacy := RandomNumberGenerator.new()
	world.seed = 461406
	legacy.seed = world.seed
	var seen := {}
	var ranged := 0
	const PICKS := 2400
	for i in PICKS:
		var id := ItemDB.pick_random_weapon_by_tier(world,1,6)
		legacy.randi()
		seen[id] = true
		ranged += int(ItemDB.get_item(id).wtype == "ranged")
	_check(world.state == legacy.state,"Weapon rolls alter subsequent rooms on an existing seed")
	_check(seen.size() == 70,"Some weapon models cannot drop")
	_check(absi(2 * ranged - PICKS) < PICKS / 10,"Melee/ranged rate is biased by model count")
	_check(ItemDB.pick_random_weapon_by_tier(world,9,9) == "" and world.state == legacy.state,"Empty weapon pool consumed a world roll")


func _run() -> void:
	AudioManager.muted = true
	SaveSystem.save_path = "user://weapon_balance_%d.json" % OS.get_process_id()
	_reset_loadout()
	_loot_regressions()
	_regressions()
	_reset_loadout()
	var path := OS.get_environment("LAF_WEAPON_TABLE")
	var output: FileAccess
	if not path.is_empty():
		output = FileAccess.open(path,FileAccess.WRITE)
		_check(output != null,"Cannot write " + path)
		if output:
			var headings := ["型号","名称","阶段","目标","矿层","距离","数量","格数","千克","未保险估值","武器维修费","装填秒","噪声半径","惊动数","单次承伤","护甲维修费"]
			for group in ["普攻","招牌"]:
				for key in METRICS: headings.append(group + key)
			output.store_csv_line(PackedStringArray(headings))
	var ids := ItemDB.get_items_by_cat("weapon")
	ids.sort()
	_check(ids.size() == 70,"Catalogue size changed")
	for id: String in ids:
		_evaluate(id,output)
		await get_tree().process_frame
	if output: output.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path))
	print("WEAPON BALANCE | %d weapons | %d trials | %d failures" % [ids.size(),ids.size()*SCENARIOS.size()*TRIALS*2,failures])
	get_tree().quit(int(failures > 0))


func _equip(gear: ItemInstance, data: Dictionary) -> void:
	GameState.equip_slots.primary = gear
	GameState.equip_slots.secondary = ItemInstance.create("wpn_shortsword") if data.subtype == "shield" else null
	GameState.primary_mag = {"ammo_id":ItemDB.default_ammo(gear),"count":int(data.get("mag_size",0))}
	GameState.stamina = GameState.get_max_stamina()
	GameState.hp = GameState.get_max_hp()


func _evaluate(id: String, output: FileAccess) -> void:
	var gear := ItemInstance.create(id)
	var data := gear.combat_definition()
	_equip(gear,data)
	var reload_time := 0.0
	if data.wtype == "ranged":
		GameState.rig_inv.clear()
		GameState.rig_inv.add_item_auto(ItemDB.default_ammo(gear),int(data.mag_size))
		GameState.primary_mag.count = 0
		var player := PlayerSide.new()
		add_child(player)
		_check(player.start_reload(),"Cannot reload " + id)
		reload_time = player.reload_total
		_check(player._finish_reload(false) and GameState.loaded_rounds() == data.mag_size,"Incomplete reload " + id)
		player.free()
	var radius := PlayerSide.Moves.noise_radius(data)
	var heard := 0
	for distance in [32,48,80,128,160,192]:
		var observer := CaveEnemy.new()
		observer.position = Vector2(0,distance)
		observer.on_noise_heard(Vector2.ZERO,radius)
		heard += int(observer.alert_timer > 0)
		observer.free()
	for scenario in SCENARIOS:
		var row: Array = [id,data.name,data.rarity] + scenario + [gear.get_base_size().x * gear.get_base_size().y,gear.get_weight_kg(),gear.unit_value(),GameState.repair_weight(gear),reload_time,radius,heard]
		row.append_array(_contact_cost(gear,data,scenario))
		for signature in [false,true]:
			var totals: Array[float] = []
			totals.resize(METRICS.size())
			for trial in TRIALS:
				_equip(gear,data)
				seed(92831 + trial)
				var sample := _sample(data,scenario,signature)
				for index in totals.size(): totals[index] += float(sample[index]) / TRIALS
			if scenario[0] == "shadow_assassin" and scenario[2] == 48:
				_check(totals[0] > 0 and totals[5] > 0,"No close hit or cost %s, signature=%s" % [id,signature])
			row.append_array(totals)
		if output:
			var values := PackedStringArray()
			for value in row: values.append(String.num(value,3) if value is float else str(value))
			output.store_csv_line(values)


func _contact_cost(gear: ItemInstance, data: Dictionary, scenario: Array) -> Array:
	_equip(gear,data)
	var room := Node2D.new()
	add_child(room)
	var player := PlayerSide.new()
	room.add_child(player)
	var enemy := CaveEnemy.spawn(room,null,Vector2(30,0),scenario[0],scenario[1])
	var hp := GameState.hp
	var armor_health := {}
	for slot in ["helmet","armor","legs"]:
		var piece: ItemInstance = GameState.equip_slots[slot]
		if piece != null: armor_health[slot] = piece.durability
	player.take_ballistic_damage(enemy.contact_dmg,10,enemy.attack_pen,Vector2.ZERO,enemy.kind,enemy)
	var result := [hp-GameState.hp,GameState.get_repair_all_cost()]
	for slot in armor_health: GameState.equip_slots[slot].durability = armor_health[slot]
	room.free()
	return result


func _sample(data: Dictionary, scenario: Array, signature: bool) -> Array:
	var room := Node2D.new()
	add_child(room)
	var player := PlayerSide.new()
	room.add_child(player)
	var enemies: Array[CaveEnemy] = []
	for index in int(scenario[3]):
		var enemy := CaveEnemy.spawn(room,null,Vector2(scenario[2]+index*30,0),scenario[0],scenario[1])
		enemy._spr.flip_h = true
		enemy._telegraph_t = 0.5
		enemies.append(enemy)
	var aim := Vector2(scenario[2],-14)
	var stamina := GameState.stamina
	var rounds := GameState.loaded_rounds()
	var steps := WeaponBehaviors.combo_max_steps(data.subtype) if data.wtype == "melee" else rounds
	var performed := 0
	var first := 0
	var damage := 0
	var kills := 0
	var openings := 0
	var wear := 0.0
	var stops := 0
	var first_poise := 0.0
	var first_wear := 0.0
	for index in (1 if signature else steps):
		if kills == enemies.size() or (data.wtype == "ranged" and GameState.loaded_rounds() == 0): break
		if GameState.stamina < PlayerSide.Moves.cost(data): break
		if signature:
			_signature(player,data,aim)
		else:
			player._attack_with_weapon(aim)
		while player._melee_phase != PlayerSide.MeleePhase.NONE:
			player._update_melee_timeline(STEP)
		for node in room.get_children():
			if node is Projectile:
				while not node.is_queued_for_deletion():
					node._physics_process(STEP)
		performed += 1
		damage = 0
		kills = 0
		for enemy in enemies:
			damage += enemy.max_hp - maxi(0,enemy.hp)
			kills += int(enemy.hp <= 0)
			if enemy.vulnerable_t > 0 and enemy.hp > 0: openings = 1
			if index == 0:
				first_poise += enemy.max_poise - enemy.poise
				first_wear += enemy.max_armor_dur - enemy.armor_dur
		if index == 0: first = damage
	for enemy in enemies:
		wear += enemy.max_armor_dur - enemy.armor_dur
		stops += int(enemy._telegraph_t <= 0 and enemy.hp > 0)
	room.free()
	return [int(first>0),first,damage,kills,performed,stamina-GameState.stamina,rounds-GameState.loaded_rounds(),wear,openings,stops,first_poise,first_wear]


func _signature(player: PlayerSide, data: Dictionary, aim: Vector2) -> void:
	match data.subtype:
		"shield","handcannon","crossbow":
			if data.subtype == "crossbow": player._sight_time = PlayerSide.Moves.sight_seconds(data)
			_check(WeaponBehaviors.perform_alt_skill(player,data,aim),"Alternate " + data.id)
		"flail":
			player._charge_hold_t = WeaponBehaviors.charge_threshold("flail")
			player._update_flail_whirlwind(STEP,data)
		_:
			_check(WeaponBehaviors.execute_charged_attack(player,data,aim,WeaponBehaviors.charge_threshold(data.subtype)),"Charged " + data.id)


func _regressions() -> void:
	for side in [-1,1]:
		var room := Node2D.new()
		add_child(room)
		var player := PlayerSide.new()
		room.add_child(player)
		var gear := ItemInstance.create("wpn_mlock_t6_abyss")
		var data := gear.combat_definition()
		_equip(gear,data)
		var foe := CaveEnemy.spawn(room,null,Vector2(side*30,0),"shadow_assassin",2)
		_signature(player,data,foe.position-Vector2(0,14))
		GameState.equip_slots.primary = ItemInstance.create("wpn_dag_t6_reaper")
		GameState.hp -= 25
		var before := GameState.hp
		for child in room.get_children():
			if child is Projectile: child._physics_process(1.0/30)
		_check(foe.hp < foe.max_hp and GameState.hp == before,"Passing the muzzle hits once without borrowing lifesteal")
		room.free()
	for id in ["wpn_dag_t1_shiv","wpn_dag_t3_fang","wpn_blade_t3_katana","wpn_sword_t6_sovereign"]:
		var room := Node2D.new()
		add_child(room)
		var player := PlayerSide.new()
		room.add_child(player)
		var gear := ItemInstance.create(id)
		var data := gear.combat_definition()
		_equip(gear,data)
		var foe := CaveEnemy.spawn(room,null,Vector2(44,0),"lava_golem",3)
		foe._spr.flip_h = true
		var initial := GameState.stamina
		player._attack_with_weapon(Vector2(150,-19))
		player._update_melee_timeline(0.25)
		_check(is_equal_approx(initial-GameState.stamina,data.stamina_cost),"Listed stamina " + id)
		_check(foe.bleed_stacks == int(data.get("inflict_bleed",false)),"Native bleed " + id)
		if data.beam:
			var far := CaveEnemy.spawn(room,null,Vector2(132,0),"lava_golem",3)
			var contact_hp := foe.hp
			for node in room.get_children():
				if node is Projectile:
					for frame in 24:
						if node.is_queued_for_deletion(): break
						node._physics_process(STEP)
			_check(contact_hp < foe.max_hp and foe.hp == contact_hp and far.hp < far.max_hp,"Arc extends a swing without a duplicate hit")
		room.free()
	_volley_regressions()
	_swept_hits()
	_stacked_effects()


func _swept_hits() -> void:
	# Spawn the farther target first and cross both in one slow frame.
	for side in [-1,1]:
		var room := Node2D.new()
		add_child(room)
		var far := CaveEnemy.spawn(room,null,Vector2(side*74,0),"shadow_assassin",2)
		var near := CaveEnemy.spawn(room,null,Vector2(side*18,0),"shadow_assassin",2)
		var flank := CaveEnemy.spawn(room,null,Vector2(side*18,30),"shadow_assassin",2)
		var shot := Projectile.spawn(room,null,Vector2(0,-12),Vector2(side*900,0),30,0,Color.WHITE)
		shot.blast_radius = 40
		shot.pen_level = 6
		shot.crit_chance = 0
		shot._physics_process(0.1)
		_check(near.hp < near.max_hp and far.hp == far.max_hp,"First target on the path receives the hit")
		_check(flank.hp < flank.max_hp,"Splash stays at contact rather than the frame endpoint")
		room.free()


func _volley_regressions() -> void:
	for amount in [1,2,3]:
		var room := Node2D.new()
		add_child(room)
		var player := PlayerSide.new()
		room.add_child(player)
		var bow := ItemInstance.create("wpn_sbow_t6_eclipse")
		var data := bow.combat_definition()
		_equip(bow,data)
		GameState.primary_mag.count = amount
		player._attack_with_weapon(Vector2(120,-19),PlayerSide.Moves.CHORD)
		var shots := room.get_children().filter(func(node): return node is Projectile)
		_check(shots.size() == amount and GameState.loaded_rounds() == 0 and shots[0].damage > data.damage,
			"Multi-string chord preserves the actual arrow count and upgrades damage")
		room.free()
	for id in ["wpn_scattergun","wpn_hcan_t6_doom","wpn_hcan_t4_mortar"]:
		for alternate in [false,true]:
			var room := Node2D.new()
			add_child(room)
			var player := PlayerSide.new()
			room.add_child(player)
			var gear := ItemInstance.create(id)
			gear.affixes = [{"id":"breaker","value":35}]
			var data := gear.combat_definition()
			_equip(gear,data)
			if alternate: player.perform_secondary_action(Vector2(150,-19))
			else: player._attack_with_weapon(Vector2(150,-19))
			var wear := 0.0
			for node in room.get_children():
				if node is Projectile:
					wear += node.armor_dmg
					if not alternate: _check(node.point_blank_falloff == (data.pellets>1),"Only scatter falls off " + id)
			var ammo := ItemDB.get_item(GameState.primary_mag.ammo_id)
			var budget := float(data.armor_dmg) * float(ammo.get("armor_dmg_mult",1)) * (1.45 if alternate else 1.0)
			_check(is_equal_approx(wear,budget) and GameState.loaded_rounds()==data.mag_size-1,"Single armor budget per shot " + id)
			room.free()


func _stacked_effects() -> void:
	var room := Node2D.new()
	add_child(room)
	var player := PlayerSide.new()
	room.add_child(player)
	var weapon := ItemInstance.create("wpn_crossbow")
	var data := weapon.combat_definition()
	_equip(weapon,data)
	GameState.primary_mag.count = 0
	GameState.rig_inv.add_item_auto("ammo_bolt",8)
	_check(player._finish_reload(true),"Prepare a perfect reload")
	GameState.equip_slots.primary = ItemInstance.create(weapon.def_id)
	_check(not player.consume_reload_bonus(),"A copy cannot steal a perfect reload")
	GameState.equip_slots.primary = weapon
	player._sight_time = PlayerSide.SIGHT_FULL
	player.perform_secondary_action(Vector2(150,-19))
	var shot: Projectile = room.get_children().filter(func(node): return node is Projectile).back()
	_check(not player._active_reload_buff and shot.damage == roundi(data.damage * 1.95 * 1.3),"First skill spends the bonus once")
	var enemy := CaveEnemy.spawn(room,null,Vector2(44,0),"mini_fungal_colossus",2)
	enemy.armor_dur = 0
	enemy.marked_t = 1
	enemy.pinned_t = 1
	enemy.vulnerable_t = 1
	enemy.powder_t = 1
	enemy.take_combat_hit(100,0,1,Vector2.ZERO,false,false,0,true)
	_check(enemy.max_hp-enemy.hp==225 and enemy.marked_t==0 and enemy.powder_t==0 and enemy.vulnerable_t==0,
		"Overlapping states spend their triggers but do not exceed the shared limit")
	room.free()
