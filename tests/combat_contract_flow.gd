extends "res://tests/expedition_flow.gd"

const MINE := preload("res://scenes/world/abyss_raid.tscn")
const Moves := preload("res://scripts/combat/move_book.gd")


func _run() -> void:
	AudioManager.muted = true
	SaveSystem.save_path = "user://contract_test_%d.json" % OS.get_process_id()
	_contracts()
	_counter_choices()
	_loadout()
	_skills()
	await _field()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path))
	print("COMBAT CONTRACT FLOW | %d checks | %d failures" % [_checks,_failures])
	get_tree().quit(1 if _failures else 0)


func _contracts() -> void:
	GameState.reset_new_game()
	var legacy := GameState.to_save_dict()
	legacy.erase("contracts")
	GameState.load_save_dict(legacy)
	_check(GameState.contracts.size() == 6, "Older saves receive both jobs at each counter")
	var shop := ShopModal.new()
	add_child(shop)
	for merchant: String in ShopModal.STORES:
		shop.open_shop(merchant)
		shop._set_section("contracts")
		_check(shop._board.is_visible_in_tree() and shop._board.find_children("*","Button",true,false).size() == 2, "Two jobs at " + merchant)
		var pair: Array = GameState.Contracts.SPECIALTIES[merchant]
		GameState.merchant_spent[merchant] = 1800
		for id: String in pair:
			_check(GameState.merchant_gear_requirement(id).reason != "", "Opening days still apply to " + id)
		GameState.merchant_spent[merchant] = 0
	GameState.gold = 5000
	GameState.backpack.add_item_auto("ore_iron",1)
	_check(GameState.reforge_gear(GameState.equip_slots.primary,false).ok and GameState.contracts.smith1.progress == 1,"Successful reforge counts")
	_check(not GameState.reforge_gear(GameState.equip_slots.primary,true).ok and GameState.contracts.smith1.progress == 1,"Failed upgrade gives no additional credit")
	GameState.record_quest_progress("kill:bat",1)
	GameState.record_quest_progress("kill_mobs",5)
	GameState.prepare_night_raid(3853)
	GameState.backpack.add_item_auto("ore_copper",3,false,true,true)
	GameState.backpack.add_item_auto("find_scribing_awl",1,false,true,true)
	GameState.complete_raid_extraction("矿车",5,3,20)
	_check(SaveSystem.load_game() and GameState.contracts.smith0.progress == 5 and GameState.contracts.alchemy1.progress == 1,"Unclaimed progress survives day change and reload")
	_check(GameState.contracts.alchemy0.progress == 3 and GameState.contracts.furniture0.progress == 1,"Only extracted ore and finds qualify for return jobs")
	var balance := GameState.gold
	_check(GameState.claim_contract("smith0",0).ok and not GameState.claim_contract("smith0",0).ok and GameState.gold == balance and int(GameState.merchant_spent.smith) == 160,"Exactly one reputation payment")
	var path := SaveSystem.save_path
	SaveSystem.save_path = path.path_join("blocked.json")
	_check(not GameState.claim_contract("furniture1",0).ok and GameState.count_all_owned("find_scribing_awl") == 1 and GameState.merchant_spent.furniture == 0,"A failed save returns the material and standing")
	SaveSystem.save_path = path
	_check(GameState.claim_contract("furniture1",0).ok and GameState.count_all_owned("find_scribing_awl") == 0, "Delivery consumes the requested item")
	_check(SaveSystem.load_game() and not GameState.claim_contract("furniture1",0).ok, "Reload cannot pay a delivery twice")
	GameState._advance_to_next_day()
	_check(int(GameState.contracts.smith0.cycle) == 1 and not GameState.claim_contract("smith0",0).ok and GameState.contracts.alchemy1.progress == 1,"Only completed jobs rotate")
	GameState.day = 13
	GameState.merchant_spent.smith = 1800
	for merchant: String in ["alchemy","furniture"]:
		var id: String = GameState.Contracts.SPECIALTIES[merchant][1]
		shop.open_shop(merchant)
		shop._set_section("stock")
		_check(shop._offers[id].locked, "Smith progress cannot bypass " + merchant)
		GameState.merchant_spent[merchant] = 1800
		shop.refresh_shop()
		_check(not shop._offers[id].locked, "Specialist unlocks " + id)
	shop.free()
	GameState.reset_new_game()
	GameState.prepare_night_raid(3232)
	GameState.backpack.add_item_auto("ore_iron",3,false,true,true)
	GameState.fail_raid_death("矿坑",0,0,10)
	_check(GameState.contracts.alchemy0.progress == 0, "No return credit on defeat")


func _counter_choices() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.day = 3
	GameState.gold = 3000
	GameState.patron_seed = 104729
	var v := EstateBusiness.visitor()
	v.welcomed = true
	var original := int(v.offer)
	_check(not EstateBusiness.visit_action("evidence").is_empty() and not v.haggled,"Evidence is required for a safe counteroffer")
	for count in 3:
		v.found.append(count)
		_check(EstateBusiness.evidence_rate(v) == [6,10,14][count],"Each distinct clue improves the discount")
	_check(EstateBusiness.visit_action("evidence").is_empty() and v.offer == roundi(original*0.86) and not v.done,"Safe offer with three clues")
	var agreed := int(v.offer)
	_check(SaveSystem.load_game() and EstateBusiness.visitor().offer == agreed and not EstateBusiness.visit_action("haggle").is_empty(),"Reload preserves the agreement and refuses a second negotiation")
	var id := str(v.id)
	var owned := GameState.count_all_owned(id)
	_check(EstateBusiness.visit_action("deal").is_empty() and GameState.gold == 3000-agreed and GameState.count_all_owned(id) > owned,"One payment at the agreed price delivers the find")
	_check(not EstateBusiness.visit_action("deal").is_empty() and GameState.gold == 3000-agreed,"No second purchase")


func _loadout() -> void:
	GameState.reset_new_game()
	var shield := ItemInstance.create("wpn_shd_t2_kite")
	_check(not GameState.change_equipped("primary",shield,true).ok,"Cannot pair the shield with a crossbow")
	_check(GameState.slot_for_item_def(shield.def_id) == "secondary" and GameState.change_equipped("secondary",shield,true).ok,"Shield chooses the hand beside a sword")
	_check(GameState.paired_shield() == shield and not GameState.change_equipped("primary",null).ok,"A shield cannot remain alone")
	for id: String in ItemDB.get_items_by_cat("weapon"):
		var gear := ItemInstance.create(id)
		var legal: bool = ItemDB.get_item(id).subtype in ["sword","blade","mace"]
		_check(GameState.valid_hands(gear,shield)==legal and GameState.valid_hands(shield,gear)==legal,"Shield compatibility " + id)
	GameState.swap_primary_secondary_weapons()
	_check(GameState.paired_shield()==shield and GameState.equip_slots.primary==shield,"Swap keeps the shield linked")
	# Simulate a real pre-split save with a shield and a bow loaded with premium gun ammunition.
	GameState.equip_slots.secondary = ItemInstance.create("wpn_sbow_t1_oak")
	GameState.secondary_mag = {"ammo_id":"ammo_silver_ap","count":4}
	var original := GameState.count_all_owned("ammo_silver_ap")
	GameState.load_save_dict(GameState.to_save_dict())
	_check(GameState.equip_slots.primary == null and GameState.stash.get_by_uid(shield.uid) != null,"Legacy unpaired shield is physically returned after stash loading")
	_check(GameState.secondary_mag.ammo_id == "ammo_arrow" and GameState.secondary_mag.count == 0 and GameState.count_all_owned("ammo_silver_ap") == original+4,"Legacy premium rounds are refunded, never copied")
	GameState.secondary_mag = {"ammo_id":"ammo_lead","count":5}
	GameState.load_save_dict(GameState.to_save_dict())
	_check(GameState.secondary_mag.ammo_id == "ammo_arrow" and GameState.secondary_mag.count == 5,"Legacy bow converts its loaded lead once")
	GameState.reset_new_game()
	GameState.swap_primary_secondary_weapons()
	GameState.primary_mag.count = 0
	GameState.rig_inv.clear()
	GameState.rig_inv.add_item_auto("ammo_arrow",6)
	GameState.rig_inv.add_item_auto("ammo_lead",6)
	_check(GameState.reload_ammo_id().is_empty() and not GameState.reload_primary_weapon().ok,"Crossbow refuses arrows and gun ammo")
	GameState.backpack.add_item_auto("ammo_bolt",3)
	_check(GameState.reload_primary_weapon().ok and GameState.loaded_rounds()==3 and GameState.backpack.count_def("ammo_bolt")==0,"Reload takes actual bolts")
	GameState.equip_slots.secondary = ItemInstance.create("wpn_sbow_t1_oak")
	GameState.secondary_mag = {"ammo_id":"ammo_arrow","count":0}
	GameState.rig_inv.clear()
	GameState.backpack.clear()
	GameState.stash.clear()
	GameState.gold = 600
	for entry in GameState.restock_entries(): GameState.restock_targets[entry.id] = 0
	GameState.restock_targets.ammo_bolt = 7
	GameState.restock_targets.ammo_arrow = 5
	var quote := GameState.restock_quote()
	var supplied := GameState.quick_restock_preset()
	_check(quote.cost == 31 and supplied.cost == quote.cost and GameState.count_carried_item("ammo_bolt")==7 and GameState.count_carried_item("ammo_arrow")==5,"Mixed bow and crossbow resupply both types at the quoted cost")
	GameState.equip_slots.primary = ItemInstance.create("wpn_lbow_t1_yew")
	GameState.primary_mag = {"ammo_id":"ammo_arrow","count":0}
	_check(GameState.restock_entries().filter(func(entry):return entry.id=="ammo_arrow").size()==1 and not GameState.restock_quote().ok,"Two bows share one supply line")
	for pair in [[1,3,28],[2,3,68],[3,3,130],[4,3,206],[6,1,218],[1,6,27]]:
		var res := ItemDB.ranked_hit(200,10,pair[0],pair[1],100,100,pair[0],pair[1])
		_check(res.flesh_dmg == pair[2],"Rank and armor combine once " + str(pair))
	var broken := ItemDB.ranked_hit(200,10,1,3,0,100,1,0)
	_check(broken.flesh_dmg == 200 and broken.armor_wear == 0,"Broken armor cannot protect the hunter")


func _skills() -> void:
	GameState.reset_new_game()
	# Keep the native skill checks independent of the starting hunter coat's +4% critical chance.
	GameState.equip_slots.armor = null
	GameState.equip_slots.primary = null
	_check(GameState.equipped_weapon.is_empty() and GameState.active_weapon_data().is_empty() and Moves.rows({}).size() == 4,"Unarmed slot and move list never offer a free sword")
	_check(WeaponVfx.strike_for("crossbow")==WeaponVfx.Strike.FLETCH and WeaponVfx.strike_for("handcannon")==WeaponVfx.Strike.SHOT,"Ranged impacts use the correct atlas")
	var arena := Node2D.new()
	add_child(arena)
	var p := PlayerSide.new()
	arena.add_child(p)
	var target := Vector2(175,-19)
	for id in ["wpn_sbow_t1_oak","wpn_lbow_t1_yew","wpn_crossbow","wpn_mlock_t1_rust","wpn_hcan_t1_pipe"]:
		var gear := ItemInstance.create(id)
		GameState.equip_slots.primary = gear
		var family := GameState.hand_type(gear)
		var ammo := ItemDB.default_ammo(gear)
		GameState.primary_mag = {"count":1,"ammo_id":ammo}
		GameState.stamina = 100
		p.position = Vector2.ZERO
		p.velocity = Vector2.ZERO
		p._reset_combat_input()
		p._alt_skill_cd = 0
		p._action_cd = 0
		p._hitstop_t = 0
		p.reload_timer = 0
		var data := GameState.active_weapon_data()
		_check(not p.try_parry(),"No parry on " + family)
		if family == "crossbow":
			for frame in 36: p._weapon_buttons(1.0/60,false,true,0,false,target)
			_check(GameState.loaded_rounds()==1 and p._sight_time == PlayerSide.SIGHT_FULL,"Aim consumes nothing before release")
			p._weapon_buttons(1.0/60,false,false,0,false,target)
		else:
			p.perform_secondary_action(target,1.0)
		var shots := arena.get_children().filter(func(node):return node is Projectile)
		_check(shots.size() == (5 if family == "handcannon" else 1) and GameState.loaded_rounds()==0 and GameState.stamina==88,"One correct round and twelve stamina for " + family)
		if not shots.is_empty():
			var shot: Projectile = shots[0]
			_check(shot.spent_round.get("ammo")==ammo,"Captured ammo family " + family)
			if family == "crossbow":
				_check(shot.damage==roundi(data.damage*1.95) and is_equal_approx(shot.crit_chance,data.crit_chance+0.40),"Fully aimed bolt gets damage and critical bonuses")
			if family == "matchlock": _check(shot.bounces_left==2 and shot.applies_mark,"Tracer ricochets and marks")
			if family == "handcannon": _check(shots.front().spent_round==shots.back().spent_round and p._step_speed<0,"Fan shares a cartridge and recoils")
			for shot_node in shots: shot_node.free()
		if family in ["shortbow","longbow"]:
			for frame in 20: p._physics_process(1.0/60)
			_check(p.position.x<=-80,"Retreat travels at least 80 pixels even with forward input " + family)
		p._action_cd = 0
		p._alt_skill_cd = 0
		var old_stam := GameState.stamina
		_check(not WeaponBehaviors.perform_alt_skill(p,data,target) and GameState.stamina==old_stam,"An empty secondary cannot shoot or spend stamina")
	p.reload_timer = 0
	p._reset_combat_input()
	p._alt_skill_cd = 0
	p._action_cd = 0
	p.position = Vector2.ZERO
	p.velocity = Vector2.ZERO
	GameState.equip_slots.primary = ItemInstance.create("wpn_flail_t3_spiked")
	GameState.stamina = 100
	_move_key(KEY_D,true)
	_mouse(true)
	for i in 123: p._physics_process(1.0/60)
	_check(p._spin_progress() == 1 and is_zero_approx(p.velocity.x) and GameState.stamina < 80,"Maximum flail speed roots the moving hunter and drains stamina")
	for i in 245: p._physics_process(1.0/60)
	_check(p._charge_hold_t==0 and p._wait_release,"Holding through exhaustion does not resume for free")
	_mouse(false)
	_move_key(KEY_D,false)
	p._reset_combat_input()
	GameState.stamina = 100
	p.position = Vector2.ZERO
	var victim := CaveEnemy.spawn(arena,null,Vector2(92,0),"skeleton")
	p.perform_secondary_action(target)
	_check(victim._stun_t>0 and minf(victim.velocity.x,victim._pending_kb_vel.x)<0,"A chain draws a visible light enemy back")
	victim.free()
	GameState.equip_slots.primary = ItemInstance.create("wpn_shd_t2_kite")
	GameState.equip_slots.secondary = ItemInstance.create("wpn_shortsword")
	p._alt_skill_cd = 0
	p.perform_secondary_action(target)
	_check(p._shield_guard_timer>0 and not p.try_parry() and not p.is_parry_active() and p._step_distance>0,"Shield advances under guard without a parry window")
	arena.free()


func _field() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.prepare_night_raid(460541)
	var raid := MINE.instantiate() as AbyssRaidScene
	add_child(raid)
	var p := raid.player
	var w := raid.tile_world
	for enemy in get_tree().get_nodes_in_group("enemy"): enemy.free()
	raid._carve_rect(16,21,44,12,TileWorld.BG_CAVE_ROCK)
	for x in range(16,60): w.set_tile(x,33,TileWorld.T_MOSS_COBBLE)
	p.position = Vector2(33.5,33)*16
	p.velocity = Vector2.ZERO
	p.set_hotbar_slot(0)
	for i in 6: await get_tree().physics_frame
	p.set_physics_process(false)
	_check(p.is_on_floor(),"Field test starts on solid ground")
	_lamps(raid)
	_motion(p)
	_moves(p)
	_contact(p)
	_spacing(p)
	_move_key(KEY_K,true)
	_move_key(KEY_K,false)
	_check(raid.pause_modal._moves.visible and get_tree().paused and p.controls_locked,"K opens and pauses the live raid")
	await _capture("weapon-core.png")
	_check(_press(raid.pause_modal._moves,"进阶"),"Advanced moves are accessible from the short list")
	await _capture("weapon-advanced.png")
	_check(_press(raid.pause_modal._moves,"查看副手"),"Secondary keeps its own move set")
	_check(_press(raid.pause_modal._moves,"常用"),"Return to basic moves without closing the pause menu")
	await _capture("weapon-secondary.png")
	_move_key(KEY_K,true)
	_move_key(KEY_K,false)
	_check(not raid.pause_modal.visible and not get_tree().paused and not p.controls_locked,"K resumes the same raid")
	raid.queue_free()


func _lamps(raid: AbyssRaidScene) -> void:
	var p := raid.player
	var w := raid.tile_world
	var readings := {}
	for id in ["","helm_t1_miner","helm_iron_sallet","helm_abyss_crown","acc_night_owl_lens"]:
		GameState.equip_slots.helmet = ItemInstance.create(id) if id.begins_with("helm") else null
		GameState.equip_slots.acc1 = ItemInstance.create(id) if id.begins_with("acc") else null
		p.rig.update_rig(0.0,CharacterRig.AnimState.IDLE,1,0,false,false)
		raid._update_terraria_cave_lighting()
		readings[id] = w.get_tile_light_rgb(40,30).r
	print("LAMP SAMPLES ",readings)
	_check(readings[""] < readings.helm_t1_miner and readings.helm_t1_miner < readings.helm_iron_sallet,"Iron and copper beams brighten the grid in order")
	_check(readings.helm_abyss_crown > readings[""] and readings.acc_night_owl_lens > readings[""],"Crown and lens both improve ambient light")
	GameState.equip_slots.acc1 = null
	GameState.equip_slots.helmet = ItemInstance.create("helm_iron_sallet")
	p.rig.update_rig(0.0,CharacterRig.AnimState.IDLE,-1,PI,false,false)
	raid._update_terraria_cave_lighting()
	_check(w.get_tile_light_rgb(26,30).r > w.get_tile_light_rgb(40,30).r + 0.30,"Turning in place moves the projected light")
	p.set_hotbar_slot(2)
	p.rig.update_rig(0.0,CharacterRig.AnimState.IDLE,1,0,false,false)
	raid._update_terraria_cave_lighting()
	_check(w._torch_tile != TileWorld.NO_WALL and w.get_tile_light_rgb(40,30).r >= readings.helm_iron_sallet and w.get_tile_light_rgb(26,30).r > readings[""],"Held torch and helmet both shine")
	p.set_hotbar_slot(0)
	for y in range(21,33): w.set_tile(39,y,TileWorld.T_STONE)
	raid._update_terraria_cave_lighting()
	_check(w.get_tile_light_rgb(39,30).r > w.get_tile_light_rgb(40,30).r+0.30,"The beam stops on the first solid face")
	# Render-only bounce must not reveal a second room or extend the map survey.
	var sight := TileWorld.MineSight.new()
	var eye := Vector2i(33,30)
	var face := Vector2i(sight.RADIUS+6,sight.RADIUS)
	sight._build_mask(w,eye)
	_check(sight._mask.get_pixelv(face).r == 1 and sight._mask.get_pixelv(face+Vector2i.RIGHT).b == 0,"Light stops at a continuous thin wall")
	w.set_tile(40,30,TileWorld.T_STONE)
	w.set_tile(41,30,TileWorld.T_ORE_GOLD)
	sight._build_mask(w,eye)
	var bounce := sight._mask.get_pixelv(face+Vector2i.RIGHT)
	_check(bounce.b > 0 and bounce.b < 1 and not sight.surveys(w,eye,Vector2i(40,30)),"Reflected stone stays undiscovered")
	_check(sight._mask.get_pixelv(face+Vector2i(2,0)).b == 0,"Buried ore stays concealed")
	w.set_tile(40,30,TileWorld.T_EMPTY)
	w.set_tile(41,30,TileWorld.T_EMPTY)
	for y in range(21,33): w.set_tile(39,y,TileWorld.T_EMPTY)
	_check(sight.surveys(w,eye,Vector2i(40,30)),"Digging invalidates the old sight mask")
	sight._build_mask(w,eye)
	_check(sight._mask.get_pixelv(face+Vector2i.RIGHT).r == 1,"Opening the wall lights the passage")
	GameState.equip_slots.helmet = null
	raid._update_terraria_cave_lighting()
	_check(is_equal_approx(w.get_tile_light_rgb(40,30).r,readings[""]),"Removing all lamps restores baseline light")
	for id in [TileWorld.T_TORCH,TileWorld.T_LANTERN]:
		w.set_tile(40,30,id)
		raid._update_terraria_cave_lighting()
		_check(w.get_tile_light_rgb(40,30).r > 0.5,"Fixed torch or lantern lights the cave")
		w.set_tile(40,30,TileWorld.T_EMPTY)
		raid._update_terraria_cave_lighting()


func _mouse(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(430,164)
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _motion(p: PlayerSide) -> void:
	var original := p.position
	_move_key(KEY_D,true)
	for i in 15: p._physics_process(1.0/60)
	var running := p.velocity.x
	_mouse(true)
	for i in 38: p._physics_process(1.0/60)
	_check(running > 110 and is_equal_approx(p.velocity.x,running*0.5) and p._charge_ready_pinged,"Holding the actual attack button halves running speed")
	_mouse(false)
	_move_key(KEY_D,false)
	p._physics_process(1.0/60)
	_check(p._step_distance > 0 and is_equal_approx(GameState.stamina,80),"Charge consumes the base swing and a single follow-up")
	p._reset_combat_input()
	p._cancel_melee_swing()
	p.velocity = Vector2.ZERO
	p.position = original
	GameState.stamina = GameState.get_max_stamina()
	var foe := CaveEnemy.spawn(p.get_parent(),p.tile_world,original+Vector2(47,0),"bat")
	_check(foe.max_hp >= 50,"Shallow mob health has increased")
	_check(p._clear_step(68) > 0 and p._clear_step(68) <= 28,"The forward step preserves a fighting gap")
	foe.free()
	for y in range(27,33): p.tile_world.set_tile(36,y,TileWorld.T_STONE)
	p.begin_step(1,102)
	for i in 20: p._physics_process(1.0/60)
	_check(p.position.x <= 36*16-5.9 and p.position.x > original.x,"A lunging player stops before a solid wall at x=576, got %.2f" % p.position.x)
	for y in range(27,33): p.tile_world.set_tile(36,y,TileWorld.T_EMPTY)
	p.position = original
	p.velocity = Vector2.ZERO
	p._physics_process(1.0/60)


func _spacing(p: PlayerSide) -> void:
	var origin := p.position
	var primary: ItemInstance = GameState.equip_slots.primary
	var stamina := GameState.stamina
	var previous := 0.0
	for id in ["wpn_dag_t1_shiv","wpn_shortsword","wpn_mace_t1_club","wpn_spear_t1_pike"]:
		GameState.equip_slots.primary = ItemInstance.create(id)
		GameState.stamina = stamina
		p._cancel_melee_swing()
		p._combo_step = 0
		var foe := CaveEnemy.spawn(p.get_parent(),p.tile_world,origin+Vector2(90,0),"skeleton")
		p._attack_with_weapon(foe.position - Vector2(0,19))
		var distance := 90.0 - p._approach_distance(90,true)
		_check(distance > previous and distance < 90.0,"Increasing stopping distance for " + id)
		previous = distance
		foe.position.x = origin.x + distance
		p._poll_melee_hits()
		_check(p._melee_hit_ids.has(foe.get_instance_id()),"Hits at lunge limit for " + id)
		foe.free()
	p._cancel_melee_swing()
	p._step_distance = 0
	GameState.equip_slots.primary = primary
	GameState.stamina = stamina
	var front := CaveEnemy.spawn(p.get_parent(),p.tile_world,origin+Vector2(36,0),"skeleton")
	var rear := CaveEnemy.spawn(p.get_parent(),p.tile_world,origin+Vector2(39,0),"skeleton")
	front._act_cd = 8
	rear._act_cd = 8
	for i in 45:
		front._physics_process(1.0/60)
		rear._physics_process(1.0/60)
	_check(rear.position.x-front.position.x >= front.hit_radius+rear.hit_radius,"Two pursuers leave room on the same side")
	rear.free()
	for pull in [true,false]:
		front.position = origin + Vector2(36,0)
		front.velocity = Vector2(-340,0)
		p.grapple_active = true
		p._grapple_enemy = front
		p._grapple_pull_enemy = pull
		p.velocity = Vector2(365,0)
		p._update_grapple(1.0/60,false,0)
		_check(not p.grapple_active and p.velocity.x < 50 and (not pull or front.velocity.x > -50),"Enemy hook brakes before overlap")
	p.velocity = Vector2.ZERO
	p._slingshot_t = 0
	# Pin the hunter against a wall, then roll through both pursuers.
	var wall := floori(origin.x / 16.0) - 1
	for y in range(27,33): p.tile_world.set_tile(wall,y,TileWorld.T_STONE)
	rear = CaveEnemy.spawn(p.get_parent(),p.tile_world,origin+Vector2(67,0),"skeleton")
	rear._act_cd = 8
	front.velocity = Vector2.ZERO
	p._hitstop_t = 0
	p._roll_cd = 0
	GameState.stamina = GameState.get_max_stamina()
	_move_key(KEY_D,true)
	_check(p.try_dodge_roll(),"Roll starts in the corner")
	for i in 18:
		p._physics_process(1.0/60)
		front._physics_process(1.0/60)
		rear._physics_process(1.0/60)
	_move_key(KEY_D,false)
	_check(p.position.x > maxf(front.position.x,rear.position.x),"Roll escapes two pursuers at a wall")
	for y in range(27,33): p.tile_world.set_tile(wall,y,TileWorld.T_EMPTY)
	rear.free()
	front.free()
	p.switch_battlefield(p.tile_world,origin)
	GameState.stamina = stamina


func _contact(p: PlayerSide) -> void:
	var origin := p.position
	p.switch_battlefield(p.tile_world,origin)
	p._invuln_timer = 0
	var enemy := CaveEnemy.spawn(p.get_parent(),p.tile_world,origin+Vector2(36,0),"skeleton")
	enemy._observer = p
	enemy._act_cd = 8.0
	var before := GameState.hp
	var gap := enemy.hit_radius + 17.0
	for i in 55: enemy._physics_process(1.0/60)
	_check(absf(enemy.position.x - origin.x - gap) < 0.1,"Pursuit stops within contact range without crossing the player")
	_check(GameState.hp == before,"Mere contact cannot keep damaging the hunter")
	enemy._act_cd = 0
	for i in 12: enemy._physics_process(1.0/60)
	_check(enemy._close_cast and before==GameState.hp,"Close swing commits before damage")
	for i in 12: enemy._physics_process(1.0/60)
	_check(GameState.hp < before,"A committed close swing hits once")
	var struck := GameState.hp
	p._invuln_timer = 0
	for i in 35: enemy._physics_process(1.0/60)
	_check(GameState.hp==struck,"Recovery remains safe even without player invulnerability")
	_check(p._approach_distance(4,false) < 0.1 and p._approach_distance(-4,false) == -4,"Walking cannot crowd an enemy and retreat is free")
	enemy.position = origin + Vector2(-2,-13)
	enemy.velocity = Vector2(0,150)
	enemy.airborne_t = 0.6
	for i in 12: enemy._physics_process(1.0/60)
	_check(enemy.position.x <= origin.x - gap + 0.1 and enemy.is_on_floor(),"A falling enemy separates during launch recovery")
	enemy.position = origin + Vector2(2,0)
	enemy.velocity.x = 350.0
	enemy._avoid_overlap(1.0/60)
	_check(is_equal_approx(enemy.velocity.x,350.0),"Separation never reduces outward knockback")
	p.roll_timer = 0.15
	enemy.velocity = Vector2(-90,0)
	enemy._slide_with_wall_slam(1.0/60)
	_check(enemy.position.x < origin.x+1.0,"A dodge passes through without forced separation")
	p.roll_timer = 0.0
	enemy.position = origin + Vector2(3,-36)
	enemy.velocity = Vector2(-90,0)
	enemy._avoid_overlap(1.0/60)
	_check(enemy.velocity.x == -90,"An overhead jump can cross the player")
	enemy.free()


func _moves(p: PlayerSide) -> void:
	var target := p.position+Vector2(95,-19)
	var data := GameState.active_weapon_data()
	var original := GameState.stamina
	_move_key(KEY_W,true)
	p._physics_process(1.0/60.0)
	_check(p.is_on_floor(),"W alone does not jump")
	p._weapon_buttons(0.06,true,false,0,true,target)
	_check(p._melee_data.get("up_launch",false) and p._melee_data.aim_dir.y < -0.8,"Up + attack lifts instead of jumping")
	_move_key(KEY_W,false)
	p._reset_combat_input()
	p._cancel_melee_swing()
	var before := GameState.stamina
	p._weapon_buttons(0.016,false,true,0,false,target)
	p._weapon_buttons(0.016,true,true,0,false,target)
	p._weapon_buttons(0.016,true,true,0,false,target)
	_check(is_equal_approx(before-GameState.stamina,Moves.cost(data,"chord")) and p._melee_data.min_dot < -1.0 and p._parry_window == 0.0,"Chord costs once without a parry or light hit")
	p._reset_combat_input()
	p._cancel_melee_swing()
	_move_key(KEY_D,true)
	_move_key(KEY_D,false)
	_move_key(KEY_D,true)
	p._weapon_buttons(0.06,true,false,1,false,target)
	_check(p._step_distance > 0 and p._dash_hits == 2,"Double tap starts the sword chain")
	_move_key(KEY_D,false)
	p._reset_combat_input()
	p._cancel_melee_swing()
	p.perform_secondary_action(target,-1)
	_check(p._step_speed < 0 and p.is_parry_active(),"Directional right click combines the step and parry")
	p._reset_combat_input()
	GameState.stamina = 2
	p.perform_primary_action(target)
	_check(GameState.stamina == 2 and p._melee_phase == PlayerSide.MeleePhase.NONE and not p.try_dodge_roll(),"Exhaustion prevents partial-cost actions")
	GameState.stamina = original
	p.spend_stamina(30)
	p._recover_stamina(0.85,0)
	_check(is_equal_approx(GameState.stamina,original-30),"Rest delay")
	p._recover_stamina(1,0)
	_check(is_equal_approx(GameState.stamina,original-19),"Rest rate")
	var start := p.position.x
	_check(WeaponBehaviors.execute_charged_attack(p,data,target,1),"Charged sword releases")
	for i in 15: p._physics_process(1.0/60)
	_check(p.position.x-start > 60 and p.position.x-start < 75,"Charge travels a bounded distance under physics")
	_check(p.try_dodge_roll() and p._roll_jump() and p.velocity.y < -250,"Shift + jump launches from the ground")
	p._reset_combat_input()
	p.velocity = Vector2.ZERO
	p._cancel_melee_swing()
	var tested := {}
	for id: String in ItemDB.get_items_by_cat("weapon"):
		var weapon := ItemDB.get_item(id)
		_check(Moves.FORMS.has(weapon.subtype) and Moves.rows(weapon).size() >= 9,"Move table for " + id)
		if tested.has(weapon.subtype): continue
		tested[weapon.subtype] = true
		GameState.equip_slots.primary = ItemInstance.create(id)
		GameState.primary_mag = {"count":8,"ammo_id":ItemDB.default_ammo(GameState.equip_slots.primary)}
		p._reset_combat_input()
		p._cancel_melee_swing()
		p.set_hotbar_slot(0)
		GameState.stamina = 100
		p._weapon_buttons(0.016,true,true,0,false,p.position+Vector2(95,-19))
		_check(is_equal_approx(GameState.stamina,100.0-Moves.cost(weapon,Moves.CHORD)),"Combined attack cost for " + id)
		if weapon.wtype == "melee":
			_check(p._melee_data.move == Moves.CHORD and p._melee_data.reach > weapon.reach,"Combined strike reach for " + id)
		else:
			_check(GameState.primary_mag.count == (6 if weapon.subtype == "shortbow" else 7) and p._action_cd > 0,"Combined shot consumes matching ammunition for " + id)
	_check(tested.size() == 13,"Every weapon family executes its chord")
