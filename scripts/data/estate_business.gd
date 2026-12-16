class_name EstateBusiness
extends RefCounted

const Patrons := preload("res://scripts/data/counter_patrons.gd")
const VISITS_PER_DAY := 10
const LOTS_PER_SESSION := 5
const MAX_RAISES := 4
const FREIGHT_PER_KIND := 20
const FREIGHT_CAP := 600
const FREIGHT_PROFIT_LIMIT := 3500
const RECOVERY_FULL_BELOW := 3000
const RECOVERY_SEAL_STEP := 60
const RECOVERY_PER_KIND := 40
const RECOVERY_CAP := 3000
const THIRD_SEAL := 80
const THIRD_LIMIT := 4000
const HIGH_ASK := 600
const AUCTION_VALUE_FLOOR := 100 # Copper per individual item, exclusive.
const AUCTION_VALUE_NOTICE := "单件估值须高于 1\ued01"
const BUYERS := ["旧贵族", "矿藏家", "教会密探", "退役军需官", "钟表匠", "古董贩"]
const VISITORS := ["落魄矿工", "流浪古董贩", "走私掮客", "受伤逃兵", "炼金学徒", "债主信使"]
# Every counter sample has authored marks, a mounted illustration and lookalikes.
# These pieces have a recognized maker's mark, including on resale.
const SIGNED := ["find_charter_engine_model","find_exile_crown","find_opal_raven_mask","find_black_tide_pearl"]
const VISITOR_POOLS := {
	0: ["find_shift_tally","find_heel_plate","find_shift_whistle","find_rail_spike","find_washer_stack","find_worm_pair","find_porter_badge","find_cap_badge","find_cask_seal","find_ore_streakplate","find_points_key","find_engine_plate","find_pump_gauge","find_vent_fan","find_charter_engine_model","find_first_rail_spike"],
	1: ["find_bread_stamp","find_goblet_marker","find_wax_stamp_handle","find_binding_clasp","find_music_cylinder","find_porcelain_cameo","find_tuition_medal","find_mourning_locket","find_meridian_compass","find_theater_opera_lens","find_rook_seal","find_founder_watch","find_choir_rosette","find_choir_fork","find_exile_crown","find_nightingale_whistle"],
	2: ["find_cotter_pin","find_bottle_ticket","find_relay_contact","find_map_dividers","find_date_wheel","find_iris_diaphragm","find_cask_seal","find_spur_gear","find_lens_loupe","find_rook_seal","find_meridian_compass","find_oldmoon_astrolabe","find_optics_cap","find_hand_transit","find_opal_raven_mask","find_judges_balance"],
	3: ["find_signal_flag","find_rail_waybill","find_semaphore_bolt","find_ticket_roll","find_signal_lens","find_vow_tablet","find_cap_badge","find_porter_badge","find_points_key","find_engine_plate","find_tuition_medal","find_pilgrim_lantern","find_lamp_wick_lift","find_telegram_key","find_rail_feeler","find_ice_courier_baton"],
	4: ["find_pill_tile","find_gauze_roll","find_eye_cup","find_suture_bobbin","find_ceramic_inhaler","find_apothecary_beam","find_ore_streakplate","find_lens_loupe","find_theater_opera_lens","find_pilgrim_lantern","relic_chalice","find_rift_goblet","find_bell_rope_tassel","find_silver_thurible","find_black_tide_pearl","find_moonmilk_flask"],
	5: ["find_porter_badge","find_spur_gear","find_points_key","find_lens_loupe","find_mourning_locket"],
}
const FACILITIES := {
	"workshop":["铁匠工棚","ore_copper",180,"维修与投保折扣，仓库扩容"],
	"winch":["蒸汽绞盘","ore_iron",220,"每级多寄 2 组，中层维护费减 2\ued02"],
	"clock":["庄园钟楼","ore_copper",260,"每级延后破晓 30 秒，预告拍卖偏好"],
	"cellar":["温室酒窖","ore_iron",160,"每日药品，提高票房"],
	"gate":["正门马道","ore_iron",200,"吸引更富裕的访客与买家"],
}
const AUCTION_CATS := ["loot","weapon","armor","helmet","legs","accessory","mod"]
const PREFERENCES := ["antique","ore","chapel","armory","tools","civil"]


# JSON represents numbers as floats. Array membership in Godot distinguishes
# 2 from 2.0, so old observations must be normalized before a revisit.
static func restore_counter_numbers(book: Dictionary) -> void:
	var works: Dictionary = book.get("terrace",{}).get("works",{})
	for key in works: works[key]=int(works[key])
	var salon: Dictionary = book.get("salon",{})
	for field in ["works","toasts"]:
		for key in salon.get(field,{}): salon[field][key]=int(salon[field][key])
	for field in ["banquet_day","count"]:
		if salon.has(field): salon[field]=int(salon[field])
	var v: Dictionary = book.get("visitor",{})
	if v.has("delivered"):
		for i in v.delivered.size(): v.delivered[i] = int(v.delivered[i])
	if v.has("found"):
		var seen := []
		for value in v.found:
			if int(value) not in seen: seen.append(int(value))
		v.found = seen
	var lot: Dictionary = book.get("auction",{})
	for key in ["tastes","specialists"]:
		if lot.has(key):
			for i in lot[key].size(): lot[key][i] = int(lot[key][i])
	if lot.has("wallets"):
		for i in lot.wallets.size():
			lot.wallets[i] = int(lot.wallets[i])
			if lot.patrons[i].has("paddle"): lot.patrons[i].paddle = int(lot.patrons[i].paddle)


static func level(key: String) -> int:
	if GameState.business.get("sealed","") == key: return 0
	return int(GameState.business.get("facilities",{}).get(key,0))


static func receipt(before: Dictionary, msg: String) -> String:
	if not SaveSystem.save_game():
		GameState.load_save_dict(before)
		return "存档写入失败，请重试"
	GameState.gold_changed.emit(GameState.gold)
	GameState.state_changed.emit()
	return msg


static func post(book: Dictionary, account: String, amount: int, taxable := true) -> void:
	if not book.has("accounts"): book.accounts = {}
	book.accounts[account] = int(book.accounts.get(account,0)) + amount
	if taxable: book.profit = int(book.get("profit",0)) + amount


static func ledger(amount: int, account: String, taxable := true) -> void:
	post(GameState.business,account,amount,taxable)


# Seal amounts belong to the bill they were earned against. Sales close
# further eligibility, never invalidate seals earned on previous returns.
# Use only last season's realized sales and bounties. Spending the wallet,
# buying stock and holding a banquet cannot raise the current allowance.
static func third_cap(previous: Dictionary) -> int:
	var income := int(previous.get("委托赏金",0))
	var sales := 0
	for key in ["商人回收","访客求购","拍卖净收"]: sales+=int(previous.get(key,0))
	income+=maxi(0,sales+int(previous.get("已售货成本",0)))
	return clampi((11000-income)*2/3,0,THIRD_LIMIT)


# Freeze support against the closed first ledger. The current season's sale
# date, unsold purchases and cash spending never change an earned seal.
static func second_cap(previous: Dictionary) -> int:
	var net := int(previous.get("已售货成本",0))
	for key in ["商人回收","拍卖净收","访客求购"]:
		net += int(previous.get(key,0))
	var steps := maxi(0,net-RECOVERY_FULL_BELOW)/RECOVERY_SEAL_STEP
	return maxi(0,RECOVERY_CAP-steps*RECOVERY_PER_KIND)


static func freight_cap() -> int:
	if GameState.seen_ending: return 0
	match next_tax_day():
		30: return FREIGHT_CAP
		60:
			var cap := second_cap(GameState.business.get("last_accounts",{}))
			# A migrated save can already hold more than the new allowance.
			if int(GameState.business.get("freight_day",0)) in range(31,60):
				return maxi(cap,clampi(int(GameState.business.get("freight_credit",0)),0,RECOVERY_CAP))
			return cap
		90: return third_cap(GameState.business.get("last_accounts",{}))
	return 0


static func trade_receipts() -> int:
	# The two books are already saved, including saves from before this rule.
	# Count real sales, never wallet balance, borrowing, or the goods on hand.
	var amount := 0
	for account in ["last_accounts","accounts"]:
		var book: Dictionary = GameState.business.get(account,{})
		for key in ["商人回收","拍卖净收","访客求购"]: amount+=int(book.get(key,0))
	return amount


# Historical sales indicator only. Unsold stock,
# upkeep and a loss beyond the sale proceeds cannot reopen the allowance.
static func _recovered_principal(book: Dictionary) -> int:
	if book.has("freight_basis"): return int(book.freight_basis)
	# Legacy saves have aggregate costs, but no per-sale breakdown.
	var prior := 0
	for key in ["last_accounts","accounts"]:
		var lines: Dictionary = book.get(key,{})
		var gross := int(lines.get("拍卖净收",0))+int(lines.get("商人回收",0))+int(lines.get("访客求购",0))
		prior += clampi(-int(lines.get("已售货成本",0)),0,gross)
	return prior


static func freight_progress() -> int:
	return maxi(0,trade_receipts()-_recovered_principal(GameState.business))


static func post_sale(book: Dictionary, account: String, proceeds: int, basis: int) -> void:
	if GameState.day<=60 and basis>0:
		book.freight_basis = _recovered_principal(book)+mini(proceeds,basis)
	post(book,account,proceeds)
	post(book,"已售货成本",-basis)


static func freight_credit() -> int:
	var stamped := int(GameState.business.get("freight_day",0))
	if stamped<=0 or (stamped/30+1)*30!=next_tax_day(): return 0
	return clampi(int(GameState.business.get("freight_credit",0)),0,freight_cap())


static func stamp_freight(report: Dictionary) -> void:
	var day := GameState.day
	var cap := freight_cap()
	if cap==0 or day<2 or day%30==0: return
	if int(report.get("day_completed",0))!=day or report.has("freight_earned"): return
	if not report.get("extracted",false) or int(GameState.business.get("freight_day",0))>=day: return
	var second := next_tax_day()==60
	var third := next_tax_day()==90
	if not second and not third and int(GameState.business.get("profit",0))>=FREIGHT_PROFIT_LIMIT: return
	var kinds := {}
	var quota := 3 if second else 2
	for line: Dictionary in report.get("finds",[]):
		var id := str(line.get("id",""))
		if int(line.get("qty",0))<=0: continue
		if not third and not (id.begins_with("find_") or id.begins_with("ore_")): continue
		var data := ItemDB.get_item(id)
		if data.get("cat")!="loot" or (not third and int(data.get("rarity",0)) not in [1,2]): continue
		kinds[id] = true
		if kinds.size()==quota: break
	var current := freight_credit()
	var unit := THIRD_SEAL if third else (RECOVERY_PER_KIND if second else FREIGHT_PER_KIND)
	var earned := mini(cap-current,kinds.size()*unit)
	if earned<=0: return
	GameState.business.freight_day = day
	GameState.business.freight_credit = current+earned
	report.freight_earned = earned


static func tax(bill_day := 0, profit_delta := 0) -> int:
	if GameState.seen_ending: return 0
	var day := GameState.day if bill_day == 0 else bill_day
	var season := (day - 1) / 30 + 1
	var profit := maxi(0,int(GameState.business.get("profit",0)) + profit_delta)
	var scaled := mini(profit,5000)*15 + clampi(profit-5000,0,10000)*22 + maxi(0,profit-15000)*28
	if season>=4:
		# No freight after season three. Keep at least 60c per additional gold.
		return 1700 + (scaled + maxi(0,profit-4000)*12)/100
	var base := 1500 if season==1 else (3500 if season==2 else 6000)
	if season*30==next_tax_day(): base -= freight_credit()
	return base + scaled/100


static func auction_stores() -> Dictionary:
	var stores := {"backpack":GameState.backpack,"stash":GameState.stash,"rig":GameState.rig_inv,"safe":GameState.safe_box}
	for holder in GameState.stash.items:
		if StashCases.TYPES.has(holder.def_id):
			stores["case_%d" % holder.uid] = holder.case_inventory(false)
	return stores


static func lots() -> Array[ItemInstance]:
	var all: Array[ItemInstance] = []
	if FirstDay.special_auction():
		if FirstDay.secured(): all.append(GameState.safe_box.get_by_uid(FirstDay.core_uid()))
		return all
	for grid: GridInventory in auction_stores().values():
		for item: ItemInstance in grid.items:
			if not FirstDay.reserved(item) and is_auctionable(item): all.append(item)
	# A full warehouse routes the restored piece to the parcel shelf. Only
	# items explicitly earmarked there may be consigned without collecting.
	for item in GameState.home_parcels:
		if item.for_auction and not FirstDay.reserved(item) and is_auctionable(item): all.append(item)
	all.sort_custom(func(a,b):
		if a.for_auction!=b.for_auction: return a.for_auction
		return valuation(a)>valuation(b))
	return all


static func is_auctionable(item: ItemInstance) -> bool:
	return item.searched and not item.issued and ItemDB.get_item(item.def_id).cat in AUCTION_CATS and valuation(item,true) > AUCTION_VALUE_FLOOR


static func empty_lot_reason() -> String:
	var low:=false
	for grid: GridInventory in auction_stores().values():
		for item: ItemInstance in grid.items:
			if item.issued or ItemDB.get_item(item.def_id).cat not in AUCTION_CATS: continue
			if not item.searched: return "先鉴定库存藏品"
			if valuation(item,true)<=AUCTION_VALUE_FLOOR: low=true
	return AUCTION_VALUE_NOTICE if low else "暂无可上拍类别"


static func next_auction_day() -> int:
	if FirstDay.special_auction(): return GameState.day
	var day := GameState.day
	var offset := posmod(-day,3)
	if offset == 0 and session_closed(auction()): return day+3
	return day+offset


static func valuation(item: ItemInstance, single := false) -> int:
	var condition := 1.0
	if item.get_max_durability() > 0:
		condition = 0.35 + 0.65 * clampf(item.durability / item.get_max_durability(),0,1)
	return maxi(1,roundi(item.unit_value()*(1 if single else item.count)*condition))


static func auction() -> Dictionary:
	if FirstDay.special_auction(): return GameState.business.get("first_auction",{})
	var a: Dictionary = GameState.business.get("auction",{})
	if int(a.get("day",0)) != GameState.day: return {}
	if not a.has("patrons"):
		a.patrons = Patrons.bidders(GameState.day,int(a.number))
		var winner := last_real_bid(a)
		if not winner.is_empty() and str(a.result).begins_with("成交 · "):
			var receipt_text := str(a.result)
			var seat := int(winner.buyer)
			a.result = receipt_text.replace("成交 · "+BUYERS[seat], "成交 · %02d号" % Patrons.paddle(seat))
	return a


static func fee(base: int, grade: int) -> int:
	var percent: int = [10,10,10,14,17,20][clampi(grade,1,6)-1]
	return maxi(1,(base * maxi(1,percent-GameState.Journal.perk("auction")) + 99) / 100)


static func opening_cost() -> int:
	if int(auction().get("number",0)) > 0: return 0
	if FirstDay.special_auction(): return 2
	var spectators := 4 + posmod(GameState.day*7,5)
	var receipts := roundi(spectators * 3 * [1.0,1.20,1.45][level("cellar")])
	return maxi(0,20-receipts)


static func min_opening(base: int) -> int:
	return maxi(1, roundi(base * 0.60))


# Each clock notice has two matching parts and a physical, illustrated output.
# Cabinet stock, street sellers and the floor consult the same schedule.
const EXHIBITS := [
	{"title":"镜工专场","source":"strongbox","where":"密藏铁匣","part":"find_optics_cap","mate":"find_iris_diaphragm","output":"find_lens_grinding_jig","price":60,"seats":[0,4]},
	{"title":"机巧专场","source":"tools","where":"工具匣","part":"find_spur_gear","mate":"find_worm_pair","output":"find_escapement_model","price":85,"seats":[1,4]},
	{"title":"圣堂专场","source":"chapel","where":"礼拜堂","part":"find_choir_rosette","mate":"find_choir_fork","output":"find_choir_lark","price":80,"seats":[0,2]},
]


static func exhibit(day: int) -> Dictionary:
	return EXHIBITS[(day/3)%EXHIBITS.size()]


static func commission_day() -> int:
	var event_day := next_auction_day()
	# After delivery, the next commission opens with the next catalogue.
	return event_day if level("clock")>0 and FirstDay.stage() in ["","done"] and event_day>=3 else 0


static func keep_component(id: String) -> bool:
	var event_day := commission_day()
	if event_day==0 or int(GameState.business.get("restored",0))==event_day: return false
	var job := exhibit(event_day)
	return id==job.part or id==job.mate


static func _material(id: String) -> Dictionary:
	for grid: GridInventory in [GameState.stash,GameState.backpack]:
		for item: ItemInstance in grid.items:
			if item.def_id==id and item.searched and not item.issued and not item.for_auction and not item.insured and item.count>0:
				return {"grid":grid,"item":item}
	return {}


static func has_material(id: String) -> bool:
	return not _material(id).is_empty()


# Keep the counter shortcut consistent with the workshop's actual inventory.
static func can_restore_delivery(v: Dictionary) -> bool:
	if not v.get("accepted",false) or v.get("first",false) or int(v.get("who",-1))==5: return false
	var id := str(v.get("id",""))
	if not keep_component(id): return false
	var job := exhibit(commission_day())
	return has_material(job.part) and has_material(job.mate)


static func restore_curio(event_day: int) -> String:
	if event_day<=0 or event_day!=commission_day() or int(GameState.business.get("restored",0))>=event_day:
		return "本场修复已结束"
	var job := exhibit(event_day)
	var parts := [_material(job.part),_material(job.mate)]
	if parts[0].is_empty() or parts[1].is_empty(): return "请把两种材料放入仓库或背包。未鉴定、已投保、配发或待拍的物品不能用。"
	if GameState.gold<int(job.price): return "钱币不足"
	var before := GameState.to_save_dict()
	var result := ItemInstance.create(job.output)
	result.finish = ItemInstance.Finish.roll(GameState.patron_seed,event_day,job.output)
	result.cost_basis = int(job.price)
	result.for_auction = true
	for slot: Dictionary in parts:
		var item: ItemInstance = slot.item
		result.cost_basis += item.cost_for(1)
		item.take_units(1)
		if item.count==0: slot.grid.remove_by_uid(item.uid)
		else: slot.grid.changed.emit()
	GameState.gold -= int(job.price)
	# Capitalize parts and labour exactly once, at sale.
	ledger(-int(job.price),"藏品修复",false)
	GameState.business.restored = event_day
	# Keep the work order readable even after the object leaves the estate.
	GameState.business.clock_receipt = {"uid":result.uid,"id":result.def_id,"day":event_day,"finish":result.finish.duplicate(),
		"direct":direct_offer(result),"basis":result.trade_basis()}
	GameState.Journal.earn("restore")
	GameState.discover_item(result.def_id)
	GameState.store_at_home(result)
	return receipt(before,"")


static func mine_lead(source: String, depth: int) -> String:
	var day := commission_day()
	if day<=GameState.day or int(GameState.business.get("restored",0))>=day: return ""
	var job := exhibit(day)
	if job.source!=source or depth not in ItemDB.get_item(job.part).museum_depths: return ""
	if has_material(job.part): return ""
	return job.part


static func _related_parcel(number: int, who: int) -> String:
	if who==5 or number<2 or number>9: return ""
	var day := commission_day()
	if day==0 or int(GameState.business.get("restored",0))>=day: return ""
	# Only one matching seller per queue. If the appointment falls on a
	# buyer-only seat, the next visitor is guaranteed to be a seller.
	var arrival := _visit_draw("appointment",day).randi_range(2,8)
	if number!=arrival:
		if number!=arrival+1 or int(GameState.business.get("visitor",{}).get("who",-1))!=5: return ""
	var job := exhibit(day)
	if not has_material(job.part) or has_material(job.mate): return ""
	return job.mate


static func delivery(v: Dictionary) -> Array[ItemInstance]:
	var items: Array[ItemInstance] = []
	if not v.get("accepted",false) or int(v.get("who",-1))==5 or v.get("first",false): return items
	for grid: GridInventory in auction_stores().values():
		for item: ItemInstance in grid.items:
			if item.def_id==v.id and item.uid in v.get("delivered",[]) and is_auctionable(item):
				items.append(item)
	for item in GameState.home_parcels:
		if item.def_id==v.id and item.uid in v.get("delivered",[]) and is_auctionable(item):
			items.append(item)
	return items


static func toggle_lot(item: ItemInstance) -> String:
	if item==null or FirstDay.special_auction() or not item in lots(): return "这件拍品已移出库存，请重新选择"
	var before := GameState.to_save_dict()
	item.for_auction = not item.for_auction
	return receipt(before,"")


static func earmark(v: Dictionary) -> String:
	var items := delivery(v)
	if items.is_empty(): return "这件来货已收起"
	var before := GameState.to_save_dict()
	var mark := not items[0].for_auction
	for item in items: item.for_auction=mark
	return receipt(before,"")


static func direct_offer(item: ItemInstance) -> int:
	var best := 0
	for shop in ["smith","alchemy","furniture"]:
		best = maxi(best,GameState.merchant_buyback_price(item.def_id,shop,item)*item.count)
	return best


# The guide uses public prices, never the hidden room budgets. With a 20%
# merchant premium, leave about one or two bids for the room to beat it.
static func suggested_opening(item: ItemInstance) -> int:
	if FirstDay.special_auction(): return FirstDay.OPENING
	var base := valuation(item)
	var target := roundi(direct_offer(item)*.92)
	return clampi(target,base,roundi(base*1.12))


static func is_featured(def_id: String) -> bool:
	if GameState.day%3==0 and exhibit(GameState.day).output==def_id: return true
	var data := ItemDB.get_item(def_id)
	var today_pref: String = PREFERENCES[(GameState.day / 3) % PREFERENCES.size()]
	return today_pref in [data.get("buyback_tag", ""), data.get("museum_source", "")]


static func is_overdue() -> bool:
	return not GameState.seen_ending and int(GameState.business.get("arrears", 0)) > 0 and int(GameState.business.get("deadline", 0)) > 0 and GameState.day > int(GameState.business.get("deadline", 0))


static func is_foreclosed() -> bool:
	return is_overdue() and bool(GameState.business.get("foreclosure_armed", false))


static func on_new_day() -> void:
	if GameState.day%3==0: GameState.business.erase("recent_sales")
	if not is_overdue() or is_foreclosed(): return
	if int(GameState.business.get("penalty_day", 0)) == GameState.day: return
	var paid_pen := int(GameState.business.get("penalty_total", 0))
	if paid_pen >= 1500: return
	var debt := int(GameState.business.get("arrears", 0))
	var extra := mini(1500 - paid_pen, clampi(ceili(debt * 0.05), 10, 250))
	GameState.business.arrears = debt + extra
	GameState.business.penalty_total = paid_pen + extra
	GameState.business.penalty_day = GameState.day


# The six paddle holders arrive once per session. Prices and purse balances
# are separate. A customer never spends anything on a withdrawn bid.
static func _purses() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/purses/%d" % [GameState.patron_seed,GameState.day]).hash()
	var result := []
	var growth := minf(1.0,.52+.025*GameState.day) * (1.0+.25*level("gate"))
	for base in [5300,4200,1200,3900,950,3500]:
		result.append(roundi(float(base)*growth*rng.randf_range(.88,1.12)))
	return result


static func _bid_cap(a: Dictionary, seat: int) -> int:
	if a.has("entry") and int(a.opening)>int(a.entry[seat]): return 0
	var cap := int(a.caps[seat])
	return mini(cap,int(a.wallets[seat])) if a.has("wallets") else cap


# One ordinary brokerage rate per session for resold counter stock. This is
# determined by the physical basis, never by the editable earmark flag.
static func is_resale(id: String, basis: int) -> bool:
	if basis<=0: return false
	for source in 5:
		if id in VISITOR_POOLS[source]: return true
	return false


static func commission_percent(item: ItemInstance) -> int:
	if FirstDay.special_auction() or not is_resale(item.def_id,item.trade_basis()): return 5
	var last := auction()
	var previous: Array = last.get("history",[]).duplicate()
	previous.append(last)
	for lot: Dictionary in previous:
		var row: Dictionary = lot.get("settlement",{})
		if row.get("sold",false) and is_resale(row.id,int(row.get("basis",0))): return 15
	return 5


static func commission_due(a: Dictionary, price: int) -> int:
	# An old save can already have a standing offer at the previous rate.
	return (price*int(a.get("commission_pct",5))+99)/100


static func start_lot(item: ItemInstance, opening: int) -> String:
	var last := auction()
	if is_overdue(): return "税账逾期未清 · 教会暂禁入席拍卖，请先到二楼账房补缴"
	var special := FirstDay.special_auction()
	if not special and FirstDay.reserved(item): return "这件拍品留给首拍专场"
	if special and (FirstDay.stage() != "auction" or not FirstDay.reserved(item) or not FirstDay.secured() or opening != FirstDay.OPENING):
		return "首拍请用建议价拍卖随身安全箱里的封渊晶核"
	if not special and GameState.day % 3 != 0: return "下次拍卖在第 %d 天" % next_auction_day()
	if last.get("active",false): return "请先结算当前拍品"
	if session_closed(last): return "本场已结束，请查看收盘报告"
	if item == null or opening < 1 or opening > 99999999: return "请选择有效拍品与价格"
	if not is_auctionable(item): return "只收已鉴定拍品，" + AUCTION_VALUE_NOTICE
	var stores := auction_stores()
	var source := ""
	for key: String in stores:
		if item in stores[key].items:
			source = key
			break
	if source.is_empty() and item.for_auction and item in GameState.home_parcels: source="parcel"
	if source.is_empty(): return "这件拍品已移出库存，请重新选择"
	var base := valuation(item)
	var floor_price := min_opening(base)
	if opening < floor_price: return "起拍价不得低于基础估值六成（%s）" % GameState.format_money(floor_price)
	var charge := opening_cost()
	var debt := int(GameState.business.get("fees",0)) if last.is_empty() else 0
	if GameState.gold < charge + debt: return "开场费 %s，旧欠 %s，还差 %s" % [GameState.format_money(charge),GameState.format_money(debt),GameState.format_money(charge+debt-GameState.gold)]
	var before := GameState.to_save_dict()
	var grid: GridInventory = stores.get(source)
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.day * 811 + item.uid
	var data := ItemDB.get_item(item.def_id)
	var grade_bonus := 0.06 * maxi(0, item.display_grade() - 3)
	var caps := []
	var wallets: Array = last.wallets.duplicate() if last.has("wallets") else _purses()
	for preference in PREFERENCES:
		var favored: bool = preference in [data.get("buyback_tag",""),data.get("museum_source","")]
		var featured: bool = favored and preference==PREFERENCES[(GameState.day/3)%PREFERENCES.size()]
		var multiplier := rng.randf_range(0.85,1.68) + grade_bonus + 0.04 * level("gate") + (0.28 if favored else 0.0) + (0.35 if featured else 0.0)
		caps.append(0 if rng.randf()<0.18 else mini(int(wallets[caps.size()]),roundi(base*multiplier)))
	var history: Array = last.get("history",[]).duplicate(true)
	if not last.is_empty():
		var previous := {"id":last.item.def_id,"bids":last.bids,"patrons":last.patrons,"result":last.result}
		if last.has("base"): previous.base = int(last.base)
		if last.has("settlement"): previous.settlement = last.settlement
		history.append(previous)
	var session := {"day":GameState.day,"number":int(last.get("number",0))+1,"item":item.to_dict(),
		"source":source,"opening":opening,"base":base,"opening_charge":charge,"opening_debt":debt,
		"patrons":last.patrons.duplicate(true) if last.has("patrons") else Patrons.bidders(GameState.day,1),
		"fee":fee(base,item.display_grade()),"caps":caps,"bids":[],"shills":0,"shill_failed":false,"active":true,"result":"","history":history}
	if special:
		session.caps = FirstDay.BUDGETS.duplicate()
		session.patrons[0].trade = "古董贩"
		session.patrons[1].trade = "藏家"
		session.first = true
		session.competition = true
		GameState.business.first_auction = session
	else:
		session.wallets = wallets
		session.commission_pct = commission_percent(item)
		# Only new consignments use the live floor. Resuming an older lot
		# must never insert new offers before its pending hammer.
		session.live_floor = true
		session.trophy = item.display_grade()==6
		session.rounds = 4 if item.display_grade()==6 else rng.randi_range(2,4)
		# Heavily discounted openings tend to attract quick dealers. Do
		# not give every low reserve all four natural raises for free.
		if item.display_grade()<=4 and opening*100<base*85:
			session.rounds = mini(3,int(session.rounds))
		session.tastes = []
		var show := exhibit(GameState.day)
		if show.output==item.def_id:
			session.specialists = show.seats.duplicate()
			for seat: int in show.seats:
				session.tastes.append(seat)
				# Two collectors attend the announced sale. They cannot exceed
				# the cash still in their purses after any earlier wins.
				var reserve := roundi(base*rng.randf_range(1.35,1.70))
				session.caps[seat] = mini(int(wallets[seat]),maxi(reserve,int(caps[seat])))
			session.rounds = 4
			# A matched collector will enter at the guide price, but the room
			# does not promise four bids. Set the appetite once per catalogue.
			if not item.finish.is_empty():
				var interest:=("%d/%d/clock-floor"%[GameState.patron_seed,GameState.day]).hash()%100
				session.rounds=2 if interest<22 else (3 if interest<48 else 4)
		for seat in PREFERENCES.size():
			if seat not in session.tastes and PREFERENCES[seat] in [data.get("buyback_tag",""),data.get("museum_source","")]:
				session.tastes.append(seat)
		# Buyers have already filled some of today's orders. Unsold lots
		# consume no demand. Specialists keep bidding for matching pieces.
		session.placed = 0
		for prior: Dictionary in history:
			if prior.get("settlement",{}).get("sold",false): session.placed += 1
		# The willingness to enter at a high reserve is distinct from the
		# amount a collector may spend once the bidding has started.
		session.entry = []
		for seat in PREFERENCES.size():
			var keen: bool = seat in session.tastes
			var appetite := rng.randf_range(.90,1.40)+(.11 if keen else 0.0)+grade_bonus*.4
			if int(session.placed)>0 and not keen:
				appetite -= minf(.42,.115*int(session.placed))
			if seat in session.get("specialists",[]): appetite = maxf(1.23 if item.finish.is_empty() else 1.12,appetite)
			session.entry.append(roundi(base*appetite))
		session.direct = direct_offer(item)
		GameState.business.auction = session
	if source=="parcel":
		GameState.home_parcels.erase(item)
	else:
		grid.reserved_return = Rect2i(Vector2i(item.gx,item.gy),item.get_size())
		grid.remove_by_uid(item.uid)
	GameState.gold -= charge + debt
	GameState.business.fees = int(GameState.business.get("fees",0))-debt
	if int(last.get("number",0))==0:
		ledger(20-charge,"门票")
		ledger(-20,"开场")
	return receipt(before,"")


static func last_real_bid(a: Dictionary) -> Dictionary:
	var bids: Array = a.get("bids", [])
	for i in range(bids.size() - 1, -1, -1):
		var entry: Dictionary = bids[i]
		if int(entry.get("buyer", -1)) >= 0:
			return entry
	return {}


# Keep this projection pure. Presentation polls it repeatedly before the
# transaction is committed, including across save/load and focus loss.
static func _floor_bid(a: Dictionary) -> Dictionary:
	var n: int = a.bids.size()
	if n>=int(a.rounds) or int(a.shills)>0: return {}
	var last := last_real_bid(a)
	var lead := int(last.get("buyer",-1))
	var price := int(last.get("amount",a.opening))
	var best := -1.0
	var bid := {}
	for seat in BUYERS.size():
		if seat==lead: continue
		var ceiling := _bid_cap(a,seat)
		var keen: bool = seat in a.tastes
		# The noble starts high, the collector waits, the dealer stops early.
		var step := float([.105,.085,.075,.09,.065,.055][seat])
		var invited: bool = seat in a.get("specialists",[])
		if invited and not (int(a.rounds)==2 and a.item.has("finish")): step += .075
		elif a.get("trophy",false): step += .035
		var target := price if n==0 else price+maxi(1,ceili(int(a.base)*(step+(.025 if keen else 0.0))))
		if ceiling<target: continue
		var rng := RandomNumberGenerator.new()
		rng.seed = ("%s/%s/%d/%d" % [int(a.item.uid),int(a.day),n,seat]).hash()
		var interest := float(ceiling-target)/maxi(1,int(a.base))
		var score := rng.randf_range(.0,.55)+minf(.7,interest)*.7+(.32 if keen else 0.0)
		if invited: score += .40
		if seat==1: score += .22 if n>0 else -.15
		if seat==5 and n==0: score += .15
		if score>best:
			best = score
			bid = {"buyer":seat,"amount":target}
	return bid


static func next_bid(a: Dictionary) -> Dictionary:
	# New tutorial lots have two genuine collectors. Never replay this on old saves.
	if not a.get("active",false): return {}
	if a.get("live_floor",false): return _floor_bid(a)
	if a.get("competition",false) and int(a.shills)==0:
		var n: int = a.bids.size()
		if n < FirstDay.COMPETITION.size():
			var amount: int = FirstDay.COMPETITION[n]
			if int(a.caps[n%2])>=amount: return {"buyer":n%2,"amount":amount}
	if not last_real_bid(a).is_empty(): return {}
	for buyer in a.caps.size():
		if _bid_cap(a,buyer) >= int(a.opening):
			return {"buyer":buyer,"amount":int(a.opening)}
	return {}


static func raises_left(a: Dictionary) -> int:
	if a.get("last_call_declined",false): return 0
	return maxi(0,MAX_RAISES - int(a.get("shills",0)))


## A round ends at a real offer. The seller chooses whether to risk it.
static func room_interest(a: Dictionary) -> String:
	var bid := last_real_bid(a)
	if bid.is_empty(): return "新一轮开价"
	var bidders := 0
	var hesitant := 0
	for seat in a.caps.size():
		if _bid_cap(a,seat) < int(bid.amount): continue
		bidders += 1
		if _bid_cap(a,seat) < int(bid.amount) * 1.15: hesitant += 1
	if bidders <= 1 or hesitant == bidders: return "买家开始收牌"
	if bidders >= 3 and hesitant * 2 < bidders: return "多席争抢"
	return "仍有人观望"


static func shill_target(a: Dictionary, rate: float) -> int:
	var latest := last_real_bid(a)
	if latest.is_empty(): return 0
	var high := int(latest.amount)
	return high + maxi(1, ceili(high * rate))


static func can_invite(a: Dictionary) -> bool:
	return not a.get("live_floor",false) or not a.get("invited",false)


static func shill_bid(rate: float) -> Dictionary:
	var a := auction()
	if rate not in [0.10,0.25]: return {"ok":false,"msg":"无效的追价档位"}
	if not a.get("active", false): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"本件已结算"}
	if not next_bid(a).is_empty(): return {"ok":false,"msg":"请先等买家出价"}
	var latest := last_real_bid(a)
	if latest.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"尚无真实买家出价"}
	if raises_left(a) <= 0: return {"ok":false,"msg":"已到最后一轮"}
	if rate==.10 and not can_invite(a): return {"ok":false,"msg":"每件拍品只能试探一次"}
	var target := shill_target(a, rate)
	var lead := int(latest.buyer)
	var responder := -1
	var best_cap := -1
	for i in range(BUYERS.size()):
		if i == lead: continue
		var cap := _bid_cap(a,i)
		if cap >= target and (best_cap < 0 or cap < best_cap):
			best_cap = cap
			responder = i
	if responder < 0 and not a.get("live_floor",false) and _bid_cap(a,lead) >= target:
		responder = lead
	var before := GameState.to_save_dict()
	if rate==.10 and a.get("live_floor",false): a.invited=true
	a.bids.append({"buyer":-1,"shill":true,"amount":target,"call":true})
	a.shills = int(a.get("shills", 0)) + 1
	if responder >= 0:
		a.bids.append({"buyer":responder,"amount":target,"after_shill":true})
		var err := receipt(before, "")
		if not err.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":target,"msg":err}
		return {"ok":true,"accepted":true,"buyer":responder,"amount":target,"msg":""}
	# Only an unanswered invitation can lose a bid. Keep the decision stable on reload.
	var draw := ("%d/%d/%d/%d/invite" % [GameState.patron_seed,int(a.day),int(a.item.uid),lead]).hash()%100
	if a.get("first",false) or (a.get("live_floor",false) and rate==.10 and draw>=12):
		# A declined invitation closes bidding without cancelling the standing offer.
		a.last_call_declined = true
		var err := receipt(before, "")
		if not err.is_empty(): return {"ok":false,"msg":err}
		return {"ok":true,"accepted":false,"protected":true,"amount":target}
	a.shill_failed = true
	a.active = false
	var item := ItemInstance.from_dict(a.item)
	var grid: GridInventory = auction_stores().get(a.source)
	_return_unsold(a,item,grid)
	var save_err := receipt(before, "")
	if not save_err.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":target,"msg":save_err}
	return {"ok":true,"accepted":false,"buyer":-1,"amount":target,"msg":""}


static func record_bid() -> String:
	var a := auction()
	if not a.get("active",false): return "本件已结算"
	var next := next_bid(a)
	if next.is_empty(): return "无人跟价"
	var before := GameState.to_save_dict()
	a.bids.append(next)
	return receipt(before,"")


static func settle_lot(finish_bidding := false, persist := true) -> String:
	var a := auction()
	if a.get("first",false) and (not persist or last_real_bid(a).is_empty()): return "首拍请在买家出价后亲自落槌"
	if not a.get("active",false): return ""
	var next := next_bid(a)
	if a.get("competition",false) and not next.is_empty(): return "请先等买家出价"
	if not finish_bidding and not next.is_empty(): return "请先等买家出价"
	var before := GameState.to_save_dict() if persist else {}
	# Leaving for a raid can settle a pending opening, never silently raise an accepted offer.
	if last_real_bid(a).is_empty() and not next.is_empty(): a.bids.append(next)
	a.active = false
	var item := ItemInstance.from_dict(a.item)
	var grid: GridInventory = auction_stores().get(a.source)
	var winning := last_real_bid(a)
	if winning.is_empty() or bool(a.get("shill_failed", false)):
		_return_unsold(a,item,grid)
	else:
		if grid != null: grid.reserved_return = Rect2i()
		var price := int(winning.amount)
		if a.has("wallets"):
			var seat := int(winning.buyer)
			a.wallets[seat] = int(a.wallets[seat])-price
		var commission := commission_due(a,price)
		var net := price-commission
		var repay := mini(net,int(GameState.business.get("fees",0)))
		GameState.business.fees = int(GameState.business.get("fees",0))-repay
		GameState.record_sale_step(GameState.guide_state)
		GameState.gold += net-repay
		post_sale(GameState.business,"拍卖净收",net,item.trade_basis())
		_record_lot(a,item,price,commission,net-repay)
		if not a.get("first",false):
			GameState.Journal.earn("auction")
			GameState.Journal.earn("bid",a.bids.filter(func(b): return int(b.buyer)>=0 and not b.get("shill",false)).size())
			if price>int(a.opening): GameState.Journal.earn("win")
			if int(a.get("shills",0))==0: GameState.Journal.earn("clean")
			if item.display_grade()>=5: GameState.Journal.earn("gold")
		if a.get("first",false): FirstDay.advance("receipt")
		a.result = "成交 · %02d号" % Patrons.paddle(int(winning.buyer)) + "\n实收 " + GameState.format_money(net-repay)
		if repay>0: a.result += " · 已抵欠 " + GameState.format_money(repay)
		if item.trade_basis()>0: a.result += "　盈亏 " + GameState.format_money(net-item.trade_basis()-int(a.get("opening_charge",0)))
	return receipt(before,"") if persist else ""


# Freeze the receipt in the same save as the actual transfer and fees.
static func _record_lot(a: Dictionary, item: ItemInstance, price: int, charge: int, cash: int) -> void:
	a.settlement = {"finish":item.finish.duplicate(),"id":item.def_id,"qty":item.count,"sold":price>0,"shill_failed":a.get("shill_failed",false),
		"price":price,"fee":charge,"basis":item.trade_basis() if price>0 else 0,"cash":cash,
		"opening":int(a.get("opening_charge",-1 if int(a.number)==1 else 0)),
		"old_debt":int(a.get("opening_debt",-1 if int(a.number)==1 else 0))}


static func _return_unsold(a: Dictionary, item: ItemInstance, grid: GridInventory) -> void:
	if grid != null: grid.reserved_return = Rect2i()
	var mailed := grid == null or not grid.place_instance(item,item.gx,item.gy,item.rotated)
	if mailed: GameState.home_parcels.append(item)
	var charge := int(a.fee)
	var paid := mini(GameState.gold,charge)
	GameState.gold -= paid
	GameState.business.fees = int(GameState.business.get("fees",0))+charge-paid
	ledger(-charge,"流拍费")
	_record_lot(a,item,0,charge,-paid)
	var outcome := "追价流拍" if a.get("shill_failed",false) else "流拍"
	var returned := "转至待领包裹" if mailed else "已退回原位"
	a.result = outcome + " · " + returned + "\n流拍费实扣 " + GameState.format_money(paid)
	if charge > paid: a.result += " · 另欠 " + GameState.format_money(charge-paid)


static func session_closed(a: Dictionary) -> bool:
	return bool(a.get("closed",false)) or int(a.get("number",0))>=LOTS_PER_SESSION


static func close_session() -> String:
	var a := auction()
	if a.is_empty() or a.get("first",false) or a.get("active",false) or not a.has("settlement"):
		return "请先结算当前拍品"
	if session_closed(a): return ""
	var before := GameState.to_save_dict()
	a.closed = true
	return receipt(before,"")


static func auction_report() -> Dictionary:
	# The final lot may have been settled on departure. Keep its receipt available next visit.
	var a: Dictionary = GameState.business.get("auction",{})
	if not session_closed(a) or a.get("active",true): return {}
	var lots: Array = a.get("history",[]).duplicate()
	lots.append(a)
	var book := {"day":int(a.day),"rows":[],"sold":0,"gross":0,"commission":0,"unsold_fee":0,
		"basis":0,"opening":0,"cash":0,"profit":0,"estimate":0,"valued_lots":0,"complete":lots.size()==int(a.number)}
	for lot: Dictionary in lots:
		if lot.has("base"):
			book.estimate += int(lot.base)
			book.valued_lots += 1
		var row: Dictionary = lot.get("settlement",{})
		if row.is_empty():
			# Old histories contain outcomes and bids but omit costs and cash movements.
			var sold := str(lot.get("result","")).begins_with("成交")
			var price := int(last_real_bid(lot).get("amount",0)) if sold else 0
			row = {"id":lot.get("id",lot.get("item",{}).get("def_id","")),"qty":int(lot.get("item",{}).get("count",1)),
				"sold":sold,"price":price,"fee":commission_due(lot,price) if sold else int(lot.get("fee",-1)),
				"shill_failed":str(lot.get("result","")).left(4) in ["抬价流拍","追价流拍"]}
			book.complete = false
		if row.has("finish"):
			row=row.duplicate()
			row.finish=ItemInstance.Finish.read(row.id,row.finish)
		book.rows.append(row)
		if row.sold:
			book.sold += 1
			book.gross += int(row.price)
			book.commission += int(row.fee)
		else: book.unsold_fee += maxi(0,int(row.fee))
		if int(row.get("opening",-1))<0:
			book.complete = false
			continue
		book.opening += int(row.opening)
		book.cash += int(row.cash)-int(row.opening)-int(row.old_debt)
		book.basis += int(row.basis)
	book.profit = int(book.gross)-int(book.commission)-int(book.unsold_fee)-int(book.basis)-int(book.opening)
	if not book.complete: book.verdict = "旧账存卷"
	elif book.sold==0: book.verdict = "有价无市"
	elif book.profit<0: book.verdict = "折本收场"
	elif book.profit==0: book.verdict = "收支相抵"
	elif book.sold==lots.size() and lots.size()>=3: book.verdict = "满堂喝彩"
	elif book.sold>=3: book.verdict = "落槌有方"
	else: book.verdict = "惜售得利"
	return book


static func _visitor_who_for_day(d: int) -> int:
	if d <= 7:
		return (d - 2) % VISITORS.size()
	# Replay the same date seeds iteratively so old schedules survive long-running saves.
	var previous := VISITORS.size() - 1
	var rng := RandomNumberGenerator.new()
	for date in range(8,d+1):
		rng.seed = date * 1993 + 37
		var pick := rng.randi_range(0,VISITORS.size()-2)
		previous = pick + int(pick >= previous)
	return previous


static func _counter_collectible(id: String) -> bool:
	return (id.begins_with("find_") or id=="relic_chalice") and ItemDB.get_item(id).get("cat")=="loot"

static func _ask_price(worth: int, rng: RandomNumberGenerator) -> int:
	# Distressed sales can still contain expensive pieces. Most bargains are
	# proportional, with overlapping asks for common and uncommon specimens.
	var roll := rng.randf()
	if roll < 0.012: return rng.randi_range(8,39)
	if roll < 0.22: return maxi(3,roundi(worth*rng.randf_range(0.48,0.94)))
	if roll < 0.59: return maxi(4,roundi(worth*rng.randf_range(1.02,1.65)))
	if roll < 0.76: return rng.randi_range(12,45) if worth<50 else maxi(12,roundi(worth*rng.randf_range(0.65,1.35)))
	if roll < 0.92: return maxi(5,roundi(worth*rng.randf_range(1.7,4.0)))
	return rng.randi_range(140,950)


# Nearby traders share a three-day demand cycle for repeat deliveries.
static func record_supply(book: Dictionary, id: String, count: int) -> void:
	if count < 1 or not id.begins_with("find_"): return
	var recent: Dictionary = book.get_or_add("recent_sales",{})
	recent[id] = int(recent.get(id,0)) + count


static func cash_rate(id: String, merchant: String, physical: ItemInstance = null,
		prior_units := 0, prior_payment := 0) -> float:
	if not id.begins_with("find_"): return 1.0
	var rate := 1.0
	# A sealed parcel is priced as a resale. Recovered antiques (including
	# dispatches from camp) keep the workshop premium on their first sale.
	if ItemDB.get_item_rarity(id)==5 and (physical==null or physical.cost_basis>0):
		var rank := mini(3,GameState.get_merchant_level(merchant,prior_payment))
		rate = 0.25+0.25*rank
		# A specialist recognizes these five documented consignments. The tutorial
		# egg and other golds keep their original reputation curve.
		for origin in 5:
			if id==VISITOR_POOLS[origin].back():
				rate = 0.70+0.10*rank
				break
		if id in SIGNED: rate = .95+.025*(rank-1)
	var count := int(GameState.business.get("recent_sales",{}).get(id,0))+prior_units
	if count>0 and not is_featured(id): rate *= maxf(0.6,1.0-0.2*count)
	return rate


static func resale_value(id: String, quantity := 1) -> int:
	# Project selling the whole parcel at the best single counter. Separate
	# physical pieces change both local demand and standing on the second sale.
	var amount := 0
	var data := ItemDB.get_item(id)
	var stack := maxi(1,int(data.get("max_stack",1)))
	for merchant in ["smith","furniture","alchemy"]:
		var price := GameState.merchant_buyback_price(id,merchant)
		if price<=0: continue
		var proceeds := 0
		for sold in range(0,quantity,stack):
			if sold>0 and data.get("cat","")=="loot":
				price = GameState.loot_buyback_price(id,merchant,true,null,sold,proceeds)
			proceeds += mini(stack,quantity-sold)*price
		amount = maxi(amount,proceeds)
	return amount

static func visitor() -> Dictionary:
	if GameState.day < 2: return {}
	if FirstDay.special_guest():
		if not GameState.business.get("visitor",{}).get("first",false):
			GameState.business.visitor = FirstDay.first_seller()
		var first: Dictionary = GameState.business.visitor
		if not first.get("patron",{}).has("portrait"): first.patron = FirstDay.first_seller().patron
		if not first.has("limit"): first.limit = 0.78
		if not first.done: first.day = GameState.day
		return first
	var v: Dictionary = GameState.business.get("visitor",{})
	if int(v.get("day",0)) == GameState.day:
		if not v.get("done",false) and not v.has("opinion_seed"):
			var replace := not _counter_collectible(v.id)
			for entry: Dictionary in v.get("contents",[]):
				if not _counter_collectible(entry.id): replace = true
			if replace:
				var fresh := _make_visitor(int(v.get("number",1)),int(v.who))
				fresh.welcomed = v.get("welcomed",false)
				if v.get("patron",{}).has("portrait"): fresh.patron = v.patron
				return fresh
			v.opinion_seed = ("%d/%d/%d" % [GameState.patron_seed,GameState.day,int(v.get("number",1))]).hash()
		if not v.get("patron",{}).has("portrait"): v.patron = Patrons.seller(GameState.day,int(v.who),int(v.get("number",1)))
		return v
	return _make_visitor(1, _visitor_who_for_day(GameState.day))


static func gatehouse_closed(v: Dictionary) -> bool:
	return v.get("done",false) and (v.get("closed_early",false) or int(v.get("number",1)) >= VISITS_PER_DAY)


static func close_gatehouse() -> String:
	var v: Dictionary = GameState.business.get("visitor",{})
	if FirstDay.special_guest() or v.get("first",false) or int(v.get("day",0))!=GameState.day or not v.get("done",false) or gatehouse_book().is_empty():
		return "今日暂无下一位"
	if gatehouse_closed(v): return ""
	var before := GameState.to_save_dict()
	v.closed_early = true
	v.book_seen = false
	return receipt(before,"")


static func next_visitor() -> String:
	if FirstDay.special_guest(): return "请先收起首单藏品卡"
	var current := visitor()
	var number := int(current.get("number", 1))
	if not current.get("done", false) or gatehouse_closed(current): return "今日暂无下一位"
	var before := GameState.to_save_dict()
	var next := _make_visitor(number + 1, _next_visitor_who(number,int(current.who)))
	next.welcomed = true
	return receipt(before, "")


static func _next_visitor_who(number: int, who: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/queue/%d/%d" % [GameState.patron_seed, GameState.day, number]).hash()
	var pick := rng.randi_range(0, VISITORS.size() - 2)
	return pick + int(pick >= who)


# Identical visits survive reloads. Adjacent queue positions must never share
# a rarity or quantity band just because their string hashes are consecutive.
static func _visit_draw(channel: String, number: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = ("%d/%s/%d/%d" % [GameState.patron_seed,channel,GameState.day,number]).hash()
	return dice


static func possible_parcel(id: String, day: int) -> bool:
	var grade := ItemDB.get_item_rarity(id)
	if grade > 5 or (grade >= 4 and day < 4): return false
	for i in 5:
		if id in VISITOR_POOLS[i]: return true
	return false


# A busy desk draws rival dealers. The last three trading days include today.
# The chance of competition follows traffic, independent of the next item.
static func recent_buys() -> Array:
	var recent: Array = GameState.business.get("desk_sales",[])
	return recent.filter(func(sale): return int(sale.day) in range(GameState.day-2,GameState.day+1))


static func busy_desk() -> bool:
	var sales := recent_buys()
	if sales.size()<3: return false
	var spent := 0
	for sale: Dictionary in sales: spent+=int(sale.paid)
	return spent>=240


static func _make_visitor(number: int, who: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/goods/%d/%d" % [GameState.patron_seed, GameState.day, number]).hash()
	var patron := Patrons.seller(GameState.day,who,number)
	# Match occasional consignments to the portrait's trade. Keep the existing
	# queue and pricing draws stable when another item is added to the catalogue.
	var source := who
	if who!=5 and _visit_draw("origin",number).randi_range(0,2)==0: source = Patrons.origin(int(patron.portrait),who)
	var pool: Array = VISITOR_POOLS[source].filter(func(key):
		var tier := ItemDB.get_item_rarity(key)
		if tier>=5: return false
		return tier<4 or GameState.day>=4)
	var pick := pow(rng.randf(),1.12-0.12*level("gate"))
	var id := str(pool[mini(floori(pick*pool.size()),pool.size()-1)])
	if GameState.day>=13 and who!=5 and _visit_draw("gold",number).randi_range(0,999) < 12+level("gate")*6:
		var rare := str(VISITOR_POOLS[source].back())
		if ItemDB.get_item_rarity(rare)==5: id=rare
	var worth := maxi(1,int(ItemDB.get_item(id).sell_value))
	var price := _ask_price(worth,rng) if who!=5 else maxi(1,roundi(worth*rng.randf_range(0.85,1.8)))
	# Use independent draws for the parcel and its price band so neither
	# affects the queue, temperament, lens outcome or negotiation.
	var qty := 1
	var pairs := _visit_draw("pair",number)
	if who!=5 and GameState.day>=13 and pairs.randi_range(0,9999) < (3400 if ItemDB.get_item_rarity(id)==5 else 500):
		qty = 2
		price = maxi(2,roundi(worth*(0.78 + pairs.randf_range(0.0,1.29))))
	if who!=5 and GameState.day>=4 and price>=HIGH_ASK-120:
		var bundle := RandomNumberGenerator.new()
		bundle.seed = ("%d/estate-lot/%d/%d" % [GameState.patron_seed,GameState.day,number]).hash()
		var roll_stock := bundle.randi_range(0,99)
		if roll_stock<10+level("gate") and ItemDB.get_item_rarity(id)<5:
			# The seller sees a family keepsake. The actual trade and its telltale
			# marks come from the same catalogue as ordinary parcels.
			var heirloom: String = VISITOR_POOLS[source].back()
			if ItemDB.get_item_rarity(heirloom)==5:
				id = heirloom
				qty = 2 if roll_stock<6+level("gate") else 1
				if roll_stock in [0,1,8]:
					id = SIGNED[_visit_draw("seal",number).randi_range(0,SIGNED.size()-1)]
					qty = 1
		elif roll_stock<45 and ItemDB.get_item_rarity(id)<5:
			# Cheap matching pairs are common too. A pair is never proof of value.
			qty = 2
		# Keep even the most ambitious seller in the range of a genuine pair.
		if price>1150 or (price>=HIGH_ASK and bundle.randf()<0.36):
			price = bundle.randi_range(HIGH_ASK,1280)
		worth = int(ItemDB.get_item(id).sell_value)
	var related := _related_parcel(number,who)
	if not related.is_empty():
		id = related
		qty = 1
		worth = int(ItemDB.get_item(id).sell_value)
		price = roundi(worth*_visit_draw("workshop",number).randf_range(.58,1.53))
	var rival := false
	if who!=5 and related.is_empty() and busy_desk():
		var competition := _visit_draw("rivals",number)
		rival = competition.randf()<.78
		if rival:
			# A dealer values the whole lot, including the second piece of a
			# pair. Some take the seller's story at face value and overbid.
			var reference := price if competition.randf()<.22 else worth*qty
			var other_offer := ceili(reference*competition.randf_range(1.10,1.58))
			price = maxi(price,mini(1280,other_offer))
	var contents := []
	for piece in qty: contents.append({"id":id,"count":1,"worth":worth})
	var wear := _visit_draw("wear",number).randi_range(0,3)
	var v := {"day":GameState.day,"number":number,"who":who,"wear":wear,"patron":patron,"origin":source,
		"id":id,"qty":qty,"contents":contents,"offer":price,"initial_offer":price,"worth":worth*qty,
		"opinion_seed":rng.randi(),"limit":rng.randf_range(0.69,0.94),"patience":rng.randf_range(0.42,0.61),"walk_fraction":_visit_draw("bargain",number).randf_range(.66,.86),"concession":rng.randf_range(0.18,0.76),"haggled":false,"done":false,"accepted":false,"found":[],"result":""}
	if rival: v.rival=true
	if not related.is_empty(): v.commission=commission_day()
	GameState.business.visitor = v
	return v


# Value inventory entering and leaving at the counter's buyback quote. This way a
# purchase followed by a sale contributes its combined margin exactly once.
static func gatehouse_book() -> Dictionary:
	var book: Dictionary = GameState.business.get("gatehouse_book",{})
	return book if int(book.get("day",0)) == GameState.day else {}


static func _new_gate_book(v: Dictionary) -> Dictionary:
	var book := {"day":GameState.day,"first":int(v.get("number",1)),"bought":0,"sold":0,"passed":0,
		"spent":0,"received":0,"stock_in":0,"stock_out":0,"gain":0,"loss":0}
	GameState.business.gatehouse_book = book
	return book


static func _record_visit(v: Dictionary, goods_value: int) -> void:
	var book := gatehouse_book()
	if book.is_empty():
		book = _new_gate_book(v)
	if not v.accepted:
		book.passed += 1
		return
	var margin := goods_value-int(v.offer)
	if int(v.who)==5:
		margin = -margin
		book.sold += 1
		book.received += int(v.offer)
		book.stock_out += goods_value
	else:
		book.bought += 1
		book.spent += int(v.offer)
		book.stock_in += goods_value
	book.gain += maxi(0,margin)
	book.loss += maxi(0,-margin)


static func gatehouse_verdict(book: Dictionary) -> String:
	if book.is_empty(): return "旧账待考"
	var trades := int(book.bought)+int(book.sold)
	if trades==0: return "交了学费" if int(book.get("spent",0))>0 else "守住钱袋"
	var basis := int(book.spent)+int(book.stock_out)
	var net := int(book.received)+int(book.stock_in)-basis
	if net < 0: return "交了学费"
	if net == 0: return "不赔不赚"
	if net >= maxi(10,ceili(basis*0.5)): return "慧眼识珍"
	return "经营有方" if trades>=3 else "小赚一笔"


# A fact-backed concession never loses the guest. Pressing for a larger cut risks the sale.
static func evidence_rate(v: Dictionary) -> int:
	if v.get("first",false) or int(v.get("who",-1)) == 5: return 0
	var unique := {}
	for clue in v.get("found",[]):
		if int(clue) in [0,1,2]: unique[int(clue)] = true
	return [0,6,10,14][unique.size()] + (GameState.Journal.perk("gatehouse") if not unique.is_empty() else 0)


# Reactions depend on the person, never on the secret value. Ignore repeated
# visits, settled bargains and the protected first parcel.
static func _watch_lens(v: Dictionary) -> void:
	if v.get("first",false) or v.get("haggled",false) or not v.has("patience"): return
	if v.found.size()==2:
		if float(v.patience)>.55: v.reaction = "您这么上心，得再算算。"
		elif float(v.patience)<.47: v.reaction = "您看还要多久？我得走了。"
		else: v.reaction = "慢慢看，价不变。"
	if v.found.size()!=3 or v.has("old_offer"): return
	var price := int(v.offer)
	v.old_offer = price
	if float(v.patience)>.55:
		v.offer = price+maxi(1,ceili(price*.22))
		v.reaction = "涨点价，我才舍得卖。"
	elif float(v.patience)<.47:
		v.offer = maxi(1,price-maxi(1,roundi(price*.14)))
		v.reaction = "算了，再让您一点。"
	elif int(v.get("opinion_seed",0))%3==0:
		v.reaction = "别再摸了，收不收？"


static func inspect_mark(item_id: String, seed_value: int, mark: int, windows: Array[Vector2]=[]) -> String:
	var v := visitor()
	if v.is_empty() or v.done or int(v.who)==5 or v.id!=item_id or int(v.get("opinion_seed",0))!=seed_value:
		return "这件来货已收起"
	if mark in v.get("found",[]): return ""
	if v.get("haggled",false): return "价格已定，不能再查验或鉴定"
	if mark not in [0,1,2]: return "这件来货已收起"
	var before := GameState.to_save_dict()
	if not v.has("found"): v.found = []
	v.found.append(mark)
	if windows.size()==v.found.size():
		v.windows=[]
		for uv in windows: v.windows.append({"x":uv.x,"y":uv.y})
	GameState.Journal.earn("inspect")
	_watch_lens(v)
	return receipt(before,"")


# Fixed per parcel, in copper. The quote never depends on the item or seller.
const JUNIOR_APPRAISAL := 20  # 2 silver
const SENIOR_APPRAISAL := 100  # 1 gold


static func appraisal_fee(_ask: int, tier: int) -> int:
	return JUNIOR_APPRAISAL if tier==1 else SENIOR_APPRAISAL


# Honor the promised credit on pre-update receipts only.
static func appraisal_credit(v: Dictionary, price: int) -> int:
	if int(v.get("expert",0))!=2 or not v.get("creditable",false): return 0
	return mini(int(v.get("expert_fee",0))/2, maxi(0,price-1))


# The quote and appraisal are bound to this visit, including after reopening the desk.
static func appraise_parcel(tier: int) -> String:
	var v := visitor()
	if v.is_empty() or v.done or int(v.who)==5: return "当前没有待鉴定的来货"
	if v.get("haggled",false): return "价格已定，不能再查验或鉴定"
	if tier not in [1,2] or int(v.get("expert",0)) > 0: return "这件已经看过了"
	if tier==1 and v.get("found",[]).size()>=3: return "物痕已查完"
	var fee_paid := appraisal_fee(int(v.offer),tier)
	if GameState.gold < fee_paid: return "钱币不足"
	if v.get("first",false) and GameState.gold < fee_paid+int(v.offer): return "请先留足首单货款"
	var before := GameState.to_save_dict()
	v.expert = tier
	v.expert_fee = fee_paid
	if tier==2:
		v.appraised = resale_value(v.id,int(v.qty))
		v.appraisal_precision = GameState.Journal.perk("alchemy")
	GameState.gold -= fee_paid
	ledger(-fee_paid,"来货鉴定")
	var book := gatehouse_book()
	if book.is_empty():
		book = _new_gate_book(v)
	book.spent += fee_paid
	book.loss += fee_paid
	book.expert_fees = int(book.get("expert_fees",0))+fee_paid
	GameState.Journal.earn("check")
	return receipt(before,"")


# The counter and season replay use the same paid estimate. Keep the exact
# resale figure off the decision surface, including when an old save resumes.
static func appraisal_range(v: Dictionary) -> Vector2i:
	if int(v.get("expert",0))!=2: return Vector2i.ZERO
	var seed_value := absi(int(v.get("opinion_seed",0)))
	var worth := int(v.appraised) if v.has("appraised") else resale_value(v.id,int(v.qty))
	# Freeze the perk on the receipt, so saved opinions never change with rank.
	var precision := clampi(int(v.get("appraisal_precision",0)),0,3)*0.01
	return Vector2i(maxi(1,floori(worth*(0.62+0.03*(seed_value%9)+precision))),
			ceili(worth*(1.13+0.035*((seed_value/13)%9)-precision)))


# A revised offer can close the deal, but cannot compound the original discount.
# Older saves may already contain a concession without the original reserve.
static func _parcel_floor(v: Dictionary) -> int:
	var ask := int(v.offer)
	var base := maxi(ask,int(v.get("initial_offer",ask))) if v.haggled else ask
	return clampi(int(v.get("reserve_price",ceili(float(v.limit)*base))),1,ask)


static func parcel_bid(price: int) -> String:
	var v := visitor()
	if v.is_empty() or v.done or int(v.who)==5: return "没有待收的包裹"
	if price < 1 or price > int(v.offer) or price-appraisal_credit(v,price) > GameState.gold: return "请检查出价和余额"
	if price == int(v.offer): return visit_action("deal")
	var floor_price := _parcel_floor(v)
	if price >= floor_price: return visit_action("deal",price)
	if v.get("first",false): return "请重新出价"
	var before := GameState.to_save_dict()
	var final_attempt := bool(v.haggled)
	v.reserve_price = floor_price
	v.haggled = true
	var threshold := float(v.get("walk_fraction",v.get("patience",.50)))
	if v.has("walk_fraction"): threshold += (float(v.patience)-.515)*.42
	var walk_at := ceili(int(v.offer)*threshold) if v.has("patience") else ceili(floor_price*0.5)
	if final_attempt or price < walk_at:
		v.done = true
		v.result = "出价太低，客人收回了包裹"
		_record_visit(v,0)
	else:
		v.offer = mini(int(v.offer),floor_price+ceili((int(v.offer)-floor_price)*float(v.get("concession",0))))
	return receipt(before,"")


# Each buyer has three possible raises. An old save that already raised
# once must not receive the first (large) step again.
const RAISES := [20,5,3]


static func buyer_round(v: Dictionary) -> int:
	return clampi(int(v.get("buyer_round",1 if v.get("haggled",false) else 0)),0,RAISES.size())


# Resolve both the displayed source and the physical debit with the same rules.
# Prefer loose warehouse stock and leave the safe box until last.
static func request_supply(id: String) -> Dictionary:
	var stock := {"count_available":0,"held":0,"source":"","goods":null,"grid":null}
	var stores := StashCases.storage_grids(GameState.stash,false)
	stores.append_array([GameState.backpack,GameState.rig_inv,GameState.safe_box])
	for grid in stores:
		for it in grid.items:
			if not it.searched or it.def_id!=id: continue
			if it.for_auction or FirstDay.reserved(it):
				stock.held += it.count
				continue
			stock.count_available += it.count
			if stock.goods!=null: continue
			stock.goods = it
			stock.grid = grid
			stock.source = "仓库"
			if grid==GameState.backpack: stock.source = "背包"
			elif grid==GameState.rig_inv: stock.source = "背具"
			elif grid==GameState.safe_box: stock.source = "随身安全箱"
			elif grid!=GameState.stash: stock.source = "仓库箱"
	return stock


static func request_stock(id: String) -> int:
	return int(request_supply(id).count_available)


# The minimum hammer price that matches direct sale after rounding up commission.
static func parity_price(direct: int, rate: int, opening_charge: int) -> int:
	var retained := 100-rate
	return ((direct+opening_charge)*100+retained-1)/retained


# Read only the frozen receipt. Never sample the merchant again after a sale.
static func find_result(v: Dictionary) -> Dictionary:
	if not v.get("accepted",false) or int(v.get("who",-1))==5 or not v.has("resale_at_sale"): return {}
	var paid := int(v.offer)+int(v.get("expert_fee",0))
	var worth := int(v.resale_at_sale)
	var gain := worth-paid
	var saved := maxi(0,int(v.get("initial_offer",v.offer))-int(v.offer))
	var big := gain>=300 or (gain>=30 and worth>=paid*2)
	var stamp := ""
	if gain>0:
		if saved>=gain: stamp="压价翻盘"
		elif int(v.get("qty",1))>1: stamp="一匣双珍"
		elif big: stamp="慧眼捡漏"
		elif saved>0: stamp="议价有方"
		else: stamp="好眼力"
	return {"paid":paid,"worth":worth,"gain":gain,"saved":saved,"big":big,"stamp":stamp}


static func visit_action(action: String, negotiated := -1) -> String:
	var v := visitor()
	if v.is_empty() or v.done: return "今日已结束"
	var before := GameState.to_save_dict()
	var buying: bool = int(v.who) == 5
	if v.get("first",false):
		if action == "haggle": return "首单按原价成交"
		if action == "pass":
			v.welcomed = false
			return receipt(before,"")
		if action == "deal":
			if not GameState.stash.has_space_for(FirstDay.EGG,1): return "仓库需要相邻两格，请先整理仓库"
	var goods_value := 0
	match action:
		"evidence":
			var rate := evidence_rate(v)
			if v.haggled or rate <= 0: return "请先查验物痕，每位来客只能议价一次"
			v.reserve_price = _parcel_floor(v)
			v.haggled = true
			v.offer = maxi(1,roundi(int(v.offer)*(1-rate*0.01)))
		"haggle":
			var step := buyer_round(v) if buying else 0
			if step>=RAISES.size() or (not buying and v.haggled): return "已经议过价"
			if not buying: v.reserve_price = _parcel_floor(v)
			v.haggled = true
			if buying: v.buyer_round = step+1
			# Keep the first roll unchanged. Independent seeded follow-ups
			# become less likely and reloading cannot reroll a refusal.
			var agreed := float(v.limit) <= 0.8 + evidence_rate(v)*0.004
			if step>0:
				var patience := clampf(float(v.get("patience",.5)),0,1)
				agreed = _visit_draw("raise%d"%step,int(v.get("number",1))).randf()<patience*(1.0 if step==1 else .5)
			if agreed:
				v.offer = maxi(1,roundi(int(v.offer)*((1.0+RAISES[step]*.01) if buying else 0.8)))
			else:
				v.done = true
				v.result = "议价未成 · 客人离开"
		"pass":
			v.done = true
			v.result = "已送客"
		"deal":
			var price := int(v.offer)
			if negotiated >= 0:
				if buying or negotiated < _parcel_floor(v) or negotiated > price: return "请重新出价"
				price = negotiated
			if buying:
				var supply := request_supply(v.id)
				var goods: ItemInstance = supply.goods
				var grid: GridInventory = supply.grid
				if goods==null and supply.held>0: return "仅剩待拍藏品"
				if goods == null: return "缺少已鉴定的求购物品"
				goods_value = resale_value(goods.def_id)
				v.resale_at_sale = goods_value
				var cost := goods.cost_for(1)
				goods.take_units(1)
				if goods.count==0: grid.remove_by_uid(goods.uid)
				else: grid.changed.emit()
				post_sale(GameState.business,"访客求购",price,cost)
				GameState.record_sale_step(GameState.guide_state)
				GameState.gold += price
				v.result = "求购成交 · 已收款"
			else:
				var credit := appraisal_credit(v,price)
				if GameState.gold < price-credit: return "钱币不足"
				var contents: Array = v.get("contents",[{"id":v.id,"count":v.qty,"worth":v.worth}])
				for entry: Dictionary in contents:
					if not _counter_collectible(entry.id): return "来货不属于回收小屋藏品"
				if credit>0:
					var book := gatehouse_book()
					if book.is_empty(): return "未找到鉴定凭据"
					book.expert_fees -= credit
					book.spent -= credit
					book.loss -= credit
					GameState.gold += credit
					ledger(credit,"鉴定抵扣")
					v.expert_fee -= credit
					v.rebated = credit
				var remaining_cost := price
				var remaining_value := 0
				for entry: Dictionary in contents: remaining_value += int(entry.worth)
				var counts := {}
				for entry: Dictionary in contents:
					counts[entry.id] = int(counts.get(entry.id,0))+int(entry.count)
				for id: String in counts: goods_value += resale_value(id,counts[id])
				# The second sale can change demand. Never derive the first quote by halving the total.
				if int(v.qty)==2: v.first_resale_at_sale = resale_value(v.id)
				v.new_find = not GameState.discovered_items.has(v.id)
				v.delivered = []
				v.resale_at_sale = goods_value
				for entry: Dictionary in contents:
					var item := ItemInstance.create(entry.id,int(entry.count))
					item.cost_basis = remaining_cost*int(entry.worth)/remaining_value
					remaining_cost -= item.cost_basis
					remaining_value -= int(entry.worth)
					GameState.discover_item(item.def_id)
					GameState.store_at_home(item)
					if item.count>0: v.delivered.append(item.uid)
				GameState.gold -= price
				ledger(-price,"上门进货",false)
				if not v.get("first",false) and not v.has("commission"):
					var sales := recent_buys()
					sales.append({"day":GameState.day,"paid":price})
					GameState.business.desk_sales=sales
				v.result = "已收货 · " + str(ItemDB.get_item(v.id).name)
			if not buying and v.get("contents",[]).size()>1 and int(v.get("qty",1))==1:
				v.result += "\n另附 " + str(ItemDB.get_item(v.contents[1].id).name)
			v.offer = price
			v.accepted = true
			v.done = true
		_: return "无效操作"
	if v.done:
		_record_visit(v,goods_value)
		if not v.get("first",false):
			GameState.Journal.earn("visit")
			if action=="pass": GameState.Journal.earn("pass")
			if v.accepted:
				if v.get("haggled",false) or negotiated>=0: GameState.Journal.earn("bargain")
				if not buying:
					GameState.Journal.earn("buy")
					if int(v.offer)<goods_value: GameState.Journal.earn("find")
					if v.get("contents",[]).size()>1 or int(v.get("qty",1))>1: GameState.Journal.earn("pair")
	if v.get("first",false) and v.accepted: FirstDay.advance("reveal")
	return receipt(before,"")


static func upgrade_price(key: String, rank: int) -> int:
	return int(FACILITIES[key][2]) * (1 if rank==0 else 4)


static func upgrade(key: String) -> String:
	if not FACILITIES.has(key) or GameState.business.get("sealed","")==key: return "设施不可用"
	var rank := level(key)
	if rank>=2: return "已焕新"
	var spec: Array = FACILITIES[key]
	var price := upgrade_price(key,rank)
	var qty := 2+rank*2
	if GameState.gold<price or GameState.count_all_owned(spec[1])<qty: return "钱币或材料不足"
	var before := GameState.to_save_dict()
	GameState.consume_any_owned(spec[1],qty)
	GameState.gold -= price
	ledger(-price,"领地修缮",false)
	if not GameState.business.has("facilities"): GameState.business.facilities = {}
	GameState.business.facilities[key] = rank+1
	if key=="workshop": GameState.stash.resize_grid(10,GameState.stash_rows())
	return receipt(before,"修缮完成" if rank==0 else "焕新完成")


static func harvest() -> String:
	var rank := level("cellar")
	if rank==0 or int(GameState.business.get("harvest",0))==GameState.day: return "今日暂无药品可领"
	var before := GameState.to_save_dict()
	GameState.business.harvest = GameState.day
	for id in ["med_bandage","med_antidote"]: GameState.deliver_home_supply(id,rank,GameState.stash)
	return receipt(before,"药品已送回庄园")


static func tax_due_today() -> bool:
	return not GameState.seen_ending and GameState.day%30==0 and int(GameState.business.get("closed_season",0))!=GameState.day


static func next_tax_day() -> int:
	var due := ((GameState.day - 1) / 30 + 1) * 30
	return due + 30 if int(GameState.business.get("closed_season", 0)) == due else due


static func tax_days_left() -> int:
	return maxi(0, next_tax_day() - GameState.day)


static func current_tax_target(profit_delta := 0) -> int:
	var debt := int(GameState.business.get("arrears", 0))
	if debt > 0 and not tax_due_today(): return debt
	return tax(next_tax_day(),profit_delta) + debt


static func funding_gap(extra_cash := 0, profit_delta := 0) -> int:
	return maxi(0, current_tax_target(profit_delta) - GameState.gold - extra_cash)


static func spending_note(price: int) -> String:
	if GameState.seen_ending or FirstDay.stage() in ["briefing","rescue","reunion","tax"] or GameState.gold<price: return ""
	var gap := funding_gap(-price)
	return "\n"+Loc.t("购后税金缺口 ")+GameState.format_money(gap) if gap>0 else ""


# During the second season show the projected shortfall before committing.
# Use the same amount as the ledger and the hover hint, without another modal.
static func development_warning(price: int) -> String:
	if price<=0 or next_tax_day()!=60: return ""
	return spending_note(price).strip_edges()


static func collateral() -> Array[ItemInstance]:
	var items: Array[ItemInstance] = []
	for item in GameState.stash.items:
		if item.searched and item.def_id!="relic_abyss_core" and ItemDB.get_item(item.def_id).cat=="loot": items.append(item)
	return items


static func apply_tax(selected: Array, available: int, close_season: bool) -> String:
	var bill := int(GameState.business.get("arrears",0))
	var issuing_bill := close_season and tax_due_today()
	if issuing_bill: bill += tax()
	if GameState.seen_ending or bill<=0: return ""
	var cash := mini(bill,maxi(0,available))
	var rest := bill-cash
	var pledges: Array[ItemInstance] = []
	for uid in selected:
		var item := GameState.stash.get_by_uid(int(uid))
		if rest<=0: break
		if item==null or item in pledges or not item in collateral(): return "抵税物品已变化"
		pledges.append(item)
		rest -= maxi(1,valuation(item)*60/100)
	for item in pledges: GameState.stash.remove_by_uid(item.uid)
	GameState.gold -= cash + mini(0,rest)
	GameState.business.arrears = maxi(0,rest)
	if issuing_bill:
		if rest > 0 and not GameState.business.has("deadline"):
			GameState.business.foreclosure_armed = SaveSystem.can_retry_tax(GameState.day)
		GameState.business.closed_season = GameState.day
		if GameState.day>=60: GameState.business.erase("freight_basis")
		GameState.business.erase("freight_credit")
		GameState.business.erase("freight_day")
		GameState.business.last_accounts = GameState.business.get("accounts",{}).duplicate(true)
		GameState.business.accounts = {}
		GameState.business.profit = 0
	if rest<=0:
		GameState.business.erase("sealed")
		GameState.business.erase("deadline")
		GameState.business.erase("foreclosure_armed")
		GameState.business.erase("penalty_total")
		GameState.business.erase("penalty_day")
	elif not GameState.business.has("deadline"):
		GameState.business.deadline = GameState.day+5
		GameState.business.sealed = seal_target()
	refresh_seal()
	return ""


static func seal_target() -> String:
	for key in FACILITIES:
		if level(key)>0: return key
	return "stash"


static func refresh_seal() -> void:
	if int(GameState.business.get("arrears",0)) > 0 and not GameState.seen_ending and str(GameState.business.get("sealed","")).is_empty():
		# Earlier saves could enter grace with no upgraded facility to seal.
		GameState.business.sealed = "stash"
	var s: String = str(GameState.business.get("sealed", ""))
	if s == "workshop":
		GameState.stash.closed_rows = int(GameState.business.get("facilities", {}).get("workshop", 0))
	elif s == "stash":
		GameState.stash.closed_rows = 1
	else:
		GameState.stash.closed_rows = 0


static func forecast() -> String:
	var day := next_auction_day()
	return ["古董","矿藏","礼拜堂来物","军械箱来物","工具匣来物","民用旧物"][(day/3)%6]
