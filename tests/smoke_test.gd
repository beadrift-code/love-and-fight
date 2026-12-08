extends Node
## 《Love and Fight》全链路自动化冒烟测试套件（覆盖塔科夫旋转网格、泰拉挖掘/爆破/平台、窝点家具评分、怪物娘恋爱契约、随机种子固定撤离与存档闭环）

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

	_test_tarkov_rotatable_grid()
	_test_homestead_furniture_and_vivian_romance()
	await _test_scenes_mining_bomb_and_extractions()
	_test_save_load_and_monthly_rotation()

	SaveSystem.delete_save()
	SaveSystem.save_path = SaveSystem.DEFAULT_SAVE_PATH

	print("==================================================")
	print("LOVE AND FIGHT SMOKE TEST RESULT: %d passed, %d failed" % [passed, failed])
	print("==================================================")
	get_tree().quit(0 if failed == 0 else 1)


func _test_tarkov_rotatable_grid() -> void:
	# 1. Test exact spatial packing & 90-degree rotation in a tight 3x3 grid
	var g := GridInventory.new(3, 3)
	# Place a 2x3 painting at (0, 0) -> leaves a 1x3 vertical strip at col x=2!
	var paint := ItemInstance.create("relic_painting", 1)
	_assert(paint.get_size() == Vector2i(2, 3), "Painting base size is 2x3")
	_assert(g.place_instance(paint, 0, 0, false), "Place 2x3 painting at (0,0)")

	# Now try placing a 3x1 musket WITHOUT rotation -> cannot fit anywhere in remaining 1x3 column!
	var musket := ItemInstance.create("wpn_musket", 1)
	_assert(musket.get_size() == Vector2i(3, 1), "Musket base size is 3x1")
	_assert(not g.can_place(musket, 2, 0, false), "Unrotated 3x1 musket rejected in 1x3 gap")
	# Rotate 90 degrees (cur_rot = true -> 1x3) -> fits cleanly at (2, 0)!
	_assert(g.can_place(musket, 2, 0, true), "Rotated 1x3 musket fits in 1x3 vertical gap")
	_assert(g.place_instance(musket, 2, 0, true), "Placed rotated musket at (2,0)")
	_assert(musket.rotated and musket.get_size() == Vector2i(1, 3), "Musket rotated size is 1x3")
	_assert(g.get_at(2, 2) == musket, "Cell (2,2) resolves to rotated musket")

	# Auto-add should also auto-rotate a 3x1 musket into a 1x3 column!
	var g2 := GridInventory.new(3, 3)
	_assert(g2.add_item_auto("relic_painting", 1) == 0, "Auto place 2x3 painting")
	_assert(g2.add_item_auto("wpn_musket", 1) == 0, "Auto-rotate & place 3x1 musket into remaining 1x3 column")

	# Stackable 1x1 torches vs non-stackable relics
	var g3 := GridInventory.new(2, 2)
	_assert(g3.add_item_auto("item_torch", 40) == 0, "40 torches stack in 1 cell")
	_assert(g3.items.size() == 1 and g3.count_def("item_torch") == 40, "Single stack of 40 torches")
	_assert(g3.add_item_auto("item_torch", 25) == 0, "Overflow 15 torches into 2nd cell (50 + 15)")
	_assert(g3.items.size() == 2 and g3.count_def("item_torch") == 65, "Two stacks totaling 65 torches")


func _test_homestead_furniture_and_vivian_romance() -> void:
	GameState.reset_new_game()
	GameState.add_gold(500)
	_assert(GameState.get_month() == 1 and GameState.get_day_in_month() == 1, "Day 1 calendar is Month 1 Day 1/10")

	# Room 1 initially lacks a bed, so Vivian cannot move in yet
	var chk_before: Dictionary = GameState.can_girl_move_into_room("vivian", 1)
	_assert(not bool(chk_before.get("ok", false)), "Vivian cannot move into unfurnished Room 1 yet")

	# Buy Crimson Velvet Coffin Bed (3x2, +35 gothic_crimson) & Gothic Magic Mirror (2x3, +30 gothic_crimson)
	_assert(bool(GameState.buy_furniture("furn_coffin_bed").get("ok", false)), "Buy crimson coffin bed")
	_assert(bool(GameState.buy_furniture("furn_vanity_mirror").get("ok", false)), "Buy gothic magic mirror")

	# Place inside Room 1 (tx: 102..119, ty: 25..32 -> interior floor y = 32, so 2-tall bed goes at ty=31, 3-tall mirror at ty=30)
	var p1: Dictionary = GameState.place_furniture_from_bag("furn_coffin_bed", 107, 31)
	_assert(bool(p1.get("ok", false)), "Place crimson coffin bed in Lair #1")
	var p2: Dictionary = GameState.place_furniture_from_bag("furn_vanity_mirror", 112, 30)
	_assert(bool(p2.get("ok", false)), "Place magic mirror in Lair #1")
	# Overlapping placement must be rejected
	GameState.furniture_bag["furn_rose_vase"] = 1
	_assert(not bool(GameState.can_place_furniture("furn_rose_vase", 108, 31).get("ok", false)), "Overlapping furniture placement rejected")

	var ev1: Dictionary = GameState.evaluate_room(1)
	_assert(bool(ev1.get("valid", false)) and int(ev1.get("comfort", 0)) >= 60, "Room 1 passes bed+light+comfort >= 60")
	var settle_res: Dictionary = GameState.invite_girl_to_settle("vivian")
	_assert(bool(settle_res.get("ok", false)), "Vivian settles permanently into decorated Lair #1")
	_assert(str(GameState.girls_state["vivian"]["status"]) == "settled", "Vivian status is settled")

	# Talk + Gift favorite Vintage Blood-Wine (1x2)
	GameState.backpack.add_item_auto("gift_blood_wine", 1)
	var aff_0: int = GameState.get_affection("vivian")
	GameState.talk_to_girl("vivian")
	var gres: Dictionary = GameState.gift_item_to_girl("vivian", "gift_blood_wine")
	_assert(bool(gres.get("ok", false)) and bool(gres.get("is_fav", false)), "Vivian loves Vintage Blood-Wine")
	_assert(GameState.get_affection("vivian") >= aff_0 + 50, "Affection increased from talk + favorite gift")
	_assert(GameState.has_double_jump_blessing() and GameState.get_lifesteal_amount(40) >= 4, "Vivian Bat-Wing & Life-Steal blessing active")


func _test_scenes_mining_bomb_and_extractions() -> void:
	# 1. Instantiate HomesteadScene cleanly
	var hs_packed := load("res://scenes/world/homestead.tscn") as PackedScene
	var hs: HomesteadScene = hs_packed.instantiate() as HomesteadScene
	add_child(hs)
	await get_tree().process_frame
	_assert(hs.player != null and hs.tile_world != null, "HomesteadScene instantiated cleanly")
	hs.toggle_build_mode()
	_assert(hs.build_mode, "Homestead B-key furniture build mode toggles on")
	hs.toggle_build_mode()
	hs.queue_free()
	await get_tree().process_frame

	# 2. Instantiate AbyssRaidScene with deterministic seed
	GameState.prepare_night_raid(202612)
	var raid_packed := load("res://scenes/world/abyss_raid.tscn") as PackedScene
	var raid: AbyssRaidScene = raid_packed.instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame

	_assert(raid.extractions.size() == 3, "All 3 fixed extraction points generated across 3 layers")
	_assert(raid.chests.size() >= 4, "Underground treasure chests & vault chests spawned")

	# Test pickaxe hardness: Copper Pickaxe (power 1) breaks Copper Ore, blocked by Dungeon Brick (power 2)
	raid.tile_world.set_tile(60, 20, TileWorld.T_ORE_COPPER)
	var r_mine1: Dictionary = raid.tile_world.damage_tile(60, 20, 99.0, 1, 0.0)
	_assert(bool(r_mine1.get("broken", false)), "Copper pickaxe breaks Copper Ore")

	raid.tile_world.set_tile(61, 20, TileWorld.T_DUNGEON_BRICK)
	var r_block: Dictionary = raid.tile_world.damage_tile(61, 20, 99.0, 1, 0.0)
	_assert(bool(r_block.get("blocked_by_power", false)) and raid.tile_world.get_tile(61, 20) == TileWorld.T_DUNGEON_BRICK,
		"Dungeon Brick resists power-1 Copper Pickaxe")

	# Test Black-Powder Bomb (blast_power = 2) breaching Dungeon Brick vault wall!
	var blasted: int = raid.tile_world.explode_at(raid.tile_world.tile_to_world_center(61, 20), 2.5, 2)
	_assert(blasted >= 1 and raid.tile_world.get_tile(61, 20) == TileWorld.T_EMPTY,
		"Black-Powder Bomb blasts through sealed Dungeon Brick wall")

	# Test Torch & Wooden Platform placement
	raid.tile_world.set_tile(62, 20, TileWorld.T_EMPTY)
	raid.tile_world.set_bg(62, 20, TileWorld.BG_CAVE_ROCK)
	raid.player.global_position = raid.tile_world.tile_to_world_center(60, 20)
	_assert(raid.player.try_place_tile_item("item_torch", TileWorld.T_TORCH, raid.tile_world.tile_to_world_center(62, 20)),
		"Player places Torch in cave")
	_assert(raid.tile_world.get_tile(62, 20) == TileWorld.T_TORCH, "Torch tile exists in world")

	# Test Bouncing Astral Staff projectile wall ricochet
	raid.tile_world.set_tile(65, 20, TileWorld.T_STONE)
	var orb: Projectile = Projectile.spawn(raid, raid.tile_world, raid.tile_world.tile_to_world_center(64, 20),
		Vector2(300.0, 0.0), 25, 100.0, Color("#cfa8f5"), true, 3, 0, false)
	orb._physics_process(0.06)
	_assert(orb.vel.x < 0.0 and orb.bounces_left == 2, "Astral Staff magic orb bounces off solid cavern rock wall")
	orb.queue_free()

	raid.queue_free()
	await get_tree().process_frame


func _test_save_load_and_monthly_rotation() -> void:
	# Put precious Idol in 2x2 Safe Box and uninsured Ore in Backpack -> test Death keeps Safe Box & drops uninsured Backpack!
	GameState.safe_box.clear()
	GameState.backpack.clear()
	_assert(GameState.safe_box.add_item_auto("relic_idol", 1) == 0, "2x2 Golden Idol fits in 2x2 Safe Box")
	_assert(GameState.backpack.add_item_auto("ore_gold", 5, false) == 0, "Uninsured gold ore in backpack")

	var day_before: int = GameState.day
	GameState.fail_raid_death("测试深渊失陷", 3, 25, 88)
	_assert(GameState.day == day_before + 1, "Day advances after night raid")
	_assert(GameState.safe_box.count_def("relic_idol") == 1, "Safe Box 100% preserves 2x2 Golden Idol on death")
	_assert(GameState.backpack.count_def("ore_gold") == 0, "Uninsured backpack loot dropped on death")

	# Advance across Month 1 end (Day 10 -> Day 11) and verify Month 2 visitor rotation!
	while GameState.day < 11:
		GameState.complete_raid_extraction("浅层主竖井吊笼", 2, 10, 36)
	_assert(GameState.get_month() == 2 and GameState.get_day_in_month() == 1, "Day 11 enters Month 2 Day 1/10")
	_assert(GameState.current_visitor_id != "" and GameState.current_visitor_id != "vivian",
		"New unsettled Monster Girl arrives at Carriage Station on Month 2 Day 1 (since Vivian settled)")

	# Save & Load round-trip check
	var saved_gold: int = 777
	GameState.gold = saved_gold
	_assert(SaveSystem.save_game(), "Save game JSON written")
	GameState.gold = 0
	_assert(SaveSystem.load_game(), "Load game JSON succeeded")
	_assert(GameState.gold == saved_gold and str(GameState.girls_state["vivian"]["status"]) == "settled",
		"Gold and Vivian settled lair persisted across Save/Load")
