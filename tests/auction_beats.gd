extends "res://tests/counter_ui_rehearsal.gd"
## Independent day fixtures. 30 fps movie capture or a headless regression.
## Only the initial inventory and reserve are staged. No edits to bids or caps.
const Floor := preload("res://scripts/ui/auction_floor.gd")
var hall: AuctionModal


func _hold(frames: int) -> void:
	for i in frames: await get_tree().process_frame


func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path="user://auction_beats_%d.json"%OS.get_process_id()
	AudioManager.set_volumes(1.,.4,.96,false)
	AudioManager.muted=false
	var initial_uid:=ItemInstance._next_uid
	for row in [[15,"find_royal_orrery","premium"],[27,"find_choir_lark","withdraw"],[9,"find_charter_engine_model","empty"],[9,"find_royal_orrery","hold"]]:
		ItemInstance._next_uid=initial_uid
		GameState.reset_new_game()
		GameState.prologue_seen=true
		GameState.dismiss_guide()
		GameState.guide_state.story={"stage":"done"}
		GameState.day=row[0]
		GameState.gold=5000
		GameState.patron_seed=104729
		GameState.stash.add_item_auto(row[1],1)
		var item:ItemInstance=GameState.stash.items.back()
		if hall==null:
			var home:=preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
			add_child(home)
			hall=home.auction_modal
			await _hold(6)
		await _lot(item,row[2])
		hall.close_modal()
		_check(not hall._floor.murmur.playing,"Crowd silenced on exit")
	SaveSystem.delete_save()
	print("HALL BEATS | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)


func _wait_for(target: int) -> void:
	for i in 760:
		if hall.phase==target: return
		await get_tree().process_frame
	_check(false,"Auction stalled, phase %d"%hall.phase)


func _lot(item: ItemInstance,tag: String) -> void:
	for tail in ["rush","wait","answer","gilt","break","empty"]:
		AudioManager._last_play_ms.erase("sfx_auction_"+tail)
	hall.open_modal()
	await _hold(9)
	var index:=hall._lots.find(item)
	_check(index>=0,"Item on shelf")
	if index<0: return
	await _click(hall._shelf.get_child(index))
	var base:=EstateBusiness.valuation(item)
	hall._price.fill(base*2 if tag=="empty" else base)
	await _hold(15)
	await _click(hall._main)
	print("OPEN ",tag," ",Engine.get_process_frames()," ",item.def_id," ",item.uid)
	var a:=EstateBusiness.auction()
	if tag!="empty":
		await _wait_for(AuctionModal.Phase.DECIDE)
		var old:=EstateBusiness.last_real_bid(a)
		var wallet:=hall._wallet.text
		if tag=="premium": _check(hall._floor.beat==Floor.Beat.CONTEST,"Genuine competition")
		await _hold(16)
		await _click(hall._shill10 if tag=="hold" else hall._shill25)
		print("RISK ",tag," ",Engine.get_process_frames()," ",a.bids)
		_check(hall._shill_reply and hall._floor.beat==Floor.Beat.WAIT,"Wait before response")
		_check(hall._wallet.text==wallet and hall._ledger.visible and not hall._main.visible and hall.offer==old.amount,"No result leak")
		if tag!="withdraw":
			await _wait_for(AuctionModal.Phase.DECIDE)
			var kept:=tag=="hold"
			_check(hall._floor.beat==(Floor.Beat.HOLD if kept else Floor.Beat.ANSWER),"Correct response")
			_check((hall.offer==old.amount)==kept and hall.offer==EstateBusiness.last_real_bid(a).amount,"Buyer sets the price")
			await _hold(19)
			await _click(hall._main)
			print("SOLD ",tag," ",Engine.get_process_frames())
	await _wait_for(AuctionModal.Phase.DONE)
	var event:int={"empty":Floor.Beat.EMPTY,"withdraw":Floor.Beat.WITHDRAW,"premium":Floor.Beat.PREMIUM,"hold":Floor.Beat.IDLE}[tag]
	_check(hall._floor.beat==event,"Correct closing beat "+tag)
	_check(a.has("settlement") and not a.active,"Settlement saved")
	if not a.has("settlement"): return
	_check(GameState.gold==5000+a.settlement.cash-a.opening_charge,"Fees, credit and proceeds")
	_check((GameState.stash.get_by_uid(item.uid)!=null)==(not a.settlement.sold),"Original item returned only for unsold")
	var cues: Dictionary={"premium":["rush","wait","answer","gilt"],"withdraw":["rush","wait","break"],"empty":["empty"],"hold":["rush","wait"]}
	for tail in ["rush","wait","answer","gilt","break","empty"]:
		_check(AudioManager._last_play_ms.has("sfx_auction_"+tail)==(tail in cues[tag]),tag+" audio "+tail)
	await _hold(32)
	print("END ",tag," ",Engine.get_process_frames()," ",a.settlement," direct ",a.direct)
