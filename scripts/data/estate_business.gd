class_name EstateBusiness
extends RefCounted

const Patrons := preload("res://scripts/data/counter_patrons.gd")
const VISITS_PER_DAY := 10
const LOTS_PER_SESSION := 5
const MAX_RAISES := 4
const AUCTION_VALUE_FLOOR := 100 # Copper per individual item, exclusive.
const AUCTION_VALUE_NOTICE := "单件估值须高于 1\ued01"
const BUYERS := ["旧贵族", "矿藏家", "教会密探", "退役军需官", "钟表匠", "古董贩"]
const VISITORS := ["落魄矿工", "流浪古董贩", "走私掮客", "受伤逃兵", "炼金学徒", "债主信使"]
# Every counter sample has authored marks, a mounted illustration and lookalikes.
const VISITOR_POOLS := {
	0: ["find_porter_badge","find_cap_badge","find_cask_seal","find_ore_streakplate","find_points_key","find_engine_plate"],
	1: ["find_tuition_medal","find_mourning_locket","find_meridian_compass","find_theater_opera_lens","find_rook_seal","find_founder_watch"],
	2: ["find_cask_seal","find_spur_gear","find_lens_loupe","find_rook_seal","find_meridian_compass","find_oldmoon_astrolabe"],
	3: ["find_cap_badge","find_porter_badge","find_points_key","find_engine_plate","find_tuition_medal","find_pilgrim_lantern"],
	4: ["find_ore_streakplate","find_lens_loupe","find_theater_opera_lens","find_pilgrim_lantern","relic_chalice","find_rift_goblet"],
	5: ["find_porter_badge","find_spur_gear","find_points_key","find_lens_loupe","find_mourning_locket"],
}
const FACILITIES := {
	"workshop":["铁匠工棚","ore_copper",180,"维修与投保折扣，仓库扩容"],
	"winch":["蒸汽绞盘","ore_iron",220,"中层维护费降低"],
	"clock":["庄园钟楼","ore_copper",260,"延后破晓，预告拍卖偏好"],
	"cellar":["温室酒窖","ore_iron",160,"每日药品，提高票房"],
	"gate":["正门马道","ore_iron",200,"吸引更富裕的访客与买家"],
}
const AUCTION_CATS := ["loot","weapon","armor","helmet","legs","accessory","mod"]
const PREFERENCES := ["antique","ore","chapel","armory","tools","civil"]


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


static func tax(bill_day := 0, profit_delta := 0) -> int:
	if GameState.seen_ending: return 0
	var day := GameState.day if bill_day == 0 else bill_day
	var season := (day - 1) / 30 + 1
	var base := 1500 if season == 1 else 3500 + (season - 2) * 2500
	var profit := maxi(0,int(GameState.business.get("profit",0)) + profit_delta)
	return base + (mini(profit,5000)*15 + clampi(profit-5000,0,10000)*22 + maxi(0,profit-15000)*28)/100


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
	all.sort_custom(func(a,b): return valuation(a) > valuation(b))
	return all


static func is_auctionable(item: ItemInstance) -> bool:
	return item.searched and not item.issued and ItemDB.get_item(item.def_id).cat in AUCTION_CATS and valuation(item,true) > AUCTION_VALUE_FLOOR


static func next_auction_day() -> int:
	if FirstDay.special_auction(): return GameState.day
	var day := GameState.day
	var offset := posmod(-day,3)
	if offset == 0 and int(auction().get("number",0)) >= LOTS_PER_SESSION: return day+3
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
	return (base * percent + 99) / 100


static func opening_cost() -> int:
	if int(auction().get("number",0)) > 0: return 0
	if FirstDay.special_auction(): return 2
	var spectators := 4 + posmod(GameState.day*7,5)
	var receipts := roundi(spectators * 3 * [1.0,1.20,1.45][level("cellar")])
	return maxi(0,20-receipts)


static func min_opening(base: int) -> int:
	return maxi(1, roundi(base * 0.60))


static func is_featured(def_id: String) -> bool:
	var data := ItemDB.get_item(def_id)
	var today_pref: String = PREFERENCES[(GameState.day / 3) % PREFERENCES.size()]
	return today_pref in [data.get("buyback_tag", ""), data.get("museum_source", "")]


static func is_overdue() -> bool:
	return not GameState.seen_ending and int(GameState.business.get("arrears", 0)) > 0 and int(GameState.business.get("deadline", 0)) > 0 and GameState.day > int(GameState.business.get("deadline", 0))


static func is_foreclosed() -> bool:
	return is_overdue() and bool(GameState.business.get("foreclosure_armed", false))


static func on_new_day() -> void:
	if not is_overdue() or is_foreclosed(): return
	if int(GameState.business.get("penalty_day", 0)) == GameState.day: return
	var paid_pen := int(GameState.business.get("penalty_total", 0))
	if paid_pen >= 1500: return
	var debt := int(GameState.business.get("arrears", 0))
	var extra := mini(1500 - paid_pen, clampi(ceili(debt * 0.05), 10, 250))
	GameState.business.arrears = debt + extra
	GameState.business.penalty_total = paid_pen + extra
	GameState.business.penalty_day = GameState.day


static func start_lot(item: ItemInstance, opening: int) -> String:
	var last := auction()
	if is_overdue(): return "税账逾期未清 · 教会暂禁入席拍卖，请先到庄园账本补缴"
	var special := FirstDay.special_auction()
	if not special and FirstDay.reserved(item): return "这件拍品留给首拍专场"
	if special and (FirstDay.stage() != "auction" or not FirstDay.reserved(item) or not FirstDay.secured() or opening != FirstDay.OPENING):
		return "首拍请用建议价拍卖随身安全箱里的封渊晶核"
	if (not special and GameState.day % 3 != 0) or last.get("active",false) or int(last.get("number",0)) >= LOTS_PER_SESSION: return "今日无法开拍"
	if item == null or opening < 1 or opening > 99999999: return "请选择有效拍品与价格"
	if not is_auctionable(item): return "只收已鉴定拍品，" + AUCTION_VALUE_NOTICE
	var stores := auction_stores()
	var source := ""
	for key: String in stores:
		if item in stores[key].items:
			source = key
			break
	if source.is_empty(): return "这件拍品已移出库存，请重新选择"
	var base := valuation(item)
	var floor_price := min_opening(base)
	if opening < floor_price: return "起拍价不得低于基础估价六成（%s）" % GameState.format_money(floor_price)
	var charge := opening_cost()
	var debt := int(GameState.business.get("fees",0)) if last.is_empty() else 0
	if GameState.gold < charge + debt: return "钱币不足，尚需开场费或欠费"
	var before := GameState.to_save_dict()
	var grid: GridInventory = stores[source]
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.day * 811 + item.uid
	var data := ItemDB.get_item(item.def_id)
	var grade_bonus := 0.06 * maxi(0, item.display_grade() - 3)
	var caps := []
	for preference in PREFERENCES:
		var favored: bool = preference in [data.get("buyback_tag",""),data.get("museum_source","")]
		var featured: bool = favored and preference==PREFERENCES[(GameState.day/3)%PREFERENCES.size()]
		var multiplier := rng.randf_range(0.95,1.80) + grade_bonus + 0.08 * level("gate") + (0.28 if favored else 0.0) + (0.35 if featured else 0.0)
		caps.append(0 if rng.randf()<0.18 else roundi(base*multiplier))
	var history: Array = last.get("history",[]).duplicate(true)
	if not last.is_empty():
		var previous := {"id":last.item.def_id,"bids":last.bids,"patrons":last.patrons,"result":last.result}
		if last.has("base"): previous.base = int(last.base)
		if last.has("settlement"): previous.settlement = last.settlement
		history.append(previous)
	var session := {"day":GameState.day,"number":int(last.get("number",0))+1,"item":item.to_dict(),
		"source":source,"opening":opening,"base":base,"opening_charge":charge,"opening_debt":debt,
		"patrons":Patrons.bidders(GameState.day,int(last.get("number",0))+1),
		"fee":fee(base,item.display_grade()),"caps":caps,"bids":[],"shills":0,"shill_failed":false,"active":true,"result":"","history":history}
	if special:
		session.caps = FirstDay.BUDGETS.duplicate()
		session.patrons[0].trade = "古董贩"
		session.patrons[1].trade = "藏家"
		session.first = true
		GameState.business.first_auction = session
	else:
		GameState.business.auction = session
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


static func next_bid(a: Dictionary) -> Dictionary:
	# Only the opening can be automatic. Resuming or waiting never spends a raise.
	if not a.get("active",false) or not last_real_bid(a).is_empty(): return {}
	for buyer in a.caps.size():
		if int(a.caps[buyer]) >= int(a.opening):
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
		if int(a.caps[seat]) < int(bid.amount): continue
		bidders += 1
		if int(a.caps[seat]) < int(bid.amount) * 1.15: hesitant += 1
	if bidders <= 1 or hesitant == bidders: return "买家开始收牌"
	if bidders >= 3 and hesitant * 2 < bidders: return "多席争抢"
	return "仍有人观望"


static func shill_target(a: Dictionary, rate: float) -> int:
	var latest := last_real_bid(a)
	if latest.is_empty(): return 0
	var high := int(latest.amount)
	return high + maxi(1, ceili(high * rate))


static func shill_bid(rate: float) -> Dictionary:
	var a := auction()
	if rate not in [0.10,0.25]: return {"ok":false,"msg":"无效的追价档位"}
	if not a.get("active", false): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"本件已结算"}
	var latest := last_real_bid(a)
	if latest.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"尚无真实买家出价"}
	if raises_left(a) <= 0: return {"ok":false,"msg":"已到最后一轮"}
	var target := shill_target(a, rate)
	var lead := int(latest.buyer)
	var responder := -1
	var best_cap := -1
	for i in range(BUYERS.size()):
		if i == lead: continue
		var cap := int(a.caps[i])
		if cap >= target and (best_cap < 0 or cap < best_cap):
			best_cap = cap
			responder = i
	if responder < 0 and int(a.caps[lead]) >= target:
		responder = lead
	var before := GameState.to_save_dict()
	a.bids.append({"buyer":-1,"shill":true,"amount":target,"call":true})
	a.shills = int(a.get("shills", 0)) + 1
	if responder >= 0:
		a.bids.append({"buyer":responder,"amount":target,"after_shill":true})
		var err := receipt(before, "")
		if not err.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":target,"msg":err}
		return {"ok":true,"accepted":true,"buyer":responder,"amount":target,"msg":""}
	if a.get("first",false):
		# The tutorial collector honours the last real bid. Keep the item in
		# escrow until the player accepts, even if the game is saved here.
		a.last_call_declined = true
		var err := receipt(before, "")
		if not err.is_empty(): return {"ok":false,"msg":err}
		return {"ok":true,"accepted":false,"protected":true,"amount":target}
	a.shill_failed = true
	a.active = false
	var item := ItemInstance.from_dict(a.item)
	var grid: GridInventory = auction_stores().get(a.source)
	_return_unsold(a,item,grid)
	a.result = "追价流拍 · 原物已退回\n无人接价，扣流拍费 " + GameState.format_money(int(a.fee))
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
	var next := next_bid(a) if last_real_bid(a).is_empty() else {}
	if not finish_bidding and not next.is_empty(): return "请先听取第一口报价"
	var before := GameState.to_save_dict() if persist else {}
	# Leaving for a raid can settle a pending opening, never silently raise an accepted offer.
	if not next.is_empty(): a.bids.append(next)
	a.active = false
	var item := ItemInstance.from_dict(a.item)
	var grid: GridInventory = auction_stores().get(a.source)
	var winning := last_real_bid(a)
	if winning.is_empty() or bool(a.get("shill_failed", false)):
		_return_unsold(a,item,grid)
		a.result = "流拍 · 原物已退回"
	else:
		if grid != null: grid.reserved_return = Rect2i()
		var price := int(winning.amount)
		var commission := ceili(price*0.05)
		var net := price-commission
		var repay := mini(net,int(GameState.business.get("fees",0)))
		GameState.business.fees = int(GameState.business.get("fees",0))-repay
		GameState.record_sale_step(GameState.guide_state)
		GameState.gold += net-repay
		ledger(net,"拍卖净收")
		ledger(-item.trade_basis(),"已售货成本")
		_record_lot(a,item,price,commission,net-repay)
		if a.get("first",false): FirstDay.advance("receipt")
		a.result = "成交 · %02d号" % Patrons.paddle(int(winning.buyer)) + "\n净收 " + GameState.format_money(net)
		if repay>0: a.result += "　偿欠 " + GameState.format_money(repay)
		if item.trade_basis()>0: a.result += "　盈亏 " + GameState.format_money(net-item.trade_basis())
	return receipt(before,"") if persist else ""


# Freeze the receipt in the same save as the actual transfer and fees.
static func _record_lot(a: Dictionary, item: ItemInstance, price: int, charge: int, cash: int) -> void:
	a.settlement = {"id":item.def_id,"qty":item.count,"sold":price>0,"shill_failed":a.get("shill_failed",false),
		"price":price,"fee":charge,"basis":item.trade_basis() if price>0 else 0,"cash":cash,
		"opening":int(a.get("opening_charge",-1 if int(a.number)==1 else 0)),
		"old_debt":int(a.get("opening_debt",-1 if int(a.number)==1 else 0))}


static func _return_unsold(a: Dictionary, item: ItemInstance, grid: GridInventory) -> void:
	if grid != null: grid.reserved_return = Rect2i()
	if grid == null or not grid.place_instance(item,item.gx,item.gy,item.rotated): GameState.home_parcels.append(item)
	var charge := int(a.fee)
	var paid := mini(GameState.gold,charge)
	GameState.gold -= paid
	GameState.business.fees = int(GameState.business.get("fees",0))+charge-paid
	ledger(-charge,"流拍费")
	_record_lot(a,item,0,charge,-paid)


static func auction_report() -> Dictionary:
	# The final lot may have been settled on departure. Keep its receipt available next visit.
	var a: Dictionary = GameState.business.get("auction",{})
	if int(a.get("number",0))!=LOTS_PER_SESSION or a.get("active",true): return {}
	var lots: Array = a.get("history",[]).duplicate()
	lots.append(a)
	var book := {"day":int(a.day),"rows":[],"sold":0,"gross":0,"commission":0,"unsold_fee":0,
		"basis":0,"opening":0,"cash":0,"profit":0,"estimate":0,"valued_lots":0,"complete":lots.size()==LOTS_PER_SESSION}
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
				"sold":sold,"price":price,"fee":ceili(price*0.05) if sold else int(lot.get("fee",-1)),
				"shill_failed":str(lot.get("result","")).left(4) in ["抬价流拍","追价流拍"]}
			book.complete = false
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
	elif book.sold==LOTS_PER_SESSION: book.verdict = "满堂喝彩"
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
	var roll := rng.randf()
	if roll < 0.12: return rng.randi_range(8,39)
	if roll < 0.32: return maxi(2,roundi(worth*rng.randf_range(0.12,0.55)))
	if roll < 0.70: return maxi(2,roundi(worth*rng.randf_range(0.58,1.55)))
	if roll < 0.91: return maxi(2,roundi(worth*rng.randf_range(1.7,4.0)))
	return rng.randi_range(140,950)

static func resale_value(id: String) -> int:
	var amount := 0
	for merchant in ["smith","furniture","alchemy"]:
		amount = maxi(amount,GameState.merchant_buyback_price(id,merchant))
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


static func next_visitor() -> String:
	if FirstDay.special_guest(): return "请先收起首单藏品卡"
	var current := visitor()
	var number := int(current.get("number", 1))
	if not current.get("done", false) or number >= VISITS_PER_DAY: return "今日暂无下一位"
	var before := GameState.to_save_dict()
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/queue/%d/%d" % [GameState.patron_seed, GameState.day, number]).hash()
	var pick := rng.randi_range(0, VISITORS.size() - 2)
	var next := _make_visitor(number + 1, pick + int(pick >= int(current.who)))
	next.welcomed = true
	return receipt(before, "")


static func _make_visitor(number: int, who: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/goods/%d/%d" % [GameState.patron_seed, GameState.day, number]).hash()
	var pool: Array = VISITOR_POOLS[who]
	var pick := pow(rng.randf(),1.5-0.2*level("gate"))
	var id := str(pool[mini(floori(pick*pool.size()),pool.size()-1)])
	var worth := maxi(1,int(ItemDB.get_item(id).sell_value))
	var price := _ask_price(worth,rng) if who!=5 else maxi(1,roundi(worth*rng.randf_range(0.85,1.8)))
	var v := {"day":GameState.day,"number":number,"who":who,"patron":Patrons.seller(GameState.day,who,number),
		"id":id,"qty":1,"contents":[{"id":id,"count":1,"worth":worth}],"offer":price,"worth":worth,
		"opinion_seed":rng.randi(),"limit":rng.randf_range(0.69,0.94),"haggled":false,"done":false,"accepted":false,"found":[],"result":""}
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
	if trades==0: return "守住钱袋"
	var basis := int(book.spent)+int(book.stock_out)
	var net := int(book.received)+int(book.stock_in)-basis
	if net < 0: return "交了学费"
	if net == 0: return "不赔不赚"
	if net >= maxi(10,ceili(basis*0.5)): return "眼光真毒"
	return "理财高手" if trades>=3 else "小赚一笔"


# A fact-backed concession never loses the guest. Pressing for a larger cut risks the sale.
static func evidence_rate(v: Dictionary) -> int:
	if v.get("first",false) or int(v.get("who",-1)) == 5: return 0
	var unique := {}
	for clue in v.get("found",[]):
		if int(clue) in [0,1,2]: unique[int(clue)] = true
	return [0,6,10,14][unique.size()]


# The quote and appraisal are bound to this visit, including after reopening the desk.
static func appraise_parcel(tier: int) -> String:
	var v := visitor()
	if v.is_empty() or v.done or int(v.who)==5: return "当前没有待鉴定的来货"
	if tier not in [1,2] or int(v.get("expert",0)) > 0: return "这件已经看过了"
	var fee_paid := 10 if tier == 1 else 100
	if GameState.gold < fee_paid: return "钱币不足"
	if v.get("first",false) and GameState.gold < fee_paid+int(v.offer): return "请先留足首单货款"
	var before := GameState.to_save_dict()
	v.expert = tier
	v.expert_fee = fee_paid
	GameState.gold -= fee_paid
	ledger(-fee_paid,"来货鉴定")
	var book := gatehouse_book()
	if book.is_empty():
		book = _new_gate_book(v)
	book.spent += fee_paid
	book.loss += fee_paid
	book.expert_fees = int(book.get("expert_fees",0))+fee_paid
	return receipt(before,"")


static func parcel_bid(price: int) -> String:
	var v := visitor()
	if v.is_empty() or v.done or int(v.who)==5: return "没有待收的包裹"
	if price < 1 or price > int(v.offer) or price > GameState.gold: return "请检查出价和余额"
	if price == int(v.offer): return visit_action("deal")
	if v.haggled: return "这是最后的报价"
	var floor_price := maxi(1,ceili(float(v.limit)*int(v.offer)))
	if price >= floor_price: return visit_action("deal",price)
	var before := GameState.to_save_dict()
	v.haggled = true
	if price*2 < floor_price and not v.get("first",false):
		v.done = true
		v.result = "出价太低，客人收回了包裹"
		_record_visit(v,0)
	else:
		v.offer = floor_price
	return receipt(before,"")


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
			v.haggled = true
			v.offer = maxi(1,roundi(int(v.offer)*(1-rate*0.01)))
		"haggle":
			if v.haggled: return "已经议过价"
			v.haggled = true
			if float(v.limit) <= 0.8 + evidence_rate(v)*0.004:
				v.offer = maxi(1,roundi(int(v.offer)*(1.2 if buying else 0.8)))
			else:
				v.done = true
				v.result = "议价未成 · 客人离开"
		"pass":
			v.done = true
			v.result = "已送客"
		"deal":
			var price := int(v.offer)
			if negotiated >= 0:
				if buying or v.haggled or negotiated < maxi(1,ceili(price*float(v.limit))) or negotiated > price: return "请重新出价"
				price = negotiated
			if buying:
				var goods: ItemInstance
				var grid: GridInventory
				for stock in GameState.owned_grids(true,false):
					for it in stock.items:
						if it.searched and it.def_id == v.id:
							goods = it
							grid = stock
							break
					if goods != null: break
				if goods == null: return "缺少已鉴定的求购物品"
				goods_value = resale_value(goods.def_id)
				var cost := goods.cost_for(1)
				goods.take_units(1)
				if goods.count==0: grid.remove_by_uid(goods.uid)
				else: grid.changed.emit()
				ledger(price,"访客求购")
				ledger(-cost,"已售货成本")
				GameState.record_sale_step(GameState.guide_state)
				GameState.gold += price
				v.result = "求购成交 · 已收款"
			else:
				if GameState.gold < price: return "钱币不足"
				var contents: Array = v.get("contents",[{"id":v.id,"count":v.qty,"worth":v.worth}])
				for entry: Dictionary in contents:
					if not _counter_collectible(entry.id): return "来货不属于门房藏品"
				var remaining_cost := price
				var remaining_value := 0
				for entry: Dictionary in contents: remaining_value += int(entry.worth)
				for entry: Dictionary in contents:
					goods_value += resale_value(entry.id)*int(entry.count)
					var item := ItemInstance.create(entry.id,int(entry.count))
					item.cost_basis = remaining_cost*int(entry.worth)/remaining_value
					remaining_cost -= item.cost_basis
					remaining_value -= int(entry.worth)
					GameState.discover_item(item.def_id)
					GameState.store_at_home(item)
				GameState.gold -= price
				ledger(-price,"上门进货",false)
				v.result = "已收货 · " + str(ItemDB.get_item(v.id).name)
			if not buying and v.get("contents",[]).size()>1:
				v.result += "\n另附 " + str(ItemDB.get_item(v.contents[1].id).name)
			v.offer = price
			v.accepted = true
			v.done = true
		_: return "无效操作"
	if v.done: _record_visit(v,goods_value)
	if v.get("first",false) and v.accepted: FirstDay.advance("reveal")
	return receipt(before,"")


static func upgrade(key: String) -> String:
	if not FACILITIES.has(key) or GameState.business.get("sealed","")==key: return "设施不可用"
	var rank := level(key)
	if rank>=2: return "已焕新"
	var spec: Array = FACILITIES[key]
	var price := int(spec[2])*(rank+1)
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


static func funding_gap(extra_cash := 0) -> int:
	return maxi(0, current_tax_target() - GameState.gold - extra_cash)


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
		var sealed_target := ""
		for key in FACILITIES:
			if level(key)>0:
				sealed_target = key
				break
		GameState.business.sealed = sealed_target if not sealed_target.is_empty() else "stash"
	refresh_seal()
	return ""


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
	var day := GameState.day + (3-GameState.day%3)%3
	return ["古董","矿藏","礼拜堂来物","军械箱来物","工具匣来物","民用旧物"][(day/3)%6]
