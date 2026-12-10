class_name EstateBusiness
extends RefCounted

const Patrons := preload("res://scripts/data/counter_patrons.gd")
const BUYERS := ["旧贵族", "矿藏家", "教会密探", "退役军需官", "钟表匠", "古董贩"]
const VISITORS := ["落魄矿工", "流浪古董贩", "走私掮客", "受伤逃兵", "炼金学徒", "债主信使"]
const GOODS := ["find_porter_badge","find_tuition_medal","ammo_silver_ap","arm_inquisitor_plate","med_antidote","ore_copper"]
const VISITOR_POOLS := {
	0: ["find_porter_badge", "find_cap_badge", "find_cask_seal", "find_ore_streakplate", "find_spur_gear", "find_points_key", "find_tuition_medal"],
	1: ["find_tuition_medal", "find_lens_loupe", "find_mourning_locket", "find_meridian_compass", "find_theater_opera_lens", "find_engine_plate", "find_pilgrim_lantern", "find_rook_seal", "relic_chalice"],
	2: ["ammo_silver_ap", "ammo_abyss_tungsten"],
	3: ["arm_inquisitor_plate", "arm_t3_brigandine", "arm_t4_bloodcoat"],
	4: ["med_antidote", "med_splint"],
	5: ["ore_copper", "ore_iron", "ore_mithril", "find_spur_gear", "find_lens_loupe"],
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


static func tax() -> int:
	if GameState.seen_ending: return 0
	var season := (GameState.day - 1) / 30 + 1
	var base := 1500 if season == 1 else 3500 + (season - 2) * 2500
	var profit := maxi(0,int(GameState.business.get("profit",0)))
	return base + (mini(profit,5000)*15 + clampi(profit-5000,0,10000)*22 + maxi(0,profit-15000)*28)/100


static func lots() -> Array[ItemInstance]:
	var all: Array[ItemInstance] = []
	for grid in [GameState.backpack,GameState.stash]:
		for item: ItemInstance in grid.items:
			if item.searched and ItemDB.get_item(item.def_id).cat in AUCTION_CATS:
				all.append(item)
	return all


static func valuation(item: ItemInstance) -> int:
	var condition := 1.0
	if item.get_max_durability() > 0:
		condition = 0.35 + 0.65 * clampf(item.durability / item.get_max_durability(),0,1)
	return maxi(1,roundi(item.unit_value()*item.count*condition))


static func auction() -> Dictionary:
	var a: Dictionary = GameState.business.get("auction",{})
	if int(a.get("day",0)) != GameState.day: return {}
	if not a.has("patrons"):
		a.patrons = Patrons.bidders(GameState.day,int(a.number))
		var winner := last_real_bid(a)
		if not winner.is_empty() and str(a.result).begins_with("成交 · "):
			var receipt_text := str(a.result)
			var seat := int(winner.buyer)
			a.result = receipt_text.replace("成交 · "+BUYERS[seat], "成交 · "+str(a.patrons[seat].name))
	return a


static func fee(base: int, grade: int) -> int:
	return ceili(base * [0.10,0.10,0.10,0.14,0.17,0.20][clampi(grade,1,6)-1])


static func opening_cost() -> int:
	if int(auction().get("number",0)) > 0: return 0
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


static func on_new_day() -> void:
	if not is_overdue(): return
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
	if GameState.day % 3 != 0 or last.get("active",false) or int(last.get("number",0)) >= 3: return "今日无法开拍"
	if item == null or item not in lots() or opening < 1 or opening > 99999999: return "请选择有效拍品与价格"
	var base := valuation(item)
	var floor_price := min_opening(base)
	if opening < floor_price: return "起拍价不得低于基础估价六成（%s）" % GameState.format_money(floor_price)
	var charge := opening_cost()
	var debt := int(GameState.business.get("fees",0)) if last.is_empty() else 0
	if GameState.gold < charge + debt: return "钱币不足，尚需开场费或欠费"
	var before := GameState.to_save_dict()
	var grid := GameState.stash if item in GameState.stash.items else GameState.backpack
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
	if not last.is_empty(): history.append({"id":last.item.def_id,"bids":last.bids,"patrons":last.patrons,"result":last.result})
	GameState.business.auction = {"day":GameState.day,"number":int(last.get("number",0))+1,"item":item.to_dict(),
		"source":"stash" if grid == GameState.stash else "backpack","opening":opening,"base":base,
		"patrons":Patrons.bidders(GameState.day,int(last.get("number",0))+1),
		"fee":fee(base,item.display_grade()),"caps":caps,"bids":[],"shills":0,"shill_failed":false,"active":true,"result":"","history":history}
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
	var latest := last_real_bid(a)
	var lead := -1 if latest.is_empty() else int(latest.buyer)
	var price := int(a.opening)
	if lead >= 0:
		var high := int(latest.amount)
		price = high + maxi(ceili(int(a.base)*0.12),ceili(high*0.08))
	for offset in range(1,BUYERS.size()+1):
		var buyer := posmod(lead+offset,BUYERS.size())
		if buyer != lead and int(a.caps[buyer]) >= price: return {"buyer":buyer,"amount":price}
	return {}


static func shill_target(a: Dictionary, rate: float) -> int:
	var latest := last_real_bid(a)
	if latest.is_empty(): return 0
	var high := int(latest.amount)
	return high + maxi(1, ceili(high * rate))


static func shill_bid(rate: float) -> Dictionary:
	var a := auction()
	if rate not in [0.10,0.25]: return {"ok":false,"msg":"无效的暗托档位"}
	if not a.get("active", false): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"本件已结算"}
	var latest := last_real_bid(a)
	if latest.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"尚无真实买家出价"}
	if not next_bid(a).is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":0,"msg":"仍有买家正在竞价"}
	var target := shill_target(a, rate)
	var lead := int(latest.buyer)
	var responder := -1
	var best_cap := -1
	for i in range(BUYERS.size()):
		if i == lead: continue
		var cap := int(a.caps[i])
		if cap >= target and cap > best_cap:
			best_cap = cap
			responder = i
	if responder < 0 and int(a.caps[lead]) >= target:
		responder = lead
	var before := GameState.to_save_dict()
	a.bids.append({"buyer":-1,"shill":true,"amount":target})
	a.shills = int(a.get("shills", 0)) + 1
	if responder >= 0:
		a.bids.append({"buyer":responder,"amount":target,"after_shill":true})
		var err := receipt(before, "")
		if not err.is_empty(): return {"ok":false,"accepted":false,"buyer":-1,"amount":target,"msg":err}
		return {"ok":true,"accepted":true,"buyer":responder,"amount":target,"msg":""}
	a.shill_failed = true
	a.active = false
	var item := ItemInstance.from_dict(a.item)
	var grid := GameState.stash if a.source == "stash" else GameState.backpack
	grid.reserved_return = Rect2i()
	if not grid.place_instance(item, item.gx, item.gy, item.rotated): GameState.home_parcels.append(item)
	var paid := mini(GameState.gold, int(a.fee))
	GameState.gold -= paid
	GameState.business.fees = int(GameState.business.get("fees", 0)) + int(a.fee) - paid
	ledger(-int(a.fee), "流拍费")
	a.result = "抬价流拍 · 原物已退回\n无人接价，扣流拍费 " + GameState.format_money(int(a.fee))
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


static func settle_lot(finish_bidding := false) -> String:
	var a := auction()
	if not a.get("active",false): return ""
	var before := GameState.to_save_dict()
	var next := next_bid(a)
	if not finish_bidding and not next.is_empty(): return "仍有买家跟价"
	while not next.is_empty():
		a.bids.append(next)
		next = next_bid(a)
	a.active = false
	var item := ItemInstance.from_dict(a.item)
	var grid := GameState.stash if a.source=="stash" else GameState.backpack
	grid.reserved_return = Rect2i()
	var winning := last_real_bid(a)
	if winning.is_empty() or bool(a.get("shill_failed", false)):
		if not grid.place_instance(item,item.gx,item.gy,item.rotated): GameState.home_parcels.append(item)
		var paid := mini(GameState.gold,int(a.fee))
		GameState.gold -= paid
		GameState.business.fees = int(GameState.business.get("fees",0))+int(a.fee)-paid
		ledger(-int(a.fee),"流拍费")
		a.result = "流拍 · 原物已退回"
	else:
		var price := int(winning.amount)
		var net := price-ceili(price*0.05)
		var repay := mini(net,int(GameState.business.get("fees",0)))
		GameState.business.fees = int(GameState.business.get("fees",0))-repay
		GameState.gold += net-repay
		ledger(net,"拍卖净收")
		ledger(-item.trade_basis(),"已售货成本")
		a.result = "成交 · " + str(a.patrons[int(winning.buyer)].name) + "\n净收 " + GameState.format_money(net)
		if repay>0: a.result += "　偿欠 " + GameState.format_money(repay)
		if item.trade_basis()>0: a.result += "　盈亏 " + GameState.format_money(net-item.trade_basis())
	return receipt(before,"")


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


static func _pick_visitor_good(who: int, rng: RandomNumberGenerator) -> String:
	if GameState.day <= 7:
		var intro: String = GOODS[who]
		if who == 1 and rng.randf() < 0.30 + 0.22 * level("gate"): intro = "find_rook_seal"
		if who == 0 and GameState.day > 2 and rng.randf() < 0.16 + 0.15 * level("gate"): intro = "find_tuition_medal"
		return intro
	var pool: Array = VISITOR_POOLS[who]
	var gate_rank := level("gate")
	var roll := rng.randf()
	if gate_rank > 0:
		roll = clampf(pow(roll, 1.0 - 0.22 * gate_rank), 0.0, 0.9999)
	return str(pool[clampi(int(roll * pool.size()), 0, pool.size() - 1)])


static func visitor() -> Dictionary:
	if GameState.day < 2: return {}
	var v: Dictionary = GameState.business.get("visitor",{})
	if int(v.get("day",0)) == GameState.day:
		if not v.has("patron"): v.patron = Patrons.seller(GameState.day,int(v.who))
		return v
	var who := _visitor_who_for_day(GameState.day)
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.day*1297
	var id := _pick_visitor_good(who, rng)
	var qty := 1
	if who == 2:
		qty = 10 if id == "ammo_abyss_tungsten" else 20
	elif who == 4:
		qty = 2 + (1 if GameState.day >= 8 and rng.randf() < 0.35 + 0.15 * level("gate") else 0)
	var worth := maxi(1,int(ItemDB.get_item(id).sell_value)*qty)
	var contents := [{"id":id,"count":qty,"worth":worth}]
	if who==0:
		var ore := "ore_iron" if rng.randf()<0.30+0.16*level("gate") else "ore_copper"
		var ore_value := int(ItemDB.get_item(ore).sell_value)
		contents.append({"id":ore,"count":1,"worth":ore_value})
		worth += ore_value
	if who==3: worth = roundi(worth*0.60)
	var price := maxi(1,roundi(worth*rng.randf_range(0.65,1.35)))
	v = {"day":GameState.day,"who":who,"patron":Patrons.seller(GameState.day,who),"id":id,"qty":qty,"contents":contents,"offer":price,"worth":worth,
		"limit":rng.randf_range(0.69,0.94),"haggled":false,"done":false,"accepted":false,"found":[],"result":""}
	GameState.business.visitor = v
	return v


static func visit_action(action: String) -> String:
	var v := visitor()
	if v.is_empty() or v.done: return "今日已结束"
	var before := GameState.to_save_dict()
	var buying: bool = int(v.who) == 5
	match action:
		"haggle":
			if v.haggled: return "已经议过价"
			v.haggled = true
			if float(v.limit) <= 0.8:
				v.offer = maxi(1,roundi(int(v.offer)*(1.2 if buying else 0.8)))
			else:
				v.done = true
				v.result = "议价未成 · 客人离开"
		"pass":
			v.done = true
			v.result = "已送客"
		"deal":
			var price := int(v.offer)
			if buying:
				var goods: ItemInstance
				for it in lots():
					if it.def_id == v.id: goods = it; break
				if goods == null: return "缺少已鉴定的求购物品"
				var cost := goods.cost_for(1)
				var grid := GameState.stash if goods in GameState.stash.items else GameState.backpack
				goods.take_units(1)
				if goods.count==0: grid.remove_by_uid(goods.uid)
				else: grid.changed.emit()
				ledger(price,"访客求购")
				ledger(-cost,"已售货成本")
				GameState.gold += price
				v.result = "求购成交 · 已收款"
			else:
				if GameState.gold < price: return "钱币不足"
				var contents: Array = v.get("contents",[{"id":v.id,"count":v.qty,"worth":v.worth}])
				var remaining_cost := price
				var remaining_value := 0
				for entry: Dictionary in contents: remaining_value += int(entry.worth)
				for entry: Dictionary in contents:
					var item := ItemInstance.create(entry.id,int(entry.count))
					if int(v.who)==3: item.durability = roundf(item.get_max_durability()*0.38)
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
			v.accepted = true
			v.done = true
		_: return "无效操作"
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


static func collateral() -> Array[ItemInstance]:
	var items: Array[ItemInstance] = []
	for item in GameState.stash.items:
		if item.searched and item.def_id!="relic_abyss_core" and ItemDB.get_item(item.def_id).cat=="loot": items.append(item)
	return items


static func apply_tax(selected: Array, available: int, close_season: bool) -> String:
	var bill := int(GameState.business.get("arrears",0))
	if close_season and tax_due_today(): bill += tax()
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
	if close_season:
		GameState.business.closed_season = GameState.day
		GameState.business.last_accounts = GameState.business.get("accounts",{}).duplicate(true)
		GameState.business.accounts = {}
		GameState.business.profit = 0
	if rest<=0:
		GameState.business.erase("sealed")
		GameState.business.erase("deadline")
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
