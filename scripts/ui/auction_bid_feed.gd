extends Control
## One row per spoken offer. Auction settlement stays in the counter model.

const Desk := preload("res://scripts/ui/estate_desk.gd")
const FONT := Desk.FONT
const ROW := 22
const HEADER := 20
const LIMIT := 4
const GOLD := InventorySkin.GOLD
const PAPER := InventorySkin.PAPER
const MUTED := InventorySkin.SILVER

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
	var count := mini(entries.size(), LIMIT)
	if count == 0: return
	var top := size.y - count * ROW - HEADER
	draw_rect(Rect2(0,top,size.x,size.y-top), Desk.INK)
	var first := maxi(0, entries.size()-LIMIT-1)
	var last_real := -1
	for j in range(entries.size() - 1, -1, -1):
		if not bool(entries[j].get("shill", false)):
			last_real = j
			break
	for i in range(first, entries.size()):
		var y := size.y - (entries.size()-i)*ROW + roundf(offset)
		if y + ROW <= top + HEADER: continue
		var entry := entries[i]
		var is_shill := bool(entry.get("shill", false))
		var best := not is_shill and leader == int(entry.buyer) and i == last_real
		var newest := i == entries.size()-1
		var color := InventorySkin.DANGER if (is_shill and settled and leader < 0 and newest) else Color("#d99a74") if is_shill else GOLD if best else MUTED
		var row_bg := Color("#3a2229") if is_shill else Desk.RAISED if newest else Desk.INK
		draw_rect(Rect2(0,y,size.x,ROW), row_bg)
		if newest: draw_rect(Rect2(0,y,2,ROW), InventorySkin.DANGER if (is_shill and settled and leader < 0) else GOLD)
		var status := ""
		if is_shill:
			status = "流拍" if (settled and leader < 0 and newest) else "抬价"
		elif best:
			status = "成交" if settled else "最高"
		draw_string(FONT,Vector2(6,y+15),str(entry.name),HORIZONTAL_ALIGNMENT_LEFT,62,12,color)
		draw_string(FONT,Vector2(63,y+15),GameState.format_money(entry.amount),HORIZONTAL_ALIGNMENT_RIGHT,70,12,color)
		draw_string(FONT,Vector2(137,y+15),status,HORIZONTAL_ALIGNMENT_RIGHT,28,12,color)
	# Cover the departing row while it passes behind the fixed header.
	draw_rect(Rect2(0,top,size.x,HEADER), Desk.FELT)
	draw_line(Vector2(0,top+HEADER-1),Vector2(size.x,top+HEADER-1),Desk.EDGE)
	draw_rect(Rect2(5,top+4,2,12),GOLD)
	draw_string(FONT,Vector2(12,top+14),"报价记录",HORIZONTAL_ALIGNMENT_LEFT,-1,12,GOLD)
