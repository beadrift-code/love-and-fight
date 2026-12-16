class_name StoryCutsceneModal
extends CanvasLayer
## 暗黑哥特过场演出弹窗（开场序幕 / 下矿过渡 / 遗书精读 / 三线结局终幕）

signal finished

const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
var _rose: TextureRect
var _letter: TextureRect
var _standard: StyleBox
var _panel: PanelContainer
var _accounts := GridContainer.new()
var _skip_btn := Button.new()
var _dialogue_skip := Button.new()
var _content_row := HBoxContainer.new()
var _dimmer: ColorRect
var _title_lbl: Label = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _aside := Label.new()
var _reading := ScrollContainer.new()
var _hint_lbl: Label = null
var _next_btn: Button = null
var _portrait_rect: TextureRect = null
var _portrait_atlas: AtlasTexture = null

var _steps: Array[Dictionary] = []
var _idx: int = 0
var _on_done: Callable = Callable()


func _ready() -> void:
	layer = 45
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	_dimmer = ColorRect.new()
	var dimmer := _dimmer
	dimmer.color = Color(0.03, 0.025, 0.05, 0.84)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -265
	panel.offset_right = 265
	panel.offset_top = -115
	panel.offset_bottom = 115
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.13, 0.97)
	sb.border_color = Color("#7d648c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 10
	_standard = sb
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var top_bar := HBoxContainer.new()
	vb.add_child(top_bar)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_color_override("font_color", Color("#c4a8ae"))
	_title_lbl.add_theme_font_size_override("font_size", 9)
	top_bar.add_child(_title_lbl)

	var skip_btn := _skip_btn
	skip_btn.text = "跳过 [Esc]"
	skip_btn.pressed.connect(_finish_now)
	top_bar.add_child(skip_btn)
	_dialogue_skip.text = skip_btn.text
	_dialogue_skip.flat = true
	_dialogue_skip.modulate.a = .78
	_dialogue_skip.pressed.connect(_finish_now)
	root.add_child(_dialogue_skip)
	_dialogue_skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_dialogue_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_dialogue_skip.position += Vector2(-12,10)

	var content_row := _content_row
	content_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_row.add_theme_constant_override("separation", 12)
	vb.add_child(content_row)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_atlas = AtlasTexture.new()
	_portrait_rect.texture = _portrait_atlas
	_portrait_rect.visible = false
	content_row.add_child(_portrait_rect)

	var text_vb := VBoxContainer.new()
	text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_vb.add_theme_constant_override("separation", 6)
	content_row.add_child(text_vb)

	var name_row := InventorySkin.row(text_vb,5)
	_rose = InventorySkin.picture(name_row,InventorySkin.item_icon("acc_rose_brooch"),Vector2(15,15))
	_letter = InventorySkin.picture(name_row,InventorySkin.item_icon("find_pay_envelope"),Vector2(15,15))
	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 11)
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 9)
	_body_lbl.add_theme_color_override("font_color", Color("#eee6ec"))
	_reading.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reading.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_vb.add_child(_reading)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.add_child(lines)
	lines.add_child(_body_lbl)
	_aside.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aside.add_theme_color_override("font_color",Color("#d5bcc2"))
	lines.add_child(_aside)

	_accounts.columns = 2
	_accounts.add_theme_constant_override("h_separation", 12)
	_accounts.add_theme_constant_override("v_separation", 7)
	vb.add_child(_accounts)

	var footer := HBoxContainer.new()
	vb.add_child(footer)

	_hint_lbl = Label.new()
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.add_theme_color_override("font_color", Color("#9a8b9e"))
	_hint_lbl.add_theme_font_size_override("font_size", 8)
	footer.add_child(_hint_lbl)

	_next_btn = Button.new()
	_next_btn.text = "继续 [Space]"
	_next_btn.pressed.connect(_advance)
	InventorySkin.Chrome.key(_next_btn,true)
	footer.add_child(_next_btn)


func play_sequence(title: String, steps: Array[Dictionary], on_done: Callable = Callable()) -> void:
	if steps.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_title_lbl.text = title
	_steps = steps.duplicate(true)
	_idx = 0
	_on_done = on_done
	visible = true
	_render_step()


func _render_step() -> void:
	if _idx >= _steps.size():
		_finish_now()
		return
	var st: Dictionary = _steps[_idx]
	var dialogue: bool = st.get("format","") == "dialogue"
	var letter: bool = st.get("format","") == "letter"
	var accounts: bool = st.get("format","") == "accounts"
	var opening := dialogue and FirstDay.stage() == "briefing"
	var first_line := opening and _idx == 0 and _steps.size() > 1
	_dialogue_skip.visible = opening
	_title_lbl.get_parent().visible = not opening
	_skip_btn.visible = not accounts
	_panel.accessibility_name = str(st.get("title",_title_lbl.text))
	_content_row.visible = not accounts
	_accounts.visible = accounts
	var half_width := 173 if accounts else 265
	if opening: half_width = 218 + 20*UiFeedback.reading_level
	_panel.offset_left = -half_width
	_panel.offset_right = half_width
	var campaign: bool = accounts or st.get("speaker") == "庄园管家" or letter or FirstDay.stage() in ["briefing","reunion","tax"]
	_rose.visible = st.get("rose",false) or first_line
	_letter.visible = letter
	_panel.add_theme_stylebox_override("panel",CounterSkin.frame(CounterSkin.OAK,14,9) if campaign else _standard)
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.offset_top = (8 if letter else (33 if dialogue else -115)) - 20*UiFeedback.reading_level
	if opening: _panel.offset_top = 51 - 22*UiFeedback.reading_level
	_panel.offset_bottom = 170 if letter else (163 if dialogue else 115)
	_dimmer.color.a = 0.16 if letter else (0.32 if dialogue else 0.84)
	var reply := bool(st.get("reply",false))
	_content_row.move_child(_portrait_rect,1 if reply else 0)
	_portrait_rect.flip_h = reply
	_portrait_rect.custom_minimum_size = Vector2(96,96) if letter else (Vector2(64,64) if dialogue else Vector2(78,98))
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if reply else HORIZONTAL_ALIGNMENT_LEFT
	_body_lbl.horizontal_alignment = _speaker_lbl.horizontal_alignment
	_aside.horizontal_alignment = _speaker_lbl.horizontal_alignment
	_body_lbl.add_theme_font_size_override("font_size", UiFeedback.reading_size(13 if opening else (12 if campaign else 9)))
	_title_lbl.text = str(st.get("title", _title_lbl.text))
	_speaker_lbl.text = str(st.get("speaker", ""))
	_speaker_lbl.add_theme_color_override("font_color", Color(str(st.get("color", "#edc586"))))
	_body_lbl.text = str(st.get("text", ""))
	_reading.scroll_vertical = 0
	_aside.hide()
	if st.get("rose",false):
		var lines := Loc.t(_body_lbl.text).split("\n",false,1)
		if lines.size()==2:
			_body_lbl.text = lines[0]
			_aside.text = lines[1]
			_aside.add_theme_font_size_override("font_size",UiFeedback.reading_size(10))
			_aside.show()
	# Use the pause in the opening line without editing the translated dialogue key.
	var short_line := first_line and Loc.lang in ["zh","zh_tw"] and not reply
	_body_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if short_line else Control.SIZE_FILL
	_body_lbl.custom_minimum_size.x = 0
	if short_line:
		var line := Loc.t(_body_lbl.text)
		var pause := line.rfind("，")
		if pause > 0:
			var px := _body_lbl.get_theme_font_size("font_size")
			var width := _body_lbl.get_theme_font("font").get_string_size(line.left(pause+1),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			_body_lbl.custom_minimum_size.x = minf(ceilf(width)+1,2*half_width-108)
	var ppath: String = str(st.get("portrait", ""))
	if ppath != "" and ResourceLoader.exists(ppath):
		_portrait_atlas.atlas = load(ppath) as Texture2D
		var cell := _portrait_atlas.atlas.get_height()
		_portrait_atlas.region = st.get("portrait_region",Rect2(0,0,cell,cell) if st.get("square",false) else Rect2(0,0,128,160))
		_portrait_atlas.filter_clip = true
		_portrait_rect.show()
		preload("res://scripts/ui/style_c.gd").settle(_portrait_rect)
	else:
		_portrait_rect.hide()
	var is_last: bool = (_idx >= _steps.size() - 1)
	_hint_lbl.text = "" if opening else "%d / %d" % [_idx + 1, _steps.size()]
	var action := "继续" if not is_last else "启程"
	_hint_lbl.add_theme_font_size_override("font_size", 10 if accounts else 8)
	_title_lbl.add_theme_font_size_override("font_size", 14 if accounts else 9)
	if accounts:
		_panel.offset_top = -81
		_panel.offset_bottom = 81
		_dimmer.color.a = 0.57
		for child in _accounts.get_children():
			_accounts.remove_child(child)
			child.queue_free()
		var ordered: Array=st.figures.duplicate()
		ordered.push_front(ordered.pop_back())
		for row in ordered:
			var last: bool = row == st.figures.back()
			var ink := (Color("#ff9585") if st.shortfall else Color("#96e6b0")) if last else CounterSkin.CREAM
			var field := CounterSkin.label(_accounts,row[0],ink)
			field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var amount := InventorySkin.money_box(_accounts,int(row[1]))
			amount.size_flags_horizontal=Control.SIZE_SHRINK_END
			if last:
				field.add_theme_font_size_override("font_size",12)
				UiFeedback.mark_result(amount,not st.shortfall)
		_hint_lbl.text = str(st.speaker)
		_accounts.accessibility_name = str(st.text)
	_next_btn.add_theme_font_size_override("font_size",mini(13,UiFeedback.reading_size(10)))
	_next_btn.text = str(st.get("next",action)) + ("  [A]" if UiFeedback.active_pad >= 0 else "  [E]")
	if visible and _next_btn.is_visible_in_tree():
		_next_btn.grab_focus()


func _advance() -> void:
	if FirstDay.stage() in ["briefing","reunion","tax"]:
		if _idx + 1 < _steps.size(): AudioManager.play_sfx("sfx_page",-11.0,0.04,120)
	else:
		AudioManager.play_sfx("sfx_rummage", -8.0, 0.12)
	_idx += 1
	_render_step()


func _finish_now() -> void:
	# Skipping dialogue still presents the ledger before the first-day checkpoint.
	if _idx < _steps.size()-1 and _steps.back().get("format","") == "accounts":
		_idx = _steps.size()-1
		_render_step()
		return
	visible = false
	var cb: Callable = _on_done
	_on_done = Callable()
	finished.emit()
	if cb.is_valid():
		cb.call()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadButton and event.is_action_pressed("ui_cancel") and not _accounts.visible:
		_finish_now()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.is_action_pressed("ui_accept"):
		_advance()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			_advance()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and not _accounts.visible:
			_finish_now()
			get_viewport().set_input_as_handled()
