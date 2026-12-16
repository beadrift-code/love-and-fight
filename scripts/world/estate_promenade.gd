extends Node2D
## Street-level details share the door and shaft coordinates of EstateStreet.
const Street := preload("res://scripts/world/estate_street.gd")
const LAMP := preload("res://assets/sprites/furniture/furn_amber_lamp.png")
const VASE := preload("res://assets/sprites/furniture/furn_rose_vase.png")
const CASK := preload("res://assets/sprites/furniture/prop_barrel.png")
const SEALS := preload("res://assets/sprites/ui/ui_counter_seals.png")
const LAMP_TILES := [26, 42, 58, 74, 121, 145, 165]
var auction_open := false
var map_width := 0
var clock := 0.0
var _lamps := Node2D.new()
var _air := Node2D.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lamps.z_index = -2
	add_child(_lamps)
	_lamps.draw.connect(_draw_gas_lamps)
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
			draw_rect(Rect2(start,16+j*4,width,4),Color(0.064,0.050,0.098,0.28+0.72*smoothstep(0,26,j)))
		draw_rect(Rect2(start,144,width,800),Color("#110d19"))
		for x in range(start+64,start+width-48,144):
			_arch(x)
		# 精雕维多利亚石砌路缘、排水格栅与石缝青苔
		draw_rect(Rect2(start,14,width,2),Color("#5f5266"))
		draw_rect(Rect2(start,16,width,3),Color("#1b1524"))
		draw_rect(Rect2(start,19,width,2),Color("#8c6b5d"))
		draw_rect(Rect2(start,21,width,5),Color("#3a2b3b"))
		draw_rect(Rect2(start,26,width,4),Color("#1d1626"))
		for sx in range(start, start + width, 24):
			draw_rect(Rect2(sx, 14, 1, 12), Color("#201829"))
			if (sx / 24) % 3 == 0:
				draw_rect(Rect2(sx + 3, 15, 14, 1), Color("#7b6d82"))
				draw_rect(Rect2(sx + 2, 18, 4, 2), Color("#3b5245"))
				draw_rect(Rect2(sx + 5, 20, 3, 2), Color("#2d4037"))
			if (sx / 24) % 9 == 4:
				draw_rect(Rect2(sx + 4, 15, 16, 6), Color("#15111c"))
				draw_rect(Rect2(sx + 4, 15, 16, 1), Color("#63576b"))
				for bar in range(4):
					draw_rect(Rect2(sx + 6 + bar * 4, 16, 2, 4), Color("#3a3242"))

	# 哥特石砌阶梯护墙 + 铸铁尖顶围栏 + 垂挂常春藤（完全遮蔽早期 16x16 粗方块边坡）
	for side: int in [-1,1]:
		var edge := 0 if side == 1 else map_width
		for i in Street.RIDGE.size():
			var x := edge + (i if side==1 else -i-1)*16
			var y := -int(Street.RIDGE[i])*16
			draw_rect(Rect2(x, y + 2, 16, 28 - y), Color("#221b2b"))
			draw_rect(Rect2(x, 26, 16, 900), Color("#110d19"))
			var row := 0
			for by in range(y + 8, 24, 8):
				var off := (row % 2) * 8
				draw_rect(Rect2(x, by, 16, 1), Color("#16111e"))
				draw_rect(Rect2(x + off, by, 1, 8), Color("#16111e"))
				if (i + row) % 3 == 0:
					draw_rect(Rect2(x + 2, by + 2, 11, 4), Color("#30283d"))
					draw_rect(Rect2(x + 2, by + 2, 11, 1), Color("#463c54"))
				elif (i + row) % 4 == 1:
					draw_rect(Rect2(x + 1, by + 2, 12, 4), Color("#282133"))
				row += 1
			# 顶部石压顶与哥特铁艺栏杆
			draw_rect(Rect2(x - 1, y, 18, 6), Color("#4c4257"))
			draw_rect(Rect2(x - 1, y, 18, 2), Color("#7a6c85"))
			draw_rect(Rect2(x, y + 6, 16, 2), Color("#181320"))
			draw_rect(Rect2(x, y - 9, 16, 2), Color("#241e2e"))
			for rail_x in [3, 11]:
				draw_rect(Rect2(x + rail_x, y - 12, 2, 12), Color("#1c1724"))
				draw_rect(Rect2(x + rail_x, y - 13, 2, 2), Color("#584c66"))
			# 垂挂青苔常春藤与暗红枯叶点缀
			for j in 3:
				var vx := x + 2 + j * 5
				var vine_len := 10 + ((i * 7 + j * 11) % 22)
				draw_rect(Rect2(vx, y + 3, 2, vine_len), Color("#2b4238"))
				for vy in range(4, vine_len, 5):
					draw_rect(Rect2(vx - 1 + (vy % 2) * 2, y + 3 + vy, 3, 3), Color("#3e5c4b" if (i + vy) % 2 == 0 else "#4f6e52"))
					if (i + j + vy) % 7 == 0:
						draw_rect(Rect2(vx, y + 3 + vy, 2, 2), Color("#8c444a"))
			if i % 3 == 0:
				var tree := preload("res://assets/sprites/furniture/estate_trees.png")
				draw_texture_rect_region(tree, Rect2(x - 34, y - 91, 74, 96), Rect2(i % 2 * 74, 0, 74, 96), Color("#85708a"))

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
			draw_circle(Vector2(post,-34),30-r*3,Color(1,0.54,0.18,0.048))
		for i in (1+EstateBusiness.level("gate")):
			var x := post + side*(30+i*44)
			draw_rect(Rect2(x-19,-13,38,13),Color("#3b2122"))
			draw_rect(Rect2(x-20,-13,40,3),Color("#a26b43"))
			draw_texture_rect(VASE,Rect2(x-14,-32,28,28),false)


func _draw_gas_lamps() -> void:
	for lx: int in LAMP_TILES:
		var cx := float(lx) * 16.0 + 8.0
		# 石座与铸铁灯柱
		_lamps.draw_rect(Rect2(cx - 5, -6, 10, 6), Color("#3a3245"))
		_lamps.draw_rect(Rect2(cx - 4, -6, 8, 1), Color("#6f627d"))
		_lamps.draw_rect(Rect2(cx - 3, -14, 6, 8), Color("#25202e"))
		_lamps.draw_rect(Rect2(cx - 2, -58, 4, 44), Color("#1d1926"))
		_lamps.draw_rect(Rect2(cx - 1, -58, 1, 44), Color("#494059"))
		# 顶部矛尖饰与双臂横梁
		_lamps.draw_rect(Rect2(cx - 1, -67, 2, 9), Color("#362f42"))
		_lamps.draw_rect(Rect2(cx - 13, -55, 26, 2), Color("#241f2e"))
		_lamps.draw_rect(Rect2(cx - 12, -55, 24, 1), Color("#594d69"))
		for side: int in [-1, 1]:
			_lamps.draw_line(Vector2(cx + side * 2, -47), Vector2(cx + side * 10, -54), Color("#2c2638"), 2.0)
			var gx := cx + side * 11
			_lamps.draw_rect(Rect2(gx - 4, -60, 8, 2), Color("#1f1a29"))
			_lamps.draw_rect(Rect2(gx - 3, -62, 6, 2), Color("#3d354a"))
			_lamps.draw_rect(Rect2(gx - 3, -58, 6, 7), Color("#e6933a"))
			_lamps.draw_rect(Rect2(gx - 2, -57, 4, 5), Color("#ffd97d"))
			_lamps.draw_rect(Rect2(gx - 1, -56, 2, 3), Color("#fff6d4"))
			_lamps.draw_rect(Rect2(gx - 3, -51, 6, 2), Color("#1f1a29"))


func _arch(x: int) -> void:
	var center := Vector2(x,86)
	draw_rect(Rect2(x-44,86,88,30),Color("#120e1a"))
	for band in [[49,"#16111c"],[46,"#5c4752"],[42,"#2f2331"],[38,"#120e1a"]]:
		draw_arc(center,band[0],PI,TAU,24,Color(band[1]),5)
	for i in 13:
		var dir := Vector2.RIGHT.rotated(i*PI/12+PI)
		draw_line(center+dir*40,center+dir*49,Color("#241b2a"),2)
	draw_rect(Rect2(x-6,33,12,14),Color("#78585b"))
	draw_rect(Rect2(x-5,35,10,12),Color("#462f3d"))
	draw_circle(center,37,Color("#16111f"))
	for i in 5:
		var xx := x+(i-2)*13
		draw_rect(Rect2(xx-2,50+abs(i-2)*5,4,51),Color("#221a29"))
		draw_rect(Rect2(xx-2,50+abs(i-2)*5,1,43),Color("#3a2c40"))
	for i in 9:
		var root := Vector2(x+51+i*3,26)
		var length := 5+int((sin(x*0.7+i*2.5)+1)*13)
		draw_line(root,root+Vector2(-2,length),Color("#19161f"),2)
		for j in range(1,length,6):
			draw_rect(Rect2(root+Vector2(-j%5,j),Vector2(4,4)),Color("#364d3f" if (i+j)%3 else "#506b50"))


func _draw_air() -> void:
	# 雨后鹅卵石水洼与路灯/炉火暖金倒影（随时间微幅荡漾）
	var puddle_lights := [
		[23.0, Color(1.0, 0.72, 0.30), 46.0],
		[26.5, Color(1.0, 0.74, 0.34), 38.0],
		[33.0, Color(1.0, 0.46, 0.16), 44.0],
		[42.5, Color(1.0, 0.74, 0.34), 36.0],
		[58.5, Color(1.0, 0.74, 0.34), 36.0],
		[66.0, Color(0.28, 0.90, 0.76), 34.0],
		[74.5, Color(1.0, 0.74, 0.34), 36.0],
		[101.0, Color(1.0, 0.74, 0.38), 54.0],
		[121.5, Color(1.0, 0.74, 0.34), 36.0],
		[145.5, Color(1.0, 0.74, 0.34), 36.0],
	]
	for pd: Array in puddle_lights:
		var px := float(pd[0]) * 16.0
		var col: Color = pd[1]
		var pw := float(pd[2])
		var shimmer := 0.82 + 0.18 * sin(clock * 3.1 + px * 0.05)
		_air.draw_rect(Rect2(px - pw * 0.5, 3, pw, 7), Color(0.11, 0.11, 0.19, 0.55))
		_air.draw_rect(Rect2(px - pw * 0.42, 4, pw * 0.84, 5), Color(0.22, 0.24, 0.38, 0.36))
		_air.draw_rect(Rect2(px - pw * 0.30, 5, pw * 0.60, 3), Color(col.r, col.g, col.b, 0.28 * shimmer))
		var glint_x := px - pw * 0.16 + sin(clock * 2.4 + px) * 2.0
		_air.draw_rect(Rect2(glint_x, 6, pw * 0.32, 1), Color(1.0, 0.92, 0.72, 0.52 * shimmer))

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
