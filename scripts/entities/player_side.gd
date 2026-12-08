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
var _air_jumps_left: int = 0
var _drop_plat_timer: float = 0.0
var _action_cd: float = 0.0
var _invuln_timer: float = 0.0
var _spike_cd: float = 0.0
var _peak_fall_speed: float = 0.0
var _was_jump_down: bool = false
var _hp_regen_acc: float = 0.0
var _shield_guard_timer: float = 0.0
var _flail_fx_timer: float = 0.0
var _flail_fx_target: Vector2 = Vector2.ZERO
var _roll_crit_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_t: float = 0.0
var _attack_buf_t: float = 0.0
var _parry_window: float = 0.0
var _parry_cd: float = 0.0
var _parry_crit_timer: float = 0.0
var slow_timer: float = 0.0

# Dodge Roll & Stamina
var roll_timer: float = 0.0
var roll_dir: float = 1.0
var _roll_cd: float = 0.0

# Active Reload & Channeled Medical Use
var reload_timer: float = 0.0
var reload_total: float = 1.0
var med_timer: float = 0.0
var med_total: float = 1.0
var med_item_id: String = ""
var _status_tick_t: float = 0.0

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
	# When TileWorld uses Terraria per-tile RGB lighting, the player's dynamic light
	# (handheld torch / miner helmet) is propagated cleanly through TileWorld with real wall occlusion!
	if tile_world != null and tile_world.use_terraria_lighting:
		return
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
		elif kc == KEY_C:
			try_place_tile_item("item_rope", TileWorld.T_ROPE, get_global_mouse_position())
		elif kc == KEY_G:
			try_throw_bomb(get_global_mouse_position())
		elif kc == KEY_H:
			start_smart_medical_channel()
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
	var am: Dictionary = GameState.get_accessory_modifiers()
	var stam_cost: float = 22.0 * float(am["roll_stam_mult"])
	if roll_timer > 0.0 or _roll_cd > 0.0 or GameState.stamina < stam_cost:
		return false
	med_timer = 0.0
	med_item_id = ""
	GameState.stamina -= stam_cost
	roll_timer = 0.30
	_roll_cd = maxf(0.25, 0.55 * float(am["roll_cd_mult"]))
	_invuln_timer = maxf(_invuln_timer, 0.34 + float(am["roll_iframe_bonus"]))
	if float(am["roll_crit_window"]) > 0.0:
		_roll_crit_timer = float(am["roll_crit_window"])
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


func start_smart_medical_channel() -> bool:
	if med_timer > 0.0:
		return false
	var pick: String = ""
	if GameState.bleeding_time > 0.0 and GameState.count_carried_item("med_bandage") > 0:
		pick = "med_bandage"
	elif GameState.fracture_time > 0.0 and GameState.count_carried_item("med_splint") > 0:
		pick = "med_splint"
	elif GameState.poison_time > 0.0 and GameState.count_carried_item("med_antidote") > 0:
		pick = "med_antidote"
	elif GameState.hp < GameState.get_max_hp():
		if GameState.count_carried_item("pot_heal") > 0: pick = "pot_heal"
		elif GameState.count_carried_item("pot_crimson_elixir") > 0: pick = "pot_crimson_elixir"
		elif GameState.count_carried_item("med_bandage") > 0: pick = "med_bandage"
	if pick == "":
		Fx.float_text(get_parent(), global_position, "无需治疗或缺少对应医疗品", Color("#ded5d8"))
		return false
	return start_med_channel(pick)


func start_med_channel(item_id: String) -> bool:
	if med_timer > 0.0 or GameState.count_carried_item(item_id) <= 0:
		return false
	var d: Dictionary = ItemDB.get_item(item_id)
	med_item_id = item_id
	med_total = float(d.get("use_sec", 1.8)) / maxf(0.5, GameState.get_med_speed_mult())
	med_timer = med_total
	AudioManager.play_sfx("sfx_rummage", -6.0, 0.1)
	Fx.float_text(get_parent(), global_position, "使用 %s..." % str(d.get("name", "")), Color("#8ce6eb"))
	return true


func _complete_med_channel() -> void:
	var mid: String = med_item_id
	med_item_id = ""
	if mid == "" or GameState.consume_carried_item(mid, 1) <= 0:
		return
	var d: Dictionary = ItemDB.get_item(mid)
	var cures: String = str(d.get("cures", ""))
	if cures == "bleed" or cures == "all": GameState.bleeding_time = 0.0
	if cures == "fracture" or cures == "all": GameState.fracture_time = 0.0
	if cures == "poison" or cures == "all": GameState.poison_time = 0.0
	var h_amt: int = int(round(float(d.get("heal", 0)) * (1.0 + float(GameState.get_accessory_modifiers()["heal_bonus"]))))
	if h_amt > 0:
		heal(h_amt)
	if mid == "pot_crimson_elixir":
		GameState.stamina = GameState.get_max_stamina()
	var f_dur: float = float(d.get("buff_feather", 0.0))
	if f_dur > 0.0:
		GameState.feather_buff_time = maxf(GameState.feather_buff_time, f_dur)
	AudioManager.play_sfx("sfx_reveal", -5.0, 0.08)
	GameState.state_changed.emit()


func _physics_process(delta: float) -> void:
	if GameState.feather_buff_time > 0.0:
		GameState.feather_buff_time = maxf(0.0, GameState.feather_buff_time - delta)
	if _action_cd > 0.0: _action_cd -= delta
	if _invuln_timer > 0.0: _invuln_timer -= delta
	if _spike_cd > 0.0: _spike_cd -= delta
	if _roll_cd > 0.0: _roll_cd -= delta
	if _shield_guard_timer > 0.0: _shield_guard_timer -= delta
	if _flail_fx_timer > 0.0: _flail_fx_timer -= delta
	if _roll_crit_timer > 0.0: _roll_crit_timer -= delta
	if _combo_reset_t > 0.0:
		_combo_reset_t -= delta
		if _combo_reset_t <= 0.0:
			_combo_step = 0
	if _attack_buf_t > 0.0: _attack_buf_t -= delta
	if _parry_window > 0.0: _parry_window -= delta
	if _parry_cd > 0.0: _parry_cd -= delta
	if _parry_crit_timer > 0.0: _parry_crit_timer -= delta
	if slow_timer > 0.0: slow_timer -= delta

	var am: Dictionary = GameState.get_accessory_modifiers()
	if bool(am["immune_bleed"]): GameState.bleeding_time = 0.0
	if bool(am["immune_fracture"]): GameState.fracture_time = 0.0
	if bool(am["immune_poison"]): GameState.poison_time = 0.0

	# Passive HP regen accessory (Band of Regeneration)
	var hp_reg: float = float(am["hp_regen"])
	if hp_reg > 0.0 and GameState.hp > 0 and GameState.hp < GameState.get_max_hp():
		_hp_regen_acc += hp_reg * delta
		if _hp_regen_acc >= 2.0:
			_hp_regen_acc -= 2.0
			heal(2, true)

	# Status debuff timers (Bleeding / Fracture / Poison)
	if GameState.bleeding_time > 0.0: GameState.bleeding_time = maxf(0.0, GameState.bleeding_time - delta)
	if GameState.fracture_time > 0.0: GameState.fracture_time = maxf(0.0, GameState.fracture_time - delta)
	if GameState.poison_time > 0.0: GameState.poison_time = maxf(0.0, GameState.poison_time - delta)
	if GameState.bleeding_time > 0.0 or GameState.poison_time > 0.0:
		_status_tick_t += delta
		if _status_tick_t >= 1.6:
			_status_tick_t = 0.0
			var dot: int = (2 if GameState.bleeding_time > 0.0 else 0) + (2 if GameState.poison_time > 0.0 else 0)
			GameState.hp = maxi(0, GameState.hp - dot)
			Fx.float_text(get_parent(), global_position, "-%d (%s)" % [dot, "流血" if GameState.bleeding_time > 0.0 else "中毒"], Color("#e85d68"))
			if GameState.hp <= 0:
				died.emit("失血/毒素耗竭")
				return

	# Channeled Medical Progress
	if med_timer > 0.0:
		med_timer -= delta
		if med_timer <= 0.0:
			med_timer = 0.0
			_complete_med_channel()

	# Stamina regeneration
	if roll_timer <= 0.0:
		var st_regen: float = 26.0 * (1.0 + float(am["stamina_regen_bonus"]))
		GameState.stamina = minf(GameState.get_max_stamina(), GameState.stamina + st_regen * delta)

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

	# Check Climbing Rope tile overlap!
	var on_rope: bool = false
	if tile_world != null:
		var ptc_r: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, -14))
		on_rope = (tile_world.get_tile(ptc_r.x, ptc_r.y) == TileWorld.T_ROPE)

	if roll_timer > 0.0:
		roll_timer -= delta
		velocity.x = roll_dir * 245.0
		velocity.y = minf(velocity.y + GRAVITY * 0.65 * delta, MAX_FALL)
	elif on_rope and not grapple_active and (jump_held or down_held):
		velocity.x = move_x * 90.0
		velocity.y = -115.0 if jump_held else 125.0
		_peak_fall_speed = 0.0
		_air_jumps_left = GameState.get_total_extra_jumps()
	elif not grapple_active:
		var enc_tier: int = GameState.get_encumbrance_tier()
		var enc_mult: float = 0.68 if enc_tier == 2 else (0.85 if enc_tier == 1 else 1.0)
		var med_mult: float = 0.52 if med_timer > 0.0 else 1.0
		var frac_mult: float = 0.72 if GameState.fracture_time > 0.0 else 1.0
		var slow_mult: float = 0.60 if slow_timer > 0.0 else 1.0
		var spd: float = BASE_MOVE_SPEED * enc_mult * med_mult * frac_mult * slow_mult * (1.0 + float(am["speed_bonus"]) + float(GameState.raid_run_buffs.get("speed_bonus", 0.0))) * (1.20 if GameState.feather_buff_time > 0.0 else 1.0)
		var accel: float = 1150.0 if is_on_floor() else 780.0
		velocity.x = move_toward(velocity.x, move_x * spd, accel * delta)

		if is_on_floor():
			if tile_world != null and tile_world.destructible and _peak_fall_speed > 355.0 and GameState.feather_buff_time <= 0.0 and not bool(am["no_fall_dmg"]):
				var fall_dmg: int = int((_peak_fall_speed - 345.0) * 0.35)
				if fall_dmg >= 6:
					if not bool(am["immune_fracture"]):
						GameState.fracture_time = maxf(GameState.fracture_time, 24.0)
						Fx.float_text(get_parent(), global_position + Vector2(0, -14), "坠落骨折!(-28%移速)", Color("#ff5c6c"))
					take_ballistic_damage(fall_dmg, 0.0, 6, Vector2(0, -60), "高处坠落")
			_peak_fall_speed = 0.0
			_coyote_timer = 0.11
			_air_jumps_left = GameState.get_total_extra_jumps()
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
			var g_mult: float = (0.55 if (GameState.feather_buff_time > 0.0 and velocity.y > 0.0) else 1.0) * (1.0 - clampf(float(am["low_gravity"]), 0.0, 0.55))
			if bool(am["wall_slide"]) and is_on_wall() and velocity.y > 45.0:
				velocity.y = 45.0
				_peak_fall_speed = 0.0
			else:
				velocity.y = minf(velocity.y + GRAVITY * g_mult * delta, MAX_FALL * g_mult)
			if velocity.y > _peak_fall_speed:
				_peak_fall_speed = velocity.y

		if _jump_buf_timer > 0.0:
			var j_mult: float = (0.90 if enc_tier == 2 else 1.0) * (0.82 if GameState.fracture_time > 0.0 else 1.0) * (1.0 + float(am["jump_bonus"]))
			if _coyote_timer > 0.0:
				velocity.y = JUMP_VEL * j_mult
				_coyote_timer = 0.0
				_jump_buf_timer = 0.0
				_peak_fall_speed = 0.0
			elif _air_jumps_left > 0:
				_air_jumps_left -= 1
				_jump_buf_timer = 0.0
				velocity.y = DOUBLE_JUMP_VEL * (1.0 + float(am["jump_bonus"]) * 0.6)
				_peak_fall_speed = 0.0
				AudioManager.play_sfx("sfx_slash", -9.0, 0.25)
				Fx.play_vfx(get_parent(), "poof", global_position + Vector2(0, -8), 0.36, 0.0, false, false, 8, Color("#e85d68"))

		if not jump_held and velocity.y < -95.0:
			velocity.y *= 0.62

	move_and_slide()

	if tile_world != null:
		var body_tc: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, -10))
		if tile_world.get_tile(body_tc.x, body_tc.y) == TileWorld.T_WEB:
			slow_timer = maxf(slow_timer, 0.25)
		if is_on_floor():
			var below_tc: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, 4))
			if tile_world.get_tile(below_tc.x, below_tc.y) == TileWorld.T_CRACKED_FLOOR:
				tile_world.trigger_cracked_floor(below_tc.x, below_tc.y)
		if _spike_cd <= 0.0:
			var foot_tc: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, -4))
			if tile_world.get_tile(foot_tc.x, foot_tc.y) == TileWorld.T_SPIKE:
				_spike_cd = 0.75
				if GameState.active_partner_id != "ignis" and not bool(am["immune_spike"]):
					take_ballistic_damage(15, 6.0, 2, Vector2(-facing * 80.0, -170.0), "地牢尖刺机关")

	var mpos: Vector2 = get_global_mouse_position()
	if not controls_locked and not build_mode_override and roll_timer <= 0.0:
		if absf(mpos.x - global_position.x) > 3.0:
			facing = 1 if mpos.x >= global_position.x else -1
		elif absf(move_x) > 0.1:
			facing = 1 if move_x > 0.0 else -1

		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if _action_cd > 0.0 and active_slot == 0:
				_attack_buf_t = 0.14
			else:
				perform_primary_action(mpos)
		elif _attack_buf_t > 0.0 and _action_cd <= 0.0 and active_slot == 0:
			_attack_buf_t = 0.0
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

	if _flail_fx_timer > 0.0:
		var f_orig := Vector2(0, -18)
		var f_end: Vector2 = to_local(_flail_fx_target)
		draw_line(f_orig, f_end, Color("#100c16"), 3.2)
		draw_line(f_orig, f_end, Color("#9c9ab5"), 1.4)
		draw_circle(f_end, 6.0, Color("#100c16"))
		draw_circle(f_end, 4.4, Color("#e85d68"))

	if _parry_window > 0.0:
		draw_arc(Vector2(facing * 12, -18), 16.0, -1.25 if facing > 0 else PI - 1.25, 1.25 if facing > 0 else PI + 1.25, 12, Color("#fae078"), 3.2)
	elif _shield_guard_timer > 0.0:
		draw_arc(Vector2(facing * 10, -18), 14.0, -1.1 if facing > 0 else PI - 1.1, 1.1 if facing > 0 else PI + 1.1, 10, Color("#8ce6eb"), 2.5)

	# Reload or Channeled Med progress bar over player head
	if reload_timer > 0.0 and reload_total > 0.0:
		var ratio: float = 1.0 - clampf(reload_timer / reload_total, 0.0, 1.0)
		draw_rect(Rect2(-14, -44, 28, 5), Color("#100c16"))
		draw_rect(Rect2(-13, -43, 26.0 * ratio, 3), Color("#fae078"))
	elif med_timer > 0.0 and med_total > 0.0:
		var mr: float = 1.0 - clampf(med_timer / med_total, 0.0, 1.0)
		draw_rect(Rect2(-16, -46, 32, 5), Color("#100c16"))
		draw_rect(Rect2(-15, -45, 30.0 * mr, 3), Color("#6ee08a"))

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
	var am: Dictionary = GameState.get_accessory_modifiers()
	var max_range: float = (255.0 if GameState.active_partner_id == "arachne" else 176.0) * (1.0 + float(am["grapple_range_bonus"]))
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
				_air_jumps_left = GameState.get_total_extra_jumps()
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


func try_parry() -> bool:
	if _parry_cd > 0.0 or roll_timer > 0.0 or med_timer > 0.0:
		return false
	_parry_window = 0.22
	_parry_cd = 0.72
	_shield_guard_timer = maxf(_shield_guard_timer, 0.28)
	AudioManager.play_sfx("sfx_parry", -7.0, 0.22)
	return true


func is_parry_active() -> bool:
	return _parry_window > 0.0


func on_parry_success(attacker: Node = null) -> void:
	_parry_window = 0.0
	_parry_cd = 0.20
	_invuln_timer = maxf(_invuln_timer, 0.35)
	_parry_crit_timer = 2.0
	GameState.stamina = minf(GameState.get_max_stamina(), GameState.stamina + 22.0)
	AudioManager.play_sfx("sfx_parry", -1.0, 0.05)
	Fx.play_vfx(get_parent(), "shield-block", global_position + Vector2(facing * 10, -18), 0.55)
	Fx.hitstop(get_tree(), 0.08)
	Fx.camera_shake(get_tree(), 4.5, 0.14)
	Fx.float_text(get_parent(), global_position + Vector2(0, -24), "★ 完美弹反! 下击必暴!", Color("#fae078"))
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("apply_stun"):
		attacker.call("apply_stun", 1.6)


func perform_secondary_action(target_pos: Vector2) -> void:
	if active_slot == 0:
		try_parry()
		return
	if _action_cd > 0.0:
		return
	if tile_world != null and tile_world.destructible:
		if try_place_tile_item("item_platform", TileWorld.T_PLATFORM, target_pos):
			_action_cd = 0.13


func _attack_with_weapon(target_pos: Vector2) -> void:
	if med_timer > 0.0:
		return
	var wdef: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
	if wdef.is_empty():
		return
	var wmods: Dictionary = GameState.get_weapon_mod_stats(GameState.equipped_weapon)
	var am: Dictionary = GameState.get_accessory_modifiers()
	var wtype: String = str(wdef.get("wtype", "melee"))
	var subtype: String = str(wdef.get("subtype", ""))
	var stam_cost: float = float(wdef.get("stamina_cost", 0.0))
	if stam_cost > 0.0 and GameState.stamina < stam_cost * 0.5:
		return
	GameState.stamina = maxf(0.0, GameState.stamina - stam_cost)

	var origin := rig.aim_muzzle_at(target_pos) if rig != null else global_position + Vector2(0, -19)
	var aim_dir: Vector2 = (target_pos - (global_position + Vector2(0, -19))).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(facing, 0)

	var low_hp_active: bool = float(GameState.hp) < float(GameState.get_max_hp()) * 0.5
	var low_hp_b: float = float(am["low_hp_dmg_bonus"]) if low_hp_active else 0.0
	var dmg_mult: float = (1.25 if (grapple_active and GameState.active_partner_id == "arachne") else 1.0) * float(wmods["dmg_mult"]) * (1.0 + float(am["all_dmg_bonus"]) + low_hp_b)
	if subtype in ["shortbow", "longbow", "crossbow"]:
		dmg_mult *= (1.0 + float(am["bow_dmg_bonus"]))
	elif subtype in ["matchlock", "handcannon"]:
		dmg_mult *= (1.0 + float(am["gun_dmg_bonus"]))
	var dmg: int = int(round(float(wdef.get("damage", 18)) * dmg_mult))
	var armor_dmg: float = float(wdef.get("armor_dmg", 10.0)) * (1.0 + float(am["armor_dmg_bonus"]))
	var pen: int = int(wdef.get("pen_level", 1)) + GameState.get_extra_pen_bonus() + int(wmods["pen_bonus"])
	var guaranteed_crit: bool = (_roll_crit_timer > 0.0) or (_parry_crit_timer > 0.0)
	if guaranteed_crit:
		_roll_crit_timer = 0.0
		_parry_crit_timer = 0.0
	var crit: float = 1.0 if guaranteed_crit else minf(0.85, float(wdef.get("crit_chance", 0.12)) + float(wmods["crit_bonus"]) + float(am["all_crit_bonus"]))
	var crit_mult: float = minf(2.25, 1.5 + float(am["crit_mult_bonus"]))
	var kb: float = float(wdef.get("knockback", 140.0))
	var noise_mult: float = (0.55 if GameState.has_raid_modifier("quiet_abyss") else 1.0) * float(wmods["noise_mult"]) * float(am["noise_mult"])
	var cd_mult: float = float(wmods["cd_mult"])

	if wtype == "melee":
		var m_spd: float = 1.0 + float(am["melee_spd_bonus"]) + (float(am["low_hp_spd_bonus"]) if low_hp_active else 0.0)
		var combo_mult: float = 1.0 if _combo_step == 0 else (1.05 if _combo_step == 1 else 1.35)
		var is_finisher: bool = (_combo_step == 2)
		_combo_step = (_combo_step + 1) % 3
		_combo_reset_t = 0.85
		_action_cd = float(wdef.get("cooldown", 0.35)) * cd_mult / maxf(0.5, m_spd) * (1.12 if is_finisher else 1.0)
		if rig != null: rig.trigger_swing()
		var reach: float = float(wdef.get("reach", 42.0)) * (1.0 + float(am["melee_reach_bonus"])) * (1.22 if is_finisher else 1.0)
		kb *= (1.0 + float(am["melee_kb_bonus"])) * (1.35 if is_finisher else 1.0)
		dmg = int(round(float(dmg) * combo_mult))
		var is_heavy: bool = is_finisher or bool(wdef.get("beam", false)) or subtype in ["axe", "mace", "flail"]
		if subtype == "shield":
			_shield_guard_timer = 0.55
		elif subtype == "flail":
			_flail_fx_timer = 0.22
			_flail_fx_target = global_position + Vector2(0, -19) + aim_dir * reach
		AudioManager.play_sfx("sfx_parry" if subtype == "shield" else ("sfx_heavy_swing" if is_heavy else "sfx_slash"), -5.0, 0.1)
		Fx.play_vfx(get_parent(), "heavy-cleave" if is_heavy else "sword-slash",
			global_position + Vector2(0, -19) + aim_dir * (reach * 0.55), 0.54 if is_finisher else 0.44, aim_dir.angle())
		var min_dot: float = -1.0 if subtype == "flail" else (0.72 if subtype == "spear" else 0.12)
		# Melee can also smash shootable props (barrels, boss cores, totems!)
		for st in get_tree().get_nodes_in_group("shootable_prop"):
			if not is_instance_valid(st): continue
			var s2d := st as Node2D
			if (s2d.global_position - (global_position + Vector2(0, -19))).length() <= reach + 14.0:
				if st.has_method("on_shot_hit"):
					st.call("on_shot_hit")
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e): continue
			var e2d := e as Node2D
			var to_e: Vector2 = (e2d.global_position + Vector2(0, -16)) - (global_position + Vector2(0, -19))
			var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0
			if to_e.length() <= reach + hit_r and (to_e.length() < 16.0 or to_e.normalized().dot(aim_dir) > min_dot):
				var is_c: bool = randf() < crit
				var fd: int = int(round(float(dmg) * (crit_mult if is_c else 1.0)))
				if e.has_method("take_ballistic_hit"):
					e.call("take_ballistic_hit", fd, armor_dmg, pen, (aim_dir + Vector2(0, -0.25)).normalized() * kb, is_c, true)
				Fx.hitstop(get_tree(), 0.05 if is_finisher else 0.028)
				Fx.camera_shake(get_tree(), 4.2 if is_finisher else 2.6, 0.11)
		if bool(wdef.get("beam", false)):
			var bcol := Color(str(wdef.get("proj_color", "#e85d68")))
			Projectile.spawn(get_parent(), tile_world, origin, aim_dir * float(wdef.get("proj_speed", 330.0)),
				int(round(float(dmg) * 0.80)), kb * 0.75, bcol, true, 0, 2, true, pen, armor_dmg * 0.8, crit, 0.0, 0.0, crit_mult)
	elif wtype == "ranged":
		var mag_cnt: int = int(GameState.primary_mag.get("count", 0))
		if mag_cnt <= 0:
			start_reload()
			return
		var save_ammo: bool = (subtype in ["shortbow", "longbow", "crossbow"]) and (randf() < float(am["ammo_save_chance"]))
		if not save_ammo:
			GameState.primary_mag["count"] = mag_cnt - 1
		var aid: String = str(GameState.primary_mag.get("ammo_id", "ammo_lead"))
		var adef: Dictionary = ItemDB.get_item(aid)
		pen = maxi(int(wdef.get("pen_level", 1)), int(adef.get("pen_level", 1))) + GameState.get_extra_pen_bonus() + int(wmods["pen_bonus"])
		dmg = int(round(float(dmg) * float(adef.get("dmg_mult", 1.0))))
		armor_dmg *= float(adef.get("armor_dmg_mult", 1.0))
		crit = 1.0 if guaranteed_crit else minf(0.85, crit + float(am["ranged_crit_bonus"]))

		_action_cd = float(wdef.get("cooldown", 0.35)) * cd_mult
		if rig != null: rig.trigger_recoil()
		var pellets: int = maxi(1, int(wdef.get("pellets", 1)))
		var is_cannon: bool = (subtype == "handcannon" or pellets > 2)
		var is_gun: bool = (subtype == "matchlock")
		AudioManager.play_sfx("sfx_shotgun" if is_cannon else ("sfx_gunshot" if is_gun else "sfx_crossbow"), -4.0, 0.08)
		if is_cannon or is_gun:
			Fx.play_vfx(get_parent(), "muzzle-shotgun" if is_cannon else "muzzle-pistol", origin, 0.36, aim_dir.angle())
			# Snappy firearm recoil pushback!
			velocity.x -= aim_dir.x * (115.0 if is_cannon else 68.0)
		Fx.camera_shake(get_tree(), 3.6 if (is_cannon or is_gun) else 1.4, 0.10)
		var pcol := Color(str(wdef.get("proj_color", "#fae078")))
		var pspd: float = float(wdef.get("proj_speed", 460.0)) * (1.0 + float(am["proj_speed_bonus"]))
		var p_grav: float = float(wdef.get("gravity_scale", 0.0))
		var base_blast: float = float(wdef.get("blast_radius", 0.0))
		if bool(am["gun_explosive_rounds"]) and (is_gun or subtype == "handcannon"):
			base_blast = maxf(base_blast, 34.0)
		var p_blast: float = base_blast * (1.0 + float(am["blast_bonus"]))
		var p_pierce: int = int(wdef.get("pierce", 0)) + int(am["pierce_bonus"])
		var p_bounce: int = int(wdef.get("bounces", 0)) + int(am["bounce_bonus"])
		var p_bdmg: float = float(am["bounce_dmg_bonus"])
		for i in range(pellets):
			var spread: float = randf_range(-0.14, 0.14) if pellets > 1 else randf_range(-0.018, 0.018)
			var pdir: Vector2 = aim_dir.rotated(spread)
			Projectile.spawn(get_parent(), tile_world, origin, pdir * pspd, dmg, kb / float(pellets), pcol, true,
				p_bounce, p_pierce, false, pen, armor_dmg, crit, p_grav, p_blast, crit_mult, p_bdmg)
		if tile_world != null:
			tile_world.noise_emitted.emit(global_position, float(wdef.get("noise", 75.0)) * noise_mult)
		GameState.state_changed.emit()
	elif wtype == "magic":
		_action_cd = float(wdef.get("cooldown", 0.36)) * cd_mult
		if rig != null: rig.trigger_swing()
		AudioManager.play_sfx("sfx_arcane", -5.0, 0.1)
		var mcol := Color(str(wdef.get("proj_color", "#cfa8f5")))
		Projectile.spawn(get_parent(), tile_world, origin, aim_dir * float(wdef.get("proj_speed", 300.0)),
			dmg, kb, mcol, true, int(wdef.get("bounces", 4)) + int(am["bounce_bonus"]),
			int(wdef.get("pierce", 0)) + int(am["pierce_bonus"]), false, pen, armor_dmg, crit, 0.0, 0.0, crit_mult)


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
	if target_pos.distance_to(origin) > MINE_REACH_PX + GameState.get_reach_bonus():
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


func take_ballistic_damage(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2, cause: String = "深渊怪物", attacker: Node = null) -> void:
	if _invuln_timer > 0.0 or GameState.hp <= 0:
		return
	if _parry_window > 0.0:
		on_parry_success(attacker)
		return
	var am: Dictionary = GameState.get_accessory_modifiers()
	var prot: Dictionary = GameState.get_armor_protection()
	var res: Dictionary = ItemDB.compute_ballistic_damage(
		float(raw_dmg), armor_dmg, pen_level,
		int(prot["armor_class"]), float(prot["cur_dur"]), float(prot["max_dur"])
	)
	var final_dmg: int = int(res["flesh_dmg"])
	# Equipped Shield active/passive damage reduction (subject to 82% global total DR cap!)
	var wdef: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
	var shd_block: float = float(wdef.get("block_pct", 0.0))
	if shd_block > 0.0:
		var eff_b: float = minf(0.82, shd_block + (0.15 if _shield_guard_timer > 0.0 else 0.0))
		final_dmg = int(round(float(final_dmg) * (1.0 - eff_b)))
	# Global 82% combined damage reduction cap -> minimum 18% of raw_dmg (or 1)
	final_dmg = maxi(1, maxi(final_dmg, int(floor(float(raw_dmg) * 0.18))))
	GameState.apply_armor_wear(float(res["armor_wear"]))
	GameState.hp = maxi(0, GameState.hp - final_dmg)
	_invuln_timer = 0.55
	grapple_active = false
	if not GameState.has_knockback_immunity():
		velocity = knock_vec
	# Thorns Ring reflection to nearby enemies
	var thorns: float = float(am["thorns_pct"])
	if thorns > 0.0:
		var refl: int = maxi(2, int(round(float(raw_dmg) * thorns)))
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and (e as Node2D).global_position.distance_to(global_position) <= 56.0:
				if e.has_method("take_ballistic_hit"):
					e.call("take_ballistic_hit", refl, 4.0, 3, Vector2.ZERO, false, false)
	var out_str: String = str(res["outcome"])
	if out_str == "block" or shd_block > 0.0:
		AudioManager.play_sfx("sfx_parry", -4.0, 0.1)
		Fx.play_vfx(get_parent(), "shield-block", global_position + Vector2(0, -16), 0.40)
		Fx.float_text(get_parent(), global_position, "%s -%d" % ["盾牌格挡" if shd_block > 0.0 else "护甲格挡", final_dmg], Color("#8ce6eb"))
	else:
		AudioManager.play_sfx("sfx_hit", -3.0, 0.1)
		Fx.play_vfx(get_parent(), "bleeding", global_position + Vector2(0, -16), 0.40)
		Fx.camera_shake(get_tree(), 4.2, 0.14)
		Fx.float_text(get_parent(), global_position, "-%d%s" % [final_dmg, " (破甲)" if out_str == "pen" else ""], Color("#e85d68"))
	if GameState.hp <= 0:
		if bool(am["revive_totem"]) and not GameState.phoenix_revive_used:
			GameState.phoenix_revive_used = true
			GameState.hp = maxi(25, int(round(float(GameState.get_max_hp()) * 0.50)))
			_invuln_timer = 3.0
			Fx.play_vfx(get_parent(), "heal", global_position + Vector2(0, -16), 0.6)
			Fx.float_text(get_parent(), global_position + Vector2(0, -24), "★ 不死鸟图腾触发！50%血量+3秒无敌！", Color("#fae078"))
			AudioManager.play_sfx("sfx_reveal", -2.0, 0.05)
			return
		died.emit(cause)
