extends "res://tests/journal_playthrough.gd"
## Continue only from the title menu. Snapshots are copies of the game's own receipts.
const PEOPLE := ["alchemy","furniture","auction","gatehouse","steward","arachne","luna","ignis","celine"]
const B = preload("res://scripts/data/estate_business.gd")
const PH := AuctionModal.Phase
var mode := OS.get_environment("LAF_PEOPLE")
var until := int(OS.get_environment("LAF_UNTIL"))

func review_people() -> Array:
	var only:=OS.get_environment("LAF_ONLY")
	return Array(only.split(",")) if not only.is_empty() else PEOPLE

# Optional readback against one of the game's own pre-claim saves. The
# reviewer must supply an isolated copy, like the campaign runner.
func review() -> void:
	var original := Loc.lang
	await super.review()
	Loc.set_language(original,false)
	if mode!="receipt": return
	var names := review_people()
	if names.size()!=1 or not J.ready(names[0]):
		await fail("expected one available chapter")
		return
	var k: String = names[0]
	var rank := GameState.get_merchant_level(k)
	await collect(k)
	await check_claim(k,rank)
	trace("receipt verified "+k+str(J.steps(k)))


func check_claim(k: String, rank: int) -> void:
	if k in J.TRADERS and GameState.get_merchant_level(k)!=maxi(rank,1+J.steps(k)/2):
		await fail("rank "+k)
	if J.done(k) and J.ENDINGS.has(k) and J.ending(k)=="": await fail("no ending")


func note(label: String) -> void:
	seq+=1
	var logline := ""
	for k in PEOPLE:
		var val := GameState.get_affection(k) if k in J.FRIENDS else GameState.get_merchant_level(k)
		logline+=" %s:%d/%d"%[k,J.steps(k),val]
	trace("%s | %d cu, fame %d%s"%[label,GameState.gold,J.renown(),logline])
	if FileAccess.file_exists(SaveSystem.save_path):
		DirAccess.copy_absolute(SaveSystem.save_path,folder.path_join("%03d_%s.json"%[seq,label]))

func claim_all() -> void:
	for k in PEOPLE:
		while J.ready(k):
			var rank := GameState.get_merchant_level(k)
			await collect(k)
			await check_claim(k,rank)
	if home.lord_book.visible: await tap(KEY_J)

func campaign() -> void:
	if home.report_modal.visible:
		home.report_modal.close_modal()
		await frames(10)
	await talk()
	note("start")
	await claim_all()
	if mode=="review": return
	if mode=="heart":
		await frames(24)
		await hammer()
		return
	if mode=="visit":
		var g:=OS.get_environment("LAF_ONLY")
		await see(g)
		note("visit")
		var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.save_path))
		var live: Dictionary=JSON.parse_string(JSON.stringify(GameState.girls_state[g]))
		for key in ["line_visits","shared_memory","talked_today","dated_today","gifted_today","affection","reward_claimed"]:
			if saved.girls_state[g].get(key)!=live.get(key): await fail("unsaved "+key)
		await claim_all()
		trace("verified visit "+g)
		return
	if mode=="verify":
		for k in PEOPLE:
			if not J.done(k) or J.ready(k) or J.steps(k)!=J.LINES[k].size(): await fail("incomplete "+k)
			if k in J.ENDINGS and J.ending(k)=="": await fail("no ending "+k)
			if k in J.TRADERS and GameState.get_merchant_level(k)!=6: await fail("rank "+k)
			if k in J.FRIENDS and not GameState.girls_state[k].reward_claimed: await fail("gift "+k)
			await book(k)
			for action in ["Claim","Keep","Exhibit","Confirm","Track"]:
				if home.lord_book.page.has_node(action): await fail("stale "+action+" "+k)
			await tap(KEY_J)
		trace("verified nine story endings, no repeat claims, tax %d arrears %d"%[B.tax(),GameState.business.get("arrears",0)])
		return
	if mode in ["inspect","contract"]:
		await frames(25)
		await capture("street")
		await store_at(OS.get_environment("LAF_STORE") if not OS.get_environment("LAF_STORE").is_empty() else "smith")
		await section("contracts")
		await capture("trade")
		if mode=="contract":
			var rep := J.renown()
			var shop := home.shop_modal
			var done := false
			for btn:Button in shop._board.find_children("*","Button",true,false):
				if btn.text!=Loc.t("领取") or btn.disabled: continue
				await press(btn)
				if J.renown()!=rep+1: await fail("trade fame")
				trace("counter "+shop._status.text+" fame "+str(J.renown()))
				await capture("paid")
				done=true
				break
			if not done: await fail("no available job")
		return
	await settle_debt()
	for day in 98:
		if until>0 and GameState.day>until: break
		if mode=="east":
			await see(GameState.current_visitor_id)
			mode="travel"
		if mode=="tonic":
			await store_at("alchemy")
			await section("stock")
			for bottle in 7:
				if GameState.count_carried_item("pot_heal")<7: await buy("pot_heal")
			home.shop_modal.close_modal()
			await frames(8)
			mode="travel"
		if mode=="raise":
			await store_at("smith")
			await cash_in()
			home.shop_modal.close_modal()
			await frames(8)
			mode="travel"
		if mode!="travel":
			if GameState.day>50 and GameState.girls_state.ignis.status=="settled" and not GameState.girls_state.ignis.get("assist_claimed_today",false):
				await assist("ignis")
			await bounties()
			if B.next_auction_day()==GameState.day and GameState.gold<2500 and not B.lots().is_empty():
				await hammer()
				await claim_all()
			await settle_debt()
			await prepare()
			if J.steps("ignis")==2 and GameState.gold>120 and GameState.count_all_owned("ore_iron")>0:
				await ground(43)
				await forge("ignis")
		if mode=="prep": return
		if mode!="travel":
			trace("tax %d arrears %d"%( [B.tax(),GameState.business.get("arrears",0)] ))
			await socialize()
			await workday()
		mode=""
		await claim_all()
		if PEOPLE.all(func(k): return J.done(k)): break
		await sortie()
		await claim_all()
		if PEOPLE.all(func(k): return J.done(k)): break
	note("end")

func ground(x: float) -> void:
	await walk(x*16)
	for i in 4:
		if p.position.y>=525: break
		key(KEY_S,true)
		await tap(KEY_SPACE)
		await frames(24)
		key(KEY_S,false)
	await frames(8)

func wait_phase(h: AuctionModal,states: Array) -> void:
	for i in 2000:
		if h.phase in states or h._day_report.visible: return
		await frames(1)
	await fail("stalled %d %s"%[h.phase,h._warning])

func counter() -> void:
	var v:=B.visitor()
	if v.is_empty() or (v.done and v.number>=10): return
	await ground(18)
	await street(18,"gatehouse")
	var h=home.gatehouse_modal
	for n in 10:
		if h.phase==PH.PREPARE or h.phase==PH.DONE: await press(h._main)
		await wait_phase(h,[PH.OFFER])
		if h._day_report.visible: break
		v=B.visitor()
		var ask:=int(v.offer)
		var inspect:=int(v.who)!=5
		var want:=str(J.record("gatehouse")[0]) if not J.done("gatehouse") else ""
		var budget:=mini(42 if J.done("gatehouse") else 82,GameState.gold/8)
		if inspect and (want in ["inspect","bargain"] or ask<=budget):
			if h._look.visible:
				await press(h._look)
				for j in 2:
					if j in h._card.found: continue
					h._card.examine(h._card._site(j))
					await frames(62)
				if h._look.visible: await press(h._look)
		var buy:bool=(inspect and ask<=budget and want!="pass") or (not inspect and GameState.count_all_owned(v.id)>0)
		if buy and inspect and not h._card.found.is_empty() and h._lens.visible: await press(h._lens)
		if buy and h._evidence.visible: await press(h._evidence)
		if buy and not h._main.disabled: await press(h._main)
		else: await press(h._pass)
		if h.phase==PH.OFFER: await press(h._pass)
		await wait_phase(h,[PH.DONE])
		trace("guest %d ask%d %s %s wallet%d auctionable %d"%[v.number,ask,v.result,J.count_text("gatehouse"),GameState.gold,B.lots().size()])
		if h._day_report.visible or v.number>=10 or J.ready("gatehouse") or J.ready("steward"): break
	if h._day_report.visible: h._close_day_report()
	elif h.visible: h.close_modal()
	await frames(8)

func workday() -> void:
	for i in 10:
		var v:=B.visitor()
		if v.done and v.number>=10: break
		if J.steps("gatehouse")>=8 and J.steps("gatehouse")!=9 and J.steps("steward")!=3 and (B.lots().filter(func(it):return ItemDB.get_item(it.def_id).cat=="loot").size()>=3 or GameState.gold<125 or (GameState.day%3!=0 and GameState.gold>=3000)): break
		await counter()
		await claim_all()
	for i in 5:
		if B.next_auction_day()!=GameState.day or B.lots().is_empty(): break
		if not await hammer(): break
		await claim_all()
	note("business")

func hammer() -> bool:
	if p.position.y>=470:
		await walk(42*16)
		await walk(18*16)
	if p.position.y>406:
		await walk(29*16)
	await street(24,"auction")
	var h=home.auction_modal
	if h._day_report.visible:
		h._close_day_report()
		await frames(5)
		return true
	var index := -1
	for i in h._lots.size():
		if mode=="heart" and h._lots[i].def_id!=GameState.Finale.HEART: continue
		if ItemDB.get_item(h._lots[i].def_id).cat in ["loot","mod","pickaxe","helmet","armor","legs","weapon","rig","bag","accessory"]:
			index=i
			break
	if index<0 or h.phase!=PH.WELCOME or h.result!="":
		h.close_modal()
		await frames(4)
		return false
	for j in index/h.LOT_PAGE_SIZE: await press(h._next)
	await press(h._shelf.get_child(index%h.LOT_PAGE_SIZE))
	var id: String=h._lots[index].def_id
	if mode=="heart":
		trace("heart preview "+h._props.terms)
		if not h._props.terms.contains(Loc.t("仅剩一颗，真结局需陈列")): await fail("missing keepsake warning")
		await capture("heart")
		return false
	h._price.fill(maxi(1,int(h.recommended*.88)))
	h._on_price_changed()
	await frames(4)
	if h._main.disabled:
		h.close_modal()
		await frames(4)
		return false
	await press(h._main)
	await wait_phase(h,[PH.DECIDE,PH.DONE])
	if h.phase==PH.DECIDE:
		await press(h._main)
		await wait_phase(h,[PH.DONE])
	trace("auction %s %s balance%d"%[id,h.result,GameState.gold])
	if h._day_report.visible: h._close_day_report()
	else: h.close_modal()
	await frames(8)
	return true

func sell_return() -> bool:
	return GameState.day>=4 and GameState.count_all_owned("ore_copper")>=4 and GameState.count_all_owned("ore_iron")>=4

func sortie() -> void:
	var target := ""
	if J.steps("steward") in [11,12]:
		await pin("steward")
		await hunt(J.boss_target())
		return
	for k in ["alchemy","auction","ignis","arachne","steward","furniture","luna","gatehouse","celine"]:
		if J.done(k) or J.locked(k)!="": continue
		var site:=J.target_site(J.record(k)[0],k)
		if site>=0 and (J.SITE.family(site) not in [4,5] or (GameState.gold>=220 and (k not in J.FRIENDS or GameState.girls_state[k].status=="settled"))):
			target=k
			break
	if target=="":
		for k in ["arachne","ignis","celine","steward","alchemy"]:
			if not J.done(k) and J.locked(k)=="" and J.record(k)[0].begins_with("boss:"):
				if k=="ignis" and (J.steps("celine")<6 or GameState.gold<1050) and GameState.equipped_weapon=="wpn_musket": continue
				if J.record(k)[0]=="boss:boss_warden" and (not GameState.departure_quote("abyss").ok or (k=="steward" and J.steps("celine")<6)): continue
				await pin(k)
				await hunt(J.boss_target())
				return
		for k in ["steward","luna"]:
			if not J.done(k) and J.locked(k)=="" and J.record(k)[0]=="depth":
				target=k
				break
	if target!="":
		await pin(target)
		if (J.trail()>=0 and J.SITE.family(J.trail()) in [4,5]) or J.record(target)[0]=="depth":
			await undercroft()
			return
	await enter("shallow")
	await gallery(29)
	await gallery(35)
	await rope(40.6)
	await walk(79.3*16)
	await frames(24)
	await leave()


const ROOMS := {
	"luna":[4,"furn_jelly_bed","furn_cauldron"],
	"arachne":[5,"furn_silk_hammock","furn_spider_loom"],
	"ignis":[3,"furn_gold_hoard_bed","furn_fireplace"],
	"celine":[2,"furn_prayer_cot","furn_soul_lantern","furn_bookshelf"]
}

func store_at(k: String) -> void:
	var x := int({"smith":34,"alchemy":66,"furniture":50}[k])
	if k=="furniture":
		await walk(65*16)
		await walk(50*16)
	else: await ground(x)
	await street(x,"shop")
	if home.shop_modal.shop_kind!=k: await fail("wrong store")

func section(k: String, sub: String="") -> void:
	var shop:=home.shop_modal
	for btn in shop._tabs.get_children():
		if btn.get_meta("key","")==k: await press(btn)
	if sub!="":
		for btn in shop._filters.get_children():
			if btn.get_meta("key","")==sub: await press(btn)

func buy(id: String) -> bool:
	var shop=home.shop_modal
	if not shop._tiles.has(id):
		trace("not stocked "+id)
		return false
	await press(shop._tiles[id])
	if shop._action.disabled:
		trace("blocked "+id+" "+shop._action.text)
		return false
	var was:=GameState.gold
	await press(shop._action)
	trace("buy %s %d balance %d"%[id,was-GameState.gold,GameState.gold])
	return was>GameState.gold

func cash_in() -> void:
	var shop:=home.shop_modal
	var was:=GameState.gold
	await section("sell")
	for index in [1,0]:
		shop._source_picker.item_selected.emit(index)
		await frames(2)
		for entry in shop._offers.values().duplicate():
			var it:ItemInstance=entry.instance
			if it.for_auction or (B.is_auctionable(it) and not (it.def_id in ["find_ore_streakplate","find_suture_bobbin","find_goblet_marker"] and GameState.gold<180)): continue
			var id:=it.def_id
			var cat:=str(ItemDB.get_item(id).cat)
			var spare:bool=(id=="pot_heal" and GameState.count_carried_item(id)-it.count>=5) or (id=="ammo_lead" and GameState.count_carried_item(id)-it.count>=80)
			if not spare and id not in ["ammo_arrow","ammo_bolt","ammo_silver_ap","med_splint","ore_gold","pot_feather","item_bomb","key_crimson_red","key_dungeon_gold"] and not id.begins_with("find_") and cat not in ["mod","rig","bag","helmet","legs","armor","weapon"]: continue
			if id in GameState.owned_gifts() and (GameState.gold>=200 or id=="find_suture_bobbin"): continue
			await press(shop._tiles[entry.key])
			await press(shop.get_node("SaleConfirmation")._sell)
	trace("sold %d cu balance%d"%[GameState.gold-was,GameState.gold])

func prepare() -> void:
	var g:=GameState.current_visitor_id
	var host:bool=ROOMS.has(g) and GameState.girls_state[g].status=="visiting"
	var needs:=GameState.count_carried_item("ammo_lead")<24 or GameState.get_repair_all_cost()>=28
	var payday:=GameState.day>=50 or GameState.day%2==1 or GameState.stash.items.size()>32
	if (host and not GameState.lair_rooms[ROOMS[g][0]].unlocked) or needs or payday or mode=="prep" or (GameState.day>40 and GameState.gold>1550 and GameState.equipped_weapon=="wpn_musket"):
		await store_at("smith")
		await cash_in()
		await section("service")
		if GameState.get_repair_all_cost()>0: await buy("repair")
		if GameState.day>=25 and GameState.get_insure_all_cost()>0 and GameState.gold>=GameState.get_insure_all_cost()+120: await buy("insure")
		await section("stock","ammo_pick")
		for i in 3:
			if GameState.count_carried_item("ammo_lead")>=(84 if GameState.gold>1000 else 30): break
			await buy("ammo_lead")
		if GameState.get_pickaxe_power()==1 and GameState.gold>1250: await buy("pick_iron")
		if GameState.equipped_weapon=="wpn_mlock_t1_rust" and GameState.gold>480:
			await section("stock","ranged")
			await buy("wpn_musket")
		if GameState.equip_slots.armor.def_id=="arm_hunter_coat" and GameState.gold>740:
			await section("stock","armor")
			await buy("arm_inquisitor_plate")
		if GameState.day>40 and not GameState.equip_slots.get("bag") and GameState.gold>=860:
			await section("stock","bag_rig")
			await buy("bag_abyss_expedition")
		if GameState.day>40 and GameState.gold>1550 and GameState.equipped_weapon=="wpn_musket" and (g=="" or not host or GameState.gold>2900):
			await section("stock","ranged")
			await buy("wpn_mlock_t6_abyss")
		if GameState.gold>780 and GameState.day>=27:
			await section("stock","armor")
			if GameState.equip_slots.helmet.def_id=="helm_leather": await buy("helm_t2_steel")
			if GameState.equip_slots.legs.def_id=="legs_t1_cloth": await buy("legs_t2_iron")
		for cat in ["ranged","armor"]:
			await section("stock",cat)
			for id in ["wpn_musket","wpn_xbow_t3_repeat","arm_inquisitor_plate","legs_t2_iron","helm_t2_steel"]:
				if home.shop_modal._offers.has(id):
					var offer:Dictionary=home.shop_modal._offers[id]
					trace("%s %d locked %s"%[id,offer.price,offer.locked])
		home.shop_modal.close_modal()
		await frames(6)
	if GameState.count_carried_item("pot_heal")<(5 if GameState.gold>1800 else 2) or J.steps("arachne")==1:
		await store_at("alchemy")
		await section("stock")
		for i in 6:
			if GameState.count_carried_item("pot_heal")<(6 if GameState.gold>1400 else 2): await buy("pot_heal")
		if J.steps("arachne")==1:
			for i in 2:
				if not J.ready("arachne"): await buy("med_bandage")
		home.shop_modal.close_modal()
		await frames(6)
		await claim_all()
	trace("gear %d"%RaidRoutes.readiness(GameState.equip_slots))
	if host and not GameState.can_girl_move_into_room(g,ROOMS[g][0]).ok:
		await furnish(g)
	note("prepared")

func furnish(g: String) -> void:
	var kit:Array=ROOMS[g]
	var r:int=kit[0]
	if not GameState.lair_rooms[r].unlocked:
		var cost:=GameState.room_expansion_cost(r,false)
		for id in kit.slice(1): cost+=int(ItemDB.get_furniture(id).price)
		if GameState.gold<cost+int(GameState.business.get("arrears",0)):
			trace("room short %d"%(cost-GameState.gold))
			return
		await store_at("furniture")
		await section("rooms")
		await buy("room"+str(r))
		await section("stock")
		for id in kit.slice(1): await buy(id)
		home.shop_modal.close_modal()
		await frames(10)
		note("furniture_"+g)

	await hall(r,false)
	var m=home.manor
	await press(m.edit_button)
	for id in kit.slice(1):
		if Layout.pieces(r).any(func(piece): return piece.furn_id==id): continue
		m.take_from_stock(m.warehouse_ids.find(id))
		var placed:=false
		for x in [2,8,3,7,1,6]:
			for y in [2,8,1,.5,0,3,7]:
				var at:=Vector2(x,y)
				if m.preview(at) and m.commit(at):
					placed=true
					break
			if placed: break
		if not placed: await fail("decor "+id)
		await frames(5)
		m.cancel()
	await press(m.edit_button)
	var good:=GameState.can_girl_move_into_room(g,r)
	trace("room ready "+g+" "+str(good))
	if not good.ok: await fail("furniture rating")
	await capture(g+"_room")
	m.close()
	await frames(8)
	note("ready_"+g)

func hall(r:int, chat:bool) -> void:
	await street(101,"manor")
	var m=home.manor
	# Use the same walkable furniture footprints as the isometric movement code.
	for iteration in 180:
		var s=m.stage
		if s.room==r and not chat: break
		if s.room==r and Stage.project(s.actor).distance_to(s.guest_feet())<40: break
		var toward:=r
		if s.room!=r and not Layout.doors(s.room).has(r):
			for id in Layout.doors(s.room):
				if Layout.unlocked(id) and Layout.PLAN[id].distance_to(Layout.PLAN[r])<Layout.PLAN[s.room].distance_to(Layout.PLAN[r]):
					toward=id
					break
		var goal:Vector2=Layout.doors(s.room)[toward] if s.room!=r else Stage.ground(s.guest_feet())
		var grid:=AStarGrid2D.new()
		grid.region=Rect2i(0,0,41,41)
		grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		var items=Layout.pieces(s.room)
		for y in 41:
			for x in 41:
				if not Layout.walkable(Vector2(x,y)/4,items,s.room): grid.set_point_solid(Vector2i(x,y))
		var start := Vector2i((s.actor*4).round())
		grid.set_point_solid(start,false)
		var path:=grid.get_id_path(start,Vector2i((goal*4).round()),true)
		var dest := Vector2(path[mini(3,path.size()-1)])/4 if path.size()>1 else goal
		if s.room!=r and s.actor.distance_to(goal)<.85: dest=goal+(goal-Vector2(5,5)).normalized()
		for i in 5:
			if m.stage!=s or s.actor.distance_to(dest)<.1: break
			room_goal(dest-s.actor)
			await frames(1)
	room_goal(Vector2.ZERO)
	trace("manor %d at %s guest %s" % [m.stage.room,m.stage.actor,m.stage.guest])
	if m.stage.room!=r: await fail("path to room")

func socialize() -> void:
	for g in ROOMS:
		if GameState.girls_state[g].status=="away" or J.done(g): continue
		if GameState.get_affection(g)>=500 and J.steps(g)<7: continue
		await see(g)
		await claim_all()

func see(g: String) -> void:
	var resident:bool=GameState.girls_state[g].status=="settled"
	var m=home.manor
	if resident: await hall(GameState.girls_state[g].lair_idx,true)
	else:
		for turn in 7:
			var at:Vector2=home._girl_ai[g].spr.position
			await walk(at.x)
			if home._nearest_hotspot.get("kind","")=="girl": break
	await tap(KEY_E)
	var v=home.romance_modal
	if not v.visible: await fail("conversation")
	if film: await frames(54)
	await press(v._actions_box.get_child(0))
	if not resident and int(v._visit_stage.get(g,0))==1: await press(v._actions_box.get_child(0))
	if J.steps(g)==7:
		trace("final talk at %d, mark %s"%[GameState.get_affection(g),J.count_text(g)])
	await capture(g+"_chat"+str(GameState.day))
	await press(v._tabs[1])
	var best: Button
	var value := 0
	for btn in v._gifts_box.get_children():
		if btn is Button and not btn.disabled:
			var gain:=int(str(btn.text).get_slice("+",1))
			if gain>value:
				value=gain
				best=btn
	if best!=null:
		trace("gift "+best.text)
		await press(best)
	await press(v._tabs[2])
	var date=v._pacts_box.get_child(1 if resident else 0)
	if not date.disabled: await press(date)
	trace(g+" visit %d pts"%GameState.get_affection(g))
	if J.steps(g)==7 and J.locked(g)=="" and not J.ready(g):
		await press(v._tabs[0])
		await press(v._actions_box.get_child(0))
		trace("repeat chat %d pts, mark %s"%[GameState.get_affection(g),J.count_text(g)])
	await capture(g+"_date"+str(GameState.day))
	v.close_modal()
	await frames(5)
	if resident: m.close()
	await frames(8)


func mine_ore(mineral:int,count:int) -> void:
	for k in PEOPLE:
		if J.done(k) or J.locked(k)!="": continue
		if J.record(k)[0] in ["ore","mine_ores"]:
			var id:="ore_copper" if mineral==TileWorld.T_ORE_COPPER else "ore_iron"
			count=GameState.count_all_owned(id)+3
			break
	await super.mine_ore(mineral,count)

func descend(col:int,y:int) -> void:
	await walk((col+.5)*16)
	key(KEY_S,true)
	for i in 560:
		if p.position.y>=(y-2.6)*16: break
		if i%5==0 and threat(160):
			var mob=threat(160)
			p.perform_primary_action(mob.melee_target(p.position-Vector2(0,16),13))
		if i>90 and i%45==0 and absf(p.position.x-(col+.5)*16)>8: await walk((col+.5)*16)
		await frames(1)
	key(KEY_S,false)
	await frames(10)
	trace("descend "+str(p.position/16))

func undercroft() -> void:
	await enter("crypt")
	var lead:=raid.hud.journal_site
	if J.trail()>=0:
		if not lead.is_finite(): await fail("missing trail")
		await bridge(roundi(lead.x/16),78)
		await search()
	await depart_west()

func depart_west() -> void:
	var west: Dictionary=raid.extractions[1]
	trace("western exit "+str(west.pos/16)+" "+west.kind+" "+str(raid._power_pos/16))
	if west.pos.x<80*16 and west.kind!="power_gate" and (west.kind!="paid_cart" or GameState.gold>=int(west.fare)):
		await bridge(34,78)
	elif GameState.gold<120 or west.pos.x<80*16:
		await bridge(86,78)
		await descend(88,87)
		await walk(80*16)
	else:
		await bridge(18,78)
		await descend(16,95)
		await walk(24*16)
	await fight(180)
	await leave()

func bounties() -> void:
	for i in GameState.ready_bounties():
		var k:="bounty"+str(i)
		await book(k)
		var b=home.lord_book
		await press(b.page.get_node("Claim"))
		if b.page.has_node("Confirm"): await press(b.page.get_node("Confirm"))
		if not J.done(k): await fail("claim "+k)
		trace("bounty balance %d"%GameState.gold)
	if home.lord_book.visible: await tap(KEY_J)

func climb(col:int,y:int) -> void:
	await walk((col+.5)*16)
	for i in 610:
		if p.position.y<(y-.8)*16: break
		key(KEY_W,true)
		if p.is_on_floor() and i%10==0 and i>10: key(KEY_SPACE,true)
		if i%10==5: key(KEY_SPACE,false)
		await frames(1)
	key(KEY_W,false)
	key(KEY_SPACE,false)
	trace("climb "+str(p.position/16))
	if p.position.y>y*16: await fail("rope ascent")

func hunt(boss:String) -> void:
	match boss:
		"mini_spider_queen":
			await enter("shallow")
			await rope(40.6)
			await walk(77*16)
			await bridge(46,43)
			await descend(44,45)
		"mini_fungal_colossus":
			await enter("crypt")
			await bridge(106,78)
			await fight(265)
			await descend(108,81)
		"mini_crimson_duke":
			await enter("crypt")
			await fight()
			await descend(66,125)
			await walk(62*16)
			await fight()
			await descend(59,130)
			await bridge(47,130)
		"boss_warden":
			await enter("abyss")
			await descend(100,166)
			await bridge(89,166)
	await fight()
	await walk(raid._boss_gates[boss].pos.x)
	await fight()
	await tap(KEY_E)
	await frames(65)
	if not is_instance_valid(raid._arena): await fail("boss door "+str(raid._nearby_interaction(p.position-Vector2(0,14)).kind))
	var stage:=raid._arena
	var control:=preload("res://tests/people_duel.gd").new()
	add_child(control)
	control.driver=self
	p.set_hotbar_slot(0)
	for tick in 15100:
		if stage.cleared: break
		if is_instance_valid(stage.boss):
			if tick%300==0: trace("duel %s hp %d phase %d vs hp%d ammo%d pos %s"%[boss,stage.boss.hp,2 if is_instance_valid(stage.boss.arena_form) else 1,GameState.hp,GameState.count_carried_item("ammo_lead"),p.position/16])
			if GameState.hp<=GameState.get_max_hp()-48 and tick%8==0 and p._action_cd<=0 and p.reload_timer<=0 and p.med_timer<=0 and p.roll_timer<=0 and not p.controls_locked and GameState.count_carried_item("pot_heal")>0:
				p.set_hotbar_slot(5)
				p.perform_primary_action(p.position)
				await frames(2)
				p.set_hotbar_slot(0)
				trace("quick heal %d"%GameState.hp)
			control._control_duel(p,stage.boss,stage)
		await frames(1)
	control._go(0)
	key(KEY_SPACE,false)
	if not stage.cleared: await fail("combat timeout")
	trace("cleared %s hp%d shots %d rolls %d heals %d"%[boss,GameState.hp,control._shot_count,control._roll_count,control._heals])
	control.queue_free()
	await frames(90)
	await walk(stage.chests[0].pos.x)
	await search()
	if boss=="boss_warden":
		await walk(stage.exits[0].pos.x)
		await leave()
		return
	await walk(stage.feet(4).x)
	await tap(KEY_E)
	await frames(75)
	if raid._arena!=null: await fail("exit boss arena")
	match boss:
		"mini_spider_queen":
			await climb(44,43)
			await walk(47*16)
			await bridge(79,43)
			await walk(80*16)
			await leave()
		"mini_crimson_duke":
			await bridge(57,130)
			await climb(59,125)
			await walk(62*16)
			await climb(66,78)
			await walk(63*16)
			await depart_west()
		"mini_fungal_colossus":
			await climb(108,78)
			await walk(105*16)
			await bridge(61,78)
			await depart_west()

func settle_debt() -> void:
	var debt:=int(GameState.business.get("arrears",0))
	if debt<=0 or GameState.gold<debt: return
	await ground(43)
	key(KEY_S,true)
	await street(38,"facility")
	key(KEY_S,false)
	var bench=home.workbench_modal
	await press(bench._tab_btns[5])
	await press(bench._list_box.find_child("Estate_",true,false))
	var cash:=GameState.gold
	for btn:Button in bench._list_box.find_children("*","Button",true,false):
		if btn.name=="PayTax":
			await press(btn)
			break
	if int(GameState.business.get("arrears",0))!=0 or cash-GameState.gold!=debt:
		trace(str(bench._list_box.find_children("*","Button",true,false).map(func(b):return str(b.name)+b.text))+" "+str(GameState.gold))
		await fail("tax payment")
	trace("tax paid %d cu"%debt)
	bench.close_modal()
	await frames(8)
	note("debt_paid")

func assist(g:String) -> void:
	await hall(GameState.girls_state[g].lair_idx,true)
	await tap(KEY_E)
	var v=home.romance_modal
	if not v.visible or v.girl_id!=g: await fail("assist")
	await press(v._tabs[2])
	await press(v._pacts_box.get_child(0))
	if not GameState.girls_state[g].assist_claimed_today: await fail("assist save")
	trace("assist "+g)
	v.close_modal()
	await frames(5)
	home.manor.close()
	await frames(8)
	note("assist_"+g)
