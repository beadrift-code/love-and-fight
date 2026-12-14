extends "res://tests/rivals_flow.gd"
## Generated-layout checks plus an actual two-way crossing. The save replay is bell_journey.
func _run() -> void:
	SaveSystem.save_path="user://bell_%s.json"%OS.get_process_id()
	for fixture in [[3,"crypt",10,false],[6,"shallow",10,false],[9,"abyss",11,false],
			[7,"crypt",13,false],[7,"crypt",15,true],[9,"crypt",14,true],[57,"crypt",217043,true]]:
		_build(fixture[0],fixture[1],fixture[2])
		_check((mine.city!=null)==fixture[3],"Day, route and seed decide the district")
		if mine.city!=null:
			var district := mine.city
			_check(mine.tile_world.width==560 and district.stock.size()==15,"Belfry layout and stock")
			_check(mine._nearby_interaction(district.gate-Vector2(0,14)).kind=="city","West gate is usable")
			for column in district.SHAFTS:
				for dx in [-1,0,1]:
					_check(mine.tile_world.is_platform(district.WEST+column+dx,district.STREET),"Shoulder clearance at grating")
				for y in range(district.STREET+1,district.DRAIN):
					_check(mine.tile_world.get_tile(column+district.WEST,y)==TileWorld.T_ROPE,"Continuous drain ropes")
			for site: Dictionary in district.stock.values():
				_check(mine.tile_world.prop_floor_y(site.pos)==site.pos.y,"Reachable floor beneath cache")
			_check(not mine.map_overlay._routes.has("bell_cart"),"City cart doesn't steal the mine compass")
			if fixture[0]==57: await _roundtrip()
		await _remove()
	await _caravan_checks()
	print("BELL DISTRICT | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)

func _roundtrip() -> void:
	var city := mine.city
	await city.cross()
	_check(city.inside and mine.map_overlay._routes.size()==1 and mine.map_overlay._routes.has("bell_cart"),"Cart is local")
	var stock: GridInventory=city.stock[89].container
	var item: ItemInstance=stock.items.pop_back()
	var remaining := stock.items.size()
	var time := mine.raid_time_left
	await city.cross()
	_check(mine.player.position.distance_to(city.gate)<2 and not mine.map_overlay._routes.has("bell_cart"),"Back to original mine")
	await city.cross()
	_check(city.stock[89].container==stock and stock.items.size()==remaining and stock.get_by_uid(item.uid)==null,"Re-entry cannot regenerate a cache")
	_check(mine.raid_time_left<=time and mine._arena==null,"One raid clock and no arena state")
	mine.player.position=city.foot(city.MARKET)
	var stall := city.stall
	mine._try_interact_in_raid()
	_check(stall.visible and mine.player.controls_locked,"Neutral trade locks field actions")
	GameState.gold=0
	mine._refresh_survey()
	_check(mine.map_overlay._return_gate.get("tile",Vector2i.ZERO).x==city.WEST+8 and mine.map_overlay._compass.visible,"Directions to free gate when short on fare")
	stall.buy()
	_check(GameState.gold==0 and not GameState.raid_run_buffs.has("city_buys"),"No credit")
	GameState.gold=1000
	stall.choose("key_blood_cellar")
	var ring := GameState.keychain
	GameState.keychain=GridInventory.new(1,1)
	GameState.keychain.add_item_auto("key_miner_foreman",1,true)
	stall.buy()
	_check(GameState.gold==1000 and not GameState.raid_run_buffs.has("city_buys"),"No charge when keyring full")
	GameState.keychain=ring
	stall.buy()
	stall.buy()
	_check(GameState.gold==505 and GameState.keychain.count_def("key_blood_cellar")==1,"One sale per raid")
	_check(GameState._raid_receipt(true,100).city_buys.get("key_blood_cellar")==495,"Trading is a separate expense")
	stall.close_modal()
	_check(not mine.player.controls_locked,"Close releases controls")
	mine.player.position=city.foot(151)
	city.tick()
	var planned := mine.rivals.routes.size()
	_check(city.alarm and city.posted and mine.rivals.routes.filter(func(p):return p.site.get("city",false)).size()==13,"Watch, porters, five elevated posts and reserve")
	city.tick()
	_check(mine.rivals.routes.size()==planned,"No repeated alarm spawns")
	await get_tree().create_timer(.54).timeout
	var roof: CaveEnemy
	for guard in mine.tile_world.rivals:
		if guard.crew==city.WATCH and guard.position.distance_to(city.foot(141,77))<18: roof=guard
	_check(roof!=null,"West tower lookout spawned on a real platform")
	if roof!=null:
		mine.player.position=city.foot(141)
		_check(roof.scavenger._sight(mine.player)==mine.player,"Lookout sees street below one-way platform")
		mine.tile_world.set_tile(city.WEST+141,86,TileWorld.T_MANOR_BRICK)
		_check(roof.scavenger._sight(mine.player)!=mine.player,"Solid masonry blocks overhead attacks")
		mine.tile_world.set_tile(city.WEST+141,86,TileWorld.T_EMPTY)
	mine.player.position=city.foot(city.CELLAR,city.DRAIN)
	_check(mine._nearby_interaction(mine.player.position-Vector2(0,14)).kind=="cellar","Silver key required")
	mine._try_interact_in_raid()
	_check(GameState.keychain.count_def("key_blood_cellar")==0 and not city.stock[city.CELLAR].locked,"Single use key")
	city.unlock()
	_check(mine.rivals.routes.size()==planned+2,"One cellar response only")

func _caravan_checks() -> void:
	for method in ["trade","rob","betray","divert","miss","cooldown"]:
		_build(57,"crypt",217043 if method in ["trade","divert"] else 217042)
		var city := mine.city
		var cart := city.convoy
		city.inside=true
		mine.player.position=cart.position
		var last: GridInventory=city.stock[cart.destination].container
		var item := "find_choir_fork" if cart.destination==279 else "find_telegram_key"
		var original := last.count_def(item)
		_check(cart.freight.count_def(item)==1,"A single shipment follows its destination")
		if method=="cooldown":
			GameState.bell_pacts.return_day=60
			mine.player.position=city.foot(127)
			city.tick()
			_check(not mine.rivals.routes.any(func(r):return r.get("captain",false)),"No repeat captain during recovery")
			await _remove()
			continue
		if method!="divert":
			GameState.gold=0
			mine._try_interact_in_raid()
			_check(cart.counter.visible and mine.player.controls_locked,"Wagon counter in reach")
			cart.buy()
			_check(not cart.travel_pass and cart.freight.count_def("pot_heal")==1,"No sale without funds")
			GameState.gold=500
			cart.counter.close_modal()
			mine._try_interact_in_raid()
			var fee := cart.price()
			if method=="rob":
				cart.counter.rob.pressed.emit()
				_check(cart.active() and not city.alarm,"First press does not break the seal")
				cart.counter.rob.pressed.emit()
				_check(not cart.active() and city.alarm and not mine.player.controls_locked,"Raiding calls the patrol")
				_check(mine.chests.back().container==cart.freight and last.count_def(item)==original,"Confiscated shipment cannot arrive")
				_check(GameState.bell_pacts.guild==-2 and cart.price()>fee,"Raids raise future tolls")
				await _remove()
				continue
			cart.buy()
			cart.buy()
			_check(GameState.gold==500-fee and cart.travel_pass and not cart.freight.count_def("pot_heal"),"Single paid transfer")
			_check(cart.price()<fee and city.permits({}),"Contract grants safe passage and standing")
			if method=="betray":
				city.violation()
				city.violation()
				_check(city.alarm and not city.permits({}) and GameState.bell_pacts.guild==-1,"Breach counted once")
				await _remove()
				continue
		for i in 3200:
			if not cart.active(): break
			if method=="trade": mine.player.position=cart.position-Vector2(50,0)
			if method=="divert" and cart.can_divert():
				mine.player.position=city.foot(cart.CHUTE,city.DRAIN)
				cart.divert()
				var count := mine.chests.size()
				cart.divert()
				_check(count==mine.chests.size() and cart.covert and not city.alarm,"Exactly one quiet diversion per load")
				_check(cart.freight.count_def("pot_feather")==0 and mine.chests.back().container.count_def("pot_feather")==1,"Diverted stack is physically removed")
			cart.tick(1./60.,96)
		_check(cart.stage==cart.Stage.DELIVERED and cart.freight.items.is_empty(),"Delivery finishes once")
		_check(last.count_def(item)==original+1,"Manifest reaches the actual depot")
		_check(GameState.bell_pacts.watch==int(method=="trade"),"Only a real escort earns watch credit")
		var state := GameState.to_save_dict()
		var ties := GameState.bell_pacts.duplicate()
		_check(GameState.load_save_dict(state) and GameState.bell_pacts==ties,"Relations persist")
		state.erase("bell_pacts")
		_check(GameState.load_save_dict(state) and GameState.bell_pacts.guild==0 and GameState.bell_pacts.watch==0,"Old campaign defaults to neutral")
		await _remove()
