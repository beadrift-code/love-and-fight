extends "res://tests/bell_journey.gd"
## Real campaign copies only. Never give the driver supplies, damage or progress.
var chief_shot := false
var report_shot := false

func _physics_process(dt: float) -> void:
	super(dt)
	if not film: return
	if not chief_shot and is_instance_valid(raid) and raid.city!=null:
		var chief: CaveEnemy=raid.city.convoy.captain
		if is_instance_valid(chief) and chief.scavenger.shout>.6 and chief.visible:
			chief_shot=true
			await capture("chief")

func capture(label: String) -> void:
	await super(label)
	if not label.begins_with("report") or report_shot: return
	report_shot=true
	if not is_instance_valid(home): return
	var report=home.report_modal
	if is_instance_valid(report) and report.visible and report._details_button.is_visible_in_tree():
		report._details_button.button_pressed=true
		await frames(56)
		await super("ledger")

func campaign() -> void:
	await enter("crypt")
	var city=raid.city
	if city==null: await fail("closed")
	var route := OS.get_environment("BELL_ROUTE")
	var cash := GameState.gold
	var day := GameState.day
	var cart=city.convoy
	var fee: int=cart.price()
	trace("begin %s cash %d standing %s destination %s" % [route,cash,GameState.bell_pacts,cart.destination])
	await walk(city.gate.x)
	await tap(KEY_E)
	await frames(48)
	if not city.inside: await fail("gate")
	await walk(city.foot(96).x)
	await capture("wagon")
	await frames(27)
	if route in ["trade","rob","betray"]:
		await tap(KEY_E)
		await frames(45)
		if not cart.counter.visible: await fail("wagon stop")
		await capture("offer")
		if route=="rob":
			await press(cart.counter.rob)
			await frames(38)
			await press(cart.counter.rob)
			await frames(30)
			await fight(260)
			await walk(city.foot(96).x)
			await search()
			if not cart.ledger.events.has("劫车") or GameState.gold!=cash: await fail("raid shipment")
			await advance(city.foot(128).x)
		else:
			await press(cart.counter.buy)
			if not cart.travel_pass or GameState.gold!=cash-fee: await fail("contract")
			await frames(32)
	if route=="trade":
		for i in 3200:
			if not cart.active(): break
			var margin: float=cart.position.x-p.position.x
			if margin>90: steer(320.)
			elif margin<51: steer(0.)
			if i%300==0: trace("escort %s player%s along %.0f locked %s HP%d"%[cart.position/16,p.position/16,cart.escorted,p.controls_locked,GameState.hp])
			if i in [350,800,1150]: await capture("road%d"%i)
			if not cart.travel_pass or city.alarm: await fail("contract rejected")
			await frames(1)
		steer(0)
		await frames(64)
		if not cart.ledger.events.has("送达") or raid.kills_count>0: await fail("delivery")
		await walk(city.foot(247).x)
	elif route in ["stealth","rob"]:
		if route=="stealth": await walk(city.foot(128).x)
		await climb(108)
		await walk(city.foot(164).x)
		if route=="stealth":
			for i in 1220:
				if cart.can_divert(): break
				await frames(1)
			if not cart.can_divert(): await fail("missed chute")
			await frames(75)
			await capture("chute")
			await tap(KEY_E)
			await frames(45)
			if not cart.covert or city.alarm: await fail("covert")
			await search()
		await walk(city.foot(231).x)
		await climb(92)
		await walk(city.foot(247).x)
		if route=="stealth" and city.alarm: await fail("alarm")
	else:
		if route=="betray":
			await walk(city.foot(157).x)
			await search()
			if cart.travel_pass or not cart.broken: await fail("breach")
		for col in [130,147,159,170,180,190,205,218]:
			await advance(city.foot(col).x)
			trace("press %d hp%d kills%d" % [col,GameState.hp,raid.kills_count])
			if cart.routed: break
		if not cart.routed: await fail("captain escaped")
		var coffer := raid.chests.filter(func(s):return s.title=="鸦旗尉的印匣")
		if coffer.size()!=1: await fail("captain reward")
		await walk(coffer.front().pos.x)
		await frames(40)
		await capture("standard")
		await search()
		await advance(city.foot(247).x)
	var expected := GameState.bell_pacts.duplicate()
	trace("ledger %s HP%d kills%d" % [cart.ledger,GameState.hp,raid.kills_count])
	await leave()
	await frames(56)
	if not SaveSystem.load_game(): await fail("readback")
	if GameState.day!=day+1 or GameState.gold!=cash-100-(fee if route in ["trade","betray"] else 0): await fail("day or cash")
	if GameState.bell_pacts!=expected: await fail("standing readback")
	trace("CARAVAN PASS %s cash %d standing %s" % [route,GameState.gold,GameState.bell_pacts])
