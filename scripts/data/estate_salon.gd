extends RefCounted
## The replica gallery records successful extractions. The signed wing holds originals.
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
			data.get_or_add("unplaced",[]).append(key)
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



# Replicas remain a record of extractions. Each signed work is a single
# serialized physical item, removed from its grid until the curator releases it.
const ORIGINALS := ["find_lens_grinding_jig","find_escapement_model","find_choir_lark"]
const TRIO := 5 # tenths of a kilogram


static func originals() -> Dictionary:
	return book().get("originals",{})


static func eligible(item: ItemInstance) -> bool:
	return item!=null and item.def_id in ORIGINALS and item.count==1 and item.searched and not item.issued and not item.insured and int(item.finish.get("grade",0)) in [2,3] and item.finish.get("mark",false) and not FirstDay.reserved(item)


static func _candidates(id: String) -> Array:
	var rows: Array=[]
	for grid: GridInventory in EstateBusiness.auction_stores().values():
		for it: ItemInstance in grid.items:
			if it.def_id==id and eligible(it): rows.append({"item":it,"grid":grid})
	for it: ItemInstance in GameState.home_parcels:
		if it.def_id==id and eligible(it): rows.append({"item":it,"grid":null})
	rows.sort_custom(func(a,b):return a.item.uid<b.item.uid if a.item.finish.grade==b.item.finish.grade else a.item.finish.grade>b.item.finish.grade)
	return rows


static func candidates(id: String) -> Array:
	return _candidates(id).map(func(row):return row.item)


static func strength(finish: Dictionary) -> int:
	return 5 if int(finish.grade)==3 else 3


static func load_bonus() -> int:
	var works:=originals()
	var total:=TRIO if works.size()==ORIGINALS.size() else 0
	for key in works: total+=strength(works[key].finish)
	return total


static func change_display(id: String, uid: int, release: bool) -> String:
	if not unlocked() or not owned("museum"): return "请先建造"
	if not GameState.pending_raid_settlement.is_empty(): return "请先返回庄园"
	if id not in ORIGINALS or uid<=0: return "展品已变动"
	var placed:=originals()
	if release:
		if int(placed.get(id,{}).get("uid",0))!=uid: return "展品已变动"
		var before:=GameState.to_save_dict()
		var work:=ItemInstance.from_dict(placed[id])
		placed.erase(id)
		# A returned work can still be consigned directly from a full parcel shelf.
		work.for_auction=true
		GameState.store_at_home(work)
		return EstateBusiness.receipt(before,"")
	if placed.has(id): return "展柜已满"
	for row in _candidates(id):
		var work:ItemInstance=row.item
		if work.uid!=uid: continue
		var before:=GameState.to_save_dict()
		if row.grid==null: GameState.home_parcels.erase(work)
		else: row.grid.remove_by_uid(uid)
		book().get_or_add("originals",{})[id]=work.to_dict()
		return EstateBusiness.receipt(before,"")
	return "展品已变动"


static func _valid_originals(data: Dictionary) -> bool:
	var stored:Variant=data.get("originals",{})
	if not stored is Dictionary or (not stored.is_empty() and not data.get("works",{}).has("museum")): return false
	for key in stored:
		var work:Variant=stored[key]
		if key not in ORIGINALS or not work is Dictionary or not work.get("def_id") is String or work.def_id!=key: return false
		if not _count(work.get("uid")) or not _count(work.get("count")) or work.count!=1 or not work.get("searched") is bool or not work.searched: return false
		if work.get("insured",false) or work.get("issued",false): return false
		var stamp:Variant=work.get("finish")
		if not stamp is Dictionary or not stamp.get("mark") is bool or not stamp.mark or not _count(stamp.get("grade")) or int(stamp.grade) not in [2,3]: return false
	return true


static func _count(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n==int(n) and n>0


static func valid(data: Variant, state: Dictionary) -> bool:
	if not data is Dictionary or not data.get("works",{}) is Dictionary: return false
	var works: Dictionary=data.get("works",{})
	var unplaced: Variant=data.get("unplaced",[])
	if not unplaced is Array or unplaced.size()>RARE.size(): return false
	for id in unplaced:
		if not id in RARE or not works.has(id) or unplaced.count(id)>1: return false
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
	if not _valid_originals(data): return false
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
