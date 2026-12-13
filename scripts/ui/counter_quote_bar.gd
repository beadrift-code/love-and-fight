extends Control

const Desk := preload("res://scripts/ui/estate_desk.gd")
const FONT := Desk.FONT
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")

var caption := ""
var detail := ""
var amount := -1
var gatehouse := false
var _seal: AtlasTexture
var _speaker: Texture2D
var _stamp_time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal = CounterSkin.seal(gatehouse)
	set_process(false)
	visibility_changed.connect(_clear_stamp)


func stamp() -> void:
	_stamp_time = 0.52
	set_process(true)
	queue_redraw()


func _clear_stamp() -> void:
	if is_visible_in_tree(): return
	_stamp_time = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_stamp_time = maxf(0.0, _stamp_time - delta)
	queue_redraw()
	if _stamp_time == 0.0: set_process(false)


func present(title: String, copper := -1, note := "", speaker: Texture2D = null) -> void:
	_speaker = speaker
	caption = title
	amount = copper
	detail = note
	accessibility_name = title + (" · " + GameState.format_money(copper) if copper >= 0 else "") + ("\n" + note if not note.is_empty() else "")
	queue_redraw()


func _draw() -> void:
	var tint := Color("#e1b577") if not gatehouse else Color("#a4d9bd")
	draw_rect(Rect2(13,51,size.x-25,1),Color("#ac855546"))
	var impression := Rect2(12,10,29,33)
	if _stamp_time > 0:
		var depth := roundf(3 * clampf((_stamp_time - 0.34) / 0.18, 0, 1))
		impression.position.y += depth
		impression.size.y -= depth
		InventorySkin.corners(self, impression.grow(1), CounterSkin.RUBRIC)
	if _speaker:
		var face := Rect2(10,10,34,34)
		draw_rect(face.grow(1),CounterSkin.INK)
		draw_texture_rect(_speaker,face,false)
	else:
		draw_texture_rect(_seal,impression,false)
	if _stamp_time > 0:
		var wax := Rect2(31, 33, 12, 9)
		draw_rect(wax.grow(-1), CounterSkin.INK)
		draw_rect(Rect2(32,35,10,5),CounterSkin.RUBRIC)
		draw_rect(Rect2(34,34,6,7),CounterSkin.RUBRIC)
		for pixel: Vector2 in [Vector2(34,37),Vector2(35,38),Vector2(36,39),Vector2(37,38),Vector2(38,37),Vector2(39,36)]:
			draw_rect(Rect2(pixel,Vector2.ONE),CounterSkin.GOLD)
	var baseline := 22 if detail != "" else 32
	var available := size.x - 66
	if amount >= 0:
		available -= FONT.get_string_size(GameState.format_money(amount),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x + 28
	draw_string(FONT,Vector2(48,baseline),Loc.t(caption),HORIZONTAL_ALIGNMENT_LEFT,available,14,tint)
	if detail != "":
		var words := detail.get_slice(" · ",0) if gatehouse and (detail.begins_with("付款后余") or detail.begins_with("交货后余")) else detail
		draw_string(FONT,Vector2(48,41),Loc.t(words),HORIZONTAL_ALIGNMENT_LEFT,size.x-56,11,Color("#dbc9b2"))
	if amount < 0: return
	var groups := InventorySkin.split_coins(amount)
	var right := size.x-15
	for i in range(groups.size()-1,-1,-1):
		var group := groups[i]
		var is_gold: bool = group.col == InventorySkin.COIN_GOLD
		var is_silver: bool = group.col == InventorySkin.COIN_SILVER
		var unit: String = preload("res://scripts/ui/coin_glyphs.gd").UNITS[0 if is_gold else (1 if is_silver else 2)]
		var ink := Color("#ffda84") if is_gold else (Color("#d8e6e9") if is_silver else Color("#eb9e70"))
		right -= 12
		draw_string(FONT,Vector2(right,baseline),unit,HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
		var digits := str(int(group.n))
		right -= ceilf(FONT.get_string_size(digits,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+2
		draw_string(FONT,Vector2(right,baseline),digits,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
		right -= 10
