class_name HudBar
extends CanvasLayer
## 家园状态、矿井生命与破晓倒计时，以及六格装备快捷栏。

var is_raid_mode: bool = false
var player_ref: PlayerSide = null

var _hp_bar: ColorRect = null
var _hp_lbl: Label = null
var _stam_bar: ColorRect = null
var _gold_lbl: Label = null
var _gear_lbl: Label = null
var _time_lbl: Label = null
var _pact_lbl: Label = null
var _hint_lbl: Label = null
var _prompt_lbl: Label = null
var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _slot_counts: Array[Label] = []
var _slot_idle: StyleBoxFlat
var _slot_active: StyleBoxFlat

var raid_time_left: float = 0.0
var raid_depth_m: int = 0
var raid_depth_tier := 1
var context_prompt: String = ""


func _ready() -> void:
	layer = 15
	call_deferred("_ensure_hud")
	GameState.state_changed.connect(refresh_hud)
	GameState.backpack.changed.connect(refresh_hud)
	GameState.rig_inv.changed.connect(refresh_hud)
	refresh_hud()


func _exit_tree() -> void:
	if GameState.state_changed.is_connected(refresh_hud):
		GameState.state_changed.disconnect(refresh_hud)
	if GameState.backpack.changed.is_connected(refresh_hud):
		GameState.backpack.changed.disconnect(refresh_hud)
	if GameState.rig_inv.changed.is_connected(refresh_hud):
		GameState.rig_inv.changed.disconnect(refresh_hud)


func _ensure_hud() -> void:
	if _hp_bar == null:
		_build_hud()
		refresh_hud()


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-Left Status Panel
	var top_left := PanelContainer.new()
	top_left.position = Vector2(8, 6)
	top_left.custom_minimum_size = Vector2(316, 56)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left)
	if is_raid_mode:
		top_left.custom_minimum_size = Vector2.ZERO
		top_left.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		top_left.offset_right = -106
		top_left.offset_left = -234
		top_left.offset_top = 6
		top_left.offset_bottom = 6
		top_left.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		top_left.add_theme_stylebox_override("panel", _raid_frame(Color("#635a67"), 5))

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 2)
	top_left.add_child(tl_v)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	tl_v.add_child(row1)

	# HP + Stamina stacked bar
	var bars_v := VBoxContainer.new()
	bars_v.add_theme_constant_override("separation", 1)
	row1.add_child(bars_v)

	var hp_bg := ColorRect.new()
	hp_bg.color = Color("#181322")
	hp_bg.custom_minimum_size = Vector2(92, 12)
	bars_v.add_child(hp_bg)

	_hp_bar = ColorRect.new()
	_hp_bar.color = Color("#ba2d42")
	_hp_bar.position = Vector2(1, 1)
	_hp_bar.size = Vector2(90, 10)
	hp_bg.add_child(_hp_bar)

	_hp_lbl = Label.new()
	_hp_lbl.position = Vector2(4, -2)
	hp_bg.add_child(_hp_lbl)

	var st_bg := ColorRect.new()
	st_bg.color = Color("#181322")
	st_bg.custom_minimum_size = Vector2(92, 4)
	bars_v.add_child(st_bg)

	_stam_bar = ColorRect.new()
	_stam_bar.color = Color("#dba948")
	_stam_bar.position = Vector2(1, 1)
	_stam_bar.size = Vector2(90, 2)
	st_bg.add_child(_stam_bar)

	var coin_ic := TextureRect.new()
	coin_ic.texture = load("res://assets/sprites/ui/ui_coin_icon.png") as Texture2D
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_ic.custom_minimum_size = Vector2(13, 13)
	row1.add_child(coin_ic)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_color_override("font_color", Color("#fae078"))
	row1.add_child(_gold_lbl)

	_pact_lbl = Label.new()
	_pact_lbl.add_theme_color_override("font_color", Color("#e85d68"))
	row1.add_child(_pact_lbl)
	if is_raid_mode:
		coin_ic.hide()
		_gold_lbl.hide()
		_pact_lbl.hide()

	_gear_lbl = Label.new()
	_gear_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	tl_v.add_child(_gear_lbl)

	_time_lbl = Label.new()
	_time_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	tl_v.add_child(_time_lbl)
	if is_raid_mode:
		_time_lbl.add_theme_color_override("font_color", Color("#cdc2af"))
		_time_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		_gear_lbl.mouse_filter = Control.MOUSE_FILTER_PASS

	# Top-Right Controls Pill
	var top_right := PanelContainer.new()
	top_right.position = Vector2(342, 6)
	top_right.custom_minimum_size = Vector2(290, 26)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_right)
	top_right.visible = not is_raid_mode

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	top_right.add_child(_hint_lbl)

	# Center Floating Interaction / Extraction Prompt
	_prompt_lbl = Label.new()
	_prompt_lbl.position = Vector2(110, 294)
	_prompt_lbl.custom_minimum_size = Vector2(420, 22)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", Color("#fae078"))
	root.add_child(_prompt_lbl)

	# Bottom-Left 6-Slot Hotbar
	var hb := HBoxContainer.new()
	hb.position = Vector2(8, 6) if is_raid_mode else Vector2(8, 320)
	hb.add_theme_constant_override("separation", 2 if is_raid_mode else 4)
	root.add_child(hb)

	if is_raid_mode:
		_slot_idle = _raid_frame(Color("#625966"), 0)
		_slot_active = _raid_frame(Color("#edc586"), 0)
		_slot_active.border_width_top = 2

	for i in range(6):
		var sp := PanelContainer.new()
		sp.custom_minimum_size = Vector2(54, 34)
		hb.add_child(sp)
		_slot_panels.append(sp)
		if is_raid_mode:
			_build_raid_slot(sp, i)
			continue

		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 3)
		sp.add_child(sh)

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(18, 18)
		sh.add_child(ic)
		_slot_icons.append(ic)

		var sl := Label.new()
		sl.text = str(i + 1)
		sh.add_child(sl)
		_slot_labels.append(sl)


func _raid_frame(border: Color, margin: int) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#201e2be8")
	frame.border_color = border
	frame.set_border_width_all(1)
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(edge, margin)
	return frame


func _build_raid_slot(slot: PanelContainer, index: int) -> void:
	slot.custom_minimum_size = Vector2(31, 31)
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(face)
	var icon := TextureRect.new()
	icon.position = Vector2(6, 4)
	icon.size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(icon)
	_slot_icons.append(icon)
	var key := Label.new()
	key.position = Vector2(2, -1)
	key.text = str(index + 1)
	key.add_theme_constant_override("outline_size", 2)
	face.add_child(key)
	_slot_labels.append(key)
	var count := Label.new()
	count.position = Vector2(0, 16)
	count.size.x = 29
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.add_theme_constant_override("outline_size", 2)
	face.add_child(count)
	_slot_counts.append(count)


func bind_player(p: PlayerSide, raid_mode: bool) -> void:
	if player_ref != null and player_ref.hotbar_changed.is_connected(_on_hotbar_changed):
		player_ref.hotbar_changed.disconnect(_on_hotbar_changed)
	if _hp_bar != null and is_raid_mode != raid_mode:
		var old_root := get_child(0)
		remove_child(old_root)
		old_root.queue_free()
		_hp_bar = null
		_slot_icons.clear()
		_slot_labels.clear()
		_slot_panels.clear()
		_slot_counts.clear()
	player_ref = p
	is_raid_mode = raid_mode
	_ensure_hud()
	if player_ref != null and not player_ref.hotbar_changed.is_connected(_on_hotbar_changed):
		player_ref.hotbar_changed.connect(_on_hotbar_changed)
	refresh_hud()


func _on_hotbar_changed(_idx: int) -> void:
	refresh_hud()


func _process(_delta: float) -> void:
	_update_dynamic_labels()


func _update_dynamic_labels() -> void:
	var max_hp: int = maxi(1, GameState.get_max_hp())
	var cur_hp: int = clampi(GameState.hp, 0, max_hp)
	if _hp_bar != null:
		_hp_bar.size.x = 90.0 * (float(cur_hp) / float(max_hp))
	if _hp_lbl != null:
		_hp_lbl.text = "%d/%d" % [cur_hp, max_hp]
	if _stam_bar != null:
		_stam_bar.size.x = 90.0 * clampf(GameState.stamina / maxf(1.0, GameState.max_stamina), 0.0, 1.0)
	if _prompt_lbl != null:
		_prompt_lbl.text = context_prompt

	if _gear_lbl != null:
		var prot: Dictionary = GameState.get_armor_protection()
		var mag_txt: String = ""
		var wd: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
		var msz: int = int(wd.get("mag_size", 0))
		if msz > 0:
			var aid: String = str(GameState.primary_mag.get("ammo_id", "ammo_lead"))
			var pen_v: int = int(ItemDB.get_item(aid).get("pen_level", 1))
			mag_txt = " | 弹%d/%d(T%d)" % [int(GameState.primary_mag.get("count", 0)), msz, pen_v]
		var st_tags: String = ""
		if GameState.bleeding_time > 0.0: st_tags += " [流血]"
		if GameState.fracture_time > 0.0: st_tags += " [骨折]"
		if GameState.poison_time > 0.0: st_tags += " [中毒]"
		_gear_lbl.text = "甲T%d:%d/%d | %.1f/%.0fkg%s%s" % [
			int(prot["armor_class"]), int(prot["cur_dur"]), int(prot["max_dur"]),
			GameState.get_total_weight_kg(), GameState.get_max_carry_kg(), mag_txt, st_tags
		]

		if is_raid_mode:
			_gear_lbl.tooltip_text = _gear_lbl.text
			_gear_lbl.text = (mag_txt.trim_prefix(" | ") + st_tags).strip_edges()
			_gear_lbl.visible = not _gear_lbl.text.is_empty()

	if _time_lbl != null:
		if is_raid_mode:
			var mins: int = int(maxf(0.0, raid_time_left)) / 60
			var secs: int = int(maxf(0.0, raid_time_left)) % 60
			var layer_nm := "地表" if raid_depth_m == 0 else "浅层矿道"
			if raid_depth_tier == 3:
				layer_nm = "绯红深渊"
			elif raid_depth_tier == 2:
				layer_nm = "幽光洞穴"
			_time_lbl.text = "%dm · 破晓 %02d:%02d" % [raid_depth_m, mins, secs]
			_time_lbl.tooltip_text = "%s · 种子 %d\n%s · %s\n%s\n%s" % [layer_nm, GameState.current_raid_seed, _gold_lbl.text, _pact_lbl.text, _gear_lbl.tooltip_text, _hint_lbl.text]
		else:
			_time_lbl.text = "☀ 第%d月·第%d/10天 (月底结算剩%d天)" % [
				GameState.get_month(), GameState.get_day_in_month(), GameState.get_days_left_in_month()
			]


func refresh_hud() -> void:
	if _gold_lbl == null:
		return
	_gold_lbl.text = "%dG" % GameState.gold
	var gdef: Dictionary = ItemDB.get_girl(GameState.active_partner_id)
	_pact_lbl.text = "♥%s" % str(gdef.get("name", "无"))
	_hint_lbl.text = "[Tab]包 [M]图 [Shift]滚 [R]换弹 [X]切枪 [F]钩" if is_raid_mode else "[Tab]仓库 [M]地图 [B]装修 [E]交互/下井"

	var active_idx: int = player_ref.active_slot if player_ref != null else 0
	var slot_defs: Array[String] = [
		GameState.equipped_weapon,
		GameState.equipped_pickaxe,
		"item_torch",
		"item_platform",
		"item_bomb",
		"pot_heal"
	]
	for i in range(6):
		var did: String = slot_defs[i]
		var d: Dictionary = ItemDB.get_item(did)
		var ip: String = str(d.get("icon", ""))
		if ip != "" and ResourceLoader.exists(ip):
			_slot_icons[i].texture = load(ip) as Texture2D
		if is_raid_mode:
			_slot_counts[i].text = str(GameState.count_carried_item(did)) if i >= 2 else ""
			_slot_panels[i].tooltip_text = "%d · %s" % [i + 1, d.get("name", did)]
			_slot_panels[i].add_theme_stylebox_override("panel", _slot_active if i == active_idx else _slot_idle)
			_slot_labels[i].add_theme_color_override("font_color", Color("#edc586") if i == active_idx else Color("#a99da8"))
			continue
		var suffix: String = ""
		if i >= 2:
			suffix = "×%d" % GameState.count_carried_item(did)
		_slot_labels[i].text = "[%d]%s" % [i + 1, suffix]
		_slot_labels[i].add_theme_color_override("font_color", Color("#fae078") if i == active_idx else Color("#b8aeb2"))
		_slot_panels[i].modulate = Color(1.25, 1.12, 0.92, 1.0) if i == active_idx else Color(0.82, 0.80, 0.88, 0.92)
	_update_dynamic_labels()
