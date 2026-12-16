extends ColorRect

const GearUI := preload("res://scripts/ui/gear_ui.gd")

# The caller settles this exact snapshot and revalidates it against live inventory.
var _snapshot: Dictionary
var _commit: Callable
var _previous: Control
var _back: Button
var _sell: Button


static func delivery(host: CanvasLayer, order: Dictionary, commit: Callable) -> void:
	var line := {"item":{"def_id":order.item,"count":order.target},"count":order.target}
	ask(host,{"delivery":true,"count":order.target,"lines":[line],"gold":order.get("reward_gold",0)},commit)


static func ask(host: CanvasLayer, quote: Dictionary, commit: Callable) -> void:
	if host.has_node("SaleConfirmation") or int(quote.get("count", 0)) < 1: return
	var prompt := new()
	prompt.name = "SaleConfirmation"
	prompt._snapshot = quote.duplicate(true)
	prompt._commit = commit
	host.add_child(prompt)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.035, 0.024, 0.056, 0.78)
	mouse_filter = MOUSE_FILTER_STOP
	_previous = get_viewport().gui_get_focus_owner()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := GearUI.panel()
	center.add_child(panel)
	var body := InventorySkin.column(panel, 7)
	body.custom_minimum_size.x = 248
	var hand_in := bool(_snapshot.get("delivery",false))
	var caption := "确认交付" if hand_in else "确认出售"
	InventorySkin.menu_caption(InventorySkin.heading(body, "scale", caption))
	var contents := {}
	var grades := {}
	var fitted := false
	for entry: Dictionary in _snapshot.get("stacks", {}).values() + _snapshot.get("lines", []):
		var id := str(entry.item.def_id)
		grades[id] = maxi(int(entry.item.get("quality",1)),ItemDB.get_item_rarity(id))
		fitted = fitted or not entry.item.get("sockets",{}).is_empty()
		contents[id] = int(contents.get(id,0)) + int(entry.get("count",entry.item.count))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(5,contents.size()) * 25
	body.add_child(scroll)
	var list := InventorySkin.column(scroll, 1)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	for id: String in contents:
		var row := InventorySkin.row(list,6)
		var item := ItemDB.get_item(id)
		InventorySkin.picture(row, InventorySkin.item_icon(id), Vector2(24,24),item.name)
		var label := InventorySkin.label(row,item.name,ItemDB.get_rarity_info(grades[id]).color)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		InventorySkin.label(row,"× %d" % contents[id],InventorySkin.SILVER)
	if fitted: InventorySkin.label(body,"已安装的配件将随装备一起售出。",InventorySkin.GOLD)
	var summary := InventorySkin.row(body,6)
	InventorySkin.label(summary,"共 %d 件　可得" % _snapshot.count,InventorySkin.GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	InventorySkin.money_box(summary, int(_snapshot.get("gold",_snapshot.get("coins",0))))
	summary.visible=not hand_in or int(_snapshot.gold)>0
	var buttons := InventorySkin.row(body,8)
	_back = GearUI.action(buttons,"取消",_finish.bind(false))
	_sell = GearUI.action(buttons,caption,_finish.bind(true),true)
	for button in [_back,_sell]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 23
		InventorySkin.menu_caption(button)
		var other: Button = _sell if button == _back else _back
		for edge in ["left","right","top","bottom"]:
			button.set("focus_neighbor_"+edge,button.get_path_to(other))
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.focus_next
	_back.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode in [KEY_E, KEY_I]):
		get_viewport().set_input_as_handled()
		_finish(false)
	elif event is InputEventKey and not (event.is_action("ui_accept") or event.is_action("ui_left") or event.is_action("ui_right") or event.is_action("ui_focus_next") or event.is_action("ui_focus_prev")):
		get_viewport().set_input_as_handled()


func _finish(accepted: bool) -> void:
	if not is_inside_tree(): return
	if is_instance_valid(_previous) and _previous.is_visible_in_tree(): _previous.grab_focus()
	get_parent().remove_child(self)
	queue_free()
	if accepted and _commit.is_valid(): _commit.call(_snapshot)
