class_name WeaponVfx
extends Sprite2D
## Pixel motion accents. A normal melee trail shares the weapon's physics clock and hitstop.

enum Art { STEEL, BLADE, CLEAVE, THRUST, GROUND, SPIN, CUT, FLASH, AIR, GUARD, MAUL,
	RISE_CUT, AIR_STAB, SLIPSTREAM, CUSHION, LANDING, HOOK_CONTACT,
	KNIFE, CHAIN, CHAIN_RING, MOON_EDGE, BOW_SNAP, SCATTER, HAMMER_WAVE }
enum Contact { BLOCK, PARTIAL, FLESH, CRITICAL, EXECUTE, SHATTER }
enum Strike { PLAIN = -1, EDGE, DRAW, FANG, POINT, HEW, BELL, LINK, GUARD, FLETCH, SHOT, WEB, SPORE, ROSE, RUNE, STORM, SHELL, SHADOW_KNIFE, RIVET, HEX }
# The last row of the contact atlas plays when a recipient actually recovers health.
const LightStroke := preload("res://scripts/combat/stroke_light.gd")
var _ink: LightStroke

const MEND_ART := Strike.HEX + 1
const CONTACT_SHEET := preload("res://assets/vfx/combat_contact.png")
const STRIKE_CONTACTS := preload("res://assets/vfx/strike_contacts.png")
const FINISHERS := preload("res://assets/vfx/finishing_strokes.png")
const CHARGED := preload("res://assets/vfx/charged_strokes.png")
const SHEET := preload("res://assets/vfx/weapon_motion.png")
const DRAWN_REACH := 52.0
const FRAME_COUNT := 6

var _elapsed := 0.0
var _duration := 0.14
var _attacker: PlayerSide
var _attack: Dictionary
var _glint: Sprite2D
var _viewer: PlayerSide
var _muzzle_owner: CharacterRig
var _muzzle_item := ""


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
	motion._viewer = parent.get_tree().get_first_node_in_group(&"player") as PlayerSide
	if is_instance_valid(motion._viewer) and is_instance_valid(motion._viewer.tile_world) and motion._viewer.tile_world.use_terraria_lighting:
		motion._add_lit_edge()
	motion._add_stroke(sheet,art)
	return motion


func _add_stroke(sheet: Texture2D, art: int) -> void:
	var kind := -1
	var tint := Color("64efe7")
	var strong := sheet == FINISHERS
	if (sheet == SHEET and art in [Art.STEEL,Art.BLADE,Art.CLEAVE,Art.MOON_EDGE,Art.RISE_CUT]) or (strong and art in [Strike.EDGE,Strike.DRAW,Strike.HEW]):
		kind = LightStroke.Mode.ARC
		if strong or art in [Art.MOON_EDGE,Art.CLEAVE]: tint = Color("ffc369")
		elif art == Art.BLADE: tint = Color("ff7394")
	elif sheet == SHEET and art in [Art.THRUST,Art.KNIFE,Art.AIR_STAB]:
		kind = LightStroke.Mode.POINT
	elif sheet == SHEET and art in [Art.FLASH,Art.SCATTER,Art.BOW_SNAP,Art.AIR]:
		kind = LightStroke.Mode.BURST
		tint = Color("ffae47")
		if art in [Art.BOW_SNAP,Art.AIR]:
			kind = LightStroke.Mode.POINT
			tint = Color("a8d7ef")
	elif sheet == SHEET and art in [Art.GROUND,Art.LANDING]:
		kind = LightStroke.Mode.GROUND
		tint = Color("ffa448")
	elif sheet == SHEET and art in [Art.SPIN,Art.CHAIN_RING,Art.HAMMER_WAVE]:
		kind = LightStroke.Mode.WHIRL
		tint = Color("ffbd74") if art==Art.HAMMER_WAVE else Color("8de1ff")
	elif sheet == CHARGED:
		match art+Strike.DRAW:
			Strike.DRAW,Strike.POINT,Strike.FANG:
				kind = LightStroke.Mode.POINT
				tint = Color("ff92ac") if art==0 else Color("a2f7ff")
			Strike.HEW,Strike.BELL,Strike.LINK:
				kind = LightStroke.Mode.WHIRL
				tint = Color("ffbf64")
	elif sheet == CONTACT_SHEET or (sheet == STRIKE_CONTACTS and art < MEND_ART):
		kind = LightStroke.Mode.CONTACT
		strong = sheet == CONTACT_SHEET and art in [Contact.SHATTER,Contact.EXECUTE,Contact.CRITICAL]
		tint = Color("ffbf56") if sheet != CONTACT_SHEET or art != Contact.BLOCK else Color("94dbff")
	if kind == -1: return
	_ink = LightStroke.new()
	_ink.mode = kind
	_ink.strong = strong
	_ink.hue = tint
	_ink.material = material
	add_child(_ink)
	_ink.sample(0.0,flip_v)


func _add_lit_edge() -> void:
	material = _viewer.tile_world.terrain_effect_material(false)
	_glint = Sprite2D.new()
	_glint.texture = texture
	_glint.hframes = hframes
	_glint.vframes = vframes
	_glint.material = _viewer.tile_world.terrain_effect_material(true)
	_glint.z_as_relative = false
	_glint.z_index = 19
	add_child(_glint)
	_sync_lit_edge()


func _sync_lit_edge() -> void:
	if _ink != null: _ink.scale.y = -1 if flip_v else 1
	if _glint == null: return
	_glint.flip_v = flip_v
	_glint.frame = frame
	_glint.visible = is_instance_valid(_viewer) and EnemyAttackPattern.clear_segment(
		_viewer.tile_world, _viewer.global_position + Vector2(0, -16), global_position)


static func spawn_contact(parent: Node, pos: Vector2, dir: Vector2, impact: Contact) -> void:
	var duration := 0.20 if impact in [Contact.SHATTER, Contact.EXECUTE] else 0.13
	play_motion(parent, pos, dir, impact, DRAWN_REACH, duration, CONTACT_SHEET)


static func strike_for(kind: String, charged := false) -> Strike:
	match kind:
		"sword": return Strike.POINT if charged else Strike.EDGE
		"blade": return Strike.DRAW
		"dagger": return Strike.FANG
		"spear": return Strike.POINT
		"axe": return Strike.HEW
		"mace": return Strike.BELL
		"flail": return Strike.LINK
		"shield": return Strike.GUARD
		"shortbow", "longbow", "crossbow": return Strike.FLETCH
		"matchlock", "handcannon": return Strike.SHOT
	return Strike.PLAIN


static func strike_contact(parent: Node, pos: Vector2, dir: Vector2, strike: Strike, impact := Contact.FLESH) -> void:
	if strike == Strike.PLAIN or impact in [Contact.BLOCK, Contact.EXECUTE]:
		spawn_contact(parent, pos, dir, impact)
		return
	var heavy := strike in [Strike.HEW, Strike.BELL, Strike.STORM, Strike.SHELL]
	play_motion(parent, pos, dir, strike, 48.0 if heavy else 40.0, 0.24 if heavy else 0.19, STRIKE_CONTACTS)
	if impact == Contact.SHATTER:
		play_motion(parent, pos - dir * 4, -dir, Contact.SHATTER, 26.0, 0.15, CONTACT_SHEET)
	elif impact == Contact.PARTIAL:
		play_motion(parent, pos - dir * 3, -dir, Contact.BLOCK, 15.0, 0.09, CONTACT_SHEET)


static func finishing_stroke(parent: Node, pos: Vector2, dir: Vector2, strike: Strike, reach: float) -> WeaponVfx:
	var motion := play_motion(parent, pos, dir, strike, reach, 0.20, FINISHERS)
	if motion != null:
		motion.flip_v = dir.x < -0.05
		motion._sync_lit_edge()
	return motion


static func charged_stroke(parent: Node, pos: Vector2, dir: Vector2, strike: Strike, reach: float) -> void:
	var motion := play_motion(parent, pos, dir, strike - Strike.DRAW, reach, 0.22, CHARGED)
	if motion == null: return
	motion.flip_v = dir.x < -0.05
	if strike in [Strike.DRAW, Strike.FANG, Strike.POINT]: motion.scale.y = 1.0
	motion._sync_lit_edge()


static func spawn_slash(parent: Node, pos: Vector2, dir: Vector2, reach: float, kind: String,
		step := 0, finisher := false, tier := 1, upward := false) -> WeaponVfx:
	var art := Art.MOON_EDGE if finisher else Art.STEEL
	match kind:
		"blade": art = Art.BLADE
		"dagger": art = Art.KNIFE
		"axe": art = Art.CLEAVE
		"flail": art = Art.CHAIN
		"mace", "longbow", "matchlock": art = Art.MAUL
	var motion := play_motion(parent, pos, dir, art, reach, 0.19 if finisher else 0.13)
	if motion != null:
		var rising := upward or (step % 2 == 1 and not finisher)
		motion.flip_v = rising != (dir.x < -0.05)
		motion._sync_lit_edge()
		if tier >= 5:
			motion.self_modulate = Color("#ffe7c9")
	return motion


static func spawn_thrust(parent: Node, pos: Vector2, dir: Vector2, reach: float, kind: String,
		_step := 0, finisher := false, _tier := 1) -> WeaponVfx:
	return play_motion(parent, pos, dir, Art.KNIFE if kind == "dagger" else Art.THRUST, reach, 0.15 if finisher else 0.11)


static func spawn_slam_shock(parent: Node, pos: Vector2, reach: float, kind := "mace",
		dir := Vector2.RIGHT) -> WeaponVfx:
	if kind in ["shield", "flail"]:
		return play_motion(parent, pos, dir, Art.GUARD, reach, 0.12)
	return play_motion(parent, pos, Vector2.RIGHT, Art.GROUND, reach, 0.20)


static func spawn_spin_ring(parent: Node, pos: Vector2, reach: float, kind := "dagger") -> WeaponVfx:
	if kind == "flail": return play_motion(parent, pos, Vector2.RIGHT, Art.CHAIN_RING, reach, 0.18)
	if kind == "mace": return play_motion(parent, pos, Vector2.RIGHT, Art.HAMMER_WAVE, reach, 0.20)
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
		spread: float, kind: String, rig: CharacterRig = null) -> WeaponVfx:
	var gun := kind in ["matchlock", "handcannon"]
	var art := Art.AIR
	match kind:
		"matchlock": art = Art.FLASH
		"handcannon": art = Art.SCATTER if spread >= 0.30 else Art.FLASH
		"shortbow", "longbow": art = Art.BOW_SNAP
	var motion := play_motion(parent, pos, dir, art, reach, 0.15 if gun else 0.11)
	if motion != null:
		motion.global_position = pos
		motion.flip_v = dir.x < 0.0
		if rig != null and motion._ink != null:
			motion._ink.set_grade(rig._relic_grade)
		if gun:
			motion.scale.y = motion.scale.x * clampf(0.55 + spread, 0.6, 1.15)
			if rig != null and pos.is_equal_approx(rig.get_muzzle_global_pos()):
				motion._muzzle_owner = rig
				motion._muzzle_item = rig._held_id
		motion._sync_lit_edge()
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
	if rig._gait.is_visible_in_tree(): rig._gait.snapshot(ghost)
	if rig._motion.is_visible_in_tree(): rig._motion.snapshot(ghost)
	for part: Sprite2D in rig.find_children("*", "Sprite2D", true, false):
		if part == rig._focus or not part.is_visible_in_tree() or part.texture == null:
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
	var hall := player.get_parent()
	if hall is BossArena and hall.boss_kind=="mini_crimson_duke" and _attack.get("subtype")=="sword" and _attack.get("style")=="":
		# The live blade ribbon carries the silhouette in the blood gallery.
		modulate.a = .32 if _attack.get("is_finisher",false) else .20
	if _ink != null and player.rig != null:
		_ink.set_grade(player.rig._relic_grade)
	reparent(player, true)
	var low_arc := (texture == SHEET and frame_coords.y in [Art.STEEL, Art.BLADE, Art.MOON_EDGE, Art.CLEAVE]) or (texture == FINISHERS and frame_coords.y in [Strike.EDGE, Strike.DRAW, Strike.HEW])
	if player.is_on_floor() and absf(sin(global_rotation)) < 0.36 and low_arc:
		var clearance := player.global_position.y - global_position.y
		scale.y *= clampf(clearance * 1.25 / maxf(1.0,DRAWN_REACH*scale.y), 0.40, 0.74)
	_sync_lit_edge()
	_track_edge(0.0)


func _track_edge(progress: float) -> void:
	if _ink == null or _ink.mode != LightStroke.Mode.ARC or progress > 0.50: return
	if not is_instance_valid(_attacker) or _attacker.rig == null: return
	var rig := _attacker.rig
	if rig._swing_style != "" or not rig.held_spr.visible: return
	# Read the final rendered socket after both the wrist correction and horizontal mirror.
	_ink.tip = _ink.to_local(rig.muzzle_socket.global_position)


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
	# Keep the bright flame attached through recoil. Its smoke finishes in world space.
	if progress < 0.5 and is_instance_valid(_muzzle_owner) and _muzzle_owner._held_id == _muzzle_item:
		global_position = _muzzle_owner.get_muzzle_global_pos()
		global_rotation = _muzzle_owner.held_spr.global_transform.x.angle()
	if _ink != null:
		_ink.sample(progress,flip_v)
		_track_edge(progress)
	frame_coords = Vector2i(clampi(int(progress * FRAME_COUNT), 0, FRAME_COUNT - 1), frame_coords.y)
	_sync_lit_edge()
