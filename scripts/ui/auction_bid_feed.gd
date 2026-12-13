extends Control
## One row per spoken offer. Auction settlement stays in the counter model.

const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT
const ROW := 22
const HEADER := 20
const LIMIT := 4

var entries: Array[Dictionary] = []
var leader := -1
var settled := false
var offset := 0.0
var motion: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	hide()


func clear() -> void:
	if motion: motion.kill()
	entries.clear()
	leader = -1
	settled = false
	offset = 0
	hide()


func record(buyer: int, buyer_name: String, amount: int, shill := false) -> void:
	entries.append({"buyer":buyer, "name":buyer_name, "amount":amount, "shill":shill})
	show()
	if motion: motion.kill()
	offset = ROW
	motion = create_tween()
	motion.tween_method(_slide_to, offset, 0.0, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _slide_to(value: float) -> void:
	offset = value
	queue_redraw()


func set_leader(buyer: int, sold := false) -> void:
	leader = buyer
	settled = sold
	queue_redraw()


func _draw() -> void:
	if entries.is_empty(): return
	# The current high bid is already on the desk. Only show earlier offers here.
	var count := mini(2,entries.size()-1)
	for i in count:
		var order := entries.size()-2-i
		var entry: Dictionary = entries[order]
		var pos := Vector2(8,12 + (1-i)*25 + roundf(offset*0.45))
		var ink := CounterSkin.GOLD if i == 0 else Color("#bfad96")
		draw_rect(Rect2(pos,Vector2(144,23)),Color("#1d1219da"))
		draw_rect(Rect2(pos,Vector2(2,23)),ink)
		var seat := "追价" if entry.shill else "%02d 号" % EstateBusiness.Patrons.paddle(int(entry.buyer))
		draw_string(FONT,pos+Vector2(9,16),Loc.t(seat),HORIZONTAL_ALIGNMENT_LEFT,44,11,ink)
		draw_string(FONT,pos+Vector2(50,16),GameState.format_money(entry.amount),HORIZONTAL_ALIGNMENT_RIGHT,85,12,ink)
