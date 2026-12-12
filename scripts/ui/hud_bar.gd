class_name HudBar
extends CanvasLayer
## 家园状态、矿井生命与破晓倒计时，以及六格装备快捷栏。


var is_raid_mode: bool = false
var player_ref: PlayerSide = null

var _hp_bar: ColorRect = null
var _hp_lbl: Label = null
var _hp_trail: ColorRect
var _previous_hp := -1
var _trail_hold := 0.0
var combat_readout: CombatReadout
var _stam_bar: ColorRect = null
var _gold_box: HBoxContainer = null
var _gold_lbl: Label = null
var _gear_lbl: Label = null
var _ammo_mark: ColorRect
var _estate_marks: HBoxContainer
var _tax_days: Label
var _time_lbl: Label = null
var _pact_lbl: Label = null
var _hint_lbl: Label = null
var _help_panel: PanelContainer
var _hotbar: HBoxContainer
var _condition_row: HBoxContainer
var _condition_icons: Dictionary = {}
var _condition_fills: Dictionary = {}
var _condition_clocks: Dictionary = {}
var _help_open := false
var _prompt_lbl: Label = null
var _prompt_bag: TextureRect
var _prompt_hold: ColorRect
var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _slot_counts: Array[Label] = []
var _slot_marks: Array[ColorRect] = []
var _slot_idle: StyleBoxFlat
var _slot_active: StyleBoxFlat

var raid_time_left: float = 0.0
var raid_depth_m: int = 0
var raid_depth_tier := 1
var context_prompt: String = ""
var context_bag := false
var context_hold := 0.0
var narration: StoryBanner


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
	combat_readout = CombatReadout.new()
	combat_readout.viewer = player_ref
	root.add_child(combat_readout)

	# Top-Left Status Panel
	var top_left := PanelContainer.new()
	root.add_child(top_left)
	top_left.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_left.offset_right = -106 if is_raid_mode else -8
	top_left.offset_left = top_left.offset_right - 128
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

	_hp_trail = ColorRect.new()
	_hp_trail.color = Color("#dfa29b")
	_hp_trail.position = Vector2.ONE
	_hp_trail.size = Vector2(90, 10)
	hp_bg.add_child(_hp_trail)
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

	_gold_box = InventorySkin.money_box(row1, GameState.gold)
	_gold_lbl = Label.new()
	_gold_lbl.visible = false
	row1.add_child(_gold_lbl)

	_pact_lbl = Label.new()
	_pact_lbl.add_theme_color_override("font_color", Color("#e85d68"))
	row1.add_child(_pact_lbl)
	if is_raid_mode:
		_gold_box.hide()
		_pact_lbl.hide()

	_condition_row = HBoxContainer.new()
	_condition_row.add_theme_constant_override("separation", 0)
	tl_v.add_child(_condition_row)
	for mark: StringName in [&"bleed", &"fracture", &"poison", &"slow", &"feather", &"ward", &"phoenix"]:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(14, 15)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		slot.accessibility_name = CombatMarks.GUIDE[mark]
		_condition_row.add_child(slot)
		var badge := InventorySkin.picture(slot, CombatMarks.texture(mark, true), CombatMarks.BADGE_SIZE)
		badge.position = Vector2(2, 1)
		badge.size = CombatMarks.BADGE_SIZE
		var track := ColorRect.new()
		track.color = Color("#302936")
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.position = Vector2(2, 12)
		track.size = Vector2(CombatMarks.BADGE_SIZE.x, 1)
		slot.add_child(track)
		var fill := ColorRect.new()
		fill.color = CombatMarks.PAPER
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.size = track.size
		track.add_child(fill)
		_condition_icons[mark] = slot
		_condition_fills[mark] = fill

	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 3)
	tl_v.add_child(gear_row)
	_ammo_mark = ColorRect.new()
	_ammo_mark.custom_minimum_size = Vector2(4, 5)
	_ammo_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ammo_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_row.add_child(_ammo_mark)
	_gear_lbl = Label.new()
	_gear_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	gear_row.add_child(_gear_lbl)
	_time_lbl = Label.new()
	_time_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	tl_v.add_child(_time_lbl)
	if not is_raid_mode:
		_estate_marks = InventorySkin.row(tl_v,4)
		for mark in [["find_porter_badge","门房来客"],["find_auction_gavel","灰鸦拍卖日"],["find_pay_envelope","教会税期"]]:
			InventorySkin.picture(_estate_marks,InventorySkin.item_icon(mark[0]),Vector2(15,15),mark[1])
		_tax_days = InventorySkin.label(_estate_marks,"",InventorySkin.SILVER)
	if is_raid_mode:
		_time_lbl.add_theme_color_override("font_color", Color("#cdc2af"))
		_time_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		_gear_lbl.mouse_filter = Control.MOUSE_FILTER_PASS

	_help_panel = PanelContainer.new()
	_help_panel.position = Vector2(8, 333)
	_help_panel.add_theme_stylebox_override("panel", _raid_frame(Color("#625966"), 2))
	root.add_child(_help_panel)
	var controls := InventorySkin.row(_help_panel)
	# The whole playfield must accept aim and mining clicks. Esc / Start and F1
	# still open the menu and help without a clickable corner overlay.
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shortcuts := InventorySkin.label(controls, "Esc  ·  F1", InventorySkin.SILVER)
	shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl = InventorySkin.label(controls, "", InventorySkin.SILVER)
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl.visible = _help_open
	_help_panel.visible = true

	# Center Floating Interaction / Extraction Prompt
	_prompt_lbl = Label.new()
	_prompt_lbl.position = Vector2(110, 294 if is_raid_mode else 311)
	_prompt_lbl.custom_minimum_size = Vector2(420, 22)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", Color("#fae078"))
	root.add_child(_prompt_lbl)
	_prompt_bag = InventorySkin.picture(_prompt_lbl,InventorySkin.symbol("bag"),Vector2(12,12))
	_prompt_bag.hide()
	_prompt_hold = ColorRect.new()
	_prompt_hold.color = InventorySkin.GOLD
	_prompt_hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_lbl.add_child(_prompt_hold)
	_prompt_hold.hide()

	# Bottom-Left 6-Slot Hotbar
	_hotbar = HBoxContainer.new()
	_hotbar.position = Vector2(8, 6)
	_hotbar.add_theme_constant_override("separation", 2)
	root.add_child(_hotbar)
	_slot_idle = _raid_frame(Color("#625966"), 0)
	_slot_active = _raid_frame(Color("#edc586"), 0)
	_slot_active.border_width_top = 2
	for i in range(6):
		var slot := PanelContainer.new()
		_hotbar.add_child(slot)
		_slot_panels.append(slot)
		_build_raid_slot(slot, i)


func set_field_controls_visible(shown: bool) -> void:
	_hotbar.visible = shown
	_help_panel.visible = shown


func _toggle_help() -> void:
	_help_open = not _help_open
	_hint_lbl.visible = _help_open
	_help_panel.reset_size()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _help_panel != null and _help_panel.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_toggle_help()
		get_viewport().set_input_as_handled()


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
	if index == 0:
		icon.position = Vector2(1,1)
		icon.size = Vector2(28,28)
		icon.pivot_offset = icon.size / 2
		icon.rotation = -PI/4
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(icon)
	_slot_icons.append(icon)
	var mark := ColorRect.new()
	mark.position = Vector2(11, 2)
	mark.size = Vector2(16, 2)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(mark)
	_slot_marks.append(mark)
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
		_condition_icons.clear()
		_condition_fills.clear()
		_condition_clocks.clear()
		_previous_hp = -1
		_slot_labels.clear()
		_slot_panels.clear()
		_slot_counts.clear()
		_slot_marks.clear()
	player_ref = p
	is_raid_mode = raid_mode
	_ensure_hud()
	combat_readout.viewer = p
	if player_ref != null and not player_ref.hotbar_changed.is_connected(_on_hotbar_changed):
		player_ref.hotbar_changed.connect(_on_hotbar_changed)
	refresh_hud()


func _on_hotbar_changed(_idx: int) -> void:
	refresh_hud()


func _process(delta: float) -> void:
	if _hint_lbl != null and _hint_lbl.visible: _update_control_hint()
	_update_dynamic_labels()
	if _hp_trail != null:
		_trail_hold = maxf(0, _trail_hold - delta)
		if _trail_hold == 0.0:
			_hp_trail.size.x = move_toward(_hp_trail.size.x, _hp_bar.size.x, 100.0 * delta)


func _update_dynamic_labels() -> void:
	var max_hp: int = maxi(1, GameState.get_max_hp())
	var cur_hp: int = clampi(GameState.hp, 0, max_hp)
	if _hp_bar != null:
		var width := 90.0 * cur_hp / max_hp
		if _previous_hp < 0 or cur_hp > _previous_hp:
			_hp_trail.size.x = width
		elif cur_hp < _previous_hp:
			_hp_trail.size.x = maxf(_hp_trail.size.x, _hp_bar.size.x)
			_trail_hold = 0.20
		_hp_bar.size.x = width
		_previous_hp = cur_hp
	if _hp_lbl != null:
		_hp_lbl.text = "%d/%d" % [cur_hp, max_hp]
	if _stam_bar != null:
		var stamina_limit := GameState.get_max_stamina()
		_stam_bar.get_parent().visible = GameState.stamina < stamina_limit - 0.1
		_stam_bar.size.x = 90.0 * clampf(GameState.stamina / maxf(1.0, stamina_limit), 0.0, 1.0)
		var roll_cost := 22.0 * float(GameState.get_accessory_modifiers().roll_stam_mult)
		_stam_bar.color = Color("#df6966") if GameState.stamina < roll_cost else (Color("#f08b51") if GameState.stamina < roll_cost+8 else Color("#dba948"))
	if _prompt_lbl != null:
		_prompt_lbl.text = context_prompt
		_prompt_bag.visible = context_bag
		_prompt_hold.visible = context_hold > 0.0
		if context_bag:
			var font := _prompt_lbl.get_theme_font("font")
			var width := font.get_string_size(context_prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,_prompt_lbl.get_theme_font_size("font_size")).x
			var start := floorf((_prompt_lbl.size.x-width)/2.0)
			_prompt_bag.position = Vector2(start-16,5)
			_prompt_hold.position = Vector2(start,_prompt_lbl.size.y-1)
			_prompt_hold.size = Vector2(floorf(width*context_hold),2)
		var floor_y := 294.0 if is_raid_mode else 311.0
		if not context_prompt.is_empty() and is_instance_valid(narration):
			floor_y = minf(floor_y, narration.visible_top() - _prompt_lbl.size.y - 5.0)
		_prompt_lbl.position.y = floor_y
		_help_panel.position.y = 333
		if _help_open and is_instance_valid(narration):
			var bottom := minf(narration.visible_top(), floor_y if not context_prompt.is_empty() else INF)
			_help_panel.position.y = minf(333, bottom - _help_panel.size.y - 5)

	if _gear_lbl != null:
		var prot: Dictionary = GameState.get_armor_protection()
		var mag_txt: String = ""
		var ammo_detail := ""
		var wd: Dictionary = ItemDB.get_item(GameState.equipped_weapon)
		var gun: ItemInstance = GameState.equip_slots.primary
		var msz := gun.magazine_capacity() if gun != null else 0
		_ammo_mark.visible = is_raid_mode and msz > 0
		if msz > 0:
			var aid: String = str(GameState.primary_mag.get("ammo_id", "ammo_lead"))
			var ammo := ItemDB.get_item(aid)
			_ammo_mark.color = ItemDB.get_item_color(aid)
			var prefix := str({"ammo_arrow":"箭","ammo_bolt":"矢"}.get(aid,""))
			mag_txt = prefix + "%d/%d" % [GameState.loaded_rounds(),msz]
			ammo_detail = "\n%s · %s · 穿甲 %d" % [ammo.get("name", "弹药"), mag_txt, ammo.get("pen_level", 1)]
		var st_tags: String = ""
		if GameState.bleeding_time > 0.0: st_tags += " [流血]"
		if GameState.fracture_time > 0.0: st_tags += " [骨折]"
		if GameState.poison_time > 0.0: st_tags += " [中毒]"
		_gear_lbl.tooltip_text = "防护 %.2f · 耐久 %d/%d · %.1f/%.0f kg%s%s" % [
			float(prot.rating), int(prot["cur_dur"]), int(prot["max_dur"]),
			GameState.get_total_weight_kg(), GameState.get_max_carry_kg(), ammo_detail, st_tags
		]

		_gear_lbl.text = mag_txt if is_raid_mode else ""
		_gear_lbl.visible = not _gear_lbl.text.is_empty()
		_gear_lbl.get_parent().visible = _gear_lbl.visible
		_update_conditions()

	if _time_lbl != null:
		if is_raid_mode:
			var mins: int = int(maxf(0.0, raid_time_left)) / 60
			var secs: int = int(maxf(0.0, raid_time_left)) % 60
			var layer_nm := "地表" if raid_depth_m == 0 else "浅层矿道"
			if raid_depth_tier == 3:
				layer_nm = "绯红深渊"
			elif raid_depth_tier == 2:
				layer_nm = "幽光洞穴"
			_time_lbl.text = "↓%dm · %02d:%02d" % [raid_depth_m, mins, secs]
			_time_lbl.tooltip_text = "%s · 种子 %d\n%s · %s\n%s\n%s" % [layer_nm, GameState.current_raid_seed, _gold_lbl.text, _pact_lbl.text, _gear_lbl.tooltip_text, _hint_lbl.text]
		else:
			_time_lbl.text = "%d月%d日 · 余%d天" % [
				GameState.get_month(), GameState.get_day_in_month(), GameState.get_days_left_in_month()
			]
			if is_instance_valid(_estate_marks):
				var today := GameState.day
				var visit: Dictionary = GameState.business.get("visitor",{})
				_estate_marks.get_child(0).visible = FirstDay.stage() not in ["rescue","reunion","tax","auction","receipt"] and today>=2 and not (int(visit.get("day",0))==today and visit.get("done",false) and int(visit.get("number",1)) >= EstateBusiness.VISITS_PER_DAY)
				_estate_marks.get_child(1).visible = today%3==0 or FirstDay.special_auction()
				_estate_marks.get_child(1).modulate = Color("#c87070") if EstateBusiness.is_overdue() else Color.WHITE
				_estate_marks.get_child(1).tooltip_text = "税账逾期 · 教会暂禁拍卖" if EstateBusiness.is_overdue() else "灰鸦拍卖日"
				var knows_tax := not GameState.seen_ending and FirstDay.stage() not in ["briefing","rescue","reunion"]
				_estate_marks.get_child(2).visible = knows_tax
				_tax_days.visible = knows_tax
				var debt := int(GameState.business.get("arrears", 0))
				var gap := EstateBusiness.funding_gap()
				var days := EstateBusiness.tax_days_left()
				var tint := InventorySkin.SILVER
				if EstateBusiness.is_foreclosed():
					_tax_days.text = "庄园查封"
					tint = InventorySkin.DANGER
				elif debt > 0:
					var grace := maxi(0, int(GameState.business.get("deadline", 0)) - today)
					_tax_days.text = "%s · 欠%s" % ["逾期" if EstateBusiness.is_overdue() else ("%d天宽限" % grace if grace > 0 else "最后宽限日"), GameState.format_money(debt)]
					tint = InventorySkin.DANGER if grace <= 1 else InventorySkin.GOLD
				else:
					var time := "%d天到期" % days if days > 0 else "今日缴税"
					_tax_days.text = time + (" · 差" + GameState.format_money(gap) if gap > 0 else " · 已备足")
					_tax_days.tooltip_text = _tax_days.text
					if not FirstDay.stage().is_empty(): _tax_days.text = time
					if gap > 0 and days <= 10:
						tint = InventorySkin.DANGER if days <= 3 else InventorySkin.GOLD
				_tax_days.add_theme_color_override("font_color", tint)


func _update_conditions() -> void:
	var times := {
		&"bleed": GameState.bleeding_time, &"fracture": GameState.fracture_time,
		&"poison": GameState.poison_time, &"feather": GameState.feather_buff_time,
		&"slow": 0.0, &"ward": 0.0, &"phoenix": 0.0,
	}
	if is_instance_valid(player_ref):
		times[&"slow"] = player_ref.slow_timer
		if player_ref.rescue_mark != &"":
			times[player_ref.rescue_mark] = player_ref._invuln_timer
	var any_active := false
	for mark: StringName in _condition_icons:
		var remaining: float = times[mark]
		var slot: Control = _condition_icons[mark]
		var fraction := CombatMarks.remaining_fraction(_condition_clocks, mark, remaining)
		slot.visible = remaining > 0
		if slot.visible:
			any_active = true
			var fill: ColorRect = _condition_fills[mark]
			fill.size.x = maxi(1, roundi(CombatMarks.BADGE_SIZE.x * fraction))
			slot.tooltip_text = "%s · %d 秒" % [CombatMarks.GUIDE[mark], ceili(remaining)]
			combat_readout.teach(mark)
	_condition_row.visible = any_active


func _update_control_hint() -> void:
	_hint_lbl.text = "Tab 背包　M 地图　K 招式　空格 跳　Shift 翻滚　R 换弹　X 切换　F 钩索" if is_raid_mode else "Tab 仓库    M 地图    B 装修    E 交互"
	if UiFeedback.active_pad >= 0:
		_hint_lbl.text = "A 交互　X 跳　B 翻滚　Y 背包　肩键选工具　扳机攻击　Back 地图" if is_raid_mode else "左摇杆移动　X 跳　A 交互　Y 仓库　Back 地图"
	var raid := get_parent() as AbyssRaidScene
	if is_raid_mode and raid != null and raid.map_overlay != null and raid.can_zoom_mine():
		_hint_lbl.text += "　按右摇杆变焦" if UiFeedback.active_pad >= 0 else "　Z 变焦"


func refresh_hud() -> void:
	if _gold_lbl == null:
		return
	_update_control_hint()
	_gold_lbl.text = GameState.format_money(GameState.gold)
	if _gold_box != null:
		InventorySkin.set_money_box(_gold_box, GameState.gold)
	var gdef: Dictionary = ItemDB.get_girl(GameState.active_partner_id)
	_pact_lbl.text = "♥%s" % str(gdef.get("name", "无"))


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
		_slot_icons[i].texture = InventorySkin.item_icon(did) if not ip.is_empty() else null
		_slot_marks[i].visible = not d.is_empty()
		var wielded: ItemInstance = GameState.equip_slots.primary
		_slot_marks[i].color = ItemDB.get_rarity_info(wielded.display_grade()).color if i == 0 and wielded != null else ItemDB.get_item_color(did)
		_slot_counts[i].text = str(GameState.count_carried_item(did)) if i >= 2 else ""
		_slot_panels[i].tooltip_text = "%d · %s" % [i + 1, d.get("name", "徒手" if i == 0 else did)]
		_slot_panels[i].add_theme_stylebox_override("panel", _slot_active if i == active_idx else _slot_idle)
		_slot_labels[i].add_theme_color_override("font_color", Color("#edc586") if i == active_idx else Color("#a99da8"))
	_update_dynamic_labels()
