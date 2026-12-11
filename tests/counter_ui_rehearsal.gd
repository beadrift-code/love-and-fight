extends "res://tests/ui_controls_rehearsal.gd"


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	_motion(at)
	_mouse(at, true)
	await _hold(6)
	_mouse(at, false)


func _key(code: Key, character := 0) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.unicode = character
		event.pressed = down
		get_viewport().push_input(event, true)


func _ready() -> void:
	SaveSystem.save_path = "user://counter_ui_feedback_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.day = 3
	GameState.patron_seed = 104729
	GameState.gold = 2000
	AudioManager.sfx_vol = 0.9
	AudioManager.master_vol = 1.0
	AudioManager.muted = false
	GameState.stash.add_item_auto("find_royal_orrery", 1)
	GameState.stash.add_item_auto("find_rail_regulator", 1)
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await _hold(4)
	await _auction(estate.auction_modal)
	await _gatehouse(estate.gatehouse_modal)
	SaveSystem.delete_save()
	if DisplayServer.get_name() == "headless":
		for voice in AudioManager.get_children():
			if voice is AudioStreamPlayer or voice is AudioStreamPlayer2D:
				voice.stop()
		await get_tree().create_timer(0.45, true, false, true).timeout
	print("COUNTER UI: %d failures" % failures)
	AudioManager.quit_game(1 if failures else 0)


func _auction(room: AuctionModal) -> void:
	room.open_modal()
	await _hold(24)
	var index := room._lots.find_custom(func(it: ItemInstance): return it.def_id == "find_royal_orrery")
	var tile := room._shelf.get_child(index) as Button
	var at := tile.get_global_rect().get_center()
	_motion(at)
	_mouse(at, true)
	await _hold(9)
	_check(room.phase == AuctionModal.Phase.WELCOME, "Holding the lot must leave it on the shelf")
	_mouse(at, false)
	await _hold(23)
	_check(AudioManager._last_play_ms.has("sfx_page") and room._price.fields[0].has_focus(), "Lot mounts on release with paper foley and price focus")
	var price := room._price
	price.fields[0].select_all()
	_key(KEY_1, 49)
	await _hold(4)
	_key(KEY_8, 56)
	_check(price.value() == 1892 and AudioManager._last_play_ms.has("sfx_counter_price"), "Typing edits the live gold value with price feedback")
	await _hold(12)
	_pad(JOY_BUTTON_DPAD_RIGHT, true)
	_pad(JOY_BUTTON_DPAD_RIGHT, false)
	_check(price.fields[1].has_focus() and price.active_unit == 1, "D-pad selects silver")
	await _click(price._more)
	_check(price.value() == 1902, "One silver carries into the gold column")
	_check(price.get_global_rect().end.x <= room._main.get_global_rect().position.x, "Price controls fit beside the auction action")
	await _snap("asking_price")
	await _hold(20)
	price.fields[1].grab_focus()
	_key(KEY_ENTER)
	_check(room.phase == AuctionModal.Phase.PREPARE and room._main.has_focus(), "Completing the number focuses the launch button")
	var wallet := GameState.gold
	var opening_fee := EstateBusiness.opening_cost()
	at = room._main.get_global_rect().get_center()
	_mouse(at, true)
	await _hold(7)
	_check(GameState.gold == wallet and EstateBusiness.auction().is_empty(), "Holding launch cannot charge or escrow")
	_mouse(at, false)
	var auction := EstateBusiness.auction()
	_check(auction.get("opening") == 1902 and GameState.gold == wallet - opening_fee, "Launch commits the exact edited amount once")
	if not preview.is_empty():
		for frame in 950:
			if room.phase == AuctionModal.Phase.OFFER: break
			await get_tree().process_frame
		await _snap("auction-bidder")
	await _hold(128)
	room.close_modal()


func _gatehouse(room: AuctionModal) -> void:
	room.open_modal()
	await _hold(10)
	await _click(room._main)
	for i in 900:
		if room.phase == AuctionModal.Phase.OFFER: break
		await get_tree().process_frame
	_check(room.phase == AuctionModal.Phase.OFFER and room._lens.has_focus(), "The arriving seller gives focus to the loupe")
	_check(room._slip.detail.begins_with("付款后余 %s" % GameState.format_money(GameState.gold-room.offer))
		and room._card.unknown, "The offer shows the exact remaining cash without identifying the find")
	await _hold(16)
	await _snap("buyback-seller")
	await _click(room._lens)
	var card := room._card
	var at := card.get_global_transform() * card._site(0)
	_motion(at)
	_mouse(at, true)
	_motion(at + Vector2(22, 0), true)
	_mouse(at + Vector2(22, 0), false)
	_check(not card.spinning and card.found.is_empty(), "Dragging off a mark cancels the scan")
	_motion(at)
	_mouse(at, true)
	await _hold(8)
	_check(not card.spinning and card.found.is_empty(), "Pressing the loupe doesn't discover a mark yet")
	_mouse(at, false)
	await _snap("scan")
	await _await_scan(card)
	_check(card.found == [0] and AudioManager._last_play_ms.has("sfx_clue"), "The completed scan records exactly one clue")
	for i in 2:
		_pad(JOY_BUTTON_DPAD_RIGHT, true)
		_pad(JOY_BUTTON_DPAD_RIGHT, false)
	_pad(JOY_BUTTON_A, true)
	await _hold(7)
	_pad(JOY_BUTTON_A, false)
	await _await_scan(card)
	_check(card.found == [0,1] and not card.opinion.is_empty(), "Gamepad scan produces the appraiser's opinion")
	await _hold(32)
	var v := EstateBusiness.visitor()
	var quote := int(v.offer)
	var wallet := GameState.gold
	var stock := GameState.count_all_owned(v.id)
	at = room._main.get_global_rect().get_center()
	if preview.is_empty():
		GameState.add_gold(-wallet)
		await _click(room._main)
		_check(room.phase == AuctionModal.Phase.OFFER and room._main.disabled and "钱币不足" in room._slip.detail
			and not AudioManager._last_play_ms.has("sfx_counter_seal"), "Unaffordable buyback explains the shortfall and leaves the slip unstamped")
		GameState.add_gold(wallet)
		var valid_path := SaveSystem.save_path
		SaveSystem.save_path = valid_path.path_join("unwritable/save.json")
		await _click(room._main)
		SaveSystem.save_path = valid_path
		_check(not EstateBusiness.visitor().done and GameState.gold == wallet and GameState.count_all_owned(v.id) == stock, "A failed save restores the buyer's wallet and stock")
		_check(not AudioManager._last_play_ms.has("sfx_counter_seal") and not card.spinning, "Rollback must not stamp the receipt or start verification")
	_motion(at)
	_mouse(at, true)
	await _hold(10)
	_check(GameState.gold == wallet and not card.revealed, "Holding the seal leaves ownership and coins unchanged")
	_mouse(at, false)
	_check(room.phase == AuctionModal.Phase.VERIFY and GameState.gold == wallet - quote and AudioManager._last_play_ms.has("sfx_counter_seal"), "Saved deal stamps once before verification")
	await _await_scan(card)
	_check(card.revealed and GameState.count_all_owned(v.id) == stock + int(v.qty), "Verification reveals the purchased collectible")
	await _snap("receipt")
	await _hold(40)
	room.close_modal()


func _await_scan(card: Control) -> void:
	for i in 450:
		if not card.spinning: break
		await get_tree().process_frame
