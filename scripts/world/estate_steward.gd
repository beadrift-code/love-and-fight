class_name EstateSteward
extends Sprite2D
## A 50 × 54 strip sharing the residents' idle, four gait and gesture frames.

signal arrived

const PORTRAIT := "res://assets/sprites/portraits/estate_steward.png"
const STEP_SPEED := 44.0
var _post: Vector2
var _player: Node2D
var _walking := false
var _letter: Sprite2D
var _elapsed := 0.0
var _greeting := 0.0
var _near := false
var _reply := preload("res://scripts/world/resident_reaction.gd").new()


func setup(door: Vector2, player: Node2D, entering: bool) -> void:
	texture = preload("res://assets/sprites/characters/npc_steward.png")
	hframes = 6
	_reply.mount(self)
	_player = player
	_post = door - Vector2(56,27)
	position = _post
	flip_h = true
	if entering:
		position.x = door.x - 12
		_walking = true
		modulate.a = 0.0


func hotspot() -> Dictionary:
	return {"pos":_post + Vector2(0,11),"kind":"steward","name":"庄园管家","label":"E  与庄园管家交谈"}


func _process(delta: float) -> void:
	_elapsed += delta
	if _walking:
		modulate.a = minf(1.0,_elapsed * 6)
		position = position.move_toward(_post,STEP_SPEED * delta)
		frame = 1 + int(_elapsed * 8) % 4
		if position == _post:
			_walking = false
			frame = 5
			# Anchor his heels as the extended arm shifts the silhouette.
			offset.x = -10
			_letter = Sprite2D.new()
			_letter.texture = preload("res://assets/sprites/items/find_pay_envelope.png")
			_letter.scale = Vector2.ONE * 0.33
			_letter.position = Vector2(-26,-4)
			_letter.z_index = 1
			add_child(_letter)
			arrived.emit()
	elif frame == 0:
		var distance := _player.global_position.x - global_position.x
		flip_h = distance < 0
		if not _near and absf(distance) < 74:
			_near = true
			_greeting = 0.88
			_reply.respond(_reply.Mood.HELLO)
		if absf(distance) > 116: _near = false
		_greeting = maxf(0,_greeting-delta)
		var bow := sin(PI*_greeting/0.88)
		rotation = (-1.0 if flip_h else 1.0)*0.19*bow
		position = _post + Vector2(rotation*24,roundf(bow*2))
		queue_redraw()


func _draw() -> void:
	if _walking or frame != 0 or _near: return
	var t := fmod(_elapsed,7.5)
	if t < 3.0: return
	# Open ledger on the arm, with one page turning over the spine.
	draw_set_transform(Vector2(-12 if flip_h else 12,2),-0.14 if flip_h else 0.14)
	draw_rect(Rect2(-9,-4,18,10),Color("#411b27"))
	draw_rect(Rect2(-8,-4,16,8),Color("#d6aa73"))
	draw_rect(Rect2(-1,-4,2,8),Color("#6d4431"))
	for i in [-7,2]:
		for y in [-2,0,2]: draw_rect(Rect2(i,y,5,1),Color("#966749"))
	var page := 8*cos(PI*clampf((t-5.1)/0.6,0,1))
	if absf(page)<7.9:
		draw_rect(Rect2(minf(0,page),-5,absf(page),9),Color("#ffe7b3"))
	draw_set_transform(Vector2.ZERO)


func stand_at_post() -> void:
	if is_instance_valid(_letter): _letter.queue_free()
	frame = 0
	offset.x = 0


static func briefing(first: bool) -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	var reply := ""
	var question := "离缴税还有些日子。咱们手里的钱够吗？"
	var answer := "还差一些。您先过目，账上缺的这笔，得在月底前备好。"
	if first:
		question = "我刚把薇薇安接回来，您就守在门口。出什么事了？"
		reply = "领主，教会的税单到了，月底就要来收。\n要是过了宽限期还交不上，庄园就保不住了。"
		answer = "楼上有位藏家，专程来收那枚封渊晶核。\n您先过目，咱们再商量开个什么价。"
	elif GameState.seen_ending:
		question = "管家，最近庄园的生意怎么样？"
		answer = "这段日子的收支我都记下了。往后赚来的钱，咱们可以自己安排了。"
	elif EstateBusiness.is_overdue():
		question = "怎么楼上一个客人也没有？"
		answer = "税款过了宽限期，教会叫停了拍卖。咱们得先到账本那儿补缴欠款。"
	elif int(GameState.business.get("arrears",0)) > 0:
		question = "教会肯再宽限几天吗？"
		answer = "还在宽限期内。现钱不够的话，账本上也能选些藏品抵税。"
	elif EstateBusiness.funding_gap() == 0:
		question = "这次的税款，咱们备齐了吗？"
		answer = "够了，领主。我已经把这笔钱单独记出来了，您看看还剩多少能用。"
	elif EstateBusiness.tax_due_today():
		question = "收税的人今天就到，钱凑齐了吗？"
		answer = "还差一点。您可以先卖些散货，或用仓库里合适的藏品抵税。"
	elif FirstDay.stage()=="done" and GameState.count_all_owned(FirstDay.EGG)>0:
		answer = "还没凑齐。家具商愿出 %s 收那枚珐琅卵。若您舍不得卖，就再想想别的法子。" % GameState.format_money(GameState.merchant_buyback_price(FirstDay.EGG,"furniture"))
	pages.append({"title":"庄园门廊","format":"dialogue","speaker":"领主","text":question,"next":"听管家说"})
	if first:
		pages.append(_line(reply, "咱们还有办法吗？"))
	pages.append(_line(answer, "查看收支"))
	pages.append(ledger(first))
	return pages


static func _line(words: String, action: String) -> Dictionary:
	return {"title":"庄园门廊","format":"dialogue","speaker":"庄园管家","portrait":PORTRAIT,
		"square":true,"text":words,"next":action}


static func ledger(first: bool) -> Dictionary:
	var time := "今日缴税" if EstateBusiness.tax_due_today() else "第 %d 天到期 · 还剩 %d 天" % [EstateBusiness.next_tax_day(), EstateBusiness.tax_days_left()]
	var owing := int(GameState.business.get("arrears",0))
	if owing > 0:
		var deadline := int(GameState.business.get("deadline",0))
		time = "宽限至第 %d 天" % deadline if deadline > 0 else "待补缴"
		if EstateBusiness.is_overdue(): time = "已逾期 · 请至账本补缴"
	if GameState.seen_ending: time = "已免税"
	var target := EstateBusiness.current_tax_target()
	var gap := EstateBusiness.funding_gap()
	var lines := [
		["本季应税收益", int(GameState.business.get("profit",0))],
		["现有现金", GameState.gold],
		["应缴总额（含欠款）" if owing else "预计应缴", target],
		["现金缺口" if gap > 0 else "缴后可用", gap if gap > 0 else GameState.gold-target],
	]
	var body := PackedStringArray()
	for entry in lines:
		body.append("%s　%s" % [entry[0],GameState.format_money(entry[1])])
	return {"format":"accounts","title":"庄园收支与税款","speaker":time,"figures":lines,
		"text":time+"\n"+"\n".join(body),"next":"确认收好税单" if first else "确认",
		"shortfall":gap>0}
