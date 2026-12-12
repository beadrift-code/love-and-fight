extends RefCounted
## Bright onset, then a quieter outline until contact. The attack still owns its clock and geometry.

const FLASH_TIME := 0.18
const LEAD_TIME := 0.38
const RED := Color("#ff646c")


static func intensity(seconds_left: float, lead := LEAD_TIME) -> float:
	if seconds_left <= 0.0: return 0.0
	var age := lead - seconds_left
	var initial := 1.0 - smoothstep(0.075, FLASH_TIME, age)
	var held := 0.31 + 0.26 * (1.0 - smoothstep(0.0, 0.13, seconds_left))
	return smoothstep(0.0, 0.035, age) * maxf(initial,held)


static func area(canvas: CanvasItem, bounds: Rect2, strength: float) -> void:
	if strength <= 0.0 or not bounds.has_area(): return
	var mid := bounds.get_center().y
	band(canvas, Vector2(bounds.position.x, mid), Vector2(bounds.end.x, mid), bounds.size.y, strength)


static func oval(canvas: CanvasItem, center: Vector2, radius: Vector2, strength: float) -> void:
	if strength <= 0.0 or minf(radius.x, radius.y) <= 0.0: return
	var rim := PackedVector2Array()
	var inside := PackedVector2Array()
	for i in 16:
		var offset := Vector2.from_angle(i * TAU / 16.0) * radius
		rim.append(center + offset)
		inside.append(center + offset * 0.62)
	_fill(canvas, rim, inside, strength)


static func band(canvas: CanvasItem, start: Vector2, finish: Vector2, width: float, strength: float) -> void:
	if strength <= 0.0 or width <= 0.0 or start.is_equal_approx(finish): return
	var direction := start.direction_to(finish)
	var left := direction.orthogonal()
	var half_width := left * width * 0.5
	var inset := left * (width * 0.5 - minf(width * 0.19, 18.0))
	var cap := direction * minf(start.distance_to(finish) * 0.19, 18.0)
	var rim := PackedVector2Array([start - half_width, finish - half_width, finish + half_width, start + half_width])
	var inside := PackedVector2Array([start + cap - inset, finish - cap - inset, finish - cap + inset, start + cap + inset])
	_fill(canvas, rim, inside, strength)


static func trail(canvas: CanvasItem, samples: PackedVector2Array, radius: float, strength: float) -> void:
	if strength <= 0.0 or radius <= 0.0 or samples.is_empty(): return
	var path := PackedVector2Array([samples[0]])
	for i in range(1, samples.size()):
		if path[-1].distance_squared_to(samples[i]) > 0.25:
			path.append(samples[i])
	if path.size() == 1:
		oval(canvas, path[0], Vector2.ONE * radius, strength)
		return
	var rim := PackedVector2Array()
	var inside := PackedVector2Array()
	for i in range(1, path.size() - 1):
		var tangent := path[i - 1].direction_to(path[i + 1])
		_add_edge(rim, inside, path[i], tangent.rotated(-PI * 0.5) * radius)
	var finish := path.size() - 1
	var outgoing := path[finish - 1].direction_to(path[finish])
	for i in 7:
		_add_edge(rim, inside, path[finish], outgoing.rotated(-PI * 0.5 + PI * i / 6.0) * radius)
	for i in range(path.size() - 2, 0, -1):
		var tangent := path[i - 1].direction_to(path[i + 1])
		_add_edge(rim, inside, path[i], tangent.rotated(PI * 0.5) * radius)
	var incoming := path[0].direction_to(path[1])
	for i in 7:
		_add_edge(rim, inside, path[0], incoming.rotated(PI * 0.5 + PI * i / 6.0) * radius)
	if not Geometry2D.triangulate_polygon(inside).is_empty() and not Geometry2D.triangulate_polygon(rim).is_empty():
		_fill(canvas, rim, inside, strength)
		return
	# A tight turn can cross its own outline. Draw the same swept footprint as short segments.
	for i in path.size():
		oval(canvas, path[i], Vector2.ONE * radius, strength * 0.64)
		if i > 0: band(canvas, path[i - 1], path[i], radius * 2.0, strength * 0.64)


static func _add_edge(rim: PackedVector2Array, inside: PackedVector2Array, center: Vector2, edge: Vector2) -> void:
	rim.append(center + edge)
	inside.append(center + edge * 0.62)


static func _fill(canvas: CanvasItem, rim: PackedVector2Array, inside: PackedVector2Array, strength: float) -> void:
	var bright := Color(RED, minf(strength * 0.68, 0.75))
	var clear := Color(RED, 0.0)
	canvas.draw_colored_polygon(inside, bright)
	# Together with the red wash, a warm contour stays legible against purple stone.
	# Use the same inset and pulse so the highlight cannot outlive the real warning.
	var edge := inside.duplicate()
	edge.append(inside[0])
	canvas.draw_polyline(edge,Color("ffdfa6",minf(strength*0.91,0.93)),1.25)
	for i in rim.size():
		var j := (i + 1) % rim.size()
		_wash_triangle(canvas, rim[i], rim[j], inside[j], clear, clear, bright)
		_wash_triangle(canvas, rim[i], inside[j], inside[i], clear, bright, bright)


static func _wash_triangle(canvas: CanvasItem, a: Vector2, b: Vector2, c: Vector2,
		ca: Color, cb: Color, cc: Color) -> void:
	if absf((b - a).cross(c - a)) <= 0.01: return
	canvas.draw_polygon(PackedVector2Array([a, b, c]), PackedColorArray([ca, cb, cc]))
