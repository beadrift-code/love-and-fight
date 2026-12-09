extends RefCounted
## Catalogue coverage uses the same stock, grid, transfer and extraction paths as a live raid.

static func run(host: Node, check: Callable) -> void:
	var ids := ItemDB.get_items_by_cat("loot")
	var counts := [0, 0, 0, 0, 0, 0, 0]
	var names := {}
	var stories := {}
	var illustrations := {}
	var wanted := {}
	var valid := true
	for id in ids:
		var item := ItemDB.get_item(id)
		counts[item.rarity] += 1
		names[item.name] = true
		stories[item.desc] = true
		for art: Texture2D in [InventorySkin.item_icon(id), InventorySkin.item_preview(id)]:
			if art == null: continue
			var image := art.get_image()
			if image == null or image.is_empty(): continue
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(image.get_data())
			illustrations[digest.finish().hex_encode()] = true
		valid = valid and item.weight > 0 and item.sell_value > 0 and item.max_stack >= 1
		valid = valid and not item.desc.is_empty() and not item.museum_depths.is_empty()
		for depth in item.museum_depths:
			var key := "%s/%d" % [item.museum_source, depth]
			if not wanted.has(key): wanted[key] = {}
			wanted[key][id] = true
	check.call(counts == [0, 145, 125, 81, 45, 45, 9], "The complete 450-entry museum has the agreed six rarity quotas")
	check.call(illustrations.size() == ids.size() * 2, "All 900 imported inventory and inspection pictures contain distinct pixel artwork")
	check.call(valid and names.size() == ids.size() and stories.size() == ids.size(), "Every physical collectible has a distinct name, story, value, weight and mine route")

	GameState.reset_new_game()
	var profiles := {}
	var seen := {}
	var route_errors := {}
	var map_count := 0
	for seed_index in 16:
		map_count += 1
		GameState.prepare_night_raid(7313 + 998 * seed_index)
		var raid := AbyssRaidScene.new()
		host.add_child(raid)
		for chest: Dictionary in raid.chests:
			var cell := raid.tile_world.world_to_tile(chest.pos - Vector2(0, 1))
			var depth := raid._depth_tier_for_ty(cell.y)
			var source := ItemDB.MineCollectibles.chest_source(chest.cat, chest.title)
			var key := "%s/%d" % [source, depth]
			_scan_grid(chest.container, wanted.get(key, {}), seen, route_errors)
			# Keep a real box's title, type, footprint and equipment difficulty.
			if not profiles.has(key) or chest.cat == "boss_room":
				profiles[key] = [chest.cat, chest.title, chest.tier, depth, chest.container.cols, chest.container.rows]
		host.remove_child(raid)
		raid.free()
		if profiles.has_all(wanted.keys()): break
	check.call(profiles.has_all(wanted.keys()), "Every advertised container and floor pairing occurs in generated mines")

	var sampler := AbyssRaidScene.new()
	var rng := RandomNumberGenerator.new()
	var finds := RandomNumberGenerator.new()
	rng.seed = 105139
	finds.seed = 1779571
	var stocked := 0
	var routes := 0
	var missing := []
	for key: String in wanted:
		if not profiles.has(key):
			missing.append(key)
			continue
		var profile: Array = profiles[key]
		var expected: Dictionary = wanted[key]
		routes += expected.size()
		var found_here := {}
		for attempt in 9000:
			var grid := GridInventory.new(profile[4], profile[5])
			sampler._stock_container(grid, rng, finds, profile[0], profile[1], profile[2], profile[3])
			_scan_grid(grid, expected, found_here, route_errors)
			stocked += 1
			if found_here.size() == expected.size(): break
		seen.merge(found_here)
		for id: String in expected:
			if not found_here.has(id): missing.append("%s %s" % [key, id])
	sampler.free()
	check.call(route_errors.is_empty(), "All seeded chest finds match their declared source and floor, start unidentified and count as raid loot: %s" % str(route_errors.keys()))
	check.call(missing.is_empty() and seen.size() == ids.size(), "Normal chest stocking produces every collectible on every advertised route: %s" % str(missing))
	print("MUSEUM COVERAGE | %d world seeds | %d source/floor pairs | %d restocked containers | %d distinct finds | %d item routes | %d missing routes" % [
		map_count, profiles.size(), stocked, seen.size(), routes, missing.size()])

	# Carry and extract a new red through the ordinary inventory API, then browse its entry.
	GameState.prepare_night_raid(83)
	var bag := GridInventory.new(4, 4)
	bag.stock_loot("find_oldmoon_astrolabe")
	var treasure := bag.items[0]
	treasure.searched = true
	GameState.backpack.clear()
	var moved := bag.transfer_to(treasure, GameState.backpack)
	var report := GameState.complete_raid_extraction("古堡升降井", 0, 0, 27)
	check.call(moved == 1 and report.first_reds == ["find_oldmoon_astrolabe"] and GameState.museum_collection.has("find_oldmoon_astrolabe"), "A newly added red collectible survives transfer, unlocks its saved codex entry and receives its first-return stamp")
	var book := WorkbenchModal.new()
	host.add_child(book)
	book.open_tab(2)
	_select_filter(book, 0, "赤红秘宝")
	_select_filter(book, 1, "深层")
	_select_filter(book, 2, "镀金密藏铁匣")
	var grid := book._list_box.get_child(-1) as GridContainer
	var one_result := grid != null and grid.get_child_count() == 1
	if one_result:
		var button := grid.get_child(0).get_child(-1) as Button
		button.pressed.emit()
	check.call(one_result and book._museum_selected == "find_oldmoon_astrolabe", "Filtering the museum down to a deep strongbox red opens the illustrated astrolabe inspection page")
	book.free()
	await host.get_tree().process_frame


static func _select_filter(book: WorkbenchModal, field: int, title: String) -> void:
	var menu := book._list_box.get_child(1).get_child(field) as OptionButton
	for i in menu.item_count:
		if menu.get_item_text(i) == title:
			menu.select(i)
			menu.item_selected.emit(i)
			return


static func _scan_grid(grid: GridInventory, expected: Dictionary, seen: Dictionary, errors: Dictionary) -> void:
	for item in grid.items:
		if ItemDB.get_item(item.def_id).cat != "loot": continue
		if not expected.has(item.def_id) or item.searched or item.raid_count != item.count:
			errors[item.def_id] = true
		seen[item.def_id] = true
