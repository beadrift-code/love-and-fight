extends "res://tests/expedition_flow.gd"
## Capture fixture only. Stage a rank promotion and the last conversation on an
## isolated save. After setup all chapter changes go through live controls.
const J := preload("res://scripts/data/lord_journal.gd")
const H := preload("res://scenes/world/homestead.tscn")
const M := preload("res://scenes/world/abyss_raid.tscn")
var home: HomesteadScene


func pause_frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func press_button(id: String) -> void:
	var b := home.lord_book.page.get_node_or_null(id) as Button
	if b==null or b.disabled:
		push_error("Unavailable "+id)
		get_tree().quit(1)
		return
	var point := b.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	get_viewport().push_input(motion,true)
	await pause_frames(6)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.pressed=down
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		get_viewport().push_input(event,true)
		await pause_frames(4)


func _run() -> void:
	SaveSystem.save_path="user://lord_reel_%d.json"%OS.get_process_id()
	GameState.reset_new_game()
	GameState.dismiss_guide()
	GameState.prologue_seen=true
	GameState.day=27
	GameState.guide_state.seen_hints.append("pacing_day_27")
	GameState.journal.steps={"smith":5,"steward":10,"vivian":7,"gatehouse":7,"auction":5,"furniture":7,"alchemy":6}
	GameState.journal.choices={}
	GameState.girls_state.vivian.affection=528
	GameState.girls_state.vivian.status="settled"
	GameState.girls_state.vivian.lair_idx=1
	GameState.lair_rooms[1].resident_id="vivian"
	GameState.talk_to_girl("vivian")
	J.earn("site:5")
	J.pin("smith")
	home=H.instantiate()
	add_child(home)
	await pause_frames(42)
	_tap_key(KEY_J)
	await pause_frames(46)
	await press_button("Claim")
	_check(J.steps("smith")==6,"Fourth rank by live input")
	await pause_frames(55)
	await press_button("Tab1")
	await pause_frames(56)
	await press_button("Exhibit")
	await pause_frames(34)
	await press_button("Confirm")
	_check(J.ending("vivian")!="","Public ending by live input")
	await pause_frames(57)
	await press_button("Tab2")
	await pause_frames(36)
	await press_button("Track")
	_check(J.tracking()=="survey","Tracking through the book")
	await pause_frames(28)
	_tap_key(KEY_ESCAPE)
	await pause_frames(72)
	home.queue_free()
	GameState.prepare_night_raid(460541)
	var raid := M.instantiate() as AbyssRaidScene
	add_child(raid)
	await pause_frames(22)
	_move_key(KEY_D,true)
	await pause_frames(38)
	_move_key(KEY_D,false)
	await pause_frames(22)
	_check(raid.hud._trail_panel.visible,"Field trail")
	print("JOURNAL REEL | %d checks | %d failures" % [_checks,_failures])
	SaveSystem.delete_save()
	AudioManager.quit_game(1 if _failures else 0)
