extends Node
## 全量物品、暗区6阶品质(T1~T6)、穿甲/护甲耐久弹道公式、7槽位装备、18种5大主题家具、商人声望商品与全5位怪物娘数据库

# 暗区突围·无限风格 6 阶品质色板与名称 + 0阶泰拉式无阶唯一奇物饰品
const RARITY_META: Dictionary = {
	0: {"name": "奇物", "color": Color("#68f2e8"), "bg": Color(0.09, 0.28, 0.33, 0.96), "search_sec": 2.95},
	1: {"name": "寻常", "color": Color("#ded5d8"), "bg": Color(0.22, 0.21, 0.27, 0.90), "search_sec": 0.28},
	2: {"name": "精工", "color": Color("#6ee08a"), "bg": Color(0.14, 0.30, 0.22, 0.90), "search_sec": 0.42},
	3: {"name": "稀罕", "color": Color("#79b9ff"), "bg": Color(0.13, 0.26, 0.38, 0.90), "search_sec": 0.72},
	4: {"name": "秘铸", "color": Color("#b980f0"), "bg": Color(0.27, 0.16, 0.38, 0.92), "search_sec": 1.15},
	5: {"name": "传世", "color": Color("#fae078"), "bg": Color(0.40, 0.30, 0.12, 0.94), "search_sec": 1.85},
	6: {"name": "赤红秘宝", "color": Color("#ff5c6c"), "bg": Color(0.48, 0.11, 0.17, 0.96), "search_sec": 2.70},
}

const MineCollectibles = preload("res://scripts/data/mine_collectibles.gd")
var ITEMS: Dictionary = {}

const BASE_ITEMS: Dictionary = {
	# ==================== PICKAXES (2x3) ====================
	"pick_relief_iron": {
		"id":"pick_relief_iron", "name":"锈铁矿镐", "cat":"pickaxe", "rarity":1, "req_rep":1,
		"w":2, "h":3, "max_stack":1, "weight":2.1, "price":0, "sell_value":0,
		"pick_power":1, "mine_speed":1.0, "noise":56.0, "icon":"res://assets/sprites/items/pick_relief_iron.png",
		"desc":"巴林打在旧铁上的鸦印，是庄园矿工救济库的记号。"
	},
	"pick_copper": {
		"id": "pick_copper", "name": "锈蚀铜镐", "cat": "pickaxe", "rarity": 1, "req_rep": 1,
		"w": 2, "h": 3, "max_stack": 1, "weight": 2.2, "price": 60, "sell_value": 25,
		"pick_power": 1, "mine_speed": 1.0, "noise": 56.0,
		"icon": "res://assets/sprites/items/pick_copper.png",
		"desc": "镐力 1 · 矿镇老井里随处可见的旧铜镐，木柄浸满汗渍，足以凿开浅层岩壁与粗矿。"
	},
	"pick_iron": {
		"id": "pick_iron", "name": "锻钢矿镐", "cat": "pickaxe", "rarity": 2, "req_rep": 1,
		"w": 2, "h": 3, "max_stack": 1, "weight": 2.8, "price": 240, "sell_value": 100,
		"pick_power": 2, "mine_speed": 1.45, "noise": 70.0,
		"icon": "res://assets/sprites/items/pick_iron.png",
		"desc": "镐力 2 · 巴林亲手淬火的重钢镐头，能硬生生敲开中层封死古堡的青砖与菌岩。"
	},
	"pick_mithril": {
		"id": "pick_mithril", "name": "秘银符文镐", "cat": "pickaxe", "rarity": 4, "req_rep": 2,
		"w": 2, "h": 3, "max_stack": 1, "weight": 2.0, "price": 580, "sell_value": 260,
		"pick_power": 3, "mine_speed": 2.05, "noise": 58.0,
		"icon": "res://assets/sprites/items/pick_mithril.png",
		"desc": "镐力 3 · 镐尖嵌着旧月秘银纹路，落石声沉闷低微，连裂谷最硬的黑曜石也能切开。"
	},

	# ==================== WEAPONS (Melee / Ranged / Magic) ====================
	"wpn_shortsword": {
		"id": "wpn_shortsword", "name": "鸦镇巡夜剑", "cat": "weapon", "wtype": "melee", "rarity": 1, "req_rep": 1,
		"w": 1, "h": 3, "max_stack": 1, "weight": 1.6, "price": 90, "sell_value": 40,
		"damage": 20, "armor_dmg": 8.0, "pen_level": 1, "crit_chance": 0.12,
		"cooldown": 0.28, "reach": 40.0, "knockback": 155.0, "beam": false, "stamina_cost": 6.0,
		"icon": "res://assets/sprites/items/wpn_shortsword.png",
		"desc": "1×3 | 穿甲1 | 轻快近战银刃，极低体力消耗。"
	},
	"wpn_bloodsword": {
		"id": "wpn_bloodsword", "name": "猩红誓约", "cat": "weapon", "wtype": "melee", "rarity": 5, "req_rep": 2,
		"w": 2, "h": 4, "max_stack": 1, "weight": 3.4, "price": 560, "sell_value": 270,
		"damage": 36, "armor_dmg": 18.0, "pen_level": 4, "crit_chance": 0.22,
		"cooldown": 0.42, "reach": 50.0, "knockback": 220.0, "beam": true, "stamina_cost": 12.0,
		"proj_speed": 330.0, "proj_color": "#e85d68",
		"icon": "res://assets/sprites/items/wpn_bloodsword.png",
		"desc": "2×4 | 穿甲4 | 挥砍斩出穿透绯红月牙剑气，无视低级护甲！"
	},
	"wpn_crossbow": {
		"id": "wpn_crossbow", "name": "猎手连弩", "cat": "weapon", "wtype": "ranged", "rarity": 2, "req_rep": 1,
		"w": 3, "h": 2, "max_stack": 1, "weight": 2.1, "price": 220, "sell_value": 95,
		"damage": 18, "armor_dmg": 9.0, "pen_level": 2, "crit_chance": 0.14,
		"cooldown": 0.24, "mag_size": 8, "reload_time": 1.35, "pellets": 1,
		"proj_speed": 440.0, "knockback": 90.0, "noise": 46.0, "proj_color": "#ded5d8",
		"icon": "res://assets/sprites/items/wpn_crossbow.png",
		"desc": "3×2 | 弹匣8 | 低噪连射劲弩，穿透随所装弹药等级变化！"
	},
	"wpn_musket": {
		"id": "wpn_musket", "name": "黄铜燧发长铳", "cat": "weapon", "wtype": "ranged", "rarity": 3, "req_rep": 1,
		"w": 4, "h": 2, "max_stack": 1, "weight": 3.8, "price": 390, "sell_value": 175,
		"damage": 48, "armor_dmg": 22.0, "pen_level": 3, "crit_chance": 0.25,
		"cooldown": 0.65, "mag_size": 4, "reload_time": 1.85, "pellets": 1,
		"proj_speed": 580.0, "knockback": 250.0, "noise": 140.0, "proj_color": "#fae078",
		"icon": "res://assets/sprites/items/wpn_musket.png",
		"desc": "4×2 | 弹匣4 | 重型高伤火枪，配高穿弹可一枪击穿重甲精英！"
	},
	"wpn_scattergun": {
		"id": "wpn_scattergun", "name": "双管猎铳", "cat": "weapon", "wtype": "ranged", "rarity": 4, "req_rep": 2,
		"w": 3, "h": 2, "max_stack": 1, "weight": 3.5, "price": 520, "sell_value": 240,
		"damage": 17, "armor_dmg": 12.0, "pen_level": 2, "crit_chance": 0.15,
		"cooldown": 0.58, "mag_size": 5, "reload_time": 1.75, "pellets": 4,
		"proj_speed": 490.0, "knockback": 210.0, "noise": 165.0, "proj_color": "#e85d68",
		"icon": "res://assets/sprites/items/wpn_scattergun.png",
		"desc": "3×2 | 弹匣5 | 单发倾泻 4 颗霰弹珠，近距瞬间撕裂兽群与护甲耐久！"
	},
	"wpn_astral_staff": {
		"id": "wpn_astral_staff", "name": "星象银杖", "cat": "weapon", "wtype": "magic", "rarity": 4, "req_rep": 2,
		"w": 2, "h": 4, "max_stack": 1, "weight": 1.9, "price": 460, "sell_value": 210,
		"damage": 28, "armor_dmg": 15.0, "pen_level": 3, "crit_chance": 0.18,
		"cooldown": 0.36, "proj_speed": 300.0, "knockback": 110.0, "bounces": 4, "stamina_cost": 9.0,
		"proj_color": "#cfa8f5",
		"icon": "res://assets/sprites/items/wpn_astral_staff.png",
		"desc": "2×4 | 穿甲3 | 无需弹药，发射在洞穴岩壁间反弹 4 次的星界秘法球！"
	},
	"wpn_void_scepter": {
		"id": "wpn_void_scepter", "name": "旧月权杖", "cat": "weapon", "wtype": "magic", "rarity": 6, "req_rep": 3,
		"w": 2, "h": 4, "max_stack": 1, "weight": 2.0, "price": 1180, "sell_value": 580,
		"damage": 44, "armor_dmg": 26.0, "pen_level": 5, "crit_chance": 0.28,
		"cooldown": 0.34, "proj_speed": 380.0, "knockback": 140.0, "bounces": 3, "pierce": 2, "stamina_cost": 11.0,
		"proj_color": "#ff5c6c",
		"icon": "res://assets/sprites/items/wpn_void_scepter.png",
		"desc": "2×4 | 穿甲5 | 发射穿透兼反弹的赤红虚空球，Boss 杀手！"
	},

	# ==================== AMMO (2x1 boxes; weight per round plus box tare) ====================
	"ammo_lead": {
		"id": "ammo_lead", "name": "粗铸铅弹", "cat": "ammo", "rarity": 1, "req_rep": 1,
		"w": 2, "h": 1, "max_stack": 60, "weight": 0.04, "pack_weight": 0.20, "price": 3, "sell_value": 1,
		"pen_level": 1, "dmg_mult": 1.0, "armor_dmg_mult": 1.0,
		"icon": "res://assets/sprites/items/ammo_lead.png",
		"desc": "穿甲 1 · 镇上铁匠铺随手灌出的粗铅丸，对付血肉尚可，碰上厚铁甲只会溅起一串火星。"
	},
	"ammo_silver_ap": {
		"id": "ammo_silver_ap", "name": "圣银穿甲弹", "cat": "ammo", "rarity": 3, "req_rep": 1,
		"w": 2, "h": 1, "max_stack": 60, "weight": 0.045, "pack_weight": 0.20, "price": 10, "sell_value": 4,
		"pen_level": 3, "dmg_mult": 1.12, "armor_dmg_mult": 1.35,
		"icon": "res://assets/sprites/items/ammo_silver_ap.png",
		"desc": "穿甲 3 · 猎魔公会制式尖头银弹，弹芯混有秘银屑，专为撕开古堡骨戟卫士的旧甲而生。"
	},
	"ammo_abyss_tungsten": {
		"id": "ammo_abyss_tungsten", "name": "黑钨重弹", "cat": "ammo", "rarity": 5, "req_rep": 2,
		"w": 2, "h": 1, "max_stack": 60, "weight": 0.05, "pack_weight": 0.20, "price": 28, "sell_value": 12,
		"pen_level": 5, "dmg_mult": 1.25, "armor_dmg_mult": 1.75,
		"icon": "res://assets/sprites/items/ammo_abyss_tungsten.png",
		"desc": "穿甲 5 · 每一发都在烧金币的重金属穿甲弹，连封渊骑士团的五级黑曜重甲也能硬生生洞穿。"
	},

	# ==================== HELMETS (2x2) ====================
	"helm_leather": {
		"id": "helm_leather", "name": "夜行皮帽", "cat": "helmet", "rarity": 1, "req_rep": 1,
		"w": 2, "h": 2, "max_stack": 1, "weight": 1.2, "price": 95, "sell_value": 40,
		"armor_class": 1, "max_durability": 35.0, "light_bonus": 0.0,
		"icon": "res://assets/sprites/items/helm_leather.png",
		"desc": "2×2 | 防护1级 · 耐久35 | 基础头部防护。"
	},
	"helm_iron_sallet": {
		"id": "helm_iron_sallet", "name": "矿灯黑铁头盔", "cat": "helmet", "rarity": 3, "req_rep": 1,
		"w": 2, "h": 2, "max_stack": 1, "weight": 2.4, "price": 290, "sell_value": 130,
		"armor_class": 3, "max_durability": 70.0, "light_bonus": 0.45,
		"icon": "res://assets/sprites/items/helm_iron_sallet.png",
		"desc": "2×2 | 防护3级 · 耐久70 | 自带头灯，大幅扩大地下照明视野！"
	},
	"helm_abyss_crown": {
		"id": "helm_abyss_crown", "name": "守夜人冠盔", "cat": "helmet", "rarity": 5, "req_rep": 3,
		"w": 2, "h": 2, "max_stack": 1, "weight": 3.0, "price": 680, "sell_value": 310,
		"armor_class": 5, "max_durability": 115.0, "light_bonus": 0.75,
		"icon": "res://assets/sprites/items/helm_abyss_crown.png",
		"desc": "2×2 | 防护5级 · 耐久115 | 顶级抗伤头盔，附带夜视广域照明。"
	},

	# ==================== BODY ARMORS (2x2) ====================
	"arm_hunter_coat": {
		"id": "arm_hunter_coat", "name": "乌鸦猎手风衣", "cat": "armor", "rarity": 2, "req_rep": 1,
		"w": 3, "h": 3, "max_stack": 1, "weight": 3.5, "price": 180, "sell_value": 80,
		"armor_class": 2, "max_durability": 55.0, "hp_bonus": 25,
		"icon": "res://assets/sprites/items/arm_hunter_coat.png",
		"desc": "3×3 | 防护2级 · 耐久55 | 生命+25，轻便耐穿。"
	},
	"arm_inquisitor_plate": {
		"id": "arm_inquisitor_plate", "name": "审判官黑铁胸甲", "cat": "armor", "rarity": 4, "req_rep": 2,
		"w": 3, "h": 3, "max_stack": 1, "weight": 6.5, "price": 490, "sell_value": 220,
		"armor_class": 4, "max_durability": 100.0, "hp_bonus": 55,
		"icon": "res://assets/sprites/items/arm_inquisitor_plate.png",
		"desc": "3×3 | 防护4级 · 耐久100 | 生命+55，可硬扛地牢骨矛与暗影波！"
	},
	"arm_crimson_aegis": {
		"id": "arm_crimson_aegis", "name": "猩红壁垒重甲", "cat": "armor", "rarity": 6, "req_rep": 3,
		"w": 3, "h": 3, "max_stack": 1, "weight": 8.5, "price": 1240, "sell_value": 590,
		"armor_class": 6, "max_durability": 150.0, "hp_bonus": 90,
		"icon": "res://assets/sprites/items/arm_inquisitor_plate.png",
		"desc": "3×3 | 防护6级 · 耐久150 | 生命+90，暗区顶配六套重甲！"
	},

	# ==================== TACTICAL RIGS (2x2 -> Adds Quick Rig Grid + Reload Speed!) ====================
	"rig_scout": {
		"id": "rig_scout", "name": "猎手皮弹带", "cat": "rig", "rarity": 1, "req_rep": 1,
		"w": 3, "h": 2, "max_stack": 1, "weight": 1.1, "price": 110, "sell_value": 45,
		"grid_cols": 3, "grid_rows": 2, "reload_bonus": 0.12,
		"icon": "res://assets/sprites/items/rig_scout.png",
		"desc": "提供 3×2 快捷胸挂格（装弹药/药水），换弹提速 12%。"
	},
	"rig_hunter": {
		"id": "rig_hunter", "name": "巡夜多囊胸带", "cat": "rig", "rarity": 3, "req_rep": 2,
		"w": 3, "h": 2, "max_stack": 1, "weight": 1.8, "price": 320, "sell_value": 145,
		"grid_cols": 4, "grid_rows": 2, "reload_bonus": 0.25,
		"icon": "res://assets/sprites/items/rig_hunter.png",
		"desc": "提供 4×2 快捷胸挂格，换弹提速 25%。"
	},
	"rig_abyss_tactical": {
		"id": "rig_abyss_tactical", "name": "勘探队弹药胸带", "cat": "rig", "rarity": 5, "req_rep": 3,
		"w": 3, "h": 2, "max_stack": 1, "weight": 2.4, "price": 620, "sell_value": 280,
		"grid_cols": 4, "grid_rows": 3, "reload_bonus": 0.38,
		"icon": "res://assets/sprites/items/rig_hunter.png",
		"desc": "提供 4×3 超大战术胸挂格，换弹提速 38%！"
	},

	# ==================== TACTICAL BACKPACKS (Resizes Backpack Grid!) ====================
	"bag_delver": {
		"id": "bag_delver", "name": "矿工帆布行囊", "cat": "bag", "rarity": 2, "req_rep": 1,
		"w": 3, "h": 3, "max_stack": 1, "weight": 1.5, "price": 160, "sell_value": 70,
		"grid_cols": 6, "grid_rows": 5, "carry_bonus": 4.0,
		"icon": "res://assets/sprites/items/bag_delver.png",
		"desc": "标准 6×5 塔科夫网格背包，负重上限 +4kg。"
	},
	"bag_darkmoon": {
		"id": "bag_darkmoon", "name": "灰鸦远行皮囊", "cat": "bag", "rarity": 4, "req_rep": 2,
		"w": 3, "h": 3, "max_stack": 1, "weight": 2.6, "price": 460, "sell_value": 210,
		"grid_cols": 8, "grid_rows": 6, "carry_bonus": 10.0,
		"icon": "res://assets/sprites/items/bag_darkmoon.png",
		"desc": "扩容至 8×6 巨型网格背包，轻松塞下两幅大红油画！负重+10kg。"
	},
	"bag_abyss_expedition": {
		"id": "bag_abyss_expedition", "name": "地底勘探重囊", "cat": "bag", "rarity": 5, "req_rep": 3,
		"w": 3, "h": 3, "max_stack": 1, "weight": 3.4, "price": 860, "sell_value": 400,
		"grid_cols": 9, "grid_rows": 7, "carry_bonus": 18.0,
		"icon": "res://assets/sprites/items/bag_darkmoon.png",
		"desc": "终极 9×7 搜打撤远征大包，负重上限 +18kg！"
	},

	# ==================== TACTICAL TOOLS & MEDS ====================
	"item_torch": {
		"id": "item_torch", "name": "松脂火把", "cat": "tool", "rarity": 1, "req_rep": 1,
		"w": 1, "h": 2, "max_stack": 30, "weight": 0.03, "price": 6, "sell_value": 2,
		"icon": "res://assets/sprites/items/item_torch.png",
		"desc": "按 Q 插在岩壁上照亮矿道。老矿工常说，火把灭了的时候，井底下才真正醒过来。"
	},
	"item_platform": {
		"id": "item_platform", "name": "矿道木踏板", "cat": "tool", "rarity": 1, "req_rep": 1,
		"w": 2, "h": 1, "max_stack": 30, "weight": 0.04, "price": 5, "sell_value": 2,
		"icon": "res://assets/sprites/items/item_platform.png",
		"desc": "右键架设单向木台（按 S+空格下穿）。简陋的松木板，却无数次把人从断崖边拉了回来。"
	},
	"item_lockpick": {
		"id": "item_lockpick", "name": "秘银开锁器具", "cat": "tool", "rarity": 3, "req_rep": 1,
		"w": 1, "h": 2, "max_stack": 10, "weight": 0.10, "price": 42, "sell_value": 18,
		"icon": "res://assets/sprites/items/item_lockpick.png",
		"desc": "可挂入钥匙串。细韧的秘银钩针，能撬开上锁暗匣、旧铁门与各层的应急撤离闸。"
	},
	"item_rope": {
		"id": "item_rope", "name": "矿井攀爬索", "cat": "tool", "rarity": 1, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 30, "weight": 0.03, "price": 5, "sell_value": 2,
		"icon": "res://assets/sprites/items/item_rope.png",
		"desc": "垂直垂放攀爬（靠近按 W/S 上下）。浸过焦油的麻绳，潮湿竖井里也不容易打滑。"
	},
	"med_bandage": {
		"id": "med_bandage", "name": "粗麻止血绷带", "cat": "consumable", "rarity": 1, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 6, "weight": 0.12, "price": 24, "sell_value": 10,
		"heal": 18, "cures": "bleed", "use_sec": 1.3,
		"icon": "res://assets/sprites/items/med_bandage.png",
		"desc": "读条 1.3s · 止住【流血】并回复 18 生命。灰布卷上还带着鸦羽药房淡淡的苦艾味。"
	},
	"med_splint": {
		"id": "med_splint", "name": "橡木正骨夹板", "cat": "consumable", "rarity": 2, "req_rep": 1,
		"w": 1, "h": 2, "max_stack": 4, "weight": 0.22, "price": 38, "sell_value": 16,
		"heal": 20, "cures": "fracture", "use_sec": 1.9,
		"icon": "res://assets/sprites/items/med_splint.png",
		"desc": "读条 1.9s · 固定【骨折】并回复 20 生命。在断桥摔折腿时，这是逃出瘴气的唯一指望。"
	},
	"med_antidote": {
		"id": "med_antidote", "name": "草药清毒剂", "cat": "consumable", "rarity": 2, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 5, "weight": 0.18, "price": 42, "sell_value": 18,
		"heal": 25, "cures": "poison", "use_sec": 1.5,
		"icon": "res://assets/sprites/items/med_antidote.png",
		"desc": "读条 1.5s · 清除【孢子中毒】并回复 25 生命。咽下去像吞了一口生锈铁水，但真能保命。"
	},
	"key_miner_foreman": {
		"id": "key_miner_foreman", "name": "矿工工头室钥匙", "cat": "keycard", "rarity": 2, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 5, "weight": 0.08, "price": 120, "sell_value": 55,
		"icon": "res://assets/sprites/items/key_miner_foreman.png",
		"desc": "可挂入钥匙串（阵亡不掉）。五十年前矿难中失踪工头的旧铜钥，能直接拧开上锁暗匣与旧铁门。"
	},
	"key_spider_sanctum": {
		"id": "key_spider_sanctum", "name": "蛛穴祭司密匙", "cat": "keycard", "rarity": 3, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 5, "weight": 0.08, "price": 190, "sell_value": 90,
		"icon": "res://assets/sprites/items/key_spider_sanctum.png",
		"desc": "可挂入钥匙串（阵亡不掉）。缠着干涸紫晶蛛丝的细长密匙，可直接开启地底上锁密室与暗匣。"
	},
	"key_fungal_lab": {
		"id": "key_fungal_lab", "name": "炼金菌室铜钥", "cat": "keycard", "rarity": 3, "req_rep": 2,
		"w": 1, "h": 1, "max_stack": 5, "weight": 0.08, "price": 210, "sell_value": 100,
		"icon": "res://assets/sprites/items/key_fungal_lab.png",
		"desc": "可挂入钥匙串（阵亡不掉）。皇家炼金术士留下的铜蚀门禁牌，边缘还沾着幽蓝菌斑。"
	},
	"key_dungeon_gold": {
		"id": "key_dungeon_gold", "name": "地牢金库钥匙", "cat": "keycard", "rarity": 4, "req_rep": 2,
		"w": 1, "h": 2, "max_stack": 3, "weight": 0.1, "price": 280, "sell_value": 140,
		"icon": "res://assets/sprites/items/key_dungeon_gold.png",
		"desc": "可挂入钥匙串（阵亡不掉）。刻着灰鸦旧徽的沉重金钥，可免去撬锁直接打开任意密室与保险箱。"
	},
	"key_blood_cellar": {
		"id": "key_blood_cellar", "name": "血族酒窖银钥", "cat": "keycard", "rarity": 5, "req_rep": 2,
		"w": 1, "h": 1, "max_stack": 5, "weight": 0.09, "price": 390, "sell_value": 190,
		"icon": "res://assets/sprites/items/key_blood_cellar.png",
		"desc": "可挂入钥匙串（阵亡不掉）。猩红王庭管家遗落的纯银钥匙，柄端冷得像刚从冰窖里捞出来。"
	},
	"key_crimson_red": {
		"id": "key_crimson_red", "name": "始祖密室纹章", "cat": "keycard", "rarity": 6, "req_rep": 3,
		"w": 1, "h": 1, "max_stack": 3, "weight": 0.08, "price": 680, "sell_value": 340,
		"icon": "res://assets/sprites/items/key_crimson_red.png",
		"desc": "可挂入钥匙串（阵亡不掉）。浸过圣血与审判官指印的暗红门禁，唯一能叩开中深层「血族绝密宝库」的凭证。"
	},
	"acc_hermes_boots": {
		"id": "acc_hermes_boots", "name": "暗月疾风长靴", "cat": "accessory", "rarity": 3, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 1, "weight": 0.6, "price": 260, "sell_value": 120,
		"speed_bonus": 0.22,
		"icon": "res://assets/sprites/items/acc_hermes_boots.png",
		"desc": "饰品槽 | 移动速度永久 +22%，跑刀搜刮神装！"
	},
	"acc_cobalt_shield": {
		"id": "acc_cobalt_shield", "name": "秘银抗衡圆盾", "cat": "accessory", "rarity": 4, "req_rep": 2,
		"w": 1, "h": 1, "max_stack": 1, "weight": 1.2, "price": 380, "sell_value": 175,
		"no_knockback": true, "hp_bonus": 20,
		"icon": "res://assets/sprites/items/acc_cobalt_shield.png",
		"desc": "饰品槽 | 免疫击退并提升 +20 生命上限，硬刚 Boss 必备！"
	},
	"acc_lucky_charm": {
		"id": "acc_lucky_charm", "name": "摸金暗月护符", "cat": "accessory", "rarity": 5, "req_rep": 2,
		"w": 1, "h": 1, "max_stack": 1, "weight": 0.2, "price": 520, "sell_value": 240,
		"loot_luck": 0.35,
		"icon": "res://assets/sprites/items/acc_lucky_charm.png",
		"desc": "饰品槽 | 容器与精英尸体中发现金色、红色珍品的概率 +35%！"
	},
	"acc_miner_band": {
		"id": "acc_miner_band", "name": "深渊疾掘指环", "cat": "accessory", "rarity": 3, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 1, "weight": 0.15, "price": 290, "sell_value": 130,
		"mine_bonus": 0.30, "reach_bonus": 20.0,
		"icon": "res://assets/sprites/items/acc_miner_band.png",
		"desc": "饰品槽 | 挖掘速度 +30%，挖掘与搭平台触及距离 +1.2 格！"
	},
	"item_bomb": {
		"id": "item_bomb", "name": "黑火药爆破弹", "cat": "tool", "rarity": 2, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 6, "weight": 0.35, "price": 38, "sell_value": 15,
		"icon": "res://assets/sprites/items/item_bomb.png",
		"desc": "按 G 投掷 · 粗铁罐里塞满鸦羽配制的黑火药，能炸穿青砖密室墙，也会把半条矿道的怪物都震醒。"
	},
	"pot_heal": {
		"id": "pot_heal", "name": "猩红愈合药剂", "cat": "consumable", "rarity": 2, "req_rep": 1,
		"w": 1, "h": 1, "max_stack": 5, "weight": 0.28, "price": 45, "sell_value": 20, "heal": 55, "use_sec": 2.1,
		"icon": "res://assets/sprites/items/pot_heal.png",
		"desc": "读条 2.1s · 回复 55 生命（翻滚可中断）。用血苔与烈酒熬成的浓稠药液，喝完喉咙火辣辣地发烫。"
	},
	"pot_crimson_elixir": {
		"id": "pot_crimson_elixir", "name": "浓缩血髓合剂", "cat": "consumable", "rarity": 4, "req_rep": 2,
		"w": 1, "h": 2, "max_stack": 3, "weight": 0.35, "price": 115, "sell_value": 52, "heal": 120, "cures": "all", "use_sec": 2.5,
		"icon": "res://assets/sprites/items/pot_crimson_elixir.png",
		"desc": "读条 2.5s · 回复 120 生命、回满耐力并净化全部伤病。教会严禁流传的禁药，一瓶足以把半只脚踏进棺材的人拽回来。"
	},
	"pot_feather": {
		"id": "pot_feather", "name": "羽落疾行灵药", "cat": "consumable", "rarity": 3, "req_rep": 1,
		"w": 1, "h": 2, "max_stack": 3, "weight": 0.25, "price": 55, "sell_value": 24, "buff_feather": 45.0,
		"icon": "res://assets/sprites/items/pot_feather.png",
		"desc": "45 秒内免疫坠落伤并提升 20% 移速。瓶里浮着一层夜枭绒羽般的淡蓝微尘，适合深入竖井裂谷。"
	},

	# ==================== ORES, GIFTS & VALUABLES ====================
	"ore_copper": {
		"id": "ore_copper", "name": "粗铜矿石", "cat": "loot", "rarity": 1,
		"w": 1, "h": 1, "max_stack": 10, "weight": 0.30, "price": 18, "sell_value": 14, "buyback_tag": "ore",
		"icon": "res://assets/sprites/items/ore_copper.png",
		"desc": "带着湿泥与绿锈的浅层铜矿，虽不值大钱，却是矿镇炉火不熄的根本。鸦羽愿溢价收矿。"
	},
	"ore_iron": {
		"id": "ore_iron", "name": "寒铁矿石", "cat": "loot", "rarity": 2,
		"w": 1, "h": 1, "max_stack": 10, "weight": 0.40, "price": 34, "sell_value": 28, "buyback_tag": "ore",
		"icon": "res://assets/sprites/items/ore_iron.png",
		"desc": "质地冷硬的黑铁矿块，握久了连指节都会发僵，是巴林锻造甲片与开锁器的首选原料。"
	},
	"ore_mithril": {
		"id": "ore_mithril", "name": "幽光秘银矿", "cat": "loot", "rarity": 3,
		"w": 1, "h": 1, "max_stack": 8, "weight": 0.38, "price": 72, "sell_value": 58, "buyback_tag": "ore",
		"icon": "res://assets/sprites/items/ore_mithril.png",
		"desc": "被旧月以太浸润百年的秘银原矿，在漆黑洞窟里会渗出一丝极淡的冷银微光。"
	},
	"ore_gold": {
		"id": "ore_gold", "name": "古脉金矿", "cat": "loot", "rarity": 4,
		"w": 1, "h": 1, "max_stack": 8, "weight": 0.55, "price": 98, "sell_value": 82, "buyback_tag": "ore",
		"icon": "res://assets/sprites/items/ore_gold.png",
		"desc": "沉甸甸的深层富金矿脉。塞进背包的那一刻很痛快，爬出矿井时却重得让人怀疑人生。"
	},
	"ore_bloodstone": {
		"id": "ore_bloodstone", "name": "深渊血晶", "cat": "loot", "rarity": 5,
		"w": 1, "h": 2, "max_stack": 5, "weight": 0.45, "price": 165, "sell_value": 135, "buyback_tag": "ore",
		"gift_affection": 10, "fav_girl": "ignis",
		"icon": "res://assets/sprites/items/ore_bloodstone.png",
		"desc": "裂谷地脉凝出的暗红晶石，贴近掌心还能感到灼人的余温。伊格妮丝闻见这股火气总会多看两眼。"
	},
	"gift_silk_amber": {
		"id": "gift_silk_amber", "name": "夜光星珀", "cat": "gift", "rarity": 3,
		"w": 1, "h": 1, "max_stack": 3, "weight": 0.35, "price": 130, "sell_value": 105, "buyback_tag": "antique",
		"gift_affection": 14, "fav_girl": "arachne",
		"icon": "res://assets/sprites/items/gift_silk_amber.png",
		"desc": "封着一缕未断秘银蛛丝的紫晶琥珀，在暗处泛着静谧微光。阿拉克涅对这种成色的丝珀毫无抵抗力。"
	},
	"gift_blood_wine": {
		"id": "gift_blood_wine", "name": "百年蔷薇血酿", "cat": "gift", "rarity": 4,
		"w": 1, "h": 3, "max_stack": 1, "weight": 1.3, "price": 210, "sell_value": 165, "buyback_tag": "antique",
		"gift_affection": 18, "fav_girl": "vivian",
		"icon": "res://assets/sprites/items/gift_blood_wine.png",
		"desc": "瓶口还留着猩红王庭旧酒窖的暗红蜡封。对薇薇安而言，这不只是陈年佳酿，更是回不去的旧日余味。"
	},
	"relic_chalice": {
		"id": "relic_chalice", "name": "黄金祭礼圣爵", "cat": "loot", "rarity": 4,
		"w": 2, "h": 2, "max_stack": 1, "weight": 1.8, "price": 260, "sell_value": 215, "buyback_tag": "antique",
		"gift_affection": 16, "fav_girl": "celine",
		"icon": "res://assets/sprites/items/relic_chalice.png",
		"desc": "旧矿区礼拜堂遗落的镀金圣杯，杯沿留着细小磕痕。赛琳曾用它给被困井底的矿工分过最后半杯水。"
	},
	"relic_idol": {
		"id": "relic_idol", "name": "暗月古神金像", "cat": "loot", "rarity": 5,
		"w": 2, "h": 3, "max_stack": 1, "weight": 4.2, "price": 660, "sell_value": 560, "buyback_tag": "antique",
		"gift_affection": 22, "fav_girl": "luna",
		"icon": "res://assets/sprites/items/relic_idol.png",
		"desc": "面容模糊的纯金古像，触碰时有极轻的共鸣。露娜觉得它和那位失踪炼金术士桌上的摆件一模一样。"
	},
	"relic_abyss_core": {
		"id": "relic_abyss_core", "name": "深渊传送晶核", "cat": "loot", "rarity": 5,
		"w": 1, "h": 2, "max_stack": 1, "weight": 0.9, "price": 580, "sell_value": 480, "buyback_tag": "ore",
		"icon": "res://assets/sprites/items/relic_abyss_core.png",
		"desc": "从封渊祭坛剥离的高能晶核，脉动间能撕开短暂的空间裂隙，足以唤醒最底层的深渊传送圣坛。"
	},
	"relic_painting": {
		"id": "relic_painting", "name": "血族始祖古画", "cat": "loot", "rarity": 6,
		"w": 3, "h": 4, "max_stack": 1, "weight": 6.2, "price": 1580, "sell_value": 1350, "buyback_tag": "antique",
		"gift_affection": 30, "fav_girl": "vivian",
		"icon": "res://assets/sprites/items/relic_painting.png",
		"desc": "猩红王庭陷落前的家族肖像，画框背面被人拿餐刀刻着一行小字：“屋子太大了，点满蜡烛还是冷。”薇尔莉特愿出高价，也可改装成镇宅挂画。"
	},
	"relic_heart_of_moon": {
		"id": "relic_heart_of_moon", "name": "暗月之心", "cat": "loot", "rarity": 6,
		"w": 2, "h": 3, "max_stack": 1, "weight": 2.4, "price": 2100, "sell_value": 1800, "buyback_tag": "antique",
		"gift_affection": 36, "fav_girl": "any",
		"icon": "res://assets/sprites/items/relic_heart_of_moon.png",
		"desc": "三百年前坠入山谷的旧月残核。贴近它时，听见的不是神明低语，而是像极了远行之人终于归家后的心跳。"
	},
}

# 40 种 5 大主题暗黑奇幻家具（18基础 + 22扩充/深渊限定/大红奢华转化）
var FURNITURE_DEFS: Dictionary = {}

const BASE_FURNITURE_DEFS: Dictionary = {
	"furn_coffin_bed": {
		"id": "furn_coffin_bed", "name": "绯红丝绒棺材床", "tw": 3, "th": 2, "price": 220, "req_rep": 1,
		"comfort": 36, "theme": "gothic_crimson", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_coffin_bed.png",
		"desc": "【床榻 · 哥特绯红 +36】夜裔血族最爱的丝绒寝具。"
	},
	"furn_oak_bed": {
		"id": "furn_oak_bed", "name": "暗橡雕花大床", "tw": 3, "th": 2, "price": 120, "req_rep": 1,
		"comfort": 22, "theme": "neutral", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_oak_bed.png",
		"desc": "【床榻 · 通用 +22】稳固舒适的雕花木床。"
	},
	"furn_silk_hammock": {
		"id": "furn_silk_hammock", "name": "紫晶蛛丝吊床", "tw": 3, "th": 2, "price": 210, "req_rep": 1,
		"comfort": 34, "theme": "spider_silk", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_silk_hammock.png",
		"desc": "【床榻 · 蛛丝暗阁 +34】阿拉克涅最爱的高弹性秘银蛛丝床。"
	},
	"furn_jelly_bed": {
		"id": "furn_jelly_bed", "name": "星光软垫圆床", "tw": 3, "th": 2, "price": 200, "req_rep": 1,
		"comfort": 34, "theme": "glow_alchemy", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_jelly_bed.png",
		"desc": "【床榻 · 幽光炼金 +34】露娜最爱的弹性萤光软床。"
	},
	"furn_gold_hoard_bed": {
		"id": "furn_gold_hoard_bed", "name": "龙炎金币宝堆榻", "tw": 3, "th": 2, "price": 260, "req_rep": 2,
		"comfort": 40, "theme": "lava_hearth", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_gold_hoard_bed.png",
		"desc": "【床榻 · 熔岩暖巢 +40】伊格妮丝梦寐以求的闪亮财宝床！"
	},
	"furn_prayer_cot": {
		"id": "furn_prayer_cot", "name": "星月圣洁祷告榻", "tw": 3, "th": 2, "price": 215, "req_rep": 1,
		"comfort": 35, "theme": "astral_mystic", "role": "bed", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_prayer_cot.png",
		"desc": "【床榻 · 星象秘法 +35】赛琳偏爱的静谧星纹长榻。"
	},
	"furn_candelabra": {
		"id": "furn_candelabra", "name": "银枝三头烛台", "tw": 1, "th": 2, "price": 85, "req_rep": 1,
		"comfort": 18, "theme": "gothic_crimson", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_candelabra.png",
		"desc": "【光源 · 哥特绯红 +18】纯银锻造的暖光烛台。"
	},
	"furn_chandelier": {
		"id": "furn_chandelier", "name": "水晶黄铜吊灯", "tw": 2, "th": 2, "price": 160, "req_rep": 1,
		"comfort": 28, "theme": "gothic_crimson", "role": "light", "ceiling": true,
		"sprite": "res://assets/sprites/furniture/furn_chandelier.png",
		"desc": "【吊顶光源 · 哥特绯红 +28】悬挂于天花板的华丽水晶灯。"
	},
	"furn_soul_lantern": {
		"id": "furn_soul_lantern", "name": "幽冥魂火立灯", "tw": 1, "th": 2, "price": 115, "req_rep": 1,
		"comfort": 24, "theme": "astral_mystic", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_soul_lantern.png",
		"desc": "【光源 · 星象秘法 +24】散发淡蓝星火的修道院落地提灯。"
	},
	"furn_vanity_mirror": {
		"id": "furn_vanity_mirror", "name": "古典秘银魔镜", "tw": 2, "th": 3, "price": 195, "req_rep": 1,
		"comfort": 30, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_vanity_mirror.png",
		"desc": "【陈设 · 哥特绯红 +30】连血族也能映出倩影的附魔梳妆镜。"
	},
	"furn_velvet_drape": {
		"id": "furn_velvet_drape", "name": "猩红皇室窗幔", "tw": 2, "th": 3, "price": 150, "req_rep": 1,
		"comfort": 25, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_velvet_drape.png",
		"desc": "【陈设 · 哥特绯红 +25】厚重的哥特丝绒窗帘。"
	},
	"furn_rose_vase": {
		"id": "furn_rose_vase", "name": "血蔷薇白瓷瓶", "tw": 1, "th": 1, "price": 65, "req_rep": 1,
		"comfort": 14, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_rose_vase.png",
		"desc": "【小摆件 · 哥特绯红 +14】永不凋谢的暗月红蔷薇。"
	},
	"furn_dining_table": {
		"id": "furn_dining_table", "name": "金爵晚宴长桌", "tw": 3, "th": 2, "price": 175, "req_rep": 1,
		"comfort": 26, "theme": "gothic_crimson", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_dining_table.png",
		"desc": "【陈设 · 哥特绯红 +26】铺着红绒桌旗与金杯的晚宴桌。"
	},
	"furn_bookshelf": {
		"id": "furn_bookshelf", "name": "禁忌古籍高书架", "tw": 2, "th": 3, "price": 170, "req_rep": 1,
		"comfort": 28, "theme": "astral_mystic", "role": "decor", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_bookshelf.png",
		"desc": "【陈设 · 星象秘法 +28】摆满深渊秘典的高大胡桃木书架。"
	},
	"furn_cauldron": {
		"id": "furn_cauldron", "name": "幽光炼金坩埚", "tw": 2, "th": 2, "price": 180, "req_rep": 1,
		"comfort": 28, "theme": "glow_alchemy", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_cauldron.png",
		"desc": "【光源 · 幽光炼金 +28】咕嘟冒泡的青蓝荧光炼金釜。"
	},
	"furn_fireplace": {
		"id": "furn_fireplace", "name": "黑曜石暖巢壁炉", "tw": 3, "th": 3, "price": 240, "req_rep": 1,
		"comfort": 38, "theme": "lava_hearth", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_fireplace.png",
		"desc": "【光源 · 熔岩暖巢 +38】炉火熊熊的黑曜石大壁炉。"
	},
	"furn_spider_loom": {
		"id": "furn_spider_loom", "name": "暗木织影织机", "tw": 2, "th": 2, "price": 175, "req_rep": 1,
		"comfort": 30, "theme": "spider_silk", "role": "light", "ceiling": false,
		"sprite": "res://assets/sprites/furniture/furn_spider_loom.png",
		"desc": "【光源 · 蛛丝暗阁 +30】挂着发光紫晶丝线的精巧织机。"
	},
	"furn_gargoyle": {
		"id": "furn_gargoyle", "name": "夜翼石像鬼立柱", "tw": 1, "th": 2, "price": 110, "req_rep": 1,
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
		"id": "vivian", "name": "薇薇安", "title": "夜裔血族大小姐",
		"theme": "gothic_crimson", "req_comfort": 60, "req_theme_score": 45,
		"sprite": "res://assets/sprites/characters/girl_vivian_sheet.png",
		"portrait": "res://assets/sprites/portraits/vivian_portraits.png",
		"tint": Color.WHITE, "fav_gift": "gift_blood_wine", "reward_item": "wpn_bloodsword",
		"blessing_name": "蝠翼二段跳 & 鲜血虹吸",
		"blessing_desc": "空中【蝠翼二段跳】+ 攻击命中按好感比例回血。"
	},
	"arachne": {
		"id": "arachne", "name": "阿拉克涅", "title": "织影蜘蛛娘",
		"theme": "spider_silk", "req_comfort": 65, "req_theme_score": 45,
		"sprite": "res://assets/sprites/characters/girl_arachne_sheet.png",
		"portrait": "res://assets/sprites/portraits/arachne_portraits.png",
		"tint": Color(0.85, 0.72, 1.0, 1.0), "fav_gift": "gift_silk_amber", "reward_item": "wpn_scattergun",
		"blessing_name": "秘银蛛丝悬停",
		"blessing_desc": "钩爪射程 +45%，且钩爪倒挂洞顶时伤害 +25%！"
	},
	"luna": {
		"id": "luna", "name": "露娜", "title": "星界史莱姆娘",
		"theme": "glow_alchemy", "req_comfort": 65, "req_theme_score": 45,
		"sprite": "res://assets/sprites/characters/girl_luna_sheet.png",
		"portrait": "res://assets/sprites/portraits/luna_portraits.png",
		"tint": Color(0.68, 0.96, 1.0, 1.0), "fav_gift": "relic_idol", "reward_item": "bag_darkmoon",
		"blessing_name": "胶质安全囊 & 溶甲酸液",
		"blessing_desc": "安全箱扩容至 3×2（+2格死亡不掉），所有攻击额外+1穿甲！"
	},
	"ignis": {
		"id": "ignis", "name": "伊格妮丝", "title": "烬角龙娘",
		"theme": "lava_hearth", "req_comfort": 70, "req_theme_score": 50,
		"sprite": "res://assets/sprites/characters/girl_ignis_sheet.png",
		"portrait": "res://assets/sprites/portraits/ignis_portraits.png",
		"tint": Color(1.0, 0.76, 0.62, 1.0), "fav_gift": "ore_bloodstone", "reward_item": "pick_mithril",
		"blessing_name": "龙炎钻探 & 龙鳞抗性",
		"blessing_desc": "矿镐挖掘提速 +45%，免疫尖刺伤害，负重上限 +8kg！"
	},
	"celine": {
		"id": "celine", "name": "赛琳", "title": "提灯幽灵修女",
		"theme": "astral_mystic", "req_comfort": 65, "req_theme_score": 45,
		"sprite": "res://assets/sprites/characters/girl_celine_sheet.png",
		"portrait": "res://assets/sprites/portraits/celine_portraits.png",
		"tint": Color(0.80, 0.88, 1.0, 1.0), "fav_gift": "relic_chalice", "reward_item": "wpn_astral_staff",
		"blessing_name": "灵视透视 & 幽冥快撤",
		"blessing_desc": "隔墙微光标出附近宝箱位置，所有固定撤离点读条加快 35%！"
	},
}


## 暗区突围·无限核心弹道穿甲与护甲耐久计算公式
## 返回：{flesh_dmg: int, armor_wear: float, outcome: String ("pen"|"partial"|"block"|"unarmored")}
static func compute_ballistic_damage(raw_dmg: float, armor_dmg: float, pen_level: int,
		armor_class: int, cur_dur: float, max_dur: float) -> Dictionary:
	if armor_class <= 0 or cur_dur <= 0.0 or max_dur <= 0.0:
		return {"flesh_dmg": maxi(1, int(round(raw_dmg))), "armor_wear": 0.0, "outcome": "unarmored"}

	var dur_ratio: float = clampf(cur_dur / max_dur, 0.0, 1.0)
	var eff_class: float = float(armor_class) * (0.45 + 0.55 * dur_ratio)
	var diff: float = float(pen_level) - eff_class

	if diff >= 0.5:
		# 击穿护甲：100% 肉伤 + 中等耐久磨损
		return {
			"flesh_dmg": maxi(2, int(round(raw_dmg * 1.00))),
			"armor_wear": armor_dmg * 0.70,
			"outcome": "pen"
		}
	elif diff >= -0.5:
		# 同阶半穿：65% 肉伤 + 严重耐久磨损
		return {
			"flesh_dmg": maxi(2, int(round(raw_dmg * 0.65))),
			"armor_wear": armor_dmg * 1.15,
			"outcome": "partial"
		}
	elif diff >= -1.5:
		# 低 1 阶防弹：35% 钝伤 + 高甲伤磨甲
		return {
			"flesh_dmg": maxi(1, int(round(raw_dmg * 0.35))),
			"armor_wear": armor_dmg * 1.35,
			"outcome": "block"
		}
	else:
		# 低 2 阶以上：15% 刮痧钝伤（逼迫切穿甲弹/钉头锤/绕开）
		return {
			"flesh_dmg": maxi(1, int(round(raw_dmg * 0.15))),
			"armor_wear": armor_dmg * 1.45,
			"outcome": "block"
		}


func _init() -> void:
	ITEMS = BASE_ITEMS.duplicate(true)
	for d in [WeaponsCatalog.build_all(), ArmorBagsCatalog.build_all(), AccessoriesCatalog.build_all(), GearCraft.build_parts(), StashCases.definitions(), MineCollectibles.build_all()]:
		for k in (d as Dictionary).keys():
			ITEMS[str(k)] = (d as Dictionary)[k]
	MineCollectibles.index_chests(ITEMS)
	for id: String in EstateCollection.GIFTS:
		var gift: Array = EstateCollection.GIFTS[id]
		ITEMS[id].fav_girl = gift[0]
		ITEMS[id].gift_affection = gift[1]
	# These four wearables have individual art as well as the catalog's tier stats.
	for id in ["wpn_shortsword", "wpn_crossbow", "helm_leather", "arm_hunter_coat"]:
		ITEMS[id]["icon"] = BASE_ITEMS[id]["icon"]
	FURNITURE_DEFS = BASE_FURNITURE_DEFS.duplicate(true)
	var extra_f: Dictionary = FurnitureCatalog.build_extra(ITEMS)
	for fk in extra_f.keys():
		FURNITURE_DEFS[str(fk)] = extra_f[fk]


func get_item(def_id: String) -> Dictionary:
	return ITEMS.get(def_id, {})


func is_keychain_item(def_id: String) -> bool:
	if def_id == "item_lockpick":
		return true
	return str(get_item(def_id).get("cat", "")) == "keycard"


func get_rarity_info(rarity: int) -> Dictionary:
	if rarity == 0:
		return RARITY_META[0]
	return RARITY_META.get(clampi(rarity, 1, 6), RARITY_META[1])


## 搜打撤分档鉴定耗时：品质拉开清晰梯度 + 大格件体积微增 + 轻微随机抖动（制造"久转不出"悬念）
func calc_search_duration(inst: ItemInstance, museum_bonus := false, jitter := true) -> float:
	if inst == null:
		return 0.45
	var grade: int = inst.display_grade()
	var base: float = float(get_rarity_info(grade).get("search_sec", 0.5))
	var sz: Vector2i = inst.get_base_size()
	var cells: int = maxi(1, sz.x * sz.y)
	var size_bonus: float = clampf(float(maxi(0, cells - 2)) * 0.06, 0.0, 0.35) if cells >= 4 else 0.0
	var dur: float = base + size_bonus
	if jitter:
		dur *= randf_range(0.92, 1.08)
	if museum_bonus:
		# 日常白~紫享受全额 15% 提速；传世/大红/奇物仅小幅缩短，保留足量心跳悬念
		dur /= (1.06 if (grade == 0 or grade >= 5) else 1.15)
	return maxf(0.22, dur)


func grade_name(grade: int, category: String) -> String:
	return "赤红" if grade == 6 and category in GearCraft.ROLLABLE else str(get_rarity_info(grade).name)


func get_item_rarity(def_id: String) -> int:
	return int(get_item(def_id).get("rarity", 1))


func get_item_color(def_id: String) -> Color:
	return get_rarity_info(get_item_rarity(def_id)).color


func get_items_by_cat(cat: String) -> Array[String]:
	var out: Array[String] = []
	for k in ITEMS.keys():
		if str((ITEMS[k] as Dictionary).get("cat", "")) == cat:
			out.append(str(k))
	out.sort_custom(func(a: String, b: String) -> bool:
		var da: Dictionary = ITEMS[a]
		var db: Dictionary = ITEMS[b]
		var ra: int = int(da.get("rarity", 1))
		var rb: int = int(db.get("rarity", 1))
		if ra != rb:
			return ra < rb
		return int(da.get("price", 0)) < int(db.get("price", 0))
	)
	return out


func get_weapons_by_tier(min_t: int, max_t: int) -> Array[String]:
	var out: Array[String] = []
	for k in ITEMS.keys():
		var d: Dictionary = ITEMS[k]
		if str(d.get("cat", "")) == "weapon":
			var r: int = int(d.get("rarity", 1))
			if r >= min_t and r <= max_t:
				out.append(str(k))
	return out


func get_armors_by_tier(min_t: int, max_t: int) -> Array[String]:
	var out: Array[String] = []
	for k in ITEMS.keys():
		var d: Dictionary = ITEMS[k]
		if str(d.get("cat", "")) in ["helmet", "armor", "legs"]:
			var r: int = int(d.get("rarity", 1))
			if r >= min_t and r <= max_t:
				out.append(str(k))
	return out


func get_bags_rigs_by_tier(min_t: int, max_t: int) -> Array[String]:
	var out: Array[String] = []
	for k in ITEMS.keys():
		var d: Dictionary = ITEMS[k]
		if str(d.get("cat", "")) in ["bag", "rig"]:
			var r: int = int(d.get("rarity", 1))
			if r >= min_t and r <= max_t:
				out.append(str(k))
	return out


func get_all_accessories() -> Array[String]:
	return get_items_by_cat("accessory")


func get_furniture(furn_id: String) -> Dictionary:
	return FURNITURE_DEFS.get(furn_id, {})


func furnishing_for_relic(relic_id: String) -> String:
	for id: String in FURNITURE_DEFS:
		if FURNITURE_DEFS[id].get("from_relic_id") == relic_id:
			return id
	return ""


func get_girl(girl_id: String) -> Dictionary:
	return GIRL_DEFS.get(girl_id, {})


func get_theme_label(theme_key: String) -> String:
	return str(THEME_NAMES.get(theme_key, "古典通用"))


func get_shop_items(shop_type: String, filter_key: String = "all") -> Array[String]:
	if shop_type == "smith":
		var out: Array[String] = []
		if filter_key in ["all", "ammo_pick"]:
			out.append_array(["pick_copper", "pick_iron", "pick_mithril", "ammo_lead", "ammo_silver_ap", "ammo_abyss_tungsten"])
		if filter_key in ["all", "ranged"]:
			for id in get_items_by_cat("weapon"):
				if str(ITEMS[id].get("wtype", "")) == "ranged":
					out.append(id)
		if filter_key in ["all", "melee"]:
			for id in get_items_by_cat("weapon"):
				if str(ITEMS[id].get("wtype", "")) in ["melee", "magic"]:
					out.append(id)
		if filter_key in ["all", "armor"]:
			out.append_array(get_items_by_cat("helmet"))
			out.append_array(get_items_by_cat("armor"))
			out.append_array(get_items_by_cat("legs"))
		if filter_key in ["all", "bag_rig"]:
			out.append_array(get_items_by_cat("bag"))
			out.append_array(get_items_by_cat("rig"))
		return out
	elif shop_type == "alchemy":
		return ["item_lockpick", "item_rope", "item_torch", "item_platform", "item_bomb", "med_bandage", "med_splint", "med_antidote", "pot_heal", "pot_crimson_elixir", "pot_feather", "key_miner_foreman", "key_spider_sanctum", "key_fungal_lab", "key_dungeon_gold", "key_blood_cellar", "key_crimson_red"]
	return []


func get_furniture_catalog() -> Array[String]:
	var out: Array[String] = []
	for fk in FURNITURE_DEFS.keys():
		var fd: Dictionary = FURNITURE_DEFS[fk]
		if bool(fd.get("abyss_only", false)) or str(fd.get("from_relic_id", "")) != "":
			continue
		out.append(str(fk))
	out.sort_custom(func(a: String, b: String) -> bool:
		var da: Dictionary = FURNITURE_DEFS[a]
		var db: Dictionary = FURNITURE_DEFS[b]
		if str(da.get("theme", "")) != str(db.get("theme", "")):
			return str(da.get("theme", "")) < str(db.get("theme", ""))
		return int(da.get("price", 0)) < int(db.get("price", 0))
	)
	return out
