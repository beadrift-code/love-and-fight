extends RefCounted

# Columns: chain, upward attack, air attack, technique, chord, held attack, extra reach, step.
const FORMS := {
	"sword":["踏步三斩","挑剑浮空","升龙斩","弹反","回旋横扫","贯步突刺",14,34],
	"blade":["残影连斩","弧光挑切","升龙斩","弹反","血月横斩","拔刀居合",13,40],
	"dagger":["四步连刺","穿喉挑刺","凌空连刺","侧闪","双刃放血","暗影穿刺",16,46],
	"spear":["逐阵连刺","对空挑枪","斜上飞刺","上挑","贯阵破甲","贯列冲锋",14,38],
	"axe":["踏步双劈","破甲上撩","凌空蓄势","破防踢","裂甲重劈","裂地劈",15,23],
	"mace":["双段震击","举锤破势","凌空蓄势","铁壁格挡","震荡挑空","震地浮空",16,22],
	"shield":["架盾推进","托盾上挑","腾空盾击","盾击推进","坚壁冲撞","持续格挡",17,32],
	"flail":["摆链连击","扬链破空","空中摆链","锁链牵引","环身扫荡","旋链风暴",18,28],
	"shortbow":["滑步速射","仰射标记","悬停快射","后跃射","双弦散射","疾风三连",0,36],
	"longbow":["游走快射","仰射穿透","凌空缓降","后撤贯射","贯穿重箭","满弦穿透",0,28],
	"crossbow":["滑步点射","仰射穿透","空中连射","蓄瞄重矢","破甲重矢","",0,30],
	"matchlock":["移步射击","仰射破甲","缓降精瞄","曳光弹射","定点破甲","精瞄射击",0,24],
	"handcannon":["移步轰击","仰射击退","向下反冲","震退扇射","震退散射","",0,20],
}
const UP := "up"
const DASH := "dash"
const CHORD := "chord"
const EXTRA_COST := {"up":4.0,"dash":3.0,"chord":14.0}
const REST_DELAY := 0.85
const REST_RATE := 11.0
const CHARGE_COST := 14.0
const ALT_COST := 12.0
const CHORD_WINDOW := 0.055
const SWAP_WINDOW := 0.58
const RELOAD_BEGIN := 0.42
const RELOAD_END := 0.70


static func form(sub: String) -> Array:
	return FORMS.get(sub, FORMS.sword)


static func cost(data: Dictionary, move := "") -> float:
	var extra := float(data.get("dash_cost",EXTRA_COST[DASH])) if move == DASH else float(EXTRA_COST.get(move,0.0))
	return maxf(1.0,float(data.get("stamina_cost",5.0))) + extra


static func parry_seconds(data: Dictionary) -> float:
	return float(data.get("parry_seconds",0.28 if data.subtype == "sword" else 0.23))


static func sight_seconds(data: Dictionary) -> float:
	return float(data.get("sight_seconds", PlayerSide.SIGHT_FULL))


static func rounds_per_attack(data: Dictionary, move := "") -> int:
	if data.get("wtype") != "ranged": return 0
	if data.subtype not in ["shortbow","longbow","crossbow"]: return 1
	var minimum := 2 if move == CHORD and data.subtype == "shortbow" else 1
	return maxi(minimum, int(data.get("pellets",1)))


static func uses_scatter(data: Dictionary) -> bool:
	return data.get("subtype") == "handcannon" and int(data.get("pellets",1)) > 1


static func noise_radius(data: Dictionary) -> float:
	var environment := 0.55 if GameState.has_raid_modifier("quiet_abyss") else 1.0
	return float(data.get("noise",52)) * environment * float(GameState.get_accessory_modifiers().noise_mult)


static func reach(data: Dictionary) -> float:
	return float(data.get("reach",42.0)) + float(form(str(data.get("subtype","")))[6])


static func stamina_text(amount: float) -> String:
	return str(roundi(amount)) if is_equal_approx(amount,roundf(amount)) else "%.1f" % amount


static func ammo_label(data: Dictionary, move := "") -> String:
	var unit := "箭" if data.subtype in ["shortbow","longbow"] else ("矢" if data.subtype == "crossbow" else "弹")
	return "%d%s" % [rounds_per_attack(data,move),Loc.t(unit)]


static func range_label(data: Dictionary) -> String:
	if data.wtype == "melee":
		return Loc.t("距") + str(roundi(reach(data) * (1.0 + float(GameState.get_accessory_modifiers().melee_reach_bonus))))
	if uses_scatter(data): return Loc.t("近距")
	return Loc.t("中距" if data.subtype in ["shortbow","handcannon"] else "远距")


static func core_rows(data: Dictionary) -> Array:
	var roll := ["Shift","翻滚",roundi(22*float(GameState.get_accessory_modifiers().roll_stam_mult))]
	if data.is_empty():
		return [["空格","跳跃",0],["W / ↑","攀绳",0],["F","钩爪",6],roll]
	var sub := str(data.subtype)
	var moves := form(sub)
	var melee: bool = data.wtype == "melee"
	var primary := Loc.t("%d 段连击") % WeaponBehaviors.combo_max_steps(sub) if melee else Loc.t("瞄准射击") + " · " + ammo_label(data)
	var list := [["左键连按" if melee else "轻点左键",primary,cost(data)]]
	if moves[5] != "":
		var price := stamina_text(CHARGE_COST) if sub == "longbow" else "+" + stamina_text(CHARGE_COST)
		if sub == "flail": price = "4 / 次"
		if sub == "shield": price = "7 / 秒"
		list.append([Loc.t("长按左键 %.2fs") % WeaponBehaviors.charge_threshold(sub),moves[5],price])
	var key := Loc.t("长按右键 %.2fs") % sight_seconds(data) if sub == "crossbow" else "右键"
	var technique := Loc.t(str(moves[3]))
	if sub in ["sword","blade"]: technique += " · %.2fs" % parry_seconds(data)
	if sub == "shield": technique += " · %.2fs" % float(data.get("bash_cooldown",1.10))
	list.append([key,technique,ALT_COST])
	if not melee: list.append(["R","装填 · 金区再按 R",0])
	list.append(roll)
	return list


static func advanced_rows(data: Dictionary) -> Array:
	if data.is_empty(): return []
	var sub := str(data.subtype)
	var moves := form(sub)
	var melee: bool = data.wtype == "melee"
	var chord := str(moves[4])
	if sub == "shortbow": chord = Loc.t("扇形齐射") + " · " + ammo_label(data,CHORD)
	var list := [
		["左键 ＋ 右键",chord,cost(data,CHORD)],
		["双击 A / D ＋ 长按左键",moves[0],cost(data,DASH)],
		["W / ↑ ＋ 左键",moves[1],cost(data,UP)],
		["空格起跳 ＋ 左键",moves[2],cost(data)],
		["F 挂钩后 ＋ 左键","飞索突袭" if melee else "悬吊 / 脱身射击",cost(data)],
	]
	if melee: list.insert(4,["空中 S / ↓ ＋ 左键","俯冲坠击" if sub in ["axe","spear","flail","mace"] else "下劈反弹",cost(data)])
	if sub not in ["shortbow","longbow","crossbow","handcannon","flail","shield"]:
		list.append(["方向 ＋ 右键",Loc.t("移步") + " · " + Loc.t(str(moves[3])),ALT_COST])
	list.append(["Shift ＋ 空格","翻滚腾跃",roundi(22*float(GameState.get_accessory_modifiers().roll_stam_mult))+8])
	return list


static func rows(data: Dictionary) -> Array:
	return core_rows(data) + advanced_rows(data)


static func hint(data: Dictionary) -> String:
	match str(data.get("subtype","")):
		"": return "在背包装备武器后，可在这里查看招式。"
		"shortbow": return "命中留下猎标，切近战追击。后跃射用 1 箭，蓄力追加最多 3 箭。"
		"longbow": return "满弦必暴并贯穿，轻点快射伤害较低。右键后撤拉开距离。"
		"crossbow": return "松开射出重矢，靠墙可钉住敌人。满蓄伤害 ×1.95，暴击率 +40%。"
		"matchlock": return "曳光弹可弹射两次。命中留下猎标与火药，切近战引爆。"
		"handcannon": return "贴近打满散射，右键震退脱身。" if uses_scatter(data) else "普攻落点爆破，右键改为扇射脱身。"
		"flail": return "右键拉回轻敌，借重敌突进。旋转 1.8 秒后无法走动。"
		"shield": return "盾击配剑打得更远，配刀叠流血，配钉头锤削韧。"
		"sword": return "迎击前按右键弹反，趁敌人眩晕反击。"
		"blade": return "连击叠加流血，末段叠两层。五层触发放血。"
		"dagger": return "右键侧闪绕背，背刺必暴。蓄力穿刺可穿过敌群。"
		"axe": return "右键踢开近敌。趁破绽追斩，敌人残血时用蓄力重劈。"
		"mace": return "右键架势抵抗击退。重击碎甲，趁破绽近战处决。"
		"spear": return "枪尖命中伤害与削韧更高。挑空后切远程追射。"
	return ""


static func shape_melee(m: Dictionary, move: String) -> void:
	var sub := str(m.subtype)
	m.move = move
	match move:
		UP:
			m.style = "sky_thrust" if sub in ["dagger","spear"] else "rise_cut"
			m.up_launch = sub not in ["axe","mace"]
			m.poise_dmg *= 1.55 if not m.up_launch else 1.1
			m.min_dot = 0.20 if sub == "spear" else -0.08
			m.reach += 8.0
			m.lunge = 0.0
		DASH:
			m.style = "rush_thrust" if sub in ["dagger","spear"] else "thrust"
			m.reach += 7.0
			m.lunge = 0.0
			m.poise_dmg *= 1.2
		CHORD:
			m.strike = WeaponVfx.strike_for(sub,true)
			m.dmg = roundi(float(m.dmg) * 1.20)
			m.reach *= 1.22
			m.style = "iaido" if sub in ["sword","blade","flail"] else "thrust"
			match sub:
				"sword","blade","flail": m.min_dot = -1.01
				"mace": m.up_launch = true
				"axe","spear":
					m.pen += 2
					m.armor_dmg *= 1.75
				"shield": m.kb *= 1.85
				"dagger": m.extra_bleed = 2
