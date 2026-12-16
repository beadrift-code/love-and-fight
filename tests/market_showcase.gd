extends "res://tests/counter_ui_rehearsal.gd"
## Reproduce with --write-movie /tmp/market/frame.png --fixed-fps 30.
## Staged checkpoint: clock restored, first parcel passed, choir ribbon
## recovered. The desk, prices, crowd, receipts and sound use the game.
var home: HomesteadScene


func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit()
		return
	SaveSystem.save_path="user://market_film_%d.json" % OS.get_process_id()
	seed(524)
	GameState.reset_new_game()
	GameState.guide_state.story={"stage":"done"}
	GameState.prologue_seen=true
	GameState.dismiss_guide()
	GameState.day=6
	GameState.patron_seed=30*104729
	GameState.gold=1880
	GameState.business.facilities={"clock":1}
	GameState.stash.clear()
	GameState.stash.add_item_auto("find_choir_rosette",1)
	EstateBusiness.visit_action("pass")
	AudioManager.set_volumes(1.0,.47,.93,false)
	AudioManager.muted=false
	home=preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(home)
	home.cam.position_smoothing_enabled=false
	home.player.position=home.STREET.door_feet(home.STREET.GATEHOUSE_DOOR,home.GROUND_Y)
	await _hold(12)
	await _desk_story(home.gatehouse_modal)
	if not failures: await _bench_story(home.workbench_modal)
	if not failures: await _floor_story(home.auction_modal)
	SaveSystem.delete_save()
	print("MARKET FILM ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)


func _wait(room: AuctionModal, expected: int) -> void:
	for i in 210:
		if room.phase==expected: return
		await get_tree().process_frame
	_check(false,"Expected phase %d, saw %d" % [expected,room.phase])


func _desk_story(shop: AuctionModal) -> void:
	shop.open_modal()
	await _hold(3)
	if shop.phase==AuctionModal.Phase.DONE: await _click(shop._main)
	await _wait(shop,AuctionModal.Phase.OFFER)
	if shop.guest==5:
		await _click(shop._pass)
		await _wait(shop,AuctionModal.Phase.DONE)
		await _click(shop._main)
		await _wait(shop,AuctionModal.Phase.OFFER)
	_check(EstateBusiness.visitor().id=="find_choir_fork","Matching visitor")
	if failures: return
	await _hold(20)
	await _click(shop._lens)
	await _hold(12)
	await _click(shop._senior)
	if shop._confirm_tier==2: await _click(shop._senior)
	await _hold(26)
	await _snap("01-origin")
	await _click(shop._view.booth.cancel)
	await _click(shop._look)
	for i in 2:
		shop._card.examine(shop._card._site(i))
		await _hold(21)
	await _snap("02-price")
	await _click(shop._lens)
	await _click(shop._evidence)
	await _hold(20)
	_check(not shop._look.visible and not shop._lens.visible and shop._negotiated,"Negotiated parcel stays closed")
	await _click(shop._main)
	await _wait(shop,AuctionModal.Phase.DONE)
	await _hold(26)
	while int(EstateBusiness.visitor().number)<4 and not failures:
		await _click(shop._main)
		await _wait(shop,AuctionModal.Phase.OFFER)
		if int(EstateBusiness.visitor().number)==4: break
		await _hold(12)
		await _click(shop._pass)
		await _wait(shop,AuctionModal.Phase.DONE)
	_check(int(EstateBusiness.visitor().offer)==712,"Same day high offer")
	if failures: return
	await _hold(23)
	await _click(shop._lens)
	await _hold(14)
	await _click(shop._junior)
	if shop._confirm_tier==1: await _click(shop._junior)
	await _hold(12)
	await _click(shop._view.booth.cancel)
	await _click(shop._look)
	await _hold(14)
	await _snap("03-glint")
	for i in 3:
		shop._card.examine(shop._card._site(shop._card.guide_site()))
		await _hold(21)
	await _snap("04-clues")
	await _hold(12)
	await _click(shop._lens)
	await _click(shop._evidence)
	await _hold(24)
	await _click(shop._main)
	await _hold(12)
	await _snap("05-break")
	await _wait(shop,AuctionModal.Phase.DONE)
	await _hold(22)
	await _snap("06-unsealed")
	_check(shop._hold_lot.visible,"Can earmark a valuable delivery")
	if failures: return
	await _click(shop._hold_lot)
	await _hold(20)
	shop.close_modal()


func _bench_story(bench: WorkbenchModal) -> void:
	bench.open_facility("clock")
	await _hold(6)
	var restore := bench.find_child("RestoreCurio",true,false) as Button
	_check(restore!=null and not restore.disabled,"Work order ready")
	if failures: return
	bench._scroll.ensure_control_visible(restore)
	await _hold(31)
	await _snap("07-order")
	await _click(restore)
	await _hold(12)
	await _hold(26)
	await _snap("08-restored")
	await _hold(107 if GameState.business.clock_receipt.finish.mark else 48)
	_check(int(GameState.business.get("restored",0))==6,"Restoration committed")
	bench.close_modal()


func _floor_story(hall: AuctionModal) -> void:
	hall.open_modal()
	await _hold(26)
	await _snap("09-shelf")
	var index := hall._lots.find_custom(func(item): return item.def_id=="find_choir_lark")
	_check(index>=0,"Restored piece on shelf")
	if failures: return
	await _click(hall._shelf.get_child(index))
	await _hold(35)
	await _snap("10-opening")
	await _click(hall._main)
	await _wait(hall,AuctionModal.Phase.DECIDE)
	await _hold(8)
	await _snap("11-crowd")
	if failures: return
	await _hold(12)
	await _click(hall._shill10)
	await _wait(hall,AuctionModal.Phase.DECIDE)
	await _hold(27)
	await _click(hall._main)
	await _hold(6)
	await _snap("12-lift")
	await _hold(6)
	await _snap("13-impact")
	await _wait(hall,AuctionModal.Phase.DONE)
	await _hold(33)
	await _snap("14-receipt")
	await _click(hall._close_session)
	await _hold(62)
	await _snap("15-report")
	_check(hall._day_report.visible and EstateBusiness.auction_report().rows.size()==1,"Early close and stamp")
	await _hold(24)
