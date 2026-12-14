extends "res://tests/journal_playthrough.gd"
## Run against a copy of a post-tutorial campaign on a crypt opening night.
func _process(delta: float) -> void:
	if film and DisplayServer.get_name()!="headless" and Engine.get_frames_drawn()==_drawn:
		RenderingServer.force_draw(false,delta)
	_drawn=Engine.get_frames_drawn()
var _drawn := -1
var _hook_photo := false

func _physics_process(_dt: float) -> void:
	if not film or _hook_photo or not is_instance_valid(raid) or raid.city==null or not raid.city.inside: return
	for guard in raid.tile_world.rivals:
		if not is_instance_valid(guard) or not guard.visible: continue
		var actor=guard.scavenger
		if actor._line.is_finite() and actor._line_time>.34:
			_hook_photo=true
			await capture("grapple")
			return

func sell_return() -> bool:
	return false

func climb(row: int) -> void:
	var up := p.position.y>row*16
	var button := KEY_W if up else KEY_S
	key(button,true)
	if not up: await tap(KEY_SPACE)
	for i in 220:
		var gap := p.position.y-row*16
		if (gap< -1 if up else gap> -1): break
		await frames(1)
	key(button,false)
	await frames(18)
	trace("climbed "+str(p.position/16))
	if absf(p.position.y-row*16)>5: await fail("climb")

func campaign() -> void:
	await enter("crypt")
	if raid.city==null: await fail("closed on this night")
	var district=raid.city
	var day := GameState.day
	var balance := GameState.gold
	await walk(district.gate.x)
	await tap(KEY_E)
	await frames(45)
	if not district.inside: await fail("entry")
	var route := OS.get_environment("BELL_ROUTE")
	var stops := [32,56,68,89,112,135,149,158,169,179,188,203,209,216,229,247,257,279,290,279,247]
	if route=="cellar": stops=[56,68,128,231,298,270,247]
	if route=="drain": stops=[56,128,137,164,190,231,247]
	elif route=="roof": stops=[56,112,144,146,169,179,203,216,247]
	for x in stops:
		var destination: Vector2=district.foot(x)
		await advance(destination.x)
		trace("bell %d hp%d kills%d alarm%s"%( [x,GameState.hp,raid.kills_count,district.alarm]))
		if x in [32,56,112,135,149,158,179,209,247]: await capture("city%d"%x)
		if x in [32,56]: await frames(56)
		if x==68:
			await tap(KEY_E)
			await frames(36)
			var stall=district.stall
			if not stall.visible or not p.controls_locked: await fail("counter")
			await press(stall.slots[2])
			await frames(48)
			await capture("stall")
			if route!="cellar": await press(stall.slots[1])
			await frames(50)
			await press(stall.confirm)
			await frames(42)
			if GameState.gold!=balance-(495 if route=="cellar" else 145): await fail("price")
			await tap(KEY_E)
			await frames(15)
			if stall.visible or p.controls_locked: await fail("counter close")
		if x in [89,179,279] and not district.stock[x].opened:
			if raid._nearby_interaction(p.position-Vector2(0,14)).kind=="chest": await search()
		if x==298:
			await tap(KEY_E)
			if district.stock[298].locked: await fail("cellar")
			await frames(74)
			await fight(270)
			await walk(district.foot(298).x)
			await capture("cellar")
			await search()
		if route=="cellar" and x in [128,270]: await climb(108 if p.position.y<100*16 else 92)
		if route=="drain" and x in [128,231]: await climb(108 if x==128 else 92)
		if route=="roof" and x==144:
			await climb(77)
			await tap(KEY_E)
			if not district.silenced: await fail("bell cord")
		if x==290: await capture("chapel")
		if x==164: await capture("drain")
		if x==146: await capture("roof")
	await fight()
	await walk(district.foot(247).x)
	if district.alarm!=(route==""): await fail("unexpected alarm")
	var events := {}
	for e in raid.rivals.history:
		if e.crew==district.WATCH: events[e.event]=events.get(e.event,0)+1
	if route=="" and (events.get("perched",0)<1 or events.get("bolt",0)<1): await fail("no elevated attack")
	trace("watch "+str(events))
	trace("camp alarms %s cut %s" % [district.alarm,district.silenced])
	await leave()
	await frames(96)
	if GameState.day!=day+1 or GameState.gold!=balance-100-(145 if route=="" else (495 if route=="cellar" else 0)): await fail("exit fare")
	trace("BELL CITY PASS")

func advance(x: float) -> void:
	for i in 900:
		if not is_instance_valid(p): await fail("lost")
		var dx: float=x-p.position.x
		if threat(222):
			steer(0)
			await frames(12)
			if raid.city.speech.visible: await capture("guard%d"%raid.kills_count)
			await fight(249)
		elif absf(dx)<4 and absf(p.velocity.x)<55:
			break
		else: steer(dx)
		await frames(1)
	steer(0)
	await frames(6)
	if absf(p.position.x-x)>20: await fail("street blocked "+str(p.position/16))

