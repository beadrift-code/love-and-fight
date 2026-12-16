extends RefCounted


static func run(host: Node, check: Callable) -> void:
	_gallery(host, check)
	_trades_and_rooms(host, check)
	_deliveries_and_gifts(host, check)


static func _gallery(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.backpack.clear()
	var book := WorkbenchModal.new()
	host.add_child(book)
	var base := GameState.get_accessory_modifiers()
	var all_mounted := true
	var stats_work := true
	var chest := GridInventory.new(4, 4)
	for id: String in EstateCollection.AURAS:
		GameState.prepare_night_raid(801)
		chest.stock_loot(id)
		chest.items[0].searched = true
		var carried := chest.transfer_to(chest.items[0], GameState.backpack)
		var receipt := GameState.complete_raid_extraction("古堡升降井", 0, 0, 80)
		book.open_gallery()
		# The item just brought home is the first ready exhibit.
		var card: Control = book._list_box.get_child(1)
		var preview := card.find_child("InspectExhibit", true, false) as Button
		var image := preview.find_children("*", "TextureRect", true, false)[0] as TextureRect
		check.call(image.texture == InventorySkin.item_preview(id) and image.texture.get_width() >= 256, "Gallery uses inspection artwork for " + id)
		preview.pressed.emit()
		check.call(book._museum_selected == id and not id in GameState.displayed_trophies, "Inspecting a relic opens its detail without mounting it")
		book._museum_open("")
		card = book._list_box.get_child(1)
		var button := card.find_child("MountExhibit", true, false) as Button
		var names := card.find_children("*", "Label", true, false)
		all_mounted = all_mounted and carried == 1 and id in receipt.first_reds and not button.disabled
		all_mounted = all_mounted and names.any(func(label: Label): return label.text == ItemDB.get_item(id).name)
		button.pressed.emit()
		var aura: Dictionary = EstateCollection.AURAS[id]
		stats_work = stats_work and is_equal_approx(GameState.get_accessory_modifiers()[aura.stat], base[aura.stat] + aura.value)
		all_mounted = all_mounted and id in GameState.displayed_trophies and GameState.count_all_owned(id) == 0
	check.call(all_mounted, "All nine physical reds can be looted, extracted, stamped and mounted using the actual gallery button")
	check.call(stats_work, "Every red enables its advertised independent modifier after mounting")
	var active := GameState.get_accessory_modifiers()
	GameState.stash.add_item_auto("find_oldmoon_astrolabe")
	check.call(not GameState.mount_trophy_to_pedestal("find_oldmoon_astrolabe").ok and GameState.stash.count_def("find_oldmoon_astrolabe") == 1 and GameState.get_accessory_modifiers() == active, "A second copy stays available to sell and does not multiply the permanent aura")
	GameState.reset_new_game()
	var restored := SaveSystem.load_game()
	check.call(restored and GameState.displayed_trophies.size() == 9 and GameState.get_accessory_modifiers() == active, "The last gallery action saves all nine exhibits and auras to disk")
	GameState.last_raid_report.clear()
	GameState.prologue_seen = true
	var home := HomesteadScene.new()
	host.add_child(home)
	home.manor.open()
	var stage := home.manor.stage
	var gallery: Dictionary = stage.Layout.pieces(0).filter(func(p): return p.furn_id==stage.Layout.GALLERY)[0]
	var textures := {}
	var bounds: Array[Rect2] = []
	var visible_exhibits := true
	for slot in stage.gallery_slots(gallery):
		var rect: Rect2 = slot.rect
		visible_exhibits = visible_exhibits and bounds.all(func(other: Rect2): return not other.intersects(rect))
		bounds.append(rect)
		textures[slot.texture] = true
	check.call(visible_exhibits and textures.size()==9,"Nine distinct mounted relics are visible on the indoor stepped display after reloading")
	stage.actor = stage.Layout.point(gallery)+Vector2(0,-1)
	home.manor._interact()
	check.call(home.workbench_modal.visible and home.workbench_modal.current_tab == 2 and home.workbench_modal._show_pedestals, "The physical gallery opens its own exhibit page")
	home.free()
	book.free()


static func _trades_and_rooms(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.gold = 1000
	var shop := ShopModal.new()
	host.add_child(shop)
	shop.open_shop("smith")
	shop._set_section("barter")
	shop._select("smith_fasteners")
	GameState.stash.add_item_auto("find_washer_stack")
	GameState.backpack.add_item_auto("find_cotter_pin")
	var before := GameState.count_all_owned("item_lockpick")
	shop._transact()
	check.call(shop._action.disabled and GameState.stash.count_def("find_washer_stack") == 1 and GameState.count_all_owned("item_lockpick") == before, "A missing trade component leaves every supplied item in place")
	GameState.stash.add_item_auto("find_cotter_pin")
	shop.refresh_shop()
	check.call(not shop._action.disabled and not GameState.trade_collectibles("alchemy","smith_fasteners").ok, "Only the merchant displaying the complete item offer can execute the exchange")
	shop._action.pressed.emit()
	check.call(GameState.gold == 1000 and GameState.count_all_owned("item_lockpick") == before + 2 and GameState.count_all_owned("find_cotter_pin") == 0 and GameState.stash.count_def("find_washer_stack") == 0, "The pictured barter uses goods across inventories and never charges coins")
	GameState.stash.add_item_auto("find_printer_slug")
	var ammo := GameState.count_all_owned("ammo_lead")
	check.call(GameState.craft_supply_from_ores("foundry_type").ok and GameState.count_all_owned("ammo_lead") == ammo + 18 and not GameState.craft_supply_from_ores("foundry_type").ok, "A recovered printing slug supplies one actual batch of rounds")
	shop.open_shop("furniture")
	shop._set_section("rooms")
	shop._select("room2")
	var full := int(GameState.lair_rooms[2].unlock_cost)
	check.call(int(shop._offers.room2.price) == full and not shop._own_materials.button_pressed, "The ordinary room purchase keeps its full-cash price")
	shop._own_materials.button_pressed = true
	GameState.gold = full - int(EstateCollection.ROOM_MATERIALS[2].credit)
	GameState.stash.add_item_auto("find_spur_gear")
	shop._transact()
	check.call(not GameState.lair_rooms[2].unlocked and GameState.stash.count_def("find_spur_gear") == 1 and shop._action.disabled, "A quoted material discount cannot charge the customer or take partial fittings")
	GameState.stash.add_item_auto("find_rail_spike", 2)
	shop.refresh_shop()
	shop._action.pressed.emit()
	check.call(GameState.lair_rooms[2].unlocked and GameState.gold == 0 and not shop._offers.has("room2") and GameState.count_all_owned("find_rail_spike") == 0 and GameState.count_all_owned("find_spur_gear") == 0, "The woodworker accepts the stated fittings and deducts exactly the reduced price")
	shop.free()


static func _deliveries_and_gifts(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	var q := GameState.active_quests.back() as Dictionary
	var order := str(q.id)
	GameState.record_quest_progress("delivery", 99)
	check.call(not GameState.claim_quest_reward(2).ok, "Activity events cannot stand in for a physical item delivery")
	GameState.prepare_night_raid(81)
	var chest := GridInventory.new(3, 3)
	chest.stock_loot(q.item)
	chest.items[0].searched = true
	chest.transfer_to(chest.items[0], GameState.backpack)
	GameState.complete_raid_extraction("付费矿车", 0, 0, 21)
	var reload_ok := SaveSystem.load_game()
	q = GameState.active_quests.back()
	check.call(reload_ok and GameState.day == 2 and q.id == order and GameState.quest_progress(q) == 1, "Extracting and reloading retains the same named commission until hand-in")
	var book := WorkbenchModal.new()
	host.add_child(book)
	book.open_tab(1)
	var hand_in := book._list_box.get_child(2).find_children("*", "Button", true, false)[0] as Button
	var gold := GameState.gold
	hand_in.pressed.emit()
	check.call(book.has_node("SaleConfirmation") and not q.claimed and GameState.gold==gold,"Preview material spend")
	book.get_node("SaleConfirmation")._back.pressed.emit()
	check.call(GameState.count_all_owned(q.item)>0 and not q.claimed,"Cancel keeps the material")
	hand_in.pressed.emit()
	book.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(q.claimed and GameState.gold == gold + int(q.reward_gold) and GameState.count_all_owned(q.item) == 0 and not GameState.claim_quest_reward(2).ok, "Hand-in spends the requested item and pays the pictured bounty just once")
	GameState._roll_daily_quests()
	check.call(GameState.active_quests.back().id != order, "Completing an order releases the next named delivery")
	book.free()
	GameState.gold = 1000
	var box: ItemInstance = GameState.buy_stash_case("case_curios").item
	box.case_inventory().add_item_auto("find_frost_decanter")
	var romance := RomanceModal.new()
	host.add_child(romance)
	romance.open_for_girl("vivian")
	var gifts := romance._gifts_box.find_children("*", "Button", true, false)
	var available := gifts.filter(func(b: Button): return "霜枝醒酒壶" in b.text)
	if not available.is_empty(): (available[0] as Button).pressed.emit()
	check.call(not available.is_empty() and GameState.girls_state.vivian.gifted_today and GameState.count_all_owned("find_frost_decanter") == 0, "The in-game gift menu finds and consumes a resident's favored antique inside the curio case")
	romance.free()
