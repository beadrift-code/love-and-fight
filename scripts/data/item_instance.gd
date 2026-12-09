class_name ItemInstance
extends RefCounted
## 塔科夫/暗区式多尺寸网格物品实例：支持 90° 旋转、堆叠、耐久度、投保标记与摸箱搜索鉴定状态

static var _next_uid: int = 1000

var uid: int = 0
var def_id: String = ""
var count: int = 1
var raid_count := 0  # Units of this stack found on the current expedition.
var treasure_revealed := false
var rotated: bool = false
var gx: int = 0
var gy: int = 0
var insured: bool = false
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
	return float(d.get("weight", 0.3)) * count + float(d.get("pack_weight", 0.0))


func split_off(amount: int) -> ItemInstance:
	var part := ItemInstance.create(def_id, amount, insured, searched)
	part.durability = durability
	part.rotated = rotated
	part.treasure_revealed = treasure_revealed
	part.raid_count = take_units(amount)
	return part


## Move found units first so split, merge, sale and partial pickup conserve provenance.
func take_units(amount: int) -> int:
	var found := mini(raid_count, amount)
	raid_count -= found
	count -= amount
	return found


func can_stack_with(other: ItemInstance) -> bool:
	return def_id == other.def_id and searched == other.searched and insured == other.insured and durability == other.durability


func get_max_durability() -> float:
	var d: Dictionary = _lookup_def(def_id)
	return float(d.get("max_durability", 0.0))


func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"def_id": def_id,
		"count": count,
		"rotated": rotated,
		"gx": gx,
		"gy": gy,
		"insured": insured,
		"durability": durability,
		"searched": searched,
		"raid_count": raid_count,
		"treasure_revealed": treasure_revealed,
	}


static func from_dict(d: Dictionary) -> ItemInstance:
	var inst := ItemInstance.new()
	inst.uid = int(d.get("uid", 0))
	if inst.uid <= 0:
		_next_uid += 1
		inst.uid = _next_uid
	elif inst.uid >= _next_uid:
		_next_uid = inst.uid + 1
	inst.def_id = str(d.get("def_id", ""))
	inst.count = maxi(1, int(d.get("count", 1)))
	inst.rotated = bool(d.get("rotated", false)) and inst.can_rotate()
	inst.raid_count = clampi(int(d.get("raid_count", 0)), 0, inst.count)
	inst.treasure_revealed = bool(d.get("treasure_revealed", false))
	inst.gx = int(d.get("gx", 0))
	inst.gy = int(d.get("gy", 0))
	inst.insured = bool(d.get("insured", false))
	inst.durability = float(d.get("durability", -1.0))
	inst.searched = bool(d.get("searched", true))
	return inst
