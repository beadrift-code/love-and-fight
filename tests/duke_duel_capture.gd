extends Node
## Complete 24-second Ranged + Melee Hybrid Live Duel Showcase:
## 64px Bloodborne/Castlevania Gothic Demon Hunter (96-frame atlas + live Crimson Odachi & Phantom Crossbow)
## vs. 88px Crimson Duke Phase 1 (72-frame atlas + Gear-Readiness Adaptive Utility AI + Ranged/Melee Hybrid):
## Act 1 (0.0-6.0s):  Ranged Phantom Crossbow opening -> Duke deflects bolt & fires Blood-Moon Crescent -> Iaido Cross-Up!
## Act 2 (6.0-12.5s): Close-quarters Crimson Odachi duel -> Blade Clashes, Thrust Flurry, realistic rolls & hit exchanges!
## Act 3 (12.5-17.5s): Aerial Bat-Wing Plunge dodge -> Jump onto platform & rain Crossbow bolts -> Duke leaps up!
## Act 4 (17.5-24.0s): Timed Parry -> Posture-Break Single-Knee Collapse -> Execution Flash -> Duke Blood-Burst Backflip -> Shadow Echo Finale!

var raid: AbyssRaidScene
var hunter: PlayerSide
var duke: CaveEnemy
var elapsed := 0.0
var _act_cd := 0.0
var _dodge_cd := 0.0
var _jump_cd := 0.0
var _forced_aerial := false
var _forced_shadow := false
var _forced_crescent := false
var _parry_attempts := 0
var _snap_idx := 0
var _snap_times := [1.2, 3.6, 8.8, 13.8, 18.8, 22.8]
var _snap_dir := ""
var _max_dur := 25.0
var _cycle_armors := false
var _armor_stage := -1


func _ready() -> void:
	var dur_s := OS.get_environment("LAF_DUKE_DUR")
	if not dur_s.is_empty():
		_max_dur = maxf(2.0, float(dur_s))
	_cycle_armors = OS.get_environment("LAF_DUKE_CYCLE_ARMORS") == "1"
	_snap_dir = OS.get_environment("LAF_DUKE_SNAPS")
	if not _snap_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_snap_dir)
	SaveSystem.save_path = "user://duke_hybrid_v5_%d.json" % OS.get_process_id()
	AudioManager.muted = false
	AudioManager.set_volumes(1.0, 0.55, 0.94, false)
	GameState.reset_new_game()
	GameState.dismiss_guide()
	GameState.prologue_seen = true
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	# High-Readiness T6 Paladin Loadout (visually pops in Bloodmoon Cathedral & triggers Duke Tier 4 "狂猎" AI!):
	GameState.equip_item_by_id("primary", "wpn_blade_t5_crimson", true)
	GameState.equip_item_by_id("secondary", "wpn_xbow_t5_phantom", true)
	GameState.equip_item_by_id("helmet", "helm_t6_void", true)
	GameState.equip_item_by_id("armor", "arm_t6_sovereign", true)
	GameState.equip_item_by_id("legs", "legs_guild_saint", true)
	# Stock plenty of crossbow bolts so ranged phases fire cleanly!
	GameState.secondary_mag = {"count": 24, "ammo_id": "ammo_bolt"}
	GameState.hp = GameState.get_max_hp()
	GameState.stamina = GameState.get_max_stamina()

	seed(62041)
	GameState.prepare_night_raid(460541, "abyss")
	raid = preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	raid.cam.position_smoothing_enabled = false
	await get_tree().process_frame
	await raid._switch_boss_space(raid._boss_gates["mini_crimson_duke"])
	var stage := raid._arena
	hunter = raid.player
	duke = stage.boss
	hunter.position = stage.feet(stage.room_tiles.x * 0.5 - 15)
	duke.position = stage.feet(stage.room_tiles.x * 0.5 + 10)
	# Open with Crimson Odachi sprint approach, then swap seamlessly into Ranged + Melee Hybrid duel!
	_want_ranged(false)


func _is_ranged_equipped() -> bool:
	return GameState.hand_type(GameState.equip_slots.get("primary")) in ["shortbow", "longbow", "crossbow", "matchlock", "handcannon"]


func _want_ranged(want: bool) -> void:
	if not is_instance_valid(hunter): return
	if _is_ranged_equipped() != want:
		hunter.trigger_weapon_swap()
	if want and int(GameState.primary_mag.get("count", 0)) < 4:
		GameState.primary_mag = {"count": 16, "ammo_id": "ammo_bolt"}


func _process(_delta: float) -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw(false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(hunter) or not is_instance_valid(duke):
		return
	elapsed += delta
	if _cycle_armors:
		var stage_idx := 0 if elapsed < 6.0 else (1 if elapsed < 12.2 else (2 if elapsed < 18.0 else 3))
		if stage_idx != _armor_stage:
			_armor_stage = stage_idx
			var kits := [
				["arm_t1_leather", "helm_t1_miner", "legs_t1_leather"],
				["arm_t3_spider", "helm_t2_hood", "legs_t3_spider"],
				["arm_hunter_coat", "helm_leather", "legs_t2_scout"],
				["arm_t6_sovereign", "helm_t6_void", "legs_guild_saint"],
			]
			var k: Array = kits[stage_idx]
			GameState.equip_item_by_id("armor", str(k[0]), true)
			GameState.equip_item_by_id("helmet", str(k[1]), true)
			GameState.equip_item_by_id("legs", str(k[2]), true)
	_act_cd = maxf(0.0, _act_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	GameState.hp = maxi(GameState.hp, 115)
	GameState.stamina = maxf(GameState.stamina, 70.0)
	duke.hp = maxi(duke.hp, int(duke.max_hp * 0.52))

	var dx := duke.global_position.x - hunter.global_position.x
	var dist_x := absf(dx)
	var dir := 1 if dx >= 0.0 else -1
	hunter.facing = dir
	var aim := duke.global_position + Vector2(0, -40)

	if duke.duelist != null and duke.duelist.is_active_duelist():
		var d = duke.duelist
		var st: int = d.state

		# Opening 1.6s: clean sustained forward sprint across the hall to showcase rock-steady locomotion!
		if elapsed < 1.6 and dist_x > 165.0:
			_want_ranged(false)
			hunter.velocity.x = move_toward(hunter.velocity.x, float(dir) * 185.0, 1200.0 * delta)
		else:
			# Act 1 (1.6 - 6.0s) & Act 3 (14.2 - 17.6s): Ranged Phantom Crossbow kiting & aerial skirmish!
			var ranged_act := (elapsed >= 1.6 and elapsed < 6.0) or (elapsed >= 14.2 and elapsed < 17.6)
			_want_ranged(ranged_act)

			# Trigger Duke's ranged Blood-Moon Crescent in Act 1 to show Ranged vs Ranged exchange!
			if elapsed >= 2.8 and not _forced_crescent and st in [d.State.APPROACH, d.State.RECOVERY]:
				_forced_crescent = true
				d._crescent_cd = 0.0
				d._begin_move(d.Move.BLOOD_CRESCENT, 1)

			# Trigger dramatic Bat-Wing Aerial Plunge around 12.4s!
			if elapsed >= 12.4 and not _forced_aerial and st in [d.State.APPROACH, d.State.RECOVERY] and duke.is_on_floor():
				_forced_aerial = true
				d._aerial_cd = 0.0
				d._begin_aerial_leap(hunter)

			# Trigger Shadow Echo Blood-Moon Cast around 20.5s!
			if elapsed >= 20.5 and not _forced_shadow and st in [d.State.APPROACH, d.State.RECOVERY]:
				_forced_shadow = true
				d._shadow_cd = 0.0

			# Dodge incoming plunge or blood crescent waves like a real player!
			if st in [d.State.AERIAL_APEX, d.State.AERIAL_PLUNGE]:
				if _dodge_cd <= 0.0 and dist_x < 105.0 and hunter.is_on_floor():
					hunter.velocity.x = -float(dir) * 255.0
					hunter.roll_timer = 0.28
					_dodge_cd = 1.35
				else:
					hunter.velocity.x = move_toward(hunter.velocity.x, -float(dir) * 165.0, 950.0 * delta)
			elif st == d.State.STAGGER:
				# Close in with Crimson Odachi and deliver the dramatic execution strike!
				_want_ranged(false)
				if dist_x > 52.0:
					hunter.velocity.x = move_toward(hunter.velocity.x, float(dir) * 195.0, 1150.0 * delta)
				else:
					hunter.velocity.x = move_toward(hunter.velocity.x, 0.0, 950.0 * delta)
					if _act_cd <= 0.0:
						hunter._attack_with_weapon(aim)
						_act_cd = 0.55
			elif ranged_act:
				# Ranged kiting: maintain 145..215px distance, leap onto platforms around 14.5s, fire Phantom Crossbow bolts!
				if elapsed >= 14.5 and elapsed < 15.8 and hunter.is_on_floor() and _jump_cd <= 0.0:
					hunter.velocity.y = -345.0
					hunter.velocity.x = -float(dir) * 155.0
					_jump_cd = 2.0
				elif dist_x < 135.0:
					if _dodge_cd <= 0.0 and dist_x < 75.0 and hunter.is_on_floor():
						hunter.velocity.x = -float(dir) * 245.0
						hunter.roll_timer = 0.26
						_dodge_cd = 1.6
					else:
						hunter.velocity.x = move_toward(hunter.velocity.x, -float(dir) * 175.0, 980.0 * delta)
				elif dist_x > 220.0:
					hunter.velocity.x = move_toward(hunter.velocity.x, float(dir) * 165.0, 950.0 * delta)
				else:
					hunter.velocity.x = move_toward(hunter.velocity.x, 0.0, 950.0 * delta)
				if _act_cd <= 0.0 and dist_x >= 80.0:
					hunter._attack_with_weapon(aim)
					_act_cd = 0.48
			else:
				# Melee swordmaster exchange: clean 68..84px sword-crossing spacing (bodies NEVER touch!), decisive parries & clashes!
				var desired := 72.0 if st != d.State.ACTIVE else 84.0
				if dist_x > desired + 14.0:
					hunter.velocity.x = move_toward(hunter.velocity.x, float(dir) * 195.0, 1100.0 * delta)
				elif dist_x < desired - 12.0:
					hunter.velocity.x = move_toward(hunter.velocity.x, -float(dir) * 130.0, 950.0 * delta)
				else:
					hunter.velocity.x = move_toward(hunter.velocity.x, 0.0, 950.0 * delta)

				if _act_cd <= 0.0 and dist_x <= 92.0:
					# Clean Sekiro parry discipline on telegraphed strikes + crisp blade clashes!
					if st == d.State.WINDUP and d.move in [d.Move.DELAYED_CLEAVE, d.Move.COUNTER_SLASH, d.Move.IAIDO_DASH, d.Move.CROSS_SLASH] and d._t < 0.22:
						_parry_attempts += 1
						if _parry_attempts % 2 == 1:
							hunter.try_parry(0.24)
							_act_cd = 0.56
						elif _dodge_cd <= 0.0 and hunter.is_on_floor():
							hunter.velocity.x = float(dir) * 245.0
							hunter.roll_timer = 0.26
							_dodge_cd = 1.4
							_act_cd = 0.42
					elif st in [d.State.ACTIVE, d.State.CLASH_RALLY] or (st == d.State.WINDUP and d._t < 0.11):
						hunter._attack_with_weapon(aim)
						_act_cd = 0.36
					elif st in [d.State.APPROACH, d.State.RECOVERY, d.State.GUARD]:
						hunter._attack_with_weapon(aim)
						_act_cd = 0.52

	if not _snap_dir.is_empty() and _snap_idx < _snap_times.size() and elapsed >= _snap_times[_snap_idx]:
		var idx := _snap_idx
		_snap_idx += 1
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(_snap_dir.path_join("v5_%02d.png" % idx))

	if elapsed >= _max_dur:
		set_physics_process(false)
		SaveSystem.delete_save()
		raid.queue_free()
		await get_tree().process_frame
		AudioManager.quit_game(0)
