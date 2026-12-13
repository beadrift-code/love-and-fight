extends Control
## A stage at the original 1280x720. Keep only the current pair of plates on the GPU.
const Reel := preload("res://scripts/ui/unbolted_reel.gd")
const PLATE := preload("res://scripts/ui/engraved_scene.gdshader")
const LETTER := preload("res://scripts/ui/engraved_type.gdshader")

var reel: Reel
var language := ""
var quiet := false
var _surface := TextureRect.new()
var _flecks := TextureRect.new()
var _projector := ShaderMaterial.new()
var _paper: ImageTexture
var _plates := {}
var _lines: Array[TextureRect] = []
var _words: Array = []
var _sparks: Array = []
var _frame := -1


func _layer(rect: TextureRect, bounds: Rect2) -> void:
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = bounds.position
	rect.size = bounds.size
	add_child(rect)


func setup(source: Reel, lang: String, reduced: bool) -> bool:
	reel = source
	if reel == null or not reel.valid(): return false
	quiet = reduced
	size = Vector2(1280,720)
	scale = Vector2(0.5,0.5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer(_surface, Rect2(0,80,1280,560))
	_layer(_flecks, Rect2(Reel.FLECKS))
	_projector.shader = PLATE
	_paper = ImageTexture.create_from_image(reel.paper)
	_projector.set_shader_parameter("paper",_paper)
	_projector.set_shader_parameter("quiet",quiet)
	_surface.material = _projector
	var sparks := CanvasItemMaterial.new()
	sparks.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flecks.material = sparks
	_flecks.modulate = Color(1.0,0.805,0.567)
	if quiet:
		var dark := Image.create_empty(Reel.SIZE.x,Reel.SIZE.y,false,Image.FORMAT_L8)
		_surface.texture = ImageTexture.create_from_image(dark)
		_flecks.hide()
	select_language(lang)
	return present(0)


func select_language(lang: String) -> void:
	if not reel.languages.has(lang): lang = "zh"
	if language == lang: return
	language = lang
	for rect in _lines:
		rect.hide()
		rect.queue_free()
	_lines.clear()
	_words = reel.languages[lang].words
	_sparks = reel.languages[lang].flecks
	for word in _words:
		var rect := TextureRect.new()
		var box: Rect2 = word.rect
		_layer(rect,box)
		rect.texture = ImageTexture.create_from_image(word.mask)
		var mat := ShaderMaterial.new()
		mat.shader = LETTER
		mat.set_shader_parameter("paper",_paper)
		mat.set_shader_parameter("print_rect",Vector4(box.position.x,box.position.y,box.size.x,box.size.y))
		mat.set_shader_parameter("pigment",word.tint)
		mat.set_shader_parameter("entry_width",0.61 if word.style==2 else 0.43)
		mat.set_shader_parameter("exit_width",0.48 if word.ash else 0.29)
		mat.set_shader_parameter("gleam",0.53 if word.style==2 else 0.28)
		mat.set_shader_parameter("blue_light",0.622 if word.style==4 else 0.51)
		rect.material = mat
		rect.hide()
		_lines.append(rect)
	_frame = -1


func _beam(index: int, offset: int, suffix: String, seconds: float) -> void:
	if not _plates.has(index):
		_plates[index] = [ImageTexture.create_from_image(reel.ink[index]),ImageTexture.create_from_image(reel.masks[index])]
	var p := reel.exposure
	_projector.set_shader_parameter("ink_"+suffix,_plates[index][0])
	_projector.set_shader_parameter("density_"+suffix,_plates[index][1])
	_projector.set_shader_parameter("shutter_"+suffix,Vector4(p[offset+1],p[offset+2],p[offset+3],p[offset+4]))
	var beam := Vector4(p[offset+5],p[offset+6],p[offset+7],p[offset+8])
	if quiet:
		# No lightning, flicker or hard ignition. Keep the narrative beat of the wick catching.
		beam = Vector4(0.08,0.06,0.018,1.0)
		if index == 2:
			beam = Vector4(-1.57,-0.54,0.0,0.42).lerp(Vector4(0.0,0.11,0.071,1.0),smoothstep(86.55,88.1,seconds))
	_projector.set_shader_parameter("beam_"+suffix,beam)
	_projector.set_shader_parameter("warmth_"+suffix,p[offset+9])


func _overlay(rect: TextureRect, packet: PackedByteArray, extent: Vector2i) -> bool:
	var image := reel.plane(packet,extent)
	if image == null: return false
	if rect.texture == null:
		rect.texture = ImageTexture.create_from_image(image)
	else:
		(rect.texture as ImageTexture).update(image)
	return true


func present(frame: int) -> bool:
	if frame < 0 or frame >= Reel.TOTAL: return false
	if frame == _frame: return true
	var seconds := float(frame) / Reel.FPS
	var offset := frame * Reel.LIGHT * 2
	var first := int(reel.exposure[offset])
	var second := int(reel.exposure[offset+Reel.LIGHT])
	if first < 0 or first >= Reel.PLATES or second >= Reel.PLATES: return false
	for key in _plates.keys():
		if key != first and key != second: _plates.erase(key)
	_beam(first,offset,"a",seconds)
	_projector.set_shader_parameter("overlap",second>=0)
	if second>=0:
		_beam(second,offset+Reel.LIGHT,"b",seconds)
	else:
		_projector.set_shader_parameter("ink_b",_plates[first][0])
		_projector.set_shader_parameter("density_b",_plates[first][1])
	_projector.set_shader_parameter("tick",float(frame))
	if not quiet:
		if not _overlay(_surface,reel.weather[frame],Reel.SIZE): return false
		if not _overlay(_flecks,_sparks[frame],Reel.FLECKS.size): return false
	for i in _words.size():
		var cue: Vector4 = _words[i].time
		var rect := _lines[i]
		rect.visible = seconds >= cue.x and seconds < cue.y
		if rect.visible:
			var rise := clampf((seconds-cue.x)/cue.z,0.0,1.0)
			var fall := clampf(1.0+(seconds-cue.y)/cue.w,0.0,1.0)
			(rect.material as ShaderMaterial).set_shader_parameter("progress",Vector2(rise,fall))
	_frame = frame
	return true
