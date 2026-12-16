class_name EstateBuyback
extends RefCounted
## A quote names one physical case, the stacks shown and the proceeds displayed.

const BACKPACK := -1
const WAREHOUSE := 0
const CHANGED := "货品或估价已变化，请重新查看报价"
const BULK_HINT := "本场修复材料会留下。只卖背包里已鉴定的白色至紫色散货，待拍品、礼物、装备及金色和红色藏品也会保留。"


static func storage(source: int) -> GridInventory:
	if source == BACKPACK: return GameState.backpack
	if source == WAREHOUSE: return GameState.stash
	var holder := GameState.stash.get_by_uid(source)
	return holder.case_inventory(false) if holder != null else null


static func bulk_price(item: ItemInstance, merchant: String) -> int:
	if item == null or item.count <= 0 or not item.searched or item.issued or FirstDay.reserved(item): return -1
	if item.for_auction or EstateBusiness.keep_component(item.def_id): return -1
	return GameState.loot_buyback_price(item.def_id,merchant,false,item)


static func quote(merchant: String, source: int, only_uid := 0) -> Dictionary:
	if merchant not in ["smith", "alchemy", "furniture"] or (only_uid == 0 and source != BACKPACK): return {}
	var grid := storage(source)
	if grid == null: return {}
	var candidates: Array[ItemInstance] = []
	if only_uid == 0:
		candidates = grid.items
	else:
		var single := grid.get_by_uid(only_uid)
		if single == null: return {}
		candidates.append(single)
	var stacks := {}
	var count := 0
	var gold := 0
	var basis := 0
	for item in candidates:
		if FirstDay.reserved(item) or not item.searched or item.count <= 0: continue
		var unit := bulk_price(item,merchant) if only_uid == 0 else GameState.merchant_buyback_price(item.def_id, merchant, item)
		if unit < 0: continue
		stacks[item.uid] = {"item": item.to_dict(), "unit": unit}
		count += item.count
		gold += unit * item.count
		basis += item.trade_basis()
	if only_uid != 0 and stacks.is_empty(): return {}
	var result := {"merchant":merchant, "source":source, "uid":only_uid, "stacks":stacks, "count":count, "gold":gold, "basis":basis}
	if source > 0:
		var holder := GameState.stash.get_by_uid(source)
		result["case_cell"] = Vector2i(holder.gx, holder.gy)
	return result


static func settle(shown: Dictionary) -> Dictionary:
	var stale := {"ok":false, "count":0, "gold":0, "msg":CHANGED}
	if shown.is_empty(): return stale
	var fresh := quote(str(shown.get("merchant", "")), int(shown.get("source", BACKPACK)), int(shown.get("uid", 0)))
	if fresh != shown: return stale
	if fresh.count == 0:
		return {"ok":true, "count":0, "gold":0, "msg":"背包里没有可批售的散货"}
	var grid := storage(fresh.source)
	var previous_items := grid.items.duplicate()
	var merchant: String = fresh.merchant
	var had_standing := GameState.merchant_spent.has(merchant)
	var previous_standing := int(GameState.merchant_spent.get(merchant, 0))
	var proceeds := int(fresh.gold)
	for index in range(grid.items.size() - 1, -1, -1):
		if fresh.stacks.has(grid.items[index].uid): grid.items.remove_at(index)
	var previous_business := GameState.business.duplicate(true)
	for item: ItemInstance in previous_items:
		if fresh.stacks.has(item.uid):
			EstateBusiness.record_supply(GameState.business,item.def_id,item.count)
	EstateBusiness.post_sale(GameState.business,"商人回收",proceeds,int(fresh.basis))
	GameState.gold += proceeds
	GameState.merchant_spent[merchant] = previous_standing + proceeds
	# Observers see the change only after inventory, money and standing are on disk together.
	var state := GameState.to_save_dict()
	GameState.record_sale_step(state.guide_state)
	if not SaveSystem.write_save(state):
		GameState.business = previous_business
		grid.items.assign(previous_items)
		GameState.gold -= proceeds
		if had_standing: GameState.merchant_spent[merchant] = previous_standing
		else: GameState.merchant_spent.erase(merchant)
		return {"ok":false, "count":0, "gold":0, "msg":"存档写入失败，货品已保留，可重新出售"}
	GameState.guide_state = state.guide_state
	grid.changed.emit()
	GameState.gold_changed.emit(GameState.gold)
	GameState.state_changed.emit()
	return {"ok":true, "count":fresh.count, "gold":proceeds, "msg":"已售出 %d 件　+%s" % [fresh.count, GameState.format_money(proceeds)]}
