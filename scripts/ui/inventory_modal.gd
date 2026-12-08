class_name InventoryModal
extends CanvasLayer
## 暗月风格 11 槽位可视化纸娃娃装备栏 + 装备袋 + 动态背包 + 秘银安全箱 + 10×8 主宅大仓库一体化界面
## - 配色严格遵循《美术升级路线图》：深紫灰底(#171321)、旧银细边(#6d6882)、烛金选中(#fae078)、奇物青(#68f2e8)
## - 全部 11 个装备槽位支持实机图标显示、T1~T6/奇物品质边框、护甲耐久条、悬停查看详属性、右键直接卸下

signal closed
signal item_dropped_to_world(inst: ItemInstance)

const SLOT_DEFS: Array[Dictionary] = [
	{"key": "primary", "label": "主手"},
	{"key": "secondary", "label": "副手"},
	{"key": "pickaxe", "label": "矿镐"},
	{"key": "helmet", "label": "头盔"},
	{"key": "armor", "label": "胸甲"},
	{"key": "legs", "label": "腿甲"},
	{"key": "rig", "label": "装备袋"},
	{"key": "bag", "label": "背包"},
	{"key": "acc1", "label": "奇物1"},
	{"key": "acc2", "label": "奇物2"},
	{"key": "acc3", "label": "奇物3"},
]

var show_stash: bool = false
var _slot_widgets: Dictionary = {}  # slot_key -> {panel, icon, tag, dur_fill, ins_lbl}
var _stats_lbl: Label = null
var _weight_lbl: Label = null
var _weight_bar: ProgressBar = null
var _info_lbl: Label = null
var _bp_title: Label = null
var _rig_title: Label = null
var _bp_view: TarkovGridView = null
var _rig_view: TarkovGridView = null
var _sb_view: TarkovGridView = null
var _stash_box: VBoxContainer = null
var _stash_view: TarkovGridView = null
var _insure_btn: Button = null
var _sell_btn: Button = null
var _tex_cache: Dictionary = {}


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func _make_box_style(bg: Color, border: Color, bw: int = 1, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.05, 0.04, 0.08, 0.84)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.position = Vector2(8, 6)
	panel.size = Vector2(624, 348)
	panel.add_theme_stylebox_override("panel", _make_box_style(Color("#171321"), Color("#726d88"), 1, 2))
	root.add_child(panel)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 4)
	panel.add_child(outer_v)

	# ==================== HEADER BAR ====================
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	outer_v.add_child(header)

	var title := Label.new()
	title.text = "◆ 战术披挂与行囊  [左键抓放 | R旋转 | 右键穿脱 | Shift快移 | Alt+右拆分]"
	title.add_theme_color_override("font_color", Color("#fae078"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Tab]"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	# ==================== MAIN 3-COLUMN BODY ====================
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(body)

	# ---------- COLUMN 1: VISUAL 11-SLOT PAPER-DOLL LOADOUT ----------
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(196, 0)
	left_panel.add_theme_stylebox_override("panel", _make_box_style(Color("#120f1b"), Color("#4b4661"), 1, 2))
	body.add_child(left_panel)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 4)
	left_panel.add_child(left_v)

	# Row 1: Weapons + Pickaxe (3 visual cards)
	var wpn_row := HBoxContainer.new()
	wpn_row.add_theme_constant_override("separation", 4)
	wpn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.add_child(wpn_row)
	wpn_row.add_child(_create_equip_slot_card("primary", "主手", Vector2(58, 42)))
	wpn_row.add_child(_create_equip_slot_card("secondary", "副手", Vector2(58, 42)))
	wpn_row.add_child(_create_equip_slot_card("pickaxe", "矿镐", Vector2(58, 42)))

	# Row 2: Paper-Doll Middle (Armor Left | Hunter Silhouette Center | Bag/Rig Right)
	var doll_row := HBoxContainer.new()
	doll_row.add_theme_constant_override("separation", 4)
	doll_row.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.add_child(doll_row)

	var armor_col := VBoxContainer.new()
	armor_col.add_theme_constant_override("separation", 4)
	doll_row.add_child(armor_col)
	armor_col.add_child(_create_equip_slot_card("helmet", "头盔", Vector2(50, 36)))
	armor_col.add_child(_create_equip_slot_card("armor", "胸甲", Vector2(50, 36)))
	armor_col.add_child(_create_equip_slot_card("legs", "腿甲", Vector2(50, 36)))

	# Center Hunter Portrait / Stats Frame
	var center_frame := PanelContainer.new()
	center_frame.custom_minimum_size = Vector2(74, 116)
	center_frame.add_theme_stylebox_override("panel", _make_box_style(Color("#1d172a"), Color("#5f5978"), 1, 2))
	doll_row.add_child(center_frame)

	var center_v := VBoxContainer.new()
	center_v.add_theme_constant_override("separation", 2)
	center_v.alignment = BoxContainer.ALIGNMENT_CENTER
	center_frame.add_child(center_v)

	var hunter_ico := TextureRect.new()
	hunter_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hunter_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hunter_ico.custom_minimum_size = Vector2(44, 48)
	if ResourceLoader.exists("res://assets/sprites/characters/player_sheet.png"):
		var at := AtlasTexture.new()
		at.atlas = load("res://assets/sprites/characters/player_sheet.png") as Texture2D
		at.region = Rect2(0, 0, 32, 48)
		hunter_ico.texture = at
	center_v.add_child(hunter_ico)

	_stats_lbl = Label.new()
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.add_theme_font_size_override("font_size", 10)
	_stats_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	center_v.add_child(_stats_lbl)

	var gear_col := VBoxContainer.new()
	gear_col.add_theme_constant_override("separation", 4)
	doll_row.add_child(gear_col)
	gear_col.add_child(_create_equip_slot_card("rig", "装备袋", Vector2(50, 56)))
	gear_col.add_child(_create_equip_slot_card("bag", "背包", Vector2(50, 56)))

	# Row 3: 3 Terraria-Style Keystone Accessory Slots
	var acc_row := HBoxContainer.new()
	acc_row.add_theme_constant_override("separation", 4)
	acc_row.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.add_child(acc_row)
	acc_row.add_child(_create_equip_slot_card("acc1", "奇物1", Vector2(58, 34)))
	acc_row.add_child(_create_equip_slot_card("acc2", "奇物2", Vector2(58, 34)))
	acc_row.add_child(_create_equip_slot_card("acc3", "奇物3", Vector2(58, 34)))

	# Weight Progress Bar + Quick Action Row
	_weight_lbl = Label.new()
	_weight_lbl.add_theme_font_size_override("font_size", 10)
	left_v.add_child(_weight_lbl)

	_weight_bar = ProgressBar.new()
	_weight_bar.custom_minimum_size = Vector2(180, 7)
	_weight_bar.show_percentage = false
	_weight_bar.max_value = 100.0
	left_v.add_child(_weight_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	left_v.add_child(btn_row)

	_insure_btn = Button.new()
	_insure_btn.text = "战前投保"
	_insure_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insure_btn.pressed.connect(_on_insure_all)
	btn_row.add_child(_insure_btn)

	_sell_btn = Button.new()
	_sell_btn.text = "售出矿石"
	_sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_btn.pressed.connect(_on_sell_loot)
	btn_row.add_child(_sell_btn)

	# ---------- COLUMN 2: DYNAMIC BACKPACK + TACTICAL RIG + SAFE BOX ----------
	var mid_v := VBoxContainer.new()
	mid_v.add_theme_constant_override("separation", 3)
	body.add_child(mid_v)

	_bp_title = Label.new()
	_bp_title.text = "随身背包"
	_bp_title.add_theme_color_override("font_color", Color("#ded5d8"))
	mid_v.add_child(_bp_title)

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
	_rig_title = Label.new()
	_rig_title.text = "装备袋(弹/药)"
	_rig_title.add_theme_color_override("font_color", Color("#fae078"))
	rig_col.add_child(_rig_title)
	_rig_view = TarkovGridView.new()
	_rig_view.item_hovered.connect(_on_item_hovered)
	_rig_view.equipment_changed.connect(refresh_ui)
	rig_col.add_child(_rig_view)

	var sb_col := VBoxContainer.new()
	rig_sb_row.add_child(sb_col)
	var sb_t := Label.new()
	sb_t.text = "安全箱(不掉)"
	sb_t.add_theme_color_override("font_color", Color("#68f2e8"))
	sb_col.add_child(sb_t)
	_sb_view = TarkovGridView.new()
	_sb_view.item_hovered.connect(_on_item_hovered)
	_sb_view.equipment_changed.connect(refresh_ui)
	sb_col.add_child(_sb_view)

	# ---------- COLUMN 3: MANOR VAULT STASH (10x8) ----------
	_stash_box = VBoxContainer.new()
	_stash_box.add_theme_constant_override("separation", 3)
	body.add_child(_stash_box)

	var st_title := Label.new()
	st_title.text = "领主主宅仓库 (10×8)"
	st_title.add_theme_color_override("font_color", Color("#cfa8f5"))
	_stash_box.add_child(st_title)

	_stash_view = TarkovGridView.new()
	_stash_view.item_hovered.connect(_on_item_hovered)
	_stash_view.equipment_changed.connect(refresh_ui)
	_stash_box.add_child(_stash_view)

	# ==================== BOTTOM INSPECTOR BAR ====================
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _make_box_style(Color("#120f1b"), Color("#4b4661"), 1, 2))
	outer_v.add_child(info_panel)

	_info_lbl = Label.new()
	_info_lbl.text = "悬停任意已装备槽位或网格物品查看完整属性；右键已装备槽位可直接卸下回包。"
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_lbl.custom_minimum_size = Vector2(604, 28)
	_info_lbl.add_theme_font_size_override("font_size", 11)
	_info_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	info_panel.add_child(_info_lbl)


func _create_equip_slot_card(slot_key: String, label_txt: String, sz: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = sz
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _make_box_style(Color("#1b1626"), Color("#514c69"), 1, 2))

	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	var ico := TextureRect.new()
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	ico.offset_left = 3; ico.offset_top = 8; ico.offset_right = -3; ico.offset_bottom = -5
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ico)

	var tag := Label.new()
	tag.text = label_txt
	tag.position = Vector2(1, -2)
	tag.add_theme_font_size_override("font_size", 9)
	tag.add_theme_color_override("font_color", Color("#9c9ab5"))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tag)

	var ins_lbl := Label.new()
	ins_lbl.text = ""
	ins_lbl.position = Vector2(sz.x - 19, -2)
	ins_lbl.add_theme_font_size_override("font_size", 9)
	ins_lbl.add_theme_color_override("font_color", Color("#68f2e8"))
	ins_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ins_lbl)

	var dur_bg := ColorRect.new()
	dur_bg.color = Color(0.08, 0.06, 0.12, 0.85)
	dur_bg.position = Vector2(1, sz.y - 10)
	dur_bg.size = Vector2(sz.x - 10, 3)
	dur_bg.visible = false
	dur_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(dur_bg)

	var dur_fill := ColorRect.new()
	dur_fill.color = Color("#6ee08a")
	dur_fill.position = Vector2(0, 0)
	dur_fill.size = Vector2(sz.x - 10, 3)
	dur_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dur_bg.add_child(dur_fill)

	card.mouse_entered.connect(func(): _on_slot_hovered(slot_key, label_txt))
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_unequip_slot(slot_key))

	_slot_widgets[slot_key] = {
		"panel": card, "icon": ico, "tag": tag, "ins": ins_lbl,
		"dur_bg": dur_bg, "dur_fill": dur_fill, "max_w": sz.x - 10.0, "label": label_txt,
	}
	return card


func _get_tex(path: String) -> Texture2D:
	if path == "": return null
	if _tex_cache.has(path): return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		_tex_cache[path] = t
		return t
	return null


func _on_slot_hovered(slot_key: String, label_txt: String) -> void:
	var inst: ItemInstance = GameState.equip_slots.get(slot_key)
	if inst == null:
		_on_item_hovered("【%s槽位】当前为空（右键背包内对应装备即可一键穿戴）" % label_txt)
		return
	var d: Dictionary = ItemDB.get_item(inst.def_id)
	var rinfo: Dictionary = ItemDB.get_rarity_info(int(d.get("rarity", 1)))
	var dur_s: String = " | 耐久 %.0f/%.0f" % [inst.durability, inst.get_max_durability()] if inst.get_max_durability() > 0.0 else ""
	var ins_s: String = " | [已投保]" if inst.insured else " | [未投保]"
	_on_item_hovered("[%s·%s] %s (%s%s%s) — 右键卸下\n%s" % [
		str(rinfo["tag"]), str(rinfo["name"]), str(d.get("name", "")),
		label_txt, dur_s, ins_s, str(d.get("desc", ""))
	])


func _unequip_slot(slot_key: String) -> void:
	var inst: ItemInstance = GameState.equip_slots.get(slot_key)
	if inst == null:
		return
	# Prevent soft-lock by keeping backpack/rig/pickaxe when no space
	if not GameState.backpack.try_place_instance_auto(inst):
		if not show_stash or not GameState.stash.try_place_instance_auto(inst):
			_on_item_hovered("背包空间不足，无法卸下该装备！")
			return
	GameState.equip_slots[slot_key] = null
	GameState._refresh_container_capacities()
	GameState.hp = mini(GameState.hp, GameState.get_max_hp())
	GameState.state_changed.emit()
	AudioManager.play_sfx("sfx_rummage", -6.0, 0.12)
	refresh_ui()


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
	var bp_cpx: int = 13 if GameState.backpack.cols >= 9 else (16 if GameState.backpack.cols >= 8 else 17)
	var rig_cpx: int = 14 if GameState.rig_inv.cols >= 5 else 16
	_bp_view.bind_inventory(GameState.backpack, target_for_bp, bp_cpx)
	_rig_view.bind_inventory(GameState.rig_inv, GameState.backpack, rig_cpx)
	_sb_view.bind_inventory(GameState.safe_box, GameState.backpack, 16)
	_stash_view.bind_inventory(GameState.stash, GameState.backpack, 17)
	_stash_box.visible = show_stash
	_sell_btn.visible = show_stash
	_insure_btn.visible = show_stash

	_bp_title.text = "随身背包 (%d×%d)" % [GameState.backpack.cols, GameState.backpack.rows]
	_rig_title.text = "装备袋 (%d×%d)" % [GameState.rig_inv.cols, GameState.rig_inv.rows]

	# Update all 11 visual Paper-Doll slot cards
	for slot_k in _slot_widgets.keys():
		var w: Dictionary = _slot_widgets[slot_k]
		var inst: ItemInstance = GameState.equip_slots.get(slot_k)
		var card: PanelContainer = w["panel"]
		var ico: TextureRect = w["icon"]
		var ins_l: Label = w["ins"]
		var dur_bg: ColorRect = w["dur_bg"]
		var dur_fill: ColorRect = w["dur_fill"]
		if inst == null:
			ico.texture = null
			ins_l.text = ""
			dur_bg.visible = false
			card.add_theme_stylebox_override("panel", _make_box_style(Color("#191424"), Color("#46415c"), 1, 2))
		else:
			var d: Dictionary = ItemDB.get_item(inst.def_id)
			var rinfo: Dictionary = ItemDB.get_rarity_info(int(d.get("rarity", 1)))
			ico.texture = _get_tex(str(d.get("icon", "")))
			ins_l.text = "保" if inst.insured else ""
			card.add_theme_stylebox_override("panel", _make_box_style(rinfo["bg"], rinfo["color"], 1, 2))
			var md: float = inst.get_max_durability()
			if md > 0.0:
				dur_bg.visible = true
				var ratio: float = clampf(inst.durability / md, 0.0, 1.0)
				dur_fill.size.x = float(w["max_w"]) * ratio
				dur_fill.color = Color("#ff5c6c") if ratio < 0.35 else (Color("#fae078") if ratio < 0.65 else Color("#6ee08a"))
			else:
				dur_bg.visible = false

	# Center Hunter summary stats
	var prot: Dictionary = GameState.get_armor_protection()
	var gdef: Dictionary = ItemDB.get_girl(GameState.active_partner_id)
	var sub_txt: String = ""
	if GameState.secondary_partner_id != "" and GameState.can_use_dual_pact():
		sub_txt = "+%s" % str(ItemDB.get_girl(GameState.secondary_partner_id).get("name", ""))
	_stats_lbl.text = "HP %d/%d\n防弹 AC %d\n♥%s%s" % [
		GameState.hp, GameState.get_max_hp(), int(prot["armor_class"]),
		str(gdef.get("name", "无")), sub_txt
	]

	var ins_cost: int = GameState.get_insure_all_cost()
	_insure_btn.text = "全已投保" if ins_cost <= 0 else "投保(%dG)" % ins_cost
	_insure_btn.disabled = (ins_cost <= 0 or GameState.gold < ins_cost)

	var wt: float = GameState.get_total_weight_kg()
	var mx: float = GameState.get_max_carry_kg()
	var tier: int = GameState.get_encumbrance_tier()
	var total_val: int = GameState.backpack.total_sell_value() + GameState.rig_inv.total_sell_value() + GameState.safe_box.total_sell_value()
	var wcol: Color = Color("#ff5c6c") if tier == 2 else (Color("#fae078") if tier == 1 else Color("#68f2e8"))
	_weight_lbl.text = "负重 %.1f/%.0fkg | 货值 %dG" % [wt, mx, total_val]
	_weight_lbl.add_theme_color_override("font_color", wcol)
	_weight_bar.value = clampf((wt / maxf(1.0, mx)) * 100.0, 0.0, 100.0)
	_weight_bar.add_theme_stylebox_override("background", _make_box_style(Color("#1d182b"), Color("#4b4661"), 1, 1))
	_weight_bar.add_theme_stylebox_override("fill", _make_box_style(wcol, wcol, 0, 1))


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
		elif event.keycode == KEY_DELETE:
			if not _bp_view.discard_hovered_item():
				_rig_view.discard_hovered_item()
			refresh_ui()
