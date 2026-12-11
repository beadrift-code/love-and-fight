extends Node

const CUES := ["pack", "fit", "reject", "page", "bid", "auction_open", "sold", "unsold", "lens", "clue", "appraised", "armor_break", "armor_block", "armor_graze", "forge", "reforge", "gate", "unlock", "storm_warning", "treasure", "affection", "mine_ore", "mine_rock", "mine_break", "parry_perfect"]
var failures := 0


func _ready() -> void:
	AudioManager.muted = false
	for cue in CUES:
		var expected := 2 if cue in ["pack", "page", "mine_ore", "mine_rock"] else 1
		_check(AudioManager._resolve_variants("sfx_" + cue).size() == expected, cue)

	for pair: Array in CaveEnemy.ATTACK_SOUNDS.values():
		for cue: String in pair:
			_check(not AudioManager._resolve_variants(cue).is_empty(), cue)
	for cue in ["brace", "weapon_ready", "draw_string", "string_ready", "heavy_stagger", "heavy_shatter", "heavy_execute", "bow_loose", "storm_strike", "spore_fuse", "spore_burst", "star_cast"]:
		_check(not AudioManager._resolve_variants("sfx_" + cue).is_empty(), cue)
	_check(AudioManager._resolve_variants("sfx_heavy_hit").size() == 2, "heavy contact variants")

	var bus := AudioServer.get_bus_index(&"SFX")
	_check(bus > 0 and AudioServer.get_bus_index(&"Music") > 0, "mix buses")
	_check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "master limiter")
	AudioManager.play_sfx("sfx_pack", -9, 0, 0)
	var first: int = AudioManager._last_variant["sfx_pack"]
	AudioManager.play_sfx("sfx_pack", -9, 0, 0)
	_check(first != AudioManager._last_variant["sfx_pack"], "successive variants")
	AudioManager.play_sfx("sfx_pack", -9, 0, 500)
	_check(AudioManager._voices.size() == 2, "cooldown")
	for i in 25:
		AudioManager.play_sfx("sfx_bid", -20, 0, 0)
	_check(AudioManager._voices.size() == 17, "reserved voices")
	for cue in ["sfx_boss_roar", "sfx_parry_perfect", "sfx_player_hurt"]:
		AudioManager.play_sfx(cue, -20, 0, 0)
	_check(AudioManager._voices.size() == 20, "important cues admitted")
	AudioManager.muted = true
	_check(AudioServer.is_bus_mute(bus), "live mute")
	AudioManager.set_volumes(1.0, 0.85, 0.5)
	AudioManager.muted = false
	_check(is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5)), "live gain")
	for voice in AudioManager._voices:
		voice.stop()
	AudioManager.play_sfx("sfx_pack", -12, 0, 0)
	_check(AudioManager._voices[0].playing and AudioManager._voices[0].bus == &"SFX", "reuse")
	AudioManager._voices[0].stop()
	var preview := OS.get_environment("LAF_SFX_PREVIEW")
	if not preview.is_empty():
		await _record_preview(preview)
	# Give the dummy mixer time to release the stopped stress-test streams.
	await get_tree().create_timer(1.2, true, false, true).timeout
	print("AUDIO REHEARSAL: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _record_preview(path: String) -> void:
	AudioManager.muted = true
	AudioManager.set_volumes(1.0, 0.85, 0.9)
	AudioManager.muted = false
	await get_tree().create_timer(0.25).timeout
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	# 同游戏的总线与事件音量；依次演示背包、回收、拍卖和护甲命中。
	for entry in [["pack",-7],["fit",-6],["reject",-9],["lens",-12],["clue",-13],["appraised",-7],["auction_open",-10],["bid",-10],["bid",-10],["sold",-4],["unsold",-7],["armor_block",-5],["armor_graze",-6],["armor_break",-3],["storm_warning",-4],["treasure",-4]]:
		AudioManager.play_sfx("sfx_" + str(entry[0]), float(entry[1]), 0, 0)
		await get_tree().create_timer(0.75).timeout
	await get_tree().create_timer(0.65).timeout
	recorder.set_recording_active(false)
	var clip := recorder.get_recording()
	_check(clip != null and clip.get_length() > 9 and clip.save_to_wav(path) == OK, "master recording")
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0)-1)
