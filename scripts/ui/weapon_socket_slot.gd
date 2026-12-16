class_name WeaponSocketSlot
extends EquipmentSlot

var _outline: Texture2D

var guided := false
var plate: PanelContainer
var _settle: Tween
var _remaining := 0.0
var weapon: ItemInstance
var socket_key: String


func bind_socket(gun: ItemInstance, socket: String, at_home: bool) -> void:
	weapon = gun
	socket_key = socket
	key = "primary"
	caption = GearCraft.SLOT_NAMES[socket]
	stash_access = at_home
	for id: String in GearCraft.PARTS:
		if GearCraft.PARTS[id][1] == socket:
			_outline = InventorySkin.item_icon(id)
			break
	fittings_only = true
	custom_minimum_size = Vector2(27,27)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	refresh()


func drop_rect() -> Rect2:
	return plate.get_global_rect() if is_instance_valid(plate) else get_global_rect()


func preview_accepts(carried: ItemInstance) -> bool:
	return accepts(carried) and TarkovGridView.install_held_part(weapon,stash_access,true).ok


func is_replacement(_carried: ItemInstance) -> bool:
	return item!=null


func _pulse(left: float) -> void:
	_remaining = left
	queue_redraw()


func refresh() -> void:
	var prior := item.uid if item!=null else -1
	var record: Dictionary = weapon.sockets.get(socket_key,{})
	var cursor := ItemInstance._next_uid
	item = ItemInstance.from_dict(record) if not record.is_empty() else null
	ItemInstance._next_uid = cursor
	if is_visible_in_tree() and prior!=(item.uid if item!=null else -1):
		if _settle and _settle.is_valid(): _settle.kill()
		_settle = create_tween()
		_settle.tween_method(_pulse,.48,0.0,.48)
	accessibility_name = caption + (" · 空槽" if item == null else " · "+str(ItemDB.get_item(item.def_id).name))
	fitting_context = "拖到背包卸下"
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
	if event.is_action_pressed("ui_accept"):
		accept_event()
		if not TarkovGridView.drag_state.is_empty(): drop_held_item()
		elif item != null:
			var result := GameState.strip_parts(weapon,GameState.backpack,socket_key,stash_access)
			UiFeedback.result(self,result.ok,"sfx_fit")
			fitting_finished.emit(result.msg,result.ok)
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT): return
	var active := TarkovGridView.drag_state
	if event.pressed and active.is_empty() and item != null:
		TarkovGridView.drag_state = {"inst":item,"source_view":self,"socket_weapon":weapon,
			"socket_key":socket_key,"fresh_press":true,"cur_rot":item.rotated,"grab_cell":Vector2i.ZERO}
		AudioManager.play_sfx("sfx_pack",-8.0,0.15)
	elif not event.pressed and not active.is_empty():
		if active.source_view == self:
			TarkovGridView.release_drag_at(self,get_global_transform() * event.position)
		else:
			drop_held_item()
	queue_redraw()
	accept_event()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT] and TarkovGridView.drag_state.get("source_view") == self:
		TarkovGridView.cancel_drag_restore()
		queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO,size)
	var held: bool = TarkovGridView.drag_state.get("source_view") == self
	if item != null and not held:
		InventorySkin.item_slot(self,box,item)
		InventorySkin.draw_icon(self,InventorySkin.item_icon(item.def_id),box.grow(-4),false,Color.WHITE,2.0,true)
	else:
		InventorySkin.slot(self,box,GearUI.SLOT,GearUI.SEAM)
		InventorySkin.draw_icon(self,_outline,box.grow(-4),false,Color(0.75,0.73,0.85,0.48),2.0,true)
	var riding: ItemInstance=TarkovGridView.drag_state.get("inst")
	if riding and not held and accepts(riding):
		var tone := InventorySkin.SAFE if preview_accepts(riding) else InventorySkin.DANGER
		draw_rect(box.grow(-1),Color(tone,.13))
		InventorySkin.corners(self,box,tone)
	if guided and TarkovGridView.drag_state.is_empty() and (AudioManager.reduce_flash or fmod(Time.get_ticks_msec()*.001,1.6)>.65):
		InventorySkin.focus_brackets(self,box)
		InventorySkin.chevrons(self,Vector2(-19,floorf(size.y*.5)))
	if item!=null and not held and item.insured:
		draw_texture_rect(InventorySkin.symbol("safe"),Rect2(size.x-12,1,11,11),false,InventorySkin.GOLD)
	if _remaining>0.0:
		preload("res://scripts/ui/slot_feedback.gd").arrival(self,box,InventorySkin.SAFE if item!=null else InventorySkin.GOLD,_remaining)
	if is_hovered() or has_focus():
		var carried: ItemInstance = TarkovGridView.drag_state.get("inst")
		var tint := InventorySkin.GOLD if carried == null or held else (InventorySkin.SAFE if preview_accepts(carried) else InventorySkin.DANGER)
		InventorySkin.corners(self,box,tint)
