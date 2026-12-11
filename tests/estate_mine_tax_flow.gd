extends "res://tests/expedition_flow.gd"

const HOME := preload("res://scenes/world/homestead.tscn")
const MINE := preload("res://scenes/world/abyss_raid.tscn")


func _run() -> void:
	var directory := OS.get_temp_dir().path_join("laf-tax-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(directory)
	SaveSystem.save_path = directory.path_join("estate.json")
	GameState.reset_new_game()
	GameState.prologue_seen = true
	_check(SaveSystem.save_game(), "Create isolated estate")
	await _check_storefronts()
	await _check_mine()
	_check_loot_bias()
	await _check_tax(directory)
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("ESTATE MINE TAX FLOW | %d checks | %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check_storefronts() -> void:
	GameState.day = 3
	GameState.mark_guide_hint("pacing_day_3")
	var home := HOME.instantiate() as HomesteadScene
	add_child(home)
	var street := home.get_node("EstateStreet")
	var hall: Sprite2D
	var storefronts := {}
	for node in street.get_children():
		if node is not Sprite2D: continue
		var path: String = node.texture.resource_path
		if path.ends_with("/estate_guildhall.png"): hall = node
		if path.ends_with("/estate_buildings.png") and node.frame < 3: storefronts[node.frame] = node
	_check(hall != null and storefronts.size() == 3, "The street uses the four baked facade textures")
	_check(street.find_children("*", "Label", true, false).is_empty()
		and not street.get_children().any(func(node): return node.has_meta("estate_sign")),
		"Street signs are part of the buildings' artwork")
	if hall != null and storefronts.size() == 3:
		var facades := {"auction": hall, "gatehouse": hall, "accounts": hall,
			"smith": storefronts[0], "furniture": storefronts[1], "alchemy": storefronts[2]}
		for id: String in facades:
			var doors := home._hotspots.filter(func(spot): return spot.kind == id or spot.get("param", "") == id)
			var facade: Sprite2D = facades[id]
			_check(not doors.is_empty() and facade.get_rect().has_point(facade.to_local(doors[0].pos)),
				"Usable door falls inside its facade: " + id)
	home.player.position.x = 624.0
	home.cam.reset_smoothing()
	await _capture("estate-built-in-signs.png")
	home.queue_free()
	await get_tree().process_frame


func _check_mine() -> void:
	var types := {}
	var hidden_verified := false
	var photo_taken := false
	var seeds := [460541, 81391, 221521, 340019, 660751, 102293, 52711, 400187, 610721, 582643, 303259, 137077]
	for map_seed: int in seeds:
		GameState.prepare_night_raid(map_seed, "crypt")
		var raid := MINE.instantiate() as AbyssRaidScene
		add_child(raid)
		for chest: Dictionary in raid.chests:
			var profile := int(chest.get("profile", -1))
			if profile < 0: continue
			types[profile] = true
			var slot: Array = MineContainerCatalog.PROFILES[profile]
			_check(MineContainerCatalog.source_for_title(slot[0]) == slot[1], "Container source for " + slot[0])
			_check(chest.spr.frame_coords == MineContainerCatalog.frame(profile, 0), "Closed atlas frame matches " + slot[0])
			if not hidden_verified and MineContainerCatalog.is_concealed(raid.tile_world, chest):
				var cover: Vector2i = chest.cover
				_check(not chest.spr.visible and raid._nearby_interaction(chest.pos).kind != "chest", "Rock hides the cache from interaction")
				raid.tile_world.damage_tile(cover.x, cover.y, 1000.0, 1)
				_check(chest.spr.visible and not MineContainerCatalog.is_concealed(raid.tile_world, chest), "Mining live terrain reveals the cache")
				_check(raid._nearby_interaction(chest.pos).kind == "chest", "Uncovered cache responds to the normal interaction")
				hidden_verified = true
			if not photo_taken and chest.title == "浅层更衣柜":
				raid.story_banner.hide()
				raid.player.position = chest.pos + Vector2(32, -1)
				raid.cam.reset_smoothing()
				await _capture("mine-search-site.png")
				raid._open_container(chest)
				_check(raid.loot_modal.visible and raid.loot_modal._badge.texture.atlas == MineContainerCatalog.ATLAS,
					"Search interface uses the fixture's own inventory art")
				_check(chest.spr.frame_coords == MineContainerCatalog.frame(profile, 1), "Opening reveals the fixture's open frame")
				raid.loot_modal.close_modal()
				photo_taken = true
		raid.queue_free()
		await get_tree().process_frame
	_check(types.size() == MineContainerCatalog.PROFILES.size(), "All 35 containers spawn across normal map seeds, visited %d" % types.size())
	_check(hidden_verified, "One naturally generated buried cache was dug open")


func _check_loot_bias() -> void:
	var sampler := AbyssRaidScene.new()
	var rng := RandomNumberGenerator.new()
	var finds := RandomNumberGenerator.new()
	var counts := {}
	for index in [15, 16]:
		var profile: Array = MineContainerCatalog.PROFILES[index]
		rng.seed = 69317
		finds.seed = 19739
		var medkits := 0
		for roll in 200:
			var grid := GridInventory.new(5, 3)
			sampler._stock_container(grid, rng, finds, "normal", str(profile[0]), 1, 1, false, index)
			if grid.count_def("med_bandage") > 0: medkits += 1
		counts[index] = medkits
	_check(counts[15] == 0 and counts[16] >= 135, "Matched-floor samples favor bandages in field medical kits")
	sampler.free()


func _check_tax(directory: String) -> void:
	GameState.reset_new_game()
	GameState.day = 21
	GameState.gold = 450
	GameState.stash.add_item_auto("ore_copper", 3, true)
	_check(SaveSystem.save_game(), "Save a regular pre-tax checkpoint")
	_check(EstateBusiness.tax() == 1500 and EstateBusiness.funding_gap() == 1050, "First bill and liquid cash gap")
	GameState.day = 30
	_check(SaveSystem.save_game(), "Save the morning of the bill")
	_check(not GameState.begin_deployment("shallow", 460541).ok, "Bill requires review before departure")
	_check(GameState.begin_deployment("shallow", 460541, true).ok and GameState.gold == 0, "Normal lift takes the partial payment")
	_check(int(GameState.business.arrears) == 1050 and int(GameState.business.deadline) == 35 and bool(GameState.business.foreclosure_armed), "Unpaid bill sets the stated deadline")
	for day in range(30, 36):
		_check(GameState.day == day and not EstateBusiness.is_foreclosed(), "Estate stays playable through the full grace period")
		if day != 30: _check(GameState.begin_deployment("shallow", 460541).ok, "Grace-period deployment remains open")
		var receipt := GameState.complete_raid_extraction("人行矿井", 0, 0, 0)
		_check(not receipt.is_empty(), "Night settles and advances calendar")
	_check(SaveSystem.load_game() and GameState.day == 36 and EstateBusiness.is_foreclosed(), "Overdue outcome survives a cold read")
	_check(not GameState.begin_deployment("shallow", 460541).ok, "Foreclosed save cannot launch another raid")
	var home := HOME.instantiate() as HomesteadScene
	add_child(home)
	_check(home.report_modal.visible, "Last expedition receipt remains visible first")
	home.report_modal.close_modal()
	_check(home.tax_foreclosure.visible and home.player.controls_locked, "Estate shows a modal foreclosure decision")
	await _capture("tax-foreclosure.png")
	home.queue_free()
	await get_tree().process_frame
	_check(SaveSystem.retry_tax_season(), "Retry archives the failed save and writes the checkpoint")
	_check(SaveSystem.load_game() and GameState.day == 21 and GameState.gold == 450 and GameState.stash.count_def("ore_copper") == 3,
		"Retry restores exact day, wallet and stock from disk")
	_check(Array(DirAccess.get_files_at(directory)).any(func(file): return file.ends_with(".foreclosed.json")), "Failed timeline remains in an archive")

	GameState.day = 30
	GameState.gold = 1500
	_check(GameState.begin_deployment("shallow", 460541, true).ok and int(GameState.business.get("arrears", 0)) == 0,
		"Full payment raises no debt")
	_check(EstateBusiness.next_tax_day() == 60 and EstateBusiness.current_tax_target() == 3500, "No same-day double billing")
	GameState.day = 36
	_check(not EstateBusiness.is_foreclosed(), "Paid estate is open after day 35")
	GameState.business = {"arrears": 200, "deadline": 35, "closed_season": 30}
	_check(EstateBusiness.is_overdue() and not EstateBusiness.is_foreclosed(), "A legacy arrears save without a restart point stays compatible")
