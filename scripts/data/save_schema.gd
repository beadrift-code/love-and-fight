extends RefCounted

# JSON numbers can be either int (live snapshots) or float (parsed files).
static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _numbers(row: Dictionary, keys: Array) -> bool:
	for key in keys:
		if row.has(key) and not _number(row[key]): return false
	return true


static func _rows(value: Variant) -> bool:
	return value is Array and value.all(func(row): return row is Dictionary)


static func _fits_case(id: String, contents: Array) -> bool:
	if contents.is_empty(): return true
	var size: Vector2i = StashCases.TYPES[id].inner
	if contents.size() > size.x*size.y: return false
	for item in contents:
		var limit := maxi(1,int(ItemDB.get_item(item.def_id).get("max_stack",1)))
		if item.get("count",1) > limit*size.x*size.y: return false
	# Use exactly the same rotation, split and repack rules as the loader.
	# A probe of a backup must not advance the live allocator.
	var next := ItemInstance._next_uid
	var box := GridInventory.new(size.x,size.y)
	box.accepts_filter = StashCases.accepts.bind(id)
	var fits := box.load_array(contents).is_empty()
	ItemInstance._next_uid = next
	return fits


static func _physical(item: Variant, ids: Dictionary, nested := false) -> bool:
	if not item is Dictionary or not item.get("def_id") is String: return false
	if not item.get("for_auction",false) is bool: return false
	var id: String = ItemInstance.RETIRED_IDS.get(item.def_id,item.def_id)
	if not ItemDB.ITEMS.has(id) or not _numbers(item,["uid","gx","gy","count","quality","forge_value_limit","durability","armor_capacity","cost_basis","raid_count"]): return false
	var count := int(item.get("count",1))
	if count < 1 or count > 100000 or count != item.get("count",1): return false
	var uid := int(item.get("uid",0))
	if uid > 0:
		if ids.has(uid): return false
		ids[uid] = true
	if not _rows(item.get("affixes",[])) or not item.get("sockets",{}) is Dictionary: return false
	for trait_row in item.get("affixes",[]):
		if not trait_row.get("id") is String or not _numbers(trait_row,["value"]): return false
	for socket in item.get("sockets",{}):
		var part: Variant = item.sockets[socket]
		if nested or not _physical(part,ids,true) or not GearCraft.PARTS.has(part.def_id): return false
		if GearCraft.PARTS[part.def_id][1] != socket or socket not in GearCraft.sockets_for(ItemDB.get_item(id)): return false
	if item.has("contents"):
		if nested or not StashCases.TYPES.has(id) or not _rows(item.contents): return false
		for child in item.contents:
			if not _physical(child,ids,true) or not StashCases.accepts(child.def_id,id): return false
		if not _fits_case(id,item.contents): return false
	return true


static func valid(state: Dictionary, checkpoint := false) -> bool:
	if not _number(state.get("day")) or int(state.day) < 1: return false
	if state.has("journal") and not preload("res://scripts/data/lord_journal.gd").valid(state.journal,int(state.day)): return false
	if not _numbers(state,["day","gold","version","stash_level","next_furn_uid","blood_feast_hp_bonus","raid_entry_fee","relief_day","patron_seed"]): return false
	if int(state.get("version",1)) not in range(1,7): return false
	if not state.get("equip_slots") is Dictionary or not state.get("backpack") is Array: return false
	if not state.get("restock_unload",false) is bool: return false
	for key in ["bell_pacts","museum_origins","business","girls_state","guide_state","date_bonuses","primary_mag","secondary_mag","contracts","furniture_bag","merchant_spent","restock_targets","museum_collection","discovered_items","discovered_mobs","discovered_lore","known_combat_marks","raid_shipment","last_raid_report","weapon_mods"]:
		if state.has(key) and not state[key] is Dictionary: return false
	if not _numbers(state,["paid_crypt_day"]): return false
	if not _numbers(state.get("bell_pacts",{}),["guild","watch","return_day"]): return false
	for origin in state.get("museum_origins",{}).values():
		if not origin is Dictionary or not _numbers(origin,["day"]) or not origin.get("route","") is String: return false
		if not origin.get("partners",[]) is Array: return false
		for partner in origin.get("partners",[]):
			if not partner is String: return false
	for key in ["merchant_spent","restock_targets","museum_collection","furniture_bag","date_bonuses"]:
		if state.has(key) and not _numbers(state[key],state[key].keys()): return false
	for key in ["manor_decor","placed_furniture","lair_rooms","black_market","active_quests"]:
		if state.has(key) and not _rows(state[key]): return false
	for key in ["safe_box_size","keychain_size"]:
		if state.has(key) and (not state[key] is Array or state[key].size()!=2 or not state[key].all(_number)): return false
	for key in ["primary_mag","secondary_mag"]:
		if state.has(key) and (not _number(state[key].get("count")) or not state[key].get("ammo_id") is String): return false
	for job in state.get("contracts",{}).values():
		if not job is Dictionary or not _numbers(job,["cycle","claimed_day","target","progress","rep"]): return false
		if not job.is_empty() and (not job.get("qtype") is String or not job.get("merchant") is String or not job.has_all(["target","progress","title","rep"])): return false
	for person in state.get("girls_state",{}).values():
		if not person is Dictionary or not _numbers(person,["affection","lair_idx"]): return false
	var guide: Dictionary = state.get("guide_state",{})
	if not guide.get("seen_hints",[]) is Array or not guide.get("completed_steps",[]) is Array or not guide.get("story",{}) is Dictionary: return false
	if not state.get("displayed_trophies",[]) is Array: return false
	var story: Dictionary = guide.get("story",{})
	if not story.is_empty() and story.get("stage") not in FirstDay.STAGES: return false
	if not _numbers(story,["core_uid","porter_day"]): return false
	for room in state.get("lair_rooms",[]):
		if not _numbers(room,["idx","unlock_cost","tx","ty","tw","th"]): return false
	for p in state.get("placed_furniture",[]) + state.get("manor_decor",[]):
		if not _numbers(p,["uid","room_idx","tx","ty","mx","my","turn"]): return false
	for offer in state.get("black_market",[]):
		if not _numbers(offer,["price","qty"]): return false
		if offer.has("gear") and not _physical(offer.gear,{}): return false
	var report: Dictionary = state.get("last_raid_report",{})
	if not _rows(report.get("finds",[])): return false
	for line in report.get("finds",[]):
		if not _numbers(line,["uid","qty","remaining","value"]): return false
		var received: Variant = line.get("auction_received",{})
		if not received is Dictionary or not _numbers(received,received.keys()): return false
	var ids := {}
	for item in state.equip_slots.values():
		if item != null and not _physical(item,ids): return false
	for key in ["backpack","rig_inv","safe_box","keychain","stash","home_parcels"]:
		if not state.get(key,[]) is Array: return false
		for item in state.get(key,[]):
			if not _physical(item,ids): return false
	var book: Dictionary = state.get("business",{})
	if not preload("res://scripts/data/estate_salon.gd").valid(book.get("salon",{}),state): return false
	for original in book.get("salon",{}).get("originals",{}).values():
		if not _physical(original,ids): return false
	if not preload("res://scripts/data/estate_terrace.gd").valid(book.get("terrace",{}),int(state.day)): return false
	if not _numbers(book,["arrears","closed_season","profit","fees","deadline","penalty_day","penalty_total"]): return false
	if not _numbers(book,["freight_credit","freight_day","freight_basis"]): return false
	var basis: Variant = book.get("freight_basis",0)
	if basis<0 or basis!=int(basis): return false
	if not _rows(book.get("desk_sales",[])) or book.get("desk_sales",[]).size()>30: return false
	for sale: Dictionary in book.get("desk_sales",[]):
		if not sale.has_all(["day","paid"]) or not _numbers(sale,["day","paid"]): return false
		if sale.day<1 or sale.day>state.day or sale.paid<=0 or sale.day!=int(sale.day) or sale.paid!=int(sale.paid): return false
	var freight: Variant = book.get("freight_credit",0)
	var stamped: Variant = book.get("freight_day",0)
	if stamped!=int(stamped) or freight!=int(freight) or freight<0 or (stamped==0)!=(freight==0): return false
	if stamped>=61:
		if stamped>=90 or stamped>int(state.day) or state.day>90 or book.get("closed_season")!=60: return false
		var prior: Variant=book.get("last_accounts",{})
		if not prior is Dictionary or not _numbers(prior,prior.keys()): return false
		var cap := EstateBusiness.third_cap(prior)
		if freight>mini(cap,(int(stamped)-60)*2*EstateBusiness.THIRD_SEAL): return false
		if freight!=cap and int(freight)%EstateBusiness.THIRD_SEAL!=0: return false
	elif stamped>=31:
		if stamped>=60 or stamped>int(state.day) or int(state.day)>60: return false
		if freight>mini(EstateBusiness.RECOVERY_CAP,(int(stamped)-30)*3*EstateBusiness.RECOVERY_PER_KIND) or int(freight)%EstateBusiness.RECOVERY_PER_KIND!=0: return false
	elif stamped!=0 and (stamped<2 or stamped>=30 or freight>EstateBusiness.FREIGHT_CAP or int(freight)%EstateBusiness.FREIGHT_PER_KIND!=0): return false
	for key in ["auction","first_auction","visitor","facilities","accounts","gatehouse_book","recent_sales"]:
		if not book.get(key,{}) is Dictionary: return false
	if not book.get("last_accounts",{}) is Dictionary: return false
	for key in ["facilities","accounts","last_accounts","recent_sales"]:
		if book.has(key) and not _numbers(book[key],book[key].keys()): return false
	var visitor: Dictionary = book.get("visitor",{})
	if not _numbers(visitor,["day","who","number","qty","offer","initial_offer","resale_at_sale","first_resale_at_sale","old_offer","worth","opinion_seed","limit","patience","walk_fraction","concession","expert","expert_fee"]): return false
	if not visitor.get("rival",false) is bool or not _numbers(visitor,["commission"]): return false
	if not _numbers(book,["restored"]) or not _numbers(visitor,["wear","appraised","appraisal_precision","buyer_round"]): return false
	if visitor.has("buyer_round"):
		if int(visitor.get("who",-1))!=5 or int(visitor.buyer_round) not in [1,2,3] or visitor.buyer_round!=int(visitor.buyer_round): return false
	if not visitor.get("delivered",[]) is Array or not visitor.get("delivered",[]).all(_number): return false
	if not visitor.get("found",[]) is Array or not visitor.get("found",[]).all(_number) or not _rows(visitor.get("contents",[])): return false
	for mark in visitor.get("found",[]):
		if int(mark) not in [0,1,2] or mark != int(mark): return false
	if visitor.has("windows"):
		if not _rows(visitor.windows) or visitor.windows.size()>visitor.get("found",[]).size(): return false
		for point: Dictionary in visitor.windows:
			if not point.has_all(["x","y"]) or not _numbers(point,["x","y"]): return false
			if point.x<0 or point.x>1 or point.y<0 or point.y>1: return false
	if not visitor.get("patron",{}) is Dictionary or not _numbers(visitor.get("patron",{}),["portrait"]): return false
	if visitor.has("who") and int(visitor.who) not in range(EstateBusiness.VISITORS.size()): return false
	if visitor.get("patron",{}).has("portrait") and int(visitor.patron.portrait) not in range(EstateBusiness.Patrons.VISITORS.size()): return false
	for key in ["auction","first_auction"]:
		var lot: Dictionary = book.get(key,{})
		if not _rows(lot.get("bids",[])) or not _rows(lot.get("history",[])): return false
		if lot.get("commission_pct",5)!=5 and lot.get("commission_pct",5)!=15: return false
		if lot.has("entry"):
			if not lot.entry is Array or lot.entry.size()!=EstateBusiness.BUYERS.size() or not lot.entry.all(_number): return false
		if lot.get("live_floor",false):
			if not lot.get("specialists",[]) is Array or not lot.get("specialists",[]).all(_number): return false
			if not _numbers(lot,["direct","placed"]) or not lot.get("invited",false) is bool: return false
			if not _number(lot.get("rounds")) or int(lot.rounds) not in range(2,5): return false
			if not lot.get("tastes") is Array or not lot.tastes.all(_number) or not lot.has("wallets"): return false
		if lot.has("wallets"):
			if not lot.wallets is Array or lot.wallets.size()!=EstateBusiness.BUYERS.size(): return false
			for cash in lot.wallets:
				if not _number(cash) or cash<0 or cash!=int(cash): return false
			if not _rows(lot.get("patrons")) or lot.patrons.size()!=lot.wallets.size(): return false
			for patron in lot.patrons:
				if not _numbers(patron,["paddle"]): return false
			if not lot.get("caps") is Array or lot.caps.size()!=lot.wallets.size() or not lot.caps.all(_number): return false
		if lot.get("active",false):
			if not lot.get("source") is String or not _physical(lot.get("item"),ids): return false
			if not lot.get("caps") is Array or not lot.caps.all(_number) or lot.caps.size()!=EstateBusiness.BUYERS.size(): return false
			if not lot.has_all(["base","opening","bids"]) or not _numbers(lot,["base","opening","fee","day","number","shills"]): return false
			for bid in lot.bids:
				if not bid.has_all(["buyer","amount"]) or not _numbers(bid,["buyer","amount"]): return false
				if int(bid.buyer) not in range(-1,lot.caps.size()): return false
				if lot.has("wallets") and int(bid.buyer)>=0 and (bid.amount<1 or int(bid.amount)>int(lot.wallets[int(bid.buyer)])): return false
	if state.has("finale") and (not state.finale is Dictionary or not state.finale.get("kills") is Dictionary or not state.finale.get("returned") is bool): return false
	if state.has("finale"):
		var history: Dictionary = state.finale
		if not history.get("keepsakes",{}) is Dictionary or not history.get("guild_cache",false) is bool: return false
		for gid in history.get("keepsakes",{}):
			if not GameState.Journey.WISHES.has(gid) or not history.keepsakes[gid] is bool or not history.keepsakes[gid]: return false
		if history.get("trail","")!="" and not GameState.Journey.WISHES.has(history.trail): return false
		var tour: Variant = history.get("tour",0)
		if not _number(tour) or tour<0 or tour!=floorf(tour): return false
	if state.has("finale") and not state.finale.kills.values().all(func(flag): return flag is bool and flag): return false
	if state.has("tax_checkpoint"):
		var point: Variant = state.tax_checkpoint
		if checkpoint or not point is Dictionary or not _number(point.get("bill_day")): return false
		if not point.get("state") is Dictionary or not valid(point.state,true): return false
	return true
