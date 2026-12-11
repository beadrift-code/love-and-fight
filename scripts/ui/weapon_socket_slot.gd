class_name WeaponSocketSlot
extends EquipmentSlot

var weapon: ItemInstance
var socket_key: String


func bind_socket(gun: ItemInstance, socket: String, at_home: bool) -> void:
	weapon = gun
	socket_key = socket
	key = "primary"
	caption = GearCraft.SLOT_NAMES[socket]
	stash_access = at_home
	fittings_only = true
	custom_minimum_size = Vector2(27,27)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	refresh()


func refresh() -> void:
	var record: Dictionary = weapon.sockets.get(socket_key,{})
	var cursor := ItemInstance._next_uid
	item = ItemInstance.from_dict(record) if not record.is_empty() else null
	ItemInstance._next_uid = cursor
	accessibility_name = caption + (" · 空槽" if item == null else " · "+str(ItemDB.get_item(item.def_id).name))
	fitting_context = "拖到物品栏卸下"
	tooltip_text = fitting_context if item != null else "拖入对应配件"
	queue_redraw()


func accepts(part: ItemInstance) -> bool:
	return not TarkovGridView.drag_state.has("socket_weapon") and GearCraft.PARTS.has(part.def_id) \
		and GearCraft.PARTS[part.def_id][1] == socket_key and GameState.fitting_problem(weapon,part,true).is_empty()


func drop_held_item() -> void:
	if TarkovGridView.drag_state.is_empty(): return
	var part: ItemInstance = TarkovGridView.drag_state.inst
	var result := TarkovGridView.install_held_part(weapon,stash_access) if accepts(part) else {"ok":false,"msg":"配件与此插槽不匹配"}
	UiFeedback.result(self,result.ok,"sfx_fit")
	fitting_finished.emit(result.msg,result.ok)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT): return
	var active := TarkovGridView.drag_state
	if event.pressed and active.is_empty() and item != null:
		TarkovGridView.drag_state = {"inst":item,"source_view":self,"socket_weapon":weapon,
			"socket_key":socket_key,"cur_rot":item.rotated,"grab_cell":Vector2i.ZERO}
		AudioManager.play_sfx("sfx_pack",-8.0,0.15)
	elif not event.pressed and not active.is_empty():
		if active.source_view == self:
			TarkovGridView.release_drag_at(self,get_global_transform() * event.position)
		else:
			drop_held_item()
	queue_redraw()
	accept_event()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO,size)
	var held: bool = TarkovGridView.drag_state.get("source_view") == self
	if item != null and not held:
		InventorySkin.item_slot(self,box,item)
		InventorySkin.draw_icon(self,InventorySkin.item_icon(item.def_id),box.grow(-4),false,Color.WHITE,2.0,true)
	else:
		InventorySkin.slot(self,box,InventorySkin.WELL,InventorySkin.LINE)
		InventorySkin.draw_icon(self,InventorySkin.symbol("primary"),box.grow(-7),false,InventorySkin.MUTED)
	if is_hovered() or has_focus():
		var carried: ItemInstance = TarkovGridView.drag_state.get("inst")
		var tint := InventorySkin.GOLD if carried == null or held else (InventorySkin.SAFE if accepts(carried) else InventorySkin.DANGER)
		InventorySkin.corners(self,box,tint)
