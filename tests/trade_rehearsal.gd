extends "res://tests/counter_ui_rehearsal.gd"
## Exercise the five counter layouts with real mouse, shortcut and pad events.
var estate: HomesteadScene
var folder := OS.get_environment("LAF_STYLE_C")


func wait_frames(n := 6) -> void:
	for i in n: await get_tree().process_frame


func snap(id: String, panel: Control = null) -> void:
	await wait_frames(9)
	if panel != null:
		var bounds := panel.get_global_rect()
		_check(get_viewport().get_visible_rect().encloses(bounds),id+" "+str(bounds))
	for room in [estate.auction_modal,estate.gatehouse_modal]:
		if not room.visible: continue
		if room.gatehouse:
			for label in [room._speech,room._advice]:
				if not label.is_visible_in_tree(): continue
				_check(label.get_visible_line_count()==label.get_line_count(),id+" clipped "+label.text)
			var frame := Rect2(Vector2.ZERO,room._stage.size)
			var right: Rect2 = room._board.get_rect()
			_check(frame.encloses(right) and right.position.x>420,id+" ledger stays on the right")
		var keys: Array[Button] = []
		for child in room._stage.get_children():
			if child is Button and child.is_visible_in_tree():
				var rect: Rect2 = child.get_global_rect()
				_check(room._stage.get_global_rect().encloses(rect),id+" offscreen "+child.text)
				for other in keys:
					_check(not rect.intersects(other.get_global_rect()),id+" overlap "+child.text+" / "+other.text)
				keys.append(child)
	if folder.is_empty(): return
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	_check(img.get_size()==Vector2i(1920,1080),id+" resolution")
	_check(img.save_png(folder.path_join(id+".png"))==OK,id)
	if OS.get_environment("LAF_TRADE_MOVIE")=="1" and id not in ["sold","unsold"]:
		await wait_frames(68 if id in ["price","bids","estimate","buyer","receipt","reserve"] else 35)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path = "user://trade_view_%d.json"%OS.get_process_id()
	var lang := OS.get_environment("LAF_DETAIL_LANG")
	if lang in Loc.SUPPORTED_LANGS: Loc.set_language(lang,false)
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = 9
	GameState.patron_seed = 104729
	GameState.gold = 23546
	AudioManager.sfx_vol = 0.9
	AudioManager.master_vol = 1.0
	AudioManager.muted = false
	GameState.equip_item_by_id("primary","wpn_mlock_t5_dragoon")
	GameState.equip_item_by_id("helmet","helm_guild_deep")
	GameState.equip_item_by_id("armor","arm_guild_abyss")
	GameState.equip_item_by_id("legs","legs_guild_star")
	for id in ["find_royal_orrery","find_rail_regulator","wpn_shortsword","mod_brass_shroud","ore_iron","pot_heal"]:
		GameState.stash.add_item_auto(id,1)
	var h: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	estate = h
	add_child(h)
	await wait_frames()
	for id in ["find_pharmacy_tabletpress","find_burnisher_wheel","find_vent_anemometer","find_hand_crank_drill","find_bore_corer","relic_chalice","ore_bloodstone","gift_silk_amber"]:
		GameState.stash.add_item_auto(id,1)
	var hall := h.auction_modal
	hall.open_modal()
	await snap("shelf")
	_check(hall._view.choose.visible and hall._view.preview==0,"First preview is ready to price")
	await _click(hall._view.choose)
	_check(hall._selected==0 and not hall._view.choose.visible,"Price the preview without escrow")
	await snap("price",hall._price)
	var initial := hall._price.value()
	for i in 3:
		var step: int = [100,10,1][i]
		await _click(hall._price.up[i])
		_check(hall._price.value()==initial+step,"Each upper arrow increases its own coin")
		await _click(hall._price.down[i])
		_check(hall._price.value()==initial and EstateBusiness.auction().is_empty(),"Each lower arrow undoes one step without listing")
	hall._price.fill(99999999)
	for arrow in hall._price.up: _check(arrow.disabled,"Maximum price cannot be raised")
	await _click(hall._price_label)
	_check(hall._price.value()==initial,"Reset to suggestion after stepping")
	_check(hall._price.position.x+hall._price.size.x<=626,"price editor inside right column")
	_pad(JOY_BUTTON_Y,true)
	_pad(JOY_BUTTON_Y,false)
	_check(hall._lots[hall._selected].for_auction,"Y marks the selected item")
	hall._price.fill(roundi(hall.recommended*.75))
	await _click(hall._main)
	for i in 1150:
		if hall.phase in [AuctionModal.Phase.DECIDE,AuctionModal.Phase.DONE]: break
		await get_tree().process_frame
	_check(hall.phase==AuctionModal.Phase.DECIDE and hall._main.has_focus(),"safe focus after bidding")
	_check(not hall._floor.calls.is_empty() and hall._floor.calls.back().buyer==hall._lead and hall._floor.calls.back().amount==hall.offer,"Latest real bidder and amount pop together")
	await snap("bids",hall._ledger)
	var records := hall._ledger.entries.size()
	await wait_frames(100)
	_check(hall._floor.calls.is_empty() and hall._ledger.entries.size()==records,"Faded calls leave the price history intact")
	_key(KEY_SPACE)
	_check(hall.phase==AuctionModal.Phase.LEAVING and hall._props.deal_time>=0,"Space sells once")
	_check(hall._floor.calls.is_empty(),"No floating price covers the sale")
	await snap("sold")
	_check(hall._floor.sale_at>=0 and AudioManager._last_play_ms.has("sfx_sold"),"Sale light and gavel survive clearing the bid feed")
	_check(hall._floor.lighting.get_shader_parameter("plate")==hall._props.object,"The lit plate matches the sold item")
	await wait_frames(65)
	await snap("paid")
	await _click(hall._main)
	await wait_frames(5)
	await _click(hall._shelf.get_child(0))
	hall._price.fill(99999999)
	await _click(hall._main)
	# Sample the actual exit, not frame 43 (already DONE at 30 fps).
	for frame in 120:
		if hall.phase==AuctionModal.Phase.LEAVING: break
		await get_tree().process_frame
	_check(hall.phase==AuctionModal.Phase.LEAVING and hall._props.deal_time<0 and not hall._ledger.visible,"no buyer, no stale price or gold celebration")
	await snap("unsold")
	_check(hall._floor.sale_at<0 and AudioManager._last_play_ms.has("sfx_unsold"),"Unsold lot gets a quiet gavel without the sale light")
	await wait_frames(48)
	hall.close_modal()
	var shop := h.gatehouse_modal
	shop.open_modal()
	await wait_frames(55)
	await snap("seller")
	var before := GameState.gold
	var xy := shop._card.get_global_transform()*shop._card._site(0)
	_motion(xy)
	_mouse(xy,true)
	_mouse(xy,false)
	await wait_frames(60)
	_check(shop._card.windows.size()==1,"Directly touching the parcel uncovers one window")
	_mouse(xy,true)
	_mouse(xy,false)
	await wait_frames(28)
	_check(shop._card.windows.size()==1,"A second tap on the same window is free")
	var point := shop._card.get_global_transform()*shop._card._site(1)
	_motion(point)
	_mouse(point,true)
	_mouse(point,false)
	await wait_frames(60)
	_check(shop._card.found.size()==2 and GameState.gold==before,"two distinct clicks inspect two marks for free")
	await snap("lens")
	var seen := shop._card.windows.duplicate()
	shop.close_modal()
	_check(SaveSystem.load_game(),"Reload inspected parcel")
	shop.open_modal()
	_check(shop._card.windows==seen and seen.size()==2,"Scanned coordinates persist across reload")
	_pad(JOY_BUTTON_LEFT_SHOULDER,true)
	_pad(JOY_BUTTON_LEFT_SHOULDER,false)
	_check(shop._bid<shop.offer and shop._view.booth.cancel.visible,"pad adjustment opens price popup")
	var bid := shop._bid
	await _click(shop._view.booth.arrows[5])
	_check(shop._bid==bid-1 and GameState.gold==before,"change only copper")
	_key(KEY_ESCAPE)
	_check(shop._bid==shop.offer and GameState.gold==before and not shop._experts,"back cancels unsubmitted bid")
	await _click(shop._lens)
	_check(shop._junior.visible and shop._senior.visible,"both experts accessible")
	_check(shop._bid==bid-1 and shop._price.value()==bid-1,"same parcel restores draft without modifying the ask")
	await snap("expert")
	await _click(shop._senior)
	if shop.offer<EstateBusiness.SENIOR_APPRAISAL:
		_check(shop._confirm_tier==2 and GameState.gold==before,"Pricey opinion requires a second click")
		await _click(shop._senior)
	_check(EstateBusiness.visitor().get("expert",0)==2,"senior appraisal delivered")
	await snap("estimate")
	_check(shop._bid==bid-1,"appraisal keeps edited amount")
	await _click(shop._price.up[1])
	await _click(shop._price.up[2])
	_check(shop._bid==shop.offer and shop._price.up[2].disabled,"return to ask after appraisal")
	var due := shop.offer-EstateBusiness.appraisal_credit(EstateBusiness.visitor(),shop.offer)
	before = GameState.gold
	await _click(shop._main)
	for frame in 180:
		if shop.phase==AuctionModal.Phase.DONE: break
		await get_tree().process_frame
	_check(shop.phase==AuctionModal.Phase.DONE and GameState.gold==before-due,"buy now uses ask minus credit")
	await snap("receipt")
	shop.close_modal()
	# Separate fixture, never move an existing save back before the auction.
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	# A day-seven request from the abbey, with no changes to the visitor pool.
	GameState.patron_seed = 1101
	GameState.day = 7
	var v := EstateBusiness.visitor()
	_check(v.who==5,"buyer day")
	for i in 2: GameState.backpack.add_item_auto(v.id,1)
	shop.open_modal()
	await wait_frames(60)
	_check(shop.guest==5 and shop._view.stock>=1 and shop._main.has_focus(),"buyer has stock and safe initial focus")
	await snap("buyer")
	var cash := GameState.gold
	_key(KEY_H)
	_check(EstateBusiness.buyer_round(v)==1 and GameState.gold==cash,"first raise consumes one patience segment without payment")
	if not v.done:
		await snap("raised")
		shop.close_modal()
		_check(SaveSystem.load_game(),"reload after negotiation")
		shop.open_modal()
		_check(EstateBusiness.buyer_round(EstateBusiness.visitor())==1,"patience persists")
		_key(KEY_E)
		_check(GameState.gold==cash+shop.offer,"accepted buyer offer paid once")
	shop.close_modal()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = 7
	GameState.patron_seed = 1101
	var request := EstateBusiness.visitor()
	GameState.backpack.add_item_auto(request.id,1)
	shop.open_modal()
	await wait_frames(60)
	cash = GameState.gold
	shop._pass.grab_focus()
	_key(KEY_ENTER)
	_check(request.done and not request.accepted and GameState.gold==cash and EstateBusiness.request_stock(request.id)>0,"Enter on decline keeps the item and wallet intact")
	shop.close_modal()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day=7
	GameState.patron_seed=1101
	var buyer:=EstateBusiness.visitor()
	GameState.backpack.add_item_auto(buyer.id,1)
	var held:ItemInstance=EstateBusiness.request_supply(buyer.id).goods
	_check(EstateBusiness.toggle_lot(held).is_empty(),"Reserve the physical item")
	var held_uid:=held.uid
	GameState.stash.add_item_auto(buyer.id,1)
	shop.open_modal()
	await wait_frames(60)
	_check(shop._view.stock==1 and shop._view.supply.held==1,"Only free stock counts")
	await _click(shop._main)
	_check(buyer.accepted and EstateBusiness.request_stock(buyer.id)==0,"Sell only the spare")
	shop.close_modal()
	_check(SaveSystem.load_game(),"Reload protected inventory")
	var retained:=GameState.backpack.get_by_uid(held_uid)
	_check(retained!=null and retained.for_auction,"Marked copy survives the sale and reload")
	_check(EstateBusiness.request_supply(buyer.id).held==1,"Last reserved copy unavailable")
	# Exercise a fresh request with only the held copy left.
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.dismiss_guide()
	GameState.day=7
	GameState.patron_seed=1101
	buyer=EstateBusiness.visitor()
	GameState.stash.add_item_auto(buyer.id,1)
	held=EstateBusiness.request_supply(buyer.id).goods
	_check(EstateBusiness.toggle_lot(held).is_empty(),"Reserve only copy")
	shop.open_modal()
	await wait_frames(60)
	cash=GameState.gold
	_check(shop._main.disabled and shop._haggle.disabled and shop._view.stock==0,"No action can sell a protected lot")
	_check(not EstateBusiness.visit_action("deal").is_empty() and not buyer.done and held.for_auction and GameState.gold==cash,"Model refuses a reserved sale")
	shop.close_modal()
	for rate in [5,15]:
		for direct in [1,19,20,101,2688]:
			var target:=EstateBusiness.parity_price(direct,rate,5)
			var rules:={"commission_pct":rate}
			_check(target-EstateBusiness.commission_due(rules,target)>=direct+5 and target-1-EstateBusiness.commission_due(rules,target-1)<direct+5,"Exact parity after opening charge")
	var win:={"accepted":true,"who":1,"initial_offer":500,"offer":400,"resale_at_sale":450,"expert_fee":20}
	_check(EstateBusiness.find_result(win).stamp=="压价翻盘","Price decision turns a loss into a win")
	win.expert_fee=100
	_check(EstateBusiness.find_result(win).stamp=="" and EstateBusiness.find_result(win).gain==-50,"Loss after fees never celebrates")
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = 6
	GameState.patron_seed = 30*104729
	GameState.gold = 5000
	EstateBusiness.visitor()
	for i in 3:
		_check(EstateBusiness.visit_action("pass").is_empty() and EstateBusiness.next_visitor().is_empty(),"natural queue")
	shop.open_modal()
	await wait_frames(4)
	await snap("high")
	_key(KEY_1)
	await wait_frames(28)
	_key(KEY_2)
	await wait_frames(28)
	await snap("high_check")
	await _click(shop._lens)
	await _click(shop._view.booth.arrows[1])
	await _click(shop._view.booth.arrows[5])
	_check(shop._bid==shop.offer-101,"Gold and copper adjust independently")
	await snap("high_offer")
	_key(KEY_ESCAPE)
	await _click(shop._lens)
	_check(shop._bid==shop.offer-101 and shop._price.visible,"high offer persists until parcel changes")
	var wallet:=GameState.gold
	var marks:=shop._card.found.size()
	for unit in 3:
		await _click(shop._price.fields[unit])
		await wait_frames(2)
		_key(KEY_1+unit,49+unit)
		await wait_frames(2)
	_check(shop._bid==123 and shop._card.found.size()==marks,"typed digits replace gold, silver and copper without scanning")
	_key(KEY_ENTER,13)
	_check(shop._main.has_focus() and not EstateBusiness.visitor().done and GameState.gold==wallet,"Enter reviews the typed total without paying")
	await _click(shop._price.fields[0])
	_key(KEY_9,57)
	await wait_frames(2)
	_check(shop._bid>shop.offer and shop._main.disabled and GameState.gold==wallet,"oversized bid blocks payment only")
	_key(KEY_ESCAPE)
	_check(not shop._experts and shop._bid==shop.offer and GameState.gold==wallet,"cancel invalid draft restores safe buy-now")
	await _click(shop._main)
	await wait_frames(74)
	_check(shop._hold_lot.visible and shop._hold_lot.has_focus(),"eligible parcel offers reservation")
	await snap("reserve")
	_key(KEY_E)
	var lots := EstateBusiness.delivery(EstateBusiness.visitor())
	_check(not lots.is_empty() and lots[0].for_auction and lots[0]==EstateBusiness.lots()[0],"receipt reserves the actual lot")
	shop.close_modal()
	await _check_reveals(shop)
	# A legacy deal gets only the smaller follow-ups. An exhausted buyer
	# cannot be raised again, including after a save/reload.
	var legacy := {"haggled":true}
	_check(EstateBusiness.buyer_round(legacy)==1,"legacy haggle consumed")
	GameState.reset_new_game()
	GameState.day = 7
	var exhausted := EstateBusiness.visitor()
	exhausted.haggled=true
	exhausted.buyer_round=3
	var last := int(exhausted.offer)
	_check(not EstateBusiness.visit_action("haggle").is_empty() and exhausted.offer==last,"raise cap enforced by model")
	SaveSystem.delete_save()
	h.queue_free()
	await wait_frames()
	print("TRADE VIEW | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)


func _check_reveals(shop: AuctionModal) -> void:
	# Real day-18 offers. Cross-check once-only cues, frozen quotes and re-entry.
	for pick in [[1228,"twins",358],[180,"loss",-788],[4634,"flip",113]]:
		GameState.reset_new_game()
		GameState.prologue_seen=true
		GameState.dismiss_guide()
		GameState.guide_state.story={"stage":"done"}
		GameState.day=18
		GameState.gold=5000
		GameState.patron_seed=pick[0]
		var cue: String="sfx_counter_"+pick[1]
		AudioManager._last_play_ms.erase(cue)
		shop.open_modal()
		await wait_frames(55)
		var parcel:=EstateBusiness.visitor()
		var single:=EstateBusiness.resale_value(parcel.id)
		if pick[1]=="flip":
			_key(KEY_2)
			await wait_frames(40)
			await _click(shop._lens)
			for i in 2: await _click(shop._view.booth.arrows[1])
		await _click(shop._main)
		var booth=shop._view.booth
		for frame in 300:
			if booth.reveal_at>=0 or shop.phase==AuctionModal.Phase.DONE: break
			await get_tree().process_frame
		_check(booth.reveal_at>=0 and not AudioManager._last_play_ms.has(cue),"No payoff at unseal "+cue)
		if pick[1]=="twins":
			_check(booth._quote(.4)==single and single<booth._quote(2.),"First appraisal does not leak the pair")
			_check(parcel.delivered.size()==2,"Both pieces delivered at purchase")
		for frame in 300:
			if shop.phase==AuctionModal.Phase.DONE: break
			await get_tree().process_frame
		_check(shop.phase==AuctionModal.Phase.DONE and AudioManager._last_play_ms.has(cue),"Reveal finishes with "+cue)
		var receipt:=EstateBusiness.find_result(parcel)
		_check(receipt.gain==pick[2] and GameState.gold==5000-int(receipt.paid),"No cash award "+cue)
		shop.close_modal()
		AudioManager._last_play_ms.erase(cue)
		_check(SaveSystem.load_game(),"Reload settled parcel")
		shop.open_modal()
		await wait_frames(5)
		_check(booth.reveal_at<0 and booth.find==receipt and not AudioManager._last_play_ms.has(cue),"Silent re-entry "+cue)
		shop.close_modal()
