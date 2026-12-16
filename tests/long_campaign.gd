extends "res://tests/expedition_flow.gd"
## Each process reads the same game save. The journal is a separate transaction oracle.
const MENU := "res://scenes/ui/main_menu.tscn"
const HOME := "res://scenes/world/homestead.tscn"
const MINE := "res://scenes/world/abyss_raid.tscn"

var journal := {
	"day":1, "stage":"new", "cash":450, "stock":{}, "basis":0, "profit":0, "fees":0, "freight":0, "recovered":0,
	"arrears":0, "deadline":0, "penalty_total":0,
	"stats":{
		"bought":0, "buyer_sales":0, "passed":0, "full_counters":0, "counter_spend":0, "counter_income":0,
		"auctions":0, "net_hammers":0, "sold_lots":0, "unsold_lots":0, "full_auctions":0, "auction_cash":0,
		"raids":0, "paid_exits":0, "recovered_units":0, "loot_sales":0, "travel_fees":0,
		"taxes":[], "overdue_days":0, "penalties":0, "tax_cash":0, "collateral":0, "tax_change":0,
		"upgrades":0, "checks":0, "first_ten":{"seen":{},"examined":0,"taken":0,"cells":[]},
	},
}
var journal_path: String
var home: HomesteadScene
var raid: AbyssRaidScene
var stopping := false
var profile := OS.get_environment("LAF_CAMPAIGN_PROFILE")
var lean := profile in ["grace","credit"]


func verify(ok: bool, where: String) -> void:
	if stopping: return
	journal.stats.checks += 1
	if not ok:
		stopping = true
		push_error("Day %d | %s" % [journal.day,where])
		get_tree().quit(1)


func _adjust(counts: Dictionary, id: String, delta: int) -> void:
	var count := int(counts.get(id,0)) + delta
	if count == 0: counts.erase(id)
	else: counts[id] = count


func _item(record: Dictionary, tally: Dictionary) -> void:
	var uid := int(record.uid)
	verify(not tally.uids.has(uid),"duplicate physical UID %d (%s)" % [uid,record.def_id])
	tally.uids[uid] = true
	_adjust(tally.stock, record.def_id, int(record.count))
	tally.basis += int(record.get("cost_basis",0))
	for part: Dictionary in record.get("sockets",{}).values(): _item(part,tally)
	for child: Dictionary in record.get("contents",[]): _item(child,tally)


func _inventory(state: Dictionary) -> Dictionary:
	var tally := {"stock":{},"uids":{},"basis":0}
	for section in ["stash","backpack","rig_inv","safe_box","keychain","home_parcels"]:
		for item: Dictionary in state[section]: _item(item,tally)
	for item in state.equip_slots.values():
		if item != null: _item(item,tally)
	for mag: Dictionary in [state.primary_mag,state.secondary_mag]:
		_adjust(tally.stock, mag.ammo_id, int(mag.count))
	var lot: Dictionary = state.business.get("auction",{})
	if lot.get("active",false): _item(lot.item,tally)
	return tally


func _check_books(where: String) -> void:
	var tally := _inventory(GameState.to_save_dict())
	verify(GameState.day==int(journal.day),where+" calendar")
	verify(GameState.gold==int(journal.cash),"%s wallet: expected %s, got %s" % [where,journal.cash,GameState.gold])
	verify(tally.basis==int(journal.basis),"%s stock cost: expected %s, got %s" % [where,journal.basis,tally.basis])
	for id in journal.stock: verify(int(tally.stock.get(id,0))==int(journal.stock[id]),where+" balance of "+str(id))
	verify(tally.stock.size()==journal.stock.size(),where+" unexpected item types")
	verify(int(GameState.business.get("arrears",0))==int(journal.arrears),where+" unpaid tax")
	verify(int(GameState.business.get("deadline",0))==int(journal.deadline),where+" grace deadline")
	verify(int(GameState.business.get("penalty_total",0))==int(journal.penalty_total),where+" capped penalties")
	verify(int(GameState.business.get("fees",0))==int(journal.fees),where+" unpaid auction fees")
	verify(int(GameState.business.get("profit",0))==int(journal.profit),"%s seasonal profit: expected %s got %s" % [where,journal.profit, GameState.business.get("profit",0)])


# Normalise JSON numbers before comparing live and cold-loaded item records.
func _fingerprint() -> Dictionary:
	var save := GameState.to_save_dict()
	var out := {}
	for k in ["day","gold","business","equip_slots","primary_mag","secondary_mag","backpack","rig_inv","safe_box",
		"keychain","stash","stash_level","home_parcels","last_raid_report","museum_collection","merchant_spent","patron_seed","finale","contracts","guide_state"]:
		out[k] = JSON.parse_string(JSON.stringify(save[k]))
	return out


func _persist(stage: String, snapshot: Dictionary, pause: PauseMenuModal = null) -> void:
	if stopping: return
	journal.stage = stage
	journal.snapshot = snapshot
	var file := FileAccess.open(journal_path,FileAccess.WRITE)
	file.store_string(JSON.stringify(journal))
	file.close()
	stopping = true
	print("CAMPAIGN STOP %s | day %d | cash %d" % [stage,journal.day,journal.cash])
	if pause == null:
		AudioManager.quit_game()
	else:
		pause.open_modal(is_instance_valid(raid) and pause == raid.pause_modal)
		pause._quit_btn.pressed.emit()
		pause._commit_btn.pressed.emit()


func _run() -> void:
	var directory := OS.get_environment("LAF_CAMPAIGN_DIR")
	if directory.is_empty(): return get_tree().quit(2)
	reparent(get_tree().root)
	journal_path = directory.path_join("journal.json")
	SaveSystem.save_path = directory.path_join("campaign.json")
	get_tree().change_scene_to_file(MENU)
	var menu := await _wait_scene(MENU)
	var fresh := not FileAccess.file_exists(journal_path)
	seed(460541)
	if fresh and profile=="story":
		if not _press(menu,"继续游戏"): return get_tree().quit(1)
	elif fresh:
		# Model 60 ordinary expeditions from day one, without a first-day
		# story or an extra save/reload. first_day_flow tests the new game button.
		GameState.reset_new_game()
		get_tree().change_scene_to_file(HOME)
	else:
		journal = JSON.parse_string(FileAccess.get_file_as_string(journal_path))
		if not _press(menu,"继续游戏"): return get_tree().quit(1)
	home = await _wait_scene(HOME)
	if fresh:
		if profile=="story":
			verify(GameState.day==2 and FirstDay.stage()=="done" and GameState.get_affection("vivian")==14,"First-day story survived the process restart")
			journal.day = 2
			journal.cash = 1597
			journal.profit = 734 + 441 - 28
			journal.recovered = 28
			journal.stats.auction_cash = 734
			journal.stats.net_hammers = 736 # 775 minus commission, before the two-copper opening cost.
			journal.stats.counter_spend = 28
			journal.stats.loot_sales = 441
			journal.stats.raids = 1
			journal.stats.auctions = 1
			journal.stats.sold_lots = 1
			journal.stats.bought = 1
		for sample in [[350,4,49],[351,4,50],[600,5,102],[601,5,103]]:
			verify(EstateBusiness.fee(sample[0],sample[1])==sample[2],"whole-copper auction fee")
		journal.stock = _inventory(GameState.to_save_dict()).stock
	else:
		var actual := _fingerprint()
		for key in actual:
			verify(journal.snapshot[key]==actual[key],"cold reload changed "+key)
	_check_books("arrival")
	while not stopping and int(journal.day)<=61:
		var stage := str(journal.stage)
		if stage=="complete":
			verify(not home.report_modal.visible and GameState.last_raid_report.is_empty(),"processed receipt stayed closed after a final restart")
			var stats: Dictionary = journal.stats
			var cash_flow := int(450 + stats.auction_cash + stats.counter_income + stats.loot_sales + stats.tax_change
				- stats.counter_spend - stats.travel_fees - stats.tax_cash - stats.upgrades)
			verify(GameState.gold==cash_flow,"opening cash plus all inflows less all outflows")
			var outstanding := 0
			for bill: Dictionary in stats.taxes: outstanding += int(bill.bill)
			outstanding += int(stats.penalties - stats.tax_cash - stats.collateral + stats.tax_change)
			verify(int(journal.arrears)==outstanding,"both tax bills reconcile with all payments")
			_persist("verified",_fingerprint())
			return
		if stage=="receipt":
			_return_goods()
			_check_books("final return")
			verify(journal.day==61 and journal.stats.taxes.size()==2 and journal.stats.raids==60,"both tax seasons finished")
			verify(journal.stats.full_counters>0 and (lean or journal.stats.full_auctions>0),"full counter and auction statements exercised")
			if profile == "grace":
				verify(journal.stats.overdue_days == 0 and journal.stats.collateral > 0, "Modern estate repaid with collateral before foreclosure")
			if profile == "credit":
				verify(journal.stats.overdue_days > 0 and journal.stats.collateral > 0, "Legacy credit run paid penalties and redeemed collateral")
				verify(journal.stats.penalties == 1500 and journal.arrears > 0, "Legacy penalty cap and debt carried across seasons")
			journal.stats.final_cash = GameState.gold
			journal.stats.final_arrears = int(journal.arrears)
			if not stopping: _persist("complete",_fingerprint(),home.pause_modal)
			return
		if stage == "day" and profile == "grace" and journal.day == 35:
			verify(not EstateBusiness.is_overdue() and int(journal.arrears) > 0, "Last day to repay before the modern foreclosure")
			_sell_before_foreclosure()
			if stopping: return
			_repay()
			verify(int(journal.arrears) == 0, "Modern grace path cleared its first bill")
		if stage == "day" and profile == "credit" and journal.day == 36:
			verify(EstateBusiness.is_overdue() and not EstateBusiness.is_foreclosed(), "Legacy credit estate can still repay after day 35")
			var lots := EstateBusiness.lots()
			if not lots.is_empty():
				verify(not EstateBusiness.start_lot(lots[0],EstateBusiness.valuation(lots[0])).is_empty(),"overdue blocks opening")
			_repay()
		if stage not in ["abandon","auction"]:
			_counter()
			if stopping: return
		if stage != "abandon":
			_auction()
			if stopping: return
		await _night(stage=="abandon")
		if stopping: return
		_return_goods()
		_check_books("end of night")
		journal.stage = "day"


func _counter() -> void:
	if journal.day < 2 or (profile=="story" and journal.day==2): return
	if journal.stage!="gate":
		journal.gate = {"bought":0,"sold":0,"passed":0,"spent":0,"received":0,"stock_in":0,"stock_out":0}
	var limit := 10 if int(journal.day) in [2,24,30,45,60] else 2
	while not stopping:
		var v := EstateBusiness.visitor()
		if v.done:
			if int(v.number)>=limit: break
			verify(EstateBusiness.next_visitor().is_empty(),"next visitor")
			continue
		var buying := int(v.who)==5
		var available: ItemInstance
		if buying:
			for grid in GameState.owned_grids(true,false):
				for it in grid.items:
					if it.def_id==v.id and it.searched:
						available = it
						break
				if available!=null: break
		var price := int(v.offer)
		var accept := available!=null if buying else price<=mini(39,int(journal.cash))
		var cost := available.cost_for(1) if available!=null else 0
		verify(EstateBusiness.visit_action("deal" if accept else "pass").is_empty(),"visitor transaction")
		if not accept:
			journal.stats.passed += 1
			journal.gate.passed += 1
		elif buying:
			journal.cash += price
			journal.profit += price-cost
			journal.recovered += mini(price,cost)
			journal.basis -= cost
			_adjust(journal.stock,v.id,-1)
			journal.stats.buyer_sales += 1
			journal.stats.counter_income += price
			journal.gate.sold += 1
			journal.gate.received += price
			journal.gate.stock_out += EstateBusiness.resale_value(v.id)
		else:
			journal.cash -= price
			journal.basis += price
			for line: Dictionary in v.contents: _adjust(journal.stock,line.id,int(line.count))
			journal.stats.bought += 1
			journal.stats.counter_spend += price
			journal.gate.bought += 1
			journal.gate.spent += price
			journal.gate.stock_in += EstateBusiness.resale_value(v.id,int(v.qty))
		_check_books("visitor %d" % int(v.number))
		if stopping: return
		var book := EstateBusiness.gatehouse_book()
		for key in journal.gate: verify(int(book.get(key,-1)) == int(journal.gate[key]),"gatehouse report "+str(key))
		if int(v.number)==10: journal.stats.full_counters += 1
		if journal.day==24 and int(v.number)==4 and journal.stage!="gate":
			_persist("gate",_fingerprint(),home.pause_modal)
			return


func _auction() -> void:
	if int(journal.day)%3 != 0 or EstateBusiness.is_overdue(): return
	if journal.stage!="auction":
		journal.session = {"cash":0,"profit":0,"estimate":0,"sold":0,"ids":[],"resold":false}
	while not stopping:
		var a := EstateBusiness.auction()
		if not a.get("active",false):
			var n := int(a.get("number",0))+1
			if n>5: break
			var lots := EstateBusiness.lots()
			if lots.is_empty(): break
			var lot := lots[0]
			var value := EstateBusiness.valuation(lot)
			var opening := value*5 if n==2 or (int(journal.day)==45 and n<5) else ceili(value*0.82)
			var charge := maxi(0,20-(4+posmod(int(journal.day)*7,5))*3) if n==1 else 0
			var debt := int(journal.fees) if n==1 else 0
			if int(journal.cash)<charge+debt: break
			verify(EstateBusiness.start_lot(lot,opening).is_empty(),"open lot")
			if stopping: return
			if n==1: journal.stats.auctions += 1
			journal.cash -= charge+debt
			journal.stats.auction_cash -= charge+debt
			journal.session.estimate += value
			journal.session.ids.append(lot.def_id)
			journal.session.cash -= charge+debt
			journal.session.profit -= charge
			journal.profit -= charge
			journal.fees -= debt
			a = EstateBusiness.auction()
			_check_books("escrow")
			if profile!="light" and int(journal.day)>=9 and n==1 and not journal.has("restarted_lot"):
				journal.restarted_lot = true
				if not EstateBusiness.next_bid(a).is_empty(): verify(EstateBusiness.record_bid().is_empty(),"first bid")
				_persist("auction",_fingerprint(),home.pause_modal)
				return
		while not EstateBusiness.next_bid(a).is_empty():
			verify(EstateBusiness.record_bid().is_empty(),"bid")
			if stopping: return
		# Use the same decision points and visible signals as the auction screen.
		for turn in EstateBusiness.MAX_RAISES:
			if EstateBusiness.last_real_bid(a).is_empty(): break
			var mood := EstateBusiness.room_interest(a)
			if mood == "买家开始收牌" or (mood!="多席争抢" and not EstateBusiness.can_invite(a)): break
			var response := EstateBusiness.shill_bid(.25 if mood == "多席争抢" else .10)
			verify(response.ok, "raise")
			if stopping: return
			if not response.get("accepted",false): break
		var winner := {} if a.get("shill_failed",false) else EstateBusiness.last_real_bid(a)
		var physical := ItemInstance.from_dict(a.item)
		var before := int(journal.cash)
		if winner.is_empty():
			var rate: int = [10,10,10,14,17,20][physical.display_grade()-1]
			var fee := (int(a.base)*rate+99)/100
			journal.cash -= mini(before,fee)
			journal.fees += maxi(0,fee-before)
			journal.profit -= fee
			journal.session.profit -= fee
			journal.stats.unsold_lots += 1
		else:
			var gross := int(winner.amount)
			var purchased := EstateBusiness.is_resale(physical.def_id,physical.trade_basis())
			var rate := 15 if purchased and journal.session.resold else 5
			var net := gross-(gross*rate+99)/100
			if purchased: journal.session.resold=true
			var repayment := mini(net,int(journal.fees))
			journal.cash += net-repayment
			journal.fees -= repayment
			journal.profit += net-physical.trade_basis()
			journal.recovered += mini(net,physical.trade_basis())
			journal.stats.net_hammers += net
			journal.session.sold += 1
			journal.session.profit += net-physical.trade_basis()
			journal.basis -= physical.trade_basis()
			_adjust(journal.stock,physical.def_id,-physical.count)
			journal.stats.sold_lots += 1
		journal.stats.auction_cash += int(journal.cash)-before
		journal.session.cash += int(journal.cash)-before
		verify(EstateBusiness.settle_lot().is_empty(),"settle auction")
		_check_books("hammer")
		if int(a.number)==5:
			var report := EstateBusiness.auction_report()
			verify(report.get("complete",false),"complete five-lot report")
			for key in ["cash","profit","estimate","sold"]:
				verify(int(report[key])==int(journal.session[key]),"auction report "+key)
			for index in 5:
				verify(report.rows[index].id==journal.session.ids[index],"auction report lot order")
			journal.stats.full_auctions += 1


func _night(reenter: bool) -> void:
	var day := int(journal.day)
	if lean and day==30 and not reenter:
		# Invest real proceeds in permanent space and cases before the tax deadline.
		while GameState.upgrade_stash():
			var spent: int = GameState.STASH_UPGRADE_COSTS[GameState.stash_level-1]
			journal.cash -= spent
			journal.stats.upgrades += spent
		# Leave less than one case's price in the grace fixture. The day-35
		# wallet should require a real pledge even after four days of sales.
		var reserve := 240 if profile=="grace" else 0
		while int(journal.cash)>=reserve+380:
			if not GameState.buy_stash_case("case_curios").ok: break
			journal.cash -= 380
			journal.stats.upgrades += 380
			_adjust(journal.stock,"case_curios",1)
		_check_books("warehouse investment")
	if day in [2,7,10,20,30] and not reenter:
		print("BUDGET day=",day," cash=",journal.cash," gap=",EstateBusiness.funding_gap()," auction=",journal.stats.auction_cash," counter=",journal.stats.counter_income-journal.stats.counter_spend," loot=",journal.stats.loot_sales," invested=",journal.stats.upgrades)
	var route := "crypt" if day%5==0 and GameState.departure_quote("crypt").ok else "shallow"
	var fare := int(GameState.departure_quote(route).fee)
	home.departure_modal.open_modal()
	if day%30==0 and not reenter:
		var profit := maxi(0,int(journal.profit))
		var base := (1500 if day==30 else 3500)-int(journal.freight)
		var tax := base+(mini(profit,5000)*15+clampi(profit-5000,0,10000)*22+maxi(profit-15000,0)*28)/100
		verify(EstateBusiness.tax_due_today() and EstateBusiness.tax()==tax,"progressive tax matches seasonal trade ledger")
		var payment := mini(int(journal.cash)-fare,tax+int(journal.arrears))
		journal.arrears += tax-payment
		if journal.arrears>0 and journal.deadline==0: journal.deadline = day+5
		elif journal.arrears==0:
			journal.deadline = 0
			journal.penalty_total = 0
		journal.stats.tax_cash += payment
		journal.stats.taxes.append({"day":day,"bill":tax,"paid":payment,"profit":journal.profit})
		journal.cash -= payment
		journal.profit = 0
		journal.freight = 0
	elif reenter: verify(not EstateBusiness.tax_due_today(),"re-enter after abandoning cannot issue another tax bill")
	if stopping: return
	home.launch_night_raid(460541+day,route)
	raid = await _wait_scene(MINE)
	if raid==null: return get_tree().quit(1)
	journal.cash -= fare
	journal.stats.travel_fees += fare
	_check_books("deployment")
	if day == 30 and not reenter and profile == "credit":
		# Model an existing delinquent save from before foreclosure was introduced.
		GameState.business.erase("foreclosure_armed")
		verify(SaveSystem.save_game(), "Write the legacy debt fixture")
	var departure := _fingerprint()
	# Read the checkpoint itself: exploration may already have revealed map/codex entries.
	if day==30 and not reenter:
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.save_path))
		for key in departure: departure[key] = saved[key]
	var pickup := _loot()
	if stopping: return
	if day==30 and not reenter:
		# Abandon the trip through Pause / Quit. The save must still be the paid departure.
		_persist("abandon",departure,raid.pause_modal)
		return
	for id in pickup:
		_adjust(journal.stock,id,int(pickup[id]))
		journal.stats.recovered_units += int(pickup[id])
	# Once the modern tax notice is active, walk to the free hatch and save the rail fare.
	var paid := day%4==0 and GameState.gold>=120 and not (profile=="grace" and int(journal.arrears)>0)
	var exit: Dictionary = {}
	for candidate: Dictionary in raid.extractions:
		if (candidate.id=="ext_rail" if paid else candidate.kind=="free_hatch"):
			exit = candidate
			break
	verify(not exit.is_empty(),"accessible exit")
	if stopping: return
	raid.player.position = exit.pos
	raid._try_interact_in_raid()
	verify(exit.active,"exit countdown started")
	if stopping: return
	raid._update_extractions_and_prompts(float(exit.duration)+0.5)
	var exit_fee := int(exit.get("fare",0)) if paid else 0
	journal.cash -= exit_fee
	journal.stats.travel_fees += exit_fee
	if paid: journal.stats.paid_exits += 1
	journal.stats.raids += 1
	journal.day += 1
	if journal.arrears>0 and int(journal.day)>int(journal.deadline) and profile=="credit":
		var penalty := mini(1500-int(journal.penalty_total),clampi((int(journal.arrears)*5+99)/100,10,250))
		journal.arrears += penalty
		journal.penalty_total += penalty
		journal.stats.penalties += penalty
		journal.stats.overdue_days += 1
	home = await _wait_scene(HOME)
	if home==null: return get_tree().quit(1)
	var slip := GameState.last_raid_report
	verify(home.report_modal.visible and slip.extracted and int(slip.day_completed)==day,"returned with the right day's receipt")
	verify(int(slip.entry_fee)==fare and int(slip.exit_fee)==exit_fee,"ticket and cart match the cash journal")
	var listed := {}
	for entry: Dictionary in slip.finds: _adjust(listed,entry.id,int(entry.qty))
	verify(listed==pickup,"return receipt quantities %s vs chest pickups %s" % [listed,pickup])
	var credit := 0
	var sales := int(journal.stats.net_hammers + journal.stats.counter_income + journal.stats.loot_sales)
	if day>=31 and day<60:
		verify(EstateBusiness.trade_receipts()==sales,"sales exclude expenses, bounties and entry fees")
		verify(EstateBusiness.freight_progress()==sales-int(journal.recovered),"freight excludes realized principal")
	var first_eligible := day>=2 and day<30 and int(journal.profit)<3500
	var second_eligible := day>=31 and day<60
	if first_eligible or second_eligible:
		for id: String in pickup:
			if (id.begins_with("ore_") or id.begins_with("find_")) and ItemDB.get_item_rarity(id)<=2:
				credit += 20 if first_eligible else 40
		credit = mini((600 if first_eligible else EstateBusiness.second_cap(GameState.business.last_accounts))-int(journal.freight),mini(40 if first_eligible else 120,credit))
	journal.freight += credit
	verify(int(slip.get("freight_earned",0))==credit and EstateBusiness.freight_credit()==int(journal.freight),"seasonal freight credit from distinct recovered goods")
	_check_books("return")
	if stopping: return
	if profile=="light" and int(journal.day)==36:
		verify(EstateBusiness.is_foreclosed() and journal.arrears>0 and SaveSystem.can_retry_tax(30),"Two-stack shortfall triggers recoverable foreclosure, not a late fee")
		if not stopping: _persist("foreclosed",_fingerprint())
		return
	if day%10==0: print("NIGHT %d | wallet %d | taxes %s" % [day,journal.cash,journal.stats.taxes])
	if day==60: _persist("receipt",_fingerprint())



# Prefer the best public shop quote when cash and 60% collateral cannot cover
# the bill. Use the same overinvestment and day-35 deadline as the old route.
func _sell_before_foreclosure() -> void:
	var sold := 0
	while not stopping:
		var available := int(journal.cash)
		var margin := 0
		var offer := {}
		var selected: ItemInstance
		for stack in EstateBusiness.collateral():
			var credit := maxi(1,stack.unit_value()*stack.count*60/100)
			available += credit
			for merchant in ["furniture","alchemy","smith"]:
				var quote := EstateBuyback.quote(merchant,EstateBuyback.WAREHOUSE,stack.uid)
				if int(quote.get("gold",0))-credit>margin and int(quote.gold)+int(journal.cash)<int(journal.arrears):
					offer = quote
					selected = stack
					margin = int(quote.gold)-credit
		if available>=int(journal.arrears) or offer.is_empty(): break
		var cost := selected.trade_basis()
		verify(EstateBuyback.settle(offer).ok,"sell at the counter before pledging the remaining stacks")
		if stopping: return
		_adjust(journal.stock,selected.def_id,-selected.count)
		journal.cash += int(offer.gold)
		journal.stats.loot_sales += int(offer.gold)
		journal.profit += int(offer.gold)-cost
		journal.recovered += mini(offer.gold,cost)
		journal.basis -= cost
		_check_books("grace day sale")
		sold += int(offer.gold)
	print("GRACE SALE | day ",journal.day," | sale ",sold," | cash ",journal.cash," | due ",journal.arrears)


# The account desk submits one physical stack per click, spending available cash first.
func _repay() -> void:
	var items := EstateBusiness.collateral()
	items.sort_custom(func(a,b): return a.unit_value()*a.count > b.unit_value()*b.count)
	# Deliberately make a single small collateral payment on the old contract.
	# The modern estate, by contrast, uses all available stacks to stay open.
	if profile=="credit": items.reverse()
	var due_before := int(journal.arrears)
	while journal.arrears>0:
		var cash := mini(int(journal.cash),int(journal.arrears))
		var remaining := int(journal.arrears)-cash
		var selected := []
		if remaining>0 and not items.is_empty():
			var item: ItemInstance = items.pop_front()
			var credit := maxi(1,item.unit_value()*item.count*60/100)
			remaining -= credit
			journal.stats.collateral += credit
			journal.basis -= item.trade_basis()
			_adjust(journal.stock,item.def_id,-item.count)
			selected.append(item.uid)
		elif cash==0: break
		var change := maxi(0,-remaining)
		journal.cash += change-cash
		journal.stats.tax_cash += cash
		journal.stats.tax_change += change
		journal.arrears = maxi(0,remaining)
		if journal.arrears==0:
			journal.deadline = 0
			journal.penalty_total = 0
		var previous := GameState.to_save_dict()
		var error := EstateBusiness.apply_tax(selected,GameState.gold,false)
		verify(error.is_empty() and EstateBusiness.receipt(previous,"").is_empty(),"redeem tax collateral")
		_check_books("tax repayment")
		if stopping: return
		if profile=="credit": break
	print("REPAYMENT | day ",journal.day," | due ",due_before," | remaining ",journal.arrears," | change ",journal.stats.tax_change)


func _loot() -> Dictionary:
	var picked := {}
	# Use actual generated chest stacks; accelerate the identification timer and walking only.
	var sites := raid.chests.duplicate()
	# Pick conspicuous rooms, not hidden contents. Keep the two-stack route
	# as an independent insolvency check after the trade rebalance.
	if profile!="light":
		sites.sort_custom(func(a,b): return int(a.cat in ["special","high"]) > int(b.cat in ["special","high"]))
	var target_stacks := 2 if profile=="light" else 4
	for chest: Dictionary in sites:
		if chest.locked or chest.container.items.is_empty(): continue
		raid.player.position = chest.pos+Vector2(0,14)
		var target := raid._nearby_interaction(chest.pos)
		if target.kind!="chest" or target.data.container!=chest.container: continue
		raid._try_interact_in_raid()
		verify(raid.loot_modal.visible,"chest opened")
		if stopping: return {}
		for item: ItemInstance in chest.container.items.duplicate():
			if ItemDB.get_item(item.def_id).cat!="loot" or picked.has(item.def_id): continue
			var id := item.def_id
			var start := item.count
			var early: Dictionary = journal.stats.first_ten
			if journal.day<=10: early.examined+=1
			if not item.searched:
				raid.loot_modal._collect_item(item)
				raid.loot_modal._process(raid.loot_modal._search_dur+0.1)
			verify(item.searched,"identified real chest item")
			raid.loot_modal._collect_item(item)
			var left: ItemInstance = chest.container.get_by_uid(item.uid)
			var taken := start - (left.count if left!=null else 0)
			if taken>0:
				_adjust(picked,id,taken)
				if journal.day<=10:
					early.taken+=1
					_adjust(early.seen,id,1)
					var dims: Vector2i = item.get_size()
					early.cells.append(roundi(float(ItemDB.get_item(id).sell_value)*taken/(dims.x*dims.y)))
			if picked.size()>=target_stacks: break
		raid.loot_modal.close_modal()
		if picked.size()>=target_stacks: break
	verify(not picked.is_empty(),"at least one real stack recovered")
	return picked


func _return_goods() -> void:
	var slip := GameState.last_raid_report
	var before := int(journal.cash)
	if int(slip.day_completed)%3!=0:
		var basket_cost := 0
		for line: Dictionary in slip.finds:
			var it := GameState.backpack.get_by_uid(int(line.uid))
			if it==null or int(line.remaining)==0: continue
			var price := GameState.loot_buyback_price(it.def_id,"smith")
			if price<0: continue
			var qty := int(line.remaining)
			var cost := it.cost_for(qty)
			journal.cash += qty*price
			journal.profit += qty*price-cost
			basket_cost+=cost
			journal.basis -= cost
			_adjust(journal.stock,it.def_id,-qty)
		home.report_modal._sell.pressed.emit()
		home.report_modal.get_node("SaleConfirmation")._sell.pressed.emit()
		journal.stats.loot_sales += int(journal.cash)-before
		journal.recovered+=mini(int(journal.cash)-before,basket_cost)
		_check_books("return sale")
	if not home.report_modal._store.disabled: home.report_modal._store.pressed.emit()
	home.report_modal.close_modal()
	verify(not home.report_modal.visible and GameState.last_raid_report.is_empty(),"return slip acknowledged")
