extends RefCounted
## Each boss has an independent four-cell sheet. Mark, impact, major strike and finisher.

const WARNING_INK := Color("#f2a1a7")

const ATLAS := {
	"mini_spider_queen": preload("res://assets/vfx/boss_spells/silk.png"),
	"mini_fungal_colossus": preload("res://assets/vfx/boss_spells/spore.png"),
	"mini_crimson_duke": preload("res://assets/vfx/boss_spells/blood.png"),
	"boss_warden": preload("res://assets/vfx/boss_spells/storm.png"),
}


# Visible content measured within each atlas cell, in mark, impact, strike and finisher order.
const CONTENT := {
	"mini_spider_queen": [Rect2(138, 107, 489, 520), Rect2(0, 127, 512, 334), Rect2(170, 0, 457, 577), Rect2(0, 24, 556, 447)],
	"mini_fungal_colossus": [Rect2(159, 138, 346, 369), Rect2(28, 173, 497, 306), Rect2(58, 111, 516, 357), Rect2(28, 56, 537, 460)],
	"mini_crimson_duke": [Rect2(129, 54, 380, 494), Rect2(60, 104, 481, 413), Rect2(58, 18, 503, 540), Rect2(38, 28, 535, 530)],
	"boss_warden": [Rect2(137, 129, 372, 352), Rect2(86, 99, 388, 408), Rect2(138, 7, 489, 512), Rect2(0, 135, 571, 345)],
}


static func paint(canvas: CanvasItem, kind: String, cell: int, area: Rect2, opacity := 1.0,
		mirror := false, angle := 0.0, tint := Color.WHITE) -> void:
	var tex: Texture2D = ATLAS[kind]
	var cell_size := tex.get_size() * 0.5
	var source: Rect2 = CONTENT[kind][cell]
	source.position += Vector2(cell % 2, cell >> 1) * cell_size
	if mirror or not is_zero_approx(angle):
		canvas.draw_set_transform(area.get_center(), angle, Vector2(-1, 1) if mirror else Vector2.ONE)
		canvas.draw_texture_rect_region(tex, Rect2(-area.size * 0.5, area.size), source, Color(tint, opacity))
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		canvas.draw_texture_rect_region(tex, area, source, Color(tint, opacity))
