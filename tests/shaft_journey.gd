extends "res://tests/journal_playthrough.gd"
## A private copy of a post-rescue save. Mouse hit tests go through the viewport.
var _last_draw := -1

func _process(delta: float) -> void:
	if not film or DisplayServer.get_name()=="headless": return
	if _last_draw==Engine.get_frames_drawn(): RenderingServer.force_draw(false,delta)
	_last_draw=Engine.get_frames_drawn()


func _point(at: Vector2,click: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=at
	motion.relative=Vector2(4,0)
	get_viewport().push_input(motion,true)
	await frames(25)
	if not click: return
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=at
		event.pressed=down
		event.button_index=MOUSE_BUTTON_LEFT
		get_viewport().push_input(event,true)
		await frames(7)


func campaign() -> void:
	await street(home.STREET.SHAFT_X,"raid_elevator")
	var lift := home.departure_modal
	await frames(45)
	var start := GameState.gold
	for id: String in ["shallow","abyss","crypt"]:
		var b: Button=lift._buttons[id]
		if id=="crypt" and b.disabled: await fail("crypt unavailable")
		var at: Vector2=lift._routes.global_position+lift.Chart.STOPS[id][2].get_center()
		await _point(at,id!="abyss")
		await frames(54)
		if lift._preview_id!=id or GameState.gold!=start: await fail("incorrect preview "+id)
		if id!="abyss" and lift._selected_route!=id: await fail("landmark "+id)
		await capture("dispatch-"+id)
	var fee := int(GameState.departure_quote("crypt").fee)
	await _point(lift._launch.get_global_rect().get_center(),true)
	if is_instance_valid(home): await talk()
	for i in 200:
		if get_tree().current_scene is AbyssRaidScene: break
		await frames(1)
	if not get_tree().current_scene is AbyssRaidScene or GameState.raid_route!="crypt" or GameState.gold!=start-fee:
		await fail("destination or fare")
	raid=get_tree().current_scene
	p=raid.player
	trace("arrived crypt, paid %d"%fee)
	await frames(105)
