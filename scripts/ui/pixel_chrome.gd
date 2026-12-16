extends RefCounted
## One logical pixel is 2 or 3 screen pixels. Keep button metrics identical in every state.
# 60 / 30 / 10: quiet surfaces, readable content, one decision accent.
# Never bake a navigation cursor into the selected or paid state.
const FOCUS := Color("#e3edf6")
const STEEL := Color("#4c5361")
const COPPER := Color("#67462f")
const INK := Color("#0e101a")
const FACE := Color("#1c202b")
const WELL := Color("#141824")
const SLOT := Color("#242a38")
const LINE := Color("#393f50")
const BRONZE := Color("#ab8254")
const GOLD := Color("#f1c886")
const BONE := Color("#f4ead8")
const SILVER := Color("#c6c3ca")
const QUIET := Color("#999bad")
const MINT := Color("#90dabd")
const LOSS := Color("#ff9b91")
const FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const THEME := preload("res://assets/ui_theme.tres")
static var _frames := {}
static var _faces := {}
static var _icons := {}


static func _box(tile: Image, rim: int, x: int, y: int, press := false) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(tile)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_texture_margin(side,rim)
		style.set_content_margin(side,x if side in [SIDE_LEFT,SIDE_RIGHT] else y)
	if press:
		style.content_margin_top += 1
		style.content_margin_bottom -= 1
	return style


static func panel(x := 8, y := 8, small := false, fill := FACE) -> StyleBoxTexture:
	var key := [x,y,small,fill]
	if _frames.has(key): return _frames[key]
	var tile := Image.create(32,32,false,Image.FORMAT_RGBA8)
	var cut := 3 if small else 5
	for j in 32:
		for i in 32:
			var u := mini(i,31-i)
			var v := mini(j,31-j)
			var d := u+v
			if d<cut: continue
			var edge := mini(u,v)
			var color := fill
			if edge==0 or d==cut: color=INK
			elif edge==1 or d==cut+1:
				color=Color("#665541") if j<16 else Color("#483e34")
				if d<=cut+7: color=BRONZE if d>cut+3 else Color("#c9aa74")
			elif edge==2: color=INK
			elif j==3: color=fill.lightened(.085)
			if not small:
				if edge==3 and d>=10 and d<15: color=Color("#766047")
				if edge==3 and d==10: color=BRONZE
				if u==4 and v==4: color=BRONZE
				if u==5 and v==5: color=INK
			tile.set_pixel(i,j,color)
	_frames[key]=_box(tile,9 if small else 15,x,y)
	return _frames[key]


# Tabs keep an amber underline. Focus uses only the four corners, so moving the
# cursor never makes a different page look selected. CTA text stays light.
static func face(role: String, state: String, x := 6, y := 2) -> StyleBoxTexture:
	var key := [role,state,x,y]
	if _faces.has(key): return _faces[key]
	var tab := role in ["tab","current"]
	var lit := role=="current"
	var major := role=="commit"
	var ledger := role in ["brass","steel"]
	var down := state=="pressed"
	var disabled := state=="disabled"
	var body := Color("#68432d") if major else (Color("#473334") if lit else (WELL if tab else Color("#292e3c")))
	var edge := Color("#c49058") if major else (GOLD if lit else Color("#515868"))
	if ledger:
		body = Color("#37302b") if role=="brass" else Color("#222634")
		edge = Color("#ae986e") if role=="brass" else Color("#474d5d")
	if state=="hover":
		body=body.lightened(.065)
		edge=GOLD if major or lit else SILVER
	elif down:
		body=body.darkened(.19)
		edge=GOLD if major or lit else SILVER
	elif disabled:
		body=WELL
		edge=Color("#393b4b")
	var tile := Image.create(16,16,false,Image.FORMAT_RGBA8)
	for j in 16:
		for i in 16:
			var u := mini(i,15-i)
			var v := mini(j,15-j)
			var d := u+v
			if d<2: continue
			var color := body
			if state=="focus":
				if (mini(u,v)==0 and d<=5) or d==2: tile.set_pixel(i,j,FOCUS)
				continue
			if d==2 or mini(u,v)==0:
				color=edge if not tab or j>=14 else body
			elif j==1: color=INK if down else body.lightened(.10)
			elif j==14: color=edge if tab and lit and not disabled else body.darkened(.39)
			elif u==2 and v==2 and not tab and not disabled: color=GOLD if major else edge
			if major and not disabled and d==3 and mini(u,v)==1: color=GOLD
			if ledger and not disabled:
				if u==1 and v>=2: color = body.darkened(.32)
				if j==1 and u>=2: color = INK if down else edge.darkened(.16)
				if j==13 and u>=2: color = body.darkened(.20)
				if u==3 and v==3: color = edge.lightened(.16)
				if u+v==3 and mini(u,v)==1: color = edge.lightened(.26)
			tile.set_pixel(i,j,color)
	var box := _box(tile,6,x,y,down)
	if state=="focus":
		box.draw_center=false
		box.set_expand_margin_all(1)
	_faces[key]=box
	return box


static func key(button: Button, primary := false, tab := false, x := 6, y := 2) -> void:
	var role := ("current" if primary else "tab") if tab else ("commit" if primary else "button")
	button.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		button.add_theme_stylebox_override(state,face(role,"pressed" if state=="hover_pressed" else state,x,y))
	button.add_theme_color_override("font_color",Color("#ffe2ae") if primary else (SILVER if tab else BONE))
	button.add_theme_color_override("font_hover_color",Color("#fff1c7"))
	button.add_theme_color_override("font_focus_color",Color("#fff1c7") if primary else BONE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_disabled_color",QUIET)
	button.add_theme_color_override("icon_disabled_color",Color(.62,.62,.66,.68))


static func install() -> void:
	# Controls made by the engine (dialogs, menus, popup scrollbars) use this
	# same resource. Preserve the old margins so the hit areas do not move.
	for type in ["Button","MenuButton","OptionButton"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			THEME.set_stylebox(state,type,face("button","pressed" if state=="hover_pressed" else state,7,3))
		THEME.set_color("font_color",type,BONE)
		THEME.set_color("font_disabled_color",type,QUIET)
		THEME.set_color("font_hover_color",type,GOLD)
		THEME.set_color("font_focus_color",type,BONE)
		THEME.set_color("font_pressed_color",type,Color.WHITE)
	for type in ["Panel","PanelContainer","TooltipPanel","PopupMenu"]:
		THEME.set_stylebox("panel",type,panel(7,7,type=="TooltipPanel"))
	THEME.set_stylebox("hover","PopupMenu",face("current","normal"))
	for type in ["HScrollBar","VScrollBar"]:
		THEME.set_stylebox("scroll",type,_bar(INK))
		THEME.set_stylebox("grabber",type,_bar(BRONZE))
		THEME.set_stylebox("grabber_highlight",type,_bar(GOLD))
		THEME.set_stylebox("grabber_pressed",type,_bar(BONE))


static func _bar(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.set_content_margin_all(2)
	return style


# Painted navigation marks use a 12-pixel cell independent of font coverage.
const MARKS := {
	"back":["......g.....",".....gh.....","....gh......","...gh.......","..ghggggggg.",".hgggggggggg","..ggssssss.g","...gg......g","....gg....gg",".....g..ggs.","............","............"],
	"left":["............",".......hg...","......hgg...",".....hggs...","....hggs....","...hggs.....","...gggs.....","....gggs....",".....gggs...","......ggg...",".......gs...","............"],
	"eye":["............","............","....hhhh....","..hg....gg..",".g..gmmg..g.","g..gm..mg..g","g..gm..mg..g",".g..gmmg..g.","..gg....gg..","....gggg....","............","............"],
	"lock":["....hhgg....","...hg..gg...","..hg....g...","..g.....g...",".hhhhgggggg.",".hggggggggg.",".hggg..gggg.",".gggg..gggs.",".gggg..gggs.",".gggggggggs.",".ssssssssss.","............"],
	"dome":[".....h......","....hhg.....","..hhggggg...",".hggggggggg.","ssssssssssss",".hg..hg..hg.",".hg..hg..hg.",".gg..gg..gg.",".gg..gg..gg.",".hhhhgggggg.","gggggggggggg","ssssssssssss"],
	"feast":[".hhhhhhhhh..",".h.......g..",".h..rrr..g..",".hrrrrrrrg..","..grrrrrg...","...ggggg....","....shs.....",".....g......",".....g......","....hgg.....","..hhggggg...","..sssssss..."],
	"chair":["...hhhhhh...","..hggggggg..","..grrrrrrg..","..grrrrrrg..","..grrrrrrg..",".gggggggggg.",".hrrrrrrrrg.",".gggggggggg.",".gs......gs.",".gs......gs.",".g.......g..","............"],
	"moon":["....hhg.....","..hhg.......",".hhg......m.",".hhg.....mmm","hgg........m","hgg.........","hggg........",".hggg.....h.",".hgggggghh..","..hgggggg...","....ggg.....","............"],
	"switch_off":["............","............",".qqqqqqqqqq.","qpppp......q","qpppp......q","qpppp......q","qpppp......q","qpppp......q",".qqqqqqqqqq.","............","............","............"],
	"switch_on":["............","............",".mmmmmmmmmm.","m......hhhhm","m......hhhhm","m......hhhhm","m......hhhhm","m......hhhhm",".mmmmmmmmmm.","............","............","............"],
	"check":["............","............",".........m..","........mm..",".......mm...","..m...mm....",".mmm.mm.....","..mmmm......","...mm.......","............","............","............"]
}


static func icon(id: String) -> Texture2D:
	if _icons.has(id): return _icons[id]
	var data: Array=MARKS["left" if id=="right" else id]
	var colors := {"h":Color("#fff0b0"),"g":GOLD,"s":Color("#995937"),"m":MINT,"q":QUIET,"p":SILVER,"r":Color("#d76565")}
	var tile := Image.create(12,12,false,Image.FORMAT_RGBA8)
	for y in 12:
		for x in 12:
			var tone: String=data[y][x]
			if colors.has(tone): tile.set_pixel(11-x if id=="right" else x,y,colors[tone])
	_icons[id]=ImageTexture.create_from_image(tile)
	return _icons[id]
