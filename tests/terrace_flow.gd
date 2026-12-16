extends "res://tests/counter_ui_rehearsal.gd"
## For recording, set LAF_TERRACE_ENTRY to the expert grow checkpoint from
## verify_second_season.py --terrace-capture. All transactions use a private copy.
const Project := preload("res://scripts/data/estate_terrace.gd")
const Balcony := preload("res://scripts/ui/terrace_modal.gd")
var room: Balcony
var estate: HomesteadScene
var recording := false
var headless := false
var pointer: Control
var down := false


func _ready() -> void:
	SaveSystem.save_path="user://roof_test_%d.json"%OS.get_process_id()
	headless=DisplayServer.get_name()=="headless"
	var path := OS.get_environment("LAF_TERRACE_ENTRY")
	recording=not path.is_empty()
	if recording:
		var dest := ProjectSettings.globalize_path(SaveSystem.save_path)
		_check(DirAccess.copy_absolute(path,dest)==OK and SaveSystem.load_game(),"load recording copy")
		_check(GameState.day==57 and GameState.last_raid_report.is_empty() and Project.book().is_empty(),"normal day 57")
	else:
		_guardrails()
		_setup()
	if failures: return _done()
	AudioManager.set_volumes(.86,.44,.92,false)
	AudioManager.muted=false
	estate=preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	estate.cam.position_smoothing_enabled=false
	if not headless: _cursor()
	await _frames(43)
	_check(estate._nearest_hotspot.get("kind")=="terrace","reachable at the west arch")
	if failures: return _done()
	await _snap_if("01-home")
	_key(KEY_E)
	await _frames(5)
	room=estate.workbench_modal.terrace
	_check(room!=null and room.visible and not estate.workbench_modal._panel.visible,"open from street")
	if failures: return _done()
	await _snap_if("02-preview")
	var before := GameState.gold
	var target := EstateBusiness.current_tax_target()
	var goods := JSON.stringify(GameState.to_save_dict().stash)
	print("TERRACE START ",GameState.day," coins ",before," tax ",target," works ",room._ids.size())
	await _frames(29)
	if not recording:
		await _tap(room._build)
		_check(not Project.built("garden") and before==GameState.gold,"cancel early")
	for i in 3:
		if i>0:
			await _tap(room._sites[i])
			await _frames(21)
		_check(room.selected==i and not room._build.disabled,"build button %d"%i)
		if failures: return _done()
		await _tap(room._build,25)
		_check(Project.built(Project.IDS[i]),"commit by holding project %d"%i)
		if failures: return _done()
		await _frames(43)
		await _snap_if("0%d-built"%(3+2*i))
		await _tap(room._action)
		await _frames(16)
		if i==1:
			_check(room._gallery.visible,"shelf opens")
			await _snap_if("06-shelf")
			await _frames(24)
			var first := room._shelf.get_node("Plate0") as Button
			await _tap(first)
			_check(Project.book().get("cabinet","")==room._ids[0],"facsimile selected")
			await _frames(30)
			var clock_index := room._ids.find("find_choir_lark")
			if recording and clock_index>0 and clock_index<12:
				await _tap(room._action)
				await _frames(12)
				await _tap(room._shelf.get_node("Plate%d"%clock_index))
				_check(Project.book().get("cabinet","")=="find_choir_lark","display actual clock discovery")
				await _frames(26)
		if i==0:
			_check(not Project.book().get("garden","").is_empty(),"invitation")
			if not recording:
				var words := room._quote.text
				await _tap(room._action)
				_check(room._quote.text!=words,"conversation changes without charging")
		if i==2:
			await _frames(25)
			await _tap(room._action)
			await _frames(26)
			_check(room.stage.sky==1 and room._party.visible,"second constellation")
		await _snap_if("0%d-use"%(4+2*i))
		await _frames(40)
	_check(GameState.gold==before-5400 and EstateBusiness.current_tax_target()==target,"cost without levy")
	_check(JSON.stringify(GameState.to_save_dict().stash)==goods,"no stock mutation")
	_check(not room._party.disabled,"lantern festival")
	await _tap(room._party)
	if pointer: pointer.hide()
	await _frames(98)
	await _snap_if("09-lights")
	_check(room.stage.clean and room.stage.festival>0,"lanterns in scenic mode")
	await _frames(155)
	_check(room.ui.visible,"return from lanterns")
	await _frames(10)
	_key(KEY_ESCAPE)
	await _frames(5)
	_check(not estate.workbench_modal.visible,"street escape")
	await _snap_if("10-exterior")
	await _frames(36)
	var state := Project.book().duplicate(true)
	_check(SaveSystem.load_game() and state==Project.book() and before-5400==GameState.gold,"choices survive reloading")
	if not recording: await _ledger()
	_done()


func _ledger() -> void:
	estate.workbench_modal.open_facility("")
	await _frames(5)
	var link := estate.workbench_modal._list_box.find_child("TerraceLink",true,false) as Button
	_check(link!=null and link.get_global_rect().end.y<=estate.workbench_modal._scroll.get_global_rect().end.y,"visible ledger shortcut")
	if not link: return
	await _tap(link)
	_check(room.visible and room.stage.plate!=null and room.stage.sky==1,"gallery from ledger")
	for lang in ["en","ja","zh_tw","zh"]:
		Loc.set_language(lang,false)
		await _frames(3)
		for i in 3:
			room._select(i)
			await _frames(2)
			_check(room._action.get_global_rect().end.x<=640 and room._money.get_global_rect().end.x<=room._clean.position.x,"localized controls "+lang)
	_key(KEY_ESCAPE)
	await _frames(3)
	_check(estate.workbench_modal.visible and estate.workbench_modal._panel.visible,"return to ledger")


func _setup() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.guide_state.story={"stage":"done"}
	GameState.dismiss_guide()
	GameState.day=38
	GameState.business.closed_season=30
	GameState.business.facilities={"clock":1}
	GameState.gold=12800
	GameState.discover_item("find_choir_lark")
	_check(SaveSystem.save_game(),"initial save")


func _guardrails() -> void:
	_setup()
	var before := GameState.gold
	GameState.day=30
	_check(not Project.commission("garden").is_empty() and GameState.gold==before,"first bill locked")
	GameState.day=38
	GameState.business.arrears=1
	_check(not Project.quote("garden").ok,"no buying in grace")
	GameState.business.erase("arrears")
	GameState.business.fees=65
	GameState.gold=EstateBusiness.current_tax_target()+1000+65+1200-1
	_check(not Project.quote("garden").ok and Project.quote("garden").short==1,"one coin short")
	GameState.gold+=1
	_check(Project.quote("garden").ok,"exact budget accepted")
	var path := SaveSystem.save_path
	SaveSystem.save_path="user://missing_terrace_%d/test.json"%OS.get_process_id()
	var start := GameState.gold
	_check(not Project.commission("garden").is_empty() and GameState.gold==start and Project.book().is_empty(),"bad disk rolls back")
	SaveSystem.save_path=path
	_check(Project.commission("garden").is_empty() and GameState.gold==Project.reserve(),"exact price charged")
	_check(not Project.commission("garden").is_empty() and GameState.gold==Project.reserve(),"no duplicate")
	_check(not Project.choose("garden","celine").is_empty(),"unknown resident")
	_check(not Project.choose("cabinet","find_choir_lark").is_empty(),"no unbuilt object")
	GameState.gold+=2000
	_check(Project.commission("cabinet").is_empty(),"partial build")
	_check(not Project.choose("cabinet","find_escapement_model").is_empty(),"no undiscovered objects")
	var broken := GameState.to_save_dict()
	broken.business.terrace.works.garden=GameState.day+1
	_check(not SaveSystem.Schema.valid(broken),"invalid purchase day")
	_check(SaveSystem.load_game() and Project.built("garden") and not Project.built("orrery"),"partial ownership reload")


func _frames(n: int) -> void:
	# Scripts specify timings in 24 fps capture frames.
	var elapsed := 0.0
	while elapsed + .00001 < n / 24.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _snap_if(key: String) -> void:
	if not headless: await _snap(key)


func _tap(control: Control, frames := 5) -> void:
	var pos := control.get_global_rect().get_center().round()
	if pointer:
		var a := pointer.position
		for i in 11:
			pointer.position=a.lerp(pos,smoothstep(0,10,i))
			_motion(pointer.position)
			await get_tree().process_frame
	_motion(pos)
	down=true
	if pointer: pointer.queue_redraw()
	_mouse(pos,true)
	await _frames(frames)
	_mouse(pos,false)
	down=false
	if pointer: pointer.queue_redraw()
	await _frames(4)


func _cursor() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer=110
	add_child(overlay)
	pointer=Control.new()
	pointer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pointer.position=Vector2(337,258)
	overlay.add_child(pointer)
	pointer.draw.connect(func():
		var c := Color("#ffc571") if down else Color("#fff3cd")
		var poly := PackedVector2Array([Vector2.ZERO,Vector2(1,13),Vector2(4,10),Vector2(7,15),Vector2(9,14),Vector2(6,8),Vector2(11,8),Vector2.ZERO])
		pointer.draw_polyline(poly,Color("#130f20"),3)
		pointer.draw_colored_polygon(poly,c))


func _done() -> void:
	SaveSystem.delete_save()
	print("TERRACE FLOW | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)
