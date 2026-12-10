extends Node
## 统一开源商用音效、环境音与背景音乐管理器（支持多变体随机池、防爆音限流、距离衰减与音量调节）

const MAX_VOICES := 20
# 普通声部最多 17 个，给危险预警、受伤和稀有发现留空间。
const RESERVED_VOICES := 3
const PRIORITY_CUES := ["sfx_boss_roar", "sfx_player_hurt", "sfx_parry_perfect", "sfx_execute", "sfx_heavy_execute", "sfx_heavy_shatter", "sfx_reveal_high", "sfx_armor_break", "sfx_storm_warning", "sfx_brood_call", "sfx_colossus_draw", "sfx_duke_draw", "sfx_warden_draw", "sfx_treasure"]
const DEFAULT_COOLDOWN_MS := 42
const SETTINGS_PATH := "user://audio_settings.cfg"

var _bgm_player: AudioStreamPlayer = null
var _amb_player: AudioStreamPlayer = null
var _current_bgm: String = ""
var _current_amb: String = ""
var _bgm_base_db: float = -9.0
var _amb_base_db: float = -16.0

var _variant_cache: Dictionary = {}   # sfx_name -> Array[AudioStream]
var _last_variant: Dictionary = {}    # sfx_name -> int
var _last_play_ms: Dictionary = {}    # sfx_name -> int
var _voices: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var _quitting := false

var muted: bool = false:
	set(value):
		muted = value
		if is_node_ready():
			_apply_channel_volumes()
var master_vol: float = 1.0           # 0.0 .. 1.0
var bgm_vol: float = 0.85             # 0.0 .. 1.0
var sfx_vol: float = 0.90             # 0.0 .. 1.0


func _ready() -> void:
	if DisplayServer.get_name().contains("headless"):
		muted = true
	else:
		_load_settings()
		get_tree().auto_accept_quit = false
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"Music"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_player)
	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"Music"
	_amb_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_amb_player)
	_apply_channel_volumes()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		quit_game()


func quit_game(exit_code := 0) -> void:
	if _quitting: return
	_quitting = true
	muted = true
	for player: AudioStreamPlayer in get_children():
		player.stop()
		player.stream = null
	_variant_cache.clear()
	var tree := get_tree()
	if DisplayServer.get_name() != "headless":
		# The mixer releases stopped playbacks on its next audio buffers.
		await tree.create_timer(maxf(0.12,AudioServer.get_output_latency()*2),true,false,true).timeout
	tree.quit(exit_code)


func set_volumes(p_master: float, p_bgm: float, p_sfx: float) -> void:
	master_vol = clampf(p_master, 0.0, 1.0)
	bgm_vol = clampf(p_bgm, 0.0, 1.0)
	sfx_vol = clampf(p_sfx, 0.0, 1.0)
	_apply_channel_volumes()
	if not muted:
		_save_settings()


func _vol_to_db(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(linear)


func _apply_channel_volumes() -> void:
	_set_bus_level(&"SFX", sfx_vol)
	_set_bus_level(&"Music", bgm_vol)
	if _bgm_player != null:
		_bgm_player.volume_db = _bgm_base_db
	if _amb_player != null:
		_amb_player.volume_db = _amb_base_db


func _set_bus_level(bus_name: StringName, level: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	var gain := master_vol * level
	AudioServer.set_bus_volume_db(bus, _vol_to_db(gain))
	AudioServer.set_bus_mute(bus, muted or gain <= 0.001)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_vol)
	cfg.set_value("audio", "bgm", bgm_vol)
	cfg.set_value("audio", "sfx", sfx_vol)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_vol = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
	bgm_vol = clampf(float(cfg.get_value("audio", "bgm", 0.85)), 0.0, 1.0)
	sfx_vol = clampf(float(cfg.get_value("audio", "sfx", 0.90)), 0.0, 1.0)


func play_bgm(track_name: String, vol_db: float = -9.0) -> void:
	if muted or _current_bgm == track_name:
		return
	var stream := _load_single_stream(track_name)
	if stream == null:
		return
	_current_bgm = track_name
	_bgm_base_db = vol_db
	_bgm_player.stream = stream
	_apply_channel_volumes()
	_bgm_player.play()
	if not _bgm_player.finished.is_connected(_on_bgm_finished):
		_bgm_player.finished.connect(_on_bgm_finished)


func _on_bgm_finished() -> void:
	if not muted and _bgm_player.stream != null:
		_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = ""
	if _bgm_player != null:
		_bgm_player.stop()


func play_ambience(track_name: String, vol_db: float = -16.0) -> void:
	if muted or _current_amb == track_name:
		return
	var stream := _load_single_stream(track_name)
	if stream == null:
		return
	_current_amb = track_name
	_amb_base_db = vol_db
	_amb_player.stream = stream
	_apply_channel_volumes()
	_amb_player.play()
	if not _amb_player.finished.is_connected(_on_amb_finished):
		_amb_player.finished.connect(_on_amb_finished)


func _on_amb_finished() -> void:
	if not muted and _amb_player.stream != null:
		_amb_player.play()


func stop_ambience() -> void:
	_current_amb = ""
	if _amb_player != null:
		_amb_player.stop()


func _load_single_stream(track_name: String) -> AudioStream:
	for ext in ["wav", "ogg"]:
		var p: String = "res://assets/audio/%s.%s" % [track_name, ext]
		if ResourceLoader.exists(p):
			return load(p) as AudioStream
	return null


func _resolve_variants(sfx_name: String) -> Array:
	if _variant_cache.has(sfx_name):
		return _variant_cache[sfx_name]
	var list: Array = []
	for i in range(1, 5):
		var vname: String = "%s_%02d" % [sfx_name, i]
		var st := _load_single_stream(vname)
		if st != null:
			list.append(st)
	if list.is_empty():
		var base := _load_single_stream(sfx_name)
		if base != null:
			list.append(base)
	_variant_cache[sfx_name] = list
	return list


func play_sfx(sfx_name: String, vol_db: float = -4.0, pitch_jitter: float = 0.08, cooldown_ms: int = DEFAULT_COOLDOWN_MS) -> void:
	if muted or master_vol <= 0.001 or sfx_vol <= 0.001:
		return
	var now_ms := Time.get_ticks_msec()
	if cooldown_ms > 0 and _last_play_ms.has(sfx_name):
		if now_ms - int(_last_play_ms[sfx_name]) < cooldown_ms:
			return
	var variants := _resolve_variants(sfx_name)
	if variants.is_empty():
		return
	var player := _acquire_voice(sfx_name in PRIORITY_CUES)
	if player == null: return
	var idx := 0
	if variants.size() > 1:
		var prev := int(_last_variant.get(sfx_name, -1))
		idx = _rng.randi_range(0, variants.size() - 1) if prev < 0 else (prev + _rng.randi_range(1, variants.size() - 1)) % variants.size()
		_last_variant[sfx_name] = idx
	_last_play_ms[sfx_name] = now_ms
	player.stream = variants[idx]
	player.volume_db = vol_db
	player.pitch_scale = _rng.randf_range(maxf(0.5, 1.0 - pitch_jitter), 1.0 + pitch_jitter)
	player.play()


func _acquire_voice(priority: bool) -> AudioStreamPlayer:
	var limit := MAX_VOICES if priority else MAX_VOICES - RESERVED_VOICES
	for i in mini(_voices.size(), limit):
		if not _voices[i].playing:
			return _voices[i]
	if _voices.size() >= limit:
		return null
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	_voices.append(player)
	return player


## 带 2D 距离衰减的音效播放（用于怪物、爆炸与远处环境互动）
func play_sfx_at(sfx_name: String, world_pos: Vector2, vol_db: float = -4.0, pitch_jitter: float = 0.08, max_dist: float = 420.0) -> void:
	if muted or master_vol <= 0.001 or sfx_vol <= 0.001:
		return
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp != null else null
	if cam != null:
		var dist := cam.get_screen_center_position().distance_to(world_pos)
		if dist >= max_dist:
			return
		var t := clampf((dist - 110.0) / maxf(1.0, max_dist - 110.0), 0.0, 1.0)
		vol_db -= t * t * 22.0
	play_sfx(sfx_name, vol_db, pitch_jitter)
