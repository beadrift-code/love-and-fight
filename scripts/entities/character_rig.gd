class_name CharacterRig
extends Node2D
## 模块化分层骨骼绑定组件（极简占位像素骨骼结构，可直接平滑替换为高精部件贴图）：
## BodyRoot -> BackCape / BackLeg / FrontLeg / Torso / Head(+Helmet) / BackArm / FrontArm -> HandSocket -> HeldSprite + MuzzleSocket

enum AnimState { IDLE, RUN, JUMP, FALL, ROLL, HURT }

var anim_state: int = AnimState.IDLE
var facing: int = 1
var aim_angle: float = 0.0

var body_root: Node2D = null
var back_cape: Node2D = null
var back_leg: Node2D = null
var front_leg: Node2D = null
var torso: Node2D = null
var head: Node2D = null
var front_arm: Node2D = null
var hand_socket: Node2D = null
var held_spr: Sprite2D = null
var muzzle_socket: Node2D = null

var _t: float = 0.0
var _swing_t: float = 0.0
var _recoil_x: float = 0.0
var _roll_angle: float = 0.0
var _cached_item_id: String = ""


func _ready() -> void:
	z_index = 5
	body_root = Node2D.new()
	body_root.position = Vector2(0, -18)
	add_child(body_root)

	back_cape = _make_part(Vector2(-3, -4), Rect2(-5, 0, 7, 17), Color("#221b30"), Color("#100c16"))
	body_root.add_child(back_cape)

	back_leg = _make_part(Vector2(-2, 4), Rect2(-2, 0, 4, 13), Color("#2e2540"), Color("#100c16"))
	body_root.add_child(back_leg)

	front_leg = _make_part(Vector2(2, 4), Rect2(-2, 0, 4, 13), Color("#514e68"), Color("#100c16"))
	body_root.add_child(front_leg)

	torso = _make_part(Vector2(0, 4), Rect2(-5, -12, 10, 13), Color("#38354a"), Color("#100c16"))
	body_root.add_child(torso)

	head = _make_part(Vector2(0, -10), Rect2(-5, -10, 10, 10), Color("#ded5d8"), Color("#100c16"))
	# Hunter brim / helmet crest child
	var hat := _make_part(Vector2(0, -9), Rect2(-7, -3, 14, 4), Color("#221b30"), Color("#100c16"))
	hat.name = "HelmPart"
	head.add_child(hat)
	var eye := _make_part(Vector2(2, -5), Rect2(0, 0, 2, 2), Color("#100c16"), Color(0, 0, 0, 0))
	head.add_child(eye)
	body_root.add_child(head)

	# Shoulder-anchored 360° aiming arm + weapon hand socket + muzzle socket
	front_arm = _make_part(Vector2(0, -4), Rect2(-2, -2, 8, 4), Color("#514e68"), Color("#100c16"))
	front_arm.z_index = 2
	body_root.add_child(front_arm)

	hand_socket = Node2D.new()
	hand_socket.position = Vector2(7, 0)
	front_arm.add_child(hand_socket)

	held_spr = Sprite2D.new()
	held_spr.position = Vector2(3, 0)
	hand_socket.add_child(held_spr)

	muzzle_socket = Node2D.new()
	muzzle_socket.position = Vector2(14, 0)
	hand_socket.add_child(muzzle_socket)


func _make_part(piv: Vector2, r: Rect2, fill: Color, border: Color) -> Node2D:
	var n := Node2D.new()
	n.position = piv
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y)
	])
	p.color = fill
	p.name = "Fill"
	n.add_child(p)
	if border.a > 0.0:
		var line := Line2D.new()
		line.points = PackedVector2Array([
			r.position,
			Vector2(r.end.x, r.position.y),
			r.end,
			Vector2(r.position.x, r.end.y),
			r.position
		])
		line.width = 1.0
		line.default_color = border
		n.add_child(line)
	return n


func set_held_item(def_id: String) -> void:
	if def_id == _cached_item_id or held_spr == null:
		return
	_cached_item_id = def_id
	var d: Dictionary = ItemDB.get_item(def_id)
	var ip: String = str(d.get("icon", ""))
	if ip != "" and ResourceLoader.exists(ip):
		held_spr.texture = load(ip) as Texture2D
		var w: int = int(d.get("w", 1))
		var h: int = int(d.get("h", 1))
		held_spr.rotation_degrees = 90.0 if h > w else 0.0
		held_spr.scale = Vector2(0.76, 0.76)


func trigger_swing() -> void:
	_swing_t = 1.0


func trigger_recoil() -> void:
	_recoil_x = -5.5


func get_muzzle_global_pos() -> Vector2:
	if muzzle_socket != null:
		return muzzle_socket.global_position
	return global_position + Vector2(facing * 12.0, -20.0)


func update_rig(delta: float, p_state: int, p_facing: int, p_aim_angle: float, is_reloading: bool, hurt_flash: bool) -> void:
	anim_state = p_state
	facing = p_facing
	aim_angle = p_aim_angle
	_t += delta
	_swing_t = maxf(0.0, _swing_t - delta * 4.5)
	_recoil_x = move_toward(_recoil_x, 0.0, 28.0 * delta)

	# Visual gear reflection (Armor & Helmet tint)
	var arm_inst: ItemInstance = GameState.equip_slots.get("armor")
	if arm_inst != null and torso != null:
		var ar: int = ItemDB.get_item_rarity(arm_inst.def_id)
		var tfill: Polygon2D = torso.get_node_or_null("Fill") as Polygon2D
		if tfill != null:
			tfill.color = Color("#821d32") if ar >= 6 else (Color("#514e68") if ar >= 4 else Color("#38354a"))
	var helm_inst: ItemInstance = GameState.equip_slots.get("helmet")
	if head != null:
		var hpart: Node2D = head.get_node_or_null("HelmPart") as Node2D
		if hpart != null:
			var hfill: Polygon2D = hpart.get_node_or_null("Fill") as Polygon2D
			if hfill != null:
				var hr: int = ItemDB.get_item_rarity(helm_inst.def_id) if helm_inst != null else 1
				hfill.color = Color("#dba948") if hr >= 5 else (Color("#72708c") if hr >= 3 else Color("#221b30"))

	modulate = Color(1.5, 0.55, 0.55, 0.85) if hurt_flash else Color.WHITE

	# Flip core body limbs horizontally along X without inverting aiming arm!
	back_cape.scale.x = float(facing)
	torso.scale.x = float(facing)
	head.scale.x = float(facing)

	if anim_state == AnimState.ROLL:
		_roll_angle += float(facing) * TAU * 3.1 * delta
		body_root.rotation = _roll_angle
		body_root.position.y = -14.0
		back_leg.rotation = 0.6
		front_leg.rotation = -0.6
	else:
		_roll_angle = 0.0
		body_root.rotation = move_toward(body_root.rotation, 0.0, 16.0 * delta)
		if anim_state == AnimState.RUN:
			var cyc: float = sin(_t * 13.5)
			body_root.position.y = -18.0 - absf(cyc) * 2.2
			front_leg.rotation = cyc * 0.68
			back_leg.rotation = -cyc * 0.68
			torso.rotation = float(facing) * 0.08
			back_cape.rotation = float(facing) * (0.32 + cyc * 0.14)
		elif anim_state == AnimState.JUMP:
			body_root.position.y = -19.0
			front_leg.rotation = -0.45 * float(facing)
			back_leg.rotation = 0.35 * float(facing)
			back_cape.rotation = float(facing) * 0.48
		elif anim_state == AnimState.FALL:
			body_root.position.y = -17.5
			front_leg.rotation = 0.28 * float(facing)
			back_leg.rotation = -0.25 * float(facing)
			back_cape.rotation = float(facing) * 0.58
		else:
			var breath: float = sin(_t * 3.2)
			body_root.position.y = -18.0 + breath * 0.7
			front_leg.rotation = move_toward(front_leg.rotation, 0.0, 12.0 * delta)
			back_leg.rotation = move_toward(back_leg.rotation, 0.0, 12.0 * delta)
			torso.rotation = 0.0
			back_cape.rotation = float(facing) * (0.08 + breath * 0.05)

	# 360° Aiming Arm + Swing Arc + Recoil + Reload tilt
	var swing_off: float = sin(_swing_t * PI) * 1.15 * float(facing)
	if is_reloading:
		front_arm.rotation = (0.8 if facing > 0 else PI - 0.8) + sin(_t * 14.0) * 0.15
	else:
		front_arm.rotation = aim_angle - swing_off
	front_arm.position = Vector2(cos(aim_angle) * _recoil_x, -4.0 + sin(aim_angle) * _recoil_x)
	if held_spr != null:
		held_spr.flip_v = (cos(aim_angle) < 0.0 and held_spr.rotation_degrees == 0.0)
