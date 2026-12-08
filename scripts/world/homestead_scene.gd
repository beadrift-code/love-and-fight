class_name HomesteadScene
extends Node2D
## 白昼横版领地大地图 v2（4 间可扩展怪物窝点 + 5 主题墙纸切换 + 怪物娘自主散步生活 AI + 商人声望集市 + 深渊竖井）

const MAP_W: int = 190
const MAP_H: int = 44
const GROUND_Y: int = 33


var tile_world: TileWorld = null
var player: PlayerSide = null
var cam: Camera2D = null
var hud: HudBar = null
var map_overlay: RaidMapOverlay
var _map_timer := 0.0
var inv_modal: InventoryModal = null
var shop_modal: ShopModal = null
var romance_modal: RomanceModal = null
var workbench_modal: WorkbenchModal = null

var _furn_layer: Node2D = null
var _npc_layer: Node2D = null
var _build_overlay: Node2D = null
var _build_bar: PanelContainer = null
var _build_info_lbl: Label = null
var _build_btns_box: HBoxContainer = null
var _report_panel: PanelContainer = null

var build_mode: bool = false
var selected_furn_id: String = ""

var _hotspots: Array[Dictionary] = []
var _nearest_hotspot: Dictionary = {}
# 怪物娘实时生活 AI 节点：{gid: {spr, sign_lbl, home_min_x, home_max_x, target_x, pause_t, hotspot_idx}}
var _girl_ai: Dictionary = {}
var _npc_anim_t: float = 0.0


func _ready() -> void:
	AudioManager.play_bgm("bgm_hub", -9.0)
	_setup_parallax()

	tile_world = TileWorld.new()
	add_child(tile_world)
	_furn_layer = Node2D.new()
	_furn_layer.z_index = 1
	add_child(_furn_layer)
	_npc_layer = Node2D.new()
	_npc_layer.z_index = 3
	add_child(_npc_layer)

	_build_domain_terrain()
	_rebuild_placed_furniture_and_npcs()

	player = PlayerSide.new()
	player.tile_world = tile_world
	player.position = Vector2(89.0 * 16.0, float(GROUND_Y * 16))
	add_child(player)

	cam = Camera2D.new()
	cam.add_to_group("main_cam")
	cam.zoom = TileWorld.WORLD_ZOOM
	cam.limit_left = 0
	cam.limit_right = MAP_W * 16
	cam.limit_top = -10 * 16
	cam.limit_bottom = MAP_H * 16
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	player.add_child(cam)

	_build_overlay = Node2D.new()
	_build_overlay.z_index = 14
	_build_overlay.draw.connect(_draw_build_overlay)
	add_child(_build_overlay)

	hud = HudBar.new()
	add_child(hud)
	hud.bind_player(player, false)

	map_overlay = RaidMapOverlay.new()
	add_child(map_overlay)
	map_overlay.setup(tile_world, false)
	_reveal_estate()

	inv_modal = InventoryModal.new()
	inv_modal.closed.connect(_sync_player_lock)
	add_child(inv_modal)

	shop_modal = ShopModal.new()
	shop_modal.closed.connect(_sync_player_lock)
	add_child(shop_modal)

	romance_modal = RomanceModal.new()
	romance_modal.closed.connect(_sync_player_lock)
	add_child(romance_modal)

	workbench_modal = WorkbenchModal.new()
	workbench_modal.closed.connect(_sync_player_lock)
	add_child(workbench_modal)

	_create_build_mode_toolbar()
	_check_show_raid_report()

	GameState.furniture_changed.connect(_on_furniture_or_room_updated)
	GameState.romance_changed.connect(_on_romance_changed)


func _exit_tree() -> void:
	if GameState.furniture_changed.is_connected(_on_furniture_or_room_updated):
		GameState.furniture_changed.disconnect(_on_furniture_or_room_updated)
	if GameState.romance_changed.is_connected(_on_romance_changed):
		GameState.romance_changed.disconnect(_on_romance_changed)


func _on_romance_changed(_gid: String) -> void:
	if is_inside_tree():
		_rebuild_placed_furniture_and_npcs()


func _setup_parallax() -> void:
	var sky := CanvasLayer.new()
	sky.layer = -50
	add_child(sky)
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://assets/sprites/backgrounds/bg_day_sky.png")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _wallpaper_to_bg_id(wp: String) -> int:
	match wp:
		"gothic_crimson": return TileWorld.BG_CRIMSON_VELVET
		"astral_mystic": return TileWorld.BG_ASTRAL_WALL
		"glow_alchemy": return TileWorld.BG_ALCH_WALL
		"spider_silk": return TileWorld.BG_ASTRAL_WALL
		"lava_hearth": return TileWorld.BG_DARK_TIMBER
	return TileWorld.BG_MANOR_STONE


func _build_domain_terrain() -> void:
	tile_world.setup_world(MAP_W, MAP_H, false, false, true)
	for x in range(MAP_W):
		var surface_tile: int = TileWorld.T_GRASS
		if (x >= 28 and x <= 74) or (x >= 81 and x <= 122) or (x >= 130 and x <= 160):
			surface_tile = TileWorld.T_MOSS_COBBLE
		if x >= 153 and x <= 155:
			for sy in range(GROUND_Y, MAP_H):
				tile_world.set_bg(x, sy, TileWorld.BG_DUNGEON_WALL)
				if sy == GROUND_Y: tile_world.set_tile(x, sy, TileWorld.T_PLATFORM)
			continue
		tile_world.set_tile(x, GROUND_Y, surface_tile)
		for y in range(GROUND_Y + 1, GROUND_Y + 4): tile_world.set_tile(x, y, TileWorld.T_DIRT)
		for y in range(GROUND_Y + 4, MAP_H): tile_world.set_tile(x, y, TileWorld.T_STONE)

	for x in range(0, 14):
		for y in range(10, GROUND_Y): tile_world.set_tile(x, y, TileWorld.T_STONE)
	for x in range(MAP_W - 14, MAP_W):
		for y in range(10, GROUND_Y): tile_world.set_tile(x, y, TileWorld.T_STONE)

	for lx in [30, 42, 58, 73, 127, 144, 151]:
		for py in range(GROUND_Y - 3, GROUND_Y): tile_world.set_tile(lx, py, TileWorld.T_WOOD_BEAM)
		tile_world.set_tile(lx, GROUND_Y - 4, TileWorld.T_LANTERN)

	_stamp_manor_and_lair_shells()
	tile_world.finish_generation()


func _stamp_manor_and_lair_shells() -> void:
	for x in range(80, 123):
		for y in range(13, GROUND_Y):
			tile_world.set_tile(x, y, TileWorld.T_EMPTY)
			tile_world.set_bg(x, y, TileWorld.BG_NONE)

	var any_upper_unlocked: bool = false
	for r in GameState.lair_rooms:
		if not bool(r.get("unlocked", false)): continue
		var ridx: int = int(r["idx"])
		if ridx >= 2: any_upper_unlocked = true
		var rx: int = int(r["tx"])
		var ry: int = int(r["ty"])
		var rw: int = int(r["tw"])
		var rh: int = int(r["th"])
		var bg_id: int = _wallpaper_to_bg_id(str(r.get("wallpaper", "manor_stone")))

		for yy in range(ry, ry + rh + 1):
			for xx in range(rx, rx + rw):
				if yy < GROUND_Y: tile_world.set_bg(xx, yy, bg_id)
				var is_rf: bool = (yy == ry or yy == ry + rh)
				var is_sw: bool = (xx == rx or xx == rx + rw - 1)
				if is_rf:
					tile_world.set_tile(xx, yy, TileWorld.T_MANOR_BRICK)
				elif is_sw:
					var is_door: bool = (yy >= ry + rh - 3 and yy < ry + rh)
					if not is_door: tile_world.set_tile(xx, yy, TileWorld.T_MANOR_BRICK)

	# Courtyard wooden platform staircase up to 2nd floor rooms (Room 2 & Room 3)!
	if any_upper_unlocked:
		for sy in [30, 27, 24]:
			tile_world.set_tile(100, sy, TileWorld.T_PLATFORM)
			tile_world.set_tile(101, sy, TileWorld.T_PLATFORM)


func _on_furniture_or_room_updated() -> void:
	_stamp_manor_and_lair_shells()
	_rebuild_placed_furniture_and_npcs()
	_refresh_build_toolbar()


func _rebuild_placed_furniture_and_npcs() -> void:
	for c in _furn_layer.get_children(): c.queue_free()
	for c in _npc_layer.get_children(): c.queue_free()
	_hotspots.clear()
	_girl_ai.clear()

	# 1. Market Street Stalls
	for sh in [
		{"tx": 34, "prop": "prop_shop_smith", "npc": "npc_smith", "kind": "smith", "title": "巴林军械维修铺 (Lv.%d)" % GameState.get_merchant_level("smith")},
		{"tx": 50, "prop": "prop_shop_furn", "npc": "npc_carpenter", "kind": "furniture", "title": "薇尔莉特家具地产行 (Lv.%d)" % GameState.get_merchant_level("furniture")},
		{"tx": 66, "prop": "prop_shop_alch", "npc": "npc_alchemist", "kind": "alchemy", "title": "鸦羽炼金黑市铺 (Lv.%d)" % GameState.get_merchant_level("alchemy")},
	]:
		var wx: float = float(int(sh["tx"]) * 16)
		var wy: float = float(GROUND_Y * 16)
		var stall := Sprite2D.new()
		stall.texture = load("res://assets/sprites/furniture/%s.png" % str(sh["prop"])) as Texture2D
		stall.position = Vector2(wx, wy - 28.0)
		_furn_layer.add_child(stall)

		var nspr := Sprite2D.new()
		nspr.texture = load("res://assets/sprites/characters/%s.png" % str(sh["npc"])) as Texture2D
		nspr.hframes = 2
		nspr.position = Vector2(wx + 12.0, wy - 24.0)
		nspr.add_to_group("idle_2f_npc")
		_npc_layer.add_child(nspr)

		_add_world_sign(Vector2(wx, wy - 66.0), str(sh["title"]), Color("#fae078"))
		_hotspots.append({"pos": Vector2(wx, wy - 16.0), "kind": "shop", "param": str(sh["kind"]), "label": "按 [E] 交易 — %s" % str(sh["title"])})

	# 2. Manor Stash Chest + Interactive Forge Workbench & T6 Trophy Pedestal!
	var stash_pos := Vector2(96.0 * 16.0, float(GROUND_Y * 16) - 16.0)
	var st_spr := Sprite2D.new()
	st_spr.texture = load("res://assets/sprites/furniture/furn_stash_chest.png") as Texture2D
	st_spr.position = stash_pos
	_furn_layer.add_child(st_spr)
	_hotspots.append({"pos": stash_pos, "kind": "stash", "param": "", "label": "按 [E] 打开领主主宅大仓库 (10×8 塔科夫网格)"})

	var wb_pos := Vector2(92.5 * 16.0, float(GROUND_Y * 16) - 16.0)
	var wb_spr := Sprite2D.new()
	wb_spr.texture = load("res://assets/sprites/furniture/prop_workbench.png") as Texture2D
	wb_spr.position = wb_pos
	_furn_layer.add_child(wb_spr)
	_hotspots.append({"pos": wb_pos, "kind": "workbench", "param": "", "label": "按 [E] 打开主宅工坊 (改枪附魔 / 悬赏委托 / 大红陈列 / 一键补给)"})

	# Render permanently mounted T6 Secret Red Trophies on Manor Wall Showcase!
	for ti in range(GameState.displayed_trophies.size()):
		var tid: String = GameState.displayed_trophies[ti]
		var ip: String = str(ItemDB.get_item(tid).get("icon", ""))
		if ip != "" and ResourceLoader.exists(ip):
			var tspr := Sprite2D.new()
			tspr.texture = load(ip) as Texture2D
			tspr.scale = Vector2(0.65, 0.65)
			tspr.position = Vector2((85.5 + float(ti) * 2.2) * 16.0, float((GROUND_Y - 4) * 16))
			_furn_layer.add_child(tspr)

	# 3. Placed Furniture & Room Plaques
	for pf in GameState.placed_furniture:
		var fdef: Dictionary = ItemDB.get_furniture(str(pf["furn_id"]))
		if fdef.is_empty(): continue
		var sp_path: String = str(fdef.get("sprite", ""))
		if not ResourceLoader.exists(sp_path): continue
		var fspr := Sprite2D.new()
		fspr.texture = load(sp_path) as Texture2D
		fspr.centered = false
		fspr.position = Vector2(float(int(pf["tx"]) * 16), float(int(pf["ty"]) * 16))
		_furn_layer.add_child(fspr)

	for r in GameState.lair_rooms:
		if not bool(r.get("unlocked", false)): continue
		var ridx: int = int(r["idx"])
		var ev: Dictionary = GameState.evaluate_room(ridx)
		var rx_px: float = float((int(r["tx"]) + int(r["tw"]) / 2) * 16)
		var ry_px: float = float(int(r["ty"]) * 16) - 14.0
		if ridx == 0:
			_add_world_sign(Vector2(rx_px, ry_px), "领主主宅 (舒适 %d)" % int(ev.get("comfort", 0)), Color("#ded5d8"))
		else:
			var res_id: String = str(r.get("resident_id", ""))
			if res_id != "":
				var gnm: String = str(ItemDB.get_girl(res_id).get("name", res_id))
				_add_world_sign(Vector2(rx_px, ry_px), "♥ %s的窝点 (舒适 %d)" % [gnm, int(ev.get("comfort", 0))], Color("#e85d68"))
			else:
				_add_world_sign(Vector2(rx_px, ry_px), "%s | 舒适 %d (按B装修)" % [str(r["name"]), int(ev.get("comfort", 0))], Color("#8ce6eb"))

	# 4. Visitor Carriage & All Active / Settled Monster Girls with Living AI!
	var car_pos := Vector2(135.0 * 16.0, float(GROUND_Y * 16) - 32.0)
	var car_spr := Sprite2D.new()
	car_spr.texture = load("res://assets/sprites/furniture/prop_carriage.png") as Texture2D
	car_spr.position = car_pos
	_furn_layer.add_child(car_spr)
	_add_world_sign(Vector2(car_pos.x, car_pos.y - 42.0), "暗月访客驿站 (每10天新访客)", Color("#cfa8f5"))

	for gid in GameState.girls_state.keys():
		var gs: Dictionary = GameState.girls_state[gid]
		var st: String = str(gs.get("status", "away"))
		if st not in ["visiting", "settled"]: continue
		var gdef: Dictionary = ItemDB.get_girl(gid)
		var gpos := Vector2(140.5 * 16.0, float(GROUND_Y * 16))
		var min_x: float = 138.0 * 16.0
		var max_x: float = 145.0 * 16.0
		if st == "settled":
			var l_idx: int = clampi(int(gs.get("lair_idx", 1)), 1, GameState.lair_rooms.size() - 1)
			var lr: Dictionary = GameState.lair_rooms[l_idx]
			gpos = Vector2(float((int(lr["tx"]) + 9) * 16), float((int(lr["ty"]) + int(lr["th"])) * 16))
			min_x = float((int(lr["tx"]) + 3) * 16)
			max_x = float((int(lr["tx"]) + int(lr["tw"]) - 3) * 16)

		var gspr := Sprite2D.new()
		var sp_file: String = str(gdef.get("sprite", "res://assets/sprites/characters/girl_vivian_sheet.png"))
		if not ResourceLoader.exists(sp_file):
			sp_file = "res://assets/sprites/characters/girl_vivian_sheet.png"
		gspr.texture = load(sp_file) as Texture2D
		gspr.modulate = gdef.get("tint", Color.WHITE)
		gspr.hframes = 4
		gspr.position = gpos + Vector2(0, -24.0)
		_npc_layer.add_child(gspr)

		var sign_l: Label = _add_world_sign(gpos + Vector2(0, -54.0), "♥ %s (%s)" % [str(gdef.get("name", "")), GameState.get_relationship_label(gid)], Color("#e85d68"))
		var hs_idx: int = _hotspots.size()
		_hotspots.append({"pos": gpos + Vector2(0, -16.0), "kind": "girl", "param": gid, "label": "按 [E] 与【%s】交谈 / 赠礼 / 定居 / 缔结契约" % str(gdef.get("name", ""))})
		_girl_ai[gid] = {
			"spr": gspr, "sign": sign_l, "min_x": min_x, "max_x": max_x,
			"target_x": gpos.x, "pause_t": 1.8, "hs_idx": hs_idx, "settled": (st == "settled")
		}

	# 5. Abyss Elevator
	var elev_pos := Vector2(154.5 * 16.0, float(GROUND_Y * 16) - 32.0)
	var elev_spr := Sprite2D.new()
	elev_spr.texture = load("res://assets/sprites/furniture/prop_elevator_cage.png") as Texture2D
	elev_spr.position = elev_pos
	_furn_layer.add_child(elev_spr)
	_add_world_sign(Vector2(elev_pos.x, elev_pos.y - 42.0), "⬇ 深渊升降主竖井 (夜晚随机肉鸽搜打撤)", Color("#e85d68"))
	_hotspots.append({"pos": Vector2(elev_pos.x, float(GROUND_Y * 16) - 16.0), "kind": "raid_elevator", "param": "", "label": "按 [E] 拉闸入夜 — 乘升降笼下探随机深渊搜打撤！"})


func _add_world_sign(pos: Vector2, txt: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.position = pos - Vector2(90, 0)
	lbl.custom_minimum_size = Vector2(180, 16)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", col)
	_furn_layer.add_child(lbl)
	return lbl


func _create_build_mode_toolbar() -> void:
	var layer_ui := CanvasLayer.new()
	layer_ui.layer = 20
	add_child(layer_ui)

	_build_bar = PanelContainer.new()
	_build_bar.position = Vector2(8, 246)
	_build_bar.size = Vector2(624, 68)
	_build_bar.visible = false
	layer_ui.add_child(_build_bar)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_build_bar.add_child(vb)

	_build_info_lbl = Label.new()
	_build_info_lbl.text = "◆ 窝点装修模式 (左键摆放 | 右键回收画面家具 | B键退出)"
	_build_info_lbl.add_theme_color_override("font_color", Color("#fae078"))
	vb.add_child(_build_info_lbl)

	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	_build_btns_box = HBoxContainer.new()
	_build_btns_box.add_theme_constant_override("separation", 5)
	sc.add_child(_build_btns_box)


func toggle_build_mode() -> void:
	if _any_modal_open(): return
	build_mode = not build_mode
	player.build_mode_override = build_mode
	_build_bar.visible = build_mode
	if build_mode: _refresh_build_toolbar()
	_build_overlay.queue_redraw()


func _refresh_build_toolbar() -> void:
	if _build_btns_box == null: return
	for c in _build_btns_box.get_children(): c.queue_free()

	var first_avail: String = ""
	for fid in GameState.furniture_bag.keys():
		var cnt: int = int(GameState.furniture_bag[fid])
		if cnt <= 0: continue
		if first_avail == "": first_avail = fid
		var fdef: Dictionary = ItemDB.get_furniture(fid)
		var btn := Button.new()
		btn.text = "%s ×%d" % [str(fdef.get("name", fid)), cnt]
		if selected_furn_id == fid: btn.modulate = Color(1.25, 1.15, 0.85, 1.0)
		btn.pressed.connect(func():
			selected_furn_id = fid
			_refresh_build_toolbar())
		_build_btns_box.add_child(btn)

	if selected_furn_id == "" or int(GameState.furniture_bag.get(selected_furn_id, 0)) <= 0:
		selected_furn_id = first_avail

	for wp_pair in [["gothic_crimson", "墙:绯红"], ["spider_silk", "墙:蛛丝"], ["glow_alchemy", "墙:炼金"], ["lava_hearth", "墙:暖巢"], ["astral_mystic", "墙:星象"]]:
		var wk: String = wp_pair[0]
		var wbtn := Button.new()
		wbtn.text = wp_pair[1]
		wbtn.pressed.connect(func():
			var ptc: Vector2i = tile_world.world_to_tile(player.global_position + Vector2(0, -16))
			var r_idx: int = GameState.find_room_at_tile(ptc.x, ptc.y)
			if r_idx < 0: r_idx = 1
			GameState.set_room_wallpaper(r_idx, wk)
			AudioManager.play_sfx("sfx_step", -5.0, 0.1))
		_build_btns_box.add_child(wbtn)

	if first_avail == "":
		_build_info_lbl.text = "◆ 装修库存为空！可右键回收室内已有家具，或去左翼【哥特家具商行】采购（按B退出）"
	else:
		var fd: Dictionary = ItemDB.get_furniture(selected_furn_id)
		_build_info_lbl.text = "◆ 当前选中：【%s】(%d×%d格) | 左键摆入窝点 · 右键回收家具 · B退出" % [str(fd.get("name", "")), int(fd.get("tw", 1)), int(fd.get("th", 1))]


func _draw_build_overlay() -> void:
	if not build_mode: return
	for r in GameState.lair_rooms:
		if not bool(r.get("unlocked", false)): continue
		var rx: int = int(r["tx"]) + 1
		var ry: int = int(r["ty"]) + 1
		var rw: int = int(r["tw"]) - 2
		var rh: int = int(r["th"]) - 1
		for gx in range(rx, rx + rw + 1):
			_build_overlay.draw_line(Vector2(gx * 16, ry * 16), Vector2(gx * 16, (ry + rh) * 16), Color(0.85, 0.80, 0.95, 0.14), 1.0)
		for gy in range(ry, ry + rh + 1):
			_build_overlay.draw_line(Vector2(rx * 16, gy * 16), Vector2((rx + rw) * 16, gy * 16), Color(0.85, 0.80, 0.95, 0.14), 1.0)

	if selected_furn_id != "" and int(GameState.furniture_bag.get(selected_furn_id, 0)) > 0:
		var fdef: Dictionary = ItemDB.get_furniture(selected_furn_id)
		var tc: Vector2i = tile_world.world_to_tile(get_global_mouse_position())
		var fw: int = int(fdef.get("tw", 1))
		var fh: int = int(fdef.get("th", 1))
		var ok: bool = bool(GameState.can_place_furniture(selected_furn_id, tc.x, tc.y).get("ok", false))
		var box := Rect2(Vector2(tc.x * 16, tc.y * 16), Vector2(fw * 16, fh * 16))
		_build_overlay.draw_rect(box, Color(0.25, 0.88, 0.55, 0.35) if ok else Color(0.92, 0.25, 0.35, 0.35))
		_build_overlay.draw_rect(box, Color("#8ce6eb") if ok else Color("#e85d68"), false, 1.5)


func _check_show_raid_report() -> void:
	if GameState.last_raid_report.is_empty(): return
	var rep: Dictionary = GameState.last_raid_report.duplicate(true)
	GameState.last_raid_report.clear()
	var cl := CanvasLayer.new()
	cl.layer = 35
	add_child(cl)

	_report_panel = PanelContainer.new()
	_report_panel.position = Vector2(130, 68)
	_report_panel.size = Vector2(380, 210)
	cl.add_child(_report_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_report_panel.add_child(vb)

	var t := Label.new()
	t.text = "◆ " + str(rep.get("title", "深渊归来"))
	t.add_theme_color_override("font_color", Color("#8ce6eb") if bool(rep.get("extracted", false)) else Color("#e85d68"))
	vb.add_child(t)

	var s := Label.new()
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.text = "%s\n\n• 最深抵达：%d m\n• 挖掘岩层：%d 块   • 讨伐怪物：%d 只\n• 带回战利品总估值：%d G" % [
		str(rep.get("subtitle", "")), int(rep.get("max_depth_m", 0)),
		int(rep.get("blocks_mined", 0)), int(rep.get("kills", 0)), int(rep.get("loot_value", 0))
	]
	vb.add_child(s)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)

	var sell_b := Button.new()
	sell_b.text = "一键兑现矿石奇物"
	sell_b.pressed.connect(func():
		GameState.sell_all_backpack_loot("smith")
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		cl.queue_free()
		_report_panel = null)
	hb.add_child(sell_b)

	var ok_b := Button.new()
	ok_b.text = "保留原物关闭"
	ok_b.pressed.connect(func():
		cl.queue_free()
		_report_panel = null)
	hb.add_child(ok_b)


func _any_modal_open() -> bool:
	return (map_overlay != null and map_overlay.full_map_open) or inv_modal.visible or shop_modal.visible or romance_modal.visible or workbench_modal.visible or _report_panel != null


func _sync_player_lock() -> void:
	if player != null:
		player.controls_locked = _any_modal_open()


func _reveal_estate() -> void:
	var landmarks: Array = []
	for spot in _hotspots:
		if spot["kind"] in ["raid_elevator", "stash"]:
			landmarks.append(spot)
	map_overlay.reveal_around(tile_world.world_to_tile(player.global_position), landmarks, [], 18)


func _process(delta: float) -> void:
	_map_timer += delta
	if _map_timer >= 0.25:
		_map_timer = 0.0
		_reveal_estate()
	_npc_anim_t += delta * 2.4
	var f2: int = int(_npc_anim_t) % 2
	for n in get_tree().get_nodes_in_group("idle_2f_npc"):
		if n is Sprite2D: (n as Sprite2D).frame = f2

	# Update Monster-Girl Living AI inside Lairs / Carriage Station!
	for gid in _girl_ai.keys():
		var ai: Dictionary = _girl_ai[gid]
		var spr: Sprite2D = ai["spr"]
		var sign_l: Label = ai["sign"]
		if not is_instance_valid(spr): continue
		var pause_t: float = float(ai["pause_t"])
		if pause_t > 0.0:
			ai["pause_t"] = pause_t - delta
			spr.frame = (3 if f2 == 0 else 0) if bool(ai["settled"]) else f2
			if float(ai["pause_t"]) <= 0.0:
				ai["target_x"] = randf_range(float(ai["min_x"]), float(ai["max_x"]))
		else:
			var tx: float = float(ai["target_x"])
			var dx: float = tx - spr.position.x
			if absf(dx) < 3.0:
				ai["pause_t"] = randf_range(1.6, 3.8)
			else:
				var dir: float = signf(dx)
				spr.position.x += dir * 26.0 * delta
				spr.flip_h = (dir < 0.0)
				spr.frame = 2 if (int(_npc_anim_t * 2.0) % 2 == 0) else 1
				if is_instance_valid(sign_l):
					sign_l.position.x = spr.position.x - 90.0
				var hs_i: int = int(ai["hs_idx"])
				if hs_i >= 0 and hs_i < _hotspots.size():
					_hotspots[hs_i]["pos"].x = spr.position.x

	_sync_player_lock()
	if build_mode: _build_overlay.queue_redraw()

	_nearest_hotspot = {}
	if player != null and not _any_modal_open() and not build_mode:
		var pcenter: Vector2 = player.global_position + Vector2(0, -16)
		var best_d: float = 46.0
		for hs in _hotspots:
			var d: float = pcenter.distance_to(hs["pos"])
			if d < best_d:
				best_d = d
				_nearest_hotspot = hs
	if hud != null:
		hud.context_prompt = str(_nearest_hotspot.get("label", "")) if not _nearest_hotspot.is_empty() else ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (map_overlay.full_map_open and event.keycode in [KEY_M, KEY_ESCAPE]) or (event.keycode == KEY_M and not _any_modal_open()):
			map_overlay.toggle_full_map()
			_sync_player_lock()
			get_viewport().set_input_as_handled()
			return
	if _any_modal_open(): return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB, KEY_I]:
			if build_mode: toggle_build_mode()
			inv_modal.open_modal(true)
			_sync_player_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_B:
			toggle_build_mode()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E and not build_mode and not _nearest_hotspot.is_empty():
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
			_activate_hotspot(_nearest_hotspot)

	if build_mode and event is InputEventMouseButton and event.pressed:
		var mpos: Vector2 = get_global_mouse_position()
		var tc: Vector2i = tile_world.world_to_tile(mpos)
		if event.button_index == MOUSE_BUTTON_LEFT and selected_furn_id != "":
			var res: Dictionary = GameState.place_furniture_from_bag(selected_furn_id, tc.x, tc.y)
			if bool(res.get("ok", false)): AudioManager.play_sfx("sfx_step", -4.0, 0.12)
			else: Fx.float_text(self, mpos, str(res.get("msg", "无法摆放")), Color("#e85d68"))
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var pres: Dictionary = GameState.pickup_furniture_at(tc.x, tc.y)
			if bool(pres.get("ok", false)):
				AudioManager.play_sfx("sfx_rummage", -6.0, 0.12)
				Fx.float_text(self, mpos, "已收回家具", Color("#8ce6eb"))
			get_viewport().set_input_as_handled()


func _activate_hotspot(hs: Dictionary) -> void:
	var kind: String = str(hs.get("kind", ""))
	var param: String = str(hs.get("param", ""))
	if kind == "shop": shop_modal.open_shop(param)
	elif kind == "stash": inv_modal.open_modal(true)
	elif kind == "workbench": workbench_modal.open_tab(0)
	elif kind == "girl": romance_modal.open_for_girl(param)
	elif kind == "raid_elevator":
		launch_night_raid()
		return
	_sync_player_lock()


func launch_night_raid(custom_seed: int = -1) -> void:
	AudioManager.play_sfx("sfx_bell", -3.0, 0.05)
	GameState.prepare_night_raid(custom_seed)
	SaveSystem.save_game()
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.call_deferred("change_scene_to_file", "res://scenes/world/abyss_raid.tscn")
