extends "res://tests/ui_controls_rehearsal.gd"


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	_motion(at)
	_mouse(at, true)
	await _hold(6)
	_motion(at, true)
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
	_motion(at, true)
	_mouse(at, false)
	await _hold(23)
	_check(AudioManager._last_play_ms.has("sfx_page") and room._price.fields[0].has_focus(), "Lot mounts on release with paper foley and price focus")
	var price := room._price
	_check(price.value()==EstateBusiness.suggested_opening(room._lots[index]), "Starts at the public quote")
	price.fill(1792) # Exercise the 92 copper carry independently of market estimates.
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
	_check(price.get_global_rect().end.y <= room._price_label.get_global_rect().position.y and room._price_label.get_global_rect().end.y <= room._main.get_global_rect().position.y, "Price, suggestion and submit have separate rows")
	_check(room._stage.get_global_rect().encloses(price.get_global_rect()) and price._more.size.x>=16 and price._less.size.x>=16,"All denominations and step buttons fit the ledger")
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
	_motion(at, true)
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
	await _hold(4)
	_check(room.phase==AuctionModal.Phase.ARRIVING and not room._skip_entry.visible,"First arrival keeps its full entrance")
	for i in 900:
		if room.phase == AuctionModal.Phase.OFFER: break
		await get_tree().process_frame
	_check(room.phase == AuctionModal.Phase.OFFER and room._lens.has_focus(), "Appraisal gets focus without committing a purchase")
	_check(GameState.format_money(GameState.gold-room.offer) in room._main.tooltip_text and room._props.object==room.PARCEL
		and not room._card.visible, "A blind offer shows remaining cash but keeps the contents sealed")
	await _hold(16)
	_check(room.offer==EstateBusiness.visitor().offer and room._view.shadow_item.visible and not room._speech.visible and room._painting.find_children("*","Polygon2D").is_empty(),"Desk shows the sealed lot at the current ask without portraits")
	await _snap("buyback-seller")
	await _click(room._lens)
	var wallet := GameState.gold
	_check(room._junior.visible and room._senior.visible and room._view.booth.cancel.has_focus(), "Opening the popup focuses cancel, not a paid action")
	_check(not room._junior.get_global_rect().intersects(room._senior.get_global_rect()), "Appraiser buttons fit side by side")
	await _snap("appraisal-choices")
	_key(KEY_ESCAPE)
	_check(room.visible and not room._junior.visible and GameState.gold == wallet, "Cancelling appraisal leaves the booth and wallet intact")
	await _click(room._lens)
	var at := room._junior.get_global_rect().get_center()
	_motion(at)
	_mouse(at,true)
	await _hold(7)
	_check(GameState.gold==wallet, "Holding an appraisal never pays early")
	_motion(at+Vector2(132,-60),true)
	_mouse(at+Vector2(132,-60),false)
	_check(GameState.gold==wallet, "Dragging away cancels the appraisal")
	room._junior.grab_focus()
	_pad(JOY_BUTTON_A, true)
	await _hold(7)
	_pad(JOY_BUTTON_A, false)
	await _hold(5)
	var v := EstateBusiness.visitor()
	var junior_fee := EstateBusiness.appraisal_fee(int(v.offer),1)
	_check(int(v.get("expert",0))==1 and not room._lens.visible and GameState.gold==wallet-junior_fee,
		"Gamepad pays the displayed fee for the junior opinion")
	_check(Loc.t("初级鉴定师") in Loc.t(room._advice.text), "The junior hint identifies the appraiser")
	_check(not EstateBusiness.appraise_parcel(2).is_empty() and GameState.gold==wallet-junior_fee, "No duplicate appraisal")
	wallet=GameState.gold
	var quote := int(v.offer)
	var stock := GameState.count_all_owned(v.id)
	if preview.is_empty():
		GameState.add_gold(-wallet)
		_check(room._main.disabled and "钱币不足" in room._props.aside, "A short wallet reports the shortfall and disables payment")
		await _click(room._main)
		_check(room.phase == AuctionModal.Phase.OFFER and not EstateBusiness.visitor().done, "No receipt or delivery without payment")
		GameState.add_gold(wallet)
		var valid_path := SaveSystem.save_path
		SaveSystem.save_path = valid_path.path_join("unwritable/save.json")
		await _click(room._main)
		SaveSystem.save_path = valid_path
		_check(not EstateBusiness.visitor().done and GameState.gold == wallet and GameState.count_all_owned(v.id) == stock, "A failed save restores the buyer's wallet and stock")
		_check(room._props.object==room.PARCEL and not room._card.revealed and not room._warning.is_empty(), "Rollback leaves the parcel sealed")
	at = room._main.get_global_rect().get_center()
	_motion(at)
	_mouse(at,true)
	await _hold(10)
	_check(GameState.gold == wallet and not room._card.revealed, "Holding buy keeps the parcel sealed")
	_motion(at,true)
	_mouse(at,false)
	_check(room.phase==AuctionModal.Phase.LEAVING and GameState.gold==wallet-quote and AudioManager._last_play_ms.has("sfx_chest_open"), "Payment and opening happen on release")
	_check(room._card.revealed and GameState.count_all_owned(v.id) == stock + int(v.qty), "Revealed collectible delivered exactly once")
	_check(not EstateBusiness.parcel_bid(quote).is_empty() and GameState.gold==wallet-quote, "Cannot pay twice")
	await _snap("receipt")
	for i in 900:
		if room.phase==AuctionModal.Phase.DONE: break
		await get_tree().process_frame
	await _click(room._main)
	var next := EstateBusiness.visitor().duplicate(true)
	wallet = GameState.gold
	_check(room.phase==AuctionModal.Phase.ARRIVING and room._skip_entry.visible and room._skip_entry.has_focus(),"Second guest can skip the entrance")
	await _hold(4)
	_pad(JOY_BUTTON_A,true)
	await _hold(3)
	_check(room.phase==AuctionModal.Phase.ARRIVING,"Wait for button release")
	_pad(JOY_BUTTON_A,false)
	await _hold(3)
	_check(room.phase==AuctionModal.Phase.OFFER and not room._skip_entry.visible and room._walk==1.0,"Skip seats exactly one guest")
	_check(GameState.gold==wallet and next==EstateBusiness.visitor() and not next.done,"Skipping preserves offer, contents, and wallet")
	room.close_modal()
