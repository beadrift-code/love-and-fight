extends Node2D
## Local coordinates are relative to the floor, facing right. The planted boot travels
## backwards at exactly ground speed. Its partner passes underneath.
const JOINTS := preload("res://assets/sprites/characters/worn_stride.png")
const INK := Color("19172b")
# 48 px per full stride. Keys 0–5 move four pixels per tick in floor space,
# then the trailing heel lifts before the knee comes forward.
const KNEE := [Vector2(7,-10),Vector2(6,-10),Vector2(4,-10),Vector2(2,-10),
	Vector2(-1,-10),Vector2(-3,-10),Vector2(-4,-10),Vector2(-2,-11),
	Vector2(2,-12),Vector2(6,-13),Vector2(8,-12),Vector2(8,-11)]
const ANKLE := [Vector2(10,-4),Vector2(6,-4),Vector2(2,-4),Vector2(-2,-4),
	Vector2(-6,-4),Vector2(-10,-4),Vector2(-12,-6),Vector2(-11,-9),
	Vector2(-7,-11),Vector2(0,-10),Vector2(6,-8),Vector2(10,-6)]
const TOE := [Vector2(15,-2),Vector2(11,-2),Vector2(7,-2),Vector2(3,-2),
	Vector2(-1,-2),Vector2(-5,-2),Vector2(-9,-2),Vector2(-9,-5),
	Vector2(-4,-7),Vector2(4,-7),Vector2(11,-6),Vector2(15,-5)]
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
var planted := false
var lead := 0.0
var rise := 0.0


func plant(gear: int, waist: Vector2, step_out: float, heel: float) -> void:
	planted = true
	swing_arm = false
	row = gear
	hip = waist
	lead = step_out
	rise = heel
	queue_redraw()


func drive(cycle: float, weight: float, gear: int, waist: Vector2, pivot: Vector2, arm: bool) -> void:
	planted = false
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
	var track := a.lerp(b,weight) if i<5 else a.cubic_interpolate(b,keys[i-1],keys[(i+2)%keys.size()],weight)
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
	if planted:
		# Only the leading foot advances. Pivot the trailing heel around its toe.
		if near:
			ankle = Vector2(7 + lead, -4)
			toe = ankle + Vector2(5,2)
			knee = Vector2(ankle.x + hip.x*.46, hip.y*.48 - 2)
		else:
			toe = Vector2(-5,-2)
			ankle = Vector2(-10 + rise,-4 - 2*rise)
			knee = start.lerp(ankle,.56) + Vector2(2 - rise,1.5 - rise)
	# Unequipping in mid-stride must not leave the previous boot colour behind.
	var colors: Array = GREAVES[row] if row >= 0 and row < GREAVES.size() else LEATHER
	var custom := row>=0 and not dyes.is_empty()
	if custom: colors = dyes
	var face: Color = colors[1 if near else 0]
	if not near: face = face.darkened(0.18)
	var trim: Color = colors[2 if near else 1]
	var plate := boot_row >= 0 and plated
	start=start.round()
	knee=knee.round()
	ankle=ankle.round()
	toe=toe.round()
	if boot_row in [0,6]:
		_riding_boot(start,knee,ankle,toe,near)
		return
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


# The two early outfits use narrow trouser legs and a flared boot top.
# All other greaves keep their fitted knee, ankle and toe textures.
func _riding_boot(hip_joint: Vector2, knee: Vector2, ankle: Vector2, toe: Vector2, near: bool) -> void:
	var shade := Color.WHITE if near else Color("9993ab")
	var hide_color := Color("774437") if boot_row == 6 else Color("57313a")
	var glint := Color("d59b5e") if boot_row == 6 else Color("995955")
	var mid := knee.lerp(ankle,.55).round()
	var seam := PackedVector2Array([hip_joint,knee,ankle,toe])
	draw_polyline(seam,INK,6.0)
	draw_line(hip_joint,knee,Color("392e45")*shade,4.)
	draw_line(hip_joint+Vector2.RIGHT,knee+Vector2.RIGHT,Color("554659")*shade,1.)
	draw_line(knee,ankle,hide_color.darkened(.18)*shade,4.)
	draw_line(knee+Vector2.RIGHT,ankle+Vector2.RIGHT,hide_color*shade,1.)
	draw_line(ankle,toe,hide_color.darkened(.16)*shade,3.)
	draw_line(ankle+Vector2.UP,toe+Vector2.UP,hide_color*shade,1.)
	draw_rect(Rect2(ankle-Vector2(2,2),Vector2(4,2)),Color("4d2830")*shade)
	draw_rect(Rect2(ankle-Vector2(1,2),Vector2(2,1)),hide_color*shade)
	draw_rect(Rect2(knee-Vector2(3,1),Vector2(6,3)),INK)
	draw_rect(Rect2(knee-Vector2(2,1),Vector2(4,2)),hide_color*shade)
	draw_rect(Rect2(knee-Vector2(1,1),Vector2(3,1)),glint*shade)
	if boot_row == 6:
		draw_rect(Rect2(mid-Vector2(2,0),Vector2(4,1)),INK)
		draw_rect(Rect2(mid,Vector2.ONE),glint*shade)
	draw_rect(Rect2(toe-Vector2(1,1),Vector2(2,1)),glint*shade)
	if toe.y == -2:
		draw_rect(Rect2(ankle.x-2,-2,toe.x-ankle.x+4,2),INK)
		draw_rect(Rect2(ankle.x-1,-2,toe.x-ankle.x+2,1),hide_color*shade)


func _patch(index: int, joint: Vector2) -> void:
	draw_texture_rect_region(JOINTS,Rect2(joint.round()-Vector2(8,8),Vector2(16,16)),
		Rect2(index*16,boot_row*16,16,16))


func snapshot(parent: Node2D) -> void:
	var copy = get_script().new()
	for prop in ["phase","blend","row","boot_row","dyes","plated","hip","planted","lead","rise"]:
		copy.set(prop,get(prop))
	parent.add_child(copy)
	copy.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	copy.global_transform=global_transform
