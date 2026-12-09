class_name EquipmentSlot
extends Control

signal unequip_requested(key: String)
signal part_transfer_requested(item: ItemInstance)

var key: String
var caption: String
var item: ItemInstance
var stash_access := false
var _mark: AtlasTexture


func configure(slot_key: String, title: String) -> void:
	key = slot_key
	caption = title
	_mark = InventorySkin.symbol("charm" if key.begins_with("acc") else key)
	custom_minimum_size = Vector2(27,27)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	refresh()


func refresh() -> void:
	item = GameState.equip_slots.get(key)
	accessibility_name = caption
	accessibility_description = "空槽"
	if item != null:
		accessibility_name += "，" + str(ItemDB.get_item(item.def_id).get("name", item.def_id))
		accessibility_description = ItemDB.grade_name(item.display_grade(),ItemDB.get_item(item.def_id).cat)
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO,size)
	var hovered := get_viewport().gui_get_hovered_control() == self
	if item == null:
		InventorySkin.slot(self,box,InventorySkin.TILE.lightened(0.055) if hovered else InventorySkin.TILE)
		draw_texture_rect(_mark,Rect2(((size-Vector2(16,16))/2).round(),Vector2(16,16)),false,Color("#787084"))
	else:
		InventorySkin.item_slot(self,box,item)
		InventorySkin.draw_item(self,item.def_id,box.grow(-2))
		InventorySkin.condition_bar(self,box,item)
		if item.insured:
			draw_rect(Rect2(size.x-6,3,3,3),InventorySkin.SAFE)
			draw_rect(Rect2(size.x-5,6,1,1),InventorySkin.SAFE)
	if hovered:
		var highlight := InventorySkin.GOLD
		if not TarkovGridView.drag_state.is_empty():
			var carried: ItemInstance = TarkovGridView.drag_state.inst
			highlight = InventorySkin.SAFE if accepts(carried) else InventorySkin.DANGER
		InventorySkin.corners(self,box,highlight)


func accepts(carried: ItemInstance) -> bool:
	var category: String = ItemDB.get_item(carried.def_id).get("cat","")
	if category == "weapon": return key in ["primary","secondary"]
	if category == "accessory": return key.begins_with("acc")
	return category == key


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed): return
	if not TarkovGridView.drag_state.is_empty():
		var carried: ItemInstance = TarkovGridView.drag_state.inst
		if event.button_index == MOUSE_BUTTON_LEFT and accepts(carried):
			var source: TarkovGridView = TarkovGridView.drag_state.source_view
			TarkovGridView.cancel_drag_restore()
			source.equip_instance(carried,key)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			TarkovGridView.rotate_active_drag()
		queue_redraw()
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT and item != null:
		if event.shift_pressed and not item.sockets.is_empty():
			var result := GameState.strip_parts(item,GameState.backpack,"",stash_access)
			tooltip_text = result.msg
			AudioManager.play_sfx("sfx_reload" if result.ok else "sfx_parry",-6.0)
		elif not item.sockets.is_empty():
			var selected := item
			var unequip := func():
				if GameState.equip_slots.get(key) == selected: unequip_requested.emit(key)
			var transfer := func(): part_transfer_requested.emit(selected)
			InventorySkin.weapon_menu(self,selected,GameState.backpack,"卸下装备",unequip,transfer if part_transfer_requested.has_connections() else Callable(),stash_access)
		else: unequip_requested.emit(key)
		accept_event()
