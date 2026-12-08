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
		"swing_vfx": "dagger-flurry", "swing_sfx": "sfx_slash", "swing_pitch": 1.18,
	},
	"blade": {
		"weight": "medium", "windup": 0.058, "active": 0.075, "recovery": 0.125,
		"lunge": 86.0, "poise_dmg": 20.0, "hitstop": 0.044, "shake": 2.9,
		"swing_vfx": "claw-swipe", "swing_sfx": "sfx_slash", "swing_pitch": 1.04,
	},
	"sword": {
		"weight": "medium", "windup": 0.065, "active": 0.080, "recovery": 0.135,
		"lunge": 82.0, "poise_dmg": 24.0, "hitstop": 0.048, "shake": 3.0,
		"swing_vfx": "sword-slash", "swing_sfx": "sfx_slash", "swing_pitch": 0.98,
	},
	"spear": {
		"weight": "medium", "windup": 0.068, "active": 0.078, "recovery": 0.145,
		"lunge": 108.0, "poise_dmg": 25.0, "hitstop": 0.050, "shake": 3.1,
		"swing_vfx": "sword-slash", "swing_sfx": "sfx_slash", "swing_pitch": 0.92,
	},
	"shield": {
		"weight": "medium", "windup": 0.075, "active": 0.085, "recovery": 0.155,
		"lunge": 95.0, "poise_dmg": 34.0, "hitstop": 0.058, "shake": 3.6,
		"swing_vfx": "shield-block", "swing_sfx": "sfx_parry", "swing_pitch": 0.85,
	},
	"axe": {
		"weight": "heavy", "windup": 0.125, "active": 0.095, "recovery": 0.210,
		"lunge": 112.0, "poise_dmg": 40.0, "hitstop": 0.074, "shake": 4.4,
		"swing_vfx": "heavy-cleave", "swing_sfx": "sfx_heavy_swing", "swing_pitch": 0.94,
	},
	"mace": {
		"weight": "heavy", "windup": 0.130, "active": 0.095, "recovery": 0.215,
		"lunge": 106.0, "poise_dmg": 54.0, "hitstop": 0.080, "shake": 4.8,
		"swing_vfx": "hammer-smash", "swing_sfx": "sfx_heavy_swing", "swing_pitch": 0.86,
	},
	"flail": {
		"weight": "heavy", "windup": 0.118, "active": 0.105, "recovery": 0.195,
		"lunge": 76.0, "poise_dmg": 38.0, "hitstop": 0.068, "shake": 4.2,
		"swing_vfx": "hammer-smash", "swing_sfx": "sfx_heavy_swing", "swing_pitch": 0.90,
	},
	"shortbow": {"weight": "light", "poise_dmg": 9.0, "hitstop": 0.018, "shake": 1.3},
	"longbow": {"weight": "medium", "poise_dmg": 22.0, "hitstop": 0.036, "shake": 2.4},
	"crossbow": {"weight": "medium", "poise_dmg": 16.0, "hitstop": 0.024, "shake": 1.8},
	"matchlock": {"weight": "heavy", "poise_dmg": 38.0, "hitstop": 0.052, "shake": 4.2},
	"handcannon": {"weight": "heavy", "poise_dmg": 44.0, "hitstop": 0.058, "shake": 4.8},
	"magic": {"weight": "medium", "poise_dmg": 18.0, "hitstop": 0.028, "shake": 2.0},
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
		armor_broken: bool, poise_broken: bool, is_kill: bool, shake_base: float = 2.8) -> void:
	if parent == null:
		return
	var rot: float = hit_dir.angle()

	# 1. Execution Strike (最高优先级演出)
	if is_execution:
		AudioManager.play_sfx("sfx_heavy_swing", -2.0, 0.05)
		AudioManager.play_sfx("sfx_hit", -2.0, 0.06)
		Fx.play_vfx(parent, "crit-hit", hit_pos, 0.62, rot)
		Fx.play_vfx(parent, "bleeding", hit_pos, 0.54, rot)
		Fx.float_text(parent, hit_pos + Vector2(0, -10), "★ 处决 -%d" % final_dmg, Color("#ff5c6c"), 1.38)
		Fx.directional_shake(tree, hit_dir, maxf(5.4, shake_base * 1.45), 0.17)
		Fx.camera_punch_zoom(tree, 1.055, 0.11)
	# 2. Blocked by High-Tier Armor (清脆弹刀火花)
	elif outcome == "block":
		AudioManager.play_sfx("sfx_ricochet", -4.0, 0.10)
		AudioManager.play_sfx("sfx_parry", -7.0, 0.12)
		Fx.play_vfx(parent, "hit-spark", hit_pos, 0.42, rot)
		Fx.play_vfx(parent, "shield-block", hit_pos, 0.36, 0.0)
		Fx.float_text(parent, hit_pos, "格挡 -%d" % final_dmg, Color("#8fa6b8"), 0.88)
		Fx.directional_shake(tree, -hit_dir, 1.6, 0.08)
	# 3. Partial Penetration (金属闷响 + 碎火花带血)
	elif outcome == "partial":
		AudioManager.play_sfx("sfx_hit", -5.0, 0.10)
		AudioManager.play_sfx("sfx_ricochet", -10.0, 0.14)
		Fx.play_vfx(parent, "blunt-hit", hit_pos, 0.44, rot)
		var p_txt: String = ("暴击 -%d" % final_dmg) if is_crit else ("-%d" % final_dmg)
		Fx.float_text(parent, hit_pos, p_txt, Color("#ff8a65") if is_crit else Color("#e6c86e"), 1.15 if is_crit else 0.96)
		Fx.directional_shake(tree, hit_dir, shake_base * (1.15 if is_crit else 0.85), 0.11)
	# 4. Full Penetration or Unarmored Flesh (沉重肉响 + 血雾飞溅)
	else:
		AudioManager.play_sfx("sfx_hit", -3.5 if is_crit else -5.5, 0.12)
		if is_crit:
			AudioManager.play_sfx("sfx_slash", -6.0, 0.08)
			Fx.play_vfx(parent, "crit-hit", hit_pos, 0.52, rot)
		Fx.play_vfx(parent, "bleeding", hit_pos, 0.46 if is_crit else 0.36, rot)
		var f_tag: String = "暴击!" if is_crit else ("击穿" if outcome == "pen" else "")
		Fx.float_text(parent, hit_pos, "-%d %s" % [final_dmg, f_tag],
			Color("#ff5c6c") if is_crit else Color("#fae078"), 1.24 if is_crit else 1.0)
		Fx.directional_shake(tree, hit_dir, shake_base * (1.30 if is_crit else 1.0), 0.12)
		if is_crit:
			Fx.camera_punch_zoom(tree, 1.032, 0.08)

	# 5. Secondary Milestone Events: Armor Shatter / Poise Break / Kill Punch
	if armor_broken:
		AudioManager.play_sfx("sfx_crate_smash", -3.0, 0.08)
		Fx.play_vfx(parent, "ground-slam", hit_pos + Vector2(0, 8), 0.45)
		Fx.float_text(parent, hit_pos + Vector2(0, -18), "★ 破甲!", Color("#68f2e8"), 1.22)
		Fx.camera_punch_zoom(tree, 1.04, 0.09)
	if poise_broken and not is_kill:
		AudioManager.play_sfx("sfx_bell", -4.0, 0.06)
		Fx.play_vfx(parent, "hex-sigil", hit_pos + Vector2(0, 6), 0.44)
		Fx.float_text(parent, hit_pos + Vector2(0, -26), "◆ 破绽!", Color("#fae078"), 1.25)
	if is_kill:
		Fx.directional_shake(tree, hit_dir, maxf(3.6, shake_base * 1.2), 0.13)
