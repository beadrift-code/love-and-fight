extends "res://tests/journal_playthrough.gd"
## Run from an empty private save folder, through the first voluntary return.
var _last_draw := -1

func _process(delta: float) -> void:
	if not film or DisplayServer.get_name()=="headless": return
	if _last_draw==Engine.get_frames_drawn(): RenderingServer.force_draw(false,delta)
	_last_draw=Engine.get_frames_drawn()


func _run() -> void:
	if FileAccess.file_exists(folder.path_join("campaign.json")):
		await fail("fresh slot required")
		return
	await super._run()


func campaign() -> void:
	await frames(120)
	await pin("vivian")
	await shallow()
	if GameState.day != 3 or J.steps("vivian") == 0: await fail("return")
	note("free_return")
	await frames(90)


func talk() -> void:
	if not film:
		await super.talk()
		return
	for i in 28:
		if not is_instance_valid(home) or not home.story_modal.visible: break
		await frames(64)
		home.story_modal._advance()
		await frames(5)


func press(btn) -> void:
	if is_instance_valid(home) and btn==home.departure_modal._launch:
		var lift := home.departure_modal
		var route := lift._selected_route
		await frames(50)
		lift._open_loadout()
		await frames(75)
		home.workbench_modal.close_modal()
		await frames(55)
		if lift._selected_route!=route or lift._launch.disabled: await fail("route lost")
		trace("loadout returned to "+route)
	elif is_instance_valid(home) and btn==home.report_modal._store:
		if not home.report_modal._sell.disabled:
			home.report_modal._sell.grab_focus()
			await frames(76)
		btn.grab_focus()
		await frames(32)
	elif film and is_instance_valid(home):
		await frames(34)
	await super.press(btn)


func search() -> void:
	# A miner may be pushed off the lip or still finishing a swing.
	await fight()
	for i in 24:
		if p._melee_phase==PlayerSide.MeleePhase.NONE and p.reload_timer<=0: break
		await frames(2)
	await super.search()
