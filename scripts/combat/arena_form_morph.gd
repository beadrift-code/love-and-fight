extends Node2D
## Cosmetic transition driven by the same physics clock as the new body's invulnerability.

const LAYERS := preload("res://scripts/combat/arena_form_layers.gd")
const ART := preload("res://scripts/combat/arena_spell_art.gd")
const DURATION := 1.24
const BREAK_AT := 0.34
const REVEAL_AT := 0.63
const SILK := "mini_spider_queen"
const SPORE := "mini_fungal_colossus"
const BLOOD := "mini_crimson_duke"
const STORM := "boss_warden"
const COLORS := {
	SILK: Color("#ead4ff"), SPORE: Color("#f5d483"),
	BLOOD: Color("#ff8aab"), STORM: Color("#d0efff"),
}
const SOUNDS := {
	SILK: ["sfx_brood_call", "sfx_brood_web", "sfx_arena_strike_silk"],
	SPORE: ["sfx_colossus_draw", "sfx_heavy_shatter", "sfx_arena_strike_spore"],
	BLOOD: ["sfx_duke_draw", "sfx_duke_crescent", "sfx_boss_roar"],
	STORM: ["sfx_warden_draw", "sfx_land_heavy", "sfx_arena_strike_storm"],
}

var _kind: String
var _ink: Color
var _old: Sprite2D
var _old_feet: Vector2
var _old_center: Vector2
var _body_offset: Vector2
var _body_scale: Vector2
var _room_top: float
var _elapsed := 0.0


static func reveal(seconds: float) -> float:
	return smoothstep(BREAK_AT + 0.07, DURATION - 0.19, seconds)


func begin(source: CaveEnemy, sprite: Sprite2D, destination: Vector2) -> void:
	_kind = source.kind
	_ink = COLORS[_kind]
	z_as_relative = false
	z_index = LAYERS.ART_Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	source.get_parent().add_child(self)
	global_position = destination
	_old_feet = to_local(source.global_position)
	_body_offset = sprite.position
	_old_center = _old_feet + _body_offset
	_room_top = source.arena_bounds.position.y - destination.y
	_body_scale = sprite.scale
	var cell := sprite.get_rect().size
	var frame := AtlasTexture.new()
	frame.atlas = sprite.texture
	frame.region = Rect2(Vector2(sprite.frame_coords) * cell, cell)
	frame.filter_clip = true
	_old = Sprite2D.new()
	_old.texture = frame
	_old.flip_h = sprite.flip_h
	_old.scale = _body_scale
	_old.position = _old_center
	_old.modulate = sprite.modulate
	add_child(_old)
	_play(0, _old_center, -3.0)


func _play(cue: int, at: Vector2, volume: float) -> void:
	AudioManager.play_sfx_at(SOUNDS[_kind][cue], to_global(at), volume, 0.0, 680.0)


func _physics_process(delta: float) -> void:
	var previous := _elapsed
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	if previous < BREAK_AT and _elapsed >= BREAK_AT:
		_play(1, _old_center, -2.5)
		Fx.directional_shake(get_tree(), Vector2.RIGHT if _kind == BLOOD else Vector2.UP, 4.5, 0.16)
	if previous < REVEAL_AT and _elapsed >= REVEAL_AT:
		_play(2, Vector2(0, -60), -1.5)
		var direction := Vector2.DOWN if _kind == STORM else Vector2.UP
		Fx.directional_shake(get_tree(), direction, 8.8 if _kind in [SPORE, STORM] else 6.4, 0.25)
		Fx.camera_punch_zoom(get_tree(), 1.021, 0.24)
	_pose_shell()
	queue_redraw()


func _pose_shell() -> void:
	var tension := smoothstep(0.0, BREAK_AT, _elapsed)
	var split := smoothstep(BREAK_AT, REVEAL_AT + 0.12, _elapsed)
	var sway := sin(_elapsed * 72.0) * tension * (1.0 - split)
	var side := -1.0 if _old.flip_h else 1.0
	var feet := _old_feet
	var squish := Vector2.ONE
	match _kind:
		SILK:
			feet.y -= 82.0 * split + 10.0 * tension
			squish = Vector2(1.0 - 0.23 * tension, 1.0 + 0.18 * split)
		SPORE:
			feet.x += sway * 2.0
			squish = Vector2(1.0 + 0.20 * tension, 1.0 - 0.40 * tension)
		BLOOD:
			feet.x += side * (65.0 * split - 9.0 * tension)
			squish = Vector2(1.0 + 0.64 * split, 1.0 - 0.25 * split)
		STORM:
			feet.x += sway
			squish = Vector2(1.0 + 0.10 * tension, 1.0 - 0.16 * tension)
	_old.scale = _body_scale * squish
	_old.position = (feet + _body_offset * squish).round()
	_old.rotation = side * (0.19 * tension if _kind == BLOOD else 0.02 * sway)
	_old.modulate = Color(Color.WHITE.lerp(_ink, tension * 0.44), 1.0 - split)


func _draw() -> void:
	var tension := smoothstep(0.0, BREAK_AT, _elapsed)
	var entry := reveal(_elapsed)
	var tail := 1.0 - smoothstep(0.79, DURATION, _elapsed)
	var split := clampf((_elapsed - BREAK_AT) / (DURATION - BREAK_AT), 0.0, 1.0)
	match _kind:
		SILK: _silk(tension, entry, tail)
		SPORE: _roots(entry, tail)
		BLOOD: _blood(tension, entry, tail)
		STORM: _altar(tension, entry, tail)
	if split > 0.0:
		var fracture := _old_center if _kind != SILK else _old_center + Vector2(0, -28)
		_debris(fracture, split, 1.0 - split)


func _silk(tension: float, entry: float, tail: float) -> void:
	for i in 3:
		var x := float((i - 1)*2)
		var hook := Vector2(x * 51, _room_top)
		var end := _old.position * (1.0 - entry) + Vector2(x * 19, -124) * entry
		var elbow := hook.lerp(end, 0.65) + Vector2(x * 5 * (1.0 - tension), 12 * (1.0 - tension))
		var thread := PackedVector2Array([hook.round(), elbow.round(), end.round()])
		draw_polyline(thread, Color(_ink, tail * 0.15), 3)
		draw_polyline(thread, Color(_ink, tail * (0.33 + tension * 0.60)), 1 + i % 2)
		_mote(elbow.lerp(end, clampf(_elapsed + i * 0.09, 0.0, 1.0)), 3, tail)
	if entry > 0.0:
		var area := Rect2(Vector2(-82, -251 + 31 * entry), Vector2(164, 126))
		ART.paint(self, _kind, 1, area, sin(entry * PI) * 0.73)


func _roots(entry: float, tail: float) -> void:
	var crawl := smoothstep(BREAK_AT - 0.12, REVEAL_AT + 0.10, _elapsed)
	for side in [-1, 1]:
		for fan in 4:
			var tip := Vector2(side * (26 + fan * 23) * crawl, -3.0 - fan * 3.0)
			var elbow := tip * 0.48 + Vector2(0, -17 - fan % 2 * 8)
			var root := PackedVector2Array([Vector2(0, -1), elbow.round(), tip.round()])
			draw_polyline(root, Color(_ink, tail * 0.22), 7 - fan)
			draw_polyline(root, Color(_ink, crawl * tail * 0.80), 3)
			_mote(tip, 3 + fan % 2, crawl * tail)
	if entry > 0.0:
		var width := lerpf(68, 240, entry)
		ART.paint(self, _kind, 1, Rect2(Vector2(-width * 0.5, -92), Vector2(width, 94)), sin(entry * PI) * 0.92)


func _blood(tension: float, entry: float, tail: float) -> void:
	var cut := smoothstep(BREAK_AT - 0.03, REVEAL_AT, _elapsed)
	var side := -1.0 if _old.flip_h else 1.0
	var blade := _old_center + Vector2(side * lerpf(-48, 76, cut), -10)
	ART.paint(self, _kind, 2, Rect2(blade - Vector2(39, 46), Vector2(78, 92)),
		tension * (1.0 - cut * 0.90), side < 0.0, side * -0.28)
	for i in 9:
		var travel := clampf(cut * 1.18 - i * 0.022, 0.0, 1.0)
		var at := _old_center.lerp(Vector2(0, -142), travel) + Vector2(side * (4 - i) * 12, sin(i * 2.1 + cut * 5.0) * 26)
		var streak := at - Vector2(side * (14 + i * 3), 12)
		draw_line(streak.round(), at.round(), Color(_ink, tail * cut * 0.24), 4)
		draw_line(streak.round(), at.round(), Color(_ink, tail * cut), 2)
		_mote(at, 4, tail * cut)
	if entry > 0.0:
		var moon := Vector2(0, -171)
		ART.paint(self, _kind, 3, Rect2(moon - Vector2(101, 97), Vector2(202, 194)), sin(entry * PI) * 0.84)


func _altar(tension: float, entry: float, tail: float) -> void:
	for ring in 3:
		var reach := (46 + ring * 42) * maxf(0.05, tension)
		var line := PackedVector2Array()
		for point in 9:
			var turn := point * TAU / 8.0
			line.append((Vector2(0, -3) + Vector2.from_angle(turn) * Vector2(reach, 4 + ring * 5)).round())
		draw_polyline(line, Color(_ink, tension * tail * 0.21), 4)
		draw_polyline(line, Color("#e9c279", tension * tail * 0.88), 2)
		if ring == 2:
			for point in 8: _mote(line[point], 4, entry * tail)
	if entry <= 0.0: return
	var lightning := PackedVector2Array([Vector2(-20, _room_top), Vector2(15, -211),
		Vector2(-16, -156), Vector2(9, -94), Vector2.ZERO])
	var flash := exp(-absf(_elapsed - REVEAL_AT) * 9.0) * tail
	draw_polyline(lightning, Color("#657fb5", flash * 0.7), 16)
	draw_polyline(lightning, Color(_ink, flash), 6)
	draw_polyline(lightning, Color("#fff6df", flash), 2)
	ART.paint(self, _kind, 1, Rect2(Vector2(-78, -121), Vector2(156, 122)), sin(entry * PI) * 0.78)


func _debris(at: Vector2, travel: float, fade: float) -> void:
	for i in 19:
		var direction := Vector2.from_angle(i * 2.39996 - 0.22)
		var offset := direction * (24.0 + (i % 6) * 14.0) * sqrt(travel)
		offset.y += travel * travel * (42 if _kind != SILK else 11)
		var point := (at + offset).round()
		draw_line(point, point - direction * (4 + i % 4), Color(_ink, fade * 0.61), 2)
		_mote(point, 2 + i % 3, fade)


func _mote(at: Vector2, size: int, alpha: float) -> void:
	var point := at.round()
	draw_colored_polygon(PackedVector2Array([point - Vector2(0, size), point + Vector2(size, 0),
		point + Vector2(0, size), point - Vector2(size, 0)]), Color(_ink, alpha))
