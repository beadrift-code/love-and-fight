extends RefCounted
## Goods from the mine before the gates were sealed. Source keys are shared by the
## chest roll and the museum so a catalogue clue always points to a real container.

const SOURCES := {
	"locker": "浅层更衣柜", "tools": "铁箍工具匣", "supplies": "矿工木箱或补给箱",
	"medical": "炼金药剂木柜", "cellar": "血族酒窖橡木桶", "armory": "旧军械弹药箱",
	"strongbox": "镀金密藏铁匣", "vault": "上锁铁箱或密库", "chapel": "符文密室或守坛宝库"
}
const LEGACY_SOURCES := {
	"ore_copper": "浅层铜矿脉", "ore_iron": "矿道铁矿脉", "ore_mithril": "秘银矿脉",
	"ore_gold": "深层金矿脉", "ore_bloodstone": "深渊血晶矿脉",
	"relic_chalice": "精英守卫的战利品袋", "relic_idol": "宝箱怪或菌窟的腐菌巨像",
	"relic_abyss_core": "守坛骑士的战利品袋", "relic_painting": "猩红大公爵的战利品",
	"relic_heart_of_moon": "守坛骑士的战利品"
}

const VOLUMES := [
	preload("res://scripts/data/museum/01_everyday.json"),
	preload("res://scripts/data/museum/02_trade.json"),
	preload("res://scripts/data/museum/03_instruments.json"),
	preload("res://scripts/data/museum/04_antiques.json"),
	preload("res://scripts/data/museum/05_heirlooms.json"),
	preload("res://scripts/data/museum/06_treasures.json")
]
const DEPTH_NAMES := ["", "浅层", "中层", "深层"]
# A variety quota describes the catalogue. These separate weights control each search.
const DEPTH_WEIGHTS := [
	[], [0, 68, 27, 5, 0, 0, 0], [0, 42, 34, 17, 6, 1, 0], [0, 26, 29, 27, 13, 4.6, 0.4]
]
const LEGACY_ROUTES := {
	"ore_copper": ["tools", [1]], "ore_iron": ["supplies", [1, 2]],
	"ore_mithril": ["tools", [2, 3]], "ore_gold": ["tools", [2, 3]],
	"ore_bloodstone": ["strongbox", [3]], "relic_chalice": ["chapel", [2, 3]],
	"relic_idol": ["strongbox", [2, 3]], "relic_abyss_core": ["chapel", [3]],
	"relic_painting": ["vault", [3]], "relic_heart_of_moon": ["chapel", [3]]
}
const FIRST_FIND_DEPTHS := {
	"locker": [1], "tools": [1, 2, 3], "supplies": [1, 2, 3], "medical": [1, 2, 3],
	"armory": [2, 3], "cellar": [1, 2, 3], "chapel": [1, 2, 3],
	"strongbox": [2, 3], "vault": [2, 3]
}
static var _pools: Dictionary = {}

# id, name, rarity, cells, stack limit, kilograms, base sale, buyback group, source, inscription
const FINDS := [
	["shift_tally", "矿工换班牌", 1, Vector2i.ONE, 6, 0.06, 8, "ore", "locker",
		"牌角磕掉了一块，绳孔下还读得到班号十七。工头收齐一钩铜牌，才许关升降笼的门。"],
	["wick_spool", "煤油灯芯轴", 1, Vector2i.ONE, 4, 0.09, 7, "ore", "tools",
		"棉芯绕在两片榉木盘之间，末端有黑色指印。夜班灯房每天只许凭熄灭的旧灯领一轴。"],
	["chalk_reel", "测线粉盒", 2, Vector2i.ONE, 2, 0.24, 22, "ore", "tools",
		"拉出麻线会沾上盒内的蓝粉。矿务局的测工靠它在湿石壁上弹出平直的枕木线。"],
	["tram_punch", "矿车票钳", 2, Vector2i(1,2), 1, 0.31, 28, "ore", "locker",
		"钳口咬出的半月缺口属于末班车。车站停运后，检票员把它挂回了更衣柜的钉子上。"],
	["fuse_plug", "瓷芯保险塞", 1, Vector2i.ONE, 4, 0.08, 11, "ore", "tools",
		"粗瓷头上留着两圈指槽。升降机电房保留熔断的铜丝，用来核对那一夜的停机时刻。"],
	["cage_hook", "空笼铃钩", 1, Vector2i.ONE, 3, 0.16, 9, "ore", "tools",
		"弯钩内缘被铃索磨得发亮。井底连拉三声，绞车工就知道该放下一只空笼。"],
	["canteen_lid", "搪瓷饭盒盖", 1, Vector2i.ONE, 3, 0.11, 6, "civil", "supplies",
		"蓝边掉了一角，内侧划着一条代表夜班的短线。鸦镇厨房据此把迟到的那份汤留在灶边。"],
	["pay_envelope", "鸦镇工钱封", 1, Vector2i.ONE, 5, 0.02, 10, "civil", "locker",
		"旧封套已经发空，蜡上还有矿务所的鸦脚印。升井那天，工人凭封套上的班次领钱。"],
	["stretcher_buckle", "担架帆布扣", 2, Vector2i.ONE, 3, 0.13, 19, "civil", "medical",
		"一截染褐的帆布还穿在双针扣里。井下救护队把两根坑木和这副扣带扎成担架。"],
	["tea_strainer", "银丝茶漏", 2, Vector2i.ONE, 2, 0.09, 32, "antique", "cellar",
		"细丝编成的小漏斗恰好架在酒盏上。管家用它滤除香料酒里的丁香，盘口因此泛红。"],
	["dose_spoon", "分厘药匙", 2, Vector2i.ONE, 2, 0.05, 24, "civil", "medical",
		"柄上的刻度磨花了。露娜还记得先生用指背把匙里的粉轻轻刮平。"],
	["pump_gauge", "排水泵压力表", 3, Vector2i(1,2), 1, 0.62, 78, "ore", "tools",
		"红针停在警戒线上，螺纹里卡着黑泥。抽水房失守时，值班机匠只来得及拧下这块表。"],
	["chem_retort", "曲颈蒸馏甑", 3, Vector2i(2,1), 1, 0.38, 92, "civil", "medical",
		"玻璃长颈上的三道蓝痕是接瓶的旧水位。矿医用它蒸出清水，给受伤的眼睛冲去石灰。"],
	["telegram_key", "井下发报键", 3, Vector2i(2,1), 1, 0.84, 106, "ore", "armory",
		"黄铜触点越靠近边缘越亮。守备队的最后一班报务员总从右侧伸手敲键。"],
	["choir_fork", "唱诗班定音叉", 3, Vector2i(1,2), 1, 0.22, 114, "antique", "chapel",
		"银臂上刻着旧礼拜堂的钟名。唱诗班入井避难时带走了它，祭台下仍听得见同音的回响。"],
	["star_sextant", "黄铜六分仪", 4, Vector2i(2,2), 1, 1.18, 246, "antique", "strongbox",
		"弧尺在北星的位置磨出一道白痕。海路断绝后，领航员把它押给矿务局换了一家人的车票。"],
	["rook_seal", "黑鸦议会印玺", 4, Vector2i(1,2), 1, 0.74, 288, "antique", "vault",
		"黑石鸦像下压着反刻的三扇门。每张准许镇民迁入古堡的通行证都曾盖过这枚印。"],
	["tide_clock", "旧月潮汐座钟", 5, Vector2i(2,3), 1, 2.85, 610, "antique", "chapel",
		"钟面下有一艘小船随月轮升降。礼拜堂沉入矿渊多年，它仍在预报地面那片早已干涸的潮汐。"]
]


static func build_all() -> Dictionary:
	var items := {}
	for line: Array in FINDS:
		var depths: Array = FIRST_FIND_DEPTHS[line[8]]
		if line[0] == "tide_clock": depths = [2, 3]
		var item := _definition("find_" + str(line[0]), line[1], line[2], line[3], line[4],
			line[5], line[6], line[7], line[8], depths, line[9])
		items[item.id] = item
	for volume in VOLUMES.size():
		var groups: Array = VOLUMES[volume].data
		for group: Dictionary in groups:
			for entry: Dictionary in group.items:
				var dims := str(entry.size).split("x")
				var item := _definition("find_" + str(entry.id), entry.name, volume + 1,
					Vector2i(int(dims[0]), int(dims[1])), int(entry.stack), float(entry.grams) / 1000.0,
					int(entry.value), group.market, group.source, group.depths, entry.lore)
				items[item.id] = item
	return items


static func _definition(id: String, title: String, rarity: int, dims: Vector2i, stack: int,
		kg: float, value: int, market: String, source: String, depths: Array, lore: String) -> Dictionary:
	return {"id": id, "name": title, "cat": "loot", "rarity": rarity, "w": dims.x, "h": dims.y,
		"max_stack": stack, "weight": kg, "sell_value": value, "price": value, "buyback_tag": market,
		"museum_source": source, "museum_depths": PackedInt32Array(depths), "desc": lore,
		"icon": "res://assets/sprites/items/%s.png" % id}


static func index_chests(items: Dictionary) -> void:
	_pools.clear()
	for id: String in LEGACY_ROUTES:
		var route: Array = LEGACY_ROUTES[id]
		items[id]["museum_source"] = route[0]
		items[id]["museum_depths"] = PackedInt32Array(route[1])
		items[id]["other_source"] = LEGACY_SOURCES[id]
	for item: Dictionary in items.values():
		if item.cat != "loot": continue
		var source: String = item.museum_source
		var depths: PackedInt32Array = item.museum_depths
		var names := PackedStringArray()
		if not _pools.has(source): _pools[source] = {}
		var source_pool: Dictionary = _pools[source]
		for depth in depths:
			names.append(DEPTH_NAMES[depth])
			if not source_pool.has(depth): source_pool[depth] = {}
			var by_grade: Dictionary = source_pool[depth]
			if not by_grade.has(item.rarity): by_grade[item.rarity] = []
			by_grade[item.rarity].append(item.id)
		var floors := "全矿层" if depths.size() == 3 else "、".join(names)
		item["source"] = SOURCES[source] if source == "locker" else "%s · %s" % [floors, SOURCES[source]]


static func chest_source(category: String, title: String) -> String:
	match title:
		"浅层更衣柜": return "locker"
		"红卡封存密库", "始祖密室宝箱": return "vault"
		"铁箍工具匣": return "tools"
		"旧军械弹药箱": return "armory"
		"炼金药剂木柜": return "medical"
		"血族酒窖橡木桶": return "cellar"
	var source := MineContainerCatalog.source_for_title(title)
	if not source.is_empty(): return source
	match category:
		"normal": return "supplies"
		"high": return "strongbox"
		"locked_safe", "locked_vault": return "vault"
		"puzzle_vault", "boss_room": return "chapel"
	return ""


static func roll(rng: RandomNumberGenerator, source: String, depth: int, min_rank := 1,
		max_rank := 6, luck := 1.0) -> String:
	var source_pool: Dictionary = _pools.get(source, {})
	var pool: Dictionary = source_pool.get(depth, {})
	if pool.is_empty(): return ""
	var weights: Array = DEPTH_WEIGHTS[depth]
	var total := 0.0
	for rank in range(min_rank, max_rank + 1):
		if pool.has(rank):
			total += float(weights[rank]) * (luck if rank >= 4 else 1.0)
	if total <= 0:
		# Even a shallow puzzle cache rewards the best available local find.
		for rank in range(min_rank - 1, 0, -1):
			if pool.has(rank) and float(weights[rank]) > 0:
				var lower: Array = pool[rank]
				return lower[rng.randi_range(0, lower.size() - 1)]
		return ""
	var ticket := rng.randf() * total
	for rank in range(min_rank, max_rank + 1):
		if not pool.has(rank) or float(weights[rank]) <= 0: continue
		ticket -= float(weights[rank]) * (luck if rank >= 4 else 1.0)
		if ticket <= 0.000001:
			var choices: Array = pool[rank]
			return choices[rng.randi_range(0, choices.size() - 1)]
	return ""
