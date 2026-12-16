extends RefCounted
## Stamps are hand-pixelled at 13x13. Scale in whole cells on the clock face.
const DIES := {
	"find_lens_grinding_jig":[
		"......x......","......x......","..x..xxx..x..","...x..x..x...",
		"....x.x.x....","..xx.xxx.xx..","xxx.xxoxx.xxx","..xx.xxx.xx..",
		"....x.x.x....","...x..x..x...","..x..xxx..x..","......x......","......x......"],
	"find_escapement_model":[
		".....xxx.....","....x...x....",".....xxx.....","...xx...xx...",
		"..x...x...x..",".x....x....x.",".x....x....x.",".xx...ox..xx.",
		".x......x..x.",".x.........x.","..x.......x..","...xx...xx...",".....xxx....."],
	"find_choir_lark":[
		".........xxx.","......xxxxxx.","...xxxxxxx.x.","...xxxx....x.",
		"...x.......x.","...x.......x.","...x.......x.","...x.....xxx.",
		"...x....xxox.","...x....xxx..",".xxx.........","xxox.........","xxx.........."]
}


static func ink(finish: Dictionary) -> Color:
	match int(finish.get("grade",0)):
		3:return Color("#ffcd66")
		2:return Color("#76eadc")
		_:return Color("#b7cadd")


static func stamp(c: CanvasItem,p: Vector2,id: String,finish: Dictionary,scale: int=1,wipe: float=1.) -> void:
	if finish.is_empty(): return
	var hue:=ink(finish)
	var o:=(p-Vector2.ONE*6*scale).floor()
	if not finish.mark:
		for i in int(finish.grade):
			for y in range(-3,4):
				var width:=3-absi(y)
				var x:=i*6-3*(int(finish.grade)-1)
				c.draw_rect(Rect2(p+Vector2(x-width,y)*scale,Vector2(width*2+1,1)*scale),hue if y<=0 else hue.darkened(.36))
		return
	var rows:Array=DIES[id]
	for y in mini(13,ceili(wipe*13)):
		for x in 13:
			if rows[y][x]==".":continue
			var at:=o+Vector2(x,y)*scale
			c.draw_rect(Rect2(at,Vector2.ONE*scale),Color.WHITE if rows[y][x]=="o" else Color("#ffe595") if y<=6 else Color("#e79548"))


static func badge(c: CanvasItem,p: Vector2,id: String,finish: Dictionary) -> void:
	if finish.is_empty(): return
	var at:=p.floor()
	c.draw_rect(Rect2(at-Vector2(8,8),Vector2(17,17)),Color("#100f18"))
	c.draw_rect(Rect2(at-Vector2(8,8),Vector2(17,17)),ink(finish).darkened(.47),false,1)
	stamp(c,at,id,finish)
