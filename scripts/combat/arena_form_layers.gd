extends Node2D
## Both canvases share the form's local coordinates and physics clock.
## Opaque effects stay below the rear hand. Only warnings and the two
## small weak-point ticks may cross the hunter. Projectiles keep their own depth.
const HUNTER_Z := 10
const ART_Z := HUNTER_Z - 2
const WARNING_Z := 17

const WARNING_INK := preload("res://scripts/effects/arena_warning.gdshader")
var indicators := Node2D.new()
var _warning_ink := ShaderMaterial.new()
var _hunter: Node2D


func _mount_layers(draw_indicators: Callable) -> void:
	z_as_relative = false
	z_index = ART_Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_warning_ink.shader = WARNING_INK
	indicators.z_as_relative = false
	indicators.z_index = WARNING_Z
	indicators.draw.connect(draw_indicators)
	add_child(indicators)


func _refresh_layers(exposed: bool) -> void:
	if not is_instance_valid(_hunter):
		_hunter = get_tree().get_first_node_in_group(&"player") as Node2D
	if not exposed and is_instance_valid(_hunter):
		_warning_ink.set_shader_parameter("hunter_center", to_local(_hunter.global_position - Vector2(0,20)))
		indicators.material = _warning_ink
	else:
		indicators.material = null
	queue_redraw()
	indicators.queue_redraw()


# Sample the actual weak point once on exposure. Kiting or swapping later cannot
# extend an open core. A close hit and a ranged shot keep the authored timing.
func _approach_time(at: Vector2, radius: float) -> float:
	var actor := get_tree().get_first_node_in_group(&"player") as PlayerSide
	if actor == null: return 0.0
	var kit := GameState.active_weapon_data()
	if kit.get("wtype","")!="melee": return 0.0
	var gap := (actor.global_position-Vector2(0,18)).distance_to(at)-radius
	return clampf((gap-60.0)/300.0,0.0,0.44)


func _core_ticks(center: Vector2, radius: float, height: float, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var at := center + Vector2(side * radius, 0)
		# Paired bright facets sit outside the core, leaving the target and hunter clear.
		var dx := Vector2(side*4.0,0)
		indicators.draw_rect(Rect2(at+dx-Vector2(2,height),Vector2(4,2*height)),Color("#210f27",color.a*0.72))
		indicators.draw_rect(Rect2(at+dx-Vector2(1,height-1),Vector2(2,2*height-2)),color)
		indicators.draw_rect(Rect2(at+dx*0.5-Vector2(2,1),Vector2(4,2)),Color("#fff6ce",color.a))
