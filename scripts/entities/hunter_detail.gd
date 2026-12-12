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
const SILVER := Color("abd8ea")
const BLUE := Color("384867")
const WOOL := Color("172338")
var helm := ""
var armor := ""
var satchel := ""
var harness := ""
var time := 0.0
var flow := 0.0
var hurt := false
var _glove: Node2D
var _aura := Node2D.new()
var rank := 0
var _tails := Node2D.new()


func cuff(hand: Node2D) -> void:
	var glove := Node2D.new()
	hand.add_child(glove)
	glove.draw.connect(func():
		if armor == "": return
		var plate := armor in ["arm_inquisitor_plate","arm_t5_obsidian","arm_crimson_aegis","arm_t6_sovereign"]
		var trim := SILVER if armor=="arm_inquisitor_plate" else GOLD
		glove.draw_rect(Rect2(-5,-3,3,6),INK)
		glove.draw_rect(Rect2(-5,-2,3,4),BLUE if plate else HAIR)
		glove.draw_rect(Rect2(-4,-2,1,4),trim)
		glove.draw_rect(Rect2(-4,-2,1,1),PEARL)
		glove.draw_rect(Rect2(-1,-1,3,1),COPPER)
		glove.draw_rect(Rect2(-2,1,3,1),HAIR))
	glove.name = "Cuff"
	_glove = glove


func mount(body: Node2D) -> void:
	body.add_child(_tails)
	body.move_child(_tails,0)
	_tails.draw.connect(_streamers)
	body.add_child(_aura)
	body.move_child(_aura,0)
	_aura.draw.connect(_mantle_light)
	body.add_child(self)


func dress(shoulder: Vector2, hat: ItemInstance, coat: ItemInstance, bag: ItemInstance, rig: ItemInstance, moving: float, injured: bool, delta: float) -> void:
	position = shoulder
	_tails.position = shoulder
	rank = 0
	for piece: ItemInstance in [hat,coat,bag,rig]:
		if piece != null and piece.searched: rank = maxi(rank,piece.quality)
	_aura.position = shoulder
	_aura.visible = rank >= 5
	if _aura.visible: _aura.queue_redraw()
	helm = hat.def_id if hat else ""
	var next_armor := coat.def_id if coat else ""
	if next_armor != armor:
		armor = next_armor
		_glove.queue_redraw()
	satchel = bag.def_id if bag else ""
	harness = rig.def_id if rig else ""
	time += delta
	flow = lerpf(flow,moving,1.0-exp(-14*delta))
	hurt = injured
	_tails.visible = armor in ["arm_t6_sovereign","arm_crimson_aegis","arm_t4_bloodcoat","arm_t5_astral","arm_inquisitor_plate"]
	if _tails.visible: _tails.queue_redraw()
	queue_redraw()


func _bar(x: int,y: int,w: int,h: int,c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)


func _draw() -> void:
	if helm in ["","helm_leather"]:
		_face()
		if helm == "helm_leather": _brim()
	elif helm in ["helm_t2_steel","helm_t4_inquisitor","helm_t6_crimson","helm_t5_dragon","helm_abyss_crown","helm_t6_void"]:
		_visor()
	if armor == "arm_hunter_coat":
		_bar(-7,3,2,7,WOOL)
		_bar(-6,5,1,6,BLUE)
		for i in 4:
			_bar(-6-i,11+i,2,1,BRASS)
			_bar(-5-i,12+i,2,1,SHADOW)
		_bar(-6,1,2,1,GOLD)
		_bar(-5,2,1,1,BRASS)
	elif _tails.visible:
		_pauldron()
	if satchel != "": _pack()
	if harness != "": _buckles()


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


func _visor() -> void:
	var crimson := helm in ["helm_t6_crimson","helm_t5_dragon"]
	var trim := GOLD if crimson else SILVER
	var shine := Color("ff593c") if crimson else Color("71efff")
	_bar(-1,-9,10,3,INK)
	_bar(2,-8,6,1,shine)
	_bar(5,-8,2,1,PEARL)
	_bar(0,-10,7,1,trim)
	_bar(-1,-10,2,2,BRASS)
	_bar(0,-10,1,1,PEARL)
	_bar(7,-10,3,1,BRASS if crimson else BLUE)
	_bar(2,-6,5,2,SHADOW if crimson else BLUE)
	for i in 3: _bar(2+i*2,-6,1,2,INK)
	_bar(4,-4,2,1,trim)
	if helm == "helm_t6_crimson":
		_bar(2,-16,2,5,BRASS)
		_bar(3,-15,1,3,PEARL)
		_bar(1,-14,4,1,GOLD)
		_bar(2,-14,2,1,RED)
		var bounce := roundi(sin(time*4)*1.1)
		for i in 10:
			var y := -18-roundi(3.0*sin(i*.31))+roundi((bounce+flow*2)*i/10.0)
			_bar(-i,y,1,2,Color("96253b"))
			_bar(-i,y,1,1,GOLD if i<3 else RED)


func _pauldron() -> void:
	var royal := armor in ["arm_t6_sovereign","arm_crimson_aegis","arm_t4_bloodcoat"]
	var edge := GOLD if royal else SILVER
	var base := Color("713049") if royal else BLUE
	for i in 3:
		_bar(-9+i,-2+i*2,6,3,INK)
		_bar(-9+i,-2+i*2,5,2,base)
		_bar(-9+i,-2+i*2,4,1,edge)
		_bar(-8+i,-1+i*2,1,1,BRASS)
	_bar(-6,-3,4,1,edge)
	_bar(-6,-2,2,2,BRASS)
	_bar(-5,-2,1,1,PEARL)


func _pack() -> void:
	if satchel not in ["bag_darkmoon","bag_t6_void_pack"]: return
	var rare := satchel == "bag_t6_void_pack"
	var cord := roundi(sin(time*4.4)*(.6+flow*1.5))
	var x := -14 if rare else -13
	_bar(x,-3,1,9,BRASS)
	_bar(x,-3,1,2,PEARL)
	_bar(x-1,4,3,3,INK)
	_bar(x,5,1,1,GOLD)
	_bar(x+cord,7,1,3,BRASS)
	_bar(x+cord-1,9,3,3,INK)
	_bar(x+cord,9,1,3,Color("fc89c8") if rare else GOLD)
	_bar(x+cord,10,1,1,PEARL)


func _buckles() -> void:
	if harness not in ["rig_t4_commando","rig_t6_sovereign"]: return
	for x in [-5,0,5]:
		_bar(x,8,3,1,INK)
		_bar(x,9,2,1,BRASS)
		_bar(x,9,1,1,GOLD)


func _streamers() -> void:
	var royal := armor in ["arm_t6_sovereign","arm_crimson_aegis","arm_t4_bloodcoat"]
	for j in 2:
		var length := roundi(16+4*j+10*flow)
		for i in length:
			var t := float(i)/(length-1)
			var wave := sin(time*4.1-t*5.5+j)
			var x := -6-i
			var y := -2+roundi((16-6*j-11*flow)*t+wave*t*2.0)
			var h := 1+roundi(6*(1.0-t*t))
			_tails.draw_rect(Rect2(x,y,1,h+2),INK)
			_tails.draw_rect(Rect2(x,y+1,1,h),Color("91233d") if royal else Color("244475"))
			_tails.draw_rect(Rect2(x,y+1,1,1),RED if royal else Color("7185ab"))
			if i%4!=0: _tails.draw_rect(Rect2(x,y+h,1,1),GOLD if royal else SILVER)


# Gilt sparks on quality five. Crimson feathers flare on quality six.
func _mantle_light() -> void:
	var hue := Color("ff4565" if rank==6 else "ffbf42")
	var step := 4 if rank==6 else 3
	for i in step:
		var phase := fposmod(time*(.68+i*.04)+i*.27,1.0)
		var v := sin(PI*phase)
		var point := Vector2(-10-phase*(13+flow*7),4-12*phase+sin(i*7.3+phase*3)*6).round()
		_aura.draw_circle(point,3,Color(hue,v*.19))
		_aura.draw_rect(Rect2(point,Vector2.ONE),Color(PEARL,v))
		if v>.8:
			_aura.draw_line(point-Vector2(1,0),point+Vector2(1,0),Color(hue,v))
			_aura.draw_line(point-Vector2(0,2),point+Vector2(0,2),Color(PEARL,v))
	if rank!=6: return
	for i in 3:
		var start := Vector2(-9,i*3+2)
		var end := Vector2(-22-2*i-flow*4,-8+6*i+2*sin(time*3-i*.51)).round()
		var elbow := start.lerp(end,.46)+Vector2(0,-3)
		_aura.draw_colored_polygon(PackedVector2Array([start,elbow,end,elbow+Vector2(0,4)]),Color("8a193d",.89))
		_aura.draw_line(elbow,end,Color(hue,.86))
		_aura.draw_line(elbow,elbow.lerp(end,.65),GOLD)
