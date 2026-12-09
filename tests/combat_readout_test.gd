extends RefCounted


static func run(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prepare_night_raid(11731)
	var raid := AbyssRaidScene.new()
	host.add_child(raid)
	var hunter := raid.player
	hunter.position = Vector2(71 * 16, 166 * 16 - 1)
	raid.cam.position_smoothing_enabled = false
	raid.cam.reset_smoothing()
	raid.cam.force_update_scroll()
	var hud := raid.hud
	var display := hud.combat_readout
	var foe := CaveEnemy.spawn(raid.entity_layer, raid.tile_world, hunter.position + Vector2(48,0), "abyss_shieldbearer", 2)
	var id := foe.get_instance_id()
	foe.armor_dur = 1.0
	var before := foe.hp
	foe.take_combat_hit(40, 35, 6, Vector2.RIGHT * 110, false, false, 38, true)
	var result: CombatReadout.Impact = display._impacts.get(id)
	check.call(result != null and result.mark == &"shatter" and result.amount == before - foe.hp and foe.combat_conditions().has(&"opening"),
		"One real armor break yields one damage number, a cracked shield and a live opening")
	foe.apply_powder_coat(4.0)
	foe.add_bleed_stacks(3)
	check.call(foe.combat_conditions().keys().slice(0, 2) == [&"opening", &"powder"], "The execution and powder windows take priority over bleed ticks")
	var follow := foe.take_combat_hit(25, 3, 6, Vector2.RIGHT * 60, false, false, 12, true)
	check.call(follow.executed and not foe.combat_conditions().has(&"opening"), "Melee consumes exactly the execution window shown by the HUD")

	display._impacts.clear()
	CombatReadout.pop(foe, &"crit", 9)
	display._process(0.08)
	CombatReadout.pop(foe, &"", 3)
	result = display._impacts.get(id)
	check.call(result != null and result.amount == 12 and result.mark == &"crit", "Pellets coalesce on their target and retain the critical mark")
	display._process(0.06)
	CombatReadout.pop(foe, &"", 4)
	result = display._impacts.get(id)
	check.call(result != null and result.amount == 4 and result.mark == &"", "Sustained fire starts a fresh number after the original merge window")

	hunter.take_ballistic_damage(26, 5, 6, Vector2(-90,-40), "盾卫", foe)
	hud._update_dynamic_labels()
	check.call(display._arc_direction.x > 0.99 and hud._hp_trail.size.x > hud._hp_bar.size.x, "The damage arc faces the source and the old HP remains briefly visible")
	hunter._invuln_timer = 0
	hunter.take_ballistic_damage(8, 0, 6, Vector2.ZERO, "瘴气")
	check.call(display._arc_direction.is_zero_approx(), "An ambient injury has no invented attack direction")
	GameState.poison_time = 12.0
	hud._update_dynamic_labels()
	var icon: TextureRect = hud._condition_icons[&"poison"].get_child(0)
	check.call(icon.size == Vector2(10,10) and icon.texture.get_size() == icon.size and icon.get_parent().size.x >= 14,
		"The small status mark draws at its native resolution and keeps a larger hover target")
	GameState.poison_time = 6.0
	hud._update_dynamic_labels()
	check.call(hud._condition_icons[&"poison"].visible and hud._condition_fills[&"poison"].size.x == 5, "Compact poison badge drains to half of its ten-pixel track")
	GameState.poison_time = 0.0
	hud._update_dynamic_labels()
	check.call(not hud._condition_icons[&"poison"].visible, "Curing poison removes its badge immediately")

	display._hints.clear()
	display._hint = &""
	display._hint_left = 0.0
	display.teach(&"block")
	display._process(0.01)
	display.teach(&"core", true)
	display._process(0.01)
	check.call(display._hint == &"core" and display._hints.has(&"block"), "A boss objective preempts a new icon without losing its unread name")
	display._process(CombatReadout.HINT_READ_TIME + 0.01)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save_dict()))
	raid.free()
	GameState.load_save_dict(saved)
	check.call(GameState.known_combat_marks.has(&"core") and not GameState.known_combat_marks.has(&"block"), "Only seen combat names survive a JSON save round trip")
	saved.erase("known_combat_marks")
	GameState.load_save_dict(saved)
	check.call(GameState.known_combat_marks.is_empty(), "Older saves start with all first-encounter names available")
