extends RefCounted
## Indoor positions are floor coordinates. Furniture keeps its inventory identity across edits.
const VIEWS := preload("res://scripts/data/manor_furniture_views.json")
const SIZE := 10
# Room-local furniture coordinates in saves stay valid as the house expands.
const PLAN := [Vector2i.ZERO, Vector2i.UP, Vector2i(1,-1), Vector2i.RIGHT,
	Vector2i(-1,-1), Vector2i.LEFT, Vector2i.DOWN]
const PASSAGE_HALF_WIDTH := 1.35
const BEDROOM := 6
const DISPLAY_SPOT := Vector2(8,1.25)
const TABLE := "furn_dining_table"
const CHAIR := "manor_chair"
const CUP := "manor_cup"
const RUG := "furn_crimson_rug"
const CABINET := "furn_wine_cabinet"
const BED := "furn_coffin_bed"
const STASH := "furn_stash_chest"
const BENCH := "prop_workbench"
const GALLERY := "manor_gallery"
const STATIONS := {STASH:"stash",BENCH:"workbench",GALLERY:"gallery"}
const ART := [TABLE, CHAIR, CABINET, BED, RUG, CUP]
const START := [
	[TABLE,0,4,4], [CHAIR,0,4,6], [RUG,0,4,4], [CUP,0,4,4],
	[CABINET,1,2,1], [CHAIR,1,4,4], [BED,1,7,2], [TABLE,1,2,5], [CUP,1,2,5],
	[CHAIR,6,3,6]
]

static func ensure_fixtures() -> void:
	if GameState.manor_decor.is_empty(): seed_rooms()
	var installed := {}
	for p in GameState.manor_decor: installed[int(p.uid)] = true
	var defaults := [[STASH,7,6],[BENCH,7,3.75],[GALLERY,DISPLAY_SPOT.x,DISPLAY_SPOT.y]]
	for i in defaults.size():
		var uid := -101-i
		if installed.has(uid): continue
		var spec: Array = defaults[i]
		var p := {"uid":uid,"room_idx":0,"furn_id":spec[0],"mx":spec[1],"my":spec[2],"turn":0}
		var used := pieces(0)
		if not valid(p,used,[]):
			var placed := false
			for x in range(1,10):
				for y in range(1,10):
					p.mx = x
					p.my = y
					if valid(p,used,[]):
						placed = true
						break
				if placed: break
			if not placed: p.room_idx = -1
		GameState.manor_decor.append(p)

# Only the untouched legacy stand can move. Do not replace a player's
# arrangement, displace an exhibit or overwrite a piece at the new spot.
static func clear_old_threshold() -> void:
	var hall := pieces(0)
	for stand in hall:
		if int(stand.uid) != -103 or stand.furn_id != GALLERY or int(stand.get("turn",0)) != 0: continue
		if point(stand) != Vector2(4.5,8.75): continue
		var target := stand.duplicate()
		target.mx = DISPLAY_SPOT.x
		target.my = DISPLAY_SPOT.y
		if valid(target,hall,[]):
			stand.merge(target,true)
		return


static func seed_rooms() -> void:
	for i in START.size():
		var spec: Array = START[i]
		GameState.manor_decor.append({"uid":-1-i,"furn_id":spec[0],"room_idx":spec[1],
			"mx":spec[2],"my":spec[3],"turn":0})

static func pieces(room: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for pool: Array in [GameState.manor_decor, GameState.placed_furniture]:
		for p: Dictionary in pool:
			if int(p.room_idx) == room: found.append(p)
	return found

static func point(piece: Dictionary) -> Vector2:
	if piece.has("mx"): return Vector2(float(piece.mx),float(piece.my))
	var r: Dictionary = GameState.lair_rooms[int(piece.room_idx)]
	return Vector2(clampf((float(piece.tx)-float(r.tx)-1)*0.55+0.75,0.75,9),
		clampf(float(piece.ty)-float(r.ty)+0.75,0.75,9))

static func floor_cover(id: String) -> bool:
	return id in [RUG,"furn_silk_carpet"]

static func tabletop(id: String) -> bool:
	return id in [CUP,"furn_rose_vase","furn_relic_chalice","furn_rift_goblet","furn_homeward_musicbox",
		"furn_candelabra","furn_founder_watch",
		"furn_oldmoon_astrolabe","furn_fossil_heart","furn_relic_heart","furn_relic_idol","furn_last_chime"]

static func mount(id: String) -> String:
	if bool(ItemDB.get_furniture(id).get("ceiling",false)): return "ceiling"
	if id in ["furn_relic_painting","furn_velvet_drape","furn_lava_drape","furn_silk_canopy","furn_amber_lamp"]: return "wall"
	return "floor"

static func footprint(id: String, turn: int) -> Vector2:
	var spec: Array = VIEWS.data[id]["size"]
	var d := Vector2(spec[0],spec[1])
	return Vector2(d.y,d.x) if turn%2 else d

static func rotate_offset(offset: Vector2, quarters: int) -> Vector2:
	match posmod(quarters,4):
		1: return Vector2(-offset.y,offset.x)
		2: return -offset
		3: return Vector2(offset.y,-offset.x)
	return offset

static func is_seat(piece: Dictionary) -> bool:
	return VIEWS.data[piece.furn_id].has("seat_height")

static func top_height(id: String) -> float:
	return float(VIEWS.data[id].surface)


static func bounds(piece: Dictionary) -> Rect2:
	var extent := footprint(str(piece.furn_id),int(piece.get("turn",0)))
	return Rect2(point(piece)-extent*0.5,extent)

static func support(piece: Dictionary, others: Array[Dictionary]) -> Dictionary:
	if not tabletop(piece.furn_id): return {}
	for other in others:
		if top_height(other.furn_id)>0 and bounds(other).encloses(bounds(piece)): return other
	return {}

static func valid(piece: Dictionary, others: Array[Dictionary], ignored: Array[int]) -> bool:
	var rect := bounds(piece)
	if not Rect2(0,0,SIZE,SIZE).encloses(rect): return false
	var id := str(piece.furn_id)
	var layer := mount(id)
	if layer == "wall" and minf(point(piece).x,point(piece).y)>0.76: return false
	if layer == "floor" and not floor_cover(id):
		if int(piece.room_idx)==0 and rect.grow(0.25).has_point(Vector2(8.5,8.5)): return false
		for entrance: Vector2 in doors(int(piece.room_idx)).values():
			var depth := 1.5 if int(piece.room_idx) == 0 and entrance == Vector2(5,SIZE) else .8
			# Leave the entire threshold clear, but only reserve the centre of the approach.
			var vertical := entrance.x == 5
			for clearance in [Vector2(PASSAGE_HALF_WIDTH,.3), Vector2(.85 if depth > .8 else .5,depth)]:
				var span: Vector2 = clearance if vertical else Vector2(clearance.y,clearance.x)
				if rect.intersects(Rect2(entrance-span,span*2)): return false
	var base := support(piece,others)
	for other in others:
		if int(other.uid) == int(piece.uid) or int(other.uid) in ignored: continue
		if layer != mount(other.furn_id) or floor_cover(id) != floor_cover(other.furn_id): continue
		if not rect.intersects(bounds(other)): continue
		if not base.is_empty() and int(base.uid) == int(other.uid): continue
		return false
	return true

static func unlocked(room: int) -> bool:
	return room == BEDROOM or (room >= 0 and room < GameState.lair_rooms.size() and GameState.lair_rooms[room].unlocked)

static func doors(room: int) -> Dictionary:
	var result := {}
	for side: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var id := PLAN.find(PLAN[room]+side)
		if id >= 0: result[id] = Vector2(5,5)+Vector2(side)*5
	return result

static func passage(room: int, pos: Vector2) -> int:
	var entries := doors(room)
	for id: int in entries:
		var mid: Vector2 = entries[id]
		var offset := (pos-mid).abs()
		if unlocked(id) and (offset.x if mid.x==5 else offset.y)<PASSAGE_HALF_WIDTH and (offset.y if mid.x==5 else offset.x)<0.5:
			return id
	return -1

static func walkable(pos: Vector2, others: Array[Dictionary], room := -1) -> bool:
	if not Rect2(0.23,0.23,SIZE-0.46,SIZE-0.46).has_point(pos):
		if room < 0 or passage(room,pos)<0: return false
	for p in others:
		if floor_cover(p.furn_id) or tabletop(p.furn_id) or mount(p.furn_id) != "floor": continue
		if bounds(p).grow(0.12).has_point(pos): return false
	return true
