extends RefCounted
## Distinct from sealed antiques and from the pools used by merchants.
const SOURCES := {
	"bat": ["gland", "夜蝠翼腺", 5, 0.08, 1, "炼制羽落疾行灵药。"],
	"slime": ["resin", "胶涎块", 4, 0.12, 1, "封住绷带的纱边。"],
	"goblin_bomber": ["pinion", "矿机小齿轮", 7, 0.17, 1, "打磨成开锁器。"],
	"cave_spider": ["silk", "洞蛛长丝", 6, 0.07, 1, "搓成矿绳。"],
	"skeleton": ["ivory", "旧卫骨片", 5, 0.16, 1, "磨去尖角，制成夹板。"],
	"mimic": ["jaw", "宝箱兽铁颚", 13, 0.42, 2, "回炉得寒铁，供锻造和庄园建设。"],
	"spore_bomber": ["sac", "空孢囊", 8, 0.14, 2, "萃取清毒剂。"],
	"sniper_skeleton": ["lens", "哨戒镜片", 12, 0.09, 2, "镜背的银可回炼成秘银。"],
	"shadow_assassin": ["shade", "影织晶簇", 18, 0.05, 3, "缺深渊血晶时可用于精炼重铸。"],
	"abyss_shieldbearer": ["plate", "深渊残甲", 11, 0.52, 2, "工坊修补护具，最多恢复 12 耐久。两片可回炉换一块寒铁。"],
	"crimson_warlock": ["pact", "绯契残页", 21, 0.09, 3, "从契印里析出深渊血晶。"],
	"lava_golem": ["heart", "熔岩炉心", 22, 0.66, 3, "用炉心熔炼寒铁，供庄园建设。"],
}

static func items() -> Dictionary:
	var catalog := {}
	for entry: Array in SOURCES.values():
		var id := "harvest_" + str(entry[0])
		var heavy: bool = entry[3] >= 0.4
		catalog[id] = {"id":id, "name":entry[1], "cat":"material", "rarity":entry[4],
			"w":2 if heavy else 1, "h":1, "max_stack":4 if heavy else 6, "weight":entry[3],
			"price":entry[2], "sell_value":entry[2], "buyback_tag":"harvest",
			"icon":"res://assets/sprites/items/"+id+".png", "desc":entry[5]}
	return catalog
