extends "res://tests/journal_playthrough.gd"
## Use a copy of a post-tutorial campaign. No forced hits, teleports or timer edits.
var _last_draw := -1

func _process(delta: float) -> void:
	if not film or DisplayServer.get_name()=="headless": return
	if _last_draw==Engine.get_frames_drawn(): RenderingServer.force_draw(false,delta)
	_last_draw=Engine.get_frames_drawn()


func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame


func campaign() -> void:
	if GameState.day<2: await fail("post-tutorial save required")
	if home.report_modal.visible and not GameState.last_raid_report.get("extracted",true):
		await _inspect_receipt()
		return
	await enter("shallow")
	p.damage_received.connect(func(damage: int, cause: String): trace("hit %d %s HP%d"%[damage,cause,GameState.hp]))
	await rope(28.7)
	await rope(27.3)
	await walk(72*16)
	await search()
	await mine_ore(TileWorld.T_ORE_COPPER,5)
	await tap(KEY_TAB)
	var inv := raid.inv_modal
	if not inv.visible: await fail("pack")
	var loot := GameState.backpack.items.duplicate()
	loot.sort_custom(func(a,b):return a.unit_value()>b.unit_value())
	for item in loot:
		if item.raid_count==0: continue
		var spot := GameState.safe_box.find_spot_for(item)
		if not spot.ok or spot.rot!=item.rotated: continue
		inv._bp_view._handle_left_click(item.gx,item.gy)
		await frames(18)
		inv._sb_view._handle_left_click(spot.x,spot.y)
		trace("secured "+item.def_id)
		await frames(32)
		break
	await tap(KEY_TAB)
	await walk(80.5*16)
	await rope(34.7)
	await rope(33.3)
	# Risk another gallery instead of retreating to the signal. Do not heal.
	var climbing := false
	for i in 4500:
		if not is_instance_valid(raid) or raid.raid_finished: break
		if p.position.y>35.3*16: climbing=true
		if p.position.y<33.5*16: climbing=false
		key(KEY_W,climbing)
		if climbing:
			steer(80.5*16-p.position.x)
		else:
			var mob=threat(245)
			var target := 103.0*16 if i%500<300 else 84.0*16
			if mob!=null: target=clampf(mob.position.x,83*16,115*16)
			steer(target-p.position.x)
			if p.is_on_floor() and absf(p.velocity.x)<1 and mob==null and i%60==5: key(KEY_SPACE,true)
		if i%60==9: key(KEY_SPACE,false)
		await frames(1)
	key(KEY_W,false)
	steer(0)
	key(KEY_SPACE,false)
	# A generated gallery may have no more reachable hostiles. Continue to
	# natural dawn without modifying the clock, damage, or save.
	if is_instance_valid(raid) and not raid.raid_finished:
		trace("survived gallery, staying until dawn")
		for i in ceili((raid.raid_time_left+60.0)*Engine.physics_ticks_per_second):
			if not is_instance_valid(raid) or raid.raid_finished: break
			await frames(1)
	if is_instance_valid(raid) and not raid.raid_finished: await fail("survived dawn")
	while not get_tree().current_scene is HomesteadScene: await frames(1)
	home=get_tree().current_scene
	p=home.player
	await _inspect_receipt()


func _inspect_receipt() -> void:
	await frames(140)
	var slip := home.report_modal
	if not slip.visible or GameState.last_raid_report.get("extracted",true): await fail("missing loss receipt")
	trace("loss "+str(GameState.last_raid_report))
	await capture("loss")
	for path in ["LostGrid","KeptGrid"]:
		var grid := slip.find_child(path,true,false)
		if not grid: continue
		for i in mini(3,grid.get_child_count()):
			grid.get_child(i).grab_focus()
			await frames(45)
		await capture(path)
	await frames(58)
	note("failure")
