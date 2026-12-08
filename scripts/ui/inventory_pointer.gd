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
var _values: Label
var _description: Label
var _context: Label
var _tip_item: ItemInstance
var _tip_source: Control
var _revealed := false
var _count := 0
var _durability := -1.0
var _insured := false
var _rotated := false
var _wait := 0.0
var _drag_icon: Texture2D
var _drag_rot := false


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
	_drag_icon = null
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
	_description.visible = known
	_context.visible = slot != null or not known
	if not known:
		_name.text = slot.caption if slot != null else "未鉴定物品"
		_name.add_theme_color_override("font_color",InventorySkin.GOLD)
		_context.text = "空槽 · 可放入相应装备" if slot != null else "鉴定后可收取"
		return
	var data := ItemDB.get_item(item.def_id)
	_name.text = str(data.get("name",item.def_id))
	_name.add_theme_color_override("font_color",ItemDB.get_item_color(item.def_id))
	var dims := item.get_size()
	var capacity := int(data.get("max_stack", 1))
	var packing := "单件收纳"
	if data.cat == "ammo":
		packing = "%d / %d 发" % [item.count, capacity]
	elif capacity > 1:
		packing = "%d / %d 件" % [item.count, capacity]
	var base_value := int(data.get("sell_value", 0)) * item.count
	_values.text = "%d×%d 格\n%s\n%.2f kg　%d G" % [dims.x, dims.y, packing, item.get_weight_kg(), base_value]
	if data.cat in ["loot", "gift"]:
		var per_cell := float(base_value) / (dims.x * dims.y)
		_values.text += "\n每格估值 %s G" % String.num(per_cell, 2)
	var condition := PackedStringArray()
	if item.get_max_durability()>0:
		condition.append("耐久 %d/%d" % [roundi(item.durability),roundi(item.get_max_durability())])
	if item.insured: condition.append("已投保")
	if data.cat == "ammo":
		condition.append("盒重 %.2f kg · 每发 %.2f kg" % [data.get("pack_weight", 0.0), data.weight])
	var desc := str(data.get("desc","")).trim_prefix("%d×%d | " % [data.get("w",1),data.get("h",1)])
	_description.text = desc if condition.is_empty() else "%s\n%s" % ["  ·  ".join(condition),desc]
	if slot != null: _context.text = "%s  ·  右键卸下" % slot.caption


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
	var grid := hover as TarkovGridView
	var slot := hover as EquipmentSlot
	var in_window := hover != null and get_parent().is_ancestor_of(hover)
	if not TarkovGridView.drag_state.is_empty():
		_tip_source = null
		_card.hide()
		var carried: ItemInstance = TarkovGridView.drag_state.inst
		_drag_icon = null if (in_window and grid != null and grid._hover_cell.x>=0) else InventorySkin.item_icon(carried.def_id)
		_drag_rot = TarkovGridView.drag_state.cur_rot
		queue_redraw()
		return
	if _drag_icon != null:
		_drag_icon = null
		queue_redraw()
	var item: ItemInstance
	if in_window:
		if grid != null: item = grid.pointed_item()
		elif slot != null: item = slot.item
	if not in_window or (item == null and slot == null):
		_tip_source = null
		_tip_item = null
		_card.hide()
		return
	var changed := _tip_source != hover or _tip_item != item
	var details_changed := item != null and (_revealed != item.searched or _count != item.count or _durability != item.durability or _insured != item.insured or _rotated != item.rotated)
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
		_present(item,slot)
		_card.reset_size()
	_wait -= delta
	if _wait>0: return
	_card.show()
	if _card.size != _card.get_combined_minimum_size(): _card.reset_size()
	_position_card(get_local_mouse_position().floor(), _bank)


func _position_card(mouse: Vector2, owner_panel: Control) -> void:
	var at := mouse + Vector2(12,14)
	var anchor := pack_panel if owner_panel == equipment_panel and pack_panel != null else owner_panel
	var bank_rect := anchor.get_rect()
	var left := minf(bank_rect.position.x,bank_rect.end.x-_card.size.x)
	var right := maxf(bank_rect.position.x,bank_rect.end.x-_card.size.x)
	at.x = clampf(at.x,left,right)
	if at.y+_card.size.y>size.y-3: at.y = mouse.y-_card.size.y-9
	var limit := size - _card.size - Vector2(3,3)
	if equipment_panel != null:
		limit.x = minf(limit.x, equipment_panel.position.x - 4 - _card.size.x)
	_card.position = at.clamp(Vector2(3,3),limit.max(Vector2(3,3)))


func _draw() -> void:
	if _drag_icon == null: return
	InventorySkin.draw_icon(self,_drag_icon,Rect2(get_local_mouse_position().round()+Vector2(5,5),Vector2(27,27)),_drag_rot)
