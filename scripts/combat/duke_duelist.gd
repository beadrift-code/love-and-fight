extends Node2D
## Crimson Duke Phase 1 — Gear-Readiness Adaptive Utility AI + Ranged/Melee Hybrid Swordmaster:
## - Reads live GameState.equip_slots to compute Player Gear Readiness (0.0..1.0 -> 4 Intelligence Tiers).
##   Higher readiness scales offensive proactivity, combo mixups, projectile deflection, and ranged crescent barrages!
## - Utility AI action scorer continuously evaluates distance, verticality, player aiming/ranged pressure, and habits.
## - Eliminates standing still: active stalking footwork, instant blood-burst recovery after execution punish,
##   mid-air bolt-slicing deflect against ranged kiting, and Blood-Moon Crescent Waves + Cross-Up Iaido pressure!

const RIG_SCRIPT := preload("res://scripts/combat/duelist_rig.gd")
const MIMIC_SCRIPT := preload("res://scripts/combat/shadow_mimic.gd")
const JUICE := preload("res://scripts/combat/combat_juice_vfx.gd")

enum State {
	IDLE, APPROACH, BACKFLIP, GUARD, CLASH_RALLY,
	WINDUP, ACTIVE, RECOVERY,
	AERIAL_LEAP, AERIAL_APEX, AERIAL_PLUNGE, AERIAL_SLAM,
	SHADOW_CAST, STAGGER
}
enum Move {
	CROSS_SLASH, UP_SLICE, DELAYED_CLEAVE, IAIDO_DASH,
	SPIN_REAP, COUNTER_SLASH, THRUST_FLURRY, RISING_FANG, BLOOD_CRESCENT
}

const MAX_POSTURE := 125.0
const POSTURE_DECAY := 7.5
const GRAVITY := 780.0
const JUMP_VEL := -345.0

var boss: CaveEnemy
var rig: Node2D
var mimic = MIMIC_SCRIPT.new()
var facing: int = -1
var state: int = State.IDLE
var move: int = Move.CROSS_SLASH

var readiness: float = 0.5
var ai_tier: int = 2

var _t: float = 0.0
var _phase_max: float = 0.25
var _run_clock: float = 0.0
var _hit_done: bool = false
var _hit_second_done: bool = false
var _combo_left: int = 0
var _clash_streak: int = 0
var _guard_hits: int = 0
var _recent_hits: int = 0
var _recent_hit_decay: float = 0.0
var _stagger_punished: bool = false
var _shadow_cd: float = 5.5
var _guard_cd: float = 0.0
var _backflip_cd: float = 0.0
var _aerial_cd: float = 2.6
var _crescent_cd: float = 1.6
var _proj_deflect_cd: float = 0.0
var _jump_cd: float = 0.0
var _posture: float = 0.0
var _posture_hold: float = 0.0
var _morph_left: float = 0.0
var _active_echo: CharacterBody2D
var _last_player_swing: int = -1
var _last_player_roll: bool = false
var _last_player_parry: bool = false
var _plunge_dir: Vector2 = Vector2(0.7, 0.7)
var _floor_y: float = 0.0
var _stalk_dir: float = 1.0
var _active := true


func attach(owner_boss: CaveEnemy) -> void:
	boss = owner_boss
	facing = -1 if boss._spr.flip_h else 1
	_floor_y = boss.global_position.y
	rig = RIG_SCRIPT.new()
	rig.facing = facing
	add_child(rig)
	boss.add_child(self)
	if is_instance_valid(boss._spr):
		boss._spr.hide()
	_refresh_gear_readiness()
	state = State.APPROACH
	_t = lerpf(0.32, 0.10, readiness)


func dismiss() -> void:
	_active = false
	if is_instance_valid(_active_echo):
		_active_echo.queue_free()
	if is_instance_valid(rig):
		rig.hide()
	queue_free()


func _refresh_gear_readiness() -> void:
	# Compute live Player Gear Readiness (0.0 .. 1.0) from equipped weapons, armor, and quality!
	var score := 0.0
	var max_score := 32.0
	for slot: String in ["primary", "secondary", "helmet", "armor", "legs"]:
		var inst: ItemInstance = GameState.equip_slots.get(slot)
		if inst == null: continue
		var def := ItemDB.get_item(inst.def_id)
		var rar := float(clampi(int(def.get("rarity", 1)), 1, 6))
		var qual := float(clampi(inst.quality, 0, 4)) * 0.35
		var weight := 1.25 if slot in ["primary", "armor"] else 0.90
		score += (rar + qual) * weight
	readiness = clampf((score - 6.0) / max_score, 0.0, 1.0)
	if readiness >= 0.82: ai_tier = 4
	elif readiness >= 0.60: ai_tier = 3
	elif readiness >= 0.34: ai_tier = 2
	else: ai_tier = 1


func is_active_duelist() -> bool:
	return _active and is_instance_valid(boss) and boss.hp > 0 and not is_instance_valid(boss.arena_form)


func is_staggered() -> bool:
	return state == State.STAGGER


func has_super_armor() -> bool:
	return state in [
		State.WINDUP, State.ACTIVE, State.BACKFLIP, State.GUARD, State.CLASH_RALLY,
		State.AERIAL_LEAP, State.AERIAL_APEX, State.AERIAL_PLUNGE, State.AERIAL_SLAM,
		State.SHADOW_CAST
	]


func posture_ratio() -> float:
	return clampf(_posture / MAX_POSTURE, 0.0, 1.0)


func caption() -> String:
	var tier_tag := "" if ai_tier <= 2 else (" · 宗师" if ai_tier == 3 else " · 狂猎")
	match state:
		State.STAGGER: return "架势溃破 · 处决时机"
		State.GUARD: return "架剑格挡"
		State.CLASH_RALLY: return "拼刀连击 ×%d" % maxi(1, _clash_streak)
		State.SHADOW_CAST: return "血影拟态 · 幻化"
		State.BACKFLIP: return "凌空后跃"
		State.AERIAL_LEAP, State.AERIAL_APEX, State.AERIAL_PLUNGE, State.AERIAL_SLAM: return "血月坠斩"
		State.WINDUP, State.ACTIVE:
			match move:
				Move.DELAYED_CLEAVE: return "猩红慢刀"
				Move.IAIDO_DASH: return "血月居合 · 穿身"
				Move.SPIN_REAP: return "回旋血镰"
				Move.COUNTER_SLASH: return "弹反追斩"
				Move.THRUST_FLURRY: return "血族连刺"
				Move.BLOOD_CRESCENT: return "血月剑气"
				Move.RISING_FANG: return "升龙血牙"
				_: return "猩红剑舞" + tier_tag
		_: return "血剑决斗" + tier_tag


func _set_facing(dir: int) -> void:
	facing = 1 if dir >= 0 else -1
	if is_instance_valid(rig):
		rig.facing = facing
	if is_instance_valid(boss) and is_instance_valid(boss._spr):
		boss._spr.flip_h = (facing < 0)


func _observe_player(player: PlayerSide) -> void:
	if not is_instance_valid(player): return
	var rolling := player.roll_timer > 0.0
	if rolling and not _last_player_roll:
		var behind := (player.global_position.x - boss.global_position.x) * float(facing) < 0.0
		if behind or absf(player.global_position.x - boss.global_position.x) < 76.0:
			mimic.record_habit("roll_behind")
	_last_player_roll = rolling
	var parrying := player.is_parry_active()
	if parrying and not _last_player_parry:
		mimic.record_habit("parry_fish")
	_last_player_parry = parrying
	if player._melee_phase == PlayerSide.MeleePhase.ACTIVE:
		var step_sig := player._combo_step * 10 + (1 if bool(player._melee_data.get("is_finisher", false)) else 0)
		if step_sig != _last_player_swing:
			_last_player_swing = step_sig
			var primary: ItemInstance = GameState.equip_slots.get("primary")
			var w_id := primary.def_id if primary != null else ""
			var sub := str(player._melee_data.get("subtype", "sword"))
			var tag := "light_chain"
			if bool(player._melee_data.get("is_finisher", false)) or str(player._melee_data.get("style", "")) in ["slam", "iaido", "thrust"]:
				tag = "heavy_charge"
			elif not player.is_on_floor():
				tag = "air_attack"
			elif str(player._melee_data.get("style", "")) in ["rise_cut", "uppercut"] or player._combo_step == 1:
				tag = "up_slash"
			elif absf(player.velocity.x) > 150.0:
				tag = "dash_strike"
			mimic.record_player_attack(tag, w_id, sub)
	else:
		_last_player_swing = -1


func _try_deflect_incoming_projectiles(player: PlayerSide) -> void:
	# High-readiness Swordmaster reflex: slice incoming arrows/bolts out of mid-air when not mid-attack or staggered!
	if ai_tier < 2 or _proj_deflect_cd > 0.0: return
	if state not in [State.IDLE, State.APPROACH, State.GUARD, State.RECOVERY]: return
	var host := boss.get_parent()
	if host == null: return
	var chest := boss.global_position + Vector2(0.0, -44.0)
	for child in host.get_children():
		if not (child is Projectile): continue
		var pr := child as Projectile
		if not pr.from_player or not is_instance_valid(pr): continue
		var rel := pr.global_position - chest
		if absf(rel.x) <= 56.0 and absf(rel.y) <= 44.0:
			# Ensure projectile is flying TOWARD Duke
			if pr.vel.x * rel.x < 0.0:
				_set_facing(1 if rel.x >= 0.0 else -1)
				_proj_deflect_cd = lerpf(2.2, 0.95, readiness)
				rig.trigger_deflect_spark()
				rig.set_frame(3, 2)
				JUICE.spawn_ranged_deflect(host, pr.global_position, Vector2(float(facing), -0.15))
				AudioManager.play_sfx("sfx_parry_perfect", -2.5, 0.05, 0, 1.24)
				mimic.record_habit("ranged_poke")
				pr.queue_free()
				# High readiness immediately answers ranged kiting with Blood Crescent or Cross-Up Iaido!
				if ai_tier >= 3 and is_instance_valid(player):
					var dx := player.global_position.x - boss.global_position.x
					if absf(dx) > 130.0 and _crescent_cd <= 0.0:
						_begin_move(Move.BLOOD_CRESCENT, 1)
					else:
						_begin_move(Move.IAIDO_DASH, 1)
				return


func intercept_player_melee(player: PlayerSide, heavy_hit: bool, from_behind: bool, poise_dmg: float) -> String:
	if not is_active_duelist(): return ""
	if state in [State.BACKFLIP, State.AERIAL_LEAP, State.AERIAL_APEX]:
		return ""
	var clashable := move != Move.DELAYED_CLEAVE or state == State.ACTIVE
	var clash_window := state == State.ACTIVE or (state == State.WINDUP and _t <= 0.11)
	if clashable and clash_window and not from_behind:
		_on_blade_clash(player, poise_dmg)
		return "clash"
	if state == State.GUARD:
		if heavy_hit or from_behind:
			_add_posture(42.0, player)
			state = State.RECOVERY
			_t = 0.22
			rig.guard_active = false
			rig.trigger_hit_flash()
			AudioManager.play_sfx_at("sfx_armor_break", boss.global_position, -3.0, 0.05, 560.0)
			return ""
		else:
			_on_deflect_player(player)
			return "deflect"
	# Anti-Stunlock Sekiro Reflex: higher readiness deflects immediately after 1 hit!
	if not from_behind and not heavy_hit and state in [State.IDLE, State.APPROACH, State.RECOVERY] and _recent_hits >= 1:
		_recent_hits = 0
		if is_instance_valid(player):
			_set_facing(1 if player.global_position.x >= boss.global_position.x else -1)
		rig.trigger_deflect_spark()
		rig.set_frame(3, 2)
		boss.velocity.x = -float(facing) * 90.0
		JUICE.spawn_deflect_burst(boss.get_parent(), boss.global_position + Vector2(float(facing) * 24.0, -44.0), Vector2(float(facing), -0.2))
		AudioManager.play_sfx("sfx_parry_perfect", -1.8, 0.04, 0, 1.14)
		_add_posture(13.0, player)
		if state != State.STAGGER:
			if _backflip_cd <= 0.0 and randf() < 0.42:
				_begin_backflip()
			else:
				_begin_move(Move.COUNTER_SLASH, 1 if ai_tier >= 3 else 0)
		return "deflect"
	return ""


func on_hit_received(player: PlayerSide, _raw_dmg: int, heavy_hit: bool) -> float:
	if not is_active_duelist(): return 1.0
	rig.trigger_hit_flash()
	_recent_hits += 1
	_recent_hit_decay = 1.4
	var mult := 1.55 if state == State.STAGGER else 1.0
	if state == State.STAGGER:
		# Sekiro Deathblow Rule: once the player lands the execution punish, burst out of kneel immediately!
		if not _stagger_punished:
			_stagger_punished = true
			JUICE.spawn_execution_flash(boss.get_parent(), boss.global_position + Vector2(0.0, -40.0), Vector2(float(facing), -0.45))
			_t = minf(_t, 0.18)
		else:
			_t = minf(_t, 0.05)
	else:
		_add_posture(17.0 if heavy_hit else 8.0, player)
		if is_instance_valid(player) and absf(player.global_position.x - boss.global_position.x) > 110.0:
			var sec: ItemInstance = GameState.equip_slots.get("secondary" if player.active_slot == 1 else "primary")
			var w_id := sec.def_id if sec != null else ""
			var sub := GameState.hand_type(sec)
			mimic.record_player_attack("ranged_poke", w_id, sub)
	return mult


func on_parried_by_player(player: PlayerSide) -> void:
	if not is_active_duelist(): return
	var bonus := 44.0 if move in [Move.DELAYED_CLEAVE, Move.COUNTER_SLASH, Move.IAIDO_DASH] else 32.0
	_clash_streak = 0
	rig.guard_active = false
	rig.afterimage_active = false
	rig.glint_kind = RIG_SCRIPT.Glint.NONE
	rig.trigger_hit_flash()
	rig.set_frame(5, 5)
	boss.velocity.x = -float(facing) * 165.0
	rig.spawn_dust(7, float(facing))
	_add_posture(bonus, player)
	if state != State.STAGGER:
		state = State.RECOVERY
		_phase_max = lerpf(0.38, 0.24, readiness)
		_t = _phase_max


func _on_blade_clash(player: PlayerSide, poise_dmg: float) -> void:
	_clash_streak += 1
	_hit_done = true
	var pitch := clampf(0.96 + float(_clash_streak) * 0.09, 0.95, 1.44)
	AudioManager.play_sfx("sfx_parry_perfect", -2.2, 0.03, 0, pitch)
	boss.velocity.x = -float(facing) * 105.0
	rig.glint_kind = RIG_SCRIPT.Glint.NONE
	rig.afterimage_active = false
	rig.trigger_deflect_spark()
	rig.trigger_hit_flash()
	rig.set_frame(3, 2)
	rig.spawn_dust(5, float(facing))
	var mid := (boss.global_position + player.global_position) * 0.5 + Vector2(0.0, -36.0) if is_instance_valid(player) else (boss.global_position + Vector2(float(facing) * 28.0, -40.0))
	JUICE.spawn_clash_burst(boss.get_parent(), mid, _clash_streak)
	if boss.armor_dur > 0.0:
		boss.armor_dur = maxf(0.0, boss.armor_dur - 3.5)
	_add_posture(22.0 + poise_dmg * 0.22, player)
	if state != State.STAGGER:
		state = State.CLASH_RALLY
		_phase_max = lerpf(0.18, 0.11, readiness)
		_t = _phase_max


func _on_deflect_player(player: PlayerSide) -> void:
	_guard_hits += 1
	boss.velocity.x = -float(facing) * 75.0
	if is_instance_valid(player):
		_set_facing(1 if player.global_position.x >= boss.global_position.x else -1)
	rig.trigger_deflect_spark()
	rig.set_frame(3, 2 if _guard_hits == 1 else 3)
	rig.spawn_dust(4, float(facing))
	JUICE.spawn_deflect_burst(boss.get_parent(), boss.global_position + Vector2(float(facing) * 24.0, -44.0), Vector2(float(facing), -0.15))
	if _guard_hits == 1 and ai_tier < 4:
		AudioManager.play_sfx("sfx_armor_block", -2.0, 0.05, 0, 1.04)
		_add_posture(12.0, player)
		_t = maxf(_t, 0.26)
		return
	AudioManager.play_sfx("sfx_parry_perfect", -1.5, 0.04, 0, 1.16)
	rig.guard_active = false
	_guard_hits = 0
	_guard_cd = 2.6
	_begin_move(Move.COUNTER_SLASH, 1)


func _add_posture(amount: float, _player: PlayerSide) -> void:
	_posture = minf(MAX_POSTURE, _posture + amount)
	_posture_hold = 2.5
	if _posture >= MAX_POSTURE and state != State.STAGGER:
		state = State.STAGGER
		_phase_max = 1.65
		_t = 1.65
		_stagger_punished = false
		_clash_streak = 0
		_guard_hits = 0
		_recent_hits = 0
		rig.guard_active = false
		rig.afterimage_active = false
		rig.glint_kind = RIG_SCRIPT.Glint.NONE
		rig.staggered = true
		boss.velocity.x = -float(facing) * 150.0
		boss.vulnerable_t = maxf(boss.vulnerable_t, 1.65)
		rig.spawn_dust(10, float(facing))
		JUICE.spawn_ground_shockwave(boss.get_parent(), boss.global_position, 78.0, Color("#ffd56a"))
		AudioManager.play_sfx_at("sfx_armor_break", boss.global_position, -1.5, 0.04, 680.0)
		AtmosphereEngine.flash(boss.get_parent(), boss.global_position + Vector2(0, -40), Color("#ffe28a"), 135.0, 0.24)
		Fx.camera_shake(boss.get_tree(), 7.0, 0.20)


func tick(delta: float, player: PlayerSide) -> void:
	if not is_active_duelist(): return
	if is_instance_valid(boss._spr): boss._spr.hide()
	_refresh_gear_readiness()
	_observe_player(player)
	_run_clock += delta

	_shadow_cd = maxf(0.0, _shadow_cd - delta)
	_guard_cd = maxf(0.0, _guard_cd - delta)
	_backflip_cd = maxf(0.0, _backflip_cd - delta)
	_aerial_cd = maxf(0.0, _aerial_cd - delta)
	_crescent_cd = maxf(0.0, _crescent_cd - delta)
	_proj_deflect_cd = maxf(0.0, _proj_deflect_cd - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	if _recent_hit_decay > 0.0:
		_recent_hit_decay -= delta
		if _recent_hit_decay <= 0.0:
			_recent_hits = 0
	if _morph_left > 0.0:
		_morph_left -= delta
		if _morph_left <= 0.0:
			rig.restore_signature_weapon()
	if _posture_hold > 0.0:
		_posture_hold -= delta
	elif state != State.STAGGER and _posture > 0.0:
		_posture = maxf(0.0, _posture - POSTURE_DECAY * delta)

	_try_deflect_incoming_projectiles(player)

	var grav_scale := 0.10 if state == State.AERIAL_APEX else (0.0 if state == State.AERIAL_PLUNGE else 1.0)
	boss.velocity.y = minf(520.0, boss.velocity.y + GRAVITY * grav_scale * delta)
	_t -= delta

	var dx := (player.global_position.x - boss.global_position.x) if is_instance_valid(player) else 0.0
	var dy := (player.global_position.y - boss.global_position.y) if is_instance_valid(player) else 0.0
	var dist_x := absf(dx)
	var dir_to_p := 1 if dx >= 0.0 else -1
	var aim_world := (player.global_position + Vector2(0, -32)) if is_instance_valid(player) else (boss.global_position + Vector2(float(facing) * 70.0, -40.0))

	if boss.is_on_floor() and boss.global_position.y > _floor_y:
		_floor_y = boss.global_position.y

	match state:
		State.IDLE, State.APPROACH:
			rig.staggered = false
			rig.guard_active = false
			rig.afterimage_active = false
			rig.glint_kind = RIG_SCRIPT.Glint.NONE
			_set_facing(dir_to_p)
			if dy < -40.0 and dist_x < 175.0 and boss.is_on_floor() and _jump_cd <= 0.0:
				boss.velocity.y = JUMP_VEL
				_jump_cd = 1.05
				rig.spawn_dust(5, -float(dir_to_p))
			if dy > 26.0 and boss.is_on_floor():
				if _aerial_cd <= 0.0:
					_begin_aerial_leap(player)
					return
				else:
					boss.global_position.y += 4.0
					boss.velocity.y = 105.0
			# Maintain crisp sword-dueling spacing ("间合" 66..86px): approach briskly, step back if crowded, NEVER hug chest-to-chest!
			var speed_mult := lerpf(0.92, 1.18, readiness)
			if dist_x > 84.0:
				var run_speed := (255.0 if dist_x > 135.0 else 205.0) * speed_mult
				boss.velocity.x = move_toward(boss.velocity.x, float(dir_to_p) * run_speed, 1450.0 * delta)
			elif dist_x < 58.0:
				var retreat_speed := 105.0 * speed_mult
				boss.velocity.x = move_toward(boss.velocity.x, -float(dir_to_p) * retreat_speed, 1100.0 * delta)
			else:
				var stalk_speed := 46.0 * speed_mult * float(dir_to_p)
				boss.velocity.x = move_toward(boss.velocity.x, stalk_speed, 950.0 * delta)

			if not boss.is_on_floor():
				rig.set_frame(4, 2 if boss.velocity.y < 0.0 else 11)
			elif absf(boss.velocity.x) > 32.0:
				rig.set_frame(0, 4 + (int(_run_clock * 12.0) % 4))
			else:
				rig.set_frame(0, int(_run_clock * 5.0) % 4)
			if _t <= 0.0:
				_pick_utility_action(player, dx, dy)

		State.BACKFLIP:
			rig.afterimage_active = true
			rig.glint_kind = RIG_SCRIPT.Glint.NONE
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			rig.set_frame(5, clampi(int(u * 5.0), 0, 4))
			boss.velocity.x = move_toward(boss.velocity.x, -float(facing) * 205.0, 300.0 * delta)
			if _t <= 0.0 or (u > 0.60 and boss.is_on_floor()):
				rig.afterimage_active = false
				rig.spawn_dust(6, float(facing))
				_set_facing(dir_to_p)
				# High readiness chains immediately out of backflip into Crescent Wave, Aerial Plunge, or Iaido Dash!
				if ai_tier >= 3 and _crescent_cd <= 0.0 and randf() < 0.45:
					_begin_move(Move.BLOOD_CRESCENT, 1)
				elif _aerial_cd <= 0.0 and randf() < 0.45:
					_begin_aerial_leap(player)
				else:
					_begin_move(Move.IAIDO_DASH, 1)

		State.GUARD:
			_set_facing(dir_to_p)
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, 960.0 * delta)
			rig.guard_active = true
			rig.afterimage_active = false
			if rig.deflect_flash > 0.35:
				rig.set_frame(3, 2)
			else:
				rig.set_frame(3, int(_run_clock * 5.0) % 2)
			if _t <= 0.0:
				rig.guard_active = false
				_guard_hits = 0
				_begin_move(Move.THRUST_FLURRY if randf() < 0.50 else Move.CROSS_SLASH, 2)

		State.CLASH_RALLY:
			_set_facing(dir_to_p)
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, 860.0 * delta)
			rig.set_frame(3, 2 if _t > 0.06 else 3)
			if _t <= 0.0:
				var follow := Move.UP_SLICE if _clash_streak % 2 == 1 else (Move.DELAYED_CLEAVE if _clash_streak >= 3 else Move.CROSS_SLASH)
				_begin_move(follow, 1)

		State.SHADOW_CAST:
			_set_facing(dir_to_p)
			boss.velocity.x = move_toward(boss.velocity.x, -float(dir_to_p) * 45.0, 620.0 * delta)
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			rig.set_frame(5, 9 + clampi(int(u * 3.0), 0, 2))
			rig.afterimage_active = u > 0.35
			rig.glint_kind = RIG_SCRIPT.Glint.HEAVY
			rig.glint_local = Vector2(8.0, -84.0) if u < 0.68 else Vector2(44.0, -56.0)
			rig.glint_energy = u
			if _t <= 0.0:
				rig.glint_kind = RIG_SCRIPT.Glint.NONE
				rig.afterimage_active = false
				_summon_shadow_echo(player)
				state = State.APPROACH
				_t = lerpf(0.24, 0.10, readiness)

		State.WINDUP:
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			var back_pull := -float(facing) * (46.0 if move in [Move.IAIDO_DASH, Move.DELAYED_CLEAVE] else 24.0) * (1.0 - u)
			boss.velocity.x = move_toward(boss.velocity.x, back_pull, 780.0 * delta)
			_apply_move_frame(0, u)
			rig.glint_kind = RIG_SCRIPT.Glint.HEAVY if move in [Move.IAIDO_DASH, Move.BLOOD_CRESCENT] else (RIG_SCRIPT.Glint.DELAY if move in [Move.DELAYED_CLEAVE, Move.COUNTER_SLASH] else RIG_SCRIPT.Glint.PARRY)
			rig.glint_energy = (0.45 + 0.55 * sin(u * PI)) if move == Move.DELAYED_CLEAVE else u
			if _t <= 0.0:
				_enter_active(player, aim_world)

		State.ACTIVE:
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			var drag := 170.0 if move == Move.IAIDO_DASH else 520.0
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, drag * delta)
			_apply_move_frame(1, u)
			if move == Move.THRUST_FLURRY and not _hit_second_done and u >= 0.56:
				_hit_second_done = true
				_hit_done = false
				boss.velocity.x = float(facing) * 330.0
				rig.spawn_dust(5, -float(facing))
				rig.emit_slash_vfx("thrust", Vector2(float(facing), 0.0), 78.0, 2, true, "spear")
				AudioManager.play_sfx_at("sfx_duke_crescent", boss.global_position, -3.0, 0.06, 650.0)
			if not _hit_done and move != Move.BLOOD_CRESCENT:
				_check_melee_hit(player)
			if _t <= 0.0:
				_enter_recovery()

		State.RECOVERY:
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, 1080.0 * delta)
			rig.afterimage_active = false
			rig.glint_kind = RIG_SCRIPT.Glint.NONE
			_apply_move_frame(2, u)
			if _t <= 0.0:
				if _combo_left > 0 and is_instance_valid(player):
					_chain_combo(dx, dy)
				else:
					_clash_streak = 0
					_stalk_dir = float(dir_to_p) if dist_x > 58.0 else -float(dir_to_p)
					state = State.APPROACH
					_t = lerpf(0.28, 0.08, readiness)

		State.AERIAL_LEAP:
			rig.afterimage_active = true
			rig.glint_kind = RIG_SCRIPT.Glint.NONE
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			rig.set_frame(4, clampi(int(u * 4.0), 0, 3))
			_set_facing(dir_to_p)
			if _t <= 0.0 or boss.velocity.y >= -30.0:
				state = State.AERIAL_APEX
				_phase_max = lerpf(0.32, 0.24, readiness)
				_t = _phase_max
				boss.velocity = Vector2(boss.velocity.x * 0.22, -16.0)
				AudioManager.play_sfx_at("sfx_duke_draw", boss.global_position, -4.0, 0.06, 650.0)

		State.AERIAL_APEX:
			rig.afterimage_active = false
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			_set_facing(dir_to_p)
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, 420.0 * delta)
			rig.set_frame(4, 4 if u < 0.45 else 5)
			rig.glint_kind = RIG_SCRIPT.Glint.HEAVY
			rig.glint_local = Vector2(-12.0, -90.0)
			rig.glint_energy = u
			if _t <= 0.0:
				state = State.AERIAL_PLUNGE
				_phase_max = 0.48
				_t = 0.48
				_hit_done = false
				rig.glint_kind = RIG_SCRIPT.Glint.NONE
				rig.afterimage_active = true
				var target_pt := (player.global_position + Vector2(0, -10)) if is_instance_valid(player) else (boss.global_position + Vector2(float(facing) * 115.0, 120.0))
				_plunge_dir = (target_pt - boss.global_position).normalized()
				if _plunge_dir.y < 0.44:
					_plunge_dir = Vector2(float(facing) * 0.68, 0.73).normalized()
				boss.velocity = _plunge_dir * 520.0
				AudioManager.play_sfx_at("sfx_duke_crescent", boss.global_position, -3.5, 0.06, 650.0)

		State.AERIAL_PLUNGE:
			rig.afterimage_active = true
			rig.set_frame(4, 6 if _t > 0.28 else 7)
			boss.velocity = _plunge_dir * 520.0
			if not _hit_done:
				_check_plunge_hit(player)
			var above_target := is_instance_valid(player) and boss.global_position.y < player.global_position.y - 24.0
			if above_target and boss.is_on_floor():
				boss.global_position.y += 4.0
				boss.velocity = _plunge_dir * 520.0
			elif boss.is_on_floor() or _t <= 0.0:
				state = State.AERIAL_SLAM
				_phase_max = lerpf(0.36, 0.24, readiness)
				_t = _phase_max
				rig.afterimage_active = false
				rig.set_frame(4, 8)
				boss.velocity = Vector2(float(facing) * 75.0, 0.0)
				rig.spawn_dust(14, -float(facing))
				var sub: String = str(mimic.learned_subtype) if _morph_left > 0.0 else "blade"
				rig.emit_slash_vfx("plunge", Vector2(float(facing), 0.35).normalized(), 78.0, 2, true, sub)
				Fx.camera_shake(boss.get_tree(), 6.0, 0.16)
				AudioManager.play_sfx_at("sfx_crate_smash", boss.global_position, -3.5, 0.08, 620.0)
				if not _hit_done:
					_check_plunge_hit(player)

		State.AERIAL_SLAM:
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, 950.0 * delta)
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			rig.set_frame(4, 8 + clampi(int(u * 3.0), 0, 2))
			if _t <= 0.0:
				state = State.APPROACH
				_t = lerpf(0.24, 0.09, readiness)

		State.STAGGER:
			boss.velocity.x = move_toward(boss.velocity.x, 0.0, 820.0 * delta)
			rig.staggered = true
			var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
			if u < 0.12:
				rig.set_frame(5, 5)
			elif u < 0.24:
				rig.set_frame(5, 6)
			else:
				rig.set_frame(5, 7 + (int(_run_clock * 3.0) % 2))
			if _t <= 0.0:
				_posture = 0.0
				_stagger_punished = false
				boss.vulnerable_t = 0.0
				rig.staggered = false
				JUICE.spawn_ground_shockwave(boss.get_parent(), boss.global_position, 72.0, Color("#ff3158"))
				_begin_backflip()

	boss.move_and_slide()
	_resolve_duel_pushbox(player)
	if boss.arena_bounds.has_area():
		boss.global_position.x = clampf(boss.global_position.x, boss.arena_bounds.position.x + 30.0, boss.arena_bounds.end.x - 30.0)

	var air_h := maxf(0.0, _floor_y - boss.global_position.y)
	rig.step_visuals(delta, air_h, boss.bleed_t > 0.0)


func _resolve_duel_pushbox(player: PlayerSide) -> void:
	# Fighting-game / Souls-like Soft Pushbox (prevents Player & Boss bodies from overlapping/sticking together!).
	# Automatically yields during player Dodge-Roll, Grapple, Aerial Jumps, or Boss Iaido Cross-Up Dash / Backflip / Plunge.
	if not is_instance_valid(player) or GameState.hp <= 0 or boss.hp <= 0:
		return
	if player.roll_timer > 0.0 or player.grapple_active:
		return
	if state in [State.AERIAL_LEAP, State.AERIAL_APEX, State.AERIAL_PLUNGE, State.BACKFLIP]:
		return
	if state == State.ACTIVE and move == Move.IAIDO_DASH:
		return
	var dy := absf(player.global_position.y - boss.global_position.y)
	if dy > 44.0:
		return
	const MIN_SEP := 54.0
	var dx := player.global_position.x - boss.global_position.x
	var dist := absf(dx)
	if dist >= MIN_SEP:
		return
	var push_sign := signf(dx)
	if push_sign == 0.0:
		push_sign = -float(facing)
	var overlap := MIN_SEP - dist
	var p_shift := overlap * 0.44 * push_sign
	var b_shift := -overlap * 0.56 * push_sign
	var new_px := player.global_position.x + p_shift
	var new_bx := boss.global_position.x + b_shift
	if boss.arena_bounds.has_area():
		var left_x := boss.arena_bounds.position.x + 28.0
		var right_x := boss.arena_bounds.end.x - 28.0
		# If one fighter is pinned at a corner wall, push the other out cleanly so bodies still never clip!
		if new_px < left_x:
			new_px = left_x
			new_bx = minf(right_x, new_px + MIN_SEP)
		elif new_px > right_x:
			new_px = right_x
			new_bx = maxf(left_x, new_px - MIN_SEP)
		elif new_bx < left_x:
			new_bx = left_x
			new_px = minf(right_x, new_bx + MIN_SEP)
		elif new_bx > right_x:
			new_bx = right_x
			new_px = maxf(left_x, new_bx - MIN_SEP)
	player.global_position.x = new_px
	boss.global_position.x = new_bx
	# Cancel inward walking velocity so neither slides back into the overlap zone
	if player.velocity.x * push_sign < 0.0:
		player.velocity.x = 0.0
	if boss.velocity.x * push_sign > 0.0:
		boss.velocity.x = 0.0


func _apply_move_frame(stage: int, u: float) -> void:
	match move:
		Move.CROSS_SLASH, Move.DELAYED_CLEAVE, Move.BLOOD_CRESCENT:
			if stage == 0:
				rig.set_frame(1, clampi(int(u * 3.0), 0, 2))
				rig.glint_local = Vector2(-24.0, -86.0)
			elif stage == 1:
				rig.set_frame(1, 3 if u < 0.50 else 4)
			else:
				rig.set_frame(1, 5)
		Move.UP_SLICE, Move.RISING_FANG:
			if stage == 0:
				rig.set_frame(1, 6 if u < 0.50 else 7)
				rig.glint_local = Vector2(-26.0, -28.0)
			elif stage == 1:
				rig.set_frame(1, 8 + clampi(int(u * 3.0), 0, 2))
			else:
				rig.set_frame(1, 11)
		Move.IAIDO_DASH:
			if stage == 0:
				rig.set_frame(2, clampi(int(u * 3.0), 0, 2))
				rig.glint_local = Vector2(-32.0, -30.0)
			elif stage == 1:
				rig.set_frame(2, 3 if u < 0.42 else 4)
			else:
				rig.set_frame(2, 5 if u < 0.55 else 6)
		Move.SPIN_REAP:
			if stage == 0:
				rig.set_frame(2, 7)
				rig.glint_local = Vector2(-18.0, -68.0)
			elif stage == 1:
				rig.set_frame(2, 8 + clampi(int(u * 3.0), 0, 2))
			else:
				rig.set_frame(2, 11)
		Move.COUNTER_SLASH:
			if stage == 0:
				rig.set_frame(3, 4)
				rig.glint_local = Vector2(12.0, -84.0)
			elif stage == 1:
				rig.set_frame(3, 5 if u < 0.55 else 6)
			else:
				rig.set_frame(3, 7)
		Move.THRUST_FLURRY:
			if stage == 0:
				rig.set_frame(3, 7)
				rig.glint_local = Vector2(36.0, -62.0)
			elif stage == 1:
				rig.set_frame(3, 8 + clampi(int(u * 3.0), 0, 2))
			else:
				rig.set_frame(3, 11)


func _pick_utility_action(player: PlayerSide, dx: float, dy: float) -> void:
	# Utility AI Action Scorer (inspired by JarkkoPar/Utility_AI & souls-like-boss-fight):
	# Dynamically weighs distance, elevation, player ranged weapon, habits, and live Gear Readiness!
	if not is_instance_valid(player): return
	var dist_x := absf(dx)
	var cur_hand := GameState.hand_type(GameState.equip_slots.get("primary"))
	var player_using_ranged := cur_hand in ["shortbow", "longbow", "crossbow", "matchlock", "handcannon"]
	var max_follow := 1 if ai_tier == 1 else (2 if ai_tier <= 3 else 3)

	var scores: Dictionary = {}
	# 1. Shadow Mimic Summon
	if _shadow_cd <= 0.0 and not is_instance_valid(_active_echo) and dist_x >= 45.0:
		scores["shadow"] = 0.85 + 0.25 * readiness + randf() * 0.15
	# 2. Ranged Blood-Moon Crescent Wave (high priority against kiting / ranged player!)
	if _crescent_cd <= 0.0 and dist_x > 105.0:
		scores["crescent"] = 0.45 + 0.45 * readiness + (0.38 if player_using_ranged else 0.0) + mimic.habit_ratio("ranged_poke") * 0.35 + randf() * 0.20
	# 3. Aerial Bat-Wing Leap & Plunge
	if _aerial_cd <= 0.0 and boss.is_on_floor() and (dy < -30.0 or dist_x > 82.0):
		scores["aerial"] = (0.92 if dy < -30.0 else 0.42 + 0.30 * readiness) + randf() * 0.22
	# 4. Cross-Up Iaido Dash (deadly mid/long gap-closer!)
	if dist_x > 88.0:
		scores["iaido"] = 0.52 + 0.35 * readiness + (0.25 if player_using_ranged else 0.0) + randf() * 0.22
	# 5. Double-Step Fencing Thrust Flurry
	if dist_x >= 55.0 and dist_x <= 155.0:
		scores["thrust"] = 0.48 + 0.26 * readiness + randf() * 0.24
	# 6. Close-range Swordmaster Combo / Mixups
	if dist_x <= 95.0:
		scores["combo"] = 0.56 + 0.22 * readiness + randf() * 0.24
		if mimic.habit_ratio("parry_fish") > 0.18 or ai_tier >= 3:
			scores["delayed"] = 0.44 + mimic.habit_ratio("parry_fish") * 0.48 + 0.20 * readiness + randf() * 0.20
		if mimic.habit_ratio("roll_behind") > 0.18 or dist_x < 52.0:
			scores["spin"] = 0.42 + mimic.habit_ratio("roll_behind") * 0.45 + randf() * 0.20
	# 7. Active Guard Stance
	if _guard_cd <= 0.0 and dist_x < 82.0 and not player_using_ranged:
		scores["guard"] = 0.30 + mimic.habit_ratio("light_chain") * 0.55 + (0.22 if mimic.recent_streak("light_chain") >= 2 else 0.0) + randf() * 0.15
	# 8. Acrobatic Backflip Reset
	if _backflip_cd <= 0.0 and dist_x < 64.0 and boss.is_on_floor():
		scores["backflip"] = 0.24 + (0.42 if _recent_hits >= 1 else 0.0) + randf() * 0.18
	# 9. Anti-Air Rising Fang
	if dy < -28.0 and dist_x < 96.0:
		scores["rising"] = 0.82 + randf() * 0.20

	var best_key := "combo"
	var best_val := -1.0
	for k: String in scores.keys():
		var v := float(scores[k])
		if v > best_val:
			best_val = v
			best_key = k

	match best_key:
		"shadow":
			state = State.SHADOW_CAST
			_phase_max = 0.46
			_t = 0.46
			_shadow_cd = lerpf(8.5, 6.2, readiness)
			rig.set_weapon_id(mimic.learned_weapon_id)
			_morph_left = 2.6
			AudioManager.play_sfx_at("sfx_duke_draw", boss.global_position, -4.0, 0.08, 620.0)
		"crescent":
			_begin_move(Move.BLOOD_CRESCENT, 1 if ai_tier >= 3 else 0)
		"aerial":
			_begin_aerial_leap(player)
		"iaido":
			_begin_move(Move.IAIDO_DASH, mini(2, max_follow))
		"thrust":
			_begin_move(Move.THRUST_FLURRY, mini(1, max_follow))
		"delayed":
			_begin_move(Move.DELAYED_CLEAVE, mini(1, max_follow))
		"spin":
			_begin_move(Move.SPIN_REAP, mini(1, max_follow))
		"guard":
			state = State.GUARD
			_guard_hits = 0
			_phase_max = lerpf(0.56, 0.42, readiness)
			_t = _phase_max
			_guard_cd = 2.8
			AudioManager.play_sfx_at("sfx_parry", boss.global_position, -5.5, 0.08, 580.0)
		"backflip":
			_begin_backflip()
		"rising":
			_begin_move(Move.RISING_FANG, 1)
		_:
			_begin_move(Move.CROSS_SLASH, max_follow)


func _begin_backflip() -> void:
	state = State.BACKFLIP
	_phase_max = 0.38
	_t = 0.38
	_backflip_cd = lerpf(3.4, 2.4, readiness)
	boss.velocity = Vector2(-float(facing) * 275.0, -245.0)
	rig.spawn_dust(7, float(facing))
	AudioManager.play_sfx_at("sfx_dodge", boss.global_position, -4.5, 0.08, 600.0)


func _begin_aerial_leap(player: PlayerSide) -> void:
	state = State.AERIAL_LEAP
	_phase_max = 0.36
	_t = 0.36
	_aerial_cd = lerpf(5.2, 3.6, readiness)
	var dx := (player.global_position.x - boss.global_position.x) if is_instance_valid(player) else (float(facing) * 125.0)
	_set_facing(1 if dx >= 0.0 else -1)
	var vx := clampf(dx * 0.95, -210.0, 210.0)
	boss.velocity = Vector2(vx, -395.0)
	rig.spawn_dust(8, -float(facing))
	AudioManager.play_sfx_at("sfx_dodge", boss.global_position, -4.0, 0.06, 620.0)


func _chain_combo(dx: float, dy: float) -> void:
	_set_facing(1 if dx >= 0.0 else -1)
	if dy < -34.0:
		_begin_move(Move.RISING_FANG, 0)
	elif absf(dx) > 102.0:
		_begin_move(Move.IAIDO_DASH, 0)
	elif mimic.habit_ratio("roll_behind") > 0.20 and randf() < 0.42:
		_begin_move(Move.SPIN_REAP, 0)
	else:
		match move:
			Move.CROSS_SLASH:
				_begin_move(Move.UP_SLICE, _combo_left - 1)
			Move.UP_SLICE:
				_begin_move(Move.DELAYED_CLEAVE if randf() < (0.45 + 0.25 * readiness) else Move.SPIN_REAP, 0)
			Move.BLOOD_CRESCENT:
				# Seamless ranged -> melee rushdown follow-up!
				_begin_move(Move.IAIDO_DASH, 0)
			Move.THRUST_FLURRY, Move.IAIDO_DASH:
				_begin_move(Move.SPIN_REAP if absf(dx) < 75.0 else Move.UP_SLICE, 0)
			_:
				_begin_move(Move.CROSS_SLASH, 0)


func _begin_move(m: int, follow_ups: int) -> void:
	move = m
	_combo_left = maxi(0, follow_ups)
	state = State.WINDUP
	_hit_done = false
	_hit_second_done = false
	rig.afterimage_active = false
	var tempo := lerpf(1.08, 0.88, readiness)
	match move:
		Move.CROSS_SLASH: _phase_max = 0.25 * tempo
		Move.UP_SLICE: _phase_max = 0.22 * tempo
		Move.RISING_FANG: _phase_max = 0.22 * tempo
		Move.DELAYED_CLEAVE: _phase_max = 0.50
		Move.SPIN_REAP: _phase_max = 0.25 * tempo
		Move.IAIDO_DASH: _phase_max = 0.42 * tempo
		Move.COUNTER_SLASH: _phase_max = 0.24 * tempo
		Move.THRUST_FLURRY: _phase_max = 0.25 * tempo
		Move.BLOOD_CRESCENT:
			_phase_max = 0.30 * tempo
			_crescent_cd = lerpf(3.4, 1.9, readiness)
	_t = _phase_max
	_apply_move_frame(0, 0.0)
	AudioManager.play_sfx_at("sfx_duke_draw", boss.global_position, -6.0, 0.08, 620.0)


func _enter_active(player: PlayerSide, aim_world: Vector2) -> void:
	state = State.ACTIVE
	_phase_max = 0.34 if move in [Move.IAIDO_DASH, Move.THRUST_FLURRY] else (0.22 if move in [Move.SPIN_REAP, Move.DELAYED_CLEAVE] else 0.18)
	_t = _phase_max
	rig.glint_kind = RIG_SCRIPT.Glint.NONE
	var f := float(facing)
	var sub: String = str(mimic.learned_subtype) if _morph_left > 0.0 else "blade"
	match move:
		Move.CROSS_SLASH:
			boss.velocity.x = f * 265.0
			rig.afterimage_active = true
			rig.spawn_dust(5, -f)
			rig.emit_slash_vfx("", Vector2(f, 0.0), 66.0, 0, false, sub)
		Move.UP_SLICE:
			boss.velocity.x = f * 240.0
			rig.afterimage_active = true
			rig.spawn_dust(4, -f)
			rig.emit_slash_vfx("rise_cut", Vector2(f, -0.32).normalized(), 64.0, 1, false, sub)
		Move.RISING_FANG:
			boss.velocity.x = f * 200.0
			if boss.is_on_floor(): boss.velocity.y = -315.0
			rig.afterimage_active = true
			rig.spawn_dust(6, -f)
			rig.emit_slash_vfx("rise_cut", Vector2(f * 0.65, -0.75).normalized(), 70.0, 1, true, sub)
		Move.DELAYED_CLEAVE:
			boss.velocity.x = f * 330.0
			rig.afterimage_active = true
			rig.spawn_dust(8, -f)
			rig.emit_slash_vfx("", Vector2(f, 0.12).normalized(), 74.0, 2, true, sub)
		Move.SPIN_REAP:
			boss.velocity.x = f * 225.0
			rig.afterimage_active = true
			rig.spawn_dust(6, -f)
			rig.emit_slash_vfx("spin", Vector2(f, 0.0), 72.0, 2, true, sub)
		Move.IAIDO_DASH:
			boss.velocity.x = f * 580.0
			rig.afterimage_active = true
			rig.spawn_dust(10, -f)
			rig.emit_slash_vfx("iaido", Vector2(f, 0.0), 82.0, 2, true, sub)
			AtmosphereEngine.flash(boss.get_parent(), boss.global_position + Vector2(0, -40), Color("#ff3b6b"), 96.0, 0.16)
			Fx.camera_shake(boss.get_tree(), 4.2, 0.12)
		Move.COUNTER_SLASH:
			boss.velocity.x = f * 310.0
			rig.afterimage_active = true
			rig.spawn_dust(6, -f)
			rig.emit_slash_vfx("", Vector2(f, 0.0), 70.0, 2, true, sub)
		Move.THRUST_FLURRY:
			boss.velocity.x = f * 285.0
			rig.afterimage_active = true
			rig.spawn_dust(5, -f)
			rig.emit_slash_vfx("thrust", Vector2(f, 0.0), 72.0, 0, false, "spear")
		Move.BLOOD_CRESCENT:
			boss.velocity.x = f * 120.0
			rig.spawn_dust(6, -f)
			rig.emit_slash_vfx("", Vector2(f, 0.0), 72.0, 2, true, "blade")
			_fire_blood_crescent(player, aim_world)
	_apply_move_frame(1, 0.0)
	AudioManager.play_sfx_at("sfx_duke_crescent", boss.global_position, -3.5, 0.08, 640.0)


func _fire_blood_crescent(player: PlayerSide, aim_world: Vector2) -> void:
	var origin := boss.global_position + Vector2(float(facing) * 28.0, -42.0)
	var base_dir := (aim_world - origin).normalized()
	if base_dir.length_squared() < 0.01 or signf(base_dir.x) * float(facing) < 0.0:
		base_dir = Vector2(float(facing), 0.0)
	var angles: Array = [0.0] if ai_tier < 3 else [-0.14, 0.06]
	for a_val in angles:
		var a: float = float(a_val)
		var v := base_dir.rotated(a) * lerpf(320.0, 395.0, readiness)
		var dmg := roundi(19.0 * boss._arena_damage)
		var shot := Projectile.spawn(boss.get_parent(), boss.tile_world, origin, v,
			dmg, 120.0, Color("#ff3562"), false, 0, 0, false,
			boss.attack_pen, 8.0, 0.0)
		shot.flight = Projectile.Flight.CRESCENT
		shot.hit_cause = "猩红大公爵 · 血月剑气"
		shot.mark_arena_shot(boss)


func _enter_recovery() -> void:
	state = State.RECOVERY
	var base_rec := 0.14 if _combo_left > 0 else (0.34 if move in [Move.DELAYED_CLEAVE, Move.IAIDO_DASH] else 0.22)
	_phase_max = base_rec * lerpf(1.12, 0.72, readiness)
	_t = _phase_max
	if move == Move.IAIDO_DASH:
		rig.spawn_dust(8, float(facing))


func _check_melee_hit(player: PlayerSide) -> void:
	if not is_instance_valid(player) or GameState.hp <= 0: return
	var dp := player.global_position - boss.global_position
	var reach := 92.0 if move in [Move.IAIDO_DASH, Move.DELAYED_CLEAVE, Move.SPIN_REAP, Move.THRUST_FLURRY] else 82.0
	var vert := 58.0 if move == Move.RISING_FANG else 44.0
	var in_front := move in [Move.SPIN_REAP, Move.IAIDO_DASH] or signf(dp.x) * float(facing) >= -0.25 or absf(dp.x) < 24.0
	if absf(dp.x) <= reach and absf(dp.y) <= vert and in_front:
		_hit_done = true
		if player.is_parry_active():
			player.on_parry_success(boss)
			return
		if player._melee_phase == PlayerSide.MeleePhase.ACTIVE and move != Move.DELAYED_CLEAVE:
			_on_blade_clash(player, 20.0)
			player.on_blade_clash(boss)
			return
		var base_dmg := 25.0 if move in [Move.DELAYED_CLEAVE, Move.IAIDO_DASH] else (15.0 if move == Move.THRUST_FLURRY else 19.0)
		var dmg := roundi(base_dmg * boss._arena_damage)
		var kb := Vector2(float(facing) * 165.0, -150.0 if move == Move.RISING_FANG else -95.0)
		var hit := player.take_ballistic_damage(dmg, dmg * 0.34, boss.attack_pen, kb,
			"猩红大公爵 · 血剑", null, PlayerSide.Impact.NORMAL, Vector2.UP, WeaponVfx.Strike.ROSE, 0.0, false, boss.combat_rank())
		if hit:
			boss.restore_arena_health(roundi(boss.max_hp * 0.02))


func _check_plunge_hit(player: PlayerSide) -> void:
	if not is_instance_valid(player) or GameState.hp <= 0: return
	var dp := player.global_position - boss.global_position
	if absf(dp.x) <= 74.0 and absf(dp.y) <= 50.0:
		_hit_done = true
		if player.is_parry_active():
			player.on_parry_success(boss)
			return
		var dmg := roundi(27.0 * boss._arena_damage)
		var kb := Vector2(signf(dp.x if absf(dp.x) > 1.0 else float(facing)) * 190.0, -125.0)
		player.take_ballistic_damage(dmg, dmg * 0.40, boss.attack_pen, kb,
			"猩红大公爵 · 血月坠斩", null, PlayerSide.Impact.CRUSH, Vector2.UP, WeaponVfx.Strike.ROSE, 0.0, false, boss.combat_rank())


func _summon_shadow_echo(player: PlayerSide) -> void:
	if not is_instance_valid(player): return
	var seq := mimic.build_echo_sequence()
	var side := -1.0 if player.global_position.x > boss.global_position.x else 1.0
	var spawn_x := player.global_position.x + side * 102.0
	if boss.arena_bounds.has_area():
		spawn_x = clampf(spawn_x, boss.arena_bounds.position.x + 36.0, boss.arena_bounds.end.x - 36.0)
	var spawn_pos := Vector2(spawn_x, _floor_y)
	_active_echo = MIMIC_SCRIPT.spawn_echo(boss.get_parent(), boss, player, spawn_pos,
		mimic.learned_weapon_id, mimic.learned_subtype, seq)
	JUICE.spawn_ground_shockwave(boss.get_parent(), spawn_pos, 64.0, Color("#ff3b6b"))
	AtmosphereEngine.flash(boss.get_parent(), spawn_pos + Vector2(0, -40), Color("#ff3b6b"), 102.0, 0.22)
	AudioManager.play_sfx_at("sfx_arena_strike_blood", spawn_pos, -4.5, 0.08, 640.0)
