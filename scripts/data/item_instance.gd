class_name ItemInstance
extends RefCounted
## 塔科夫/暗区式多尺寸网格物品实例：支持 90° 旋转、堆叠、耐久度、投保标记与摸箱搜索鉴定状态

# The replacements keep the same tier, 2×4 footprint and socket family.
const RETIRED_IDS := {
	"wpn_astral_staff": "wpn_mace_t4_inquisitor",
	"wpn_void_scepter": "wpn_sword_t6_sovereign",
}

static var _next_uid: int = 1000

var uid: int = 0
var def_id: String = ""
var for_auction := false
var cost_basis := 0  # Purchase and repair cost of this physical stack, in copper.
var count: int = 1
var raid_count := 0  # Units of this stack found on the current expedition.
var treasure_revealed := false
const Finish := preload("res://scripts/data/clock_finish.gd")
var finish := {}
var quality := 1
var forge_value_limit := -1
var affixes: Array[Dictionary] = []
# A socket holds the serialized physical part, including its UID and insurance.
var sockets: Dictionary = {}
var _case_grid: GridInventory
var rotated: bool = false
var gx: int = 0
var gy: int = 0
var insured: bool = false
var starter_cover := false
var issued := false  # Free expedition supplies keep their origin independently of insurance.
var durability: float = -1.0  # -1 = 无耐久消耗；>=0 表示护甲/头盔当前耐久
var searched: bool = true     # 摸箱容器中初始为 false，搜索读条完成后变为 true


static func create(p_def_id: String, p_count: int = 1, p_insured: bool = false, p_searched: bool = true) -> ItemInstance:
	var inst := ItemInstance.new()
	_next_uid += 1
	inst.uid = _next_uid
	inst.def_id = p_def_id
	inst.count = maxi(1, p_count)
	inst.insured = p_insured
	inst.searched = p_searched
	var d: Dictionary = _lookup_def(p_def_id)
	if d.has("max_durability"):
		inst.durability = float(d["max_durability"])
	return inst


static func starter(id: String) -> ItemInstance:
	var item := create(id,1,true)
	item.starter_cover=true
	return item


func cover_eligible() -> bool:
	return _lookup_def(def_id).get("cat","") not in ["ammo","tool","consumable"]


static func _lookup_def(p_def_id: String) -> Dictionary:
	if Engine.get_main_loop() != null:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root.has_node("ItemDB"):
			var db: Node = tree.root.get_node("ItemDB")
			return db.call("get_item", p_def_id)
	return {}


func get_base_size() -> Vector2i:
	var d: Dictionary = _lookup_def(def_id)
	if not d.is_empty():
		return Vector2i(int(d.get("w", 1)), int(d.get("h", 1)))
	return Vector2i(1, 1)


func get_size_for_rot(p_rot: bool) -> Vector2i:
	var bs: Vector2i = get_base_size()
	if p_rot and bs.x != bs.y:
		return Vector2i(bs.y, bs.x)
	return bs


func get_size() -> Vector2i:
	return get_size_for_rot(rotated)


func can_rotate() -> bool:
	var bs: Vector2i = get_base_size()
	return bs.x != bs.y


func get_weight_kg() -> float:
	var d: Dictionary = _lookup_def(def_id)
	var weight := float(d.get("weight", 0.3)) * (1.0 - bonus("light") * 0.01) * count + float(d.get("pack_weight", 0.0))
	for part: Dictionary in sockets.values():
		weight += float(_lookup_def(part.def_id).get("weight", 0))
	return weight


func display_grade() -> int:
	var d := _lookup_def(def_id)
	return quality if d.get("cat") in GearCraft.ROLLABLE else int(d.get("rarity", 1))


func bonus(key: String) -> int:
	var value := 0
	for a in affixes:
		if a.id == key or GearCraft.SEAL_EFFECT.get(a.id,"") == key: value += int(a.value)
	for part: Dictionary in sockets.values():
		value += int(GearCraft.PARTS[part.def_id][6].get(key, 0))
	return value


func roll_gear(grade: int, rng: RandomNumberGenerator) -> void:
	var d := _lookup_def(def_id)
	if d.get("cat") not in GearCraft.ROLLABLE: return
	var condition := durability / get_max_durability() if get_max_durability() > 0 else -1.0
	quality = clampi(grade, 1, 6)
	affixes = GearCraft.roll_affixes(d, quality, rng)
	if condition >= 0: durability = get_max_durability() * clampf(condition, 0, 1)


func unit_value() -> int:
	if issued: return 0
	var d := _lookup_def(def_id)
	var base := float(d.get("sell_value", d.get("price", 10)))
	var total := base * (1.0 + Finish.bonus(finish)*.01)
	if not affixes.is_empty():
		var sum := 0.0
		for a in affixes: sum += float(a.value) / GearCraft.AFFIX[a.id][2]
		total += base * (float(GearCraft.QUALITY_SCALE[quality]) - 1.0) * sum / affixes.size()
	# Forging changes combat stats. Cap the resale premium before counting fittings.
	if forge_value_limit >= 0: total = minf(total,forge_value_limit)
	for part: Dictionary in sockets.values(): total += float(GearCraft.PARTS[part.def_id][4])
	return roundi(total)


func combat_definition() -> Dictionary:
	var base := _lookup_def(def_id)
	if base.get("cat") != "weapon" or (affixes.is_empty() and sockets.is_empty()): return base
	var d := base.duplicate()
	d.damage = maxi(1, roundi(float(base.damage) * (1 + bonus("polish") * 0.01)))
	d.skill_armor_mult = 1 + bonus("breaker") * 0.01
	d.armor_dmg = float(base.get("armor_dmg",10)) * float(d.skill_armor_mult)
	d.pen_level = int(base.get("pen_level",1)) + bonus("pen")
	d.crit_chance = float(base.get("crit_chance",0.12)) + bonus("crit") * 0.01
	d.cooldown = float(base.get("cooldown",0.35)) / (1 + bonus("speed") * 0.01)
	d.noise = float(base.get("noise",52)) * noise_factor()
	d.mag_size = magazine_capacity()
	if base.has("proj_speed"): d.proj_speed = base.proj_speed * (1 + bonus("velocity") * 0.01)
	return d


func noise_factor() -> float:
	return (1 - bonus("hush") * 0.01) * (1 - bonus("quiet") * 0.01)


func ammo_penetration_bonus(ammunition: Dictionary) -> int:
	var minimum := int(ammunition.get("bonus_pen",0))
	return maxi(minimum, int(ammunition.get("pen_level",1)) - int(_lookup_def(def_id).get("pen_level",1)))


func magazine_capacity(excluding_slots: Array = [], fitting_bonus := 0) -> int:
	var extra := bonus("mag") + fitting_bonus
	for slot in excluding_slots:
		var part: Dictionary = sockets[slot]
		extra -= int(GearCraft.PARTS[part.def_id][6].get("mag", 0))
	return roundi(float(_lookup_def(def_id).get("mag_size",0)) * (1 + extra * 0.01))



func split_off(amount: int) -> ItemInstance:
	var part := ItemInstance.create(def_id, amount, insured, searched)
	part.durability = durability
	part.starter_cover = starter_cover
	part.issued = issued
	part.for_auction = for_auction
	part.rotated = rotated
	part.treasure_revealed = treasure_revealed
	part.finish = finish.duplicate()
	part.cost_basis = cost_for(amount)
	part.raid_count = take_units(amount)
	return part


## Move found units first so split, merge, sale and partial pickup conserve provenance.
func trade_basis() -> int:
	var total := cost_basis
	for part: Dictionary in sockets.values(): total += int(part.get("cost_basis",0))
	return total


func cost_for(amount: int) -> int:
	return cost_basis * mini(amount,count) / maxi(1,count)


func take_units(amount: int) -> int:
	cost_basis -= cost_for(amount)
	var found := mini(raid_count, amount)
	raid_count -= found
	count -= amount
	return found


func can_stack_with(other: ItemInstance) -> bool:
	return def_id == other.def_id and finish == other.finish and for_auction == other.for_auction and searched == other.searched and issued == other.issued and starter_cover == other.starter_cover and insured == other.insured and durability == other.durability


func get_max_durability() -> float:
	var d: Dictionary = _lookup_def(def_id)
	return roundf(float(d.get("max_durability", 0.0)) * (1.0 + bonus("reinforce") * 0.01))


func case_inventory(attach := true) -> GridInventory:
	if not StashCases.TYPES.has(def_id): return null
	if _case_grid != null: return _case_grid
	var span: Vector2i = StashCases.TYPES[def_id].inner
	var grid := GridInventory.new(span.x, span.y)
	grid.accepts_filter = StashCases.accepts.bind(def_id)
	if attach: _case_grid = grid
	return grid


func to_dict() -> Dictionary:
	var record := {
		"uid": uid,
		"quality": quality, "affixes": affixes.duplicate(true), "sockets": sockets.duplicate(true),
		"def_id": def_id,
		"count": count,
		"cost_basis": cost_basis,
		"rotated": rotated,
		"gx": gx,
		"gy": gy,
		"insured": insured, "starter_cover":starter_cover,
		"durability": durability,
		"searched": searched,
		"raid_count": raid_count,
		"treasure_revealed": treasure_revealed,
	}
	# A previous build stored only absolute durability. Remember the actual maximum including reforges.
	if durability >= 0 and _lookup_def(def_id).has("cut"):
		record["armor_capacity"] = get_max_durability()
	if forge_value_limit >= 0: record["forge_value_limit"] = forge_value_limit
	if not finish.is_empty(): record.finish = finish.duplicate()
	if issued: record["issued"] = true
	if for_auction: record["for_auction"] = true
	if _case_grid != null: record["contents"] = _case_grid.to_array()
	return record


static func reserve_saved_ids(raw: Dictionary) -> void:
	_next_uid = maxi(_next_uid, int(raw.get("uid",0)))
	if StashCases.TYPES.has(raw.get("def_id")) and raw.get("contents") is Array:
		for child in raw.contents:
			if child is Dictionary and not StashCases.TYPES.has(child.get("def_id")): reserve_saved_ids(child)
	if not raw.get("sockets") is Dictionary: return
	for part in raw.sockets.values():
		if part is Dictionary: _next_uid = maxi(_next_uid,int(part.get("uid",0)))


static func from_dict(d: Dictionary) -> ItemInstance:
	var inst := ItemInstance.new()
	inst.uid = int(d.get("uid", 0))
	if inst.uid <= 0:
		_next_uid += 1
		inst.uid = _next_uid
	elif inst.uid >= _next_uid:
		_next_uid = inst.uid + 1
	inst.cost_basis = maxi(0,int(d.get("cost_basis",0)))
	var saved_id := str(d.get("def_id", ""))
	inst.def_id = RETIRED_IDS.get(saved_id, saved_id)
	inst.finish = Finish.read(inst.def_id,d.get("finish"))
	inst.count = maxi(1, int(d.get("count", 1)))
	inst.rotated = bool(d.get("rotated", false)) and inst.can_rotate()
	inst.raid_count = clampi(int(d.get("raid_count", 0)), 0, inst.count)
	inst.treasure_revealed = bool(d.get("treasure_revealed", false))
	inst.gx = int(d.get("gx", 0))
	inst.gy = int(d.get("gy", 0))
	inst.insured = bool(d.get("insured", false))
	inst.starter_cover = inst.insured and bool(d.get("starter_cover",false))
	inst.issued = bool(d.get("issued", false))
	inst.for_auction = bool(d.get("for_auction", false))
	inst.durability = float(d.get("durability", -1.0))
	inst.searched = bool(d.get("searched", true))
	if StashCases.TYPES.has(inst.def_id) and d.get("contents") is Array:
		inst.case_inventory().load_array(d.contents.filter(func(entry): return entry is Dictionary and not StashCases.TYPES.has(entry.get("def_id"))))
	var data := _lookup_def(inst.def_id)
	if data.get("cat") in GearCraft.ROLLABLE:
		inst.forge_value_limit = maxi(-1,int(d.get("forge_value_limit",-1)))
		inst.quality = clampi(int(d.get("quality",1)), 1, 6)
		var traits: Array = d.affixes if d.get("affixes") is Array else []
		for entry in traits:
			if entry is Dictionary and GearCraft.AFFIX.has(entry.get("id","")):
				var id: String = entry.id
				inst.affixes.append({"id":id, "value":clampi(int(entry.get("value",1)),1,GearCraft.AFFIX[id][2])})
		if data.has("cut"):
			var capacity := inst.get_max_durability()
			var old := float(d.get("armor_capacity",roundf(float(data.get("legacy_durability",data.max_durability))*(1.0+inst.bonus("reinforce")*.01))))
			if old > 0 and capacity != old: inst.durability *= capacity/old
			inst.durability = clampf(inst.durability,0.0,capacity)
		var saved: Dictionary = d.sockets if d.get("sockets") is Dictionary else {}
		for slot in GearCraft.sockets_for(data):
			var part: Variant = saved.get(slot)
			if part is Dictionary and GearCraft.PARTS.has(part.get("def_id","")) and GearCraft.PARTS[part.def_id][1] == slot:
				inst.sockets[slot] = part.duplicate(true)
				_next_uid = maxi(_next_uid, int(part.get("uid",0)))
	return inst
