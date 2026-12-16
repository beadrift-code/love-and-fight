extends RefCounted
## Shadow Learning System for Crimson Duke Phase 1:
## 1. Tracks the player's combat habits in a sliding window to adapt Duke's counter-move weights.
## 2. Captures the player's recent 2-3 move combo DNA + ACTUAL equipped weapon def_id & subtype.
## 3. Spawns a grounded CharacterBody2D Crimson Shadow Echo using the 72-frame Blasphemous-grade DuelistRig
##    that replays the player's learned sequence with crimson afterimages & matching weapon-subtype WeaponVfx!

const RIG_SCRIPT := preload("res://scripts/combat/duelist_rig.gd")
const MAX_HISTORY := 10
const MAX_SEQ := 3

var _habits: Array[String] = []
var _combo_dna: Array[String] = []
var learned_weapon_id: String = "wpn_blade_t5_crimson"
var learned_subtype: String = "blade"


func record_habit(tag: String) -> void:
	_habits.append(tag)
	if _habits.size() > MAX_HISTORY:
		_habits.pop_front()


func record_player_attack(move_tag: String, weapon_id: String, weapon_subtype: String) -> void:
	if not weapon_id.is_empty():
		learned_weapon_id = weapon_id
	if not weapon_subtype.is_empty():
		learned_subtype = weapon_subtype
	record_habit(move_tag)
	_combo_dna.append(move_tag)
	if _combo_dna.size() > MAX_SEQ:
		_combo_dna.pop_front()


func habit_ratio(tag: String) -> float:
	if _habits.is_empty(): return 0.0
	var count := 0
	for h: String in _habits:
		if h == tag: count += 1
	return float(count) / float(_habits.size())


func recent_streak(tag: String) -> int:
	var n := 0
	for i in range(_habits.size() - 1, -1, -1):
		if _habits[i] == tag: n += 1
		else: break
	return n


func build_echo_sequence() -> Array[String]:
	if _combo_dna.size() >= 2:
		return _combo_dna.duplicate()
	return ["light_chain", "up_slash", "heavy_charge"]


static func spawn_echo(parent: Node, owner_boss: CaveEnemy, target: PlayerSide, origin: Vector2,
		weapon_id: String, weapon_sub: String, seq: Array[String]) -> CharacterBody2D:
	var echo := ShadowEchoBody.new()
	echo.setup(owner_boss, target, origin, weapon_id, weapon_sub, seq)
	parent.add_child(echo)
	return echo


class ShadowEchoBody extends CharacterBody2D:
	var _boss: CaveEnemy
	var _target: PlayerSide
	var _rig: Node2D
	var _weapon_id: String = "wpn_blade_t5_crimson"
	var _subtype: String = "blade"
	var _seq: Array[String] = []
	var _idx: int = 0
	var _phase: int = 0 # 0=MATERIALIZE, 1=RUN_IN, 2=WINDUP, 3=ACTIVE, 4=RECOVERY, 5=FADE
	var _t: float = 0.0
	var _phase_max: float = 0.25
	var _clock: float = 0.0
	var _hit_done: bool = false
	var _facing: int = -1

	func setup(owner_boss: CaveEnemy, target: PlayerSide, origin: Vector2, weapon_id: String, weapon_sub: String, seq: Array[String]) -> void:
		_boss = owner_boss
		_target = target
		_weapon_id = weapon_id if not weapon_id.is_empty() else "wpn_blade_t5_crimson"
		_subtype = weapon_sub if not weapon_sub.is_empty() else "blade"
		_seq = seq.duplicate()
		global_position = origin
		collision_layer = 0
		collision_mask = 1 | 2
		var col := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(16, 44)
		col.shape = box
		col.position = Vector2(0, -22)
		add_child(col)

		_facing = 1 if (is_instance_valid(target) and target.global_position.x >= origin.x) else -1
		_rig = RIG_SCRIPT.new()
		_rig.is_shadow = true
		_rig.facing = _facing
		add_child(_rig)
		_phase = 0
		_phase_max = 0.24
		_t = 0.24
		modulate.a = 0.0

	func _ready() -> void:
		_rig.set_weapon_id(_weapon_id)

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(_boss) or _boss.hp <= 0 or is_instance_valid(_boss.arena_form):
			queue_free()
			return
		_clock += delta
		velocity.y = minf(380.0, velocity.y + 760.0 * delta)
		_t -= delta

		var aim := (_target.global_position + Vector2(0, -28)) if is_instance_valid(_target) else (global_position + Vector2(float(_facing) * 60.0, -34.0))
		var step := _current_move()
		match _phase:
			0: # Materialize in Blood-Moon Cast pose
				velocity.x = 0.0
				var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
				modulate.a = u * 0.90
				_rig.set_frame(5, 9 + clampi(int(u * 3.0), 0, 2))
				if _t <= 0.0:
					_begin_approach()
			1: # High-speed forward-leaning vampire sprint
				_rig.afterimage_active = true
				if is_instance_valid(_target):
					var dx := _target.global_position.x - global_position.x
					_facing = 1 if dx >= 0.0 else -1
					_rig.facing = _facing
					if absf(dx) > 64.0 and _t > 0.0:
						velocity.x = move_toward(velocity.x, float(_facing) * 255.0, 1250.0 * delta)
						_rig.set_frame(0, 4 + (int(_clock * 12.0) % 4))
					else:
						_start_windup()
				else:
					_start_windup()
			2: # Articulated windup from 72-frame atlas
				_rig.afterimage_active = false
				velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
				var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
				_apply_echo_frame(step, 0, u)
				_rig.glint_kind = RIG_SCRIPT.Glint.DELAY if step == "heavy_charge" else RIG_SCRIPT.Glint.PARRY
				_rig.glint_energy = u
				if _t <= 0.0:
					_enter_active(aim)
			3: # Explosive lunge swing + WeaponVfx
				_rig.afterimage_active = true
				velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
				var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
				_apply_echo_frame(step, 1, u)
				if not _hit_done:
					_check_echo_hit()
				if _t <= 0.0:
					_phase = 4
					_phase_max = 0.20
					_t = 0.20
					_rig.afterimage_active = false
					_rig.glint_kind = RIG_SCRIPT.Glint.NONE
			4: # Follow-through -> next learned move
				velocity.x = move_toward(velocity.x, 0.0, 920.0 * delta)
				var u := clampf(1.0 - _t / maxf(0.05, _phase_max), 0.0, 1.0)
				_apply_echo_frame(step, 2, u)
				if _t <= 0.0:
					_idx += 1
					if _idx < _seq.size():
						_begin_approach()
					else:
						_phase = 5
						_phase_max = 0.24
						_t = 0.24
			5: # Dissolve
				velocity.x = 0.0
				modulate.a = clampf(_t / maxf(0.05, _phase_max), 0.0, 1.0)
				if _t <= 0.0:
					queue_free()
					return

		move_and_slide()
		if _boss.arena_bounds.has_area():
			global_position.x = clampf(global_position.x, _boss.arena_bounds.position.x + 28.0, _boss.arena_bounds.end.x - 28.0)
		_rig.step_visuals(delta, 0.0)

	func _apply_echo_frame(step: String, stage: int, u: float) -> void:
		if step == "up_slash":
			if stage == 0: _rig.set_frame(1, 6 if u < 0.5 else 7)
			elif stage == 1: _rig.set_frame(1, 8 + clampi(int(u * 3.0), 0, 2))
			else: _rig.set_frame(1, 11)
		elif step == "dash_strike":
			if stage == 0: _rig.set_frame(2, clampi(int(u * 3.0), 0, 2))
			elif stage == 1: _rig.set_frame(2, 3 if u < 0.45 else 4)
			else: _rig.set_frame(2, 5)
		else:
			if stage == 0: _rig.set_frame(1, clampi(int(u * 3.0), 0, 2))
			elif stage == 1: _rig.set_frame(1, 3 if u < 0.5 else 4)
			else: _rig.set_frame(1, 5)

	func _current_move() -> String:
		return _seq[_idx] if _idx < _seq.size() else "light_chain"

	func _begin_approach() -> void:
		_phase = 1
		_phase_max = 0.42
		_t = 0.42

	func _start_windup() -> void:
		var step := _current_move()
		var wind := 0.34 if step == "heavy_charge" else 0.24
		_phase = 2
		_phase_max = wind
		_hit_done = false
		_t = wind
		_apply_echo_frame(step, 0, 0.0)
		AudioManager.play_sfx_at("sfx_duke_draw", global_position, -8.5, 0.14, 540.0)

	func _enter_active(aim: Vector2) -> void:
		var step := _current_move()
		var combo_step := 1 if step == "up_slash" else (2 if step == "heavy_charge" else 0)
		var is_fin := step == "heavy_charge"
		var style := "iaido" if step == "dash_strike" else ("rise_cut" if step == "up_slash" else "")
		_phase = 3
		_phase_max = 0.24 if step == "dash_strike" else 0.18
		_t = _phase_max
		_rig.glint_kind = RIG_SCRIPT.Glint.NONE
		var dir_v := (aim - (global_position + Vector2(0, -34))).normalized()
		if dir_v.length_squared() < 0.01:
			dir_v = Vector2(float(_facing), 0.0)
		if _subtype in ["shortbow", "longbow", "crossbow", "matchlock", "handcannon"]:
			_fire_mimic_shot(dir_v)
			_hit_done = true
		else:
			velocity.x = float(_facing) * (390.0 if step == "dash_strike" else 240.0)
			_rig.emit_slash_vfx(style, dir_v, 64.0, combo_step, is_fin, _subtype)
			AudioManager.play_sfx_at("sfx_duke_crescent", global_position, -7.0, 0.12, 540.0)

	func _fire_mimic_shot(dir_v: Vector2) -> void:
		if not is_instance_valid(_boss): return
		var origin := global_position + Vector2(float(_facing) * 24.0, -40.0)
		var shot := Projectile.spawn(get_parent(), _boss.tile_world, origin, dir_v * 340.0,
			roundi(16.0 * _boss._arena_damage), 110.0, Color("#ff5b84"), false, 0, 0, false,
			maxi(1, _boss.attack_pen - 1), 6.0, 0.0)
		shot.flight = Projectile.Flight.CRESCENT
		shot.hit_cause = "猩红血影 · 拟态"
		shot.mark_arena_shot(_boss)

	func _check_echo_hit() -> void:
		if not is_instance_valid(_target) or GameState.hp <= 0: return
		var delta_p := _target.global_position - global_position
		if absf(delta_p.x) <= 68.0 and absf(delta_p.y) <= 44.0 and signf(delta_p.x) * float(_facing) >= -0.25:
			_hit_done = true
			if _target.is_parry_active():
				_target.on_parry_success(_boss)
				_phase = 5
				_phase_max = 0.14
				_t = 0.14
				return
			if _target._melee_phase == PlayerSide.MeleePhase.ACTIVE:
				_target.on_blade_clash(self)
				AudioManager.play_sfx("sfx_parry_perfect", -4.0, 0.08, 0, 1.12)
				velocity.x = -float(_facing) * 90.0
				return
			var dmg := roundi(17.0 * _boss._arena_damage)
			_target.take_ballistic_damage(dmg, dmg * 0.3, _boss.attack_pen,
				Vector2(float(_facing) * 140.0, -95.0), "猩红血影 · 拟态", null,
				PlayerSide.Impact.NORMAL, Vector2.UP, WeaponVfx.Strike.ROSE, 0.0, false, _boss.combat_rank())
