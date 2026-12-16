class_name WeaponsCatalog
extends RefCounted
## 70 把独立武器库（不计品质色板变体）：
## - 远程/枪械 35 把：短弓(7) / 长弓(7) / 弩(7) / 火绳枪(7) / 短筒炮(7)，覆盖 T1~T6
## - 近战武器 35 把：刀(5) / 剑(5) / 匕首(5) / 钉头锤(4) / 连枷(4) / 斧(4) / 长枪(4) / 盾牌(4)，覆盖 T1~T6

const EQUIPMENT_ART := preload("res://scripts/data/equipment_art.json")

const SUBTYPE_LABELS: Dictionary = {
	"shortbow": "短弓",
	"longbow": "长弓",
	"crossbow": "弩",
	"matchlock": "火绳枪",
	"handcannon": "短筒炮",
	"blade": "刀",
	"sword": "剑",
	"dagger": "匕首",
	"mace": "钉头锤",
	"flail": "连枷",
	"axe": "斧",
	"spear": "长枪",
	"shield": "盾牌",
}

const ARCHETYPE_PROFILES: Dictionary = {
	"dagger": {"role": "背刺处决", "risk": "短距离，怕正面围攻"},
	"blade": {"role": "流血连斩", "risk": "需要持续命中"},
	"sword": {"role": "弹反反击", "risk": "破甲专精较弱"},
	"mace": {"role": "碎甲破韧", "risk": "起手与恢复较慢"},
	"axe": {"role": "蓄力处决", "risk": "空挥代价高"},
	"flail": {"role": "扇面控场", "risk": "追击单体较慢"},
	"spear": {"role": "距离压制", "risk": "侧后方防守薄弱"},
	"shield": {"role": "格挡推进", "risk": "占用一格手位"},
	"shortbow": {"role": "低噪机动", "risk": "单箭偏弱，耗箭较快"},
	"longbow": {"role": "蓄力狙杀", "risk": "蓄力时机动受限"},
	"crossbow": {"role": "预装钉墙", "risk": "专用弩矢，装填需规划"},
	"matchlock": {"role": "贯甲重击", "risk": "枪声引敌，换弹较久"},
	"handcannon": {"role": "贴脸爆破", "risk": "有效射程短，弹药成本高"},
}


static func _icon_for(subtype: String, tier: int) -> String:
	return "res://assets/sprites/items/ico_%s_t%d.png" % [subtype, clampi(tier, 1, 6)]


# 旧存档兼容的伤害归一化锚点，仅作初值。实战强度还受耐力、命中、噪声和换弹影响。
const TIER_BASE_DPS: Dictionary = {1: 50.0, 2: 70.0, 3: 96.0, 4: 132.0, 5: 182.0, 6: 250.0}
const ARCHETYPE_DPS_MULT: Dictionary = {
	"shortbow": 0.92, "longbow": 1.05, "crossbow": 1.00, "matchlock": 1.12, "handcannon": 1.22,
	"blade": 1.02, "sword": 1.00, "dagger": 1.08, "mace": 0.94,
	"flail": 0.96, "axe": 1.12, "spear": 0.95, "shield": 0.62,
}


const KEEPSAKE_LORE := {
	"wpn_bloodsword": "旧王徽下多了一笔。薇薇安说，小时候她总把自己的姓写错。",
	"wpn_scattergun": "随礼附了一方手帕。阿拉克涅把你那颗失踪许久的袖扣缝在了角上。",
	"wpn_mace_t4_inquisitor": "祷文末尾，赛琳添了小小一行字。「也请照看那些没来祷告的人。」",
	"wpn_sbow_t1_bone": "山谷猎户用兽骨与筋腱拼成的角弓，粗糙轻巧，拉弦时带着淡淡骨响。",
	"wpn_sbow_t2_recurve": "山谷弓匠反复压弯蒸制而成的反曲短弓，潮湿矿道里也能保住弓力。",
	"wpn_lbow_t2_ironwood": "整根深谷铁木削就的重弓，漆面磨得发亮，拉满时弓臂沉稳如铁。",
	"wpn_sbow_t3_spider": "取暗穴韧丝绞成的复合弓弦，放箭极静，专供潜行中层的猎手。",
	"wpn_blade_t3_katana": "矿镇老匠以乌铁反复折叠锻成的细弯刀，刃口暗沉无光，收鞘极快。",
	"wpn_sbow_t4_crimson": "绯红夜裔遗落的双弦猎弓，暗红漆木上缠着细银丝，一弦未落二箭已至。",
	"wpn_hcan_t4_mortar": "矿道爆破队改装的厚壁短炮，本用于轰开塌方岩壁，如今成了清场重器。",
	"wpn_dag_t4_phantom": "刃身细窄如柳叶的暗杀短刃，收在袖中悄无声息，专为近身寻隙而铸。",
	"wpn_xbow_t5_phantom": "鸦羽私藏的轻巧连发弩，木托上留着试药灼痕，专供不愿惊动矿兽的夜行者。",
	"wpn_mlock_t6_abyss": "教会审判庭封存的银纹长铳，枪管刻满镇渊祷文，专用来处决深层巨兽。",
	"wpn_xbow_t6_judgement": "圣庭攻城工坊铸就的重型连弩，黄铜绞盘咬合沉稳，连黑曜重甲也能贯透。",
	"wpn_sword_t6_sovereign": "灰鸦家世代相传的仪典圣剑，剑脊镌着家徽，挥斩间圣芒照亮暗夜。",
	"wpn_shd_t6_aegis": "旧月防线留下的厚重圣纹壁盾，盾面留满深渊爪痕，却从未被真正击穿。",
}


const TIER_LORE: Dictionary = {
	1: "矿镇民兵留下的粗糙旧械，沾着煤灰与油污，但至少还能保命。",
	2: "边境老猎人惯用的锻钢制式，扎实耐造，陪不少人熬过暗夜。",
	3: "猎魔公会淬银精工，冷峻趁手，专为深入中层矿渊而铸。",
	4: "圣光教会审判庭的制式重器，刻着冷酷的驱魔祷文。",
	5: "猩红王庭与古龙遗脉的传世旧物。王庭印记早已磨平，入夜仍泛着微红的光。",
	6: "旧月陨落时代遗留的封渊禁忌武装，握久了仿佛能听见地底低语。",
}


static func _ranged(id: String, name: String, subtype: String, tier: int, w: int, h: int,
		weight: float, price: int, admg: float, pen: int, crit: float,
		cd: float, mag: int, reload: float, pellets: int, pspd: float, kb: float,
		noise: float, pcol: String, extra: Dictionary = {}) -> Dictionary:
	var req_rep: int = 1 if tier <= 2 else (2 if tier <= 4 else 3)
	var target_dps: float = float(TIER_BASE_DPS[clampi(tier, 1, 6)]) * float(ARCHETYPE_DPS_MULT.get(subtype, 1.0))
	# Bows spend one arrow/bolt per projectile, while guns spend one cartridge
	# even when that cartridge launches several pellets. Amortize reload pressure
	# by the actual ammo cost of one normal attack so multi-arrow volleys do not
	# get the same reload allowance as a single-arrow shot.
	var ammo_per_attack: int = maxi(1, pellets) if subtype in ["shortbow", "longbow", "crossbow"] else 1
	var eff_cycle: float = cd + (reload * float(ammo_per_attack) / maxf(1.0, float(mag))) * (0.35 if subtype=="longbow" else (1.0 if subtype=="shortbow" else .80))
	var norm_dmg: int = maxi(4, int(round((target_dps * eff_cycle) / float(maxi(1, pellets)))))
	var has_blast: bool = float(extra.get("blast_radius", 0.0)) > 0.0
	var def_bal: Dictionary = Projectile.default_ballistics(subtype, pellets, has_blast)
	var profile: Dictionary = ARCHETYPE_PROFILES.get(subtype, {})
	if subtype == "handcannon" and has_blast and pellets == 1:
		profile = {"role":"范围爆破", "risk":"弹道下坠，装填较久"}
	var d: Dictionary = {
		"id": id, "name": name, "cat": "weapon", "wtype": "ranged", "subtype": subtype,
		"combat_role": str(profile.get("role", "")), "combat_risk": str(profile.get("risk", "")),
		"rarity": tier, "req_rep": req_rep,
		"w": w, "h": h, "max_stack": 1, "weight": weight,
		"price": price, "sell_value": int(round(float(price) * 0.48)),
		"damage": norm_dmg, "armor_dmg": admg, "pen_level": pen, "crit_chance": crit,
		"cooldown": cd, "mag_size": mag, "reload_time": reload, "pellets": pellets,
		"proj_speed": pspd, "knockback": kb, "noise": noise, "proj_color": pcol,
		"gravity_scale": float(def_bal["gravity_scale"]),
		"air_drag": float(def_bal["air_drag"]),
		"aim_lift": float(def_bal["aim_lift"]),
		"icon": _icon_for(subtype, tier),
	}
	for k in extra.keys():
		d[k] = extra[k]
	var tag: String = str(SUBTYPE_LABELS.get(subtype, "远程"))
	var kind := "箭矢" if subtype in ["shortbow","longbow"] else ("弩矢" if subtype == "crossbow" else "弹匣")
	var note: String = str(extra.get("note", ""))
	var lore: String = str(KEEPSAKE_LORE.get(id, TIER_LORE.get(clampi(tier, 1, 6), "")))
	d["desc"] = "%s · 伤害 %d%s · 穿甲 %d · %s %d%s\n%s" % [
		tag, norm_dmg, ("×%d" % pellets) if pellets > 1 else "", pen, kind, mag,
		(" · " + note) if note != "" else "", lore
	]
	return d


static func _melee(id: String, name: String, subtype: String, tier: int, w: int, h: int,
		weight: float, price: int, admg: float, pen: int, crit: float,
		cd: float, reach: float, kb: float, stam: float, extra: Dictionary = {}) -> Dictionary:
	var req_rep: int = 1 if tier <= 2 else (2 if tier <= 4 else 3)
	var target_dps: float = float(TIER_BASE_DPS[clampi(tier, 1, 6)]) * float(ARCHETYPE_DPS_MULT.get(subtype, 1.0))
	var norm_dmg: int = maxi(5, int(round(target_dps * cd)))
	var norm_admg: float = admg * (2.0 if subtype == "mace" else 1.0)
	var profile: Dictionary = ARCHETYPE_PROFILES.get(subtype, {})
	var d: Dictionary = {
		"id": id, "name": name, "cat": "weapon", "wtype": "melee", "subtype": subtype,
		"combat_role": str(profile.get("role", "")), "combat_risk": str(profile.get("risk", "")),
		"rarity": tier, "req_rep": req_rep,
		"w": w, "h": h, "max_stack": 1, "weight": weight,
		"price": price, "sell_value": int(round(float(price) * 0.48)),
		"damage": norm_dmg, "armor_dmg": norm_admg, "pen_level": pen, "crit_chance": crit,
		"cooldown": cd, "reach": reach, "knockback": kb, "stamina_cost": stam,
		"beam": bool(extra.get("beam", false)),
		"icon": _icon_for(subtype, tier),
	}
	for k in extra.keys():
		d[k] = extra[k]
	var tag: String = str(SUBTYPE_LABELS.get(subtype, "近战"))
	var note: String = str(extra.get("note", ""))
	var lore: String = str(KEEPSAKE_LORE.get(id, TIER_LORE.get(clampi(tier, 1, 6), "")))
	d["desc"] = "%s · 伤害 %d · 穿甲 %d · 攻击距 %.0f%s\n%s" % [
		tag, norm_dmg, pen, reach, (" · " + note) if note != "" else "", lore
	]
	return d


static func build_all() -> Dictionary:
	var items: Dictionary = {}
	var list: Array[Dictionary] = [
		# ==================== RANGED: 短弓 (Shortbow, 7) ====================
		_ranged("wpn_sbow_t1_oak", "灰木猎户短弓", "shortbow", 1, 2, 3, 1.1, 75, 5.0, 1, 0.14, 0.27, 10, 0.88, 1, 390.0, 65.0, 18.0, "#ded5d8", {"gravity_scale": 0.46, "note": "轻音快装"}),
		_ranged("wpn_sbow_t1_bone", "兽骨角弓", "shortbow", 1, 2, 3, 1.0, 95, 6.0, 1, 0.16, 0.20, 12, 1.15, 1, 405.0, 70.0, 35.0, "#b8aeb2", {"gravity_scale": 0.44, "note": "轻盈高速连射"}),
		_ranged("wpn_sbow_t2_recurve", "山谷反曲短弓", "shortbow", 2, 2, 3, 1.2, 185, 8.0, 2, 0.18, 0.22, 12, 1.05, 1, 430.0, 80.0, 30.0, "#6ee08a", {"gravity_scale": 0.40, "note": "稳定抛物连发"}),
		_ranged("wpn_sbow_t3_spider", "织影丝弦弓", "shortbow", 3, 2, 3, 1.1, 310, 10.0, 3, 0.22, 0.19, 14, 1.05, 1, 460.0, 85.0, 24.0, "#cfa8f5", {"gravity_scale": 0.36, "note": "疾速无声弦音"}),
		_ranged("wpn_sbow_t4_crimson", "夜翼双弦弓", "shortbow", 4, 2, 3, 1.3, 480, 9.0, 4, 0.24, 0.20, 14, 1.10, 2, 470.0, 90.0, 28.0, "#e85d68", {"gravity_scale": 0.35, "note": "一次齐射双箭"}),
		_ranged("wpn_sbow_t5_astral", "银星连珠弓", "shortbow", 5, 2, 3, 1.2, 740, 11.0, 5, 0.28, 0.17, 16, 1.0, 2, 510.0, 100.0, 34.0, "#8ce6eb", {"gravity_scale": 0.32, "note": "双矢极速倾泻"}),
		_ranged("wpn_sbow_t6_eclipse", "暮鸦三弦弓", "shortbow", 6, 2, 3, 1.1, 1180, 10.0, 6, 0.34, 0.16, 18, 0.95, 3, 540.0, 110.0, 30.0, "#ff5c6c", {"gravity_scale": 0.28, "note": "三箭齐发"}),

		# ==================== RANGED: 长弓 (Longbow, 7) ====================
		_ranged("wpn_lbow_t1_yew", "紫杉守望长弓", "longbow", 1, 2, 5, 1.8, 105, 10.0, 2, 0.20, 0.52, 6, 1.25, 1, 520.0, 140.0, 34.0, "#ded5d8", {"gravity_scale": 0.28, "note": "远距精准狙杀"}),
		_ranged("wpn_lbow_t2_ironwood", "铁木重弓", "longbow", 2, 2, 5, 2.1, 220, 14.0, 2, 0.22, 0.50, 6, 1.30, 1, 550.0, 165.0, 38.0, "#6ee08a", {"gravity_scale": 0.25, "note": "重矢破甲"}),
		_ranged("wpn_lbow_t3_silver", "霜银长弓", "longbow", 3, 2, 5, 2.0, 360, 18.0, 3, 0.28, 0.48, 7, 1.25, 1, 590.0, 185.0, 36.0, "#49a6bf", {"gravity_scale": 0.22, "pierce": 1, "note": "箭矢穿透 1 名敌人"}),
		_ranged("wpn_lbow_t4_valkyrie", "银翼猎手长弓", "longbow", 4, 2, 5, 2.2, 540, 22.0, 4, 0.32, 0.46, 8, 1.25, 1, 620.0, 205.0, 36.0, "#b980f0", {"gravity_scale": 0.19, "pierce": 1, "note": "高暴击穿透长矢"}),
		_ranged("wpn_lbow_t5_dragonbone", "烬骨巨弓", "longbow", 5, 3, 5, 2.8, 820, 28.0, 5, 0.34, 0.52, 6, 1.35, 1, 660.0, 260.0, 46.0, "#fae078", {"gravity_scale": 0.17, "pierce": 2, "poise_mult": 1.35, "note": "贯穿两敌 · 强削韧"}),
		_ranged("wpn_lbow_t5_void", "苍白透骨弓", "longbow", 5, 2, 5, 2.1, 860, 26.0, 5, 0.40, 0.42, 8, 1.20, 1, 680.0, 190.0, 28.0, "#cfa8f5", {"gravity_scale": 0.16, "pierce": 1, "note": "轻弦快射 · 高暴击"}),
		_ranged("wpn_lbow_t6_starfall", "旧月陨星弓", "longbow", 6, 2, 5, 2.4, 1340, 36.0, 6, 0.44, 0.45, 8, 1.20, 1, 740.0, 280.0, 32.0, "#ff5c6c", {"gravity_scale": 0.14, "pierce": 3, "note": "贯通 3 敌 · 贯穿重甲"}),

		# ==================== RANGED: 弩 (Crossbow, 7) ====================
		_ranged("wpn_xbow_t1_hand", "矿工袖弩", "crossbow", 1, 2, 2, 1.5, 90, 7.0, 1, 0.12, 0.28, 6, 1.25, 1, 420.0, 80.0, 42.0, "#ded5d8", {"note": "平直弹道轻便手弩"}),
		_ranged("wpn_crossbow", "猎手连弩", "crossbow", 2, 3, 2, 2.1, 220, 10.0, 2, 0.16, 0.24, 8, 1.35, 1, 460.0, 95.0, 46.0, "#6ee08a", {"note": "低噪连射劲弩"}),
		_ranged("wpn_xbow_t2_heavy", "绞盘重弩", "crossbow", 2, 4, 2, 2.8, 250, 14.0, 3, 0.20, 0.48, 5, 1.55, 1, 510.0, 150.0, 52.0, "#6ee08a", {"sight_seconds": 0.62, "note": "越级穿甲重矢"}),
		_ranged("wpn_xbow_t3_repeat", "发条连发弩", "crossbow", 3, 3, 2, 2.5, 380, 12.0, 3, 0.18, 0.18, 12, 1.40, 1, 500.0, 100.0, 48.0, "#49a6bf", {"note": "12 发发条速射"}),
		_ranged("wpn_xbow_t4_inquisitor", "审判所重弩", "crossbow", 4, 4, 3, 3.1, 560, 22.0, 4, 0.24, 0.36, 8, 1.50, 1, 580.0, 180.0, 54.0, "#b980f0", {"pierce": 1, "poise_mult": 1.3, "note": "重矢贯穿 · 强削韧"}),
		_ranged("wpn_xbow_t5_phantom", "鸦羽连射弩", "crossbow", 5, 3, 2, 2.4, 840, 13.0, 4, 0.28, 0.16, 16, 1.30, 1, 560.0, 125.0, 34.0, "#fae078", {"sight_seconds": 0.30, "note": "快速蓄瞄 · 静音连射"}),
		_ranged("wpn_xbow_t6_judgement", "圣庭破城弩", "crossbow", 6, 4, 3, 3.0, 1320, 30.0, 6, 0.32, 0.24, 12, 1.35, 1, 650.0, 210.0, 44.0, "#ff5c6c", {"pierce": 2, "note": "穿透 2 敌 · 贯穿重甲"}),

		# ==================== RANGED: 火绳枪 (Matchlock, 7) ====================
		_ranged("wpn_mlock_t1_rust", "旧式火绳铳", "matchlock", 1, 4, 2, 3.2, 120, 14.0, 2, 0.16, 0.72, 3, 1.90, 1, 520.0, 200.0, 130.0, "#fae078", {"note": "高噪黑火药长铳"}),
		_ranged("wpn_mlock_t2_iron", "守备黑铁铳", "matchlock", 2, 4, 2, 3.5, 240, 18.0, 2, 0.20, 0.68, 4, 1.85, 1, 550.0, 225.0, 135.0, "#fae078", {"note": "制式军用火铳"}),
		_ranged("wpn_musket", "黄铜燧发长铳", "matchlock", 3, 4, 2, 3.8, 390, 22.0, 3, 0.25, 0.62, 4, 1.80, 1, 580.0, 250.0, 140.0, "#fae078", {"poise_mult": 1.25, "note": "重击削韧"}),
		_ranged("wpn_mlock_t3_carbine", "骑兵短燧发铳", "matchlock", 3, 3, 2, 2.8, 370, 17.0, 3, 0.22, 0.42, 6, 1.55, 1, 550.0, 165.0, 115.0, "#49a6bf", {"note": "短管快射马铳"}),
		_ranged("wpn_mlock_t4_silver", "银管猎魔长铳", "matchlock", 4, 5, 2, 3.7, 590, 28.0, 4, 0.30, 0.56, 5, 1.70, 1, 640.0, 270.0, 145.0, "#b980f0", {"pierce": 1, "note": "银管贯甲重铳"}),
		_ranged("wpn_mlock_t5_dragoon", "龙骑重燧发铳", "matchlock", 5, 5, 2, 4.1, 880, 34.0, 5, 0.34, 0.54, 5, 1.65, 1, 680.0, 300.0, 155.0, "#fae078", {"pierce": 1, "note": "炽热穿甲重弹"}),
		_ranged("wpn_mlock_t6_abyss", "教会审判长铳", "matchlock", 6, 5, 2, 4.0, 1420, 42.0, 6, 0.40, 0.50, 5, 1.80, 1, 740.0, 330.0, 175.0, "#ff5c6c", {"pierce": 2, "note": "穿透 2 敌 · 撕裂重铠"}),

		# ==================== RANGED: 短筒炮 (Hand Cannon / Blunderbuss, 7) ====================
		_ranged("wpn_hcan_t1_pipe", "粗铁喇叭铳", "handcannon", 1, 2, 2, 2.6, 115, 12.0, 1, 0.10, 0.68, 3, 1.85, 3, 420.0, 190.0, 155.0, "#e85d68", {"note": "3 颗霰弹近距喷射"}),
		_ranged("wpn_hcan_t2_blunder", "黄铜喇叭铳", "handcannon", 2, 3, 2, 3.0, 245, 16.0, 2, 0.12, 0.64, 4, 1.80, 4, 450.0, 220.0, 160.0, "#fae078", {"note": "4 颗铁砂广域清场"}),
		_ranged("wpn_hcan_t3_grape", "破门葡萄弹铳", "handcannon", 3, 3, 2, 3.2, 395, 32.0, 3, 0.15, 0.60, 4, 1.75, 4, 470.0, 240.0, 165.0, "#49a6bf", {"note": "高甲伤破盾手炮"}),
		_ranged("wpn_scattergun", "双管猎铳", "handcannon", 4, 3, 2, 3.5, 520, 24.0, 3, 0.16, 0.56, 5, 1.70, 5, 490.0, 250.0, 168.0, "#e85d68", {"note": "5 颗霰弹珠近距撕甲"}),
		_ranged("wpn_hcan_t4_mortar", "矿道臼炮铳", "handcannon", 4, 3, 3, 3.8, 610, 26.0, 4, 0.18, 0.78, 3, 1.95, 1, 380.0, 290.0, 185.0, "#ff8a65", {"gravity_scale": 0.40, "blast_radius": 44.0, "note": "命中范围爆破冲击"}),
		_ranged("wpn_hcan_t5_hellfire", "灰烬龙口炮", "handcannon", 5, 3, 2, 4.0, 920, 34.0, 5, 0.22, 0.74, 4, 1.85, 1, 420.0, 320.0, 190.0, "#fae078", {"gravity_scale": 0.30, "blast_radius": 56.0, "burn_seconds": 2.0, "note": "命中灼烧 2 秒"}),
		_ranged("wpn_hcan_t6_doom", "守墓人重炮", "handcannon", 6, 3, 3, 4.4, 1480, 30.0, 6, 0.24, 0.68, 4, 1.80, 4, 500.0, 340.0, 200.0, "#ff5c6c", {"blast_radius": 38.0, "note": "4 连爆破轰击清场"}),

		# ==================== MELEE: 刀 (Blade / Saber / Katana, 5) ====================
		_melee("wpn_blade_t1_machete", "矿工砍刀", "blade", 1, 1, 3, 1.5, 85, 7.0, 1, 0.15, 0.26, 40.0, 140.0, 6.0, {"inflict_bleed": true, "note": "敏捷斩击 · 附带流血"}),
		_melee("wpn_blade_t2_saber", "骑兵银马刀", "blade", 2, 2, 4, 1.8, 195, 11.0, 2, 0.20, 0.25, 44.0, 160.0, 7.0, {"inflict_bleed": true, "dash_cost": 1.0, "note": "踏步连斩只多耗 1 体力"}),
		_melee("wpn_blade_t3_katana", "乌铁细弯刀", "blade", 3, 2, 4, 2.0, 350, 14.0, 3, 0.26, 0.24, 48.0, 170.0, 8.0, {"inflict_bleed": true, "arc_cos": -0.12, "note": "宽弧连斩 · 高暴击"}),
		_melee("wpn_blade_t5_crimson", "血爵佩刀", "blade", 5, 2, 4, 2.3, 780, 20.0, 5, 0.30, 0.23, 52.0, 190.0, 9.0, {"inflict_bleed": true, "lifesteal": 0.06, "note": "附带 6% 吸血刀锋"}),
		_melee("wpn_blade_t6_mooncut", "苍白剃刀", "blade", 6, 2, 4, 2.2, 1280, 26.0, 6, 0.36, 0.22, 56.0, 210.0, 9.0, {"inflict_bleed": true, "beam": true, "proj_speed": 390.0, "proj_color": "#ff5c6c", "note": "瞬斩月弧剑气 · 贯穿重甲"}),

		# ==================== MELEE: 剑 (Sword / Greatsword, 5) ====================
		_melee("wpn_shortsword", "鸦镇巡夜剑", "sword", 1, 1, 3, 1.6, 90, 8.0, 1, 0.12, 0.28, 40.0, 155.0, 6.0, {"note": "均衡轻快入门短剑"}),
		_melee("wpn_sword_t2_broad", "守备阔剑", "sword", 2, 2, 3, 2.2, 210, 13.0, 2, 0.16, 0.32, 44.0, 180.0, 8.0, {"parry_seconds": 0.32, "note": "弹反窗口 0.32 秒"}),
		_melee("wpn_sword_t3_bastard", "秘银手半剑", "sword", 3, 2, 4, 2.6, 370, 17.0, 3, 0.20, 0.34, 48.0, 200.0, 9.0, {"note": "攻守兼备秘银长剑"}),
		_melee("wpn_bloodsword", "猩红誓约", "sword", 5, 2, 4, 3.4, 720, 22.0, 5, 0.24, 0.38, 52.0, 225.0, 11.0, {"beam": true, "proj_speed": 340.0, "proj_color": "#e85d68", "note": "斩出穿透猩红月牙剑气"}),
		_melee("wpn_sword_t6_sovereign", "灰鸦圣剑", "sword", 6, 2, 4, 3.6, 1360, 30.0, 6, 0.30, 0.36, 58.0, 250.0, 11.0, {"beam": true, "proj_speed": 410.0, "proj_color": "#fae078", "note": "圣光巨刃剑波"}),

		# ==================== MELEE: 匕首 (Dagger, 5) ====================
		_melee("wpn_dag_t1_shiv", "矿坑短匕", "dagger", 1, 1, 2, 0.5, 65, 4.0, 1, 0.28, 0.16, 28.0, 85.0, 3.0, {"note": "短刃极速连刺"}),
		_melee("wpn_dag_t2_dirk", "黑钢短匕", "dagger", 2, 1, 2, 0.6, 170, 7.0, 2, 0.34, 0.15, 30.0, 95.0, 3.5, {"note": "34% 暴击潜行短刃"}),
		_melee("wpn_dag_t3_fang", "蛛牙刺刃", "dagger", 3, 1, 2, 0.6, 310, 10.0, 3, 0.38, 0.15, 32.0, 100.0, 3.5, {"inflict_bleed": true, "note": "极速毒牙 · 流血连刺"}),
		_melee("wpn_dag_t4_phantom", "慈悲短刃", "dagger", 4, 1, 2, 0.7, 490, 14.0, 4, 0.44, 0.14, 34.0, 110.0, 4.0, {"note": "44% 致命暴击 · 极轻趁手"}),
		_melee("wpn_dag_t6_reaper", "静默噬心匕", "dagger", 6, 1, 2, 0.7, 1160, 22.0, 6, 0.54, 0.13, 36.0, 125.0, 4.0, {"lifesteal": 0.08, "note": "54% 暴击 · 极速吸血"}),

		# ==================== MELEE: 钉头锤 (Mace, 4) ====================
		_melee("wpn_mace_t1_club", "包铁木棒", "mace", 1, 2, 3, 2.6, 95, 16.0, 2, 0.12, 0.46, 38.0, 240.0, 10.0, {"note": "高甲伤 · 专克重甲"}),
		_melee("wpn_mace_t2_morning", "黑铁晨星锤", "mace", 2, 2, 3, 3.2, 230, 24.0, 3, 0.15, 0.48, 42.0, 270.0, 11.0, {"note": "猛烈破甲钝击"}),
		_melee("wpn_mace_t4_inquisitor", "审判官重锤", "mace", 4, 2, 4, 4.4, 540, 38.0, 5, 0.18, 0.52, 46.0, 320.0, 13.0, {"note": "碎甲重击 · 专破重铠"}),
		_melee("wpn_mace_t6_titan", "敲钟人重锤", "mace", 6, 3, 4, 5.2, 1340, 55.0, 6, 0.24, 0.54, 50.0, 380.0, 14.0, {"note": "粉碎一切护甲的巨锤"}),

		# ==================== MELEE: 连枷 (Flail, 4) ====================
		_melee("wpn_flail_t1_iron", "囚徒铁连枷", "flail", 1, 2, 3, 2.4, 110, 13.0, 2, 0.14, 0.42, 64.0, 210.0, 9.0, {"note": "中距甩链 · 360° 扫击"}),
		_melee("wpn_flail_t3_spiked", "双球刺连枷", "flail", 3, 2, 3, 3.3, 380, 22.0, 3, 0.20, 0.44, 72.0, 250.0, 11.0, {"note": "广域重链清群怪"}),
		_melee("wpn_flail_t4_hell", "炉火重连枷", "flail", 4, 2, 3, 3.8, 560, 28.0, 4, 0.24, 0.45, 78.0, 280.0, 12.0, {"burn_seconds": 2.0, "note": "命中灼烧 2 秒"}),
		_melee("wpn_flail_t6_abyss", "赎罪者流星锤", "flail", 6, 2, 3, 4.2, 1350, 42.0, 6, 0.28, 0.44, 86.0, 340.0, 13.0, {"note": "巨幅流星链扫荡"}),

		# ==================== MELEE: 斧 (Axe, 4) ====================
		_melee("wpn_axe_t1_hatchet", "生铁伐木斧", "axe", 1, 2, 2, 2.2, 95, 13.0, 1, 0.18, 0.44, 40.0, 210.0, 9.0, {"note": "重劈高伤近战斧"}),
		_melee("wpn_axe_t2_battle", "双刃黑铁斧", "axe", 2, 2, 4, 3.4, 240, 19.0, 3, 0.22, 0.48, 46.0, 250.0, 11.0, {"arc_cos": -0.16, "note": "宽弧重劈撕裂兽群"}),
		_melee("wpn_axe_t4_exec", "断头台巨斧", "axe", 4, 2, 5, 4.6, 560, 30.0, 4, 0.28, 0.52, 52.0, 300.0, 14.0, {"note": "处刑重斩 · 高暴击"}),
		_melee("wpn_axe_t6_berserk", "断罪裂月斧", "axe", 6, 2, 5, 5.0, 1380, 44.0, 6, 0.34, 0.50, 56.0, 350.0, 14.0, {"lifesteal": 0.06, "note": "一斧裂地 · 嗜血狂斩"}),

		# ==================== MELEE: 长枪 (Spear / Halberd, 4) ====================
		_melee("wpn_spear_t1_pike", "铁尖长矛", "spear", 1, 1, 5, 2.0, 100, 10.0, 2, 0.16, 0.34, 68.0, 175.0, 7.0, {"note": "超长直线突刺"}),
		_melee("wpn_spear_t2_halberd", "守备长戟", "spear", 2, 2, 5, 2.8, 245, 16.0, 3, 0.20, 0.36, 74.0, 200.0, 9.0, {"arc_cos": 0.55, "note": "宽刃突刺 · 破甲"}),
		_melee("wpn_spear_t4_silver", "银锋骑士枪", "spear", 4, 1, 5, 3.2, 550, 25.0, 5, 0.26, 0.34, 82.0, 240.0, 10.0, {"note": "超远贯甲直线穿刺"}),
		_melee("wpn_spear_t6_longinus", "封渊长枪", "spear", 6, 1, 5, 3.4, 1360, 36.0, 6, 0.32, 0.32, 92.0, 270.0, 10.0, {"beam": true, "proj_speed": 480.0, "proj_color": "#8ce6eb", "note": "极长贯刺 · 枪芒"}),

		# ==================== MELEE: 盾牌 (Shield, 4) ====================
		_melee("wpn_shd_t1_buckler", "橡木包铁盾", "shield", 1, 2, 2, 2.4, 105, 10.0, 1, 0.08, 0.38, 34.0, 260.0, 7.0, {"block_pct": 0.38, "bash_cooldown": 0.82, "note": "减伤 38% · 快速盾击"}),
		_melee("wpn_shd_t2_kite", "铁鸢盾", "shield", 2, 2, 3, 3.4, 240, 16.0, 2, 0.10, 0.40, 36.0, 300.0, 8.0, {"block_pct": 0.48, "note": "举盾减伤 48% · 强力盾撞"}),
		_melee("wpn_shd_t4_tower", "审判官塔盾", "shield", 4, 3, 4, 5.0, 560, 26.0, 4, 0.12, 0.44, 40.0, 360.0, 10.0, {"block_pct": 0.58, "bash_cooldown": 1.25, "note": "减伤 58% · 盾击恢复慢"}),
		_melee("wpn_shd_t6_aegis", "壁垒圣盾", "shield", 6, 3, 3, 5.4, 1320, 38.0, 6, 0.16, 0.40, 44.0, 420.0, 10.0, {"block_pct": 0.70, "bash_cooldown": 1.25, "note": "减伤 70% · 强力盾击"}),
	]
	for d in list:
		items[str(d["id"])] = d
	var held: Dictionary = EQUIPMENT_ART.data.held
	for kind in held:
		var variants: Array = held[kind]
		for i in variants.size():
			var art: Dictionary = variants[i]
			var item: Dictionary = items[art.id]
			item["held_frame"] = 6 + i
			item["held_tip"] = Vector2(art.tip[0], art.tip[1])
			item["icon"] = "res://assets/sprites/items/%s.png" % art.id
	# The generic tier-four thumbnail belongs to the other variant.
	items["wpn_scattergun"]["icon"] = "res://assets/sprites/items/ico_scattergun.tres"
	return items
