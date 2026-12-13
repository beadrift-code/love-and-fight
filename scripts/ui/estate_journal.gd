extends VBoxContainer

const Gear := preload("res://scripts/ui/gear_ui.gd")
const Journey := preload("res://scripts/data/estate_journey.gd")
# The unlocked gallery uses the same portraits as dialogue and the arena sprites.
const FACES := {
	"mini_spider_queen":preload("res://assets/sprites/monsters/arenas/spider_queen.png"),
	"mini_fungal_colossus":preload("res://assets/sprites/monsters/arenas/fungal_colossus.png"),
	"mini_crimson_duke":preload("res://assets/sprites/monsters/arenas/crimson_duke.png"),
	"boss_warden":preload("res://assets/sprites/monsters/arenas/abyss_warden.png")
}
var selected := "vivian"
var crests := false
var _confirm_uid := -1


func present(gid: String, show_crests := false, focus := "") -> void:
	selected = gid
	crests = show_crests
	_confirm_uid = -1
	_refresh(focus)


func _switch(gid: String, page: bool, focus: String) -> void:
	present(gid,page,focus)


func _key(parent: Control, key: String, words: String, action: Callable, lit := false) -> Button:
	var b := Gear.action(parent,words,action,lit)
	b.name = key
	b.set_meta("bench_action","journal_"+key)
	return b


func _refresh(focus := "", note := "") -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	add_theme_constant_override("separation",5)
	var row := InventorySkin.row(self,6)
	var count: int = GameState.finale.get("keepsakes",{}).size()
	var wishes := _key(row,"Wishes","心愿  %d/5" % count,_switch.bind(selected,false,"Wishes"),not crests)
	var bosses := _key(row,"Crests","纹章  %d/4" % GameState.finale.kills.size(),_switch.bind(selected,true,"Crests"),crests)
	Gear.style_tab(wishes,not crests,true)
	Gear.style_tab(bosses,crests,true)
	Gear.spring(row)
	if not note.is_empty(): InventorySkin.label(row,note,Gear.MINT)
	elif GameState.seen_ending: InventorySkin.label(row,"巡展  %d 站" % GameState.finale.get("tour",0),Gear.GOLD)
	else:
		var next := Journey.next_guest()
		if not next.is_empty():
			InventorySkin.label(row,"第 %d 天 · %s来访" % [GameState.day+GameState.get_days_left_in_month()+1,ItemDB.get_girl(next).name],Gear.SOFT)
	if crests: _crests()
	else: _wishes()
	if not focus.is_empty():
		var button := find_child(focus,true,false) as Button
		if button!=null and not button.disabled: button.grab_focus()


func _portrait(card: Control, sheet: Texture2D, region: Rect2, tint: Color, span: Vector2) -> TextureRect:
	var portrait := AtlasTexture.new()
	portrait.atlas = sheet
	portrait.region = region
	portrait.filter_clip = true
	var art := InventorySkin.picture(card,portrait,span)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.modulate = tint
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _wishes() -> void:
	var row := InventorySkin.row(self,4)
	for gid: String in Journey.WISHES:
		var guest: Dictionary = GameState.girls_state.get(gid,GameState.DEFAULT_RESIDENTS[gid])
		var done := Journey.gifted(gid)
		var status := "未至"
		if guest.status=="visiting": status = "来访"
		elif guest.status=="settled": status = "入住"
		var card := InventorySkin.column(Gear.inset(row,3,3,Gear.SLOT if gid==selected else Gear.RECESS),2)
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var face: Texture2D = load(ItemDB.get_girl(gid).portrait)
		var tint := Color.WHITE if gid==selected or guest.status!="away" else Color("#87778d")
		var portrait := _portrait(card,face,Rect2(128 if done else 0,0,128,128),tint,Vector2(68,68))
		portrait.mouse_filter = Control.MOUSE_FILTER_STOP
		portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		portrait.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				_switch(gid,false,gid))
		var name_btn := _key(card,gid,ItemDB.get_girl(gid).name,_switch.bind(gid,false,gid),gid==selected)
		Gear.style_tab(name_btn,gid==selected,true)
		name_btn.tooltip_text = Journey.WISHES[gid][2]
		var detail := InventorySkin.row(card,4)
		detail.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := InventorySkin.picture(detail,InventorySkin.item_icon(Journey.WISHES[gid][0]),Vector2(17,17))
		icon.modulate = Color.WHITE if done or Journey.available(gid)!=null else Color("#928796")
		if guest.status=="settled":
			var stars := int(GameState.evaluate_room(int(guest.lair_idx)).stars)
			status = "★ %d" % stars
		InventorySkin.label(detail,"已珍藏" if done else status,Gear.MINT if done else Gear.SOFT)
	var wish: Array = Journey.WISHES[selected]
	var id: String = wish[0]
	var specimen := Journey.available(selected)
	var data := ItemDB.get_item(id)
	var detail := InventorySkin.row(Gear.inset(self,6,5),8)
	var art := InventorySkin.picture(detail,InventorySkin.item_preview(id),Vector2(60,58),data.name)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var text := InventorySkin.column(detail,3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InventorySkin.label(text,"%s  ·  %s" % [wish[1],data.name],Gear.GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.label(text,wish[2],Gear.WHITE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var source := str(data.source)
	if id==GameState.Finale.SCORE and GameState.Finale.guild_cache_available(): source = "浅层 · 井口右下 · 商会封蜡匣"
	InventorySkin.label(text,"已安放 · 入住房间舒适度 +12" if Journey.gifted(selected) else source,Gear.SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stats := InventorySkin.row(text,6)
	var live: Dictionary = GameState.girls_state.get(selected,{})
	if live.get("status","")=="settled":
		InventorySkin.label(stats,"★ %d" % int(GameState.evaluate_room(int(live.lair_idx)).stars),Gear.GOLD)
	InventorySkin.label(stats,"好感 %s" % NarrativeDB.affection_progress(selected),Gear.MINT)
	if specimen!=null: InventorySkin.money_box(stats,EstateBusiness.valuation(specimen,true))
	var controls := InventorySkin.column(detail,3)
	controls.custom_minimum_size.x = 90
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	if Journey.gifted(selected):
		InventorySkin.label(controls,"心愿已成",Gear.MINT)
		return
	var present_here: bool = GameState.girls_state.get(selected,{}).get("status","") in ["settled","visiting"]
	if _confirm_uid>=0:
		_key(controls,"Offer","确认送出 ×1",_commit,true)
		_key(controls,"Cancel","留着",_switch.bind(selected,false,"Offer"))
	elif specimen!=null and present_here:
		_key(controls,"Offer","赠予 · 好感 +30",_ask.bind(specimen.uid),true)
		InventorySkin.label(controls,"入住 · 舒适 +12",Gear.SOFT)
	else:
		var tracked := Journey.target()==id
		if specimen!=null: InventorySkin.label(controls,"等她来访",Gear.GOLD)
		_key(controls,"Track","取消标记" if tracked else "标记货源",_track,tracked)
		InventorySkin.label(controls,"矿图 · 琥珀色",Gear.SOFT)


func cancel_offer() -> bool:
	if _confirm_uid<0: return false
	present(selected,false,"Offer")
	return true


func _ask(uid: int) -> void:
	_confirm_uid = uid
	_refresh("Cancel","送出 1 件，永久陈列")


func _commit() -> void:
	var err := Journey.dedicate(selected,_confirm_uid)
	_confirm_uid = -1
	if err.is_empty():
		AudioManager.play_sfx("sfx_wish_" + selected, -5.0, 0.0)
	else:
		AudioManager.play_sfx("sfx_reject", -9.0, 0.04)
	_refresh(selected,"心愿达成 · 好感 +30" if err.is_empty() else err)


func _track() -> void:
	var err := Journey.follow(selected)
	_refresh("Track",err)


func _crests() -> void:
	var progress := GameState.Finale.progress()
	var row := InventorySkin.row(self,5)
	for kind: String in Journey.CRESTS:
		var spec: Array = Journey.CRESTS[kind]
		var lit: bool = GameState.finale.kills.has(kind)
		var current := GameState.seen_ending and Journey.tour_target()==kind
		var box := InventorySkin.column(Gear.inset(row,4,3,Gear.SLOT if current else Gear.RECESS),2)
		box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var boss: Texture2D = FACES[kind]
		var crop := Rect2(0,0,boss.get_width()/CaveEnemy.Pose.size(),boss.get_height()/(3 if kind==GameState.Finale.WARDEN else 2))
		_portrait(box,boss,crop,Color.WHITE if lit else Color("#524759"),Vector2(84,65))
		var cap := InventorySkin.row(box,4)
		cap.alignment = BoxContainer.ALIGNMENT_CENTER
		var crest := InventorySkin.picture(cap,InventorySkin.item_icon(spec[1]),Vector2(19,19))
		crest.modulate = Color.WHITE if lit else Color("#675e72")
		InventorySkin.label(cap,spec[0],Gear.GOLD if lit else Gear.SOFT)
		var day := int(RaidRoutes.BOSS_OPEN_DAY[kind])
		var title := "巡展" if current else ("已点亮" if lit else ("第 %d 天" % day if GameState.day<day else "可挑战"))
		InventorySkin.label(box,title,Gear.MINT if lit else Gear.QUIET).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var routes := InventorySkin.column(Gear.inset(self,7,5),4)
	if GameState.seen_ending:
		InventorySkin.label(routes,"终章已定 · 庄园免税",Gear.SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InventorySkin.label(routes,Journey.tour_title(),Gear.GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InventorySkin.label(routes,"同一趟下矿完成目标并撤离，点亮巡展灯。旧物只算井下拾取的藏品。",Gear.SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	InventorySkin.label(routes,"终章 · 击败守坛骑士，带回暗月之心，结清欠税",Gear.GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.label(routes,"买断 %s    誓约  同一住客房间五星、好感 800" % GameState.format_money(progress.price),Gear.SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.label(routes,"庇护所  纹章 %d/4   五星 %d/5   暗月之心%s" % [progress.bosses,progress.rooms,"已陈列" if progress.mounted else "待陈列"],Gear.SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
