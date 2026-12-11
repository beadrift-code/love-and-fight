extends Node2D
## Brief local result mark. It doesn't participate in control layout or hit testing.

var tint := InventorySkin.SAFE
var succeeded := true


func show_on(target: Control, ok: bool) -> void:
	succeeded = ok
	tint = InventorySkin.SAFE if ok else InventorySkin.DANGER
	target.add_child(self, false, Node.INTERNAL_MODE_BACK)
	var tween := create_tween()
	tween.tween_interval(0.16)
	tween.tween_property(self, "modulate:a", 0.0, 0.22)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var extent := (get_parent() as Control).size.floor()
	if extent.x < 9 or extent.y < 8: return
	var mark := Vector2(extent.x - 10, 1)
	draw_rect(Rect2(mark, Vector2(9, 8)), InventorySkin.INK)
	var pixels := [Vector2(1,4), Vector2(2,5), Vector2(3,6), Vector2(4,5), Vector2(5,4), Vector2(6,3), Vector2(7,2)] if succeeded else [Vector2(2,2), Vector2(3,3), Vector2(4,4), Vector2(5,5), Vector2(6,6), Vector2(6,2), Vector2(5,3), Vector2(3,5), Vector2(2,6)]
	for pixel: Vector2 in pixels:
		draw_rect(Rect2(mark + pixel, Vector2.ONE), tint)
	draw_rect(Rect2(1, extent.y - 2, extent.x - 2, 1), tint)
