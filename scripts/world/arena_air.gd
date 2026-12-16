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
	_draw_sconces()
	for i in 103:
		var u := fmod(clock*(.047+.009*(i%7))+i*.618,1.0)
		var x := fmod(i*.382,1.0)*rect.size.x+sin(clock*.65+i)*9
		var p := rect.position+Vector2(x,rect.size.y*(1-u))
		if not rect.has_point(p): continue
		var a := sin(u*PI)*(.46+.2*pressure)
		draw_rect(Rect2(p.round(),Vector2(1+i%2,1+i%3)),Color(ink.lightened(.3),a))
		if i%6==0: draw_circle(p,3,Color(ink,a*.21))
	for ledge in hall.shelves:
		_draw_themed_ledge(Vector2(ledge.x, hall.floor_row() - ledge.y) * 16.0, float(ledge.z) * 16.0, ledge.x)
	for gp in hall.grapple_points:
		var height := clampi(gp.y - 2, 4, 6)
		var row := hall.floor_row() - height
		var half_w := 2 if gp.x % 3 == 0 else 1
		_draw_themed_ledge(Vector2(gp.x - half_w, row) * 16.0, float(half_w * 2 + 1) * 16.0, gp.x)


func _draw_sconces() -> void:
	var row := hall.floor_row() - 4
	var base := hall.stone.darkened(0.35)
	var edge := hall.trim.darkened(0.1)
	var flame := hall.light.lerp(Color("#ffd898"), 0.55)
	for col in range(5, hall.room_tiles.x - 3, 7):
		var c := Vector2((col + 0.5) * 16.0, (row + 0.5) * 16.0)
		var flick := 0.84 + 0.16 * sin(clock * 4.3 + col * 1.7) + 0.14 * pressure
		# Soft warm radial wall halo
		draw_circle(c + Vector2(0, -1), 16.0 + pressure * 4.0, Color(flame, 0.08 * flick))
		draw_circle(c + Vector2(0, -1), 8.0, Color(flame, 0.18 * flick))
		# Wall iron bracket & gothic lantern cage
		draw_rect(Rect2(c + Vector2(-1, 3), Vector2(2, 8)), base)
		draw_rect(Rect2(c + Vector2(-4, 2), Vector2(8, 2)), edge)
		draw_rect(Rect2(c + Vector2(-3, -6), Vector2(6, 8)), Color(base, 0.72))
		draw_rect(Rect2(c + Vector2(-4, -8), Vector2(8, 2)), edge)
		draw_rect(Rect2(c + Vector2(-2, -10), Vector2(4, 2)), base)
		# Lantern core glow
		draw_rect(Rect2(c + Vector2(-2, -5), Vector2(4, 6)), Color(flame, 0.85 * flick))
		draw_rect(Rect2(c + Vector2(-1, -4), Vector2(2, 3)), Color(1.0, 0.97, 0.88, 0.92))
		# Cage bars
		draw_line(c + Vector2(-3, -6), c + Vector2(-3, 2), edge, 1.0)
		draw_line(c + Vector2(3, -6), c + Vector2(3, 2), edge, 1.0)


func _draw_themed_ledge(p: Vector2, width: float, seed_x: int) -> void:
	var lit := 0.52 + 0.16 * sin(clock * 1.9 + seed_x) + 0.25 * pressure
	var body := hall.stone.darkened(0.28)
	var hi := hall.trim.lightened(0.22)
	var deep := hall.stone.darkened(0.72)
	# Under-ledge contact shadow + sculpted stone slab over generic grey platform tile
	draw_rect(Rect2(p + Vector2(2, 5), Vector2(width - 4, 3)), Color(0.02, 0.01, 0.04, 0.52))
	draw_rect(Rect2(p + Vector2(0, 0), Vector2(width, 6)), body)
	draw_line(p, p + Vector2(width, 0), hi, 1.0)
	draw_line(p + Vector2(0, 1), p + Vector2(width, 1), Color(ink.lightened(0.25), lit * 0.55), 1.0)
	draw_line(p + Vector2(0, 5), p + Vector2(width, 5), deep, 1.0)
	# Repeating corbel blocks along the underside
	var bx := 10.0
	while bx < width - 10.0:
		draw_rect(Rect2(p + Vector2(bx, 5), Vector2(4, 3)), body.darkened(0.2))
		draw_rect(Rect2(p + Vector2(bx + 1, 2), Vector2(2, 2)), Color(hi, 0.32))
		bx += 16.0
	# Boss-specific ornamental trim & end-caps
	match hall.boss_kind:
		"mini_spider_queen":
			# Woven silver-violet silk strands draping beneath the ledge
			var spans := maxi(2, int(width / 24.0))
			var step := (width - 8.0) / float(spans)
			for s in spans:
				var x0 := p.x + 4.0 + s * step
				var xm := x0 + step * 0.5
				var x1 := x0 + step
				var sag := 6.0 + float((seed_x + s) % 3) * 2.5
				var pts := PackedVector2Array([
					Vector2(x0, p.y + 5), Vector2(xm, p.y + 5 + sag), Vector2(x1, p.y + 5)
				])
				draw_polyline(pts, Color(ink.lightened(0.35), 0.45 * lit), 1.0)
			for side: float in [2.0, width - 6.0]:
				var q := p + Vector2(side, 0)
				draw_rect(Rect2(q, Vector2(4, 7)), deep)
				draw_rect(Rect2(q + Vector2(1, 1), Vector2(2, 3)), Color(ink.lightened(0.45), lit))
				draw_line(q + Vector2(2, 7), q + Vector2(2, 13), Color(ink, lit * 0.45), 1.0)
		"mini_fungal_colossus":
			# Mossy fungal cap top edge + glowing cyan-emerald gill ribs & swaying tendrils
			draw_line(p + Vector2(1, 0), p + Vector2(width - 1, 0), Color("#c6a04e", 0.85), 2.0)
			var gx := 6.0
			while gx < width - 6.0:
				var sway := sin(clock * 2.2 + gx * 0.25 + seed_x) * 1.5
				draw_line(p + Vector2(gx, 5), p + Vector2(gx + sway, 10 + fmod(gx, 4.0)), Color(ink, 0.50 * lit), 1.0)
				gx += 9.0
			for side: float in [2.0, width - 6.0]:
				var q := p + Vector2(side, 1)
				draw_circle(q + Vector2(2, 3), 4.0, Color(ink, 0.22 * lit))
				draw_rect(Rect2(q + Vector2(1, 1), Vector2(2, 3)), Color("#e8ffaa", lit))
		"mini_crimson_duke":
			# Gilded gothic balustrade rail + crimson velvet tassels & ruby end-finials
			draw_line(p + Vector2(2, 0), p + Vector2(width - 2, 0), Color("#e5be74", 0.9), 1.0)
			draw_rect(Rect2(p + Vector2(4, 2), Vector2(width - 8, 2)), Color("#5a1626"))
			for side: float in [2.0, width - 6.0]:
				var q := p + Vector2(side, -1)
				draw_rect(Rect2(q, Vector2(4, 7)), Color("#3b1c24"))
				draw_rect(Rect2(q + Vector2(1, 1), Vector2(2, 3)), Color("#ff6b86", lit))
				draw_line(q + Vector2(2, 7), q + Vector2(2, 12), Color("#c89d58", 0.7), 1.5)
		_:
			# Boss Warden: carved obsidian-bronze altar slab with glowing gold & storm runes
			draw_line(p + Vector2(2, 0), p + Vector2(width - 2, 0), Color("#d8b674", 0.85), 1.0)
			var rx := 10.0
			while rx < width - 10.0:
				draw_rect(Rect2(p + Vector2(rx, 2), Vector2(5, 1.5)), Color(ink.lightened(0.35), 0.72 * lit))
				rx += 12.0
			for side: float in [2.0, width - 6.0]:
				var q := p + Vector2(side, -1)
				draw_rect(Rect2(q, Vector2(4, 7)), Color("#2b2634"))
				draw_rect(Rect2(q + Vector2(1, 1), Vector2(2, 3)), Color("#ffe4a0", lit))
				draw_circle(q + Vector2(2, 2), 4.5, Color(ink, 0.22 * lit))
