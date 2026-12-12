extends Node2D
## A short greeting on approach, or a reply at the instant a gift reaches the recipient.
enum Mood { HELLO, THANKS, DELIGHT }
var mood := Mood.HELLO
var remaining := 0.0
var near := false
var _length := 0.0

func mount(actor: Sprite2D) -> void:
	name = "Reaction"
	position = Vector2(0,actor.get_rect().position.y-8)
	z_index = 6
	actor.add_child(self)
	hide()
	set_process(false)

func approach(actor: Sprite2D, player: Node2D) -> bool:
	var to_player := player.global_position-Vector2(0,19)-actor.global_position
	var inside := absf(to_player.y)<39 and absf(to_player.x)<(76 if near else 56)
	if inside and not near and remaining <= 0: respond(Mood.HELLO)
	near = inside
	if near and absf(to_player.x)>3: actor.flip_h = to_player.x<0
	return near

func respond(emotion: Mood) -> void:
	mood = emotion
	_length = [0.83,1.1,1.46][mood]
	remaining = _length
	set_process(true)
	show()

func _process(delta: float) -> void:
	remaining = maxf(0,remaining-delta)
	if remaining == 0:
		hide()
		set_process(false)
	else:
		queue_redraw()

func _draw() -> void:
	var t := _length-remaining
	var ink := Color("361f34")
	var light := Color("ffebbd")
	var rose := Color("df4762")
	var scale_by := minf(smoothstep(0,.12,t),smoothstep(0,.18,remaining))
	var lift := roundf(4*sin(minf(t*7,PI)) + 2*t)
	draw_set_transform(Vector2(0,-lift),0,Vector2.ONE*scale_by)
	draw_rect(Rect2(-1,5,3,4),ink)
	for layer in 2:
		var fill := light if layer else ink
		draw_rect(Rect2(-9+layer,-5+layer,18-2*layer,10-2*layer),fill)
		draw_rect(Rect2(-7+layer,-7+layer,14-2*layer,14-2*layer),fill)
	draw_rect(Rect2(0,5,1,3),light)
	if mood == Mood.DELIGHT:
		for i in 6:
			var width: int = [3,4,4,3,2,1][i]
			draw_rect(Rect2(-width,i-3,width*2,1),rose)
		draw_rect(Rect2(-1,-3,2,1),light)
		draw_rect(Rect2(-3,-2,1,1),Color.WHITE)
		for side in [-1,1]:
			var x: float = side*(10+roundf(2*sin(t*10)))
			draw_rect(Rect2(x,-6,1,5),light)
			draw_rect(Rect2(x-2,-4,5,1),light)
		return
	for x in [-4,3]:
		if mood == Mood.THANKS or (x==3 and t>.23 and t<.39):
			draw_rect(Rect2(x-1,-1,3,1),ink)
			draw_rect(Rect2(x,-2,1,1),ink)
		else:
			draw_rect(Rect2(x,-2,1,2),ink)
		draw_rect(Rect2(x-1,1,3,1),rose)
	draw_rect(Rect2(-1,2,2,1),ink)
	for x in [-2,1]: draw_rect(Rect2(x,1,1,1),ink)
