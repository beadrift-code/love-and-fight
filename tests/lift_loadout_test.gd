extends RefCounted


static func run(host: Node, check: Callable) -> void:
	_rechamber(check)
	_lift(host,check)
	GameState.reset_new_game()


static func _fund_estate() -> void:
	GameState.reset_new_game()
	GameState.gold = 30000
	GameState.merchant_spent.smith = 3000
	GameState.merchant_spent.alchemy = 3000
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.mini_crimson_duke


static func _fill_cells(grid: GridInventory) -> void:
	while grid.free_cells() > 0:
		if not grid.try_place_instance_auto(ItemInstance.create("mod_lead_pommel")): break


static func _rechamber(check: Callable) -> void:
	_fund_estate()
	RaidLoadout.prepare("siege",false,true)
	var gun: ItemInstance = GameState.equip_slots.primary
	gun.quality = 4
	gun.affixes = [{"id":"breaker","value":32},{"id":"switch","value":18}]
	var fitting := ItemInstance.create("mod_rotary_mag",1,true)
	GameState.stash.try_place_instance_auto(fitting)
	GameState.fit_part(gun,fitting,GameState.stash)
	GameState.primary_mag = {"ammo_id":"ammo_lead","count":7}
	GameState.rig_inv.clear()
	GameState.backpack.clear()
	for id: String in RaidLoadout.PRESETS.siege.supplies:
		if id != "ammo_silver_ap": GameState.backpack.add_item_auto(id,RaidLoadout.PRESETS.siege.supplies[id])
	GameState.rig_inv.add_item_auto("ammo_silver_ap",28,true)
	var sealed_box: ItemInstance = GameState.rig_inv.items[0]
	_fill_cells(GameState.rig_inv)
	_fill_cells(GameState.backpack)
	GameState.stash = GridInventory.new(2,1,true)
	GameState.stash.add_item_auto("ammo_silver_ap",8)
	var coins := GameState.gold
	var before := GameState.to_save_dict()
	var next_uid := ItemInstance._next_uid
	var quote := RaidLoadout.prepare("siege")
	check.call(quote.ok and quote.cost == 0 and quote.magazines.primary == {"ammo_id":"ammo_silver_ap","count":8} and quote.reserve_rounds == 28 and quote.pieces.primary.uid == gun.uid and quote.pieces.primary.grade == 4 and quote.pieces.primary.parts == 1, "The kit quotes the actual surviving gun with its fitted magazine, eight chambered rounds and 28 in reserve")
	check.call(before == GameState.to_save_dict() and next_uid == ItemInstance._next_uid,"Kit and route previews reserve no persistent IDs, move no rounds and charge no copper")
	var done := RaidLoadout.prepare("siege",false,true,quote)
	check.call(done.ok and GameState.gold == coins and GameState.equip_slots.primary == gun and int(gun.sockets.breech.uid) == fitting.uid and GameState.primary_mag == quote.magazines.primary, "The original affixed, fitted gun receives eight silver rounds directly from stock")
	check.call(GameState.rig_inv.get_by_uid(sealed_box.uid) == sealed_box and sealed_box.insured and sealed_box.count == 28 and GameState.stash.count_def("ammo_lead") == 7 and GameState.stash.count_def("ammo_silver_ap") == 0, "Two full carriers keep their insured reserves and the seven displaced lead rounds occupy the warehouse cells just freed")
	var again := RaidLoadout.prepare("siege",false,true)
	check.call(again.ok and again.cost == 0 and GameState.stash.count_def("ammo_lead") == 7 and GameState.primary_mag.count == 8, "Repeating the same completed loadout cannot duplicate refunded rounds")
	GameState.primary_mag = {"ammo_id":"ammo_lead","count":5}
	GameState.stash = GridInventory.new(1,1,true)
	GameState.stash.add_item_auto("mod_lead_pommel")
	before = GameState.to_save_dict()
	next_uid = ItemInstance._next_uid
	var fail := RaidLoadout.prepare("siege",true,true)
	check.call(not fail.ok and fail.msg.contains("仓库") and before == GameState.to_save_dict() and next_uid == ItemInstance._next_uid, "When the old rounds cannot be returned, the entire refit, purchase and insurance roll back")
	GameState.stash = GridInventory.new(2,2,true)
	var ammo_case := ItemInstance.create("case_ammo")
	GameState.stash.try_place_instance_auto(ammo_case)
	ammo_case.case_inventory().add_item_auto("ammo_silver_ap",7)
	before = GameState.to_save_dict()
	quote = RaidLoadout.prepare("siege",false)
	check.call(quote.ok and quote.cost == int(ItemDB.get_item("ammo_silver_ap").price) and before == GameState.to_save_dict(), "A case with seven rounds quotes exactly one merchant cartridge for an eight-round refill")
	var new_part: Dictionary = gun.sockets.breech
	gun.sockets.erase("breech")
	check.call(not RaidLoadout.prepare("siege",false,true,quote).ok and GameState.primary_mag.ammo_id == "ammo_lead" and ammo_case.case_inventory().count_def("ammo_silver_ap") == 7, "Changing the physical fit after opening the quote requires a new preview before any payment")
	gun.sockets.breech = new_part
	done = RaidLoadout.prepare("siege",false,true,quote)
	check.call(done.ok and GameState.gold == coins-quote.cost and ammo_case.case_inventory().count_def("ammo_lead") == 5 and ammo_case.case_inventory().count_def("ammo_silver_ap") == 0, "A full warehouse routes the old rounds into its fitted ammo case and charges the displayed one-round price")


static func _lift(host: Node, check: Callable) -> void:
	_fund_estate()
	GameState.prologue_seen = true
	var home := HomesteadScene.new()
	host.add_child(home)
	home._activate_hotspot({"kind":"raid_elevator","param":""})
	var lift := home.departure_modal
	var shop := home.workbench_modal
	var open_kit: Button
	for control: Button in lift.find_children("*","Button",true,false):
		if control.text == "战前配装": open_kit = control
	if open_kit != null: open_kit.pressed.emit()
	check.call(open_kit != null and not lift.visible and shop.visible and shop.current_tab == 4 and home.player.controls_locked, "The actual elevator opens the same three-preset workshop with player movement locked")
	shop._select_loadout("light")
	var preview: Dictionary = shop._kit_quote
	var cost: int = preview.cost
	var cash := GameState.gold
	var uid: int = GameState.equip_slots.primary.uid
	shop.close_modal()
	check.call(lift.visible and not shop.visible and home.player.controls_locked and GameState.gold == cash and GameState.equip_slots.primary.uid == uid, "Closing the kit without applying returns to dispatch and spends nothing")
	GameState.gold = cost+79
	open_kit.pressed.emit()
	shop._select_loadout("light")
	preview = shop._kit_quote
	check.call(preview.ok and preview.readiness < 450 and preview.routes.shallow.ok and not preview.routes.crypt.ok and preview.routes.crypt.msg == "维护费差 " + GameState.format_money(1) and not preview.routes.abyss.ok, "A light kit leaving 79 copper shows the exact one-copper shortfall for the crypt")
	GameState.gold += 1
	shop.refresh_ui()
	preview = shop._kit_quote
	check.call(preview.routes.crypt.ok and preview.routes.crypt.fee == 80,"At exactly 80 copper after outfitting, the crypt becomes available by paid admission")
	var confirm: Button
	for control: Button in shop.find_children("*","Button",true,false):
		if control.text == "整备" and control.accessibility_name == "整备 · %s" % GameState.format_money(preview.cost): confirm = control
	if confirm != null: confirm.pressed.emit()
	check.call(confirm != null and GameState.gold == 80 and RaidRoutes.readiness(GameState.equip_slots) == preview.readiness and shop.visible,"One workshop confirmation equips the previewed kit without collecting the lift fare")
	shop.close_modal()
	check.call(lift.visible and not lift._buttons.crypt.disabled and lift._buttons.abyss.disabled and lift._buttons.crypt.text.contains(GameState.format_money(80)), "Returning to the dispatch counter refreshes route access and the actual fare")
	GameState.gold = 0
	check.call(SaveSystem.load_game() and GameState.gold == 80 and GameState.equip_slots.primary.uid == uid, "The confirmed home loadout is already in the normal save before entering the mine")
	lift.close_modal()
	shop.open_tab(0)
	shop.close_modal()
	check.call(not lift.visible and not home.player.controls_locked, "Opening and closing the ordinary forge never returns the player to the lift")
	home.free()
	var receipt := GameState.begin_deployment("crypt",11731)
	check.call(receipt.ok and receipt.fee == 80 and GameState.gold == 0 and GameState.raid_route == "crypt", "Only actual descent collects the quoted crypt fare and selects its route")
