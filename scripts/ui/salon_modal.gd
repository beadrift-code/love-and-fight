extends Control
## The hall shares the terrace's selector, framed buttons and catalogue.
const Salon := preload("res://scripts/data/estate_salon.gd")
const Desk := preload("res://scripts/ui/estate_desk.gd")
const Stage := preload("res://scripts/ui/salon_stage.gd")
const Layout := preload("res://scripts/world/manor_layout.gd")
const WORDS := [
	"光碰杯呀？我还以为你要喝交杯酒呢。",
	"袖口开线了。手给我。……好了，干杯。",
	"再碰一下，好不好？刚才那声像小铃铛。",
	"搭档，合上账本！趁肉还热，干一杯！",
	"门边那杯也请斟满。还有人没回来。"
]
const Ribbon := preload("res://scripts/ui/estate_ribbon.gd")
const Chrome := InventorySkin.Chrome
var ribbon := Ribbon.new()
var inset: PanelContainer
var text_scroll: ScrollContainer
var gift := ""
var gift_words := ""
var gift_tip := ""
const HOLD := .64
@onready var host = get_parent()
var stage := Stage.new()
var bars := Control.new()
var tabs: Array[Button]=[]
var seats: Array[Button]=[]
var money: Label
var title: Label
var note: Label
var price: Label
var prev: Button
var next: Button
var pay: Button
var use: Button
var extra: Button
var quit: Button
var watch: Button
var view: Button
var labels := Control.new()
var plaques: Array[Label]=[]
var tour: Array[String]=[]
var page := 0
var elapsed := 0.0
var speech: PanelContainer
var toast: Label
var panel := Control.new()
var model: TextureRect
var detail: TextureRect
var heading: Label
var story: Label
var dismiss: Button
var wing := preload("res://scripts/ui/museum_wing.gd").new()
var wing_button: Button
var progress := ColorRect.new()
var tab := 0
var choice := [1,0,1]
var guests: Array[String]=[]
var pieces: Array=[]
var timer := -1.0
var spinning := 0.0
var showing := false


func _ready() -> void:
	texture_filter=TEXTURE_FILTER_NEAREST
	add_child(stage)
	stage.size=size
	watch=host._invisible(self,Rect2(0,0,640,360),_restore)
	add_child(bars)
	bars.size=size
	ribbon.mount(bars)
	for i in 3:
		var button: Button=host._button(bars,Salon.TABLES[i],Rect2(16+i*94,12,90,24),_tab.bind(i))
		Ribbon.decorate(button,["dome","feast","chair"][i])
		tabs.append(button)
		var site: Button=host._invisible(bars,Rect2(Stage.CASE_X[i]-78,97,156,182),_select.bind(i))
		site.focus_entered.connect(func():
			if UiFeedback.navigating and tab!=1: _select(i))
		site.mouse_entered.connect(site.queue_redraw)
		site.mouse_exited.connect(site.queue_redraw)
		site.draw.connect(func():
			if site.is_hovered() or site.has_focus():
				site.draw_colored_polygon(PackedVector2Array([Vector2(73,-7),Vector2(83,-7),Vector2(78,-2)]),Desk.BRASS))
		seats.append(site)
	money=ribbon.spendable
	view=host._button(bars,"赏景",Ribbon.VIEW,_view)
	Ribbon.decorate(view,"eye")
	add_child(labels)
	labels.size=size
	labels.mouse_filter=MOUSE_FILTER_IGNORE
	for at: int in Stage.CASE_X:
		var card: PanelContainer=host._plate(labels,Rect2(at-81,289,162,38))
		card.mouse_filter=MOUSE_FILTER_IGNORE
		var label := Desk.label(card,"",Desk.CREAM)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.max_lines_visible=2
		label.add_theme_font_size_override("font_size",11)
		label.add_theme_constant_override("line_spacing",1)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		plaques.append(label)
	labels.hide()
	quit=host._button(bars,"返回",Ribbon.BACK,back)
	title=host._label(bars,Ribbon.TITLE,Desk.BRASS)
	note=host._label(bars,Ribbon.NOTE,Desk.QUIET)
	prev=host._button(bars,"‹",Ribbon.PREV,_cycle.bind(-1))
	next=host._button(bars,"›",Ribbon.NEXT,_cycle.bind(1))
	price=host._label(bars,Ribbon.MONEY,Desk.CREAM)
	price.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	use=host._button(bars,"更换展品",Ribbon.PRIMARY,_use,true)
	extra=host._button(bars,"检视",Ribbon.MONEY,_inspect)
	Ribbon.decorate(extra,"eye")
	pay=host._button(bars,"",Ribbon.PRIMARY,Callable(),true)
	pay.button_down.connect(func():
		if not pay.disabled and stage.play<0: timer=0)
	pay.button_up.connect(_cancel)
	pay.focus_exited.connect(_cancel)
	pay.mouse_exited.connect(_cancel)
	pay.add_child(progress)
	progress.mouse_filter=MOUSE_FILTER_IGNORE
	progress.color=Color("#ffedac")
	speech=host._plate(self,Rect2(140,63,360,31))
	toast=Desk.label(speech,"",Desk.CREAM)
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	speech.mouse_filter=MOUSE_FILTER_IGNORE
	speech.hide()
	add_child(panel)
	panel.size=size
	var shade := ColorRect.new()
	shade.color=Color("#070612c9")
	shade.size=size
	panel.add_child(shade)
	host._plate(panel,Rect2(64,56,512,248))
	inset=Ribbon.plate(panel,Rect2(80,72,190,216))
	Ribbon.rule(panel,Rect2(287,110,271,1))
	detail=TextureRect.new()
	detail.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	detail.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail.position=Vector2(88,84)
	detail.size=Vector2(174,192)
	panel.add_child(detail)
	model=TextureRect.new()
	model.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	model.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	model.position=Vector2(488,126)
	model.size=Vector2(65,99)
	panel.add_child(model)
	heading=host._label(panel,Rect2(288,74,270,29),Desk.BRASS)
	heading.add_theme_font_size_override("font_size",16)
	text_scroll=ScrollContainer.new()
	text_scroll.position=Vector2(288,124)
	text_scroll.size=Vector2(270,123)
	text_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	text_scroll.follow_focus=true
	panel.add_child(text_scroll)
	story=Desk.label(text_scroll,"",Desk.CREAM)
	story.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	story.size_flags_horizontal=SIZE_EXPAND_FILL
	story.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	dismiss=host._button(panel,"返回",Rect2(455,258,102,28),back)
	wing_button=host._button(bars,"铭文原作厅",Rect2(244,49,152,28),func(): wing.enter(),true)
	add_child(wing)
	panel.hide()
	hide()


func enter(ids: Array[String]) -> void:
	wing.hide()
	stage.show()
	guests=Salon.Terrace.guests()
	choice=[1,maxi(0,guests.find(Salon.book().get("honour",""))),1]
	tour.clear()
	labels.hide()
	pieces=Salon.book().get("exhibits",ids.slice(0,3)).duplicate()
	while pieces.size()<3: pieces.append("")
	show()
	showing=false
	gift=""
	stage.clean=false
	speech.hide()
	watch.hide()
	panel.hide()
	bars.show()
	_tab(0)
	tabs[0].grab_focus()


func _tab(i: int) -> void:
	tab=i
	for j in tabs.size(): InventorySkin.style_tab(tabs[j],j==tab)
	_select(choice[tab])


func _select(i: int) -> void:
	_cancel()
	choice[tab]=i
	gift=""
	AudioManager.play_sfx("sfx_page",-5)
	stage.present(tab,i,_guest(),pieces)
	_refresh()


func _guest() -> String:
	return "" if guests.is_empty() else guests[choice[1]]


func artifact() -> String:
	return pieces[choice[0]]


func _key() -> String:
	if tab==0: return "museum"
	if tab==1: return "supper"
	return Salon.RARE[choice[2]]


func _refresh() -> void:
	var key := _key()
	var built := Salon.owned(key)
	wing_button.visible=tab==0 and built
	wing_button.text=Loc.t("铭文原作厅")+"  %d / 3"%Salon.originals().size()
	view.text="巡展" if built and tab==0 else "赏景"
	var q := Salon.quote(key,_guest())
	var show_memory := tab==1 and Salon.days_left()>0
	var idx: int=choice[tab]
	var art: Texture2D
	match tab:
		0: art=InventorySkin.item_preview(artifact()) if artifact()!="" else Chrome.icon("dome")
		1:
			if _guest()!="":
				var face := AtlasTexture.new()
				face.atlas=load(ItemDB.get_girl(_guest()).portrait)
				face.region=Rect2(0,0,128,128)
				face.filter_clip=true
				art=face
			else: art=Chrome.icon("feast")
		2: art=InventorySkin.furniture_preview(key)
	ribbon.refresh(q.free,art)
	ribbon.offer(pay,price,q,["按住开馆","按住设宴","按住订制"][tab])
	price.visible=not (built or show_memory)
	pay.visible=price.visible
	use.visible=built or show_memory
	extra.visible=tab==0 and built
	extra.disabled=artifact().is_empty()
	prev.visible=tab!=1 or (guests.size()>1 and not show_memory)
	next.visible=prev.visible
	for i in 3:
		seats[i].visible=tab!=1
		seats[i].accessibility_name=Loc.t(ItemDB.get_item(pieces[i]).get("name","空展柜") if tab==0 else ItemDB.get_furniture(Salon.RARE[i]).name)
	note.add_theme_color_override("font_color",Desk.QUIET)
	note.mouse_filter=MOUSE_FILTER_IGNORE
	note.tooltip_text=""
	title.add_theme_color_override("font_color",Desk.BRASS)
	match tab:
		0:
			title.text=Loc.t("私人博物馆")+"   ·   "+str(host._ids.size())
			note.text=Loc.t("三件复刻 · 三席铭文原作")
			use.text="更换展品"
			use.disabled=host._ids.is_empty()
			if built:
				title.text=Loc.t(ItemDB.get_item(artifact()).get("name","空展柜"))+"   ·   %d / 3"%(idx+1)
				note.text=Loc.t("带回 ×%d")%int(GameState.museum_collection.get(artifact(),0))+" · "+Loc.t("复刻 · 原件可售")+" · "+Loc.t("馆藏 %d 种")%host._ids.size()
				if artifact()!="": title.add_theme_color_override("font_color",ItemDB.get_item_color(artifact()))
		1:
			var guest := str(Salon.book().honour) if show_memory else _guest()
			title.text=Loc.t("主宾")+"   ·   "+Loc.t(ItemDB.get_girl(guest).get("name","暂无可邀住客"))
			note.text=Loc.t("主宾好感 +8 · 每 7 天一次")
			if show_memory:
				var total := int(Salon.book().count)
				var days := Salon.days_left()
				if days==1: note.text=Loc.t("第 %d 场宴会 · 明天可再设宴")%total
				else: note.text=Loc.t("第 %d 场宴会 · %d 天后可再设宴")%[total,days]
			if not gift.is_empty():
				ribbon.emblem.texture=InventorySkin.item_preview(gift)
				note.text=gift_words
				note.add_theme_color_override("font_color",Chrome.MINT)
				note.mouse_filter=MOUSE_FILTER_PASS
				note.tooltip_text=gift_tip
			use.text="重温宴会"
			use.disabled=false
		2:
			var spec := ItemDB.get_furniture(key)
			title.text=Loc.t(spec.name)+"   ·   %d / 3"%(idx+1)
			note.text=Loc.t("舒适 +%d")%int(spec.comfort)+"   ·   "+Loc.t("已收入家具箱" if built else "每款限订一件")
			use.text="四向预览"
			use.disabled=false
	Ribbon.fit_line(title)
	Ribbon.fit_line(note)


func _cycle(step: int) -> void:
	var count := guests.size() if tab==1 else 3
	if count>0: _select(posmod(int(choice[tab])+step,count))


func _cancel() -> void:
	timer=-1
	Ribbon.end_hold(pay,progress)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_VISIBILITY_CHANGED] and progress!=null:
		_cancel()


func _process(delta: float) -> void:
	if wing.visible: return
	if not is_visible_in_tree(): return
	if not tour.is_empty():
		elapsed+=delta
		if elapsed>=4.2 and tour.size()>3:
			elapsed=0
			page+=3
			if page>=tour.size(): page=0
			_rotate_exhibits()
		return
	if showing:
		if stage.play<0: _restore()
		elif tab==1 and stage.play>=1.18 and stage.play<5.68:
			speech.show()
		else: speech.hide()
		return
	if panel.visible and tab==2:
		spinning+=delta
		_turn_model()
	if timer<0: return
	timer+=delta
	Ribbon.hold_fill(pay,progress,timer/HOLD)
	if timer<HOLD: return
	_cancel()
	var received: bool= tab==1 and GameState.girls_state.get(_guest(),{}).get("reward_claimed",false)
	var parcels := GameState.home_parcels.size()
	var before_bond:=GameState.get_affection(_guest()) if tab==1 else 0
	var old_tier:=GameState.get_affection_tier(_guest()) if tab==1 else 0
	var error := Salon.purchase(_key(),_guest())
	if not error.is_empty():
		_refresh()
		_error(error)
		return
	if tab==1 and not received and GameState.girls_state[_guest()].get("reward_claimed",false):
		gift=ItemDB.get_girl(_guest()).get("reward_item","")
		if gift!="":
			var item := Loc.t(ItemDB.get_item(gift).name)
			var mailed := GameState.home_parcels.size()>parcels
			gift_tip=Loc.t("定情回礼【%s】已转至待领包裹" if mailed else "定情回礼【%s】已存入庄园仓库")%item
			gift_words=item+"  ·  "+Loc.t("待领包裹" if mailed else "庄园仓库")
	if tab==0: pieces=Salon.book().exhibits.duplicate()
	_refresh()
	_perform()
	if tab==1:
		stage.gain=GameState.get_affection(_guest())-before_bond
		stage.gift_earned=GameState.get_affection_tier(_guest())>old_tier


func _error(message: String) -> void:
	note.text=message
	note.add_theme_color_override("font_color",Desk.RED)
	AudioManager.play_sfx("sfx_reject")


func _use() -> void:
	match tab:
		0:
			host._page=maxi(0,host._ids.find(artifact()))/host.N
			bars.hide()
			host._open_shelf()
		1: _perform()
		2: _inspect()


func mount_item(id: String) -> void:
	bars.show()
	var error := Salon.hang(choice[0],id)
	use.grab_focus()
	if not error.is_empty():
		_error(error)
		return
	pieces=Salon.book().exhibits.duplicate()
	stage.present(tab,choice[tab],_guest(),pieces)
	_refresh()
	stage.perform()


func _inspect() -> void:
	bars.hide()
	panel.show()
	dismiss.grab_focus()
	AudioManager.play_sfx("sfx_page",-4)
	model.visible=tab==2
	text_scroll.size.x=188 if tab==2 else 270
	text_scroll.scroll_vertical=0
	heading.add_theme_color_override("font_color",ItemDB.get_item_color(artifact()) if tab==0 else Desk.BRASS)
	if tab==0:
		var item := ItemDB.get_item(artifact())
		detail.set_meta("view","")
		detail.texture=InventorySkin.item_preview(artifact())
		heading.text=Loc.t(item.name)
		var origin: Variant = GameState.museum_origins.get(artifact())
		var memory := ""
		if origin is Dictionary and origin.get("route") in RaidRoutes.ROUTES and origin.get("partners") is Array and str(origin.get("day")).is_valid_int():
			memory = Loc.t("第 %d 夜")%int(origin.day)+" · "+Loc.t(RaidRoutes.ROUTES[origin.route].name)
			for id in origin.partners:
				if id is String and GameState.girls_state.has(id): memory+=" · "+Loc.t(ItemDB.get_girl(id).name)
			memory+="\n\n"
		story.text=memory+Loc.t(item.get("source",""))+"\n\n"+Loc.t(item.get("desc",""))
	else:
		detail.texture=InventorySkin.furniture_preview(_key())
		heading.text=Loc.t(ItemDB.get_furniture(_key()).name)
		spinning=0
		_turn_model()
	Ribbon.fit_line(heading,16)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not panel.visible: return
	var bar := text_scroll.get_v_scroll_bar()
	if bar.max_value<=bar.page: return
	var step := 0
	if event.is_action_pressed("ui_down",true): step=18
	elif event.is_action_pressed("ui_up",true): step=-18
	elif event.is_action_pressed("ui_page_down",true): step=roundi(bar.page)-18
	elif event.is_action_pressed("ui_page_up",true): step=18-roundi(bar.page)
	if step:
		text_scroll.scroll_vertical+=step
		get_viewport().set_input_as_handled()


func _turn_model() -> void:
	var turn := floori(spinning*1.15)%4
	if detail.get_meta("view","") == _key()+str(turn): return
	detail.set_meta("view",_key()+str(turn))
	var f: Array=Layout.VIEWS.data[_key()].frames[turn]
	var tex := AtlasTexture.new()
	tex.atlas=preload("res://assets/sprites/furniture/manor_isometric.png")
	tex.region=Rect2(f[0],f[1],f[2],f[3])
	tex.filter_clip=true
	model.texture=tex
	var area:=Layout.footprint(_key(),turn)
	model.set_meta("extent",area)
	if not model.has_meta("has_floor"):
		model.set_meta("has_floor",true)
		model.draw.connect(func():
			var dims: Vector2=model.get_meta("extent")
			var p:=Vector2(model.size.x*.5,model.size.y-12)
			var a:=Vector2(6,3)*dims.x
			var b:=Vector2(-6,3)*dims.y
			var shape:=PackedVector2Array([p-a-b,p+a-b,p+a+b,p-a+b,p-a-b])
			model.draw_colored_polygon(shape.slice(0,4),Color(Desk.BRASS,.17))
			model.draw_polyline(shape,Desk.BRASS,1))
	model.queue_redraw()
	story.text=Loc.t("四向预览")+"   ·   %d / 4\n\n"%(turn+1)+Loc.t("舒适 +%d")%int(ItemDB.get_furniture(_key()).comfort)+"\n"+Loc.t("到领主宅里按 B，选个地方摆放。")


func _view() -> void:
	_watch()
	if tab!=0 or not Salon.owned("museum"): return
	for id: String in pieces:
		if not id.is_empty(): tour.append(id)
	for id: String in host._ids:
		if id not in pieces: tour.append(id)
	page=0
	elapsed=0
	labels.show()
	_rotate_exhibits()


func _rotate_exhibits() -> void:
	var batch: Array[String]=[]
	for i in 3:
		var idx := page+i
		var id := tour[idx%tour.size()] if idx<tour.size() or tour.size()>=3 else ""
		batch.append(id)
		var label := plaques[i]
		label.get_parent().visible=id!=""
		if id=="":
			continue
		label.text=Loc.t(ItemDB.get_item(id).name)
		label.add_theme_color_override("font_color",ItemDB.get_item_color(id))
	stage.present(0,1,_guest(),batch)
	stage.touring=true
	stage.play=0
	AudioManager.play_sfx("sfx_page",-6)


func _watch() -> void:
	_cancel()
	stage.clean=true
	bars.hide()
	watch.show()
	watch.grab_focus()


func _perform() -> void:
	if tab==1:
		var id: String=Salon.book().honour
		stage.present(tab,0,id,pieces)
		toast.text=Loc.t(ItemDB.get_girl(id).name)+"   ·   "+Loc.t(WORDS[Salon.Terrace.RESIDENTS.find(id)])
	_watch()
	showing=true
	stage.perform()


func _restore() -> void:
	var return_to := extra if panel.visible and tab==0 else (use if panel.visible or showing else view)
	showing=false
	if not tour.is_empty():
		tour.clear()
		labels.hide()
		stage.present(tab,choice[tab],_guest(),pieces)
	stage.play=-1
	stage.clean=false
	speech.hide()
	panel.hide()
	watch.hide()
	bars.show()
	if return_to.visible and not return_to.disabled: return_to.grab_focus()
	else: tabs[tab].grab_focus()


func back() -> void:
	if wing.visible:
		wing.back()
		return
	_cancel()
	if not bars.visible:
		_restore()
		return
	host._return_outdoors()
