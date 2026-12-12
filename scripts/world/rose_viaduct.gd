extends Node2D
## The rescue route is a viaduct. Its stone piers follow the collision grid.
const VIEW := preload("res://assets/sprites/backgrounds/rose_viaduct.png")
const ARCH := preload("res://assets/sprites/furniture/viaduct_arch.png")
const IRON := Color("17182b")
const SHADE := Color("101325")
const RIM := Color("52546b")
const BRASS := Color("a57749")
const GOLD := Color("ffd281")
const BAYS := [76, 82, 90, 98, 106, 114, 122, 130, 139]
const LAMPS := [79,86,92,105,117,125,133]
const BYPASS := Rect2i(94,7,10,1)
var _cam: Camera2D
var _distant := Sprite2D.new()
var _dust := Node2D.new()
var _clock := 0.0
var _halo: Texture2D

static func level(x: int) -> int:
	return 10 + clampi((x-82)/8,0,6)


func setup(camera: Camera2D) -> void:
	_cam = camera
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = -1
	_distant.texture = VIEW
	_distant.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var span := camera.get_viewport_rect().size / camera.zoom
	_distant.scale = Vector2.ONE * maxf((span.x + 164.0) / VIEW.get_width(), (span.y + 32.0) / VIEW.get_height())
	_distant.modulate = Color(0.54,0.63,0.77)
	_distant.z_index = -3
	add_child(_distant)
	_halo = AtmosphereEngine._make_soft_bloom_texture()
	_dust.z_index = 7
	_dust.draw.connect(_draw_air)
	add_child(_dust)
	_process(0)


func _process(delta: float) -> void:
	_clock += delta
	var center := _cam.get_screen_center_position()
	_distant.position = (center + Vector2(clampf((1620-center.x)*0.23,-82,82),13)).round()
	_dust.queue_redraw()


func _draw_air() -> void:
	var center := _cam.get_screen_center_position()
	for i in 86:
		var p := Vector2(1180 + fposmod(131*i+_clock*5,1110),fposmod(53*i-_clock*(3+i%5),355)-70)
		if absf(p.x-center.x) > _cam.get_viewport_rect().size.x / (2.0 * _cam.zoom.x): continue
		p.x += sin(i+_clock*0.91)*4.0
		var light := 0.45+0.38*sin(2.4*_clock+i*13)
		var warm := Color(1,0.79,0.42,light)
		_dust.draw_rect(Rect2(p.round(),Vector2(1+i%2,1)),warm)
		if i%5 == 0:
			_dust.draw_texture_rect(_halo,Rect2(p-Vector2(5,5),Vector2(10,10)),false,warm)
	for x in LAMPS:
		var lamp := Vector2(x*16,level(x)*16-60)
		var r := 36.0 + sin(_clock*4.7+x)*1.8 + cos(_clock*8+x)
		_dust.draw_texture_rect(_halo,Rect2(lamp-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(1,.42,.08,.52))
		_dust.draw_rect(Rect2(lamp-Vector2(2,3),Vector2(4,7)),Color("fff6b1"))


func _draw() -> void:
	for x in [BYPASS.position.x*16+4,BYPASS.end.x*16-4]:
		draw_rect(Rect2(x,-200,2,BYPASS.position.y*16+200),IRON)
		for j in range(-200,BYPASS.position.y*16,5):
			draw_rect(Rect2(x-1,j,4,3),IRON)
			draw_rect(Rect2(x,j,1,2),BRASS)
	# The first ledge is a single jump up from the deck.
	draw_line(Vector2(92*16,128),Vector2(94*16,144),IRON,3)
	draw_line(Vector2(94*16,112),Vector2(94*16,144),IRON,3)
	# Deep cornices and receding arch ribs. No opaque plane below the playable surface.
	for i in BAYS.size()-1:
		var x := int(BAYS[i])*16
		var span := (int(BAYS[i+1])-int(BAYS[i]))*16
		var y := level(BAYS[i])*16
		for side in [0,span-13]:
			draw_rect(Rect2(x+side,y+134,13,300),SHADE)
		draw_texture_rect_region(ARCH, Rect2(x-1,y+14,span+2,126),Rect2(6,11,1524,1002),Color(.94,.90,.93))
		for j in range(0,span,8):
			draw_rect(Rect2(x+j,y+22,5,3),Color("343047"))
			# Wrought iron balustrade with a cold edge above the warm deck.
			draw_rect(Rect2(x+j,y-17,2,18),IRON)
			draw_rect(Rect2(x+j,y-12,2,3),BRASS)
			if j%32 == 0:
				draw_rect(Rect2(x+j-1,y-20,4,20),IRON)
				draw_rect(Rect2(x+j-1,y-21,4,2),RIM)
		draw_rect(Rect2(x,y-17,span,3),IRON)
		draw_rect(Rect2(x,y-17,span,1),RIM)
	for lamp_index in LAMPS.size():
		var x: int = LAMPS[lamp_index]
		var p := Vector2(x*16,level(x)*16)
		draw_rect(Rect2(p+Vector2(-2,-82),Vector2(4,82)),IRON)
		draw_rect(Rect2(p+Vector2(-2,-78),Vector2(1,76)),BRASS)
		for j in [-76,-43,-12,-6]:
			draw_rect(Rect2(p+Vector2(-4,j),Vector2(8,3)),IRON)
			draw_rect(Rect2(p+Vector2(-4,j),Vector2(8,1)),BRASS)
		draw_rect(Rect2(p+Vector2(-6,-69),Vector2(12,18)),IRON)
		draw_rect(Rect2(p+Vector2(-4,-65),Vector2(8,10)),Color("ef8c31"))
		for j in [-68,-54]:
			draw_rect(Rect2(p+Vector2(-7,j),Vector2(14,1)),GOLD)
		for side in [-1,1]:
			draw_line(p+Vector2(0,-74),p+Vector2(8*side,-68),IRON,2)
			draw_line(p+Vector2(0,-36),p+Vector2(12*side,-17),IRON,2)
		if lamp_index+1 < LAMPS.size():
			var next_x: int = LAMPS[lamp_index+1]
			var next_y := level(next_x)*16
			var span := (next_x-x)*16
			for j in range(0,span,3):
				var u := float(j)/span
				var a := Vector2(16*x+j,lerpf(p.y,next_y,u)-78+53*u*(1-u)).round()
				draw_rect(Rect2(a,Vector2(4,2)),IRON)
				if j%9==0: draw_rect(Rect2(a,Vector2(2,1)),BRASS)
	# The mine ends at massive stone abutments.
	for x in [76*16-160,139*16]:
		draw_rect(Rect2(x,-200,160,800),SHADE)
		for j in 40:
			for k in 5:
				draw_rect(Rect2(x+k*32+1,j*20-200,30,18),Color("282339") if (k+j)%3 else IRON)
