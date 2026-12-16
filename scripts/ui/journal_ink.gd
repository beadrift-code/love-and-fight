extends RefCounted
## Integer pixel glyphs. Shape as well as colour changes with the state.
const G := preload("res://scripts/ui/gear_ui.gd")
const J := preload("res://scripts/data/lord_journal.gd")
const DYES := {"smith":"#dc895c","alchemy":"#7ac9b3","furniture":"#efbd74","auction":"#e091b1","gatehouse":"#a5c883","steward":"#9bb0de",
	"vivian":"#ec8694","arachne":"#cfa4f2","luna":"#80cfec","ignis":"#f19062","celine":"#d9c1ff","events":"#f38472","survey":"#72c7b8"}
const MARKS := {
	"rose":["...xx.xx...","..x##x##x..",".x#o####ox.",".x##ox##ox.","..xo##oox..","...xooox...","....x#x....",".x##x#x.xx.","..xoo#x#x..","....x#xx...",".....x....."],
	"letter":["...........","..xxxxxxx..",".x######xx.",".x#o###o#x.",".x##o#o##x.",".x###o###x.",".x##o#o##x.",".x#o###o#x.",".x#######x.","..xxxxxxx..","..........."],
	"scroll":["..xxxxxxxx.",".x######x#x",".x#x#####xx","..x#ooo#x..","..x#####x..","..x#oo##x..","..x#####x..",".xxxxxx#x..","x####x##x..",".xxxxxxx...","..........."],
	"quill":[".......xxx.",".....xx##x.","....x###ox.","...x###oox.","..x##oxxx..","..x#ox#x...","..xoxxx....","..xxx......",".xx........","xx.........","..........."],
	"seal":["...xxxxx...","..x#####x..",".x#######x.",".x#####o#x.",".x#o##o##x.",".x##oo###x.","..x#####x..","..xxxxxxx..","..x#xxx#x..","..xx...xx..","..........."],
	"clock":[".xxxxxxxxx.",".x#######x.","..x#####x..","..xo###ox..","...x###x...","....x#x....","...x#o#x...","..x##o##x..","..x#####x..",".x#######x.",".xxxxxxxxx."],
	"star":[".....x.....","....x#x....","....x#x....","...x###x...",".xx##o##xx.","x###ooo###x",".xx##o##xx.","...x###x...","....x#x....","....x#x....",".....x....."]
}


static func dye(key: String) -> Color:
	return Color(DYES.get(key,"#eac484"))


static func glyph(c: CanvasItem,center: Vector2,mark: String,tone: Color,unit := 1) -> void:
	var shape: Array = MARKS[mark]
	var p := center.round()-Vector2(5,5)*unit
	for y in shape.size():
		for x in shape[y].length():
			var cell: String=shape[y][x]
			if cell==".": continue
			var col := G.INK if cell=="x" else (tone.darkened(.58) if cell=="o" else tone.lerp(G.WHITE,.34 if y<3 else .03))
			c.draw_rect(Rect2(p+Vector2(x,y)*unit,Vector2.ONE*unit),col)


# Contract tiles and their pinned pages use the same object or action.
static func job_icon(q: Dictionary) -> Texture2D:
	if not str(q.get("item","")).is_empty(): return InventorySkin.item_icon(q.item)
	match str(q.qtype):
		"reforge": return InventorySkin.item_icon("ore_iron")
		"return_ore": return InventorySkin.item_icon("ore_copper")
		"mine_ores": return InventorySkin.symbol("pickaxe")
		"open_containers","return_curio": return InventorySkin.symbol("search")
		"reach_depth": return InventorySkin.symbol("lantern")
	return InventorySkin.symbol("primary" if str(q.qtype).begins_with("kill") else "bag")


static func symbol(k: String) -> String:
	if J.done(k): return "star"
	if J.ready(k): return "seal"
	if k=="events": return "clock"
	if not J.locked(k).is_empty(): return "letter"
	return "quill" if k in J.FRIENDS else "scroll"


static func tone(mark: String) -> Color:
	return {"quill":Color("#daafff"),"clock":G.LOSS,"letter":G.QUIET,"seal":G.MINT}.get(mark,G.GOLD)


static func portrait(k: String, pleased := false) -> Texture2D:
	var face := AtlasTexture.new()
	if k in J.FRIENDS:
		face.atlas=load(ItemDB.get_girl(k).portrait)
		face.region=Rect2(128 if pleased else 0,0,128,160)
	elif k in ["smith","alchemy","furniture"]:
		face.atlas=preload("res://assets/sprites/portraits/market_merchants.png")
		face.region=Rect2(104*J.TRADERS.find(k),0,104,104)
	elif k=="auction":
		face.atlas=preload("res://assets/sprites/auction/auctioneer.png")
		face.region=Rect2(1024 if pleased else 0,0,512,630)
	elif k=="gatehouse": return preload("res://assets/sprites/portraits/estate_appraiser.png")
	elif k=="steward": return preload("res://assets/sprites/portraits/estate_steward.png")
	else: return InventorySkin.item_preview(J.owner_item(k))
	face.filter_clip=true
	return face


static func seal(c: CanvasItem, p: Vector2, r: int, col: Color) -> void:
	for dir in [-1,1]:
		for y in 13:
			var v := p+Vector2(dir*(6+floori(y*.3)),r-5+y)
			c.draw_rect(Rect2(v-Vector2(4,0),Vector2(9,1)),G.INK)
			c.draw_rect(Rect2(v-Vector2(3,0),Vector2(7,1)),Color("#9a3946"))
	for rim in [0,2,3,5]:
		var w: int = r-rim
		var paint: Color = [G.INK,null,G.GOLD,col.darkened(.45),null,col][rim]
		for y in range(-w,w+1):
			var dx := mini(w,w+int(w*.45)-absi(y))
			c.draw_rect(Rect2(p.x-dx,p.y+y,2*dx+1,1),paint)
	glyph(c,p,"star",G.GOLD,2)


static func folio(c: Control, dye_color: Color) -> void:
	# Leather cover, shadow at the binding, and stitched page edges.
	c.draw_rect(Rect2(19,16,602,329),Color("#160f18"))
	c.draw_rect(Rect2(21,18,598,325),Color("#49332d"))
	c.draw_rect(Rect2(24,20,592,319),Color("#231f24"))
	c.draw_rect(Rect2(26,22,159,315),Color("#201e23"))
	c.draw_rect(Rect2(194,22,419,315),Color("#282328"))
	for i in 6:
		c.draw_rect(Rect2(184+i*2,22,2,315),Color("#0b0b13",.75-absf(2.5-i)*.22))
	for y in range(31,336,12):
		c.draw_rect(Rect2(189,y,1,6),Color("#967058"))
	for y in [42,127,228,311]:
		c.draw_rect(Rect2(182,y,16,5),Color("#130f16"))
		c.draw_rect(Rect2(183,y+1,14,2),Color("#957252"))
	c.draw_rect(Rect2(537,18,14,5),dye_color.darkened(.35))
	InventorySkin.step_frame(c,Rect2(22,18,596,323),Color("#80664e"))
