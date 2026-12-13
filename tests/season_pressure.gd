extends "res://tests/long_campaign.gd"
## New saves from first_day_flow. Travel, searching and the final wait for dawn
## are accelerated. Fighting, wear, treatments, commerce and saves run in game.
const CARD := preload("res://scripts/ui/counter_item_card.gd")
const FIELD := ["ammo_lead","med_bandage","pot_heal","med_splint","item_lockpick","item_torch","item_platform"]
const TRACKED := FIELD + ["ammo_silver_ap","ammo_abyss_tungsten"]
const SMALL := [18,2,1,1,1,5,4]
const EXPERT := [12,1,1,0,1,4,3]
var skilled := profile in ["expert","builder"]
var series := int(OS.get_environment("LAF_SEASON_SERIES"))
var log_dir := OS.get_environment("LAF_CAMPAIGN_DIR")
var daily := {}
var rows := []
var wallet := 0
var last_counts := {}
var move_key := KEY_NONE
var missed := false
var last_wear := 0.0
var bill_day := 30
var loose_tools := {}
const Market := preload("res://tests/season_market.gd")
var market: Market


func _run() -> void:
	if log_dir.is_empty(): return get_tree().quit(2)
	reparent(get_tree().root)
	SaveSystem.save_path = log_dir.path_join("campaign.json")
	verify(profile in ["regular","expert","builder","small","carry"],"unknown player")
	seed(460541+series*47)
	get_tree().change_scene_to_file(MENU)
	var menu := await _wait_scene(MENU)
	if not _press(menu,"继续游戏"): return get_tree().quit(1)
	home = await _wait_scene(HOME)
	_start_balance()
	var route := OS.get_environment("LAF_MARKET_ROUTE")
	verify(route in ["","usual","trade","clock","deep"],"unknown market simulation")
	if route in ["trade","clock","deep"]: market=Market.new(self,route,skilled)
	if stopping: return
	var limit := int(OS.get_environment("LAF_SEASON_LIMIT"))
	if limit<=0: limit=bill_day+5
	while GameState.day<=limit and not stopping:
		await _day_loop()
		if GameState.day>bill_day and int(GameState.business.get("arrears",0))==0: break
	if stopping: return
	var total := GameState.day
	var result := {"player":profile,"series":series,"next_day":total,"cash":wallet,
		"debt":GameState.business.get("arrears",0),"foreclosed":EstateBusiness.is_foreclosed(),
		"checks":journal.stats.checks,"days":rows,"market":route,"patron_seed":GameState.patron_seed}
	var file := FileAccess.open(log_dir.path_join({30:"season.json",60:"second.json",90:"third.json",120:"fourth.json"}[bill_day]),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "))
	file.close()
	print("SEASON PASS ",profile," ",series," next ",total," cash ",wallet," debt ",result.debt," checks ",journal.stats.checks)
	AudioManager.quit_game(0)


func _start_balance() -> void:
	verify(FirstDay.stage()=="done" and GameState.day==2 and GameState.gold==1597,"ordinary tutorial handoff")
	wallet = GameState.gold
	verify(GameState.restock_unload,"fresh game offers a protected reserve")
	if profile=="carry": GameState.restock_unload=false
	if skilled or profile=="small":
		for i in FIELD.size(): GameState.restock_targets[FIELD[i]] = (EXPERT if skilled else SMALL)[i]


func _reserve_material(_id: String) -> bool:
	return false


func _development() -> void:
	pass


func _mine_materials() -> void:
	if market and market.pending() and GameState.count_all_owned("ore_copper")<2 and GameState.hp>=35:
		await _mine_ore("ore_copper")


# Mine an exposed seam on the current map with the equipped tool.
func _mine_ore(id: String) -> void:
	var tile := TileWorld.T_ORE_COPPER if id=="ore_copper" else TileWorld.T_ORE_IRON
	var world := raid.tile_world
	var p := raid.player
	var at := world.world_to_tile(p.position)
	var best := INF
	var stand := Vector2.ZERO
	var seam := Vector2i(-1,-1)
	for y in range(maxi(3,at.y-52),mini(world.height-3,at.y+53)):
		for x in range(maxi(3,at.x-80),mini(world.width-3,at.x+81)):
			if world.get_tile(x,y)!=tile or world.is_solid(x,y-1): continue
			var d := float(at.distance_squared_to(Vector2i(x,y)))
			if d>=best: continue
			for side: int in [x-1,x+1]:
				if world.is_solid(side,y) and not world.is_solid(side,y-1) and not world.is_solid(side,y-2):
					best=d
					seam=Vector2i(x,y)
					stand=Vector2((side+.5)*TileWorld.TILE_SIZE,y*TileWorld.TILE_SIZE-1)
					break
	if seam.x<0: return
	p.position=stand
	p.velocity=Vector2.ZERO
	p.active_slot=1
	raid.cam.reset_smoothing()
	var before := GameState.count_carried_item(id)
	for frame in 130:
		await get_tree().physics_frame
		if not is_instance_valid(raid) or raid.raid_finished: return
		if world.get_tile(seam.x,seam.y)==tile: p.perform_primary_action(world.tile_to_world_center(seam.x,seam.y))
		elif GameState.count_carried_item(id)>before:
			daily.mined=id
			break
	p.active_slot=0
	_drain()


func _book(line: String, change: int) -> void:
	daily[line] = int(daily.get(line,0))+change
	wallet += change
	verify(GameState.gold==wallet,"%s %d expected cash %d got %d" % [line,change,wallet,GameState.gold])


func _check_disk(where: String) -> void:
	var previous := _fingerprint()
	var unload := GameState.restock_unload
	var quests = JSON.parse_string(JSON.stringify(GameState.active_quests))
	verify(SaveSystem.load_game(),where+" has a readable game save")
	var loaded := _fingerprint()
	verify(unload==GameState.restock_unload,where+" changed restock preference")
	verify(quests==JSON.parse_string(JSON.stringify(GameState.active_quests)),where+" daily bounties changed on reload")
	for k in previous:
		if previous[k]!=loaded[k]:
			print("DELTA ", k," ",JSON.stringify(previous[k],"",true,true)," => ",JSON.stringify(loaded[k],"",true,true))
		verify(previous[k]==loaded[k],where+" cold reload changed "+k)
	var tally := _inventory(GameState.to_save_dict())
	verify(tally.basis>=0 and wallet==GameState.gold,where+" material/wallet integrity")


func _trade() -> void:
	if GameState.day<3: return
	if market:
		market.trade()
		return
	# Accept only a public identification. Never inspect the sealed item's true
	# id or value when deciding whether to buy. Buy at most once per day.
	var attempts := 3 if skilled else 1
	for n in attempts:
		var v := EstateBusiness.visitor()
		if v.done or int(v.who)==5: return
		for mark in 3:
			verify(EstateBusiness.inspect_mark(v.id,v.opinion_seed,mark).is_empty(),"inspect visitor")
		var guess := CARD.judge(v.id,v.found,v.opinion_seed)
		var id := str(guess.get("id",""))
		var price := int(v.offer)
		var try_buy := not id.is_empty() and price<=mini(wallet/10,150 if skilled else 65)
		if try_buy:
			var quote := EstateBusiness.resale_value(id,int(v.qty))
			try_buy = quote>price*1.15 and int(guess.get("confidence",0))>=5
		if try_buy:
			verify(EstateBusiness.visit_action("evidence").is_empty(),"negotiate")
			price = int(v.offer)
			verify(EstateBusiness.visit_action("deal").is_empty(),"receive")
			_book("counter",-price)
			return
		verify(EstateBusiness.visit_action("pass").is_empty(),"decline")
		if n+1<attempts: verify(EstateBusiness.next_visitor().is_empty(),"queue")


func _sell_stock(clear: bool) -> void:
	for grid: GridInventory in [GameState.stash,GameState.backpack]:
		var source := EstateBuyback.WAREHOUSE if grid==GameState.stash else EstateBuyback.BACKPACK
		for it in grid.items.duplicate():
			if not it.searched or ItemDB.get_item(it.def_id).cat!="loot": continue
			if not clear and (_reserve_material(it.def_id) or EstateBusiness.is_auctionable(it) or (market and market.reserve(it.def_id))): continue
			var best := EstateBuyback.quote("smith",source,it.uid)
			if skilled:
				for shop in ["alchemy","furniture"]:
					var offer := EstateBuyback.quote(shop,source,it.uid)
					if int(offer.get("gold",0))>int(best.get("gold",0)): best=offer
			if int(best.get("gold",0))<=0: continue
			var receipt := EstateBuyback.settle(best)
			verify(receipt.ok and int(receipt.gold)==int(best.gold),"buyback receipt")
			_book("goods",int(best.gold))
			if market: market.record_sale(it,int(best.gold),false)


func _auction_day() -> void:
	if GameState.day%3!=0 or EstateBusiness.is_overdue(): return
	var queue := EstateBusiness.lots()
	for i in mini(5,queue.size()):
		var it := queue[i]
		if _reserve_material(it.def_id) or (market and market.reserve(it.def_id)): continue
		var price := EstateBusiness.suggested_opening(it)
		if OS.get_environment("LAF_OLD_OPENINGS")=="1": price = ceili(EstateBusiness.valuation(it)*(0.80 if skilled else 0.90))
		var opening := EstateBusiness.opening_cost()+int(GameState.business.get("fees",0))
		if opening>wallet: return
		verify(EstateBusiness.start_lot(it,price).is_empty(),"open lot")
		if stopping: return
		_book("auction",-opening)
		var a := EstateBusiness.auction()
		while not EstateBusiness.next_bid(a).is_empty():
			verify(EstateBusiness.record_bid().is_empty(),"floor bid")
			if stopping: return
		if skilled:
			if not EstateBusiness.last_real_bid(a).is_empty() and EstateBusiness.room_interest(a)!="买家开始收牌":
				verify(EstateBusiness.shill_bid(.10).ok,"protected invitation")
				if stopping: return
		verify(EstateBusiness.settle_lot().is_empty(),"auction settlement")
		var receipt: Dictionary = a.settlement
		daily.lots += int(receipt.sold)
		daily.unsold += int(not receipt.sold)
		_book("auction",int(receipt.cash))
		if market: market.record_sale(it,int(receipt.cash),true,receipt.sold,receipt.fee)
	if market and not EstateBusiness.auction().is_empty():
		verify(EstateBusiness.close_session().is_empty(),"close from one to five lots")
		verify(EstateBusiness.auction_report().cash==daily.auction,"net hammer vs cash")


func _supply() -> void:
	var min_health := 1.0
	for slot in ["armor","helmet","legs"]:
		var gear: ItemInstance = GameState.equip_slots[slot]
		if gear!=null: min_health=minf(min_health,gear.durability/gear.get_max_durability())
	var repair := GameState.get_repair_all_cost()
	if repair>0 and min_health<=(.40 if skilled else .65) and wallet>=repair:
		verify(GameState.repair_all_equipped().ok and GameState.get_repair_all_cost()==0,"repair")
		_book("repair",-repair)
	if GameState.relief_status().is_empty():
		verify(GameState.claim_miner_relief().ok,"relief")
		daily.relief=1
	var before := _counts()
	var quote := GameState.restock_quote()
	var actual := GameState.quick_restock_preset()
	for field in ["cost","stored","bought","returned","kept","missing"]:
		verify(actual[field]==quote[field],"restock changed between preview and delivery "+field)
	daily.unloaded=actual.returned
	daily.kept=actual.kept
	_book("restock",-int(actual.cost))
	var after := _counts()
	var total := 0
	for id in TRACKED:
		var units := int(after[id])-int(before[id])
		if units<=0: continue
		daily.bought[id] = units
		total += units*int(ItemDB.get_item(id).price)
	verify(total==actual.cost,"restock costs reflect actual bought units %d vs %d" % [total,actual.cost])
	daily.short = actual.missing


func _counts() -> Dictionary:
	var counts := {}
	for id in TRACKED: counts[id] = GameState.count_all_owned(id)
	for mag: Dictionary in [GameState.primary_mag,GameState.secondary_mag]:
		if counts.has(mag.ammo_id): counts[mag.ammo_id]+=int(mag.count)
	return counts


func _remaining() -> float:
	var cur := 0.0
	for slot in ["armor","helmet","legs"]:
		var item: ItemInstance = GameState.equip_slots[slot]
		if item!=null: cur+=item.durability
	return cur


func _take_tally() -> void:
	last_counts = _counts()
	last_wear = _remaining()


func _drain() -> void:
	if raid.raid_finished: return
	var current := _counts()
	for id in TRACKED:
		var used := int(last_counts[id])-int(current[id])
		if used>0: _adjust(daily.used,id,used)
		elif used<0:
			# Blasts can return destroyed platforms and torches through WorldDrop.
			verify(int(loose_tools.get(id,0))>=-used,"unaccounted field pickup "+id)
			_adjust(loose_tools,id,used)
			_adjust(daily.scavenged,id,-used)
	daily.wear += last_wear-_remaining()
	last_wear=_remaining()
	last_counts=current


func _walk(key: Key) -> void:
	if move_key==key: return
	if move_key!=KEY_NONE: _move_key(move_key,false)
	move_key=key
	if move_key!=KEY_NONE: _move_key(move_key,true)


func _field_tools() -> void:
	var tile := raid.tile_world.world_to_tile(raid.player.position)
	for tool in ["item_torch","item_platform"]:
		if tool=="item_platform" and GameState.day%2==0: continue
		var kind := TileWorld.T_TORCH if tool=="item_torch" else TileWorld.T_PLATFORM
		for delta in [Vector2i(1,-2),Vector2i(-1,-2),Vector2i(2,-1),Vector2i(-2,-1),Vector2i(0,-3)]:
			var at: Vector2i = tile+delta
			if raid.player.try_place_tile_item(tool,kind,raid.tile_world.tile_to_world_center(at.x,at.y)): break
	_drain()


func _approach(foe: CaveEnemy) -> bool:
	var world := raid.tile_world
	var cell := world.world_to_tile(foe.position)
	for x in [-3,3,-2,2,-1,1]:
		for y in [0,1,2,-1,3,4]:
			var col := cell.x+int(x)
			var row := cell.y+int(y)
			if not (world.is_solid(col,row) or world.is_platform(col,row)): continue
			if world.is_solid(col,row-1) or world.is_solid(col,row-2): continue
			raid.player.position=Vector2((col+.5)*TileWorld.TILE_SIZE,row*TileWorld.TILE_SIZE-1)
			raid.player.velocity=Vector2.ZERO
			raid.cam.reset_smoothing()
			return true
	return false


func _encounters() -> void:
	var p := raid.player
	var start := p.position
	var nearby := []
	for e in raid.entity_layer.get_children():
		if e is CaveEnemy and not e.is_boss(): nearby.append(e)
	nearby.sort_custom(func(a,b): return a.position.distance_squared_to(start)<b.position.distance_squared_to(start))
	p.damage_received.connect(func(amount: int, cause: String):
		_drain()
		if not cause.contains("瘴气"):
			daily.hits+=1
			daily.damage+=amount)
	var want := 3 if skilled else 2
	for foe in nearby:
		if not is_instance_valid(foe) or foe.hp<=0 or not _approach(foe): continue
		daily.foes.append(foe.kind)
		var first_hp: int = foe.hp
		if GameState.equipped_weapon=="wpn_shortsword" and (int(GameState.secondary_mag.count)>0 or ItemDB.GUN_AMMO.any(func(id):return GameState.count_carried_item(id)>0)):
			p.trigger_weapon_swap()
			if int(GameState.primary_mag.count)==0: p.start_reload()
		for frame in 174:
			await get_tree().physics_frame
			if not is_instance_valid(raid) or raid.raid_finished:
				_walk(KEY_NONE)
				return
			if not is_instance_valid(foe) or foe.hp<=0: break
			var delta: Vector2 = foe.global_position-p.global_position
			if delta.length()>225 or (frame>85 and first_hp==foe.hp): break
			if p.med_timer>0 or p.controls_locked or p.roll_timer>0: continue
			var melee := GameState.equipped_weapon=="wpn_shortsword"
			var move := KEY_NONE
			if melee and absf(delta.x)>25: move=KEY_D if delta.x>0 else KEY_A
			if not melee and skilled and absf(delta.x)<32: move=KEY_A if delta.x>0 else KEY_D
			_walk(move)
			if frame<(3 if skilled else 14): continue
			if skilled and foe._telegraph_t>0 and foe._telegraph_t<.16 and delta.length()<55:
				if melee and p.try_parry(): continue
				if p.try_dodge_roll(): continue
			if p.reload_timer>0:
				if skilled and p.perfect_reload_ready(): p.start_reload()
				continue
			if not melee and int(GameState.primary_mag.count)==0:
				if (skilled and delta.length()<58) or not p.start_reload(): p.trigger_weapon_swap()
				continue
			if p._melee_phase==PlayerSide.MeleePhase.NONE and (not melee or delta.length()<47):
				p.perform_primary_action(foe.global_position+Vector2(0,-13))
		_walk(KEY_NONE)
		_drain()
		# Use the normal timed treatment, including status effects and interruption.
		if GameState.bleeding_time>0 or GameState.fracture_time>0 or GameState.hp<GameState.get_max_hp()*(.55 if skilled else .78):
			if p.start_smart_medical_channel():
				for frame in 170:
					await get_tree().physics_frame
					if not is_instance_valid(raid) or raid.raid_finished: return
					if p.med_timer<=0: break
				_drain()
		if daily.foes.size()>=want or GameState.hp<35: break
	_drain()


func _search_route() -> void:
	var sites := raid.chests.duplicate()
	var from := raid.player.position
	var target_count := (5 if GameState.day%3==0 else 4) if skilled else (2 if GameState.day%3==0 else 3)
	if bill_day>=60: target_count+=1
	var source := market.search_source() if market else ""
	var nearby := {}
	if not source.is_empty():
		# Only go out of the way for one or two visible sites on the departure
		# layer. Do not seek loot from remote altar rooms to simulate a part run.
		var depth := raid._depth_tier_for_ty(raid.tile_world.world_to_tile(from).y)
		var eligible := []
		for site in sites:
			if site.cat not in ["normal","special","high"] or site.profile==31: continue
			if not market.cross_layer and raid._depth_tier_for_ty(raid.tile_world.world_to_tile(site.pos-Vector2(0,1)).y)!=depth: continue
			if ItemDB.MineCollectibles.chest_source(site.cat,site.title)==source: eligible.append(site)
		eligible.sort_custom(func(a,b): return a.pos.distance_squared_to(from)<b.pos.distance_squared_to(from))
		var count := eligible.size() if market.cross_layer else mini(eligible.size(),2 if skilled else 1)
		for n in count: nearby[eligible[n].pos]=true
		daily.market.detours=count
	# Only a pinned physical survey can guide this detour. It uses the same
	# box budget and the same looting rules as every other stop.
	var lead := raid.hud.journal_site
	sites.sort_custom(func(a,b):
		if lead.is_finite() and (a.pos==lead)!=(b.pos==lead): return a.pos==lead
		if nearby.has(a.pos)!=nearby.has(b.pos): return nearby.has(a.pos)
		if skilled and ((a.cat in ["special","high"])!=(b.cat in ["special","high"])):
			return a.cat in ["special","high"]
		return a.pos.distance_squared_to(from)<b.pos.distance_squared_to(from))
	var valuables: Array[ItemInstance] = []
	var picked := {}
	for c in sites:
		if c.container.items.is_empty() or c.cat in ["locked_safe","puzzle_vault","locked_vault","boss_room","boss","mini","elite"]: continue
		if c.locked and (c.cat!="high" or GameState.count_carried_item("item_lockpick")==0): continue
		raid.player.position=c.pos+Vector2(0,14)
		raid.player.velocity=Vector2.ZERO
		var closest := raid._nearby_interaction(c.pos)
		if closest.kind!="chest" or closest.data.container!=c.container: continue
		raid._try_interact_in_raid()
		if not raid._active_lock_target.is_empty(): raid._update_active_lockpicking(3.0)
		_drain()
		var ui := raid.loot_modal
		if not ui.visible: continue
		daily.boxes+=1
		for item: ItemInstance in c.container.items.duplicate():
			if not item.searched:
				ui._collect_item(item)
				ui._process(ui._search_dur+0.1)
			verify(item.searched,"search before deciding")
			if ui.treasure_card.visible: ui.treasure_card.dismiss()
			var id := item.def_id
			var is_loot: bool = ItemDB.get_item(id).cat=="loot"
			if not is_loot and not id in FIELD: continue
			if picked.has(id) or (is_loot and picked.size()>=target_count): continue
			var count := item.count
			ui._collect_item(item)
			var rest: ItemInstance = c.container.get_by_uid(item.uid)
			count-=rest.count if rest!=null else 0
			if count<=0: continue
			if is_loot:
				if market and daily.market.get("part","")==id: daily.market.found=id
				picked[id]=count
				var in_pack := GameState.backpack.get_by_uid(item.uid)
				if in_pack!=null: valuables.append(in_pack)
			else: _adjust(daily.scavenged,id,count)
		ui.close_modal()
		_take_tally()
		if picked.size()>=target_count or daily.boxes>=7: break
	valuables.sort_custom(func(a,b): return a.unit_value()>b.unit_value())
	for it in valuables:
		if not skilled and it.unit_value()<100: break
		GameState.backpack.transfer_to(it,GameState.safe_box)
	daily.found=picked.size()
	_take_tally()


func _leave() -> void:
	if not is_instance_valid(raid) or raid.raid_finished: return
	_drain()
	if missed:
		# Missed the route back. Advance only the clock and let ordinary
		# dawn damage and death settlement do the rest.
		raid.raid_time_left=.01
		for step in 100:
			if raid.raid_finished: break
			raid._process(1.21)
			if not raid.raid_finished:
				# Let the hit recovery timer elapse between miasma ticks.
				for i in 36:
					await get_tree().physics_frame
					if not is_instance_valid(raid) or raid.raid_finished: return
		verify(raid.raid_finished,"dawn must resolve the failed raid")
		return
	var paid := GameState.day%(6 if skilled else 4)==0 and wallet>=120
	for exit: Dictionary in raid.extractions:
		if (exit.id!="ext_rail" if paid else exit.kind!="free_hatch"): continue
		raid.player.position=exit.pos
		raid._try_interact_in_raid()
		verify(exit.active,"start exit")
		raid._update_extractions_and_prompts(float(exit.duration)+.5)
		return
	verify(false,"reachable extraction")


func _day_loop() -> void:
	var day := GameState.day
	journal.day=day
	seed(8329+day+series*47)
	daily={"day":day,"open":wallet,"goods":0,"auction":0,"lots":0,"unsold":0,"counter":0,"restock":0,
		"bounty":0,"repair":0,"entry":0,"exit":0,"tax":0,"paid":0,"relief":0,"short":0,"used":{},"bought":{},
		"scavenged":{},"hits":0,"damage":0,"wear":0.0,"foes":[],"found":0,"boxes":0,"lost":0,"lost_units":{}}
	if market: market.start_day()
	_trade()
	if stopping: return
	_sell_stock(false)
	_auction_day()
	if stopping: return
	if day>=bill_day and wallet<EstateBusiness.current_tax_target()+200: _sell_stock(true)
	if day>bill_day and wallet>0 and int(GameState.business.get("arrears",0))>0:
		var due := mini(wallet,EstateBusiness.current_tax_target())
		var previous := GameState.to_save_dict()
		verify(EstateBusiness.apply_tax([],wallet,false).is_empty() and EstateBusiness.receipt(previous,"").is_empty(),"pay during grace")
		_book("paid",-due)
		if int(GameState.business.get("arrears",0))==0:
			daily.close=wallet
			daily.debt=0
			rows.append(daily)
			_check_disk("repaid")
			return
	# A second veteran route invests the surplus, always keeping the current
	# bill and two gold in reserve. Use the actual permanent stash upgrades.
	if profile=="builder" and day in [9,18,27] and GameState.stash_level<GameState.STASH_UPGRADE_COSTS.size():
		var cost: int = GameState.STASH_UPGRADE_COSTS[GameState.stash_level]
		if wallet-cost>=EstateBusiness.current_tax_target()+200:
			verify(GameState.upgrade_stash(),"upgrade warehouse")
			_book("invest",-cost)
	_development()
	if stopping: return
	await _sortie(day)


func _sortie(day: int) -> void:
	_supply()
	if stopping: return
	daily.target=EstateBusiness.current_tax_target()
	daily.taxable=int(GameState.business.get("profit",0))
	if market:
		daily.market.receipts=EstateBusiness.trade_receipts()
		daily.market.progress=EstateBusiness.freight_progress()
		daily.market.stock_cost=_inventory(GameState.to_save_dict()).basis
		daily.market.pending_fees=int(GameState.business.get("fees",0))
		if day==bill_day: daily.accounts=GameState.business.get("accounts",{}).duplicate(true)
	daily.credit=EstateBusiness.freight_credit()
	daily.reserve=wallet
	var route := "crypt" if day%5==0 and GameState.departure_quote("crypt").ok else "shallow"
	var fare := int(GameState.departure_quote(route).fee)
	var payment := 0
	if day==bill_day:
		daily.tax=EstateBusiness.current_tax_target()
		payment=mini(wallet-fare,int(daily.tax))
		daily.balance=wallet-fare-int(daily.tax)
	home.launch_night_raid(460541+day+series*719,route)
	raid=await _wait_scene(MINE)
	if raid==null: return get_tree().quit(1)
	daily.entry=-fare
	daily.paid-=payment
	wallet-=fare+payment
	verify(GameState.gold==wallet and GameState.day==day,"deployment charge")
	if day==bill_day:
		verify(int(GameState.business.get("arrears",0))==int(daily.tax)-payment,"tax shortfall")
		verify(EstateBusiness.next_tax_day()==bill_day+30,"single seasonal bill")
	var night := day-(bill_day-30)
	missed = (night in [14,26]) if skilled else (night in [6,13,19,26])
	if OS.get_environment("LAF_SEASON_SAFE")=="1": missed=false
	loose_tools.clear()
	raid.tile_world.tile_mined.connect(func(_x, _y, tile, _pos):
		if tile==TileWorld.T_PLATFORM: _adjust(loose_tools,"item_platform",1)
		if tile==TileWorld.T_TORCH: _adjust(loose_tools,"item_torch",1))
	var packed := _counts()
	_take_tally()
	_field_tools()
	_search_route()
	await _encounters()
	if is_instance_valid(raid) and not raid.raid_finished: await _mine_materials()
	await _leave()
	if stopping: return
	home=await _wait_scene(HOME)
	if home==null: return get_tree().quit(1)
	var slip := GameState.last_raid_report
	verify(GameState.day==day+1 and int(slip.day_completed)==day and int(slip.entry_fee)==fare,"return and fare")
	_book("exit",-int(slip.exit_fee))
	daily.ok=slip.extracted
	daily.timeout=missed and "瘴气" in str(slip.subtitle)
	daily.profit=int(GameState.business.get("profit",0))
	daily.kills=slip.kills
	daily.credited=int(slip.get("freight_earned",0))
	if bill_day>=60:
		daily.goods_ids=[]
		for entry in slip.get("finds",[]):
			var found := str(entry.id)
			if ItemDB.get_item(found).get("cat")=="loot" and not found in daily.goods_ids: daily.goods_ids.append(found)
	daily.recovered=int(slip.get("finds_value",0))
	if not slip.extracted:
		daily.lost=int(slip.lost_value)
		daily.cause=slip.subtitle
		verify(daily.credited==0 and GameState.equip_slots.armor!=null,"no stamp on failure, insured gear returns")
	daily.wear=snappedf(daily.wear+last_wear-_remaining(),.01)
	var final := _counts()
	for id in TRACKED:
		var missing := int(packed[id])+int(daily.scavenged.get(id,0))-int(daily.used.get(id,0))-int(final[id])
		if missing!=0:
			verify(not slip.extracted and missing>=0,"unexplained supply difference "+id+" "+str(missing))
			daily.lost_units[id]=missing
	_check_disk("return")
	if stopping: return
	home.report_modal._finish_reveal()
	var bonus := 0
	for i in GameState.ready_bounties(): bonus+=int(GameState.active_quests[i].reward_gold)
	if EstateBusiness.is_foreclosed(): bonus=0
	var claim := home.report_modal.find_child("CollectBounty",true,false) as Button
	verify((claim!=null)==(bonus>0),"bounty offered exactly when earned and estate open")
	if stopping: return
	if bonus>0:
		verify(claim.is_visible_in_tree() and not claim.disabled,"visible reward")
		if OS.get_environment("LAF_REVIEW_DIR")!="" and not FileAccess.file_exists(OS.get_environment("LAF_REVIEW_DIR").path_join("bounty.png")):
			await _capture("bounty.png")
		claim.pressed.emit()
		_book("bounty",bonus)
		verify(claim.disabled and GameState.ready_bounties().is_empty(),"claimed bounty removed")
		_check_disk("bounty")
		verify(GameState.ready_bounties().is_empty(),"claimed bounty stayed claimed")
	if not home.report_modal._store.disabled: home.report_modal._store.pressed.emit()
	home.report_modal.close_modal()
	verify(GameState.last_raid_report.is_empty(),"close report")
	daily.debt=int(GameState.business.get("arrears",0))
	daily.close=wallet
	rows.append(daily)
	print("NIGHT ",JSON.stringify(daily))
