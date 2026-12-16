extends Node
## Run actual UI scenes with an isolated fixture. Set LAF_STYLE_C to export native PNGs.
var folder := OS.get_environment("LAF_STYLE_C")
var failures := 0


func wait_frames(n := 6) -> void:
	for i in n: await get_tree().process_frame


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func snap(id: String, panel: Control = null) -> void:
	await wait_frames(9)
	if panel != null:
		var bounds := panel.get_global_rect()
		check(get_viewport().get_visible_rect().encloses(bounds),id+" "+str(bounds))
	if folder.is_empty(): return
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	check(img.get_size()==Vector2i(1920,1080),id+" resolution")
	check(img.save_png(folder.path_join(id+".png"))==OK,id)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path = "user://style_c_%d.json"%OS.get_process_id()
	var lang := OS.get_environment("LAF_DETAIL_LANG")
	if lang in Loc.SUPPORTED_LANGS: Loc.set_language(lang,false)
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = 9
	GameState.patron_seed = 104729
	GameState.gold = 23546
	GameState.equip_item_by_id("primary","wpn_mlock_t5_dragoon")
	GameState.equip_item_by_id("helmet","helm_guild_deep")
	GameState.equip_item_by_id("armor","arm_guild_abyss")
	GameState.equip_item_by_id("legs","legs_guild_star")
	for id in ["find_royal_orrery","find_rail_regulator","wpn_shortsword","mod_brass_shroud","ore_iron","pot_heal"]:
		GameState.stash.add_item_auto(id,1)
	var h: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(h)
	await wait_frames()
	var lift := h.departure_modal
	for id in GameState.girls_state:
		GameState.girls_state[id].status="visiting"
	lift.open_modal()
	lift._buttons.crypt.pressed.emit()
	lift._launch.grab_focus()
	await snap("dispatch",lift._panel)
	check(lift._company.get_child_count()>1,"available companions")
	if lift._company.get_child_count()>1:
		var before := GameState.active_partner_id
		lift._company.get_child(1).pressed.emit()
		await wait_frames()
		check(GameState.active_partner_id!=before,"pact changed")
		lift._change_partner(before)
		check(GameState.active_partner_id==before,"pact restored")
	lift.close_modal()
	var shop := h.shop_modal
	for kind in ["smith","alchemy","furniture"]:
		shop.open_shop(kind)
		await snap(kind,shop._panel)
		if kind=="smith":
			shop._set_filter("armor")
			await snap("armor",shop._panel)
			shop._inspect_button.button_pressed=true
			await snap("armor_compare",shop._panel)
			shop._set_section("sell")
			await snap("sell",shop._panel)
		shop.close_modal()
	var forge := h.workbench_modal
	for page in [0,4]:
		forge.open_tab(page)
		await snap("forge" if page==0 else "loadout",forge._panel)
		if page==0:
			var rack := forge._list_box.find_child("GearRack",true,false)
			var id := forge._gear_uid
			rack.get_child(0).get_child(1).pressed.emit()
			await wait_frames()
			check(forge._gear_uid!=id,"pick from rack")
			rack = forge._list_box.find_child("GearRack",true,false)
			rack.get_child(0).get_child(0).pressed.emit()
			await wait_frames()
			for b: Button in forge._forge_footer.find_children("*","Button",true,false):
				if b.disabled: continue
				b.grab_focus()
				b.button_down.emit()
				await wait_frames(68)
				check(forge._last_forge_uid==id,"hold to reforge")
				await snap("reforged",forge._panel)
				break
		forge.close_modal()
	for id in ["gift_blood_wine","relic_chalice","ore_bloodstone","gift_silk_amber"]:
		GameState.stash.add_item_auto(id,1)
	h.romance_modal.open_for_girl("vivian")
	await snap("bond")
	h.romance_modal._tabs[1].pressed.emit()
	await snap("gift")
	h.romance_modal.close_modal()
	h.lord_book.open_modal("smith")
	await snap("journal")
	var book := h.lord_book.page.get_node_or_null("TaxBook")
	check(book!=null,"tax shortcut available")
	if book:
		book.pressed.emit()
		await wait_frames()
		check(forge.visible and forge.current_tab==5 and not h.lord_book.visible,"journal to accounts")
		forge.close_modal()
	else: h.lord_book.close_modal()
	var hall := h.auction_modal
	hall.open_modal()
	await snap("auction")
	if hall._shelf.get_child_count()>0:
		hall._shelf.get_child(0).pressed.emit()
		await snap("price")
		hall._price.fill(roundi(hall.recommended*.75))
		hall._main.pressed.emit()
		for i in 960:
			if hall.phase in [AuctionModal.Phase.DECIDE,AuctionModal.Phase.DONE] or (hall.phase==AuctionModal.Phase.OFFER and hall._ledger.entries.size()>=3): break
			await get_tree().process_frame
		print("Bids ",hall._ledger.entries.size()," phase ",hall.phase)
		if hall.phase in [AuctionModal.Phase.DECIDE,AuctionModal.Phase.OFFER]:
			await snap("bids",hall._ledger)
			check(hall._ledger.visible,"visible bids")
	hall.close_modal()
	var counter := h.gatehouse_modal
	counter.open_modal()
	await wait_frames()
	for i in 350:
		if counter.phase==AuctionModal.Phase.OFFER: break
		await get_tree().process_frame
	await snap("pawn")
	if counter._look.visible:
		var cash := GameState.gold
		counter._lens.pressed.emit()
		counter._view.booth.adjust(2,-1)
		check(counter._bid==maxi(1,counter.offer-1) and cash==GameState.gold,"bid preview")
		counter._view.booth.cancel.pressed.emit()
		counter._look.pressed.emit()
		for i in 2:
			counter._card.examine(counter._card._site(i))
			await wait_frames(64)
		await snap("lens",counter._card)
	counter.close_modal()
	var finds := []
	var total := 0
	for id in ItemDB.get_items_by_cat("loot").slice(0,23):
		var value := int(ItemDB.get_item(id).sell_value)
		finds.append({"id":id,"qty":1,"uid":0,"remaining":0,"value":value})
		total += value
	GameState.last_raid_report={"extracted":true,"route":"crypt","day_completed":8,"max_depth_m":89,"blocks_mined":17,"kills":11,"finds":finds,"finds_value":total}
	h.report_modal.open_modal()
	await wait_frames(118)
	await snap("report",h.report_modal._body.get_parent())
	h.report_modal.close_modal()
	var funds := GameState.gold
	GameState.gold=roundi(EstateBusiness.current_tax_target()*.72)
	GameState.backpack.clear()
	finds.clear()
	total=0
	for id in ["find_rail_regulator","ore_iron","ore_copper","find_royal_orrery"]:
		GameState.backpack.add_item_auto(id,3 if id.begins_with("ore") else 1,false,true,true)
	for item in GameState.backpack.items:
		var value := item.count*item.unit_value()
		finds.append({"id":item.def_id,"qty":item.count,"uid":item.uid,"remaining":item.count,"value":value})
		total+=value
	GameState.last_raid_report={"extracted":true,"route":"crypt","day_completed":8,"max_depth_m":89,"blocks_mined":17,"kills":11,"finds":finds,"finds_value":total}
	var slip := h.report_modal
	slip.open_modal()
	await wait_frames(110)
	await snap("revenue",slip._body.get_parent())
	check(slip._sell.visible and slip._store.visible and slip._auction_btn.visible,"live return actions")
	var cash_before := GameState.gold
	slip._settle_return(slip._cash_quote,true)
	await wait_frames()
	check(GameState.gold>cash_before,"sale credited")
	var gauge := slip._reserves.get_child(1) as ProgressBar
	var due := EstateBusiness.current_tax_target()
	check(gauge.value==minf(100,floorf(100.0*GameState.gold/due)),"reserves after sale")
	slip.close_modal()
	var losses := {}
	total=0
	for id in ItemDB.get_items_by_cat("loot").slice(25,36):
		var value := int(ItemDB.get_item(id).sell_value)
		losses[id]={"qty":1,"value":value}
		total+=value
	GameState.last_raid_report={"extracted":false,"route":"crypt","day_completed":8,"loss_cause":"矿坑哥布林投弹手",
		"lost_items":losses.size(),"lost_value":total,"losses":losses,"protected_items":{"safe":{"find_rail_regulator":1,"ore_iron":3},"insured":{"helm_guild_deep":1}},"finds":[]}
	slip.open_modal()
	await wait_frames(110)
	await snap("loss",slip._body.get_parent())
	slip.close_modal()
	GameState.gold=funds
	h.queue_free()
	await wait_frames()
	if not folder.is_empty():
		var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate()
		add_child(raid)
		await wait_frames(26)
		await snap("mine")
		check(raid.hud._hotbar.position.y>270,"mine tools at bottom")
		check(raid.hud._vitals.position.x<20,"vitals anchored left")
		raid.inv_modal.open_modal(false)
		await snap("field_pack")
		check(raid.hud._vitals.is_ancestor_of(raid.hud._time_lbl) and raid.hud._time_lbl.is_visible_in_tree(),"clock stays between equipment rails")
		raid.inv_modal.close_modal()
		await wait_frames()
		check(raid.hud._route_clock.is_ancestor_of(raid.hud._time_lbl) and raid.hud._time_lbl.is_visible_in_tree(),"return clock to map")
	print("STYLE C | ",failures," failures")
	AudioManager.quit_game(1 if failures else 0)
