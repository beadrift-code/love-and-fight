class_name WeaponVfx
extends Sprite2D
## Pixel motion accents. A normal melee trail shares the weapon's physics clock and hitstop.

enum Art { STEEL, BLADE, CLEAVE, THRUST, GROUND, SPIN, CUT, FLASH, AIR, GUARD, MAUL,
	RISE_CUT, AIR_STAB, SLIPSTREAM, CUSHION, LANDING, HOOK_CONTACT }
enum Contact { BLOCK, PARTIAL, FLESH, CRITICAL, EXECUTE, SHATTER }
const CONTACT_SHEET := preload("res://assets/vfx/combat_contact.png")
const SHEET := preload("res://assets/vfx/weapon_motion.png")
const DRAWN_REACH := 52.0
const FRAME_COUNT := 6

var _elapsed := 0.0
var _duration := 0.14
var _attacker: PlayerSide
var _attack: Dictionary


static func play_motion(parent: Node, origin: Vector2, direction: Vector2, art: int,
		reach: float, duration: float, sheet: Texture2D = SHEET) -> WeaponVfx:
	if parent == null or DisplayServer.get_name() == "headless":
		return null
	var motion := WeaponVfx.new()
	motion.texture = sheet
	motion.hframes = FRAME_COUNT
	motion.vframes = sheet.get_height() / (sheet.get_width() / FRAME_COUNT)
	motion.frame_coords = Vector2i(0, art)
	motion.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	motion.z_index = 8
	motion._duration = duration
	parent.add_child(motion)
	motion.global_position = origin.round()
	motion.global_rotation = direction.angle()
	motion.scale = Vector2.ONE * (reach / DRAWN_REACH)
	return motion


static func spawn_contact(parent: Node, pos: Vector2, dir: Vector2, impact: Contact) -> void:
	var duration := 0.20 if impact in [Contact.SHATTER, Contact.EXECUTE] else 0.13
	play_motion(parent, pos, dir, impact, DRAWN_REACH, duration, CONTACT_SHEET)


static func spawn_slash(parent: Node, pos: Vector2, dir: Vector2, reach: float, kind: String,
		step := 0, finisher := false, tier := 1, upward := false) -> WeaponVfx:
	var art := Art.STEEL
	match kind:
		"blade", "dagger": art = Art.BLADE
		"axe": art = Art.CLEAVE
		"mace", "flail", "longbow", "matchlock": art = Art.MAUL
	var motion := play_motion(parent, pos, dir, art, reach, 0.19 if finisher else 0.13)
	if motion != null:
		var rising := upward or (step % 2 == 1 and not finisher)
		motion.flip_v = rising != (dir.x < -0.05)
		if tier >= 5:
			motion.self_modulate = Color("#ffe7c9")
	return motion


static func spawn_thrust(parent: Node, pos: Vector2, dir: Vector2, reach: float, _kind: String,
		_step := 0, finisher := false, _tier := 1) -> WeaponVfx:
	return play_motion(parent, pos, dir, Art.THRUST, reach, 0.15 if finisher else 0.11)


static func spawn_slam_shock(parent: Node, pos: Vector2, reach: float, kind := "mace",
		dir := Vector2.RIGHT) -> WeaponVfx:
	if kind in ["shield", "flail"]:
		return play_motion(parent, pos, dir, Art.GUARD, reach, 0.12)
	return play_motion(parent, pos, Vector2.RIGHT, Art.GROUND, reach, 0.20)


static func spawn_spin_ring(parent: Node, pos: Vector2, reach: float, _kind := "dagger") -> WeaponVfx:
	return play_motion(parent, pos, Vector2.RIGHT, Art.SPIN, reach, 0.16)


static func spawn_iaido_line(parent: Node, start: Vector2, end: Vector2, _kind := "blade") -> WeaponVfx:
	var line := end - start
	if line.is_zero_approx():
		return null
	var motion := play_motion(parent, start, line, Art.CUT, line.length(), 0.16)
	if motion != null:
		motion.scale.y = 1.0
	return motion


static func spawn_muzzle_cone(parent: Node, pos: Vector2, dir: Vector2, reach: float,
		spread: float, kind: String) -> WeaponVfx:
	var gun := kind in ["matchlock", "handcannon"]
	var motion := play_motion(parent, pos, dir, Art.FLASH if gun else Art.AIR, reach, 0.12 if gun else 0.09)
	if motion != null and gun:
		motion.scale.y = motion.scale.x * clampf(0.55 + spread, 0.6, 1.15)
	return motion


static func spawn_afterimage(rig: CharacterRig, tint := Color(0.64, 0.81, 0.89, 0.55)) -> void:
	if not is_instance_valid(rig) or not rig.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	# Capture only the displayed sprite frames. Equipment, grip and pose are frozen together.
	var ghost := Node2D.new()
	rig.get_parent().get_parent().add_child(ghost)
	ghost.global_position = rig.global_position
	ghost.z_index = rig.z_index - 1
	ghost.modulate = tint
	for part: Sprite2D in rig.find_children("*", "Sprite2D", true, false):
		if not part.is_visible_in_tree() or part.texture == null:
			continue
		var copy := Sprite2D.new()
		copy.texture = part.texture
		copy.hframes = part.hframes
		copy.vframes = part.vframes
		copy.frame = part.frame
		copy.centered = part.centered
		copy.offset = part.offset
		copy.flip_h = part.flip_h
		copy.flip_v = part.flip_v
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.add_child(copy)
		copy.global_transform = part.global_transform
	var fade := ghost.create_tween()
	fade.tween_property(ghost, "modulate:a", 0.0, 0.14)
	fade.tween_callback(ghost.queue_free)


func bind_swing(player: PlayerSide) -> void:
	_attacker = player
	_attack = player._melee_data
	reparent(player, true)


func _physics_process(delta: float) -> void:
	var progress: float
	if _attacker == null:
		_elapsed += delta
		progress = _elapsed / _duration
	elif not is_same(_attack, _attacker._melee_data):
		queue_free()
		return
	elif _attacker._melee_phase == PlayerSide.MeleePhase.ACTIVE:
		progress = 0.5 * (1.0 - _attacker._melee_phase_t / float(_attack.active))
	elif _attacker._melee_phase == PlayerSide.MeleePhase.RECOVERY:
		var spent := float(_attack.recovery) - _attacker._melee_phase_t
		progress = 0.5 + 0.5 * spent / minf(0.10, float(_attack.recovery))
	else:
		queue_free()
		return
	if progress >= 1.0:
		queue_free()
		return
	frame_coords = Vector2i(clampi(int(progress * FRAME_COUNT), 0, FRAME_COUNT - 1), frame_coords.y)
