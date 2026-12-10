extends Control

const Desk := preload("res://scripts/ui/estate_desk.gd")
const FONT := Desk.FONT
const COIN := preload("res://assets/sprites/ui/ui_coin_icon.png")

var caption := ""
var detail := ""
var amount := -1
var _frame := Desk.surface()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(title: String, copper := -1, note := "") -> void:
	caption = title
	amount = copper
	detail = note
	accessibility_name = title + " " + (GameState.format_money(copper) if copper >= 0 else "") + " " + note
	queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_style_box(_frame, bounds)
	draw_rect(Rect2(1,1,size.x-2,48),Desk.FELT)
	draw_line(Vector2(8,49),Vector2(size.x-8,49),Desk.EDGE)
	draw_texture_rect(COIN,Rect2(12,13,22,22),false)
	var baseline := 22 if detail != "" else 32
	var available := size.x - 54
	if amount >= 0:
		available -= FONT.get_string_size(GameState.format_money(amount),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x + 30
	draw_string(FONT,Vector2(43,baseline),caption,HORIZONTAL_ALIGNMENT_LEFT,available,14,Desk.CREAM)
	if detail != "":
		draw_string(FONT,Vector2(43,40),detail,HORIZONTAL_ALIGNMENT_LEFT,size.x-53,12,Desk.QUIET)
	if amount < 0: return
	var groups := InventorySkin.split_coins(amount)
	var right := size.x-18
	for i in range(groups.size()-1,-1,-1):
		var group := groups[i]
		var unit := "金" if group.col == InventorySkin.COIN_GOLD else "银" if group.col == InventorySkin.COIN_SILVER else "铜"
		right -= 12
		draw_string(FONT,Vector2(right,baseline),unit,HORIZONTAL_ALIGNMENT_LEFT,-1,12,group.col)
		var digits := str(int(group.n))
		right -= ceilf(FONT.get_string_size(digits,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+2
		draw_string(FONT,Vector2(right,baseline),digits,HORIZONTAL_ALIGNMENT_LEFT,-1,18,group.col)
		right -= 10
