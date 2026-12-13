extends Node2D
## Local coordinates are relative to the floor, facing right. The planted boot travels
## 18 pixels backwards over 18 pixels of ground travel. Its partner passes underneath.
const JOINTS := preload("res://assets/sprites/characters/worn_stride.png")
const INK := Color("19172b")
const KNEE := [Vector2(7,-10),Vector2(5,-10),Vector2(2,-10),Vector2(-1,-10),
	Vector2(-3,-10),Vector2(1,-11),Vector2(6,-12),Vector2(8,-11)]
const ANKLE := [Vector2(9,-4),Vector2(3,-4),Vector2(-3,-4),Vector2(-9,-4),
	Vector2(-10,-6),Vector2(-6,-8),Vector2(0,-7),Vector2(6,-5)]
const TOE := [Vector2(14,-2),Vector2(8,-2),Vector2(2,-2),Vector2(-4,-2),
	Vector2(-5,-3),Vector2(-1,-5),Vector2(5,-5),Vector2(11,-4)]
# Shadow, face and edge in worn_legs atlas order.
const LEATHER := [Color("614751"),Color("865e51"),Color("ce9467")]
const STEEL := [Color("374351"),Color("6d8090"),Color("b8c9c9")]
const ASTRAL := [Color("34465a"),Color("668597"),Color("b6d8ce")]
const VOID := [Color("382e50"),Color("6f567d"),Color("b9a1c7")]
const GREAVES := [LEATHER, STEEL, ASTRAL,
	[Color("373749"),Color("646276"),Color("aaa4b2")],
	[Color("61363f"),Color("af6044"),Color("eeb474")],
	[Color("492b43"),Color("964458"),Color("ea9291")],
	[Color("4e3936"),Color("976545"),Color("d3a46b")],
	[Color("374746"),Color("657765"),Color("afbb91")], VOID,
	[Color("253d45"),Color("3f706c"),Color("8cb5a0")], ASTRAL, VOID]

var phase := 0.0
var blend := 0.0
var row := -1
var boot_row := -1
var sleeve: Sprite2D
var dyes: Array = []
var plated := false
var shoulder := Vector2.ZERO
var hip := Vector2.ZERO
var swing_arm := false


func drive(cycle: float, weight: float, gear: int, waist: Vector2, pivot: Vector2, arm: bool) -> void:
	phase = cycle
	blend = weight
	row = gear
	hip = waist
	shoulder = pivot
	swing_arm = arm
	queue_redraw()


func _joint(keys: Array, step: float, rest: Vector2) -> Vector2:
	var tick := step * keys.size()
	var i := int(tick)%keys.size()
	var a: Vector2 = keys[i]
	var b: Vector2 = keys[(i+1)%keys.size()]
	# Keep the supporting foot locked to distance. Ease the returning leg
	# between its authored poses, retaining subpixel motion until rasterization.
	var weight := fposmod(tick,1.0)
	var track := a.lerp(b,weight) if i<3 else a.cubic_interpolate(b,keys[i-1],keys[(i+2)%keys.size()],weight)
	return rest.lerp(track,blend)


func _draw() -> void:
	if swing_arm:
		var swing := -cos(phase * TAU) * blend * 0.72
		var joint := shoulder + Vector2(-4 + 5*swing, 6)
		var hand := shoulder + Vector2(-1 + 9*swing, 11 - 4*absf(swing))
		var limb := PackedVector2Array([shoulder - Vector2(3,0), joint, hand])
		draw_polyline(limb, INK, 7.0)
		draw_polyline(limb, Color("384867"), 5.0)
		if sleeve:
			var pivot := shoulder - Vector2(3,0)
			draw_set_transform(pivot.round(),pivot.angle_to_point(hand))
			draw_texture_rect_region(sleeve.texture,Rect2(-2,-6,20,14),Rect2(sleeve.frame*20,0,20,14),Color("bbb4bd"))
			draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(hand-Vector2(2,2), Vector2(5,5)), Color("49303c"))
		draw_line(joint.lerp(hand,0.65).round(), hand, Color("c07c4d"), 2.0)
	_leg(false, fposmod(phase + 0.5, 1.0))
	_leg(true, phase)


func _leg(near: bool, step: float) -> void:
	var start := hip + Vector2(2 if near else -2,0)
	var knee := _joint(KNEE,step,Vector2(2 if near else -4,-10))
	var ankle := _joint(ANKLE,step,Vector2(2 if near else -6,-4))
	var toe := _joint(TOE,step,Vector2(8 if near else -2,-2))
	# Unequipping in mid-stride must not leave the previous boot colour behind.
	var colors: Array = GREAVES[row] if row >= 0 and row < GREAVES.size() else LEATHER
	var custom := row>=0 and not dyes.is_empty()
	if custom: colors = dyes
	var face: Color = colors[1 if near else 0]
	if not near: face = face.darkened(0.18)
	var trim: Color = colors[2 if near else 1]
	var plate := boot_row >= 0 and plated
	var seam := PackedVector2Array([start,knee,ankle])
	draw_polyline(seam, INK, 8.0 if plate else 7.0)
	draw_line(start,knee,face if boot_row >= 0 else (Color("51546d") if near else Color("37354d")),5)
	draw_line(knee,ankle,face,5)
	draw_line(start,knee,trim if boot_row >= 0 else Color("787c90"),1)
	if boot_row >= 0:
		var first := 3 if near else 0
		draw_line(ankle, toe, INK, 6.0)
		draw_line(ankle, toe, face, 4.0)
		_patch(first+1, ankle)
		_patch(first+2, toe)
		_patch(first, knee)
		return
	# Boots have a flat sole on contact and a distinct cuff, even at half speed.
	var heel := ankle+Vector2(-3,2)
	var sole := toe+Vector2(1,1)
	if ankle.y == -4 and toe.y == -2:
		heel.y = -1
		sole.y = -1
	draw_line(heel,sole,INK,2)
	draw_line(ankle-Vector2(1,0),toe,INK,6)
	draw_line(ankle-Vector2(1,0),toe,face,4)
	draw_rect(Rect2(ankle-Vector2(3,2),Vector2(6,3)),face)
	draw_rect(Rect2(ankle-Vector2(2,2),Vector2(4,1)),trim)
	draw_line(heel,sole,INK,1)
	draw_rect(Rect2(knee-Vector2(2,1),Vector2(4,2)),trim)
	draw_rect(Rect2(toe-Vector2(2,1),Vector2(2,1)),trim)


func _patch(index: int, joint: Vector2) -> void:
	draw_texture_rect_region(JOINTS,Rect2(joint.round()-Vector2(8,8),Vector2(16,16)),
		Rect2(index*16,boot_row*16,16,16))
