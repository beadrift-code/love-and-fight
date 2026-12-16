class_name LootContainerModal
extends CanvasLayer

const GearUI := preload("res://scripts/ui/gear_ui.gd")
## The pack and secure box stay on the left. The opened container and its appraisal are on the right.

signal closed
signal item_dropped_to_world(inst: ItemInstance)

var container_inv: GridInventory
var container_title := ""
var _panel: PanelContainer
var _title_lbl: Label
var _weight_lbl: Label
var _pack_heading: Label
var _safe_heading: Label
var _guide_bar: PanelContainer
var _guide_lbl: Label
var _guide_pulse := 0.0
var _guide_highlight_safe := false
var _packing_tip := false
var _status_lbl: Label
var _finds: Control
var _identified := 0
var _load_meter: ProgressBar
var _notice: Label
var _bp_view: TarkovGridView
var _sb_view: TarkovGridView
var _box_view: LootContentsView
var _take_all: Button
var _hands: HBoxContainer
var _weapons: Array[EquipmentSlot] = []
var _help: Button
var _help_text: Label
var _mouse_help: String
var _badge: TextureRect
var _pointer: InventoryPointer
var _transfer: WeaponTransferPanel
var _chest_icon := AtlasTexture.new()
var _search_total := 0
var _searching_inst: ItemInstance
var _search_elapsed := 0.0
var _search_dur := 0.6
var _search_beat_stage := 0
var danger := false
var _origin: Label
var treasure_card: TreasureRevealCard
var _notice_left := 0.0


func _ready() -> void:
	layer = 31
	visible = false
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if treasure_card == null: treasure_card = TreasureRevealCard.attach(self)
	_panel = GearUI.panel()
	preload("res://scripts/ui/style_c.gd").field_panel(_panel,7,6)
	root.add_child(_panel)
	_panel.position = Vector2(8,46)
	_panel.custom_minimum_size.x = 206
	var content := InventorySkin.column(_panel,4)
	var header := InventorySkin.row(content,4)
	_badge = TextureRect.new()
	_chest_icon.atlas = preload("res://assets/sprites/furniture/mine_containers.png")
	_badge.texture = _chest_icon
	_badge.custom_minimum_size = Vector2(22,18)
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_badge)
	_title_lbl = InventorySkin.label(header,"",InventorySkin.GOLD)
	InventorySkin.menu_caption(_title_lbl)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	var hint := InventorySkin.label(content,"E 鉴定或收取　Esc 关闭\nR 旋转　X/Del 丢弃　Shift 快移\n左键取放　双击/右键穿戴　Alt＋右键拆分",InventorySkin.SILVER)
	_help_text = hint
	_mouse_help = hint.text
	_help = GearUI.disclosure(header,"?",hint,"搜箱操作 · F1")
	_help.toggled.connect(func(_on: bool): _fit_panel.call_deferred())
	GearUI.close_button(header,close_modal,"关闭搜箱 · Esc")
	GearUI.rule(content)
	# 首次搜箱内嵌轻引导条（学会放背包与大金入安全箱后永久自动隐藏）
	_guide_bar = PanelContainer.new()
	_guide_bar.add_theme_stylebox_override("panel",InventorySkin.Chrome.panel(6,3,true,Color("#221d2c")))
	_guide_bar.visible = false
	content.add_child(_guide_bar)
	_guide_lbl = InventorySkin.label(_guide_bar, "", InventorySkin.GOLD)
	_guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var columns := InventorySkin.row(content,9)
	var pack := InventorySkin.column(columns,3)
	_pack_heading = InventorySkin.heading(pack,"bag","背包",InventorySkin.SILVER)
	_bp_view = _grid(pack)
	_safe_heading = InventorySkin.heading(pack,"safe","安全箱",InventorySkin.SAFE)
	_safe_heading.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_heading.tooltip_text = "阵亡时保留箱内物品"
	_sb_view = _grid(pack)
	var box := InventorySkin.column(columns,3)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl = InventorySkin.heading(box,"search","",InventorySkin.GOLD)
	_origin = InventorySkin.label(_status_lbl.get_parent(),"已查",InventorySkin.SILVER)
	_status_lbl.get_parent().move_child(_origin,1)
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_status_lbl.accessibility_name = "箱内鉴定进度"
	_finds = Control.new()
	_finds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_finds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_lbl.get_parent().add_child(_finds)
	_finds.draw.connect(_draw_finds)
	_box_view = LootContentsView.new()
	_box_view.loot_fitting_source = true
	_box_view.item_confirmed.connect(_collect_item)
	_box_view.quick_transfer_override = _collect_item
	_grid(box, _box_view)
	GearUI.rule(content)
	_hands = InventorySkin.row(content,4)
	InventorySkin.heading(_hands,"primary","武器").tooltip_text = "可将已鉴定的配件拖到武器上"
	for key: String in ["primary","secondary"]:
		var weapon := EquipmentSlot.new()
		weapon.fittings_only = true
		weapon.configure(key,"主手" if key == "primary" else "副手")
		weapon.custom_minimum_size = Vector2(36,24)
		weapon.tooltip_text = "将已鉴定的配件拖到武器上"
		weapon.fitting_finished.connect(_on_direct_fit)
		_hands.add_child(weapon)
		_weapons.append(weapon)
	_notice = InventorySkin.label(content,"",InventorySkin.SAFE)
	_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_notice.mouse_filter = Control.MOUSE_FILTER_PASS
	var bottom := InventorySkin.row(content,5)
	var load_row := InventorySkin.row(bottom,2)
	load_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var load_mark := TextureRect.new()
	load_mark.texture = InventorySkin.symbol("scale")
	load_mark.modulate = InventorySkin.SILVER
	load_mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	load_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_row.add_child(load_mark)
	_weight_lbl = InventorySkin.label(load_row,"",InventorySkin.SILVER)
	_weight_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_load_meter = GearUI.meter(load_row,GearUI.MINT,4)
	_load_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_take_all = GearUI.action(bottom,"全取",_on_take_all_revealed,true)
	InventorySkin.menu_caption(_take_all)
	_take_all.tooltip_text = "收取已鉴定物品。钥匙优先进入钥匙串，其余依次放入背包和装备袋。"
	_take_all.accessibility_name = _take_all.tooltip_text
	content.move_child(hint,-1)
	_pointer = InventoryPointer.new()
	_pointer.pack_grid = _bp_view
	_pointer.discovery = treasure_card
	_pointer.beside_window = true
	root.add_child(_pointer)
	_transfer = WeaponTransferPanel.new()
	root.add_child(_transfer)
	_transfer.applied.connect(_on_direct_fit.bind(true))
	_panel.minimum_size_changed.connect(_fit_panel, CONNECT_DEFERRED)
	get_viewport().size_changed.connect(_on_viewport_resized)


func _grid(parent: Control, grid := LootContentsView.new()) -> TarkovGridView:
	if grid != _box_view:
		grid.item_confirmed.connect(func(it: ItemInstance): grid._quick_transfer_at(it.gx,it.gy))
	grid.equipment_changed.connect(_on_gear_equipped_in_raid)
	grid.part_transfer_requested.connect(_open_fitting.bind(grid))
	grid.fitting_finished.connect(_on_direct_fit)
	grid.carry_changed.connect(_refresh_status)
	grid.operation_denied.connect(func(msg: String): _announce(msg,InventorySkin.GOLD))
	grid.drop_available = func(): return item_dropped_to_world.has_connections()
	grid.item_discarded.connect(func(it: ItemInstance): item_dropped_to_world.emit(it))
	parent.add_child(grid)
	return grid


func _fit_panel() -> void:
	if not visible: return
	_panel.reset_size()
	var height := get_viewport().get_visible_rect().size.y
	_panel.position.y = maxf(4,minf(46,height-_panel.size.y-5))


func _on_viewport_resized() -> void:
	if visible and container_inv != null: _bind_grids()


func _bind_grids() -> void:
	var cols := container_inv.cols + maxi(GameState.backpack.cols,GameState.safe_box.cols)
	var height := get_viewport().get_visible_rect().size.y - 51
	var hand_height := (29 if _hands.visible else 0) + 13
	var chest_cell := floori((height - 151 - hand_height) / container_inv.rows)
	var pack_cell := floori((height - 129 - hand_height) / (GameState.backpack.rows + GameState.safe_box.rows))
	var cell := clampi(mini(floori(250.0/cols), mini(chest_cell, pack_cell)), 10, 20)
	_bp_view.bind_inventory(GameState.backpack,container_inv,cell)
	_sb_view.bind_inventory(GameState.safe_box,GameState.backpack,cell)
	_box_view.bind_inventory(container_inv,GameState.backpack,cell)
	_fit_panel()
	_fit_panel.call_deferred()


func _on_gear_equipped_in_raid() -> void:
	_refresh_fitting_actions()
	_bind_grids()
	_update_weight_label()
	_announce("已穿戴",InventorySkin.SAFE)


func open_container(inv: GridInventory, title: String, kind_column := 0,
		custom_badge: Texture2D = null) -> void:
	_transfer.dismiss()
	_help.button_pressed = false
	treasure_card.dismiss_from(_panel)
	if visible: _disconnect_inventories()
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	container_inv = inv
	container_title = title
	_packing_tip = false
	_safe_heading.text = "随身安全箱 %d×%d" % [GameState.safe_box.cols, GameState.safe_box.rows]
	_search_total = inv.items.size()
	_notice_left = 0
	_notice.text = ""
	_notice.tooltip_text = ""
	_title_lbl.text = title.trim_prefix("[普通]")
	_title_lbl.tooltip_text = title
	_chest_icon.region = Rect2(maxi(0,kind_column)*32,0,32,32)
	_badge.texture = custom_badge if custom_badge != null else (_chest_icon if kind_column >= 0 else InventorySkin.symbol("bag"))
	visible = true
	_refresh_fitting_actions()
	if inv.items.is_empty(): _help.grab_focus()
	else: _box_view.grab_focus()
	AudioManager.play_sfx("sfx_chest_open", -4.5, 0.08)
	_bind_grids()
	container_inv.changed.connect(_contents_changed)
	GameState.backpack.changed.connect(_update_weight_label)
	GameState.safe_box.changed.connect(_update_weight_label)
	_update_weight_label()
	_pick_next_unsearched()


func _disconnect_inventories() -> void:
	if container_inv != null and container_inv.changed.is_connected(_contents_changed):
		container_inv.changed.disconnect(_contents_changed)
	for inv: GridInventory in [GameState.backpack,GameState.safe_box]:
		if inv.changed.is_connected(_update_weight_label): inv.changed.disconnect(_update_weight_label)


func close_modal() -> void:
	_transfer.dismiss()
	treasure_card.dismiss_from(_panel)
	_disconnect_inventories()
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	visible = false
	_searching_inst = null
	closed.emit()


func _contents_changed() -> void:
	_refresh_status()
	if _searching_inst != null and container_inv.get_by_uid(_searching_inst.uid) == null:
		_pick_next_unsearched()


func _pick_next_unsearched() -> void:
	var next: ItemInstance = null
	for it in container_inv.items:
		if not it.searched:
			next = it
			break
	_begin_search(next)
	_refresh_status()


func _begin_search(item: ItemInstance) -> void:
	_searching_inst = item
	_search_elapsed = 0.0
	_search_beat_stage = 0
	_box_view.searching_uid = item.uid if item != null else -1
	_box_view.search_progress = 0.0
	_box_view.search_elapsed = 0.0
	if item != null:
		_search_dur = ItemDB.calc_search_duration(item)
		AudioManager.play_sfx("sfx_rummage", -7.0, 0.12)
	_box_view.queue_redraw()


func _draw_finds() -> void:
	# One pip per discovery. The moving edge never encodes rarity or hidden search time.
	var w := floori(_finds.size.x)
	if _search_total<1 or w<6: return
	var n := mini(_search_total,floori(w/3.0))
	var step := mini(9,floori(float(w)/n))
	var y := floorf(_finds.size.y/2.0)-2
	for i in n:
		var x := w-(n-i)*step
		var boundary := float(i+1)*_search_total/n
		var complete := _identified>=boundary
		var active := not complete and _identified>=float(i)*_search_total/n
		var tone := GearUI.MINT if complete else (GearUI.GOLD if active else GearUI.SEAM)
		_finds.draw_rect(Rect2(x,y,step-1,4),tone.darkened(.28))
		_finds.draw_rect(Rect2(x,y,step-1,1),tone)
		if active: _finds.draw_rect(Rect2(x,y+5,step-1,1),tone)


func _refresh_status() -> void:
	if not visible or container_inv == null: return
	var unknown := 0
	var can_take := false
	for it in container_inv.items:
		if not it.searched: unknown += 1
		elif it != TarkovGridView.drag_state.get("inst"): can_take = true
	_identified = maxi(0,_search_total-unknown)
	_finds.queue_redraw()
	_take_all.disabled = not can_take
	_status_lbl.text = "已搜空" if container_inv.items.is_empty() else "%d/%d" % [maxi(0,_search_total-unknown),_search_total]
	_origin.text=Loc.t("剩余" if unknown==0 else "已查")
	_origin.visible=not container_inv.items.is_empty()
	if unknown==0 and _origin.visible: _status_lbl.text="×%d"%container_inv.items.size()
	_status_lbl.tooltip_text = "搜索完毕" if unknown == 0 else "已鉴定 " + _status_lbl.text
	_status_lbl.accessibility_name = "箱内 · %s" % _status_lbl.tooltip_text
	_status_lbl.add_theme_color_override("font_color",InventorySkin.SAFE if unknown == 0 else InventorySkin.GOLD)
	_refresh_fitting_actions()
	_update_loot_guide()
	# Taking everything remains possible, but the safe box is the first lesson.
	GearUI.style_key(_take_all, can_take and not _guide_highlight_safe)


func _refresh_fitting_actions() -> void:
	var has_held := false
	for weapon in _weapons:
		weapon.refresh()
		weapon.visible = weapon.item != null
		has_held = has_held or weapon.visible
	_hands.visible = has_held


func _open_fitting(item: ItemInstance, grid: TarkovGridView) -> void:
	TarkovGridView.cancel_drag_restore()
	_pointer.dismiss()
	_transfer.open_for(item,false,container_inv if grid == _box_view else null)


func _on_direct_fit(message: String, ok: bool) -> void:
	_update_weight_label()
	_refresh_status()
	_announce("已装好" if ok else message,InventorySkin.SAFE if ok else InventorySkin.GOLD,message)


func _has_small_gold(inv: GridInventory, require_searched: bool) -> bool:
	if inv == null:
		return false
	for it in inv.items:
		if require_searched and not it.searched:
			continue
		var def: Dictionary = ItemDB.get_item(it.def_id)
		var sz := it.get_size()
		if int(def.get("rarity", 1)) >= 5 and sz.x <= 2 and sz.y <= 2:
			return true
	return false


func _update_loot_guide() -> void:
	if _guide_bar == null:
		return
	var was_vis := _guide_bar.visible
	for grid in [_bp_view,_box_view]:
		if grid.guide_cells.has_area():
			grid.guide_cells = Rect2i()
			grid.queue_redraw()
	_safe_heading.add_theme_color_override("font_color",InventorySkin.SAFE)
	_guide_highlight_safe = false
	if FirstDay.stage() != "rescue" and bool(GameState.guide_state.get("dismissed", false)):
		_guide_bar.visible = false
		return
	if FirstDay.stage() == "rescue":
		var uid := FirstDay.core_uid()
		var core := GameState.backpack.get_by_uid(uid)
		if core == null and container_inv != null: core = container_inv.get_by_uid(uid)
		var secured := FirstDay.secured()
		var blocked := _sb_view.highlight_core(null if secured else core)
		if not secured and core != null and core.searched:
			var origin: TarkovGridView = _bp_view if GameState.backpack.get_by_uid(uid) != null else _box_view
			origin.guide_cells = Rect2i(Vector2i(core.gx,core.gy),core.get_size())
			origin.queue_redraw()
		_guide_bar.show()
		_guide_lbl.add_theme_color_override("font_color",InventorySkin.SAFE if secured else InventorySkin.GOLD)
		if secured:
			_guide_lbl.text = "已锁入 · 撤离失败仍保留"
			GameState.mark_guide_hint("learned_safe_box")
		elif GameState.rig_inv.get_by_uid(uid) != null: _guide_lbl.text = "打开行囊，从装备袋拖进随身安全箱"
		elif core == null:
			_guide_bar.hide()
			return
		elif not core.searched: _guide_lbl.text = "正在鉴定"
		else:
			_guide_highlight_safe = true
			_guide_lbl.text = "请腾出相邻两格" if blocked else "把晶核拖进随身安全箱"
		return
	if _packing_tip and container_inv != null and not container_inv.items.is_empty():
		_guide_lbl.text = "背包已满 · 小件可放安全箱"
		_guide_lbl.add_theme_color_override("font_color",InventorySkin.GOLD)
		_guide_bar.show()
		if not was_vis: _fit_panel.call_deferred()
		return
	var gold_in_safe := _has_small_gold(GameState.safe_box, false)
	if gold_in_safe and not GameState.has_guide_hint("learned_safe_box"):
		GameState.mark_guide_hint("learned_safe_box")
		_guide_bar.visible = true
		_guide_lbl.text = "已锁入 · 撤离失败仍保留"
		_guide_lbl.add_theme_color_override("font_color", Color("#6ee08a"))
		_safe_heading.add_theme_color_override("font_color", InventorySkin.SAFE)
		if not was_vis: _fit_panel.call_deferred()
		return
	if GameState.has_guide_hint("learned_safe_box"):
		_guide_bar.visible = false
		_safe_heading.add_theme_color_override("font_color", InventorySkin.SAFE)
		return
	var gold_waiting := _has_small_gold(container_inv, true) or _has_small_gold(GameState.backpack, false)
	_guide_bar.visible = true
	if gold_waiting:
		_guide_highlight_safe = true
		_guide_lbl.text = "贵重物品可放入安全箱"
		_guide_lbl.add_theme_color_override("font_color", Color("#fae078"))
	else:
		_guide_lbl.text = "全取仅收已鉴定物品"
		_guide_lbl.add_theme_color_override("font_color", InventorySkin.GOLD)
		_safe_heading.add_theme_color_override("font_color", InventorySkin.SAFE)
	if not was_vis:
		_fit_panel.call_deferred()


func _announce(words: String,color: Color,detail := "") -> void:
	_notice_left = 2.0
	_notice.text = words
	_notice.add_theme_color_override("font_color",color)
	_notice.tooltip_text = detail if not detail.is_empty() else words


func _process(delta: float) -> void:
	if not visible: return
	if _help.button_pressed:
		var legend := "A 取用　Y 全取" + "\n" + LootContentsView.PAD_HELP if UiFeedback.active_pad>=0 else _mouse_help
		if _help_text.text != legend: _help_text.text = legend
	if treasure_card.visible:
		var safe := GameState.safe_box.get_by_uid(treasure_card._uid)
		if safe!=null:
			treasure_card.to_slot(_sb_view.item_screen_center(safe))
		elif danger:
			treasure_card.to_slot(_finds.get_global_rect().get_center())
	if _guide_highlight_safe:
		_guide_pulse += delta * 5.0
		var p := 0.5 if AudioManager.reduce_flash else 0.5 + 0.5 * sin(_guide_pulse)
		_safe_heading.add_theme_color_override("font_color", InventorySkin.SAFE.lerp(Color("#fae078"), p))
		_sb_view.modulate = Color(1.0 + p * 0.14, 1.0 + p * 0.12, 1.0, 1.0)
	else:
		_sb_view.modulate = Color.WHITE
	if _notice_left>0:
		_notice_left -= delta
		if _notice_left<=0:
			_notice.text = ""
			_notice.tooltip_text = ""
	if _notice_left <= 0:
		var selected := _box_view.selected_item() if _box_view.has_focus() and UiFeedback.navigating else null
		var caption := LootContentsView.drag_legend()
		if caption.is_empty() and not _help.button_pressed and not _guide_bar.visible:
			if selected:
				caption = "A  "+Loc.t(str(ItemDB.get_item(selected.def_id).name) if selected.searched else "待鉴定")
			elif UiFeedback.active_pad>=0:
				caption = "LB/RB  "+Loc.t("换栏")
			else: caption = "E  "+Loc.t("鉴定或收取")+"     Esc  "+Loc.t("关闭")
		if _notice.text != caption:
			_notice.text = caption
			_notice.add_theme_color_override("font_color", InventorySkin.SILVER)
	if _searching_inst == null: return
	_search_elapsed += delta
	_box_view.search_progress = _search_elapsed/maxf(0.1,_search_dur)
	_box_view.search_elapsed = _search_elapsed
	# 长搜寻悬念音效递进（不剧透品质颜色，仅随耗时拉高紧张感）
	if _search_beat_stage == 0 and _search_elapsed >= 1.2:
		_search_beat_stage = 1
		AudioManager.play_sfx("sfx_rummage", -5.5, 0.06)
	elif _search_beat_stage == 1 and _search_elapsed >= 1.65:
		_search_beat_stage = 2
		AudioManager.play_sfx("sfx_arcane", -11.0, 0.04)
	_box_view.queue_redraw()
	if _search_elapsed + 0.000001 < _search_dur: return
	_searching_inst.searched = true
	if _searching_inst.def_id==GameState.Journal.wanted(): AudioManager.play_sfx("sfx_clue",-7)
	GameState.discover_item(_searching_inst.def_id)
	var data := ItemDB.get_item(_searching_inst.def_id)
	var tier := _searching_inst.display_grade()
	if (tier == 6 or FirstDay.reserved(_searching_inst)) and data.get("cat") == "loot":
		_notice_left = 0
		_notice.text = ""
		_notice.tooltip_text = ""
		if not _searching_inst.treasure_revealed: _box_view.flash_revealed_item(_searching_inst)
		treasure_card.reveal(_searching_inst, _panel, _box_view.item_screen_center(_searching_inst))
	elif tier==0 or tier>=5:
		AudioManager.play_rarity_reveal(tier)
		_box_view.flash_revealed_item(_searching_inst)
		_announce(str(data.name),ItemDB.get_rarity_info(tier).color)
	else:
		AudioManager.play_rarity_reveal(tier)
		_box_view.flash_revealed_item(_searching_inst)
	container_inv.changed.emit()
	_pick_next_unsearched()


func _update_weight_label() -> void:
	_pack_heading.text = "随身背包" if FirstDay.stage() == "rescue" else Loc.t("背包 · 余 %d 格") % GameState.backpack.free_cells()
	_pack_heading.accessibility_name = _pack_heading.text
	var wt := GameState.get_total_weight_kg()
	var cap := GameState.get_max_carry_kg()
	var tier := GameState.get_encumbrance_tier()
	_weight_lbl.text = "%.1f/%.0f kg" % [wt,cap]
	_weight_lbl.tooltip_text = "负重 %.1f / %.0f kg" % [wt,cap]
	var tint := InventorySkin.DANGER if tier==2 else (InventorySkin.GOLD if tier==1 else InventorySkin.SAFE)
	_weight_lbl.add_theme_color_override("font_color",tint if tier>0 else InventorySkin.SILVER)
	_load_meter.value = 100.0*wt/maxf(1.0,cap)
	_load_meter.add_theme_stylebox_override("fill",InventorySkin.flat(tint,tint,0,0))
	_update_loot_guide()


func _on_take_all_revealed() -> void:
	if container_inv == null: return
	var moved := 0
	var left := 0
	for it: ItemInstance in container_inv.items.duplicate():
		if not it.searched or it==TarkovGridView.drag_state.get("inst"): continue
		var count := it.count
		var transferred := _transfer_revealed(it)
		moved += transferred
		left += count - transferred
	if moved > 0 or left > 0: _show_collection_result(moved,left)
	_refresh_status()
	if not container_inv.items.is_empty(): _box_view.grab_focus()
	elif _take_all.disabled: _help.grab_focus()


func try_collect_selected_chest_item() -> bool:
	if container_inv == null:
		return false
	var target: ItemInstance = null
	if not TarkovGridView.drag_state.is_empty() and TarkovGridView.drag_state.get("source_inv") == container_inv:
		target = TarkovGridView.drag_state.get("inst")
		TarkovGridView.cancel_drag_restore()
	elif _box_view != null and _box_view.is_mouse_over():
		target = _box_view.pointed_item()
	elif _box_view.has_focus() and UiFeedback.navigating:
		target = _box_view.selected_item()
	return _collect_item(target)


func _collect_item(target: ItemInstance) -> bool:
	if target == null or container_inv == null or container_inv.get_by_uid(target.uid) != target: return false
	if not target.searched:
		if _searching_inst == target: return true
		_begin_search(target)
		_announce("正在优先鉴定该物品……", InventorySkin.GOLD)
		return true
	var orig_cnt := target.count
	var moved := _transfer_revealed(target)
	_show_collection_result(moved,orig_cnt-moved)
	_refresh_status()
	return true


func _transfer_revealed(target: ItemInstance) -> int:
	var moved := 0
	if ItemDB.is_keychain_item(target.def_id):
		moved += container_inv.transfer_to(target, GameState.keychain)
	if container_inv.get_by_uid(target.uid) != null:
		moved += container_inv.transfer_to(target, GameState.backpack)
	if container_inv.get_by_uid(target.uid) != null and not FirstDay.reserved(target):
		moved += container_inv.transfer_to(target, GameState.rig_inv)
	return moved


func _show_collection_result(moved: int, left: int) -> void:
	_update_weight_label()
	UiFeedback.result(_pack_heading, moved > 0, "sfx_pack")
	var detail := "已取 %d 件" % moved
	if left > 0: detail += " · 剩 %d 件（空间不足）" % left
	if left > 0 and FirstDay.stage() in ["","done"] and not GameState.guide_state.dismissed:
		if GameState.mark_guide_hint("packing_full"): _packing_tip = true
	_announce(detail, InventorySkin.GOLD if left > 0 else InventorySkin.SAFE)


func _input(event: InputEvent) -> void:
	if not visible or _transfer.visible: return
	if LootContentsView.pad_input(self,event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y and TarkovGridView.drag_state.is_empty():
		if not _take_all.disabled: _on_take_all_revealed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if event is InputEventKey and not TarkovGridView.drag_state.is_empty(): TarkovGridView.cancel_drag_restore()
		elif _help.button_pressed: _help.button_pressed=false
		else: close_modal()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.keycode:
		KEY_F1: _help.button_pressed = not _help.button_pressed
		KEY_TAB: close_modal()
		KEY_E:
			try_collect_selected_chest_item()
		KEY_R:
			if not TarkovGridView.rotate_active_drag():
				for view: TarkovGridView in [_bp_view,_sb_view,_box_view]:
					if view.rotate_hovered_item_in_place(): break
		KEY_X, KEY_DELETE:
			if not item_dropped_to_world.has_connections():
				TarkovGridView.cancel_drag_restore()
				get_viewport().set_input_as_handled()
				return
			for view: TarkovGridView in [_bp_view, _sb_view, _box_view]:
				if view.discard_hovered_item():
					_refresh_status()
					break
		_: return
	get_viewport().set_input_as_handled()
