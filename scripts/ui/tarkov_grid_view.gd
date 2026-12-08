class_name TarkovGridView
extends Control
## 塔科夫式可视化多尺寸空间网格控件：支持跨容器(背包/安全箱/仓库)左键抓取摆放、R 键 90° 旋转、右键快捷装备/使用/转移。

signal item_hovered(info_text: String)
signal equipment_changed

const CELL_PX: int = 18

# 跨网格共享的当前抓取状态：{inst: ItemInstance, source_inv: GridInventory, orig_x: int, orig_y: int, orig_rot: bool, cur_rot: bool}
static var drag_state: Dictionary = {}

var inventory: GridInventory = null
var grid_title: String = ""
var quick_target_inv: GridInventory = null
var allow_equip_right_click: bool = true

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


func bind_inventory(inv: GridInventory, p_quick_target: GridInventory = null) -> void:
	if inventory != null and inventory.changed.is_connected(queue_redraw):
		inventory.changed.disconnect(queue_redraw)
	inventory = inv
	quick_target_inv = p_quick_target
	if inventory != null:
		custom_minimum_size = Vector2(inventory.cols * CELL_PX + 2, inventory.rows * CELL_PX + 2)
		size = custom_minimum_size
		if not inventory.changed.is_connected(queue_redraw):
			inventory.changed.connect(queue_redraw)
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible or inventory == null:
		return
	var local_m: Vector2 = get_local_mouse_position()
	var cx: int = int(floor((local_m.x - 1.0) / float(CELL_PX)))
	var cy: int = int(floor((local_m.y - 1.0) / float(CELL_PX)))
	var new_hc := Vector2i(-1, -1)
	if cx >= 0 and cx < inventory.cols and cy >= 0 and cy < inventory.rows:
		new_hc = Vector2i(cx, cy)
	if new_hc != _hover_cell or not drag_state.is_empty():
		_hover_cell = new_hc
		if _hover_cell.x >= 0:
			var it: ItemInstance = inventory.get_at(_hover_cell.x, _hover_cell.y)
			if it != null:
				_emit_item_tooltip(it)
		queue_redraw()


func _emit_item_tooltip(it: ItemInstance) -> void:
	var d: Dictionary = ItemDB.get_item(it.def_id)
	if d.is_empty():
		return
	var sz: Vector2i = it.get_size()
	var rot_tag: String = " [已旋转]" if it.rotated else (" [可按R旋转]" if it.can_rotate() else "")
	var val: int = int(d.get("sell_value", 10)) * it.count
	var txt: String = "【%s】 ×%d  (%d×%d%s | 估值 %dG)\n%s" % [
		str(d.get("name", it.def_id)), it.count, sz.x, sz.y, rot_tag, val, str(d.get("desc", ""))
	]
	item_hovered.emit(txt)


func _gui_input(event: InputEvent) -> void:
	if inventory == null:
		return
	if event is InputEventMouseButton and event.pressed:
		var local_m: Vector2 = event.position
		var cx: int = int(floor((local_m.x - 1.0) / float(CELL_PX)))
		var cy: int = int(floor((local_m.y - 1.0) / float(CELL_PX)))
		if cx < 0 or cx >= inventory.cols or cy < 0 or cy >= inventory.rows:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.shift_pressed and drag_state.is_empty():
				_quick_transfer_at(cx, cy)
				accept_event()
				return
			_handle_left_click(cx, cy)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if not drag_state.is_empty():
				rotate_active_drag()
				queue_redraw()
			else:
				_handle_right_click(cx, cy)
			accept_event()


func rotate_hovered_item_in_place() -> bool:
	if inventory == null or _hover_cell.x < 0:
		return false
	var it: ItemInstance = inventory.get_at(_hover_cell.x, _hover_cell.y)
	if it == null or not it.can_rotate():
		return false
	var new_rot: bool = not it.rotated
	if inventory.can_place(it, it.gx, it.gy, new_rot, it.uid):
		it.rotated = new_rot
		AudioManager.play_sfx("sfx_step", -7.0, 0.2)
		inventory.changed.emit()
		_emit_item_tooltip(it)
		return true
	return false


func _handle_left_click(cx: int, cy: int) -> void:
	if drag_state.is_empty():
		var hit: ItemInstance = inventory.get_at(cx, cy)
		if hit == null:
			return
		inventory.remove_by_uid(hit.uid)
		drag_state = {
			"inst": hit,
			"source_inv": inventory,
			"orig_x": hit.gx,
			"orig_y": hit.gy,
			"orig_rot": hit.rotated,
			"cur_rot": hit.rotated,
		}
		AudioManager.play_sfx("sfx_rummage", -8.0, 0.15)
		queue_redraw()
	else:
		var inst: ItemInstance = drag_state["inst"]
		var rot: bool = bool(drag_state["cur_rot"])
		# Try stacking if same item def clicked
		var target_it: ItemInstance = inventory.get_at(cx, cy)
		if target_it != null and target_it.def_id == inst.def_id:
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
	if hit == null:
		return
	var d: Dictionary = ItemDB.get_item(hit.def_id)
	var cat: String = str(d.get("cat", ""))
	if allow_equip_right_click and cat in ["weapon", "pickaxe", "armor"]:
		var prev_id: String = ""
		if cat == "weapon":
			prev_id = GameState.equipped_weapon
			GameState.equipped_weapon = hit.def_id
		elif cat == "pickaxe":
			prev_id = GameState.equipped_pickaxe
			GameState.equipped_pickaxe = hit.def_id
		elif cat == "armor":
			prev_id = GameState.equipped_armor
			GameState.equipped_armor = hit.def_id
		inventory.remove_by_uid(hit.uid)
		if prev_id != "":
			var rem: int = inventory.add_item_auto(prev_id, 1, true)
			if rem > 0 and quick_target_inv != null:
				quick_target_inv.add_item_auto(prev_id, rem, true)
		GameState.hp = mini(GameState.hp, GameState.get_max_hp())
		AudioManager.play_sfx("sfx_reload", -5.0, 0.1)
		GameState.state_changed.emit()
		equipment_changed.emit()
		return
	if cat == "consumable":
		var pnodes: Array[Node] = get_tree().get_nodes_in_group("player")
		if not pnodes.is_empty():
			var pl := pnodes[0] as PlayerSide
			pl.try_drink_potion(hit.def_id)
			return
	_quick_transfer_at(cx, cy)


func _quick_transfer_at(cx: int, cy: int) -> void:
	if quick_target_inv == null:
		return
	var hit: ItemInstance = inventory.get_at(cx, cy)
	if hit == null:
		return
	var rem: int = quick_target_inv.add_item_auto(hit.def_id, hit.count, hit.insured)
	if rem < hit.count:
		AudioManager.play_sfx("sfx_rummage", -7.0, 0.15)
		if rem <= 0:
			inventory.remove_by_uid(hit.uid)
		else:
			hit.count = rem
			inventory.changed.emit()


func _get_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		_tex_cache[path] = t
		return t
	return null


func _cat_bg_color(cat: String) -> Color:
	match cat:
		"weapon": return Color(0.42, 0.14, 0.22, 0.88)
		"pickaxe": return Color(0.24, 0.30, 0.42, 0.88)
		"armor": return Color(0.26, 0.24, 0.36, 0.88)
		"gift": return Color(0.46, 0.18, 0.34, 0.90)
		"loot": return Color(0.36, 0.27, 0.14, 0.88)
		"consumable": return Color(0.16, 0.34, 0.36, 0.88)
	return Color(0.20, 0.18, 0.28, 0.88)


func _draw() -> void:
	if inventory == null:
		return
	var total_w: float = float(inventory.cols * CELL_PX)
	var total_h: float = float(inventory.rows * CELL_PX)
	draw_rect(Rect2(0, 0, total_w + 2, total_h + 2), Color("#100c16"))

	# Draw grid cells
	for ry in range(inventory.rows):
		for cx in range(inventory.cols):
			var r := Rect2(1 + cx * CELL_PX, 1 + ry * CELL_PX, CELL_PX - 1, CELL_PX - 1)
			var is_hov: bool = (_hover_cell.x == cx and _hover_cell.y == ry)
			draw_rect(r, Color("#2e2540") if is_hov else Color("#181322"))
			draw_rect(r, Color("#514e68"), false, 1.0)

	var font: Font = ThemeDB.fallback_font
	var custom_theme: Theme = load("res://assets/ui_theme.tres") as Theme
	if custom_theme != null and custom_theme.default_font != null:
		font = custom_theme.default_font

	# Draw placed multi-cell items
	for it in inventory.items:
		var sz: Vector2i = it.get_size()
		var box := Rect2(
			1 + it.gx * CELL_PX,
			1 + it.gy * CELL_PX,
			sz.x * CELL_PX - 1,
			sz.y * CELL_PX - 1
		)
		var d: Dictionary = ItemDB.get_item(it.def_id)
		var cat: String = str(d.get("cat", ""))
		draw_rect(box, _cat_bg_color(cat))
		var border_c := Color("#dba948") if cat in ["gift", "loot"] and sz.x * sz.y >= 2 else Color("#9c9ab5")
		draw_rect(box, border_c, false, 1.0)
		_draw_item_icon_in_box(it.def_id, box, it.rotated)

		if it.count > 1 and font != null:
			draw_string(font, Vector2(box.position.x + 2, box.end.y - 2), str(it.count), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fae078"))
		elif it.insured and font != null:
			draw_string(font, Vector2(box.position.x + 2, box.position.y + 11), "保", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#8ce6eb"))

	# Draw placement ghost preview if dragging an item over this grid!
	if not drag_state.is_empty() and _hover_cell.x >= 0:
		var dinst: ItemInstance = drag_state["inst"]
		var drot: bool = bool(drag_state["cur_rot"])
		var dsz: Vector2i = dinst.get_size_for_rot(drot)
		var ok: bool = inventory.can_place(dinst, _hover_cell.x, _hover_cell.y, drot, dinst.uid)
		var gbox := Rect2(
			1 + _hover_cell.x * CELL_PX,
			1 + _hover_cell.y * CELL_PX,
			dsz.x * CELL_PX - 1,
			dsz.y * CELL_PX - 1
		)
		var gcol := Color(0.28, 0.85, 0.52, 0.42) if ok else Color(0.92, 0.25, 0.32, 0.45)
		draw_rect(gbox, gcol)
		draw_rect(gbox, Color("#8ce6eb") if ok else Color("#e85d68"), false, 1.5)
		_draw_item_icon_in_box(dinst.def_id, gbox, drot)


func _draw_item_icon_in_box(def_id: String, box: Rect2, is_rot: bool) -> void:
	var d: Dictionary = ItemDB.get_item(def_id)
	var tex: Texture2D = _get_tex(str(d.get("icon", "")))
	if tex == null:
		return
	var center: Vector2 = box.position + box.size * 0.5
	var tsz: Vector2 = tex.get_size()
	if is_rot:
		draw_set_transform(center, PI * 0.5, Vector2.ONE)
		var dst_r := Rect2(-tsz * 0.5, tsz)
		draw_texture_rect(tex, dst_r, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var dst_r2 := Rect2(center - tsz * 0.5, tsz)
		draw_texture_rect(tex, dst_r2, false)
