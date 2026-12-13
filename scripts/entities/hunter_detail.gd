extends Node2D
## Additional native-pixel keys, relative to the same shoulder as the shirt.
const INK := Color("21172b")
const HAIR := Color("50303c")
const COPPER := Color("aa5840")
const BRASS := Color("da8c42")
const GOLD := Color("ffcf79")
const PEARL := Color("fff1c3")
const RED := Color("da3647")
const SHADOW := Color("432336")
const BLUE := Color("384867")
const TRIM := preload("res://assets/sprites/characters/worn_trim.png")
const TAILS := preload("res://assets/sprites/characters/worn_tails.png")
const PINS := ["arm_guild_sexton", "arm_guild_lamp", "arm_guild_forge", "arm_guild_sapper",
	"arm_guild_shaft", "arm_guild_clock", "arm_guild_abyss", "arm_guild_oracle", "arm_guild_celestial"]

var helm := ""
var armor := ""
var time := 0.0
var flow := 0.0
var hurt := false
var _glove: Node2D
var _tails := Sprite2D.new()
var _pauldron := Sprite2D.new()
var _pendant := Sprite2D.new()
var _sway := 0.0
var _lift := 0.0
var _has_pin := false


func cuff(hand: Node2D) -> void:
	_glove = Node2D.new()
	hand.add_child(_glove)
	_glove.draw.connect(func():
		if armor.is_empty(): return
		_glove.draw_rect(Rect2(-2,1,4,2),SHADOW)
		_glove.draw_rect(Rect2(-1,1,3,1),COPPER))
	_glove.name = "Cuff"


func mount(body: Node2D) -> void:
	body.add_child(_tails)
	body.move_child(_tails,0)
	_tails.texture = TAILS
	_tails.hframes = TAILS.get_width() / 40
	_tails.vframes = TAILS.get_height() / 32
	_tails.centered = false
	_tails.offset = Vector2(-36,-7)
	_tails.hide()
	body.add_child(self)
	for layer in [_pauldron, _pendant]:
		add_child(layer)
		layer.texture = TRIM
		layer.hframes = TRIM.get_width() / 40
		layer.vframes = 2
		layer.centered = false
		layer.hide()
	_pauldron.offset = Vector2(-20,-24)
	_pendant.offset = Vector2(-20,-4)
	_pendant.position = Vector2(-8,6)


func equip(hat: ItemInstance, coat: ItemInstance, row: int) -> void:
	var next_helm := hat.def_id if hat else ""
	var next_armor := coat.def_id if coat else ""
	if next_armor == armor and next_helm == helm: return
	helm = next_helm
	if next_armor != armor: _sway = 0.0
	armor = next_armor
	_glove.queue_redraw()
	queue_redraw()
	_pauldron.visible = row >= 0
	_has_pin = armor in PINS
	_pendant.visible = _has_pin
	_tails.visible = row >= 0 and armor != "arm_hunter_coat"
	if row < 0: return
	_pauldron.frame_coords = Vector2i(row,0)
	_pendant.frame_coords = Vector2i(row,1)
	_tails.frame_coords = Vector2i(_tails.frame_coords.x,row)


func dress(shoulder: Vector2, moving: float, lift: float, injured: bool, delta: float) -> void:
	position = shoulder
	_tails.position = shoulder
	time += delta
	flow = lerpf(flow,moving,1.0-exp(-11.0*delta))
	_lift = lerpf(_lift,lift,1.0-exp(-8.0*delta))
	hurt = injured
	if _tails.visible:
		# A drape rises on a jump or a cut, then settles more slowly than the torso.
		var flutter := sin(time*6.3) * (0.25 + 0.68*flow)
		var angle := maxf(flow*6.2,_lift*7.0) + flutter
		_tails.frame_coords = Vector2i(clampi(roundi(angle),0,_tails.hframes-1),_tails.frame_coords.y)
	if _has_pin:
		# Hinge at the belt, independent of which hand is aiming.
		var target := flow*(0.32 + sin(time*12.0)*0.34) + sin(time*3.1)*0.08 + 0.45*_lift
		_sway = lerpf(_sway,target,1.0-exp(-14.0*delta))
		_pendant.rotation = _sway
	if helm in ["", "helm_leather"]:
		queue_redraw()


func _bar(x: int,y: int,w: int,h: int,c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)


func _draw() -> void:
	if helm in ["","helm_leather"]:
		_face()
		if helm == "helm_leather": _brim()


func _face() -> void:
	# A side-lit cheek, asymmetric brow, amber iris and loose auburn locks.
	_bar(-5,-10,13,6,HAIR)
	_bar(-3,-8,13,4,Color("c07960"))
	_bar(0,-8,9,6,Color("efa274"))
	_bar(3,-7,7,4,Color("ffce93"))
	_bar(6,-6,4,2,PEARL)
	_bar(8,-4,2,1,COPPER)
	_bar(7,-3,2,1,SHADOW)
	_bar(3,-3,3,1,Color("ea855e"))
	_bar(-2,-9,3,6,HAIR)
	_bar(1,-9,5,1,INK)
	_bar(5,-8,1,1,INK)
	var blink := fmod(time+0.7,3.65)<0.105 or hurt
	if blink:
		_bar(2,-7,4,1,INK)
	else:
		_bar(2,-8,3,3,INK)
		_bar(2,-7,1,1,PEARL)
		_bar(4,-6,1,1,BRASS)
		_bar(5,-7,1,2,PEARL)
		_bar(8,-8,1,2,INK)
	_bar(-6,-10,2,5,INK)
	_bar(-5,-9,2,4,COPPER)
	_bar(-3,-9,2,2,BRASS)
	_bar(-4,-5,2,2,HAIR)
	_bar(-7,-6,2,2,HAIR)
	_bar(-8,-5,2,1,COPPER)
	_bar(-3,-5,1,2,GOLD)


func _brim() -> void:
	_bar(-9,-11,12,2,INK)
	_bar(-6,-12,10,1,BLUE)
	_bar(3,-12,6,2,INK)
	_bar(9,-13,4,2,INK)
	_bar(-8,-11,10,1,BRASS)
	_bar(2,-12,6,1,GOLD)
	_bar(8,-13,5,1,BRASS)
	_bar(11,-14,3,1,GOLD)
	_bar(-2,-18,7,1,BLUE)
	_bar(-2,-15,5,2,Color("9d2639"))
	_bar(3,-16,5,2,Color("9d2639"))
	_bar(1,-15,3,1,RED)
	_bar(4,-16,3,1,GOLD)
	_bar(-1,-20,5,1,Color("858ca6"))
	_bar(0,-20,2,1,Color("e6cab0"))
