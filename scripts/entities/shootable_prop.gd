class_name ShootableProp
extends Node2D
## 可射击/击打的地下交互机关：爆裂火药桶(barrel) 与 限时打靶水晶开关(crystal_target)

signal triggered(prop: ShootableProp)

var kind: String = "barrel"
var hit_once: bool = false
var target_idx: int = 0
var puzzle_ref: Dictionary = {}
var boss_ref: Node = null
var hp: int = 1
var max_hp: int = 1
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


static func spawn_boss_node(parent: Node, pos: Vector2, node_kind: String, owner_boss: Node, node_hp: int = 3) -> ShootableProp:
	var p := ShootableProp.new()
	p.kind = node_kind  # "fungal_core" or "shadow_totem"
	p.boss_ref = owner_boss
	p.max_hp = maxi(1, node_hp)
	p.hp = p.max_hp
	p.position = pos
	parent.add_child(p)
	return p


func _ready() -> void:
	add_to_group("shootable_prop")
	z_index = 4
	_spr = Sprite2D.new()
	_spr.texture = load("res://assets/sprites/furniture/mechanism_%s.png" % kind)
	_spr.hframes = 2
	_spr.position = Vector2.ZERO if kind == "crystal_target" else Vector2(0, -16)
	if kind == "barrel":
		_spr.position.y = -15
		TileWorld.seat_prop(_spr, 15, 14)
	add_child(_spr)


func reset_crystal() -> void:
	hit_once = false
	if _spr != null:
		_spr.frame = 0


func hit_position() -> Vector2:
	if kind in ["barrel", "fungal_core", "shadow_totem"] and is_instance_valid(_spr): return _spr.global_position
	return global_position


func on_shot_hit() -> void:
	if hit_once:
		return
	if kind in ["fungal_core", "shadow_totem"]:
		hp -= 1
		AudioManager.play_sfx("sfx_crate_smash", -5.0, 0.12)
		if hp > 0:
			Fx.play_vfx(get_parent(), "hit-spark", global_position + Vector2(0, -16), 0.30)
			return
		hit_once = true
		var fracture := WeaponVfx.Strike.SPORE if kind == "fungal_core" else WeaponVfx.Strike.RUNE
		WeaponVfx.strike_contact(get_parent(), hit_position(), Vector2.UP, fracture)
		if boss_ref != null and is_instance_valid(boss_ref) and boss_ref.has_method("on_boss_node_destroyed"):
			boss_ref.call("on_boss_node_destroyed", self)
		triggered.emit(self)
		queue_free()
		return
	hit_once = true
	if kind == "crystal_target" and _spr != null:
		_spr.frame = 1
	triggered.emit(self)
	if kind == "barrel":
		queue_free()
