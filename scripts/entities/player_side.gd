class_name PlayerSide
extends CharacterBody2D

const ARMOR_FX := preload("res://scripts/effects/armor_feedback.gd")
## 泰拉瑞亚 × 暗区深度横版角色控制器 v2：
## - 模块化分层骨骼绑定 CharacterRig + 完整动画状态机
## - Shift 翻滚闪避（无敌帧 + 耐力消耗 + PixelFX 烟尘）
## - R 键主动换弹（从战术胸挂/背包读取穿甲弹）+ X 键秒切主/副武器
## - 暗区弹道护甲防弹等级 vs 穿透等级抗伤 + 耐久损耗 + 负重移速衰减
## - 钩爪摆荡(F) + 阿拉克涅倒挂增伤 + 薇薇安蝠翼二段跳与吸血 + 赛琳宝箱透视

signal died(cause: String)
signal hotbar_changed(slot_idx: int)
signal damage_received(amount: int, cause: String)

const Moves := preload("res://scripts/combat/move_book.gd")
const BASE_MOVE_SPEED: float = 144.0
const NO_GRAPPLE_CELL := Vector2i(-1, -1)
const GRAVITY: float = 720.0
const JUMP_VEL: float = -278.0
const DOUBLE_JUMP_VEL: float = -252.0
const MAX_FALL: float = 560.0
const SAFE_FALL_SPEED := 420.0
const HARD_FALL_SPEED := 530.0
enum Impact { NORMAL, CRUSH, FALL, GROUND }
const MINE_REACH_PX: float = 92.0
const HARDWARE := preload("res://assets/vfx/combat_hardware.png")
const HARDWARE_SIZE := Vector2(48, 48)

var tile_world: TileWorld = null
var _immersion := 0
var _heat_wait := 0.0
var carry_weapon_low := false
var controls_locked: bool = false
var raid_resolved := false
var build_mode_override: bool = false

# Hotbar modes: 0=主武器, 1=矿镐, 2=火把, 3=木平台, 4=爆破弹, 5=愈合药
var active_slot: int = 0
var facing: int = 1

var _coyote_timer: float = 0.0
var _jump_buf_timer: float = 0.0
var _air_jumps_left: int = 0
var _drop_plat_timer: float = 0.0
var _action_cd: float = 0.0
var _ranged_release_left := 0.0
var _ranged_release_angle := 0.0
var _invuln_timer: float = 0.0
var _damage_flash := false
var rescue_mark: StringName
var _spike_cd: float = 0.0
var _peak_fall_speed: float = 0.0
var _cushioned_fall := false
var _buffered_peak := 0.0
var _landing_stagger := 0.0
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
var _parry_duration := 0.0
var _parry_cd: float = 0.0
var _parry_crit_timer: float = 0.0
var slow_timer: float = 0.0
var _hitstop_t: float = 0.0

# P0 近战三段式时间轴（前摇 / 判定 / 后摇）与单挥单顿帧控制
enum MeleePhase { NONE, WINDUP, ACTIVE, RECOVERY }
var _melee_phase: int = MeleePhase.NONE
var _melee_phase_t: float = 0.0
var _melee_data: Dictionary = {}
var _melee_hit_ids: Dictionary = {}
var _melee_hitstop_fired: bool = false

# P1/P2/P3 武器专属副技能、蓄力/旋风链轮、主动换弹时机条与主副瞬切连携攻击
var _alt_skill_cd: float = 0.0
var _sight_time := 0.0
const SIGHT_FULL := 0.48
var _iron_brace_timer: float = 0.0
var _rest_wait := 0.0
var _step_distance := 0.0
var _step_speed := 0.0
var _last_tap := 0
var _tap_time := 0.0
var _dash_side := 0
var _dash_window := 0.0
var _dash_hits := 0
var _vault_window := 0.0
var _vault_time := 0.0
var _pending_button := 0
var _pending_time := 0.0
var _pending_up := false
var _pending_axis := 0.0
var _wait_release := false
var _blocked_clicks := {}
var _on_rope := false
var _pad_direction := 0
var _queued_move := ""
var _queued_target := Vector2.ZERO
var _press_move := ""
var _charge_hold_t: float = 0.0
var _charge_ready_pinged: bool = false
var _was_lmb_down: bool = false
var _was_rmb_down: bool = false
var _flail_spin_tick: float = 0.0
var _flail_spin_angle: float = 0.0
var _flail_sweep_radius := 0.0
var _prepared_weapon: ItemInstance
var _active_reload_buff: bool:
	get: return _prepared_weapon != null and _prepared_weapon == GameState.equip_slots.primary
var _reload_jammed: bool = false
var _swap_damage_mult := 1.0
var _swap_combo_t: float = 0.0
var _last_hit_kind: String = ""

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
var _grapple_enemy: Node2D = null
var _grapple_pull_enemy: bool = false
var _grapple_aim_cell := NO_GRAPPLE_CELL

# 运动态 × 武器联动状态（跳斩滞空 / 凌空缓降 / 重武下坠 / 飞索脱钩惯性 / 下劈落刃居合）
var _slingshot_t: float = 0.0
var _slingshot_vel: Vector2 = Vector2.ZERO
var _air_hover_t: float = 0.0
var _air_slowfall_t: float = 0.0
var _air_slowfall_budget: float = 0.55
var _plunge_active: bool = false
var _plunge_subtype: String = ""
var _plunge_dir: Vector2 = Vector2.DOWN
var _plunge_start_y: float = 0.0
var _plunge_data: Dictionary = {}
var _plunge_hit_ids: Dictionary = {}
var _post_pogo_iaido_t: float = 0.0

# Layered Skeletal Rig & Lantern
var rig: CharacterRig = null
var player_light: PointLight2D = null
var _crosshair_applied: bool = false
const CURSOR_CENTER := 18
static var _crosshair_tex: Texture2D = null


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
	rig.footfall.connect(_footfall)
	add_child(rig)
	_refresh_held_sprite()


func _footfall() -> void:
	if AudioManager.muted or not is_on_floor(): return
	var surface := TileWorld.T_EMPTY
	if tile_world != null:
		var tile := tile_world.world_to_tile(global_position + Vector2.DOWN * 2)
		surface = tile_world.get_tile(tile.x, tile.y)
	if surface in [TileWorld.T_PLATFORM, TileWorld.T_WOOD_BEAM]:
		AudioManager.play_sfx("sfx_step_wood", -7.0, 0.055, 110)
	elif surface in [TileWorld.T_GRASS, TileWorld.T_DIRT, TileWorld.T_FUNGAL_ROCK]:
		AudioManager.play_sfx("sfx_step_loam", -10.0, 0.065, 110)
	elif surface == TileWorld.T_MOSS_COBBLE:
		AudioManager.play_sfx("sfx_step", -10.0, 0.06, 110, 0.89)
	else:
		AudioManager.play_sfx("sfx_step", -8.5, 0.07, 110)


func switch_battlefield(world: TileWorld, feet: Vector2) -> void:
	_reset_combat_input()
	release_grapple()
	_cancel_melee_swing()
	velocity = Vector2.ZERO
	roll_timer = 0.0
	_charge_hold_t = 0.0
	_charge_ready_pinged = false
	_attack_buf_t = 0.0
	_parry_window = 0.0
	_slingshot_t = 0.0
	_plunge_active = false
	_peak_fall_speed = 0.0
	_buffered_peak = 0.0
	_drop_plat_timer = 0.0
	set_collision_mask_value(2, true)
	tile_world = world
	global_position = feet
	reset_physics_interpolation()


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


func _notification(what: int) -> void:
	# The pause menu restores the OS pointer. Reapply the sight on resume.
	if what == NOTIFICATION_PAUSED:
		_crosshair_applied = false


func _exit_tree() -> void:
	if _crosshair_applied:
		_crosshair_applied = false
		if not DisplayServer.get_name().contains("headless"):
			Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


static func _get_crosshair_cursor() -> Texture2D:
	if _crosshair_tex != null:
		return _crosshair_tex
	# A hardware cursor is in display pixels, independent of the game viewport.
	var c := CURSOR_CENTER
	var img := Image.create(2*c+1,2*c+1,false,Image.FORMAT_RGBA8)
	var ink := Color("#140f22")
	var gold := Color("#ffd066")
	for direction: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var side := Vector2i(-direction.y,direction.x)
		for d in range(5,17):
			for o in range(-3,4):
				var color := ink
				if d>=7 and d<=14 and absi(o)<=1:
					color = Color("#fff8ce") if o==0 else gold
				img.set_pixelv(Vector2i(c,c)+direction*d+side*o,color)
	img.fill_rect(Rect2i(c-3,c-3,7,7),ink)
	img.fill_rect(Rect2i(c-1,c-1,3,3),Color("#ff8666"))
	img.set_pixel(c,c,Color.WHITE)
	_crosshair_tex = ImageTexture.create_from_image(img)
	return _crosshair_tex


func _update_ranged_cursor() -> void:
	if DisplayServer.get_name().contains("headless"):
		return
	var wtype: String = str(ItemDB.get_item(GameState.equipped_weapon).get("wtype", "melee"))
	var want: bool = (UiFeedback.active_pad < 0 and not controls_locked and not build_mode_override and not carry_weapon_low and active_slot == 0 and wtype == "ranged")
	if want and get_tree() != null and get_tree().paused:
		want = false
	if want == _crosshair_applied:
		return
	_crosshair_applied = want
	if want:
		Input.set_custom_mouse_cursor(_get_crosshair_cursor(), Input.CURSOR_ARROW, Vector2.ONE * CURSOR_CENTER)
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


func set_hotbar_slot(idx: int) -> void:
	if idx != active_slot: _reset_combat_input()
	active_slot = clampi(idx, 0, 5)
	if active_slot != 0: _ranged_release_left = 0.0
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
	if _flail_fx_timer > 0.0 and rig._held_id != show_id:
		_flail_fx_timer = 0.0
		_flail_sweep_radius = 0.0
	rig.set_held_item(show_id)


func _aim_point() -> Vector2:
	if UiFeedback.active_pad < 0: return get_global_mouse_position()
	var aim := Vector2(UiFeedback.pad_axis(JOY_AXIS_RIGHT_X), UiFeedback.pad_axis(JOY_AXIS_RIGHT_Y))
	if aim.length_squared() < 0.05:
		var movement := UiFeedback.pad_axis(JOY_AXIS_LEFT_X)
		aim = Vector2(signf(movement) if movement != 0 else float(facing), 0)
	return global_position + Vector2(0,-19) + aim.limit_length() * 48


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		_blocked_clicks.erase(event.button_index)
		if not event.pressed: return
		var hovered := get_viewport().gui_get_hovered_control()
		while hovered != null:
			if controls_locked or hovered is BaseButton or hovered.mouse_filter == Control.MOUSE_FILTER_STOP:
				_blocked_clicks[event.button_index] = true
				break
			hovered = hovered.get_parent_control()


func _attack_pressed(button: int, axis: int) -> bool:
	return (not _blocked_clicks.has(button) and Input.is_mouse_button_pressed(button)) or UiFeedback.pad_axis(axis) > 0.4


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked or _landing_stagger > 0.0:
		return
	if carry_weapon_low: return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		set_hotbar_slot(posmod(active_slot + (-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1),6))
		get_viewport().set_input_as_handled()
		return
	var pad := event is InputEventJoypadButton
	if not (pad or event is InputEventKey) or not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("place_torch"):
		try_place_tile_item("item_torch", TileWorld.T_TORCH, _aim_point())
	elif event.is_action_pressed("place_rope"):
		try_place_tile_item("item_rope", TileWorld.T_ROPE, _aim_point())
	elif event.is_action_pressed("throw_bomb"):
		try_throw_bomb(_aim_point())
	elif event.is_action_pressed("use_medicine"):
		start_smart_medical_channel()
	elif event.is_action_pressed("grapple"):
		toggle_grapple(_aim_point())
	elif event.is_action_pressed("reload"):
		start_reload()
	elif event.is_action_pressed("swap_weapon"):
		trigger_weapon_swap()
	elif (pad and event.button_index == JOY_BUTTON_B) or (not pad and event.keycode == KEY_SHIFT):
		if try_dodge_roll() and Input.is_action_pressed("jump") and _roll_jump():
			_was_jump_down = true
	elif pad:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER: set_hotbar_slot(posmod(active_slot - 1,6))
			JOY_BUTTON_RIGHT_SHOULDER: set_hotbar_slot(posmod(active_slot + 1,6))
			_: return
	else:
		var kc: Key = event.keycode
		if kc in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT] and not build_mode_override:
			_direction_tap(-1 if kc in [KEY_A,KEY_LEFT] else 1)
		elif kc >= KEY_1 and kc <= KEY_6: set_hotbar_slot(kc-KEY_1)
	if pad: get_viewport().set_input_as_handled()


func try_dodge_roll() -> bool:
	var am: Dictionary = GameState.get_accessory_modifiers()
	var stam_cost: float = 22.0 * float(am["roll_stam_mult"])
	if _plunge_active or _landing_stagger > 0.0 or roll_timer > 0.0 or _roll_cd > 0.0 or GameState.stamina < stam_cost:
		return false
	# 动作取消规则：前摇与后摇可立即翻滚取消（判定帧极短不可取消，保持出刀承诺感）
	if _melee_phase == MeleePhase.ACTIVE:
		return false
	if _melee_phase != MeleePhase.NONE:
		_cancel_melee_swing()
	med_timer = 0.0
	med_item_id = ""
	spend_stamina(stam_cost)
	_reset_combat_input()
	_vault_window = 0.15 if is_on_floor() or _coyote_timer > 0.0 else 0.0
	roll_timer = 0.30
	_roll_cd = maxf(0.25, 0.55 * float(am["roll_cd_mult"]))
	_invuln_timer = maxf(_invuln_timer, 0.34 + float(am["roll_iframe_bonus"]))
	if float(am["roll_crit_window"]) > 0.0:
		_roll_crit_timer = float(am["roll_crit_window"])
	release_grapple(false)
	var input_x := UiFeedback.pad_axis(JOY_AXIS_LEFT_X)
	if Input.is_action_pressed("move_left"): input_x -= 1.0
	if Input.is_action_pressed("move_right"): input_x += 1.0
	roll_dir = signf(input_x) if absf(input_x) > 0.1 else float(facing)
	facing = int(roll_dir)
	AudioManager.play_sfx("sfx_dodge", -5.5, 0.12)
	Fx.play_vfx(get_parent(), "poof", global_position + Vector2(0, -8), 0.36)
	return true


func reload_progress() -> float:
	if reload_timer <= 0 or reload_total <= 0: return 0.0
	return clampf(1.0 - reload_timer / reload_total,0.0,1.0)


func perfect_reload_ready() -> bool:
	if _reload_jammed: return false
	var progress := reload_progress()
	return progress >= Moves.RELOAD_BEGIN and progress <= Moves.RELOAD_END


func start_reload() -> bool:
	if reload_timer > 0.0 and reload_total > 0.0:
		if _reload_jammed:
			return false
		if perfect_reload_ready():
			reload_timer = 0.0
			return _finish_reload(true)
		elif reload_progress() > 0.12:
			_reload_jammed = true
			reload_timer += 0.42
			reload_total += 0.42
			AudioManager.play_sfx("sfx_reload_jam", -4.5, 0.10)
			CombatReadout.pop(self, &"jam")
			return false
		return false
	var wd := GameState.active_weapon_data()
	var mag_sz: int = int(wd.get("mag_size", 0))
	if mag_sz <= 0 or int(GameState.primary_mag.get("count", 0)) >= mag_sz:
		return false
	if GameState.reload_ammo_id().is_empty():
		CombatReadout.pop(self, &"empty")
		return false
	_reload_jammed = false
	reload_total = float(wd.get("reload_time", 1.5)) / maxf(0.5, GameState.get_reload_speed_mult())
	reload_timer = reload_total
	CombatReadout.trigger_trait(self,GameState.equip_slots.primary,"quick")
	AudioManager.play_sfx("sfx_reload", -5.0, 0.08)
	return true


func _finish_reload(perfect: bool) -> bool:
	var result := GameState.reload_primary_weapon()
	if not result.ok:
		if result.has("mark"): CombatReadout.pop(self,result.mark)
		return false
	_prepared_weapon = GameState.equip_slots.primary if perfect else null
	if perfect:
		AudioManager.play_sfx("sfx_reload_perfect",-2.5,0.04)
		Fx.play_vfx(get_parent(),"collect-burst",global_position+Vector2(0,-24),0.35)
		CombatReadout.pop(self,&"reload")
	else:
		AudioManager.play_sfx("sfx_fit",-8.0,0.06)
	return true


func consume_reload_bonus() -> bool:
	if not _active_reload_buff: return false
	_prepared_weapon = null
	return true


func notify_landed_hit(source_kind: String) -> void:
	_swap_combo_t = Moves.SWAP_WINDOW
	_last_hit_kind = source_kind


# The cue and the input share this predicate. A normal swap still works if the
# follow-up is unavailable, but cannot grant a free attack or a trait proc.
func swap_followup_ready() -> bool:
	if _swap_combo_t <= 0 or active_slot != 0 or controls_locked or _landing_stagger > 0 or med_timer > 0:
		return false
	var next: ItemInstance = GameState.equip_slots.secondary
	if next == null or not GameState.valid_hands(GameState.equip_slots.primary,next): return false
	var data := ItemDB.get_item(next.def_id)
	if data.get("cat") != "weapon" or GameState.stamina < Moves.cost(data): return false
	if data.wtype != "ranged": return true
	var magazine := GameState.secondary_mag
	return int(magazine.get("count",0)) > 0 and magazine.get("ammo_id","") in ItemDB.ammunition(next)


func trigger_weapon_swap() -> void:
	var followup := swap_followup_ready()
	var previous: ItemInstance = GameState.equip_slots.primary
	GameState.swap_primary_secondary_weapons()
	var new_id: String = GameState.equipped_weapon
	if GameState.equip_slots.primary == previous:
		return
	if active_slot != 0: set_hotbar_slot(0)
	_reset_combat_input()
	_swap_combo_t = 0.0
	_combo_step = 0
	_combo_reset_t = 0.0
	reload_timer = 0.0
	_ranged_release_left = 0.0
	_charge_ready_pinged = false
	_charge_hold_t = 0.0
	_cancel_melee_swing()
	_refresh_held_sprite()
	AudioManager.play_sfx("sfx_weapon_swap", -5.5, 0.10)
	var new_def := GameState.active_weapon_data()
	if followup and not new_def.is_empty():
		var incoming: ItemInstance = GameState.equip_slots.primary
		var bonus := incoming.bonus("switch")
		_swap_damage_mult = 1.0 + bonus * 0.01
		_perform_swap_attack(new_def)
		if bonus > 0:
			CombatReadout.trigger_trait(self,incoming,"switch")
			_action_cd *= 0.5
			if _melee_phase != MeleePhase.NONE: _melee_data.recovery *= 0.5
		_swap_damage_mult = 1.0


func _perform_swap_attack(new_def: Dictionary) -> void:
	var mpos := _aim_point()
	var center: Vector2 = global_position + Vector2(0, -19)
	var aim_dir: Vector2 = (mpos - center).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(facing, 0)
	var wtype: String = str(new_def.get("wtype", "melee"))
	var subtype: String = str(new_def.get("subtype", "sword"))
	if wtype == "ranged":
		if GameState.loaded_rounds() <= 0 or not spend_stamina(Moves.cost(new_def)): return
		var cartridge: String = GameState.primary_mag.ammo_id
		var found := GameState.take_magazine_rounds(GameState.primary_mag,1)
		var launch := begin_ranged_shot(mpos)
		var muzzle := launch.origin
		aim_dir = launch.x
		WeaponVfx.spawn_muzzle_cone(get_parent(), muzzle, aim_dir, 40.0, 0.25, subtype, rig)
		if subtype in ["matchlock", "handcannon"]:
			eject_spent_case(subtype == "handcannon")
		AudioManager.play_sfx(WeaponBehaviors.shot_sound(subtype), -3.0, 0.08)
		var prepared := consume_reload_bonus()
		var power := attack_factor(subtype,GameState.get_accessory_modifiers()) * 1.25
		if subtype == "handcannon": power *= int(new_def.pellets)
		var dmg_s := roundi(float(new_def.damage) * power * (1.30 if prepared else 1.0))
		var pen_s := int(new_def.pen_level) + 1 + int(prepared) + GameState.get_extra_pen_bonus()
		var s_bal: Dictionary = Projectile.default_ballistics(subtype, int(new_def.get("pellets", 1)), float(new_def.get("blast_radius", 0.0)) > 0.0)
		var s_lift: float = -float(new_def.get("aim_lift", s_bal["aim_lift"])) * absf(aim_dir.x) * signf(aim_dir.x)
		var base_speed: float = ItemDB.get_item(GameState.equipped_weapon).get("proj_speed", 540.0)
		var pr := Projectile.spawn(get_parent(), tile_world, muzzle, aim_dir.rotated(s_lift) * base_speed,
			dmg_s, 180.0, Color("#fae078"), true, 0, int(new_def.get("pierce", 0)), false,
			pen_s, float(new_def.get("armor_dmg", 14.0)) * 1.25, 0.45,
			float(new_def.get("gravity_scale", s_bal["gravity_scale"])))
		pr.air_drag = float(new_def.get("air_drag", s_bal["air_drag"]))
		pr.flight = Projectile.weapon_flight(subtype)
		pr.applies_mark = (subtype == "shortbow")
		pr.applies_powder = (subtype in ["matchlock", "handcannon"])
		pr.applies_wall_pin = (subtype == "crossbow")
		pr.strike = WeaponVfx.strike_for(subtype)
		pr.poise_dmg = 28.0 * float(new_def.get("poise_mult",1.0))
		pr.point_blank_falloff = Moves.uses_scatter(new_def)
		pr.apply_ranged_skill_gear(self, Vector2.ZERO, cartridge, consume_tether_crit(),found>0)
		GameState.state_changed.emit()
		emit_weapon_noise(new_def)
		_action_cd = 0.22
		CombatReadout.pop(self, &"swap")
	else:
		# 远程 -> 近战：瞬步突袭 + 零前摇终结重斩（瞬间引爆火药/钉墙背刺/猎标）！
		WeaponVfx.spawn_afterimage(rig, Color(1.0, 0.56, 0.40, 0.60))
		velocity.x = signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(facing)) * 215.0
		_combo_step = maxi(0, WeaponBehaviors.combo_max_steps(subtype) - 1)
		_attack_with_weapon(mpos)
		if _melee_phase == MeleePhase.WINDUP:
			_enter_melee_active()
		CombatReadout.pop(self, &"swap")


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
		var injured := GameState.hp < GameState.get_max_hp() or GameState.bleeding_time > 0.0 or GameState.fracture_time > 0.0 or GameState.poison_time > 0.0
		Fx.float_text(get_parent(), global_position, "没有能处理当前伤势的药品" if injured else "当前无需治疗", Color("#ded5d8"))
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
	return true


func _medicine_amount(item: Dictionary) -> int:
	return roundi(float(item.get("heal",0))*(1.0+float(GameState.get_accessory_modifiers().heal_bonus)))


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
	var h_amt := _medicine_amount(d)
	if h_amt > 0:
		heal(h_amt)
	if mid == "pot_crimson_elixir":
		GameState.stamina = GameState.get_max_stamina()
	var f_dur: float = float(d.get("buff_feather", 0.0))
	if f_dur > 0.0:
		GameState.feather_buff_time = maxf(GameState.feather_buff_time, f_dur)
	AudioManager.play_sfx("sfx_heal", -4.5, 0.08)
	GameState.state_changed.emit()


func spend_stamina(cost: float) -> bool:
	if cost > GameState.stamina: return false
	GameState.stamina = maxf(0.0,GameState.stamina-cost)
	_rest_wait = Moves.REST_DELAY
	return true


func _recover_stamina(delta: float, bonus: float) -> void:
	var rest := maxf(0.0,delta-_rest_wait)
	_rest_wait = maxf(0.0,_rest_wait-delta)
	if rest <= 0 or roll_timer > 0 or _sight_time > 0 or _charge_hold_t > 0 or _plunge_active or _melee_phase != MeleePhase.NONE: return
	if reload_timer > 0: rest *= .5
	GameState.stamina = minf(GameState.get_max_stamina(),GameState.stamina+Moves.REST_RATE*(1.0+bonus)*rest)


func _reset_combat_input() -> void:
	_sight_time = 0.0
	_parry_window = 0.0
	_step_distance = 0
	_vault_window = 0
	_vault_time = 0
	_pending_button = 0
	_dash_hits = 0
	_dash_window = 0
	_tap_time = 0
	_charge_hold_t = 0
	_charge_ready_pinged = false
	_attack_buf_t = 0
	_press_move = ""
	_was_lmb_down = false
	_was_rmb_down = false
	_wait_release = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


func _direction_tap(side: int) -> void:
	if side == _last_tap and _tap_time > 0.0:
		_dash_side = side
		_dash_window = 0.34
		_tap_time = 0.0
	else:
		_last_tap = side
		_tap_time = 0.26
		if _dash_side != side: _dash_window = 0.0


func _roll_jump() -> bool:
	if _vault_window <= 0 or roll_timer <= 0 or not spend_stamina(8.0): return false
	_vault_window = 0
	_vault_time = 0.18
	_jump_buf_timer = 0
	_coyote_timer = 0
	roll_timer = 0.0
	velocity = Vector2(roll_dir*265.0,JUMP_VEL*1.04)
	cushion_fall()
	WeaponVfx.spawn_afterimage(rig)
	return true


func begin_step(side: float, distance: float) -> void:
	if grapple_active or _plunge_active or is_zero_approx(side): return
	_step_distance = distance
	_step_speed = signf(side)*clampf(distance/0.16,180.0,470.0)


func _clear_step(requested: float) -> float:
	var gap := absf(requested)
	# The tile grid changes immediately, while Godot may not rebuild the collider until next frame.
	# Sweep the entire 12 x 32 body, preserving the normal move_and_slide collision as well.
	if tile_world != null and gap > 0:
		var side := signf(requested)
		for y in [-31.9,-16.0,-0.1]:
			var center := global_position + Vector2(0,y)
			var cell := tile_world.first_wall(center, center + Vector2(side * (gap + 6.0),0))
			if cell == TileWorld.NO_WALL: continue
			var wall_x := tile_world.tile_to_world_center(cell.x,cell.y).x - side*TileWorld.TILE_SIZE*0.5
			gap = minf(gap,maxf(0.0,(wall_x-global_position.x)*side-6.05))
			if gap <= 0: return 0.0
	return _approach_distance(signf(requested)*gap,true)


# Stop voluntary lunges within reach. Equipping a longer weapon never pushes a target.
func _attack_spacing() -> float:
	var data := _melee_data if _melee_phase != MeleePhase.NONE else ItemDB.get_item(GameState.equipped_weapon)
	var padding := 26.0
	match str(data.get("subtype", "")):
		"dagger", "shield": padding = 18.0
		"axe", "mace": padding = 31.0
		"flail": padding = 38.0
		"spear": padding = 46.0
		"shortbow", "longbow", "crossbow", "matchlock", "handcannon": return 46.0
		"": return 10.0
	var reach := float(data.get("reach",42.0)) if _melee_phase != MeleePhase.NONE else Moves.reach(data)
	return minf(padding, maxf(10.0, reach - 6.0))


func _approach_distance(requested: float, attacking: bool) -> float:
	# The prologue viaduct is a walking tutorial. Its single slime must never gate the rescue.
	if not attacking and tile_world != null and tile_world.viaduct: return requested
	var gap := absf(requested)
	var padding := _attack_spacing() if attacking else 0.0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not enemy is CaveEnemy or enemy.hp <= 0 or enemy.tile_world != tile_world: continue
		var offset: Vector2 = enemy.global_position-global_position
		if absf(offset.x) >= enemy.hit_radius+maxf(21.0,padding)+gap or absf(offset.y) > 26.0 or offset.x * requested <= 0: continue
		if not attacking and (enemy.is_boss() or enemy.dormant_mimic): continue
		var stop: float = enemy.body_gap(offset.y)
		if attacking:
			var base := clampf(enemy.hit_radius+10.0,19.0,36.0)
			stop = base if enemy.is_boss() else lerpf(enemy.hit_radius+padding,base,smoothstep(9.0,26.0,absf(offset.y)))
		if absf(offset.x) >= stop+gap or not can_reach_enemy(enemy): continue
		gap = minf(gap,maxf(0.0,absf(offset.x)-stop))
	return signf(requested)*gap


func _drive_step(delta: float) -> void:
	var travel := minf(absf(_step_speed)*delta,_step_distance)
	var allowed := _clear_step(signf(_step_speed)*travel)
	_step_distance = 0.0 if absf(allowed)+0.01 < travel else maxf(0,_step_distance-travel)
	velocity.x = allowed/maxf(delta,0.0001)


func _queue_strike(target: Vector2, move: String) -> void:
	if _action_cd > 0:
		_queued_target = target
		_queued_move = move
		_attack_buf_t = 0.16
	elif reload_timer <= 0:
		_attack_buf_t = 0
		_attack_with_weapon(target,move)


# Give a chord a short window in either order. A quick released tap still fires immediately.
func _weapon_buttons(delta: float, left: bool, right: bool, axis: float, up: bool, target: Vector2) -> void:
	if _wait_release:
		_wait_release = left or right
		return
	var data := GameState.active_weapon_data()
	if data.is_empty():
		_was_rmb_down = right
		return
	var sub := str(data.get("subtype","sword"))
	if left and right and not _was_lmb_down and not _was_rmb_down:
		_pending_button = 0
		_wait_release = true
		_queue_strike(target, Moves.CHORD)
		return
	if not _was_lmb_down and not _was_rmb_down and _pending_button == 0 and (left or right):
		_pending_button = 1 if left else 2
		_pending_time = Moves.CHORD_WINDOW
		_pending_up = up
		_pending_axis = axis
	if _pending_button != 0:
		_pending_time -= delta
		if _pending_time > 0 and (left if _pending_button == 1 else right): return
		var was_left := _pending_button == 1
		_pending_button = 0
		if was_left:
			_press_move = ""
			if not grapple_active and _dash_window > 0 and is_on_floor():
				_dash_window = 0
				_dash_hits = WeaponBehaviors.combo_max_steps(sub) if data.wtype == "melee" else 2
				_press_move = Moves.DASH
			elif (_pending_up or up) and not grapple_active:
				_press_move = Moves.UP
			if _press_move == Moves.DASH:
				target = global_position + Vector2(_dash_side*110,-19)
				_dash_hits -= 1
			var can_attack := GameState.stamina >= Moves.cost(data,_press_move)
			if sub != "longbow" or _press_move != "" or grapple_active or (not is_on_floor() and velocity.y < -45.0):
				_queue_strike(target,_press_move)
				if sub == "longbow": _press_move = "quick"
			_was_lmb_down = true
			if can_attack and _press_move == "" and WeaponBehaviors.charge_threshold(sub) > 0 and reload_timer <= 0 and not _plunge_active:
				_charge_hold_t = maxf(0.001,Moves.CHORD_WINDOW-_pending_time-delta)
		else:
			if sub == "crossbow":
				if GameState.loaded_rounds() == 0:
					start_reload()
				elif _alt_skill_cd <= 0 and _action_cd <= 0 and reload_timer <= 0 and GameState.stamina >= Moves.ALT_COST:
					_sight_time = 0.001
			else:
				perform_secondary_action(target,axis if absf(axis) > 0.35 else _pending_axis)
			_was_rmb_down = true
	if _sight_time > 0.0:
		if sub != "crossbow" or reload_timer > 0:
			_sight_time = 0
		elif not right:
			perform_secondary_action(target)
			_sight_time = 0
		else:
			var before := _sight_time
			var full := Moves.sight_seconds(data)
			_sight_time = minf(full,_sight_time+delta)
			if before < full and _sight_time == full: AudioManager.play_sfx("sfx_weapon_ready",-9,0.0)
	if _was_lmb_down and _press_move == Moves.DASH and left and _dash_hits > 0 and _action_cd <= 0 and _attack_buf_t <= 0:
		_dash_hits -= 1
		_queue_strike(global_position+Vector2(_dash_side*110,-19),Moves.DASH)
	if _was_lmb_down and _charge_hold_t > 0 and left:
		_advance_weapon_charge(sub,delta)
		var req := WeaponBehaviors.charge_threshold(sub)
		if _charge_hold_t >= req and req > 0.0:
			if not _charge_ready_pinged:
				_charge_ready_pinged = true
				AudioManager.play_sfx("sfx_string_ready" if sub in ["shortbow","longbow"] else "sfx_weapon_ready",-8,0.025)
			if sub == "flail": _update_flail_whirlwind(delta,data)
			elif sub == "shield" and spend_stamina(7.0*delta): _shield_guard_timer = 0.20
	if _was_lmb_down and not left:
		var threshold := WeaponBehaviors.charge_threshold(sub)
		if _charge_hold_t > 0 and reload_timer <= 0:
			if sub == "longbow" and _charge_hold_t < threshold:
				_queue_strike(target,"")
			elif threshold > 0.22 and _charge_hold_t >= threshold and _attack_buf_t <= 0 and _melee_phase not in [MeleePhase.WINDUP,MeleePhase.ACTIVE] and (sub != "longbow" or _action_cd <= 0):
				WeaponBehaviors.execute_charged_attack(self,data,target,_charge_hold_t)
		_charge_hold_t = 0
		_charge_ready_pinged = false
		_was_lmb_down = false
		_dash_hits = 0
	if not right: _was_rmb_down = false
	if _attack_buf_t > 0 and _action_cd <= 0 and reload_timer <= 0:
		_attack_buf_t = 0
		_attack_with_weapon(_queued_target,_queued_move)


func _advance_weapon_charge(subtype: String, delta: float) -> void:
	var previous := _charge_hold_t
	_charge_hold_t += delta
	if previous < 0.10 and _charge_hold_t >= 0.10 and WeaponBehaviors.charge_threshold(subtype) > 0.0:
		var draw := "sfx_draw_string" if subtype in ["shortbow", "longbow"] else "sfx_brace"
		AudioManager.play_sfx(draw, -12, 0.04)


func _physics_process(delta: float) -> void:
	if raid_resolved: return
	if _hitstop_t > 0.0:
		_hitstop_t = maxf(0.0, _hitstop_t - delta)
		if not controls_locked and not _was_lmb_down and not _wait_release and active_slot == 0 and not carry_weapon_low and _attack_pressed(MOUSE_BUTTON_LEFT,JOY_AXIS_TRIGGER_RIGHT):
			_pending_button = 1
			_pending_time = Moves.CHORD_WINDOW
			_pending_axis = 0
			_pending_up = UiFeedback.pad_axis(JOY_AXIS_LEFT_Y) < -0.5 or Input.is_action_pressed("move_up")
		queue_redraw()
		return
	_tap_time = maxf(0.0,_tap_time-delta)
	_dash_window = maxf(0.0,_dash_window-delta)
	_vault_time = maxf(0.0,_vault_time-delta)
	_vault_window = maxf(0.0,_vault_window-delta)
	if controls_locked or build_mode_override: _reset_combat_input()
	_landing_stagger = maxf(0.0, _landing_stagger - delta)
	_update_ranged_cursor()
	if GameState.feather_buff_time > 0.0:
		GameState.feather_buff_time = maxf(0.0, GameState.feather_buff_time - delta)
	if _action_cd > 0.0: _action_cd -= delta
	_ranged_release_left = maxf(0.0, _ranged_release_left - delta)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0, _invuln_timer - delta)
		if _invuln_timer <= 0.25:
			_damage_flash = false
		if _invuln_timer == 0.0:
			rescue_mark = &""
	if _spike_cd > 0.0: _spike_cd -= delta
	if _roll_cd > 0.0: _roll_cd -= delta
	if _shield_guard_timer > 0.0: _shield_guard_timer -= delta
	if _flail_fx_timer > 0.0: _flail_fx_timer -= delta
	if _roll_crit_timer > 0.0: _roll_crit_timer -= delta
	if _slingshot_t > 0.0: _slingshot_t -= delta
	if _air_hover_t > 0.0: _air_hover_t -= delta
	if _air_slowfall_t > 0.0: _air_slowfall_t -= delta
	if _post_pogo_iaido_t > 0.0: _post_pogo_iaido_t -= delta
	if _combo_reset_t > 0.0:
		_combo_reset_t -= delta
		if _combo_reset_t <= 0.0:
			_combo_step = 0
	if _attack_buf_t > 0.0: _attack_buf_t -= delta
	if _parry_window > 0.0: _parry_window -= delta
	if _parry_cd > 0.0: _parry_cd -= delta
	if _parry_crit_timer > 0.0: _parry_crit_timer -= delta
	if slow_timer > 0.0: slow_timer -= delta
	if _alt_skill_cd > 0.0: _alt_skill_cd -= delta
	if _iron_brace_timer > 0.0: _iron_brace_timer -= delta
	if _swap_combo_t > 0.0: _swap_combo_t -= delta
	_update_melee_timeline(delta)

	var am: Dictionary = GameState.get_accessory_modifiers()
	if (GameState.bleeding_time>0 or GameState.fracture_time>0) and GameState.armor_trait()=="holy":
		ARMOR_FX.flash(self,"holy")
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
			if not _rescue_protected():
				var dot: int = (2 if GameState.bleeding_time > 0.0 else 0) + (2 if GameState.poison_time > 0.0 else 0)
				GameState.hp = maxi(0, GameState.hp - dot)
				if GameState.hp <= 0:
					_resolve_lethal_damage("失血/毒素耗竭", _ward_duration(), bool(am.revive_totem))
					return

	# Channeled Medical Progress
	if med_timer > 0.0:
		med_timer -= delta
		if med_timer <= 0.0:
			med_timer = 0.0
			_complete_med_channel()

	_recover_stamina(delta, float(am.stamina_regen_bonus))

	# Active Reload countdown
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reload_timer = 0.0
			_finish_reload(false)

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
	var up_held := false
	var down_held: bool = false

	if not controls_locked and _landing_stagger <= 0.0:
		move_x = UiFeedback.pad_axis(JOY_AXIS_LEFT_X)
		if Input.is_action_pressed("move_left"): move_x -= 1.0
		if Input.is_action_pressed("move_right"): move_x += 1.0
		move_x = clampf(move_x,-1.0,1.0)
		down_held = UiFeedback.pad_axis(JOY_AXIS_LEFT_Y) > 0.5 or Input.is_action_pressed("move_down")
		jump_held = Input.is_action_pressed("jump")
		up_held = UiFeedback.pad_axis(JOY_AXIS_LEFT_Y) < -0.5 or Input.is_action_pressed("move_up")
	var pad_side := int(signf(UiFeedback.pad_axis(JOY_AXIS_LEFT_X))) if not controls_locked and absf(UiFeedback.pad_axis(JOY_AXIS_LEFT_X)) > .65 else 0
	if pad_side != 0 and pad_side != _pad_direction: _direction_tap(pad_side)
	_pad_direction = pad_side
	var jump_released := _was_jump_down and not jump_held
	var raw_jump_down: bool = not controls_locked and jump_held
	if raw_jump_down and not _was_jump_down:
		jump_just = true
	_was_jump_down = raw_jump_down
	if jump_just and _roll_jump(): jump_just = false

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
		# A one-way landing can interrupt a continuous climb by one tile.
		if not on_rope and tile_world.is_platform(ptc_r.x,ptc_r.y):
			on_rope = tile_world.get_tile(ptc_r.x,ptc_r.y-1)==TileWorld.T_ROPE and tile_world.get_tile(ptc_r.x,ptc_r.y+1)==TileWorld.T_ROPE

	if _on_rope and on_rope and jump_just: _coyote_timer = .11
	_on_rope = on_rope and not grapple_active and not jump_held and not _plunge_active and roll_timer <= 0 and (_on_rope or up_held or down_held)
	if _plunge_active:
		_update_plunge_dive(delta)
	elif roll_timer > 0.0:
		roll_timer -= delta
		velocity.x = roll_dir * 245.0
		velocity.y = minf(velocity.y + GRAVITY * 0.65 * delta, MAX_FALL)
	elif _on_rope:
		velocity.x = move_x * 90.0
		velocity.y = -115.0 if up_held else (125.0 if down_held else 0.0)
		cushion_fall()
		_air_jumps_left = GameState.get_total_extra_jumps()
	elif not grapple_active:
		var enc_tier: int = GameState.get_encumbrance_tier()
		var enc_mult: float = 0.68 if enc_tier == 2 else (0.85 if enc_tier == 1 else 1.0)
		var med_mult: float = 0.52 if med_timer > 0.0 else 1.0
		var frac_mult: float = 0.72 if GameState.fracture_time > 0.0 else 1.0
		var slow_mult: float = 0.60 if slow_timer > 0.0 else 1.0
		var cur_sub: String = str(ItemDB.get_item(GameState.equipped_weapon).get("subtype", ""))
		var charge_mult := 0.5 if _charge_hold_t >= 0.10 and WeaponBehaviors.charge_threshold(cur_sub) > 0.0 else 1.0
		if _sight_time > 0: charge_mult = 0.5
		if cur_sub == "flail" and _charge_hold_t >= 0.18:
			charge_mult = 0.5 * (1.0 - _spin_progress())
		var spd: float = BASE_MOVE_SPEED * enc_mult * med_mult * frac_mult * slow_mult * charge_mult * (1.0 + float(am["speed_bonus"]) + float(GameState.raid_run_buffs.get("speed_bonus", 0.0))) * (1.20 if GameState.feather_buff_time > 0.0 else 1.0)
		spd *= maxf(.53,1.-.15*absi(_immersion))
		var accel: float = 1150.0 if is_on_floor() else 780.0
		if _ranged_release_left > 0 and is_on_floor() and move_x * cos(_ranged_release_angle) < 0:
			# Respond faster to a deliberate backstep without forcing movement on a stationary shot.
			accel *= 1.8
		velocity.x = move_toward(velocity.x, move_x * spd, accel * delta)

		if is_on_floor():
			_coyote_timer = 0.11
			_air_jumps_left = GameState.get_total_extra_jumps()
			_air_slowfall_budget = 0.55
			_air_hover_t = 0.0
			_air_slowfall_t = 0.0
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
			var g_mult: float = (0.55 if (GameState.feather_buff_time > 0.0 and velocity.y > 0.0) else 1.0) * (1.0 - clampf(float(am["low_gravity"]), 0.0, 0.55))
			# 长弓 / 火绳枪空中拉弓或精瞄：触发角色自身短暂缓降（不拖慢全局时间）
			var aim_slowfall: bool = (active_slot == 0 and _charge_hold_t > 0.08 and cur_sub in ["longbow", "matchlock"] and velocity.y > 22.0 and _air_slowfall_budget > 0.0)
			if _air_hover_t > 0.0:
				velocity.y = clampf(velocity.y + GRAVITY * 0.12 * delta, -170.0, 22.0)
				_peak_fall_speed = minf(_peak_fall_speed, 80.0)
			elif aim_slowfall:
				_air_slowfall_budget = maxf(0.0, _air_slowfall_budget - delta)
				_air_slowfall_t = 0.14
				velocity.y = minf(velocity.y + GRAVITY * 0.25 * delta, 68.0)
				_peak_fall_speed = minf(_peak_fall_speed, 110.0)
			elif bool(am["wall_slide"]) and is_on_wall() and velocity.y > 45.0:
				velocity.y = 45.0
				cushion_fall()
			else:
				velocity.y = minf(velocity.y + GRAVITY * g_mult * delta, MAX_FALL * g_mult)
			if velocity.y > _peak_fall_speed:
				_peak_fall_speed = velocity.y

		if _jump_buf_timer > 0.0:
			var j_mult: float = (0.90 if enc_tier == 2 else 1.0) * (0.82 if GameState.fracture_time > 0.0 else 1.0) * (1.0 + float(am["jump_bonus"]))
			if _coyote_timer > 0.0:
				velocity.y = JUMP_VEL * j_mult
				AudioManager.play_sfx("sfx_jump", -11.0, 0.065, 120)
				_coyote_timer = 0.0
				_jump_buf_timer = 0.0
				_peak_fall_speed = 0.0
				PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position, Vector2.UP, 4)
			elif _air_jumps_left > 0:
				_air_jumps_left -= 1
				_jump_buf_timer = 0.0
				velocity.y = DOUBLE_JUMP_VEL * (1.0 + float(am["jump_bonus"]) * 0.6)
				if GameState.has_partner_active("vivian"):
					AudioManager.play_sfx("sfx_pact_leap", -8.0, 0.035, 110)
				else:
					AudioManager.play_sfx("sfx_jump", -9.0, 0.05, 110, 1.16)
				cushion_fall()
				Fx.play_vfx(get_parent(), "poof", global_position + Vector2(0, -8), 0.36, 0.0, false, false, 8, Color("#e85d68"))

		if jump_released and _vault_time <= 0 and velocity.y < -95.0:
			velocity.y *= 0.62

	if not is_on_floor():
		_peak_fall_speed = maxf(_peak_fall_speed, velocity.y)
	var stepping := _step_distance > 0 and roll_timer <= 0 and not grapple_active and not _plunge_active
	if stepping:
		_drive_step(delta)
	elif _vault_time > 0:
		velocity.x = roll_dir*255.0
	elif is_on_floor() and roll_timer <= 0.0 and not grapple_active and not _plunge_active and not is_zero_approx(velocity.x) and velocity.y >= 0:
		if _melee_phase != MeleePhase.NONE or _charge_hold_t > 0.0:
			velocity.x = _clear_step(velocity.x*delta)/maxf(0.0001,delta)
		elif not is_zero_approx(move_x):
			velocity.x = _approach_distance(velocity.x*delta,false)/maxf(0.0001,delta)
	# The rescue bridge descends to the east. Let a player who missed
	# the coffer retrace the single-tile stairs without learning a jump.
	if tile_world != null and tile_world.viaduct and move_x < 0 and velocity.x < 0 and is_on_floor() and velocity.y >= 0 and not stepping and roll_timer <= 0:
		var ahead := Vector2(velocity.x * delta, 0)
		var up := Vector2.UP * (TileWorld.TILE_SIZE + 0.5)
		if test_move(global_transform,ahead) and not test_move(global_transform,up,null,0.001) and not test_move(global_transform.translated(up),ahead):
			global_position += up
	_apply_liquid(delta,jump_held or up_held,down_held)
	if raid_resolved: return
	move_and_slide()
	var ground_dx := get_position_delta().x
	if stepping and (_step_distance <= 0 or is_on_wall()):
		_step_distance = 0
		velocity.x = 0
	var walking := is_on_floor() and absf(ground_dx) > 0.05 and not controls_locked and not build_mode_override
	if is_on_floor():
		_resolve_landing(am)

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
				if not GameState.has_partner_active("ignis") and not bool(am["immune_spike"]):
					take_ballistic_damage(15, 6.0, 2, Vector2(-facing * 80.0, -170.0), "地牢尖刺机关", null, Impact.GROUND)

	var mpos := _aim_point()
	if not controls_locked and _landing_stagger <= 0.0 and not build_mode_override and roll_timer <= 0.0:
		if _ranged_release_left <= 0.0:
			if carry_weapon_low:
				if walking:
					facing = 1 if ground_dx > 0.0 else -1
			elif absf(mpos.x - global_position.x) > 6.0:
				facing = 1 if mpos.x >= global_position.x else -1

		if not carry_weapon_low:
			var lmb_now: bool = _attack_pressed(MOUSE_BUTTON_LEFT,JOY_AXIS_TRIGGER_RIGHT)
			var rmb_now: bool = _attack_pressed(MOUSE_BUTTON_RIGHT,JOY_AXIS_TRIGGER_LEFT)
			if active_slot == 0:
				_weapon_buttons(delta,lmb_now,rmb_now,move_x,up_held,mpos)
			else:
				if lmb_now: perform_primary_action(mpos)
			if rmb_now: perform_secondary_action(mpos)

	# Drive layered CharacterRig state machine
	var aim_ang: float = (mpos - (global_position + Vector2(0, -22))).angle()
	if _ranged_release_left > 0.0 and active_slot == 0 and roll_timer <= 0.0:
		aim_ang = _ranged_release_angle
	elif carry_weapon_low and active_slot == 0 and _action_cd <= 0.0 and not _was_lmb_down and not _was_rmb_down:
		aim_ang = 0.50 if facing > 0 else PI - 0.50
	var st: int = CharacterRig.AnimState.IDLE
	if _plunge_active:
		st = _plunge_pose()
		aim_ang = _plunge_dir.angle()
	elif roll_timer > 0.0:
		st = CharacterRig.AnimState.ROLL
	elif grapple_active:
		st = CharacterRig.AnimState.HANG if is_hanging_from_hook() else CharacterRig.AnimState.TOW
		if _grapple_pull_enemy and is_on_floor(): st = CharacterRig.AnimState.HAUL
	elif not is_on_floor() and _air_hover_t > 0.0:
		st = CharacterRig.AnimState.HOVER
	elif not is_on_floor() and _air_slowfall_t > 0.0:
		st = CharacterRig.AnimState.GLIDE
	elif not is_on_floor():
		st = CharacterRig.AnimState.JUMP if velocity.y < 0.0 else CharacterRig.AnimState.FALL
	elif walking:
		st = CharacterRig.AnimState.RUN
	if rig != null:
		var stance_ratio: float = 0.0
		if active_slot == 0 and _charge_hold_t > 0.06:
			var c_sub_r: String = str(ItemDB.get_item(GameState.equipped_weapon).get("subtype", ""))
			var req_r: float = WeaponBehaviors.charge_threshold(c_sub_r)
			stance_ratio = clampf(_charge_hold_t / maxf(0.18, req_r), 0.0, 1.2) if req_r > 0.0 else 0.0
		if _sight_time > 0: stance_ratio = _sight_time / Moves.sight_seconds(ItemDB.get_item(GameState.equipped_weapon))
		var chain_out := _flail_fx_timer > 0.0 or _charge_hold_t >= 0.18 or st == CharacterRig.AnimState.DROP_CHAIN
		var parry_progress := -1.0
		if _parry_duration > 0.0 and is_parry_active():
			parry_progress = 1.0 - _parry_window / _parry_duration
		rig.set_combat_stance(stance_ratio, _shield_guard_timer > 0.0 or _iron_brace_timer > 0.0,
			_flail_spin_angle, chain_out, parry_progress)
		var pose_side := facing
		if st == CharacterRig.AnimState.DROP_SPEAR:
			pose_side = int(signf(_plunge_dir.x)) if absf(_plunge_dir.x) > 0.05 else facing
		elif not _plunge_active and rig.sync_melee_pose(_melee_phase, _melee_phase_t, _melee_data):
			var strike_dir: Vector2 = _melee_data.aim_dir
			aim_ang = strike_dir.angle()
			pose_side = _melee_data.pose_side
		rig.update_rig(delta, st, pose_side, aim_ang, reload_timer > 0.0, _damage_flash, ground_dx)
		rig.grip_hook(grapple_active or grapple_flying, _hook_display_tip())
	queue_redraw()


func _draw_gear_piece(frame: int, at: Vector2, angle := 0.0, side := 1) -> void:
	draw_set_transform(at.round(), angle, Vector2(side, 1))
	draw_texture_rect_region(HARDWARE, Rect2(-HARDWARE_SIZE * 0.5, HARDWARE_SIZE),
		Rect2(Vector2(frame * HARDWARE_SIZE.x, 0), HARDWARE_SIZE))


func _draw_chain(ball: Vector2, bow: float) -> void:
	var start := to_local(rig.get_muzzle_global_pos()) if rig != null else Vector2(0, -18)
	var normal := (ball - start).normalized().orthogonal()
	var links := maxi(1, ceili(start.distance_to(ball) / 8.0))
	var previous := start
	for link in range(1, links + 1):
		var u := float(link) / links
		var point := start.lerp(ball, u) + normal * (sin(u * PI) * bow)
		_draw_gear_piece(link % 2, (previous + point) * 0.5, (point - previous).angle())
		previous = point
	_draw_gear_piece(2, ball)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if _sight_time > 0:
		var point := to_local(_aim_point()).round()
		var ratio := minf(1.0,_sight_time / Moves.sight_seconds(ItemDB.get_item(GameState.equipped_weapon)))
		var radius := roundf(15.0 - 10.0*ratio)
		var ink := Color("#fbe19b") if ratio >= 1.0 else Color("#aad9ed")
		for ray in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			draw_line(point + ray*radius, point + ray*(radius+4),ink,1)
		draw_arc(point, radius+2, -PI/2, -PI/2+ratio*TAU,24,ink,1)
	elif UiFeedback.active_pad >= 0 and not controls_locked and not carry_weapon_low and not build_mode_override:
		var aim := Vector2(UiFeedback.pad_axis(JOY_AXIS_RIGHT_X),UiFeedback.pad_axis(JOY_AXIS_RIGHT_Y))
		if aim.length_squared() >= 0.05:
			var cursor := to_local(_aim_point()).round()
			for ray in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
				draw_line(cursor + ray*3, cursor + ray*7,Color("#211725"),3)
				draw_line(cursor + ray*3, cursor + ray*6,Color("#ffe79a"),1)
	if grapple_flying or grapple_active:
		var start_local := to_local(rig.hook_grip()) if rig != null else Vector2(0, -18)
		var end_local: Vector2 = to_local(_hook_display_tip())
		draw_line(start_local.round(), end_local.round(), Color("#252335"), 3.0)
		draw_line(start_local.round(), end_local.round(), Color("#96acb1"), 1.0)
		_draw_gear_piece(6 if grapple_active else 5, end_local, start_local.angle_to_point(end_local))
		draw_set_transform(Vector2.ZERO)

	var charging := active_slot == 0 and _charge_hold_t > 0.12
	var charge_kind := str(ItemDB.get_item(GameState.equipped_weapon).get("subtype", "")) if charging or _post_pogo_iaido_t > 0.0 else ""
	if active_slot == 0 and rig != null:
		if _post_pogo_iaido_t > 0.0 and is_on_floor() and charge_kind == "blade":
			_draw_gear_piece(7, to_local(rig.hand_socket.global_position) + Vector2(facing * 4, -4))
			draw_set_transform(Vector2.ZERO)
		if _slingshot_t > 0.0:
			var flight := _slingshot_vel.normalized()
			_draw_gear_piece(8, Vector2(0, -7) - flight * 14.0, flight.angle())
			draw_set_transform(Vector2.ZERO)
	var spinning := charging and charge_kind == "flail" and _charge_hold_t >= 0.18
	if _plunge_active and _plunge_subtype == "flail":
		_draw_chain(Vector2(0, -14) + Vector2.from_angle(_flail_spin_angle) * 35.0, 3.0 * facing)
	elif _flail_fx_timer > 0.0 and not spinning:
		var t := 1.0 - clampf(_flail_fx_timer / 0.24, 0.0, 1.0)
		if _flail_sweep_radius > 0.0:
			var orbit := _flail_spin_angle + t * TAU * facing
			_draw_chain(Vector2(0, -19) + Vector2.from_angle(orbit) * _flail_sweep_radius, 4.0 * facing)
		else:
			var hinge := to_local(rig.get_muzzle_global_pos()) if rig != null else Vector2(0, -18)
			var end := to_local(_flail_fx_target).lerp(hinge, smoothstep(0.48, 1.0, t))
			_draw_chain(end, sin(t * PI) * 6.0 * facing)

	if _shield_guard_timer > 0.0 and active_slot == 0 and GameState.hand_type(GameState.equip_slots.primary) in ["shield", "mace"]:
		_draw_gear_piece(4, Vector2(facing * 14, -18), 0.0, facing)
		draw_set_transform(Vector2.ZERO)

	# Reload timing lives in CombatReadout so the key and band stay pixel-aligned.
	if spinning:
		var spin_r := _spin_radius()
		var ball := Vector2.from_angle(_flail_spin_angle) * spin_r + Vector2(0, -18)
		_draw_chain(ball, 4.0 * facing)
	elif med_timer > 0.0 and med_total > 0.0:
		var mr: float = 1.0 - clampf(med_timer / med_total, 0.0, 1.0)
		draw_rect(Rect2(-16, -46, 32, 5), Color("#100c16"))
		draw_rect(Rect2(-15, -45, 30.0 * mr, 3), Color("#6ee08a"))

	# Terraria Smart Cursor tile highlight
	if tile_world != null and tile_world.destructible and not controls_locked and not build_mode_override:
		if active_slot in [1, 2, 3]:
			var mpos := _aim_point()
			if mpos.distance_to(global_position + Vector2(0, -16)) <= MINE_REACH_PX:
				var tc: Vector2i = tile_world.world_to_tile(mpos)
				var top_left: Vector2 = to_local(Vector2(tc.x * 16, tc.y * 16))
				draw_rect(Rect2(top_left, Vector2(16, 16)), Color(0.98, 0.88, 0.47, 0.55), false, 1.0)

	# 抛物弹道下坠预览弧线（拉弓蓄力、持重型榴弹短炮或手持第 5 槽爆破弹时实时显示真实重力+风阻落点！）
	if not controls_locked and not build_mode_override:
		_draw_ballistic_preview_arc()


func _draw_ballistic_preview_arc() -> void:
	var sim_vel := Vector2.ZERO
	var sim_grav := 0.0
	var sim_drag := 0.0
	var start_w := global_position + Vector2(0, -19)
	var mpos := _aim_point()
	var aim_d: Vector2 = (mpos - (global_position + Vector2(0, -19))).normalized()
	if aim_d.length_squared() < 0.01:
		aim_d = Vector2(facing, 0)
	var arc_col := Color(0.98, 0.88, 0.47, 0.58)

	if active_slot == 4 and GameState.count_carried_item("item_bomb") > 0:
		start_w = global_position + Vector2(0, -20)
		sim_vel = aim_d * 230.0 + Vector2(0, -65.0)
		sim_grav = 480.0
		arc_col = Color(1.0, 0.52, 0.38, 0.62)
	elif active_slot == 0:
		var wdef := GameState.active_weapon_data()
		if str(wdef.get("wtype", "")) != "ranged":
			return
		var sub: String = str(wdef.get("subtype", ""))
		var g_sc: float = float(wdef.get("gravity_scale", 0.0))
		var show_arc: bool = (sub in ["longbow", "shortbow"] and _charge_hold_t > 0.08) or g_sc >= 0.42
		if not show_arc:
			return
		if rig != null:
			start_w = _unobstructed_muzzle(rig.get_muzzle_global_pos())
			var to_target := mpos - start_w
			if to_target.dot(aim_d) > 0.0: aim_d = to_target.normalized()
		var spd: float = float(wdef.get("proj_speed", 460.0)) * (1.0 + float(GameState.get_accessory_modifiers()["proj_speed_bonus"]))
		sim_drag = float(wdef.get("air_drag", 0.25))
		var lift: float = -float(wdef.get("aim_lift", 0.024)) * absf(aim_d.x) * signf(aim_d.x)
		if sub == "longbow":
			var req_lb: float = WeaponBehaviors.charge_threshold("longbow")
			var ratio_lb: float = clampf(_charge_hold_t / maxf(0.1, req_lb), 0.0, 1.0)
			spd = lerpf(spd * 0.68, 740.0, ratio_lb)
			g_sc = lerpf(0.58, maxf(0.12, g_sc * 0.72), ratio_lb)
			sim_drag = lerpf(0.55, 0.18, ratio_lb)
			lift = -lerpf(0.012, 0.018, ratio_lb) * absf(aim_d.x) * signf(aim_d.x)
		sim_vel = aim_d.rotated(lift) * spd
		sim_grav = EnemyAttackPattern.GRAVITY * g_sc
	else:
		return

	var p_sim: Vector2 = start_w
	var dt: float = 0.045
	for step_i in range(1, 11):
		if sim_drag > 0.0:
			sim_vel *= maxf(0.25, 1.0 - sim_drag * dt)
		sim_vel.y += sim_grav * dt
		p_sim += sim_vel * dt
		if tile_world != null:
			var tc_s: Vector2i = tile_world.world_to_tile(p_sim)
			if tile_world.is_solid(tc_s.x, tc_s.y):
				draw_circle(to_local(p_sim), 2.4, Color(arc_col.r, arc_col.g, arc_col.b, 0.85))
				break
		var fade: float = (1.0 - float(step_i) / 11.5) * arc_col.a
		draw_circle(to_local(p_sim), 1.4, Color(arc_col.r, arc_col.g, arc_col.b, fade))


func release_grapple(grant_slingshot: bool = false) -> void:
	if grant_slingshot and grapple_active and velocity.length() > 125.0:
		_slingshot_t = 0.65
		_slingshot_vel = velocity
		WeaponVfx.play_motion(get_parent(), global_position + Vector2(0,-18), velocity.normalized(), WeaponVfx.Art.SLIPSTREAM, 54.0, 0.15)
	if rig != null:
		rig.grip_hook(false, grapple_tip)
	grapple_active = false
	grapple_flying = false
	_grapple_aim_cell = NO_GRAPPLE_CELL
	_grapple_enemy = null
	_grapple_pull_enemy = false


func is_hanging_from_hook() -> bool:
	return grapple_active and _grapple_enemy == null and grapple_tip.distance_to(global_position + Vector2(0, -18)) <= 24.0


func _hook_display_tip() -> Vector2:
	if grapple_active and _grapple_enemy == null:
		if tile_world != null:
			var cell := tile_world.world_to_tile(grapple_tip)
			if tile_world.get_tile(cell.x, cell.y) == TileWorld.T_BRICK_PLATFORM: return grapple_tip
		var longest := maxf(absf(grapple_vel.x), absf(grapple_vel.y))
		if longest > 0.0:
			# Physics holds the centre of the tile. The jaws bite its exposed face.
			return grapple_tip - grapple_vel / longest * (TileWorld.TILE_SIZE * 0.5)
	return grapple_tip


# The transformed duke keeps a stationary origin at floor level.
func _hook_anchor(enemy: Node2D) -> Vector2:
	if enemy is CaveEnemy and enemy.kind == "mini_crimson_duke" and is_instance_valid(enemy.arena_form):
		return enemy.melee_target(global_position)
	return enemy.global_position + Vector2(0, -16)


func toggle_grapple(target_world_pos: Vector2) -> void:
	if tile_world == null:
		return
	if grapple_active or grapple_flying:
		release_grapple(true)
		return
	var origin: Vector2 = global_position + Vector2(0, -18)
	if not spend_stamina(6.0): return
	var cell := tile_world.world_to_tile(target_world_pos)
	_grapple_aim_cell = cell if tile_world.grapple_anchors.has(cell) else NO_GRAPPLE_CELL
	if _grapple_aim_cell != NO_GRAPPLE_CELL:
		target_world_pos = tile_world.grapple_target(cell)
	var dir: Vector2 = (target_world_pos - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(facing, -0.5).normalized()
	grapple_flying = true
	grapple_active = false
	_grapple_enemy = null
	_grapple_pull_enemy = false
	grapple_tip = origin
	if rig != null:
		rig.grip_hook(true, origin + dir * 12.0)
	grapple_vel = dir * 520.0
	AudioManager.play_sfx("sfx_grapple_fire", -5.0, 0.10)


func _update_grapple(delta: float, jump_just: bool, move_x: float) -> void:
	var am: Dictionary = GameState.get_accessory_modifiers()
	var max_range: float = (255.0 if GameState.has_partner_active("arachne") else 176.0) * (1.0 + float(am["grapple_range_bonus"]))
	var origin: Vector2 = global_position + Vector2(0, -18)
	if grapple_flying:
		grapple_tip += grapple_vel * delta
		if grapple_tip.distance_to(origin) > max_range:
			grapple_flying = false
			return
		# 1. 优先判定钩爪命中敌人（轻怪拉向自己，重怪/Boss把自己拉向目标！）
		var candidates: Array[Node] = []
		if _grapple_aim_cell == NO_GRAPPLE_CELL: candidates = get_tree().get_nodes_in_group("enemy")
		for e in candidates:
			var e2d := e as Node2D
			var epos: Vector2 = _hook_anchor(e2d)
			var hit_r: float = (float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0) + 8.0
			if grapple_tip.distance_to(epos) <= hit_r:
				if not can_reach_enemy(e): continue
				grapple_flying = false
				grapple_active = true
				_grapple_enemy = e2d
				var w_cls: int = int(e.get("mob_weight")) if e.get("mob_weight") != null else 0
				_grapple_pull_enemy = (w_cls == 0)
				grapple_tip = epos
				WeaponVfx.play_motion(get_parent(), grapple_tip, grapple_vel.normalized(), WeaponVfx.Art.HOOK_CONTACT, 52.0, 0.13)
				cushion_fall()
				_air_jumps_left = GameState.get_total_extra_jumps()
				_air_slowfall_budget = 0.55
				if e.has_method("apply_stun"):
					e.call("apply_stun", 0.45)
				AudioManager.play_sfx("sfx_grapple_latch", -4.5, 0.08)
				CombatReadout.pop(self, &"hook")
				return
		# 2. 判定钩中岩壁或砖平台
		if tile_world != null:
			var tc: Vector2i = tile_world.world_to_tile(grapple_tip)
			# An aimed hook can pass underneath nearer one-way ledges. Solid walls still stop it.
			var hit_brick := tile_world.grapple_anchors.has(tc) and (_grapple_aim_cell == NO_GRAPPLE_CELL or tc == _grapple_aim_cell)
			if tile_world.is_solid(tc.x, tc.y) or hit_brick:
				grapple_flying = false
				grapple_active = true
				_grapple_enemy = null
				_grapple_pull_enemy = false
				grapple_tip = tile_world.grapple_target(tc)
				WeaponVfx.play_motion(get_parent(), _hook_display_tip(), grapple_vel.normalized(), WeaponVfx.Art.HOOK_CONTACT, 52.0, 0.13)
				cushion_fall()
				_air_jumps_left = GameState.get_total_extra_jumps()
				_air_slowfall_budget = 0.55
				AudioManager.play_sfx("sfx_grapple_latch", -5.5, 0.12)
	elif grapple_active:
		if jump_just:
			release_grapple(true)
			velocity.y = JUMP_VEL * 0.94
			velocity.x += move_x * 78.0
			_jump_buf_timer = 0.0
			return
		# 敌人钩爪牵引逻辑
		if _grapple_enemy != null:
			if not is_instance_valid(_grapple_enemy):
				release_grapple(false)
				return
			var epos: Vector2 = _hook_anchor(_grapple_enemy)
			grapple_tip = epos
			var to_hook: Vector2 = epos - origin
			var dist: float = to_hook.length()
			var stop := 28.0
			var foe := _grapple_enemy as CaveEnemy
			if foe != null:
				var spacing := clampf(foe.hit_radius + _attack_spacing() + 4.0, 32.0, 64.0)
				stop = lerpf(spacing, stop, smoothstep(10.0, 30.0, absf(to_hook.y)))
			if dist <= stop:
				if _grapple_pull_enemy and foe != null and foe.velocity.x * to_hook.x < 0:
					foe.velocity.x *= 0.12
				release_grapple(true)
				if velocity.x * to_hook.x > 0: velocity.x *= 0.12
				return
			if _grapple_pull_enemy:
				# 轻型怪直接拉向玩家身前，玩家顺势轻微前跨
				var pull_dir: Vector2 = (origin - epos).normalized()
				if _grapple_enemy is CharacterBody2D:
					(_grapple_enemy as CharacterBody2D).velocity = pull_dir * 340.0 + Vector2(0.0, -45.0)
				else:
					_grapple_enemy.global_position += pull_dir * 320.0 * delta
				velocity = to_hook.normalized() * 65.0
			else:
				# 重型/Boss 怪：玩家高速飞索突进过去！
				velocity = to_hook.normalized() * 365.0
			cushion_fall()
			return
		# Brick ledges pull the hunter close enough to vault onto the top.
		var brick_ledge := false
		if tile_world != null:
			var cell := tile_world.world_to_tile(grapple_tip)
			if not tile_world.is_grapple_surface(cell):
				release_grapple(false)
				return
			brick_ledge = tile_world.get_tile(cell.x, cell.y) == TileWorld.T_BRICK_PLATFORM
		var to_hook_w: Vector2 = grapple_tip - origin
		var dist_w: float = to_hook_w.length()
		var slack := 2.0 if brick_ledge else 14.0
		var stiffness := 12.0 if brick_ledge else 9.0
		velocity = to_hook_w.normalized() * minf(320.0, dist_w * stiffness) if dist_w > slack else Vector2.ZERO
		cushion_fall()


func _plunge_pose() -> CharacterRig.AnimState:
	match _plunge_subtype:
		"spear": return CharacterRig.AnimState.DROP_SPEAR
		"flail": return CharacterRig.AnimState.DROP_CHAIN
	return CharacterRig.AnimState.DROP_HEAVY


func refresh_plunge_pose() -> void:
	if rig != null:
		rig.set_combat_stance(0.0, false, _flail_spin_angle, _plunge_subtype == "flail")
		rig.update_rig(0.0, _plunge_pose(), facing, _plunge_dir.angle(), false, false)


func _update_plunge_dive(delta: float) -> void:
	if not _plunge_active:
		return
	if _plunge_subtype == "spear":
		velocity = _plunge_dir * 465.0
	elif _plunge_subtype == "flail":
		_flail_spin_angle += delta * 24.0 * float(facing)
		velocity.y = minf(velocity.y + GRAVITY * 1.15 * delta, 380.0)
	else:
		velocity.y = minf(velocity.y + GRAVITY * 1.65 * delta, 540.0)
	_peak_fall_speed = 0.0  # 主动下坠攻击绝不触发高空摔伤

	# 俯冲途中的穿刺/旋转刮伤判定（长枪龙骑贯刺 & 连枷旋链钻坠）
	var center: Vector2 = global_position + Vector2(0, -14)
	if _plunge_subtype in ["spear", "flail"]:
		for e in get_tree().get_nodes_in_group("enemy"):
			var eid: int = e.get_instance_id()
			if _plunge_hit_ids.has(eid): continue
			var e2d := e as Node2D
			var dist_e: float = (e2d as CaveEnemy).melee_target(center, 14.0).distance_to(center)
			if dist_e <= (42.0 if _plunge_subtype == "flail" else 34.0):
				if not can_reach_enemy(e): continue
				_plunge_hit_ids[eid] = true
				var pdmg: int = int(round(float(_plunge_data.get("dmg", 24)) * (1.32 if _plunge_subtype == "spear" else 0.92)))
				var kvec: Vector2 = (_plunge_dir * 260.0) if _plunge_subtype == "spear" else Vector2(float(facing) * 140.0, -120.0)
				if e.has_method("take_combat_hit"):
					e.call("take_combat_hit", pdmg, float(_plunge_data.get("armor_dmg", 14.0)) * 1.3,
						int(_plunge_data.get("pen", 2)) + 1, kvec, true, true, 46.0 if _plunge_subtype == "spear" else 28.0, true, 3.8, _plunge_data.gear)
				notify_landed_hit("melee")
				if _plunge_subtype == "flail":
					# 连枷钻坠命中敌人向上弹起，可衔接空中追击！
					_plunge_active = false
					velocity.y = -245.0
					_air_jumps_left = maxi(_air_jumps_left, 1)
					WeaponVfx.spawn_spin_ring(get_parent(), center, 42.0, "flail")
					if rig != null: rig.trigger_strike(Vector2(facing, 0), 0, false, "rebound")
					AudioManager.play_sfx("sfx_heavy_swing", -3.0, 0.10)
					return

	# 着地结算（斧/锤陨石坠击范围震荡波；长枪落地刹车火星；连枷着地停稳）
	if is_on_floor():
		var drop_px: float = maxf(0.0, global_position.y - _plunge_start_y)
		var drop_ratio: float = clampf(drop_px / 160.0, 0.0, 1.0)
		_plunge_active = false
		_peak_fall_speed = 0.0
		if rig != null: rig.trigger_strike(Vector2(facing, 0), 0, false, "plunge_land")
		if _plunge_subtype in ["axe", "mace"]:
			var slam_r: float = lerpf(72.0, 118.0, drop_ratio)
			var dmg_m: float = lerpf(1.28, 1.88, drop_ratio)
			var poise_v: float = lerpf(56.0, 96.0, drop_ratio)
			WeaponVfx.play_motion(get_parent(), global_position, Vector2.RIGHT, WeaponVfx.Art.LANDING, slam_r, 0.21)
			AtmosphereEngine.flash(get_parent(), global_position + Vector2(0, -8), Color(1.0, 0.72, 0.30, 0.52), slam_r, 0.18)
			PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position, Vector2.UP, 12)
			if tile_world != null:
				var tc_b: Vector2i = tile_world.world_to_tile(global_position + Vector2(0, 4))
				PhysicsFx.spawn_tile_debris(get_parent(), tile_world, global_position, tile_world.get_tile(tc_b.x, tc_b.y), 10)
			AudioManager.play_sfx("sfx_meteor_slam", -2.5, 0.08)
			Fx.directional_shake(get_tree(), Vector2.DOWN, lerpf(4.2, 7.5, drop_ratio), 0.18)
			Fx.camera_punch_zoom(get_tree(), 1.045, 0.10)
			var hit_nodes: Array[Node] = []
			for e in get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var dv: Vector2 = (e2d as CaveEnemy).melee_target(global_position, 14.0) - global_position
				if dv.length() <= slam_r:
					if not can_reach_enemy(e): continue
					var fd: int = int(round(float(_plunge_data.get("dmg", 28)) * dmg_m))
					var kvec: Vector2 = Vector2(signf(dv.x if absf(dv.x) > 4.0 else float(facing)) * 220.0, -175.0)
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", fd, float(_plunge_data.get("armor_dmg", 16.0)) * 1.5,
							int(_plunge_data.get("pen", 2)) + 1, kvec, drop_ratio >= 0.45 or _plunge_data.crit >= 1.0, true, poise_v, true, 5.2, _plunge_data.gear)
					hit_nodes.append(e)
			if not hit_nodes.is_empty():
				notify_landed_hit("melee")
				CombatFeedback.apply_local_hitstop(self, hit_nodes, 0.095, false)
		else:
			PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position, Vector2.UP, 8)
			if _plunge_subtype == "spear":
				PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, global_position, -_plunge_dir, 6, Color("#c3dce0"))
			velocity.x *= 0.45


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


func try_parry(window_dur: float = 0.22) -> bool:
	if active_slot != 0 or GameState.hand_type(GameState.equip_slots.primary) not in ["sword","blade"]: return false
	if _parry_cd > 0.0 or roll_timer > 0.0 or med_timer > 0.0:
		return false
	if _melee_phase == MeleePhase.ACTIVE:
		return false
	if _melee_phase == MeleePhase.WINDUP or _melee_phase == MeleePhase.RECOVERY:
		if _melee_phase == MeleePhase.RECOVERY and str(_melee_data.get("weight", "medium")) == "heavy":
			return false
		_cancel_melee_swing()
	_parry_duration = window_dur
	_parry_window = window_dur
	_parry_cd = 0.72
	_shield_guard_timer = maxf(_shield_guard_timer, 0.28)
	AudioManager.play_sfx("sfx_parry", -7.0, 0.22)
	return true


func is_parry_active() -> bool:
	return _parry_window > 0.0 and active_slot == 0 and GameState.hand_type(GameState.equip_slots.primary) in ["sword","blade"]


func on_parry_success(attacker: Node = null, incoming_hit := Vector2.INF) -> void:
	_parry_window = 0.0
	_parry_cd = 0.20
	_invuln_timer = maxf(_invuln_timer, 0.35)
	_parry_crit_timer = 2.0
	GameState.stamina = minf(GameState.get_max_stamina(), GameState.stamina + 10.0)
	AudioManager.play_sfx("sfx_parry_perfect", -1.0, 0.04)
	var contact := global_position + Vector2(facing * 18, -32)
	if rig != null and rig.held_spr.visible:
		var grip := rig.hand_socket.global_position
		var tip := rig.get_muzzle_global_pos()
		# Project low and high shots onto the visible steel, clear of the hand.
		if incoming_hit.is_finite():
			contact = Geometry2D.get_closest_point_to_segment(incoming_hit, grip.lerp(tip, 0.14), tip)
		else:
			contact = grip.lerp(tip, 0.52)
	AtmosphereEngine.flash(get_parent(), contact, Color(1.0, 0.85, 0.52, 0.48), 56.0, 0.12)
	preload("res://scripts/combat/combat_juice_vfx.gd").spawn_blade_parry(get_parent(), contact, facing)
	CombatFeedback.apply_local_hitstop(self, [attacker] if attacker != null else [], 0.085)
	Fx.directional_shake(get_tree(), Vector2(facing, -0.2), 4.8, 0.14)
	Fx.camera_punch_zoom(get_tree(), 1.038, 0.09)
	CombatReadout.pop(self, &"parry")
	if attacker is CaveEnemy and attacker.duelist != null and attacker.duelist.is_active_duelist():
		attacker.duelist.on_parried_by_player(self)
	elif attacker != null and is_instance_valid(attacker):
		if attacker.has_method("apply_poise_damage"):
			attacker.call("apply_poise_damage", 42.0, Vector2(facing * 140.0, -40.0))
		if attacker.has_method("apply_stun"):
			attacker.call("apply_stun", 1.6)


func on_blade_clash(opponent: Node2D) -> void:
	# Scheme A (Sekiro-style high-frequency clash): zero HP loss, crisp hitstop, sparks,
	# tiny recoil, and immediate cancel window so the player can chain straight into the next slash or parry.
	var push_dir := signf(global_position.x - opponent.global_position.x)
	if push_dir == 0.0: push_dir = -float(facing)
	velocity.x = push_dir * 86.0
	_invuln_timer = maxf(_invuln_timer, 0.14)
	_melee_phase = MeleePhase.RECOVERY
	_melee_phase_t = 0.04
	_action_cd = 0.04
	_parry_cd = minf(_parry_cd, 0.06)
	_combo_reset_t = maxf(_combo_reset_t, 0.95)
	GameState.stamina = minf(GameState.get_max_stamina(), GameState.stamina + 6.0)
	var mid := (global_position + opponent.global_position) * 0.5 + Vector2(0, -34)
	preload("res://scripts/combat/combat_juice_vfx.gd").spawn_clash_burst(get_parent(), mid, 2)
	AtmosphereEngine.flash(get_parent(), mid, Color("#fff2c2"), 88.0, 0.14)
	Fx.directional_shake(get_tree(), Vector2(-push_dir, -0.15), 4.2, 0.11)
	Fx.camera_punch_zoom(get_tree(), 1.028, 0.08)
	CombatFeedback.apply_local_hitstop(self, [opponent], 0.082)
	CombatReadout.pop(self, &"parry")


func on_boss_deflected(opponent: Node2D) -> void:
	# Boss deflected a predictable light slash: push back slightly, keep parry ready so player can parry the counter-slash!
	var push_dir := signf(global_position.x - opponent.global_position.x)
	if push_dir == 0.0: push_dir = -float(facing)
	velocity.x = push_dir * 125.0
	_melee_phase = MeleePhase.RECOVERY
	_melee_phase_t = 0.14
	_action_cd = 0.14
	_parry_cd = 0.0
	var mid := (global_position + opponent.global_position) * 0.5 + Vector2(0, -34)
	preload("res://scripts/combat/combat_juice_vfx.gd").spawn_deflect_burst(get_parent(), mid, Vector2(-push_dir, -0.2))
	AtmosphereEngine.flash(get_parent(), mid, Color("#d4e8ff"), 72.0, 0.12)
	Fx.camera_shake(get_tree(), 3.2, 0.10)
	CombatFeedback.apply_local_hitstop(self, [opponent], 0.065)


func perform_secondary_action(target_pos: Vector2, axis := 0.0) -> void:
	if active_slot == 0:
		var wdef_alt := GameState.active_weapon_data()
		if not wdef_alt.is_empty():
			if WeaponBehaviors.perform_alt_skill(self,wdef_alt,target_pos) and absf(axis) > 0.35:
				if wdef_alt.subtype not in ["shortbow","longbow","crossbow","handcannon","flail","shield"]:
					begin_step(axis,float(Moves.form(str(wdef_alt.subtype))[7]))
		return
	if _action_cd > 0.0:
		return
	if tile_world != null and tile_world.destructible:
		if try_place_tile_item("item_platform", TileWorld.T_PLATFORM, target_pos):
			_action_cd = 0.13


func weapon_origin(target_pos: Vector2) -> Vector2:
	return _unobstructed_muzzle(rig.aim_muzzle_at(target_pos)) if rig != null else global_position + Vector2(0, -19)


func begin_ranged_shot(target_pos: Vector2, recoil := true) -> Transform2D:
	var shoulder := global_position + Vector2(0, -19)
	var offset := target_pos - shoulder
	if absf(offset.x) > 3.0:
		facing = 1 if offset.x > 0.0 else -1
	var direction := offset.normalized() if not offset.is_zero_approx() else Vector2(facing, 0)
	var origin := shoulder
	if rig != null:
		rig.facing = facing
		var muzzle := rig.pose_ranged_shot(target_pos, recoil)
		origin = _unobstructed_muzzle(muzzle)
		if origin.is_equal_approx(muzzle):
			direction = rig.held_spr.global_transform.x.normalized()
	_ranged_release_angle = direction.angle()
	_ranged_release_left = 0.10
	return Transform2D(_ranged_release_angle, origin)


func eject_spent_case(heavy: bool) -> void:
	var receiver := global_position + Vector2(facing * 4, -21)
	if rig != null:
		receiver = rig.held_spr.to_global(Vector2(7, -3))
	PhysicsFx.spawn_shell_casing(get_parent(), tile_world, receiver, -float(facing), heavy)


func consume_tether_crit() -> bool:
	var weapon: ItemInstance = GameState.equip_slots.primary
	if _slingshot_t <= 0 or weapon == null or weapon.bonus("tether") == 0: return false
	CombatReadout.trigger_trait(self,weapon,"tether")
	_slingshot_t = 0
	return true


func weapon_recovery(seconds: float) -> float:
	var weapon: ItemInstance = GameState.equip_slots.primary
	return seconds / (1.0 + weapon.bonus("speed") * 0.01) if weapon != null else seconds


func apply_weapon_recoil(horizontal_impulse: float) -> void:
	var weapon: ItemInstance = GameState.equip_slots.primary
	var scale_factor := 1.0 - weapon.bonus("recoil") * 0.01 if weapon != null else 1.0
	velocity.x -= horizontal_impulse * scale_factor


func attack_factor(subtype: String, mods: Dictionary) -> float:
	var bonus := float(mods.all_dmg_bonus)
	if GameState.hp < GameState.get_max_hp() * 0.5: bonus += float(mods.low_hp_dmg_bonus)
	if subtype in ["shortbow","longbow","crossbow"]: bonus += float(mods.bow_dmg_bonus)
	elif subtype in ["matchlock","handcannon"]: bonus += float(mods.gun_dmg_bonus)
	if grapple_active and GameState.has_partner_active("arachne"): bonus += 0.25
	return _swap_damage_mult + bonus


func emit_weapon_noise(weapon: Dictionary) -> void:
	if tile_world != null: tile_world.noise_emitted.emit(global_position,Moves.noise_radius(weapon))


func can_reach_enemy(target: Node) -> bool:
	if not is_instance_valid(target) or not target is Node2D: return false
	return tile_world == null or tile_world.can_reach_enemy(global_position - Vector2(0,16),target)


func _unobstructed_muzzle(tip: Vector2) -> Vector2:
	var shoulder := global_position + Vector2(0, -19)
	return tip if EnemyAttackPattern.clear_segment(tile_world, shoulder, tip) else shoulder


func _attack_with_weapon(target_pos: Vector2, move := "") -> void:
	if med_timer > 0.0:
		return
	var wdef := GameState.active_weapon_data()
	if wdef.is_empty():
		return
	var gear: ItemInstance = GameState.equip_slots.primary
	var am: Dictionary = GameState.get_accessory_modifiers()
	var wtype: String = str(wdef.get("wtype", "melee"))
	var subtype: String = str(wdef.get("subtype", ""))
	if wtype == "ranged" and GameState.loaded_rounds() <= 0:
		start_reload()
		return
	if not spend_stamina(Moves.cost(wdef,move)): return
	if move == Moves.UP:
		var side := signf(target_pos.x-global_position.x)
		target_pos = global_position + Vector2(side * (40.0 if wtype == "melee" else 18.0),-110)
	if move == Moves.DASH:
		var step := signf(target_pos.x-global_position.x)
		facing = int(step)
		begin_step(step,float(Moves.form(subtype)[7]))
		WeaponVfx.spawn_afterimage(rig)
	elif move == Moves.CHORD:
		WeaponVfx.spawn_afterimage(rig,Color("#ceb07991"))

	var aim_dir: Vector2 = (target_pos - (global_position + Vector2(0, -19))).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(facing, 0)

	var low_hp_active: bool = float(GameState.hp) < float(GameState.get_max_hp()) * 0.5
	var dmg_mult := attack_factor(subtype,am)
	var dmg: int = int(round(float(wdef.get("damage", 18)) * dmg_mult))
	var armor_dmg: float = float(wdef.get("armor_dmg", 10.0)) * (1.0 + float(am["armor_dmg_bonus"]))
	var pen: int = int(wdef.get("pen_level", 1)) + GameState.get_extra_pen_bonus()
	var tether_crit := gear != null and gear.bonus("tether") > 0 and ((grapple_active and wtype == "melee") or _slingshot_t > 0.0)
	var counter_crit := _roll_crit_timer > 0.0 or _parry_crit_timer > 0.0
	var guaranteed_crit: bool = counter_crit or tether_crit
	if guaranteed_crit:
		_roll_crit_timer = 0.0
		_parry_crit_timer = 0.0
	var crit: float = 1.0 if guaranteed_crit else minf(0.85, float(wdef.get("crit_chance", 0.12)) + float(am["all_crit_bonus"]))
	var crit_mult: float = minf(2.25, 1.5 + float(am["crit_mult_bonus"]))
	var kb: float = float(wdef.get("knockback", 140.0))
	var noise_mult: float = (0.55 if GameState.has_raid_modifier("quiet_abyss") else 1.0) * float(am["noise_mult"])
	var tempo := 1 + (gear.bonus("speed") * 0.01 if gear != null else 0.0)

	if wtype == "melee":
		if tether_crit: CombatReadout.trigger_trait(self,gear,"tether")
		# A. 钩爪飞行/钩怪期间按左键 -> 直接触发【飞索突袭】！
		if grapple_active:
			WeaponBehaviors.perform_grapple_melee_strike(self, wdef, target_pos, dmg, pen, armor_dmg, crit, crit_mult, kb)
			return
		var is_down_pogo: bool = (not is_on_floor() and not grapple_active and (UiFeedback.pad_axis(JOY_AXIS_LEFT_Y) > 0.5 or Input.is_action_pressed("move_down")))
		# B. 空中按住 S + 左键：斧/锤/长枪/连枷进入专属高速俯冲派生（陨石坠击/龙骑贯刺/旋链钻坠）！
		if is_down_pogo and gear != null:
			CombatReadout.trigger_trait(self,gear,"falcon")
			dmg = roundi(dmg * (1 + gear.bonus("falcon") * 0.01))
		if is_down_pogo and subtype in ["axe", "mace", "spear", "flail"]:
			if WeaponBehaviors.start_plunge_dive(self, subtype, aim_dir, dmg, pen, armor_dmg, crit, crit_mult, kb, noise_mult):
				return
		var feel: Dictionary = CombatFeedback.get_feel(subtype)
		var m_spd: float = 1.0 + float(am["melee_spd_bonus"]) + (float(am["low_hp_spd_bonus"]) if low_hp_active else 0.0)
		var max_steps: int = WeaponBehaviors.combo_max_steps(subtype)
		var cur_step: int = _combo_step % max_steps
		var combo_mult: float = WeaponBehaviors.combo_step_mult(subtype, cur_step)
		var is_finisher: bool = (cur_step == max_steps - 1)
		_combo_step = (cur_step + 1) % max_steps
		_combo_reset_t = 0.95
		if is_down_pogo:
			aim_dir = Vector2(0.0, 1.0)
		var spd_div: float = maxf(0.55, m_spd * tempo)
		var windup_t: float = float(feel["windup"]) * (1.18 if is_finisher else 1.0) / spd_div
		var active_t: float = float(feel["active"]) * (1.12 if is_finisher else 1.0)
		var recov_t: float = maxf(0.03 if subtype=="dagger" else 0.05, float(wdef.get("cooldown", 0.32)) / maxf(0.5, m_spd) * (1.12 if is_finisher else 1.0) - windup_t - active_t * 0.5)
		_action_cd = windup_t + active_t + recov_t
		var reach: float = Moves.reach(wdef) * (1.0 + float(am["melee_reach_bonus"])) * (1.22 if is_finisher else 1.0)
		kb *= (1.0 + float(am["melee_kb_bonus"])) * (1.35 if is_finisher else 1.0)
		dmg = int(round(float(dmg) * combo_mult))
		var poise_dmg: float = float(feel["poise_dmg"]) * (1.42 if is_finisher else 1.0) * (1.0 + float(am["armor_dmg_bonus"]) * 0.5)
		var lunge_v: float = float(feel["lunge"]) * (1.28 if is_finisher else 1.0)
		# C. 脱钩惯性窗口（Slingshot Momentum）：第一击大幅强化！
		var momentum := _slingshot_t > 0.0
		if momentum:
			_slingshot_t = 0.0
			dmg = int(round(float(dmg) * 1.25))
			poise_dmg *= 1.30
			lunge_v *= 1.32
			CombatReadout.pop(self, &"combo")
		# D. 太刀下劈落地后 0.65s 内瞬发【落刃居合】！
		var instant_iaido: bool = (_post_pogo_iaido_t > 0.0 and subtype == "blade" and is_on_floor())
		if instant_iaido:
			_post_pogo_iaido_t = 0.0
			dmg = int(round(float(dmg) * 1.35))
			reach *= 1.35
			windup_t = 0.01
			CombatReadout.pop(self, &"combo")
		var min_dot := float(wdef.get("arc_cos",-1.0 if subtype == "flail" else (0.72 if subtype == "spear" else 0.10)))
		var swing_style := "landing_draw" if instant_iaido else ("pogo" if is_down_pogo else "")
		_melee_hit_ids = {}
		_melee_hitstop_fired = false
		_melee_data = {
			"subtype": subtype, "weight": str(feel["weight"]), "gear": gear,
			"strike": WeaponVfx.strike_for(subtype) if is_finisher or instant_iaido else WeaponVfx.Strike.PLAIN,
			"combo_step": cur_step, "rarity": int(wdef.get("rarity", 1)), "style": swing_style,
			"windup": windup_t, "active": active_t, "recovery": recov_t,
			"lunge": lunge_v, "momentum": momentum,
			"dmg": dmg, "armor_dmg": armor_dmg, "pen": pen,
			"crit": crit, "crit_mult": crit_mult, "kb": kb, "poise_dmg": poise_dmg,
			"reach": reach, "min_dot": min_dot, "aim_dir": aim_dir, "origin": weapon_origin(target_pos),
			"pose_side": int(signf(aim_dir.x)) if absf(aim_dir.x) > 0.05 else facing,
			"is_finisher": is_finisher, "is_pogo": is_down_pogo,
			"beam": bool(wdef.get("beam", false)), "inflict_bleed": bool(wdef.get("inflict_bleed",false)),
			"proj_color": str(wdef.get("proj_color", "#e85d68")),
			"proj_speed": float(wdef.get("proj_speed", 330.0)),
			"hitstop": float(feel["hitstop"]) * (1.45 if is_finisher else 1.0),
			"shake": float(feel["shake"]) * (1.35 if is_finisher else 1.0),
			"swing_sfx": str(feel["swing_sfx"]),
			"noise_mult": noise_mult * (gear.noise_factor() if gear != null else 1.0),
		}
		Moves.shape_melee(_melee_data,move)
		if move == Moves.CHORD and subtype == "shield": begin_step(aim_dir.x,42.0)
		# E. 跳跃上升期近战派生（升龙斩 / 凌空刺 / 斜上飞刺 / 重武蓄势）
		if move == "" and not is_on_floor() and not is_down_pogo and velocity.y < -45.0:
			WeaponBehaviors.apply_rising_melee_bonus(self, subtype, aim_dir, _melee_data)
			windup_t = float(_melee_data["windup"])
		if subtype == "shield":
			_shield_guard_timer = 0.55
		_melee_phase = MeleePhase.WINDUP
		_melee_phase_t = windup_t
		if rig != null:
			rig.trigger_windup(windup_t, cur_step, is_finisher, str(_melee_data.style))
	elif wtype == "ranged":
		var save_ammo: bool = (subtype in ["shortbow", "longbow", "crossbow"]) and (randf() < float(am["ammo_save_chance"]))
		# A volley needs one shaft per flight. Scatter from a single gun cartridge shares one refund.
		var shafts := subtype in ["shortbow","longbow","crossbow"]
		var flights := Moves.rounds_per_attack(wdef,move)
		var rounds := mini(flights,GameState.loaded_rounds()) if shafts else 1
		var found := 0 if save_ammo else GameState.take_magazine_rounds(GameState.primary_mag,rounds)
		var aid: String = str(GameState.primary_mag.get("ammo_id", "ammo_lead"))
		var shot := {} if save_ammo else {"ammo":aid,"spent":true,"found":found > 0}
		var adef: Dictionary = ItemDB.get_item(aid)
		pen += gear.ammo_penetration_bonus(adef)
		dmg = int(round(float(dmg) * float(adef.get("dmg_mult", 1.0))))
		if subtype == "longbow" and _charge_hold_t < WeaponBehaviors.charge_threshold("longbow"):
			dmg = maxi(5, int(round(float(dmg) * 0.72)))
		var parry_homing := counter_crit
		if consume_reload_bonus():
			dmg = int(round(float(dmg) * 1.30))
			pen += 1
		armor_dmg *= float(adef.get("armor_dmg_mult", 1.0))
		crit = 1.0 if guaranteed_crit else minf(0.85, crit + float(am["ranged_crit_bonus"]))

		_action_cd = float(wdef.get("cooldown", 0.35))
		var recoil_x := aim_dir.x
		var launch := begin_ranged_shot(target_pos)
		var origin := launch.origin
		aim_dir = launch.x
		var pellets: int = maxi(1, int(wdef.get("pellets", 1)))
		var is_cannon := subtype == "handcannon"
		var is_gun: bool = (subtype == "matchlock")
		# 空中 / 钩爪 / 脱钩惯性远程联动（悬停速射 / 缓降狙击 / 短筒炮反冲跳与缓冲炮 / 飞索脱身射 / 挂墙狙击）
		var air_syn: Dictionary = WeaponBehaviors.apply_aerial_ranged_synergy(self, subtype, aim_dir, is_cannon)
		dmg = int(round(float(dmg) * float(air_syn["dmg_mult"])))
		crit = minf(1.0, crit + float(air_syn["crit_bonus"]))
		pen += int(air_syn["pen_bonus"])
		var syn_vel_add: Vector2 = air_syn["vel_add"]
		if str(air_syn["tag"]) != "":
			CombatReadout.pop(self, &"combo")
		AudioManager.play_sfx("sfx_shotgun" if is_cannon else WeaponBehaviors.shot_sound(subtype), -4.0, 0.08)
		if is_cannon or is_gun:
			var flash_spread := 0.38 if is_cannon and pellets > 1 else 0.14
			WeaponVfx.spawn_muzzle_cone(get_parent(), origin, aim_dir, 46.0 if is_cannon else 34.0, flash_spread, subtype, rig)
			if air_syn.get("braked_fall", false):
				WeaponVfx.play_motion(get_parent(), origin, aim_dir, WeaponVfx.Art.CUSHION, 62.0, 0.18)
			AtmosphereEngine.flash(get_parent(), origin, Color(1.0, 0.68, 0.28, 0.58), 96.0 if is_cannon else 74.0, 0.12)
			eject_spent_case(is_cannon)
			# Snappy firearm recoil pushback!
			apply_weapon_recoil(recoil_x * (115.0 if is_cannon else 68.0))
			Fx.camera_punch_zoom(get_tree(), 1.036 if is_cannon else 1.024, 0.08)
		elif subtype in ["shortbow", "longbow", "crossbow"]:
			WeaponVfx.spawn_muzzle_cone(get_parent(), origin, aim_dir, 28.0, 0.0, subtype, rig)
		var r_feel: Dictionary = CombatFeedback.get_feel(subtype)
		Fx.directional_shake(get_tree(), -aim_dir, 3.8 if (is_cannon or is_gun) else 1.5, 0.10)
		var pcol := Color(str(wdef.get("proj_color", "#fae078")))
		var pspd: float = float(wdef.get("proj_speed", 460.0)) * (1.0 + float(am["proj_speed_bonus"]))
		var def_bal: Dictionary = Projectile.default_ballistics(subtype, pellets, float(wdef.get("blast_radius", 0.0)) > 0.0)
		var p_grav: float = float(wdef.get("gravity_scale", def_bal["gravity_scale"]))
		var p_drag: float = float(wdef.get("air_drag", def_bal["air_drag"]))
		var p_lift: float = float(wdef.get("aim_lift", def_bal["aim_lift"]))
		# 未蓄满的长弓松手快射：弦力不足，初速降低且下坠明显加重！
		if subtype == "longbow" and _charge_hold_t < WeaponBehaviors.charge_threshold("longbow"):
			var draw_r: float = clampf(_charge_hold_t / maxf(0.1, WeaponBehaviors.charge_threshold("longbow")), 0.0, 1.0)
			pspd *= lerpf(0.68, 1.0, draw_r)
			p_grav = lerpf(0.58, p_grav, draw_r)
			p_drag = lerpf(0.55, p_drag, draw_r)
		var base_blast: float = float(wdef.get("blast_radius", 0.0))
		if bool(am["gun_explosive_rounds"]) and (is_gun or subtype == "handcannon"):
			base_blast = maxf(base_blast, 34.0)
		var p_blast: float = base_blast * (1.0 + float(am["blast_bonus"]))
		var p_pierce: int = int(wdef.get("pierce", 0)) + int(am["pierce_bonus"])
		if move == Moves.UP:
			if subtype in ["crossbow","longbow"]: p_pierce += 1
			elif subtype == "matchlock": pen += 1
			elif subtype == "handcannon": kb *= 1.4
		if move == Moves.CHORD:
			match subtype:
				"shortbow":
					dmg = roundi(dmg * (0.75 if pellets == 1 else 1.20))
				"longbow":
					p_pierce += 2
					pspd *= 1.35
					dmg = roundi(dmg*1.5)
				"crossbow","matchlock":
					pen += 2
					armor_dmg *= 1.65
				"handcannon":
					kb *= 1.85
					begin_step(-aim_dir.x,25.0)
		if shafts: pellets = rounds
		else: armor_dmg /= float(pellets)
		var p_bounce: int = int(wdef.get("bounces", 0)) + int(am["bounce_bonus"])
		var p_bdmg: float = float(am["bounce_dmg_bonus"])
		var zero_lift: float = -p_lift * absf(aim_dir.x) * signf(aim_dir.x)
		for i in range(pellets):
			var spread: float = randf_range(-0.14, 0.14) if pellets > 1 else randf_range(-0.018, 0.018)
			if move == Moves.CHORD and subtype == "shortbow":
				spread = (float(i) - (pellets - 1) * 0.5) * 0.18
			var pdir: Vector2 = aim_dir.rotated(zero_lift + spread)
			var pr := Projectile.spawn(get_parent(), tile_world, origin, pdir * pspd + syn_vel_add, dmg, kb / float(pellets), pcol, true,
				p_bounce, p_pierce, false, pen, armor_dmg, crit, p_grav, p_blast, crit_mult, p_bdmg)
			pr.spent_round = {"ammo":aid,"spent":true,"found":i<found} if shafts and not save_ammo else shot
			pr.air_drag = p_drag
			pr.flight = Projectile.weapon_flight(subtype)
			if i == 0 or shafts: pr.strike = WeaponVfx.strike_for(subtype)
			pr.poise_dmg = float(r_feel["poise_dmg"]) * float(wdef.get("poise_mult",1.0)) / float(maxi(pellets,flights))
			pr.hitstop_dur = float(r_feel["hitstop"])
			pr.shake_base = float(r_feel["shake"])
			pr.applies_mark = (subtype == "shortbow")
			pr.applies_powder = (is_gun or subtype == "handcannon")
			pr.point_blank_falloff = Moves.uses_scatter(wdef)
			if parry_homing:
				pr.is_homing = true
			pr.shooter = self
		emit_weapon_noise(wdef)
		GameState.state_changed.emit()


func _cancel_melee_swing() -> void:
	_melee_phase = MeleePhase.NONE
	_melee_phase_t = 0.0
	_action_cd = 0.0
	_melee_hit_ids = {}
	if rig != null:
		rig.cancel_swing()


func _update_melee_timeline(delta: float) -> void:
	if _melee_phase == MeleePhase.NONE:
		return
	_melee_phase_t -= delta
	if _melee_phase == MeleePhase.WINDUP:
		if _melee_phase_t <= 0.0:
			_enter_melee_active()
	elif _melee_phase == MeleePhase.ACTIVE:
		_poll_melee_hits()
		if _melee_phase_t <= 0.0:
			_melee_phase = MeleePhase.RECOVERY
			_melee_phase_t = float(_melee_data.get("recovery", 0.12))
	elif _melee_phase == MeleePhase.RECOVERY:
		if _melee_phase_t <= 0.0:
			_melee_phase = MeleePhase.NONE


func _enter_melee_active() -> void:
	_melee_phase = MeleePhase.ACTIVE
	_melee_phase_t = float(_melee_data.get("active", 0.08))
	var aim_dir: Vector2 = _melee_data.get("aim_dir", Vector2(facing, 0))
	var reach: float = float(_melee_data.get("reach", 42.0))
	var subtype: String = str(_melee_data.get("subtype", "sword"))
	var step_idx: int = int(_melee_data.get("combo_step", 0))
	var is_finisher: bool = bool(_melee_data.get("is_finisher", false))
	var tier_v: int = int(_melee_data.get("rarity", 1))
	var style_v: String = str(_melee_data.get("style", ""))
	var strike: WeaponVfx.Strike = _melee_data.get("strike", WeaponVfx.Strike.PLAIN)
	var lunge: float = float(_melee_data.get("lunge", 80.0))
	if not grapple_active and roll_timer <= 0.0 and is_finisher and lunge >= 90.0:
		WeaponVfx.spawn_afterimage(rig)
	if rig != null:
		rig.trigger_swing(step_idx, is_finisher, style_v, true)
		rig.sync_melee_pose(_melee_phase, _melee_phase_t, _melee_data)
		rig.update_rig(0, rig.anim_state, _melee_data.pose_side, aim_dir.angle(), false, false)
	# 出刀带身突进：地面明显前踏，空中轻微推进，赋予挥砍真实重量
	if not grapple_active and roll_timer <= 0.0:
		var lunge_mult: float = 1.0 if is_on_floor() else 0.42
		velocity.x += signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(facing)) * lunge * lunge_mult
	var pivot: Vector2 = global_position + Vector2(0, -19)
	if _melee_data.get("momentum", false):
		WeaponVfx.play_motion(get_parent(), pivot, _slingshot_vel.normalized(), WeaponVfx.Art.SLIPSTREAM, 58.0, 0.14)
	if subtype == "flail":
		_flail_sweep_radius = reach - 7.0 if is_finisher else 0.0
		_flail_fx_timer = 0.24
		_flail_fx_target = pivot + aim_dir * reach
	# One trail describes the damaging stroke. Ground chips stay where the hammer landed.
	var trail: WeaponVfx
	if _melee_data.get("move","") == Moves.CHORD and subtype in ["sword","blade","flail","mace"]:
		trail = WeaponVfx.spawn_spin_ring(get_parent(),pivot,reach,subtype)
	elif style_v == "rise_cut":
		trail = WeaponVfx.play_motion(get_parent(), pivot, aim_dir, WeaponVfx.Art.RISE_CUT, reach, 0.15)
		if trail != null: trail.flip_v = _melee_data.pose_side < 0
	elif style_v == "air_stab":
		trail = WeaponVfx.play_motion(get_parent(), pivot, aim_dir, WeaponVfx.Art.AIR_STAB, reach, 0.12)
	elif style_v == "landing_draw":
		trail = WeaponVfx.spawn_iaido_line(get_parent(), pivot, pivot + aim_dir * reach, "blade")
	elif style_v == "pogo":
		trail = WeaponVfx.spawn_thrust(get_parent(), pivot, Vector2.DOWN, reach, subtype)
	elif is_finisher and strike >= WeaponVfx.Strike.EDGE and strike <= WeaponVfx.Strike.GUARD:
		trail = WeaponVfx.finishing_stroke(get_parent(), pivot, aim_dir, strike, reach)
	elif style_v == "rush_thrust" or subtype == "spear" or (subtype == "dagger" and step_idx % 2 == 0):
		trail = WeaponVfx.spawn_thrust(get_parent(), pivot, aim_dir, reach, subtype, step_idx, is_finisher, tier_v)
	elif subtype == "shield":
		trail = WeaponVfx.spawn_slam_shock(get_parent(), pivot + aim_dir * 10.0, reach, subtype, aim_dir)
	else:
		trail = WeaponVfx.spawn_slash(get_parent(), pivot, aim_dir, reach, subtype, step_idx, is_finisher, tier_v)
	if trail != null:
		trail.bind_swing(self)
	if subtype in ["axe", "mace"] and is_finisher and is_on_floor():
		var ground_contact := global_position + Vector2(int(_melee_data.pose_side) * minf(36.0, reach * 0.65), 0)
		WeaponVfx.spawn_slam_shock(get_parent(), ground_contact, reach * 0.75, subtype)
	var sfx_nm: String = str(_melee_data.get("swing_sfx", "sfx_slash"))
	var step_pitch := 1.08 if step_idx == 0 else (0.98 if step_idx == 1 else 0.88)
	AudioManager.play_sfx(sfx_nm, -4.0 if is_finisher else -5.5, 0.07, 0, step_pitch, true)
	if bool(_melee_data.get("beam", false)):
		var bcol := Color(str(_melee_data.get("proj_color", "#e85d68")))
		var b_orig := pivot
		if rig != null:
			b_orig = _unobstructed_muzzle(rig.get_muzzle_global_pos())
		var bpr := Projectile.spawn(get_parent(), tile_world, b_orig, aim_dir * float(_melee_data.get("proj_speed", 330.0)),
			int(round(float(_melee_data.get("dmg", 20)) * 0.80)), float(_melee_data.get("kb", 140.0)) * 0.75,
			bcol, true, 0, 2, true, int(_melee_data.get("pen", 1)), float(_melee_data.get("armor_dmg", 10.0)) * 0.8,
			float(_melee_data.get("crit", 0.12)), 0.0, 0.0, float(_melee_data.get("crit_mult", 1.5)))
		bpr.poise_dmg = float(_melee_data.get("poise_dmg", 20.0)) * 0.55
		bpr.strike = _melee_data.get("strike", WeaponVfx.Strike.PLAIN)
		# An arc extends this swing. The same target only takes one contact.
		bpr._hit_uids = _melee_hit_ids
		bpr.gear = _melee_data.gear
		bpr.shooter = self
	if tile_world != null:
		tile_world.noise_emitted.emit(global_position, 52.0 * float(_melee_data.get("noise_mult", 1.0)))
	_poll_melee_hits()


func _poll_melee_hits() -> void:
	var reach: float = float(_melee_data.get("reach", 42.0))
	var min_dot: float = float(_melee_data.get("min_dot", 0.10))
	var aim_dir: Vector2 = _melee_data.get("aim_dir", Vector2(facing, 0))
	var center: Vector2 = global_position + Vector2(0, -19)

	for st in get_tree().get_nodes_in_group("shootable_prop"):
		if not is_instance_valid(st): continue
		var sid: int = st.get_instance_id()
		if _melee_hit_ids.has(sid): continue
		var s2d := st as Node2D
		var prop_center := (st as ShootableProp).hit_position() if st is ShootableProp else s2d.global_position
		if (prop_center - center).length() <= reach + 14.0 and EnemyAttackPattern.clear_segment(tile_world,center,prop_center):
			_melee_hit_ids[sid] = true
			if st.has_method("on_shot_hit"):
				st.call("on_shot_hit")

	var newly_hit: Array[Node] = []
	var contact := center
	var best_stop: float = float(_melee_data.get("hitstop", 0.045))
	var any_kill: bool = false
	var any_exec: bool = false
	var any_block: bool = false

	for e in get_tree().get_nodes_in_group("enemy"):
		var eid: int = e.get_instance_id()
		if _melee_hit_ids.has(eid): continue
		var e2d := e as Node2D
		var to_e: Vector2 = (e2d as CaveEnemy).melee_target(center) - center
		var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0
		if e is CaveEnemy and e.duelist != null and e.duelist.is_active_duelist():
			hit_r = maxf(hit_r, 34.0)
		var dist_e: float = to_e.length()
		if dist_e <= reach + hit_r and (dist_e < 18.0 or to_e.normalized().dot(aim_dir) > min_dot):
			if not can_reach_enemy(e): continue
			if e is CaveEnemy and e.duelist != null and e.duelist.is_active_duelist():
				var heavy_hit: bool = bool(_melee_data.get("is_finisher", false)) or str(_melee_data.get("style", "")) in ["kick", "slam", "iaido", "thrust"] or str(_melee_data.get("subtype", "")) in ["axe", "mace"]
				var from_behind: bool = bool(e.is_hit_from_behind(global_position.x))
				var intercept: String = e.duelist.intercept_player_melee(self, heavy_hit, from_behind, float(_melee_data.get("poise_dmg", 20.0)))
				if intercept == "clash":
					_melee_hit_ids[eid] = true
					on_blade_clash(e)
					return
				elif intercept == "deflect":
					_melee_hit_ids[eid] = true
					on_boss_deflected(e)
					return
			_melee_hit_ids[eid] = true
			var sub_m: String = str(_melee_data.get("subtype", "sword"))
			var is_c: bool = randf() < float(_melee_data.get("crit", 0.12))
			var mult_extra: float = 1.0
			var poise_extra: float = 1.0
			# Pinned targets already receive the backstab multiplier in take_combat_hit.
			if sub_m == "dagger" and e.has_method("is_hit_from_behind") and bool(e.call("is_hit_from_behind", global_position.x)):
				is_c = true
				if e.pinned_t <= 0: mult_extra *= 1.55
			var native_bleed := bool(_melee_data.get("inflict_bleed",false))
			var bleed := int(_melee_data.get("extra_bleed",0)) + int(native_bleed)
			if _melee_data.get("is_finisher",false) and (sub_m == "blade" or (sub_m == "dagger" and not native_bleed)):
				bleed += 1
			if bleed > 0 and e.has_method("add_bleed_stacks"):
				e.call("add_bleed_stacks",bleed)
				if e.hp <= 0: continue
			# 3. 战斧斩杀：对低血量(<35%)或破绽目标额外 ×1.38 伤害
			if sub_m == "axe" and (float(e.get("hp")) < float(e.get("max_hp")) * 0.35 or float(e.get("vulnerable_t")) > 0.0):
				mult_extra *= 1.38
			# 4. 长枪枪尖甜区：外圈 40% 距离命中增伤 +20%、削韧 +25%
			if sub_m == "spear" and dist_e >= reach * 0.58:
				mult_extra *= 1.20
				poise_extra *= 1.25
			# 5. 盾击小眩晕
			if sub_m == "shield" and int(e.get("mob_weight")) == 0 and e.has_method("apply_stun"):
				e.call("apply_stun", 0.55)
			var fd: int = int(round(float(_melee_data.get("dmg", 18)) * mult_extra * (float(_melee_data.get("crit_mult", 1.5)) if is_c else 1.0)))
			if bool(_melee_data.get("is_pogo", false)) and sub_m == "dagger" and not is_c:
				is_c = true
				fd = int(round(float(fd) * float(_melee_data.get("crit_mult", 1.5))))
			var kb_vec: Vector2 = (aim_dir + Vector2(0, -0.55 if bool(_melee_data.get("up_launch", false)) else -0.24)).normalized() * float(_melee_data.get("kb", 140.0))
			if e.has_method("take_combat_hit"):
				var hres: Dictionary = e.call("take_combat_hit", fd, float(_melee_data.get("armor_dmg", 10.0)),
					int(_melee_data.get("pen", 1)), kb_vec, is_c, true,
					float(_melee_data.get("poise_dmg", 22.0)) * poise_extra, true, float(_melee_data.get("shake", 3.0)), _melee_data.gear, {}, _melee_data.get("strike", WeaponVfx.Strike.PLAIN), center)
				if hres.get("outcome") == "dead": continue
				if bool(_melee_data.get("up_launch", false)) and e.has_method("apply_launch_airborne"):
					e.call("apply_launch_airborne", 0.52, -205.0)
				if e.kind=="mini_crimson_duke" and is_instance_valid(e.arena_form) and e.arena_form.opening_left()>0 and _melee_data.get("is_finisher",false):
					best_stop = maxf(best_stop,0.123)
				if newly_hit.is_empty(): contact = center + to_e
				newly_hit.append(e)
				notify_landed_hit("melee")
				if bool(hres.get("executed", false)):
					any_exec = true
					best_stop = maxf(best_stop, 0.115)
					GameState.stamina = minf(GameState.get_max_stamina(), GameState.stamina + 6.0)
					# 处决微突进贴身切入感 + 残影与一闪刀痕
					WeaponVfx.spawn_afterimage(rig, Color(0.98, 0.88, 0.47, 0.65))
					WeaponVfx.spawn_iaido_line(get_parent(), center, e2d.global_position + Vector2(0, -16), sub_m)
					global_position.x = lerpf(global_position.x, e2d.global_position.x - signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(facing)) * 18.0, 0.45)
				if bool(hres.get("killed", false)):
					any_kill = true
					best_stop += 0.032
				elif is_c:
					best_stop += 0.022
				if str(hres.get("outcome", "")) == "block":
					any_block = true
			elif e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", fd, float(_melee_data.get("armor_dmg", 10.0)), int(_melee_data.get("pen", 1)), kb_vec, is_c, true)
				newly_hit.append(e)

	# 弹刀微后退反馈：打在高级重甲上被格挡时，武器反弹推回半步
	if any_block and not any_exec:
		velocity.x -= signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(facing)) * 58.0

	# 空中下劈弹起（敏捷系武器差异化：匕首弹得更高+刷新侧闪，太刀落地衔接落刃居合）
	if not newly_hit.is_empty() and bool(_melee_data.get("is_pogo", false)):
		var sub_p: String = str(_melee_data.get("subtype", "sword"))
		velocity.y = -285.0 if sub_p == "dagger" else -248.0
		_peak_fall_speed = 0.0
		_air_jumps_left = maxi(_air_jumps_left, 1)
		if sub_p == "dagger":
			_alt_skill_cd = 0.0
		elif sub_p == "blade":
			_post_pogo_iaido_t = 0.65
		WeaponVfx.play_motion(get_parent(), global_position, Vector2.DOWN, WeaponVfx.Art.HOOK_CONTACT, 55.0, 0.12)

	# 单挥单顿帧铁律：一刀砍中多只怪只触发一次局部顿帧，绝不叠加发黏
	if not newly_hit.is_empty() and not _melee_hitstop_fired:
		_melee_hitstop_fired = true
		AudioManager.land_melee_swing()
		# One reflected glint per swing, even on a multi-hit. No extra screen flash.
		if tile_world != null and tile_world.sight != null and not AudioManager.reduce_flash:
			var heavy := any_kill or bool(_melee_data.get("is_finisher",false))
			tile_world.add_dynamic_light(contact,Color(1.12,.78,.38) if heavy else Color(.56,.73,.92),.15 if heavy else .09)
		CombatFeedback.apply_local_hitstop(self, newly_hit, minf(0.14, best_stop), any_kill)


func _spin_radius() -> float:
	# The chain unfurls on the first two beats. Power still builds over the full hold.
	return lerpf(56.0,68.0,smoothstep(0.18,0.52,_charge_hold_t))


func _spin_progress() -> float:
	return clampf((_charge_hold_t-0.18)/1.62,0.0,1.0)


func _update_flail_whirlwind(delta: float, wdef: Dictionary) -> void:
	var progress := _spin_progress()
	var spin_mult := 1.0 + 0.68*progress
	_flail_spin_angle += delta * (12.0 + 12.0*progress) * float(facing)
	_flail_spin_tick -= delta
	if _flail_spin_tick > 0.0:
		return
	if not spend_stamina(4.0):
		_reset_combat_input()
		_wait_release = true
		return
	_flail_spin_tick = maxf(0.14, 0.24 / spin_mult)
	var spin_r: float = _spin_radius()
	var center: Vector2 = global_position + Vector2(0, -18)
	AudioManager.play_sfx("sfx_chain_swing", -8.5, 0.10)
	var base_d := roundi(float(wdef.damage) * attack_factor("flail",GameState.get_accessory_modifiers()) * 0.62 * spin_mult)
	for e in get_tree().get_nodes_in_group("enemy"):
		var e2d := e as Node2D
		var dv: Vector2 = (e2d as CaveEnemy).melee_target(center, 14.0) - center
		if dv.length() <= spin_r + 14.0:
			if not can_reach_enemy(e): continue
			if e.has_method("take_combat_hit"):
				e.call("take_combat_hit", base_d, float(wdef.get("armor_dmg", 14.0)) * 0.7,
					int(wdef.get("pen_level", 2)), dv.normalized() * 165.0 + Vector2(0, -120.0), false, true, 18.0 * spin_mult, true, 2.4, null, {}, WeaponVfx.Strike.LINK,center)
			if spin_mult >= 1.35 and e.has_method("apply_launch_airborne"):
				e.call("apply_launch_airborne", 0.55, -195.0)
			notify_landed_hit("melee")


func _swing_pickaxe(target_pos: Vector2) -> void:
	var pdef: Dictionary = ItemDB.get_item(GameState.equipped_pickaxe)
	var spd_mult: float = GameState.get_mine_speed_mult()
	_action_cd = GameState.pick_interval(spd_mult)
	if rig != null: rig.trigger_swing()
	var origin: Vector2 = global_position + Vector2(0, -18)
	var aim_dir: Vector2 = (target_pos - origin).normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and (e as Node2D).global_position.distance_to(origin) <= 30.0:
			if not can_reach_enemy(e): continue
			if e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", 8 + GameState.get_pickaxe_power() * 3, 6.0, GameState.get_pickaxe_power(), aim_dir * 110.0, false, true)
	if tile_world == null or not tile_world.destructible:
		return
	if target_pos.distance_to(origin) > MINE_REACH_PX + GameState.get_reach_bonus():
		return
	var tc: Vector2i = tile_world.world_to_tile(target_pos)
	var tile_id := tile_world.get_tile(tc.x, tc.y)
	if tile_id == TileWorld.T_EMPTY:
		return
	var noise_mult: float = 0.55 if GameState.has_raid_modifier("quiet_abyss") else 1.0
	var res: Dictionary = tile_world.damage_tile(tc.x, tc.y, 18.0 * spd_mult, GameState.get_pickaxe_power(), float(pdef.get("noise", 64.0)) * noise_mult)
	if bool(res.get("blocked_by_power", false)):
		AudioManager.play_sfx("sfx_dig_denied", -7.0, 0.045, 120)
		PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, tile_world.tile_to_world_center(tc.x, tc.y), -aim_dir, 6)
		Fx.float_text(get_parent(), tile_world.tile_to_world_center(tc.x, tc.y), "需镐力 %d 或炸药" % int(res.get("req_power", 2)), Color("#e85d68"))
	elif bool(res.get("hit", false)):
		_play_dig_sound(tile_id, res)


func _play_dig_sound(tile_id: int, result: Dictionary) -> void:
	var soft := tile_id in [TileWorld.T_GRASS, TileWorld.T_DIRT, TileWorld.T_FUNGAL_ROCK]
	var ore := tile_id in [TileWorld.T_ORE_COPPER, TileWorld.T_ORE_IRON, TileWorld.T_ORE_MITHRIL, TileWorld.T_ORE_GOLD, TileWorld.T_ORE_BLOODSTONE]
	if result.broken:
		AudioManager.play_sfx("sfx_dig_soil" if soft else "sfx_mine_break", -5.5, .055, 55, .81 if soft else 1.0)
		if ore: AudioManager.play_sfx("sfx_dig_scatter", -9.5, .055, 110)
		return
	var cue := "sfx_mine_ore" if ore else "sfx_mine_rock"
	if soft: cue = "sfx_dig_soil"
	elif tile_id in [TileWorld.T_ABYSS_OBSIDIAN, TileWorld.T_ORE_MITHRIL, TileWorld.T_ORE_BLOODSTONE]:
		cue = "sfx_dig_crystal"
	# The pitch follows this block's damage, resetting when the player changes targets.
	var crack := clampf(float(result.get("ratio", 0.0)), 0.0, 1.0)
	AudioManager.play_sfx(cue, -7.0, .035, 55, .93 + .16 * crack)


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
	AudioManager.play_sfx("sfx_place_torch" if tile_id == TileWorld.T_TORCH else "sfx_place_wood", -5.0, 0.12)
	return true


func try_throw_bomb(target_pos: Vector2) -> bool:
	if tile_world == null or not tile_world.destructible or _action_cd > 0.0:
		return false
	if GameState.count_carried_item("item_bomb") <= 0:
		CombatReadout.pop(self, &"empty")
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
	var d := ItemDB.get_item(pot_id)
	if d.is_empty() or roll_timer > 0 or _plunge_active: return false
	var cure: String = d.get("cures","")
	var needed := (cure in ["bleed","all"] and GameState.bleeding_time > 0) \
		or (cure in ["poison","all"] and GameState.poison_time > 0) \
		or (cure in ["fracture","all"] and GameState.fracture_time > 0)
	if not needed and float(d.get("buff_feather",0)) <= 0:
		if _medicine_amount(d) <= 0 or GameState.hp >= GameState.get_max_hp(): return false
	return start_med_channel(pot_id)


func heal(amount: int, quiet: bool = false) -> void:
	var old_hp: int = GameState.hp
	GameState.hp = mini(GameState.get_max_hp(), GameState.hp + maxi(1, amount))
	var gained: int = GameState.hp - old_hp
	if gained > 0 and not quiet:
		Fx.play_vfx(get_parent(), "heal", global_position + Vector2(0, -16), 0.35)
		CombatReadout.pop(self, &"heal", gained, CombatMarks.MINT)


func release_moon_echo(gear: ItemInstance, shot: Dictionary, origin: Vector2, direction: Vector2, damage: int) -> void:
	if gear.magazine_capacity() > 0:
		if not shot.get("spent",false): return
		CombatReadout.trigger_trait(self,gear,"moon")
		shot.spent = false
		for slot in ["primary","secondary"]:
			if GameState.equip_slots[slot] != gear: continue
			var mag := GameState.primary_mag if slot == "primary" else GameState.secondary_mag
			if mag.ammo_id == shot.ammo and mag.count < gear.magazine_capacity():
				mag.count += 1
				if shot.get("found",false): mag.raid_count = int(mag.get("raid_count",0)) + 1
				GameState.state_changed.emit()
				return
		# A changed or full magazine returns the cartridge to carried storage when possible.
		var found := bool(shot.get("found",false))
		if GameState.rig_inv.add_item_auto(shot.ammo,1,false,true,found) > 0 and GameState.backpack.add_item_auto(shot.ammo,1,false,true,found) > 0:
			WorldDrop.spawn(get_parent(),tile_world,global_position,shot.ammo,1,null,found)
		return
	CombatReadout.trigger_trait(self,gear,"moon")
	var wave := Projectile.spawn(get_parent(),tile_world,origin + Vector2(0,-14),direction * 310,
		maxi(3,roundi(damage * 0.45)),85,Color("#caddfb"),true,0,1,true,2,5,0)
	wave.life = 0.45


func on_dealt_damage_to_enemy(dmg: int, source_id: String = GameState.equipped_weapon) -> void:
	if raid_resolved or dmg<=0 or GameState.hp<=0: return
	var steal: int = GameState.get_lifesteal_amount(dmg,source_id)
	if steal > 0 and GameState.hp < GameState.get_max_hp():
		var old_hp: int = GameState.hp
		GameState.hp = mini(GameState.get_max_hp(), GameState.hp + steal)
		if GameState.hp > old_hp:
			CombatReadout.pop(self, &"heal", GameState.hp - old_hp, CombatMarks.MINT)
			if GameState.armor_trait()=="blood": ARMOR_FX.flash(self,"blood")


func _apply_liquid(delta: float, swim: bool, dive: bool) -> void:
	_heat_wait = maxf(0,_heat_wait-delta)
	if tile_world==null or tile_world.liquids==null:
		_immersion = 0
		return
	var fluid := tile_world.liquids
	var depth: int = fluid.contact(global_position,32.)
	if depth!=0 and signi(depth)!=signi(_immersion):
		fluid.event(tile_world.world_to_tile(global_position-Vector2.DOWN),"splash" if depth>0 else "magma",1.)
	_immersion = depth
	if depth==0: return
	if depth<0 and _heat_wait<=0 and not _rescue_protected() and GameState.hp>0:
		# Environmental heat must not trigger parry, thorns or cancel escape.
		_heat_wait = .72
		var damage := 5+3*absi(depth)
		GameState.hp = maxi(0,GameState.hp-damage)
		damage_received.emit(damage,"熔岩灼伤")
		CombatReadout.injury(self,damage,&"burn",Vector2.DOWN)
		fluid.event(tile_world.world_to_tile(global_position-Vector2.DOWN),"steam",.8)
		if GameState.hp<=0:
			_resolve_lethal_damage("熔岩灼伤",_ward_duration(),bool(GameState.get_accessory_modifiers().revive_totem))
			return
	if grapple_active or _on_rope or roll_timer>0 or _plunge_active: return
	var drag := 3.0+absi(depth)*2.5 if depth>0 else 9.
	velocity.x *= exp(-drag*delta)
	if absi(depth)>=2:
		cushion_fall()
		velocity.y = minf(velocity.y,90. if dive else 32.)
		if swim and not dive: velocity.y = minf(velocity.y,-205.)
		elif depth==3 and not dive: velocity.y = minf(velocity.y,-32.)


func cushion_fall() -> void:
	if not is_on_floor():
		_cushioned_fall = true
		_buffered_peak = maxf(_buffered_peak,maxf(_peak_fall_speed,velocity.y))
	_peak_fall_speed = 0.0


func _resolve_landing(modifiers: Dictionary) -> void:
	var speed := _peak_fall_speed
	var buffered := _cushioned_fall
	var descent := maxf(speed,_buffered_peak)
	_buffered_peak = 0.0
	_peak_fall_speed = 0.0
	_cushioned_fall = false
	if speed >= 195.0:
		AudioManager.play_sfx("sfx_land_heavy" if speed > 320.0 else "sfx_land_light", -4.5 if speed > 320.0 else -7.5, 0.10)
		PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position, Vector2.UP, 8 if speed > 320.0 else 5)
	if tile_world == null or not tile_world.destructible: return
	if buffered and descent > SAFE_FALL_SPEED:
		CombatReadout.pop(self,&"landing",0,CombatMarks.MINT)
		return
	if speed <= SAFE_FALL_SPEED or GameState.feather_buff_time > 0.0 or modifiers.no_fall_dmg: return
	_landing_stagger = 0.4
	_jump_buf_timer = 0.0
	_attack_buf_t = 0.0
	roll_timer = 0.0
	velocity.x = 0.0
	var damage := 4 + roundi((speed - SAFE_FALL_SPEED) * 0.14)
	take_ballistic_damage(damage, 0.0, 6, Vector2.ZERO, "高处坠落", null, Impact.FALL)
	if speed >= HARD_FALL_SPEED and GameState.hp > 0 and GameState.hp <= GameState.get_max_hp() * 0.2 and not modifiers.immune_fracture:
		_apply_fracture()


func _apply_fracture() -> void:
	GameState.fracture_time = maxf(GameState.fracture_time, 24.0)


func take_damage(raw_dmg: int, knock_vec: Vector2, cause: String = "深渊怪物") -> void:
	take_ballistic_damage(raw_dmg, float(raw_dmg) * 0.45, 2, knock_vec, cause)


func take_ballistic_damage(raw_dmg: int, armor_dmg: float, pen_level: int, knock_vec: Vector2, cause: String = "深渊怪物", attacker: Node = null, impact: Impact = Impact.NORMAL, source_direction: Vector2 = Vector2.ZERO, strike := WeaponVfx.Strike.PLAIN, poison_seconds := 0.0, mob_hit := false, attacker_rank := 0) -> bool:
	if raid_resolved or (impact != Impact.FALL and _invuln_timer > 0.0) or _rescue_protected() or GameState.hp <= 0:
		return false
	if impact != Impact.FALL and is_parry_active():
		on_parry_success(attacker)
		return false
	var am: Dictionary = GameState.get_accessory_modifiers()
	var prot: Dictionary = GameState.get_armor_protection()
	if attacker is CaveEnemy: attacker_rank = attacker.combat_rank()
	var distribution := GameState.ARMOR_SHARE
	if impact in [Impact.FALL, Impact.GROUND] or source_direction.y > .72:
		distribution = GameState.ARMOR_LOW
	elif impact == Impact.CRUSH or source_direction.y < -.72:
		distribution = GameState.ARMOR_HIGH
	var heavy := GameState.armor_cut()=="heavy"
	var reinforced := heavy and ItemDB.get_item_rarity(GameState.equip_slots.armor.def_id)==6
	var blessed := GameState.armor_trait()=="holy"
	var res := GameState.resolve_armor_hit(prot,float(raw_dmg),armor_dmg,pen_level,attacker_rank,distribution)
	var final_dmg: int = int(res["flesh_dmg"])
	# Equipped Shield active/passive damage reduction (subject to 82% global total DR cap!)
	var shield := GameState.paired_shield()
	var shd_block := 0.0
	if shield != null and active_slot == 0:
		shd_block = float(ItemDB.get_item(shield.def_id).get("block_pct",0.0))
		if shield != GameState.equip_slots.primary and _shield_guard_timer <= 0: shd_block *= 0.5
	if shd_block > 0.0 and _shield_guard_timer > 0.0:
		shd_block = minf(0.82,shd_block + 0.15)
	if _iron_brace_timer > 0.0: shd_block = maxf(shd_block,0.65)
	final_dmg = roundi(final_dmg * (1.0 - shd_block))
	# Global 82% combined damage reduction cap -> minimum 18% of raw_dmg (or 1)
	final_dmg = roundi(final_dmg * (1 - GameState.armor_bonus("padding") * 0.01))
	if reinforced: final_dmg = roundi(final_dmg * .90)
	final_dmg = maxi(1, maxi(final_dmg, int(floor(float(raw_dmg) * 0.18))))
	var ward_time := _ward_duration()
	# Apply the hit before clamping to the reduced maximum if this hit breaks a plate.
	GameState.hp = maxi(0, GameState.hp - final_dmg)
	damage_received.emit(final_dmg, cause)
	var warnings := GameState.apply_armor_losses(res.wear_by_slot)
	if heavy and float(res.wear_by_slot.armor)>0.0:
		ARMOR_FX.flash(self,"heavy")
	if blessed and impact in [Impact.CRUSH,Impact.GROUND] and GameState.hp>0:
		ARMOR_FX.flash(self,"holy")
	var shattered := false
	for warning in warnings:
		var broken := warning.ends_with("破损")
		shattered = shattered or broken
		for key in GameState.ARMOR_LABELS:
			if warning.begins_with(GameState.ARMOR_LABELS[key]):
				ARMOR_FX.flash(self,key,broken)
	if shattered: AudioManager.play_sfx("sfx_plate_fail",-4.5,.025)
	if poison_seconds > 0.0 and GameState.hp > 0:
		GameState.poison_time = maxf(GameState.poison_time, poison_seconds)
	if impact in [Impact.CRUSH, Impact.GROUND] and not am.immune_fracture and GameState.hp > 0:
		_apply_fracture()
	_reset_combat_input()
	if rig != null: rig.trigger_hurt()
	_damage_flash = true
	_invuln_timer = 0.55
	rescue_mark = &""
	release_grapple(false)
	if not GameState.has_knockback_immunity() and _iron_brace_timer <= 0.0:
		velocity = knock_vec * float(am.knock_mult) * (.65 if reinforced else 1.0)
	# Thorns Ring reflection to nearby enemies
	var thorns: float = float(am["thorns_pct"])
	if thorns > 0.0 and impact != Impact.FALL:
		var refl: int = maxi(2, int(round(float(raw_dmg) * thorns)))
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and (e as Node2D).global_position.distance_to(global_position) <= 56.0:
				if not can_reach_enemy(e): continue
				if e.has_method("take_ballistic_hit"):
					e.call("take_ballistic_hit", refl, 4.0, 3, Vector2.ZERO, false, false)
	var incoming := source_direction
	if incoming.is_zero_approx():
		if is_instance_valid(attacker) and attacker is Node2D:
			incoming = global_position.direction_to((attacker as Node2D).global_position)
		elif impact in [Impact.FALL, Impact.CRUSH, Impact.GROUND]:
			incoming = Vector2.DOWN
		else:
			incoming = -knock_vec.normalized()
	var damage_mark: StringName
	var out_str: String = str(res["outcome"])
	if impact == Impact.FALL:
		AudioManager.play_sfx("sfx_player_hurt", -4.5, 0.08)
		Fx.camera_shake(get_tree(), 2.2, 0.12)
		damage_mark = &"fall"
	elif out_str == "block" or shd_block > 0.0:
		AudioManager.play_sfx("sfx_parry", -4.0, 0.1)
		Fx.play_vfx(get_parent(), "hunter-parry", global_position + Vector2(0, -16), 0.40)
		damage_mark = &"block"
	else:
		AudioManager.play_sfx("sfx_player_hurt", -2.5, 0.1)
		if strike == WeaponVfx.Strike.PLAIN:
			Fx.play_vfx(get_parent(), "bleeding", global_position + Vector2(0, -16), 0.40)
		else:
			WeaponVfx.strike_contact(get_parent(), global_position + Vector2(0, -16) + incoming * 5, -incoming, strike)
		Fx.camera_shake(get_tree(), 1.7 if mob_hit or (attacker is CaveEnemy and not attacker.is_boss()) else 4.2, 0.12)
	CombatReadout.injury(self, final_dmg, damage_mark, incoming)
	if GameState.hp <= 0:
		_resolve_lethal_damage(cause, ward_time, bool(am.revive_totem))
	return true


func _rescue_protected() -> bool:
	return _invuln_timer > 0.0 and rescue_mark != &""


func _ward_duration() -> float:
	if GameState.ward_used or GameState.armor_bonus("ward") == 0: return 0.0
	return 1.5 if GameState.armor_bonus("oath") > 0 else 0.8


func _resolve_lethal_damage(cause: String, ward_time: float, has_totem: bool) -> void:
	if ward_time > 0:
		GameState.ward_used = true
		var key := "oath" if ward_time >= 1.5 else "ward"
		for slot in ["helmet","armor","legs"]:
			var protection: ItemInstance = GameState.equip_slots[slot]
			if protection != null and protection.durability > 0 and protection.bonus(key) > 0:
				CombatReadout.trigger_trait(self,protection,key)
				break
		GameState.hp = 1
		rescue_mark = &"ward"
		_invuln_timer = ward_time
		WeaponVfx.play_motion(get_parent(),global_position + Vector2(0,-15),Vector2.UP,WeaponVfx.Art.GUARD,72,0.30)
		for enemy in get_tree().get_nodes_in_group("enemy"):
			if enemy is CaveEnemy and global_position.distance_to(enemy.global_position) <= 88:
				if not can_reach_enemy(enemy): continue
				enemy.apply_stun(0.45)
				enemy.velocity = Vector2(signf(enemy.global_position.x - global_position.x) * 210,-140)
	elif has_totem and not GameState.phoenix_revive_used:
		GameState.phoenix_revive_used = true
		GameState.hp = maxi(25, int(round(float(GameState.get_max_hp()) * 0.50)))
		rescue_mark = &"phoenix"
		_invuln_timer = 3.0
		Fx.play_vfx(get_parent(), "heal", global_position + Vector2(0, -16), 0.6)
		AudioManager.play_sfx("sfx_reveal", -2.0, 0.05)
	else:
		died.emit(cause)
		return
	CombatReadout.pop(self, rescue_mark)
	GameState.state_changed.emit()
