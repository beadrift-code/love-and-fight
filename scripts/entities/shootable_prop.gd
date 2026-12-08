class_name ShootableProp
extends Node2D
## 可射击/击打的地下交互机关：爆裂火药桶(barrel) 与 限时打靶水晶开关(crystal_target)

signal triggered(prop: ShootableProp)

var kind: String = "barrel"
var hit_once: bool = false
var target_idx: int = 0
var puzzle_ref: Dictionary = {}
var _spr: Sprite2D = null


static func spawn_barrel(parent: Node, pos: Vector2) -> ShootableProp:
	var p := ShootableProp.new()
	p.kind = "barrel"
	p.position = pos
	parent.add_child(p)
	return p


static func spawn_crystal_target(parent: Node, pos: Vector2, idx: int, pref: Dictionary) -> ShootableProp:
	var p := ShootableProp.new()
	p.kind = "crystal_target"
	p.target_idx = idx
	p.puzzle_ref = pref
	p.position = pos
	parent.add_child(p)
	return p


func _ready() -> void:
	add_to_group("shootable_prop")
	z_index = 4
	_spr = Sprite2D.new()
	if kind == "barrel":
		_spr.texture = load("res://assets/sprites/furniture/prop_barrel.png") as Texture2D
		_spr.position = Vector2(0, -10)
	else:
		_spr.texture = load("res://assets/sprites/items/relic_abyss_core.png") as Texture2D
		_spr.modulate = Color("#cfa8f5")
	add_child(_spr)


func reset_crystal() -> void:
	hit_once = false
	if _spr != null:
		_spr.modulate = Color("#cfa8f5")


func on_shot_hit() -> void:
	if hit_once:
		return
	hit_once = true
	if kind == "crystal_target" and _spr != null:
		_spr.modulate = Color("#6ee08a")
	triggered.emit(self)
	if kind == "barrel":
		queue_free()
