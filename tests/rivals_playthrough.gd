extends "res://tests/journal_playthrough.gd"
## Exercise the live descent from a private save, using the same inputs as the
## journal run. No position, inventory, clock, enemy or task writes.
var _observed := 0
var _landed := false
var _returned := -1

func _physics_process(_dt: float) -> void:
	if GameState.last_raid_report.get("extracted",false): _returned = int(GameState.last_raid_report.day_completed)
	if not is_instance_valid(raid) or raid.raid_finished or raid.rivals==null:
		_observed = 0
		_landed = false
		return
	if not _landed:
		for plan in raid.rivals.routes:
			trace("route %d %s to %s at %.1fs"%[plan.role,plan.origin/16,plan.site.pos/16,plan.time])
		_landed = true
	while _observed<raid.rivals.history.size():
		var row: Dictionary = raid.rivals.history[_observed]
		trace("rival %d %s at %s uid %d"%[row.crew,row.event,row.pos/16,row.uid])
		_observed+=1

func campaign() -> void:
	var runs := maxi(1,int(OS.get_environment("LAF_RUNS")))
	var careful := OS.get_environment("LAF_SLOW")=="1"
	var listen := OS.get_environment("LAF_SLOW") in ["2","3"]
	var wait_frames := 840 if OS.get_environment("LAF_SLOW")=="3" else 510
	for i in runs:
		if home.lord_book.visible: await tap(KEY_J)
		await enter("shallow")
		var day := GameState.day
		if (day<4)!=(raid.rivals==null): await fail("unexpected encounter schedule")
		await rope(28.7)
		await rope(27.3)
		await walk(72*16)
		await capture("west"+str(day))
		await search()
		if careful:
			await tap(KEY_L)
			await capture("shutter"+str(day))
			await frames(365)
			await tap(KEY_L)
		await walk(80.5*16)
		await rope(34.7)
		await capture("crossing"+str(day))
		await rope(33.3)
		if listen:
			await walk(81.7*16)
			await tap(KEY_L)
			for tick in wait_frames:
				if threat(60)!=null:
					await fight(82.0)
					break
				if tick%100==0: await capture("stakeout%d_%d"%[day,tick])
				await frames(1)
			await tap(KEY_L)
			if absf(p.position.y/16-35)>1.2:
				await rope(34.7)
				await rope(33.3)
		await walk(88*16)
		await fight()
		await capture("east"+str(day))
		await walk(88*16)
		await search()
		await walk(80.5*16)
		await rope(40.6)
		await walk(79.3*16)
		await frames(24)
		await leave()
		if GameState.day!=day+1 or _returned!=day:
			await fail("uncommitted return")
