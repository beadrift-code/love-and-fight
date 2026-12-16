extends Node2D
## Studio-Grade 72-Frame Castlevania / Blasphemous-Style Swordmaster Rig for Crimson Duke Phase 1 & Shadow Echo.
## - Uses assets/sprites/monsters/crimson_duke_duel_atlas.png (12x6 grid, 160x120 cells, ground pivot 80,110)
## - All combat glints, chest execution seals, and sword slashes use strictly pixel-quantized CanvasItem shaders
##   (ZERO smooth vector circles, ZERO double-layered polygon clutter!).

enum Glint { NONE, PARRY, DELAY, HEAVY }

const JUICE := preload("res://scripts/combat/combat_juice_vfx.gd")
const IMPACT_SHADER := preload("res://scripts/effects/pixel_impact_vfx.gdshader")
const ATLAS_PATH := "res://assets/sprites/monsters/crimson_duke_duel_atlas.png"
const BASE_WEAPON := "wpn_blade_t5_crimson"
const CELL_W := 160.0
const CELL_H := 120.0
const PIVOT_X := 80.0
const PIVOT_Y := 110.0

var facing: int = -1
var is_shadow: bool = false
var current_weapon_id: String = BASE_WEAPON

var glint_kind: int = Glint.NONE
var glint_energy: float = 0.0
var glint_local: Vector2 = Vector2(22.0, -64.0)
var guard_active: bool = false
var deflect_flash: float = 0.0
var staggered: bool = false
var hit_flash: float = 0.0
var afterimage_active: bool = false
var ground_offset_y: float = 0.0

var _visual_root := Node2D.new()
var _body_spr := Sprite2D.new()
var _glint_quad := ColorRect.new()
var _glint_mat := ShaderMaterial.new()
var _seal_quad := ColorRect.new()
var _seal_mat := ShaderMaterial.new()
var _sheet_tex: Texture2D
var _row: int = 0
var _col: int = 0
var _time: float = 0.0
var _ghost_cd: float = 0.0
var _bleed_mist_cd: float = 0.0
var _ghosts: Array[Dictionary] = []
var _dust: Array[Dictionary] = []
var _scale_mag: float = 1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 9 if not is_shadow else 8
	_scale_mag = 1.0 if not is_shadow else 0.94

	_load_atlas()
	add_child(_visual_root)

	_body_spr.texture = _sheet_tex
	_body_spr.hframes = 12
	_body_spr.vframes = 6
	_body_spr.centered = false
	_body_spr.offset = Vector2(-PIVOT_X, -PIVOT_Y)
	_body_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visual_root.add_child(_body_spr)

	# Compact pixel-quantized Sekiro Blade Glint (28x28 — NO giant pink vector circle!)
	_glint_mat.shader = IMPACT_SHADER
	_glint_mat.set_shader_parameter("mode", 1)
	_glint_mat.set_shader_parameter("pixel_grid", 28.0)
	_glint_quad.size = Vector2(30.0, 30.0)
	_glint_quad.material = _glint_mat
	_glint_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glint_quad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glint_quad.z_index = 5
	_glint_quad.hide()
	add_child(_glint_quad)

	# Compact pixel-quantized Crimson-Gold Execution Seal on chest when posture-broken
	_seal_mat.shader = IMPACT_SHADER
	_seal_mat.set_shader_parameter("mode", 2)
	_seal_mat.set_shader_parameter("pixel_grid", 24.0)
	_seal_mat.set_shader_parameter("col_core", Color("#fff4be"))
	_seal_mat.set_shader_parameter("col_mid", Color("#ff2e54"))
	_seal_mat.set_shader_parameter("col_edge", Color("#ffd466"))
	_seal_quad.size = Vector2(24.0, 24.0)
	_seal_quad.material = _seal_mat
	_seal_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_quad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_seal_quad.z_index = 5
	_seal_quad.hide()
	add_child(_seal_quad)

	set_frame(0, 0)
	_apply_tint()


func _load_atlas() -> void:
	if ResourceLoader.exists(ATLAS_PATH):
		_sheet_tex = load(ATLAS_PATH) as Texture2D
	if _sheet_tex == null:
		var abs_png := ProjectSettings.globalize_path(ATLAS_PATH)
		var img := Image.load_from_file(abs_png)
		if img != null:
			_sheet_tex = ImageTexture.create_from_image(img)


func set_weapon_id(def_id: String) -> void:
	var target := def_id if (not def_id.is_empty() and not ItemDB.get_item(def_id).is_empty()) else BASE_WEAPON
	current_weapon_id = target


func restore_signature_weapon() -> void:
	current_weapon_id = BASE_WEAPON


func set_frame(row: int, col: int) -> void:
	_row = clampi(row, 0, 5)
	_col = clampi(col, 0, 11)
	_body_spr.frame = _row * 12 + _col


func emit_slash_vfx(style: String, aim_dir: Vector2, reach: float, combo_step: int, is_finisher: bool, subtype := "blade") -> void:
	var host := get_parent().get_parent() if get_parent() != null else null
	if host == null: return
	var pivot := global_position + Vector2(float(facing) * 14.0, -44.0)
	var col_mid := Color("#ff2d54") if (is_finisher or subtype == "blade") else Color("#ffb85c")
	var col_edge := Color("#6b0c24") if (is_finisher or subtype == "blade") else Color("#7a2c1c")
	if style == "iaido":
		JUICE.spawn_iaido_rift(host, pivot - aim_dir * 18.0, pivot + aim_dir * (reach + 86.0))
	elif style == "plunge":
		JUICE.spawn_ground_shockwave(host, global_position + Vector2(float(facing) * 16.0, 0.0), reach * 1.25, Color("#ff2c58"))
	elif style == "spin":
		JUICE.spawn_spin_slash(host, pivot, reach + 12.0, float(facing))
	elif style == "thrust" or subtype == "spear":
		JUICE.spawn_slash_arc(host, pivot + aim_dir * 20.0, aim_dir, reach + 18.0, col_mid, col_edge, false, 2)
	else:
		var flip_arc := (combo_step % 2 == 1) != (facing < 0)
		if style == "rise_cut":
			flip_arc = facing > 0
		JUICE.spawn_slash_arc(host, pivot, aim_dir, reach + 8.0, col_mid, col_edge, flip_arc, 0)


func spawn_dust(count: int, push_dir: float) -> void:
	for i in count:
		_dust.append({
			"pos": global_position + Vector2(randf_range(-14.0, 14.0), randf_range(-3.0, 0.0)),
			"vel": Vector2(push_dir * randf_range(34.0, 96.0) + randf_range(-18.0, 18.0), randf_range(-44.0, -10.0)),
			"life": randf_range(0.16, 0.32),
			"max": 0.32,
			"sz": 2.0 if i % 2 == 0 else 1.0,
		})


func trigger_hit_flash() -> void:
	hit_flash = 1.0


func trigger_deflect_spark() -> void:
	deflect_flash = 1.0


func step_visuals(delta: float, airborne_height: float = 0.0, bleeding: bool = false) -> void:
	_time += delta
	ground_offset_y = maxf(0.0, airborne_height)
	hit_flash = maxf(0.0, hit_flash - delta * 7.5)
	deflect_flash = maxf(0.0, deflect_flash - delta * 5.8)

	_visual_root.scale = Vector2(float(facing) * _scale_mag, _scale_mag)
	_apply_tint()
	_sync_pixel_cues()

	if bleeding and not is_shadow:
		_bleed_mist_cd -= delta
		if _bleed_mist_cd <= 0.0:
			_bleed_mist_cd = 0.36
			var host := get_parent().get_parent() if get_parent() != null else null
			if host != null:
				JUICE.spawn_blood_mist(host, global_position + Vector2(0.0, -44.0))

	if afterimage_active:
		_ghost_cd -= delta
		if _ghost_cd <= 0.0:
			_ghost_cd = 0.032
			_ghosts.append({
				"world_pos": global_position,
				"facing": facing,
				"row": _row,
				"col": _col,
				"life": 0.22,
				"max": 0.22,
			})
	else:
		_ghost_cd = 0.0

	for i in range(_ghosts.size() - 1, -1, -1):
		var g: Dictionary = _ghosts[i]
		g["life"] = float(g["life"]) - delta
		if float(g["life"]) <= 0.0:
			_ghosts.remove_at(i)

	for i in range(_dust.size() - 1, -1, -1):
		var d: Dictionary = _dust[i]
		d["life"] = float(d["life"]) - delta
		if float(d["life"]) <= 0.0:
			_dust.remove_at(i)
		else:
			var vel: Vector2 = d["vel"]
			vel.y += 180.0 * delta
			d["vel"] = vel
			d["pos"] = (d["pos"] as Vector2) + vel * delta

	queue_redraw()


func _sync_pixel_cues() -> void:
	var f := float(facing)
	# Compact pixel blade telegraph glint
	if glint_kind != Glint.NONE and glint_energy > 0.04:
		_glint_quad.show()
		var bp := Vector2(glint_local.x * f, glint_local.y)
		_glint_quad.position = (bp - _glint_quad.size * 0.5).round()
		_glint_mat.set_shader_parameter("progress", 1.0 - clampf(glint_energy, 0.0, 1.0))
		if glint_kind == Glint.HEAVY:
			_glint_mat.set_shader_parameter("col_mid", Color("#ff2854"))
			_glint_mat.set_shader_parameter("col_edge", Color("#ff8aa2"))
		elif glint_kind == Glint.DELAY:
			_glint_mat.set_shader_parameter("col_mid", Color("#ffcf56"))
			_glint_mat.set_shader_parameter("col_edge", Color("#ff7644"))
		else:
			_glint_mat.set_shader_parameter("col_mid", Color("#b8eeff"))
			_glint_mat.set_shader_parameter("col_edge", Color("#64b4ff"))
	else:
		_glint_quad.hide()

	# Crisp pixel execution diamond seal on chest when posture-broken
	if staggered:
		_seal_quad.show()
		var cp := Vector2(f * 6.0, -34.0)
		_seal_quad.position = (cp - _seal_quad.size * 0.5).round()
		_seal_mat.set_shader_parameter("progress", fposmod(_time * 2.2, 1.0))
	else:
		_seal_quad.hide()


func _apply_tint() -> void:
	if is_shadow:
		var pulse := 0.62 + 0.14 * sin(_time * 14.0)
		_visual_root.modulate = Color(1.50, 0.24, 0.54, pulse)
	elif hit_flash > 0.0:
		_visual_root.modulate = Color.WHITE.lerp(Color(2.2, 1.9, 1.95, 1.0), hit_flash)
	elif guard_active:
		_visual_root.modulate = Color(1.06, 1.12, 1.24, 1.0)
	elif staggered:
		var st_pulse := 0.94 + 0.12 * sin(_time * 12.0)
		_visual_root.modulate = Color(1.16 * st_pulse, 1.02 * st_pulse, 0.80, 1.0)
	elif current_weapon_id != BASE_WEAPON:
		_visual_root.modulate = Color(1.22, 0.82, 1.06, 1.0)
	else:
		_visual_root.modulate = Color.WHITE


func _draw() -> void:
	# 1. World-space Crimson Pixel Afterimages
	if _sheet_tex != null:
		for g: Dictionary in _ghosts:
			var alpha := clampf(float(g["life"]) / float(g["max"]), 0.0, 1.0)
			var local_pos := to_local(g["world_pos"] as Vector2)
			var gf := float(g["facing"])
			var src := Rect2(float(int(g["col"])) * CELL_W, float(int(g["row"])) * CELL_H, CELL_W, CELL_H)
			var col := Color(0.95, 0.14, 0.36, 0.48 * alpha * alpha) if not is_shadow else Color(0.95, 0.12, 0.44, 0.28 * alpha)
			draw_set_transform(local_pos, 0.0, Vector2(gf * _scale_mag, _scale_mag))
			draw_texture_rect_region(_sheet_tex, Rect2(-PIVOT_X, -PIVOT_Y, CELL_W, CELL_H), src, col)
		draw_set_transform(Vector2.ZERO)

	# 2. Grounded Contact Shadow
	var shadow_scale := clampf(1.0 - ground_offset_y / 160.0, 0.30, 1.0)
	draw_set_transform(Vector2(0, 1.0), 0.0, Vector2(shadow_scale, 0.24 * shadow_scale))
	draw_circle(Vector2.ZERO, 22.0, Color(0.02, 0.01, 0.04, (0.55 if not is_shadow else 0.28) * shadow_scale))
	draw_set_transform(Vector2.ZERO)

	# 3. Ground Skid & Slam Dust (integer-snapped pixel cubes)
	for d: Dictionary in _dust:
		var a := clampf(float(d["life"]) / float(d["max"]), 0.0, 1.0)
		var lp := to_local(d["pos"] as Vector2).round()
		var sz := float(d["sz"])
		draw_rect(Rect2(lp, Vector2(sz, sz)), Color(0.80, 0.66, 0.68, 0.72 * a))
