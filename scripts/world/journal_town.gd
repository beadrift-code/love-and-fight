extends RefCounted
## Painted behind actors. Keep the door crests, roofline and landing edges readable.
const Ink := preload("res://scripts/ui/journal_ink.gd")
const J := preload("res://scripts/data/lord_journal.gd")
const DARK := Color("#271925")
const METAL := Color("#aa6c42")
const LIGHT := Color("#ffdc87")
const Lamp := preload("res://assets/sprites/furniture/furn_amber_lamp.png")


static func paint(c: Node2D,t: float) -> void:
	var rank := J.town()
	if rank==0: return
	for x: int in [1270,1516]:
		_standard(c,x,rank)
	if rank>=2:
		_swags(c,1270,1516,t,rank)
	if rank>=3:
		for x: int in [471,707,950,1176]:
			c.draw_texture_rect(Lamp,Rect2(x,-48,24,48),false)
		_swags(c,474,703,t,rank)
	if rank>=4:
		_swags(c,1676,1918,t,rank)
		for i in 12:
			var p := Vector2(1284+posmod(43*i,211)+sin(t*2+i)*6,-24-posmod(i*67+roundi(t*13),96)).round()
			c.draw_rect(Rect2(p,Vector2(2,2)),Color("#ffc057").lerp(Color("#fffcc600"),.5+.43*sin(t*3+i)))
	var n := 0
	for k: String in ["steward"]+J.FRIENDS:
		if GameState.journal.choices.get(k,"")!="square": continue
		_exhibit(c,1296+36*n,k)
		n+=1


static func _standard(c: Node2D,x: int,level: int) -> void:
	c.draw_rect(Rect2(x-4,-142,9,142),DARK)
	c.draw_rect(Rect2(x-2,-142,5,142),METAL)
	c.draw_rect(Rect2(x-2,-142,1,125),LIGHT)
	for i in 3:
		c.draw_rect(Rect2(x-7-i*2,-18+i*6,15+i*4,6),DARK)
		c.draw_rect(Rect2(x-6-i*2,-17+i*6,13+i*4,2),METAL)
	c.draw_rect(Rect2(x-18,-132,37,5),DARK)
	c.draw_rect(Rect2(x-17,-131,35,2),LIGHT)
	var dye: Color=[DARK,Color("#376458"),Color("#34697b"),Color("#883744"),Color("#5a427f")][level]
	for i in range(-13,14):
		var tone := DARK if absi(i)==13 else (METAL if absi(i)==11 else dye.darkened(.08*posmod(i/3,4)))
		var h := 51-absi(i)
		c.draw_rect(Rect2(x+i,-127,1,h),tone)
		c.draw_rect(Rect2(x+i,-130+h,1,2),LIGHT)
	Ink.glyph(c,Vector2(x,-109),"star" if level>=4 else "quill",LIGHT,2)
	Ink.glyph(c,Vector2(x,-143),"star",LIGHT)


static func _swags(c: Node2D,a: int,b: int,t: float,rank: int) -> void:
	var prev := Vector2(a,-128)
	for i in range(1,13):
		var at := Vector2(lerpf(a,b,i/12.0),-128+24*sin(i*PI/12)).round()
		c.draw_line(prev,at,DARK,2)
		c.draw_line(prev-Vector2.DOWN,at-Vector2.DOWN,METAL)
		prev=at
		if i in [1,11,12]: continue
		var sway := roundi(sin(t*2+i*.65)*2)
		if rank>=3 and i%3==0:
			c.draw_texture_rect(Lamp,Rect2(at+Vector2(sway-6,0),Vector2(12,24)),false)
			c.draw_rect(Rect2(at+Vector2(sway-2,5),Vector2(5,6)),LIGHT)
		else:
			var color: Color=[Color("#b55043"),Color("#367069"),Color("#d89d51")][i%3]
			for step in 6:
				var p := at+Vector2(step-6+roundf(sway*step*.2),step*2)
				c.draw_rect(Rect2(p,Vector2(13-step*2,2)),color if step>0 else LIGHT)


static func _exhibit(c: Node2D,x: int,k: String) -> void:
	var col := Ink.dye(k)
	c.draw_rect(Rect2(x-14,-33,28,34),DARK)
	c.draw_rect(Rect2(x-12,-31,24,29),col.darkened(.65))
	c.draw_rect(Rect2(x-10,-29,20,20),Color("#384353"))
	c.draw_rect(Rect2(x-13,-32,26,2),METAL)
	c.draw_rect(Rect2(x-13,-8,26,2),LIGHT)
	c.draw_rect(Rect2(x-5,-5,10,2),col)
	var tex := InventorySkin.item_icon(J.ENDINGS[k][0])
	if tex!=null:
		var span := (tex.get_size()*(18.0/maxf(tex.get_width(),tex.get_height()))).round()
		c.draw_texture_rect(tex,Rect2((Vector2(x,-19)-span*.5).round(),span),false)
	c.draw_line(Vector2(x-9,-20),Vector2(x-2,-28),Color("#ffffff59"),2)
