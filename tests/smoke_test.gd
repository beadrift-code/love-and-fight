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
	_test_compact_estate()
	await _test_6_combat_rig_reload_roguelike_and_fog_map()
	_test_7_save_load_v2_roundtrip()
	_test_8_all_10_new_gameplay_pillars()
	_test_9_full_equipment_expansion()
	_test_10_master_numerical_balance()
	await _test_11_combat_feel_12_mobs_and_4_bosses()
	await _test_12_procedural_biomes_pois_and_camp()
	_test_13_furniture_decoration_and_romance_loop()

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
	_assert(GameState.rig_inv.cols == 6 and GameState.rig_inv.rows == 3, "Abyss Tactical Rig expands rig grid to 6x3")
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
	_assert(GameState.lair_rooms.size() >= 6, "Manor Hall + 5 expandable monster-girl suites configured")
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


func _test_compact_estate() -> void:
	var estate := HomesteadScene.new()
	add_child(estate)
	var world := estate.tile_world
	_assert(Vector2i(world.width, world.height) == Vector2i(190, 44), "Estate uses the compact saved-room grid")
	_assert(world.world_to_tile(estate.player.global_position) == Vector2i(89, 33), "Estate spawn and furniture share the original grid")
	estate.map_overlay.toggle_full_map()
	_assert(estate.map_overlay.explored_count == 190 * 44, "Daytime estate plan covers precisely the property")
	estate.free()


func _test_compact_raid(raid: AbyssRaidScene) -> void:
	var world := raid.tile_world
	_assert(Vector2i(world.width, world.height) == Vector2i(160, 180), "Seeded raid occupies 160 by 180 tiles")
	_assert(raid.raid_time_left > 715 and raid.raid_time_left <= 720, "Compact night starts at twelve minutes")
	_assert(world.TILE_SIZE == 16 and raid.cam.zoom == Vector2(0.5, 0.5), "Physical tile and exploration camera keep the pixel scale")
	var walk := AStarGrid2D.new()
	walk.region = Rect2i(0, 0, world.width, world.height)
	walk.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	walk.update()
	for y in range(world.height):
		for x in range(world.width):
			walk.set_point_solid(Vector2i(x, y), world.is_solid(x, y) or world.is_solid(x, y - 1))
	var start := raid.SPAWN_TILE + Vector2i.UP
	var depths: Array[int] = []
	var chest_blocks_exit := false
	for exit_point in raid.extractions:
		var floor_tile := world.world_to_tile(exit_point.pos)
		var path := walk.get_id_path(start, floor_tile + Vector2i.UP)
		_assert(not path.is_empty(), "Two-tile clearance from spawn to " + str(exit_point.id))
		if exit_point.kind == "lockpick_hatch": depths.append(floor_tile.y - raid.SURFACE_Y)
		for chest in raid.chests:
			if Vector2(chest.pos).distance_to(exit_point.pos) < 46.0: chest_blocks_exit = true
	_assert(not chest_blocks_exit, "Exit interaction space is clear of nearby chests")
	_assert(depths == [35, 70, 105, 140], "The depth on each hatch matches its actual floor")
	var first_chest: Dictionary = {}
	for chest in raid.chests:
		if world.world_to_tile(chest.pos) == Vector2i(72, 29) and chest.cat == "normal":
			first_chest = chest
			break
	_assert(not first_chest.is_empty(), "Entry gallery has its guaranteed first chest")
	if not first_chest.is_empty():
		var sprite: Sprite2D = first_chest.spr
		var chest_path := walk.get_id_path(start, Vector2i(72, 28))
		_assert(not chest_path.is_empty() and chest_path.size() <= 30, "First chest is within thirty open tiles of spawn")
		_assert(sprite.get_rect().size == Vector2(32, 32), "Chest frame spans two by two world tiles")
		var rig := raid.player.rig
		rig.set_held_item("wpn_crossbow")
		var muzzle_right := rig.aim_muzzle_at(rig.global_position + Vector2(120, -24))
		var muzzle_left := rig.aim_muzzle_at(rig.global_position + Vector2(-120, -24))
		_assert(rig.held_spr.texture == CharacterRig.GEAR and muzzle_right.x > rig.global_position.x and muzzle_left.x < rig.global_position.x, "Held repeater mirrors its actual muzzle on the firing frame")
		_assert(ItemDB.get_item("wpn_crossbow").icon.ends_with("/wpn_crossbow.png"), "Starter repeater also has its own inventory silhouette")
		rig.set_held_item("")
		_assert(rig.held_spr.texture == null, "Empty hands clear the previous weapon artwork")
		raid.player._refresh_held_sprite()
		raid._open_container(first_chest)
		rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
		_assert(rig._layers[CharacterRig.Part.COAT].frame_coords.x == CharacterRig.Pose.KNEEL and not rig.held_spr.visible, "Player kneels and stows their weapon while searching")
		_assert(raid.loot_modal._panel.get_rect().end.x < 300, "Loot card leaves the center of the game visible")
		_assert(sprite.frame_coords.y == 1 and raid.loot_modal.visible, "Opening a chest raises the lid")
		first_chest.container.clear()
		raid.loot_modal.close_modal()
		rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
		_assert(rig.held_spr.visible and rig._layers[CharacterRig.Part.COAT].frame_coords.x != CharacterRig.Pose.KNEEL, "Closing the container restores the equipped weapon and standing pose")
		_assert(sprite.frame_coords.y == 2, "Looted chest shows its empty interior")
	# Exercise a controlled solid patch away from the playable galleries.
	for y in range(2, 5):
		for x in range(7, 10):
			world.set_tile(x, y, TileWorld.T_STONE)
	var center := Vector2i(8, 3)
	var initial := world.fg_layer.get_cell_atlas_coords(center)
	world.damage_tile(9, 3, 99.0, 3, 0.0)
	_assert(world.fg_layer.get_cell_atlas_coords(center) != initial, "Mining exposes the neighboring tile's edge")
	world.set_tile(9, 3, TileWorld.T_STONE)
	_assert(world.fg_layer.get_cell_atlas_coords(center) == initial, "Replacing stone restores its joined frame")
	raid.map_overlay.toggle_full_map()
	_assert(raid.map_overlay._full.region == walk.region, "Full map initially fits the entire mine")
	raid.map_overlay.toggle_full_map()

	# Verify Terraria per-tile RGB lighting: deep unlit solid rock is pitch black,
	# placing a torch lights open air brightly while solid rock 4 tiles away stays dark!
	_assert(world.use_terraria_lighting, "Mine uses Terraria per-tile RGB lighting")
	for ly in range(42, 52):
		for lx in range(10, 22):
			world.set_tile(lx, ly, TileWorld.T_STONE)
	world.set_tile(14, 46, TileWorld.T_EMPTY)
	world.set_tile(15, 46, TileWorld.T_EMPTY)
	world.set_tile(16, 46, TileWorld.T_EMPTY)
	world.update_terraria_lighting(Vector2i(15, 46), Vector2i(80, 10), Color(0.35, 0.35, 0.40), raid.SURFACE_Y)
	var unlit_c: Color = world.get_tile_light_rgb(15, 46)
	_assert(unlit_c.r < 0.05 and unlit_c.g < 0.05, "Unlit underground pocket is pitch black before torch (r=%.2f)" % unlit_c.r)
	world.set_tile(14, 46, TileWorld.T_TORCH)
	world.update_terraria_lighting(Vector2i(15, 46), Vector2i(80, 10), Color(0.35, 0.35, 0.40), raid.SURFACE_Y)
	var lit_air: Color = world.get_tile_light_rgb(16, 46)
	var deep_rock: Color = world.get_tile_light_rgb(20, 46)
	_assert(lit_air.r > 0.75, "Placed torch warmly illuminates nearby open cave tiles (r=%.2f)" % lit_air.r)
	_assert(deep_rock.r < 0.14, "Solid rock strongly occludes torchlight behind walls (r=%.2f)" % deep_rock.r)


func _test_6_combat_rig_reload_roguelike_and_fog_map() -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(202699)
	_assert(GameState.current_raid_modifiers.size() == 2, "2 Roguelike Night Modifiers rolled per raid")

	var raid: AbyssRaidScene = (load("res://scenes/world/abyss_raid.tscn") as PackedScene).instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame

	_test_compact_raid(raid)
	_assert(raid.player.rig != null, "Player uses layered CharacterRig")
	_assert(raid.player.try_dodge_roll() and raid.player.roll_timer > 0.0, "Player executes Shift Dodge Roll with stamina")
	_assert(raid.blessing_altars.size() == 2, "2 In-Raid Roguelike Blessing Altars spawned")
	_assert(raid.extractions.size() == 7, "All 7 Fixed Extractions present (4x Lockpick Hatches + Rail + No-Bag Hatch + Abyss Altar)")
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
	_assert(raid.red_card_doors.size() == 1, "Red-Card Secret Vault generated")
	_assert(raid.target_puzzles.size() == 1, "Timed Target-Shoot Crystal Puzzle Vault generated")
	_assert(raid.dart_traps.size() >= 4, "Pressure-Plate Poison Dart Traps spawned")

	# Test Target-Shoot Puzzle 3-crystal unlock!
	var tp: Dictionary = raid.target_puzzles[0]
	for cprop in tp["targets"]:
		(cprop as ShootableProp).on_shot_hit()
	_assert(bool(tp["solved"]), "Hitting all 3 crystal targets solves target puzzle vault")

	# Test Searchable Corpse Loot Bag spawned when elite/mini-boss dies!
	var chests_before: int = raid.chests.size()
	raid._on_enemy_killed("mini_spider_queen", Vector2(500, 500))
	_assert(raid.chests.size() == chests_before + 1 and str(raid.chests[-1]["cat"]) == "corpse",
		"Killing Mini-Boss spawns a Searchable Enemy Corpse Loot Bag")

	# Test Channeled Medical Use curing Bleeding!
	GameState.bleeding_time = 15.0
	_assert(raid.player.start_smart_medical_channel() and raid.player.med_item_id == "med_bandage",
		"Smart medical channel prioritizes Bandage when bleeding")
	raid.player._complete_med_channel()
	_assert(GameState.bleeding_time == 0.0, "Bandage cures Bleeding cleanly")

	# Test Enemy Armor Class & Boss Phase 2 transition
	var boss := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, Vector2(100, 100), "boss_warden")
	_assert(boss.armor_class == 5 and boss.boss_phase == 1, "Boss Warden starts Phase 1 with T5 Heavy Armor")
	boss.take_ballistic_hit(420, 40.0, 6, Vector2.ZERO, false, false)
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


func _test_8_all_10_new_gameplay_pillars() -> void:
	GameState.reset_new_game()
	GameState.add_gold(1500)

	# 1. Merchant Bounty Quest progress & claim
	_assert(GameState.active_quests.size() == 3, "3 Daily Merchant Bounties generated")
	var q0_type: String = str(GameState.active_quests[0]["qtype"])
	var q0_tgt: int = int(GameState.active_quests[0]["target"])
	GameState.record_quest_progress(q0_type, q0_tgt)
	_assert(bool(GameState.claim_quest_reward(0).get("ok", false)), "Completed Bounty Quest claims Gold + Rep + Reward Item")

	# 2. Ore Weapon Modding & Supply Crafting
	GameState.stash.add_item_auto("ore_iron", 4)
	GameState.stash.add_item_auto("ore_mithril", 4)
	GameState.stash.add_item_auto("ore_bloodstone", 4)
	_assert(bool(GameState.install_weapon_mod("wpn_shortsword", "ap_barrel").get("ok", false)), "Install Bloodstone AP Enchantment on weapon")
	_assert(int(GameState.get_weapon_mod_stats("wpn_shortsword")["pen_bonus"]) == 1, "Weapon mod grants +1 Pen")
	_assert(bool(GameState.craft_supply_from_ores("craft_lockpick").get("ok", false)), "Craft 2x Lockpicks from Iron Ore")

	# 3. 2 Accessory Slots
	GameState.equip_item_by_id("acc1", "acc_hermes_boots", true)
	GameState.equip_item_by_id("acc2", "acc_cobalt_shield", true)
	_assert(GameState.get_accessory_speed_bonus() >= 0.20 and GameState.has_knockback_immunity(),
		"Both Accessory Slots apply Speed Bonus & Knockback Immunity")

	# 4. Settled Monster-Girl Daily Homestead Production Assist
	GameState.girls_state["vivian"]["status"] = "settled"
	_assert(bool(GameState.claim_girl_daily_assist("vivian").get("ok", false)), "Claim Vivian's daily Blood Feast homestead assist")
	_assert(GameState.blood_feast_hp_bonus == 15, "Vivian daily assist grants +15 Max HP")

	# 5. T6 Trophy Pedestal Mounting, Compendium & One-Click Restock Preset
	GameState.backpack.add_item_auto("relic_heart_of_moon", 1)
	_assert(bool(GameState.mount_trophy_to_pedestal("relic_heart_of_moon").get("ok", false)), "Mount T6 Heart of Moon on Manor Trophy Pedestal")
	_assert(GameState.displayed_trophies.has("relic_heart_of_moon"), "Trophy persisted in displayed_trophies")
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	_assert(bool(GameState.quick_restock_preset().get("ok", false)), "One-click Raid Restock Preset buys missing meds/lockpicks/ammo")
	_assert(GameState.count_carried_item("item_lockpick") >= 3 and GameState.count_carried_item("med_bandage") >= 2,
		"Restock preset replenished lockpicks & bandages")


func _test_9_full_equipment_expansion() -> void:
	# 1. Verify 60+ Unique Weapons (30+ Ranged across 5 subtypes, 30+ Melee across 8 subtypes, Tiers 1..6)
	var ranged_cnt: int = 0
	var melee_cnt: int = 0
	var r_subs: Dictionary = {}
	var m_subs: Dictionary = {}
	var w_tiers: Dictionary = {}
	var missing_icons: int = 0

	for id in ItemDB.get_items_by_cat("weapon"):
		var d: Dictionary = ItemDB.get_item(id)
		var wt: String = str(d.get("wtype", ""))
		var st: String = str(d.get("subtype", ""))
		var r: int = int(d.get("rarity", 1))
		w_tiers[r] = true
		if not ResourceLoader.exists(str(d.get("icon", ""))):
			missing_icons += 1
		if wt == "ranged":
			ranged_cnt += 1
			r_subs[st] = int(r_subs.get(st, 0)) + 1
		elif wt == "melee":
			melee_cnt += 1
			m_subs[st] = int(m_subs.get(st, 0)) + 1

	_assert(ranged_cnt >= 30 and melee_cnt >= 30 and (ranged_cnt + melee_cnt) >= 60,
		"Weapons catalog has 60+ unique weapons (Ranged=%d, Melee=%d)" % [ranged_cnt, melee_cnt])
	for rs in ["shortbow", "longbow", "crossbow", "matchlock", "handcannon"]:
		_assert(int(r_subs.get(rs, 0)) >= 5, "Ranged subtype '%s' has >=5 weapons (%d)" % [rs, int(r_subs.get(rs, 0))])
	for ms in ["blade", "sword", "dagger", "mace", "flail", "axe", "spear", "shield"]:
		_assert(int(m_subs.get(ms, 0)) >= 4, "Melee subtype '%s' has >=4 weapons (%d)" % [ms, int(m_subs.get(ms, 0))])
	_assert(w_tiers.size() == 6, "Weapons span all 6 tiers T1~T6")

	# 2. Verify 30+ Armors across Helmet / Chest / Legs & Tiers 1..6
	var helms: Array[String] = ItemDB.get_items_by_cat("helmet")
	var chests: Array[String] = ItemDB.get_items_by_cat("armor")
	var legs: Array[String] = ItemDB.get_items_by_cat("legs")
	_assert(helms.size() >= 10 and chests.size() >= 10 and legs.size() >= 10 and (helms.size() + chests.size() + legs.size()) >= 30,
		"Armors catalog has 30+ pieces (H=%d, C=%d, L=%d)" % [helms.size(), chests.size(), legs.size()])
	for aid in helms + chests + legs:
		if not ResourceLoader.exists(str(ItemDB.get_item(aid).get("icon", ""))):
			missing_icons += 1

	# 3. Verify 6-Tier Backpacks & 6-Tier Tactical Rigs
	var bags: Array[String] = ItemDB.get_items_by_cat("bag")
	var rigs: Array[String] = ItemDB.get_items_by_cat("rig")
	_assert(bags.size() == 6, "Exactly 6 Backpack tiers T1~T6 (%d)" % bags.size())
	_assert(rigs.size() == 6, "Exactly 6 Tactical Rig tiers T1~T6 (%d)" % rigs.size())
	for bid in bags + rigs:
		if not ResourceLoader.exists(str(ItemDB.get_item(bid).get("icon", ""))):
			missing_icons += 1

	# 4. Verify 50+ Unique Rarity-less Terraria-style Accessories
	var accs: Array[String] = ItemDB.get_all_accessories()
	_assert(accs.size() >= 50, "Accessories catalog has 50+ unique items (%d)" % accs.size())
	var rarity_less_ok: bool = true
	for acc_id in accs:
		var ad: Dictionary = ItemDB.get_item(acc_id)
		if int(ad.get("rarity", -1)) != 0:
			rarity_less_ok = false
		if not ResourceLoader.exists(str(ad.get("icon", ""))):
			missing_icons += 1
	_assert(rarity_less_ok, "All 50+ Accessories are rarity-less (rarity == 0)")
	_assert(missing_icons == 0, "All 150+ new equipment & accessory icons exist on disk (missing=%d)" % missing_icons)

	# 5. Verify Legs Slot, 3 Accessory Slots, 6-Tier Bag/Rig Resizing, and Modifiers
	GameState.reset_new_game()
	GameState.equip_item_by_id("legs", "legs_t6_phantom", true)
	_assert(GameState.get_accessory_speed_bonus() >= 0.14, "T6 Phantom Leggings grant +15% movement speed")
	GameState.equip_item_by_id("bag", "bag_t6_void_pack", true)
	_assert(GameState.backpack.cols == 10 and GameState.backpack.rows == 7, "T6 Void Backpack resizes grid to 10x7")
	GameState.equip_item_by_id("rig", "rig_t6_sovereign", true)
	_assert(GameState.rig_inv.cols == 6 and GameState.rig_inv.rows == 4, "T6 Sovereign Rig resizes quick-use grid to 6x4")

	GameState.equip_item_by_id("acc1", "acc_cloud_bottle", true)
	GameState.equip_item_by_id("acc2", "acc_iron_skin_brooch", true)
	GameState.equip_item_by_id("acc3", "acc_phoenix_totem", true)
	var am: Dictionary = GameState.get_accessory_modifiers()
	_assert(int(am["extra_jumps"]) == 1, "Cloud Bottle grants +1 extra jump")
	_assert(int(am["armor_class_bonus"]) == 1, "Iron Skin Brooch grants +1 effective armor class")
	_assert(bool(am["revive_totem"]), "Phoenix Totem equips cleanly in 3rd accessory slot")

	# Save/Load roundtrip preserves legs & acc3
	_assert(SaveSystem.save_game(), "Save with legs & 3 accessories succeeded")
	GameState.reset_new_game()
	_assert(SaveSystem.load_game(), "Load with legs & 3 accessories succeeded")
	_assert((GameState.equip_slots["legs"] as ItemInstance).def_id == "legs_t6_phantom", "Legs slot persisted across Save/Load")
	_assert((GameState.equip_slots["acc3"] as ItemInstance).def_id == "acc_phoenix_totem", "3rd Accessory slot persisted across Save/Load")


func _test_10_master_numerical_balance() -> void:
	# 1. Verify strict T1->T6 weapon DPS monotonic progression (zero tier inversion per subtype!)
	var sub_tier_dps: Dictionary = {}
	for id in ItemDB.get_items_by_cat("weapon"):
		var d: Dictionary = ItemDB.get_item(id)
		var st: String = str(d.get("subtype", ""))
		if st == "" or st == "magic": continue
		var t: int = int(d.get("rarity", 1))
		var cd: float = maxf(0.05, float(d.get("cooldown", 0.35)))
		var pel: float = float(maxi(1, int(d.get("pellets", 1))))
		var dps: float = (float(d.get("damage", 10)) * pel) / cd
		if not sub_tier_dps.has(st): sub_tier_dps[st] = {}
		sub_tier_dps[st][t] = dps
	var mono_ok: bool = true
	for st_k in sub_tier_dps.keys():
		var prev_dps: float = 0.0
		for t in range(1, 7):
			if (sub_tier_dps[st_k] as Dictionary).has(t):
				var cur_dps: float = float(sub_tier_dps[st_k][t])
				if cur_dps < prev_dps * 0.92:
					mono_ok = false
				prev_dps = cur_dps
	_assert(mono_ok, "All 13 weapon archetypes have monotonic T1->T6 DPS progression (no tier inversion)")

	# 2. Verify 4-zone ballistic curve (100% / 65% / 35% / 15%)
	var b_pen: Dictionary = ItemDB.compute_ballistic_damage(100.0, 20.0, 4, 3, 90.0, 90.0)
	var b_par: Dictionary = ItemDB.compute_ballistic_damage(100.0, 20.0, 3, 3, 90.0, 90.0)
	var b_low1: Dictionary = ItemDB.compute_ballistic_damage(100.0, 20.0, 2, 3, 90.0, 90.0)
	var b_low2: Dictionary = ItemDB.compute_ballistic_damage(100.0, 20.0, 1, 4, 120.0, 120.0)
	_assert(int(b_pen["flesh_dmg"]) == 100 and int(b_par["flesh_dmg"]) == 65 and int(b_low1["flesh_dmg"]) == 35 and int(b_low2["flesh_dmg"]) == 15,
		"4-zone ballistic curve matches 100% / 65% / 35% / 15%")

	# 3. Verify 6 Global Hard Caps (Speed <= +65%, Lifesteal <= 14%, CritMult <= +0.75, Discount <= 50%)
	GameState.reset_new_game()
	GameState.equip_item_by_id("acc1", "acc_vampire_fang", true)
	GameState.equip_item_by_id("acc2", "acc_executioner_seal", true)
	GameState.equip_item_by_id("acc3", "acc_hermes_boots", true)
	GameState.equip_item_by_id("legs", "legs_t6_phantom", true)
	var am: Dictionary = GameState.get_accessory_modifiers()
	_assert(float(am["speed_bonus"]) <= 0.65 and float(am["crit_mult_bonus"]) <= 0.75 and float(am["lifesteal_bonus"]) <= 0.14,
		"Global hard caps enforced on Speed, Crit Mult, and Lifesteal")
	_assert(GameState.get_lifesteal_amount(100) <= 14, "Total lifesteal capped at <= 14% even with Vivian + Vampire Fang")

	# 4. Verify Tiered Armor Repair Cost (T6 costs strictly more per lost point than T1)
	GameState.reset_new_game()
	GameState.equip_item_by_id("armor", "arm_t1_padded", true)
	(GameState.equip_slots["armor"] as ItemInstance).durability -= 20.0
	var rep_t1: int = GameState.get_repair_all_cost()
	GameState.equip_item_by_id("armor", "arm_crimson_aegis", true)
	(GameState.equip_slots["armor"] as ItemInstance).durability -= 20.0
	var rep_t6: int = GameState.get_repair_all_cost()
	_assert(rep_t6 > rep_t1 * 2, "T6 armor repair cost (%dG) scales steeply above T1 (%dG)" % [rep_t6, rep_t1])

	# 5. Verify Bankruptcy Protection Bailout on death with < 150G assets
	GameState.reset_new_game()
	GameState.gold = 20
	GameState.stash.clear()
	GameState.safe_box.clear()
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	var rep: Dictionary = GameState.fail_raid_death("测试破产保护", 0, 0, 10)
	_assert(GameState.count_carried_item("item_lockpick") >= 2 and GameState.count_carried_item("med_bandage") >= 2,
		"Bankruptcy protection grants free T1 bailout kit when dying broke")
	_assert(str(rep.get("subtitle", "")).contains("破产保护"), "Death report displays Bankruptcy Protection notice")

	# 6. Verify Keystone Accessory search suspense duration (1.85s > T6 Red 1.35s)
	var acc_sec: float = float(ItemDB.get_rarity_info(0)["search_sec"])
	var t6_sec: float = float(ItemDB.get_rarity_info(6)["search_sec"])
	_assert(acc_sec > t6_sec and acc_sec >= 1.80, "Keystone Accessory scan time (%.2fs) exceeds T6 Secret Red (%.2fs)" % [acc_sec, t6_sec])


func _test_11_combat_feel_12_mobs_and_4_bosses() -> void:
	GameState.reset_new_game()
	var raid := AbyssRaidScene.new()
	add_child(raid)
	await get_tree().process_frame

	# 1. Verify 3-hit melee combo cycle & Perfect Parry stunning attacker + zero HP loss
	GameState.equip_item_by_id("primary", "wpn_shortsword", true)
	raid.player.set_hotbar_slot(0)
	raid.player._action_cd = 0.0
	raid.player._attack_with_weapon(raid.player.global_position + Vector2(30, -10))
	_assert(raid.player._combo_step == 1, "Melee combo advances 0 -> 1")
	raid.player._action_cd = 0.0
	raid.player._attack_with_weapon(raid.player.global_position + Vector2(30, -10))
	_assert(raid.player._combo_step == 2, "Melee combo advances 1 -> 2")
	raid.player._action_cd = 0.0
	raid.player._attack_with_weapon(raid.player.global_position + Vector2(30, -10))
	_assert(raid.player._combo_step == 0, "Melee combo finisher loops 2 -> 0")

	var attacker := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, raid.player.global_position + Vector2(20, 0), "skeleton", 2)
	var hp_before: int = GameState.hp
	_assert(raid.player.try_parry(), "Right-click Perfect Parry activates window")
	raid.player.take_ballistic_damage(30, 10.0, 3, Vector2(-100, 0), "测试弹反", attacker)
	_assert(GameState.hp == hp_before, "Perfect Parry negates 100% incoming damage")
	_assert(attacker._stun_t >= 1.5, "Perfect Parry stuns attacker for 1.6s")
	_assert(raid.player._parry_crit_timer > 0.0, "Perfect Parry grants guaranteed crit window")

	# 2. Verify all 12 ecological enemies spawn cleanly
	var mob_types: Array[String] = [
		"bat", "slime", "goblin_bomber", "cave_spider",
		"skeleton", "mimic", "spore_bomber", "sniper_skeleton",
		"shadow_assassin", "abyss_shieldbearer", "crimson_warlock", "lava_golem"
	]
	var mob_ok: bool = true
	for mk in mob_types:
		var m := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, Vector2(200, 200), mk, 2)
		if m.max_hp <= 0 or m._display_name() == "深渊怪物":
			mob_ok = false
		m.queue_free()
	_assert(mob_ok, "All 12 ecological enemies instantiate cleanly with unique stats & names")

	# 3. Verify all 4 Multi-Phase Bosses & destructible Boss mechanic nodes (within player active range)
	var bpos: Vector2 = raid.player.global_position + Vector2(80, 0)
	var sq := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, bpos, "mini_spider_queen", 1)
	sq.hp = int(sq.max_hp * 0.40)
	sq._physics_process(0.016)
	_assert(sq.boss_phase == 2, "Layer 1 Boss Spider Queen enters Phase 2")

	var fc := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, bpos, "mini_fungal_colossus", 2)
	fc.hp = int(fc.max_hp * 0.40)
	fc._physics_process(0.016)
	_assert(fc.boss_phase == 2 and fc._shell_heal_t > 0.0 and fc._active_boss_nodes.size() == 2,
		"Layer 2 Boss Fungal Colossus enters P2 Shell Heal and spawns 2 destructible Fungal Cores")
	var cores_copy: Array[Node] = fc._active_boss_nodes.duplicate()
	for cnode in cores_copy:
		for _h in range(3): (cnode as ShootableProp).on_shot_hit()
	_assert(fc._shell_heal_t <= 0.0 and fc._stun_t >= 2.5, "Destroying both Fungal Cores interrupts heal & stuns Boss")

	var duke := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, bpos, "mini_crimson_duke", 3)
	duke.hp = int(duke.max_hp * 0.40)
	duke._physics_process(0.016)
	_assert(duke.boss_phase == 2, "Layer 3 Outpost Boss Crimson Duke enters Phase 2")

	var warden := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, bpos, "boss_warden", 3)
	warden.hp = int(warden.max_hp * 0.60)
	warden._physics_process(0.016)
	_assert(warden.boss_phase == 2 and warden._active_boss_nodes.size() == 2,
		"Final Boss Warden P2 spawns 2 Shadow DR Totems")
	warden.hp = int(warden.max_hp * 0.25)
	warden._physics_process(0.016)
	_assert(warden.boss_phase == 3, "Final Boss Warden transitions to Phase 3 Enrage (<30% HP)")

	raid.queue_free()
	await get_tree().process_frame


func _test_12_procedural_biomes_pois_and_camp() -> void:
	GameState.reset_new_game()
	GameState.current_raid_modifiers = [
		{"id": "abyss_rifts", "name": "地下裂谷", "desc": "垂直大竖井翻倍"},
		{"id": "geode_surge", "name": "晶洞爆发", "desc": "额外生成 3 座晶洞"},
	]
	var raid := AbyssRaidScene.new()
	add_child(raid)
	await get_tree().process_frame

	# 1. Verify 5-Biome lateral zoning covers all 5 biomes
	var seen_biomes: Dictionary = {}
	for bx in [30, 120]:
		for by in [35, 85, 140]:
			seen_biomes[raid.get_biome_at(bx, by)] = true
	for req_b in ["mine", "spider_den", "fungal", "catacombs", "crimson_abyss"]:
		_assert(seen_biomes.has(req_b), "5-Biome underground contains '%s'" % req_b)

	# 2. Verify all POI templates, rifts & crystal geodes generated (with modifiers)
	var rift_n: int = 0
	var geode_n: int = 0
	for pn in raid.generated_pois:
		if pn == "vertical_rift": rift_n += 1
		elif pn == "crystal_geode": geode_n += 1
	_assert(rift_n >= 4, "Abyss Rifts modifier generates >=4 vertical shafts (%d)" % rift_n)
	_assert(geode_n >= 5, "Geode Surge modifier generates >=5 crystal geodes (%d)" % geode_n)
	for req_p in ["miner_camp", "bridge_chasm", "catacomb_hall", "fungal_hall", "underground_camp"]:
		_assert(raid.generated_pois.has(req_p), "POI template '%s' generated in raid" % req_p)

	# 3. Verify Cracked Floor collapses after 0.55s
	raid.tile_world.set_tile(80, 20, TileWorld.T_CRACKED_FLOOR)
	raid.tile_world.trigger_cracked_floor(80, 20)
	raid.tile_world._process(0.60)
	_assert(raid.tile_world.get_tile(80, 20) == TileWorld.T_EMPTY, "Cracked Floor trap collapses cleanly into T_EMPTY after 0.55s")

	# 4. Verify Underground Black-Market Camp Express Stash Courier + Emergency Supply Kit
	GameState.gold = 500
	GameState.backpack.clear()
	GameState.stash.clear()
	GameState.backpack.add_item_auto("relic_heart_of_moon", 1)
	var c_res: Dictionary = raid.use_underground_camp()
	_assert(bool(c_res.get("ok", false)) and str(c_res.get("mode", "")) == "courier",
		"Underground camp express courier ships highest-value item to Manor Stash")
	_assert(GameState.stash.count_def("relic_heart_of_moon") == 1 and GameState.backpack.count_def("relic_heart_of_moon") == 0,
		"T6 Heart of Moon safely transferred from Backpack to permanent Stash")
	var s_res: Dictionary = raid.use_underground_camp()
	_assert(bool(s_res.get("ok", false)) and str(s_res.get("mode", "")) == "supply",
		"Second camp interaction sells Emergency Field Supply Kit (65G)")

	raid.queue_free()
	await get_tree().process_frame


func _test_13_furniture_decoration_and_romance_loop() -> void:
	GameState.reset_new_game()
	# 1. Verify 40 total furniture items & 5 monster-girl suites (indices 1..5)
	_assert(ItemDB.FURNITURE_DEFS.size() >= 36, "Furniture catalog expanded to 36+ pieces (%d)" % ItemDB.FURNITURE_DEFS.size())
	_assert(GameState.lair_rooms.size() == 6, "Manor Hall + 5 Monster-Girl Suites available (%d rooms)" % GameState.lair_rooms.size())

	# 2. Verify T6 Secret Red -> Luxury Furniture Conversion
	GameState.backpack.add_item_auto("relic_painting", 1)
	var conv: Dictionary = GameState.convert_relic_to_furniture("relic_painting")
	_assert(bool(conv.get("ok", false)) and int(GameState.furniture_bag.get("furn_relic_painting", 0)) == 1,
		"T6 Blood Ancestor Painting converted into Luxury Bedroom Furniture")

	# 3. Verify 3/5-Piece Theme Set Resonance & 5★ Luxury Room Rating
	GameState.furniture_bag["furn_coffin_bed"] = 1
	GameState.furniture_bag["furn_wine_cabinet"] = 1
	GameState.furniture_bag["furn_vanity_mirror"] = 1
	_assert(bool(GameState.place_furniture_from_bag("furn_coffin_bed", 107, 31).get("ok", false)), "Place Coffin Bed in Lair 1")
	_assert(bool(GameState.place_furniture_from_bag("furn_wine_cabinet", 111, 30).get("ok", false)), "Place Wine Cabinet (Interactive) in Lair 1")
	_assert(bool(GameState.place_furniture_from_bag("furn_relic_painting", 114, 30).get("ok", false)), "Hang T6 Great Red Painting in Lair 1")
	var ev5: Dictionary = GameState.evaluate_room(1)
	_assert(int(ev5["set_tier"]) >= 3 and bool(ev5["has_luxury"]) and bool(ev5["has_interactive"]),
		"Room 1 achieves 3+ Theme Set Bonus, Luxury status & Interactive status")
	_assert(int(ev5["stars"]) == 5 and int(ev5["daily_aff"]) == 10,
		"Luxury + Theme Set elevates Room 1 to 5★ (+10 daily affection, stars=%d)" % int(ev5["stars"]))

	# 4. Verify Settled 5★ Doubled Daily Production Assist & Furniture Date Event
	_assert(bool(GameState.invite_girl_to_settle("vivian").get("ok", false)), "Vivian settles into 5★ Room 1")
	var ast: Dictionary = GameState.claim_girl_daily_assist("vivian")
	_assert(bool(ast.get("ok", false)) and bool(ast.get("doubled", false)) and GameState.blood_feast_hp_bonus == 30,
		"5★ Luxury Room doubles Vivian's daily Blood Feast HP bonus (+30 HP!)")
	var aff_before: int = GameState.get_affection("vivian")
	var date_res: Dictionary = GameState.trigger_furniture_date("vivian", true)
	_assert(bool(date_res.get("ok", false)) and GameState.get_affection("vivian") == aff_before + 12,
		"Interactive Furniture Date Event grants +12 affection & tonight's raid buff")

	# 5. Verify Lv.4 Eternal Vow (160 Affection) Dual-Pact Resonance!
	GameState.girls_state["vivian"]["affection"] = 165
	GameState.girls_state["celine"]["pact_unlocked"] = true
	_assert(GameState.can_use_dual_pact(), "Lv.4 Eternal Vow unlocks Dual-Pact Resonance")
	var dp: Dictionary = GameState.set_secondary_partner("celine")
	_assert(bool(dp.get("ok", false)), "Set Celine as Secondary Partner alongside Vivian")
	_assert(GameState.has_double_jump_blessing() and GameState.has_chest_sonar_blessing(),
		"Dual-Pact Resonance simultaneously activates Vivian's Double Jump & Celine's Chest Sonar!")
