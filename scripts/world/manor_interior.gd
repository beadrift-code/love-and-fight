extends CanvasLayer

signal furniture_placed
signal closed
signal station_requested(kind: String)
signal talk_requested(resident: String)
const Layout := preload("res://scripts/world/manor_layout.gd")
const Stage := preload("res://scripts/world/manor_stage.gd")
const TITLES := ["领主大厅","绯红客室","星月阁楼","炉火客室","幽光花房","织影阁楼","领主卧室"]
var stage: Stage = Stage.new()
var root := Control.new()
var rooms := Label.new()
var wings: Dictionary = {}
var camera_floor := Vector2.ZERO
var stock := MenuButton.new()
var wallpapers := MenuButton.new()
const WALLS := ["manor_stone","gothic_crimson","spider_silk","glow_alchemy","lava_hearth","astral_mystic"]
const STATION_LABELS := {"stash":"主宅仓库","workbench":"主宅工坊","gallery":"藏品陈列台"}
var hint: Label
var edit_button: Button
var undo_button: Button
var redo_button: Button
var store_button: Button
var suspended: Callable
var selection: Dictionary = {}
var from_stock := false
var cargo: Array[Dictionary] = []
var history: Array[Dictionary] = []
var future: Array[Dictionary] = []
var warehouse_ids: Array = []
var drag_origin := Vector2.INF

func _ready() -> void:
	layer = 29
	hide()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color("#211c29")
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wings[0] = stage
	for id in TITLES.size():
		var wing: Stage = stage if id==0 else Stage.new()
		wings[id] = wing
		root.add_child(wing)
		wing.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wing.active_room = id==0
		wing.z_index = int(Layout.PLAN[id].x+Layout.PLAN[id].y)-4
		wing.hide()
	# Background behind every room and furniture, interface above every room.
	backdrop.z_index = -10
	root.resized.connect(_position_wings)
	GameState.furniture_changed.connect(_show_new_wings)
	var header := HBoxContainer.new()
	root.add_child(header)
	header.position = Vector2(8,7)
	header.add_child(rooms)
	rooms.add_theme_color_override("font_color",InventorySkin.GOLD)
	edit_button = InventorySkin.action(header,"布置 B",toggle_edit)
	header.add_child(stock)
	stock.text = "家具箱"
	header.add_child(wallpapers)
	wallpapers.text = "墙纸"
	for title in ["石墙","绯红","蛛丝","幽光","炉火","星象"]: wallpapers.get_popup().add_item(title)
	wallpapers.get_popup().index_pressed.connect(func(index: int):
		if stage.room < GameState.lair_rooms.size():
			GameState.set_room_wallpaper(stage.room,WALLS[index])
			stage.wall = load("res://assets/sprites/furniture/room_%s.png"%WALLS[index])
			SaveSystem.save_game())
	stock.get_popup().id_pressed.connect(take_from_stock)
	store_button = InventorySkin.action(header,"收起",store_selection)
	undo_button = InventorySkin.action(header,"撤销",undo)
	redo_button = InventorySkin.action(header,"重做",redo)
	var exit := InventorySkin.action(root,"出门",close)
	exit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit.offset_left = -50
	exit.offset_right = -8
	exit.offset_top = 7
	exit.offset_bottom = 28
	hint = InventorySkin.label(root,"",InventorySkin.PAPER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -25
	hint.offset_bottom = -5
	root.gui_input.connect(_pointer)

func open() -> void:
	Layout.ensure_fixtures()
	history.clear()
	future.clear()
	cancel()
	stage.edit = false
	show()
	for id: int in wings:
		var wing: Stage = wings[id]
		wing.visible = Layout.unlocked(id)
		wing.active_room = false
		if wing.visible: wing.load_room(id)
	switch_room(0)
	root.grab_click_focus()

func close() -> void:
	cancel()
	hide()
	closed.emit()

func switch_room(id: int) -> void:
	if not wings.has(id) or not Layout.unlocked(id): return
	var next: Stage = wings[id]
	if not next.visible:
		next.load_room(id)
		next.show()
	_change_wing(next,Vector2(8.5,8.5))
	camera_floor = Vector2(Layout.PLAN[id])*Layout.SIZE + stage.actor
	_position_wings()

func _change_wing(next: Stage, local: Vector2) -> void:
	var previous := stage
	var decorating := stage.edit
	var ghost := stage.ghost
	var carried := stage.carried.duplicate()
	previous.active_room = false
	previous.edit = false
	previous.ghost = {}
	previous.ghost_children.clear()
	previous.carried = carried.duplicate()
	stage = next
	stage.actor = local
	stage.active_room = true
	stage.edit = decorating
	stage.ghost = ghost
	stage.carried = carried
	stage.facing = previous.facing
	stage.gait = previous.gait
	stage.seated = {}
	stage.player_pose = 0
	rooms.text = TITLES[stage.room]
	previous.queue_redraw()
	stage.queue_redraw()
	refresh_ui()

func _show_new_wings() -> void:
	if not visible: return
	for id: int in wings:
		var wing: Stage = wings[id]
		if Layout.unlocked(id) and not wing.visible:
			wing.load_room(id)
			wing.show()

func _position_wings() -> void:
	var origin := root.size*0.5 - Stage.project(camera_floor)
	for id: int in wings:
		var offset := Vector2(Layout.PLAN[id])*Layout.SIZE
		wings[id].position = (origin+Stage.project(offset)-Stage.ORIGIN).round()

func _walk_house(delta: float, motion: Vector2) -> void:
	for wing: Stage in wings.values():
		if wing.visible: wing.tick(delta,motion if wing==stage else Vector2.ZERO)
	if not Rect2(0,0,Layout.SIZE,Layout.SIZE).has_point(stage.actor):
		var id := Layout.passage(stage.room,stage.actor)
		if id>=0:
			var offset := Vector2(Layout.PLAN[stage.room]-Layout.PLAN[id])*Layout.SIZE
			_change_wing(wings[id],stage.actor+offset)
	var target := Vector2(Layout.PLAN[stage.room])*Layout.SIZE + stage.actor
	camera_floor = camera_floor.lerp(target,1.0-exp(-delta*8))
	_position_wings()

func toggle_edit() -> void:
	cancel()
	stage.edit = not stage.edit
	stage.guest_pose = 0
	stage.guest_target = {}
	stage.route.clear()
	stage.seated = {}
	stage.player_pose = 0
	refresh_ui()

func refresh_ui() -> void:
	edit_button.text = "完成 B" if stage.edit else "布置 B"
	for b: Control in [stock,store_button,undo_button,redo_button]: b.visible = stage.edit
	wallpapers.visible = stage.edit and stage.room < GameState.lair_rooms.size()
	undo_button.disabled = history.is_empty()
	redo_button.disabled = future.is_empty()
	store_button.disabled = selection.is_empty() or from_stock
	var menu := stock.get_popup()
	menu.clear()
	warehouse_ids.clear()
	for id: String in GameState.furniture_bag:
		var count := int(GameState.furniture_bag[id])
		if count <= 0: continue
		menu.add_item("%s ×%d"%[ItemDB.get_furniture(id).get("name",id),count],warehouse_ids.size())
		warehouse_ids.append(id)
	for p: Dictionary in GameState.manor_decor:
		if int(p.room_idx) != -1: continue
		var name_i := Layout.ART.find(p.furn_id)
		var names := ["餐桌","高背椅","藏酒柜","帷帐床","地毯","高脚杯"]
		var label: String = STATION_LABELS[Layout.STATIONS[p.furn_id]] if Layout.STATIONS.has(p.furn_id) else names[name_i]
		menu.add_item(label,warehouse_ids.size())
		warehouse_ids.append(int(p.uid))
	stock.disabled = warehouse_ids.is_empty()

func take_from_stock(index: int) -> void:
	cancel()
	if index < 0 or index >= warehouse_ids.size(): return
	var key: Variant = warehouse_ids[index]
	if key is String:
		from_stock = true
		selection = {"uid":0,"furn_id":key,"turn":0}
	else:
		for p: Dictionary in GameState.manor_decor:
			if int(p.uid) == key: begin_move(p); break
	stage.ghost = selection.duplicate()
	refresh_ui()

func begin_move(p: Dictionary) -> void:
	cancel()
	selection = p
	stage.ghost = p.duplicate()
	stage.gesture = 0.45
	stage.carried = [int(p.uid)]
	if Layout.top_height(p.furn_id)>0 and int(p.room_idx)>=0:
		var items := Layout.pieces(int(p.room_idx))
		for other in items:
			if Layout.support(other,items).get("uid") == p.uid:
				cargo.append(other)
				stage.carried.append(int(other.uid))
	refresh_ui()

func cancel() -> void:
	drag_origin = Vector2.INF
	selection = {}
	stage.ghost = {}
	stage.ghost_children.clear()
	for wing: Stage in wings.values(): wing.carried.clear()
	cargo.clear()
	from_stock = false
	if is_instance_valid(undo_button): refresh_ui()

func preview(point: Vector2) -> bool:
	if selection.is_empty(): return false
	var q := point.snapped(Vector2(0.25,0.25))
	stage.ghost.merge({"mx":q.x,"my":q.y,"room_idx":stage.room},true)
	stage.ghost_children.clear()
	var quarters := int(stage.ghost.get("turn",0))-int(selection.get("turn",0))
	for child in cargo:
		var next := child.duplicate()
		var offset := Layout.rotate_offset(Layout.point(child)-Layout.point(selection),quarters)
		next.merge({"room_idx":stage.room,"mx":q.x+offset.x,"my":q.y+offset.y,
			"turn":posmod(int(child.get("turn",0))+quarters,4)},true)
		stage.ghost_children.append(next)
	var items := Layout.pieces(stage.room)
	stage.ghost_ok = Layout.valid(stage.ghost,items,stage.carried)
	if stage.ghost_ok and not Layout.floor_cover(selection.furn_id) and Layout.mount(selection.furn_id) == "floor" and not Layout.tabletop(selection.furn_id):
		var area := Layout.bounds(stage.ghost).grow(0.12)
		stage.ghost_ok = not area.has_point(stage.actor) and (stage.resident.is_empty() or not area.has_point(stage.guest))
	return stage.ghost_ok

func snapshot() -> Dictionary:
	return {"fixtures":GameState.manor_decor.duplicate(true),"placed":GameState.placed_furniture.duplicate(true),"bag":GameState.furniture_bag.duplicate(true)}

func record(previous: Dictionary) -> void:
	history.append(previous)
	if history.size()>30: history.pop_front()
	future.clear()
	finish_change()

func finish_change() -> void:
	cancel()
	for wing: Stage in wings.values():
		wing.route.clear()
		wing.guest_target = {}
		wing.guest_pose = 0
		wing.visit_clock = 0.4
	GameState.furniture_changed.emit()
	SaveSystem.save_game()
	refresh_ui()

func commit(point: Vector2) -> bool:
	if not preview(point):
		if not selection.is_empty(): AudioManager.play_sfx("sfx_reject", -10, 0.04)
		return false
	var before := snapshot()
	if from_stock:
		if not GameState.install_manor_furniture(stage.ghost.duplicate()): return false
	else:
		for i in cargo.size():
			cargo[i].merge(stage.ghost_children[i],true)
		selection.merge(stage.ghost,true)
	var piece_id := str(selection.furn_id)
	var soft_piece := Layout.floor_cover(piece_id) or Layout.tabletop(piece_id)
	AudioManager.play_sfx("sfx_pack" if soft_piece else "sfx_place_wood", -9, 0.06)
	record(before)
	furniture_placed.emit()
	return true

func store_selection() -> void:
	if selection.is_empty() or from_stock: return
	var before := snapshot()
	for piece in [selection]+cargo:
		if int(piece.uid)<0: piece.room_idx = -1
		else:
			GameState.placed_furniture.erase(piece)
			GameState.furniture_bag[piece.furn_id] = int(GameState.furniture_bag.get(piece.furn_id,0))+1
	AudioManager.play_sfx("sfx_pack", -9, 0.04)
	record(before)

func restore(s: Dictionary) -> void:
	GameState.manor_decor = s.fixtures
	GameState.placed_furniture = s.placed
	GameState.furniture_bag = s.bag
	finish_change()

func undo() -> void:
	if history.is_empty(): return
	future.append(snapshot())
	restore(history.pop_back())

func redo() -> void:
	if future.is_empty(): return
	history.append(snapshot())
	restore(future.pop_back())

func _pointer_point(screen: Vector2) -> Vector2:
	var floor_point := Stage.ground(screen)
	if not selection.is_empty() and Layout.tabletop(selection.furn_id):
		for p in Layout.pieces(stage.room):
			var height := Layout.top_height(p.furn_id)
			if height <= 0: continue
			var top := Stage.ground(screen+Vector2(0,height))
			if Layout.bounds(p).has_point(top): return top
	if not selection.is_empty():
		match Layout.mount(selection.furn_id):
			"ceiling": return Stage.ground(screen+Vector2(0,47))
			"wall": return Stage.ground(screen+Vector2(0,27))
	return floor_point

func _pointer(event: InputEvent) -> void:
	if not visible or not stage.edit or (suspended.is_valid() and suspended.call()): return
	if event is InputEventMouseButton:
		var screen: Vector2 = event.position-stage.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: cancel()
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not selection.is_empty(): commit(_pointer_point(screen))
			else:
				var p := stage.pick(screen)
				if not p.is_empty():
					begin_move(p)
					drag_origin = screen
		elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and drag_origin.is_finite():
			if drag_origin.distance_to(screen) > 4: commit(_pointer_point(screen))
			drag_origin = Vector2.INF
		root.accept_event()

func nearby_station() -> String:
	var nearest := 1.1
	var kind := ""
	for p in Layout.pieces(stage.room):
		if not Layout.STATIONS.has(p.furn_id): continue
		var area := Layout.bounds(p)
		var distance := stage.actor.distance_to(stage.actor.clamp(area.position,area.end))
		if distance < nearest:
			nearest = distance
			kind = Layout.STATIONS[p.furn_id]
	return kind

func nearby_seat() -> Dictionary:
	for p in Layout.pieces(stage.room):
		if Layout.is_seat(p) and Layout.point(p).distance_to(stage.actor)<1.65:
			if stage.guest_target != p: return p
	return {}

func _interact() -> void:
	if not stage.seated.is_empty():
		stage.seated = {}
		stage.player_pose = 0
	
	elif not stage.resident.is_empty() and Stage.project(stage.actor).distance_to(stage.guest_feet())<48:
		stage.gesture = 0.6
		history.clear()
		future.clear()
		talk_requested.emit(stage.resident)
	elif not nearby_station().is_empty():
		history.clear()
		future.clear()
		station_requested.emit(nearby_station())
	elif not nearby_seat().is_empty():
		stage.seated = nearby_seat()
		stage.player_pose = 2
	elif stage.room == 0 and stage.door_near(): close()

func _input(event: InputEvent) -> void:
	if not visible or (suspended.is_valid() and suspended.call()): return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if not selection.is_empty(): cancel()
				elif stage.edit: toggle_edit()
				else: close()
			KEY_B: toggle_edit()
			KEY_R:
				if not selection.is_empty(): stage.ghost.turn = posmod(int(stage.ghost.get("turn",0))+1,4)
			KEY_Z:
				if stage.edit: undo()
			KEY_Y:
				if stage.edit: redo()
			KEY_E:
				if not stage.edit: _interact()
			_: return
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible or (suspended.is_valid() and suspended.call()): return
	var motion := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	motion += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	_walk_house(delta,motion.normalized())
	if not selection.is_empty(): preview(_pointer_point(stage.get_local_mouse_position()))
	if stage.edit:
		hint.text = "拖动家具　 B 完成　 Esc 退出布置" if selection.is_empty() else "点击放下　 R 转向　 右键取消"
	elif not stage.seated.is_empty(): hint.text = "E　起身"
	elif stage.near_door()>=0: hint.text = "通往　"+str(TITLES[stage.near_door()])
	elif not stage.resident.is_empty() and Stage.project(stage.actor).distance_to(stage.guest_feet())<48: hint.text = "E　与%s交谈"%ItemDB.get_girl(stage.resident).get("name","住民")
	elif not nearby_station().is_empty(): hint.text = "E　"+str(STATION_LABELS[nearby_station()])
	elif not nearby_seat().is_empty(): hint.text = "E　坐下"
	elif stage.room==0 and stage.door_near(): hint.text = "E　返回街道"
	else: hint.text = ""
