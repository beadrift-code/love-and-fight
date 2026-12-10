class_name GearCraft
extends RefCounted
## Workshop and mine loot draw from the same physical parts and engraving pools.

const ROLLABLE := ["weapon", "helmet", "armor", "legs"]
const SOCKETS := {
	"melee": ["grip", "edge", "guard"], "bow": ["string", "sight", "rail"],
	"gun": ["muzzle", "breech", "stock"], "magic": ["grip", "edge", "guard"]
}
const SLOT_NAMES := {"grip":"握柄", "edge":"铭文", "guard":"护手", "string":"弓弦", "sight":"瞄具", "rail":"箭槽",
	"muzzle":"枪口", "breech":"膛室", "stock":"枪托"}
# name, slot, rarity, weight, base sale, effect, actual stat bonuses
const PARTS := {
	"mod_lead_pommel": ["铅芯配重球","grip",2,0.32,48,"削韧 +25%",{"poise":25}],
	"mod_silver_wrap": ["银丝缠柄","grip",3,0.12,78,"攻速 +12%",{"speed":12}],
	"mod_blood_groove": ["猩红血槽","edge",5,0.18,230,"命中追加一层流血",{"bleed":1}],
	"mod_venom_oil": ["淬毒油膏","edge",4,0.09,124,"命中使目标中毒 4 秒",{"poison":4}],
	"mod_crescent_guard": ["月牙护手","guard",3,0.2,86,"暴击 +8%",{"crit":8}],
	"mod_shadow_string": ["织影蛛丝弦","string",3,0.06,92,"噪音 −25% · 弹速 +20%",{"quiet":25,"velocity":20}],
	"mod_amethyst_lens": ["紫晶单片镜","sight",5,0.15,245,"暴击 +15%",{"crit":15}],
	"mod_twin_pulley": ["双发滑轮","rail",4,0.22,138,"射速 +18%",{"speed":18}],
	"mod_brass_shroud": ["哑铜消声罩","muzzle",3,0.28,112,"噪音 −55%",{"quiet":55}],
	"mod_silver_bore": ["淬银刻槽膛管","breech",5,0.35,260,"穿甲 +1",{"pen":1}],
	"mod_rotary_mag": ["快装转轮弹仓","breech",4,0.30,158,"弹仓容量 +50%",{"mag":50}],
	"mod_walnut_stock": ["缓冲胡桃木托","stock",4,0.24,132,"开火后坐力 −35%",{"recoil":35}]
}
# name, display format, strongest roll. Percent values stay integral in saves.
const AFFIX := {
	"light":["轻量化","自重 −%d%%",20], "polish":["精磨","伤害 +%d%%",10],
	"quick":["快手","装填速度 +%d%%",15], "reinforce":["加固","耐久上限 +%d%%",25],
	"hush":["静音","攻击噪音 −%d%%",25], "falcon":["猎鹰","空射与下坠攻击伤害 +%d%%",25],
	"tether":["飞索","钩爪突袭／脱钩首击必暴",1], "breaker":["碎甲","破甲 +%d%% · 削韧 +20%%",35],
	"switch":["瞬切","追击伤害 +%d%% · 冷却减半",20], "feast":["嗜血","处决回血 %d%% · 耐力 +30",12],
	"stride":["轻步","移动速度 +%d%%",8], "padding":["衬垫","受击减伤 +%d%%",6],
	"vigor":["健体","生命上限 +%d",12], "tempered":["韧钢","本件磨损 −%d%%",24],
	"moon":["旧月回响","暴击有 %d%% 机会回弹或激发月刃",35],
	"powder":["火药狂潮","黑火药爆径 +%d%% · 连锁点燃",50],
	"ward":["不屈壁垒","每局一次锁血震退",1],
	"eclipse":["蚀月回响","暴击有 %d%% 机会回弹或激发月刃",50],
	"cinder":["烬潮连锁","黑火药爆径 +%d%% · 灼烧 5 秒",75],
	"oath":["殉誓壁垒","每局一次锁血震退，护身 1.5 秒",1]
}
const TRAIT_MARK := {"light":"feather","polish":"crit","quick":"reload","reinforce":"block","hush":"patrol",
	"falcon":"airborne","tether":"hook","breaker":"shatter","switch":"swap","feast":"heal",
	"stride":"feather","padding":"block","vigor":"heal","tempered":"ward","moon":"combo",
	"powder":"powder","ward":"ward","eclipse":"combo","cinder":"blast","oath":"ward"}
const FORBIDDEN := {"moon":"eclipse","powder":"cinder","ward":"oath"}
const SEAL_EFFECT := {"eclipse":"moon","cinder":"powder","oath":"ward"}
const QUALITY_SCALE := [1.0, 1.0, 1.22, 1.52, 1.90, 2.50, 3.25]

static func build_parts() -> Dictionary:
	var out := {}
	for id: String in PARTS:
		var p: Array = PARTS[id]
		out[id] = {"id":id, "name":p[0], "cat":"mod", "slot":p[1], "rarity":p[2], "weight":p[3],
			"w":1, "h":1, "max_stack":1, "sell_value":p[4], "price":int(p[4])*2, "desc":p[5],
			"icon":"res://assets/sprites/items/%s.png" % id}
	return out


static func sockets_for(data: Dictionary) -> Array:
	if data.get("cat") != "weapon": return []
	var family := "melee"
	if data.get("wtype") == "magic": family = "magic"
	elif data.get("wtype") == "ranged": family = "gun" if data.get("subtype") in ["matchlock","handcannon"] else "bow"
	return SOCKETS[family].slice(0, ceili(clampi(int(data.get("rarity",1)),1,6) / 2.0))


static func roll_grade(rng: RandomNumberGenerator, depth: int, source: String, blood_moon: bool) -> int:
	var chance := rng.randf()
	if depth >= 3 and (blood_moon or source == "boss_room") and chance < 0.008: return 6
	if source in ["boss_room", "boss"]: return 5 if chance < 0.48 else 4
	if source in ["locked_safe", "locked_vault", "puzzle_vault", "mini"]:
		if depth >= 3 and chance < 0.13: return 5
		return 4 if chance < 0.72 else 3
	if depth >= 2 or source in ["elite","high"]:
		if depth >= 2 and chance < 0.12: return 4
		return 3 if chance < 0.68 else 2
	return 2 if chance < 0.76 else 1


static func roll_affixes(data: Dictionary, grade: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if grade <= 1 or data.get("cat") not in ROLLABLE: return out
	var weapon: bool = data.get("cat") == "weapon"
	var melee: bool = data.get("wtype") == "melee"
	var ranged: bool = data.get("wtype") == "ranged"
	var base: Array = ["light","polish","hush"] if weapon else ["light","reinforce"]
	if ranged: base.append("quick")
	elif weapon and not melee: base.erase("hush")
	var advanced: Array = ["breaker","switch","tether"] if weapon else ["stride","padding","vigor","tempered"]
	if melee or ranged: advanced.append("falcon")
	if melee: advanced.append("feast")
	var seal: Array = ["moon"] if weapon else ["ward"]
	if melee or data.get("subtype") in ["matchlock","handcannon"]: seal.append("powder")
	if grade in [2,3]: _pick_affix(base, out, grade, rng)
	if grade >= 3: _pick_affix(advanced, out, grade, rng)
	if grade >= 4: _pick_affix(advanced, out, grade, rng)
	if grade == 6:
		for i in seal.size(): seal[i] = FORBIDDEN[seal[i]]
	if grade >= 5: _pick_affix(seal, out, grade, rng)
	return out


static func _pick_affix(pool: Array, out: Array[Dictionary], grade: int, rng: RandomNumberGenerator) -> void:
	var id: String = pool.pop_at(rng.randi_range(0, pool.size()-1))
	var top: int = AFFIX[id][2]
	var value := top if grade == 6 or id in ["moon","powder","ward"] else rng.randi_range(ceili(top * 0.70), top)
	out.append({"id":id, "value":value})


static func affix_text(affix: Dictionary, grade: int) -> String:
	var id: String = affix.id
	var spec: Array = AFFIX[id]
	var detail: String = spec[1]
	if "%d" in detail: detail = detail % int(affix.value)
	var prefix := "禁刻·" if grade == 6 and SEAL_EFFECT.has(id) else ""
	return "%s%s　%s" % [prefix, spec[0], detail]


static func roll_part(rng: RandomNumberGenerator, depth: int, max_grade := 5) -> String:
	var cap := 5 if rng.randf() < [0.025,0.075,0.16][clampi(depth-1,0,2)] else mini(4, depth+2)
	cap = mini(cap,max_grade)
	var pool := []
	for id: String in PARTS:
		var rarity: int = PARTS[id][2]
		if (cap == 5 and rarity == 5) or (cap < 5 and rarity <= cap): pool.append(id)
	return pool[rng.randi_range(0,pool.size()-1)]


static func legacy_part(old: String, data: Dictionary) -> String:
	var ranged: bool = data.get("wtype") == "ranged"
	var bow: bool = ranged and data.get("subtype") not in ["matchlock","handcannon"]
	match old:
		"silencer": return "mod_shadow_string" if bow else "mod_brass_shroud"
		"ext_mag":
			if not ranged: return "mod_silver_wrap"
			return "mod_twin_pulley" if bow else "mod_rotary_mag"
		"ap_barrel": return "mod_silver_bore"
		"vamp_rune": return "mod_amethyst_lens" if bow else "mod_blood_groove"
	return ""

