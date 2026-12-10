class_name CombatFeedback
extends RefCounted
## P0 打击感底座核心管理器：
## - 13 类武器轻/中/重时间轴（前摇/判定/后摇）、突进距离、韧性削减、挥砍专属特效与音效
## - 局部实体顿帧（只冻结攻击者与受击怪，不拖慢全局时间，连杀自动衰减防卡顿）
## - 弹道穿甲结果（击穿 / 半穿 / 格挡 / 破甲 / 破绽 / 处决）差异化声画反馈

static var _last_kill_msec: int = 0
static var _kill_chain: int = 0

const WEAPON_FEEL: Dictionary = {
	"dagger": {
		"weight": "light", "windup": 0.032, "active": 0.060, "recovery": 0.085,
		"lunge": 58.0, "poise_dmg": 11.0, "hitstop": 0.028, "shake": 2.1,
		"swing_vfx": "dagger-flurry", "swing_sfx": "sfx_wpn_dagger_swing", "hit_sfx": "sfx_hit_pierce", "swing_pitch": 1.06,
	},
	"blade": {
		"weight": "medium", "windup": 0.058, "active": 0.075, "recovery": 0.125,
		"lunge": 86.0, "poise_dmg": 20.0, "hitstop": 0.044, "shake": 2.9,
		"swing_vfx": "claw-swipe", "swing_sfx": "sfx_wpn_blade_swing", "hit_sfx": "sfx_hit", "swing_pitch": 1.02,
	},
	"sword": {
		"weight": "medium", "windup": 0.065, "active": 0.080, "recovery": 0.135,
		"lunge": 82.0, "poise_dmg": 24.0, "hitstop": 0.048, "shake": 3.0,
		"swing_vfx": "sword-slash", "swing_sfx": "sfx_slash", "hit_sfx": "sfx_hit", "swing_pitch": 0.98,
	},
	"spear": {
		"weight": "medium", "windup": 0.068, "active": 0.078, "recovery": 0.145,
		"lunge": 108.0, "poise_dmg": 25.0, "hitstop": 0.050, "shake": 3.1,
		"swing_vfx": "sword-slash", "swing_sfx": "sfx_spear_thrust", "hit_sfx": "sfx_hit_pierce", "swing_pitch": 0.96,
	},
	"shield": {
		"weight": "medium", "windup": 0.075, "active": 0.085, "recovery": 0.155,
		"lunge": 95.0, "poise_dmg": 34.0, "hitstop": 0.058, "shake": 3.6,
		"swing_vfx": "shield-block", "swing_sfx": "sfx_shield_swing", "hit_sfx": "sfx_hit_blunt", "swing_pitch": 0.88,
	},
	"axe": {
		"weight": "heavy", "windup": 0.125, "active": 0.095, "recovery": 0.210,
		"lunge": 112.0, "poise_dmg": 40.0, "hitstop": 0.074, "shake": 4.4,
		"swing_vfx": "heavy-cleave", "swing_sfx": "sfx_wpn_axe_swing", "hit_sfx": "sfx_heavy_hit", "swing_pitch": 0.98,
	},
	"mace": {
		"weight": "heavy", "windup": 0.130, "active": 0.095, "recovery": 0.215,
		"lunge": 106.0, "poise_dmg": 54.0, "hitstop": 0.080, "shake": 4.8,
		"swing_vfx": "hammer-smash", "swing_sfx": "sfx_wpn_mace_swing", "hit_sfx": "sfx_hit_blunt", "swing_pitch": 0.96,
	},
	"flail": {
		"weight": "heavy", "windup": 0.118, "active": 0.105, "recovery": 0.195,
		"lunge": 76.0, "poise_dmg": 38.0, "hitstop": 0.068, "shake": 4.2,
		"swing_vfx": "hammer-smash", "swing_sfx": "sfx_chain_swing", "hit_sfx": "sfx_hit_blunt", "swing_pitch": 0.94,
	},
	"shortbow": {"weight": "light", "poise_dmg": 9.0, "hitstop": 0.018, "shake": 1.3, "hit_sfx": "sfx_hit_arrow"},
	"longbow": {"weight": "medium", "poise_dmg": 22.0, "hitstop": 0.036, "shake": 2.4, "hit_sfx": "sfx_hit_arrow"},
	"crossbow": {"weight": "medium", "poise_dmg": 16.0, "hitstop": 0.024, "shake": 1.8, "hit_sfx": "sfx_hit_arrow"},
	"matchlock": {"weight": "heavy", "poise_dmg": 38.0, "hitstop": 0.052, "shake": 4.2, "hit_sfx": "sfx_hit"},
	"handcannon": {"weight": "heavy", "poise_dmg": 44.0, "hitstop": 0.058, "shake": 4.8, "hit_sfx": "sfx_heavy_hit"},
	"magic": {"weight": "medium", "poise_dmg": 18.0, "hitstop": 0.028, "shake": 2.0, "hit_sfx": "sfx_hit_magic"},
}


static func get_feel(subtype: String) -> Dictionary:
	return WEAPON_FEEL.get(subtype, WEAPON_FEEL["sword"])


static func apply_local_hitstop(attacker: Node, targets: Array, base_dur: float, is_kill: bool = false) -> void:
	if base_dur <= 0.0:
		return
	var dur: float = base_dur
	if is_kill:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_kill_msec < 950:
			_kill_chain = mini(4, _kill_chain + 1)
		else:
			_kill_chain = 0
		_last_kill_msec = now_ms
		var decay: float = [1.0, 0.75, 0.56, 0.44, 0.38][_kill_chain]
		dur *= decay
	if attacker != null and is_instance_valid(attacker) and attacker.get("_hitstop_t") != null:
		attacker.set("_hitstop_t", maxf(float(attacker.get("_hitstop_t")), dur))
	for t in targets:
		if t != null and is_instance_valid(t) and t.get("_hitstop_t") != null:
			t.set("_hitstop_t", maxf(float(t.get("_hitstop_t")), dur * 1.15))


static func emit_hit_result(parent: Node, tree: SceneTree, hit_pos: Vector2, hit_dir: Vector2,
		outcome: String, final_dmg: int, is_crit: bool, is_execution: bool,
		armor_broken: bool, poise_broken: bool, is_kill: bool, shake_base: float = 2.8, target: Node2D = null, strike := WeaponVfx.Strike.PLAIN, heavy_contact := false) -> void:
	if parent == null:
		return
	var impact := WeaponVfx.Contact.FLESH
	var mark: StringName = &""
	var tint := CombatMarks.PAPER

	_play_impact(outcome, is_crit, is_execution, armor_broken, poise_broken and not is_kill, heavy_contact, target)

	# 1. Execution Strike (最高优先级演出)
	if is_execution:
		impact = WeaponVfx.Contact.EXECUTE
		mark = &"execute"
		tint = CombatMarks.ROSE
		Fx.directional_shake(tree, hit_dir, maxf(5.4, shake_base * 1.45), 0.17)
		Fx.camera_punch_zoom(tree, 1.055, 0.11)
	# 2. Blocked by High-Tier Armor (清脆弹刀火花)
	elif outcome == "block":
		impact = WeaponVfx.Contact.BLOCK
		mark = &"block"
		Fx.directional_shake(tree, -hit_dir, 1.6, 0.08)
	# 3. Partial Penetration (金属闷响 + 碎火花带血)
	elif outcome == "partial":
		impact = WeaponVfx.Contact.PARTIAL
		if is_crit:
			mark = &"crit"
			tint = CombatMarks.GOLD
		Fx.directional_shake(tree, hit_dir, shake_base * (1.15 if is_crit else 0.85), 0.11)
	# 4. Full Penetration or Unarmored Flesh (沉重肉响 + 血雾飞溅)
	else:
		if is_crit:
			impact = WeaponVfx.Contact.CRITICAL
			mark = &"crit"
			tint = CombatMarks.GOLD
		Fx.directional_shake(tree, hit_dir, shake_base * (1.30 if is_crit else 1.0), 0.12)
		if is_crit:
			Fx.camera_punch_zoom(tree, 1.032, 0.08)

	# 5. Secondary Milestone Events: Armor Shatter / Poise Break / Kill Punch
	if armor_broken:
		if not is_execution:
			impact = WeaponVfx.Contact.SHATTER
			mark = &"shatter"
		Fx.camera_punch_zoom(tree, 1.04, 0.09)
	var subject := target if target != null else parent as Node2D
	if subject != null:
		CombatReadout.pop(subject, mark, final_dmg, tint, hit_pos)
	if is_kill:
		Fx.directional_shake(tree, hit_dir, maxf(3.6, shake_base * 1.2), 0.13)
	WeaponVfx.strike_contact(parent, hit_pos, hit_dir, strike, impact)


static func _play_impact(outcome: String, crit: bool, execution: bool, broken: bool, stagger: bool, heavy: bool, target: Node2D = null) -> void:
	if execution:
		AudioManager.play_sfx("sfx_heavy_execute" if heavy else "sfx_execute", -1.5, 0.05)
	elif broken:
		AudioManager.play_sfx("sfx_heavy_shatter" if heavy else "sfx_armor_break", -3, 0.06)
	elif stagger:
		AudioManager.play_sfx("sfx_heavy_stagger" if heavy else "sfx_stagger_break", -3, 0.06)
	elif outcome == "block":
		AudioManager.play_sfx("sfx_armor_block", -5, 0.09)
	elif outcome == "partial":
		AudioManager.play_sfx("sfx_armor_graze", -6, 0.08)
	elif heavy:
		var wdef_h: Dictionary = GameState.active_weapon_data()
		var sub_h: String = "magic" if str(wdef_h.get("wtype", "")) == "magic" else str(wdef_h.get("subtype", "axe"))
		var hsfx: String = str(get_feel(sub_h).get("hit_sfx", "sfx_heavy_hit"))
		AudioManager.play_sfx(hsfx if hsfx in ["sfx_hit_blunt", "sfx_heavy_hit"] else "sfx_heavy_hit", -2.5 if crit else -3.5, 0.06)
	elif crit:
		AudioManager.play_sfx("sfx_hit_crit", -2.5, 0.07)
	else:
		var wdef: Dictionary = GameState.active_weapon_data()
		var sub: String = "magic" if str(wdef.get("wtype", "")) == "magic" else str(wdef.get("subtype", "sword"))
		var hit_cue: String = str(get_feel(sub).get("hit_sfx", "sfx_hit"))
		AudioManager.play_sfx(hit_cue, -4.5, 0.10)
	# 敌人材质受击叠加层（史莱姆湿黏 / 骸骨脆裂 / 岩石厚重 / 重甲金铁）
	if target != null and is_instance_valid(target) and outcome != "block" and not broken:
		var k := str(target.get("kind"))
		if k in ["slime", "spore_bomber", "mini_fungal_colossus"]:
			AudioManager.play_sfx("sfx_mob_slime", -11.5, 0.10, 65, 1.18)
		elif k in ["skeleton", "sniper_skeleton", "cave_spider", "mini_spider_queen"]:
			AudioManager.play_sfx("sfx_bone_cast", -10.5, 0.10, 65, 1.12)
		elif k == "lava_golem":
			AudioManager.play_sfx("sfx_mine_rock", -9.5, 0.08, 65, 0.90)
		elif k in ["abyss_shieldbearer", "boss_warden", "mimic", "mini_crimson_duke"]:
			AudioManager.play_sfx("sfx_armor_graze", -11.5, 0.08, 65, 1.08)
