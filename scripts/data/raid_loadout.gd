class_name RaidLoadout
extends RefCounted

const PRESETS := {
	"light": {"name":"轻装跑刀", "gear":["wpn_shortsword","","pick_copper","","","legs_t1_cloth","rig_scout","bag_t1_satchel"],
		"supplies":{"item_torch":8,"med_bandage":2}},
	"patrol": {"name":"常规清矿", "gear":["wpn_crossbow","wpn_shortsword","pick_iron","helm_t2_steel","arm_hunter_coat","legs_t2_iron","rig_scout","bag_delver"],
		"supplies":{"item_torch":12,"med_bandage":2,"pot_heal":1,"ammo_lead":30}},
	"siege": {"name":"重甲攻坚", "gear":["wpn_mlock_t5_dragoon","wpn_bloodsword","pick_mithril","helm_t4_inquisitor","arm_inquisitor_plate","legs_t4_plate","rig_t4_commando","bag_darkmoon"],
		"supplies":{"item_torch":12,"med_bandage":4,"pot_heal":2,"ammo_silver_ap":36}},
}
const SLOTS := ["primary","secondary","pickaxe","helmet","armor","legs","rig","bag"]

var storage: GridInventory
var pack: GridInventory
var rig: GridInventory
var safe: GridInventory
var stock: Array[GridInventory]
var gear := {}
var magazines := {}
var bought_slots := {}
var purchases := {"smith":0,"alchemy":0}
var locked := ""
var owned := 0
var discount := 0.0


static func prepare(id: String, insure := false, apply := false) -> Dictionary:
	if not PRESETS.has(id): return {"ok":false,"cost":0,"msg":"未知的配装"}
	var plan := RaidLoadout.new()
	return plan._prepare(PRESETS[id],insure,apply)


func _prepare(preset: Dictionary, insure: bool, apply: bool) -> Dictionary:
	storage = GameState.stash.copy_layout()
	pack = GameState.backpack.copy_layout()
	rig = GameState.rig_inv.copy_layout()
	safe = GameState.safe_box.copy_layout()
	stock = StashCases.storage_grids(storage)
	discount = float(GameState.get_accessory_modifiers().shop_discount)
	var available := {}
	var loaded := {}
	for slot: String in GameState.equip_slots:
		var item: ItemInstance = GameState.equip_slots[slot]
		gear[slot] = null
		if item == null: continue
		var copy := ItemInstance.from_dict(item.to_dict())
		if slot not in SLOTS: gear[slot] = copy
		else: available[slot] = copy
		if slot in ["primary","secondary"] and item.magazine_capacity() > 0:
			loaded[item.uid] = (GameState.primary_mag if slot == "primary" else GameState.secondary_mag).duplicate()
	# Reserve exact slot matches before looking in the other hand or the warehouse.
	for i in SLOTS.size():
		var slot: String = SLOTS[i]
		var old: ItemInstance = available.get(slot)
		if old != null and old.def_id == preset.gear[i] and old.durability != 0:
			gear[slot] = old
			available.erase(slot)
			owned += 1
	for i in SLOTS.size():
		var slot: String = SLOTS[i]
		var id: String = preset.gear[i]
		if gear[slot] != null or id.is_empty(): continue
		gear[slot] = _take_gear(id,available)
		if gear[slot] == null:
			bought_slots[slot] = true
			_buy(id,1,"smith")
			gear[slot] = ItemInstance.create(id)
		else: owned += 1
	for slot: String in ["primary","secondary"]:
		var weapon: ItemInstance = gear[slot]
		var uid := weapon.uid if weapon != null else -1
		magazines[slot] = loaded.get(uid,{"count":0,"ammo_id":"ammo_lead"})
		loaded.erase(uid)
	# Return liquid ammunition before stowing bulky unequipped armor.
	for mag: Dictionary in loaded.values():
		var remaining := int(mag.count)
		for store in stock:
			remaining = store.add_item_auto(str(mag.ammo_id),remaining)
			if remaining == 0: break
		if remaining > 0: return _failure("仓库没有空间存放卸下的弹药")
	for item: ItemInstance in available.values():
		if not storage.try_place_instance_auto(item): return _failure("仓库没有空间存放换下的装备")
	for slot: String in ["bag","rig"]:
		var grid := pack if slot == "bag" else rig
		var data := ItemDB.get_item(gear[slot].def_id)
		for item in grid.set_dimensions(data.grid_cols,data.grid_rows):
			if slot == "rig" and pack.try_place_instance_auto(item): continue
			if not storage.try_place_instance_auto(item): return _failure("携具缩小，仓库放不下原有物品")
	for id: String in preset.supplies:
		if not _supply(id,preset.supplies[id]): return _failure("携具装不下%s" % ItemDB.get_item(id).name)
	var premium := GameState.insurance_for(gear) if insure else 0
	var cost := int(purchases.smith) + int(purchases.alchemy) + premium
	var result := {"ok":true,"cost":cost,"premium":premium,"owned":owned,"readiness":RaidRoutes.readiness(gear),
		"bought_slots":bought_slots, "msg":"配装已就绪"}
	if not locked.is_empty():
		result.ok = false
		result.msg = locked
	elif GameState.gold < cost:
		result.ok = false
		result.msg = "钱币还差 %s" % GameState.format_money(cost-GameState.gold)
	if apply and result.ok:
		if insure:
			for item: ItemInstance in gear.values():
				if item != null: item.insured = true
		_commit(cost,premium)
		result.msg = "%s已备好 · 花费 %s" % [preset.name,GameState.format_money(cost)]
	return result


func _failure(reason: String) -> Dictionary:
	return {"ok":false,"cost":0,"premium":0,"owned":owned,"msg":reason}


func _take_gear(id: String, available: Dictionary) -> ItemInstance:
	for slot: String in available.keys():
		var item: ItemInstance = available[slot]
		if item.def_id == id and item.durability != 0:
			available.erase(slot)
			return item
	var best: ItemInstance
	var source: GridInventory
	for grid: GridInventory in [storage,pack,rig,safe]:
		for item in grid.items:
			if item.def_id != id or not item.searched or item.durability == 0: continue
			if best == null or item.unit_value() > best.unit_value() or (item.unit_value() == best.unit_value() and item.durability > best.durability):
				best = item
				source = grid
	if best != null: source.remove_by_uid(best.uid)
	return best


func _buy(id: String, count: int, merchant: String) -> void:
	var data := ItemDB.get_item(id)
	if int(data.get("req_rep",1)) > GameState.get_merchant_level(merchant) and locked.is_empty():
		locked = "%s需%s声望 %d" % [data.name,"巴林" if merchant == "smith" else "药商",int(data.req_rep)]
	purchases[merchant] += maxi(1,roundi(float(data.price)*count*(1.0-discount)))


func _supply(id: String, target: int) -> bool:
	var ammo: bool = ItemDB.get_item(id).cat == "ammo"
	var need := target - rig.count_def(id) - pack.count_def(id)
	if ammo:
		for mag: Dictionary in magazines.values():
			if mag.ammo_id == id: need -= int(mag.count)
	var bags: Array[GridInventory] = [pack,rig]
	if ammo: bags.reverse()
	for store in stock:
		if need <= 0: break
		for item: ItemInstance in store.items.duplicate():
			if item.def_id != id or not item.searched: continue
			for bag in bags:
				need -= store.transfer_to(item,bag,need)
				if need == 0: break
			if need == 0: break
	if need > 0:
		var remaining := need
		for bag in bags: remaining = bag.add_item_auto(id,remaining)
		if remaining > 0: return false
		_buy(id,need,"smith" if ammo else "alchemy")
	if ammo:
		for slot: String in ["primary","secondary"]:
			var weapon: ItemInstance = gear[slot]
			if weapon == null or weapon.magazine_capacity() == 0: continue
			var mag: Dictionary = magazines[slot]
			if int(mag.count) > 0 and mag.ammo_id != id: continue
			var space := maxi(0,weapon.magazine_capacity()-int(mag.count))
			var rounds := rig.consume_def(id,space)
			rounds += pack.consume_def(id,space-rounds)
			if rounds > 0:
				mag.ammo_id = id
				mag.count += rounds
	return true


# Reuse live physical instances and grid objects, including the interiors of purchased cases.
func _real_item(planned: ItemInstance, originals: Dictionary) -> ItemInstance:
	var item: ItemInstance = originals.get(planned.uid,planned)
	item.gx = planned.gx
	item.gy = planned.gy
	item.rotated = planned.rotated
	item.count = planned.count
	item.raid_count = planned.raid_count
	item.insured = planned.insured
	if StashCases.TYPES.has(item.def_id) and item != planned:
		_install_grid(item.case_inventory(),planned.case_inventory(),originals)
	return item


func _install_grid(live: GridInventory, planned: GridInventory, originals: Dictionary) -> void:
	live.cols = planned.cols
	live.rows = planned.rows
	live.items.clear()
	for item in planned.items: live.items.append(_real_item(item,originals))


func _commit(cost: int, premium: int) -> void:
	var originals := {}
	for item: ItemInstance in GameState.equip_slots.values():
		if item != null: originals[item.uid] = item
	var physical_grids := GameState.owned_grids()
	for grid in physical_grids:
		for item in grid.items: originals[item.uid] = item
	for slot: String in gear:
		GameState.equip_slots[slot] = _real_item(gear[slot],originals) if gear[slot] != null else null
	_install_grid(GameState.stash,storage,originals)
	_install_grid(GameState.backpack,pack,originals)
	_install_grid(GameState.rig_inv,rig,originals)
	_install_grid(GameState.safe_box,safe,originals)
	GameState.primary_mag = magazines.primary
	GameState.secondary_mag = magazines.secondary
	GameState.hp = mini(GameState.hp,GameState.get_max_hp())
	GameState.add_gold(-cost)
	GameState.add_merchant_spent("smith",int(purchases.smith)+premium)
	GameState.add_merchant_spent("alchemy",purchases.alchemy)
	GameState._refresh_container_capacities()
	for grid in physical_grids: grid.changed.emit()

