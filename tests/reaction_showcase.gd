extends Node
const Reaction := preload("res://scripts/world/resident_reaction.gd")
## Staged visit and handoff on a throwaway save, with optional Godot movie capture.
var out := OS.get_environment("LAF_REACTION")
var failures := 0

func _check(ok: bool, what: String) -> void:
	if ok: return
	failures += 1
	push_error(what)

func _shot(label: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label+".png"))

func _ready() -> void:
	await get_tree().process_frame
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.save_path = "user://react_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.day = 3
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.girls_state.vivian.status = "visiting"
	GameState.stash.add_item_auto("gift_blood_wine",1)
	var home := preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
	add_child(home)
	home.cam.position_smoothing_enabled = false
	var visitor: Sprite2D = home._girl_ai.vivian.spr
	var response := visitor.get_node("Reaction") as Reaction
	home.player.position = visitor.position+Vector2(-38,27)
	await _shot("hello",.45)
	_check(response.near and visitor.flip_h and visitor.frame == 5,"Visitor greets and turns toward the hunter")
	await _shot("idle",.75)
	_check(not response.visible,"Greeting does not repeat while nearby")
	home.cam.zoom = Vector2(2.0,2.0)
	home.romance_modal.open_for_girl("vivian")
	await _shot("chat",1.1)
	home.romance_modal._set_mode(1)
	await _shot("choices",.7)
	home.romance_modal._on_gift("gift_blood_wine")
	await _shot("offer",.26)
	_check(not response.visible,"Wait for the gift to reach the visitor")
	await _shot("joy",.56)
	_check(response.visible and response.mood==response.Mood.DELIGHT and home.romance_modal.current_expr==2,"Favorite response and portrait")
	await _shot("thanks",1.34)
	_check(not response.visible and is_zero_approx(home.romance_modal._portrait_rect.rotation),"Expression settles")
	home.romance_modal.close_modal()
	home.queue_free()
	await get_tree().process_frame
	SaveSystem.delete_save()
	print("VISIT | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)
