extends RefCounted
## Small, integer-aligned cues shared by the pack, search grid and equipment sockets.
const Face := preload("res://scripts/ui/inventory_skin.gd")
const RING := [Vector2(0,-1),Vector2(.5,-1),Vector2(.8,-.8),Vector2(1,-.5),
	Vector2(1,0),Vector2(1,.5),Vector2(.8,.8),Vector2(.5,1),
	Vector2(0,1),Vector2(-.5,1),Vector2(-.8,.8),Vector2(-1,.5),
	Vector2(-1,0),Vector2(-1,-.5),Vector2(-.8,-.8),Vector2(-.5,-1)]
const SEARCH := ["..ooo....",".ohhho...","oh...ho..","oh....o..","oh...ho..",".ohhhox..","..oooxxx.","......xxx",".......xx"]


static func badge(c: Control, center: Vector2, mark: String, tone: Color) -> void:
	var p := center.round()
	c.draw_rect(Rect2(p-Vector2(5,4),Vector2(11,9)),Face.INK)
	c.draw_rect(Rect2(p-Vector2(4,5),Vector2(9,11)),Face.INK)
	match mark:
		"swap":
			c.draw_rect(Rect2(p+Vector2(-3,-2),Vector2(7,1)),tone)
			c.draw_rect(Rect2(p+Vector2(-3,2),Vector2(7,1)),tone)
			for i in [-1,1]:
				c.draw_rect(Rect2(p+Vector2(i*2,-i*2-1),Vector2(1,3)),tone)
		"block":
			for i in 7:
				for side in [-1,1]:
					c.draw_rect(Rect2(p+Vector2((i-3)*side,i-3),Vector2.ONE),tone)
		"ok":
			for i in 7:
				c.draw_rect(Rect2(p+Vector2(i-3,2-abs(i-2)),Vector2(1,2)),tone)
		_:
			c.draw_rect(Rect2(p-Vector2(3,0),Vector2(7,1)),tone)
			c.draw_rect(Rect2(p-Vector2(0,3),Vector2(1,7)),tone)


static func target(c: Control, box: Rect2, tint: Color, hot: bool) -> void:
	if box.size.x < 5 or box.size.y < 5: return
	c.draw_rect(box,Color(tint,.20 if hot else .09))
	c.draw_rect(box.grow(-1),Color(tint,.75 if hot else .46),false,1)
	Face.corners(c,box,tint)
	if hot and minf(box.size.x,box.size.y)>=14:
		var x := floorf(box.get_center().x)
		for i in 3: c.draw_rect(Rect2(x-3+i,box.position.y+i,7-2*i,1),tint)


static func seal(c: Control, box: Rect2, unknown: Texture2D, busy: bool, elapsed: float) -> void:
	var p := box.get_center().floor()
	var side := minf(box.size.x,box.size.y)
	var base := Color("#352d32") if busy else Color("#282638")
	Face.slot(c,box,base,Color("#70523e") if busy else Color("#514755"))
	if side>=15:
		var inner := box.grow(-3)
		for i in range(0,int(inner.size.x)-1,4):
			for y in [inner.position.y,inner.end.y-1]:
				c.draw_rect(Rect2(inner.position.x+i,y,2,1),Color("#65504a" if busy else "#474053"))
	if not busy:
		var s := minf(12,side-2)
		c.draw_texture_rect(unknown,Rect2((p-Vector2.ONE*s*.5).round(),Vector2.ONE*s),false,Color("#aca4af"))
		return
	# Elapsed time drives a travelling light. Neither quality nor search duration is read here.
	var head := int(elapsed*14) % RING.size()
	var tint := Face.GOLD
	if not AudioManager.reduce_flash and side>=15:
		var y := box.position.y+2+floorf((box.size.y-5)*(.5+.5*sin(elapsed*5)))
		c.draw_rect(Rect2(box.position.x+2,y,box.size.x-4,1),Color(tint,.37))
	Face.corners(c,box,tint)
	if side<13:
		c.draw_texture_rect(unknown,box.grow(-1),false,tint)
		c.draw_rect(Rect2(p+(RING[head]*floorf((side-1)*.5)).round(),Vector2.ONE),Face.PAPER)
		return
	var radius := minf(14,floorf((side-3)*.5))
	for i in 10:
		var at: Vector2 = p+(RING[posmod(head-i,16)]*radius).round()
		c.draw_rect(Rect2(at,Vector2.ONE*(2 if i<3 else 1)),tint.lerp(base,i*.08))
	for y in SEARCH.size():
		for x in SEARCH[y].length():
			var token: String = SEARCH[y][x]
			if token==".": continue
			c.draw_rect(Rect2(p+Vector2(x-4,y-4),Vector2.ONE),Face.PAPER if token=="h" else (Face.Chrome.BRONZE if token=="x" else tint))


static func arrival(c: Control, box: Rect2, tone: Color, remaining: float) -> void:
	var fade := clampf(remaining/.28,0.0,1.0)
	var accent := tone.lerp(Face.PAPER,.33)
	c.draw_rect(box.grow(-1),Color(tone,fade*.15))
	Face.corners(c,box,Color(accent,fade))
	if AudioManager.reduce_flash: return
	var t := 1.0-clampf(remaining/.48,0.0,1.0)
	var x := box.position.x+1+floorf((box.size.x-3)*t)
	c.draw_rect(Rect2(x,box.position.y+1,1,box.size.y-2),Color(accent,sin(PI*t)*.62))
	var reach := floorf((box.size.x-2)*.5*(1-t))
	if reach>0:
		for start in [box.position.x+1,box.end.x-1-reach]:
			c.draw_rect(Rect2(start,box.end.y-2,reach,1),Color(accent,fade))
