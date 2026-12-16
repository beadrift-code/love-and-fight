class_name InventoryPointer
extends Control

const Feedback := preload("res://scripts/ui/slot_feedback.gd")
const Showcase := preload("res://scripts/ui/item_showcase.gd")
const GearUI := preload("res://scripts/ui/gear_ui.gd")
## One hover card and one carried icon per open window, including the gap between grids.

var _card: PanelContainer
var _name: Label
var _plate: Control
var _hero: Control
var _painting_height := 76
var _metadata: Label
var _summary: VBoxContainer
var _picture: Texture2D
var _bank: Control
var equipment_panel: Control
var pack_panel: Control
var beside_window := false
var docked := false
var guided_fitting := false
var _values: Label
var _price_box: HBoxContainer
var _stats: ItemCardStats
var _kind: Label
var _switch: Label
var _expanded := false
var _footer: HBoxContainer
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
var pack_grid: TarkovGridView
var _return_box := Rect2()
var _return_id := ""
var _targets := []
var _drag_mark := ""
var _blocked_fit := ""
var _drag_id := ""
var _drag_box := Rect2()
var _drag_rot := false
var _drag_tint := Color.WHITE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = GearUI.panel()
	add_child(_card)
	_card.custom_minimum_size.x = 212
	var column := InventorySkin.column(_card,3)
	var header := InventorySkin.row(column,5)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = Control.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_plate.draw.connect(_draw_preview.bind(_plate))
	header.add_child(_plate)
	var summary := InventorySkin.column(header, 2)
	_summary = summary
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = InventorySkin.label(summary, "", InventorySkin.GOLD)
	InventorySkin.menu_caption(_name)
	_kind = InventorySkin.label(summary,"",GearUI.SOFT)
	_values = InventorySkin.label(summary, "", GearUI.SOFT)
	_price_box = InventorySkin.money_box(summary, 0)
	_price_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metadata = InventorySkin.label(column,"",GearUI.SOFT)
	_hero = Control.new()
	_hero.custom_minimum_size.y = 36
	_hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_hero.draw.connect(_draw_preview.bind(_hero))
	column.add_child(_hero)
	_stats = ItemCardStats.new()
	column.add_child(_stats)
	_footer = InventorySkin.row(column,3)
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_context = InventorySkin.label(_footer,"",GearUI.MINT)
	_context.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch = InventorySkin.label(_footer,"",GearUI.GOLD)
	for label in [_name,_kind,_values,_metadata,_context]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing",0)
	for child: Control in [_card,column]: child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dismiss()


var discovery: Control

func dismiss() -> void:
	_tip_source = null
	_tip_item = null
	_expanded = false
	_drag_id = ""
	if _card != null: _card.hide()
	queue_redraw()


func _present(item: ItemInstance,slot: EquipmentSlot) -> void:
	var known := item != null and item.searched
	var width := 212 if known else 144
	var detail := known and _expanded
	_metadata.visible = detail
	_hero.visible = detail
	_plate.visible=not detail
	_plate.custom_minimum_size = Vector2(66,64) if known else Vector2(20,20)
	_card.custom_minimum_size = Vector2(width,0)
	_plate.get_parent().add_theme_constant_override("separation",2 if detail else 5)
	var money_parent := _plate.get_parent() if detail else _summary
	if _price_box.get_parent()!=money_parent: _price_box.reparent(money_parent,false)
	for label in [_name, _kind, _values]:
		var text_width := 1 if detail else width - 21 - roundi(_plate.custom_minimum_size.x)
		label.custom_minimum_size.x = text_width
		label.size.x = width-92 if detail else text_width
	_picture = InventorySkin.item_preview(item.def_id) if known else InventorySkin.symbol("sealed" if slot == null else ("charm" if slot.key.begins_with("acc") else slot.key))
	_plate.texture_filter = Showcase.sampling(_picture)
	_hero.texture_filter = _plate.texture_filter
	_plate.queue_redraw()
	_hero.queue_redraw()
	_values.visible = known and not detail
	_price_box.visible = known
	_stats.visible = known
	_kind.visible = known and not detail
	_switch.visible = false
	_footer.show()
	_context.text = ""
	_context.visible = slot != null or not known
	if not known:
		_expanded = false
		_name.text = slot.caption if slot != null else "未鉴定物品"
		_name.add_theme_color_override("font_color",InventorySkin.GOLD)
		_context.text = "鉴定后可收取"
		if slot != null:
			_context.text = "拖入对应配件" if not slot.fitting_context.is_empty() else "空槽 · 可放入相应装备"
		return
	var data := ItemDB.get_item(item.def_id)
	_name.text = str(data.get("name",item.def_id))
	_name.add_theme_color_override("font_color",ItemDB.get_rarity_info(item.display_grade()).color)
	_kind.text = ItemCardStats.category(data)
	var dims := item.get_size()
	var capacity := int(data.get("max_stack", 1))
	var packing := ""
	if data.cat == "ammo":
		packing = " · %d/%d发" % [item.count, capacity]
	elif capacity > 1:
		packing = " · %d/%d" % [item.count, capacity]
	var base_value := item.unit_value() * item.count
	_values.text = "%d×%d%s · %.2fkg" % [dims.x, dims.y, packing, item.get_weight_kg()]
	if detail:
		var caption := Loc.t(_kind.text)+"  ·  "+Loc.t(_values.text)
		var font := _metadata.get_theme_font("font")
		# The plate already shows the occupied cells. Keep the weight together with
		# its unit if a translated equipment type makes the full line wrap.
		if capacity==1 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x > width-16:
			caption = Loc.t(_kind.text).replace(" · ","·")+" %.2fkg" % item.get_weight_kg()
		_metadata.text = caption
		_painting_height = 98 if data.cat in ["armor","helmet","legs","bag","rig","loot","material"] else 76
	_price_box.visible = base_value > 0
	if base_value > 0:
		InventorySkin.set_money_box(_price_box, base_value)
	_switch.visible = ItemCardStats.has_details(data)
	_switch.text = ("L3  " if UiFeedback.active_pad>=0 else "F2  ") + ("简览" if _expanded else "检视")
	_stats.populate(item.def_id,item,slot == null,width-16,false,ItemCardStats.Page.DETAILS if _expanded else ItemCardStats.Page.QUICK)
	_stats.visible = _stats.get_child_count()>0
	_stats.add_theme_constant_override("separation", 2 if not detail else (1 if Loc.lang=="en" else 3))
	if slot != null and not slot.fitting_context.is_empty():
		_context.text = slot.fitting_context
	elif data.cat == "mod" and _tip_source is TarkovGridView:
		_context.visible = true
		_context.text = "拖动配件到对应插槽"
	elif slot != null and slot.fittings_only:
		_context.text = "拖动对应配件到武器上"
	elif data.cat=="weapon" and pack_panel!=null:
		_context.visible = true
		_context.text = "Ctrl  插槽" if UiFeedback.active_pad<0 else "确认查看插槽"
	elif not item.sockets.is_empty():
		_context.visible = true
		_context.text = "右键移装 · Shift＋右键全拆"
	elif slot != null: _context.text = "确认查看操作" if UiFeedback.navigating else "右键卸下"
	if pack_panel != null and _tip_source is LootContentsView and _tip_source.has_focus() and (UiFeedback.navigating or UiFeedback.active_pad >= 0):
		_context.visible = true
		_context.text = "确认查看操作"
	_footer.visible = _context.visible or _switch.visible


func _finish_release(held: Dictionary) -> void:
	# The source usually handles the release. A reflow can steal GUI capture.
	if not is_same(held,TarkovGridView.drag_state) or not held.has("pending_drop"): return
	var source := held.source_view as Control
	if is_instance_valid(source) and source.is_visible_in_tree() and is_visible_in_tree():
		TarkovGridView.release_drag_at(source,held.pending_drop)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and is_visible_in_tree():
		var held := TarkovGridView.drag_state
		var source := held.get("source_view") as Control
		if held.get("fresh_press",false) and is_instance_valid(source) and get_parent().is_ancestor_of(source):
			held.erase("fresh_press")
			held.pending_drop = get_canvas_transform().affine_inverse()*event.position
			held.pointer = held.pending_drop
			_finish_release.call_deferred(held)
	# Keep the carried art and drop test in the viewport's coordinates, including
	# virtual pointers where the system cursor may be outside the game window.
	if event is InputEventMouseMotion and not TarkovGridView.drag_state.is_empty() and is_visible_in_tree():
		TarkovGridView.drag_state.pointer = get_canvas_transform().affine_inverse() * event.position
		return
	if not event.is_pressed() or event.is_echo() or not is_instance_valid(_switch) or not _switch.is_visible_in_tree(): return
	if _tip_item == null or not _tip_item.searched or not TarkovGridView.drag_state.is_empty(): return
	var toggle: bool = (event is InputEventKey and event.keycode==KEY_F2) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_STICK)
	if not toggle and not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE): return
	_expanded = not _expanded
	_present(_tip_item,_tip_source as EquipmentSlot)
	if _expanded and discovery and _tip_item.display_grade()==6 and ItemDB.get_item(_tip_item.def_id).cat=="loot":
		discovery.review(_tip_item)
	_card.reset_size()
	UiFeedback.press_tick()
	get_viewport().set_input_as_handled()


func _draw_preview(canvas: Control) -> void:
	if _picture == null: return
	if _tip_item == null or not _tip_item.searched:
		InventorySkin.draw_icon(canvas,_picture,Rect2(Vector2.ZERO,canvas.size),false,InventorySkin.MUTED)
		return
	# An inspection is always upright, even if the copy in the grid is rotated.
	Showcase.present(canvas,_picture,_name.get_theme_color("font_color"),_tip_item.get_size())


func _preview_return(weapon: ItemInstance, include_stash: bool) -> void:
	if not is_instance_valid(pack_grid) or not pack_grid.is_visible_in_tree(): return
	var plan := TarkovGridView.install_held_part(weapon,include_stash,true)
	if not plan.has("return_cell"): return
	var part: ItemInstance = TarkovGridView.drag_state.inst
	var slot: String = GearCraft.PARTS[part.def_id][1]
	var cell: Vector2i = plan.return_cell
	var rect := pack_grid._rect_at(cell)
	rect.position += pack_grid.global_position
	if not pack_grid.contains_visible_point(rect.get_center()): return
	_return_box = Rect2(rect.position-global_position,rect.size)
	_return_id = weapon.sockets[slot].def_id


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
		var pointer: Vector2 = TarkovGridView.drag_state.get("pointer",get_global_mouse_position())
		var active_grid := TarkovGridView._find_grid_view_at(get_parent(),pointer)
		var c_px: int = active_grid.cell_px if active_grid != null else (src_view.cell_px if is_instance_valid(src_view) else 18)
		var dims: Vector2i = carried.get_size_for_rot(rot)
		var fits := true
		_drag_mark = ""
		_blocked_fit=""
		_return_id = ""
		_targets.clear()
		for candidate: EquipmentSlot in get_tree().get_nodes_in_group(&"inventory_drop_slot"):
			if not candidate.is_visible_in_tree() or not get_parent().is_ancestor_of(candidate): continue
			var panel := candidate.drop_rect()
			var hot := panel.has_point(pointer)
			var accepts := candidate.preview_accepts(carried)
			if hot and candidate is WeaponSocketSlot and not accepts and candidate.accepts(carried):
				_blocked_fit=TarkovGridView.install_held_part(candidate.weapon,candidate.stash_access,true).get("msg","")
			if not hot and not accepts: continue
			var mark := "swap" if candidate.is_replacement(carried) else "add"
			if not accepts: mark = "block"
			if hot:
				fits = accepts
				_drag_mark = mark
				if mark=="swap":
					_preview_return(candidate.weapon if candidate is WeaponSocketSlot else candidate.item,candidate.stash_access)
			_targets.append({"box":Rect2(panel.position-global_position,panel.size),"hot":hot,
				"tone":InventorySkin.SAFE if accepts else InventorySkin.DANGER,"mark":mark})
		var span := Vector2(dims * c_px) - Vector2.ONE
		var anchor := get_global_transform().affine_inverse()*pointer - (Vector2(grip) + Vector2(0.5,0.5))*float(c_px)
		_drag_box = Rect2(anchor.round(),span).grow(-2)
		if active_grid != null:
			var hcell: Vector2i = active_grid._cell_at(active_grid.get_global_transform().affine_inverse()*pointer)
			if hcell.x >= 0:
				var preview := active_grid.drop_preview(hcell)
				var box: Rect2 = preview.box
				var grid_offset: Vector2 = active_grid.global_position - global_position
				fits = preview.ok
				_drag_mark = preview.mark if fits else "block"
				if fits and preview.mark=="swap":
					_preview_return(active_grid.inventory.get_at(hcell.x,hcell.y),active_grid.stash_access)
				if preview.mark=="add" or preview.mark=="swap":
					# Keep the carried part small. Never stretch it to the size of the host.
					var cell_box := active_grid._rect_at(hcell)
					_drag_box = Rect2(grid_offset+cell_box.position,cell_box.size).grow(-1)
				else:
					rot = preview.rotation
					_drag_box = Rect2((grid_offset + box.position).round(),box.size).grow(-2)
		# The inset icon can miss the pointer by two pixels on a grid seam.
		# Keep hit testing on the original grid; only recenter the carried art.
		if GearCraft.PARTS.has(carried.def_id) and (active_grid==null or not _drag_box.has_point(pointer-global_position)):
			_drag_box = Rect2((pointer-global_position).round()-Vector2(12,12),Vector2(24,24))
		_drag_id = carried.def_id
		_drag_rot = rot
		_drag_tint = Color(1.0, 1.0, 1.0, 0.92) if fits else Color(1.0, 0.78, 0.78, 0.80)
		queue_redraw()
		return
	if not _drag_id.is_empty():
		_targets.clear()
		_drag_id = ""
		queue_redraw()
	if is_instance_valid(discovery) and discovery.is_visible_in_tree():
		_card.hide()
		_tip_item = null
		return
	var item: ItemInstance
	if in_window:
		if grid is LootContentsView and focused_item: item = grid.selected_item()
		elif docked and grid is LootContentsView and grid.inventory != null and grid._pointer_uid >= 0:
			# Match the GUI event position for virtual cursors as well as the system mouse.
			item = grid.inventory.get_by_uid(grid._pointer_uid)
		elif grid != null: item = grid.pointed_item()
		elif slot != null: item = slot.item
	# The gift and socket already have inline details. Keep both drag endpoints exposed.
	if guided_fitting and (slot is WeaponSocketSlot or (item != null and item.def_id == "mod_brass_shroud")):
		dismiss()
		return
	if not in_window or (item == null and slot == null):
		_tip_source = null
		_tip_item = null
		_card.hide()
		return
	if docked:
		_tip_source=hover
		_tip_item=item
		_card.hide()
		return
	var changed := _tip_source != hover or _tip_item != item
	var build_hash := hash([item.affixes,item.sockets,item.quality]) if item!=null and item.searched else 0
	var details_changed := item != null and (_revealed != item.searched or _count != item.count or _durability != item.durability or _insured != item.insured or _rotated != item.rotated or _build_hash != build_hash)
	if changed or details_changed:
		if changed:
			_expanded = false
			if not _card.visible: _wait = 0.15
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
	# A full trait list plus the insurance line can leave less than the normal margin.
	if not _hero.visible and _stats.visible and _card.size.y > size.y - 6:
		_stats.add_theme_constant_override("separation",1)
		_card.reset_size()
	if _hero.visible:
		# Reserve the actual height of translated text before allocating the painting.
		var text_height := _card.get_minimum_size().y - _hero.custom_minimum_size.y
		var target := minf(size.y - 6, text_height + _painting_height)
		if _card.custom_minimum_size.y != target:
			_card.custom_minimum_size.y = target
			_card.reset_size()
	var source := owner_panel.get_rect()
	var limit := size - _card.size - Vector2(3,3)
	var at := mouse + Vector2(12,12)
	if equipment_panel != null and equipment_panel.is_visible_in_tree() and pack_panel!=null:
		var right := equipment_panel.get_rect()
		limit.x = minf(limit.x,right.position.x - 4 - _card.size.x)
		# Both sidebars leave the same strip for a card. Never place it on the hunter.
		if owner_panel == pack_panel or owner_panel == equipment_panel:
			at.x = floorf((pack_panel.get_rect().end.x + right.position.x - _card.size.x)/2)
		else:
			at.x = source.position.x - _card.size.x - 4
		if _card.size.y > right.size.y:
			at.y = right.get_center().y - _card.size.y * 0.5
		else:
			at.y = clampf(mouse.y - _card.size.y*0.32,right.position.y,right.end.y-_card.size.y)
	elif beside_item or equipment_panel != null:
		if equipment_panel!=null: at.x = 4 if mouse.x>size.x/2 else limit.x
		elif source.end.x+4 <= limit.x: at.x = source.end.x+4
		elif source.position.x-_card.size.x-4 >= 3: at.x = source.position.x-_card.size.x-4
		elif mouse.x+12 > limit.x: at.x = mouse.x-_card.size.x-12
		at.y = mouse.y-_card.size.y*0.32
	elif at.y > limit.y:
		at.y = mouse.y-_card.size.y-10
	_card.position = at.clamp(Vector2(3,3),limit.max(Vector2(3,3))).round()


func _draw() -> void:
	if _drag_id.is_empty(): return
	if not _return_id.is_empty():
		# Show where the old part will land, including the cell vacated by its replacement.
		draw_rect(_return_box,GearUI.RECESS)
		InventorySkin.draw_item(self,_return_id,_return_box.grow(-2),false,Color("#ffffffc6"))
		Feedback.target(self,_return_box,InventorySkin.GOLD,false)
		Feedback.badge(self,_return_box.position+Vector2(3,3),"swap",InventorySkin.GOLD)
	var icon := _drag_box
	for cue in _targets:
		var rect: Rect2 = cue.box
		Feedback.target(self,rect,cue.tone,cue.hot)
		if cue.hot and not _blocked_fit.is_empty():
			var why:=Loc.t(_blocked_fit)
			var wide:=minf(272,InventorySkin.FONT.get_string_size(why,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+10)
			var pos:=Vector2(clampf(rect.get_center().x-wide*.5,3,size.x-wide-3),maxf(3,rect.position.y-20)).floor()
			draw_rect(Rect2(pos,Vector2(wide,16)),GearUI.INK)
			draw_string(InventorySkin.FONT,pos+Vector2(0,12),why,HORIZONTAL_ALIGNMENT_CENTER,wide,10,InventorySkin.DANGER)
		if cue.hot and GearCraft.PARTS.has(_drag_id):
			# Keep the old fitting, weapon silhouette and socket effect readable.
			if rect.size.x>48 and rect.position.x>40:
				icon.position = Vector2(rect.position.x-38,rect.get_center().y-12).round()
				var nose := Vector2(rect.position.x-6,rect.get_center().y).round()
				for i in 3: draw_rect(Rect2(nose+Vector2(-i,-i),Vector2(1,2*i+1)),cue.tone)
			else:
				icon.position = Vector2(rect.get_center().x-12,rect.position.y-29).round().clamp(Vector2(3,8),size-Vector2(31,27))
		elif not cue.hot:
			var pin := Vector2(rect.end.x-8,rect.position.y+8) if rect.size.x>48 else rect.position+Vector2(5,5)
			Feedback.badge(self,pin,cue.mark,cue.tone)
	var tone := InventorySkin.DANGER if _drag_mark=="block" else (InventorySkin.GOLD if _drag_mark=="" else InventorySkin.SAFE)
	draw_rect(icon.grow(1),Color("#0d0d19eb"))
	InventorySkin.corners(self,icon.grow(1),tone)
	InventorySkin.draw_item(self,_drag_id,icon,_drag_rot,_drag_tint)
	if not _drag_mark.is_empty():
		var pin := Vector2(icon.end.x+1,icon.position.y-2).clamp(Vector2(6,6),size-Vector2(6,6))
		Feedback.badge(self,pin,_drag_mark,tone)
