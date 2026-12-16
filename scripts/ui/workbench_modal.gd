class_name WorkbenchModal
extends CanvasLayer

const Ledger := preload("res://scripts/ui/style_c.gd")

const GearUI := preload("res://scripts/ui/gear_ui.gd")
## Equipment, commissions, trophies and raid supplies in the estate workshop.

signal closed
signal consign_requested(uid: int)
signal stories_requested(person: String)
signal ending_requested(key: String)
var _chosen_ending := ""
var current_tab := 0
var _loadout_id := "patrol"
var _kit_quote := {}
const BENCH_PAGES := [0,3,4]
const ESTATE_PAGES := [5,1,2]
var _switch_desk: Button
var _forge_nav: HBoxContainer
var _last_bench := 0
var _last_estate := 5
var _gear_uid := -1
var _last_forge_uid := -1
var _prior_traits := ""
var _old_grade := 1
var _old_roll: Array[Dictionary] = []
var _show_recipes := false
var _show_repairs := false
var _fitting := false
var _previous_rack := -1
const ForgeFinish := preload("res://scripts/ui/forge_finish.gd")
var _forge_mount: Control
var _result_tracks: ForgeFinish
var _strike := false
var _impact := 0.0
const TraitRow := preload("res://scripts/ui/gear_trait_row.gd")
const ArmorBadge := preload("res://scripts/ui/armor_marks.gd")
var _forge_changes := []
const REFORGE_HOLD := 0.55
var _reforge_button: Button
var _reforge_action: Callable
var _reforge_elapsed := 0.0
var _tab_btns: Array[Button] = []
var _panel: PanelContainer
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _restoration_flash := false
var _status_lbl: Label
var _forge_footer: VBoxContainer
var _transfer: WeaponTransferPanel
var _restock_button: Button
var _stock_delta := {}
var _stock_count: Label
var _stock_price: HBoxContainer
var _museum_filters_open := false
var _museum_page := 0
var _museum_collected_only := false
var _museum_rarity := 0
var _museum_depth := 0
var _museum_source := ""
const SalonData := preload("res://scripts/data/estate_salon.gd")
var _museum_quick := 0
var _museum_scroll := 0
var _museum_selected := ""
var _show_pedestals := false
var _reading_notes := false
var _journal_open := false
const Terrace := preload("res://scripts/ui/terrace_modal.gd")
var terrace: Terrace
var _from_estate := false
const Journal := preload("res://scripts/ui/estate_journal.gd")
var _facility_focus := ""
const TaxLedger := preload("res://scripts/ui/estate_ledger.gd")
var _direct_hall := false
const Desk := preload("res://scripts/ui/estate_desk.gd")
const SITE_ART := {
	"workshop": preload("res://assets/sprites/furniture/prop_workbench.png"),
	"winch": preload("res://assets/sprites/furniture/prop_elevator_cage.png"),
	"clock": preload("res://assets/sprites/items/inspection/find_founder_watch.png"),
	"cellar": preload("res://assets/sprites/furniture/furn_wine_cabinet.png"),
	"gate": preload("res://assets/sprites/furniture/prop_carriage.png"),
}
const MUSEUM_PAGE_SIZE := 6
var _balance_box: HBoxContainer


func _ready() -> void:
	Input.joy_connection_changed.connect(_controller_change)
	layer = 33
	hide()
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Ledger.DIM
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = GearUI.panel()
	root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -286
	_panel.offset_right = 286
	_panel.offset_top = -153
	_panel.offset_bottom = 153
	var body := InventorySkin.column(_panel, 5)
	var header := InventorySkin.row(body, 5)
	for title: String in ["锻造", "悬赏", "陈列", "补给", "配装", "领地"]:
		var tab := GearUI.action(header,title,open_tab.bind(_tab_btns.size()))
		tab.icon=InventorySkin.symbol(["pickaxe","scale","stash","bag","armor","lantern"][_tab_btns.size()])
		tab.add_theme_constant_override("h_separation",4)
		tab.clip_text = true
		tab.tooltip_text = title
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tab_btns.append(tab)
	for i in BENCH_PAGES+ESTATE_PAGES:
		header.move_child(_tab_btns[i],-1)
	_forge_nav = InventorySkin.row(header,3)
	header.move_child(_forge_nav,1)
	_forge_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch_desk = GearUI.action(header,"庄园事务",_change_desk)
	_switch_desk.custom_minimum_size.x=96
	_switch_desk.clip_text=true
	_switch_desk.add_theme_constant_override("h_separation",4)
	_balance_box = InventorySkin.money_box(header, GameState.gold)
	var close := GearUI.action(header, "×", close_modal)
	close.custom_minimum_size.x = 20
	close.tooltip_text = "关闭 · Esc"
	close.accessibility_name = "关闭工坊"
	GearUI.rule(body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_list_box = InventorySkin.column(_scroll, 4)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forge_footer = InventorySkin.column(body,2)
	_status_lbl = InventorySkin.label(body, "", InventorySkin.SAFE)
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_transfer = WeaponTransferPanel.new()
	root.add_child(_transfer)
	_transfer.applied.connect(func(message: String):
		_status_lbl.text = message
		_status_lbl.tooltip_text = message
		refresh_ui())


func _change_desk() -> void:
	if current_tab in BENCH_PAGES:
		_facility_focus = ""
		open_tab(_last_estate)
	else:
		open_tab(_last_bench)


func _active_pages() -> Array:
	return BENCH_PAGES if current_tab in BENCH_PAGES else ESTATE_PAGES


func open_tab(idx := 0) -> void:
	if has_node("CoverDialog") or has_node("SaleConfirmation"): return
	if terrace!=null: terrace.hide()
	_panel.show()
	_transfer.dismiss()
	_last_forge_uid = -1
	_show_recipes = false
	_show_repairs = false
	_fitting = false
	_chosen_ending = ""
	_journal_open = false
	_reading_notes = false
	current_tab = clampi(idx, 0, 5)
	if current_tab in BENCH_PAGES: _last_bench=current_tab
	else: _last_estate=current_tab
	_scroll.scroll_vertical = 0
	_status_lbl.text = ""
	show()
	refresh_ui()
	_tab_btns[current_tab].grab_focus()


func close_modal() -> void:
	if has_node("SaleConfirmation"): $SaleConfirmation._finish(false)
	if has_node("CoverDialog"): $CoverDialog.close_dialog()
	if terrace!=null: terrace.hide()
	_cancel_reforge()
	_transfer.dismiss()
	hide()
	closed.emit()


func open_terrace(from_estate := false, direct := false) -> void:
	_from_estate=from_estate
	_direct_hall=direct and Terrace.Hall.Salon.unlocked()
	if terrace==null:
		terrace=Terrace.new()
		_panel.get_parent().add_child(terrace)
		terrace.hall.wing.consign_requested.connect(func(uid: int):
			close_modal()
			consign_requested.emit(uid))
		terrace.dismissed.connect(func():
			if _from_estate:
				open_tab(5)
				var button := _list_box.find_child("HallLink" if _direct_hall else "TerraceLink",true,false) as Button
				if button: button.grab_focus()
			else: close_modal())
	_panel.hide()
	show()
	terrace.enter(_direct_hall)


func open_facility(key: String) -> void:
	var restore := visible and current_tab==5
	if restore and key!=_facility_focus: AudioManager.play_sfx("sfx_page",-11.0,.02,100)
	_facility_focus = key
	open_tab(5)
	if restore:
		var link := _list_box.find_child("Estate_"+key,true,false) as Button
		if link: link.grab_focus()


func open_gallery() -> void:
	_show_pedestals = true
	_museum_selected = ""
	open_tab(2)


func refresh_ui() -> void:
	_cancel_reforge()
	_forge_mount = null
	_result_tracks = null
	_impact = 0
	var focus := get_viewport().gui_get_focus_owner()
	var restore := focus != null and (_forge_nav.is_ancestor_of(focus) or _list_box.is_ancestor_of(focus) or _forge_footer.is_ancestor_of(focus))
	var action_id: String = focus.get_meta("bench_action", "") if restore else ""
	_list_box.size_flags_vertical = Control.SIZE_FILL
	_forge_footer.hide()
	_forge_nav.visible = current_tab==0
	for section in [_list_box,_forge_footer,_forge_nav]:
		for n in section.get_children():
			section.remove_child(n)
			n.queue_free()
	Ledger.surface(_panel,8,7)
	_panel.offset_left = -312 if current_tab==0 else -286
	_panel.offset_right = -_panel.offset_left
	Ledger.nav(_switch_desk,false)
	_panel.offset_top = -166
	_panel.offset_bottom = 166
	InventorySkin.set_money_box(_balance_box, GameState.gold)
	var workshop := current_tab in BENCH_PAGES
	_switch_desk.text = "庄园事务" if workshop else "返回工坊"
	_switch_desk.icon = InventorySkin.symbol("lantern" if workshop else "pickaxe")
	_switch_desk.tooltip_text = "Y · " + Loc.t(_switch_desk.text)
	_switch_desk.accessibility_name = _switch_desk.text
	if current_tab==0: _switch_desk.text=""
	_switch_desk.custom_minimum_size.x=26 if current_tab==0 else 96
	for i in _tab_btns.size():
		_tab_btns[i].visible = i in _active_pages()
		var tab := _tab_btns[i]
		var short := current_tab==0
		tab.text = "" if short and i!=0 else Loc.t(tab.tooltip_text)
		tab.accessibility_name=tab.tooltip_text
		tab.size_flags_horizontal = Control.SIZE_FILL if short else Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2((64 if i==0 else 26) if short else 53,24)
		Ledger.nav(tab,i==current_tab and not short)
	match current_tab:
		0: _forge()
		1: _bounties()
		2: _trophies()
		3: _restock()
		4: _loadouts()
		5: _estate()
	if restore:
		for button: BaseButton in _forge_nav.find_children("*","BaseButton",true,false) + _list_box.find_children("*", "BaseButton", true, false) + _forge_footer.find_children("*", "BaseButton", true, false):
			if not action_id.is_empty() and button.get_meta("bench_action", "") == action_id and not button.disabled:
				button.grab_focus()
				return
		if current_tab==0 and _fitting:
			_forge_nav.find_child("FittingPage",true,false).grab_focus()
			return
		_tab_btns[current_tab].grab_focus()


func _card(parent: Control) -> PanelContainer:
	return GearUI.inset(parent,5,3)


func _result(res: Dictionary, sound: String) -> void:
	UiFeedback.result(_status_lbl, res.get("ok", false), sound)
	_status_lbl.add_theme_color_override("font_color", InventorySkin.SAFE if res.get("ok", false) else InventorySkin.DANGER)
	_status_lbl.text = str(res.get("msg", ""))
	_status_lbl.tooltip_text = _status_lbl.text
	refresh_ui()


func _ingredient(row: Control, id: String, qty: int) -> void:
	var have := GameState.count_all_owned(id)
	InventorySkin.picture(row, InventorySkin.item_icon(id), Vector2(16,16), "%s　%d / %d" % [ItemDB.get_item(id).name, have, qty])
	InventorySkin.label(row, "%d/%d" % [have,qty], InventorySkin.SILVER if have >= qty else InventorySkin.DANGER)


func _forge() -> void:
	var gear_list := GameState.owned_gear()
	var head := _forge_nav
	var compatible: Array[ItemInstance] = []
	for gear in gear_list:
		if not GearCraft.sockets_for(ItemDB.get_item(gear.def_id)).is_empty():
			compatible.append(gear)
	if compatible.is_empty(): _fitting = false
	var mode := 2 if _show_repairs else (3 if _show_recipes or gear_list.is_empty() else (1 if _fitting else 0))
	var titles := ["重铸","配件","修补","配方"]
	for i in titles.size():
		var page := GearUI.action(head,titles[i],_forge_page.bind(i==3,i==2,i==1))
		page.name = ["ReforgePage","FittingPage","RepairPage","RecipePage"][i]
		page.set_meta("bench_action",str(page.name))
		page.custom_minimum_size.x = 48
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.clip_text = true
		page.tooltip_text = titles[i]
		page.disabled = (i==0 and gear_list.is_empty()) or (i==1 and compatible.is_empty())
		if page.disabled and i==1: page.tooltip_text = "没有可装配的装备"
		Ledger.nav(page,i==mode)
	if mode==2:
		_armor_bench(_list_box)
		return
	if mode==3:
		_recipes()
		return
	if _fitting:
		if not compatible.any(func(g):return g.uid==_gear_uid): _previous_rack=_gear_uid
		gear_list = compatible
	elif _previous_rack!=-1:
		_gear_uid=_previous_rack
		_previous_rack=-1
	var current: ItemInstance = gear_list[0]
	for gear in gear_list:
		if gear.uid==_gear_uid: current=gear
	_gear_uid=current.uid

	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_forge_gear(current,gear_list)


func _forge_page(recipes: bool, repair := false, fitting := false) -> void:
	if [_show_recipes,_show_repairs,_fitting]!=[recipes,repair,fitting]:
		AudioManager.play_sfx("sfx_page",-12.0,.025,100)
	_fitting = fitting
	_last_forge_uid = -1
	_show_repairs = repair
	_show_recipes = recipes
	_scroll.scroll_vertical = 0
	_status_lbl.text = ""
	refresh_ui()


func _recipes() -> void:
	var ready: Array[String] = []
	var other: Array[String] = []
	for id: String in GameState.ORE_RECIPES:
		var ingredients: Dictionary = GameState.ORE_RECIPES[id].ores
		if GameState.missing_material(ingredients).is_empty(): ready.append(id)
		elif not id.begins_with("recover_") or GameState.count_all_owned(ingredients.keys()[0]) > 0: other.append(id)
	for id: String in ready + other:
		var recipe: Dictionary = GameState.ORE_RECIPES[id]
		var row := InventorySkin.row(_card(_list_box),6)
		InventorySkin.picture(row,InventorySkin.item_preview(recipe.out),Vector2(38,30))
		var title := InventorySkin.label(row,"%s ×%d" % [ItemDB.get_item(recipe.out).name,recipe.qty])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ore: String in recipe.ores: _ingredient(row,ore,recipe.ores[ore])
		var craft := GearUI.action(row,"制作",func(): _result(GameState.craft_supply_from_ores(id),"sfx_forge"),true)
		craft.set_meta("bench_action","craft/"+id)
		craft.disabled = not GameState.missing_material(recipe.ores).is_empty()
		craft.tooltip_text = GameState.missing_material(recipe.ores) if craft.disabled else ItemDB.get_item(recipe.out).name
		craft.custom_minimum_size.x = 54


func _forge_gear(item: ItemInstance, gear_list: Array[ItemInstance]) -> void:
	var data := ItemDB.get_item(item.def_id)
	var slots := GearCraft.sockets_for(data)
	var result := _last_forge_uid==item.uid
	var top := InventorySkin.row(_list_box,6)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rail := ScrollContainer.new()
	rail.name = "GearRack"
	rail.custom_minimum_size = Vector2(136,72)
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.follow_focus = true
	top.add_child(rail)
	var rack := InventorySkin.column(rail,2)
	rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for gear in gear_list:
		var entry := Button.new()
		entry.icon = InventorySkin.item_icon(gear.def_id)
		entry.add_theme_constant_override("icon_max_width",18)
		entry.clip_text = true
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.text = ItemDB.get_item(gear.def_id).name
		entry.tooltip_text = GameState.gear_location(gear) + " · " + entry.text
		entry.set_meta("bench_action","rack/%d"%gear.uid)
		entry.custom_minimum_size.y = 23
		rack.add_child(entry)
		Ledger.nav(entry,gear.uid==item.uid,true)
		if gear.uid==item.uid:
			rail.ensure_control_visible.call_deferred(entry)
		entry.pressed.connect(func():
			_gear_uid = gear.uid
			_previous_rack=-1
			_last_forge_uid = -1
			_forge_page(false,false,_fitting))
	var art := Control.new()
	art.custom_minimum_size = Vector2(198,74 if result else 126)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture_filter = preload("res://scripts/ui/item_showcase.gd").sampling(InventorySkin.item_preview(item.def_id))
	top.add_child(art)
	_forge_mount = art
	Ledger.settle(art)
	art.draw.connect(func():
		var tint: Color = ItemDB.get_rarity_info(item.quality).color
		ForgeFinish.draw_mount(art,InventorySkin.item_preview(item.def_id),tint,_reforge_elapsed/REFORGE_HOLD,_impact))
	var detail := InventorySkin.column(Ledger.pane(top,8,5),2)
	detail.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var identity := InventorySkin.row(detail,6)
	var color: Color = ItemDB.get_rarity_info(item.quality).color
	var name_label := InventorySkin.label(identity,data.name,color)
	InventorySkin.menu_caption(name_label)
	name_label.mouse_filter=Control.MOUSE_FILTER_PASS
	name_label.tooltip_text=GameState.gear_location(item)+" · "+data.name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _fitting and not item.sockets.is_empty():
		art.mouse_filter = Control.MOUSE_FILTER_STOP
		art.tooltip_text = "右键拆下全部配件，送入仓库"
		art.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
				_result(GameState.strip_parts(item,GameState.stash),"sfx_fit"))
		GearUI.action(identity,"移装配件",_transfer.open_for.bind(item,true))
		GearUI.action(identity,"拆下全部",func(): _result(GameState.strip_parts(item,GameState.stash),"sfx_fit"))
	elif data.has("cut"):
		ArmorBadge.badge(identity,data.cut)
		InventorySkin.label(identity,ArmorBagsCatalog.CUT_NAMES[data.cut],GearUI.SOFT)
		ArmorBadge.badge(identity,data.trait)
		InventorySkin.label(identity,ArmorBagsCatalog.TRAITS[data.trait],ArmorBadge.color(data.trait))
	GearUI.rule(detail)
	if not slots.is_empty():
		var combat := item.combat_definition()
		var readout := InventorySkin.row(detail,5)
		InventorySkin.picture(readout,InventorySkin.symbol("primary"),Vector2(12,12),"伤害")
		InventorySkin.label(readout,str(combat.damage),GearUI.WHITE)
		InventorySkin.picture(readout,CombatMarks.texture(&"shatter"),Vector2(12,12),"穿甲")
		InventorySkin.label(readout,str(combat.get("pen_level",1)),GearUI.WHITE)
		InventorySkin.picture(readout,CombatMarks.texture(&"crit"),Vector2(12,12),"暴击")
		InventorySkin.label(readout,"%d%%" % roundi(100*float(combat.get("crit_chance",0.12))),GearUI.WHITE)
		GearUI.spring(readout)
		if _fitting: InventorySkin.label(readout,"插槽 %d/%d" % [item.sockets.size(),slots.size()],GearUI.SOFT)
	if item.affixes.is_empty():
		InventorySkin.label(detail,"素坯 · 尚无词条",GearUI.QUIET)
	for a in item.affixes:
		TraitRow.add_to(detail,a,item.quality)
		detail.get_child(-1).add_to_group("reroll_risk")
	if result:
		_show_result(item,not slots.is_empty())
		if _strike and not AudioManager.reduce_flash:
			_impact = 1.0
			art.create_tween().tween_method(func(value: float):
				if art==_forge_mount:
					_impact = value
					art.queue_redraw(),1.0,0.0,.53)
		_strike = false
	elif _fitting:
		var mounts := InventorySkin.row(_list_box,6)
		mounts.custom_minimum_size.y = 67
		for slot: String in slots: _forge_socket(mounts,item,slot)
		return
	elif slots.is_empty():
		GearUI.spring(detail,true)
		var condition := InventorySkin.row(detail)
		InventorySkin.label(condition,"防护",GearUI.SOFT)
		InventorySkin.label(condition,str(data.armor_class) if item.durability>0 else "破损",GearUI.GOLD if item.durability>0 else GearUI.LOSS)
		GearUI.spring(condition)
		InventorySkin.label(condition,"耐久   %d / %d" % [item.durability,item.get_max_durability()],GearUI.SOFT)
		var bar := GearUI.meter(detail,GearUI.MINT)
		bar.value = 100.0*item.durability/maxf(1.0,item.get_max_durability())
		if item.durability<=0:
			InventorySkin.label(detail,"破损 · 修复后生效",GearUI.LOSS)
		elif data.cat=="armor":
			InventorySkin.label(detail,ArmorBagsCatalog.TRAIT_NOTES[data.trait],GearUI.GOLD)
			InventorySkin.label(detail,ArmorBagsCatalog.CUT_NOTES[data.cut],GearUI.SOFT)
	var forecast: VBoxContainer
	if not result and not slots.is_empty():
		GearUI.spring(detail,true)
		GearUI.rule(detail)
		forecast=InventorySkin.column(detail,5)
	_reforge_choices(item,forecast)


func _show_result(item: ItemInstance, can_fit: bool) -> void:
	var body := InventorySkin.column(Ledger.pane(_list_box,6,3),2)
	_result_tracks = ForgeFinish.new()
	body.add_child(_result_tracks)
	_result_tracks.setup(_old_roll,item.affixes,_old_grade,item.quality,_strike)
	_result_tracks.accessibility_description = _prior_traits
	var bottom := InventorySkin.row(body,4)
	var changes := HFlowContainer.new()
	changes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	changes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	changes.add_theme_constant_override("h_separation",9)
	changes.add_theme_constant_override("v_separation",2)
	bottom.add_child(changes)
	for change in _forge_changes:
		var diff := InventorySkin.label(changes,change.text,GearUI.MINT if change.improved else GearUI.LOSS)
		diff.add_theme_font_size_override("font_size",11)
		diff.accessibility_name = Loc.t("提升" if change.improved else "减益") + " " + change.text
		diff.tooltip_text = diff.accessibility_name
		diff.mouse_filter = Control.MOUSE_FILTER_PASS
	var resume := GearUI.action(bottom,"查看插槽" if can_fit else "返回装备",func():
		_last_forge_uid = -1
		_forge_page(false,false,can_fit))
	resume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resume.set_meta("bench_action","FittingPage" if can_fit else "ReforgePage")


func _reforge_choices(item: ItemInstance, forecast: VBoxContainer) -> void:
	_forge_footer.show()
	var title := InventorySkin.row(_forge_footer)
	InventorySkin.label(title,"按住重铸 · 替换全部词条",GearUI.GOLD)
	var saved := GameState.Journal.perk("smith")*4
	if GameState.Journal.smith_final_blow():
		InventorySkin.label(title,"这次普通重铸免工费",GearUI.MINT)
	elif saved>0:
		InventorySkin.label(title,Loc.t("巴林减免 %d\ued03")%saved,GearUI.MINT)
	GearUI.spring(title)
	if item.quality>=3: InventorySkin.label(title,"普通可能降品 · 精炼保品",GearUI.LOSS)
	var options := InventorySkin.row(_forge_footer,6)
	var primary_available := true
	for master: bool in [false,true]:
		var choice := Ledger.pane(options,7,5)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := InventorySkin.column(choice,4)
		var row := InventorySkin.row(content,6)
		var ore := GameState.reforge_material(master)
		var cost := GameState.reforge_cost(item,master)
		var btn := GearUI.action(row,"精炼重铸" if master else "普通重铸",Callable(),true)
		btn.custom_minimum_size = Vector2(84,22)
		InventorySkin.menu_caption(btn)
		btn.set_meta("bench_action","reforge/%d/%s" % [item.uid,master])
		btn.tooltip_text = "按住确认。替换本件全部词条，保留配件与耐久比例"
		btn.button_down.connect(_arm_reforge.bind(btn,_reforge.bind(item,master)))
		btn.button_up.connect(_cancel_reforge_button.bind(btn))
		btn.focus_exited.connect(_cancel_reforge_button.bind(btn))
		btn.mouse_exited.connect(func():
			if not UiFeedback.navigating: _cancel_reforge_button(btn))
		btn.draw.connect(func():
			if _reforge_button != btn: return
			var width := floorf((btn.size.x-4.0)*_reforge_elapsed/REFORGE_HOLD)
			btn.draw_rect(Rect2(2,btn.size.y-5,width,3),GearUI.BRONZE)
			btn.draw_rect(Rect2(2,btn.size.y-5,width,1),GearUI.GOLD)
			btn.draw_rect(Rect2(1+width,btn.size.y-6,2,5),GearUI.WHITE))
		var missing := GameState.count_all_owned(ore)<1
		InventorySkin.picture(row,InventorySkin.item_icon(ore),Vector2(19,19),ItemDB.get_item(ore).name)
		InventorySkin.label(row,"%d/1"%GameState.count_all_owned(ore),GearUI.LOSS if missing else GearUI.SOFT)
		GearUI.spring(row)
		if cost==0:
			InventorySkin.label(row,"免工费",GearUI.MINT)
		else:
			var price := InventorySkin.money_box(row,cost)
			if GameState.gold<cost: price.modulate = GearUI.LOSS
		btn.disabled = GameState.gold<cost or missing
		Ledger.key(btn,primary_available and not btn.disabled)
		if not btn.disabled: primary_available = false
		if btn.disabled: btn.tooltip_text = "缺少 " + str(ItemDB.get_item(ore).name) if missing else "钱币不足"
		var warning := EstateBusiness.development_warning(cost) if not btn.disabled else ""
		if not warning.is_empty(): btn.tooltip_text += "\n"+warning
		btn.accessibility_name = btn.text + " · " + btn.tooltip_text + " · " + GameState.format_money(cost)
		var odds: Control
		if forecast:
			var line := InventorySkin.row(forecast,4)
			InventorySkin.picture(line,InventorySkin.item_icon(ore),Vector2(16,16),btn.text)
			var tracks := InventorySkin.column(line,0)
			tracks.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			_odds(tracks,master,item.quality)
			odds=line
		else:
			_odds(content,master,item.quality)
			odds=content.get_child(-1) as Control
		var focus_odds := func():
			odds.modulate.a=1.0 if btn.has_focus() or btn.is_hovered() else (.48 if btn.disabled else .76)
		for event: Signal in [btn.focus_entered,btn.focus_exited,btn.mouse_entered,btn.mouse_exited]:
			event.connect(focus_odds)
		focus_odds.call()
		if not warning.is_empty(): InventorySkin.label(content,warning,GearUI.LOSS)


func _odds(content: Control, master: bool, original: int) -> void:
	var strip := InventorySkin.row(content,2)
	var chances := [26,60,14] if master else [55,37,8]
	var first := 3 if master else 2
	if master and original>=5:
		first = original
		chances = [100]
	elif master and original==4:
		first = 4
		chances = [86,14]
	for i in chances.size():
		var grade := i + first
		var tint: Color = ItemDB.get_rarity_info(grade).color
		var group := InventorySkin.row(strip,4)
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var meter := GearUI.meter(group,tint)
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.value = chances[i]
		var label := InventorySkin.label(group,"%d%%" % chances[i],tint)
		label.custom_minimum_size.x = 26
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.tooltip_text = ItemDB.grade_name(grade,"weapon") + "   " + label.text


func _arm_reforge(button: Button, action: Callable) -> void:
	if _reforge_button == button or button.disabled: return
	_reforge_button = button
	_reforge_action = action
	for mark in get_tree().get_nodes_in_group("reroll_risk"):
		if _list_box.is_ancestor_of(mark): mark.modulate=GearUI.LOSS
	_reforge_elapsed = 0.0
	button.queue_redraw()


func _cancel_reforge_button(button: Button) -> void:
	if _reforge_button == button: _cancel_reforge()


func _cancel_reforge() -> void:
	if is_instance_valid(_reforge_button):
		_reforge_button.queue_redraw()
		if is_inside_tree():
			for mark in get_tree().get_nodes_in_group("reroll_risk"):
				if _list_box.is_ancestor_of(mark): mark.modulate=Color.WHITE
	_reforge_button = null
	_reforge_action = Callable()
	_reforge_elapsed = 0.0
	if is_instance_valid(_forge_mount): _forge_mount.queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_reforge_button): return
	if not visible or _reforge_button.disabled or not _reforge_button.is_visible_in_tree():
		_cancel_reforge()
		return
	_reforge_elapsed = minf(REFORGE_HOLD,_reforge_elapsed+delta)
	if is_instance_valid(_forge_mount): _forge_mount.queue_redraw()
	_reforge_button.queue_redraw()
	if _reforge_elapsed < REFORGE_HOLD: return
	var commit := _reforge_action
	_cancel_reforge()
	commit.call()


func _controller_change(_device: int, connected: bool) -> void:
	if not connected: _cancel_reforge()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]: _cancel_reforge()


func _reforge_stats(item: ItemInstance) -> Dictionary:
	var stats := {"耐久上限":roundi(item.get_max_durability()), "重量（kg）":snappedf(item.get_weight_kg(),0.01)}
	if ItemDB.get_item(item.def_id).cat == "weapon":
		var combat := item.combat_definition()
		stats["伤害"] = int(combat.damage)
		stats["穿甲"] = int(combat.get("pen_level",1))
		stats["削甲强度"] = snappedf(float(combat.get("armor_dmg",10)),0.1)
		stats["暴击率（%）"] = roundi(float(combat.get("crit_chance",0.12))*100)
		stats["攻击间隔（秒）"] = snappedf(float(combat.get("cooldown",0.35)),0.01)
		stats["装填速度加成（%）"] = item.bonus("quick")
		stats["声程"] = roundi(combat.get("noise",52))
	else:
		stats["生命上限加成"] = item.bonus("vigor")
		stats["减伤加成（%）"] = item.bonus("padding")
		stats["移速加成（%）"] = item.bonus("stride")
	return stats


func _reforge(item: ItemInstance, master: bool) -> void:
	var prior := _reforge_stats(item)
	var old_grade := item.quality
	var old_roll := item.affixes.duplicate(true)
	var result := GameState.reforge_gear(item,master)
	if result.ok:
		_last_forge_uid = item.uid
		_old_grade = old_grade
		_old_roll = old_roll
		_prior_traits = "素坯" if old_roll.is_empty() else "　·　".join(old_roll.map(func(a): return GearCraft.affix_text(a,old_grade)))
		_strike = true
		_forge_changes.clear()
		var after := _reforge_stats(item)
		for stat: String in prior:
			if is_equal_approx(float(prior[stat]),float(after[stat])): continue
			var increased: bool = after[stat] > prior[stat]
			var lower_is_better := stat in ["重量（kg）","攻击间隔（秒）","声程"]
			# The sign always means better/worse. The pair carries the raw direction.
			var better := increased != lower_is_better
			_forge_changes.append({"text":"%s %s  %s → %s" % ["+" if better else "−",Loc.t(stat),prior[stat],after[stat]],
				"improved":better})
	else:
		_last_forge_uid = -1
		_strike = false
	_result(result,"sfx_reforge")

func _forge_socket(body: Control, gear: ItemInstance, slot: String) -> void:
	var mount := Ledger.pane(body,5,3)
	mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := InventorySkin.column(mount,2)
	var head := InventorySkin.row(col,4)
	var title := InventorySkin.label(head,GearCraft.SLOT_NAMES[slot],InventorySkin.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var contents := InventorySkin.row(col,3)
	if gear.sockets.has(slot):
		var id: String = gear.sockets[slot].def_id
		var def := ItemDB.get_item(id)
		InventorySkin.picture(contents,InventorySkin.item_icon(id),Vector2(26,26),def.desc)
		var name_label := InventorySkin.label(contents,def.name,ItemDB.get_item_color(id))
		name_label.tooltip_text = def.desc
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		InventorySkin.label(col,def.desc,InventorySkin.SAFE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var remove := GearUI.action(head,"拆下",func(): _result(GameState.strip_parts(gear,GameState.stash,slot),"sfx_fit"))
		remove.set_meta("bench_action","slot/"+slot)
		return
	var choices := []
	for grid: GridInventory in GameState.owned_grids():
		for part in grid.items:
			if part.searched and ItemDB.get_item(part.def_id).get("slot","") == slot:
				choices.append([grid,part])
	if choices.is_empty():
		for part_id: String in GearCraft.PARTS:
			if GearCraft.PARTS[part_id][1] == slot:
				var silhouette := InventorySkin.picture(contents,InventorySkin.item_icon(part_id),Vector2(22,22))
				silhouette.self_modulate = Color(0.46,0.43,0.52,0.65)
				break
		var hint := InventorySkin.label(contents,"空槽",InventorySkin.MUTED)
		hint.mouse_filter = Control.MOUSE_FILTER_PASS
		hint.tooltip_text = "对应配件可在矿井军械箱中找到"
		return
	var picker := OptionButton.new()
	GearUI.style_key(picker)
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.accessibility_name = GearCraft.SLOT_NAMES[slot]
	picker.add_theme_constant_override("icon_max_width",19)
	contents.add_child(picker)
	for pair: Array in choices:
		var part: ItemInstance = pair[1]
		var def := ItemDB.get_item(part.def_id)
		picker.add_icon_item(InventorySkin.item_icon(part.def_id),def.name)
		picker.get_popup().set_item_tooltip(picker.item_count-1,def.desc)
	var effect := InventorySkin.label(col,"",InventorySkin.SAFE)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var preview := func(index: int):
		var candidate: ItemInstance = choices[index][1]
		Ledger.settle(effect)
		effect.text = Loc.t(_fitting_preview(gear,slot,candidate)).replace("\n","    ")
	picker.item_selected.connect(preview)
	preview.call(0)
	var install := GearUI.action(head,"装入",func():
		var choice: Array = choices[picker.selected]
		_result(GameState.fit_part(gear,choice[1],choice[0]),"sfx_fit"))
	install.set_meta("bench_action","slot/"+slot)



func _fitting_preview(gear: ItemInstance, slot: String, part: ItemInstance) -> String:
	var fitted := ItemInstance.new()
	fitted.def_id = gear.def_id
	fitted.affixes = gear.affixes
	fitted.sockets = gear.sockets.duplicate()
	fitted.sockets[slot] = part.to_dict()
	var prior := gear.combat_definition()
	var after := fitted.combat_definition()
	var stats: Dictionary = GearCraft.PARTS[part.def_id][6]
	var detail: String = ItemDB.get_item(part.def_id).desc
	if stats.has("mag"): return detail+"\n%d → %d 发" % [gear.magazine_capacity(),fitted.magazine_capacity()]
	if stats.has("pen"): return detail+"\n穿甲 %d → %d" % [prior.pen_level,after.pen_level]
	if stats.has("speed"): return detail+"\n%.2f → %.2f 秒" % [prior.get("cooldown",0.35),after.cooldown]
	if stats.has("crit"): return detail+"\n暴击 %d%% → %d%%" % [roundi(prior.get("crit_chance",0.12)*100),roundi(after.crit_chance*100)]
	if stats.has("quiet"): return detail+"\n声程 %d → %d" % [roundi(prior.get("noise",52)),roundi(after.noise)]
	return detail

func _review_bounty(index: int,order: Dictionary) -> void:
	var claim := func(_receipt):
		if index>=GameState.active_quests.size() or not is_same(GameState.active_quests[index],order) or order.claimed: return
		_result(GameState.claim_quest_reward(index),"sfx_bell")
	if order.qtype=="delivery":
		preload("res://scripts/ui/sale_confirmation.gd").delivery(self,order,claim)
	else: claim.call({})


func _bounties() -> void:
	for i in GameState.active_quests.size():
		var q: Dictionary = GameState.active_quests[i]
		var amount := GameState.quest_progress(q)
		var done: bool = amount >= q.target
		var delivery: bool = q.qtype == "delivery"
		var row := InventorySkin.row(_card(_list_box), 8)
		if GameState.Journal.tracking()=="bounty"+str(i): InventorySkin.picture(row,InventorySkin.symbol("lantern"),Vector2(12,12))
		var portrait := AtlasTexture.new()
		portrait.atlas = preload("res://assets/sprites/portraits/market_merchants.png")
		var side := portrait.atlas.get_height()
		portrait.region = Rect2(int(ShopModal.STORES[q.merchant][2])*side,0,side,side)
		InventorySkin.picture(row, portrait, Vector2(56,56), ShopModal.STORES[q.merchant][0])
		if delivery:
			var requested := ItemDB.get_item(q.item)
			InventorySkin.picture(row, InventorySkin.item_icon(q.item), Vector2(27,27), "%s · %s" % [requested.name, requested.source])
		var progress := InventorySkin.column(row, 6)
		progress.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nameplate := InventorySkin.label(progress,q.title,InventorySkin.GOLD)
		InventorySkin.menu_caption(nameplate)
		nameplate.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		nameplate.tooltip_text=q.title
		nameplate.mouse_filter=Control.MOUSE_FILTER_PASS
		var lower := InventorySkin.row(progress)
		var bar := GearUI.meter(lower,GearUI.MINT if done else GearUI.GOLD)
		bar.custom_minimum_size = Vector2(132,5)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = q.target
		bar.value = amount
		InventorySkin.label(lower,"%d/%d" % [amount,q.target],InventorySkin.SILVER)
		InventorySkin.picture(row, InventorySkin.item_icon(q.reward_item), Vector2(28,28), ItemDB.get_item(q.reward_item).name)
		var prize := InventorySkin.money_box(row,int(q.reward_gold))
		prize.custom_minimum_size.x=62
		var caption := "交付" if delivery else "领取"
		var button := GearUI.action(row, "已领取" if q.claimed else (caption if done else ("待交货" if delivery else "进行中")),_review_bounty.bind(i,q))
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.disabled = q.claimed or not done
		GearUI.style_key(button,not button.disabled)
		InventorySkin.menu_caption(button)
		button.custom_minimum_size=Vector2(72,24)
	if GameState.Journal.enabled():
		var head := InventorySkin.row(_list_box)
		GearUI.spring(head)
		var open := GearUI.action(head,"领主手记",func():
			close_modal()
			stories_requested.emit("bounty0"))
		open.name="LordJournal"


func _ending_link(host: Control) -> void:
	if GameState.Finale.options().is_empty(): return
	var button := GearUI.action(host,"终章",open_facility.bind("finale"))
	button.icon=InventorySkin.item_icon(GameState.Finale.HEART)
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",17)
	button.custom_minimum_size=Vector2(72,24)
	button.name="Estate_finale"


func _ending_row(host: Control) -> void:
	var offer := GameState.Finale.options()
	if offer.is_empty(): return
	var row := InventorySkin.column(host,6)
	var title := InventorySkin.row(row,5)
	InventorySkin.picture(title,InventorySkin.item_icon(GameState.Finale.HEART),Vector2(26,26))
	InventorySkin.label(title,"终章",InventorySkin.GOLD)
	if offer.blocked!="":
		InventorySkin.label(row,offer.blocked,InventorySkin.GOLD)
		return
	if _chosen_ending!="" and offer.get(_chosen_ending,false):
		var choice := "暗月庇护所"
		if _chosen_ending == "normal": choice = "支付 %s" % GameState.format_money(offer.price)
		if _chosen_ending == "vow": choice = "与%s立誓" % ItemDB.get_girl(offer.partner).name
		InventorySkin.label(row,"选择后免税，终章将锁定",InventorySkin.GOLD)
		GearUI.action(row,"稍后",_choose_ending.bind("")).grab_focus.call_deferred()
		GearUI.action(row,"确认 · "+choice,ending_requested.emit.bind(_chosen_ending))
		return
	var a := GearUI.action(row,"买断债契 "+GameState.format_money(offer.price),_choose_ending.bind("normal"))
	a.disabled = not offer.normal
	a.tooltip_text = "灰鸦重燃 · 支付本季预估税额"
	var b := GearUI.action(row,"永夜誓约"+(" · "+str(ItemDB.get_girl(offer.partner).name) if offer.vow else ""),_choose_ending.bind("vow"))
	b.disabled = not offer.vow
	b.tooltip_text = "同一位住民达成永夜誓约并入住五星套房"
	var c := GearUI.action(row,"暗月庇护所",_choose_ending.bind("true"))
	c.disabled = not offer["true"]
	c.tooltip_text = "首领 %d/4 · 五星住民 %d/5 · %s" % [offer.bosses,offer.rooms,"已安放" if offer.mounted else "需陈列暗月之心"]


func _choose_ending(key: String) -> void:
	_chosen_ending = key
	refresh_ui()


func _toggle_notes() -> void:
	_reading_notes = not _reading_notes
	_scroll.scroll_vertical = 0
	refresh_ui()


func open_journal() -> void:
	open_gallery()
	_journal_page(true)


func _journal_page(enabled: bool) -> void:
	_journal_open = enabled
	_chosen_ending = ""
	_scroll.scroll_vertical = 0
	refresh_ui()


func _trophies() -> void:
	var header := InventorySkin.row(_list_box, 6)
	if _journal_open:
		GearUI.action(header,"‹ 返回",_journal_page.bind(false)).set_meta("bench_action","journal")
		InventorySkin.heading(header,"stash","庄园志")
		var journal := Journal.new()
		journal.name = "Journal"
		_list_box.add_child(journal)
		var gid := str(GameState.finale.get("trail",""))
		if gid.is_empty(): gid = GameState.current_visitor_id
		if not GameState.Journey.WISHES.has(gid): gid = "vivian"
		journal.present(gid,GameState.seen_ending)
		_ending_link(header)
		return
	if _reading_notes:
		GearUI.action(header, "‹ 返回", _toggle_notes)
		InventorySkin.heading(header, "stash", "矿井手记　%d / %d" % [GameState.discovered_lore.size(), NarrativeDB.LORE_NOTES.size()])
		for note in NarrativeDB.LORE_NOTES:
			if not GameState.discovered_lore.has(note.id): continue
			InventorySkin.label(_list_box, note.title, InventorySkin.GOLD)
			InventorySkin.label(_list_box, note.text).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			GearUI.rule(_list_box)
		return
	var ids := ItemDB.get_items_by_cat("loot")
	var heading := "古堡藏品图鉴　%d / %d" % [GameState.museum_collection.size(), ids.size()]
	if _show_pedestals:
		var active := GameState.displayed_trophies.filter(func(id: String): return EstateCollection.AURAS.has(id)).size()
		heading = "镇馆珍宝　%d / %d" % [active, EstateCollection.AURAS.size()]
	var museum_title := InventorySkin.heading(header, "stash", heading)
	GearUI.action(header,"庄园志",_journal_page.bind(true)).set_meta("bench_action","journal")
	museum_title.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not GameState.discovered_lore.is_empty():
		GearUI.action(header, "手记", _toggle_notes)
	GearUI.action(header, "图鉴" if _show_pedestals else "陈列架", func():
		_museum_selected = ""
		_scroll.scroll_vertical = 0
		_show_pedestals = not _show_pedestals
		refresh_ui())
	if _museum_selected.is_empty(): _ending_link(header)
	if not _museum_selected.is_empty():
		_inspect_collectible(_museum_selected)
		return
	if not _show_pedestals:
		_museum_cards(ids)
		return
	var ready := []
	var others := []
	var stock := GameState.exhibit_stock()
	for id: String in EstateCollection.exhibit_ids():
		if stock.has(id) and id not in GameState.displayed_trophies: ready.append(id)
		else: others.append(id)
	for id: String in ready + others:
		var d := ItemDB.get_item(id)
		var owned := int(stock.get(id, {}).get("count", 0))
		var mounted := GameState.displayed_trophies.has(id)
		var row := InventorySkin.row(_card(_list_box), 8)
		var view := Button.new()
		view.name = "InspectExhibit"
		view.flat = true
		view.custom_minimum_size = Vector2(68,58)
		view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		view.tooltip_text = "检视%s" % d.name
		view.accessibility_name = view.tooltip_text
		view.clip_contents = true
		view.pressed.connect(_museum_open.bind(id))
		row.add_child(view)
		var plate := _catalogue_plate(view,id,Vector2(62,54))
		plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plate.offset_left = 3
		plate.offset_right = -3
		plate.offset_top = 2
		plate.offset_bottom = -2
		var caption := InventorySkin.column(row, 1)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		caption.add_theme_constant_override("separation",5)
		InventorySkin.menu_caption(InventorySkin.label(caption, d.name, ItemDB.get_item_color(id)))
		if EstateCollection.AURAS.has(id):
			InventorySkin.label(caption, EstateCollection.AURAS[id].label, InventorySkin.SAFE if mounted else InventorySkin.SILVER)
		elif id == FirstDay.EGG:
			InventorySkin.label(caption, EstateCollection.EGG_EFFECT, InventorySkin.SAFE if mounted else InventorySkin.SILVER)
		InventorySkin.label(row, "×%d" % owned, InventorySkin.SILVER)
		var button := GearUI.action(row, "已陈列" if mounted else "上架",func(): _result(GameState.mount_trophy_to_pedestal(id),"sfx_exhibit"))
		button.name = "MountExhibit"
		button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		InventorySkin.menu_caption(button)
		button.custom_minimum_size=Vector2(72,24)
		GearUI.style_key(button,not mounted and owned>0)
		button.tooltip_text = "将一件实物永久陈列于主宅" if not mounted else "已永久陈列"
		button.disabled = mounted or owned <= 0
	var counts := InventorySkin.row(_list_box)
	InventorySkin.heading(counts,"search","已鉴定 %d/%d" % [GameState.discovered_items.size(),ItemDB.ITEMS.size()])
	InventorySkin.label(counts,"已讨伐 %d 种" % GameState.discovered_mobs.size(),InventorySkin.SILVER)


func _catalogue_plate(parent: Control, id: String, span: Vector2) -> TextureRect:
	# Use the inspection artwork even for mounted pieces, never the small map sprite.
	var art := InventorySkin.picture(parent,InventorySkin.item_preview(id),span)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return art


func _museum_cards(ids: Array[String]) -> void:
	var filters := InventorySkin.row(_list_box, 4)
	var active := int(_museum_rarity!=0)+int(_museum_depth!=0)+int(not _museum_source.is_empty())+int(_museum_collected_only)
	var toggle := GearUI.action(_list_box.get_child(0),Loc.t("筛选")+(" · %d"%active if active else ""),func():
		_museum_filters_open=not _museum_filters_open
		refresh_ui())
	toggle.set_meta("bench_action","filters")
	Ledger.nav(toggle,_museum_filters_open or active>0)
	filters.visible=_museum_filters_open
	var grades := PackedStringArray(["全部品质"])
	for rank in range(1, 7): grades.append(ItemDB.get_rarity_info(rank).name)
	var grade := _museum_filter(filters, grades, _museum_rarity, func(i: int):
		_museum_rarity = i
		_museum_refilter())
	if _museum_rarity: grade.add_theme_color_override("font_color", ItemDB.get_rarity_info(_museum_rarity).color)
	_museum_filter(filters, PackedStringArray(["全部矿层", "浅层", "中层", "深层"]), _museum_depth, func(i: int):
		_museum_depth = i
		_museum_refilter())
	var sources := PackedStringArray([""])
	sources.append_array(PackedStringArray(ItemDB.MineCollectibles.SOURCES.keys()))
	var titles := PackedStringArray(["全部容器"])
	for key in ItemDB.MineCollectibles.SOURCES: titles.append(ItemDB.MineCollectibles.SOURCES[key])
	_museum_filter(filters, titles, sources.find(_museum_source), func(i: int):
		_museum_source = sources[i]
		_museum_refilter())
	GearUI.action(filters, "已带回" if _museum_collected_only else "全部藏品", func():
		_museum_collected_only = not _museum_collected_only
		_museum_refilter())
	var recent: Dictionary={}
	if GameState.last_raid_report.get("extracted",false):
		for entry in GameState.last_raid_report.get("finds",[]): recent[entry.id]=true
	var parts: Array=[]
	if EstateBusiness.commission_day()>0:
		var job:=EstateBusiness.exhibit(EstateBusiness.commission_day())
		parts=[job.part,job.mate]
	var originals:=SalonData.originals()
	ids = ids.filter(func(id: String):
		if _museum_quick==1 and not recent.has(id): return false
		if _museum_quick==2 and not parts.has(id): return false
		if _museum_quick==3 and (not id in SalonData.ORIGINALS or originals.has(id)): return false
		var item := ItemDB.get_item(id)
		return (not _museum_collected_only or GameState.museum_collection.has(id)) \
			and (_museum_rarity == 0 or item.rarity == _museum_rarity) \
			and (_museum_depth == 0 or _museum_depth in item.museum_depths) \
			and (_museum_source.is_empty() or item.museum_source == _museum_source))
	var browser := InventorySkin.row(_list_box, 5)
	ids.sort_custom(func(a: String, b: String):
		var rarity := ItemDB.get_item_rarity(a) - ItemDB.get_item_rarity(b)
		return rarity < 0 if rarity != 0 else a < b)
	var pages := maxi(1, ceili(float(ids.size()) / MUSEUM_PAGE_SIZE))
	_museum_page = clampi(_museum_page, 0, pages - 1)
	GearUI.action(browser, "‹", func(): _museum_page -= 1; refresh_ui()).disabled = _museum_page == 0
	InventorySkin.label(browser, "%d / %d" % [_museum_page + 1, pages])
	GearUI.action(browser, "›", func(): _museum_page += 1; refresh_ui()).disabled = _museum_page + 1 >= pages
	var milestones := [[GameState.MUSEUM_SURVEY, "探图半径 +5%"], [GameState.MUSEUM_STASH, "仓库 +2 行"],
		[GameState.MUSEUM_SAFE, "安全箱 +1 行"], [GameState.MUSEUM_DISCOUNT, "商店减价 5%"]]
	_museum_filter(browser,PackedStringArray(["全部","最近带回","本场材料","缺少铭文"]),_museum_quick,func(i: int):
		_museum_quick=i
		_museum_refilter())
	var matches := InventorySkin.label(browser, "共 %d 种" % ids.size(), InventorySkin.MUTED)
	if _museum_quick==3:
		var count:=0
		for id in ids: count+=SalonData.candidates(id).size()
		matches.text+=" · "+Loc.t("可陈列")+" ×%d"%count
	matches.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for milestone in milestones:
		if GameState.museum_collection.size() < int(milestone[0]):
			InventorySkin.label(browser, "%d 种 · %s" % milestone, InventorySkin.GOLD)
			break
	if ids.is_empty():
		var reset:=GearUI.action(_list_box,"清除筛选",func():
			_museum_quick=0
			_museum_collected_only=false
			_museum_source=""
			_museum_rarity=0
			_museum_depth=0
			_museum_refilter())
		reset.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		return
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	_list_box.add_child(grid)
	for index in range(_museum_page * MUSEUM_PAGE_SIZE, mini(ids.size(), (_museum_page + 1) * MUSEUM_PAGE_SIZE)):
		var id := ids[index]
		var data := ItemDB.get_item(id)
		var owned := int(GameState.museum_collection.get(id, 0))
		var panel := _card(grid)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var display:=InventorySkin.column(panel,1)
		var art := _catalogue_plate(display,id,Vector2(64,53 if _museum_filters_open else 65))
		art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		if owned == 0: art.modulate = Color("#85818b")
		var nameplate:=InventorySkin.label(display,data.name,ItemDB.get_item_color(id) if owned>0 else InventorySkin.SILVER)
		nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		nameplate.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var amount:=InventorySkin.label(display,Loc.t("带回 ×%d")%owned if owned else Loc.t("待带回"),InventorySkin.SAFE if owned else InventorySkin.MUTED)
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var marker:=InventorySkin.money_box(panel,int(data.sell_value))
		marker.size_flags_horizontal=Control.SIZE_SHRINK_END
		marker.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var inspect := Button.new()
		inspect.flat = true
		inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		inspect.tooltip_text = Loc.t(data.name)+" · "+GameState.format_money(int(data.sell_value))+"\n"+Loc.t(data.source)
		inspect.accessibility_name = inspect.tooltip_text
		var outline := InventorySkin.flat(Color.TRANSPARENT, ItemDB.get_item_color(id), 0, 0)
		outline.draw_center = false
		inspect.add_theme_stylebox_override("hover", outline)
		inspect.add_theme_stylebox_override("pressed", InventorySkin.flat(Color(0.08,0.07,0.1,0.25), InventorySkin.GOLD, 0, 0))
		inspect.add_theme_stylebox_override("focus",InventorySkin.Chrome.face("steel","focus",0,0))
		inspect.set_meta("bench_action","plate/"+id)
		inspect.pressed.connect(_museum_open.bind(id))
		panel.add_child(inspect)


func _museum_filter(parent: Control, choices: PackedStringArray, selected: int, on_select: Callable) -> OptionButton:
	var menu := OptionButton.new()
	menu.fit_to_longest_item = true
	GearUI.style_key(menu)
	for title in choices: menu.add_item(title)
	menu.select(selected)
	menu.item_selected.connect(on_select)
	parent.add_child(menu)
	return menu


func _museum_refilter() -> void:
	_museum_page = 0
	_scroll.scroll_vertical = 0
	refresh_ui()


func _museum_open(id: String) -> void:
	if not id.is_empty(): _museum_scroll=_scroll.scroll_vertical
	_museum_selected = id
	_scroll.scroll_vertical = 0
	refresh_ui()
	if id.is_empty(): _scroll.set_deferred("scroll_vertical",_museum_scroll)


func _inspect_collectible(id: String) -> void:
	var item := ItemDB.get_item(id)
	GearUI.action(_list_box, "‹ 返回陈列架" if _show_pedestals else "‹ 返回图鉴", _museum_open.bind("")).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := InventorySkin.row(_card(_list_box), 12)
	var image_panel := _card(row)
	_catalogue_plate(image_panel,id,Vector2(154,154))
	var details := InventorySkin.column(row, 5)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InventorySkin.label(details, item.name, ItemDB.get_item_color(id))
	InventorySkin.label(details, "%s　·　%d×%d 格　·　%d 克" % [
		GameState.format_money(item.sell_value), item.w, item.h, roundi(item.weight * 1000)], InventorySkin.GOLD)
	InventorySkin.label(details, item.source, InventorySkin.SILVER)
	var uses := GameState.collectible_uses(id)
	if not uses.is_empty():
		var use_label := InventorySkin.label(details, uses, InventorySkin.SAFE)
		use_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if item.has("other_source"):
		InventorySkin.label(details, item.other_source, InventorySkin.SILVER)
	GearUI.rule(details)
	var lore := InventorySkin.label(details, item.desc)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var owned := int(GameState.museum_collection.get(id, 0))
	InventorySkin.label(details, "带回 ×%d" % owned if owned else "待带回", InventorySkin.SAFE if owned else InventorySkin.MUTED)


func _loadouts() -> void:
	var selector := InventorySkin.row(_list_box,5)
	for id: String in RaidLoadout.PRESETS:
		var name_button := GearUI.action(selector,RaidLoadout.PRESETS[id].name,_select_loadout.bind(id),id == _loadout_id)
		GearUI.style_tab(name_button,id==_loadout_id,true)
		name_button.set_meta("bench_action","loadout/"+id)
		name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preset: Dictionary = RaidLoadout.PRESETS[_loadout_id]
	var quote := RaidLoadout.prepare(_loadout_id,false)
	_kit_quote = quote
	var kit := InventorySkin.column(_card(_list_box),7)
	var row := InventorySkin.row(kit,4)
	for i in RaidLoadout.SLOTS.size():
		var id: String = preset.gear[i]
		var rack := InventorySkin.column(row,3)
		rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var well := _card(rack)
		var slot: String = RaidLoadout.SLOTS[i]
		var caption := InventorySkin.label(rack,["主手","副手","矿镐","头盔","胸甲","护腿","装备袋","背包"][i],GearUI.SOFT)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if id.is_empty():
			InventorySkin.picture(well,InventorySkin.symbol(slot),Vector2(38,53),"空装备位").modulate = InventorySkin.MUTED
		else:
			var data := ItemDB.get_item(id)
			var origin := ""
			if quote.has("pieces"):
				var piece: Dictionary = quote.pieces[slot]
				origin = " · 商人补购" if piece.uid == 0 else " · 已有装备"
				if data.cat in GearCraft.ROLLABLE:
					var tint: Color = ItemDB.get_rarity_info(piece.grade).color
					well.add_theme_stylebox_override("panel",InventorySkin.flat(GearUI.FACE,GearUI.SEAM.lerp(tint,0.5),4,3))
					origin += " · " + ItemDB.grade_name(piece.grade,data.cat)
					if piece.parts > 0: origin += " · %d 件配件" % piece.parts
			InventorySkin.picture(well,InventorySkin.item_preview(id),Vector2(38,53),data.name + origin)
	GearUI.rule(kit)
	var provisions := InventorySkin.row(kit,6)
	provisions.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in preset.supplies:
		var supply := InventorySkin.picture(provisions,InventorySkin.item_icon(id),Vector2(21,21),ItemDB.get_item(id).name)
		var amount := "×%d" % int(preset.supplies[id])
		if quote.has("magazines") and ItemDB.get_item(id).cat == "ammo":
			var loaded := 0
			for mag: Dictionary in quote.magazines.values():
				if mag.ammo_id == id: loaded += int(mag.count)
			amount = "×%d" % (loaded + int(quote.reserve_rounds))
			supply.tooltip_text += " · 入膛 %d · 备用 %d" % [loaded,quote.reserve_rounds]
			supply.accessibility_name = supply.tooltip_text
		InventorySkin.label(provisions,amount,InventorySkin.SILVER)
	if quote.ok: _loadout_routes(kit,quote.routes)
	_forge_footer.show()
	var footer := InventorySkin.row(GearUI.inset(_forge_footer),5)
	var insurance := GearUI.action(footer,"当前装备保全",_cover_current)
	insurance.icon = InventorySkin.symbol("safe")
	insurance.name="CurrentCover"
	insurance.set_meta("bench_action","insurance")
	insurance.tooltip_text="先整备，再为身上的装备和配件投保"
	var summary := InventorySkin.label(footer,"战备 %s" % GameState.format_money(quote.readiness) if quote.has("readiness") else "",InventorySkin.MUTED)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.tooltip_text = "已匹配 %d 件现有装备" % int(quote.owned)
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	var action := GearUI.action(footer,"整备",_apply_loadout,true)
	InventorySkin.menu_caption(action)
	action.custom_minimum_size.x = 78
	if quote.cost>0: action.icon=InventorySkin.symbol("coin")
	action.accessibility_name = "整备 · %s" % GameState.format_money(quote.cost)
	InventorySkin.money_box(footer,int(quote.cost))
	action.disabled = not quote.ok
	if not quote.ok:
		InventorySkin.label(_forge_footer,quote.msg,InventorySkin.DANGER)


func _cover_current() -> void:
	_cancel_reforge()
	preload("res://scripts/ui/cover_dialog.gd").open(self,refresh_ui)


func _loadout_routes(parent: Control, routes: Dictionary) -> void:
	var row := InventorySkin.row(parent,4)
	for id: String in RaidRoutes.ROUTES:
		var route: Dictionary = RaidRoutes.ROUTES[id]
		var fare: Dictionary = routes[id]
		var line := InventorySkin.row(row,4)
		line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.modulate.a=1.0 if fare.ok else .55
		InventorySkin.picture(line,load("res://assets/sprites/ui/lift_%s.png" % id),Vector2(42,27))
		var text := InventorySkin.column(line,0)
		InventorySkin.label(text,route.name,route.color)
		InventorySkin.label(text,fare.msg,InventorySkin.SAFE if fare.ok else InventorySkin.MUTED)


func _select_loadout(id: String) -> void:
	_loadout_id = id
	_status_lbl.text = ""
	refresh_ui()


func _apply_loadout() -> void:
	var result := RaidLoadout.prepare(_loadout_id,false,true,_kit_quote)
	if result.ok and not SaveSystem.save_game(): result.msg += " · 本次存档写入失败"
	_result(result,"sfx_fit")


func _restock() -> void:
	_stock_delta.clear()
	GearUI.title(_list_box,"rig","随身补给")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	_list_box.add_child(grid)
	for entry in GameState.restock_entries():
		var id := str(entry.id)
		var have := GameState.restock_carried(id,GameState.rig_inv,GameState.backpack)
		var cell := _card(grid)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := InventorySkin.row(cell, 6)
		row.custom_minimum_size = Vector2(161,54)
		InventorySkin.picture(row, InventorySkin.item_preview(id), Vector2(42,45), ItemDB.get_item(id).desc)
		var info := InventorySkin.column(row)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		InventorySkin.label(info,ItemDB.get_item(id).name)
		var counts := InventorySkin.row(info, 1)
		InventorySkin.label(counts, "%d →" % have, InventorySkin.SILVER)
		var target := SpinBox.new()
		target.min_value = 0
		target.max_value = 999
		target.value = GameState.restock_amount(entry)
		target.custom_minimum_size.x = 54
		target.get_line_edit().add_theme_stylebox_override("normal",InventorySkin.flat(GearUI.SLOT,GearUI.SEAM,4,2))
		target.get_line_edit().add_theme_font_override("font", InventorySkin.FONT)
		target.get_line_edit().add_theme_font_size_override("font_size", 9)
		target.tooltip_text = "随身目标数量（0 跳过）"
		counts.add_child(target)
		var editor := target.get_line_edit()
		editor.gui_input.connect(func(event: InputEvent):
			if not event is InputEventJoypadButton or not event.pressed: return
			if event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
				target.value += -1 if event.button_index==JOY_BUTTON_DPAD_LEFT else 1
				editor.accept_event()
			elif event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
				var next := editor.find_valid_focus_neighbor(SIDE_TOP if event.button_index==JOY_BUTTON_DPAD_UP else SIDE_BOTTOM)
				if next!=null: next.grab_focus()
				else: _tab_btns[current_tab].grab_focus()
				editor.accept_event())
		_stock_delta[id]=InventorySkin.label(info,"",GearUI.MINT)
		_stock_delta[id].add_theme_font_size_override("font_size",9)
		target.value_changed.connect(func(value: float):
			GameState.restock_targets[id] = int(value)
			_refresh_restock_quote())
	_forge_footer.show()
	var foot := InventorySkin.row(GearUI.inset(_forge_footer),8)
	var unload := CheckBox.new()
	unload.name = "UnloadSurplus"
	GearUI.style_key(unload)
	unload.text = "余量入库"
	unload.tooltip_text = "只把超出目标数量的补给存回仓库。目标为零、已投保或配发的物资留在身上。"
	unload.add_theme_font_size_override("font_size",9)
	unload.button_pressed = GameState.restock_unload
	foot.add_child(unload)
	unload.toggled.connect(func(enabled: bool):
		GameState.restock_unload = enabled
		_refresh_restock_quote())
	_stock_count = InventorySkin.label(foot,"",GearUI.SOFT)
	GearUI.spring(foot)
	_stock_price = InventorySkin.money_box(foot)
	_restock_button = GearUI.action(foot, "补齐", func(): _result(GameState.quick_restock_preset(), "sfx_coin"), true)
	_restock_button.custom_minimum_size.x = 94
	InventorySkin.menu_caption(_restock_button)
	_refresh_restock_quote()


func _refresh_restock_quote() -> void:
	var quote := GameState.restock_quote()
	for id in _stock_delta:
		var label: Label=_stock_delta[id]
		var values: Vector3i=quote.lines.get(id,Vector3i.ZERO)
		label.text=Loc.t("取%d  购%d")%[values.x,values.y]
		if values.z>0: label.text+="  −%d"%values.z
		label.add_theme_color_override("font_color",GearUI.LOSS if values.z>0 else GearUI.MINT)
	_stock_count.text=Loc.t("余款")+" "+GameState.format_money(GameState.gold-int(quote.cost))
	if quote.returned>0:_stock_count.text+="  "+Loc.t("入库")+" ×%d"%quote.returned
	if quote.missing>0:_stock_count.text+="  −%d"%quote.missing
	_stock_count.add_theme_color_override("font_color",GearUI.LOSS if quote.missing>0 or quote.kept>0 else GearUI.SOFT)
	_stock_price.visible = quote.cost>0
	InventorySkin.set_money_box(_stock_price,int(quote.cost))
	_restock_button.disabled = not quote.ok
	if quote.returned>0 and quote.stored+quote.bought==0:
		_restock_button.text = "分类入库"
	else:
		_restock_button.text = "已备齐" if not quote.ok and quote.missing==0 else ("购入并补齐" if quote.cost>0 else "补齐")


func _unhandled_input(event: InputEvent) -> void:
	if has_node("CoverDialog") or has_node("SaleConfirmation"): return
	if visible and not _transfer.visible and not (terrace!=null and terrace.visible) and event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_Y:
			_change_desk()
			get_viewport().set_input_as_handled()
			return
		if event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			var pages := _active_pages()
			open_tab(pages[posmod(pages.find(current_tab)+(-1 if event.button_index==JOY_BUTTON_LEFT_SHOULDER else 1),pages.size())])
			_tab_btns[current_tab].grab_focus()
			get_viewport().set_input_as_handled()
			return
	if visible and not _transfer.visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E)):
		if terrace!=null and terrace.visible: terrace.back()
		elif current_tab==2 and _journal_open:
			var journal := _list_box.get_node_or_null("Journal") as Journal
			if journal==null or not journal.cancel_offer(): _journal_page(false)
		else: close_modal()
		get_viewport().set_input_as_handled()


func _estate() -> void:
	var spread := InventorySkin.row(_list_box,8)
	var index := InventorySkin.column(Desk.panel(spread),3)
	Desk.label(index,"领地事务",Desk.BRASS)
	var subjects: Array = [""]
	subjects.append_array(EstateBusiness.FACILITIES.keys())
	for key: String in subjects:
		var title := "庄园账本" if key.is_empty() else str(EstateBusiness.FACILITIES[key][0])
		var link := Desk.button(index,title,open_facility.bind(key),key == _facility_focus)
		Ledger.nav(link,key == _facility_focus,true)
		link.name="Estate_"+key
		link.alignment = HORIZONTAL_ALIGNMENT_LEFT
		link.custom_minimum_size=Vector2(108,24)
		link.icon = InventorySkin.symbol("coin") if key.is_empty() else SITE_ART[key]
		link.add_theme_constant_override("icon_max_width",17)
		link.expand_icon = true
	if Terrace.Invest.open():
		var link := Desk.button(index,"月夜露台",open_terrace.bind(true))
		Ledger.nav(link,false,true)
		link.name="TerraceLink"
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		link.icon=InventorySkin.item_preview("find_royal_orrery")
		link.add_theme_constant_override("icon_max_width",17)
		link.expand_icon=true
		link.custom_minimum_size.y=24
		if Terrace.Hall.Salon.unlocked():
			var hall := Desk.button(index,"庄园大厅",open_terrace.bind(true,true))
			Ledger.nav(hall,false,true)
			hall.name="HallLink"
			hall.icon=InventorySkin.Chrome.icon("dome")
			hall.alignment=HORIZONTAL_ALIGNMENT_LEFT
			hall.custom_minimum_size.y=24
	_ending_link(index)
	var page := Desk.panel(spread)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := InventorySkin.column(page,6)
	Ledger.settle(page)
	if _facility_focus == "finale" and not GameState.Finale.options().is_empty():
		_ending_row(content)
	elif _facility_focus in EstateBusiness.FACILITIES:
		_facility_page(content,_facility_focus)
	else:
		_accounts_page(content)


func _tax_receipt(payable: int) -> String:
	var due := int(GameState.business.get("arrears",0))
	if due <= 0: return "税款已结清"
	return "已缴 %s · 仍欠 %s" % [GameState.format_money(payable-due), GameState.format_money(due)]


func _accounts_page(account: Control) -> void:
	TaxLedger.summary(account)
	var cap := EstateBusiness.freight_cap()
	if cap==0 and EstateBusiness.next_tax_day()==60 and not GameState.seen_ending:
		Desk.label(account,"首季销售净额较高 · 本季无运货抵扣",Desk.QUIET)
	elif cap>0:
		var credit := EstateBusiness.freight_credit()
		# Sales and freight can both include three currency denominations.
		var freight := InventorySkin.row(account, 6)
		var seals := Desk.label(freight,"运货抵税 %s / %s" % [GameState.format_money(credit),GameState.format_money(cap)],Desk.BRASS)
		seals.name = "FreightSeals"
		seals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seals.tooltip_text = "第 2–29 天收益不足 35\ued01 时，每趟带回新捡白/绿藏品或矿石，\n每种抵税 20\ued03（最多 2 种），已抵部分仍有效。"
		if EstateBusiness.next_tax_day()==60:
			seals.tooltip_text = "按首季销售净额核定，本季卖货不影响额度。每趟白绿矿石或藏品每种抵 40 铜，最多 3 种。"
			if credit==cap: seals.text="运货已结 · 已抵 %s" % GameState.format_money(credit)
		elif EstateBusiness.next_tax_day()==90:
			seals.tooltip_text="第 61–89 天，每趟新捡矿石或藏品每种抵税 80\ued03（最多 2 种）。\n抵税上限取决于上季销售净额与赏金。"
		seals.mouse_filter = Control.MOUSE_FILTER_STOP
	var debt := int(GameState.business.get("arrears",0))
	var due_today := EstateBusiness.tax_due_today()
	var payable := EstateBusiness.current_tax_target() if due_today else debt
	if payable>0 and not GameState.seen_ending:
		var overdue := EstateBusiness.is_overdue()
		var line := InventorySkin.row(account,5)
		var debt_col := InventorySkin.DANGER if overdue else InventorySkin.GOLD
		if not due_today:
			Desk.label(line,("逾期 %s · 宽限已于第 %d 天结束" if overdue else "欠税 %s · 宽限至第 %d 天") % [GameState.format_money(debt),int(GameState.business.get("deadline",0))], debt_col)
		var pay_tax := Desk.button(line,"缴纳税款" if due_today else "现金补缴",func():
			var before := GameState.to_save_dict()
			EstateBusiness.apply_tax([],GameState.gold,due_today)
			_estate_result(EstateBusiness.receipt(before,_tax_receipt(payable))))
		pay_tax.name="PayTax"
		pay_tax.disabled = GameState.gold==0
		if bool(GameState.business.get("foreclosure_armed", false)):
			Desk.label(account, "宽限期结束仍欠税，教会将查封庄园。", Desk.RED)
		if overdue:
			var notice := Desk.label(account,"拍卖暂停 · 每日滞纳金 5%",Desk.RED)
			notice.tooltip_text = "每日 %s 至 %s，累计最多 %s。补缴后恢复拍卖。" % [GameState.format_money(10),GameState.format_money(250),GameState.format_money(1500)]
			notice.mouse_filter = Control.MOUSE_FILTER_PASS
		if GameState.business.get("sealed","")=="stash":
			Desk.label(account,"仓库底行暂停存入",Desk.RED)
		if payable>GameState.gold:
			var goods_list := EstateBusiness.collateral()
			if not goods_list.is_empty():
				var pledges := InventorySkin.column(account,2)
				var pick := GearUI.disclosure(account,"抵税藏品",pledges,"先用现金，藏品按估价六成抵税，多余找零")
				Desk.button_style(pick)
				account.move_child(pick,pledges.get_index())
				for goods in goods_list:
					var value := maxi(1,EstateBusiness.valuation(goods)*60/100)
					var remaining := payable-GameState.gold-value
					var row := InventorySkin.row(pledges,4)
					InventorySkin.picture(row,InventorySkin.item_icon(goods.def_id),Vector2(22,22))
					var title := Desk.label(row,"%s ×%d" % [ItemDB.get_item(goods.def_id).name,goods.count])
					title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					Desk.label(row,("余欠 " if remaining>=0 else "找零 ")+GameState.format_money(absi(remaining)),Desk.QUIET)
					var use := Desk.button(row,"抵 "+GameState.format_money(value),func():
						var before := GameState.to_save_dict()
						var error := EstateBusiness.apply_tax([goods.uid],GameState.gold,due_today)
						_estate_result(EstateBusiness.receipt(before,_tax_receipt(payable)) if error.is_empty() else error))
					use.tooltip_text = title.text
					var best := value
					for merchant in ["smith","alchemy","furniture"]:
						var direct := GameState.merchant_buyback_price(goods.def_id,merchant,goods)*goods.count
						if direct>best:
							best = direct
							var vendor: String = {"smith":"铁匠","alchemy":"炼金商","furniture":"家具商"}[merchant]
							use.tooltip_text = title.text+"\n"+Loc.t("%s可收 %s") % [Loc.t(vendor),GameState.format_money(best)]

	if EstateBusiness.level("clock")>0:
		var forecast := InventorySkin.row(account,6)
		InventorySkin.picture(forecast,SITE_ART.clock,Vector2(22,22))
		Desk.label(forecast,Loc.t("下场偏好 · ")+Loc.t(EstateBusiness.forecast()),Desk.BRASS)
	TaxLedger.details(account)


func _facility_page(parent: Control, key: String) -> void:
	var spec: Array = EstateBusiness.FACILITIES[key]
	var rank := int(GameState.business.get("facilities",{}).get(key,0))
	var sealed_here: bool = GameState.business.get("sealed","") == key
	var state: String = "查封中" if sealed_here else ["待修","已修缮","已焕新"][rank]
	Desk.place_header(parent,key,str(spec[0]),state,Desk.RED if sealed_here else Desk.BRASS,key=="clock")
	var preview_rank := rank if sealed_here else mini(2,rank+1)
	var benefit: String = {
		"workshop":Loc.t("修甲、投保减 %d%% · 库房 +%d 行") % [15*preview_rank,preview_rank],
		"winch":Loc.t("中层维护 %s · 索道货运 %d 组") % [GameState.format_money(RaidRoutes.CRYPT_FARE-20*preview_rank),1+2*preview_rank],
		"clock":Loc.t("破晓延后 %d 秒 · 可查看下场偏好") % (30*preview_rank),
		"cellar":Loc.t("绷带、解毒剂每日各 %d 份 · 票房 +%d%%") % [preview_rank,[20,45][preview_rank-1]],
		"gate":Loc.t("珍品机会提升 · 新场买家预算 +%d%%") % (25*preview_rank),
	}[key]
	var phase := "解封后" if sealed_here else "当前" if rank==2 else "修缮后" if rank==0 else "焕新后"
	var preview := Desk.label(parent,Loc.t(phase)+" · "+benefit)
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if sealed_here:
		Desk.button(parent,"查看欠税",open_facility.bind(""))
	elif rank < 2:
		var trade := InventorySkin.row(Desk.panel(parent,Desk.FELT),5)
		var qty := 2 + 2 * rank
		var price := EstateBusiness.upgrade_price(key,rank)
		var have := GameState.count_all_owned(spec[1])
		var ore_name := str(ItemDB.get_item(spec[1]).name)
		InventorySkin.picture(trade,InventorySkin.item_icon(spec[1]),Vector2(20,20),ore_name)
		var resources := Desk.label(trade,"%s　%d / %d" % [ore_name,have,qty],Desk.QUIET if have >= qty else Desk.RED)
		resources.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var warning := EstateBusiness.development_warning(price) if have>=qty else ""
		if not warning.is_empty(): Desk.label(trade,warning,Desk.RED)
		Desk.label(trade,GameState.format_money(price),Desk.BRASS if GameState.gold >= price else Desk.RED)
		var upgrade := Desk.button(trade,"修缮" if rank == 0 else "焕新",func(): _estate_result(EstateBusiness.upgrade(key)),true)
		upgrade.disabled = have < qty or GameState.gold < price
		upgrade.tooltip_text = "%s ×%d · %s" % [ore_name,qty,GameState.format_money(price)]+EstateBusiness.spending_note(price)
	if key == "workshop":
		Desk.button(parent,"修理护具",func():
			_last_bench = 0
			open_tab(0)
			_forge_page(false,true)
			_list_box.find_child("RepairPage",true,false).grab_focus())
	if key == "clock" and EstateBusiness.commission_day()>0:
		_restoration_page(parent)
	if key == "cellar" and EstateBusiness.level(key)>0:
		var claimed := int(GameState.business.get("harvest",0)) == GameState.day
		Desk.button(parent,"今日已领药" if claimed else "领取今日药品",func(): _estate_result(EstateBusiness.harvest())).disabled = claimed


func _restoration_page(parent: Control) -> void:
	var day := EstateBusiness.commission_day()
	var job := EstateBusiness.exhibit(day)
	var done := int(GameState.business.get("restored",0))==day
	var row := InventorySkin.row(parent,5)
	var title := Desk.label(row,Loc.t(job.title) if done else "第 %d 天 · %s" % [day,job.title],Desk.BRASS)
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text=Loc.t(job.title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Desk.label(row,GameState.format_money(job.price),Desk.BRASS if GameState.gold>=int(job.price) else Desk.RED).visible = not done
	var action := Desk.button(row,"已修复" if done else "修复",Callable() if done else _restore_exhibit.bind(day),not done)
	if done: action.icon=InventorySkin.symbol("safe")
	action.name = "RestoreCurio"
	var missing_parts := not EstateBusiness.has_material(job.part) or not EstateBusiness.has_material(job.mate)
	action.disabled = done or GameState.gold<int(job.price) or missing_parts
	if done:
		action.tooltip_text = "本场修复已结束"
		_receipt_links(row,job.output,day)
	elif missing_parts:
		action.tooltip_text = "请把两种材料放入仓库或背包。未鉴定、已投保、配发或待拍的物品不能用。"
	elif GameState.gold<int(job.price):
		action.tooltip_text = "钱币不足"
	else:
		action.tooltip_text = Loc.t("每场限修一次。图中材料各用一件，从仓库或背包扣除。成品自动标为待拍。")+EstateBusiness.spending_note(int(job.price))
	var sheet := preload("res://scripts/ui/clock_restoration.gd").new()
	parent.add_child(sheet)
	sheet.configure(job,done,_restoration_flash)
	_restoration_flash = false


func _receipt_links(row: Control,id: String,day: int) -> void:
	var receipt: Dictionary=GameState.business.get("clock_receipt",{})
	var uid:=int(receipt.get("uid",0))
	if uid<=0 or receipt.get("day")!=day or receipt.get("id")!=id: return
	var mounted:=SalonData.originals()
	var signed:=false
	for piece in SalonData.candidates(id):
		if piece.uid==uid: signed=true
	if signed and not mounted.has(id):
		if SalonData.owned("museum") and SalonData.unlocked():
			var wing:=Desk.button(row,"原作厅",func():
				open_terrace(true,true)
				terrace.hall.wing.enter(id,uid))
			wing.name="ReceiptOriginal"
			wing.icon=InventorySkin.symbol("sealed")
		else:
			var note:=Desk.label(row,Loc.t("未开馆"),Desk.BRASS)
			note.mouse_filter=Control.MOUSE_FILTER_PASS
			note.tooltip_text=Loc.t("第二季结清后，在庄园大厅开馆")
	for grid: GridInventory in EstateBusiness.auction_stores().values():
		var piece:=grid.get_by_uid(uid)
		if not piece or piece.def_id!=id or not EstateBusiness.is_auctionable(piece): continue
		if not EstateBusiness.auction().get("active",false) and not EstateBusiness.is_foreclosed():
			var offer:=Desk.button(row,"送拍",func():
				close_modal()
				consign_requested.emit(uid))
			offer.name="ReceiptAuction"
		break


func _restore_exhibit(day: int) -> void:
	var error := EstateBusiness.restore_curio(day)
	_restoration_flash = error.is_empty()
	_estate_result(error if not error.is_empty() else "修复完成，已标为待拍")
	if error.is_empty():
		var reveal := preload("res://scripts/ui/clock_reveal.gd").new()
		_panel.get_parent().add_child(reveal)
		reveal.start(EstateBusiness.exhibit(day),GameState.business.clock_receipt)


func _estate_result(message: String) -> void:
	_status_lbl.text = message
	refresh_ui()
	GameState.furniture_changed.emit()


func _armor_bench(parent: Control) -> void:
	GearUI.rule(parent)
	var stand := InventorySkin.row(parent,8)
	stand.custom_minimum_size.y = 208
	for part: String in ["helmet","armor","legs"]:
		var piece: ItemInstance = GameState.equip_slots[part]
		var slot := Ledger.pane(stand,8,7)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := InventorySkin.column(slot,5)
		var title := InventorySkin.label(col,ItemDB.get_item(piece.def_id).name if piece else GameState.ARMOR_LABELS[part])
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.clip_text=true
		var mount := Control.new()
		mount.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(mount)
		var maximum := maxi(1,roundi(piece.get_max_durability())) if piece else 1
		var ratio := float(piece.durability)/maximum if piece else 1.0
		var tint := InventorySkin.DANGER if ratio<.35 else (GearUI.GOLD if ratio<1 else GearUI.SOFT)
		var art := InventorySkin.item_preview(piece.def_id) if piece else InventorySkin.symbol(part)
		mount.texture_filter=preload("res://scripts/ui/item_showcase.gd").sampling(art)
		mount.draw.connect(func(): ForgeFinish.repair_stand(mount,art,ratio,piece!=null))
		mount.tooltip_text = title.text
		Ledger.settle(mount)
		if piece:
			var gauge := GearUI.meter(col,tint,4)
			gauge.value = 100.0*ratio
			var readout := InventorySkin.label(col,"%d / %d"%[piece.durability,maximum],tint)
			readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tray := InventorySkin.row(parent,5)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.add_child(spacer)
	var cost := GameState.get_repair_all_cost()
	if cost>0:
		var money := InventorySkin.money_box(tray,cost)
		money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif GameState.equip_slots.helmet or GameState.equip_slots.armor or GameState.equip_slots.legs:
		InventorySkin.label(tray,"护具完好",GearUI.MINT)
	var repair_btn := GearUI.action(tray,"修理护具",func():
		var before := GameState.to_save_dict()
		var result := GameState.repair_all_equipped()
		if result.ok: AudioManager.play_sfx("sfx_forge")
		_estate_result(EstateBusiness.receipt(before,result.msg) if result.ok else result.msg),true)
	repair_btn.set_meta("bench_action","repair_all")
	InventorySkin.menu_caption(repair_btn)
	repair_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	repair_btn.disabled = cost<=0 or GameState.gold<cost
	repair_btn.tooltip_text = GameState.repair_terms()
	if GameState.count_all_owned("harvest_plate")>0:
		var patch := GearUI.action(tray,"残甲修补",func():
			var before := GameState.to_save_dict()
			var result := GameState.patch_equipped()
			_estate_result(EstateBusiness.receipt(before,result.msg) if result.ok else result.msg))
		patch.set_meta("bench_action","patch")
		InventorySkin.menu_caption(patch)
		patch.disabled = cost<=0
		patch.tooltip_text = "消耗一块深渊残甲，修复受损最多的护具，最多恢复 12 点耐久。"
