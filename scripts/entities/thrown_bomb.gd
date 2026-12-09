class_name ThrownBomb
extends Node2D
## 黑火药爆破弹：抛物线弹跳、引线闪烁，1.6 秒后炸穿地牢青砖硬墙并重创周围怪物（产生高噪音）

var vel: Vector2 = Vector2.ZERO
var fuse: float = 1.55
var tile_world: TileWorld = null
var _spr: Sprite2D = null
var _age: float = 0.0


static func spawn(parent: Node, world: TileWorld, pos: Vector2, throw_vel: Vector2) -> ThrownBomb:
	var b := ThrownBomb.new()
	b.tile_world = world
	b.position = pos
	b.vel = throw_vel
	parent.add_child(b)
	return b


func _ready() -> void:
	z_index = 9
	_spr = Sprite2D.new()
	_spr.texture = load("res://assets/sprites/items/item_bomb.png") as Texture2D
	add_child(_spr)


func _physics_process(delta: float) -> void:
	_age += delta
	fuse -= delta
	if _spr != null:
		_spr.rotation += vel.x * 0.03 * delta
		var flash: bool = fmod(_age, 0.18) < 0.09
		_spr.modulate = Color(1.35, 0.65, 0.65, 1.0) if flash else Color.WHITE

	if fuse <= 0.0:
		detonate()
		return

	vel.y = minf(vel.y + 480.0 * delta, 320.0)
	var next_pos: Vector2 = position + vel * delta
	if tile_world != null:
		var tx_c: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, position.y))
		if tile_world.is_solid(tx_c.x, tx_c.y):
			vel.x = -vel.x * 0.45
			next_pos.x = position.x
		var ty_c: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, next_pos.y + 5.0))
		if tile_world.is_solid(ty_c.x, ty_c.y) or (vel.y > 0.0 and tile_world.is_platform(ty_c.x, ty_c.y)):
			if absf(vel.y) > 55.0:
				PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, position + Vector2(0, -4), Vector2.UP, 3, Color("#ff944d"))
			vel.y = -vel.y * 0.38
			vel.x *= 0.72
			next_pos.y = position.y
	position = next_pos


func detonate() -> void:
	AudioManager.play_sfx("sfx_explosion", -2.0, 0.06)
	Fx.play_vfx(get_parent(), "barrel-explosion", global_position, 0.52, 0.0, false, false, 16)
	AtmosphereEngine.flash(get_parent(), global_position, Color(1.0, 0.58, 0.24, 0.80), 155.0, 0.30)
	PhysicsFx.apply_blast_impulse(get_parent(), global_position, 92.0, 310.0)
	PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, global_position, Vector2.UP, 12, Color("#ff944d"))
	PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position, Vector2.UP, 10)
	if tile_world != null:
		tile_world.explode_at(global_position, 3.2, 2)
	# Blast damage to monsters (85) and mild self-splash if standing right on top (18)
	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemy")
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var e2d := e as Node2D
		var d: float = global_position.distance_to(e2d.global_position + Vector2(0, -14))
		if d <= 68.0 and e.has_method("take_damage"):
			var kb: Vector2 = ((e2d.global_position - global_position).normalized() + Vector2(0, -0.4)).normalized() * 260.0
			e.call("take_damage", int(round(88.0 * (1.0 - d / 90.0))), kb, true)
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	for p in players:
		var p2d := p as Node2D
		var dp: float = global_position.distance_to(p2d.global_position + Vector2(0, -16))
		if dp <= 36.0 and p.has_method("take_damage"):
			p.call("take_damage", 16, (p2d.global_position - global_position).normalized() * 190.0, "炸药余波")
	queue_free()
