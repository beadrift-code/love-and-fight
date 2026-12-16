class_name DepartureModal
extends CanvasLayer

signal closed
signal chosen(route: String)
signal loadout_requested

const Ledger := preload("res://scripts/ui/style_c.gd")
var select_partner: Callable
var _company: HBoxContainer
var _boon: Label
var _checks: VBoxContainer
var _city: Label

const Chart := preload("res://scripts/ui/shaft_chart.gd")
const FINDS := {
	"shallow":["ore_copper","find_tram_punch","find_tea_strainer","find_pump_gauge"],
	"crypt":["ore_mithril","find_choir_fork","find_star_sextant","find_rook_seal"],
	"abyss":["ore_bloodstone","find_tide_clock","find_royal_orrery","find_rift_goblet"]
}

var _panel: PanelContainer
var _routes: Chart
var _title: Label
var _danger: Label
var _landmark: Label
var _exit: Label
var _requirement: Label
var _specimens: HBoxContainer
var _preview_id := ""
var _launch_verb := ""
var _return_route := ""
var _tax_line: Label
var _arrears_warning: Label
var _deadline_icon: Control
var _balance: HBoxContainer
var _readiness: Label
var _buttons := {}
var _selected_route := ""
var _ticket: HBoxContainer
var _destination: Label
var _launch: Button

class LiftLever extends Control:
	var engaged := false
	var armed := false

	func _draw() -> void:
		var base := Vector2i(10,12)
		var grip := Vector2i(14,12) if engaged else Vector2i(5,4)
		var edge := InventorySkin.GOLD if armed else InventorySkin.MUTED
		draw_rect(Rect2(3,12,14,5),InventorySkin.INK)
		draw_rect(Rect2(4,13,12,2),InventorySkin.LINE)
		var steps := maxi(absi(grip.x-base.x),absi(grip.y-base.y))
		for step in range(steps+1):
			var at := Vector2(base).lerp(Vector2(grip),float(step)/steps).round()
			draw_rect(Rect2(at,Vector2(2,2)),edge)
		draw_rect(Rect2(Vector2(grip)-Vector2(2,2),Vector2(6,4)),InventorySkin.INK)
		draw_rect(Rect2(Vector2(grip)-Vector2(1,1),Vector2(4,2)),edge)


	func set_engaged(value: bool) -> void:
		engaged = value
		queue_redraw()

var _lever: LiftLever


func _ready() -> void:
	layer = 35
	hide()
	var shade := ColorRect.new()
	shade.color = Ledger.DIM
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = InventorySkin.panel()
	Ledger.surface(_panel,8,7)
	center.add_child(_panel)
	var body := InventorySkin.column(_panel,4)
	var head := InventorySkin.row(body,8)
	var heading := InventorySkin.heading(head,"lantern","竖井调度室")
	InventorySkin.menu_caption(heading)
	heading.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_readiness = InventorySkin.label(head,"",InventorySkin.SILVER)
	_readiness.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_readiness.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_readiness.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_readiness.mouse_filter = Control.MOUSE_FILTER_PASS
	_balance = InventorySkin.money_box(head)
	InventorySkin.action(head,"阵亡保全",_open_cover).name="CoverButton"
	InventorySkin.action(head,"战前配装",_open_loadout).tooltip_text = "查看三套预设、补购费用和配后可去的矿层"
	InventorySkin.close_button(head,close_modal,"返回庄园 · Esc")
	for child in head.get_children():
		if child is Button: Ledger.key(child)
	InventorySkin.rule(body)

	var map_row := InventorySkin.row(body,6)
	_routes=Chart.new()
	Ledger.pane(map_row,5,5).add_child(_routes)
	for id: String in RaidRoutes.ROUTES:
		var b := _routes.add_stop(id)
		_buttons[id]=b
		b.pressed.connect(_select_route.bind(id))
		b.focus_entered.connect(_preview.bind(id))
		b.mouse_entered.connect(_preview.bind(id))
		# A landmark and its plaque share a hit area. After keyboard focus moves,
		# moving between the two may not fire mouse_entered again.
		b.gui_input.connect(_hover_route.bind(id))
		b.mouse_exited.connect(_restore_preview.call_deferred)
		b.focus_exited.connect(_restore_if_outside.call_deferred)
	var party := Ledger.pane(map_row,7,5)
	party.custom_minimum_size.x = 190
	var center_col := InventorySkin.column(party,3)
	_build_dossier(center_col)
	Ledger.section(center_col,"同行契约")
	_company = InventorySkin.row(center_col,3)
	_company.alignment = BoxContainer.ALIGNMENT_CENTER
	_boon = InventorySkin.label(center_col,"",InventorySkin.HEADING)
	_boon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boon.max_lines_visible = 2
	_boon.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_boon.mouse_filter = Control.MOUSE_FILTER_PASS
	var provisions := Ledger.pane(_routes,6,4)
	provisions.position=Vector2(237,4)
	provisions.size=Vector2(159,74)
	_checks = InventorySkin.column(provisions,0)
	_checks.alignment = BoxContainer.ALIGNMENT_CENTER
	InventorySkin.rule(body)
	var bill := InventorySkin.row(body,4)
	bill.alignment=BoxContainer.ALIGNMENT_END
	_tax_line = InventorySkin.label(bill,"", InventorySkin.GOLD)
	var warning := InventorySkin.row(body,4)
	warning.hide()
	_deadline_icon = Control.new()
	_deadline_icon.custom_minimum_size = Vector2(12,12)
	_deadline_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_deadline_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warning.add_child(_deadline_icon)
	_deadline_icon.draw.connect(_draw_deadline)
	_arrears_warning = InventorySkin.label(warning,"",InventorySkin.DANGER)
	_arrears_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arrears_warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ticket = InventorySkin.row(body,8)
	_destination = InventorySkin.label(_ticket,"",InventorySkin.SILVER)
	_launch = InventorySkin.action(_ticket,"下矿",func(): _choose(_selected_route),true)
	Ledger.key(_launch,true)
	InventorySkin.menu_caption(_launch)
	_launch.custom_minimum_size = Vector2(136,24)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var face := _launch.get_theme_stylebox(state).duplicate() as StyleBoxTexture
		face.content_margin_left=26
		_launch.add_theme_stylebox_override(state,face)
	_launch.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_launch.focus_entered.connect(_show_booking)
	_launch.mouse_entered.connect(_show_booking)
	_launch.button_down.connect(_show_booking)
	_destination.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_destination.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_lever = LiftLever.new()
	_lever.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_launch.add_child(_lever)
	_lever.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_lever.offset_left = 4
	_lever.offset_top = -10
	_lever.offset_right = 24
	_lever.offset_bottom = 10
	_launch.button_down.connect(_lever.set_engaged.bind(true))
	_launch.button_up.connect(_lever.set_engaged.bind(false))


func _check_line(mark: String, caption: String, value: String, warn := false) -> void:
	var row := InventorySkin.row(_checks,5)
	row.name=mark
	var desc := InventorySkin.label(row,caption,InventorySkin.SILVER)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.clip_text = true
	InventorySkin.label(row,value,InventorySkin.DANGER if warn else InventorySkin.PAPER)


func _refresh_party() -> void:
	for host in [_company,_checks]:
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
	var active := GameState.active_partner_id
	var party := [] if active.is_empty() else [active]
	for id in GameState.girls_state:
		if id!=active and GameState.girls_state[id].get("status","") in ["settled","visiting"]:
			party.append(id)
	if FirstDay.stage() in ["briefing","rescue"]: party.clear()
	for id: String in party:
		if id.is_empty(): continue
		var data := ItemDB.get_girl(id)
		if data.is_empty(): continue
		var face := AtlasTexture.new()
		face.atlas = load(data.portrait)
		face.region = Rect2(0,0,128,128)
		var tile := Button.new()
		_company.add_child(tile)
		var w := 30 if party.size()>4 else 37
		tile.custom_minimum_size = Vector2(w,36)
		Ledger.key(tile,id==active)
		var icon := InventorySkin.picture(tile,face,Vector2(w-6,30))
		icon.position=Vector2(3,3)
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		tile.tooltip_text=Loc.t(data.name)+" · "+Loc.t(data.blessing_desc)
		tile.accessibility_name = tile.tooltip_text
		if id!=active and select_partner.is_valid():
			tile.pressed.connect(_change_partner.bind(id))
		else: tile.focus_mode=Control.FOCUS_NONE
	var pact := ItemDB.get_girl(active)
	if party.is_empty() and FirstDay.stage() not in ["briefing","rescue"]:
		_boon.text="—"
		_boon.tooltip_text=""
	else:
		if party.is_empty(): _boon.text=Loc.t("救援薇薇安")
		else:
			_boon.text = Loc.t(pact.get("name",""))+"\n"+Loc.t(pact.get("blessing_name","")).replace(" & "," · ")
			_boon.add_theme_font_size_override("font_size",9 if Loc.is_english() else 10)
		_boon.tooltip_text = "" if party.is_empty() else Loc.t(pact.get("blessing_desc",""))
	var rating := float(GameState.get_armor_protection().rating)
	_check_line("armor","综合防护","%.2f"%rating,rating<=0)
	var rounds := 0
	var types := {}
	var insured := 0
	var eligible := 0
	for slot in GameState.equip_slots:
		var it: ItemInstance = GameState.equip_slots[slot]
		if it == null: continue
		if it.cover_eligible():
			eligible+=1
			if it.insured or it.starter_cover: insured+=1
		if slot not in ["primary","secondary"]: continue
		for id in ItemDB.ammunition(it): types[id]=true
		rounds+=int(GameState.loaded_magazine(it).get("count",0))
	for id in types: rounds+=GameState.count_carried_item(id)
	_check_line("primary","弹药","—" if types.is_empty() else str(rounds),not types.is_empty() and rounds==0)
	var meds := 0
	for id in ItemDB.get_items_by_cat("consumable"):
		if int(ItemDB.get_item(id).get("heal",0))>0:
			meds+=GameState.count_carried_item(id)
	_check_line("bag","药品",str(meds),meds==0)
	var weight := GameState.get_total_weight_kg()
	var cap := GameState.get_max_carry_kg()
	_check_line("scale","随身负重","%.1f / %.0f kg"%[weight,cap],weight>cap)
	_check_line("safe","阵亡保全","%d / %d"%[insured,eligible])


func _change_partner(id: String) -> void:
	var result: Dictionary = select_partner.call(id)
	if not result.ok:
		_boon.text = result.msg
		_boon.tooltip_text = result.msg
		return
	_refresh_party()
	_buttons.get(_selected_route,_buttons.shallow).grab_focus()


func _build_dossier(body: VBoxContainer) -> void:
	body.custom_minimum_size.x=178
	var title := InventorySkin.row(body,6)
	_title=InventorySkin.label(title,"")
	InventorySkin.menu_caption(_title)
	_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_title.clip_text=true
	_danger=InventorySkin.label(title,"")
	_landmark=InventorySkin.label(body,"",InventorySkin.SILVER)
	_landmark.clip_text=true
	_city=InventorySkin.label(body,"",InventorySkin.GOLD)
	_city.clip_text=true
	InventorySkin.rule(body)
	body.add_theme_constant_override("separation",3)
	_specimens=InventorySkin.row(body,6)
	_specimens.alignment=BoxContainer.ALIGNMENT_CENTER
	_specimens.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for i in 4:
		var cell := PanelContainer.new()
		cell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		_specimens.add_child(cell)
		InventorySkin.picture(cell,null,Vector2(26,26))
	InventorySkin.rule(body)
	_requirement=InventorySkin.label(body,"",InventorySkin.SILVER)
	_requirement.clip_text=true
	_requirement.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_requirement.mouse_filter=Control.MOUSE_FILTER_PASS
	_exit=InventorySkin.label(body,"",InventorySkin.SILVER)
	_exit.custom_minimum_size=Vector2(160,28)
	_exit.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART


func _configure_navigation() -> void:
	# Keep vertical movement stable when a ticket is booked.
	var available := _buttons.values()
	for i in available.size():
		var b: Button=available[i]
		b.focus_neighbor_left=b.get_path_to(available[maxi(0,i-1)])
		b.focus_neighbor_top=NodePath()
		b.focus_neighbor_right=b.get_path_to(available[mini(i+1,available.size()-1)])
		b.focus_neighbor_bottom=b.get_path_to(available[mini(i+1,available.size()-1)])
		if i>0: b.focus_neighbor_top=b.get_path_to(available[i-1])


func _hover_route(event: InputEvent,id: String) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_preview(id)


func _show_booking() -> void:
	if not _selected_route.is_empty(): _preview(_selected_route)


func _restore_preview() -> void:
	if not visible: return
	for button: Button in _buttons.values():
		if button.is_hovered(): return
	_show_booking()


func _restore_if_outside() -> void:
	if not visible: return
	for b: Button in _buttons.values():
		if b.has_focus() or b.is_hovered(): return
	_show_booking()


func _preview(id: String) -> void:
	if id==_preview_id or not visible: return
	_preview_id=id
	var route: Dictionary=RaidRoutes.ROUTES[id]
	_routes.inspect(id)
	Ledger.settle(_title)
	_title.text=Loc.t(route.name)
	var preview_only:=not _selected_route.is_empty() and id!=_selected_route
	_title.tooltip_text=Loc.t(route.name)
	_title.add_theme_color_override("font_color",route.color)
	_danger.text=Loc.t("未解锁" if _buttons[id].disabled else ("预览" if preview_only else route.label))
	_danger.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_danger.custom_minimum_size.x=36
	var room := 172.-maxf(36,_danger.get_minimum_size().x)
	var px := 12
	while px>9 and _title.get_theme_font("font").get_string_size(_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>room: px-=1
	_title.add_theme_font_size_override("font_size",px)
	_danger.add_theme_color_override("font_color",route.color)
	_landmark.text=Loc.t(route.landmark)
	_city.visible=id=="crypt" and GameState.day>=6 and FirstDay.stage() in ["","done"]
	_city.text=Loc.t("沉钟旧城 · 今夜开放" if GameState.day%3==0 else "沉钟旧城 · 可能出现")
	_exit.text=Loc.t(route.exit)
	_requirement.text=Loc.t("无战备门槛") if route.requirement==0 else Loc.t("战备 %s 或付维护费" if id=="crypt" else "战备 %s")%GameState.format_money(route.requirement)
	_requirement.tooltip_text=_requirement.text
	var fare:=GameState.departure_quote(id)
	_requirement.visible=not fare.ok or int(fare.fee)>0
	if not fare.ok:
		_requirement.text=Loc.t("战备不足" if id=="abyss" else "维护费不足")
		if id=="abyss" and GameState.day<int(RaidRoutes.BOSS_OPEN_DAY.boss_warden):
			_requirement.text=Loc.t(fare.msg)
		_requirement.tooltip_text=Loc.t(fare.msg)
	if FirstDay.stage()=="rescue" and id!="shallow":
		_requirement.visible=true
		_requirement.text=Loc.t("先完成救援")
	_exit.add_theme_color_override("font_color",InventorySkin.DANGER if id=="abyss" else InventorySkin.SILVER)
	for i in 4:
		var item_id: String=FINDS[id][i]
		var cell := _specimens.get_child(i) as PanelContainer
		var icon := cell.get_child(0) as TextureRect
		var color: Color=ItemDB.get_rarity_info(ItemDB.get_item_rarity(item_id)).color
		cell.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.INK.lerp(color,.12),InventorySkin.LINE.lerp(color,.55),4,4))
		icon.texture=InventorySkin.item_preview(item_id)
		var item := ItemDB.get_item(item_id)
		cell.tooltip_text=Loc.t(item.name)+" · "+Loc.t(ItemDB.MineCollectibles.SOURCES[item.museum_source])
		cell.accessibility_name=cell.tooltip_text
	_specimens.tooltip_text=Loc.t(route.reward)


func _draw_deadline() -> void:
	_deadline_icon.draw_rect(Rect2(0,2,12,10),InventorySkin.DANGER,false,1)
	_deadline_icon.draw_rect(Rect2(0,2,12,2),InventorySkin.DANGER)
	for x in [2,8]:
		_deadline_icon.draw_rect(Rect2(x,0,2,3),InventorySkin.DANGER)
	_deadline_icon.draw_rect(Rect2(5,5,2,3),InventorySkin.DANGER)
	_deadline_icon.draw_rect(Rect2(5,9,2,1),InventorySkin.DANGER)


func open_modal(message := "") -> void:
	_selected_route = ""
	_ticket.show()
	_launch.disabled = true
	_launch.focus_neighbor_left=NodePath()
	_launch.focus_neighbor_top=NodePath()
	_lever.armed = false
	_lever.set_engaged(false)
	_destination.text = ""
	_launch_verb = "下矿"
	_launch.tooltip_text = "税款在下矿时结算，可先去二楼账房处理" if EstateBusiness.tax_due_today() else ""
	var pending_lot := bool(EstateBusiness.auction().get("active",false)) and FirstDay.stage() != "auction"
	if pending_lot: _launch.tooltip_text += "\n出发会结算当前拍品，流拍将扣费。"
	var closing := bool(GameState.business.get("foreclosure_armed", false)) and GameState.day == int(GameState.business.get("deadline", 0))
	_arrears_warning.visible = closing or pending_lot
	_arrears_warning.get_parent().visible = _arrears_warning.visible
	_deadline_icon.visible = closing
	_arrears_warning.add_theme_color_override("font_color",InventorySkin.DANGER if closing else InventorySkin.GOLD)
	if pending_lot: _arrears_warning.text = "出发会结算当前拍品，流拍将扣费。"
	if closing:
		_arrears_warning.text = Loc.t("今日是最后宽限日。欠税未清，翌日庄园将被查封。")
		if pending_lot:
			_arrears_warning.text = Loc.t("明日欠税查封 · 下矿结拍，流拍扣费")
		_launch.tooltip_text = _arrears_warning.text
		_launch_verb = "仍然下矿"
	_launch.text=Loc.t("请选择矿层")
	_refresh_party()
	_preview_id=""
	_routes.dispatch("")
	var value := RaidRoutes.readiness(GameState.equip_slots)
	_readiness.text = message if not message.is_empty() else "战备 %s" % GameState.format_money(value)
	_readiness.tooltip_text=message if not message.is_empty() else "战备按穿戴装备的估值合计，含词条与配件。损毁装备不计入。"
	_readiness.add_theme_color_override("font_color",InventorySkin.DANGER if not message.is_empty() else InventorySkin.SILVER)
	InventorySkin.set_money_box(_balance, GameState.gold)
	for id: String in _buttons:
		var fare := GameState.departure_quote(id)
		var button: Button = _buttons[id]
		button.text = ""
		if not fare.ok:
			if id=="abyss" and GameState.day>=int(RaidRoutes.BOSS_OPEN_DAY.boss_warden):
				button.text="−"+GameState.format_money(int(RaidRoutes.ROUTES[id].requirement)-RaidRoutes.readiness(GameState.equip_slots))
			elif id=="crypt":
				button.text="−"+GameState.format_money(int(fare.fee)-GameState.gold)
			else:
				button.text=Loc.t("第 %d 天"%int(RaidRoutes.BOSS_OPEN_DAY.boss_warden))
		elif int(fare.fee)>0: button.text=GameState.format_money(fare.fee)
		button.disabled = not fare.ok
		if FirstDay.stage() == "rescue" and id != "shallow":
			button.disabled = true
			button.text = Loc.t("救援")
		button.accessibility_name=Loc.t(RaidRoutes.ROUTES[id].name)+" · "+Loc.t("先完成救援" if FirstDay.stage()=="rescue" and id!="shallow" else fare.msg)
		button.tooltip_text=button.accessibility_name
		_routes.mark(button,false)
	_configure_navigation()
	show()
	_preview_tax(0)
	var prior := _return_route
	_return_route = ""
	if _buttons.has(prior):
		if not _buttons[prior].disabled:
			_select_route(prior)
			_launch.grab_focus()
			return
		_destination.text = _buttons[prior].text
	for button: Button in _buttons.values():
		if not button.disabled:
			button.grab_focus()
			_preview(str(button.name))
			break


func _preview_tax(fee: int) -> void:
	_tax_line.visible = EstateBusiness.tax_due_today()
	_tax_line.get_parent().visible=_tax_line.visible
	if not _tax_line.visible: return
	var balance := GameState.gold - fee - EstateBusiness.current_tax_target()
	_tax_line.add_theme_color_override("font_color",InventorySkin.SAFE if balance >= 0 else InventorySkin.DANGER)
	if EstateBusiness.auction().get("active",false):
		_tax_line.text = "落槌后结税 · 暂计 %s" % GameState.format_money(EstateBusiness.current_tax_target())
	elif balance >= 0:
		_tax_line.text = "缴税后余 %s" % GameState.format_money(balance)
	else:
		var key := EstateBusiness.seal_target()
		var seal := Loc.t("仓库") if key == "stash" else Loc.t(EstateBusiness.FACILITIES[key][0])
		_tax_line.text = "仍欠 %s · 暂封%s · 第%d天到期" % [GameState.format_money(-balance),seal,GameState.day+5]


func _select_route(id: String) -> void:
	if not visible or not _routes.visible or not _buttons.has(id) or _buttons[id].disabled: return
	if not GameState.departure_quote(id).ok:
		open_modal()
		return
	var changed := id != _selected_route
	_selected_route = id
	_preview_id = "" # Clear the preview marker even when booking the hovered stop.
	var route: Dictionary = RaidRoutes.ROUTES[id]
	var fee := int(GameState.departure_quote(id).fee)
	_preview_tax(fee)
	for key: String in _buttons:
		_routes.mark(_buttons[key],key==id)
	_routes.dispatch(id)
	_preview(id)
	_destination.text = GameState.format_money(fee) if fee else Loc.t("免费入井")
	if id=="shallow" and GameState.Finale.guild_cache_available():
		_destination.text = "浅层 · 井口右下有商会封蜡匣"
	elif id == "crypt" and fee > 0:
		var gap := int(route.requirement) - RaidRoutes.readiness(GameState.equip_slots)
		_destination.text = "维护费 %s · 再添 %s 战备可免" % [GameState.format_money(fee),GameState.format_money(gap)]
	elif FirstDay.stage() == "rescue" and EstateBusiness.tax_due_today():
		_destination.text = "先核对税单，再下浅层救援"
	elif GameState.Journal.tracking()!="":
		var task := GameState.Journal.tracking()
		var note := GameState.Journal.field_note()
		var title: String=note[0] if not note.is_empty() and not GameState.Journal.ready(task) else Loc.t("可领取")
		_destination.text="%s  ·  %s" % [Loc.t(route.name),title]
	elif GameState.seen_ending:
		_destination.text = GameState.Journey.tour_title()
	elif not GameState.Journey.target().is_empty():
		var goal := ItemDB.get_item(GameState.Journey.target())
		_destination.text = "%s · %s" % [goal.name,ItemDB.MineCollectibles.SOURCES[goal.museum_source]]
	# The lever always names the booked stop even while another is previewed.
	_launch.text=Loc.t(route.name)+" · "+Loc.t(_launch_verb)
	_launch.disabled = false
	_lever.armed = true
	_lever.queue_redraw()
	if changed: AudioManager.play_sfx("sfx_lift_selector",-5.0,0.02)
	_launch.focus_neighbor_top = _launch.get_path_to(_buttons[id])
	for button: Button in _buttons.values():
		button.focus_neighbor_right = button.get_path_to(_launch)
	_launch.focus_neighbor_left = _launch.get_path_to(_buttons[id])



func _open_cover() -> void:
	preload("res://scripts/ui/cover_dialog.gd").open(self,func():
		_return_route=_selected_route
		open_modal())


func _open_loadout() -> void:
	if not visible: return
	_return_route = _selected_route
	hide()
	loadout_requested.emit()


func _choose(id: String) -> void:
	if not visible or has_node("CoverDialog") or id!=_selected_route or not _buttons.has(id) or _buttons[id].disabled: return
	if not GameState.departure_quote(id).ok:
		open_modal()
		return
	AudioManager.play_sfx("sfx_lift_latch",-4.5,0.02)
	hide()
	chosen.emit(id)


func close_modal() -> void:
	if has_node("CoverDialog"):
		$CoverDialog.close_dialog()
		return
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
