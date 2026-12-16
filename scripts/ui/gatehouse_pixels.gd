extends RefCounted
## Native pixels for the appraisal table. Bake the wood, stitches and bevels
## once, independently of the visitor, price and underlying item's rarity.
const Coins := preload("res://scripts/ui/coin_glyphs.gd")
const INK := Color("#100f1b")
const GOLD := Color("#c99752")
const LIGHT := Color("#f8dfab")
const PANEL := Color("#151926")
var table: Texture2D
var coins: Array[Texture2D] = []
var faces := {}
var icons: Array[Texture2D] = []


func _init(with_table := true) -> void:
	for i in 3:
		var stamp := Image.create(13,14,false,Image.FORMAT_RGBA8)
		for y in 11:
			for x in 11:
				var shade := int(Coins.RIM[y][x])
				if shade==0: continue
				stamp.set_pixel(x+1,y+2,INK)
				stamp.set_pixel(x+1,y+1,Color(Coins.METALS[i][shade-1]))
		coins.append(ImageTexture.create_from_image(stamp))
	if not with_table: return
	for edge in [Color("#b8cee2"),LIGHT]:
		var glass := Image.create(17,17,false,Image.FORMAT_RGBA8)
		for y in 17:
			for x in 17:
				var d := Vector2(x-10,y-6).length()
				if d<6: glass.set_pixel(x,y,INK)
				if d<5: glass.set_pixel(x,y,edge if d>3.3 else Color("#55789b"))
				if y>9 and x+y in [15,16,17] and x<7: glass.set_pixel(x,y,edge if x+y==16 else INK)
		glass.fill_rect(Rect2i(8,4,2,2),Color.WHITE)
		icons.append(ImageTexture.create_from_image(glass))
	for i in 2:
		var inlaid := Image.create(31,17,false,Image.FORMAT_RGBA8)
		inlaid.blit_rect(icons[i].get_image(),Rect2i(0,0,17,17),Vector2i(13,0))
		icons.append(ImageTexture.create_from_image(inlaid))
	table = _table()


static func _cut(img: Image,r: Rect2i,cut: int,ink: Color) -> void:
	for y in r.size.y:
		var edge := maxi(0,cut-mini(y,r.size.y-y-1))
		img.fill_rect(Rect2i(r.position.x+edge,r.position.y+y,r.size.x-2*edge,1),ink)


func _table() -> Texture2D:
	var img := Image.create(640,360,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed=8726
	var wood := [Color("#753d29"),Color("#643324"),Color("#89472d"),Color("#763d29"),Color("#74392b"),Color("#6d3626"),Color("#79402e")]
	for i in wood.size():
		var top := i*52-9
		var base: Color = wood[i]
		img.fill_rect(Rect2i(0,top,440,52),base)
		for j in 196:
			var y := top+rng.randi_range(2,49)
			var x := rng.randi_range(-36,439)
			var tone := base.lerp(Color("#e69950") if j%3==0 else Color("#251522"),rng.randf_range(.06,.29))
			var run := rng.randi_range(4,52)
			img.fill_rect(Rect2i(x,y,run,1+j%3),tone)
			if j%4==1: img.fill_rect(Rect2i(x+run-1,y-1,run/3,1),tone)
		img.fill_rect(Rect2i(0,top,440,1),base.lightened(.12))
		img.fill_rect(Rect2i(0,top+49,440,3),Color("#261320"))
		img.fill_rect(Rect2i(0,top+51,440,1),Color("#120e18"))
	var mat := Rect2i(17,56,405,246)
	_cut(img,Rect2i(16,60,408,247),11,Color("#241523"))
	_cut(img,mat,10,Color("#0b1419"))
	_cut(img,mat.grow(-2),10,Color("#294345"))
	_cut(img,mat.grow(-4),9,Color("#0c252a"))
	for y in 360:
		for x in 440:
			var pos := Vector2((x-206)/289.0,(y-154)/310.0)
			var tone := img.get_pixel(x,y)
			if tone.g>tone.r and x>20 and x<418 and y>59 and y<298:
				tone = tone.lerp(Color("#22605a"),.26+rng.randf_range(-.055,.055))
			var shade := clampf(pos.length_squared()*.63 + .08*(y/360.0),.0,.74)
			img.set_pixel(x,y,tone.lerp(Color("#100f1a"),snappedf(shade,.045)))
	for x in range(36,404,7):
		for y in [65,292]: img.fill_rect(Rect2i(x,y,4,1),Color("#a37d4a"))
	for y in range(76,283,7):
		for x in [26,412]: img.fill_rect(Rect2i(x,y,1,4),Color("#927249"))
	for sx in [-1,1]:
		for sy in [-1,1]:
			for i in 10:
				img.set_pixel(219+sx*(193-i),(65 if sy<0 else 292)+sy*(i-10),GOLD)
	img.fill_rect(Rect2i(440,0,200,360),INK)
	img.fill_rect(Rect2i(442,2,196,356),GOLD)
	img.fill_rect(Rect2i(444,4,192,352),PANEL)
	for x in [445,634]:
		for y in [5,354]:
			var dx := 1 if x<500 else -1
			var dy := 1 if y<100 else -1
			for i in 11:
				img.set_pixel(x+dx*i,y+dy*(10-i),GOLD)
				img.set_pixel(x+dx*i,y+dy*3,GOLD)
				img.set_pixel(x+dx*3,y+dy*i,GOLD)
	return ImageTexture.create_from_image(img)


func plate(kind: int, state: String) -> StyleBoxTexture:
	var key := str(kind)+state
	if faces.has(key): return faces[key]
	var down := state=="pressed"
	var bg: Color = [Color("#344c69"),Color("#c99a50"),Color("#653437"),Color("#202838")][kind]
	var rim: Color = [Color("#8caaca"),Color("#ffdf92"),Color("#df8174"),Color("#b5864a")][kind]
	if state=="hover": bg=bg.lightened(.12)
	if down: bg=bg.darkened(.12)
	if state=="disabled":
		bg=Color("#282a37")
		rim=Color("#565468")
	var img := Image.create(24,24,false,Image.FORMAT_RGBA8)
	var r := Rect2i(0,2 if down else 0,24,22)
	_cut(img,Rect2i(0,2,24,22),5,INK)
	_cut(img,r,5,INK)
	_cut(img,r.grow(-1),4,rim.darkened(.5))
	_cut(img,r.grow(-2),4,rim)
	_cut(img,r.grow(-3),3,bg.darkened(.24))
	_cut(img,r.grow(-4),2,bg)
	img.fill_rect(Rect2i(6,r.position.y+2,12,1),rim.lightened(.4))
	img.fill_rect(Rect2i(6,r.position.y+4,12,1),bg.lightened(.18))
	var box := StyleBoxTexture.new()
	box.texture=ImageTexture.create_from_image(img)
	box.set_texture_margin_all(8)
	box.set_content_margin_all(0)
	box.content_margin_top=2 if down else 0
	box.content_margin_bottom=0 if down else 2
	faces[key]=box
	return box


func style_button(b: Button, role: int) -> void:
	if b.get_meta("counter_face",-1)==role: return
	b.set_meta("counter_face",role)
	b.material=null
	var ink := Color("#271613") if role==1 else (Color("#ffd2c5") if role==2 else Color("#f7e5c5"))
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		b.add_theme_stylebox_override(state,plate(role,"pressed" if state=="hover_pressed" else state))
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("#abb0bd") if state=="disabled" else ink)
	var box := InventorySkin.flat(Color.TRANSPARENT,LIGHT,0,0)
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	b.add_theme_stylebox_override("focus",box)
	b.add_theme_color_override("font_focus_color",ink)
	b.add_theme_constant_override("outline_size",0)
	b.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	b.add_theme_font_override("font",preload("res://scripts/ui/estate_desk.gd").FONT)
	b.add_theme_font_size_override("font_size",12)
	b.clip_text=true
	b.custom_minimum_size=Vector2.ZERO
