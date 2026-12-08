class_name CaveEnemy
extends CharacterBody2D
## 地下横版怪物与精英守卫 AI：
## - bat: 血翼夜蝠（无视重力洞穴飞行扑击）
## - slime: 幽光孢子史莱姆（周期蓄力弹跳）
## - skeleton: 地牢骨戟卫士（巡逻 + 投掷骨矛远程牵制）
## - mimic: 拟态宝箱怪（平时伪装成宝箱，玩家靠近或受击瞬间暴起猛咬，必掉高价值多格奇物/礼物！）
## - boss_warden: 深渊守坛骑士（高血量 + 绯红剑气斩 + 必掉深渊传送晶核与巨幅古画！）

signal killed(kind: String, pos: Vector2)

var kind: String = "slime"
var tile_world: TileWorld = null
var max_hp: int = 35
var hp: int = 35
var contact_dmg: int = 12
var hit_radius: float = 14.0
var alert_timer: float = 0.0
var dormant_mimic: bool = false

var _spr: Sprite2D = null
var _anim_t: float = 0.0
var _act_cd: float = 0.0
var _hurt_flash: float = 0.0
var _patrol_dir: int = 1


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_kind: String) -> CaveEnemy:
	var e := CaveEnemy.new()
	e.tile_world = world
	e.kind = p_kind
	e.position = pos
	parent.add_child(e)
	return e


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 8  # Layer 4 = enemy
	collision_mask = 1 | 2

	_spr = Sprite2D.new()
	_spr.hframes = 4
	_spr.vframes = 1
	_spr.z_index = 4

	var shape := RectangleShape2D.new()
	if kind == "bat":
		max_hp = 26
		contact_dmg = 10
		hit_radius = 12.0
		shape.size = Vector2(14, 14)
		_spr.texture = load("res://assets/sprites/monsters/mob_bat.png") as Texture2D
		_spr.position = Vector2(0, -14)
		collision_mask = 1
	elif kind == "slime":
		max_hp = 42
		contact_dmg = 13
		hit_radius = 13.0
		shape.size = Vector2(16, 14)
		_spr.texture = load("res://assets/sprites/monsters/mob_slime.png") as Texture2D
		_spr.position = Vector2(0, -15)
	elif kind == "skeleton":
		max_hp = 68
		contact_dmg = 17
		hit_radius = 16.0
		shape.size = Vector2(14, 32)
		_spr.texture = load("res://assets/sprites/monsters/mob_skeleton.png") as Texture2D
		_spr.position = Vector2(0, -24)
	elif kind == "mimic":
		max_hp = 95
		contact_dmg = 24
		hit_radius = 15.0
		dormant_mimic = true
		shape.size = Vector2(18, 18)
		_spr.texture = load("res://assets/sprites/monsters/mob_mimic.png") as Texture2D
		_spr.position = Vector2(0, -15)
	elif kind == "boss_warden":
		max_hp = 260
		contact_dmg = 26
		hit_radius = 24.0
		shape.size = Vector2(24, 46)
		_spr.texture = load("res://assets/sprites/monsters/boss_warden.png") as Texture2D
		_spr.position = Vector2(0, -30)
	hp = max_hp

	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -shape.size.y * 0.5)
	add_child(col)
	add_child(_spr)


func on_noise_heard(noise_pos: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_pos) <= radius:
		alert_timer = 6.0
		if dormant_mimic and global_position.distance_to(noise_pos) <= 72.0:
			dormant_mimic = false


func _physics_process(delta: float) -> void:
	if _hurt_flash > 0.0:
		_hurt_flash -= delta
		_spr.modulate = Color(1.6, 0.55, 0.55, 1.0)
	else:
		_spr.modulate = Color.WHITE

	if _act_cd > 0.0:
		_act_cd -= delta
	if alert_timer > 0.0:
		alert_timer -= delta

	var player: PlayerSide = null
	var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if not pnodes.is_empty():
		player = pnodes[0] as PlayerSide

	var dist_to_p: float = 9999.0
	var to_p: Vector2 = Vector2.ZERO
	if player != null:
		to_p = (player.global_position + Vector2(0, -16)) - (global_position + Vector2(0, -14))
		dist_to_p = to_p.length()

	if dist_to_p > 520.0 and alert_timer <= 0.0:
		return

	if dormant_mimic:
		_spr.frame = 0
		velocity.x = 0.0
		velocity.y = minf(velocity.y + 680.0 * delta, 320.0)
		move_and_slide()
		if dist_to_p < 46.0:
			dormant_mimic = false
			AudioManager.play_sfx("sfx_devour", -4.0, 0.1)
			Fx.float_text(get_parent(), global_position, "宝箱怪!!", Color("#e85d68"))
		return

	var aggro_range: float = 175.0 if alert_timer <= 0.0 else 310.0
	if kind == "boss_warden":
		aggro_range = 240.0

	if kind == "bat":
		_anim_t += delta * 11.0
		_spr.frame = int(_anim_t) % 4
		if dist_to_p < aggro_range and player != null:
			var desired: Vector2 = to_p.normalized() * 96.0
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
				_spr.frame = 0 if not (kind == "mimic") else 1
				if _act_cd <= 0.0 and dist_to_p < aggro_range:
					var dir_x: float = signf(to_p.x) if absf(to_p.x) > 4.0 else float(_patrol_dir)
					velocity.y = -235.0 if kind == "mimic" else -205.0
					velocity.x = dir_x * (128.0 if kind == "mimic" else 92.0)
					_act_cd = 0.85 if kind == "mimic" else 1.25
					_spr.flip_h = (dir_x < 0.0)
			else:
				_spr.frame = 2
		elif kind in ["skeleton", "boss_warden"]:
			_anim_t += delta * 6.5
			_spr.frame = int(_anim_t) % 4
			if dist_to_p < aggro_range and player != null:
				var dir_x2: float = signf(to_p.x)
				_spr.flip_h = (dir_x2 < 0.0)
				var move_spd: float = 76.0 if kind == "boss_warden" else 62.0
				velocity.x = move_toward(velocity.x, dir_x2 * move_spd, 340.0 * delta)
				if is_on_floor() and is_on_wall():
					velocity.y = -235.0
				# Ranged bone spear or Boss Crimson Crescent Wave!
				if _act_cd <= 0.0 and dist_to_p < 195.0:
					_act_cd = 1.65 if kind == "boss_warden" else 2.2
					var pdir: Vector2 = to_p.normalized()
					var is_boss: bool = (kind == "boss_warden")
					Projectile.spawn(
						get_parent(), tile_world, global_position + Vector2(0, -22),
						pdir * (240.0 if is_boss else 210.0),
						22 if is_boss else 14, 150.0,
						Color("#e85d68") if is_boss else Color("#ded5d8"),
						false, 0, 0, is_boss
					)
					AudioManager.play_sfx("sfx_heavy_swing" if is_boss else "sfx_slash", -6.0, 0.1)
			else:
				velocity.x = float(_patrol_dir) * 34.0
				if is_on_wall():
					_patrol_dir = -_patrol_dir
				_spr.flip_h = (_patrol_dir < 0)

	move_and_slide()

	# Contact damage against player
	if player != null and dist_to_p <= hit_radius + 9.0:
		var kb_dir: Vector2 = Vector2(signf(to_p.x) if absf(to_p.x) > 1.0 else 1.0, -0.75).normalized()
		player.take_damage(contact_dmg, kb_dir * 185.0, _display_name())
	queue_redraw()


func _draw() -> void:
	if hp < max_hp and not dormant_mimic:
		var bw: float = 26.0 if kind == "boss_warden" else 18.0
		var y_off: float = -54.0 if kind == "boss_warden" else (-38.0 if kind == "skeleton" else -26.0)
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, y_off - 1.0, bw + 2.0, 4.0), Color("#100c16"))
		draw_rect(Rect2(-bw * 0.5, y_off, bw * ratio, 2.0), Color("#ba2d42"))


func _display_name() -> String:
	match kind:
		"bat": return "血翼夜蝠"
		"slime": return "幽光孢子史莱姆"
		"skeleton": return "地牢骨戟卫士"
		"mimic": return "诅咒宝箱怪"
		"boss_warden": return "深渊守坛骑士"
	return "深渊怪物"


func take_damage(dmg: int, knock_vec: Vector2, trigger_lifesteal: bool = true) -> void:
	if hp <= 0:
		return
	dormant_mimic = false
	alert_timer = 8.0
	hp -= maxi(1, dmg)
	_hurt_flash = 0.14
	velocity = knock_vec * (0.35 if kind == "boss_warden" else 0.75)
	AudioManager.play_sfx("sfx_hit", -6.0, 0.14)
	Fx.float_text(get_parent(), global_position + Vector2(0, -14), "-%d" % dmg, Color("#fae078"))

	if trigger_lifesteal:
		var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pnodes.is_empty():
			var pl := pnodes[0] as PlayerSide
			pl.on_dealt_damage_to_enemy(dmg)

	if hp <= 0:
		_die()


func _die() -> void:
	AudioManager.play_sfx("sfx_explosion" if kind == "boss_warden" else "sfx_crate_smash", -5.0, 0.12)
	Fx.play_vfx(get_parent(), "dark-explosion" if kind == "boss_warden" else "poof", global_position + Vector2(0, -16), 0.45)
	_spawn_loot()
	killed.emit(kind, global_position)
	queue_free()


func _spawn_loot() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	if kind == "bat":
		WorldDrop.spawn(parent, tile_world, global_position, "ore_copper", 1)
		if randf() < 0.30:
			WorldDrop.spawn(parent, tile_world, global_position, "pot_heal", 1)
	elif kind == "slime":
		WorldDrop.spawn(parent, tile_world, global_position, "item_torch", 4)
		if randf() < 0.45:
			WorldDrop.spawn(parent, tile_world, global_position, "gift_silk_amber", 1)
	elif kind == "skeleton":
		WorldDrop.spawn(parent, tile_world, global_position, "ore_iron", 2)
		if randf() < 0.45:
			WorldDrop.spawn(parent, tile_world, global_position, "relic_chalice", 1)
	elif kind == "mimic":
		WorldDrop.spawn(parent, tile_world, global_position, "gift_blood_wine", 1)
		WorldDrop.spawn(parent, tile_world, global_position, "relic_idol", 1)
	elif kind == "boss_warden":
		WorldDrop.spawn(parent, tile_world, global_position, "relic_abyss_core", 1)
		WorldDrop.spawn(parent, tile_world, global_position, "relic_painting", 1)
		WorldDrop.spawn(parent, tile_world, global_position, "gift_blood_wine", 1)
