extends Node

const CUES := ["bell", "counter_unfold", "safe_lock", "curio", "pack", "fit", "reject", "page", "bid", "auction_open", "sold", "unsold", "lens", "clue", "appraised", "armor_break", "armor_block", "armor_graze", "forge", "reforge", "gate", "unlock", "storm_warning", "treasure", "affection", "mine_ore", "mine_rock", "mine_break", "parry_perfect"]
var failures := 0


func _ready() -> void:
	AudioManager.muted = false
	AudioManager._setup_space_reverb()
	_check(AudioManager._sfx_reverb != null and AudioManager._music_lpf != null, "world and music effects present")
	_check_room_and_score()
	for cue in AudioManager.SIGNALS.keys() + AudioManager.HIGHLIGHTS:
		_check(not AudioManager._resolve_variants(cue).is_empty(), cue)
	for guest: String in preload("res://scripts/data/estate_journey.gd").WISHES:
		var cue := "sfx_wish_" + guest
		_check(AudioManager._resolve_variants(cue).size() == 1 and AudioManager._is_ui_dry_cue(cue), cue)
	_check(AudioManager._resolve_variants("sfx_pact_leap").size() == 2, "two pact leap variations")
	_check_impacts()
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
	AudioManager.play_sfx("sfx_extract_tick", -5.5, 0, 0)
	_check(AudioManager._voices.size() == 20 and AudioManager._last_play_ms.has("sfx_extract_tick"), "countdown survives a full pool")
	_check(AudioManager._voices[0].bus == &"UI" and AudioManager._voices[2].bus == &"Signals", "quietest nonessential voice replaced first")
	AudioManager.muted = true
	_check(AudioServer.is_bus_mute(bus), "live mute")
	AudioManager.set_volumes(1.0, 0.85, 0.5)
	AudioManager.muted = false
	_check(is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5)), "live gain")
	for voice in AudioManager._voices:
		voice.stop()
	AudioManager.play_sfx("sfx_pack", -12, 0, 0)
	_check(AudioManager._voices[0].playing and AudioManager._voices[0].bus == &"UI", "pack reuses a dry UI voice")
	AudioManager._voices[0].stop()
	for cue in ["sfx_page","sfx_lens","sfx_safe_lock","sfx_curio"]:
		AudioManager.play_sfx(cue,-12,0,0)
		_check(AudioManager._voices[0].bus == &"UI",cue+" bypasses cave reverb")
		AudioManager._voices[0].stop()
	AudioManager.play_sfx("sfx_hit",-12,0,0)
	_check(AudioManager._voices[0].bus == &"SFX","reused world sound leaves UI bus")
	AudioManager._voices[0].stop()
	AudioManager.play_bgm("bgm_hub",-9.0,0.0)
	AudioManager.play_bgm("bgm_auction",-8.5,1.0)
	var fading := AudioManager._bgm_player.volume_db
	AudioManager.play_ambience("amb_estate")
	AudioManager.set_volumes(1.0,0.8,0.7,false)
	_check(is_equal_approx(AudioManager._bgm_player.volume_db,fading),"mix changes preserve fades")
	AudioManager._duck_bgm()
	# Advance the tween directly so a slow first frame cannot skip its hold phase.
	if AudioManager._duck_tween != null:
		AudioManager._duck_tween.custom_step(0.06)
	var music := AudioServer.get_bus_index(&"Music")
	_check(AudioServer.get_bus_volume_db(music) < linear_to_db(0.8)-1.0,"duck during crossfade")
	AudioManager.play_bgm("bgm_raid",-9.0,0.0)
	_check(not AudioManager._bgm_player_alt.playing,"interrupted crossfade stops outgoing track")
	AudioManager.play_ambience("amb_mine_cave", -13.0)
	_check(AudioManager._amb_player_alt.playing and AudioManager._amb_player.bus == &"Ambience", "room tone overlaps without passing through the music bus")
	AudioManager._amb_fade_tween.custom_step(0.225)
	var midpoint := lerpf(db_to_linear(-80.0), db_to_linear(-13.0), sqrt(0.5))
	_check(is_equal_approx(AudioManager._amb_player.volume_linear, midpoint) and
		is_equal_approx(AudioManager._amb_player_alt.volume_linear, db_to_linear(-16.0) * sqrt(0.5)), "equal-power midpoint")
	AudioManager.stop_bgm()
	AudioManager.stop_ambience()
	_check(not AudioManager._amb_player_alt.playing and not AudioManager._amb_player.playing, "no outgoing ambience survives a stop")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(music),linear_to_db(0.8)),"duck cleared")
	_check_focus()
	_check_swing_and_arena()
	var preview := OS.get_environment("LAF_SFX_PREVIEW")
	if not preview.is_empty():
		await _record_preview(preview)
	# Give the dummy mixer time to release the stopped stress-test streams.
	await get_tree().create_timer(1.2, true, false, true).timeout
	print("AUDIO REHEARSAL: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)


func _check_impacts() -> void:
	var counts := {"cut": 3, "chop": 2, "crush": 2, "crit": 1, "break": 1, "shatter": 1, "stagger": 1, "finish": 1, "execute": 1, "pierce": 2, "bash": 1, "stun": 1}
	for key: String in counts:
		var cue := "sfx_impact_" + key
		var variants := AudioManager._resolve_variants(cue)
		_check(variants.size() == counts[key], cue + " variation count")
		for stream: AudioStream in variants:
			_check(stream.get_length() > 0.15 and stream.get_length() <= 0.42, cue + " tail")
		_check((cue in AudioManager.COMBO_PITCH_CUES) == (key in ["cut", "pierce"]), cue + " combo pitch")
		if key in ["break", "shatter", "stagger", "finish", "execute"]:
			_check(AudioManager._rank(cue) == 1, cue + " below danger alerts")
	# subtype, outcome, crit, execution, armor break, stagger, heavy, expected cue
	for hit: Array in [
		["sword", "full", false, false, false, false, false, "impact_cut"],
		["blade", "partial", true, false, false, false, false, "impact_cut"],
		["shortbow", "full", false, false, false, false, false, "hit_arrow"],
		["dagger", "full", false, false, false, false, false, "impact_pierce"],
		["sword", "full", true, false, false, false, false, "impact_crit"],
		["sword", "full", false, true, false, false, false, "impact_finish"],
		["sword", "full", false, false, true, false, false, "impact_break"],
		["shield", "full", false, false, false, false, false, "impact_bash"],
		["spear", "full", false, false, false, true, false, "impact_stun"],
		["axe", "full", false, false, false, false, true, "impact_chop"],
		["mace", "partial", false, false, false, false, true, "impact_crush"],
		["flail", "block", false, false, false, false, true, "armor_block"],
		["axe", "full", true, false, false, true, true, "impact_stagger"],
		["axe", "full", true, false, true, true, true, "impact_shatter"],
		["axe", "full", true, true, true, true, true, "impact_execute"],
	]:
		var actual := CombatFeedback._impact_cue(hit[0], hit[1], hit[2], hit[3], hit[4], hit[5], hit[6])
		_check(actual == "sfx_" + hit[7], "impact routing " + str(hit))


func _check_swing_and_arena() -> void:
	for player in AudioManager._voices: player.stop()
	AudioManager.play_sfx("sfx_wpn_axe_swing", -4, 0, 0, 1.0, true)
	var swing := AudioManager._swing_voice
	_check(swing != null and is_equal_approx(swing.volume_db, -4.0), "full swing on miss")
	AudioManager.land_melee_swing()
	AudioManager.land_melee_swing()
	_check(is_equal_approx(swing.volume_db, -11.0), "one swing reduction for a cleave")
	swing.stop()
	AudioManager.play_sfx("sfx_slash", -5, 0, 0, 1.0, true)
	AudioManager._swing_voice.stop()
	AudioManager.play_sfx("sfx_pack", -8, 0, 0)
	var before := swing.volume_db
	AudioManager.land_melee_swing()
	_check(is_equal_approx(swing.volume_db, before), "reused voice protected")
	var strikes := {}
	for kind in CaveEnemy.BOSS_KINDS:
		var warning := CombatFeedback.arena_warning(kind)
		var strike := CombatFeedback.arena_strike(kind)
		var guard := CombatFeedback.arena_contact(kind, true, false)
		var body := CombatFeedback.arena_contact(kind, false, false)
		_check(AudioManager._rank(warning) == 2 and AudioManager._rank(strike) == 1, kind + " warning priority")
		_check(guard != body and CombatFeedback.arena_contact(kind, true, true) == guard, kind + " closed guard")
		_check(CombatFeedback.arena_contact(kind, false, true) == "sfx_arena_core", kind + " exposed")
		for cue in [strike, guard, body]:
			_check(AudioManager._resolve_variants(cue).size() == 1, cue)
		strikes[strike] = true
	_check(strikes.size() == 4, "distinct arena releases")
	_check(AudioManager._resolve_variants("sfx_arena_core").size() == 2, "alternating core impacts")
	_check(AudioManager._resolve_variants("sfx_arena_fall").size() == 1, "boss collapse")


func _check_room_and_score() -> void:
	for stem in ["title", "manor", "escape"]:
		var stream := AudioManager._load_single_stream("bgm_"+stem) as AudioStreamOggVorbis
		_check(stream != null and stream.loop and stream.loop_offset > 0.0 and stream.get_length() - stream.loop_offset > 120.0, "first phrase and repeat point for "+stem)
	var air := AudioManager._load_single_stream("amb_manor") as AudioStreamWAV
	_check(air != null and air.loop_mode == AudioStreamWAV.LOOP_FORWARD, "gapless indoor ambience")
	for gid: String in preload("res://scripts/data/estate_journey.gd").WISHES:
		_check(AudioManager._resolve_variants("sfx_room_"+gid).size() == 2, "work sounds "+gid)
	var room := preload("res://scripts/world/manor_stage.gd").new()
	room.resident = "arachne"
	var loom := {"furn_id":"furn_spider_loom", "mx":3.5, "my":3.5, "turn":0}
	room.plan_visit([loom])
	_check(room.guest_target == loom and not room.route.is_empty(), "loom is usable without a chair")
	room.plan_visit([loom])
	_check(room.guest_target.is_empty(), "work is spaced out by a walk")
	room.free()
	for cue in ["room_embers","room_seat","dig_denied","dig_scatter","room_floor","dig_soil","dig_crystal","step_loam","room_latch"]:
		var count := 1 if cue=="room_latch" else (3 if cue in ["room_floor","dig_soil","dig_crystal","step_loam"] else 2)
		_check(AudioManager._resolve_variants("sfx_"+cue).size() == count, "variants "+cue)
	AudioManager.play_bgm("bgm_hub", -9.0, 0.0)
	AudioManager.play_bgm("bgm_manor", -8.5, 1.0)
	AudioManager._bgm_fade_tween.custom_step(.4)
	var street_level := AudioManager._bgm_player_alt.volume_linear
	AudioManager.play_bgm("bgm_hub", -9.0, 1.0)
	_check(is_equal_approx(AudioManager._bgm_player.volume_linear,street_level), "reversing at the door keeps the playing track")
	AudioManager._bgm_fade_tween.custom_step(1.1)
	_check(not AudioManager._bgm_player_alt.playing, "a reversed fade frees the other player")
	AudioManager.play_bgm("bgm_raid")
	_check(AudioManager._estate_bookmarks.is_empty(), "a new night resets the house bookmarks")
	AudioManager.stop_bgm()


func _check_focus() -> void:
	var world := AudioServer.get_bus_index(&"SFX")
	var alerts := AudioServer.get_bus_index(&"Signals")
	var room := AudioServer.get_bus_index(&"Ambience")
	if alerts < 1 or room < 1:
		_check(false, "dedicated buses")
		return
	AudioManager._update_focus(1.0)
	AudioManager.set_volumes(.8, 0, .7, false)
	_check(not AudioServer.is_bus_mute(room) and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")), "music off keeps room tone")
	var camera := Camera2D.new()
	add_child(camera)
	camera.make_current()
	camera.force_update_scroll()
	var point := camera.get_screen_center_position()
	AudioManager.play_sfx_at("sfx_storm_warning", point + Vector2(380, 0), -5, 0, 420)
	_check(AudioManager._focus_left == 0.0, "far warning does not mute nearby action")
	AudioManager.play_sfx_at("sfx_core_open", point + Vector2(-35, 0), -4, 0)
	AudioManager._update_focus(0.025)
	var source := AudioManager._voices_2d.back() as AudioStreamPlayer2D
	_check(source.bus == &"Signals" and source.global_position.x < point.x, "opening is dry and directional")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(world), linear_to_db(.56) - 5.5), "opening clears the world mix")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(alerts), linear_to_db(.56)), "signal keeps its own gain")
	AudioManager.play_sfx("sfx_player_hurt", -4, 0, 0)
	AudioManager._update_focus(0.025)
	_check(is_equal_approx(AudioManager._focus_db, -5.5), "nearby injury neither stacks nor weakens a stronger cue")
	AudioManager.set_volumes(.6, .8, .4, false)
	AudioManager._update_focus(.8)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(world), linear_to_db(.24)), "recovery respects live gain")
	AudioManager.set_volumes(1, 1, 0, false)
	_check(AudioServer.is_bus_mute(room) and AudioServer.is_bus_mute(alerts), "effects off silences cues and room tone")
	for voice in AudioManager._voices_2d: voice.stop()
	camera.queue_free()
	AudioManager.set_volumes(1, .8, .7, false)
	AudioManager.play_rarity_reveal(6)
	_check(AudioManager._trim("sfx_rummage", Time.get_ticks_msec()) < AudioManager._trim("sfx_rummage", Time.get_ticks_msec() + 500), "search leaves space for discovery")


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
