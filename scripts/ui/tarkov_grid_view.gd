class_name TarkovGridView
extends Control
## 塔科夫/暗区式可视化多尺寸网格控件 v2：
## - 接入 6 阶品质(T1白~T6绝密大红)色框与护甲耐久显示
## - 支持摸箱未搜索遮罩(?)与实时扫描进度条
## - 支持左键抓放、R键旋转、Shift+左键快移、Alt+右键拆分堆叠、右键装备/饮用、Del丢弃

signal item_hovered(info_text: String)
signal equipment_changed
signal item_discarded(inst: ItemInstance)

var cell_px: int = 16
static var drag_state: Dictionary = {}

var inventory: GridInventory = null
var quick_target_inv: GridInventory = null
var allow_equip_right_click: bool = true
var searching_uid: int = -1
var search_progress: float = 0.0

var _hover_cell: Vector2i = Vector2i(-1, -1)
var _tex_cache: Dictionary = {}


static func cancel_drag_restore() -> void:
	if drag_state.is_empty():
		return
	var inst: ItemInstance = drag_state.get("inst")
	var src: GridInventory = drag_state.get("source_inv")
	if inst != null and src != null:
		if not src.place_instance(inst, int(drag_state["orig_x"]), int(drag_state["orig_y"]), bool(drag_state["orig_rot"])):
			src.try_place_instance_auto(inst)
	drag_state.clear()


static func rotate_active_drag() -> bool:
	if drag_state.is_empty():
		return false
	var inst: ItemInstance = drag_state.get("inst")
	if inst != null and inst.can_rotate():
		drag_state["cur_rot"] = not bool(drag_state.get("cur_rot", false))
		AudioManager.play_sfx("sfx_step", -7.0, 0.2)
		return true
	return false


func bind_inventory(inv: GridInventory, p_quick_target: GridInventory = null, p_cell_px: int = 16) -> void:
	cell_px = p_cell_px
	if inventory != null and inventory.changed.is_connected(queue_redraw):
		inventory.changed.disconnect(queue_redraw)
	inventory = inv
	quick_target_inv = p_quick_target
	if inventory != null:
		custom_minimum_size = Vector2(inventory.cols * cell_px + 2, inventory.rows * cell_px + 2)
		size = custom_minimum_size
		if not inventory.changed.is_connected(queue_redraw):
			inventory.changed.connect(queue_redraw)
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible or inventory == null:
		return
	var local_m: Vector2 = get_local_mouse_position()
	var cx: int = int(floor((local_m.x - 1.0) / float(cell_px)))
	var cy: int = int(floor((local_m.y - 1.0) / float(cell_px)))
	var new_hc := Vector2i(-1, -1)
	if cx >= 0 and cx < inventory.cols and cy >= 0 and cy < inventory.rows:
		new_hc = Vector2i(cx, cy)
	if new_hc != _hover_cell or not drag_state.is_empty() or searching_uid > 0:
		_hover_cell = new_hc
		if _hover_cell.x >= 0:
			var it: ItemInstance = inventory.get_at(_hover_cell.x, _hover_cell.y)
			if it != null:
				_emit_item_tooltip(it)
		queue_redraw()


func _emit_item_tooltip(it: ItemInstance) -> void:
	if not it.searched:
		item_hovered.emit("【未知物品】正在搜索鉴定中... 请稍候")
		return
	var d: Dictionary = ItemDB.get_item(it.def_id)
	if d.is_empty():
		return
	var rinfo: Dictionary = ItemDB.get_rarity_info(int(d.get("rarity", 1)))
	var sz: Vector2i = it.get_size()
	var val: int = int(d.get("sell_value", 10)) * it.count
	var dur_txt: String = ""
	if it.get_max_durability() > 0.0:
		dur_txt = " | 耐久 %.0f/%.0f" % [it.durability, it.get_max_durability()]
	var txt: String = "[%s·%s] %s ×%d (%d×%d | %.1fkg | %dG%s)\n%s" % [
		str(rinfo["tag"]), str(rinfo["name"]), str(d.get("name", it.def_id)),
		it.count, sz.x, sz.y, it.get_weight_kg(), val, dur_txt, str(d.get("desc", ""))
	]
	item_hovered.emit(txt)


func _gui_input(event: InputEvent) -> void:
	if inventory == null:
		return
	if event is InputEventMouseButton and event.pressed:
		var cx: int = int(floor((event.position.x - 1.0) / float(cell_px)))
		var cy: int = int(floor((event.position.y - 1.0) / float(cell_px)))
		if cx < 0 or cx >= inventory.cols or cy < 0 or cy >= inventory.rows:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if (event.shift_pressed or event.ctrl_pressed) and drag_state.is_empty():
				_quick_transfer_at(cx, cy)
			else:
				_handle_left_click(cx, cy)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if not drag_state.is_empty():
				rotate_active_drag()
				queue_redraw()
			elif event.alt_pressed:
				var it: ItemInstance = inventory.get_at(cx, cy)
				if it != null and it.searched and inventory.split_stack(it.uid):
					AudioManager.play_sfx("sfx_rummage", -8.0, 0.15)
			else:
				_handle_right_click(cx, cy)
			accept_event()


func rotate_hovered_item_in_place() -> bool:
	if inventory == null or _hover_cell.x < 0:
		return false
	var it: ItemInstance = inventory.get_at(_hover_cell.x, _hover_cell.y)
	if it == null or not it.searched or not it.can_rotate():
		return false
	var new_rot: bool = not it.rotated
	if inventory.can_place(it, it.gx, it.gy, new_rot, it.uid):
		it.rotated = new_rot
		AudioManager.play_sfx("sfx_step", -7.0, 0.2)
		inventory.changed.emit()
		_emit_item_tooltip(it)
		return true
	return false


func discard_hovered_item() -> bool:
	if inventory == null or _hover_cell.x < 0:
		return false
	var it: ItemInstance = inventory.get_at(_hover_cell.x, _hover_cell.y)
	if it == null or not it.searched:
		return false
	inventory.remove_by_uid(it.uid)
	item_discarded.emit(it)
	AudioManager.play_sfx("sfx_step", -6.0, 0.1)
	return true


func _handle_left_click(cx: int, cy: int) -> void:
	if drag_state.is_empty():
		var hit: ItemInstance = inventory.get_at(cx, cy)
		if hit == null or not hit.searched:
			return
		inventory.remove_by_uid(hit.uid)
		drag_state = {
			"inst": hit, "source_inv": inventory,
			"orig_x": hit.gx, "orig_y": hit.gy,
			"orig_rot": hit.rotated, "cur_rot": hit.rotated,
		}
		AudioManager.play_sfx("sfx_rummage", -8.0, 0.15)
		queue_redraw()
	else:
		var inst: ItemInstance = drag_state["inst"]
		var rot: bool = bool(drag_state["cur_rot"])
		var target_it: ItemInstance = inventory.get_at(cx, cy)
		if target_it != null and target_it.searched and target_it.def_id == inst.def_id:
			var max_st: int = maxi(1, int(ItemDB.get_item(inst.def_id).get("max_stack", 1)))
			if target_it.count < max_st:
				var take: int = mini(max_st - target_it.count, inst.count)
				target_it.count += take
				inst.count -= take
				inventory.changed.emit()
				if inst.count <= 0:
					drag_state.clear()
					AudioManager.play_sfx("sfx_coin", -8.0, 0.1)
					queue_redraw()
					return
		if inventory.place_instance(inst, cx, cy, rot):
			drag_state.clear()
			AudioManager.play_sfx("sfx_step", -6.0, 0.12)
		else:
			AudioManager.play_sfx("sfx_parry", -9.0, 0.1)
		queue_redraw()


func _handle_right_click(cx: int, cy: int) -> void:
	var hit: ItemInstance = inventory.get_at(cx, cy)
	if hit == null or not hit.searched:
		return
	var d: Dictionary = ItemDB.get_item(hit.def_id)
	var cat: String = str(d.get("cat", ""))
	var slot_nm: String = GameState.slot_for_item_cat(cat)
	if allow_equip_right_click and slot_nm != "":
		inventory.remove_by_uid(hit.uid)
		var prev: ItemInstance = GameState.equip_item_instance(slot_nm, hit)
		if prev != null:
			if not inventory.try_place_instance_auto(prev):
				if quick_target_inv == null or not quick_target_inv.try_place_instance_auto(prev):
					GameState.stash.try_place_instance_auto(prev)
		AudioManager.play_sfx("sfx_reload", -5.0, 0.1)
		equipment_changed.emit()
		return
	if cat == "consumable":
		var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pnodes.is_empty():
			(pnodes[0] as PlayerSide).try_drink_potion(hit.def_id)
			return
	_quick_transfer_at(cx, cy)


func _quick_transfer_at(cx: int, cy: int) -> void:
	if quick_target_inv == null:
		return
	var hit: ItemInstance = inventory.get_at(cx, cy)
	if hit == null or not hit.searched:
		return
	var copy_inst: ItemInstance = ItemInstance.from_dict(hit.to_dict())
	if quick_target_inv.try_place_instance_auto(copy_inst):
		inventory.remove_by_uid(hit.uid)
		AudioManager.play_sfx("sfx_rummage", -7.0, 0.15)


func _get_tex(path: String) -> Texture2D:
	if path == "": return null
	if _tex_cache.has(path): return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		_tex_cache[path] = t
		return t
	return null


func _draw() -> void:
	if inventory == null:
		return
	var total_w: float = float(inventory.cols * cell_px)
	var total_h: float = float(inventory.rows * cell_px)
	draw_rect(Rect2(0, 0, total_w + 2, total_h + 2), Color("#100c16"))

	for ry in range(inventory.rows):
		for cx in range(inventory.cols):
			var r := Rect2(1 + cx * cell_px, 1 + ry * cell_px, cell_px - 1, cell_px - 1)
			var is_hov: bool = (_hover_cell.x == cx and _hover_cell.y == ry)
			draw_rect(r, Color("#2e2540") if is_hov else Color("#181322"))
			draw_rect(r, Color("#46425c"), false, 1.0)

	var font: Font = ThemeDB.fallback_font
	var custom_theme: Theme = load("res://assets/ui_theme.tres") as Theme
	if custom_theme != null and custom_theme.default_font != null:
		font = custom_theme.default_font

	for it in inventory.items:
		var sz: Vector2i = it.get_size()
		var box := Rect2(1 + it.gx * cell_px, 1 + it.gy * cell_px, sz.x * cell_px - 1, sz.y * cell_px - 1)
		if not it.searched:
			draw_rect(box, Color(0.18, 0.16, 0.26, 0.96))
			draw_rect(box, Color("#72708c"), false, 1.0)
			if it.uid == searching_uid:
				var fill_h: float = box.size.y * clampf(search_progress, 0.0, 1.0)
				draw_rect(Rect2(box.position.x, box.end.y - fill_h, box.size.x, fill_h), Color(0.98, 0.88, 0.47, 0.30))
			if font != null:
				draw_string(font, box.position + box.size * 0.5 + Vector2(-4, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fae078"))
			continue

		var d: Dictionary = ItemDB.get_item(it.def_id)
		var rinfo: Dictionary = ItemDB.get_rarity_info(int(d.get("rarity", 1)))
		draw_rect(box, rinfo["bg"])
		draw_rect(box, rinfo["color"], false, 1.2)
		_draw_item_icon_in_box(it.def_id, box, it.rotated)

		if it.count > 1 and font != null:
			draw_string(font, Vector2(box.position.x + 2, box.end.y - 2), str(it.count), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fae078"))
		elif it.get_max_durability() > 0.0 and font != null:
			draw_string(font, Vector2(box.position.x + 2, box.end.y - 2), "%d" % int(it.durability), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#8ce6eb"))
		if it.insured and font != null:
			draw_string(font, Vector2(box.end.x - 11, box.position.y + 10), "保", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#8ce6eb"))

	if not drag_state.is_empty() and _hover_cell.x >= 0:
		var dinst: ItemInstance = drag_state["inst"]
		var drot: bool = bool(drag_state["cur_rot"])
		var dsz: Vector2i = dinst.get_size_for_rot(drot)
		var ok: bool = inventory.can_place(dinst, _hover_cell.x, _hover_cell.y, drot, dinst.uid)
		var gbox := Rect2(1 + _hover_cell.x * cell_px, 1 + _hover_cell.y * cell_px, dsz.x * cell_px - 1, dsz.y * cell_px - 1)
		draw_rect(gbox, Color(0.28, 0.85, 0.52, 0.42) if ok else Color(0.92, 0.25, 0.32, 0.45))
		draw_rect(gbox, Color("#8ce6eb") if ok else Color("#e85d68"), false, 1.5)
		_draw_item_icon_in_box(dinst.def_id, gbox, drot)


func _draw_item_icon_in_box(def_id: String, box: Rect2, is_rot: bool) -> void:
	var d: Dictionary = ItemDB.get_item(def_id)
	var tex: Texture2D = _get_tex(str(d.get("icon", "")))
	if tex == null:
		return
	var center: Vector2 = box.position + box.size * 0.5
	var tsz: Vector2 = tex.get_size()
	var scale_f: float = minf((box.size.x - 2.0) / maxf(1.0, tsz.y if is_rot else tsz.x), (box.size.y - 2.0) / maxf(1.0, tsz.x if is_rot else tsz.y))
	scale_f = minf(scale_f, 1.0)
	var draw_sz: Vector2 = tsz * scale_f
	if is_rot:
		draw_set_transform(center, PI * 0.5, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-draw_sz * 0.5, draw_sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect(tex, Rect2(center - draw_sz * 0.5, draw_sz), false)
