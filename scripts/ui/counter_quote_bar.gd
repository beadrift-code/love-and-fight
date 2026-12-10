extends Control

const Desk := preload("res://scripts/ui/estate_desk.gd")
const FONT := Desk.FONT
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")

var caption := ""
var detail := ""
var amount := -1
var gatehouse := false
var _seal: AtlasTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal = CounterSkin.seal(gatehouse)


func present(title: String, copper := -1, note := "") -> void:
	caption = title
	amount = copper
	detail = note
	accessibility_name = title + " " + (GameState.format_money(copper) if copper >= 0 else "") + " " + note
	queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_style_box(CounterSkin.frame(CounterSkin.OAK),bounds)
	var receipt := Rect2(4,4,size.x-8,46)
	draw_style_box(CounterSkin.frame(CounterSkin.VELLUM),receipt)
	draw_texture_rect(_seal,Rect2(12,10,29,33),false)
	var baseline := 23 if detail != "" else 33
	var available := size.x - 66
	if amount >= 0:
		available -= FONT.get_string_size(GameState.format_money(amount),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x + 28
	draw_string(FONT,Vector2(48,baseline),caption,HORIZONTAL_ALIGNMENT_LEFT,available,14,CounterSkin.INK)
	if detail != "":
		draw_string(FONT,Vector2(48,41),detail,HORIZONTAL_ALIGNMENT_LEFT,size.x-62,12,CounterSkin.FADED)
	if amount < 0: return
	var groups := InventorySkin.split_coins(amount)
	var right := size.x-15
	for i in range(groups.size()-1,-1,-1):
		var group := groups[i]
		var unit := "金" if group.col == InventorySkin.COIN_GOLD else "银" if group.col == InventorySkin.COIN_SILVER else "铜"
		var ink := Color("#674811") if unit == "金" else (Color("#49515c") if unit == "银" else Color("#763e29"))
		right -= 12
		draw_string(FONT,Vector2(right,baseline),unit,HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
		var digits := str(int(group.n))
		right -= ceilf(FONT.get_string_size(digits,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+2
		draw_string(FONT,Vector2(right,baseline),digits,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
		right -= 10
