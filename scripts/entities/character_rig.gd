class_name CharacterRig
extends Node2D
## Hunter paper doll. All body layers share a 40×48 frame and a common foot anchor.

enum AnimState { IDLE, RUN, JUMP, FALL, ROLL, HURT }
enum Pose { IDLE, BREATH, STEP_A, STEP_B, STEP_C, STEP_D, RISE, FALL, TUCK, KNEEL }
enum Part { LEGS, SHIRT, COAT, HAT, HELMET, PLATE, GAITERS }

const BODY := preload("res://assets/sprites/characters/hunter_layers.png")
const GEAR := preload("res://assets/sprites/characters/hunter_held.png")
const HELD_FRAMES := {"pick_copper": 0, "wpn_shortsword": 1, "wpn_crossbow": 2}
const SHOULDERS := [
	Vector2(0, -24), Vector2(0, -22), Vector2(2, -24), Vector2(0, -22),
	Vector2(2, -24), Vector2(0, -22), Vector2(0, -26), Vector2(0, -24),
	Vector2(0, -22), Vector2(2, -16),
]

var anim_state: int = AnimState.IDLE
var facing: int = 1
var aim_angle: float = 0.0
var body_root := Node2D.new()
var front_arm := Node2D.new()
var held_spr := Sprite2D.new()
var hand_socket := Node2D.new()
var muzzle_socket := Marker2D.new()
var _layers: Array[Sprite2D] = []
var _time := 0.0
var _roll_time := 0.0
var _swing := 0.0
var _recoil := 0.0
var _held_id := ""
var _searching := false
var _search_side := 1


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(body_root)
	body_root.position.y = -20
	for part in range(Part.size()):
		var piece := Sprite2D.new()
		piece.texture = BODY
		piece.hframes = Pose.size()
		piece.vframes = Part.size()
		piece.centered = false
		piece.position = Vector2(-20, -28)
		body_root.add_child(piece)
		_layers.append(piece)
	body_root.add_child(front_arm)
	front_arm.add_child(_arm_sprite(3, Vector2(-2, -16)))
	front_arm.add_child(hand_socket)
	hand_socket.position = Vector2(12, 0)
	hand_socket.add_child(held_spr)
	hand_socket.add_child(_arm_sprite(4, Vector2(-4, -16)))
	hand_socket.add_child(muzzle_socket)
	_set_pose(Pose.IDLE)
	_update_equipment()
	held_spr.visible = false


func _arm_sprite(frame_index: int, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = GEAR
	sprite.hframes = 5
	sprite.frame = frame_index
	sprite.centered = false
	sprite.position = at
	return sprite


func _set_pose(pose: int) -> void:
	for part in range(_layers.size()):
		_layers[part].frame_coords = Vector2i(pose, part)
	front_arm.position = SHOULDERS[pose] + Vector2(0, 20)


func _update_equipment() -> void:
	var armor: ItemInstance = GameState.equip_slots.get("armor")
	var helmet: ItemInstance = GameState.equip_slots.get("helmet")
	var tier := ItemDB.get_item_rarity(armor.def_id) if armor != null else 0
	var greaves: ItemInstance = GameState.equip_slots.get("legs")
	_layers[Part.GAITERS].visible = greaves != null
	if greaves != null:
		_layers[Part.GAITERS].self_modulate = Color("#b5cfda") if ItemDB.get_item_rarity(greaves.def_id) >= 3 else Color.WHITE
	_layers[Part.COAT].visible = armor != null
	_layers[Part.PLATE].visible = tier >= 3
	_layers[Part.PLATE].self_modulate = Color("#d88b99") if tier >= 6 else Color.WHITE
	_layers[Part.HAT].visible = helmet != null and helmet.def_id == "helm_leather"
	_layers[Part.HELMET].visible = helmet != null and not _layers[Part.HAT].visible
	if _layers[Part.HELMET].visible:
		_layers[Part.HELMET].self_modulate = Color("#efd18d") if ItemDB.get_item_rarity(helmet.def_id) >= 5 else Color.WHITE


func set_held_item(def_id: String) -> void:
	if def_id == _held_id:
		return
	_held_id = def_id
	held_spr.visible = false
	held_spr.texture = null
	if HELD_FRAMES.has(def_id):
		held_spr.texture = GEAR
		held_spr.hframes = 5
		held_spr.frame = HELD_FRAMES[def_id]
		held_spr.centered = false
		held_spr.position = Vector2(-8, -16)
		held_spr.rotation = 0.0
		held_spr.scale = Vector2.ONE
		muzzle_socket.position = Vector2(28, -2)
	else:
		var item := ItemDB.get_item(def_id)
		var path: String = item.get("icon", "")
		if path.is_empty() or not ResourceLoader.exists(path):
			return
		held_spr.hframes = 1
		held_spr.texture = load(path) as Texture2D
		held_spr.centered = true
		held_spr.position = Vector2(3, 0)
		held_spr.rotation_degrees = 90.0 if int(item.get("h", 1)) > int(item.get("w", 1)) else 0.0
		held_spr.scale = Vector2(0.76, 0.76)
		muzzle_socket.position = Vector2(14, 0)
	held_spr.visible = true


func set_search_pose(active: bool, chest_position := Vector2.ZERO) -> void:
	_searching = active
	if active:
		_search_side = facing if is_equal_approx(chest_position.x, global_position.x) else (1 if chest_position.x > global_position.x else -1)
		_swing = 0.0


func trigger_swing() -> void:
	_swing = 1.0


func trigger_recoil() -> void:
	_recoil = -5.0


func get_muzzle_global_pos() -> Vector2:
	return muzzle_socket.global_position


func aim_muzzle_at(target: Vector2) -> Vector2:
	var delta_x := target.x - global_position.x
	if absf(delta_x) > 3.0:
		facing = 1 if delta_x > 0.0 else -1
	body_root.scale = Vector2(float(facing), 1.0)
	front_arm.rotation = _aim_local((target - front_arm.global_position).angle())
	return get_muzzle_global_pos()


func _aim_local(world_angle: float) -> float:
	return atan2(sin(world_angle), cos(world_angle) * facing)


func update_rig(delta: float, state: int, side: int, world_angle: float, reloading: bool, hurt_flash: bool) -> void:
	anim_state = state
	facing = _search_side if _searching else side
	aim_angle = world_angle
	_time += delta
	_swing = maxf(0.0, _swing - delta * 4.5)
	_recoil = move_toward(_recoil, 0.0, 28.0 * delta)
	var pose := Pose.IDLE
	body_root.scale = Vector2(float(facing), 1.0)
	body_root.rotation = 0.0
	body_root.position.y = -20
	if _searching:
		pose = Pose.KNEEL
	elif state == AnimState.ROLL:
		pose = Pose.TUCK
		_roll_time += delta
		body_root.position.y = -17
		body_root.rotation = snappedf(_roll_time * TAU / 0.30, PI / 8.0) * facing
	elif state == AnimState.RUN:
		pose = Pose.STEP_A + int(_time * 11.0) % 4
	elif state == AnimState.JUMP:
		pose = Pose.RISE
	elif state == AnimState.FALL:
		pose = Pose.FALL
	elif int(_time * 1.6) % 2 != 0:
		pose = Pose.BREATH
	if state != AnimState.ROLL:
		_roll_time = 0.0
	_set_pose(pose)
	_update_equipment()
	front_arm.visible = pose != Pose.TUCK
	held_spr.visible = not _searching and held_spr.texture != null
	var angle := _aim_local(world_angle) - sin(_swing * PI) * 1.35
	if _searching:
		angle = 0.27 if int(_time * 3.0) % 2 == 0 else 0.52
	elif reloading:
		angle = 0.72 + sin(_time * 14.0) * 0.12
	front_arm.rotation = angle
	front_arm.position += (Vector2.RIGHT.rotated(angle) * _recoil).round()
	modulate = Color(1.5, 0.55, 0.55, 0.85) if hurt_flash else Color.WHITE
