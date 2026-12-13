class_name RaidLoadout
extends RefCounted

const PRESETS := {
	"light": {"name":"轻装快搜", "gear":["wpn_shortsword","","pick_copper","","","legs_t1_cloth","rig_scout","bag_t1_satchel"],
		"supplies":{"item_torch":8,"med_bandage":2}},
	"patrol": {"name":"常规清矿", "gear":["wpn_crossbow","wpn_shortsword","pick_iron","helm_t2_steel","arm_hunter_coat","legs_t2_iron","rig_scout","bag_delver"],
		"supplies":{"item_torch":12,"med_bandage":2,"pot_heal":1,"ammo_bolt":30}},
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


static func prepare(id: String, insure := false, apply := false, displayed := {}) -> Dictionary:
	if not PRESETS.has(id): return {"ok":false,"cost":0,"msg":"未知的配装"}
	var plan := RaidLoadout.new()
	# Planning runs synchronously on private grids. Only a committed purchase needs permanent IDs.
	var first_uid := ItemInstance._next_uid
	var result := plan._prepare(PRESETS[id],insure)
	if apply and result.ok and not displayed.is_empty():
		for key in ["cost","premium","pieces","magazines","reserve_rounds","routes"]:
			if result[key] != displayed.get(key):
				result.ok = false
				result.msg = "装备或报价有变，请核对当前配装"
				break
	if not apply or not result.ok:
		ItemInstance._next_uid = first_uid
		return result
	if insure:
		for item: ItemInstance in plan.gear.values():
			if item != null: item.insured = true
	plan._commit(result.cost,result.premium)
	result.msg = "%s已备好 · 花费 %s" % [PRESETS[id].name, GameState.format_money(result.cost)]
	return result


func _prepare(preset: Dictionary, insure: bool) -> Dictionary:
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
			gear[slot] = ItemInstance.create(id)
			gear[slot].cost_basis = _buy(id,1,"smith")
		else: owned += 1
	if not GameState.valid_hands(gear.primary,gear.secondary): return _failure("盾牌须与刀、剑或钉锤搭配")
	# This source holds items in transit while the two hands, carriers and warehouse trade places.
	var outgoing := GridInventory.new()
	stock.push_front(outgoing)
	var cartridge := ""
	for id: String in preset.supplies:
		if ItemDB.get_item(id).cat == "ammo": cartridge = id
	for slot: String in ["primary","secondary"]:
		var weapon: ItemInstance = gear[slot]
		var uid := weapon.uid if weapon != null else -1
		var mag: Dictionary = loaded.get(uid,{})
		if not mag.is_empty() and (cartridge.is_empty() or int(mag.count) == 0 or mag.ammo_id == cartridge):
			magazines[slot] = mag
			loaded.erase(uid)
		else:
			magazines[slot] = {"count":0, "ammo_id":ItemDB.default_ammo(weapon)}
	for mag: Dictionary in loaded.values():
		if int(mag.count) > 0: outgoing.items.append(ItemInstance.create(mag.ammo_id,mag.count))
	outgoing.items.append_array(available.values())
	for slot: String in ["bag","rig"]:
		var grid := pack if slot == "bag" else rig
		var data := ItemDB.get_item(gear[slot].def_id)
		for item in grid.set_dimensions(data.grid_cols,data.grid_rows):
			if slot == "rig" and pack.try_place_instance_auto(item): continue
			outgoing.items.append(item)
	for id: String in preset.supplies:
		if not _supply(id,preset.supplies[id]): return _failure("携具装不下%s" % ItemDB.get_item(id).name)
	stock.erase(outgoing)
	for item: ItemInstance in outgoing.items.duplicate():
		for destination in stock:
			outgoing.transfer_to(item,destination)
			if outgoing.get_by_uid(item.uid) == null: break
		if outgoing.get_by_uid(item.uid) != null:
			return _failure("仓库放不下换回的" + str(ItemDB.get_item(item.def_id).name))
	var premium := GameState.insurance_for(gear) if insure else 0
	var cost := int(purchases.smith) + int(purchases.alchemy) + premium
	var readiness := RaidRoutes.readiness(gear)
	var routes := {}
	for id: String in RaidRoutes.ROUTES:
		routes[id] = RaidRoutes.quote(id,readiness,GameState.gold-cost)
	var pieces := {}
	for slot: String in SLOTS:
		var item: ItemInstance = gear[slot]
		if item != null:
			pieces[slot] = {"uid":0 if bought_slots.has(slot) else item.uid, "grade":item.display_grade(),
				"parts":item.sockets.size(), "value":item.unit_value(), "durability":item.durability}
	var reserve_rounds := 0 if cartridge.is_empty() else rig.count_def(cartridge,true) + pack.count_def(cartridge,true)
	var result := {"ok":true,"cost":cost,"premium":premium,"owned":owned,"readiness":readiness,
		"bought_slots":bought_slots, "pieces":pieces, "magazines":magazines.duplicate(true), "reserve_rounds":reserve_rounds, "routes":routes, "msg":"配装已就绪"}
	if not locked.is_empty():
		result.ok = false
		result.msg = locked
	elif GameState.gold < cost:
		result.ok = false
		result.msg = "钱币还差 %s" % GameState.format_money(cost-GameState.gold)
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


func _buy(id: String, count: int, merchant: String) -> int:
	var data := ItemDB.get_item(id)
	# Only purchases are gated. Reusing an owned or recovered piece is always legal.
	var gate := GameState.merchant_gear_requirement(id)
	if locked.is_empty() and not str(gate.get("reason","")).is_empty():
		locked = "%s未解锁 · %s" % [data.name,gate.reason]
	elif int(data.get("req_rep",1)) > GameState.get_merchant_level(merchant) and locked.is_empty():
		locked = "%s需%s声望 %d" % [data.name,"巴林" if merchant == "smith" else "药商",int(data.req_rep)]
	var cost := maxi(1,roundi(float(data.price)*count*(1.0-discount)))
	purchases[merchant] += cost
	return cost


func _supply(id: String, target: int) -> bool:
	var ammo: bool = ItemDB.get_item(id).cat == "ammo"
	var need := target - rig.count_def(id,true) - pack.count_def(id,true)
	var purchase := 0
	if ammo:
		for mag: Dictionary in magazines.values():
			if mag.ammo_id == id: need -= int(mag.count)
		need = maxi(0,need)
		for slot: String in ["primary","secondary"]:
			var weapon: ItemInstance = gear[slot]
			if weapon == null or id not in ItemDB.ammunition(weapon): continue
			var mag: Dictionary = magazines[slot]
			var room := maxi(0,weapon.magazine_capacity()-int(mag.count))
			if room == 0: continue
			# Put incoming rounds directly into the magazine before opening an existing carried box.
			var top_up := mini(room,need)
			var from_stock := 0
			for store in stock:
				if from_stock == top_up: break
				from_stock += store.consume_def(id,top_up-from_stock,true)
			purchase += top_up-from_stock
			need -= top_up
			var rounds := rig.consume_def(id,room-top_up,true)
			rounds += pack.consume_def(id,room-top_up-rounds,true)
			if rounds + top_up > 0:
				mag.ammo_id = id
				mag.count += rounds + top_up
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
		purchase += need
		var cost := _buy(id,purchase,"smith" if ammo else "alchemy")
		var goods := ItemInstance.create(id,need)
		goods.cost_basis = cost*need/purchase
		for bag in bags:
			if bag.try_place_instance_auto(goods): return true
		return false
	if purchase>0: _buy(id,purchase,"smith" if ammo else "alchemy")
	return true


# Reuse live physical instances and grid objects, including the interiors of purchased cases.
func _real_item(planned: ItemInstance, originals: Dictionary) -> ItemInstance:
	var item: ItemInstance = originals.get(planned.uid,planned)
	item.gx = planned.gx
	item.gy = planned.gy
	item.rotated = planned.rotated
	item.count = planned.count
	item.cost_basis = planned.cost_basis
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
	if cost>premium: EstateBusiness.ledger(premium-cost,"商店购货",false)
	if premium>0: EstateBusiness.ledger(-premium,"装备投保",false)
	GameState.add_gold(-cost)
	GameState.add_merchant_spent("smith",int(purchases.smith)+premium)
	GameState.add_merchant_spent("alchemy",purchases.alchemy)
	GameState._refresh_container_capacities()
	for grid in physical_grids: grid.changed.emit()

