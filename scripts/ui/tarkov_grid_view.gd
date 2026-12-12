class_name TarkovGridView
extends Control
## Click to pick up/place. While held, the source cells stay reserved until a move commits.

signal case_open_requested(item: ItemInstance)
signal equipment_changed
signal part_transfer_requested(item: ItemInstance)
signal weapon_page_requested(item: ItemInstance)
signal fitting_finished(message: String, ok: bool)
signal carry_changed
signal operation_denied(message: String)
signal item_discarded(inst: ItemInstance)
signal item_hovered(info_text: String)

var cell_px := 18
static var drag_state: Dictionary = {}
var inventory: GridInventory
var stash_category := 0
var quick_target_inv: GridInventory
var quick_transfer_override: Callable
var loot_fitting_source := false
var storage_mode := false
var opened_case_uid := -1
var allow_equip_right_click := true
var stash_access := false
var searching_uid := -1
var search_progress := 0.0
var search_elapsed := 0.0
var _reveal_uid := -1
var _reveal_time := 0.0
var _hover_cell := Vector2i(-1,-1)
var _marked_item: ItemInstance
var _unknown := InventorySkin.symbol("sealed")


static func cancel_drag_restore() -> void:
	if drag_state.is_empty(): return
	var source: Control = drag_state.source_view
	drag_state.clear()
	if is_instance_valid(source):
		source.queue_redraw()
		if source is TarkovGridView: source.carry_changed.emit()


static func rotate_active_drag() -> bool:
	if drag_state.is_empty(): return false
	var item: ItemInstance = drag_state.inst
	if not item.can_rotate(): return false
	var grip: Vector2i = drag_state.grab_cell
	var last_row := item.get_base_size().y - 1
	# The sprite turns clockwise from its base orientation and back on the next press.
	if drag_state.cur_rot:
		drag_state.grab_cell = Vector2i(grip.y, last_row - grip.x)
	else:
		drag_state.grab_cell = Vector2i(last_row - grip.y, grip.x)
	drag_state.cur_rot = not bool(drag_state.cur_rot)
	AudioManager.play_sfx("sfx_pack",-7.0,0.2)
	return true


func _exit_tree() -> void:
	if drag_state.get("source_view") == self: drag_state.clear()


func bind_inventory(inv: GridInventory, target: GridInventory = null, cell := 18) -> void:
	if inventory != inv:
		if inventory != null and inventory.changed.is_connected(queue_redraw):
			inventory.changed.disconnect(queue_redraw)
		inventory = inv
		if inventory != null: inventory.changed.connect(queue_redraw)
	quick_target_inv = target
	cell_px = cell
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(inv.cols*cell+2,inv.rows*cell+2) if inv != null else Vector2.ZERO
	size = custom_minimum_size
	reset_hover()


func reset_hover() -> void:
	_hover_cell = Vector2i(-1,-1)
	_marked_item = null
	queue_redraw()


func _cell_at(point: Vector2) -> Vector2i:
	var cell := Vector2i(((point-Vector2.ONE)/float(cell_px)).floor())
	if inventory == null or cell.x<0 or cell.y<0 or cell.x>=inventory.cols or cell.y>=inventory.rows:
		return Vector2i(-1,-1)
	return cell


func contains_visible_point(point: Vector2) -> bool:
	if inventory == null or not is_visible_in_tree() or not get_global_rect().has_point(point): return false
	var parent := get_parent_control()
	while parent != null:
		if parent.clip_contents and not parent.get_global_rect().has_point(point): return false
		parent = parent.get_parent_control()
	return true


func is_mouse_over() -> bool:
	return contains_visible_point(get_global_mouse_position())


func matches_category(item: ItemInstance) -> bool:
	if stash_category == 0 or item == null: return true
	var cat := str(ItemDB.get_item(item.def_id).get("cat", ""))
	match stash_category:
		1: return not GameState.slot_for_item_cat(cat).is_empty()
		2: return cat in ["ammo", "consumable", "tool", "keycard"]
		3: return cat in ["loot", "gift", "corpse"]
		4: return cat == "mod"
	return true


func pointed_item() -> ItemInstance:
	var cell := _cell_at(get_local_mouse_position())
	var item := inventory.get_at(cell.x,cell.y) if cell.x>=0 else null
	return item if matches_category(item) else null


func item_screen_center(item: ItemInstance) -> Vector2:
	var box := _rect_at(Vector2i(item.gx, item.gy), item.get_size())
	return get_global_transform_with_canvas() * box.get_center()


func flash_revealed_item(item: ItemInstance) -> void:
	_reveal_uid = item.uid
	_reveal_time = 0.46
	queue_redraw()


func _process(delta: float) -> void:
	if inventory == null or not is_visible_in_tree(): return
	if _reveal_time > 0.0:
		_reveal_time = maxf(0.0, _reveal_time - delta)
		queue_redraw()
	var dragging := not drag_state.is_empty()
	var hovered := is_mouse_over() if dragging else (get_viewport().gui_get_hovered_control() == self)
	var cell := _cell_at(get_local_mouse_position()) if hovered else Vector2i(-1,-1)
	var item := inventory.get_at(cell.x,cell.y) if cell.x>=0 else null
	if not matches_category(item): item = null
	if cell != _hover_cell or item != _marked_item or (hovered and dragging):
		_hover_cell = cell
		if item != _marked_item:
			_marked_item = item
			if item != null and item_hovered.has_connections(): _emit_item_tooltip(item)
		queue_redraw()


func _emit_item_tooltip(item: ItemInstance) -> void:
	if not item.searched:
		item_hovered.emit("未鉴定物品 · 鉴定后可收取")
		return
	var data := ItemDB.get_item(item.def_id)
	var dims := item.get_size()
	var wear := " | 耐久 %.0f/%.0f" % [item.durability,item.get_max_durability()] if item.get_max_durability()>0 else ""
	item_hovered.emit("%s ×%d (%d×%d | %.1fkg | %s%s)\n%s" % [
		data.get("name",item.def_id),item.count,dims.x,dims.y,
		item.get_weight_kg(),GameState.format_money(item.unit_value()*item.count),wear,data.get("desc","")])


func _gui_input(event: InputEvent) -> void:
	if inventory == null or not (event is InputEventMouseButton): return
	if not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not drag_state.is_empty():
			_try_commit_drag_release_globally(get_global_transform() * event.position)
			accept_event()
		return
	var cell := _cell_at(event.position)
	if cell.x<0: return
	if not matches_category(inventory.get_at(cell.x, cell.y)): return
	_hover_cell = cell
	if event.button_index == MOUSE_BUTTON_LEFT:
		var hit := inventory.get_at(cell.x,cell.y)
		if event.double_click and hit != null and inventory == GameState.stash and StashCases.TYPES.has(hit.def_id):
			cancel_drag_restore()
			case_open_requested.emit(hit)
		elif event.double_click and hit != null and hit.searched and allow_equip_right_click and not storage_mode:
			var dbl_slot := GameState.slot_for_item_def(hit.def_id)
			if not dbl_slot.is_empty():
				cancel_drag_restore()
				equip_instance(hit, dbl_slot)
			else:
				_handle_left_click(cell.x, cell.y)
		elif (event.shift_pressed or (event.ctrl_pressed and not weapon_page_requested.has_connections())) and drag_state.is_empty():
			_quick_transfer_at(cell.x,cell.y)
		else:
			_handle_left_click(cell.x,cell.y)
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if not drag_state.is_empty(): rotate_active_drag()
		elif event.shift_pressed:
			var gear := inventory.get_at(cell.x,cell.y)
			if gear != null and gear.searched and not gear.sockets.is_empty():
				var result := GameState.strip_parts(gear,inventory,"",stash_access)
				item_hovered.emit(result.msg)
				AudioManager.play_sfx("sfx_fit" if result.ok else "sfx_reject",-6.0)
		elif event.alt_pressed:
			var item := inventory.get_at(cell.x,cell.y)
			if item != null and item.searched and inventory.split_stack(item.uid):
				AudioManager.play_sfx("sfx_pack",-8.0,0.15)
		else: _handle_right_click(cell.x,cell.y)
		queue_redraw()
		accept_event()


func _try_commit_drag_release_globally(mpos := Vector2.INF) -> void:
	release_drag_at(self,mpos if mpos.is_finite() else get_global_mouse_position())


static func release_drag_at(source: Control, mpos: Vector2) -> void:
	if drag_state.is_empty(): return
	var root_win: Node = source.get_parent()
	while root_win != null and not (root_win is CanvasLayer) and root_win.get_parent() != source.get_tree().root:
		root_win = root_win.get_parent()
	if root_win == null:
		root_win = source.get_tree().current_scene
	# 1. Check EquipmentSlot drop target on press-drag-release
	var target_slot := _find_equip_slot_at(root_win, mpos)
	if target_slot != null:
		if not drag_state.has("socket_weapon") or target_slot != source: target_slot.drop_held_item()
		return
	# 2. Check TarkovGridView drop target on press-drag-release (if moved to another grid or cell)
	var target_grid := _find_grid_view_at(root_win, mpos)
	if target_grid != null:
		var tcell := target_grid._cell_at(target_grid.get_global_transform().affine_inverse() * mpos)
		if tcell.x >= 0:
			var press_v: Variant = drag_state.get("press_view")
			var press_c: Vector2i = drag_state.get("press_cell", Vector2i(-99, -99))
			if target_grid != press_v or tcell != press_c:
				target_grid._hover_cell = tcell
				target_grid._handle_left_click(tcell.x, tcell.y)


static func _find_grid_view_at(node: Node, global_pt: Vector2) -> TarkovGridView:
	if node == null: return null
	if node is TarkovGridView:
		var gv := node as TarkovGridView
		if gv.contains_visible_point(global_pt):
			return gv
	for ch in node.get_children():
		var found := _find_grid_view_at(ch, global_pt)
		if found != null: return found
	return null


static func _find_equip_slot_at(node: Node, global_pt: Vector2) -> EquipmentSlot:
	if node == null: return null
	if node is EquipmentSlot:
		var es := node as EquipmentSlot
		if es.is_visible_in_tree() and es.get_global_rect().has_point(global_pt):
			return es
	for ch in node.get_children():
		var found := _find_equip_slot_at(ch, global_pt)
		if found != null: return found
	return null


func rotate_hovered_item_in_place() -> bool:
	if inventory == null or not drag_state.is_empty() or get_viewport().gui_get_hovered_control() != self: return false
	var it := pointed_item()
	if it == null or not it.searched or not it.can_rotate(): return false
	if not inventory.place_instance(it,it.gx,it.gy,not it.rotated): return false
	AudioManager.play_sfx("sfx_pack",-7.0,0.2)
	if item_hovered.has_connections(): _emit_item_tooltip(it)
	return true


func _reserved_at_home(item: ItemInstance) -> bool:
	if not FirstDay.reserved(item) or (not stash_access and FirstDay.stage() == "rescue"): return false
	operation_denied.emit("封渊晶核已为救援和首拍留存")
	return true


func discard_hovered_item() -> bool:
	if inventory == null: return false
	if inventory == GameState.stash:
		if (get_viewport().gui_get_hovered_control() == self or is_mouse_over()) and pointed_item() != null:
			operation_denied.emit("仓库内物品不可直接丢弃")
		return false
	if not drag_state.is_empty():
		if drag_state.get("source_view") == self:
			var held: ItemInstance = drag_state.get("inst")
			if held != null and held.searched and inventory.get_by_uid(held.uid) == held:
				if _reserved_at_home(held): return false
				cancel_drag_restore()
				inventory.remove_by_uid(held.uid)
				item_discarded.emit(held)
				AudioManager.play_sfx("sfx_pack",-6.0,0.1)
				return true
		return false
	if get_viewport().gui_get_hovered_control() != self and not is_mouse_over(): return false
	var it := pointed_item()
	if it == null or not it.searched: return false
	if _reserved_at_home(it): return false
	inventory.remove_by_uid(it.uid)
	item_discarded.emit(it)
	AudioManager.play_sfx("sfx_pack",-6.0,0.1)
	return true


func _merge_space(item: ItemInstance, target: ItemInstance) -> int:
	if target == null or target == item or not inventory.accepts_stack(target) or not item.can_stack_with(target): return 0
	return maxi(0,int(ItemDB.get_item(item.def_id).get("max_stack",1))-target.count)


static func is_fitting_drop(part: ItemInstance, weapon: ItemInstance) -> bool:
	return weapon != null and GearCraft.PARTS.has(part.def_id) and ItemDB.get_item(weapon.def_id).cat == "weapon"


static func install_held_part(weapon: ItemInstance, include_stash: bool) -> Dictionary:
	if drag_state.has("socket_weapon"): return {"ok":false,"msg":"请先把配件拖回背包"}
	var source_view := drag_state.get("source_view") as TarkovGridView
	var origin: GridInventory = drag_state.get("source_inv")
	var open_loot: GridInventory
	if is_instance_valid(source_view) and source_view.loot_fitting_source and source_view.is_visible_in_tree():
		if source_view.inventory == origin: open_loot = origin
	var result := GameState.fit_part(weapon,drag_state.get("inst"),origin,include_stash,open_loot,true)
	if result.ok: cancel_drag_restore()
	return result


func _handle_left_click(cx: int, cy: int) -> void:
	var target := inventory.get_at(cx,cy)
	if _reserved_at_home(target): return
	if not matches_category(target): return
	if drag_state.is_empty():
		if target == null or not target.searched: return
		drag_state = {
			"inst": target, "source_view": self, "source_inv": inventory,
			"cur_rot": target.rotated, "grab_cell": Vector2i(cx - target.gx, cy - target.gy),
			"press_view": self, "press_cell": Vector2i(cx, cy),
		}
		carry_changed.emit()
		AudioManager.play_sfx("sfx_pack",-8.0,0.15)
	else:
		if drag_state.has("socket_weapon"):
			var fitting: ItemInstance = drag_state.inst
			var result := GameState.remove_fitting_at(drag_state.socket_weapon,drag_state.socket_key,
				fitting.uid,inventory,Vector2i(cx,cy),stash_access)
			if result.ok: cancel_drag_restore()
			UiFeedback.result(self,result.ok,"sfx_fit")
			fitting_finished.emit(result.msg,result.ok)
			return
		var item: ItemInstance = drag_state.inst
		var source: GridInventory = drag_state.source_inv
		if source.get_by_uid(item.uid) != item:
			cancel_drag_restore()
			return
		if is_fitting_drop(item,target):
			var result := install_held_part(target,stash_access)
			UiFeedback.result(self,result.ok,"sfx_fit")
			fitting_finished.emit(result.msg,result.ok)
			queue_redraw()
			return
		var rot: bool = drag_state.cur_rot
		var origin: Vector2i = Vector2i(cx, cy) - drag_state.grab_cell
		var amount := mini(item.count,_merge_space(item,target))
		if amount > 0:
			target.cost_basis += item.cost_for(amount)
			target.count += amount
			target.raid_count += item.take_units(amount)
			if item.count == 0:
				source.remove_by_uid(item.uid)
				cancel_drag_restore()
			else:
				source.changed.emit()
			inventory.changed.emit()
			_play_transfer_sound(target,source,inventory,-8.0)
		elif not inventory.accepts_def(item.def_id):
			operation_denied.emit(_rejection(item.def_id))
			AudioManager.play_sfx("sfx_reject",-9.0,0.1)
		elif inventory.can_place(item,origin.x,origin.y,rot):
			if source != inventory: source.remove_by_uid(item.uid)
			inventory.place_instance(item,origin.x,origin.y,rot)
			cancel_drag_restore()
			_play_transfer_sound(item,source,inventory,-6.0)
		else:
			AudioManager.play_sfx("sfx_reject",-9.0,0.1)
	queue_redraw()


func equip_instance(hit: ItemInstance, slot: String) -> void:
	if not allow_equip_right_click or inventory.get_by_uid(hit.uid) != hit: return
	var previous: ItemInstance = GameState.equip_slots.get(slot)
	var origin_index := inventory.items.find(hit)
	var previous_cell := Vector2i(previous.gx,previous.gy) if previous != null else Vector2i.ZERO
	var previous_rotated := previous != null and previous.rotated
	inventory.remove_by_uid(hit.uid)
	var result := {"ok":false,"msg":"空间不足，请先整理携具"}
	if previous == null:
		if GameState.carrier_contents_fit(slot, hit.def_id):
			result = GameState.change_equipped(slot,hit,stash_access)
	else:
		for target: GridInventory in [inventory, quick_target_inv, GameState.rig_inv]:
			if target == null or not target.try_place_instance_auto(previous): continue
			if GameState.carrier_contents_fit(slot, hit.def_id):
				result = GameState.change_equipped(slot,hit,stash_access)
				if result.ok: break
			target.remove_by_uid(previous.uid)
	if not result.ok:
		if previous != null:
			previous.gx = previous_cell.x
			previous.gy = previous_cell.y
			previous.rotated = previous_rotated
		inventory.items.insert(origin_index,hit)
		inventory.changed.emit()
		operation_denied.emit(result.msg)
		return
	AudioManager.play_sfx("sfx_fit",-5.0,0.1)
	equipment_changed.emit()


func _handle_right_click(cx: int, cy: int) -> void:
	var hit := inventory.get_at(cx,cy)
	if _reserved_at_home(hit): return
	if hit == null or not hit.searched: return
	if inventory == GameState.stash and StashCases.TYPES.has(hit.def_id):
		case_open_requested.emit(hit)
		return
	if storage_mode:
		_quick_transfer_at(cx,cy)
		return
	var cat := str(ItemDB.get_item(hit.def_id).get("cat",""))
	var slot := GameState.slot_for_item_def(hit.def_id)
	if cat == "mod": return
	var carried_inventory := inventory in [GameState.backpack,GameState.stash,GameState.rig_inv,GameState.safe_box]
	var can_inspect := cat == "weapon" and weapon_page_requested.has_connections()
	if carried_inventory and (can_inspect or not hit.sockets.is_empty()):
		var equip := allow_equip_right_click and not slot.is_empty()
		var primary := func():
			if inventory.get_by_uid(hit.uid) != hit: return
			if equip: equip_instance(hit,slot)
			else: _quick_transfer_at(hit.gx,hit.gy)
		var transfer := func(): part_transfer_requested.emit(hit)
		var inspect := func(): weapon_page_requested.emit(hit)
		var eq_verb := "装备至副手" if slot == "secondary" else "装备至主手"
		InventorySkin.weapon_menu(self,hit,inventory,eq_verb if equip else "快速转移",primary,
			transfer if part_transfer_requested.has_connections() else Callable(),stash_access,false,Vector2.INF,
			inspect if can_inspect and UiFeedback.navigating else Callable())
		return
	if allow_equip_right_click and not slot.is_empty():
		equip_instance(hit,slot)
		return
	if cat == "consumable":
		var player := get_tree().get_first_node_in_group("player") as PlayerSide
		if player != null:
			player.try_drink_potion(hit.def_id)
			return
	_quick_transfer_at(cx,cy)


func _rejection(id: String) -> String:
	if StashCases.TYPES.has(id): return "收纳箱只能摆在庄园仓库中"
	if inventory == GameState.keychain: return "钥匙串仅限收纳钥匙、门禁卡与开锁器具"
	return "此箱不能收纳这种物品"


func _play_transfer_sound(item: ItemInstance, source: GridInventory, target: GridInventory, volume: float) -> void:
	if target == GameState.safe_box and source != target:
		if inventory == target: flash_revealed_item(item)
		AudioManager.play_sfx("sfx_safe_lock",-5.0,0.02,300)
	else:
		AudioManager.play_sfx("sfx_pack",volume,0.12)


func _quick_transfer_at(cx: int, cy: int) -> void:
	var hit := inventory.get_at(cx,cy)
	if _reserved_at_home(hit): return
	if hit == null or not hit.searched:
		return
	if quick_transfer_override.is_valid():
		quick_transfer_override.call(hit)
		return
	if not storage_mode and inventory != GameState.keychain and ItemDB.is_keychain_item(hit.def_id):
		if inventory.transfer_to(hit, GameState.keychain) > 0:
			AudioManager.play_sfx("sfx_pack",-7.0,0.15)
			return
	if inventory.transfer_to(hit,quick_target_inv)>0:
		_play_transfer_sound(hit,inventory,quick_target_inv,-7.0)
	elif storage_mode:
		if quick_target_inv == null: operation_denied.emit("请先打开收纳箱")
		elif not quick_target_inv.accepts_def(hit.def_id): operation_denied.emit(_rejection(hit.def_id))
		else: operation_denied.emit("目标格子已满")


func _rect_at(cell: Vector2i, cells := Vector2i.ONE) -> Rect2:
	return Rect2(Vector2.ONE+Vector2(cell*cell_px), Vector2(cells*cell_px)-Vector2.ONE)


var guide_cells := Rect2i()
var guide_blocked := false


func highlight_core(core: ItemInstance) -> bool:
	guide_cells = Rect2i()
	guide_blocked = false
	if core != null and core.searched and inventory != null:
		var spot := inventory.find_spot_for(core)
		guide_blocked = not spot.ok
		if not guide_blocked:
			guide_cells = Rect2i(Vector2i(spot.x,spot.y),core.get_size_for_rot(spot.rot))
	queue_redraw()
	return guide_blocked


func _draw() -> void:
	if inventory == null: return
	draw_rect(Rect2(Vector2.ZERO,custom_minimum_size),InventorySkin.INK)
	for y in inventory.rows:
		for x in inventory.cols:
			var cell := _rect_at(Vector2i(x,y))
			if inventory == GameState.safe_box:
				InventorySkin.slot(self,cell,Color("#17282b"),Color("#54716b"))
				draw_texture_rect(InventorySkin.symbol("safe"),Rect2(cell.get_center().floor()-Vector2(5,5),Vector2(10,10)),false,Color("#86ac9870"))
			else:
				InventorySkin.slot(self,cell,InventorySkin.WELL,InventorySkin.LINE)
			if guide_cells.has_point(Vector2i(x,y)):
				InventorySkin.slot(self,cell,Color("#315247"),InventorySkin.SAFE)
			elif guide_blocked: InventorySkin.corners(self,cell,InventorySkin.DANGER)
			if y >= inventory.rows-inventory.closed_rows or inventory.reserved_return.has_point(Vector2i(x,y)):
				draw_line(cell.position+Vector2(2,2),cell.end-Vector2(2,2),InventorySkin.MUTED)
	var picked: ItemInstance = drag_state.get("inst")
	for it in inventory.items:
		var box := _rect_at(Vector2i(it.gx,it.gy),it.get_size())
		if not matches_category(it):
			InventorySkin.slot(self, box, InventorySkin.INK, InventorySkin.LINE)
			draw_line(box.position + Vector2(2, 2), box.end - Vector2(2, 2), InventorySkin.LINE)
			continue
		if it==picked:
			InventorySkin.slot(self,box,InventorySkin.WELL)
			InventorySkin.corners(self,box,InventorySkin.MUTED)
		elif it.searched:
			InventorySkin.item_slot(self,box,it)
			var art_box := box.grow(-2)
			if it.count > 1 and box.size.x >= 2 * box.size.y - 2:
				art_box.size.x -= 5
			InventorySkin.draw_item(self, it.def_id, art_box, it.rotated)
			if it.count > 1:
				var count := str(it.count)
				var offset := Vector2(box.end.x-2-InventorySkin.FONT.get_string_size(count,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x,box.end.y-2).round()
				draw_string_outline(InventorySkin.FONT,offset,count,HORIZONTAL_ALIGNMENT_LEFT,-1,9,2,InventorySkin.INK)
				draw_string(InventorySkin.FONT,offset,count,HORIZONTAL_ALIGNMENT_LEFT,-1,9,InventorySkin.PAPER)
			else:
				InventorySkin.condition_bar(self,box,it)
			if not it.affixes.is_empty() and box.size.x>=20:
				var key: String = it.affixes.back().id
				var at := Rect2(box.position+Vector2(2,3),CombatMarks.BADGE_SIZE)
				draw_rect(at,InventorySkin.INK)
				draw_texture_rect_region(CombatMarks.BADGES,at,CombatMarks.badge_region(GearCraft.TRAIT_MARK[key]))
			if it.uid == opened_case_uid: InventorySkin.corners(self,box.grow(-1),InventorySkin.GOLD)
			if it.insured: draw_rect(Rect2(box.end.x-4,box.position.y+2,2,2),InventorySkin.SAFE)
			if it.uid == _reveal_uid and _reveal_time > 0.0:
				var accent: Color = ItemDB.get_rarity_info(it.display_grade()).color
				if inventory == GameState.safe_box:
					accent = InventorySkin.SAFE
					var latch := box.get_center().floor()
					var lift := roundf(3 * smoothstep(0.28,0.46,_reveal_time))
					draw_rect(Rect2(latch-Vector2(6,7),Vector2(12,14)),InventorySkin.INK)
					draw_rect(Rect2(latch-Vector2(3,4+lift),Vector2(6,6)),accent,false,1)
					draw_rect(Rect2(latch-Vector2(4,1),Vector2(8,6)),accent)
					draw_rect(Rect2(latch,Vector2(1,3)),InventorySkin.INK)
				elif it.display_grade() >= 5:
					var progress := 1.0 - _reveal_time/0.46
					var glint := sin(PI*progress)
					var shine := accent.lerp(Color.WHITE,0.64)
					draw_rect(box.grow(-1),Color(accent,0.22*glint))
					for i in 8:
						var axis := Vector2.from_angle(i*PI/4)
						var ray := axis / maxf(absf(axis.x),absf(axis.y))
						var point := (box.get_center()+ray*(box.size*0.5-Vector2.ONE*6)*progress).round()
						draw_rect(Rect2(point-Vector2(1,0),Vector2(3,1)),Color(shine,glint))
						draw_rect(Rect2(point-Vector2(0,2),Vector2(1,5)),Color(shine,glint))
				accent.a = clampf(_reveal_time / 0.22, 0.0, 1.0)
				InventorySkin.corners(self, box.grow(-1.0), accent)
		else:
			var active := it.uid==searching_uid
			var tile_bg := InventorySkin.TILE
			if active:
				# 久搜悬念脉动：仅使用中性暖金微光，不提前剧透品质颜色
				var heat := clampf((search_elapsed - 1.0) / 1.4, 0.0, 1.0)
				var pulse := 0.5 + 0.5 * sin(search_elapsed * (7.5 if search_elapsed >= 2.0 else 4.5))
				tile_bg = Color("#403641").lerp(Color("#55443a"), heat * (0.35 + 0.45 * pulse))
			InventorySkin.slot(self,box,tile_bg)
			var side := minf(12,minf(box.size.x,box.size.y)-2)
			var center := box.get_center()
			if active:
				# 搜打撤经典“无终点转圈放大镜”：图标绕心轻旋 + 旋转开放弧环
				var orbit_r := minf(2.4, minf(box.size.x, box.size.y) * 0.12)
				var orbit_ang := search_elapsed * 4.8
				var icon_center := center + Vector2(cos(orbit_ang), sin(orbit_ang)) * orbit_r
				var at := Rect2((icon_center - Vector2.ONE * side * 0.5).round(), Vector2.ONE * side)
				draw_texture_rect(_unknown, at, false, InventorySkin.GOLD)
				var arc_r := clampf(minf(box.size.x, box.size.y) * 0.34, 5.5, 13.0)
				var spin := search_elapsed * 5.2
				var arc_col := InventorySkin.GOLD
				if search_elapsed >= 1.2:
					var p2 := 0.5 + 0.5 * sin(search_elapsed * (8.5 if search_elapsed >= 2.0 else 5.0))
					arc_col = InventorySkin.GOLD.lerp(Color("#fff0c2"), 0.25 + 0.45 * p2)
					InventorySkin.corners(self, box.grow(-1.0), Color(arc_col.r, arc_col.g, arc_col.b, 0.45 + 0.45 * p2))
				draw_arc(center, arc_r, spin, spin + PI * 1.15, 16, arc_col, 1.35, false)
				if search_elapsed >= 2.0:
					var inner_r := maxf(3.5, arc_r - 2.6)
					draw_arc(center, inner_r, -spin * 1.35, -spin * 1.35 + PI * 0.85, 12, Color("#fff2cc", 0.78), 1.1, false)
			else:
				var at := Rect2((center - Vector2.ONE * side * 0.5).round(), Vector2.ONE * side)
				draw_texture_rect(_unknown, at, false, InventorySkin.MUTED)
	if _hover_cell.x<0 or (picked == null and has_focus() and UiFeedback.navigating): return
	if picked == null:
		var it := inventory.get_at(_hover_cell.x,_hover_cell.y)
		if not matches_category(it): return
		var hover := _rect_at(Vector2i(it.gx,it.gy),it.get_size()) if it != null else _rect_at(_hover_cell)
		InventorySkin.corners(self,hover,InventorySkin.GOLD)
	else:
		var rot: bool = drag_state.cur_rot
		var origin: Vector2i = _hover_cell - drag_state.grab_cell
		var footprint := _rect_at(origin,picked.get_size_for_rot(rot))
		var fits := inventory.can_place(picked,origin.x,origin.y,rot)
		var target := inventory.get_at(_hover_cell.x,_hover_cell.y)
		if is_fitting_drop(picked,target):
			footprint = _rect_at(Vector2i(target.gx,target.gy),target.get_size())
			fits = not drag_state.has("socket_weapon") and not loot_fitting_source and GameState.fitting_problem(target,picked,true).is_empty()
		elif _merge_space(picked,target) > 0:
			footprint = _rect_at(Vector2i(target.gx,target.gy),target.get_size())
			rot = target.rotated
			fits = true
		var color := InventorySkin.SAFE if fits else InventorySkin.DANGER
		var visible_box := footprint.intersection(Rect2(Vector2.ZERO,custom_minimum_size))
		draw_rect(visible_box,Color(color,0.23))
		InventorySkin.corners(self,visible_box,color)
		if not fits:
			var center := _rect_at(_hover_cell).get_center().floor()
			draw_line(center-Vector2(2,2),center+Vector2(2,2),color)
			draw_line(center+Vector2(-2,2),center+Vector2(2,-2),color)
