extends "res://tests/counter_ui_rehearsal.gd"
## Exercise actual button input, audio cues and dismissal with isolated copies.
const Reveal:=preload("res://scripts/ui/clock_reveal.gd")

func _hold(frames: int)->void:
	for i in frames: await get_tree().process_frame


func _ready()->void:
	SaveSystem.save_path="user://clock_ui_%d.json"%OS.get_process_id()
	AudioManager.set_volumes(1.,.42,.96,false)
	AudioManager.muted=false
	for row in [[63,1,false],[63,2,false],[63,2,true],[63,3,true],[66,3,true],[69,3,true]]:
		await _reveal(row[0],row[1],row[2])
	SaveSystem.delete_save()
	print("CLOCK BEATS | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)


func _reveal(day:int,grade:int,marked:bool)->void:
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.guide_state.story={"stage":"done"}
	GameState.business.facilities={"clock":1}
	GameState.day=day
	GameState.gold=1000
	var job:=EstateBusiness.exhibit(day)
	for k in range(1,2000):
		var f:=ItemInstance.Finish.roll(k,day,job.output)
		if f.grade==grade and f.mark==marked:
			GameState.patron_seed=k
			break
	GameState.stash.clear()
	for id in [job.part,job.mate]: GameState.stash.add_item_auto(id,1)
	var home:=preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
	add_child(home)
	await _hold(10)
	var bench:=home.workbench_modal
	bench.open_facility("clock")
	await _hold(14)
	var button:=bench.find_child("RestoreCurio",true,false) as Button
	var short:=grade==2 and marked
	AudioManager.reduce_flash=short
	for cue in ["latch","glass","seal"]: AudioManager._last_play_ms.erase("sfx_clock_"+cue)
	await _click(button)
	await _hold(2)
	var overlay:=bench._panel.get_parent().get_child(-1) as Reveal
	_check(overlay!=null,"successful repair opens the reveal")
	if overlay==null:
		home.queue_free()
		return
	print("REVEAL ",day," ",grade," ",marked," at ",Engine.get_process_frames())
	_check(overlay.finish.grade==grade and overlay.finish.mark==marked and overlay.quiet==short,"art matches receipt")
	var skip:=day==66 and marked
	if skip:
		while overlay.elapsed<.31: await _hold(1)
		_key(KEY_ENTER)
		await _hold(3)
		_check(is_instance_valid(overlay) and overlay.visible and overlay.elapsed>Reveal.ETCH,"First confirmation holds the inscription")
		await _hold(20)
		_key(KEY_ENTER)
	elif short:
		while overlay.elapsed<.72: await _hold(1)
		_key(KEY_ESCAPE)
	else:
		while is_instance_valid(overlay) and overlay.elapsed<5.: await _hold(1)
	await _hold(6)
	_check(not is_instance_valid(overlay) and bench.visible,"return to work order")
	_check(AudioManager._last_play_ms.has("sfx_clock_latch")==(not skip),"mechanical strike")
	_check(AudioManager._last_play_ms.has("sfx_clock_glass")== (grade>1 and not short and not skip),"fine chime")
	_check(AudioManager._last_play_ms.has("sfx_clock_seal")== (marked and not short),"seal chime")
	_check(SaveSystem.load_game() and GameState.gold==1000-int(job.price) and GameState.count_all_owned(job.output)==1,"one charge and one item")
	_check(not EstateBusiness.restore_curio(day).is_empty(),"cannot replay a receipt")
	AudioManager.reduce_flash=false
	home.queue_free()
	await _hold(3)
