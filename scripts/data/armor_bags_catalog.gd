class_name ArmorBagsCatalog
extends RefCounted
## 六档各五顶头盔、七件胸甲、五件腿甲。部位决定槽位，结构决定防护，纹章决定特性。
## + 6 阶背包 (T1~T6：容量网格与负重上限逐级成长)
## + 6 阶装备袋/战术胸挂 (T1~T6：决定弹药/医疗快捷格容量与换弹/打药提速)


const EQUIPMENT_ART := preload("res://scripts/data/equipment_art.json")

# 6 阶标准护甲基准耐久与三件套生命上限曲线（头/胸/腿合计: +17/+35/+58/+82/+108/+140）
const HELM_STD_DUR: Dictionary = {1: 35.0, 2: 50.0, 3: 70.0, 4: 95.0, 5: 125.0, 6: 160.0}
const CHEST_STD_DUR: Dictionary = {1: 45.0, 2: 65.0, 3: 90.0, 4: 120.0, 5: 155.0, 6: 200.0}
const HELM_STD_HP: Dictionary = {1: 4, 2: 8, 3: 13, 4: 18, 5: 24, 6: 32}
const CHEST_STD_HP: Dictionary = {1: 9, 2: 19, 3: 32, 4: 46, 5: 60, 6: 76}

const LINES := preload("res://scripts/data/armor_lines.json")
const CUT_NAMES := {"light":"轻甲","medium":"中甲","heavy":"重甲"}
const CUT_NOTES := {
	"light":"移速 +4% · 翻滚冷却 −15% · 受击退 +15%",
	"medium":"胸甲磨损 −20%",
	"heavy":"移速 −7% · 翻滚冷却 +12% · 受击退 −50%",
}
const TRAITS := {
	"explorer":"探矿","blood":"血契","holy":"神圣","hunter":"猎手",
	"guard":"守卫","shadow":"暗影","crafts":"工匠"
}
const TRAIT_NOTES := {
	"explorer":"负重 +4kg · 搜查用时 −18%",
	"blood":"吸血 +3% · 药品治疗 −15%",
	"holy":"免疫骨折与流血",
	"hunter":"暴击率 +4%",
	"guard":"受击退 −25% · 胸甲磨损 −10%",
	"shadow":"攻击噪声 −30% · 翻滚无敌 +0.04秒",
	"crafts":"维修费 −15% · 采矿效率 +12%",
}
const DURABILITY := {"light":0.85,"medium":1.0,"heavy":1.15}
const REPAIR := {"light":0.80,"medium":1.0,"heavy":1.2}
const RESONANCE := "两件 · 受击磨损 −5% · 三件 · 移速再 +2%"

const ARMOR_TIER_LORE: Dictionary = {
	1: "矿镇流民与老矿工缝补的粗制防具，聊胜于无。",
	2: "边境守备队的制式护具，足以挡下浅层利爪与碎石。",
	3: "猎魔公会配发的淬银护甲，兼顾中层穿行与防护。",
	4: "教会异端审判庭的冷硬铁甲，沉重却极其可靠。",
	5: "古堡血族与地底龙裔遗留的珍罕战甲。",
	6: "封渊骑士团最高规制的原初护具，历经三百年仍未朽坏。",
}


static func _piece(entry: Dictionary) -> Dictionary:
	var tier := int(entry.tier)
	var cut: String = entry.cut
	var trait_id: String = entry.trait
	var slot: String = entry.slot
	var chest := slot == "armor"
	var base := int(CHEST_STD_DUR[tier] if chest else HELM_STD_DUR[tier])
	var protection := clampi(tier + int(cut=="heavy") - int(cut=="light"),1,6)
	var ability: String = TRAIT_NOTES[trait_id] if chest else RESONANCE
	var label := "%s · %s" % [CUT_NAMES[cut],TRAITS[trait_id]]
	var d := {
		"id":entry.id, "name":entry.name, "cat":slot, "rarity":tier, "req_rep":ceili(tier/2.0),
		"w":3 if chest else 2, "h":2 if slot=="helmet" else 3, "max_stack":1,
		"weight":float(entry.weight), "price":int(entry.price), "sell_value":roundi(entry.price*.46),
		"armor_class":protection, "max_durability":roundf(base*DURABILITY[cut]),
		"hp_bonus":CHEST_STD_HP[tier] if chest else HELM_STD_HP[tier],
		"icon":"res://assets/sprites/items/%s.png" % entry.id,
		"cut":cut, "trait":trait_id, "cut_note":label+" · "+ability,
		"desc":label+" · "+ability+"\n"+str(entry.get("lore",ARMOR_TIER_LORE[tier]))
	}
	if slot=="helmet": d.light_bonus = float(entry.light)
	if slot=="legs": d.speed_bonus = float(entry.speed)
	if entry.has("dyes"):
		var colors: Array[Color] = []
		for dye in entry.dyes.split(" "): colors.append(Color(dye))
		d.dyes = colors
	if entry.has("row"):
		d.guild_row = int(entry.row)
	else:
		d.legacy_durability = base
	return d


static func build_all() -> Dictionary:
	var items: Dictionary = {}
	for entry: Dictionary in LINES.data:
		items[entry.id] = _piece(entry)
	var list: Array[Dictionary] = [
		# ==================== 6 阶背包 (BACKPACKS, T1~T6) ====================
		{
			"id": "bag_t1_satchel", "name": "旧帆布挎包", "cat": "bag", "rarity": 1, "req_rep": 1,
			"w": 3, "h": 3, "max_stack": 1, "weight": 0.9, "price": 70, "sell_value": 30,
			"grid_cols": 4, "grid_rows": 4, "carry_bonus": 0.0,
			"icon": "res://assets/sprites/items/ico_bag_t1.png",
			"desc": "容量 4×4（16 格） · 负重上限 +0 kg\n矿镇最常见的粗布挎包，缝线磨得发白。"
		},
		{
			"id": "bag_delver", "name": "矿工帆布行囊", "cat": "bag", "rarity": 2, "req_rep": 1,
			"w": 3, "h": 3, "max_stack": 1, "weight": 1.5, "price": 160, "sell_value": 72,
			"grid_cols": 6, "grid_rows": 5, "carry_bonus": 4.0,
			"icon": "res://assets/sprites/items/ico_bag_t2.png",
			"desc": "容量 6×5（30 格） · 负重上限 +4 kg\n加厚蜡布底衬，背矿石也不易磨破。"
		},
		{
			"id": "bag_t3_tactical", "name": "勘探员背囊", "cat": "bag", "rarity": 3, "req_rep": 1,
			"w": 3, "h": 3, "max_stack": 1, "weight": 2.0, "price": 310, "sell_value": 140,
			"grid_cols": 7, "grid_rows": 5, "carry_bonus": 8.0,
			"icon": "res://assets/sprites/items/ico_bag_t3.png",
			"desc": "容量 7×5（35 格） · 负重上限 +8 kg\n北境测绘队制式皮背囊，内侧有黄铜扣件。"
		},
		{
			"id": "bag_darkmoon", "name": "灰鸦远行皮囊", "cat": "bag", "rarity": 4, "req_rep": 2,
			"w": 3, "h": 3, "max_stack": 1, "weight": 2.6, "price": 480, "sell_value": 220,
			"grid_cols": 8, "grid_rows": 6, "carry_bonus": 13.0,
			"icon": "res://assets/sprites/items/ico_bag_t4.png",
			"desc": "容量 8×6（48 格） · 负重上限 +13 kg\n露娜在袋口缝了块布条。上头写着「回家要带的」，底下只填了你的名字。"
		},
		{
			"id": "bag_abyss_expedition", "name": "地底勘探重囊", "cat": "bag", "rarity": 5, "req_rep": 3,
			"w": 3, "h": 3, "max_stack": 1, "weight": 3.2, "price": 860, "sell_value": 410,
			"grid_cols": 9, "grid_rows": 7, "carry_bonus": 19.0,
			"icon": "res://assets/sprites/items/ico_bag_t5.png",
			"desc": "容量 9×7（63 格） · 负重上限 +19 kg\n带铁木背架的重型远征囊，专为深层搬运打造。"
		},
		{
			"id": "bag_t6_void_pack", "name": "织影秘囊", "cat": "bag", "rarity": 6, "req_rep": 3,
			"w": 3, "h": 3, "max_stack": 1, "weight": 2.5, "price": 1460, "sell_value": 720,
			"grid_cols": 10, "grid_rows": 7, "carry_bonus": 28.0,
			"icon": "res://assets/sprites/items/ico_bag_t6.png",
			"desc": "容量 10×7（70 格） · 负重上限 +28 kg\n内衬缝有微弱空间折纹的传世皮囊。"
		},

		# ==================== 6 阶随身胸带 / 弹药袋 (RIGS, T1~T6) ====================
		{
			"id": "rig_scout", "name": "猎手皮弹带", "cat": "rig", "rarity": 1, "req_rep": 1,
			"w": 3, "h": 2, "max_stack": 1, "weight": 1.0, "price": 100, "sell_value": 45,
			"grid_cols": 3, "grid_rows": 2, "reload_bonus": 0.10, "med_speed_bonus": 0.05,
			"icon": "res://assets/sprites/items/ico_rig_t1.png",
			"desc": "快取 3×2（6 格） · 换弹 +10% · 用药 +5%"
		},
		{
			"id": "rig_t2_bandolier", "name": "矿工多囊腰带", "cat": "rig", "rarity": 2, "req_rep": 1,
			"w": 3, "h": 2, "max_stack": 1, "weight": 1.4, "price": 200, "sell_value": 92,
			"grid_cols": 4, "grid_rows": 2, "reload_bonus": 0.18, "med_speed_bonus": 0.10,
			"icon": "res://assets/sprites/items/ico_rig_t2.png",
			"desc": "快取 4×2（8 格） · 换弹 +18% · 用药 +10%"
		},
		{
			"id": "rig_hunter", "name": "巡夜多囊装备袋", "cat": "rig", "rarity": 3, "req_rep": 2,
			"w": 3, "h": 2, "max_stack": 1, "weight": 1.8, "price": 340, "sell_value": 155,
			"grid_cols": 4, "grid_rows": 3, "reload_bonus": 0.25, "med_speed_bonus": 0.16,
			"icon": "res://assets/sprites/items/ico_rig_t3.png",
			"desc": "快取 4×3（12 格） · 换弹 +25% · 用药 +16%"
		},
		{
			"id": "rig_t4_commando", "name": "审判官装备袋", "cat": "rig", "rarity": 4, "req_rep": 2,
			"w": 3, "h": 2, "max_stack": 1, "weight": 2.1, "price": 520, "sell_value": 240,
			"grid_cols": 5, "grid_rows": 3, "reload_bonus": 0.32, "med_speed_bonus": 0.22,
			"icon": "res://assets/sprites/items/ico_rig_t4.png",
			"desc": "快取 5×3（15 格） · 换弹 +32% · 用药 +22%"
		},
		{
			"id": "rig_abyss_tactical", "name": "勘探弹药装备袋", "cat": "rig", "rarity": 5, "req_rep": 3,
			"w": 3, "h": 2, "max_stack": 1, "weight": 2.4, "price": 760, "sell_value": 360,
			"grid_cols": 6, "grid_rows": 3, "reload_bonus": 0.40, "med_speed_bonus": 0.28,
			"icon": "res://assets/sprites/items/ico_rig_t5.png",
			"desc": "快取 6×3（18 格） · 换弹 +40% · 用药 +28%"
		},
		{
			"id": "rig_t6_sovereign", "name": "封渊军械装备袋", "cat": "rig", "rarity": 6, "req_rep": 3,
			"w": 3, "h": 2, "max_stack": 1, "weight": 2.2, "price": 1280, "sell_value": 620,
			"grid_cols": 6, "grid_rows": 4, "reload_bonus": 0.50, "med_speed_bonus": 0.36,
			"icon": "res://assets/sprites/items/ico_rig_t6.png",
			"desc": "快取 6×4（24 格） · 换弹 +50% · 用药 +36%"
		},
	]
	for d in list:
		items[str(d["id"])] = d
	var wear: Dictionary = EQUIPMENT_ART.data.wear
	for slot in wear:
		var cuts: Array = wear[slot]
		for row in cuts.size():
			var id: String = cuts[row]
			items[id]["wear_row"] = row
			items[id]["icon"] = "res://assets/sprites/items/%s.png" % id
	return items
