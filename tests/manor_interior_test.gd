extends Node
const Layout := preload("res://scripts/world/manor_layout.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ",message)
		failures += 1

func _ready() -> void:
	SaveSystem.save_path = "user://manor_rehearsal_%d.json"%OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await get_tree().process_frame
	check(estate.cam.zoom == TileWorld.WORLD_ZOOM,"庄园进场使用正常探索视距")
	var previous_day := GameState.day
	var previous_story: Dictionary = GameState.guide_state.duplicate(true)
	GameState.guide_state.get_or_add("story",{}).stage="done"
	GameState.day=29
	estate._show_day_pacing_banner()
	check("pacing_day_29" in GameState.guide_state.get("seen_hints",[]),"首日引导完成后仍提示税期")
	var notices := estate.story_banner._queue.size()
	estate._show_day_pacing_banner()
	check(estate.story_banner._queue.size()==notices,"每日税期提示不重复")
	GameState.day=previous_day
	GameState.guide_state=previous_story
	key_press(KEY_Z)
	check(estate.cam.zoom == TileWorld.WORLD_ZOOM,"庄园街面按 Z 保持原视距")
	var door: Dictionary = {}
	for s in estate._hotspots:
		if s.kind == "manor": door = s
	check(not door.is_empty(),"庄园正门")
	estate.player.global_position = door.pos+Vector2(0,16)
	estate._process(0)
	check(estate._nearest_hotspot.get("kind") == "manor","正门位置出现可用的进入提示")
	estate.cam.reset_smoothing()
	await snap("领主宅街面正门")
	await check_build_input(estate)
	estate._process(0)
	key_press(KEY_E)
	var room := estate.manor
	verify_projection(room.stage)
	var original_count := GameState.manor_decor.size()
	Layout.ensure_fixtures()
	check(GameState.manor_decor.size()==original_count,"反复进宅不会重复安装设施")
	await snap("领主宅大厅设施")
	var pool := Layout.pieces(0)
	for id in [Layout.STASH,Layout.BENCH,Layout.GALLERY]:
		var station: Dictionary = pool.filter(func(p): return p.furn_id==id)[0]
		room.stage.actor = Layout.point(station)+Vector2(0,-Layout.footprint(id,0).y/2-0.3)
		room._process(0)
		check(room.stage.highlight == station,"高亮与交互目标一致 "+id)
		if id == Layout.GALLERY: await snap("陈列台交互")
		key_press(KEY_E)
		if id==Layout.STASH:
			check(estate.inv_modal.visible,"仓库箱打开当前存档的主仓")
			estate.inv_modal.close_modal()
		else:
			check(estate.workbench_modal.visible and estate.workbench_modal.current_tab==(0 if id==Layout.BENCH else 2),"设施打开对应的工坊或陈列页")
			estate.workbench_modal.close_modal()
		check(room.visible,"关闭功能页仍在宅内")
	check(room.visible and estate.player.controls_locked,"从街面进入并锁定横版控制")
	room.switch_room(2)
	check(room.stage.room == 0,"扩建前客房保持关闭")
	room.switch_room(6)
	check(room.stage.room == 6,"独立领主卧室")
	room.switch_room(0)
	room.stage.actor = Vector2(5,0.35)
	var hall := room.stage
	for i in 16: room._walk_house(1.0/60,Vector2(2,-1).normalized())
	check(room.wings[0]==hall and hall.visible and room.stage.actor.y>9,"同一宅内跨过门槛，邻房持续显示")
	check(room.stage.room == 1,"从大厅走到绯红客室门口进入")
	check(room.stage.resident == "vivian","已到访的薇薇安接待")
	await get_tree().process_frame
	room.stage.actor = Vector2(6.5,6.5)
	check(not Layout.walkable(Vector2(2,5),Layout.pieces(1)),"桌脚阻挡行走")
	# All wings tick while the player is elsewhere. Observe the natural sit
	# instead of asking for a second visit when the first is in progress.
	for i in 900:
		if room.stage.guest_pose == 2 and room.stage.seat_blend >= 1.0: break
		room.stage.tick(1.0/60,Vector2.ZERO)
	check(room.stage.guest_pose == 2,"住民绕家具落座")
	var seat_facings := [Vector2(-2,1),Vector2(-2,-1),Vector2(2,-1),Vector2(2,1)]
	for turn in 4:
		check(room.stage.seat_direction({"turn":turn}).is_equal_approx(seat_facings[turn].normalized()),"坐姿沿椅面投影 "+str(turn))
	await snap("领主宅会客实机")
	if OS.get_environment("LAF_MANOR_FRAMES")!="":
		for turn in 4:
			room.stage.guest_target.turn = turn
			room.stage.visit_clock = 10
			room.stage.queue_redraw()
			await snap("坐向_%d"%turn)
		room.stage.guest_target.turn = 0
	await capture_walk(room)
	room.stage.actor = room.stage.guest
	room._interact()
	check(estate.romance_modal.visible,"室内交谈沿用好感系统")
	estate.romance_modal.close_modal()
	room.toggle_edit()
	var table: Dictionary = {}
	var cup: Dictionary = {}
	for p in Layout.pieces(1):
		if p.furn_id == Layout.TABLE: table = p
		if p.furn_id == Layout.CUP: cup = p
	# Put the cup off-centre, rotate the parent through all quarters, and verify
	# the rendered preview, committed position, hit box and persistence agree.
	cup.mx = float(table.mx)+0.5
	var pivot := Layout.point(table)
	for turn in range(1,5):
		room.begin_move(table)
		room.stage.ghost.turn = turn%4
		var expected := pivot+Layout.rotate_offset(Vector2(0.5,0),turn)
		check(room.preview(pivot) and room.stage.ghost_children.size()==1,"整桌旋转预览")
		check(Layout.point(room.stage.ghost_children[0]).is_equal_approx(expected),"杯子预览绕桌心旋转")
		check(room.commit(pivot) and Layout.point(cup).is_equal_approx(expected),"杯子落点一致")
		check(int(cup.turn)==turn%4 and Layout.support(cup,Layout.pieces(1)).get("uid")==table.uid,"转向与承托一致")
	cup.mx = table.mx
	room.begin_move(table)
	check(not room.commit(Vector2(-2,-2)),"越界预览保持原位")
	check(room.commit(Vector2(3.5,7)),"整桌移动")
	check(Layout.point(cup) == Vector2(3.5,7),"杯子随桌移动")
	room.undo()
	check(Layout.point(Layout.pieces(1).filter(func(p):return p.furn_id==Layout.CUP)[0]) == pivot,"撤销带回随动物件")
	room.redo()
	room.begin_move(Layout.pieces(1).filter(func(p):return p.furn_id==Layout.TABLE)[0])
	room.switch_room(0)
	check(room.commit(Vector2(2,2)),"家具组跨房移动")
	room.take_from_stock(room.warehouse_ids.find("furn_rose_vase"))
	check(room.commit(Vector2(2,2.5)),"背包花瓶放上餐桌")
	check(int(GameState.furniture_bag.furn_rose_vase)==0,"家具库存扣一次")
	room.take_from_stock(room.warehouse_ids.find("furn_candelabra"))
	check(room.commit(Vector2(2.75,2)),"银枝烛台摆在餐桌上")
	var candle: Dictionary = Layout.pieces(0).filter(func(p):return p.furn_id=="furn_candelabra" and p.has("mx"))[0]
	check(not Layout.support(candle,Layout.pieces(0)).is_empty(),"烛台承托与渲染高度一致")
	check(SaveSystem.load_game(),"室内存档可重载")
	check(Layout.pieces(0).any(func(p): return p.furn_id=="furn_rose_vase" and p.has("mx")),"读档恢复家具坐标")
	for i in 4:
		var index := i+2
		var who: String = ["arachne","luna","ignis","celine"][i]
		GameState.lair_rooms[index].unlocked = true
		GameState.lair_rooms[index].resident_id = who
		GameState.girls_state[who].status = "settled"
		GameState.girls_state[who].lair_idx = index
		room.switch_room(index)
		check(room.stage.resident == who,"已入住角色进入自己的房间 "+who)
		room.stage.edit = false
		room.stage.plan_visit(Layout.pieces(index))
		var before_walk: Vector2 = room.stage.guest
		for frame in 25: room.stage.tick(1.0/60,Vector2.ZERO)
		check(before_walk.distance_to(room.stage.guest)>0.1,"空房仍有可行走路径 "+who)
		await get_tree().process_frame
	room.close()
	check(not estate.player.controls_locked,"返回街道解锁角色")
	_check_passage()
	SaveSystem.delete_save()
	print("MANOR INTERIOR: %d failures"%failures)
	AudioManager.quit_game(1 if failures else 0)

func _check_passage() -> void:
	var saved := GameState.to_save_dict()
	var stand: Dictionary = saved.manor_decor.filter(func(p): return p.uid==-103)[0]
	stand.mx = 4.5
	stand.my = 8.75
	check(GameState.load_save_dict(saved),"读入旧展架布局")
	for y in range(16,21):
		check(Layout.walkable(Vector2(5,y*.5),Layout.pieces(0),0),"大厅到卧室通路")
	var hall := Layout.pieces(0)
	var display: Dictionary = hall.filter(func(p): return p.uid==-103)[0]
	check(Layout.point(display)==Layout.DISPLAY_SPOT,"默认陈列台移至后墙")
	var candidate := display.duplicate()
	candidate.mx = 5
	candidate.my = 8.75
	check(not Layout.valid(candidate,hall,[]),"装修不可封堵卧室通道")
	var taken := saved.duplicate(true)
	taken.placed_furniture.append({"uid":905,"furn_id":Layout.CHAIR,"room_idx":0,"mx":8,"my":1.25,"turn":0})
	check(GameState.load_save_dict(taken),"读取玩家已占用的新位置")
	display = Layout.pieces(0).filter(func(p): return p.uid==-103)[0]
	check(Layout.point(display)==Vector2(4.5,8.75),"已布置的位置不被覆盖")
	stand.mx = 2
	stand.my = 1
	check(GameState.load_save_dict(saved),"读取自定义陈列台")
	display = Layout.pieces(0).filter(func(p): return p.uid==-103)[0]
	check(Layout.point(display)==Vector2(2,1),"自定义位置不移动")


func key_press(code: Key, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.ctrl_pressed = ctrl
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event,true)

func pad_press(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	get_viewport().push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event,true)


func click_at(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	get_viewport().push_input(event,true)

func check_build_input(estate: HomesteadScene) -> void:
	var room := estate.manor
	key_press(KEY_B)
	await get_tree().process_frame
	check(room.visible and room.stage.edit,"街面按 B 打开室内装修")
	await snap("大厅装修_打开")
	var stage := room.stage
	var source := stage.project(Vector2(4.6,4))-Vector2(0,Layout.top_height(Layout.TABLE))+stage.position
	click_at(source,true)
	check(room.selection.get("furn_id")==Layout.TABLE,"实体鼠标点中餐桌不报错")
	if room.selection.is_empty(): return
	var destination := Vector2(2,2)
	click_at(stage.project(destination)+stage.position,false)
	check(room.selection.is_empty() and Layout.pieces(0).any(func(p): return p.furn_id==Layout.TABLE and Layout.point(p)==destination),"实体鼠标拖动放下")
	await snap("大厅装修_移动")
	key_press(KEY_Z)
	check(Layout.pieces(0).any(func(p): return p.furn_id==Layout.TABLE and Layout.point(p)==destination),"单按 Z 不撤销")
	key_press(KEY_Z,true)
	check(Layout.pieces(0).any(func(p): return p.furn_id==Layout.TABLE and Layout.point(p)==Vector2(4,4)),"装修快捷键撤销")
	# Both dragging and undo must restore the stock, layout and history on an I/O failure.
	var original := room.snapshot()
	var path := SaveSystem.save_path
	SaveSystem.save_path = path.path_join("blocked")
	var table: Dictionary = Layout.pieces(0).filter(func(p): return p.furn_id==Layout.TABLE)[0]
	room.begin_move(table)
	check(not room.commit(destination) and room.snapshot()==original and room.history.is_empty(),"家具落盘失败恢复原位")
	room.redo()
	check(room.snapshot()==original and not room.future.is_empty(),"重做失败保留历史")
	SaveSystem.save_path = path
	key_press(KEY_B)
	check(not stage.edit,"按 B 退出装修")
	var button_point := room.edit_button.get_global_rect().get_center()
	click_at(button_point,true)
	click_at(button_point,false)
	check(stage.edit,"点击布置按钮也能打开装修")
	key_press(KEY_ESCAPE)
	check(not stage.edit,"Esc 离开装修模式")
	pad_press(JOY_BUTTON_Y)
	await get_tree().process_frame
	check(stage.edit and room._cursor.visible,"手柄进入布置，显示独立光标")
	for i in 2: pad_press(JOY_BUTTON_DPAD_RIGHT)
	for i in 6: pad_press(JOY_BUTTON_DPAD_UP)
	pad_press(JOY_BUTTON_A)
	check(room.selection.get("furn_id")==Layout.TABLE,"手柄选择实物餐桌")
	if not room.selection.is_empty():
		var turn := int(stage.ghost.get("turn",0))
		pad_press(JOY_BUTTON_X)
		check(stage.ghost.turn==(turn+1)%4,"手柄旋转预览")
		for i in 8: pad_press(JOY_BUTTON_DPAD_UP)
		pad_press(JOY_BUTTON_A)
		check(room.selection.is_empty() and Layout.pieces(0).any(func(p): return p.furn_id==Layout.TABLE and Layout.point(p)==destination),"手柄移动并放下")
		pad_press(JOY_BUTTON_LEFT_SHOULDER)
		check(Layout.pieces(0).any(func(p): return p.furn_id==Layout.TABLE and Layout.point(p)==Vector2(4,4)),"手柄撤销保存")
		for i in 6: pad_press(JOY_BUTTON_DPAD_DOWN)
		for i in 2: pad_press(JOY_BUTTON_DPAD_RIGHT)
		pad_press(JOY_BUTTON_A)
		check(not room.selection.is_empty(),"手柄再次拿起")
		pad_press(JOY_BUTTON_B)
		check(room.selection.is_empty() and stage.edit,"手柄取消选择，留在布置中")
	if stage.edit: pad_press(JOY_BUTTON_B)
	check(not stage.edit,"手柄退出布置")
	pad_press(JOY_BUTTON_B)
	check(not room.visible and not estate.player.controls_locked,"手柄退出装修返回可操作街道")

func verify_projection(stage: Node2D) -> void:
	var empty: Array[Dictionary] = []
	var all_ids: Array = preload("res://scripts/data/furniture_art.json").data["items"].duplicate()
	all_ids.append_array(preload("res://scripts/data/furniture_art.json").data.commissions)
	all_ids.append_array([Layout.CUP,Layout.CHAIR,Layout.GALLERY])
	for id: String in ItemDB.FURNITURE_DEFS: check(id in all_ids,"家具目录包含 "+id)
	var ground_point := Vector2(3.25,4.5)
	var screen: Vector2 = stage.project(ground_point)
	check(stage.ground(screen).is_equal_approx(ground_point),"投影和拾取互逆")
	check(stage.project(ground_point+Vector2.RIGHT)-screen==Vector2(21,10.5),"地板 X 轴 2:1")
	check(stage.project(ground_point+Vector2.DOWN)-screen==Vector2(-21,10.5),"地板 Y 轴 2:1")
	var image: Image = stage.FURNITURE.get_image()
	for id: String in all_ids:
		check(Layout.VIEWS.data.has(id),"家具具有独立投影 "+id)
		for turn in 4:
			var p := {"furn_id":id,"turn":turn,"mx":ground_point.x,"my":ground_point.y,"uid":1}
			var tex: AtlasTexture = stage.texture_for(id,turn)
			check(tex.get_size().x>0 and Rect2i(Vector2i.ZERO,image.get_size()).encloses(Rect2i(tex.region)),"四向图块有效 "+id)
			var f: Array = Layout.VIEWS.data[id].frames[turn]
			var rect: Rect2 = stage.furniture_rect(p,empty)
			var center := rect.position+Vector2(f[4],f[5])+Vector2(0,stage.elevation(p,empty))
			check(center.distance_to(screen)<0.72,"裁图原点与地面格心在半像素内 "+id)
			if id not in [Layout.RUG,Layout.TABLE]: continue
			# Check the actual baked alpha silhouette, independently sampled from
			# the running game's grid. A right angle or side-view bitmap fails.
			var bounds := Layout.bounds(p)
			var mismatches := 0
			for y in range(int(rect.position.y)-1,int(rect.end.y)+1):
				for x in range(int(rect.position.x)-1,int(rect.end.x)+1):
					var pixel := Vector2(x+.5,y+.5)
					var cell: Vector2 = stage.ground(pixel+(screen-center)+Vector2(0,Layout.top_height(id)))
					var inner := bounds.grow(-0.1).has_point(cell)
					var outer := bounds.grow(0.1).has_point(cell)
					var opaque := false
					if rect.has_point(pixel):
						var src := Vector2i((pixel-rect.position).floor()+tex.region.position)
						opaque = image.get_pixelv(src).a>0.5
					var above_far_edge := cell.x < bounds.position.x-0.1 or cell.y < bounds.position.y-0.1
					if inner and not opaque: mismatches += 1
					if opaque and (not outer if id==Layout.RUG else above_far_edge): mismatches += 1
			check(mismatches==0,"实际轮廓与投影一致 "+id+" "+str(turn))

func capture_walk(room: CanvasLayer) -> void:
	if OS.get_environment("LAF_MANOR_FRAMES").is_empty() or DisplayServer.get_name()=="headless": return
	room.stage.actor = Vector2(7,7)
	room.stage.guest_pose = 0
	room.stage.guest_target = {}
	room.stage.plan_visit(Layout.pieces(1))
	for i in range(90):
		if i==0: Input.action_press("ui_left")
		if i==14:
			Input.action_release("ui_left")
			Input.action_press("ui_up")
		if i==32:
			Input.action_release("ui_up")
			Input.action_press("ui_right")
		if i==43: Input.action_release("ui_right")
		for frame in 3: await get_tree().process_frame
		await snap("步态_%03d"%i)

func snap(label: String) -> void:
	var path := OS.get_environment("LAF_MANOR_FRAMES")
	if path.is_empty() or DisplayServer.get_name()=="headless": return
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(path.path_join(label+".png"))
