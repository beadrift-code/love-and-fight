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
		var color := CounterSkin.RUBRIC if is_shill or best else CounterSkin.INK
		draw_style_box(CounterSkin.frame(CounterSkin.VELLUM),Rect2(0,y,size.x,ROW))
		if newest: draw_rect(Rect2(3,y+3,2,ROW-6),CounterSkin.RUBRIC)
		var status := ""
		if is_shill:
			status = "流拍" if (settled and leader < 0 and newest) else "抬价"
		elif best:
			status = "成交" if settled else "最高"
		draw_string(FONT,Vector2(8,y+15),Loc.t(str(entry.name)),HORIZONTAL_ALIGNMENT_LEFT,66,12,color)
		var price := GameState.format_money(entry.amount)
		var price_size := 10 if FONT.get_string_size(price,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x>61 else 12
		draw_string(FONT,Vector2(73,y+15),price,HORIZONTAL_ALIGNMENT_RIGHT,61,price_size,color)
		if not status.is_empty():
			draw_style_box(CounterSkin.frame(CounterSkin.WINE if is_shill else CounterSkin.MOSS),Rect2(136,y+2,32,18))
			draw_string(FONT,Vector2(137,y+15),Loc.t(status),HORIZONTAL_ALIGNMENT_CENTER,30,12,CounterSkin.CREAM)
	# Cover the departing row while it passes behind the fixed header.
	draw_style_box(CounterSkin.frame(CounterSkin.WINE),Rect2(0,top,size.x,HEADER))
	draw_texture_rect(InventorySkin.item_icon("find_auction_gavel"),Rect2(6,top+2,17,16),false)
	draw_string(FONT,Vector2(28,top+14),Loc.t("报价记录"),HORIZONTAL_ALIGNMENT_LEFT,-1,12,CounterSkin.GOLD)
