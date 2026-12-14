extends Control
## One pixel in the dispatch painting is one logical viewport pixel.
const MAP := preload("res://assets/sprites/ui/shaft_atlas.png")
# Plaque origin, station centre, and the landmark the player can click.
const STOPS := {
	"shallow":[Vector2(264,23),Vector2(204,63),Rect2(0,0,227,83)],
	"crypt":[Vector2(9,88),Vector2(204,123),Rect2(227,68,173,94)],
	"abyss":[Vector2(264,180),Vector2(204,187),Rect2(0,135,198,105)],
}
const LIGHTS := {
	"shallow":[Vector2(58,63),Vector2(75,24),Vector2(130,51),Vector2(165,49)],
	"crypt":[Vector2(295,116),Vector2(331,108),Vector2(360,109),Vector2(271,83)],
	"abyss":[Vector2(108,191),Vector2(143,191),Vector2(124,162),Vector2(58,207)],
}
var preview := ""
var selected := ""
var _elapsed := 0.0
var _lamp_y := 63.0
var _move: Tween

class Plaque extends Button:
	var site: Rect2
	var station: Vector2

	func _has_point(point: Vector2) -> bool:
		return Rect2(Vector2.ZERO,size).has_point(point) or site.has_point(position+point) \
			or (position+point-station).length_squared()<=144


func _ready() -> void:
	custom_minimum_size=MAP.get_size()
	size_flags_horizontal=SIZE_SHRINK_BEGIN
	size_flags_vertical=SIZE_SHRINK_CENTER
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


func add_stop(id: String) -> Button:
	var route: Dictionary=RaidRoutes.ROUTES[id]
	var b := Plaque.new()
	b.name=id
	b.position=STOPS[id][0]
	b.station=STOPS[id][1]
	b.site=STOPS[id][2]
	b.size=Vector2(126,36)
	b.toggle_mode=true
	b.clip_text=true
	add_child(b)
	var nameplate := InventorySkin.label(b,route.name,route.color)
	InventorySkin.menu_caption(nameplate)
	nameplate.position=Vector2(4,2)
	nameplate.size=Vector2(118,16)
	nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var padlock := InventorySkin.picture(b,InventorySkin.symbol("safe"),Vector2(11,11))
	padlock.name="Seal"
	padlock.position=Vector2(6,5)
	padlock.size=Vector2(11,11)
	return b


func mark(b: Button, active: bool) -> void:
	InventorySkin.Chrome.key(b,active,true)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style := b.get_theme_stylebox(state).duplicate() as StyleBoxTexture
		style.content_margin_top+=16
		b.add_theme_stylebox_override(state,style)
	b.get_node("Seal").visible=b.disabled
	b.mouse_default_cursor_shape=Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
	b.set_pressed_no_signal(active)


func dispatch(id: String) -> void:
	selected=id
	if _move: _move.kill()
	if id.is_empty(): _lamp_y=63
	elif AudioManager.reduce_flash: _lamp_y=STOPS[id][1].y
	else:
		_move=create_tween()
		_move.tween_property(self,"_lamp_y",STOPS[id][1].y,.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	queue_redraw()


func _process(delta: float) -> void:
	if AudioManager.reduce_flash: return
	_elapsed+=delta
	queue_redraw()


func _draw() -> void:
	draw_texture(MAP,Vector2.ZERO)
	var t := 0.0 if AudioManager.reduce_flash else _elapsed
	for id: String in STOPS:
		var at: Vector2=STOPS[id][1]
		var accent: Color=RaidRoutes.ROUTES[id].color
		var active := selected==id
		var lit := preview==id
		var hue := InventorySkin.GOLD if active else (accent if lit else Color("#a89b8f"))
		var tip: Vector2=STOPS[id][0]+Vector2(126 if id=="crypt" else 0,18)
		var elbow := Vector2(tip.x+signf(at.x-tip.x)*25,tip.y)
		for stroke in [3,1]:
			var ink := Color("#15121e") if stroke==3 else hue
			draw_polyline(PackedVector2Array([tip,elbow,at]),ink,stroke,false)
		for r in [8,6,4,2]:
			var c := InventorySkin.INK if r==8 or r==4 else hue
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0)]),c)
		if lit or active:
			var shift := roundi(sin(t*4)) if lit else 0
			InventorySkin.corners(self,Rect2(at-Vector2.ONE*(10+shift),Vector2.ONE*(20+shift*2)),hue)
			if not AudioManager.reduce_flash:
				for i in 12:
					var origin: Vector2=LIGHTS[id][i%4]
					var phase := fposmod(t*.52+float(i)*.39,1.0)
					var offset := Vector2(4*sin(t+i*2),-16*phase).round()
					draw_rect(Rect2(origin+offset,Vector2.ONE*(2 if i%4==1 else 1)),Color(hue,sin(phase*PI)))
	if not selected.is_empty():
		var y := roundf(_lamp_y)
		draw_rect(Rect2(191,y-1,4,3),InventorySkin.GOLD)
		draw_rect(Rect2(214,y-1,4,3),InventorySkin.GOLD)
	draw_rect(Rect2(Vector2.ZERO,size),InventorySkin.INK,false,2)
	InventorySkin.corners(self,Rect2(Vector2.ONE,size-2*Vector2.ONE),InventorySkin.Chrome.BRONZE)
