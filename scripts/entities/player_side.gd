class_name PlayerSide
extends CharacterBody2D
## 泰拉瑞亚 × 暗区深度横版角色控制器 v2：
## - 模块化分层骨骼绑定 CharacterRig + 完整动画状态机
## - Shift 翻滚闪避（无敌帧 + 耐力消耗 + PixelFX 烟尘）
## - R 键主动换弹（从战术胸挂/背包读取穿甲弹）+ X 键秒切主/副武器
## - 暗区弹道护甲防弹等级 vs 穿透等级抗伤 + 耐久损耗 + 负重移速衰减
## - 钩爪摆荡(F) + 阿拉克涅倒挂增伤 + 薇薇安蝠翼二段跳与吸血 + 赛琳宝箱透视

signal died(cause: String)
signal hotbar_changed(slot_idx: int)

const BASE_MOVE_SPEED: float = 144.0
const GRAVITY: float = 720.0
const JUMP_VEL: float = -278.0
const DOUBLE_JUMP_VEL: float = -252.0
const MAX_FALL: float = 380.0
const MINE_REACH_PX: float = 92.0

var tile_world: TileWorld = null
var controls_locked: bool = false
var build_mode_override: bool = false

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
var _was_jump_down: bool = false

# Dodge Roll & Stamina
var roll_timer: float = 0.0
var roll_dir: float = 1.0
var _roll_cd: float = 0.0

# Active Reload
var reload_timer: float = 0.0
var reload_total: float = 1.0

# Grapple state
var grapple_active: bool = false
var grapple_flying: bool = false
var grapple_tip: Vector2 = Vector2.ZERO
var grapple_vel: Vector2 = Vector2.ZERO

# Layered Skeletal Rig & Lantern
var rig: CharacterRig = null
var player_light: PointLight2D = null


func _ready() -> void:
	add_to_group("player")
	collision_layer = 4
	collision_mask = 1 | 2
	floor_snap_length = 4.0

	var col := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(12.0, 32.0)
	col.shape = rect_shape
	col.position = Vector2(0.0, -16.0)
	add_child(col)

	rig = CharacterRig.new()
	add_child(rig)
	_refresh_held_sprite()


func enable_cave_lantern() -> void:
	if DisplayServer.get_name().contains("headless") or player_light != null:
		return
	player_light = PointLight2D.new()
	player_light.texture = TileWorld.make_radial_light_texture(128)
	player_light.color = Color(0.95, 0.86, 0.72, 1.0)
	player_light.energy = 1.08
	player_light.texture_scale = 1.85 + GameState.get_helmet_light_bonus()
	player_light.position = Vector2(0, -18)
	add_child(player_light)


func set_hotbar_slot(idx: int) -> void:
	active_slot = clampi(idx, 0, 5)
	_refresh_held_sprite()
	hotbar_changed.emit(active_slot)


func _refresh_held_sprite() -> void:
	if rig == null:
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
	rig.set_held_item(show_id)


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if kc == KEY_1: set_hotbar_slot(0)
		elif kc == KEY_2: set_hotbar_slot(1)
		elif kc == KEY_3: set_hotbar_slot(2)
		elif kc == KEY_4: set_hotbar_slot(3)
		elif kc == KEY_5: set_hotbar_slot(4)
		elif kc == KEY_6: set_hotbar_slot(5)
		elif kc == KEY_Q:
			try_place_tile_item("item_torch", TileWorld.T_TORCH, get_global_mouse_position())
		elif kc == KEY_G:
			try_throw_bomb(get_global_mouse_position())
		elif kc == KEY_H:
			if not try_drink_potion("pot_heal"):
				try_drink_potion("pot_crimson_elixir")
		elif kc == KEY_F:
			toggle_grapple(get_global_mouse_position())
		elif kc == KEY_SHIFT:
			try_dodge_roll()
		elif kc == KEY_R:
			start_reload()
		elif kc == KEY_X:
			GameState.swap_primary_secondary_weapons()
			reload_timer = 0.0
			_refresh_held_sprite()
			AudioManager.play_sfx("sfx_reload", -7.0, 0.15)
			Fx.float_text(get_parent(), global_position, "切换: %s" % str(ItemDB.get_item(GameState.equipped_weapon).get("name", "")), Color("#8ce6eb"))


func try_dodge_roll() -> bool:
	if roll_timer > 0.0 or _roll_cd > 0.0 or GameState.stamina < 22.0:
		return false
	GameState.stamina -= 22.0
	roll_timer = 0.30
	_roll_cd = 0.55
	_invuln_timer = maxf(_invuln_timer, 0.34)
	grapple_active = false
	var input_x: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input_x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input_x += 1.0
	roll_dir = signf(input_x) if absf(input_x) > 0.1 else float(facing)
	facing = int(roll_dir)
	AudioManager.play_sfx("sfx_slash", -8.0, 0.25)
	Fx.play_vfx(get_parent(), "poof", global_position + Vector2(0, -8), 0.36)
	return true


func start_reload() -> bool:
	if reload_timer > 0.0:
		return false
	var wd: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
	var mag_sz: int = int(wd.get("mag_size", 0))
	if mag_sz <= 0 or int(GameState.primary_mag.get("count", 0)) >= mag_sz:
		return false
	if GameState.count_carried_item("ammo_abyss_tungsten") + GameState.count_carried_item("ammo_silver_ap") + GameState.count_carried_item("ammo_lead") <= 0:
		Fx.float_text(get_parent(), global_position, "弹药耗尽！", Color("#e85d68"))
		return false
	reload_total = float(wd.get("reload_time", 1.5)) / maxf(0.5, GameState.get_reload_speed_mult())
	reload_timer = reload_total
	AudioManager.play_sfx("sfx_reload", -5.0, 0.08)
	return true


func _physics_process(delta: float) -> void:
	if GameState.feather_buff_time > 0.0:
		GameState.feather_buff_time = maxf(0.0, GameState.feather_buff_time - delta)
	if _action_cd > 0.0: _action_cd -= delta
	if _invuln_timer > 0.0: _invuln_timer -= delta
	if _spike_cd > 0.0: _spike_cd -= delta
	if _roll_cd > 0.0: _roll_cd -= delta

	# Stamina regeneration
	if roll_timer <= 0.0:
		GameState.stamina = minf(GameState.max_stamina, GameState.stamina + 26.0 * delta)

	# Active Reload countdown
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reload_timer = 0.0
			var rres: Dictionary = GameState.reload_primary_weapon()
			if bool(rres.get("ok", false)):
				var aname: String = str(ItemDB.get_item(str(rres["ammo_id"])).get("name", ""))
				Fx.float_text(get_parent(), global_position, "装填 %s (%d)" % [aname.left(5), int(rres["mag_count"])], Color("#8ce6eb"))
				AudioManager.play_sfx("sfx_parry", -8.0, 0.1)

	if player_light != null:
		player_light.texture_scale = 1.85 + GameState.get_helmet_light_bonus()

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
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move_x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move_x += 1.0
		down_held = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		jump_held = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var raw_jump_down: bool = not controls_locked and jump_held
	if raw_jump_down and not _was_jump_down:
		jump_just = true
	_was_jump_down = raw_jump_down

	if down_held and jump_just and is_on_floor():
		_drop_plat_timer = 0.22
		position.y += 2.0
		jump_just = false

	if jump_just:
		_jump_buf_timer = 0.12
	elif _jump_buf_timer > 0.0:
		_jump_buf_timer -= delta

	_update_grapple(delta, jump_just, move_x)

	if roll_timer > 0.0:
		roll_timer -= delta
		velocity.x = roll_dir * 245.0
		velocity.y = minf(velocity.y + GRAVITY * 0.65 * delta, MAX_FALL)
	elif not grapple_active:
		var enc_tier: int = GameState.get_encumbrance_tier()
		var enc_mult: float = 0.68 if enc_tier == 2 else (0.85 if enc_tier == 1 else 1.0)
		var spd: float = BASE_MOVE_SPEED * enc_mult * (1.20 if GameState.feather_buff_time > 0.0 else 1.0) * (1.0 + float(GameState.raid_run_buffs.get("speed_bonus", 0.0)))
		var accel: float = 1150.0 if is_on_floor() else 780.0
		velocity.x = move_toward(velocity.x, move_x * spd, accel * delta)

		if is_on_floor():
			if tile_world != null and tile_world.destructible and _peak_fall_speed > 355.0 and GameState.feather_buff_time <= 0.0:
				var fall_dmg: int = int((_peak_fall_speed - 345.0) * 0.35)
				if fall_dmg >= 4:
					take_ballistic_damage(fall_dmg, 0.0, 6, Vector2(0, -60), "高处坠落")
			_peak_fall_speed = 0.0
			_coyote_timer = 0.11
			_can_double_jump = GameState.has_double_jump_blessing()
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
			var g_mult: float = 0.55 if (GameState.feather_buff_time > 0.0 and velocity.y > 0.0) else 1.0
			velocity.y = minf(velocity.y + GRAVITY * g_mult * delta, MAX_FALL * g_mult)
			if velocity.y > _peak_fall_speed:
				_peak_fall_speed = velocity.y

		if _jump_buf_timer > 0.0:
			var j_mult: float = 0.90 if enc_tier == 2 else 1.0
			if _coyote_timer > 0.0:
				velocity.y = JUMP_VEL * j_mult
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

		if not jump_held and velocity.y < -95.0:
			velocity.y *= 0.62

	move_and_slide()

	if tile_world != null and _spike_cd <= 0.0:
		var foot_tc: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, -4))
		if tile_world.get_tile(foot_tc.x, foot_tc.y) == TileWorld.T_SPIKE:
			_spike_cd = 0.75
			if GameState.active_partner_id != "ignis":
				take_ballistic_damage(15, 6.0, 2, Vector2(-facing * 80.0, -170.0), "地牢尖刺机关")

	var mpos: Vector2 = get_global_mouse_position()
	if not controls_locked and not build_mode_override and roll_timer <= 0.0:
		if absf(mpos.x - global_position.x) > 3.0:
			facing = 1 if mpos.x >= global_position.x else -1
		elif absf(move_x) > 0.1:
			facing = 1 if move_x > 0.0 else -1

		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			perform_primary_action(mpos)
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			perform_secondary_action(mpos)

	# Drive layered CharacterRig state machine
	var aim_ang: float = (mpos - (global_position + Vector2(0, -22))).angle()
	var st: int = CharacterRig.AnimState.IDLE
	if roll_timer > 0.0:
		st = CharacterRig.AnimState.ROLL
	elif not is_on_floor() and not grapple_active:
		st = CharacterRig.AnimState.JUMP if velocity.y < 0.0 else CharacterRig.AnimState.FALL
	elif absf(move_x) > 0.1:
		st = CharacterRig.AnimState.RUN
	if rig != null:
		rig.update_rig(delta, st, facing, aim_ang, reload_timer > 0.0, _invuln_timer > 0.25)
	queue_redraw()


func _draw() -> void:
	if grapple_flying or grapple_active:
		var start_local: Vector2 = Vector2(0, -18)
		var end_local: Vector2 = to_local(grapple_tip)
		draw_line(start_local, end_local, Color("#100c16"), 3.0)
		draw_line(start_local, end_local, Color("#9c9ab5"), 1.4)
		draw_circle(end_local, 3.0, Color("#dba948"))

	# Reload progress bar over player head
	if reload_timer > 0.0 and reload_total > 0.0:
		var ratio: float = 1.0 - clampf(reload_timer / reload_total, 0.0, 1.0)
		draw_rect(Rect2(-14, -44, 28, 5), Color("#100c16"))
		draw_rect(Rect2(-13, -43, 26.0 * ratio, 3), Color("#fae078"))

	# Terraria Smart Cursor tile highlight
	if tile_world != null and tile_world.destructible and not controls_locked and not build_mode_override:
		if active_slot in [1, 2, 3]:
			var mpos: Vector2 = get_global_mouse_position()
			if mpos.distance_to(global_position + Vector2(0, -16)) <= MINE_REACH_PX:
				var tc: Vector2i = tile_world.world_to_tile(mpos)
				var top_left: Vector2 = to_local(Vector2(tc.x * 16, tc.y * 16))
				draw_rect(Rect2(top_left, Vector2(16, 16)), Color(0.98, 0.88, 0.47, 0.55), false, 1.0)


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
	var max_range: float = 255.0 if GameState.active_partner_id == "arachne" else 176.0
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
		if tile_world != null:
			var tc2: Vector2i = tile_world.world_to_tile(grapple_tip)
			if not tile_world.is_solid(tc2.x, tc2.y):
				grapple_active = false
				return
		var to_hook: Vector2 = grapple_tip - origin
		var dist: float = to_hook.length()
		velocity = to_hook.normalized() * minf(310.0, dist * 9.0) if dist > 14.0 else Vector2.ZERO
		_peak_fall_speed = 0.0


func perform_primary_action(target_pos: Vector2) -> void:
	if _action_cd > 0.0 or reload_timer > 0.0:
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
	if tile_world != null and tile_world.destructible:
		if try_place_tile_item("item_platform", TileWorld.T_PLATFORM, target_pos):
			_action_cd = 0.13


func _attack_with_weapon(target_pos: Vector2) -> void:
	var wdef: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
	if wdef.is_empty():
		return
	var wtype: String = str(wdef.get("wtype", "melee"))
	var stam_cost: float = float(wdef.get("stamina_cost", 0.0))
	if stam_cost > 0.0 and GameState.stamina < stam_cost * 0.5:
		return
	GameState.stamina = maxf(0.0, GameState.stamina - stam_cost)

	var origin: Vector2 = rig.get_muzzle_global_pos() if rig != null else (global_position + Vector2(0, -19))
	var aim_dir: Vector2 = (target_pos - (global_position + Vector2(0, -19))).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(facing, 0)

	# Arachne blessing: +25% damage while grappling!
	var dmg_mult: float = 1.25 if (grapple_active and GameState.active_partner_id == "arachne") else 1.0
	var dmg: int = int(round(float(wdef.get("damage", 18)) * dmg_mult))
	var armor_dmg: float = float(wdef.get("armor_dmg", 10.0))
	var pen: int = int(wdef.get("pen_level", 1)) + GameState.get_extra_pen_bonus()
	var crit: float = float(wdef.get("crit_chance", 0.12))
	var kb: float = float(wdef.get("knockback", 140.0))
	var noise_mult: float = 0.55 if GameState.has_raid_modifier("quiet_abyss") else 1.0

	if wtype == "melee":
		_action_cd = float(wdef.get("cooldown", 0.35))
		if rig != null: rig.trigger_swing()
		var reach: float = float(wdef.get("reach", 42.0))
		var is_heavy: bool = bool(wdef.get("beam", false))
		AudioManager.play_sfx("sfx_heavy_swing" if is_heavy else "sfx_slash", -5.0, 0.1)
		Fx.play_vfx(get_parent(), "heavy-cleave" if is_heavy else "sword-slash",
			global_position + Vector2(0, -19) + aim_dir * (reach * 0.55), 0.44, aim_dir.angle())
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e): continue
			var e2d := e as Node2D
			var to_e: Vector2 = (e2d.global_position + Vector2(0, -16)) - (global_position + Vector2(0, -19))
			var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0
			if to_e.length() <= reach + hit_r and (to_e.length() < 16.0 or to_e.normalized().dot(aim_dir) > 0.12):
				var is_c: bool = randf() < crit
				var fd: int = int(round(float(dmg) * (1.5 if is_c else 1.0)))
				if e.has_method("take_ballistic_hit"):
					e.call("take_ballistic_hit", fd, armor_dmg, pen, (aim_dir + Vector2(0, -0.25)).normalized() * kb, is_c, true)
				Fx.hitstop(get_tree(), 0.03)
				Fx.camera_shake(get_tree(), 3.0, 0.10)
		if is_heavy:
			var bcol := Color(str(wdef.get("proj_color", "#e85d68")))
			Projectile.spawn(get_parent(), tile_world, origin, aim_dir * float(wdef.get("proj_speed", 330.0)),
				int(round(float(dmg) * 0.80)), kb * 0.75, bcol, true, 0, 2, true, pen, armor_dmg * 0.8, crit)
	elif wtype == "ranged":
		var mag_cnt: int = int(GameState.primary_mag.get("count", 0))
		if mag_cnt <= 0:
			start_reload()
			return
		GameState.primary_mag["count"] = mag_cnt - 1
		var aid: String = str(GameState.primary_mag.get("ammo_id", "ammo_lead"))
		var adef: Dictionary = ItemDB.get_item(aid)
		pen = int(adef.get("pen_level", 1)) + GameState.get_extra_pen_bonus()
		dmg = int(round(float(dmg) * float(adef.get("dmg_mult", 1.0))))
		armor_dmg *= float(adef.get("armor_dmg_mult", 1.0))

		_action_cd = float(wdef.get("cooldown", 0.35))
		if rig != null: rig.trigger_recoil()
		var pellets: int = maxi(1, int(wdef.get("pellets", 1)))
		var is_shotgun: bool = pellets > 1
		var is_musket: bool = (GameState.equipped_weapon == "wpn_musket")
		AudioManager.play_sfx("sfx_shotgun" if is_shotgun else ("sfx_gunshot" if is_musket else "sfx_crossbow"), -4.0, 0.08)
		Fx.play_vfx(get_parent(), "muzzle-shotgun" if is_shotgun else "muzzle-pistol", origin, 0.36, aim_dir.angle())
		Fx.camera_shake(get_tree(), 3.6 if (is_shotgun or is_musket) else 1.8, 0.10)
		var pcol := Color(str(wdef.get("proj_color", "#fae078")))
		var pspd: float = float(wdef.get("proj_speed", 460.0))
		for i in range(pellets):
			var spread: float = randf_range(-0.14, 0.14) if is_shotgun else randf_range(-0.02, 0.02)
			var pdir: Vector2 = aim_dir.rotated(spread)
			Projectile.spawn(get_parent(), tile_world, origin, pdir * pspd, dmg, kb / float(pellets), pcol, true, 0, 0, false, pen, armor_dmg, crit)
		if tile_world != null:
			tile_world.noise_emitted.emit(global_position, float(wdef.get("noise", 75.0)) * noise_mult)
		GameState.state_changed.emit()
	elif wtype == "magic":
		_action_cd = float(wdef.get("cooldown", 0.36))
		if rig != null: rig.trigger_swing()
		AudioManager.play_sfx("sfx_arcane", -5.0, 0.1)
		var mcol := Color(str(wdef.get("proj_color", "#cfa8f5")))
		Projectile.spawn(get_parent(), tile_world, origin, aim_dir * float(wdef.get("proj_speed", 300.0)),
			dmg, kb, mcol, true, int(wdef.get("bounces", 4)), int(wdef.get("pierce", 0)), false, pen, armor_dmg, crit)


func _swing_pickaxe(target_pos: Vector2) -> void:
	var pdef: Dictionary = ItemDB.get_item(GameState.equipped_pickaxe)
	var spd_mult: float = GameState.get_mine_speed_mult()
	_action_cd = 0.22 / maxf(0.5, spd_mult)
	if rig != null: rig.trigger_swing()
	var origin: Vector2 = global_position + Vector2(0, -18)
	var aim_dir: Vector2 = (target_pos - origin).normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and (e as Node2D).global_position.distance_to(origin) <= 30.0:
			if e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", 8 + GameState.get_pickaxe_power() * 3, 6.0, GameState.get_pickaxe_power(), aim_dir * 110.0, false, true)
	if tile_world == null or not tile_world.destructible:
		return
	if target_pos.distance_to(origin) > MINE_REACH_PX:
		return
	var tc: Vector2i = tile_world.world_to_tile(target_pos)
	if tile_world.get_tile(tc.x, tc.y) == TileWorld.T_EMPTY:
		return
	var noise_mult: float = 0.55 if GameState.has_raid_modifier("quiet_abyss") else 1.0
	var res: Dictionary = tile_world.damage_tile(tc.x, tc.y, 18.0 * spd_mult, GameState.get_pickaxe_power(), float(pdef.get("noise", 64.0)) * noise_mult)
	if bool(res.get("blocked_by_power", false)):
		AudioManager.play_sfx("sfx_parry", -6.0, 0.1)
		Fx.float_text(get_parent(), tile_world.tile_to_world_center(tc.x, tc.y), "需镐力 %d 或炸药!" % int(res.get("req_power", 2)), Color("#e85d68"))
	elif bool(res.get("hit", false)):
		AudioManager.play_sfx("sfx_crate_smash" if bool(res.get("broken", false)) else "sfx_hit", -8.0, 0.15)


func try_place_tile_item(item_def_id: String, tile_id: int, target_pos: Vector2) -> bool:
	if tile_world == null or not tile_world.destructible:
		return false
	if target_pos.distance_to(global_position + Vector2(0, -18)) > MINE_REACH_PX + 12.0:
		return false
	if GameState.count_carried_item(item_def_id) <= 0:
		Fx.float_text(get_parent(), global_position, "缺少 %s" % str(ItemDB.get_item(item_def_id).get("name", "")), Color("#e85d68"))
		return false
	var tc: Vector2i = tile_world.world_to_tile(target_pos)
	var prect := Rect2(global_position - Vector2(6, 32), Vector2(12, 32))
	if not tile_world.can_place_support_tile(tc.x, tc.y, prect, false):
		return false
	GameState.consume_carried_item(item_def_id, 1)
	tile_world.set_tile(tc.x, tc.y, tile_id)
	AudioManager.play_sfx("sfx_step", -5.0, 0.15)
	return true


func try_throw_bomb(target_pos: Vector2) -> bool:
	if tile_world == null or not tile_world.destructible or _action_cd > 0.0:
		return false
	if GameState.count_carried_item("item_bomb") <= 0:
		Fx.float_text(get_parent(), global_position, "没有爆破弹了！", Color("#e85d68"))
		return false
	GameState.consume_carried_item("item_bomb", 1)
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
		return false
	if GameState.count_carried_item(pot_id) <= 0:
		return false
	GameState.consume_carried_item(pot_id, 1)
	if heal_amt > 0:
		heal(heal_amt)
		if pot_id == "pot_crimson_elixir":
			GameState.stamina = GameState.max_stamina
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
	var steal: int = GameState.get_lifesteal_amount(dmg)
	if steal > 0 and GameState.hp < GameState.get_max_hp():
		var old_hp: int = GameState.hp
		GameState.hp = mini(GameState.get_max_hp(), GameState.hp + steal)
		if GameState.hp > old_hp:
			Fx.float_text(get_parent(), global_position + Vector2(0, -6), "+%d 吸血" % (GameState.hp - old_hp), Color("#e85d68"))


func take_damage(raw_dmg: int, knock_vec: Vector2, cause: String = "深渊怪物") -> void:
	take_ballistic_damage(raw_dmg, float(raw_dmg) * 0.45, 2, knock_vec, cause)


func take_ballistic_damage(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2, cause: String = "深渊怪物") -> void:
	if _invuln_timer > 0.0 or GameState.hp <= 0:
		return
	var prot: Dictionary = GameState.get_armor_protection()
	var res: Dictionary = ItemDB.compute_ballistic_damage(
		float(raw_dmg), armor_dmg, pen_level,
		int(prot["armor_class"]), float(prot["cur_dur"]), float(prot["max_dur"])
	)
	var final_dmg: int = int(res["flesh_dmg"])
	GameState.apply_armor_wear(float(res["armor_wear"]))
	GameState.hp = maxi(0, GameState.hp - final_dmg)
	_invuln_timer = 0.55
	grapple_active = false
	velocity = knock_vec
	var out_str: String = str(res["outcome"])
	if out_str == "block":
		AudioManager.play_sfx("sfx_parry", -4.0, 0.1)
		Fx.play_vfx(get_parent(), "shield-block", global_position + Vector2(0, -16), 0.40)
		Fx.float_text(get_parent(), global_position, "护甲格挡 -%d" % final_dmg, Color("#8ce6eb"))
	else:
		AudioManager.play_sfx("sfx_hit", -3.0, 0.1)
		Fx.play_vfx(get_parent(), "bleeding", global_position + Vector2(0, -16), 0.40)
		Fx.camera_shake(get_tree(), 4.2, 0.14)
		Fx.float_text(get_parent(), global_position, "-%d%s" % [final_dmg, " (破甲)" if out_str == "pen" else ""], Color("#e85d68"))
	if GameState.hp <= 0:
		died.emit(cause)
