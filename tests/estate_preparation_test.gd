extends RefCounted

static func run(host: Node, check: Callable) -> void:
	_cases(host,check)
	_kits(check)
	_relief(host,check)
	var legacy := GameState.to_save_dict()
	legacy.version = 4
	legacy.erase("raid_route")
	legacy.erase("relief_day")
	GameState.load_save_dict(legacy)
	check.call(GameState.raid_route=="shallow" and GameState.relief_day==0 and GameState.equip_slots.primary.def_id=="wpn_shortsword","Pre-deployment saves keep their gear and open with default route and relief state")
	_routes(host,check)
	GameState.reset_new_game()


static func _cases(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.gold = 5000
	GameState.stash.clear()
	var inventory := InventoryModal.new()
	host.add_child(inventory)
	inventory.open_modal(true)
	inventory._open_cases()
	var panel := inventory._cases
	panel._purchase("case_ammo")
	var first := panel._case
	var second: ItemInstance = GameState.buy_stash_case("case_ammo").item
	var medical: ItemInstance = GameState.buy_stash_case("case_medical").item
	var parts: ItemInstance = GameState.buy_stash_case("case_parts").item
	var display: ItemInstance = GameState.buy_stash_case("case_curios").item
	check.call(panel.visible and first.get_size() == Vector2i(2,2) and first.case_inventory().free_cells() == 24 and medical.case_inventory().free_cells() == 20 and parts.case_inventory().free_cells() == 30 and display.get_size() == Vector2i(3,2) and GameState.gold == 3900,"Four warehouse cases have their billed prices, footprints and interior capacity")
	var ammo := ItemInstance.create("ammo_bolt",60)
	GameState.stash.try_place_instance_auto(ammo)
	panel._warehouse._quick_transfer_at(ammo.gx,ammo.gy)
	check.call(first.case_inventory().count_def("ammo_bolt") == 60 and second.case_inventory().items.is_empty(),"Shift transfer fills only the opened physical case")
	var inside := first.case_inventory().items.front() as ItemInstance
	panel._inside._quick_transfer_at(inside.gx,inside.gy)
	panel._warehouse._handle_right_click(second.gx,second.gy)
	var loose := GameState.stash.get_by_uid(ammo.uid)
	panel._warehouse._quick_transfer_at(loose.gx,loose.gy)
	check.call(panel._case == second and second.case_inventory().count_def("ammo_bolt") == 60 and first.case_inventory().items.is_empty(),"Opening a second case and transferring out and back preserves the stack UID")
	var blocked := GameState.stash.transfer_to(second,GameState.backpack) == 0 and GameState.stash.transfer_to(first,medical.case_inventory()) == 0
	for grid: GridInventory in [GameState.rig_inv,GameState.safe_box,GameState.keychain,GridInventory.new()]:
		blocked = blocked and not grid.accepts_def(first.def_id)
	check.call(blocked and first.case_inventory().add_item_auto("med_splint") == 1,"Cases cannot be carried, nested, or filled with another category")
	var bandages := medical.case_inventory()
	bandages.add_item_auto("med_bandage",4)
	var red := display.case_inventory().add_item_auto("relic_painting") == 0
	check.call(red and not display.case_inventory().accepts_def("ore_iron") and not display.case_inventory().accepts_def("find_shift_tally") and bandages.accepts_def("pot_heal") and not bandages.accepts_def("item_bomb"),"Medical and treasure interiors enforce clinical supplies and museum-grade antiques")
	var physical := ItemInstance.create("mod_lead_pommel")
	parts.case_inventory().try_place_instance_auto(physical)
	parts.case_inventory().add_item_auto("ore_iron",2)
	check.call(GameState.count_all_owned("ore_iron") == 2 and GameState.craft_supply_from_ores("forge_pommel").ok and parts.case_inventory().count_def("ore_iron")==0,"Workbench recipes take real ore from the ore and parts case")
	check.call(GameState.fit_part(GameState.equip_slots.primary,physical,parts.case_inventory()).ok and GameState.equip_slots.primary.sockets.grip.uid == physical.uid,"The smith installs the actual physical part from the case")
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	for entry in GameState.RESTOCK_TARGETS:
		GameState.restock_targets[GameState.restock_item_id(entry)] = 0
	GameState.restock_targets["ammo_bolt"] = 15
	GameState.restock_targets["med_bandage"] = 2
	var quote := GameState.restock_quote()
	check.call(quote.cost == 0 and quote.stored == 17 and second.case_inventory().count_def("ammo_bolt") == 60,"Restock quote reads cases without consuming their contents")
	GameState.quick_restock_preset()
	check.call(second.case_inventory().count_def("ammo_bolt") == 45 and bandages.count_def("med_bandage") == 2,"Confirmed resupply uses boxed stock before the merchant")
	panel.close_panel()
	inventory.close_modal()
	inventory.free()
	GameState.stash.organize()
	var ids := [first.uid,second.uid,medical.uid]
	SaveSystem.save_game()
	SaveSystem.load_game()
	check.call(GameState.stash.get_by_uid(ids[0]).case_inventory().items.is_empty() and GameState.stash.get_by_uid(ids[1]).case_inventory().count_def("ammo_bolt") == 45 and GameState.stash.get_by_uid(ids[2]).case_inventory().count_def("med_bandage") == 2,"Organization and a disk reload keep each physical case and its own contents")
	GameState.gold = 0
	check.call(not GameState.buy_stash_case("case_ammo").ok,"Buying a case with insufficient coins is rejected")
	GameState.gold = 500
	GameState.stash = GridInventory.new(1,1,true)
	check.call(not GameState.buy_stash_case("case_ammo").ok and GameState.gold == 500,"A case cannot charge the estate when its shell will not fit")


static func _kits(check: Callable) -> void:
	GameState.reset_new_game()
	GameState.gold = 10000
	GameState.stash.clear()
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	var original := GameState.to_save_dict()
	var locked := RaidLoadout.prepare("siege",true,true)
	check.call(not locked.ok and "声望" in locked.msg and GameState.to_save_dict() == original,"Presets respect merchant reputation and reject the entire transaction")
	GameState.merchant_spent.smith = 3000
	GameState.merchant_spent.alchemy = 3000
	original = GameState.to_save_dict()
	locked = RaidLoadout.prepare("siege",true,true)
	check.call(not locked.ok and "第 13 天" in locked.msg and GameState.to_save_dict()==original,
		"Preset purchases cannot bypass the smith date with maxed reputation")
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.mini_crimson_duke
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4511
	gun.roll_gear(5,rng)
	GameState.stash.try_place_instance_auto(gun)
	var fitting := ItemInstance.create("mod_rotary_mag")
	GameState.stash.try_place_instance_auto(fitting)
	GameState.fit_part(gun,fitting,GameState.stash)
	var old_bow: ItemInstance = GameState.equip_slots.secondary
	GameState.secondary_mag = {"count":7,"ammo_id":"ammo_bolt"}
	var box: ItemInstance = GameState.buy_stash_case("case_ammo").item
	box.case_inventory().add_item_auto("ammo_silver_ap",36)
	var prior := GameState.to_save_dict()
	var quote := RaidLoadout.prepare("siege",true)
	check.call(quote.ok and quote.premium > 0 and quote.owned >= 1 and GameState.to_save_dict()==prior,"A heavy kit can be quoted with insurance without moving, charging or re-rolling an item")
	GameState.gold = quote.cost - 1
	prior = GameState.to_save_dict()
	check.call(not RaidLoadout.prepare("siege",true,true).ok and GameState.to_save_dict()==prior,"Falling one copper short leaves the whole loadout, ammo and insurance intact")
	GameState.gold = quote.cost
	var equipped := RaidLoadout.prepare("siege",true,true)
	check.call(equipped.ok and GameState.gold == 0 and GameState.equip_slots.primary == gun and gun.insured and gun.sockets.breech.uid == fitting.uid,"A single confirmation equips and insures the original affixed, socketed gun for the displayed total")
	check.call(GameState.stash.get_by_uid(old_bow.uid)==old_bow and GameState.stash.count_def("ammo_bolt")==7,"Displaced weapons and their actual remaining rounds return to the warehouse")
	check.call(GameState.equip_slots.primary.magazine_capacity() == GameState.primary_mag.count and GameState.primary_mag.ammo_id=="ammo_silver_ap" and GameState.primary_mag.count + GameState.count_carried_item("ammo_silver_ap") == 36 and box.case_inventory().count_def("ammo_silver_ap")==0,"The kit loads the physical magazine and conserves rounds taken from the ammo case")
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	check.call(RaidLoadout.prepare("siege",true).cost==0 and GameState.departure_quote("abyss").ok,"Reapplying an equipped, insured siege kit costs zero and qualifies it for the deep lift")
	GameState.reset_new_game()
	GameState.stash = GridInventory.new(1,1,true)
	GameState.stash.add_item_auto("ore_iron")
	prior = GameState.to_save_dict()
	check.call(not RaidLoadout.prepare("light",false,true).ok and GameState.to_save_dict() == prior,"No worn item is lost when a smaller kit cannot return its old equipment")
	for id: String in ["light","patrol"]:
		GameState.reset_new_game()
		GameState.gold = 10000
		GameState.stash.clear()
		var result := RaidLoadout.prepare(id,false,true)
		check.call(result.ok and GameState.equip_slots.primary.def_id == RaidLoadout.PRESETS[id].gear[0] and GameState.count_carried_item("item_torch") >= RaidLoadout.PRESETS[id].supplies.item_torch,"The %s starter kit can be applied with its supplies at base reputation" % id)


static func _relief(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.stash.clear()
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	GameState.equip_slots.primary = null
	GameState.equip_slots.pickaxe = null
	GameState.gold = 80
	check.call(not GameState.claim_miner_relief().ok,"The rescue grant enforces the 80 copper boundary")
	GameState.gold = 79
	GameState.stash.add_item_auto("wpn_crossbow")
	check.call(not GameState.claim_miner_relief().ok,"A usable stored weapon takes priority over the emergency grant")
	GameState.stash.clear()
	var shop := ShopModal.new()
	host.add_child(shop)
	shop.open_shop("smith")
	shop._set_section("service")
	shop._select("relief")
	shop._transact()
	check.call(GameState.equip_slots.primary.def_id=="wpn_shortsword" and GameState.equip_slots.pickaxe.def_id=="pick_relief_iron" and GameState.count_carried_item("item_torch")==8 and GameState.count_carried_item("med_bandage")==2 and GameState.gold==79,"Balin's counter issues the advertised rescue kit for free")
	shop.free()
	SaveSystem.save_game()
	SaveSystem.load_game()
	check.call(not GameState.claim_miner_relief().ok and GameState.relief_day==GameState.day,"An on-disk reload cannot repeat the day's relief grant")
	GameState.gold = 100
	GameState.stash.clear()
	GameState.backpack.clear()
	GameState.rig_inv.clear()
	GameState.safe_box.clear()
	var report := GameState.fail_raid_death("矿道测试", 0, 0, 10)
	check.call("巴林" not in str(report.subtitle) and GameState.count_carried_item("med_bandage") == 0 and not GameState.claim_miner_relief().ok, "A 100-copper estate gets neither an automatic second kit nor a relief referral")
	GameState.gold = 0
	GameState.stash.add_item_auto("item_torch", 5)
	GameState.home_parcels.append(ItemInstance.create("med_bandage", 1))
	var grant := GameState.claim_miner_relief()
	check.call(grant.ok and GameState.count_carried_item("item_torch") == 8 and GameState.count_all_owned("item_torch") == 8 and GameState.count_carried_item("med_bandage") == 1, "Existing warehouse torches are packed first and a pending bandage counts toward the relief target")


static func _routes(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.prologue_seen = true
	var estate := HomesteadScene.new()
	host.add_child(estate)
	var cash := GameState.gold
	estate._activate_hotspot({"kind":"raid_elevator"})
	check.call(estate.departure_modal.visible and estate.player.controls_locked and estate.departure_modal._buttons.abyss.disabled,"Using the estate elevator opens the risk selector and marks the inaccessible route")
	estate.departure_modal.close_modal()
	check.call(GameState.gold==cash and not estate.player.controls_locked,"Cancelling at the lift releases the player without a fare")
	estate.free()
	check.call(RaidRoutes.quote("crypt",449,80).fee==80 and not RaidRoutes.quote("crypt",449,79).ok and RaidRoutes.quote("crypt",450,0).fee==0
		and not RaidRoutes.quote("abyss",1200,99999).ok,"Crypt fare boundaries and the early deep-lift seal still apply")
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	check.call(not RaidRoutes.quote("abyss",1199,99999).ok and RaidRoutes.quote("abyss",1200,0).ok,
		"After the Warden wakes, the deep lift uses its exact readiness boundary")
	GameState.day = 1
	for key in GameState.equip_slots: GameState.equip_slots[key] = null
	GameState.gold = 80
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("relic_heart_of_moon")
	check.call(not GameState.begin_deployment("abyss",7451).ok and GameState.gold == 80 and RaidRoutes.readiness(GameState.equip_slots)==0,"Loose red cargo cannot purchase deep access or change the selected run")
	GameState.begin_deployment("shallow",7451)
	var raid := AbyssRaidScene.new()
	host.add_child(raid)
	var doors := raid.locked_doors.size()
	var regular_purples := _mid_purples(raid)
	check.call(raid.landing_tile() == AbyssRaidScene.SPAWN_TILE and raid.extractions.any(func(e): return e.kind=="free_hatch"),"The shallow lift retains its surface start and free exit")
	raid.free()
	var receipt := GameState.begin_deployment("crypt",7451)
	raid = AbyssRaidScene.new()
	host.add_child(raid)
	var tc := raid.tile_world.world_to_tile(raid.player.position)
	check.call(_mid_purples(raid) > regular_purples + 25,"The same second-floor caches produce more purple affixes on a crypt deployment")
	check.call(receipt.fee==80 and GameState.gold==0 and raid._depth_tier_for_ty(tc.y)==2 and raid.locked_doors.size()>doors and raid._is_in_safe_zone(tc.x,tc.y),"Paid crypt deployment lands in a protected second-floor gallery with an additional vault")
	check.call(raid.tile_world.is_solid(tc.x,tc.y) and not raid.tile_world.is_solid(tc.x,tc.y-1) and not raid.tile_world.is_solid(tc.x,tc.y-2),"The crypt platform has a floor and standing headroom")
	raid.free()
	GameState.gold = 18000
	GameState.merchant_spent.smith = 3000
	GameState.merchant_spent.alchemy = 3000
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.mini_crimson_duke
	RaidLoadout.prepare("siege",false,true)
	var balance := GameState.gold
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	receipt = GameState.begin_deployment("abyss",7451)
	raid = AbyssRaidScene.new()
	host.add_child(raid)
	tc = raid.tile_world.world_to_tile(raid.player.position)
	check.call(receipt.ok and GameState.gold==balance and tc == Vector2i(105,148) and raid.tile_world.is_solid(tc.x,tc.y) and not raid.tile_world.is_solid(tc.x,tc.y-2) and not raid.extractions.any(func(e): return e.kind=="free_hatch"),"The qualified deep lift lands outside the boss room and removes all ordinary hatch markers")
	var kinds := {}
	for exit in raid.extractions: kinds[exit.kind] = true
	check.call(kinds.has_all(["paid_cart","no_bag_hatch","power_gate","abyss_altar"]),"The deep route still offers paid, packless, powered and boss-dependent escape options")
	var altar: Dictionary = raid.extractions.filter(func(e):return e.kind=="abyss_altar")[0]
	GameState.backpack.add_item_auto("relic_abyss_core")
	raid.player.position = altar.pos + Vector2(0,14)
	raid._try_interact_in_raid()
	check.call(not altar.active and GameState.count_carried_item("relic_abyss_core")==1,"A carried crystal cannot bypass the deep boss or be consumed by a sealed altar")
	raid.boss_defeated = true
	raid._try_interact_in_raid()
	check.call(altar.active,"Defeating the local guardian permits the deep altar interaction")
	var reds := 0
	var gold_gear := 0
	var crimson_gear := 0
	var correct_source := true
	var rng := RandomNumberGenerator.new()
	var finds := RandomNumberGenerator.new()
	rng.seed = 332
	finds.seed = 123
	for i in 600:
		var bin := GridInventory.new(7,4)
		raid._stock_container(bin,rng,finds,"locked_vault","青砖宝库秘匣",3,3)
		for item in bin.items:
			var d := ItemDB.get_item(item.def_id)
			if d.cat == "loot" and d.rarity == 6:
				reds += 1
				correct_source = correct_source and not item.searched and d.museum_source=="vault" and 3 in d.museum_depths
			if d.cat in GearCraft.ROLLABLE:
				if item.quality==5: gold_gear += 1
				if item.quality==6: crimson_gear += 1
	check.call(correct_source,"Deep bonus reds retain source, floor and appraisal")
	check.call(reds>=200 and gold_gear>=35 and crimson_gear>=5 and gold_gear+crimson_gear<155,"Seeded real deep caches roll frequent local red finds plus gold and crimson affixed gear")
	raid.free()

# Compare identical premium boxes, including those without equipment.
static func _mid_purples(raid: AbyssRaidScene) -> int:
	var rng := RandomNumberGenerator.new()
	var finds := RandomNumberGenerator.new()
	rng.seed = 7765
	finds.seed = 622
	var purple := 0
	for i in 1000:
		var grid := GridInventory.new(7,4)
		raid._stock_container(grid,rng,finds,"high","镀金密藏铁匣",2,2)
		for item in grid.items:
			if ItemDB.get_item(item.def_id).cat in GearCraft.ROLLABLE and item.quality >= 4: purple += 1
	return purple
