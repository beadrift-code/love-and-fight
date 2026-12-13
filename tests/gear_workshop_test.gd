extends RefCounted


static func run(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 329117
	var counts := [0,1,2,2,3,3]
	var valid := true
	for id in ["wpn_shortsword","wpn_mlock_t5_dragoon","helm_leather","arm_inquisitor_plate","legs_t1_cloth"]:
		var gear := ItemInstance.create(id)
		for grade in range(1,7):
			gear.roll_gear(grade,rng)
			valid = valid and gear.affixes.size() == counts[grade-1] and gear.display_grade() == grade
			var seen := {}
			for a in gear.affixes:
				valid = valid and not seen.has(a.id) and not GearCraft.affix_text(a,grade).is_empty()
				if grade == 6: valid = valid and a.value == GearCraft.AFFIX[a.id][2]
				if grade >= 5 and a == gear.affixes.back(): valid = valid and (GearCraft.SEAL_EFFECT.has(a.id) if grade == 6 else GearCraft.FORBIDDEN.has(a.id))
				seen[a.id] = true
	check.call(valid,"All six grades roll the correct number of compatible, distinct traits and max red stats")
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	var twin := ItemInstance.create(gun.def_id)
	var base := ItemDB.get_item(gun.def_id)
	gun.quality = 3
	gun.affixes = [{"id":"polish","value":10},{"id":"breaker","value":35}]
	GameState.equip_item_instance("primary",gun)
	GameState.equip_item_instance("secondary",twin)
	check.call(twin.display_grade() == 1 and twin.combat_definition().damage == base.damage and gun.combat_definition().damage == roundi(base.damage*1.1),"Identical gun models have independent quality and combat damage")
	check.call(GearCraft.sockets_for(base).size()==3 and GearCraft.sockets_for(ItemDB.get_item("wpn_spear_t4_silver")).size()==2 and GearCraft.sockets_for(ItemDB.get_item("wpn_shortsword")).size()==1,"Base material opens one, two or three family-specific sockets")
	var mag := ItemInstance.create("mod_rotary_mag",1,true)
	var shroud := ItemInstance.create("mod_brass_shroud")
	var wrong := ItemInstance.create("mod_amethyst_lens")
	for part: ItemInstance in [mag,shroud,wrong]: GameState.stash.try_place_instance_auto(part)
	check.call(not GameState.fit_part(gun,wrong,GameState.stash).ok and GameState.stash.get_by_uid(wrong.uid)==wrong,"Incompatible parts stay in their original cell")
	check.call(GameState.fit_part(gun,mag,GameState.stash).ok and GameState.fit_part(gun,shroud,GameState.stash).ok and GameState.stash.get_by_uid(mag.uid)==null,"Fitting consumes each real part and fills its corresponding socket")
	check.call(not GameState.fit_part(twin,mag,GameState.stash).ok and twin.sockets.is_empty(),"One physical attachment cannot be installed on two guns")
	check.call(gun.magazine_capacity()==roundi(base.mag_size*1.5) and is_equal_approx(gun.noise_factor(),0.45) and gun.unit_value()>twin.unit_value()+158,"Mounted parts affect capacity, sound and buyback value")
	check.call(is_equal_approx(gun.get_weight_kg(),twin.get_weight_kg()+0.58),"Installed parts remain in carried weight")
	GameState.rig_inv.add_item_auto("ammo_silver_ap",24)
	GameState.primary_mag = {"count":0,"ammo_id":"ammo_silver_ap"}
	GameState.reload_primary_weapon()
	check.call(GameState.primary_mag.count==gun.magazine_capacity(),"The normal reload path fills the expanded magazine")
	var rounds: int = GameState.primary_mag.count
	GameState.safe_box = GridInventory.new(1,1)
	GameState.safe_box.add_item_auto("ore_copper")
	check.call(not GameState.strip_parts(gun,GameState.safe_box).ok and gun.sockets.size()==2 and GameState.primary_mag.count==rounds,"A full destination cancels the whole strip including ammunition")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save_dict()))
	GameState.load_save_dict(snapshot)
	gun = GameState.equip_slots.primary
	twin = GameState.equip_slots.secondary
	check.call(gun.uid!=twin.uid and gun.affixes.size()==2 and int(gun.sockets.breech.uid)==mag.uid and gun.sockets.breech.insured and twin.quality==1,"JSON save and reload preserve per-copy rolls, part IDs and insurance")
	var ammo: String = GameState.primary_mag.ammo_id
	var stored := GameState.stash.count_def(ammo)
	check.call(GameState.strip_parts(gun,GameState.stash,"breech").ok and GameState.stash.get_by_uid(mag.uid).insured and GameState.primary_mag.count==base.mag_size and GameState.stash.count_def(ammo)==stored+rounds-base.mag_size,"Removing a loaded magazine returns the same part and excess rounds")
	check.call(GameState.fit_part(twin,GameState.stash.get_by_uid(mag.uid),GameState.stash).ok and gun.bonus("mag")==0 and twin.bonus("mag")==50,"A recovered part works on another copy")
	var torso: ItemInstance = GameState.equip_slots.armor
	torso.durability = torso.get_max_durability()*0.5
	var before := torso.to_dict()
	GameState.gold=0
	check.call(not GameState.reforge_gear(torso,true).ok and torso.to_dict()==before,"Unaffordable reforges leave condition and traits untouched")
	GameState.gold=1000
	GameState.stash.add_item_auto("ore_bloodstone",2)
	var fee := GameState.reforge_cost(torso,true)
	check.call(GameState.reforge_gear(torso,true).ok and torso.quality in [3,4,5] and torso.uid==int(before.uid) and GameState.gold==1000-fee and is_equal_approx(torso.durability/torso.get_max_durability(),0.5),"The smith rolls the selected armor and preserves its condition ratio")
	var saved := GameState.to_save_dict()
	saved.weapon_mods = {"wpn_shortsword":["ext_mag","ap_barrel"]}
	GameState.load_save_dict(saved)
	var migrated := GameState.stash.count_def("mod_silver_bore")
	var again := GameState.to_save_dict()
	GameState.load_save_dict(again)
	check.call(migrated>=1 and not again.has("weapon_mods") and GameState.stash.count_def("mod_silver_bore")==migrated,"Legacy unlocks produce recoverable physical parts exactly once")
	GameState.reset_new_game()
	var market_gear := ItemInstance.create("wpn_crossbow")
	market_gear.roll_gear(3,rng)
	GameState.daily_black_market = [{"def_id":market_gear.def_id,"qty":1,"price":120,"sold":false,"gear":market_gear.to_dict()}]
	var shop := ShopModal.new()
	host.add_child(shop)
	shop.open_shop("alchemy")
	shop._set_section("black")
	var offer: Dictionary = shop._offers.values()[0]
	check.call(shop._summary.visible and "第 4 天" in shop._summary.text and "铁匠声望 2" in shop._summary.text,
		"A new player sees both market unlock conditions without opening inspection")
	check.call(offer.instance.uid == market_gear.uid and offer.color == ItemDB.get_rarity_info(3).color,"The black market previews the actual rolled copy by UID and quality")
	shop._transact()
	check.call(offer.locked and not GameState.daily_black_market[0].sold and GameState.backpack.get_by_uid(market_gear.uid)==null,"Fresh saves cannot bypass smith restrictions with rolled market stock")
	GameState.merchant_spent.smith = 1800
	shop._transact()
	check.call(not GameState.daily_black_market[0].sold,"Reputation cannot bypass opening dates")
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.mini_spider_queen
	check.call(not shop._buy_item("arm_inquisitor_plate",1,1).ok,"Purple armour still requires the second mine milestone")
	shop.refresh_shop()
	shop._transact()
	var bought := GameState.backpack.get_by_uid(market_gear.uid)
	check.call(bought != null and bought.affixes==market_gear.affixes and GameState.daily_black_market[0].sold,"The black market delivers exactly the gear shown on its card")
	GameState.load_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	bought = GameState.backpack.get_by_uid(market_gear.uid)
	check.call(GameState.daily_black_market[0].sold and bought != null,"A reload keeps sold market stock exhausted")
	var quote := GameState.merchant_buyback_price(bought.def_id,"smith",bought)
	shop.open_shop("smith")
	shop._set_section("sell")
	shop._select("sell%d"%bought.uid)
	var cash := GameState.gold
	check.call(shop._offers[shop._selection].price==quote and quote>GameState.merchant_buyback_price(bought.def_id,"smith"),"Smith inspection quotes the exact physical roll")
	shop._transact()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(GameState.gold==cash+quote and GameState.backpack.get_by_uid(bought.uid)==null,"Selling pays the displayed gear quote exactly once")
	shop.free()
	GameState.reset_new_game()
	GameState.prepare_night_raid(11731)
	var raid := AbyssRaidScene.new()
	host.add_child(raid)
	var quick_gun := ItemInstance.create("wpn_mlock_t3_carbine")
	GameState.equip_item_instance("primary",quick_gun)
	var base_reload := GameState.get_reload_speed_mult()
	quick_gun.affixes = [{"id":"quick","value":15}]
	GameState.primary_mag = {"count":0,"ammo_id":"ammo_lead"}
	GameState.rig_inv.add_item_auto("ammo_lead",8)
	var readout := CombatReadout.for_actor(raid.player)
	var reload_started := raid.player.start_reload()
	check.call(reload_started and is_equal_approx(GameState.get_reload_speed_mult(),base_reload*1.15)
		and is_equal_approx(raid.player.reload_total,float(ItemDB.get_item(quick_gun.def_id).reload_time)/(base_reload*1.15))
		and readout != null and readout._trait_id=="quick","快手实际缩短换弹动作，并在同一次换弹点亮对应词条")
	raid.player.reload_timer = 0.0
	var armory := GridInventory.new(6,4)
	var seen_parts := {}
	for i in 256:
		armory.clear()
		raid._stock_container(armory,rng,rng,"special","旧军械弹药箱",3,3)
		for it in armory.items:
			if ItemDB.get_item(it.def_id).cat=="mod" and not it.searched: seen_parts[it.def_id] = true
	check.call(seen_parts.size()==GearCraft.PARTS.size(),"The actual mine armory stocks all twelve physical parts including gold attachments")
	var chest_rates := {}
	for type: String in ["normal","special","high","locked_safe","puzzle_vault","boss_room"]:
		var with_gear := 0
		for sample in 1000:
			for entry in raid._roll_container_loot(rng,type,3,1.0):
				if entry.begins_with("@"): continue
				if ItemDB.get_item(entry).cat in GearCraft.ROLLABLE+["bag","rig"]:
					with_gear += 1
					break
		chest_rates[type] = with_gear
	check.call(chest_rates.normal in range(15,61) and chest_rates.high in range(85,155) and chest_rates.boss_room in range(250,355),"箱子每千次装备抽取处于新概率区间")
	var kill_rates := {}
	for kind: String in ["slime","shadow_assassin","mini_spider_queen","boss_warden"]:
		var drops := 0
		for sample in 1000:
			var storage := GridInventory.new(6,4)
			if raid._stock_enemy_equipment(storage,rng,kind,raid.player.position): drops += 1
		kill_rates[kind] = drops
	check.call(kill_rates.slime == 0 and kill_rates.shadow_assassin == 0 and kill_rates.mini_spider_queen in range(90,211) and kill_rates.boss_warden in range(220,370),"只有首领可以额外抽取装备")
	for depth in range(1,4):
		var frequencies := [0,0,0,0,0,0,0,0]
		for roll in 100000:
			frequencies[raid._mob_drop(roll,depth)+1] += 1
		check.call(frequencies[1] >= 95000 and frequencies[0] > 0 and frequencies[2] > 0, "每层小怪总掉率不超过 5%")
		for slot in range(3,8):
			check.call(frequencies[slot] == 0 if depth == 1 else frequencies[slot] > 0 and frequencies[slot] < frequencies[slot-1], "中层起稀有战利品逐级递减")
	print("EQUIPMENT PER 1000 | chests ",chest_rates," | enemies ",kill_rates)
	raid._on_enemy_killed("boss_warden",raid.player.position)
	var corpse: GridInventory = raid.chests.back().container
	var boss_gear: ItemInstance
	# A kill can leave only a trophy. Exercise the same reward path with seeded rolls.
	rng.seed = 3057
	for trial in 64:
		if corpse.items.any(func(it): return ItemDB.get_item(it.def_id).cat in GearCraft.ROLLABLE): break
		raid._stock_enemy_equipment(corpse,rng,"boss_warden",raid.player.position)
	for it in corpse.items:
		if ItemDB.get_item(it.def_id).cat in GearCraft.ROLLABLE: boss_gear = it
	check.call(boss_gear!=null and boss_gear.quality>=4 and not boss_gear.searched,"Defeating the guardian creates an appraisable rolled item in its corpse")
	raid.loot_modal.open_container(corpse,"守坛骑士")
	for i in 12: raid.loot_modal._process(2)
	var card := raid.loot_modal.treasure_card
	var trophy: String = raid.BOSS_RED_REWARDS["boss_warden"]
	check.call(card.visible and card.item_id == trophy and not boss_gear.treasure_revealed,"The first kill reveals the collectible in the same chest as the rolled gear")
	card.dismiss()
	card.reveal(boss_gear)
	var moved := corpse.transfer_to(boss_gear,GameState.stash)
	check.call(moved==1 and GameState.stash.get_by_uid(boss_gear.uid).affixes==boss_gear.affixes and not raid.loot_modal.treasure_card.visible,"Appraisal and looting keep the original roll and reserve the treasure card for collectibles")
	raid.loot_modal.close_modal()
	var ward: ItemInstance = GameState.equip_slots.armor
	ward.affixes = [{"id":"ward","value":1}]
	GameState.hp=2
	raid.player.take_ballistic_damage(500,1,6,Vector2.ZERO)
	check.call(GameState.hp==1 and GameState.ward_used,"The ward physically prevents a lethal blow")
	GameState.prepare_night_raid(11732)
	check.call(not GameState.ward_used,"The defensive seal refreshes for the next expedition")
	var blade := ItemInstance.create("wpn_spear_t4_silver")
	GameState.equip_item_instance("primary",blade)
	var oil := ItemInstance.create("mod_venom_oil")
	GameState.stash.try_place_instance_auto(oil)
	GameState.fit_part(blade,oil,GameState.stash)
	var enemy := CaveEnemy.spawn(raid.entity_layer,raid.tile_world,raid.player.position+Vector2(42,0),"skeleton",2)
	enemy.take_combat_hit(3,1,2,Vector2.ZERO,false,true,3,true)
	check.call(enemy.toxin_t==4,"A fitted venom edge applies poison through a real melee hit")
	var ignition_target := CaveEnemy.spawn(raid.entity_layer,raid.tile_world,enemy.position+Vector2(82,0),"skeleton",2)
	enemy.apply_powder_coat(5.5,75)
	enemy.take_combat_hit(2,1,1,Vector2.ZERO,false,true,1,true)
	check.call(ignition_target.burn_t==5 and ignition_target.powder_t>0,"A forbidden powder mark survives the weapon switch and ignites a target outside the normal blast radius")
	var from := ItemInstance.create("wpn_mlock_t5_dragoon")
	from.affixes = [{"id":"moon","value":35}]
	GameState.equip_item_instance("primary",from)
	GameState.primary_mag = {"count":0,"ammo_id":"ammo_lead"}
	GameState.swap_primary_secondary_weapons()
	var ticket := {"ammo":"ammo_lead","spent":true}
	raid.player.release_moon_echo(from,ticket,enemy.position,Vector2.RIGHT,20)
	raid.player.release_moon_echo(from,ticket,enemy.position,Vector2.RIGHT,20)
	check.call(GameState.secondary_mag.count==1 and not ticket.spent,"One cartridge can return to its firing weapon after switching hands, once per shot")
	raid.free()
	GameState.reset_new_game()
	_skill_ballistics(host, check)


static func _last_shot(arena: Node2D, offset := 1) -> Projectile:
	var shots := arena.get_children().filter(func(node: Node): return node is Projectile)
	return shots[-offset] as Projectile if shots.size() >= offset else null


static func _skill_ballistics(host: Node, check: Callable) -> void:
	var arena := Node2D.new()
	host.add_child(arena)
	var player := PlayerSide.new()
	arena.add_child(player)
	var target := Vector2(120, -19)
	var crossbow := ItemInstance.create("wpn_xbow_t3_repeat")
	# Explicitly separate kit bonuses from the base shot and socket checks.
	GameState.equip_slots.armor = null
	GameState.equip_slots.primary = crossbow
	GameState.primary_mag = {"count":8, "ammo_id":ItemDB.default_ammo(GameState.equip_slots.primary)}
	WeaponBehaviors.perform_alt_skill(player, GameState.active_weapon_data(), target)
	var bare := _last_shot(arena)
	check.call(bare != null and roundi(bare.vel.length()) == 700 and is_equal_approx(bare.crit_chance, 0.32), "An unmodified pinning bolt keeps its native speed and critical chance")
	GameState.equip_slots.armor = ItemInstance.create("arm_hunter_coat")
	player._alt_skill_cd = 0.0
	player._action_cd = 0.0
	WeaponBehaviors.perform_alt_skill(player, GameState.active_weapon_data(), target)
	var marked := _last_shot(arena)
	check.call(marked!=null and marked!=bare and is_equal_approx(marked.crit_chance,.36),"Hunter coat increases the same skill by exactly four points")
	GameState.equip_slots.armor = null
	GameState.equip_slots.acc1 = ItemInstance.create("acc_ricochet_prism")
	for weapon_id: String in ["wpn_xbow_t3_repeat", "wpn_sbow_t3_spider", "wpn_lbow_t3_silver"]:
		var weapon := ItemInstance.create(weapon_id)
		GameState.equip_slots.primary = weapon
		GameState.primary_mag = {"count":8, "ammo_id":ItemDB.default_ammo(GameState.equip_slots.primary)}
		for part_id: String in ["mod_shadow_string","mod_amethyst_lens"]:
			var part := ItemInstance.create(part_id)
			GameState.stash.try_place_instance_auto(part)
			GameState.fit_part(weapon, part, GameState.stash)
		var data := GameState.active_weapon_data()
		player._alt_skill_cd = 0.0
		player._action_cd = 0.0
		player.velocity = Vector2.ZERO
		match data.subtype:
			"crossbow":
				player._attack_with_weapon(target)
				var normal := _last_shot(arena)
				player._action_cd = 0.0
				WeaponBehaviors.perform_alt_skill(player, data, target)
				var pin := _last_shot(arena)
				check.call(normal != null and roundi(normal.vel.length()) == 600 and is_equal_approx(normal.crit_chance, 0.33), "Ordinary fitted bolts apply their two attachments once")
				check.call(pin != null and roundi(pin.vel.length()) == 840 and is_equal_approx(pin.crit_chance, 0.47) and pin.applies_wall_pin and pin.bounces_left == 3 and is_equal_approx(pin.bounce_dmg_bonus, 0.25), "The same bowstring, lens and prism apply to the actual pinning bolt")
				player._perform_swap_attack(data)
				var swap := _last_shot(arena)
				check.call(swap != null and roundi(swap.vel.length()) == 600 and is_equal_approx(swap.crit_chance, 0.60), "A swap shot uses its fitted speed exactly once and keeps its own critical baseline")
			"shortbow":
				WeaponBehaviors.perform_alt_skill(player, data, target)
				var retreat := _last_shot(arena)
				check.call(retreat != null and roundi(retreat.vel.length()) == 552 and is_equal_approx(retreat.crit_chance, 0.37), "Backstep arrows inherit the mounted string and lens")
				WeaponBehaviors.execute_charged_attack(player, data, target, 1.0)
				var volley_ok := true
				for i in range(1,4):
					var arrow := _last_shot(arena, i)
					volley_ok = volley_ok and arrow != null and roundi(arrow.vel.length()) == 576 and is_equal_approx(arrow.crit_chance, 0.40)
				check.call(volley_ok, "Each arrow in a charged three-shot fan receives the attachment bonuses")
			"longbow":
				player._slingshot_t = 0.3
				player._slingshot_vel = Vector2(100,0)
				WeaponBehaviors.execute_charged_attack(player, data, target, 1.0)
				var arrow := _last_shot(arena)
				check.call(arrow != null and roundi((arrow.vel - Vector2(42,0)).length()) == 888 and arrow.crit_chance == 1.0, "Full draw keeps its guaranteed critical and adds unscaled grappling momentum after bowstring velocity")
	arena.free()
	GameState.reset_new_game()
