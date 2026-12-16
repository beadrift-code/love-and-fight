class_name AtmosphereEngine
extends Node2D
## 统一 2D 像素光影与氛围引擎 v2（GitHub 开源 Godot 4 2D 光影/天空管线）：
## 1. 程序化像素天穹与流动云海（sky_atmosphere.gdshader）：双层视差 FBM 像素云 + 光源金边/银边 + Mie 散射 + 夜间星月
## 2. 真实体积丁达尔光柱（god_rays.gdshader）：双频滚动噪声云隙光束（远景穿山光柱 + 前景空气光纱，零硬边）
## 3. 真实 CanvasModulate + PointLight2D 冷暖打光（维多利亚领地）：冷暮环境底色 + 暖琥珀路灯/壁炉/彩窗真实照亮砖墙与人物
## 4. 加色柔光辉光层（BLEND_MODE_ADD）：火把、矿脉、提灯、头盔方向性矿灯光柱、瞬态战斗爆闪
## 5. 生态微粒与全屏暗黑哥特/维多利亚调色层（CanvasLayer layer=9，严格位于 UI 之下）

const GRADE_SHADER := preload("res://scripts/effects/atmosphere_grade.gdshader")
const SKY_SHADER := preload("res://scripts/effects/sky_atmosphere.gdshader")
const GOD_RAY_SHADER := preload("res://scripts/effects/god_rays.gdshader")
const AMBIENT_COUNT_ESTATE := 46
const AMBIENT_COUNT_MINE := 56

var mode: String = "mine"  # "mine" | "victorian_estate"
var tile_world: TileWorld = null
var player: PlayerSide = null
var cam: Camera2D = null
var ground_y_px: float = 528.0
var active_biome: String = "mine"
var boss_tension: float = 0.0
var is_blood_moon: bool = false

var _time: float = 0.0
var _glow_tex: Texture2D = null
var _point_light_tex: Texture2D = null

var _sky_layer: CanvasLayer = null
var _sky_rect: ColorRect = null
var _sky_mat: ShaderMaterial = null
var _sky_ray_layer: CanvasLayer = null
var _sky_ray_rect: ColorRect = null
var _sky_ray_mat: ShaderMaterial = null
var _fg_ray_layer: CanvasLayer = null
var _fg_ray_rect: ColorRect = null
var _fg_ray_mat: ShaderMaterial = null

var _estate_modulate: CanvasModulate = null
var _point_lights_root: Node2D = null
var _point_lights: Array[Dictionary] = []  # [{"node": PointLight2D, "base_e": float, "flicker": float, "phase": float}]

var _world_fog_layer: Node2D = null
var _ray_layer: Node2D = null
var _glow_layer: Node2D = null
var _active_light_layer: Node2D = null
var _ambient_layer: Node2D = null
var _post_layer: CanvasLayer = null
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null

var _flashes: Array[Dictionary] = []
var _static_glows: Array[Dictionary] = []
var _ambient_pts: Array[Dictionary] = []
var _droplets: Array[Dictionary] = []
var _cur_danger: float = 0.0
var _cur_poison: float = 0.0
var _cur_shadow: Color = Color(0.07, 0.08, 0.16)
var _cur_vig: float = 0.36


static func attach(parent: Node, p_mode: String, world: TileWorld, p_player: PlayerSide, p_cam: Camera2D, p_ground_y: float = 528.0) -> AtmosphereEngine:
	var eng := AtmosphereEngine.new()
	eng.name = "__AtmosphereEngine"
	eng.mode = p_mode
	eng.tile_world = world
	eng.player = p_player
	eng.cam = p_cam
	eng.ground_y_px = p_ground_y
	parent.add_child(eng)
	return eng


## 任意战斗/爆炸/法术脚本一键触发真实世界光闪（同步驱动加色柔光 + TileWorld 岩壁遮挡照明！）
static func flash(parent: Node, world_pos: Vector2, col: Color, radius: float = 64.0, duration: float = 0.14) -> void:
	if AudioManager.reduce_flash:
		col = Color(col.r*0.48,col.g*0.48,col.b*0.48,col.a*0.62)
		radius *= 0.78
	var eng: AtmosphereEngine
	var ancestor := parent
	while ancestor != null and eng == null:
		eng = ancestor.get_node_or_null("__AtmosphereEngine") as AtmosphereEngine
		ancestor = ancestor.get_parent()
	if eng == null:
		return
	if eng.tile_world != null and eng.tile_world.use_terraria_lighting:
		eng.tile_world.add_dynamic_light(world_pos, Color(col.r * 1.15, col.g * 1.15, col.b * 1.15), duration)
	if DisplayServer.get_name().contains("headless"):
		return
	if eng._flashes.size() >= 28:
		eng._flashes.pop_front()
	eng._flashes.append({
		"pos": world_pos,
		"col": col,
		"radius": radius,
		"life": 0.0,
		"max_life": maxf(0.04, duration),
	})


func set_static_glows(glows: Array[Dictionary]) -> void:
	_static_glows = glows
	if not DisplayServer.get_name().contains("headless") and mode == "victorian_estate":
		_rebuild_estate_point_lights()


func _ready() -> void:
	if DisplayServer.get_name().contains("headless"):
		return
	_glow_tex = _make_soft_bloom_texture(128)
	_point_light_tex = _make_point_light_texture(128)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# 0. 程序化像素天穹云海 + 体积丁达尔光柱 Shader 层
	_setup_sky_and_god_rays()

	# 1. 维多利亚领地真实 CanvasModulate + PointLight2D 容器 + 丝滑远景雾
	if mode == "victorian_estate":
		_estate_modulate = CanvasModulate.new()
		_estate_modulate.color = Color(0.68, 0.64, 0.82, 1.0)
		add_child(_estate_modulate)

		_point_lights_root = Node2D.new()
		_point_lights_root.name = "EstatePointLights"
		# A small occluder follows the torso. Only nearby lamps use a shadow atlas slot.
		if is_instance_valid(player):
			var silhouette := LightOccluder2D.new()
			silhouette.name = "StreetSilhouette"
			silhouette.occluder_light_mask = 2
			silhouette.sdf_collision = false
			silhouette.occluder = OccluderPolygon2D.new()
			silhouette.occluder.polygon = PackedVector2Array([Vector2(-6,-1),Vector2(-6,-26),Vector2(-4,-35),Vector2(5,-35),Vector2(7,-25),Vector2(6,-1)])
			player.add_child(silhouette)
		add_child(_point_lights_root)

		_world_fog_layer = Node2D.new()
		_world_fog_layer.z_index = -5
		_world_fog_layer.draw.connect(_draw_victorian_depth_fog)
		add_child(_world_fog_layer)

	# 2. 地下群系薄雾层
	_ray_layer = Node2D.new()
	_ray_layer.z_index = 15
	_ray_layer.material = add_mat
	_ray_layer.draw.connect(_draw_rays_and_mist)
	add_child(_ray_layer)

	# 灯芯随布景绘制。人物经过壁灯时，光照仍由场景照明提供。
	_glow_layer = Node2D.new()
	_glow_layer.z_index = 2
	_glow_layer.material = add_mat
	_glow_layer.draw.connect(_draw_additive_glows)
	add_child(_glow_layer)
	_active_light_layer = Node2D.new()
	_active_light_layer.z_index = 19
	_active_light_layer.material = add_mat
	_active_light_layer.draw.connect(_draw_active_lights)
	add_child(_active_light_layer)

	# 4. 生态微粒与洞穴水滴批量层
	_ambient_layer = Node2D.new()
	_ambient_layer.z_index = 16
	_ambient_layer.draw.connect(_draw_ambient_particles)
	add_child(_ambient_layer)

	# 5. 全屏暗黑哥特 / 维多利亚后处理调色与暗角层（layer=9，严格低于 HUD layer=11+ 与弹窗）
	_post_layer = CanvasLayer.new()
	_post_layer.layer = 9
	add_child(_post_layer)
	_post_rect = ColorRect.new()
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = GRADE_SHADER
	_post_rect.material = _post_mat
	_post_layer.add_child(_post_rect)

	_seed_ambient_particles()
	_apply_initial_grade()
	if mode == "victorian_estate" and not _static_glows.is_empty():
		_rebuild_estate_point_lights()


func _setup_sky_and_god_rays() -> void:
	# 天穹流动像素云 + 大气散射层
	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -48 if mode == "victorian_estate" else -49
	add_child(_sky_layer)
	_sky_rect = ColorRect.new()
	_sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_rect.material = _sky_mat
	_sky_layer.add_child(_sky_rect)

	if mode == "victorian_estate":
		_sky_mat.set_shader_parameter("mode_night", 0.0)
		_sky_mat.set_shader_parameter("blood_moon", 0.0)
		_sky_mat.set_shader_parameter("light_pos", Vector2(0.24, 0.30))
		_sky_mat.set_shader_parameter("zenith_col", Color(0.14, 0.10, 0.24))
		_sky_mat.set_shader_parameter("mid_col", Color(0.42, 0.24, 0.42))
		_sky_mat.set_shader_parameter("horizon_col", Color(0.88, 0.52, 0.44))
		_sky_mat.set_shader_parameter("sun_col", Color(1.0, 0.86, 0.62))
		_sky_mat.set_shader_parameter("cloud_dark", Color(0.22, 0.15, 0.31))
		_sky_mat.set_shader_parameter("cloud_lit", Color(0.98, 0.74, 0.58))
		_sky_mat.set_shader_parameter("horizon_fade_top", 0.44)
		_sky_mat.set_shader_parameter("horizon_fade_bottom", 0.72)
	else:
		_sky_mat.set_shader_parameter("mode_night", 1.0)
		_sky_mat.set_shader_parameter("blood_moon", 1.0 if is_blood_moon else 0.0)
		_sky_mat.set_shader_parameter("light_pos", Vector2(0.58, 0.09))
		_sky_mat.set_shader_parameter("zenith_col", Color(0.03, 0.04, 0.10) if not is_blood_moon else Color(0.10, 0.02, 0.05))
		_sky_mat.set_shader_parameter("mid_col", Color(0.08, 0.10, 0.22) if not is_blood_moon else Color(0.24, 0.05, 0.10))
		_sky_mat.set_shader_parameter("horizon_col", Color(0.16, 0.19, 0.34) if not is_blood_moon else Color(0.42, 0.09, 0.15))
		_sky_mat.set_shader_parameter("sun_col", Color(0.80, 0.88, 1.0) if not is_blood_moon else Color(1.0, 0.28, 0.34))
		_sky_mat.set_shader_parameter("cloud_dark", Color(0.05, 0.07, 0.16))
		_sky_mat.set_shader_parameter("cloud_lit", Color(0.42, 0.52, 0.76))

	# 远景体积丁达尔光柱（穿过云层洒在远山与古堡尖顶之后！）
	_sky_ray_layer = CanvasLayer.new()
	_sky_ray_layer.layer = -46
	add_child(_sky_ray_layer)
	_sky_ray_rect = ColorRect.new()
	_sky_ray_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_ray_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky_ray_mat = ShaderMaterial.new()
	_sky_ray_mat.shader = GOD_RAY_SHADER
	_sky_ray_rect.material = _sky_ray_mat
	_sky_ray_layer.add_child(_sky_ray_rect)

	if mode == "victorian_estate":
		_sky_ray_mat.set_shader_parameter("angle", -0.34)
		_sky_ray_mat.set_shader_parameter("position", 0.24)
		_sky_ray_mat.set_shader_parameter("spread", 0.48)
		_sky_ray_mat.set_shader_parameter("cutoff", 0.14)
		_sky_ray_mat.set_shader_parameter("falloff", 0.40)
		_sky_ray_mat.set_shader_parameter("edge_fade", 0.18)
		_sky_ray_mat.set_shader_parameter("speed", 0.85)
		_sky_ray_mat.set_shader_parameter("ray1_density", 8.5)
		_sky_ray_mat.set_shader_parameter("ray2_density", 24.0)
		_sky_ray_mat.set_shader_parameter("ray2_intensity", 0.42)
		_sky_ray_mat.set_shader_parameter("intensity", 0.56)
		_sky_ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.80, 0.50, 1.0))

		# 前景柔和空气光纱（极轻量丁达尔余晖，轻抚屋檐与街道，绝不遮挡画面）
		_fg_ray_layer = CanvasLayer.new()
		_fg_ray_layer.layer = 8
		add_child(_fg_ray_layer)
		_fg_ray_rect = ColorRect.new()
		_fg_ray_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fg_ray_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fg_ray_mat = ShaderMaterial.new()
		_fg_ray_mat.shader = GOD_RAY_SHADER
		_fg_ray_rect.material = _fg_ray_mat
		_fg_ray_layer.add_child(_fg_ray_rect)
		_fg_ray_mat.set_shader_parameter("angle", -0.34)
		_fg_ray_mat.set_shader_parameter("position", 0.24)
		_fg_ray_mat.set_shader_parameter("spread", 0.50)
		_fg_ray_mat.set_shader_parameter("cutoff", 0.26)
		_fg_ray_mat.set_shader_parameter("falloff", 0.62)
		_fg_ray_mat.set_shader_parameter("edge_fade", 0.22)
		_fg_ray_mat.set_shader_parameter("speed", 0.85)
		_fg_ray_mat.set_shader_parameter("ray1_density", 8.5)
		_fg_ray_mat.set_shader_parameter("ray2_density", 22.0)
		_fg_ray_mat.set_shader_parameter("ray2_intensity", 0.34)
		_fg_ray_mat.set_shader_parameter("intensity", 0.22)
		_fg_ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.84, 0.56, 1.0))
	else:
		# 矿渊地表清冷月光（或血月猩红光束），下井后自动淡出至 0
		_sky_ray_mat.set_shader_parameter("angle", 0.26)
		_sky_ray_mat.set_shader_parameter("position", 0.58)
		_sky_ray_mat.set_shader_parameter("spread", 0.44)
		_sky_ray_mat.set_shader_parameter("cutoff", 0.20)
		_sky_ray_mat.set_shader_parameter("falloff", 0.50)
		_sky_ray_mat.set_shader_parameter("edge_fade", 0.18)
		_sky_ray_mat.set_shader_parameter("speed", 0.60)
		_sky_ray_mat.set_shader_parameter("ray1_density", 7.0)
		_sky_ray_mat.set_shader_parameter("ray2_density", 18.0)
		_sky_ray_mat.set_shader_parameter("ray2_intensity", 0.30)
		_sky_ray_mat.set_shader_parameter("intensity", 0.34)
		_sky_ray_mat.set_shader_parameter("ray_color", Color(0.68, 0.82, 1.0, 1.0) if not is_blood_moon else Color(1.0, 0.28, 0.36, 1.0))


func _rebuild_estate_point_lights() -> void:
	if _point_lights_root == null or _point_light_tex == null:
		return
	for ch in _point_lights_root.get_children():
		_point_lights_root.remove_child(ch)
		ch.queue_free()
	_point_lights.clear()
	for sg in _static_glows:
		var pl := PointLight2D.new()
		pl.texture = _point_light_tex
		pl.position = sg["pos"]
		var col: Color = sg["col"]
		pl.color = Color(col.r, col.g, col.b, 1.0)
		var rad: float = float(sg.get("r", 64.0))
		# 贴图直径 128px -> 半径 64px，按目标照明半径自适应缩放（比纯光晕更宽广以真实照亮周围墙面）
		pl.texture_scale = clampf((rad * 2.15) / 64.0, 0.9, 4.8)
		var base_e: float = float(sg.get("energy", clampf(col.a * 2.95, 0.55, 1.48)))
		pl.energy = base_e
		pl.blend_mode = Light2D.BLEND_MODE_ADD
		pl.range_z_min = -4
		pl.range_z_max = 12
		pl.shadow_item_cull_mask = 2
		pl.shadow_color = Color(.16,.11,.21,.58)
		pl.shadow_filter = Light2D.SHADOW_FILTER_NONE
		_point_lights_root.add_child(pl)
		_point_lights.append({
			"node": pl,
			"base_e": base_e,
			"flicker": float(sg.get("flicker", 0.08)),
			"phase": float(sg.get("phase", 0.0)),
		})


static func _make_soft_bloom_texture(sz: int = 128) -> Texture2D:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - half + 0.5, float(y) - half + 0.5).length() / half
			if d >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				var core: float = pow(1.0 - d, 3.2) * 0.72
				var halo: float = pow(1.0 - d, 1.65) * 0.38
				var a: float = clampf(core + halo, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


static func _make_point_light_texture(sz: int = 128) -> Texture2D:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - half + 0.5, float(y) - half + 0.5).length() / half
			if d >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				# 物理平方反比平滑衰减，避免边缘硬圈
				var fall: float = pow(1.0 - d, 2.0) * (1.0 - d * d * 0.35)
				var v: float = clampf(fall, 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v, v, v))
	return ImageTexture.create_from_image(img)


func _apply_initial_grade() -> void:
	if _post_mat == null:
		return
	if mode == "victorian_estate":
		_cur_shadow = Color(0.11, 0.08, 0.22)
		_cur_vig = 0.30
		_post_mat.set_shader_parameter("shadow_tint", _cur_shadow)
		_post_mat.set_shader_parameter("highlight_tint", Color(1.10, 0.96, 0.78))
		_post_mat.set_shader_parameter("grade_strength", 0.34)
		_post_mat.set_shader_parameter("contrast_amt", 1.09)
		_post_mat.set_shader_parameter("vignette_strength", _cur_vig)
		_post_mat.set_shader_parameter("vignette_color", Color(0.05, 0.04, 0.11))
		_post_mat.set_shader_parameter("haze_strength", 0.03)
		_post_mat.set_shader_parameter("haze_color", Color(0.20, 0.16, 0.30))
	else:
		_cur_shadow = Color(0.07, 0.08, 0.16)
		_cur_vig = 0.36
		_post_mat.set_shader_parameter("shadow_tint", _cur_shadow)
		_post_mat.set_shader_parameter("highlight_tint", Color(1.07, 0.95, 0.80))
		_post_mat.set_shader_parameter("grade_strength", 0.28)
		_post_mat.set_shader_parameter("contrast_amt", 1.05)
		_post_mat.set_shader_parameter("vignette_strength", _cur_vig)
		_post_mat.set_shader_parameter("vignette_color", Color(0.03, 0.02, 0.06))
		_post_mat.set_shader_parameter("haze_strength", 0.0)
	_cur_danger = 0.0
	_cur_poison = 0.0
	_post_mat.set_shader_parameter("danger_pulse", 0.0)
	_post_mat.set_shader_parameter("poison_pulse", 0.0)


func _seed_ambient_particles() -> void:
	_ambient_pts.clear()
	var cnt: int = AMBIENT_COUNT_ESTATE if mode == "victorian_estate" else AMBIENT_COUNT_MINE
	for i in range(cnt):
		_ambient_pts.append({
			"off": Vector2(randf_range(-420.0, 420.0), randf_range(-240.0, 220.0)),
			"vel": Vector2(randf_range(-14.0, -4.0) if mode == "victorian_estate" else randf_range(-6.0, 6.0),
				randf_range(4.0, 12.0) if mode == "victorian_estate" else randf_range(-10.0, 4.0)),
			"phase": randf() * TAU,
			"sz": randf_range(1.2, 2.4),
			"kind": i % 3,
		})


# Cosmetic sunset only. The estate calendar advances through actual expeditions.
func _estate_sunset() -> void:
	var dusk := smoothstep(28.0,148.0,_time)
	var overcast := 0.55 if GameState.day%5 == 0 else 0.0
	var cool := maxf(dusk,overcast)
	_sky_mat.set_shader_parameter("light_pos",Vector2(0.24+0.11*dusk,0.30+0.32*dusk))
	_sky_mat.set_shader_parameter("zenith_col",Color(0.14,0.10,0.24).lerp(Color("#161633"),cool))
	_sky_mat.set_shader_parameter("mid_col",Color(0.42,0.24,0.42).lerp(Color("#303565"),cool))
	_sky_mat.set_shader_parameter("horizon_col",Color(0.88,0.52,0.44).lerp(Color("#945469"),cool))
	_sky_mat.set_shader_parameter("sun_col",Color(1,0.86,0.62).lerp(Color("#be6461"),cool))
	_sky_mat.set_shader_parameter("cloud_lit",Color(0.98,0.74,0.58).lerp(Color("#726086"),cool))
	_sky_ray_mat.set_shader_parameter("intensity",0.46*(1.0-cool))


func _process(delta: float) -> void:
	if DisplayServer.get_name().contains("headless"):
		return
	_time += delta

	var c: Vector2 = _cam_center()
	# 同步相机视差到天空云海与丁达尔光柱 Shader
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("cam_x", c.x)
		if mode == "mine":
			_sky_mat.set_shader_parameter("blood_moon", 1.0 if is_blood_moon else 0.0)
			# 下井越深，地表夜空平滑隐藏，让位给深渊洞穴背景
			var ref_y: float = player.global_position.y if (player != null and is_instance_valid(player)) else c.y
			var depth_px: float = maxf(0.0, ref_y - ground_y_px)
			var sky_vis: float = 1.0 - smoothstep(0., 12. * TileWorld.TILE_SIZE, depth_px)
			_sky_rect.modulate.a = sky_vis
			if _sky_ray_mat != null:
				_sky_ray_mat.set_shader_parameter("intensity", 0.34 * sky_vis)
				_sky_ray_mat.set_shader_parameter("cam_parallax", c.x * 0.00018)
	if mode == "victorian_estate":
		if _sky_ray_mat != null:
			_sky_ray_mat.set_shader_parameter("cam_parallax", c.x * 0.00012)
			if (_time < 1.0 or (_time >= 28.0 and _time < 149.0)) and _sky_mat != null:
				_estate_sunset()
		if _fg_ray_mat != null:
			_fg_ray_mat.set_shader_parameter("cam_parallax", c.x * 0.00024)
		# 更新真实 PointLight2D 柔和火光摇曳
		for pld in _point_lights:
			var pl: PointLight2D = pld["node"]
			if not is_instance_valid(pl):
				continue
			var casts := is_instance_valid(player) and player.is_visible_in_tree() and player.global_position.distance_squared_to(pl.global_position)<pow(pl.texture_scale*54.0,2)
			if pl.shadow_enabled!=casts: pl.shadow_enabled = casts
			var flk_amt: float = float(pld["flicker"])
			var ph: float = float(pld["phase"])
			var flick: float = 1.0 + (sin(_time * 6.5 + ph) * 0.55 + sin(_time * 13.7 + ph * 1.7) * 0.45) * flk_amt
			pl.energy = float(pld["base_e"]) * flick

	# 更新瞬态战斗闪光
	for i in range(_flashes.size() - 1, -1, -1):
		var fl: Dictionary = _flashes[i]
		fl["life"] = float(fl["life"]) + delta
		if float(fl["life"]) >= float(fl["max_life"]):
			_flashes.remove_at(i)

	# 更新生态微粒相对相机窗口循环漂移
	for pt in _ambient_pts:
		var off: Vector2 = pt["off"]
		var vel: Vector2 = pt["vel"]
		var sway: float = sin(_time * 1.4 + float(pt["phase"])) * 7.0
		off += Vector2(vel.x + sway * 0.35, vel.y) * delta
		if off.x < -440.0: off.x += 880.0
		elif off.x > 440.0: off.x -= 880.0
		if off.y < -250.0: off.y += 480.0
		elif off.y > 230.0: off.y -= 480.0
		pt["off"] = off

	# 地下矿洞偶发岩顶滴水物理
	if mode == "mine" and tile_world != null and player != null:
		if _droplets.size() < 6 and randf() < delta * 1.4:
			var rx: float = c.x + randf_range(-240.0, 240.0)
			var ry: float = c.y + randf_range(-130.0, -20.0)
			var tc: Vector2i = tile_world.world_to_tile(Vector2(rx, ry))
			if tile_world.in_bounds(tc.x, tc.y + 1) and tile_world.is_solid(tc.x, tc.y) and not tile_world.is_solid(tc.x, tc.y + 1):
				var lrgb: Color = tile_world.get_tile_light_rgb(tc.x, tc.y + 1)
				if lrgb.r + lrgb.g + lrgb.b > 0.14:
					_droplets.append({"pos": Vector2(float(tc.x) * 16.0 + 8.0, float(tc.y + 1) * 16.0), "vy": 12.0})
		for di in range(_droplets.size() - 1, -1, -1):
			var dr: Dictionary = _droplets[di]
			dr["vy"] = minf(float(dr["vy"]) + 380.0 * delta, 240.0)
			var np: Vector2 = (dr["pos"] as Vector2) + Vector2(0.0, float(dr["vy"]) * delta)
			var dtc: Vector2i = tile_world.world_to_tile(np)
			if tile_world.is_solid(dtc.x, dtc.y) or tile_world.is_platform(dtc.x, dtc.y):
				PhysicsFx.spawn_dust_burst(get_parent(), tile_world, np - Vector2(0, 2.0), Vector2.UP, 2)
				_droplets.remove_at(di)
			else:
				dr["pos"] = np

	_update_post_grade(delta)
	if _world_fog_layer != null: _world_fog_layer.queue_redraw()
	if _ray_layer != null: _ray_layer.queue_redraw()
	if _glow_layer != null: _glow_layer.queue_redraw()
	if _active_light_layer != null: _active_light_layer.queue_redraw()
	if _ambient_layer != null: _ambient_layer.queue_redraw()


func _cam_center() -> Vector2:
	if cam != null and is_instance_valid(cam):
		return cam.get_screen_center_position()
	if player != null and is_instance_valid(player):
		return player.global_position + Vector2(0, -32)
	return Vector2.ZERO


func _update_post_grade(delta: float) -> void:
	if _post_mat == null:
		return
	var hp_ratio: float = float(GameState.hp) / maxf(1.0, float(GameState.get_max_hp()))
	var want_danger: float = 0.0
	if mode == "mine":
		if hp_ratio < 0.32 or GameState.bleeding_time > 0.0:
			var base_d: float = clampf((0.35 - hp_ratio) * 2.5, 0.25, 0.95) if hp_ratio < 0.35 else 0.35
			want_danger = base_d * (0.72 + 0.28 * sin(_time * 5.2))
	var want_poison: float = (0.55 + 0.25 * sin(_time * 3.0)) if (mode == "mine" and GameState.poison_time > 0.0) else 0.0
	_cur_danger = lerpf(_cur_danger, want_danger, minf(1.0, delta * 6.0))
	_cur_poison = lerpf(_cur_poison, want_poison, minf(1.0, delta * 6.0))
	_post_mat.set_shader_parameter("danger_pulse", _cur_danger)
	_post_mat.set_shader_parameter("poison_pulse", _cur_poison)

	if mode == "mine":
		var sh := Color(0.07, 0.08, 0.16)
		var vig: float = 0.36 + boss_tension * 0.14
		if is_blood_moon:
			sh = Color(0.22, 0.05, 0.10)
			vig = 0.44 + boss_tension * 0.10
		elif active_biome == "fungal":
			sh = Color(0.04, 0.14, 0.16)
		elif active_biome == "crimson_abyss":
			sh = Color(0.18, 0.05, 0.10)
			vig = 0.42 + boss_tension * 0.12
		elif active_biome == "catacombs":
			sh = Color(0.10, 0.07, 0.18)
		_cur_shadow = _cur_shadow.lerp(sh, minf(1.0, delta * 2.4))
		_cur_vig = lerpf(_cur_vig, vig, minf(1.0, delta * 2.8))
		_post_mat.set_shader_parameter("shadow_tint", _cur_shadow)
		_post_mat.set_shader_parameter("vignette_strength", _cur_vig)


func _draw_victorian_depth_fog() -> void:
	# 柔和无硬边的维多利亚暮色层次薄雾（使用径向柔光纹理拉宽铺陈，彻底告别矩形硬线！）
	if _glow_tex == null:
		return
	var c: Vector2 = _cam_center()
	for i in range(5):
		var drift: float = sin(_time * (0.28 + float(i) * 0.07) + float(i) * 1.7) * 42.0
		var mx: float = c.x + float(i - 2) * 185.0 + drift
		var my: float = ground_y_px - 34.0 - float(i % 2) * 16.0
		_draw_bloom(_world_fog_layer, Vector2(mx, my), Vector2(210.0, 56.0), Color(0.32, 0.24, 0.38, 0.18))
	# 贴地微弱琥珀暮霭
	for j in range(4):
		var drift2: float = cos(_time * 0.35 + float(j) * 2.1) * 32.0
		var gx: float = c.x + float(j - 1.5) * 220.0 + drift2
		_draw_bloom(_world_fog_layer, Vector2(gx, ground_y_px - 6.0), Vector2(180.0, 28.0), Color(0.48, 0.34, 0.36, 0.12))


func _draw_rays_and_mist() -> void:
	if mode!="mine" or tile_world==null: return
	_draw_flashes(_ray_layer)
	for beam in tile_world.patrol_beams:
		_draw_miner_beam_cone(_ray_layer,Vector2(beam.x,beam.y),Vector2.from_angle(beam.z),
			TileWorld.PATROL_RANGE,TileWorld.PATROL_ANGLE,Color(1.,.55,.21,.30*beam.w))
	# Mist belongs to lit ledges. Keep patch positions stable during scrolling.
	if _glow_tex==null or tile_world.sight==null: return
	var view := (tile_world.get_canvas_transform().affine_inverse()*tile_world.get_viewport_rect()).grow(86)
	var first := tile_world.world_to_tile(view.position)
	var last := tile_world.world_to_tile(view.end)
	for x in range(floori(first.x/8.)*8,last.x+1,8):
		if x<0 or x>=tile_world.width: continue
		for y in range(maxi(first.y,11),mini(last.y+1,tile_world.height-1)):
			if tile_world.is_solid(x,y) or not tile_world.is_solid(x,y+1): continue
			var light := tile_world.get_tile_light_rgb(x,y)
			var value := maxf(light.r,maxf(light.g,light.b))
			if value<.14: continue
			var mist := Color(.19,.46,.48) if y<AbyssRaidScene.CAVERN_Y else Color(.38,.24,.49)
			if y>=AbyssRaidScene.ABYSS_Y or is_blood_moon: mist = Color(.56,.17,.10)
			var drift := sin(_time*.43+x*.8+y*.6)*19.
			var point := tile_world.tile_to_world_center(x,y)+Vector2(roundf(drift),3)
			_draw_bloom(_ray_layer,point,Vector2(125,30),Color(mist.lerp(light,.28),value*.14))


func _draw_bloom(canvas: Node2D, pos: Vector2, half_size: Vector2, col: Color) -> void:
	canvas.draw_texture_rect(_glow_tex, Rect2(pos - half_size, half_size * 2.0), false, col)


func _draw_additive_glows() -> void:
	if _glow_tex == null:
		return
	var c: Vector2 = _cam_center()

	# 1. 维多利亚路灯/壁炉/彩窗紧致发光灯芯核（大范围墙面受光已交给真实 PointLight2D，此处只做通透灯芯辉光）
	for sg in _static_glows:
		var spos: Vector2 = sg["pos"]
		if absf(spos.x - c.x) > 480.0 or absf(spos.y - c.y) > 320.0:
			continue
		var flk_amt: float = float(sg.get("flicker", 0.08))
		var ph: float = float(sg.get("phase", 0.0))
		var flick: float = 1.0 + (sin(_time * 6.5 + ph) * 0.55 + sin(_time * 13.7 + ph * 1.7) * 0.45) * flk_amt
		# PixelCore "Landed Bloom" 原则：大幅收紧纯加色空气晕以消除暗墙上的灰蒙"肥皂泡"，墙面受光由 PointLight2D 乘材质底色着陆
		var rad: float = float(sg.get("r", 48.0)) * 0.38 * (0.96 + 0.04 * flick)
		var col: Color = sg["col"]
		_draw_bloom(_glow_layer, spos, Vector2(rad, rad), Color(col.r, col.g, col.b, col.a * 0.34 * flick))
		_draw_bloom(_glow_layer, spos, Vector2(rad * 0.30, rad * 0.30), Color(1.0, 0.94, 0.78, col.a * 0.46 * flick))

	# 2. 地下矿洞动态扫描可视范围内的火把、灯笼、秘银/金/血晶矿脉与发光菌岩
	if mode == "mine" and tile_world != null:
		var c_tc: Vector2i = tile_world.world_to_tile(c)
		var rx0: int = maxi(0, c_tc.x - 34)
		var rx1: int = mini(tile_world.width - 1, c_tc.x + 34)
		var ry0: int = maxi(0, c_tc.y - 22)
		var ry1: int = mini(tile_world.height - 1, c_tc.y + 22)
		for y in range(ry0, ry1 + 1):
			for x in range(rx0, rx1 + 1):
				var tid: int = tile_world.get_tile(x, y)
				if tile_world.sight!=null and tid in [TileWorld.T_TORCH,TileWorld.T_LANTERN,TileWorld.T_ORE_MITHRIL,TileWorld.T_ORE_BLOODSTONE,TileWorld.T_FUNGAL_ROCK]:
					if not tile_world.sight.surveys(tile_world,tile_world.world_to_tile(tile_world.sight.observer),Vector2i(x,y)): continue
				if tid == TileWorld.T_TORCH:
					var ph_t: float = float((x * 37 + y * 17) % 100) * 0.1
					var f_t: float = 1.0 + (sin(_time * 7.2 + ph_t) * 0.55 + sin(_time * 15.1 + ph_t) * 0.45) * 0.11
					var wp: Vector2 = tile_world.tile_to_world_center(x, y) + Vector2(0, -3.0)
					_draw_bloom(_glow_layer, wp, Vector2(54.0 * f_t, 54.0 * f_t), Color(1.0, 0.56, 0.18, 0.24 * f_t))
					_draw_bloom(_glow_layer, wp, Vector2(28.0 * f_t, 28.0 * f_t), Color(1.0, 0.72, 0.32, 0.34 * f_t))
					_draw_bloom(_glow_layer, wp, Vector2(11.0, 11.0), Color(1.0, 0.94, 0.72, 0.42 * f_t))
				elif tid == TileWorld.T_LANTERN:
					var ph_l: float = float((x * 19 + y * 29) % 100) * 0.1
					var f_l: float = 1.0 + sin(_time * 4.5 + ph_l) * 0.06
					var wp_l: Vector2 = tile_world.tile_to_world_center(x, y)
					var lc: Color = tile_world.lantern_colors.get(Vector2i(x, y), Color(0.95, 0.72, 0.35))
					_draw_bloom(_glow_layer, wp_l, Vector2(52.0 * f_l, 52.0 * f_l), Color(lc.r, lc.g, lc.b, 0.28 * f_l))
					_draw_bloom(_glow_layer, wp_l, Vector2(14.0, 14.0), Color(1.0, 0.95, 0.80, 0.32 * f_l))
				elif tid == TileWorld.T_ORE_MITHRIL:
					var wp_m: Vector2 = tile_world.tile_to_world_center(x, y)
					var pulse_m: float = 0.72 + 0.28 * sin(_time * 2.4 + float(x + y))
					_draw_bloom(_glow_layer, wp_m, Vector2(22.0, 22.0), Color(0.45, 0.90, 1.0, 0.20 * pulse_m))
				elif tid == TileWorld.T_ORE_BLOODSTONE:
					var wp_b: Vector2 = tile_world.tile_to_world_center(x, y)
					var pulse_b: float = 0.72 + 0.28 * sin(_time * 3.1 + float(x * 2 + y))
					_draw_bloom(_glow_layer, wp_b, Vector2(26.0, 26.0), Color(1.0, 0.24, 0.36, 0.24 * pulse_b))
				elif tid == TileWorld.T_FUNGAL_ROCK and (x + y * 3) % 5 == 0:
					var wp_f: Vector2 = tile_world.tile_to_world_center(x, y)
					_draw_bloom(_glow_layer, wp_f, Vector2(24.0, 24.0), Color(0.28, 0.88, 0.78, 0.14))


func _draw_active_lights() -> void:
	if mode == "mine" and is_instance_valid(player) and player.rig != null:
		var rig := player.rig
		var holding_torch := player.active_slot == 2 and rig.held_spr.is_visible_in_tree() and GameState.count_carried_item("item_torch") > 0
		var flk_p := 1.0 + sin(_time * 7.8) * 0.055 + sin(_time * 16.3) * 0.035
		if holding_torch:
			var flame := rig.get_lamp_origin(true)
			_draw_bloom(_active_light_layer, flame, Vector2.ONE * 58.0 * flk_p, Color(1.0, 0.66, 0.26, 0.30 * flk_p))
			_draw_bloom(_active_light_layer, flame, Vector2.ONE * 18.0, Color(1.0, 0.92, 0.66, 0.34 * flk_p))
		var lamp_on := tile_world==null or tile_world.sight==null or tile_world.sight.lamp
		var strength := rig.headlamp_strength() if lamp_on else 0.0
		if strength > 0.0:
			var lens := rig.get_lamp_origin(false)
			var halo := Vector2.ONE * (36.0 + strength * 28.0)
			_draw_bloom(_active_light_layer, lens, halo, Color(0.92, 0.80, 0.62, (0.15 + strength * 0.14) * flk_p))
			_draw_miner_beam_cone(_active_light_layer,lens, rig.headlamp_direction(), TileWorld.beam_length(strength), TileWorld.BEAM_HALF_ANGLE,
				Color(0.98, 0.86, 0.64, 0.16 + strength * 0.14))
		elif lamp_on and not holding_torch:
			var vision_bonus := GameState.get_helmet_light_bonus()
			if vision_bonus > 0.05:
				var halo := Vector2.ONE * (36.0 + vision_bonus * 28.0)
				_draw_bloom(_active_light_layer, rig.get_lamp_origin(false), halo,
					Color(0.92, 0.80, 0.62, (0.15 + vision_bonus * 0.14) * flk_p))

	if mode!="mine" or tile_world==null: _draw_flashes(_active_light_layer)

func _draw_flashes(layer: Node2D) -> void:
	for fl in _flashes:
		if mode=="mine" and tile_world!=null and tile_world.sight!=null:
			if tile_world.first_wall(tile_world.sight.observer,fl.pos)!=TileWorld.NO_WALL: continue
		var p: float = float(fl["life"]) / maxf(0.01, float(fl["max_life"]))
		var fade: float = (1.0 - p) * (1.0 - p)
		var rad_f: float = float(fl["radius"]) * (0.85 + 0.35 * p)
		var fc: Color = fl["col"]
		_draw_bloom(layer, fl["pos"] as Vector2, Vector2(rad_f, rad_f), Color(fc.r, fc.g, fc.b, fc.a * fade))


func _draw_miner_beam_cone(layer: Node2D, origin: Vector2, direction: Vector2, max_dist: float, half_angle: float, col: Color) -> void:
	# A soft centre and a feathered edge. An occluded ray vanishes instead
	# of connecting the two lit sectors across the blocking rock.
	var rays := 24
	var prev := origin
	var transparent := Color(col,0.)
	for i in range(rays+1):
		var u := float(i)*2./rays-1.
		var ray := direction.rotated(half_angle*u)
		var reach := _headlamp_reach(origin,ray,max_dist)
		var tip := origin+ray*reach
		if i>0 and prev!=origin and reach>0.:
			var weight := 1.-smoothstep(.15,1.,absf(u-1./rays))
			var start := Color(col,col.a*.72*weight)
			layer.draw_primitive(PackedVector2Array([origin,prev,tip]),PackedColorArray([start,transparent,transparent]),PackedVector2Array())
		prev = tip


func _headlamp_reach(origin: Vector2, direction: Vector2, max_dist: float) -> float:
	if tile_world == null: return max_dist
	var start := tile_world.world_to_tile(origin)
	if tile_world.is_solid(start.x, start.y): return 0.0
	var distance := 0.0
	while distance < max_dist:
		var next := minf(distance + 4.0, max_dist)
		var cell := tile_world.world_to_tile(origin + direction * next)
		if tile_world.is_solid(cell.x, cell.y): return distance
		distance = next
	return distance


func _draw_ambient_particles() -> void:
	var c: Vector2 = _cam_center()
	for pt in _ambient_pts:
		var wpos: Vector2 = c + (pt["off"] as Vector2)
		var sz: float = float(pt["sz"])
		var tw: float = 0.55 + 0.45 * sin(_time * 2.2 + float(pt["phase"]))
		var k: int = int(pt["kind"])
		if mode == "victorian_estate":
			if wpos.y > ground_y_px - 2.0:
				continue
			if k == 0:
				_ambient_layer.draw_circle(wpos, sz * 0.7, Color(1.0, 0.88, 0.64, 0.34 * tw))
			elif k == 1:
				_ambient_layer.draw_rect(Rect2(wpos, Vector2(sz * 1.4, sz * 0.8)), Color(0.72, 0.36, 0.28, 0.55 * tw))
			else:
				_ambient_layer.draw_rect(Rect2(wpos, Vector2(sz * 0.8, sz * 0.8)), Color(1.0, 0.65, 0.32, 0.38 * tw))
		else:
			if tile_world == null:
				continue
			var tc: Vector2i = tile_world.world_to_tile(wpos)
			if not tile_world.in_bounds(tc.x, tc.y) or tile_world.is_solid(tc.x, tc.y):
				continue
			var lrgb: Color = tile_world.get_tile_light_rgb(tc.x, tc.y)
			var lit: float = maxf(lrgb.r, maxf(lrgb.g, lrgb.b))
			if active_biome == "fungal" and k == 0:
				_ambient_layer.draw_circle(wpos, sz * 0.85, Color(0.38, 0.95, 0.84, (0.28 + 0.42 * lit) * tw))
			elif (active_biome == "crimson_abyss" or is_blood_moon) and k == 0:
				_ambient_layer.draw_rect(Rect2(wpos, Vector2(sz, sz)), Color(1.0, 0.38, 0.34, (0.26 + 0.48 * lit) * tw))
			elif lit > 0.16:
				_ambient_layer.draw_circle(wpos, sz * 0.65, Color(lrgb.r * 0.95, lrgb.g * 0.92, lrgb.b * 0.88, lit * 0.34 * tw))

	for dr in _droplets:
		var dpos: Vector2 = dr["pos"]
		_ambient_layer.draw_line(dpos - Vector2(0, 3.0), dpos, Color(0.68, 0.86, 0.98, 0.72), 1.2)
