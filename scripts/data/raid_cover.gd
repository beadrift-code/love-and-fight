extends RefCounted
## The same item-by-item decision drives the dispatch preview and the saved loss receipt.
const STARTERS := ["wpn_shortsword","wpn_crossbow","wpn_mlock_t1_rust","pick_copper",
	"helm_leather","arm_hunter_coat","legs_t1_cloth","rig_scout","bag_delver"]


static func migrate_starters() -> void:
	# Before provenance was stored, the starting kit was minted consecutively.
	# Repairs add to cost_basis, so corroborate repaired armour with its siblings.
	var cohort := ["pick_copper","helm_leather","arm_hunter_coat","legs_t1_cloth","rig_scout","bag_delver"]
	var first := {}
	var batches := {}
	var all_items := GameState.equip_slots.values()+GameState.home_parcels
	for grid in GameState.owned_grids(true,false): all_items.append_array(grid.items)
	for item: ItemInstance in all_items:
		if item==null or not item.insured or item.def_id not in STARTERS: continue
		var index := cohort.find(item.def_id)
		if index>=0:
			var batch: Array=batches.get_or_add(item.uid-index,[])
			batch.append(item)
		if item.cost_basis>0: continue
		if not first.has(item.def_id) or item.uid<first[item.def_id].uid: first[item.def_id]=item
	for batch: Array in batches.values():
		if batch.size()<3: continue
		for item: ItemInstance in batch:
			if item.def_id in ["helm_leather","arm_hunter_coat","legs_t1_cloth"]:
				if not first.has(item.def_id) or item.uid<first[item.def_id].uid: first[item.def_id]=item
	for item: ItemInstance in first.values(): item.starter_cover=true


static func _premium(price: int) -> int:
	return maxi(10,roundi(price*.12))


static func _discount(raw: int) -> int:
	if raw==0: return 0
	var disc := clampf(float(GameState.get_accessory_modifiers().insure_discount),0,.50)
	return maxi(1,roundi(raw*(1.0-.15*EstateBusiness.level("workshop"))*(1.0-disc)))


static func _body_value(item: ItemInstance) -> int:
	var value := item.unit_value()
	if not item.issued:
		for part: Dictionary in item.sockets.values(): value-=int(GearCraft.PARTS[part.def_id][4])
	return value


static func quote(slots: Dictionary) -> Dictionary:
	var gear := {}
	var parts := {}
	var raw := 0
	var extras := 0
	for item: ItemInstance in slots.values():
		if item==null: continue
		if not item.insured:
			var data := ItemDB.get_item(item.def_id)
			var bonus := maxi(0,_body_value(item)-int(data.get("sell_value",0)))
			gear[item.uid]=item.def_id
			raw+=_premium(int(data.get("price",80))+bonus)
		for part: Dictionary in item.sockets.values():
			if not part.get("insured",false):
				parts[int(part.uid)]=[item.uid,part.def_id]
				extras+=_premium(int(ItemDB.get_item(part.def_id).price))
	return {"gear":gear,"parts":parts,"gear_cost":_discount(raw),"part_cost":_discount(extras)}


static func cost(offer: Dictionary, gear: bool, parts: bool) -> int:
	return (int(offer.gear_cost) if gear else 0)+(int(offer.part_cost) if parts else 0)


static func apply(slots: Dictionary, gear: bool, parts: bool) -> void:
	for item: ItemInstance in slots.values():
		if item==null: continue
		if gear: item.insured=true
		if parts:
			for part: Dictionary in item.sockets.values(): part.insured=true


var kept := {"safe":{}, "keys":{}, "starter":{}, "claimed":{}, "fittings":{}}
var losses := {}
var claims := 0
var returned := 0
var committing := false
var cover_gear := false
var cover_parts := false


func _keep(group: Dictionary,id: String,qty: int) -> void:
	group[id]=int(group.get(id,0))+qty


func _lose(id: String,qty: int,value: int) -> void:
	var line: Dictionary=losses.get_or_add(id,{"qty":0,"value":0})
	line.qty+=qty
	line.value+=value


func _return_part(record: Dictionary) -> void:
	var item := ItemInstance.from_dict(record)
	item.raid_count=0
	var boxes := StashCases.case_plan(GameState.stash,item.def_id,1,item)
	if boxes.is_empty(): GameState.store_at_home(item)
	else: GameState.stash.get_by_uid(boxes[0].uid).case_inventory().try_place_instance_auto(item)


func _settle_item(item: ItemInstance,worn: bool) -> bool:
	var survives := (item.insured or (worn and cover_gear)) and item.cover_eligible()
	if not survives:
		_lose(item.def_id,item.count,item.count*_body_value(item))
	elif item.starter_cover:
		_keep(kept.starter,item.def_id,item.count)
	else:
		_keep(kept.claimed,item.def_id,item.count)
		claims+=1
		if committing: item.insured=false
	for socket: String in item.sockets.keys():
		var record: Dictionary=item.sockets[socket]
		var covered := bool(record.get("insured",false)) or (worn and cover_parts)
		if covered:
			claims+=1
			if committing: record.insured=false
			_keep(kept.claimed if survives else kept.fittings,record.def_id,1)
			if not survives:
				returned+=1
				if committing: _return_part(record)
		else:
			_lose(record.def_id,1,0 if item.issued else int(GearCraft.PARTS[record.def_id][4]))
		if committing and (not survives or not covered):
			item.sockets.erase(socket)
	return survives


func resolve(commit := false,gear := false,parts := false) -> Dictionary:
	committing=commit
	cover_gear=gear
	cover_parts=parts
	# Safe storage takes precedence. It never spends a policy, including on fitted parts.
	for source in ["safe","keys"]:
		var grid := GameState.safe_box if source=="safe" else GameState.keychain
		for item in grid.items:
			_keep(kept[source],item.def_id,item.count)
			for part: Dictionary in item.sockets.values(): _keep(kept[source],part.def_id,1)
	for grid in [GameState.backpack,GameState.rig_inv]:
		var saved: Array[ItemInstance]=[]
		for item: ItemInstance in grid.items:
			if _settle_item(item,false): saved.append(item)
		if committing:
			grid.items=saved
			grid.changed.emit()
	for slot in ["primary","secondary"]:
		var mag := GameState.primary_mag if slot=="primary" else GameState.secondary_mag
		var rounds := int(mag.count)
		if rounds>0 and GameState.equip_slots.get(slot)!=null:
			_lose(mag.ammo_id,rounds,rounds*int(ItemDB.get_item(mag.ammo_id).sell_value))
		if committing:
			mag.count=0
			mag.erase("raid_count")
	for slot: String in GameState.equip_slots:
		var item: ItemInstance=GameState.equip_slots[slot]
		if item!=null and not _settle_item(item,true) and committing: GameState.equip_slots[slot]=null
	var count := 0
	var value := 0
	for line: Dictionary in losses.values():
		count+=int(line.qty)
		value+=int(line.value)
	return {"protected_items":kept,"losses":losses,"lost_items":count,"lost_value":value,"claims":claims}
