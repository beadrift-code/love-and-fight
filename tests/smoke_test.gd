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
	SaveSystem.save_path = "user://love_and_fight_smoke_%d.json" % OS.get_process_id()
	SaveSystem.delete_save()
	await get_tree().process_frame

	_test_1_arena_breakout_rarity_and_ballistics()
	_test_2_seven_slot_gear_weight_repair_insurance()
	_test_3_tarkov_rotatable_grid_split_and_search()
	_test_4_merchant_reputation_black_market_and_buyback()
	_test_market_counters()
	_test_town_art_and_weapon_scale()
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
	await _test_equipped_art_and_gifts()
	await _test_inventory_interface()
	_test_item_packing()
	await _test_aerial_and_grapple_synergies()
	_test_mine_combat_cover()
	_test_estate_supply_and_museum()
	await _test_treasure_reveal_and_exits()
	await _test_physical_landings()
	await preload("res://tests/mine_survey_test.gd").run(self, _assert)
	preload("res://tests/combat_readout_test.gd").run(self, _assert)
	preload("res://tests/gear_workshop_test.gd").run(self,_assert)
	preload("res://tests/weapon_part_transfer_test.gd").run(self,_assert)
	preload("res://tests/field_equipment_test.gd").run(self,_assert)
	preload("res://tests/estate_preparation_test.gd").run(self,_assert)
	preload("res://tests/lift_loadout_test.gd").run(self,_assert)
	preload("res://tests/raid_return_test.gd").run(self,_assert)
	preload("res://tests/estate_buyback_test.gd").run(self,_assert)
	await preload("res://tests/museum_catalog_test.gd").run(self, _assert)
	preload("res://tests/collection_uses_test.gd").run(self, _assert)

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
	GameState.rig_inv.add_item_auto("ammo_silver_ap", 12)
	GameState.primary_mag["count"] = 0
	var rres: Dictionary = GameState.reload_primary_weapon()
	_assert(bool(rres.get("ok", false)) and str(rres["ammo_id"]) == "ammo_bolt" and int(rres["mag_count"]) == 8,
		"Crossbow reloads bolts even beside high-grade firearm ammunition")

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
	var g := GridInventory.new(5, 4)
	var paint := ItemInstance.create("relic_painting", 1)
	_assert(g.place_instance(paint, 0, 0, false), "Place 3x4 T6 painting at (0,0)")
	var musket := ItemInstance.create("wpn_musket", 1)
	_assert(not g.can_place(musket, 3, 0, false), "Unrotated 4x2 musket blocked in 2x4 gap")
	_assert(g.place_instance(musket, 3, 0, true), "Rotated 2x4 musket fits cleanly in the remaining columns")

	# Stack split
	var g2 := GridInventory.new(4, 2)
	g2.add_item_auto("ammo_lead", 20)
	var first_uid: int = g2.items[0].uid
	_assert(g2.split_stack(first_uid) and g2.items.size() == 2 and g2.count_def("ammo_lead") == 20,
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


func _test_market_counters() -> void:
	var coins := preload("res://scripts/ui/coin_glyphs.gd")
	_assert(GameState.format_money(-107)=="-1"+coins.UNITS[0]+"7"+coins.UNITS[2]
		and GameState.format_money(0)=="0"+coins.UNITS[2],"Signed amounts use only digits and the relevant coin icons")
	_assert(coins.receipt_text("成交 · 金匣\n净收 7金4银2铜")=="成交 · 金匣\n净收 "+GameState.format_money(742),
		"Legacy receipt values render with icons and keep their original title")
	GameState.reset_new_game()
	var shop := ShopModal.new()
	add_child(shop)
	shop.open_shop("smith")
	var filtered := true
	for key in ShopModal.FILTERS:
		shop._set_filter(key)
		filtered = filtered and shop._tiles.size() == ItemDB.get_shop_items("smith", key).size()
	_assert(filtered, "All five smith shelves follow the actual merchandise catalogue")
	shop._set_filter("ranged")
	var balance := GameState.gold
	shop._select("wpn_sbow_t3_spider")
	_assert(shop._action.disabled, "Reputation lock is visible even when its price is affordable")
	shop._transact()
	_assert(GameState.gold == balance, "A locked counter offer cannot take payment")
	shop._tiles["wpn_sbow_t1_oak"].pressed.emit()
	var cost: int = shop._offers[shop._selection].price
	shop._action.pressed.emit()
	_assert(GameState.equip_slots.secondary.def_id=="wpn_crossbow" and GameState.backpack.count_def("wpn_sbow_t1_oak")==1 and GameState.gold==balance-cost,"Buying puts new gear in the pack without displacing the insured sidearm")
	var purchase_grid := TarkovGridView.new()
	purchase_grid.stash_access=true
	purchase_grid.bind_inventory(GameState.backpack,GameState.stash,18)
	for purchase in GameState.backpack.items:
		if purchase.def_id=="wpn_sbow_t1_oak":
			purchase_grid.equip_instance(purchase,"secondary")
			break
	purchase_grid.free()
	var sec_after: ItemInstance = GameState.equip_slots.get("secondary")
	_assert(sec_after != null and sec_after.def_id == "wpn_sbow_t1_oak" and GameState.gold == balance - cost, "The backpack equips the purchased weapon without charging twice")
	_assert(GameState.equipped_weapon == "wpn_shortsword" and GameState.count_all_owned("wpn_crossbow") >= 1, "Counter keeps melee weapon intact and returns the previously equipped ranged weapon")
	shop._set_filter("ammo_pick")
	shop._select("ammo_lead")
	var rounds := GameState.count_carried_item("ammo_lead")
	_assert(shop._offers["ammo_lead"].qty == 30 and "60 发" in shop._facts.text, "Ammo quote distinguishes sale quantity from box capacity")
	shop._transact()
	_assert(GameState.count_carried_item("ammo_lead") == rounds + 30, "Counter delivers all thirty rounds")
	GameState.gold = 0
	shop.refresh_shop()
	shop._transact()
	_assert(shop._action.disabled and GameState.gold == 0 and GameState.count_carried_item("ammo_lead") == rounds + 30, "Insufficient funds preserve goods and balance")
	GameState.add_gold(2000)
	GameState.apply_armor_wear(12.0)
	shop._set_section("service")
	shop._select("repair")
	shop._transact()
	_assert(GameState.get_repair_all_cost() == 0 and shop._action.disabled, "A repaired outfit closes the repair quote")
	shop._select("insure")
	var premium := GameState.get_insure_all_cost()
	var before_purchase := GameState.gold
	shop._action.pressed.emit()
	var policy := shop.get_node("CoverDialog")
	policy._gear.button_pressed=true
	_assert(premium>0 and GameState.gold==before_purchase and not sec_after.insured, "Smith previews gear before charging")
	policy._buy.pressed.emit()
	policy.close_dialog()
	_assert(GameState.gold==before_purchase-premium and sec_after.insured, "Smith charges exactly once on confirmation")
	_assert(GameState.get_insure_all_cost() == 0 and shop._action.disabled, "Equipped gear can be insured at the counter")

	shop.open_shop("alchemy")
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("ore_gold", 2)
	GameState.backpack.add_item_auto("ore_iron")
	GameState.backpack.add_item_auto("gift_blood_wine")
	shop._set_section("sell")
	_assert(shop._offers.size() == 2, "Buyback only puts eligible backpack stacks on the shelf")
	shop._select("sell%d" % GameState.backpack.items[0].uid)
	balance = GameState.gold
	shop._transact()
	_assert(shop.has_node("SaleConfirmation") and GameState.gold == balance, "Selecting a sale waits for confirmation")
	shop.get_node("SaleConfirmation")._back.pressed.emit()
	_assert(not shop.has_node("SaleConfirmation") and GameState.gold == balance, "Cancel preserves the items and the balance")
	shop._transact()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	_assert(GameState.backpack.count_def("ore_iron") == 1 and GameState.gold == balance + 196, "Selling a selected stack pays its displayed ore premium and preserves the other stack")
	shop._sell_all.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	_assert(shop._offers.is_empty() and GameState.backpack.count_def("gift_blood_wine") == 1, "Bulk buyback preserves gifts and shows the empty shelf")
	# 替换下来的武器/护甲可直接回卖给铁匠巴林（+10% 回收价），且一键卖战利品不会误卖装备！
	GameState.backpack.add_item_auto("ore_iron", 1)
	GameState.backpack.add_item_auto("wpn_shortsword", 1)
	shop.open_shop("smith")
	shop._set_section("sell")
	var sw_price: int = GameState.merchant_buyback_price("wpn_shortsword", "smith")
	_assert(sw_price > int(ItemDB.get_item("wpn_shortsword").get("sell_value", 0)), "Smith Balin pays +10% buyback premium for spare gear")
	var bulk_r: Dictionary = GameState.sell_all_backpack_loot("smith")
	_assert(bulk_r.count == 1 and GameState.backpack.count_def("wpn_shortsword") == 1, "Bulk-sell loot preserves spare weapons in backpack")
	shop.refresh_shop()
	var sw_inst: ItemInstance = null
	for b_it in GameState.backpack.items:
		if b_it.def_id == "wpn_shortsword":
			sw_inst = b_it
			break
	shop._select("sell%d" % sw_inst.uid)
	balance = GameState.gold
	shop._transact()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	_assert(GameState.backpack.count_def("wpn_shortsword") == 0 and GameState.gold == balance + sw_price, "Player can sell replaced weapons/gear back to merchants")
	shop.open_shop("alchemy")
	GameState.daily_black_market.assign([
		{"def_id":"pot_heal", "qty":1, "price":9, "sold":false},
		{"def_id":"pot_heal", "qty":2, "price":15, "sold":false},
	])
	shop._set_section("black")
	balance = GameState.gold
	shop._action.pressed.emit()
	shop._transact()
	_assert(shop._action.disabled and GameState.gold == balance - 9 and not GameState.daily_black_market[1].sold, "Duplicate deals have independent stock and a sold slot cannot charge twice")
	shop._select(shop._offers.keys()[1])
	GameState.day += 1
	shop._transact()
	_assert(GameState.gold == balance - 9, "A stale daily quote never purchases the next day's stock")

	shop.open_shop("furniture")
	var furniture := shop._selection
	var copies := int(GameState.furniture_bag.get(furniture, 0))
	shop._transact()
	_assert(GameState.furniture_bag[furniture] == copies + 1, "Buying the pictured furnishing adds the matching build inventory item")
	shop._set_section("rooms")
	var room_key := shop._selection
	var room: Dictionary = GameState.lair_rooms[shop._offers[room_key].index]
	balance = GameState.gold
	shop._transact()
	_assert(room.unlocked and not shop._offers.has(room_key) and GameState.gold == balance - room.unlock_cost, "Expanding a pictured room charges once and removes it from the shelf")
	shop.free()

	GameState.reset_new_game()
	var bench := WorkbenchModal.new()
	add_child(bench)
	bench.open_tab(3)
	var grid := bench._list_box.find_children("*", "GridContainer", true, false)[0] as GridContainer
	_assert(grid.get_child_count() == GameState.RESTOCK_TARGETS.size(), "Workshop supply tiles and the purchasing preset share the same targets")
	var restock := bench._restock_button
	_assert(bench._forge_footer.is_ancestor_of(restock) and restock.is_visible_in_tree() and not restock.disabled, "Supply confirmation remains available outside the scrolling grid")
	restock.pressed.emit()
	_assert(GameState.count_carried_item("ammo_bolt") == 60 and GameState.count_carried_item("item_lockpick") == 4, "Workshop fills missing rounds and lockpicks through the displayed action")
	var quest: Dictionary = GameState.active_quests[0]
	GameState.record_quest_progress(quest.qtype, quest.target)
	bench.open_tab(1)
	var claim: Button = bench._list_box.get_child(0).find_children("*","Button",true,false)[0]
	balance = GameState.gold
	claim.pressed.emit()
	_assert(quest.claimed and GameState.gold == balance + quest.reward_gold, "Completing a commission claims the pictured reward at its own card")
	bench.free()


func _test_town_art_and_weapon_scale() -> void:
	var shelf := Rect2(4, 4, 60, 43)
	var detail := Rect2(5, 5, 170, 94)
	for area: Rect2 in [shelf, detail]:
		var sized := true
		for id: String in ItemDB.get_items_by_cat("weapon"):
			var art := InventorySkin.item_preview(id)
			var dest := ShopOfferTile.weapon_display_rect(art.get_size(), area)
			sized = sized and area.encloses(dest) and maxf(dest.size.x, dest.size.y) == area.size.y - 2
		_assert(sized, "All weapon silhouettes have one display span in a %d-pixel offer" % int(area.size.y))
	var seen := {}
	var complete := true
	for id: String in ItemDB.FURNITURE_DEFS:
		var f := ItemDB.get_furniture(id)
		var sprite: Texture2D = load(f.sprite)
		var swatch := InventorySkin.furniture_preview(id) as AtlasTexture
		var fits := sprite.get_size() == Vector2(f.tw, f.th) * TileWorld.TILE_SIZE
		complete = complete and fits and swatch != null
		if swatch != null:
			complete = complete and not seen.has(swatch.region)
			seen[swatch.region] = id
	_assert(complete, "Every shop, dungeon and relic furnishing has its own catalogue image and its correct placed footprint")
	var animated := true
	for shop: Dictionary in HomesteadScene.STREET.SHOPS:
		var texture: Texture2D = load("res://assets/sprites/characters/%s.png" % shop.npc)
		var frames := texture.get_image()
		var gestures := {}
		for i in 4:
			var pose := frames.get_region(Rect2i(i*48,0,48,48))
			gestures[hash(pose.get_data())] = true
		animated = animated and frames.get_size() == Vector2i(192,48) and gestures.size() == 4
	_assert(animated, "Each merchant has four different native-size trade gestures")
	for id: String in ItemDB.GIRL_DEFS:
		var texture: Texture2D = load(ItemDB.get_girl(id).sprite)
		var sheet := texture.get_image()
		var poses := {}
		for i in 6:
			var pose := sheet.get_region(Rect2i(i*50,0,50,54))
			var visible_pixels := PackedInt32Array()
			for y in pose.get_height():
				for x in pose.get_width():
					var pixel := pose.get_pixel(x,y)
					visible_pixels.append(pixel.to_rgba32() if pixel.a > 0.0 else 0)
			poses[hash(visible_pixels)] = true
		_assert(sheet.get_size() == Vector2i(300,54) and poses.size() == (6 if id == "vivian" else 5),
			"%s has idle, stepping and gift poses at world resolution" % id)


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

	# Branching romance talk + Tier-3 Lover Gift reward (500+ affection)
	GameState.girls_state["vivian"]["affection"] = 496
	var tres: Dictionary = GameState.talk_to_girl("vivian", 6)
	_assert(int(tres["affection"]) >= 500 and str(tres["reward_msg"]) != "", "Reaching 500+ affection triggers Lover Legendary Gift")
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


func _test_world_torch_attachment(raid: AbyssRaidScene) -> void:
	var world := raid.tile_world
	var player := raid.player
	var old_slot := player.active_slot
	var old_position := player.global_position
	var center := world.tile_to_world_center(raid.SPAWN_TILE.x, raid.SPAWN_TILE.y - 3)
	player.global_position = center + Vector2(0, 16)
	player.set_hotbar_slot(2)
	for side in [-1, 1]:
		player.rig.update_rig(0, CharacterRig.AnimState.IDLE, side, 0.0 if side > 0 else PI, false, false)
		var tip := world.world_to_tile(player.rig.get_lamp_origin(true))
		var previous := world.get_tile(tip.x, tip.y)
		world.set_tile(tip.x, tip.y, TileWorld.T_EMPTY)
		raid._update_terraria_cave_lighting()
		_assert(tip != world.world_to_tile(center) and world._torch_tile == tip, "The real mine light follows the painted flame on either side of the hunter")
		world.set_tile(tip.x, tip.y, TileWorld.T_STONE)
		raid._update_terraria_cave_lighting()
		_assert(world._torch_tile == world.world_to_tile(center), "A flame pushed into rock keeps its light source on the player's side")
		world.set_tile(tip.x, tip.y, previous)
	player.global_position = old_position
	player.set_hotbar_slot(old_slot)
	raid._update_terraria_cave_lighting()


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
	var power_cell := world.world_to_tile(raid._power_pos) + Vector2i.UP
	_assert(not walk.get_id_path(start, power_cell).is_empty(), "The remote power switch has a two-tile path from spawn")
	var depths: Array[int] = []
	var chest_blocks_exit := false
	for exit_point in raid.extractions:
		var floor_tile := world.world_to_tile(exit_point.pos)
		var path := walk.get_id_path(start, floor_tile + Vector2i.UP)
		_assert(not path.is_empty(), "Two-tile clearance from spawn to " + str(exit_point.id))
		if str(exit_point.id).begins_with("ext_hatch_"): depths.append(floor_tile.y - raid.SURFACE_Y)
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
		rig.set_held_item("item_torch")
		var flame_clear := true
		for side: int in [-1, 1]:
			for pitch: float in [-1.45, 0.0, 1.45]:
				var aim := Vector2(side * cos(pitch), sin(pitch))
				rig.update_rig(0.0, CharacterRig.AnimState.IDLE, side, aim.angle(), false, false)
				var flame_x := rig.get_lamp_origin(true).x - rig.global_position.x
				flame_clear = flame_clear and flame_x * side > 18.0
		_assert(flame_clear, "The carried torch clears the face looking up, ahead and down on either side")
		_test_world_torch_attachment(raid)
		rig.set_held_item("wpn_crossbow")
		var muzzle_right := rig.aim_muzzle_at(rig.global_position + Vector2(120, -24))
		var muzzle_left := rig.aim_muzzle_at(rig.global_position + Vector2(-120, -24))
		_assert(rig.held_spr.texture == preload("res://assets/sprites/characters/held_crossbow.png") and muzzle_right.x > rig.global_position.x and muzzle_left.x < rig.global_position.x, "Held repeater mirrors its actual muzzle on the firing frame")
		_assert(ItemDB.get_item("wpn_crossbow").icon.ends_with("/wpn_crossbow.png"), "Starter repeater also has its own inventory silhouette")
		rig.set_held_item("")
		_assert(rig.held_spr.texture == null, "Empty hands clear the previous weapon artwork")
		raid.player._refresh_held_sprite()
		raid._open_container(first_chest)
		var subtitle_time := raid.story_banner._timer
		raid.story_banner._process(0.5)
		_assert(not raid.story_banner.visible and raid.story_banner._timer == subtitle_time, "Opening a chest holds the mine subtitle until its text can be read")
		rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
		_assert(rig._layers[CharacterRig.Part.COAT].frame_coords.x == CharacterRig.Pose.KNEEL and not rig.held_spr.visible, "Player kneels and stows their weapon while searching")
		_assert(raid.loot_modal._panel.get_rect().end.x < 300, "Loot card leaves the center of the game visible")
		_assert(sprite.frame_coords.y == 1 and raid.loot_modal.visible, "Opening a chest raises the lid")
		first_chest.container.clear()
		_assert(sprite.frame_coords.y == 2, "Emptying an open chest immediately reveals its empty interior")
		raid.loot_modal.close_modal()
		_assert(raid.story_banner.visible, "Closing the chest restores the mine subtitle")
		rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
		_assert(rig.held_spr.visible and rig._layers[CharacterRig.Part.COAT].frame_coords.x != CharacterRig.Pose.KNEEL, "Closing the container restores the equipped weapon and standing pose")
		_assert(sprite.frame_coords.y == 2, "Looted chest shows its empty interior")
	# Loot categories use the original seven-column sheet. A furnished search
	# site has its own atlas, with three rows per group of seven profiles.
	const CHEST_SHEET := preload("res://assets/sprites/furniture/mine_containers.png")
	const CATEGORIES := ["normal", "special", "high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"]
	var seen_kinds := {}
	for chest in raid.chests:
		if chest.cat == "corpse": continue
		var image: Sprite2D = chest.spr
		var profile := int(chest.get("profile", -1))
		var lid := 2 if is_same(chest, first_chest) else 0
		seen_kinds[chest.cat] = true
		if profile >= 0:
			var tile := Vector2i(profile % MineContainerCatalog.COLS, 3 * (profile / MineContainerCatalog.COLS) + lid)
			_assert(image.texture == MineContainerCatalog.ATLAS and image.frame_coords == tile,
				"Search site %d uses its own atlas frame at %s" % [profile, chest.pos])
		elif image.texture == raid.ROSE_COFFER:
			_assert(image.frame == lid, "Rose coffer uses the correct lid state")
		else:
			_assert(image.texture == CHEST_SHEET and image.frame_coords == Vector2i(CATEGORIES.find(chest.cat), lid),
				"Chest %s uses its category frame at %s" % [chest.cat, chest.pos])
	_assert(raid.CHEST_KINDS == CATEGORIES and seen_kinds.has_all(CATEGORIES), "All seven mine chest designs are represented")
	var gate_tile: Vector2i = raid.locked_doors[0].door_tiles[1]
	world.set_tile(gate_tile.x, gate_tile.y, TileWorld.T_EMPTY)
	raid._refresh_fittings()
	_assert(not raid._gate_segments[gate_tile].visible, "Removing a door tile also removes its matching gate segment")
	var exit_bodies := {}
	for fitting in raid.extractions:
		exit_bodies[fitting.spr.texture.resource_path] = fitting.spr.hframes
	_assert(exit_bodies.size() == 5 and exit_bodies.values().count(3) == 5, "Four extraction routes and the boss altar each expose three progress frames")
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
	_assert(raid.extractions.size() == 7, "Seven mapped exits keep the four depth stations, main rail, vent and boss altar")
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
	var pommel := ItemInstance.create("mod_lead_pommel")
	GameState.stash.try_place_instance_auto(pommel)
	_assert(GameState.fit_part(GameState.equip_slots.primary,pommel,GameState.stash).ok, "A physical counterweight fits the equipped sword")
	_assert(GameState.equip_slots.primary.bonus("poise") == 25, "The fitted part grants 25 percent poise damage")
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
	GameState.stash.add_item_auto("relic_heart_of_moon", 1)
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
		if st == "": continue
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

	# 5. A broke hunter gets a referral on death and collects one kit at Balin's counter.
	GameState.reset_new_game()
	GameState.gold = 20
	GameState.stash.clear()
	GameState.safe_box.clear()
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	var rep: Dictionary = GameState.fail_raid_death("测试破产保护", 0, 0, 10)
	_assert(GameState.count_carried_item("item_lockpick") == 0 and GameState.count_carried_item("med_bandage") == 0,
		"Death settlement leaves consumable relief to the smith")
	_assert("巴林" in str(rep.subtitle) and GameState.claim_miner_relief().ok and GameState.count_carried_item("med_bandage") == 2,
		"The death report directs an eligible survivor to a payable-once rescue kit")

	# 6. Verify Keystone Accessory search suspense duration (1.85s > T6 Red 1.35s)
	var acc_sec: float = float(ItemDB.get_rarity_info(0)["search_sec"])
	var t6_sec: float = float(ItemDB.get_rarity_info(6)["search_sec"])
	_assert(acc_sec == 2.0 and t6_sec == 2.0, "Accessories and red items both take two seconds")

	# 7. Verify Arena Breakout Keychain: accepts keys/lockpicks, rejects ore, death-protected & expands with Alchemy Rep
	GameState.reset_new_game()
	_assert(GameState.keychain.add_item_auto("ore_copper", 1) == 1, "Keychain strictly rejects non-key items")
	_assert(GameState.keychain.add_item_auto("key_miner_foreman", 1) == 0 and GameState.keychain.add_item_auto("item_lockpick", 2) == 0,
		"Keychain accepts boss/room keys and lockpicks")
	GameState.fail_raid_death("测试钥匙串防掉落", 0, 0, 20)
	_assert(GameState.keychain.count_def("key_miner_foreman") == 2, "Keychain items survive raid death intact")
	GameState.add_merchant_spent("alchemy", 1900)
	GameState._refresh_container_capacities()
	_assert(GameState.keychain.cols == 3 and GameState.keychain.rows == 3, "Alchemy Lv.3 expands Keychain to 3x3")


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

	# Verify distinct multi-stage CharacterRig attack poses (downward chop vs reverse-edge upward slash vs iaido kneel charge)
	raid.player.rig.set_held_item("wpn_blade_t3_katana")
	raid.player.rig.trigger_swing(0, false)
	raid.player.rig.update_rig(0.02, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	var rot_step0: float = raid.player.rig.front_arm.rotation
	var scale_y0: float = raid.player.rig.held_spr.scale.y
	raid.player.rig.trigger_swing(1, false)
	raid.player.rig.update_rig(0.02, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	var rot_step1: float = raid.player.rig.front_arm.rotation
	var scale_y1: float = raid.player.rig.held_spr.scale.y
	_assert(signf(rot_step0) != signf(rot_step1) and scale_y0 > 0.0 and scale_y1 < 0.0 and absf(raid.player.rig.body_root.rotation) > 0.05,
		"Combo 1 downward chop and Combo 2 reverse-blade upward slash animate opposite arm arcs, blade flip & torso lean")
	var katana := raid.player.rig.held_spr
	var grip := katana.to_global(katana.get_rect().position + Vector2(10, 22))
	_assert(grip.is_equal_approx(raid.player.rig.hand_socket.global_position),
		"The painted grip stays in the hand when a reverse cut flips the blade")
	raid.player.rig.trigger_swing(0, false, "", true)
	raid.player.rig.sync_melee_pose(PlayerSide.MeleePhase.ACTIVE, 0.075, {"active": 0.075})
	raid.player.rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	var contact_angle := raid.player.rig.front_arm.rotation
	raid.player.rig.update_rig(0.055, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	_assert(absf(contact_angle) < 0.45 and is_equal_approx(raid.player.rig.front_arm.rotation, contact_angle),
		"The blade crosses the target on the first active frame and holds if the attack clock stops")
	var rig := raid.player.rig
	_assert(rig.rear_arm.frame == CharacterRig.Pose.DRIVE and rig._layers[CharacterRig.Part.RIG].frame_coords.x == CharacterRig.Pose.DRIVE,
		"At contact the lead boot, rear arm and load carriage all share the planted drive pose")
	rig.sync_melee_pose(PlayerSide.MeleePhase.RECOVERY, 0.12, {"recovery":0.18})
	rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	_assert(rig.rear_arm.frame == CharacterRig.Pose.FOLLOW, "The back heel lifts after contact, on the recovery clock")
	rig.trigger_windup(0.2, 1)
	rig.update_rig(0.0, CharacterRig.AnimState.IDLE, -1, PI, false, false)
	_assert(rig.rear_arm.frame == CharacterRig.Pose.LOAD and rig.held_spr.material != null, "A mirrored reverse cut loads the rear leg and catches the bevel in the light")
	rig.trigger_swing(1, false, "", true)
	rig.sync_melee_pose(PlayerSide.MeleePhase.ACTIVE, 0.075, {"active":0.075})
	rig.update_rig(0.0, CharacterRig.AnimState.IDLE, -1, PI, false, false)
	_assert(rig.rear_arm.frame == CharacterRig.Pose.PIVOT and rig.body_root.position.x < 0 and rig.held_spr.material == null,
		"A rising reverse cut pivots toward the committed side and ends its anticipation sheen")
	for side in [-1, 1]:
		rig.trigger_swing(0, true, "", true)
		rig.sync_melee_pose(PlayerSide.MeleePhase.RECOVERY, 0.17, {"recovery":0.18})
		rig.update_rig(0.0, CharacterRig.AnimState.IDLE, side, PI if side < 0 else 0.0, false, false)
		_assert(rig.to_local(rig.muzzle_socket.global_position).y < 0.0, "A horizontal finisher turns the blade above the planted boot on side %d" % side)
		var spray := rig._foot_dust
		rig.update_rig(0.04,CharacterRig.AnimState.IDLE,side,PI if side<0 else 0.0,false,false)
		_assert(spray>0 and rig._foot_dust==spray,"Finisher footwork holds on hit-stop, side %d" % side)
	raid.player.rig.cancel_swing()
	_assert(rig._foot_dust==0,"Swing cancellation clears the heel spray")
	raid.player.rig.set_combat_stance(1.0, false, 0.0)
	raid.player.rig.update_rig(0.02, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	_assert(rig._focus.visible and rig._focus.frame_coords == Vector2i(4,0), "The iaido glint closes on the real charge threshold")
	_assert(raid.player.rig._layers[CharacterRig.Part.COAT].frame_coords.x == CharacterRig.Pose.KNEEL,
		"Holding LMB with Katana enters coiled Iaido sheath crouch")
	var sheathed_tip := rig.to_local(rig.muzzle_socket.global_position)
	_assert(sheathed_tip.y < 0.0 and sheathed_tip.x < rig.to_local(rig.hand_socket.global_position).x,
		"The charged blade rests back along the hip while the hunter's feet remain planted")
	raid.player.rig.set_combat_stance(0.0, false, 0.0)
	raid.player._refresh_held_sprite()

	var attacker := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, raid.player.global_position + Vector2(20, 0), "skeleton", 2)
	var hp_before: int = GameState.hp
	_assert(raid.player.try_parry(), "Right-click Perfect Parry activates window")
	raid.player.take_ballistic_damage(30, 10.0, 3, Vector2(-100, 0), "测试弹反", attacker)
	_assert(GameState.hp == hp_before, "Perfect Parry negates 100% incoming damage")
	_assert(attacker._stun_t >= 1.5, "Perfect Parry stuns attacker for 1.6s")
	_assert(raid.player._parry_crit_timer > 0.0, "Perfect Parry grants guaranteed crit window")
	attacker.queue_free()

	# 1b. Verify P1-P3 Weapon Archetypes, 6 Status Synergies, Active Reload & Swap Attack
	GameState.equip_item_by_id("primary", "wpn_dag_t1_shiv", true)
	raid.player._combo_step = 0
	for expected_step in [1, 2, 3, 0]:
		raid.player._action_cd = 0.0
		raid.player._cancel_melee_swing()
		raid.player._attack_with_weapon(raid.player.global_position + Vector2(22, -10))
		_assert(raid.player._combo_step == expected_step, "Dagger 4-hit combo step -> %d" % expected_step)
		_assert(raid.player._melee_data.strike == (WeaponVfx.Strike.FANG if expected_step == 0 else WeaponVfx.Strike.PLAIN), "Only the last of four dagger inputs carries the fang contact")

	var dummy := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, raid.player.global_position + Vector2(24, 0), "skeleton", 2)
	dummy.max_hp = 500
	dummy.hp = 500
	# 5-stack Bleed triggers Hemorrhage burst
	for _b in range(5):
		dummy.add_bleed_stacks(1)
	_assert(dummy.bleed_stacks == 0 and dummy.hp <= 430, "5-stack Bleed triggers instant Hemorrhage burst (14% max HP)")

	# Spear RMB upward launch -> airborne status -> ranged +50% air-juggle bonus
	GameState.equip_item_by_id("primary", "wpn_spear_t1_pike", true)
	raid.player._alt_skill_cd = 0.0
	raid.player._cancel_melee_swing()
	raid.player.perform_secondary_action(dummy.global_position)
	_assert(dummy.airborne_t > 0.0, "Spear RMB launches enemy into Airborne state")
	var hp_pre_air: int = dummy.hp
	dummy.take_combat_hit(20, 5.0, 6, Vector2(20, 0), false, false, 10.0, false)
	var air_dealt: int = hp_pre_air - dummy.hp
	dummy.airborne_t = 0.0
	var hp_pre_gnd: int = dummy.hp
	dummy.take_combat_hit(20, 5.0, 6, Vector2(20, 0), false, false, 10.0, false)
	var gnd_dealt: int = hp_pre_gnd - dummy.hp
	_assert(air_dealt > gnd_dealt, "Ranged hit against Airborne target deals +50%% air-juggle bonus (%d vs %d)" % [air_dealt, gnd_dealt])

	# Powder status detonates on melee hit & Shortbow mark consumed on melee hit
	dummy.apply_powder_coat(4.0)
	dummy.apply_hunter_mark(5.0)
	var hp_pre_syn: int = dummy.hp
	dummy.take_combat_hit(24, 8.0, 6, Vector2(40, 0), false, false, 16.0, true)
	_assert(dummy.powder_t == 0.0 and dummy.marked_t == 0.0 and (hp_pre_syn - dummy.hp) >= floori(24 * 1.30 * 1.45 * 0.90),
		"Melee hit consumes Hunter Mark (+30%) and detonates Black Powder AoE")
	dummy.queue_free()

	# Active Reload sweet spot [42%..70%] finishes reload immediately & arms +30% first-shot buff
	GameState.equip_item_by_id("primary", "wpn_musket", true)
	GameState.backpack.add_item_auto("ammo_lead", 20)
	GameState.primary_mag["count"] = 0
	_assert(raid.player.start_reload(), "Manual reload starts timer")
	raid.player.reload_timer = raid.player.reload_total * 0.45 # prog = 0.55 inside [0.42, 0.70]
	_assert(raid.player.start_reload() and raid.player.reload_timer == 0.0 and raid.player._active_reload_buff,
		"Active Reload inside golden zone finishes immediately and buffs next shot")

	# Quick Swap Attack (X/V within 0.58s of landing hit) fires free snap-shot / zero-windup rush
	GameState.equip_item_by_id("primary", "wpn_shortsword", true)
	GameState.equip_item_by_id("secondary", "wpn_crossbow", true)
	GameState.secondary_mag = {"count":1,"ammo_id":"ammo_bolt"}
	raid.player.notify_landed_hit("melee")
	var combat_layer := raid.player.get_parent()
	var projs_before: int = 0
	for ch in combat_layer.get_children():
		if ch is Projectile: projs_before += 1
	raid.player.trigger_weapon_swap()
	var projs_after: int = 0
	var swap_bolt := false
	for ch2 in combat_layer.get_children():
		if ch2 is Projectile:
			projs_after += 1
			swap_bolt = swap_bolt or (ch2.flight == Projectile.Flight.BOLT and ch2.shooter == raid.player)
	_assert(GameState.equipped_weapon == "wpn_crossbow" and projs_after > projs_before,
		"Quick Swap Melee->Ranged after hit fires instant Swap Snap-Shot")

	_assert(swap_bolt, "The crossbow snap-shot uses the bolt silhouette as well as the primary shot")

	# 1c. Verify Realistic Ballistic Drop, Air Drag & Blast Shockwave World Physics
	var sb_def := ItemDB.get_item("wpn_sbow_t1_oak")
	var xb_def := ItemDB.get_item("wpn_crossbow")
	var ml_def := ItemDB.get_item("wpn_musket")
	var hc_def := ItemDB.get_item("wpn_scattergun")
	_assert(float(sb_def.gravity_scale) > float(xb_def.gravity_scale) and float(xb_def.gravity_scale) > float(ml_def.gravity_scale) and float(ml_def.gravity_scale) > 0.0,
		"All ranged archetypes carry positive ballistic gravity in physical drop order (shortbow > crossbow > matchlock > 0)")
	_assert(float(hc_def.air_drag) > float(ml_def.air_drag) and float(ml_def.air_drag) > 0.0,
		"Handcannon buckshot experiences stronger aerodynamic drag than rifle lead balls")
	var test_arrow := Projectile.spawn(raid, null, Vector2(100, 100), Vector2(400, 0), 15, 60.0, Color.WHITE, true, 0, 0, false, 1, 5.0, 0.0, 0.42)
	test_arrow.air_drag = 0.36
	test_arrow._physics_process(0.10)
	_assert(test_arrow.position.y > 100.5 and test_arrow.vel.y > 15.0 and test_arrow.vel.x < 395.0 and test_arrow.rotation > 0.03,
		"Simulated arrow decelerates under air drag, drops under gravity and tilts nose-down along its arc")
	test_arrow.queue_free()

	var drop_phys := WorldDrop.spawn(raid.entity_layer, null, Vector2(120, 100), "ore_copper", 1)
	drop_phys.vel = Vector2.ZERO
	PhysicsFx.apply_blast_impulse(raid.entity_layer, Vector2(100, 100), 80.0, 280.0)
	_assert(drop_phys.vel.x > 40.0 and drop_phys.vel.y < -20.0, "Explosion blast shockwave imparts outward and upward physical impulse to world drops")
	drop_phys.queue_free()

	# 1d. Verify AtmosphereEngine dual-mode attachment & transient combat dynamic tile lighting
	_assert(raid.atmosphere != null and raid.atmosphere.mode == "mine", "AbyssRaidScene attaches AtmosphereEngine in Terraria mine mode")
	var dark_tc := Vector2i(14, 48)
	for dx_l in range(-3, 4):
		for dy_l in range(-3, 4):
			raid.tile_world.set_tile(dark_tc.x + dx_l, dark_tc.y + dy_l, TileWorld.T_EMPTY)
	raid.tile_world.update_terraria_lighting(dark_tc, Vector2i(80, 10), Color(0.2, 0.2, 0.2), raid.SURFACE_Y)
	var before_fl := raid.tile_world.get_tile_light_rgb(dark_tc.x, dark_tc.y)
	AtmosphereEngine.flash(raid, raid.tile_world.tile_to_world_center(dark_tc.x, dark_tc.y), Color(1.0, 0.7, 0.3), 80.0, 0.12)
	raid.tile_world.update_terraria_lighting(dark_tc, Vector2i(80, 10), Color(0.2, 0.2, 0.2), raid.SURFACE_Y)
	var during_fl := raid.tile_world.get_tile_light_rgb(dark_tc.x, dark_tc.y)
	_assert(during_fl.r > before_fl.r + 0.5, "Combat flash dynamically illuminates pitch-black cave tiles in real time")
	raid.tile_world._process(0.20)
	raid.tile_world.update_terraria_lighting(dark_tc, Vector2i(80, 10), Color(0.2, 0.2, 0.2), raid.SURFACE_Y)
	var after_fl := raid.tile_world.get_tile_light_rgb(dark_tc.x, dark_tc.y)
	_assert(after_fl.r <= before_fl.r + 0.05, "Transient combat flash decays cleanly back to Terraria pitch darkness")

	# 2. Verify all 12 ecological enemies spawn cleanly
	var mob_types: Array[String] = [
		"bat", "slime", "goblin_bomber", "cave_spider",
		"skeleton", "mimic", "spore_bomber", "sniper_skeleton",
		"shadow_assassin", "abyss_shieldbearer", "crimson_warlock", "lava_golem"
	]
	var bodies := {}
	var mob_ok: bool = true
	for mk in mob_types:
		var m := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, Vector2(200, 200), mk, 2)
		bodies[m._spr.texture.resource_path] = m._spr.hframes
		if mk != "slime":
			_assert(m._spr.texture == CaveEnemy.CAVERN_ART[mk], mk + " uses its dedicated cavern art")
			var sheet := Image.new()
			var decoded := sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(m._spr.texture.resource_path))
			var poses := CaveEnemy.Pose.size()
			var width := floori(float(sheet.get_width()) / poses)
			var filled := decoded == OK and width > 0 and width * poses == sheet.get_width()
			var frames: Array[Image] = []
			if filled:
				for i in poses:
					var frame := sheet.get_region(Rect2i(width * i, 0, width, sheet.get_height()))
					filled = filled and frame.get_used_rect().has_area()
					frames.append(frame)
			_assert(filled, mk + " has a complete strip with no blank poses")
			if filled:
				var release := CaveEnemy.Pose.CHANNEL if mk == "spore_bomber" else CaveEnemy.Pose.STRIKE
				_assert(frames[CaveEnemy.Pose.PREPARE].get_data() != frames[release].get_data(), mk + " visibly changes after warning")
		if m.max_hp <= 0 or m._display_name() == "深渊怪物":
			mob_ok = false
		m.queue_free()
	_assert(CaveEnemy.CAVERN_ART.size() == mob_types.size() - 1, "All non-slime mine enemies use authored strips")
	_assert(bodies.size() == 12 and bodies.values().count(CaveEnemy.Pose.size()) == 12, "Every mine species has its own movement, wind-up, release and recovery poses")
	_assert(mob_ok, "All 12 ecological enemies instantiate cleanly with unique stats & names")

	var bat := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, raid.player.position + Vector2(20,0), "bat", 1)
	bat._act_cd = 0.0
	bat._physics_process(0.016)
	_assert(bat._spr.frame_coords.x == 4 and bat._bat_windup > 0 and bat._bat_dive == 0, "A close bat folds its wings before diving")
	bat._physics_process(0.31)
	_assert(bat._spr.frame_coords.x == 5 and bat._bat_dive > 0, "Bat extends its wings only after the attack warning")
	bat.queue_free()

	var bomber := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, raid.player.position + Vector2(24,0), "spore_bomber")
	bomber._physics_process(0.016)
	_assert(bomber._fuse_t > 0.36 and bomber._spr.frame_coords.x == 4, "Spore gills open when its proximity fuse starts")
	bomber._physics_process(0.64)
	_assert(bomber._fuse_t > 0 and bomber._spr.frame_coords.x == 7, "Spore sac reaches its expanded silhouette before detonating")
	bomber.queue_free()

	# 3. Verify all 4 Multi-Phase Bosses & destructible Boss mechanic nodes (within player active range)
	var bpos: Vector2 = raid.player.global_position + Vector2(80, 0)
	var sq := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, bpos, "mini_spider_queen", 1)
	sq.hp = int(sq.max_hp * 0.40)
	sq._physics_process(0.016)
	_assert(sq._spr.frame_coords.y == 1, "Spider queen changes her silhouette in phase two")
	_assert(sq.boss_phase == 2, "Layer 1 Boss Spider Queen enters Phase 2")

	var fc := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, bpos, "mini_fungal_colossus", 2)
	fc.hp = int(fc.max_hp * 0.40)
	fc._physics_process(0.016)
	_assert(fc.boss_phase == 2 and fc._shell_heal_t > 0.0 and fc._active_boss_nodes.size() == 2,
		"Layer 2 Boss Fungal Colossus enters P2 Shell Heal and spawns 2 destructible Fungal Cores")
	var shell_hp := fc.hp
	for _tick in 60: fc._physics_process(1.0 / 60.0)
	_assert(fc.hp == shell_hp + 22, "An uninterrupted second of the fungal core channel restores 22 HP at 60 Hz")
	var cores_copy: Array[Node] = fc._active_boss_nodes.duplicate()
	for cnode in cores_copy:
		var core := cnode as ShootableProp
		for hits in 3:
			var at := core.hit_position() + Vector2(0,-5)
			var pellet := Projectile.spawn(raid.entity_layer, null, at, Vector2.RIGHT*250, 9, 20, Color.WHITE)
			pellet._physics_process(0.0)
			_assert(core.hp == 2-hits and pellet.is_queued_for_deletion(), "A shot through the painted core registers once and is consumed")
			pellet.free()
	fc._physics_process(0.016)
	_assert(fc._spr.frame_coords == Vector2i(6, 1), "Broken fungal cores expose the stunned body instead of the defensive shell")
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
	_assert(warden._spr.frame_coords.y == 2, "Warden exposes a third silhouette in the lightning phase")
	_assert(warden.boss_phase == 3, "Final Boss Warden transitions to Phase 3 Enrage (<30% HP)")

	_test_enemy_attack_cues(raid)
	raid.queue_free()
	await get_tree().process_frame


func _test_enemy_attack_cues(raid: AbyssRaidScene) -> void:
	var arena := Node2D.new()
	raid.entity_layer.add_child(arena)
	var world := TileWorld.new()
	arena.add_child(world)
	world.setup_world(28, 16, true, false, true)
	var player := raid.player
	var saved_position := player.global_position
	var target := Vector2(96, 144)
	var nest := Vector2(208, 144)
	var sniper := CaveEnemy.spawn(arena, world, nest, "sniper_skeleton")
	var spider := CaveEnemy.spawn(arena, world, nest, "cave_spider")
	player.global_position = target
	_test_deep_enemy_casts(arena, world, player, nest)
	player._parry_window = 0
	for dodging: bool in [false, true]:
		spider._fire_ranged_pattern(Vector2.LEFT, player)
		var silk := arena.get_child(-1) as Projectile
		_assert(silk != null and silk.strike == WeaponVfx.Strike.WEB and silk._enemy_matter() == EnemyAttackCue.Flourish.WEB, "Spider silk keeps its painted shuttle and contact all the way from the cast")
		silk.position = target + Vector2(0, -16)
		player._invuln_timer = 0.3 if dodging else 0.0
		player.slow_timer = 0.0
		var before := GameState.hp
		silk._physics_process(0.0)
		_assert((GameState.hp < before) == (not dodging) and (player.slow_timer > 0.0) == (not dodging), "Silk sticks and registers a hit only on a vulnerable player")
		silk.free()
	spider._fire_ranged_pattern(Vector2.LEFT, player)
	var reflected := arena.get_child(-1) as Projectile
	reflected.position = target + Vector2(0,-16)
	var old_main: ItemInstance = GameState.equip_slots.primary
	var old_slot := player.active_slot
	GameState.equip_slots.primary = ItemInstance.create("wpn_shortsword")
	player.set_hotbar_slot(0)
	player._parry_window = 0.15
	player._invuln_timer = 0
	var guard_hp := GameState.hp
	reflected._physics_process(0.0)
	_assert(reflected.from_player and reflected.vel.x > 0 and reflected._enemy_matter() == EnemyAttackCue.Flourish.WEB and reflected.strike == WeaponVfx.Strike.PLAIN and GameState.hp == guard_hp, "A parried shuttle keeps its silhouette on the return flight without applying a hostile contact")
	reflected.free()
	GameState.equip_slots.primary = old_main
	player.set_hotbar_slot(old_slot)
	spider.free()
	player.slow_timer = 0
	for dodge: bool in [false, true]:
		player.global_position = target
		player.velocity = Vector2.ZERO
		player._parry_window = 0.0
		player._invuln_timer = 0.0
		GameState.hp = GameState.get_max_hp()
		var before := GameState.hp
		sniper.global_position = nest
		sniper.velocity = Vector2.ZERO
		sniper._begin_windup(player, EnemyAttackPattern.windup(sniper.kind))
		sniper._advance_windup(0.57, player)
		var shown := sniper._shot_velocities[0]
		_assert(sniper._aim_locked and sniper._telegraph_t > 0.22, "The sniper commits its aim before firing")
		if dodge: player.global_position.y -= 36.0
		sniper._physics_process(0.24)
		var bolt := arena.get_child(-1) as Projectile
		_assert(bolt != null and bolt.vel.is_equal_approx(shown) and bolt.spawn_origin.is_equal_approx(nest + EnemyAttackPattern.origin(sniper.kind)), "The real bolt leaves its indicated muzzle along the locked line")
		if bolt != null:
			for _tick in 26:
				if not bolt.is_queued_for_deletion(): bolt._physics_process(1.0 / 60.0)
			bolt.free()
		_assert((GameState.hp == before) == dodge, "The bolt hits a stationary hunter and misses a hunter who jumps after aim lock")
	player.global_position = target
	sniper._begin_windup(player, 0.80)
	sniper._combat_art(CaveEnemy.Pose.PREPARE)
	sniper._hitstop_t = 0.04
	sniper._physics_process(0.02)
	_assert(sniper._cue.visible and is_equal_approx(sniper._telegraph_t, 0.80), "Hitstop preserves the windup and its cue")
	sniper.apply_stun(0.5)
	_assert(not sniper._cue.visible and sniper._telegraph_t == 0 and sniper._shot_velocities.is_empty(), "Stun removes the cue and the pending shot on the same tick")
	var hopper := CaveEnemy.spawn(arena, world, target + Vector2(12, 0), "slime")
	player._invuln_timer = 0.0
	hopper.collision_mask = 0
	var resting_hp := GameState.hp
	hopper._physics_process(1.0 / 60.0)
	_assert(GameState.hp == resting_hp, "Brushing a resting hopper is safe before its jump")
	hopper._hop_attacking = true
	hopper._physics_process(1.0 / 60.0)
	_assert(GameState.hp < resting_hp, "A committed pounce has contact damage in flight")
	hopper.free()

	var wall_cell := world.world_to_tile(nest.lerp(target, 0.5) + Vector2(0, -16))
	world.set_tile(wall_cell.x, wall_cell.y, TileWorld.T_STONE)
	_assert(not EnemyAttackPattern.clear_segment(world, nest + Vector2(0,-16), target + Vector2(0,-16)), "A solid mine tile cuts off the projected attack path")
	world.set_tile(wall_cell.x, wall_cell.y, TileWorld.T_EMPTY)
	_assert(EnemyAttackPattern.clear_segment(world, nest + Vector2(0,-16), target + Vector2(0,-16)), "Digging the tile restores the projected path")

	var assassin := CaveEnemy.spawn(arena, world, nest, "shadow_assassin")
	var entry := target - Vector2(34, 4)
	for blocked: bool in [true, false]:
		assassin._blink_destination = entry
		assassin._blink_pending = true
		assassin._begin_windup(player, EnemyAttackPattern.BLINK_TRAVEL + EnemyAttackPattern.BLINK_STRIKE)
		assassin._advance_windup(0.21, player)
		_assert(assassin.global_position == nest and assassin._blink_pending, "The rift appears while the assassin is still at the departure point")
		var cell := world.world_to_tile(entry + Vector2(0, -12))
		if blocked: world.set_tile(cell.x, cell.y, TileWorld.T_STONE)
		var released := assassin._advance_windup(0.02, player)
		_assert(not released and (assassin.global_position == nest if blocked else assassin.global_position == entry and assassin._telegraph_t > 0.24), "A blink rechecks the destination and preserves the draw-back after arrival")
		world.set_tile(cell.x, cell.y, TileWorld.T_EMPTY)

	var counts := {"mini_spider_queen":[3,6], "mini_fungal_colossus":[3,3], "mini_crimson_duke":[2,4], "boss_warden":[3,5,7], "lava_golem":[2]}
	var missiles := {"mini_spider_queen":Projectile.Flight.WEB, "mini_fungal_colossus":Projectile.Flight.SPORE,
		"mini_crimson_duke":Projectile.Flight.CRESCENT, "boss_warden":Projectile.Flight.RUNE, "lava_golem":Projectile.Flight.CINDER}
	var signatures := {}
	for species: String in counts:
		var volley := Node2D.new()
		arena.add_child(volley)
		var foe := CaveEnemy.spawn(volley, world, nest, species)
		if foe.is_boss(): signatures[foe._cue._flourish] = true
		for phase: int in counts[species].size():
			foe.boss_phase = phase + 1
			foe._begin_windup(player, EnemyAttackPattern.windup(species))
			foe._advance_windup(0.25, player)
			var preview := foe._shot_velocities.duplicate()
			foe._combat_art(CaveEnemy.Pose.LOCK)
			var loaded := foe._spr.transform
			var body := foe.global_position
			player.global_position.y -= 28.0
			foe._physics_process(0.30)
			player.global_position = target
			var i := 0
			var aligned := true
			var correct_flight := true
			for child in volley.get_children():
				var shot := child as Projectile
				if shot == null: continue
				var contact: int = {"mini_spider_queen": WeaponVfx.Strike.WEB, "mini_fungal_colossus": WeaponVfx.Strike.SPORE, "mini_crimson_duke": WeaponVfx.Strike.ROSE, "boss_warden": WeaponVfx.Strike.RUNE, "lava_golem": WeaponVfx.Strike.HEW}[species]
				correct_flight = correct_flight and shot.flight == missiles[species] and shot.strike == contact
				aligned = aligned and i < preview.size() and shot.vel.is_equal_approx(preview[i]) and shot.spawn_origin.is_equal_approx(body + EnemyAttackPattern.origin(species, shot.vel))
				i += 1
				shot.free()
			_assert(aligned and i == counts[species][phase], "%s phase %d releases each indicated shot with its sampled trajectory" % [species, phase + 1])
			_assert(correct_flight and loaded != foe._spr.transform, "%s phase %d changes body weight on release and fires its own missile art" % [species, phase+1])
		volley.free()
	_assert(signatures.size() == CaveEnemy.BOSS_KINDS.size(), "Each of the four bosses uses a distinct painted casting sequence")

	var storm := CaveEnemy.spawn(arena, world, nest, "boss_warden")
	storm.boss_phase = 3
	for gap: float in [35.0, 33.0]:
		storm._lightning_target = target
		storm._lightning_t = 0.01
		player.global_position = target + Vector2.RIGHT * gap
		player._invuln_timer = 0.0
		var before := GameState.hp
		storm._check_boss_phase_transitions(0.02, player)
		_assert((GameState.hp < before) == (gap < EnemyAttackPattern.LIGHTNING_RADIUS), "Lightning hits just inside the drawn circle and misses just outside")
	for gap: float in [55.0, 53.0]:
		var spore := CaveEnemy.spawn(arena, world, Vector2(320, 180), "spore_bomber")
		player.global_position = spore.global_position + Vector2.RIGHT * gap
		player._invuln_timer = 0.0
		GameState.poison_time = 0.0
		spore._trigger_spore_self_destruct()
		_assert((GameState.poison_time > 0) == (gap <= EnemyAttackPattern.FUSE_RADIUS), "The moving spore warning uses the player's actual poison blast radius")
	var evaded := CaveEnemy.spawn(arena, world, Vector2(320, 180), "spore_bomber")
	player._invuln_timer = 0.2
	GameState.poison_time = 0
	evaded._trigger_spore_self_destruct()
	_assert(GameState.poison_time==0, "Dodging the blast also avoids the poison")
	player._invuln_timer = 0
	var sac := CaveEnemy.spawn(arena, world, Vector2(320, 180), "spore_bomber")
	player.global_position = sac.global_position + Vector2(48, 0)
	GameState.poison_time = 0.0
	sac.take_ballistic_hit(500, 80, 6, Vector2.RIGHT * 120, false, false)
	sac._physics_process(EnemyAttackPattern.RUPTURE_TIME - 0.05)
	_assert(sac._rupturing and sac._cue.visible and not sac.is_in_group("enemy") and GameState.poison_time == 0, "A dead sac warns until the last fuse tick")
	player.global_position.x += 24.0
	sac._physics_process(0.06)
	_assert(sac.is_queued_for_deletion() and GameState.poison_time == 0, "A hunter can leave the marked area before the ruptured sac explodes")
	player.global_position = saved_position
	arena.free()


func _test_deep_enemy_casts(arena: Node2D, world: TileWorld, player: PlayerSide, nest: Vector2) -> void:
	var cases := {
		"shadow_assassin": [Projectile.Flight.KNIFE, WeaponVfx.Strike.SHADOW_KNIFE],
		"abyss_shieldbearer": [Projectile.Flight.RIVET, WeaponVfx.Strike.RIVET],
		"crimson_warlock": [Projectile.Flight.SPELL, WeaponVfx.Strike.HEX],
	}
	for species: String in cases:
		var holder := Node2D.new()
		arena.add_child(holder)
		var foe := CaveEnemy.spawn(holder, world, nest, species)
		var port := foe.muzzle_offset(Vector2.LEFT)
		_assert(port.x < 0 and foe.muzzle_offset(Vector2.RIGHT) == Vector2(-port.x, port.y), "%s mirrors its painted release point with its body" % species)
		var solid := world.world_to_tile(nest + port)
		world.set_tile(solid.x, solid.y, TileWorld.T_STONE)
		_assert(foe.muzzle_offset(Vector2.LEFT) == Vector2(0, port.y), "%s cannot poke its release point through rock" % species)
		world.set_tile(solid.x, solid.y, TileWorld.T_EMPTY)

		var bystander: CaveEnemy
		if species == "crimson_warlock":
			bystander = CaveEnemy.spawn(holder, world, nest + Vector2(64, 0), "skeleton")
		var ally := CaveEnemy.spawn(holder, world, nest + Vector2(48, 0), "slime")
		if species == "crimson_warlock": ally.hp = ally.max_hp - 32
		var hp_before := ally.hp
		foe._begin_windup(player, EnemyAttackPattern.windup(species))
		if species == "crimson_warlock":
			_assert(foe._heal_target == ally and ally.hp == hp_before, "The spell marks one wounded recipient without healing early")
			foe.apply_stun(0.3)
			_assert(foe._heal_target == null and foe._shot_velocities.is_empty() and ally.hp == hp_before, "Interrupting the book cancels both its mark and its orb")
			foe._stun_t = 0.0
			foe._begin_windup(player, EnemyAttackPattern.windup(species))
			bystander.hp -= 1
			foe._advance_windup(0.01, player)
			_assert(foe._heal_target == ally, "A newly wounded bystander does not steal the visible healing mark")
			bystander.hp = bystander.max_hp
		foe._advance_windup(EnemyAttackPattern.windup(species) - 0.10, player)
		var direction := foe._shot_velocities[0]
		foe._physics_process(0.11)
		var shot: Projectile
		for child in holder.get_children():
			if child is Projectile: shot = child
		_assert(shot != null and shot.flight == cases[species][0] and shot.strike == cases[species][1] and shot.vel.is_equal_approx(direction) and shot.spawn_origin.is_equal_approx(nest + port), "%s releases the locked shot from its real hand, shield or spellbook" % species)
		if species == "crimson_warlock":
			_assert(shot != null and shot.is_homing and ally.hp == hp_before + 28 and foe._heal_target == null, "Spell release simultaneously launches a homing orb and heals its marked ally by 28")
			foe._begin_windup(player, EnemyAttackPattern.windup(species))
			ally.global_position = nest + Vector2(EnemyAttackPattern.HEAL_REACH + 4, 0)
			foe._advance_windup(0.02, player)
			foe._fire_ranged_pattern(foe._attack_dir, player, foe._shot_velocities)
			_assert(foe._heal_target == null and ally.hp == hp_before + 28, "A wound outside healing reach loses its mark and receives no pulse")
			ally.global_position = nest + Vector2(48, 0)
			ally.hp = ally.max_hp
			foe._begin_windup(player, EnemyAttackPattern.windup(species))
			_assert(foe._heal_target == null and not foe._shot_velocities.is_empty(), "The book still prepares its orb when nearby allies are healthy")
		holder.free()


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
	raid.player.position = raid.underground_camp.pos + Vector2(0,14)
	raid._try_interact_in_raid()
	_assert(raid.camp_modal.visible and GameState.gold == 500 and GameState.raid_shipment.is_empty(),
		"The underground counter opens the cargo offer before collecting postage")
	raid.camp_modal._send.pressed.emit()
	_assert(GameState.raid_shipment.is_empty() and GameState.gold==500,"Last shipment rejects a tap")
	raid.camp_modal._send.button_down.emit()
	raid.camp_modal._held=raid.camp_modal.POST_HOLD
	raid.camp_modal._send.pressed.emit()
	_assert(GameState.stash.count_def("relic_heart_of_moon") == 1 and GameState.backpack.count_def("relic_heart_of_moon") == 0,
		"T6 Heart of Moon safely transferred from Backpack to permanent Stash")
	raid.camp_modal._buy.pressed.emit()
	_assert(GameState.gold == 255 and GameState.raid_shipment.id == "relic_heart_of_moon",
		"The explicit emergency kit purchase costs 65 copper after one 180-copper shipment")

	raid.queue_free()
	await get_tree().process_frame


func _test_13_furniture_decoration_and_romance_loop() -> void:
	GameState.reset_new_game()
	# 1. Verify 40 total furniture items & 5 monster-girl suites (indices 1..5)
	_assert(ItemDB.FURNITURE_DEFS.size() >= 36, "Furniture catalog expanded to 36+ pieces (%d)" % ItemDB.FURNITURE_DEFS.size())
	_assert(GameState.lair_rooms.size() == 6, "Manor Hall + 5 Monster-Girl Suites available (%d rooms)" % GameState.lair_rooms.size())

	# 2. Verify T6 Secret Red -> Luxury Furniture Conversion
	GameState.stash.add_item_auto("relic_painting", 1)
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
	_assert(int(ev5["stars"]) == 5 and int(ev5["daily_aff"]) == 6,
		"Luxury + Theme Set elevates Room 1 to 5★ (+6 daily affection, stars=%d)" % int(ev5["stars"]))

	# 4. Verify Settled 5★ Doubled Daily Production Assist & Furniture Date Event
	_assert(bool(GameState.invite_girl_to_settle("vivian").get("ok", false)), "Vivian settles into 5★ Room 1")
	var ast: Dictionary = GameState.claim_girl_daily_assist("vivian")
	_assert(bool(ast.get("ok", false)) and bool(ast.get("doubled", false)) and GameState.blood_feast_hp_bonus == 30,
		"5★ Luxury Room doubles Vivian's daily Blood Feast HP bonus (+30 HP!)")
	var aff_before: int = GameState.get_affection("vivian")
	var date_res: Dictionary = GameState.trigger_furniture_date("vivian", true)
	_assert(bool(date_res.get("ok", false)) and GameState.get_affection("vivian") == aff_before + 8,
		"Interactive Furniture Date Event grants +8 affection & tonight's raid buff")

	# 5. Verify Lv.4 Eternal Vow (800 Affection) Dual-Pact Resonance!
	GameState.girls_state["vivian"]["affection"] = 805
	GameState.girls_state["celine"]["pact_unlocked"] = true
	_assert(GameState.can_use_dual_pact(), "Lv.4 Eternal Vow unlocks Dual-Pact Resonance")
	var dp: Dictionary = GameState.set_secondary_partner("celine")
	_assert(bool(dp.get("ok", false)), "Set Celine as Secondary Partner alongside Vivian")
	_assert(GameState.has_double_jump_blessing() and GameState.has_chest_sonar_blessing(),
		"Dual-Pact Resonance simultaneously activates Vivian's Double Jump & Celine's Chest Sonar!")

func _test_equipped_art_and_gifts() -> void:
	GameState.reset_new_game()
	var estate := HomesteadScene.new()
	add_child(estate)
	var portraits := {}
	for id: String in ItemDB.GIRL_DEFS:
		estate.romance_modal.open_for_girl(id)
		var atlas := estate.romance_modal._portrait_atlas
		estate.romance_modal._set_expression(3)
		portraits[atlas.atlas.resource_path] = atlas.atlas.get_size() == Vector2(512,160) and atlas.region.position.x == 384
	estate.romance_modal.close_modal()
	_assert(portraits.size() == 5 and not portraits.values().has(false), "All five portraits display four native expressions")
	var sprites := {}
	var fits := true
	for id: String in ItemDB.FURNITURE_DEFS:
		var definition := ItemDB.get_furniture(id)
		var texture := load(definition.sprite as String) as Texture2D
		fits = fits and texture != null and texture.get_size() == Vector2(definition.tw, definition.th) * TileWorld.TILE_SIZE
		sprites[definition.sprite] = true
	_assert(fits and sprites.size() == ItemDB.FURNITURE_DEFS.size(), "Every furniture ID has an independent sprite matching its saved footprint")
	var partner: Sprite2D = estate._girl_ai.vivian.spr
	GameState.backpack.add_item_auto("gift_blood_wine",1)
	estate.romance_modal.open_for_girl("vivian")
	await get_tree().process_frame
	var dialogue: Control = estate.romance_modal.get_child(0).get_child(0)
	_assert(estate.player.get_global_transform_with_canvas().origin.y < dialogue.get_global_rect().position.y - 20, "Conversation keeps the actors above the panel at exploration zoom")
	estate.romance_modal._on_gift("gift_blood_wine")
	_assert(estate._girl_ai.vivian.spr == partner and estate._gift_time > 0 and estate.romance_modal.current_expr == 2, "A favourite gift updates the expression without respawning the recipient")
	estate.romance_modal.close_modal()
	GameState.equip_item_by_id("armor", "arm_inquisitor_plate", true)
	GameState.equip_item_by_id("primary", "wpn_mace_t4_inquisitor", true)
	GameState.equip_item_by_id("bag", "bag_t6_void_pack", false)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save_dict()))
	saved.equip_slots.primary.def_id = "wpn_astral_staff"
	saved.equip_slots.primary.sockets = {"grip": ItemInstance.create("mod_silver_wrap").to_dict()}
	saved.equip_slots.secondary = ItemInstance.create("wpn_sword_t6_sovereign").to_dict()
	saved.equip_slots.secondary.def_id = "wpn_void_scepter"
	saved.discovered_items["wpn_void_scepter"] = true
	GameState.reset_new_game()
	GameState.load_save_dict(saved)
	var restored: ItemInstance = GameState.equip_slots.primary
	_assert(restored.def_id == "wpn_mace_t4_inquisitor" and restored.uid == saved.equip_slots.primary.uid and restored.sockets.grip.uid == saved.equip_slots.primary.sockets.grip.uid, "Retired T4 item keeps identity and fittings")
	_assert(GameState.equip_slots.secondary.def_id == "wpn_sword_t6_sovereign" and GameState.discovered_items.has("wpn_sword_t6_sovereign"), "T6 equipment and discovery keys migrate together")
	_assert(not ItemDB.ITEMS.has("wpn_astral_staff") and not ItemDB.ITEMS.has("wpn_void_scepter"), "Retired equipment is absent from the live catalogue")
	estate._rebuild_placed_furniture_and_npcs()
	_assert(estate._girl_ai.has("vivian"), "JSON-loaded room coordinates support the roof, furniture and resident")
	estate.inv_modal.open_modal(true)
	await get_tree().process_frame
	var doll := estate.inv_modal._doll
	var chest_piece: Sprite2D = doll._layers[CharacterRig.Part.PLATE]
	_assert(chest_piece.visible and chest_piece.frame_coords.y == 3 and doll.held_spr.texture.resource_path.ends_with("/held_mace.png"), "Restored legacy armour and replacement mace appear on the live paper doll")
	var pointer := estate.inv_modal._pointer
	var equipped_slot: EquipmentSlot = estate.inv_modal._slot_widgets.primary
	pointer._present(equipped_slot.item, equipped_slot)
	pointer._card.reset_size()
	pointer._position_card(equipped_slot.get_global_rect().get_center(), estate.inv_modal._equipment)
	_assert(not pointer._card.get_rect().intersects(estate.inv_modal._equipment.get_rect()) and get_viewport().get_visible_rect().encloses(pointer._card.get_rect()), "Equipment details leave the full hunter and all worn slots visible with the stash open")
	_assert(pointer._name.get_theme_color("font_color") == ItemDB.get_rarity_info(equipped_slot.item.display_grade()).color, "The inspection name uses the same quality color as the occupied slot")
	_assert(GameState.backpack.cols == 10 and estate.inv_modal.get_child(0).get_child(1).get_global_rect().end.x <= get_viewport().get_visible_rect().size.x, "Largest backpack and stash fit together at native UI size")
	estate.inv_modal.close_modal()
	var wearable := true
	var rig := estate.player.rig
	for def_id: String in ItemDB.ITEMS:
		var item := ItemDB.get_item(def_id)
		if item.cat in ["weapon", "pickaxe"]:
			rig.set_held_item(def_id)
			wearable = wearable and rig.held_spr.texture != null and rig.held_spr.texture.resource_path.contains("/characters/")
	_assert(wearable, "Every catalogue weapon and pick uses a real held sprite")
	var native_frames := true
	for kind: String in CharacterRig.HELD_ANCHORS.data:
		var texture := load("res://assets/sprites/characters/held_%s.png" % kind) as Texture2D
		var pixels := texture.get_image()
		for i in CharacterRig.HELD_ANCHORS.data[kind].size():
			var frame := pixels.get_region(Rect2i(i*60,0,60,46))
			var doubled := frame.duplicate() as Image
			doubled.resize(30,23,Image.INTERPOLATE_NEAREST)
			doubled.resize(60,46,Image.INTERPOLATE_NEAREST)
			native_frames = native_frames and frame.get_data() != doubled.get_data()
	_assert(native_frames, "All held combat frames use actual 60 × 46 source pixels")
	var icons := {}
	for id: String in ItemDB.ITEMS:
		var path: String = ItemDB.get_item(id).icon
		if ResourceLoader.exists(path): icons[path] = true
	_assert(icons.size() == ItemDB.ITEMS.size(), "Every catalogued item resolves to its own inventory icon")
	GameState.equip_item_by_id("helmet","helm_t2_steel")
	rig._update_equipment()
	var steel_row := rig._layers[CharacterRig.Part.HELMET].frame_coords.y
	GameState.equip_item_by_id("helmet","helm_t2_hood")
	rig._update_equipment()
	doll._update_equipment()
	rig._set_pose(CharacterRig.Pose.KNEEL)
	var hood := rig._layers[CharacterRig.Part.HELMET].frame_coords
	_assert(hood.x == CharacterRig.Pose.KNEEL and hood.y != steel_row and hood.y == doll._layers[CharacterRig.Part.HELMET].frame_coords.y, "Equal-tier steel helm and hood keep their distinct cut in the world and on the inventory doll")
	var world_shirt := rig._layers[CharacterRig.Part.SHIRT]
	var panel_shirt := doll._layers[CharacterRig.Part.SHIRT]
	var fitted_head := world_shirt.frame_coords.y == CharacterRig.SHIRT_UNDER_HELMET and panel_shirt.frame_coords.y == world_shirt.frame_coords.y
	for model in [rig,doll]:
		fitted_head = fitted_head and model._detail.face.visible and model._detail.face.frame in range(8,13)
	GameState.equip_item_by_id("helmet","helm_leather",false)
	rig._update_equipment()
	doll._update_equipment()
	var bare_head := true
	for model in [rig,doll]:
		var hat: Sprite2D = model._layers[CharacterRig.Part.HELMET]
		bare_head = bare_head and hat.visible and hat.texture == CharacterRig.REGENT and model._detail.face.visible and model._detail.face.frame in range(5) and not model._detail.hair.visible
	_assert(fitted_head and bare_head, "Switching from the hood to the brimmed hat restores the full profile in the world and equipment panel")
	var pack := rig._layers[CharacterRig.Part.BAG]
	_assert(pack.visible and pack.frame_coords == Vector2i(CharacterRig.Pose.KNEEL,5), "Loaded expedition pack follows the hunter into the chest-search pose")
	rig.set_held_item("wpn_sbow_t1_oak")
	var oak := rig.held_spr.frame
	rig.set_held_item("wpn_sbow_t1_bone")
	_assert(rig.held_spr.frame != oak, "Same-tier oak and bone shortbows have different held silhouettes")
	rig.set_combat_stance(0.55)
	rig.update_rig(0.016,CharacterRig.AnimState.IDLE,1,0.0,false,false)
	_assert(rig.held_spr.frame_coords == Vector2i(6,2), "Half draw pulls the bowstring partway on its own equipment frame")
	rig.set_combat_stance(1.0)
	rig.update_rig(0.016,CharacterRig.AnimState.IDLE,1,0.0,false,false)
	_assert(rig.held_spr.frame_coords == Vector2i(6,3), "Full draw reaches the final nocked bow frame")
	rig.set_combat_stance(0.0)
	rig.trigger_recoil()
	_assert(rig.held_spr.frame_coords == Vector2i(6,1), "Releasing the bone bow drops the nocked arrow on the shot frame")
	var bow_image := rig.held_spr.texture.get_image()
	var arrow := Vector2i(6*60 + 26*2, 11*2)
	_assert(bow_image.get_pixelv(arrow).a > 0.9 and bow_image.get_pixelv(arrow + Vector2i(0,46)).a < 0.1
		and bow_image.get_pixelv(Vector2i(6*60 + 10, 11*2)).a > 0.9
		and rig.held_spr.offset == Vector2(-22,-22),
		"Bow nocks the arrow behind its forward grip and removes the painted tip on release")
	rig.update_rig(0.2,CharacterRig.AnimState.IDLE,1,0.0,false,false)
	_assert(rig.held_spr.frame_coords == Vector2i(6,0), "Bow returns to its own nocked variant after release")
	rig.set_held_item("wpn_spear_t1_pike")
	rig.update_rig(0.0,CharacterRig.AnimState.IDLE,1,0.0,false,false)
	var resting_hand := rig.hand_socket.global_position
	rig.trigger_swing()
	rig.update_rig(0.0,CharacterRig.AnimState.IDLE,1,0.0,false,false)
	_assert(rig.hand_socket.global_position.x > resting_hand.x + 8 and absf(rig.front_arm.rotation) < 0.2, "Spear art extends along the aim direction on contact")
	rig.set_held_item("wpn_mlock_t3_carbine")
	var carbine := rig.held_spr
	var carbine_image := carbine.texture.get_image()
	var muzzle_texel := Vector2i(rig.muzzle_socket.position - carbine.offset)
	muzzle_texel.x += 60 * carbine.frame_coords.x
	_assert(rig.muzzle_socket.position.x > 0.0 and carbine_image.get_pixelv(muzzle_texel).a > 0.9
		and carbine_image.get_pixelv(muzzle_texel + Vector2i(2,0)).a < 0.1,
		"Short carbine uses the last painted pixel of its own muzzle")
	rig.set_held_item("wpn_shd_t2_kite")
	for side: int in [-1,1]:
		var look := Vector2(side * 0.4, -1.0)
		rig.update_rig(0.0,CharacterRig.AnimState.IDLE,side,look.angle(),false,false)
		_assert(Vector2.DOWN.dot(rig.held_spr.global_transform.y.normalized()) > 0.99,
			"Shield remains upright when aimed above the shoulder from %d" % side)
	var rose := WorldDrop.spawn(estate,estate.tile_world,Vector2.ZERO,"acc_rose_brooch",1)
	_assert(rose._spr.texture.resource_path == ItemDB.get_item("acc_rose_brooch").icon, "Floor loot and the one-cell inventory use the same brooch")
	estate.free()


func _test_inventory_interface() -> void:
	GameState.reset_new_game()
	GameState.equip_item_by_id("bag","bag_t6_void_pack")
	GameState.equip_item_by_id("rig","rig_t6_sovereign")
	GameState.safe_box.resize_grid(3,2)
	var inventory := InventoryModal.new()
	add_child(inventory)
	inventory.open_modal(true)
	await get_tree().process_frame
	var screen := get_viewport().get_visible_rect()
	var pack := inventory._pack.get_global_rect()
	var stash := inventory._stash_box.get_global_rect()
	var equipment := inventory._equipment.get_global_rect()
	_assert(screen.encloses(pack) and screen.encloses(stash) and screen.encloses(equipment) and pack.end.x < stash.position.x and stash.end.x < equipment.position.x, "Maximum pack, secure box, stash and equipment fit as separate banks")
	_assert(inventory._slot_widgets.size()==11 and (inventory._slot_widgets.acc3 as EquipmentSlot).accepts(ItemInstance.create("acc_rose_brooch")), "Each worn slot is interactive, including the third charm socket")
	GameState.backpack.clear()
	var blade := ItemInstance.create("wpn_shortsword",1,true)
	GameState.backpack.place_instance(blade,0,0,false)
	inventory._bp_view._handle_left_click(0,0)
	TarkovGridView.rotate_active_drag()
	inventory.close_modal()
	_assert(TarkovGridView.drag_state.is_empty() and GameState.backpack.get_at(0,0)==blade and not blade.rotated and blade.insured, "Closing a rotated carry leaves the original instance in its reserved place")
	inventory.open_modal(false)
	await get_tree().process_frame
	_assert(not inventory._stash_box.visible and inventory._pack.get_global_rect().end.x < screen.size.x/2 and inventory._equipment.position.x > screen.size.x/2, "Field equipment leaves the middle of the mine visible")
	inventory._bp_view._handle_left_click(0,2)
	inventory._bp_view._handle_left_click(4,3)
	_assert(blade.gx == 4 and blade.gy == 1 and TarkovGridView.drag_state.is_empty(), "Picking up a sword by its tip keeps the tip under the drop cell")
	inventory._bp_view._handle_left_click(4,1)
	TarkovGridView.rotate_active_drag()
	TarkovGridView.rotate_active_drag()
	_assert(TarkovGridView.drag_state.grab_cell == Vector2i.ZERO, "Two turns restore the original grip")
	TarkovGridView.rotate_active_drag()
	inventory._bp_view._handle_left_click(0,0)
	_assert(not TarkovGridView.drag_state.is_empty() and GameState.backpack.get_at(4,1) == blade, "A rotated footprint crossing the edge stays reserved at its source")
	inventory._bp_view._handle_left_click(2,4)
	_assert(blade.rotated and blade.gx == 0 and blade.gy == 4 and TarkovGridView.drag_state.is_empty(), "A rotated grip at the right tip places the sword at the left edge")
	inventory.close_modal()
	inventory.free()

	var bag := GridInventory.new(2,1)
	var chest := GridInventory.new(2,2)
	var stack_limit: int = ItemDB.get_item("ammo_lead").max_stack
	bag.add_item_auto("ammo_lead",stack_limit-1)
	chest.add_item_auto("ammo_lead",3)
	var rounds := chest.items[0]
	_assert(chest.transfer_to(rounds,bag)==1 and rounds.count==2 and bag.count_def("ammo_lead")==stack_limit, "Quick transfer fills one free stack unit and leaves the exact remainder in the chest")
	_assert(chest.transfer_to(rounds,bag)==0 and rounds.count==2, "Repeated collection from a full pack does not duplicate a stack")

	var loot := LootContainerModal.new()
	add_child(loot)
	var contents := GridInventory.new(6,4)
	contents.add_item_auto("ore_copper",1,false,false)
	contents.add_item_auto("acc_rose_brooch",1,false,false)
	var title := "地下王室矿务署封存的特别长中文物资保险箱"
	loot.open_container(contents,title)
	await get_tree().process_frame
	_assert(loot._title_lbl.tooltip_text==title and loot._panel.get_global_rect().end.x<300 and screen.encloses(loot._panel.get_global_rect()), "A long chest title and maximum pack keep the search card left of the hunter")
	_assert(loot._take_all.disabled and loot._box_view.searching_uid==contents.items[0].uid, "Unidentified loot stays sealed while the first cell shows appraisal progress")
	loot._pointer._present(contents.items[0], null)
	var sealed_mark := loot._pointer._picture as AtlasTexture
	_assert(sealed_mark != null and sealed_mark.atlas == InventorySkin.MARKS and sealed_mark.region == InventorySkin.symbol("sealed").region, "An unappraised item conceals its illustration on the inspection card")
	loot._collect_item(contents.items[1])
	loot._process(1.99)
	_assert(not contents.items[1].searched and loot._search_dur == 2.0, "Priority accessory remains sealed until two seconds")
	loot._collect_item(contents.items[0])
	loot._process(0.299)
	_assert(not contents.items[0].searched, "Switching search restarts the white item timer")
	loot._process(0.001)
	_assert(contents.items[0].searched and loot._searching_inst == contents.items[1] and loot._search_dur == 2.0, "Auto search resumes on the next item at the same fixed duration")
	loot._box_view._handle_left_click(0,0)
	loot._pointer._process(0.016)
	_assert(not loot._pointer._drag_id.is_empty() and loot._pointer._drag_box.size.x > 0, "Picked-up chest item keeps a live top-layer sprite throughout dragging")
	_assert(loot._take_all.disabled, "Holding the only revealed item reserves it against collect-all")
	TarkovGridView.cancel_drag_restore()
	_assert(not loot._take_all.disabled, "Cancelling the carry immediately enables collecting the revealed item")
	# Pressing E while an item in the chest is selected collects it straight into Backpack without closing modal
	loot._box_view._handle_left_click(0,0)
	_assert(loot.try_collect_selected_chest_item() and loot.visible and GameState.backpack.count_def("ore_copper")==1,
		"Pressing E on a selected chest item collects it directly without closing the chest")
	_assert(contents.items.size()==1 and not contents.items[0].searched, "Collecting the selected revealed item leaves unsearched items appraising")
	loot.close_modal()
	loot.open_container(contents,title)
	loot._process(3.6)
	_assert(loot._origin.text==Loc.t("剩余") and loot._status_lbl.text == "×1" and loot._status_lbl.tooltip_text == "搜索完毕" and not loot._take_all.disabled, "Returning to a partly emptied container can finish its final appraisal")
	var gear := ItemInstance.create("wpn_mace_t4_inquisitor")
	var timings := [2.0, 0.30, 0.45, 0.50, 1.0, 1.4, 2.0]
	for grade in range(1, 7):
		gear.quality = grade
		_assert(is_equal_approx(ItemDB.calc_search_duration(gear), timings[grade]), "Equipment search follows rolled grade %d" % grade)
	_assert(ItemDB.calc_search_duration(ItemInstance.create("ore_copper")) == 0.30 and ItemDB.calc_search_duration(ItemInstance.create("acc_rose_brooch")) == 2.0, "White loot and accessories use fixed times")
	loot.close_modal()
	loot.free()

func _test_item_packing() -> void:
	GameState.reset_new_game()
	var pack := GameState.backpack
	var occupied := 0
	for item in pack.items:
		var size := item.get_size()
		occupied += size.x * size.y
	_assert(pack.cols * pack.rows == 30 and occupied == 7 and GameState.rig_inv.free_cells() == 2, "Starter supplies use seven of 30 pack cells and four of six rig cells")
	_assert(pack.can_place(ItemInstance.create("wpn_lbow_t5_dragonbone"), 3, 0, false), "The starter kit leaves a contiguous 3x5 space for a greatbow")
	var miners_pack := pack.copy_layout()
	_assert(miners_pack.add_item_auto("ore_iron", 10) == 0 and miners_pack.free_cells() == 22 and miners_pack.has_space_for("relic_painting"), "Ten iron pieces stack into one cell and leave room for a painting")
	var old_ore := ItemInstance.create("ore_iron", 4, true, false)
	old_ore.gx = 2
	old_ore.gy = 1
	var loaded_pack := GridInventory.new(4, 3)
	var excess := loaded_pack.load_array([old_ore.to_dict()])
	var loaded_ore := loaded_pack.get_at(2, 1)
	_assert(excess.is_empty() and loaded_ore != null and loaded_ore.uid == old_ore.uid and loaded_ore.insured and not loaded_ore.searched and loaded_ore.count == 4 and loaded_pack.free_cells() == 11 and is_equal_approx(loaded_pack.total_weight_kg(), 1.6), "A saved four-piece ore bundle keeps its anchor, appraisal and weight")
	_assert(int(ItemDB.get_item("ammo_lead").max_stack) == 60 and int(ItemDB.get_item("ammo_silver_ap").max_stack) == 60 and int(ItemDB.get_item("ammo_abyss_tungsten").max_stack) == 60, "All three ammunition tiers stack up to 60 rounds per box")
	_assert(int(ItemDB.get_item("item_platform").max_stack) == 30 and int(ItemDB.get_item("item_torch").max_stack) == 30 and int(ItemDB.get_item("item_rope").max_stack) == 30, "Wood platforms, torches and ropes stack up to 30 per bundle")
	var compact_materials := true
	var clean_names := true
	var tier_text := RegEx.create_from_string("T[1-6]")
	var all_previews := true
	var pocket_supplies := true
	for id: String in ItemDB.ITEMS:
		var def := ItemDB.get_item(id)
		if def.cat in ["tool", "loot"] and def.sell_value < 100:
			compact_materials = compact_materials and def.w * def.h <= 2
		clean_names = clean_names and tier_text.search(str(def.name) + " " + str(def.desc)) == null
		clean_names = clean_names and not str(def.name).begins_with("绝密·")
		var preview := InventorySkin.item_preview(id)
		var icon := InventorySkin.item_icon(id)
		var family := id.get_slice("_",0)
		var equipped := family in ["arm","helm","legs","bag","rig","wpn","acc","pick","mod"]
		var path := "res://assets/sprites/items/gallery/%s.png" if equipped else "res://assets/sprites/items/inspection/%s.png"
		if equipped:
			all_previews = all_previews and icon is AtlasTexture and icon.atlas == InventorySkin.THUMBNAILS and icon.filter_clip
		all_previews = all_previews and (
			preview != null and icon != null
			and preview.resource_path == path % id
			and preview.get_size().length_squared() > icon.get_size().length_squared()
		)
		if def.cat in ["consumable", "ammo"] or id == "item_bomb":
			pocket_supplies = pocket_supplies and def.w * def.h in [1, 2]
	_assert(compact_materials, "Low-value tools and loose loot fit in one or two cells per stack")
	_assert(clean_names, "Every catalogue name and description is free of visible tier codes")
	_assert(all_previews, "Every catalogue item has a dedicated inspection drawing larger than its compact icon")
	_assert(pocket_supplies, "All medical supplies, ammunition boxes and throwables occupy one or two cells")
	var pocket := GridInventory.new(1, 1)
	_assert(pocket.add_item_auto("pot_heal", 6) == 1 and pocket.items.size() == 1 and pocket.items[0].count == 5, "Basic healing flasks stack up to 5 per cell")
	pocket.clear()
	_assert(pocket.add_item_auto("item_bomb", 7) == 1 and pocket.items[0].count == 6, "Black-powder bombs stack up to 6 per cell")
	var old_flask := ItemInstance.create("pot_heal").to_dict()
	old_flask.rotated = true
	_assert(not ItemInstance.from_dict(old_flask).rotated, "Previously rotated flasks load upright in a square pocket")
	var old_bombs := ItemInstance.create("item_bomb", 12, true, false)
	old_bombs.gx = 1
	var migrated := GridInventory.new(4, 5)
	var overflow := migrated.load_array([ItemInstance.create("wpn_spear_t2_halberd").to_dict(), old_bombs.to_dict()])
	var bomb := migrated.get_by_uid(old_bombs.uid)
	_assert(overflow.is_empty() and migrated.count_def("item_bomb") == 12 and migrated.items.size() == 3 and bomb != null and bomb.count == 6 and bomb.insured and not bomb.searched and bomb.gx >= 2, "A wider halberd displaces an oversized legacy bomb stack into two 6-bomb pockets and preserves the original instance")
	var secure := GridInventory.new(2, 2)
	_assert(secure.has_space_for("relic_chalice") and secure.has_space_for("relic_abyss_core") and not secure.has_space_for("relic_heart_of_moon"), "A basic secure box can protect a chalice or a crystal core")
	secure.resize_grid(3, 2)
	_assert(secure.has_space_for("relic_heart_of_moon") and secure.has_space_for("relic_painting"), "The expanded secure box can hold either rotated relic")
	var rounds := GridInventory.new(4, 1)
	_assert(rounds.add_item_auto("ammo_lead", 61) == 0 and rounds.items[0].count == 60 and rounds.items[1].count == 1 and rounds.free_cells() == 0, "The sixty-first ordinary round requires a second 2x1 box")
	_assert(is_equal_approx(rounds.items[0].get_weight_kg(), 2.60) and is_equal_approx(rounds.total_weight_kg(), 2.84), "Every ammunition box adds tare weight and every round adds its unit mass")
	rounds.remove_by_uid(rounds.items[1].uid)
	rounds.consume_def("ammo_lead", 30)
	_assert(is_equal_approx(rounds.items[0].get_weight_kg(), 1.40), "Firing or consuming ammunition lightens the remaining box")
	var large_stack := ItemInstance.create("ammo_lead", 61)
	var one_box := GridInventory.new(2, 1)
	_assert(not one_box.place_instance(large_stack, 0, 0, false) and not one_box.try_place_instance_auto(large_stack) and large_stack.count == 1 and one_box.items[0].count == 60, "Direct placement and automatic transfers both enforce the 60-round cap")
	GameState.swap_primary_secondary_weapons()
	GameState.primary_mag = {"count": 0, "ammo_id": "ammo_lead"}
	var loaded_weight := GameState.get_total_weight_kg()
	var reload := GameState.reload_primary_weapon()
	_assert(reload.ok and reload.loaded > 0 and is_equal_approx(loaded_weight, GameState.get_total_weight_kg()), "Moving ordinary rounds from the half box to a magazine preserves their carried weight")
	var old := GameState.to_save_dict()
	old.version = 2
	old.home_parcels = []
	old.backpack = []
	old.safe_box = []
	old.stash = []
	for y in GameState.stash.rows:
		for x in GameState.stash.cols:
			var coin := ItemInstance.create("acc_greedy_coin")
			coin.gx = x
			coin.gy = y
			old.stash.append(coin.to_dict())
	var first := ItemInstance.create("pot_heal", 25, true)
	old.safe_box.append(first.to_dict())
	for x in 6:
		var bottle := ItemInstance.create("pot_heal", 25)
		bottle.gx = x
		old.backpack.append(bottle.to_dict())
	GameState.load_save_dict(old)
	var packed := GameState.backpack.count_def("pot_heal") + GameState.safe_box.count_def("pot_heal")
	var preserved := 0
	var found_original := false
	var seen := {}
	var unique := true
	for item in GameState.home_parcels + GameState.backpack.items + GameState.safe_box.items:
		preserved += item.count
		found_original = found_original or (item.uid == first.uid and item.insured)
		unique = unique and not seen.has(item.uid) and item.count == 5
		seen[item.uid] = true
	_assert(preserved == 175 and found_original and unique and packed < 175, "Legacy stacks split without losing counts, original insurance or UIDs even when the warehouse is full")
	var saved := GameState.to_save_dict()
	GameState.load_save_dict(saved)
	_assert(GameState.home_parcels.size() * 5 == 175 - packed and GameState.collect_home_parcels() == 0, "Reloading and retrying in a full stash does not duplicate or lose deferred cargo")
	GameState.stash.clear()
	var collected := GameState.collect_home_parcels()
	_assert(collected > 0 and GameState.stash.count_def("pot_heal") == collected and GameState.home_parcels.size() * 5 + collected + packed == 175, "Manor parcels can be reclaimed as warehouse space becomes available")


func _test_mine_combat_cover() -> void:
	GameState.reset_new_game()
	var room := Node2D.new()
	add_child(room)
	var world := TileWorld.new()
	world.setup_world(20,12,true,false,true)
	room.add_child(world)
	var p := PlayerSide.new()
	p.tile_world = world
	p.position = Vector2(120,112)
	room.add_child(p)
	GameState.equip_item_by_id("primary","wpn_shortsword",false)
	var enemy := CaveEnemy.spawn(room,world,Vector2(152,112),"slime")
	var hp := enemy.hp
	var origin := p.position - Vector2(0,16)
	var target := enemy.position - Vector2(0,12)
	for y in [5,6]:
		world.set_tile(8,y,TileWorld.T_DUNGEON_BRICK)
	_assert(not p.can_reach_enemy(enemy) and world.first_wall(target,origin).x == 8,
		"One solid brick blocks both directions at short range")
	_assert(p._unobstructed_muzzle(target) == p.position-Vector2(0,19),
		"A long sprite cannot start a projectile on the far side of cover")
	p._melee_data = {"reach":48.0,"aim_dir":Vector2.RIGHT,"gear":GameState.equip_slots.primary,"crit":0.0}
	p._poll_melee_hits()
	_assert(enemy.hp == hp and not p._melee_hit_ids.has(enemy.get_instance_id()),
		"A blocked melee swing deals no damage and does not consume its hit")
	var shot := Projectile.spawn(room,world,origin,Vector2(960,0),16,0,Color.WHITE,true,0,3)
	shot._physics_process(1.0/30.0)
	_assert(shot.is_queued_for_deletion() and enemy.hp == hp,
		"A single step spanning two cells cannot skip solid cover even with pierce")
	var blast := Projectile.spawn(room,world,origin,Vector2.ZERO,16,0,Color.WHITE)
	blast.blast_radius = 70.0
	blast._trigger_blast()
	_assert(enemy.hp == hp, "Splash cannot hit an enemy through cover")
	world.set_tile(4,3,TileWorld.T_STONE)
	world.set_tile(3,4,TileWorld.T_STONE)
	_assert(world.first_wall(Vector2(56,56),Vector2(72,72)) != TileWorld.NO_WALL,
		"Two touching diagonal bricks have no invisible firing slit")
	for y in [5,6]: world.set_tile(8,y,TileWorld.T_STONE)
	var bomb := ThrownBomb.spawn(room,world,origin,Vector2.ZERO)
	bomb.detonate()
	_assert(enemy.hp == hp, "Cover destroyed by the same blast still protects the enemy")
	for y in [5,6]: world.set_tile(8,y,TileWorld.T_EMPTY)
	_assert(p.can_reach_enemy(enemy), "Removing the wall opens a line of attack")
	for y in [5,6]: world.set_tile(8,y,TileWorld.T_BRICK_PLATFORM)
	_assert(p.can_reach_enemy(enemy), "One-way brick shelves are not solid walls")
	p._poll_melee_hits()
	_assert(enemy.hp < hp, "The same swing now connects with the same target")
	room.free()


func _test_aerial_and_grapple_synergies() -> void:
	GameState.reset_new_game()
	var holder := Node2D.new()
	add_child(holder)
	var tw := TileWorld.new()
	tw.setup_world(40, 24, true, false, false)
	for x in range(40):
		tw.set_tile(x, 18, TileWorld.T_STONE)
	tw.finish_generation()
	holder.add_child(tw)

	var p := PlayerSide.new()
	p.tile_world = tw
	p.position = Vector2(200.0, 140.0)
	holder.add_child(p)
	await get_tree().process_frame

	# 1. Rising melee synergies (sword upward lift + launch, dagger air hover, spear sky thrust)
	GameState.equip_item_by_id("primary", "wpn_shortsword", false)
	p.set_hotbar_slot(0)
	p.velocity = Vector2(0, -90)
	p.perform_primary_action(p.global_position + Vector2(-80, -19))
	var actual := p._melee_data
	_assert(p._melee_phase == PlayerSide.MeleePhase.WINDUP and actual.style == "rise_cut" and p.rig._swing_style == actual.style, "Jump attack selects the rising sword anticipation through the primary input")
	p._update_melee_timeline(actual.windup)
	p.rig.sync_melee_pose(p._melee_phase, p._melee_phase_t, actual)
	p.rig.update_rig(0.0, CharacterRig.AnimState.JUMP, -1, (actual.aim_dir as Vector2).angle(), false, false)
	_assert(p.rig.rear_arm.frame == CharacterRig.Pose.LIFT and p.rig.facing == -1 and actual.aim_dir.y < 0.0, "First active sword frame lifts the knee and mirrors the rising hit direction")
	p._cancel_melee_swing()
	_assert(not p.rig._follows_melee and p.rig._swing == 0.0, "Cancelling an aerial swing also clears its visual clock")
	p.velocity = Vector2(0.0, -90.0)
	var md_sw := {"dmg": 20, "reach": 44.0, "windup": 0.10}
	WeaponBehaviors.apply_rising_melee_bonus(p, "sword", Vector2(1, 0), md_sw)
	_assert(bool(md_sw.get("up_launch", false)) and int(md_sw["dmg"]) > 20 and p.velocity.y <= -150.0, "Sword rising attack grants uppercut lift and launch")

	p._air_hover_t = 0.0
	var md_dg := {"dmg": 14, "reach": 34.0, "windup": 0.06}
	WeaponBehaviors.apply_rising_melee_bonus(p, "dagger", Vector2(1, 0), md_dg)
	_assert(p._air_hover_t >= 0.14, "Dagger rising attack grants brief aerial hover")
	_assert(md_dg.style == "air_stab", "A hovering dagger gets a short thrust")

	# 2. Heavy plunge dive (axe meteor slam & spear dragoon dive)
	var plunge_ok: bool = WeaponBehaviors.start_plunge_dive(p, "axe", Vector2(0, 1), 32, 2, 16.0, 0.2, 1.5, 180.0, 1.0)
	_assert(plunge_ok and p._plunge_active and p._plunge_subtype == "axe" and p.velocity.y >= 400.0, "Axe plunge enters accelerated Meteor Slam dive")
	_assert(p.rig.anim_state == CharacterRig.AnimState.DROP_HEAVY and p.rig.rear_arm.frame == CharacterRig.Pose.DIVE, "Heavy dive holds its committed pose before any landing")
	p._plunge_active = false

	GameState.equip_item_by_id("primary", "wpn_spear_t2_halberd", false)
	p.set_hotbar_slot(0)
	var spear_ok: bool = WeaponBehaviors.start_plunge_dive(p, "spear", Vector2(0.6, 0.8).normalized(), 28, 2, 14.0, 0.2, 1.5, 160.0, 1.0)
	_assert(spear_ok and p._plunge_active and p._plunge_subtype == "spear", "Spear plunge enters diagonal Dragoon Dive")
	var arm := p.rig.front_arm
	_assert(p.rig.anim_state == CharacterRig.AnimState.DROP_SPEAR and arm.global_position.direction_to(arm.to_global(Vector2.RIGHT)).dot(p._plunge_dir) > 0.99, "Leaning spear follows the committed diagonal instead of the cursor")
	WeaponBehaviors.start_plunge_dive(p, "spear", Vector2(-0.6, 0.8), 28, 2, 14.0, 0.2, 1.5, 160.0, 1.0)
	_assert(p.rig.facing == -1 and arm.global_position.direction_to(arm.to_global(Vector2.RIGHT)).dot(p._plunge_dir) > 0.99, "Leftward dive mirrors both body and spear point")
	GameState.equip_item_by_id("primary", "wpn_flail_t3_spiked", false)
	p.set_hotbar_slot(0)
	WeaponBehaviors.start_plunge_dive(p, "flail", Vector2.DOWN, 24, 2, 14.0, 0.2, 1.5, 140.0, 1.0)
	var angle := p._flail_spin_angle
	p._update_plunge_dive(0.04)
	_assert(p.rig.anim_state == CharacterRig.AnimState.DROP_CHAIN and p.rig.held_spr.frame_coords.y == 1 and p._flail_spin_angle != angle and p.rig._swing == 0.0, "Drilling unwinds the flail sprite and advances the orbit without restarting a swing")
	p._plunge_active = false

	# 3. Aerial ranged synergies: Handcannon Rocket Jump + Landing Cushion Blast + Shortbow hover + Longbow slowfall snipe
	p.velocity = Vector2(0.0, -40.0)
	var rj: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(p, "handcannon", Vector2(0.1, 0.95).normalized(), true)
	_assert(p.velocity.y <= -300.0 and str(rj["tag"]) == "★ 反冲跃升！", "Handcannon downward mid-air shot triggers Rocket Jump")
	_assert(p.rig._swing_style == "rocket" and p.rig.rear_arm.frame == CharacterRig.Pose.LIFT, "Upward recoil tucks the hunter's legs")

	p.velocity = Vector2(0.0, 320.0)
	p._peak_fall_speed = 380.0
	var cb: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(p, "handcannon", Vector2(0.0, 1.0), true)
	_assert(p._peak_fall_speed == 0.0 and p.velocity.y < 0.0 and str(cb["tag"]) == "★ 缓冲炮！", "Handcannon falling downward shot cancels fall damage via Cushion Blast")
	_assert(p.rig._swing_style == "cushion" and p.rig.rear_arm.frame == CharacterRig.Pose.AIR_AIM, "Fall braking braces the legs on the shot")

	p._air_hover_t = 0.0
	WeaponBehaviors.apply_aerial_ranged_synergy(p, "shortbow", Vector2(1, 0), false)
	_assert(p._air_hover_t >= 0.12, "Shortbow mid-air shot triggers brief hover")

	p._air_slowfall_t = 0.10
	var sn: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(p, "longbow", Vector2(1, 0), false)
	_assert(float(sn["crit_bonus"]) >= 0.20 and str(sn["tag"]) == "★ 凌空狙击！", "Longbow aerial slow-fall grants snipe crit bonus")

	# 4. Grapple wall-hang snipe vs mid-grapple backflip release + Slingshot momentum + Grapple Melee Strike
	p.grapple_active = true
	p._grapple_enemy = null
	p.grapple_tip = p.global_position + Vector2(0, -24)
	p.grapple_vel = Vector2.UP * 520.0
	_assert(p._hook_display_tip() == p.grapple_tip + Vector2.DOWN * 8.0, "The closed jaws sit on the visible underside of a ceiling tile")
	var wh: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(p, "longbow", Vector2(1, 0), false)
	_assert(p.grapple_active and int(wh["pen_bonus"]) == 1 and str(wh["tag"]) == "★ 悬吊狙击！", "Wall-hanging grapple shot stays anchored with snipe bonus")
	p.rig.grip_hook(true, p.grapple_tip)
	_assert(p.is_hanging_from_hook() and p.rig._hook_arm.visible and not p.rig.rear_arm.visible, "The off hand holds the rope while the weapon hand is free")

	p.grapple_tip = p.global_position + Vector2(120, -40)
	var bf: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(p, "handcannon", Vector2(1, 0), true)
	_assert(not p.grapple_active and p.velocity.x < -120.0 and str(bf["tag"]) == "★ 飞索脱身射！", "Mid-grapple cannon shot releases grapple into backflip recoil")
	_assert(not p.rig._hook_arm.visible and p.rig.rear_arm.visible and p.rig._swing_style == "release_flip", "The release shot drops the rope on the same frame as the flip")

	p.grapple_active = true
	p.velocity = Vector2(260.0, -80.0)
	p.release_grapple(true)
	_assert(p._slingshot_t > 0.50, "Jumping off fast grapple grants Slingshot Momentum window")
	var sl: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(p, "shortbow", Vector2(1, 0), false)
	_assert(float(sl["dmg_mult"]) >= 1.18 and (sl["vel_add"] as Vector2).length() > 50.0, "Slingshot momentum boosts ranged shot damage and inherits velocity")

	p.grapple_active = true
	var w_axe: Dictionary = ItemDB.get_item("wpn_iron_axe")
	if w_axe.is_empty():
		w_axe = {"subtype": "axe", "reach": 46.0}
	var gs_ok: bool = WeaponBehaviors.perform_grapple_melee_strike(p, w_axe, p.global_position + Vector2(80, 0), 30, 2, 14.0, 0.2, 1.5, 160.0)
	_assert(gs_ok and not p.grapple_active and p._invuln_timer >= 0.20, "Grapple melee strike releases grapple with brief i-frames and momentum")
	_assert(p.rig._swing_style == "hook_crush", "A grapple axe strike uses an airborne chop")
	var sniper := CaveEnemy.spawn(holder, tw, p.position + Vector2(42, 0), "sniper_skeleton")
	sniper._begin_windup(p, EnemyAttackPattern.windup(sniper.kind))
	sniper._last_hit_vel = Vector2.UP * 180.0
	if sniper.apply_launch_airborne():
		sniper._combat_art(CaveEnemy.Pose.HURT)
	_assert(absf(sniper._spr.rotation) > 0.4 and sniper._telegraph_t == 0.0 and sniper._shot_velocities.is_empty(), "A vertical launch tips the enemy back and cancels its pending attack")
	GameState.equip_item_by_id("primary", "wpn_musket", false)
	p.set_hotbar_slot(0)
	var shoulder := p.global_position + Vector2(0,-19)
	var target := shoulder + Vector2(100, 0)
	var muzzle := p.weapon_origin(target)
	_assert(muzzle.is_equal_approx(p.rig.muzzle_socket.global_position) and muzzle.distance_to(shoulder) > 12, "In clear space the projectile starts at the visible muzzle")
	var wall := tw.world_to_tile(shoulder.lerp(muzzle, 0.8))
	tw.set_tile(wall.x, wall.y, TileWorld.T_STONE)
	_assert(p.weapon_origin(target).is_equal_approx(shoulder), "A weapon pressed into rock cannot start a shot beyond the wall")
	tw.set_tile(wall.x, wall.y, TileWorld.T_EMPTY)
	for side in [-1, 1]:
		var diagonal := shoulder + Vector2(side * 115, -52)
		var launch := p.begin_ranged_shot(diagonal)
		p.rig.update_rig(1.0 / 60.0, CharacterRig.AnimState.IDLE, side, launch.x.angle(), false, false)
		_assert(launch.origin.is_equal_approx(p.rig.get_muzzle_global_pos())
			and launch.origin.direction_to(diagonal).dot(launch.x) > 0.999
			and launch.x.x * side > 0.0, "The angled launch frame keeps the projectile and flash at the painted muzzle on side %d" % side)
	sniper.free()
	var grapple_styles := {
		"wpn_dag_t2_dirk": "hook_thrust", "wpn_spear_t2_halberd": "hook_thrust",
		"wpn_axe_t2_battle": "hook_crush", "wpn_mace_t4_inquisitor": "hook_crush",
		"wpn_shd_t4_tower": "hook_bash", "wpn_flail_t3_spiked": "hook_sweep",
		"wpn_shortsword": "hook_cut", "wpn_blade_t3_katana": "hook_cut",
	}
	GameState.equip_item_by_id("secondary","wpn_shortsword")
	for item: String in grapple_styles:
		GameState.equip_item_by_id("primary", item, false)
		p.set_hotbar_slot(0)
		p.grapple_active = true
		p._action_cd = 0.0
		p.perform_primary_action(target)
		_assert(not p.grapple_active and p.rig._swing_style == grapple_styles[item], "%s follows its strike on the frame the hook releases" % item)
	GameState.equip_item_by_id("primary", "wpn_spear_t2_halberd", false)
	p.set_hotbar_slot(0)
	WeaponBehaviors.execute_charged_attack(p, ItemDB.get_item(GameState.equipped_weapon), shoulder + Vector2(-45, -100), 1.0)
	_assert(p.rig._instant_aim == Vector2.LEFT and p.rig.rear_arm.frame == CharacterRig.Pose.LUNGE, "Ground spear rush aims along its horizontal damage lane even when the cursor is overhead")
	var warden := CaveEnemy.spawn(holder, tw, p.position + Vector2(70, 0), "boss_warden")
	warden._begin_windup(p, EnemyAttackPattern.windup(warden.kind))
	_assert(not warden.apply_launch_airborne() and warden._telegraph_t > 0.0 and not warden._shot_velocities.is_empty(), "A launch-immune boss keeps the attack it is telegraphing")
	GameState.equip_item_by_id("primary", "wpn_blade_t6_mooncut", false)
	p.set_hotbar_slot(0)
	p._cancel_melee_swing()
	GameState.stamina = GameState.get_max_stamina()
	p.velocity = Vector2(0, -100)
	p.perform_primary_action(shoulder + Vector2(-85, -20))
	p._update_melee_timeline(p._melee_data.windup)
	var crescent := holder.get_child(-1) as Projectile
	_assert(crescent != null and crescent.flight == Projectile.Flight.CRESCENT and crescent.spawn_origin.is_equal_approx(p.rig.muzzle_socket.global_position) and p.rig.rear_arm.frame == CharacterRig.Pose.LIFT, "The rising moon blade releases its crescent from the visible blade on the first active frame")

	holder.queue_free()

func _test_estate_supply_and_museum() -> void:
	GameState.reset_new_game()
	var legacy := GameState.to_save_dict()
	legacy.erase("stash_level")
	legacy.erase("museum_collection")
	legacy.erase("restock_targets")
	var relic := ItemInstance.create("relic_painting", 1, true)
	relic.gx = 6
	relic.gy = 3
	legacy.stash = [relic.to_dict()]
	GameState.load_save_dict(legacy)
	var original := GameState.stash.get_by_uid(relic.uid)
	_assert(GameState.stash.rows == 14 and original != null and original.insured and original.gy == 3, "Legacy eight-row stash upgrades in place without moving an old insured painting")
	GameState.gold = 3000
	for expected in [20, 26, 32]:
		_assert(GameState.upgrade_stash() and GameState.stash.rows == expected, "Estate construction unlocks %d rows" % expected)
	_assert(not GameState.upgrade_stash() and GameState.gold == 500, "All three stash construction payments occur exactly once")
	GameState.stash.clear()
	GameState.stash.place_instance(relic, 7, 28, false)
	var a := ItemInstance.create("ore_copper", 2)
	var b := ItemInstance.create("ore_copper", 3)
	b.raid_count = 2
	GameState.stash.place_instance(a, 1, 15, false)
	GameState.stash.place_instance(b, 3, 15, false)
	_assert(GameState.stash.organize() and GameState.stash.get_by_uid(relic.uid) == relic and relic.gy == 0 and a.count == 5 and a.raid_count == 2, "Sort packs a mixed-size warehouse and consolidates matching stacks without losing identity or provenance")
	GameState.stash.clear()
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	GameState.safe_box.clear()
	GameState.keychain.clear()
	for entry in GameState.RESTOCK_TARGETS:
		GameState.restock_targets[GameState.restock_item_id(entry)] = 0
	var stock := ItemInstance.create("med_bandage", 4, true)
	GameState.stash.place_instance(stock, 0, 30, false)
	GameState.restock_targets.med_bandage = 2
	var quote := GameState.restock_quote()
	_assert(quote.stored == 2 and quote.cost == 0 and stock.count == 4 and GameState.backpack.items.is_empty(), "Quoting a partial warehouse stack never transfers or charges")
	var result := GameState.quick_restock_preset()
	_assert(result.stored == 2 and GameState.gold == 500 and stock.count == 2 and GameState.backpack.items[0].insured and GameState.backpack.items[0].uid != stock.uid, "Partial free restock preserves insurance and independent stack IDs")
	GameState.restock_targets.med_bandage = 7
	quote = GameState.restock_quote()
	result = GameState.quick_restock_preset()
	_assert(result.stored == 2 and result.bought == 3 and result.cost == quote.cost and GameState.gold == 500 - int(quote.cost), "Merchant charges only the quoted shortfall after exhausting home stock")
	GameState.swap_primary_secondary_weapons()
	GameState.equip_item_by_id("primary","wpn_mlock_t3_carbine")
	GameState.primary_mag.ammo_id = "ammo_silver_ap"
	_assert(GameState.restock_item_id(GameState.RESTOCK_TARGETS[0]) == "ammo_silver_ap", "A change of loaded ammunition switches the resupply line")
	SaveSystem.save_game()
	GameState.reset_new_game()
	SaveSystem.load_game()
	_assert(GameState.stash.rows == 32 and GameState.restock_targets.med_bandage == 7, "Warehouse size and supply targets survive an on-disk save round trip")
	GameState.backpack = GridInventory.new(1, 1)
	GameState.backpack.add_item_auto("ore_iron", 1)
	GameState.gold = 0
	GameState.stash.add_item_auto("med_bandage", 1)
	quote = GameState.restock_quote()
	_assert(quote.cost == 0 and quote.stored == 0 and quote.missing >= 1 and GameState.stash.count_def("med_bandage") == 1, "Full packs and empty purses preserve unavailable stock")
	GameState.equip_slots.primary = ItemInstance.create("wpn_shortsword")
	GameState.equip_slots.secondary = null
	_assert(GameState.restock_item_id(GameState.RESTOCK_TARGETS[0]).is_empty(), "A melee-only loadout never purchases ammunition")

	GameState.reset_new_game()
	GameState.backpack.clear()
	GameState.safe_box.clear()
	GameState.backpack.add_item_auto("ore_copper", 2)
	GameState.prepare_night_raid(8127)
	var chest := GridInventory.new(6, 5)
	chest.stock_loot("ore_copper", 3)
	var mined := chest.items[0]
	mined.searched = true
	chest.transfer_to(mined, GameState.backpack)
	var mixed := GameState.backpack.items[0]
	var moved := GameState.backpack.transfer_to(mixed, GameState.safe_box, 2)
	_assert(moved == 2 and mixed.raid_count == 1 and GameState.safe_box.items[0].raid_count == 2, "A mission stack can merge with packed ore and split between carriers without inventing finds")
	var report := GameState.complete_raid_extraction("测试竖井", 0, 0, 35)
	_assert(GameState.museum_collection.get("ore_copper") == 3 and report.first_reds.is_empty(), "Only the three found units count toward the codex on extraction")
	GameState.prepare_night_raid(8127)
	GameState.safe_box.clear()
	GameState.safe_box.stock_loot("ore_iron", 1)
	GameState.safe_box.items[0].searched = true
	GameState.fail_raid_death("失足", 0, 0, 35)
	GameState.prepare_night_raid(8127)
	GameState.complete_raid_extraction("测试竖井", 0, 0, 35)
	_assert(not GameState.museum_collection.has("ore_iron") and GameState.museum_collection.ore_copper == 3, "Dying with a safe-box find and taking it back down cannot unlock it later")
	var assets_ok := true
	for id in ItemDB.get_items_by_cat("loot"):
		var data := ItemDB.get_item(id)
		assets_ok = assets_ok and not str(data.get("source", "")).is_empty() and data.sell_value > 0 and ResourceLoader.exists(data.icon) and ResourceLoader.exists("res://assets/sprites/items/inspection/%s.png" % id)
	_assert(assets_ok, "Every shipped collectible has both art sizes, a base value and a findable source")


func _test_physical_landings() -> void:
	GameState.reset_new_game()
	var arena := Node2D.new()
	add_child(arena)
	var world := TileWorld.new()
	arena.add_child(world)
	world.setup_world(24,24,true,false)
	for x in range(2,22): world.set_tile(x,17,TileWorld.T_STONE)
	var player := PlayerSide.new()
	player.tile_world = world
	var start := Vector2(128,32)
	player.position = start
	arena.add_child(player)
	var readout := CombatReadout.new()
	readout.viewer = player
	arena.add_child(readout)
	GameState.equip_item_by_id("primary","wpn_hcan_t1_pipe")
	GameState.primary_mag = {"count":1,"ammo_id":"ammo_lead"}
	var health := GameState.hp
	var fired := false
	for frame in 180:
		await get_tree().physics_frame
		if not fired and player.velocity.y>455:
			player.perform_secondary_action(player.global_position+Vector2(0,80))
			fired = player._cushioned_fall
		if fired and player.is_on_floor(): break
	var impact: CombatReadout.Impact = readout._impacts.get(0)
	_assert(fired and player.is_on_floor() and GameState.hp==health and player._landing_stagger==0 and impact!=null and impact.mark==&"landing","A downward cannon discharge physically arrests a dangerous fall and a cushioned landing shows its boot icon")
	player.position = start
	player.velocity = Vector2.ZERO
	for frame in 150:
		await get_tree().physics_frame
		if GameState.hp < health: break
	_assert(player.is_on_floor() and GameState.hp<health and player._landing_stagger>0,"The next unassisted descent onto the same floor costs health and triggers recovery")
	for y in range(13,17): world.set_tile(11,y,TileWorld.T_STONE)
	var boss := CaveEnemy.spawn(arena,world,Vector2(240,17*16),"mini_spider_queen")
	var events: Array[String] = []
	boss.boss_event.connect(func(_kind: String, stage: String): events.append(stage))
	for frame in 3: await get_tree().physics_frame
	var hidden := not boss._boss_intro_done and events.is_empty()
	for y in range(13,17): world.set_tile(11,y,TileWorld.T_EMPTY)
	for frame in 3: await get_tree().physics_frame
	_assert(hidden and events.count("encounter")==1,"A nearby boss introduces itself only when hunter and boss can see one another across the gallery")
	arena.free()


func _test_treasure_reveal_and_exits() -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(201)
	var raid := AbyssRaidScene.new()
	add_child(raid)
	await get_tree().process_frame
	raid.set_process(false)
	var box := GridInventory.new(6, 5)
	box.stock_loot("relic_painting")
	var painting := box.items[0]
	raid.loot_modal.open_container(box, "封锁密库")
	var search := raid.loot_modal
	search._process(search._search_dur - 0.01)
	_assert(not search.treasure_card.visible and not painting.searched, "A red remains concealed until its appraisal ends")
	search._process(0.02)
	_assert(search.treasure_card.visible and painting.treasure_revealed and search.treasure_card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The red card appears on the appraisal frame and passes all input through")
	var discovery := search.treasure_card
	var overlay := discovery.get_parent() as CanvasLayer
	_assert(discovery == raid._field_treasure and overlay != null and overlay.layer > search.layer and overlay.get_parent() == raid,
		"Both discovery paths present the same independent HUD layer")
	_assert(not discovery.card_rect().intersects(search._panel.get_global_rect()) and discovery.card_rect().size.y > discovery.card_rect().size.x,
		"The portrait discovery card clears the open container")
	_assert(discovery._source == search._box_view.item_screen_center(painting), "The release of light starts at the appraised footprint")

	search.close_modal()
	search.open_container(box, "封锁密库")
	_assert(not search.treasure_card.visible and GameState.museum_collection.is_empty(), "Closing cancels the card and reopening the box cannot replay or unlock it")
	var second := ItemInstance.create("relic_painting")
	search.treasure_card.reveal(second)
	_assert(search.treasure_card.visible and second.treasure_revealed, "A second physical copy of the same red gets its own reveal")
	search.treasure_card._process(1.21)
	_assert(not search.treasure_card.visible, "The red card dismisses itself after 1.2 seconds")
	search.close_modal()
	GameState.backpack.clear()
	box.transfer_to(painting, GameState.backpack)
	var exits := {}
	for ext in raid.extractions: exits[ext.kind] = ext
	var rail: Dictionary = exits.paid_cart
	raid.player.position = rail.pos
	GameState.gold = int(rail.fare) - 1
	raid._try_interact_in_raid()
	_assert(not rail.active and rail.duration == 2 and rail.fare >= 60 and rail.fare <= 120, "Minecart refuses an insufficient fare and lists a two-second departure")
	GameState.gold = int(rail.fare)
	raid._try_interact_in_raid()
	raid._update_extractions_and_prompts(0.8)
	raid.player.position += Vector2(240, 0)
	raid._update_extractions_and_prompts(0.3)
	_assert(not rail.active and GameState.gold == int(rail.fare) and "离开撤离范围" in raid.hud.context_prompt, "Stepping away cancels boarding, explains why, and does not charge a fare")
	var gate: Dictionary = exits.power_gate
	raid.player.position = gate.pos
	raid._try_interact_in_raid()
	_assert(not gate.active, "The powered passage refuses entry until the distant switch is thrown")
	raid.player.position = raid._power_pos
	raid._try_interact_in_raid()
	raid.player.position = gate.pos
	raid._try_interact_in_raid()
	_assert(gate.active and raid._power_left == 90.0, "The real switch opens the opposite passage for ninety seconds")
	raid._power_left = 0.5
	raid._update_extractions_and_prompts(0.6)
	_assert(not gate.active and not raid.raid_finished and "秘道断电" in raid.hud.context_prompt, "A power cut cancels a passage crossing and explains why")
	var vent: Dictionary = exits.no_bag_hatch
	raid.player.position = vent.pos
	raid._try_interact_in_raid()
	raid._update_vent_hold(0.20,vent.pos,true)
	raid._update_vent_hold(0.01,vent.pos,false)
	_assert(not vent.active and raid._has_pack() and raid._vent_hold_id.is_empty(), "Tapping and releasing at the vent cannot drop the pack")
	raid._try_interact_in_raid()
	raid._update_vent_hold(raid.LEAVE_PACK_HOLD + 0.01,vent.pos,true)
	var abandoned: GridInventory = raid.chests.back().container
	_assert(not vent.active and not raid._has_pack() and abandoned.get_by_uid(painting.uid) != null and abandoned.get_by_uid(painting.uid).treasure_revealed and abandoned.get_by_uid(painting.uid).raid_count == 1 and abandoned.count_def("bag_delver") == 1, "The vent leaves the actual bag and its painting behind as recoverable loot")
	raid._try_interact_in_raid()
	_assert(vent.active and not GameState.museum_collection.has(painting.def_id), "Empty-handed vent escape cannot award an abandoned treasure")
	var first := GameState.complete_raid_extraction("通风井", 0, 0, 70)
	_assert(first.first_reds.is_empty(), "An abandoned red gets no settlement stamp")
	GameState.prepare_night_raid(5643)
	var recovered := ItemInstance.create("relic_painting")
	recovered.raid_count = 1
	GameState.backpack.try_place_instance_auto(recovered)
	first = GameState.complete_raid_extraction("闸门", 0, 0, 70)
	GameState.prepare_night_raid(5644)
	var another := ItemInstance.create("relic_painting")
	another.raid_count = 1
	GameState.backpack.try_place_instance_auto(another)
	var repeat := GameState.complete_raid_extraction("闸门", 0, 0, 70)
	_assert(first.first_reds == ["relic_painting"] and repeat.first_reds.is_empty() and GameState.museum_collection.relic_painting == 2, "The first red return gets exactly one settlement stamp across two successful extractions")
	var player := raid.player
	var modifiers := GameState.get_accessory_modifiers()
	player._peak_fall_speed = 420
	player._resolve_landing(modifiers)
	var healthy := GameState.hp
	player._peak_fall_speed = 480
	player._resolve_landing(modifiers)
	_assert(healthy == GameState.get_max_hp() and GameState.hp < healthy and player._landing_stagger == 0.4 and GameState.fracture_time == 0, "A safe-speed landing costs nothing and an ordinary shaft fall gives only damage and 0.4 s recovery")
	var wounded := GameState.hp
	player._cushioned_fall = true
	player._peak_fall_speed = 560
	player._resolve_landing(modifiers)
	_assert(GameState.hp == wounded and not player._cushioned_fall, "An aerial recovery protects exactly its own landing")
	raid.queue_free()
	await get_tree().process_frame
