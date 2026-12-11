class_name WeaponTransferPanel
extends ColorRect

signal applied(message: String)

var _source: ItemInstance
var _at_home := false
var _open_loot: GridInventory
var _choices: Array[ItemInstance] = []
var _plan: WeaponPartTransfer
var _picker: OptionButton
var _from_art: TextureRect
var _to_art: TextureRect
var _from_name: Label
var _title: Label
var _from_title: Label
var _from_place: Label
var _to_place: Label
var _parts: HBoxContainer
var _stats: Label
var _ammo: Label
var _notice: Label
var _apply: Button
var _close: Button


func _ready() -> void:
	hide()
	z_index = 8
	color = Color(0.055, 0.046, 0.077, 0.82)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	center.add_child(panel)
	panel.custom_minimum_size.x = 474
	var body := InventorySkin.column(panel, 5)
	var header := InventorySkin.row(body, 5)
	_title = InventorySkin.heading(header, "primary", "配件移装")
	_title.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = InventorySkin.action(header, "×", dismiss)
	_close.tooltip_text = "返回 · Esc"
	_close.accessibility_name = "返回"
	InventorySkin.rule(body)
	var weapons := InventorySkin.row(body, 8)
	_weapon_card(weapons, false)
	InventorySkin.label(weapons, "→", InventorySkin.GOLD)
	_weapon_card(weapons, true)
	_parts = InventorySkin.row(body, 4)
	_stats = InventorySkin.label(body, "", InventorySkin.SAFE)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ammo = InventorySkin.label(body, "", InventorySkin.GOLD)
	_ammo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.rule(body)
	var foot := InventorySkin.row(body)
	_notice = InventorySkin.label(foot, "", InventorySkin.SILVER)
	_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply = InventorySkin.action(foot, "移装", _commit, true)
	_apply.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _weapon_card(parent: Control, receiver: bool) -> void:
	var plate := PanelContainer.new()
	parent.add_child(plate)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.WELL, InventorySkin.LINE, 6, 4))
	var stack := InventorySkin.column(plate, 2)
	var header := InventorySkin.row(stack)
	var title := InventorySkin.label(header, "接收武器" if receiver else "原武器", InventorySkin.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not receiver: _from_title = title
	var place := InventorySkin.label(header, "", InventorySkin.SILVER)
	var art := InventorySkin.picture(stack, null, Vector2(130, 46))
	if receiver:
		_to_art = art
		_to_place = place
		_picker = OptionButton.new()
		stack.add_child(_picker)
		_picker.fit_to_longest_item = false
		_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_picker.accessibility_name = "选择接收配件的武器"
		_picker.add_theme_stylebox_override("normal", InventorySkin.flat(InventorySkin.TILE, InventorySkin.LINE, 5, 2))
		_picker.item_selected.connect(_select)
	else:
		_from_art = art
		_from_place = place
		_from_name = InventorySkin.label(stack, "")
		_from_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func open_for(donor: ItemInstance, include_stash: bool, open_loot: GridInventory = null) -> void:
	_source = donor
	_at_home = include_stash
	_open_loot = open_loot
	var loose := GearCraft.PARTS.has(donor.def_id)
	_title.text = "安装配件" if loose else "配件移装"
	_from_title.text = GearCraft.SLOT_NAMES[GearCraft.PARTS[donor.def_id][1]] if loose else "原武器"
	_from_art.texture = InventorySkin.item_preview(donor.def_id)
	_from_name.text = ItemDB.get_item(donor.def_id).name
	_from_name.add_theme_color_override("font_color", ItemDB.get_rarity_info(donor.display_grade()).color)
	_from_place.text = "当前容器" if _open_loot != null and _open_loot.get_by_uid(donor.uid) == donor else GameState.gear_location(donor)
	_fill_targets()
	show()
	if _picker.disabled: _close.grab_focus()
	else: _picker.grab_focus()


func _fill_targets(preferred_uid := -1) -> void:
	_choices = WeaponPartTransfer.targets(_source, _at_home)
	_picker.clear()
	var initial := 0
	var best := -1
	var offered := WeaponPartTransfer.fittings(_source)
	for i in _choices.size():
		var weapon := _choices[i]
		var def := ItemDB.get_item(weapon.def_id)
		_picker.add_item("%s · %s" % [def.name, GameState.gear_location(weapon)])
		var fits := 0
		for slot in GearCraft.sockets_for(def):
			if offered.has(slot) and not weapon.sockets.has(slot): fits += 1
		if weapon.uid == preferred_uid: fits += 4
		if fits > best:
			best = fits
			initial = i
	_picker.disabled = _choices.is_empty()
	if _choices.is_empty():
		_picker.add_item("没有其他已鉴定武器")
	_picker.select(initial)
	_select(initial)


func _select(index: int) -> void:
	var target: ItemInstance = _choices[index] if index >= 0 and index < _choices.size() else null
	_plan = WeaponPartTransfer.preview(_source, target, _at_home, _open_loot)
	_to_art.texture = InventorySkin.item_preview(target.def_id) if target != null else null
	_to_place.text = GameState.gear_location(target) if target != null else ""
	if target != null:
		_picker.text = ItemDB.get_item(target.def_id).name
		var quality: Color = ItemDB.get_rarity_info(target.display_grade()).color
		for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
			_picker.add_theme_color_override(state, quality)
	for child in _parts.get_children():
		_parts.remove_child(child)
		child.queue_free()
	var loose := GearCraft.PARTS.has(_source.def_id)
	if loose:
		_parts.hide()
	else:
		_parts.show()
		for slot: String in _source.sockets: _part_card(slot)
	_stats.text = _stat_changes(target, _plan.target_after) if not _plan.moving.is_empty() else ""
	_stats.visible = not _stats.text.is_empty()
	_ammo.visible = _plan.surplus > 0
	if _ammo.visible:
		var places := PackedStringArray()
		for entry in _plan.returns: places.append("%s ×%d" % [entry.place, entry.count])
		_ammo.text = "需退弹　%s ×%d" % [ItemDB.get_item(_plan.ammo_id).name, _plan.surplus]
		if not places.is_empty():
			_ammo.text += ("　→　" if _plan.problem.is_empty() else "　可收纳　") + "　".join(places)
	_notice.text = _plan.problem
	if loose and not _plan.staying.is_empty():
		var slot: String = _plan.staying.keys()[0]
		_notice.text = "%s · %s" % [GearCraft.SLOT_NAMES[slot], _plan.staying[slot]]
	if _notice.text.is_empty() and not _plan.staying.is_empty(): _notice.text = "%d 件留在原武器" % _plan.staying.size()
	_notice.add_theme_color_override("font_color", InventorySkin.DANGER if not _plan.problem.is_empty() else InventorySkin.SILVER)
	if loose: _apply.text = "安装配件"
	else: _apply.text = "移装 %d 件" % _plan.moving.size() if not _plan.moving.is_empty() else "移装配件"
	_apply.disabled = not _plan.problem.is_empty()


func _part_card(slot: String) -> void:
	var id: String = _source.sockets[slot].def_id
	var def := ItemDB.get_item(id)
	var moving := _plan.moving.has(slot)
	var plate := PanelContainer.new()
	_parts.add_child(plate)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.WELL, InventorySkin.SAFE.darkened(0.4) if moving else InventorySkin.LINE, 4, 3))
	var row := InventorySkin.row(plate, 3)
	InventorySkin.picture(row, InventorySkin.item_preview(id), Vector2(31, 32), def.desc)
	var info := InventorySkin.column(row, 1)
	InventorySkin.label(info, def.name, ItemDB.get_item_color(id))
	var status: String = "可移装" if moving else str(_plan.staying.get(slot, "待选"))
	var label := InventorySkin.label(info, "%s · %s" % [GearCraft.SLOT_NAMES[slot], status], InventorySkin.SAFE if moving else InventorySkin.MUTED)
	label.add_theme_font_size_override("font_size", 9)
	plate.tooltip_text = def.desc
	plate.accessibility_name = "%s · %s" % [def.name, status]


func _stat_changes(before: ItemInstance, after: ItemInstance) -> String:
	var old := before.combat_definition()
	var updated := after.combat_definition()
	var changes := PackedStringArray()
	for spec in [["mag_size","弹仓",0], ["pen_level","穿甲",1], ["proj_speed","弹速",0], ["noise","噪声",52]]:
		var was := roundi(float(old.get(spec[0], spec[2])))
		var now := roundi(float(updated.get(spec[0], spec[2])))
		if was != now: changes.append("%s %d→%d" % [spec[1], was, now])
	var crit := roundi(float(old.get("crit_chance", 0.12)) * 100)
	var new_crit := roundi(float(updated.get("crit_chance", 0.12)) * 100)
	if crit != new_crit: changes.append("暴击 %d%%→%d%%" % [crit, new_crit])
	for key: String in ["speed","poise","recoil","bleed","poison"]:
		var gain := after.bonus(key) - before.bonus(key)
		if gain > 0:
			var wording: String = {"speed":"攻速 +%d%%","poise":"削韧 +%d%%","recoil":"后坐 −%d%%","bleed":"流血 +%d 层","poison":"附毒 %d 秒"}[key]
			changes.append(wording % gain)
	return "接收后　" + "　·　".join(changes)


func _commit() -> void:
	if not is_visible_in_tree() or _apply.disabled: return
	var result := _plan.commit()
	if not result.ok:
		UiFeedback.result(_notice, false, "")
		_fill_targets(_plan.target.uid if _plan.target != null else -1)
		_notice.text = result.msg
		_notice.add_theme_color_override("font_color", InventorySkin.DANGER)
		return
	AudioManager.play_sfx("sfx_fit", -5.0)
	dismiss()
	applied.emit(result.msg)


func dismiss() -> void:
	hide()
	_choices.clear()
	_source = null
	_plan = null
	_open_loot = null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.keycode:
		KEY_I: dismiss()
		KEY_TAB:
			var controls: Array[Button] = [_close]
			if not _picker.disabled: controls.append(_picker)
			if not _apply.disabled: controls.append(_apply)
			var index := controls.find(get_viewport().gui_get_focus_owner())
			controls[posmod(index + (-1 if event.shift_pressed else 1), controls.size())].grab_focus()
		KEY_E, KEY_R, KEY_DELETE: pass
		_: return
	get_viewport().set_input_as_handled()
