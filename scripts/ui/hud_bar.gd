class_name HudBar
extends CanvasLayer

const Ledger := preload("res://scripts/ui/style_c.gd")
## 家园状态、矿井生命与破晓倒计时，以及六格装备快捷栏。


const Gauges := preload("res://scripts/ui/field_gauges.gd")
const ExitMeter := preload("res://scripts/ui/raid_exit_meter.gd")

var is_raid_mode: bool = false
var player_ref: PlayerSide = null

var _vitals: PanelContainer
var _route_clock: PanelContainer
var _travel: HBoxContainer
var _protection: Label
var _burden: Label
var _quiet_field := false # Combat suppresses routine reminders, never survival data.
var _rest_timer := 0.0
var _rest_blend := 0.0
const REST_DELAY := 3.0
var _bag_open := false
var _trail_panel: PanelContainer
var _trail_label: Label
var _trail_wait := 0.0
var journal_in_reach := false
var district_note := ""
var journal_site := Vector2.INF
var _trail_direction := Vector2.ZERO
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
var _loaded := -1
var _capacity := -1
var _ammo_track: Control
var _ammo_icon: TextureRect
var _roll_step := 0.0
var _ticks: Control
var _depth: Label
var _danger := -1
var _estate_marks: HBoxContainer
var _visitor_mark: TextureRect
var _auction_mark: TextureRect
var _bill_mark: TextureRect
var _tax_days: Label
var _tax_meter: ProgressBar
var _last_wallet := -1
var _gap_seconds := 0.0
var _time_lbl: Label = null
var _pact_lbl: Label = null
var _hint_lbl: Label = null
var _shutter: TextureRect
var _lamp_bind: Label
var _help_panel: PanelContainer
var _shortcuts: Label
var _hotbar: HBoxContainer
var _condition_row: HBoxContainer
var _condition_icons: Dictionary = {}
var _condition_fills: Dictionary = {}
var _condition_clocks: Dictionary = {}
var _help_open := false
var _prompt_lbl: Label = null
var _prompt_bag: TextureRect
var _prompt_hold: ColorRect
var exit_meter: ExitMeter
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


var _carriers: Array[GridInventory] = []


func _bind_carriers() -> void:
	for grid in _carriers:
		if grid.changed.is_connected(refresh_hud): grid.changed.disconnect(refresh_hud)
	_carriers.clear()
	if not is_inside_tree(): return
	_carriers.assign([GameState.backpack,GameState.rig_inv])
	for grid in _carriers: grid.changed.connect(refresh_hud)


func _ready() -> void:
	layer = 15
	call_deferred("_ensure_hud")
	GameState.state_changed.connect(refresh_hud)
	GameState.carrier_replaced.connect(_bind_carriers)
	_bind_carriers()
	refresh_hud()


func _exit_tree() -> void:
	if GameState.state_changed.is_connected(refresh_hud):
		GameState.state_changed.disconnect(refresh_hud)
	if GameState.carrier_replaced.is_connected(_bind_carriers): GameState.carrier_replaced.disconnect(_bind_carriers)
	for grid in _carriers:
		if grid.changed.is_connected(refresh_hud): grid.changed.disconnect(refresh_hud)
	_carriers.clear()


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
	combat_readout.incoming_hit.connect(_signal_hit)

	# In the mine, leave the top centre clear for the boss strip.
	var top_left := PanelContainer.new()
	_vitals = top_left
	root.add_child(top_left)
	top_left.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if is_raid_mode else Control.PRESET_TOP_RIGHT)
	top_left.offset_right = 136 if is_raid_mode else -8
	top_left.offset_left = top_left.offset_right - 128
	top_left.offset_top = 6
	top_left.offset_bottom = 6
	top_left.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_left.add_theme_stylebox_override("panel",InventorySkin.Chrome.panel(7,5,true,Color("#181a29e8")))

	if is_raid_mode:
		Ledger.field_panel(top_left,7,5)
		top_left.minimum_size_changed.connect(top_left.reset_size)
		top_left.grow_horizontal = Control.GROW_DIRECTION_END
	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 2)
	top_left.add_child(tl_v)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	tl_v.add_child(row1)

	var crest := InventorySkin.picture(row1,Gauges.icon(true),Vector2(15,13))
	crest.size_flags_vertical=Control.SIZE_SHRINK_CENTER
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
	Gauges.enamel(_hp_bar)
	_hp_lbl.position = Vector2(0,0)
	_hp_lbl.size.x=92
	_hp_lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.add_theme_constant_override("outline_size",2)
	_hp_lbl.add_theme_color_override("font_outline_color",Color("#361827"))
	hp_bg.add_child(_hp_lbl)

	var st_bg := ColorRect.new()
	st_bg.color = Color("#181322")
	st_bg.custom_minimum_size = Vector2(92, 5)
	bars_v.add_child(st_bg)

	_stam_bar = ColorRect.new()
	_stam_bar.color = Color("#dba948")
	_stam_bar.position = Vector2(1, 1)
	_stam_bar.size = Vector2(90, 3)
	st_bg.add_child(_stam_bar)
	Gauges.enamel(_stam_bar)
	_ticks=Control.new()
	_ticks.mouse_filter=Control.MOUSE_FILTER_IGNORE
	st_bg.add_child(_ticks)
	_ticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ticks.draw.connect(func(): Gauges.stamina_ticks(_ticks,_roll_step))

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
	_ammo_icon=InventorySkin.picture(gear_row,null,Vector2(13,13))
	_ammo_icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_gear_lbl = Label.new()
	_gear_lbl.add_theme_color_override("font_color", Color("#ded5d8"))
	gear_row.add_child(_gear_lbl)
	_ammo_track=Control.new()
	_ammo_track.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_ammo_track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gear_row.add_child(_ammo_track)
	_ammo_track.draw.connect(func(): Gauges.rounds(_ammo_track,_loaded,_capacity,InventorySkin.GOLD))
	_loaded=-1
	_capacity=-1
	_danger=-1
	_time_lbl = Label.new()
	_time_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	if is_raid_mode:
		var carry := InventorySkin.row(tl_v,3)
		InventorySkin.picture(carry,InventorySkin.symbol("armor"),Vector2(12,12))
		_protection = InventorySkin.label(carry,"",InventorySkin.PAPER)
		_protection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.picture(carry,InventorySkin.symbol("scale"),Vector2(12,12))
		_burden = InventorySkin.label(carry,"",InventorySkin.PAPER)
		_route_clock = PanelContainer.new()
		root.add_child(_route_clock)
		Ledger.field_panel(_route_clock,6,5)
		_route_clock.position = Vector2(410,6)
		_route_clock.custom_minimum_size.x = 122
		_route_clock.minimum_size_changed.connect(_route_clock.reset_size)
		_route_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var itinerary := InventorySkin.column(_route_clock,2)
		var travel := InventorySkin.row(itinerary,4)
		_travel = travel
		_gold_lbl.reparent(itinerary,false)
		_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_gold_lbl.show()
		InventorySkin.picture(travel,InventorySkin.symbol("pickaxe"),Vector2(12,12))
		_depth=InventorySkin.label(travel,"")
		_depth.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		InventorySkin.menu_caption(_depth)
		InventorySkin.picture(travel,Gauges.icon(false),Vector2(10,10)).size_flags_vertical=Control.SIZE_SHRINK_CENTER
		InventorySkin.menu_caption(_time_lbl)
		InventorySkin.menu_caption(_gear_lbl)
		travel.add_child(_time_lbl)
	else:
		_estate_marks = InventorySkin.row(tl_v,4)
		_estate_marks.add_child(_time_lbl)
		_visitor_mark=InventorySkin.picture(_estate_marks,InventorySkin.item_icon("find_porter_badge"),Vector2(15,15),"回收小屋来客")
		_auction_mark=InventorySkin.picture(_estate_marks,InventorySkin.item_icon("find_auction_gavel"),Vector2(15,15),"灰鸦拍卖日")
		_bill_mark=InventorySkin.picture(_estate_marks,InventorySkin.item_icon("find_pay_envelope"),Vector2(15,15),"教会税期")
		_tax_days = InventorySkin.label(_estate_marks,"",InventorySkin.SILVER)
		_tax_days.mouse_filter=Control.MOUSE_FILTER_PASS
		_tax_meter=preload("res://scripts/ui/gear_ui.gd").meter(tl_v,Color.WHITE,4)
	if is_raid_mode:
		tl_v.move_child(gear_row,-1)
		tl_v.move_child(_condition_row,-1)
		_time_lbl.add_theme_color_override("font_color", Color("#cdc2af"))
		_time_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		_gear_lbl.mouse_filter = Control.MOUSE_FILTER_PASS

	_help_panel = PanelContainer.new()
	_help_panel.position = Vector2(8, 333)
	_help_panel.add_theme_stylebox_override("panel", InventorySkin.Chrome.panel(6,4,true,Color("#171927df")))
	root.add_child(_help_panel)
	var controls := InventorySkin.row(_help_panel)
	# The whole playfield must accept aim and mining clicks. Esc / Start and F1
	# still open the menu and help without a clickable corner overlay.
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_raid_mode:
		_shutter = InventorySkin.picture(controls,preload("res://assets/sprites/furniture/furn_amber_lamp.png"),Vector2(13,13))
		_shutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lamp_bind = InventorySkin.label(controls,"L",InventorySkin.GOLD)
		_lamp_bind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcuts = InventorySkin.label(controls, "", InventorySkin.SILVER)
	_shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFeedback.input_family_changed.connect(_device_legend)
	_device_legend(UiFeedback.active_pad >= 0)
	_hint_lbl = InventorySkin.label(controls, "", InventorySkin.SILVER)
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl.visible = _help_open
	_help_panel.visible = true

	exit_meter = ExitMeter.new()
	root.add_child(exit_meter)
	exit_meter.visibility_changed.connect(func(): combat_readout.set_boarding(exit_meter.visible))
	# Center Floating Interaction / Extraction Prompt
	_prompt_lbl = Label.new()
	_prompt_lbl.position = Vector2(110, 294 if is_raid_mode else 311)
	_prompt_lbl.custom_minimum_size = Vector2(420, 22)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", Color("#fae078"))
	root.add_child(_prompt_lbl)
	var base_px := _prompt_lbl.get_theme_font_size("font_size")
	var resize_prompt := func():
		_prompt_lbl.add_theme_font_size_override("font_size",UiFeedback.reading_size(base_px))
		_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_prompt_lbl.reset_size()
	UiFeedback.reading_changed.connect(resize_prompt)
	resize_prompt.call()
	_prompt_bag = InventorySkin.picture(_prompt_lbl,InventorySkin.symbol("bag"),Vector2(12,12))
	_prompt_bag.hide()
	_prompt_hold = ColorRect.new()
	_prompt_hold.color = InventorySkin.GOLD
	_prompt_hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_lbl.add_child(_prompt_hold)
	_prompt_hold.hide()

	# The objective and trail stack below the live status panel.
	if is_raid_mode:
		_trail_panel=PanelContainer.new()
		_trail_panel.name="JournalTrail"
		add_child(_trail_panel)
		_trail_panel.position=Vector2(8,43)
		_trail_panel.visible=false
		_trail_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_trail_panel.add_theme_stylebox_override("panel",InventorySkin.flat(Color("#131220dc"),InventorySkin.LINE,5,3))
		_trail_label=InventorySkin.label(_trail_panel,"",InventorySkin.GOLD)
		InventorySkin.menu_caption(_trail_label)
		_trail_label.clip_text=true
		_trail_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		_trail_panel.draw.connect(func():
			if _trail_direction==Vector2.ZERO:
				preload("res://scripts/ui/journal_ink.gd").glyph(_trail_panel,Vector2(11,11),"quill",InventorySkin.GOLD)
			else:
				var origin := Vector2(11,11)
				var dir := _trail_direction
				var side := dir.orthogonal()
				for i in range(-4,6):
					var p := origin+dir*i
					_trail_panel.draw_rect(Rect2(p.round(),Vector2(2,2)),InventorySkin.GOLD)
					if i>=1:
						for step in (6-i):
							_trail_panel.draw_rect(Rect2((p+step*side).round(),Vector2(2,2)),InventorySkin.GOLD)
							_trail_panel.draw_rect(Rect2((p-step*side).round(),Vector2(2,2)),InventorySkin.GOLD))
	_hotbar = HBoxContainer.new()
	_hotbar.position = Vector2(222,322) if is_raid_mode else Vector2(8,6)
	_hotbar.add_theme_constant_override("separation", 2)
	root.add_child(_hotbar)
	_slot_idle = _raid_frame(Color("#535467bb"),0)
	_slot_active = _raid_frame(Color("#edc586"), 0)
	_slot_active.border_width_top = 1
	for i in range(6):
		var slot := PanelContainer.new()
		_hotbar.add_child(slot)
		_slot_panels.append(slot)
		slot.draw.connect(func(): Gauges.slot(slot,slot.get_meta("active",false)))
		_build_raid_slot(slot, i)


func set_field_controls_visible(shown: bool, inspecting_bag := false, danger := false) -> void:
	# Keep the raid clock and life meter clear of the right equipment rail.
	if is_raid_mode and is_instance_valid(_vitals):
		_quiet_field = danger
		if _bag_open != inspecting_bag:
			_bag_open = inspecting_bag
			# Keep the same timer and depth alive in the clear space between the two rails.
			var host := _vitals.get_child(0) if inspecting_bag else _route_clock.get_child(0)
			_travel.reparent(host,false)
			host.move_child(_travel,1 if inspecting_bag else 0)
			_route_clock.visible = not inspecting_bag
		# The equipment rail already shows exact HP and the pack owns carry weight.
		# Keep the live bar, debuffs, depth and extraction clock.
		_hp_lbl.visible = not _bag_open
		var x := 256 if inspecting_bag else 8
		if _vitals.position.x != x: _vitals.position.x = x
		_protection.get_parent().visible = not inspecting_bag
		_gold_lbl.visible = shown and not danger
	_hotbar.visible = shown
	if is_instance_valid(_trail_panel): _trail_panel.visible=shown and not _quiet_field and not _trail_label.text.is_empty()
	_help_panel.visible = shown and (not _quiet_field or _help_open)
	if not shown: exit_meter.hide()


func _toggle_help() -> void:
	_help_open = not _help_open
	_help_panel.visible = not _quiet_field or _help_open
	_hint_lbl.visible = _help_open
	_help_panel.reset_size()


func _unhandled_input(event: InputEvent) -> void:
	if is_raid_mode and event.is_pressed() and not event.is_echo(): _rest_timer=0.0
	if visible and _help_panel != null and _hotbar.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_toggle_help()
		get_viewport().set_input_as_handled()


func _raid_frame(border: Color, margin: int) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#121421c9")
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
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_rest_timer = 0.0
	_rest_blend = 0.0
	player_ref = p
	is_raid_mode = raid_mode
	_ensure_hud()
	combat_readout.viewer = p
	if player_ref != null and not player_ref.hotbar_changed.is_connected(_on_hotbar_changed):
		player_ref.hotbar_changed.connect(_on_hotbar_changed)
	refresh_hud()


func mine_hint_top() -> int:
	return ceili(_vitals.get_global_rect().end.y)+4


func stack_mine_hints(top: int) -> void:
	top = maxi(top,mine_hint_top())
	if not is_instance_valid(_trail_panel): return
	_trail_panel.position.y = top
	if _trail_panel.visible: top += ceili(_trail_panel.size.y)+3
	combat_readout.hint_offset = top - 41


func _on_hotbar_changed(_idx: int) -> void:
	_rest_timer=0.0
	_rest_blend=0.0
	refresh_hud()
	_update_field_rest(0.0)


func _update_field_rest(delta: float) -> void:
	if not is_raid_mode or not is_instance_valid(_vitals): return
	var alert := _quiet_field or not _hotbar.visible or _help_open or exit_meter.visible or not context_prompt.is_empty() or raid_time_left<=90.0
	alert = alert or GameState.hp<GameState.get_max_hp() or _condition_row.visible or GameState.stamina<GameState.get_max_stamina()-.1
	alert = alert or (_loaded>=0 and _loaded*4<=_capacity) or GameState.get_encumbrance_tier()>0
	if is_instance_valid(player_ref):
		alert = alert or player_ref.reload_timer>0 or player_ref.roll_timer>0
		alert = alert or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		alert = alert or UiFeedback.pad_axis(JOY_AXIS_TRIGGER_RIGHT)>.4 or UiFeedback.pad_axis(JOY_AXIS_TRIGGER_LEFT)>.4
	_rest_timer = 0.0 if alert else minf(REST_DELAY,_rest_timer+delta)
	# A hit or a menu switch must not wait for a fade. The clock stays at full contrast.
	_rest_blend = 0.0 if alert or AudioManager.reduce_flash else move_toward(_rest_blend,1.0 if _rest_timer>=REST_DELAY else 0.0,delta*2.5)
	_help_panel.modulate.a = 1.0-_rest_blend
	_gold_lbl.modulate.a = 1.0-_rest_blend
	_hotbar.modulate.a = 1.0-.34*_rest_blend
	_vitals.modulate.a = 1.0-.20*_rest_blend


func _process(delta: float) -> void:
	if is_instance_valid(_trail_panel) and visible:
		_trail_wait-=delta
		if _trail_wait<=0:
			_trail_wait=.25
			var note := GameState.Journal.field_note()
			var text := "" if note.is_empty() else "     %s   %d/%d" % note
			if not note.is_empty():
				_trail_label.add_theme_color_override("font_color",InventorySkin.SAFE if note[1]>=note[2] else InventorySkin.GOLD)
			_trail_direction=Vector2.ZERO
			if journal_site.is_finite() and is_instance_valid(player_ref) and not note.is_empty() and note[1]<note[2]:
				var delta_pos := journal_site-player_ref.position
				var depth := roundi(journal_site.y / TileWorld.TILE_SIZE)-AbyssRaidScene.SURFACE_Y
				text="     %s   %d/%d" % [Loc.t("深 %d m") % depth,note[1],note[2]]
				if journal_in_reach:
					text="" # Keep the actual local interaction, not a second key hint.
				elif delta_pos.length()>1:
					_trail_direction=Vector2.RIGHT.rotated(snappedf(delta_pos.angle(),PI/4))
			if not district_note.is_empty():
				text="     "+Loc.t(district_note)
				_trail_direction=Vector2.ZERO
				_trail_label.add_theme_color_override("font_color",InventorySkin.GOLD)
			_trail_label.tooltip_text=str(note[0]) if not note.is_empty() else ""
			if _trail_label.text!=text:
				_trail_label.text=text
				var font := _trail_label.get_theme_font("font")
				var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,_trail_label.get_theme_font_size("font_size")).x
				_trail_label.custom_minimum_size.x=clampf(ceilf(width)+6,64,227)
			_trail_panel.queue_redraw()
			_trail_panel.visible=_hotbar.visible and not _quiet_field and not text.is_empty()
			_trail_panel.reset_size()
	if is_instance_valid(_tax_days):
		if _last_wallet - GameState.gold >= 100: _gap_seconds = 4.0
		_last_wallet = GameState.gold
		if visible: _gap_seconds = maxf(0.0,_gap_seconds-delta)
	if is_instance_valid(_shutter) and is_instance_valid(player_ref):
		var mine := player_ref.tile_world
		var usable := mine!=null and mine.sight!=null and not _help_open
		_shutter.visible = usable
		_lamp_bind.visible = usable
		if usable:
			_lamp_bind.text = "R3" if UiFeedback.active_pad>=0 else "L"
			_shutter.modulate = Color.WHITE if mine.sight.lamp else Color("677086")
			_lamp_bind.modulate = _shutter.modulate
	if _hint_lbl != null and _hint_lbl.visible: _update_control_hint()
	_update_dynamic_labels()
	_update_field_rest(delta)
	if _hp_trail != null:
		_trail_hold = maxf(0, _trail_hold - delta)
		if _trail_hold == 0.0:
			_hp_trail.size.x = move_toward(_hp_trail.size.x, _hp_bar.size.x, 100.0 * delta)


func _update_dynamic_labels() -> void:
	var max_hp: int = maxi(1, GameState.get_max_hp())
	var cur_hp: int = clampi(GameState.hp, 0, max_hp)
	if _hp_bar != null:
		var width := maxf(1.0,roundf(90.0 * cur_hp / max_hp)) if cur_hp>0 else 0.0
		_hp_bar.color=Color("#ef5540") if cur_hp*4<=max_hp else Color("#bc324b")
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
		_stam_bar.get_parent().visible = is_raid_mode or GameState.stamina < stamina_limit - 0.1
		_stam_bar.size.x = floorf(90.0 * clampf(GameState.stamina / maxf(1.0, stamina_limit), 0.0, 1.0))
		var roll_cost := 22.0 * float(GameState.get_accessory_modifiers().roll_stam_mult)
		var step := roll_cost/maxf(1.0,stamina_limit)
		if not is_equal_approx(_roll_step,step):
			_roll_step=step
			_ticks.queue_redraw()
		_stam_bar.color = Color("#df6966") if GameState.stamina < roll_cost else (Color("#f08b51") if GameState.stamina < roll_cost+8 else Color("#dba948"))
	if _prompt_lbl != null:
		_prompt_lbl.visible = not exit_meter.visible
		_prompt_lbl.text = context_prompt
		_prompt_bag.visible = context_bag
		_prompt_hold.visible = context_hold > 0.0
		if context_bag or context_hold>0:
			var font := _prompt_lbl.get_theme_font("font")
			var width := font.get_string_size(Loc.t(context_prompt),HORIZONTAL_ALIGNMENT_LEFT,-1,_prompt_lbl.get_theme_font_size("font_size")).x
			var start := floorf((_prompt_lbl.size.x-width)/2.0)
			_prompt_bag.position = Vector2(start-16,5)
			_prompt_hold.position = Vector2(start,_prompt_lbl.size.y-1)
			_prompt_hold.size = Vector2(floorf(width*context_hold),2)
		var floor_y := 294.0 if is_raid_mode else 311.0
		if is_raid_mode:
			var bottom := minf(360,narration.visible_top()) if is_instance_valid(narration) else 360.0
			if _help_open: bottom = minf(bottom,332)
			_hotbar.position.y = floorf(bottom-_hotbar.size.y-7)
			var height := exit_meter.size.y if exit_meter.visible else _prompt_lbl.size.y
			floor_y = minf(floor_y,_hotbar.position.y-height-4)
		var in_use := exit_meter.visible or not context_prompt.is_empty()
		if in_use and is_instance_valid(narration):
			var height := exit_meter.size.y if exit_meter.visible else _prompt_lbl.size.y
			floor_y = minf(floor_y, narration.visible_top() - height - 5.0)
		_prompt_lbl.position.y = floor_y
		if exit_meter.visible:
			exit_meter.position = Vector2(floorf((get_viewport().get_visible_rect().size.x-exit_meter.size.x)*0.5),floor_y)
		_help_panel.position.y = 333
		if _help_open and is_instance_valid(narration):
			var bottom := minf(narration.visible_top(), floor_y if in_use else INF)
			_help_panel.position.y = minf(333, bottom - _help_panel.size.y - 5)

	if _gear_lbl != null:
		var prot: Dictionary = GameState.get_armor_protection()
		var weight := GameState.get_total_weight_kg()
		var limit := GameState.get_max_carry_kg()
		var mag_txt: String = ""
		var ammo_detail := ""
		var gun: ItemInstance = GameState.equip_slots.primary
		var msz := gun.magazine_capacity() if gun != null else 0
		_ammo_mark.visible = is_raid_mode and msz > 0
		_ammo_track.visible = msz > 0
		_ammo_icon.visible = msz > 0
		if msz==0:
			# Carry weight already lives beside defence, with its capacity.
			_loaded = -1
		else:
			var aid: String = str(GameState.primary_mag.get("ammo_id", "ammo_lead"))
			var ammo := ItemDB.get_item(aid)
			_ammo_mark.color = ItemDB.get_item_color(aid)
			_ammo_icon.texture = InventorySkin.item_icon(aid)
			var amount := GameState.loaded_rounds()
			if amount!=_loaded or msz!=_capacity:
				_loaded=amount
				_capacity=msz
				_ammo_track.queue_redraw()
				_gear_lbl.add_theme_color_override("font_color",InventorySkin.DANGER if amount==0 else (InventorySkin.GOLD if amount*4<=msz else InventorySkin.PAPER))
			var prefix := str({"ammo_arrow":"箭","ammo_bolt":"矢"}.get(aid,""))
			mag_txt = prefix + "%d/%d" % [GameState.loaded_rounds(),msz]
			ammo_detail = "\n%s · %s · 穿甲 %d" % [ammo.get("name", "弹药"), mag_txt, int(gun.combat_definition().get("pen_level",1))+gun.ammo_penetration_bonus(ammo)]
		var st_tags: String = ""
		if GameState.bleeding_time > 0.0: st_tags += " [流血]"
		if GameState.fracture_time > 0.0: st_tags += " [骨折]"
		if GameState.poison_time > 0.0: st_tags += " [中毒]"
		_gear_lbl.tooltip_text = "防护 %.2f · 耐久 %d/%d · %.1f/%.0f kg%s%s" % [
			float(prot.rating), int(prot["cur_dur"]), int(prot["max_dur"]),
			weight, limit, ammo_detail, st_tags
		]

		_gear_lbl.text = mag_txt if is_raid_mode else ""
		_gear_lbl.visible = not _gear_lbl.text.is_empty()
		var overloaded := weight >= limit
		if is_raid_mode:
			_protection.text = "%.2f"%float(prot.rating)
			_burden.text = "%.1f/%.0f kg"%[weight,limit]
			var ink := InventorySkin.DANGER if overloaded else InventorySkin.PAPER
			if _burden.get_theme_color("font_color")!=ink:
				_burden.add_theme_color_override("font_color",ink)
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
			_depth.text="%dm"%raid_depth_m
			_time_lbl.text = "%02d:%02d" % [mins,secs]
			var danger := 2 if raid_time_left<=30.0 else (1 if raid_time_left<=90.0 else 0)
			if danger!=_danger:
				_danger=danger
				_time_lbl.add_theme_color_override("font_color",[InventorySkin.PAPER,InventorySkin.GOLD,InventorySkin.DANGER][danger])
			_time_lbl.tooltip_text = "%s · 种子 %d\n%s · %s\n%s\n%s" % [layer_nm, GameState.current_raid_seed, _gold_lbl.text, _pact_lbl.text, _gear_lbl.tooltip_text, _hint_lbl.text]
		else:
			_time_lbl.text = "第 %d 天" % GameState.day
			_time_lbl.tooltip_text = "本轮来访 · 第 %d/10 天" % GameState.get_day_in_month()
			if is_instance_valid(_estate_marks):
				var today := GameState.day
				var visit: Dictionary = GameState.business.get("visitor",{})
				_visitor_mark.visible = FirstDay.stage() not in ["rescue","reunion","tax","auction","receipt"] and today>=2 and not (int(visit.get("day",0))==today and EstateBusiness.gatehouse_closed(visit))
				_auction_mark.visible = today%3==0 or FirstDay.special_auction()
				_auction_mark.modulate = Color("#c87070") if EstateBusiness.is_overdue() else Color.WHITE
				_auction_mark.tooltip_text = "税账逾期 · 教会暂禁拍卖" if EstateBusiness.is_overdue() else "灰鸦拍卖日"
				var knows_tax := not GameState.seen_ending and FirstDay.stage() not in ["briefing","rescue","reunion"]
				_bill_mark.visible = knows_tax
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
					var time := "税期 %d天" % days if days > 0 else "今日缴税"
					_tax_days.text = time + (" · 尚缺 %s" % GameState.format_money(gap) if gap > 0 else " · 已备足")
					_tax_days.tooltip_text = _tax_days.text
					if days > 3 and _gap_seconds <= 0.0: _tax_days.text = time
					if gap > 0 and days <= 10:
						tint = InventorySkin.DANGER if days <= 3 else InventorySkin.GOLD
				if debt>0 or EstateBusiness.is_foreclosed(): _tax_days.tooltip_text = _tax_days.text
				_tax_days.add_theme_color_override("font_color",tint)
				_tax_meter.visible=knows_tax
				var bill := maxi(1,EstateBusiness.current_tax_target())
				_tax_meter.max_value=bill
				_tax_meter.value=mini(GameState.gold,bill)
				_tax_meter.modulate=InventorySkin.Chrome.MINT if gap==0 else (InventorySkin.Chrome.LOSS if days<=3 or debt>0 else InventorySkin.Chrome.GOLD)
				_tax_days.tooltip_text+="\n"+Loc.t("现金")+"  "+GameState.format_money(GameState.gold)+"  /  "+GameState.format_money(bill)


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


func _device_legend(pad: bool) -> void:
	_rest_timer=0.0
	_shortcuts.text = "Start  ·  Back" if pad else "Esc  ·  F1"
	_help_panel.reset_size()


func _update_control_hint() -> void:
	_hint_lbl.text = "Tab 背包　M 地图　K 招式　空格 跳　Shift 翻滚　R 换弹　X 切换　F 钩索" if is_raid_mode else "Tab 仓库    M 地图    B 装修    E 交互"
	if UiFeedback.active_pad >= 0:
		_hint_lbl.text = "A 交互　X 跳　B 翻滚　Y 背包　肩键选工具　扳机攻击　Back 地图" if is_raid_mode else "左摇杆移动　X 跳　A 交互　Y 仓库　Back 地图"


func _set_weapon_icon(id: String) -> void:
	var icon := _slot_icons[0]
	var art := InventorySkin.item_preview(id) if not id.is_empty() else null
	if icon.texture == art: return
	icon.texture = art
	if art == null: return
	# Each inspection plate is already cropped. Fit the rotated bounds to the
	# space under the quality stripe. Shields and square icons stay upright.
	var dims := art.get_size()
	var aspect := minf(dims.x,dims.y) / maxf(dims.x,dims.y)
	var diagonal := aspect < 0.55
	var edge := floorf(24.0 * sqrt(2.0) / (1.0+aspect)) if diagonal else 23.0
	icon.size = Vector2.ONE * edge
	icon.pivot_offset = icon.size * 0.5
	icon.position = (Vector2(15,16) - icon.pivot_offset).round()
	icon.rotation = (-PI/4 if dims.x >= dims.y else PI/4) if diagonal else 0.0
	icon.self_modulate = Color(1.15,1.15,1.15)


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
		if i == 0: _set_weapon_icon(did)
		else: _slot_icons[i].texture = InventorySkin.item_icon(did) if not ip.is_empty() else null
		_slot_marks[i].visible = not d.is_empty()
		var wielded: ItemInstance = GameState.equip_slots.primary
		_slot_marks[i].color = ItemDB.get_rarity_info(wielded.display_grade()).color if i == 0 and wielded != null else ItemDB.get_item_color(did)
		var quantity := GameState.count_carried_item(did) if i>=2 else 1
		_slot_counts[i].text = str(quantity) if i>=2 else ""
		_slot_counts[i].add_theme_color_override("font_color",InventorySkin.DANGER if quantity<=0 else InventorySkin.PAPER)
		if i>=2: _slot_icons[i].self_modulate=Color.WHITE if quantity>0 else Color("#9392a6ad")
		_slot_panels[i].set_meta("active",i==active_idx)
		_slot_panels[i].queue_redraw()
		_slot_panels[i].tooltip_text = "%d · %s" % [i + 1, d.get("name", "徒手" if i == 0 else did)]
		_slot_panels[i].add_theme_stylebox_override("panel", _slot_active if i == active_idx else _slot_idle)
		_slot_labels[i].add_theme_color_override("font_color", Color("#edc586") if i == active_idx else Color("#a99da8"))
	_update_dynamic_labels()


func _signal_hit(incoming: Vector2) -> void:
	if not is_instance_valid(_hp_bar) or incoming.is_zero_approx(): return
	var rail:=_hp_bar.get_parent() as Control
	var old:=rail.get_node_or_null("Bearing")
	if old: old.queue_free()
	var trace:=Control.new()
	trace.name="Bearing"
	trace.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rail.add_child(trace)
	trace.position=(rail.size*.5+incoming*Vector2(45,6)).round()
	trace.draw.connect(func():
		for i in 4:
			var at:=(incoming*(4-i)).round()
			trace.draw_line(at-incoming.orthogonal()*i,at+incoming.orthogonal()*i,Color("#ffb2a4"),2))
	var tween:=trace.create_tween()
	tween.tween_interval(.18)
	tween.tween_property(trace,"modulate:a",0.,.24)
	tween.tween_callback(trace.queue_free)
