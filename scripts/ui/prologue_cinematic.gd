class_name PrologueCinematic
extends CanvasLayer
## 《门别闩》. No interactive hold. Dialogue, lighting and foley share the music clock.
signal finished

const Stage := preload("res://scripts/ui/engraved_opening.gd")
const Reel := preload("res://scripts/ui/unbolted_reel.gd")
const FILM := "res://assets/cinema/unbolted.res"
const FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const FPS := Reel.FPS
const DURATION := Reel.DURATION

var _stage: Stage
var _bg := ColorRect.new()
var _shade := ColorRect.new()
var _skip := Button.new()
var _tracks: Array[AudioStreamPlayer] = []
var _fade: Tween
var _on_done: Callable
var _active := false
var _closing := false
var _time := 0.0
var _sound := false
var _old_bgm := ""
var _old_amb := ""
var _bgm_db := -9.0
var _amb_db := -15.5
var _latency := 0.0
var _last_pos := -1.0
var _stall := 0.0


func _ready() -> void:
	layer = 48
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	set_process_input(false)
	_bg.color = Color.BLACK
	add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bg.add_child(_skip)
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_override("font",FONT)
	_skip.add_theme_font_size_override("font_size",12)
	_skip.add_theme_color_override("font_color",Color("#ffe1ac"))
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#0c0912e8")
	skin.border_color = Color("#bb8759")
	skin.set_border_width_all(1)
	_skip.add_theme_stylebox_override("normal",skin)
	var hot := skin.duplicate() as StyleBoxFlat
	hot.bg_color = Color("#4c302b")
	hot.border_color = Color("#ffdc9a")
	_skip.add_theme_stylebox_override("hover",hot)
	_skip.add_theme_stylebox_override("pressed",hot)
	_skip.position = Vector2(549,3)
	_skip.size = Vector2(84,18)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.pressed.connect(_request_finish)
	_shade.color = Color.BLACK
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	_update_language()
	Loc.language_changed.connect(_update_language)


func _update_language(_lang := "") -> void:
	_skip.text = Loc.t("跳过 [B]" if UiFeedback.active_pad >= 0 else "跳过 [Esc]")
	if is_instance_valid(_stage):
		_stage.select_language(Loc.lang)
		_stage.present(mini(int(_time * FPS),Reel.TOTAL-1))


func _channel(file: String, bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.bus = bus
	if ResourceLoader.exists(file):
		player.stream = load(file) as AudioStream
	return player


func play_prologue(on_done: Callable = Callable()) -> void:
	if _active: return
	_on_done = on_done
	_active = true
	if DisplayServer.get_name().contains("headless"):
		_finish_immediately()
		return
	_begin()


func _begin() -> void:
	_time = 0.0
	_closing = false
	_last_pos = -1.0
	_stall = 0.0
	_update_language()
	_shade.hide()
	_skip.show()
	var movie: Reel
	if ResourceLoader.exists(FILM):
		movie = load(FILM) as Reel
	_stage = Stage.new()
	_bg.add_child(_stage)
	_bg.move_child(_stage,0)
	if not _stage.setup(movie,Loc.lang,AudioManager.reduce_shake or AudioManager.reduce_flash):
		push_warning("Opening unavailable. Continuing to the first-day briefing.")
		_finish_immediately()
		return
	_old_bgm = AudioManager._current_bgm
	_bgm_db = AudioManager._bgm_base_db
	_old_amb = AudioManager._current_amb
	_amb_db = AudioManager._amb_base_db
	if _old_bgm == "bgm_title":
		_old_bgm = ""
	AudioManager.stop_bgm()
	AudioManager.stop_ambience()
	_sound = not AudioManager.muted
	if _sound:
		_tracks.append(_channel("res://assets/cinema/opening_music.mp3",&"Music"))
		_tracks.append(_channel("res://assets/cinema/opening_effects.mp3",&"Signals"))
		_tracks.append(_channel("res://assets/cinema/opening_dialogue.mp3",&"Signals"))
		_latency = AudioServer.get_output_latency()
		for p in _tracks:
			if p.stream != null: p.play()
	show()
	set_process_input(true)
	set_process(true)


func _advance_clock(delta: float) -> float:
	# A silent output device has no hardware clock. Its mixer can fall behind real time.
	if not _sound or _tracks.is_empty() or not _tracks[0].playing or AudioServer.get_driver_name() == "Dummy":
		return _time + delta
	var position := _tracks[0].get_playback_position()
	_stall = _stall + delta if is_equal_approx(position,_last_pos) else 0.0
	_last_pos = position
	if _stall > 0.3: return _time + delta
	return maxf(_time,position + AudioServer.get_time_since_last_mix() - _latency)


func _process(delta: float) -> void:
	if not _active or _closing: return
	_present(_advance_clock(delta))


func _present(seconds: float) -> void:
	_time = seconds
	_skip.modulate.a = 0.94 if _skip.is_hovered() else (0.62 if _time < 4.0 else 0.35)
	if _time >= DURATION:
		_finish_immediately()
		return
	if not _stage.present(int(_time * FPS)):
		push_warning("Invalid opening frame. Continuing to the briefing.")
		_finish_immediately()
		return


func _input(event: InputEvent) -> void:
	if not _active or _closing: return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		_request_finish()
		get_viewport().set_input_as_handled()


func _request_finish() -> void:
	if not _active or _closing: return
	_closing = true
	_skip.hide()
	_shade.show()
	_shade.modulate.a = 0
	_fade = create_tween().set_parallel()
	_fade.tween_property(_shade,"modulate:a",1.0,0.25)
	for p in _tracks: _fade.tween_property(p,"volume_db",-65.0,0.24)
	_fade.chain().tween_callback(_finish_immediately)


func _finish_immediately() -> void:
	if not _active: return
	_active = false
	_closing = false
	set_process(false)
	set_process_input(false)
	hide()
	if _fade != null and _fade.is_valid(): _fade.kill()
	_fade = null
	for p in _tracks:
		p.stop()
		p.stream = null
		p.queue_free()
	_tracks.clear()
	if is_instance_valid(_stage):
		_stage.hide()
		_stage.queue_free()
	_stage = null
	_sound = false
	if not _old_bgm.is_empty(): AudioManager.play_bgm(_old_bgm,_bgm_db)
	if not _old_amb.is_empty(): AudioManager.play_ambience(_old_amb,_amb_db)
	_old_bgm = ""
	_old_amb = ""
	var callback := _on_done
	_on_done = Callable()
	finished.emit()
	if callback.is_valid(): callback.call()
