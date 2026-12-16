extends Node
## Fast 3-shot visual preview capture for the upgraded Daytime Victorian Estate.

func _shot(dir_path: String, label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir_path.path_join(label + ".png"))


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_warning("estate_visual_preview requires a windowed renderer to capture PNGs.")
		get_tree().quit()
		return
	var out := OS.get_environment("LAF_ESTATE_PREVIEW")
	if out.is_empty():
		out = ProjectSettings.globalize_path("res://docs/美术参考/白昼经营/visual_preview")
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.save_path = "user://estate_visual_preview_%d.json" % OS.get_process_id()
	AudioManager.muted = true
	seed(524)
	GameState.day = 3
	GameState.prologue_seen = true
	FirstDay.advance("done")
	var home := preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
	add_child(home)
	home.cam.position_smoothing_enabled = false
	var floor_y := float(home.GROUND_Y * 16)
	for shot in [
		["01_west_guildhall_forge", Vector2(26.0 * 16.0, floor_y)],
		["02_market_street", Vector2(45.0 * 16.0, floor_y)],
		["03_lords_house_courtyard", Vector2(99.0 * 16.0, floor_y)],
	]:
		home.player.position = shot[1]
		home.cam.force_update_scroll()
		await get_tree().create_timer(0.45).timeout
		await _shot(out, shot[0])
	home.queue_free()
	await get_tree().process_frame
	SaveSystem.delete_save()
	AudioManager.quit_game(0)
