extends Control
## One overlay shared by the physical entrance and the estate ledger.
signal dismissed
const Invest := preload("res://scripts/data/estate_terrace.gd")
const Hall := preload("res://scripts/ui/salon_modal.gd")
var hall: Hall
var hall_link: Button
var direct := false
const Stage := preload("res://scripts/ui/terrace_stage.gd")
const Desk := preload("res://scripts/ui/estate_desk.gd")
const Ribbon := preload("res://scripts/ui/estate_ribbon.gd")
var ribbon := Ribbon.new()
const HOLD := .64
const NOTES := ["邀请相识的住客来赏花","图鉴里见过的藏品都能仿制展出","点亮星图，预览拍卖专场"]
const LINES := [
	"凑近些。闻见玫瑰香了吗？",
	"先别坐，椅子腿松了。我缠两圈。",
	"今晚，月亮也有座位吗？",
	"哎哟！谁把灯挂得跟我角一般高？",
	"山脚下也看得见这盏灯吧？"
]
const SECOND_LINES := [
	"钟都敲完了。你还舍得走呀？",
	"坐吧。……怎么，信不过我的线？",
	"那我挪一点。月亮，你坐这儿！",
	"搭档，托我一把。我把它挂高点。",
	"给晚归的人留盏灯，好吗？"
]
const N := 12
var stage := Stage.new()
var ui := Control.new()
var _sites: Array[Button]=[]
var selected := 0
var _load := -1.0
var _showing := false
var _guest := 0
var _page := 0
var _ids: Array[String]=[]
var _head: Label
var _money: Label
var _title: Label
var _detail: Label
var _caption: Label
var _bubble: PanelContainer
var _quote: Label
var _talk := 0.0
var _talks := {}
var _guests: Array[String]=[]
var _gallery := Control.new()
var _shelf := Control.new()
var _action: Button
var _previous: Button
var _next: Button
var _build: Button
var _progress := ColorRect.new()
var _party: Button
var _clean: Button
var _exit: Button
var _dismiss_view: Button


func _plate(parent: Control, rect: Rect2) -> PanelContainer:
	return Ribbon.plate(parent,rect,rect.size.y<60)


func _button(parent: Control, title: String, rect: Rect2, callback: Callable, main := false) -> Button:
	var arrow := title in ["‹","›"]
	var b := Desk.button(parent,"" if arrow else title,callback,main)
	b.position=rect.position
	b.size=rect.size
	if arrow:
		Ribbon.decorate(b,"left" if title=="‹" else "right","上一页" if title=="‹" else "下一页")
	elif title=="返回": Ribbon.decorate(b,"back")
	b.clip_text=true
	return b


func _label(parent: Control, rect: Rect2, color: Color) -> Label:
	var label := Desk.label(parent,"",color)
	label.position=rect.position
	label.size=rect.size
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


func _invisible(parent: Control, rect: Rect2, call: Callable) -> Button:
	var b := Button.new()
	b.flat=true
	b.position=rect.position
	b.size=rect.size
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	b.pressed.connect(call)
	for state in ["normal","hover","pressed","focus","hover_pressed"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	return b


func _ready() -> void:
	texture_filter=TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(PRESET_CENTER)
	position-=Vector2(320,180)
	size=Vector2(640,360)
	add_child(stage)
	stage.size=size
	_dismiss_view=_invisible(self,Rect2(0,0,640,360),_view.bind(false))
	_dismiss_view.visible=false
	add_child(ui)
	ui.size=size
	ribbon.mount(ui)
	_money=ribbon.spendable
	Ribbon.mark(ui,InventorySkin.Chrome.icon("moon"),Rect2(18,18,12,12))
	_head=_label(ui,Rect2(36,12,102,24),Desk.BRASS)
	hall_link=_button(ui,"庄园大厅",Rect2(139,12,86,24),_visit_hall)
	Ribbon.decorate(hall_link,"dome")
	_party=_button(ui,"放天灯",Rect2(229,12,64,24),_launch)
	_party.tooltip_text="放飞天灯"
	_party.accessibility_name="放飞天灯"
	_clean=_button(ui,"赏景",Ribbon.VIEW,_view.bind(true))
	Ribbon.decorate(_clean,"eye")
	_exit=_button(ui,"返回",Ribbon.BACK,back)
	for i in 3:
		var b := _invisible(ui,Rect2(Stage.X[i]-80,95,160,184),_select.bind(i))
		b.accessibility_name=Invest.TITLES[i]
		b.tooltip_text=Invest.TITLES[i]
		b.focus_entered.connect(func():
			if UiFeedback.navigating and ui.visible: _select(i))
		b.draw.connect(_draw_site.bind(b,i))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		_sites.append(b)
	_title=_label(ui,Ribbon.TITLE,Desk.BRASS)
	_detail=_label(ui,Ribbon.NOTE,Desk.QUIET)
	_caption=_label(ui,Ribbon.MONEY,Desk.CREAM)
	_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_previous=_button(ui,"‹",Rect2(324,310,32,28),_cycle.bind(-1))
	_next=_button(ui,"›",Rect2(448,310,32,28),_cycle.bind(1))
	_action=_button(ui,"",Ribbon.PRIMARY,_use,true)
	_build=_button(ui,"按住建造",Ribbon.PRIMARY,Callable(),true)
	_build.button_down.connect(func():
		if stage.rise==1 and not _build.disabled: _load=0)
	_build.button_up.connect(_cancel)
	_build.focus_exited.connect(_cancel)
	_build.mouse_exited.connect(_cancel)
	_build.add_child(_progress)
	_progress.mouse_filter=MOUSE_FILTER_IGNORE
	_progress.color=Color("#ffedac")
	_cancel()
	_bubble=_plate(ui,Rect2(32,77,238,27))
	_quote=Desk.label(_bubble,"",Desk.CREAM)
	_quote.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_bubble.hide()
	hall=Hall.new()
	hall.size=size
	add_child(hall)
	add_child(_gallery)
	_gallery.size=size
	_gallery.hide()
	var bg := ColorRect.new()
	bg.color=Color("#0a0814b0")
	bg.size=size
	_gallery.add_child(bg)
	_plate(_gallery,Rect2(96,32,448,296))
	_gallery.add_child(_shelf)
	_shelf.size=size
	_shelf.mouse_filter=MOUSE_FILTER_IGNORE
	hide()


func _visit_hall() -> void:
	_cancel()
	ui.hide()
	stage.hide()
	_ids=Hall.Salon.collection()
	hall.enter(_ids)


func _return_outdoors() -> void:
	hall.hide()
	if direct:
		hide()
		dismissed.emit()
		return
	stage.show()
	_ids=Invest.catalogue()
	_page=maxi(0,_ids.find(Invest.book().get("cabinet","")))/N
	ui.show()
	_refresh()
	hall_link.grab_focus()


func enter(open_hall := false) -> void:
	direct=open_hall
	show()
	hall.hide()
	stage.show()
	hall_link.visible=Hall.Salon.unlocked()
	_ids=Invest.catalogue()
	_guests=Invest.guests()
	_guest=maxi(0,_guests.find(Invest.book().get("garden","")))
	_page=maxi(0,_ids.find(Invest.book().get("cabinet","")))/N
	stage.rise=1
	stage.exchange=1
	stage.festival=-1
	stage.update_display()
	_gallery.hide()
	_view(false)
	_select(0)
	_sites[0].grab_focus()
	if direct: _visit_hall()
	elif hall_link.visible and not _guests.is_empty() and Hall.Salon.quote("supper",_guests[0]).ok and GameState.mark_guide_hint("supper_ready"):
		_light_key(hall_link)
	elif not GameState.has_guide_hint("terrace_ready"):
		for i in Invest.IDS.size():
			if Invest.quote(Invest.IDS[i]).ok:
				GameState.mark_guide_hint("terrace_ready")
				_light_key(_sites[i])
				break
	AudioManager.play_sfx("sfx_page")


func _light_key(key: Button) -> void:
	if AudioManager.reduce_flash: return
	var pulse := key.create_tween().set_loops(2)
	pulse.tween_property(key,"modulate",Color(1.55,1.35,1.08),.26)
	pulse.tween_property(key,"modulate",Color.WHITE,.55)


func _draw_site(b: Button, i: int) -> void:
	var ink: Color = Stage.INKS[i]
	var focus := i==selected
	if not Invest.built(Invest.IDS[i]) and not focus:
		var r := Rect2(52,112,56,56)
		b.draw_rect(r,Color("#181623d8"))
		b.draw_rect(r,Color("#b08d5e"),false,1)
		b.draw_texture_rect_region(Stage.SHEET,r.grow(-4),Rect2(336*i,0,336,336))
		b.draw_rect(Rect2(73,157,14,14),Color("#392435"))
		b.draw_rect(Rect2(76,163,8,2),Desk.BRASS)
		b.draw_rect(Rect2(79,160,2,8),Desk.BRASS)
	if focus or b.is_hovered():
		var at := Vector2(80,0 if focus else 6)
		for dx in range(-4,5):
			b.draw_rect(Rect2(at+Vector2(dx,-abs(dx)),Vector2(1,2)),ink)
		if focus: b.draw_rect(Rect2(at-Vector2(1,7),Vector2(2,3)),Desk.CREAM)


func _select(i: int) -> void:
	_cancel()
	if selected!=i: AudioManager.play_sfx("sfx_page",-9)
	selected=i
	stage.selected=i
	_bubble.hide()
	_refresh()


func _refresh() -> void:
	var key: String = Invest.IDS[selected]
	var q := Invest.quote(key)
	var built := Invest.built(key)
	var count := int(Invest.book().get("works",{}).size())
	_head.text=Loc.t("月夜露台")+"  %d/3"%count
	_party.position.x=229 if hall_link.visible else 140
	var sample := AtlasTexture.new()
	sample.atlas=Stage.SHEET
	sample.region=Rect2(336*selected,0,336,336)
	sample.filter_clip=true
	ribbon.refresh(q.free,sample)
	_party.visible=count==3
	for b in _sites: b.queue_redraw()
	_title.text=Loc.t(Invest.TITLES[selected])
	_detail.text=Loc.t(NOTES[selected])
	Ribbon.fit_line(_detail)
	Ribbon.fit_line(_title)
	_caption.add_theme_font_size_override("font_size",12)
	_detail.add_theme_color_override("font_color",Desk.QUIET)
	_caption.position.x=335
	_caption.size.x=145
	_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_caption.visible=not built
	_build.visible=not built
	ribbon.offer(_build,_caption,q,"按住建造")
	_previous.visible=built and selected==0 and _guests.size()>1
	_next.visible=_previous.visible
	_action.visible=built
	_action.disabled=false
	if not built: return
	match selected:
		0:
			_action.disabled=_guests.is_empty()
			if _guests.is_empty():
				_action.text="暂无可邀住客"
				return
			var id := _guests[_guest]
			_caption.visible=true
			_caption.position.x=356
			_caption.size.x=92
			_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			_caption.text=Loc.t(ItemDB.get_girl(id).name)
			_action.text="交谈" if id==stage.guest else "邀请"
		1:
			_action.disabled=_ids.is_empty()
			_action.text="选择展品" if not _ids.is_empty() else "尚未发现"
			var id: String = Invest.book().get("cabinet","")
			if not id.is_empty():
				_detail.text=Loc.t(ItemDB.get_item(id).name)+"   ·   "+Loc.t("复刻")
				_detail.add_theme_color_override("font_color",ItemDB.get_item_color(id))
		2:
			_action.text="切换星图" if stage.sky>=0 else "点亮星图"
			if stage.sky>=0:
				_title.text+="   ·   "+Loc.t(Invest.SKIES[stage.sky])
				var day := EstateBusiness.commission_day()
				if day>0:
					day+=stage.sky*3
					var job := EstateBusiness.exhibit(day)
					_detail.text=Loc.t("第 %d 天")%day+" · "+Loc.t(job.title)+" · "+Loc.t(job.where)
					_caption.visible=true
					_caption.text=Loc.t(ItemDB.get_item(job.output).name)
				else: _detail.text=Loc.t("修好钟楼，可预览接下来三场拍卖")
	Ribbon.fit_line(_title)
	Ribbon.fit_line(_detail)
	if _caption.visible: Ribbon.fit_line(_caption)


func _cancel() -> void:
	_load=-1
	Ribbon.end_hold(_build,_progress)


func _process(delta: float) -> void:
	if not visible: return
	if _talk>0:
		_talk-=delta
		if _talk<=0: _bubble.hide()
	if not ui.visible and _showing and stage.festival<0: _view(false)
	if _load<0: return
	_load+=delta
	Ribbon.hold_fill(_build,_progress,_load/HOLD)
	if _load<HOLD: return
	_cancel()
	var error := Invest.commission(Invest.IDS[selected])
	_refresh()
	if not error.is_empty():
		_error(error)
		return
	stage.commission(selected)
	_sites[selected].grab_focus()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_VISIBILITY_CHANGED] and _progress!=null:
		_cancel()


func _error(message: String) -> void:
	_detail.text=message
	_detail.add_theme_color_override("font_color",Desk.RED)
	AudioManager.play_sfx("sfx_reject")


func _cycle(direction: int) -> void:
	_guest=posmod(_guest+direction,_guests.size())
	_refresh()


func _use() -> void:
	if selected==1:
		_open_shelf()
		return
	var value := _guests[_guest] if selected==0 else str(posmod(stage.sky+1,3))
	var error := Invest.choose(Invest.IDS[selected],value)
	if not error.is_empty():
		_error(error)
		return
	if selected==0:
		var row := Invest.RESIDENTS.find(value)
		var turn := int(_talks.get(value,0))
		_quote.text=Loc.t(LINES[row] if turn%2==0 else SECOND_LINES[row])
		_talks[value]=turn+1
		_bubble.show()
		_talk=3.2
		AudioManager.play_sfx("sfx_wish_"+value)
	else: AudioManager.play_sfx("sfx_star_cast")
	if selected==2 or stage.guest!=value: stage.exchange=0
	stage.update_display()
	_refresh()


func _open_shelf() -> void:
	_gallery.show()
	ui.hide()
	_bubble.hide()
	for child in _shelf.get_children():
		_shelf.remove_child(child)
		child.queue_free()
	var n := maxi(1,ceili(_ids.size()/float(N)))
	_page=clampi(_page,0,n-1)
	var heading := _label(_shelf,Rect2(137,45,307,23),Desk.BRASS)
	Ribbon.mark(_shelf,InventorySkin.Chrome.icon("dome"),Rect2(116,51,12,12))
	heading.text=Loc.t("选择展品")+"    %d / %d"%[_page+1,n]
	var quit := _button(_shelf,"返回",Rect2(452,44,72,24),back)
	quit.name="ShelfExit"
	Ribbon.rule(_shelf,Rect2(112,73,416,1))
	var id_label := _label(_shelf,Rect2(171,282,298,24),Desk.CREAM)
	id_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var help := _label(_shelf,Rect2(171,300,298,16),Desk.QUIET)
	help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	help.text=Loc.t("限选亲自带回的藏品" if hall.visible else "只展出复刻品，原件仍可出售")
	var first: Button
	var count := mini(N,_ids.size()-_page*N)
	var cols := mini(4,count)
	var rows := ceili(float(count)/4)
	var step := Vector2(104,67) if count>4 else Vector2(mini(170,416/maxi(1,cols)),138)
	for k in count:
		var idx := _page*N+k
		if idx>=_ids.size(): break
		var id := _ids[idx]
		var displayed: bool= id==(hall.artifact() if hall.visible else Invest.book().get("cabinet",""))
		var length := mini(cols,count-(k/4)*4)
		var pos := Vector2(320-length*step.x*.5+3+float(k%4)*step.x,180-rows*step.y*.5+3+(k/4)*step.y)
		var b := _button(_shelf,"",Rect2(pos.floor(),step-Vector2(6,6)),_mount.bind(id))
		b.add_theme_stylebox_override("normal",InventorySkin.Chrome.panel(6,5,true,Color("#493536") if displayed else Desk.INK))
		var rarity := ItemDB.get_item_color(id)
		b.draw.connect(func():
			b.draw_rect(Rect2(floorf(b.size.x/2)-15,b.size.y-4,30,2),rarity)
			if displayed: b.draw_texture(InventorySkin.Chrome.icon("check"),Vector2(b.size.x-18,6)))
		b.name="Plate%d"%k
		b.icon=InventorySkin.item_preview(id)
		b.expand_icon=true
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.accessibility_name=ItemDB.get_item(id).name
		b.add_theme_color_override("icon_pressed_color",Color("#ddd1be"))
		var describe := func():
			id_label.text=Loc.t(ItemDB.get_item(id).name)
			id_label.add_theme_color_override("font_color",ItemDB.get_item_color(id))
		b.mouse_entered.connect(describe)
		b.focus_entered.connect(describe)
		if k==0 or displayed: first=b
	if n>1:
		_button(_shelf,"‹",Rect2(115,285,48,28),_turn.bind(-1))
		_button(_shelf,"›",Rect2(477,285,48,28),_turn.bind(1))
	if first!=null: first.grab_focus()


func _turn(step: int) -> void:
	if _ids.size()<=N: return
	AudioManager.play_sfx("sfx_page",-6)
	_page=posmod(_page+step,ceili(_ids.size()/float(N)))
	_open_shelf()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _gallery.visible: return
	var step := 0
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: step=1
		elif event.button_index==MOUSE_BUTTON_WHEEL_UP: step=-1
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_PAGEDOWN: step=1
		elif event.keycode==KEY_PAGEUP: step=-1
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_RIGHT_SHOULDER: step=1
		elif event.button_index==JOY_BUTTON_LEFT_SHOULDER: step=-1
	if step!=0:
		get_viewport().set_input_as_handled()
		_turn(step)


func _mount(id: String) -> void:
	if hall.visible:
		_gallery.hide()
		hall.mount_item(id)
		return
	var error := Invest.choose("cabinet",id)
	back()
	if not error.is_empty():
		_error(error)
		return
	stage.exchange=0
	stage.update_display()
	AudioManager.play_sfx("sfx_exhibit")
	_refresh()


func _launch() -> void:
	_view(true)
	_showing=true
	stage.celebrate()


func _view(clean: bool) -> void:
	_cancel()
	_showing=false
	stage.clean=clean
	ui.visible=not clean
	_dismiss_view.visible=clean
	_bubble.hide()
	if clean: _dismiss_view.grab_focus()
	else:
		stage.festival=-1
		_sites[selected].grab_focus()


func back() -> void:
	_cancel()
	if _gallery.visible:
		_gallery.hide()
		if hall.visible:
			hall.bars.show()
			hall.use.grab_focus()
			return
		ui.show()
		_action.grab_focus()
	elif hall.visible: hall.back()
	elif not ui.visible: _view(false)
	else:
		hide()
		dismissed.emit()
