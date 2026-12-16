extends Node
## Fixed-seed exercise of the production portal, combat, loot and return paths.
## LAF_BOSS_CAPTURE optionally records viewport frames during the same exercise.

const MINE := preload("res://scenes/world/abyss_raid.tscn")
const ESTATE := "res://scenes/world/homestead.tscn"
const DUEL_GEAR := {
	"mini_spider_queen": ["wpn_blade_t3_katana", "wpn_xbow_t3_repeat"],
	"mini_fungal_colossus": ["wpn_spear_t4_silver", "wpn_mlock_t4_silver"],
	"mini_crimson_duke": ["wpn_blade_t5_crimson", "wpn_xbow_t5_phantom"],
	"boss_warden": ["wpn_bloodsword", "wpn_mlock_t5_dragoon"],
}

var _capture_root := OS.get_environment("LAF_BOSS_CAPTURE")
var _capture_folder := ""
var _capture_frame := 0
var _stage_limit := OS.get_environment("LAF_ONLY_BOSS")
var _checks := 0
var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _wait_until(test: Callable, frames := 180) -> bool:
	for i in frames:
		await get_tree().physics_frame
		if test.call(): return true
	return false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.window_id = get_window().get_window_id()
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _interact(pad := false) -> void:
	var event: InputEvent
	if pad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		event = button
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		event = key
	event.pressed = true
	get_viewport().push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event, true)


func _aim(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = get_viewport().get_canvas_transform() * at
	get_viewport().push_input(event, true)


func _walk_toward(hunter: PlayerSide, x: float, slack: float, frames := 140) -> void:
	var direction := signf(x - hunter.position.x)
	if absf(x - hunter.position.x) <= slack: return
	var key := KEY_D if direction > 0 else KEY_A
	_key(key, true)
	await _wait_until(func(): return direction * (x - hunter.position.x) <= slack, frames)
	_key(key, false)


func _start_capture(kind: String) -> void:
	if _capture_root.is_empty() or DisplayServer.get_name() == "headless": return
	_capture_folder = _capture_root.path_join(kind)
	DirAccess.make_dir_recursive_absolute(_capture_folder)
	_capture_frame = 0


func _frame() -> void:
	if _capture_folder.is_empty(): return
	_capture_frame += 1
	if _capture_frame % 4 != 0: return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty(): return
	if image.get_width() > 640:
		image.resize(640, 360, Image.INTERPOLATE_NEAREST)
	image.save_png(_capture_folder.path_join("%04d.png" % (_capture_frame / 4)))


func _equip_test_kit(kind: String) -> void:
	# Each separate duel starts with room in the standard pack for its reward.
	GameState.backpack = GridInventory.new(6, 5)
	GameState.equip_item_by_id("primary", DUEL_GEAR[kind][0], true)
	GameState.equip_item_by_id("secondary", DUEL_GEAR[kind][1], true)
	# The hunter now takes uncovered head and leg damage even in a plate cuirass.
	GameState.equip_item_by_id("armor", "arm_inquisitor_plate", true)
	GameState.equip_item_by_id("helmet", "helm_t4_inquisitor", true)
	GameState.equip_item_by_id("legs", "legs_t4_plate", true)
	GameState.secondary_mag = {"count": GameState.equip_slots.secondary.magazine_capacity(), "ammo_id":"ammo_bolt" if GameState.hand_type(GameState.equip_slots.secondary) == "crossbow" else "ammo_abyss_tungsten"}
	GameState.hp = GameState.get_max_hp() - 7
	GameState.stamina = GameState.get_max_stamina()
	GameState.bleeding_time = 0.0
	GameState.fracture_time = 0.0
	GameState.poison_time = 0.0


func _enter(raid: AbyssRaidScene, kind: String, pad := false) -> bool:
	var gate: Dictionary = raid._boss_gates[kind]
	raid.player.global_position = gate.pos - Vector2(13, 0)
	raid.player.velocity = Vector2.ZERO
	raid.cam.reset_smoothing()
	raid.cam.force_update_scroll()
	await _wait(0.16)
	_expect(raid._nearby_interaction(raid.player.position - Vector2(0,14)).kind == "boss_gate", "Reachable field portal " + kind)
	_interact(pad)
	return await _wait_until(func(): return is_instance_valid(raid._arena) and not raid._arena_switching)


func _practice_opening(raid: AbyssRaidScene, boss: CaveEnemy, kind: String) -> void:
	var hunter := raid.player
	# Close on a moving target. Stop early enough to let the ranged opener choose its lane.
	_key(KEY_D, true)
	await _wait_until(func(): return boss._blink_pending or boss._queen_landing.is_finite() or boss.position.x - hunter.position.x < 161.0, 150)
	_key(KEY_D, false)
	match kind:
		"mini_spider_queen":
			var warned := await _wait_until(func(): return boss._queen_landing.is_finite(), 190)
			_expect(warned, "The queen telegraphs her landing before jumping")
			if warned:
				var marker := boss._queen_landing
				_aim(boss.position)
				await _wait(0.19)
				await _walk_toward(hunter, marker.x - 74.0, 8.0, 50)
				_expect(await _wait_until(func(): return not boss._queen_landing.is_finite() and boss._arena_recovery_left > 0.0, 170),
					"Pounce lands and opens a punish window")
		"mini_crimson_duke":
			var duelist_ready := await _wait_until(func(): return boss.duelist != null and boss.duelist.is_active_duelist() and boss.duelist.state in [boss.duelist.State.WINDUP, boss.duelist.State.ACTIVE], 180)
			_expect(duelist_ready, "The duke commits to a telegraphed duelist combo opener")
			if duelist_ready:
				var origin := boss.position
				_aim(boss.position)
				await _wait(0.26)
				hunter.try_dodge_roll()
				_expect(await _wait_until(func(): return boss.duelist != null and (absf(boss.position.x - origin.x) > 12.0 or boss.duelist.state == boss.duelist.State.RECOVERY), 120),
					"The duke drives forward through his sword combo")

		"mini_fungal_colossus", "boss_warden":
			var warned := await _wait_until(func(): return boss._telegraph_t > 0.0, 190)
			_expect(warned and is_equal_approx(boss._windup_total, CaveEnemy.ARENA_OPENERS[kind]),
				kind + " enters its own anticipation beat before launching")
			if not warned: return
			var origin := boss.muzzle_offset(boss._shot_velocities[0])
			_expect(origin.y < -23.0, kind + " warns at the same muzzle used by its shots")
			_expect(await _wait_until(func(): return boss._arena_recovery_left >= boss.arena_recovery, 90),
				kind + " starts a full recovery after firing")


func _check_footwork(boss: CaveEnemy) -> void:
	var kind := boss.kind
	if kind == "mini_crimson_duke" and boss.duelist != null and boss.duelist.is_active_duelist():
		var start := boss.position.x
		var active := await _wait_until(func(): return absf(boss.position.x - start) > 8.0 or boss.duelist.state != boss.duelist.State.IDLE, 130)
		_expect(active, "mini_crimson_duke duelist actively advances and chains sword footwork")
		boss._hitstop_t = .09
		return
	var begins := await _wait_until(func(): return boss._step_time > 0.0, 130)
	_expect(begins and boss._arena_recovery_left <= 0 and boss._telegraph_t <= 0,kind+" moves only between recovery and a new windup")
	if not begins: return
	var start := boss.position.x
	var goal := boss._step_goal
	var rig = boss._spr.get_child(0).rig
	_expect(rig.skin is MeshInstance2D and rig.skin.texture == boss._spr.texture and rig.skin.mesh.get_surface_count() == 1,
		kind+" renders the original frame as one connected articulated mesh")
	var angles: PackedFloat32Array = rig.angles.duplicate()
	await _wait(0.15)
	_expect(rig.angles != angles and rig.angles.size()==6,kind+" animates six joints through the step")
	_expect(absf(boss.position.x-start)>4 and (goal-start)*(boss.position.x-start)>0,kind+" changes physical position toward the committed goal")
	boss._hitstop_t = .09
	angles = rig.angles.duplicate()
	await _wait(0.04)
	_expect(rig.angles == angles,kind+" freezes the joints during hit stop")
	await _wait_until(func(): return boss._step_time <= 0.0,50)
	_expect(boss.position.x>=boss.arena_bounds.position.x and boss.position.x<=boss.arena_bounds.end.x,kind+" finishes the step in bounds")


func _strike_from_both_ranges(raid: AbyssRaidScene, boss: CaveEnemy, kind: String) -> void:
	var hunter := raid.player
	var side := -1.0 if hunter.position.x <= boss.position.x else 1.0
	await _walk_toward(hunter, boss.position.x + 35.0 * side, 16.0, 105)
	# The smoke test isolates hit registration if the moving enemy slipped out of the approach.
	if absf(hunter.position.x - boss.position.x) > 60.0:
		hunter.position.x = boss.position.x + 44.0 * side
	var hp_before := boss.hp
	var armor_before := boss.armor_dur
	for i in 3:
		if not is_instance_valid(boss) or boss.hp < boss.max_hp * 0.44: break
		var target := boss.position - Vector2(0,18)
		_aim(target)
		hunter._attack_with_weapon(target)
		await _wait(0.30)
	_expect(is_instance_valid(boss) and (boss.hp < hp_before or boss.armor_dur < armor_before),
		kind + " receives melee hits through the normal timeline")
	if not is_instance_valid(boss): return
	var shot_target := boss.position - Vector2(0,18)
	_aim(shot_target)
	hunter.trigger_weapon_swap()
	_expect(GameState.equipped_weapon == DUEL_GEAR[kind][1], kind + " swaps from its melee into its ranged kit")
	await _wait(0.35)
	if not is_instance_valid(boss): return
	var flank := -1.0 if hunter.position.x < raid._arena.world.width * 8.0 else 1.0
	var firing_at := clampf(boss.position.x + flank * 125.0, 49.0, raid._arena.world.width * 16.0 - 49.0)
	await _walk_toward(hunter, firing_at, 11.0, 80)
	var mag := int(GameState.primary_mag.count)
	var ranged_hp := boss.hp
	var ranged_armor := boss.armor_dur
	for i in 2:
		if not is_instance_valid(boss) or boss.hp < ranged_hp or boss.armor_dur < ranged_armor: break
		shot_target = boss.position - Vector2(0, boss.hit_radius * 0.7) + boss.velocity * 0.16
		_aim(shot_target)
		hunter._attack_with_weapon(shot_target)
		await _wait(0.39)
	if is_instance_valid(boss) and boss.hp == ranged_hp and boss.armor_dur == ranged_armor:
		# Exercise line of fire through the authored floor in a stable recovery frame.
		var stage := raid._arena
		boss._interrupt_attack()
		boss.position = stage.feet(stage.room_tiles.x / 2.0 + 3.0)
		boss.velocity = Vector2.ZERO
		boss._arena_recovery_left = 0.8
		hunter.position = stage.feet(stage.room_tiles.x / 2.0 - 3.0)
		hunter.velocity = Vector2.ZERO
		shot_target = boss.position - Vector2(0,boss.hit_radius * 0.7)
		hunter._attack_with_weapon(shot_target)
		await _wait(0.4)
	_expect(GameState.primary_mag.count < mag and (not is_instance_valid(boss) or boss.hp < ranged_hp or boss.armor_dur < ranged_armor),
		kind + " receives an actual ranged hit after the weapon swap")
	if is_instance_valid(boss): hunter.trigger_weapon_swap()


# Follow relative Z down to the actual rendered mesh, hand or effect.
func _draw_depth(item: CanvasItem) -> int:
	var result := item.z_index
	while item.z_as_relative and item.get_parent() is CanvasItem:
		item = item.get_parent() as CanvasItem
		result += item.z_index
	return result


func _check_barrage(hunter: PlayerSide, boss: CaveEnemy) -> void:
	var shots := 0
	for shot: Projectile in get_tree().get_nodes_in_group("arena_projectile"):
		if shot.shooter != boss or shot.is_queued_for_deletion(): continue
		shots += 1
		if _draw_depth(shot) <= _draw_depth(hunter.rig):
			_expect(false, boss.kind + " projectile hidden behind the hunter")
			return
	_expect(shots > 0, boss.kind + " live barrage stays in front of the hunter")


func _shield_counter(hunter: PlayerSide, boss: CaveEnemy, core: Vector2) -> void:
	var form := boss.arena_form
	var rear := _draw_depth(hunter.rig._hook_arm)
	_expect(_draw_depth(form._regalia.rig.skin) < rear and _draw_depth(form) < rear,
		boss.kind + " the actual body, impact art and core fill stay behind the rear hand")
	_expect(_draw_depth(form.indicators) > _draw_depth(hunter.rig) and form.indicators.is_visible_in_tree()
		and form.indicators.global_transform == form.global_transform,
		boss.kind + " warning geometry and core ticks remain visible and aligned")
	var review := OS.get_environment("LAF_REVIEW_DIR")
	if not review.is_empty() and DisplayServer.get_name() != "headless":
		var frame := get_viewport().get_texture().get_image()
		_expect(frame != null and frame.save_png(review.path_join(boss.kind + "-opening.png")) == OK,"Capture the live core countdown")
	var kits := {
		"mini_spider_queen":["wpn_shd_t2_kite","wpn_sword_t3_bastard"],
		"mini_fungal_colossus":["wpn_shd_t4_tower","wpn_mace_t4_inquisitor"],
		"mini_crimson_duke":["wpn_shd_t4_tower","wpn_blade_t5_crimson"],
		"boss_warden":["wpn_shd_t4_tower","wpn_bloodsword"],
	}
	var pair: Array = kits[boss.kind]
	var main: ItemInstance = GameState.equip_slots.primary
	var other: ItemInstance = GameState.equip_slots.secondary
	var stamina := GameState.stamina
	GameState.equip_slots.primary = ItemInstance.create(pair[0])
	GameState.equip_slots.secondary = ItemInstance.create(pair[1])
	var defender := PlayerSide.new()
	defender.tile_world = hunter.tile_world
	defender.position = hunter.position
	hunter.get_parent().add_child(defender)
	var hp := boss.hp
	defender.perform_secondary_action(core)
	_expect(GameState.paired_shield() != null and defender._shield_guard_timer > 0 and boss.hp < hp,
		boss.kind + " open core can be reached with shield and " + pair[1])
	print("SHIELD WINDOW | %s | %s | %d damage" % [boss.kind,pair[1],hp-boss.hp])
	defender.free()
	var charger := PlayerSide.new()
	GameState.equip_slots.primary = GameState.equip_slots.secondary
	GameState.equip_slots.secondary = null
	charger.tile_world = hunter.tile_world
	charger.position = hunter.position
	hunter.get_parent().add_child(charger)
	var data := GameState.active_weapon_data()
	hp = boss.hp
	_expect(WeaponBehaviors.execute_charged_attack(charger,data,core,WeaponBehaviors.charge_threshold(data.subtype))
		and boss.hp < hp,boss.kind + " charged attack reaches the same exposed core")
	charger.free()
	GameState.equip_slots.primary = main
	GameState.equip_slots.secondary = other
	GameState.stamina = stamina


func _exercise_mechanic(raid: AbyssRaidScene, boss: CaveEnemy, kind: String) -> void:
	var stage := raid._arena
	if kind == "mini_fungal_colossus" and stage.phase_two_art != null:
		await _exercise_rooted_form(raid, boss)
		return
	if stage.phase_two_art != null:
		await _exercise_final_form(raid, boss)
		return
	# Start the recorded second phase at its real health threshold.
	boss.hp = mini(boss.hp, roundi(boss.max_hp * 0.48))
	_expect(await _wait_until(func(): return boss.boss_phase >= 2, 120), kind + " enters its second phase")
	if stage.objective_tiles.is_empty():
		await _wait(0.55)
		return
	_expect(boss._active_boss_nodes.size() == 2, kind + " spawns two authored objectives")
	var objectives: Array[WeakRef] = []
	for node: ShootableProp in boss._active_boss_nodes:
		objectives.append(weakref(node))
	for i in objectives.size():
		var node := objectives[i].get_ref() as ShootableProp
		_expect(is_instance_valid(node) and node.position == stage.feet(stage.objective_tiles[i].x, stage.objective_tiles[i].y), kind + " objective matches the ledge")
	if objectives.is_empty(): return
	if kind == "boss_warden":
		boss.take_ballistic_hit(10_000, 0.0, 6, Vector2.ZERO, false, false)
		_expect(boss.hp == floori(boss.max_hp * CaveEnemy.WARDEN_THIRD_HP) and boss.boss_phase == 2,
			"The ward protects the final phase threshold while the totems stand")

	if kind == "boss_warden":
		await _wait_until(func(): return is_instance_valid(boss._arena_assault) and not boss._arena_assault.safe_columns.is_empty(), 340)
		var assault := boss._arena_assault
		_expect(is_instance_valid(assault) and assault.hazards.size() >= 3 and assault.safe_columns.size() > 0,
			"The warden's full-field curtain leaves navigable gaps")
		if is_instance_valid(assault) and not assault.safe_columns.is_empty():
			var safe: Rect2 = assault.safe_columns.front()
			var unsafe: Rect2 = assault.hazards.front()
			_expect(not assault.threatens(safe.get_center()) and assault.threatens(unsafe.get_center()),
				"The curtain damage respects the marked safe lane")
			var clipped := false
			for lane: Rect2 in assault.hazards:
				if lane.end.y >= assault._room.end.y: continue
				var x := lane.get_center().x
				var impact := stage.world.arena_platform_contact(Vector2(x, lane.position.y), Vector2(x, assault._room.end.y))
				clipped = is_equal_approx(impact.y, lane.end.y) and assault.threatens(Vector2(x, lane.end.y + 4.0)) \
					and not assault.threatens(Vector2(x, lane.end.y + 30.0))
				if clipped: break
			_expect(clipped, "Brick platforms shield the hunter from the marked curtain underneath")
		var ward_hp := boss.hp
		await _wait(0.5)
		_expect(boss.hp > ward_hp and boss.boss_phase == 2, "The totems feed health back into the warden")
	var near := objectives[0].get_ref() as ShootableProp
	var hunter := raid.player
	hunter.trigger_weapon_swap()
	await _walk_toward(hunter, near.position.x - 70.0, 24.0, 120)
	if absf(hunter.position.x - near.position.x) < 30.0 or absf(hunter.position.x - near.position.x) > 130.0:
		hunter.position = stage.feet(stage.objective_tiles[0].x - 4)
		hunter.velocity = Vector2.ZERO
	for i in 4:
		if not is_instance_valid(near) or near.hit_once: break
		_aim(near.hit_position())
		hunter._attack_with_weapon(near.hit_position())
		await _wait(0.21)
	if is_instance_valid(near) and near.hp == near.max_hp:
		hunter.position = stage.feet(stage.objective_tiles[0].x - 4)
		hunter.velocity = Vector2.ZERO
		hunter._attack_with_weapon(near.hit_position())
		await _wait(0.3)
	_expect(not is_instance_valid(near) or near.hp < near.max_hp, kind + " objective can take an actual ranged hit")
	# Clear any remaining objective health to exercise the real break and phase handlers.
	for objective: WeakRef in objectives:
		var node := objective.get_ref() as ShootableProp
		while is_instance_valid(node) and not node.hit_once:
			node.on_shot_hit()
	hunter.trigger_weapon_swap()
	if kind == "boss_warden":
		_expect(await _wait_until(func(): return not is_instance_valid(boss._arena_assault), 510),
			"The second phase assault finishes before the lightning phase")
		boss.hp = mini(boss.hp, roundi(boss.max_hp * 0.23))
		_expect(await _wait_until(func(): return boss._lightning_t > 0.0, 510), "Warden enters the storm phase and telegraphs a marked strike")
		var mark := boss._lightning_target
		await _walk_toward(hunter, mark.x + 52.0, 4.0, 60)
		_expect(await _wait_until(func(): return boss._lightning_t <= 0.0, 140), "Storm resolves after the warning")
		_expect(boss._arena_storm_chain and boss._telegraph_t <= 0.0,
			"The first lightning reserves the next strike without a sword volley")
		_expect(await _wait_until(func(): return boss._lightning_t > 0.0, 130),
			"The second lightning gets its own marked warning")
		_expect(await _wait_until(func(): return boss._lightning_t <= 0.0, 140)
			and boss._arena_recovery_left >= CaveEnemy.WARDEN_STORM_REST - 0.05,
			"The second lightning opens the full counter window")
	await _wait(0.25)


func _check_morph(raid: AbyssRaidScene, boss: CaveEnemy) -> void:
	var form := boss.arena_form
	var hp := boss.hp
	var kind := boss.kind
	var morph: Node2D
	for node in boss.get_parent().get_children():
		if node.get_script() == CaveEnemy.FORM_MORPH: morph = node
	var hunter := raid.player
	_expect(is_instance_valid(morph) and _draw_depth(morph._old) < _draw_depth(hunter.rig._hook_arm)
		and _draw_depth(morph) < _draw_depth(hunter.rig._hook_arm),
		kind + " the old shell and transformation flash cannot cover the hunter")
	var label := Rect2(hunter.global_position - Vector2(8, 32), Vector2(28, 12))
	label.position = raid.hud.combat_readout._clear_hunter(label,Transform2D.IDENTITY)
	_expect(not label.intersects(Rect2(hunter.global_position - Vector2(20,48),Vector2(40,50))),
		kind + " contact number clears the hunter during transformation")
	_expect(not boss._spr.visible and form._regalia.awakened and form._regalia.species == kind,
		kind + " switches the back layer with the body")
	var live_hazards := get_tree().get_nodes_in_group("arena_boss_hazard").filter(
		func(field: Node) -> bool: return field.caster == boss and not field.is_queued_for_deletion())
	boss.take_ballistic_hit(10000, 0.0, 6, Vector2.ZERO, false, false)
	_expect(boss.hp == hp and live_hazards.is_empty() and not raid.player.controls_locked,
		kind + " sheds the first phase hazard, protects the new body and leaves movement available")
	await _wait(0.70)
	_expect(form._regalia.rig.profile==3 and form._regalia.rig.angles != PackedFloat32Array([0,0,0,0,0,0]),kind+" runs the second form rig on the original art")
	_expect(not form.can_take_damage() and boss._arena_recovery_left == 0.0,
		kind + " does not start combat during the transformation impact")


func _exercise_final_form(raid: AbyssRaidScene, boss: CaveEnemy) -> void:
	var stage := raid._arena
	var hunter := raid.player
	var kind := boss.kind
	_expect(boss.boss_phase == 1 and boss.max_hp == roundi(stage.base_hp * 0.40), kind + " starts with the first form health pool")
	boss._arm_arena_hazard(hunter.position.x, 1)
	boss.take_ballistic_hit(10000, 0.0, 6, Vector2.ZERO, false, false)
	_expect(boss.hp == 1 and not stage.cleared and stage.chests.is_empty(), kind + " lethal damage triggers a transformation before loot")
	_expect(await _wait_until(func(): return is_instance_valid(boss.arena_form), 90), kind + " enters a distinct phase two")
	if not is_instance_valid(boss.arena_form): return
	var form := boss.arena_form
	_expect(boss.max_hp == roundi(stage.base_hp * 0.60) and boss.hp == boss.max_hp
		and stage._phase_two_bar.visible and not stage._bar.visible and form._sprite.texture == stage.phase_two_art,
		kind + " owns the new artwork and separate second health bar")
	await _check_morph(raid, boss)
	hunter.position = stage.feet(20 if kind == "mini_spider_queen" else 31)
	hunter.velocity = Vector2.ZERO
	if kind == "boss_warden":
		_expect(boss._active_boss_nodes.size() == 2, "Warden transformation retains its breakable totems")
	_expect(await _wait_until(func(): return form.beat == 1 and form._move_index == 0, 120), kind + " warns before firing")
	_expect(not form._shots.is_empty() and not form._shots[0].fired, kind + " first attack uses planned projectile paths")
	var dense_shots: int = form._shots.size()
	_expect(form._duration <= 0.61 and dense_shots >= 12,
		kind + " has a shorter warning and a dense first barrage")
	if kind == "mini_spider_queen":
		_expect(form._marks.size() == 1 and form._marks[0].box.size.x == 5.0 * TileWorld.TILE_SIZE
			and form._marks[0].contains(form._focus - Vector2(0, 14)),
			"The web snare forecasts damage across the actual sheltered brick span")
	elif kind == "mini_crimson_duke":
		var body: Vector2 = form._focus - Vector2(0, 14)
		var crosses_body := false
		for shot in form._shots:
			if Geometry2D.get_closest_point_to_segment(body, shot.path[0], shot.path[-1]).distance_to(body) <= 11.0:
				crosses_body = true
				break
		_expect(crosses_body, "The blood gate fires through the marked standing lane")
	if not form._shots.is_empty():
		var first = form._shots[0]
		_expect(await _wait_until(func(): return first.fired, 110), kind + " releases its planned projectile after the mark")
		_check_barrage(hunter, boss)
	_expect(await _wait_until(func(): return form.beat == 1 and form._move_index == 1, 230), kind + " follows with a different attack")
	if kind == "boss_warden":
		_expect(form._marks.size() == 1 and form._marks[0].box.size.y > 200.0,
			"The warden telegraphs a full-height strike")
		_expect(await _wait_until(func(): return form._charged_lane.has_area(), 90) and form._charged_lane.size.y == 30.0,
			"The first strike leaves a low charged lane that can be jumped")
		var first_altar: float = form._calling_altar
		var first_lane: Rect2 = form._charged_lane
		hunter.position = stage.feet(42, 2)
		hunter.velocity = Vector2.ZERO
		_expect(await _wait_until(func(): return form.beat == 1 and form._move_index == 2, 125),
			"The second thunder strike forecasts its own target")
		_expect(form._calling_altar == -first_altar and form._charged_lane == first_lane and not first_lane.intersects(form._marks[0].box)
			and form._marks[0].contains(form._focus - Vector2(0, 14)),
			"The active first lane stays dangerous while the followup forecasts the new position")
		var first_totem: ShootableProp = boss._active_boss_nodes[0]
		while is_instance_valid(first_totem) and not first_totem.hit_once: first_totem.on_shot_hit()
		_expect(boss._active_boss_nodes.size()==1, "The first broken totem leaves only the other side lit")
		_expect(form._marks.size()==1, "A broken totem never erases a lightning warning already committed")
	else:
		_expect(form._marks.size() == 1 and form._marks[0].contains(form._focus - Vector2(0, 14)),
			kind + " opens the pursuit with a clear hit region")
		hunter.position = stage.feet(31 if kind == "mini_spider_queen" else 42, 2)
		hunter.velocity = Vector2.ZERO
		_expect(await _wait_until(func(): return form._marks.size() >= 2, 100), kind + " re-locks after the hunter changes platforms")
		if form._marks.size() >= 2:
			var recheck = form._marks[1]
			var world_center: Vector2 = form._sprite.to_global(form._sprite.get_rect().get_center())
			_expect(absf(world_center.x-form.core_near(Vector2.ZERO).x)<1.1 and absf(form._body_x())>1.0,kind+" moving sprite and weak point stay aligned")
			_expect(not recheck.fired and recheck.delay - form.elapsed >= 0.44
				and recheck.contains(form.to_local(hunter.global_position - Vector2(0, 14))),
				kind + " re-locks the new location with advance warning and matching geometry")
			if kind == "mini_crimson_duke":
				var first_axis: PackedVector2Array = form._marks[0].axis
				var next_axis: PackedVector2Array = recheck.axis
				_expect(signf((first_axis[1] - first_axis[0]).y) != signf((next_axis[1] - next_axis[0]).y),
					"The duke's returning slash cuts along the opposite diagonal")
	_expect(await _wait_until(func(): return form.opening_left() > 1.65, 330), kind + " gives a full recovery window")
	_expect(not form._charged_lane.has_area() and form._live.is_empty() and form._marks.is_empty(),
		kind + " clears its hazards before the exposed core can be approached")
	await _wait(0.20)
	var right := boss.melee_target(boss.position)
	_expect(boss.projectile_reaches(right, 4.5) and not boss.projectile_reaches(right + Vector2(60, 0), 4.5),
		kind + " counter hit region aligns with the exposed point")
	hunter.position = Vector2(right.x - 25.0, boss.position.y)
	hunter.velocity = Vector2.ZERO
	_expect(stage._opening_strip.is_visible_in_tree() and form.opening_fraction() > 0 and form.opening_fraction() < 1,
		kind+" boss HUD counts down the actual exposed-core interval")
	_shield_counter(hunter,boss,right)
	var hp := boss.hp
	_aim(right)
	hunter._attack_with_weapon(right)
	await _wait(0.31)
	_expect(boss.hp < hp, kind + " can be punished with a normal melee strike")
	hunter.trigger_weapon_swap()
	hunter.position = Vector2(right.x + 80.0, boss.position.y)
	hunter.velocity = Vector2.ZERO
	hp = boss.hp
	_aim(right)
	hunter._attack_with_weapon(right)
	await _wait(0.46)
	_expect(boss.hp < hp, kind + " can also be punished with a normal ranged strike")
	hunter.trigger_weapon_swap()
	if kind == "boss_warden":
		_expect(await _wait_until(func(): return form._move_index == 1 and form.beat == 1, 390), "After the altar breaks, a single pillar is still announced")
		_expect(not form._has_echo and await _wait_until(func(): return form.beat == 3 or form._move_index==2,145) and form.beat == 3 and form.opening_left()>2.10, "One destroyed totem skips the next echo and extends the counter")
		var last_totem: ShootableProp = boss._active_boss_nodes[0]
		while is_instance_valid(last_totem) and not last_totem.hit_once: last_totem.on_shot_hit()
		_expect(boss._active_boss_nodes.is_empty(), "Both altar totems can be broken during the second form")
		form._move_index = 1
		form._arm_move()
		_expect(not form._has_echo and form._marks[0].box.size.x == 48.0 and await _wait_until(func(): return form.opening_left()>2.30,105),
			"No totems leave only a narrow central cast followed by the longest opening")
	elif kind == "mini_crimson_duke":
		var moves = preload("res://scripts/combat/arena_final_form.gd").Move
		_expect(form._choose_finish(moves.MOON_HEW,Vector2(form._body_x(),0)) == moves.LOW_SWEEP,"Close on the ground baits the low sweep")
		_expect(form._choose_finish(moves.MOON_HEW,Vector2(100,-76)) == moves.FALLING_ROSE,"High platforms bait a vertical finish")
		for high in [false,true]:
			hunter.position = boss.position + Vector2(form._body_x()+55,-80 if high else 0)
			form._move_index = 1
			form._arm_move()
			var region: Rect2 = form._marks[0].box
			_expect((region.size.y > 200.0 if high else region.size.y < 40.0) and region.has_point(form._focus-Vector2(0,14)),
				"Committed duke finish and target position have matching geometry")
			hunter.position.x -= 100
			await _wait(0.26)
			_expect(not form._marks[0].fired and form._marks[0].box==region and form._regalia.rig.gesture==(&"plunge" if high else &"sweep"),
				"Moving after the telegraph cannot rotate or drag the finish")
			_expect(await _wait_until(func(): return form._marks[0].fired,55), "Duke releases on the marked tick")
			_expect(await _wait_until(func(): return form.opening_left()>1.7,90), "Alternate finish leads to an actual opening")
	elif kind == "mini_spider_queen":
		var moves = preload("res://scripts/combat/arena_final_form.gd").Move
		hunter.velocity = Vector2(105,0)
		_expect(form._choose_finish(moves.LEG_STAMPS,Vector2(50,-82)) == moves.LEG_STAMPS,"A sprint baits alternating stabs at the handoff")
		hunter.velocity = Vector2.ZERO
		_expect(form._choose_finish(moves.LEG_STAMPS,Vector2(50,-82)) == moves.PINCER,"The spider can switch to a double pincer after the teaching round")
		hunter.position = boss.position + Vector2(45,0)
		form._move_index = 1
		form._arm_move()
		_expect(form._marks.size()==2 and not form._marks[0].box.intersects(form._marks[1].box)
			and not form._marks[0].contains(form._focus) and not form._marks[1].contains(form._focus),"Pincer leaves an escape pocket between its tips")
		_expect(await _wait_until(func(): return form._marks.size()==3,100) and form._marks[0].fired and form._marks[1].fired
			and not form._marks[2].fired and form._marks[2].delay-form.elapsed>=.5,"Pincer arms a fresh, delayed stab only after the double impact")
		_expect(await _wait_until(func(): return form.opening_left()>1.65,100) and form._live.is_empty(),"Pincer clears its scattered projectiles before recovery")
		hunter.position = stage.feet(20)
		form._move_index = 1
		form._arm_move()
		var cover: Rect2 = form._shelf_above(form._focus-Vector2(0,14))
		var leg_x: float = form._marks[0].box.get_center().x
		_expect(cover.has_area() and (is_equal_approx(leg_x,cover.position.x) or is_equal_approx(leg_x,cover.end.x))
			and form._shots.is_empty(),"A sheltered chase commits to one shelf edge and leaves the other free")


func _exercise_rooted_form(raid: AbyssRaidScene, boss: CaveEnemy) -> void:
	var stage := raid._arena
	var hunter := raid.player
	_expect(boss.max_hp == roundi(stage.base_hp * 0.40), "Fungal shell starts with the first health pool")
	boss._arm_arena_hazard(hunter.position.x, 1)
	boss.take_ballistic_hit(10000, 0.0, 6, Vector2.ZERO, false, false)
	_expect(boss.hp == 1 and not stage.cleared, "Lethal shell damage transitions without dropping boss loot")
	_expect(await _wait_until(func(): return is_instance_valid(boss.arena_form), 100), "Fungal shell bursts into the rooted form")
	if not is_instance_valid(boss.arena_form): return
	var form := boss.arena_form
	var anchor := boss.position
	var floor_y := float(stage.floor_row() * TileWorld.TILE_SIZE)
	_expect(boss.hp == boss.max_hp and boss.max_hp == roundi(stage.base_hp * 0.60) and boss.boss_phase == 2,
		"Rooted form starts with its full independent health pool")
	_expect(stage._phase_two_bar.visible and not stage._bar.visible and stage.phase_two_art.get_height() >= 180,
		"Rooted form shows the second bar and half-screen artwork")
	_expect(raid.story_banner._active and "反击两侧菌核" in raid.story_banner._text_lbl.text,
		"Rooted transformation explains the upcoming counter without promising a shell-heal interruption")
	await _check_morph(raid, boss)
	var tiers := {}
	for shelf in stage.shelves:
		tiers[shelf.y] = true
	_expect(tiers.has(2) and tiers.has(5) and tiers.has(10) and tiers.has(12), "Fungal room has low, middle and high brick routes")
	# The low shelf to the left used to shelter the hunter through every spore wave.
	hunter.position = stage.feet(24)
	hunter.velocity = Vector2.ZERO
	hunter._invuln_timer = 0.0
	var start_hp := GameState.hp
	_expect(await _wait_until(func(): return form.beat == 1, 90), "Rain locks a shelter before spores start to fall")
	var shelf: Rect2 = form._rain_shelf
	var drip_y := shelf.end.y + 1.0
	var width_is_marked: bool = form._shelf_drips.size() >= 4 and shelf.has_area()
	for droplet: Vector2 in form._shelf_drips:
		var start: Vector2 = form.to_global(Vector2(droplet.x, drip_y))
		var stop := stage.world.arena_platform_contact(start, form.to_global(Vector2(droplet.x, 0.0)))
		var forecast: Vector2 = Vector2(droplet.x, 0.0) if stop == Vector2.INF else form.to_local(stop)
		width_is_marked = width_is_marked and forecast.is_equal_approx(droplet) and droplet.y > drip_y
	_expect(width_is_marked and shelf.size.x == 5.0 * TileWorld.TILE_SIZE, "Drips warn across the whole shelter and stop at the next platform")
	_expect(await _wait_until(func(): return form.beat == 2 and form.volley_count == 4, 160), "Spore rain fires four staggered rows")
	_check_barrage(hunter, boss)
	_expect(GameState.hp < start_hp, "Staying under the same low shelf takes damage from the forecast drips")

	var protected := false
	for row in form._rain_rows:
		for droplet: Vector2 in row:
			if droplet.y < -40.0:
				var at := form.to_global(droplet)
				var clipped := stage.world.arena_platform_contact(at - Vector2(0, 15), at + Vector2(0, 8))
				if clipped.is_equal_approx(at):
					protected = true
					break
	_expect(protected, "Rain forecasts terminate at real brick shelter")
	_expect(await _wait_until(func(): return form.beat == 3, 150) and form._root_ledge.has_area(),
		"The root warning identifies a brick ledge as well as the ground")
	_expect(form._root_ledge.has_point(shelf.get_center() + Vector2(0, 12))
		and form._root_ledge.has_point(shelf.get_center() - Vector2(0, 19)),
		"The root forecast covers both faces of the targeted shelf")
	_expect(await _wait_until(func(): return form.beat == 4, 110), "Roots sweep while the ledge is marked")
	hunter.position = Vector2(anchor.x + 122.0, floor_y)
	hunter.velocity = Vector2.ZERO
	_expect(await _wait_until(func(): return form.beat == 5, 120), "Orbital fan locks an aim after the root wave")
	var victim := form.to_local(hunter.position - Vector2(0, 16))
	var threatens_floor := false
	for plan in form._fan_rows[0]:
		for point: Vector2 in plan.preview:
			if point.distance_to(victim) <= 11.0:
				threatens_floor = true
				break
	_expect(threatens_floor, "A fan trajectory crosses the previously safe floor")
	var gap_clear := true
	for row: Array in form._fan_rows:
		for plan in row:
			for point: Vector2 in plan.preview:
				if form._counter_gap.has_point(point): gap_clear = false
	_expect(gap_clear and form._counter_gap.has_area() and absf(form._counter_gap.get_center().x - victim.x) <= 75.0,
		"The dense fan leaves a signposted landing lane reachable from the current flank")
	var first_row: Array = form._fan_rows[0]
	var first_path = first_row.front()
	_expect(not is_zero_approx(first_path.curve) and signf(first_path.curve) != signf(form._fan_rows[1][0].curve),
		"Adjacent orbital volleys curve in opposite directions")
	_expect(await _wait_until(func(): return form.opening_left() > 1.5, 300), "Spore fan gives way to a full core opening")
	await get_tree().process_frame
	_expect("菌核外露" in stage._caption.text, "The boss bar identifies the live core opening")
	_expect(boss.position == anchor and is_equal_approx(anchor.y, floor_y), "Tower stays rooted on the arena floor through its volleys")
	var left := boss.melee_target(anchor - Vector2(80, 18))
	var right := boss.melee_target(anchor + Vector2(80, -18))
	_expect(left.x < anchor.x and right.x > anchor.x and not boss.projectile_reaches(anchor - Vector2(0, 100), 4.5)
		and boss.projectile_reaches(left, 4.5) and boss.projectile_reaches(right, 4.5), "Projectile hit regions match the two visible cores")
	hunter.position = Vector2(left.x - 36, floor_y)
	hunter.velocity = Vector2.ZERO
	_expect(stage._opening_strip.is_visible_in_tree() and form.opening_fraction() > 0.0 and form.opening_fraction() <= 1,
		"Fungal core countdown shares the actual phase timer")
	_shield_counter(hunter,boss,left)
	var health := boss.hp
	_aim(left)
	hunter._attack_with_weapon(left)
	await _wait(0.34)
	_expect(boss.hp < health, "Melee attacks damage the open left core from the floor")
	hunter.trigger_weapon_swap()
	hunter.position = Vector2(right.x + 88, floor_y)
	hunter.velocity = Vector2.ZERO
	health = boss.hp
	var mag := int(GameState.primary_mag.count)
	var facing_away := hunter.position + Vector2(120.0, -19)
	_aim(facing_away)
	hunter.facing = 1
	hunter.rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	hunter._attack_with_weapon(right)
	_expect(hunter.facing == -1 and hunter.rig.facing == -1 and hunter.rig.get_muzzle_global_pos().x < hunter.global_position.x,
		"A ranged shot turns the hunter and muzzle toward a target on the other side")
	await _wait(0.05)
	_expect(hunter.facing == -1 and hunter.rig.facing == -1,
		"The release finishes on the shot side even when the aim has already moved away")
	await _wait(0.37)
	_expect(GameState.primary_mag.count < mag and boss.hp < health, "Ranged attacks damage the open right core after swapping")
	hunter.trigger_weapon_swap()


func _exercise_area(raid: AbyssRaidScene, boss: CaveEnemy) -> void:
	var center := raid._arena.feet(raid._arena.room_tiles.x * 0.5)
	var previous := get_tree().get_nodes_in_group("arena_boss_hazard")
	boss._arm_arena_hazard(center.x, 3)
	var fields := get_tree().get_nodes_in_group("arena_boss_hazard").filter(func(node): return node not in previous)
	_expect(fields.size() == 3, boss.kind + " can mark three distinct sections of the arena")
	if fields.is_empty(): return
	var mark := fields[0] as Node2D
	_expect(mark.threatens(center) and not mark.threatens(center + Vector2(mark.radius + 8.0, 0)),
		boss.kind + " uses an identical radius for the warning and the active area")
	_expect(await _wait_until(func(): return mark.remaining <= 0.0, 100),
		boss.kind + " resolves after its telegraph")
	_expect(boss._arena_recovery_left > 0.60, boss.kind + " leaves time to counter after the area attack")
	if boss.kind == "mini_fungal_colossus":
		_expect(mark.threatens(center), "The first bloom leaves a poisonous cloud")
		_expect(await _wait_until(func(): return not is_instance_valid(mark) or not mark.threatens(center), 65),
			"The spore cloud clears after its second pulse")
	else:
		_expect(not mark.threatens(center), boss.kind + " has a single release")


func _exercise_grapple(raid: AbyssRaidScene, stage: BossArena) -> void:
	var hunter := raid.player
	var hooks := stage.world.grapple_anchors
	_expect(hooks.size() >= 9, stage.boss_kind + " offers a chain of grapple anchors")
	var chosen: Vector2i
	if stage.grapple_points.is_empty():
		var upper: Vector3i = stage.shelves.filter(func(shelf: Vector3i): return shelf.y >= 10).front()
		chosen = Vector2i(upper.x, stage.floor_row() - upper.y)
	else:
		var first := stage.grapple_points[0]
		chosen = Vector2i(first.x, stage.floor_row() - clampi(first.y - 2, 4, 6))
	var target := stage.world.grapple_target(chosen)
	var top := float(chosen.y * TileWorld.TILE_SIZE)
	_expect(stage.world.is_grapple_surface(chosen) and stage.world.is_platform(chosen.x, chosen.y)
		and not stage.world.is_solid(chosen.x, chosen.y - 1) and not stage.world.is_solid(chosen.x, chosen.y + 1),
		stage.boss_kind + " upper anchor is a one-way brick platform with open space above and below")

	hunter.release_grapple()
	hunter.position = stage.feet(4)
	hunter.velocity = Vector2.ZERO
	var ledge := Vector2(target.x, top)
	var down := Projectile.spawn(stage.fighters, stage.world, ledge - Vector2(0, 12), Vector2(0, 230),
		1, 0.0, Color.WHITE, false, 0, 0, false, 0, 0.0, 0.0)
	var up := Projectile.spawn(stage.fighters, stage.world, ledge + Vector2(0, 12), Vector2(0, -230),
		1, 0.0, Color.WHITE, false, 0, 0, false, 0, 0.0, 0.0)
	down.blocked_by_arena_platform = true
	up.blocked_by_arena_platform = true
	var down_ref: WeakRef = weakref(down)
	_expect(await _wait_until(func(): return down_ref.get_ref() == null, 12)
		and is_instance_valid(up) and up.global_position.y < top,
		stage.boss_kind + " brick platform intercepts downward projectiles and lets upward shots through")
	if is_instance_valid(up): up.queue_free()

	hunter.position = stage.feet(7)
	hunter.velocity = Vector2.ZERO
	hunter.toggle_grapple(target)
	_expect(await _wait_until(func(): return hunter.grapple_active, 42)
		and hunter._grapple_enemy == null and hunter.grapple_tip.is_equal_approx(target),
		stage.boss_kind + " hunter latches onto the visible brick surface")
	_expect(await _wait_until(func(): return hunter.position.y < minf(top + 31.0, stage.feet(7).y - 40.0), 66),
		stage.boss_kind + " anchor actually pulls the hunter above a ground wave")
	_key(KEY_SPACE, true)
	await _wait(0.31)
	_key(KEY_SPACE, false)
	_expect(await _wait_until(func(): return hunter.is_on_floor() and absf(hunter.position.y - top) < 5.0, 65),
		stage.boss_kind + " hunter can jump through the ledge and land on top")
	hunter.release_grapple()

	var shelf := stage.shelves.front() as Vector3i
	var shelf_x := shelf.x + floori(shelf.z * 0.5)
	var low_top := stage.feet(shelf_x, shelf.y)
	hunter.position = stage.feet(shelf_x)
	hunter.velocity = Vector2.ZERO
	await _wait(0.12)
	_key(KEY_SPACE, true)
	await _wait(0.36)
	_key(KEY_SPACE, false)
	_expect(await _wait_until(func(): return hunter.is_on_floor() and absf(hunter.position.y - low_top.y) < 5.0, 35),
		stage.boss_kind + " hunter can leap onto the low brick route without a hook")


func _collect_and_leave(raid: AbyssRaidScene, kind: String, stages_completed: int) -> void:
	var stage := raid._arena
	var boss := stage.boss
	if is_instance_valid(boss):
		boss.hp = 1
		var hunter := raid.player
		var side := signf(hunter.position.x - boss.position.x)
		await _walk_toward(hunter, boss.position.x + side * 25.0, 13.0, 95)
		if is_instance_valid(boss):
			if hunter.position.distance_to(boss.position) > 53.0:
				hunter.position = boss.position + Vector2(side * 30.0, 0)
			_aim(boss.position - Vector2(0,18))
			hunter._attack_with_weapon(boss.position - Vector2(0,18))
		if not await _wait_until(func(): return stage.cleared, 40) and is_instance_valid(stage.boss):
			stage.boss.take_ballistic_hit(20, 15.0, 6, Vector2.ZERO, false, false)
	_expect(await _wait_until(func(): return stage.cleared and not is_instance_valid(stage.boss)), kind + " victory clears the room")
	stage.light_actor()
	_expect(stage.world._actor_lights.is_empty(),kind + " clears only the moving lights on defeat")
	_expect(raid.kills_count == stages_completed and stage.chests.size() == 1, kind + " credits one kill and one searchable bag")
	var bag := stage.chests[0]
	var red_id: String = raid.BOSS_RED_REWARDS[kind]
	var red: ItemInstance
	for item: ItemInstance in bag.container.items:
		if item.def_id == red_id: red = item
	var before := GameState.count_carried_item(red_id)
	_expect(not stage.fighters.get_children().any(func(n): return n is WorldDrop),kind+" no loose treasure")
	_expect(red != null and not red.searched and not red.treasure_revealed and red.raid_count == 1 and GameState.discovered_mobs.has(kind),
		kind + " first kill seals a red in the shared reward bag")
	raid.player.position = bag.pos
	raid.player.velocity = Vector2.ZERO
	await _wait(0.08)
	_interact()
	_expect(raid.loot_modal.visible and raid.loot_modal.container_inv == bag.container, kind + " opens the actual reward bag")
	if raid.loot_modal.visible:
		for item: ItemInstance in bag.container.items:
			if not item.searched:
				raid.loot_modal._process(raid.loot_modal._search_dur + 0.05)
		_expect(red != null and red.treasure_revealed and raid.loot_modal.treasure_card.item_id == red_id and GameState.count_carried_item(red_id) == before,kind+" appraisal precedes collection")
		if red != null:
			raid.loot_modal._transfer_revealed(red)
			_expect(GameState.count_carried_item(red_id) == before + 1,kind+" red transfers from bag")
		raid.loot_modal._on_take_all_revealed()
		await _wait(0.25)
		raid.loot_modal.close_modal()
	_expect(stage.exits.size() == int(kind == "boss_warden"), kind + " has the correct victory exits")
	raid.player.position = stage.feet(4)
	raid.player.velocity = Vector2.ZERO
	await _wait(0.08)
	_interact()
	_expect(await _wait_until(func(): return raid._arena == null and not raid._arena_switching), kind + " returns to the original mine")
	_expect(absf(raid.player.position.x - raid._boss_gates[kind].pos.x) <= 25.0, kind + " returns to its own doorway")


func _run() -> void:
	var tree := get_tree()
	if reparent_test_runner(): await tree.process_frame
	SaveSystem.save_path = "user://boss_arena_flow_%d.json" % OS.get_process_id()
	AudioManager.muted = DisplayServer.get_name() == "headless"
	if _stage_limit.is_empty(): await _test_locked_gate()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	GameState.gold = 4000
	GameState.prepare_night_raid(460541, "abyss")
	tree.change_scene_to_packed(MINE)
	if not await _wait_until(func(): return tree.current_scene is AbyssRaidScene):
		_expect(false, "Could not load the production raid scene")
		_finish()
		return
	var raid := tree.current_scene as AbyssRaidScene
	if not _capture_root.is_empty() and DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_frame)
	var world := raid.tile_world
	var equipped := raid.player
	var original_chests := raid.chests
	world.blocks_mined_count = 17
	_expect(raid._boss_gates.size() == 4 and not raid.entity_layer.get_children().any(func(n): return n is CaveEnemy and n.is_boss()), "Four gates and no open-mine boss actors")
	var completed := 0
	for kind: String in DUEL_GEAR:
		if not _stage_limit.is_empty() and _stage_limit != kind: continue
		var zoom_key := InputEventKey.new()
		zoom_key.keycode = KEY_Z
		zoom_key.pressed = true
		var test_zoom := kind == "mini_fungal_colossus" and DisplayServer.get_name()=="headless"
		if test_zoom:
			raid._unhandled_input(zoom_key)
			_expect(raid.cam.zoom == TileWorld.WORLD_ZOOM,"Z leaves standard mine framing unchanged")
		_equip_test_kit(kind)
		_start_capture(kind)
		var hp := GameState.hp
		var pack := GameState.backpack
		var secondary := GameState.secondary_mag.duplicate()
		var time_before := raid.raid_time_left
		if not await _enter(raid, kind, kind == "mini_fungal_colossus"):
			_expect(false, "Portal could not switch to " + kind)
			_finish()
			return
		var stage := raid._arena
		if test_zoom:
			raid._unhandled_input(zoom_key)
			_expect(raid.cam.zoom==Vector2.ONE,"Arena keeps its own framing")
		_expect(raid.player == equipped and raid.tile_world != world and stage.world == equipped.tile_world and not world.is_inside_tree(),
			kind + " has separate terrain and the same player")
		_expect(GameState.hp == hp and GameState.backpack == pack and GameState.secondary_mag == secondary
			and raid.raid_time_left > time_before - 0.35, kind + " preserves the loadout and stops the clock for the handoff")
		var remaining := raid.raid_time_left
		var initial_gap := absf(stage.boss.position.x - raid.player.position.x)
		await _wait(0.35)
		_expect(absf(stage.boss.position.x - raid.player.position.x) < initial_gap - 14.0,
			kind + " actively closes on the hunter after entry")
		var loot_rng := RandomNumberGenerator.new()
		loot_rng.seed = 17
		_expect(raid._roll_boss_red(kind, loot_rng, 0.0) == raid.BOSS_RED_REWARDS[kind],
			kind + " first kill guarantees red without a luck bonus")
		_expect(raid.raid_time_left < remaining and raid._nearby_interaction(stage.feet(4)).kind != "boss_return", kind + " runs the clock and locks the door while alive")
		var boss := stage.boss
		stage.light_actor()
		_expect(stage.world._actor_lights.size() == 3 and world._actor_lights.is_empty(),
			kind + " mobile lighting stays in the arena")
		_expect(stage.room_tiles.x >= 54 and stage.shelves.size() >= 2, kind + " has room and high routes for kiting")
		_expect(boss.hp >= roundi(stage.base_hp * (0.40 if stage.phase_two_art != null else 1.0)) and boss.contact_dmg == stage.contact_damage and boss._arena_body_height > 40.0
			and boss._spr.texture == stage.boss_frames and stage.illustration != null, kind + " uses the stronger custom body and stage art")
		# Deterministic coverage of the full attack catalogue, including windows that a QA
		# sequence intentionally waits inside. A separate case verifies lethal room damage.
		raid.player._invuln_timer = 35.0
		await _practice_opening(raid, boss, kind)
		await _check_footwork(boss)
		await _strike_from_both_ranges(raid, boss, kind)
		await _exercise_area(raid, boss)
		await _exercise_mechanic(raid, boss, kind)
		await _exercise_grapple(raid, stage)
		completed += 1
		await _collect_and_leave(raid, kind, completed)
		if test_zoom:
			_expect(raid.cam.zoom==TileWorld.WORLD_ZOOM,"Restore standard view on return")
			var stick := InputEventJoypadButton.new()
			stick.button_index = JOY_BUTTON_RIGHT_STICK
			stick.pressed = true
			raid._unhandled_input(stick)
		_expect(raid.tile_world == world and raid.chests == original_chests and raid.cam.zoom == TileWorld.WORLD_ZOOM,
			kind + " restores mine terrain, original chest inventory and exploration zoom")
		_capture_folder = ""
		var cleared: BossArena = stage
		_expect(await _enter(raid, kind) and raid._arena == cleared and cleared.cleared and not is_instance_valid(cleared.boss)
			and cleared.chests.size() == 1 and raid.kills_count == completed, kind + " re-entry cannot respawn a boss or duplicate loot")
		if kind == "boss_warden" and _stage_limit.is_empty():
			var altar := stage.exits[0]
			raid.player.position = altar.pos
			await _wait(0.08)
			_interact()
			_expect(altar.active, "The arena altar uses the standard extraction countdown")
			var day := GameState.day
			_expect(await _wait_until(func(): return tree.current_scene != null and tree.current_scene.scene_file_path == ESTATE, 460),
				"Extraction from the Warden arena reaches the estate")
			_expect(GameState.day == day + 1 and GameState.last_raid_report.get("extracted",false) and GameState.last_raid_report.kills == 4 and GameState.last_raid_report.blocks_mined == 17,
				"The Warden altar settles the same raid exactly once")
			_check_red_repeats()
			if DisplayServer.get_name() == "headless": await _test_lethal_room_damage()
			break
		raid.player.position = cleared.feet(4)
		await _wait(0.08)
		_interact()
		_expect(await _wait_until(func(): return raid._arena == null and not raid._arena_switching), kind + " can leave a previously cleared room")
	_finish()


func _check_red_repeats() -> void:
	var saved := SaveSystem._read_state(SaveSystem.save_path)
	_expect(not saved.is_empty() and SaveSystem.load_game(), "Saved arena clear history reloads with the return")
	_expect(GameState.count_carried_item(AbyssRaidScene.BOSS_RED_REWARDS.boss_warden) == 1,
		"The first Warden red travels home and survives loading the settlement")
	var scratch := AbyssRaidScene.new()
	for kind in AbyssRaidScene.BOSS_RED_REWARDS:
		_expect(GameState.discovered_mobs.has(kind), kind + " defeat persists across save and load")
		var rng := RandomNumberGenerator.new()
		var control := RandomNumberGenerator.new()
		rng.seed = 20827
		control.seed = 20827
		var correct := true
		var reds := 0
		for i in 1024:
			var item := scratch._roll_boss_red(kind, rng, 1.0)
			var expected := control.randf() < AbyssRaidScene.BOSS_REPEAT_RED_CHANCE
			if not item.is_empty(): reds += 1
			correct = correct and (not item.is_empty()) == expected
		_expect(correct and reds > 0 and reds < 1024, kind + " repeat drops follow the ordinary luck-weighted roll")
	var legacy := saved.duplicate(true)
	legacy.erase("discovered_mobs")
	GameState.load_save_dict(legacy)
	_expect(GameState.discovered_mobs.is_empty(), "Old saves without the codex do not inherit another run's kills")
	GameState.load_save_dict(saved)
	scratch.free()


func _test_locked_gate() -> void:
	var tree := get_tree()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	_expect(not RaidRoutes.quote("abyss", 9999, 9999).ok, "A large wallet and powerful gear cannot open early deep access")
	GameState.prepare_night_raid(460541, "shallow")
	tree.change_scene_to_packed(MINE)
	if not await _wait_until(func(): return tree.current_scene is AbyssRaidScene):
		_expect(false, "Could not load the new-player gate case")
		return
	var raid := tree.current_scene as AbyssRaidScene
	for kind: String in DUEL_GEAR:
		var gate: Dictionary = raid._boss_gates[kind]
		raid.player.position = gate.pos
		raid.player.velocity = Vector2.ZERO
		var target := raid._nearby_interaction(gate.pos - Vector2(0,14))
		_expect(target.kind == "boss_gate" and raid._interaction_hint(target,1.0).contains(str(RaidRoutes.BOSS_OPEN_DAY[kind])),
			kind + " tells a new player when the gate opens")
		_interact()
		await _wait(0.03)
		_expect(raid._arena == null and not raid._arena_switching, kind + " cannot appear on the first day")


func _test_lethal_room_damage() -> void:
	var tree := get_tree()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.mini_spider_queen
	GameState.prepare_night_raid(460541, "shallow")
	GameState.safe_box.add_item_auto("relic_abyss_core", 1)
	tree.change_scene_to_packed(MINE)
	if not await _wait_until(func(): return tree.current_scene is AbyssRaidScene):
		_expect(false, "Could not load the lethal room case")
		return
	var raid := tree.current_scene as AbyssRaidScene
	if not await _enter(raid, "mini_spider_queen"):
		_expect(false, "Could not enter the lethal room case")
		return
	GameState.hp = 1
	raid.player._invuln_timer = 0.0
	raid.player.take_ballistic_damage(250, 100.0, 6, Vector2.ZERO, "织影蛛后", raid._arena.boss)
	_expect(await _wait_until(func(): return tree.current_scene is HomesteadScene), "Lethal arena damage returns to the estate")
	_expect(GameState.day == int(RaidRoutes.BOSS_OPEN_DAY.mini_spider_queen) + 1 and not GameState.last_raid_report.get("extracted",true)
		and GameState.safe_box.count_def("relic_abyss_core") == 1, "The loss receipt keeps safe-box inventory and advances exactly one day")
	_expect(not GameState.discovered_mobs.has("mini_spider_queen"), "Entering and losing without a kill keeps the first-kill reward")


func reparent_test_runner() -> bool:
	if get_parent() == get_tree().root: return false
	reparent(get_tree().root)
	return true


func _finish() -> void:
	print("BOSS ARENA FLOW | %d checks | %d failures" % [_checks,_failures])
	get_tree().quit(int(_failures > 0))
