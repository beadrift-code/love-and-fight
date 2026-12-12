class_name GridInventory
extends RefCounted
## 塔科夫式多尺寸空间网格容器：支持多格占位的碰撞检测、R 键 90° 旋转、自动寻位、堆叠拆分、总负重计算与容器缩小保护。

signal changed

var cols: int = 6
var rows: int = 5
var items: Array[ItemInstance] = []
var closed_rows := 0
var reserved_return := Rect2i()
var allows_storage_cases := false
var accepts_filter: Callable = Callable()


func accepts_def(def_id: String) -> bool:
	if StashCases.TYPES.has(def_id) and not allows_storage_cases: return false
	if not accepts_filter.is_valid():
		return true
	return bool(accepts_filter.call(def_id))


func _init(p_cols: int = 6, p_rows: int = 5, warehouse := false) -> void:
	allows_storage_cases = warehouse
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
	if x < 0 or y < 0 or x + sz.x > cols or y + sz.y > rows-closed_rows:
		return false
	if reserved_return.intersects(Rect2i(Vector2i(x,y),sz)): return false
	for other in items:
		if other.uid == ignore_uid or other.uid == inst.uid:
			continue
		var osz: Vector2i = other.get_size()
		var overlap_x: bool = (x < other.gx + osz.x) and (x + sz.x > other.gx)
		var overlap_y: bool = (y < other.gy + osz.y) and (y + sz.y > other.gy)
		if overlap_x and overlap_y:
			return false
	return true


func place_instance(inst: ItemInstance, x: int, y: int, rot: bool, notify := true) -> bool:
	if inst.count < 1 or inst.count > _get_max_stack(inst.def_id):
		return false
	if not can_place(inst, x, y, rot, inst.uid):
		return false
	inst.gx = x
	inst.gy = y
	inst.rotated = rot and inst.can_rotate()
	if get_by_uid(inst.uid) == null:
		items.append(inst)
	if notify: changed.emit()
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
			if accepts_stack(existing) and existing != inst and existing.can_stack_with(inst) and existing.count < max_st:
				var space: int = max_st - existing.count
				var add_n: int = mini(space, inst.count)
				existing.cost_basis += inst.cost_for(add_n)
				existing.count += add_n
				existing.raid_count += inst.take_units(add_n)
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
func transfer_to(inst: ItemInstance, target: GridInventory, limit: int = -1) -> int:
	if target == null or target == self or get_by_uid(inst.uid) != inst:
		return 0
	var amount := inst.count if limit < 0 else mini(limit, inst.count)
	if amount <= 0:
		return 0
	var copy := ItemInstance.from_dict(inst.to_dict())
	copy.cost_basis = inst.cost_for(amount)
	copy.count = amount
	copy.raid_count = mini(copy.raid_count, amount)
	if amount < inst.count:
		ItemInstance._next_uid += 1
		copy.uid = ItemInstance._next_uid
	var transfer_cost := copy.cost_basis
	var placed := target.try_place_instance_auto(copy)
	var moved := amount if placed else amount - copy.count
	if moved == inst.count:
		remove_by_uid(inst.uid)
	elif moved > 0:
		var remaining_cost := inst.cost_basis - transfer_cost + (0 if placed else copy.cost_basis)
		inst.take_units(moved)
		inst.cost_basis = remaining_cost
		changed.emit()
	return moved


## Plan on copies. If a tightly hand-packed layout beats first-fit, keep every live slot.
func accepts_stack(item: ItemInstance) -> bool:
	return closed_rows==0 or item.gy+item.get_size().y <= rows-closed_rows


func organize() -> bool:
	if closed_rows>0: return false
	var packed: Array[ItemInstance] = []
	var partial := {}
	var originals := {}
	for item in items:
		originals[item.uid] = item
		var copy := ItemInstance.from_dict(item.to_dict())
		var limit := _get_max_stack(item.def_id)
		if limit > 1:
			var stacks: Array = partial.get(item.def_id, [])
			for stack: ItemInstance in stacks:
				if not stack.can_stack_with(copy): continue
				var moved := mini(limit - stack.count, copy.count)
				stack.cost_basis += copy.cost_for(moved)
				stack.count += moved
				stack.raid_count += copy.take_units(moved)
				if copy.count == 0: break
			if copy.count > 0 and copy.count < limit: stacks.append(copy)
			partial[item.def_id] = stacks
		if copy.count > 0: packed.append(copy)
	packed.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool:
		var area_a := a.get_base_size().x * a.get_base_size().y
		var area_b := b.get_base_size().x * b.get_base_size().y
		if area_a != area_b: return area_a > area_b
		if a.def_id != b.def_id: return a.def_id < b.def_id
		return a.uid < b.uid)
	var occupied := PackedByteArray()
	occupied.resize(cols * rows)
	var held := reserved_return.intersection(Rect2i(0,0,cols,rows))
	for y in range(held.position.y,held.end.y):
		for x in range(held.position.x,held.end.x): occupied[y*cols+x] = 1
	for copy in packed:
		var size := copy.get_base_size()
		var found := false
		for rotated in ([false, true] if size.x != size.y else [false]):
			var span := Vector2i(size.y, size.x) if rotated else size
			var cell := _find_empty_rectangle(occupied, span)
			if cell.x < 0: continue
			copy.gx = cell.x
			copy.gy = cell.y
			copy.rotated = rotated
			for y in range(cell.y, cell.y + span.y):
				for x in range(cell.x, cell.x + span.x): occupied[y * cols + x] = 1
			found = true
			break
		if not found: return false
	items.clear()
	for copy in packed:
		var item: ItemInstance = originals[copy.uid]
		item.gx = copy.gx
		item.gy = copy.gy
		item.rotated = copy.rotated
		item.cost_basis = copy.cost_basis
		item.count = copy.count
		item.raid_count = copy.raid_count
		items.append(item)
	changed.emit()
	return true


func _find_empty_rectangle(occupied: PackedByteArray, span: Vector2i) -> Vector2i:
	for y in range(rows - span.y + 1):
		for x in range(cols - span.x + 1):
			var fits := true
			for dy in span.y:
				for dx in span.x:
					if occupied[(y + dy) * cols + x + dx]:
						fits = false
						break
				if not fits: break
			if fits: return Vector2i(x, y)
	return Vector2i(-1, -1)


func issue_lockpicks(amount: int) -> int:
	return add_item_auto("item_lockpick", amount, true, true, false, true, true)


func add_item_auto(def_id: String, count: int = 1, insured: bool = false, searched: bool = true, found_in_raid := false, notify := true, issued := false) -> int:
	var rem: int = maxi(0, count)
	if rem == 0 or not accepts_def(def_id):
		return rem
	var max_st: int = _get_max_stack(def_id)
	var modified: bool = false
	if max_st > 1 and searched:
		for existing in items:
			if accepts_stack(existing) and existing.def_id == def_id and existing.count < max_st and existing.searched and existing.insured == insured and existing.issued == issued:
				var take: int = mini(max_st - existing.count, rem)
				existing.count += take
				if found_in_raid: existing.raid_count += take
				rem -= take
				modified = true
				if rem <= 0:
					if notify: changed.emit()
					return 0
	while rem > 0:
		var chunk: int = mini(max_st, rem)
		var inst: ItemInstance = ItemInstance.create(def_id, chunk, insured, searched)
		inst.issued = issued
		if found_in_raid: inst.raid_count = chunk
		var spot: Dictionary = find_spot_for(inst)
		if not bool(spot.get("ok", false)):
			break
		inst.gx = int(spot["x"])
		inst.gy = int(spot["y"])
		inst.rotated = bool(spot["rot"])
		items.append(inst)
		rem -= chunk
		modified = true
	if modified and notify:
		changed.emit()
	return rem


## Generated loot may need another row. Carried and player-owned grids stay fixed.
func stock_equipment(item: ItemInstance) -> void:
	item.raid_count = item.count
	item.searched = false
	var span := item.get_base_size()
	cols = maxi(cols, mini(span.x, span.y))
	while not try_place_instance_auto(item): rows += 1


func stock_loot(def_id: String, count: int = 1) -> void:
	assert(accepts_def(def_id), "A generated chest must accept its own loot")
	if not accepts_def(def_id): return
	var rem := add_item_auto(def_id, count, false, false, true)
	if rem == 0: return
	var size := ItemInstance.create(def_id).get_base_size()
	cols = maxi(cols, mini(size.x, size.y))
	while rem > 0:
		rows += 1
		rem = add_item_auto(def_id, rem, false, false, true)


## Alt＋右键在空位拆分堆叠。
func split_stack(uid: int) -> bool:
	var it: ItemInstance = get_by_uid(uid)
	if it == null or it.count <= 1:
		return false
	var half: int = it.count / 2
	var probe := ItemInstance.create(it.def_id)
	var spot := find_spot_for(probe)
	if not spot.get("ok", false): return false
	var new_inst := it.split_off(half)
	new_inst.gx = int(spot["x"])
	new_inst.gy = int(spot["y"])
	new_inst.rotated = bool(spot["rot"])
	items.append(new_inst)
	changed.emit()
	return true


func copy_layout() -> GridInventory:
	var sim := GridInventory.new(cols, rows, allows_storage_cases)
	sim.accepts_filter = accepts_filter
	sim.closed_rows = closed_rows
	sim.reserved_return = reserved_return
	for it in items:
		sim.items.append(ItemInstance.from_dict(it.to_dict()))
	return sim


func has_space_for(def_id: String, count: int = 1, insured := false) -> bool:
	return accepts_def(def_id) and capacity_for_stack(def_id, count, insured) >= count


func stack_space(def_id: String, count: int, insured := false, physical: ItemInstance = null) -> int:
	if count <= 0 or not accepts_def(def_id): return 0
	var limit := _get_max_stack(def_id)
	var room := 0
	if limit > 1:
		for item in items:
			if accepts_stack(item) and item.def_id == def_id and (item.can_stack_with(physical) if physical != null else item.searched and not item.issued and item.insured == insured):
				room += maxi(0, limit - item.count)
				if room >= count: return count
	return room


## Simulated stacks have no persistent UIDs. Keep room for any separately returned 1×1 parts.
func capacity_for_stack(def_id: String, count: int, insured := false, physical: ItemInstance = null, reserved_cells := 0) -> int:
	if count <= 0 or not accepts_def(def_id): return 0
	var room := stack_space(def_id, count, insured, physical)
	if room >= count: return count
	var limit := _get_max_stack(def_id)
	var unreserved := free_cells() - reserved_cells if reserved_cells > 0 else cols * rows
	var layout := GridInventory.new(cols, rows, allows_storage_cases)
	layout.accepts_filter = accepts_filter
	layout.closed_rows = closed_rows
	layout.reserved_return = reserved_return
	layout.items.assign(items)
	while room < count:
		var footprint := ItemInstance.new()
		footprint.def_id = def_id
		var size := footprint.get_base_size()
		if size.x * size.y > unreserved: break
		footprint.rotated = physical.rotated if physical != null else false
		footprint.uid = -2 - layout.items.size()
		var spot := layout.find_spot_for(footprint)
		if not spot.ok: break
		footprint.gx = spot.x
		footprint.gy = spot.y
		footprint.rotated = spot.rot
		layout.items.append(footprint)
		unreserved -= size.x * size.y
		room += limit
	return mini(room, count)


func remove_by_uid(uid: int, notify := true) -> ItemInstance:
	for i in range(items.size()):
		if items[i].uid == uid:
			var removed: ItemInstance = items[i]
			items.remove_at(i)
			if notify: changed.emit()
			return removed
	return null


func count_def(def_id: String, identified_only := false) -> int:
	var total: int = 0
	for it in items:
		if it.def_id == def_id and (it.searched or not identified_only):
			total += it.count
	return total


func consume_def(def_id: String, amount: int = 1, identified_only := false, provenance := {}, excluded_uid := -1) -> int:
	var need: int = maxi(0, amount)
	var taken: int = 0
	for i in range(items.size() - 1, -1, -1):
		if need <= 0:
			break
		var it: ItemInstance = items[i]
		if it.def_id == def_id and (it.searched or not identified_only) and it.uid != excluded_uid:
			var take: int = mini(it.count, need)
			var found := it.take_units(take)
			if provenance.has("found"): provenance.found += found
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
		total += it.unit_value() * it.count
		if StashCases.TYPES.has(it.def_id): total += it.case_inventory().total_sell_value()
	return total


func total_weight_kg() -> float:
	var w: float = 0.0
	for it in items:
		w += it.get_weight_kg()
	return w


func free_cells() -> int:
	var usable := Rect2i(0,0,cols,rows-closed_rows)
	var free := usable.get_area()-usable.intersection(reserved_return).get_area()
	for item in items:
		free -= usable.intersection(Rect2i(Vector2i(item.gx,item.gy),item.get_size())).get_area()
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
