extends Node2D
## Native colonies, animated cave fauna and bridge silhouettes behind the hunter.
var world: TileWorld
var layout_seed: int
var middle: int
var lower: int
var clock := 0.0
var next_frame := 0.0
const HALLS := preload("res://scripts/world/mine_galleries.gd").HALLS
const GLOW := [Color("a9f582"),Color("53faff"),Color("ff6838")]
var colonies: Dictionary[Vector2i,int] = {}
var bridges: Array[Vector2i] = []

func install(map: TileWorld, seed_value: int, crypt_y: int, deep_y: int) -> void:
	world = map
	layout_seed = seed_value
	middle = crypt_y
	lower = deep_y
	z_index = -2
	world.add_child(self)
	# Seed only the original geology. Digging or placing a block can uproot a
	# colony, but placing one's own platform never creates free illumination.
	for x in range(4,mini(157,world.width-2)):
		var last := -10
		for y in range(14,world.height-3):
			var h: Vector4i = HALLS[_tier(y)]
			var sill := absi(y+1-h.y)<=1 and absi(x-h.x)<h.z
			var id := world.get_tile(x,y+1)
			if id==TileWorld.T_PLATFORM and absi(x-h.x)<=h.z and y<h.y+1 and y>h.y-h.w:
				bridges.append(Vector2i(x,y+1))
			if y-last<4 or (not sill and id not in [TileWorld.T_DIRT,TileWorld.T_STONE,TileWorld.T_MOSS_COBBLE,TileWorld.T_FUNGAL_ROCK,TileWorld.T_ABYSS_OBSIDIAN]): continue
			var key := absi(hash(Vector3i(x,y,layout_seed)))
			if key%(5 if sill else 9)!=0: continue
			if not (world.is_solid(x,y+1) or world.is_platform(x,y+1)): continue
			if world.get_tile(x,y)!=0 or world.get_tile(x,y-1)!=0: continue
			var cell := Vector2i(x,y)
			if colonies.has(cell+Vector2i.LEFT) or colonies.has(cell+Vector2i(-1,1)) or colonies.has(cell+Vector2i(-1,-1)): continue
			colonies[cell] = key
			world.growth_lights[cell] = GLOW[_tier(y)]*(.88 if sill else .62)
			last = y
	world.topology_changed.connect(_uproot)
	set_process(DisplayServer.get_name()!="headless")

func _tier(y: int) -> int:
	return 2 if y>=lower else (1 if y>=middle else 0)

func _uproot(changed: Vector2i) -> void:
	for delta in [-1,0,1]:
		var cell := changed+Vector2i(0,delta)
		if colonies.erase(cell): world.growth_lights.erase(cell)
	queue_redraw()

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
	for cell: Vector2i in bridges:
		if cell.x<start.x or cell.x>=stop.x or cell.y<start.y-16 or cell.y>=stop.y+24: continue
		if world.is_platform(cell.x,cell.y): _support(cell)
	for cell: Vector2i in colonies:
		if cell.x<start.x or cell.y<start.y or cell.x>=stop.x or cell.y>=stop.y: continue
		_bloom(Vector2(cell.x*16+8,cell.y*16+16),colonies[cell],_tier(cell.y))
	for y in range(maxi(10,start.y),mini(world.height-1,stop.y)):
		var depth := 2 if y>=lower else (1 if y>=middle else 0)
		var offset := posmod(hash(Vector2i(layout_seed,y)),3)
		for x in range(maxi(0,start.x/3)*3+offset,mini(160,mini(world.width,stop.x)),3):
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
			var root := world.world_to_tile(at)
			var rows := 1
			while rows<12 and not world.is_solid(root.x,root.y+rows) and not world.is_platform(root.x,root.y+rows):
				rows+=1
			var t := fmod(clock*.44+posmod(value,13)*.07,1.0)
			var drop := float(rows*16-length)
			var falling := clampf((t-.39)/.46,0.,1.)
			var water := Color("b2f4ff",.78)
			if t<.85:
				draw_rect(Rect2(pos+Vector2(0,length+roundf(drop*falling*falling)),Vector2(1,2)),water)
			elif rows<12:
				var splash := (t-.85)/.15
				for side in [-1,1]:
					var ripple := Vector2(side*(1.+6.*splash),rows*16.-4.*sin(PI*splash)).round()
					draw_rect(Rect2(pos+ripple,Vector2(2,1)),Color(water,1.-splash))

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


func _support(cell: Vector2i) -> void:
	var base := Vector2(cell*16)
	var iron := Color("241d29")
	draw_rect(Rect2(base,Vector2(16,6)),iron)
	draw_rect(Rect2(base+Vector2(0,4),Vector2(15,1)),Color("78554a"))
	var walkway: bool = cell.y>=HALLS[_tier(cell.y)].y-2
	if (not walkway or cell.x%4!=0) and world.is_platform(cell.x-1,cell.y) and world.is_platform(cell.x+1,cell.y): return
	var at := base+Vector2(8,4)
	# Anchor braces to the live floor. Long drops get hanging spans instead
	# of posts ending in mid-air. Re-evaluate after the player digs.
	if walkway:
		for depth in range(1,10):
			if not world.is_solid(cell.x,cell.y+depth): continue
			var height := depth*16-3
			draw_rect(Rect2(at-Vector2(3,0),Vector2(7,height)),iron)
			draw_rect(Rect2(at-Vector2(2,0),Vector2(1,height)),Color("70483a"))
			for side in [-1,1]:
				if world.is_platform(cell.x+side,cell.y):
					draw_line(at+Vector2(side*16,0),at+Vector2(0,mini(height,17)),iron,4)
			return
	var y := cell.y-1
	while y>maxi(9,cell.y-24) and not world.is_solid(cell.x,y) and not world.is_platform(cell.x,y): y-=1
	if not world.is_solid(cell.x,y) and not world.is_platform(cell.x,y): return
	for dy in range(0,(cell.y-y)*16,7):
		var link := at-Vector2(0,dy)
		draw_rect(Rect2(link-Vector2(2,5),Vector2(4,8)),iron,false,1.)
		draw_rect(Rect2(link-Vector2(2,4),Vector2(1,3)),Color("a28a64"))

func _bloom(at: Vector2, key: int, tier: int) -> void:
	var color: Color = GLOW[tier]
	var beat := .5+.5*sin(clock*(1.2+tier*.34)+key%23)
	var glow := at-Vector2(0,11)
	var r := 28.+10.*beat
	draw_texture_rect(world._light_tex,Rect2(glow-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(color,.26+.14*beat))
	var span := 1+key%2
	for i in range(-span,span+1):
		var h := 6 + (key>>((i+2)*4))%14 + (2-absi(i))*(2+key%7)
		if tier==1:
			h = roundi(h*(.53+.33*((key>>8)%4)))
			if i!=0: h = maxi(5,h-5)
		var stem := at+Vector2(i*4,0)
		var tip := stem+Vector2(i*(2+key%3),-h)
		match tier:
			0: _fern(stem,tip,color)
			1: _cap(stem,tip,color,i,key)
			2: _spire(stem,tip,color,i)
	# Moths flush from a lit frond, a cap releases pollen or a vent sheds sparks.
	var startle := 0.
	if world.sight and world.sight.observer.distance_to(glow)<100.:
		var distance := world.sight.observer.distance_to(glow)
		if world.sight.sees(world,glow):
			startle = 1.-smoothstep(18.,96.,distance)
	if tier!=1 and key%3!=0:
		var angle := clock*1.9+key%37
		var wing := 1.+roundf(absf(sin(clock*11.+key%19))*3.)
		var flight := Vector2(sin(angle)*(12.+14.*startle),-24.+cos(angle*1.8)*6.-37.*startle)
		var moth := glow+flight.round()
		for side in [-1,1]:
			draw_line(moth,moth+Vector2(side*wing,-wing),color.lightened(.23),2)
			draw_rect(Rect2(moth+Vector2(side*2,0),Vector2(2,2)),color)
		draw_rect(Rect2(moth-Vector2.ONE,Vector2(2,4)),Color("302339"))
	# Fireflies hover, spores drift upwards, hot cinders accelerate.
	for i in 5:
		var phase := fmod(clock*(.24+.04*i)+posmod(key>>i,32)*.03125,1.)
		var a := float(key%31)+i*4.2+phase*TAU
		var height := 29.+8.*sin(a) if tier==0 else 14.+54.*(phase if tier==1 else phase*phase)
		var px := glow+Vector2((14.+9.*startle)*sin(a*.7)+i*6.-12.,-height-18.*startle).round()
		var intensity := sin(phase*PI)
		draw_rect(Rect2(px-Vector2.ONE,Vector2(3,3)),Color(color,.24*intensity))
		draw_rect(Rect2(px,Vector2(1,2 if tier==2 else 1)),Color(color.lightened(.6),intensity))

func _fern(base: Vector2, tip: Vector2, color: Color) -> void:
	draw_line(base,tip,Color("386345"),2)
	for i in range(2,9):
		var p := base.lerp(tip,i*.11).round()
		var side := -1 if i%2 else 1
		var leaf := p+Vector2(side*(5-i/3),-3)
		draw_line(p,leaf,Color("1c372f"),4)
		draw_line(p,leaf,Color("5fa862").lerp(color,(i-2)*.1),2)
	draw_rect(Rect2(tip-Vector2.ONE,Vector2(2,3)),Color("efffb9"))

func _cap(base: Vector2, tip: Vector2, color: Color, i: int, key: int) -> void:
	var edge := Color("102439")
	var cultivar := (key>>12)%3
	var tint := color.lerp(Color("bd84ff"),float((key>>9)%7)*.14)
	var width := (7+key%5) if i==0 else (3+(key>>absi(i))%4)
	var height := maxi(3,roundi(width*(.48+.39*cultivar)))
	draw_line(base,tip,edge,5)
	draw_line(base,tip,Color("6e689f"),3)
	draw_line(base-Vector2.RIGHT,tip-Vector2.RIGHT,tint)
	for row in range(-height,3):
		var u := absf(float(row)/height)
		var dx := roundi(width*sqrt(maxf(0.,1.-u*u)))
		if row>0: dx=roundi(width*(1.-row*.29))
		var ink := Color("222458").lerp(tint,.24+.71*u)
		if row>0: ink=Color("715497")
		if row==0 or row==1: ink=tint.lightened(.38)
		draw_rect(Rect2(tip+Vector2(-dx-1,row),Vector2(dx*2+3,1)),edge)
		draw_rect(Rect2(tip+Vector2(-dx,row),Vector2(dx*2+1,1)),ink)
	if i==0:
		for j in 4:
			var fleck := Vector2((key>>(j*3))%width-width/2,-2-j%(height-2))
			draw_rect(Rect2(tip+fleck,Vector2(2,1)),Color("ccffff"))
		if cultivar==0:
			for side in [-1,1]:
				var end := tip+Vector2(side*(width-3),1)
				var length := 4+(key>>5)%7
				draw_rect(Rect2(end,Vector2(1,length)),tint.darkened(.4))
				draw_rect(Rect2(end+Vector2(0,length),Vector2(1,2)),tint.lightened(.6))

func _spire(base: Vector2, tip: Vector2, color: Color, i: int) -> void:
	var shoulder := base.lerp(tip,.71).round()
	var w := Vector2(5-absi(i),0)
	draw_colored_polygon(PackedVector2Array([base-w,shoulder-w,tip,shoulder+w,base+w]),Color("400e27"))
	draw_colored_polygon(PackedVector2Array([base,shoulder-w,tip,shoulder]),Color("c33a3c"))
	draw_colored_polygon(PackedVector2Array([shoulder-w,tip,shoulder+w]),color)
	draw_line(shoulder-w,tip,Color("ffe9a4"),2)
	draw_line(tip,base,Color("ff9453"))
