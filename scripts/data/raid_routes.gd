class_name RaidRoutes
extends RefCounted

const ROUTES := {
	"shallow": {"name":"浅层矿道", "label":"常规", "color":Color("#8cc7a7"), "tile":Vector2i(80,10),
		"icon":"pick_copper", "landmark":"地表井口", "reward":"白至蓝色物资", "exit":"免费竖井可用", "requirement":0},
	"crypt": {"name":"中层古墓", "label":"危境", "color":Color("#9bb8f1"), "tile":Vector2i(60,78),
		"icon":"key_dungeon_gold", "landmark":"第二层 · 古墓廊桥", "reward":"额外密室 · 蓝紫装备", "exit":"可返程至免费竖井", "requirement":450},
	"abyss": {"name":"深渊直降", "label":"死地", "color":Color("#ee9398"), "tile":Vector2i(105,148),
		"icon":"relic_abyss_core", "landmark":"第三层 · 守坛骑士外围", "reward":"金红装备 · 赤红秘宝", "exit":"普通闸门封锁\n击败守坛骑士可用圣坛", "requirement":1200},
}
const BOSS_OPEN_DAY := {
	"mini_spider_queen": 4,
	"mini_fungal_colossus": 8,
	"mini_crimson_duke": 13,
	"boss_warden": 19,
}
const CRYPT_FARE := 80
const PREMIUM := ["high","locked_safe","locked_vault","puzzle_vault","boss_room","elite","mini","boss"]


static func readiness(slots: Dictionary) -> int:
	var total := 0
	for item: ItemInstance in slots.values():
		if item != null and item.durability != 0: total += item.unit_value()
	return total


static func quote(id: String, value: int, coins: int) -> Dictionary:
	if not ROUTES.has(id): return {"ok":false,"fee":0,"msg":"请选择井口"}
	if id == "abyss" and GameState.day < int(BOSS_OPEN_DAY.boss_warden):
		return {"ok":false,"fee":0,"msg":"第 %d 天开放" % int(BOSS_OPEN_DAY.boss_warden)}
	if value >= int(ROUTES[id].requirement):
		return {"ok":true,"fee":0,"msg":"免费入井"}
	if id == "crypt":
		if GameState.paid_crypt_day == GameState.day: return {"ok":true,"fee":0,"msg":"今日已付维护费"}
		var rate := CRYPT_FARE-20*EstateBusiness.level("winch")
		var fare := "维护费 %s" % GameState.format_money(rate)
		if coins < rate: fare = "维护费差 %s" % GameState.format_money(rate - coins)
		return {"ok":coins >= rate,"fee":rate,"msg":fare}
	return {"ok":false,"fee":0,"msg":"战备还差 %s" % GameState.format_money(int(ROUTES[id].requirement)-value)}


static func gear_grade(rng: RandomNumberGenerator, route: String, depth: int, source: String, blood: bool) -> int:
	var base := GearCraft.roll_grade(rng, depth, source, blood)
	if route == "abyss" and depth == 3 and source in PREMIUM:
		var roll := rng.randf()
		if roll < 0.16: return 6
		if roll < 0.78: return maxi(base,5)
	if route == "crypt" and depth == 2:
		var roll := rng.randf()
		if roll < 0.48: return maxi(base,4)
		if roll < 0.90: return maxi(base,3)
	if route == "shallow" and depth == 1 and source not in ["boss","mini"]: return mini(base,3)
	return base

