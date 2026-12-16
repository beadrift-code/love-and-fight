extends "res://tests/salon_flow.gd"
## Deterministic season-three demo. Supply ingredients, then use real clock
## commissions, auction catalogue, museum controls and save transactions.
const Schema := preload("res://scripts/data/save_schema.gd")


func _prepare_collection() -> void:
	_fixture()
	GameState.day=63
	_check(Commission.purchase("museum").is_empty(),"buy museum")
	for seed_id in range(1,50000):
		var match_count:=0
		for day in [63,66,69]:
			var f:=ItemInstance.Finish.roll(seed_id,day,EstateBusiness.exhibit(day).output)
			if f.mark and f.grade==(2 if day==66 else 3): match_count+=1
		if match_count==3:
			GameState.patron_seed=seed_id
			break
	print("CURATOR seed ",GameState.patron_seed)
	for day in [63,66,69]:
		GameState.day=day
		var job:=EstateBusiness.exhibit(day)
		GameState.stash.add_item_auto(job.part)
		GameState.stash.add_item_auto(job.mate)
		var err:=EstateBusiness.restore_curio(day)
		_check(err.is_empty(),"clock "+err)
		_check(Commission.candidates(job.output).size()==1,"one signed work "+job.output)


func _ready() -> void:
	SaveSystem.save_path="user://museum_%d.json"%OS.get_process_id()
	headless=DisplayServer.get_name()=="headless"
	_prepare_collection()
	if failures: return _done()
	AudioManager.set_volumes(.86,.44,.92,false)
	AudioManager.muted=false
	estate=preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	estate.cam.position_smoothing_enabled=false
	if not headless: _cursor()
	await _frames(17)
	if headless:
		await _receipt_route()
		if failures:return _done()
	var capacity:=GameState.get_max_carry_kg()
	var purse:=GameState.gold
	estate._activate_hotspot({"kind":"auction"})
	var market=estate.auction_modal
	await _frames(46)
	_check(market._museum.is_visible_in_tree(),"museum link in catalogue")
	if failures: return _done()
	var work:ItemInstance=market._lots[market._view.preview]
	await _tap(market._museum)
	_check(estate.workbench_modal.terrace!=null,"auction to museum")
	if failures: return _done()
	room=estate.workbench_modal.terrace
	hall=room.hall
	var wing=hall.wing
	_check(wing.is_visible_in_tree() and wing.looking and wing.selected_work.uid==work.uid,"same original")
	if failures: return _done()
	await _frames(43)
	var first:int=wing.choice
	for n in 3:
		var i: int=(first+n)%3
		if n:
			await _tap(wing.cases[i])
			await _frames(11)
			await _tap(wing.inspect)
			await _frames(30)
		work=wing.selected_work
		await _tap(wing.action)
		print("DISPLAY ",Engine.get_process_frames()," ",work.def_id," ",work.uid," ",Commission.load_bonus())
		_check(wing.mounted and Commission.originals().size()==n+1,"display original")
		_check(not EstateBusiness.lots().any(func(it): return it.uid==work.uid),"no sale while on display")
		if failures:return _done()
		await _frames(96 if n==2 else 38)
	_check(is_equal_approx(GameState.get_max_carry_kg(),capacity+1.8),"set bonus")
	await _tap(wing.action)
	await _frames(40)
	await _tap(wing.action)
	await _frames(35)
	_check(not wing.mounted and Commission.originals().size()==2,"returned")
	_check(GameState.gold==purse and Commission.load_bonus()==13-Commission.strength(work.finish),"no money creation or lingering resonance")
	var returned:=EstateBusiness.lots().filter(func(it):return it.uid==work.uid)
	_check(returned.size()==1 and returned[0].finish==work.finish and returned[0].cost_basis==work.cost_basis,"return same lot")
	await _tap(wing.consign)
	await _frames(32)
	_check(market.visible and market._lots[0].uid==work.uid and GameState.gold==purse,"consignment preview only")
	if failures: return _done()
	await _tap(market._museum)
	await _frames(10)
	_check(wing.looking and wing.selected_work.uid==work.uid,"return to same piece")
	await _tap(wing.inspect)
	await _tap(wing.back_button)
	await _frames(26)
	_check(hall.wing_button.is_visible_in_tree(),"gallery re-entry")
	await _tap(hall.wing_button)
	await _frames(12)
	_check(wing.choice==Commission.ORIGINALS.find(work.def_id),"open next empty cabinet")
	await _tap(wing.action)
	await _frames(17)
	await _tap(wing.action)
	await _frames(100)
	print("REUNION ",Engine.get_process_frames())
	_check(Commission.load_bonus()==18 and SaveSystem.load_game() and Commission.load_bonus()==18,"reload signed trio")
	if headless and not failures: _persistence(work)
	_done()


func _persistence(work: ItemInstance) -> void:
	var id:=work.def_id
	var bad:=GameState.to_save_dict().duplicate(true)
	bad.home_parcels.append(bad.business.salon.originals[id].duplicate(true))
	_check(not Schema.valid(bad),"duplicate rejected")
	bad=GameState.to_save_dict().duplicate(true)
	bad.business.salon.originals[id].finish.mark=false
	_check(not Schema.valid(bad),"unsigned rejected")
	_check(not Commission.change_display(id,work.uid+1,true).is_empty(),"reject stale checkout")
	var path:=SaveSystem.save_path
	SaveSystem.save_path="user://not_a_real_folder/museum.json"
	var result:=Commission.change_display(id,work.uid,true)
	SaveSystem.save_path=path
	_check(not result.is_empty() and Commission.load_bonus()==18 and Commission.candidates(id).is_empty(),"rollback on failed checkout")
	for i in GameState.stash.cols*GameState.stash.rows:
		if not GameState.stash.try_place_instance_auto(ItemInstance.create("find_spur_gear",3)): break
	_check(Commission.change_display(id,work.uid,true).is_empty(),"full storage checkout")
	_check(GameState.home_parcels.any(func(it):return it.uid==work.uid) and EstateBusiness.lots().any(func(it):return it.uid==work.uid),"parcel can be sold")
	_check(Commission.change_display(id,work.uid,false).is_empty() and Commission.load_bonus()==18 and not GameState.home_parcels.any(func(it):return it.uid==work.uid),"remount parcel")
	# Same model, different physical identity. Never sell a mounted UID via
	# a stale catalogue reference or consume its twin when checking it out.
	_check(not EstateBusiness.start_lot(work,EstateBusiness.suggested_opening(work)).is_empty(),"stale sale rejected")
	var twin:=ItemInstance.create(id)
	twin.finish={"grade":3,"mark":true}
	twin.for_auction=true
	GameState.store_at_home(twin)
	_check(not Commission.change_display(id,twin.uid,false).is_empty(),"no overwrite")
	_check(Commission.change_display(id,work.uid,true).is_empty(),"take down original with twin in storage")
	var pair:=Commission.candidates(id)
	_check(pair.size()==2 and pair[0].uid==twin.uid and pair[1].uid==work.uid,"masterwork first")
	_check(Commission.change_display(id,work.uid,false).is_empty(),"mount the exact lower grade")
	_check(Commission.load_bonus()==18 and Commission.candidates(id)[0].uid==twin.uid,"correct work remained available")
	_check(Commission.change_display(id,work.uid,true).is_empty(),"release for sale")
	var item:ItemInstance=Commission.candidates(id)[1]
	_check(EstateBusiness.start_lot(item,EstateBusiness.suggested_opening(item)).is_empty(),"start sale from parcels")
	_check(not Commission.change_display(id,work.uid,false).is_empty(),"escrow cannot be exhibited")
	for step in 5:
		if EstateBusiness.next_bid(EstateBusiness.auction()).is_empty(): break
		_check(EstateBusiness.record_bid().is_empty(),"bid on returned work")
	_check(EstateBusiness.settle_lot().is_empty() and SaveSystem.load_game(),"settle and reload")
	_check(Commission.load_bonus()==10 and Commission.candidates(id).all(func(it):return it.uid!=work.uid),"sold original no longer available")


func _receipt_route() -> void:
	var bench:=estate.workbench_modal
	var receipt:Dictionary=GameState.business.clock_receipt
	var balance:=GameState.gold
	bench.open_facility("clock")
	await _frames(3)
	var original:=bench.find_child("ReceiptOriginal",true,false) as Button
	var auction:=bench.find_child("ReceiptAuction",true,false) as Button
	_check(original!=null and auction!=null,"Signed work offers both exits")
	if original==null:return
	original.pressed.emit()
	await _frames(3)
	var wing:=bench.terrace.hall.wing
	_check(wing.is_visible_in_tree() and wing.looking and wing.selected_work.uid==receipt.uid,"Receipt focuses exact physical work")
	_check(Commission.originals().is_empty() and GameState.gold==balance,"Neither choice commits during preview")
	wing.inspect.pressed.emit()
	wing.back_button.pressed.emit()
	bench.close_modal()
	bench.open_tab(2)
	for i in [1,2,3,0]:
		bench._museum_quick=i
		bench._museum_refilter()
		await _frames(2)
		_check(bench._museum_page==0 and bench._panel.get_viewport_rect().encloses(bench._panel.get_global_rect()),"Filter fits inside the book")
	bench.close_modal()
	await _frames(4)
