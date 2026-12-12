class_name InventoryPointer
extends Control
## One hover card and one carried icon per open window, including the gap between grids.

var _card: PanelContainer
var _name: Label
var _plate: Control
var _picture: Texture2D
var _bank: Control
var equipment_panel: Control
var pack_panel: Control
var beside_window := false
var _values: Label
var _price_box: HBoxContainer
var _stats: ItemCardStats
var _description: Label
var _context: Label
var _tip_item: ItemInstance
var _tip_source: Control
var _revealed := false
var _count := 0
var _durability := -1.0
var _insured := false
var _rotated := false
var _build_hash := 0
var _wait := 0.0
var _drag_id := ""
var _drag_box := Rect2()
var _drag_rot := false
var _drag_tint := Color.WHITE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = InventorySkin.panel()
	add_child(_card)
	_card.custom_minimum_size.x = 195
	var column := InventorySkin.column(_card,3)
	var header := InventorySkin.row(column,5)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = Control.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_plate.draw.connect(_draw_preview)
	header.add_child(_plate)
	var summary := InventorySkin.column(header, 2)
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = InventorySkin.label(summary, "", InventorySkin.GOLD)
	_values = InventorySkin.label(summary, "", InventorySkin.SILVER)
	_price_box = InventorySkin.money_box(summary, 0)
	_price_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats = ItemCardStats.new()
	column.add_child(_stats)
	_description = InventorySkin.label(column,"")
	_context = InventorySkin.label(column,"",InventorySkin.SAFE)
	for label in [_name,_values,_description,_context]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing",0)
	for child: Control in [_card,column]: child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dismiss()


func dismiss() -> void:
	_tip_source = null
	_tip_item = null
	_drag_id = ""
	if _card != null: _card.hide()
	queue_redraw()


func _present(item: ItemInstance,slot: EquipmentSlot) -> void:
	var known := item != null and item.searched
	var width := 238 if known else 136
	_plate.custom_minimum_size = Vector2(80, 88) if known else Vector2(22, 22)
	_card.custom_minimum_size.x = width
	for label in [_name, _values, _description, _context]:
		var text_width := width - 16
		if label == _name or label == _values:
			text_width -= roundi(_plate.custom_minimum_size.x) + 5
		label.custom_minimum_size.x = text_width
		label.size.x = text_width
	_picture = InventorySkin.item_preview(item.def_id) if known else InventorySkin.symbol("sealed" if slot == null else ("charm" if slot.key.begins_with("acc") else slot.key))
	_plate.queue_redraw()
	_values.visible = known
	_price_box.visible = known
	_stats.visible = known
	_description.visible = false
	_context.visible = slot != null or not known
	if not known:
		_name.text = slot.caption if slot != null else "未鉴定物品"
		_name.add_theme_color_override("font_color",InventorySkin.GOLD)
		_context.text = "鉴定后可收取"
		if slot != null:
			_context.text = "拖入对应配件" if not slot.fitting_context.is_empty() else "空槽 · 可放入相应装备"
		return
	var data := ItemDB.get_item(item.def_id)
	_name.text = str(data.get("name",item.def_id))
	_name.add_theme_color_override("font_color",ItemDB.get_rarity_info(item.display_grade()).color)
	var dims := item.get_size()
	var capacity := int(data.get("max_stack", 1))
	var packing := ""
	if data.cat == "ammo":
		packing = " · %d/%d发" % [item.count, capacity]
	elif capacity > 1:
		packing = " · %d/%d" % [item.count, capacity]
	var base_value := item.unit_value() * item.count
	_values.text = "%d×%d%s · %.2fkg" % [dims.x, dims.y, packing, item.get_weight_kg()]
	_price_box.visible = base_value > 0
	if base_value > 0:
		InventorySkin.set_money_box(_price_box, base_value)
	_stats.populate(item.def_id, item, slot == null, width - 16)
	if slot != null and not slot.fitting_context.is_empty():
		_context.text = slot.fitting_context
	elif data.cat == "mod" and _tip_source is TarkovGridView:
		_context.visible = true
		_context.text = "拖动配件到对应插槽"
	elif slot != null and slot.fittings_only:
		_context.text = "拖动对应配件到武器上"
	elif data.cat=="weapon" and pack_panel!=null:
		_context.visible = true
		_context.text = "按住 Ctrl 查看插槽" if UiFeedback.active_pad<0 else "确认查看插槽"
	elif not item.sockets.is_empty():
		_context.visible = true
		_context.text = "右键移装或拆卸 · Shift＋右键全拆"
	elif slot != null: _context.text = "%s · 确认查看操作" % slot.caption
	if pack_panel != null and _tip_source is LootContentsView and _tip_source.has_focus() and (UiFeedback.navigating or UiFeedback.active_pad >= 0):
		_context.visible = true
		_context.text = "确认查看操作"


func _draw_preview() -> void:
	if _picture == null: return
	var rect := Rect2(Vector2.ZERO, _plate.size)
	if _tip_item == null or not _tip_item.searched:
		InventorySkin.draw_icon(_plate, _picture, rect, false, InventorySkin.MUTED)
		return
	InventorySkin.slot(_plate, rect, InventorySkin.WELL)
	var dims := _tip_item.get_size()
	var dot := 4
	var chart := Vector2(dims * dot)
	var at := Vector2(floorf((_plate.size.x-chart.x)/2), _plate.size.y-chart.y-3)
	for y in dims.y:
		for x in dims.x:
			_plate.draw_rect(Rect2(at + Vector2(x, y)*dot, Vector2.ONE*(dot-1)), InventorySkin.GOLD)
	var art := Rect2(4, 3, _plate.size.x-8, at.y-6)
	InventorySkin.draw_icon(_plate, _picture, art, _tip_item.rotated, Color.WHITE, 3.0, true)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var hover := get_viewport().gui_get_hovered_control()
	var focus := get_viewport().gui_get_focus_owner()
	var using_navigation := UiFeedback.navigating or UiFeedback.active_pad >= 0
	var focused_item := using_navigation and (focus is EquipmentSlot or focus is LootContentsView) and get_parent().is_ancestor_of(focus)
	if focused_item: hover = focus
	elif using_navigation: hover = null
	var grid := hover as TarkovGridView
	var slot := hover as EquipmentSlot
	var in_window := hover != null and get_parent().is_ancestor_of(hover)
	if not TarkovGridView.drag_state.is_empty():
		_tip_source = null
		_card.hide()
		var carried: ItemInstance = TarkovGridView.drag_state.inst
		var rot: bool = bool(TarkovGridView.drag_state.cur_rot)
		var grip: Vector2i = TarkovGridView.drag_state.get("grab_cell", Vector2i.ZERO)
		var src_view := TarkovGridView.drag_state.get("source_view") as TarkovGridView
		var active_grid: TarkovGridView = TarkovGridView._find_grid_view_at(get_parent(), get_global_mouse_position())
		var c_px: int = active_grid.cell_px if active_grid != null else (src_view.cell_px if is_instance_valid(src_view) else 18)
		var dims: Vector2i = carried.get_size_for_rot(rot)
		var fits := slot.accepts(carried) if slot != null and in_window else true
		if active_grid != null:
			var hcell: Vector2i = active_grid._cell_at(active_grid.get_local_mouse_position())
			if hcell.x >= 0:
				var origin: Vector2i = hcell - grip
				var footprint := active_grid._rect_at(origin, dims)
				fits = active_grid.inventory.can_place(carried, origin.x, origin.y, rot)
				var target_it: ItemInstance = active_grid.inventory.get_at(hcell.x, hcell.y)
				if TarkovGridView.is_fitting_drop(carried,target_it):
					fits = not TarkovGridView.drag_state.has("socket_weapon") and not active_grid.loot_fitting_source and GameState.fitting_problem(target_it,carried,true).is_empty()
				elif active_grid._merge_space(carried, target_it) > 0:
					footprint = active_grid._rect_at(Vector2i(target_it.gx, target_it.gy), target_it.get_size())
					rot = target_it.rotated
					fits = true
				var grid_offset: Vector2 = active_grid.global_position - global_position
				_drag_box = Rect2((grid_offset + footprint.position).round(), footprint.size).grow(-2)
			else:
				var box_sz := Vector2(dims * c_px) - Vector2.ONE
				var anchor := get_local_mouse_position() - (Vector2(grip) + Vector2(0.5, 0.5)) * float(c_px)
				_drag_box = Rect2(anchor.round(), box_sz).grow(-2)
		else:
			var box_sz2 := Vector2(dims * c_px) - Vector2.ONE
			var anchor2 := get_local_mouse_position() - (Vector2(grip) + Vector2(0.5, 0.5)) * float(c_px)
			_drag_box = Rect2(anchor2.round(), box_sz2).grow(-2)
		_drag_id = carried.def_id
		_drag_rot = rot
		_drag_tint = Color(1.0, 1.0, 1.0, 0.92) if fits else Color(1.0, 0.78, 0.78, 0.80)
		queue_redraw()
		return
	if not _drag_id.is_empty():
		_drag_id = ""
		queue_redraw()
	var item: ItemInstance
	if in_window:
		if grid is LootContentsView and focused_item: item = grid.selected_item()
		elif grid != null: item = grid.pointed_item()
		elif slot != null: item = slot.item
	if not in_window or (item == null and slot == null):
		_tip_source = null
		_tip_item = null
		_card.hide()
		return
	var changed := _tip_source != hover or _tip_item != item
	var build_hash := hash([item.affixes,item.sockets,item.quality]) if item!=null and item.searched else 0
	var details_changed := item != null and (_revealed != item.searched or _count != item.count or _durability != item.durability or _insured != item.insured or _rotated != item.rotated or _build_hash != build_hash)
	if changed or details_changed:
		if changed and not _card.visible: _wait = 0.16
		_tip_source = hover
		_bank = hover
		while _bank.get_parent() != get_parent():
			_bank = _bank.get_parent() as Control
		_tip_item = item
		_revealed = item != null and item.searched
		_count = item.count if item != null else 0
		_durability = item.durability if item != null else -1.0
		_insured = item != null and item.insured
		_rotated = item != null and item.rotated
		_build_hash = build_hash
		_present(item,slot)
		_card.reset_size()
	_wait -= delta
	if _wait>0: return
	_card.show()
	if _card.size != _card.get_combined_minimum_size(): _card.reset_size()
	var point := get_local_mouse_position().floor()
	if focused_item:
		point = slot.get_global_rect().get_center() if slot != null else grid.get_global_transform() * (grid as LootContentsView).selection_rect().get_center()
	_position_card(point, _bank, beside_window or (focused_item and grid != null))


func _position_card(mouse: Vector2, owner_panel: Control, beside_item := false) -> void:
	var at := mouse + Vector2(12,14)
	var anchor := pack_panel if owner_panel == equipment_panel and pack_panel != null else owner_panel
	var bank_rect := anchor.get_rect()
	if owner_panel == equipment_panel and pack_panel != null:
		var gap := equipment_panel.position.x - bank_rect.end.x
		if gap >= _card.size.x + 8:
			bank_rect = Rect2(bank_rect.end.x + 4, 0, gap - 8, size.y)
	var left := minf(bank_rect.position.x,bank_rect.end.x-_card.size.x)
	var right := maxf(bank_rect.position.x,bank_rect.end.x-_card.size.x)
	at.x = clampf(at.x,left,right)
	if at.y+_card.size.y>size.y-3: at.y = mouse.y-_card.size.y-9
	var limit := size - _card.size - Vector2(3,3)
	if equipment_panel != null:
		limit.x = minf(limit.x, equipment_panel.position.x - 4 - _card.size.x)
	if beside_item:
		if bank_rect.end.x + 5 <= limit.x: at.x = bank_rect.end.x + 5
		elif bank_rect.position.x - _card.size.x - 5 >= 3.0: at.x = bank_rect.position.x - _card.size.x - 5
		elif mouse.x + 15 <= limit.x: at.x = mouse.x + 15
		else: at.y = mouse.y + 16 if mouse.y + 16 <= limit.y else mouse.y - _card.size.y - 16
	_card.position = at.clamp(Vector2(3,3),limit.max(Vector2(3,3)))


func _draw() -> void:
	if _drag_id.is_empty(): return
	InventorySkin.draw_item(self, _drag_id, _drag_box, _drag_rot, _drag_tint)
