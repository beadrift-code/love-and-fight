extends Control

const Ledger := preload("res://scripts/ui/style_c.gd")
## One row per spoken offer. Auction settlement stays in the counter model.

const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT
const ROW := 24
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
	if AudioManager.reduce_shake:
		offset=0
		queue_redraw()
		return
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
	# A house invitation can still be the newest entry after a refusal.
	var marked := false
	for i in mini(LIMIT,entries.size()):
		var entry: Dictionary = entries[entries.size()-1-i]
		var pos := Vector2(0,i*ROW+roundf(offset))
		var leading: bool = not marked and not entry.shill
		marked = marked or leading
		var ink := InventorySkin.GOLD if leading else InventorySkin.PAPER
		draw_rect(Rect2(pos,Vector2(size.x,ROW-1)),Color("#463627" if leading else "#101421"))
		draw_rect(Rect2(pos,Vector2(2,ROW-1)),Color("#e9bd77" if leading else "#32394a"))
		var seat := Loc.t("追价") if entry.shill else "%02d" % EstateBusiness.Patrons.paddle(int(entry.buyer))
		draw_string(FONT,pos+Vector2(8,16),seat,HORIZONTAL_ALIGNMENT_LEFT,52,12,ink)
		draw_rect(Rect2(pos+Vector2(56,12),Vector2(48,1)),Color("#705c41" if leading else "#2c3042"))
		draw_string(FONT,pos+Vector2(115,16),GameState.format_money(entry.amount),HORIZONTAL_ALIGNMENT_RIGHT,size.x-122,12,ink)
