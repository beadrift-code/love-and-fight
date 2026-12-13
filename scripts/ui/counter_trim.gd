extends RefCounted
## Pixel cutwork for the two trading rooms. All marks use the game's 640×360 grid.
## The centre tiles. Corner studs, the brass lip and the stepped silhouette stay at 1:1.
enum { WALNUT, FELT, VELVET, GILT, IRON }
const COLORS := [
	["#211619","#38221b","#46291b","#58301e","#78462a"],
	["#0b1919","#0e2521","#112c26","#16332b","#214237"],
	["#1c0e1a","#2c101d","#35121f","#421825","#622035"],
	["#431b12","#682615","#78321b","#8f3f1c","#b96a2d"],
	["#151316","#1a181a","#211d1e","#2c2728","#3c3330"]
]
const METAL := ["#160e13","#3a1a14","#68331b","#9e5c2b","#d49246","#ffcf79","#fff0b3"]
static var _tiles := {}
static var _frames := {}


static func _tile(kind: int, ornate: bool) -> Texture2D:
	var key := kind * 2 + int(ornate)
	if _tiles.has(key): return _tiles[key]
	var extent := 52
	var image := Image.create(extent,extent,false,Image.FORMAT_RGBA8)
	var surface: Array = COLORS[kind]
	var rim := 7 if ornate else 5
	# Thin irregular threads through the felt, longer veins through the wood.
	for y in extent:
		for x in extent:
			var u := mini(x,extent-1-x)
			var v := mini(y,extent-1-y)
			var cut := 5 if ornate else 3
			var d := mini(mini(u,v),floori((u+v-cut)*0.6))
			if d<0: continue
			var lit := y<extent/2 if v<=u else x<extent/2
			var color: Color
			if d<rim:
				var metals := ([0,3,2,1,4,2,1] if lit else [0,1,2,1,3,1,0]) if ornate else ([0,4,2,1,1] if lit else [0,2,1,2,0])
				var band := int(metals[d])
				if d==1 and lit and (x*7+y*3)%23<4: band+=1
				if d==1 and u<8 and v<8: band=5 if lit else 3
				if ornate and d==4 and u+v<19: band+=1
				color = Color(METAL[band])
			else:
				var weave := (x*37+y*79+x*y*3)%101
				var tone := 2
				if weave<7: tone=3
				elif weave>92: tone=1
				if kind in [WALNUT,GILT] and ((x/7+3*y)%11==0): tone=3
				if d==rim: tone=0 if lit else 4
				elif d==rim+1 and lit: tone=1
				color = Color(surface[tone])
			image.set_pixel(x,y,color)
	# Small forged joints, shaded from the lamp above, with a single bright facet.
	for right in [false,true]:
		for bottom in [false,true]:
			var sx := -1 if right else 1
			var sy := -1 if bottom else 1
			var corner := Vector2i(extent-1 if right else 0,extent-1 if bottom else 0)
			for mark in ([[3,6,3],[4,5,4],[5,4,4],[6,3,4],[3,7,2],[6,4,3],[7,3,3],
					[5,5,5],[6,6,0],[6,7,0],[7,6,0],[7,7,3],[8,7,2],[7,8,2],[6,8,1],[8,6,1],
					[7,9,2],[7,10,4],[7,11,3],[7,13,4],[9,7,2],[10,7,4],[11,7,3],[13,7,4]]
					if ornate else [[3,3,3],[4,3,4],[3,4,3],[5,3,2],[3,5,2],[4,4,5],[5,5,1]]):
				var at := corner+Vector2i(sx*mark[0],sy*mark[1])
				image.set_pixelv(at,Color(METAL[mark[2]]))
			if ornate:
				var pin := corner+Vector2i(sx*7,sy*7)
				image.set_pixelv(pin,Color(METAL[5]))
				image.set_pixelv(pin+Vector2i.DOWN,Color(METAL[2]))
	var texture := ImageTexture.create_from_image(image)
	_tiles[key]=texture
	return texture


static func frame(kind: int, ornate := false, x := 0, y := 0, tint := Color.WHITE, down := false) -> StyleBoxTexture:
	var key := [kind,ornate,x,y,tint,down]
	if _frames.has(key): return _frames[key]
	var box := StyleBoxTexture.new()
	box.texture = _tile(kind,ornate)
	box.modulate_color = tint
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		box.set_texture_margin(edge,14 if ornate else 7)
		box.set_content_margin(edge,x if edge in [SIDE_LEFT,SIDE_RIGHT] else y)
	if down:
		box.content_margin_top=y+1
		box.content_margin_bottom=y-1
	_frames[key]=box
	return box


static func mount(button: Button, kind: int, ornate := false, x := 2, y := 1) -> void:
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_stylebox_override("normal",frame(kind,ornate,x,y))
	button.add_theme_stylebox_override("hover",frame(kind,ornate,x,y,Color(1.35,1.3,1.2)))
	var press := frame(kind,ornate,x,y,Color(0.84,0.82,0.8),true)
	button.add_theme_stylebox_override("pressed",press)
	button.add_theme_stylebox_override("hover_pressed",press)
	button.add_theme_stylebox_override("disabled",frame(IRON,ornate,x,y,Color(0.8,0.8,0.8)))
	# A lit metal edge, leaving the original fabric, icon and lettering visible.
	var focus := frame(kind,ornate,x,y,Color(1.65,1.58,1.36)).duplicate() as StyleBoxTexture
	focus.draw_center=false
	button.add_theme_stylebox_override("focus",focus)
	button.add_theme_color_override("font_disabled_color",Color("#988574"))


static func divider(host: CanvasItem, center: Vector2, half: int) -> void:
	for sign_x in [-1,1]:
		var start := 5 if sign_x>0 else -half
		host.draw_rect(Rect2(center+Vector2(start,1),Vector2(half-4,1)),Color("#150e0d"))
		host.draw_rect(Rect2(center+Vector2(start,0),Vector2(half-4,1)),Color("#89613a"))
		host.draw_rect(Rect2(center+Vector2(half*sign_x,-1),Vector2(1,3)),Color("#dfa45e"))
		host.draw_rect(Rect2(center+Vector2(sign_x*6,-1),Vector2(1,3)),Color("#edb565"))
	for i in range(-2,3):
		var radius := 2-absi(i)
		host.draw_rect(Rect2(center+Vector2(-radius,i),Vector2(radius*2+1,1)),Color("#efb965") if i<=0 else Color("#995528"))
	host.draw_rect(Rect2(center,Vector2.ONE),Color("#54230c"))
