extends Control
## One continuous shaft. Keep fare, pointer target and focus on the same landing.
const MAP := preload("res://assets/sprites/ui/shaft_atlas.png")
const STOPS := {
	"shallow":[Rect2(4,6,185,54),Color("#e7b36a"),Rect2(0,0,198,76)],
	"crypt":[Rect2(231,80,165,54),Color("#8fd6ca"),Rect2(202,82,198,76)],
	"abyss":[Rect2(6,177,179,55),Color("#e58578"),Rect2(0,164,198,76)],
}
var selected := ""
var preview := ""


func inspect(id: String) -> void:
	preview=id
	queue_redraw()
	for child in get_children():
		if child is Button: child.queue_redraw()


func _draw() -> void:
	draw_texture(MAP,Vector2.ZERO,Color("#85808e"))
	for id: String in STOPS:
		var b := get_node_or_null(id) as Button
		if not b: continue
		var area: Rect2 = STOPS[id][2]
		if id==preview or id==selected:
			draw_texture_rect_region(MAP,area,area,Color("#998898") if b.disabled else Color.WHITE)
		if b.disabled:
			draw_rect(area,Color("#11142785"))
		draw_rect(Rect2(area.position+Vector2(3,51),Vector2(192,22)),Color("#0c0f19e8"))
		if id==selected or id==preview:
			var stop := Vector2(203,area.position.y+39)
			draw_rect(Rect2(stop-Vector2(6,6),Vector2(12,12)),Color("#15121c"))
			InventorySkin.corners(self,Rect2(stop-Vector2(6,6),Vector2(12,12)),InventorySkin.GOLD if id==selected else InventorySkin.PAPER)
			draw_rect(Rect2(stop-Vector2(2,2),Vector2(4,4)),STOPS[id][1])


func _ready() -> void:
	custom_minimum_size = Vector2(400,240)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER


func add_stop(id: String) -> Button:
	var route: Dictionary = RaidRoutes.ROUTES[id]
	var b := Button.new()
	var area: Rect2 = STOPS[id][2]
	b.name = id
	b.position = area.position
	b.size = area.size
	b.toggle_mode = true
	b.clip_text = true
	add_child(b)
	var nameplate := InventorySkin.label(b,route.name,InventorySkin.HEADING)
	InventorySkin.engrave(nameplate,10 if Loc.is_english() else 12)
	nameplate.position = Vector2(8,53)
	nameplate.size = Vector2(98,18)
	nameplate.name = "RouteName"
	nameplate.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nameplate.clip_text = true
	var seal := InventorySkin.picture(b,InventorySkin.symbol("safe"),Vector2(13,13))
	seal.name = "Seal"
	seal.position = Vector2(177,6)
	seal.size = Vector2(13,13)
	b.draw.connect(func():
		var focused := b.has_focus() or b.is_hovered()
		var active := selected==id
		var rim := InventorySkin.Chrome.FOCUS if focused else (InventorySkin.GILT if active else InventorySkin.HAIRLINE)
		b.draw_rect(Rect2(3,51,192,1),rim)
		if active or focused:
			InventorySkin.corners(b,Rect2(2,2,194,72),rim)
		if active:
			b.draw_rect(Rect2(3,52,2,20),InventorySkin.GOLD))
	return b


func mark(b: Button, active: bool) -> void:
	InventorySkin.ledger_key(b,active)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_top = 51
		style.content_margin_left = 108
		style.content_margin_right = 8
		b.add_theme_stylebox_override(state,style)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_theme_color_override("font_disabled_color",Color("#ccb6a5"))
	var title:=b.get_node("RouteName") as Label
	preload("res://scripts/ui/style_c.gd").fit_line(title,98,10 if Loc.is_english() else 12,8)
	var px:=10
	var font:=b.get_theme_font("font")
	while px>8 and font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>82: px-=1
	b.add_theme_font_size_override("font_size",px)
	b.get_node("Seal").visible = b.disabled
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
	b.set_pressed_no_signal(active)


func dispatch(id: String) -> void:
	selected = id
	inspect(id)
