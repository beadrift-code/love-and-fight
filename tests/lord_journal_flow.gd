extends "res://tests/expedition_flow.gd"
## Optional LAF_JOURNAL_CHECKPOINTS points to copies of day61, day91 and day121.
## The catalogue checks inject objective events. The field and UI checks use live scenes.
const J := preload("res://scripts/data/lord_journal.gd")
const H := preload("res://scenes/world/homestead.tscn")
const M := preload("res://scenes/world/abyss_raid.tscn")
var _file := "user://journal_%d.json" % OS.get_process_id()


func _run() -> void:
	SaveSystem.save_path=_file
	AudioManager.muted=true
	var language := OS.get_environment("LAF_DETAIL_LANG")
	if language in Loc.SUPPORTED_LANGS: Loc.set_language(language,false)
	_legacy()
	_security()
	_all_chapters()
	_all_orders()
	_windows()
	await _interface()
	await _raid()
	if OS.get_environment("LAF_JOURNAL_SURVEYS")=="1": await _survey_sites()
	SaveSystem.delete_save()
	print("LORD JOURNAL | %d checks | %d failures" % [_checks,_failures])
	get_tree().quit(1 if _failures else 0)


func _fresh() -> void:
	GameState.reset_new_game()
	GameState.prologue_seen=true
	GameState.dismiss_guide()
	GameState.day=2
	_check(J.enabled(),"No extra prologue in legacy saves")


func _legacy() -> void:
	var root := OS.get_environment("LAF_JOURNAL_CHECKPOINTS")
	if root=="": return
	var total := 0
	for day in [61,91,121]:
		var dir := root.path_join("day"+str(day))
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".json"): continue
			var state := SaveSystem._read_state(dir.path_join(f))
			_check(not state.is_empty() and int(state.day)==day,f+" valid on disk")
			if state.is_empty(): continue
			_check(GameState.load_save_dict(state),f+" migrate")
			var amount := EstateBusiness.current_tax_target()
			var inventory := _stock()
			_check(GameState.gold==state.gold and GameState.day==day and J.steps("smith")==0,f+" wallet and day")
			for merchant: String in GameState.Contracts.JOBS:
				var old: int=state.merchant_spent.get(merchant,0)
				_check(GameState.get_merchant_level(merchant)==(3 if old>=1800 else (2 if old>=600 else 1)),f+" rank")
			_check(J.pin("smith")=="" and SaveSystem.load_game(),f+" persist tracking")
			_check(J.tracking()=="smith" and GameState.gold==state.gold and GameState.day==day and EstateBusiness.current_tax_target()==amount and inventory==_stock(),f+" stock, cash, day, tax")
			total+=1
	print("JOURNAL MIGRATION | ",total)
	_check(total>0,"Expected checkpoints")


func _stock() -> Dictionary:
	var counts := {}
	for grid in GameState.owned_grids(true,false):
		for it in grid.items: counts[it.uid]=[it.def_id,it.count,it.durability]
	return counts


func _security() -> void:
	_fresh()
	GameState.day=1
	_check(not J.enabled() and J.pin("smith")!="","No interference on day one")
	GameState.day=2
	var old := GameState.to_save_dict()
	old.erase("journal")
	_check(GameState.load_save_dict(old) and GameState.journal==J.blank(),"Old game migration")
	for wrong in [{"steps":{"smith":11}},{"choices":{"vivian":"home"}},{"sites":{"99":true}},{"marks":{"bad":1}},{"sealed":true},{"pinned":"smith9"},{"event":3},{"marks":{"survey":31}}]:
		var bad := GameState.to_save_dict()
		bad.journal.merge(wrong,true)
		_check(not SaveSystem.Schema.valid(bad),"Reject corrupt entry "+str(wrong))
	GameState.merchant_spent.smith=999999
	_check(GameState.get_merchant_level("smith")==3,"Cannot buy a story rank")
	GameState.journal.steps.smith=2
	_check(GameState.backpack.add_item_auto("ore_copper",3,false,true)==0,"Get delivery")
	_check(J.ready("smith") and J.pin("smith")=="" and J.wanted()=="ore_copper","Tracked delivery")
	var trace := J.token("smith")
	var cash := GameState.gold
	SaveSystem.save_path=_file+"/blocked.json"
	_check(J.collect("smith",trace)!="","Flush failure is not success")
	SaveSystem.save_path=_file
	_check(J.ready("smith") and J.tracking()=="smith" and GameState.gold==cash,"Restore all materials on rollback")
	_check(J.collect("smith",trace)=="" and J.stock("ore_copper",3)==0,"Consume once")
	_check(SaveSystem.load_game() and J.steps("smith")==3 and J.collect("smith",trace)!="","Cannot replay chapter")
	GameState.journal.steps.smith=2
	GameState.stash.add_item_auto("ore_copper",3,true)
	_check(not J.ready("smith"),"Do not spend protected stacks")
	_check(J.pin("smith")=="" and GameState.Journey.follow("vivian")=="" and J.tracking()=="","One tracked task")
	_check(J.pin("survey")=="" and GameState.Journey.target()=="","Following a lead clears the old wish")


func _all_chapters() -> void:
	_fresh()
	var cash := GameState.gold
	var cost := GameState.reforge_cost(GameState.equip_slots.primary,false)
	var fee := EstateBusiness.fee(1000,4)
	var appraisal := EstateBusiness.appraisal_fee(220,2)
	GameState.lair_rooms[1].resident_id="vivian"
	GameState.lair_rooms[1].unlocked=true
	var comfort: int=GameState.evaluate_room(1).comfort
	for k: String in J.ENDINGS:
		_check(not ItemDB.get_item(J.ENDINGS[k][0]).is_empty(),"Existing art for "+k)
	var n := 0
	for key: String in J.LINES:
		if key=="events": continue
		if key in J.FRIENDS:
			GameState.girls_state[key].status="visiting"
			GameState.girls_state[key].affection=600
		for i in J.LINES[key].size():
			var row := J.record(key)
			if row.is_empty():
				_check(false,"Missing "+key+str(i))
				break
			var op: String=row[0]
			var amount: int=row[1]
			var desc := key+"/"+str(i)+" "+op
			_check(not J.goal(key).is_empty() and amount>0,desc+" goal")
			if op.begins_with("hand:"):
				GameState.stash.add_item_auto(op.get_slice(":",1),amount)
			elif op=="chat":
				GameState.talk_to_girl(key)
			elif op=="wish" or op.begins_with("site:"):
				var site := J.target_site(op,key)
				_check(site>=0 and site<J.SITE.PROFILES.size(),desc+" site")
				J.opened(site)
				J.returned({"extracted":true,"max_depth_m":4,"finds":[]})
			elif op.begins_with("boss:"):
				var kind := op.get_slice(":",1)
				GameState.raid_run_buffs.journal_bosses={kind:true}
				J.returned({"extracted":true,"max_depth_m":100,"finds":[]})
			elif op in ["reforge","kill_mobs","kill:bat","kill:slime","mine_ores","open_containers"]:
				GameState.record_quest_progress(op,amount)
			else: J.earn(op,amount)
			GameState.raid_run_buffs.clear()
			var trace := J.token(key)
			if J.branching(key): _check(J.collect(key,trace)!="",desc+" choice required")
			_check(J.ready(key) and J.collect(key,trace,"square")=="" and J.steps(key)==i+1,desc+" settle")
			_check(J.steps(key)==i+1 and J.collect(key,trace)!="",desc+" only once")
			n+=1
		_check(J.done(key),key+" complete")
	for key: String in J.TRADERS:
		_check(GameState.get_merchant_level(key)==6 and J.perk(key)==3,key+" rank 6")
	_check(GameState.evaluate_room(1).comfort==comfort+6,"Room benefit at furniture rank 6")
	_check(GameState.gold==cash and J.town()==4 and n==126,"No free cash from permanent arcs")
	_check(GameState.reforge_cost(GameState.equip_slots.primary,false)==cost-12,"Smith discount")
	_check(EstateBusiness.appraisal_fee(220,2)==appraisal and appraisal==100 and EstateBusiness.appraisal_fee(220,1)==20,"Alchemy keeps fixed fees")
	var quote := {"expert":2,"appraised":1000,"opinion_seed":23}
	var original := EstateBusiness.appraisal_range(quote)
	quote.appraisal_precision=J.perk("alchemy")
	var precise := EstateBusiness.appraisal_range(quote)
	_check(precise.x>original.x and precise.y<original.y and precise.x<=1000 and precise.y>=1000,"Alchemy narrows the quoted range")
	_check(EstateBusiness.fee(1000,4)==fee-30 and EstateBusiness.evidence_rate({"found":[1]})==9,"Auction and evidence")
	_check(EstateBusiness.evidence_rate({})==0,"Need real evidence")
	for site in J.SITES:
		_check(J.index("survey")==site,"Survey order")
		J.opened(site)
		J.returned({"extracted":true,"max_depth_m":80,"finds":[]})
		_check(J.collect("survey",J.token("survey"))=="","Survey "+str(site))
		GameState.raid_run_buffs.clear()
	_check(SaveSystem.load_game() and J.done("survey") and GameState.journal.choices.size()==6,"Permanent exhibits restored")
	print("JOURNAL CHAPTERS | ",n," arcs + ",J.SITES.size()," surveys")


func _all_orders() -> void:
	_fresh()
	for id: String in J.BADGES.values(): _check(not ItemDB.get_item(id).is_empty(),"Valid badge "+id)
	var n := 0
	for k: String in GameState.Contracts.MORE:
		var job: Dictionary=GameState.contracts[k]
		var length: int=GameState.Contracts.MORE[k].size()+2
		var names := {}
		for i in length:
			job=GameState.contracts[k]
			names[job.title]=true
			_check(job.cycle==i and (job.item=="" or not ItemDB.get_item(job.item).is_empty()),"Valid job "+job.title+" "+job.item)
			job.claimed=true
			job.claimed_day=1
			GameState.Contracts.renew(GameState.contracts,2)
			n+=1
		_check(names.size()==length,"Different jobs at "+k)
	_check(n==50,"50 rotating jobs")
	_fresh()
	GameState.record_quest_progress("kill_mobs",5)
	var token := J.token("smith0")
	_check(J.ready("smith0") and J.collect("smith0",token)=="" and J.collect("smith0",token)!="","Original contract settlement")
	var q := GameState.active_quests[0]
	GameState.record_quest_progress(q.qtype,q.target)
	token=J.token("bounty0")
	_check(J.ready("bounty0") and J.collect("bounty0",token)=="" and J.collect("bounty0",token)!="","Existing bounty settlement")


func _windows() -> void:
	_fresh()
	J.earn("curio",2)
	GameState.day=5
	J.new_day()
	_check(J.ready("events") and J.index("events")==0,"Earned event survives day boundary")
	_check(J.collect("events",J.token("events"))=="" and J.index("events")==1 and J.locked("events")=="","Move to current event after late claim")
	J.earn("inspect",1)
	GameState.day=8
	J.new_day()
	_check(J.progress("events")==0 and J.index("events")==2,"Incomplete event expires")
	_fresh()
	for i in J.LINES.events.size():
		GameState.day=2+i*3
		J.new_day()
		var row := J.record("events")
		if str(row[0]).begins_with("hand:"): GameState.stash.add_item_auto(str(row[0]).get_slice(":",1),row[1])
		else: J.earn(row[0],row[1])
		var stamp := J.token("events")
		_check(J.collect("events",stamp)=="" and J.collect("events",stamp)!="","Single festival "+str(i))
	_check(GameState.journal.festivals==30 and GameState.journal.stamps.size()==30 and J.renown()==10,"Bound recurring renown")


func _interface() -> void:
	_fresh()
	var home := H.instantiate() as HomesteadScene
	add_child(home)
	await get_tree().process_frame
	_tap_key(KEY_J)
	var book := home.lord_book
	_check(book.visible and home.player.controls_locked,"Open via J")
	book._select("smith")
	await _capture("01-smith.png")
	book.page.get_node("Track").pressed.emit()
	_check(J.tracking()=="smith","UI pin")
	J.earn("ore",3)
	book._select("smith")
	book.page.get_node("Claim").pressed.emit()
	_check(J.steps("smith")==1,"UI collect")
	await _capture("02-seal.png",14)
	book.page.get_node("Previous").pressed.emit()
	_check(book._history==0 and not book.page.has_node("Claim"),"Read but do not collect a past entry")
	book.page.get_node("Next").pressed.emit()
	_check(book._history==-1 and book.page.has_node("Claim"),"Return to newest entry")
	for set_of_keys in book.PAGES:
		for key in set_of_keys:
			book._select(key)
			_check(book.key==key and not book.page.get_node("Open_"+key).text,"Rows selectable "+key)
	book._select("vivian")
	await _capture("03-vivian.png")
	GameState.stash.add_item_auto(J.owner_item("vivian"),1)
	book._select("vivian")
	book.page.get_node("Offer").pressed.emit()
	_check(not GameState.Journey.gifted("vivian"),"Must explicitly offer keepsake")
	_check(book.page.get_node("CancelChoice").has_focus(),"Repeating accept cannot gift an item")
	book.page.get_node("ConfirmGift").pressed.emit()
	_check(J.ready("vivian") and GameState.Journey.gifted("vivian"),"Gift through shared wish transaction")
	book.page.get_node("Claim").pressed.emit()
	_check(J.steps("vivian")==1 and GameState.Journey.available("vivian")==null,"First chapter via wish")
	GameState.girls_state.vivian.affection=550
	GameState.journal.steps.vivian=7
	GameState.talk_to_girl("vivian")
	book._select("vivian")
	await _capture("09-choice.png")
	book.page.get_node("Keep").pressed.emit()
	_check(book.page.get_node("CancelChoice").has_focus(),"Branch decision starts on cancel")
	await _capture("09-confirm.png")
	_tap_key(KEY_ESCAPE)
	_check(book.visible and not J.done("vivian"),"Cancel keepsake placement")
	book.page.get_node("Keep").pressed.emit()
	book.page.get_node("Confirm").pressed.emit()
	_check(J.done("vivian") and GameState.journal.choices.vivian=="home" and J.ending("vivian")!="","Private ending")
	await _capture("10-ending.png",14)
	book._select("events")
	await _capture("11-events.png")
	book._select("survey")
	await _capture("04-survey.png")
	book._select("smith0")
	await _capture("05-jobs.png")
	_tap_key(KEY_ESCAPE)
	_check(not book.visible and not home.player.controls_locked,"Release controls")
	home.shop_modal.open_shop("smith")
	home.shop_modal._set_section("contracts")
	await _capture("12-shop.png")
	var shortcut := home.shop_modal._board.find_child("LordJournal",true,false) as Button
	_check(shortcut!=null,"Shop shortcut")
	if shortcut: shortcut.pressed.emit()
	_check(book.visible and book.key=="smith" and not home.shop_modal.visible,"Shop to story")
	book.close_modal()
	home.workbench_modal.open_tab(1)
	home.workbench_modal._list_box.find_child("LordJournal",true,false).pressed.emit()
	_check(book.visible and book.key=="bounty0","Workshop shortcut")
	book.close_modal()
	home.romance_modal.open_for_girl("vivian")
	home.romance_modal._letter.pressed.emit()
	_check(book.visible and book.key=="vivian","Resident to story")
	book.close_modal()
	await _capture("06-town.png",18)
	for k: String in J.FRIENDS:
		GameState.journal.steps[k]=8
		GameState.journal.choices[k]="square"
	for k: String in J.TRADERS: GameState.journal.steps[k]=10
	await _capture("07-town.png",15)
	home.queue_free()
	await get_tree().process_frame


func _raid() -> void:
	_fresh()
	J.pin("survey")
	GameState.prepare_night_raid(460541)
	var raid := M.instantiate() as AbyssRaidScene
	add_child(raid)
	for i in 5: await get_tree().physics_frame
	var candidates := raid.chests.filter(func(c):return int(c.get("profile",-1))==0 and not c.get("locked",false))
	_check(not candidates.is_empty() and raid.hud._trail_panel.visible,"Target physically generated and tracked")
	_check(raid.hud.journal_site.is_finite() and raid.hud._trail_direction!=Vector2.ZERO,"Compass gives the nearest open lead")
	await _capture("08-field.png",16)
	raid._on_player_damage_received(1,"test")
	raid._sync_locks()
	_check(not raid.hud._trail_panel.visible and not raid.hud._help_panel.visible and raid.hud._time_lbl.is_visible_in_tree(),"Danger keeps clock, clears secondary prompts")
	raid._danger_quiet=0
	raid._sync_locks()
	_check(raid.hud._trail_panel.visible and raid.hud._help_panel.visible,"Restore task and controls after danger")
	if not candidates.is_empty():
		var target: Dictionary=candidates[0]
		var tile := raid.tile_world.world_to_tile(target.pos)
		raid.map_overlay.reveal_around(tile,[],[target])
		var icons := raid.map_overlay._full.pins
		_check(icons.any(func(pin):return pin.get("tint",Color.WHITE)==Color("#72dfc0")),"Discovered survey tint")
		raid._open_container(target)
		_check(not J.ready("survey") and J.field_note()[1]==1,"Keep survey provisional underground")
		raid.loot_modal.close_modal()
	raid.queue_free()
	await get_tree().process_frame
	GameState.fail_raid_death("test",0,0,31)
	_check(not J.ready("survey") and J.tracking()=="survey" and J.field_note()[1]==0,"No survey credit for a lost run")
	GameState.prepare_night_raid(460542)
	J.opened(0)
	GameState.backpack.add_item_auto("ore_copper",3,false,true,true)
	var report := GameState.complete_raid_extraction("test",0,3,65)
	_check(not report.is_empty() and SaveSystem.load_game() and J.ready("survey") and J.ready("smith"),"Real extracted ore and survey survive reload")
	var home := H.instantiate() as HomesteadScene
	add_child(home)
	await get_tree().process_frame
	var link := home.report_modal.find_child("LordJournal",true,false) as Button
	_check(link!=null,"Return shortcut")
	if link: link.pressed.emit()
	_check(home.lord_book.visible and home.lord_book.key=="survey" and GameState.last_raid_report.is_empty(),"Return to tracked chapter")
	home.queue_free()
	await get_tree().process_frame


func _survey_sites() -> void:
	# Skip the walk, but require an ordinary unlocked interaction, live search
	# panel, extraction receipt and load before a site can be struck off.
	_fresh()
	GameState.mark_guide_hint("first_chest_gold")
	var seen := 0
	for site in J.SITES:
		if J.index("survey")!=site: break
		_check(J.pin("survey")=="" and J.trail()==site,"Pin site "+str(site))
		GameState.prepare_night_raid(61537+site*131)
		var raid := M.instantiate() as AbyssRaidScene
		add_child(raid)
		await get_tree().physics_frame
		var pos := raid.hud.journal_site
		var label := "Site "+str(site)
		if not pos.is_finite():
			_check(false,label+" missing")
			raid.queue_free()
			break
		raid.player.position=pos+Vector2(0,14)
		var near := raid._nearby_interaction(pos)
		_check(near.kind=="chest" and near.data.get("profile",-1)==site and not near.data.locked,label+" interaction")
		raid._try_interact_in_raid()
		_check(raid.loot_modal.visible and not J.ready("survey") and J.field_note()[1]==1,label+" provisional")
		if raid.loot_modal.visible: raid.loot_modal.close_modal()
		raid.queue_free()
		await get_tree().process_frame
		var report := GameState.complete_raid_extraction("test",0,0,0)
		_check(report.get("extracted",false) and SaveSystem.load_game() and J.ready("survey"),label+" extracted")
		_check(J.collect("survey",J.token("survey"))=="",label+" claim")
		GameState.last_raid_report={}
		seen+=1
	_check(seen==30 and J.done("survey"),"All physical survey profiles")
	print("JOURNAL SITES | ",seen," generated interactions")
