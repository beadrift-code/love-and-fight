class_name CaveEnemy
extends CharacterBody2D
## 地下生态怪物库 (12 种常规怪 + 4 大多阶段区域/终极 Boss)：
## - 浅层(4)：bat, slime(死亡分裂), goblin_bomber(投弹手), cave_spider(减速蛛网)
## - 中层(4)：skeleton, mimic, spore_bomber(自爆孢子虫), sniper_skeleton(红线狙击弩手)
## - 深层(4)：shadow_assassin(潜行闪现背刺), abyss_shieldbearer(正面大盾80%减伤), crimson_warlock(追踪暗影球+治疗同伴), lava_golem(砸地冲击波)
## - 4 大 Boss：mini_spider_queen(2阶), mini_fungal_colossus(2阶缩壳菌核), mini_crimson_duke(2阶瞬移居合), boss_warden(3阶图腾+落雷)

signal killed(kind: String, pos: Vector2)

const BOSS_KINDS: Array[String] = ["mini_spider_queen", "mini_fungal_colossus", "mini_crimson_duke", "boss_warden"]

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

var _spr: Sprite2D = null
var _base_tint: Color = Color.WHITE
var _anim_t: float = 0.0
var _act_cd: float = 0.0
var _telegraph_t: float = 0.0
var _hurt_flash: float = 0.0
var _stun_t: float = 0.0
var _patrol_dir: int = 1
var _fuse_t: float = 0.0
var _aim_line_end: Vector2 = Vector2.ZERO
var _shell_heal_t: float = 0.0
var _active_boss_nodes: Array[Node] = []
var _lightning_t: float = 0.0
var _lightning_target: Vector2 = Vector2.ZERO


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
	_telegraph_t = 0.0
	velocity.x = 0.0
	Fx.float_text(get_parent(), global_position + Vector2(0, -28), "眩晕破防 %.1fs!" % dur, Color("#fae078"))


func on_boss_node_destroyed(node_ref: Node) -> void:
	_active_boss_nodes.erase(node_ref)
	if kind == "mini_fungal_colossus" and _active_boss_nodes.is_empty() and _shell_heal_t > 0.0:
		_shell_heal_t = 0.0
		apply_stun(3.0)
		Fx.float_text(get_parent(), global_position + Vector2(0, -34), "★ 菌核全毁！打断回血进入虚弱！", Color("#6ee08a"))
	elif kind == "boss_warden" and _active_boss_nodes.is_empty():
		apply_stun(2.2)
		Fx.float_text(get_parent(), global_position + Vector2(0, -40), "★ 暗影图腾已破！减伤解除！", Color("#6ee08a"))


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 8
	collision_mask = 1 | 2

	_spr = Sprite2D.new()
	_spr.hframes = 4
	_spr.vframes = 1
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
			_spr.texture = load("res://assets/sprites/monsters/mob_bat.png") as Texture2D
			_spr.position = Vector2(0, -14); collision_mask = 1
		"slime":
			max_hp = int((24.0 if is_split_child else 52.0) * hp_mult); contact_dmg = 13 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 24); attack_pen = mini(5, depth_tier + 1)
			hit_radius = 10.0 if is_split_child else 13.0; shape.size = Vector2(16, 14)
			_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
			if is_split_child: _spr.scale = Vector2(0.7, 0.7)
			_spr.position = Vector2(0, -15)
		"goblin_bomber":
			max_hp = int(46.0 * hp_mult); contact_dmg = 11 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 20); attack_pen = mini(5, depth_tier + 1)
			hit_radius = 14.0; shape.size = Vector2(14, 24)
			_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
			_base_tint = Color("#6ee08a"); _spr.scale = Vector2(0.82, 0.82); _spr.position = Vector2(0, -20)
		"cave_spider":
			max_hp = int(44.0 * hp_mult); contact_dmg = 12 + dmg_bonus
			armor_class = mini(4, arm_bonus); max_armor_dur = float(armor_class * 18); attack_pen = mini(5, depth_tier)
			hit_radius = 13.0; shape.size = Vector2(16, 14)
			_spr.texture = load("res://assets/sprites/monsters/mob_mimic.png") as Texture2D
			_base_tint = Color("#cfa8f5"); _spr.scale = Vector2(0.85, 0.75); _spr.position = Vector2(0, -12)
		"skeleton":
			max_hp = int(68.0 * hp_mult); armor_class = mini(5, 1 + arm_bonus); max_armor_dur = 42.0 + float(arm_bonus * 24)
			contact_dmg = 17 + dmg_bonus; attack_pen = mini(5, 1 + depth_tier)
			hit_radius = 16.0; shape.size = Vector2(14, 32)
			_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
			_spr.position = Vector2(0, -24)
		"mimic":
			max_hp = int(96.0 * hp_mult); armor_class = mini(5, 2 + arm_bonus); max_armor_dur = 52.0 + float(arm_bonus * 25)
			contact_dmg = 24 + dmg_bonus; attack_pen = mini(5, 2 + depth_tier)
			hit_radius = 15.0; dormant_mimic = true; shape.size = Vector2(18, 18)
			_spr.texture = load("res://assets/sprites/monsters/mob_mimic.png") as Texture2D
			_spr.position = Vector2(0, -15)
		"spore_bomber":
			max_hp = int(56.0 * hp_mult); armor_class = mini(4, arm_bonus); max_armor_dur = 25.0
			contact_dmg = 30 + dmg_bonus; attack_pen = 3
			hit_radius = 14.0; shape.size = Vector2(16, 16)
			_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
			_base_tint = Color("#b980f0"); _spr.position = Vector2(0, -15)
		"sniper_skeleton":
			max_hp = int(58.0 * hp_mult); armor_class = mini(5, 1 + arm_bonus); max_armor_dur = 35.0
			contact_dmg = 15 + dmg_bonus; attack_pen = mini(5, 2 + depth_tier)
			hit_radius = 15.0; shape.size = Vector2(14, 30)
			_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
			_base_tint = Color("#49a6bf"); _spr.position = Vector2(0, -24)
		"shadow_assassin":
			max_hp = int(78.0 * hp_mult); armor_class = 3; max_armor_dur = 55.0
			contact_dmg = 28 + dmg_bonus; attack_pen = 4
			hit_radius = 15.0; shape.size = Vector2(14, 30)
			_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
			_base_tint = Color(0.55, 0.35, 0.78, 0.65); _spr.position = Vector2(0, -24)
		"abyss_shieldbearer":
			max_hp = int(115.0 * hp_mult); armor_class = 5; max_armor_dur = 110.0
			contact_dmg = 24 + dmg_bonus; attack_pen = 4
			hit_radius = 17.0; shape.size = Vector2(18, 34)
			_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
			_base_tint = Color("#fae078"); _spr.scale = Vector2(1.18, 1.12); _spr.position = Vector2(0, -26)
		"crimson_warlock":
			max_hp = int(84.0 * hp_mult); armor_class = 3; max_armor_dur = 60.0
			contact_dmg = 20 + dmg_bonus; attack_pen = 4
			hit_radius = 15.0; shape.size = Vector2(16, 26); collision_mask = 1
			_spr.texture = load("res://assets/sprites/monsters/mob_bat.png") as Texture2D
			_base_tint = Color("#ff5c6c"); _spr.scale = Vector2(1.35, 1.35); _spr.position = Vector2(0, -18)
		"lava_golem":
			max_hp = int(145.0 * hp_mult); armor_class = 5; max_armor_dur = 135.0
			contact_dmg = 34 + dmg_bonus; attack_pen = 5
			hit_radius = 20.0; shape.size = Vector2(22, 36)
			_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
			_base_tint = Color("#ff7043"); _spr.scale = Vector2(1.45, 1.45); _spr.position = Vector2(0, -22)
		"mini_spider_queen":
			max_hp = 260; armor_class = 2; max_armor_dur = 65.0; contact_dmg = 22; attack_pen = 3
			hit_radius = 20.0; shape.size = Vector2(22, 24)
			_spr.texture = load("res://assets/sprites/monsters/mob_mimic.png") as Texture2D
			_base_tint = Color("#cfa8f5"); _spr.scale = Vector2(1.30, 1.30); _spr.position = Vector2(0, -18)
		"mini_fungal_colossus":
			max_hp = 420; armor_class = 3; max_armor_dur = 100.0; contact_dmg = 28; attack_pen = 4
			hit_radius = 22.0; shape.size = Vector2(24, 38)
			_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
			_base_tint = Color("#49a6bf"); _spr.scale = Vector2(1.55, 1.55); _spr.position = Vector2(0, -24)
		"mini_crimson_duke":
			max_hp = 540; armor_class = 4; max_armor_dur = 130.0; contact_dmg = 34; attack_pen = 5
			hit_radius = 20.0; shape.size = Vector2(18, 38)
			_spr.texture = load("res://assets/sprites/monsters/boss_warden.png") as Texture2D
			_base_tint = Color("#ff5c6c"); _spr.scale = Vector2(0.88, 0.88); _spr.position = Vector2(0, -26)
		"boss_warden":
			max_hp = int(720.0 * (1.20 if GameState.has_raid_modifier("blood_moon") else 1.0))
			armor_class = 5; max_armor_dur = 180.0; contact_dmg = 38; attack_pen = 5
			hit_radius = 24.0; shape.size = Vector2(24, 46)
			_spr.texture = load("res://assets/sprites/monsters/boss_warden.png") as Texture2D
			_spr.position = Vector2(0, -30)
		_:
			max_hp = 45; contact_dmg = 12; shape.size = Vector2(16, 16)
			_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
			_spr.position = Vector2(0, -15)

	hp = max_hp
	armor_dur = max_armor_dur
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -shape.size.y * 0.5)
	add_child(col)
	add_child(_spr)


func on_noise_heard(noise_pos: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_pos) <= radius:
		alert_timer = 6.5
		if dormant_mimic and global_position.distance_to(noise_pos) <= 72.0:
			dormant_mimic = false


func _physics_process(delta: float) -> void:
	# Clean dead references in _active_boss_nodes
	for i in range(_active_boss_nodes.size() - 1, -1, -1):
		if not is_instance_valid(_active_boss_nodes[i]):
			_active_boss_nodes.remove_at(i)

	if _hurt_flash > 0.0:
		_hurt_flash -= delta
		_spr.modulate = Color(2.4, 2.4, 2.4, 1.0)  # Crisp pure-white impact flash!
	elif _stun_t > 0.0:
		_spr.modulate = Color("#fae078")
	elif _telegraph_t > 0.0:
		_spr.modulate = Color(1.55, 0.68, 0.68, 1.0)
	elif kind == "boss_warden" and boss_phase >= 2:
		_spr.modulate = Color(1.35, 0.72, 0.78, 1.0)
	else:
		_spr.modulate = _base_tint

	if _act_cd > 0.0: _act_cd -= delta
	if alert_timer > 0.0: alert_timer -= delta

	var player: PlayerSide = null
	var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if not pnodes.is_empty():
		player = pnodes[0] as PlayerSide

	var dist_to_p: float = 9999.0
	var to_p: Vector2 = Vector2.ZERO
	if player != null:
		to_p = (player.global_position + Vector2(0, -16)) - (global_position + Vector2(0, -14))
		dist_to_p = to_p.length()

	if dist_to_p > 560.0 and alert_timer <= 0.0:
		return

	if _stun_t > 0.0:
		_stun_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
		if kind not in ["bat", "crimson_warlock"]:
			velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		move_and_slide()
		queue_redraw()
		return

	if dormant_mimic:
		_spr.frame = 0; velocity.x = 0.0; velocity.y = minf(velocity.y + 680.0 * delta, 320.0)
		move_and_slide()
		if dist_to_p < 46.0:
			dormant_mimic = false
			AudioManager.play_sfx("sfx_devour", -4.0, 0.1)
			Fx.float_text(get_parent(), global_position, "宝箱怪!!", Color("#e85d68"))
		return

	_check_boss_phase_transitions(delta, player)

	# Fungal Colossus P2 Shell Heal channel
	if _shell_heal_t > 0.0:
		_shell_heal_t -= delta
		hp = mini(max_hp, hp + int(round(22.0 * delta)))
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
	_aim_line_end = Vector2.ZERO

	if kind in ["bat", "crimson_warlock"]:
		_anim_t += delta * 10.0
		_spr.frame = int(_anim_t) % 4
		if dist_to_p < aggro_range and player != null:
			var want_dist: float = 120.0 if kind == "crimson_warlock" else 0.0
			var desired: Vector2 = to_p.normalized() * (98.0 if dist_to_p > want_dist else -55.0)
			desired.y += sin(_anim_t * 1.3) * 26.0 - (24.0 if kind == "crimson_warlock" else 0.0)
			velocity = velocity.move_toward(desired, 240.0 * delta)
			_spr.flip_h = (to_p.x < 0.0)
			if kind == "crimson_warlock" and _act_cd <= 0.0:
				_act_cd = 2.6
				var orb := Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -18),
					to_p.normalized() * 145.0, 22, 110.0, Color("#ff5c6c"), false, 0, 0, false, 4, 12.0, 0.0)
				orb.is_homing = true
				# Also heal a nearby wounded ally!
				for ally in get_tree().get_nodes_in_group("enemy"):
					if ally != self and is_instance_valid(ally) and (ally as Node2D).global_position.distance_to(global_position) < 120.0:
						var ahp: int = int(ally.get("hp"))
						var amax: int = int(ally.get("max_hp"))
						if ahp < amax:
							ally.set("hp", mini(amax, ahp + 28))
							Fx.float_text(get_parent(), (ally as Node2D).global_position + Vector2(0, -24), "+28 唤魔治疗", Color("#6ee08a"))
							break
		else:
			velocity = velocity.move_toward(Vector2(sin(_anim_t * 0.4) * 38.0, cos(_anim_t * 0.7) * 18.0), 140.0 * delta)
	else:
		velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		if kind in ["slime", "mimic", "spore_bomber"]:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				_spr.frame = 0 if kind != "mimic" else 1
				if _act_cd <= 0.0 and dist_to_p < aggro_range:
					var dir_x: float = signf(to_p.x) if absf(to_p.x) > 4.0 else float(_patrol_dir)
					velocity.y = -240.0 if kind == "mimic" else -195.0
					velocity.x = dir_x * (145.0 if kind == "spore_bomber" else (132.0 if kind == "mimic" else 94.0))
					_act_cd = 0.75 if kind == "spore_bomber" else (0.85 if kind == "mimic" else 1.25)
					_spr.flip_h = (dir_x < 0.0)
			else:
				_spr.frame = 2
			if kind == "spore_bomber" and dist_to_p < 42.0 and _fuse_t <= 0.0:
				_fuse_t = 0.95
				Fx.float_text(get_parent(), global_position + Vector2(0, -24), "自爆倒计时!", Color("#b980f0"))
		else:
			_anim_t += delta * 6.5
			_spr.frame = int(_anim_t) % 4
			if _telegraph_t > 0.0:
				_telegraph_t -= delta
				velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)
				if kind == "sniper_skeleton" and player != null:
					_aim_line_end = to_local(player.global_position + Vector2(0, -16))
				if _telegraph_t <= 0.0 and player != null:
					_fire_ranged_pattern(to_p.normalized(), player)
			elif dist_to_p < aggro_range and player != null:
				var dir_x2: float = signf(to_p.x)
				_spr.flip_h = (dir_x2 < 0.0)
				var move_spd: float = _get_chase_speed()
				if kind in ["sniper_skeleton", "goblin_bomber"] and dist_to_p < 110.0:
					velocity.x = move_toward(velocity.x, -dir_x2 * move_spd * 0.7, 300.0 * delta)
				else:
					velocity.x = move_toward(velocity.x, dir_x2 * move_spd, 340.0 * delta)
				if is_on_floor() and (is_on_wall() or (kind == "mini_spider_queen" and _act_cd <= 0.2)):
					velocity.y = -245.0
				# Shadow Assassin / Crimson Duke teleport behind player!
				if kind in ["shadow_assassin", "mini_crimson_duke"] and _act_cd <= 0.0 and dist_to_p > 55.0 and dist_to_p < 220.0:
					var behind_x: float = player.global_position.x - float(player.facing) * 34.0
					global_position = Vector2(behind_x, player.global_position.y - 4.0)
					Fx.play_vfx(get_parent(), "poof", global_position + Vector2(0, -16), 0.40)
					_telegraph_t = 0.26
					_act_cd = 1.65 if kind == "mini_crimson_duke" else 2.5
				elif _act_cd <= 0.0 and dist_to_p < (240.0 if kind == "sniper_skeleton" else 210.0):
					_telegraph_t = 0.80 if kind == "sniper_skeleton" else (0.36 if is_boss() else 0.42)
					_act_cd = _get_attack_cd()
			else:
				velocity.x = float(_patrol_dir) * 34.0
				if is_on_wall(): _patrol_dir = -_patrol_dir
				_spr.flip_h = (_patrol_dir < 0)

	move_and_slide()

	if player != null and dist_to_p <= hit_radius + 9.0:
		var kb_dir: Vector2 = Vector2(signf(to_p.x) if absf(to_p.x) > 1.0 else 1.0, -0.75).normalized()
		player.take_ballistic_damage(contact_dmg, float(contact_dmg) * 0.55, attack_pen, kb_dir * 185.0, _display_name(), self)
		if kind in ["slime", "mini_fungal_colossus", "spore_bomber"] and randf() < 0.45:
			GameState.poison_time = maxf(GameState.poison_time, 14.0)
		elif kind in ["skeleton", "mimic", "mini_spider_queen", "shadow_assassin", "mini_crimson_duke", "boss_warden"] and randf() < 0.40:
			GameState.bleeding_time = maxf(GameState.bleeding_time, 14.0)
	queue_redraw()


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
	if kind == "mini_spider_queen" and boss_phase == 1 and hp_ratio <= 0.50:
		boss_phase = 2
		Fx.camera_shake(get_tree(), 4.5, 0.2)
		Fx.float_text(get_parent(), global_position, "★ 织影蛛后进入狂暴二阶段！", Color("#cfa8f5"))
	elif kind == "mini_fungal_colossus" and boss_phase == 1 and hp_ratio <= 0.50:
		boss_phase = 2
		_shell_heal_t = 7.0
		Fx.camera_shake(get_tree(), 5.0, 0.2)
		Fx.float_text(get_parent(), global_position + Vector2(0, -34), "★ 腐菌巨像缩壳回血！快打爆两侧菌核！", Color("#6ee08a"))
		for ox in [-52.0, 52.0]:
			var core := ShootableProp.spawn_boss_node(get_parent(), global_position + Vector2(ox, -6), "fungal_core", self, 3)
			_active_boss_nodes.append(core)
	elif kind == "mini_crimson_duke" and boss_phase == 1 and hp_ratio <= 0.50:
		boss_phase = 2
		Fx.camera_shake(get_tree(), 5.0, 0.22)
		Fx.float_text(get_parent(), global_position, "★ 猩红大公爵血雾升空！二阶段！", Color("#ff5c6c"))
	elif kind == "boss_warden":
		if boss_phase == 1 and hp_ratio <= 0.65:
			boss_phase = 2
			AudioManager.play_sfx("sfx_explosion", -3.0, 0.05)
			Fx.play_vfx(get_parent(), "fire-ring", global_position + Vector2(0, -24), 0.55)
			Fx.camera_shake(get_tree(), 5.5, 0.25)
			Fx.float_text(get_parent(), global_position, "★ 守坛骑士二阶段！召唤暗影减伤图腾！", Color("#ff5c6c"))
			for ox2 in [-64.0, 64.0]:
				var tot := ShootableProp.spawn_boss_node(get_parent(), global_position + Vector2(ox2, 0), "shadow_totem", self, 4)
				_active_boss_nodes.append(tot)
		elif boss_phase == 2 and hp_ratio <= 0.30:
			boss_phase = 3
			AudioManager.play_sfx("sfx_explosion", -2.0, 0.05)
			Fx.camera_shake(get_tree(), 6.5, 0.30)
			Fx.float_text(get_parent(), global_position, "★★★ 守坛骑士三阶段狂暴！注意落雷！", Color("#ff5c6c"))
		# Phase 3 Warning Lightning Strike!
		if boss_phase == 3 and player != null:
			if _lightning_t > 0.0:
				_lightning_t -= delta
				if _lightning_t <= 0.0:
					Fx.play_vfx(get_parent(), "explosion", _lightning_target, 0.55)
					AudioManager.play_sfx("sfx_explosion", -4.0, 0.12)
					if player.global_position.distance_to(_lightning_target) < 34.0:
						player.take_ballistic_damage(32, 16.0, 5, Vector2(0, -180), "深渊落雷")
			elif randf() < delta * 0.42:
				_lightning_target = player.global_position
				_lightning_t = 0.85
				Fx.float_text(get_parent(), _lightning_target + Vector2(0, -36), "⚡ 落雷预警!", Color("#fae078"))


func _fire_ranged_pattern(pdir: Vector2, _player: PlayerSide) -> void:
	match kind:
		"goblin_bomber":
			AudioManager.play_sfx("sfx_slash", -6.0, 0.1)
			Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -18),
				(pdir + Vector2(0, -0.45)).normalized() * 210.0, 18, 160.0, Color("#ff8a65"), false, 0, 0, false, 2, 10.0, 0.0, 0.55, 36.0)
		"cave_spider":
			var web := Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -12),
				pdir * 205.0, 10, 60.0, Color("#cfa8f5"), false, 0, 0, false, 1, 4.0, 0.0)
			web.is_web_slow = true
		"sniper_skeleton":
			AudioManager.play_sfx("sfx_crossbow", -3.0, 0.06)
			Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -22),
				pdir * 420.0, 26, 175.0, Color("#ff5c6c"), false, 0, 0, false, 4, 16.0, 0.0)
		"lava_golem":
			AudioManager.play_sfx("sfx_explosion", -5.0, 0.1)
			Fx.camera_shake(get_tree(), 4.0, 0.15)
			for sdir in [-1.0, 1.0]:
				Projectile.spawn(get_parent(), tile_world, global_position + Vector2(sdir * 12.0, -6.0),
					Vector2(sdir * 230.0, 0.0), 28, 220.0, Color("#ff7043"), false, 0, 0, true, 4, 18.0, 0.0)
		"mini_spider_queen":
			var cnt_s: int = 6 if boss_phase == 2 else 3
			for i in range(cnt_s):
				var ang: float = (TAU * float(i) / float(cnt_s)) if boss_phase == 2 else (-0.25 + 0.25 * float(i))
				var vdir: Vector2 = Vector2.RIGHT.rotated(ang) if boss_phase == 2 else pdir.rotated(ang)
				var wp := Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -18),
					vdir * 210.0, 16, 110.0, Color("#cfa8f5"), false, 0, 0, false, 3, 10.0, 0.0)
				wp.is_web_slow = true
		"mini_fungal_colossus":
			AudioManager.play_sfx("sfx_heavy_swing", -4.0, 0.1)
			for i in range(3):
				var v_sp := (pdir + Vector2(randf_range(-0.35, 0.35), -0.55)).normalized() * 200.0
				Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -26),
					v_sp, 22, 140.0, Color("#6ee08a"), false, 0, 0, false, 3, 12.0, 0.0, 0.55)
		"mini_crimson_duke":
			AudioManager.play_sfx("sfx_heavy_swing", -3.0, 0.08)
			var cnt_d: int = 4 if boss_phase == 2 else 2
			for i in range(cnt_d):
				var ang_d: float = (PI * 0.5 * float(i)) if boss_phase == 2 else (-0.18 + 0.36 * float(i))
				var dv: Vector2 = pdir.rotated(ang_d)
				Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -22),
					dv * 290.0, 26, 170.0, Color("#ff5c6c"), false, 0, 0, true, 5, 16.0, 0.0)
		"boss_warden":
			AudioManager.play_sfx("sfx_heavy_swing", -4.0, 0.08)
			var count: int = 7 if boss_phase == 3 else (5 if boss_phase == 2 else 3)
			var spread_total: float = 1.15 if boss_phase == 3 else (0.85 if boss_phase == 2 else 0.30)
			for i in range(count):
				var ang_off: float = -spread_total * 0.5 + (spread_total * float(i) / float(maxi(1, count - 1)))
				Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -24),
					pdir.rotated(ang_off) * (290.0 if boss_phase >= 2 else 240.0),
					28, 175.0, Color("#ff5c6c"), false, 0, 0, true, 5, 16.0, 0.0)
			if boss_phase >= 2:
				Fx.play_vfx(get_parent(), "shadow-tendrils", global_position + Vector2(0, -16), 0.42)
		_:
			AudioManager.play_sfx("sfx_slash", -6.0, 0.1)
			Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -22),
				pdir * 225.0, 16, 150.0, Color("#ded5d8"), false, 0, 0, false, 3, 10.0, 0.0)


func _trigger_spore_self_destruct() -> void:
	Fx.play_vfx(get_parent(), "explosion", global_position + Vector2(0, -10), 0.55)
	AudioManager.play_sfx("sfx_explosion", -4.0, 0.1)
	Fx.camera_shake(get_tree(), 4.2, 0.14)
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Node2D).global_position.distance_to(global_position) <= 54.0:
			p.call("take_ballistic_damage", contact_dmg, 16.0, 3, Vector2(0, -160), "自爆孢子虫")
			GameState.poison_time = maxf(GameState.poison_time, 15.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and is_instance_valid(e) and (e as Node2D).global_position.distance_to(global_position) <= 58.0:
			if e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", 42, 18.0, 3, Vector2(0, -120), false, false)
	hp = 0
	_die()


func _draw() -> void:
	if dormant_mimic:
		return
	if _aim_line_end != Vector2.ZERO:
		draw_line(Vector2(0, -22), _aim_line_end, Color(1.0, 0.25, 0.35, 0.78), 1.4)
	if _lightning_t > 0.0:
		var lt_loc: Vector2 = to_local(_lightning_target)
		draw_line(lt_loc + Vector2(0, -120), lt_loc, Color(1.0, 0.88, 0.35, 0.7), 2.2)
		draw_circle(lt_loc, 16.0, Color(1.0, 0.35, 0.42, 0.35))
	var bw: float = 34.0 if is_boss() else 18.0
	var y_off: float = -56.0 if kind == "boss_warden" else (-40.0 if is_boss() or kind in ["skeleton", "sniper_skeleton", "abyss_shieldbearer", "shadow_assassin"] else -26.0)
	if hp < max_hp or is_boss():
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 1.0, bw + 2.0, 4.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off, bw * ratio, 2.0), Color("#ba2d42"))
	if armor_class > 0 and armor_dur > 0.0 and (armor_dur < max_armor_dur or hp < max_hp or is_boss()):
		var aratio: float = clampf(armor_dur / maxf(1.0, max_armor_dur), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 5.0, bw + 2.0, 3.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off - 4.0, bw * aratio, 1.5), Color("#49a6bf"))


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
		"mini_spider_queen": return "1层Boss·织影蛛后"
		"mini_fungal_colossus": return "2层Boss·腐菌巨像"
		"mini_crimson_duke": return "3层Boss·猩红大公爵"
		"boss_warden": return "终极Boss·深渊守坛骑士"
	return "深渊怪物"


func take_damage(dmg: int, knock_vec: Vector2, trigger_lifesteal: bool = true) -> void:
	take_ballistic_hit(dmg, float(dmg) * 0.5, 2, knock_vec, false, trigger_lifesteal)


func take_ballistic_hit(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2, is_crit: bool = false, trigger_lifesteal: bool = true) -> void:
	if hp <= 0:
		return
	dormant_mimic = false
	alert_timer = 8.0
	var res: Dictionary = ItemDB.compute_ballistic_damage(float(raw_dmg), armor_dmg, pen_level, armor_class, armor_dur, max_armor_dur)
	var final_dmg: int = int(res["flesh_dmg"])
	var out_str: String = str(res["outcome"])

	# Abyss Shieldbearer frontal 80% block (unless stunned or hit from behind!)
	if kind == "abyss_shieldbearer" and _stun_t <= 0.0 and armor_dur > 0.0:
		var facing_dir: float = -1.0 if _spr.flip_h else 1.0
		if signf(knock_vec.x) != facing_dir and absf(knock_vec.x) > 5.0:
			final_dmg = maxi(1, int(round(float(final_dmg) * 0.20)))
			out_str = "block"
	# Boss protective mechanics (Fungal Shell 70% DR / Warden Shadow Totems 50% DR)
	if _shell_heal_t > 0.0:
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.30)))
	elif kind == "boss_warden" and not _active_boss_nodes.is_empty():
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.50)))
	# Stunned enemies take 1.35x bonus damage!
	if _stun_t > 0.0:
		final_dmg = int(round(float(final_dmg) * 1.35))

	if armor_dur > 0.0:
		armor_dur = maxf(0.0, armor_dur - float(res["armor_wear"]))
		if armor_dur <= 0.0:
			_stun_t = maxf(_stun_t, 0.80)
			Fx.play_vfx(get_parent(), "explosion", global_position + Vector2(0, -18), 0.35)
			Fx.float_text(get_parent(), global_position + Vector2(0, -26), "★ 护甲击碎! 踉跄!", Color("#8ce6eb"))

	hp -= maxi(1, final_dmg)
	_hurt_flash = 0.09
	velocity = knock_vec * (0.24 if is_boss() else (0.30 if kind in ["lava_golem", "abyss_shieldbearer"] else 0.72))

	if out_str == "block":
		AudioManager.play_sfx("sfx_parry", -6.0, 0.14)
		Fx.play_vfx(get_parent(), "shield-block", global_position + Vector2(0, -16), 0.34)
		Fx.float_text(get_parent(), global_position + Vector2(0, -14), "弹开 -%d" % final_dmg, Color("#8ce6eb"))
	else:
		AudioManager.play_sfx("sfx_hit", -6.0, 0.14)
		var tag: String = "暴击!" if is_crit else ("破甲" if out_str == "pen" else "")
		Fx.float_text(get_parent(), global_position + Vector2(0, -14), "-%d %s" % [final_dmg, tag],
			Color("#ff5c6c") if is_crit else Color("#fae078"))

	if trigger_lifesteal:
		var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pnodes.is_empty():
			(pnodes[0] as PlayerSide).on_dealt_damage_to_enemy(final_dmg)

	if hp <= 0:
		if kind == "spore_bomber" and _fuse_t <= 0.0:
			_trigger_spore_self_destruct()
			return
		_die()


func _die() -> void:
	for nd in _active_boss_nodes:
		if is_instance_valid(nd): nd.queue_free()
	_active_boss_nodes.clear()
	var is_big: bool = is_boss()
	AudioManager.play_sfx("sfx_explosion" if is_big else "sfx_crate_smash", -5.0, 0.12)
	Fx.play_vfx(get_parent(), "dark-explosion" if is_big else "poof", global_position + Vector2(0, -16), 0.48)
	GameState.discover_mob(kind)
	GameState.record_quest_progress("kill_mobs", 1)
	if is_big:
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
