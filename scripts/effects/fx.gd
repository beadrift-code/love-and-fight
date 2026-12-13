class_name Fx
extends RefCounted
## 开源 MIT PixelFX 序列帧特效播放、命中顿帧(Hitstop)、镜头微震与像素浮动跳字

static var _vfx_cache: Dictionary = {}
static var _hitstop_active: bool = false
const ZOOM_BASE := &"combat_zoom_base"
const ZOOM_TWEEN := &"combat_zoom_tween"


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
			var spr_id: int = spr.get_instance_id()
			tree.create_timer(dur + 0.25, true, false, true).timeout.connect(func():
				var obj: Object = instance_from_id(spr_id)
				if obj != null and is_instance_valid(obj):
					(obj as Node).queue_free())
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


static func hitstop(tree: SceneTree, duration: float = 0.032) -> void:
	if tree == null or _hitstop_active or DisplayServer.get_name().contains("headless"):
		return
	_hitstop_active = true
	Engine.time_scale = 0.12
	tree.create_timer(duration, true, false, true).timeout.connect(func():
		Engine.time_scale = 1.0
		_hitstop_active = false)


static func camera_shake(tree: SceneTree, intensity: float = 3.5, duration: float = 0.14) -> void:
	if tree == null or DisplayServer.get_name().contains("headless"):
		return
	var cam: Camera2D = tree.get_first_node_in_group("main_cam") as Camera2D
	if cam == null:
		return
	if AudioManager.reduce_shake: intensity *= 0.18
	var tw := cam.create_tween()
	var steps: int = 4
	var step_t: float = duration / float(steps)
	for i in range(steps):
		var decay: float = 1.0 - float(i) / float(steps)
		var off := Vector2(randf_range(-intensity, intensity) * decay, randf_range(-intensity, intensity) * decay)
		tw.tween_property(cam, "offset", off, step_t)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.03)


static func directional_shake(tree: SceneTree, dir: Vector2, intensity: float = 3.8, duration: float = 0.13) -> void:
	if tree == null or DisplayServer.get_name().contains("headless"):
		return
	var cam: Camera2D = tree.get_first_node_in_group("main_cam") as Camera2D
	if cam == null:
		return
	if AudioManager.reduce_shake: intensity *= 0.18
	var n: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var perp := Vector2(-n.y, n.x)
	var tw := cam.create_tween()
	tw.tween_property(cam, "offset", n * intensity, duration * 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "offset", -n * (intensity * 0.48) + perp * randf_range(-0.9, 0.9) * (0.18 if AudioManager.reduce_shake else 1.0), duration * 0.34)
	tw.tween_property(cam, "offset", n * (intensity * 0.18), duration * 0.20)
	tw.tween_property(cam, "offset", Vector2.ZERO, duration * 0.18)


static func camera_punch_zoom(tree: SceneTree, zoom_mult: float = 1.045, duration: float = 0.09) -> void:
	if tree == null or DisplayServer.get_name().contains("headless"):
		return
	var cam: Camera2D = tree.get_first_node_in_group("main_cam") as Camera2D
	if cam == null:
		return
	if AudioManager.reduce_shake: return
	var base_zoom: Vector2 = cam.get_meta(ZOOM_BASE, cam.zoom)
	if cam.has_meta(ZOOM_TWEEN):
		(cam.get_meta(ZOOM_TWEEN) as Tween).kill()
	cam.set_meta(ZOOM_BASE, base_zoom)
	var tw := cam.create_tween()
	cam.set_meta(ZOOM_TWEEN, tw)
	tw.tween_property(cam, "zoom", base_zoom * zoom_mult, duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "zoom", base_zoom, duration * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(func():
		cam.remove_meta(ZOOM_TWEEN)
		cam.remove_meta(ZOOM_BASE))


static func float_text(parent: Node, pos: Vector2, txt: String, col: Color = Color("#fae078"), pop_scale: float = 1.0, above_player := false) -> void:
	if parent == null or DisplayServer.get_name().contains("headless"):
		return
	var lbl := Label.new()
	lbl.text = txt
	lbl.position = pos + Vector2(randf_range(-8.0, 8.0), -24.0)
	lbl.scale = Vector2.ONE * (pop_scale * 1.28 if pop_scale > 1.05 else pop_scale)
	lbl.z_index = 30
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#100c16"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(lbl)
	if above_player:
		# Keep rare item names clear of the helmet even at the start of the rise.
		lbl.position = (pos - Vector2(lbl.get_combined_minimum_size().x * 0.5, 62)).round()
		lbl.add_theme_color_override("font_outline_color", Color("#1c1226"))
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := lbl.create_tween().set_parallel()
	if pop_scale > 1.05:
		tw.tween_property(lbl, "scale", Vector2.ONE * pop_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - (24.0 if pop_scale > 1.05 else 19.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55).set_delay(0.22)
	tw.finished.connect(lbl.queue_free)
