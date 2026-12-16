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
const ARENA_STRIKE_TIME := 0.20
const FINAL_FORM := preload("res://scripts/combat/arena_final_form.gd")
const ROOTED_FORM := preload("res://scripts/combat/fungal_rooted_form.gd")
const REGALIA := preload("res://scripts/combat/boss_regalia.gd")
const FORM_MORPH := preload("res://scripts/combat/arena_form_morph.gd")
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
const ARENA_OPENERS := {
	"mini_spider_queen": 0.42, "mini_fungal_colossus": 0.51,
	"mini_crimson_duke": 0.39, "boss_warden": 0.46,
}
# Ground chase speed, engagement range and starting pace during a close exchange.
const ARENA_PRESSURE := {
	"mini_spider_queen": Vector3(134, 322, 0.88),
	"mini_fungal_colossus": Vector3(108, 324, 0.64),
	"mini_crimson_duke": Vector3(143, 334, 0.93),
	"boss_warden": Vector3(119, 336, 0.81),
}
const ARENA_POSES := {
	"mini_spider_queen": [Vector3(-8, -0.10, 0.73), Vector3(9, 0.17, 1.10)],
	"mini_fungal_colossus": [Vector3(0, 0.02, 0.70), Vector3(0, -0.05, 1.16)],
	"mini_crimson_duke": [Vector3(-10, -0.23, 0.91), Vector3(12, 0.27, 0.97)],
	"boss_warden": [Vector3(-5, -0.16, 1.12), Vector3(8, 0.17, 0.87)],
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
const CONTACT_CENTER := Vector2(0, 2)
const CONTACT_PADDING := 9.0
var hit_radius: float = 14.0
var alert_timer: float = 0.0
var dormant_mimic: bool = false
var boss_phase: int = 1
var is_split_child: bool = false
var _boss_intro_done: bool = false
var arena_recovery := 0.0
var _arena_profile: Dictionary = {}
var _arena_size := 1.0
var _arena_damage := 1.0
var _arena_body_height := 0.0
var _arena_storm_chain := false
var _arena_storm_intro := false
var _arena_volleys := 0
var _step_pending := false
var _step_time := 0.0
var _step_goal := 0.0
# Preferred range, burst speed, maximum time spent resetting the stance.
const FOOTWORK := {
	"mini_spider_queen": Vector3(137,215,0.39),
	"mini_fungal_colossus": Vector3(96,104,0.38),
	"mini_crimson_duke": Vector3(158,236,0.34),
	"boss_warden": Vector3(134,151,0.36),
}
var _arena_assault: Node2D
var _arena_assault_clock := 0.0
var _arena_assault_phase := 0
var _arena_restore_left := 0
var _arena_restore_fraction := 0.0
var _duke_flank_next := true
var _arena_step_cd := 0.0
var arena_bounds := Rect2()
var arena_objectives := PackedVector2Array()
var _arena_recovery_left := 0.0
var _arena_storm_wait := 0.0
var _queen_pounce_next := true
var _queen_landing := Vector2.INF
var _queen_airborne := false
const QUEEN_POUNCE_TIME := 0.50
const QUEEN_POUNCE_GRAVITY := 900.0
const DUKE_BLINK_REVEAL := 0.28
const DUKE_BLINK_TRAVEL := 0.22
const WARDEN_STORM_REST := 1.35
const ARENA_ASSAULT := preload("res://scripts/combat/arena_boss_assault.gd")
const ARENA_HAZARD := preload("res://scripts/combat/arena_boss_hazard.gd")
const QUEEN_LANDING_RADIUS := 39.0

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
var _landing_rebound := 0.0
const CAVERN_ART := {
	"goblin_bomber": preload("res://assets/sprites/monsters/cavern/goblin_bomber.png"),
	"mimic": preload("res://assets/sprites/monsters/cavern/mimic.png"),
	"skeleton": preload("res://assets/sprites/monsters/cavern/skeleton.png"),
	"sniper_skeleton": preload("res://assets/sprites/monsters/cavern/sniper_skeleton.png"),
	"shadow_assassin": preload("res://assets/sprites/monsters/cavern/shadow_assassin.png"),
	"crimson_warlock": preload("res://assets/sprites/monsters/cavern/crimson_warlock.png"),
	"abyss_shieldbearer": preload("res://assets/sprites/monsters/cavern/abyss_shieldbearer.png"),
	"lava_golem": preload("res://assets/sprites/monsters/cavern/lava_golem.png"),
	"bat": preload("res://assets/sprites/monsters/cavern/bat.png"),
	"cave_spider": preload("res://assets/sprites/monsters/cavern/cave_spider.png"),
	"spore_bomber": preload("res://assets/sprites/monsters/cavern/spore_bomber.png"),
}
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
var _liquid_depth := 0
var _heat_wait := 0.0
var _cue: EnemyAttackCue
var _observer: PlayerSide
# 0 is the cavern fauna. Each expedition party has a positive crew number.
var crew := 0
var scavenger: Node2D
var habit: Node2D
var _noise_at := Vector2.INF
var _scan_in := 0.0
var quarry: CharacterBody2D
var _contact_cd := 0.0
var _close_cast := false
var _swing_left := 0.0
var _touch_spent := false
var _recover_left := 0.0
var _close_target := 0
const CLOSE_CASTERS := ["skeleton","abyss_shieldbearer","shadow_assassin","lava_golem"]

func swing_center() -> Vector2:
	return Vector2((-1 if _spr.flip_h else 1)*(hit_radius+4),-3)

func swing_radius() -> float:
	return 21.0 if kind in ["lava_golem","abyss_shieldbearer"] else 17.0

var _wild_hit := false
var _wild_death := false
var _wild_knockback := false
var _hit_recoil := 0.0
var _hurt_flash: float = 0.0
var _stun_t: float = 0.0
var _patrol_dir: int = 1
var _fuse_t: float = 0.0
var _rupturing := false
var _phase_two_hp := 0
const DUKE_DUELIST := preload("res://scripts/combat/duke_duelist.gd")
var arena_form: Node2D
var duelist: Node2D
var _shell_heal_t: float = 0.0
var _shell_heal_remainder := 0.0
var _active_boss_nodes: Array[Node] = []
var _lightning_t: float = 0.0
var _lightning_target: Vector2 = Vector2.ZERO
var _knockback_t: float = 0.0
var _wall_slam_cd: float = 0.0


func _scan_quarry(dt: float, hunter: PlayerSide) -> CharacterBody2D:
	_scan_in -= dt
	if _scan_in>0:
		if is_instance_valid(quarry) and not quarry.is_queued_for_deletion(): return quarry
		if _telegraph_t<=0 and _bat_windup<=0: return null
	_scan_in = 0.105 + float(get_instance_id() % 5) * .009
	var eye := global_position - Vector2(0, minf(14,hit_radius*.8))
	var best: CharacterBody2D
	var radius := 250.0 if alert_timer > 0 else 200.0
	var reach := radius * tile_world.sight.signature
	if hunter != null and hunter.tile_world==tile_world and hunter.position.distance_squared_to(position) < reach*reach:
		if tile_world.first_wall(eye,hunter.global_position-Vector2(0,16)) == TileWorld.NO_WALL:
			best = hunter
			radius = minf(radius,position.distance_to(hunter.position))
	for other in tile_world.rivals:
		if not is_instance_valid(other) or other.hp<=0 or other.is_queued_for_deletion(): continue
		var distance := position.distance_to(other.position)
		if distance>=radius or tile_world.first_wall(eye,other.global_position-Vector2(0,15))!=TileWorld.NO_WALL: continue
		best = other
		radius = distance
	if (best==null or best!=quarry) and (_telegraph_t>0 or _bat_windup>0):
		_interrupt_attack()
		_act_cd = maxf(_act_cd,.20)
	quarry = best
	if best!=null:
		_noise_at = best.global_position
	return best

# Creature-on-creature hits use the same armour, stagger and damage rules.
# Only local positional sound, no global hit confirmation or reward for the hero.
func crossfire(damage: int, wear: float, pen: int, force: Vector2) -> void:
	if hp<=0 or is_boss() or is_queued_for_deletion(): return
	_wild_hit = true
	take_combat_hit(damage,wear,pen,force,false,false,12.0,false,0.0)
	_wild_hit = false


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_kind: String, p_depth_tier: int = 1, profile: Dictionary = {}) -> CaveEnemy:
	var e := CaveEnemy.new()
	e.tile_world = world
	e.kind = p_kind
	e.depth_tier = clampi(p_depth_tier, 1, 3)
	e._arena_profile = profile
	e.position = pos
	parent.add_child(e)
	return e


const BOSS_RANK := {"mini_spider_queen":3,"mini_fungal_colossus":4,"mini_crimson_duke":5,"boss_warden":6}
const VETERANS := ["skeleton","mimic","sniper_skeleton","shadow_assassin","abyss_shieldbearer","crimson_warlock","lava_golem"]


func combat_rank() -> int:
	if kind in BOSS_RANK: return BOSS_RANK[kind]
	return clampi(2*depth_tier - (0 if kind in VETERANS else 1),1,6)


func is_boss() -> bool:
	return kind in BOSS_KINDS


func apply_stun(dur: float) -> void:
	if is_instance_valid(arena_form): return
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
		"mine_rogue":
			max_hp = 54
			shape.size = Vector2(13,30)
			hit_radius = 15
			max_poise = 46
			mob_weight = 1
		"bat":
			max_hp = int(38.0 * hp_mult); contact_dmg = 10 + dmg_bonus
			armor_class = mini(2, arm_bonus); max_armor_dur = float(armor_class * 20); attack_pen = mini(5, depth_tier)
			hit_radius = 12.0; shape.size = Vector2(14, 14)
			collision_mask = 1; max_poise = 20.0; mob_weight = 0
		"slime":
			max_hp = int((24.0 if is_split_child else 52.0) * hp_mult); contact_dmg = 13 + dmg_bonus
			armor_class = mini(2, arm_bonus); max_armor_dur = float(armor_class * 24); attack_pen = mini(5, depth_tier + 1)
			hit_radius = 10.0 if is_split_child else 13.0; shape.size = Vector2(16, 14)
			if is_split_child: _spr.scale = Vector2(0.7, 0.7)
			max_poise = 16.0 if is_split_child else 28.0; mob_weight = 0

		"goblin_bomber":
			max_hp = int(46.0 * hp_mult); contact_dmg = 11 + dmg_bonus
			armor_class = mini(3, arm_bonus); max_armor_dur = float(armor_class * 20); attack_pen = mini(5, depth_tier + 1)
			hit_radius = 14.0; shape.size = Vector2(14, 24)
			max_poise = 30.0; mob_weight = 0

		"cave_spider":
			max_hp = int(44.0 * hp_mult); contact_dmg = 12 + dmg_bonus
			armor_class = mini(3, arm_bonus); max_armor_dur = float(armor_class * 18); attack_pen = mini(5, depth_tier)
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
	if not is_boss():
		max_hp = ceili(max_hp * (1.32 if depth_tier == 1 else 1.24))
		max_armor_dur *= 1.20
		max_poise *= 1.20
	var filename := kind if is_boss() else "mob_" + kind
	var path := "res://assets/sprites/monsters/%s.png" % filename
	if kind == "mine_rogue":
		var collider_frame := AtlasTexture.new()
		collider_frame.atlas = CharacterRig.BODY
		collider_frame.region = Rect2(0,0,40*Pose.size(),32)
		_spr.texture = collider_frame
		_spr.hide()
	elif kind == "slime":
		_spr.texture = preload("res://scripts/entities/dew_spirit.gd").sheet()
	elif CAVERN_ART.has(kind):
		_spr.texture = CAVERN_ART[kind]
	else:
		_spr.texture = load(path) if ResourceLoader.exists(path) else preload("res://assets/sprites/monsters/mob_slime.png")
	if not _arena_profile.is_empty():
		_arena_size = float(_arena_profile.size)
		_arena_damage = float(_arena_profile.damage)
		var blood_bonus := 1.20 if kind == "boss_warden" and GameState.has_raid_modifier("blood_moon") else 1.0
		max_hp = roundi(float(_arena_profile.hp) * blood_bonus)
		if _arena_profile.get("phase_two_texture") != null:
			_phase_two_hp = roundi(max_hp * 0.60)
			max_hp -= _phase_two_hp
		max_poise *= 1.41
		max_armor_dur *= 1.30
		_arena_restore_left = roundi(max_hp * 0.20)
		contact_dmg = int(_arena_profile.contact)
		hit_radius *= lerpf(1.0, _arena_size, 0.82)
		shape.size = (shape.size * lerpf(1.0, _arena_size, 0.82)).round()
		var art: Texture2D = _arena_profile.get("texture")
		if art != null:
			_spr.texture = art
		else:
			_spr.scale *= _arena_size
		var metal := ShaderMaterial.new()
		metal.shader = preload("res://scripts/effects/arena_boss_armor.gdshader")
		metal.set_shader_parameter("accent", _arena_profile.accent)
		_spr.material = metal
	_spr.hframes = Pose.size()
	_spr.vframes = 3 if kind == "boss_warden" else (2 if is_boss() else 1)
	_spr.position.y = -float(_spr.texture.get_height()) / (2.0 * _spr.vframes) * _spr.scale.y
	if not _arena_profile.is_empty():
		_arena_body_height = maxf(shape.size.y, -_spr.position.y * 1.65)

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
	if is_boss(): REGALIA.new().mount(_spr,kind)
	_cue = EnemyAttackCue.new()
	add_child(_cue)
	_cue.setup(_spr)


func on_noise_heard(noise_pos: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_pos) <= radius:
		_noise_at = noise_pos
		if scavenger != null: scavenger.hear(noise_pos, radius)
		if habit!=null: habit.heard(noise_pos,radius)
		alert_timer = 6.5
		if dormant_mimic and global_position.distance_to(noise_pos) <= 72.0:
			dormant_mimic = false


func move_in_mine() -> void:
	if _liquid_depth!=0:
		velocity.x *= maxf(.4,1.-.18*absi(_liquid_depth))
		if absi(_liquid_depth)>=2: velocity.y = minf(velocity.y,52.)
	move_and_slide()


func _liquid_contact(delta: float) -> void:
	_heat_wait = maxf(0,_heat_wait-delta)
	_liquid_depth = 0
	if tile_world==null or tile_world.liquids==null or is_boss() or hp<=0: return
	var fluid := tile_world.liquids
	_liquid_depth = fluid.contact(global_position,_body_size.y)
	if _liquid_depth>=2: burn_t = 0
	if _liquid_depth>=0 or kind=="lava_golem" or _heat_wait>0: return
	_heat_wait = .78
	var damage := 6+absi(_liquid_depth)*3
	hp -= damage
	_hurt_flash = .14
	fluid.event(tile_world.world_to_tile(global_position-Vector2.DOWN),"steam",.7)
	if hp<=0:
		_wild_death = true
		_die()


func _physics_process(delta: float) -> void:
	if not _rupturing:
		_liquid_contact(delta)
		if is_queued_for_deletion(): return
	if _rupturing:
		if tile_world!=null and tile_world.sight!=null:
			visible = tile_world.sight.sees(tile_world,global_position-Vector2(0,8),10.0)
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
	var duelist_armor: bool = duelist != null and bool(duelist.is_active_duelist()) and bool(duelist.has_super_armor())
	if _hitstop_t > 0.0 and not duelist_armor:
		_hitstop_t = maxf(0.0, _hitstop_t - delta)
		var recoil := _hit_recoil * clampf(_hitstop_t / 0.06, 0.0, 1.0)
		if is_instance_valid(_arena_assault): recoil *= cos(_hitstop_t * 210.0)
		_spr.position.x = roundf(recoil)
		_hurt_flash = maxf(0, _hurt_flash - delta)
		_spr.modulate = Color(2.2, 2.1, 1.85) if _hurt_flash > 0.02 else Color.WHITE
		if _hitstop_t <= 0.0:
			_spr.position.x = 0.0
			if _has_pending_kb:
				velocity = _pending_kb_vel
				_has_pending_kb = false
		queue_redraw()
		return
	elif duelist_armor and _hitstop_t > 0.0:
		_hitstop_t = 0.0
		_has_pending_kb = false
	_spr.position.x = 0.0

	_swing_left = maxf(0.0,_swing_left-delta)
	_recover_left = maxf(0.0,_recover_left-delta)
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
	if _arena_step_cd > 0.0: _arena_step_cd -= delta
	_arena_recovery_left = maxf(0.0, _arena_recovery_left - delta)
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
			hp -= _damage_through_ward(tick)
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

	_observer = get_tree().get_first_node_in_group("player") as PlayerSide
	var player: CharacterBody2D = _observer
	if tile_world != null and tile_world.sight != null and not is_boss():
		var point := global_position - Vector2(0, minf(15,hit_radius*.8))
		var attacking := _telegraph_t>0 or _bat_windup>0 or _fuse_t>0 or _strike_pose>0
		visible = tile_world.sight.sees(tile_world,point, 10.0 if attacking or crew>0 else 3.5)
		if scavenger != null:
			scavenger.step(delta, _observer)
			return
		_contact_cd = maxf(0.0,_contact_cd-delta)
		player = _scan_quarry(delta,_observer)
	var dist_to_p: float = 9999.0
	var to_p: Vector2 = Vector2.ZERO
	if player != null:
		to_p = (player.global_position + Vector2(0, -16)) - (global_position + Vector2(0, -14))
		dist_to_p = to_p.length()

	var sleeping := dist_to_p > maxf(560.0, arena_bounds.size.x + 80.0) and alert_timer <= 0.0 and airborne_t<=0 and pinned_t<=0
	if sleeping and is_instance_valid(_observer) and global_position.distance_squared_to(_observer.global_position) <= 560.0*560.0:
		sleeping = false
	if sleeping:
		if _telegraph_t > 0.0 or _bat_windup > 0.0 or _lightning_t > 0.0:
			_interrupt_attack()
		_cue.hide()
		return

	if is_boss():
		if not is_instance_valid(_arena_assault): _check_boss_phase_transitions(delta, player)
		if not is_instance_valid(arena_form): _tick_boss_healing(delta)
	if is_instance_valid(arena_form):
		_arena_recovery_left = arena_form.opening_left()
		velocity = Vector2.ZERO
		return
	if kind == "mini_crimson_duke" and arena_bounds.has_area() and boss_phase == 1:
		if duelist == null:
			duelist = DUKE_DUELIST.new()
			duelist.attach(self)
		if duelist.is_active_duelist():
			duelist.tick(delta, player)
			queue_redraw()
			return
	if arena_bounds.has_area() and _update_arena_assault(delta, player):
		velocity.x = move_toward(velocity.x, 0.0, delta * 540.0)
		velocity.y = minf(350.0, velocity.y + 700.0 * delta)
		move_in_mine()
		var release: float = _arena_assault.release_progress()
		var pose := Pose.LOCK if _arena_assault.warning_left < 0.27 else Pose.CHANNEL
		if release >= 0.0: pose = Pose.STRIKE if release < 0.52 else Pose.FOLLOW
		_combat_art(pose)
		queue_redraw()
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
		_slide_with_wall_slam(delta)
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
		_slide_with_wall_slam(delta)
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
		_slide_with_wall_slam(delta)
		if hp <= 0: return
		queue_redraw()
		return

	if habit!=null:
		player = habit.consider(player,delta)
		if habit.resting:
			habit.hold(delta)
			return
		if player==null: dist_to_p = INF

	if dormant_mimic:
		_cue.hide()
		_spr.frame = 0; velocity.x = 0.0; velocity.y = minf(velocity.y + 680.0 * delta, 320.0)
		move_in_mine()
		if habit!=null: _combat_art(Pose.REST)
		if dist_to_p < 46.0:
			dormant_mimic = false
			AudioManager.play_sfx("sfx_devour", -4.0, 0.1)
			CombatReadout.pop(self, &"trap")
		return

	if is_boss() and not _boss_intro_done and player != null and dist_to_p <= 260.0 and EnemyAttackPattern.clear_segment(tile_world,global_position+Vector2(0,-14),player.global_position+Vector2(0,-16)):
		_boss_intro_done = true
		boss_event.emit(kind, "encounter")
	if _queen_landing.is_finite() and player != null:
		_update_queen_pounce(delta, player)
		return
	if _arena_recovery_left > 0.0 or _arena_storm_reserved():
		velocity.x = move_toward(velocity.x, 0.0, delta * 700.0)
		velocity.y = minf(350.0, velocity.y + 700.0 * delta)
		move_in_mine()
		var pose := Pose.SETTLE if _arena_recovery_left > 0.36 else Pose.REST
		if _arena_storm_reserved(): pose = Pose.CHANNEL
		elif _strike_pose > 0.0: pose = Pose.FOLLOW
		_combat_art(pose)
		queue_redraw()
		return

	# Fungal Colossus P2 Shell Heal channel
	if _shell_heal_t > 0.0:
		_combat_art(Pose.CHANNEL)
		velocity.x = 0.0
		velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		move_in_mine()
		queue_redraw()
		return

	# Spore Bomber fuse countdown
	if _fuse_t > 0.0:
		_fuse_t -= delta
		if _fuse_t <= 0.0:
			_trigger_spore_self_destruct()
			return

	var aggro_range: float = maxf(280.0, arena_bounds.size.x) if is_boss() else (200.0 if alert_timer <= 0.0 else 340.0)
	if not is_boss() and tile_world!=null and tile_world.sight!=null:
		aggro_range = 296.0 # Reach was already tested by the light-aware target scan.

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
		velocity.y = minf(velocity.y + EnemyAttackPattern.GROUND_GRAVITY * delta, 350.0)
		if kind in ["slime", "mimic", "spore_bomber"]:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				_spr.frame = 0 if kind != "mimic" else 1
				if _telegraph_t > 0.0 and player != null:
					if _advance_windup(delta, player):
						velocity = hop_launch_velocity()
						_act_cd = 0.75 if kind == "spore_bomber" else (1.24 if kind == "mimic" else 1.25)
						_hop_attacking = true
						_touch_spent = false
						_takeoff_at = global_position
						_attack_sound(true)
						_strike_pose = STRIKE_TIME
				elif _act_cd <= EnemyAttackPattern.windup(kind) and dist_to_p < aggro_range and player != null:
					_begin_windup(player, EnemyAttackPattern.windup(kind))
			else:
				if _telegraph_t > 0.0: _interrupt_attack()
				_spr.frame = Pose.STRIKE if velocity.y < 0.0 else Pose.FOLLOW
			if kind == "spore_bomber" and dist_to_p < 42.0 and _fuse_t <= 0.0:
				_wild_death = player is CaveEnemy
				_start_fuse(EnemyAttackPattern.FUSE_TIME)
		else:
			if has_arena_opener():
				_anim_t += delta * absf(velocity.x) / 13.0
			else:
				_anim_t += delta * 6.5
			_spr.frame = int(_anim_t) % 4
			if _telegraph_t > 0.0 and player != null:
				velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)
				if _advance_windup(delta, player):
					if _close_cast:
						_close_cast = false
						_touch_spent = false
						_swing_left = .14
						_strike_pose = STRIKE_TIME
						_recover_left = .74 if kind in ["lava_golem","abyss_shieldbearer"] else .62
						_attack_sound(true)
					else:
						_fire_ranged_pattern(_attack_dir, player, _shot_velocities)
			elif _recover_left>0:
				var retreat := 0.0
				if habit!=null and _swing_left<=0 and _recover_left>.25 and is_on_floor() and _knockback_t<=0:
					retreat = habit.release_step(player)
				velocity.x = move_toward(velocity.x,retreat,700*delta)
			elif has_arena_opener() and player != null:
				_press_arena_opener(player, dist_to_p, delta)
			elif dist_to_p < aggro_range and player != null:
				var dir_x2: float = signf(to_p.x)
				if _strike_pose <= 0.0: _spr.flip_h = dir_x2 < 0.0
				var move_spd: float = _get_chase_speed()
				if kind in ["sniper_skeleton", "goblin_bomber"] and dist_to_p < 110.0:
					velocity.x = move_toward(velocity.x, -dir_x2 * move_spd * 0.7, 300.0 * delta)
				else:
					velocity.x = move_toward(velocity.x, dir_x2 * move_spd, 340.0 * delta)
				if is_on_floor() and (is_on_wall() or (arena_bounds.size == Vector2.ZERO and kind == "mini_spider_queen" and _act_cd <= 0.2)):
					velocity.y = -245.0
				var blink_user := kind in ["shadow_assassin", "mini_crimson_duke"]
				var attack_range := 220.0 if blink_user else (240.0 if kind == "sniper_skeleton" else 210.0)
				if arena_bounds.has_area(): attack_range = 270.0 if blink_user else 285.0
				if _act_cd <= 0.0 and dist_to_p < attack_range:
					var facing := (player as PlayerSide).facing if player is PlayerSide else (-1 if (player as CaveEnemy)._spr.flip_h else 1)
					var behind := float(facing) * (34.0 if _arena_profile.is_empty() else (hit_radius + 16.0))
					var destination := player.global_position - Vector2(behind, 4)
					var crossing := kind == "mini_crimson_duke" and arena_bounds.has_area() and boss_phase >= 2 and _duke_flank_next
					if crossing and not _can_blink_to(destination):
						destination = player.global_position + Vector2(behind, -4)
					var close_range := hit_radius + 14.0
					if player is PlayerSide and uses_swing_spacing():
						close_range = body_gap(0.0) + 2.0
					var close := kind in CLOSE_CASTERS and dist_to_p <= close_range and absf(to_p.y)<18
					if close and _yield_melee(player):
						_act_cd = 0.12
						velocity.x = move_toward(velocity.x,0.0,650*delta)
					elif close:
						_close_target = player.get_instance_id()
						_close_cast = true
						var heavy := kind in ["lava_golem","abyss_shieldbearer"]
						_begin_windup(player,.46 if heavy else .32)
						_act_cd = 1.65 if heavy else 1.26
					elif kind == "mini_spider_queen" and arena_bounds.has_area() and is_on_floor() and _queen_pounce_next:
						_queen_pounce_next = false
						_queen_landing = Vector2(clampf(player.global_position.x, arena_bounds.position.x, arena_bounds.end.x), arena_bounds.end.y)
						_begin_windup(player, QUEEN_POUNCE_TIME)
						_act_cd = 1.7
					elif blink_user and (dist_to_p > 55.0 or crossing) and _can_blink_to(destination):
						if crossing: _duke_flank_next = false
						_blink_pending = true
						_blink_destination = destination
						var travel := DUKE_BLINK_TRAVEL if kind == "mini_crimson_duke" and arena_bounds.has_area() else EnemyAttackPattern.BLINK_TRAVEL
						_begin_windup(player, travel + blink_reveal_time())
						_act_cd = 1.65 if kind == "mini_crimson_duke" else 2.5
					else:
						if kind == "mini_spider_queen": _queen_pounce_next = true
						if kind == "mini_crimson_duke": _duke_flank_next = true
						_begin_windup(player, EnemyAttackPattern.windup(kind))
						_act_cd = _get_attack_cd()
			else:
				var investigating := alert_timer > 0.0 and _noise_at.is_finite() and absf(_noise_at.x-global_position.x)>12.0
				if investigating:
					_patrol_dir = 1 if _noise_at.x > global_position.x else -1
					if is_on_wall() and is_on_floor(): velocity.y = -185
				velocity.x = float(_patrol_dir) * (67.0 if investigating else 34.0)
				if is_on_wall(): _patrol_dir = -_patrol_dir
				if _strike_pose <= 0.0: _spr.flip_h = _patrol_dir < 0

	if habit!=null: habit.steer(player,delta)
	_slide_with_wall_slam(delta)
	if hp <= 0:
		return

	# A normal body cannot deal damage while walking or while winding up.
	var can_touch := is_boss() or _swing_left>0 or _bat_dive>0
	if kind in EnemyAttackPattern.HOPPERS:
		_anim_t += delta
		if kind == "slime":
			if _hop_attacking and is_on_floor(): _landing_rebound = 0.20
			_landing_rebound = maxf(0,_landing_rebound-delta)
			if absf(velocity.x)>8: _spr.flip_h = velocity.x<0
		_hop_attacking = _hop_attacking and not is_on_floor()
		can_touch = _hop_attacking
	elif kind == "mini_crimson_duke" and _telegraph_t > 0.0 and _telegraph_t < 0.14:
		can_touch = false
	if not is_boss() and _touch_spent: can_touch = false
	var center := swing_center() if _swing_left>0 else CONTACT_CENTER
	var contact_offset := player.global_position - global_position - center if player != null else Vector2.INF
	var touch_dist := (hit_radius * 0.84 + CONTACT_PADDING) if (arena_bounds.has_area() and is_boss()) else (hit_radius + CONTACT_PADDING)
	if _swing_left>0: touch_dist = swing_radius()
	if can_touch and contact_offset.length() <= touch_dist:
		if not is_boss(): _touch_spent = true
		if _swing_left>0: contact_offset += center
		var kb_dir := Vector2(signf(contact_offset.x) if absf(contact_offset.x) > 1.0 else 1.0, -0.68).normalized()
		var crushing := kind in ["lava_golem", "mini_fungal_colossus"] and _strike_pose > 0.0
		var hit := false
		if player is CaveEnemy:
			if _contact_cd<=0 and tile_world.can_reach_enemy(global_position-Vector2(0,9),player):
				_contact_cd = .82
				player.crossfire(contact_dmg,contact_dmg*.55,attack_pen,kb_dir*150)
		elif player is PlayerSide and (tile_world==null or tile_world.sight==null or tile_world.first_wall(global_position-Vector2(0,9),player.global_position-Vector2(0,14))==TileWorld.NO_WALL):
			hit = player.take_ballistic_damage(contact_dmg, float(contact_dmg) * 0.55, attack_pen, kb_dir * 195.0, _display_name(), self, PlayerSide.Impact.CRUSH if crushing else PlayerSide.Impact.NORMAL)
		if hit and habit!=null: habit.landed()
		if hit and kind in ["slime", "mini_fungal_colossus", "spore_bomber"] and randf() < 0.45:
			GameState.poison_time = maxf(GameState.poison_time, 14.0)
		elif hit and kind in ["skeleton", "mimic", "mini_spider_queen", "shadow_assassin", "mini_crimson_duke", "boss_warden"] and randf() < 0.40:
			GameState.bleeding_time = maxf(GameState.bleeding_time, 14.0)
	if is_boss() and is_instance_valid(player) and player.roll_timer <= 0.0:
		var dx_sep := global_position.x - player.global_position.x
		var min_sep := hit_radius + 7.0
		if absf(global_position.y - player.global_position.y) < 24.0 and absf(dx_sep) < min_sep:
			var push_dir := -1.0 if dx_sep < 0.0 else 1.0
			var overlap_ratio := (min_sep - absf(dx_sep)) / min_sep
			player.velocity.x -= push_dir * (110.0 + 140.0 * overlap_ratio) * delta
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


func uses_swing_spacing() -> bool:
	return kind in CLOSE_CASTERS and crew == 0 and scavenger == null and not arena_bounds.has_area() and not (tile_world != null and tile_world.viaduct)


# Leave margin inside the actual swing circle. Hoppers still need physical contact.
func body_gap(height: float) -> float:
	if scavenger!=null and scavenger.plan.get("garrison",false) and scavenger.director.raid.city.permits(scavenger.plan):
		return 0.
	var padding := swing_radius() if uses_swing_spacing() else CONTACT_PADDING - 3.0
	return (hit_radius + padding) * (1.0 - smoothstep(9.0, 27.0, absf(height)))


# Only the rear pursuer yields. Never force a crossing or move a foe through terrain.
func _space_pursuers(offset: Vector2, side: float, delta: float) -> void:
	if absf(offset.x) > 132.0 or absf(offset.y) > 18.0 or not is_on_floor(): return
	if _knockback_t > 0 or _telegraph_t > 0 or _swing_left > 0 or not uses_swing_spacing(): return
	for node in get_tree().get_nodes_in_group("enemy"):
		var other := node as CaveEnemy
		if other == null or other == self or other.tile_world != tile_world or other.hp <= 0: continue
		var separation := (global_position.x - other.global_position.x) * side
		if separation < 0 or separation >= absf(offset.x) or separation > 56.0: continue
		if separation == 0 and other.get_instance_id() > get_instance_id(): continue
		if absf(other.global_position.y - global_position.y) > 14 or not other.is_on_floor() or not other.uses_swing_spacing(): continue
		var space := hit_radius + other.hit_radius + 6.0
		var limit := clampf((space - separation) / delta, -150.0, 85.0)
		if velocity.x * side >= limit: continue
		if tile_world != null and not tile_world.can_reach_enemy(global_position - Vector2(0,14),other): continue
		velocity.x = side * limit


func _avoid_overlap(delta: float) -> void:
	if tile_world != null and tile_world.viaduct: return
	if is_boss() or not is_instance_valid(_observer) or _observer.tile_world != tile_world: return
	if _observer.roll_timer > 0.0 or _observer._vault_time > 0.0 or _observer.grapple_active: return
	var offset := global_position - _observer.global_position
	var side := signf(offset.x) if not is_zero_approx(offset.x) else float(_observer.facing)
	_space_pursuers(offset, side, maxf(delta, 0.0001))
	var gap := body_gap(offset.y + velocity.y*delta)
	if gap <= 0.0 or absf(offset.x) > gap + absf(velocity.x)*delta: return
	var limit := minf(210.0,(gap - absf(offset.x)) / maxf(delta,0.0001))
	if velocity.x*side < limit and _observer.can_reach_enemy(self):
		velocity.x = side * limit


func _slide_with_wall_slam(delta: float) -> void:
	var incoming := velocity.x
	_avoid_overlap(delta)
	# A separation correction is movement only, never stored knockback or wall damage.
	var adjusted := not is_equal_approx(incoming,velocity.x)
	var pre_vx := 0.0 if adjusted else incoming
	move_in_mine()
	if adjusted: velocity.x = 0.0
	if _knockback_t > 0.0 and _wall_slam_cd <= 0.0 and absf(pre_vx) >= 130.0 and is_on_wall() and hp > 0:
		_wall_slam_cd = 0.42
		_knockback_t = 0.0
		velocity.x = -pre_vx * 0.38
		var slam_dmg: int = clampi(int(round(absf(pre_vx) * 0.065)), 6, 18)
		slam_dmg = _damage_through_ward(slam_dmg)
		hp -= slam_dmg
		apply_poise_damage(14.0)
		if hp<=0: _wild_death = _wild_knockback
		AudioManager.play_sfx_at("sfx_crate_smash",global_position,-5.5,.14,310)
		PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position + Vector2(signf(pre_vx) * 8.0, -14.0), Vector2(-signf(pre_vx), 0.0), 7)
		CombatReadout.pop(self, &"", slam_dmg)
		if hp <= 0: _die()


func _attack_sound(release: bool) -> void:
	# Only selected long or hidden attacks need an advance cue in a swarm.
	if not release and not is_boss() and kind not in ["sniper_skeleton", "shadow_assassin", "crimson_warlock", "goblin_bomber", "mimic"]: return
	var pair: Array = ATTACK_SOUNDS.get(kind, [])
	if pair.is_empty(): return
	var gain := -5.0 if release else -10.0
	if is_boss(): gain += 2.5
	AudioManager.play_sfx_at(pair[1 if release else 0], global_position, gain, 0.045, 560.0 if is_boss() else 420.0)


func _reset_stance(intercept: float, delta: float) -> bool:
	# Commit once after recovery, without tracking through a dodge or moving a locked marker.
	var gait: Vector3 = FOOTWORK[kind]
	if _step_pending:
		_step_pending = false
		if not is_on_floor(): return false
		var side := signf(intercept - global_position.x)
		if side == 0.0: side = -1.0 if _spr.flip_h else 1.0
		var gap := absf(intercept - global_position.x)
		var advance := gap > gait.x or (gap > gait.x*.77 and _arena_volleys%2 == 0)
		var stride := side * (1.0 if advance else -1.0) * gait.y * gait.z * .69
		_step_goal = clampf(global_position.x + stride, arena_bounds.position.x + hit_radius,
			arena_bounds.end.x - hit_radius)
		_step_time = gait.z
	if _step_time <= 0.0: return false
	_step_time = maxf(0.0,_step_time-delta)
	var dx := _step_goal - global_position.x
	var foot := tile_world.world_to_tile(global_position + Vector2(signf(dx)*10.0,4.0))
	if not is_on_floor() or not (tile_world.is_solid(foot.x,foot.y) or tile_world.is_platform(foot.x,foot.y)):
		_step_time = 0.0
		velocity.x = 0.0
		return false
	var accel := gait.y * 9.0
	var speed := minf(gait.y,sqrt(2.0*accel*absf(dx)))
	if absf(dx) < 2.5 or _step_time < .074: speed = 0.0
	velocity.x = move_toward(velocity.x,signf(dx)*speed,accel*delta)
	if speed == 0.0 and is_zero_approx(velocity.x): _step_time = 0.0
	return true


func _press_arena_opener(player: PlayerSide, distance: float, delta: float) -> void:
	var profile: Vector3 = ARENA_PRESSURE[kind]
	var offset := player.global_position - global_position
	var lead := clampf(player.velocity.x * 0.19, -38.0, 38.0)
	var intercept := clampf(player.global_position.x + lead, arena_bounds.position.x + hit_radius,
		arena_bounds.end.x - hit_radius)
	if absf(offset.x) > 5.0 and _strike_pose <= 0.0: _spr.flip_h = offset.x < 0.0
	if _reset_stance(intercept,delta): return
	var step := intercept - global_position.x
	var pace := lerpf(profile.z, 1.0, smoothstep(42.0, 150.0, absf(step)))
	var speed := profile.x * pace * (1.12 if player.med_timer > 0.0 else 1.0)
	velocity.x = move_toward(velocity.x, signf(step) * speed, delta * 500.0)
	if kind != "mini_crimson_duke" and _arena_step_cd <= 0.0 and offset.y < -43.0 \
			and absf(offset.x) < 142.0 and is_on_floor():
		velocity.y = -270.0 if kind == "mini_fungal_colossus" else -310.0
		_arena_step_cd = 0.97
		_act_cd = maxf(_act_cd, 0.14)
		return
	if _act_cd <= 0.0 and distance <= profile.y:
		_choose_arena_opener(player, offset)


func _choose_arena_opener(player: PlayerSide, offset: Vector2) -> void:
	var fast_retreat := signf(offset.x) * player.velocity.x > 78.0
	if kind == "mini_spider_queen" and _queen_pounce_next and is_on_floor() and offset.y > -60.0:
		_queen_pounce_next = false
		var lead := clampf(player.velocity.x * 0.25, -44.0, 44.0)
		_queen_landing = Vector2(clampf(player.global_position.x + lead, arena_bounds.position.x + hit_radius,
			arena_bounds.end.x - hit_radius), arena_bounds.end.y)
		_begin_windup(player, QUEEN_POUNCE_TIME)
		_act_cd = 1.28
		return
	if kind == "mini_crimson_duke" and _duke_flank_next and (absf(offset.x) > 94.0 or fast_retreat or offset.y < -60.0):
		var flank := signf(player.velocity.x) if fast_retreat else -float(player.facing)
		var reach := hit_radius + 18.0
		for side in [flank, -flank]:
			var at := player.global_position + Vector2(side * reach, -4)
			if at.x < arena_bounds.position.x + hit_radius or at.x > arena_bounds.end.x - hit_radius: continue
			if not _can_blink_to(at): continue
			_duke_flank_next = false
			_blink_pending = true
			_blink_destination = at
			_begin_windup(player, DUKE_BLINK_TRAVEL + blink_reveal_time())
			_act_cd = 0.0
			return
	# Bound repeated point-blank volleys by stopping for the normal windup and counter.
	_queen_pounce_next = true
	_duke_flank_next = true
	_begin_windup(player, ARENA_OPENERS[kind])
	_act_cd = 0.0


# Two close-range residents can surround the hunter, but their windups
# must stay readable. Leave fights against scavengers and boss patterns alone.
func _yield_melee(target: CharacterBody2D) -> bool:
	if not target is PlayerSide or crew != 0: return false
	for other in get_tree().get_nodes_in_group("enemy"):
		if not other is CaveEnemy or other == self or other.hp <= 0 or other.crew != 0: continue
		if other._close_target != target.get_instance_id(): continue
		if other.global_position.distance_squared_to(target.global_position) > 60*60: continue
		if other._close_cast or other._recover_left > 0.10: return true
	return false


func _begin_windup(player: CharacterBody2D, duration: float) -> void:
	_attack_sound(false)
	_telegraph_t = duration
	_windup_total = duration
	_aim_locked = false
	_spore_drift = EnemyAttackPattern.spore_offsets() if kind == "mini_fungal_colossus" else PackedFloat32Array()
	if kind == "crimson_warlock": _heal_target = _find_wounded_ally()
	_track_attack(player)


func _track_attack(player: CharacterBody2D) -> void:
	var muzzle := global_position + EnemyAttackPattern.origin(kind) * _arena_size
	var target := player.global_position + Projectile.HOSTILE_TARGET_OFFSET
	if has_arena_opener():
		var lead_time := clampf(muzzle.distance_to(target) / 760.0, 0.10, 0.26)
		target.x = clampf(target.x + clampf(player.velocity.x * lead_time, -35.0, 35.0),
			arena_bounds.position.x + 8.0, arena_bounds.end.x - 8.0)
		target.y = clampf(target.y + clampf(player.velocity.y * lead_time, -22.0, 18.0),
			arena_bounds.position.y + 12.0, arena_bounds.end.y - 12.0)
	var aim := muzzle.direction_to(target)
	if kind in ["shadow_assassin", "abyss_shieldbearer", "crimson_warlock"]:
		var from_hand := (global_position + muzzle_offset(aim)).direction_to(target)
		if from_hand.dot(aim) > 0.0 and signf(from_hand.x) == signf(aim.x): aim = from_hand
	if aim.is_zero_approx(): aim = Vector2.LEFT if _spr.flip_h else Vector2.RIGHT
	_attack_dir = aim
	if absf(aim.x) > 0.05: _spr.flip_h = aim.x < 0.0
	_shot_velocities = PackedVector2Array() if _close_cast else _planned_volley(aim, _spore_drift)


func muzzle_offset(velocity_hint: Vector2) -> Vector2:
	var tip := EnemyAttackPattern.origin(kind, velocity_hint) * _arena_size
	if kind in ["shadow_assassin", "abyss_shieldbearer", "crimson_warlock"]:
		var shoulder := Vector2(0, tip.y)
		if not EnemyAttackPattern.clear_segment(tile_world, global_position + shoulder, global_position + tip):
			return shoulder
	return tip


func hop_launch_velocity() -> Vector2:
	var side := signf(_attack_dir.x) if absf(_attack_dir.x) > 0.05 else float(_patrol_dir)
	return EnemyAttackPattern.hop_velocity(kind, side)


func has_arena_opener() -> bool:
	return boss_phase == 1 and arena_bounds.has_area() and ARENA_OPENERS.has(kind)


func strike_pose_time() -> float:
	return ARENA_STRIKE_TIME if arena_bounds.has_area() else STRIKE_TIME


func lightning_warning_time() -> float:
	return 0.60 if arena_bounds.has_area() else EnemyAttackPattern.LIGHTNING_TIME


func blink_reveal_time() -> float:
	if kind == "mini_crimson_duke" and arena_bounds.has_area(): return DUKE_BLINK_REVEAL
	return EnemyAttackPattern.BLINK_STRIKE


func aim_lock_time() -> float:
	var lock_time := 0.24
	if arena_bounds.has_area() and is_boss():
		lock_time = 0.22 if kind == "mini_crimson_duke" else 0.20
	return minf(lock_time, _windup_total * (0.62 if arena_bounds.has_area() else 0.42))


func _arena_storm_reserved() -> bool:
	return arena_bounds.has_area() and kind == "boss_warden" and (_lightning_t > 0.0 or _arena_storm_chain or _arena_storm_intro)


func _advance_windup(delta: float, player: CharacterBody2D) -> bool:
	_telegraph_t = maxf(0.0, _telegraph_t - delta)
	if kind == "crimson_warlock": _heal_target = _find_wounded_ally()
	if _blink_pending and _telegraph_t <= blink_reveal_time():
		if not _can_blink_to(_blink_destination):
			_interrupt_attack()
			return false
		EnemyAttackCue.blink_echo(_spr)
		if kind == "mini_crimson_duke" and arena_bounds.has_area():
			EnemyAttackCue.arena_burst(get_parent(), _blink_destination, EnemyAttackCue.ArenaBurst.BLOOD_GATE)
		global_position = _blink_destination
		velocity = Vector2.ZERO
		_blink_pending = false
	if not _aim_locked:
		_track_attack(player)
		_aim_locked = _telegraph_t <= aim_lock_time() and not _blink_pending
	return _telegraph_t == 0.0


func _can_blink_to(at: Vector2) -> bool:
	if tile_world == null: return true
	var first := tile_world.world_to_tile(at + Vector2(-_body_size.x * 0.5 + 1, -_body_size.y + 1))
	var last := tile_world.world_to_tile(at + Vector2(_body_size.x * 0.5 - 1, -1))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if tile_world.is_solid(x, y): return false
	return true


func _update_queen_pounce(delta: float, player: PlayerSide) -> void:
	if not _queen_airborne:
		velocity.x = 0.0
		velocity.y = minf(350.0, velocity.y + 700.0 * delta)
		_telegraph_t = maxf(0.0, _telegraph_t - delta)
		if _telegraph_t > 0.0:
			move_in_mine()
			_combat_art(Pose.COIL)
			return
		_attack_sound(true)
		_queen_airborne = true
		set_collision_mask_value(2, false)
		var rise_speed := 222.0
		var drop := maxf(0.0, _queen_landing.y - global_position.y)
		var flight := (rise_speed + sqrt(rise_speed * rise_speed + 2.0 * QUEEN_POUNCE_GRAVITY * drop)) / QUEEN_POUNCE_GRAVITY
		velocity = Vector2((_queen_landing.x - global_position.x) / flight, -rise_speed)
	else:
		velocity.y = minf(380.0, velocity.y + QUEEN_POUNCE_GRAVITY * delta)
	move_in_mine()
	_combat_art(Pose.STRIKE)
	if not is_on_floor(): return

	var landing := _queen_landing
	global_position.x = landing.x
	_queen_landing = Vector2.INF
	_queen_airborne = false
	set_collision_mask_value(2, true)
	_arena_recovery_left = maxf(_arena_recovery_left, arena_recovery)
	_act_cd = maxf(_act_cd, arena_recovery)
	_step_pending = has_arena_opener()
	EnemyAttackCue.arena_burst(get_parent(), landing, EnemyAttackCue.ArenaBurst.SILK)
	WeaponVfx.play_motion(get_parent(), landing, Vector2.UP, WeaponVfx.Art.LANDING, QUEEN_LANDING_RADIUS * 2, 0.28)
	Fx.camera_shake(get_tree(), 4, 0.18)
	if player.global_position.distance_to(landing) < QUEEN_LANDING_RADIUS:
		var away := signf(player.global_position.x - landing.x)
		if player.take_ballistic_damage(roundi(28 * _arena_damage), 12.0, 3, Vector2(away * 160, -100),
			"织影蛛后 · 扑击", self, PlayerSide.Impact.NORMAL, Vector2.DOWN, WeaponVfx.Strike.WEB):
			restore_arena_health(roundi(max_hp * 0.06))
	if boss_phase >= 2 and arena_bounds.has_area():
		_leave_pounce_web(landing)
		_arm_arena_hazard(landing.x, 2)
	queue_redraw()


func _leave_pounce_web(at: Vector2) -> void:
	var world := tile_world
	var middle := world.world_to_tile(at - Vector2(0, 6))
	for offset in [-1,0,1]:
		var cell := middle + Vector2i(offset, 0)
		if world.get_tile(cell.x, cell.y) != TileWorld.T_EMPTY: continue
		world.set_tile(cell.x, cell.y, TileWorld.T_WEB)
		var fade := world.create_tween()
		fade.tween_interval(2.5)
		fade.tween_callback(func():
			if world.get_tile(cell.x, cell.y) == TileWorld.T_WEB:
				world.set_tile(cell.x, cell.y, TileWorld.T_EMPTY))


func _interrupt_attack() -> void:
	_close_cast = false
	_swing_left = 0
	_step_time = 0.0
	_step_pending = false
	if _queen_airborne: set_collision_mask_value(2, true)
	_queen_landing = Vector2.INF
	_queen_airborne = false
	_telegraph_t = 0.0
	_aim_locked = false
	_blink_pending = false
	_bat_windup = 0.0
	_bat_dive = 0.0
	_hop_attacking = false
	_strike_pose = 0.0
	if _lightning_t > 0.0 and arena_recovery > 0.0:
		_arena_storm_wait = maxf(_arena_storm_wait, 1.0)
	_lightning_t = 0.0
	_heal_target = null
	_shot_velocities.clear()
	if scavenger != null: scavenger.interrupt()
	if _cue != null: _cue.refresh(self)


func _combat_art(pose: int) -> void:
	if scavenger != null: return
	_spr.frame_coords = Vector2i(pose, clampi(boss_phase - 1, 0, _spr.vframes - 1))
	if not _arena_profile.is_empty():
		(_spr.material as ShaderMaterial).set_shader_parameter("phase_glow", 1.0 if pose in [Pose.LOCK,Pose.STRIKE,Pose.CHANNEL,Pose.COIL] else 0.08)
	_spr.rotation = 0.0
	_spr.scale = _rest_scale
	_spr.position = Vector2(0, _rest_y)
	if pose != Pose.HURT:
		if pose in [Pose.PREPARE, Pose.COIL, Pose.LOCK] or (pose == Pose.CHANNEL and _blink_pending):
			_animate_attack_weight(false)
		elif pose in [Pose.STRIKE, Pose.FOLLOW, Pose.SETTLE]:
			_animate_attack_weight(true)
		if pose <= Pose.WALK_C and not is_boss():
			_animate_gait()
		if kind == "slime" and pose == Pose.REST:
			var rise := sin(_anim_t*4.5)*0.048
			if _landing_rebound>0.0:
				var t := 1.0-_landing_rebound/0.20
				rise = -0.25*cos(t*TAU)*(1.0-t)
			_spr.scale = _rest_scale*Vector2(1.0-rise*.63,1.0+rise)
			_spr.position.y = roundf(_rest_y*(1.0+rise))
		if habit!=null: habit.pose(pose)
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


func _animate_gait() -> void:
	# Stay on the authored pose timeline. Only the visible sprite moves.
	var beat := _anim_t*PI*0.5
	var stride := clampf(absf(velocity.x)/70.0,0,1)
	var side := -1.0 if _spr.flip_h else 1.0
	match kind:
		"bat":
			_spr.position.y += roundf(2.5*sin(beat))
			_spr.rotation = clampf(velocity.y*0.002,-0.16,0.16)*side
		"crimson_warlock":
			_spr.position.y += roundf(2.0*sin(beat*0.35))
		"cave_spider":
			_spr.position.x += roundf(sin(beat*2.0)*1.5*stride)*side
			_spr.rotation = sin(beat)*0.055*stride
		"lava_golem", "abyss_shieldbearer":
			_spr.position.y -= roundf(2.0*absf(sin(beat))*stride)
			_spr.rotation = 0.07*cos(beat)*stride
		"shadow_assassin", "goblin_bomber", "skeleton", "sniper_skeleton":
			_spr.position.y -= roundf(absf(sin(beat))*stride)
			_spr.rotation = (0.08 if kind=="shadow_assassin" else 0.03)*stride*side
		"mimic":
			if not dormant_mimic:
				_spr.rotation = 0.038*sin(_anim_t*6.5)*side
		"spore_bomber":
			var pulse := 0.045*sin(_anim_t*4)
			_spr.scale = _rest_scale*Vector2(1-pulse,1+pulse)
			_spr.position.y = _rest_y*(1+pulse)


func _animate_attack_weight(release: bool) -> void:
	var weight := 0.0
	if release:
		var remaining := _bat_dive / 0.38 if _bat_dive > 0.0 else _strike_pose / strike_pose_time()
		weight = smoothstep(0.0, 0.68, remaining)
		if _queen_airborne: weight = 0.63 + 0.37 * smoothstep(-130.0, 220.0, velocity.y)
	elif _bat_windup > 0.0:
		weight = 1.0 - _bat_windup / EnemyAttackPattern.BAT_WINDUP
	elif _telegraph_t > 0.0:
		weight = 1.0 - _telegraph_t / _windup_total
	else:
		return
	if not release:
		weight = lerpf(0.23,1.0,smoothstep(0.0,0.76,weight))
	var poses: Array = ARENA_POSES[kind] if has_arena_opener() else ATTACK_POSES.get(kind, ATTACK_POSES.skeleton)
	var target: Vector3 = poses[1 if release else 0]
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
			_touch_spent = false
			_bat_dive = EnemyAttackPattern.BAT_DIVE_TIME
			_attack_sound(true)
	elif _bat_dive > 0.0:
		_bat_dive = maxf(0.0, _bat_dive - delta)
		velocity = _bat_heading * EnemyAttackPattern.BAT_DIVE_SPEED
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
	var arena := arena_bounds.has_area()
	match kind:
		"boss_warden":
			if arena: return 121.0 if boss_phase == 3 else (102.0 if boss_phase == 2 else 83.0)
			return 108.0 if boss_phase == 3 else (92.0 if boss_phase == 2 else 74.0)
		"mini_crimson_duke":
			if arena: return 131.0 if boss_phase == 2 else 109.0
			return 118.0 if boss_phase == 2 else 96.0
		"mini_spider_queen":
			if arena: return 125.0 if boss_phase == 2 else 99.0
			return 112.0 if boss_phase == 2 else 88.0
		"mini_fungal_colossus": return 77.0 if arena else 64.0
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
	if _phase_two_hp > 0:
		if boss_phase == 1 and hp <= 1: _enter_arena_final_form()
		return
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
		_shell_heal_t = 8.0 if arena_bounds.has_area() else 7.0
		_shell_heal_remainder = 0.0
		Fx.camera_shake(get_tree(), 5.0, 0.2)
		CombatReadout.objective(self, &"core")
		_spawn_arena_objectives("fungal_core", 3, Vector2(52, -6))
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
			_spawn_arena_objectives("shadow_totem", 4, Vector2(64, 0))
		elif boss_phase == 2 and hp_ratio <= WARDEN_THIRD_HP and (arena_recovery == 0.0 or _active_boss_nodes.is_empty()):
			_interrupt_attack()
			boss_phase = 3
			_arena_storm_wait = 0.72
			_arena_storm_intro = arena_bounds.has_area()
			_arena_storm_chain = false
			boss_event.emit(kind, "phase3")
			AudioManager.play_sfx_at("sfx_boss_roar", global_position, -0.5, 0.05)
			Fx.camera_shake(get_tree(), 6.5, 0.30)
		if boss_phase == 3 and player != null:
			_arena_storm_wait = maxf(0.0, _arena_storm_wait - delta)
			if _lightning_t > 0.0:
				_lightning_t -= delta
				if _lightning_t <= 0.0:
					if arena_bounds.has_area():
						var second := _arena_storm_chain
						_arena_storm_wait = 5.0 if second else 0.84
						_arena_storm_chain = not second
						if second:
							_arena_storm_intro = false
							_arena_recovery_left = WARDEN_STORM_REST
							_act_cd = maxf(_act_cd, WARDEN_STORM_REST + 0.20)
						EnemyAttackCue.arena_burst(get_parent(), _lightning_target,
							EnemyAttackCue.ArenaBurst.THUNDER_SECOND if second else EnemyAttackCue.ArenaBurst.THUNDER_FIRST)
					else:
						EnemyAttackCue.impact(get_parent(), _lightning_target, true)
					AudioManager.play_sfx_at(CombatFeedback.arena_strike(kind), _lightning_target, -4.0, 0.035, 600.0)
					if player.global_position.distance_to(_lightning_target) < EnemyAttackPattern.LIGHTNING_RADIUS:
						player.take_ballistic_damage(roundi(32 * _arena_damage), 16.0, 5, Vector2(0, -180), "深渊落雷", null, PlayerSide.Impact.NORMAL, Vector2.UP, WeaponVfx.Strike.STORM,0.0,false,combat_rank())
			elif (_arena_storm_wait <= 0.0 and _telegraph_t <= 0.0 and (_arena_recovery_left <= 0.0 or _arena_storm_intro) if arena_bounds.has_area() else randf() < delta * 0.42):
				_lightning_target = player.global_position
				_lightning_t = lightning_warning_time()
				AudioManager.play_sfx_at("sfx_storm_warning", _lightning_target, -4, 0.02)
				queue_redraw()


func _enter_arena_final_form() -> void:
	var destination := Vector2(arena_bounds.get_center().x, arena_bounds.end.y)
	var morph := FORM_MORPH.new()
	morph.begin(self, _spr, destination)
	_interrupt_attack()
	boss_phase = 2
	max_hp = _phase_two_hp
	hp = max_hp
	# Shed the old carapace and any statuses stored on it.
	armor_class = 0
	armor_dur = 0.0
	vulnerable_t = 0.0
	_stun_t = 0.0
	bleed_t = 0.0
	bleed_stacks = 0
	burn_t = 0.0
	toxin_t = 0.0
	powder_t = 0.0
	marked_t = 0.0
	pinned_t = 0.0
	airborne_t = 0.0
	velocity = Vector2.ZERO
	_has_pending_kb = false
	if is_instance_valid(duelist):
		duelist.dismiss()
		duelist = null
	_spr.hide()
	_cue.hide()
	for shot: Projectile in get_tree().get_nodes_in_group("arena_projectile"):
		if shot.shooter == self and not shot.from_player:
			shot.set_physics_process(false)
			shot.queue_free()
	for hazard in get_tree().get_nodes_in_group("arena_boss_hazard"):
		if hazard.caster == self:
			hazard.set_physics_process(false)
			hazard.queue_free()
	collision_layer = 0
	collision_mask = 0
	var fungal := kind == "mini_fungal_colossus"
	var form_script: Script = ROOTED_FORM if fungal else FINAL_FORM
	hit_radius = ROOTED_FORM.CORE_RADIUS if fungal else FINAL_FORM.CORE_RADIUS
	global_position = destination
	arena_form = form_script.new()
	add_child(arena_form)
	arena_form.awaken(self, _arena_profile.phase_two_texture)
	if kind == "boss_warden":
		_spawn_arena_objectives("shadow_totem", 3, Vector2(130, 0))
	boss_event.emit(kind, "phase2")
	queue_redraw()


func _spawn_arena_objectives(node_kind: String, health: int, spread: Vector2) -> void:
	var landmarks := arena_objectives
	if landmarks.is_empty():
		landmarks = PackedVector2Array([global_position + Vector2(-spread.x, spread.y), global_position + spread])
	for at in landmarks:
		_active_boss_nodes.append(ShootableProp.spawn_boss_node(get_parent(), at, node_kind, self, health))


func _tick_boss_healing(delta: float) -> void:
	if _shell_heal_t > 0.0:
		var rate := 32.0 if arena_bounds.has_area() else 22.0
		_shell_heal_remainder += rate * minf(delta, _shell_heal_t)
		var healed := floori(_shell_heal_remainder + 0.00001)
		hp = mini(max_hp, hp + healed)
		_shell_heal_remainder -= healed
		_shell_heal_t = maxf(0.0, _shell_heal_t - delta)
	elif kind == "boss_warden" and arena_bounds.has_area() and boss_phase == 2 and not _active_boss_nodes.is_empty():
		var allowance := floori(max_hp * WARDEN_SECOND_HP) - hp
		if allowance > 0 and _arena_restore_left > 0:
			_arena_restore_fraction += delta * 11.0
			var recovery := mini(allowance, floori(_arena_restore_fraction))
			_arena_restore_fraction -= recovery
			restore_arena_health(recovery, false)


func _update_arena_assault(delta: float, player: PlayerSide) -> bool:
	if is_instance_valid(_arena_assault): return true
	if player == null or boss_phase < 2: return false
	_arena_assault_clock = maxf(0.0, _arena_assault_clock - delta)
	if _arena_assault_clock > 0.0 and _arena_assault_phase >= boss_phase: return false
	if _arena_recovery_left > 0.0 or _telegraph_t > 0.0 or _queen_landing.is_finite(): return false
	if _arena_storm_reserved(): return false
	# The warden uses its first paired lightning before the final judgment sequence.
	if kind == "boss_warden" and boss_phase == 3 and _arena_assault_phase == 2 and _arena_storm_wait < 1.0:
		return false
	for field in get_tree().get_nodes_in_group("arena_boss_hazard"):
		if field.caster == self and field.remaining > 0.0: return false
	_interrupt_attack()
	_arena_assault_phase = boss_phase
	_arena_assault_clock = 19.0 if kind == "boss_warden" else 20.0
	_arena_assault = ARENA_ASSAULT.new()
	_arena_assault.start(self, player)
	return true


func end_arena_assault(recovery: float) -> void:
	_arena_assault = null
	_arena_recovery_left = maxf(_arena_recovery_left, recovery)
	_act_cd = maxf(_act_cd, recovery + 0.20)
	if kind == "boss_warden": _arena_storm_wait = maxf(_arena_storm_wait, recovery)


func restore_arena_health(amount: int, show_heal := true) -> void:
	var restored := mini(amount, mini(_arena_restore_left, max_hp - hp))
	if restored <= 0: return
	hp += restored
	_arena_restore_left -= restored
	if show_heal:
		if duelist != null and duelist.is_active_duelist():
			# Gothic crimson blood-siphon pixel wisps instead of ugly green fire-ring!
			var src := global_position + Vector2(float(duelist.facing) * 32.0, -34.0)
			preload("res://scripts/combat/combat_juice_vfx.gd").spawn_blood_siphon(get_parent(), src, global_position + Vector2(0.0, -44.0))
		else:
			Fx.float_text(get_parent(), global_position + Vector2(0, _rest_y), "+%d" % restored, Color("#b2e4b1"))
			preload("res://scripts/combat/combat_juice_vfx.gd").spawn_blood_siphon(get_parent(), global_position + Vector2(0.0, _rest_y + 12.0), global_position + Vector2(0.0, _rest_y - 12.0))


func _arm_arena_hazard(target_x: float, count: int) -> void:
	var width := 37.0 if kind == "mini_spider_queen" else (44.0 if kind == "mini_fungal_colossus" else 46.0)
	var ceiling: float = [34.0, 38.0, 42.0][depth_tier - 1]
	if kind == "boss_warden": ceiling = 45.0
	var min_x := arena_bounds.position.x + width
	var max_x := arena_bounds.end.x - width
	var target := clampf(target_x, min_x, max_x)
	var gap := width * 2.0 + 28.0
	var points := [target]
	for direction: int in [-1, 1]:
		if points.size() == count: break
		var x := target + gap * direction
		if x >= min_x and x <= max_x: points.append(x)
	if points.size() < count:
		var side := -1 if target > arena_bounds.get_center().x else 1
		var end := clampf(target + gap * points.size() * side, min_x, max_x)
		if absf(end - points.back()) >= gap * 0.85: points.append(end)
	for i in points.size():
		var hazard := ARENA_HAZARD.new()
		hazard.arm(self, Vector2(points[i], arena_bounds.end.y), width, roundi(ceiling * _arena_damage), i == 0)
	_arena_recovery_left = maxf(_arena_recovery_left, ARENA_HAZARD.MARK_TIME + 0.72)
	_act_cd = maxf(_act_cd, _arena_recovery_left + 0.14)


func _planned_volley(direction: Vector2, drift: PackedFloat32Array) -> PackedVector2Array:
	if not arena_bounds.has_area():
		return EnemyAttackPattern.velocities(kind, boss_phase, direction, drift)
	if kind == "mini_fungal_colossus":
		var spores := EnemyAttackPattern.velocities(kind, boss_phase, direction, drift)
		var crest := (direction + Vector2(0, -0.72)).normalized() * 208.0
		for angle: float in [-0.25, 0.25]: spores.append(crest.rotated(angle))
		if boss_phase >= 2:
			for angle: float in [-0.46, 0.0, 0.46]:
				spores.append(crest.rotated(angle) * 0.85)
		return spores
	var hard := boss_phase >= 2
	var count := 7 if not hard else 9
	var span := 0.92
	var speed := 235.0
	match kind:
		"mini_spider_queen":
			span = 1.35 if hard else 0.72
		"mini_crimson_duke":
			span = 1.22 if hard else 0.64
			speed = 295.0
		"boss_warden":
			count = 13 if boss_phase == 3 else (11 if hard else count)
			span = 1.68 if hard else 0.84
			speed = 270.0 if hard else 244.0
	var volley := PackedVector2Array()
	for i in count:
		volley.append(direction.rotated(lerpf(-span * 0.5, span * 0.5, float(i) / (count - 1))) * speed)
	if hard:
		for angle: float in [-0.33, 0.0, 0.33]:
			volley.append(direction.rotated(angle) * speed * 0.73)
	return volley


func _fire_ranged_pattern(pdir: Vector2, player: CharacterBody2D, planned := PackedVector2Array()) -> void:
	_strike_pose = strike_pose_time()
	_arena_recovery_left = maxf(_arena_recovery_left, arena_recovery)
	if arena_bounds.has_area():
		_act_cd = maxf(_act_cd, arena_recovery + 0.16)
		_arena_volleys += 1
		_step_pending = has_arena_opener()
		var ritual_rate := 3 if kind == "mini_spider_queen" or kind == "boss_warden" else 2
		var aim_for_cover := has_arena_opener() and kind in ["mini_fungal_colossus", "boss_warden"] \
			and player != null and ((player as PlayerSide).med_timer > 0.0 or player.global_position.y < global_position.y - 68.0)
		if player != null and _arena_volleys % (2 if aim_for_cover else ritual_rate) == 0:
			var zones := 1 if boss_phase == 1 else (2 if kind == "mini_spider_queen" else 3)
			var mark_x := player.global_position.x + clampf(player.velocity.x * 0.18, -28.0, 28.0)
			_arm_arena_hazard(mark_x, zones)
		if kind == "mini_fungal_colossus":
			EnemyAttackCue.arena_burst(get_parent(), global_position + muzzle_offset(pdir), EnemyAttackCue.ArenaBurst.SPORE)
		elif kind == "mini_crimson_duke":
			EnemyAttackCue.arena_burst(get_parent(), global_position + muzzle_offset(pdir), EnemyAttackCue.ArenaBurst.CRESCENT, pdir)
	var velocities := planned
	if velocities.is_empty():
		var drift := EnemyAttackPattern.spore_offsets() if kind == "mini_fungal_colossus" else PackedFloat32Array()
		velocities = _planned_volley(pdir, drift)
	_attack_sound(true)
	if kind == "lava_golem" and visible: Fx.camera_shake(get_tree(), 1.6, 0.09)
	for shot_velocity in velocities:
		var at := global_position + muzzle_offset(shot_velocity)
		match kind:
			"goblin_bomber":
				var bomb := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 18, 160.0, Color("#ff8a65"), false, 0, 0, false, 2, 10.0, 0.0, EnemyAttackPattern.gravity_scale(kind), 36.0)
				if habit!=null: bomb.shooter = self
				bomb.hit_cause = _display_name()
				bomb.from_mob = not is_boss()
				bomb.attack_rank = combat_rank()
				bomb.flight = Projectile.Flight.BOMB
			"cave_spider", "mini_spider_queen":
				var queen := kind == "mini_spider_queen"
				var web := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, roundi(16 * _arena_damage) if queen else 10, 110.0 if queen else 60.0, Color("#cfa8f5"), false, 0, 0, false, 3 if queen else 1, 10.0 if queen else 4.0, 0.0)
				web.from_mob = not is_boss()
				web.attack_rank = combat_rank()
				if habit!=null: web.shooter = self
				web.hit_cause = "织影蛛后 · 缠丝" if queen else "织网洞蛛 · 吐丝"
				if queen and arena_bounds.has_area():
					web.mark_arena_shot(self, roundi(max_hp * 0.018))
					web.final_form_trail = true
				web.strike = WeaponVfx.Strike.WEB
				web.flight = Projectile.Flight.WEB
				web.is_web_slow = true
			"sniper_skeleton":
				var bolt := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 26, 175.0, Color("#ff5c6c"), false, 0, 0, false, 4, 16.0, 0.0)
				if habit!=null: bolt.shooter = self
				bolt.hit_cause = _display_name()
				bolt.from_mob = not is_boss()
				bolt.attack_rank = combat_rank()
				bolt.flight = Projectile.Flight.BOLT
			"lava_golem":
				var cinder := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 28, 220.0, Color("#ff7043"), false, 0, 0, true, 4, 18.0, 0.0)
				if habit!=null: cinder.shooter = self
				cinder.hit_cause = _display_name()
				cinder.from_mob = not is_boss()
				cinder.attack_rank = combat_rank()
				cinder.strike = WeaponVfx.Strike.HEW
				cinder.flight = Projectile.Flight.CINDER
			"mini_fungal_colossus":
				var spore := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, roundi(22 * _arena_damage), 140.0, Color("#6ee08a"), false, 0, 0, false, 3, 12.0, 0.0, EnemyAttackPattern.gravity_scale(kind))
				spore.from_mob = not is_boss()
				spore.attack_rank = combat_rank()
				spore.hit_cause = "腐菌巨像 · 孢雨"
				if arena_bounds.has_area():
					spore.mark_arena_shot(self)
					spore.blocked_by_arena_platform = true
					spore.fungal_spore = Projectile.FungalSpore.RAIN
				spore.strike = WeaponVfx.Strike.SPORE
				spore.flight = Projectile.Flight.SPORE
			"crimson_warlock":
				var orb := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 22, 110.0, Color("#ff5c6c"), false, 0, 0, false, 4, 12.0, 0.0)
				if habit!=null: orb.shooter = self
				orb.hit_cause = _display_name()
				orb.from_mob = not is_boss()
				orb.attack_rank = combat_rank()
				orb.flight = Projectile.Flight.SPELL
				orb.is_homing = true
				orb.prey = player
				orb.strike = WeaponVfx.Strike.HEX
				_heal_nearby_ally()
			"mini_crimson_duke":
				var crescent := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, roundi(26 * _arena_damage), 170.0, Color("#ff5c6c"), false, 0, 0, true, 5, 16.0, 0.0)
				crescent.from_mob = not is_boss()
				crescent.attack_rank = combat_rank()
				crescent.hit_cause = "猩红大公爵 · 血月剑气"
				if arena_bounds.has_area():
					crescent.mark_arena_shot(self, roundi(max_hp * 0.028))
					crescent.final_form_trail = true
				crescent.strike = WeaponVfx.Strike.ROSE
			"boss_warden":
				var blade := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, roundi(25 * _arena_damage), 175.0, Color("#f5cb8e"), false, 0, 0, true, 5, 16.0, 0.0)
				blade.from_mob = not is_boss()
				blade.attack_rank = combat_rank()
				blade.hit_cause = "深渊守坛骑士 · 符文剑阵"
				if arena_bounds.has_area():
					blade.mark_arena_shot(self)
					blade.final_form_trail = true
				blade.strike = WeaponVfx.Strike.RUNE
				blade.flight = Projectile.Flight.RUNE
			_:
				var shot := Projectile.spawn(get_parent(), tile_world, at, shot_velocity, 16, 150.0, Color("#ded5d8"), false, 0, 0, false, 3, 10.0, 0.0)
				if habit!=null: shot.shooter = self
				shot.hit_cause = _display_name()
				shot.from_mob = not is_boss()
				shot.attack_rank = combat_rank()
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
	var weakest: CaveEnemy
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var ally := node as CaveEnemy
		if ally==null or not _can_mend(ally): continue
		if weakest==null or ally.hp*weakest.max_hp < weakest.hp*ally.max_hp: weakest = ally
	return weakest


func _can_mend(ally: CaveEnemy) -> bool:
	return ally != self and ally.crew==crew and ally.tile_world == tile_world and ally.hp > 0 and ally.hp < ally.max_hp \
		and not ally.is_queued_for_deletion() and global_position.distance_to(ally.global_position) < EnemyAttackPattern.HEAL_REACH \
		and (tile_world==null or tile_world.can_reach_enemy(global_position-Vector2(0,14),ally))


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
	if not is_instance_valid(_observer): _observer = get_tree().get_first_node_in_group("player") as PlayerSide
	_fuse_t = duration
	AudioManager.play_sfx_at("sfx_spore_fuse",global_position,-6.5,.045,295.0)


func _trigger_spore_self_destruct() -> void:
	hp = 0
	EnemyAttackCue.impact(get_parent(), global_position, false)
	AudioManager.play_sfx_at("sfx_spore_burst", global_position, -3.5, 0.05)
	if visible: Fx.camera_shake(get_tree(), 1.6, 0.09)
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Node2D).global_position.distance_to(global_position) <= EnemyAttackPattern.FUSE_RADIUS:
			if tile_world!=null and tile_world.sight!=null and tile_world.first_wall(global_position-Vector2(0,8),p.global_position-Vector2(0,14))!=TileWorld.NO_WALL: continue
			var landed: bool = p.call("take_ballistic_damage", contact_dmg, 16.0, 3, Vector2(0, -160), _display_name(), null, PlayerSide.Impact.NORMAL, (p as Node2D).global_position.direction_to(global_position), WeaponVfx.Strike.PLAIN, 0.0, true, combat_rank())
			if landed: GameState.poison_time = maxf(GameState.poison_time, 15.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and is_instance_valid(e) and (e as Node2D).global_position.distance_to(global_position) <= 58.0:
			if e is CaveEnemy:
				if tile_world!=null and tile_world.sight!=null and not tile_world.can_reach_enemy(global_position-Vector2(0,8),e): continue
				e.crossfire(42,18.0,3,Vector2(0,-120))
				if e.kind=="spore_bomber" and e.hp>0 and e._fuse_t<=0:
					e._wild_death = true
					e._start_fuse(EnemyAttackPattern.FUSE_TIME)
			elif e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", 42, 18.0, 3, Vector2(0, -120), false, false)
	_die(true)


func _draw() -> void:
	if dormant_mimic or _rupturing or is_instance_valid(arena_form) or (duelist != null and duelist.is_active_duelist()):
		return
	if _bat_dive > 0.0:
		var tail := -_bat_heading*minf(24.0,_bat_dive*165)
		for dy in [-5,3]:
			var wing := Vector2(0,_rest_y+dy)
			draw_line(wing,wing+tail,Color("#cf90f583"),1.5)
	var bw: float = 34.0 if is_boss() else 18.0
	var y_off := combat_bar_height()
	if not arena_bounds.has_area() and (hp < max_hp or is_boss()):
		var rank := combat_rank()
		var tint: Color = ItemDB.get_rarity_info(rank).color
		for i in rank:
			var dot := Rect2(-bw*0.5-5-(i/3)*3,y_off+4-(i%3)*3,2,2)
			draw_rect(dot.grow(1),Color("#17131e"))
			draw_rect(dot,tint)
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 1.0, bw + 2.0, 4.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off, bw * ratio, 2.0), Color("#ba2d42"))
	# During an opening the badge counts down on the HUD. A full bar here
	# would falsely imply that the enemy has already recovered its poise.
	if vulnerable_t <= 0.0 and (poise < max_poise or is_boss()):
		var pratio := clampf(poise / maxf(1.0,max_poise),0.0,1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off + 3.0, bw + 2.0, 3.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off + 3.0, roundf(bw * pratio), 2.0), Color("#dba948"))
	if armor_class > 0 and armor_dur > 0.0 and (armor_dur < max_armor_dur or hp < max_hp or is_boss()):
		var aratio: float = clampf(armor_dur / maxf(1.0, max_armor_dur), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 5.0, bw + 2.0, 3.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off - 4.0, bw * aratio, 1.5), Color("#49a6bf"))


func melee_target(from: Vector2, height := 16.0) -> Vector2:
	if is_instance_valid(arena_form): return arena_form.core_near(from)
	return global_position - Vector2(0, height)


func closest_projectile_point(start: Vector2, end: Vector2, padding: float) -> Vector2:
	if is_instance_valid(arena_form):
		return Geometry2D.get_closest_point_to_segment(arena_form.core_near(end),start,end)
	if _arena_body_height <= 0.0:
		return Geometry2D.get_closest_point_to_segment(global_position - Vector2(0,hit_radius*0.7),start,end)
	var center := global_position - Vector2(0,_arena_body_height * 0.48)
	var extent := Vector2(hit_radius + padding,_arena_body_height * 0.57 + padding)
	return center + Geometry2D.get_closest_point_to_segment(Vector2.ZERO,(start-center)/extent,(end-center)/extent)*extent


func projectile_reaches(at: Vector2, padding: float) -> bool:
	if is_instance_valid(arena_form): return arena_form.projectile_reaches(at, padding)
	if _arena_body_height <= 0.0:
		return at.distance_to(global_position - Vector2(0, hit_radius * 0.7)) <= hit_radius + padding
	var center := global_position - Vector2(0, _arena_body_height * 0.48)
	var extent := Vector2(hit_radius + padding, _arena_body_height * 0.57 + padding)
	return ((at - center) / extent).length_squared() <= 1.0


func combat_bar_height() -> float:
	if scavenger != null: return -47.0
	return _spr.position.y - _spr.get_rect().size.y * _spr.scale.y * 0.5 - 4.0


## Insertion order determines the two most actionable marks over this target.
func combat_conditions() -> Dictionary:
	# Active duelist renders cinematic in-world status cues (chest execution lozenge, blood mist, Boss HUD posture bar).
	if duelist != null and bool(duelist.is_active_duelist()):
		return {}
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
	if scavenger != null: return scavenger.title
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
		burst = _damage_through_ward(burst)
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


func opening_duration() -> float:
	return 1.85 if is_boss() else (1.65 if mob_weight >= 2 else 1.45)


func opening_fraction() -> float:
	return clampf(vulnerable_t / opening_duration(),0.0,1.0)


func apply_poise_damage(p_dmg: float, kb_vec: Vector2 = Vector2.ZERO) -> bool:
	if is_instance_valid(arena_form): return false
	if hp <= 0 or vulnerable_t > 0.0 or p_dmg <= 0.0:
		return false
	_poise_regen_delay = 3.2
	poise = maxf(0.0, poise - p_dmg)
	if poise <= 0.0:
		vulnerable_t = opening_duration()
		_interrupt_attack()
		if kb_vec != Vector2.ZERO:
			velocity = kb_vec * 0.45
		return true
	return false


func _damage_through_ward(damage: int) -> int:
	if _phase_two_hp > 0:
		return mini(damage, maxi(0, hp - 1)) if boss_phase == 1 else damage
	# Keep the final third sealed until both totems fall.
	if kind != "boss_warden" or not arena_bounds.has_area() or boss_phase >= 3:
		return damage
	var limit := WARDEN_SECOND_HP if boss_phase == 1 else WARDEN_THIRD_HP
	return mini(damage, maxi(0, hp - floori(max_hp * limit)))


func take_ballistic_hit(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2, is_crit: bool = false, trigger_lifesteal: bool = true) -> void:
	take_combat_hit(raw_dmg, armor_dmg, pen_level, knock_vec, is_crit, trigger_lifesteal, 18.0, false, 2.4)


func take_combat_hit(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2,
		is_crit: bool = false, trigger_lifesteal: bool = true, poise_dmg: float = 18.0,
		from_melee: bool = false, shake_base: float = 2.6, gear: ItemInstance = null, spent_round := {}, strike := WeaponVfx.Strike.PLAIN,
		impact_at := Vector2.INF) -> Dictionary:
	if hp <= 0:
		return {"outcome": "dead", "killed": false, "executed": false}
	if is_instance_valid(arena_form) and not arena_form.can_take_damage():
		AudioManager.play_sfx(CombatFeedback.arena_contact(kind, true, false), -6.5, 0.035, 110)
		return {"outcome": "block", "killed": false, "executed": false}
	dormant_mimic = false
	alert_timer = 8.0

	# 破绽与跨武器状态引爆联动！
	var is_execution: bool = false
	var eff_pen: int = pen_level
	var status_scale := 1.0
	if duelist != null and duelist.is_active_duelist():
		var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
		status_scale *= duelist.on_hit_received(hunter, raw_dmg, poise_dmg >= 28.0 or is_crit)
	var crit_in: bool = is_crit
	if gear == null and from_melee and trigger_lifesteal: gear = GameState.equip_slots.primary
	var eff_poise: float = poise_dmg
	if gear != null: eff_poise *= 1 + (gear.bonus("poise") + (20 if gear.bonus("breaker") > 0 else 0)) * 0.01

	# 1. 【猎手标记】近战引爆：+30% 伤害、+40% 削韧
	if from_melee and marked_t > 0.0:
		marked_t = 0.0
		status_scale *= 1.30
		eff_poise *= 1.40

	# 2. 【钉墙定身】近战引爆：必定背刺暴击 ×1.55
	if from_melee and pinned_t > 0.0:
		crit_in = true
		status_scale *= 1.55

	# 3. 【浮空连射】远程引爆：空中追射 +50% 伤害并延续滞空！
	if not from_melee and airborne_t > 0.0:
		status_scale *= 1.50
		airborne_t = minf(0.85, airborne_t + 0.22)
		velocity.y = minf(velocity.y, -95.0)

	# 4. 【破绽】近战自动处决 / 远程弱点必暴
	if vulnerable_t > 0.0:
		crit_in = true
		if from_melee:
			is_execution = true
			status_scale *= 1.75
			eff_pen += 2
			vulnerable_t = 0.0
			poise = max_poise
		else:
			status_scale *= 1.35
			eff_pen += 1

	# 5. 【火药附着】近战引爆：范围黑火药爆轰！
	var detonate_powder: bool = (from_melee and powder_t > 0.0)
	var blast_bonus := maxi(_powder_bonus,gear.bonus("powder") if gear != null else 0)
	var blast_scale := 1.0 + blast_bonus * 0.01
	if detonate_powder:
		_powder_bonus = 0
		powder_t = 0.0
		status_scale *= 1.45
		eff_poise += 28.0

	var tier := ItemDB.get_item_rarity(gear.def_id) if gear != null else 0
	# Keep the mark + powder combo intact, but cap overlapping vulnerability effects.
	if _stun_t > 0.0 and not is_execution: status_scale *= 1.35
	var dmg_in := float(raw_dmg) * (1.0 if is_boss() else 0.90) * minf(status_scale,2.25)
	var res := ItemDB.ranked_hit(dmg_in,armor_dmg,eff_pen,armor_class,armor_dur,max_armor_dur,tier,combat_rank())
	var final_dmg: int = int(res["flesh_dmg"])
	var out_str: String = str(res["outcome"])

	# Abyss Shieldbearer frontal 80% block (unless stunned, vulnerable, or hit from behind!)
	var front_shielded: bool = false
	var caught := false
	if scavenger!=null and not is_execution:
		var reduction: float = scavenger.catch_front_hit(knock_vec)
		if reduction>0:
			front_shielded = true
			caught = true
			final_dmg = maxi(1,roundi(final_dmg*(1.0-reduction)))
			out_str = "block"
	if kind == "abyss_shieldbearer" and _stun_t <= 0.0 and vulnerable_t <= 0.0 and not is_execution and armor_dur > 0.0:
		var facing_dir: float = -1.0 if _spr.flip_h else 1.0
		if signf(knock_vec.x) != facing_dir and absf(knock_vec.x) > 5.0:
			final_dmg = maxi(1, int(round(float(final_dmg) * 0.20)))
			out_str = "block"
			front_shielded = true
	# Boss protective mechanics (Fungal Shell 70% DR / Warden Shadow Totems 50% DR)
	if _shell_heal_t > 0.0:
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.30)))
	elif kind == "boss_warden" and not _active_boss_nodes.is_empty() \
			and (not is_instance_valid(arena_form) or arena_form.opening_left() <= 0.0):
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.50)))
	if is_instance_valid(_arena_assault):
		final_dmg = maxi(1, roundi(final_dmg * 0.73))
	if is_instance_valid(arena_form):
		if arena_form.opening_left() > 0.0:
			final_dmg = maxi(1, roundi(final_dmg * (1.55 if from_melee else 1.20)))
		else:
			final_dmg = maxi(1, roundi(final_dmg * 0.36))
			out_str = "block"

	var armor_broken: bool = false
	if armor_dur > 0.0:
		armor_dur = maxf(0.0, armor_dur - float(res["armor_wear"]))
		if armor_dur <= 0.0:
			armor_broken = true
			_stun_t = maxf(_stun_t, 0.85)
			_interrupt_attack()
			poise = 0.0

	# 韧性削减与体型硬直判定（被护甲完全弹开时韧性削减减半；剑客决斗态由架势条管理破防）
	var poise_broken: bool = false
	var duelist_live: bool = duelist != null and bool(duelist.is_active_duelist())
	if not is_execution and not duelist_live:
		var p_mult: float = 0.35 if front_shielded else (0.50 if out_str == "block" else (1.35 if armor_broken else 1.0))
		poise_broken = apply_poise_damage(eff_poise * p_mult, knock_vec)
		if not poise_broken and out_str != "block":
			# 轻型怪任意命中都会产生小硬直并打断起手（自爆虫引线已点燃时除外）
			if mob_weight == 0 and not (kind == "spore_bomber" and _fuse_t > 0.0):
				_flinch_t = maxf(_flinch_t, 0.15)
				_interrupt_attack()
			elif mob_weight == 1 and poise_dmg >= 34.0 and _telegraph_t <= 0.0:
				_flinch_t = maxf(_flinch_t, 0.12)

	final_dmg = _damage_through_ward(maxi(1, final_dmg))
	if habit!=null:
		var frontal := knock_vec.x * (-1 if _spr.flip_h else 1) < -5
		final_dmg = habit.intercept(final_dmg,is_execution,frontal)
	if final_dmg == 0: out_str = "block"
	var health_lost := mini(hp,final_dmg)
	hp -= final_dmg
	_hurt_flash = 0.055
	_hit_recoil = signf(knock_vec.x) * (3.0 if strike != WeaponVfx.Strike.PLAIN else 1.0)
	var kb_scale: float = 0.16 if mob_weight == 3 else (0.24 if mob_weight == 2 else (0.58 if mob_weight == 1 else 0.95))
	if out_str == "block":
		kb_scale *= 0.35
	elif is_execution or hp <= 0:
		kb_scale *= 1.35
	var applied_kb: Vector2 = knock_vec * kb_scale
	_last_hit_vel = knock_vec
	_wild_knockback = _wild_hit
	if absf(applied_kb.x) >= 95.0:
		_knockback_t = 0.28
	if hp > 0 and not is_instance_valid(arena_form):
		_combat_art(6)
	if duelist_live and duelist.has_super_armor():
		pass
	elif _hitstop_t > 0.0:
		_pending_kb_vel = applied_kb
		_has_pending_kb = true
	else:
		velocity = applied_kb

	if hp > 0 and gear != null and trigger_lifesteal:
		toxin_t = maxf(toxin_t,gear.bonus("poison"))
		burn_t = maxf(burn_t,float(ItemDB.get_item(gear.def_id).get("burn_seconds",0.0)))
	var will_die: bool = (hp <= 0)
	if will_die: _wild_death = _wild_hit
	if scavenger != null: scavenger.struck(_wild_hit)
	var contact := global_position + Vector2(0, -16)
	if is_instance_valid(arena_form):
		var source := impact_at if impact_at.is_finite() else global_position - Vector2(signf(knock_vec.x) * 85.0, 24.0)
		contact = arena_form.core_near(source)
	var hit_dir: Vector2 = knock_vec.normalized() if knock_vec.length_squared() > 0.01 else Vector2.RIGHT
	if out_str == "block" or front_shielded:
		PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, contact, -hit_dir, 6)
	else:
		PhysicsFx.spawn_hit_gore(get_parent(), tile_world, contact, hit_dir, kind, 8 if will_die else 5)
	if armor_broken:
		if not _wild_hit: CombatReadout.trigger_trait(self,gear,"breaker")
		PhysicsFx.spawn_armor_shards(get_parent(), tile_world, global_position + Vector2(0, -18), 9)
	if strike != WeaponVfx.Strike.PLAIN and not is_instance_valid(arena_form): contact -= hit_dir * minf(7.0, hit_radius * 0.35)
	if _wild_hit:
		AudioManager.play_sfx_at("sfx_armor_graze" if armor_broken or out_str=="block" else "sfx_hit",contact,-8.0,.08,380)
	else:
		CombatFeedback.emit_hit_result(get_parent(), get_tree(), contact, hit_dir,
			out_str, final_dmg, crit_in, is_execution, armor_broken, poise_broken, will_die, shake_base, self, strike, from_melee and poise_dmg >= 38.0)

	if detonate_powder and get_parent() != null:
		CombatReadout.trigger_trait(self,gear,"powder")
		AudioManager.play_sfx_at("sfx_explosion", global_position, -3.5, 0.08, 520.0)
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

	if trigger_lifesteal and final_dmg > 0:
		var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pnodes.is_empty():
			var player := pnodes[0] as PlayerSide
			player.on_dealt_damage_to_enemy(health_lost,gear.def_id if gear != null else "")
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

	if will_die: _die()
	return {"outcome": out_str, "killed": will_die, "executed": is_execution, "caught":caught}


func can_split() -> bool:
	# The rescue bridge teaches one fight before the inventory and gate interactions.
	return kind == "slime" and not is_split_child and (tile_world == null or not tile_world.viaduct)


func _die(dispersed := false) -> void:
	if is_queued_for_deletion(): return
	if not dispersed and _fuse_t<=0 and (kind=="spore_bomber" or (habit!=null and habit.fungal())):
		if _rupturing: return
		_rupturing = true
		remove_from_group("enemy")
		velocity = Vector2.ZERO
		collision_layer = 0
		collision_mask = 0
		_interrupt_attack()
		_start_fuse(EnemyAttackPattern.RUPTURE_TIME)
		_combat_art(Pose.CHANNEL)
		return
	if habit!=null: habit.fallen(not _wild_death)
	if scavenger != null:
		scavenger.fall()
		queue_free()
		return
	if is_instance_valid(duelist):
		duelist.dismiss()
		duelist = null
	for nd in _active_boss_nodes:
		if is_instance_valid(nd): nd.queue_free()
	_active_boss_nodes.clear()
	var is_big: bool = is_boss()
	if not dispersed:
		var die_sfx := "sfx_arena_fall" if is_big else ("sfx_mob_slime" if kind == "slime" else ("sfx_crate_smash" if kind in ["skeleton", "sniper_skeleton", "lava_golem", "abyss_shieldbearer"] else "sfx_mob_die"))
		AudioManager.play_sfx_at(die_sfx, global_position, -4.0 if is_big else -4.5,
			0.04 if is_big else 0.10, 760.0 if is_big else 420.0)
		Fx.play_vfx(get_parent(), "dark-explosion" if is_big else "poof", global_position + Vector2(0, -16), 0.52 if is_big else 0.42)
		if is_instance_valid(arena_form):
			arena_form.dissolve()
		else:
			_spawn_death_ragdoll_fx()
	if _wild_death:
		queue_free()
		return
	GameState.record_quest_progress("kill_mobs", 1)
	GameState.record_quest_progress("kill:" + kind, 1)
	if is_big:
		boss_event.emit(kind, "death")
		GameState.record_quest_progress("kill_boss", 1)
	# Slime splits into 2 mini-slimes on death!
	if can_split() and randf() < 0.45 and get_parent() != null:
		for ox in [-10.0, 10.0]:
			var child := CaveEnemy.new()
			child.tile_world = tile_world
			child.kind = "slime"
			child.depth_tier = depth_tier
			child.is_split_child = true
			child.position = global_position + Vector2(ox, -4.0)
			get_parent().add_child(child)
	killed.emit(kind, global_position)
	GameState.discover_mob(kind)
	if RaidRoutes.BOSS_OPEN_DAY.has(kind):
		GameState.finale.kills[kind] = true
		GameState.raid_run_buffs.get_or_add("journal_bosses",{})[kind] = true
		if GameState.seen_ending: GameState.raid_run_buffs.get_or_add("tour_kills",{})[kind] = true
	queue_free()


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
