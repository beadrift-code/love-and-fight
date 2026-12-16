extends CanvasLayer

signal furniture_placed
signal closed
signal station_requested(kind: String)
signal talk_requested(resident: String)
const Layout := preload("res://scripts/world/manor_layout.gd")
const Chrome := InventorySkin.Chrome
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
const STATION_LABELS := {"stash":"庄园仓库","workbench":"庄园工坊","gallery":"藏品陈列台"}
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
var _using_pad := false
var _pointer_pos := Vector2.ZERO
var _cursor := Control.new()
var _ember_delay := 0.0
var _room_rng := RandomNumberGenerator.new()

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
	var header_plate := PanelContainer.new()
	root.add_child(header_plate)
	header_plate.position=Vector2(8,6)
	header_plate.add_theme_stylebox_override("panel",Chrome.panel(8,5,true,Color("#191c2bf7")))
	header_plate.grow_horizontal=Control.GROW_DIRECTION_END
	var header := InventorySkin.row(header_plate,4)
	InventorySkin.picture(header,Chrome.icon("dome"),Vector2(12,12))
	header.add_child(rooms)
	InventorySkin.menu_caption(rooms)
	rooms.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.minimum_size_changed.connect(header_plate.reset_size)
	rooms.add_theme_color_override("font_color",InventorySkin.GOLD)
	edit_button = InventorySkin.action(header,"布置 B",toggle_edit)
	header.add_child(stock)
	stock.text = "家具箱"
	header.add_child(wallpapers)
	wallpapers.text = "墙纸"
	for title in ["石墙","绯红","蛛丝","幽光","炉火","星象"]: wallpapers.get_popup().add_item(title)
	wallpapers.get_popup().index_pressed.connect(func(index: int):
		if stage.room < GameState.lair_rooms.size():
			var original := str(GameState.lair_rooms[stage.room].wallpaper)
			GameState.set_room_wallpaper(stage.room,WALLS[index])
			if not SaveSystem.save_game():
				GameState.set_room_wallpaper(stage.room,original)
				_save_failed()
				return
			stage.wall = load("res://assets/sprites/furniture/room_%s.png"%WALLS[index]))
	stock.get_popup().id_pressed.connect(take_from_stock)
	store_button = InventorySkin.action(header,"收纳",store_selection)
	undo_button = InventorySkin.action(header,"撤销",undo)
	redo_button = InventorySkin.action(header,"重做",redo)
	var exit := InventorySkin.action(root,"出门",close)
	exit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	for button: Button in [stock,wallpapers,store_button,undo_button,redo_button,edit_button,exit]:
		Chrome.key(button,button==edit_button)
		button.flat=false
		InventorySkin.menu_caption(button)
		button.custom_minimum_size.y=22
		button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	for selector: MenuButton in [stock,wallpapers]:
		var popup := selector.get_popup()
		InventorySkin.style_item_menu(popup,Chrome.WELL,Chrome.LINE,Chrome.BRONZE)
		popup.add_theme_constant_override("v_separation",5)
		popup.max_size=Vector2i(310,260)
	stock.icon=Chrome.icon("chair")
	undo_button.tooltip_text="撤销  Ctrl+Z"
	redo_button.tooltip_text="重做  Ctrl+Y"
	exit.icon=Chrome.icon("back")
	exit.offset_left = -72
	exit.offset_right = -8
	exit.offset_top = 11
	exit.offset_bottom = 33
	var caption := PanelContainer.new()
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.offset_bottom=-6
	caption.offset_top=-31
	caption.grow_horizontal=Control.GROW_DIRECTION_BOTH
	caption.grow_vertical=Control.GROW_DIRECTION_BEGIN
	caption.add_theme_stylebox_override("panel",Chrome.panel(12,5,true,Color("#191c2bef")))
	hint = InventorySkin.label(caption,"",Chrome.BONE)
	InventorySkin.menu_caption(hint)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.hide()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.z_index = 15
	_cursor.size = Vector2(16,16)
	_cursor.draw.connect(_draw_cursor)
	_cursor.hide()
	root.add_child(_cursor)
	root.gui_input.connect(_pointer)

func open() -> void:
	if not visible:
		AudioManager.play_sfx("sfx_room_latch", -9.5, .02)
		AudioManager.play_bgm("bgm_manor", -8.5, 1.25)
		AudioManager.play_ambience("amb_manor", -25.5)
	Layout.ensure_fixtures()
	_error_time = 0.0
	history.clear()
	future.clear()
	cancel()
	stage.edit = false
	_using_pad = UiFeedback.active_pad>=0
	_cursor.hide()
	show()
	for id: int in wings:
		var wing: Stage = wings[id]
		wing.visible = Layout.unlocked(id)
		wing.active_room = false
		if wing.visible: wing.load_room(id)
	switch_room(0)
	root.grab_click_focus()

func close() -> void:
	if not visible: return
	cancel()
	hide()
	AudioManager.play_sfx("sfx_room_latch", -10.0, .02, 120, .89)
	AudioManager.play_ambience("amb_estate", -15.5)
	AudioManager.play_bgm("bgm_hub", -9.0, 1.15)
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
	_ember_delay = _room_rng.randf_range(.75, 1.45)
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
		if not wing.visible: continue
		var gait := wing.gait
		var guest_gait := wing.guest_gait
		var pose := wing.guest_pose
		wing.tick(delta,motion if wing==stage else Vector2.ZERO)
		if not stage.edit and not AudioManager.muted:
			_room_sounds(wing, gait, guest_gait, pose, delta)
	if not Rect2(0,0,Layout.SIZE,Layout.SIZE).has_point(stage.actor):
		var id := Layout.passage(stage.room,stage.actor)
		if id>=0:
			var offset := Vector2(Layout.PLAN[stage.room]-Layout.PLAN[id])*Layout.SIZE
			_change_wing(wings[id],stage.actor+offset)
	# Keep the tall rear furniture in frame while the player stands at the door.
	var focus := Vector2(5,5) if stage.edit else stage.actor
	var target := Vector2(Layout.PLAN[stage.room])*Layout.SIZE + focus
	camera_floor = camera_floor.lerp(target,1.0-exp(-delta*8))
	_position_wings()


func _room_sounds(wing: Stage, gait: float, guest_gait: float, previous_pose: int, delta: float) -> void:
	var feet := Stage.project(stage.actor)
	if wing == stage:
		if stage.gait > 0 and (gait == 0 or int(stage.gait/2) != int(gait/2)):
			var carpet := false
			for piece in Layout.pieces(stage.room):
				if Layout.floor_cover(piece.furn_id) and Layout.bounds(piece).has_point(stage.actor):
					carpet = true
					break
			AudioManager.play_sfx("sfx_room_floor", -17.5 if carpet else -11.0, .065, 125, .86 if carpet else 1.0)
		_ember_delay -= delta
		if _ember_delay <= 0:
			_ember_delay = _room_rng.randf_range(4.3, 8.6)
			for piece in Layout.pieces(stage.room):
				if piece.furn_id in ["furn_obsidian_brazier", "furn_fireplace"]:
					AudioManager.play_room_sfx("sfx_room_embers", Stage.project(Layout.point(piece)) - feet, -16.0)
					break
		if wing.guest_gait > 0 and int(wing.guest_gait/2) != int(guest_gait/2):
			AudioManager.play_room_sfx("sfx_room_floor", wing.guest_feet()-feet, -18.0, .085)
	if wing.resident.is_empty() or wing.guest_pose == previous_pose or wing.guest_target.is_empty(): return
	if wing.guest_pose == 2 and wing == stage:
		AudioManager.play_room_sfx("sfx_room_seat", wing.guest_feet()-feet, -14.5)
	if wing.guest_pose != 3: return
	# A work sound starts on arrival, never when the resident merely chooses a route.
	# Through an open doorway only the nearest activity carries into the next room.
	var offset := Stage.project(Layout.point(wing.guest_target)) - feet
	if wing != stage:
		var doors := Layout.doors(stage.room)
		if not doors.has(wing.room) or stage.actor.distance_to(doors[wing.room]) > 2.3: return
		offset += Stage.project(Vector2(Layout.PLAN[wing.room]-Layout.PLAN[stage.room])*Layout.SIZE) - Stage.ORIGIN
	AudioManager.play_room_sfx("sfx_room_"+wing.resident, offset, -10.0 if wing==stage else -19.0)

func toggle_edit() -> void:
	cancel()
	stage.edit = not stage.edit
	if stage.edit:
		camera_floor=Vector2(Layout.PLAN[stage.room])*Layout.SIZE+Vector2(5,5)
		_position_wings()
	if stage.edit and _using_pad:
		_pointer_pos = Stage.project(Vector2(5,5))
	_cursor.visible = stage.edit and _using_pad
	stage.guest_pose = 0
	stage.guest_target = {}
	stage.route.clear()
	stage.seated = {}
	stage.player_pose = 0
	refresh_ui()

func refresh_ui() -> void:
	edit_button.text = ("完成 " if stage.edit else "布置 ") + ("Y" if _using_pad else "B")
	for b: Control in [stock,store_button,undo_button,redo_button]: b.visible = stage.edit
	wallpapers.visible = stage.edit and stage.room < GameState.lair_rooms.size()
	undo_button.disabled = history.is_empty()
	redo_button.disabled = future.is_empty()
	store_button.disabled = selection.is_empty() or from_stock
	var menu := stock.get_popup()
	menu.clear()
	warehouse_ids.clear()
	var fresh: Array=GameState.business.get("salon",{}).get("unplaced",[])
	var ids:=GameState.furniture_bag.keys()
	for id in fresh:
		if ids.has(id):
			ids.erase(id)
			ids.push_front(id)
	for id: String in ids:
		var count := int(GameState.furniture_bag[id])
		if count <= 0: continue
		menu.add_icon_item(InventorySkin.furniture_preview(id),("◆ " if id in fresh else "")+"%s ×%d"%[ItemDB.get_furniture(id).get("name",id),count],warehouse_ids.size())
		menu.set_item_icon_max_width(warehouse_ids.size(),18)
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

var _error_time := 0.0

func _save_failed() -> void:
	_error_time = 3.0
	AudioManager.play_sfx("sfx_reject",-8)

func snapshot() -> Dictionary:
	return {"uid":GameState._next_furn_uid,"fixtures":GameState.manor_decor.duplicate(true),"placed":GameState.placed_furniture.duplicate(true),"bag":GameState.furniture_bag.duplicate(true)}

func record(previous: Dictionary) -> bool:
	if not SaveSystem.save_game():
		restore(previous)
		finish_change()
		_save_failed()
		return false
	history.append(previous)
	if history.size()>30: history.pop_front()
	future.clear()
	finish_change()
	return true

func finish_change() -> void:
	cancel()
	for wing: Stage in wings.values():
		wing.route.clear()
		wing.guest_target = {}
		wing.guest_pose = 0
		wing.visit_clock = 0.4
	GameState.furniture_changed.emit()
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
	var fresh: Array=GameState.business.get("salon",{}).get("unplaced",[])
	var idx:=fresh.find(piece_id) if from_stock else -1
	if idx>=0: fresh.remove_at(idx)
	if not record(before):
		if idx>=0: fresh.insert(idx,piece_id)
		refresh_ui()
		return false
	AudioManager.play_sfx("sfx_pack" if soft_piece else "sfx_place_wood", -9, 0.06)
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
	if record(before): AudioManager.play_sfx("sfx_pack", -9, 0.04)

func restore(s: Dictionary) -> void:
	GameState._next_furn_uid = s.uid
	GameState.manor_decor = s.fixtures
	GameState.placed_furniture = s.placed
	GameState.furniture_bag = s.bag

func _travel_history(source: Array, dest: Array) -> void:
	if source.is_empty(): return
	var before := snapshot()
	restore(source.back())
	if SaveSystem.save_game():
		dest.append(before)
		source.pop_back()
	else:
		restore(before)
		_save_failed()
	finish_change()

func undo() -> void:
	_travel_history(history,future)

func redo() -> void:
	_travel_history(future,history)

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
	return Layout.STATIONS.get(_nearest_fixture().get("furn_id",""),"")


func _nearest_fixture() -> Dictionary:
	var nearest := 1.1
	var fixture := {}
	for p in Layout.pieces(stage.room):
		if not Layout.STATIONS.has(p.furn_id): continue
		var area := Layout.bounds(p)
		var distance := stage.actor.distance_to(stage.actor.clamp(area.position,area.end))
		if distance < nearest:
			nearest = distance
			fixture = p
	return fixture

func nearby_seat() -> Dictionary:
	for p in Layout.pieces(stage.room):
		if Layout.is_seat(p) and Layout.point(p).distance_to(stage.actor)<1.65:
			if stage.guest_target != p: return p
	return {}

func _interact() -> void:
	if not stage.seated.is_empty():
		stage.seated = {}
		stage.player_pose = 0
		AudioManager.play_sfx("sfx_room_seat", -13, .025, 190, 1.13)
	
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
		AudioManager.play_sfx("sfx_room_seat", -10.0, .025, 190)
	elif stage.room == 0 and stage.door_near(): close()

func _draw_cursor() -> void:
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var p: Vector2 = Vector2(8,8)+d*5
		var extent := Vector2(1,2) if d.x else Vector2(2,1)
		_cursor.draw_rect(Rect2(p-extent,extent*2).grow(1),InventorySkin.INK)
		_cursor.draw_rect(Rect2(p-extent,extent*2),InventorySkin.GOLD)


func _back() -> void:
	if not selection.is_empty(): cancel()
	elif stage.edit: toggle_edit()
	else: close()


func _pad_button(button: int) -> bool:
	if button == JOY_BUTTON_B: _back()
	elif button == JOY_BUTTON_Y: toggle_edit()
	elif not stage.edit:
		if button != JOY_BUTTON_A: return false
		_interact()
	elif button == JOY_BUTTON_A:
		if selection.is_empty():
			var p := stage.pick(_pointer_pos)
			if not p.is_empty():
				begin_move(p)
				_pointer_pos = Stage.project(Layout.point(p))-Vector2(0,Stage.elevation(p,Layout.pieces(stage.room)))
		else: commit(_pointer_point(_pointer_pos))
	elif button == JOY_BUTTON_X:
		if not selection.is_empty(): stage.ghost.turn = posmod(int(stage.ghost.get("turn",0))+1,4)
		elif not stock.disabled:
			stock.show_popup()
			if stock.get_popup().item_count>0: stock.get_popup().set_focused_item(0)
	elif button == JOY_BUTTON_BACK and wallpapers.visible: wallpapers.show_popup()
	elif button == JOY_BUTTON_RIGHT_STICK and not store_button.disabled: store_selection()
	elif button == JOY_BUTTON_LEFT_SHOULDER: undo()
	elif button == JOY_BUTTON_RIGHT_SHOULDER: redo()
	elif button in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
		var step: Vector2 = {JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN,JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT}[button]
		_move_cursor(step*Vector2(10.5,5.25))
	else: return false
	return true


func _move_cursor(change: Vector2) -> void:
	var screen := (_pointer_pos+stage.position+change).clamp(Vector2(8,36),root.size-Vector2(8,28))
	_pointer_pos = screen-stage.position
	_cursor.position = screen.round()-Vector2(8,8)


func _input(event: InputEvent) -> void:
	if not visible or (suspended.is_valid() and suspended.call()): return
	if stock.get_popup().visible or wallpapers.get_popup().visible: return
	var pad: bool = event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>0.22)
	if pad and not _using_pad:
		_using_pad = true
		_pointer_pos = Stage.project(Vector2(5,5))
		refresh_ui()
	elif _using_pad and UiFeedback.pointer_intent(event):
		_using_pad = false
		refresh_ui()
	if event is InputEventJoypadButton and event.pressed and _pad_button(event.button_index):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _back()
			KEY_B: toggle_edit()
			KEY_R:
				if not selection.is_empty(): stage.ghost.turn = posmod(int(stage.ghost.get("turn",0))+1,4)
			KEY_Z:
				if stage.edit and (event.ctrl_pressed or event.meta_pressed): undo()
			KEY_Y:
				if stage.edit and (event.ctrl_pressed or event.meta_pressed): redo()
			KEY_E:
				if not stage.edit: _interact()
			_: return
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible: return
	if suspended.is_valid() and suspended.call():
		_cursor.hide()
		return
	if _using_pad and UiFeedback.active_pad < 0:
		_using_pad = false
		refresh_ui()
	if stock.get_popup().visible or wallpapers.get_popup().visible: return
	var motion := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if _using_pad and stage.edit:
		motion = Vector2(UiFeedback.pad_axis(JOY_AXIS_LEFT_X),UiFeedback.pad_axis(JOY_AXIS_LEFT_Y))
	motion += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	_walk_house(delta,motion.normalized())
	_cursor.visible = _using_pad and stage.edit
	if _cursor.visible:
		var axes := Vector2(UiFeedback.pad_axis(JOY_AXIS_RIGHT_X),UiFeedback.pad_axis(JOY_AXIS_RIGHT_Y))
		_move_cursor(axes.limit_length()*delta*175)
	if not selection.is_empty(): preview(_pointer_point(_pointer_pos if _cursor.visible else stage.get_local_mouse_position()))
	if _error_time>0:
		_error_time -= delta
		hint.get_parent().show()
		hint.text = "未能保存 · 已撤销更改"
		return
	stage.highlight = {}
	var fixture := {} if stage.edit else _nearest_fixture()
	var seat := nearby_seat() if fixture.is_empty() and not stage.edit else {}
	if _cursor.visible:
		hint.text = "右摇杆移动　A 拿起　X 家具箱　Y 完成" if selection.is_empty() else "A 放下　X 转向　B 取消"
	elif stage.edit:
		hint.text = "拖动家具　 B 完成　 Esc 退出布置" if selection.is_empty() else "点击放下　 R 转向　 右键取消"
	elif not stage.seated.is_empty(): hint.text = "E　起身"
	elif not stage.resident.is_empty() and Stage.project(stage.actor).distance_to(stage.guest_feet())<48: hint.text = "E　与%s交谈"%ItemDB.get_girl(stage.resident).get("name","住民")
	elif not fixture.is_empty():
		stage.highlight = fixture
		hint.text = "E　"+str(STATION_LABELS[Layout.STATIONS[stage.highlight.furn_id]])
	elif not seat.is_empty():
		stage.highlight = seat
		hint.text = "E　坐下"
	elif stage.near_door()>=0: hint.text = "通往　"+str(TITLES[stage.near_door()])
	elif stage.room==0 and stage.door_near(): hint.text = "E　返回街道"
	else: hint.text = ""
	if _using_pad and not stage.edit:
		hint.text = hint.text.replace("E　","A　") if not hint.text.is_empty() else "Y 布置　B 出门"
	hint.get_parent().visible=not hint.text.is_empty()
