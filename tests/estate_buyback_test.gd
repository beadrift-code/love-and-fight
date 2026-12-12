extends RefCounted

const RED := "find_oldmoon_astrolabe"


static func run(host: Node, check: Callable) -> void:
	_bulk_rules(host, check)
	_case_sales(host, check)
	_failed_writes(host, check)
	_current_receipt(host, check)
	GameState.reset_new_game()


static func _put(grid: GridInventory, id: String, count := 1, searched := true, insured := false) -> ItemInstance:
	var item := ItemInstance.create(id, count, insured, searched)
	var placed := grid.try_place_instance_auto(item)
	assert(placed, "Could not stock buyback fixture " + id)
	return item


static func _source(shop: ShopModal, source: int) -> bool:
	for index in shop._source_picker.item_count:
		if shop._source_picker.get_item_metadata(index) == source:
			shop._source_picker.select(index)
			shop._source_picker.item_selected.emit(index)
			return true
	return false


static func _bulk_rules(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.backpack.clear()
	GameState.stash.clear()
	var red := _put(GameState.backpack, RED)
	var heirloom := _put(GameState.backpack, "find_tide_clock")
	var gift := _put(GameState.backpack, "find_goblet_marker")
	var blade := _put(GameState.backpack, "wpn_shortsword")
	var sealed := _put(GameState.backpack, "ore_iron", 2, false)
	var iron := _put(GameState.backpack, "ore_iron", 2)
	var antique := _put(GameState.backpack, "find_star_sextant")
	var stored := _put(GameState.stash, "ore_iron")
	var all_match := true
	var finds := 0
	for def: Dictionary in ItemDB.ITEMS.values():
		if def.cat != "loot": continue
		finds += 1
		var eligible: bool = def.rarity <= 4 and int(def.get("gift_affection", 0)) == 0
		if (GameState.loot_buyback_price(def.id, "smith") >= 0) != eligible: all_match = false
	check.call(finds == 450 and all_match, "All 450 catalogue entries use the same white-to-purple, non-gift bulk-buyback rule")
	var shop := ShopModal.new()
	host.add_child(shop)
	shop.open_shop("alchemy")
	shop._set_section("sell")
	check.call(shop._offers.has("sell%d" % heirloom.uid) and shop._offers.has("sell%d" % red.uid) and not shop._offers.has("sell%d" % sealed.uid)
		and shop._batch_quote.count == 3 and shop._batch_quote.gold == 314,
		"The counter lists identified prestige pieces individually and batches only two 34-copper ores and the 246-copper antique")
	var balance := GameState.gold
	shop._select("sell%d" % iron.uid)
	iron.count = 3
	shop._action.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(shop._status.text == EstateBuyback.CHANGED and GameState.gold == balance and GameState.backpack.get_by_uid(iron.uid) == iron
		and shop._offers[shop._selection].price == 102, "A larger stack must be requoted; its previous button cannot sell the extra unit")
	var replacement := ItemInstance.create(antique.def_id)
	GameState.backpack.remove_by_uid(antique.uid)
	GameState.backpack.try_place_instance_auto(replacement)
	shop._sell_all.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(shop._status.text == EstateBuyback.CHANGED and GameState.gold == balance and GameState.backpack.get_by_uid(replacement.uid) == replacement,
		"Replacing a quoted stack by another specimen of the same value invalidates a batch")
	shop._sell_all.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(GameState.gold == balance + 348 and GameState.merchant_spent.alchemy == 348 and not shop._sell_all.visible
		and GameState.backpack.get_by_uid(iron.uid) == null and GameState.backpack.get_by_uid(replacement.uid) == null,
		"The refreshed batch settles the exact displayed amount and reputation once")
	var protected := true
	for item in [red, heirloom, gift, blade, sealed]:
		if GameState.backpack.get_by_uid(item.uid) != item: protected = false
	check.call(protected and GameState.stash.get_by_uid(stored.uid) == stored and EstateBuyback.quote("alchemy", EstateBuyback.WAREHOUSE).is_empty(),
		"Bulk sales preserve unopened stock, gifts, equipment, gold and red pieces, and every warehouse shelf")
	shop.free()
	var inventory := InventoryModal.new()
	host.add_child(inventory)
	inventory.open_modal(true)
	check.call(inventory._sell_btn.disabled and GameState.sell_all_backpack_loot("smith").count == 0, "Warehouse shortcut and legacy bulk API both leave protected backpack items alone")
	var ordinary := _put(GameState.backpack, "ore_iron")
	var old_gold := GameState.gold
	ordinary.count = 2
	inventory._sell_btn.pressed.emit()
	inventory.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(inventory._info_lbl.text == EstateBuyback.CHANGED and GameState.gold == old_gold, "Warehouse shortcut uses the shown quote on a stale stack")
	inventory._sell_btn.pressed.emit()
	inventory.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(GameState.gold == old_gold + 56 and inventory._sell_btn.disabled and GameState.backpack.get_by_uid(sealed.uid) == sealed,
		"The inventory shortcut sells the refreshed two-unit stack without opening or selling the sealed one")
	inventory.close_modal()
	inventory.free()


static func _case_sales(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.stash.clear()
	GameState.backpack.clear()
	var left := _put(GameState.stash, "case_curios")
	var right := _put(GameState.stash, "case_curios")
	var empty := _put(GameState.stash, "case_medical")
	var left_copy := _put(left.case_inventory(), RED, 1, true, true)
	left_copy.treasure_revealed = true
	var right_copy := _put(right.case_inventory(), RED)
	var clock := _put(right.case_inventory(), "find_tide_clock")
	var dark := _put(GameState.stash, RED, 1, false)
	var loose := _put(GameState.stash, "ore_iron")
	var gear := _put(GameState.stash, "wpn_shortsword")
	gear.sockets.grip = ItemInstance.create("mod_lead_pommel").to_dict()
	GameState.museum_collection[RED] = 2
	GameState.discover_item(RED)
	while GameState.backpack.free_cells() > 0:
		_put(GameState.backpack, "ore_iron", 10)
	var shop := ShopModal.new()
	host.add_child(shop)
	var balances := []
	var cursor := ItemInstance._next_uid
	var before := GameState.to_save_dict()
	for kind: String in ["smith", "alchemy", "furniture"]:
		shop.open_shop(kind)
		shop._set_section("sell")
		var has_loose := _source(shop, EstateBuyback.WAREHOUSE) and shop._offers.has("sell%d" % loose.uid) and not shop._offers.has("sell%d" % dark.uid)
		var has_right := _source(shop, right.uid) and shop._offers.has("sell%d" % right_copy.uid) and not shop._sell_all.visible
		if has_loose and has_right: balances.append(shop._offers["sell%d" % right_copy.uid].price)
	check.call(balances == [2190,2190,2628] and shop._source_picker.item_count == 5 and "%d,%d" % [right.gx+1,right.gy+1] in shop._source_picker.text,
		"Each counter can inspect loose warehouse goods and distinguish two identical cases by their cells while applying its actual premium")
	check.call(GameState.to_save_dict() == before and ItemInstance._next_uid == cursor and empty._case_grid == null and GameState.exhibit_stock()[RED].count == 2,
		"Browsing does not materialize an empty case, allocate new items or count a sealed duplicate for the gallery")
	_source(shop, EstateBuyback.WAREHOUSE)
	shop._tiles["sell%d" % gear.uid].grab_focus()
	var gear_quote: int = shop._offers[shop._selection].price
	gear.sockets.grip = ItemInstance.create("mod_lead_pommel").to_dict()
	shop._action.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(shop._status.text == EstateBuyback.CHANGED and shop._offers[shop._selection].price == gear_quote and GameState.stash.get_by_uid(gear.uid) == gear,
		"Substituting an equally valuable attached physical part requires a new gear quote")
	_source(shop, right.uid)
	shop._tiles["sell%d" % right_copy.uid].grab_focus()
	check.call("持有 2 件" in shop._facts.text and "尚未陈列" in shop._facts.text, "The estate displays the identified copies still available before a red sale")
	var balance := GameState.gold
	GameState.equip_slots.acc1 = ItemInstance.create("acc_greedy_coin")
	shop._action.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(shop._status.text == EstateBuyback.CHANGED and GameState.gold == balance and shop._offers[shop._selection].price == roundi(2628.0 * 1.18),
		"Changing a trader accessory updates the displayed price without prematurely selling the red")
	GameState.equip_slots.acc1 = null
	shop.refresh_shop()
	GameState.stash.remove_by_uid(right.uid)
	shop._action.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(GameState.gold == balance and right.case_inventory().get_by_uid(right_copy.uid) == right_copy and shop._status.text == EstateBuyback.CHANGED,
		"A case removed from the warehouse cannot sell through a lingering UI reference")
	GameState.stash.try_place_instance_auto(right)
	shop.refresh_shop()
	_source(shop, right.uid)
	shop._tiles["sell%d" % right_copy.uid].grab_focus()
	var old_quote: Dictionary = shop._offers[shop._selection].quote
	shop._action.pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	shop._action.pressed.emit()
	check.call(not EstateBuyback.settle(old_quote).ok and shop._selection == "" and right.case_inventory().get_by_uid(clock.uid) == clock
		and GameState.gold == balance + 2628 and GameState.merchant_spent.furniture == 2628, "Selling one physical red clears the selection and cannot sell its neighbour on a second press")
	shop.free()
	check.call(SaveSystem.load_game() and GameState.stash.get_by_uid(right.uid).case_inventory().get_by_uid(right_copy.uid) == null
		and GameState.stash.get_by_uid(left.uid).case_inventory().get_by_uid(left_copy.uid).to_dict() == left_copy.to_dict()
		and GameState.gold == balance + 2628 and GameState.museum_collection[RED] == 2,
		"Reloading a full pack keeps the sale and premium, the other insured red, its reveal, and both previous collection stamps")
	var gallery := GameState.mount_trophy_to_pedestal(RED)
	check.call(gallery.ok and SaveSystem.load_game() and GameState.stash.get_by_uid(dark.uid) != null and GameState.exhibit_stock().get(RED, {}).is_empty()
		and RED in GameState.displayed_trophies and is_equal_approx(GameState.get_accessory_modifiers().fog_radius_bonus, 0.1),
		"The remaining identified red mounts from its case, leaving the sealed specimen untouched after reloading")


static func _failed_writes(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.backpack.clear()
	GameState.stash.clear()
	var box := _put(GameState.stash, "case_curios")
	var red := _put(box.case_inventory(), RED)
	var sealed := _put(GameState.backpack, RED, 1, false)
	var ore := _put(GameState.backpack, "ore_iron", 2)
	red.raid_count = 1
	GameState.last_raid_report = {"title":"归来", "extracted":true, "loot_value":56}
	check.call(SaveSystem.save_game(), "The protected transaction fixture saves the legacy return slip")
	var state := GameState.to_save_dict()
	var disk := FileAccess.get_file_as_string(SaveSystem.save_path)
	var blocked_path := ProjectSettings.globalize_path(SaveSystem.save_path) + ".%d.tmp" % OS.get_process_id()
	var blocked := DirAccess.make_dir_absolute(blocked_path) == OK
	check.call(blocked, "The isolated save destination can simulate a denied write")
	if not blocked: return
	var shown := EstateBuyback.quote("furniture", box.uid, red.uid)
	var sale := EstateBuyback.settle(shown)
	check.call(not sale.ok and sale.count == 0 and GameState.to_save_dict() == state and box.case_inventory().get_by_uid(red.uid) == red,
		"A failed sale write restores inventory order, exact object, currency and merchant standing")
	var display := GameState.mount_trophy_to_pedestal(RED)
	check.call(not display.ok and GameState.to_save_dict() == state and FileAccess.get_file_as_string(SaveSystem.save_path) == disk,
		"A failed gallery write restores the physical item, expedition provenance, discovery and aura without touching the existing file")
	var report := RaidReportModal.new()
	host.add_child(report)
	report.open_modal()
	report._sell.pressed.emit()
	report.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(report.visible and "存档写入失败" in report._notice.text and GameState.backpack.get_by_uid(ore.uid) == ore and GameState.to_save_dict() == state,
		"The legacy receipt stays open with its original stock and balance when a buyback cannot be saved")
	DirAccess.remove_absolute(blocked_path)
	report._sell.pressed.emit()
	report.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call(not report.visible and SaveSystem.load_game() and GameState.gold == int(state.gold)+56 and GameState.last_raid_report.is_empty()
		and GameState.backpack.get_by_uid(ore.uid) == null and GameState.backpack.get_by_uid(sealed.uid) != null,
		"Retrying the old receipt once after recovery saves exactly its ordinary ore and closes the receipt")
	report.free()
	var sale_retry := EstateBuyback.settle(shown)
	check.call(sale_retry.ok and sale_retry.gold == 2628 and not EstateBuyback.settle(shown).ok and not GameState.mount_trophy_to_pedestal(RED).ok,
		"Retrying the original case quote after disk recovery succeeds once; a sealed copy alone cannot activate the gallery")


static func _current_receipt(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.backpack.clear()
	GameState.stash.clear()
	var parts := _put(GameState.stash, "case_parts")
	var curios := _put(GameState.stash, "case_curios")
	var stock := parts.case_inventory()
	var almost := _put(stock, "ore_iron", 9)
	while stock.free_cells() > 0: _put(stock, "mod_lead_pommel")
	var iron := _put(GameState.backpack, "ore_iron", 3)
	var red := _put(GameState.backpack, RED)
	var entries := [{"uid":iron.uid,"id":iron.def_id,"qty":2,"remaining":2,"value":56},
		{"uid":red.uid,"id":red.def_id,"qty":1,"remaining":1,"value":2190}]
	GameState.last_raid_report = {"extracted":true,"title":"归来","finds":entries,"first_reds":[RED]}
	var slip := RaidReportModal.new()
	host.add_child(slip)
	slip.open_modal()
	var cursor := ItemInstance._next_uid
	var balance := GameState.gold
	iron.count = 4
	slip._sell.pressed.emit()
	slip.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call("核对新回执" in slip._notice.text and GameState.gold == balance and iron.count == 4 and entries[0].remaining == 2,
		"The current receipt also declines a stale quote, even when changing the home units leaves its total sale price identical")
	GameState.stash.place_instance(curios, 6, 5, false)
	slip._store.pressed.emit()
	check.call("核对新回执" in slip._notice.text and GameState.backpack.get_by_uid(red.uid) == red and curios._case_grid == null,
		"A moved receiving case updates its address before any return stock is delivered")
	var state := GameState.to_save_dict()
	var saved := SaveSystem.save_game()
	var file := FileAccess.get_file_as_string(SaveSystem.save_path)
	var blocked_path := ProjectSettings.globalize_path(SaveSystem.save_path) + ".%d.tmp" % OS.get_process_id()
	var blocked := DirAccess.make_dir_absolute(blocked_path) == OK
	check.call(saved and blocked, "The current receipt can be tested against an existing on-disk estate")
	if not blocked:
		slip.free()
		return
	slip._sell.pressed.emit()
	slip.get_node("SaleConfirmation")._sell.pressed.emit()
	check.call("存档写入失败" in slip._notice.text and not slip._sell.disabled and GameState.to_save_dict() == state,
		"A failed current-receipt sale preserves the full mixed stack, outstanding receipt, funds and standing")
	slip._store.pressed.emit()
	check.call("存档写入失败" in slip._notice.text and not slip._store.disabled and GameState.to_save_dict() == state
		and ItemInstance._next_uid == cursor and FileAccess.get_file_as_string(SaveSystem.save_path) == file and curios._case_grid == null,
		"A failed split delivery preserves both physical cases, stack identity, receipt and previous disk contents")
	DirAccess.remove_absolute(blocked_path)
	slip._store.pressed.emit()
	var shelf: ItemInstance = GameState.stash.items.filter(func(it): return it.def_id == "ore_iron")[0]
	var persisted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.save_path))
	persisted.erase("tax_checkpoint")
	check.call(slip._store.disabled and GameState.gold == balance and iron.count == 2 and almost.count == 10 and shelf.count == 1 and shelf.uid != iron.uid
		and curios.case_inventory().get_by_uid(red.uid) != null and persisted == JSON.parse_string(JSON.stringify(GameState.to_save_dict())),
		"Retrying a split delivery writes exactly the live physical IDs, including one unit on the shelves and one filling the specialized case")
	slip.free()
