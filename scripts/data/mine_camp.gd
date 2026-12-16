class_name MineCamp
extends RefCounted

const POSTAGE := 180
const MIN_CARGO_VALUE := 80
const KIT_PRICE := 65


static func postage(value: int) -> int:
	return mini(POSTAGE,ceili(value * 0.45))


static func cargo_limit() -> int:
	return 1 + 2 * EstateBusiness.level("winch")


static func cargo_remaining() -> int:
	var used: int = 0 if GameState.raid_shipment.is_empty() else 1 + GameState.raid_shipment.get("earlier",[]).size()
	return maxi(0,cargo_limit()-used)


static func offer(item: ItemInstance) -> Dictionary:
	if item == null or not item.searched or GameState.backpack.get_by_uid(item.uid) != item:
		return {"ok":false,"msg":"请选择背包里的已鉴定物品"}
	var value := 0 if item.unit_value() <= 0 else EstateBusiness.valuation(item)
	var fee := postage(value)
	var places := StashCases.delivery_plan(GameState.stash,item,item.count)
	var space := 0
	for place in places: space += int(place.count)
	var problem := ""
	if cargo_remaining()==0: problem = "本趟货位已用完"
	elif value < MIN_CARGO_VALUE: problem = "整组货值须达 " + GameState.format_money(MIN_CARGO_VALUE)
	elif space < item.count: problem = "庄园仓库还差 %d 件的位置" % (item.count-space)
	elif GameState.gold < fee: problem = "运费差 " + GameState.format_money(fee-GameState.gold)
	return {"ok":problem.is_empty(),"msg":problem,"id":item.def_id,"uid":item.uid,"count":item.count,
		"value":value,"fee":fee,"places":places,"physical":item.to_dict()}


static func dispatch(item: ItemInstance, displayed: Dictionary) -> Dictionary:
	var quote := offer(item)
	if not quote.ok: return quote
	if displayed != quote: return {"ok":false,"msg":"货物或收件位置已变，请核对新货单"}
	# The entire group must fit before any unit leaves the field. Spent and unsent quotes cannot be reused.
	var receipt := {"id":item.def_id,"uid":item.uid,"count":item.count,"grade":item.display_grade(),
		"value":quote.value,"fee":quote.fee,"places":quote.places}
	if not GameState.raid_shipment.is_empty():
		var last := GameState.raid_shipment.duplicate(true)
		var earlier: Array = last.get("earlier",[])
		last.erase("earlier")
		earlier.append(last)
		receipt.earlier = earlier
	GameState.raid_shipment = receipt
	# A shipment is separate from the finds the player carries through an exit.
	if item.def_id==GameState.Finale.SCORE and item.raid_count>0: GameState.finale.guild_cache=true
	item.raid_count = 0
	StashCases.deliver(GameState.backpack,item,GameState.stash,quote.places)
	EstateBusiness.ledger(-int(quote.fee),"矿区邮费",false)
	GameState.add_gold(-int(quote.fee))
	return {"ok":true,"msg":"货物已送达庄园","receipt":receipt}


static func _pack_kit(rig: GridInventory, pack: GridInventory) -> bool:
	var bandages := rig.add_item_auto("med_bandage",2)
	var picks := rig.add_item_auto("item_lockpick",1,true)
	return pack.add_item_auto("med_bandage",bandages) == 0 and pack.add_item_auto("item_lockpick",picks,true) == 0


static func supply_offer() -> Dictionary:
	if GameState.gold < KIT_PRICE: return {"ok":false,"msg":"补给费差 " + GameState.format_money(KIT_PRICE-GameState.gold)}
	var next_uid := ItemInstance._next_uid
	var fits := _pack_kit(GameState.rig_inv.copy_layout(),GameState.backpack.copy_layout())
	ItemInstance._next_uid = next_uid
	return {"ok":fits,"msg":"" if fits else "请腾出绷带和开锁器的空间"}


static func buy_supplies() -> Dictionary:
	var quote := supply_offer()
	if not quote.ok: return quote
	_pack_kit(GameState.rig_inv,GameState.backpack)
	EstateBusiness.ledger(-KIT_PRICE,"营地补给",false)
	GameState.add_gold(-KIT_PRICE)
	return {"ok":true,"msg":"已领到绷带 ×2、开锁器 ×1"}
