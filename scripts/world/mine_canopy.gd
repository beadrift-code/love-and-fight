extends Node2D
## Sparse roots and mineral seams behind the playable layer. Re-sample only the camera window.
var world: TileWorld
var layout_seed: int
var middle: int
var lower: int
var clock := 0.0
var next_frame := 0.0

func install(map: TileWorld, seed_value: int, crypt_y: int, deep_y: int) -> void:
	world = map
	layout_seed = seed_value
	middle = crypt_y
	lower = deep_y
	z_index = -4
	world.add_child(self)
	set_process(DisplayServer.get_name()!="headless")

func _process(delta: float) -> void:
	clock += delta
	if clock < next_frame: return
	next_frame = clock+0.10
	queue_redraw()

func supports(x: int,y: int) -> bool:
	return world.get_tile(x,y-1) in [TileWorld.T_STONE,TileWorld.T_DIRT,TileWorld.T_MOSS_COBBLE,TileWorld.T_FUNGAL_ROCK,TileWorld.T_ABYSS_OBSIDIAN] and world.get_tile(x,y)==TileWorld.T_EMPTY and world.get_tile(x,y+1)==TileWorld.T_EMPTY

func _draw() -> void:
	if not is_instance_valid(world): return
	var bounds := get_canvas_transform().affine_inverse()*get_viewport_rect()
	var start := world.world_to_tile(bounds.position)-Vector2i(2,3)
	var stop := world.world_to_tile(bounds.end)+Vector2i(3,2)
	for y in range(maxi(10,start.y),mini(world.height-1,stop.y)):
		var depth := 2 if y>=lower else (1 if y>=middle else 0)
		var offset := posmod(hash(Vector2i(layout_seed,y)),3)
		for x in range(maxi(0,start.x/3)*3+offset,mini(world.width,stop.x),3):
			if not supports(x,y): continue
			var value := absi(hash(Vector3i(x,y,layout_seed)))
			var anchor := Vector2(x*16+8,y*16)
			if depth==0: _roots(anchor,value)
			else: _clusters(anchor,value,depth==2)

func _roots(at: Vector2, value: int) -> void:
	for j in 5:
		var pos := at+Vector2(j*3-6,-1)
		var length := 4+posmod(value>>(j*3),16)
		for i in length:
			var sway := roundf(sin(i*.41+j*.8+clock*.48)*i*.13)
			var p := pos+Vector2(sway,i)
			draw_rect(Rect2(p,Vector2(1,1)),Color("293444"))
			if (i+value+j)%4==0:
				var side := -1 if (i+j*2)%8<4 else 1
				draw_line(p,p+Vector2(2*side,2),Color("3f6960"),2)
				draw_rect(Rect2(p+Vector2(side,1),Vector2.ONE),Color("819663"))
		if j==2:
			var t := fmod(clock*.44+posmod(value,13)*.07,1.0)
			draw_rect(Rect2(pos+Vector2(0,length+roundf(14*t*t)),Vector2(1,2)),Color("b2f4ff",.8*(1-t)))

func _clusters(at: Vector2,value: int,deep: bool) -> void:
	var edge := Color("b05352" if deep else "8076ba")
	var core := Color("552538" if deep else "393455")
	for i in 4:
		var h := 5+posmod(value>>(i*4),13)
		var x := at+Vector2(i*4-6,0)
		var end := x+Vector2(roundf((i-1.5)*2),h)
		draw_colored_polygon(PackedVector2Array([x-Vector2(4,0),x+Vector2(3,0),end]),Color("201c30"))
		draw_colored_polygon(PackedVector2Array([x-Vector2(2,0),x+Vector2(1,0),end-Vector2(0,2)]),core)
		draw_line(x-Vector2(2,0),end-Vector2(0,2),edge)
		if i==1:
			var t := pow(maxf(0.0,sin(clock*1.8+value%49)),6.0)
			draw_rect(Rect2(end-Vector2(1,3),Vector2(2,2)),Color("ffbb69" if deep else "cfb7ff",t))
