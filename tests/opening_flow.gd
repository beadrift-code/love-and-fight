extends Node
## Exercise the real player, even under the dummy audio and display drivers.
var failures := 0
var completions := 0
var callbacks := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("OPENING: " + message)


func start(movie: PrologueCinematic) -> void:
	movie._active = true
	movie._on_done = func(): callbacks += 1
	movie._begin()
	movie.set_process(false)


func check_finish(movie: PrologueCinematic, count: int) -> void:
	check(completions==count and callbacks==count,"finish exactly once")
	check(not movie.visible and not movie._active and movie._stage==null,"release projection")
	check(movie._tracks.is_empty(),"no lingering tracks")


func _ready() -> void:
	await get_tree().process_frame
	var lang := Loc.lang
	var muted := AudioManager.muted
	var calm := AudioManager.reduce_flash
	var shake := AudioManager.reduce_shake
	AudioManager.muted = false
	AudioManager.reduce_flash = false
	AudioManager.reduce_shake = false
	AudioManager.play_bgm("bgm_hub",-9.0)
	AudioManager.play_ambience("amb_estate",-15.5)
	var movie := PrologueCinematic.new()
	add_child(movie)
	movie.finished.connect(func(): completions += 1)
	start(movie)
	check(movie.visible and movie._stage != null,"movie loaded")
	if movie._stage==null:
		AudioManager.quit_game(1)
		return
	var screen := movie._stage
	check(screen.FOIL.get_shader_uniform_list().size()>=2,"foil shader parameters")
	check(AudioManager._current_bgm.is_empty() and AudioManager._current_amb.is_empty(),"no music from underneath")
	check(movie._tracks.size()==2,"score and echoes")
	for i in movie._tracks.size():
		var channel := movie._tracks[i]
		check(channel.playing and channel.stream!=null and absf(channel.stream.get_length()-13.2)<.08,"13.2 second stem")
		check(channel.bus==(&"Music" if i==0 else &"Signals"),"volume control")
	for i in 396:
		movie._present(i/30.0)
		check(movie._active and is_equal_approx(screen.foil.get_shader_parameter("seconds"), i/30.0),"clock at frame %d" % i)
	var seen := {}
	for language in ["en","zh_tw","ja","zh"]:
		Loc.set_language(language,false)
		check(movie._tracks[1].stream == (movie.KEYS_EN if language=="en" else movie.KEYS_CJK),"typed effects "+language)
		check(screen.language==language,"language swap "+language)
		check(movie._skip.position.x + maxf(movie._skip.size.x,movie._skip.get_combined_minimum_size().x)<=640,"skip bounds "+language)
		check(screen.texture.get_size()==Vector2(640,360),"title resolution")
		seen[screen.texture] = true
	check(seen.size()==4,"four distinct localized cards")
	movie._present(13.2)
	movie._finish_immediately()
	check_finish(movie,1)
	check(AudioManager._current_bgm=="bgm_hub" and AudioManager._current_amb=="amb_estate","hub restored")
	screen = null
	await get_tree().process_frame
	for action in ["keyboard","pad","button"]:
		start(movie)
		movie._present(0.04 if action=="keyboard" else 7.2)
		if action=="keyboard":
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.pressed = true
			movie._input(esc)
		elif action=="pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index=JOY_BUTTON_B
			pad.pressed=true
			movie._input(pad)
		else:
			movie._skip.pressed.emit()
		check(movie._closing,action+" starts fade")
		movie._request_finish()
		await get_tree().create_timer(.4).timeout
		check_finish(movie,["keyboard","pad","button"].find(action)+2)
	AudioManager.muted = true
	AudioManager.reduce_flash = true
	start(movie)
	check(movie._tracks.is_empty() and movie._stage.quiet,"silent reduced exposure")
	for step in 14:
		movie._process(1.0)
	check_finish(movie,5)
	AudioManager.reduce_shake = shake
	AudioManager.reduce_flash = calm
	Loc.set_language(lang,false)
	AudioManager.muted = muted
	movie.queue_free()
	await get_tree().process_frame
	print("OPENING: ",failures," failures")
	AudioManager.quit_game(0 if failures==0 else 1)
