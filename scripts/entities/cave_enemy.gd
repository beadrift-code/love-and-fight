class_name CaveEnemy
extends CharacterBody2D
## 地下横版怪物与两阶段 Boss AI v2：
## - 接入暗区护甲防弹等级与耐久（skeleton=2级甲, mimic=3级甲, boss_warden=4级重甲！）
## - 攻击前摇红光预警 + PixelFX 打击/破甲/防弹反馈
## - 深渊守坛骑士两阶段机制（P1 冲锋三连剑气；P2 半血狂暴召唤暗影触手与 5 发扇形弹幕！）

signal killed(kind: String, pos: Vector2)

var kind: String = "slime"
var depth_tier: int = 1  # 1=浅层(0~55m), 2=中层(55~115m), 3=深渊(115m+)
var tile_world: TileWorld = null
var max_hp: int = 35
var hp: int = 35
var armor_class: int = 0
var max_armor_dur: float = 0.0
var armor_dur: float = 0.0
var contact_dmg: int = 12
var attack_pen: int = 1
var hit_radius: float = 14.0
var alert_timer: float = 0.0
var dormant_mimic: bool = false
var boss_phase: int = 1

var _spr: Sprite2D = null
var _anim_t: float = 0.0
var _act_cd: float = 0.0
var _telegraph_t: float = 0.0
var _hurt_flash: float = 0.0
var _patrol_dir: int = 1


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_kind: String, p_depth_tier: int = 1) -> CaveEnemy:
	var e := CaveEnemy.new()
	e.tile_world = world
	e.kind = p_kind
	e.depth_tier = clampi(p_depth_tier, 1, 3)
	e.position = pos
	parent.add_child(e)
	return e


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 8
	collision_mask = 1 | 2

	_spr = Sprite2D.new()
	_spr.hframes = 4
	_spr.vframes = 1
	_spr.z_index = 4

	var hp_mult: float = (1.20 if GameState.has_raid_modifier("blood_moon") else 1.0) * (1.0 + float(depth_tier - 1) * 0.42)
	var dmg_bonus: int = (depth_tier - 1) * 5
	var arm_bonus: int = (depth_tier - 1) if kind != "boss_warden" else 0
	var shape := RectangleShape2D.new()
	if kind == "bat":
		max_hp = int(28.0 * hp_mult)
		contact_dmg = 12 + dmg_bonus
		armor_class = arm_bonus
		max_armor_dur = float(arm_bonus * 18)
		attack_pen = depth_tier
		hit_radius = 12.0
		shape.size = Vector2(14, 14)
		_spr.texture = load("res://assets/sprites/monsters/mob_bat.png") as Texture2D
		_spr.position = Vector2(0, -14)
		collision_mask = 1
	elif kind == "slime":
		max_hp = int(44.0 * hp_mult)
		contact_dmg = 15 + dmg_bonus
		armor_class = arm_bonus
		max_armor_dur = float(arm_bonus * 22)
		attack_pen = depth_tier + 1
		hit_radius = 13.0
		shape.size = Vector2(16, 14)
		_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
		_spr.position = Vector2(0, -15)
	elif kind == "skeleton":
		max_hp = int(72.0 * hp_mult)
		armor_class = mini(5, 2 + arm_bonus)
		max_armor_dur = 38.0 + float(arm_bonus * 24)
		contact_dmg = 20 + dmg_bonus
		attack_pen = mini(5, 2 + depth_tier)
		hit_radius = 16.0
		shape.size = Vector2(14, 32)
		_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
		_spr.position = Vector2(0, -24)
	elif kind == "mimic":
		max_hp = int(105.0 * hp_mult)
		armor_class = mini(5, 3 + arm_bonus)
		max_armor_dur = 52.0 + float(arm_bonus * 25)
		contact_dmg = 28 + dmg_bonus
		attack_pen = mini(5, 2 + depth_tier)
		hit_radius = 15.0
		dormant_mimic = true
		shape.size = Vector2(18, 18)
		_spr.texture = load("res://assets/sprites/monsters/mob_mimic.png") as Texture2D
		_spr.position = Vector2(0, -15)
	elif kind == "mini_spider_queen":
		max_hp = int(175.0 * hp_mult)
		armor_class = 2
		max_armor_dur = 55.0
		contact_dmg = 22
		attack_pen = 3
		hit_radius = 20.0
		shape.size = Vector2(22, 24)
		_spr.texture = load("res://assets/sprites/monsters/mob_mimic.png") as Texture2D
		_spr.modulate = Color("#cfa8f5")
		_spr.scale = Vector2(1.25, 1.25)
		_spr.position = Vector2(0, -18)
	elif kind == "mini_fungal_colossus":
		max_hp = int(240.0 * hp_mult)
		armor_class = 3
		max_armor_dur = 85.0
		contact_dmg = 26
		attack_pen = 3
		hit_radius = 22.0
		shape.size = Vector2(24, 38)
		_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
		_spr.modulate = Color("#49a6bf")
		_spr.scale = Vector2(1.5, 1.5)
		_spr.position = Vector2(0, -24)
	elif kind == "boss_warden":
		max_hp = int(320.0 * hp_mult)
		armor_class = 4
		max_armor_dur = 115.0
		contact_dmg = 32
		attack_pen = 4
		hit_radius = 24.0
		shape.size = Vector2(24, 46)
		_spr.texture = load("res://assets/sprites/monsters/boss_warden.png") as Texture2D
		_spr.position = Vector2(0, -30)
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
	if _hurt_flash > 0.0:
		_hurt_flash -= delta
		_spr.modulate = Color(1.6, 0.55, 0.55, 1.0)
	elif _telegraph_t > 0.0:
		_spr.modulate = Color(1.45, 0.72, 0.72, 1.0)
	elif kind == "boss_warden" and boss_phase == 2:
		_spr.modulate = Color(1.25, 0.80, 0.85, 1.0)
	else:
		_spr.modulate = Color.WHITE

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

	if dist_to_p > 540.0 and alert_timer <= 0.0:
		return

	if dormant_mimic:
		_spr.frame = 0
		velocity.x = 0.0
		velocity.y = minf(velocity.y + 680.0 * delta, 320.0)
		move_and_slide()
		if dist_to_p < 46.0:
			dormant_mimic = false
			AudioManager.play_sfx("sfx_devour", -4.0, 0.1)
			Fx.float_text(get_parent(), global_position, "宝箱怪!! (T3甲)", Color("#e85d68"))
		return

	# Boss Phase 2 Enrage Transition at <= 55% HP!
	if kind == "boss_warden" and boss_phase == 1 and float(hp) <= float(max_hp) * 0.55:
		boss_phase = 2
		AudioManager.play_sfx("sfx_explosion", -3.0, 0.05)
		Fx.play_vfx(get_parent(), "fire-ring", global_position + Vector2(0, -24), 0.55)
		Fx.camera_shake(get_tree(), 5.5, 0.25)
		Fx.float_text(get_parent(), global_position, "★ 守坛骑士进入狂暴二阶段！", Color("#ff5c6c"))

	var aggro_range: float = 185.0 if alert_timer <= 0.0 else 320.0
	if kind == "boss_warden":
		aggro_range = 260.0

	if kind == "bat":
		_anim_t += delta * 11.0
		_spr.frame = int(_anim_t) % 4
		if dist_to_p < aggro_range and player != null:
			var desired: Vector2 = to_p.normalized() * 98.0
			desired.y += sin(_anim_t * 1.3) * 26.0
			velocity = velocity.move_toward(desired, 240.0 * delta)
			_spr.flip_h = (to_p.x < 0.0)
		else:
			velocity = velocity.move_toward(Vector2(sin(_anim_t * 0.4) * 38.0, cos(_anim_t * 0.7) * 18.0), 140.0 * delta)
	else:
		velocity.y = minf(velocity.y + 700.0 * delta, 350.0)
		if kind in ["slime", "mimic"]:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				_spr.frame = 0 if kind != "mimic" else 1
				if _act_cd <= 0.0 and dist_to_p < aggro_range:
					var dir_x: float = signf(to_p.x) if absf(to_p.x) > 4.0 else float(_patrol_dir)
					velocity.y = -240.0 if kind == "mimic" else -205.0
					velocity.x = dir_x * (132.0 if kind == "mimic" else 94.0)
					_act_cd = 0.85 if kind == "mimic" else 1.25
					_spr.flip_h = (dir_x < 0.0)
			else:
				_spr.frame = 2
		elif kind in ["skeleton", "boss_warden", "mini_spider_queen", "mini_fungal_colossus"]:
			_anim_t += delta * 6.5
			_spr.frame = int(_anim_t) % 4
			if _telegraph_t > 0.0:
				_telegraph_t -= delta
				velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)
				if _telegraph_t <= 0.0 and player != null:
					_fire_ranged_pattern(to_p.normalized())
			elif dist_to_p < aggro_range and player != null:
				var dir_x2: float = signf(to_p.x)
				_spr.flip_h = (dir_x2 < 0.0)
				var move_spd: float = (96.0 if boss_phase == 2 else 74.0) if kind == "boss_warden" else (92.0 if kind == "mini_spider_queen" else 62.0)
				velocity.x = move_toward(velocity.x, dir_x2 * move_spd, 340.0 * delta)
				if is_on_floor() and (is_on_wall() or (kind == "mini_spider_queen" and _act_cd <= 0.2)):
					velocity.y = -245.0
				if _act_cd <= 0.0 and dist_to_p < 210.0:
					_telegraph_t = 0.36 if kind in ["boss_warden", "mini_spider_queen", "mini_fungal_colossus"] else 0.42
					_act_cd = (1.35 if boss_phase == 2 else 1.85) if kind == "boss_warden" else (1.55 if kind in ["mini_spider_queen", "mini_fungal_colossus"] else 2.25)
			else:
				velocity.x = float(_patrol_dir) * 34.0
				if is_on_wall(): _patrol_dir = -_patrol_dir
				_spr.flip_h = (_patrol_dir < 0)

	move_and_slide()

	if player != null and dist_to_p <= hit_radius + 9.0:
		var kb_dir: Vector2 = Vector2(signf(to_p.x) if absf(to_p.x) > 1.0 else 1.0, -0.75).normalized()
		player.take_ballistic_damage(contact_dmg, float(contact_dmg) * 0.55, attack_pen, kb_dir * 185.0, _display_name())
		if kind in ["slime", "mini_fungal_colossus"] and randf() < 0.45:
			GameState.poison_time = maxf(GameState.poison_time, 14.0)
		elif kind in ["skeleton", "mimic", "mini_spider_queen", "boss_warden"] and randf() < 0.38:
			GameState.bleeding_time = maxf(GameState.bleeding_time, 14.0)
	queue_redraw()


func _fire_ranged_pattern(pdir: Vector2) -> void:
	if kind == "boss_warden":
		AudioManager.play_sfx("sfx_heavy_swing", -4.0, 0.08)
		var count: int = 5 if boss_phase == 2 else 2
		var spread_total: float = 0.85 if boss_phase == 2 else 0.22
		for i in range(count):
			var ang_off: float = -spread_total * 0.5 + (spread_total * float(i) / float(maxi(1, count - 1))) if count > 1 else 0.0
			Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -24),
				pdir.rotated(ang_off) * (265.0 if boss_phase == 2 else 235.0),
				26, 165.0, Color("#ff5c6c"), false, 0, 0, true, 4, 14.0, 0.0)
		if boss_phase == 2:
			Fx.play_vfx(get_parent(), "shadow-tendrils", global_position + Vector2(0, -16), 0.42)
	else:
		AudioManager.play_sfx("sfx_slash", -6.0, 0.1)
		Projectile.spawn(get_parent(), tile_world, global_position + Vector2(0, -22),
			pdir * 220.0, 16, 150.0, Color("#ded5d8"), false, 0, 0, false, 3, 10.0, 0.0)


func _draw() -> void:
	if dormant_mimic:
		return
	var bw: float = 30.0 if kind == "boss_warden" else 18.0
	var y_off: float = -56.0 if kind == "boss_warden" else (-38.0 if kind == "skeleton" else -26.0)
	if hp < max_hp or kind == "boss_warden":
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 1.0, bw + 2.0, 4.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off, bw * ratio, 2.0), Color("#ba2d42"))
	if armor_class > 0 and armor_dur > 0.0 and (armor_dur < max_armor_dur or hp < max_hp or kind == "boss_warden"):
		var aratio: float = clampf(armor_dur / maxf(1.0, max_armor_dur), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 5.0, bw + 2.0, 3.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off - 4.0, bw * aratio, 1.5), Color("#49a6bf"))


func _display_name() -> String:
	match kind:
		"bat": return "血翼夜蝠"
		"slime": return "幽光孢子史莱姆"
		"skeleton": return "地牢骨戟卫士"
		"mimic": return "诅咒宝箱怪"
		"mini_spider_queen": return "1层头目·矿道蛛母"
		"mini_fungal_colossus": return "2层头目·菌窟腐化巨像"
		"boss_warden": return "深渊守坛骑士"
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
	if armor_dur > 0.0:
		armor_dur = maxf(0.0, armor_dur - float(res["armor_wear"]))
		if armor_dur <= 0.0:
			Fx.float_text(get_parent(), global_position + Vector2(0, -24), "护甲击碎!", Color("#8ce6eb"))

	hp -= maxi(1, final_dmg)
	_hurt_flash = 0.14
	velocity = knock_vec * (0.28 if kind == "boss_warden" else 0.72)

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
		_die()


func _die() -> void:
	var is_big: bool = kind in ["boss_warden", "mini_spider_queen", "mini_fungal_colossus"]
	AudioManager.play_sfx("sfx_explosion" if is_big else "sfx_crate_smash", -5.0, 0.12)
	Fx.play_vfx(get_parent(), "dark-explosion" if is_big else "poof", global_position + Vector2(0, -16), 0.48)
	GameState.discover_mob(kind)
	GameState.record_quest_progress("kill_mobs", 1)
	if is_big:
		GameState.record_quest_progress("kill_boss", 1)
	if kind in ["bat", "slime"]:
		_spawn_loot()
	killed.emit(kind, global_position)
	queue_free()


func _spawn_loot() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	if kind == "bat":
		WorldDrop.spawn(parent, tile_world, global_position, "ore_copper", 1)
		if randf() < 0.35: WorldDrop.spawn(parent, tile_world, global_position, "ammo_lead", 8)
	elif kind == "slime":
		WorldDrop.spawn(parent, tile_world, global_position, "item_torch", 4)
		if randf() < 0.45: WorldDrop.spawn(parent, tile_world, global_position, "gift_silk_amber", 1)
	elif kind == "skeleton":
		WorldDrop.spawn(parent, tile_world, global_position, "ammo_silver_ap", 6)
		if randf() < 0.48: WorldDrop.spawn(parent, tile_world, global_position, "relic_chalice", 1)
	elif kind == "mimic":
		WorldDrop.spawn(parent, tile_world, global_position, "gift_blood_wine", 1)
		WorldDrop.spawn(parent, tile_world, global_position, "relic_idol", 1)
	elif kind == "boss_warden":
		WorldDrop.spawn(parent, tile_world, global_position, "relic_abyss_core", 1)
		WorldDrop.spawn(parent, tile_world, global_position, "relic_heart_of_moon", 1)
		WorldDrop.spawn(parent, tile_world, global_position, "relic_painting", 1)
