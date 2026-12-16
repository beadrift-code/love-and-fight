class_name LootContentsView
extends TarkovGridView
## The grid keeps pointer drag controls and lets a controller select whole item footprints.
signal item_confirmed(item: ItemInstance)

const PAD_HELP := "R3 拿起　方向键移格　X 旋转　A 放下　B 取消\nLB/RB 换栏　Back 拆分　L3 检视"
const DIRECTIONS := {&"ui_left":Vector2.LEFT, &"ui_right":Vector2.RIGHT, &"ui_up":Vector2.UP, &"ui_down":Vector2.DOWN}

var _cursor: ItemInstance
var _held: ItemInstance
var _was_identified := false
var _pointer_uid := -1
var reviewed_uid := -1:
	set(value):
		if reviewed_uid != value:
			reviewed_uid = value
			queue_redraw()


static func drag_legend() -> String:
	if drag_state.is_empty(): return ""
	if drag_state.has("pad_grid"):
		return "A "+Loc.t("放下")+"    X "+Loc.t("旋转")+"    B "+Loc.t("取消")
	return "R  "+Loc.t("旋转")+"     Esc  "+Loc.t("取消")


func _ready() -> void:
	add_to_group(&"pad_item_grids")
	focus_mode = Control.FOCUS_ALL
	accessibility_name = "箱内物品"
	focus_entered.connect(queue_redraw)
	focus_exited.connect(_cancel_press)
	visibility_changed.connect(_cancel_press)
	mouse_exited.connect(func(): _pointer_uid = -1)


func _cancel_press() -> void:
	_held = null
	queue_redraw()


func select_item(item: ItemInstance) -> void:
	if item == null or inventory == null or inventory.get_by_uid(item.uid) != item: return
	_cursor = item
	_keep_selection_visible()
	queue_redraw()


func selected_item() -> ItemInstance:
	if inventory == null: return null
	if _cursor != null:
		# Moving through an equipment socket may recreate the instance with the same UID.
		_cursor = inventory.get_by_uid(_cursor.uid)
		if _cursor != null and matches_category(_cursor): return _cursor
	_cursor = null
	var first := inventory.rows * inventory.cols
	for item in inventory.items:
		var position_in_grid := item.gy * inventory.cols + item.gx
		if matches_category(item) and position_in_grid < first:
			_cursor = item
			first = position_in_grid
	return _cursor


func selection_rect() -> Rect2:
	var item := selected_item()
	return _rect_at(Vector2i(item.gx, item.gy), item.get_size()) if item != null else Rect2()


func _keep_selection_visible() -> void:
	var scroll := get_parent() as ScrollContainer
	if scroll == null: return
	_reveal(scroll,selection_rect())


func _reveal(scroll: ScrollContainer, selection: Rect2) -> void:
	if selection.position.y < scroll.scroll_vertical:
		scroll.scroll_vertical = int(selection.position.y)
	elif selection.end.y > scroll.scroll_vertical + scroll.size.y:
		scroll.scroll_vertical = ceili(selection.end.y - scroll.size.y)


func _move_selection(direction: Vector2) -> bool:
	var current := selected_item()
	if current == null: return false
	var best: ItemInstance
	var distance := INF
	for candidate in inventory.items:
		if not matches_category(candidate): continue
		var delta := item_screen_center(candidate) - item_screen_center(current)
		var forward := direction.dot(delta)
		if forward <= 0: continue
		var score := forward + 3 * absf(direction.cross(delta))
		if score < distance:
			distance = score
			best = candidate
	if best == null: return false
	_cursor = best
	_keep_selection_visible()
	_held = null
	UiFeedback.focus_tick()
	_emit_item_tooltip(best)
	queue_redraw()
	return true


# Reuse the mouse transaction. The item stays in its source until a valid drop commits.
static func pad_input(panel: Node, event: InputEvent) -> bool:
	var carrying := drag_state.has("pad_grid")
	if carrying and event is InputEventJoypadMotion:
		return event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]
	if carrying and event is InputEventMouseButton and event.pressed:
		cancel_drag_restore()
		return true
	if not (event is InputEventJoypadButton and event.pressed): return false
	var key: int = event.button_index
	if not carrying and not drag_state.is_empty(): return false
	var focus := panel.get_viewport().gui_get_focus_owner() as LootContentsView
	var grid: LootContentsView = drag_state.pad_grid if carrying else focus
	if not is_instance_valid(grid) or not panel.is_ancestor_of(grid) or not grid.is_visible_in_tree() or grid.inventory == null:
		if carrying: cancel_drag_restore()
		return false
	if key in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var grids: Array[Node] = []
		for view in panel.get_tree().get_nodes_in_group(&"pad_item_grids"):
			if panel.is_ancestor_of(view) and view.is_visible_in_tree() and view.inventory != null and view.focus_mode != Control.FOCUS_NONE:
				grids.append(view)
		if not grids.has(grid): return false
		var step := 1 if key == JOY_BUTTON_RIGHT_SHOULDER else -1
		var dest: LootContentsView = grids[posmod(grids.find(grid)+step,grids.size())]
		dest.grab_focus()
		if carrying:
			dest._aim_drop(drag_state.grab_cell)
		else:
			dest._keep_selection_visible()
		UiFeedback.focus_tick()
		return true
	if not carrying:
		if key not in [JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_BACK]: return false
		var selected := grid.selected_item()
		if selected == null or not selected.searched or grid._reserved_at_home(selected): return true
		if key == JOY_BUTTON_BACK:
			if grid.inventory.split_stack(selected.uid): UiFeedback.press_tick()
			return true
		grid._cancel_press()
		grid._handle_left_click(selected.gx,selected.gy)
		if not drag_state.is_empty(): grid._aim_drop(Vector2i(selected.gx,selected.gy))
		return true
	var cell: Vector2i = drag_state.pad_cell
	match key:
		JOY_BUTTON_B:
			var source := drag_state.source_view as LootContentsView
			cancel_drag_restore()
			if is_instance_valid(source) and source.is_visible_in_tree():
				source.grab_focus()
				source._keep_selection_visible()
			grid.queue_redraw()
			return true
		JOY_BUTTON_A:
			var item: ItemInstance = drag_state.inst
			grid._handle_left_click(cell.x,cell.y)
			if drag_state.is_empty(): grid.select_item(item)
			return true
		JOY_BUTTON_X:
			var grip: Vector2i = drag_state.grab_cell
			if rotate_active_drag(): cell += Vector2i(drag_state.grab_cell) - grip
		JOY_BUTTON_DPAD_UP: cell.y -= 1
		JOY_BUTTON_DPAD_DOWN: cell.y += 1
		JOY_BUTTON_DPAD_LEFT: cell.x -= 1
		JOY_BUTTON_DPAD_RIGHT: cell.x += 1
		_: return true
	grid._aim_drop(cell)
	return true


func _aim_drop(cell: Vector2i) -> void:
	cell = cell.clamp(Vector2i.ZERO,Vector2i(inventory.cols-1,inventory.rows-1))
	drag_state.pad_grid = self
	drag_state.pad_cell = cell
	var scroll := get_parent() as ScrollContainer
	if scroll != null: _reveal(scroll,drop_preview(cell).box)
	drag_state.pointer = get_global_transform()*_rect_at(cell).get_center()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO and event.button_mask == 0 and inventory != null:
		var cell := _cell_at(event.position)
		var item := inventory.get_at(cell.x, cell.y) if cell.x >= 0 else null
		if item != null and item.uid != _pointer_uid: UiFeedback.focus_tick()
		_pointer_uid = item.uid if item != null else -1
		if item != null and matches_category(item): _cursor = item
	if event is InputEventMouse:
		super._gui_input(event)
		return
	if not has_focus() or not drag_state.is_empty(): return
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X and not loot_fitting_source:
		if discard_selected(selected_item()): accept_event()
		return
	for action: StringName in DIRECTIONS:
		if event.is_action_pressed(action, true):
			if _move_selection(DIRECTIONS[action]): accept_event()
			return
	if event.is_action_pressed("ui_accept"):
		_held = selected_item()
		if _held != null:
			_was_identified = _held.searched
			UiFeedback.press_tick()
		queue_redraw()
		accept_event()
	elif event.is_action_released("ui_accept"):
		var target := _held
		_cancel_press()
		if target != null and target == selected_item() and target.searched == _was_identified:
			item_confirmed.emit(target)
		accept_event()


func _draw() -> void:
	super._draw()
	if not drag_state.is_empty(): return
	if inlaid and reviewed_uid >= 0 and inventory != null:
		var reviewed := inventory.get_by_uid(reviewed_uid)
		if reviewed != null:
			var bounds := _rect_at(Vector2i(reviewed.gx,reviewed.gy),reviewed.get_size())
			InventorySkin.corners(self,bounds,InventorySkin.HEADING)
	if not has_focus() or not (UiFeedback.navigating or UiFeedback.active_pad >= 0): return
	var selected := selected_item()
	if selected == null: return
	var box := _rect_at(Vector2i(selected.gx, selected.gy), selected.get_size())
	if _held == selected:
		draw_rect(box.grow(-1), Color(0.09, 0.07, 0.10, 0.32))
		box = box.grow(-1)
	Feedback.target(self,box,InventorySkin.GOLD,_held==selected)
