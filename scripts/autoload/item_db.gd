extends Node
## 物品、武器、矿镐、护甲、多格奇物、哥特家具与怪物娘全量数据表

const ITEMS: Dictionary = {
	# ==================== PICKAXES (1x2) ====================
	"pick_copper": {
		"id": "pick_copper", "name": "锈蚀铜镐", "cat": "pickaxe",
		"w": 1, "h": 2, "max_stack": 1, "price": 60, "sell_value": 25,
		"pick_power": 1, "mine_speed": 1.0, "noise": 56.0,
		"icon": "res://assets/sprites/items/pick_copper.png",
		"desc": "镐力 1：可挖掘泥土、松散岩层与浅层铜/铁矿脉。"
	},
	"pick_iron": {
		"id": "pick_iron", "name": "锻钢矿镐", "cat": "pickaxe",
		"w": 1, "h": 2, "max_stack": 1, "price": 240, "sell_value": 100,
		"pick_power": 2, "mine_speed": 1.45, "noise": 72.0,
		"icon": "res://assets/sprites/items/pick_iron.png",
		"desc": "镐力 2：可凿穿中层封锁地牢青砖、幽光菌岩与秘银矿！"
	},
	"pick_mithril": {
		"id": "pick_mithril", "name": "秘银符文镐", "cat": "pickaxe",
		"w": 1, "h": 2, "max_stack": 1, "price": 580, "sell_value": 260,
		"pick_power": 3, "mine_speed": 2.05, "noise": 64.0,
		"icon": "res://assets/sprites/items/pick_mithril.png",
		"desc": "镐力 3：可挖穿深渊黑曜石与血晶矿脉，低噪极速掘进。"
	},

	# ==================== WEAPONS (Multi-Cell Tarkov Sizes!) ====================
	"wpn_shortsword": {
		"id": "wpn_shortsword", "name": "猎魔银短剑", "cat": "weapon", "wtype": "melee",
		"w": 1, "h": 2, "max_stack": 1, "price": 90, "sell_value": 40,
		"damage": 18, "cooldown": 0.30, "reach": 38.0, "knockback": 150.0, "beam": false,
		"icon": "res://assets/sprites/items/wpn_shortsword.png",
		"desc": "占格 1×2 | 轻巧近战银刃，攻速迅捷并带击退。"
	},
	"wpn_bloodsword": {
		"id": "wpn_bloodsword", "name": "绯月魔剑", "cat": "weapon", "wtype": "melee",
		"w": 1, "h": 3, "max_stack": 1, "price": 460, "sell_value": 210,
		"damage": 32, "cooldown": 0.44, "reach": 48.0, "knockback": 210.0, "beam": true,
		"proj_speed": 310.0, "proj_color": "#e85d68",
		"icon": "res://assets/sprites/items/wpn_bloodsword.png",
		"desc": "占格 1×3 | 泰拉式剑气大剑！挥砍同时斩出一道绯红月牙剑气。"
	},
	"wpn_crossbow": {
		"id": "wpn_crossbow", "name": "暗月连弩", "cat": "weapon", "wtype": "ranged",
		"w": 2, "h": 1, "max_stack": 1, "price": 220, "sell_value": 95,
		"damage": 16, "cooldown": 0.24, "proj_speed": 420.0, "knockback": 90.0, "noise": 48.0,
		"proj_color": "#ded5d8",
		"icon": "res://assets/sprites/items/wpn_crossbow.png",
		"desc": "占格 2×1 | 低噪音高速连射劲弩，适合狭窄矿道点杀。"
	},
	"wpn_musket": {
		"id": "wpn_musket", "name": "黄铜燧发长铳", "cat": "weapon", "wtype": "ranged",
		"w": 3, "h": 1, "max_stack": 1, "price": 380, "sell_value": 170,
		"damage": 44, "cooldown": 0.68, "proj_speed": 560.0, "knockback": 240.0, "noise": 135.0,
		"proj_color": "#fae078",
		"icon": "res://assets/sprites/items/wpn_musket.png",
		"desc": "占格 3×1 | 高威力重型火枪，枪声会惊动邻近洞穴怪物。"
	},
	"wpn_astral_staff": {
		"id": "wpn_astral_staff", "name": "星界弹射法杖", "cat": "weapon", "wtype": "magic",
		"w": 1, "h": 3, "max_stack": 1, "price": 420, "sell_value": 190,
		"damage": 26, "cooldown": 0.38, "proj_speed": 290.0, "knockback": 110.0, "bounces": 4,
		"proj_color": "#cfa8f5",
		"icon": "res://assets/sprites/items/wpn_astral_staff.png",
		"desc": "占格 1×3 | 发射可在地下岩壁间连续反弹 4 次的星界秘法球！"
	},

	# ==================== ARMOR (2x2) ====================
	"arm_hunter_coat": {
		"id": "arm_hunter_coat", "name": "夜行猎人风衣", "cat": "armor",
		"w": 2, "h": 2, "max_stack": 1, "price": 180, "sell_value": 80,
		"hp_bonus": 25, "defense": 3,
		"icon": "res://assets/sprites/items/arm_hunter_coat.png",
		"desc": "占格 2×2 | 生命上限 +25，护甲减伤 +3。"
	},
	"arm_inquisitor_plate": {
		"id": "arm_inquisitor_plate", "name": "审判官黑铁胸甲", "cat": "armor",
		"w": 2, "h": 2, "max_stack": 1, "price": 480, "sell_value": 215,
		"hp_bonus": 65, "defense": 8,
		"icon": "res://assets/sprites/items/arm_inquisitor_plate.png",
		"desc": "占格 2×2 | 生命上限 +65，护甲减伤 +8。"
	},

	# ==================== TACTICAL MINING & CONSUMABLES (1x1 Stackable) ====================
	"item_torch": {
		"id": "item_torch", "name": "松脂火把", "cat": "tool",
		"w": 1, "h": 1, "max_stack": 50, "price": 6, "sell_value": 2,
		"icon": "res://assets/sprites/items/item_torch.png",
		"desc": "按 Q 或右键插在洞穴中永久照亮黑暗区域。"
	},
	"item_platform": {
		"id": "item_platform", "name": "矿道木平台", "cat": "tool",
		"w": 1, "h": 1, "max_stack": 50, "price": 5, "sell_value": 2,
		"icon": "res://assets/sprites/items/item_platform.png",
		"desc": "右键架设单向木平台：可从下方跳上，按 S+跳跃下穿。"
	},
	"item_bomb": {
		"id": "item_bomb", "name": "黑火药爆破弹", "cat": "tool",
		"w": 1, "h": 1, "max_stack": 10, "price": 38, "sell_value": 15,
		"icon": "res://assets/sprites/items/item_bomb.png",
		"desc": "按 G 投掷：可越级炸穿地牢青砖宝库并重创周围怪物（高噪音）！"
	},
	"pot_heal": {
		"id": "pot_heal", "name": "猩红愈合药剂", "cat": "consumable",
		"w": 1, "h": 1, "max_stack": 5, "price": 45, "sell_value": 20, "heal": 50,
		"icon": "res://assets/sprites/items/pot_heal.png",
		"desc": "按 H 饮用：立即恢复 50 点生命值。"
	},
	"pot_feather": {
		"id": "pot_feather", "name": "羽落疾行灵药", "cat": "consumable",
		"w": 1, "h": 1, "max_stack": 5, "price": 55, "sell_value": 24, "buff_feather": 45.0,
		"icon": "res://assets/sprites/items/pot_feather.png",
		"desc": "饮用后 45 秒内免疫摔落伤害并提升 20% 移速。"
	},

	# ==================== ORES & MULTI-CELL RELICS / GIFTS ====================
	"ore_copper": {
		"id": "ore_copper", "name": "粗铜矿石", "cat": "loot",
		"w": 1, "h": 1, "max_stack": 15, "price": 18, "sell_value": 14,
		"icon": "res://assets/sprites/items/ore_copper.png",
		"desc": "浅层荒废矿道产出的基础矿石。"
	},
	"ore_iron": {
		"id": "ore_iron", "name": "寒铁矿石", "cat": "loot",
		"w": 1, "h": 1, "max_stack": 15, "price": 32, "sell_value": 26,
		"icon": "res://assets/sprites/items/ore_iron.png",
		"desc": "质地坚密的黑铁矿，铁匠铺高价收购。"
	},
	"ore_mithril": {
		"id": "ore_mithril", "name": "幽光秘银矿", "cat": "loot",
		"w": 1, "h": 1, "max_stack": 12, "price": 68, "sell_value": 55,
		"icon": "res://assets/sprites/items/ore_mithril.png",
		"desc": "中层幽光菌窟产出的泛蓝秘银原矿。"
	},
	"ore_gold": {
		"id": "ore_gold", "name": "古脉金矿", "cat": "loot",
		"w": 1, "h": 1, "max_stack": 12, "price": 90, "sell_value": 75,
		"icon": "res://assets/sprites/items/ore_gold.png",
		"desc": "闪烁琥珀光泽的富金矿块。"
	},
	"ore_bloodstone": {
		"id": "ore_bloodstone", "name": "深渊血晶", "cat": "loot",
		"w": 1, "h": 1, "max_stack": 10, "price": 145, "sell_value": 120,
		"icon": "res://assets/sprites/items/ore_bloodstone.png",
		"desc": "深渊底层凝结的绯红晶石，亦可用于赠礼（+15 好感）。",
		"gift_affection": 15, "fav_girl": "vivian"
	},
	"gift_blood_wine": {
		"id": "gift_blood_wine", "name": "百年蔷薇血酿", "cat": "gift",
		"w": 1, "h": 2, "max_stack": 1, "price": 180, "sell_value": 140,
		"gift_affection": 35, "fav_girl": "vivian",
		"icon": "res://assets/sprites/items/gift_blood_wine.png",
		"desc": "占格 1×2 | 【薇薇安最爱礼物 +35 好感】地牢密室珍藏的古堡红酿。"
	},
	"gift_silk_amber": {
		"id": "gift_silk_amber", "name": "夜光星珀", "cat": "gift",
		"w": 1, "h": 1, "max_stack": 3, "price": 120, "sell_value": 95,
		"gift_affection": 20, "fav_girl": "any",
		"icon": "res://assets/sprites/items/gift_silk_amber.png",
		"desc": "占格 1×1 | 散发柔和星芒的奇物琥珀，所有怪物娘皆喜爱（+20 好感）。"
	},
	"relic_chalice": {
		"id": "relic_chalice", "name": "黄金祭礼圣爵", "cat": "loot",
		"w": 1, "h": 2, "max_stack": 1, "price": 220, "sell_value": 185,
		"icon": "res://assets/sprites/items/relic_chalice.png",
		"desc": "占格 1×2 | 镶嵌红宝石的古堡金杯，可按 R 旋转塞入背包缝隙。"
	},
	"relic_idol": {
		"id": "relic_idol", "name": "暗月古神金像", "cat": "loot",
		"w": 2, "h": 2, "max_stack": 1, "price": 420, "sell_value": 360,
		"icon": "res://assets/sprites/items/relic_idol.png",
		"desc": "占格 2×2 | 沉甸甸的纯金秘偶，刚好能塞进 2×2 安全箱带走！"
	},
	"relic_painting": {
		"id": "relic_painting", "name": "血族始祖古画", "cat": "loot",
		"w": 2, "h": 3, "max_stack": 1, "price": 780, "sell_value": 680,
		"gift_affection": 50, "fav_girl": "vivian",
		"icon": "res://assets/sprites/items/relic_painting.png",
		"desc": "占格 2×3 | 价值连城的深渊巨幅油画（售出 680G，或赠予薇薇安 +50 好感）！"
	},
	"relic_abyss_core": {
		"id": "relic_abyss_core", "name": "深渊传送晶核", "cat": "loot",
		"w": 1, "h": 1, "max_stack": 3, "price": 500, "sell_value": 420,
		"icon": "res://assets/sprites/items/relic_abyss_core.png",
		"desc": "占格 1×1 | 底层精英掉落，可激活深渊传送圣坛瞬间撤离或售出 420G。"
	},
}

const FURNITURE_DEFS: Dictionary = {
	"furn_coffin_bed": {
		"id": "furn_coffin_bed", "name": "绯红丝绒棺材床", "tw": 3, "th": 2, "price": 220,
		"comfort": 35, "theme": "gothic_crimson", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_coffin_bed.png",
		"desc": "【床榻 · 哥特绯红 +35】夜裔血族梦寐以求的丝绒寝具。"
	},
	"furn_oak_bed": {
		"id": "furn_oak_bed", "name": "暗橡雕花大床", "tw": 3, "th": 2, "price": 120,
		"comfort": 20, "theme": "neutral", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_oak_bed.png",
		"desc": "【床榻 · 通用 +20】稳固舒适的领主雕花木床。"
	},
	"furn_candelabra": {
		"id": "furn_candelabra", "name": "银枝三头烛台", "tw": 1, "th": 2, "price": 85,
		"comfort": 18, "theme": "gothic_crimson", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_candelabra.png",
		"desc": "【光源 · 哥特绯红 +18】纯银锻造的暖光烛台。"
	},
	"furn_chandelier": {
		"id": "furn_chandelier", "name": "水晶黄铜吊灯", "tw": 2, "th": 2, "price": 160,
		"comfort": 28, "theme": "gothic_crimson", "role": "light", "ceiling": true,
		"sprite": "res://assets/sprites/furniture/furn_chandelier.png",
		"desc": "【吊顶光源 · 哥特绯红 +28】悬挂于房间顶部的华丽水晶灯。"
	},
	"furn_vanity_mirror": {
		"id": "furn_vanity_mirror", "name": "古典秘银魔镜", "tw": 2, "th": 3, "price": 195,
		"comfort": 30, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_vanity_mirror.png",
		"desc": "【陈设 · 哥特绯红 +30】连血族也能映出倩影的附魔梳妆镜。"
	},
	"furn_velvet_drape": {
		"id": "furn_velvet_drape", "name": "猩红皇室窗幔", "tw": 2, "th": 3, "price": 150,
		"comfort": 25, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_velvet_drape.png",
		"desc": "【陈设 · 哥特绯红 +25】遮蔽白昼刺眼阳光的厚重丝绒窗帘。"
	},
	"furn_rose_vase": {
		"id": "furn_rose_vase", "name": "血蔷薇白瓷瓶", "tw": 1, "th": 1, "price": 65,
		"comfort": 14, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_rose_vase.png",
		"desc": "【小摆件 · 哥特绯红 +14】永不凋谢的暗月红蔷薇。"
	},
	"furn_dining_table": {
		"id": "furn_dining_table", "name": "金爵晚宴长桌", "tw": 3, "th": 2, "price": 175,
		"comfort": 26, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_dining_table.png",
		"desc": "【陈设 · 哥特绯红 +26】铺着红绒桌旗与金杯的晚宴桌。"
	},
	"furn_bookshelf": {
		"id": "furn_bookshelf", "name": "禁忌古籍高书架", "tw": 2, "th": 3, "price": 170,
		"comfort": 26, "theme": "astral_mystic", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_bookshelf.png",
		"desc": "【陈设 · 星象秘法 +26】摆满深渊秘典的高大胡桃木书架。"
	},
	"furn_cauldron": {
		"id": "furn_cauldron", "name": "幽光炼金坩埚", "tw": 2, "th": 2, "price": 180,
		"comfort": 27, "theme": "glow_alchemy", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_cauldron.png",
		"desc": "【光源 · 幽光炼金 +27】咕嘟冒泡的青蓝荧光炼金釜。"
	},
	"furn_fireplace": {
		"id": "furn_fireplace", "name": "黑曜石暖巢壁炉", "tw": 3, "th": 3, "price": 240,
		"comfort": 36, "theme": "lava_hearth", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_fireplace.png",
		"desc": "【光源 · 熔岩暖巢 +36】炉火熊熊的黑曜石大壁炉。"
	},
	"furn_gargoyle": {
		"id": "furn_gargoyle", "name": "夜翼石像鬼立柱", "tw": 1, "th": 2, "price": 110,
		"comfort": 19, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_gargoyle.png",
		"desc": "【陈设 · 哥特绯红 +19】威严而雅致的古堡石雕。"
	},
}

const THEME_NAMES: Dictionary = {
	"gothic_crimson": "哥特绯红",
	"astral_mystic": "星象秘法",
	"glow_alchemy": "幽光炼金",
	"lava_hearth": "熔岩暖巢",
	"spider_silk": "蛛丝暗阁",
	"neutral": "古典通用",
}

const GIRL_DEFS: Dictionary = {
	"vivian": {
		"id": "vivian",
		"name": "薇薇安",
		"title": "夜裔血族大小姐",
		"theme": "gothic_crimson",
		"req_comfort": 60,
		"req_theme_score": 45,
		"sprite": "res://assets/sprites/characters/girl_vivian_sheet.png",
		"portrait": "res://assets/sprites/portraits/vivian_portraits.png",
		"blessing_name": "蝠翼二段跳 & 鲜血虹吸",
		"blessing_desc": "夜晚下矿获得空中【蝠翼二段跳】，且攻击命中怪物恢复生命（好感越高吸血越强）！",
	},
	"arachne": {
		"id": "arachne", "name": "阿拉克涅", "title": "织影蜘蛛娘",
		"theme": "spider_silk", "req_comfort": 75, "req_theme_score": 50,
		"blessing_name": "秘银蛛丝悬停", "blessing_desc": "超远钩爪射程 +45%，倒挂洞顶时挖掘与射击伤害 +20%。"
	},
	"luna": {
		"id": "luna", "name": "露娜", "title": "星界史莱姆娘",
		"theme": "glow_alchemy", "req_comfort": 70, "req_theme_score": 45,
		"blessing_name": "胶质安全囊", "blessing_desc": "安全箱额外扩容至 3×2（+2 格死亡不掉栏位）！"
	},
	"ignis": {
		"id": "ignis", "name": "伊格妮丝", "title": "烬角龙娘",
		"theme": "lava_hearth", "req_comfort": 80, "req_theme_score": 55,
		"blessing_name": "龙炎钻探", "blessing_desc": "矿镐挖掘速度 +45%，免疫深渊尖刺与灼烧。"
	},
	"celine": {
		"id": "celine", "name": "赛琳", "title": "提灯幽灵修女",
		"theme": "astral_mystic", "req_comfort": 75, "req_theme_score": 50,
		"blessing_name": "灵视快撤", "blessing_desc": "隔墙感知宝箱微光，所有固定撤离点读条加快 35%！"
	},
}


func get_item(def_id: String) -> Dictionary:
	return ITEMS.get(def_id, {})


func get_furniture(furn_id: String) -> Dictionary:
	return FURNITURE_DEFS.get(furn_id, {})


func get_girl(girl_id: String) -> Dictionary:
	return GIRL_DEFS.get(girl_id, {})


func get_theme_label(theme_key: String) -> String:
	return str(THEME_NAMES.get(theme_key, "古典通用"))


func get_shop_items(shop_type: String) -> Array[String]:
	var out: Array[String] = []
	if shop_type == "smith":
		out = [
			"pick_copper", "pick_iron", "pick_mithril",
			"wpn_shortsword", "wpn_crossbow", "wpn_musket", "wpn_astral_staff", "wpn_bloodsword",
			"arm_hunter_coat", "arm_inquisitor_plate"
		]
	elif shop_type == "alchemy":
		out = ["item_torch", "item_platform", "item_bomb", "pot_heal", "pot_feather"]
	return out


func get_furniture_catalog() -> Array[String]:
	return [
		"furn_coffin_bed", "furn_candelabra", "furn_chandelier",
		"furn_vanity_mirror", "furn_velvet_drape", "furn_rose_vase",
		"furn_dining_table", "furn_gargoyle", "furn_oak_bed",
		"furn_bookshelf", "furn_cauldron", "furn_fireplace"
	]
