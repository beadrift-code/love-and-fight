extends Node
## Integration scenarios for money, a searched curio, room keepsakes and the post-ending circuit.
const Journal := preload("res://scripts/ui/estate_journal.gd")
const Journey := preload("res://scripts/data/estate_journey.gd")
const Schema := preload("res://scripts/data/save_schema.gd")
var passed := 0
var failures := 0
var capture := OS.get_environment("LAF_STAGE_VIEW")


func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failures += 1
		push_error("ESTATE PROGRESSION | "+message)


func _ready() -> void:
	await get_tree().process_frame
	SaveSystem.save_path = "user://estate_progress_%d.json" % OS.get_process_id()
	_test_tax()
	_test_appraisals()
	await _test_freight()
	await _test_first_season_costs()
	await _test_second_season()
	await _test_reserve()
	await _test_high_asks()
	_test_asking_prices()
	_test_cache_stock()
	_altar_rewards()
	_all_residents()
	await _first_independent_run()
	_test_tour()
	_test_approach()
	SaveSystem.delete_save()
	print("ESTATE PROGRESSION | %d checks | %d failures" % [passed+failures,failures])
	AudioManager.quit_game(int(failures>0))


func snap(label: String) -> void:
	for i in 3: await get_tree().process_frame
	if capture.is_empty() or DisplayServer.get_name()=="headless": return
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture.path_join(label+".png"))


func reset_day(day: int) -> void:
	GameState.reset_new_game()
	GameState.day = day
	GameState.patron_seed = 7
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.guide_state.story = {"stage":"done"}


func _test_tax() -> void:
	for start in [0,4990,14990]:
		for legacy in [false,true]:
			reset_day(30)
			GameState.business.profit = start
			GameState.gold = EstateBusiness.current_tax_target()-140
			GameState.backpack.clear()
			var stack := ItemInstance.create("ore_copper",10)
			stack.cost_basis = 0 if start==0 else 55
			GameState.backpack.try_place_instance_auto(stack)
			var units := 10 if legacy or start==0 else 6
			GameState.last_raid_report = {"finds":[{"id":stack.def_id,"uid":stack.uid,"qty":units,"remaining":units}]}
			var offer := EstateBuyback.quote("smith",-1) if legacy else GameState.handle_return_finds(true)
			var sale := int(offer.get("gold",offer.get("coins",0)))
			var gap := EstateBusiness.funding_gap(sale,sale-int(offer.basis))
			check(offer.basis==stack.cost_for(units) and stack.count==10,"Quote is read-only and prorates cost")
			if legacy:
				check(EstateBuyback.settle(offer).ok,"Legacy settlement")
			else:
				check(GameState.handle_return_finds(true,true,offer).saved,"New settlement")
			check(gap==EstateBusiness.funding_gap() and SaveSystem.load_game() and EstateBusiness.funding_gap()==gap,"Same tax after save across rate bands")
			if start==0: check(sale==140 and gap==21,"The 140 copper sale adds 21 copper tax")


func _test_appraisals() -> void:
	for tier in [1,2]:
		var fee := 20 if tier==1 else 100
		for ask in [1,125,3000]:
			check(EstateBusiness.appraisal_fee(ask,tier)==fee,"Flat fee independent of ask")
		reset_day(18)
		var seller := EstateBusiness._make_visitor(1,0)
		GameState.gold=fee-1
		check(not EstateBusiness.appraise_parcel(tier).is_empty() and GameState.gold==fee-1 and not seller.has("expert") and EstateBusiness.gatehouse_book().is_empty(),"Insufficient funds leave no receipt")
		GameState.gold=fee
		check(EstateBusiness.appraise_parcel(tier).is_empty() and GameState.gold==0,"Exact appraisal balance")
		check(SaveSystem.load_game() and EstateBusiness.visit_action("pass").is_empty(),"Pass after appraisal and reload")
		var fees := EstateBusiness.gatehouse_book()
		check(fees.expert_fees==fee and fees.spent==fee and fees.loss==fee and GameState.gold==0,"Declining does not refund appraisal")
	check(EstateBusiness.appraisal_credit({"expert":2,"expert_fee":10,"creditable":true},125)==5,"Honor a previously paid quote")
	reset_day(18)
	GameState.gold=2500
	for seed_id in 400:
		GameState.patron_seed=seed_id+1
		var v := EstateBusiness._make_visitor(1,0)
		if v.qty!=2: continue
		v.offer=125
		var count := GameState.count_all_owned(v.id)
		check(EstateBusiness.appraise_parcel(2).is_empty() and GameState.gold==2400,"Appraisal receipt")
		check(SaveSystem.load_game() and EstateBusiness.parcel_bid(125).is_empty(),"Purchase after appraisal and reload")
		var book := EstateBusiness.gatehouse_book()
		check(GameState.gold==2275 and book.spent==225 and book.expert_fees==100 and book.bought==1,"One full appraisal per parcel on purchase")
		check(GameState.count_all_owned(v.id)==count+2 and book.stock_in==EstateBusiness.resale_value(v.id,2),"Both items delivered and credited")
		return
	check(false,"Missing paired consignment")


func _test_freight() -> void:
	reset_day(2)
	GameState.prepare_night_raid(522)
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("ore_iron",2)
	GameState.backpack.add_item_auto("ore_copper",6,false,true,true)
	GameState.backpack.add_item_auto("find_music_cylinder",1,false,true,true)
	var path := SaveSystem.save_path
	SaveSystem.save_path = path.path_join("invalid/save")
	GameState.complete_raid_extraction("竖井闸门",0,0,11)
	check(EstateBusiness.freight_credit()==0 and GameState.day==2,"Failed return grants no tax credit")
	SaveSystem.save_path = path
	var slip := GameState.retry_raid_settlement()
	check(int(slip.get("freight_earned",0))==20 and EstateBusiness.tax()==1480,"One new common type, not carried stock or rare goods")
	check(SaveSystem.load_game() and EstateBusiness.tax()==1480 and GameState.gold==450,"Credit saves without paying cash")
	var cargo := {"extracted":true,"day_completed":4,"finds":[{"id":"ore_iron","qty":2},{"id":"ore_iron","qty":3},{"id":"find_binding_clasp","qty":1},{"id":"ore_copper","qty":1}]}
	EstateBusiness.stamp_freight(GameState.last_raid_report)
	check(EstateBusiness.tax()==1480,"One stamp per successful night even after reload")
	var home: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(home)
	if not home.report_modal.visible: home.report_modal.open_modal()
	home.report_modal._finish_reveal()
	check(GameState.format_money(20) in home.report_modal._tax_progress.text,"Return slip shows the tax reduction")
	await snap("10-freight")
	home.report_modal.close_modal()
	home.workbench_modal.open_facility("")
	await snap("11-ledger")
	var line := home.workbench_modal.find_child("FreightSeals",true,false) as Label
	check(line!=null and line.is_visible_in_tree() and GameState.format_money(20) in line.text,"Account book shows the same earned credit")
	home.free()
	GameState.day = 4
	EstateBusiness.stamp_freight({"day_completed":4,"extracted":false,"finds":cargo.finds})
	check(EstateBusiness.tax()==1480,"No credit for failed trips")
	GameState.business.profit = 3500
	EstateBusiness.stamp_freight(cargo)
	check(EstateBusiness.freight_credit()==20 and EstateBusiness.tax()==2005,"Profit threshold preserves existing seals only")
	GameState.business.profit = 3499
	EstateBusiness.stamp_freight(cargo)
	check(EstateBusiness.freight_credit()==60,"At most two distinct kinds on a trip")
	EstateBusiness.stamp_freight({"day_completed":4,"extracted":true,"finds":cargo.finds})
	check(EstateBusiness.freight_credit()==60,"Replaying a claim from the same day grants nothing")
	var bad := GameState.to_save_dict()
	bad.business.freight_credit = 620
	check(not Schema.valid(bad),"Reject inflated credit")
	for day in range(5,30):
		GameState.day = day
		EstateBusiness.stamp_freight({"day_completed":day,"extracted":true,"finds":cargo.finds})
	check(EstateBusiness.freight_credit()==600 and EstateBusiness.tax()==1424,"Six-gold seasonal ceiling")
	GameState.day = 30
	GameState.gold = 1600
	var forecast := EstateBusiness.tax()
	check(EstateBusiness.apply_tax([],GameState.gold,true).is_empty() and GameState.gold==1600-forecast,"Tax receipt honors earned amount")
	check(SaveSystem.save_game() and SaveSystem.load_game() and EstateBusiness.freight_credit()==0 and EstateBusiness.current_tax_target()==3500,"No credit spills into season two")
	reset_day(29)
	EstateBusiness.stamp_freight({"day_completed":29,"extracted":true,"finds":cargo.finds})
	GameState.day = 30
	check(EstateBusiness.tax()==1460,"Last eligible trip posts before day thirty")


func _test_second_season() -> void:
	reset_day(31)
	GameState.business.closed_season = 30
	GameState.business.last_accounts = {"商人回收":5200,"拍卖净收":100,"访客求购":100,"护具维修":-1300}
	check(EstateBusiness.trade_receipts()==5400,"Only actual sales count towards the cutoff")
	var goods := [{"id":"ore_iron","qty":3},{"id":"ore_copper","qty":2},{"id":"find_binding_clasp","qty":1}]
	EstateBusiness.stamp_freight({"day_completed":31,"extracted":false,"finds":goods})
	check(EstateBusiness.freight_credit()==0,"Second season requires a safe return")
	GameState.prepare_night_raid(460572)
	GameState.backpack.clear()
	for item in goods: GameState.backpack.add_item_auto(item.id,item.qty,false,true,true)
	var path := SaveSystem.save_path
	SaveSystem.save_path = path.path_join("invalid/save")
	GameState.complete_raid_extraction("竖井闸门",0,0,11)
	check(GameState.day==31 and EstateBusiness.freight_credit()==0,"No credit for a failed save")
	SaveSystem.save_path = path
	var slip := GameState.retry_raid_settlement()
	check(int(slip.get("freight_earned",0))==120 and SaveSystem.load_game(),"Three new types on retry")
	EstateBusiness.stamp_freight(GameState.last_raid_report)
	check(GameState.gold==450 and EstateBusiness.current_tax_target()==3380,"Credit changes the second bill once, never cash")
	var bad := GameState.to_save_dict()
	bad.business.freight_credit=240
	check(not Schema.valid(bad),"Reject extra seals from one trip")
	var home: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(home)
	if not home.report_modal.visible: home.report_modal.open_modal()
	home.report_modal._finish_reveal()
	check(GameState.format_money(120) in home.report_modal._tax_progress.text,"Second-season credit visible on return")
	home.report_modal.close_modal()
	home.workbench_modal.open_facility("")
	var line := home.workbench_modal.find_child("FreightSeals",true,false) as Label
	check(line!=null and GameState.format_money(120) in line.text and GameState.format_money(1400) in line.text,"Second-season freight cap from closed accounts")
	await snap("14-second-ledger")
	home.workbench_modal.open_facility("workshop")
	await snap("15-upgrade")
	home.workbench_modal.open_tab(0)
	await snap("16-reforge")
	home.workbench_modal.close_modal()
	home.shop_modal.open_shop("smith")
	home.shop_modal._set_filter("ranged")
	home.shop_modal._select("wpn_mlock_t2_iron")
	var offer: Dictionary = home.shop_modal._offers.get("wpn_mlock_t2_iron",{})
	check(not offer.is_empty() and home.shop_modal._summary.visible and GameState.format_money(3380-450+int(offer.price)) in home.shop_modal._summary.text,"Shop previews the balance after upgrading")
	await snap("17-budget")
	home.shop_modal.close_modal()
	home.inv_modal.open_modal(true)
	check(home.inv_modal._expand_warning.visible,"Expansion has a visible tax preview")
	await snap("18-stash")
	home.free()
	var cost := GameState.reforge_cost(GameState.equip_slots.armor,false)
	var ore := GameState.count_all_owned("ore_iron")
	SaveSystem.save_path = path.path_join("invalid/save")
	var failed := GameState.reforge_gear(GameState.equip_slots.armor,false)
	SaveSystem.save_path = path
	check(not failed.ok and GameState.gold==450 and GameState.count_all_owned("ore_iron")==ore and not GameState.business.get("accounts",{}).has("装备重铸"),"Failed reforge restores expenses and materials")
	check(GameState.reforge_gear(GameState.equip_slots.armor,false).ok and SaveSystem.load_game(),"Paid reforge saved")
	check(GameState.gold==450-cost and GameState.business.accounts.get("装备重铸",0)==-cost and EstateBusiness.current_tax_target()==3380,"Cash expense posted once, not a tax deduction")
	EstateBusiness.ledger(100,"商人回收")
	EstateBusiness.stamp_freight({"day_completed":32,"extracted":true,"finds":goods})
	check(EstateBusiness.trade_receipts()==5500 and EstateBusiness.freight_credit()==240,"Selling today does not cancel second-season stamps")
	reset_day(31)
	for n in range(31,60):
		GameState.day=n
		EstateBusiness.stamp_freight({"day_completed":n,"extracted":true,"finds":goods})
	GameState.day=60
	GameState.gold=3500
	check(EstateBusiness.freight_credit()==3000 and EstateBusiness.tax()==500,"Second-season ceiling preserves a payable base")
	check(EstateBusiness.apply_tax([],GameState.gold,true).is_empty() and GameState.gold==3000,"Second-season settlement exact")
	GameState.day=61
	check(EstateBusiness.current_tax_target()==6000 and EstateBusiness.freight_credit()==0,"No second-season credit spills into the third")
	GameState.business.last_accounts={"商人回收":7700,"已售货成本":-700,"委托赏金":229}
	check(EstateBusiness.freight_cap()==2514,"Slope uses proceeds less sold basis plus bounties")
	EstateBusiness.stamp_freight({"day_completed":61,"extracted":false,"finds":goods})
	check(EstateBusiness.freight_credit()==0,"Failed return earns nothing")
	EstateBusiness.stamp_freight({"day_completed":61,"extracted":true,"finds":goods})
	EstateBusiness.stamp_freight({"day_completed":61,"extracted":true,"finds":goods})
	check(EstateBusiness.freight_credit()==160,"Third-season returning cargo credited at most once per day")
	var invalid := GameState.to_save_dict()
	invalid.business.freight_credit=240
	check(not Schema.valid(invalid),"Too many freight payments in one day")
	for n in range(62,90):
		GameState.day=n
		EstateBusiness.stamp_freight({"day_completed":n,"extracted":true,"finds":goods})
	check(EstateBusiness.freight_credit()==2514 and SaveSystem.save_game() and SaveSystem.load_game(),"Clipped last seal survives reload")
	check(EstateBusiness.current_tax_target()==3486,"Tax preview after clipped credit")
	GameState.day=90
	GameState.gold=4000
	check(EstateBusiness.apply_tax([],GameState.gold,true).is_empty() and GameState.gold==514,"Full third payment")
	check(EstateBusiness.freight_credit()==0 and EstateBusiness.current_tax_target()==1700,"Fourth bill starts without cargo credit")
	GameState.day=91
	EstateBusiness.stamp_freight({"day_completed":91,"extracted":true,"finds":goods})
	check(EstateBusiness.freight_cap()==0 and EstateBusiness.freight_credit()==0,"No new seals from day 91")
	var last := 1700
	var smooth := true
	for income in range(0,20001):
		var amount := EstateBusiness.tax(120,income)
		if amount<last or amount>last+1: smooth=false
		last=amount
	check(smooth,"No marginal tax cliff")
	check(EstateBusiness.tax(120,4000)==2300 and EstateBusiness.tax(120,5000)==2570,"Fourth tax taper")
	check(EstateBusiness.tax(120,17600)==7010 and EstateBusiness.tax(150,17600)==7010,"Fourth season upper bracket")
	for income in [0,3900,4000,4900,5000,14900,15000,17500,17600,50000]:
		check(EstateBusiness.tax(120,income+100)-EstateBusiness.tax(120,income)<=40,"At least 60% stays with the player")
	check(EstateBusiness.tax(120,-100)==1700,"Loss cannot create tax refund")
	check(EstateBusiness.third_cap({"拍卖净收":11000,"私人博物馆":-1200,"上门进货":-1200})==0,"Wealth cannot be hidden by purchases")


func _test_reserve() -> void:
	reset_day(2)
	var old := GameState.to_save_dict()
	old.erase("restock_unload")
	GameState.load_save_dict(old)
	check(not GameState.restock_unload,"Legacy saves stay refill-only")
	reset_day(2)
	for grid: GridInventory in [GameState.backpack,GameState.rig_inv,GameState.stash,GameState.safe_box,GameState.keychain]:
		grid.clear()
	var ammo := GameState.restock_item_id(GameState.RESTOCK_TARGETS[0])
	GameState.backpack.add_item_auto(ammo,30)
	GameState.backpack.items[0].cost_basis=90
	GameState.stash.add_item_auto("case_ammo")
	var box := GameState.stash.items[0].case_inventory()
	GameState.backpack.add_item_auto("pot_heal",3,true)
	GameState.rig_inv.issue_lockpicks(3)
	GameState.restock_targets.item_torch=0
	GameState.backpack.add_item_auto("item_torch",6)
	GameState.stash.add_item_auto("med_bandage",1)
	GameState.gold=500
	var uid := ItemInstance._next_uid
	var quote := GameState.restock_quote()
	check(quote.returned==12 and quote.stored==1 and quote.bought>0 and box.items.is_empty() and ItemInstance._next_uid==uid and GameState.backpack.count_def(ammo)==30,"Surplus preview uses copies, leaving the pack, case and item IDs unchanged")
	var bench := WorkbenchModal.new()
	add_child(bench)
	bench.open_tab(3)
	await snap("13-reserve")
	var toggle := bench.find_child("UnloadSurplus",true,false) as CheckBox
	check(toggle!=null and toggle.button_pressed and "12" in bench._stock_count.text,"Workbench shows surplus before confirming")
	if toggle!=null:
		toggle.button_pressed=false
		check(not GameState.restock_unload and GameState.restock_quote().returned==0 and box.items.is_empty(),"Refill only keeps the pack intact")
		toggle.button_pressed=true
		bench._restock_button.pressed.emit()
		check(GameState.gold==500-quote.cost and box.count_def(ammo)==12 and GameState.backpack.count_def(ammo)==18,"Only necessary purchases are charged and surplus goes into its own case")
		if not box.items.is_empty():
			check(box.items[0].cost_basis==36 and GameState.backpack.items[0].cost_basis==54,"Surplus split retains the full purchase basis")
		check(GameState.count_carried_item("pot_heal")==3 and GameState.count_carried_item("item_lockpick")==3 and GameState.count_carried_item("item_torch")==6,"Keep insured, issued and zero-target supplies")
		check(not GameState.restock_quote().ok and SaveSystem.save_game() and SaveSystem.load_game() and GameState.restock_unload and GameState.count_all_owned(ammo)==30,"No second charge or lost stock after reload")
	bench.free()
	# Block new stacks but leave exactly two slots in an existing stack.
	var storage := GridInventory.new(4,4,true)
	var bag := GridInventory.new()
	storage.add_item_auto(ammo,storage._get_max_stack(ammo)-2)
	storage.reserved_return=Rect2i(0,0,4,4)
	bag.add_item_auto(ammo,30)
	var entries: Array[Dictionary] = [{"id":ammo,"want":18}]
	var moved := GameState._stow_surplus(entries,storage,GridInventory.new(),bag)
	check(moved.returned==2 and moved.kept==10 and bag.count_def(ammo)==28,"Partial stack stores only what fits")
	var full := GameState._stow_surplus(entries,storage,GridInventory.new(),bag)
	check(full.returned==0 and full.kept==10 and bag.count_def(ammo)==28,"A full warehouse never discards the excess")


func _test_first_season_costs() -> void:
	reset_day(2)
	var ammo := GameState.RESTOCK_TARGETS[0]
	var ammo_id := GameState.restock_item_id(ammo)
	check(GameState.restock_amount(ammo)==18,"Compact first-season ammunition reserve")
	for kind in ["ammo_silver_ap","ammo_abyss_tungsten"]:
		var special := {"id":kind,"want":60}
		var reserve := GameState.restock_amount(special)
		check(reserve>0 and reserve*int(ItemDB.get_item(kind).price)<=60,"Expensive reward cannot cause a full-box default purchase")
		GameState.restock_targets[kind]=25
		check(GameState.restock_amount(special)==25,"An explicit premium supply target takes priority")
		GameState.restock_targets.erase(kind)
	GameState.restock_targets[ammo_id]=0
	check(GameState.restock_amount(ammo)==0,"Explicit zero is never replaced by the preset")
	GameState.restock_targets.erase(ammo_id)
	var coat: ItemInstance = GameState.equip_slots.armor
	coat.durability-=25.0
	GameState.business.profit=3500
	var full := GameState.get_repair_all_cost()
	GameState.business.profit=3499
	var half := GameState.get_repair_all_cost()
	check(full>0 and half==(full+1)/2,"Insured starter discount only below the first-season cap")
	coat.insured=false
	check(GameState.get_repair_all_cost()==full,"Uninsured armor is not eligible")
	coat.insured=true
	var before := GameState.gold
	check(GameState.repair_all_equipped().ok and GameState.gold==before-half and coat.cost_basis==half,"Repair adds only the paid cost to resale basis")
	GameState.day=31
	coat.durability-=25.0
	check(GameState.get_repair_all_cost()==full and GameState.restock_amount(ammo)==24,"Second season pays standard repair but carries a moderate reserve")
	GameState.day=61
	check(GameState.restock_amount(ammo)==60 and GameState.restock_amount({"id":"ammo_silver_ap","want":60})==6,"Standard load after the second season without a premium purchase spike")
	GameState.business.arrears=1
	check(GameState.restock_amount(ammo)==24,"Keep the intermediate preset through grace")
	reset_day(5)
	GameState._roll_daily_quests()
	GameState.prepare_night_raid(460546)
	GameState.record_quest_progress("open_containers",3)
	GameState.record_quest_progress("kill_mobs",4)
	GameState.backpack.add_item_auto("ore_copper",3,false,true,true)
	GameState.complete_raid_extraction("竖井闸门",4,0,30)
	check(SaveSystem.load_game() and GameState.ready_bounties().size()==2 and GameState.active_quests.back().qtype=="delivery","Two bounties survive return and save, delivery stays separate")
	var board := RaidReportModal.new()
	add_child(board)
	board.open_modal()
	board._finish_reveal()
	var claim := board.find_child("CollectBounty",true,false) as Button
	check(claim!=null and claim.is_visible_in_tree() and GameState.format_money(380) in claim.text,"Claim actual bounties on the return slip")
	if claim!=null:
		await snap("12-bounty")
		var path := SaveSystem.save_path
		var cash := GameState.gold
		var stock := GameState.count_all_owned("ammo_silver_ap")
		var keys := GameState.count_all_owned("key_dungeon_gold")
		SaveSystem.save_path=path.path_join("invalid/save")
		claim.pressed.emit()
		SaveSystem.save_path=path
		check(not claim.disabled and GameState.ready_bounties().size()==2 and GameState.gold==cash and GameState.count_all_owned("ammo_silver_ap")==stock and GameState.count_all_owned("key_dungeon_gold")==keys,"Save failure restores both rewards")
		claim.pressed.emit()
		check(claim.disabled and SaveSystem.load_game() and GameState.gold==cash+380 and GameState.count_all_owned("ammo_silver_ap")==stock+12 and GameState.count_all_owned("key_dungeon_gold")==keys+1,"Claim pays once, including both physical rewards")
		check(not GameState.claim_return_bounties().ok and not GameState.claim_quest_reward(0).ok and GameState.gold==cash+380,"No second collection at workbench")
	board.free()
	reset_day(5)
	GameState._roll_daily_quests()
	GameState.prepare_night_raid(460546)
	GameState.record_quest_progress("open_containers",3)
	GameState.fail_raid_death("test",0,0,10)
	check(GameState.ready_bounties().is_empty(),"Failed outing cannot mint a new bounty")


func _test_high_asks() -> void:
	# Two real queues. The same asking price and number of pieces should never
	# disclose the outcome. Verify the actual merchant receipts, not list values.
	for sample in [[1,12,2,"find_first_rail_spike","alchemy",1059,736,2],[7,27,3,"find_porter_badge","alchemy",20,736,2],
			[30,6,4,"find_charter_engine_model","alchemy",1074,712,1],[35,21,8,"find_bottle_ticket","smith",6,712,1]]:
		var ask := int(sample[6])
		var count := int(sample[7])
		reset_day(sample[1])
		GameState.patron_seed = 104729*int(sample[0])
		GameState.gold = 2500
		GameState.stash.clear()
		for n in range(1,int(sample[2])):
			check(EstateBusiness.visit_action("pass").is_empty() and EstateBusiness.next_visitor().is_empty(),"Reach the next seller without trading")
		var guest := EstateBusiness.visitor()
		var id: String = sample[3]
		check(guest.id==id and guest.offer==ask and guest.qty==count,"Matched high asking prices with different contents")
		if guest.id!=id: continue
		var counter := AuctionModal.new()
		counter.gatehouse = true
		add_child(counter)
		counter.open_modal()
		check(not counter._card.revealed and not counter._props.aside.contains("×2"),"Sealed bundles hide the count")
		counter._toggle_observation()
		for mark in 2:
			check(EstateBusiness.inspect_mark(id,guest.opinion_seed,mark).is_empty(),"Save marks on actual consignment")
		counter.close_modal()
		var previous: Dictionary = JSON.parse_string(JSON.stringify(guest))
		check(SaveSystem.load_game() and JSON.parse_string(JSON.stringify(EstateBusiness.visitor()))==previous,"High ask and its contents survive reopening")
		counter.open_modal()
		counter._toggle_observation()
		check(counter._props.aside.contains("×%d" % count) and counter._card.found.size()==2,"Two marks reveal only the piece count and normal clues")
		await snap("08-pair-"+id)
		counter._toggle_observation()
		counter._main.pressed.emit()
		var closed := EstateBusiness.visitor()
		var projected := int(closed.get("resale_at_sale",0))
		check(closed.accepted and projected==sample[5] and GameState.gold==2500-ask,"Pay the asking price exactly once")
		check((counter._board_title.text=="慧眼捡漏")==(projected>=ask+300),"Bargain verdict only after a large positive margin")
		await snap("09-result-"+id)
		counter.close_modal()
		counter.free()
		check(not EstateBusiness.parcel_bid(ask).is_empty(),"Cannot buy a revealed pair twice")
		var actual := 0
		for item: ItemInstance in GameState.stash.items.duplicate():
			if item.def_id!=id: continue
			var quote := EstateBuyback.quote(sample[4],EstateBuyback.WAREHOUSE,item.uid)
			var receipt := EstateBuyback.settle(quote)
			check(receipt.ok,"Sell the physical piece at the quoted counter")
			actual += int(receipt.get("gold",0))
		check(actual==projected and GameState.gold==2500-ask+actual,"Projected pair proceeds include standing and repeated sales")
		check(SaveSystem.load_game() and GameState.count_all_owned(id)==0 and int(GameState.business.profit)==actual-ask,"Sale cost, profit and units survive cold reload")
		check(EstateBusiness.gatehouse_book().stock_in==actual and EstateBusiness.visitor().resale_at_sale==actual,"Subsequent sales cannot rewrite the earlier receipt")


func _test_asking_prices() -> void:
	# Check the whole distribution, including the top bracket. Do not turn
	# profitable examples into a fixed chance or a guaranteed daily bargain.
	reset_day(3)
	var buckets := [[0,0,0,0],[0,0,0,0],[0,0,0,0]]
	var sellers := 0
	for seed_id in range(1,41):
		GameState.patron_seed = 104729*seed_id
		for day in range(3,31):
			GameState.day = day
			var who := EstateBusiness._visitor_who_for_day(day)
			for number in range(1,EstateBusiness.VISITS_PER_DAY+1):
				if who!=5:
					sellers += 1
					var v := EstateBusiness._make_visitor(number,who)
					var price := int(v.offer)
					if price>=600:
						var margin := EstateBusiness.resale_value(v.id,int(v.qty))-price
						var row: Array = buckets[0 if price<800 else (1 if price<=950 else 2)]
						row[0] += 1
						row[1] += int(margin>0)
						row[2] += int(margin>=300)
						row[3] += int(margin<=-300)
				who = EstateBusiness._next_visitor_who(number,who)
	for row in buckets:
		check(row[2]>0 and row[3]>row[1] and row[1]*4<row[0],"High offers include large wins and real downside at every price band")
	print("COUNTER PRICE MIX | ",sellers," sellers | total / profitable / gain 300+ / loss 300+ ",buckets)


func _test_cache_stock() -> void:
	reset_day(30)
	var mine := AbyssRaidScene.new()
	var world := RandomNumberGenerator.new()
	var loot := RandomNumberGenerator.new()
	# Compare identical caches on either side of the season boundary.
	for sample in [["shallow",2,7,true],["crypt",3,7,true],["crypt",2,7,false],["shallow",3,31,false],["abyss",3,7,false]]:
		GameState.raid_route = sample[0]
		var profile: int = sample[2]
		var title: String = MineContainerCatalog.PROFILES[profile][0]
		var totals := [0,0]
		var intact := 0
		for i in 96:
			var contents := [[],[]]
			for season in 2:
				GameState.day = 30+season
				world.seed = 460542+i
				loot.seed = 99381+i*7
				mine._local_finds.clear()
				var bag := GridInventory.new(10,8)
				mine._stock_container(bag,world,loot,"high",title,sample[1],sample[1],false,profile)
				for item in bag.items:
					var data := ItemDB.get_item(item.def_id)
					if data.cat!="loot": continue
					contents[season].append(item.def_id)
					totals[season] += int(data.sell_value)*item.count
			intact += int(contents[0]==contents[1])
		if sample[3]:
			check(totals[0]<totals[1] and intact>0 and intact<96,"Cross-layer caches still have occasional full payouts")
		else:
			check(intact==96,"Same-layer, guarded and abyss stock unchanged")
		print("CACHE STOCK | ",sample," | first / next ",totals," | intact ",intact)
	mine.free()


func _altar_rewards() -> void:
	reset_day(2)
	var mine := AbyssRaidScene.new()
	var world := RandomNumberGenerator.new()
	var loot := RandomNumberGenerator.new()
	var cores := 0
	var reds := 0
	var joint := 0
	var vault_reds := 0
	for i in 160:
		for outside in [true,false]:
			world.seed = 460542+i
			loot.seed = 99381+i*7
			var bag := GridInventory.new(8,5)
			var title := "封渊祭坛铁匣" if outside else "始祖密室宝箱"
			mine._stock_container(bag,world,loot,"boss_room",title,3,3)
			var red := bag.items.any(func(it): return ItemDB.get_item(it.def_id).cat=="loot" and ItemDB.get_item_rarity(it.def_id)==6)
			if outside:
				var core := bag.count_def("relic_abyss_core")>0
				cores += int(core)
				reds += int(red)
				joint += int(core and red)
			elif red: vault_reds += 1
	check(cores>0 and cores<160 and joint==0,"Outer altar has separate escape and sale rolls")
	check(reds>0 and reds<20 and vault_reds==160,"Rare outer jackpots, guarded vault still guaranteed")
	mine.free()


func _all_residents() -> void:
	reset_day(12)
	for gid: String in Journey.WISHES:
		var id: String = Journey.WISHES[gid][0]
		var gift := ItemInstance.create(id)
		check(GameState.stash.try_place_instance_auto(gift),"Place "+id)
		GameState.girls_state[gid].status="away"
		check(not Journey.dedicate(gid,gift.uid).is_empty() and GameState.stash.get_by_uid(gift.uid)==gift,"Away guest cannot receive "+id)
		GameState.girls_state[gid].status="visiting"
		check(not Journey.dedicate(gid,gift.uid+1).is_empty(),"Stale id blocked for "+gid)
		check(Journey.dedicate(gid,gift.uid).is_empty() and SaveSystem.load_game() and Journey.gifted(gid),"Persistent keepsake for "+gid)
	check(GameState.finale.keepsakes.size()==5,"Five personal keepsakes survive reload")


func _first_independent_run() -> void:
	reset_day(2)
	var old := GameState.to_save_dict()
	check(Schema.valid(old) and not old.finale.has("tour") and Journey.target()=="","Legacy campaign starts without a trail")
	check(Journey.follow("vivian").is_empty() and SaveSystem.load_game() and Journey.target()==GameState.Finale.SCORE,"Mark source and reload")
	check(GameState.begin_deployment("shallow",460542).ok,"Start second day")
	var raid := AbyssRaidScene.new()
	add_child(raid)
	var marked := raid.chests.filter(func(c): return c.get("guild",false))
	check(marked.size()==1,"One optional guild case")
	if marked.is_empty():
		raid.free()
		return
	var chest: Dictionary = marked[0]
	# Approach from the shelf rather than standing inside the coffer sprite.
	raid.player.position = chest.pos-Vector2(30,0)
	raid.cam.reset_smoothing()
	raid._refresh_survey(14)
	check(raid.map_overlay._full.pins.any(func(pin): return "商会封蜡匣" in pin.get("label","") and "心愿" in pin.label),"Map points to a source, never a revealed item")
	await snap("01-gallery")
	raid._try_interact_in_raid()
	check(raid.loot_modal.visible and raid.loot_modal.container_inv==chest.container,"Guild case reachable with standard interaction")
	var item: ItemInstance = chest.container.items[0]
	check(not item.searched and item.def_id==GameState.Finale.SCORE,"Sealed score starts unidentified")
	raid.loot_modal._collect_item(item)
	raid.loot_modal._process(raid.loot_modal._search_dur+0.2)
	raid.loot_modal.treasure_card.dismiss()
	raid.loot_modal._collect_item(item)
	raid.loot_modal.close_modal()
	check(GameState.count_carried_item(item.def_id)==1,"Search then collect")
	raid._seal_raid()
	GameState.complete_raid_extraction("竖井闸门",0,0,35)
	var armor := GameState.get_armor_protection().cur_dur as float
	var hp := GameState.hp
	var charged := raid.player.take_ballistic_damage(50,22.0,6,Vector2.ZERO,"late hit",null,PlayerSide.Impact.FALL)
	check(not charged and GameState.hp==hp and GameState.get_armor_protection().cur_dur==armor,"No post-settlement damage in the deferred scene-change frame")
	raid.free()
	check(not GameState.Finale.guild_cache_available() and SaveSystem.load_game() and not GameState.Finale.guild_cache_available(),"No second grant")
	var copy := GameState.to_save_dict()
	var lot := Journey.available("vivian")
	check(lot!=null and EstateBusiness.is_auctionable(lot),"Score qualifies at auction")
	if lot==null: return
	check(EstateBusiness.start_lot(lot,EstateBusiness.valuation(lot)).is_empty() and Journey.available("vivian")==null,"Escrow cannot be gifted")
	GameState.load_save_dict(copy)
	var home: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(home)
	var report := home.report_modal
	if not report.visible: report.open_modal()
	report._finish_reveal()
	await snap("02-return")
	var action := report.find_child("EstateJournal",true,false) as Button
	check(action!=null and action.is_visible_in_tree(),"Visible journal on the return slip")
	if action==null:
		home.free()
		return
	action.pressed.emit()
	var journal: Journal
	for child in home.workbench_modal._list_box.get_children():
		if child is Journal: journal=child
	check(journal!=null and home.workbench_modal.visible and not report.visible,"Return slip opens the gallery")
	if journal==null:
		home.free()
		return
	await snap("03-wishes")
	var before := GameState.get_affection("vivian")
	var uid := Journey.available("vivian").uid
	var path := SaveSystem.save_path
	SaveSystem.save_path = path.path_join("invalid/slot")
	check(not Journey.dedicate("vivian",uid).is_empty(),"Failed save refuses dedication")
	SaveSystem.save_path = path
	check(Journey.available("vivian")!=null and not Journey.gifted("vivian") and GameState.get_affection("vivian")==before,"Failed save restores item, wish and bond")
	var was_muted := AudioManager.muted
	AudioManager.muted = false
	AudioManager._last_play_ms.erase("sfx_wish_vivian")
	journal.find_child("Offer",true,false).pressed.emit()
	check(not Journey.gifted("vivian") and journal.cancel_offer() and Journey.available("vivian")!=null,"Cancel keeps the curio")
	check(not AudioManager._last_play_ms.has("sfx_wish_vivian"),"Cancelling the dedication keeps the cylinder silent")
	journal.find_child("Offer",true,false).pressed.emit()
	journal.find_child("Offer",true,false).pressed.emit()
	check(AudioManager._last_play_ms.has("sfx_wish_vivian"),"A committed wish plays the cylinder")
	AudioManager.muted = was_muted
	check(SaveSystem.load_game() and Journey.gifted("vivian") and Journey.target()=="" and GameState.get_affection("vivian")==before+30,"Committed gift clears tracking")
	check(not Journey.dedicate("vivian",uid).is_empty() and GameState.count_all_owned(GameState.Finale.SCORE)==0,"No duplicate gift")
	GameState.lair_rooms[1].resident_id = "vivian"
	GameState.girls_state.vivian.status = "settled"
	GameState.girls_state.vivian.lair_idx = 1
	var comfort := int(GameState.evaluate_room(1).comfort)
	GameState.finale.keepsakes.clear()
	check(comfort==int(GameState.evaluate_room(1).comfort)+12,"Room bonus follows the resident")
	GameState.finale.keepsakes.vivian = true
	for kind in Journey.CRESTS: GameState.finale.kills[kind] = true
	journal.present("vivian",true)
	await snap("04-crests")
	GameState.seen_ending=true
	GameState.finale.tour=2
	journal.present("vivian",true)
	await snap("05-tour")
	home.workbench_modal.close_modal()
	home.manor.open()
	await snap("06-hall")
	home.manor.switch_room(1)
	await snap("07-room")
	home.free()


func _test_tour() -> void:
	reset_day(42)
	GameState.seen_ending=true
	GameState.finale.choice="normal"
	GameState.finale.kills.boss_warden=true
	var corrupt := GameState.to_save_dict()
	corrupt.finale.tour=-1
	check(not Schema.valid(corrupt),"Reject invalid tour counters")
	var room := Node2D.new()
	add_child(room)
	var done := 0
	for boss: String in Journey.CRESTS:
		GameState.prepare_night_raid(91215+done)
		check(Journey.tour_target()==boss,"Tours rotate in gallery order")
		var body := CaveEnemy.spawn(room,null,Vector2(340,120),boss,3)
		body._die(true)
		check(GameState.raid_run_buffs.get("tour_kills",{}).has(boss),"Rematch proof from a boss death")
		Journey.on_return({"extracted":false,"finds":[{"id":"find_choir_fork","qty":1}]})
		Journey.on_return({"extracted":true,"finds":[]})
		check(int(GameState.finale.get("tour",0))==done,"Failed trip and empty cargo never advance a tour")
		GameState.backpack.clear()
		if boss=="mini_fungal_colossus":
			GameState.backpack.add_item_auto("ore_copper",3,false,true,true)
		else:
			GameState.backpack.add_item_auto("find_choir_fork",1,false,true,true)
			if boss=="boss_warden": GameState.backpack.add_item_auto("find_shift_tally",1,false,true,true)
		GameState.complete_raid_extraction("竖井闸门",1,0,175)
		done += 1
		check(GameState.last_raid_report.get("tour_clear","")==boss and SaveSystem.load_game(),"Tour stamp saved with the return slip")
		Journey.on_return(GameState.last_raid_report)
		check(int(GameState.finale.get("tour",0))==done and EstateBusiness.current_tax_target()==0 and GameState.Finale.options().is_empty(),"No repeat, new tax or second ending")
		check(not GameState.raid_run_buffs.has("tour_kills"),"No stale kill proof")
		room.remove_child(body)
		body.free()
	check(Journey.tour_target()=="mini_spider_queen","New circuit after four victories")
	room.free()


func _test_approach() -> void:
	reset_day(19)
	var hunter := PlayerSide.new()
	add_child(hunter)
	var form := preload("res://scripts/combat/arena_form_layers.gd").new()
	add_child(form)
	form._mount_layers(func(): pass)
	GameState.equip_slots.primary = ItemInstance.create("wpn_sword_t3_bastard")
	check(form._approach_time(Vector2(34,0),15)==0,"No added time at point blank")
	check(is_equal_approx(form._approach_time(Vector2(300,0),15),0.44),"Travel allowance has a hard cap")
	hunter._charge_hold_t=0.43
	check(hunter._spin_radius()+14.0>=78.0,"Whirl reaches 78 by its second beat")
	GameState.equip_slots.primary = ItemInstance.create("wpn_lbow_t1_yew")
	check(form._approach_time(Vector2(300,0),15)==0,"Ranged keeps the original counter window")
	form.free()
	hunter.free()
