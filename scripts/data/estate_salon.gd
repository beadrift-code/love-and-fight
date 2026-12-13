extends RefCounted
## A private collection records successful extractions, never an inventory claim.
## Commissions use the same cash floor as the terrace. No taxable deductions.
const Terrace := preload("res://scripts/data/estate_terrace.gd")
const RARE := ["furn_lark_cage","furn_glacier_tree","furn_glass_keep"]
const COSTS := {"museum":1200,"supper":350,"furn_lark_cage":600,"furn_glacier_tree":800,"furn_glass_keep":1000}
const TABLES := ["私人博物馆","庄园宴会","稀有家具"]
const WAIT := 7
const BOND := 8


static func book() -> Dictionary:
	return GameState.business.get("salon",{})


static func unlocked() -> bool:
	return GameState.day>=61 and (GameState.seen_ending or int(GameState.business.get("closed_season",0))>=60)


static func owned(key: String) -> bool:
	return book().get("works",{}).has(key)


static func collection() -> Array[String]:
	# An item seen at the counter or merely identified in the mine cannot go on display.
	var ids: Array[String]=[]
	for id: String in GameState.museum_collection:
		if int(GameState.museum_collection[id])>0 and ItemDB.get_item(id).get("cat")=="loot": ids.append(id)
	ids.sort_custom(func(a: String,b: String):
		var x := int(ItemDB.get_item(a).sell_value)
		var y := int(ItemDB.get_item(b).sell_value)
		return x>y if x!=y else a<b)
	return ids


static func days_left() -> int:
	return maxi(0,int(book().get("banquet_day",0))+WAIT-GameState.day)


static func quote(key: String, guest := "") -> Dictionary:
	var cost := int(COSTS.get(key,0))
	var unreserved := GameState.gold-Terrace.reserve()
	var available := maxi(0,unreserved)
	var reason := ""
	if cost==0: reason="图纸无效"
	elif not unlocked(): reason="缴清第二季税后开放"
	elif not GameState.pending_raid_settlement.is_empty(): reason="请先返回庄园"
	elif owned(key): reason="已建成" if key=="museum" else "已订制"
	elif int(GameState.business.get("arrears",0))>0: reason="请先结清欠税"
	elif key=="supper" and days_left()>0: reason="筹备中"
	elif key=="supper" and guest not in Terrace.guests(): reason="暂无可邀住客"
	elif key=="museum" and GameState.museum_collection.is_empty(): reason="尚未带回藏品"
	elif available<cost: reason="余款不足"
	return {"ok":reason.is_empty(),"reason":reason,"cost":cost,"free":available,"short":maxi(0,cost-unreserved)}


static func purchase(key: String, guest := "") -> String:
	var q := quote(key,guest)
	if not q.ok: return q.reason
	var before := GameState.to_save_dict()
	var data: Dictionary = GameState.business.get_or_add("salon",{})
	var line := 0
	if key=="supper":
		line=1
		data.banquet_day=GameState.day
		data.honour=guest
		data.count=int(data.get("count",0))+1
		var guests: Dictionary=data.get_or_add("toasts",{})
		guests[guest]=int(guests.get(guest,0))+1
		GameState.girls_state[guest].affection=GameState.get_affection(guest)+BOND
		GameState._check_tier_reward(guest)
	else:
		var works: Dictionary=data.get_or_add("works",{})
		works[key]=GameState.day
		if key=="museum":
			data.exhibits=collection().slice(0,3)
			while data.exhibits.size()<3: data.exhibits.append("")
		else:
			line=2
			GameState.furniture_bag[key]=int(GameState.furniture_bag.get(key,0))+1
	GameState.gold-=int(q.cost)
	EstateBusiness.ledger(-int(q.cost),TABLES[line],false)
	var error := EstateBusiness.receipt(before,"")
	if error.is_empty():
		if line==2: GameState.furniture_changed.emit()
		if line==1: GameState.romance_changed.emit(guest)
	return error


static func hang(slot: int, id: String) -> String:
	if not owned("museum") or slot<0 or slot>=3: return "请先建造"
	if not GameState.pending_raid_settlement.is_empty(): return "请先返回庄园"
	if id not in collection(): return "尚未带回藏品"
	var ids: Array=book().exhibits
	if ids[slot]==id: return ""
	var before := GameState.to_save_dict()
	var other := ids.find(id)
	if other>=0: ids[other]=ids[slot]
	ids[slot]=id
	return EstateBusiness.receipt(before,"")


static func _count(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n==int(n) and n>0


static func valid(data: Variant, state: Dictionary) -> bool:
	if not data is Dictionary or not data.get("works",{}) is Dictionary: return false
	var works: Dictionary=data.get("works",{})
	for key in works:
		if key not in COSTS or key=="supper" or not _count(works[key]) or works[key]<61 or works[key]>state.day: return false
	if data.has("exhibits")!=works.has("museum"): return false
	if data.has("exhibits"):
		if not data.exhibits is Array or data.exhibits.size()!=3: return false
		var seen := {}
		for id in data.exhibits:
			if id=="": continue
			if not id is String or seen.has(id) or ItemDB.get_item(id).get("cat")!="loot": return false
			if int(state.get("museum_collection",{}).get(id,0))<=0: return false
			seen[id]=true
		if seen.is_empty(): return false
	if not data.has("banquet_day"):
		return not data.has("honour") and not data.has("count") and not data.has("toasts")
	if not _count(data.banquet_day) or data.banquet_day<61 or data.banquet_day>state.day: return false
	if not _count(data.get("count")) or not data.get("toasts") is Dictionary: return false
	if not data.get("honour") is String or not data.toasts.has(data.honour): return false
	var total := 0
	for guest in data.toasts:
		if guest not in Terrace.RESIDENTS or not _count(data.toasts[guest]): return false
		total+=int(data.toasts[guest])
	return total==data.count and 61+(total-1)*WAIT<=data.banquet_day
