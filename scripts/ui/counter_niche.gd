extends RefCounted
## Small stepped alcove in logical pixels. The middle stays quiet for item art.
const Showcase := preload("res://scripts/ui/item_showcase.gd")
const INK := Color("#110f19")
const LIGHT := {"smith":Color("#d6793d"),"alchemy":Color("#5cc9ae"),"furniture":Color("#d5ac65")}


static func draw(c: Control, trade: String, heat := 0.0) -> void:
	var w := int(c.size.x)
	var h := int(c.size.y)
	if w<44 or h<40: return
	var light: Color = LIGHT.get(trade,LIGHT.smith)
	var stone := Color("#25232d").lerp(light,.055)
	c.draw_rect(Rect2(0,0,w,h),INK)
	for y in range(1,h-10,10):
		var x := 1 if y%20==1 else -12
		while x<w-1:
			var start := maxi(x,1)
			var width := mini(x+24,w-1)-start
			var block := stone.darkened(.08+float((x*5+y*7+100)%5)*.036)
			c.draw_rect(Rect2(start,y,width,9),block)
			c.draw_rect(Rect2(start,y,width,1),block.lightened(.03))
			x+=25
	for i in range(8):
		var inset := 6+i*2
		if w<=2*inset or h<=inset+12: break
		c.draw_rect(Rect2(inset,2+i,w-2*inset,h-i-14),Color("#13121b",.15))
	for s in [0,1]:
		var x := 2 if s==0 else w-11
		c.draw_rect(Rect2(x,1,9,h-12),Color("#15131c"))
		c.draw_rect(Rect2(x+2,1,4,h-12),stone)
		for i in 5:
			var shift := i*(i+1)
			c.draw_rect(Rect2(x+(shift if s==0 else -shift),16-i*4,9+i*2,4),stone)
		for y in [15,h-17]:
			c.draw_rect(Rect2(x-1,y,11,3),light.darkened(.66))
			c.draw_rect(Rect2(x,y,9,1),light.darkened(.38))
		var wick := x+4
		var base := floori(h*.48)
		for j in range(4,0,-1):
			var span := j*3
			c.draw_rect(Rect2(maxi(0,wick-span),base-span-4,mini(span,wick)+mini(w-wick,span),span*2),Color(light,.06+.06*heat))
		c.draw_rect(Rect2(wick-3,base,7,2),light.darkened(.4))
		c.draw_rect(Rect2(wick-1,base-6,3,6),light)
		c.draw_rect(Rect2(wick,base-8,1,6),Color("#fff0ba"))
		c.draw_rect(Rect2(wick-1,base+2,3,5),INK)
		if trade=="alchemy":
			c.draw_rect(Rect2(wick-2,base-4,5,4),light)
		if trade=="furniture":
			for k in 3:
				c.draw_rect(Rect2(x+2+k*2,22,1,maxi(1,base-32)),light.darkened(.68))
	for j in 4:
		c.draw_rect(Rect2(1,h-12+3*j,w-2,3),light.darkened(.65+.08*j))
		c.draw_rect(Rect2(1,h-10+3*j,w-2,1),INK)
	var wide := floori(w*.31)
	var mid := floori(w*.5)
	for j in 3:
		c.draw_rect(Rect2(mid-wide+j*3,h-15+j*3,2*wide-j*6,3),[light.darkened(.43),stone,INK][j])
	if trade=="smith":
		for i in range(-wide+12,wide-10,4):
			var t := float((i+wide)*17%13)/13.0
			c.draw_rect(Rect2(mid+i,h-8,3,2),light.darkened((1-t)*.5).lerp(Color("#ffe6a0"),heat*t))


static func exhibit(c: Control, art: Texture2D, tint := Color.WHITE) -> void:
	if not art or c.size.y<30: return
	var rect := Showcase.fit(art,Rect2(14,5,c.size.x-28,c.size.y-20))
	c.draw_texture_rect(art,Rect2(rect.position+Vector2(1,3),rect.size),false,Color("#07060cc0"))
	c.draw_texture_rect(art,rect,false,tint)
