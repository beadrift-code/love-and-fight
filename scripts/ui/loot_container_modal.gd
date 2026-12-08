class_name LootContainerModal
extends CanvasLayer
## 真·塔科夫/暗区摸箱搜索鉴定界面：
## - 打开宝箱/保险箱后，容器内物品初始呈「?」未鉴定状态，逐件进行搜索读条显形
## - 摸出 T5 传说金 / T6 绝密大红触发专属高光提示与音效！
## - 支持实时拖拽、R 键 90° 旋转、Shift+左键快移进背包或安全箱、Del 键丢弃腾格

signal closed
signal item_dropped_to_world(inst: ItemInstance)

var container_inv: GridInventory = null
var container_title: String = "深渊宝箱"

var _title_lbl: Label = null
var _status_lbl: Label = null
var _weight_lbl: Label = null
var _info_lbl: Label = null
var _bp_view: TarkovGridView = null
var _sb_view: TarkovGridView = null
var _box_view: TarkovGridView = null

const SILVER := Color("#b9bec5")
const BRASS := Color("#edc989")
const GRID_HINT := "Shift 快移   R 旋转   Del 丢弃"

var _panel: PanelContainer
var _take_all: Button
var _notice_left := 0.0
var _search_total := 0
var _searching_inst: ItemInstance = null
var _search_elapsed: float = 0.0
var _search_dur: float = 0.6


func _ready() -> void:
	layer = 31
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP

	_panel = PanelContainer.new()
	root.add_child(_panel)
	_panel.position = Vector2(8, 43)
	_panel.custom_minimum_size.x = 212
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#201e2af7")
	frame.border_color = Color("#77717a")
	frame.set_border_width_all(1)
	frame.content_margin_left = 8
	frame.content_margin_right = 8
	frame.content_margin_top = 6
	frame.content_margin_bottom = 6
	_panel.add_theme_stylebox_override("panel", frame)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	_panel.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	content.add_child(header)
	var badge := TextureRect.new()
	var chest_icon := AtlasTexture.new()
	chest_icon.atlas = preload("res://assets/sprites/furniture/prop_loot_chests.png")
	chest_icon.region = Rect2(0, 8, 32, 24)
	badge.texture = chest_icon
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(18, 14)
	header.add_child(badge)
	_title_lbl = _label(header, "", BRASS)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var close_btn := Button.new()
	close_btn.text = "关闭 E"
	close_btn.tooltip_text = "E / Esc 关闭"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)
	_rule(content)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	content.add_child(columns)
	var loot := VBoxContainer.new()
	loot.add_theme_constant_override("separation", 3)
	columns.add_child(loot)
	_label(loot, "箱内物品", SILVER)
	_box_view = _grid(loot)
	_box_view.allow_equip_right_click = true
	_box_view.equipment_changed.connect(_on_gear_equipped_in_raid)
	_box_view.item_discarded.connect(func(it: ItemInstance): item_dropped_to_world.emit(it))
	_status_lbl = _label(loot, "", BRASS)
	_status_lbl.custom_minimum_size.x = 72
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var pack := VBoxContainer.new()
	pack.add_theme_constant_override("separation", 3)
	columns.add_child(pack)
	_weight_lbl = _label(pack, "", SILVER)
	_bp_view = _grid(pack)
	_bp_view.equipment_changed.connect(_on_gear_equipped_in_raid)
	_bp_view.item_discarded.connect(func(it: ItemInstance): item_dropped_to_world.emit(it))
	var secure := _label(loot, "安全箱", Color("#9eb8b4"))
	secure.tooltip_text = "安全箱内的物品在死亡后保留"
	_sb_view = _grid(loot)

	_rule(content)
	_take_all = Button.new()
	_take_all.text = "收取已鉴定物品"
	_take_all.pressed.connect(_on_take_all_revealed)
	content.add_child(_take_all)
	_info_lbl = _label(content, GRID_HINT, SILVER)
	_info_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_lbl.mouse_filter = Control.MOUSE_FILTER_PASS


func _label(parent: Control, text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = Color("#524852")
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)


func _grid(parent: Control) -> TarkovGridView:
	var grid := TarkovGridView.new()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid.item_hovered.connect(_show_info)
	parent.add_child(grid)
	return grid


func _on_gear_equipped_in_raid() -> void:
	if container_inv != null:
		var cols := container_inv.cols + maxi(GameState.backpack.cols, GameState.safe_box.cols)
		var cell := clampi(floori(235.0 / cols), 12, 16)
		_bp_view.bind_inventory(GameState.backpack, container_inv, cell)
		_sb_view.bind_inventory(GameState.safe_box, GameState.backpack, cell)
		_box_view.bind_inventory(container_inv, GameState.backpack, cell)
	_update_weight_label()
	_info_lbl.text = "★ 已直接穿戴装备！（旧装备已自动换回容器或背包）"


func _show_info(detail: String) -> void:
	_info_lbl.text = detail.get_slice("\n", 0)
	_info_lbl.tooltip_text = detail


func open_container(inv: GridInventory, title: String) -> void:
	container_inv = inv
	container_title = title
	_searching_inst = null
	_search_elapsed = 0.0
	_notice_left = 0.0
	_search_total = inv.items.size()
	_title_lbl.text = title.trim_prefix("[普通]")
	_title_lbl.tooltip_text = title
	_info_lbl.text = GRID_HINT
	_info_lbl.tooltip_text = ""
	_box_view.searching_uid = -1
	_box_view.search_progress = 0.0
	var cols := inv.cols + maxi(GameState.backpack.cols, GameState.safe_box.cols)
	var cell := clampi(floori(235.0 / cols), 12, 16)
	_bp_view.bind_inventory(GameState.backpack, container_inv, cell)
	_sb_view.bind_inventory(GameState.safe_box, GameState.backpack, cell)
	_box_view.bind_inventory(container_inv, GameState.backpack, cell)
	visible = true
	_panel.call_deferred("reset_size")
	_update_weight_label()
	_pick_next_unsearched()


func close_modal() -> void:
	TarkovGridView.cancel_drag_restore()
	visible = false
	_searching_inst = null
	closed.emit()


func _pick_next_unsearched() -> void:
	_searching_inst = null
	if container_inv == null:
		return
	for it in container_inv.items:
		if not it.searched:
			_searching_inst = it
			var r: int = ItemDB.get_item_rarity(it.def_id)
			_search_dur = float(ItemDB.get_rarity_info(r).get("search_sec", 0.6))
			_search_elapsed = 0.0
			AudioManager.play_sfx("sfx_rummage", -7.0, 0.12)
			_refresh_status()
			return
	_box_view.searching_uid = -1
	_box_view.search_progress = 0.0
	_box_view.queue_redraw()
	_refresh_status()


func _refresh_status() -> void:
	var unknown := 0
	for it in container_inv.items:
		if not it.searched:
			unknown += 1
	_take_all.disabled = unknown == container_inv.items.size()
	if _notice_left > 0.0:
		return
	_status_lbl.add_theme_color_override("font_color", BRASS)
	if unknown > 0:
		_status_lbl.text = "鉴定 %d/%d" % [_search_total - unknown + 1, _search_total]
	else:
		_status_lbl.text = "已搜空" if container_inv.items.is_empty() else "搜索完毕"
	_status_lbl.tooltip_text = _status_lbl.text



func _process(delta: float) -> void:
	if not visible or container_inv == null:
		return
	_update_weight_label()
	_notice_left = maxf(0.0, _notice_left - delta)
	_refresh_status()
	if _searching_inst != null:
		_search_elapsed += delta
		_box_view.searching_uid = _searching_inst.uid
		_box_view.search_progress = _search_elapsed / maxf(0.1, _search_dur)
		_box_view.queue_redraw()
		if _search_elapsed >= _search_dur:
			_searching_inst.searched = true
			GameState.discover_item(_searching_inst.def_id)
			var d: Dictionary = ItemDB.get_item(_searching_inst.def_id)
			var r: int = int(d.get("rarity", 1))
			if r == 0:
				AudioManager.play_sfx("sfx_bell", -1.0, 0.04)
				AudioManager.play_sfx("sfx_reveal_high", -1.0, 0.04)
				_status_lbl.add_theme_color_override("font_color", Color("#68f2e8"))
				_notice_left = 2.0
				_status_lbl.text = "核心奇物"
				_status_lbl.tooltip_text = str(d.get("name", ""))
			elif r >= 5:
				AudioManager.play_sfx("sfx_reveal_high", -2.0, 0.05)
				_status_lbl.add_theme_color_override("font_color", Color("#ff5c6c") if r == 6 else Color("#fae078"))
				_notice_left = 2.0
				_status_lbl.text = "%s发现" % ItemDB.get_rarity_info(r)["name"]
				_status_lbl.tooltip_text = "%s · %d G" % [d.get("name", ""), d.get("sell_value", 0)]
			else:
				AudioManager.play_sfx("sfx_reveal", -6.0, 0.1)
			container_inv.changed.emit()
			_pick_next_unsearched()


func _update_weight_label() -> void:
	if _weight_lbl == null: return
	var w: float = GameState.get_total_weight_kg()
	var mx: float = GameState.get_max_carry_kg()
	var tier: int = GameState.get_encumbrance_tier()
	var tag := "严重超重" if tier == 2 else ("偏重" if tier == 1 else "")
	_weight_lbl.text = "背包  %.1f/%.0f kg" % [w, mx]
	_weight_lbl.tooltip_text = "负重 %.1f / %.0f kg %s" % [w, mx, tag]
	_weight_lbl.add_theme_color_override("font_color", Color("#ff5c6c") if tier == 2 else (Color("#fae078") if tier == 1 else Color("#ded5d8")))


func _on_take_all_revealed() -> void:
	if container_inv == null:
		return
	var moved: int = 0
	for i in range(container_inv.items.size() - 1, -1, -1):
		var it: ItemInstance = container_inv.items[i]
		if not it.searched:
			continue
		var copy_i: ItemInstance = ItemInstance.from_dict(it.to_dict())
		if GameState.backpack.try_place_instance_auto(copy_i):
			container_inv.items.remove_at(i)
			moved += 1
	if moved > 0:
		container_inv.changed.emit()
		AudioManager.play_sfx("sfx_coin", -6.0, 0.1)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E, KEY_TAB]:
			close_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			if not TarkovGridView.rotate_active_drag():
				if not _bp_view.rotate_hovered_item_in_place():
					if not _sb_view.rotate_hovered_item_in_place():
						_box_view.rotate_hovered_item_in_place()
			_bp_view.queue_redraw()
			_sb_view.queue_redraw()
			_box_view.queue_redraw()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_DELETE:
			_bp_view.discard_hovered_item()
			get_viewport().set_input_as_handled()
