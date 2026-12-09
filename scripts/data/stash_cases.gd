class_name StashCases
extends RefCounted

# Exterior footprint, interior capacity and purchase price in copper.
const TYPES := {
	"case_ammo": {"name":"黄铜弹药箱", "outer":Vector2i(2,2), "inner":Vector2i(6,4), "price":160, "label":"弹药", "weight":1.6},
	"case_medical": {"name":"巡井医药箱", "outer":Vector2i(2,2), "inner":Vector2i(5,4), "price":140, "label":"绷带、夹板与药水", "weight":1.2},
	"case_parts": {"name":"矿师分拣箱", "outer":Vector2i(3,2), "inner":Vector2i(6,5), "price":260, "label":"矿石与武器配件", "weight":2.4},
	"case_curios": {"name":"秘宝陈列盒", "outer":Vector2i(3,2), "inner":Vector2i(6,4), "price":380, "label":"紫色及以上古董、所有赤红藏品", "weight":2.0},
}


static func definitions() -> Dictionary:
	var defs := {}
	for id: String in TYPES:
		var k: Dictionary = TYPES[id]
		defs[id] = {"id":id, "name":k.name, "cat":"storage", "rarity":2, "req_rep":1,
			"w":k.outer.x, "h":k.outer.y, "max_stack":1, "weight":k.weight, "price":k.price,
			"sell_value":0, "icon":"res://assets/sprites/items/%s.png" % id,
			"desc":"庄园仓库专用 · 内部 %d×%d 格，收纳%s。" % [k.inner.x,k.inner.y,k.label]}
	return defs


static func accepts(id: String, case_id: String) -> bool:
	var data := ItemInstance._lookup_def(id)
	match case_id:
		"case_ammo": return data.get("cat") == "ammo"
		"case_medical": return data.get("cat") == "consumable" and (id.begins_with("med_") or id.begins_with("pot_"))
		"case_parts": return id.begins_with("ore_") or data.get("cat") == "mod"
		"case_curios":
			var grade := int(data.get("rarity",0))
			return data.get("cat") == "loot" and (grade == 6 or (grade >= 4 and data.get("buyback_tag") == "antique"))
	return false


static func storage_grids(warehouse: GridInventory) -> Array[GridInventory]:
	var grids: Array[GridInventory] = [warehouse]
	for item in warehouse.items:
		if TYPES.has(item.def_id):
			grids.append(item.case_inventory())
	return grids

