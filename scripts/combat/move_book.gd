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
const CHORD_WINDOW := 0.055


static func form(sub: String) -> Array:
	return FORMS.get(sub, FORMS.sword)


static func cost(data: Dictionary, move := "") -> float:
	return maxf(5.0,float(data.get("stamina_cost",5.0))) + float(EXTRA_COST.get(move,0.0))


static func reach(data: Dictionary) -> float:
	return float(data.get("reach",42.0)) + float(form(str(data.get("subtype","")))[6])


static func rows(data: Dictionary) -> Array:
	var roll := ["Shift　/　Shift ＋ 空格","翻滚　/　翻滚腾跃",roundi(22*float(GameState.get_accessory_modifiers().roll_stam_mult))]
	if data.is_empty():
		return [["空格","跳跃",0],["W / ↑","攀绳",0],["F","钩爪",6],roll]
	var sub := str(data.get("subtype","sword"))
	var f := form(sub)
	var melee: bool = data.get("wtype","melee") == "melee"
	var list := [
		["左键连按","%d 段连击" % WeaponBehaviors.combo_max_steps(sub) if melee else "瞄准射击",cost(data)],
		["双击 A / D ＋ 按住左键",f[0],cost(data,DASH)],
		["W / ↑ ＋ 左键",f[1],cost(data,UP)],
		["空格起跳 ＋ 左键",f[2],cost(data)],
		["空中 S / ↓ ＋ 左键","俯冲坠击" if sub in ["axe","spear","flail","mace"] else "下劈反弹",cost(data)] if melee else ["R","换弹 · 把握时机快速装填",0],
		["右键　/　方向 ＋ 右键",str(f[3]) + "　/　移步施放",12],
		["左键 ＋ 右键",f[4],cost(data,CHORD)],
		["F 挂钩后 ＋ 左键","飞索突袭" if melee else "悬吊 / 脱身射击",cost(data)],
		roll,
	]
	if sub in ["shortbow","longbow","handcannon","flail","shield","crossbow"]:
		list[5][0] = "按住右键瞄准，松开" if sub == "crossbow" else "右键"
		list[5][1] = {"shield":"盾击推进 · 联动另一手","flail":"拉回轻敌 · 借重敌突进","crossbow":"重矢 · 满蓄伤害与暴击提升"}.get(sub,f[3])
	if not melee: list[4][1] = "补充" + str({"shortbow":"箭矢","longbow":"箭矢","crossbow":"弩矢"}.get(sub,"枪弹")) + " · 把握时机快速装填"
	if f[5] != "":
		var price := str(roundi(CHARGE_COST)) if sub == "longbow" else "+%d" % roundi(CHARGE_COST)
		if sub == "flail": price = "4 / 次"
		if sub == "shield": price = "7 / 秒"
		list.insert(2,["按住左键 %.2f 秒" % WeaponBehaviors.charge_threshold(sub),f[5],price])
	return list


static func hint(data: Dictionary) -> String:
	match str(data.get("subtype","")):
		"": return "当前手中没有武器。在背包装备武器后，可在这里查看招式。"
		"shortbow": return "后跃射消耗 1 支箭，三连射逐支消耗。可在铁匠铺的「弹药与镐」补充。"
		"longbow": return "后撤射击可贯穿敌人。长弓和短弓共用箭矢，按 R 补箭。"
		"crossbow": return "右键蓄瞄 %.2f 秒，满蓄伤害 ×1.95，暴击率 +40%%。松开消耗 1 支弩矢。" % PlayerSide.SIGHT_FULL
		"matchlock": return "曳光弹可在岩壁间弹射两次。命中会标记敌人，切换近战可引爆火药。"
		"handcannon": return "右键消耗 1 发，向前扇形击退并后撤。下落时向下射击可缓冲。"
		"flail": return "转速越快，走得越慢。1.8 秒后无法走动，体力耗尽时停转。松开可重新起招。"
		"shield": return "盾击搭配剑可打得更远，配刀造成流血，配钉锤削韧。X 切换主副手。"
	return "连段逐击结算，＋为追加消耗。蓄力半速，停手 %.2f 秒后基础恢复 %d 点 / 秒。" % [REST_DELAY,roundi(REST_RATE)]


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
