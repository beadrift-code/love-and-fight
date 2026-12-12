extends Node
## Deterministic capture in the playable rescue gallery. Uses a separate save.
func _ready() -> void:
	var out := OS.get_environment("LAF_GALLERY_OUTPUT")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.save_path = "user://gallery_showcase_%d.json" % OS.get_process_id()
	var record := OS.get_cmdline_args().has("--write-movie")
	AudioManager.muted = false
	AudioManager.set_volumes(1.0,0.55,0.9,false)
	seed(524)
	FirstDay.start()
	FirstDay.finish_dialogue("briefing")
	GameState.swap_primary_secondary_weapons()
	if OS.get_environment("LAF_RELIC") == "1":
		GameState.equip_item_by_id("primary","wpn_sword_t6_sovereign",true)
	GameState.begin_deployment("shallow")
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	var player := raid.player
	raid.cam.position_smoothing_enabled = false
	player.global_position = Vector2(96.5*16,11*16)
	player.set_hotbar_slot(0)
	if OS.get_environment("LAF_CAVERN_CAST") == "1":
		# Optional lineup test. Let the original AI and combat cues run at game speed.
		for actor in raid.entity_layer.get_children():
			if actor is CaveEnemy: actor.queue_free()
		CaveEnemy.spawn(raid.entity_layer,raid.tile_world,player.position+Vector2(-90,0),"cave_spider")
		CaveEnemy.spawn(raid.entity_layer,raid.tile_world,player.position+Vector2(-40,-45),"bat")
		CaveEnemy.spawn(raid.entity_layer,raid.tile_world,player.position+Vector2(38,16),"spore_bomber")
		for n in 66:
			await RenderingServer.frame_post_draw
			if n in [2,10,16,20,26,32,40,52,65]:
				get_viewport().get_texture().get_image().save_png(out.path_join("cast-%02d.png" % n))
		SaveSystem.delete_save()
		AudioManager.quit_game()
		return
	var movie := OS.get_environment("LAF_MOVIE") == "1"
	for n in 254:
		if n == 18 or n == 46 or n == 73:
			player._attack_with_weapon(player.global_position+Vector2(80,-21))
		if n == 98: _walk(true)
		if player.global_position.x >= 114*16 and Input.is_key_pressed(KEY_D): _walk(false)
		await RenderingServer.frame_post_draw
		if (movie and not record) or n in [15,22,24,26,28,30,32,50,53,55,80,84,88,126,210,250]:
			get_viewport().get_texture().get_image().save_png(out.path_join("%03d.png" % n))
	SaveSystem.delete_save()
	AudioManager.quit_game()


func _walk(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.pressed = pressed
	Input.parse_input_event(key)
