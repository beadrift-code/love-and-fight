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
		_f("furn_crimson_rug", "暗红绒长毯", 3, 1, 95, 1, 18, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_crimson_rug.png", "哥特绯红 · 舒适 +18。柔软厚实的旧王庭长毯。"),
		_f("furn_wine_cabinet", "橡木藏酒柜", 2, 3, 210, 2, 32, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_wine_cabinet.png", "哥特绯红 · 互动 +32。珍藏百年夜裔佳酿，可邀薇薇安共饮。", {"interactive": true}),
		_f("furn_silk_carpet", "紫丝织纹毯", 3, 1, 100, 1, 20, "spider_silk", "decor",
			"res://assets/sprites/furniture/furn_silk_carpet.png", "蛛丝暗阁 · 舒适 +20。微光流转的柔韧蛛丝地毯。"),
		_f("furn_silk_canopy", "织影流苏幔", 2, 3, 185, 2, 30, "spider_silk", "decor",
			"res://assets/sprites/furniture/furn_silk_canopy.png", "蛛丝暗阁 · 舒适 +30。阿拉克涅偏爱的银丝帷幔。"),
		_f("furn_amber_lamp", "星珀琉璃灯", 1, 2, 125, 1, 24, "spider_silk", "light",
			"res://assets/sprites/furniture/furn_amber_lamp.png", "蛛丝暗阁 · 光源 +24。散发柔和紫晶暖光的琉璃壁灯。"),
		_f("furn_alchemy_shelf", "药剂陈列架", 2, 3, 190, 2, 32, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_alchemy_shelf.png", "幽光炼金 · 互动 +32。摆满草药与玻璃瓶，可与露娜一同配药。", {"interactive": true}),
		_f("furn_glow_lantern", "幽蓝浮光灯", 2, 2, 155, 1, 28, "glow_alchemy", "light",
			"res://assets/sprites/furniture/furn_glow_lantern.png", "幽光炼金 · 吊灯 +28。悬于梁下的淡蓝炼金浮灯。", {"ceiling": true}),
		_f("furn_crystal_cushion", "菌胶软长椅", 3, 2, 165, 1, 28, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_crystal_cushion.png", "幽光炼金 · 舒适 +28。弹性十足的荧光菌胶长椅。"),
		_f("furn_obsidian_brazier", "黑曜炭火盆", 1, 2, 145, 1, 26, "lava_hearth", "light",
			"res://assets/sprites/furniture/furn_obsidian_brazier.png", "熔岩暖巢 · 光源 +26。余火不熄的沉重黑曜石炭盆。"),
		_f("furn_treasure_chest_decor", "鎏金藏币匣", 2, 2, 215, 2, 34, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_treasure_chest_decor.png", "熔岩暖巢 · 互动 +34。装满旧金币的沉重铜匣，伊格妮丝最爱翻看。", {"interactive": true}),
		_f("furn_lava_drape", "赤金纹章挂毯", 2, 3, 180, 2, 30, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_lava_drape.png", "熔岩暖巢 · 舒适 +30。暗红烫金的旧龙裔纹章挂毯。"),
		_f("furn_star_altar", "星图圆桌", 2, 2, 195, 2, 34, "astral_mystic", "decor",
			"res://assets/sprites/furniture/furn_star_altar.png", "星象秘法 · 互动 +34。摊着旧星图的橡木圆桌，可与赛琳夜观星轨。", {"interactive": true}),
		_f("furn_moon_chandelier", "银月吊灯", 2, 2, 185, 2, 32, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_moon_chandelier.png", "星象秘法 · 吊灯 +32。洒下清冷月光的古堡吊灯。", {"ceiling": true}),

		# ==================== 5 件深渊密室/Boss 限定镇宅奢华家具 ====================
		_f("furn_blood_organ", "旧庭管风琴", 3, 3, 680, 99, 62, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_blood_organ.png", "哥特绯红 · 舒适 +62。猩红王庭陷落前曾奏响安魂曲的旧风琴，如今只在月夜为你和薇薇安响起。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_silk_chandelier", "银丝星网灯", 2, 2, 620, 99, 56, "spider_silk", "light",
			"res://assets/sprites/furniture/furn_silk_chandelier.png", "蛛丝暗阁 · 舒适 +56。以秘银蛛丝悬吊的紫晶灯盏，微光柔和，刚好够阿拉克涅夜里穿针引线。", {"abyss_only": true, "luxury": true, "ceiling": true}),
		_f("furn_slime_fountain", "星液石泉", 2, 2, 620, 99, 58, "glow_alchemy", "light",
			"res://assets/sprites/furniture/furn_slime_fountain.png", "幽光炼金 · 舒适 +58。不断涌出淡蓝星液的石泉，水声细碎温和，能替露娜驱散地底百年的寂寞。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_dragon_throne", "烬骨石座", 3, 3, 720, 99, 66, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_dragon_throne.png", "熔岩暖巢 · 舒适 +66。黑曜石与古龙骨铸就的沉重王座，伊格妮丝坐上去时总算有了几分旧日龙裔的威风。", {"abyss_only": true, "luxury": true, "interactive": true}),
		_f("furn_astral_orrery", "黄铜浑天仪", 2, 3, 660, 99, 60, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_astral_orrery.png", "星象秘法 · 舒适 +60。仍在滴答自行运转的铜制星仪，赛琳常在深夜借它眺望镇上幸存者的灯火。", {"abyss_only": true, "luxury": true, "interactive": true}),

		# ==================== 4 件遗物转化奢华家具 ====================
		_f("furn_relic_painting", "旧庭油画框", 2, 3, 1350, 99, 96, "gothic_crimson", "decor",
			"res://assets/sprites/furniture/furn_relic_painting.png", "哥特绯红 · 舒适 +96。经薇尔莉特抹去阴寒怨气后的旧王庭真迹，挂在墙上仿佛整间屋子都有了归宿。", {"from_relic_id": "relic_painting", "luxury": true}),
		_f("furn_relic_heart", "暗月心座", 2, 2, 1800, 99, 118, "astral_mystic", "light",
			"res://assets/sprites/furniture/furn_relic_heart.png", "全主题奢华 · 舒适 +118。曾经撕裂山谷的旧月核心，如今安稳卧在暖光里，像一颗平复下来的心脏。", {"from_relic_id": "relic_heart_of_moon", "luxury": true}),
		_f("furn_relic_idol", "残月金像座", 2, 2, 560, 99, 52, "glow_alchemy", "decor",
			"res://assets/sprites/furniture/furn_relic_idol.png", "幽光炼金 · 舒适 +52。安放在胡桃木座上的纯金古像，微光静谧，令露娜不再害怕遗忘。", {"from_relic_id": "relic_idol", "luxury": true}),
		_f("furn_relic_chalice", "礼拜金爵座", 1, 2, 260, 99, 44, "lava_hearth", "decor",
			"res://assets/sprites/furniture/furn_relic_chalice.png", "熔岩暖巢 · 舒适 +44。擦拭一新的旧礼拜堂圣爵，留在暖光照得到的地方，不再埋没于井底尘灰。", {"from_relic_id": "relic_chalice", "luxury": true}),
	]
	# Salon pieces are one-off commissions, kept out of the ordinary merchant's stock.
	var salon := preload("res://scripts/data/estate_salon.gd")
	var titles := ["绯羽鸣笼","霜枝流泉","瓶中夜堡"]
	var descs := [
		"哥特绯红 · 光源 +45。细银丝编成的尖顶鸟笼，偶有绯红残羽落在笼底，夜深时笼心会亮起微弱暖光。",
		"幽光炼金 · 光源 +50。霜白水晶枝干托起一汪清泉，细碎冰光映满四壁，令潮湿石室也显得通透。",
		"星象秘法 · 光源 +55。吹制玻璃瓶里微缩着灯火长明的暗夜古堡，每一扇小窗都映出安稳的暖芒。",
	]
	for i in salon.RARE.size():
		var key: String=salon.RARE[i]
		list.append(_f(key,titles[i],2,3,salon.COSTS[key],99,45+i*5,
			["gothic_crimson","glow_alchemy","astral_mystic"][i],"light",
			"res://assets/sprites/furniture/%s.png"%key,descs[i],{"commission":true,"luxury":true}))
	for d in list:
		out[str(d["id"])] = d
	var mounts := {
		"royal_orrery": ["astral_mystic", "天球仪展座", "星象秘法 · 舒适 +65。擦拭一新的发条天球仪安放在胡桃木座上，黑铁行星在暖光下缓缓绕行。"],
		"founder_watch": ["gothic_crimson", "领主怀表座", "哥特绯红 · 舒适 +65。初代领主怀表立在绒布展托里，静默的指针像替灰鸦家守着岁月。"],
		"rift_goblet": ["gothic_crimson", "红宝杯展架", "哥特绯红 · 舒适 +65。封渊红宝杯置于黄铜展架之上，烛火穿过暗红杯壁，在墙面投出温润光影。"],
		"fossil_heart": ["lava_hearth", "化石心碑座", "熔岩暖巢 · 舒适 +65。旧月化石心嵌在黑曜石基座里，靠近时仍能感到一丝沉稳的余温。"],
		"oldmoon_astrolabe": ["astral_mystic", "旧月星盘座", "星象秘法 · 舒适 +65。架上展台的旧月星盘终于重见天光，黄铜刻度映出窗外山谷的星影。"],
		"last_chime": ["glow_alchemy", "终祷钟悬架", "幽光炼金 · 舒适 +65。无声终祷钟悬在橡木小架上，风过窗棂时虽不作响，却让整间屋子格外宁静。"],
		"homeward_musicbox": ["spider_silk", "归乡匣展台", "蛛丝暗阁 · 舒适 +65。归乡音乐匣摆在丝绒小台上，拨动发条便有细碎轻柔的旧调在房里回荡。"],
	}
	for stem: String in mounts:
		var id := "furn_" + stem
		var relic_id := "find_" + stem
		var relic: Dictionary = items[relic_id]
		var spec: Array = mounts[stem]
		var height := 3 if stem == "royal_orrery" else 2
		out[id] = _f(id, str(spec[1]), 2, height, relic.sell_value, 99, 65, str(spec[0]), "decor",
			"res://assets/sprites/furniture/%s.png" % id, str(spec[2]), {"from_relic_id":relic_id, "luxury":true})
	return out
