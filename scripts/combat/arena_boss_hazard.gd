extends Node2D
const BURST := preload("res://scripts/combat/arena_burst.gd")
## A local attack with a boss-specific footprint and a matching warning.

const ART := preload("res://scripts/combat/arena_spell_art.gd")
const WARNING := preload("res://scripts/combat/arena_warning.gd")

const SILK := "mini_spider_queen"
const SPORE := "mini_fungal_colossus"
const BLOOD := "mini_crimson_duke"
const STORM := "boss_warden"
const NAMES := {
	SILK: "织影蛛后 · 蛛丝震浪", SPORE: "腐菌巨像 · 菌爆",
	BLOOD: "猩红大公爵 · 血印", STORM: "深渊守坛骑士 · 裁决",
}
const MARK_TIME := 0.74
const BURST_TIME := 0.36
const SPORE_REPEAT := 0.72

var kind: String
var caster: CaveEnemy
var radius: float
var height: float
var remaining := MARK_TIME
var _damage: int
var _lead: bool
var _resolved := false
var _second_spore := false


func arm(source: CaveEnemy, at: Vector2, width: float, damage: int, lead: bool) -> void:
	caster = source
	kind = source.kind
	radius = width
	match kind:
		SILK: height = 25.0
		SPORE: height = 66.0
		BLOOD:
			height = 31.0
			radius *= 1.20
		STORM:
			height = 138.0
			radius *= 0.58
	_damage = damage
	_lead = lead
	z_as_relative = false
	z_index = 18
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	source.get_parent().add_child(self)
	add_to_group("arena_boss_hazard")
	global_position = at
	if _lead:
		AudioManager.play_sfx_at("sfx_storm_warning" if kind == STORM else "sfx_arcane", at, -7.0, 0.02)


func threatens(at: Vector2, margin := 0.0) -> bool:
	return (not _resolved or (kind == SPORE and not _second_spore)) and _contains(at, margin)


func _impact_bounds() -> Rect2:
	if kind == SPORE:
		return Rect2(-radius, -15.0 - height * 0.5, radius * 2.0, height)
	return Rect2(-radius, -height, radius * 2.0, height + 8.0)


func _contains(at: Vector2, margin: float) -> bool:
	var area := _impact_bounds().grow(margin)
	var local := at - global_position
	if kind == SPORE:
		return ((local - area.get_center()) / (area.size * 0.5)).length_squared() <= 1.0
	return area.has_point(local)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster) or caster.hp <= 0:
		queue_free()
		return
	remaining -= delta
	if remaining <= 0.0 and not _resolved:
		_resolved = true
		_burst()
	if kind == SPORE:
		if remaining < -SPORE_REPEAT and not _second_spore:
			_second_spore = true
			_damage = roundi(_damage * 0.58)
			_burst()
		if remaining < -SPORE_REPEAT - BURST_TIME: queue_free()
	elif remaining <= -BURST_TIME:
		queue_free()
	queue_redraw()


func _burst() -> void:
	if _lead:
		AudioManager.play_sfx_at("sfx_storm_strike" if kind == STORM else "sfx_explosion", global_position, -7.0, 0.06)
		Fx.camera_shake(get_tree(), 3.0, 0.14)
	var hunter := get_tree().get_first_node_in_group("player") as PlayerSide
	if hunter == null or not _contains(hunter.global_position, 0.0): return
	var gap := hunter.global_position - global_position
	var strike := WeaponVfx.Strike.WEB
	match kind:
		SPORE: strike = WeaponVfx.Strike.SPORE
		BLOOD: strike = WeaponVfx.Strike.ROSE
		STORM: strike = WeaponVfx.Strike.STORM
	var hit := hunter.take_ballistic_damage(_damage, _damage * 0.38, caster.attack_pen,
		Vector2(signf(gap.x) * 120.0, -125.0), NAMES[kind], null,
		PlayerSide.Impact.NORMAL, Vector2.UP, strike,0.0,false,caster.combat_rank())
	if hit and kind == BLOOD:
		caster.restore_arena_health(roundi(caster.max_hp * 0.05))
	elif hit and kind == SPORE and GameState.hp > 0:
		GameState.poison_time = maxf(GameState.poison_time, 6.0)
	elif hit and kind == SILK:
		hunter.slow_timer = maxf(hunter.slow_timer, 2.2)


func _draw() -> void:
	var area := _impact_bounds()
	if not _resolved:
		_flash_warning(area, remaining)
		return
	if kind == SPORE and not _second_spore and remaining < -BURST_TIME:
		_flash_warning(area, SPORE_REPEAT + remaining)
		return
	var elapsed := -remaining - (SPORE_REPEAT if _second_spore else 0.0)
	var fade := 1.0 - clampf(elapsed / BURST_TIME, 0.0, 1.0)
	ART.paint(self, kind, 3 if _second_spore else 1, area, fade*.74)
	BURST.impact(self,kind,area,fade)


func _flash_warning(area: Rect2, time_left: float) -> void:
	var pulse := WARNING.intensity(time_left)
	if kind == SPORE:
		WARNING.oval(self, area.get_center(), area.size * 0.5, pulse)
	else:
		WARNING.area(self, area, pulse)
