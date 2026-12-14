extends Node2D
## World-sized scenery. The nave, gatehouse and flags share the street's pixel grid.
const SKY := preload("res://assets/sprites/backgrounds/bell_city/belfry.png")
const HALL := preload("res://assets/sprites/backgrounds/bell_city/hall.png")
const KEEP := preload("res://assets/sprites/backgrounds/bell_city/keep.png")
const CAMP := preload("res://assets/sprites/backgrounds/bell_city/camp.png")
const CHAPEL := preload("res://assets/sprites/backgrounds/bell_city/chapel.png")
const LAMP := preload("res://assets/sprites/furniture/furn_amber_lamp.png")
const TOWER := preload("res://assets/sprites/backgrounds/bell_city/tower.png")
const FLAG := preload("res://assets/sprites/backgrounds/bell_city/flag.png")
const BELL := preload("res://assets/sprites/backgrounds/bell_city/bell.png")
const STALL := preload("res://assets/sprites/backgrounds/bell_city/apothecary.png")
const HANDS := preload("res://assets/sprites/characters/estate_workers.png")
var flags: Array[Sprite2D]=[]
var porters: Array[Sprite2D]=[]
var evacuating := false
var sky: Sprite2D
var ink: ShaderMaterial
var ridge := Node2D.new()
var near := Node2D.new()
var bell := Node2D.new()
var clock := 0.
var muted := false
var warning_left := 0.
var light: Texture2D
var sparks: Array[Vector2]=[]

func _art(parent: Node2D,pic: Texture2D,at: Vector2,scale_by := 1.0,tone := Color.WHITE) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture=pic
	s.scale=Vector2.ONE*scale_by
	s.position=at
	s.offset.y=-pic.get_height()*.5
	s.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	s.modulate=tone
	parent.add_child(s)
	return s

func _glow(parent: Node2D,at: Vector2,radius: float,tone: Color) -> void:
	var halo := _art(parent,light,at,radius/64.,tone)
	halo.offset=Vector2.ZERO
	var blend := CanvasItemMaterial.new()
	blend.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	halo.material=blend

func setup(mouth: Vector2,base: Vector2) -> void:
	position=base
	z_index=-2
	var gradient := GradientTexture2D.new()
	gradient.width=128
	gradient.height=128
	gradient.fill=GradientTexture2D.FILL_RADIAL
	gradient.fill_from=Vector2(.5,.5)
	gradient.fill_to=Vector2(1,.5)
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0.,.24,1.])
	gradient.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,.36),Color.TRANSPARENT])
	light=gradient
	sky=_art(self,SKY,Vector2.ZERO)
	sky.offset=Vector2.ZERO
	sky.z_index=-4
	ink=ShaderMaterial.new()
	ink.shader=preload("res://scripts/effects/bell_vista.gdshader")
	sky.material=ink
	sky.hide()
	ridge.z_index=-2
	add_child(ridge)
	ridge.hide()
	for i in 21:
		var tower := _art(ridge,CHAPEL if i%4==0 else HALL,Vector2(i*210-200,96+sin(i*9.6)*54),1.,Color("#35516e"))
		tower.flip_h=i%2==1
		var foundation := ColorRect.new()
		foundation.mouse_filter=Control.MOUSE_FILTER_IGNORE
		foundation.color=Color("#132940")
		foundation.position=tower.position-Vector2(167,10)
		foundation.size=Vector2(336,390)
		ridge.add_child(foundation)
	for entry in [[103,HALL,2.],[125,HALL,1.],[146,KEEP,1.],[180,CAMP,2.],[212,KEEP,2.],
			[265,HALL,1.],[287,CHAPEL,2.],[332,HALL,2.],[354,HALL,1.],[371,CAMP,1.]]:
		var facade := _art(self,entry[1],Vector2(entry[0]*16,0),entry[2],Color("#d7d6e2"))
		facade.flip_h=entry[0] in [125,332,371]
	_art(self,STALL,Vector2(68*16,0))
	for side in [-1,1]:
		_glow(self,Vector2(68*16+side*44,-54),42,Color(.79,.3,1,.62))
	for x in [132,232]:
		_art(self,TOWER,Vector2(x*16,0)).flip_h=x==232
		_glow(self,Vector2(x*16,-176),78,Color(1,.51,.18,.48))
	for x in [155,175,192,219]:
		flags.append(_art(self,FLAG,Vector2(x*16,-(256 if x==192 else (176 if x==175 else 160))+151)))
	# Unarmed residents pull their carts into shelter on the first alarm.
	var porter := _art(self,HANDS,Vector2.ZERO,1.,Color("#c4adad"))
	porter.hframes=4
	porter.vframes=2
	porter.offset.y=-27
	porters.append(porter)
	for x in [180,202,219,371]:
		var fire := Vector2(x*16+6,-42)
		sparks.append(fire)
		_glow(self,fire,128,Color(1,.36,.08,.55))
	_glow(self,Vector2(287*16,-278),245,Color(1,.48,.16,.34))
	for x in [8,24,40,56,72,360,376,392]:
		_glow(self,Vector2(x*16,84),48,Color(1,.55,.18,.74))
	for x in range(28,379,12):
		var at := Vector2(x*16,-42)
		_art(self,LAMP,at+Vector2(0,12),22./LAMP.get_height())
		_glow(self,at,62,Color(1,.61,.23,.68))
	for at: Vector2 in [mouth-base,Vector2(8*16,0),Vector2(389*16,0)]:
		var portal := Node2D.new()
		add_child(portal)
		portal.position=at
		portal.draw.connect(_arch.bind(portal))
		_glow(portal,Vector2(0,-32),58,Color(.14,.85,.86,.8))
	bell.position=Vector2(146*16,-15*16)
	bell.draw.connect(_draw_bell)
	add_child(bell)
	near.z_index=14
	add_child(near)
	near.draw.connect(_foreground)
	near.hide()

func update_camera(cam: Camera2D,col: float) -> void:
	clock+=get_process_delta_time()
	var center := (cam.get_screen_center_position()-position).round()
	var span := cam.get_viewport_rect().size / cam.zoom
	sky.visible=true
	sky.position=center
	sky.scale=span/SKY.get_size()
	var reveal := smoothstep(9.,31.,col)
	ink.set_shader_parameter("reveal",reveal)
	ink.set_shader_parameter("seconds",clock)
	ink.set_shader_parameter("drift",Vector2(clampf((center.x-640)*.037,0,192),clampf(19.+(center.y+104)*.092,0,48)).floor())
	ridge.visible=true
	ridge.position=Vector2(center.x*.44,center.y*.19+108).round()
	ridge.modulate.a=reveal*.65
	near.visible=true
	near.position=Vector2(-center.x*.19,0).round()
	near.modulate.a=reveal
	near.queue_redraw()
	for i in porters.size():
		var hand := porters[i]
		var home := 173.
		if evacuating:
			hand.flip_h=true
			hand.position.x-=get_process_delta_time()*103.
			hand.modulate.a=maxf(0,hand.modulate.a-get_process_delta_time()*.6)
		else:
			hand.position.x=roundf(home*16+sin(clock*.48+i)*123)
			hand.flip_h=cos(clock*.48+i)<0
		hand.frame=4+int(clock*(11 if evacuating else 6))%4
	if warning_left>0:
		warning_left=maxf(0,warning_left-get_process_delta_time())
		var swing := minf(warning_left,1.)
		if not AudioManager.reduce_flash: bell.rotation=sin(clock*6.)*.035*swing
		bell.modulate=Color.WHITE.lerp(Color(1.6,.65,.5),swing)

func lower_flags() -> void:
	for flag in flags:
		var fall := flag.create_tween().set_parallel()
		fall.tween_property(flag,"position:y",flag.position.y+56,.66).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(flag,"modulate:a",0.,.75)
		fall.tween_property(flag,"rotation",.35,.58)

func cut() -> void:
	muted=true
	bell.queue_redraw()

func warn() -> void:
	warning_left=3.5
	evacuating=true

func _arch(n: Node2D) -> void:
	for r in [30,26,22,18]:
		var c: Color=[Color("#181829"),Color("#6a7585"),Color("#364052"),Color("#131b2b")][(30-r)/4]
		n.draw_circle(Vector2(0,-34),r,c)
		n.draw_rect(Rect2(-r,-34,2*r,34),c)
	for i in 6:
		n.draw_rect(Rect2(-15,-5-i*6,30,2),Color("#528998"))
	n.draw_rect(Rect2(-5,-60,10,12),Color("#ffcf77"))
	n.draw_polyline(PackedVector2Array([Vector2(-6,-31),Vector2(0,-39),Vector2(6,-31)]),Color("#c0ffff"),3)

func _draw_bell() -> void:
	bell.draw_texture(BELL,Vector2(-56,-116),Color("#707887") if muted else Color.WHITE)

func _draw() -> void:
	# Stone voussoirs beneath the approach, interrupted by the drainage gallery.
	for x in range(0,400,16):
		if x>=80 and x<352:
			_tunnel(x*16)
			continue
		var c := Vector2(x*16+128,153)
		draw_rect(Rect2(x*16,23,256,15),Color("#222139"))
		for i in 20:
			var angle := PI+i*PI/20.
			var points := PackedVector2Array()
			for a in [Vector2(angle,129),Vector2(angle+.15,129),Vector2(angle+.15,102),Vector2(angle,102)]:
				points.append((c+Vector2.from_angle(a.x)*a.y).round())
			draw_colored_polygon(points,Color("#393950") if i%3 else Color("#48455b"))
			draw_line(points[0],points[1],Color("#68627a"),3)
			draw_line(points[1],points[2],Color("#211d32"),2)
			draw_line(points[2],points[3],Color("#202336"),5)
		draw_rect(Rect2(x*16-26,144,52,420),Color("#202338"))
		for row in 13:
			var offset := 14 if row%2==0 else 30
			var top := 146+row*16
			draw_rect(Rect2(x*16-26,top,offset,14),Color("#36374f"))
			draw_rect(Rect2(x*16-24+offset,top,48-offset,14),Color("#30324b"))
		for dx in [-28,20]:
			draw_rect(Rect2(x*16+dx,127,8,286),Color("#181829"))
			draw_rect(Rect2(x*16+dx,127,3,286),Color("#57526a"))
		for step in 4:
			var side := 35-step*3
			draw_rect(Rect2(x*16-side,126+step*6,side*2,5),Color("#56556b").darkened(step*.18))
		for dx in range(-25,25,5):
			var height := 22+posmod((x+dx)*23,73)
			for py in range(32,height,4):
				var trail := x*16+dx+sin(py*.08+dx)*4
				draw_rect(Rect2(roundf(trail),py,4,5),Color("#255362") if py%12 else Color("#367273"))
		draw_line(Vector2(c.x,52),Vector2(c.x,82),Color("#101321"),3)
		draw_rect(Rect2(c.x-5,80,10,16),Color("#192233"))
		draw_rect(Rect2(c.x-3,82,6,10),Color("#ffd06b"))
		draw_circle(Vector2(c.x,85),15,Color(1,.55,.18,.1))
	for x in range(26,380,12):
		var post := Vector2((x+2)*16,0)
		draw_rect(Rect2(post.x-3,-63,6,63),Color("#1e192b"))
		draw_rect(Rect2(post.x-9,-64,18,5),Color("#554456"))
		draw_rect(Rect2(post.x-7,-16,14,16),Color("#323043"))
		if x<=74 or x in [230,242,302]:
			for i in 12:
				draw_rect(Rect2(post.x+16*i,-22,4,22),Color("#28273b"))
			draw_rect(Rect2(post.x,-24,192,4),Color("#343346"))
	for post in [86,96,114,123,129,139,149,158,166,178,190,202,209,224,230,266,271,278,300,305,317,328,349,365,373]:
		var ht := 240 if post in [139,149,190,202,278,300] else (160 if post in [96,114,129,158,178,209,224,271,305,328,349] else (96 if post>=365 else 80))
		var px: int=post*16
		draw_rect(Rect2(px-6,-ht,12,ht),Color("#221c2a"))
		draw_rect(Rect2(px-4,-ht,5,ht),Color("#5c4842"))
		for top in [ht-8,ht-18,18]:
			draw_rect(Rect2(px-9,-top,18,5),Color("#836651"))
	for x in range(400):
		draw_rect(Rect2(x*16-8,16,15,9),Color("#2c2c43") if x%3 else Color("#444156"))

func _tunnel(left: int) -> void:
	# A brick culvert. Openings behind the drain lamps are scenery only.
	draw_rect(Rect2(left,24,256,237),Color("#181729"))
	for i in 2:
		var at := Vector2(left+i*128,32)
		draw_rect(Rect2(at,Vector2(123,233)),Color("#242539"))
		for k in 7:
			draw_rect(Rect2(at+Vector2(-8,k*32),Vector2(24,30)),Color("#5a5160"))
		draw_circle(at+Vector2(66,88),45,Color("#101527"))
		draw_rect(Rect2(at+Vector2(21,88),Vector2(90,136)),Color("#101527"))
		for x in 5:
			draw_rect(Rect2(at+Vector2(34+x*16,68),Vector2(4,154)),Color("#333a45"))
		draw_rect(Rect2(at+Vector2(21,88),Vector2(90,5)),Color("#464258"))
		draw_rect(Rect2(at+Vector2(21,187),Vector2(90,4)),Color("#464258"))
		draw_rect(Rect2(at+Vector2(0,221),Vector2(128,5)),Color("#3b6071"))

func _foreground() -> void:
	var cx := -near.position.x/.19
	for x in [510,1390,2460,3200,4550,4860,6120,6770,7190]:
		if absf(x+near.position.x-cx)>700: continue
		var alpha := smoothstep(132.,342.,absf(x+near.position.x-cx))*.7
		var end := -174-posmod(x,175)
		for y in range(-820,end,14):
			near.draw_rect(Rect2(x,y,7,17),Color(Color("#100f20"),alpha),false,2)
			near.draw_rect(Rect2(x+3,y+10,2,10),Color(Color("#211b2b"),alpha))
	for point in sparks:
		var at := point-near.position
		if absf(point.x-cx)>700: continue
		for i in 18:
			var life := fmod(clock*.47+i*.137,1.)
			var offset := Vector2(sin(i*47+life*6.)*(12+life*28),-life*122.)
			near.draw_rect(Rect2((at+offset).round(),Vector2(3,3)),Color(1,.65,.22,1.-life))
	for i in 64:
		var mote := Vector2(fposmod(i*127.2+clock*18,1320)-660,-fposmod(i*77.8+clock*11,520))
		near.draw_rect(Rect2((Vector2(cx,0)+mote-near.position).round(),Vector2(3,3)),Color(.6,.96,1,.38))

