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

var _searching_inst: ItemInstance = null
var _search_elapsed: float = 0.0
var _search_dur: float = 0.6


func _ready() -> void:
	layer = 31
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(24, 16)
	panel.size = Vector2(592, 328)
	root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	panel.add_child(outer)

	var top := HBoxContainer.new()
	outer.add_child(top)

	_title_lbl = Label.new()
	_title_lbl.text = "◆ 正在摸索容器..."
	_title_lbl.add_theme_color_override("font_color", Color("#fae078"))
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title_lbl)

	var take_all := Button.new()
	take_all.text = "一键拿取已鉴定"
	take_all.pressed.connect(_on_take_all_revealed)
	top.add_child(take_all)

	var close_btn := Button.new()
	close_btn.text = "关闭 [E/Esc]"
	close_btn.pressed.connect(close_modal)
	top.add_child(close_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	outer.add_child(_status_lbl)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)

	# Left: Player Backpack + Safe Box
	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 4)
	body.add_child(left_v)

	_weight_lbl = Label.new()
	left_v.add_child(_weight_lbl)

	_bp_view = TarkovGridView.new()
	_bp_view.item_hovered.connect(func(t: String): _info_lbl.text = t)
	_bp_view.item_discarded.connect(func(it: ItemInstance): item_dropped_to_world.emit(it))
	left_v.add_child(_bp_view)

	var sb_l := Label.new()
	sb_l.text = "秘银安全箱 (死亡 100% 保留)"
	sb_l.add_theme_color_override("font_color", Color("#8ce6eb"))
	left_v.add_child(sb_l)

	_sb_view = TarkovGridView.new()
	_sb_view.item_hovered.connect(func(t: String): _info_lbl.text = t)
	left_v.add_child(_sb_view)

	# Right: Loot Container Grid
	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 4)
	body.add_child(right_v)

	var r_head := Label.new()
	r_head.text = "容器战利品（Shift+左键快拿 | R旋转 | Del丢弃）"
	r_head.add_theme_color_override("font_color", Color("#cfa8f5"))
	right_v.add_child(r_head)

	_box_view = TarkovGridView.new()
	_box_view.allow_equip_right_click = false
	_box_view.item_hovered.connect(func(t: String): _info_lbl.text = t)
	right_v.add_child(_box_view)

	_info_lbl = Label.new()
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_lbl.custom_minimum_size = Vector2(564, 34)
	_info_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	outer.add_child(_info_lbl)


func open_container(inv: GridInventory, title: String) -> void:
	container_inv = inv
	container_title = title
	_searching_inst = null
	_search_elapsed = 0.0
	visible = true
	_title_lbl.text = "◆ 正在搜索：%s" % container_title
	_bp_view.bind_inventory(GameState.backpack, container_inv, 15)
	_sb_view.bind_inventory(GameState.safe_box, GameState.backpack, 16)
	_box_view.bind_inventory(container_inv, GameState.backpack, 18)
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
			_status_lbl.text = "正在摸索鉴定未知物品..."
			return
	_box_view.searching_uid = -1
	_box_view.search_progress = 0.0
	_status_lbl.text = "容器搜索完毕！可将高价值奇物拖入安全箱或按 R 旋转塞入背包。"


func _process(delta: float) -> void:
	if not visible or container_inv == null:
		return
	_update_weight_label()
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
				_status_lbl.text = "★★★ 天选出货！核心奇物【%s】！快塞安全箱并围绕它构筑流派！！" % str(d.get("name", ""))
			elif r >= 5:
				AudioManager.play_sfx("sfx_reveal_high", -2.0, 0.05)
				_status_lbl.add_theme_color_override("font_color", Color("#ff5c6c") if r == 6 else Color("#fae078"))
				_status_lbl.text = "★ 爆出%s！【%s】估值 %dG！！" % [
					str(ItemDB.get_rarity_info(r)["name"]), str(d.get("name", "")), int(d.get("sell_value", 0))
				]
			else:
				AudioManager.play_sfx("sfx_reveal", -6.0, 0.1)
			container_inv.changed.emit()
			_pick_next_unsearched()


func _update_weight_label() -> void:
	if _weight_lbl == null: return
	var w: float = GameState.get_total_weight_kg()
	var mx: float = GameState.get_max_carry_kg()
	var tier: int = GameState.get_encumbrance_tier()
	var tag: String = " [严重超重!]" if tier == 2 else (" [偏重]" if tier == 1 else "")
	_weight_lbl.text = "随身背包 (%d×%d) | 负重 %.1f/%.0fkg%s" % [GameState.backpack.cols, GameState.backpack.rows, w, mx, tag]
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
