class_name GridInventory
extends RefCounted
## 塔科夫式多尺寸空间网格容器：支持多格占位的碰撞检测、R 键 90° 旋转、自动寻位、堆叠拆分、总负重计算与容器缩小保护。

signal changed

var cols: int = 6
var rows: int = 5
var items: Array[ItemInstance] = []
var accepts_filter: Callable = Callable()


func accepts_def(def_id: String) -> bool:
	if not accepts_filter.is_valid():
		return true
	return bool(accepts_filter.call(def_id))


func _init(p_cols: int = 6, p_rows: int = 5) -> void:
	cols = maxi(1, p_cols)
	rows = maxi(1, p_rows)


## 动态调整网格尺寸（切换不同容量背包/胸挂时使用），返回因空间缩小而被挤出的物品列表
func set_dimensions(new_cols: int, new_rows: int) -> Array[ItemInstance]:
	cols = maxi(1, new_cols)
	rows = maxi(1, new_rows)
	var old_items: Array[ItemInstance] = items.duplicate()
	items.clear()
	var overflow: Array[ItemInstance] = []
	for it in old_items:
		if can_place(it, it.gx, it.gy, it.rotated, it.uid):
			items.append(it)
		else:
			var spot: Dictionary = find_spot_for(it)
			if bool(spot.get("ok", false)):
				it.gx = int(spot["x"])
				it.gy = int(spot["y"])
				it.rotated = bool(spot["rot"])
				items.append(it)
			else:
				overflow.append(it)
	changed.emit()
	return overflow


func resize_grid(new_cols: int, new_rows: int) -> void:
	cols = maxi(cols, new_cols)
	rows = maxi(rows, new_rows)
	changed.emit()


func clear() -> void:
	items.clear()
	changed.emit()


func _get_max_stack(def_id: String) -> int:
	if Engine.get_main_loop() != null:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root.has_node("ItemDB"):
			var db: Node = tree.root.get_node("ItemDB")
			var d: Dictionary = db.call("get_item", def_id)
			return maxi(1, int(d.get("max_stack", 1)))
	return 1


func _get_unit_price(def_id: String) -> int:
	if Engine.get_main_loop() != null:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root.has_node("ItemDB"):
			var db: Node = tree.root.get_node("ItemDB")
			var d: Dictionary = db.call("get_item", def_id)
			return int(d.get("sell_value", int(d.get("price", 10))))
	return 10


func get_at(x: int, y: int) -> ItemInstance:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return null
	for it in items:
		var sz: Vector2i = it.get_size()
		if x >= it.gx and x < it.gx + sz.x and y >= it.gy and y < it.gy + sz.y:
			return it
	return null


func get_by_uid(uid: int) -> ItemInstance:
	for it in items:
		if it.uid == uid:
			return it
	return null


func can_place(inst: ItemInstance, x: int, y: int, rot: bool, ignore_uid: int = -1) -> bool:
	if not accepts_def(inst.def_id):
		return false
	var sz: Vector2i = inst.get_size_for_rot(rot)
	if x < 0 or y < 0 or x + sz.x > cols or y + sz.y > rows:
		return false
	for other in items:
		if other.uid == ignore_uid or other.uid == inst.uid:
			continue
		var osz: Vector2i = other.get_size()
		var overlap_x: bool = (x < other.gx + osz.x) and (x + sz.x > other.gx)
		var overlap_y: bool = (y < other.gy + osz.y) and (y + sz.y > other.gy)
		if overlap_x and overlap_y:
			return false
	return true


func place_instance(inst: ItemInstance, x: int, y: int, rot: bool) -> bool:
	if inst.count < 1 or inst.count > _get_max_stack(inst.def_id):
		return false
	if not can_place(inst, x, y, rot, inst.uid):
		return false
	inst.gx = x
	inst.gy = y
	inst.rotated = rot and inst.can_rotate()
	if get_by_uid(inst.uid) == null:
		items.append(inst)
	changed.emit()
	return true


func find_spot_for(inst: ItemInstance) -> Dictionary:
	var rots: Array[bool] = [inst.rotated]
	if inst.can_rotate():
		rots.append(not inst.rotated)
	for r in rots:
		for yy in range(rows):
			for xx in range(cols):
				if can_place(inst, xx, yy, r, inst.uid):
					return {"ok": true, "x": xx, "y": yy, "rot": r}
	return {"ok": false}


func try_place_instance_auto(inst: ItemInstance) -> bool:
	if not accepts_def(inst.def_id): return false
	var original_count := inst.count
	var max_st: int = _get_max_stack(inst.def_id)
	if max_st > 1:
		for existing in items:
			if existing != inst and existing.can_stack_with(inst) and existing.count < max_st:
				var space: int = max_st - existing.count
				var add_n: int = mini(space, inst.count)
				existing.count += add_n
				inst.count -= add_n
				if inst.count <= 0:
					changed.emit()
					return true
	while inst.count > 0:
		var spot := find_spot_for(inst)
		if not spot.get("ok", false):
			if inst.count != original_count: changed.emit()
			return false
		if inst.count <= max_st:
			return place_instance(inst, spot.x, spot.y, spot.rot)
		var part := inst.split_off(max_st)
		place_instance(part, spot.x, spot.y, spot.rot)
	return true


## Move exactly what the other grid can accept, including a partial stack in a full bag.
func transfer_to(inst: ItemInstance, target: GridInventory) -> int:
	if target == null or target == self or get_by_uid(inst.uid) != inst:
		return 0
	var amount := inst.count
	var copy := ItemInstance.from_dict(inst.to_dict())
	if target.try_place_instance_auto(copy):
		remove_by_uid(inst.uid)
		return amount
	var moved := amount - copy.count
	if moved > 0:
		inst.count = copy.count
		changed.emit()
	return moved


func add_item_auto(def_id: String, count: int = 1, insured: bool = false, searched: bool = true) -> int:
	var rem: int = maxi(0, count)
	if rem == 0 or not accepts_def(def_id):
		return rem
	var max_st: int = _get_max_stack(def_id)
	var modified: bool = false
	if max_st > 1 and searched:
		for existing in items:
			if existing.def_id == def_id and existing.count < max_st and existing.searched and existing.insured == insured:
				var take: int = mini(max_st - existing.count, rem)
				existing.count += take
				rem -= take
				modified = true
				if rem <= 0:
					changed.emit()
					return 0
	while rem > 0:
		var chunk: int = mini(max_st, rem)
		var inst: ItemInstance = ItemInstance.create(def_id, chunk, insured, searched)
		var spot: Dictionary = find_spot_for(inst)
		if not bool(spot.get("ok", false)):
			break
		inst.gx = int(spot["x"])
		inst.gy = int(spot["y"])
		inst.rotated = bool(spot["rot"])
		items.append(inst)
		rem -= chunk
		modified = true
	if modified:
		changed.emit()
	return rem


## Generated loot may need another row. Carried and player-owned grids stay fixed.
func stock_loot(def_id: String, count: int = 1) -> void:
	assert(accepts_def(def_id), "A generated chest must accept its own loot")
	if not accepts_def(def_id): return
	var rem := add_item_auto(def_id, count, false, false)
	if rem == 0: return
	var size := ItemInstance.create(def_id).get_base_size()
	cols = maxi(cols, mini(size.x, size.y))
	while rem > 0:
		rows += 1
		rem = add_item_auto(def_id, rem, false, false)


## Alt＋右键在空位拆分堆叠。
func split_stack(uid: int) -> bool:
	var it: ItemInstance = get_by_uid(uid)
	if it == null or it.count <= 1:
		return false
	var half: int = it.count / 2
	var new_inst: ItemInstance = ItemInstance.create(it.def_id, half, it.insured, it.searched)
	new_inst.durability = it.durability
	var spot: Dictionary = find_spot_for(new_inst)
	if not bool(spot.get("ok", false)):
		return false
	it.count -= half
	new_inst.gx = int(spot["x"])
	new_inst.gy = int(spot["y"])
	new_inst.rotated = bool(spot["rot"])
	items.append(new_inst)
	changed.emit()
	return true


func copy_layout() -> GridInventory:
	var sim := GridInventory.new(cols, rows)
	sim.accepts_filter = accepts_filter
	for it in items:
		sim.items.append(ItemInstance.from_dict(it.to_dict()))
	return sim


func has_space_for(def_id: String, count: int = 1, insured := false) -> bool:
	if not accepts_def(def_id): return false
	var remaining := count
	var limit := _get_max_stack(def_id)
	for item in items:
		if item.def_id == def_id and item.searched and item.insured == insured:
			remaining -= limit - item.count
	if remaining <= 0: return true
	if remaining <= limit:
		return find_spot_for(ItemInstance.create(def_id, 1, insured)).get("ok", false)
	return copy_layout().add_item_auto(def_id, count, insured) == 0


func remove_by_uid(uid: int) -> ItemInstance:
	for i in range(items.size()):
		if items[i].uid == uid:
			var removed: ItemInstance = items[i]
			items.remove_at(i)
			changed.emit()
			return removed
	return null


func count_def(def_id: String) -> int:
	var total: int = 0
	for it in items:
		if it.def_id == def_id:
			total += it.count
	return total


func consume_def(def_id: String, amount: int = 1) -> int:
	var need: int = maxi(0, amount)
	var taken: int = 0
	for i in range(items.size() - 1, -1, -1):
		if need <= 0:
			break
		var it: ItemInstance = items[i]
		if it.def_id == def_id:
			var take: int = mini(it.count, need)
			it.count -= take
			need -= take
			taken += take
			if it.count <= 0:
				items.remove_at(i)
	if taken > 0:
		changed.emit()
	return taken


func total_sell_value() -> int:
	var total: int = 0
	for it in items:
		total += _get_unit_price(it.def_id) * it.count
	return total


func total_weight_kg() -> float:
	var w: float = 0.0
	for it in items:
		w += it.get_weight_kg()
	return w


func free_cells() -> int:
	var free := cols * rows
	for item in items:
		var size := item.get_size()
		free -= size.x * size.y
	return free


func to_array() -> Array:
	var out: Array = []
	for it in items:
		out.append(it.to_dict())
	return out


func load_array(arr: Array) -> Array[ItemInstance]:
	items.clear()
	var overflow: Array[ItemInstance] = []
	var displaced: Array[ItemInstance] = []
	for entry in arr:
		if entry is Dictionary:
			var inst: ItemInstance = ItemInstance.from_dict(entry)
			var limit := _get_max_stack(inst.def_id)
			while inst.count > limit:
				displaced.append(inst.split_off(mini(limit, inst.count - limit)))
			if can_place(inst, inst.gx, inst.gy, inst.rotated, inst.uid):
				items.append(inst)
			else:
				displaced.push_front(inst)
	for inst in displaced:
		if not try_place_instance_auto(inst):
			overflow.append(inst)
	changed.emit()
	return overflow
