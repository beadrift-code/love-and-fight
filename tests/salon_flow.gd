extends "res://tests/terrace_flow.gd"
## Isolated third-season run with the same actual controls as the street entry.
const Commission := preload("res://scripts/data/estate_salon.gd")
const Layout := preload("res://scripts/world/manor_layout.gd")
var hall: Control


func _ready() -> void:
	SaveSystem.save_path="user://salon_test_%d.json"%OS.get_process_id()
	headless=DisplayServer.get_name()=="headless"
	var path := OS.get_environment("LAF_SALON_ENTRY")
	recording=not path.is_empty()
	if recording:
		var dest := ProjectSettings.globalize_path(SaveSystem.save_path)
		_check(DirAccess.copy_absolute(path,dest)==OK and SaveSystem.load_game(),"load season three")
		_check(GameState.day==89 and GameState.last_raid_report.is_empty() and Commission.book().is_empty(),"real day 89")
	else:
		_guards()
		_fixture()
	if failures: return _done()
	AudioManager.set_volumes(.86,.44,.92,false)
	AudioManager.muted=false
	estate=preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	estate.cam.position_smoothing_enabled=false
	if not headless: _cursor()
	await _frames(30)
	if recording:
		_key(KEY_TAB)
		await _frames(58)
		await _snap_if("00-pack")
		_key(KEY_ESCAPE)
		await _frames(12)
		estate._activate_hotspot({"kind":"workbench"})
		await _frames(58)
		await _snap_if("00-forge")
		var book := estate.workbench_modal
		await _tap(book._switch_desk)
		await _frames(54)
		await _snap_if("00-ledger")
		await _tap(book._list_box.find_child("Estate_clock",true,false))
		await _frames(54)
		await _snap_if("00-clock")
		_key(KEY_ESCAPE)
		await _frames(12)
	_key(KEY_E)
	await _frames(14)
	room=estate.workbench_modal.terrace
	_check(room!=null and room.visible and room.hall_link.visible,"hall from west arch")
	if failures: return _done()
	await _tap(room.hall_link)
	hall=room.hall
	await _frames(25)
	var before := GameState.gold
	var target := EstateBusiness.current_tax_target()
	var goods := JSON.stringify(GameState.to_save_dict().stash)
	var free := before-Project.reserve()
	var full := free>=3950
	print("SALON START day ",GameState.day," coins ",before," tax ",target," free ",free," returned ",room._ids.size())
	_check(hall.visible and free>=2350 and not hall.pay.disabled,"enough free coins")
	if failures: return _done()
	_check(GameState.format_money(free-int(Commission.COSTS.museum)) in hall.price.text,"Museum shows spendable balance after purchase")
	await _snap_if("01-opening")
	if not recording:
		await _tap(hall.pay)
		_check(before==GameState.gold and not Commission.owned("museum"),"hold cancelled")
	await _tap(hall.pay,24)
	_check(Commission.owned("museum") and hall.stage.play>=0,"gallery opens")
	if failures: return _done()
	await _frames(61)
	await _snap_if("02-hall")
	await _tap(hall.use)
	await _frames(21)
	_check(room._gallery.visible,"display rack")
	if failures: return _done()
	await _snap_if("03-catalogue")
	if room._ids.size()>room.N:
		var old_page: int=room._page
		_key(KEY_PAGEDOWN)
		await _frames(18)
		_check(room._page!=old_page and room._shelf.is_ancestor_of(get_viewport().gui_get_focus_owner()),"page forward and keep focus on shelf")
		_key(KEY_PAGEUP)
		await _frames(14)
		_check(room._page==old_page,"back to prior exhibits")
	var cell := mini(4,room._ids.size()-1)
	var chosen := room._ids[cell]
	await _tap(room._shelf.get_node("Plate%d"%cell))
	await _frames(57)
	_check(hall.artifact()==chosen and goods==JSON.stringify(GameState.to_save_dict().stash),"only a copy")
	await _tap(hall.extra)
	await _frames(26)
	await _snap_if("04-inspection")
	if not recording:
		hall.story.text="Exhibit\n".repeat(25)
		await _frames(4)
		_key(KEY_PAGEDOWN)
		await _frames(3)
		_check(hall.text_scroll.scroll_vertical>0,"keyboard reads long story")
	await _frames(36)
	await _tap(hall.dismiss)
	await _frames(9)
	_check(hall.extra.has_focus(),"return to inspect button")
	await _tap(hall.view)
	if pointer: pointer.hide()
	await _frames(138)
	_check(hall.page==3 and hall.tour.size()==room._ids.size(),"tour reaches a different set")
	await _frames(24)
	await _snap_if("04-tour")
	await _frames(30)
	_key(KEY_ESCAPE)
	if pointer: pointer.show()
	await _frames(9)
	_check(hall.tour.is_empty() and hall.artifact()==chosen,"return to personal arrangement")
	await _tap(hall.tabs[1])
	await _frames(29)
	var person: String=hall._guest()
	if not recording: GameState.girls_state[person].affection=GameState.BOND_THRESHOLDS[2]-1
	var bond := GameState.get_affection(person)
	await _snap_if("05-banquet")
	await _tap(hall.pay,25)
	_check(GameState.get_affection(person)==bond+Commission.BOND and Commission.days_left()==7,"one toast")
	if failures: return _done()
	if pointer: pointer.hide()
	await _frames(54)
	_check(hall.speech.visible,"toast timed with lights")
	await _snap_if("06-toast")
	await _frames(102)
	await _snap_if("07-after")
	await _frames(58)
	if pointer: pointer.show()
	if not recording:
		_check(hall.gift!="" and hall.note.text==hall.gift_words and not hall.gift_tip.is_empty(),"banquet shows tier gift and destination")
		var saved := GameState.gold
		await _tap(hall.use)
		await _frames(9)
		_key(KEY_ESCAPE)
		await _frames(5)
		_check(saved==GameState.gold and GameState.get_affection(person)==bond+Commission.BOND,"memory without fee")
	await _tap(hall.tabs[2])
	await _frames(28)
	await _snap_if("08-furniture")
	var bought := [1,0,2] if full else [1]
	for i: int in bought:
		if i!=1:
			await _tap(hall.seats[i])
			await _frames(18)
		await _tap(hall.pay,25)
		_check(Commission.owned(Commission.RARE[i]),"commission furniture")
		if failures: return _done()
		await _frames(56)
		if i==1:
			await _tap(hall.use)
			await _frames(23)
			await _snap_if("09-model")
			await _frames(73)
			await _tap(hall.dismiss)
		await _frames(8)
	_check(before-GameState.gold==(3950 if full else 2350) and target==EstateBusiness.current_tax_target(),"paid, tax untouched")
	if not recording:
		for lang in ["ja","zh_tw","en","zh"]:
			Loc.set_language(lang,false)
			for i in 3:
				hall._tab(i)
				await _frames(2)
				_check(hall.use.get_global_rect().end.x<=640 and hall.tabs[2].get_global_rect().end.x<=303,"layout "+lang)
	await _snap_if("10-delivery")
	await _tap(hall.quit)
	await _frames(15)
	_key(KEY_ESCAPE)
	await _frames(13)
	_key(KEY_B)
	await _frames(21)
	var interior := estate.manor
	_check(interior.visible and interior.stage.edit,"decorate from street")
	if failures: return _done()
	await _snap_if("10-decoration")
	for i: int in bought:
		var id: String=Commission.RARE[i]
		var index := interior.warehouse_ids.find(id)
		_check(index>=0,"actual warehouse")
		if failures: return _done()
		await _tap(interior.stock)
		await _frames(12)
		var menu := interior.stock.get_popup()
		menu.set_focused_item(index)
		await _frames(14)
		if i==bought[0]: await _snap_if("10-stock")
		menu.hide()
		menu.id_pressed.emit(index)
		await _frames(4)
		var pos: Vector2=interior.stage.position+interior.stage.project([Vector2(1.25,9),Vector2(7,8.5),Vector2(8.75,6.5)][i])
		if pointer:
			var start := pointer.position
			for j in 16:
				pointer.position=start.lerp(pos,smoothstep(.0,15,j))
				_motion(pointer.position)
				await _frames(1)
		_key(KEY_R)
		await _frames(9)
		_motion(pos)
		_mouse(pos,true)
		_mouse(pos,false)
		await _frames(14)
		_check(interior.selection.is_empty() and int(GameState.furniture_bag[id])==0,"place and consume "+id)
		if failures: return _done()
	_key(KEY_B)
	if pointer: pointer.hide()
	await _frames(30)
	await _snap_if("11-manor")
	await _frames(50)
	if not recording:
		var piece := Layout.pieces(0).filter(func(p): return p.furn_id==Commission.RARE[1])[0] as Dictionary
		interior.begin_move(piece)
		interior.store_selection()
		_check(int(GameState.furniture_bag[piece.furn_id])==1,"recover one")
		interior.undo()
	var save := Commission.book().duplicate(true)
	_check(SaveSystem.load_game() and Commission.book()==save,"museum, banquet and furniture reload")
	for i: int in bought:
		_check(Layout.pieces(0).any(func(p): return p.furn_id==Commission.RARE[i] and int(p.turn)==1),"four-way placement saved")
	_done()


func _fixture() -> void:
	_setup()
	GameState.day=72
	GameState.business.closed_season=60
	GameState.gold=16300
	for id in ["find_choir_lark","find_homeward_musicbox","find_founder_watch","find_rift_goblet","find_oldmoon_astrolabe"]:
		GameState.museum_collection[id]=1
		GameState.discover_item(id)
	for id: String in ItemDB.get_items_by_cat("loot").slice(0,15): GameState.museum_collection[id]=1
	_check(SaveSystem.save_game(),"third-season fixture")


func _guards() -> void:
	_setup()
	_check(not Commission.quote("museum").ok,"closed in season two")
	_fixture()
	GameState.gold=Project.reserve()-100
	_check(Commission.quote(Commission.RARE[1]).short==900,"cash below reserve included in shortfall")
	GameState.gold=Project.reserve()+799
	_check(Commission.quote(Commission.RARE[1]).short==1,"one copper short")
	GameState.gold+=1
	var guard := GameState.gold
	var path := SaveSystem.save_path
	SaveSystem.save_path=path.path_join("blocked")
	_check(not Commission.purchase(Commission.RARE[1]).is_empty() and GameState.gold==guard and Commission.book().is_empty(),"disk rollback")
	SaveSystem.save_path=path
	_check(Commission.purchase(Commission.RARE[1]).is_empty() and GameState.gold==Project.reserve(),"exact budget")
	GameState.gold+=9000
	_check(not Commission.purchase(Commission.RARE[1]).is_empty() and not GameState.buy_furniture(Commission.RARE[1]).ok,"cannot duplicate")
	GameState.business.arrears=2
	_check(not Commission.quote("museum").ok,"no spending while in arrears")
	GameState.business.erase("arrears")
	_check(Commission.purchase("museum").is_empty(),"buy exhibit")
	var first: String=Commission.book().exhibits[0]
	_check(Commission.hang(2,first).is_empty() and Commission.book().exhibits.count(first)==1,"swap no duplicates")
	GameState.discover_item("find_last_chime")
	_check(not Commission.hang(1,"find_last_chime").is_empty(),"identification alone insufficient")
	_check(not Commission.purchase("supper","unknown").is_empty(),"guest gating")
	_check(Commission.purchase("supper","vivian").is_empty(),"first table")
	GameState.day+=6
	_check(not Commission.purchase("supper","vivian").is_empty(),"one week wait")
	GameState.day+=1
	_check(Commission.purchase("supper","vivian").is_empty() and Commission.book().count==2,"weekly table")
	var broken := GameState.to_save_dict()
	broken.business.salon.toasts.vivian=12
	_check(not SaveSystem.Schema.valid(broken),"corrupt feast counts rejected")


func _done() -> void:
	SaveSystem.delete_save()
	print("SALON FLOW | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)
