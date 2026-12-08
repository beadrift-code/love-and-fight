class_name ArmorBagsCatalog
extends RefCounted
## 36 件 6 阶护甲（12 头盔 / 12 胸甲 / 12 腿甲，覆盖 T1~T6）
## + 6 阶背包 (T1~T6：容量网格与负重上限逐级成长)
## + 6 阶装备袋/战术胸挂 (T1~T6：决定弹药/医疗快捷格容量与换弹/打药提速)


const EQUIPMENT_ART := preload("res://scripts/data/equipment_art.json")

# 6 阶标准护甲基准耐久与三件套生命上限曲线（头/胸/腿合计: +25/+55/+95/+145/+210/+290）
const HELM_STD_DUR: Dictionary = {1: 35.0, 2: 50.0, 3: 70.0, 4: 95.0, 5: 125.0, 6: 160.0}
const CHEST_STD_DUR: Dictionary = {1: 45.0, 2: 65.0, 3: 90.0, 4: 120.0, 5: 155.0, 6: 200.0}
const LEGS_STD_DUR: Dictionary = {1: 35.0, 2: 50.0, 3: 70.0, 4: 95.0, 5: 125.0, 6: 160.0}
const HELM_STD_HP: Dictionary = {1: 5, 2: 12, 3: 22, 4: 34, 5: 50, 6: 70}
const CHEST_STD_HP: Dictionary = {1: 14, 2: 30, 3: 52, 4: 80, 5: 115, 6: 160}
const LEGS_STD_HP: Dictionary = {1: 6, 2: 13, 3: 21, 4: 31, 5: 45, 6: 60}


const ARMOR_TIER_LORE: Dictionary = {
	1: "矿镇流民与老矿工缝补的粗制防具，聊胜于无。",
	2: "边境守备队的制式护具，足以挡下浅层利爪与碎石。",
	3: "猎魔公会配发的淬银护甲，兼顾中层穿行与防护。",
	4: "教会异端审判庭的冷硬铁甲，沉重却极其可靠。",
	5: "古堡血族与地底龙裔遗留的珍罕战甲。",
	6: "封渊骑士团最高规制的原初重甲，历经三百年仍未朽坏。",
}


static func _helm(id: String, name: String, tier: int, weight: float, price: int,
		_dur: float, light_b: float, _hp_b: int, note: String) -> Dictionary:
	var req_rep: int = 1 if tier <= 2 else (2 if tier <= 4 else 3)
	var dur: float = float(HELM_STD_DUR[clampi(tier, 1, 6)])
	var hp_b: int = int(HELM_STD_HP[clampi(tier, 1, 6)])
	return {
		"id": id, "name": name, "cat": "helmet", "rarity": tier, "req_rep": req_rep,
		"w": 2, "h": 2, "max_stack": 1, "weight": weight,
		"price": price, "sell_value": int(round(float(price) * 0.46)),
		"armor_class": tier, "max_durability": dur, "light_bonus": light_b, "hp_bonus": hp_b,
		"icon": "res://assets/sprites/items/ico_helmet_t%d.png" % tier,
		"desc": "防护 %d 级 · 耐久 %.0f · 生命 +%d · %s\n%s" % [tier, dur, hp_b, note, str(ARMOR_TIER_LORE.get(tier, ""))]
	}


static func _chest(id: String, name: String, tier: int, weight: float, price: int,
		_dur: float, _hp_b: int, note: String) -> Dictionary:
	var req_rep: int = 1 if tier <= 2 else (2 if tier <= 4 else 3)
	var dur: float = float(CHEST_STD_DUR[clampi(tier, 1, 6)])
	var hp_b: int = int(CHEST_STD_HP[clampi(tier, 1, 6)])
	return {
		"id": id, "name": name, "cat": "armor", "rarity": tier, "req_rep": req_rep,
		"w": 3, "h": 3, "max_stack": 1, "weight": weight,
		"price": price, "sell_value": int(round(float(price) * 0.46)),
		"armor_class": tier, "max_durability": dur, "hp_bonus": hp_b,
		"icon": "res://assets/sprites/items/ico_armor_t%d.png" % tier,
		"desc": "防护 %d 级 · 耐久 %.0f · 生命 +%d · %s\n%s" % [tier, dur, hp_b, note, str(ARMOR_TIER_LORE.get(tier, ""))]
	}


static func _legs(id: String, name: String, tier: int, weight: float, price: int,
		_dur: float, _hp_b: int, spd_b: float, note: String) -> Dictionary:
	var req_rep: int = 1 if tier <= 2 else (2 if tier <= 4 else 3)
	var dur: float = float(LEGS_STD_DUR[clampi(tier, 1, 6)])
	var hp_b: int = int(LEGS_STD_HP[clampi(tier, 1, 6)])
	var spd_txt: String = (" · 移速 +%d%%" % int(round(spd_b * 100.0))) if spd_b > 0.0 else ""
	return {
		"id": id, "name": name, "cat": "legs", "rarity": tier, "req_rep": req_rep,
		"w": 2, "h": 3, "max_stack": 1, "weight": weight,
		"price": price, "sell_value": int(round(float(price) * 0.46)),
		"armor_class": tier, "max_durability": dur, "hp_bonus": hp_b, "speed_bonus": spd_b,
		"icon": "res://assets/sprites/items/ico_legs_t%d.png" % tier,
		"desc": "防护 %d 级 · 耐久 %.0f · 生命 +%d%s · %s\n%s" % [tier, dur, hp_b, spd_txt, note, str(ARMOR_TIER_LORE.get(tier, ""))]
	}


static func build_all() -> Dictionary:
	var items: Dictionary = {}
	var list: Array[Dictionary] = [
		# ==================== 头盔 (HELMETS, 12 pieces: T1~T6 ×2) ====================
		_helm("helm_leather", "夜行皮帽", 1, 1.0, 95, 35.0, 0.0, 0, "轻便基础头部防护"),
		_helm("helm_t1_miner", "矿工铜灯帽", 1, 1.3, 120, 38.0, 0.25, 5, "自带浅层探照头灯"),
		_helm("helm_t2_steel", "铁卫钢盔", 2, 1.9, 190, 52.0, 0.10, 10, "均衡防弹黑铁盔"),
		_helm("helm_t2_hood", "暗影猎手兜帽", 2, 1.2, 210, 48.0, 0.20, 8, "超轻静音视野帽"),
		_helm("helm_iron_sallet", "矿灯黑铁头盔", 3, 2.4, 290, 70.0, 0.45, 15, "自带强光矿灯头盔"),
		_helm("helm_t3_bone", "骸骨骑士面甲", 3, 2.6, 330, 78.0, 0.15, 20, "高耐久重型护面"),
		_helm("helm_t4_inquisitor", "审判官铁面盔", 4, 3.0, 490, 95.0, 0.35, 25, "带活动护面的重盔"),
		_helm("helm_t4_mithril", "秘银星月冠", 4, 2.2, 530, 88.0, 0.60, 22, "轻量化夜视秘银盔"),
		_helm("helm_abyss_crown", "暗月守护者冠盔", 5, 3.0, 720, 118.0, 0.75, 32, "冠檐嵌有夜视晶石"),
		_helm("helm_t5_dragon", "烬龙角战盔", 5, 3.6, 780, 130.0, 0.45, 40, "超高耐久重甲龙盔"),
		_helm("helm_t6_crimson", "绯红统帅神盔", 6, 3.4, 1180, 155.0, 0.85, 48, "护面铆着绯红军徽"),
		_helm("helm_t6_void", "虚空圣殿冠", 6, 2.8, 1260, 145.0, 1.05, 42, "冠环上的晶片照亮四周"),

		# ==================== 胸甲 (BODY ARMORS, 12 pieces: T1~T6 ×2) ====================
		_chest("arm_t1_padded", "粗布绗缝棉甲", 1, 2.4, 85, 40.0, 12, "入门轻甲，无负担"),
		_chest("arm_t1_leather", "矿工硬化皮甲", 1, 2.8, 110, 46.0, 18, "耐刮抗碎石皮甲"),
		_chest("arm_hunter_coat", "夜行猎人风衣", 2, 3.5, 180, 58.0, 25, "皮革翻领与蜡布长摆"),
		_chest("arm_t2_chain", "锁子铁环胸甲", 2, 4.4, 225, 68.0, 32, "高耐久防劈砍锁甲"),
		_chest("arm_t3_brigandine", "铆钉鳞片胸甲", 3, 5.2, 340, 82.0, 42, "铆钉将鳞片固定在衬里上"),
		_chest("arm_t3_spider", "秘银蛛丝软甲", 3, 3.6, 390, 76.0, 38, "细密的蛛丝夹层"),
		_chest("arm_inquisitor_plate", "审判官黑铁胸甲", 4, 6.5, 510, 102.0, 55, "硬扛骨矛与暗影波"),
		_chest("arm_t4_bloodcoat", "血族伯爵礼装铠", 4, 5.4, 570, 96.0, 62, "礼服下藏着贴身甲片"),
		_chest("arm_t5_obsidian", "黑曜石堡垒重铠", 5, 7.8, 840, 132.0, 78, "黑曜胸板厚重耐磨"),
		_chest("arm_t5_astral", "星界秘银圣铠", 5, 5.8, 900, 122.0, 72, "秘银细环减轻肩部负担"),
		_chest("arm_crimson_aegis", "绯红神盾重甲", 6, 8.5, 1280, 158.0, 95, "盾纹重叠处用双层胸板加固"),
		_chest("arm_t6_sovereign", "暗月君王圣甲", 6, 7.0, 1380, 150.0, 105, "暗月纹章覆盖整块胸板"),

		# ==================== 腿甲 (LEGGINGS / GREAVES, 12 pieces: T1~T6 ×2) ====================
		_legs("legs_t1_cloth", "矿工帆布护腿", 1, 1.4, 75, 32.0, 8, 0.03, "轻快基础护腿"),
		_legs("legs_t1_leather", "硬化皮护胫", 1, 1.8, 95, 38.0, 12, 0.02, "防碎石割伤护腿"),
		_legs("legs_t2_iron", "黑铁片护腿", 2, 2.8, 175, 52.0, 18, 0.0, "黑铁片沿胫骨叠压"),
		_legs("legs_t2_scout", "游侠疾行护胫", 2, 1.9, 195, 46.0, 14, 0.06, "移速加成跑图护腿"),
		_legs("legs_t3_chain", "秘银锁链护腿", 3, 3.2, 300, 68.0, 26, 0.03, "膝后留有活动链节"),
		_legs("legs_t3_spider", "织影丝绸战裤", 3, 2.1, 340, 62.0, 22, 0.08, "丝绸贴身，便于疾行"),
		_legs("legs_t4_plate", "审判官板甲护腿", 4, 4.4, 470, 88.0, 38, 0.0, "板甲一直覆到靴面"),
		_legs("legs_t4_wind", "暗月御风护胫", 4, 2.8, 520, 80.0, 32, 0.10, "靴侧开缝方便迈步"),
		_legs("legs_t5_dragon", "烬龙鳞战靴护腿", 5, 5.0, 740, 112.0, 50, 0.04, "烬龙鳞片护住胫骨"),
		_legs("legs_t5_astral", "星界跃影护腿", 5, 3.2, 790, 102.0, 44, 0.12, "关节处的软衬便于大步跨越"),
		_legs("legs_t6_crimson", "绯红战神腿甲", 6, 5.2, 1140, 138.0, 65, 0.06, "宽厚的胫甲沿两侧包住小腿"),
		_legs("legs_t6_phantom", "瞬影虚空护胫", 6, 3.6, 1220, 128.0, 56, 0.15, "轻质护片随步伐滑动"),

		# ==================== 6 阶背包 (BACKPACKS, T1~T6) ====================
		{
			"id": "bag_t1_satchel", "name": "破旧帆布挎包 (4×4)", "cat": "bag", "rarity": 1, "req_rep": 1,
			"w": 3, "h": 3, "max_stack": 1, "weight": 0.9, "price": 70, "sell_value": 30,
			"grid_cols": 4, "grid_rows": 4, "carry_bonus": 0.0,
			"icon": "res://assets/sprites/items/ico_bag_t1.png",
			"desc": "背包 | 容量 4×4 (16格) · 负重上限 +0kg"
		},
		{
			"id": "bag_delver", "name": "矿工行囊 (6×5)", "cat": "bag", "rarity": 2, "req_rep": 1,
			"w": 3, "h": 3, "max_stack": 1, "weight": 1.5, "price": 160, "sell_value": 72,
			"grid_cols": 6, "grid_rows": 5, "carry_bonus": 4.0,
			"icon": "res://assets/sprites/items/ico_bag_t2.png",
			"desc": "背包 | 容量 6×5 (30格) · 负重上限 +4kg"
		},
		{
			"id": "bag_t3_tactical", "name": "探险家战术背包 (7×5)", "cat": "bag", "rarity": 3, "req_rep": 1,
			"w": 3, "h": 3, "max_stack": 1, "weight": 2.0, "price": 310, "sell_value": 140,
			"grid_cols": 7, "grid_rows": 5, "carry_bonus": 8.0,
			"icon": "res://assets/sprites/items/ico_bag_t3.png",
			"desc": "背包 | 容量 7×5 (35格) · 负重上限 +8kg"
		},
		{
			"id": "bag_darkmoon", "name": "暗月战术大包 (8×6)", "cat": "bag", "rarity": 4, "req_rep": 2,
			"w": 3, "h": 3, "max_stack": 1, "weight": 2.6, "price": 480, "sell_value": 220,
			"grid_cols": 8, "grid_rows": 6, "carry_bonus": 13.0,
			"icon": "res://assets/sprites/items/ico_bag_t4.png",
			"desc": "背包 | 容量 8×6 (48格) · 负重上限 +13kg"
		},
		{
			"id": "bag_abyss_expedition", "name": "深渊远征巨包 (9×7)", "cat": "bag", "rarity": 5, "req_rep": 3,
			"w": 3, "h": 3, "max_stack": 1, "weight": 3.2, "price": 860, "sell_value": 410,
			"grid_cols": 9, "grid_rows": 7, "carry_bonus": 19.0,
			"icon": "res://assets/sprites/items/ico_bag_t5.png",
			"desc": "背包 | 容量 9×7 (63格) · 负重上限 +19kg"
		},
		{
			"id": "bag_t6_void_pack", "name": "虚空次元行囊 (10×7)", "cat": "bag", "rarity": 6, "req_rep": 3,
			"w": 3, "h": 3, "max_stack": 1, "weight": 2.5, "price": 1460, "sell_value": 720,
			"grid_cols": 10, "grid_rows": 7, "carry_bonus": 28.0,
			"icon": "res://assets/sprites/items/ico_bag_t6.png",
			"desc": "背包 | 容量 10×7 (70格) · 负重上限 +28kg！"
		},

		# ==================== 6 阶装备袋 / 战术胸挂 (TACTICAL RIGS, T1~T6) ====================
		{
			"id": "rig_scout", "name": "轻型猎手装备袋 (3×2)", "cat": "rig", "rarity": 1, "req_rep": 1,
			"w": 3, "h": 2, "max_stack": 1, "weight": 1.0, "price": 100, "sell_value": 45,
			"grid_cols": 3, "grid_rows": 2, "reload_bonus": 0.10, "med_speed_bonus": 0.05,
			"icon": "res://assets/sprites/items/ico_rig_t1.png",
			"desc": "装备袋 | 3×2 (6格) 弹药/药品快取格 · 换弹+10% · 用药+5%"
		},
		{
			"id": "rig_t2_bandolier", "name": "矿工多囊弹药袋 (4×2)", "cat": "rig", "rarity": 2, "req_rep": 1,
			"w": 3, "h": 2, "max_stack": 1, "weight": 1.4, "price": 200, "sell_value": 92,
			"grid_cols": 4, "grid_rows": 2, "reload_bonus": 0.18, "med_speed_bonus": 0.10,
			"icon": "res://assets/sprites/items/ico_rig_t2.png",
			"desc": "装备袋 | 4×2 (8格) 弹药/药品快取格 · 换弹+18% · 用药+10%"
		},
		{
			"id": "rig_hunter", "name": "暗月战术装备袋 (4×3)", "cat": "rig", "rarity": 3, "req_rep": 2,
			"w": 3, "h": 2, "max_stack": 1, "weight": 1.8, "price": 340, "sell_value": 155,
			"grid_cols": 4, "grid_rows": 3, "reload_bonus": 0.25, "med_speed_bonus": 0.16,
			"icon": "res://assets/sprites/items/ico_rig_t3.png",
			"desc": "装备袋 | 4×3 (12格) 弹药/药品快取格 · 换弹+25% · 用药+16%"
		},
		{
			"id": "rig_t4_commando", "name": "审判官突击胸挂 (5×3)", "cat": "rig", "rarity": 4, "req_rep": 2,
			"w": 3, "h": 2, "max_stack": 1, "weight": 2.1, "price": 520, "sell_value": 240,
			"grid_cols": 5, "grid_rows": 3, "reload_bonus": 0.32, "med_speed_bonus": 0.22,
			"icon": "res://assets/sprites/items/ico_rig_t4.png",
			"desc": "装备袋 | 5×3 (15格) 弹药/药品快取格 · 换弹+32% · 用药+22%"
		},
		{
			"id": "rig_abyss_tactical", "name": "深渊远征弹挂 (6×3)", "cat": "rig", "rarity": 5, "req_rep": 3,
			"w": 3, "h": 2, "max_stack": 1, "weight": 2.4, "price": 760, "sell_value": 360,
			"grid_cols": 6, "grid_rows": 3, "reload_bonus": 0.40, "med_speed_bonus": 0.28,
			"icon": "res://assets/sprites/items/ico_rig_t5.png",
			"desc": "装备袋 | 6×3 (18格) 弹药/药品快取格 · 换弹+40% · 用药+28%"
		},
		{
			"id": "rig_t6_sovereign", "name": "暗月军械弹挂 (6×4)", "cat": "rig", "rarity": 6, "req_rep": 3,
			"w": 3, "h": 2, "max_stack": 1, "weight": 2.2, "price": 1280, "sell_value": 620,
			"grid_cols": 6, "grid_rows": 4, "reload_bonus": 0.50, "med_speed_bonus": 0.36,
			"icon": "res://assets/sprites/items/ico_rig_t6.png",
			"desc": "装备袋 | 6×4 (24格) 海量弹药药品快取 · 换弹+50% · 用药+36%！"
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
