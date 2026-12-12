extends RefCounted
## Original pixel creature. Bake one small shared atlas on first spawn so the
## attack glint and defeated fragments use exactly the same pixels as the actor.
const SIZE := Vector2i(34,30)
# Width, height and sideways displacement of the crown for each combat pose.
const SHAPES := [
	Vector3i(14,21,0),Vector3i(15,19,-1),Vector3i(13,23,1),Vector3i(14,20,1),
	Vector3i(15,18,-3),Vector3i(12,24,3),Vector3i(14,18,-3),Vector3i(13,21,1),
	Vector3i(16,16,-2),Vector3i(16,15,-3),Vector3i(13,22,2),Vector3i(16,17,1)]
const DARK := Color("12162f")
const DEEP := Color("243870")
const MID := Color("17698c")
const JADE := Color("19aaac")
const LIGHT := Color("62edd2")
const PEARL := Color("e2ffea")
const AMBER := Color("ffbd54")
static var _atlas: Texture2D


static func sheet() -> Texture2D:
	if _atlas != null: return _atlas
	var pixels := Image.create(SIZE.x*SHAPES.size(),SIZE.y,false,Image.FORMAT_RGBA8)
	for frame in SHAPES.size():
		_paint(pixels,frame,SHAPES[frame])
	_atlas = ImageTexture.create_from_image(pixels)
	return _atlas


static func _paint(pixels: Image, frame: int, shape: Vector3i) -> void:
	var center := frame*SIZE.x+17
	for y in range(shape.y+1):
		var h := float(y)/shape.y
		var arc := sqrt(maxf(0,1-pow((h-.69)/.69,2)))
		var width := roundi(shape.x*minf(arc,1.0-3.1*maxf(0,h-.82)))
		var lean := roundi((1-h)*shape.z)
		for x in range(-width,width+1):
			var edge := width-absi(x)
			var tone := MID
			if h < .67: tone = JADE
			if h < .23 or (x < -6 and h < .5): tone = LIGHT
			if h > .72+.08*sin(.36*x) or (x > 7 and h > .36): tone = DEEP
			if edge <= 2: tone = MID if x > 0 else LIGHT
			if y == shape.y-2 or (edge == 1 and h > .5): tone = JADE
			if edge == 0 or y == shape.y: tone = DARK
			pixels.set_pixel(center+x+lean,28-shape.y+y,tone)
	var crown := Vector2i(center+shape.z,28-shape.y)
	# Backlit sprout with amber pollen and a reflected highlight.
	for i in 5:
		var p := crown+Vector2i(-i,-i)
		pixels.fill_rect(Rect2i(p-Vector2i(1,0),Vector2i(3,2)),DARK)
		pixels.set_pixelv(p,LIGHT)
	pixels.fill_rect(Rect2i(crown+Vector2i(-6,-4),Vector2i(4,2)),AMBER)
	pixels.set_pixelv(crown+Vector2i(-5,-4),PEARL)
	pixels.fill_rect(Rect2i(crown+Vector2i(-5,3),Vector2i(4,2)),PEARL)
	pixels.fill_rect(Rect2i(crown+Vector2i(-8,5),Vector2i(2,2)),PEARL)
	var face := Vector2i(center+2+roundi(shape.z*.5),28-roundi(shape.y*.49))
	for side in [-1,1]:
		var eye := face+Vector2i(side*4,0)
		if frame == 6 or frame == 11:
			pixels.fill_rect(Rect2i(eye,Vector2i(4,1)),DARK)
		else:
			pixels.fill_rect(Rect2i(eye-Vector2i(1,2),Vector2i(3,5)),DARK)
			pixels.set_pixelv(eye-Vector2i(0,1),AMBER if frame in [4,8,9] else PEARL)
		pixels.fill_rect(Rect2i(eye+Vector2i(2*side-1,3),Vector2i(3,1)),LIGHT)
	if frame == 5: pixels.fill_rect(Rect2i(face+Vector2i(-1,2),Vector2i(3,3)),DARK)
	else: pixels.set_pixelv(face+Vector2i(0,2),DARK)
