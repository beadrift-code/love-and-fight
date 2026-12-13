extends Node2D
## Street-level details share the door and shaft coordinates of EstateStreet.
const Street := preload("res://scripts/world/estate_street.gd")
const LAMP := preload("res://assets/sprites/furniture/furn_amber_lamp.png")
const VASE := preload("res://assets/sprites/furniture/furn_rose_vase.png")
const CASK := preload("res://assets/sprites/furniture/prop_barrel.png")
const SEALS := preload("res://assets/sprites/ui/ui_counter_seals.png")
var auction_open := false
var map_width := 0
var clock := 0.0
var _air := Node2D.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_air)
	_air.draw.connect(_draw_air)


func _process(delta: float) -> void:
	clock += delta
	_air.queue_redraw()


func _draw() -> void:
	# Leave the working hoist shaft and the grassy banks open.
	for extent: Vector2i in [Vector2i(17,153),Vector2i(156,167)]:
		var start := extent.x*16
		var width := (extent.y-extent.x)*16
		for j in 32:
			draw_rect(Rect2(start,16+j*4,width,4),Color(0.069,0.055,0.10,0.25+0.75*smoothstep(0,26,j)))
		draw_rect(Rect2(start,144,width,800),Color("#120e1a"))
		for x in range(start+64,start+width-48,144):
			_arch(x)
		draw_rect(Rect2(start,15,width,3),Color("#18131e"))
		draw_rect(Rect2(start,18,width,2),Color("#795554"))
		draw_rect(Rect2(start,20,width,5),Color("#382734"))
		draw_rect(Rect2(start,25,width,4),Color("#1e1624"))
	for side: int in [-1,1]:
		var edge := 0 if side == 1 else map_width
		for i in Street.RIDGE.size():
			var x := edge + (i if side==1 else -i-1)*16
			var y := -int(Street.RIDGE[i])*16
			draw_rect(Rect2(x,y+4,16,26-y),Color("#26192cad"))
			draw_rect(Rect2(x,26,16,900),Color("#120e1a"))
			for j in 4:
				var xx := x+j*4
				var yy := y+2+roundi(4*sin(i+j))
				draw_rect(Rect2(xx,yy,4,7),Color("#58363e"))
				draw_rect(Rect2(xx,yy+7,4,6+(i*3+j*7)%19),Color("#442838"))
				draw_rect(Rect2(xx,yy,4,2),Color("#995858"))
			if i%3 == 0:
				var tree := preload("res://assets/sprites/furniture/estate_trees.png")
				draw_texture_rect_region(tree,Rect2(x-34,y-91,74,96),Rect2(i%2*74,0,74,96),Color("#917786"))
	var hall := Street.door_feet(Street.AUCTION_DOOR,0)
	var shop := Street.door_feet(Street.GATEHOUSE_DOOR,0)
	draw_texture_rect(CASK,Rect2(shop+Vector2(-47,-36),Vector2(30,36)),false)
	draw_texture_rect(VASE,Rect2(shop+Vector2(-43,-56),Vector2(20,20)),false)
	for entry in [hall,shop]:
		var at: Vector2 = entry + Vector2(-48,-74)
		draw_rect(Rect2(at,Vector2(48,3)),Color("#21131a"))
		for x in [5,25]: draw_rect(Rect2(at+Vector2(x,0),Vector2(2,12)),Color("#c09151"))
		draw_texture_rect_region(SEALS,Rect2(at+Vector2(0,10),Vector2(32,36)),Rect2(0 if entry == hall else 32,0,32,36))
	if auction_open:
		draw_rect(Rect2(hall+Vector2(-63,-4),Vector2(126,9)),Color("#742037"))
		draw_rect(Rect2(hall+Vector2(-62,1),Vector2(124,2)),Color("#e6bb77"))
		for side: int in [-1,1]:
			draw_texture_rect(LAMP,Rect2(hall+Vector2(side*58-8,-32),Vector2(16,32)),false)
	for side: int in [-1,1]:
		var post := 101*16 + side*111
		draw_texture_rect(LAMP,Rect2(post-12,-48,24,48),false)
		for r in 8:
			draw_circle(Vector2(post,-34),30-r*3,Color(1,0.51,0.16,0.044))
		for i in (1+EstateBusiness.level("gate")):
			var x := post + side*(30+i*44)
			draw_rect(Rect2(x-19,-13,38,13),Color("#3b2122"))
			draw_rect(Rect2(x-20,-13,40,3),Color("#a26b43"))
			draw_texture_rect(VASE,Rect2(x-14,-32,28,28),false)


func _arch(x: int) -> void:
	var center := Vector2(x,86)
	draw_rect(Rect2(x-44,86,88,30),Color("#120e1a"))
	for band in [[49,"#16111c"],[46,"#56404a"],[42,"#2f2331"],[38,"#120e1a"]]:
		draw_arc(center,band[0],PI,TAU,24,Color(band[1]),5)
	for i in 13:
		var dir := Vector2.RIGHT.rotated(i*PI/12+PI)
		draw_line(center+dir*40,center+dir*49,Color("#241b2a"),2)
	draw_rect(Rect2(x-6,33,12,14),Color("#705053"))
	draw_rect(Rect2(x-5,35,10,12),Color("#462f3d"))
	draw_circle(center,37,Color("#16111f"))
	for i in 5:
		var xx := x+(i-2)*13
		draw_rect(Rect2(xx-2,50+abs(i-2)*5,4,51),Color("#221a29"))
		draw_rect(Rect2(xx-2,50+abs(i-2)*5,1,43),Color("#322536"))
	for i in 9:
		var root := Vector2(x+51+i*3,26)
		var length := 5+int((sin(x*0.7+i*2.5)+1)*13)
		draw_line(root,root+Vector2(-2,length),Color("#19161f"),2)
		for j in range(1,length,6):
			draw_rect(Rect2(root+Vector2(-j%5,j),Vector2(4,4)),Color("#423335" if (i+j)%3 else "#635043"))


func _draw_air() -> void:
	preload("res://scripts/world/journal_town.gd").paint(_air,clock)
	# Flock on a looping route. No gameplay RNG or additional collision objects.
	for i in 8:
		var x := fmod(clock*55+1150-i*36,3430)-240
		var y := -346+sin(clock*0.8+i*0.35)*14+absf(i-3)*11+i%2*23
		var wing := roundf(sin(clock*8+i*2.4)*5)
		var bird := Vector2(x,y).round()
		for side: int in [-1,1]:
			var elbow := bird+Vector2(side*6,wing-3)
			_air.draw_line(bird,elbow,Color("#26192ee3"),3)
			_air.draw_line(elbow,bird+Vector2(side*11,wing*1.45),Color("#26192ee3"),2)
	if GameState.day%5 == 0:
		for i in 400:
			var t := fmod(clock*(0.8+0.071*(i%5))+i*0.29,1.0)
			var at := Vector2((i*149)%2820-t*112,lerpf(-520,0,t))
			_air.draw_line(at,at+Vector2(-3,14),Color("#d2ddff4a"),1)
		return
	for i in 72:
		var t := fmod(clock*(0.13+i%3*0.017)+i*0.73,1)
		var x := (i*137)%2440+195-t*95+sin(t*12+i)*14
		var y := lerpf(-180-i%5*20,-2,t)
		var leaf := Color("#f4a464" if i%3 else "#e5704b")
		leaf.a = sin(t*PI)*0.84
		_air.draw_line(Vector2(x,y).round(),Vector2(x+5*sin(i+clock*4),y+2).round(),leaf,2)
