extends RefCounted
## 7 × 7 single-pixel insignia. A shield is structural, a crest links matching pieces.
const MASKS := {
	"light":[28,99,65,34,34,20,8], "medium":[28,127,73,42,42,28,8],
	"heavy":[127,127,85,127,62,28,8], "explorer":[12,26,41,72,16,32,64],
	"blood":[8,8,28,62,47,63,30], "holy":[8,28,8,127,8,8,8],
	"hunter":[65,99,62,85,54,28,8], "guard":[8,54,127,93,62,28,8],
	"shadow":[3,15,30,60,48,32,64], "crafts":[8,93,54,99,54,93,8],
	"helmet":[28,62,127,99,119,99,65],"armor":[99,119,127,62,54,62,62],
	"legs":[127,119,119,102,102,102,99]
}
const TONES := {
	"light":"aedcbd","medium":"e2c591","heavy":"b8cee8","explorer":"ffc664",
	"blood":"ff7174","holy":"fff1ab","hunter":"b2db8c","guard":"87c8ee",
	"shadow":"d0a5fe","crafts":"efa86a"
}

static func color(key: String) -> Color:
	return Color(TONES.get(key,"ffe4b6"))


static func paint(canvas: CanvasItem, at: Vector2, key: String, tint: Color, framed := true) -> void:
	if not MASKS.has(key): return
	var rows: Array = MASKS[key]
	if framed:
		canvas.draw_rect(Rect2(at-Vector2.ONE,Vector2(9,9)),Color("18121ceb"))
	for y in 7:
		for x in 7:
			if int(rows[y]) & (64>>x):
				var shade := tint.lightened(.18) if y<2 else (tint.darkened(.18) if y>4 else tint)
				canvas.draw_rect(Rect2(at+Vector2(x,y),Vector2.ONE),shade)


static func corners(canvas: Control, box: Rect2, piece: ItemInstance, d: Dictionary) -> void:
	if box.size.x<22 or box.size.y<20: return
	var broken := piece.durability<=0
	var dull := Color("97868b")
	paint(canvas,box.position+Vector2(2,4),d.cut,dull if broken else color(d.cut))
	paint(canvas,box.position+Vector2(box.size.x-9,4),d.trait,dull if broken else color(d.trait))
	if broken:
		canvas.draw_line(box.end-Vector2(10,4),box.end-Vector2(4,10),Color("fa6258"),2)


static func badge(parent: Control,key: String) -> void:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(9,11)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func(): paint(icon,Vector2(1,floorf((icon.size.y-7)/2)),key,color(key)))
	parent.add_child(icon)
