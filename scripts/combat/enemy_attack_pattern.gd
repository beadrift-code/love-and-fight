class_name EnemyAttackPattern
extends RefCounted
## Geometry shared by the enemy's wind-up and the projectiles it releases.

const GRAVITY := 520.0
const FUSE_TIME := 0.95
const RUPTURE_TIME := 0.60
const FUSE_RADIUS := 54.0
const LIGHTNING_TIME := 0.85
const LIGHTNING_RADIUS := 34.0
const BLINK_TRAVEL := 0.22
const BLINK_STRIKE := 0.26
const BAT_WINDUP := 0.30
const BAT_DIVE_SPEED := 155.0
const BAT_DIVE_TIME := 0.38
const GROUND_GRAVITY := 700.0
const HEAL_REACH := 120.0
const HOPPERS := ["slime", "mimic", "spore_bomber"]

static func hop_velocity(kind: String, side: float) -> Vector2:
	var speed := 145.0 if kind == "spore_bomber" else (132.0 if kind == "mimic" else 94.0)
	return Vector2(side * speed, -240.0 if kind == "mimic" else -195.0)


static func origin(kind: String, velocity := Vector2.ZERO) -> Vector2:
	match kind:
		"shadow_assassin": return Vector2(signf(velocity.x) * 17.0, -19.0)
		"abyss_shieldbearer": return Vector2(signf(velocity.x) * 20.0, -28.0)
		"crimson_warlock": return Vector2(signf(velocity.x) * 10.0, -34.0)
		"lava_golem": return Vector2(signf(velocity.x) * 12.0, -6.0)
		"cave_spider": return Vector2(0, -12)
		"goblin_bomber", "mini_spider_queen": return Vector2(0, -18)
		"mini_fungal_colossus": return Vector2(0, -26)
		"boss_warden": return Vector2(0, -24)
		_: return Vector2(0, -22)


static func gravity_scale(kind: String) -> float:
	return 0.55 if kind in ["goblin_bomber", "mini_fungal_colossus"] else 0.0


static func windup(kind: String) -> float:
	match kind:
		"sniper_skeleton": return 0.80
		"slime", "spore_bomber": return 0.18
		"mimic": return 0.24
		"crimson_warlock": return 0.36
		"mini_spider_queen", "mini_fungal_colossus", "mini_crimson_duke", "boss_warden": return 0.36
		_: return 0.42


static func spore_offsets() -> PackedFloat32Array:
	return PackedFloat32Array([randf_range(-0.35, 0.35), randf_range(-0.35, 0.35), randf_range(-0.35, 0.35)])


static func velocities(kind: String, phase: int, aim: Vector2, spores: PackedFloat32Array) -> PackedVector2Array:
	var directions := PackedVector2Array()
	match kind:
		"mini_spider_queen":
			if phase == 2:
				for i in 6: directions.append(Vector2.from_angle(TAU * i / 6.0) * 210.0)
			else:
				for angle: float in [-0.25, 0.0, 0.25]: directions.append(aim.rotated(angle) * 210.0)
		"mini_fungal_colossus":
			for drift in spores:
				directions.append((aim + Vector2(drift, -0.55)).normalized() * 200.0)
		"mini_crimson_duke":
			if phase == 2:
				for i in 4: directions.append(aim.rotated(PI * 0.5 * i) * 290.0)
			else:
				for angle: float in [-0.18, 0.18]: directions.append(aim.rotated(angle) * 290.0)
		"boss_warden":
			var count := 2 * phase + 1
			var spread: float = [0.30, 0.85, 1.15][phase - 1]
			for i in count:
				var angle := lerpf(-spread * 0.5, spread * 0.5, float(i) / (count - 1))
				directions.append(aim.rotated(angle) * (240.0 if phase == 1 else 290.0))
		"goblin_bomber": directions.append((aim + Vector2(0, -0.45)).normalized() * 210.0)
		"cave_spider": directions.append(aim * 205.0)
		"sniper_skeleton": directions.append(aim * 420.0)
		"crimson_warlock": directions.append(aim * 145.0)
		"lava_golem": directions = PackedVector2Array([Vector2(-230, 0), Vector2(230, 0)])
		"slime", "mimic", "spore_bomber": pass
		_: directions.append(aim * 225.0)
	return directions


static func clear_segment(world: TileWorld, start: Vector2, end: Vector2) -> bool:
	if world == null: return true
	var steps := maxi(1, ceili(start.distance_to(end) / 6.0))
	for i in range(1, steps + 1):
		var tile := world.world_to_tile(start.lerp(end, float(i) / steps))
		if world.is_solid(tile.x, tile.y): return false
	return true
