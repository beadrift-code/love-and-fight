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


static func build_extra(items: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var list: Array[Dictionary] = [
		# ==================== 13 件 5 大主题扩充常规家具 ====================
		_f("furn_crimson_rug", "暗红天鹅绒长毯", 3, 1, 95, 1, 18, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_crimson_rug.png", "【地毯 · 哥特绯红 +18】柔软厚实的血族皇室地毯。"),
		_f("furn_wine_cabinet", "百年血酒橡木柜", 2, 3, 210, 2, 32, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_wine_cabinet.png", "【互动 · 哥特绯红 +32】珍藏夜裔佳酿，可触发微醺品酒约会！", {"interactive": true}),
		_f("furn_silk_carpet", "紫晶秘银蛛丝毯", 3, 1, 100, 1, 20, "spider_silk", "decor",
			"res://assets/sprites/furniture/furn_silk_carpet.png", "【地毯 · 蛛丝暗阁 +20】微光流转的柔韧蛛丝地毯。"),
		_f("furn_silk_canopy", "织影流苏帷幔", 2, 3, 185, 2, 30, "spider_silk", "decor",
			"res://assets/sprites/furniture/furn_silk_canopy.png", "【陈设 · 蛛丝暗阁 +30】阿拉克涅喜爱的秘银丝幔。"),
		_f("furn_amber_lamp", "星珀琉璃壁灯", 1, 2, 125, 1, 24, "spider_silk", "light",
			"res://assets/sprites/furniture/furn_amber_lamp.png", "【光源 · 蛛丝暗阁 +24】散发柔和紫晶暖光的壁灯。"),
		_f("furn_alchemy_shelf", "荧光魔药陈列架", 2, 3, 190, 2, 32, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_alchemy_shelf.png", "【互动 · 幽光炼金 +32】可与露娜一起调配秘药约会！", {"interactive": true}),
		_f("furn_glow_lantern", "星界水母浮灯", 2, 2, 155, 1, 28, "glow_alchemy", "light",
			"res://assets/sprites/furniture/furn_glow_lantern.png", "【吊顶光源 · 幽光炼金 +28】漂浮微光的炼金吊灯。", {"ceiling": true}),
		_f("furn_crystal_cushion", "史莱姆软胶沙发", 3, 2, 165, 1, 28, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_crystal_cushion.png", "【陈设 · 幽光炼金 +28】弹性极佳的荧光软胶长椅。"),
		_f("furn_obsidian_brazier", "龙炎黑曜火盆", 1, 2, 145, 1, 26, "lava_hearth", "light",
			"res://assets/sprites/furniture/furn_obsidian_brazier.png", "【光源 · 熔岩暖巢 +26】永不熄灭的赤红龙炎火盆。"),
		_f("furn_treasure_chest_decor", "炫耀金币宝匣", 2, 2, 215, 2, 34, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_treasure_chest_decor.png", "【互动 · 熔岩暖巢 +34】装满闪亮金币，伊格妮丝最爱数钱约会！", {"interactive": true}),
		_f("furn_lava_drape", "炽焰织金壁挂", 2, 3, 180, 2, 30, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_lava_drape.png", "【陈设 · 熔岩暖巢 +30】暗红烫金的龙族纹章挂毯。"),
		_f("furn_star_altar", "星象占卜圆桌", 2, 2, 195, 2, 34, "astral_mystic", "decor",
			"res://assets/sprites/furniture/furn_star_altar.png", "【互动 · 星象秘法 +34】可与赛琳共览星图触发占卜约会！", {"interactive": true}),
		_f("furn_moon_chandelier", "银月星辉吊灯", 2, 2, 185, 2, 32, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_moon_chandelier.png", "【吊顶光源 · 星象秘法 +32】洒下清冷月光的古堡吊灯。", {"ceiling": true}),

		# ==================== 5 件深渊密室/Boss 限定镇宅奢华家具 ====================
		_f("furn_blood_organ", "血族大管风琴", 3, 3, 680, 99, 62, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_blood_organ.png", "哥特绯红 · 舒适 +62。猩红王庭陷落前曾奏响安魂曲的旧风琴，如今只在月夜为你和薇薇安响起。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_silk_chandelier", "织影星网吊灯", 2, 2, 620, 99, 56, "spider_silk", "light",
			"res://assets/sprites/furniture/furn_silk_chandelier.png", "蛛丝暗阁 · 舒适 +56。以秘银蛛丝悬吊的紫晶灯盏，微光柔和，刚好够阿拉克涅夜里穿针引线。", {"abyss_only": true, "luxury": true, "ceiling": true}),
		_f("furn_slime_fountain", "星界荧光喷泉", 2, 2, 620, 99, 58, "glow_alchemy", "light",
			"res://assets/sprites/furniture/furn_slime_fountain.png", "幽光炼金 · 舒适 +58。不断涌出淡蓝星液的石泉，水声细碎温和，能替露娜驱散地底百年的寂寞。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_dragon_throne", "烬龙骸骨王座", 3, 3, 720, 99, 66, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_dragon_throne.png", "熔岩暖巢 · 舒适 +66。黑曜石与古龙骨铸就的沉重王座，伊格妮丝坐上去时总算有了几分旧日龙裔的威风。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_astral_orrery", "古神星界浑天仪", 2, 3, 660, 99, 60, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_astral_orrery.png", "星象秘法 · 舒适 +60。仍在滴答自行运转的铜制星仪，赛琳常在深夜借它眺望镇上幸存者的灯火。", {"abyss_only": true, "luxury": true, "interactive": true}),

		# ==================== 4 件遗物转化奢华家具 ====================
		_f("furn_relic_painting", "血族始祖古画（装裱）", 2, 3, 1350, 99, 70, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_relic_painting.png", "哥特绯红 · 舒适 +70。经薇尔莉特抹去阴寒怨气后的旧王庭真迹，挂在墙上仿佛整间屋子都有了归宿。", {"from_relic_id": "relic_painting", "luxury": true}),
		_f("furn_relic_heart", "暗月之心圣座", 2, 2, 1800, 99, 75, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_relic_heart.png", "全主题奢华 · 舒适 +75。曾经撕裂山谷的旧月核心，如今安稳卧在暖光里，像一颗平复下来的心脏。", {"from_relic_id": "relic_heart_of_moon", "luxury": true}),
		_f("furn_relic_idol", "暗月古神金像（供座）", 2, 2, 560, 99, 52, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_relic_idol.png", "幽光炼金 · 舒适 +52。安放在胡桃木座上的纯金古像，微光静谧，令露娜不再害怕遗忘。", {"from_relic_id": "relic_idol", "luxury": true}),
		_f("furn_relic_chalice", "黄金祭礼圣爵（陈列）", 1, 2, 260, 99, 44, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_relic_chalice.png", "熔岩暖巢 · 舒适 +44。擦拭一新的旧礼拜堂圣爵，留在暖光照得到的地方，不再埋没于井底尘灰。", {"from_relic_id": "relic_chalice", "luxury": true}),
	]
	for d in list:
		out[str(d["id"])] = d
	var mounts := {"royal_orrery":"astral_mystic", "founder_watch":"gothic_crimson",
		"rift_goblet":"gothic_crimson", "fossil_heart":"lava_hearth", "oldmoon_astrolabe":"astral_mystic",
		"last_chime":"glow_alchemy", "homeward_musicbox":"spider_silk"}
	for stem: String in mounts:
		var id := "furn_" + stem
		var relic_id := "find_" + stem
		var relic: Dictionary = items[relic_id]
		var height := 3 if stem == "royal_orrery" else 2
		out[id] = _f(id, relic.name, 2, height, relic.sell_value, 99, 65, mounts[stem], "decor",
			"res://assets/sprites/furniture/%s.png" % id, relic.desc, {"from_relic_id":relic_id, "luxury":true})
	return out
