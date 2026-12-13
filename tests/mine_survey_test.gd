extends RefCounted

# Keep the runner mounted when the normal extraction logic reaches its scene handoff.
class SurveyRaid extends AbyssRaidScene:
	var departure := ""

	func trigger_extraction_success(exit_name: String) -> void:
		raid_finished = true
		departure = exit_name


static func run(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(7451)
	var raid := SurveyRaid.new()
	host.add_child(raid)
	raid.set_process(false)
	raid.player.set_physics_process(false)
	raid._update_extractions_and_prompts(0.0)
	check.call(raid.guide_tracker._last_step == "extract_loot" and not raid.guide_tracker._mine_has_cargo,
		"Mine guidance starts at searching while the estate's first conversation is still pending")
	GameState.backpack.add_item_auto("ore_copper", 1, false, true, true)
	raid._update_extractions_and_prompts(0.0)
	check.call(raid.guide_tracker._mine_has_cargo and raid.guide_tracker._title_lbl.text == "携带物资，前往撤离点",
		"Newly recovered goods change the tutorial to the extraction objective")
	raid.story_banner.show_line("深渊手记", "测试矿内说明")
	raid.hud.context_prompt = "E  竖井闸门"
	await host.get_tree().process_frame
	raid.hud._update_dynamic_labels()
	check.call(raid.hud._prompt_lbl.get_global_rect().end.y < raid.story_banner.visible_top(),
		"Extraction interaction remains above the active narration ribbon")
	raid.story_banner._process(12.0)
	var map := raid.map_overlay
	var exits := {}
	for ext in raid.extractions: exits[ext.id] = ext
	var cart: Dictionary = exits.ext_rail
	var gate: Dictionary = raid.extractions.filter(func(e): return e.kind == "power_gate")[0]
	var altar: Dictionary = exits.ext_altar
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	raid._unhandled_input(key)
	await host.get_tree().process_frame
	check.call(map.full_map_open and raid.player.controls_locked and not raid.story_banner.visible
		and map._route_widgets.size() == exits.size() and map._routes.has("power_switch"),
		"The M key opens every physical exit and the remote switch without a story banner covering the survey")
	var route_row: Button = map._route_widgets[cart.id].button
	map._journal_button.button_pressed = true
	check.call(map._journal.is_visible_in_tree() and map._journal.get_child_count() > 0 and not route_row.is_visible_in_tree(),
		"The mine journal opens over the route list with the deployment entry already recorded")
	map._journal_button.button_pressed = false
	check.call(not map._journal.is_visible_in_tree() and route_row.is_visible_in_tree(),"Leaving the journal restores the extraction controls")
	var marks := {}
	for kind: String in map.MARK_KINDS:
		var icon: AtlasTexture = map._icons[kind]
		marks[icon.region] = true
	check.call(marks.size() == 8 and map.SURVEY_MARKS.get_size() == Vector2(88, 11),
		"The survey has distinct native-pixel stamps for all five exits, the switch, untouched and partially searched containers")
	var deep_chest: Dictionary = raid.chests.filter(func(c): return c.cat == "boss_room" and raid.tile_world.world_to_tile(c.pos).y > 155)[0]
	var deep_tile := raid.tile_world.world_to_tile(deep_chest.pos)
	check.call(_chest_pin(map, deep_tile).is_empty(), "An unseen deep chest does not appear on a fresh survey")
	GameState.divination_active_today = true
	raid._refresh_survey()
	var sensed := _chest_pin(map, deep_tile)
	check.call(sensed.get("sensed", false) and sensed.icon == map._icons.chest and sensed.label == deep_chest.title,
		"Divination locates the sealed chest without appraising or disclosing its stock")
	GameState.divination_active_today = false
	GameState.gold = int(cart.fare) - 1
	raid.player.position = cart.pos
	raid._refresh_survey()
	check.call(map._guide_id != cart.id and not map._routes[cart.id].ready and "缺" in map._route_widgets[cart.id].detail.text,
		"Automatic guidance skips the nearest unaffordable cart and its row shows the actual shortfall")
	map._route_widgets[cart.id].button.pressed.emit()
	check.call(map.tracked_exit == cart.id and map._guide_id == cart.id and "缺" in map._guide_label.text and not cart.active,
		"An explicit cart bearing keeps the fare warning without starting or paying for a ride")
	check.call(map._route_list.get_child(0) == route_row and route_row.button_pressed,
		"The pinned exit moves above alternatives while keeping its unavailable fare state")
	map._auto.pressed.emit()
	GameState.gold = int(cart.fare)
	raid._refresh_survey()
	check.call(map.tracked_exit.is_empty() and map._guide_id == cart.id and map._routes[cart.id].ready,
		"The same cart becomes the automatic bearing as soon as the fare is available")
	# Click the actual survey pin. Dragging over one must only move the viewport.
	var switch_at := map._full.view_point(map._routes.power_switch.tile)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = switch_at
	mouse.pressed = true
	map._map_input(mouse)
	mouse.pressed = false
	map._map_input(mouse)
	check.call(map.tracked_exit == gate.id and map._guide_id == "power_switch" and map._full.goal_id == gate.id,
		"Clicking the switch pin selects the powered passage and first points to the switch")
	map._map_action(1)
	var before_pan := map._full.region
	mouse.position = map._full.map_rect().get_center()
	mouse.pressed = true
	map._map_input(mouse)
	var motion := InputEventMouseMotion.new()
	motion.position = mouse.position + Vector2(30, 5)
	map._map_input(motion)
	mouse.position = motion.position
	mouse.pressed = false
	map._map_input(mouse)
	check.call(map.tracked_exit == gate.id and map._full.region != before_pan,
		"Dragging a zoomed chart pans without changing the tracked exit")
	raid._unhandled_input(key)
	check.call(not raid.player.controls_locked and map._compass.visible and map._guide_icon.texture == map._icons.power_switch,
		"Closing M restores movement and shows the same switch bearing under the minimap")
	raid.player.position = cart.pos
	raid._try_interact_in_raid()
	raid._update_extractions_and_prompts(0.4)
	raid.player._invuln_timer = 0
	raid.player.take_ballistic_damage(8,1,2,Vector2.RIGHT*90)
	raid.player.position += Vector2(94,0)
	raid._update_extractions_and_prompts(0.35)
	check.call(cart.active and is_equal_approx(cart.progress,0.4) and GameState.gold == cart.fare,
		"Knockback preserves boarding progress and never pays a partial fare")
	check.call(raid.hud.exit_meter._bearing.direction.x < 0 and raid.hud.exit_meter.visible,"Signal points back from the right")
	raid.player.position = cart.pos - Vector2(94,0)
	raid._update_extractions_and_prompts(0)
	check.call(raid.hud.exit_meter._bearing.direction.x > 0 and raid._extract_last_sec == 2,"Signal reverses on the left and damage does not replay countdown ticks")
	raid.player.position = cart.pos
	raid._update_extractions_and_prompts(0.35)
	check.call(cart.active and is_equal_approx(cart.progress,0.75),
		"Returning inside immediately resumes boarding after a hit")
	raid.player.position += Vector2(94,0)
	raid._on_player_damage_received(5,"test")
	raid._update_extractions_and_prompts(raid.EXTRACT_HIT_RECOVERY-0.3)
	check.call(not cart.active and cart.progress == 0 and GameState.gold == cart.fare,
		"Staying out beyond the knockback window cancels without taking money")
	check.call(not raid.hud.exit_meter.visible,"Cancelling an exit also dismisses its timer")
	raid.player.position = raid._power_pos
	raid._try_interact_in_raid()
	raid._refresh_survey()
	check.call(map._guide_id == gate.id and map._routes[gate.id].ready and "90" in map._routes[gate.id].detail,
		"Pulling the real switch sends the existing bearing to the live passage with its ninety-second clock")
	raid._update_extractions_and_prompts(88.5)
	raid.player.position = gate.pos
	raid._try_interact_in_raid()
	raid._refresh_survey()
	check.call(not gate.active and not map._routes[gate.id].ready and map._routes[gate.id].detail == "即将断电",
		"A gate with too little power to finish a new crossing cannot promise a usable escape")
	raid._update_extractions_and_prompts(1.6)
	raid._refresh_survey()
	check.call(map.tracked_exit == gate.id and map._guide_id == "power_switch", "A timed-out passage sends its bearing back to its switch")

	var first: Dictionary = raid.chests.filter(func(c): return raid.tile_world.world_to_tile(c.pos) == raid.FIRST_MINE_CHEST)[0]
	var stock: GridInventory = first.container
	stock.clear()
	stock.stock_loot("ore_copper")
	stock.stock_loot("ore_iron")
	raid.player.position = first.pos
	raid._refresh_survey()
	var tile := raid.FIRST_MINE_CHEST
	var pin := _chest_pin(map, tile)
	check.call(pin.get("icon") == map._icons.chest and not "余" in str(pin.get("label")),
		"Seeing a closed container reveals neither its contents nor its stack count")
	raid._try_interact_in_raid()
	raid.loot_modal._process(5.0)
	var bonus := stock.items.filter(func(item): return item.def_id=="relic_abyss_core")
	check.call(bonus.size()==1 and stock.items.size()==3 and bonus[0].raid_count==1 and GameState.has_guide_hint("first_chest_gold"),
		"The legacy first chest adds exactly one recoverable crystal alongside both ore stacks")
	if not bonus.is_empty():
		if not bonus[0].searched:
			raid.loot_modal._collect_item(bonus[0])
			raid.loot_modal._process(raid.loot_modal._search_dur+0.1)
		raid.loot_modal._collect_item(bonus[0])
		check.call(GameState.count_carried_item("relic_abyss_core")==1,"Search and take the real crystal for the altar")
	stock.transfer_to(stock.items[0], GameState.backpack)
	raid.loot_modal.close_modal()
	raid._refresh_survey()
	pin = _chest_pin(map, tile)
	check.call(pin.get("icon") == map._icons.opened and "余 1 组" in str(pin.get("label")),
		"Opening, appraising and taking one of two stacks keeps the actual remaining stock on both maps")
	raid.player.position = altar.pos
	raid._refresh_survey()
	check.call(_chest_pin(map, tile).get("icon") == map._icons.opened, "A partially searched container is remembered across the mine")
	raid.player.position = first.pos
	raid._try_interact_in_raid()
	raid.loot_modal._process(5.0)
	stock.transfer_to(stock.items[0], GameState.backpack)
	raid.loot_modal.close_modal()
	raid._refresh_survey()
	check.call(_chest_pin(map, tile).is_empty(), "Taking the last stack removes its map marker")

	raid.player.position = altar.pos
	raid._try_interact_in_raid()
	raid._update_extractions_and_prompts(0.5)
	raid.player.position += Vector2(200, 0)
	raid._update_extractions_and_prompts(0.1)
	check.call(not altar.active and GameState.count_carried_item("relic_abyss_core") == 1,
		"Walking out of an altar crossing keeps the offered crystal")
	raid.player.position = altar.pos
	raid._try_interact_in_raid()
	raid._update_extractions_and_prompts(5.0)
	check.call(raid.departure == altar.name and GameState.count_carried_item("relic_abyss_core") == 0,
		"A completed offering spends exactly one crystal at extraction")
	raid.free()

	GameState.reset_new_game()
	GameState.prepare_night_raid(7451, "abyss")
	GameState.gold = 0
	GameState.backpack.add_item_auto("relic_abyss_core")
	raid = SurveyRaid.new()
	host.add_child(raid)
	map = raid.map_overlay
	map.toggle_full_map()
	check.call(not map._routes.ext_altar.ready and "守坛骑士" in map._routes.ext_altar.detail
		and not map._routes.values().any(func(site): return site.kind == "free_hatch")
		and map._routes[map._guide_id].kind == "no_bag_hatch" and "卸背包" in map._guide_label.text,
		"The deep survey removes free hatches, enforces the guardian and offers a marked pack-drop fallback to a broke miner")
	raid.player.position = raid.extractions.filter(func(e): return e.id == "ext_nobag")[0].pos
	map.toggle_full_map()
	raid._try_interact_in_raid()
	raid._update_vent_hold(raid.LEAVE_PACK_HOLD + 0.01,raid.player.position - Vector2(0,14),true)
	raid._refresh_survey()
	check.call(map._routes.ext_nobag.ready and not raid._has_pack() and map._guide_id == "ext_nobag",
		"Once the physical bag is left behind, the same vent becomes immediately usable")
	raid.boss_defeated = true
	raid._refresh_survey()
	check.call(map._routes.ext_altar.ready, "Defeating the guardian opens the deep altar on the survey")
	gate = raid.extractions.filter(func(e): return e.kind == "power_gate")[0]
	raid._power_left = float(gate.duration) / GameState.get_extract_speed_mult()
	raid.player.position = gate.pos
	raid._try_interact_in_raid()
	raid._power_left -= 0.1
	raid._update_extractions_and_prompts(raid._power_left + 0.2)
	check.call(not gate.active and raid.departure.is_empty(),"A long frame cannot use unpowered time to cross")
	raid._power_left = float(gate.duration) / GameState.get_extract_speed_mult()
	raid._try_interact_in_raid()
	raid._on_player_damage_received(1,"test")
	raid._update_extractions_and_prompts(raid._power_left + 0.02)
	check.call(raid.departure == gate.name, "A crossing completed on the last powered frame succeeds across different frame lengths")
	raid.player.position = raid.underground_camp.pos
	raid._check_raid_narrative_beats()
	check.call(not raid.story_banner._active and map._journal.find_children("*","Label",true,false).any(func(n): return n.text == NarrativeDB.GOBLIN_CAMP_LINES.approach),
		"Reaching the ropeway records its merchant's line without opening a combat subtitle")
	raid._on_boss_event("mini_fungal_colossus","phase2")
	check.call("击碎菌核" in raid.story_banner._text_lbl.text and map._journal.find_children("*","Label",true,false).any(func(n): return n.text == NarrativeDB.BOSS_LINES.mini_fungal_colossus.phase2),
		"The shell phase shows its immediate counter while the journal preserves the boss dialogue")
	raid.raid_time_left = 178.0
	raid._check_raid_narrative_beats()
	check.call("3 分钟" in raid.story_banner._text_lbl.text and raid.story_banner._active,"The live miasma warning still interrupts the field")
	raid.free()


static func _chest_pin(map: RaidMapOverlay, tile: Vector2i) -> Dictionary:
	for pin in map._full.pins:
		if pin.tile == tile and not pin.has("id"): return pin
	return {}
