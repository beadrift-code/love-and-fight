extends Node
## Four staged transformations in the actual arena scenes. Only the test hunter is invulnerable.
const CAST := ["mini_spider_queen","mini_fungal_colossus","mini_crimson_duke","boss_warden"]
var out := OS.get_environment("LAF_BOSS_CAST")

var hunter: PlayerSide

func _physics_process(_delta: float) -> void:
	if is_instance_valid(hunter): hunter._invuln_timer = 0.18

func _shot(label: String, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label+".png"))

func _ready() -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.save_path = "user://boss_showcase_%d.json" % OS.get_process_id()
	AudioManager.muted = false
	AudioManager.set_volumes(1.0,0.5,0.92,false)
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	seed(45033)
	GameState.prepare_night_raid(460541,"abyss")
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	raid.cam.position_smoothing_enabled = false
	await get_tree().process_frame
	for kind in CAST:
		await raid._switch_boss_space(raid._boss_gates[kind])
		var stage := raid._arena
		var boss := stage.boss
		raid.player.position = stage.feet(stage.room_tiles.x*0.5-8)
		hunter = raid.player
		var aim := InputEventMouseMotion.new()
		aim.position = get_viewport().get_canvas_transform()*boss.global_position
		get_viewport().push_input(aim,true)
		await _shot(kind+"-arrival",0.75)
		await _shot(kind+"-first",0.75)
		await _shot(kind+"-step",0.63)
		await _shot(kind+"-relocate",0.87)
		await _shot(kind+"-strike",0.72)
		boss.take_ballistic_hit(10000,0.0,6,Vector2.ZERO,false,false)
		for i in 320:
			if is_instance_valid(boss.arena_form): break
			await get_tree().physics_frame
		if not is_instance_valid(boss.arena_form):
			push_error("Transformation failed: "+kind)
			AudioManager.quit_game(1)
			return
		await _shot(kind+"-morph",0.85)
		await _shot(kind+"-second",0.60)
		await _shot(kind+"-warning",0.25)
		await _shot(kind+"-cast",0.75)
		await _shot(kind+"-follow",0.69)
		# Continue through the second attack and the exposed core.
		await _shot(kind+"-counter",0.62)
		await _shot(kind+"-impact",0.44)
		await _shot(kind+"-echo",0.52)
		await _shot(kind+"-core",1.26 if kind=="mini_fungal_colossus" else 0.79)
		await raid._switch_boss_space()
	raid.queue_free()
	await get_tree().process_frame
	SaveSystem.delete_save()
	AudioManager.quit_game()
