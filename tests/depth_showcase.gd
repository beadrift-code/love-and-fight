extends Node
## Same procedural mine and camera on all runs. No edits to the terrain or its lighting.
func _ready() -> void:
	var out := OS.get_environment("LAF_ART_OUTPUT")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.save_path = "user://depth_showcase_%d.json" % OS.get_process_id()
	AudioManager.muted = true
	GameState.reset_new_game()
	GameState.dismiss_guide()
	seed(202699)
	GameState.prepare_night_raid(202699)
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	raid.cam.position_smoothing_enabled = false
	raid.player.set_hotbar_slot(2)
	var points := {"shaft":raid.player.position, "shallow":Vector2(72,29)*16}
	points["entry_6m"] = Vector2(80.5,14.1)*16
	# Stand in a real tunnel on the same depth as the tester, without a torch.
	for x in range(80,15,-1):
		if not raid.tile_world.is_solid(x,53) and not raid.tile_world.is_solid(x,54) and not raid.tile_world.is_solid(x,55):
			points["tunnel_47m"] = Vector2(x+.5,55.1)*16
			break
	for chest in raid.chests:
		if chest.cat not in ["high", "locked_safe", "puzzle_vault"]: continue
		var tier := raid._depth_tier_for_ty(int(chest.pos.y/16))
		var key := "vault%d" % tier
		if not points.has(key): points[key] = chest.pos - Vector2(24,0)
	for label in points:
		raid.player.set_hotbar_slot(0 if label in ["entry_6m","tunnel_47m"] else 2)
		raid.player.set_physics_process(label not in ["entry_6m","tunnel_47m"])
		raid.player.position = points[label]
		raid.player.velocity = Vector2.ZERO
		raid.cam.reset_smoothing()
		raid._update_terraria_cave_lighting()
		for n in 6: await RenderingServer.frame_post_draw
		print(label," ",raid.player.position)
		get_viewport().get_texture().get_image().save_png(out.path_join(label+".png"))
	SaveSystem.delete_save()
	AudioManager.quit_game()
