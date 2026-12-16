class_name StoryBanner
extends CanvasLayer
## 局内不打断操作的底部叙事字幕条（用于 Boss 演出、契约低语、群系踏入、地精喊话、瘴气警报与遗书发现）

var _panel: PanelContainer = null
var _portrait_rect: TextureRect = null
var _portrait_atlas: AtlasTexture = null
var _speaker_lbl: Label = null
var _text_lbl: Label = null

var _queue: Array[Dictionary] = []
var _deferred := false
var _current := {}
var _timer: float = 0.0
var _active: bool = false
var compact := false
var street:=false


func _ready() -> void:
	layer = 30
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 48
	_panel.offset_right = -48
	_panel.offset_top = -78
	_panel.offset_bottom = -26
	if compact:
		_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_panel.offset_left = -124
		_panel.offset_right = 124
		_panel.offset_top = -32
		_panel.offset_bottom = -8
		_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.12, 0.94)
	sb.border_color = InventorySkin.GILT.darkened(0.18) if compact else Color("#5d4b6e")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_panel.add_theme_stylebox_override("panel", sb)
	if compact:
		_panel.draw.connect(func():
			InventorySkin.corners(_panel, Rect2(Vector2.ZERO, _panel.size).grow(-1), InventorySkin.GILT)
		)
	_panel.visible = false
	root.add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	_panel.add_child(hbox)

	_portrait_rect = TextureRect.new()
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.custom_minimum_size = Vector2(20,24) if compact else Vector2(34,42)
	_portrait_atlas = AtlasTexture.new()
	_portrait_rect.texture = _portrait_atlas
	_portrait_rect.visible = false
	hbox.add_child(_portrait_rect)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hbox.add_child(vb)

	_speaker_lbl = Label.new()
	_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_lbl.add_theme_font_size_override("font_size", 9)
	vb.add_child(_speaker_lbl)

	_text_lbl = Label.new()
	_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if compact: _text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_lbl.add_theme_font_size_override("font_size", 9)
	_text_lbl.add_theme_color_override("font_color", Color("#eae2e8"))
	_text_lbl.add_theme_constant_override("outline_size", 2)
	_text_lbl.add_theme_color_override("font_outline_color", Color("#0d0912"))
	vb.add_child(_text_lbl)
	UiFeedback.reading_changed.connect(_resize_caption)
	_resize_caption()


func _resize_caption() -> void:
	for label in [_speaker_lbl,_text_lbl]:
		label.add_theme_font_size_override("font_size",UiFeedback.reading_size(9))
	if compact:
		_panel.offset_left = -124 - 32*UiFeedback.reading_level
		_panel.offset_right = -_panel.offset_left
		_panel.offset_bottom = -8
		_panel.offset_top = -32 - 8*UiFeedback.reading_level
		if street:
			_panel.anchor_left=0
			_panel.anchor_right=0
			_panel.offset_left=8
			_panel.offset_right=302+32*UiFeedback.reading_level
			_panel.offset_bottom=-37
			_panel.offset_top=-66-8*UiFeedback.reading_level
	else:
		_panel.offset_top = -78 - 14*UiFeedback.reading_level


func defer_routine(blocked: bool) -> void:
	_deferred = blocked
	_panel.visible = _active and (not blocked or _current.get("urgent",false))


func show_line(speaker: String, text: String, color_hex: String = "#edc586", duration: float = 4.6, portrait_path: String = "", urgent: bool = false) -> void:
	if text == "":
		return
	var entry: Dictionary = {
		"speaker": speaker,
		"text": text,
		"color": color_hex,
		"dur": duration,
		"portrait": portrait_path,
		"urgent": urgent,
	}
	if urgent:
		if _active and not _current.urgent and _timer > 0.45:
			_current.dur = maxf(1.5,_timer)
			_queue.push_front(_current)
		_display(entry)
	elif not _active:
		_display(entry)
	else:
		if _queue.size() < 4:
			_queue.append(entry)


func _display(entry: Dictionary) -> void:
	_active = true
	_current = entry
	_timer = float(entry.get("dur", 4.6))
	_speaker_lbl.text = str(entry.get("speaker", ""))
	_speaker_lbl.visible = not _speaker_lbl.text.is_empty()
	_speaker_lbl.add_theme_color_override("font_color", Color(str(entry.get("color", "#edc586"))))
	_text_lbl.text = str(entry.get("text", ""))
	if compact: _text_lbl.add_theme_color_override("font_color", Color(str(entry.get("color", "#edc586"))).lightened(0.32))
	var ppath: String = str(entry.get("portrait", ""))
	if ppath != "" and ResourceLoader.exists(ppath):
		_portrait_atlas.atlas = load(ppath) as Texture2D
		_portrait_atlas.region = Rect2(0.0, 0.0, 128.0, 160.0)
		_portrait_rect.visible = true
	else:
		_portrait_rect.visible = false
	_panel.modulate.a = 1.0
	defer_routine(_deferred)


func visible_top() -> float:
	return _panel.get_global_rect().position.y if _panel != null and _panel.is_visible_in_tree() else INF


func _process(delta: float) -> void:
	if not _active or not visible or not _panel.visible:
		return
	_timer -= delta
	if _timer <= 0.22 and _timer > 0.0:
		_panel.modulate.a = clampf(_timer / 0.22, 0.0, 1.0)
	elif _timer <= 0.0:
		if not _queue.is_empty():
			_display(_queue.pop_front())
		else:
			_active = false
			_panel.visible = false
