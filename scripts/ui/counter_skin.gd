extends RefCounted
## Native-pixel materials shared by the auction catalogue and appraisal counter.
enum { OAK, VELLUM, WINE, MOSS, BRASS, SLATE }
const SHEET := preload("res://assets/sprites/ui/ui_counter_materials.png")
const SEALS := preload("res://assets/sprites/ui/ui_counter_seals.png")
const INK := Color("#38261f")
const FADED := Color("#634a36")
const RUBRIC := Color("#76392e")
const CREAM := Color("#f9e7c3")
const GOLD := Color("#edc88a")
const Desk := preload("res://scripts/ui/estate_desk.gd")
static var _styles: Dictionary = {}
static var _ink_material: ShaderMaterial


static func ink_material() -> ShaderMaterial:
	if _ink_material == null:
		_ink_material = ShaderMaterial.new()
		_ink_material.shader = preload("res://scripts/effects/counter_ink.gdshader")
	return _ink_material


# Thin brass highlights let the painted wood remain visible under the controls.
static func inset(fill: Color, edge: Color = Color.TRANSPARENT, x := 5, y := 3) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(1 if edge.a > 0 else 0)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		skin.set_content_margin(side,x if side in [SIDE_LEFT,SIDE_RIGHT] else y)
	return skin


static func counter_button(button: Button, primary: bool, moss: bool) -> void:
	var fill := Color("#cd9c57") if primary else (Color("#243731ed") if moss else Color("#352229ef"))
	var edge := Color("#ffda8d") if primary else Color("#976e45")
	button.add_theme_stylebox_override("normal",inset(fill,edge))
	button.add_theme_stylebox_override("hover",inset(fill.lightened(0.14),GOLD))
	button.add_theme_stylebox_override("pressed",inset(fill.darkened(0.18),GOLD))
	button.add_theme_stylebox_override("disabled",inset(Color("#221c1cd9"),Color("#53473c")))
	var focus := inset(Color.TRANSPARENT,Color("#ffe3a2"))
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus",focus)


static func frame(material: int, x := 7, y := 4, tone := Color.WHITE, depressed := false) -> StyleBoxTexture:
	var key := [material,x,y,tone,depressed]
	if _styles.has(key): return _styles[key]
	var style := StyleBoxTexture.new()
	style.texture = SHEET
	style.region_rect = Rect2(material*48,0,48,48)
	style.modulate_color = tone
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_texture_margin(side,6)
		style.set_content_margin(side,x if side in [SIDE_LEFT,SIDE_RIGHT] else y)
	if depressed:
		style.content_margin_top = y + 1
		style.content_margin_bottom = y - 1
	_styles[key] = style
	return style


static func panel(host: Control, material: int, x := 7, y := 4) -> PanelContainer:
	var box := PanelContainer.new()
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_theme_stylebox_override("panel",frame(material,x,y))
	host.add_child(box)
	return box


static func seal(gatehouse: bool) -> AtlasTexture:
	var out := AtlasTexture.new()
	out.atlas = SEALS
	out.region = Rect2(32 if gatehouse else 0,0,32,36)
	return out


static func label(host: Control, words: String, color := CREAM) -> Label:
	var line := Desk.label(host,words,color)
	line.material = ink_material()
	line.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	return line


static func action(host: Control, words: String, callback: Callable, material := OAK) -> Button:
	var b := Desk.button(host,words,callback)
	b.add_theme_stylebox_override("normal",frame(material,6,2))
	b.add_theme_stylebox_override("hover",frame(material,6,2,Color(1.15,1.13,1.08)))
	var down := frame(material,6,2,Color(0.84,0.82,0.80),true)
	b.add_theme_stylebox_override("pressed",down)
	b.add_theme_stylebox_override("hover_pressed",down)
	b.add_theme_stylebox_override("disabled",frame(SLATE,6,2))
	var text_color := INK if material == BRASS else CREAM
	for state in ["font_color","font_hover_color","font_focus_color","font_hover_pressed_color","font_pressed_color"]:
		b.add_theme_color_override(state,text_color)
	return b
