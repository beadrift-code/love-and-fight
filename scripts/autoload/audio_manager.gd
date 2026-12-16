extends Node
## 音效、环境音与配乐。提示声保留独立的干声通道，共用玩家的音效音量。

const MAX_VOICES := 20
const MAX_VOICES_2D := 10
# 普通声部最多 17 个，给危险预警、受伤和稀有发现留空间。
const RESERVED_VOICES := 3
const HEAVY_CONTACTS := ["sfx_impact_chop", "sfx_impact_crush", "sfx_impact_crit", "sfx_impact_stun", "sfx_arena_core"]
const PRIORITY_CUES := ["sfx_clock_seal", "sfx_clock_latch", "sfx_clock_glass", "sfx_auction_rush", "sfx_auction_wait", "sfx_auction_answer", "sfx_auction_break", "sfx_auction_empty", "sfx_auction_gilt",
	"sfx_counter_twins", "sfx_counter_glint", "sfx_counter_flip", "sfx_counter_loss",
	"sfx_arena_fall", "sfx_impact_execute", "sfx_impact_finish", "sfx_impact_shatter", "sfx_impact_break", "sfx_impact_stagger",
	"sfx_safe_lock", "sfx_curio", "sfx_sold", "sfx_boss_roar", "sfx_execute", "sfx_heavy_execute", "sfx_heavy_shatter", "sfx_reveal_high", "sfx_armor_break", "sfx_treasure", "sfx_exhibit", "sfx_boss_die"]
# 关键时刻短暂压低场景声。数值单位为 dB，远处的提示声不改变近处的混音。
const SIGNALS := {
	"sfx_core_open": -5.5, "sfx_storm_warning": -4.5, "sfx_spore_fuse": -3.5,
	"sfx_player_hurt": -3.0, "sfx_plate_fail": -4.0, "sfx_parry_perfect": -4.0,
	"sfx_east_gate": -3.5, "sfx_extract_tick": -3.5, "sfx_extract_break": -4.0, "sfx_extract_done": -5.0,
	"sfx_raid_lost": -5.0, "sfx_miasma_far": -2.0, "sfx_miasma_near": -3.0, "sfx_miasma_surge": -4.0,
	"sfx_brood_call": -2.5, "sfx_colossus_draw": -2.5, "sfx_duke_draw": -2.5, "sfx_warden_draw": -2.5,
}
const HIGHLIGHTS := ["sfx_curio", "sfx_treasure", "sfx_sold", "sfx_reveal_high", "sfx_exhibit",
	"sfx_bond_up", "sfx_boss_die", "sfx_arena_fall", "sfx_raid_lost", "sfx_extract_done"]
const ACCENTS := ["sfx_impact_execute", "sfx_impact_finish", "sfx_impact_shatter", "sfx_impact_break", "sfx_impact_stagger",
	"sfx_safe_lock", "sfx_hit_crit", "sfx_heavy_hit", "sfx_armor_break", "sfx_auction_open",
	"sfx_execute", "sfx_heavy_execute", "sfx_heavy_shatter", "sfx_explosion", "sfx_boss_roar"]
const UI_DRY_PREFIXES := ["sfx_clock_", "sfx_auction_", "sfx_ui_", "sfx_menu_", "sfx_page_", "sfx_pack_", "sfx_counter_", "sfx_reveal", "sfx_wish_"]
const UI_DRY_CUES := ["sfx_page", "sfx_pack", "sfx_lens", "sfx_safe_lock", "sfx_curio", "sfx_coin", "sfx_bid", "sfx_sold", "sfx_unsold", "sfx_auction_open", "sfx_clue", "sfx_appraised", "sfx_affection", "sfx_bond_up", "sfx_treasure", "sfx_haul_return", "sfx_exhibit", "sfx_fit", "sfx_reject", "sfx_chest_open", "sfx_rummage", "sfx_unlock", "sfx_lift_selector"]
# 死亡细胞式连击音高阶梯递增（短时间连打轻微升调增加爽感）
const COMBO_PITCH_CUES := ["sfx_impact_cut", "sfx_impact_pierce", "sfx_hit", "sfx_hit_pierce", "sfx_hit_blunt", "sfx_hit_arrow", "sfx_hit_magic", "sfx_heavy_hit"]
# Relative trims from the captured master. Call sites still control distance and emphasis.
const CUE_TRIM_DB := {
	"sfx_bid": 4.0, "sfx_clue": 2.5, "sfx_counter_price": 1.0,
	"sfx_counter_seal": -7.5, "sfx_treasure": -1.5,
	"sfx_rivet_set": -5.0, "sfx_bomb_toss": -3.0, "sfx_boss_roar": -3.5,
	"sfx_heavy_execute": -3.0, "sfx_execute": -2.0, "sfx_heavy_hit": -2.0,
	"sfx_storm_strike": -3.0, "sfx_explosion": -2.5, "sfx_meteor_slam": -4.0,
	"sfx_warden_rune": -2.0, "sfx_rivet_fire": -2.0, "sfx_chain_swing": -1.5,
	"sfx_bone_cast": -2.0, "sfx_wpn_mace_swing": -1.5, "sfx_bell": -4.5,
	"sfx_extract_tick": 1.0, "sfx_extract_done": -1.0, "sfx_extract_smoke": -3.0,
	"sfx_spore_fuse": 2.0, "sfx_plate_fail": 1.0,
	"sfx_safe_lock": 1.5, "sfx_curio": 1.0, "sfx_rummage": -2.0,
	"sfx_reload": 2.5, "sfx_reload_jam": 2.5, "sfx_draw_string": 3.0,
	"sfx_mine_break": -1.5, "sfx_heartbeat": -2.0, "sfx_reveal": -3.0,
	"sfx_room_floor": -2.5, "sfx_room_seat": -1.5, "sfx_room_luna": -2.0,
	"sfx_room_arachne": -1.0, "sfx_room_celine": -1.5, "sfx_step_loam": -2.0,
	"sfx_dig_soil": -2.0, "sfx_dig_crystal": -1.5, "sfx_dig_denied": -1.5,
}
const RESERVED_2D := 2
var _duck_db := 0.0
var _focus_db := 0.0
var _focus_target := 0.0
var _focus_left := 0.0
var _accent_ready_ms := 0
var _highlight_until_ms := 0
var _sfx_reverb: AudioEffectReverb = null
var _music_lpf: AudioEffectLowPassFilter = null
var _duck_tween: Tween = null
var _bgm_fade_tween: Tween = null
var _amb_fade_tween: Tween
var _swing_voice: AudioStreamPlayer
var _last_combo_hit_ms: int = -2000
var _combo_pitch_step: int = 0
var _space_preset: String = "estate"
var _menu_muffle: bool = false
var _low_hp_tension: bool = false
var _heartbeat_cd: float = 0.0
const DEFAULT_COOLDOWN_MS := 42
const SETTINGS_PATH := "user://audio_settings.cfg"

var settings_path := SETTINGS_PATH
var reduce_shake := false
var reduce_flash := false

var _bgm_player: AudioStreamPlayer = null
var _bgm_player_alt: AudioStreamPlayer = null
var _amb_player: AudioStreamPlayer = null
var _amb_player_alt: AudioStreamPlayer
var _current_bgm: String = ""
var _estate_bookmarks: Dictionary = {}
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
	_amb_player_alt = AudioStreamPlayer.new()
	for player in [_amb_player, _amb_player_alt]:
		player.bus = &"Ambience"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.finished.connect(_on_amb_finished.bind(player))
		add_child(player)
	_setup_space_reverb()
	_apply_channel_volumes()


func _process(delta: float) -> void:
	_update_focus(delta)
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
			if _focus_db > -1.0:
				play_sfx("sfx_heartbeat", -13.0, 0.03, 700, 1.0)
	else:
		_heartbeat_cd = minf(_heartbeat_cd, 0.25)


func _setup_space_reverb() -> void:
	if _sfx_reverb != null or (muted and DisplayServer.get_name().contains("headless")):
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


func _duck_bgm(drop_db := -4.5, recover_sec := 0.34, hold_sec := 0.06) -> void:
	if muted or _bgm_player == null or not _bgm_player.playing: return
	if _duck_db < drop_db - 0.1: return
	if _duck_tween != null and _duck_tween.is_valid(): _duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_duck, _duck_db, drop_db, 0.025)
	_duck_tween.tween_interval(hold_sec)
	_duck_tween.tween_method(_set_duck, drop_db, 0.0, recover_sec).set_trans(Tween.TRANS_SINE)


func _update_focus(delta: float) -> void:
	if _focus_left <= 0.0 and _focus_db == 0.0: return
	_focus_left = maxf(0.0, _focus_left - delta)
	if _focus_left <= 0.0: _focus_target = 0.0
	var speed := 350.0 if _focus_target < _focus_db else 19.0
	var next := move_toward(_focus_db, _focus_target, speed * delta)
	if next == _focus_db: return
	_focus_db = next
	for bus in [&"SFX", &"Ambience", &"UI"]:
		_set_bus_level(bus, sfx_vol)


func _emphasize(cue: String, now: int, proximity := 1.0) -> void:
	# Only successfully started cues can change the mix. A far attack stays directional.
	if proximity <= 0.0: return
	if SIGNALS.has(cue):
		_focus_target = minf(_focus_target, float(SIGNALS[cue]) * proximity)
		_focus_left = maxf(_focus_left, 0.16 if cue in ["sfx_core_open", "sfx_extract_done", "sfx_raid_lost"] else 0.095)
	if cue.begins_with("sfx_wish_"):
		_highlight_until_ms = now + 850
		_duck_bgm(-6.0, 0.64, 2.15 if cue == "sfx_wish_vivian" else 0.64)
	elif cue in HIGHLIGHTS:
		_highlight_until_ms = now + 430
		_duck_bgm(-5.0 * proximity, 0.58)
	elif SIGNALS.has(cue):
		_duck_bgm(float(SIGNALS[cue]) * proximity, 0.26)
	elif cue.begins_with("sfx_arena_strike_") or cue == "sfx_arena_core" or cue in ["sfx_impact_execute", "sfx_impact_shatter", "sfx_impact_finish"]:
		_accent_ready_ms = now + 260
		_duck_bgm(-3.5 * proximity, 0.23, 0.07)
	elif cue in HEAVY_CONTACTS and now >= _accent_ready_ms:
		_accent_ready_ms = now + 240
		_duck_bgm(-2.8 * proximity, 0.18, 0.045)
	elif cue in ACCENTS and now >= _accent_ready_ms:
		_accent_ready_ms = now + 280
		_duck_bgm(-2.0 * proximity, 0.24)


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
	for bus in [&"SFX", &"Ambience", &"UI", &"Signals"]:
		_set_bus_level(bus, sfx_vol)
	_set_bus_level(&"Music", bgm_vol)


func _set_bus_level(bus_name: StringName, level: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0: return
	var gain := master_vol * level
	var trim := 0.0
	match bus_name:
		&"Music": trim = _duck_db
		&"SFX", &"Ambience": trim = _focus_db
		&"UI": trim = _focus_db * 0.6
	AudioServer.set_bus_volume_db(bus, _vol_to_db(gain) + trim)
	AudioServer.set_bus_mute(bus, muted or gain <= 0.001)


func save_volumes() -> void:
	if muted: return
	var cfg := ConfigFile.new()
	cfg.set_value("comfort","reduce_shake",reduce_shake)
	cfg.set_value("comfort","reduce_flash",reduce_flash)
	cfg.set_value("audio", "master", master_vol)
	cfg.set_value("audio", "bgm", bgm_vol)
	cfg.set_value("audio", "sfx", sfx_vol)
	cfg.save(settings_path)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	reduce_shake = bool(cfg.get_value("comfort","reduce_shake",false))
	reduce_flash = bool(cfg.get_value("comfort","reduce_flash",false))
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
	# Let the street and house continue their phrases across short visits.
	if track_name not in ["bgm_hub", "bgm_manor", "bgm_auction"]:
		_estate_bookmarks.clear()
	elif had_prev and _current_bgm in ["bgm_hub", "bgm_manor"]:
		_estate_bookmarks[_current_bgm] = _bgm_player.get_playback_position()
	var resume := float(_estate_bookmarks.get(track_name, 0.0))
	if resume >= stream.get_length() - 1.0: resume = 0.0
	_current_bgm = track_name
	_bgm_base_db = vol_db
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	if had_prev and fade_sec > 0.05 and _bgm_player_alt != null:
		var old_p := _bgm_player
		_bgm_player = _bgm_player_alt
		_bgm_player_alt = old_p
		_bgm_fade_tween = _crossfade(_bgm_player, old_p, stream, vol_db, fade_sec, resume)
	else:
		_bgm_player_alt.stop()
		_bgm_player.stream = stream
		_bgm_player.volume_db = vol_db
		_bgm_player.play(resume)


func _crossfade(incoming: AudioStreamPlayer, outgoing: AudioStreamPlayer, stream: AudioStream, level: float, seconds: float, start := 0.0) -> Tween:
	# A sine/cosine pair in linear gain avoids the dip halfway between two dB ramps.
	if not incoming.playing or incoming.stream != stream:
		incoming.stream = stream
		incoming.volume_db = -80.0
		incoming.play(start)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(incoming, "volume_linear", db_to_linear(level), seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade.tween_property(outgoing, "volume_linear", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fade.chain().tween_callback(outgoing.stop)
	return fade


func _on_bgm_finished(source: AudioStreamPlayer) -> void:
	if source != _bgm_player: return
	if not _quitting and _bgm_player != null and _bgm_player.stream != null and _current_bgm != "":
		_bgm_player.play()


func stop_bgm(fade_sec: float = 0.0) -> void:
	_estate_bookmarks.clear()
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
	if _amb_fade_tween != null and _amb_fade_tween.is_valid(): _amb_fade_tween.kill()
	if _amb_player.playing:
		var old := _amb_player
		_amb_player = _amb_player_alt
		_amb_player_alt = old
		_amb_fade_tween = _crossfade(_amb_player, old, stream, vol_db, 0.45)
		return
	_amb_player_alt.stop()
	_amb_player.stream = stream
	_amb_player.volume_db = vol_db
	_amb_player.play()


func _on_amb_finished(source: AudioStreamPlayer) -> void:
	if not _quitting and source == _amb_player and not _current_amb.is_empty():
		source.play()


func stop_ambience() -> void:
	_current_amb = ""
	if _amb_fade_tween != null and _amb_fade_tween.is_valid(): _amb_fade_tween.kill()
	if _amb_player_alt != null: _amb_player_alt.stop()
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


func _pick_stream(cue: String, variants: Array, now: int) -> AudioStream:
	_last_play_ms[cue] = now
	if variants.size() == 1: return variants[0]
	var prev := int(_last_variant.get(cue, -1))
	var index := _rng.randi_range(0, variants.size() - 1) if prev < 0 else (prev + _rng.randi_range(1, variants.size() - 1)) % variants.size()
	_last_variant[cue] = index
	return variants[index]


func _rank(cue: String) -> int:
	if SIGNALS.has(cue): return 2
	if cue in HEAVY_CONTACTS or cue.begins_with("sfx_arena_strike_") or cue.begins_with("sfx_arena_guard_"): return 1
	return 1 if cue in PRIORITY_CUES or cue.begins_with("sfx_wish_") else 0


func _trim(cue: String, now: int) -> float:
	var db := float(CUE_TRIM_DB.get(cue, 0.0))
	if now < _highlight_until_ms and cue in ["sfx_pack", "sfx_rummage", "sfx_reveal", "sfx_counter_unfold", "sfx_ui_detent"]:
		db -= 6.0
	return db


func play_sfx(sfx_name: String, vol_db: float = -4.0, pitch_jitter: float = 0.08, cooldown_ms: int = DEFAULT_COOLDOWN_MS, base_pitch := 1.0, melee_swing := false) -> void:
	if melee_swing: _swing_voice = null
	if muted or master_vol <= 0.001 or sfx_vol <= 0.001: return
	var cue := sfx_name
	var now := Time.get_ticks_msec()
	if cooldown_ms > 0 and now - int(_last_play_ms.get(cue, -cooldown_ms)) < cooldown_ms: return
	var variants := _resolve_variants(cue)
	if variants.is_empty(): return
	var rank := _rank(cue)
	var player := _acquire_voice(rank)
	if player == null: return
	# 声部会重复利用。空挥不衰减，也不让下一次命中压低已经复用的声部。
	if player == _swing_voice: _swing_voice = null
	if melee_swing: _swing_voice = player
	player.set_meta(&"rank", rank)
	player.bus = &"Signals" if rank == 2 else (&"UI" if _is_ui_dry_cue(cue) else &"SFX")
	if cue in COMBO_PITCH_CUES:
		var gap := now - _last_combo_hit_ms
		if gap > 1050: _combo_pitch_step = 0
		elif gap > 45: _combo_pitch_step = mini(4, _combo_pitch_step + 1)
		_last_combo_hit_ms = now
		base_pitch *= 1.0 + float(_combo_pitch_step) * 0.032
	player.stream = _pick_stream(cue, variants, now)
	player.volume_db = vol_db + _trim(cue, now)
	player.pitch_scale = _rng.randf_range(maxf(0.5, base_pitch - pitch_jitter), base_pitch + pitch_jitter)
	player.play()
	_emphasize(cue, now)


func land_melee_swing() -> void:
	if is_instance_valid(_swing_voice) and _swing_voice.playing:
		_swing_voice.volume_db -= 7.0
	_swing_voice = null


# When even the reserve is occupied, replace only a lower-priority voice.
func _reclaim(pool: Array, rank: int) -> Node:
	if rank == 0: return null
	var best: Node
	var lowest := rank
	var quietest := INF
	for voice in pool:
		var other := int(voice.get_meta(&"rank", 0))
		if other >= rank or other > lowest: continue
		if other == lowest and voice.volume_db >= quietest: continue
		best = voice
		lowest = other
		quietest = voice.volume_db
	if best != null: best.stop()
	return best


func _acquire_voice(rank: int) -> AudioStreamPlayer:
	var limit := MAX_VOICES if rank > 0 else MAX_VOICES - RESERVED_VOICES
	for i in mini(_voices.size(), limit):
		if not _voices[i].playing:
			return _voices[i]
	if _voices.size() >= limit:
		return _reclaim(_voices, rank) as AudioStreamPlayer
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	_voices.append(player)
	return player


func _acquire_voice_2d(rank: int) -> AudioStreamPlayer2D:
	var limit := MAX_VOICES_2D if rank > 0 else MAX_VOICES_2D - RESERVED_2D
	for i in mini(_voices_2d.size(), limit):
		if not _voices_2d[i].playing:
			return _voices_2d[i]
	if _voices_2d.size() >= limit:
		return _reclaim(_voices_2d, rank) as AudioStreamPlayer2D
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.panning_strength = 1.65
	p.attenuation = 1.45
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	_voices_2d.append(p)
	return p


## The interior is on a CanvasLayer. Convert its projected displacement to
## listener coordinates so a room on the left still sounds left of the player.
func play_room_sfx(cue: String, offset: Vector2, level: float, variation := 0.035) -> void:
	if muted or offset.length() > 265.0: return
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		play_sfx(cue, level, variation)
		return
	var source := camera.get_screen_center_position() + offset / camera.zoom
	play_sfx_at(cue, source, level, variation, 420.0 / camera.zoom.x)


## 来自场景的音效保留方向。即使空间声道已满，也不将远处事件重播在正中。
func play_sfx_at(sfx_name: String, world_pos: Vector2, vol_db: float = -4.0, pitch_jitter: float = 0.08, max_dist: float = 420.0) -> void:
	if muted or master_vol <= 0.001 or sfx_vol <= 0.001 or max_dist <= 0.0: return
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp != null else null
	if cam == null:
		play_sfx(sfx_name, vol_db, pitch_jitter)
		return
	var dist := cam.get_screen_center_position().distance_to(world_pos)
	if dist >= max_dist: return
	var now := Time.get_ticks_msec()
	if now - int(_last_play_ms.get(sfx_name, -DEFAULT_COOLDOWN_MS)) < DEFAULT_COOLDOWN_MS: return
	var variants := _resolve_variants(sfx_name)
	if variants.is_empty(): return
	var rank := _rank(sfx_name)
	var voice := _acquire_voice_2d(rank)
	if voice == null: return
	voice.set_meta(&"rank", rank)
	voice.bus = &"Signals" if rank == 2 else &"SFX"
	voice.attenuation = 0.8 if rank == 2 else 1.45
	if sfx_name.begins_with("sfx_arena_strike_") or sfx_name == "sfx_arena_fall":
		voice.attenuation = 0.90
	voice.global_position = world_pos
	voice.max_distance = max_dist
	voice.stream = _pick_stream(sfx_name, variants, now)
	voice.volume_db = vol_db + _trim(sfx_name, now)
	voice.pitch_scale = _rng.randf_range(maxf(0.5, 1.0 - pitch_jitter), 1.0 + pitch_jitter)
	voice.play()
	_emphasize(sfx_name, now, 1.0 - smoothstep(0.35, 0.82, dist / max_dist))
