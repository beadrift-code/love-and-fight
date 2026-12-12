extends Node2D
## A 2:1 floor shared by picking, movement, drawing order and furniture placement.
const Layout := preload("res://scripts/world/manor_layout.gd")
const PEOPLE := ["player","vivian","arachne","luna","ignis","celine"]
const WALL_HEIGHT := Vector2(0,75)
const GRID := preload("res://scripts/data/manor_projection.json")
const FURNITURE := preload("res://assets/sprites/furniture/manor_isometric.png")
static var half_tile := Vector2(GRID.data.tile_width, GRID.data.tile_height) * 0.5
const AXIAL := preload("res://assets/sprites/characters/manor_axial.png")
const SIDE_SEATS := preload("res://assets/sprites/characters/manor_side_seats.png")
const SEAT_FRONTS := preload("res://assets/sprites/furniture/manor_seat_fronts.png")
# Hip registration in each 50 × 54 seated cel, measured on the pelvis.
const HIP := [Vector2(18,41),Vector2(18,41),Vector2(21,41),Vector2(18,43),Vector2(18,41),Vector2(19,42)]
const ORIGIN := Vector2(320,99)
var active_room := true
var room := 0
var actor := Vector2(8.5,8.5)
var facing := Vector2(1,1)
var resident := ""
var guest := Vector2(5,5)
var guest_face := Vector2(1,1)
var guest_pose := 0
var player_pose := 0
var guest_target: Dictionary = {}
var seated: Dictionary = {}
var seat_blend := 0.0
var gesture := 0.0
var route := PackedVector2Array()
var visit_clock := 0.0
var time := 0.0
var gait := 0.0
var guest_gait := 0.0
var edit := false
var ghost: Dictionary = {}
var ghost_ok := false
var ghost_children: Array[Dictionary] = []
var carried: Array[int] = []
var art: Dictionary = {}
var hit_mask: BitMap
var wall: Texture2D

static func project(p: Vector2) -> Vector2:
	return ORIGIN + Vector2((p.x-p.y)*half_tile.x,(p.x+p.y)*half_tile.y)

static func ground(screen: Vector2) -> Vector2:
	var v := (screen-ORIGIN)/half_tile
	return Vector2(v.x+v.y,v.y-v.x)*0.5

func load_room(index: int) -> void:
	room = index
	actor = Vector2(8.5,8.5)
	seated = {}
	player_pose = 0
	guest_pose = 0
	guest_target = {}
	seat_blend = 0
	gesture = 0
	route.clear()
	visit_clock = 0.4
	var theme := "manor_stone"
	resident = ""
	if room < GameState.lair_rooms.size():
		var desc: Dictionary = GameState.lair_rooms[room]
		theme = desc.wallpaper
		var who := str(desc.resident_id)
		if who in PEOPLE and who != "player": resident = who
		if room == 1 and who.is_empty() and GameState.girls_state.get("vivian",{}).get("status") == "visiting":
			resident = "vivian"
	wall = load("res://assets/sprites/furniture/room_%s.png"%theme) as Texture2D
	var items := Layout.pieces(room)
	guest = Vector2(5.5,4.5)
	if not Layout.walkable(guest,items):
		for y in 9:
			for x in 9:
				var cell := Vector2(x+0.5,y+0.5)
				if Layout.walkable(cell,items):
					guest = cell
					break
			if Layout.walkable(guest,items): break
	queue_redraw()

func tick(delta: float, motion: Vector2) -> void:
	time += delta
	gesture = maxf(0,gesture-delta)
	seat_blend = move_toward(seat_blend,1.0 if guest_pose == 2 else 0.0,delta*4)
	var items := Layout.pieces(room)
	if motion != Vector2.ZERO:
		if not seated.is_empty():
			seated = {}
			player_pose = 0
		var step := (ground(ORIGIN+motion)-ground(ORIGIN)).normalized()*delta*3.4
		var prev := actor
		for part in [Vector2(step.x,0),Vector2(0,step.y)]:
			if Layout.walkable(actor+part,items,room): actor += part
		facing = motion.normalized()
		gait = gait+delta*8 if actor != prev else 0
	else: gait = 0
	if not resident.is_empty() and not edit:
		visit_clock -= delta
		if not route.is_empty():
			var d := route[0]-guest
			var screen := project(route[0])-project(guest)
			if screen.length_squared()>0.001: guest_face = screen.normalized()
			guest = guest.move_toward(route[0],delta*2.25)
			guest_gait += delta*7
			if d.length()<0.08: route.remove_at(0)
			if route.is_empty():
				guest_pose = 0 if guest_target.is_empty() else (2 if Layout.is_seat(guest_target) else 3)
				if not guest_target.is_empty():
					var toward := project(Layout.point(guest_target))-project(guest)
					if toward.length_squared()>0.001: guest_face = toward.normalized()
				guest_gait = 0
				visit_clock = 3.5
		elif visit_clock <= 0: plan_visit(items)
	queue_redraw()

func plan_visit(items: Array[Dictionary]) -> void:
	var personal := {"vivian":Layout.CABINET,"arachne":"furn_spider_loom","luna":"furn_alchemy_shelf","ignis":"furn_treasure_chest_decor","celine":"furn_star_altar"}
	var seek_seat := guest_target.is_empty() or not Layout.is_seat(guest_target)
	var personal_id: String = personal.get(resident,Layout.CABINET)
	guest_pose = 0
	guest_gait = 0
	visit_clock = 3
	var nav := AStarGrid2D.new()
	nav.region = Rect2i(0,0,10,10)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.update()
	for x in 10:
		for y in 10: nav.set_point_solid(Vector2i(x,y),not Layout.walkable(Vector2(x+0.5,y+0.5),items))
	for p in items:
		if p == seated: continue
		if seek_seat and not Layout.is_seat(p): continue
		if not seek_seat and p.furn_id != personal_id: continue
		var destination := Vector2i(Layout.point(p))
		var sides: Array[Vector2i] = [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP]
		if Layout.is_seat(p):
			sides = [Vector2i(Layout.rotate_offset(Vector2.DOWN,int(p.get("turn",0))))]
		for side in sides:
			var end := destination+side
			if not nav.region.has_point(end) or nav.is_point_solid(end): continue
			var path := nav.get_id_path(Vector2i(guest),end)
			if path.is_empty(): continue
			guest_target = p
			route.clear()
			for cell in path: route.append(Vector2(cell)+Vector2(0.5,0.5))
			return
	guest_target = {}
	# A resident can still stroll through a newly opened or sparsely furnished room.
	for offset in [Vector2i(2,1),Vector2i(-2,1),Vector2i(1,-2),Vector2i(-1,-2)]:
		var goal := Vector2i(guest)+Vector2i(offset)
		if not nav.region.has_point(goal) or nav.is_point_solid(goal): continue
		var path := nav.get_id_path(Vector2i(guest),goal)
		if path.size()<2: continue
		for cell in path: route.append(Vector2(cell)+Vector2(0.5,0.5))
		break

func near_door() -> int:
	var entries := Layout.doors(room)
	for id: int in entries:
		if id < Layout.BEDROOM and not GameState.lair_rooms[id].unlocked: continue
		if actor.distance_to(entries[id]) < 1.35: return id
	return -1

static func seat_direction(chair: Dictionary) -> Vector2:
	var forward := Layout.rotate_offset(Vector2.DOWN,int(chair.get("turn",0)))
	return (project(forward)-ORIGIN).normalized()

func seat_ground(chair: Dictionary) -> Vector2:
	return project(Layout.point(chair))

func door_near() -> bool:
	return actor.distance_to(Vector2(8.5,8.5)) < 1.25

func guest_feet() -> Vector2:
	if guest_pose == 2 and not guest_target.is_empty(): return project(guest).lerp(seat_ground(guest_target),seat_blend)
	return project(guest)

func texture_for(id: String, turn := 0) -> AtlasTexture:
	var angle := posmod(turn,4)
	var key := "%s/%d"%[id,angle]
	if not art.has(key):
		var f: Array = Layout.VIEWS.data[id].frames[angle]
		var region := AtlasTexture.new()
		region.atlas = FURNITURE
		region.region = Rect2(f[0],f[1],f[2],f[3])
		region.filter_clip = true
		art[key] = region
	return art[key]

static func elevation(p: Dictionary, items: Array[Dictionary]) -> float:
	var base := Layout.support(p,items)
	if not base.is_empty(): return Layout.top_height(base.furn_id)
	match Layout.mount(p.furn_id):
		"ceiling": return 47.0
		"wall": return 27.0
	return 0.0

func furniture_rect(p: Dictionary, items: Array[Dictionary]) -> Rect2:
	var f: Array = Layout.VIEWS.data[p.furn_id].frames[posmod(int(p.get("turn",0)),4)]
	var pivot := Vector2(f[4],f[5])
	var origin := project(Layout.point(p))-Vector2(0,elevation(p,items))
	return Rect2((origin-pivot).round(),Vector2(f[2],f[3]))

func piece_depth(p: Dictionary, items: Array[Dictionary]) -> float:
	var depth := project(Layout.point(p)).y
	if Layout.floor_cover(p.furn_id): return depth-500
	var base := Layout.support(p,items)
	return project(Layout.point(base)).y+0.5 if not base.is_empty() else depth

func pick(screen: Vector2) -> Dictionary:
	if hit_mask == null:
		hit_mask = BitMap.new()
		hit_mask.create_from_image_alpha(FURNITURE.get_image(),0.5)
	var items := Layout.pieces(room)
	items.sort_custom(func(a,b): return piece_depth(a,items)>piece_depth(b,items))
	for p in items:
		var r := furniture_rect(p,items)
		if not r.has_point(screen): continue
		var tex := texture_for(p.furn_id,int(p.get("turn",0)))
		var local := Vector2i((screen-r.position).floor()+tex.region.position)
		if hit_mask.get_bitv(local): return p
	return {}

static func outline(area: Rect2, z := 0.0) -> PackedVector2Array:
	var lift := Vector2(0,z)
	return PackedVector2Array([project(area.position)-lift,
		project(Vector2(area.end.x,area.position.y))-lift,project(area.end)-lift,
		project(Vector2(area.position.x,area.end.y))-lift,project(area.position)-lift])

func _poly(points: Array, tone: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),tone)

func _shell() -> void:
	var rear := project(Vector2.ZERO)
	var left := project(Vector2(0,10))
	var right := project(Vector2(10,0))
	var front := project(Vector2(10,10))
	_poly([left+Vector2(0,7),front+Vector2(0,9),right+Vector2(0,7),right,front,left],Color("#3a2a35"))
	for x in 10:
		for y in 10:
			var p := Vector2(x,y)
			var pts := [project(p),project(p+Vector2.RIGHT),project(p+Vector2.ONE),project(p+Vector2.DOWN)]
			var warm := Color("#94664b").lerp(Color("#67505a"),float(posmod(x*19+y*13+x*y,11))/15.0)
			_poly(pts,warm)
			draw_line(pts[1],pts[2],warm.darkened(0.20))
			draw_line(pts[2],pts[3],warm.darkened(0.18))
			for k in [0.33,0.66]:
				var a: Vector2 = pts[0].lerp(pts[3],k)
				var b: Vector2 = pts[1].lerp(pts[2],k)
				draw_line(a,b,warm.darkened(0.12))
	for side: Vector2i in [Vector2i.LEFT,Vector2i.UP]:
		var end := left if side==Vector2i.LEFT else right
		var neighbor := Layout.PLAN.find(Layout.PLAN[room]+side)
		var shared := neighbor>=0 and Layout.unlocked(neighbor)
		var height := Vector2(0,15) if shared else WALL_HEIGHT
		var gap := Layout.PASSAGE_HALF_WIDTH/Layout.SIZE
		var spans := [Vector2(0,0.5-gap),Vector2(0.5+gap,1)] if shared else [Vector2(0,1)]
		for span: Vector2 in spans:
			var a := rear.lerp(end,span.x)
			var b := rear.lerp(end,span.y)
			var light := Color("#dfd6df") if side==Vector2i.LEFT else Color("#b0a5ba")
			var uv := PackedVector2Array([Vector2(span.x,0),Vector2(span.y,0),Vector2(span.y,1),Vector2(span.x,1)])
			draw_polygon(PackedVector2Array([a-height,b-height,b,a]),PackedColorArray([light]),uv,wall)
			draw_line(a-height,b-height,Color("#ad8774"),2)
		if shared:
			draw_line(rear.lerp(end,0.5-gap),rear.lerp(end,0.5+gap),Color("#bc9e69"),2)
	draw_line(left,front,Color("#c19770"),2)
	draw_line(front,right,Color("#bf9571"),2)
	if room != 0: return
	# Brass threshold marks the near-side doorway in the cutaway.
	var door := project(Vector2(8.5,8.5))
	_poly([door+Vector2(-13,0),door+Vector2(0,-6),door+Vector2(13,0),door+Vector2(0,6)],Color("#765456"))
	draw_line(door+Vector2(-6,-1),door+Vector2(0,2),Color("#d8b786"),2)
	draw_line(door+Vector2(0,2),door+Vector2(6,-1),Color("#d8b786"),2)

func draw_piece(p: Dictionary, items: Array[Dictionary], tint := Color.WHITE) -> void:
	var rect := furniture_rect(p,items)
	var tex := texture_for(p.furn_id,int(p.get("turn",0)))
	draw_texture_rect(tex,rect,false,tint)
	if p.furn_id == Layout.GALLERY:
		for slot in gallery_slots(p): draw_texture_rect(slot.texture,slot.rect,false,tint)

func gallery_slots(p: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ids := EstateCollection.exhibit_ids()
	var turn := int(p.get("turn",0))
	for i in ids.size():
		var id: String = ids[i]
		if not GameState.displayed_trophies.has(id): continue
		var tex := InventorySkin.item_preview(id)
		var tier := floori(i/4.0)
		var offset := Vector2(((i%4+0.5)/4.0-0.5)*3.0,(0.5-(tier+0.5)/3.0)*1.25)
		var feet := project(Layout.point(p)+Layout.rotate_offset(offset,turn))-Vector2(0,11+tier*11)
		var dims := tex.get_size()*(10.0/maxf(tex.get_width(),tex.get_height()))
		result.append({"id":id,"texture":tex,"rect":Rect2((feet-Vector2(dims.x/2,dims.y)).round(),dims.round())})
	return result

func draw_person(who: String, feet: Vector2, direction: Vector2, pose: int, walk: float) -> void:
	var id := PEOPLE.find(who)
	if id < 0: return
	var sector := posmod(roundi(direction.angle()/(PI/4)),8)
	var sheet := preload("res://assets/sprites/characters/manor_people.png")
	var row := id
	var col := 0
	var flip := sector in [3,4,5]
	var phase := int(walk)%4
	var north := sector in [5,6,7]
	match sector:
		0,4:
			sheet = SIDE_SEATS
			col = phase%2 if walk>0 else 0
		2,6:
			sheet = AXIAL
			col = (2 if north else 0) + (phase%2 if walk>0 else 0)
			flip = walk>0 and phase==3
		_:
			col = int(north)
			if walk>0 and id<=1:
				sheet = preload("res://assets/sprites/characters/manor_walk.png")
				row = id*2+int(north)
				col = phase
			elif walk>0:
				sheet = preload("res://assets/sprites/characters/manor_resident_walk.png")
				row = id-2
				col = 2*int(north)+int(walk*0.7)%2
			elif pose==3 and not north: col = 3
	draw_set_transform(feet.round(),0,Vector2(-1 if flip else 1,1))
	draw_texture_rect_region(sheet,Rect2(-25,-54,50,54),Rect2(col*50,row*54,50,54))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_seated(who: String, chair: Dictionary, ground_point: Vector2) -> void:
	var row := PEOPLE.find(who)
	var direction := seat_direction(chair)
	var spec: Dictionary = Layout.VIEWS.data[chair.furn_id]
	var socket := ground_point-Vector2(0,float(spec.seat_height))
	draw_set_transform(socket.round(),0,Vector2(signf(direction.x),1))
	var column := 3 if direction.y<0 else 2
	draw_texture_rect_region(SIDE_SEATS,Rect2(-HIP[row],Vector2(50,54)),Rect2(column*50,row*54,50,54))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var rect := furniture_rect(chair,Layout.pieces(room))
	var turn := posmod(int(chair.get("turn",0)),4)
	var section := Rect2(Vector2(128*turn,spec.overlay_y),rect.size)
	draw_texture_rect_region(SEAT_FRONTS,rect,section)

var _lamp_texture: Texture2D


func _draw_lamp(piece: Dictionary, items: Array[Dictionary]) -> void:
	var d := ItemDB.get_furniture(piece.furn_id)
	if d.get("role","") != "light": return
	if _lamp_texture == null: _lamp_texture = TileWorld.make_radial_light_texture(96)
	var rect := furniture_rect(piece,items)
	var center := rect.get_center()
	if not d.get("ceiling",false): center.y -= rect.size.y*0.17
	var warm := Color(1.0,0.72,0.36,0.22)
	var light: Color = {"glow_alchemy":Color(0.39,0.94,0.99,0.22),"astral_mystic":Color(0.56,0.67,1.0,0.24),
		"lava_hearth":Color(1.0,0.46,0.2,0.24)}.get(d.get("theme",""),warm)
	draw_texture_rect(_lamp_texture,Rect2(center-Vector2(46,46),Vector2(92,92)),false,light)
	draw_texture_rect(_lamp_texture,Rect2(center-Vector2(14,14),Vector2(28,28)),false,light.lightened(0.35))


func _draw() -> void:
	if wall == null: return
	_shell()
	var items := Layout.pieces(room)
	var layers: Array[Dictionary] = []
	for p in items:
		if int(p.uid) in carried: continue
		var depth := piece_depth(p,items)
		if not Layout.floor_cover(p.furn_id) and Layout.mount(p.furn_id) == "floor" and not Layout.tabletop(p.furn_id):
			layers.append({"depth":depth-300,"shadow":Layout.bounds(p)})
		layers.append({"depth":depth,"piece":p})
	var feet := project(actor) if seated.is_empty() else seat_ground(seated)
	if active_room: layers.append({"depth":feet.y+(0.1 if not seated.is_empty() else 0.0),"seat":seated,"person":"player","feet":feet,"dir":facing,"pose":3 if gesture > 0 else player_pose,"walk":gait})
	if not resident.is_empty():
		var gf := guest_feet()
		var chair := guest_target if guest_pose==2 else {}
		layers.append({"depth":seat_ground(chair).y+0.1 if not chair.is_empty() else gf.y,"seat":chair,"person":resident,"feet":gf,"dir":guest_face,"pose":guest_pose,"walk":guest_gait})
	layers.sort_custom(func(a,b): return a.depth < b.depth)
	for entry in layers:
		if entry.has("shadow"):
			var area: Rect2 = entry.shadow
			area.position += Vector2(0.06,0.03)
			draw_colored_polygon(outline(area).slice(0,4),Color("#271c2d47"))
		elif entry.has("person"):
			if entry.seat.is_empty(): draw_person(entry.person,entry.feet,entry.dir,entry.pose,entry.walk)
			else: draw_seated(entry.person,entry.seat,entry.feet)
			if entry.person == "vivian" and entry.pose == 3 and guest_target.get("furn_id") == Layout.CABINET:
				var glass := texture_for(Layout.CUP)
				draw_texture_rect(glass,Rect2(entry.feet+Vector2(17*signf(guest_face.x)-3,-33),Vector2(7,10)),false)
		else:
			draw_piece(entry.piece,items)
			_draw_lamp(entry.piece,items)
	if not ghost.is_empty() and ghost.has("mx"):
		draw_polyline(outline(Layout.bounds(ghost)),Color("#98d6be") if ghost_ok else Color("#f99190"),1.0)
		var tint := Color(0.72,1,0.8,0.8) if ghost_ok else Color(1,0.38,0.4,0.7)
		draw_piece(ghost,items,tint)
		if not ghost_children.is_empty():
			var supports: Array[Dictionary] = [ghost]
			for child in ghost_children: draw_piece(child,supports,tint)
