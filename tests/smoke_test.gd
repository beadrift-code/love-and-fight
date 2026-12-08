extends Node
## 《Love and Fight》全 8 大玩法骨架自动化冒烟测试套件

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("[SMOKE FAIL] " + label)


func _ready() -> void:
	SaveSystem.save_path = "user://love_and_fight_smoke_tmp.json"
	SaveSystem.delete_save()
	await get_tree().process_frame

	_test_1_arena_breakout_rarity_and_ballistics()
	_test_2_seven_slot_gear_weight_repair_insurance()
	_test_3_tarkov_rotatable_grid_split_and_search()
	_test_4_merchant_reputation_black_market_and_buyback()
	_test_5_homestead_4_rooms_and_5_girls_romance()
	await _test_6_combat_rig_reload_roguelike_and_fog_map()
	_test_7_save_load_v2_roundtrip()

	SaveSystem.delete_save()
	SaveSystem.save_path = SaveSystem.DEFAULT_SAVE_PATH

	print("==================================================")
	print("LOVE AND FIGHT FULL 8-SYSTEM SMOKE TEST: %d passed, %d failed" % [passed, failed])
	print("==================================================")
	get_tree().quit(0 if failed == 0 else 1)


func _test_1_arena_breakout_rarity_and_ballistics() -> void:
	# 6-tier rarity check (T1 White -> T6 Secret Red)
	_assert(ItemDB.get_item_rarity("ore_copper") == 1, "Copper Ore is T1")
	_assert(ItemDB.get_item_rarity("wpn_crossbow") == 2, "Crossbow is T2")
	_assert(ItemDB.get_item_rarity("ammo_silver_ap") == 3, "Silver AP Ammo is T3")
	_assert(ItemDB.get_item_rarity("arm_inquisitor_plate") == 4, "Inquisitor Plate is T4")
	_assert(ItemDB.get_item_rarity("relic_idol") == 5, "Golden Idol is T5 Legend")
	_assert(ItemDB.get_item_rarity("relic_heart_of_moon") == 6, "Heart of Moon is T6 Secret Red")

	# Ballistic pen vs armor class math
	var block_r: Dictionary = ItemDB.compute_ballistic_damage(40.0, 15.0, 1, 4, 100.0, 100.0)
	_assert(str(block_r["outcome"]) == "block" and int(block_r["flesh_dmg"]) <= 12,
		"T1 ammo blocked by full T4 armor (blunt damage only)")
	var pen_r: Dictionary = ItemDB.compute_ballistic_damage(40.0, 15.0, 5, 4, 100.0, 100.0)
	_assert(str(pen_r["outcome"]) == "pen" and int(pen_r["flesh_dmg"]) >= 36,
		"T5 tungsten ammo penetrates T4 armor for full flesh damage")
	var broken_r: Dictionary = ItemDB.compute_ballistic_damage(40.0, 15.0, 2, 4, 10.0, 100.0)
	_assert(int(broken_r["flesh_dmg"]) > int(block_r["flesh_dmg"]),
		"Low-durability T4 armor protects noticeably worse than full-durability T4 armor")


func _test_2_seven_slot_gear_weight_repair_insurance() -> void:
	GameState.reset_new_game()
	# Dynamic Bag Resizing: equipping 8x6 Darkmoon Bag expands backpack!
	_assert(GameState.backpack.cols == 6 and GameState.backpack.rows == 5, "Starter Delver Bag is 6x5")
	GameState.equip_item_by_id("bag", "bag_darkmoon", false)
	_assert(GameState.backpack.cols == 8 and GameState.backpack.rows == 6, "Darkmoon Bag expands backpack to 8x6")

	# Tactical Rig Resizing & Reload Speed bonus
	GameState.equip_item_by_id("rig", "rig_abyss_tactical", false)
	_assert(GameState.rig_inv.cols == 4 and GameState.rig_inv.rows == 3, "Abyss Tactical Rig expands rig grid to 4x3")
	_assert(GameState.get_reload_speed_mult() > 1.30, "Abyss Rig grants +38% reload speed")

	# Active Weapon Swap + Reload from Rig
	GameState.swap_primary_secondary_weapons()
	_assert(GameState.equipped_weapon == "wpn_crossbow", "Swapped to Crossbow secondary")
	GameState.primary_mag["count"] = 0
	var rres: Dictionary = GameState.reload_primary_weapon()
	_assert(bool(rres.get("ok", false)) and str(rres["ammo_id"]) == "ammo_silver_ap" and int(rres["mag_count"]) == 8,
		"Reload prefers highest-pen T3 Silver AP ammo from Tactical Rig")

	# Armor Wear & Smith Repair
	GameState.apply_armor_wear(25.0)
	var rcost: int = GameState.get_repair_all_cost()
	_assert(rcost > 0, "Damaged armor reports positive repair cost")
	GameState.add_gold(500)
	_assert(bool(GameState.repair_all_equipped().get("ok", false)), "Smith repairs armor to full durability")
	_assert(GameState.get_repair_all_cost() == 0, "Repair cost is 0 after full repair")

	# Pre-raid Insurance survives death, uninsured bag drops
	var icost: int = GameState.get_insure_all_cost()
	_assert(icost > 0, "Uninsured new bag/rig requires insurance fee")
	_assert(bool(GameState.insure_all_equipped().get("ok", false)), "Insure all equipped gear")
	_assert(GameState.get_insure_all_cost() == 0, "All equipped gear now insured")
	GameState.fail_raid_death("测试投保", 0, 0, 10)
	_assert((GameState.equip_slots["bag"] as ItemInstance).def_id == "bag_darkmoon", "Insured 8x6 bag preserved on death")


func _test_3_tarkov_rotatable_grid_split_and_search() -> void:
	var g := GridInventory.new(3, 3)
	var paint := ItemInstance.create("relic_painting", 1)
	_assert(g.place_instance(paint, 0, 0, false), "Place 2x3 T6 painting at (0,0)")
	var musket := ItemInstance.create("wpn_musket", 1)
	_assert(not g.can_place(musket, 2, 0, false), "Unrotated 3x1 musket blocked in 1x3 gap")
	_assert(g.place_instance(musket, 2, 0, true), "Rotated 1x3 musket fits cleanly in 1x3 gap")

	# Stack split
	var g2 := GridInventory.new(3, 2)
	g2.add_item_auto("ammo_silver_ap", 20)
	var first_uid: int = g2.items[0].uid
	_assert(g2.split_stack(first_uid) and g2.items.size() == 2 and g2.count_def("ammo_silver_ap") == 20,
		"Stack split divides 20 ammo into 10 + 10")

	# Unsearched container item
	var box := GridInventory.new(4, 4)
	box.add_item_auto("relic_heart_of_moon", 1, false, false)
	_assert(not box.items[0].searched, "Loot container item starts unsearched (?)")


func _test_4_merchant_reputation_black_market_and_buyback() -> void:
	GameState.reset_new_game()
	_assert(GameState.get_merchant_level("smith") == 1, "Smith starts at Rep Lv.1")
	GameState.add_merchant_spent("smith", 650)
	_assert(GameState.get_merchant_level("smith") == 2, "Smith reaches Rep Lv.2 at 600G spent")
	GameState.add_merchant_spent("smith", 1200)
	_assert(GameState.get_merchant_level("smith") == 3, "Smith reaches Rep Lv.3 at 1800G spent")
	_assert(GameState.daily_black_market.size() == 3, "Daily black market generates 3 discounted deals")

	# Category premium buyback: Alchemy pays 1.2x for ores!
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("ore_gold", 1) # base sell_value = 82, alchemy 1.2x = 98
	var sres: Dictionary = GameState.sell_all_backpack_loot("alchemy")
	_assert(int(sres["gold"]) == 98, "Alchemy pays 1.2x premium (98G) for Gold Ore")


func _test_5_homestead_4_rooms_and_5_girls_romance() -> void:
	GameState.reset_new_game()
	GameState.add_gold(2000)
	_assert(GameState.lair_rooms.size() == 4, "4 expandable homestead/lair rooms configured")
	_assert(bool(GameState.unlock_room(2).get("ok", false)), "Unlock 2nd floor West Lair")
	_assert(bool(GameState.unlock_room(3).get("ok", false)), "Unlock 2nd floor East Lair")

	# Furnish Lair #1 for Vivian & settle
	GameState.buy_furniture("furn_coffin_bed")
	GameState.buy_furniture("furn_vanity_mirror")
	GameState.place_furniture_from_bag("furn_coffin_bed", 107, 31)
	GameState.place_furniture_from_bag("furn_vanity_mirror", 112, 30)
	_assert(bool(GameState.invite_girl_to_settle("vivian").get("ok", false)), "Vivian settles into Lair #1")

	# Branching romance talk + Tier-3 Lover Gift reward (110+ affection)
	GameState.girls_state["vivian"]["affection"] = 105
	var tres: Dictionary = GameState.talk_to_girl("vivian", 6)
	_assert(int(tres["affection"]) >= 119 and str(tres["reward_msg"]) != "", "Reaching 110+ affection triggers Lover Legendary Gift")
	_assert(GameState.stash.count_def("wpn_bloodsword") >= 1, "Vivian's Lover Gift (Crimson Moonbeam Greatsword) delivered to Stash")

	# Test all 5 Monster Girl Blessings!
	GameState.active_partner_id = "luna"
	GameState._refresh_container_capacities()
	_assert(GameState.safe_box.cols == 3 and GameState.get_extra_pen_bonus() >= 1, "Luna expands Safe Box to 3x2 and grants +1 Pen")
	GameState.active_partner_id = "celine"
	_assert(GameState.has_chest_sonar_blessing() and GameState.get_extract_speed_mult() > 1.3, "Celine grants Chest Sonar & +35% Extract Speed")
	GameState.active_partner_id = "ignis"
	_assert(GameState.get_max_carry_kg() >= 36.0 and GameState.get_mine_speed_mult() >= 1.4, "Ignis grants +8kg Carry & +45% Mine Speed")


func _test_6_combat_rig_reload_roguelike_and_fog_map() -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(202699)
	_assert(GameState.current_raid_modifiers.size() == 2, "2 Roguelike Night Modifiers rolled per raid")

	var raid: AbyssRaidScene = (load("res://scenes/world/abyss_raid.tscn") as PackedScene).instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame

	_assert(raid.player.rig != null, "Player uses layered CharacterRig")
	_assert(raid.player.try_dodge_roll() and raid.player.roll_timer > 0.0, "Player executes Shift Dodge Roll with stamina")
	_assert(raid.blessing_altars.size() == 2, "2 In-Raid Roguelike Blessing Altars spawned")
	_assert(raid.extractions.size() == 6, "All 6 Fixed Extractions present (4x 35m Lockpick Hatches + Rail + Abyss Altar)")
	_assert(GameState.count_carried_item("item_lockpick") >= 3, "Player starts raid carrying >= 3 Lockpicks")
	_assert(raid.map_overlay != null and raid.map_overlay.explored_count > 100, "Fog-of-War Minimap reveals tiles around player")
	_assert(raid.chests.size() >= 25, "High-density container count (>= 25 searchable containers)")

	# Verify all 7 container categories exist in the raid!
	var seen_cats: Dictionary = {}
	for ch in raid.chests:
		seen_cats[str(ch["cat"])] = true
	for req_c in ["normal", "special", "high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"]:
		_assert(seen_cats.has(req_c), "Container category present: " + req_c)

	# Verify Spawn Safe Zone: zero enemies spawned within 16 tiles of SPAWN_TILE!
	var safe_violations: int = 0
	var deep_enemies: int = 0
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as CaveEnemy
		var etc: Vector2i = raid.tile_world.world_to_tile(en.global_position)
		if Vector2(float(etc.x - AbyssRaidScene.SPAWN_TILE.x), float(etc.y - AbyssRaidScene.SPAWN_TILE.y)).length() < float(AbyssRaidScene.SAFE_ZONE_TILES):
			safe_violations += 1
		if en.depth_tier >= 2:
			deep_enemies += 1
	_assert(safe_violations == 0, "Zero enemies spawned inside 16-tile Spawn Safe Zone")
	_assert(deep_enemies >= 12, "Substantial mid/deep enemy pressure (>= 12 Tier-2/3 enemies)")

	# Verify Rune Puzzle Vault 3-pillar sequence unlock!
	_assert(raid.puzzle_vaults.size() == 2, "2 Rune Puzzle Vaults generated")
	var pv: Dictionary = raid.puzzle_vaults[0]
	var ord: Array = pv["order"]
	_assert(raid.pull_puzzle_pillar(pv, int(ord[0])), "Puzzle pillar step 1 lit")
	_assert(raid.pull_puzzle_pillar(pv, int(ord[1])), "Puzzle pillar step 2 lit")
	_assert(raid.pull_puzzle_pillar(pv, int(ord[2])) and bool(pv["solved"]), "Puzzle pillar step 3 solves vault & opens gate")
	var first_gt: Vector2i = pv["gate_tiles"][0]
	_assert(raid.tile_world.get_tile(first_gt.x, first_gt.y) == TileWorld.T_EMPTY, "Solved puzzle vault stone gate opened")

	# Verify Locked Vault Doors exist
	_assert(raid.locked_doors.size() >= 3, ">= 3 Locked Iron-Door Vaults generated")

	# Test Enemy Armor Class & Boss Phase 2 transition
	var boss := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, Vector2(100, 100), "boss_warden")
	_assert(boss.armor_class == 4 and boss.boss_phase == 1, "Boss Warden starts Phase 1 with T4 Heavy Armor")
	boss.take_ballistic_hit(200, 30.0, 5, Vector2.ZERO, false, false)
	boss._physics_process(0.016)
	_assert(boss.boss_phase == 2, "Boss Warden transitions to Phase 2 below 55% HP")

	raid.queue_free()
	await get_tree().process_frame


func _test_7_save_load_v2_roundtrip() -> void:
	GameState.gold = 999
	GameState.equip_item_by_id("helmet", "helm_abyss_crown", true)
	GameState.add_merchant_spent("smith", 700)
	_assert(SaveSystem.save_game(), "Save v2 JSON succeeded")
	GameState.reset_new_game()
	_assert(SaveSystem.load_game(), "Load v2 JSON succeeded")
	_assert(GameState.gold == 999, "Gold restored")
	_assert((GameState.equip_slots["helmet"] as ItemInstance).def_id == "helm_abyss_crown", "7-slot helmet restored")
	_assert(GameState.get_merchant_level("smith") >= 2, "Merchant reputation restored")
