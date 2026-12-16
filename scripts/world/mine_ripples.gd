extends Node2D
## One texel per terrain cell: water, lava, falling stream and solid mask.
var world: TileWorld
var field: Image
var tex: ImageTexture
var ink := ShaderMaterial.new()
var clock := 0.
var dirty := true
var trails := {}
var drops: Array = []
var dice := RandomNumberGenerator.new()

func setup(w: TileWorld) -> void:
	world = w
	dice.seed = 0xA178
	z_index = 11
	field = Image.create_empty(w.width,w.height,false,Image.FORMAT_RGBA8)
	for y in w.height:
		for x in w.width:
			if w.is_solid(x,y): field.set_pixel(x,y,Color.BLACK)
	w.topology_changed.connect(_mask)
	tex = ImageTexture.create_from_image(field)
	var plane := Sprite2D.new()
	plane.texture = tex
	plane.centered = false
	plane.scale = Vector2.ONE*TileWorld.TILE_SIZE
	ink.shader = preload("res://scripts/effects/mine_liquid.gdshader")
	plane.material = ink
	add_child(plane)
	plane.show_behind_parent = true

func _mask(p: Vector2i) -> void:
	var c := field.get_pixelv(p)
	c.a = 1. if world.is_solid(p.x,p.y) else 0.
	field.set_pixelv(p,c)
	dirty = true

func paint(p: Vector2i,v: int) -> void:
	var c := field.get_pixelv(p)
	c.r = maxf(v/64.,0)
	c.g = maxf(-v/64.,0)
	field.set_pixelv(p,c)
	dirty = true

func nearby(pos: Vector2) -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam!=null and cam.get_screen_center_position().distance_to(pos)<490.

func fall(p: Vector2i,v: int) -> void:
	trails[p] = Vector2(.09 if v>0 else .19,v)

func spray(pos: Vector2,cue: String,power: float) -> void:
	var steam := cue=="steam"
	var fire := cue=="magma"
	for i in (16 if steam else 10):
		if drops.size()>=136: return
		var vel := Vector2(dice.randf_range(-44,44),dice.randf_range(-105,-36))*power
		var life := dice.randf_range(.28,.67)
		if steam:
			vel*=.74
			life+=.25
		var color := Color("f3e1ce") if steam else (Color("ff9942") if fire else Color("94f2ff"))
		drops.append([pos+Vector2(dice.randf_range(-5,5),-8 if steam else 0),vel,life,life,color,steam])

func _process(delta: float) -> void:
	clock+=delta
	ink.set_shader_parameter("clock",clock)
	for p: Vector2i in trails.keys():
		var trail: Vector2 = trails[p]
		trail.x-=delta
		var c := field.get_pixelv(p)
		if trail.x<=0:
			trails.erase(p)
			c.b = 0
		else:
			trails[p] = trail
			c.b = (.5 if trail.y<0 else 0.)+.065+.43*absf(trail.y/64.)
		field.set_pixelv(p,c)
		dirty = true
	if dirty:
		tex.update(field)
		dirty = false
	if drops.is_empty(): return
	for i in range(drops.size()-1,-1,-1):
		var d: Array = drops[i]
		d[2]-=delta
		if d[2]<=0:
			drops.remove_at(i)
			continue
		if not d[5]: d[1].y+=290.*delta
		d[0]+=d[1]*delta
	queue_redraw()

func _draw() -> void:
	for d: Array in drops:
		var t: float = d[2]/d[3]
		var size := roundf(3.+8.*(1.-t)) if d[5] else 2.
		var color: Color = d[4]
		color.a=t*(.62 if d[5] else 1.)
		draw_rect(Rect2((d[0] as Vector2).round(),Vector2.ONE*size),color)
