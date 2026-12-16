extends Node
## Headless accounting regression. Set LAF_MARKET_SAMPLE=full for both assessment series.
const Card := preload("res://scripts/ui/counter_item_card.gd")
var failures := 0
var checks := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("TRADE | "+message)


func reset(d: int) -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.guide_state.story = {"stage":"done"}
	GameState.day = d
	GameState.gold = 2400
	GameState.patron_seed = 104729
	GameState.stash.clear()
	GameState.backpack.clear()


func _ready() -> void:
	SaveSystem.save_path = "user://market_%d.json" % OS.get_process_id()
	_floor()
	_lens()
	_net_sales()
	_competition()
	_overflow()
	_commission()
	for day in [6,9,12]: _journey(day)
	if OS.get_environment("LAF_MARKET_SAMPLE")=="full":
		_sample(40)
		_sample(512)
	else: _sample(8)
	SaveSystem.delete_save()
	print("MARKET CYCLE | ",checks," checks | ",failures," failures")
	get_tree().quit(1 if failures else 0)


func _floor() -> void:
	reset(12)
	var lot := ItemInstance.create("find_rail_regulator")
	GameState.stash.try_place_instance_auto(lot)
	expect(EstateBusiness.start_lot(lot,210).is_empty(),"escrow")
	var a := EstateBusiness.auction()
	a.caps=[750,0,0,0,0,0]
	expect(EstateBusiness.record_bid().is_empty() and EstateBusiness.next_bid(a).is_empty(),"one interested seat")
	expect(not EstateBusiness.close_session().is_empty(),"active lot cannot be closed")
	var legacy := a.duplicate(true)
	for key in ["live_floor","entry","rounds","tastes","trophy"]: legacy.erase(key)
	legacy.caps[1]=500
	expect(EstateBusiness.next_bid(legacy).is_empty(),"do not introduce a bid into a legacy decision")
	var reply := EstateBusiness.shill_bid(.10)
	expect(reply.ok and reply.get("protected",false) and not reply.accepted and a.active,"no self outbid and preserve standing offer")
	expect(SaveSystem.load_game(),"reload latest offer")
	a=EstateBusiness.auction()
	expect(not EstateBusiness.shill_bid(.10).ok and not EstateBusiness.shill_bid(.25).ok and EstateBusiness.last_real_bid(a).amount==210,"declined invitation survives reload")
	var gold := GameState.gold
	expect(EstateBusiness.settle_lot().is_empty() and GameState.gold==gold+199,"preserved offer pays once")
	var path := SaveSystem.save_path
	SaveSystem.save_path="user://absent_market_dir_%d/fail.json" % OS.get_process_id()
	expect(not EstateBusiness.close_session().is_empty() and not EstateBusiness.session_closed(EstateBusiness.auction()),"failed close rolls back")
	SaveSystem.save_path=path
	expect(EstateBusiness.close_session().is_empty() and SaveSystem.load_game(),"persist one-lot report")
	var book := EstateBusiness.auction_report()
	expect(book.complete and book.rows.size()==1 and book.estimate==238 and book.sold==1 and book.cash==GameState.gold-2400,"early report matches actual balance")
	expect(EstateBusiness.next_auction_day()==15 and not EstateBusiness.start_lot(lot,210).is_empty(),"closed room cannot reopen")
	reset(9)
	lot = ItemInstance.create("find_rail_regulator")
	GameState.stash.try_place_instance_auto(lot)
	expect(EstateBusiness.start_lot(lot,210).is_empty(),"second room")
	a = EstateBusiness.auction()
	a.caps = [700,700,0,0,0,0]
	var previous := -1
	for turn in 4:
		var bid := EstateBusiness.next_bid(a)
		if bid.is_empty(): break
		expect(bid.buyer!=previous and bid.amount<=a.wallets[bid.buyer],"unique active seat and sufficient purse")
		previous = bid.buyer
		expect(EstateBusiness.record_bid().is_empty(),"post autonomous bid")
	expect(EstateBusiness.shill_bid(.10).accepted and not EstateBusiness.shill_bid(.10).ok,"one protected invitation")
	expect(SaveSystem.load_game() and not EstateBusiness.can_invite(EstateBusiness.auction()),"invitation cannot refresh")
	expect(EstateBusiness.settle_lot().is_empty(),"close after invitation")


func _lens() -> void:
	reset(12)
	GameState.patron_seed=104729
	var v := EstateBusiness._make_visitor(2,1)
	for i in 2:
		expect(EstateBusiness.inspect_mark(v.id,v.opinion_seed,i).is_empty(),"genuine evidence")
	expect(EstateBusiness.visit_action("evidence").is_empty() and SaveSystem.load_game(),"lock price and reload")
	var balance := GameState.gold
	expect(not EstateBusiness.inspect_mark(v.id,v.opinion_seed,2).is_empty() and not EstateBusiness.appraise_parcel(2).is_empty(),"no third look or appraisal after locking")
	expect(GameState.gold==balance and EstateBusiness.visitor().found.size()==2,"no charge or leaked clue")
	reset(6)
	GameState.patron_seed=30*104729
	v=EstateBusiness.visitor()
	for i in 3:
		expect(EstateBusiness.visit_action("pass").is_empty() and EstateBusiness.next_visitor().is_empty(),"natural queue")
	v=EstateBusiness.visitor()
	expect(EstateBusiness.parcel_bid(v.offer).is_empty() and EstateBusiness.earmark(v).is_empty(),"hold a purchased piece")
	expect(SaveSystem.load_game(),"reload marked piece")
	var lots := EstateBusiness.delivery(EstateBusiness.visitor())
	expect(lots.size()==1 and lots[0].for_auction and lots[0].cost_basis==712,"hold identifies exact physical lot")
	if lots.is_empty(): return
	var held := lots[0]
	GameState.stash.remove_by_uid(held.uid)
	GameState.home_parcels.append(held)
	expect(EstateBusiness.delivery(EstateBusiness.visitor())==[held] and held in EstateBusiness.lots(),"full warehouse keeps reserved parcel available")
	expect(EstateBusiness.earmark(EstateBusiness.visitor()).is_empty() and held not in EstateBusiness.lots(),"release while on parcel shelf")
	expect(EstateBusiness.earmark(EstateBusiness.visitor()).is_empty() and held in EstateBusiness.lots(),"receipt can re-reserve an overflow parcel")
	GameState.home_parcels.erase(held)
	GameState.backpack.try_place_instance_auto(held)
	expect(not EstateBuyback.quote("smith",EstateBuyback.BACKPACK).stacks.has(held.uid),"bulk sale skips hold")
	expect(EstateBusiness.earmark(EstateBusiness.visitor()).is_empty() and not held.for_auction,"release hold")


func _journey(day: int) -> void:
	reset(day-1)
	GameState.business.facilities={"clock":1}
	var job := EstateBusiness.exhibit(day)
	var title: String = {"tools":"铁箍工具匣","strongbox":"砌墙壁橱","chapel":"祭坛献金匣"}[job.source]
	GameState.prepare_night_raid(88441)
	var world := RandomNumberGenerator.new()
	var loot := RandomNumberGenerator.new()
	world.seed=8499
	loot.seed=14237
	var mine := AbyssRaidScene.new()
	var bag := GridInventory.new(10,8)
	mine._stock_container(bag,world,loot,"high",title,1,1)
	expect(mine._clock_cached,"mine lead appears in correct type of cache")
	mine.free()
	var physical: ItemInstance
	for item in bag.items:
		if item.def_id==job.part: physical=item
	expect(physical!=null,"component is physically in chest")
	if physical==null: return
	bag.remove_by_uid(physical.uid)
	physical.searched=true
	GameState.backpack.try_place_instance_auto(physical)
	expect(not GameState.complete_raid_extraction("gate",0,0,60).is_empty() and GameState.day==day and SaveSystem.load_game(),"carry component through extraction")
	expect(EstateBusiness.has_material(job.part) and not EstateBuyback.quote("smith",EstateBuyback.BACKPACK).stacks.has(physical.uid),"work order excludes the component from bulk")
	var v := EstateBusiness.visitor()
	for i in 9:
		if v.id==job.mate and int(v.who)!=5: break
		expect(EstateBusiness.visit_action("pass").is_empty() and EstateBusiness.next_visitor().is_empty(),"queue to match")
		v=EstateBusiness.visitor()
	expect(v.id==job.mate and Card.IDS.has(v.id),"same-series fitting available at desk")
	expect(not EstateBusiness.can_restore_delivery(v),"no shortcut before purchase")
	var paid := int(v.offer)
	expect(EstateBusiness.parcel_bid(paid).is_empty(),"buy second piece")
	expect(EstateBusiness.can_restore_delivery(v),"counter points to the active work order")
	physical=GameState.backpack.get_by_uid(physical.uid)
	physical.for_auction=true
	expect(not EstateBusiness.can_restore_delivery(v),"earmarked components cannot be spent")
	physical.for_auction=false
	var gold := GameState.gold
	var path := SaveSystem.save_path
	SaveSystem.save_path = "user://absent_market_dir_%d/fail.json" % OS.get_process_id()
	expect(not EstateBusiness.restore_curio(day).is_empty(),"restore write failed")
	SaveSystem.save_path=path
	expect(GameState.gold==gold and EstateBusiness.has_material(job.part) and EstateBusiness.has_material(job.mate),"rollback materials and cash")
	expect(EstateBusiness.restore_curio(day).is_empty() and SaveSystem.load_game(),"restore and reload")
	expect(not EstateBusiness.can_restore_delivery(EstateBusiness.visitor()),"no repeated shortcut after restoration")
	expect(not EstateBusiness.restore_curio(day).is_empty() and GameState.gold==gold-int(job.price),"one commission per event")
	var items := EstateBusiness.lots()
	expect(not items.is_empty() and items[0].def_id==job.output and items[0].for_auction,"restored item is first on shelf")
	if items.is_empty(): return
	var piece := items[0]
	expect(piece.trade_basis()==paid+int(job.price) and not EstateBusiness.has_material(job.mate),"purchase and fee capitalized once")
	expect(EstateBusiness.start_lot(piece,EstateBusiness.valuation(piece)).is_empty(),"restored lot")
	var lot := EstateBusiness.auction()
	for seat in job.seats:
		expect(lot.tastes.has(seat) and int(lot.caps[seat])<=int(lot.wallets[seat]),"collector interest remains wallet limited")
	for i in 4:
		if EstateBusiness.next_bid(lot).is_empty(): break
		expect(EstateBusiness.record_bid().is_empty(),"collector bid")
	expect(lot.bids.size()>=2 and EstateBusiness.settle_lot().is_empty() and EstateBusiness.close_session().is_empty(),"sale on announced date")
	var book := EstateBusiness.auction_report()
	expect(str(lot.result).ends_with("盈亏 "+GameState.format_money(book.profit)),"single lot profit includes opening charge")
	expect(book.basis==int(job.price)+paid and book.profit==GameState.gold-2400 and GameState.business.profit==book.profit,"no double charge to profit or tax")
	expect(SaveSystem.load_game() and EstateBusiness.next_auction_day()==day+3,"next event")


func _net_sales() -> void:
	for previous in [0,3000,4500,5400,7500,12000]:
		var baseline := {}
		for timing in [0,31,59,60]:
			reset(31)
			GameState.business.last_accounts={"商人回收":previous+600,"已售货成本":-600}
			var cap := EstateBusiness.freight_cap()
			expect(cap==maxi(0,3000-maxi(0,previous-3000)/60*40),"Closed ledger sets the whole allowance")
			for day in range(31,61):
				GameState.day=day
				if timing==0 or timing==day:
					EstateBusiness.post_sale(GameState.business,"商人回收",300 if timing==0 else 9000,50 if timing==0 else 1500)
				var report := {"day_completed":day,"extracted":true,"finds":[{"id":"ore_iron","qty":1},{"id":"ore_copper","qty":5},{"id":"find_binding_clasp","qty":1}]}
				EstateBusiness.stamp_freight(report)
				EstateBusiness.stamp_freight(report.duplicate(true))
				expect(EstateBusiness.freight_credit()==mini(cap,(day-30)*120),"Sale timing, duplicate settlement and tax day")
			var result := {"bill":EstateBusiness.tax(),"credit":EstateBusiness.freight_credit()}
			if timing==0: baseline=result
			else: expect(result==baseline,"No day-59 or tax-day hoarding premium")
	reset(55)
	GameState.business.merge({"last_accounts":{"商人回收":10000},"freight_day":54,"freight_credit":880},true)
	expect(EstateBusiness.freight_credit()==880,"Previously earned credit survives an upgrade")
	reset(31)
	var b := GameState.business
	b.closed_season=30
	b.last_accounts={"商人回收":4600,"已售货成本":-600,"委托赏金":200}
	expect(EstateBusiness.freight_progress()==4000,"old books recover the paid portion of sold stock")
	EstateBusiness.post_sale(b,"拍卖净收",1650,200)
	expect(EstateBusiness.trade_receipts()==6250 and EstateBusiness.freight_progress()==5450,"paid input does not consume support")
	EstateBusiness.post_sale(b,"访客求购",30,150)
	EstateBusiness.ledger(-400,"上门进货",false)
	expect(EstateBusiness.freight_progress()==5450,"loss and unsold purchases cannot refund the cutoff")
	var haul := [{"id":"ore_copper","qty":3}]
	EstateBusiness.stamp_freight({"day_completed":31,"extracted":true,"finds":haul})
	expect(EstateBusiness.freight_credit()==40 and SaveSystem.save_game() and SaveSystem.load_game(),"net cutoff and stamps persist")
	GameState.day=32
	EstateBusiness.post_sale(GameState.business,"商人回收",50,0)
	EstateBusiness.stamp_freight({"day_completed":32,"extracted":true,"finds":haul})
	expect(EstateBusiness.freight_progress()==5500 and EstateBusiness.freight_credit()==80,"crossing the former threshold cannot cancel stamps")
	var bad := GameState.to_save_dict()
	bad.business.freight_basis=-2
	expect(not SaveSystem.Schema.valid(bad),"malformed principal rejected")


func _competition() -> void:
	reset(14)
	var b := GameState.business
	b.desk_sales=[{"day":12,"paid":100},{"day":13,"paid":100},{"day":14,"paid":39}]
	expect(not EstateBusiness.busy_desk(),"low-volume buying remains unchanged")
	b.desk_sales[2].paid=40
	expect(EstateBusiness.busy_desk(),"three paid visits in a rolling three-day window")
	var both := [false,false]
	for n in range(1,40):
		GameState.patron_seed=104729*n
		var v := EstateBusiness._make_visitor(1,0)
		var rival: bool = v.get("rival",false)
		both[int(rival)]=true
		if rival and both[0]:
			var ask := int(v.offer)
			expect(SaveSystem.save_game() and SaveSystem.load_game(),"reload busy counter")
			expect(EstateBusiness.visitor().offer==ask and EstateBusiness.visitor().get("rival",false),"quote stays fixed")
			break
	expect(both.all(func(found): return found),"competition leaves private deals")
	var bad := GameState.to_save_dict()
	bad.business.desk_sales=[{"day":16,"paid":5}]
	expect(not SaveSystem.Schema.valid(bad),"no future purchase history")
	GameState.day=15
	expect(not EstateBusiness.busy_desk(),"rivals leave after quiet trading")
	reset(14)
	var v := EstateBusiness._make_visitor(1,0)
	expect(EstateBusiness.appraisal_range(v)==Vector2i.ZERO,"no free valuation")
	expect(EstateBusiness.appraise_parcel(2).is_empty(),"buy the estimate")
	var quoted := EstateBusiness.appraisal_range(v)
	expect(quoted.x<=int(v.appraised) and quoted.y>=int(v.appraised),"appraisal bounds")
	var path := SaveSystem.save_path
	SaveSystem.save_path="user://missing_clock_replay_%d/save.json" % OS.get_process_id()
	expect(not EstateBusiness.parcel_bid(v.offer).is_empty() and EstateBusiness.recent_buys().is_empty(),"failed purchase creates no traffic")
	SaveSystem.save_path=path
	expect(EstateBusiness.parcel_bid(EstateBusiness.visitor().offer).is_empty() and EstateBusiness.recent_buys().size()==1,"one purchase counts once")


func _overflow() -> void:
	reset(54)
	GameState.business.facilities={"clock":1}
	var job := EstateBusiness.exhibit(54)
	# Day 54 reproduces a packed warehouse. Freeing the materials in the
	# backpack cannot create a contiguous warehouse space.
	for slot in GameState.stash.cols*GameState.stash.rows:
		if not GameState.stash.try_place_instance_auto(ItemInstance.create("find_spur_gear",3)): break
	GameState.backpack.add_item_auto(job.part,1)
	GameState.backpack.add_item_auto(job.mate,1)
	expect(EstateBusiness.restore_curio(54).is_empty() and SaveSystem.load_game(),"repair despite full storage")
	var items := EstateBusiness.lots()
	expect(items.size()==1 and not GameState.home_parcels.is_empty() and items[0] in GameState.home_parcels,"marked parcel listed directly")
	if items.is_empty(): return
	var uid := items[0].uid
	var path := SaveSystem.save_path
	SaveSystem.save_path="user://missing_parcel_sale_%d/save.json" % OS.get_process_id()
	expect(not EstateBusiness.start_lot(items[0],300).is_empty() and EstateBusiness.lots().size()==1,"failed opening returns parcel")
	SaveSystem.save_path=path
	expect(EstateBusiness.start_lot(EstateBusiness.lots()[0],99999).is_empty() and SaveSystem.load_game(),"escrow mailed item")
	expect(GameState.home_parcels.is_empty() and EstateBusiness.lots().is_empty(),"no simultaneous collection")
	expect(EstateBusiness.settle_lot().is_empty() and SaveSystem.load_game(),"unsold parcel returned")
	items=EstateBusiness.lots()
	expect(items.size()==1 and items[0].uid==uid and items[0].trade_basis()==job.price,"only one retained copy with cost")
	if items.is_empty(): return
	expect(EstateBusiness.start_lot(items[0],EstateBusiness.valuation(items[0])).is_empty(),"relist returned item")
	while not EstateBusiness.next_bid(EstateBusiness.auction()).is_empty():
		if not EstateBusiness.record_bid().is_empty():
			expect(false,"bid for mailed item")
			return
	expect(EstateBusiness.settle_lot().is_empty() and SaveSystem.load_game(),"paid once and persisted")
	expect(EstateBusiness.auction().settlement.sold and GameState.home_parcels.is_empty() and EstateBusiness.lots().is_empty() and GameState.collect_home_parcels()==0,"buyer exclusively owns the piece")


func _commission() -> void:
	reset(12)
	expect(EstateBusiness.commission_due({},101)==6,"standing offer from an older save")
	# A pass, a paid piece, a mined twin, a repair and a repeat sale.
	for index in 5:
		var item := ItemInstance.create("find_escapement_model" if index==3 else "find_choir_fork")
		item.cost_basis = [50,50,0,85,50][index]
		item.for_auction = index==1 or index==3
		var rate := 15 if index==4 else 5
		expect(GameState.stash.try_place_instance_auto(item),"store lot %d" % index)
		expect(EstateBusiness.commission_percent(item)==rate,"show fee before opening %d" % index)
		if not EstateBusiness.start_lot(item,99999 if index==0 else EstateBusiness.valuation(item)).is_empty():
			expect(false,"open lot %d" % index)
			return
		if index==4: expect(SaveSystem.load_game(),"resume repeated consignment")
		var a := EstateBusiness.auction()
		expect(a.commission_pct==rate,"lock fee at opening")
		if index>0:
			# One seat makes the exact rounding independent of auction RNG.
			a.entry.fill(0)
			a.caps.fill(0)
			a.entry[0]=2000
			a.caps[0]=2000
			expect(EstateBusiness.record_bid().is_empty(),"one bid")
		expect(EstateBusiness.settle_lot().is_empty(),"hammer %d" % index)
		if not a.has("settlement"): return
		var row: Dictionary = a.settlement
		if index==0:
			expect(not row.sold,"unsold lot does not spend the first rate")
		else:
			var fee := (int(row.price)*rate+99)/100
			expect(row.sold and row.fee==fee and row.cash==row.price-fee,"fee and payout %d" % index)
	GameState.day=15
	var again := ItemInstance.create("find_choir_fork")
	again.cost_basis=80
	expect(EstateBusiness.commission_percent(again)==5,"new auction resets the rate")


func _sample(series: int) -> void:
	reset(3)
	var counts := {"sellers":0,"gold":0,"pair":0,"after_gold":0,"gold_again":0,"after_pair":0,"pair_again":0,"four":0,"bad_guess":0,"solo_win":0,"pair_win":0,"high":0,"bad_loss":0,"dry_first":0}
	var random := RandomNumberGenerator.new()
	random.seed=823624702
	for seed_index in range(1,series+1):
		GameState.patron_seed=random.randi_range(1,2147483646) if series==512 else 104729*seed_index
		var first_gold := 0
		for day in range(3,61):
			GameState.day=day
			GameState.business.facilities={"gate":int(day>30)}
			var who := EstateBusiness._visitor_who_for_day(day)
			var prev_gold := false
			var prev_pair := false
			var golds := 0
			for n in range(1,11):
				var v := EstateBusiness._make_visitor(n,who)
				if who!=5:
					var rare := ItemDB.get_item_rarity(v.id)==5
					var pair := int(v.qty)>1
					counts.sellers+=1
					counts.gold+=int(rare)
					counts.pair+=int(pair)
					golds+=int(rare)
					counts.after_gold+=int(prev_gold)
					counts.after_pair+=int(prev_pair)
					counts.gold_again+=int(prev_gold and rare)
					counts.pair_again+=int(prev_pair and pair)
					prev_gold=rare
					prev_pair=pair
					if series<=40:
						var guess := Card.judge(v.id,[0,1,2],v.opinion_seed)
						if guess.has("id") and not EstateBusiness.possible_parcel(guess.id,day): counts.bad_guess+=1
						if int(v.offer)>=EstateBusiness.HIGH_ASK:
							var margin := EstateBusiness.resale_value(v.id,v.qty)-int(v.offer)
							counts.high+=1
							counts.bad_loss+=int(margin<=-300)
							counts.solo_win+=int(not pair and margin>=300)
							counts.pair_win+=int(pair and margin>=300)
				else:
					prev_pair=false
					prev_gold=false
				who=EstateBusiness._next_visitor_who(n,who)
			counts.four+=int(golds>=4)
			if day<=30: first_gold+=golds
		counts.dry_first+=int(first_gold==0)
	expect(counts.bad_guess==0 and counts.gold_again*10<counts.after_gold and counts.pair_again*5<counts.after_pair,"adjacent sellers and legal appraisals")
	if series==512: expect(counts.sellers==248999 and counts.four<15 and counts.dry_first<50,"fixed assessment queue across the two seasons")
	if series==40: expect(counts.solo_win>0 and counts.pair_win>0 and counts.bad_loss>0,"opposing high-ask outcomes")
	print("QUEUE ",series," ",JSON.stringify(counts))
