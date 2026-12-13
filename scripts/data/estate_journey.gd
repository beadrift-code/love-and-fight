extends RefCounted
## The gallery owns only permanent achievements. A tour's proof of victory
## exists for one raid and is never reconstructed from the lifetime kill list.

const WISHES := {
	"vivian":["find_music_cylinder","夜曲","想听老车站的报时曲。最后一拍，留给汽笛。"],
	"arachne":["find_suture_bobbin","织影","药房那块麻线板，替我留着。你的窗帘上还缺几颗星星。"],
	"luna":["find_chem_retort","凝露","那只细脖子弯弯的，上面有三道蓝线。我想拿它接第一滴晨露。"],
	"ignis":["find_pump_gauge","炉心","泵房那块压力表，红针卡住的。搭档，给我留着！"],
	"celine":["find_choir_fork","回声","唱诗班起调的那把音叉，还在吗？我想再听一回。"],
}
const CRESTS := {
	"mini_spider_queen":["蛛后","find_oldmoon_astrolabe","带回一件旧物"],
	"mini_fungal_colossus":["腐菌巨像","find_fossil_heart","带回三份矿石"],
	"mini_crimson_duke":["猩红大公爵","relic_painting","带回蓝色以上旧物"],
	"boss_warden":["守坛骑士","relic_heart_of_moon","带回两种旧物"],
}
const BOND := 30
const COMFORT := 12


static func gifted(gid: String) -> bool:
	return GameState.finale.get("keepsakes",{}).has(gid)


static func target() -> String:
	var gid := str(GameState.finale.get("trail",""))
	return str(WISHES[gid][0]) if WISHES.has(gid) and not gifted(gid) else ""


static func follow(gid: String) -> String:
	if not WISHES.has(gid) or gifted(gid) or EstateBusiness.is_foreclosed(): return "心愿已变化"
	var before := GameState.to_save_dict()
	GameState.finale.trail = "" if gid==GameState.finale.get("trail","") else gid
	if GameState.finale.trail!="": GameState.journal.pinned=""
	return EstateBusiness.receipt(before,"")


static func available(gid: String) -> ItemInstance:
	if not WISHES.has(gid) or gifted(gid): return null
	var id: String = WISHES[gid][0]
	for grid in GameState.owned_grids(true,false):
		for item in grid.items:
			if item.def_id==id and item.searched and item.count>0 and not item.issued and not item.insured and not item.for_auction and not FirstDay.reserved(item):
				return item
	return null


static func dedicate(gid: String, uid: int) -> String:
	var resident: Dictionary = GameState.girls_state.get(gid,{})
	if EstateBusiness.is_foreclosed() or FirstDay.stage() not in ["","done"] or resident.get("status","") not in ["visiting","settled"]:
		return "等她来到庄园再送出"
	var item := available(gid)
	if item==null or item.uid!=uid: return "藏品已变化，请重新查看"
	for grid in GameState.owned_grids(true,false):
		if grid.get_by_uid(uid)!=item: continue
		var before := GameState.to_save_dict()
		item.take_units(1)
		if item.count==0: grid.remove_by_uid(uid)
		else: grid.changed.emit()
		GameState.finale.get_or_add("keepsakes",{})[gid] = true
		if GameState.finale.get("trail","")==gid: GameState.finale.trail = ""
		resident.affection = int(resident.get("affection",0))+BOND
		GameState._check_tier_reward(gid)
		var err := EstateBusiness.receipt(before,"")
		if err.is_empty(): GameState.romance_changed.emit(gid)
		return err
	return "找不到这件藏品"


static func next_guest() -> String:
	var remaining := WISHES.keys().filter(func(g): return GameState.girls_state.get(g,{}).get("status","")!="settled")
	if remaining.is_empty(): return ""
	return str(remaining[GameState.get_month()%remaining.size()])


static func tour_target() -> String:
	return str(CRESTS.keys()[int(GameState.finale.get("tour",0))%CRESTS.size()])


static func tour_title() -> String:
	var goal: Array = CRESTS[tour_target()]
	return "第 %d 站 · 击败%s并%s" % [int(GameState.finale.get("tour",0))+1,goal[0],goal[2]]


static func on_return(report: Dictionary) -> void:
	if not GameState.seen_ending or not report.get("extracted",false) or report.has("tour_clear"): return
	var kind := tour_target()
	if not GameState.raid_run_buffs.get("tour_kills",{}).has(kind): return
	var ore := 0
	var distinct := {}
	var fine := false
	for line: Dictionary in report.get("finds",[]):
		var id := str(line.id)
		if int(line.qty)<=0: continue
		if id.begins_with("ore_"): ore += int(line.qty)
		if id.begins_with("find_"):
			distinct[id] = true
			if ItemDB.get_item_rarity(id)>=3: fine = true
	match kind:
		"mini_spider_queen":
			if distinct.is_empty(): return
		"mini_fungal_colossus":
			if ore<3: return
		"mini_crimson_duke":
			if not fine: return
		"boss_warden":
			if distinct.size()<2: return
	report.tour_clear = kind
	GameState.finale.tour = int(GameState.finale.get("tour",0))+1
	GameState.raid_run_buffs.erase("tour_kills")
