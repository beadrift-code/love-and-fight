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
var _arc_direction := Vector2.ZERO
var _arc_left := 0.0
var _hints: Array[StringName] = []
var _hint: StringName
var _hint_left := 0.0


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


static func objective(actor: Node2D, mark: StringName) -> void:
	var display := for_actor(actor)
	if display != null:
		var at := actor.global_position + Vector2(0, -16)
		if display.get_viewport_rect().has_point(display.viewer.get_canvas_transform() * at) and display._in_sight(at):
			display.teach(mark, true)


func teach(mark: StringName, urgent := false) -> void:
	if mark == &"" or GameState.known_combat_marks.has(mark) or mark == _hint or _hints.has(mark):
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
		if _hint_left > 0.0:
			_hint_left = maxf(0.0, _hint_left - delta)
			if _hint_left <= HINT_TIME - HINT_READ_TIME and not GameState.known_combat_marks.has(_hint):
				GameState.known_combat_marks[_hint] = true
		if _hint_left == 0.0:
			_hint = &""
			if not _hints.is_empty():
				_hint = _hints.pop_front()
				_hint_left = HINT_TIME
	queue_redraw()


func _in_sight(at: Vector2) -> bool:
	return EnemyAttackPattern.clear_segment(viewer.tile_world, viewer.global_position + Vector2(0, -16), at)


func _draw() -> void:
	if not is_instance_valid(viewer):
		return
	var camera := viewer.get_canvas_transform()
	_draw_conditions(camera)
	for hit: Impact in _impacts.values():
		_draw_hit(hit, camera)
	if _trait_time>0 and not viewer.controls_locked:
		var title: String = GearCraft.AFFIX[_trait_id][0]
		var width := ceili(TEXT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+27
		var at := Vector2(8,61)
		draw_rect(Rect2(at,Vector2(width,19)),Color("#211e2bef"))
		draw_rect(Rect2(at,Vector2(2,19)),_trait_color)
		draw_texture_rect_region(CombatMarks.ATLAS,Rect2(at+Vector2(4,1),Vector2(16,16)),CombatMarks.region(GearCraft.TRAIT_MARK[_trait_id]))
		draw_string(TEXT,at+Vector2(22,14),Loc.t(title),HORIZONTAL_ALIGNMENT_LEFT,-1,12,_trait_color)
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
		var words: String = CombatMarks.GUIDE[_hint]
		var width := ceili(TEXT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x)
		draw_rect(Rect2(8, 41, width + 19, 15), Color("#201c29ee"))
		_symbol(_hint, Vector2(10, 43))
		draw_string(TEXT, Vector2(23, 52), Loc.t(words), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CombatMarks.PAPER)


func _draw_hit(hit: Impact, camera: Transform2D) -> void:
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
	p = p.round()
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
		var p := camera * head
		if not get_viewport_rect().has_point(p):
			continue
		var states := enemy.combat_conditions()
		if states.is_empty() or not _in_sight(enemy.global_position + Vector2(0, enemy._rest_y)):
			continue
		var id := enemy.get_instance_id()
		var clocks: Dictionary = _enemy_clocks.get(id, {})
		var next_clocks := {}
		var x := roundf(p.x - (mini(2, states.size()) * CombatMarks.BADGE_STEP - 2) * 0.5)
		var y := roundf(p.y) - 16
		var slot := 0
		for mark: StringName in states:
			var fraction := CombatMarks.remaining_fraction(clocks, mark, states[mark])
			next_clocks[mark] = clocks[mark]
			if slot >= 2:
				continue
			_symbol(mark, Vector2(x, y))
			if mark == &"bleed":
				var start := x + 5 - (enemy.bleed_stacks * 3 - 1) * 0.5
				for stack in enemy.bleed_stacks:
					draw_rect(Rect2(roundf(start) + stack * 3, y + 11, 2, 1), CombatMarks.ROSE)
			else:
				draw_rect(Rect2(x, y + 11, 10, 2), CombatMarks.INK)
				draw_rect(Rect2(x + 1, y + 11, maxi(1, roundi(8 * fraction)), 1), CombatMarks.GOLD if mark == &"opening" else CombatMarks.PAPER)
			teach(mark, mark == &"opening")
			slot += 1
			x += CombatMarks.BADGE_STEP
		active_clocks[id] = next_clocks
	_enemy_clocks = active_clocks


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
