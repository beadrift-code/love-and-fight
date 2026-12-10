class_name HomesteadScene
extends Node2D
## 白昼横版领地大地图 v2（4 间可扩展怪物窝点 + 5 主题墙纸切换 + 怪物娘自主散步生活 AI + 商人声望集市 + 深渊竖井）

const MAP_W: int = 190
const MAP_H: int = 44
const GROUND_Y: int = 33
const STREET := preload("res://scripts/world/estate_street.gd")
const ROOM_BANNERS := preload("res://assets/sprites/furniture/estate_livery.png")
const RESIDENT_BANNERS := ["player", "vivian", "arachne", "luna", "ignis", "celine"]
const ESTATE_ZOOM := Vector2.ONE
const CAMERA_RISE := 120.0


var tile_world: TileWorld = null
var player: PlayerSide = null
var cam: Camera2D = null
var hud: HudBar = null
var map_overlay: RaidMapOverlay
var _map_timer := 0.0
var inv_modal: InventoryModal = null
var shop_modal: ShopModal = null
var auction_modal: AuctionModal
var gatehouse_modal: AuctionModal
var romance_modal: RomanceModal = null
var departure_modal: DepartureModal
var _return_to_lift := false
var _departing := false
var workbench_modal: WorkbenchModal = null
var story_modal: StoryCutsceneModal = null
var prologue_cinematic: PrologueCinematic = null
var story_banner: StoryBanner = null
var pause_modal: PauseMenuModal = null
var atmosphere: AtmosphereEngine = null

var _furn_layer: Node2D = null
var _npc_layer: Node2D = null
var _build_overlay: Node2D = null
var _build_bar: PanelContainer = null
var _build_info_lbl: Label = null
var _build_btns_box: HBoxContainer = null
var report_modal: RaidReportModal

var build_mode: bool = false
var selected_furn_id: String = ""

var _hotspots: Array[Dictionary] = []
var _nearest_hotspot: Dictionary = {}
var _girl_ai: Dictionary = {}
var _npc_anim_t: float = 0.0
var _gift_time := 0.0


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
	_npc_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_npc_layer)

	_build_domain_terrain()
	var street := STREET.new()
	street.name = "EstateStreet"
	add_child(street)
	street.build(MAP_W, GROUND_Y)
	var below_estate := ColorRect.new()
	below_estate.color = Color("#322e3c")
	below_estate.position.y = MAP_H * TileWorld.TILE_SIZE
	below_estate.size = Vector2(MAP_W * TileWorld.TILE_SIZE, MAP_H * TileWorld.TILE_SIZE)
	below_estate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	below_estate.z_index = -6
	add_child(below_estate)
	_rebuild_placed_furniture_and_npcs()

	player = PlayerSide.new()
	player.carry_weapon_low = true
	player.tile_world = tile_world
	player.position = Vector2(89.0 * 16.0, float(GROUND_Y * 16))
	add_child(player)

	cam = Camera2D.new()
	cam.add_to_group("main_cam")
	cam.zoom = ESTATE_ZOOM
	cam.position.y = -CAMERA_RISE
	cam.limit_left = 0
	cam.limit_right = MAP_W * 16
	cam.limit_top = -10 * 16
	cam.limit_bottom = MAP_H * 16
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	player.add_child(cam)

	atmosphere = AtmosphereEngine.attach(self, "victorian_estate", tile_world, player, cam, float(GROUND_Y * 16))
	_refresh_victorian_lights()

	_build_overlay = Node2D.new()
	_build_overlay.z_index = 14
	_build_overlay.draw.connect(_draw_build_overlay)
	add_child(_build_overlay)

	hud = HudBar.new()
	add_child(hud)
	hud.bind_player(player, false)
	hud.menu_requested.connect(_on_hud_menu_requested)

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

	auction_modal = AuctionModal.new()
	auction_modal.closed.connect(_sync_player_lock)
	add_child(auction_modal)
	gatehouse_modal = AuctionModal.new()
	gatehouse_modal.gatehouse = true
	gatehouse_modal.closed.connect(_sync_player_lock)
	add_child(gatehouse_modal)

	romance_modal = RomanceModal.new()
	romance_modal.closed.connect(_end_conversation)
	romance_modal.conversation_opened.connect(_start_conversation)
	romance_modal.gift_presented.connect(_present_gift)
	add_child(romance_modal)

	workbench_modal = WorkbenchModal.new()
	workbench_modal.closed.connect(_close_workbench)
	inv_modal.loadout_requested.connect(func(): workbench_modal.open_tab(4); _sync_player_lock())
	inv_modal.restock_requested.connect(func(): workbench_modal.open_tab(3); _sync_player_lock())
	add_child(workbench_modal)
	departure_modal = DepartureModal.new()
	departure_modal.closed.connect(_sync_player_lock)
	departure_modal.loadout_requested.connect(func():
		_return_to_lift = true
		workbench_modal.open_tab(4)
		_sync_player_lock())
	departure_modal.chosen.connect(_depart_on_route)
	add_child(departure_modal)

	story_banner = StoryBanner.new()
	add_child(story_banner)

	story_modal = StoryCutsceneModal.new()
	story_modal.finished.connect(_sync_player_lock)
	add_child(story_modal)

	prologue_cinematic = PrologueCinematic.new()
	prologue_cinematic.finished.connect(_sync_player_lock)
	add_child(prologue_cinematic)

	pause_modal = PauseMenuModal.new()
	pause_modal.closed.connect(_sync_player_lock)
	add_child(pause_modal)

	report_modal = RaidReportModal.new()
	report_modal.closed.connect(_after_raid_report)
	add_child(report_modal)
	_create_build_mode_toolbar()
	if GameState.last_raid_report.is_empty():
		_check_story_cutscenes()
	else:
		report_modal.open_modal()
		_sync_player_lock()

	GameState.furniture_changed.connect(_on_furniture_or_room_updated)
	GameState.romance_changed.connect(_on_romance_changed)


func _exit_tree() -> void:
	if GameState.furniture_changed.is_connected(_on_furniture_or_room_updated):
		GameState.furniture_changed.disconnect(_on_furniture_or_room_updated)
	if GameState.romance_changed.is_connected(_on_romance_changed):
		GameState.romance_changed.disconnect(_on_romance_changed)


func _on_romance_changed(gid: String) -> void:
	var state: Dictionary = GameState.girls_state.get(gid, {})
	var status: String = state.get("status", "away")
	var visible_now := status in ["visiting", "settled"]
	var old: Dictionary = _girl_ai.get(gid, {})
	if visible_now != (not old.is_empty()) or (visible_now and old.get("settled") != (status == "settled")):
		_rebuild_placed_furniture_and_npcs()


func _frame_conversation(active: bool) -> void:
	var height := get_viewport().get_visible_rect().size.y
	cam.position.y = 0 if active else -CAMERA_RISE
	# At exploration zoom the estate's lower camera limit otherwise puts the ground behind the dialogue.
	cam.limit_bottom = MAP_H * TileWorld.TILE_SIZE + (ceili(height / cam.zoom.y) if active else 0)
	cam.reset_smoothing()
	cam.force_update_scroll()


func _start_conversation(gid: String) -> void:
	if _girl_ai.has(gid):
		player.rig.set_social_pose(true, _girl_ai[gid].spr.global_position)
	_frame_conversation(true)


func _end_conversation() -> void:
	_frame_conversation(false)
	player.rig.set_social_pose(false)
	_sync_player_lock()


func _present_gift(gid: String, item: String) -> void:
	if not _girl_ai.has(gid):
		return
	_gift_time = 0.9
	var recipient: Sprite2D = _girl_ai[gid].spr
	player.rig.set_social_pose(true, recipient.global_position, _gift_time)
	var present := Sprite2D.new()
	present.texture = load(ItemDB.get_item(item).icon) as Texture2D
	var size_px: Vector2 = present.texture.get_size()
	present.scale = Vector2.ONE * minf(1.0, 18.0 / maxf(size_px.x, size_px.y))
	present.z_index = 9
	var side := signf(recipient.global_position.x - player.global_position.x)
	present.position = player.position + Vector2(side * 12, -21)
	add_child(present)
	var to := recipient.position + Vector2(-side * 12, 0)
	var tween := create_tween()
	tween.tween_property(present, "position", present.position.lerp(to, 0.5) + Vector2(0,-5), 0.22)
	tween.tween_property(present, "position", to, 0.24)
	tween.tween_interval(0.28)
	tween.tween_property(present, "modulate:a", 0.0, 0.14)
	tween.tween_callback(present.queue_free)


func _setup_parallax() -> void:
	var sky := CanvasLayer.new()
	sky.layer = -50
	add_child(sky)
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://assets/sprites/backgrounds/manor_valley.png")
	backdrop.modulate = Color(0.84, 0.80, 0.91, 1.0)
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
		if x >= STREET.WEST_GATE_X - 4 and x <= 166:
			surface_tile = TileWorld.T_MOSS_COBBLE
		if x >= 153 and x <= 155:
			for sy in range(GROUND_Y, MAP_H):
				tile_world.set_bg(x, sy, TileWorld.BG_DUNGEON_WALL)
				if sy == GROUND_Y: tile_world.set_tile(x, sy, TileWorld.T_PLATFORM)
			continue
		tile_world.set_tile(x, GROUND_Y, surface_tile)
		var soil_depth := 3 + roundi(1.6 * sin(x * 0.12) + 0.8 * sin(x * 0.33))
		for y in range(GROUND_Y + 1, MAP_H):
			var material := TileWorld.T_DIRT if y <= GROUND_Y + soil_depth else TileWorld.T_STONE
			if y == GROUND_Y + 1 and surface_tile == TileWorld.T_MOSS_COBBLE:
				material = TileWorld.T_MANOR_BRICK
			tile_world.set_tile(x, y, material)

	var ridge := [21, 21, 20, 18, 16, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1]
	for step in ridge.size():
		for x: int in [step, MAP_W - 1 - step]:
			var top := GROUND_Y - int(ridge[step])
			for y in range(top, GROUND_Y):
				tile_world.set_tile(x, y, TileWorld.T_GRASS if y == top else TileWorld.T_STONE)

	for lx in [26, 42, 58, 74, 121, 145, 165]:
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
	_refresh_victorian_lights()


func _refresh_victorian_lights() -> void:
	if atmosphere == null:
		return
	var glows: Array[Dictionary] = []
	var fy: float = float(GROUND_Y * 16)
	# 1. 维多利亚煤气路灯暖琥珀光晕
	for lx in [26, 42, 58, 74, 121, 145, 165]:
		glows.append({
			"pos": Vector2(float(lx) * 16.0 + 8.0, float(GROUND_Y - 4) * 16.0 + 6.0),
			"col": Color(1.0, 0.72, 0.34, 0.34),
			"r": 64.0, "flicker": 0.08, "phase": float(lx) * 0.7,
		})
	# 2. 维多利亚商业街特色光源（铁匠炉火、木作行暖窗、炼金铺幽绿灯、矿井冷蓝井口）
	glows.append({"pos": Vector2(34.0 * 16.0 - 18.0, fy - 28.0), "col": Color(1.0, 0.44, 0.16, 0.36), "r": 76.0, "flicker": 0.14, "phase": 1.1})
	glows.append({"pos": Vector2(50.0 * 16.0, fy - 34.0), "col": Color(1.0, 0.78, 0.44, 0.24), "r": 62.0, "flicker": 0.05, "phase": 2.3})
	glows.append({"pos": Vector2(66.0 * 16.0, fy - 32.0), "col": Color(0.28, 0.90, 0.76, 0.28), "r": 68.0, "flicker": 0.10, "phase": 3.5})
	glows.append({"pos": Vector2(154.5 * 16.0, fy - 12.0), "col": Color(0.42, 0.68, 0.95, 0.24), "r": 74.0, "flicker": 0.06, "phase": 4.7})
	# 3. 哥特庄园主厅彩窗暖阳 + 已解锁房间暖色室内环境光 + 玩家摆放的烛台/吊灯/壁炉/炼金釜/魂火灯实时彩光
	glows.append({"pos": Vector2(89.5 * 16.0, fy - 42.0), "col": Color(1.0, 0.80, 0.44, 0.26), "r": 80.0, "energy": 0.56, "flicker": 0.03, "phase": 0.5})
	for room: Dictionary in GameState.lair_rooms:
		if not bool(room.get("unlocked", false)): continue
		var rx: float = (float(room.tx) + float(room.tw) * 0.5) * 16.0
		var ry: float = (float(room.ty) + float(room.th) * 0.55) * 16.0
		glows.append({"pos": Vector2(rx, ry), "col": Color(0.98, 0.76, 0.48, 0.16), "r": 105.0, "energy": 0.36, "flicker": 0.03, "phase": float(room.idx)})
	for pf in GameState.placed_furniture:
		var fid: String = str(pf.get("furn_id", ""))
		var fdef: Dictionary = ItemDB.get_furniture(fid)
		if fdef.is_empty(): continue
		var role: String = str(fdef.get("role", ""))
		if role != "light" and fid not in ["furn_fireplace", "furn_cauldron", "furn_obsidian_brazier", "furn_star_altar", "furn_slime_fountain"]:
			continue
		var fw: float = float(fdef.get("tw", 1))
		var fh: float = float(fdef.get("th", 1))
		var fpos := Vector2((float(pf["tx"]) + fw * 0.5) * 16.0, (float(pf["ty"]) + fh * 0.45) * 16.0)
		var lcol := Color(1.0, 0.74, 0.36, 0.34)
		var lrad := 62.0
		var lflk := 0.10
		if fid in ["furn_soul_lantern", "furn_moon_chandelier", "furn_star_altar"]:
			lcol = Color(0.46, 0.78, 1.0, 0.34); lrad = 68.0; lflk = 0.07
		elif fid in ["furn_cauldron", "furn_glow_lantern", "furn_slime_fountain"]:
			lcol = Color(0.32, 0.94, 0.76, 0.34); lrad = 66.0; lflk = 0.09
		elif fid in ["furn_fireplace", "furn_obsidian_brazier"]:
			lcol = Color(1.0, 0.48, 0.20, 0.42); lrad = 84.0; lflk = 0.15
		elif fid in ["furn_silk_chandelier"]:
			lcol = Color(0.84, 0.52, 1.0, 0.32); lrad = 66.0; lflk = 0.06
		glows.append({"pos": fpos, "col": lcol, "r": lrad, "flicker": lflk, "phase": float(pf.get("uid", 1)) * 1.1})
	atmosphere.set_static_glows(glows)


func _rebuild_placed_furniture_and_npcs() -> void:
	for layer: Node2D in [_furn_layer, _npc_layer]:
		for child in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	_hotspots.clear()
	_girl_ai.clear()

	var rooflines: Dictionary = {}
	for room: Dictionary in GameState.lair_rooms:
		if room.get("unlocked", false):
			var column := int(room.tx)
			rooflines[column] = mini(int(room.ty), int(rooflines.get(column, room.ty)))
	for x: int in rooflines:
		var roof := Sprite2D.new()
		roof.texture = preload("res://assets/sprites/furniture/estate_roofs.png")
		roof.hframes = 2
		roof.frame = 0 if x == int(GameState.lair_rooms[0].tx) else 1
		roof.centered = false
		roof.position = Vector2(x * 16 - 6, int(rooflines[x]) * 16 + 4 - roof.texture.get_height())
		roof.z_index = -3
		_furn_layer.add_child(roof)
	for x: int in [16, 25, 74, 80, 121, 143, 167, 170]:
		var tree := Sprite2D.new()
		tree.texture = preload("res://assets/sprites/furniture/estate_trees.png")
		tree.hframes = 2
		tree.frame = x % 2
		tree.flip_h = x % 3 == 0
		tree.position = Vector2(x * 16, GROUND_Y * 16 - 48)
		tree.z_index = -4
		_furn_layer.add_child(tree)

	for room: Dictionary in GameState.lair_rooms:
		if not room.get("unlocked", false):
			continue
		var window_path := "res://assets/sprites/furniture/room_%s.png" % room.get("wallpaper", "manor_stone")
		var wall := Sprite2D.new()
		wall.texture = load(window_path) if ResourceLoader.exists(window_path) else preload("res://assets/sprites/furniture/room_manor_stone.png")
		wall.centered = false
		wall.z_index = -3
		wall.position = Vector2(int(room.tx) + 1, int(room.ty) + 1) * TileWorld.TILE_SIZE
		_furn_layer.add_child(wall)
		var resident := RESIDENT_BANNERS.find(str(room.get("resident_id", "")))
		if resident >= 0:
			var banner := Sprite2D.new()
			banner.name = "ResidentBanner%d" % int(room.idx)
			banner.texture = ROOM_BANNERS
			banner.hframes = RESIDENT_BANNERS.size()
			banner.frame = resident
			banner.position = Vector2(int(room.tx) + 3.5, int(room.ty) + 2.5) * TileWorld.TILE_SIZE
			banner.z_index = -2
			_furn_layer.add_child(banner)

	_add_auction_flag()
	_add_facilities()

	# Merchants stand in front of their corresponding street facades.
	for sh: Dictionary in STREET.SHOPS:
		var wx: float = float(int(sh.x) * TileWorld.TILE_SIZE)
		var wy: float = float(GROUND_Y * 16)

		var nspr := Sprite2D.new()
		nspr.texture = load("res://assets/sprites/characters/%s.png" % str(sh["npc"])) as Texture2D
		nspr.hframes = 4
		nspr.position = Vector2(wx + 12.0, wy - 24.0)
		nspr.add_to_group("market_vendor")
		_npc_layer.add_child(nspr)

		_hotspots.append({"pos": Vector2(wx, wy - 16.0), "kind": "shop", "param": sh.id, "name": sh.map_name, "label": "E  交易 · %s" % sh.map_name})

	# 2. Manor Stash Chest + Interactive Forge Workbench & T6 Trophy Pedestal!
	var stash_pos := Vector2(96.0 * 16.0, float(GROUND_Y * 16) - 16.0)
	var st_spr := Sprite2D.new()
	st_spr.texture = load("res://assets/sprites/furniture/furn_stash_chest.png") as Texture2D
	st_spr.position = stash_pos
	_furn_layer.add_child(st_spr)
	_hotspots.append({"pos": stash_pos, "kind": "stash", "param": "", "name": "主宅仓库", "label": "E  查看主宅仓库"})

	var wb_pos := Vector2(92.5 * 16.0, float(GROUND_Y * 16) - 16.0)
	var wb_spr := Sprite2D.new()
	wb_spr.texture = load("res://assets/sprites/furniture/prop_workbench.png") as Texture2D
	wb_spr.position = wb_pos
	_furn_layer.add_child(wb_spr)
	_hotspots.append({"pos": wb_pos, "kind": "workbench", "param": "", "name": "主宅工坊", "label": "E  打开主宅工坊"})

	_build_trophy_gallery()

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
		if str(pf.furn_id) in ["furn_candelabra", "furn_amber_lamp", "furn_glow_lantern", "furn_obsidian_brazier", "furn_moon_chandelier", "furn_silk_chandelier"]:
			var glow := Sprite2D.new()
			glow.texture = preload("res://assets/sprites/furniture/candle_glow.png")
			glow.position = Vector2(fspr.texture.get_width() / 2.0, fspr.texture.get_height() / 3.0)
			glow.z_index = -1
			var blend := CanvasItemMaterial.new()
			blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			glow.material = blend
			fspr.add_child(glow)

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
	var car_pos := Vector2(STREET.COACH_X * 16.0, float(GROUND_Y * 16) - 32.0)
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
		gspr.hframes = 5
		gspr.position = gpos + Vector2(0, -24.0)
		_npc_layer.add_child(gspr)

		var hs_idx: int = _hotspots.size()
		_hotspots.append({"pos": gpos + Vector2(0, -16.0), "kind": "girl", "param": gid, "label": "E  与%s交谈" % str(gdef.get("name", ""))})
		_girl_ai[gid] = {
			"spr": gspr, "min_x": min_x, "max_x": max_x,
			"target_x": gpos.x, "pause_t": 1.8, "hs_idx": hs_idx, "settled": (st == "settled")
		}

	# 5. Abyss Elevator
	var elev_pos := Vector2(STREET.SHAFT_X * 16.0, float(GROUND_Y * 16) - 16.0)
	_hotspots.append({"pos": elev_pos, "kind": "raid_elevator", "param": "", "name": "深渊升降井", "label": "E  乘升降笼入夜"})


func _add_auction_flag() -> void:
	var foot := Vector2((STREET.WEST_GATE_X + 3) * TileWorld.TILE_SIZE, GROUND_Y * TileWorld.TILE_SIZE)
	var flag := Node2D.new()
	flag.position = foot
	_furn_layer.add_child(flag)
	flag.draw.connect(func():
		flag.draw_rect(Rect2(-13, -59, 3, 59), Color("#6a4b3c"))
		flag.draw_rect(Rect2(-15, -60, 28, 3), InventorySkin.GOLD)
		flag.draw_colored_polygon(PackedVector2Array([Vector2(-9,-57), Vector2(10,-57), Vector2(10,-33), Vector2(0,-38), Vector2(-9,-33)]), Color("#692d44"))
		if GameState.day%3!=0: return
		flag.draw_texture_rect(preload("res://assets/sprites/items/find_auction_gavel.png"), Rect2(-8,-56,17,17), false))
	_hotspots.append({"pos":foot - Vector2(0,16), "kind":"auction", "name":"灰鸦拍卖行", "label":"E  灰鸦拍卖行 · 今日开拍" if GameState.day%3==0 else "E  拍卖预告 · 第 %d 天" % (GameState.day+3-GameState.day%3)})
	var hatch := Node2D.new()
	hatch.position = foot - Vector2(6 * TileWorld.TILE_SIZE, 0)
	_furn_layer.add_child(hatch)
	hatch.draw.connect(func():
		hatch.draw_rect(Rect2(-23,-47,46,47), Color("#34332f"))
		hatch.draw_rect(Rect2(-18,-38,36,22), Color("#1c2025"))
		hatch.draw_rect(Rect2(-19,-15,38,4), Color("#926644"))
		hatch.draw_colored_polygon(PackedVector2Array([Vector2(-26,-44), Vector2(-19,-53), Vector2(18,-53), Vector2(25,-44)]), Color("#566354"))
		hatch.draw_texture_rect(preload("res://assets/sprites/furniture/furn_glow_lantern.png"), Rect2(9,-43,13,16), false))
	_hotspots.append({"pos":hatch.position - Vector2(0,16), "kind":"gatehouse", "name":"门房收货台", "label":"E  开窗接客" if GameState.day>=2 else "E  门房 · 明日接客"})


func _add_world_sign(pos: Vector2, txt: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.visible = build_mode
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_to_group("estate_signs")
	lbl.position = pos - Vector2(90, 0)
	lbl.custom_minimum_size = Vector2(180, 16)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_color_override("font_outline_color", Color("#292330"))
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
	_build_info_lbl.text = "装修    左键摆放    右键收回    B 完成"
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
		btn.text = "×%d" % cnt
		btn.tooltip_text = "%s　%d×%d" % [fdef.name, fdef.tw, fdef.th]
		btn.accessibility_name = str(fdef.name)
		btn.icon = InventorySkin.furniture_preview(fid)
		btn.add_theme_constant_override("icon_max_width", 20)
		btn.toggle_mode = true
		btn.set_pressed_no_signal(selected_furn_id == fid or (selected_furn_id == "" and first_avail == fid))
		btn.pressed.connect(func():
			selected_furn_id = fid
			_refresh_build_toolbar())
		_build_btns_box.add_child(btn)

	if selected_furn_id == "" or int(GameState.furniture_bag.get(selected_furn_id, 0)) <= 0:
		selected_furn_id = first_avail

	for wp_pair in [["gothic_crimson", "墙:绯红"], ["spider_silk", "墙:蛛丝"], ["glow_alchemy", "墙:炼金"], ["lava_hearth", "墙:暖巢"], ["astral_mystic", "墙:星象"]]:
		var wk: String = wp_pair[0]
		var wbtn := Button.new()
		wbtn.text = str(wp_pair[1]).get_slice(":", 1)
		wbtn.icon = load("res://assets/sprites/furniture/room_%s.png" % wk)
		wbtn.add_theme_constant_override("icon_max_width", 22)
		wbtn.tooltip_text = "更换墙纸 · " + wbtn.text
		wbtn.pressed.connect(func():
			var ptc: Vector2i = tile_world.world_to_tile(player.global_position + Vector2(0, -16))
			var r_idx: int = GameState.find_room_at_tile(ptc.x, ptc.y)
			if r_idx < 0: r_idx = 1
			GameState.set_room_wallpaper(r_idx, wk)
			AudioManager.play_sfx("sfx_step", -5.0, 0.1))
		_build_btns_box.add_child(wbtn)

	if first_avail == "":
		_build_info_lbl.text = "暂无家具　 木作行采购　 右键回收　 B 完成"
	else:
		var fd: Dictionary = ItemDB.get_furniture(selected_furn_id)
		_build_info_lbl.text = "%s　%d×%d　 左键摆放　 右键回收　 B 完成" % [str(fd.get("name", "")), int(fd.get("tw", 1)), int(fd.get("th", 1))]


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


func _after_raid_report() -> void:
	_sync_player_lock()
	_check_story_cutscenes()


func _on_hud_menu_requested() -> void:
	if _any_modal_open():
		return
	if build_mode:
		toggle_build_mode()
	pause_modal.open_modal(false)
	_sync_player_lock()


func _any_modal_open() -> bool:
	return _departing or (departure_modal != null and departure_modal.visible) or (map_overlay != null and map_overlay.full_map_open) or inv_modal.visible or shop_modal.visible or auction_modal.visible or gatehouse_modal.visible or romance_modal.visible or workbench_modal.visible or (report_modal != null and report_modal.visible) or (story_modal != null and story_modal.visible) or (prologue_cinematic != null and prologue_cinematic.visible) or (pause_modal != null and pause_modal.visible)


func _sync_player_lock() -> void:
	if player != null:
		player.controls_locked = _any_modal_open()
	if story_banner != null:
		story_banner.visible = not inv_modal.visible


func _reveal_estate() -> void:
	var landmarks: Array = [{"pos": Vector2(STREET.WEST_GATE_X, GROUND_Y - 1) * TileWorld.TILE_SIZE, "kind": "gate", "name": "暗月庄园西门"}]
	for spot in _hotspots:
		if spot["kind"] in ["raid_elevator", "stash", "workbench", "shop", "auction", "gatehouse"]:
			landmarks.append(spot)
	landmarks.append({"pos": Vector2(STREET.COACH_X, GROUND_Y - 1) * TileWorld.TILE_SIZE, "kind": "coach", "name": "访客驿站"})
	map_overlay.reveal_around(tile_world.world_to_tile(player.global_position), landmarks, [], 18)


func _process(delta: float) -> void:
	_map_timer += delta
	if _map_timer >= 0.25:
		_map_timer = 0.0
		_reveal_estate()
	_gift_time = maxf(0.0, _gift_time - delta)
	_npc_anim_t += delta * 2.4
	var market_frame := int(_npc_anim_t) % 4
	var idle_frame := market_frame % 2
	for n in get_tree().get_nodes_in_group("market_vendor"):
		if n is Sprite2D: (n as Sprite2D).frame = market_frame

	# Update Monster-Girl Living AI inside Lairs / Carriage Station!
	for gid in _girl_ai.keys():
		var ai: Dictionary = _girl_ai[gid]
		var spr: Sprite2D = ai["spr"]
		if not is_instance_valid(spr): continue
		if romance_modal.visible and romance_modal.girl_id == gid:
			spr.flip_h = player.position.x < spr.position.x
			spr.frame = 4 if _gift_time > 0.0 else idle_frame
			continue
		var pause_t: float = float(ai["pause_t"])
		if pause_t > 0.0:
			ai["pause_t"] = pause_t - delta
			spr.frame = (3 if idle_frame == 0 else 0) if bool(ai["settled"]) else idle_frame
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
				var hs_i: int = int(ai["hs_idx"])
				if hs_i >= 0 and hs_i < _hotspots.size():
					_hotspots[hs_i]["pos"].x = spr.position.x

	_sync_player_lock()
	hud.visible = not _any_modal_open() and not build_mode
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
	for sign_node in get_tree().get_nodes_in_group("estate_signs"):
		var sign_label := sign_node as Label
		sign_label.visible = build_mode and not _any_modal_open()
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
		if event.keycode == KEY_Z:
			Fx.finish_camera_punch(cam)
			cam.zoom = TileWorld.WORLD_ZOOM if cam.zoom == ESTATE_ZOOM else ESTATE_ZOOM
			_frame_conversation(false)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_TAB, KEY_I]:
			if build_mode: toggle_build_mode()
			inv_modal.open_modal(true)
			_sync_player_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_B:
			toggle_build_mode()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if build_mode:
				toggle_build_mode()
			else:
				pause_modal.open_modal(false)
				_sync_player_lock()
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


func _build_trophy_gallery() -> void:
	var gallery := Node2D.new()
	gallery.name = "TrophyGallery"
	gallery.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_furn_layer.add_child(gallery)
	var exhibits := EstateCollection.exhibit_ids()
	for i in exhibits.size():
		var id: String = exhibits[i]
		var mounted := GameState.displayed_trophies.has(id)
		if not mounted and not EstateCollection.AURAS.has(id): continue
		var rail := Sprite2D.new()
		rail.texture = preload("res://assets/sprites/furniture/gallery_rail.png")
		rail.centered = false
		rail.position = Vector2(84 * 16 - 12 + (i % 6) * 41, (GROUND_Y - 4) * 16 + floori(i / 6.0) * 37)
		rail.self_modulate = Color.WHITE if mounted else Color("#93858c")
		gallery.add_child(rail)
		if not mounted: continue
		var furnishing := ItemDB.get_furniture(ItemDB.furnishing_for_relic(id))
		var art: Texture2D = load(furnishing.sprite) if not furnishing.is_empty() else InventorySkin.item_icon(id)
		var specimen := Sprite2D.new()
		specimen.name = id
		specimen.texture = art
		specimen.centered = false
		specimen.position = Vector2(rail.position.x + floorf((39 - art.get_width()) / 2.0), rail.position.y - art.get_height())
		gallery.add_child(specimen)
	_hotspots.append({"pos":Vector2(87 * 16, GROUND_Y * 16 - 16), "kind":"gallery", "param":"",
		"name":"主宅陈列架", "label":"E  查看陈列架"})


func _activate_hotspot(hs: Dictionary) -> void:
	var kind: String = str(hs.get("kind", ""))
	var param: String = str(hs.get("param", ""))
	if kind == "shop": shop_modal.open_shop(param)
	elif kind == "auction": auction_modal.open_modal()
	elif kind == "gatehouse": gatehouse_modal.open_modal()
	elif kind == "stash": inv_modal.open_modal(true)
	elif kind == "workbench": workbench_modal.open_tab(0)
	elif kind == "facility": workbench_modal.open_facility(param)
	elif kind == "gallery": workbench_modal.open_gallery()
	elif kind == "girl": romance_modal.open_for_girl(param)
	elif kind == "raid_elevator":
		_confirm_and_launch_raid()
		return
	_sync_player_lock()


func _check_story_cutscenes() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not GameState.prologue_seen and GameState.day == 1:
		GameState.prologue_seen = true
		prologue_cinematic.play_prologue()
		_sync_player_lock()
		return
	if GameState.discovered_mobs.has("boss_warden") and not GameState.seen_ending:
		GameState.seen_ending = true
		GameState.business.erase("sealed")
		GameState.business.erase("arrears")
		GameState.business.erase("deadline")
		GameState.business.erase("penalty_total")
		GameState.business.erase("penalty_day")
		EstateBusiness.refresh_seal()
		var settled_5: int = 0
		var has_vow: bool = false
		for gid in GameState.girls_state.keys():
			var gs: Dictionary = GameState.girls_state[gid]
			if GameState.get_affection_tier(gid) >= 4:
				has_vow = true
			if str(gs.get("status", "")) == "settled":
				var r_idx: int = int(gs.get("lair_idx", -1))
				if r_idx >= 0 and int(GameState.evaluate_room(r_idx).get("stars", 0)) >= 5:
					settled_5 += 1
		var end_key: String = "true" if settled_5 >= 5 else ("vow" if has_vow else "normal")
		var edata: Dictionary = NarrativeDB.ENDINGS[end_key]
		story_modal.play_sequence(str(edata["title"]), edata["steps"])
		_sync_player_lock()


func _close_workbench() -> void:
	if _return_to_lift:
		_return_to_lift = false
		departure_modal.open_modal()
	_sync_player_lock()


func _confirm_and_launch_raid() -> void:
	departure_modal.open_modal()
	_sync_player_lock()


func _depart_on_route(route: String, custom_seed := -1) -> void:
	if _departing: return
	_departing = true
	if DisplayServer.get_name() == "headless" or story_modal == null:
		launch_night_raid(custom_seed,route)
		return
	var pid: String = GameState.active_partner_id
	var gdef: Dictionary = ItemDB.get_girl(pid)
	var deploy_steps: Array[Dictionary] = [
		{
			"speaker": "%s · 助战契约" % str(gdef.get("name", "同伴")),
			"color": NarrativeDB.get_girl_color(pid),
			"portrait": str(gdef.get("portrait", "")),
			"text": "「%s」\n\n（灰鸦领主检查了一遍火把与弹匣，拉下通往永夜矿渊的竖井闸门。）" % NarrativeDB.get_girl_line(pid, "raid_deploy"),
		}
	]
	story_modal.play_sequence("第 %d 夜 · 深入永夜矿渊" % GameState.day, deploy_steps, func(): launch_night_raid(custom_seed,route))
	_sync_player_lock()


func launch_night_raid(custom_seed: int = -1, route := "shallow") -> void:
	var fare := GameState.begin_deployment(route,custom_seed,departure_modal.tax_confirmed,departure_modal.pledges)
	if not fare.ok:
		_departing = false
		_confirm_and_launch_raid()
		return
	AudioManager.play_sfx("sfx_bell", -3.0, 0.05)
	SaveSystem.save_game()
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.call_deferred("change_scene_to_file", "res://scenes/world/abyss_raid.tscn")


func _add_facilities() -> void:
	var sites := {"workshop":[38,"prop_workbench","furn_bookshelf"],"winch":[149,"prop_barrel","mechanism_barrel"],
		"clock":[116,"furn_astral_orrery","furn_candelabra"],"cellar":[72,"prop_barrel","furn_alchemy_shelf"],
		"gate":[28,"prop_barrel","furn_glow_lantern"]}
	for key: String in sites:
		var site: Array = sites[key]
		var feet := Vector2(int(site[0])*16,GROUND_Y*16)
		var rank := EstateBusiness.level(key)
		var fixture := Node2D.new()
		fixture.position = feet
		_furn_layer.add_child(fixture)
		var art := load("res://assets/sprites/furniture/%s.png" % site[1]) as Texture2D
		fixture.draw.connect(func():
			if rank>0 and key=="workshop":
				fixture.draw_rect(Rect2(-22,-52,3,52),Color("#775546"))
				fixture.draw_rect(Rect2(19,-52,3,52),Color("#775546"))
				fixture.draw_colored_polygon(PackedVector2Array([Vector2(-27,-48),Vector2(-18,-59),Vector2(18,-59),Vector2(27,-48)]),Color("#5d6773"))
			fixture.draw_texture_rect(art,Rect2(-16,-27,32,27),false,Color.WHITE if rank>0 else Color("#8c7770")))
		if rank==2:
			var addition := Sprite2D.new()
			addition.texture = load("res://assets/sprites/furniture/%s.png" % site[2])
			addition.scale = Vector2(28,32)/addition.texture.get_size()
			addition.position = Vector2(24,-16)
			fixture.add_child(addition)
		_hotspots.append({"pos":feet-Vector2(0,16),"kind":"facility","param":key,"name":EstateBusiness.FACILITIES[key][0],"label":"E  领地修缮 · "+str(EstateBusiness.FACILITIES[key][0])})
