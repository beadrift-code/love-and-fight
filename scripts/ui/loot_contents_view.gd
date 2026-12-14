class_name LootContentsView
extends TarkovGridView
## The grid keeps pointer drag controls and lets a controller select whole item footprints.
signal item_confirmed(item: ItemInstance)

const DIRECTIONS := {&"ui_left":Vector2.LEFT, &"ui_right":Vector2.RIGHT, &"ui_up":Vector2.UP, &"ui_down":Vector2.DOWN}

var _cursor: ItemInstance
var _held: ItemInstance
var _was_identified := false
var _pointer_uid := -1


func _ready() -> void:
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
	var selection := selection_rect()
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
	if not has_focus() or not (UiFeedback.navigating or UiFeedback.active_pad >= 0): return
	var selected := selected_item()
	if selected == null: return
	var box := _rect_at(Vector2i(selected.gx, selected.gy), selected.get_size())
	if _held == selected:
		draw_rect(box.grow(-1), Color(0.09, 0.07, 0.10, 0.32))
		box = box.grow(-1)
	Feedback.target(self,box,InventorySkin.GOLD,_held==selected)
