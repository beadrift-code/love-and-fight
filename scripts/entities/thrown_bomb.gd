class_name ThrownBomb
extends Node2D
## 黑火药爆破弹：抛物线弹跳、引线闪烁，1.6 秒后炸穿地牢青砖硬墙并重创周围怪物（产生高噪音）

const RADIUS := 6.0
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
	# Match the round body to the collision radius. The fuse protrudes above it.
	_spr.scale = Vector2.ONE * (2.0 * RADIUS / _spr.texture.get_width())
	_spr.offset = Vector2(0, -4)
	if tile_world != null: _spr.material = tile_world.terrain_effect_material(false)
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
		var tx_c: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x + signf(vel.x) * RADIUS, position.y))
		if tile_world.is_solid(tx_c.x, tx_c.y):
			vel.x = -vel.x * 0.45
			next_pos.x = position.x
		var falling := vel.y > 0.0
		var edge := RADIUS if falling else -RADIUS
		var cell := tile_world.world_to_tile(next_pos + Vector2(0, edge))
		var top := float(cell.y * TileWorld.TILE_SIZE)
		var on_platform := falling and position.y + RADIUS <= top and tile_world.is_platform(cell.x, cell.y)
		if tile_world.is_solid(cell.x, cell.y) or on_platform:
			next_pos.y = top - RADIUS if falling else top + TileWorld.TILE_SIZE + RADIUS
			if absf(vel.y) > 55.0:
				PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, next_pos + Vector2(0, edge), Vector2.UP, 3, Color("#ff944d"))
				vel.y *= -0.38
			else:
				vel.y = 0.0
				_spr.rotation = rotate_toward(_spr.rotation, 0.0, 14.0 * delta)
			vel.x *= 0.72
	position = next_pos


func detonate() -> void:
	AudioManager.play_sfx_at("sfx_explosion", global_position, -2.0, 0.06, 520.0)
	Fx.play_vfx(get_parent(), "barrel-explosion", global_position, 0.52, 0.0, false, false, 16)
	AtmosphereEngine.flash(get_parent(), global_position, Color(1.0, 0.58, 0.24, 0.80), 155.0, 0.30)
	PhysicsFx.apply_blast_impulse(get_parent(), global_position, 92.0, 310.0)
	PhysicsFx.spawn_impact_sparks(get_parent(), tile_world, global_position, Vector2.UP, 12, Color("#ff944d"))
	PhysicsFx.spawn_dust_burst(get_parent(), tile_world, global_position, Vector2.UP, 10)
	# Blast damage to monsters (85) and mild self-splash if standing right on top (18)
	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemy")
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var e2d := e as Node2D
		var d: float = global_position.distance_to(e2d.global_position + Vector2(0, -14))
		if d <= 68.0 and e.has_method("take_damage"):
			if tile_world != null and not tile_world.can_reach_enemy(global_position,e2d): continue
			var kb: Vector2 = ((e2d.global_position - global_position).normalized() + Vector2(0, -0.4)).normalized() * 260.0
			e.call("take_damage", int(round(88.0 * (1.0 - d / 90.0))), kb, true)
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	for p in players:
		var p2d := p as Node2D
		var dp: float = global_position.distance_to(p2d.global_position + Vector2(0, -16))
		if dp <= 36.0 and p.has_method("take_damage"):
			if not EnemyAttackPattern.clear_segment(tile_world,global_position,p2d.global_position-Vector2(0,16)): continue
			p.call("take_damage", 16, (p2d.global_position - global_position).normalized() * 190.0, "炸药余波")
	if tile_world != null: tile_world.explode_at(global_position, 3.2, 2)
	queue_free()
