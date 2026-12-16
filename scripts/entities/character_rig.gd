class_name CharacterRig
extends Node2D
## Hunter paper doll. All body layers share a 40×48 frame and a common foot anchor.

enum AnimState { IDLE, RUN, JUMP, FALL, ROLL, HURT, TOW, HANG, HAUL, HOVER, GLIDE, DROP_HEAVY, DROP_SPEAR, DROP_CHAIN }
enum Pose { IDLE, BREATH, STEP_A, STEP_B, STEP_C, STEP_D, RISE, FALL, TUCK, KNEEL, FLINCH,
	LIFT, LUNGE, HANG, DIVE, AIR_AIM, KICK, LOAD, DRIVE, FOLLOW, OVERHEAD, BRACE, LOW_DRIVE, PIVOT, WIND_BACK, STAMP, SINK }
enum Part { LEGS, SHIRT, COAT, HAT, HELMET, PLATE, GAITERS, BAG, RIG }

signal footfall

const STRIDE_PIXELS := 48.0
const BODY := preload("res://assets/sprites/characters/hunter_layers.png")
const REGENT := preload("res://assets/sprites/characters/regent_wear.png")
const SHIRT_UNDER_HELMET := 7
const HEADLAMP_HELMETS := ["helm_t1_miner", "helm_iron_sallet", "helm_guild_quartz", "helm_guild_deep"]
# The mining helmets paint the lens in the same 2 × 2 pixel cluster.
const HEADLAMP_LENS := Vector2(28.5, 8.5)
const CAVE_ACTOR_MATERIAL := preload("res://scripts/effects/materials/cave_actor.tres")
const GEAR := preload("res://assets/sprites/characters/hunter_held.png")
const HELD_ANCHORS := preload("res://scripts/data/held_weapon_anchors.json")
const SUPPLIES := ["item_torch", "item_platform", "item_bomb", "pot_heal"]
const GUILD_WEAR := {
	Part.HELMET: preload("res://assets/sprites/characters/guild_helmet.png"),
	Part.PLATE: preload("res://assets/sprites/characters/guild_armor.png"),
	Part.GAITERS: preload("res://assets/sprites/characters/guild_legs.png")
}
const SLEEVES := preload("res://assets/sprites/characters/worn_sleeves.png")
const GUILD_SLEEVES := preload("res://assets/sprites/characters/guild_sleeves.png")
const WEAR := {
	Part.HELMET: preload("res://assets/sprites/characters/worn_helmet.png"),
	Part.PLATE: preload("res://assets/sprites/characters/worn_armor.png"),
	Part.BAG: preload("res://assets/sprites/characters/worn_bag.png"),
	Part.RIG: preload("res://assets/sprites/characters/worn_rig.png"),
	Part.GAITERS: preload("res://assets/sprites/characters/worn_legs.png"),
}
const LEGACY_WEAPONS := {
	"wpn_bloodsword": "blade", "wpn_musket": "matchlock", "wpn_scattergun": "handcannon",
}
const SHOULDERS := [
	Vector2(0, -24), Vector2(0, -22), Vector2(2, -24), Vector2(0, -22),
	Vector2(2, -24), Vector2(0, -22), Vector2(0, -26), Vector2(0, -24),
	Vector2(0, -22), Vector2(2, -16), Vector2(-2, -22),
	Vector2(0, -26), Vector2(2, -24), Vector2(0, -26),
	Vector2(0, -24), Vector2(-2, -24), Vector2(-2, -22),
	Vector2(-4, -20), Vector2(4, -22), Vector2(2, -24), Vector2(-2, -24), Vector2(-2, -22),
	Vector2(4, -18), Vector2(0, -24), Vector2(-4,-22), Vector2(4,-24), Vector2(2,-18),
]

# A visiting miner wears their own kit, independent of the hero's equipment UI.
var outfit: Dictionary = {}

func _equipment() -> Dictionary:
	return GameState.equip_slots if outfit.is_empty() else outfit

var anim_state: int = AnimState.IDLE
var facing: int = 1
var aim_angle: float = 0.0
var body_root := Node2D.new()
var _body_art := Node2D.new()
const CUT_GRIPS := preload("res://assets/sprites/characters/inquisitor_combo.json")
var _cut_art := Sprite2D.new()
var _motion := preload("res://scripts/entities/hunter_motion.gd").new()
var _paper_doll := false
var _brace_weight := 0.0
var _run_hold_t := 0.0
var _detail := preload("res://scripts/entities/hunter_detail.gd").new()
var _mantle := preload("res://scripts/entities/hunter_mantle.gd").new()
var _foot_dust := 0.0
var _landing := 0.0
var _airborne_time := 0.0
var rear_arm := Sprite2D.new()
var _hook_arm := Node2D.new()
var front_arm := Node2D.new()
var _upper_arm := Node2D.new()
var _edge_sheen := ShaderMaterial.new()
var _sleeve := Sprite2D.new()
var _upper_sleeve := Sprite2D.new()
var _hook_sleeve := Sprite2D.new()
var held_spr := Sprite2D.new()
var hand_socket := Node2D.new()
var muzzle_socket := Marker2D.new()
var _focus := Sprite2D.new()
var _layers: Array[Sprite2D] = []
var _time := 0.0
var _stride := 0.0
var _pace := 0.0
var _gait := preload("res://scripts/entities/hunter_gait.gd").new()
var _shoulder := Vector2(0, -4)
var _travel := 0.0
var _offer_blend := 0.0
var _roll_time := 0.0
var _windup := 0.0
var _windup_max := 0.08
var _swing := 0.0
var _swing_speed := 5.2
var _swing_step := 0
# Retain the exit key across the single idle tick between queued blows.
var _link_time := 0.0
var _link_side := 0
var _link_high := false
var _swing_finisher := false
var _swing_style := ""
var _follows_melee := false
var _instant_aim := Vector2.ZERO
var _instant_side := 1
var _charge_ratio := 0.0
var _guard_stance := false
var _parry_progress := -1.0
var _spin_angle := 0.0
var _swing_handle := Node2D.new()
var _hurt_time := 0.0
var _recoil := 0.0
var _recoil_pitch := 0.0
var _hold_shot_pose := false
var _held_id := ""
var _held_tier := 0
var _relic_grade := 0
var _held_kind := ""
var _held_base_rot := 0.0
var _held_base_scale := Vector2.ONE
var _social := false
var _social_side := 1
var _offer_time := 0.0
var _searching := false
var _search_side := 1


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_body_art)
	_cut_art.texture = preload("res://assets/sprites/characters/inquisitor_combo.png")
	_cut_art.hframes = 10
	_cut_art.vframes = 3
	_cut_art.centered = false
	_cut_art.offset = Vector2(-48,-59)
	_cut_art.hide()
	add_child(_cut_art)
	add_child(_motion)
	_motion.hide()
	add_child(body_root)
	body_root.position.y = -20
	_body_art.position = body_root.position
	rear_arm.texture = preload("res://assets/sprites/characters/hunter_rear_arm.png")
	rear_arm.hframes = Pose.size()
	rear_arm.centered = false
	rear_arm.position = Vector2(-20, -28)
	_body_art.add_child(rear_arm)
	body_root.add_child(_hook_arm)
	_hook_arm.z_index = -1
	_hook_arm.add_child(_arm_sprite(0, Vector2(-2, -16)))
	_hook_arm.add_child(_arm_sprite(1, Vector2(8, -16)))
	_hook_arm.hide()
	for part in range(Part.size()):
		var piece := Sprite2D.new()
		piece.hframes = Pose.size()
		if WEAR.has(part):
			piece.texture = WEAR[part]
			piece.vframes = piece.texture.get_height() / 48
		else:
			piece.texture = BODY
			piece.vframes = BODY.get_height() / 48
			piece.frame_coords = Vector2i(0, part)
		piece.centered = false
		piece.position = Vector2(-20, -28)
		_body_art.add_child(piece)
		_layers.append(piece)
	_body_art.add_child(_gait)
	_gait.hide()
	_body_art.move_child(_gait, _layers[Part.LEGS].get_index())
	_body_art.move_child(_layers[Part.BAG], 0)
	# A skirt must cover the tops of the knees, just like the procedural walk.
	_body_art.move_child(_layers[Part.GAITERS], _layers[Part.SHIRT].get_index())
	# Keep the old pose indices for saved clothing and search gestures.
	_layers[Part.HAT].hide()
	_layers[Part.COAT].hide()
	_mantle.install(_body_art)
	_detail.mount(_body_art)
	# Open headwear now has a real aperture. The same face can blink behind its rim.
	_body_art.move_child(_layers[Part.HELMET],_body_art.get_child_count()-1)
	_body_art.move_child(_detail.stand,_layers[Part.LEGS].get_index())
	_body_art.move_child(_detail.vest,_layers[Part.SHIRT].get_index())
	for part in [Part.LEGS,Part.COAT,Part.HAT,Part.HELMET,Part.PLATE,Part.BAG,Part.RIG,Part.GAITERS]:
		_layers[part].material = _fabric(part in [Part.HELMET,Part.PLATE,Part.GAITERS])
	body_root.add_child(_upper_arm)
	_upper_arm.add_child(_arm_sprite(0, Vector2(-2, -16)))
	_upper_arm.hide()
	_edge_sheen.shader = preload("res://scripts/effects/weapon_sheen.gdshader")
	body_root.add_child(front_arm)
	front_arm.add_child(_arm_sprite(0, Vector2(-2, -16)))
	front_arm.add_child(_sleeve)
	_upper_arm.add_child(_upper_sleeve)
	_hook_arm.add_child(_hook_sleeve)
	_sleeve.material = _fabric(true,Vector2(20,14))
	for sleeve in [_sleeve,_upper_sleeve,_hook_sleeve]:
		sleeve.material = _sleeve.material
		sleeve.texture = SLEEVES
		sleeve.hframes = SLEEVES.get_width() / 20
		sleeve.centered = false
		sleeve.position = Vector2(-2,-6)
	front_arm.add_child(hand_socket)
	hand_socket.position = Vector2(12, 0)
	hand_socket.add_child(held_spr)
	var glove := Sprite2D.new()
	glove.texture = _mantle.TAILOR
	glove.hframes = 8
	glove.vframes = 6
	glove.frame = 6
	hand_socket.add_child(glove)
	held_spr.add_child(muzzle_socket)
	held_spr.add_child(_swing_handle)
	_swing_handle.draw.connect(_draw_chain_grip)
	_swing_handle.hide()
	_focus.texture = preload("res://assets/vfx/weapon_focus.png")
	_focus.hframes = 5
	_focus.vframes = 5
	_focus.z_as_relative = false
	_focus.z_index = 19
	_focus.scale = Vector2.ONE * 0.8
	_focus.hide()
	add_child(_focus)
	_set_pose(Pose.IDLE)
	_update_equipment()
	held_spr.visible = false


func _arm_sprite(frame_index: int, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = GEAR
	sprite.hframes = 2
	sprite.frame = frame_index
	sprite.centered = false
	sprite.position = at
	return sprite


func _set_pose(pose: int) -> void:
	rear_arm.frame = pose
	for part in range(_layers.size()):
		_layers[part].frame_coords = Vector2i(pose, _layers[part].frame_coords.y)
	front_arm.position = SHOULDERS[pose] + Vector2(0, 20)


func _update_equipment() -> void:
	var armor: ItemInstance = _equipment().get("armor")
	var helmet: ItemInstance = _equipment().get("helmet")
	var greaves: ItemInstance = _equipment().get("legs")
	_wear(Part.HELMET, helmet)
	var shirt := _layers[Part.SHIRT]
	shirt.hide() # The vest and cuirasses now supply their own necklines.
	shirt.frame_coords = Vector2i(shirt.frame_coords.x, SHIRT_UNDER_HELMET)
	_wear(Part.PLATE, armor)
	_wear(Part.GAITERS, greaves)
	_wear(Part.BAG, _equipment().get("bag"))
	_wear(Part.RIG, _equipment().get("rig"))
	var coat := _layers[Part.PLATE]
	for sleeve in [_sleeve,_upper_sleeve,_hook_sleeve]:
		sleeve.visible = coat.visible
		if coat.visible: sleeve.frame = coat.frame_coords.y
	_detail.equip(helmet,armor,_joint_row(Part.PLATE))
	_gait.boot_row = _joint_row(Part.GAITERS)
	_gait.sleeve = _sleeve if coat.visible else null


# Trim and motion atlases store the original bank first, then the guild rows.
func _joint_row(part: int) -> int:
	var sprite := _layers[part]
	if not sprite.visible: return -1
	var offset := 0 if sprite.texture != GUILD_WEAR[part] else int(WEAR[part].get_height() / 48)
	return offset + sprite.frame_coords.y


func _fabric(metal: bool, pixels := Vector2(40,48)) -> ShaderMaterial:
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://scripts/effects/hunter_weave.gdshader")
	fabric.set_shader_parameter("metal",0.84 if metal else 0.0)
	fabric.set_shader_parameter("highlight",Color("c6e3f3") if metal else Color("ffd29d"))
	fabric.set_shader_parameter("cell_size",pixels)
	return fabric


func _wear(part: int, item: ItemInstance) -> void:
	var piece := _layers[part]
	piece.visible = item != null
	if piece.visible:
		var def := ItemDB.get_item(item.def_id)
		var guild := def.has("guild_row")
		var row := int(def.guild_row if guild else def.get("wear_row",clampi(int(def.get("rarity",1)),1,6)-1))
		var atlas: Texture2D = GUILD_WEAR[part] if guild else WEAR[part]
		if item.def_id in ["helm_leather","arm_hunter_coat"]: atlas = REGENT
		if piece.texture != atlas:
			var pose := piece.frame_coords.x
			piece.frame = 0
			piece.texture = atlas
			piece.vframes = atlas.get_height()/48
			piece.frame_coords = Vector2i(pose,0)
			if part == Part.PLATE:
				for sleeve in [_sleeve,_upper_sleeve,_hook_sleeve]:
					sleeve.frame = 0
					sleeve.texture = GUILD_SLEEVES if guild else SLEEVES
					sleeve.hframes = sleeve.texture.get_width()/20
		var rank := item.quality if item.searched else 0
		if piece.get_meta("rank",0) != rank:
			piece.set_meta("rank",rank)
			piece.material.set_shader_parameter("grade",float(rank))
			if part==Part.PLATE: _sleeve.material.set_shader_parameter("grade",float(rank))
		if piece.frame_coords.y != row or piece.get_meta("fabric_id","") != item.def_id:
			piece.set_meta("fabric_id",item.def_id)
			if part==Part.GAITERS:
				_gait.dyes = def.get("dyes",[])
				_gait.plated = def.get("cut","")=="heavy"
			var soft: bool = def.get("cut","")=="light" or part in [Part.RIG,Part.BAG] or item.def_id in ["helm_t2_hood","arm_t1_leather","arm_t1_padded","arm_t3_spider","arm_t4_bloodcoat","legs_t1_cloth","legs_t1_leather","legs_t2_scout","legs_t3_spider","legs_t4_wind"]
			var tint := Color("ffbf7f") if soft else (Color("ffd099") if int(def.get("rarity",1))>=5 else Color("b9e6ff"))
			piece.material.set_shader_parameter("metal",0.08 if soft else 0.9)
			piece.material.set_shader_parameter("highlight",tint)
			if part == Part.PLATE:
				_sleeve.material.set_shader_parameter("metal",0.08 if soft else 0.9)
				_sleeve.material.set_shader_parameter("highlight",tint)
		piece.frame_coords = Vector2i(piece.frame_coords.x, row)


func set_held_item(def_id: String) -> void:
	if def_id == _held_id:
		return
	_held_id = def_id
	_brace_weight = 0.0
	var item := ItemDB.get_item(def_id)
	_held_tier = int(item.get("rarity",1)) if item.get("cat") == "weapon" else 0
	_held_kind = str(item.get("subtype", LEGACY_WEAPONS.get(def_id, "")))
	if item.get("cat") == "pickaxe": _held_kind = "pick"
	_follows_melee = false
	_instant_aim = Vector2.ZERO
	_windup = 0.0
	_swing = 0.0
	_recoil = 0.0
	_recoil_pitch = 0.0
	_hold_shot_pose = false
	_held_base_rot = 0.0
	_held_base_scale = Vector2.ONE
	held_spr.modulate = Color.WHITE
	_swing_handle.hide()
	held_spr.self_modulate = Color("a3ccec") if def_id == "pick_relief_iron" else Color.WHITE
	held_spr.material = null
	held_spr.vframes = 1
	held_spr.visible = false
	held_spr.texture = null
	held_spr.position = Vector2.ZERO
	held_spr.offset = Vector2.ZERO
	if def_id in SUPPLIES:
		held_spr.texture = preload("res://assets/sprites/characters/held_supplies.png")
		held_spr.hframes = SUPPLIES.size()
		held_spr.frame = SUPPLIES.find(def_id)
		held_spr.centered = false
		held_spr.offset = Vector2(-10, -22)
		held_spr.rotation = 0.0
		held_spr.scale = Vector2.ONE
		muzzle_socket.position = Vector2(12, 0)
	else:
		var kind := _held_kind
		if not kind.is_empty():
			var sheet := "res://assets/sprites/characters/held_%s.png" % kind
			if ResourceLoader.exists(sheet):
				held_spr.texture = load(sheet)
				held_spr.hframes = held_spr.texture.get_width() / 60
				held_spr.vframes = held_spr.texture.get_height() / 46
				var frame := int(item.get("held_frame", clampi(int(item.get("rarity", 1)), 1, 6) - 1))
				held_spr.frame = frame
				held_spr.centered = false
				var anchor: Array = HELD_ANCHORS.data[kind][frame]
				var grip := Vector2(anchor[0][0], anchor[0][1])
				var tip := Vector2(anchor[1][0], anchor[1][1])
				held_spr.offset = grip * -2.0
				held_spr.rotation = 0.0
				held_spr.scale = Vector2.ONE
				muzzle_socket.position = (tip - grip) * 2.0
				if kind=="flail":
					_held_base_rot = -muzzle_socket.position.angle()
					held_spr.rotation = _held_base_rot
					_swing_handle.queue_redraw()
				held_spr.visible = true
				return
		var path: String = item.get("icon", "")
		if path.is_empty() or not ResourceLoader.exists(path):
			return
		held_spr.hframes = 1
		held_spr.texture = load(path) as Texture2D
		held_spr.centered = true
		held_spr.position = Vector2(3, 0)
		held_spr.rotation_degrees = 90.0 if int(item.get("h", 1)) > int(item.get("w", 1)) else 0.0
		held_spr.scale = Vector2(0.76, 0.76)
		_held_base_rot = held_spr.rotation
		_held_base_scale = held_spr.scale
		muzzle_socket.position = held_spr.transform.affine_inverse() * Vector2(14, 0)
	held_spr.visible = true


func set_social_pose(active: bool, target := Vector2.ZERO, offer_duration := 0.0) -> void:
	_social = active
	_offer_time = offer_duration
	if active:
		_social_side = 1 if target.x >= global_position.x else -1


func set_search_pose(active: bool, chest_position := Vector2.ZERO) -> void:
	_searching = active
	if active:
		_search_side = facing if is_equal_approx(chest_position.x, global_position.x) else (1 if chest_position.x > global_position.x else -1)
		_swing = 0.0


func trigger_windup(dur: float, combo_step: int = 0, is_finisher: bool = false, style: String = "") -> void:
	_follows_melee = true
	_instant_aim = Vector2.ZERO
	_windup_max = maxf(0.025, dur)
	_windup = _windup_max
	_swing = 0.0
	_swing_step = combo_step
	_swing_finisher = is_finisher
	_swing_style = style


func cancel_swing() -> void:
	_foot_dust = 0.0
	queue_redraw()
	_follows_melee = false
	_instant_aim = Vector2.ZERO
	_windup = 0.0
	_swing = 0.0
	_swing_style = ""
	held_spr.rotation = _held_base_rot
	held_spr.scale = _held_base_scale
	held_spr.modulate = Color.WHITE
	held_spr.material = null
	_focus.hide()


func trigger_swing(combo_step: int = 0, is_finisher: bool = false, style: String = "", timed: bool = false) -> void:
	_follows_melee = timed
	_instant_aim = Vector2.ZERO
	_windup = 0.0
	_swing = 1.0
	_swing_step = combo_step
	_swing_finisher = is_finisher
	_swing_style = style
	match _held_kind:
		"dagger":
			_swing_speed = 6.2 if not is_finisher else 4.6
		"axe", "mace":
			_swing_speed = 3.5 if not is_finisher else 2.8
		"flail":
			_swing_speed = 3.8
		"spear":
			_swing_speed = 5.4 if not is_finisher else 4.2
		_:
			_swing_speed = 4.9 if not is_finisher else 3.6


## Instant skills have already made contact when their gameplay event arrives.
func trigger_strike(direction: Vector2, step: int, finisher: bool, style := "") -> void:
	trigger_swing(step, finisher, style)
	_charge_ratio = 0.0
	_instant_aim = direction
	_instant_side = int(signf(direction.x)) if absf(direction.x) > 0.05 else facing
	_swing = 0.84
	update_rig(0.0, anim_state, facing, direction.angle(), false, false)


## Sample the gameplay clock. The first damaging frame already shows the weapon crossing its target.
func sync_melee_pose(phase: int, remaining: float, attack: Dictionary) -> bool:
	if not _follows_melee:
		return false
	match phase:
		PlayerSide.MeleePhase.WINDUP:
			_windup = remaining
		PlayerSide.MeleePhase.ACTIVE:
			_swing = lerpf(0.44, 0.84, clampf(remaining / attack.active, 0.0, 1.0))
		PlayerSide.MeleePhase.RECOVERY:
			_swing = 0.44 * clampf(remaining / attack.recovery, 0.0, 1.0)
		_:
			cancel_swing()
	return _follows_melee


func set_combat_stance(charge_ratio: float, guard_active: bool = false, spin_angle: float = 0.0, chain_out := false, parry_progress := -1.0) -> void:
	_charge_ratio = clampf(charge_ratio, 0.0, 1.35)
	_guard_stance = guard_active
	_parry_progress = parry_progress
	_spin_angle = spin_angle
	if _held_kind == "flail" and held_spr.vframes == 2:
		held_spr.frame_coords = Vector2i(held_spr.frame_coords.x, 1 if chain_out else 0)
		# The alternate cells contain a second ball at a different scale. During a
		# live swing, draw only this grip and let PlayerSide own the moving chain.
		held_spr.self_modulate.a = 0.0 if chain_out else 1.0
		_swing_handle.visible = chain_out


func _draw_chain_grip() -> void:
	var end := muzzle_socket.position
	var axis := end.normalized()
	var normal := axis.orthogonal()
	_swing_handle.draw_line(-axis*4,end,Color("#1b1821"),4)
	_swing_handle.draw_line(-axis*3,end,Color("#945837"),2)
	_swing_handle.draw_line(normal,end+normal,Color("#d09961"),1)
	_swing_handle.draw_circle(end,2.5,Color("#443140"))
	_swing_handle.draw_circle(end,1.5,Color("#d7ac70"))


func trigger_hurt() -> void:
	_hurt_time = 0.14


func trigger_recoil() -> void:
	match _held_kind:
		"shortbow", "longbow":
			_recoil = -3.0
			_recoil_pitch = -0.09
			held_spr.frame_coords = Vector2i(held_spr.frame_coords.x, 1)
		"handcannon":
			_recoil = -7.5
			_recoil_pitch = -0.52
		"matchlock":
			_recoil = -5.8
			_recoil_pitch = -0.26
		_:
			_recoil = -4.8
			_recoil_pitch = -0.12


func get_muzzle_global_pos() -> Vector2:
	return muzzle_socket.global_position


func grip_hook(active: bool, anchor: Vector2) -> void:
	_hook_arm.visible = active and not _searching and not _social
	rear_arm.visible = not _motion.visible and not _hook_arm.visible and not (_gait.visible and _gait.swing_arm)
	if _gait.visible and _hook_arm.visible: _gait.swing_arm = false
	_motion.hooked = _hook_arm.visible and _motion.visible
	if _motion.visible:
		for sprite in _hook_arm.get_children(): sprite.hide()
		if _hook_arm.visible:
			_hook_arm.position = body_root.to_local(_body_art.to_global(_shoulder+Vector2(3,1)))
			_hook_arm.rotation = _hook_arm.position.angle_to_point(body_root.to_local(anchor))
			_motion.hook_target = _motion.to_local(hook_grip())
		_motion.rear.queue_redraw()
	elif _hook_arm.visible:
		_hook_arm.position = body_root.to_local(_body_art.to_global(_shoulder + Vector2(-5, 1)))
		_hook_arm.rotation = _hook_arm.position.angle_to_point(body_root.to_local(anchor))


func hook_grip() -> Vector2:
	return _hook_arm.to_global(Vector2(16 if _motion.visible else 12,0))


func get_lamp_origin(holding_torch: bool) -> Vector2:
	if holding_torch:
		# The flame is centred on texel (11, 7) of the 40 × 34 torch frame.
		return held_spr.to_global(held_spr.offset + Vector2(11, 7))
	var helmet := _layers[Part.HELMET]
	if headlamp_strength() > 0.0:
		# The helmet atlas translates every pose by the same amount as its shoulder anchor.
		var pose_offset: Vector2 = SHOULDERS[helmet.frame_coords.x] - SHOULDERS[Pose.IDLE]
		return helmet.to_global(HEADLAMP_LENS + pose_offset)
	return _body_art.to_global(Vector2(0, -19))


func headlamp_strength() -> float:
	var helmet: ItemInstance = _equipment().get("helmet")
	if helmet == null or helmet.durability<=0 or helmet.def_id not in HEADLAMP_HELMETS: return 0.0
	return float(ItemDB.get_item(helmet.def_id).get("light_bonus", 0.0))


func headlamp_direction() -> Vector2:
	return (_body_art.to_global(Vector2.RIGHT) - _body_art.global_position).normalized()


func aim_muzzle_at(target: Vector2) -> Vector2:
	var delta_x := target.x - global_position.x
	if absf(delta_x) > 3.0:
		facing = 1 if delta_x > 0.0 else -1
	var facing_basis := Transform2D(Vector2(facing,0),Vector2.DOWN,Vector2.ZERO)
	if _motion.visible:
		# Solve in floor coordinates even on a jump. Aerial poses already
		# carry a torso translation, which must not be added to the grip twice.
		_motion.transform = facing_basis
		body_root.transform = facing_basis
		if signf(_body_art.transform.determinant())!=facing:
			_body_art.transform = _body_art.transform.scaled_local(Vector2(-1,1))
		var angle := (body_root.to_local(target)-Vector2(3,-23)).angle()
		_carry_motion(_motion.running,angle,false)
	else:
		body_root.scale = Vector2(float(facing),1.)
		_body_art.scale = body_root.scale
	front_arm.rotation = front_arm.position.angle_to_point(body_root.to_local(target))
	if _motion.visible: _sync_motion_hands()
	return get_muzzle_global_pos()


func pose_ranged_shot(target: Vector2, recoil: bool) -> Vector2:
	aim_muzzle_at(target)
	# Aim the barrel line through the cursor even when the muzzle sits above the grip.
	var to_target := body_root.to_local(target) - front_arm.position
	var bore_angle := held_spr.rotation
	var port := front_arm.to_local(get_muzzle_global_pos()).rotated(-bore_angle)
	if to_target.length_squared() > port.length_squared():
		front_arm.rotation -= bore_angle + asin(port.y / to_target.length())
	if _upper_arm.visible: _upper_arm.rotation = front_arm.rotation
	if recoil: trigger_recoil()
	_hold_shot_pose = true
	if _motion.visible: _sync_motion_hands()
	_focus.hide()
	return get_muzzle_global_pos()


func _aim_local(world_angle: float) -> float:
	return atan2(sin(world_angle), cos(world_angle) * facing)


func update_equipment_preview(delta: float) -> void:
	# Rest the near arm by the seam. Keep bulky items behind the coat, with
	# the wrist pivot intact. Combat aim and the release socket are untouched.
	held_spr.z_index = 0 if _held_kind in ["blade","sword","dagger"] else -1
	_paper_doll = true
	update_rig(delta, AnimState.IDLE, 1, 0.0, false, false)
	_paper_doll = false
	front_arm.position += Vector2(-3,0)
	front_arm.rotation = 1.06
	held_spr.rotation = _held_base_rot - front_arm.rotation
	if _held_kind != "shield": held_spr.rotation += 0.20
	if _detail.armor == "arm_hunter_coat":
		# The fitting room keeps its own wrist pose but uses the same fitted sleeve.
		front_arm.get_child(0).hide()
		_sleeve.hide()
		rear_arm.hide()
		_motion.show()
		_motion.transform = Transform2D.IDENTITY
		_motion.tailored = true
		_motion.hooked = false
		_motion.grip = ""
		_motion.sleeve = null
		_motion.setup(0.,false,0.)
		_sync_motion_hands()


func adapt_to_torchlight(light: Color, separate := false) -> void:
	if rear_arm.material == null:
		rear_arm.material = CAVE_ACTOR_MATERIAL
		for layer in _layers:
			if layer.material == null: layer.material = CAVE_ACTOR_MATERIAL
	# In a dark mine only the hunter retains a cool silhouette. This tint
	# never enters the terrain lightmap or the enemy's perception sample.
	var value := maxf(light.r,maxf(light.g,light.b))
	var tint: Color
	if separate:
		var key := smoothstep(.02,.80,value)
		var cloth := Color(.63,.69,.82).lerp(Color.WHITE,key)
		var incident := Color(light.r,light.g,light.b).lerp(Color.WHITE,.76)
		tint = cloth.lerp(incident,key*.8)
	else:
		var low_light := smoothstep(.06,.22,value)*(1.-smoothstep(.48,.92,value))
		var fill := 1.+.66*low_light
		var warmth := smoothstep(.10,.50,light.r-light.b)
		tint = Color(fill*(1.+.10*warmth),fill,fill*(1.-.12*warmth))
	_focus.z_index = 21 if separate else 19
	_cut_art.modulate = tint if separate else Color.WHITE
	_body_art.modulate = tint
	body_root.modulate = tint
	_motion.modulate = tint


func _advance_gait(delta: float, running: bool, distance: float, side: int) -> void:
	_pace = move_toward(_pace, float(running), delta * 12.0)
	if not running or delta<=0.0: return
	# Character previews have no physics body. In play, use signed post-collision travel.
	var pixels := delta * 144.0 if is_nan(distance) else distance * side
	var previous := _stride
	_stride = fposmod(_stride + pixels * 4.0 / STRIDE_PIXELS, 4.0)
	if not is_nan(distance) and int(previous / 2) != int(_stride / 2): footfall.emit()


func _dress_pose(pose: int, walking: bool, delta: float) -> void:
	_set_pose(pose)
	_update_equipment()
	var anchor: Vector2 = SHOULDERS[pose] + Vector2(0, 20)
	var casual := (pose >= Pose.STEP_A and pose <= Pose.STEP_D) or pose in [Pose.IDLE, Pose.BREATH]
	var target := anchor
	if walking and casual:
		# Yield on contact, crest in the passing position. Keep the face level.
		target = Vector2(_pace, -4.0 + _pace * (.65 + 1.25*cos(_stride * PI)))
	elif walking:
		target.y -= _pace * (1.2 - 0.5*cos(_stride * PI))
	# Keep leather boots planted. A fitted collar carries the shoulders above the belt.
	if casual:
		target.y -= 2. if _detail.armor in ["","arm_hunter_coat"] else 1.
	# All painted layers and the grip share one shoulder, including transitions into a strike.
	_shoulder = _shoulder.move_toward(target, 190.0 * delta) if delta > 0 and anim_state in [AnimState.RUN,AnimState.IDLE] else target
	var offset := _shoulder - anchor
	for i in _layers.size():
		if i != Part.LEGS and i != Part.GAITERS:
			_layers[i].position = Vector2(-20,-28) + offset
	rear_arm.position = Vector2(-20,-28) + offset
	front_arm.position = body_root.to_local(_body_art.to_global(_shoulder))
	_gait.visible = walking
	_layers[Part.LEGS].visible = not walking and _gait.boot_row < 0
	rear_arm.visible = not _hook_arm.visible and not (walking and casual)
	var boots := _layers[Part.GAITERS]
	_detail.stand.visible = not walking and casual and _gait.boot_row in [0,6]
	if _detail.stand.visible:
		_layers[Part.LEGS].hide()
		boots.hide()
		_detail.stand.position = Vector2(0,20)
		_detail.stand.frame = 7 if _gait.boot_row == 0 else 15
	if not walking: return
	var row := boots.frame_coords.y if boots.visible else -1
	_gait.modulate = boots.modulate if boots.visible else Color.WHITE
	boots.hide()
	_gait.position = Vector2(-_body_art.position.x * facing, -_body_art.position.y)
	var pivot := _shoulder - _gait.position
	var waist := Vector2(pivot.x * 0.50, pivot.y + 8.0)
	_gait.drive(_stride * 0.25, _pace, row, waist, pivot, casual and not _hook_arm.visible)


func update_rig(delta: float, state: int, side: int, world_angle: float, reloading: bool, hurt_flash: bool, ground_dx := NAN) -> void:
	# Keep only the firing hand on the flash for its first frame. Legs never lose a tick.
	var release := _hold_shot_pose
	var released_arm := front_arm.global_transform
	var released_weapon := held_spr.transform
	_hold_shot_pose = false
	# Short drops should not trigger a heavy landing. Attack and roll poses take priority.
	if state == AnimState.FALL:
		_airborne_time += delta
	else:
		if anim_state == AnimState.FALL and _airborne_time > 0.09:
			_landing = 0.13
		_airborne_time = 0
	_landing = maxf(0.0,_landing-delta)
	if state == AnimState.RUN and not (_social or _searching):
		_run_hold_t = 0.06
	elif state != AnimState.IDLE or _swing > 0.0 or _windup > 0.0:
		_run_hold_t = 0.0
	else:
		_run_hold_t = maxf(0.0, _run_hold_t - delta)
	_brace_weight = move_toward(_brace_weight,float(_guard_stance),delta*15.0)
	_advance_gait(delta, state == AnimState.RUN and not (_social or _searching), ground_dx, side)
	anim_state = state
	if _swing > 0.0 and not _instant_aim.is_zero_approx():
		world_angle = _instant_aim.angle()
		side = _instant_side
	if _link_time>.08 and _swing==0 and _windup==0 and state==AnimState.IDLE and _held_kind=="sword" and not _social:
		side = _link_side
	facing = _social_side if _social else (_search_side if _searching else side)
	_hurt_time = maxf(0, _hurt_time - delta)
	_offer_time = maxf(0.0, _offer_time - delta)
	aim_angle = world_angle
	_time += delta
	if not _follows_melee:
		_windup = maxf(0.0, _windup - delta)
		_swing = maxf(0.0, _swing - delta * _swing_speed)
	_recoil = move_toward(_recoil, 0.0, 28.0 * delta)
	_recoil_pitch = move_toward(_recoil_pitch, 0.0, 2.4 * delta)
	var pose := Pose.IDLE
	var body_lean := 0.0
	var body_y := -20.0
	var body_squash := Vector2.ONE
	var weapon_rot := _held_base_rot
	var weapon_scale := _held_base_scale
	var weapon_tint := Color.WHITE
	var keep_aim := false

	if _searching:
		pose = Pose.KNEEL
	elif state == AnimState.ROLL:
		pose = Pose.TUCK
		_roll_time += delta
		body_y = -17.0
		body_lean = (_roll_time * TAU / 0.30) * facing
	elif _hurt_time > 0.0 or state == AnimState.HURT:
		pose = Pose.FLINCH
	elif state == AnimState.TOW:
		pose = Pose.LUNGE
		body_lean = 0.22 * facing
		keep_aim = true
	elif state == AnimState.HANG:
		pose = Pose.HANG
		body_y = -14.0
		body_lean = -0.12 * facing
		keep_aim = true
	elif state == AnimState.HAUL:
		pose = Pose.KNEEL
		body_lean = -0.21 * facing
		keep_aim = true
	elif state in [AnimState.HOVER, AnimState.GLIDE]:
		pose = Pose.LIFT if state == AnimState.HOVER else Pose.AIR_AIM
		body_lean = -0.10 * facing
		keep_aim = true
	elif _landing > 0.0 and state in [AnimState.RUN,AnimState.IDLE]:
		pose = Pose.SINK if _landing > 0.065 else Pose.BRACE
		body_lean = 0.13 * facing * _landing / 0.13
	elif state == AnimState.RUN:
		pose = Pose.STEP_A # The feet and free arm cycle separately. Keep all torso layers registered.
	elif state == AnimState.JUMP:
		pose = Pose.RISE
	elif state == AnimState.FALL:
		pose = Pose.FALL
	elif int(_time * 1.6) % 2 != 0:
		pose = Pose.BREATH
	if state != AnimState.ROLL:
		_roll_time = 0.0

	var angle := _aim_local(world_angle)
	var reach := _recoil
	angle += _recoil_pitch
	if absf(_recoil_pitch) > 0.04 and state != AnimState.ROLL:
		body_lean += _recoil_pitch * 0.28 * float(facing)

	_offer_blend = lerpf(_offer_blend,float(_offer_time>0.0),1.0-exp(-delta*16))
	if _social:
		angle = lerpf(1.1,-0.12,_offer_blend) + sin(_time*3.2)*0.04
		reach += 2.0*_offer_blend
	elif _searching:
		angle = 0.41 + sin(_time*8.1)*0.19
		reach += 1.6 + 1.6*cos(_time*8.1)
	elif state in [AnimState.DROP_HEAVY, AnimState.DROP_SPEAR, AnimState.DROP_CHAIN] and (_instant_aim.is_zero_approx() or _swing <= 0.0):
		pose = Pose.DIVE
		if state == AnimState.DROP_CHAIN:
			pose = Pose.LIFT
			angle = _aim_local(_spin_angle)
			reach += 5.0
		else:
			body_lean = (0.42 if state == AnimState.DROP_SPEAR else 0.22) * facing
			keep_aim = true
			reach += 12.0
	elif reloading:
		angle = 0.72 + sin(_time * 14.0) * 0.14
		weapon_rot += sin(_time * 18.0) * 0.18
	elif _windup > 0.0:
		var coil := 1.0 - (_windup / maxf(0.025, _windup_max))
		var rev_step: bool = (_swing_step % 2 == 1) and not _swing_finisher
		match _held_kind:
			"spear":
				reach -= 5.0 + coil * 6.5
				body_lean = -0.10 * coil * float(facing)
				if state == AnimState.IDLE: pose = Pose.STEP_D
			"dagger":
				if rev_step:
					angle += 0.65 + coil * 0.45
					weapon_scale.y = -_held_base_scale.y
				else:
					reach -= 4.0 + coil * 4.5
					angle -= 0.25 * coil
				body_lean = 0.08 * coil * float(facing)
			"axe", "mace":
				angle -= 1.15 + coil * (0.95 if _swing_finisher else 0.72)
				weapon_rot -= 0.35 * coil
				body_lean = -(0.16 + 0.08 * coil) * float(facing)
				body_y = -20.5
				if state == AnimState.IDLE: pose = Pose.RISE
			"flail":
				var dir_f: float = 1.0 if not rev_step else -1.0
				angle -= dir_f * (1.05 + coil * 0.70)
				body_lean = -0.14 * dir_f * coil * float(facing)
			"shield":
				reach -= 4.5 * coil
				body_y = -18.5
				if state == AnimState.IDLE: pose = Pose.KNEEL
			_:
				if _swing_style == "iaido":
					angle = PI + 0.12
					reach -= 5.0
					body_y = -17.5
					body_lean = 0.14 * float(facing)
					if state == AnimState.IDLE: pose = Pose.KNEEL
				elif rev_step:
					# 第二段反手下潜撩斩蓄势：压低刀身、翻转刀刃！
					angle += 0.75 + coil * 0.52
					weapon_scale.y = -_held_base_scale.y
					weapon_rot += 0.24 * coil
					body_y = -18.8
					body_lean = 0.08 * coil * float(facing)
				else:
					# 第一段 / 终结重斩高举蓄势：扬臂侧身拉满弓背！
					angle -= (0.88 if not _swing_finisher else 1.32) + coil * 0.58
					weapon_rot -= 0.32 * coil
					body_lean = -(0.12 if not _swing_finisher else 0.20) * coil * float(facing)
					if state == AnimState.IDLE: pose = Pose.STEP_D
		match _swing_style:
			"rise_cut":
				pose = Pose.LIFT
				angle = _aim_local(world_angle) + 1.28
				body_lean = 0.12 * facing
			"air_stab", "sky_thrust":
				pose = Pose.LIFT
				reach = -6.0
			"loft_cleave":
				pose = Pose.LIFT
				angle = -1.62 - 0.28 * coil
			"landing_draw":
				pose = Pose.KNEEL
				angle = PI + 0.12
				reach = -5.0
	elif _swing > 0.0:
		var t: float = 1.0 - _swing
		var whip: float = ease(clampf(t / 0.56, 0.0, 1.0), 0.32)
		var settle: float = clampf((t - 0.68) / 0.32, 0.0, 1.0)
		var punch: float = sin(clampf(t / 0.45, 0.0, 1.0) * PI)
		# A timed swing first connects at t=.16. Instant skills enter on that same key.
		var contact := clampf((t - 0.16) / 0.40, 0.0, 1.0)
		if _swing_style == "rise_cut":
			pose = Pose.LIFT
			angle -= 1.28 * contact * (1.0 - settle)
			body_lean = -0.19 * facing
			keep_aim = true
			reach += 9.0 * (1.0 - settle)
		elif _swing_style in ["sky_thrust", "air_stab", "hook_thrust", "rush_thrust"]:
			pose = Pose.LIFT if _swing_style == "air_stab" else Pose.LUNGE
			body_lean = (0.10 if _swing_style == "air_stab" else 0.32) * facing
			reach += (10.0 if _swing_style == "air_stab" else 16.0) * (1.0 - settle)
			keep_aim = true
		elif _swing_style in ["loft_cleave", "hook_crush", "hook_cut"]:
			pose = Pose.DIVE if _swing_style != "hook_cut" else Pose.LUNGE
			angle += (1.0 - settle) * contact * 1.12
			body_lean = 0.25 * facing
			reach += 10.0 * (1.0 - settle)
			keep_aim = true
		elif _swing_style == "hook_bash":
			pose = Pose.LUNGE
			body_lean = 0.32 * facing
			reach += 12.0 * (1.0 - settle)
			keep_aim = true
		elif _swing_style == "hook_sweep":
			pose = Pose.LUNGE
			angle += contact * TAU
			reach += 4.0
		elif _swing_style == "landing_draw":
			pose = Pose.KNEEL if contact < 0.6 else Pose.STEP_A
			reach += 15.0 * (1.0 - settle)
			keep_aim = true
		elif _swing_style == "plunge_land":
			pose = Pose.KNEEL if settle < 0.5 else Pose.STEP_A
			angle = 0.85 * (1.0 - settle)
			body_y = -18.0
		elif _swing_style == "rebound":
			pose = Pose.LIFT
			angle = 1.45
		elif _swing_style in ["sidestep", "retreat_shot"]:
			pose = Pose.LIFT if _swing_style == "sidestep" else Pose.AIR_AIM
			body_lean = -0.36 * facing * (1.0 - settle)
			angle += 0.65 * (1.0 - settle) if _swing_style == "sidestep" else 0.0
			keep_aim = true
		elif _swing_style in ["release_flip", "rocket", "cushion", "momentum_shot", "air_snipe"]:
			var flight := clampf((t - 0.16) / 0.84, 0.0, 1.0)
			pose = Pose.LUNGE if _swing_style == "momentum_shot" else Pose.LIFT
			if _swing_style == "release_flip":
				pose = Pose.DIVE if flight < 0.7 else Pose.AIR_AIM
				body_lean = -TAU * flight * facing
			elif _swing_style in ["cushion", "air_snipe"]:
				pose = Pose.AIR_AIM
				body_lean = (-0.35 if _swing_style == "cushion" else -0.12) * (1.0 - flight) * facing
			else:
				body_lean = 0.22 * (1.0 - flight) * facing
			keep_aim = true
		elif _swing_style == "pogo":
			# 空中下劈：收腿俯冲，兵刃在脚底拉出半月下斩！
			pose = Pose.FALL
			angle = lerpf(0.65, 2.35, whip)
			reach += 7.0 * punch
			weapon_rot += 0.25
			body_lean = 0.16 * float(facing) * (1.0 - settle)
		elif _swing_style == "thrust":
			if state == AnimState.IDLE: pose = Pose.STEP_A
			reach += 17.0 * punch
			angle -= 0.10 * punch
			body_lean = 0.15 * punch * float(facing)
		elif _swing_style == "kick":
			# 战斧右键破防重踢：兵刃后甩、上身后仰蹬腿猛踹！
			pose = Pose.KICK if settle < 0.7 else Pose.STEP_A
			angle = -1.35 * (1.0 - settle)
			reach -= 4.0 * (1.0 - settle)
			body_lean = -0.22 * float(facing) * (1.0 - settle)
			body_squash = Vector2(1.08, 0.94) if t < 0.35 else Vector2.ONE
		elif _swing_style == "buttstroke":
			# 火绳枪刺刀/枪托猛砸
			if state == AnimState.IDLE: pose = Pose.STEP_A
			angle += lerpf(-1.05, 0.78, whip) * (1.0 - settle)
			reach += 11.0 * punch
			body_lean = 0.20 * float(facing) * (1.0 - settle)
		else:
			match _held_kind:
				"spear":
					if _swing_style == "uppercut":
						if state == AnimState.IDLE: pose = Pose.RISE
						angle += lerpf(1.18, -1.42, whip) * (1.0 - settle)
						reach += 11.0 * punch
						weapon_rot -= 0.25 * (1.0 - settle)
						body_lean = -0.14 * float(facing) * (1.0 - settle)
					else:
						# 直线贯刺：在 t=0 首帧即向前猛探 +15px（兼容枪尖判定测试），中段深刺 +18~23px！
						var ext: float = sin(minf(1.0, t * 1.35 + 0.35) * PI) * (1.0 - settle * 0.8)
						var max_ext: float = 23.0 if _swing_finisher else (18.5 if _swing_step == 1 else 16.5)
						reach += max_ext * ext
						if _swing_step == 1 and t > 0.02:
							angle -= 0.12 * punch
						if state == AnimState.IDLE and t > 0.02:
							pose = Pose.STEP_A
						body_lean = (0.18 if _swing_finisher else 0.11) * float(facing) * ext
						weapon_scale.x = _held_base_scale.x * (1.0 + 0.12 * punch)
				"dagger":
					if _swing_finisher or _swing_style == "spin":
						# 第四段终结：360° 刺客旋身双牙环斩！
						body_lean = t * TAU * float(facing)
						angle += lerpf(-1.6, 1.5, whip) * (1.0 - settle)
						reach += 11.0 * punch
						weapon_scale *= (1.0 + 0.16 * punch)
					elif _swing_step % 2 == 1:
						# 第二段：反握上撩割喉！
						weapon_scale.y = -_held_base_scale.y
						angle += lerpf(1.05, -1.05, whip) * (1.0 - settle)
						reach += 9.0 * punch
						if state == AnimState.IDLE: pose = Pose.STEP_C
					else:
						# 第一 / 三段：极速错位突刺！
						var stab_ext: float = sin(minf(1.0, t * 1.4 + 0.32) * PI) * (1.0 - settle * 0.8)
						reach += (11.5 if _swing_step == 0 else 13.5) * stab_ext
						angle += (-0.12 if _swing_step == 0 else 0.14) * stab_ext
						body_lean = 0.14 * float(facing) * stab_ext
						if state == AnimState.IDLE: pose = Pose.STEP_A
				"axe", "mace":
					if _swing_finisher or _swing_style == "slam":
						# 重武器终结技：双手过顶断头裂地重砸！
						var sw_h: float = lerpf(-2.15, 1.28, whip)
						angle += lerpf(sw_h, 0.0, settle)
						weapon_rot += lerpf(-0.35, 0.48, whip) * (1.0 - settle)
						reach += 11.0 * punch
						weapon_scale *= (1.0 + 0.18 * punch)
						body_lean = lerpf(-0.15, 0.28, whip) * float(facing) * (1.0 - settle)
						if whip > 0.65 and settle < 0.6 and state == AnimState.IDLE:
							pose = Pose.KNEEL
							body_y = -18.0
						elif state == AnimState.IDLE:
							pose = Pose.STEP_A
						body_squash = Vector2(1.10, 0.91) if (whip > 0.6 and t < 0.62) else Vector2.ONE
					else:
						# 第一段：沉重斜劈大开大合
						var sw1: float = lerpf(-1.58, 1.08, whip)
						angle += lerpf(sw1, 0.0, settle)
						weapon_rot += lerpf(-0.25, 0.38, whip) * (1.0 - settle)
						reach += 8.5 * punch
						weapon_scale *= (1.0 + 0.12 * punch)
						body_lean = 0.20 * float(facing) * (1.0 - settle)
						if state == AnimState.IDLE: pose = Pose.STEP_A
				"flail":
					var dir_fl: float = -1.0 if (_swing_step % 2 == 1) else 1.0
					angle += lerpf(-1.65 * dir_fl, 1.25 * dir_fl, whip) * (1.0 - settle)
					reach += 10.0 * punch
					body_lean = 0.18 * float(facing) * (1.0 - settle)
					if state == AnimState.IDLE: pose = Pose.STEP_A
				"shield":
					if _swing_finisher:
						angle += lerpf(0.62, -0.68, whip) * (1.0 - settle)
						reach += 14.5 * punch
						if state == AnimState.IDLE: pose = Pose.RISE
					else:
						reach += 12.5 * sin(minf(1.0, t * 1.4 + 0.30) * PI) * (1.0 - settle)
						if state == AnimState.IDLE: pose = Pose.STEP_A
					weapon_scale *= (1.0 + 0.14 * punch)
					body_lean = 0.22 * float(facing) * (1.0 - settle)
				_:
					# 剑 / 刀 / 矿镐：三段式截然不同的正劈 -> 反手撩斩 -> 踏步横扫大终结 / 居合拔刀！
					if _swing_style == "iaido":
						if state == AnimState.IDLE: pose = Pose.KNEEL
						body_y = -17.5
						angle += lerpf(0.14, -0.72, contact) * (1.0 - settle)
						weapon_scale.y = -_held_base_scale.y
						weapon_scale.x = _held_base_scale.x * (1.0 + 0.22 * punch)
						reach += 14.0 * punch
						body_lean = 0.25 * float(facing) * (1.0 - settle)
					elif _swing_finisher:
						if state == AnimState.IDLE: pose = Pose.STEP_A
						var sw_fin: float = lerpf(-1.72, 1.28, whip)
						angle += lerpf(sw_fin, 0.0, settle)
						weapon_rot += lerpf(-0.35, 0.45, whip) * (1.0 - settle)
						reach += 12.5 * punch
						weapon_scale *= (1.0 + 0.18 * punch)
						body_lean = 0.29 * float(facing) * (1.0 - settle)
						body_squash = Vector2(1.09, 0.92) if punch > 0.45 else Vector2.ONE
					elif _swing_step % 2 == 1:
						# 第二段：反刃下潜上撩斩！（翻转刀锋，从下往上挑劈）
						if state == AnimState.IDLE: pose = Pose.STEP_C
						weapon_scale.y = -_held_base_scale.y
						var sw_up: float = lerpf(1.22, -1.20, whip)
						angle += lerpf(sw_up, 0.0, settle)
						weapon_rot += lerpf(0.28, -0.36, whip) * (1.0 - settle)
						reach += 8.5 * punch
						body_lean = 0.18 * float(facing) * (1.0 - settle)
						body_squash = Vector2(1.05, 0.96) if punch > 0.55 else Vector2.ONE
					else:
						# 第一段：干脆利落的劈斩（从高举穿过准星劈至下方收刀位）
						if state == AnimState.IDLE: pose = Pose.STEP_A
						var sw_dn: float = lerpf(-1.32, 0.98, whip)
						angle += lerpf(sw_dn, 0.0, settle)
						weapon_rot += lerpf(-0.28, 0.34, whip) * (1.0 - settle)
						reach += 7.5 * punch
						body_lean = 0.23 * float(facing) * (1.0 - settle)
						body_squash = Vector2(1.06, 0.95) if punch > 0.50 else Vector2.ONE
	elif _charge_ratio > 0.04 or _guard_stance:
		# 按住左键蓄力 / 旋风链轮 / 举盾推进的持续动作演出！
		var cr: float = clampf(_charge_ratio, 0.0, 1.0)
		var tremble: float = sin(_time * 48.0) * 0.045 if cr >= 0.98 else 0.0
		if cr >= 0.98:
			var pulse: float = 1.15 + 0.25 * sin(_time * 18.0)
			weapon_tint = Color(pulse, pulse * 0.96, 0.82, 1.0)
		if _guard_stance or _held_kind == "shield":
			if state == AnimState.IDLE: pose = Pose.KNEEL
			body_y = -18.5
			if _held_kind == "shield":
				angle = lerp_angle(angle, 0.0, 0.75)
				reach += 5.5
			else:
				# Brace the blade or haft diagonally across the hunter's shoulder.
				angle = lerp_angle(angle, -0.93, 0.90)
				reach += 2.0
			body_lean = 0.10 * float(facing)
		elif _held_kind == "flail":
			angle = _aim_local(_spin_angle)
			reach += 6.0
			body_lean = sin(_spin_angle) * 0.12 * float(facing)
		elif _held_kind == "blade":
			# 太刀/马刀居合纳刀蹲伏蓄力姿！
			if state == AnimState.IDLE: pose = Pose.KNEEL
			body_y = -17.5
			angle = PI + lerpf(0.04, 0.19, cr) + tremble
			reach -= 6.0 * cr
			body_lean = 0.16 * cr * float(facing)
		elif _held_kind in ["axe", "mace"]:
			# 巨斧/重锤双手高举过顶蓄力震颤！
			angle -= (0.95 + 1.05 * cr) + tremble
			weapon_rot -= 0.35 * cr
			body_lean = -0.20 * cr * float(facing)
			if state == AnimState.IDLE: pose = Pose.RISE
		elif _held_kind in ["spear", "sword", "dagger"]:
			# 枪/剑/匕沉身收臂蓄刺姿！
			if state == AnimState.IDLE: pose = Pose.STEP_D
			body_y = -18.8
			reach -= (7.5 if _held_kind == "spear" else 5.5) * cr
			angle += tremble
			body_lean = -0.10 * cr * float(facing)
		elif _held_kind in ["longbow", "shortbow", "matchlock"]:
			# 拉弓满弦 / 屏息端枪瞄准蓄力！
			reach -= 3.5 * cr
			angle += tremble * 0.5
			body_lean = -0.06 * cr * float(facing)
	elif _held_id == "item_torch":
		# A lit torch stays in front of the brim while looking up or down.
		angle = clampf(angle, -0.18, 0.42)
		reach += 2.0
		weapon_rot = 0.60 - angle

	# The boots, far arm and coat share the same weight transfer as the weapon clock.
	if _foot_dust > 0.0:
		_foot_dust = 0.0
		queue_redraw()
	var travel := 0.0
	var grounded := state in [AnimState.IDLE, AnimState.RUN] and _hurt_time <= 0.0
	if grounded and not (_searching or _social or reloading):
		var heavy := _held_kind in ["axe", "mace"]
		if (_windup > 0.0 or _swing > 0.0) and _swing_style in ["", "thrust", "buttstroke", "spin"]:
			if _windup > 0.0:
				pose = Pose.OVERHEAD if heavy else Pose.LOAD
				travel = -2.0 * (1.0 - _windup / _windup_max)
			elif _swing >= 0.44:
				pose = Pose.DRIVE
				if _held_kind == "dagger":
					pose = Pose.PIVOT if _swing_finisher else Pose.LOW_DRIVE
				elif _held_kind in ["blade", "sword"] and _swing_step % 2 == 1 and not _swing_finisher:
					pose = Pose.PIVOT
				travel = 3.0 if heavy or _swing_finisher else 2.0
			elif _swing > 0.08:
				pose = Pose.FOLLOW
				travel = 2.0 * _swing / 0.44
			elif state == AnimState.IDLE:
				pose = Pose.IDLE
		elif _swing <= 0.0 and _windup <= 0.0:
			if _recoil < -0.4:
				pose = Pose.BRACE
				travel = maxf(-3.0, _recoil * 0.5)
			elif _charge_ratio > 0.1 and not _guard_stance:
				if heavy: pose = Pose.OVERHEAD
				elif _held_kind in ["spear", "sword", "dagger"]: pose = Pose.LOAD
				elif _held_kind in ["shortbow", "longbow", "matchlock"]: pose = Pose.BRACE
		if _swing_finisher and _swing_style in ["", "slam", "iaido", "thrust"]:
			if _windup > 0.0 and _windup / _windup_max < 0.75:
				pose = Pose.WIND_BACK
				travel = -3.0
			elif _swing >= 0.44:
				pose = Pose.SINK if heavy else Pose.STAMP
				travel = 4.0

		# Transfer weight onto the lead foot, then recoil a little before standing.
		# Use the swing clock so a frozen hit cannot advance the clothes or footwork.
		if _swing_style in ["","slam","thrust"] and _held_kind in ["sword","blade","axe","mace","spear","dagger"]:
			var weight := 1.38 if heavy or _swing_finisher else 1.0
			var rising := _swing_step%2 == 1 and not _swing_finisher and _held_kind in ["blade","sword"]
			if _windup > 0:
				var load_ratio := smoothstep(0,1,1.0-_windup/_windup_max)
				travel -= load_ratio*weight
				if rising: body_y += 2.0*load_ratio
			elif _swing > 0:
				var drive := clampf((0.84-_swing)/0.40,0,1)
				var back := clampf((0.44-_swing)/0.44,0,1)
				var stride := 4.0+1.6*smoothstep(0,.65,drive)
				travel = weight*(stride*(1.0-smoothstep(0,.86,back))-1.1*sin(back*PI))
				if rising and drive > 0.54 and back < 0.12: pose = Pose.LIFT
				elif heavy and drive > 0.68 and back < 0.21: pose = Pose.SINK
				elif back > 0.55 and back < 0.83: pose = Pose.BRACE
				if heavy or _swing_finisher:
					_foot_dust = clampf((0.84-_swing)/0.68,0,1)
					queue_redraw()
	# Tilt around the boot line. The pose still owns the grip, aiming and hit frames.
	var weight_shift := 0.0
	if grounded and _landing<=0 and _windup<=0 and _swing<=0 and not (reloading or _guard_stance or _charge_ratio>0):
		if _searching:
			weight_shift = 0.055 + sin(_time*8.1)*0.024
		elif _social:
			weight_shift = 0.052*_offer_blend+0.014*sin(_time*3)
		else:
			weight_shift = _pace*(.065-.019*cos(_stride*PI)) + (1.0-_pace)*.013*sin(_time*2.6)
		weight_shift *= facing
		body_lean += weight_shift
		travel += weight_shift*facing*20.0
		if not (_searching or _social): keep_aim = true
	# Draw the shoulders back before the thrust, then plant the lead boot.
	# Keep the gameplay reach and the aim vector independent of the pose.
	var accent := 0.0
	var hall := get_parent().get_parent() if is_inside_tree() else null
	if hall is BossArena and hall.boss_kind=="mini_crimson_duke" and _held_kind=="sword" and not _social:
		if grounded and _swing<=0 and _charge_ratio>.06 and not _guard_stance:
			var coil := smoothstep(.06,.96,_charge_ratio)
			pose = Pose.WIND_BACK if coil<.65 else Pose.KNEEL
			travel = -5.0*coil
			accent = -.16*coil
			reach -= 3*coil
			keep_aim = true
		elif grounded and _windup>0:
			var load_t := smoothstep(.0,.86,1.0-_windup/_windup_max)
			accent = -.16*load_t if _swing_finisher else -.08*load_t
			travel -= load_t*(2.5 if _swing_finisher else 1.0)
		elif _swing>0 and (grounded or _swing_style=="hook_cut"):
			var thrust := _swing_style=="thrust"
			var sweep := 1.0-smoothstep(.32,.82,.84-_swing)
			var rebound := sin(PI*clampf((.39-_swing)/.39,0,1))
			accent = (.23 if _swing_finisher else .12)*sweep-.095*rebound
			if _swing_style=="hook_cut":
				pose = Pose.LUNGE if _swing>.44 else Pose.LIFT
				accent = -.34*sweep
			elif thrust or _swing_finisher:
				pose = (Pose.LOW_DRIVE if thrust else Pose.STAMP) if _swing>.39 else Pose.BRACE
				travel = 8*sweep-2.0*rebound
				if thrust: keep_aim = true
	# A compact figure eight. Separate the hand path from the angle of
	# the edge, especially when the backswing passes the helmet.
	var chain := false
	var cut_frame := -1
	var stance := 0.0
	var heel := 0.0
	_link_time = maxf(0.,_link_time-delta)
	if grounded and hall is BossArena and hall.boss_kind=="mini_crimson_duke" and _held_kind=="sword" and not (_social or _searching or reloading or _guard_stance or _charge_ratio>.06):
		var live := _follows_melee and _swing_style=="" and (_windup>0 or _swing>0)
		var bridge := not live and _swing<=0 and _windup<=0 and _link_time>0 and _link_side==facing
		if live or bridge:
			chain = true
			stance = 1.0
			var up := _swing_step==1 and not _swing_finisher
			var end := _swing_finisher
			var line := clampf(_aim_local(world_angle),-1.24,.10)
			var high := -2.39
			var low := .12
			var edge := line
			var ext := 0.
			keep_aim = true
			body_squash = Vector2.ONE
			body_y = -20
			if bridge:
				var hold := smoothstep(.0,.09,_link_time)
				edge = lerp_angle(line,high if _link_high else low,hold)
				pose = (Pose.OVERHEAD if _link_high else Pose.SINK) if hold>.4 else Pose.BRACE
				stance = hold
				travel = (-3. if _link_high else 2.)*hold
				accent = (-.12 if _link_high else .15)*hold
				ext = 3*hold
			elif _windup>0:
				var load_ratio := smoothstep(.0,.88,1.-_windup/_windup_max)
				pose = Pose.SINK if up else (Pose.WIND_BACK if end else Pose.LOAD)
				edge = low if up else high
				if _swing_step==0:
					edge = lerp_angle(line,high,load_ratio)
					stance = load_ratio
				travel = lerpf(2.,-2.,load_ratio) if up else lerpf(-3.,-6. if end else -4.,load_ratio)
				accent = .16 if up else -.19*load_ratio
				ext = 2.0-4.*load_ratio
			else:
				var arc := smoothstep(.0,.48,.84-_swing)
				var settle_t := smoothstep(.0,.34,.36-_swing)
				var drive := 1.-settle_t
				edge = lerpf(line,high if up else low,arc)
				if end: edge = lerpf(edge,.18,settle_t)
				pose = Pose.LIFT if up else (Pose.LOW_DRIVE if end else Pose.LUNGE)
				if arc>.73: pose = Pose.OVERHEAD if up else Pose.SINK
				if end and settle_t>.68: pose = Pose.BRACE
				travel = lerpf(-3. if up else (0. if end else 2.),6. if end else 4.,drive)
				accent = lerpf(-.12 if up else (.0 if end else .15),.28 if end else .18,drive)
				ext = 3.+(11. if end else 8.)*drive
				heel = drive
				if end: stance = 1.0 - smoothstep(.38,1.,settle_t)
				if up:
					# Uncoil from the low guard, then carry the sword over the shoulder.
					body_y -= 2.0*sin(PI*arc)
					accent -= .19*arc*drive
				elif end:
					body_y += 2.0*arc*drive
				if not end:
					_link_time = .13
					_link_high = up
					_link_side = facing
			# Authored poses share the original attack clock and impact frame.
			var legs: ItemInstance = _equipment().get("legs")
			if not outfit.is_empty() and _detail.helm == "helm_t4_inquisitor" and _detail.armor == "arm_inquisitor_plate" and legs and legs.def_id == "legs_t4_plate":
				if bridge:
					cut_frame = 19 if _link_high else 9
				elif _windup > 0:
					cut_frame = (20 if end else (10 if up else 0)) + clampi(int(4.0*(1.-_windup/_windup_max)),0,3)
				else:
					var key := clampi(int((.84-_swing)*10.),0,3) if _swing>.44 else (4 if _swing>.20 else 5)
					cut_frame = (20 if end else (10 if up else 0)) + 4 + key
			angle = clampf(edge,-1.83,.20)
			weapon_rot = _held_base_rot+edge-angle
			reach = ext
			body_lean = accent*facing
	else:
		_link_time = 0.
	body_root.scale = Vector2(float(facing) * body_squash.x, body_squash.y)
	body_root.rotation = body_lean
	_travel = move_toward(_travel, travel, (460.0 if chain else 220.0) * delta) if grounded and delta > 0.0 else travel
	body_root.position = Vector2(_travel * facing, body_y)
	# Clothing follows the painted keys. The weapon rig retains continuous aim, recoil and sockets.
	_body_art.position = body_root.position
	_body_art.scale = Vector2(float(facing) * body_squash.x, body_squash.y)
	var full_turn := state == AnimState.ROLL or (_swing > 0.0 and (
		_swing_style == "release_flip" or (_held_kind == "dagger" and (_swing_style == "spin" or _swing_finisher))))
	var walking := grounded and (not chain or state==AnimState.RUN) and _pace > 0.0 and _landing <= 0.0 and not (full_turn or _searching or _social)
	var active_combat_lean := (_windup > 0.0 or _swing > 0.0 or _charge_ratio > 0.04 or _guard_stance) and not (_social or _searching or reloading)
	if full_turn:
		_body_art.rotation = body_lean
	elif chain:
		# Pivot above the belt. Keep the torso out over the supporting knee.
		_body_art.rotation = accent * facing
		_body_art.position.x = (clampf(_travel, -4.0, 4.0) + sin(accent) * 7.0) * facing
	elif active_combat_lean:
		# Transfer weapon momentum into the torso around the boot pivot so every melee swing carries real weight.
		var combat_tilt := clampf(body_lean, -0.34, 0.38)
		_body_art.rotation = combat_tilt
		_body_art.position.x += sin(combat_tilt) * 11.0
		_body_art.position.y += (1.0 - cos(combat_tilt)) * 14.0
		if accent != 0.0:
			_body_art.rotation += accent * facing * 0.5
			_body_art.position.x += sin(accent) * 6.0 * facing
	else:
		_body_art.rotation = 0.0 if walking else weight_shift
		if accent != 0.0:
			_body_art.rotation += accent * facing
			_body_art.position.x += sin(accent) * 14.0 * facing
			_body_art.position.y += (1.0 - cos(accent)) * 19.0
	_dress_pose(pose, walking, delta)
	if chain and not walking:
		var boots := _layers[Part.GAITERS]
		var gear := boots.frame_coords.y if boots.visible else -1
		_gait.modulate = boots.modulate if boots.visible else Color.WHITE
		boots.hide()
		_layers[Part.LEGS].hide()
		_gait.show()
		_gait.transform = _body_art.transform.affine_inverse() * Transform2D(Vector2(facing,0),Vector2.DOWN,Vector2.ZERO)
		var shoulder_floor := _gait.transform.affine_inverse() * _shoulder
		var waist := Vector2(clampf(shoulder_floor.x*.56,-4,5),clampf(shoulder_floor.y+8,-18,-11))
		_gait.plant(gear,waist,stance*4.,heel)
	else:
		_gait.rotation = 0.
		_gait.scale = Vector2.ONE
	var stream := 1.0 if state in [AnimState.ROLL,AnimState.GLIDE,AnimState.TOW] else _pace
	var lift := 1.0 if state in [AnimState.FALL,AnimState.DROP_HEAVY,AnimState.DROP_SPEAR] else 0.0
	_mantle.pose(_shoulder, _detail.armor == "arm_hunter_coat",
		maxf(stream,_swing), maxf(lift,0.62*sin(PI*clampf(_swing/0.84,0,1))), delta)
	_detail.dress(_shoulder,maxf(stream,_swing),lift,pose==Pose.FLINCH,delta,heel if chain else 0.)
	front_arm.visible = pose != Pose.TUCK
	held_spr.visible = not _searching and not _social and held_spr.texture != null
	held_spr.rotation = weapon_rot
	held_spr.scale = weapon_scale
	held_spr.modulate = weapon_tint
	var shine := -1.0
	var parrying := _parry_progress >= 0.0 and _held_kind in ["sword", "blade"]
	if parrying:
		shine = _parry_progress
	elif _windup > 0.0:
		shine = 1.0 - _windup / _windup_max
	elif _charge_ratio > 0.12 and not _guard_stance:
		shine = clampf(_charge_ratio, 0.0, 1.0)
	var equipped: ItemInstance = _equipment().get("primary")
	_relic_grade = _held_tier
	if _held_tier > 0 and equipped != null and equipped.def_id == _held_id:
		_relic_grade = maxi(_held_tier,equipped.quality)
	if _relic_grade >= 5 and shine < 0.0 and _swing <= 0.0 and not _social:
		var sweep := fposmod(_time,2.60)
		if sweep < 0.46: shine = sweep/0.46
	held_spr.material = _edge_sheen if shine >= 0.0 else null
	if shine >= 0.0:
		_edge_sheen.set_shader_parameter("travel",shine)
		_edge_sheen.set_shader_parameter("parry_tip", muzzle_socket.position if parrying else Vector2.ZERO)
		var tint := Color("ff879e") if _relic_grade >= 6 else (Color("ffd66a") if _relic_grade == 5 else Color("fff5cc"))
		_edge_sheen.set_shader_parameter("accent", Color("b3e5ff") if parrying else tint)
	if _held_kind in ["shortbow", "longbow"] and held_spr.vframes == 4:
		var bow_row := 0
		if _recoil < 0.0: bow_row = 1
		elif _charge_ratio >= 0.90: bow_row = 3
		elif _charge_ratio >= 0.32: bow_row = 2
		held_spr.frame_coords = Vector2i(held_spr.frame_coords.x, bow_row)
	front_arm.rotation = angle - body_lean * facing if keep_aim else angle
	if _held_kind == "shield":
		held_spr.rotation = -front_arm.rotation - body_lean * facing
	# The near forearm pivots from its animated elbow. Keep a continuous sleeve back to the shoulder.
	_upper_arm.position = front_arm.position
	_upper_arm.rotation = front_arm.rotation
	_upper_arm.visible = front_arm.visible and reach > 2.0
	if _upper_arm.visible: _upper_arm.scale.x = (reach + 3.0) / 15.0
	front_arm.position += Vector2.RIGHT.rotated(front_arm.rotation) * reach
	_set_cut_frame(cut_frame)
	_pose_layers(state,world_angle,reloading,full_turn,walking)
	if grounded and _swing > 0.0 and _swing_style == "" and absf(_aim_local(world_angle)) < 0.48 and _held_kind in ["sword", "blade", "axe", "mace"]:
		# Roll the wrist across the body before a long blade could pass through the floor.
		var wrist := to_local(hand_socket.global_position)
		var edge := to_local(muzzle_socket.global_position) - wrist
		if wrist.y + edge.y > -3.0 and edge.y > 0.0:
			var safe_angle := asin(clampf((-4.0-wrist.y) / maxf(1.0,edge.length()), -1.0, 1.0))
			held_spr.rotation += safe_angle - atan2(edge.y, edge.x*facing)
	if _hurt_time > 0.07:
		modulate = Color(1.85, 1.65, 1.50)
	else:
		modulate = Color(1.5, 0.55, 0.55, 0.85) if hurt_flash else Color.WHITE
	if release:
		front_arm.global_transform = released_arm
		held_spr.transform = released_weapon
		_upper_arm.hide()
		_focus.hide()
	else:
		_update_charge_focus(reloading)
	if _motion.visible: _sync_motion_hands()


func _set_cut_frame(key: int) -> void:
	if key < 0 and not _cut_art.visible: return
	_cut_art.visible = key >= 0
	_body_art.visible = key < 0
	front_arm.get_child(0).visible = key < 0
	if key < 0: return
	_upper_arm.hide()
	_sleeve.hide()
	_cut_art.scale.x = facing
	_cut_art.frame = key
	var grip: Array = CUT_GRIPS.data[key]
	var wrist := body_root.to_local(_cut_art.to_global(Vector2(grip[0],grip[1])))
	front_arm.position = wrist - hand_socket.position.rotated(front_arm.rotation)


# All movement states use the same authored coat, face, helmet and boots.
# The lower body is in floor space, the two hands are in grip space.
func _pose_layers(state: int, world_angle: float, reloading: bool, full_turn: bool, walking: bool) -> void:
	var acting := not (_searching or _social or _paper_doll or full_turn or _cut_art.visible)
	_motion.visible = acting
	_motion.hooked = acting and _hook_arm.visible
	front_arm.get_child(0).visible = not _motion.visible and not _cut_art.visible
	_hook_arm.get_child(0).visible = not _motion.visible
	_hook_arm.get_child(1).visible = not _motion.visible
	if not _motion.visible:
		_detail.look(0.,false)
		return
	_motion.transform = Transform2D(Vector2(facing,0), Vector2.DOWN, Vector2.ZERO)
	_motion.sleeve = _sleeve.texture if _sleeve.visible else null
	_motion.row = _sleeve.frame
	_motion.tailored = _detail.armor == "arm_hunter_coat"
	_motion.grip = _held_kind if held_spr.visible else ""
	_motion.reload = (0.5+0.5*sin(_time*11.)) if reloading else 0.
	_motion.setup(_stride*.25,walking,sin(_time*2.9)*.45)
	_detail.look(_aim_local(world_angle),_charge_ratio>0.16)
	_upper_arm.hide()
	_sleeve.hide()
	rear_arm.hide()
	_gait.swing_arm=false
	held_spr.z_index=0
	held_spr.scale *= .84 if _held_id not in SUPPLIES else .76
	var strike := _windup>0. or _swing>0.
	var steady := state in [AnimState.IDLE,AnimState.RUN] and _hurt_time<=0. and _landing<=0.
	var air_aim := state in [AnimState.JUMP,AnimState.FALL,AnimState.GLIDE,AnimState.HOVER,AnimState.HANG,AnimState.TOW] and not strike and _held_kind in ["crossbow","matchlock","handcannon","shortbow","longbow"]
	if air_aim:
		body_root.transform = _motion.transform
		_carry_motion(false,_aim_local(world_angle),reloading)
	var tracked := _swing_style in ["","thrust","slam"] and _held_kind in [
		"sword","blade","axe","mace","spear","shield","dagger","pick","flail"]
	if steady and (not strike or tracked):
		var aim := _aim_local(world_angle)
		body_root.transform = Transform2D(Vector2(facing,0),Vector2.DOWN,Vector2.ZERO)
		_carry_motion(walking,aim,reloading)
		if strike:
			_ground_strike(aim)
		elif _held_kind not in ["crossbow","matchlock","handcannon","shortbow","longbow"] and (_charge_ratio>.04 or _brace_weight>0.):
			_ground_stance(aim)
		# Use the hand-inked head as one rigid pixel cluster. Convey lean by
		# shifting the shoulders over the belt, never shearing the face.
		var forward := 3.0*_pace if walking else 0.0
		var shift := _motion.advance + _motion.tilt*8. + forward
		_body_art.transform = Transform2D(Vector2(facing,0),Vector2.DOWN,Vector2(roundf(shift)*facing,-20))
		# Snap every painted layer together, after smooth shoulder interpolation.
		var snap := _shoulder.round()-_shoulder
		_body_art.position += Vector2(snap.x*facing,snap.y)
		if _gait.visible:
			_gait.transform = _body_art.transform.affine_inverse()*Transform2D(Vector2(facing,0),Vector2.DOWN,Vector2.ZERO)
			_gait.hip = Vector2(clampf((shift-forward)*.48,-3.,3.),_shoulder.y-12.)
			_gait.queue_redraw()
	if not held_spr.visible:
		var swing := cos(_motion.cycle*TAU) if walking else 0.
		var relaxed := _motion.to_local(_body_art.to_global(_shoulder))+Vector2(-3+11*swing,14-6*absf(swing))
		front_arm.position=body_root.to_local(_motion.to_global(relaxed))-hand_socket.position.rotated(front_arm.rotation)


func _support_offset() -> float:
	match _held_kind:
		"axe","mace": return 7.0
		"handcannon": return 9.0
		"spear": return 8.0
		"shortbow","longbow": return -8.0 - 6.0*clampf(_charge_ratio,0,1)
	return 10.0


func _sync_motion_hands() -> void:
	# Resolve after shot-pose preservation so the painted hands and muzzle
	# stay on the same clock, even when facing changes on the firing tick.
	_motion.follow(_motion.to_local(_body_art.to_global(_shoulder)),
		_motion.to_local(hand_socket.global_position),
		_motion.to_local(hand_socket.to_global(Vector2(_support_offset(),0))))


func _carry_motion(moving: bool, loc_ang: float, reloading: bool) -> void:
	var swing := cos(_stride*PI*0.5)*_pace if moving else sin(_time*2.9)*0.14
	var beat := cos(_stride*PI)*_pace if moving else 0.0
	var arm := clampf(loc_ang,-1.55,1.55)
	var wrist := Vector2(11+3*swing,-17-2.5*swing)
	var blade := -0.28-0.24*swing+arm*0.35
	var brace := 1.0-clampf(_charge_ratio,0,1)*0.8
	match _held_kind:
		"crossbow","matchlock","handcannon","shortbow","longbow":
			var bow := _held_kind in ["shortbow","longbow"]
			blade = arm + _recoil_pitch + 0.034*beat*brace
			if reloading: blade = 0.66+0.16*sin(_time*11.)
			var shoulder := Vector2(3,-23)
			var distance := (16.0 if bow else 8.0)+1.45*swing*brace+_recoil
			if reloading: distance -= 3.0
			wrist = shoulder+Vector2(distance,2.0+beat*brace).rotated(blade)
		"shield":
			wrist = Vector2(14+2*swing,-20-1.5*swing)
			blade = -0.06+0.075*swing
		"spear":
			wrist = Vector2(8+2*swing,-18-2*swing)
			blade = arm*0.65-0.08+0.075*beat
		"axe","mace","pick","flail":
			wrist = Vector2(10+3*swing,-19-2*swing)
			blade = -0.52-0.18*swing+arm*0.3
	if _held_id in SUPPLIES:
		wrist = Vector2(12+2*swing,-19-2*swing)
		blade = 0.08*swing
		if _held_id=="item_torch":
			wrist = Vector2(15+swing,-27-swing)
			blade += 0.6
	wrist += _motion.lift
	front_arm.rotation = blade
	held_spr.rotation = _held_base_rot
	front_arm.position = wrist-hand_socket.position.rotated(blade)


# A guard or held charge can overlap locomotion. Never substitute a
# planted full-body sprite while the player is still travelling.
func _ground_stance(aim: float) -> void:
	var wrist := front_arm.position+hand_socket.position.rotated(front_arm.rotation)
	var angle := front_arm.rotation
	var target := Vector2(5,-19)
	var turn := clampf(aim,-0.85,0.85)
	var weight := smoothstep(0.04,0.90,_charge_ratio)
	var tilt := -0.1
	if _brace_weight>0.0 or _held_kind=="shield":
		weight = maxf(weight,_brace_weight)
		target = Vector2(16,-22) if _held_kind=="shield" else Vector2(11,-20)
		turn = 0.0 if _held_kind=="shield" else -1.10
		tilt = 0.11
	elif _held_kind=="blade":
		target = Vector2(6,-13)
		turn = -PI+0.15
		tilt = 0.13
	elif _held_kind in ["axe","mace"]:
		target = Vector2(12,-36)
		turn = -2.05
		tilt = -0.14
	elif _held_kind=="flail":
		target = Vector2(11,-26)+Vector2.from_angle(_aim_local(_spin_angle))*5.
		turn = _aim_local(_spin_angle)
		weight = 1.0 if _swing_handle.visible else weight
	_motion.lean(tilt*weight,0.,weight)
	wrist = wrist.lerp(target+_motion.lift,weight)
	front_arm.rotation = lerpf(angle,turn,weight) if _held_kind=="blade" else lerp_angle(angle,turn,weight)
	front_arm.position = wrist-hand_socket.position.rotated(front_arm.rotation)


# Timed attacks arrive at .84 on contact and .44 on recovery. Evaluate
# from that clock directly. Hit-stop and a cancelled input need no tween.
func _ground_strike(aim: float) -> void:
	var rest := front_arm.position+hand_socket.position.rotated(front_arm.rotation)
	var rest_angle := front_arm.rotation
	var thrust := _held_kind in ["spear","shield"] or _swing_style=="thrust" or (_held_kind=="dagger" and _swing_step%2==0)
	var heavy := _held_kind in ["axe","mace"] or _swing_finisher
	var rising := not heavy and _swing_step%2==1
	var line := clampf(aim,-1.12,0.92)
	var coil := Vector2(14,-37) if heavy else Vector2(15,-31)
	var low := Vector2(11,-14)
	var from_angle := -2.02 if heavy else -1.52
	var to_angle := 1.11 if heavy else 0.89
	var tilt := 0.21 if heavy else 0.15
	var reach := 20.0 if heavy else 18.0
	if thrust:
		coil = Vector2(4,-19)
		low = Vector2(14,-19)
		from_angle = line-0.08
		to_angle = line+0.06
		reach = 21.0
	elif rising:
		coil = Vector2(9,-13)
		low = Vector2(13,-32)
		from_angle = 1.04
		to_angle = -1.18
	var hit := Vector2(3,-24)+Vector2(reach-3,0).rotated(line)
	var wrist := hit
	var edge := line
	var weight := 1.0
	var advance := 3.0
	if _windup>0:
		var t := 1.0-clampf(_windup/_windup_max,0.,1.)
		var pull := smoothstep(0.,0.59,t)
		var drive := pow(clampf((t-0.56)/0.44,0.,1.),1.8)
		wrist = rest.lerp(coil,pull).lerp(hit,drive)
		edge = lerp_angle(lerp_angle(rest_angle,from_angle,pull),line,drive)
		weight = pull
		tilt = lerpf(-0.11*pull,tilt,drive)
		advance = lerpf(-1.5*pull,advance,drive)
	elif _swing>0.84 and not thrust:
		var drive := smoothstep(0.,0.16,1.0-_swing)
		wrist = coil.lerp(hit,drive)
		edge = lerp_angle(from_angle,line,drive)
	elif _swing<=0.84:
		var follow := 1.0-pow(clampf((_swing-0.44)/0.40,0.,1.),2.0)
		var settle := smoothstep(0.,1.,(0.44-_swing)/0.44)
		weight = 1.0-settle
		wrist = hit.lerp(low,follow).lerp(rest,settle)
		edge = lerp_angle(lerp_angle(line,to_angle,follow),rest_angle,settle)
		tilt *= weight
		advance *= weight
	# The painted head hangs below the shaft. Constrain the whole handle
	# before solving either arm, leaving the gameplay reach untouched.
	if edge>0.0 and _held_kind in ["axe","mace"]:
		var rim := Vector2(49,16) if _held_kind=="axe" else Vector2(50,12)
		rim *= held_spr.scale.abs()
		var limit := asin(clampf((-1.0-wrist.y)/rim.length(),0.,1.0))-rim.angle()
		edge = minf(edge,limit)
	# Move the upper body over the belt, while the soles remain in floor space.
	_motion.lean(tilt,advance,weight)
	body_root.position = Vector2(advance*facing,0)
	body_root.transform = Transform2D(tilt*facing,body_root.position).scaled_local(Vector2(facing,1))
	front_arm.rotation = edge-tilt
	front_arm.position = body_root.to_local(_motion.to_global(wrist))-hand_socket.position.rotated(front_arm.rotation)


func _update_charge_focus(reloading: bool) -> void:
	_focus.visible = _charge_ratio > 0.15 and not (_social or _searching or reloading or _guard_stance or _hurt_time > 0.0 or anim_state == AnimState.ROLL)
	if not _focus.visible: return
	var row: int
	var grip := hand_socket.global_position
	var tip := muzzle_socket.global_position
	var anchor := grip
	match _held_kind:
		"blade": row = 0
		"sword", "spear", "dagger":
			row = 1
			anchor = grip.lerp(tip, 0.52)
		"axe", "mace":
			row = 2
			anchor = grip.lerp(tip, 0.80)
		"shortbow", "longbow": row = 3
		"matchlock":
			row = 4
			anchor = tip
		_:
			_focus.hide()
			return
	var player := get_parent() as PlayerSide
	if _focus.material == null and is_instance_valid(player) and is_instance_valid(player.tile_world) and player.tile_world.use_terraria_lighting and DisplayServer.get_name() != "headless":
		_focus.material = player.tile_world.terrain_effect_material(true)
	_focus.global_position = anchor.round()
	_focus.flip_h = facing < 0
	_focus.frame_coords = Vector2i(mini(4, floori(_charge_ratio * 4)), row)

# A short, low spray from the rear heel, behind the paper doll. No particles survive cancellation.
func _draw() -> void:
	if _foot_dust <= 0.0 or _foot_dust >= 1.0: return
	var t := _foot_dust
	for i in 9:
		var x := -facing*(6.0+(10+i*2)*sqrt(t))
		var y := -1.0-(3+i%4*2)*4.0*t*(1.0-t)
		var shade := Color("ffd289" if i%3==0 else "cda98f",0.75*(1.0-t))
		draw_rect(Rect2(Vector2(x,y).round(),Vector2(1+i%3,1+i%2)),shade)
