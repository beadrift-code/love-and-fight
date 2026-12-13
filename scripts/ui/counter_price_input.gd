extends HBoxContainer
## All auction math uses copper. The three controls expose the estate's denominations.
signal changed
signal submitted

const Trim := preload("res://scripts/ui/counter_trim.gd")
const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT
const UNITS := ["金", "银", "铜"]
const FACTORS := [100, 10, 1]
const COLORS := [InventorySkin.COIN_GOLD, InventorySkin.COIN_SILVER, InventorySkin.COIN_COPPER]
const MAX_COPPER := 99999999
var active_unit := 0
var _pressed_unit := -1
var _travel_left := 0.0
var _units: Array[Label] = []
var _less: Button
var _more: Button
var fields: Array[LineEdit] = []


func _ready() -> void:
	set_process(false)
	add_theme_constant_override("separation", 4)
	for i in range(UNITS.size()):
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		add_child(cell)
		var field := LineEdit.new()
		field.custom_minimum_size = Vector2(66 if i==0 else 36,25)
		field.expand_to_text_length = false
		field.add_theme_constant_override("minimum_character_width",1)
		field.max_length = 8
		field.placeholder_text = "0"
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.select_all_on_focus = true
		field.accessibility_name = "起拍价，%s币" % UNITS[i]
		field.tooltip_text = "起拍价 · " + str(preload("res://scripts/ui/coin_glyphs.gd").UNITS[i])
		field.add_theme_font_override("font",FONT)
		field.add_theme_font_size_override("font_size",12)
		field.add_theme_color_override("font_color",COLORS[i])
		field.add_theme_stylebox_override("normal",Trim.frame(Trim.IRON,false,4,2))
		field.add_theme_stylebox_override("focus",Trim.frame(Trim.FELT,false,4,2))
		cell.add_child(field)
		fields.append(field)
		var unit := InventorySkin.label(cell,preload("res://scripts/ui/coin_glyphs.gd").UNITS[i],Color.WHITE)
		_units.append(unit)
		unit.add_theme_font_override("font",FONT)
		unit.add_theme_font_size_override("font_size",12)
		field.focus_entered.connect(_choose_unit.bind(i))
		field.gui_input.connect(_field_input.bind(i))
		field.text_changed.connect(_edited.bind(i))
		field.focus_exited.connect(_normalize)
		field.text_submitted.connect(func(_value): submitted.emit())
	_less = _step_key("−", -1)
	_more = _step_key("+", 1)
	changed.connect(_update_keys)
	_update_keys()


func set_disabled(locked: bool) -> void:
	for field in fields:
		field.editable = not locked
		field.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_update_keys()


func _step_key(caption: String, direction: int) -> Button:
	var button := CounterSkin.action(self, caption, _step.bind(direction), CounterSkin.OAK)
	InventorySkin.Chrome.key(button,false,false,2,1)
	button.custom_minimum_size = Vector2(21, 24)
	return button


func _choose_unit(index: int) -> void:
	active_unit = index
	_update_keys()


func _update_keys() -> void:
	if _more == null: return
	var total := value()
	_less.disabled = not fields[0].editable or total <= 0
	_more.disabled = not fields[0].editable or total < 0 or total == MAX_COPPER
	_paint_fields()
	for button: Button in [_less, _more]:
		button.accessibility_name = ("减少一%s" if button == _less else "增加一%s") % UNITS[active_unit]
		button.tooltip_text = ("减少 1" if button == _less else "增加 1") + str(preload("res://scripts/ui/coin_glyphs.gd").UNITS[active_unit])


func _paint_fields() -> void:
	for i in _units.size():
		var down := i == _pressed_unit
		var tone := Color(0.82, 0.81, 0.77) if down else Color.WHITE
		var material := Trim.FELT if i == active_unit else Trim.IRON
		var plate := Trim.frame(material,false,4,2,tone,down)
		fields[i].add_theme_stylebox_override("normal", plate)
		fields[i].add_theme_stylebox_override("focus", plate)
		_units[i].add_theme_color_override("font_color", Color.WHITE if i == active_unit else Color(0.9,0.9,0.9))


func _depress(index: int) -> void:
	_pressed_unit = index
	_travel_left = 0.1
	_paint_fields()
	set_process(true)


func _process(delta: float) -> void:
	_travel_left -= delta
	if _travel_left > 0: return
	_pressed_unit = -1
	_paint_fields()
	set_process(false)


func _edited(_text: String, index: int) -> void:
	_depress(index)
	AudioManager.play_sfx("sfx_counter_price", -12, 0.025, 52)
	changed.emit()


func _step(direction: int) -> void:
	if not fields[0].editable: return
	var current := value()
	if current < 0: return
	var next := clampi(current + direction * int(FACTORS[active_unit]), 0, MAX_COPPER)
	if next != current:
		_depress(active_unit)
		fill(next)
		AudioManager.play_sfx("sfx_counter_price", -10, 0.025, 52)


func _field_input(event: InputEvent, index: int) -> void:
	var field := fields[index]
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_depress(index)
		UiFeedback.press_tick()
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		_step(1 if event.is_action_pressed("ui_up", true) else -1)
		field.accept_event()
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			var next := index + (1 if event.is_action_pressed("ui_right") else -1)
			if next >= 0 and next < fields.size():
				fields[next].grab_focus()
				UiFeedback.focus_tick()
				field.accept_event()
		elif event.is_action("ui_accept"):
			if event.is_action_released("ui_accept"): submitted.emit()
			field.accept_event()


func fill(copper: int) -> void:
	fields[0].text = str(copper / 100)
	fields[1].text = str(copper % 100 / 10)
	fields[2].text = str(copper % 10)
	changed.emit()


func value() -> int:
	var total := 0
	for i in range(fields.size()):
		var digits := fields[i].text
		if digits.is_empty(): continue
		if not digits.is_valid_int() or digits.begins_with("-") or digits.begins_with("+"): return -1
		total += digits.to_int() * FACTORS[i]
	return total if total <= MAX_COPPER else -1


func _normalize() -> void:
	var copper := value()
	if copper >= 0: fill(copper)
