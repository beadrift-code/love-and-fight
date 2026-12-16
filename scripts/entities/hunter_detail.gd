extends Node2D
## Additional native-pixel keys, relative to the same shoulder as the shirt.
const TAILOR := preload("res://assets/sprites/characters/regent_tailor.png")
# Masks and closed visors already paint an uninterrupted front plate.
const CLOSED := ["helm_guild_cinder","helm_t3_bone","helm_guild_stag","helm_t4_inquisitor",
	"helm_guild_hound","helm_guild_vessel","helm_abyss_crown","helm_t5_dragon","helm_guild_kiln",
	"helm_t6_crimson","helm_guild_deep"]
const TRIM := preload("res://assets/sprites/characters/worn_trim.png")
const TAILS := preload("res://assets/sprites/characters/worn_tails.png")
const PINS := ["arm_guild_sexton", "arm_guild_lamp", "arm_guild_forge", "arm_guild_sapper",
	"arm_guild_shaft", "arm_guild_clock", "arm_guild_abyss", "arm_guild_oracle", "arm_guild_celestial"]

var helm := ""
var dressed := false
var armor := ""
var time := 0.0
var flow := 0.0
var hurt := false
var gaze := 0
var concentrating := false
var face := Sprite2D.new()
var hair := Sprite2D.new()
var stand := Sprite2D.new()
var vest := Sprite2D.new()
var mask := Sprite2D.new()
var _tails := Sprite2D.new()
var _pauldron := Sprite2D.new()
var _pendant := Sprite2D.new()
var _sway := 0.0
var _lift := 0.0
var _has_pin := false
var _hem := 0.0
var _hem_speed := 0.0


func mount(body: Node2D) -> void:
	for layer in [face,hair,stand,vest,mask]:
		layer.texture = TAILOR
		layer.hframes = 8
		layer.vframes = 6
		layer.hide()
	body.add_child(stand)
	stand.frame = 7
	body.add_child(vest)
	vest.frame = 14
	add_child(face)
	add_child(mask)
	mask.frame = 13
	add_child(hair)
	hair.frame = 5
	body.add_child(_tails)
	body.move_child(_tails,0)
	_tails.texture = TAILS
	_tails.hframes = TAILS.get_width() / 40
	_tails.vframes = TAILS.get_height() / 32
	_tails.centered = false
	_tails.offset = Vector2(-36,-7)
	_tails.hide()
	body.add_child(self)
	for layer in [_pauldron, _pendant]:
		add_child(layer)
		layer.texture = TRIM
		layer.hframes = TRIM.get_width() / 40
		layer.vframes = 2
		layer.centered = false
		layer.hide()
	_pauldron.offset = Vector2(-20,-24)
	_pendant.offset = Vector2(-20,-4)
	_pendant.position = Vector2(-8,6)


func equip(hat: ItemInstance, coat: ItemInstance, row: int) -> void:
	var next_helm := hat.def_id if hat else ""
	var next_armor := coat.def_id if coat else ""
	if dressed and next_armor == armor and next_helm == helm: return
	dressed = true
	helm = next_helm
	if next_armor != armor: _sway = 0.0
	armor = next_armor
	vest.visible = armor.is_empty()
	mask.visible = helm == "helm_guild_rag"
	face.visible = helm not in CLOSED
	hair.visible = helm.is_empty()
	_refresh_face()
	_pauldron.visible = row >= 0 and armor != "arm_hunter_coat"
	_has_pin = armor in PINS
	_pendant.visible = _has_pin
	_tails.visible = row >= 0 and armor != "arm_hunter_coat"
	if row < 0: return
	_pauldron.frame_coords = Vector2i(row,0)
	_pendant.frame_coords = Vector2i(row,1)
	_tails.frame_coords = Vector2i(_tails.frame_coords.x,row)


func dress(shoulder: Vector2, moving: float, lift: float, injured: bool, delta: float, drive := 0.0) -> void:
	position = shoulder
	_tails.position = shoulder
	vest.position = shoulder
	time += delta
	flow = lerpf(flow,moving,1.0-exp(-11.0*delta))
	_lift = lerpf(_lift,lift,1.0-exp(-8.0*delta))
	hurt = injured
	# Let the free end follow the cut and swing back after the shoulders stop.
	var dt := clampf(delta,0.,.033)
	_hem_speed += (drive-_hem)*265.*dt
	_hem_speed *= exp(-15.*dt)
	_hem += _hem_speed*dt
	if _tails.visible:
		# A drape rises on a jump or a cut, then settles more slowly than the torso.
		var flutter := sin(time*6.3) * (0.25 + 0.68*flow)
		var angle := maxf(flow*6.2,_lift*7.0) + flutter + 4.0*_hem
		_tails.frame_coords = Vector2i(clampi(roundi(angle),0,_tails.hframes-1),_tails.frame_coords.y)
	if _has_pin:
		# Hinge at the belt, independent of which hand is aiming.
		var target := flow*(0.32 + sin(time*12.0)*0.34) + sin(time*3.1)*0.08 + 0.45*_lift
		_sway = lerpf(_sway,target,1.0-exp(-14.0*delta))
		_pendant.rotation = _sway
	_refresh_face()


func look(pitch: float, focused: bool) -> void:
	gaze = -1 if pitch<-.48 else (1 if pitch>.48 else 0)
	concentrating = focused
	_refresh_face()


func _refresh_face() -> void:
	if not face.visible: return
	var blink := hurt or (not concentrating and fmod(time+.7,3.65)<.095)
	var index := 3 if blink else (4 if concentrating and gaze==0 else 1+gaze)
	face.frame = index if helm in ["","helm_leather"] else 8+index
