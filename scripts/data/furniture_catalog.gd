class_name FurnitureCatalog
extends RefCounted
## 扩充家具目录（+22 件，连同基础 18 件共计 40 件家具）：
## - 覆盖 5 大主题的桌椅/地毯/功能交互台/墙饰
## - 5 件深渊密室/Boss限定镇宅家具 (abyss_only=true, luxury=true)
## - 4 件 T5大金/T6绝密大红转换奢华家具 (from_relic_id, luxury=true)


static func _f(id: String, name: String, tw: int, th: int, price: int, req_rep: int,
		comfort: int, theme: String, role: String, spr: String, desc: String, extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {
		"id": id, "name": name, "tw": tw, "th": th, "price": price, "req_rep": req_rep,
		"comfort": comfort, "theme": theme, "role": role, "ceiling": bool(extra.get("ceiling", false)),
		"sprite": spr, "desc": desc,
	}
	for k in extra.keys():
		d[k] = extra[k]
	return d


static func build_extra() -> Dictionary:
	var out: Dictionary = {}
	var list: Array[Dictionary] = [
		# ==================== 13 件 5 大主题扩充常规家具 ====================
		_f("furn_crimson_rug", "暗红天鹅绒长毯", 3, 1, 95, 1, 18, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_dining_table.png", "【地毯 · 哥特绯红 +18】柔软厚实的血族皇室地毯。"),
		_f("furn_wine_cabinet", "百年血酒橡木柜", 2, 3, 210, 2, 32, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_bookshelf.png", "【互动 · 哥特绯红 +32】珍藏夜裔佳酿，可触发微醺品酒约会！", {"interactive": true}),
		_f("furn_silk_carpet", "紫晶秘银蛛丝毯", 3, 1, 100, 1, 20, "spider_silk", "decor",
			"res://assets/sprites/furniture/furn_silk_hammock.png", "【地毯 · 蛛丝暗阁 +20】微光流转的柔韧蛛丝地毯。"),
		_f("furn_silk_canopy", "织影流苏帷幔", 2, 3, 185, 2, 30, "spider_silk", "decor",
			"res://assets/sprites/furniture/furn_velvet_drape.png", "【陈设 · 蛛丝暗阁 +30】阿拉克涅喜爱的秘银丝幔。"),
		_f("furn_amber_lamp", "星珀琉璃壁灯", 1, 2, 125, 1, 24, "spider_silk", "light",
			"res://assets/sprites/furniture/furn_soul_lantern.png", "【光源 · 蛛丝暗阁 +24】散发柔和紫晶暖光的壁灯。"),
		_f("furn_alchemy_shelf", "荧光魔药陈列架", 2, 3, 190, 2, 32, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_bookshelf.png", "【互动 · 幽光炼金 +32】可与露娜一起调配秘药约会！", {"interactive": true}),
		_f("furn_glow_lantern", "星界水母浮灯", 2, 2, 155, 1, 28, "glow_alchemy", "light",
			"res://assets/sprites/furniture/furn_chandelier.png", "【吊顶光源 · 幽光炼金 +28】漂浮微光的炼金吊灯。", {"ceiling": true}),
		_f("furn_crystal_cushion", "史莱姆软胶沙发", 3, 2, 165, 1, 28, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_jelly_bed.png", "【陈设 · 幽光炼金 +28】弹性极佳的荧光软胶长椅。"),
		_f("furn_obsidian_brazier", "龙炎黑曜火盆", 1, 2, 145, 1, 26, "lava_hearth", "light",
			"res://assets/sprites/furniture/furn_candelabra.png", "【光源 · 熔岩暖巢 +26】永不熄灭的赤红龙炎火盆。"),
		_f("furn_treasure_chest_decor", "炫耀金币宝匣", 2, 2, 215, 2, 34, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_gold_hoard_bed.png", "【互动 · 熔岩暖巢 +34】装满闪亮金币，伊格妮丝最爱数钱约会！", {"interactive": true}),
		_f("furn_lava_drape", "炽焰织金壁挂", 2, 3, 180, 2, 30, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_velvet_drape.png", "【陈设 · 熔岩暖巢 +30】暗红烫金的龙族纹章挂毯。"),
		_f("furn_star_altar", "星象占卜圆桌", 2, 2, 195, 2, 34, "astral_mystic", "decor",
			"res://assets/sprites/furniture/furn_dining_table.png", "【互动 · 星象秘法 +34】可与赛琳共览星图触发占卜约会！", {"interactive": true}),
		_f("furn_moon_chandelier", "银月星辉吊灯", 2, 2, 185, 2, 32, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_chandelier.png", "【吊顶光源 · 星象秘法 +32】洒下清冷月光的古堡吊灯。", {"ceiling": true}),

		# ==================== 5 件深渊密室/Boss 限定镇宅奢华家具 ====================
		_f("furn_blood_organ", "绝密家具·血族大管风琴", 3, 3, 680, 99, 62, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_vanity_mirror.png", "【深渊限定 · 哥特绯红 +62】满星爱巢必备！可触发月夜合奏约会！", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_silk_chandelier", "绝密家具·织影星网吊灯", 2, 2, 620, 99, 56, "spider_silk", "light",
			"res://assets/sprites/furniture/furn_chandelier.png", "【深渊限定 · 蛛丝暗阁 +56】秘银丝编织的绝世水晶吊灯。", {"abyss_only": true, "luxury": true, "ceiling": true}),
		_f("furn_slime_fountain", "绝密家具·星界荧光喷泉", 2, 2, 620, 99, 58, "glow_alchemy", "light",
			"res://assets/sprites/furniture/furn_cauldron.png", "【深渊限定 · 幽光炼金 +58】源源涌出星辉魔液的奇观喷泉。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_dragon_throne", "绝密家具·烬龙骸骨王座", 3, 3, 720, 99, 66, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_fireplace.png", "【深渊限定 · 熔岩暖巢 +66】震慑深渊的纯金黑曜石龙王座！", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_astral_orrery", "绝密家具·古神星界浑天仪", 2, 3, 660, 99, 60, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_soul_lantern.png", "【深渊限定 · 星象秘法 +60】自动推演深渊星轨的绝世奇器！", {"abyss_only": true, "luxury": true, "interactive": true}),

		# ==================== 4 件 T5大金/T6大红转换的奢华镇宅家具 ====================
		_f("furn_relic_painting", "奢华挂画·血族始祖古画", 2, 3, 1350, 99, 70, "gothic_crimson", "decor",
			"res://assets/sprites/items/relic_painting.png", "【T6大红转化 · 哥特绯红 +70】将深渊大红直接挂进爱巢，瞬间冲刺5★！", {"from_relic_id": "relic_painting", "luxury": true}),
		_f("furn_relic_heart", "奢华圣座·暗月之心水晶座", 2, 2, 1800, 99, 75, "astral_mystic", "light",
			"res://assets/sprites/items/relic_heart_of_moon.png", "【T6大红转化 · 全主题顶级奢华 +75】令任意窝点直达满星的稀世珍宝！", {"from_relic_id": "relic_heart_of_moon", "luxury": true}),
		_f("furn_relic_idol", "奢华雕像·暗月古神金像", 2, 2, 560, 99, 52, "glow_alchemy", "decor",
			"res://assets/sprites/items/relic_idol.png", "【T5大金转化 · 幽光炼金 +52】闪耀着古神微光的纯金神像。", {"from_relic_id": "relic_idol", "luxury": true}),
		_f("furn_relic_chalice", "奢华供杯·黄金祭礼圣爵", 1, 2, 260, 99, 44, "lava_hearth", "decor",
			"res://assets/sprites/items/relic_chalice.png", "【T4古董转化 · 熔岩暖巢 +44】陈列于室内的帝国黄金圣爵。", {"from_relic_id": "relic_chalice", "luxury": true}),
	]
	for d in list:
		out[str(d["id"])] = d
	return out
