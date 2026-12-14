extends Node2D
## West stair on the manor facade. Every finished commission leaves an
## exterior detail, even with the terrace screen closed.
const Invest := preload("res://scripts/data/estate_terrace.gd")
const ART := preload("res://assets/sprites/terrace/works.png")
const GATE := preload("res://assets/sprites/furniture/furn_glow_lantern.png")
var time := 0.0
var _glimmer := 0.0
var _check_left := 0.0
var _lit := false


func _ready() -> void:
	texture_filter=TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	time+=delta
	_glimmer=maxf(0,_glimmer-delta)
	_check_left-=delta
	if not _lit and _check_left<=0 and not AudioManager.reduce_flash:
		_check_left=.5
		_lit=GameState.has_guide_hint("terrace_door")
		var point := get_global_transform_with_canvas()*Vector2(0,-48)
		if not _lit and get_viewport_rect().grow(-32).has_point(point) and get_parent().get_parent() is HomesteadScene:
			var street := get_parent().get_parent() as HomesteadScene
			if street.hud.visible and Invest.IDS.any(func(id): return Invest.quote(id).ok):
				_lit=GameState.mark_guide_hint("terrace_door")
				_glimmer=2.2
	queue_redraw()


func _draw() -> void:
	var garden := Invest.built("garden")
	var gild := Invest.built("cabinet")
	var sky := Invest.built("orrery")
	if garden: draw_texture_rect_region(ART,Rect2(-43,-86,86,86),Rect2(0,0,336,336))
	else:
		for x in [-22,22]:
			draw_texture_rect(GATE,Rect2(x-10,-29,20,29),false)
	if gild:
		for s in [-1,1]:
			draw_texture_rect_region(ART,Rect2(s*45-16,-37,32,37),Rect2(336,0,336,336))
			draw_circle(Vector2(s*45,-18),2.5,Color("#ffcc69"))
	var y := -114 if garden else -82
	if not garden:
		for x in [-18,18]:
			draw_rect(Rect2(x,-66,2,18),Color("#512f28"))
			for dy in range(-66,-47,4): draw_rect(Rect2(x,dy,2,2),Color("#daa762"))
		draw_rect(Rect2(-23,-50,48,3),Color("#3a2230"))
		draw_rect(Rect2(-22,-50,46,1),Color("#eca957"))
		draw_rect(Rect2(-19,-53,40,3),Color("#975f37"))
	draw_texture_rect_region(ART,Rect2(-17,y,34,34),Rect2(672,0,336,336),Color.WHITE if sky else Color("#f6dbb2"))
	if _glimmer>0:
		for side in [-1,1]:
			var star := Vector2(side*22,roundf(y+12+sin(time*5)*5))
			var glow := Color("#ffeab3",minf(1,_glimmer*2))
			draw_rect(Rect2(star-Vector2(1,5),Vector2(2,10)),glow)
			draw_rect(Rect2(star-Vector2(4,1),Vector2(8,2)),glow)
	if sky:
		for k in 5:
			var a := time*.89+k*TAU/5
			var p := Vector2(23*cos(a),y+16+11*sin(a)).round()
			draw_rect(Rect2(p-Vector2(1,0),Vector2(3,1)),Color("#ffe39a"))
			draw_rect(Rect2(p-Vector2(0,1),Vector2(1,3)),Color("#d5f5ff"))
