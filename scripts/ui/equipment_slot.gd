class_name EquipmentSlot
extends BaseButton

const GearUI := preload("res://scripts/ui/gear_ui.gd")

signal unequip_requested(key: String)
signal part_transfer_requested(item: ItemInstance)
signal fitting_finished(message: String, ok: bool)

var inlaid := false
var reviewed := false
var key: String
var caption: String
var item: ItemInstance
var stash_access := false
var fittings_only := false
var fitting_context := ""
var open_weapon_page: Callable
var _mouse_press := false
var _mark: AtlasTexture


func _ready() -> void:
	add_to_group(&"inventory_drop_slot")


func drop_rect() -> Rect2:
	return get_global_rect()


func preview_accepts(carried: ItemInstance) -> bool:
	if not accepts(carried) or TarkovGridView.drag_state.has("socket_weapon"): return false
	if not GearCraft.PARTS.has(carried.def_id): return true
	return TarkovGridView.install_held_part(item,stash_access,true).ok


func is_replacement(carried: ItemInstance) -> bool:
	return item!=null and GearCraft.PARTS.has(carried.def_id) and item.sockets.has(GearCraft.PARTS[carried.def_id][1])


func configure(slot_key: String, title: String) -> void:
	key = slot_key
	caption = title
	_mark = InventorySkin.symbol("charm" if key.begins_with("acc") else key)
	custom_minimum_size = Vector2(27,27)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	pressed.connect(_activate)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	refresh()


func refresh() -> void:
	var previous := item
	item = GameState.equip_slots.get(key)
	if item != null and item != previous and is_inside_tree(): UiFeedback.mark_result(self, true)
	accessibility_name = caption
	accessibility_description = "空槽"
	if item != null:
		accessibility_name += "，" + str(ItemDB.get_item(item.def_id).get("name", item.def_id))
		accessibility_description = ItemDB.grade_name(item.display_grade(),ItemDB.get_item(item.def_id).cat)
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO,size)
	var hovered := is_hovered() or has_focus()
	var down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var travel := Vector2.DOWN if down else Vector2.ZERO
	if item == null:
		if inlaid: InventorySkin.inlaid_slot(self,box)
		else: InventorySkin.slot(self,box,GearUI.SLOT.lightened(0.055) if hovered else GearUI.SLOT)
		draw_texture_rect(_mark,Rect2(((size-Vector2(16,16))/2).round() + travel,Vector2(16,16)),false,Color("#787084"))
	else:
		if inlaid: InventorySkin.inlaid_slot(self,box,item)
		else: InventorySkin.item_slot(self,box,item)
		var frame := Rect2(box.position + travel,box.size).grow(-3)
		var art := InventorySkin.equipment_picture(item.def_id,frame.size)
		if key in ["primary","secondary"]:
			InventorySkin.weapon_thumbnail(self,art,frame.grow(1))
		elif art != null and key in ["helmet","armor","legs"]:
			InventorySkin.draw_icon(self,art,frame,false,Color.WHITE,2.0)
		else:
			InventorySkin.draw_item(self,item.def_id,frame)
		InventorySkin.condition_bar(self,box,item)
		if inlaid and key in ["primary","secondary"]:
			var keys := GearCraft.sockets_for(ItemDB.get_item(item.def_id))
			for i in keys.size():
				var pos := Vector2(size.x-5-6*i,size.y-5)
				draw_circle(pos,2.5,InventorySkin.RECESS_C)
				draw_circle(pos,1.8,InventorySkin.GILT)
				draw_circle(pos,1.1,InventorySkin.HEADING if item.sockets.has(keys[i]) else InventorySkin.RECESS_C)
		if item.insured:
			draw_texture_rect(InventorySkin.symbol("safe"),Rect2(size.x-12,1,11,11),false,InventorySkin.SAFE if item.starter_cover else InventorySkin.GOLD)
	if hovered or (inlaid and reviewed and TarkovGridView.drag_state.is_empty()):
		var highlight := InventorySkin.GOLD
		if not TarkovGridView.drag_state.is_empty():
			var carried: ItemInstance = TarkovGridView.drag_state.inst
			highlight = InventorySkin.SAFE if preview_accepts(carried) else InventorySkin.DANGER
		InventorySkin.corners(self,box.grow(-1 if down else 0),highlight)


func accepts(carried: ItemInstance) -> bool:
	var category: String = ItemDB.get_item(carried.def_id).get("cat","")
	if category == "mod":
		return key in ["primary","secondary"] and GameState.fitting_problem(item,carried,true).is_empty()
	if fittings_only: return false
	if category == "weapon": return key in ["primary","secondary"]
	if category == "accessory": return key.begins_with("acc")
	return category == key


func _activate() -> void:
	if not TarkovGridView.drag_state.is_empty():
		drop_held_item()
		return
	if item != null and not fittings_only:
		if key in ["primary","secondary"] and open_weapon_page.is_valid():
			if GearCraft.sockets_for(ItemDB.get_item(item.def_id)).is_empty(): _open_actions(true)
			else: open_weapon_page.call(item)
		else: _open_actions(true)


func drop_held_item() -> void:
	if TarkovGridView.drag_state.is_empty(): return
	var carried: ItemInstance = TarkovGridView.drag_state.inst
	if GearCraft.PARTS.has(carried.def_id) and key in ["primary","secondary"]:
		var result := TarkovGridView.install_held_part(item,stash_access)
		UiFeedback.result(self,result.ok,"sfx_fit")
		fitting_finished.emit(result.msg,result.ok)
	elif accepts(carried):
		var source: TarkovGridView = TarkovGridView.drag_state.source_view
		TarkovGridView.cancel_drag_restore()
		if is_instance_valid(source): source.equip_instance(carried,key)
	else:
		UiFeedback.result(self,false,"")
	queue_redraw()


func _open_actions(anchor_to_slot: bool) -> void:
	var selected := item
	var unequip := func():
		if GameState.equip_slots.get(key) == selected: unequip_requested.emit(key)
	var transfer := func(): part_transfer_requested.emit(selected)
	InventorySkin.weapon_menu(self, selected, GameState.backpack, "卸下装备", unequip,
		transfer if part_transfer_requested.has_connections() and not selected.sockets.is_empty() else Callable(),
		stash_access, anchor_to_slot, Vector2.INF,
		open_weapon_page.bind(selected) if open_weapon_page.is_valid() else Callable())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: _mouse_press = true
		else: set_deferred("_mouse_press",false)
	elif event is InputEventKey or event is InputEventJoypadButton: _mouse_press = false
	if fittings_only: return
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y and item!=null and TarkovGridView.drag_state.is_empty():
		_open_actions(true)
		accept_event()
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT): return
	if not TarkovGridView.drag_state.is_empty():
		TarkovGridView.rotate_active_drag()
	elif item != null:
		if event.shift_pressed and not item.sockets.is_empty():
			var result := GameState.strip_parts(item,GameState.backpack,"",stash_access)
			tooltip_text = result.msg
			UiFeedback.result(self, result.ok, "sfx_fit")
		elif not item.sockets.is_empty() or open_weapon_page.is_valid():
			_open_actions(false)
		else:
			unequip_requested.emit(key)
	accept_event()
