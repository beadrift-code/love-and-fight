class_name WeaponPartTransfer
extends RefCounted
## Preview a physical fitting or transfer, then recheck the same instances and refund on confirmation.

var source: ItemInstance
var target: ItemInstance
var origin: GridInventory
var open_loot: GridInventory
var at_home := false
var moving := {}
var staying := {}
var target_after: ItemInstance
var ammo_id := ""
var surplus := 0
var returns: Array[Dictionary] = []
var problem := ""


static func targets(donor: ItemInstance, include_stash: bool) -> Array[ItemInstance]:
	var result: Array[ItemInstance] = []
	for item in GameState.owned_gear(include_stash):
		if item != donor and item.searched and ItemDB.get_item(item.def_id).cat == "weapon":
			result.append(item)
	return result


static func fittings(item: ItemInstance) -> Dictionary:
	if GearCraft.PARTS.has(item.def_id):
		return {GearCraft.PARTS[item.def_id][1]: item.to_dict()}
	return item.sockets


static func preview(donor: ItemInstance, receiver: ItemInstance, include_stash: bool,
		open_container: GridInventory = null) -> WeaponPartTransfer:
	var plan := WeaponPartTransfer.new()
	plan.source = donor
	plan.target = receiver
	plan.at_home = include_stash
	plan.open_loot = open_container
	var owned := GameState.owned_gear(include_stash)
	if donor != null and GearCraft.PARTS.has(donor.def_id):
		if not include_stash and open_container != null and open_container.get_by_uid(donor.uid) == donor:
			plan.origin = open_container
		for grid in GameState.owned_grids(include_stash, false):
			if grid.get_by_uid(donor.uid) == donor:
				plan.origin = grid
				break
		if plan.origin == null or not donor.searched:
			plan.problem = "请先收取已鉴定的配件"
			return plan
	elif donor == null or not owned.has(donor) or not donor.searched or ItemDB.get_item(donor.def_id).cat != "weapon":
		plan.problem = "原武器已不在可用装备中"
		return plan
	if receiver == null or not owned.has(receiver) or not receiver.searched or ItemDB.get_item(receiver.def_id).cat != "weapon" or receiver.uid == donor.uid:
		plan.problem = "请选择另一件已鉴定的武器"
		return plan
	var allowed := GearCraft.sockets_for(ItemDB.get_item(receiver.def_id))
	# This stat preview needs neither a physical UID nor a place in an inventory.
	plan.target_after = ItemInstance.new()
	plan.target_after.def_id = receiver.def_id
	plan.target_after.affixes = receiver.affixes.duplicate(true)
	plan.target_after.sockets = receiver.sockets.duplicate(true)
	var offered := fittings(donor)
	for slot: String in offered:
		if slot not in allowed:
			plan.staying[slot] = "无此槽位"
		elif receiver.sockets.has(slot):
			plan.staying[slot] = "槽位已占用"
		else:
			var part: Dictionary = offered[slot].duplicate(true)
			plan.moving[slot] = part
			plan.target_after.sockets[slot] = part
	if plan.moving.is_empty():
		plan.problem = "原武器没有配件" if offered.is_empty() else "接收武器没有相容的空槽"
		return plan
	if plan.origin != null: return plan
	plan.surplus = GameState.excess_rounds_after_removal(donor, plan.moving.keys())
	if plan.surplus > 0:
		plan.ammo_id = GameState.loaded_magazine(donor).ammo_id
		var refund := GameState.plan_ammo_return(plan.ammo_id, plan.surplus, include_stash)
		plan.returns = refund.returns
		plan.problem = refund.problem
	return plan


func commit() -> Dictionary:
	if not problem.is_empty(): return {"ok":false, "msg":problem}
	var current := preview(source, target, at_home, open_loot)
	if not current.problem.is_empty(): return {"ok":false, "msg":current.problem}
	var fit_changed := origin != current.origin or moving != current.moving or staying != current.staying
	var receiver_changed := target_after.affixes != current.target_after.affixes or target_after.sockets != current.target_after.sockets
	var refund_changed := surplus != current.surplus or ammo_id != current.ammo_id or returns != current.returns
	if fit_changed or receiver_changed or refund_changed:
		return {"ok":false, "msg":"配件或退弹位置已变动，请核对新预览"}
	if origin != null: return GameState.fit_part(target, source, origin, at_home, open_loot)
	for slot: String in moving:
		target.sockets[slot] = source.sockets[slot]
		source.sockets.erase(slot)
	if surplus > 0:
		var mag := GameState.loaded_magazine(source)
		GameState.store_returned_rounds(ammo_id, returns, GameState.take_magazine_rounds(mag,surplus))
	GameState.state_changed.emit()
	return {"ok":true, "msg":"已移装 %d 件配件%s" % [moving.size(), "，退回 %d 发弹药" % surplus if surplus > 0 else ""]}
