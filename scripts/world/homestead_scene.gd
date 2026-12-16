class_name HomesteadScene
extends Node2D
## 白昼横版领地大地图 v2（4 间可扩展怪物窝点 + 5 主题墙纸切换 + 怪物娘自主散步生活 AI + 商人声望集市 + 深渊竖井）

const Sign := preload("res://scripts/world/journal_sign.gd")
const Reaction := preload("res://scripts/world/resident_reaction.gd")
const MAP_W: int = 190
const MAP_H: int = 44
const GROUND_Y: int = 33
const STREET := preload("res://scripts/world/estate_street.gd")
const CAMERA_RISE := 156.0


var tile_world: TileWorld = null
var player: PlayerSide = null
var cam: Camera2D = null
var hud: HudBar = null
var map_overlay: RaidMapOverlay
const ManorInterior := preload("res://scripts/world/manor_interior.gd")
var manor: ManorInterior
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
var guide_tracker: GuideTracker = null
var pause_modal: PauseMenuModal = null
var atmosphere: AtmosphereEngine = null

var _furn_layer: Node2D = null
var _street_facility_levels := {}
var _npc_layer: Node2D = null
var report_modal: RaidReportModal
var lord_book := preload("res://scripts/ui/lord_journal_modal.gd").new()
var _book_button: Button
var _book_target := ""
var _book_glyph := ""
var _book_refresh := 0.0
var tax_foreclosure: TaxForeclosureModal

var _hotspots: Array[Dictionary] = []
var _nearest_hotspot: Dictionary = {}
var _girl_ai: Dictionary = {}
var _npc_anim_t: float = 0.0
var _pennant: Sprite2D
const WORK_CYCLES := {
	"smith": [0,1,1,2,3,3,0,0,0,0],
	"alchemy": [0,0,1,2,2,3,3,2,1,0,0,0],
	"furniture": [0,1,2,3,3,3,2,1,0,0,0,0,0]
}
var _steward: EstateSteward
var _street: STREET
var _porch_scene := false
var _gift_time := 0.0


func _ready() -> void:
	AudioManager.set_space_preset("estate")
	AudioManager.set_low_hp_tension(false)
	AudioManager.set_menu_muffle(false)
	# Let the title music tail off under the matching view of the estate.
	var opening := FirstDay.stage() == "briefing" and GameState.day == 1 and not GameState.prologue_seen and GameState.last_raid_report.is_empty()
	if not opening:
		AudioManager.play_ambience("amb_estate", -15.5)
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
	_street = STREET.new()
	_street.name = "EstateStreet"
	add_child(_street)
	_street.build(MAP_W, GROUND_Y)
	var below_estate := ColorRect.new()
	below_estate.color = Color("#322e3c")
	below_estate.position.y = MAP_H * TileWorld.TILE_SIZE
	below_estate.size = Vector2(MAP_W * TileWorld.TILE_SIZE, MAP_H * TileWorld.TILE_SIZE)
	below_estate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	below_estate.z_index = -6
	add_child(below_estate)

	player = PlayerSide.new()
	player.carry_weapon_low = true
	_street.walker = player
	player.tile_world = tile_world
	var spawn_x := 94.75 if FirstDay.stage() in ["reunion","tax"] else 89.0
	player.position = Vector2(spawn_x * 16.0, float(GROUND_Y * 16))
	add_child(player)
	_rebuild_placed_furniture_and_npcs()

	cam = Camera2D.new()
	cam.add_to_group("main_cam")
	cam.zoom = TileWorld.WORLD_ZOOM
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

	hud = HudBar.new()
	add_child(hud)
	hud.bind_player(player, false)
	add_child(lord_book)
	lord_book.closed.connect(_sync_player_lock)
	lord_book.accounts_requested.connect(func():
		workbench_modal.open_facility("")
		_sync_player_lock())
	_book_button=Button.new()
	_book_button.name="JournalKey"
	_book_button.visible=false
	_book_button.pressed.connect(func(): _open_journal(_book_target))
	_book_button.text="     J"
	_book_button.tooltip_text="领主手记"
	_book_button.accessibility_name=_book_button.tooltip_text
	preload("res://scripts/ui/gear_ui.gd").style_key(_book_button)
	hud.add_child(_book_button)
	_book_button.position=Vector2(8,306)
	_book_button.size=Vector2(42,22)
	_book_button.draw.connect(func():
		var ink := preload("res://scripts/ui/journal_ink.gd")
		if _book_glyph!="": ink.glyph(_book_button,Vector2(11,10),_book_glyph,ink.tone(_book_glyph)))

	map_overlay = RaidMapOverlay.new()
	map_overlay.full_map_changed.connect(func():
		map_overlay.layer = 31 if map_overlay.full_map_open else 22
		_sync_player_lock())
	add_child(map_overlay)
	map_overlay.setup(tile_world, false)
	_reveal_estate()

	inv_modal = InventoryModal.new()
	inv_modal.closed.connect(_sync_player_lock)
	add_child(inv_modal)

	shop_modal = ShopModal.new()
	shop_modal.stories_requested.connect(_open_journal)
	shop_modal.closed.connect(_sync_player_lock)
	add_child(shop_modal)

	auction_modal = AuctionModal.new()
	auction_modal.closed.connect(func():
		_sync_player_lock()
		if FirstDay.stage() == "visitor" and not GameState.has_guide_hint("first_sale"):
			GameState.mark_guide_hint("first_sale")
			_rebuild_placed_furniture_and_npcs()
			story_banner.show_line("庄园管家","楼下已经有几位客人了。去见驻店鉴定师，他会教您收货。","#edc586",5.0))
	add_child(auction_modal)
	gatehouse_modal = AuctionModal.new()
	gatehouse_modal.gatehouse = true
	gatehouse_modal.closed.connect(_sync_player_lock)
	add_child(gatehouse_modal)

	romance_modal = RomanceModal.new()
	romance_modal.stories_requested.connect(_open_journal)
	romance_modal.closed.connect(_end_conversation)
	romance_modal.conversation_opened.connect(_start_conversation)
	romance_modal.gift_presented.connect(_present_gift)
	add_child(romance_modal)

	manor = ManorInterior.new()
	add_child(manor)
	manor.suspended = func():
		return lord_book.visible or (map_overlay!=null and map_overlay.full_map_open) or romance_modal.visible or inv_modal.visible or workbench_modal.visible \
			or (story_modal != null and story_modal.visible) or (pause_modal != null and pause_modal.visible) \
			or (tax_foreclosure != null and tax_foreclosure.visible)
	manor.station_requested.connect(func(kind: String): _activate_hotspot({"kind":kind}))
	manor.talk_requested.connect(romance_modal.open_for_girl)
	manor.closed.connect(_sync_player_lock)
	manor.furniture_placed.connect(func():
		if FirstDay.stage() == "done": guide_tracker.trigger_hint("build"))

	workbench_modal = WorkbenchModal.new()
	workbench_modal.closed.connect(_close_workbench)
	workbench_modal.stories_requested.connect(_open_journal)
	workbench_modal.ending_requested.connect(_start_ending)
	inv_modal.loadout_requested.connect(func(): workbench_modal.open_tab(4); _sync_player_lock())
	inv_modal.restock_requested.connect(func(): workbench_modal.open_tab(3); _sync_player_lock())
	add_child(workbench_modal)
	workbench_modal.consign_requested.connect(func(uid: int):
		if _any_modal_open() or EstateBusiness.is_foreclosed(): return
		auction_modal.open_modal([uid])
		_sync_player_lock())
	auction_modal.museum_requested.connect(func(id: String,uid: int):
		workbench_modal.open_terrace(false,true)
		workbench_modal.terrace.hall.wing.enter(id,uid)
		_sync_player_lock())
	gatehouse_modal.restoration_requested.connect(func():
		workbench_modal.open_facility("clock")
		var action := workbench_modal.find_child("RestoreCurio",true,false) as Button
		if action and not action.disabled: action.grab_focus()
		_sync_player_lock())
	departure_modal = DepartureModal.new()
	departure_modal.select_partner = romance_modal.choose_at_lift
	departure_modal.closed.connect(_sync_player_lock)
	departure_modal.loadout_requested.connect(func():
		_return_to_lift = true
		workbench_modal.open_tab(4)
		_sync_player_lock())
	departure_modal.chosen.connect(_depart_on_route)
	add_child(departure_modal)

	story_banner = StoryBanner.new()
	story_banner.compact=true
	story_banner.street=true
	add_child(story_banner)
	hud.narration = story_banner

	guide_tracker = GuideTracker.new()
	add_child(guide_tracker)
	guide_tracker.bind(cam, story_banner)

	story_modal = StoryCutsceneModal.new()
	story_modal.finished.connect(_sync_player_lock)
	story_modal.finished.connect(_show_day_pacing_banner,CONNECT_DEFERRED)
	add_child(story_modal)

	prologue_cinematic = PrologueCinematic.new()
	prologue_cinematic.finished.connect(func():
		if opening:
			AudioManager.play_ambience("amb_estate", -15.5)
			AudioManager.play_bgm("bgm_hub", -9.0)
		if FirstDay.stage() == "briefing": _play_first_day()
		_sync_player_lock()
		_show_day_pacing_banner())
	add_child(prologue_cinematic)

	pause_modal = PauseMenuModal.new()
	pause_modal.closed.connect(_sync_player_lock)
	add_child(pause_modal)

	tax_foreclosure = TaxForeclosureModal.new()
	add_child(tax_foreclosure)

	report_modal = RaidReportModal.new()
	report_modal.stories_requested.connect(func(id: String):
		if not _any_modal_open(): _open_journal(id))
	report_modal.closed.connect(_after_raid_report)
	report_modal.go_auction_requested.connect(func(item_uids: Array[int]):
		if EstateBusiness.is_foreclosed() or _any_modal_open(): return
		_sync_player_lock()
		auction_modal.open_modal(item_uids)
		_sync_player_lock())
	report_modal.journal_requested.connect(func():
		if _any_modal_open(): return
		workbench_modal.open_journal()
		_sync_player_lock())
	report_modal.redeploy_requested.connect(func():
		if _any_modal_open(): return
		_sync_player_lock()
		_confirm_and_launch_raid())
	add_child(report_modal)
	if GameState.last_raid_report.is_empty():
		_check_story_cutscenes()
		_show_day_pacing_banner()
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
	var visible_now := status == "visiting"
	if visible_now != _girl_ai.has(gid):
		_rebuild_placed_furniture_and_npcs()


func _frame_conversation(active: bool) -> void:
	var height := get_viewport().get_visible_rect().size.y
	# Keep feet above the portrait panel even when its status row grows.
	var shift := maxf(0.0,RomanceModal.PANEL_HEIGHT + 32.0 - height * 0.5)
	cam.position.y = shift / cam.zoom.y if active else -CAMERA_RISE
	# At exploration zoom the estate's lower camera limit otherwise puts the ground behind the dialogue.
	cam.limit_bottom = MAP_H * TileWorld.TILE_SIZE + (ceili(height / cam.zoom.y) if active else 0)
	cam.reset_smoothing()
	cam.force_update_scroll()


func _start_conversation(gid: String) -> void:
	if _girl_ai.has(gid):
		player.rig.set_social_pose(true, _girl_ai[gid].spr.global_position)
	if guide_tracker != null and gid == "vivian":
		guide_tracker.complete_step("talk_vivian")
	_frame_conversation(true)


func _end_conversation() -> void:
	_frame_conversation(false)
	player.rig.set_social_pose(false)
	_sync_player_lock()


func _present_gift(gid: String, item: String) -> void:
	if guide_tracker != null:
		if FirstDay.stage() == "done": guide_tracker.trigger_hint("gift")
		guide_tracker.complete_step("home_bond")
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
	var reaction := recipient.get_node("Reaction") as Reaction
	var favorite := str(ItemDB.get_item(item).get("fav_girl","")) == gid
	tween.tween_callback(reaction.respond.bind(Reaction.Mood.DELIGHT if favorite else Reaction.Mood.THANKS))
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

	var ridge := STREET.RIDGE
	for step in ridge.size():
		for x: int in [step, MAP_W - 1 - step]:
			var top := GROUND_Y - int(ridge[step])
			for y in range(top, GROUND_Y):
				tile_world.set_tile(x, y, TileWorld.T_GRASS if y == top else TileWorld.T_STONE)

	for deck: Vector3i in STREET.DECKS:
		for tx in range(deck.x,deck.y):
			tile_world.set_tile(tx,GROUND_Y - deck.z*STREET.STOREY,TileWorld.T_PLATFORM)
	tile_world.finish_generation()


func _on_furniture_or_room_updated() -> void:
	for key: String in _street_facility_levels:
		if _street_facility_levels[key] != EstateBusiness.level(key):
			_rebuild_placed_furniture_and_npcs()
			break
	if guide_tracker != null and not GameState.placed_furniture.is_empty():
		guide_tracker.complete_step("home_bond")


func _refresh_victorian_lights() -> void:
	if atmosphere == null:
		return
	var glows: Array[Dictionary] = []
	var fy: float = float(GROUND_Y * 16)
	# 1. 维多利亚铸铁双臂煤气路灯（暖琥珀光池）
	for lx in [26, 42, 58, 74, 121, 145, 165]:
		glows.append({
			"pos": Vector2(float(lx) * 16.0 + 8.0, fy - 56.0),
			"col": Color(1.0, 0.72, 0.32, 0.42),
			"r": 84.0, "energy": 1.32, "flicker": 0.09, "phase": float(lx) * 0.7,
		})
	# 2. 灰鸦拍卖行暖色彩窗溢光（增强冷暮与琥珀暖窗的戏剧反差）
	for wx in [19.5, 26.5]:
		glows.append({
			"pos": Vector2(wx * 16.0, fy - 42.0),
			"col": Color(1.0, 0.68, 0.28, 0.30),
			"r": 72.0, "energy": 0.92, "flicker": 0.04, "phase": wx * 0.9,
		})
		glows.append({
			"pos": Vector2(wx * 16.0, fy - 106.0),
			"col": Color(1.0, 0.74, 0.36, 0.26),
			"r": 64.0, "energy": 0.80, "flicker": 0.04, "phase": wx * 1.3,
		})
	# 3. 维多利亚商业街特色光源（铁匠炉火、木作行暖窗、炼金铺幽绿灯、矿井冷蓝井口）
	glows.append({"pos": Vector2(34.0 * 16.0 - 18.0, fy - 28.0), "col": Color(1.0, 0.44, 0.14, 0.46), "r": 92.0, "energy": 1.45, "flicker": 0.16, "phase": 1.1})
	glows.append({"pos": Vector2(50.0 * 16.0, fy - STREET.STOREY*16 - 34.0), "col": Color(1.0, 0.78, 0.42, 0.30), "r": 74.0, "energy": 0.95, "flicker": 0.05, "phase": 2.3})
	glows.append({"pos": Vector2(66.0 * 16.0, fy - 32.0), "col": Color(0.28, 0.92, 0.78, 0.34), "r": 76.0, "energy": 1.05, "flicker": 0.10, "phase": 3.5})
	glows.append({"pos": Vector2(154.5 * 16.0, fy - 12.0), "col": Color(0.38, 0.68, 1.0, 0.30), "r": 84.0, "energy": 1.02, "flicker": 0.06, "phase": 4.7})
	# 4. 领主宅正门双灯与二楼彩窗暖光
	for x in [98.4, 103.6]:
		glows.append({"pos": Vector2(x * 16.0, fy - 42.0), "col": Color(1.0, 0.72, 0.38, 0.42), "r": 68.0, "energy": 1.24, "flicker": 0.06, "phase": x})
	glows.append({"pos": Vector2(101.0 * 16.0, fy - 118.0), "col": Color(1.0, 0.74, 0.38, 0.24), "r": 78.0, "energy": 0.84, "flicker": 0.03, "phase": 2.1})
	atmosphere.set_static_glows(glows)


func _rebuild_placed_furniture_and_npcs() -> void:
	for layer: Node2D in [_furn_layer, _npc_layer]:
		for child in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	_hotspots.clear()
	_girl_ai.clear()

	for x: int in [16, 25, 74, 80, 121, 143, 167, 170]:
		var tree := Sprite2D.new()
		tree.texture = preload("res://assets/sprites/furniture/estate_trees.png")
		tree.hframes = 2
		tree.material = STREET.SCENERY_MATERIAL
		tree.frame = x % 2
		tree.flip_h = x % 3 == 0
		tree.position = Vector2(x * 16, GROUND_Y * 16 - 48)
		tree.z_index = -4
		_furn_layer.add_child(tree)

	var threshold := Vector2(101*16,GROUND_Y*16)
	var house := Sprite2D.new()
	house.name = "LordsHouse"
	house.texture = preload("res://assets/sprites/furniture/estate_lords_house.png")
	house.centered = false
	house.material = STREET.SCENERY_MATERIAL
	house.position = threshold-Vector2(house.texture.get_width()/2.0,house.texture.get_height())
	house.z_index = -4
	_furn_layer.add_child(house)
	_hotspots.append({"pos":threshold-Vector2(0,16),"kind":"manor","param":"","name":"领主宅正门","label":"E  进入领主宅"})

	if preload("res://scripts/data/estate_terrace.gd").open():
		var door := preload("res://scripts/world/terrace_entrance.gd").new()
		door.position=Vector2(90*16,GROUND_Y*16)
		_furn_layer.add_child(door)
		_hotspots.append({"pos":door.position-Vector2(0,16),"kind":"terrace","param":"","name":"月夜露台","label":"E  月夜露台"})

	_add_auction_flag()
	_add_facilities()

	var legacy_estate := FirstDay.stage().is_empty() and GameState.day >= 2
	if legacy_estate or FirstDay.stage() in ["auction","receipt","visitor","reveal","done"]:
		_add_steward(false)

	# Merchants stand in front of their corresponding street facades.
	for sh: Dictionary in STREET.SHOPS:
		var wx: float = float(int(sh.x) * TileWorld.TILE_SIZE)
		var wy: float = float(GROUND_Y * 16 - STREET.shop_rise(sh))

		var nspr := Sprite2D.new()
		nspr.texture = load("res://assets/sprites/characters/%s.png" % str(sh["npc"])) as Texture2D
		nspr.hframes = 4
		nspr.material = STREET.ACTOR_MATERIAL
		nspr.position = Vector2(wx + 12.0, wy - 24.0)
		nspr.add_to_group("market_vendor")
		nspr.set_meta("shop_id",sh.id)
		_npc_layer.add_child(nspr)
		Reaction.new().mount(nspr)
		Sign.new().mount(nspr,sh.id,player)

		_hotspots.append({"pos": Vector2(wx, wy - 16.0), "kind": "shop", "param": sh.id, "name": sh.map_name, "label": "E  交易 · %s" % sh.map_name})

	for gid in GameState.girls_state.keys():
		var gs: Dictionary = GameState.girls_state[gid]
		var st: String = str(gs.get("status", "away"))
		if st != "visiting": continue
		var gdef: Dictionary = ItemDB.get_girl(gid)
		var gpos := Vector2(140.5 * 16.0, float(GROUND_Y * 16))
		var min_x: float = 138.0 * 16.0
		var max_x: float = 145.0 * 16.0

		var gspr := Sprite2D.new()
		var sp_file: String = str(gdef.get("sprite", "res://assets/sprites/characters/girl_vivian_sheet.png"))
		if not ResourceLoader.exists(sp_file):
			sp_file = "res://assets/sprites/characters/girl_vivian_sheet.png"
		gspr.texture = load(sp_file) as Texture2D
		gspr.hframes = 6
		gspr.material = STREET.ACTOR_MATERIAL
		gspr.position = gpos - Vector2(0, gspr.texture.get_height() * 0.5)
		_npc_layer.add_child(gspr)
		Reaction.new().mount(gspr)
		Sign.new().mount(gspr,gid,player)

		var hs_idx: int = _hotspots.size()
		_hotspots.append({"pos": gpos + Vector2(0, -16.0), "kind": "girl", "param": gid, "label": "E  与%s交谈" % str(gdef.get("name", ""))})
		_girl_ai[gid] = {
			"spr": gspr, "min_x": min_x, "max_x": max_x,
			"target_x": gpos.x, "pause_t": 1.8, "hs_idx": hs_idx
		}

	# 5. Abyss Elevator
	var elev_pos := Vector2(STREET.SHAFT_X * 16.0, float(GROUND_Y * 16) - 16.0)
	_hotspots.append({"pos": elev_pos, "kind": "raid_elevator", "param": "", "name": "深渊升降井", "label": "E  乘升降笼入夜"})


func _add_auction_flag() -> void:
	var foot := STREET.door_feet(STREET.AUCTION_DOOR, GROUND_Y)
	var auction_day := EstateBusiness.next_auction_day() == GameState.day or FirstDay.stage() in ["reunion","tax"]
	var promenade := preload("res://scripts/world/estate_promenade.gd").new()
	promenade.position.y = GROUND_Y*16
	promenade.auction_open = auction_day
	promenade.map_width = MAP_W*16
	_furn_layer.add_child(promenade)
	_pennant = null
	if auction_day:
		var pennant := Sprite2D.new()
		_pennant = pennant
		pennant.texture = preload("res://assets/sprites/furniture/estate_livery.png")
		pennant.hframes = 6
		pennant.position = foot + Vector2(30, -29)
		pennant.scale = Vector2(0.5, 0.5)
		_furn_layer.add_child(pennant)
	_hotspots.append({"pos":foot - Vector2(0,16), "kind":"auction", "name":"灰鸦拍卖行", "label":"E  灰鸦拍卖行 · 今日开拍" if auction_day else "E  拍卖预告 · 第 %d 天" % (GameState.day+3-GameState.day%3)})
	var hatch := STREET.door_feet(STREET.GATEHOUSE_DOOR, GROUND_Y)
	_hotspots.append({"pos":hatch - Vector2(0,16), "kind":"gatehouse", "name":"回收小屋", "label":"E  回收小屋 · 迎客" if GameState.day>=2 else "E  回收小屋 · 明日开张"})
	Sign.new().mount(_npc_layer,"auction",player,foot+Vector2(13,-62))
	Sign.new().mount(_npc_layer,"gatehouse",player,hatch+Vector2(13,-62))
	var office := STREET.door_feet(STREET.ACCOUNTS_DOOR, GROUND_Y)
	_hotspots.append({"pos":office - Vector2(0,16),"kind":"accounts","name":"庄园账房","label":"E  进入二楼账房"})


func _after_raid_report() -> void:
	_sync_player_lock()
	_check_story_cutscenes()
	_show_day_pacing_banner()
	if _any_modal_open() or EstateBusiness.tax_days_left() <= 3 or FirstDay.stage() not in ["","done"]: return
	var events := report_modal.city_events
	for event in ["拔旗","毁约","劫车","暗取","送达","商契"]:
		if event not in events: continue
		if not GameState.mark_guide_hint("bell_return_"+event): return
		var reply: String = {
			"拔旗":"赤鸦旗倒了。营地那边，今夜怕是没人睡得着。",
			"毁约":"灯车行把契书退回来了。上头划掉了您的名字。",
			"劫车":"灯车行在打听，是谁截了那趟车。",
			"暗取":"车上的封绳没断，货却少了。车夫还在点数呢。",
			"送达":"灯车进站了。守夜人托我带声谢。",
			"商契":"听说您跟灯车行签了约。路上可别失信。"
		}[event]
		story_banner.show_line("庄园管家",reply,"#edc586",4.0)
		return


func _show_day_pacing_banner() -> void:
	if FirstDay.stage() not in ["","done"]: return
	if FirstDay.stage() == "done" and GameState.day in [4,5] and not _any_modal_open():
		guide_tracker.trigger_hint("bootprints")
	if story_banner == null or _any_modal_open():
		return
	var seen: Array = GameState.guide_state.get("seen_hints", [])
	var key := "pacing_day_%d" % GameState.day
	if key in seen:
		return
	var title := ""
	var text := ""
	var debt := int(GameState.business.get("arrears", 0))
	var deadline := int(GameState.business.get("deadline", 0))
	var days := EstateBusiness.tax_days_left()
	var gap := EstateBusiness.funding_gap()
	var urgent := false
	var unlock_key := ""
	if not GameState.seen_ending and debt > 0 and GameState.day <= deadline:
		title = "教会催缴令"
		text = "还欠 %s，最晚第 %d 天到二楼账房补缴。" % [GameState.format_money(debt), deadline]
		if GameState.day == deadline:
			text = "今日是最后宽限日。入夜前仍未结清，翌日庄园将被查封。" if bool(GameState.business.get("foreclosure_armed", false)) else "今日宽限期结束。入夜前请到二楼账房补缴。"
		urgent = true
	elif not GameState.seen_ending and (days in [10, 20] or days <= 3):
		title = "教会税期 · 第 %d 天" % EstateBusiness.next_tax_day()
		text = "预计缴纳 %s，手头还差 %s。" % [GameState.format_money(EstateBusiness.current_tax_target()), GameState.format_money(gap)] if gap > 0 else "现有现金已够缴税，留足 %s。" % GameState.format_money(EstateBusiness.current_tax_target())
		urgent = gap > 0 and days <= 3
	elif GameState.day == 6:
		title = "沉钟旧城"
		text = "古堡深处，钟声响起时可进入旧城。"
	elif GameState.day >= 31 and not seen.has("terrace_open_banner") and preload("res://scripts/data/estate_terrace.gd").open():
		title = "月夜露台"
		text = "工坊 · 领地，可筹建月夜露台。"
		unlock_key = "terrace_open_banner"
	elif GameState.day >= 61 and not seen.has("salon_open_banner") and preload("res://scripts/data/estate_salon.gd").unlocked():
		title = "庄园沙龙"
		text = "领主宅邸里可以布置展品、筹办宴会。"
		unlock_key = "salon_open_banner"
	elif GameState.day == 1 and GameState.prologue_seen:
		title = "第 1 日 · 初入鸦巢"
		text = "第 30 天是首季税期，底税 %s。井下带回的寻常矿石和旧物都能抵税，散货也可以先变现。" % GameState.format_money(1500)
	elif GameState.day == 2 and FirstDay.stage().is_empty():
		title = "第 2 日 · 整理收获"
		text = "寻常散货先出掉周转，成色好的旧物留到拍卖日更值钱。"
	elif GameState.day == 3 and FirstDay.stage().is_empty():
		title = "第 3 日 · 工坊与契约"
		text = "先去工坊备好随身装备，再挑一位信得过的住客结伴下井吧。"
	if text != "":
		seen.append(key)
		if unlock_key != "" and not seen.has(unlock_key):
			seen.append(unlock_key)
		GameState.guide_state["seen_hints"] = seen
		story_banner.show_line(title, text, "#e6a08e" if urgent else "#fae078", 5.5, "", urgent)


func _on_hud_menu_requested() -> void:
	if _any_modal_open():
		return
	pause_modal.open_modal(false)
	_sync_player_lock()


func _any_modal_open() -> bool:
	return lord_book.visible or _porch_scene or (tax_foreclosure != null and tax_foreclosure.visible) or (manor != null and manor.visible) or _departing or (departure_modal != null and departure_modal.visible) or (map_overlay != null and map_overlay.full_map_open) or inv_modal.visible or shop_modal.visible or auction_modal.visible or gatehouse_modal.visible or romance_modal.visible or workbench_modal.visible or (report_modal != null and report_modal.visible) or (story_modal != null and story_modal.visible) or (prologue_cinematic != null and prologue_cinematic.visible) or (pause_modal != null and pause_modal.visible)


func _sync_player_lock() -> void:
	var modal_open := _any_modal_open()
	if player != null:
		player.controls_locked = modal_open
	if story_banner != null:
		story_banner.visible = not inv_modal.visible and not map_overlay.full_map_open and not story_modal.visible and not pause_modal.visible
	if guide_tracker != null:
		guide_tracker.set_suppressed(modal_open)
	# Walking around the manor uses a separate camera, but is still live gameplay.
	var walking_inside: bool = manor != null and manor.visible and not manor.suspended.call()
	var muffle := modal_open and not walking_inside and not auction_modal.visible and not prologue_cinematic.visible
	AudioManager.set_menu_muffle(muffle)


func _reveal_estate() -> void:
	var landmarks: Array = [{"pos": Vector2(STREET.WEST_GATE_X, GROUND_Y - 1) * TileWorld.TILE_SIZE, "kind": "gate", "name": "鸦巢庄园西门"}]
	for spot in _hotspots:
		if spot["kind"] in ["manor","raid_elevator", "stash", "workbench", "shop", "auction", "gatehouse", "accounts", "terrace"]:
			landmarks.append(spot)
	landmarks.append({"pos": Vector2(STREET.COACH_X, GROUND_Y - 1) * TileWorld.TILE_SIZE, "kind": "coach", "name": "访客驿站"})
	map_overlay.reveal_around(tile_world.world_to_tile(player.global_position), landmarks, [], 18)


func _process(delta: float) -> void:
	if not romance_modal.visible and not _porch_scene:
		var height_up := clampf(GROUND_Y*16-player.position.y,0,STREET.STOREY*32)
		var on_market := player.position.x >= 15*16 and player.position.x <= 64*16
		var rise := maxf(16.0,CAMERA_RISE-height_up) if on_market else CAMERA_RISE
		cam.position.y = move_toward(cam.position.y,-rise,190.0*delta)
	_map_timer += delta
	if _map_timer >= 0.25:
		_map_timer = 0.0
		_reveal_estate()
		_update_guide_target()
	_gift_time = maxf(0.0, _gift_time - delta)
	_npc_anim_t += delta * 2.4
	if is_instance_valid(_pennant): _pennant.frame = int(_npc_anim_t*2.5)%6
	for n in get_tree().get_nodes_in_group("market_vendor"):
		if n is Sprite2D:
			var cycle: Array = WORK_CYCLES[n.get_meta("shop_id")]
			var reaction := n.get_node("Reaction") as Reaction
			var attentive := reaction.approach(n,player)
			n.frame = 0 if attentive else cycle[int(_npc_anim_t*2.6)%cycle.size()]
			if not attentive: n.flip_h = false
			var nod := sin(PI*reaction.remaining/.83) if attentive else 0.0
			n.rotation = .087*nod*(-1 if n.flip_h else 1)
			n.offset = Vector2(n.rotation*22,roundf(nod))

	# Update Monster-Girl Living AI inside Lairs / Carriage Station!
	for gid in _girl_ai.keys():
		var ai: Dictionary = _girl_ai[gid]
		var spr: Sprite2D = ai["spr"]
		if not is_instance_valid(spr): continue
		if _porch_scene and gid == "vivian": continue
		if romance_modal.visible and romance_modal.girl_id == gid:
			spr.flip_h = player.position.x < spr.position.x
			spr.frame = 5 if _gift_time > 0.0 else 0
			continue
		var reaction := spr.get_node("Reaction") as Reaction
		if reaction.approach(spr,player):
			spr.frame = 5 if reaction.remaining > 0.16 else 0
			continue
		var pause_t: float = float(ai["pause_t"])
		if pause_t > 0.0:
			ai["pause_t"] = pause_t - delta
			var near := absf(player.position.x-spr.position.x) < 88
			if near: spr.flip_h = player.position.x < spr.position.x
			spr.frame = 5 if near and pause_t > 0.45 and pause_t < 1.25 else 0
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
				spr.frame = 1 + int(_npc_anim_t * 4.0) % 4
				var hs_i: int = int(ai["hs_idx"])
				if hs_i >= 0 and hs_i < _hotspots.size():
					_hotspots[hs_i]["pos"].x = spr.position.x

	_sync_player_lock()
	hud.visible = not _any_modal_open()
	_book_refresh-=delta
	if hud.visible and _book_refresh<=0.0:
		_book_refresh=.4
		_book_button.visible=GameState.Journal.enabled()
		if _book_button.visible:
			var deliveries := GameState.Journal.ready_keys()
			var glyph := "seal" if not deliveries.is_empty() else "scroll"
			var tracked := GameState.Journal.tracking()
			var cue := ""
			_book_target = ""
			if tracked!="" and not GameState.Journal.ready(tracked):
				_book_target = tracked
				cue = GameState.Journal.brief(tracked).get_slice("  ·  ",0)
			elif not GameState.Journey.target().is_empty():
				_book_target = "@wish"
				cue = Loc.t(ItemDB.get_item(GameState.Journey.target()).name)
			elif not deliveries.is_empty():
				_book_target = "@ready" if deliveries.size()>1 else deliveries[0]
				cue = Loc.t("可交付 %d")%deliveries.size()
			elif FirstDay.stage()=="done" and GameState.day==2 and GameState.Journal.steps("vivian")==0:
				_book_target = "vivian"
				cue = Loc.t("最后一班列车")
				if story_banner.visible_top()==INF and GameState.mark_guide_hint("last_tram"):
					story_banner.show_line("薇薇安","那趟末班车的票根，可能还在驾驶舱。","#e5a6b2",4.0)
					if not AudioManager.reduce_flash:
						var glow := _book_button.create_tween().set_loops(2)
						glow.tween_property(_book_button,"modulate",Color(1.38,1.23,1.08),.22)
						glow.tween_property(_book_button,"modulate",Color.WHITE,.45)
			_book_button.text = "     J" if cue=="" else "     J   "+cue
			_book_button.clip_text = true
			_book_button.size.x = 42 if cue=="" else clampf(_book_button.get_theme_font("font").get_string_size(_book_button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_book_button.get_theme_font_size("font_size")).x+20,84,176)
			_book_button.tooltip_text = Loc.t("领主手记")+"  "+cue
			_book_button.accessibility_name = _book_button.tooltip_text
			if glyph!=_book_glyph:
				_book_glyph=glyph
				_book_button.queue_redraw()

	_nearest_hotspot = {}
	if player != null and not _any_modal_open():
		var pcenter: Vector2 = player.global_position + Vector2(0, -16)
		var best_d: float = 46.0
		for hs in _hotspots:
			var d: float = pcenter.distance_to(hs["pos"])
			if d < best_d:
				best_d = d
				_nearest_hotspot = hs
	if hud != null:
		var lbl := str(_nearest_hotspot.get("label", ""))
		if lbl != "" and GameState.day == 1 and str(_nearest_hotspot.get("kind", "")) in ["gatehouse", "gallery", "accounts", "facility"]:
			lbl = Loc.t(lbl) + Loc.t(" · 第 2 日起常用")
		hud.context_prompt = UiFeedback.interaction_hint(lbl)
		if story_banner: story_banner.defer_routine(not lbl.is_empty() or _any_modal_open())


func _open_journal(person := "") -> void:
	if not GameState.Journal.enabled() or story_modal.visible or _departing: return
	if person=="":
		var near: String=_nearest_hotspot.get("kind","")
		if near in ["girl","shop"]: person=_nearest_hotspot.param
		elif near in ["auction","steward","gatehouse"]: person=near
	if person=="" and _book_button.visible: person=_book_target
	if person=="@wish": workbench_modal.open_journal()
	else: lord_book.open_modal(person)
	_sync_player_lock()


func _unhandled_input(event: InputEvent) -> void:
	if manor.visible and not manor.suspended.call() and not manor.stage.edit and event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER: _open_journal()
			JOY_BUTTON_RIGHT_SHOULDER: inv_modal.open_personal()
			JOY_BUTTON_BACK: map_overlay.toggle_full_map()
			JOY_BUTTON_START: pause_modal.open_modal(false)
			_: return
		_sync_player_lock()
		get_viewport().set_input_as_handled()
		return
	if manor.visible and not manor.suspended.call() and not manor.stage.edit and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_J: _open_journal()
			KEY_TAB,KEY_I: inv_modal.open_personal()
			KEY_M: map_overlay.toggle_full_map()
			_: return
		_sync_player_lock()
		get_viewport().set_input_as_handled()
		return
	if event.is_pressed() and not event.is_echo() and not _any_modal_open() and ((event is InputEventKey and event.keycode==KEY_J) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_DPAD_UP and (_street == null or not _street.near_stair_foot()))):
		_open_journal()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		if map_overlay.full_map_open and event.button_index in [JOY_BUTTON_BACK,JOY_BUTTON_B]:
			map_overlay.toggle_full_map()
		elif _any_modal_open(): return
		else:
			match event.button_index:
				JOY_BUTTON_START: _on_hud_menu_requested()
				JOY_BUTTON_BACK: map_overlay.toggle_full_map()
				JOY_BUTTON_Y: inv_modal.open_personal()
				JOY_BUTTON_A:
					if _nearest_hotspot.is_empty(): return
					_activate_hotspot(_nearest_hotspot)
				_: return
		_sync_player_lock()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (map_overlay.full_map_open and event.keycode in [KEY_M, KEY_ESCAPE]) or (event.keycode == KEY_M and not _any_modal_open()):
			map_overlay.toggle_full_map()
			_sync_player_lock()
			get_viewport().set_input_as_handled()
			return
	if _any_modal_open(): return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB, KEY_I]:
			inv_modal.open_personal()
			_sync_player_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_B:
			manor.open()
			manor.toggle_edit()
			_sync_player_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_K:
			pause_modal.open_moves(false)
			_sync_player_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			pause_modal.open_modal(false)
			_sync_player_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E and not _nearest_hotspot.is_empty():
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
			_activate_hotspot(_nearest_hotspot)

func _activate_hotspot(hs: Dictionary) -> void:
	var kind: String = str(hs.get("kind", ""))
	var param: String = str(hs.get("param", ""))
	if kind == "shop":
		shop_modal.open_shop(param)
	elif kind == "steward":
		_frame_porch(_steward)
		story_modal.play_sequence("",EstateSteward.briefing(false),_leave_porch)
	elif kind == "auction":
		auction_modal.open_modal()
		if guide_tracker != null:
			guide_tracker.trigger_hint("auction")
	elif kind == "gatehouse":
		if FirstDay.stage() in ["rescue","auction","receipt"]:
			story_banner.show_line("庄园管家","先把薇薇安接回来。" if FirstDay.stage() == "rescue" else "楼上客人还在等您的晶核。","#edc586",3.0)
			return
		gatehouse_modal.open_modal()
	elif kind == "terrace": workbench_modal.open_terrace()
	elif kind == "manor": manor.open()
	elif kind == "stash":
		inv_modal.open_modal(true)
		if guide_tracker != null:
			guide_tracker.trigger_hint("tab_stash")
	elif kind == "accounts": workbench_modal.open_facility("")
	elif kind == "workbench": workbench_modal.open_tab(0)
	elif kind == "facility": workbench_modal.open_facility(param)
	elif kind == "gallery": workbench_modal.open_gallery()
	elif kind == "girl": romance_modal.open_for_girl(param)
	elif kind == "raid_elevator":
		_confirm_and_launch_raid()
		return
	_sync_player_lock()


# The western gallery has two switchbacks. Route to the foot before the landing.
func _guide_auction_stairs() -> bool:
	var floor_y := GROUND_Y * 16
	for stair: Vector3i in [STREET.STAIRS[0], STREET.STAIRS[1]]:
		var top := Vector2(stair.x * 16, floor_y - stair.y * STREET.STOREY * 16)
		if player.position.y <= top.y + 5: continue
		var foot := top + Vector2(stair.z * 128, STREET.STOREY * 16)
		var approaching := player.position.y > foot.y - 6 and absf(player.position.x - foot.x) > 14
		var text := "去西街楼梯，上楼拍卖" if stair.y == 1 else "到二楼左端，向右折返上楼"
		if not approaching: text = "↑ + ←" if stair.z > 0 else "↑ + →"
		guide_tracker.point_to(foot if approaching else top, "楼梯", text)
		return true
	return false


func _update_guide_target() -> void:
	if guide_tracker == null:
		return
	if GameState.day >= 4:
		guide_tracker.complete_step("go_deeper", false)
	var cur := GameState.current_guide_step_id()
	if cur == "":
		guide_tracker.clear_world_target()
		return
	if cur in ["rescue","auction","receipt","visitor","reveal"]:
		if cur == "auction" and _guide_auction_stairs(): return
		var destination := "raid_elevator" if cur == "rescue" else ("auction" if cur in ["auction","receipt"] else "gatehouse")
		for hs in _hotspots:
			if hs.kind == destination:
				guide_tracker.point_to(hs.pos,{"raid_elevator":"东边竖井","auction":"拍卖行","gatehouse":"回收小屋"}[destination])
				return
	if cur == "talk_vivian" and not _girl_ai.has("vivian"):
		guide_tracker.set_world_target(101*16,"领主宅 / 客房")
		return
	if cur == "talk_vivian":
		if _girl_ai.has("vivian") and is_instance_valid(_girl_ai["vivian"].spr):
			guide_tracker.set_world_target(_girl_ai["vivian"].spr.global_position.x, "薇薇安")
			return
	var want_kind := ""
	var lbl := ""
	if cur in ["enter_mine", "extract_loot", "go_deeper"]:
		want_kind = "raid_elevator"
		lbl = "深渊竖井"
	elif cur == "sell_loot":
		want_kind = "auction"
		lbl = "拍卖柜台"
	elif cur == "home_bond":
		if _girl_ai.has("vivian") and is_instance_valid(_girl_ai["vivian"].spr):
			guide_tracker.set_world_target(_girl_ai["vivian"].spr.global_position.x, "薇薇安 / 客房")
			return
		want_kind = "manor"
		lbl = "领主宅 / 客房"
	if want_kind != "":
		for hs in _hotspots:
			if str(hs.get("kind", "")) == want_kind:
				guide_tracker.set_world_target((hs["pos"] as Vector2).x, lbl)
				return
	guide_tracker.clear_world_target()


func _check_story_cutscenes() -> void:
	if EstateBusiness.is_foreclosed():
		tax_foreclosure.open_modal()
		_sync_player_lock()
		return
	if FirstDay.stage() in ["reunion","tax"] or (FirstDay.stage() == "briefing" and GameState.prologue_seen):
		_play_first_day()
		return
	if DisplayServer.get_name() == "headless" and FirstDay.stage() != "briefing":
		return
	if not GameState.prologue_seen and GameState.day == 1:
		GameState.prologue_seen = true
		prologue_cinematic.play_prologue()
		_sync_player_lock()
		return
	if not GameState.seen_ending and GameState.finale.get("returned",false) and GameState.mark_guide_hint("finale"):
		story_banner.show_line("庄园管家","圣座已亮起。您可在工坊的陈列页选择终章。","#edc586",4.0)


func _add_steward(entering: bool) -> void:
	_steward = EstateSteward.new()
	_steward.material = STREET.ACTOR_MATERIAL
	_steward.setup(Vector2(101*16,GROUND_Y*16),player,entering)
	_npc_layer.add_child(_steward)
	Sign.new().mount(_steward,"steward",player)
	_hotspots.append(_steward.hotspot())


func _frame_porch(speaker: Sprite2D) -> void:
	_porch_scene = true
	player.rig.set_social_pose(true,speaker.global_position)
	cam.zoom = Vector2(2,2)
	_frame_conversation(true)
	cam.position.y = 10
	cam.reset_smoothing()
	cam.force_update_scroll()
	_sync_player_lock()


func _leave_porch() -> void:
	_porch_scene = false
	cam.zoom = TileWorld.WORLD_ZOOM
	_end_conversation()


func _enter_steward() -> void:
	_add_steward(true)
	_frame_porch(_steward)
	_steward.arrived.connect(_deliver_tax_bill,CONNECT_ONE_SHOT)


func _deliver_tax_bill(retry := false) -> void:
	if not retry: AudioManager.play_sfx("sfx_counter_unfold",-6.0,0.025)
	var pages := EstateSteward.briefing(true)
	if retry:
		pages.assign([{"title":"税单进度未保存","text":"请检查存储空间后重试。","next":"重试保存"}])
	story_modal.play_sequence("",pages,func():
		if not FirstDay.finish_dialogue("tax"):
			_deliver_tax_bill(true)
			return
		_steward.stand_at_post()
		_leave_porch())


func _play_first_day(retry := false) -> void:
	var stage := FirstDay.stage()
	var pages := FirstDay.dialogue()
	if stage in ["reunion","tax"] and not _porch_scene and _girl_ai.has("vivian"):
		var guest: Dictionary = _girl_ai.vivian
		guest.min_x = 90.0 * 16
		guest.max_x = 93.0 * 16
		guest.target_x = player.position.x - 48
		guest.spr.position.x = guest.target_x
		guest.spr.flip_h = false
		guest.spr.frame = 0
		_hotspots[guest.hs_idx].pos.x = guest.target_x
		_frame_porch(guest.spr)
	if pages.is_empty(): return
	if retry:
		pages = [{"speaker":"进度未保存","text":"检查存储空间后重试。","next":"重试保存"}]
	story_modal.play_sequence("",pages,func():
		if stage == "tax":
			_enter_steward()
		elif not FirstDay.finish_dialogue(stage):
			_play_first_day(true)
		elif stage == "briefing" and not GameState.guide_state.dismissed:
			inv_modal.open_gift()
		elif stage == "reunion":
			AudioManager.play_sfx("sfx_affection",-8.0,0.025)
			_play_first_day()
		_sync_player_lock())
	if stage == "reunion" and not retry:
		preload("res://scripts/ui/east_gate_echo.gd").new().start(self,story_modal)
	_sync_player_lock()


func _start_ending(key: String) -> void:
	if not GameState.Finale.options().get(key,false): return
	workbench_modal.close_modal()
	var data: Dictionary = NarrativeDB.ENDINGS[key]
	var steps := NarrativeDB.ending_steps(key, GameState.Finale.options().get("partner", ""))
	story_modal.play_sequence(str(data.title),steps,func():
		if not GameState.Finale.commit(key):
			story_banner.show_line("", "终章未保存，请回到陈列页重试", "#e5a48b"))
	_sync_player_lock()


func _close_workbench() -> void:
	if _return_to_lift:
		_return_to_lift = false
		departure_modal.open_modal()
	_sync_player_lock()


func _confirm_and_launch_raid() -> void:
	if EstateBusiness.is_foreclosed():
		_check_story_cutscenes()
		return
	if FirstDay.stage() == "rescue" and not EstateBusiness.tax_due_today():
		_departing = true
		launch_night_raid(FirstDay.SEED)
		return
	departure_modal.open_modal()
	_sync_player_lock()


func _depart_on_route(route: String, custom_seed := -1) -> void:
	if _departing: return
	_departing = true
	if FirstDay.stage() == "rescue" or DisplayServer.get_name() == "headless" or story_modal == null or GameState.day >= 3 or GameState.active_partner_id.is_empty():
		launch_night_raid(custom_seed,route)
		return
	var pid: String = GameState.active_partner_id
	var gdef: Dictionary = ItemDB.get_girl(pid)
	var deploy_steps: Array[Dictionary] = [
		{
			"speaker": "%s · 助战契约" % str(gdef.get("name", "同伴")),
			"color": NarrativeDB.get_girl_color(pid),
			"portrait": str(gdef.get("portrait", "")),
			"text": "「%s」\n\n（你提起矿灯，拉下竖井的闸门。）" % NarrativeDB.get_girl_line(pid, "raid_deploy"),
		}
	]
	story_modal.play_sequence("第 %d 夜 · 深入永夜矿渊" % GameState.day, deploy_steps, func(): launch_night_raid(custom_seed,route))
	_sync_player_lock()


func launch_night_raid(custom_seed: int = -1, route := "shallow") -> void:
	var fare := GameState.begin_deployment(route,custom_seed,true)
	if not fare.ok:
		_departing = false
		departure_modal.open_modal(str(fare.msg))
		_sync_player_lock()
		return
	AudioManager.play_sfx("sfx_lift_descent", -3.0, 0.015)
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
		_street_facility_levels[key] = rank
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
