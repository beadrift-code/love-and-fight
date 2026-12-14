class_name DepartureModal
extends CanvasLayer

signal closed
signal chosen(route: String)
signal loadout_requested

const Chart := preload("res://scripts/ui/shaft_chart.gd")
const VIEWS := preload("res://assets/sprites/backgrounds/subterranean.png")
const FINDS := {
	"shallow":["ore_copper","find_tram_punch","find_tea_strainer","find_pump_gauge"],
	"crypt":["ore_mithril","find_choir_fork","find_star_sextant","find_rook_seal"],
	"abyss":["ore_bloodstone","find_tide_clock","find_royal_orrery","find_rift_goblet"]
}

var _panel: PanelContainer
var _routes: Chart
var _view: TextureRect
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
	shade.color = Color(0.045,0.04,0.07,0.70)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = InventorySkin.panel()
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

	var map_row := InventorySkin.row(body,8)
	_routes=Chart.new()
	map_row.add_child(_routes)
	for id: String in RaidRoutes.ROUTES:
		var b := _routes.add_stop(id)
		_buttons[id]=b
		b.pressed.connect(_select_route.bind(id))
		b.focus_entered.connect(_preview.bind(id))
		b.mouse_entered.connect(_preview.bind(id))
		# A landmark and its plaque share a hit area. After keyboard focus moves,
		# moving between the two may not fire mouse_entered again.
		b.gui_input.connect(_hover_route.bind(id))
		b.mouse_exited.connect(_restore_preview)
	_build_dossier(map_row)
	InventorySkin.rule(body)
	_tax_line = InventorySkin.label(body,"", InventorySkin.GOLD)
	_arrears_warning = InventorySkin.label(body,"",InventorySkin.DANGER)
	_arrears_warning.hide()
	_ticket = InventorySkin.row(body,8)
	_destination = InventorySkin.heading(_ticket,"pickaxe","请选择矿层",InventorySkin.SILVER)
	_destination.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch = InventorySkin.action(_ticket,"下矿",func(): _choose(_selected_route),true)
	InventorySkin.menu_caption(_launch)
	_launch.custom_minimum_size = Vector2(136,24)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var face := _launch.get_theme_stylebox(state).duplicate() as StyleBoxTexture
		face.content_margin_left=26
		_launch.add_theme_stylebox_override(state,face)
	_launch.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_launch.focus_entered.connect(_restore_preview)
	_launch.mouse_entered.connect(_restore_preview)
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


func _build_dossier(parent: Control) -> void:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.WELL,InventorySkin.LINE,7,6))
	parent.add_child(plate)
	var body := InventorySkin.column(plate,4)
	body.custom_minimum_size.x=178
	var title := InventorySkin.row(body,6)
	_title=InventorySkin.label(title,"")
	InventorySkin.menu_caption(_title)
	_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_danger=InventorySkin.label(title,"")
	_view=InventorySkin.picture(body,null,Vector2(178,68))
	_landmark=InventorySkin.label(body,"",InventorySkin.SILVER)
	InventorySkin.rule(body)
	InventorySkin.label(body,"可能搜获",InventorySkin.MUTED)
	_specimens=InventorySkin.row(body,6)
	_specimens.alignment=BoxContainer.ALIGNMENT_CENTER
	_specimens.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for i in 4:
		var cell := PanelContainer.new()
		cell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		_specimens.add_child(cell)
		InventorySkin.picture(cell,null,Vector2(30,30))
	InventorySkin.rule(body)
	_requirement=InventorySkin.heading(body,"armor","",InventorySkin.SILVER)
	_exit=InventorySkin.heading(body,"lantern","")
	_exit.custom_minimum_size=Vector2(160,28)
	_exit.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART


func _configure_navigation() -> void:
	# Horizontal controls follow depth, independent of the side of the shaft.
	var available := _buttons.values()
	for i in available.size():
		var b: Button=available[i]
		b.focus_neighbor_left=b.get_path_to(available[maxi(0,i-1)])
		b.focus_neighbor_right=b.get_path_to(available[mini(i+1,available.size()-1)])
		b.focus_neighbor_bottom=b.get_path_to(available[mini(i+1,available.size()-1)])
		if i>0: b.focus_neighbor_top=b.get_path_to(available[i-1])


func _hover_route(event: InputEvent,id: String) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_preview(id)


func _restore_preview() -> void:
	if not visible: return
	var current := _selected_route
	for id: String in _buttons:
		if _buttons[id].has_focus() and not _launch.is_hovered(): current=id
	_preview(current if not current.is_empty() else "shallow")


func _preview(id: String) -> void:
	if id==_preview_id or not visible: return
	_preview_id=id
	_routes.preview=id
	_routes.queue_redraw()
	var route: Dictionary=RaidRoutes.ROUTES[id]
	var depth := RaidRoutes.ROUTES.keys().find(id)
	var art := AtlasTexture.new()
	art.atlas=VIEWS
	art.region=Rect2(0,depth*512+61,1024,390)
	art.filter_clip=true
	_view.texture=art
	_title.text=Loc.t(route.name)
	_title.add_theme_color_override("font_color",route.color)
	_danger.text=Loc.t(route.label)
	_danger.add_theme_color_override("font_color",route.color)
	_landmark.text=Loc.t(route.landmark)
	_exit.text=Loc.t(route.exit)
	_requirement.text=Loc.t("无战备门槛") if route.requirement==0 else Loc.t("战备 %s 或付维护费" if id=="crypt" else "战备 %s")%GameState.format_money(route.requirement)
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


func open_modal(message := "") -> void:
	_selected_route = ""
	_ticket.show()
	_launch.disabled = true
	_lever.armed = false
	_lever.set_engaged(false)
	_destination.text = "请选择矿层"
	_launch_verb = "下矿"
	_launch.tooltip_text = "税款在下矿时结算，可先去二楼账房处理" if EstateBusiness.tax_due_today() else ""
	var pending_lot := bool(EstateBusiness.auction().get("active",false)) and FirstDay.stage() != "auction"
	if pending_lot: _launch.tooltip_text += "\n出发会结算当前拍品，流拍将扣费。"
	var closing := bool(GameState.business.get("foreclosure_armed", false)) and GameState.day == int(GameState.business.get("deadline", 0))
	_arrears_warning.visible = closing or pending_lot
	if pending_lot: _arrears_warning.text = "出发会结算当前拍品，流拍将扣费。"
	if closing:
		_arrears_warning.text = "今日是最后宽限日。欠税未清，翌日庄园将被查封。"
		_launch_verb = "仍然下矿"
	_launch.text=Loc.t(_launch_verb)
	_panel.add_theme_stylebox_override("panel",InventorySkin.frame_style())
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
		button.text = fare.msg
		button.disabled = not fare.ok
		if FirstDay.stage() == "rescue" and id != "shallow":
			button.disabled = true
			button.text = "先完成救援"
		button.accessibility_name=Loc.t(RaidRoutes.ROUTES[id].name)+" · "+Loc.t(button.text)
		button.tooltip_text=Loc.t(button.text) if button.disabled else ""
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
	var route: Dictionary = RaidRoutes.ROUTES[id]
	var fee := int(GameState.departure_quote(id).fee)
	_preview_tax(fee)
	for key: String in _buttons:
		_routes.mark(_buttons[key],key==id)
	_routes.dispatch(id)
	_preview(id)
	_destination.text = "%s　·　%s" % [route.name,GameState.format_money(fee) + " 入井" if fee else "免入井费"]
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
		button.focus_neighbor_bottom = button.get_path_to(_launch)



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
