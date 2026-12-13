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
		if OS.get_environment("LAF_BOSS_OVERLAP") == "1":
			if not await _overlap(boss):
				push_error("Missing overlap frame for " + kind)
				AudioManager.quit_game(1)
				return
			await raid._switch_boss_space()
			continue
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
		if OS.get_environment("LAF_BOSS_VARIANTS") == "1":
			await _variants(boss)
		await raid._switch_boss_space()
	raid.queue_free()
	await get_tree().process_frame
	SaveSystem.delete_save()
	AudioManager.quit_game()


# Hold the same spot through the old body's exit, the first targeted hit
# and the counter. Use the actual phase clock, never a fixed capture frame.
func _overlap(boss: CaveEnemy) -> bool:
	var kind := boss.kind
	var fungal := kind == "mini_fungal_colossus"
	var at := Vector2(boss.arena_bounds.get_center().x + (50.0 if fungal else 0.0), boss.arena_bounds.end.y)
	hunter.position = at
	hunter.velocity = Vector2.ZERO
	boss.position = at
	boss.velocity = Vector2.ZERO
	boss.take_ballistic_hit(10000,0.0,6,Vector2.ZERO,false,false)
	var frames := 0
	for i in 650:
		await get_tree().physics_frame
		if not is_instance_valid(boss.arena_form): continue
		var form := boss.arena_form
		var shot := ""
		match frames:
			0:
				if form.beat == 0 and form.elapsed >= 0.18: shot = "shell"
			1:
				if form.beat == 0 and form.elapsed >= 0.69: shot = "morph"
			2:
				if fungal:
					if form.beat == form.Beat.ROOT_WARNING and form.elapsed >= 0.22: shot = "warning"
				elif form.beat == form.Beat.WINDUP and form._move_index == 1 and form.elapsed >= 0.07:
					shot = "warning"
			3:
				if fungal and form.beat == form.Beat.ROOT_SWEEP and form.elapsed >= 0.12:
					shot = "impact"
				elif not fungal and form.beat == form.Beat.ACTIVE and not form._marks.is_empty() and form._marks[0].fired:
					shot = "impact"
			4:
				if form.opening_left() > 0.0 and form.elapsed >= 0.30:
					hunter.position = form.core_near(hunter.position) + Vector2(0,19)
					hunter.velocity = Vector2.ZERO
					shot = "core"
		if shot.is_empty(): continue
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		if frame.save_png(out.path_join(kind+"-"+shot+".png")) != OK: return false
		frames += 1
		if frames == 5:
			await get_tree().create_timer(0.42).timeout
			print("BOSS OVERLAP | ",kind," | ",frames," frames")
			return true
	return false


# Direct only the setup. The production move planner, physics, camera and
# artwork perform all windups, releases and follow-up locks.
func _variants(boss: CaveEnemy) -> void:
	var form := boss.arena_form
	var kind := boss.kind
	if kind in ["mini_spider_queen","mini_crimson_duke"]:
		var setups := [Vector2(68,0)] if kind == "mini_spider_queen" else [Vector2(68,0),Vector2(-50,-90)]
		for at: Vector2 in setups:
			form._clear_shots()
			form.cycle = 1
			form._move_index = 1
			hunter.position = boss.position + Vector2(form._body_x() + at.x,at.y)
			hunter.velocity = Vector2.ZERO
			form._arm_move()
			form._pose_art()
			var name_tag := str(form._regalia.rig.gesture)
			print("Variant ",name_tag," ",form.caption())
			await _shot(name_tag+"-ready",form._duration - .11)
			await _shot(name_tag+"-strike",.20)
			if name_tag == "pinch": await _shot(name_tag+"-echo",.80)
	elif kind == "boss_warden":
		for node: ShootableProp in boss._active_boss_nodes.duplicate():
			while is_instance_valid(node) and not node.hit_once: node.on_shot_hit()
		form._move_index = 1
		form._arm_move()
		await _shot("single-storm",form._duration + .055)
		await _shot("broken-altar",.71)
	elif kind == "mini_fungal_colossus":
		form.clear_spores()
		form._enter_beat(form.Beat.ROOT_WARNING)
		await _shot("root-stamp",.79)
	boss.hp = 1
	boss.take_ballistic_hit(10000,0.0,6,Vector2.ZERO,false,false)
	await _shot(kind+"-defeat",.38)
