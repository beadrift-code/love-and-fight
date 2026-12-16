extends "res://tests/expedition_flow.gd"
## Native controls, scene transitions and mixer. The recording omits travel between survey sites.

const HOME := "res://scenes/world/homestead.tscn"
const MINE := "res://scenes/world/abyss_raid.tscn"

func _hold(frames: int) -> void:
	for i in frames: await get_tree().process_frame


func _pad(code: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = down
	get_viewport().push_input(event,true)


func _run() -> void:
	var tree := get_tree()
	reparent(tree.root)
	SaveSystem.save_path = "user://expedition_ui_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.gold = 6500
	AudioManager.master_vol = 1.0
	AudioManager.sfx_vol = 0.9
	AudioManager.bgm_vol = 0.68
	AudioManager.muted = DisplayServer.get_name() == "headless"
	tree.change_scene_to_file(HOME)
	var home := await _wait_scene(HOME) as HomesteadScene
	if home == null: return _finish()
	_visit(home,"raid_elevator")
	var lift := home.departure_modal
	lift.chosen.disconnect(home._depart_on_route)
	lift.chosen.connect(home._depart_on_route.bind(EXPEDITION_SEED))
	var cash := GameState.gold
	await _hold(25)
	_tap_key(KEY_RIGHT)
	_check(lift._buttons.crypt.has_focus(),"Right on the lift moves to the next depth")
	var fare := int(GameState.departure_quote("crypt").fee)
	_pad(JOY_BUTTON_A,true)
	await _hold(7)
	_check(lift._launch.disabled and GameState.gold==cash,"Holding the selector cannot book a route")
	_pad(JOY_BUTTON_A,false)
	await _hold(40)
	_check(lift._selected_route=="crypt" and lift.visible and GameState.gold==cash,"Releasing selects the depth without charging")
	_tap_key(KEY_UP)
	_check(lift._buttons.shallow.has_focus() and lift._preview_id=="shallow" and lift._selected_route=="crypt" and GameState.gold==cash,"Previewing another floor keeps the selected route and fare unpaid")
	_tap_key(KEY_RIGHT)
	_check(lift._launch.has_focus() and lift._preview_id=="crypt","Right focuses the dispatch lever and restores the booked floor")
	_pad(JOY_BUTTON_A,true)
	await _hold(9)
	_check(lift.visible and lift._lever.engaged and GameState.gold==cash,"Holding the dispatch lever cannot launch early")
	_pad(JOY_BUTTON_A,false)
	await _hold(28)
	if is_instance_valid(home) and home.story_modal.visible:
		_pad(JOY_BUTTON_A,true)
		_pad(JOY_BUTTON_A,false)
	var raid := await _wait_scene(MINE) as AbyssRaidScene
	if raid == null: return _finish()
	_check(GameState.gold==cash-fare and GameState.raid_route=="crypt","The lift deducts the quoted fare once")
	await _hold(21)
	_pad(JOY_BUTTON_BACK,true)
	_pad(JOY_BUTTON_BACK,false)
	var survey := raid.map_overlay
	if not survey.full_map_open or not survey._route_widgets.has("ext_rail"):
		_check(false,"The field map exposes the actual emergency cart")
		return _finish()
	await _hold(29)
	for widgets in survey._route_widgets.values():
		var label: Label = widgets.name_label
		var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_check(width <= label.size.x + 1, "Route name fits beside status: " + label.text)
	_check(survey._panel.get_global_rect().end.y <= get_viewport().get_visible_rect().end.y, "Map legend stays on screen")
	var pin: Button = survey._route_widgets.ext_rail.button
	pin.grab_focus()
	_pad(JOY_BUTTON_A,true)
	await _hold(7)
	_check(survey.tracked_exit.is_empty(),"Pressing a map row previews it until release")
	_pad(JOY_BUTTON_A,false)
	_check(survey.tracked_exit=="ext_rail" and raid.player.controls_locked,"The real exit is pinned while the map has input")
	await _hold(35)
	for button: Button in survey._panel.find_children("*","Button",true,false):
		if Loc.t(button.accessibility_name)==Loc.t("定位玩家"):
			button.grab_focus()
			_tap_key(KEY_ENTER)
			break
	_check(survey._zoom==2,"Locate zooms the survey around the hunter")
	await _hold(24)
	_pad(JOY_BUTTON_B,true)
	_pad(JOY_BUTTON_B,false)
	_check(not survey.full_map_open and not raid.player.controls_locked,"Cancel returns movement to the hunter")
	if not await _search_native_find(raid,DISPATCH_FIND): return _finish()
	if not await _search_native_find(raid,"find_oldmoon_astrolabe"): return _finish()
	var cart: Dictionary = raid.extractions.filter(func(e): return e.id=="ext_rail")[0]
	await _board_cart(raid,cart)
	home = await _wait_scene(HOME,360) as HomesteadScene
	if home == null: return _finish()
	var report := GameState.last_raid_report
	var slip := home.report_modal
	_check(slip.visible and report.get("extracted",false) and report.finds.size()>=2 and report.exit_fee==cart.fare,"Real cargo and cart fare appear on the successful return")
	_check(not GameState.pending_return_chime and (AudioManager.muted or AudioManager._last_play_ms.has("sfx_counter_unfold")),"The first live return consumes its reward cue")
	_check(slip._stamp.modulate.a==0 and slip._total.text!=GameState.format_money(report.finds_value),"The appraisal opens before the verdict")
	await get_tree().create_timer(1.6).timeout
	_check(slip._stamp.modulate.a==1 and slip._total.text==GameState.format_money(report.finds_value),"The seal lands after the recovered value is counted")
	_check(slip._stamp.size.x <= slip._stamp.get_parent().size.x, "Localized verdict fits the receipt")
	_tap_key(KEY_RIGHT)
	await _hold(28)
	var played: int = AudioManager._last_play_ms.get("sfx_counter_unfold",-1)
	if AudioManager.muted: _check(not GameState.pending_return_chime,"The return flourish is not rearmed by navigation")
	slip.open_modal()
	_check(played==AudioManager._last_play_ms.get("sfx_counter_unfold",-1),"Reopening the receipt does not replay the arrival")
	slip._store.grab_focus()
	_pad(JOY_BUTTON_A,true)
	await _hold(7)
	_pad(JOY_BUTTON_A,false)
	_check(slip._store.disabled and slip._notice.visible,"Deposit produces a saved and visible receipt")
	_check(slip._auction_btn.visible and not slip._auction_items.is_empty() and (Loc.t("第 %d 天开拍") % 3) in Loc.t(slip._auction_btn.text),
		"The receipt links the eligible finds after deposit and shows when the auction opens")
	slip._auction_btn.grab_focus()
	_pad(JOY_BUTTON_A,true)
	_pad(JOY_BUTTON_A,false)
	var auction := home.auction_modal
	_check(auction.visible and not auction._lots.is_empty() and auction._lots[0].uid in auction._return_lot_uids,
		"The link opens the auction shelf with finds from this expedition first")
	await _hold(36)
	_finish()
