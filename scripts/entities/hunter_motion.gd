extends Node2D
## Pixel sleeves follow two independent hands. All coordinates are measured
## from the soles, facing right. Only the hand sockets own contact points.
const GLOVE := preload("res://assets/sprites/characters/regent_tailor.png")
const SHADE := Color(.69,.71,.81)
const INK := Color("20192c")
var tailored := false
var rear := Node2D.new()
var shoulder := Vector2.ZERO
var wrist := Vector2.ZERO
var support := Vector2.ZERO
var cycle := 0.0
var running := false
var intent := 0.0
var lift := Vector2.ZERO
var hooked := false
var hook_target := Vector2.ZERO
var grip := ""
var reload := 0.0
var sleeve: Texture2D
var row := 0
var tilt := 0.0
var advance := 0.0
var free_hand := Vector2.ZERO


func _ready() -> void:
	add_child(rear)
	rear.z_index = -1
	rear.draw.connect(_draw_rear)


func setup(phase: float, moving: bool, breath: float) -> void:
	cycle = phase
	running = moving
	# Low on weight transfer, high on the passing step.
	lift = Vector2(0, .9*sin(phase*TAU*2.) if moving else breath)
	lean(0.,0.,0.)


func lean(angle: float, travel: float, weight: float) -> void:
	tilt = angle
	advance = travel
	intent = weight


func follow(origin: Vector2, hand: Vector2, other: Vector2) -> void:
	shoulder = origin
	wrist = hand
	support = other
	if reload>0. and grip in ["crossbow","matchlock","handcannon"]:
		support = other.lerp(wrist+Vector2(-3,5),reload)
	var stride := cos(TAU*cycle) if running else 0.0
	free_hand = shoulder + Vector2(5.0-10.0*stride,12.0-6.0*absf(stride))
	free_hand = free_hand.lerp(shoulder+Vector2(-8,6),intent)
	queue_redraw()
	rear.queue_redraw()


func _draw_rear() -> void:
	var end := free_hand
	if grip in ["shortbow","longbow"]: end = wrist
	elif grip in ["crossbow","handcannon","matchlock","spear","axe","mace"]: end = support
	if hooked: end = hook_target
	_arm(rear,shoulder+Vector2(4,1),end,SHADE)
	_glove(rear,end,SHADE)


func _draw() -> void:
	var bow := grip in ["shortbow","longbow"] and not hooked
	var hand := support if bow else wrist
	_arm(self,shoulder+Vector2(-2,0),hand,Color.WHITE)
	if bow: _glove(self,hand,Color.WHITE)
	if not hooked and grip in ["crossbow","handcannon","matchlock","spear","axe","mace"]:
		# Only the wrapped fingers cross the far side of the grip.
		var knuckles := support.round()
		draw_rect(Rect2(knuckles+Vector2(-2,-1),Vector2(5,4)),INK)
		draw_rect(Rect2(knuckles+Vector2(-1,-1),Vector2(3,3)),Color("673847"))
		draw_rect(Rect2(knuckles+Vector2(-1,-1),Vector2(3,1)),Color("ad7051"))


func _glove(layer: Node2D, point: Vector2, shade: Color) -> void:
	layer.draw_texture_rect_region(GLOVE,Rect2(point.round()-Vector2(3,3),Vector2(7,6)),Rect2(309,21,7,6),shade)


func _arm(layer: Node2D, root: Vector2, end: Vector2, shade: Color) -> void:
	# The elbow folds beneath the forearm on the draw. Dampen the pole near
	# the shoulder so a bowstring crossing it never inverts a sleeve.
	var axis := end-root
	var pole := Vector2(-axis.y,axis.x)/maxf(6.,axis.length())
	var fold := sqrt(maxf(0.,8.7*8.7-axis.length_squared()*.25))
	var elbow := root.lerp(end,.5)+pole*fold*smoothstep(0.,4.,fold)
	elbow = elbow.lerp(root+Vector2(-6,6),1.-smoothstep(-5.,3.,axis.x))
	if running and absf(axis.x) < 11.0 and axis.y > 5.0:
		# Let the elbow swing behind the ribs on the passing frame.
		elbow.x -= 2.0 * (1.0 - intent)
	var a := root.round()
	var b := elbow.round()
	var c := end.round()
	for outline in [true,false]:
		var color := INK if outline else (Color("393149") if tailored else Color("474765"))
		var width := 6 if outline else 4
		for pair in [[a,b],[b,c]]:
			var start: Vector2 = pair[0]
			var delta: Vector2 = pair[1]-start
			var n := maxi(1,int(maxf(absf(delta.x),absf(delta.y))))
			for i in n+1:
				var p := (start+delta*(float(i)/n)).round()
				layer.draw_rect(Rect2(p-Vector2.ONE*width*.5,Vector2.ONE*width),color*shade)
	if tailored:
		# Wool highlights along the upper seam, leather and brass at the wrist.
		for link in [[a,b],[b,c]]:
			var start:Vector2 = link[0]
			var span:Vector2 = link[1]-start
			var n:=maxi(1,int(maxf(absf(span.x),absf(span.y))))
			for i in n:
				var p:Vector2 = (start+span*float(i)/n).round()
				layer.draw_rect(Rect2(p-Vector2(1,1),Vector2.ONE),Color("59506b")*shade)
		layer.draw_rect(Rect2(a-Vector2(2,2),Vector2(4,3)),Color("49435f")*shade)
		layer.draw_rect(Rect2(a-Vector2(1,2),Vector2(2,1)),Color("756681")*shade)
		layer.draw_rect(Rect2(b-Vector2(2,1),Vector2(3,1)),Color("675676")*shade)
		var cuff := c.move_toward(b,3.).round()
		layer.draw_rect(Rect2(cuff-Vector2(2,1),Vector2(4,2)),Color("251c30")*shade)
		layer.draw_rect(Rect2(cuff-Vector2(2,1),Vector2(3,1)),Color("c08953")*shade)
	elif sleeve:
		# Two short patches retain the cuff and shoulder embroidery without
		# stretching the whole sleeve over a bent elbow.
		for pair in [[a,b,0],[b,c,9]]:
			var start: Vector2 = pair[0]
			var end_pt: Vector2 = pair[1]
			if start.distance_squared_to(end_pt)<4.: continue
			layer.draw_set_transform(start,start.angle_to_point(end_pt))
			layer.draw_texture_rect_region(sleeve,Rect2(-1,-6,10,14),Rect2(row*20+pair[2],0,10,14),shade)
		layer.draw_set_transform(Vector2.ZERO)
	else:
		layer.draw_rect(Rect2(b-Vector2(2,2),Vector2(3,1)),Color("9387a0")*shade)
		layer.draw_rect(Rect2(b-Vector2(2,1),Vector2(4,2)),Color("63566f")*shade)


func snapshot(parent: Node2D) -> void:
	var copy = get_script().new()
	for prop in ["tailored","shoulder","wrist","support","free_hand","grip","hooked","hook_target","sleeve","row","reload"]:
		copy.set(prop,get(prop))
	parent.add_child(copy)
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	copy.global_transform = global_transform
