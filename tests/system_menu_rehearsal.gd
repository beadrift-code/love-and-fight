extends "res://tests/ui_controls_rehearsal.gd"

const MENU := "res://scenes/ui/main_menu.tscn"
const HOME := "res://scenes/world/homestead.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _tap(code: JoyButton) -> void:
	_pad(code,true)
	_pad(code,false)


func _scene(path: String) -> Node:
	for i in 90:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if scene and scene.scene_file_path == path: return scene
	_check(false,"Scene handoff failed: " + path)
	return null


func _run() -> void:
	var tree := get_tree()
	reparent(tree.root)
	SaveSystem.save_path = "user://system_menu_%d.json" % OS.get_process_id()
	AudioManager.settings_path = "user://system_mixer_%d.cfg" % OS.get_process_id()
	AudioManager.muted = DisplayServer.get_name()=="headless"
	AudioManager.reduce_shake = false
	AudioManager.reduce_flash = false
	AudioManager.set_volumes(1,0.7,0.9)
	GameState.reset_new_game()
	GameState.prologue_seen = true
	_check(SaveSystem.save_game(),"Could not seed the isolated save")
	tree.change_scene_to_file(MENU)
	var menu := await _scene(MENU)
	if not menu: return _finish()
	await _hold(33)
	var tab: Button = menu._pages.tabs[1]
	var at := tab.get_global_rect().get_center()
	_motion(at)
	_mouse(at,true)
	await _hold(8)
	_check(not menu._pages.settings_open,"Tab waits for release")
	_motion(at,true)
	_mouse(at,false)
	_check(menu._pages.settings_open and tab.button_pressed,"Settings tab opens on release")
	await _hold(45)
	var mixer: HSlider = menu._pages.sliders.bgm
	mixer.grab_focus()
	_tap(JOY_BUTTON_DPAD_LEFT)
	await _hold(15)
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(is_equal_approx(AudioManager.bgm_vol,0.6),"Directional step left music at %s (focus %s)" % [AudioManager.bgm_vol,mixer.has_focus()])
	await _hold(12)
	if DisplayServer.get_name()=="headless":
		var key := InputEventKey.new()
		key.keycode = KEY_RIGHT
		key.pressed = true
		get_viewport().push_input(key,true)
		key = key.duplicate()
		key.pressed = false
		get_viewport().push_input(key,true)
		_check(is_equal_approx(AudioManager.bgm_vol,0.65),"Keyboard arrows move a single detent")
	var sfx: HSlider = menu._pages.sliders.sfx
	var line := sfx.get_global_rect()
	var point := line.position + Vector2(line.size.x*0.48,line.size.y*0.5)
	_motion(point)
	_mouse(point,true)
	await _hold(8)
	for i in 4:
		point.x += line.size.x*0.075
		_motion(point,true)
		await _hold(5)
	_mouse(point,false)
	var level := AudioManager.sfx_vol
	_check(level>0.65 and level<0.85,"Dragging the sound fader changes the mixer and completes on release")
	await _hold(32)
	var sizes: OptionButton = menu._pages._resolution
	_check(sizes.visible and sizes.item_count == 3 and sizes.get_item_text(2) == "1920 × 1080","Settings offer integer sizes up to full HD")
	_check(not UiFeedback.apply_window_size(Vector2i(2560,1440)), "Reject sizes above full HD")
	var shake := menu._pages.settings.find_child("reduce_shake",true,false) as Button
	var flash := menu._pages.settings.find_child("reduce_flash",true,false) as Button
	_check(shake!=null and flash!=null,"Independent combat comfort controls")
	var language := menu._pages.settings.find_child("Language_"+Loc.lang,true,false) as Button
	_check(language!=null and language.button_pressed,"Current language is selected")
	var current := language.get_global_rect().get_center()
	_motion(current)
	_mouse(current,true)
	_mouse(current,false)
	await _hold(3)
	_check(language.button_pressed and language.icon!=null,"Clicking the active language keeps its checkmark")
	var off := InventorySkin.Chrome.icon("switch_off")
	_check(shake.icon==off and flash.icon==off,"Both comfort controls show off")
	for option in [shake,flash]:
		var spot: Vector2 = option.get_global_rect().get_center()
		_motion(spot)
		_mouse(spot,true)
		_mouse(spot,false)
		await _hold(3)
	var on := InventorySkin.Chrome.icon("switch_on")
	_check(shake.icon==on and flash.icon==on,"Both comfort controls show on")
	_check(shake.button_pressed and flash.button_pressed and AudioManager.reduce_shake and AudioManager.reduce_flash,"Both comfort settings respond to release")
	if not AudioManager.muted:
		AudioManager.reduce_flash=false
		AudioManager.reduce_shake=false
		AudioManager._load_settings()
		_check(AudioManager.reduce_shake and AudioManager.reduce_flash,"Comfort settings reload with the mixer")
	await _snap("title-settings")
	_tap(JOY_BUTTON_B)
	_check(not menu._pages.settings_open and menu._first.has_focus(),"Back restores title-menu focus")
	await _hold(15)
	_tap(JOY_BUTTON_A)
	var home := await _scene(HOME)
	if not home: return _finish()
	await _hold(30)
	_tap(JOY_BUTTON_START)
	var pause: PauseMenuModal = home.pause_modal
	_check(tree.paused and pause._resume_btn.has_focus(),"Start opens pause in the estate")
	await _hold(45)
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(pause._pages.settings_open and is_equal_approx(pause._pages.sliders.sfx.value,level*100),"Pause shares the current mixer values")
	if not AudioManager.muted:
		var cfg := ConfigFile.new()
		_check(cfg.load(AudioManager.settings_path)==OK and is_equal_approx(cfg.get_value("audio","sfx",0.0),level),"The final dragged value is persisted")
	await _hold(34)
	_check(pause._pages._resolution.visible and pause._pages._resolution.item_count == UiFeedback.WINDOW_SIZES.size(), "Same display options in pause")
	_check(pause._pages.settings.find_child("reduce_flash",true,false).button_pressed and pause._pages.settings.find_child("reduce_shake",true,false).button_pressed,"Pause reflects both title settings")
	await _snap("pause-settings")
	_tap(JOY_BUTTON_B)
	_check(tree.paused and pause._resume_btn.has_focus(),"Back from settings keeps the world paused")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(tree.paused and pause._moves.is_visible_in_tree(),"The move table is accessible without a keyboard")
	await _hold(3)
	var short_rows: int = pause._moves.find_children("*","GridContainer",true,false)[0].get_child_count()
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	await _hold(3)
	var long_rows: int = pause._moves.find_children("*","GridContainer",true,false)[0].get_child_count()
	_check(long_rows > short_rows,"D-pad right and confirm open advanced moves")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_tap(JOY_BUTTON_A)
	await _hold(3)
	_check(pause._moves.find_children("*","GridContainer",true,false)[0].get_child_count() == short_rows,"D-pad left and confirm restore basic moves")
	_tap(JOY_BUTTON_B)
	_check(pause._moves_focus.has_focus() and tree.paused,"Closing the table restores the pause selection")
	await _hold(2)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(pause._confirm.visible and pause._cancel_btn.has_focus(),"Leaving first opens the confirmation with focus on staying")
	await _hold(45)
	if DisplayServer.get_name()=="headless":
		_tap(JOY_BUTTON_B)
		_check(tree.paused and pause._menu_btn.has_focus(),"Cancelling a return restores the originating button")
		_tap(JOY_BUTTON_A)
		var valid := SaveSystem.save_path
		SaveSystem.save_path = valid.path_join("missing/blocked.json")
		pause._commit_btn.grab_focus()
		_tap(JOY_BUTTON_A)
		_check(tree.paused and pause.visible and "失败" in pause._consequence.text,"Failed save leaves return open for retry")
		SaveSystem.save_path = valid
	await _hold(13)
	GameState.gold += 13
	var gold := GameState.gold
	pause._commit_btn.grab_focus()
	_pad(JOY_BUTTON_A,true)
	await _hold(9)
	_check(tree.current_scene==home and tree.paused and not pause._leaving,"Holding confirm cannot leave the estate")
	_pad(JOY_BUTTON_A,false)
	menu = await _scene(MENU)
	if not menu: return _finish()
	_check(not tree.paused and SaveSystem.load_game() and GameState.gold==gold,"Returning commits the estate and unpauses the title scene")
	if not AudioManager.muted:
		for cue in ["sfx_page","sfx_menu_tune","sfx_menu_return"]:
			_check(AudioManager._last_play_ms.has(cue),"Missing live sound " + cue)
	await _hold(45)
	if DisplayServer.get_name()=="headless":
		GameState.prepare_night_raid(460541)
		GameState.gold += 99
		const MINE := "res://scenes/world/abyss_raid.tscn"
		tree.change_scene_to_file(MINE)
		var raid := await _scene(MINE)
		if not raid: return _finish()
		_tap(JOY_BUTTON_START)
		pause = raid.pause_modal
		pause._menu_btn.grab_focus()
		_tap(JOY_BUTTON_A)
		_check(tree.paused and pause._cancel_btn.has_focus() and "放弃" in pause._consequence.text,"Abandoning a mine warns before returning")
		_tap(JOY_BUTTON_B)
		_check(tree.paused and not pause._confirm.visible and GameState.gold==gold+99,"Cancelling preserves the ongoing raid")
		_tap(JOY_BUTTON_A)
		pause._commit_btn.grab_focus()
		_tap(JOY_BUTTON_A)
		menu = await _scene(MENU)
		_check(menu != null and SaveSystem.load_game() and GameState.gold==gold,"Abandon does not save the unfinished raid over the estate")
	_finish()


func _finish() -> void:
	SaveSystem.delete_save()
	if FileAccess.file_exists(AudioManager.settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AudioManager.settings_path))
	print("SYSTEM MENU: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)
