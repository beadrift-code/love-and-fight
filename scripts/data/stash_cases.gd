class_name StashCases
extends RefCounted

# Exterior footprint, interior capacity and purchase price in copper.
const TYPES := {
	"case_ammo": {"name":"黄铜弹药箱", "outer":Vector2i(2,2), "inner":Vector2i(6,4), "price":160, "label":"弹药", "weight":1.6},
	"case_medical": {"name":"巡井医药箱", "outer":Vector2i(2,2), "inner":Vector2i(5,4), "price":140, "label":"绷带、夹板与药水", "weight":1.2},
	"case_parts": {"name":"矿师分拣箱", "outer":Vector2i(3,2), "inner":Vector2i(6,5), "price":260, "label":"矿石、材料与武器配件", "weight":2.4},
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
		"case_parts": return id.begins_with("ore_") or data.get("cat") in ["mod","material"]
		"case_curios":
			var grade := int(data.get("rarity",0))
			return data.get("cat") == "loot" and (grade == 6 or (grade >= 4 and data.get("buyback_tag") == "antique"))
	return false


static func storage_grids(warehouse: GridInventory, attach_empty := true) -> Array[GridInventory]:
	var grids: Array[GridInventory] = [warehouse]
	for item in warehouse.items:
		if TYPES.has(item.def_id):
			grids.append(item.case_inventory(attach_empty))
	return grids


## Fill compatible partial stacks in every case before opening another stack.
static func case_plan(warehouse: GridInventory, id: String, quantity: int, physical: ItemInstance = null) -> Array[Dictionary]:
	var places: Array[Dictionary] = []
	var cases: Array[ItemInstance] = []
	for holder in warehouse.items:
		if TYPES.has(holder.def_id) and accepts(id,holder.def_id): cases.append(holder)
	var booked := {}
	var left := quantity
	var insured := physical != null and physical.insured
	for existing_only in [true,false]:
		for holder in cases:
			if left <= 0: break
			var grid := holder.case_inventory(false)
			var previous := int(booked.get(holder,0))
			var room := grid.stack_space(id,left,insured,physical) if existing_only else grid.capacity_for_stack(id,left+previous,insured,physical)-previous
			if room > 0:
				booked[holder] = previous + room
				left -= room
	for holder: ItemInstance in booked:
		var label := "%s %d,%d" % [TYPES[holder.def_id].name,holder.gx+1,holder.gy+1]
		places.append({"uid":holder.uid,"place":label,"count":booked[holder]})
	return places


static func delivery_plan(warehouse: GridInventory, item: ItemInstance, quantity: int) -> Array[Dictionary]:
	var left := mini(quantity,item.count)
	var places := case_plan(warehouse,item.def_id,left,item)
	for place in places: left -= int(place.count)
	if left > 0:
		var room := warehouse.capacity_for_stack(item.def_id,left,item.insured,item)
		if room > 0: places.append({"uid":0,"place":"庄园仓库","count":room})
	return places


static func deliver(source: GridInventory, item: ItemInstance, warehouse: GridInventory, places: Array,
		received: Variant = null) -> int:
	var moved := 0
	for place: Dictionary in places:
		var destination := warehouse
		if place.uid != 0:
			var holder := warehouse.get_by_uid(place.uid)
			if holder == null: break
			destination = holder.case_inventory()
		var prior := {}
		if received is Dictionary:
			for stack in destination.items:
				if stack.def_id == item.def_id: prior[stack.uid] = stack.count
		moved += source.transfer_to(item,destination,place.count)
		if received is Dictionary:
			for stack in destination.items:
				if stack.def_id != item.def_id: continue
				var added := stack.count - int(prior.get(stack.uid,0))
				if added > 0:
					var id := str(stack.uid)
					received[id] = int(received.get(id,0)) + added
	return moved

