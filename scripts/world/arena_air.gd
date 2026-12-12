extends Node2D
## The arena owns both layers, including when a room is revisited.
const PALETTES := {"mini_spider_queen":"bc7cff","mini_fungal_colossus":"48fbc5","mini_crimson_duke":"ff4265","boss_warden":"5fbaff"}
var hall: BossArena
var haze := ShaderMaterial.new()
var ink: Color
var rect: Rect2
var clock := 0.0
var pressure := 0.0
var next_draw := 0.0

func install(room: BossArena) -> void:
	hall = room
	ink = Color(PALETTES[room.boss_kind])
	rect = Rect2(32,32,(room.room_tiles.x-4)*16,(room.floor_row()-2)*16)
	var sky := ColorRect.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.position = rect.position
	sky.size = rect.size
	sky.z_index = -3
	haze.shader = preload("res://scripts/effects/arena_atmosphere.gdshader")
	haze.set_shader_parameter("extent",rect.size)
	haze.set_shader_parameter("tint",ink)
	sky.material = haze
	room.add_child(sky)
	z_index = 1
	room.add_child(self)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	clock += delta
	var boss := hall.boss
	var active := is_instance_valid(boss) and boss.hp>0
	var target := 0.0
	if active:
		var body := boss._spr
		var second := is_instance_valid(boss.arena_form)
		if second:
			body = boss.arena_form._tower if boss.kind=="mini_fungal_colossus" else boss.arena_form._sprite
			target = boss.arena_form._regalia.power
		elif body.frame_coords.x in [4,5,7,8,9]:
			target = 1.0
		var focus := to_local(body.to_global(body.get_rect().get_center()))
		haze.set_shader_parameter("focus",(focus-rect.position)/rect.size)
		haze.set_shader_parameter("stage",float(second))
	pressure = lerpf(pressure,target,1.0-exp(-9*delta))
	haze.set_shader_parameter("charge",pressure)
	haze.set_shader_parameter("presence",float(active))
	haze.set_shader_parameter("clock",clock)
	if clock>=next_draw:
		next_draw = clock+0.05
		queue_redraw()

func _draw() -> void:
	for i in 103:
		var u := fmod(clock*(.047+.009*(i%7))+i*.618,1.0)
		var x := fmod(i*.382,1.0)*rect.size.x+sin(clock*.65+i)*9
		var p := rect.position+Vector2(x,rect.size.y*(1-u))
		if not rect.has_point(p): continue
		var a := sin(u*PI)*(.46+.2*pressure)
		draw_rect(Rect2(p.round(),Vector2(1+i%2,1+i%3)),Color(ink.lightened(.3),a))
		if i%6==0: draw_circle(p,3,Color(ink,a*.21))
	for ledge in hall.shelves:
		var p := Vector2(ledge.x,hall.floor_row()-ledge.y)*16
		var width := ledge.z*16
		var lit := .42+.18*sin(clock*1.7+ledge.x)+.27*pressure
		draw_rect(Rect2(p,Vector2(width,1)),Color(ink,lit))
		for side in [0,width-4]:
			var q := p+Vector2(side,1)
			draw_rect(Rect2(q,Vector2(4,4)),Color("3b2637"))
			draw_rect(Rect2(q+Vector2(1,1),Vector2(2,2)),Color("ffcf88"))
			for j in 3:
				draw_line(q+Vector2(2,6+j*2),q+Vector2(2,7+j*2),Color(ink,lit*(1.0-j*.25)),3-j)
