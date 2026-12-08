class_name InventoryModal
extends CanvasLayer
## 完整 7 槽位装备纸娃娃 + 战术胸挂 + 动态背包 + 秘银安全箱 + 10×8 主宅大仓库 + 负重与战前投保一体化界面

signal closed
signal item_dropped_to_world(inst: ItemInstance)

var show_stash: bool = false
var _equip_lbl: Label = null
var _weight_lbl: Label = null
var _info_lbl: Label = null
var _bp_view: TarkovGridView = null
var _rig_view: TarkovGridView = null
var _sb_view: TarkovGridView = null
var _stash_box: VBoxContainer = null
var _stash_view: TarkovGridView = null
var _insure_btn: Button = null
var _sell_btn: Button = null


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.05, 0.04, 0.08, 0.80)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.position = Vector2(12, 10)
	panel.size = Vector2(616, 340)
	root.add_child(panel)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 4)
	panel.add_child(outer_v)

	var header := HBoxContainer.new()
	outer_v.add_child(header)

	var title := Label.new()
	title.text = "◆ 战术披挂与塔科夫网格行囊 (左键抓放 | R旋转 | 右键装备 | Alt+右拆分 | Del丢弃)"
	title.add_theme_color_override("font_color", Color("#fae078"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Tab]"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(body)

	# Column 1: 7 Paper-Doll Slots + Weight + Insurance
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(166, 0)
	left_v.add_theme_constant_override("separation", 3)
	body.add_child(left_v)

	var eq_head := Label.new()
	eq_head.text = "【11 槽位纸娃娃装备】"
	eq_head.add_theme_color_override("font_color", Color("#e85d68"))
	left_v.add_child(eq_head)

	_equip_lbl = Label.new()
	_equip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_lbl.custom_minimum_size = Vector2(164, 174)
	left_v.add_child(_equip_lbl)

	_weight_lbl = Label.new()
	left_v.add_child(_weight_lbl)

	_insure_btn = Button.new()
	_insure_btn.text = "战前一键投保装备"
	_insure_btn.pressed.connect(_on_insure_all)
	left_v.add_child(_insure_btn)

	_sell_btn = Button.new()
	_sell_btn.text = "售出背包矿石奇物"
	_sell_btn.pressed.connect(_on_sell_loot)
	left_v.add_child(_sell_btn)

	# Column 2: Dynamic Backpack + Rig + Safe Box
	var mid_v := VBoxContainer.new()
	mid_v.add_theme_constant_override("separation", 3)
	body.add_child(mid_v)

	var bp_t := Label.new()
	bp_t.text = "随身背包 (随背包扩容)"
	bp_t.add_theme_color_override("font_color", Color("#ded5d8"))
	mid_v.add_child(bp_t)

	_bp_view = TarkovGridView.new()
	_bp_view.item_hovered.connect(_on_item_hovered)
	_bp_view.equipment_changed.connect(refresh_ui)
	_bp_view.item_discarded.connect(func(it: ItemInstance): item_dropped_to_world.emit(it))
	mid_v.add_child(_bp_view)

	var rig_sb_row := HBoxContainer.new()
	rig_sb_row.add_theme_constant_override("separation", 8)
	mid_v.add_child(rig_sb_row)

	var rig_col := VBoxContainer.new()
	rig_sb_row.add_child(rig_col)
	var rig_t := Label.new()
	rig_t.text = "装备袋(弹药/药品)"
	rig_t.add_theme_color_override("font_color", Color("#fae078"))
	rig_col.add_child(rig_t)
	_rig_view = TarkovGridView.new()
	_rig_view.item_hovered.connect(_on_item_hovered)
	_rig_view.equipment_changed.connect(refresh_ui)
	rig_col.add_child(_rig_view)

	var sb_col := VBoxContainer.new()
	rig_sb_row.add_child(sb_col)
	var sb_t := Label.new()
	sb_t.text = "安全箱(不掉)"
	sb_t.add_theme_color_override("font_color", Color("#8ce6eb"))
	sb_col.add_child(sb_t)
	_sb_view = TarkovGridView.new()
	_sb_view.item_hovered.connect(_on_item_hovered)
	_sb_view.equipment_changed.connect(refresh_ui)
	sb_col.add_child(_sb_view)

	# Column 3: Manor Vault Stash (10x8)
	_stash_box = VBoxContainer.new()
	_stash_box.add_theme_constant_override("separation", 3)
	body.add_child(_stash_box)

	var st_title := Label.new()
	st_title.text = "领主主宅大仓库 (10×8 永久存储)"
	st_title.add_theme_color_override("font_color", Color("#cfa8f5"))
	_stash_box.add_child(st_title)

	_stash_view = TarkovGridView.new()
	_stash_view.item_hovered.connect(_on_item_hovered)
	_stash_view.equipment_changed.connect(refresh_ui)
	_stash_box.add_child(_stash_view)

	_info_lbl = Label.new()
	_info_lbl.text = "悬停查看暗区品质(T1~T6)、穿甲等级、护甲耐久与重量；战斗中按 R 换弹，按 X 切主副武器。"
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_lbl.custom_minimum_size = Vector2(590, 32)
	_info_lbl.add_theme_color_override("font_color", Color("#b8aeb2"))
	outer_v.add_child(_info_lbl)


func open_modal(include_stash: bool) -> void:
	show_stash = include_stash
	visible = true
	refresh_ui()


func close_modal() -> void:
	TarkovGridView.cancel_drag_restore()
	visible = false
	closed.emit()


func _slot_text(slot_k: String, label: String) -> String:
	var inst: ItemInstance = GameState.equip_slots.get(slot_k)
	if inst == null:
		return "%s: 空" % label
	var d: Dictionary = ItemDB.get_item(inst.def_id)
	var extra: String = ""
	if inst.get_max_durability() > 0.0:
		extra = " (%d/%d)" % [int(inst.durability), int(inst.get_max_durability())]
	var ins_s: String = "[保]" if inst.insured else ""
	return "%s: %s%s%s" % [label, str(d.get("name", "")).left(7), extra, ins_s]


func refresh_ui() -> void:
	if _bp_view == null:
		return
	var target_for_bp: GridInventory = GameState.stash if show_stash else GameState.safe_box
	var bp_cpx: int = 12 if GameState.backpack.cols >= 9 else (13 if GameState.backpack.cols >= 8 else 15)
	var rig_cpx: int = 12 if GameState.rig_inv.cols >= 5 else 14
	_bp_view.bind_inventory(GameState.backpack, target_for_bp, bp_cpx)
	_rig_view.bind_inventory(GameState.rig_inv, GameState.backpack, rig_cpx)
	_sb_view.bind_inventory(GameState.safe_box, GameState.backpack, 14)
	_stash_view.bind_inventory(GameState.stash, GameState.backpack, 14)
	_stash_box.visible = show_stash
	_sell_btn.visible = show_stash
	_insure_btn.visible = show_stash

	var ins_cost: int = GameState.get_insure_all_cost()
	_insure_btn.text = "全装备已投保" if ins_cost <= 0 else "战前投保 (%dG)" % ins_cost
	_insure_btn.disabled = (ins_cost <= 0 or GameState.gold < ins_cost)

	var gdef: Dictionary = ItemDB.get_girl(GameState.active_partner_id)
	_equip_lbl.text = "%s\n%s\n%s\n%s | %s\n%s | %s\n%s\n%s\n%s | %s | %s\n契约: %s" % [
		_slot_text("primary", "主手"),
		_slot_text("secondary", "副手"),
		_slot_text("pickaxe", "矿镐"),
		_slot_text("helmet", "头盔"),
		_slot_text("armor", "胸甲"),
		_slot_text("legs", "腿甲"),
		_slot_text("rig", "装备袋"),
		_slot_text("bag", "背包"),
		_slot_text("acc1", "饰1"),
		_slot_text("acc2", "饰2"),
		_slot_text("acc3", "饰3"),
		str(gdef.get("name", "无")),
	]
	var w: float = GameState.get_total_weight_kg()
	var mx: float = GameState.get_max_carry_kg()
	var tier: int = GameState.get_encumbrance_tier()
	_weight_lbl.text = "负重: %.1f/%.0fkg | 估值 %dG" % [w, mx, GameState.backpack.total_sell_value() + GameState.rig_inv.total_sell_value() + GameState.safe_box.total_sell_value()]
	_weight_lbl.add_theme_color_override("font_color", Color("#ff5c6c") if tier == 2 else (Color("#fae078") if tier == 1 else Color("#8ce6eb")))


func _on_item_hovered(txt: String) -> void:
	if _info_lbl != null:
		_info_lbl.text = txt


func _on_insure_all() -> void:
	var res: Dictionary = GameState.insure_all_equipped()
	_info_lbl.text = str(res.get("msg", ""))
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
	refresh_ui()


func _on_sell_loot() -> void:
	var res: Dictionary = GameState.sell_all_backpack_loot("smith")
	var cnt: int = int(res.get("count", 0))
	if cnt > 0:
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_info_lbl.text = "已出售 %d 件矿石/普通奇物，获得 +%d G！" % [cnt, int(res.get("gold", 0))]
	else:
		_info_lbl.text = "背包中没有可快速出售的普通矿石或奇物。"
	refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB, KEY_I, KEY_ESCAPE]:
			close_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			if not TarkovGridView.rotate_active_drag():
				if not _bp_view.rotate_hovered_item_in_place():
					if not _rig_view.rotate_hovered_item_in_place():
						if not _sb_view.rotate_hovered_item_in_place() and show_stash:
							_stash_view.rotate_hovered_item_in_place()
			_bp_view.queue_redraw()
			_rig_view.queue_redraw()
			_sb_view.queue_redraw()
			_stash_view.queue_redraw()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_DELETE:
			_bp_view.discard_hovered_item()
			get_viewport().set_input_as_handled()
