extends Node
## Standalone scene-handoff regression. LAF_REVIEW_DIR optionally receives native viewport captures.

# This map stocks both finds through its live container catalogue.
const EXPEDITION_SEED := 461406
const DISPATCH_FIND := "find_abbess_pearl_veil"

var _checks := 0
var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _press(parent: Node, prefix: String) -> bool:
	for button: Button in parent.find_children("*","Button",true,false):
		if button.text.begins_with(prefix) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	_check(false,"Missing active button " + prefix)
	return false


func _tap_key(code := KEY_E) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event)
	var release := InputEventKey.new()
	release.keycode = code
	get_viewport().push_input(release)


func _wait_scene(path: String, frames := 120) -> Node:
	for frame in frames:
		await get_tree().physics_frame
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == path: return scene
	_check(false,"Scene transition did not reach " + path)
	return null


func _capture(file: String, frames := 5) -> void:
	var directory := OS.get_environment("LAF_REVIEW_DIR")
	if directory.is_empty() or DisplayServer.get_name()=="headless": return
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	_check(frame != null and frame.save_png(directory.path_join(file)) == OK,"Could not capture " + file)


func _visit(home: HomesteadScene, kind: String, param := "") -> void:
	for spot: Dictionary in home._hotspots:
		if spot.kind != kind or spot.param != param: continue
		home.player.position = spot.pos + Vector2(0, 16)
		home.cam.reset_smoothing()
		home._process(0.0)
		_tap_key()
		return
	_check(false, "Missing estate interaction " + kind + " " + param)


func _move_key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _search_native_find(raid: AbyssRaidScene, id: String) -> bool:
	var world := raid.tile_world
	var data := ItemDB.get_item(id)
	for chest in raid.chests:
		if chest.locked: continue
		var grid: GridInventory = chest.container
		if grid.count_def(id)==0: continue
		var cell := world.world_to_tile(chest.pos-Vector2(0,1))
		var depth := raid._depth_tier_for_ty(cell.y)
		_check(data.museum_source==ItemDB.MineCollectibles.chest_source(chest.cat,chest.title) and depth in data.museum_depths,"The map must generate %s at its catalogued source and depth" % id)
		var closest := INF
		var stand := Vector2.ZERO
		for y in range(cell.y-2,cell.y+4):
			for x in range(cell.x-3,cell.x+4):
				if not world.is_solid(x,y) and not world.is_platform(x,y): continue
				if world.is_solid(x,y-1) or world.is_solid(x,y-2): continue
				var feet := Vector2((x+0.5)*TileWorld.TILE_SIZE,y*TileWorld.TILE_SIZE-1)
				var at := feet-Vector2(0,14)
				var interaction := raid._nearby_interaction(at)
				if interaction.kind=="chest" and interaction.data.container == grid and at.distance_to(chest.pos)<closest:
					closest = at.distance_to(chest.pos)
					stand = feet
		if is_inf(closest): continue
		raid.player.position = stand
		raid.player.velocity = Vector2.ZERO
		raid.cam.reset_smoothing()
		_tap_key()
		var search := raid.loot_modal
		if not search.visible or search.container_inv!=grid:
			_check(false,"The E key could not open the matching physical container for " + id)
			return false
		var item: ItemInstance = grid.items.filter(func(i): return i.def_id==id)[0]
		if data.rarity == 6:
			_tap_key(KEY_F1)
			_check(search._help.button_pressed and not raid.hud._help_open,"F1 opens local search controls without opening the field legend")
			_tap_key(KEY_F1)
		for i in grid.items.size():
			if item.searched: break
			search._process(search._search_dur+0.01)
		if data.rarity==6:
			_check(search.treasure_card.visible and search.treasure_card.item_id==id and not GameState.museum_collection.has(id),"The natural red has its own discovery card before extraction")
			await _capture("p4-treasure-discovery.png",22)
		search._box_view._quick_transfer_at(item.gx,item.gy)
		var recovered := GameState.backpack.get_by_uid(item.uid)
		_check(recovered!=null and recovered.searched and recovered.raid_count==1,"Identifying and collecting the naturally stocked %s must preserve the actual loot instance" % id)
		search.close_modal()
		return recovered != null
	_check(false,"The generated map %d lacks an accessible native %s" % [raid.raid_seed,id])
	return false


func _fight_guard(raid: AbyssRaidScene) -> String:
	# The first vault has a real guard and a solid vestibule with a ledge over any open shaft.
	var guard: CaveEnemy
	for node in raid.entity_layer.get_children():
		if node is CaveEnemy and node.kind == "skeleton":
			guard = node
			break
	if guard == null:
		_check(false,"The generated vault has no skeleton guard")
		return ""
	var before := raid.kills_count
	# Exercise the rare successful copper roll deterministically, without changing the loot table.
	var probe := RandomNumberGenerator.new()
	for pick in 10000:
		probe.seed = pick
		if raid._mob_drop(probe.randi_range(0,99999),1) == 1:
			raid._kill_rng.seed = pick
			break
	var initial_hp := guard.hp
	var death_positions: Array[Vector2] = []
	guard.killed.connect(func(_kind: String, at: Vector2): death_positions.append(at),CONNECT_ONE_SHOT)
	var struck := false
	var moving: Key = KEY_NONE
	var player := raid.player
	player.position = guard.position - Vector2(14,1)
	player.velocity = Vector2.ZERO
	raid.cam.reset_smoothing()
	var torches := GameState.count_carried_item("item_torch")
	var tile := raid.tile_world.world_to_tile(player.position)
	var lit := false
	for offset in [Vector2i(1,-2),Vector2i(0,-3),Vector2i(-1,-2),Vector2i(2,-1),Vector2i(-2,-1)]:
		var wall: Vector2i = tile + offset
		if player.try_place_tile_item("item_torch",TileWorld.T_TORCH,raid.tile_world.tile_to_world_center(wall.x,wall.y)):
			lit = true
			break
	_check(lit and GameState.count_carried_item("item_torch")==torches-1,"A torch from the light kit lights the vault approach and consumes a real supply")
	for frame in 480:
		await get_tree().physics_frame
		if not is_instance_valid(guard) or guard.is_queued_for_deletion(): break
		var dx := guard.position.x-player.position.x
		var direction: Key = (KEY_D if dx > 0 else KEY_A) if absf(dx)>26 else KEY_NONE
		if direction != moving:
			if moving != KEY_NONE: _move_key(moving,false)
			if direction != KEY_NONE: _move_key(direction,true)
			moving = direction
		if absf(dx)<44 and player._melee_phase == PlayerSide.MeleePhase.NONE:
			player.perform_primary_action(guard.global_position+Vector2(0,-15))
		if not struck and guard.hp < initial_hp:
			struck = true
			await _capture("p4-mine-combat.png")
	if moving != KEY_NONE: _move_key(moving,false)
	_check(struck and death_positions.size()==1 and raid.kills_count > before and GameState.discovered_mobs.has("skeleton"),"The equipped sword must hit and kill a living vault guard")
	# A guard can die during knockback. Its cache lands on the terrain below the hit.
	var landings := death_positions.map(func(at: Vector2): return Vector2(at.x,raid.tile_world.prop_floor_y(at)))
	var bags := raid.chests.filter(func(c): return c.cat=="corpse" and landings.has(c.pos))
	if bags.is_empty():
		_check(false,"The slain guard did not leave a searchable corpse")
		return ""
	var corpse: Dictionary = bags.back()
	player.position = corpse.pos + Vector2(0,14)
	raid.cam.reset_smoothing()
	_tap_key()
	if not raid.loot_modal.visible or raid.loot_modal.container_inv != corpse.container:
		_check(false,"The interaction key did not open this guard's corpse")
		return ""
	var prize: ItemInstance
	for item: ItemInstance in corpse.container.items:
		if ItemDB.get_item(item.def_id).get("cat") == "loot": prize = item
	_check(prize != null and not prize.searched and prize.raid_count == 1,"The guard's own loot table must supply an unidentified expedition find")
	if prize == null: return ""
	for item in corpse.container.items.size(): raid.loot_modal._process(20)
	raid.loot_modal._box_view._quick_transfer_at(prize.gx,prize.gy)
	var held := GameState.backpack.get_by_uid(prize.uid)
	_check(held != null and held.searched and held.raid_count == 1 and GameState.discovered_items.has(prize.def_id),"The identified corpse trophy must enter the pack with its provenance")
	raid.loot_modal.close_modal()
	return prize.def_id


func _mine_copper(raid: AbyssRaidScene) -> void:
	var world := raid.tile_world
	var seam := Vector2i(-1,-1)
	var stand := Vector2.ZERO
	for y in range(AbyssRaidScene.SURFACE_Y+2,world.height-3):
		for x in range(3,world.width-3):
			if world.get_tile(x,y) != TileWorld.T_ORE_COPPER or world.is_solid(x,y-1): continue
			for side: int in [x-1,x+1]:
				if world.is_solid(side,y) and not world.is_solid(side,y-1) and not world.is_solid(side,y-2):
					seam = Vector2i(x,y)
					stand = Vector2((side+0.5)*TileWorld.TILE_SIZE,y*TileWorld.TILE_SIZE-1)
					break
			if seam.x >= 0: break
		if seam.x >= 0: break
	if seam.x < 0:
		_check(false,"The generated mine has no accessible copper seam")
		return
	var player := raid.player
	player.position = stand
	player.velocity = Vector2.ZERO
	player.active_slot = 1
	raid.cam.reset_smoothing()
	var before := world.blocks_mined_count
	var owned := GameState.backpack.count_def("ore_copper")
	for frame in 240:
		await get_tree().physics_frame
		if world.get_tile(seam.x,seam.y)==TileWorld.T_ORE_COPPER:
			player.perform_primary_action(world.tile_to_world_center(seam.x,seam.y))
		elif GameState.backpack.count_def("ore_copper") > owned: break
	player.active_slot = 0
	_check(world.blocks_mined_count>before and GameState.backpack.count_def("ore_copper")>owned and GameState.discovered_items.has("ore_copper"),"The equipped copper pick breaks native ore and the physical drop reaches the player")


func _sell_and_exhibit(home: HomesteadScene) -> void:
	_visit(home, "shop", "furniture")
	var shop := home.shop_modal
	if not shop.visible or (shop._section != "sell" and not _press(shop, "出售")):
		_check(false, "The estate woodworker did not open the buyback shelf")
		return
	var holder: ItemInstance = GameState.stash.items.filter(func(it): return it.def_id == "case_curios")[0]
	for index in shop._source_picker.item_count:
		if shop._source_picker.get_item_metadata(index) == holder.uid:
			shop._source_picker.select(index)
			shop._source_picker.item_selected.emit(index)
			break
	var box := holder.case_inventory(false)
	var red: ItemInstance
	for item in box.items:
		if item.def_id == "find_oldmoon_astrolabe": red = item
	if red == null or not shop._tiles.has("sell%d" % red.uid):
		_check(false, "The real deposited astrolabe is missing from the selected curio case")
		return
	shop._tiles["sell%d" % red.uid].grab_focus()
	_check(shop._offers[shop._selection].price == 2628 and shop._summary.is_visible_in_tree() and "尚未陈列" in shop._summary.text and shop._price.is_visible_in_tree() and not shop._facts.is_visible_in_tree() and not shop._sell_all.visible,
		"The estate quotes the recovered red at the antique premium and shows its gallery status")
	await _capture("p4-estate-buyback.png")
	shop._inspect_button.grab_focus()
	_tap_key(KEY_ENTER)
	_check(shop._facts.is_visible_in_tree() and shop._stats.is_visible_in_tree() and "尚未陈列" in shop._facts.text and shop._action.is_visible_in_tree(),"Inspection exposes the full item details and keeps the trade action reachable")
	_tap_key(KEY_ENTER)
	var balance := GameState.gold
	var standing := int(GameState.merchant_spent.furniture)
	var deliveries := box.items.filter(func(it): return it.def_id == DISPATCH_FIND)
	_check(deliveries.size() == 1, "The dispatched antique arrives in the curio case")
	if deliveries.size() != 1: return
	var dispatched: ItemInstance = deliveries[0]
	var expected_sale := roundi(float(ItemDB.get_item(DISPATCH_FIND).sell_value) * 1.2)
	shop._tiles["sell%d" % dispatched.uid].pressed.emit()
	shop.get_node("SaleConfirmation")._sell.pressed.emit()
	_check(GameState.gold == balance + expected_sale and GameState.merchant_spent.furniture == standing + expected_sale and box.get_by_uid(dispatched.uid) == null and box.get_by_uid(red.uid) == red,
		"Only the dispatched antique is sold with its furniture-shop premium, leaving the recovered red in the case")
	shop.close_modal()
	var fog: float = GameState.get_accessory_modifiers().fog_radius_bonus
	_visit(home, "manor")
	var stage := home.manor.stage
	var gallery: Dictionary = stage.Layout.pieces(0).filter(func(p): return p.furn_id==stage.Layout.GALLERY)[0]
	stage.actor = stage.Layout.point(gallery)+Vector2(0,-1)
	_tap_key()
	var mounted := false
	for button: Button in home.workbench_modal.find_children("*","Button",true,false):
		if button.text != "上架" or button.disabled: continue
		for label: Label in button.get_parent().find_children("*","Label",true,false):
			if label.text == ItemDB.get_item(red.def_id).name:
				button.pressed.emit()
				mounted = true
				break
		if mounted: break
	if not mounted:
		_check(false,"The recovered astrolabe has no active gallery action")
		return
	home.workbench_modal.close_modal()
	_check(stage.gallery_slots(gallery).any(func(slot): return slot.id == "find_oldmoon_astrolabe") and is_equal_approx(GameState.get_accessory_modifiers().fog_radius_bonus, fog + 0.1),
		"Mounting the remaining astrolabe at the actual gallery displays it in the estate and enables its exploration aura")
	_check(SaveSystem.load_game() and GameState.displayed_trophies.has(red.def_id) and GameState.museum_collection.get(red.def_id) == 1
		and GameState.gold == balance + expected_sale and GameState.count_all_owned(red.def_id) == 0 and GameState.count_all_owned(dispatched.def_id) == 0,
		"Reloading preserves the finished sale, the gallery mount and the original extraction stamp")


func _board_cart(raid: AbyssRaidScene, cart: Dictionary) -> void:
	var player := raid.player
	for use in 2:
		if GameState.hp>=GameState.get_max_hp() and GameState.bleeding_time<=0: break
		if not player.start_smart_medical_channel(): break
		for frame in 150:
			await get_tree().physics_frame
			if not is_instance_valid(raid) or raid.raid_finished: return
			if player.med_timer<=0: break
	var world := raid.tile_world
	var tile := world.world_to_tile(cart.pos)
	var best := -INF
	var boarding: Vector2 = cart.pos - Vector2(0,1)
	for x in range(tile.x-2,tile.x+3):
		if not world.is_solid(x,tile.y) or world.is_solid(x,tile.y-1) or world.is_solid(x,tile.y-2): continue
		var feet := Vector2((x+0.5)*TileWorld.TILE_SIZE,tile.y*TileWorld.TILE_SIZE-1)
		var target := raid._nearby_interaction(feet-Vector2(0,14))
		if target.kind!="exit" or target.data.id!=cart.id: continue
		var clearance := 160.0
		for enemy: CaveEnemy in get_tree().get_nodes_in_group("enemy"):
			clearance = minf(clearance,feet.distance_to(enemy.position))
		var score := clearance - 0.1 * feet.distance_to(cart.pos)
		if score > best:
			best = score
			boarding = feet
	player.position = boarding
	player.velocity = Vector2.ZERO
	raid.cam.reset_smoothing()
	if best < 30.0: player.perform_secondary_action(cart.pos)
	_tap_key()
	_check(cart.active,"The interaction key did not start the actual cart")
	for frame in 180:
		await get_tree().physics_frame
		if not is_instance_valid(raid) or raid.raid_finished: return
		for enemy: CaveEnemy in get_tree().get_nodes_in_group("enemy"):
			if enemy.hp<=0 or enemy.position.distance_to(player.position)>43: continue
			var aim := enemy.position + Vector2(0,-14)
			var close_contact := enemy.position.distance_to(player.position) <= enemy.hit_radius + 12.0
			if (close_contact and player._invuln_timer <= 0.08) or (enemy._telegraph_t>0 and enemy._telegraph_t<0.2):
				player.perform_secondary_action(aim)
			elif not close_contact and player._melee_phase == PlayerSide.MeleePhase.NONE:
				player.perform_primary_action(aim)
			break


func _run() -> void:
	var tree := get_tree()
	reparent(tree.root)
	const MENU := "res://scenes/ui/main_menu.tscn"
	const HOME := "res://scenes/world/homestead.tscn"
	const MINE := "res://scenes/world/abyss_raid.tscn"
	SaveSystem.save_path = "user://expedition_test_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.gold = 6500
	GameState.buy_stash_case("case_parts")
	GameState.buy_stash_case("case_curios")
	# Stow previous supplies at home; the lift will source the actual light kit from that stock.
	for item: ItemInstance in GameState.backpack.items.duplicate():
		GameState.backpack.transfer_to(item,GameState.stash)
	GameState.backpack.add_item_auto("ore_iron",1)
	_check(SaveSystem.save_game(),"Could not create the isolated estate save")
	tree.change_scene_to_file(MENU)
	var menu := await _wait_scene(MENU)
	if menu == null or not _press(menu,"继续游戏"): return _finish()
	var home := await _wait_scene(HOME) as HomesteadScene
	if home == null: return _finish()
	home._activate_hotspot({"kind":"raid_elevator","param":""})
	await _capture("p4-lift-dispatch.png")
	if not _press(home.departure_modal,"战前配装"): return _finish()
	home.workbench_modal._select_loadout("light")
	if not _press(home.workbench_modal,"整备"): return _finish()
	home.workbench_modal.close_modal()
	var entry := GameState.departure_quote("crypt")
	var balance := GameState.gold
	var seed_text := OS.get_environment("LAF_EXPEDITION_SEED")
	var map_seed := seed_text.to_int() if seed_text.is_valid_int() else EXPEDITION_SEED
	# Exercise the regular lift and story transition with a reproducible map.
	_check(home.departure_modal.chosen.is_connected(home._depart_on_route),"The lift must be wired to the production departure handler")
	home.departure_modal.chosen.disconnect(home._depart_on_route)
	home.departure_modal.chosen.connect(home._depart_on_route.bind(map_seed))
	_check(home.departure_modal._launch.disabled,"Departure requires an explicit destination")
	home.departure_modal._buttons.crypt.pressed.emit()
	_check(home.departure_modal.visible and home.departure_modal._buttons.crypt.button_pressed and not home.departure_modal._launch.disabled and GameState.gold == balance,"Selecting a mine is reversible and does not charge the fare")
	home.departure_modal._launch.pressed.emit()
	if home.story_modal.visible: home.story_modal._advance()
	var raid := await _wait_scene(MINE) as AbyssRaidScene
	if raid == null: return _finish()
	_check(raid.landing_tile()==RaidRoutes.ROUTES.crypt.tile and GameState.gold==balance-int(entry.fee),
		"Choosing the crypt at the estate did not land the hunter at the paid destination")
	_check(GameState.count_carried_item("item_torch")>=8 and GameState.count_carried_item("med_bandage")>=2,"The deployed hunter still carries the light preset's torches and bandages")
	_tap_key(KEY_TAB)
	_check(raid.inv_modal.visible and not raid.inv_modal._help.button_pressed and not raid.hud._hotbar.is_visible_in_tree() and not raid.map_overlay.visible and raid.hud._hp_bar.is_visible_in_tree(),"The pack replaces the hotbar and map while keeping live health visible")
	for i in 2: await tree.process_frame
	var pact := raid.inv_modal._partner
	_check(pact.is_visible_in_tree() and not pact.text.is_empty() and pact.size.x >= pact.get_theme_font("font").get_string_size(pact.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pact.get_theme_font_size("font_size")).x,"The equipment footer leaves room for the active partner's name beside the pact icon")
	_check(not raid.hud._hp_lbl.is_visible_in_tree() and raid.hud._time_lbl.is_visible_in_tree(),"One HP count, live extraction clock")
	await _capture("p4-field-pack.png")
	_tap_key(KEY_TAB)
	if not await _search_native_find(raid,"find_oldmoon_astrolabe"): return _finish()
	if not await _search_native_find(raid,DISPATCH_FIND): return _finish()
	raid.player.position = raid.underground_camp.pos + Vector2(0,14)
	raid.cam.reset_smoothing()
	_tap_key()
	if not raid.camp_modal.visible:
		_check(false,"The camp counter failed to open via the interaction key")
		return _finish()
	for tile: ShopOfferTile in raid.camp_modal._slots.get_children():
		if tile.offer.item==DISPATCH_FIND: tile.pressed.emit()
	_check(raid.camp_modal._quote.get("id")==DISPATCH_FIND,"Selecting the antique did not update the cargo quote")
	await _capture("p4-mine-camp.png")
	var send := raid.camp_modal._send
	send.grab_focus()
	var key := InputEventKey.new()
	key.keycode=KEY_ENTER
	key.pressed=true
	get_viewport().push_input(key,true)
	for i in 30: await get_tree().process_frame
	key=key.duplicate()
	key.pressed=false
	get_viewport().push_input(key,true)
	await get_tree().process_frame
	if GameState.raid_shipment.is_empty():
		_check(false,"Holding dispatch and releasing over the quoted lot should ship it")
		return _finish()
	raid.camp_modal.close_modal()
	var trophy := await _fight_guard(raid)
	if trophy.is_empty(): return _finish()
	await _mine_copper(raid)
	var recovered_qty := 0
	for item in GameState.backpack.items:
		if item.def_id == trophy: recovered_qty += item.raid_count
	_check(recovered_qty >= 2, "Guard copper stacks with the newly mined seam and retains both sources")
	var cart: Dictionary = raid.extractions.filter(func(e): return e.id=="ext_rail")[0]
	await _board_cart(raid,cart)
	home = await _wait_scene(HOME,360) as HomesteadScene
	if home == null: return _finish()
	var report := GameState.last_raid_report
	if not report.get("extracted",false):
		_check(false,"The hunter failed to extract on map %d. %s" % [map_seed,report.get("subtitle","")])
		return _finish()
	_check(report.blocks_mined>0 and report.finds.any(func(e): return e.id=="ore_copper") and GameState.museum_collection.has("ore_copper"),"The return slip records both the mined seam and its extracted ore")
	_check(report.kills >= 1 and report.finds.any(func(e): return e.id == trophy and e.qty == recovered_qty) and GameState.museum_collection.get(trophy) == recovered_qty,
		"The completed cart countdown must settle the guard kill and physically recovered trophy")
	_check(home.report_modal.visible and report.get("first_reds",[])==["find_oldmoon_astrolabe"] and report.shipment.id==DISPATCH_FIND
		and report.entry_fee==entry.fee and report.exit_fee==cart.fare and GameState.gold==balance-int(entry.fee)-int(report.shipment.fee)-int(cart.fare),
		"Returning across the actual scene transition did not preserve the ticket, parcel, postage and first-red stamp")
	await _capture("p4-expedition-return.png")
	var slip := home.report_modal
	_check(not slip._receipt.is_visible_in_tree(),"The first return view keeps the item gallery in front")
	slip._details_button.grab_focus()
	_tap_key(KEY_ENTER)
	_check(slip._receipt.is_visible_in_tree() and slip._receipt.find_children("*","Label",true,false).any(func(n): return "索道已送达" in n.text),"The receipt opens with the freight destination and paid fares")
	_tap_key(KEY_ENTER)
	home.report_modal._store.pressed.emit()
	_check(GameState.backpack.count_def("ore_iron")==1 and home.report_modal._store.disabled,"Classified deposit did not retain the ore brought from home")
	var gold := GameState.gold
	tree.change_scene_to_file(MENU)
	menu = await _wait_scene(MENU)
	if menu == null or not _press(menu,"继续游戏"): return _finish()
	home = await _wait_scene(HOME) as HomesteadScene
	if home == null: return _finish()
	_check(home.report_modal.visible and home.report_modal._store.disabled and home.report_modal._sell.disabled and GameState.gold==gold
		and GameState.count_all_owned("find_oldmoon_astrolabe")==1 and GameState.count_all_owned(DISPATCH_FIND)==1,"Continuing the dispatched estate duplicated or lost its deposit")
	if not _press(home.report_modal,"返回庄园"): return _finish()
	_check(not home.player.controls_locked and SaveSystem.load_game() and GameState.last_raid_report.is_empty(),"Acknowledging the saved return did not restore normal estate controls")
	_check(GameState.museum_collection.get(trophy) == recovered_qty and GameState.count_all_owned(trophy) >= recovered_qty and GameState.discovered_mobs.has("skeleton"),"Reloading home keeps the combat trophy, its extraction stamp and the defeated guard in the codex")
	await _sell_and_exhibit(home)
	print("EXPEDITION RESULT | seed %d | kills %d | blocks %d | corpse %s" % [GameState.current_raid_seed,report.kills,report.blocks_mined,trophy])
	# Exercise the tallest return screen at the project's native viewport after the saved gameplay assertions.
	var overflow: Dictionary = report.duplicate(true)
	overflow.home_recovered = 2
	for id: String in EstateCollection.AURAS:
		overflow.finds.append({"id":id,"uid":-1,"qty":1,"remaining":0,"value":int(ItemDB.get_item(id).sell_value)})
		overflow.first_reds.append(id)
	GameState.last_raid_report = overflow
	home.report_modal.open_modal()
	home.report_modal._handle(false)
	for i in 3: await tree.process_frame
	var panel := home.report_modal._body.get_parent() as Control
	var scroller := panel.find_children("*","ScrollContainer",true,false)[0] as ScrollContainer
	_check(get_viewport().get_visible_rect().encloses(panel.get_global_rect()) and scroller.get_v_scroll_bar().max_value>scroller.size.y,
		"A two-row scrollable gallery, freight, rescue, companion and action notice must fit together in the game viewport")
	_finish()


func _finish() -> void:
	SaveSystem.delete_save()
	print("EXPEDITION SCENE FLOW | %d checks | %d failures" % [_checks,_failures])
	AudioManager.quit_game(1 if _failures>0 else 0)
