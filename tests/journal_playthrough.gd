extends Node
## Live input regression. Use a private directory, a new save and the real scene tree.
## The driver may read state to steer but must never grant items, warp, advance time
## or send objective events. The only writable save setting is the isolated file path.
const J = preload("res://scripts/data/lord_journal.gd")
var folder := OS.get_environment("LAF_LIVE_DIR")
var home: HomesteadScene
var raid: AbyssRaidScene
var p: PlayerSide
var held := {}
var seq := 0
var stop_at := OS.get_environment("LAF_LIVE_STOP")
var film := OS.has_feature("movie") or OS.get_environment("LAF_LIVE_FILM")=="1"

func _ready() -> void:
	_run.call_deferred()

func trace(msg: String) -> void:
	print("%06d D%d | %s" % [Engine.get_physics_frames(),GameState.day,msg])

func fail(msg: String) -> void:
	push_error("LIVE STOP %s [%s] %s" % [msg, FirstDay.stage(), str(p.position if is_instance_valid(p) else null)])
	await AudioManager.quit_game(1)
	await get_tree().create_timer(60).timeout

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		# A fatal hit changes the scene while an input may still be held.
		# Preserve that actual settlement for inspection and end the attempt.
		if not is_instance_valid(p) and GameState.last_raid_report.get("extracted",true)==false:
			note("lost")
			await fail("expedition lost")

func key(code: Key, down: bool) -> void:
	# Desktop focus changes may release the engine key between two frames.
	if held.get(code,false)==down and (not down or Input.is_key_pressed(code)): return
	held[code]=down
	var e := InputEventKey.new()
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func tap(code: Key) -> void:
	key(code,true)
	await frames(2)
	key(code,false)
	await frames(2)

func press(btn) -> void:
	if not is_instance_valid(btn) or not btn.is_visible_in_tree() or btn.disabled: await fail("inactive button "+str(btn))
	btn.pressed.emit()
	await frames(4)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	if film and not is_instance_valid(raid): await frames(46 if not label.begins_with("after_") else 82)
	await frames(6)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))

func note(label: String) -> void:
	seq+=1
	trace("%s | %d cu, V%d %d pts B%d %d pts rank%d renown%d track %s" % [label,GameState.gold,J.steps("vivian"),GameState.get_affection("vivian"),J.steps("smith"),GameState.merchant_spent.get("smith",0),GameState.get_merchant_level("smith"),J.renown(),J.tracking()])
	if FileAccess.file_exists(SaveSystem.save_path):
		DirAccess.copy_absolute(SaveSystem.save_path, folder.path_join("%02d_%s.json"%[seq,label]))

func steer(dx: float) -> void:
	if is_zero_approx(dx):
		key(KEY_A,false)
		key(KEY_D,false)
		return
	var brake: float = p.velocity.x*absf(p.velocity.x)/(2300.0 if p.is_on_floor() else 1560.0)
	key(KEY_A,dx < -2.0 and dx < brake)
	key(KEY_D,dx > 2.0 and dx > brake)

func walk(x: float) -> void:
	for i in 1200:
		# A window focus change can release W while steering keeps A/D down.
		# Reassert only an existing climb command, like the horizontal keys.
		if held.get(KEY_W,false): key(KEY_W,true)
		var dx := x - p.position.x
		if absf(dx)<3.5 and absf(p.velocity.x)<55: break
		if i%70==60 and p.is_on_floor() and absf(p.velocity.x)<1.0: key(KEY_SPACE,true)
		if i%70==5: key(KEY_SPACE,false)
		steer(dx)
		await frames(1)
	steer(0)
	key(KEY_SPACE,false)
	await frames(10)
	trace("walk %s goal %.0f" % [p.position,x])
	if absf(x-p.position.x)>22: await fail("walk")

func arrive() -> void:
	await get_tree().scene_changed
	home = get_tree().current_scene
	p = home.player
	await frames(10)
	trace("home "+FirstDay.stage())

func talk() -> void:
	for i in 28:
		if not is_instance_valid(home) or not home.story_modal.visible: break
		home.story_modal._advance()
		await frames(5)

func street(x: float,kind: String) -> void:
	await walk(x*16)
	if home._nearest_hotspot.get("kind","")!=kind:
		await capture("miss")
		await fail("want "+kind+" at "+str(home._nearest_hotspot))
	await tap(KEY_E)

func rescue() -> void:
	if home.prologue_cinematic.visible: home.prologue_cinematic._finish_immediately()
	await talk()
	if not home.inv_modal.visible: await fail("no gear")
	var inv = home.inv_modal
	if film: await frames(58)
	if not inv._weapon_page.visible or inv._stash_box.visible: await fail("gift layout")
	if film: await frames(45)
	var part: ItemInstance = GameState.backpack.items.back()
	inv._bp_view._handle_left_click(part.gx,part.gy)
	inv._socket_widgets[0].drop_held_item()
	await frames(8)
	if film: await frames(50)
	inv.close_modal()
	await street(home.STREET.SHAFT_X,"raid_elevator")
	for i in 200:
		if get_tree().current_scene is AbyssRaidScene: break
		await frames(1)
	if not get_tree().current_scene is AbyssRaidScene: await fail("shaft")
	raid=get_tree().current_scene
	p=raid.player
	await frames(16)
	var station: Dictionary = raid.chests[0]
	await walk(station.pos.x)
	await tap(KEY_E)
	var core: ItemInstance = station.container.items[0]
	for i in 360:
		if core.searched: break
		await frames(1)
	if not core.searched: await fail("search")
	var modal = raid.loot_modal
	if film: await frames(38)
	modal._box_view._handle_left_click(core.gx,core.gy)
	modal._sb_view._handle_left_click(0,0)
	await frames(10)
	if film: await frames(44)
	modal.close_modal()
	await walk(raid.extractions[0].pos.x)
	await tap(KEY_E)
	await capture("rescue")
	await tap(KEY_E)
	if not raid.extractions[0].active: await fail("gate")
	await arrive()
	if film: await frames(105)
	home.report_modal.close_modal()
	await talk()
	for i in 180:
		if home.story_modal.visible: break
		await frames(1)
	await talk()
	note("rescue")

func receipt(hall) -> void:
	for i in 850:
		if hall._day_report.visible: break
		await frames(1)
	if not hall._day_report.visible: await fail("receipt")
	await frames(95)
	hall._close_day_report()
	await frames(20)
	await talk()

func first_deals() -> void:
	if FirstDay.stage()=="auction":
		# Follow the real guided switchbacks. Walking without up now stays on the street.
		for stair: Vector3i in [home.STREET.STAIRS[0],home.STREET.STAIRS[1]]:
			var top_y := (home.GROUND_Y-stair.y*home.STREET.STOREY)*16
			if p.position.y<=top_y+5: continue
			await walk((stair.x+stair.z*9)*16)
			key(KEY_W,true)
			await walk((stair.x-stair.z)*16)
			key(KEY_W,false)
			if absf(p.position.y-top_y)>5: await fail("auction stair "+str(stair.y))
		await street(24,"auction")
		var hall = home.auction_modal
		await press(hall._main)
		for i in 900:
			if hall.phase==AuctionModal.Phase.DECIDE: break
			await frames(1)
		trace("offer "+str(hall.offer))
		await press(hall._shill25)
		for i in 720:
			if hall.offer==775 and hall.phase==AuctionModal.Phase.DECIDE: break
			await frames(1)
		await press(hall._main)
		await receipt(hall)
	if FirstDay.stage()=="visitor":
		key(KEY_S,true)
		for i in 3:
			if p.position.y>525: break
			await tap(KEY_SPACE)
			await frames(32)
		await street(18,"gatehouse")
		key(KEY_S,false)
		var shop = home.gatehouse_modal
		await frames(170)
		shop._toggle_observation()
		shop._card.examine(shop._card._site(0))
		await frames(65)
		shop._toggle_observation()
		await press(shop._main)
		await receipt(shop)
	if FirstDay.stage()!="done": await fail("first deals")
	note("tutorial")

func _run() -> void:
	if not folder.is_absolute_path() or not DirAccess.dir_exists_absolute(folder):
		await fail("supply LAF_LIVE_DIR")
	reparent(get_tree().root)
	SaveSystem.save_path=folder.path_join("campaign.json")
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await get_tree().scene_changed
	var menu = get_tree().current_scene
	trace("menu "+menu._first.text)
	menu._first.pressed.emit()
	await arrive()
	if FirstDay.stage()=="briefing": await rescue()
	if FirstDay.stage()!="done": await first_deals()
	if OS.get_environment("LAF_LIVE_REVIEW")=="1":
		await review()
	else:
		await campaign()
	await frames(12)
	await AudioManager.quit_game()

# Reopen either character on a real save in all four languages, without
# advancing, claiming or manufacturing a chapter for layout coverage.
func review() -> void:
	var clipped := 0
	for lang in ["zh","zh_tw","en","ja"]:
		Loc.set_language(lang,false)
		for who in review_people():
			await book(who)
			await frames(6)
			var page: Control = home.lord_book.page
			for label: Label in page.find_children("*","Label",true,false):
				if not label.is_visible_in_tree() or label.text.is_empty(): continue
				var cut := label.get_visible_line_count()<label.get_line_count()
				if label.autowrap_mode==TextServer.AUTOWRAP_OFF and label.tooltip_text.is_empty():
					var size := label.get_theme_font_size("font_size")
					var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
					cut = cut or width>label.size.x+1
				if cut:
					trace("overflow %s %s %s %s"%[lang,who,label.size,label.text])
					clipped+=1
			for button:Button in page.find_children("*","Button",true,false):
				if button.text.is_empty() or not button.is_visible_in_tree(): continue
				var font:=button.get_theme_font("font")
				var width:=font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x
				if width>button.size.x-4:
					trace("button fit %s %s %d %d %s"%[lang,who,button.size.x,width,button.text])
					clipped+=1
			await capture(who+"_"+lang)
			await tap(KEY_J)
	if clipped>0: await fail("%d ledger labels clipped"%clipped)
	trace("verified %d pages"%(4*review_people().size()))

func review_people() -> Array:
	return ["vivian","smith"]

func campaign() -> void:
	note("start")
	for loop in 24:
		if J.done("smith") and J.done("vivian"):
			if J.renown()<18 or GameState.get_merchant_level("smith")!=6 or J.ending("vivian")=="" or not GameState.girls_state.vivian.reward_claimed:
				await fail("end state")
			await book("smith")
			await capture("complete_smith")
			await book("vivian")
			await capture("complete_vivian")
			await tap(KEY_J)
			note("complete")
			return
		for k in ["vivian","smith"]:
			while J.ready(k): await collect(k)
		if home.lord_book.visible: await tap(KEY_J)
		if J.steps("smith") in [3,9] and GameState.count_all_owned("ore_iron")>0:
			await forge()
		if GameState.day>=3 and not J.done("vivian") and not GameState.girls_state.vivian.dated_today:
			await visit()
			while J.ready("vivian"): await collect("vivian")
			if home.lord_book.visible: await tap(KEY_J)
		if J.done("smith") and J.done("vivian"): continue
		if J.steps("smith")==4:
			await crypt()
			continue
		var who: String="smith" if J.steps("smith") in [1,5,8] or J.locked("vivian")!="" or J.done("vivian") else "vivian"
		if not J.done(who): await pin(who)
		else:
			await book("vivian")
			await capture("locked"+str(GameState.day))
			await tap(KEY_J)
		await shallow()
	await fail("campaign too long")

func book(k: String) -> void:
	var b=home.lord_book
	if not b.visible: await tap(KEY_J)
	if not b.visible: await fail("no journal")
	if b.key!=k:
		var tab:=1 if k in J.FRIENDS else (0 if k in J.LINES else 3)
		if b.tab!=tab: await press(b.page.get_node("Tab"+str(tab)))
		if b.key!=k: await press(b.page.get_node("Open_"+k))
	trace("%s %s %s %s" % [k,J.goal(k),J.count_text(k),J.locked(k)])

func pin(k: String) -> void:
	await book(k)
	await capture(k+str(J.steps(k)+1))
	if J.tracking()!=k:
		await press(home.lord_book.page.get_node("Track"))
	if J.tracking()!=k: await fail("tracking")
	await tap(KEY_J)
	note("pin_"+k)

func enter(route: String) -> void:
	await street(home.STREET.SHAFT_X,"raid_elevator")
	var modal=home.departure_modal
	await press(modal._buttons[route])
	await press(modal._launch)
	if is_instance_valid(home): await talk()
	for i in 200:
		if get_tree().current_scene is AbyssRaidScene: break
		await frames(1)
	if not get_tree().current_scene is AbyssRaidScene: await fail("shaft")
	raid=get_tree().current_scene
	p=raid.player
	await frames(15)
	trace("raid %d %s spawn %s trail %s equip %s HP%d power%d" % [raid.raid_seed,route,p.position/16,raid.hud.journal_site/16,GameState.equipped_weapon,GameState.hp,GameState.get_pickaxe_power()])
	await capture("mine"+str(GameState.day))

func rope(y: float) -> void:
	var dx := 80.5*16-p.position.x
	if absf(dx)>6: await walk(80.5*16)
	for i in 480:
		var dy := y*16-p.position.y
		if absf(dy)<3: break
		key(KEY_W,dy<0)
		key(KEY_S,dy>0)
		# Hold the drop chord across a render frame at 30 FPS. A one-tick
		# tap can be queued and released in the same input flush.
		if i%10==0: key(KEY_SPACE,dy>0 and p.is_on_floor())
		elif i%10==3: key(KEY_SPACE,false)
		await frames(1)
	key(KEY_S,false)
	key(KEY_W,false)
	key(KEY_SPACE,false)
	trace("rope "+str(p.position/16))
	if absf(p.position.y-y*16)>7: await fail("rope "+str(y))

func mine_ore(mineral: int, count: int) -> void:
	var t=raid.tile_world
	var id := "ore_copper" if mineral==TileWorld.T_ORE_COPPER else "ore_iron"
	if GameState.count_all_owned(id)>=count: return
	p.set_hotbar_slot(1)
	for turn in 12:
		var origin := p.position - Vector2(0,17)
		var near := t.world_to_tile(origin) as Vector2i
		var best := 62.0
		var aim := Vector2.INF
		for y in range(near.y-4,near.y+5):
			for x in range(near.x-4,near.x+5):
				if t.get_tile(x,y)!=mineral: continue
				var at: Vector2 = t.tile_to_world_center(x,y)
				var d := at.distance_to(origin)
				if d<best and y<int(p.position.y/16):
					best=d
					aim=at
		if not aim.is_finite(): break
		for i in 180:
			if threat(130):
				await fight()
				p.set_hotbar_slot(1)
			if t.get_tile(int(aim.x/16),int(aim.y/16))!=mineral: break
			p.perform_primary_action(aim)
			await frames(1)
		await frames(28)
		if GameState.count_all_owned(id)>=count: break
	trace("%s owned %d at %s" % [id,GameState.count_all_owned(id),p.position/16])
	p.set_hotbar_slot(0)

func search() -> void:
	var stop:=p.position
	await fight()
	if absf(p.position.x-stop.x)>10: await walk(stop.x)
	await tap(KEY_E)
	var m=raid.loot_modal
	if not m.visible: await fail("missing chest")
	var site: Dictionary=raid._open_chest
	trace("search %s %s" % [site.title,site.pos/16])
	for it in site.container.items.duplicate():
		for i in 450:
			if i%6==5 and threat(125):
				m.close_modal()
				await frames(4)
				await fight()
				return
			if it.searched: break
			await frames(1)
		if not it.searched: await fail("search interrupted")
		if m.treasure_card.visible: await frames(93)
		trace(" identified %s %d" % [it.def_id,it.count])
		m._collect_item(it)
		await frames(7)
		if not m.visible: break
	if m.visible: m.close_modal()
	await frames(22)

func gallery(y: int) -> void:
	var x := 72 if y==29 else 88
	await rope(y-.3)
	await rope(y-1.7)
	await walk(x*16)
	await fight()
	if absf(p.position.x-x*16)>10: await walk(x*16)
	await search()
	if absf(p.position.x-x*16)>10: await walk(x*16)
	if J.steps("vivian")<6: await mine_ore(TileWorld.T_ORE_COPPER,2 if J.steps("smith")>=3 else 5)
	if J.steps("smith")<10: await mine_ore(TileWorld.T_ORE_IRON,2 if J.steps("smith")>=7 else 5)
	var lead := raid.hud.journal_site
	if lead.is_finite() and absf(lead.y-y*16)<10 and not GameState.raid_run_buffs.get("surveyed",{}).has(str(J.trail())):
		await walk(lead.x)
		await capture("site"+str(GameState.day))
		await search()
	await walk(80.5*16)

func leave() -> void:
	if raid._nearby_interaction(p.position-Vector2(0,14)).kind!="exit" and GameState.raid_route=="shallow":
		await walk(81.4*16)
	trace("exit at %s, HP %d, field %s"%[p.position/16,GameState.hp,J.field_note()])
	key(KEY_E,true)
	await frames(4)
	var venting := not raid._vent_hold_id.is_empty()
	if venting: await frames(40)
	key(KEY_E,false)
	if venting:
		# Holding E only unloads the pack. Use E again to start departure.
		await frames(5)
		if raid._has_pack(): await fail("backpack still on")
		trace("pack left at vent")
		await tap(KEY_E)
	if not raid.extractions.any(func(e):return e.active):
		await fail("exit interaction "+str(raid._nearby_interaction(p.position-Vector2(0,14)).kind))
	var stand := p.position
	for i in 1280:
		if not is_instance_valid(raid): break
		if not raid.raid_finished:
			var dx := stand.x-p.position.x
			steer(dx if absf(dx)>8 else 0.0)
			if i%4==0:
				var target = threat(200.0)
				if target!=null and not p.controls_locked:
					if p.active_slot!=0: p.set_hotbar_slot(0)
					p.perform_primary_action(target.melee_target(p.position-Vector2(0,16),13))
			if i%60==0 and not raid.extractions.any(func(e):return e.active) and raid._nearby_interaction(p.position-Vector2(0,14)).kind=="exit":
				await tap(KEY_E)
		await frames(1)
	steer(0)
	if is_instance_valid(raid): await fail("exit timer")
	while get_tree().current_scene==null: await frames(1)
	home=get_tree().current_scene
	p=home.player
	await frames(10)
	var report := GameState.last_raid_report
	trace("extracted %s depth %s value %s %s"%[report.get("extracted"),report.get("max_depth_m"),report.get("finds_value"), report.get("route")])
	await frames(92)
	await capture("report"+str(GameState.day))
	var report_ui=home.report_modal
	if not report_ui._sell.disabled and sell_return():
		await press(report_ui._sell)
		await press(report_ui.get_node("SaleConfirmation")._sell)
	elif report_ui._store!=null and not report_ui._store.disabled: await press(report_ui._store)
	var link=home.report_modal.find_child("LordJournal",true,false)
	if link!=null and link.is_visible_in_tree(): await press(link)
	else: home.report_modal.close_modal()
	await frames(10)
	await talk()
	note("return_"+str(GameState.day))

func sell_return() -> bool:
	return GameState.day>=6 and (J.steps("smith")>=10 or GameState.count_all_owned("ore_iron")-GameState.count_carried_item("ore_iron") >= (2 if J.steps("smith")>=7 else 4))

func collect(k: String) -> void:
	if not J.ready(k): return
	await book(k)
	var b=home.lord_book
	var rep := J.renown()
	var affection := GameState.get_affection(k) if k in J.FRIENDS else 0
	var trade := int(GameState.merchant_spent.get(k,0))
	var balance := GameState.gold
	var op := str(J.record(k)[0])
	var goods := op.get_slice(":",1) if op.begins_with("hand:") else ""
	var used := int(J.record(k)[1])
	var old := GameState.count_all_owned(goods) if goods!="" else 0
	var chapter=J.steps(k)+1
	var id=k+str(chapter)
	await capture("ready_"+id)
	note("before_"+id)
	if J.branching(k):
		await press(b.page.get_node("Exhibit" if k in ["steward","celine","luna"] else "Keep"))
		await capture("keep")
	else: await press(b.page.get_node("Claim"))
	if b.page.has_node("Confirm"): await press(b.page.get_node("Confirm"))
	if J.steps(k)!=chapter: await fail("claim "+id)
	await frames(20)
	await capture("after_"+id)
	note("after_"+id)
	if rep+1!=J.renown() or balance!=GameState.gold: await fail("renown or cash "+id)
	if k in J.FRIENDS and affection+J.BOND_REWARD!=GameState.get_affection(k): await fail("affection "+id)
	if k in GameState.Contracts.JOBS and trade+J.TRADE_REWARD!=int(GameState.merchant_spent[k]): await fail("trade "+id)
	if goods!="" and old-used!=GameState.count_all_owned(goods): await fail("delivery "+id)
	if id==stop_at:
		await frames(42)
		await AudioManager.quit_game()
		await get_tree().process_frame

func shallow() -> void:
	await enter("shallow")
	trace("inventory Fe%d Cu%d HP%d ammo%d"%[GameState.count_all_owned("ore_iron"),GameState.count_all_owned("ore_copper"),GameState.hp,GameState.count_carried_item("ammo_lead")])
	var target := raid.hud.journal_site
	# Keep looking for gifts during the last two returns, even if all
	# Balin's materials are already banked.
	if J.steps("smith")<=7 or not J.done("vivian") or (target.is_finite() and target.y<=30*16):
		await gallery(29)
	if not J.done("smith") or J.steps("vivian")<6 or (target.is_finite() and target.y>30*16):
		await gallery(35)
	await rope(40.6)
	await walk(79.3*16)
	await frames(24)
	await leave()
	for k in ["vivian","smith"]:
		while J.ready(k): await collect(k)
	if home.lord_book.visible: await tap(KEY_J)


const Layout = preload("res://scripts/world/manor_layout.gd")
const Stage = preload("res://scripts/world/manor_stage.gd")

func room_goal(vec: Vector2) -> void:
	var dir := Stage.project(vec)-Stage.ORIGIN
	var a := dir.normalized()
	key(KEY_A,a.x<-.38)
	key(KEY_D,a.x>.38)
	key(KEY_W,a.y<-.38)
	key(KEY_S,a.y>.38)

func visit() -> void:
	await street(101,"manor")
	var m=home.manor
	# Use the same walkable furniture footprints as the isometric movement code.
	for iteration in 180:
		var s=m.stage
		if s.room==1 and Stage.project(s.actor).distance_to(s.guest_feet())<40: break
		var goal:=Vector2(5,0) if s.room==0 else Stage.ground(s.guest_feet())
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
		if s.room==0 and s.actor.y<.6: dest=Vector2(5,-1)
		for i in 5:
			if m.stage!=s or s.actor.distance_to(dest)<.1: break
			room_goal(dest-s.actor)
			await frames(1)
	room_goal(Vector2.ZERO)
	trace("manor %d at %s guest %s" % [m.stage.room,m.stage.actor,m.stage.guest])
	await tap(KEY_E)
	var v=home.romance_modal
	if not v.visible: await fail("conversation")
	if film: await frames(54)
	await press(v._actions_box.get_child(0))
	if J.steps("vivian")==7:
		trace("final talk at %d, mark %s"%[GameState.get_affection("vivian"),J.count_text("vivian")])
	await capture("chat"+str(GameState.day))
	if J.ready("vivian") and J.branching("vivian"):
		note("conversation")
		await press(v._letter)
		if not home.lord_book.visible or home.lord_book.key!="vivian": await fail("letter shortcut")
		await collect("vivian")
		await tap(KEY_J)
		m.close()
		await frames(8)
		return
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
	var date=v._pacts_box.get_child(1)
	if not date.disabled: await press(date)
	trace("visit %d pts"%GameState.get_affection("vivian"))
	if J.steps("vivian")==7 and J.locked("vivian")=="" and not J.ready("vivian"):
		await press(v._tabs[0])
		await press(v._actions_box.get_child(0))
		trace("repeat chat %d pts, mark %s"%[GameState.get_affection("vivian"),J.count_text("vivian")])
	await capture("date"+str(GameState.day))
	v.close_modal()
	await frames(5)
	m.close()
	await frames(8)

func threat(r: float):
	var result
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not enemy is CaveEnemy or enemy.hp<=0 or enemy.is_boss(): continue
		var d: float=p.position.distance_to(enemy.position)
		if d<r and p.can_reach_enemy(enemy):
			r=d
			result=enemy
	return result

func fight(radius:=235.0) -> void:
	var kills: int=raid.kills_count
	var stand := p.position
	var calm:=0
	for i in 740:
		if not is_instance_valid(p): await fail("fell in combat")
		var dx := stand.x-p.position.x
		steer(dx if absf(dx)>6 else 0.0)
		var e=threat(radius)
		if not e:
			calm+=1
			if calm>5: break
		else:
			calm=0
			if p.active_slot!=0: p.set_hotbar_slot(0)
			if GameState.hp<GameState.get_max_hp()-55 and p.med_timer<=0.0 and p._action_cd<=0 and p.reload_timer<=0 and GameState.count_carried_item("pot_heal")>0:
				p.set_hotbar_slot(5)
				p.perform_primary_action(p.position)
				await frames(3)
				p.set_hotbar_slot(0)
				continue
			if GameState.hp<GameState.get_max_hp()-45 and p.med_timer<=0.0 and i%90==0:
				await tap(KEY_H)
				continue
			if GameState.active_weapon_data().get("wtype","")=="ranged":
				if GameState.loaded_rounds()==0 and GameState.count_carried_item("ammo_lead")==0:
					await tap(KEY_X)
				else: p.perform_primary_action(e.melee_target(p.position-Vector2(0,16),13))
			elif p.position.distance_to(e.position)<60: p.perform_primary_action(e.position-Vector2(0,12))
			elif p.position.distance_to(e.position)>105: break
		await frames(1)
	steer(0)
	if raid.kills_count!=kills: trace("combat %d kills hp %d at %s" % [raid.kills_count-kills,GameState.hp,p.position/16])
	if GameState.hp<GameState.get_max_hp()-35 and p.med_timer<=0.0:
		await tap(KEY_H)
		for i in 160:
			if p.med_timer<=0 or threat(85): break
			await frames(1)


func forge(owner := "smith") -> void:
	await pin(owner)
	key(KEY_S,true)
	await street(38,"facility")
	key(KEY_S,false)
	var w=home.workbench_modal
	if w.current_tab in w.ESTATE_PAGES: await press(w._switch_desk)
	if w.current_tab!=0: await press(w._tab_btns[0])
	for turn in 2:
		if J.ready(owner) or GameState.count_all_owned("ore_iron")==0: break
		var target: Button
		for btn in w._forge_footer.find_children("*","Button",true,false):
			if str(btn.get_meta("bench_action","")).ends_with("/false"):
				target=btn
				break
		if target==null or target.disabled: await fail("forge button")
		trace("reforge held "+str(target.get_meta("bench_action")))
		var cash=GameState.gold
		var ore := GameState.count_all_owned("ore_iron")
		var expected := GameState.reforge_cost(GameState.equip_slots.primary,false)
		if J.steps("smith")==9 and J.progress("smith")==1 and expected!=0: await fail("final labour")
		if film: await frames(60)
		target.grab_focus()
		target.button_down.emit()
		await frames(40)
		if is_instance_valid(target): target.button_up.emit()
		trace("reforge %d cu iron %d journal %s"%[cash-GameState.gold,GameState.count_all_owned("ore_iron"),J.count_text("smith")])
		if cash-GameState.gold!=expected or ore!=GameState.count_all_owned("ore_iron")+1: await fail("forge cost")
		if J.steps("smith")==9:
			note("strike_"+str(J.progress("smith")))
			if J.progress("smith")==2 and GameState.reforge_cost(GameState.equip_slots.primary,false)<=0:
				await fail("waiver repeated")
		await capture("forge%d_%d"%[GameState.day,turn])
		await frames(42)
	w.close_modal()
	await frames(6)
	await collect(owner)
	if home.lord_book.visible: await tap(KEY_J)

func crypt() -> void:
	await pin("smith")
	# Solid crypt brick needs the second grade pick. Buy it through Balin's actual shelf.
	if GameState.get_pickaxe_power()<2:
		await walk(34*16)
		for i in 3:
			if p.position.y>=525: break
			key(KEY_S,true)
			await tap(KEY_SPACE)
			await frames(25)
			key(KEY_S,false)
		await street(34,"shop")
		var shop=home.shop_modal
		await press(shop._tabs.get_child(0))
		for f in shop._filters.get_children():
			if f.get_meta("key","")=="ammo_pick": await press(f)
		await press(shop._tiles.pick_iron)
		await capture("smith_store")
		await press(shop._action)
		trace("shop pick power %d balance %d"%[GameState.get_pickaxe_power(),GameState.gold])
		shop.close_modal()
		await frames(8)
	await enter("crypt")
	for e in raid.extractions: trace("gate %s %s" % [e.kind,e.pos/16])

	var west: Dictionary=raid.extractions[1]
	var here:=int(p.position.x/16)
	var prefer_vent := OS.get_environment("LAF_LIVE_VENT")=="1"
	if west.pos.x<80*16 and not prefer_vent:
		await bridge(34,78)
	elif prefer_vent or impassable(30,here,78):
		trace("vent route")
		await bridge(78,78)
		await walk(80*16)
		# Cut a two-cell descent to the vent room. The chamber ceiling
		# varies with the seed. Stop before touching its actual floor.
		var t = raid.tile_world
		for turn in 80:
			if p.position.y>=86.8*16: break
			await fight(135)
			if absf(p.position.x-80*16)>6: await walk(80*16)
			p.set_hotbar_slot(1)
			var row := roundi(p.position.y/16)
			if row>=87: break
			for x in [79,80]:
				if t.is_solid(x,row) or t.is_platform(x,row):
					p.perform_primary_action(t.tile_to_world_center(x,row))
					break
			await frames(16)
		p.set_hotbar_slot(0)
	else:
		await bridge(18,78)
		await walk(16.5*16)
		key(KEY_S,true)
		for i in 220:
			if p.position.y>=92.5*16: break
			await frames(1)
		key(KEY_S,false)
		await walk(24*16)
	await fight(180)
	await leave()
	await collect("smith")
	if home.lord_book.visible: await tap(KEY_J)

func impassable(lo: int,hi: int,y: int) -> bool:
	var t=raid.tile_world
	for x in range(lo,hi):
		for row in [y-1,y-2]:
			if t.is_solid(x,row) and TileWorld.TILE_META[t.get_tile(x,row)].get("power",1)>GameState.get_pickaxe_power():
				return true
	return false

func bridge(to_x: int,y: int) -> void:
	var t=raid.tile_world
	var dir:=signi(to_x-int(p.position.x/16))
	for i in 160:
		await fight(205)
		var here:=int(p.position.x/16)
		if absi(here-to_x)<=1: break
		if absi(here-to_x)>5 and t.get_tile(here+dir*2,y)==TileWorld.T_ROPE:
			await walk((here+dir*4+.5)*16)
			continue
		var roof:=Vector2i.ZERO
		for n in range(1,5):
			var x:=here+dir*n
			for row in [y-1,y-2]:
				if t.is_solid(x,row): roof=Vector2i(x,row)
			if roof!=Vector2i.ZERO: break
			if t.get_tile(x,y)==TileWorld.T_EMPTY:
				p.set_hotbar_slot(3)
				for retry in 18:
					if t.is_platform(x,y): break
					p.perform_primary_action(t.tile_to_world_center(x,y))
					await frames(5)
					if GameState.count_carried_item("item_platform")==0: break
		if roof!=Vector2i.ZERO:
			if TileWorld.TILE_META.get(t.get_tile(roof.x,roof.y),{}).get("power",1)>GameState.get_pickaxe_power():
				await fail("need stronger pick "+str(roof))
			p.set_hotbar_slot(1)
			p.perform_primary_action(t.tile_to_world_center(roof.x,roof.y))
			await frames(14)
			continue
		p.set_hotbar_slot(0)
		await walk((here+dir*2+.5)*16)
		if p.position.y>16*(y+1): await fail("bridge")
	await walk(to_x*16)
	await frames(16)
