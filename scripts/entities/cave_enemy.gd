class_name CaveEnemy
extends CharacterBody2D
## 地下生态怪物库 (12 种常规怪 + 4 大多阶段区域/终极 Boss)：
## - 浅层(4)：bat, slime(死亡分裂), goblin_bomber(投弹手), cave_spider(减速蛛网)
## - 中层(4)：skeleton, mimic, spore_bomber(自爆孢子虫), sniper_skeleton(红线狙击弩手)
## - 深层(4)：shadow_assassin(潜行闪现背刺), abyss_shieldbearer(正面大盾80%减伤), crimson_warlock(追踪暗影球+治疗同伴), lava_golem(砸地冲击波)
## - 4 大 Boss：mini_spider_queen(2阶), mini_fungal_colossus(2阶缩壳菌核), mini_crimson_duke(2阶瞬移居合), boss_warden(3阶图腾+落雷)

signal killed(kind: String, pos: Vector2)
signal boss_event(kind: String, stage: String)

enum Pose { REST, WALK_A, WALK_B, WALK_C, PREPARE, STRIKE, HURT, CHANNEL, COIL, LOCK, FOLLOW, SETTLE }
const STRIKE_TIME := 0.24
const SECOND_PHASE_HP := 0.50
const WARDEN_SECOND_HP := 0.65
const WARDEN_THIRD_HP := 0.30

const BOSS_KINDS: Array[String] = ["mini_spider_queen", "mini_fungal_colossus", "mini_crimson_duke", "boss_warden"]

# Local weight shift in world pixels, torso angle, and height at full anticipation / release.
# The boots register on the floor while the drawn body moves independently of its hitbox.
# First cue belongs to the tell, second to the actual launch or takeoff.
const ATTACK_SOUNDS := {
	"bat": ["sfx_beast_coil", "sfx_bat_wing"],
	"slime": ["sfx_beast_coil", "sfx_mob_slime"],
	"spore_bomber": ["sfx_beast_coil", "sfx_beast_snap"],
	"mimic": ["sfx_rivet_set", "sfx_beast_snap"],
	"cave_spider": ["sfx_beast_coil", "sfx_beast_snap"],
	"skeleton": ["sfx_bone_draw", "sfx_bone_cast"],
	"goblin_bomber": ["sfx_rivet_set", "sfx_bomb_toss"],
	"sniper_skeleton": ["sfx_bone_draw", "sfx_rivet_fire"],
	"shadow_assassin": ["sfx_shade_draw", "sfx_shade_knife"],
	"abyss_shieldbearer": ["sfx_rivet_set", "sfx_rivet_fire"],
	"crimson_warlock": ["sfx_hex_inhale", "sfx_hex_cast"],
	"lava_golem": ["sfx_colossus_draw", "sfx_mob_growl"],
	"mini_spider_queen": ["sfx_brood_call", "sfx_brood_web"],
	"mini_fungal_colossus": ["sfx_colossus_draw", "sfx_colossus_spores"],
	"mini_crimson_duke": ["sfx_duke_draw", "sfx_duke_crescent"],
	"boss_warden": ["sfx_warden_draw", "sfx_warden_rune"],
}
const ATTACK_POSES := {
	"bat": [Vector3(-2,-0.24,0.86), Vector3(3,0.26,0.78)],
	"slime": [Vector3(-1,-0.06,0.66), Vector3(2,0.12,1.22)],
	"mimic": [Vector3(-2,-0.15,0.80), Vector3(3,0.20,1.12)],
	"spore_bomber": [Vector3(-1,-0.08,0.77), Vector3(2,0.17,1.16)],
	"cave_spider": [Vector3(-2,-0.12,1.11), Vector3(3,0.13,0.84)],
	"skeleton": [Vector3(-3,-0.23,1.04), Vector3(4,0.20,0.95)],
	"goblin_bomber": [Vector3(-3,-0.27,0.89), Vector3(3,0.22,1.06)],
	"sniper_skeleton": [Vector3(1,0.08,0.89), Vector3(-3,-0.15,1.01)],
	"abyss_shieldbearer": [Vector3(2,-0.03,0.96), Vector3(-5,-0.10,0.94)],
	"lava_golem": [Vector3(0,-0.06,1.12), Vector3(0,0.04,0.76)],
	"shadow_assassin": [Vector3(-3,-0.16,0.83), Vector3(5,0.26,0.93)],
	"crimson_warlock": [Vector3(-1,-0.06,1.12), Vector3(2,0.12,0.98)],
	"mini_spider_queen": [Vector3(-3,-0.16,1.14), Vector3(4,0.15,0.85)],
	"mini_fungal_colossus": [Vector3(0,0.04,0.78), Vector3(0,-0.08,1.17)],
	"mini_crimson_duke": [Vector3(-4,-0.19,0.88), Vector3(6,0.27,0.96)],
	"boss_warden": [Vector3(-1,-0.09,1.07), Vector3(2,0.12,0.89)],
}

var kind: String = "slime"
var depth_tier: int = 1
var tile_world: TileWorld = null
var max_hp: int = 40
var hp: int = 40
var armor_class: int = 0
var max_armor_dur: float = 0.0
var armor_dur: float = 0.0
var contact_dmg: int = 12
var attack_pen: int = 1
var hit_radius: float = 14.0
var alert_timer: float = 0.0
var dormant_mimic: bool = false
var boss_phase: int = 1
var is_split_child: bool = false
var _boss_intro_done: bool = false

# P0 韧性(Poise)、体型重量级(0轻/1中/2重/3Boss)、小硬直、破绽与局部顿帧
var max_poise: float = 40.0
var poise: float = 40.0
var mob_weight: int = 0
var vulnerable_t: float = 0.0
var _flinch_t: float = 0.0
var _poise_regen_delay: float = 0.0
var _hitstop_t: float = 0.0
var _pending_kb_vel: Vector2 = Vector2.ZERO
var _has_pending_kb: bool = false
var _last_hit_vel: Vector2 = Vector2(90.0, -80.0)

# P1/P2 近远程联动状态：浮空 / 钉墙 / 流血叠层放血 / 火药附着引爆 / 猎手标记
var airborne_t: float = 0.0
var pinned_t: float = 0.0
var _pin_side := 1
var bleed_stacks: int = 0
var bleed_t: float = 0.0
var _bleed_tick: float = 0.0
var powder_t: float = 0.0
var _powder_bonus := 0
var toxin_t := 0.0
var burn_t := 0.0
var _dot_tick := 0.0
var marked_t: float = 0.0

var _bat_windup := 0.0
var _bat_dive := 0.0
var _bat_heading := Vector2.RIGHT
var _hop_attacking := false
var _takeoff_at := Vector2.ZERO
var _strike_pose := 0.0
var _spr: Sprite2D = null
var _rest_scale := Vector2.ONE
var _rest_y := 0.0
var _anim_t: float = 0.0
var _act_cd: float = 0.0
var _telegraph_t: float = 0.0
var _windup_total := 0.0
var _aim_locked := false
var _attack_dir := Vector2.RIGHT
var _shot_velocities := PackedVector2Array()
var _heal_target: CaveEnemy
var _spore_drift := PackedFloat32Array()
var _blink_pending := false
var _blink_destination := Vector2.ZERO
var _body_size := Vector2.ZERO
var _cue: EnemyAttackCue
var _observer: PlayerSide
var _hit_recoil := 0.0
var _hurt_flash: float = 0.0
var _stun_t: float = 0.0
var _patrol_dir: int = 1
var _fuse_t: float = 0.0
var _rupturing := false
var _shell_heal_t: float = 0.0
var _shell_heal_remainder := 0.0
var _active_boss_nodes: Array[Node] = []
var _lightning_t: float = 0.0
var _lightning_target: Vector2 = Vector2.ZERO
var _knockback_t: float = 0.0
var _wall_slam_cd: float = 0.0


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_kind: String, p_depth_tier: int = 1) -> CaveEnemy:
	var e := CaveEnemy.new()
	e.tile_world = world
	e.kind = p_kind
	e.depth_tier = clampi(p_depth_tier, 1, 3)
	e.position = pos
	parent.add_child(e)
	return e


func is_boss() -> bool:
	return kind in BOSS_KINDS


func apply_stun(dur: float) -> void:
	_stun_t = maxf(_stun_t, dur)
	_interrupt_attack()
	velocity.x = 0.0


func on_boss_node_destroyed(node_ref: Node) -> void:
	_active_boss_nodes.erase(node_ref)
	if kind == "mini_fungal_colossus" and _active_boss_nodes.is_empty() and _shell_heal_t > 0.0:
		_shell_heal_t = 0.0
		WeaponVfx.strike_contact(get_parent(), global_position + Vector2(0, _rest_y), Vector2.UP, WeaponVfx.Strike.SHELL)
		apply_stun(3.0)
		boss_event.emit(kind, "phase2_break")
	elif kind == "boss_warden" and _active_boss_nodes.is_empty():
		apply_stun(2.2)
		boss_event.emit(kind, "phase2_break")


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 8
	collision_mask = 1 | 2

	_spr = Sprite2D.new()
	_spr.z_index = 4

	var hp_mult: float = (1.20 if GameState.has_raid_modifier("blood_moon") else 1.0) * (1.0 if depth_tier == 1 else (2.15 if depth_tier == 2 else 3.85))
	var dmg_bonus: int = 0 if depth_tier == 1 else (8 if depth_tier == 2 else 18)
	var arm_bonus: int = 0 if depth_tier == 1 else (2 if depth_tier == 2 else 4)
	var shape := RectangleShape2D.new()

	match kind:
		"bat":
			max_hp = int(38.0 * hp_mult); contact_dmg = 10 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 20); attack_pen = mini(5, depth_tier)
			hit_radius = 12.0; shape.size = Vector2(14, 14)
			collision_mask = 1; max_poise = 20.0; mob_weight = 0
		"slime":
			max_hp = int((24.0 if is_split_child else 52.0) * hp_mult); contact_dmg = 13 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 24); attack_pen = mini(5, depth_tier + 1)
			hit_radius = 10.0 if is_split_child else 13.0; shape.size = Vector2(16, 14)
			if is_split_child: _spr.scale = Vector2(0.7, 0.7)
			max_poise = 16.0 if is_split_child else 28.0; mob_weight = 0

		"goblin_bomber":
			max_hp = int(46.0 * hp_mult); contact_dmg = 11 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 20); attack_pen = mini(5, depth_tier + 1)
			hit_radius = 14.0; shape.size = Vector2(14, 24)
			max_poise = 30.0; mob_weight = 0

		"cave_spider":
			max_hp = int(44.0 * hp_mult); contact_dmg = 12 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 18); attack_pen = mini(5, depth_tier)
			hit_radius = 13.0; shape.size = Vector2(16, 14)
			max_poise = 26.0; mob_weight = 0

		"skeleton":
			max_hp = int(68.0 * hp_mult); armor_class = mini(5, 1 + arm_bonus); max_armor_dur = 42.0 + float(arm_bonus * 24)
			contact_dmg = 17 + dmg_bonus; attack_pen = mini(5, 1 + depth_tier)
			hit_radius = 16.0; shape.size = Vector2(14, 32)
			max_poise = 52.0 + float(depth_tier * 8); mob_weight = 1

		"mimic":
			max_hp = int(96.0 * hp_mult); armor_class = mini(5, 2 + arm_bonus); max_armor_dur = 52.0 + float(arm_bonus * 25)
			contact_dmg = 24 + dmg_bonus; attack_pen = mini(5, 2 + depth_tier)
			hit_radius = 15.0; dormant_mimic = true; shape.size = Vector2(18, 18)
			max_poise = 72.0; mob_weight = 1

		"spore_bomber":
			max_hp = int(56.0 * hp_mult); armor_class = mini(4, arm_bonus); max_armor_dur = 25.0
			contact_dmg = 30 + dmg_bonus; attack_pen = 3
			hit_radius = 14.0; shape.size = Vector2(16, 16)
			max_poise = 32.0; mob_weight = 0

		"sniper_skeleton":
			max_hp = int(58.0 * hp_mult); armor_class = mini(5, 1 + arm_bonus); max_armor_dur = 35.0
			contact_dmg = 15 + dmg_bonus; attack_pen = mini(5, 2 + depth_tier)
			hit_radius = 15.0; shape.size = Vector2(14, 30)
			max_poise = 42.0; mob_weight = 1

		"shadow_assassin":
			max_hp = int(78.0 * hp_mult); armor_class = 3; max_armor_dur = 55.0
			contact_dmg = 28 + dmg_bonus; attack_pen = 4
			hit_radius = 15.0; shape.size = Vector2(14, 30)
			max_poise = 48.0; mob_weight = 1

		"abyss_shieldbearer":
			max_hp = int(115.0 * hp_mult); armor_class = 5; max_armor_dur = 110.0
			contact_dmg = 24 + dmg_bonus; attack_pen = 4
			hit_radius = 17.0; shape.size = Vector2(18, 34)
			max_poise = 96.0; mob_weight = 2

		"crimson_warlock":
			max_hp = int(84.0 * hp_mult); armor_class = 3; max_armor_dur = 60.0
			contact_dmg = 20 + dmg_bonus; attack_pen = 4
			hit_radius = 15.0; shape.size = Vector2(16, 26); collision_mask = 1
			max_poise = 48.0; mob_weight = 1

		"lava_golem":
			max_hp = int(145.0 * hp_mult); armor_class = 5; max_armor_dur = 135.0
			contact_dmg = 34 + dmg_bonus; attack_pen = 5
			hit_radius = 20.0; shape.size = Vector2(22, 36)
			max_poise = 128.0; mob_weight = 2

		"mini_spider_queen":
			max_hp = 260; armor_class = 2; max_armor_dur = 65.0; contact_dmg = 22; attack_pen = 3
			hit_radius = 20.0; shape.size = Vector2(22, 24)
			max_poise = 135.0; mob_weight = 3

		"mini_fungal_colossus":
			max_hp = 420; armor_class = 3; max_armor_dur = 100.0; contact_dmg = 28; attack_pen = 4
			hit_radius = 22.0; shape.size = Vector2(24, 38)
			max_poise = 170.0; mob_weight = 3

		"mini_crimson_duke":
			max_hp = 540; armor_class = 4; max_armor_dur = 130.0; contact_dmg = 34; attack_pen = 5
			hit_radius = 20.0; shape.size = Vector2(18, 38)
			max_poise = 185.0; mob_weight = 3

		"boss_warden":
			max_hp = int(720.0 * (1.20 if GameState.has_raid_modifier("blood_moon") else 1.0))
			armor_class = 5; max_armor_dur = 180.0; contact_dmg = 38; attack_pen = 5
			hit_radius = 24.0; shape.size = Vector2(24, 46)
			max_poise = 235.0; mob_weight = 3

		_:
			max_hp = 45; contact_dmg = 12; shape.size = Vector2(16, 16); max_poise = 35.0; mob_weight = 0
	var filename := kind if is_boss() else "mob_" + kind
	var path := "res://assets/sprites/monsters/%s.png" % filename
	_spr.texture = load(path) if ResourceLoader.exists(path) else preload("res://assets/sprites/monsters/mob_slime.png")
	_spr.hframes = Pose.size()
	_spr.vframes = 3 if kind == "boss_warden" else (2 if is_boss() else 1)
	_spr.position.y = -float(_spr.texture.get_height()) / (2.0 * _spr.vframes) * _spr.scale.y

	_rest_scale = _spr.scale
	_rest_y = _spr.position.y

	hp = max_hp
	armor_dur = max_armor_dur
	poise = max_poise
	var col := CollisionShape2D.new()
	col.shape = shape
	_body_size = shape.size
	col.position = Vector2(0, -shape.size.y * 0.5)
	add_child(col)
	add_child(_spr)
	_cue = EnemyAttackCue.new()
	add_child(_cue)
	_cue.setup(_spr)


func on_noise_heard(noise_pos: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_pos) <= radius:
		alert_timer = 6.5
		if dormant_mimic and global_position.distance_to(noise_pos) <= 72.0:
			dormant_mimic = false


func _physics_process(delta: float) -> void:
	if _rupturing:
		_fuse_t = maxf(0.0, _fuse_t - delta)
		if _fuse_t == 0.0:
			_trigger_spore_self_destruct()
		else:
			_combat_art(Pose.CHANNEL)
		return
	# Clean dead references in _active_boss_nodes
	for i in range(_active_boss_nodes.size() - 1, -1, -1):
		if not is_instance_valid(_active_boss_nodes[i]):
			_active_boss_nodes.remove_at(i)

	# 局部受击顿帧：冻结动作并在原位产生高频受击微颤，顿帧结束瞬间释放击退动量！
	if _hitstop_t > 0.0:
		_hitstop_t = maxf(0.0, _hitstop_t - delta)
		_spr.position.x = roundf(_hit_recoil * clampf(_hitstop_t / 0.06, 0.0, 1.0))
		_hurt_flash = maxf(0, _hurt_flash - delta)
		_spr.modulate = Color(2.2, 2.1, 1.85) if _hurt_flash > 0.02 else Color.WHITE
		if _hitstop_t <= 0.0:
			_spr.position.x = 0.0
			if _has_pending_kb:
				velocity = _pending_kb_vel
				_has_pending_kb = false
		queue_redraw()
		return
	_spr.position.x = 0.0

	_strike_pose = maxf(0.0, _strike_pose - delta)
	if _hurt_flash > 0.0:
		_hurt_flash -= delta
		_spr.modulate = Color(2.4, 2.4, 2.4, 1.0)  # Crisp pure-white impact flash!
	elif vulnerable_t > 0.0:
		var pulse: float = 0.85 + 0.30 * sin(float(Time.get_ticks_msec()) * 0.018)
		_spr.modulate = Color(1.45 * pulse, 1.18 * pulse, 0.45, 1.0)
	elif _stun_t > 0.0:
		_spr.modulate = Color("#fae078")
	elif kind == "boss_warden" and boss_phase >= 2:
		_spr.modulate = Color(1.35, 0.72, 0.78, 1.0)
	else:
		_spr.modulate = Color.WHITE

	if _act_cd > 0.0: _act_cd -= delta
	if alert_timer > 0.0: alert_timer -= delta
	if _knockback_t > 0.0: _knockback_t = maxf(0.0, _knockback_t - delta)
	if _wall_slam_cd > 0.0: _wall_slam_cd = maxf(0.0, _wall_slam_cd - delta)
	if powder_t > 0.0: powder_t = maxf(0.0, powder_t - delta)
	if toxin_t > 0.0 or burn_t > 0.0:
		var burning := burn_t > 0
		_dot_tick += delta
		toxin_t = maxf(0,toxin_t-delta)
		burn_t = maxf(0,burn_t-delta)
		if _dot_tick >= 1:
			_dot_tick -= 1
			var tick := 4 if burning else 3
			hp -= tick
			if hp <= 0:
				_die()
				return
	else: _dot_tick = 0
	if marked_t > 0.0: marked_t = maxf(0.0, marked_t - delta)
	if bleed_t > 0.0:
		bleed_t -= delta
		_bleed_tick += delta
		if _bleed_tick >= 1.0 and hp > 1:
			_bleed_tick = 0.0
			var bdot: int = maxi(1, bleed_stacks * 2)
			hp = maxi(1, hp - bdot)
		if bleed_t <= 0.0:
			bleed_stacks = 0
	if _poise_regen_delay > 0.0:
		_poise_regen_delay -= delta
	elif vulnerable_t <= 0.0 and poise < max_poise:
		poise = minf(max_poise, poise + max_poise * 0.22 * delta)

	var player: PlayerSide = null
	var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if not pnodes.is_empty():
		player = pnodes[0] as PlayerSide

	_observer = player
	var dist_to_p: float = 9999.0
	var to_p: Vector2 = Vector2.ZERO
	if player != null:
		to_p = (player.global_position + Vector2(0, -16)) - (global_position + Vector2(0, -14))
		dist_to_p = to_p.length()

	if dist_to_p > 560.0 and alert_timer <= 0.0:
		if _telegraph_t > 0.0 or _bat_windup > 0.0 or _lightning_t > 0.0:
			_interrupt_attack()
		_cue.hide()
		return

	if pinned_t > 0.0:
		_combat_art(6)
		pinned_t -= delta
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if airborne_t > 0.0:
		_combat_art(6)
		airborne_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, 180.0 * delta)
		velocity.y = minf(velocity.y + 300.0 * delta, 210.0)
		_slide_with_wall_slam()
		if hp <= 0: return
		if is_on_floor() and velocity.y >= 0.0 and airborne_t < 0.45:
			airborne_t = 0.0
		queue_redraw()
		return

	if vulnerable_t > 0.0:
		_combat_art(6)
		vulnerable_t -= delta
		if vulnerable_t <= 0.0:
			poise = max_poise
		velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
		if kind not in ["bat", "crimson_warlock"]:
			velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		_slide_with_wall_slam()
		if hp <= 0: return
		queue_redraw()
		return

	if _stun_t > 0.0 or _flinch_t > 0.0:
		_combat_art(6)
		if _stun_t > 0.0: _stun_t -= delta
		if _flinch_t > 0.0: _flinch_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
		if kind not in ["bat", "crimson_warlock"]:
			velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		_slide_with_wall_slam()
		if hp <= 0: return
		queue_redraw()
		return

	if dormant_mimic:
		_cue.hide()
		_spr.frame = 0; velocity.x = 0.0; velocity.y = minf(velocity.y + 680.0 * delta, 320.0)
		move_and_slide()
		if dist_to_p < 46.0:
			dormant_mimic = false
			AudioManager.play_sfx("sfx_devour", -4.0, 0.1)
			CombatReadout.pop(self, &"trap")
		return

	if is_boss() and not _boss_intro_done and player != null and dist_to_p <= 260.0 and EnemyAttackPattern.clear_segment(tile_world,global_position+Vector2(0,-14),player.global_position+Vector2(0,-16)):
		_boss_intro_done = true
		boss_event.emit(kind, "encounter")
	_check_boss_phase_transitions(delta, player)

	# Fungal Colossus P2 Shell Heal channel
	if _shell_heal_t > 0.0:
		_shell_heal_remainder += 22.0 * minf(delta, _shell_heal_t)
		var healed := floori(_shell_heal_remainder + 0.00001)
		hp = mini(max_hp, hp + healed)
		_shell_heal_remainder -= healed
		_shell_heal_t = maxf(0.0, _shell_heal_t - delta)
		_combat_art(Pose.CHANNEL)
		velocity.x = 0.0
		velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		move_and_slide()
		queue_redraw()
		return

	# Spore Bomber fuse countdown
	if _fuse_t > 0.0:
		_fuse_t -= delta
		if _fuse_t <= 0.0:
			_trigger_spore_self_destruct()
			return

	var aggro_range: float = 280.0 if is_boss() else (200.0 if alert_timer <= 0.0 else 340.0)

	if kind == "bat":
		_fly_bat(delta, to_p, dist_to_p, aggro_range)
	elif kind == "crimson_warlock":
		_anim_t += delta * 10.0
		_spr.frame = int(_anim_t) % 4
		if dist_to_p < aggro_range and player != null:
			var want_dist: float = 120.0 if kind == "crimson_warlock" else 0.0
			var desired: Vector2 = to_p.normalized() * (98.0 if dist_to_p > want_dist else -55.0)
			desired.y += sin(_anim_t * 1.3) * 26.0 - (24.0 if kind == "crimson_warlock" else 0.0)
			velocity = velocity.move_toward(desired, 240.0 * delta)
			if _telegraph_t <= 0.0 and _strike_pose <= 0.0:
				_spr.flip_h = to_p.x < 0.0
			if _telegraph_t > 0.0:
				if _advance_windup(delta, player):
					_fire_ranged_pattern(_attack_dir, player, _shot_velocities)
			elif _act_cd <= 0.0:
				_begin_windup(player, EnemyAttackPattern.windup(kind))
				_act_cd = 2.6
		else:
			if _telegraph_t > 0.0: _interrupt_attack()
			velocity = velocity.move_toward(Vector2(sin(_anim_t * 0.4) * 38.0, cos(_anim_t * 0.7) * 18.0), 140.0 * delta)
	else:
		velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		if kind in ["slime", "mimic", "spore_bomber"]:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				_spr.frame = 0 if kind != "mimic" else 1
				if _telegraph_t > 0.0 and player != null:
					if _advance_windup(delta, player):
						var side := signf(_attack_dir.x) if absf(_attack_dir.x) > 0.05 else float(_patrol_dir)
						velocity.y = -240.0 if kind == "mimic" else -195.0
						velocity.x = side * (145.0 if kind == "spore_bomber" else (132.0 if kind == "mimic" else 94.0))
						_act_cd = 0.75 if kind == "spore_bomber" else (0.85 if kind == "mimic" else 1.25)
						_hop_attacking = true
						_takeoff_at = global_position
						_attack_sound(true)
						_strike_pose = STRIKE_TIME
				elif _act_cd <= EnemyAttackPattern.windup(kind) and dist_to_p < aggro_range and player != null:
					_begin_windup(player, EnemyAttackPattern.windup(kind))
			else:
				if _telegraph_t > 0.0: _interrupt_attack()
				_spr.frame = Pose.STRIKE if velocity.y < 0.0 else Pose.FOLLOW
			if kind == "spore_bomber" and dist_to_p < 42.0 and _fuse_t <= 0.0:
				_start_fuse(EnemyAttackPattern.FUSE_TIME)
		else:
			_anim_t += delta * 6.5
			_spr.frame = int(_anim_t) % 4
			if _telegraph_t > 0.0 and player != null:
				velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)
				if _advance_windup(delta, player):
					_fire_ranged_pattern(_attack_dir, player, _shot_velocities)
			elif dist_to_p < aggro_range and player != null:
				var dir_x2: float = signf(to_p.x)
				if _strike_pose <= 0.0: _spr.flip_h = dir_x2 < 0.0
				var move_spd: float = _get_chase_speed()
				if kind in ["sniper_skeleton", "goblin_bomber"] and dist_to_p < 110.0:
					velocity.x = move_toward(velocity.x, -dir_x2 * move_spd * 0.7, 300.0 * delta)
				else:
					velocity.x = move_toward(velocity.x, dir_x2 * move_spd, 340.0 * delta)
				if is_on_floor() and (is_on_wall() or (kind == "mini_spider_queen" and _act_cd <= 0.2)):
					velocity.y = -245.0
				var blink_user := kind in ["shadow_assassin", "mini_crimson_duke"]
				var attack_range := 220.0 if blink_user else (240.0 if kind == "sniper_skeleton" else 210.0)
				if _act_cd <= 0.0 and dist_to_p < attack_range:
					var destination := player.global_position - Vector2(player.facing * 34, 4)
					if blink_user and dist_to_p > 55.0 and _can_blink_to(destination):
						_blink_pending = true
						_blink_destination = destination
						_begin_windup(player, EnemyAttackPattern.BLINK_TRAVEL + EnemyAttackPattern.BLINK_STRIKE)
						_act_cd = 1.65 if kind == "mini_crimson_duke" else 2.5
					else:
						_begin_windup(player, EnemyAttackPattern.windup(kind))
						_act_cd = _get_attack_cd()
			else:
				velocity.x = float(_patrol_dir) * 34.0
				if is_on_wall(): _patrol_dir = -_patrol_dir
				if _strike_pose <= 0.0: _spr.flip_h = _patrol_dir < 0

	_slide_with_wall_slam()
	if hp <= 0:
		return

	var can_touch := true
	if kind in EnemyAttackPattern.HOPPERS:
		_hop_attacking = _hop_attacking and not is_on_floor()
		can_touch = _hop_attacking
	elif kind == "bat":
		can_touch = _bat_dive > 0.0
	elif kind in ["shadow_assassin", "mini_crimson_duke"]:
		can_touch = _telegraph_t <= 0.0
	var contact_offset := player.global_position - global_position + Vector2(0, -2) if player != null else Vector2.INF
	if can_touch and contact_offset.length() <= hit_radius + 9.0:
		var kb_dir := Vector2(signf(contact_offset.x) if absf(contact_offset.x) > 1.0 else 1.0, -0.75).normalized()
		var crushing := kind in ["lava_golem", "mini_fungal_colossus"] and _strike_pose > 0.0
		player.take_ballistic_damage(contact_dmg, float(contact_dmg) * 0.55, attack_pen, kb_dir * 185.0, _display_name(), self, PlayerSide.Impact.CRUSH if crushing else PlayerSide.Impact.NORMAL)
		if kind in ["slime", "mini_fungal_colossus", "spore_bomber"] and randf() < 0.45:
			GameState.poison_time = maxf(GameState.poison_time, 14.0)
		elif kind in ["skeleton", "mimic", "mini_spider_queen", "shadow_assassin", "mini_crimson_duke", "boss_warden"] and randf() < 0.40:
			GameState.bleeding_time = maxf(GameState.bleeding_time, 14.0)
	var pose := _spr.frame_coords.x
	if _fuse_t > 0.0:
		pose = Pose.CHANNEL if _fuse_t < 0.36 else Pose.PREPARE
	elif _telegraph_t > 0.0:
		if kind == "shadow_assassin" and _blink_pending:
			pose = Pose.CHANNEL
		else:
			pose = Pose.LOCK if _aim_locked else (Pose.COIL if _telegraph_t < _windup_total * 0.72 else Pose.PREPARE)
	elif _bat_windup > 0.0:
		pose = Pose.LOCK if _bat_windup < 0.12 else (Pose.COIL if _bat_windup < 0.22 else Pose.PREPARE)
	elif _bat_dive > 0.0:
		pose = Pose.STRIKE if _bat_dive > 0.16 else Pose.FOLLOW
	elif _strike_pose > 0.0:
		pose = Pose.STRIKE if _strike_pose > 0.14 else (Pose.FOLLOW if _strike_pose > 0.065 else Pose.SETTLE)
	elif _hurt_flash > 0.0:
		pose = Pose.HURT
	elif _lightning_t > 0.0:
		pose = Pose.CHANNEL
	_combat_art(pose)
	queue_redraw()


func _slide_with_wall_slam() -> void:
	var pre_vx: float = velocity.x
	move_and_slide()
	if _knockback_t > 0.0 and _wall_slam_cd <= 0.0 and absf(pre_vx) >= 130.0 and is_on_wall() and hp > 0:
		_wall_slam_cd = 0.42
		_knockback_t = 0.0
		velocity.x = -pre_vx * 0.38
		var slam_dmg: int = clampi(int(round(absf(pre_vx) * 0.065)), 6, 18)
		hp -= slam_dmg
		apply_poise_damage(14.0)
		AudioManager.play_sfx("sfx_crate_smash", -5.5, 0.14)
		PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position + Vector2(signf(pre_vx) * 8.0, -14.0), Vector2(-signf(pre_vx), 0.0), 7)
		CombatReadout.pop(self, &"", slam_dmg)
		if hp <= 0:
			if kind == "spore_bomber" and _fuse_t <= 0.0:
				_rupturing = true
				remove_from_group("enemy")
				velocity = Vector2.ZERO
				collision_layer = 0
				collision_mask = 0
				_interrupt_attack()
				_start_fuse(EnemyAttackPattern.RUPTURE_TIME)
			else:
				_die()


func _attack_sound(release: bool) -> void:
	var pair: Array = ATTACK_SOUNDS.get(kind, [])
	if pair.is_empty(): return
	var gain := -5.0 if release else -10.0
	if is_boss(): gain += 2.5
	AudioManager.play_sfx_at(pair[1 if release else 0], global_position, gain, 0.045)


func _begin_windup(player: PlayerSide, duration: float) -> void:
	_attack_sound(false)
	_telegraph_t = duration
	_windup_total = duration
	_aim_locked = false
	_spore_drift = EnemyAttackPattern.spore_offsets() if kind == "mini_fungal_colossus" else PackedFloat32Array()
	if kind == "crimson_warlock": _heal_target = _find_wounded_ally()
	_track_attack(player)


func _track_attack(player: PlayerSide) -> void:
	var muzzle := global_position + EnemyAttackPattern.origin(kind)
	var target := player.global_position + Vector2(0, -16)
	var aim := muzzle.direction_to(target)
	if kind in ["shadow_assassin", "abyss_shieldbearer", "crimson_warlock"]:
		var from_hand := (global_position + muzzle_offset(aim)).direction_to(target)
		if from_hand.dot(aim) > 0.0 and signf(from_hand.x) == signf(aim.x): aim = from_hand
	if aim.is_zero_approx(): aim = Vector2.LEFT if _spr.flip_h else Vector2.RIGHT
	_attack_dir = aim
	if absf(aim.x) > 0.05: _spr.flip_h = aim.x < 0.0
	_shot_velocities = EnemyAttackPattern.velocities(kind, boss_phase, aim, _spore_drift)


func muzzle_offset(velocity_hint: Vector2) -> Vector2:
	var tip := EnemyAttackPattern.origin(kind, velocity_hint)
	if kind in ["shadow_assassin", "abyss_shieldbearer", "crimson_warlock"]:
		var shoulder := Vector2(0, tip.y)
		if not EnemyAttackPattern.clear_segment(tile_world, global_position + shoulder, global_position + tip):
			return shoulder
	return tip


func _advance_windup(delta: float, player: PlayerSide) -> bool:
	_telegraph_t = maxf(0.0, _telegraph_t - delta)
	if kind == "crimson_warlock": _heal_target = _find_wounded_ally()
	if _blink_pending and _telegraph_t <= EnemyAttackPattern.BLINK_STRIKE:
		if not _can_blink_to(_blink_destination):
			_interrupt_attack()
			return false
		EnemyAttackCue.blink_echo(_spr)
		global_position = _blink_destination
		velocity = Vector2.ZERO
		_blink_pending = false
	if not _aim_locked:
		_track_attack(player)
		_aim_locked = _telegraph_t <= minf(0.24, _windup_total * 0.42)
	return _telegraph_t == 0.0


func _can_blink_to(at: Vector2) -> bool:
	if tile_world == null: return true
	var first := tile_world.world_to_tile(at + Vector2(-_body_size.x * 0.5 + 1, -_body_size.y + 1))
	var last := tile_world.world_to_tile(at + Vector2(_body_size.x * 0.5 - 1, -1))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if tile_world.is_solid(x, y): return false
	return true


func _interrupt_attack() -> void:
	_telegraph_t = 0.0
	_aim_locked = false
	_blink_pending = false
	_bat_windup = 0.0
	_bat_dive = 0.0
	_hop_attacking = false
	_strike_pose = 0.0
	_lightning_t = 0.0
	_heal_target = null
	_shot_velocities.clear()
	if _cue != null: _cue.refresh(self)


func _combat_art(pose: int) -> void:
	_spr.frame_coords = Vector2i(pose, clampi(boss_phase - 1, 0, _spr.vframes - 1))
	_spr.rotation = 0.0
	_spr.scale = _rest_scale
	_spr.position = Vector2(0, _rest_y)
	if pose != Pose.HURT:
		if pose in [Pose.PREPARE, Pose.COIL, Pose.LOCK] or (pose == Pose.CHANNEL and _blink_pending):
			_animate_attack_weight(false)
		elif pose in [Pose.STRIKE, Pose.FOLLOW, Pose.SETTLE]:
			_animate_attack_weight(true)
		_cue.refresh(self)
		return
	var push := signf(_last_hit_vel.x)
	var lean := 0.12
	if pinned_t > 0.0:
		push = float(_pin_side)
		lean = 0.22
	elif airborne_t > 0.0:
		if is_zero_approx(push):
			push = 1.0 if _spr.flip_h else -1.0
		lean = 0.52 if velocity.y < -40.0 else (0.32 if velocity.y < 40.0 else 0.16)
	elif vulnerable_t > 0.0:
		lean = 0.12 if is_boss() else 0.24
		_spr.scale = _rest_scale * Vector2(1.04, 0.88)
		_spr.position.y = roundf(_rest_y * 0.88)
	_spr.rotation = lean * push
	_cue.refresh(self)


func _animate_attack_weight(release: bool) -> void:
	var weight := 0.0
	if release:
		var remaining := _bat_dive / 0.38 if _bat_dive > 0.0 else _strike_pose / STRIKE_TIME
		weight = smoothstep(0.0, 0.68, remaining)
	elif _bat_windup > 0.0:
		weight = 1.0 - _bat_windup / EnemyAttackPattern.BAT_WINDUP
	elif _telegraph_t > 0.0:
		weight = 1.0 - _telegraph_t / _windup_total
	else:
		return
	if not release:
		weight = lerpf(0.23,1.0,smoothstep(0.0,0.76,weight))
	var target: Vector3 = ATTACK_POSES.get(kind, ATTACK_POSES.skeleton)[1 if release else 0]
	var side := -1.0 if _spr.flip_h else 1.0
	var height := lerpf(1.0,target.z,weight)
	_spr.scale = _rest_scale * Vector2(1.0 + (1.0-height)*0.55, height)
	_spr.rotation = target.y * weight * side
	_spr.position = Vector2(roundf(target.x*weight)*side,roundf(_rest_y*height))


func _fly_bat(delta: float, to_player: Vector2, distance: float, aggro: float) -> void:
	_anim_t += delta * 9.0
	_spr.frame = int(_anim_t) % 4
	if _bat_windup > 0.0:
		_bat_windup = maxf(0.0, _bat_windup - delta)
		velocity = velocity.move_toward(Vector2.ZERO, 410.0 * delta)
		if _bat_windup == 0.0:
			_bat_dive = 0.38
			_attack_sound(true)
	elif _bat_dive > 0.0:
		_bat_dive = maxf(0.0, _bat_dive - delta)
		velocity = _bat_heading * 155.0
	else:
		var desired := Vector2(cos(_anim_t * 0.25) * 32.0, sin(_anim_t * 0.5) * 20.0)
		if distance < aggro:
			_spr.flip_h = to_player.x < 0
			desired = (to_player + Vector2(0, -28)).normalized() * 90.0
			if distance < 85.0 and _act_cd <= 0.0:
				_bat_heading = to_player.normalized()
				_bat_windup = EnemyAttackPattern.BAT_WINDUP
				_attack_sound(false)
				_act_cd = 1.45
		velocity = velocity.move_toward(desired, 240.0 * delta)


func _get_chase_speed() -> float:
	match kind:
		"boss_warden": return 108.0 if boss_phase == 3 else (92.0 if boss_phase == 2 else 74.0)
		"mini_crimson_duke": return 118.0 if boss_phase == 2 else 96.0
		"mini_spider_queen": return 112.0 if boss_phase == 2 else 88.0
		"shadow_assassin": return 105.0
		"abyss_shieldbearer", "lava_golem": return 46.0
		_: return 64.0


func _get_attack_cd() -> float:
	match kind:
		"boss_warden": return 1.15 if boss_phase == 3 else (1.45 if boss_phase == 2 else 1.85)
		"mini_crimson_duke": return 1.25 if boss_phase == 2 else 1.65
		"mini_spider_queen": return 1.10 if boss_phase == 2 else 1.55
		"mini_fungal_colossus": return 1.55
		"sniper_skeleton": return 2.8
		"goblin_bomber": return 2.4
		"lava_golem": return 2.2
		_: return 2.1


func _check_boss_phase_transitions(delta: float, player: PlayerSide) -> void:
	var hp_ratio: float = float(hp) / maxf(1.0, float(max_hp))
	if kind == "mini_spider_queen" and boss_phase == 1 and hp_ratio <= SECOND_PHASE_HP:
		_interrupt_attack()
		boss_phase = 2
		boss_event.emit(kind, "phase2")
		Fx.camera_shake(get_tree(), 4.5, 0.2)
	elif kind == "mini_fungal_colossus" and boss_phase == 1 and hp_ratio <= SECOND_PHASE_HP:
		_interrupt_attack()
		boss_phase = 2
		boss_event.emit(kind, "phase2")
		_shell_heal_t = 7.0
		_shell_heal_remainder = 0.0
		Fx.camera_shake(get_tree(), 5.0, 0.2)
		CombatReadout.objective(self, &"core")
		for ox in [-52.0, 52.0]:
			var core := ShootableProp.spawn_boss_node(get_parent(), global_position + Vector2(ox, -6), "fungal_core", self, 3)
			_active_boss_nodes.append(core)
	elif kind == "mini_crimson_duke" and boss_phase == 1 and hp_ratio <= SECOND_PHASE_HP:
		_interrupt_attack()
		boss_phase = 2
		boss_event.emit(kind, "phase2")
		Fx.camera_shake(get_tree(), 5.0, 0.22)
	elif kind == "boss_warden":
		if boss_phase == 1 and hp_ratio <= WARDEN_SECOND_HP:
			_interrupt_attack()
			boss_phase = 2
			boss_event.emit(kind, "phase2")
			AudioManager.play_sfx_at("sfx_boss_roar", global_position, -1.5, 0.05)
			Fx.play_vfx(get_parent(), "fire-ring", global_position + Vector2(0, -24), 0.55)
			Fx.camera_shake(get_tree(), 5.5, 0.25)
			CombatReadout.objective(self, &"totem")
			for ox2 in [-64.0, 64.0]:
				var tot := ShootableProp.spawn_boss_node(get_parent(), global_position + Vector2(ox2, 0), "shadow_totem", self, 4)
				_active_boss_nodes.append(tot)
		elif boss_phase == 2 and hp_ratio <= WARDEN_THIRD_HP:
			_interrupt_attack()
			boss_phase = 3
			boss_event.emit(kind, "phase3")
			AudioManager.play_sfx_at("sfx_boss_roar", global_position, -0.5, 0.05)
			Fx.camera_shake(get_tree(), 6.5, 0.30)
		# Phase 3 Warning Lightning Strike!
		if boss_phase == 3 and player != null:
			if _lightning_t > 0.0:
				_lightning_t -= delta
				if _lightning_t <= 0.0:
					EnemyAttackCue.impact(get_parent(), _lightning_target, true)
					AudioManager.play_sfx_at("sfx_storm_strike", _lightning_target, -3.5, 0.05)
					if player.global_position.distance_to(_lightning_target) < EnemyAttackPattern.LIGHTNING_RADIUS:
						player.take_ballistic_damage(32, 16.0, 5, Vector2(0, -180), "深渊落雷", null, PlayerSide.Impact.NORMAL, Vector2.UP, WeaponVfx.Strike.STORM)
			elif randf() < delta * 0.42:
				_lightning_target = player.global_position
				_lightning_t = EnemyAttackPattern.LIGHTNING_TIME
				AudioManager.play_sfx_at("sfx_storm_warning", _lightning_target, -4, 0.02)
				queue_redraw()


func _fire_ranged_pattern(pdir: Vector2, _player: PlayerSide, planned := PackedVector2Array()) -> void:
	_strike_pose = STRIKE_TIME
	var velocities := planned
	if velocities.is_empty():
		var drift := EnemyAttackPattern.spore_offsets() if kind == "mini_fungal_colossus" else PackedFloat32Array()
		velocities = EnemyAttackPattern.velocities(kind, boss_phase, pdir, drift)
	_attack_sound(true)
	if kind == "lava_golem": Fx.camera_shake(get_tree(), 4.0, 0.15)
	for shot_velocity in velocities:
		var at := global_position + muzzle_offset(shot_velocity)
		match kind:
			"goblin_bomber":
				var bomb := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 18, 160.0, Color("#ff8a65"), false, 0, 0, false, 2, 10.0, 0.0, EnemyAttackPattern.gravity_scale(kind), 36.0)
				bomb.flight = Projectile.Flight.BOMB
			"cave_spider", "mini_spider_queen":
				var queen := kind == "mini_spider_queen"
				var web := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 16 if queen else 10, 110.0 if queen else 60.0, Color("#cfa8f5"), false, 0, 0, false, 3 if queen else 1, 10.0 if queen else 4.0, 0.0)
				web.strike = WeaponVfx.Strike.WEB
				web.flight = Projectile.Flight.WEB
				web.is_web_slow = true
			"sniper_skeleton":
				var bolt := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 26, 175.0, Color("#ff5c6c"), false, 0, 0, false, 4, 16.0, 0.0)
				bolt.flight = Projectile.Flight.BOLT
			"lava_golem":
				var cinder := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 28, 220.0, Color("#ff7043"), false, 0, 0, true, 4, 18.0, 0.0)
				cinder.strike = WeaponVfx.Strike.HEW
				cinder.flight = Projectile.Flight.CINDER
			"mini_fungal_colossus":
				var spore := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 22, 140.0, Color("#6ee08a"), false, 0, 0, false, 3, 12.0, 0.0, EnemyAttackPattern.gravity_scale(kind))
				spore.strike = WeaponVfx.Strike.SPORE
				spore.flight = Projectile.Flight.SPORE
			"crimson_warlock":
				var orb := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 22, 110.0, Color("#ff5c6c"), false, 0, 0, false, 4, 12.0, 0.0)
				orb.flight = Projectile.Flight.SPELL
				orb.is_homing = true
				orb.strike = WeaponVfx.Strike.HEX
				_heal_nearby_ally()
			"mini_crimson_duke":
				var crescent := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 26, 170.0, Color("#ff5c6c"), false, 0, 0, true, 5, 16.0, 0.0)
				crescent.strike = WeaponVfx.Strike.ROSE
			"boss_warden":
				var blade := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 28, 175.0, Color("#f5cb8e"), false, 0, 0, true, 5, 16.0, 0.0)
				blade.strike = WeaponVfx.Strike.RUNE
				blade.flight = Projectile.Flight.RUNE
			_:
				var shot := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 16, 150.0, Color("#ded5d8"), false, 0, 0, false, 3, 10.0, 0.0)
				match kind:
					"skeleton": shot.flight = Projectile.Flight.BONE
					"shadow_assassin":
						shot.flight = Projectile.Flight.KNIFE
						shot.strike = WeaponVfx.Strike.SHADOW_KNIFE
					"abyss_shieldbearer":
						shot.flight = Projectile.Flight.RIVET
						shot.strike = WeaponVfx.Strike.RIVET


func _find_wounded_ally() -> CaveEnemy:
	if is_instance_valid(_heal_target) and _can_mend(_heal_target): return _heal_target
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var ally := node as CaveEnemy
		if ally != null and _can_mend(ally): return ally
	return null


func _can_mend(ally: CaveEnemy) -> bool:
	return ally != self and ally.tile_world == tile_world and ally.hp > 0 and ally.hp < ally.max_hp \
		and not ally.is_queued_for_deletion() and global_position.distance_to(ally.global_position) < EnemyAttackPattern.HEAL_REACH


func _heal_nearby_ally() -> void:
	var ally := _find_wounded_ally()
	_heal_target = null
	if ally == null: return
	var amount := mini(28, ally.max_hp - ally.hp)
	ally.hp += amount
	WeaponVfx.play_motion(ally.get_parent(), ally.global_position + Vector2(0, ally._rest_y), Vector2.RIGHT,
		WeaponVfx.MEND_ART, 44.0, 0.38, WeaponVfx.STRIKE_CONTACTS)
	CombatReadout.pop(ally, &"heal", amount, CombatMarks.MINT)


func _start_fuse(duration: float) -> void:
	_fuse_t = duration
	AudioManager.play_sfx_at("sfx_spore_fuse", global_position, -6.0, 0.04)


func _trigger_spore_self_destruct() -> void:
	hp = 0
	EnemyAttackCue.impact(get_parent(), global_position, false)
	AudioManager.play_sfx_at("sfx_spore_burst", global_position, -3.5, 0.05)
	Fx.camera_shake(get_tree(), 4.2, 0.14)
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Node2D).global_position.distance_to(global_position) <= EnemyAttackPattern.FUSE_RADIUS:
			p.call("take_ballistic_damage", contact_dmg, 16.0, 3, Vector2(0, -160), "自爆孢子虫", null, PlayerSide.Impact.NORMAL, (p as Node2D).global_position.direction_to(global_position))
			GameState.poison_time = maxf(GameState.poison_time, 15.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and is_instance_valid(e) and (e as Node2D).global_position.distance_to(global_position) <= 58.0:
			if e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", 42, 18.0, 3, Vector2(0, -120), false, false)
	_die(true)


func _draw() -> void:
	if dormant_mimic or _rupturing:
		return
	var bw: float = 34.0 if is_boss() else 18.0
	var y_off := combat_bar_height()
	if hp < max_hp or is_boss():
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 1.0, bw + 2.0, 4.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off, bw * ratio, 2.0), Color("#ba2d42"))
	if poise < max_poise or vulnerable_t > 0.0 or is_boss():
		var pratio: float = 1.0 if vulnerable_t > 0.0 else clampf(poise / maxf(1.0, max_poise), 0.0, 1.0)
		var pcol: Color = Color("#ff5c6c") if (vulnerable_t > 0.0 and int(Time.get_ticks_msec() / 90) % 2 == 0) else Color("#dba948")
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off + 3.0, bw + 2.0, 3.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off + 3.5, bw * pratio, 1.5), pcol)
	if armor_class > 0 and armor_dur > 0.0 and (armor_dur < max_armor_dur or hp < max_hp or is_boss()):
		var aratio: float = clampf(armor_dur / maxf(1.0, max_armor_dur), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 5.0, bw + 2.0, 3.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off - 4.0, bw * aratio, 1.5), Color("#49a6bf"))


func combat_bar_height() -> float:
	return _spr.position.y - _spr.get_rect().size.y * _spr.scale.y * 0.5 - 4.0


## Insertion order determines the two most actionable marks over this target.
func combat_conditions() -> Dictionary:
	var active := {}
	if vulnerable_t > 0: active[&"opening"] = vulnerable_t
	if pinned_t > 0: active[&"pin"] = pinned_t
	if airborne_t > 0: active[&"airborne"] = airborne_t
	if powder_t > 0: active[&"powder"] = powder_t
	if marked_t > 0: active[&"hunt"] = marked_t
	if _stun_t > 0 and vulnerable_t <= 0: active[&"stun"] = _stun_t
	if bleed_stacks > 0 and bleed_t > 0: active[&"bleed"] = bleed_t
	if burn_t > 0: active[&"burn"] = burn_t
	if toxin_t > 0: active[&"poison"] = toxin_t
	return active


func _display_name() -> String:
	match kind:
		"bat": return "血翼夜蝠"
		"slime": return "幽光孢子史莱姆"
		"goblin_bomber": return "矿坑哥布林投弹手"
		"cave_spider": return "织网洞蛛"
		"skeleton": return "地牢骨戟卫士"
		"mimic": return "诅咒宝箱怪"
		"spore_bomber": return "自爆孢子虫"
		"sniper_skeleton": return "暗月狙击弩手"
		"shadow_assassin": return "血族暗影刺客"
		"abyss_shieldbearer": return "深渊重甲盾卫"
		"crimson_warlock": return "猩红唤魔师"
		"lava_golem": return "黑曜石熔岩傀儡"
		"mini_spider_queen": return "织影蛛后"
		"mini_fungal_colossus": return "腐菌巨像"
		"mini_crimson_duke": return "猩红大公爵"
		"boss_warden": return "深渊守坛骑士"
	return "深渊怪物"


func take_damage(dmg: int, knock_vec: Vector2, trigger_lifesteal: bool = true) -> void:
	take_ballistic_hit(dmg, float(dmg) * 0.5, 2, knock_vec, false, trigger_lifesteal)


func is_hit_from_behind(attacker_x: float) -> bool:
	if pinned_t > 0.0:
		return true
	var enemy_facing: float = -1.0 if _spr.flip_h else 1.0
	return signf(attacker_x - global_position.x) == -enemy_facing


func apply_launch_airborne(dur: float = 0.72, up_vel: float = -225.0) -> bool:
	if hp <= 0 or mob_weight >= 2 or is_boss():
		return false
	airborne_t = maxf(airborne_t, dur)
	_interrupt_attack()
	velocity.y = minf(velocity.y, up_vel)
	return true


func try_apply_wall_pin(push_dir_x: float, dur: float = 1.55) -> bool:
	if hp <= 0 or is_boss():
		return false
	var dir_s: int = 1 if push_dir_x >= 0.0 else -1
	var wall_near: bool = is_on_wall()
	if not wall_near and tile_world != null:
		var tc: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, -14))
		for step in [1, 2]:
			if tile_world.is_solid(tc.x + dir_s * step, tc.y):
				wall_near = true
				global_position.x = float((tc.x + dir_s * step) * 16 - dir_s * 10)
				break
	if wall_near:
		_pin_side = dir_s
		pinned_t = maxf(pinned_t, dur)
		_interrupt_attack()
		velocity = Vector2.ZERO
		AudioManager.play_sfx("sfx_parry", -4.0, 0.08)
		Fx.play_vfx(get_parent(), "hit-spark", global_position + Vector2(dir_s * 8, -16), 0.45)
		return true
	return false


func add_bleed_stacks(amount: int) -> bool:
	if hp <= 0 or amount <= 0:
		return false
	bleed_stacks = mini(5, bleed_stacks + amount)
	bleed_t = 6.5
	if bleed_stacks >= 5:
		bleed_stacks = 0
		bleed_t = 0.0
		var burst: int = clampi(int(round(float(max_hp) * 0.14)), 18, 95 if is_boss() else 140)
		hp -= burst
		AudioManager.play_sfx("sfx_devour", -2.5, 0.08)
		Fx.play_vfx(get_parent(), "bleeding", global_position + Vector2(0, -18), 0.65)
		CombatReadout.pop(self, &"hemorrhage", burst, CombatMarks.ROSE)
		if hp <= 0:
			_die()
		return true
	return false


func apply_powder_coat(dur: float = 5.5, blast_bonus := 0) -> void:
	if hp <= 0:
		return
	var was_dry: bool = (powder_t <= 0.0)
	_powder_bonus = maxi(blast_bonus, 0 if was_dry else _powder_bonus)
	powder_t = maxf(powder_t, dur)


func apply_hunter_mark(dur: float = 6.0) -> void:
	if hp <= 0:
		return
	marked_t = maxf(marked_t, dur)


func apply_poise_damage(p_dmg: float, kb_vec: Vector2 = Vector2.ZERO) -> bool:
	if hp <= 0 or vulnerable_t > 0.0 or p_dmg <= 0.0:
		return false
	_poise_regen_delay = 3.2
	poise = maxf(0.0, poise - p_dmg)
	if poise <= 0.0:
		vulnerable_t = 1.85 if is_boss() else (1.65 if mob_weight >= 2 else 1.45)
		_interrupt_attack()
		if kb_vec != Vector2.ZERO:
			velocity = kb_vec * 0.45
		return true
	return false


func take_ballistic_hit(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2, is_crit: bool = false, trigger_lifesteal: bool = true) -> void:
	take_combat_hit(raw_dmg, armor_dmg, pen_level, knock_vec, is_crit, trigger_lifesteal, 18.0, false, 2.4)


func take_combat_hit(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2,
		is_crit: bool = false, trigger_lifesteal: bool = true, poise_dmg: float = 18.0,
		from_melee: bool = false, shake_base: float = 2.6, gear: ItemInstance = null, spent_round := {}, strike := WeaponVfx.Strike.PLAIN) -> Dictionary:
	if hp <= 0:
		return {"outcome": "dead", "killed": false, "executed": false}
	dormant_mimic = false
	alert_timer = 8.0

	# 破绽与跨武器状态引爆联动！
	var is_execution: bool = false
	var eff_pen: int = pen_level
	var dmg_in: float = float(raw_dmg)
	var crit_in: bool = is_crit
	if gear == null and from_melee and trigger_lifesteal: gear = GameState.equip_slots.primary
	var eff_poise: float = poise_dmg
	if gear != null: eff_poise *= 1 + (gear.bonus("poise") + (20 if gear.bonus("breaker") > 0 else 0)) * 0.01

	# 1. 【猎手标记】近战引爆：+30% 伤害、+40% 削韧
	if from_melee and marked_t > 0.0:
		marked_t = 0.0
		dmg_in *= 1.30
		eff_poise *= 1.40

	# 2. 【钉墙定身】近战引爆：必定背刺暴击 ×1.55
	if from_melee and pinned_t > 0.0:
		crit_in = true
		dmg_in *= 1.55

	# 3. 【浮空连射】远程引爆：空中追射 +50% 伤害并延续滞空！
	if not from_melee and airborne_t > 0.0:
		dmg_in *= 1.50
		airborne_t = minf(0.85, airborne_t + 0.22)
		velocity.y = minf(velocity.y, -95.0)

	# 4. 【破绽】近战自动处决 / 远程弱点必暴
	if vulnerable_t > 0.0:
		crit_in = true
		if from_melee:
			is_execution = true
			dmg_in *= 1.75
			eff_pen += 2
			vulnerable_t = 0.0
			poise = max_poise
		else:
			dmg_in *= 1.35
			eff_pen += 1

	# 5. 【火药附着】近战引爆：范围黑火药爆轰！
	var detonate_powder: bool = (from_melee and powder_t > 0.0)
	var blast_bonus := maxi(_powder_bonus,gear.bonus("powder") if gear != null else 0)
	var blast_scale := 1.0 + blast_bonus * 0.01
	if detonate_powder:
		_powder_bonus = 0
		powder_t = 0.0
		dmg_in *= 1.45
		eff_poise += 28.0

	var res: Dictionary = ItemDB.compute_ballistic_damage(dmg_in, armor_dmg, eff_pen, armor_class, armor_dur, max_armor_dur)
	var final_dmg: int = int(res["flesh_dmg"])
	var out_str: String = str(res["outcome"])

	# Abyss Shieldbearer frontal 80% block (unless stunned, vulnerable, or hit from behind!)
	var front_shielded: bool = false
	if kind == "abyss_shieldbearer" and _stun_t <= 0.0 and vulnerable_t <= 0.0 and not is_execution and armor_dur > 0.0:
		var facing_dir: float = -1.0 if _spr.flip_h else 1.0
		if signf(knock_vec.x) != facing_dir and absf(knock_vec.x) > 5.0:
			final_dmg = maxi(1, int(round(float(final_dmg) * 0.20)))
			out_str = "block"
			front_shielded = true
	# Boss protective mechanics (Fungal Shell 70% DR / Warden Shadow Totems 50% DR)
	if _shell_heal_t > 0.0:
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.30)))
	elif kind == "boss_warden" and not _active_boss_nodes.is_empty():
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.50)))
	# Stunned enemies take 1.35x bonus damage!
	if _stun_t > 0.0 and not is_execution:
		final_dmg = int(round(float(final_dmg) * 1.35))

	var armor_broken: bool = false
	if armor_dur > 0.0:
		armor_dur = maxf(0.0, armor_dur - float(res["armor_wear"]))
		if armor_dur <= 0.0:
			armor_broken = true
			_stun_t = maxf(_stun_t, 0.85)
			_interrupt_attack()
			poise = 0.0

	# 韧性削减与体型硬直判定（被护甲完全弹开时韧性削减减半）
	var poise_broken: bool = false
	if not is_execution:
		var p_mult: float = 0.35 if front_shielded else (0.50 if out_str == "block" else (1.35 if armor_broken else 1.0))
		poise_broken = apply_poise_damage(eff_poise * p_mult, knock_vec)
		if not poise_broken and out_str != "block":
			# 轻型怪任意命中都会产生小硬直并打断起手（自爆虫引线已点燃时除外）
			if mob_weight == 0 and not (kind == "spore_bomber" and _fuse_t > 0.0):
				_flinch_t = maxf(_flinch_t, 0.15)
				_interrupt_attack()
			elif mob_weight == 1 and poise_dmg >= 34.0 and _telegraph_t <= 0.0:
				_flinch_t = maxf(_flinch_t, 0.12)

	hp -= maxi(1, final_dmg)
	_hurt_flash = 0.055
	_hit_recoil = signf(knock_vec.x) * (3.0 if strike != WeaponVfx.Strike.PLAIN else 1.0)
	var kb_scale: float = 0.16 if mob_weight == 3 else (0.24 if mob_weight == 2 else (0.58 if mob_weight == 1 else 0.95))
	if out_str == "block":
		kb_scale *= 0.35
	elif is_execution or hp <= 0:
		kb_scale *= 1.35
	var applied_kb: Vector2 = knock_vec * kb_scale
	_last_hit_vel = knock_vec
	if absf(applied_kb.x) >= 95.0:
		_knockback_t = 0.28
	if hp > 0:
		_combat_art(6)
	if _hitstop_t > 0.0:
		_pending_kb_vel = applied_kb
		_has_pending_kb = true
	else:
		velocity = applied_kb

	if hp > 0 and gear != null and trigger_lifesteal:
		toxin_t = maxf(toxin_t,gear.bonus("poison"))
	var will_die: bool = (hp <= 0)
	var hit_dir: Vector2 = knock_vec.normalized() if knock_vec.length_squared() > 0.01 else Vector2.RIGHT
	if out_str == "block" or front_shielded:
		PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, global_position + Vector2(0, -16), -hit_dir, 6)
	else:
		PhysicsFx.spawn_hit_gore(get_parent(), tile_world, global_position + Vector2(0, -16), hit_dir, kind, 8 if will_die else 5)
	if armor_broken:
		CombatReadout.trigger_trait(self,gear,"breaker")
		PhysicsFx.spawn_armor_shards(get_parent(), tile_world, global_position + Vector2(0, -18), 9)
	var contact := global_position + Vector2(0, -16)
	if strike != WeaponVfx.Strike.PLAIN: contact -= hit_dir * minf(7.0, hit_radius * 0.35)
	CombatFeedback.emit_hit_result(get_parent(), get_tree(), contact, hit_dir,
		out_str, final_dmg, crit_in, is_execution, armor_broken, poise_broken, will_die, shake_base, self, strike, from_melee and poise_dmg >= 38.0)

	if detonate_powder and get_parent() != null:
		CombatReadout.trigger_trait(self,gear,"powder")
		AudioManager.play_sfx("sfx_explosion", -3.5, 0.08)
		Fx.play_vfx(get_parent(), "explosion", global_position + Vector2(0, -16), 0.52)
		PhysicsFx.apply_blast_impulse(get_parent(), global_position + Vector2(0, -14), 68.0 * blast_scale, 230.0)
		PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, global_position + Vector2(0, -16), Vector2.UP, 8, Color("#ff944d"))
		CombatReadout.pop(self, &"blast")
		var splash_d: int = maxi(12, int(round(float(final_dmg) * 0.65)))
		for ne in get_tree().get_nodes_in_group("enemy"):
			if ne != self and is_instance_valid(ne) and (ne as Node2D).global_position.distance_to(global_position) <= 52.0 * blast_scale:
				if blast_bonus > 0 and ne is CaveEnemy:
					ne.burn_t = maxf(ne.burn_t,5 if blast_bonus >= 75 else 3)
					ne.apply_powder_coat(4.0)
				if ne.has_method("take_combat_hit"):
					ne.call("take_combat_hit", splash_d, 16.0, maxi(3, eff_pen),
						((ne as Node2D).global_position - global_position).normalized() * 160.0, false, false, 24.0, false, 3.0)

	if trigger_lifesteal:
		var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pnodes.is_empty():
			var player := pnodes[0] as PlayerSide
			player.on_dealt_damage_to_enemy(final_dmg)
			if gear != null:
				if is_execution and gear.bonus("feast") > 0:
					CombatReadout.trigger_trait(player,gear,"feast")
					player.heal(ceili(GameState.get_max_hp() * gear.bonus("feast") * 0.01),true)
					GameState.stamina = minf(GameState.get_max_stamina(), GameState.stamina + 30.0)
				if crit_in and gear.bonus("moon") > 0 and randf() < gear.bonus("moon") * 0.01:
					player.release_moon_echo(gear,spent_round,global_position,hit_dir,final_dmg)
				if hp > 0 and gear.bonus("bleed") > 0:
					add_bleed_stacks(1)
					if hp <= 0: return {"outcome":out_str,"killed":true,"executed":is_execution}

	if will_die:
		if kind == "spore_bomber" and _fuse_t <= 0.0:
			# An unlit sac still bursts on death. Hold the ruptured shell at the marked blast centre.
			_rupturing = true
			remove_from_group("enemy")
			velocity = Vector2.ZERO
			collision_layer = 0
			collision_mask = 0
			_observer = get_tree().get_first_node_in_group("player") as PlayerSide
			_interrupt_attack()
			_start_fuse(EnemyAttackPattern.RUPTURE_TIME)
			_combat_art(Pose.CHANNEL)
		else:
			_die()
	return {"outcome": out_str, "killed": will_die, "executed": is_execution}


func _die(dispersed := false) -> void:
	if is_queued_for_deletion(): return
	for nd in _active_boss_nodes:
		if is_instance_valid(nd): nd.queue_free()
	_active_boss_nodes.clear()
	var is_big: bool = is_boss()
	if not dispersed:
		var die_sfx := "sfx_boss_die" if is_big else ("sfx_mob_slime" if kind == "slime" else ("sfx_crate_smash" if kind in ["skeleton", "sniper_skeleton", "lava_golem", "abyss_shieldbearer"] else "sfx_mob_die"))
		AudioManager.play_sfx_at(die_sfx, global_position, -2.5 if is_big else -4.5, 0.10)
		Fx.play_vfx(get_parent(), "dark-explosion" if is_big else "poof", global_position + Vector2(0, -16), 0.52 if is_big else 0.42)
		_spawn_death_ragdoll_fx()
	GameState.discover_mob(kind)
	GameState.record_quest_progress("kill_mobs", 1)
	if is_big:
		boss_event.emit(kind, "death")
		GameState.record_quest_progress("kill_boss", 1)
	# Slime splits into 2 mini-slimes on death!
	if kind == "slime" and not is_split_child and randf() < 0.45 and get_parent() != null:
		for ox in [-10.0, 10.0]:
			var child := CaveEnemy.new()
			child.tile_world = tile_world
			child.kind = "slime"
			child.depth_tier = depth_tier
			child.is_split_child = true
			child.position = global_position + Vector2(ox, -4.0)
			get_parent().add_child(child)
	if kind in ["bat", "slime", "goblin_bomber", "cave_spider"]:
		_spawn_loot()
	killed.emit(kind, global_position)
	queue_free()


func _spawn_loot() -> void:
	var parent: Node = get_parent()
	if parent == null: return
	if kind == "bat":
		WorldDrop.spawn(parent, tile_world, global_position, "ore_copper", 1)
		if randf() < 0.35: WorldDrop.spawn(parent, tile_world, global_position, "ammo_lead", 8)
	elif kind == "slime":
		WorldDrop.spawn(parent, tile_world, global_position, "item_torch", 4)
		if randf() < 0.45: WorldDrop.spawn(parent, tile_world, global_position, "gift_silk_amber", 1)
	elif kind == "goblin_bomber":
		WorldDrop.spawn(parent, tile_world, global_position, "item_bomb", 1)
	elif kind == "cave_spider":
		WorldDrop.spawn(parent, tile_world, global_position, "gift_silk_amber", 1)


func _spawn_death_ragdoll_fx() -> void:
	var parent: Node = get_parent()
	if parent == null or _spr == null or _spr.texture == null or DisplayServer.get_name().contains("headless"):
		return
	var fw: float = float(_spr.texture.get_width()) / float(maxi(1, _spr.hframes))
	var fh: float = float(_spr.texture.get_height()) / float(maxi(1, _spr.vframes))
	var row_idx: int = clampi(boss_phase - 1, 0, _spr.vframes - 1)
	var region := Rect2(6.0 * fw, float(row_idx) * fh, fw, fh)
	PhysicsFx.spawn_corpse_ragdoll(parent, tile_world, _spr.texture, region,
		global_position + Vector2(0, -fh * 0.45 * _spr.scale.y), _last_hit_vel, _spr.scale, _spr.flip_h, is_boss())
