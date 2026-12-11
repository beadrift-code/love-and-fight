extends RefCounted
## Lacquer, brass and felt shared by the daylight counters and their account books.

const FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const INK := Color("#1c2022")
const FELT := Color("#283733")
const RAISED := Color("#354741")
const EDGE := Color("#79684d")
const BRASS := Color("#d7b67d")
const CREAM := Color("#f5e9cf")
const QUIET := Color("#c0c5b7")
const RED := Color("#f1a591")


static func surface(fill := INK, edge := EDGE, x := 8, y := 5) -> StyleBoxFlat:
	return InventorySkin.flat(fill, edge, x, y)


static func panel(parent: Control, fill := INK) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",surface(fill))
	parent.add_child(plate)
	return plate


static func label(parent: Control, words: String, color := CREAM) -> Label:
	var l := InventorySkin.label(parent,words,color)
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",12)
	return l


static func button_style(b: Button, primary := false) -> void:
	b.flat = false
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",12)
	b.add_theme_stylebox_override("normal",surface(BRASS if primary else FELT, BRASS if primary else EDGE,6,2))
	b.add_theme_stylebox_override("hover",surface(Color("#ecd09a") if primary else RAISED,BRASS,6,2))
	var down := surface(Color("#b69764") if primary else INK,BRASS,6,2)
	down.content_margin_top = 3
	down.content_margin_bottom = 1
	b.add_theme_stylebox_override("pressed",down)
	b.add_theme_stylebox_override("hover_pressed",down)
	b.add_theme_stylebox_override("disabled",surface(Color("#282c2b"),Color("#52544a"),6,2))
	b.add_theme_color_override("font_color",INK if primary else CREAM)
	b.add_theme_color_override("font_hover_color",INK if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color",INK if primary else BRASS)
	b.add_theme_color_override("font_focus_color",INK if primary else CREAM)
	b.add_theme_color_override("font_hover_pressed_color",INK if primary else CREAM)
	b.add_theme_color_override("font_disabled_color",Color("#9b9e91"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func button(parent: Control, words: String, callback: Callable, primary := false) -> Button:
	var b := InventorySkin.action(parent,words,callback)
	button_style(b,primary)
	b.custom_minimum_size.y = 24
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func popup_style(menu: PopupMenu) -> void:
	menu.add_theme_font_override("font",FONT)
	menu.add_theme_font_size_override("font_size",12)
	menu.add_theme_stylebox_override("panel",surface())
	menu.add_theme_stylebox_override("hover",surface(RAISED,BRASS,4,2))


static func metric(parent: Control, title: String, value: String, tint := BRASS) -> Label:
	var plate := panel(parent,FELT)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := InventorySkin.column(plate,1)
	label(col,title,QUIET)
	return label(col,value,tint)


## The place cards use the same façades and skyline as the walkable estate.
const BUILDINGS := preload("res://assets/sprites/furniture/estate_buildings.png")
const GATE := preload("res://assets/sprites/furniture/estate_gate.png")
const SKYLINE := preload("res://assets/sprites/backgrounds/estate_skyline.png")
const FRONT := {
	"workshop":Rect2(40,157,240,183), "cellar":Rect2(682,160,234,180),
	"clock":Rect2(101,418,118,262), "winch":Rect2(667,425,264,255),
	"gate":Rect2(0,31,180,121),
}


static func place_header(parent: Control, key: String, title: String, subtitle: String, tint := BRASS) -> void:
	var banner := Control.new()
	parent.add_child(banner)
	banner.custom_minimum_size.y = 79
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.draw.connect(func():
		var rect := Rect2(Vector2.ZERO,banner.size)
		banner.draw_rect(rect,FELT)
		var skyline_width := banner.size.x
		var skyline_height := skyline_width*SKYLINE.get_height()/SKYLINE.get_width()
		banner.draw_texture_rect(SKYLINE,Rect2(0,rect.end.y-skyline_height,skyline_width,skyline_height),false,Color(0.55,0.60,0.62))
		if key in FRONT:
			var region: Rect2 = FRONT[key]
			var extent := (region.size * (73.0 / region.size.y)).round()
			var at := Vector2(rect.end.x-extent.x-13,rect.end.y-extent.y)
			banner.draw_texture_rect_region(GATE if key == "gate" else BUILDINGS,Rect2(at,extent),region)
		var tr_title := Loc.t(title)
		var tr_sub := Loc.t(subtitle)
		var plaque := Rect2(8,10,maxf(86,FONT.get_string_size(tr_title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+18),45)
		banner.draw_rect(plaque,INK)
		banner.draw_rect(Rect2(plaque.position,Vector2(2,plaque.size.y)),tint)
		banner.draw_string(FONT,Vector2(17,31),tr_title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,CREAM)
		banner.draw_string(FONT,Vector2(17,48),tr_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,12,tint)
		banner.draw_line(Vector2(0,rect.end.y-1),rect.end-Vector2(0,1),EDGE))
	banner.accessibility_name = title + " · " + subtitle
