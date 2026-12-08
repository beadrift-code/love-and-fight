class_name InventoryModal
extends CanvasLayer
## 塔科夫式多尺寸网格背包 / 安全箱 / 主宅仓库一体化界面（Tab / I 打开，R 键旋转物品）

signal closed

var show_stash: bool = false
var _root: Control = null
var _equip_lbl: Label = null
var _info_lbl: Label = null
var _val_lbl: Label = null
var _bp_view: TarkovGridView = null
var _sb_view: TarkovGridView = null
var _stash_box: VBoxContainer = null
var _stash_view: TarkovGridView = null
var _sell_btn: Button = null


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.05, 0.04, 0.08, 0.78)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 18)
	panel.size = Vector2(600, 324)
	_root.add_child(panel)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 6)
	panel.add_child(outer_v)

	# Header bar
	var header := HBoxContainer.new()
	outer_v.add_child(header)

	var title := Label.new()
	title.text = "◆ 塔科夫网格行囊与安全箱  (左键抓放 | R键90°旋转 | 右键装备/快移)"
	title.add_theme_color_override("font_color", Color("#fae078"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Tab]"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	# Main 3-column body
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(body)

	# Column 1: Equipped Loadout & Partner Blessing
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(168, 0)
	left_v.add_theme_constant_override("separation", 5)
	body.add_child(left_v)

	var eq_head := Label.new()
	eq_head.text = "【当前披挂与契约】"
	eq_head.add_theme_color_override("font_color", Color("#e85d68"))
	left_v.add_child(eq_head)

	_equip_lbl = Label.new()
	_equip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_lbl.custom_minimum_size = Vector2(164, 145)
	left_v.add_child(_equip_lbl)

	_val_lbl = Label.new()
	_val_lbl.add_theme_color_override("font_color", Color("#dba948"))
	left_v.add_child(_val_lbl)

	_sell_btn = Button.new()
	_sell_btn.text = "售出背包矿石奇物"
	_sell_btn.pressed.connect(_on_sell_loot)
	left_v.add_child(_sell_btn)

	# Column 2: Backpack (6x5) + Safe Box (2x2 / 3x2)
	var mid_v := VBoxContainer.new()
	mid_v.add_theme_constant_override("separation", 4)
	body.add_child(mid_v)

	var bp_title := Label.new()
	bp_title.text = "随身背包 (6×5 阵亡未投保掉落)"
	bp_title.add_theme_color_override("font_color", Color("#ded5d8"))
	mid_v.add_child(bp_title)

	_bp_view = TarkovGridView.new()
	_bp_view.item_hovered.connect(_on_item_hovered)
	_bp_view.equipment_changed.connect(refresh_ui)
	mid_v.add_child(_bp_view)

	var sb_title := Label.new()
	sb_title.text = "秘银安全箱 (100% 死亡保留)"
	sb_title.add_theme_color_override("font_color", Color("#8ce6eb"))
	mid_v.add_child(sb_title)

	_sb_view = TarkovGridView.new()
	_sb_view.item_hovered.connect(_on_item_hovered)
	_sb_view.equipment_changed.connect(refresh_ui)
	mid_v.add_child(_sb_view)

	# Column 3: Manor Vault Stash (10x8, visible when in Homestead)
	_stash_box = VBoxContainer.new()
	_stash_box.add_theme_constant_override("separation", 4)
	body.add_child(_stash_box)

	var st_title := Label.new()
	st_title.text = "领主主宅大仓库 (10×8 永久存储)"
	st_title.add_theme_color_override("font_color", Color("#cfa8f5"))
	_stash_box.add_child(st_title)

	_stash_view = TarkovGridView.new()
	_stash_view.item_hovered.connect(_on_item_hovered)
	_stash_view.equipment_changed.connect(refresh_ui)
	_stash_box.add_child(_stash_view)

	# Footer Tooltip
	_info_lbl = Label.new()
	_info_lbl.text = "将鼠标移至物品上查看占格尺寸与属性；拖拽中或悬停时按 R 键可 90° 旋转物品。"
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_lbl.custom_minimum_size = Vector2(570, 34)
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


func refresh_ui() -> void:
	if _bp_view == null:
		return
	var target_for_bp: GridInventory = GameState.stash if show_stash else GameState.safe_box
	_bp_view.bind_inventory(GameState.backpack, target_for_bp)
	_sb_view.bind_inventory(GameState.safe_box, GameState.backpack)
	_stash_view.bind_inventory(GameState.stash, GameState.backpack)
	_stash_box.visible = show_stash
	_sell_btn.visible = show_stash

	var wname: String = str(ItemDB.get_item(GameState.equipped_weapon).get("name", "无"))
	var pname: String = str(ItemDB.get_item(GameState.equipped_pickaxe).get("name", "无"))
	var aname: String = str(ItemDB.get_item(GameState.equipped_armor).get("name", "无"))
	var gdef: Dictionary = ItemDB.get_girl(GameState.active_partner_id)
	var ptitle: String = "%s (%s)" % [str(gdef.get("name", "无")), str(gdef.get("blessing_name", "无"))]

	_equip_lbl.text = "主武器: %s\n矿  镐: %s (镐力%d)\n护  甲: %s (防+%d)\n生  命: %d / %d\n金  币: %d G\n契  约: %s" % [
		wname, pname, GameState.get_pickaxe_power(), aname, GameState.get_defense(),
		GameState.hp, GameState.get_max_hp(), GameState.gold, ptitle
	]
	var total_v: int = GameState.backpack.total_sell_value() + GameState.safe_box.total_sell_value()
	_val_lbl.text = "携带战利品估值: %d G" % total_v


func _on_item_hovered(txt: String) -> void:
	if _info_lbl != null:
		_info_lbl.text = txt


func _on_sell_loot() -> void:
	var res: Dictionary = GameState.sell_all_backpack_loot()
	var cnt: int = int(res.get("count", 0))
	if cnt > 0:
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_info_lbl.text = "已出售 %d 件矿石/普通奇物，获得 +%d G！（怪物娘礼物与装备已自动保留）" % [cnt, int(res.get("gold", 0))]
	else:
		_info_lbl.text = "随身背包中没有可快速出售的普通矿石或奇物。"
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
					if not _sb_view.rotate_hovered_item_in_place() and show_stash:
						_stash_view.rotate_hovered_item_in_place()
			_bp_view.queue_redraw()
			_sb_view.queue_redraw()
			_stash_view.queue_redraw()
			get_viewport().set_input_as_handled()
