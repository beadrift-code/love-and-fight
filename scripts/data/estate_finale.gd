extends RefCounted

const HEART := "relic_heart_of_moon"
const WARDEN := "boss_warden"


const SCORE := "find_music_cylinder"


static func guild_cache_available() -> bool:
	return GameState.day in range(2,7) and FirstDay.stage() in ["","done"] \
		and not GameState.finale.get("guild_cache",false) and not GameState.museum_collection.has(SCORE) \
		and GameState.count_all_owned(SCORE)==0


static func from_save(d: Dictionary) -> Dictionary:
	if d.has("finale"): return d.finale.duplicate(true)
	# Before this field existed, the codex was filled by enemy deaths only.
	var kills := {}
	for id in RaidRoutes.BOSS_OPEN_DAY:
		if d.get("discovered_mobs",{}).has(id): kills[id] = true
	var returned: bool = d.get("displayed_trophies",[]).has(HEART) or int(d.get("museum_collection",{}).get(HEART,0))>0
	return {"kills":kills,"returned":returned and kills.has(WARDEN)}


static func on_extraction() -> void:
	var state := GameState.finale
	if not state.kills.has(WARDEN) or state.get("returned",false): return
	# A heart kept through a defeat still requires a successful return.
	if HEART in GameState.displayed_trophies or GameState.count_all_owned(HEART)>0 or GameState.home_parcels.any(func(it): return it.def_id==HEART):
		state.returned = true


static func options() -> Dictionary:
	if GameState.seen_ending or not GameState.finale.kills.has(WARDEN): return {}
	return progress()


static func progress() -> Dictionary:
	var state := GameState.finale
	var mounted := HEART in GameState.displayed_trophies
	var blocked := ""
	if not state.get("returned",false): blocked = "持有或已陈列暗月之心后成功撤离，可留在庄园"
	elif int(GameState.business.get("arrears",0))>0: blocked = "先到庄园账房补缴欠税"
	var price := EstateBusiness.current_tax_target()
	var result := {"blocked":blocked,"price":price,"normal":state.kills.has(WARDEN) and blocked.is_empty() and GameState.gold>=price,
		"vow":false,"true":false,"partner":"","rooms":0,"bosses":0,"mounted":mounted}
	for kind in RaidRoutes.BOSS_OPEN_DAY:
		if state.kills.has(kind): result.bosses += 1
	for gid in ["vivian","arachne","luna","ignis","celine"]:
		var resident: Dictionary = GameState.girls_state.get(gid,{})
		var idx := int(resident.get("lair_idx",-1))
		if resident.get("status")!="settled" or idx<1 or idx>=GameState.lair_rooms.size(): continue
		if GameState.lair_rooms[idx].get("resident_id")!=gid or GameState.evaluate_room(idx).stars<5: continue
		result.rooms += 1
		if GameState.get_affection_tier(gid)>=4 and (result.partner=="" or GameState.active_partner_id==gid):
			result.partner = gid
	result.vow = blocked.is_empty() and result.partner!=""
	result["true"] = blocked.is_empty() and mounted and result.rooms==5 and result.bosses==4
	return result


static func commit(key: String) -> bool:
	var offer := options()
	if key not in ["normal","vow","true"] or not offer.get(key,false): return false
	# The scene may be skipped. Commit the selection and the buyout in one write.
	var next := GameState.to_save_dict()
	next.seen_ending = true
	next.finale.choice = key
	if key=="vow": next.finale.partner = offer.partner
	if key=="normal":
		next.gold -= offer.price
		EstateBusiness.post(next.business,"买断债契",-offer.price,false)
	for field in ["sealed","arrears","deadline","foreclosure_armed","penalty_total","penalty_day"]:
		next.business.erase(field)
	if not SaveSystem.write_save(next): return false
	GameState.seen_ending = true
	GameState.business = next.business
	GameState.finale = next.finale
	GameState.gold = next.gold
	EstateBusiness.refresh_seal()
	GameState.gold_changed.emit(GameState.gold)
	GameState.state_changed.emit()
	return true
