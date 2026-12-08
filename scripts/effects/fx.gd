class_name Fx
extends RefCounted
## 开源 MIT PixelFX 序列帧特效播放、像素浮动跳字与黄铜弹壳效果

static var _vfx_cache: Dictionary = {}


static func play_vfx(parent: Node, fx_name: String, pos: Vector2,
		scale_val: float = 0.45, rot: float = 0.0, flip_h: bool = false,
		force_loop: bool = false, z: int = 12, tint: Color = Color.WHITE) -> AnimatedSprite2D:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return null
	var data: Dictionary = _get_vfx_data(fx_name)
	if data.is_empty():
		return null
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = data["frames_loop"] if force_loop else data["frames_once"]
	spr.offset = data["offset"]
	spr.position = pos
	spr.scale = Vector2(scale_val, scale_val)
	spr.rotation = rot
	spr.flip_h = flip_h
	spr.modulate = tint
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = z
	parent.add_child(spr)
	spr.play(&"play")
	if not force_loop:
		spr.animation_finished.connect(spr.queue_free)
		var dur: float = float(data.get("duration", 0.5))
		var tree := spr.get_tree()
		if tree != null:
			tree.create_timer(dur + 0.25, true, false, true).timeout.connect(func():
				if is_instance_valid(spr):
					spr.queue_free())
	return spr


static func _get_vfx_data(fx_name: String) -> Dictionary:
	if _vfx_cache.has(fx_name):
		return _vfx_cache[fx_name]
	var png_path: String = "res://assets/vfx/%s.png" % fx_name
	var json_path: String = "res://assets/vfx/%s.json" % fx_name
	if not ResourceLoader.exists(png_path) or not FileAccess.file_exists(json_path):
		return {}
	var tex := load(png_path) as Texture2D
	if tex == null:
		return {}
	var f := FileAccess.open(json_path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	var pdict: Dictionary = parsed
	var meta_outer: Dictionary = pdict.get("meta", {})
	var meta: Dictionary = meta_outer.get("pixelfx", {})
	var fps: float = maxf(10.0, float(meta.get("fps", 30.0)))
	var fsize: Array = meta.get("frameSize", [64, 64])
	var pivot: Array = meta.get("pivot", [float(fsize[0]) * 0.5, float(fsize[1]) * 0.5])
	var offset := Vector2(float(fsize[0]) * 0.5 - float(pivot[0]), float(fsize[1]) * 0.5 - float(pivot[1]))

	var frames_arr: Array = pdict.get("frames", [])
	var sf_once := SpriteFrames.new()
	if not sf_once.has_animation(&"play"):
		sf_once.add_animation(&"play")
	sf_once.set_animation_speed(&"play", fps)
	sf_once.set_animation_loop(&"play", false)

	var sf_loop := SpriteFrames.new()
	if not sf_loop.has_animation(&"play"):
		sf_loop.add_animation(&"play")
	sf_loop.set_animation_speed(&"play", fps)
	sf_loop.set_animation_loop(&"play", true)

	for fr in frames_arr:
		if fr is Dictionary:
			var r: Dictionary = fr.get("frame", {})
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(r.get("x", 0)), float(r.get("y", 0)), float(r.get("w", 32)), float(r.get("h", 32)))
			sf_once.add_frame(&"play", at)
			sf_loop.add_frame(&"play", at)
	var dur: float = float(maxi(1, frames_arr.size())) / fps
	var out: Dictionary = {"frames_once": sf_once, "frames_loop": sf_loop, "offset": offset, "duration": dur}
	_vfx_cache[fx_name] = out
	return out


static func float_text(parent: Node, pos: Vector2, txt: String, col: Color = Color("#fae078")) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var lbl := Label.new()
	lbl.text = txt
	lbl.position = pos + Vector2(randf_range(-8.0, 8.0), -24.0)
	lbl.z_index = 30
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#100c16"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(lbl)
	var tw := lbl.create_tween().set_parallel()
	tw.tween_property(lbl, "position:y", lbl.position.y - 20.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55).set_delay(0.2)
	tw.finished.connect(lbl.queue_free)
