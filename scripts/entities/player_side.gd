class_name PlayerSide
extends CharacterBody2D
## 泰拉瑞亚级横版角色控制器：
## - 土狼时间 + 跳跃缓冲 + 可变跳跃高度 + 薇薇安契约【蝠翼二段跳 & 鲜血虹吸】
## - S 键单向木平台下穿 + F 键钩爪发射/摆荡悬停挖矿
## - 360° 手持武器/矿镐瞄准挥砍 + 快捷插火把(Q) / 搭平台(右键) / 扔炸弹(G) / 喝药(H)

signal died(cause: String)
signal hotbar_changed(slot_idx: int)

const MOVE_SPEED: float = 142.0
const GRAVITY: float = 720.0
const JUMP_VEL: float = -278.0
const DOUBLE_JUMP_VEL: float = -252.0
const MAX_FALL: float = 380.0
const MINE_REACH_PX: float = 92.0

var tile_world: TileWorld = null
var controls_locked: bool = false
var build_mode_override: bool = false  # True when Homestead B-key furniture placement is active

# Hotbar modes: 0=主武器, 1=矿镐, 2=火把, 3=木平台, 4=爆破弹, 5=愈合药
var active_slot: int = 0
var facing: int = 1

var _coyote_timer: float = 0.0
var _jump_buf_timer: float = 0.0
var _can_double_jump: bool = false
var _drop_plat_timer: float = 0.0
var _action_cd: float = 0.0
var _invuln_timer: float = 0.0
var _spike_cd: float = 0.0
var _peak_fall_speed: float = 0.0

# Grapple state
var grapple_active: bool = false
var grapple_flying: bool = false
var grapple_tip: Vector2 = Vector2.ZERO
var grapple_vel: Vector2 = Vector2.ZERO

# Visual nodes
var body_spr: Sprite2D = null
var held_pivot: Node2D = null
var held_spr: Sprite2D = null
var player_light: PointLight2D = null
var _anim_time: float = 0.0
var _swing_anim: float = 0.0
var _cached_item_id: String = ""


func _ready() -> void:
	add_to_group("player")
	collision_layer = 4  # Layer 3 (bit 2) = player
	collision_mask = 1 | 2  # Layer 1 = world solid, Layer 2 = one-way platform
	floor_snap_length = 4.0

	var col := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(12.0, 32.0)
	col.shape = rect_shape
	col.position = Vector2(0.0, -16.0)
	add_child(col)

	body_spr = Sprite2D.new()
	body_spr.texture = load("res://assets/sprites/characters/player_sheet.png") as Texture2D
	body_spr.hframes = 8
	body_spr.vframes = 1
	body_spr.position = Vector2(0.0, -24.0)
	body_spr.z_index = 5
	add_child(body_spr)

	held_pivot = Node2D.new()
	held_pivot.position = Vector2(0.0, -19.0)
	held_pivot.z_index = 6
	add_child(held_pivot)

	held_spr = Sprite2D.new()
	held_spr.position = Vector2(8.0, 0.0)
	held_pivot.add_child(held_spr)
	_refresh_held_sprite()


func enable_cave_lantern() -> void:
	if DisplayServer.get_name().contains("headless") or player_light != null:
		return
	player_light = PointLight2D.new()
	player_light.texture = TileWorld.make_radial_light_texture(128)
	player_light.color = Color(0.95, 0.86, 0.72, 1.0)
	player_light.energy = 1.05
	player_light.texture_scale = 1.85
	player_light.position = Vector2(0, -18)
	add_child(player_light)


func set_hotbar_slot(idx: int) -> void:
	active_slot = clampi(idx, 0, 5)
	_refresh_held_sprite()
	hotbar_changed.emit(active_slot)


func _refresh_held_sprite() -> void:
	if held_spr == null:
		return
	var show_id: String = GameState.equipped_weapon
	if active_slot == 1:
		show_id = GameState.equipped_pickaxe
	elif active_slot == 2:
		show_id = "item_torch"
	elif active_slot == 3:
		show_id = "item_platform"
	elif active_slot == 4:
		show_id = "item_bomb"
	elif active_slot == 5:
		show_id = "pot_heal"
	if show_id == _cached_item_id:
		return
	_cached_item_id = show_id
	var idef: Dictionary = ItemDB.get_item(show_id)
	var ipath: String = str(idef.get("icon", ""))
	if ipath != "" and ResourceLoader.exists(ipath):
		held_spr.texture = load(ipath) as Texture2D
		var w: int = int(idef.get("w", 1))
		var h: int = int(idef.get("h", 1))
		# Vertical blades/picks (h > w) rotate +90 deg so tip points along +X aiming axis!
		held_spr.rotation_degrees = 90.0 if h > w else 0.0
		held_spr.scale = Vector2(0.75, 0.75)


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if kc == KEY_1:
			set_hotbar_slot(0)
		elif kc == KEY_2:
			set_hotbar_slot(1)
		elif kc == KEY_3:
			set_hotbar_slot(2)
		elif kc == KEY_4:
			set_hotbar_slot(3)
		elif kc == KEY_5:
			set_hotbar_slot(4)
		elif kc == KEY_6:
			set_hotbar_slot(5)
		elif kc == KEY_Q:
			try_place_tile_item("item_torch", TileWorld.T_TORCH, get_global_mouse_position())
		elif kc == KEY_G:
			try_throw_bomb(get_global_mouse_position())
		elif kc == KEY_H:
			try_drink_potion("pot_heal")
		elif kc == KEY_F:
			toggle_grapple(get_global_mouse_position())


func _physics_process(delta: float) -> void:
	if GameState.feather_buff_time > 0.0:
		GameState.feather_buff_time = maxf(0.0, GameState.feather_buff_time - delta)
	if _action_cd > 0.0:
		_action_cd -= delta
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
	if _spike_cd > 0.0:
		_spike_cd -= delta
	if _swing_anim > 0.0:
		_swing_anim = maxf(0.0, _swing_anim - delta * 4.2)

	# Platform drop-through mask timer
	if _drop_plat_timer > 0.0:
		_drop_plat_timer -= delta
		set_collision_mask_value(2, false)
	else:
		set_collision_mask_value(2, true)

	_refresh_held_sprite()

	var move_x: float = 0.0
	var jump_just: bool = false
	var jump_held: bool = false
	var down_held: bool = false

	if not controls_locked:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_x += 1.0
		down_held = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		jump_held = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
		if Input.is_action_just_pressed("ui_accept"):
			jump_just = true

	# Reliable key-edge detection for W / Up / Space even without InputMap action
	var raw_jump_down: bool = not controls_locked and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	if raw_jump_down and not _was_jump_down:
		jump_just = true
	_was_jump_down = raw_jump_down

	# S + Jump -> drop cleanly through wooden platforms!
	if down_held and jump_just and is_on_floor():
		_drop_plat_timer = 0.22
		position.y += 2.0
		jump_just = false

	if jump_just:
		_jump_buf_timer = 0.12
	elif _jump_buf_timer > 0.0:
		_jump_buf_timer -= delta

	# Update Grapple hook projectile / latch pull
	_update_grapple(delta, jump_just, move_x)

	if not grapple_active:
		var spd: float = MOVE_SPEED * (1.20 if GameState.feather_buff_time > 0.0 else 1.0)
		var target_vx: float = move_x * spd
		var accel: float = 1150.0 if is_on_floor() else 780.0
		velocity.x = move_toward(velocity.x, target_vx, accel * delta)

		if is_on_floor():
			# Check fall damage on landing (only in underground caves beyond high vertical velocity)
			if tile_world != null and tile_world.destructible and _peak_fall_speed > 355.0 and GameState.feather_buff_time <= 0.0:
				var fall_dmg: int = int((_peak_fall_speed - 345.0) * 0.35)
				if fall_dmg >= 4:
					take_damage(fall_dmg, Vector2(0, -60), "高处坠落")
			_peak_fall_speed = 0.0
			_coyote_timer = 0.11
			_can_double_jump = GameState.has_double_jump_blessing()
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
			var g_mult: float = 0.55 if (GameState.feather_buff_time > 0.0 and velocity.y > 0.0) else 1.0
			velocity.y = minf(velocity.y + GRAVITY * g_mult * delta, MAX_FALL * g_mult)
			if velocity.y > _peak_fall_speed:
				_peak_fall_speed = velocity.y

		# Coyote Jump or Vivian's Bat-Wing Double Jump!
		if _jump_buf_timer > 0.0:
			if _coyote_timer > 0.0:
				velocity.y = JUMP_VEL
				_coyote_timer = 0.0
				_jump_buf_timer = 0.0
				_peak_fall_speed = 0.0
			elif _can_double_jump:
				_can_double_jump = false
				_jump_buf_timer = 0.0
				velocity.y = DOUBLE_JUMP_VEL
				_peak_fall_speed = 0.0
				AudioManager.play_sfx("sfx_slash", -9.0, 0.25)
				Fx.play_vfx(get_parent(), "poof", global_position + Vector2(0, -8), 0.36, 0.0, false, false, 8, Color("#e85d68"))
				Fx.float_text(get_parent(), global_position, "蝠翼!", Color("#e85d68"))

		# Variable jump height cut
		if not jump_held and velocity.y < -95.0:
			velocity.y *= 0.62

	move_and_slide()

	# Check dungeon spike trap contact
	if tile_world != null and _spike_cd <= 0.0:
		var foot_tc: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, -4))
		if tile_world.get_tile(foot_tc.x, foot_tc.y) == TileWorld.T_SPIKE:
			_spike_cd = 0.75
			if GameState.active_partner_id != "ignis":
				take_damage(14, Vector2(-facing * 80.0, -170.0), "地牢尖刺机关")

	# Mouse aiming & LMB / RMB continuous actions
	if not controls_locked and not build_mode_override:
		var mpos: Vector2 = get_global_mouse_position()
		if absf(mpos.x - global_position.x) > 3.0:
			facing = 1 if mpos.x >= global_position.x else -1
		elif absf(move_x) > 0.1:
			facing = 1 if move_x > 0.0 else -1

		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			perform_primary_action(mpos)
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			perform_secondary_action(mpos)
	elif absf(move_x) > 0.1:
		facing = 1 if move_x > 0.0 else -1

	_update_visuals(delta, move_x)
	queue_redraw()

var _was_jump_down: bool = false


func _update_visuals(delta: float, move_x: float) -> void:
	if body_spr == null:
		return
	body_spr.flip_h = (facing < 0)
	if _invuln_timer > 0.0:
		body_spr.modulate = Color(1.4, 0.6, 0.6, 0.75 if fmod(_invuln_timer, 0.12) < 0.06 else 1.0)
	else:
		body_spr.modulate = Color.WHITE

	if not is_on_floor() and not grapple_active:
		body_spr.frame = 6 if velocity.y < 0.0 else 7
	elif absf(move_x) > 0.1:
		_anim_time += delta * 10.0
		body_spr.frame = 2 + (int(_anim_time) % 4)
	else:
		_anim_time += delta * 2.4
		body_spr.frame = int(_anim_time) % 2

	if held_pivot != null:
		var mpos: Vector2 = get_global_mouse_position()
		var aim_dir: Vector2 = (mpos - held_pivot.global_position).normalized()
		if aim_dir.length_squared() < 0.01:
			aim_dir = Vector2(facing, 0)
		var base_ang: float = aim_dir.angle()
		var swing_off: float = sin(_swing_anim * PI) * 0.95 * float(facing)
		held_pivot.rotation = base_ang - swing_off
		held_spr.flip_v = (aim_dir.x < 0.0 and held_spr.rotation_degrees == 0.0)


func _draw() -> void:
	# Draw grappling hook iron chain & claw
	if grapple_flying or grapple_active:
		var start_local: Vector2 = Vector2(0, -18)
		var end_local: Vector2 = to_local(grapple_tip)
		draw_line(start_local, end_local, Color("#100c16"), 3.0)
		draw_line(start_local, end_local, Color("#9c9ab5"), 1.4)
		draw_circle(end_local, 3.0, Color("#dba948"))

	# Draw Terraria-style Smart Tile Cursor highlight when mining or placing torches/platforms
	if tile_world != null and tile_world.destructible and not controls_locked and not build_mode_override:
		if active_slot in [1, 2, 3]:
			var mpos: Vector2 = get_global_mouse_position()
			if mpos.distance_to(global_position + Vector2(0, -16)) <= MINE_REACH_PX:
				var tc: Vector2i = tile_world.world_to_tile(mpos)
				var top_left: Vector2 = to_local(Vector2(tc.x * 16, tc.y * 16))
				var col := Color(0.98, 0.88, 0.47, 0.55)
				draw_rect(Rect2(top_left, Vector2(16, 16)), col, false, 1.0)


# ==============================================================================
# 泰拉式钩爪（F 键发射、抓住岩壁拉拽悬停、空格键借力弹跳）
# ==============================================================================
func toggle_grapple(target_world_pos: Vector2) -> void:
	if tile_world == null:
		return
	if grapple_active or grapple_flying:
		grapple_active = false
		grapple_flying = false
		return
	var origin: Vector2 = global_position + Vector2(0, -18)
	var dir: Vector2 = (target_world_pos - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(facing, -0.5).normalized()
	grapple_flying = true
	grapple_active = false
	grapple_tip = origin
	grapple_vel = dir * 480.0
	AudioManager.play_sfx("sfx_crossbow", -8.0, 0.15)


func _update_grapple(delta: float, jump_just: bool, move_x: float) -> void:
	var max_range: float = 250.0 if GameState.active_partner_id == "arachne" else 176.0
	var origin: Vector2 = global_position + Vector2(0, -18)
	if grapple_flying:
		grapple_tip += grapple_vel * delta
		if grapple_tip.distance_to(origin) > max_range:
			grapple_flying = false
			return
		if tile_world != null:
			var tc: Vector2i = tile_world.world_to_tile(grapple_tip)
			if tile_world.is_solid(tc.x, tc.y):
				grapple_flying = false
				grapple_active = true
				grapple_tip = tile_world.tile_to_world_center(tc.x, tc.y)
				_peak_fall_speed = 0.0
				_can_double_jump = GameState.has_double_jump_blessing()
				AudioManager.play_sfx("sfx_parry", -7.0, 0.15)
	elif grapple_active:
		if jump_just:
			grapple_active = false
			velocity.y = JUMP_VEL * 0.92
			velocity.x += move_x * 65.0
			_jump_buf_timer = 0.0
			return
		# Verify anchor block still exists (wasn't mined out!)
		if tile_world != null:
			var tc2: Vector2i = tile_world.world_to_tile(grapple_tip)
			if not tile_world.is_solid(tc2.x, tc2.y):
				grapple_active = false
				return
		var to_hook: Vector2 = grapple_tip - origin
		var dist: float = to_hook.length()
		if dist > 14.0:
			velocity = to_hook.normalized() * minf(310.0, dist * 9.0)
		else:
			velocity = Vector2.ZERO
		_peak_fall_speed = 0.0


# ==============================================================================
# 主副手动作：武器战斗、矿镐挖掘、插火把、搭木平台、投弹与喝药
# ==============================================================================
func perform_primary_action(target_pos: Vector2) -> void:
	if _action_cd > 0.0:
		return
	if active_slot == 0:
		_attack_with_weapon(target_pos)
	elif active_slot == 1:
		_swing_pickaxe(target_pos)
	elif active_slot == 2:
		if try_place_tile_item("item_torch", TileWorld.T_TORCH, target_pos):
			_action_cd = 0.16
	elif active_slot == 3:
		if try_place_tile_item("item_platform", TileWorld.T_PLATFORM, target_pos):
			_action_cd = 0.12
	elif active_slot == 4:
		try_throw_bomb(target_pos)
	elif active_slot == 5:
		try_drink_potion("pot_heal")


func perform_secondary_action(target_pos: Vector2) -> void:
	if _action_cd > 0.0:
		return
	# Right-click in cave places Wooden Platform quickly!
	if tile_world != null and tile_world.destructible:
		if try_place_tile_item("item_platform", TileWorld.T_PLATFORM, target_pos):
			_action_cd = 0.13


func _attack_with_weapon(target_pos: Vector2) -> void:
	var wdef: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
	if wdef.is_empty():
		return
	_action_cd = float(wdef.get("cooldown", 0.35))
	_swing_anim = 1.0
	var origin: Vector2 = global_position + Vector2(0, -19)
	var aim_dir: Vector2 = (target_pos - origin).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(facing, 0)

	var dmg: int = int(wdef.get("damage", 18))
	var kb: float = float(wdef.get("knockback", 140.0))
	var wtype: String = str(wdef.get("wtype", "melee"))

	if wtype == "melee":
		var reach: float = float(wdef.get("reach", 40.0))
		AudioManager.play_sfx("sfx_heavy_swing" if bool(wdef.get("beam", false)) else "sfx_slash", -5.0, 0.1)
		Fx.play_vfx(get_parent(), "sword-slash", origin + aim_dir * (reach * 0.55), 0.44, aim_dir.angle())
		# Melee arc hit against nearby enemies
		var enemies: Array[Node] = get_tree().get_nodes_in_group("enemy")
		for e in enemies:
			if not is_instance_valid(e):
				continue
			var e2d := e as Node2D
			var ecenter: Vector2 = e2d.global_position + Vector2(0, -16)
			var to_e: Vector2 = ecenter - origin
			var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0
			if to_e.length() <= reach + hit_r and (to_e.length() < 16.0 or to_e.normalized().dot(aim_dir) > 0.15):
				if e.has_method("take_damage"):
					e.call("take_damage", dmg, (aim_dir + Vector2(0, -0.25)).normalized() * kb, true)
		# Terraria-style Crimson Moonbeam Projectile!
		if bool(wdef.get("beam", false)):
			var bcol := Color(str(wdef.get("proj_color", "#e85d68")))
			Projectile.spawn(
				get_parent(), tile_world, origin + aim_dir * 14.0,
				aim_dir * float(wdef.get("proj_speed", 310.0)),
				int(round(float(dmg) * 0.78)), kb * 0.75, bcol, true, 0, 2, true
			)
	elif wtype == "ranged":
		var is_musket: bool = (GameState.equipped_weapon == "wpn_musket")
		AudioManager.play_sfx("sfx_gunshot" if is_musket else "sfx_crossbow", -4.0, 0.08)
		Fx.play_vfx(get_parent(), "muzzle-pistol", origin + aim_dir * 14.0, 0.34, aim_dir.angle())
		var pcol := Color(str(wdef.get("proj_color", "#fae078")))
		Projectile.spawn(
			get_parent(), tile_world, origin + aim_dir * 12.0,
			aim_dir * float(wdef.get("proj_speed", 460.0)),
			dmg, kb, pcol, true, 0, 0, false
		)
		if tile_world != null:
			tile_world.noise_emitted.emit(global_position, float(wdef.get("noise", 65.0)))
	elif wtype == "magic":
		AudioManager.play_sfx("sfx_arcane", -5.0, 0.1)
		var mcol := Color(str(wdef.get("proj_color", "#cfa8f5")))
		Projectile.spawn(
			get_parent(), tile_world, origin + aim_dir * 12.0,
			aim_dir * float(wdef.get("proj_speed", 290.0)),
			dmg, kb, mcol, true, int(wdef.get("bounces", 4)), 0, false
		)


func _swing_pickaxe(target_pos: Vector2) -> void:
	var pdef: Dictionary = ItemDB.get_item(GameState.equipped_pickaxe)
	var spd_mult: float = GameState.get_mine_speed_mult()
	_action_cd = 0.22 / maxf(0.5, spd_mult)
	_swing_anim = 1.0
	var origin: Vector2 = global_position + Vector2(0, -18)

	# Also fend off bats/slimes at close range with the pickaxe
	var aim_dir: Vector2 = (target_pos - origin).normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and (e as Node2D).global_position.distance_to(origin) <= 30.0:
			if e.has_method("take_damage"):
				e.call("take_damage", 8 + GameState.get_pickaxe_power() * 3, aim_dir * 110.0, true)

	if tile_world == null or not tile_world.destructible:
		return
	if target_pos.distance_to(origin) > MINE_REACH_PX:
		return
	var tc: Vector2i = tile_world.world_to_tile(target_pos)
	if tile_world.get_tile(tc.x, tc.y) == TileWorld.T_EMPTY:
		return
	var power: int = GameState.get_pickaxe_power()
	var noise_r: float = float(pdef.get("noise", 64.0))
	var res: Dictionary = tile_world.damage_tile(tc.x, tc.y, 18.0 * spd_mult, power, noise_r)
	if bool(res.get("blocked_by_power", false)):
		AudioManager.play_sfx("sfx_parry", -6.0, 0.1)
		Fx.float_text(get_parent(), tile_world.tile_to_world_center(tc.x, tc.y),
			"需镐力 %d 或炸药!" % int(res.get("req_power", 2)), Color("#e85d68"))
	elif bool(res.get("hit", false)):
		AudioManager.play_sfx("sfx_crate_smash" if bool(res.get("broken", false)) else "sfx_hit", -8.0, 0.15)


func try_place_tile_item(item_def_id: String, tile_id: int, target_pos: Vector2) -> bool:
	if tile_world == null or not tile_world.destructible:
		return false
	var origin: Vector2 = global_position + Vector2(0, -18)
	if target_pos.distance_to(origin) > MINE_REACH_PX + 12.0:
		return false
	if GameState.backpack.count_def(item_def_id) <= 0:
		Fx.float_text(get_parent(), global_position, "缺少 %s" % str(ItemDB.get_item(item_def_id).get("name", "")), Color("#e85d68"))
		return false
	var tc: Vector2i = tile_world.world_to_tile(target_pos)
	var prect := Rect2(global_position - Vector2(6, 32), Vector2(12, 32))
	if not tile_world.can_place_support_tile(tc.x, tc.y, prect, false):
		return false
	GameState.backpack.consume_def(item_def_id, 1)
	tile_world.set_tile(tc.x, tc.y, tile_id)
	AudioManager.play_sfx("sfx_step", -5.0, 0.15)
	return true


func try_throw_bomb(target_pos: Vector2) -> bool:
	if tile_world == null or not tile_world.destructible:
		return false
	if _action_cd > 0.0:
		return false
	if GameState.backpack.count_def("item_bomb") <= 0:
		Fx.float_text(get_parent(), global_position, "没有爆破弹了！", Color("#e85d68"))
		return false
	GameState.backpack.consume_def("item_bomb", 1)
	_action_cd = 0.35
	var origin: Vector2 = global_position + Vector2(0, -20)
	var dir: Vector2 = (target_pos - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(facing, -0.3).normalized()
	ThrownBomb.spawn(get_parent(), tile_world, origin, dir * 230.0 + Vector2(0, -65.0))
	AudioManager.play_sfx("sfx_slash", -6.0, 0.1)
	return true


func try_drink_potion(pot_id: String) -> bool:
	var pdef: Dictionary = ItemDB.get_item(pot_id)
	if pdef.is_empty():
		return false
	var heal_amt: int = int(pdef.get("heal", 0))
	if heal_amt > 0 and GameState.hp >= GameState.get_max_hp():
		Fx.float_text(get_parent(), global_position, "生命已满", Color("#ded5d8"))
		return false
	if GameState.backpack.count_def(pot_id) <= 0 and GameState.safe_box.count_def(pot_id) <= 0:
		Fx.float_text(get_parent(), global_position, "没有药剂了", Color("#e85d68"))
		return false
	if GameState.backpack.consume_def(pot_id, 1) == 0:
		GameState.safe_box.consume_def(pot_id, 1)
	if heal_amt > 0:
		heal(heal_amt)
	var f_dur: float = float(pdef.get("buff_feather", 0.0))
	if f_dur > 0.0:
		GameState.feather_buff_time = maxf(GameState.feather_buff_time, f_dur)
		Fx.float_text(get_parent(), global_position, "羽落疾行 45s!", Color("#8ce6eb"))
	AudioManager.play_sfx("sfx_reveal", -6.0, 0.1)
	return true


func heal(amount: int, quiet: bool = false) -> void:
	var old_hp: int = GameState.hp
	GameState.hp = mini(GameState.get_max_hp(), GameState.hp + maxi(1, amount))
	var gained: int = GameState.hp - old_hp
	if gained > 0 and not quiet:
		Fx.play_vfx(get_parent(), "heal", global_position + Vector2(0, -16), 0.35)
		Fx.float_text(get_parent(), global_position, "+%d HP" % gained, Color("#8ce6eb"))


func on_dealt_damage_to_enemy(dmg: int) -> void:
	# Vivian's Vampire Life-Steal Blessing!
	var steal: int = GameState.get_lifesteal_amount(dmg)
	if steal > 0 and GameState.hp < GameState.get_max_hp():
		var old_hp: int = GameState.hp
		GameState.hp = mini(GameState.get_max_hp(), GameState.hp + steal)
		if GameState.hp > old_hp:
			Fx.float_text(get_parent(), global_position + Vector2(0, -6), "+%d 吸血" % (GameState.hp - old_hp), Color("#e85d68"))


func take_damage(raw_dmg: int, knock_vec: Vector2, cause: String = "深渊怪物") -> void:
	if _invuln_timer > 0.0 or GameState.hp <= 0:
		return
	var final_dmg: int = maxi(2, raw_dmg - GameState.get_defense())
	GameState.hp = maxi(0, GameState.hp - final_dmg)
	_invuln_timer = 0.55
	grapple_active = false
	velocity = knock_vec
	AudioManager.play_sfx("sfx_hit", -3.0, 0.1)
	Fx.play_vfx(get_parent(), "bleeding", global_position + Vector2(0, -16), 0.40)
	Fx.float_text(get_parent(), global_position, "-%d" % final_dmg, Color("#e85d68"))
	if GameState.hp <= 0:
		died.emit(cause)
