extends RefCounted
## The terrace is a commission paid once from surplus. Display records are
## catalogue facsimiles, never ItemInstances, exchangeable stock or auras.
const IDS := ["garden","cabinet","orrery"]
const TITLES := ["蔷薇灯庭","双鸦珍藏台","星轨天仪"]
const PRICES := [1200,1800,2400]
const BUFFER := 1000
const RESIDENTS := ["vivian","arachne","luna","ignis","celine"]
const SKIES := ["鸦翼","北冕","双鱼"]


static func book() -> Dictionary:
	return GameState.business.get("terrace",{})


static func built(key: String) -> bool:
	return book().get("works",{}).has(key)


static func open() -> bool:
	return GameState.day>=31 and (GameState.seen_ending or int(GameState.business.get("closed_season",0))>=30)


static func reserve() -> int:
	return EstateBusiness.current_tax_target()+int(GameState.business.get("fees",0))+BUFFER


static func quote(key: String) -> Dictionary:
	var i := IDS.find(key)
	var cost := int(PRICES[i]) if i>=0 else 0
	var unreserved := GameState.gold-reserve()
	var available := maxi(0,unreserved)
	var reason := ""
	if i<0: reason="图纸无效"
	elif built(key): reason="已建成"
	elif not open(): reason="缴清首季税后开放"
	elif int(GameState.business.get("arrears",0))>0: reason="请先结清欠税"
	elif not GameState.pending_raid_settlement.is_empty(): reason="请先返回庄园"
	elif available<cost: reason="余款不足"
	return {"ok":reason.is_empty(),"reason":reason,"cost":cost,"free":available,"short":maxi(0,cost-unreserved)}


static func commission(key: String) -> String:
	var q := quote(key)
	if not q.ok: return q.reason
	var before := GameState.to_save_dict()
	var state: Dictionary = GameState.business.get_or_add("terrace",{})
	var works: Dictionary = state.get_or_add("works",{})
	works[key] = GameState.day
	GameState.gold-=int(q.cost)
	EstateBusiness.ledger(-int(q.cost),"露台营造",false)
	return EstateBusiness.receipt(before,"")


static func guests() -> Array[String]:
	var result: Array[String]=[]
	for id: String in RESIDENTS:
		var g: Dictionary = GameState.girls_state.get(id,{})
		if g.get("status","") in ["visiting","settled"] or g.get("pact_unlocked",false): result.append(id)
	return result


static func catalogue() -> Array[String]:
	var result: Array[String]=[]
	for id: String in ItemDB.get_items_by_cat("loot"):
		if GameState.discovered_items.has(id) or int(GameState.museum_collection.get(id,0))>0:
			result.append(id)
	result.sort_custom(func(a: String,b: String):
		var x := int(ItemDB.get_item(a).sell_value)
		var y := int(ItemDB.get_item(b).sell_value)
		return x>y if x!=y else a<b)
	return result


static func choose(key: String, value: String) -> String:
	if not built(key) or not GameState.pending_raid_settlement.is_empty(): return "请先建造"
	match key:
		"garden":
			if not value.is_empty() and value not in guests(): return "暂无可邀住客"
		"cabinet":
			if value not in catalogue(): return "尚未发现"
		"orrery":
			if value not in ["0","1","2"]: return "图纸无效"
		_: return "图纸无效"
	if book().get(key,"")==value: return ""
	var before := GameState.to_save_dict()
	GameState.business.terrace[key]=value
	return EstateBusiness.receipt(before,"")


static func valid(data: Variant, day: int) -> bool:
	if not data is Dictionary or not data.get("works",{}) is Dictionary: return false
	var works: Dictionary = data.get("works",{})
	for key in works:
		var paid: Variant = works[key]
		if key not in IDS or not (paid is int or paid is float): return false
		if not is_finite(float(paid)) or paid!=int(paid) or paid<31 or paid>day: return false
	for key in IDS:
		if data.has(key) and (not works.has(key) or not data[key] is String): return false
	var id: String = data.get("cabinet","")
	if not id.is_empty() and ItemDB.get_item(id).get("cat","")!="loot": return false
	if data.has("garden") and data.garden!="" and data.garden not in RESIDENTS: return false
	return data.get("orrery","0") in ["0","1","2"]
