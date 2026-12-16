class_name InventoryModal
extends CanvasLayer

const Trim := preload("res://scripts/ui/ledger_trim.gd")
const GearUI := preload("res://scripts/ui/gear_ui.gd")

const SALE := preload("res://scripts/ui/sale_confirmation.gd")
## Personal inventory docks the inspection card. Warehouse and raid views keep their own layout.

signal closed
signal loadout_requested
signal restock_requested
signal item_dropped_to_world(inst: ItemInstance)

var show_stash := false
# Only the handoff uses this layout. Tab and the equipment back button restore the full estate.
var _gift := false
var _gift_confirm := false
var _root: Control
var _shade: ColorRect
var _pack: PanelContainer
var _equipment: PanelContainer
var _equipment_overview: VBoxContainer
var _weapon_page: VBoxContainer
var _page_weapon: ItemInstance
var _ctrl_page := false
var _ctrl_down := false
var _page_anchor: Control
var _weapon_mag: Label
var _weapon_notice: Label
var _socket_widgets: Array[WeaponSocketSlot] = []
var _stash_box: PanelContainer
var _bp_view: LootContentsView
var _rig_view: LootContentsView
var _sb_view: LootContentsView
var _safe_label: Label
var _kc_view: LootContentsView
var _stash_view: LootContentsView
var _slot_widgets: Dictionary = {}
const Inspection := preload("res://scripts/ui/wardrobe_inspect.gd")
var _doll: CharacterRig
var _inspect: Inspection
var _personal := false
var _nav: Control
var _tabs: Array[Button] = []
var _balance: Label
var _contents: VBoxContainer
var _kit: VBoxContainer
var _pouches: HBoxContainer
var _cargo: VBoxContainer
var _load: VBoxContainer
var _manual: PanelContainer
var _pending_item: ItemInstance
var _dwell := 0.0
var _cases: StashCasesPanel
var _pointer: InventoryPointer
var _transfer: WeaponTransferPanel
var _bp_dims: Label
var _stash_scroll: ScrollContainer
var _expand_button: Button
var _expand_warning: Label
var _stash_dims: Label
var _hp_meter: ProgressBar
var _armor_meter: ProgressBar
var _attachment_count: Label
var _health: Label
var _armor: Label
var _style: HBoxContainer
var _bonus: Label
const ARMOR_MARKS := preload("res://scripts/ui/armor_marks.gd")
var _partner: Label
var _weight_lbl: Label
var _weight_bar: ProgressBar
var _worth_box: HBoxContainer
var _info_lbl: Label
var _help: Button
var _insure_btn: Button
var _parcels_btn: Button
var _sell_btn: Button
var _sale_quote := {}
var _watched: Array[GridInventory] = []
var _notice_left := 0.0
var _last_grid: LootContentsView
var _transfer_origin: Control
var _help_text: Label
var _keys: Label
var _active_rail: Control
const HOME_CONTROLS := "左键取放　R 旋转　右键穿戴 / 使用\nShift 快移　Alt＋右键拆分\n中键 / F2 检视　Ctrl 查看插槽"
const CONTROLS := "左键取放　R 旋转　右键穿戴 / 使用\nShift 快移　Alt＋右键拆分　X 丢弃\n中键 / F2 检视　Ctrl 查看插槽"


func _ready() -> void:
	layer = 30
	visible = false
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade = ColorRect.new()
	_root.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pack = GearUI.panel()
	_root.add_child(_pack)
	_build_pack()
	_stash_box = GearUI.panel()
	_root.add_child(_stash_box)
	_build_stash()
	_equipment = GearUI.panel()
	_root.add_child(_equipment)
	_build_equipment()
	_build_dossier()
	_cases = StashCasesPanel.new()
	_root.add_child(_cases)
	_cases.closed.connect(_return_from_cases)
	_pointer = InventoryPointer.new()
	_pointer.pack_grid = _bp_view
	_pointer.pack_panel = _pack
	_pointer.equipment_panel = _equipment
	_root.add_child(_pointer)
	_transfer = WeaponTransferPanel.new()
	_root.add_child(_transfer)
	_transfer.applied.connect(func(message: String): refresh_ui(); _show_notice(message))
	_transfer.visibility_changed.connect(func():
		_pointer.visible = not _transfer.visible
		if not _transfer.visible and is_instance_valid(_transfer_origin):
			_restore_focus.call_deferred(_transfer_origin)
			_transfer_origin = null)
	get_viewport().size_changed.connect(_position_panels)


func _chrome(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.SLATE,Color("#4e5362"),7,6))
	panel.draw.connect(func():
		var frame := Rect2(Vector2.ZERO,panel.size)
		Trim.header(panel)
		var active := panel==_active_rail
		InventorySkin.step_frame(panel,frame.grow(-2),InventorySkin.GILT.darkened(.18) if active else Color("#454755"))
		if active: InventorySkin.corners(panel,frame.grow(-2),InventorySkin.GILT))


func _build_dossier() -> void:
	_inspect = Inspection.new()
	_root.add_child(_inspect)
	_inspect.act.connect(_inspect_action)
	_inspect.hide()
	for panel: PanelContainer in [_pack,_equipment,_stash_box,_inspect]: _chrome(panel)
	_nav=Control.new()
	_root.add_child(_nav)
	_nav.size=Vector2(640,28)
	_nav.position=Vector2.ZERO
	_nav.draw.connect(func():
		_nav.draw_rect(Rect2(0,0,640,27),Color("#14171df5"))
		_nav.draw_rect(Rect2(0,26,640,1),Color("#827459"))
		Trim.wings(_nav,Vector2(320,13),72 if Loc.is_english() else 33,68))
	var row:=InventorySkin.row(_nav,4)
	row.position=Vector2(7,3)
	for caption in ["人物","仓库"]:
		var words: String = "Gear" if caption=="人物" and Loc.is_english() else caption
		var tab:=GearUI.action(row,words,_switch_bank.bind(caption=="人物"))
		tab.custom_minimum_size=Vector2(58,20)
		_tabs.append(tab)
	var brand:=InventorySkin.label(_nav,"鸦 巢",InventorySkin.HEADING)
	InventorySkin.engrave(brand,18 if not Loc.is_english() else 16)
	brand.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	brand.position=Vector2(228,2)
	brand.size=Vector2(184,21)
	_balance=InventorySkin.label(_nav,"",InventorySkin.GOLD)
	_balance.position=Vector2(447,5)
	_balance.size=Vector2(182,16)
	_balance.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	InventorySkin.menu_caption(_balance,11)
	_nav.hide()
	_manual = PanelContainer.new()
	_manual.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.RECESS_C,InventorySkin.GILT,8,7))
	_root.add_child(_manual)
	_help_text.reparent(_manual,false)
	_manual.z_index = 3
	_manual.hide()


func _group(parent: Control, gold := false) -> VBoxContainer:
	var group := InventorySkin.column(parent,2)
	group.alignment = BoxContainer.ALIGNMENT_CENTER
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.size_flags_vertical = Control.SIZE_EXPAND_FILL
	group.draw.connect(func():
		if not _personal: return
		var area := Rect2(Vector2.ZERO,group.size)
		group.draw_rect(area,Color("#1a1b22"))
		if gold: InventorySkin.step_frame(group,area)
		else: group.draw_rect(area.grow(-.5),InventorySkin.HAIRLINE.lightened(.06),false,1))
	return group


func _layout_pockets() -> void:
	# Keep each actual grid and its drag, focus and shortcut bindings alive.
	if _personal and _kit.get_parent()!=_contents:
		_kit.reparent(_contents,false)
		_contents.move_child(_kit,_cargo.get_index())
		_load.reparent(_equipment_overview,false)
		_contents.move_child(_keys,-1)
	elif not _personal and _kit.get_parent()==_contents:
		_kit.reparent(_pouches,false)
		_pouches.move_child(_kit,0)
		_load.reparent(_contents,false)
		_contents.move_child(_load,_pouches.get_index()+2)
	_manual.visible = _help.button_pressed
	_bonus.visible = not _personal
	_style.get_parent().get_parent().visible = not _personal or _style.visible
	_cargo.get_child(0).visible = _personal
	for view: LootContentsView in [_bp_view,_rig_view,_sb_view,_kc_view]:
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		view.inlaid = show_stash and not _gift
		view.get_parent().queue_redraw()
		view.queue_redraw()
	for slot: EquipmentSlot in _slot_widgets.values():
		slot.inlaid = show_stash and not _gift
		if slot.key in ["helmet","armor","legs","primary","secondary","pickaxe"]:
			slot.custom_minimum_size = Vector2(37,34) if _personal else Vector2(32,32)
		slot.queue_redraw()


func _switch_bank(personal: bool) -> void:
	if not show_stash or _gift or _transfer.visible or _cases.visible or not TarkovGridView.drag_state.is_empty(): return
	if _page_weapon!=null: _close_weapon_page()
	_personal=personal
	_pointer.dismiss()
	refresh_ui()
	_restore_focus(_bp_view)
	AudioManager.play_sfx("sfx_page",-10)


func _sync_view() -> void:
	_layout_pockets()
	_nav.visible=show_stash and not _gift and not _cases.visible
	_stash_box.visible=show_stash and not _gift and not _personal
	if not _personal: _inspect.present(null,null)
	_inspect.visible=_personal
	_pointer.docked=_personal
	_balance.text=GameState.format_money(GameState.gold)
	GearUI.style_tab(_tabs[0],_personal)
	GearUI.style_tab(_tabs[1],not _personal)
	preload("res://scripts/ui/style_c.gd").nav(_tabs[0],_personal)
	preload("res://scripts/ui/style_c.gd").nav(_tabs[1],not _personal)
	if _personal: _select_plate()
	_link_columns()


func _link_columns() -> void:
	# The stash and inspect plate share the middle. Never wrap left from
	# the backpack to the far-right equipment rail.
	_bp_view.focus_neighbor_left=NodePath()
	if _page_weapon!=null and not _socket_widgets.is_empty():
		_bp_view.focus_neighbor_right=_bp_view.get_path_to(_socket_widgets[0])
		for socket in _socket_widgets:
			socket.focus_neighbor_left=socket.get_path_to(_bp_view)
		return
	var target: Control = _stash_view if show_stash and not _personal else _slot_widgets.primary
	if _personal and _inspect._details.visible: target=_inspect._details
	_bp_view.focus_neighbor_right=_bp_view.get_path_to(target)
	_inspect._details.focus_neighbor_left=_inspect._details.get_path_to(_bp_view)
	_inspect._action.focus_neighbor_right=_inspect._action.get_path_to(_slot_widgets.primary)


func _select_plate(delta := 0.0) -> void:
	if not TarkovGridView.drag_state.is_empty(): return
	if _page_weapon != null and is_instance_valid(_page_anchor):
		# While sockets replace the equipment rail, keep the host in view.
		var part := _pointer._tip_item
		if _pointer._tip_source is LootContentsView and part != null and part.searched and GearCraft.PARTS.has(part.def_id):
			_inspect.present(part,_pointer._tip_source,true)
		else:
			_inspect.present(_page_weapon,_page_anchor,true)
		return
	var origin:=_pointer._tip_source
	var hovered:=_pointer._tip_item
	# Avoid changing the action under the cursor when crossing adjacent items.
	if hovered != _pending_item:
		_pending_item = hovered
		_dwell = 0.0
	_dwell += delta
	if _inspect.valid() and not _inspect._mounted and _dwell < .095 and not UiFeedback.navigating and UiFeedback.active_pad < 0:
		return
	if is_instance_valid(origin) and hovered!=null and origin.is_visible_in_tree() and not origin is WeaponSocketSlot:
		_inspect.present(hovered,origin)
		if _inspect.valid(): return
	if _inspect.valid() and _inspect.source.is_visible_in_tree():
		_inspect.present(_inspect.item,_inspect.source)
		return
	for key in ["armor","primary","helmet","legs","bag","rig","secondary","acc1","acc2","acc3","pickaxe"]:
		var slot: EquipmentSlot=_slot_widgets[key]
		if slot.item!=null and slot.is_visible_in_tree():
			_inspect.present(slot.item,slot)
			return
	for grid: LootContentsView in [_bp_view,_rig_view,_sb_view,_kc_view]:
		if grid.inventory!=null and not grid.inventory.items.is_empty():
			_inspect.present(grid.inventory.items[0],grid)
			return
	_inspect.present(null,null)


func _inspect_action(item: ItemInstance, origin: Control, socket: bool) -> void:
	if socket:
		_open_weapon_page(item,origin)
	elif origin is EquipmentSlot:
		_unequip_slot(origin.key)
	elif origin is LootContentsView:
		var slot:=GameState.slot_for_item_def(item.def_id)
		if origin._reserved_at_home(item): return
		origin.select_item(item)
		if slot.is_empty(): _open_item_actions(item,origin)
		else: origin.equip_instance(item,slot)


func open_personal() -> void:
	open_modal(true,FirstDay.stage()!="rescue")


func _grid(parent: Control, name_: String) -> LootContentsView:
	var grid := LootContentsView.new()
	grid.equipment_changed.connect(refresh_ui)
	grid.part_transfer_requested.connect(_open_transfer.bind(grid))
	grid.weapon_page_requested.connect(_open_weapon_page.bind(grid))
	grid.fitting_finished.connect(_on_direct_fit)
	grid.operation_denied.connect(_show_notice)
	grid.drop_available = func(): return item_dropped_to_world.has_connections()
	grid.item_discarded.connect(func(it: ItemInstance): item_dropped_to_world.emit(it))
	parent.add_child(grid)
	grid.accessibility_name = name_
	grid.focus_entered.connect(func(): _last_grid = grid)
	grid.item_confirmed.connect(_open_item_actions.bind(grid))
	return grid


func _build_pack() -> void:
	_pack.custom_minimum_size.x = 216
	var content := InventorySkin.column(_pack,3)
	_contents = content
	var head := InventorySkin.row(content)
	var tools := InventorySkin.ledger_title(head,"bag","随身背包")
	_bp_dims = InventorySkin.label(tools,"",InventorySkin.MUTED)
	var hint := InventorySkin.label(content,CONTROLS,InventorySkin.SILVER)
	_help_text = hint
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 196
	_help = GearUI.disclosure(tools,"?",hint,"背包操作 · F1")
	InventorySkin.ledger_key(_help)
	_help.toggled.connect(func(on: bool):
		_manual.visible = on
		_position_panels.call_deferred())
	GearUI.rule(content)
	_cargo = _group(content)
	var label := InventorySkin.label(_cargo,"背包",InventorySkin.HEADING)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bp_view = _grid(_cargo,"随身背包")
	_light_title(_bp_view,label)
	_pouches = InventorySkin.row(content,4)
	_pouches.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_kit = _group(_pouches)
	var kit_title := InventorySkin.heading(_kit,"rig","装备袋",InventorySkin.HEADING)
	kit_title.get_parent().alignment = BoxContainer.ALIGNMENT_CENTER
	_rig_view = _grid(_kit, "装备袋")
	_light_title(_rig_view,kit_title)
	var vault := _group(_pouches,true)
	var safe := InventorySkin.heading(vault,"safe","安全箱",InventorySkin.HEADING)
	_safe_label = safe
	safe.clip_text = true
	safe.custom_minimum_size.x = 30
	safe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	safe.mouse_filter = Control.MOUSE_FILTER_PASS
	safe.tooltip_text = "阵亡保留 · 图鉴 180 件加一行，露娜同行加一列"
	_sb_view = _grid(vault, "安全箱")
	_light_title(_sb_view,safe)
	var keys_col := _group(_pouches)
	var kc_lbl := InventorySkin.heading(keys_col,"safe","Keys" if Loc.is_english() else "钥匙串",InventorySkin.GOLD)
	kc_lbl.clip_text = true
	kc_lbl.custom_minimum_size.x = 30
	kc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kc_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	kc_lbl.tooltip_text = "阵亡永久保留 · 仅限收纳钥匙、门禁卡与开锁器具\n鸦羽声望 2/3 阶自动扩容至 6/9 格"
	_kc_view = _grid(keys_col, "钥匙串")
	GearUI.rule(content)
	for view: LootContentsView in [_rig_view,_sb_view,_kc_view]:
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for caption: Label in [kc_lbl,safe]:
		caption.get_parent().size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		caption.custom_minimum_size.x = 36 if Loc.is_english() else 30
	_load = InventorySkin.column(content,2)
	var weight := InventorySkin.row(_load)
	InventorySkin.picture(weight,InventorySkin.symbol("scale"),Vector2(12,12),"随身负重")
	_weight_lbl = InventorySkin.label(weight,"")
	_weight_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weight_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weight_bar = ProgressBar.new()
	_weight_bar.custom_minimum_size.y = 3
	_weight_bar.show_percentage = false
	_weight_bar.add_theme_stylebox_override("background",InventorySkin.flat(InventorySkin.INK,InventorySkin.INK,0,0))
	_load.add_child(_weight_bar)
	var foot := InventorySkin.row(content,3)
	_info_lbl = InventorySkin.label(foot,"",InventorySkin.MUTED)
	_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_info_lbl.tooltip_text = _pack_help()
	_worth_box = InventorySkin.money_box(foot, 0)
	_keys = InventorySkin.label(content,"",InventorySkin.SILVER)
	_keys.name = "ActionStrip"
	_keys.add_theme_font_size_override("font_size",10)
	_keys.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keys.add_theme_stylebox_override("normal",InventorySkin.flat(InventorySkin.RECESS_C,Color("#393b47"),3,2))


func _build_stash() -> void:
	_stash_box.custom_minimum_size.x = 216
	var content := InventorySkin.column(_stash_box,4)
	var head := InventorySkin.row(content)
	var tools := InventorySkin.ledger_title(head,"stash","庄园仓库")
	_stash_dims = InventorySkin.label(tools,"",InventorySkin.MUTED)
	GearUI.rule(content)
	var toolbar := InventorySkin.row(content, 3)
	var category := OptionButton.new()
	category.fit_to_longest_item = false
	category.clip_text = true
	category.custom_minimum_size.x = 62
	category.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	category.add_theme_font_override("font", InventorySkin.FONT)
	category.add_theme_font_size_override("font_size", 9)
	GearUI.style_key(category)
	category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for title in ["全部", "装备", "弹药补给", "材料藏品", "配件"]:
		category.add_item(title)
	category.item_selected.connect(_select_stash_category)
	toolbar.add_child(category)
	GearUI.action(toolbar, "整理", _organize_stash)
	GearUI.action(toolbar, "收纳箱", _open_cases)
	_stash_scroll = ScrollContainer.new()
	_stash_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stash_scroll.custom_minimum_size = Vector2(198, 132)
	_stash_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_stash_scroll)
	_stash_view = _grid(_stash_scroll, "庄园仓库")
	_light_title(_stash_view,head.get_child(1))
	_stash_view.case_open_requested.connect(_open_cases)
	var management := InventorySkin.row(content, 3)
	_expand_button = GearUI.action(management, "", _expand_stash)
	_expand_button.clip_text = true
	_expand_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_expand_button.custom_minimum_size.x = 58
	_expand_warning = InventorySkin.label(content,"",InventorySkin.DANGER)
	_expand_warning.hide()
	GearUI.action(management, "补给", func(): close_modal(); restock_requested.emit())
	GearUI.action(management, "配装", func(): close_modal(); loadout_requested.emit())
	for child: Control in management.get_children(): child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var actions := InventorySkin.row(content,4)
	_insure_btn = GearUI.action(actions,"投保",_on_insure_all)
	_insure_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_btn = GearUI.action(actions,"售背包散货",_on_sell_loot)
	_sell_btn.clip_text = true
	_sell_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parcels_btn = GearUI.action(content, "", _collect_parcels)


func _open_cases(item: ItemInstance = null) -> void:
	if not show_stash: return
	_pack.hide()
	_equipment.hide()
	_stash_box.hide()
	_nav.hide()
	_manual.hide()
	_inspect.hide()
	_pointer.dismiss()
	_cases.open_panel(item)


func _return_from_cases() -> void:
	_pack.show()
	_equipment.show()
	refresh_ui()
	_restore_focus.call_deferred(_stash_view)


func _select_stash_category(index: int) -> void:
	TarkovGridView.cancel_drag_restore()
	_stash_view.stash_category = index
	_stash_view.reset_hover()
	var first_row := GameState.stash.rows
	for it in GameState.stash.items:
		if _stash_view.matches_category(it): first_row = mini(first_row, it.gy)
	_stash_scroll.scroll_vertical = first_row * _stash_view.cell_px if first_row < GameState.stash.rows else 0


func _organize_stash() -> void:
	TarkovGridView.cancel_drag_restore()
	if GameState.stash.organize():
		_select_stash_category(_stash_view.stash_category)
		_show_notice("仓库已整理")
	else:
		_show_notice("现有摆法更紧凑，已保留原位")


func _expand_stash() -> void:
	if GameState.upgrade_stash():
		AudioManager.play_sfx("sfx_coin")
		refresh_ui()


func _slot(parent: Control, key: String, title: String) -> void:
	var slot := EquipmentSlot.new()
	slot.configure(key,title)
	slot.custom_minimum_size = Vector2(29,29) if key in ["rig","bag"] or key.begins_with("acc") else Vector2(31,31)
	slot.unequip_requested.connect(_unequip_slot)
	slot.part_transfer_requested.connect(_open_transfer.bind(slot))
	slot.fitting_finished.connect(_on_direct_fit)
	if key in ["primary","secondary"]:
		slot.open_weapon_page = func(weapon: ItemInstance): _open_weapon_page(weapon,slot)
		slot.tooltip_text = "按住 Ctrl 查看插槽"
	if key in ["helmet","armor","legs","primary","secondary","pickaxe"]:
		var caption := InventorySkin.label(parent,title,Color("#dbc89f"))
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		caption.clip_text=true
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.custom_minimum_size.x=32
		slot.custom_minimum_size=Vector2(32,32)
		slot.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	parent.add_child(slot)
	_slot_widgets[key] = slot


func _build_equipment() -> void:
	_equipment.custom_minimum_size.x = 176
	var content := InventorySkin.column(_equipment,3)
	_equipment_overview = content
	_weapon_page = InventorySkin.column(_equipment,5)
	_weapon_page.hide()
	var top := InventorySkin.row(content)
	var tools := InventorySkin.ledger_title(top,"armor","装备")
	InventorySkin.ledger_key(GearUI.close_button(tools,close_modal,"关闭装备 · Tab / I / Esc"))
	GearUI.rule(content)
	var body := InventorySkin.row(content,4)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var armor := InventorySkin.column(body,2)
	armor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slot(armor,"helmet","头盔")
	_slot(armor,"armor","胸甲")
	_slot(armor,"legs","护腿")
	var niche := Control.new()
	niche.draw.connect(Trim.alcove.bind(niche))
	niche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	niche.clip_contents = true
	niche.custom_minimum_size.x = 88
	niche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(niche)
	_doll = CharacterRig.new()
	niche.add_child(_doll)
	_doll.z_index = 1
	_doll.scale = Vector2(1.12, 1.12)
	niche.resized.connect(func(): _doll.position = (niche.size/2).floor() + Vector2(-4, 38))
	var arms := InventorySkin.column(body,2)
	arms.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slot(arms,"primary","主手")
	_slot(arms,"secondary","副手")
	_slot(arms,"pickaxe","矿镐")
	var belts := InventorySkin.row(content,4)
	var gear := InventorySkin.column(belts,2)
	InventorySkin.label(gear,"携具",InventorySkin.SILVER)
	var gear_slots := InventorySkin.row(gear,2)
	_slot(gear_slots,"rig","装备袋")
	_slot(gear_slots,"bag","背包")
	GearUI.spring(belts)
	var charms := InventorySkin.column(belts,2)
	InventorySkin.label(charms,"奇物",InventorySkin.SAFE)
	var charm_slots := InventorySkin.row(charms,2)
	for i in range(1,4): _slot(charm_slots,"acc%d" % i,"奇物 %d" % i)
	GearUI.rule(content)
	var vitals := InventorySkin.row(content,8)
	var life := InventorySkin.column(vitals,2)
	life.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var life_row := InventorySkin.row(life)
	InventorySkin.picture(life_row,CombatMarks.texture(&"heal"),Vector2(12,12),"生命")
	_health = InventorySkin.label(life_row,"")
	_hp_meter = GearUI.meter(life,Color("#db7977"))
	var guard := InventorySkin.column(vitals,2)
	guard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var guard_row := InventorySkin.row(guard)
	InventorySkin.picture(guard_row,InventorySkin.symbol("armor"),Vector2(12,12),"综合防护")
	_armor = InventorySkin.label(guard_row,"")
	_armor_meter = GearUI.meter(guard,Color("#95bbde"))
	var bonuses := InventorySkin.column(GearUI.inset(content,4,4),3)
	_style = InventorySkin.row(bonuses,3)
	_style.alignment = BoxContainer.ALIGNMENT_CENTER
	_bonus = InventorySkin.label(bonuses,"",GearUI.SOFT)
	_bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_partner = InventorySkin.heading(content,"charm","",InventorySkin.MUTED)
	_partner.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _refresh_style(status: PackedStringArray) -> void:
	var profile := GameState.armor_profile()
	var same := "%s.%s.%s.%s" % [profile.cut,profile.talent,profile.crest,profile.count]
	if _style.get_meta("style_key","")!=same:
		_style.set_meta("style_key",same)
		for child in _style.get_children():
			_style.remove_child(child)
			child.queue_free()
		if profile.cut!="":
			ARMOR_MARKS.badge(_style,profile.cut)
			InventorySkin.label(_style,ArmorBagsCatalog.CUT_NAMES[profile.cut])
			ARMOR_MARKS.badge(_style,profile.talent)
			InventorySkin.label(_style,ArmorBagsCatalog.TRAITS[profile.talent],ARMOR_MARKS.color(profile.talent))
		if profile.count>=2:
			if profile.talent!=profile.crest: ARMOR_MARKS.badge(_style,profile.crest)
			InventorySkin.label(_style,"×%d" % profile.count,InventorySkin.GOLD)
	_style.visible = _style.get_child_count()>0
	var speed := roundi(GameState.get_accessory_speed_bonus()*100)
	_bonus.text = "移速 %+d%%   负重 %.1fkg" % [speed,GameState.get_max_carry_kg()]
	if profile.cut!="": status.append(ArmorBagsCatalog.CUT_NOTES[profile.cut])
	if profile.count>=2: status.append("%s ×%d · %s" % [ArmorBagsCatalog.TRAITS[profile.crest],profile.count,ArmorBagsCatalog.RESONANCE])
	if _personal: status.append(_bonus.text)
	_style.tooltip_text = "\n".join(status)
	_style.mouse_filter = Control.MOUSE_FILTER_PASS
	_style.accessibility_name = _style.tooltip_text


func open_gift() -> void:
	open_modal(true)
	var primary: ItemInstance = GameState.equip_slots.get("primary")
	if primary == null or primary.def_id != "wpn_mlock_t1_rust" or FirstDay.stage() != "rescue": return
	if GearCraft.sockets_for(ItemDB.get_item(primary.def_id)).is_empty(): return
	for part in GameState.backpack.items:
		if part.def_id != "mod_brass_shroud": continue
		_gift = true
		_sync_view()
		_pointer.guided_fitting = true
		_bp_view.quick_transfer_override = _gift_transfer
		_bp_view.select_item(part)
		_shade.color.a = .67
		_stash_box.hide()
		_open_weapon_page(primary,_slot_widgets.primary)
		_bp_view.focus_neighbor_right = _bp_view.get_path_to(_socket_widgets[0])
		_bp_view.grab_focus()
		_position_panels()
		return


func _gift_transfer(_item: ItemInstance) -> void:
	_show_notice("返回装备页查看仓库")


func _end_gift() -> void:
	if not _gift: return
	_gift = false
	_pointer.guided_fitting = false
	_bp_view.quick_transfer_override = Callable()
	_bp_view.focus_neighbor_right = _bp_view.get_path_to(_stash_view)
	_sync_view()
	_shade.color.a = .94
	_notice_left = 0
	_restore_hint()


func _open_weapon_page(weapon: ItemInstance, anchor: Control) -> void:
	var sockets := GearCraft.sockets_for(ItemDB.get_item(weapon.def_id))
	if sockets.is_empty(): return
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	_page_weapon = weapon
	_page_anchor = anchor
	_equipment_overview.hide()
	_socket_widgets.clear()
	for child in _weapon_page.get_children():
		_weapon_page.remove_child(child)
		child.queue_free()
	var header := InventorySkin.row(_weapon_page,4)
	GearUI.action(header,"‹ 装备",_close_weapon_page)
	var title := InventorySkin.label(header,ItemDB.get_item(weapon.def_id).name,ItemDB.get_rarity_info(weapon.display_grade()).color)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	InventorySkin.menu_caption(title)
	title.tooltip_text = title.text
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	GearUI.close_button(header,_close_weapon_page,"关闭 · Esc")
	var display := Control.new()
	display.custom_minimum_size = Vector2(138,73)
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	display.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	display.draw.connect(func():
		var color: Color=ItemDB.get_rarity_info(weapon.display_grade()).color
		preload("res://scripts/ui/item_showcase.gd").present(display,InventorySkin.item_preview(weapon.def_id),color))
	_weapon_page.add_child(display)
	var status := InventorySkin.row(_weapon_page)
	_attachment_count = InventorySkin.label(status,"",GearUI.SOFT)
	GearUI.spring(status)
	_weapon_mag = InventorySkin.label(status,"",InventorySkin.GOLD)
	for key: String in sockets:
		var plate := GearUI.inset(_weapon_page,3,3)
		var row := InventorySkin.row(plate,6)
		var socket := WeaponSocketSlot.new()
		socket.plate = plate
		socket.bind_socket(weapon,key,show_stash)
		socket.fitting_finished.connect(_on_direct_fit)
		row.add_child(socket)
		var details := InventorySkin.column(row,1)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var identity := InventorySkin.row(details,4)
		InventorySkin.label(identity,GearCraft.SLOT_NAMES[key],GearUI.SOFT).custom_minimum_size.x = 24
		var name_label := InventorySkin.label(identity,"",GearUI.QUIET)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var effect := InventorySkin.label(details,"",GearUI.MINT)
		effect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		effect.mouse_filter = Control.MOUSE_FILTER_PASS
		socket.set_meta("effect",effect)
		socket.set_meta("caption_label",name_label)
		_socket_widgets.append(socket)
	_weapon_notice = InventorySkin.label(_weapon_page,"",InventorySkin.SILVER)
	_weapon_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_weapon_notice.custom_minimum_size.x = 150
	_weapon_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh_weapon_page()
	_weapon_page.show()
	_link_columns()
	_refresh_guide()
	_position_panels.call_deferred()
	if UiFeedback.navigating: _socket_widgets[0].grab_focus()


func _refresh_weapon_page() -> void:
	if _page_weapon == null: return
	var capacity := _page_weapon.magazine_capacity()
	_attachment_count.text = "插槽 %d/%d" % [_page_weapon.sockets.size(),_socket_widgets.size()]
	_weapon_notice.text = "拖入安装 · 拖回背包卸下"
	_weapon_notice.add_theme_color_override("font_color",GearUI.SOFT)
	var teaching := _gift and GameState.backpack.count_def("mod_brass_shroud") > 0
	if teaching:
		_gift_confirm = UiFeedback.navigating or UiFeedback.active_pad >= 0
		_weapon_notice.text = "确认装配" if _gift_confirm else "拖入亮槽"
		_weapon_notice.add_theme_color_override("font_color",InventorySkin.GOLD)
	_weapon_mag.visible = capacity > 0
	if capacity > 0:
		var mag := GameState.loaded_magazine(_page_weapon)
		_weapon_mag.text = "弹仓容量 %d" % capacity if mag.is_empty() else "装弹 %d / %d" % [mag.count,capacity]
	for socket in _socket_widgets:
		socket.refresh()
		var effect: Label = socket.get_meta("effect")
		effect.visible = socket.item != null
		effect.text = ItemDB.get_item(socket.item.def_id).desc if socket.item != null else ""
		effect.tooltip_text = effect.text
		if _gift:
			socket.guided = teaching and socket.item == null
			var fitted := socket.item != null
			var fill := Color("#183032") if fitted else Color("#44302a")
			socket.plate.add_theme_stylebox_override("panel",InventorySkin.Chrome.panel(3,3,true,fill))
			if fitted:
				_weapon_notice.text = "已装配 · 拖回可取下"
				_weapon_notice.add_theme_color_override("font_color",InventorySkin.SAFE)
		var name_label: Label = socket.get_meta("caption_label")
		name_label.text = "空槽" if socket.item == null else ItemDB.get_item(socket.item.def_id).name
		name_label.tooltip_text = name_label.text
		name_label.add_theme_color_override("font_color",InventorySkin.MUTED if socket.item == null else ItemDB.get_item_color(socket.item.def_id))


func _close_weapon_page() -> void:
	_end_gift()
	_ctrl_page = false
	_page_weapon = null
	_weapon_page.hide()
	_refresh_guide()
	_equipment_overview.show()
	_link_columns()
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	_position_panels.call_deferred()
	if is_instance_valid(_page_anchor) and _page_anchor.is_visible_in_tree(): _page_anchor.grab_focus()
	_page_anchor = null


func _position_panels() -> void:
	if not visible or _cases.visible: return
	# The same rail is used for both equipment views. Keep the gap free for comparison.
	var screen := get_viewport().get_visible_rect().size
	var left := _pack.get_combined_minimum_size()
	var center := _stash_box.get_combined_minimum_size()
	var right := _equipment.get_combined_minimum_size()
	var height := maxf(318,maxf(left.y,right.y))
	if _personal:
		var width:=maxf(202,right.x)
		var pack_width:=maxf(216,left.x)
		var top:=maxf(2,minf(32,screen.y-height-5))
		height=screen.y-top-5
		_nav.visible=top>=27
		_equipment.position=Vector2(screen.x-width-6,top)
		_equipment.size=Vector2(width,height)
		_pack.position=Vector2(6,top)
		_pack.size=Vector2(pack_width,height)
		_inspect.position=Vector2(_pack.position.x+pack_width+6,top)
		_inspect.size=Vector2(_equipment.position.x-_inspect.position.x-6,height)
		_manual.position = _inspect.position + Vector2(-24,36)
		_manual.size = Vector2(_inspect.size.x+20,0)
		return
	if _gift: right.x = maxf(right.x,184)
	if _stash_box.visible: height = maxf(height,center.y)
	var y := floorf((screen.y-height)*0.5)
	if show_stash and not _gift:
		_nav.visible=height<=screen.y-30
		if _nav.visible:
			y=minf(32,screen.y-height-2)
			height=screen.y-y-2
	var spacing := minf(8,floorf((screen.x-left.x-right.x-center.x)/4))
	var edge := maxf(2,spacing) if show_stash else 8.0
	if _gift: edge = maxf(4,floorf((screen.x-left.x-right.x-28)*.5))
	_pack.size = Vector2(left.x,height)
	_equipment.size = Vector2(right.x,height)
	_stash_box.size = Vector2(center.x,height)
	_pack.position = Vector2(edge,y)
	_equipment.position = Vector2(screen.x-edge-right.x,y)
	_stash_box.position = Vector2(floorf((screen.x+left.x-right.x-center.x)/2),y)
	_manual.size = Vector2(236,0)
	_manual.position = Vector2(minf(screen.x-240,_pack.position.x+_pack.size.x+3),y+24)


func _open_transfer(item: ItemInstance, origin: Control) -> void:
	_transfer_origin = origin
	_pointer.dismiss()
	_transfer.open_for(item, show_stash)


func _open_item_actions(item: ItemInstance, view: LootContentsView) -> void:
	if not item.searched: return
	if _gift and view == _bp_view and item.def_id == "mod_brass_shroud" and _socket_widgets[0].guided:
		view._handle_left_click(item.gx,item.gy)
		_socket_widgets[0].drop_held_item()
		if not TarkovGridView.drag_state.is_empty(): TarkovGridView.cancel_drag_restore()
		return
	var inspect := _open_weapon_page.bind(item,view) if ItemDB.get_item(item.def_id).cat=="weapon" else Callable()
	if _weapon_page.visible and GearCraft.PARTS.has(item.def_id):
		for socket in _socket_widgets:
			if not socket.accepts(item): continue
			view._handle_left_click(item.gx,item.gy)
			socket.drop_held_item()
			if not TarkovGridView.drag_state.is_empty(): TarkovGridView.cancel_drag_restore()
			return
	var origin := view.inventory
	if origin == GameState.stash and StashCases.TYPES.has(item.def_id):
		_open_cases(item)
		return
	var slot := GameState.slot_for_item_def(item.def_id)
	var drink := not show_stash and str(ItemDB.get_item(item.def_id).get("cat", "")) == "consumable"
	var label := "穿戴" if not slot.is_empty() else ("使用" if drink else "快速转移")
	var primary := func():
		if origin.get_by_uid(item.uid) != item: return
		if not slot.is_empty(): view.equip_instance(item, slot)
		elif drink: view._handle_right_click(item.gx, item.gy)
		else: view._quick_transfer_at(item.gx, item.gy)
	InventorySkin.weapon_menu(view, item, origin, label, primary,
		_open_transfer.bind(item, view), show_stash, true, view.selection_rect().end, inspect, view._quick_transfer_at.bind(item.gx,item.gy) if not slot.is_empty() else Callable())


func _restore_focus(preferred: Control = null) -> void:
	if not visible or _cases.visible or _transfer.visible: return
	if is_instance_valid(preferred) and preferred.is_visible_in_tree():
		preferred.grab_focus()
		return
	for view: LootContentsView in [_bp_view, _rig_view, _sb_view, _kc_view, _stash_view]:
		if view.is_visible_in_tree() and view.selected_item() != null:
			view.grab_focus()
			return
	_slot_widgets.primary.grab_focus()


func open_modal(include_stash: bool, personal := false) -> void:
	_pending_item = null
	_dwell = 0.0
	_personal = personal and include_stash
	_pointer.dismiss()
	_active_rail = _pack
	_ctrl_down = false
	_transfer.dismiss()
	_help.button_pressed = false
	show_stash = include_stash
	_help_text.text = _pack_help()
	if _page_weapon != null: _close_weapon_page()
	for slot: EquipmentSlot in _slot_widgets.values(): slot.stash_access = show_stash
	for view: TarkovGridView in [_bp_view,_rig_view,_sb_view,_kc_view,_stash_view]:
		view.stash_access = show_stash
	_shade.color = Color(0.043,0.052,0.072,0.94 if show_stash else 0.33)
	_notice_left = 0
	_restore_hint()
	visible = true
	refresh_ui()
	_stash_view.focus_neighbor_left = _stash_view.get_path_to(_bp_view)
	if FirstDay.stage() == "rescue" and show_stash: _slot_widgets.primary.grab_focus()
	elif is_instance_valid(_last_grid) and _last_grid.selected_item() != null: _restore_focus(_last_grid)
	else: _restore_focus()
	for inv: GridInventory in [GameState.backpack,GameState.rig_inv,GameState.safe_box,GameState.keychain,GameState.stash]:
		if not inv.changed.is_connected(_refresh_totals):
			inv.changed.connect(_refresh_totals)
			_watched.append(inv)


func close_modal() -> void:
	if has_node("CoverDialog"):
		$CoverDialog.close_dialog()
		return
	if has_node("SaleConfirmation"):
		$SaleConfirmation._finish(false)
		return
	_transfer.dismiss()
	if _cases.visible: _cases.close_panel()
	if _gift: _close_weapon_page()
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	for inv in _watched: inv.changed.disconnect(_refresh_totals)
	_watched.clear()
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _bp_view == null: return
	var primary: ItemInstance = GameState.equip_slots.get("primary")
	_doll.set_held_item(primary.def_id if primary != null else "")
	_doll.update_equipment_preview(0)
	for slot: EquipmentSlot in _slot_widgets.values(): slot.refresh()
	if _page_weapon != null:
		if GameState.owned_gear(show_stash).has(_page_weapon): _refresh_weapon_page()
		else: _close_weapon_page()
	var pack_height := 133
	if _personal:
		var belt_height := GameState.rig_inv.rows * (15 if GameState.rig_inv.rows>3 or GameState.rig_inv.cols>=6 else 17)
		var vault_height := maxi(GameState.safe_box.rows*17,GameState.keychain.rows*(15 if GameState.keychain.cols>=3 else 17))
		pack_height = mini(132,182-belt_height-vault_height)
	var pack_cell := mini(32 if _personal else 27,mini(floori(198.0/GameState.backpack.cols),floori(float(pack_height)/GameState.backpack.rows)))
	_bp_view.bind_inventory(GameState.backpack,GameState.stash if show_stash else GameState.safe_box,pack_cell)
	_bp_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rig_view.bind_inventory(GameState.rig_inv,GameState.backpack,15 if GameState.rig_inv.rows>3 or GameState.rig_inv.cols>=6 else 17)
	_sb_view.bind_inventory(GameState.safe_box,GameState.backpack,17)
	_kc_view.bind_inventory(GameState.keychain,GameState.backpack,15 if GameState.keychain.cols>=3 else 17)
	_stash_view.bind_inventory(GameState.stash,GameState.backpack,18)
	_stash_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sync_view()
	_parcels_btn.visible = not GameState.home_parcels.is_empty()
	_parcels_btn.text = "领取待领包裹（%d 组）" % GameState.home_parcels.size()
	var level := GameState.stash_level
	_expand_button.visible = level < GameState.STASH_UPGRADE_COSTS.size()
	_expand_warning.hide()
	if _expand_button.visible:
		var price: int = GameState.STASH_UPGRADE_COSTS[level]
		_expand_warning.text = EstateBusiness.development_warning(price)
		_expand_warning.visible = not _expand_warning.text.is_empty()
		_expand_button.text = "扩建 %s" % GameState.format_money(price)
		_expand_button.tooltip_text = "仓库扩至 10×%d" % (GameState.stash.rows + 6)+EstateBusiness.spending_note(price)
		_expand_button.disabled = GameState.gold < price
	_stash_dims.text = "%d×%d" % [GameState.stash.cols,GameState.stash.rows]
	var prot := GameState.get_armor_protection()
	_health.text = "%d/%d" % [GameState.hp,GameState.get_max_hp()]
	_health.accessibility_name = "生命 " + _health.text
	_hp_meter.value = 100.0 * GameState.hp / maxf(1,GameState.get_max_hp())
	_armor_meter.value = 100.0 * prot.rating / 6.0
	_armor.text = "%.2f" % prot.rating
	var status := PackedStringArray(["综合防护  %.2f" % prot.rating])
	for key in GameState.ARMOR_SHARE:
		var zone: Dictionary = prot.coverage[key]
		var health := "%d%%" % ceili(100*zone.cur/zone.cap) if zone.cur>0 else ("破损" if zone.cap>0 else "空")
		status.append("%s %d%%　%s" % [GameState.ARMOR_LABELS[key],GameState.ARMOR_SHARE[key]*100,health])
	status.append("重砸偏头部，地刺偏腿部。")
	if not GameState.armor_cut().is_empty(): status.append(ItemDB.get_item(GameState.equipped_armor).cut_note)
	_refresh_style(status)
	_style.get_parent().get_parent().visible = not _personal or _style.visible
	_armor.tooltip_text = "\n".join(status)
	_armor.mouse_filter = Control.MOUSE_FILTER_PASS
	_armor.accessibility_name = "护甲 " + _armor.text
	var partner := str(ItemDB.get_girl(GameState.active_partner_id).get("name",""))
	if not GameState.secondary_partner_id.is_empty() and GameState.can_use_dual_pact():
		partner += "、" + str(ItemDB.get_girl(GameState.secondary_partner_id).get("name",""))
	_partner.text = partner
	_partner.get_parent().visible = not partner.is_empty()
	_partner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_partner.tooltip_text = "契约同伴 · %s" % partner
	_partner.accessibility_name = _partner.tooltip_text
	_partner.mouse_filter = Control.MOUSE_FILTER_PASS
	_insure_btn.text="阵亡保全"
	_insure_btn.tooltip_text="配件单保 · 弹药与补给不赔"
	_refresh_totals()
	_position_panels()
	_position_panels.call_deferred()


func _refresh_guide() -> void:
	var intro: bool = FirstDay.stage()=="rescue"
	_stash_box.modulate = Color("#b0a8ab") if intro and show_stash else Color.WHITE
	_bp_view.guide_cells = Rect2i()
	_rig_view.guide_cells = Rect2i()
	if _gift and _page_weapon != null and _page_weapon.sockets.is_empty():
		for item in GameState.backpack.items:
			if item.def_id == "mod_brass_shroud":
				_bp_view.guide_cells = Rect2i(Vector2i(item.gx,item.gy),item.get_size())
				break
	if _gift and not _socket_widgets.is_empty():
		var target := _socket_widgets[0]
		var can_fit := _bp_view.guide_cells.has_area() and target.item == null
		if target.guided != can_fit:
			target.guided = can_fit
			_refresh_weapon_page()
			target.queue_redraw()
	if not intro or _gift: _sb_view.highlight_core(null)
	_safe_label.custom_minimum_size.x = 53 if intro else 30
	_safe_label.add_theme_color_override("font_color",InventorySkin.SAFE if intro and FirstDay.secured() else InventorySkin.HEADING)
	_safe_label.text = "随身安全箱" if intro else ("Safe" if Loc.is_english() else "安全箱")
	if _gift:
		if _notice_left <= 0:
			_info_lbl.text = "随身估值"
			_info_lbl.add_theme_color_override("font_color",InventorySkin.MUTED)
		return
	if intro and _notice_left <= 0:
		var core := GameState.backpack.get_by_uid(FirstDay.core_uid())
		var source := _bp_view
		if core == null:
			core = GameState.rig_inv.get_by_uid(FirstDay.core_uid())
			source = _rig_view
		if core != null:
			source.guide_cells = Rect2i(Vector2i(core.gx,core.gy),core.get_size())
		var blocked := _sb_view.highlight_core(core)
		if core != null:
			_info_lbl.text = "请腾出相邻两格" if blocked else "晶核拖入安全箱"
		elif FirstDay.secured(): _info_lbl.text = "晶核已保全"
		elif show_stash:
			_info_lbl.text = ("确认查看插槽" if UiFeedback.active_pad>=0 else "按住 Ctrl 查看插槽") if _page_weapon == null else "安全箱 · 阵亡保留"
			_sb_view.guide_cells = Rect2i(0,0,2,2)
		else: _info_lbl.text = ""
		_info_lbl.add_theme_color_override("font_color", InventorySkin.GOLD)


func _refresh_totals() -> void:
	if not visible: return
	_refresh_guide()
	if show_stash:
		_balance.text=GameState.format_money(GameState.gold)
		_sale_quote = EstateBuyback.quote("smith", EstateBuyback.BACKPACK)
		_sell_btn.disabled = _sale_quote.count == 0
		_sell_btn.text = "售背包散货" if _sell_btn.disabled else "散货　%s" % GameState.format_money(_sale_quote.gold)
		_sell_btn.tooltip_text = "出售背包散货 %d 件 · %s\n%s" % [_sale_quote.count, GameState.format_money(_sale_quote.gold), EstateBuyback.BULK_HINT]
		_sell_btn.accessibility_name = _sell_btn.tooltip_text
	_bp_dims.text = "余 %d 格" % GameState.backpack.free_cells()
	_bp_dims.tooltip_text = "背包 %d×%d" % [GameState.backpack.cols, GameState.backpack.rows]
	_bp_dims.mouse_filter = Control.MOUSE_FILTER_PASS
	var wt := GameState.get_total_weight_kg()
	var cap := GameState.get_max_carry_kg()
	var tier := GameState.get_encumbrance_tier()
	var col := InventorySkin.DANGER if tier==2 else (InventorySkin.GOLD if tier==1 else InventorySkin.SAFE)
	_weight_lbl.text = "%.1f / %.0f kg" % [wt,cap]
	_weight_lbl.add_theme_color_override("font_color",col)
	if tier == 0 and _personal: col = InventorySkin.GILT
	_weight_bar.value = 100*wt/maxf(1,cap)
	_weight_bar.add_theme_stylebox_override("fill",InventorySkin.flat(col,col,0,0))
	var total_val: int = GameState.backpack.total_sell_value()+GameState.rig_inv.total_sell_value()+GameState.safe_box.total_sell_value()+GameState.keychain.total_sell_value()
	InventorySkin.set_money_box(_worth_box, total_val)


func _restore_hint() -> void:
	_info_lbl.text = "随身估值"
	_info_lbl.tooltip_text = _pack_help()
	_info_lbl.add_theme_color_override("font_color",InventorySkin.MUTED)
	_refresh_guide()


func _show_notice(message: String) -> void:
	_notice_left = 2.5
	_info_lbl.text = message
	_info_lbl.tooltip_text = message
	_info_lbl.add_theme_color_override("font_color",InventorySkin.GOLD)


func _on_direct_fit(message: String, ok: bool) -> void:
	if ok:
		refresh_ui()
		if _gift and _bp_view.guide_cells.has_area():
			var cell := _bp_view.guide_cells.position
			_bp_view.select_item(GameState.backpack.get_at(cell.x,cell.y))
	if _page_weapon == null:
		_show_notice(message)
		if ok: _info_lbl.add_theme_color_override("font_color",InventorySkin.SAFE)
	else:
		_restore_hint()
		_notice_left = 2.5
		if not (ok and _gift):
			_weapon_notice.text = message
		_weapon_notice.add_theme_color_override("font_color",InventorySkin.SAFE if ok else InventorySkin.GOLD)


func _check_ctrl_page() -> void:
	if not _ctrl_down:
		if _ctrl_page and TarkovGridView.drag_state.is_empty(): _close_weapon_page()
		return
	if _page_weapon or _cases.visible or _transfer.visible or has_node("SaleConfirmation") or has_node("CoverDialog") or not TarkovGridView.drag_state.is_empty(): return
	var target := get_viewport().gui_get_hovered_control()
	var weapon: ItemInstance
	if target is EquipmentSlot:
		weapon = target.item
	elif target is TarkovGridView:
		weapon = target.pointed_item()
	if weapon == null or not weapon.searched or ItemDB.get_item(weapon.def_id).get("cat","")!="weapon":
		target = _slot_widgets.primary
		weapon = target.item
	if weapon == null or not weapon.searched or not GameState.owned_gear(show_stash).has(weapon): return
	if GearCraft.sockets_for(ItemDB.get_item(weapon.def_id)).is_empty(): return
	_open_weapon_page(weapon,target)
	_ctrl_page = true


func _pack_help() -> String:
	if UiFeedback.active_pad >= 0: return LootContentsView.PAD_HELP
	return HOME_CONTROLS if show_stash else CONTROLS


func _update_strip() -> void:
	var pad := UiFeedback.active_pad>=0
	var focus := get_viewport().gui_get_focus_owner()
	var target := focus if pad or UiFeedback.navigating else get_viewport().gui_get_hovered_control()
	var rail: Control
	for panel: Control in [_pack,_stash_box,_equipment,_inspect]:
		if target and (panel==target or panel.is_ancestor_of(target)): rail=panel
	if rail!=null and rail!=_active_rail:
		if _active_rail: _active_rail.queue_redraw()
		_active_rail=rail
		rail.queue_redraw()
	_keys.visible = not _gift
	if _gift: return
	var item: ItemInstance
	if target is LootContentsView: item=target.selected_item() if pad or UiFeedback.navigating else target.pointed_item()
	elif target is EquipmentSlot: item=target.item
	var line := LootContentsView.drag_legend()
	if line.is_empty():
		if _manual.visible: line = ("B" if pad else "Esc")+"  "+Loc.t("关闭")
		elif pad:
			line = ("R3  "+Loc.t("拿起") if item and target is LootContentsView else "LB/RB  "+Loc.t("换栏"))+"     L3  "+Loc.t("检视")
		elif item and item.searched:
			var def := ItemDB.get_item(item.def_id)
			if def.get("cat")=="weapon" and not GearCraft.sockets_for(def).is_empty():
				line = "Ctrl  "+Loc.t("查看插槽")
			elif item.count>1 and target is LootContentsView:
				line = "Alt+RMB  "+Loc.t("拆分")
			elif target is LootContentsView:
				line = "R  "+Loc.t("旋转")
			if not line.is_empty(): line+="     "
			line+="F2  "+Loc.t("检视")
		else: line="F1  "+Loc.t("操作")+"     Esc  "+Loc.t("关闭")
	if _keys.text!=line: _keys.text=line


func _process(delta: float) -> void:
	if not visible: return
	_update_strip()
	if _help.button_pressed and _help_text.text != _pack_help(): _help_text.text = _pack_help()
	if _gift and _notice_left <= 0 and not _socket_widgets.is_empty() and _socket_widgets[0].guided:
		_bp_view.queue_redraw()
		_socket_widgets[0].queue_redraw()
		var confirm := UiFeedback.navigating or UiFeedback.active_pad >= 0
		if confirm != _gift_confirm:
			_gift_confirm = confirm
			_weapon_notice.text = "确认装配" if confirm else "拖入亮槽"
	if _ctrl_down and not Input.is_key_pressed(KEY_CTRL): _ctrl_down = false
	if _ctrl_down or _ctrl_page: _check_ctrl_page()
	_doll.update_equipment_preview(delta)
	if _personal and not _transfer.visible and not _cases.visible and not _manual.visible: _select_plate(delta)
	if _notice_left>0:
		_notice_left -= delta
		if _notice_left<=0:
			_restore_hint()
			if _page_weapon != null: _refresh_weapon_page()


func _unequip_slot(key: String) -> void:
	var it: ItemInstance = GameState.equip_slots.get(key)
	if it == null: return
	var destinations: Array[GridInventory] = [GameState.backpack]
	if show_stash: destinations.append(GameState.stash)
	var original_cell := Vector2i(it.gx,it.gy)
	var original_rotation := it.rotated
	var msg := "空间不足，请先整理携具"
	for destination in destinations:
		if not destination.try_place_instance_auto(it): continue
		if GameState.carrier_contents_fit(key):
			var result := GameState.change_equipped(key,null,show_stash)
			if result.ok:
				UiFeedback.result(_slot_widgets[key], true, "sfx_fit")
				refresh_ui()
				return
			msg = result.msg
		destination.remove_by_uid(it.uid)
	it.gx = original_cell.x
	it.gy = original_cell.y
	it.rotated = original_rotation
	UiFeedback.result(_slot_widgets[key], false, "")
	_show_notice(msg)


func _on_insure_all() -> void:
	if not show_stash: return
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	preload("res://scripts/ui/cover_dialog.gd").open(self,refresh_ui)


func _collect_parcels() -> void:
	var count := GameState.collect_home_parcels()
	_show_notice("已入库 %d 件" % count if count > 0 else "请先腾出仓库空间")
	refresh_ui()


func _on_sell_loot() -> void:
	TarkovGridView.cancel_drag_restore()
	SALE.ask(self, _sale_quote, _settle_sale)


func _settle_sale(shown: Dictionary) -> void:
	var result := EstateBuyback.settle(shown)
	_show_notice(result.msg)
	if result.count > 0: AudioManager.play_sfx("sfx_coin",-4.0,0.12)
	refresh_ui()


func _input(event: InputEvent) -> void:
	if has_node("CoverDialog"): return
	if visible and event is InputEventKey and event.keycode==KEY_CTRL and not event.echo:
		_ctrl_down = event.pressed
		_check_ctrl_page()
		return
	if not visible or _transfer.visible or has_node("SaleConfirmation"): return
	if _personal and not _cases.visible and not _manual.visible and event.is_pressed() and not event.is_echo() and TarkovGridView.drag_state.is_empty():
		if (event is InputEventKey and event.keycode==KEY_F2) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_STICK):
			_inspect.flip()
			get_viewport().set_input_as_handled()
			return
	if not _gift and LootContentsView.pad_input(_cases if _cases.visible else self,event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if not TarkovGridView.drag_state.is_empty(): TarkovGridView.cancel_drag_restore()
		elif _cases.visible: _cases.close_panel()
		elif _manual.visible: _help.button_pressed = false
		elif _personal and _inspect._flip: _inspect.flip()
		elif _page_weapon != null:
			_ctrl_down = false
			_close_weapon_page()
		else: close_modal()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if _cases.visible:
		if event.keycode in [KEY_TAB,KEY_I]: _cases.close_panel()
		elif event.keycode == KEY_R: TarkovGridView.rotate_active_drag()
		else: return
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_F1: _help.button_pressed = not _help.button_pressed
		KEY_TAB,KEY_I: close_modal()
		KEY_R:
			if not TarkovGridView.rotate_active_drag():
				for view: TarkovGridView in [_bp_view,_rig_view,_sb_view,_kc_view,_stash_view]:
					if view.is_visible_in_tree() and view.rotate_hovered_item_in_place(): break
		KEY_X, KEY_DELETE:
			if show_stash or not item_dropped_to_world.has_connections():
				TarkovGridView.cancel_drag_restore()
				_show_notice("仓库内物品不可直接丢弃")
				get_viewport().set_input_as_handled()
				return
			var discarded := false
			for view: TarkovGridView in [_bp_view, _rig_view, _sb_view, _kc_view]:
				if view.is_visible_in_tree() and view.discard_hovered_item():
					discarded = true
					break
			if not discarded and _stash_view != null and _stash_view.is_visible_in_tree():
				_stash_view.discard_hovered_item()
		_: return
	get_viewport().set_input_as_handled()


func _light_title(grid: Control, caption: Control) -> void:
	caption.modulate=Color("#c6c8d8")
	grid.focus_entered.connect(func():
		caption.modulate=Color.WHITE
		if not AudioManager.reduce_flash:
			caption.create_tween().tween_property(caption,"modulate",Color(1.23,1.13,1),.14))
	grid.focus_exited.connect(func(): caption.modulate=Color("#c6c8d8"))
