extends Sprite2D
## Split riding coat. The lining runs behind the knees, the lapel in front.
const TAILOR := preload("res://assets/sprites/characters/regent_tailor.png")
var lapel := Sprite2D.new()
var lift := 0.
var speed := 0.
var clock := 0.


func install(art: Node2D) -> void:
	art.add_child(self)
	art.move_child(self,0)
	art.add_child(lapel)
	for layer in [self,lapel]:
		layer.texture = TAILOR
		layer.hframes = 8
		layer.vframes = 6
		layer.offset = Vector2(-8,0)
		layer.hide()


func pose(shoulder: Vector2, coat: bool, pace: float, air: float, delta: float) -> void:
	visible = coat
	lapel.visible = coat
	if not coat:
		lift = 0.
		speed = 0.
		return
	position = shoulder
	lapel.position = shoulder
	clock += delta
	var dt := minf(delta,.033)
	var tension := clampf(maxf(air,pace),0.,1.)
	speed += (tension-lift)*165.*dt
	speed *= exp(-13.*dt)
	lift += speed*dt
	var wave := sin(clock*11.)*lift
	frame = 16+clampi(roundi(lift*14.+wave),0,15)
	lapel.frame = 32+clampi(roundi(lift*14.-speed*.49-wave),0,15)
