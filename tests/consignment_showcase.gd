extends "res://tests/counter_ui_rehearsal.gd"
## Day six, three visitors passed. Follow the next parcel's actual UID to the hammer.
## --fixed-fps 30 --write-movie <file.avi> with LAF_UI_PREVIEW for stills.

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path="user://consignment_demo_%d.json"%OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.dismiss_guide()
	GameState.guide_state.story={"stage":"done"}
	GameState.day=6
	GameState.patron_seed=30*104729
	GameState.gold=5000
	AudioManager.set_volumes(1.,.52,.94,false)
	AudioManager.muted=false
	EstateBusiness.visitor()
	for i in 3:
		_check(EstateBusiness.visit_action("pass").is_empty() and EstateBusiness.next_visitor().is_empty(),"Set up queue")
	var home:=preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
	add_child(home)
	await _hold(6)
	await _run(home.gatehouse_modal,home.auction_modal)
	SaveSystem.delete_save()
	print("CONSIGNMENT | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)


func _run(shop:AuctionModal,hall:AuctionModal) -> void:
	shop.open_modal()
	await _hold(39)
	_check(shop.phase==AuctionModal.Phase.OFFER and shop.offer==712,"Day-six offer")
	if failures: return
	_key(KEY_1)
	await _hold(30)
	_key(KEY_2)
	await _hold(26)
	await _snap("clues")
	_check(shop._card.found.size()==2 and GameState.gold==5000,"Scan without paying")
	await _hold(14)
	await _click(shop._lens)
	await _hold(18)
	await _click(shop._view.booth.arrows[1])
	await _hold(9)
	await _click(shop._view.booth.arrows[5])
	await _hold(27)
	await _snap("offer")
	await _click(shop._main)
	if shop.phase==AuctionModal.Phase.OFFER and shop._negotiated:
		await _hold(35)
		await _click(shop._main)
	await _hold(17)
	await _snap("open")
	await _hold(11)
	await _snap("seal")
	await _hold(39)
	var v:=EstateBusiness.visitor()
	var outcome:=EstateBusiness.find_result(v)
	print("FIND ",outcome," offer ",v.offer," cash ",GameState.gold)
	_check(v.accepted and outcome.get("big",false) and shop._hold_lot.visible and shop.phase==AuctionModal.Phase.DONE,"Find can be held")
	if failures:return
	_check(GameState.gold==5000-int(outcome.paid),"Estimate is not cash")
	var uid:=EstateBusiness.delivery(v)[0].uid
	await _click(shop._hold_lot)
	await _hold(31)
	await _snap("held")
	shop.close_modal()
	_check(SaveSystem.load_game(),"Reload before consigning")
	shop.open_modal()
	await _hold(9)
	_check(shop._view.booth.reveal_at<0 and shop._props.unveil<0,"No replay after reload")
	shop.close_modal()
	hall.open_modal()
	await _hold(24)
	_check(not hall._lots.is_empty() and hall._lots[0].for_auction and hall._lots[0].uid==uid,"Same physical lot")
	if failures:return
	await _click(hall._shelf.get_child(0))
	await _hold(28)
	await _snap("start")
	await _click(hall._main)
	for i in 380:
		if hall.phase in [AuctionModal.Phase.DECIDE,AuctionModal.Phase.DONE]:break
		await get_tree().process_frame
	await _hold(19)
	await _snap("bids")
	if hall.phase==AuctionModal.Phase.DECIDE:
		await _click(hall._main)
		await _hold(10)
		await _snap("sold")
	await _hold(34)
	await _snap("receipt")
	await _hold(15)
	var a:=EstateBusiness.auction()
	var slip:Dictionary=a.get("settlement",{})
	print("HAMMER ",slip," cash ",GameState.gold)
	_check(not slip.is_empty() and int(a.item.uid)==uid,"Hammer belongs to same lot")
	if failures:return
	_check(GameState.gold==5000-int(outcome.paid)+int(slip.cash)-int(slip.opening)-int(slip.old_debt),"Wallet matches ledger")
	hall.close_modal()


func _hold(frames: int) -> void:
	for i in frames: await get_tree().process_frame
