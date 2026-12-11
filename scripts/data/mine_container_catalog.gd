class_name MineContainerCatalog
extends RefCounted
## Each entry represents a physical search point. The numbered atlas cells use this order.

const ATLAS := preload("res://assets/sprites/furniture/mine_search_sites.png")
const BACKDROPS := preload("res://assets/sprites/furniture/mine_site_backdrops.png")
const COLS := 7
const CELL := Vector2i(44, 40)
const BACKDROP_CELL := Vector2i(112, 64)
const LOCKABLE := [[1, 2, 4], [7, 9], [10, 13, 14], [15, 17, 19], [21, 22, 24], [25, 28, 29]]
const THEMES := ["矿工宿舍", "坍塌运输线", "地下民居", "废弃医务室", "旧军械哨站", "遗弃礼拜堂", "天然洞穴"]
const LIGHTS := [Color("#e7b37b"), Color("#bfc4b1"), Color("#e2ad85"), Color("#a7d7a5"), Color("#c3c4d6"), Color("#d6a7b8"), Color("#7bc5cc")]
# Display name, museum source, slot, chance per search, noise radius, search speed multiplier.
const PROFILES := [
	["遗落挎包", "supplies", "med_bandage", 0.48, 36.0, 0.74],
	["工班换衣柜", "locker", "@local", 0.86, 68.0, 0.91],
	["床底木匣", "locker", "@local", 0.72, 42.0, 0.82],
	["搪瓷饭盒", "supplies", "med_bandage", 0.32, 39.0, 0.73],
	["工班挂墙工具柜", "tools", "item_torch", 0.76, 75.0, 1.10],
	["翻倒矿车", "supplies", "ore_iron", 0.81, 91.0, 1.04],
	["运货麻袋", "supplies", "item_platform", 0.70, 40.0, 0.83],
	["封铅货箱", "vault", "@fine", 0.39, 94.0, 1.16],
	["挂钩工具包", "tools", "item_torch", 0.66, 51.0, 0.82],
	["报废驾驶舱储物格", "tools", "@local", 0.61, 69.0, 0.96],
	["硬木衣柜", "locker", "@local", 0.76, 70.0, 1.12],
	["五斗柜", "supplies", "@local", 0.61, 62.0, 1.04],
	["餐具柜", "cellar", "@local", 0.70, 78.0, 1.08],
	["砌墙壁橱", "strongbox", "@fine", 0.32, 52.0, 1.06],
	["蒙尘旅行箱", "cellar", "@local", 0.83, 50.0, 0.94],
	["玻璃药柜", "medical", "pot_heal", 0.53, 70.0, 1.03],
	["医师急救箱", "medical", "med_bandage", 0.82, 48.0, 0.79],
	["菌丝标本柜", "medical", "@fine", 0.37, 52.0, 1.15],
	["铜制试剂托盘", "medical", "med_antidote", 0.61, 42.0, 0.84],
	["隔离封存冷匣", "medical", "pot_crimson_elixir", 0.28, 87.0, 1.20],
	["墨绿弹药箱", "armory", "ammo_lead", 0.77, 72.0, 1.01],
	["制式枪架柜", "armory", "@fine", 0.39, 82.0, 1.17],
	["军官书桌抽屉", "armory", "@local", 0.63, 51.0, 0.89],
	["随军维修匣", "armory", "ammo_lead", 0.57, 67.0, 0.94],
	["封锁军械柜", "armory", "ammo_silver_ap", 0.46, 93.0, 1.21],
	["祭坛献金匣", "chapel", "@local", 0.83, 51.0, 0.93],
	["礼拜祭衣柜", "chapel", "@local", 0.63, 72.0, 1.12],
	["壁龛经卷架", "chapel", "@fine", 0.40, 45.0, 0.89],
	["铭文圣物匣", "chapel", "@prize", 0.24, 76.0, 1.14],
	["封蜡石棺", "chapel", "@prize", 0.36, 104.0, 1.29],
	["岩缝藏包", "supplies", "item_torch", 0.58, 31.0, 0.79],
	["碎石下暗格", "tools", "@fine", 0.28, 57.0, 1.06],
	["兽巢残骸", "supplies", "@local", 0.43, 35.0, 0.88],
	["根须裹匣", "strongbox", "@fine", 0.34, 61.0, 1.12],
	["水蚀凹穴", "tools", "ore_copper", 0.71, 34.0, 0.74],
]


static func scene_theme(biome: String, depth: int, roll: int) -> int:
	if depth == 1:
		return [0, 0, 1, 1, 2, 3, 6][roll % 7]
	match biome:
		"catacombs": return [2, 4, 5, 5, 6][roll % 5]
		"fungal": return [2, 3, 3, 4, 6][roll % 5]
		"crimson_abyss": return [1, 2, 4, 4, 5, 6][roll % 6]
	return roll % THEMES.size()


static func profile_for_site(theme: int, variant: int, locked: bool) -> int:
	if not locked: return theme * 5 + variant
	# A lock needs a physical cabinet or fastener. An open crevice cannot take a key.
	var locked_theme := 4 if theme == 6 else theme
	var candidates: Array = LOCKABLE[locked_theme]
	return int(candidates[variant % candidates.size()])


static func family(index: int) -> int:
	return index / 5


static func frame(index: int, state: int) -> Vector2i:
	return Vector2i(index % COLS, index / COLS * 3 + state)


static func icon(index: int) -> AtlasTexture:
	var region := AtlasTexture.new()
	region.atlas = ATLAS
	region.region = Rect2(Vector2(frame(index, 0) * CELL), Vector2(CELL))
	return region


static func source_for_title(title: String) -> String:
	for profile: Array in PROFILES:
		if profile[0] == title: return profile[1]
	return ""


static func is_concealed(world: TileWorld, chest: Dictionary) -> bool:
	var cover: Vector2i = chest.get("cover", Vector2i(-1, -1))
	return world.in_bounds(cover.x, cover.y) and world.is_solid(cover.x, cover.y)
