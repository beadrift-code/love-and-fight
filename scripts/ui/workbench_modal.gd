class_name WorkbenchModal
extends CanvasLayer
## Equipment, commissions, trophies and raid supplies in the estate workshop.

signal closed
var current_tab := 0
var _loadout_id := "patrol"
var _kit_quote := {}
var _with_insurance := false
var _gear_uid := -1
var _last_forge_uid := -1
var _prior_traits := ""
var _forge_changes := []
const REFORGE_HOLD := 0.55
var _reforge_button: Button
var _reforge_action: Callable
var _reforge_elapsed := 0.0
var _tab_btns: Array[Button] = []
var _panel: PanelContainer
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _status_lbl: Label
var _transfer: WeaponTransferPanel
var _restock_button: Button
var _museum_page := 0
var _museum_collected_only := false
var _museum_rarity := 0
var _museum_depth := 0
var _museum_source := ""
var _museum_selected := ""
var _show_pedestals := false
var _facility_focus := ""
const Desk := preload("res://scripts/ui/estate_desk.gd")
const SITE_ART := {
	"workshop": preload("res://assets/sprites/furniture/prop_workbench.png"),
	"winch": preload("res://assets/sprites/furniture/prop_elevator_cage.png"),
	"clock": preload("res://assets/sprites/items/inspection/find_founder_watch.png"),
	"cellar": preload("res://assets/sprites/furniture/furn_wine_cabinet.png"),
	"gate": preload("res://assets/sprites/furniture/prop_carriage.png"),
}
const MUSEUM_PAGE_SIZE := 6
var _estate_wallet: Label
var _balance_box: HBoxContainer


func _ready() -> void:
	layer = 33
	hide()
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.08, 0.45)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = InventorySkin.panel()
	root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -286
	_panel.offset_right = 286
	_panel.offset_top = -153
	_panel.offset_bottom = 153
	var body := InventorySkin.column(_panel, 5)
	var header := InventorySkin.row(body, 5)
	for title: String in ["锻造", "悬赏", "陈列", "补给", "配装", "领地"]:
		_tab_btns.append(InventorySkin.action(header, title, open_tab.bind(_tab_btns.size())))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(space)
	_balance_box = InventorySkin.money_box(header, GameState.gold)
	_estate_wallet = Desk.label(header,"",Desk.BRASS)
	var close := InventorySkin.action(header, "×", close_modal)
	Desk.button_style(close)
	close.tooltip_text = "关闭 · Esc"
	close.accessibility_name = "关闭工坊"
	InventorySkin.rule(body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_list_box = InventorySkin.column(_scroll, 4)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl = InventorySkin.label(body, "", InventorySkin.SAFE)
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_transfer = WeaponTransferPanel.new()
	root.add_child(_transfer)
	_transfer.applied.connect(func(message: String):
		_status_lbl.text = message
		_status_lbl.tooltip_text = message
		refresh_ui())


func open_tab(idx := 0) -> void:
	_transfer.dismiss()
	_last_forge_uid = -1
	current_tab = clampi(idx, 0, 5)
	_scroll.scroll_vertical = 0
	_status_lbl.text = ""
	show()
	refresh_ui()
	_tab_btns[current_tab].grab_focus()


func close_modal() -> void:
	_cancel_reforge()
	_transfer.dismiss()
	hide()
	closed.emit()


func open_facility(key: String) -> void:
	_facility_focus = key
	open_tab(5)


func open_gallery() -> void:
	_show_pedestals = true
	_museum_selected = ""
	open_tab(2)


func refresh_ui() -> void:
	_cancel_reforge()
	var focus := get_viewport().gui_get_focus_owner()
	var restore := focus != null and _list_box.is_ancestor_of(focus)
	var action_id: String = focus.get_meta("bench_action", "") if restore else ""
	for n in _list_box.get_children():
		_list_box.remove_child(n)
		n.queue_free()
	_panel.add_theme_stylebox_override("panel",Desk.surface() if current_tab == 5 else InventorySkin.frame_style())
	var half_height := 133 if current_tab == 4 else 153
	_panel.offset_top = -half_height
	_panel.offset_bottom = half_height
	_balance_box.visible = current_tab != 5
	_estate_wallet.visible = current_tab == 5
	_estate_wallet.text = GameState.format_money(GameState.gold)
	InventorySkin.set_money_box(_balance_box, GameState.gold)
	for i in _tab_btns.size():
		InventorySkin.style_tab(_tab_btns[i], i == current_tab)
	match current_tab:
		0: _forge()
		1: _bounties()
		2: _trophies()
		3: _restock()
		4: _loadouts()
		5: _estate()
	if restore:
		for button: BaseButton in _list_box.find_children("*", "BaseButton", true, false):
			if not action_id.is_empty() and button.get_meta("bench_action", "") == action_id and not button.disabled:
				button.grab_focus()
				return
		_tab_btns[current_tab].grab_focus()


func _card(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.WELL, InventorySkin.LINE, 5, 3))
	parent.add_child(panel)
	return panel


func _result(res: Dictionary, sound: String) -> void:
	UiFeedback.result(_status_lbl, res.get("ok", false), sound)
	_status_lbl.add_theme_color_override("font_color", InventorySkin.SAFE if res.get("ok", false) else InventorySkin.DANGER)
	_status_lbl.text = str(res.get("msg", ""))
	_status_lbl.tooltip_text = _status_lbl.text
	refresh_ui()


func _ingredient(row: Control, id: String, qty: int) -> void:
	var have := GameState.count_all_owned(id)
	InventorySkin.picture(row, InventorySkin.item_icon(id), Vector2(16,16), "%s　%d / %d" % [ItemDB.get_item(id).name, have, qty])
	InventorySkin.label(row, "×%d" % qty, InventorySkin.SILVER if have >= qty else InventorySkin.DANGER)


func _forge() -> void:
	var gear_list := GameState.owned_gear()
	if not gear_list.is_empty():
		var head := InventorySkin.row(_list_box,6)
		var select := OptionButton.new()
		select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		select.accessibility_name = "选择要加工的装备"
		select.set_meta("bench_action", "gear_selector")
		head.add_child(select)
		var selected := 0
		for i in gear_list.size():
			var gear := gear_list[i]
			var place := GameState.gear_location(gear)
			select.add_item("%s · %s · %s" % [place, ItemDB.get_item(gear.def_id).name,ItemDB.grade_name(gear.quality, ItemDB.get_item(gear.def_id).cat)])
			if gear.uid == _gear_uid: selected = i
		select.select(selected)
		select.item_selected.connect(func(index: int): _gear_uid = gear_list[index].uid; refresh_ui())
		_forge_gear(gear_list[selected])
	InventorySkin.heading(_list_box, "pickaxe", "配方")
	for id: String in GameState.ORE_RECIPES:
		var recipe: Dictionary = GameState.ORE_RECIPES[id]
		var row := InventorySkin.row(_card(_list_box))
		InventorySkin.picture(row, InventorySkin.item_icon(recipe.out), Vector2(25,21))
		var title := InventorySkin.label(row, "%s ×%d" % [ItemDB.get_item(recipe.out).name,recipe.qty])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ore: String in recipe.ores: _ingredient(row, ore, recipe.ores[ore])
		var craft := InventorySkin.action(row, "制作", func(): _result(GameState.craft_supply_from_ores(id),"sfx_forge"))
		craft.disabled = not GameState.missing_material(recipe.ores).is_empty()


func _forge_gear(item: ItemInstance) -> void:
	var body := InventorySkin.column(_card(_list_box),3)
	var top := InventorySkin.row(body,7)
	var art := InventorySkin.picture(top,InventorySkin.item_preview(item.def_id),Vector2(116,69))
	var detail := InventorySkin.column(top,1)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var color: Color = ItemDB.get_rarity_info(item.quality).color
	var weapon_name := InventorySkin.label(detail,ItemDB.get_item(item.def_id).name,color)
	weapon_name.add_theme_font_size_override("font_size",12)
	if item.affixes.is_empty(): InventorySkin.label(detail,"素坯 · 尚无词条",InventorySkin.MUTED)
	for a in item.affixes: preload("res://scripts/ui/gear_trait_row.gd").add_to(detail,a,item.quality)
	if _last_forge_uid==item.uid:
		var previous := InventorySkin.label(body,"重铸前　"+_prior_traits,InventorySkin.SILVER)
		previous.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not _forge_changes.is_empty():
			var changes := HFlowContainer.new()
			changes.add_theme_constant_override("h_separation",12)
			changes.add_theme_constant_override("v_separation",2)
			body.add_child(changes)
			for change: Dictionary in _forge_changes:
				InventorySkin.label(changes,change.text,InventorySkin.SAFE if change.improved else InventorySkin.DANGER)
	if not item.sockets.is_empty():
		art.mouse_filter = Control.MOUSE_FILTER_STOP
		art.tooltip_text = "右键拆下全部配件，送入仓库"
		art.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
				_result(GameState.strip_parts(item,GameState.stash),"sfx_fit"))
		var transfer := InventorySkin.action(top,"移装配件",_transfer.open_for.bind(item,true))
		transfer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var strip := InventorySkin.action(top,"拆下全部",func(): _result(GameState.strip_parts(item,GameState.stash),"sfx_fit"))
		strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var slots := GearCraft.sockets_for(ItemDB.get_item(item.def_id))
	if not slots.is_empty():
		InventorySkin.rule(body)
		var mounts := InventorySkin.row(body,4)
		for slot: String in slots: _forge_socket(mounts,item,slot)
	InventorySkin.label(body,"按住重铸 · 替换全部词条",InventorySkin.SILVER)
	for master: bool in [false,true]:
		var row := InventorySkin.row(body,7)
		var ore := "ore_bloodstone" if master else "ore_iron"
		var cost := GameState.reforge_cost(item,master)
		var btn := InventorySkin.action(row,"精炼重铸" if master else "普通重铸",Callable(),not master)
		InventorySkin.menu_caption(btn)
		btn.set_meta("bench_action", "reforge/%d/%s" % [item.uid, master])
		btn.tooltip_text = "按住确认。替换本件全部词条，保留配件与耐久比例"
		btn.accessibility_name = btn.text + " · " + btn.tooltip_text
		btn.button_down.connect(_arm_reforge.bind(btn,_reforge.bind(item,master)))
		btn.button_up.connect(_cancel_reforge_button.bind(btn))
		btn.focus_exited.connect(_cancel_reforge_button.bind(btn))
		btn.mouse_exited.connect(func():
			if not UiFeedback.navigating: _cancel_reforge_button(btn))
		btn.draw.connect(func():
			if _reforge_button != btn: return
			var width := floorf((btn.size.x-4.0)*_reforge_elapsed/REFORGE_HOLD)
			btn.draw_rect(Rect2(2,btn.size.y-3,width,2),InventorySkin.GOLD))
		_ingredient(row,ore,1)
		InventorySkin.money_box(row,cost)
		for grade: int in ([3,4,5] if master else [2,3,4]):
			var mark := InventorySkin.label(row,("%d%%" % ([26,60,14][grade-3] if master else [55,37,8][grade-2])),ItemDB.get_rarity_info(grade).color)
			mark.mouse_filter = Control.MOUSE_FILTER_PASS
			mark.tooltip_text = "蓝 26% · 紫 60% · 金 14%" if master else "绿 55% · 蓝 37% · 紫 8%"
		btn.disabled = GameState.gold < cost or GameState.count_all_owned(ore) < 1


func _arm_reforge(button: Button, action: Callable) -> void:
	if _reforge_button == button or button.disabled: return
	_reforge_button = button
	_reforge_action = action
	_reforge_elapsed = 0.0
	button.queue_redraw()


func _cancel_reforge_button(button: Button) -> void:
	if _reforge_button == button: _cancel_reforge()


func _cancel_reforge() -> void:
	if is_instance_valid(_reforge_button): _reforge_button.queue_redraw()
	_reforge_button = null
	_reforge_action = Callable()
	_reforge_elapsed = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(_reforge_button): return
	if not visible or _reforge_button.disabled or not _reforge_button.is_visible_in_tree():
		_cancel_reforge()
		return
	_reforge_elapsed += delta
	_reforge_button.queue_redraw()
	if _reforge_elapsed < REFORGE_HOLD: return
	var commit := _reforge_action
	_cancel_reforge()
	commit.call()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: _cancel_reforge()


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
	else:
		stats["生命上限加成"] = item.bonus("vigor")
		stats["减伤加成（%）"] = item.bonus("padding")
		stats["移速加成（%）"] = item.bonus("stride")
	return stats


func _reforge(item: ItemInstance, master: bool) -> void:
	var before := PackedStringArray()
	for a in item.affixes: before.append(GearCraft.affix_text(a,item.quality))
	var prior := _reforge_stats(item)
	var result := GameState.reforge_gear(item,master)
	if result.ok:
		_last_forge_uid = item.uid
		_prior_traits = "素坯" if before.is_empty() else "　·　".join(before)
		_forge_changes.clear()
		var after := _reforge_stats(item)
		for stat: String in prior:
			if is_equal_approx(float(prior[stat]),float(after[stat])): continue
			var increased: bool = after[stat] > prior[stat]
			var lower_is_better := stat in ["重量（kg）","攻击间隔（秒）"]
			_forge_changes.append({"text":"%s %s　%s → %s" % ["↑" if increased else "↓",stat,prior[stat],after[stat]],
				"improved":increased != lower_is_better})
	_result(result,"sfx_reforge")

func _forge_socket(body: Control, gear: ItemInstance, slot: String) -> void:
	var mount := _card(body)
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
		InventorySkin.action(head,"拆下",func(): _result(GameState.strip_parts(gear,GameState.stash,slot),"sfx_fit"))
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
		effect.text = _fitting_preview(gear,slot,candidate)
	picker.item_selected.connect(preview)
	preview.call(0)
	InventorySkin.action(head,"装入",func():
		var choice: Array = choices[picker.selected]
		_result(GameState.fit_part(gear,choice[1],choice[0]),"sfx_fit"))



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

func _bounties() -> void:
	for i in GameState.active_quests.size():
		var q: Dictionary = GameState.active_quests[i]
		var amount := GameState.quest_progress(q)
		var done: bool = amount >= q.target
		var delivery: bool = q.qtype == "delivery"
		var row := InventorySkin.row(_card(_list_box), 8)
		var portrait := AtlasTexture.new()
		portrait.atlas = preload("res://assets/sprites/portraits/market_merchants.png")
		var side := portrait.atlas.get_height()
		portrait.region = Rect2(int(ShopModal.STORES[q.merchant][2])*side,0,side,side)
		InventorySkin.picture(row, portrait, Vector2(38,38), ShopModal.STORES[q.merchant][0])
		if delivery:
			var requested := ItemDB.get_item(q.item)
			InventorySkin.picture(row, InventorySkin.item_icon(q.item), Vector2(27,27), "%s · %s" % [requested.name, requested.source])
		var progress := InventorySkin.column(row, 2)
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.label(progress, q.title)
		var lower := InventorySkin.row(progress)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(90,5)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = q.target
		bar.value = amount
		bar.add_theme_stylebox_override("background", InventorySkin.flat(InventorySkin.INK,InventorySkin.LINE,0,0))
		bar.add_theme_stylebox_override("fill", InventorySkin.flat(InventorySkin.SAFE,InventorySkin.SAFE,0,0))
		lower.add_child(bar)
		InventorySkin.label(lower,"%d/%d" % [amount,q.target],InventorySkin.SILVER)
		InventorySkin.picture(row, InventorySkin.item_icon(q.reward_item), Vector2(28,28), ItemDB.get_item(q.reward_item).name)
		InventorySkin.heading(row, "coin", str(q.reward_gold))
		var caption := "交付" if delivery else "领取"
		var button := InventorySkin.action(row, "已领取" if q.claimed else (caption if done else ("待交货" if delivery else "进行中")),func(): _result(GameState.claim_quest_reward(i),"sfx_bell"))
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.disabled = q.claimed or not done


func _trophies() -> void:
	var header := InventorySkin.row(_list_box, 6)
	var ids := ItemDB.get_items_by_cat("loot")
	var heading := "古堡藏品图鉴　%d / %d" % [GameState.museum_collection.size(), ids.size()]
	if _show_pedestals:
		var active := GameState.displayed_trophies.filter(func(id: String): return EstateCollection.AURAS.has(id)).size()
		heading = "镇馆珍宝　%d / %d" % [active, EstateCollection.AURAS.size()]
	var museum_title := InventorySkin.heading(header, "stash", heading)
	museum_title.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InventorySkin.action(header, "图鉴" if _show_pedestals else "陈列架", func():
		_museum_selected = ""
		_scroll.scroll_vertical = 0
		_show_pedestals = not _show_pedestals
		refresh_ui())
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
		InventorySkin.label(caption, d.name, ItemDB.get_item_color(id))
		if EstateCollection.AURAS.has(id):
			InventorySkin.label(caption, EstateCollection.AURAS[id].label, InventorySkin.SAFE if mounted else InventorySkin.SILVER)
		InventorySkin.label(row, "×%d" % owned, InventorySkin.SILVER)
		var button := InventorySkin.action(row, "已陈列" if mounted else "上架",func(): _result(GameState.mount_trophy_to_pedestal(id),"sfx_reveal_high"))
		button.name = "MountExhibit"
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
	InventorySkin.action(filters, "已带回" if _museum_collected_only else "全部藏品", func():
		_museum_collected_only = not _museum_collected_only
		_museum_refilter())
	ids = ids.filter(func(id: String):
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
	InventorySkin.action(browser, "‹", func(): _museum_page -= 1; refresh_ui()).disabled = _museum_page == 0
	InventorySkin.label(browser, "%d / %d" % [_museum_page + 1, pages])
	InventorySkin.action(browser, "›", func(): _museum_page += 1; refresh_ui()).disabled = _museum_page + 1 >= pages
	var milestones := [[GameState.MUSEUM_STASH, "仓库 +2 行"],
		[GameState.MUSEUM_SAFE, "安全箱 +1 行"], [GameState.MUSEUM_DISCOUNT, "商店减价 5%"]]
	var matches := InventorySkin.label(browser, "共 %d 种" % ids.size(), InventorySkin.MUTED)
	matches.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for milestone in milestones:
		if GameState.museum_collection.size() < int(milestone[0]):
			InventorySkin.label(browser, "%d 种 · %s" % milestone, InventorySkin.GOLD)
			break
	if ids.is_empty():
		InventorySkin.label(_list_box, "这些条件下还没有带回藏品。" if _museum_collected_only else "此处没有该品质的藏品。")
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_child(grid)
	for index in range(_museum_page * MUSEUM_PAGE_SIZE, mini(ids.size(), (_museum_page + 1) * MUSEUM_PAGE_SIZE)):
		var id := ids[index]
		var data := ItemDB.get_item(id)
		var owned := int(GameState.museum_collection.get(id, 0))
		var panel := _card(grid)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := InventorySkin.row(panel, 6)
		var art := _catalogue_plate(row,id,Vector2(52,51))
		if owned == 0: art.modulate = Color("#78717a")
		var info := InventorySkin.column(row, 1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.label(info, data.name, ItemDB.get_item_color(id))
		var source_label := InventorySkin.label(info, data.source, InventorySkin.SILVER)
		source_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var status := "带回 ×%d" % owned if owned else "待带回"
		InventorySkin.label(info, "%s · %s" % [status, GameState.format_money(int(data.sell_value))], InventorySkin.SAFE if owned else InventorySkin.MUTED)

		var inspect := Button.new()
		inspect.flat = true
		inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		inspect.tooltip_text = "检视%s" % data.name
		inspect.accessibility_name = inspect.tooltip_text
		var outline := InventorySkin.flat(Color.TRANSPARENT, ItemDB.get_item_color(id), 0, 0)
		outline.draw_center = false
		inspect.add_theme_stylebox_override("hover", outline)
		inspect.add_theme_stylebox_override("pressed", InventorySkin.flat(Color(0.08,0.07,0.1,0.25), InventorySkin.GOLD, 0, 0))
		inspect.pressed.connect(_museum_open.bind(id))
		panel.add_child(inspect)


func _museum_filter(parent: Control, choices: PackedStringArray, selected: int, on_select: Callable) -> OptionButton:
	var menu := OptionButton.new()
	menu.fit_to_longest_item = true
	menu.add_theme_stylebox_override("normal", InventorySkin.flat(InventorySkin.TILE, InventorySkin.LINE))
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
	_museum_selected = id
	_scroll.scroll_vertical = 0
	refresh_ui()


func _inspect_collectible(id: String) -> void:
	var item := ItemDB.get_item(id)
	InventorySkin.action(_list_box, "‹ 返回陈列架" if _show_pedestals else "‹ 返回图鉴", _museum_open.bind("")).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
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
	InventorySkin.rule(details)
	var lore := InventorySkin.label(details, item.desc)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var owned := int(GameState.museum_collection.get(id, 0))
	InventorySkin.label(details, "带回 ×%d" % owned if owned else "待带回", InventorySkin.SAFE if owned else InventorySkin.MUTED)


func _loadouts() -> void:
	var selector := InventorySkin.row(_list_box,5)
	for id: String in RaidLoadout.PRESETS:
		var name_button := InventorySkin.action(selector,RaidLoadout.PRESETS[id].name,_select_loadout.bind(id),id == _loadout_id)
		name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preset: Dictionary = RaidLoadout.PRESETS[_loadout_id]
	var quote := RaidLoadout.prepare(_loadout_id,_with_insurance)
	_kit_quote = quote
	var kit := InventorySkin.column(_card(_list_box),5)
	var row := InventorySkin.row(kit,4)
	for i in RaidLoadout.SLOTS.size():
		var id: String = preset.gear[i]
		var well := _card(row)
		well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot: String = RaidLoadout.SLOTS[i]
		if id.is_empty():
			InventorySkin.picture(well,InventorySkin.symbol(slot),Vector2(32,38),"空装备位").modulate = InventorySkin.MUTED
		else:
			var data := ItemDB.get_item(id)
			var origin := ""
			if quote.has("pieces"):
				var piece: Dictionary = quote.pieces[slot]
				origin = " · 商人补购" if piece.uid == 0 else " · 已有装备"
				if data.cat in GearCraft.ROLLABLE:
					var tint: Color = ItemDB.get_rarity_info(piece.grade).color
					well.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.WELL,InventorySkin.LINE.lerp(tint,0.6),4,3))
					origin += " · " + ItemDB.grade_name(piece.grade,data.cat)
					if piece.parts > 0: origin += " · %d 件配件" % piece.parts
			InventorySkin.picture(well,InventorySkin.item_preview(id),Vector2(32,38),data.name + origin)
	var provisions := InventorySkin.row(kit,4)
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
	InventorySkin.rule(kit)
	var footer := InventorySkin.row(kit,5)
	var insurance := CheckBox.new()
	insurance.text = "投保"
	insurance.add_theme_font_size_override("font_size",9)
	insurance.button_pressed = _with_insurance
	footer.add_child(insurance)
	insurance.toggled.connect(func(on: bool): _with_insurance = on; refresh_ui())
	var summary := InventorySkin.label(footer,"战备 %s" % GameState.format_money(quote.readiness) if quote.has("readiness") else "",InventorySkin.MUTED)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.tooltip_text = "已匹配 %d 件现有装备" % int(quote.owned)
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	var action := InventorySkin.action(footer,"整备",_apply_loadout,true)
	action.accessibility_name = "整备 · %s" % GameState.format_money(quote.cost)
	InventorySkin.money_box(footer,int(quote.cost))
	action.disabled = not quote.ok
	if not quote.ok:
		InventorySkin.label(kit,quote.msg,InventorySkin.DANGER)
	elif _with_insurance:
		InventorySkin.label(kit,"含保费 %s" % GameState.format_money(quote.premium),InventorySkin.MUTED)


func _loadout_routes(parent: Control, routes: Dictionary) -> void:
	var row := InventorySkin.row(parent,4)
	for id: String in RaidRoutes.ROUTES:
		var route: Dictionary = RaidRoutes.ROUTES[id]
		var fare: Dictionary = routes[id]
		var card := _card(row)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var line := InventorySkin.row(card,4)
		InventorySkin.picture(line,load("res://assets/sprites/ui/lift_%s.png" % id),Vector2(42,27))
		var text := InventorySkin.column(line,0)
		InventorySkin.label(text,route.name,route.color)
		InventorySkin.label(text,fare.msg,InventorySkin.SAFE if fare.ok else InventorySkin.MUTED)


func _select_loadout(id: String) -> void:
	_loadout_id = id
	_status_lbl.text = ""
	refresh_ui()


func _apply_loadout() -> void:
	var result := RaidLoadout.prepare(_loadout_id,_with_insurance,true,_kit_quote)
	if result.ok and not SaveSystem.save_game(): result.msg += " · 本次存档写入失败"
	_result(result,"sfx_fit")


func _restock() -> void:
	InventorySkin.heading(_list_box,"rig","随身补给")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	_list_box.add_child(grid)
	for entry in GameState.restock_entries():
		var id := str(entry.id)
		var have := GameState.restock_carried(id,GameState.rig_inv,GameState.backpack)
		var row := InventorySkin.row(_card(grid), 6)
		row.custom_minimum_size = Vector2(161,54)
		InventorySkin.picture(row, InventorySkin.item_preview(id), Vector2(42,45), ItemDB.get_item(id).desc)
		var info := InventorySkin.column(row)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		InventorySkin.label(info,ItemDB.get_item(id).name)
		var counts := InventorySkin.row(info, 1)
		InventorySkin.label(counts, "%d /" % have, InventorySkin.SILVER)
		var target := SpinBox.new()
		target.min_value = 0
		target.max_value = 999
		target.value = GameState.restock_amount(entry)
		target.custom_minimum_size.x = 54
		target.get_line_edit().add_theme_font_override("font", InventorySkin.FONT)
		target.get_line_edit().add_theme_font_size_override("font_size", 9)
		target.tooltip_text = "随身目标数量（0 跳过）"
		counts.add_child(target)
		target.value_changed.connect(func(value: float):
			GameState.restock_targets[id] = int(value)
			_refresh_restock_quote())
	_restock_button = InventorySkin.action(_list_box, "", func(): _result(GameState.quick_restock_preset(), "sfx_coin"), true)
	_refresh_restock_quote()


func _refresh_restock_quote() -> void:
	var quote := GameState.restock_quote()
	_restock_button.text = "补齐 · 仓库 %d 件 · 直购 %s" % [quote.stored, GameState.format_money(int(quote.cost))]
	if quote.missing > 0: _restock_button.text += " · 仍缺 %d" % quote.missing
	_restock_button.disabled = not quote.ok
	if not quote.ok and quote.missing == 0: _restock_button.text = "常备物资已备齐"


func _unhandled_input(event: InputEvent) -> void:
	if visible and not _transfer.visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E)):
		close_modal()
		get_viewport().set_input_as_handled()


func _estate() -> void:
	var spread := InventorySkin.row(_list_box,8)
	var index := InventorySkin.column(Desk.panel(spread),4)
	Desk.label(index,"领地事务",Desk.BRASS)
	var subjects: Array = [""]
	subjects.append_array(EstateBusiness.FACILITIES.keys())
	for key: String in subjects:
		var title := "庄园账本" if key.is_empty() else str(EstateBusiness.FACILITIES[key][0])
		var link := Desk.button(index,title,open_facility.bind(key),key == _facility_focus)
		link.alignment = HORIZONTAL_ALIGNMENT_LEFT
		link.custom_minimum_size.x = 102
		link.icon = InventorySkin.symbol("coin") if key.is_empty() else SITE_ART[key]
		link.add_theme_constant_override("icon_max_width",17)
		link.expand_icon = true
	var page := Desk.panel(spread)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := InventorySkin.column(page,6)
	if _facility_focus in EstateBusiness.FACILITIES:
		_facility_page(content,_facility_focus)
	else:
		_accounts_page(content)


func _accounts_page(account: Control) -> void:
	var head := InventorySkin.row(account,6)
	InventorySkin.picture(head,InventorySkin.item_icon("find_wax_matrix_book"),Vector2(32,28))
	Desk.label(head,"庄园账本",Desk.BRASS).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Desk.label(head,"第 %d 天" % GameState.day,Desk.QUIET)
	var totals := InventorySkin.row(account,5)
	Desk.metric(totals,"本季净收益",GameState.format_money(int(GameState.business.get("profit",0))))
	if GameState.seen_ending:
		Desk.metric(totals, "教会税单", "已免税")
	else:
		var days := EstateBusiness.tax_days_left()
		var bill := EstateBusiness.current_tax_target()
		var gap := EstateBusiness.funding_gap()
		var term := "今日应缴" if days == 0 else "第 %d 天缴税" % EstateBusiness.next_tax_day()
		if days > 0 and int(GameState.business.get("arrears", 0)) > 0: term = "须补欠税"
		Desk.metric(totals, term, GameState.format_money(bill))
		Desk.metric(totals, "现金", GameState.format_money(GameState.gold))
		Desk.metric(totals, "现金缺口", GameState.format_money(gap), Desk.RED if gap > 0 else Desk.BRASS)
	var accounts: Dictionary = GameState.business.get("accounts",{})
	if not accounts.is_empty():
		var entries := InventorySkin.column(account,2)
		var toggle := InventorySkin.disclosure(account,"本季流水",entries,"查看经营收支与成本")
		Desk.button_style(toggle)
		account.move_child(toggle,entries.get_index())
		for category: String in accounts:
			var amount := int(accounts[category])
			if amount == 0: continue
			var entry := InventorySkin.row(entries,4)
			Desk.label(entry,category,Desk.QUIET).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			Desk.label(entry,GameState.format_money(amount),Desk.RED if amount < 0 else Desk.CREAM)
	var debt := int(GameState.business.get("arrears",0))
	var due_today := EstateBusiness.tax_due_today()
	var payable := EstateBusiness.current_tax_target() if due_today else debt
	if payable>0 and not GameState.seen_ending:
		var overdue := EstateBusiness.is_overdue()
		var line := InventorySkin.row(account,5)
		var debt_col := InventorySkin.DANGER if overdue else InventorySkin.GOLD
		if not due_today:
			Desk.label(line,("逾期 %s · 原到期日第 %d 天" if overdue else "欠税 %s · 宽限至第 %d 天") % [GameState.format_money(debt),int(GameState.business.get("deadline",0))], debt_col)
		Desk.button(line,"缴纳税款" if due_today else "现金补缴",func():
			var before := GameState.to_save_dict()
			EstateBusiness.apply_tax([],GameState.gold,due_today)
			_estate_result(EstateBusiness.receipt(before,"已更新税账"))).disabled = GameState.gold==0
		if bool(GameState.business.get("foreclosure_armed", false)):
			Desk.label(account, "宽限期结束仍欠税，教会将查封庄园。", Desk.RED)
		if overdue:
			var notice := Desk.label(account,"拍卖暂停 · 每日滞纳金 5%",Desk.RED)
			notice.tooltip_text = "每日 %s 至 %s，累计最多 %s。补缴后恢复拍卖。" % [GameState.format_money(10),GameState.format_money(250),GameState.format_money(1500)]
			notice.mouse_filter = Control.MOUSE_FILTER_PASS
		if GameState.business.get("sealed","")=="stash":
			Desk.label(account,"主仓底行暂停存入",Desk.RED)
		if payable>GameState.gold:
			var goods_list := EstateBusiness.collateral()
			if not goods_list.is_empty():
				var pledges := InventorySkin.column(account,2)
				var pick := InventorySkin.disclosure(account,"抵税藏品",pledges,"现金优先，藏品按估价六成抵税，多余找零")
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
						_estate_result(EstateBusiness.receipt(before,"已抵税") if error.is_empty() else error))
					use.tooltip_text = title.text

	if EstateBusiness.level("clock")>0:
		Desk.label(account,"下场偏好 · "+EstateBusiness.forecast(),Desk.BRASS)


func _facility_page(parent: Control, key: String) -> void:
	var spec: Array = EstateBusiness.FACILITIES[key]
	var rank := int(GameState.business.get("facilities",{}).get(key,0))
	var sealed_here: bool = GameState.business.get("sealed","") == key
	var state: String = "查封中" if sealed_here else ["待修","已修缮","已焕新"][rank]
	Desk.place_header(parent,key,str(spec[0]),state,Desk.RED if sealed_here else Desk.BRASS)
	var preview_rank := rank if sealed_here else mini(2,rank+1)
	var benefit: String = {
		"workshop":"修甲、投保减 %d%% · 库房 +%d 行" % [15*preview_rank,preview_rank],
		"winch":"古墓维护 %s · 货运 %d 件" % [GameState.format_money(RaidRoutes.CRYPT_FARE-20*preview_rank),1+2*preview_rank],
		"clock":"破晓延后 %d 秒 · 可查看下场偏好" % (30*preview_rank),
		"cellar":"绷带、解毒剂每日各 %d 份 · 票房 +%d%%" % [preview_rank,[20,45][preview_rank-1]],
		"gate":"来货更珍贵 · 买家预算提高",
	}[key]
	Desk.label(parent,("解封后" if sealed_here else "当前" if rank==2 else "修缮后" if rank==0 else "焕新后")+" · "+benefit)
	if sealed_here:
		Desk.button(parent,"查看欠税",open_facility.bind(""))
	elif rank < 2:
		var trade := InventorySkin.row(Desk.panel(parent,Desk.FELT),5)
		var qty := 2 + 2 * rank
		var price := int(spec[2]) * (rank + 1)
		var have := GameState.count_all_owned(spec[1])
		var ore_name := str(ItemDB.get_item(spec[1]).name)
		InventorySkin.picture(trade,InventorySkin.item_icon(spec[1]),Vector2(20,20),ore_name)
		var resources := Desk.label(trade,"%s　%d / %d" % [ore_name,have,qty],Desk.QUIET if have >= qty else Desk.RED)
		resources.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Desk.label(trade,GameState.format_money(price),Desk.BRASS if GameState.gold >= price else Desk.RED)
		var upgrade := Desk.button(trade,"修缮" if rank == 0 else "焕新",func(): _estate_result(EstateBusiness.upgrade(key)),true)
		upgrade.disabled = have < qty or GameState.gold < price
		upgrade.tooltip_text = "%s ×%d · %s" % [ore_name,qty,GameState.format_money(price)]
	if key == "workshop": _armor_bench(parent)
	if key == "clock" and EstateBusiness.level(key)>0:
		Desk.label(parent,"下场偏好 · "+EstateBusiness.forecast(),Desk.BRASS)
	if key == "cellar" and EstateBusiness.level(key)>0:
		var claimed := int(GameState.business.get("harvest",0)) == GameState.day
		Desk.button(parent,"今日已领药" if claimed else "领取今日药品",func(): _estate_result(EstateBusiness.harvest())).disabled = claimed


func _estate_result(message: String) -> void:
	_status_lbl.text = message
	refresh_ui()
	GameState.furniture_changed.emit()


func _armor_bench(parent: Control) -> void:
	InventorySkin.rule(parent)
	var tray := InventorySkin.row(parent,5)
	for slot in ["helmet","armor","legs"]:
		var item: ItemInstance = GameState.equip_slots[slot]
		var cell := InventorySkin.column(Desk.panel(tray,Desk.FELT),2)
		var art := InventorySkin.item_preview(item.def_id) if item!=null else InventorySkin.symbol(slot)
		InventorySkin.picture(cell,art,Vector2(36,30))
		if item!=null:
			var condition := ProgressBar.new()
			condition.show_percentage = false
			condition.custom_minimum_size = Vector2(36,4)
			condition.add_theme_stylebox_override("background",Desk.surface(Desk.INK,Desk.INK,0,0))
			condition.add_theme_stylebox_override("fill",Desk.surface(Desk.BRASS,Desk.BRASS,0,0))
			condition.tooltip_text = "%s　%d / %d" % [ItemDB.get_item(item.def_id).name,item.durability,item.get_max_durability()]
			condition.max_value = item.get_max_durability()
			condition.value = item.durability
			cell.add_child(condition)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.add_child(spacer)
	var cost := GameState.get_repair_all_cost()
	var money := Desk.label(tray,GameState.format_money(cost),Desk.BRASS)
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var repair_btn := Desk.button(tray,"修理护具",func():
		var before := GameState.to_save_dict()
		var result := GameState.repair_all_equipped()
		_estate_result(EstateBusiness.receipt(before,result.msg) if result.ok else result.msg))
	repair_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	repair_btn.disabled = cost<=0 or GameState.gold<cost
