class_name CombatReadout
extends Node2D
## Project world anchors onto the HUD, then draw every mark on the logical pixel grid.
const DIGITS := preload("res://assets/fonts/LLPixelFun-Regular.ttf")
const TEXT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const MERGE_WINDOW := 0.12
const HIT_TIME := 0.48
const ARC_TIME := 0.26
const HINT_TIME := 2.2
const HINT_READ_TIME := 0.75

class Impact:
	var at: Vector2
	var mark: StringName
	var amount := 0
	var color: Color
	var age := 0.0
	var on_player := false
	var healing := false

var viewer: PlayerSide
var _impacts: Dictionary = {}
var _enemy_clocks: Dictionary = {}
signal incoming_hit(direction: Vector2)
var _arc_direction := Vector2.ZERO
var _arc_left := 0.0
var _hints: Array[StringName] = []
var hint_offset := 0
var _hint: StringName
var _hint_left := 0.0
var _boarding := false


var _trait_id := ""
var _trait_time := 0.0
var _trait_color := CombatMarks.GOLD

static func trigger_trait(actor: Node2D, gear: ItemInstance, key: String) -> void:
	if gear == null: return
	for a in gear.affixes:
		if a.id!=key and GearCraft.SEAL_EFFECT.get(a.id,"")!=key: continue
		var display := for_actor(actor)
		if display == null: return
		display._trait_id = a.id
		display._trait_time = 1.15
		display._trait_color = ItemDB.get_rarity_info(gear.quality).color
		display.queue_redraw()
		return

func _ready() -> void:
	add_to_group(&"combat_readout")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1


static func for_actor(actor: Node) -> CombatReadout:
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return null
	for display: CombatReadout in actor.get_tree().get_nodes_in_group(&"combat_readout"):
		if is_instance_valid(display.viewer):
			var world := display.viewer.get_parent()
			if world == actor or world.is_ancestor_of(actor):
				return display
	return null


static func pop(actor: Node2D, mark: StringName, amount := 0, color := CombatMarks.PAPER, at := Vector2.INF) -> void:
	var display := for_actor(actor)
	if display != null:
		var contact := actor.global_position + Vector2(0, -16) if at == Vector2.INF else at
		display._add_impact(actor, contact, mark, amount, color)


static func injury(player: PlayerSide, damage: int, mark: StringName, source_direction: Vector2) -> void:
	var display := for_actor(player)
	if display == null:
		return
	display._add_impact(player, player.global_position + Vector2(0, -16), mark, damage, CombatMarks.ROSE)
	display._arc_direction = source_direction.normalized()
	display._arc_left = ARC_TIME
	display.incoming_hit.emit(display._arc_direction)


static func objective(actor: Node2D, mark: StringName) -> void:
	var display := for_actor(actor)
	if display != null:
		var at := actor.global_position + Vector2(0, -16)
		if display.get_viewport_rect().has_point(display.viewer.get_canvas_transform() * at) and display._in_sight(at):
			display.teach(mark, true)


func set_boarding(active: bool) -> void:
	_boarding = active
	if not active: return
	# An interrupted lesson may be shown again on its next real trigger.
	_hints.clear()
	_hint = &""
	_hint_left = 0.0
	queue_redraw()


func teach(mark: StringName, urgent := false) -> void:
	if _boarding or mark == &"" or GameState.known_combat_marks.has(mark) or mark == _hint or _hints.has(mark):
		return
	if urgent:
		if _hint not in [&"core", &"totem"]:
			if _hint != &"" and not GameState.known_combat_marks.has(_hint) and not _hints.has(_hint):
				_hints.push_front(_hint)
			_hint_left = 0.0
		_hints.push_front(mark)
	else:
		_hints.append(mark)


static func _rank(mark: StringName) -> int:
	match mark:
		&"phoenix", &"ward", &"execute": return 4
		&"shatter", &"hemorrhage", &"parry": return 3
		&"crit", &"blast", &"block": return 2
		&"": return 0
		_: return 1


func _add_impact(actor: Node2D, at: Vector2, mark: StringName, amount: int, color: Color) -> void:
	if not get_viewport_rect().has_point(viewer.get_canvas_transform() * at):
		return
	if actor is CaveEnemy and not _in_sight(at):
		return
	var healing := mark == &"heal"
	# Keep Boss duels clean & decisive: suppress tiny incidental lifesteal/regen "+3" popups over the duelists
	if healing and amount <= 10 and is_instance_valid(viewer) and viewer.get_parent() is BossArena:
		return
	var key := actor.get_instance_id()
	if actor == viewer and amount == 0:
		key = 0
	elif healing:
		key = -key
	var hit: Impact = _impacts.get(key)
	if hit == null or hit.age > MERGE_WINDOW:
		hit = Impact.new()
		_impacts[key] = hit
	hit.at = at
	hit.amount += amount
	if _rank(mark) >= _rank(hit.mark):
		hit.mark = mark
		hit.color = color
	hit.healing = healing
	hit.on_player = actor == viewer
	teach(hit.mark)


func _hint_live(mark: StringName) -> bool:
	if mark == &"reload": return viewer._active_reload_buff
	if mark in [&"opening",&"powder",&"pin",&"airborne",&"hunt"]:
		for states: Dictionary in _enemy_clocks.values():
			if states.has(mark): return true
		return false
	return true


func _process(delta: float) -> void:
	if not is_instance_valid(viewer):
		return
	_trait_time = maxf(0,_trait_time-delta)
	for key in _impacts.keys():
		var hit: Impact = _impacts[key]
		hit.age += delta
		if hit.age >= HIT_TIME:
			_impacts.erase(key)
	_arc_left = maxf(0.0, _arc_left - delta)
	if not viewer.controls_locked and is_visible_in_tree():
		if not _hint_live(_hint): _hint_left = 0.0
		if _hint_left > 0.0:
			_hint_left = maxf(0.0, _hint_left - delta)
			if _hint_left <= HINT_TIME - HINT_READ_TIME and not GameState.known_combat_marks.has(_hint):
				GameState.known_combat_marks[_hint] = true
		if _hint_left == 0.0:
			_hint = &""
			while not _hints.is_empty():
				var next: StringName = _hints.pop_front()
				if not _hint_live(next): continue
				_hint = next
				_hint_left = HINT_TIME
				break
	queue_redraw()


func _in_sight(at: Vector2) -> bool:
	return EnemyAttackPattern.clear_segment(viewer.tile_world, viewer.global_position + Vector2(0, -16), at)


func _draw() -> void:
	if not is_instance_valid(viewer):
		return
	var camera := viewer.get_canvas_transform()
	_draw_conditions(camera)
	if not viewer.controls_locked: _draw_timing(camera)
	var occupied: Array[Rect2] = []
	for hit: Impact in _impacts.values():
		_draw_hit(hit, camera, occupied)
	if _trait_time>0 and not viewer.controls_locked:
		var title := Loc.t(GearCraft.AFFIX[_trait_id][0])
		var width := ceili(TEXT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+27
		var at := Vector2(8,61)
		draw_rect(Rect2(at,Vector2(width,19)),Color("#211e2bef"))
		draw_rect(Rect2(at,Vector2(2,19)),_trait_color)
		draw_texture_rect_region(CombatMarks.ATLAS,Rect2(at+Vector2(4,1),Vector2(16,16)),CombatMarks.region(GearCraft.TRAIT_MARK[_trait_id]))
		draw_string(TEXT,at+Vector2(22,14),title,HORIZONTAL_ALIGNMENT_LEFT,-1,12,_trait_color)
	if _arc_left > 0.0 and not _arc_direction.is_zero_approx():
		var center := camera * (viewer.global_position + Vector2(0, -18))
		var r := 17.0 + (1.0 - _arc_left / ARC_TIME) * 4.0
		var arc := PackedVector2Array()
		for i in 7:
			var angle := _arc_direction.angle() + lerpf(-0.64, 0.64, i / 6.0)
			arc.append((center + Vector2.from_angle(angle) * r).round())
		draw_polyline(arc, CombatMarks.INK, 3)
		draw_polyline(arc, CombatMarks.ROSE, 1)
	if _hint != &"" and not viewer.controls_locked:
		var words := Loc.t(CombatMarks.GUIDE[_hint])
		var width := ceili(TEXT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x)
		draw_rect(Rect2(8, 41 + hint_offset, width + 19, 15), Color("#201c29ee"))
		_symbol(_hint, Vector2(10, 43 + hint_offset))
		draw_string(TEXT, Vector2(23, 52 + hint_offset), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CombatMarks.PAPER)


# Project once onto the HUD. A mine camera at half scale must not halve the
# timing band, or make the moving cursor cover the success interval.
func _draw_timing(camera: Transform2D) -> void:
	var loading := viewer.reload_timer > 0 and viewer.reload_total > 0
	if not loading and not viewer.swap_followup_ready(): return
	var anchor := (camera * (viewer.global_position - Vector2(0,19))).round()
	var bounds := get_viewport_rect()
	if not bounds.has_point(anchor): return
	var span := 42 if loading else 16
	var at := Vector2(anchor.x - (span+16)/2,anchor.y-46)
	if not loading:
		var room := viewer.get_parent()
		if room is BossArena:
			# Keep quick-swap badge neatly docked in the top-left HUD during Boss duels (never over characters!)
			at = Vector2(10, 74)
		else:
			at.x -= viewer.facing * 11
			at.y -= 6
	if at.y < 40: at.y = (camera * viewer.global_position).y + 6
	at = at.clamp(Vector2(3,3),bounds.end-Vector2(span+20,18)).round()
	var ready := not loading or viewer.perfect_reload_ready()
	var ink := CombatMarks.GOLD if ready else (CombatMarks.ROSE if viewer._reload_jammed else CombatMarks.PAPER)
	var key := "R" if loading else "X"
	if UiFeedback.active_pad >= 0: key = "↑" if loading else "→"
	draw_rect(Rect2(at+Vector2(1,0),Vector2(13,14)),CombatMarks.INK)
	draw_rect(Rect2(at+Vector2(0,1),Vector2(15,12)),CombatMarks.INK)
	draw_rect(Rect2(at+Vector2(1,1),Vector2(13,11)),ink if ready else Color("#514c5a"))
	draw_rect(Rect2(at+Vector2(2,12),Vector2(11,1)),ink.darkened(0.38))
	if loading and viewer._reload_jammed:
		_symbol(&"jam",at+Vector2(2,1))
	else:
		draw_string(TEXT,at+Vector2(1,11),key,HORIZONTAL_ALIGNMENT_CENTER,13,12,CombatMarks.INK if ready else ink)
	var start := at + Vector2(15,0)
	if not loading:
		var ratio := clampf(viewer._swap_combo_t / PlayerSide.Moves.SWAP_WINDOW,0,1)
		draw_rect(Rect2(start,Vector2(16,14)),CombatMarks.INK)
		_symbol(&"swap",start+Vector2(3,0))
		draw_rect(Rect2(start+Vector2(1,11),Vector2(maxf(1,ceilf(13*ratio)),2)),CombatMarks.GOLD)
		return
	var track := start + Vector2(0,4)
	var passed := roundi(40 * viewer.reload_progress())
	draw_rect(Rect2(track-Vector2(1,2),Vector2(43,10)),CombatMarks.INK)
	draw_rect(Rect2(track,Vector2(40,6)),Color("#484154"))
	if passed > 0:
		draw_rect(Rect2(track+Vector2(0,1),Vector2(passed,4)),CombatMarks.ROSE if viewer._reload_jammed else Color("#7bb9ca"))
	if not viewer._reload_jammed:
		var start_px := roundi(40 * PlayerSide.Moves.RELOAD_BEGIN)
		var band_width := roundi(40 * PlayerSide.Moves.RELOAD_END) - start_px
		draw_rect(Rect2(track+Vector2(start_px,-1),Vector2(band_width,8)),Color("#ffe7a5") if ready else Color("#d5994e"))
		draw_rect(Rect2(track+Vector2(start_px,0),Vector2(band_width,6)),Color("#d49741") if ready else Color("#926235"))
	draw_rect(Rect2(track+Vector2(passed-1,-2),Vector2(3,10)),CombatMarks.INK)
	draw_rect(Rect2(track+Vector2(passed,-1),Vector2(1,8)),Color.WHITE)


# In the arena a contact may sit directly inside the 40 × 48 hunter frame.
# Keep the original vertical drift, but put its numbers beside the silhouette.
func _clear_hunter(label: Rect2, camera: Transform2D) -> Vector2:
	var frame := camera * Rect2(viewer.global_position - Vector2(20,48),Vector2(40,50))
	if not label.intersects(frame.grow(2)): return label.position
	var left := frame.position.x - label.size.x - 3
	var right := frame.end.x + 3
	var prefer_left := label.get_center().x < frame.get_center().x
	if right + label.size.x > get_viewport_rect().end.x - 2: prefer_left = true
	return Vector2(left if prefer_left and left >= 2 else right, label.position.y)


func _draw_hit(hit: Impact, camera: Transform2D, occupied: Array[Rect2]) -> void:
	if hit.on_player and hit.mark == &"swap" and viewer.swap_followup_ready(): return
	var value := str(hit.amount) if hit.amount > 0 else ""
	if value != "" and hit.healing:
		value = "+" + value
	elif value != "" and hit.on_player:
		value = "-" + value
	var with_mark := hit.mark != &""
	var width := (CombatMarks.BADGE_STEP if with_mark else 0) + ceili(DIGITS.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x)
	var p := camera * hit.at
	if not get_viewport_rect().has_point(p):
		return
	var above := 15.0 + 8.0 * hit.age / HIT_TIME
	if hit.on_player and hit.amount == 0:
		above += 16
	var left := hit.on_player and not hit.healing
	if p.x + width + 8 > get_viewport_rect().end.x:
		left = true
	if p.x < width + 8:
		left = false
	p += Vector2(-width - 6 if left else 7, -above)
	var label := Rect2(p,Vector2(width,12))
	var edge := get_viewport_rect().end - label.size - Vector2(2,2)
	# Keep one number per actor, with a small number of separate lanes on a crowded hit.
	for offset: int in [0,-13,-26,13,26]:
		label.position = (p+Vector2(0,offset)).clamp(Vector2(2,2),edge)
		label.position = _clear_hunter(label,camera).round()
		if not occupied.any(func(r: Rect2): return r.intersects(label)):
			occupied.append(label)
			break
		if offset==26 and not hit.on_player: return
	p = label.position
	var opacity := clampf((HIT_TIME - hit.age) / 0.14, 0, 1)
	if with_mark:
		_symbol(hit.mark, p, Color(1, 1, 1, opacity))
		p.x += CombatMarks.BADGE_STEP
	if value != "":
		p.y += 9
		draw_string_outline(DIGITS, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color(CombatMarks.INK, opacity))
		draw_string(DIGITS, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(hit.color, opacity))


func _draw_conditions(camera: Transform2D) -> void:
	var active_clocks := {}
	var world := viewer.get_parent()
	for enemy: CaveEnemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy.hp <= 0 or enemy.dormant_mimic or not enemy.is_visible_in_tree() or not world.is_ancestor_of(enemy):
			continue
		if not enemy._active_boss_nodes.is_empty():
			_draw_objectives(enemy, camera)
		var head := enemy.to_global(Vector2(0, enemy.combat_bar_height()))
		if is_instance_valid(enemy.arena_form):
			head = enemy.melee_target(viewer.global_position) - Vector2(0,24)
		var p := camera * head
		if not get_viewport_rect().has_point(p):
			continue
		var states := enemy.combat_conditions()
		var target := enemy.melee_target(viewer.global_position,-enemy._rest_y)
		if states.is_empty() or not _in_sight(target):
			continue
		var id := enemy.get_instance_id()
		var clocks: Dictionary = _enemy_clocks.get(id, {})
		var next_clocks := {}
		var row_width := mini(2, states.size()) * CombatMarks.BADGE_STEP - 2
		var margin := 15.0 if states.has(&"opening") else 2.0
		var x := clampf(roundf(p.x - row_width * 0.5),margin,get_viewport_rect().end.x-row_width-margin)
		var y := maxf(1.0,roundf(p.y) - (23 if states.has(&"opening") else 18))
		var slot := 0
		for mark: StringName in states:
			var fraction := CombatMarks.remaining_fraction(clocks, mark, states[mark])
			next_clocks[mark] = clocks[mark]
			if slot >= 2:
				continue
			_symbol(mark, Vector2(x, y))
			if mark == &"opening":
				var left := Vector2(roundf(p.x)-14,y+14)
				left.x = clampf(left.x,1,get_viewport_rect().end.x-29)
				_draw_window(left,28,enemy.opening_fraction())
			elif mark == &"bleed":
				var start := x + 5 - (enemy.bleed_stacks * 3 - 1) * 0.5
				for stack in enemy.bleed_stacks:
					draw_rect(Rect2(roundf(start) + stack * 3, y + 11, 2, 1), CombatMarks.ROSE)
			else:
				draw_rect(Rect2(x, y + 11, 10, 2), CombatMarks.INK)
				draw_rect(Rect2(x + 1, y + 11, maxi(1, roundi(8 * fraction)), 1), CombatMarks.PAPER)
			teach(mark, mark == &"opening")
			slot += 1
			x += CombatMarks.BADGE_STEP
		active_clocks[id] = next_clocks
	_enemy_clocks = active_clocks


func _draw_window(at: Vector2, width: int, fraction: float) -> void:
	var fill := maxi(1,ceili((width-2)*fraction))
	draw_rect(Rect2(at,Vector2(width,4)),CombatMarks.INK)
	draw_rect(Rect2(at+Vector2.ONE,Vector2(fill,2)),CombatMarks.GOLD)
	draw_rect(Rect2(at+Vector2(fill,0),Vector2(1,4)),Color("#fff4cf"))


func _draw_objectives(enemy: CaveEnemy, camera: Transform2D) -> void:
	for node in enemy._active_boss_nodes:
		var prop := node as ShootableProp
		if not is_instance_valid(prop) or prop.is_queued_for_deletion() or prop.hit_once:
			continue
		var center := prop.global_position + Vector2(0, -16)
		var p := (camera * center).round()
		if not get_viewport_rect().has_point(p) or not _in_sight(center):
			continue
		var mark := &"core" if prop.kind == "fungal_core" else &"totem"
		_symbol(mark, p + Vector2(-5, -23))
		var x := roundf(p.x - (prop.max_hp * 4 - 1) * 0.5)
		for i in prop.max_hp:
			var pip := Rect2(x + i * 4, p.y - 10, 3, 2)
			draw_rect(pip.grow(1), CombatMarks.INK)
			draw_rect(pip, CombatMarks.PAPER if i < prop.hp else Color("#6b596b"))
		teach(mark, true)


func _symbol(mark: StringName, at: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(CombatMarks.BADGES, Rect2(at, CombatMarks.BADGE_SIZE), CombatMarks.badge_region(mark), tint)
