extends HBoxContainer
## All auction math uses copper. The three controls expose the estate's denominations.
signal changed
signal submitted

const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT
const UNITS := ["金", "银", "铜"]
const FACTORS := [100, 10, 1]
const COLORS := [InventorySkin.COIN_GOLD, InventorySkin.COIN_SILVER, InventorySkin.COIN_COPPER]
var fields: Array[LineEdit] = []


func _ready() -> void:
	add_theme_constant_override("separation", 8)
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
		field.accessibility_name = "起拍价，" + UNITS[i] + "币"
		field.tooltip_text = field.accessibility_name
		field.add_theme_font_override("font",FONT)
		field.add_theme_font_size_override("font_size",14)
		field.add_theme_color_override("font_color",COLORS[i])
		field.add_theme_stylebox_override("normal",CounterSkin.frame(CounterSkin.SLATE,3,2))
		field.add_theme_stylebox_override("focus",CounterSkin.frame(CounterSkin.MOSS,3,2))
		cell.add_child(field)
		fields.append(field)
		var unit := InventorySkin.label(cell,UNITS[i],COLORS[i])
		unit.add_theme_font_override("font",FONT)
		unit.add_theme_font_size_override("font_size",12)
		field.text_changed.connect(func(_value): changed.emit())
		field.focus_exited.connect(_normalize)
		field.text_submitted.connect(func(_value): submitted.emit())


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
	return total if total <= 99999999 else -1


func _normalize() -> void:
	var copper := value()
	if copper >= 0: fill(copper)
