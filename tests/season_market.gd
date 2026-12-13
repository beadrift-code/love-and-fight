extends RefCounted
## A paid, repeatable market route for both seasons. The strategy reads the
## counter's hints, marked catalogue and paid estimate, never the sealed value.
const Card := preload("res://scripts/ui/counter_item_card.gd")
var sim: Node
var clock: bool
var cross_layer: bool
var expert: bool


func _init(runner: Node, route: String, skilled: bool) -> void:
	sim = runner
	clock = route!="trade"
	cross_layer = route=="deep"
	expert = skilled


func pending() -> bool:
	return clock and EstateBusiness.level("clock")==0 and GameState.day<28


func start_day() -> void:
	sim.daily.market = {"visits":0,"inspected":0,"orders":[],"sales":[],"assessed":0}
	if pending() and GameState.day>=(4 if expert else 7):
		var price := EstateBusiness.upgrade_price("clock",0)
		var copper := GameState.count_all_owned("ore_copper")
		if copper>=2 and GameState.gold>=price+300:
			EstateBusiness.upgrade("clock")
			sim.verify(EstateBusiness.level("clock")==1 and GameState.count_all_owned("ore_copper")==copper-2,"clock costs and ore")
			sim._book("clock",-price)
			sim._check_disk("clock")
	var event_day := EstateBusiness.commission_day()
	if event_day>0:
		sim.daily.market.event_day=event_day
		sim.daily.market.part=EstateBusiness.exhibit(event_day).part


func _held(id: String) -> int:
	var count := 0
	for item in EstateBusiness.lots():
		if item.def_id==id and item.for_auction: count+=item.count
	return count


func reserve(id: String) -> bool:
	return (id=="ore_copper" and pending()) or EstateBusiness.keep_component(id)


func search_source() -> String:
	var day := EstateBusiness.commission_day()
	if day<=GameState.day: return ""
	var job := EstateBusiness.exhibit(day)
	if EstateBusiness.has_material(job.part) or not EstateBusiness.keep_component(job.part): return ""
	return job.source


func trade() -> void:
	var event_day := EstateBusiness.commission_day()
	var job := EstateBusiness.exhibit(event_day) if event_day>0 else {}
	var attempts := EstateBusiness.VISITS_PER_DAY if expert else (7 if GameState.day%3==0 else 3)
	var bought := 0
	for n in attempts:
		var v := EstateBusiness.visitor()
		if v.done or sim.stopping: break
		sim.daily.market.visits+=1
		if int(v.who)!=5:
			if v.get("rival",false): sim.daily.market.rivals=int(sim.daily.market.get("rivals",0))+1
			var need := not job.is_empty() and EstateBusiness.has_material(job.part) and not EstateBusiness.has_material(job.mate)
			if bought<(3 if expert else 1) or need:
				if _consider(v,job if need else {},bought<(3 if expert else 1)):
					bought+=1
		if not v.done: sim.verify(EstateBusiness.visit_action("pass").is_empty(),"pass")
		if n+1<attempts: sim.verify(EstateBusiness.next_visitor().is_empty(),"next at counter")
	if job.is_empty() or not EstateBusiness.has_material(job.part) or not EstateBusiness.has_material(job.mate): return
	if GameState.gold<int(job.price)+160: return
	var before := _held(job.output)
	sim.verify(EstateBusiness.restore_curio(event_day).is_empty(),"clock restoration")
	sim._book("restoration",-int(job.price))
	sim.verify(_held(job.output)==before+1,"commission delivered")
	if GameState.home_parcels.any(func(o):return o.def_id==job.output and o.for_auction): sim.daily.market.mailed=true
	sim.daily.market.restored=job.output
	sim._check_disk("after restoration")


# A veteran can recognise a unique three-mark signature. Ambiguous
# identifications fall back to the same fallible opinion as the player.
func _recognise(clues: Array) -> String:
	var match_id := ""
	for key: String in Card.IDS:
		if not EstateBusiness.possible_parcel(key,GameState.day): continue
		if Card.MARKS[Card.IDS.find(key)]!=clues: continue
		if not match_id.is_empty(): return ""
		match_id=key
	return match_id


func _consider(v: Dictionary, need: Dictionary, allow_resale: bool) -> bool:
	var initial := int(v.offer)
	var ceiling := mini(GameState.gold-200,GameState.gold/(3 if expert else 5))
	if initial>ceiling*1.4 or ceiling<=0: return false
	var clues := []
	for mark in 2:
		sim.verify(EstateBusiness.inspect_mark(v.id,v.opinion_seed,mark).is_empty(),"physical mark")
	sim.daily.market.inspected+=1
	# The second mark explicitly shows a clock pattern in AuctionModal._insight.
	var fits := not need.is_empty() and EstateBusiness.keep_component(v.id)
	if fits:
		var outline := Card.observed_clue(v.id,0,2,v.wear)
		fits = outline==Card.observed_clue(need.mate,0,2,v.wear)
	if not fits and not allow_resale: return false
	var guess := ""
	var confident := false
	var range_low := 0
	if not fits or str(v.get("reaction",""))!="您这么上心，得再算算。":
		sim.verify(EstateBusiness.inspect_mark(v.id,v.opinion_seed,2).is_empty(),"third mark")
		var opinion := Card.judge(v.id,v.found,v.opinion_seed)
		if expert:
			for mark in 3: clues.append(Card.observed_clue(v.id,mark,3,v.wear))
			guess=_recognise(clues)
			confident=not guess.is_empty()
		if guess.is_empty() and int(opinion.get("confidence",0))>=5:
			guess=str(opinion.get("id",""))
	if int(v.offer)>ceiling*1.2: return false
	var ask := maxi(1,roundi(int(v.offer)*(1-EstateBusiness.evidence_rate(v)*.01)))
	if ask>ceiling: return false
	if fits:
		if ask>int(ItemDB.get_item(need.output).sell_value)*.95-int(need.price): return false
	else:
		var estimate := 0 if guess.is_empty() else EstateBusiness.resale_value(guess,int(v.qty))
		if ask>=100 and not confident and estimate>ask*1.15:
			var fee := EstateBusiness.appraisal_fee(v.offer,2)
			sim.verify(EstateBusiness.appraise_parcel(2).is_empty(),"paid estimate")
			sim._book("assess",-fee)
			sim.daily.market.assessed+=1
			range_low=EstateBusiness.appraisal_range(v).x
			if range_low<=ask+fee: return false
		elif estimate<ask*(1.12 if confident else 1.35) or estimate-ask<(8 if expert else 14):
			return false
	if ask<int(v.offer): sim.verify(EstateBusiness.visit_action("evidence").is_empty() and int(v.offer)==ask,"evidence price")
	var credit := EstateBusiness.appraisal_credit(v,ask)
	sim.verify(EstateBusiness.parcel_bid(ask).is_empty() and v.accepted,"parcel transfer")
	# Payment and any rebate are atomic in the game. Journal them separately.
	sim.daily.rebate=int(sim.daily.get("rebate",0))+credit
	sim.wallet+=credit
	sim._book("counter",-ask)
	sim.daily.market.orders.append({"id":v.id,"qty":v.qty,"ask":initial,"paid":ask,
		"fit":fits,"estimate_low":range_low,"identified":confident,"prediction":guess})
	return true


func record_sale(item: ItemInstance, cash: int, at_hall: bool, sold := true, fee := 0) -> void:
	var special: bool = at_hall and item.def_id==EstateBusiness.exhibit(GameState.day).output and item.for_auction
	sim.daily.market.sales.append({"id":item.def_id,"sold":sold,"cash":cash,"auction":at_hall,
		"basis":item.trade_basis() if sold else 0,"qty":item.count,"special":special,"fee":fee,
		"rate":int(EstateBusiness.auction().get("commission_pct",5)) if at_hall else 0})
