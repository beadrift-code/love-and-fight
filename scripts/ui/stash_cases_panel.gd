class_name StashCasesPanel
extends CenterContainer

const GearUI := preload("res://scripts/ui/gear_ui.gd")

signal closed

var _warehouse: LootContentsView
var _inside: LootContentsView
var _case: ItemInstance
var _stats: Label
var _title: Label
var _notice: Label
var _portrait: TextureRect
var _balance: HBoxContainer
var _prices := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var panel := GearUI.panel()
	add_child(panel)
	var column := InventorySkin.column(panel,5)
	var head := InventorySkin.row(column,8)
	GearUI.title(head,"stash","仓库收纳")
	_balance = InventorySkin.money_box(head)
	GearUI.action(head,"返回",close_panel)
	GearUI.rule(column)
	var shelf := InventorySkin.row(column,5)
	for id: String in StashCases.TYPES:
		var k: Dictionary = StashCases.TYPES[id]
		var offer := InventorySkin.row(shelf,1)
		InventorySkin.picture(offer,InventorySkin.item_icon(id),Vector2(26,26),k.name)
		var button := GearUI.action(offer,GameState.format_money(k.price),_purchase.bind(id))
		button.tooltip_text = "购入%s · 占 %d×%d 格 · 收纳%s" % [k.name,k.outer.x,k.outer.y,k.label]
		button.accessibility_name = button.tooltip_text
		_prices[id] = button
	GearUI.rule(column)
	var grids := InventorySkin.row(column,14)
	var left := InventorySkin.column(grids,3)
	InventorySkin.heading(left,"stash","庄园仓库")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(198,153)
	left.add_child(scroll)
	_warehouse = LootContentsView.new()
	_warehouse.stash_access = true
	_warehouse.storage_mode = true
	_warehouse.allow_equip_right_click = false
	_warehouse.case_open_requested.connect(open_case)
	_warehouse.item_confirmed.connect(func(it: ItemInstance):
		if StashCases.TYPES.has(it.def_id): open_case(it)
		elif _case != null: _warehouse._quick_transfer_at(it.gx,it.gy)
		else: _tell("请先打开收纳箱"))
	scroll.add_child(_warehouse)
	var right := InventorySkin.column(grids,3)
	right.custom_minimum_size.x = 178
	var selected := InventorySkin.row(right)
	_portrait = InventorySkin.picture(selected,null,Vector2(27,27))
	_title = InventorySkin.label(selected,"",InventorySkin.GOLD)
	_inside = LootContentsView.new()
	_inside.stash_access = true
	_inside.storage_mode = true
	_inside.allow_equip_right_click = false
	right.add_child(_inside)
	_inside.item_confirmed.connect(func(it: ItemInstance): _inside._quick_transfer_at(it.gx,it.gy))
	_stats = InventorySkin.label(right,"",InventorySkin.MUTED)
	_notice = InventorySkin.label(column,"",InventorySkin.SAFE)
	_inside.operation_denied.connect(_tell)
	_warehouse.operation_denied.connect(_tell)


func _tell(message: String) -> void:
	_notice.text = message


func open_panel(selected: ItemInstance = null) -> void:
	TarkovGridView.cancel_drag_restore()
	if selected == null:
		for item in GameState.stash.items:
			if StashCases.TYPES.has(item.def_id):
				selected = item
				break
	_warehouse.bind_inventory(GameState.stash,null,18)
	_tell("A 存取　LB/RB 换栏　R3 拿起" if UiFeedback.active_pad >= 0 else "右键打开箱体　·　Shift 点击或拖动存取")
	open_case(selected)
	show()
	if UiFeedback.navigating or UiFeedback.active_pad>=0: _warehouse.grab_focus()


func open_case(item: ItemInstance) -> void:
	if item != null and (not StashCases.TYPES.has(item.def_id) or GameState.stash.get_by_uid(item.uid) != item): return
	TarkovGridView.cancel_drag_restore()
	if _case != null and _case.case_inventory().changed.is_connected(_refresh): _case.case_inventory().changed.disconnect(_refresh)
	_case = item
	_warehouse.opened_case_uid = item.uid if item != null else -1
	_warehouse.queue_redraw()
	_inside.visible = _case != null
	if _case != null:
		var contents := _case.case_inventory()
		_warehouse.quick_target_inv = contents
		_inside.bind_inventory(contents,GameState.stash,19)
		contents.changed.connect(_refresh)
	else: _warehouse.quick_target_inv = null
	_refresh()


func _refresh() -> void:
	InventorySkin.set_money_box(_balance,GameState.gold)
	for id: String in _prices:
		var button: Button = _prices[id]
		var price := int(StashCases.TYPES[id].price)
		button.disabled = GameState.gold < price
		button.tooltip_text = button.accessibility_name + EstateBusiness.spending_note(price)
	if _case == null:
		_title.text = "尚未打开收纳箱"
		_portrait.texture = InventorySkin.symbol("sealed")
		_stats.text = "可在上方购入箱体"
		return
	var data: Dictionary = StashCases.TYPES[_case.def_id]
	var grid := _case.case_inventory()
	_title.text = data.name
	_portrait.texture = InventorySkin.item_icon(_case.def_id)
	_stats.text = "%d×%d 格 · 空余 %d 格\n%s" % [grid.cols,grid.rows,grid.free_cells(),data.label]


func _purchase(id: String) -> void:
	var result := GameState.buy_stash_case(id)
	_tell(result.msg)
	if result.ok:
		AudioManager.play_sfx("sfx_coin")
		open_case(result.item)


func close_panel() -> void:
	open_case(null)
	hide()
	closed.emit()
