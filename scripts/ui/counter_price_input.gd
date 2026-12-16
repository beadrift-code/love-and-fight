extends Control

## All counter math uses copper. The three controls expose the estate's denominations.
signal changed
signal submitted

const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const Coins := preload("res://scripts/ui/coin_glyphs.gd")
const UNITS := ["金", "银", "铜"]
const FACTORS := [100, 10, 1]
const MAX_COPPER := 99999999
var active_unit := 0
var minimum := 0
var maximum := MAX_COPPER
var caption := "起拍价"
var _pressed_unit := -1
var _travel_left := 0.0
var up: Array[Button] = []
var down: Array[Button] = []
var _less: Button:
	get: return down[active_unit]
var _more: Button:
	get: return up[active_unit]
var fields: Array[LineEdit] = []


func _ready() -> void:
	set_process(false)
	custom_minimum_size = Vector2(172,70)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 3:
		var x: int = [0,72,124][i]
		var w := 68 if i==0 else 48
		var unit := Label.new()
		unit.text = Coins.UNITS[i]
		unit.position = Vector2(x,20)
		unit.size = Vector2(20,30)
		unit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unit.add_theme_font_override("font",FONT)
		unit.add_theme_font_size_override("font_size",16)
		unit.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(unit)
		var field := LineEdit.new()
		field.add_theme_constant_override("minimum_character_width",1)
		field.max_length = 8
		field.placeholder_text = "0"
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.select_all_on_focus = true
		field.accessibility_name = Loc.t(caption)+" "+Loc.t(UNITS[i])
		field.tooltip_text = Loc.t(caption)+"  "+Coins.UNITS[i]
		field.add_theme_font_override("font",FONT)
		field.add_theme_color_override("font_color",Color("#f8e6c7"))
		field.add_theme_color_override("font_uneditable_color",Color("#ded4c5"))
		field.add_theme_color_override("selection_color",Color("#695131"))
		field.position = Vector2(x+20,20)
		field.size = Vector2(w-20,30)
		add_child(field)
		fields.append(field)
		field.focus_entered.connect(_choose_unit.bind(i))
		field.gui_input.connect(_field_input.bind(i))
		field.text_changed.connect(_edited.bind(i))
		field.focus_exited.connect(_normalize)
		field.text_submitted.connect(func(_value): submitted.emit())
		up.append(_step_key(i,1,x,w))
		down.append(_step_key(i,-1,x,w))
	changed.connect(_update_keys)
	_update_keys()


func set_disabled(locked: bool) -> void:
	for field in fields:
		field.editable = not locked
		field.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_update_keys()


func _step_key(unit: int, direction: int, x: int, width: int) -> Button:
	var b := Button.new()
	add_child(b)
	b.position = Vector2(x,0 if direction>0 else 50)
	b.size = Vector2(width,20)
	b.focus_mode = FOCUS_NONE # D-pad up/down already step the focused field.
	for state in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.tooltip_text = ("+1" if direction>0 else "−1")+Coins.UNITS[unit]
	b.accessibility_name = b.tooltip_text
	b.draw.connect(_arrow.bind(b,direction))
	b.pressed.connect(func():
		fields[unit].grab_focus()
		_step(direction))
	return b


func _arrow(b: Button, direction: int) -> void:
	var tint := Color("#535464") if b.disabled else (Color.WHITE if b.is_hovered() else Color("#e6be7d"))
	for row in 7:
		b.draw_rect(Rect2(roundi(b.size.x/2)-row,10+(row-3)*direction+int(b.button_pressed),2*row+1,1),tint)


func _choose_unit(index: int) -> void:
	active_unit = index
	_update_keys()


func _update_keys() -> void:
	var total := value()
	for i in 3:
		var locked := not fields[i].editable
		up[i].visible = not locked
		down[i].visible = not locked
		up[i].disabled = locked or total<0 or total+int(FACTORS[i])>maximum
		down[i].disabled = locked or total-int(FACTORS[i])<minimum
	_paint_fields()


func _paint_fields() -> void:
	for i in fields.size():
		var field := fields[i]
		var font_px := clampi(floori((field.size.x-4)*2/maxi(1,field.text.length())),10,18)
		field.add_theme_font_size_override("font_size",font_px)
		var edge := Color("#edd49c") if i==active_unit and field.editable else Color("#475068")
		var style := InventorySkin.flat(Color("#463728") if i==_pressed_unit else Color("#0e1220"),edge,1,1)
		for state in ["normal","focus","read_only"]: field.add_theme_stylebox_override(state,style)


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


func adjust(unit: int, direction: int) -> void:
	_choose_unit(unit)
	_step(direction)


func _step(direction: int) -> void:
	if not fields[0].editable: return
	var current := value()
	if current < 0: return
	var next := current + direction * int(FACTORS[active_unit])
	if next<minimum or (next>maximum and direction>0): return
	if next != current:
		_depress(active_unit)
		fill(next)
		AudioManager.play_sfx("sfx_counter_price", -10, 0.025, 52)


func _field_input(event: InputEvent, index: int) -> void:
	var field := fields[index]
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			# A click moves the caret after focus_entered, clearing select_all_on_focus.
			if field.has_focus(): field.select_all.call_deferred()
			return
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
