extends Node2D
## West stair on the manor facade. Every finished commission leaves an
## exterior detail, even with the terrace screen closed.
const Invest := preload("res://scripts/data/estate_terrace.gd")
const ART := preload("res://assets/sprites/terrace/works.png")
const GATE := preload("res://assets/sprites/furniture/furn_glow_lantern.png")
var time := 0.0


func _ready() -> void:
	texture_filter=TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	time+=delta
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
	if sky:
		for k in 5:
			var a := time*.89+k*TAU/5
			var p := Vector2(23*cos(a),y+16+11*sin(a)).round()
			draw_rect(Rect2(p-Vector2(1,0),Vector2(3,1)),Color("#ffe39a"))
			draw_rect(Rect2(p-Vector2(0,1),Vector2(1,3)),Color("#d5f5ff"))
