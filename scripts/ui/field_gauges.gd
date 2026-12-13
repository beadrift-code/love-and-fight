extends RefCounted
## Native-pixel art for live gauges. No game state, polling or timers here.
const Chrome := InventorySkin.Chrome
const HEART := [
	"..bbbb...bbbb..",
	".bggggb.bggggb.",
	"bgrrrrgmgrrrrgb",
	"brrhhrrlrrhhrrb",
	"brrhrrrlrrrhrrb",
	"brlllrrrrrlllrb",
	".brrlllrrlllrb.",
	"..bmrrrrrrrmb..",
	"...bmmrrrmmb...",
	"....bmmmmmb....",
	".....bmmmb.....",
	"......bgb......",
	".......b.......",
]
const CLOCK := [
	"..gggggg..",
	"..sg..gs..",
	"...gmmg...",
	"....gm....",
	"....sg....",
	"...g..g...",
	"..sg.mgs..",
	"..gmmmmg..",
	"..gggggg..",
	"..........",
]
static var _art := {}


static func icon(heart: bool) -> Texture2D:
	if _art.has(heart): return _art[heart]
	var pattern: Array = HEART if heart else CLOCK
	var colors := {"b":Chrome.INK,"g":Chrome.GOLD,"r":Color("#d74150"),"l":Color("#ff7965"),"m":Color("#912537") if heart else Chrome.MINT,"s":Chrome.BRONZE,"h":Chrome.BONE}
	var tile := Image.create(pattern[0].length(),pattern.size(),false,Image.FORMAT_RGBA8)
	for y in pattern.size():
		for x in pattern[y].length():
			var c: String=pattern[y][x]
			if c in colors: tile.set_pixel(x,y,colors[c])
	_art[heart]=ImageTexture.create_from_image(tile)
	return _art[heart]


static func enamel(fill: ColorRect) -> void:
	fill.draw.connect(func():
		if fill.size.x<=0: return
		fill.draw_rect(Rect2(0,0,fill.size.x,1),Color("#ffd99a85"))
		if fill.size.y>4:
			fill.draw_rect(Rect2(0,1,fill.size.x,2),Color("#ff9b7435"))
			fill.draw_rect(Rect2(0,fill.size.y-2,fill.size.x,2),Color("#330e215c"))
			fill.draw_rect(Rect2(fill.size.x-1,0,1,fill.size.y),Color("#ffdc9a78")))


static func stamina_ticks(canvas: Control, step: float) -> void:
	if step<=0: return
	# One full span is one roll at the current accessory-adjusted cost.
	var width := canvas.size.x-2
	var x := step
	while x<.999:
		canvas.draw_rect(Rect2(roundf(width*x)+1,1,1,canvas.size.y-2),Chrome.INK)
		x+=step


static func rounds(canvas: Control, count: int, capacity: int, tone: Color) -> void:
	if capacity<=0: return
	# Larger capacities become a continuous track instead of sub-pixel ticks.
	var w := floori(canvas.size.x)
	var y := floorf(canvas.size.y*.5)-3
	if capacity*3>w:
		canvas.draw_rect(Rect2(0,y+1,w,4),Chrome.LINE)
		canvas.draw_rect(Rect2(0,y+1,roundf(float(w)*count/capacity),4),tone)
		return
	var span := mini(7,floori(float(w)/capacity))
	var start := w-span*capacity
	for i in capacity:
		var x := start+i*span
		var color := tone if i<count else Chrome.LINE
		canvas.draw_rect(Rect2(x,y+1,span-2,5),color.darkened(.15))
		canvas.draw_rect(Rect2(x,y+1,span-2,1),color.lightened(.18))
		if span>=5: canvas.draw_rect(Rect2(x+1,y,span-4,1),color)
		canvas.draw_rect(Rect2(x,y+7,span-2,1),color.darkened(.25))


static func slot(box: Control, selected: bool) -> void:
	var rect := Rect2(Vector2.ZERO,box.size)
	var edge := Chrome.GOLD if selected else Color("#655862")
	box.draw_rect(rect.grow(-1),Color("#4a3432") if selected else Color("#1d1e2df0"))
	box.draw_rect(Rect2(2,2,box.size.x-4,1),edge.darkened(.38))
	box.draw_rect(Rect2(2,box.size.y-3,box.size.x-4,1),Chrome.INK)
	InventorySkin.corners(box,rect,edge)
	if selected:
		var mid := floorf(box.size.x*.5)
		for y in 3: box.draw_rect(Rect2(mid-3+y,box.size.y-1+y,7-2*y,1),Chrome.GOLD)
