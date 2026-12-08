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
	p.hp = maxi(1, node_hp)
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
	elif kind == "fungal_core":
		_spr.texture = load("res://assets/sprites/items/relic_abyss_core.png") as Texture2D
		_spr.modulate = Color("#6ee08a")
		_spr.scale = Vector2(1.25, 1.25)
		_spr.position = Vector2(0, -12)
	elif kind == "shadow_totem":
		_spr.texture = load("res://assets/sprites/furniture/furn_gargoyle.png") as Texture2D
		_spr.modulate = Color("#ff5c6c")
		_spr.position = Vector2(0, -16)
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
	if kind in ["fungal_core", "shadow_totem"]:
		hp -= 1
		AudioManager.play_sfx("sfx_crate_smash", -5.0, 0.12)
		if hp > 0:
			Fx.float_text(get_parent(), global_position + Vector2(0, -24), "%s 剩余 %d击" % ["菌核" if kind == "fungal_core" else "图腾", hp], Color("#fae078"))
			return
		hit_once = true
		Fx.play_vfx(get_parent(), "explosion", global_position + Vector2(0, -12), 0.45)
		if boss_ref != null and is_instance_valid(boss_ref) and boss_ref.has_method("on_boss_node_destroyed"):
			boss_ref.call("on_boss_node_destroyed", self)
		triggered.emit(self)
		queue_free()
		return
	hit_once = true
	if kind == "crystal_target" and _spr != null:
		_spr.modulate = Color("#6ee08a")
	triggered.emit(self)
	if kind == "barrel":
		queue_free()
