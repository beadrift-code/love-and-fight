extends RefCounted
## Bitmap glyphs keep amounts inside a sentence, including kerning, wrapping and draw_string.
const UNITS := ["\ued01", "\ued02", "\ued03"]
const RIM := [
	"00011111000",
	"00134443200",
	"01344222310",
	"13423321221",
	"14324321121",
	"14324321121",
	"13223321121",
	"13211111221",
	"01232222310",
	"00123332100",
	"00011111000",
]
const METALS := [
	["#66411d","#bc761b","#ffbc22","#fff19a"],
	["#424156","#808da6","#c1d8ed","#f5ffff"],
	["#632a24","#a34629","#ec8543","#ffc18a"],
]
const SIZE := Vector2i(12,0)


static func install() -> void:
	var face := FontFile.new()
	face.fixed_size = 12
	face.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	var page := Image.create(37,12,false,Image.FORMAT_RGBA8)
	for metal in METALS.size():
		for y in RIM.size():
			for x in 11:
				var tone := int(RIM[y][x])
				if tone > 0:
					page.set_pixel(12*metal+x,y,Color(METALS[metal][tone-1]))
		var code: int = UNITS[metal].unicode_at(0)
		face.set_glyph_advance(0,12,code,Vector2(12,0))
		face.set_glyph_size(0,SIZE,code,Vector2(11,11))
		face.set_glyph_offset(0,SIZE,code,Vector2(0,-10))
		face.set_glyph_uv_rect(0,SIZE,code,Rect2(12*metal,0,11,11))
		face.set_glyph_texture_idx(0,SIZE,code,0)
	face.set_texture_image(0,SIZE,0,page)
	face.set_cache_ascent(0,12,10)
	face.set_cache_descent(0,12,2)
	for font: Font in [preload("res://assets/fonts/game_pixel_font.tres"),preload("res://assets/fonts/fusion_pixel_12.ttf")]:
		var stack := font.fallbacks
		stack.push_front(face)
		font.fallbacks = stack


static func amount(copper: int) -> String:
	var v := absi(copper)
	var result := "-" if copper < 0 else ""
	if v >= 100: result += str(v / 100) + UNITS[0]
	if v % 100 >= 10: result += str(v / 10 % 10) + UNITS[1]
	if v % 10 or v == 0: result += str(v % 10) + UNITS[2]
	return result


## A pre-icon save can contain an already formatted receipt. Only convert
## old price suffixes in that line, leaving item names and the save untouched.
static func receipt_text(saved: String) -> String:
	var line := saved.find("\n")
	if line < 0: return saved
	var note := saved.substr(line+1)
	for i in UNITS.size():
		var symbol: String = ["金","银","铜"][i]
		if not symbol in note: continue
		var suffix := RegEx.create_from_string("(?<=[0-9])" + symbol + "(?=$|[0-9\\s　，。])")
		note = suffix.sub(note,UNITS[i],true)
	return saved.left(line+1)+note
