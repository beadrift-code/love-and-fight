extends RefCounted
## Drawing only. Each effect consumes the live attack's origin, direction and clock.
const COLORS := {"mini_spider_queen":Color("da8aff"),"mini_fungal_colossus":Color("7fffd5"),
	"mini_crimson_duke":Color("ff365f"),"boss_warden":Color("5fd6ff")}
const LIGHT := Color("fff9ce")
const HALO := preload("res://assets/sprites/ui/ui_treasure_glow.png")

static func glow(c: CanvasItem,p: Vector2,size: Vector2,ink: Color,a: float) -> void:
	c.draw_texture_rect(HALO,Rect2(p-size*.5,size),false,Color(ink,a))

static func flare(c: CanvasItem,p: Vector2,r: float,ink: Color,a: float) -> void:
	var x := Vector2(r,0)
	var y := Vector2(0,r*1.5)
	c.draw_line(p-x,p+x,Color(ink,a))
	c.draw_line(p-y,p+y,Color(ink,a))
	c.draw_rect(Rect2(p.round()-Vector2.ONE,Vector2(2,2)),Color(LIGHT,a))

static func missile(c: CanvasItem,kind: String,frame: int,small: bool) -> void:
	var ink: Color = COLORS[kind]
	var span := 14.0 if small else 23.0
	glow(c,Vector2.ZERO,Vector2(span*2.6,span*2.6),ink,.85)
	var tail := Vector2(-span,0)
	var tip := Vector2(6,0)
	var offset := sin(frame*PI*.5)
	var shadow := Color(ink,0.24)
	for side: int in [-1,1]:
		var up := Vector2(0,side)
		var bend := Vector2(-5,side*(5+offset))
		match kind:
			"mini_spider_queen":
				c.draw_line(tail+up*4,bend,Color(ink,.63))
				c.draw_line(bend,tip,shadow,3)
				c.draw_line(bend,tip,ink,1)
				c.draw_line(bend,Vector2(-8,0),LIGHT)
				c.draw_line(Vector2(-12,0),tail,Color(ink,.55))
			"mini_fungal_colossus":
				c.draw_circle(Vector2.ZERO,6,shadow)
				c.draw_circle(Vector2.ZERO,5,ink)
				for j in 4:
					var ray := Vector2.from_angle((j+frame*.20)*PI/4)*side
					c.draw_line(ray*4,ray*7,ink,2)
					c.draw_circle(ray*7,1.5,LIGHT)
					c.draw_circle(tail*(.4+j*.18)+up*(2+offset*j),1,Color(ink,1.0-j*.2))
			"mini_crimson_duke":
				var end := Vector2(-9+offset,side*13)
				var arc := PackedVector2Array([end,Vector2(3,side*7),tip,Vector2(-2,side*5)])
				c.draw_colored_polygon(arc,ink)
				c.draw_polyline(PackedVector2Array([end,arc[1],tip]),LIGHT,1.2)
				c.draw_line(end,tail+up*8,Color(ink,.65))
				c.draw_line(tail,tip,ink,2)
			"boss_warden":
				var pts := PackedVector2Array([tail+up*(2+offset),Vector2(-14,side*4),Vector2(-8,side*2),bend,tip])
				c.draw_polyline(pts,Color(ink,.56),3)
				c.draw_polyline(pts,LIGHT,1)
				c.draw_line(Vector2(-6,0),bend,Color("ffc971"),2)
	if kind=="mini_fungal_colossus":
		c.draw_circle(Vector2.ZERO,4,Color("286263"))
		c.draw_circle(Vector2.ZERO,3,Color("ffc747"))
	else:
		c.draw_line(tail*.7,tip,ink,3)
		c.draw_line(Vector2(-7,0),tip,LIGHT,1)
	flare(c,Vector2.ZERO,2.0+offset,Color.WHITE,.94)

static func gather(c: CanvasItem,kind: String,p: Vector2,charge: float,release: bool) -> void:
	var ink: Color = COLORS[kind]
	var a := (1.0-charge) if release else (.38+.6*charge)
	var r := (9+charge*36) if release else (30-charge*21)
	glow(c,p,Vector2.ONE*(62+charge*37),ink,a)
	for i in 10:
		var dir := Vector2.from_angle(i*TAU/10+charge*.9)
		var v := p+dir*r
		c.draw_line(v,v+dir*(5+5*sin(i*9)),Color(ink,a),2)
		if i%2==0: flare(c,v,2,ink,a)
		c.draw_arc(p,r,i*TAU/10,i*TAU/10+.35,4,Color(LIGHT,a*.8))
	flare(c,p,3+a*4,LIGHT,a)

static func cut(c: CanvasItem,a: Vector2,b: Vector2,width: float,fade: float) -> void:
	var axis := a.direction_to(b)
	var normal := axis.orthogonal()
	var red := Color("ff2955")
	var age := 1.0 - fade
	# Keep the contact flash within the announced band, with two tapering
	# curved afterimages and a bright travelling point on the cut.
	c.draw_line(a,b,Color(red,.22*fade),width)
	c.draw_line(a,b,Color(red,.64*fade),width*.30*fade)
	c.draw_line(a,b,Color("fffcd1",fade),1+fade*2)
	for flank: float in [-1.0,1.0]:
		var last := a
		for i in 22:
			var u := (i+1)/22.0
			var bend := width * (.18 + .28 * age) * sin(u * PI)
			var next := a.lerp(b,u)+normal*flank*bend
			c.draw_line(last,next,Color("ff8a88",fade*.9),1+2*fade*sin(u*PI))
			if i%3==1:
				var spark := next+normal*flank*width*.32*age
				c.draw_line(next,spark,Color(red,fade),1)
				flare(c,spark,1.2+1.6*absf(sin(i*4)),Color("ffc587"),fade)
			last = next
	var point := a.lerp(b,smoothstep(0.0,.62,age))
	glow(c,point,Vector2(54,54),red,fade)
	flare(c,point,8.0*fade,LIGHT,fade)


static func impact(c: CanvasItem,kind: String,box: Rect2,fade: float) -> void:
	if fade<=0.0 or not box.has_area(): return
	var ink: Color = COLORS[kind]
	var center := box.get_center()
	var foot := Vector2(center.x,box.end.y-2)
	var t := 1.0-fade
	glow(c,center,box.size*1.22,ink,.92*fade)
	match kind:
		"boss_warden":
			for branch in 3:
				var path := PackedVector2Array()
				for i in 19:
					var u := i/18.0
					var noise := sin(i*42.7+floorf(t*7.0)*6.8+branch*2)
					var jitter := (noise*.17+(branch-1)*.24)*box.size.x*sin(PI*u)
					path.append(Vector2(center.x+jitter,lerpf(box.position.y,foot.y,u)).round())
				c.draw_polyline(path,Color(ink,.48*fade),8 if branch==1 else 4)
				c.draw_polyline(path,Color("eeffff",fade),3 if branch==1 else 1)
				flare(c,path[4+branch*4],5,ink,fade)
			glow(c,foot,Vector2(box.size.x*2,76),LIGHT,fade)
		"mini_spider_queen":
			for i in 5:
				var p := foot+Vector2((i-2)*box.size.x*.18,0)
				var end := p+Vector2((2-i)*5,-box.size.y*(.96-.18*absi(i-2))*sqrt(fade))
				c.draw_colored_polygon(PackedVector2Array([p-Vector2(5,0),p+Vector2(5,0),end]),Color("6d2b87",fade))
				c.draw_line(p-Vector2(3,0),end,Color(ink,fade),2)
				c.draw_line(p,end,Color(LIGHT,fade))
		"mini_fungal_colossus":
			for i in 15:
				var p := center+Vector2.from_angle(i*2.4)*box.size*(.12+t*.31)
				c.draw_circle(p,4*fade,Color(ink,fade))
				c.draw_circle(p,2*fade,Color("ffefa2",fade))
		"mini_crimson_duke":
			cut(c,Vector2(center.x,box.position.y),foot,box.size.x,fade)
	for i in 9:
		var ray := Vector2.from_angle(-PI*(i+1)/10)*Vector2(box.size.x*.45,minf(box.size.y,42))
		var pos := foot+ray*t
		c.draw_line(pos,pos+ray*.18,Color(ink,fade),2)
