extends Node2D

const Patrons := preload("res://scripts/data/counter_patrons.gd")
const FACES := [preload("res://assets/sprites/auction/patron_faces_a.png"),preload("res://assets/sprites/auction/patron_faces_b.png"),preload("res://assets/sprites/auction/patron_faces_c.png")]
const COATS := [preload("res://assets/sprites/auction/patron_coats.png"), preload("res://assets/sprites/auction/patron_worn_coats.png")]

const CELL := 256.0
const HEAD_WIDTH := 76.0
# Row at which each cutout's neck joins the next layer, measured in its atlas cell.
const FACE_NECK_ROWS := [238, 240, 238, 235, 242, 242, 242, 242, 241, 241, 241, 243,
	246, 246, 245, 245, 242, 242, 243, 242, 244, 244, 244, 244]
const COAT_COLLARS := [
	Vector2(128, 36), Vector2(129, 31), Vector2(132, 37), Vector2(130, 36),
	Vector2(128, 39), Vector2(128, 35), Vector2(130, 36), Vector2(126, 40),
	Vector2(126, 42), Vector2(126, 39), Vector2(125, 41), Vector2(129, 41),
	Vector2(128, 38), Vector2(127, 40), Vector2(128, 38), Vector2(126, 44),
]

var _coat := Sprite2D.new()
var _head := Sprite2D.new()
var _pin := Sprite2D.new()
var _fabric := ShaderMaterial.new()
var _neck := ShaderMaterial.new()
var _socket := Vector2.ZERO
var _rest := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fabric.shader = preload("res://scripts/ui/patron_cloth.gdshader")
	_coat.material = _fabric
	_neck.shader = preload("res://scripts/ui/patron_neck.gdshader")
	_head.material = _neck
	_pin.texture = preload("res://assets/sprites/auction/patron_fasteners.png")
	for layer: Sprite2D in [_coat,_pin,_head]:
		layer.hframes = 4
		layer.vframes = 2
		add_child(layer)


func dress(person: Dictionary) -> void:
	var face := int(person.face)
	var coat := int(person.coat)
	_coat.texture = COATS[coat / 8]
	_coat.frame = coat % 8
	_coat.scale = Vector2(124 + int(person.build) * 4, 144) / CELL
	_coat.position = Vector2(0, 126)

	var collar: Vector2 = COAT_COLLARS[coat]
	var neck := Vector2(128, FACE_NECK_ROWS[face])
	var collar_anchor := _coat.position + (collar - Vector2.ONE * CELL / 2.0) * _coat.scale
	_head.rotation = 0
	_head.texture = FACES[face / 8]
	_head.frame = face % 8
	_head.scale = Vector2.ONE * HEAD_WIDTH / CELL
	_socket = (neck - Vector2.ONE * CELL / 2.0) * _head.scale
	_rest = (collar_anchor - _socket).round()
	_head.position = _rest
	_neck.set_shader_parameter("collar_rise",0.047 if coat in [1,4,5,7] else 0.082)
	_neck.set_shader_parameter("broad_neck",face in [17,18])
	_neck.set_shader_parameter("neck_socket", neck / CELL)
	_fabric.set_shader_parameter("collar_socket", collar / CELL)
	_fabric.set_shader_parameter("dye", Patrons.DYES[int(person.dye)])
	var pin := int(person.get("fastener", -1))
	_pin.visible = pin >= 0
	if _pin.visible:
		_pin.frame = pin
		_pin.scale = Vector2.ONE * (17.0 / 128.0)
		_pin.position = (_coat.position + (Vector2(78, 69) - Vector2.ONE * CELL / 2.0) * _coat.scale).round()


func react(clock: float, who: int, considering: bool, travel: float) -> void:
	# Pivot at the neck socket so the head stays seated while the patron weighs an offer.
	var t := clock*(1.4+0.12*(who%4))+who*1.3
	var tilt := 0.014*sin(t) + (0.065*sin(t*0.67) if considering else 0.0)
	_head.position = _rest + _socket - _socket.rotated(tilt*travel)
	_head.rotation = tilt*travel
	position.y += roundf(sin(t)*1.2)*smoothstep(0.98,1,travel)
