extends Node
## 统一开源商用音效、环境音与背景音乐管理器（支持多变体随机池、防爆音限流、距离衰减与音量调节）

const MAX_VOICES := 20
const MAX_VOICES_2D := 10
# 普通声部最多 17 个，给危险预警、受伤和稀有发现留空间。
const RESERVED_VOICES := 3
const PRIORITY_CUES := ["sfx_safe_lock", "sfx_curio", "sfx_sold", "sfx_extract_done", "sfx_boss_roar", "sfx_player_hurt", "sfx_parry_perfect", "sfx_execute", "sfx_heavy_execute", "sfx_heavy_shatter", "sfx_reveal_high", "sfx_armor_break", "sfx_storm_warning", "sfx_brood_call", "sfx_colossus_draw", "sfx_duke_draw", "sfx_warden_draw", "sfx_treasure"]
const DUCK_CUES := ["sfx_curio", "sfx_safe_lock", "sfx_hit_crit", "sfx_heavy_hit", "sfx_execute", "sfx_heavy_execute", "sfx_heavy_shatter", "sfx_parry_perfect", "sfx_armor_break", "sfx_explosion", "sfx_boss_roar", "sfx_treasure", "sfx_reveal_high", "sfx_sold", "sfx_auction_open", "sfx_extract_done", "sfx_bond_up"]
# 泰拉瑞亚式纯干声 UI/经营/拾取总线（0 混响，脆亮不发闷）
const UI_DRY_PREFIXES := ["sfx_ui_", "sfx_menu_", "sfx_page_", "sfx_pack_", "sfx_counter_", "sfx_reveal"]
const UI_DRY_CUES := ["sfx_page", "sfx_pack", "sfx_lens", "sfx_safe_lock", "sfx_curio", "sfx_coin", "sfx_bid", "sfx_sold", "sfx_unsold", "sfx_auction_open", "sfx_clue", "sfx_appraised", "sfx_affection", "sfx_bond_up", "sfx_treasure", "sfx_haul_return", "sfx_extract_tick", "sfx_extract_done", "sfx_fit", "sfx_reject", "sfx_chest_open", "sfx_rummage", "sfx_unlock", "sfx_lift_selector"]
# 死亡细胞式连击音高阶梯递增（短时间连打轻微升调增加爽感）
const COMBO_PITCH_CUES := ["sfx_hit", "sfx_hit_pierce", "sfx_hit_blunt", "sfx_hit_arrow", "sfx_hit_magic", "sfx_heavy_hit"]
# Relative trims from the captured master. Call sites still control distance and emphasis.
const CUE_TRIM_DB := {
	"sfx_bid": 5.0, "sfx_clue": 4.0, "sfx_counter_price": 2.0,
	"sfx_counter_seal": -7.5, "sfx_unsold": -3.0, "sfx_treasure": -1.5,
	"sfx_rivet_set": -5.0, "sfx_bomb_toss": -3.0, "sfx_boss_roar": -3.5,
	"sfx_heavy_execute": -3.0, "sfx_execute": -2.0, "sfx_heavy_hit": -2.0,
}
const RESERVED_2D := 2
var _duck_db := 0.0
var _sfx_reverb: AudioEffectReverb = null
var _music_lpf: AudioEffectLowPassFilter = null
var _duck_tween: Tween = null
var _bgm_fade_tween: Tween = null
var _last_combo_hit_ms: int = -2000
var _combo_pitch_step: int = 0
var _space_preset: String = "estate"
var _menu_muffle: bool = false
var _low_hp_tension: bool = false
var _heartbeat_cd: float = 0.0
const DEFAULT_COOLDOWN_MS := 42
const SETTINGS_PATH := "user://audio_settings.cfg"

var settings_path := SETTINGS_PATH

var _bgm_player: AudioStreamPlayer = null
var _bgm_player_alt: AudioStreamPlayer = null
var _amb_player: AudioStreamPlayer = null
var _current_bgm: String = ""
var _current_amb: String = ""
var _bgm_base_db: float = -9.0
var _amb_base_db: float = -16.0

var _variant_cache: Dictionary = {}   # sfx_name -> Array[AudioStream]
var _last_variant: Dictionary = {}    # sfx_name -> int
var _last_play_ms: Dictionary = {}    # sfx_name -> int
var _voices: Array[AudioStreamPlayer] = []
var _voices_2d: Array[AudioStreamPlayer2D] = []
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
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name().contains("headless"):
		muted = true
	else:
		_load_settings()
		get_tree().auto_accept_quit = false
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"Music"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_player)
	_bgm_player_alt = AudioStreamPlayer.new()
	_bgm_player_alt.bus = &"Music"
	_bgm_player_alt.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_player_alt)
	for player in [_bgm_player, _bgm_player_alt]:
		player.finished.connect(_on_bgm_finished.bind(player))
	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"Music"
	_amb_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_amb_player)
	_setup_space_reverb()
	_apply_channel_volumes()


func _process(delta: float) -> void:
	if muted or _quitting:
		return
	var tree := get_tree()
	var is_paused := tree != null and tree.paused
	if _music_lpf != null:
		var target_hz := 1450.0 if (is_paused or _menu_muffle) else (2600.0 if _low_hp_tension else 20500.0)
		if absf(_music_lpf.cutoff_hz - target_hz) > 12.0:
			_music_lpf.cutoff_hz = lerpf(_music_lpf.cutoff_hz, target_hz, clampf(delta * 7.5, 0.0, 1.0))
	if _low_hp_tension and _space_preset == "cave" and not is_paused and not _menu_muffle:
		_heartbeat_cd -= delta
		if _heartbeat_cd <= 0.0:
			_heartbeat_cd = 0.96
			play_sfx("sfx_heartbeat", -13.0, 0.03, 700, 1.0)
	else:
		_heartbeat_cd = minf(_heartbeat_cd, 0.25)


func _setup_space_reverb() -> void:
	if DisplayServer.get_name().contains("headless"):
		return
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	if sfx_bus >= 0:
		_sfx_reverb = AudioEffectReverb.new()
		_sfx_reverb.hipass = 0.16
		_sfx_reverb.spread = 0.72
		AudioServer.add_bus_effect(sfx_bus, _sfx_reverb)
		set_space_preset("estate")
	var music_bus := AudioServer.get_bus_index(&"Music")
	if music_bus >= 0:
		_music_lpf = AudioEffectLowPassFilter.new()
		_music_lpf.cutoff_hz = 20500.0
		_music_lpf.resonance = 0.5
		AudioServer.add_bus_effect(music_bus, _music_lpf)


## 场景空间混响切换：消除干声塑料感（"cave"=深渊石窟短混响，"estate"=维多利亚木石厅，"dry"=纯干声）
func set_space_preset(preset: String) -> void:
	_space_preset = preset
	if _sfx_reverb == null:
		return
	if preset == "cave":
		_sfx_reverb.room_size = 0.44
		_sfx_reverb.damping = 0.52
		_sfx_reverb.wet = 0.14
		_sfx_reverb.dry = 0.95
	elif preset == "estate":
		_sfx_reverb.room_size = 0.24
		_sfx_reverb.damping = 0.68
		_sfx_reverb.wet = 0.07
		_sfx_reverb.dry = 0.97
	else:
		_sfx_reverb.wet = 0.0
		_sfx_reverb.dry = 1.0


## 界面打开时柔和低通滤波 BGM（死亡细胞/哈迪斯式聚焦听感）
func set_menu_muffle(active: bool) -> void:
	_menu_muffle = active


## 残血濒死氛围（轻度压暗 BGM 并触发克制的低频心跳提示）
func set_low_hp_tension(active: bool) -> void:
	_low_hp_tension = active


# Lower the music bus independently of the two track fades. Repeated
# impacts extend the envelope without stacking reductions or resetting a fade.
func _set_duck(db: float) -> void:
	_duck_db = db
	_set_bus_level(&"Music", bgm_vol)


func _duck_bgm(drop_db := -4.5, recover_sec := 0.34) -> void:
	if muted or _bgm_player == null or not _bgm_player.playing: return
	if _duck_tween != null and _duck_tween.is_valid(): _duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_duck, _duck_db, drop_db, 0.025)
	_duck_tween.tween_interval(0.06)
	_duck_tween.tween_method(_set_duck, drop_db, 0.0, recover_sec).set_trans(Tween.TRANS_SINE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		quit_game()


func quit_game(exit_code := 0) -> void:
	if _quitting: return
	_quitting = true
	var drain := false
	muted = true
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer2D:
			drain = drain or child.stream != null
			child.stop()
			child.stream = null
	_variant_cache.clear()
	var tree := get_tree()
	if drain:
		# Mixer buffers advance in real time, even in accelerated fixed-FPS scenes.
		var headless := DisplayServer.get_name() == "headless"
		var wait_ms := maxi(400 if headless else 150, ceili(AudioServer.get_output_latency() * 2000))
		var deadline := Time.get_ticks_msec() + wait_ms
		while Time.get_ticks_msec() < deadline:
			if headless: OS.delay_msec(10)
			await tree.process_frame
	tree.quit(exit_code)


func set_volumes(p_master: float, p_bgm: float, p_sfx: float, persist := true) -> void:
	master_vol = clampf(p_master, 0.0, 1.0)
	bgm_vol = clampf(p_bgm, 0.0, 1.0)
	sfx_vol = clampf(p_sfx, 0.0, 1.0)
	_apply_channel_volumes()
	if persist: save_volumes()


func _vol_to_db(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(linear)


func _apply_channel_volumes() -> void:
	_set_bus_level(&"SFX", sfx_vol)
	if AudioServer.get_bus_index(&"UI") >= 0:
		_set_bus_level(&"UI", sfx_vol)
	_set_bus_level(&"Music", bgm_vol)


func _set_bus_level(bus_name: StringName, level: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	var gain := master_vol * level
	AudioServer.set_bus_volume_db(bus, _vol_to_db(gain) + (_duck_db if bus_name == &"Music" else 0.0))
	AudioServer.set_bus_mute(bus, muted or gain <= 0.001)


func save_volumes() -> void:
	if muted: return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_vol)
	cfg.set_value("audio", "bgm", bgm_vol)
	cfg.set_value("audio", "sfx", sfx_vol)
	cfg.save(settings_path)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	master_vol = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
	bgm_vol = clampf(float(cfg.get_value("audio", "bgm", 0.85)), 0.0, 1.0)
	sfx_vol = clampf(float(cfg.get_value("audio", "sfx", 0.90)), 0.0, 1.0)


func play_bgm(track_name: String, vol_db: float = -9.0, fade_sec: float = 1.15) -> void:
	if muted or _current_bgm == track_name:
		return
	var stream := _load_single_stream(track_name)
	if stream == null:
		return
	var had_prev := _current_bgm != "" and _bgm_player != null and _bgm_player.playing
	_current_bgm = track_name
	_bgm_base_db = vol_db
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	if had_prev and fade_sec > 0.05 and _bgm_player_alt != null:
		var old_p := _bgm_player
		_bgm_player = _bgm_player_alt
		_bgm_player_alt = old_p
		_bgm_player.stream = stream
		_bgm_player.volume_db = -42.0
		_bgm_player.play()
		_bgm_fade_tween = create_tween().set_parallel(true)
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", vol_db, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_bgm_fade_tween.tween_property(old_p, "volume_db", -48.0, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_bgm_fade_tween.chain().tween_callback(old_p.stop)
	else:
		_bgm_player_alt.stop()
		_bgm_player.stream = stream
		_bgm_player.volume_db = vol_db
		_bgm_player.play()


func _on_bgm_finished(source: AudioStreamPlayer) -> void:
	if source != _bgm_player: return
	if not muted and _bgm_player != null and _bgm_player.stream != null and _current_bgm != "":
		_bgm_player.play()


func stop_bgm(fade_sec: float = 0.0) -> void:
	if _duck_tween != null and _duck_tween.is_valid(): _duck_tween.kill()
	_set_duck(0.0)
	_current_bgm = ""
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	if _bgm_player_alt != null:
		_bgm_player_alt.stop()
	if _bgm_player == null:
		return
	if fade_sec > 0.05 and _bgm_player.playing:
		var p := _bgm_player
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.tween_property(p, "volume_db", -48.0, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_bgm_fade_tween.tween_callback(p.stop)
	else:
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
	_amb_player.volume_db = vol_db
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
	for ext in ["wav", "ogg", "mp3"]:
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


func _is_ui_dry_cue(sfx_name: String) -> bool:
	if sfx_name in UI_DRY_CUES:
		return true
	for p in UI_DRY_PREFIXES:
		if sfx_name.begins_with(p):
			return true
	return false


## 按物品稀有度播放阶梯式揭晓音效（白/绿/蓝/紫/金/遗物）
func play_rarity_reveal(tier: int) -> void:
	if tier == 6:
		play_sfx("sfx_treasure", -3.5, 0.03)
	elif tier == 0 or tier >= 5:
		play_sfx("sfx_reveal_high", -2.0, 0.04)
	elif tier == 4:
		play_sfx("sfx_reveal_epic", -3.2, 0.05)
	elif tier == 3:
		play_sfx("sfx_reveal_rare", -4.2, 0.06)
	else:
		play_sfx("sfx_reveal", -6.0, 0.09)


func play_sfx(sfx_name: String, vol_db: float = -4.0, pitch_jitter: float = 0.08, cooldown_ms: int = DEFAULT_COOLDOWN_MS, base_pitch := 1.0) -> void:
	if muted or master_vol <= 0.001 or sfx_vol <= 0.001:
		return
	var resolved_name := sfx_name
	if sfx_name == "sfx_step" and _space_preset == "estate":
		if not _resolve_variants("sfx_step_wood").is_empty():
			resolved_name = "sfx_step_wood"
	var now_ms := Time.get_ticks_msec()
	if cooldown_ms > 0 and _last_play_ms.has(resolved_name):
		if now_ms - int(_last_play_ms[resolved_name]) < cooldown_ms:
			return
	var variants := _resolve_variants(resolved_name)
	if variants.is_empty():
		return
	var player := _acquire_voice(resolved_name in PRIORITY_CUES)
	if player == null: return
	var idx := 0
	if variants.size() > 1:
		var prev := int(_last_variant.get(resolved_name, -1))
		idx = _rng.randi_range(0, variants.size() - 1) if prev < 0 else (prev + _rng.randi_range(1, variants.size() - 1)) % variants.size()
		_last_variant[resolved_name] = idx
	_last_play_ms[resolved_name] = now_ms
	if _is_ui_dry_cue(resolved_name) and AudioServer.get_bus_index(&"UI") >= 0:
		player.bus = &"UI"
	else:
		player.bus = &"SFX"
	var eff_pitch := base_pitch
	if resolved_name in COMBO_PITCH_CUES:
		if now_ms - _last_combo_hit_ms <= 1050:
			_combo_pitch_step = mini(4, _combo_pitch_step + 1)
		else:
			_combo_pitch_step = 0
		_last_combo_hit_ms = now_ms
		eff_pitch *= (1.0 + float(_combo_pitch_step) * 0.032)
	player.stream = variants[idx]
	player.volume_db = vol_db + float(CUE_TRIM_DB.get(resolved_name, 0.0))
	player.pitch_scale = _rng.randf_range(maxf(0.5, eff_pitch - pitch_jitter), eff_pitch + pitch_jitter)
	player.play()
	if resolved_name in DUCK_CUES:
		_duck_bgm(-4.5, 0.34)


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


func _acquire_voice_2d(priority: bool) -> AudioStreamPlayer2D:
	var limit := MAX_VOICES_2D if priority else MAX_VOICES_2D - RESERVED_2D
	for i in mini(_voices_2d.size(), limit):
		if not _voices_2d[i].playing:
			return _voices_2d[i]
	if _voices_2d.size() >= limit:
		return null
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.panning_strength = 1.65
	p.attenuation = 1.45
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	_voices_2d.append(p)
	return p


## 带 2D 左右声道定位与距离衰减的音效播放（用于怪物、爆炸与远处环境互动）
func play_sfx_at(sfx_name: String, world_pos: Vector2, vol_db: float = -4.0, pitch_jitter: float = 0.08, max_dist: float = 420.0) -> void:
	if muted or master_vol <= 0.001 or sfx_vol <= 0.001:
		return
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp != null else null
	if cam != null:
		var dist := cam.get_screen_center_position().distance_to(world_pos)
		if dist >= max_dist:
			return
		var now_ms := Time.get_ticks_msec()
		if _last_play_ms.has(sfx_name) and now_ms - int(_last_play_ms[sfx_name]) < DEFAULT_COOLDOWN_MS:
			return
		var variants := _resolve_variants(sfx_name)
		if variants.is_empty():
			return
		var p2d := _acquire_voice_2d(sfx_name in PRIORITY_CUES)
		if p2d != null:
			var idx := 0
			if variants.size() > 1:
				var prev := int(_last_variant.get(sfx_name, -1))
				idx = _rng.randi_range(0, variants.size() - 1) if prev < 0 else (prev + _rng.randi_range(1, variants.size() - 1)) % variants.size()
				_last_variant[sfx_name] = idx
			_last_play_ms[sfx_name] = now_ms
			p2d.global_position = world_pos
			p2d.max_distance = maxf(180.0, max_dist)
			p2d.stream = variants[idx]
			p2d.volume_db = vol_db + float(CUE_TRIM_DB.get(sfx_name, 0.0))
			p2d.pitch_scale = _rng.randf_range(maxf(0.5, 1.0 - pitch_jitter), 1.0 + pitch_jitter)
			p2d.play()
			if sfx_name in DUCK_CUES:
				_duck_bgm(-4.5, 0.34)
		# A full positional pool must not replay a distant sound at center.
		return
	play_sfx(sfx_name, vol_db, pitch_jitter)
