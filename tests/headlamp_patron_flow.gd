extends "res://tests/expedition_flow.gd"

const MINE := preload("res://scenes/world/abyss_raid.tscn")
const Patron := preload("res://scripts/ui/counter_patron_bust.gd")


func _run() -> void:
	await _test_headlamp()
	_test_collars()
	print("HEADLAMP PATRON FLOW | %d checks | %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures else 0)


func _test_headlamp() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.equip_item_by_id("helmet", "helm_t1_miner")
	GameState.prepare_night_raid(460541)
	var raid := MINE.instantiate() as AbyssRaidScene
	add_child(raid)
	var hunter := raid.player
	var rig := hunter.rig
	raid._carve_rect(19, 24, 28, 9, TileWorld.BG_CAVE_ROCK)
	for x in range(19, 47):
		raid.tile_world.set_tile(x, 33, TileWorld.T_MOSS_COBBLE)
	hunter.set_physics_process(false)
	hunter.position = Vector2(33.5, 33) * TileWorld.TILE_SIZE
	raid.cam.position_smoothing_enabled = false
	raid.cam.force_update_scroll()
	raid.story_banner.hide()
	hunter.set_hotbar_slot(1)

	for side in [-1, 1]:
		# Point the mining tool backwards while the painted head faces forwards.
		rig.update_rig(0.0, CharacterRig.AnimState.IDLE, side, 0.0 if side == -1 else PI, false, false)
		var direction := rig.headlamp_direction()
		var lens := rig.get_lamp_origin(false)
		_check(direction.is_equal_approx(Vector2(side, 0)), "Headlamp points where the painted head faces")
		_check(signf(lens.x - hunter.position.x) == side and lens.y < hunter.position.y - 35.0, "Lens mirrors at the brow")
		var idle_lens := lens
		rig._set_pose(CharacterRig.Pose.KNEEL)
		_check(is_equal_approx(rig.get_lamp_origin(false).y, idle_lens.y + 8.0), "Lamp follows the lower lens in the kneeling frame")
		rig._set_pose(CharacterRig.Pose.IDLE)
		await _capture("helmet-left.png" if side < 0 else "helmet-right.png")
		var wall_cell := raid.tile_world.world_to_tile(lens + direction * 32.0)
		raid.tile_world.set_tile(wall_cell.x, wall_cell.y, TileWorld.T_STONE)
		var reach := raid.atmosphere._headlamp_reach(lens, direction, 120.0)
		_check(reach > 0.0 and reach < 36.0, "Cave wall stops the beam")
		raid.tile_world.set_tile(wall_cell.x, wall_cell.y, TileWorld.T_EMPTY)

	hunter.set_hotbar_slot(2)
	rig.update_rig(0.0, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	_check(rig.get_lamp_origin(false).distance_to(rig.get_lamp_origin(true)) > 10.0, "Hand torch and helmet lens are separate emitters")
	await _capture("helmet-and-torch.png")
	GameState.equip_item_by_id("helmet", "helm_iron_sallet")
	_check(rig.headlamp_strength() > 0.4, "The iron mining helmet has a focused beam")
	GameState.equip_item_by_id("helmet", "helm_abyss_crown")
	_check(is_zero_approx(rig.headlamp_strength()) and GameState.get_helmet_light_bonus() > 0.7, "Night-vision crown keeps ambient light without a physical lens")
	raid.queue_free()
	await get_tree().process_frame


func _test_collars() -> void:
	var bust := Patron.new()
	add_child(bust)
	for face in Patron.FACE_NECK_ROWS.size():
		for coat in Patron.COAT_COLLARS.size():
			for build in [-2, 2]:
				bust.dress({"face": face, "coat": coat, "build": build, "dye": 0, "fastener": 2})
				var neck := Vector2(128, Patron.FACE_NECK_ROWS[face]) + bust._head.get_rect().position
				var collar: Vector2 = Patron.COAT_COLLARS[coat] + bust._coat.get_rect().position
				var error := bust._head.to_global(neck).distance_to(bust._coat.to_global(collar))
				_check(error <= 0.72, "Face %d joins coat %d on the same output pixel" % [face, coat])
	bust.queue_free()
