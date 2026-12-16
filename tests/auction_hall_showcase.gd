extends "res://tests/counter_ui_rehearsal.gd"
## Run at --fixed-fps 30 with --write-movie. Only the initial inventory and
## date are staged. All bids, fees, sounds and the receipt come from the game.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path = "user://hall_view_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.guide_state.story={"stage":"done"}
	GameState.day = 9
	GameState.patron_seed = 104729
	GameState.gold = 23546
	GameState.equip_item_by_id("primary","wpn_mlock_t5_dragoon")
	GameState.equip_item_by_id("helmet","helm_guild_deep")
	GameState.equip_item_by_id("armor","arm_guild_abyss")
	GameState.equip_item_by_id("legs","legs_guild_star")
	for id in ["find_royal_orrery","find_rail_regulator","wpn_shortsword","mod_brass_shroud","ore_iron","pot_heal"]:
		GameState.stash.add_item_auto(id,1)
	AudioManager.set_volumes(1.0,.68,.94,false)
	AudioManager.muted = false
	var home := preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
	add_child(home)
	await _hold(5)
	for id in ["find_pharmacy_tabletpress","find_burnisher_wheel","find_vent_anemometer","find_hand_crank_drill","find_bore_corer","relic_chalice","ore_bloodstone","gift_silk_amber"]:
		GameState.stash.add_item_auto(id,1)
	var hall := home.auction_modal
	hall.open_modal()
	await _hold(22)
	await _click(hall._shelf.get_child(0))
	await _hold(16)
	await _snap("display")
	var bed := hall._floor.murmur
	_check(bed.bus==&"Ambience" and bed.playing and bed.stream.loop,"Loop on the ambience bus")
	for step in 6:
		await _click(hall._price.down[0])
	await _hold(15)
	await _click(hall._main)
	await _bidding(hall)
	if hall.phase==AuctionModal.Phase.DECIDE:
		await _hold(12)
		if hall._shill10.visible:
			await _click(hall._shill10)
			await _bidding(hall)
		if hall.phase==AuctionModal.Phase.DECIDE:
			await _hold(12)
			if EstateBusiness.auction().get("last_call_declined",false):
				_check(not AudioManager._last_play_ms.has("sfx_unsold"),"Protected bid never plays a closing strike")
				await _snap("protected")
				await _hold(16)
			await _click(hall._main)
	await _hold(9)
	await _snap("result")
	await _hold(55)
	for frame in 180:
		if hall.phase==AuctionModal.Phase.DONE: break
		await get_tree().process_frame
	_check(hall.phase==AuctionModal.Phase.DONE and hall._floor.calls.is_empty(),"No lingering price after settlement")
	print("HALL BIDS ",EstateBusiness.auction().bids)
	hall.close_modal()
	_check(not bed.playing,"No crowd outside the auction")
	SaveSystem.delete_save()
	print("HALL VIEW | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)


func _bidding(hall: AuctionModal) -> void:
	# The last spoken offer can still be fading when the house invites a bid.
	# A new reply is saved before it is announced. Check each call once.
	var last := hall._clock
	for i in 480:
		if hall.phase in [AuctionModal.Phase.DECIDE,AuctionModal.Phase.DONE]: return
		await get_tree().process_frame
		if hall._floor.calls.is_empty(): continue
		var note: Dictionary = hall._floor.calls.back()
		if note.time<=last or hall._clock-note.time < .2: continue
		last=note.time
		var quote := EstateBusiness.last_real_bid(EstateBusiness.auction())
		_check(hall._ledger.entries.back().amount==note.amount and not hall._ledger.entries.back().shill,"Latest call agrees with the ledger")
		_check(note.text=="%02d  /  "%EstateBusiness.Patrons.paddle(note.buyer)+GameState.format_money(note.amount),"Anonymous number and amount")
		_check(quote.buyer==note.buyer and quote.amount==note.amount,"Only persisted buyers speak")
		_check(hall._floor.calls.size()<=2,"No overlapping call slots")
		await _snap("bid-%d" % hall._ledger.entries.size())
	_check(false,"Auction timed out")
