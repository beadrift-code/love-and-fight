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
	check(screen.PLATE.get_shader_uniform_list().size()>=14 and screen.LETTER.get_shader_uniform_list().size()>=8,"both shaders parsed")
	check(AudioManager._current_bgm.is_empty() and AudioManager._current_amb.is_empty(),"no music from underneath")
	check(movie._tracks.size()==3,"music, effects, speech")
	for i in movie._tracks.size():
		var channel := movie._tracks[i]
		check(channel.playing and channel.stream!=null and absf(channel.stream.get_length()-94.0)<.08,"94 second stem")
		check(channel.bus==(&"Music" if i==0 else &"Signals"),"volume control")
	var time := Time.get_ticks_msec()
	var covered := {}
	for i in 2820:
		movie._present((i+0.1)/30.0)
		if not movie._active or screen._frame!=i:
			check(false,"frame %d interrupted" % i)
			break
		for key in screen._plates: covered[key]=true
		check(screen._plates.size()<=2,"too many plates")
		if i in [400,715,741,1311,2206,2790]:
			check(not movie._tracks[0].stream_paused,"uninterrupted score")
	check(covered.size()==12,"all engravings used")
	print("REEL 2820 frames, ",covered.size()," plates, ",Time.get_ticks_msec()-time," ms")
	for language in ["en","zh_tw","ja","zh"]:
		Loc.set_language(language,false)
		check(screen.language==language,"language swap "+language)
		check(movie._skip.position.x + maxf(movie._skip.size.x,movie._skip.get_combined_minimum_size().x)<=640,"skip bounds "+language)
		for word in screen._words:
			var area: Rect2 = word.rect
			check(Rect2(0,80,1280,560).encloses(area),"mask bounds "+language)
			check(word.mask.get_size()==Vector2i(area.size*Vector2(1,3)),"ink + two diffusions")
		for t in [3.70,13.85,25.97,43.76,52.0,58.3,63.5,69.7,75.9,85.8,90.9]:
			movie._present(t)
			var any_visible := false
			for rect in screen._lines:
				if rect.visible and rect.texture!=null: any_visible = true
			check(any_visible,"missing text %s at %.2f" % [language,t])
	movie._present(94.0)
	movie._finish_immediately()
	check_finish(movie,1)
	check(AudioManager._current_bgm=="bgm_hub" and AudioManager._current_amb=="amb_estate","hub restored")
	screen = null
	await get_tree().process_frame
	for action in ["keyboard","pad","button"]:
		start(movie)
		movie._present(0.04 if action=="keyboard" else 74.9)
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
	for step in 94:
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
