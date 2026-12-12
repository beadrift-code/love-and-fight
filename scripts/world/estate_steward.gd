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


static func ledger(first: bool) -> Dictionary:
	var due := EstateBusiness.next_tax_day()
	var title := "教会税单 · 第 %d 天到期" % due
	var time := "今日缴税" if EstateBusiness.tax_due_today() else "还剩 %d 天" % EstateBusiness.tax_days_left()
	if int(GameState.business.get("arrears",0)) > 0:
		title = "教会欠税 · 账本"
		var deadline := int(GameState.business.get("deadline",0))
		time = "宽限至第 %d 天" % deadline if deadline > 0 else "待补缴"
		if EstateBusiness.is_overdue(): time = "已逾期"
	var figures := "应缴 %s    %s    现金缺口 %s" % [
		GameState.format_money(EstateBusiness.current_tax_target()),time,GameState.format_money(EstateBusiness.funding_gap())]
	var advice := "领主，账上的现金不含藏品估价。您可以去楼上拍卖，或到庄园账本查看收支。"
	if first:
		advice = "领主，教会月底来收税。宽限过了还欠着，他们会查封庄园。楼上的买家已经到了，带上封渊晶核就能开拍。"
	elif GameState.seen_ending:
		title = "庄园账本"
		figures = "现有现金 %s" % GameState.format_money(GameState.gold)
		advice = "领主，账目都已整理妥当。您可以去庄园账本查看收支。"
	elif EstateBusiness.is_overdue():
		advice = "领主，拍卖行已经停拍。请到账本处补缴欠税。"
	elif int(GameState.business.get("arrears",0)) > 0:
		advice = "领主，宽限期内可到账本处补缴欠税，也可以用仓库里符合条件的藏品抵税。"
	elif EstateBusiness.funding_gap() == 0:
		advice = "领主，这笔税款已经备齐。请记得留足现钱。"
	elif FirstDay.stage()=="done" and GameState.count_all_owned(FirstDay.EGG)>0:
		advice = "冰窖珐琅卵可以留作陈列。若想补税，家具商愿出 %s，成交后还要按利润计税。" % GameState.format_money(GameState.merchant_buyback_price(FirstDay.EGG,"furniture"))
	return {"title":title,"speaker":"庄园管家","square":true,"portrait":PORTRAIT,"format":"letter",
		"text":figures + "\n\n" + advice,"next":"收好税单" if first else "告辞"}
