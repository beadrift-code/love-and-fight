extends Node2D

const Patrons := preload("res://scripts/data/counter_patrons.gd")
const FACES := [preload("res://assets/sprites/auction/patron_faces_a.png"),preload("res://assets/sprites/auction/patron_faces_b.png"),preload("res://assets/sprites/auction/patron_faces_c.png")]
const COATS := [preload("res://assets/sprites/auction/patron_coats.png"), preload("res://assets/sprites/auction/patron_worn_coats.png")]

var _coat := Sprite2D.new()
var _head := Sprite2D.new()
var _pin := Sprite2D.new()
var _fabric := ShaderMaterial.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fabric.shader = preload("res://scripts/ui/patron_cloth.gdshader")
	_coat.material = _fabric
	var neck := ShaderMaterial.new()
	neck.shader = preload("res://scripts/ui/patron_neck.gdshader")
	_head.material = neck
	_pin.texture = preload("res://assets/sprites/auction/patron_fasteners.png")
	for layer: Sprite2D in [_coat,_pin,_head]:
		layer.hframes = 4
		layer.vframes = 2
		add_child(layer)


func dress(person: Dictionary) -> void:
	var face := int(person.face)
	_head.texture = FACES[face/8]
	_head.frame = face%8
	_fabric.set_shader_parameter("face_atlas",_head.texture)
	_fabric.set_shader_parameter("face_cell",Vector2(_head.frame_coords))
	_head.scale = Vector2.ONE * (72.0/256.0)
	_head.position = Vector2(0,36)
	_coat.texture = COATS[int(person.coat)/8]
	_coat.frame = int(person.coat)%8
	_coat.scale = Vector2(134 + int(person.build)*4,144)/256.0
	_coat.position = Vector2(0,126)
	_fabric.set_shader_parameter("dye",Patrons.DYES[int(person.dye)])
	var pin := int(person.get("fastener",-1))
	_pin.visible = pin >= 0
	if _pin.visible:
		_pin.frame = pin
		_pin.scale = Vector2.ONE * (17.0/128.0)
		_pin.position = Vector2(-25-int(person.build),93)
