extends CanvasLayer

const Ledger := preload("res://scripts/ui/style_c.gd")
## The chapter token belongs to the page the player read, never to the current slot.
signal closed
signal accounts_requested

const J := preload("res://scripts/data/lord_journal.gd")
const Ink := preload("res://scripts/ui/journal_ink.gd")
const G := preload("res://scripts/ui/gear_ui.gd")
const Velvet := preload("res://scripts/ui/item_showcase.gd")
const PAGES := [["smith","alchemy","furniture","auction","gatehouse","steward"],J.FRIENDS,["survey","market","events"],
	["smith0","smith1","alchemy0","alchemy1","furniture0","furniture1","bounty0","bounty1","bounty2"]]
const HEADINGS := ["人物","伙伴","纪闻","委托"]
var page: Control
var _inbox := false
var _offset := 0
var tab := 0
var key := ""
var armed := ""
var _message := ""
var _benefit := ""
var _token := ""
var _history := -1
var _gift_uid := -1
var _animation: Tween
var _selected: Button


func _ready() -> void:
	layer=38
	visible=false
	var shade := ColorRect.new()
	shade.color=Ledger.DIM
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open_modal(person := "") -> void:
	if not J.enabled(): return
	_inbox = person=="@ready"
	_offset = 0
	var chosen := J.first_ready() if _inbox else person
	if chosen.is_empty(): chosen=J.tracking()
	if chosen.is_empty(): chosen=J.first_ready()
	if chosen.is_empty(): chosen=key if key!="" else "smith"
	visible=true
	_select(chosen)


func close_modal() -> void:
	if not visible: return
	visible=false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode in [KEY_ESCAPE, KEY_J]) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B):
		if not armed.is_empty() or _history>=0: _select(key)
		else: close_modal()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_browse(PAGES[posmod(tab+(1 if event.button_index==JOY_BUTTON_RIGHT_SHOULDER else -1),4)][0])
		get_viewport().set_input_as_handled()


func _browse(person: String) -> void:
	_inbox = false
	_select(person)


func _select(person: String) -> void:
	for i in PAGES.size():
		if person in PAGES[i]:
			key=person
			tab=i
			break
	if key.is_empty(): key="smith"
	_message=""
	_history=-1
	_gift_uid=-1
	armed=""
	AudioManager.play_sfx("sfx_page",-9)
	_render()


func _text(words: String,x: int,y: int,w: int,h: int,color := G.WHITE, big := true,wrap := false) -> Label:
	var l := InventorySkin.label(page,words,color)
	if big: InventorySkin.menu_caption(l)
	if wrap: l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.clip_text=true
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return l


func _button(title: String,fn: Callable,r: Rect2,lit := false) -> Button:
	var b := G.action(page,title,fn,lit)
	Ledger.key(b,lit)
	b.position=r.position
	b.clip_text=true
	if r.size.y>=24: InventorySkin.menu_caption(b)
	b.size=r.size
	b.tooltip_text=title
	return b


func _render(stamp := false) -> void:
	if _animation: _animation.kill()
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	page=Control.new()
	page.name="Folio"
	add_child(page)
	page.size=Vector2(640,360)
	page.position=((get_viewport().get_visible_rect().size-page.size)*.5).round()
	page.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_token=J.token(key)
	var title := Loc.t("领主手记")
	var owner := J.owner(key)
	var tone := Ink.dye(owner)
	var rank := J.town()
	var fame := J.renown()
	var threshold: int = J.THRESHOLDS[rank+1] if rank<4 else fame
	var track := J.tracking()
	page.draw.connect(func():
		Ink.folio(page,tone)
		page.draw_rect(Rect2(31,57,578,1),G.SEAM)
		page.draw_rect(Rect2(189,65,1,261),G.SEAM)
		Ink.glyph(page,Vector2(49,38),"quill",G.GOLD,2)
		page.draw_rect(Rect2(34,319,144,3),G.INK)
		page.draw_rect(Rect2(34,319,floori(144.0*fame/maxi(1,threshold)),2),G.GOLD)
		for i in 3: page.draw_rect(Rect2(205,244+i,391,1),G.SEAM if i==1 else G.INK))
	var deliveries := J.ready_keys()
	if _inbox and deliveries.is_empty(): _inbox=false
	if _inbox:
		if _offset>=deliveries.size(): _offset=0
		var next := (_offset+9) % deliveries.size() if _offset+9<deliveries.size() else 0
		var flip := _button(Loc.t("可交付 %d")%deliveries.size(),func():
			if deliveries.size()<=9: _browse(key)
			else:
				_offset=next
				_select(deliveries[next]),Rect2(66,26,112,24),true)
		if deliveries.size()>9: flip.text+="  ›"
		flip.name="Deliveries"
	else:
		_text(title,67,26,105,24,G.GOLD)
	for i in PAGES.size():
		var b := _button(HEADINGS[i],_browse.bind(PAGES[i][0]),Rect2(196+i*89,26,84,24),tab==i)
		Ledger.nav(b,not _inbox and tab==i)
		b.name="Tab"+str(i)
		if i!=tab:
			for quest: String in PAGES[i]:
				if J.ready(quest):
					b.draw.connect(func(): b.draw_rect(Rect2(72,5,4,4),G.MINT))
					break
	var close := G.close_button(page,close_modal,"关闭")
	close.position=Vector2(581,26)
	close.size=Vector2(24,24)
	var roster: Array = deliveries.slice(_offset,_offset+9) if _inbox else PAGES[tab]
	for i in roster.size():
		var k: String=roster[i]
		var active := key==k
		var nameplate := Loc.t(J.PATHS[k][0]) if J.PATHS.has(k) else J.goal(k)
		var btn := _button("",_select.bind(k),Rect2(32,65+i*25,147,23),active)
		btn.name="Open_"+k
		btn.accessibility_name=nameplate
		btn.tooltip_text=nameplate
		Ledger.nav(btn,active,true)
		var mark := "seal" if J.ready(k) else Ink.symbol(k)
		var chapters: int = J.LINES[k].size() if k in J.FRIENDS or k in J.TRADERS or k=="steward" else 0
		var filled := J.steps(k) if chapters else 0
		var color := Ink.dye(k)
		btn.draw.connect(func():
			Ink.glyph(btn,Vector2(13,11),mark,Ink.tone(mark))
			if track==k: btn.draw_rect(Rect2(139,5,3,13),G.GOLD)
			if chapters>0:
				for j in chapters:
					var at:=Vector2(132-4*(chapters-j-1),20)
					btn.draw_rect(Rect2(at,Vector2(3,2)),color if j<filled else G.INK))
		# Job details stay on the right page, in the tooltip and in the accessible name.
		var short_name := nameplate.get_slice(" · ",0) if not J.PATHS.has(k) else nameplate
		var cap := _text(short_name,56,65+i*25,111,21 if chapters else 22,G.WHITE if active else G.SOFT,tab!=3,tab==3)
		if tab==3: cap.add_theme_constant_override("line_spacing",0)
		cap.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if active or (_inbox and i==0): _selected=btn
	# Nine-row inbox/commissions use the entire rail.
	if roster.size()<=6 and Ledger.tax_visible():
		var cash := Ledger.reserves(page,144)
		cash.position=Vector2(34,220)
		if not accounts_requested.get_connections().is_empty():
			var book := _button(Loc.t("庄园账本"),func():
				close_modal()
				accounts_requested.emit(),Rect2(32,265,147,23))
			book.name="TaxBook"
			book.icon=InventorySkin.symbol("coin")
			book.add_theme_constant_override("icon_max_width",12)
	var township := _text(Loc.t(J.TOWNS[rank]),34,295,88,20,G.GOLD,false)
	township.mouse_filter=Control.MOUSE_FILTER_PASS
	township.tooltip_text=Loc.t(J.TOWNS[rank])+("  →  "+Loc.t(J.TOWNS[rank+1]) if rank<4 else "")
	township.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var points := "%d/%d" % [fame,threshold] if rank<4 else str(fame)
	_text(points,118,295,60,20,G.SOFT,false).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var art := Control.new()
	page.add_child(art)
	art.position=Vector2(204,65)
	art.size=Vector2(144,171)
	art.draw.connect(func(): Velvet.mount(art,art.size,tone))
	Ledger.settle(art)
	var tex := Ink.portrait(owner,stamp or J.done(key))
	var site := J.index(key) if key=="survey" else -1
	if site>=0: tex=J.SITE.icon(site)
	var portrait := InventorySkin.picture(art,tex,Vector2(128,160) if site<0 else Vector2(88,80))
	portrait.position=((art.size-portrait.custom_minimum_size)*.5).floor()
	if owner in J.FRIENDS:
		portrait.draw.connect(func(): Ink.glyph(portrait,Vector2(12,13),"rose",tone,2 if stamp else 1))
	if key=="events":
		var days:=3-maxi(0,GameState.day-2)%3
		var badge:=_text(Loc.t("余%d天")%days,210,69,65,18,G.GOLD)
		badge.add_theme_stylebox_override("normal",InventorySkin.flat(G.INK,G.SEAM,2,1))
	portrait.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST if owner in J.FRIENDS else Velvet.sampling(tex)
	if site>=0 or key=="events":
		# Six groups of five physical sites, or the old marks from the event calendar.
		var found: Dictionary=GameState.journal.sites if site>=0 else GameState.journal.get("stamps",{})
		page.draw.connect(func():
			for i in 30:
				var bulb := Vector2(368+(i%15)*15,209+(i/15)*11)
				var id: int=J.SITES[i] if site>=0 else i
				page.draw_rect(Rect2(bulb,Vector2(10,5)),tone if found.has(str(id)) else G.SEAM)
				if id==J.index(key): page.draw_rect(Rect2(bulb+Vector2(0,6),Vector2(10,1)),G.GOLD))
	if _history<0 and not J.record(key).is_empty() and J.record(key)[0]=="wish" and not GameState.Journey.gifted(key):
		_wish()
	if key in J.LINES and key!="events" and J.steps(key)>0:
		var at := J.steps(key) if _history<0 else _history
		var prior := _button("‹",_turn.bind(at-1),Rect2(543,66,23,21))
		prior.name="Previous"
		prior.disabled=at==0
		var nxt := _button("›",_turn.bind(at+1),Rect2(572,66,23,21))
		nxt.name="Next"
		nxt.disabled=_history<0
		if _history>=0: _selected=nxt
	_chapter(owner,tone)
	_actions()
	_selected.grab_focus()
	if stamp or (_history<0 and key in J.LINES and J.done(key)):
		var wax := Control.new()
		page.add_child(wax)
		wax.mouse_filter=Control.MOUSE_FILTER_IGNORE
		wax.position=Vector2(325,210)
		wax.draw.connect(func(): Ink.seal(wax,Vector2.ZERO,18,Color("#b94549")))
		if stamp and not _benefit.is_empty():
			var ribbon:=_text(_benefit,207,211,96,18,G.GOLD)
			ribbon.add_theme_stylebox_override("normal",InventorySkin.flat(G.INK,G.SEAM,2,1))
			_benefit=""
		if stamp and not AudioManager.reduce_flash:
			_animation=create_tween()
			for control in page.get_children():
				if control is Button and control.name in ["Track","Claim"]:
					control.modulate.a=.4
					var beat:=control.create_tween()
					beat.tween_interval(.42)
					beat.tween_property(control,"modulate:a",1.0,.19)
			wax.scale=Vector2.ONE*1.8
			_animation.tween_property(wax,"scale",Vector2.ONE*.9,.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_animation.tween_property(wax,"scale",Vector2.ONE,.08)


func _chapter(owner: String,tone: Color) -> void:
	var row := J.record(key)
	var q := J.classic(key)
	var caption := Loc.t(J.PATHS[key][1]) if J.PATHS.has(key) else Loc.t("委托")
	var status := ""
	var bonus := ""
	var line := ""
	var number := ""
	if not q.is_empty():
		if J.PATHS.has(owner): caption=Loc.t(J.PATHS[owner][0])
		line=Loc.t(q.title)
		if q.has("rep"): bonus=J.contract_reward(q)
		else:
			var coins := InventorySkin.money_box(page,int(q.reward_gold))
			coins.position=Vector2(364,212)
			var gift := str(q.get("reward_item",""))
			if gift!="":
				var art := InventorySkin.picture(page,InventorySkin.item_icon(gift),Vector2(24,24),ItemDB.get_item(gift).name)
				art.position=Vector2(559,202)
	elif key=="survey":
		number="%d / %d" % [GameState.journal.sites.size(),J.SITES.size()]
		status=Loc.t("寻访")
	elif key=="events":
		number="%d / 30" % GameState.journal.get("stamps",{}).size()
		status=Loc.t("本期已完成") if J.locked(key)!="" else (Loc.t("可领取") if J.ready(key) else Loc.t("剩余 %d 天") % (3-(GameState.day-2)%3))
	elif J.LINES.has(key):
		number="%d / %d" % [mini(J.steps(key)+1,J.LINES[key].size()),J.LINES[key].size()]
		if key in J.TRADERS:
			var lv := GameState.get_merchant_level(key)
			status=Loc.t(J.rank_name(key, lv))
			var unit: int={"smith":4,"furniture":2}.get(key,1)
			var amount := "%d" % (unit*J.perk(key))
			if key in ["auction","gatehouse","alchemy"]: amount+="%"
			elif key=="smith": amount=GameState.format_money(unit*J.perk(key))
			var benefit := Loc.t(J.BONUS[key])+"  "+(amount if lv>=4 else Loc.t("第 6 章解锁"))
			if _history<0:
				_text(benefit,362,188,232,19,G.SOFT)
				if not J.done(key):
					bonus=Loc.t("领地声望 +1")
					if key in GameState.Contracts.JOBS: bonus=Loc.t("交易进度 +%d") % J.TRADE_REWARD+"    "+bonus
				else: bonus=Loc.t("已满阶")
			page.draw.connect(func():
				for i in 6:
					var x := 499+i*16
					page.draw_rect(Rect2(x,102,14,7),G.INK)
					if i<lv:
						page.draw_rect(Rect2(x+1,103,12,5),tone.darkened(.32))
						page.draw_rect(Rect2(x+1,103,12,3),tone))
		elif key in J.FRIENDS:
			var score := GameState.get_affection(key)
			var threshold := J.bond_goal(key,true)
			status=Loc.t("好感度")+"  "+str(score)
			if threshold>0:
				status+=" / "+str(threshold)
				page.draw.connect(func():
					page.draw_rect(Rect2(498,102,94,7),G.INK)
					page.draw_rect(Rect2(499,103,roundi(92.0*score/threshold),5),tone))
			if not J.done(key): bonus=Loc.t("好感度")+"  +%d    "%J.BOND_REWARD+Loc.t("领地声望 +1")
		else:
			status=Loc.t(J.PATHS[key][0])
			if key=="steward" and not J.done(key): bonus=Loc.t("领地声望 +1")
	if not row.is_empty(): line=Loc.t(row[2])
	if key in J.FRIENDS and GameState.girls_state.get(key,{}).get("status","away")=="away" and _history<0:
		line=Loc.t("每十天来一班驿车。备好合适的客房，就能邀她留下。")
		status=Loc.t("尚未来访")
		bonus=""
	if J.done(key):
		if J.LINES.has(key): line=Loc.t(J.LINES[key][-1][2])
		var where: String=GameState.journal.choices.get(key,"")
		if where!="":
			bonus=Loc.t(_destination(where))
			line=Loc.t(J.ending(key))
			var id: String=J.ENDINGS[key][0]
			var keepsake := InventorySkin.picture(page,InventorySkin.item_icon(id),Vector2(25,25),ItemDB.get_item(id).name)
			keepsake.position=Vector2(556,205)
	if _history>=0:
		line=Loc.t(J.LINES[key][_history][2])
		number="%d / %d" % [_history+1,J.LINES[key].size()]
		bonus=""
	var nav := key in J.LINES and key!="events" and J.steps(key)>0
	var heading := _text(caption,363,66,121 if nav else 175,24,tone)
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.mouse_filter=Control.MOUSE_FILTER_PASS
	heading.tooltip_text=caption
	_text(number,482 if nav else 540,66,55,24,G.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var status_line := _text(status,363,94,130 if key in J.TRADERS or key in J.FRIENDS else 229,22,G.SOFT)
	status_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	status_line.tooltip_text=status
	status_line.mouse_filter=Control.MOUSE_FILTER_PASS
	# A wish has two valid routes. The gift slot occupies the footer, so
	# show the mine location in the small line used for trader perks.
	var wish_hint := ""
	if _history<0 and not row.is_empty() and row[0]=="wish" and J.locked(key).is_empty():
		wish_hint=J.lead(key)
	if wish_hint!="": _text(wish_hint,362,188,232,19,G.SOFT,false)
	var compact := (key in J.TRADERS or wish_hint!="") and _history<0
	var height := 64 if compact else 81
	var sentence := _text(line,372,121,216,height,G.WHITE,true,true)
	sentence.add_theme_constant_override("line_spacing",1)
	sentence.tooltip_text=line
	sentence.mouse_filter=Control.MOUSE_FILTER_PASS
	page.draw.connect(func():
		page.draw_rect(Rect2(362,121,233,height),G.RECESS)
		page.draw_rect(Rect2(362,126,2,height-10),tone.darkened(.25)))
	if not bonus.is_empty():
		var reward := _text(bonus,363,209,232,23,tone)
		reward.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		reward.tooltip_text=bonus
		reward.mouse_filter=Control.MOUSE_FILTER_PASS


func _objective_icon(row: Array, item: String, mark: String) -> void:
	var tex: Texture2D
	var job := J.classic(key)
	if not job.is_empty() and not J.done(key): tex=Ink.job_icon(job)
	elif not item.is_empty(): tex=InventorySkin.item_icon(item)
	elif not row.is_empty():
		var op := str(row[0])
		var site := J.target_site(op,key)
		if site>=0: tex=J.SITE.icon(site)
		elif op.begins_with("boss:"):
			var who := op.get_slice(":",1)
			var face := AtlasTexture.new()
			face.atlas=preload("res://scripts/ui/estate_journal.gd").FACES[who]
			# Frame 0 includes long transparent margins for the attack poses.
			face.region={
				"mini_spider_queen":Rect2(24,0,64,64),
				"mini_fungal_colossus":Rect2(60,0,72,72),
				"mini_crimson_duke":Rect2(73,0,56,56),
				"boss_warden":Rect2(90,0,62,62)
			}[who]
			face.filter_clip=true
			tex=face
		elif op in ["inspect","check","open_containers"]: tex=InventorySkin.symbol("search")
		elif op in ["auction","win","bid","gold","clean"]: tex=InventorySkin.symbol("coin")
		elif op in ["buy","visit","find","bargain","pass"]: tex=InventorySkin.symbol("scale")
		elif op in ["kill:bat","kill:slime"]: tex=InventorySkin.symbol("primary")
		elif op=="rare": tex=InventorySkin.item_icon("find_oldmoon_astrolabe")
		elif op=="mine_ores": tex=InventorySkin.symbol("pickaxe")
		elif op=="ore": tex=InventorySkin.item_icon("ore_copper")
		elif op=="reforge": tex=InventorySkin.item_icon("ore_iron")
		elif op=="chat": tex=InventorySkin.item_icon(J.owner_item(key))
		elif op in ["depth","return","curio","kill_mobs"]:
			tex=InventorySkin.symbol({"depth":"lantern","return":"bag","curio":"search","kill_mobs":"primary"}[op])
	if tex:
		var icon := InventorySkin.picture(page,tex,Vector2(26,26))
		icon.position=Vector2(205,253)
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		page.draw.connect(func(): Ink.glyph(page,Vector2(217,265),mark,Ink.tone(mark),2))


func _actions() -> void:
	if _history>=0:
		_text(Loc.t("已完成"),207,250,188,32,G.MINT)
		_button("返回本章",_select.bind(key),Rect2(492,293,104,27),true)
		return
	var complete := J.done(key)
	var ready := J.ready(key)
	var lock := J.locked(key) if not complete else ""
	var target := Loc.t("已完成") if complete else J.brief(key)
	var row := J.record(key)
	if not row.is_empty() and row[0]=="wish":
		if GameState.Journey.gifted(key): target=Loc.t("心愿已成")
		elif ready: target=Loc.t(J.SITE.PROFILES[J.MEMORIES[key]][0])+"  ·  "+Loc.t("已完成")
	var mark := Ink.symbol(key)
	var id := str(J.classic(key).get("item",""))
	if not row.is_empty() and str(row[0]).begins_with("hand:"): id=str(row[0]).get_slice(":",1)
	if complete: id=""
	var waiting: bool = key in J.FRIENDS and GameState.girls_state[key].status=="away" and not complete
	if waiting: mark="clock"
	_objective_icon([] if waiting else row,"" if waiting else id,mark)
	if not lock.is_empty() and key in J.FRIENDS:
		var girl: Dictionary = GameState.girls_state.get(key,{})
		var actions := PackedStringArray()
		if not girl.get("talked_today",false): actions.append(Loc.t("交谈"))
		if not girl.get("gifted_today",false) and not GameState.owned_gifts().is_empty(): actions.append(Loc.t("赠礼"))
		if girl.get("status","away")=="settled" and not girl.get("dated_today",false) and GameState.evaluate_room(girl.lair_idx).get("has_interactive",false):
			actions.append(Loc.t("室内约会"))
		target=Loc.t("东街 · 驿车旁") if waiting else (Loc.t("明日再来") if actions.is_empty() else "  ·  ".join(actions))
	_text(target,239,248,292,34,G.MINT if ready else G.WHITE,true,true)
	if lock=="":
		_text(J.count_text(key),531,250,65,30,G.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if not complete:
			var q := J.classic(key)
			var n: int = GameState.quest_progress(q) if not q.is_empty() else J.progress(key)
			var goal: int = q.target if not q.is_empty() else row[1]
			page.draw.connect(func():
				page.draw_rect(Rect2(205,282,391,3),G.INK)
				page.draw_rect(Rect2(205,282,roundi(391*clampf(float(n)/maxi(1,goal),0,1)),2),G.MINT if ready else G.GOLD))
	var message := _message
	var shade := G.MINT
	if message.begins_with("!"): shade=G.LOSS
	if message.is_empty():
		shade=G.SOFT
		if not lock.is_empty() and key not in J.FRIENDS: message=Loc.t(lock)
		elif lock!="" or row.is_empty() or row[0]!="wish": message=J.lead(key)
	if not message.is_empty():
		var split := message.split("\n",false,1)
		if split.size()==2 and not complete and not message.begins_with("!"):
			for i in 2:
				var line := _text(split[i],205,287+i*19,198,19,G.SOFT if i==0 else shade)
				line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
				line.tooltip_text=message
				line.mouse_filter=Control.MOUSE_FILTER_PASS
		else:
			var hint := _text(message,205,287,386 if complete else 200,40,shade,true,true)
			hint.tooltip_text=message
			hint.mouse_filter=Control.MOUSE_FILTER_PASS
	if complete:
		if key in J.TRADERS or key in J.FRIENDS or key=="steward":
			var total := Loc.t("累计声望 +%d") % J.steps(key)
			if key in J.FRIENDS: total+="    "+Loc.t("好感度")+" +%d" % (J.steps(key)*J.BOND_REWARD)
			elif key in GameState.Contracts.JOBS: total+="    "+Loc.t("交易进度 +%d") % (J.steps(key)*J.TRADE_REWARD)
			_text(total,315,250,279,30,G.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		return
	if armed=="wish":
		_selected=_button("确认送出 ×1",_dedicate,Rect2(498,293,99,27),true)
		_selected.name="ConfirmGift"
		_focus_safe_cancel(_selected)
		return
	var handing := str(J.classic(key).get("qtype",""))=="delivery" or (not J.record(key).is_empty() and str(J.record(key)[0]).begins_with("hand:"))
	if not armed.is_empty():
		_selected=_button("确认交付" if armed=="goods" else "确定",_collect.bind(armed),Rect2(498,293,99,27),true)
		_selected.name="Confirm"
		_focus_safe_cancel(_selected)
	elif ready and J.branching(key):
		_button(_destination("home"),_arm.bind("home"),Rect2(410,293,90,27)).name="Keep"
		_button(_destination("square"),_arm.bind("square"),Rect2(505,293,92,27)).name="Exhibit"
	else:
		var tracked := J.tracking()==key
		var pin := _button("取消追踪" if tracked else "追踪",_pin,Rect2(410,293,90,27),not tracked and not ready and lock.is_empty())
		pin.name="Track"
		if tracked: pin.add_theme_color_override("font_color",G.MINT)
		pin.disabled=lock!=""
		var accept := _button("交付" if handing else "领取",_arm.bind("goods") if handing else _collect.bind(""),Rect2(505,293,92,27),ready)
		# Only the available next action should draw attention.
		if not ready:
			accept.modulate = Color(1,1,1,0.72)
		else:
			pin.modulate = Color(0.89,0.89,0.94)
		accept.disabled=not ready
		accept.name="Claim"


func _focus_safe_cancel(commit: Button) -> void:
	var cancel := _button("取消",_select.bind(key),Rect2(410,293,82,27))
	cancel.name = "CancelChoice"
	cancel.focus_neighbor_right = cancel.get_path_to(commit)
	commit.focus_neighbor_left = commit.get_path_to(cancel)
	_selected = cancel


func _turn(to: int) -> void:
	if to>=J.steps(key): return _select(key)
	if to<0: return
	_history=to
	armed=""
	_message=""
	AudioManager.play_sfx("sfx_page",-9)
	_render()


func _wish() -> void:
	var id := J.owner_item(key)
	var image := InventorySkin.picture(page,InventorySkin.item_icon(id),Vector2(26,26),ItemDB.get_item(id).name)
	image.position=Vector2(205,293)
	if armed=="wish":
		_message=Loc.t("赠予 · 好感 +30")
		image.hide()
		return
	if _message!="" or J.locked(key)!="":
		image.hide()
		return
	var item := GameState.Journey.available(key)
	if item!=null:
		var send := _button(ItemDB.get_item(id).name,_offer.bind(item.uid),Rect2(237,293,156,27),true)
		send.name="Offer"
		send.tooltip_text=Loc.t("赠予 · 好感 +30")
	else:
		_text(Loc.t("或赠送")+"  "+Loc.t(ItemDB.get_item(id).name),237,288,165,36,G.SOFT,false,true)


func _offer(uid: int) -> void:
	armed="wish"
	_gift_uid=uid
	_render()


func _dedicate() -> void:
	var err := GameState.Journey.dedicate(key,_gift_uid)
	armed=""
	_gift_uid=-1
	_message=Loc.t("心愿已成") if err=="" else "! "+Loc.t(err)
	if err=="": AudioManager.play_sfx("sfx_wish_"+key,-6)
	_render(err=="")


func _pin() -> void:
	var error := J.pin(key)
	_message="! "+Loc.t(error) if not error.is_empty() else ""
	AudioManager.play_sfx("sfx_page",-7)
	_render()


func _destination(which: String) -> String:
	if key=="steward": return "公布家书" if which=="square" else "封存家书"
	return "广场展出" if which=="square" else "留在房间"


func _arm(which: String) -> void:
	armed=which
	if which=="goods":
		_message=Loc.t("交付后会扣除所需材料")
	elif which in ["home","square"]:
		_message=Loc.t(_destination(which))+"\n"+Loc.t("选定后不能更改")
	_render()


func _collect(which: String) -> void:
	var delivered := J.brief(key).get_slice("  ·  ",0)
	if J.steps(key)==0:
		if key=="vivian": delivered=Loc.t("是这张，月牙形的剪口。")
		elif key=="smith": delivered=Loc.t("好矿，够我开炉了。")
	var before:=GameState.gold
	var old_town := J.town()
	var last := J.index(key)+1
	var tiers := key in J.FRIENDS or key in J.TRADERS or key=="steward"
	var old_aff := GameState.get_affection(key) if key in J.FRIENDS else 0
	var old_gift := bool(GameState.girls_state.get(key,{}).get("reward_claimed",false))
	var old_level := GameState.get_merchant_level(key) if key in J.TRADERS else 0
	var err := J.collect(key,_token,which)
	armed=""
	if not err.is_empty():
		_message="! "+Loc.t(err)
		_render()
		return
	_message=Loc.t("第 %d 章 · 已完成")%last if tiers else Loc.t("已完成")
	if key in J.FRIENDS:
		_message=Loc.t("好感度")+"  %d → %d" % [old_aff,GameState.get_affection(key)]
		if not old_gift and GameState.girls_state[key].reward_claimed:
			_message=Loc.t("定情回礼")+"  "+Loc.t(ItemDB.get_item(ItemDB.get_girl(key).reward_item).name)
	elif old_level and GameState.get_merchant_level(key)>old_level:
		_message=Loc.t(J.rank_name(key, old_level))+"  →  "+Loc.t(J.rank_name(key, GameState.get_merchant_level(key)))
	if J.town()>old_town:
		_message+=("    " if J.done(key) else "\n")+Loc.t(J.TOWNS[old_town])+" → "+Loc.t(J.TOWNS[J.town()])
	if not J.done(key) and not delivered.is_empty() and not "\n" in _message:
		_message = delivered+"\n"+_message
	var award:=GameState.gold-before
	_benefit=("+ "+GameState.format_money(award)) if award>0 else ""
	if key in J.FRIENDS: _benefit="+%d"%maxi(0,GameState.get_affection(key)-old_aff)
	AudioManager.play_sfx("sfx_wish_"+key if key in J.FRIENDS else "sfx_counter_seal",-6)
	_render(true)
