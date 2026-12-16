extends RefCounted
## Lacquer, brass and felt shared by the daylight counters and their account books.

const Chrome := InventorySkin.Chrome
const FONT := Chrome.FONT
const INK := Chrome.WELL
const FELT := Chrome.SLOT
const RAISED := Color("#433438")
const EDGE := Chrome.LINE
const BRASS := Chrome.GOLD
const CREAM := Chrome.BONE
const QUIET := Chrome.SILVER
const RED := Chrome.LOSS


static func surface(fill := INK, edge := EDGE, x := 8, y := 5) -> StyleBoxFlat:
	return InventorySkin.flat(fill, edge, x, y)


static func panel(parent: Control, fill := INK) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",Chrome.panel(8,5,true,fill))
	parent.add_child(plate)
	return plate


static func label(parent: Control, words: String, color := CREAM) -> Label:
	var l := InventorySkin.label(parent,words,color)
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",12)
	return l


static func button_style(b: Button, primary := false) -> void:
	b.flat = false
	InventorySkin.menu_caption(b)
	Chrome.key(b,primary)


static func button(parent: Control, words: String, callback: Callable, primary := false) -> Button:
	var b := InventorySkin.action(parent,words,callback,primary)
	InventorySkin.menu_caption(b)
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


static func place_header(parent: Control, key: String, title: String, subtitle: String, tint := BRASS, compact := false) -> void:
	var banner := Control.new()
	parent.add_child(banner)
	banner.custom_minimum_size.y = 56 if compact else 79
	banner.clip_contents = true
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.draw.connect(func():
		var rect := Rect2(Vector2.ZERO,banner.size)
		banner.draw_rect(rect,FELT)
		var skyline_width := banner.size.x
		var skyline_height := skyline_width*SKYLINE.get_height()/SKYLINE.get_width()
		banner.draw_texture_rect(SKYLINE,Rect2(0,rect.end.y-skyline_height,skyline_width,skyline_height),false,Color(0.55,0.60,0.62))
		if key in FRONT:
			var region: Rect2 = FRONT[key]
			var extent := (region.size * ((rect.size.y-6.0) / region.size.y)).round()
			var at := Vector2(rect.end.x-extent.x-13,rect.end.y-extent.y)
			var level:=int(GameState.business.get("facilities",{}).get(key,0))
			var tone:=Color("#817787") if level==0 else (Color("#c4c0bb") if level==1 else Color.WHITE)
			banner.draw_texture_rect_region(GATE if key == "gate" else BUILDINGS,Rect2(at,extent),region,tone)
			for i in 2:
				var pip := Vector2(rect.end.x-9,rect.end.y-10-i*9)
				banner.draw_rect(Rect2(pip-Vector2(1,1),Vector2(6,6)),INK)
				banner.draw_rect(Rect2(pip,Vector2(4,4)),BRASS if level>i else EDGE)
		var tr_title := Loc.t(title)
		var tr_sub := Loc.t(subtitle)
		var plaque := Rect2(8,6 if compact else 10,maxf(86,FONT.get_string_size(tr_title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+18),45)
		banner.draw_rect(plaque,INK)
		banner.draw_rect(Rect2(plaque.position,Vector2(2,plaque.size.y)),tint)
		banner.draw_string(FONT,Vector2(17,31),tr_title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,CREAM)
		banner.draw_string(FONT,Vector2(17,48),tr_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,12,tint)
		banner.draw_line(Vector2(0,rect.end.y-1),rect.end-Vector2(0,1),EDGE))
	banner.accessibility_name = title + " · " + subtitle
