class_name AbyssRaidScene
extends Node2D
## 夜晚随机种子三层横版搜打撤 v3：
## - 16 格出生安全区（绝不刷怪）+ 超出后随深度递增的静态重兵与动态巡逻猎杀压力波
## - 7 大类可搜索容器生态：普通容器 / 特殊容器 / 高级容器 / 上锁容器 / 上锁铁门密室 / 符文拉杆解谜密室 / Boss房

const ARENA_LAYERS := preload("res://scripts/combat/arena_form_layers.gd")
const ROSE_COFFER := preload("res://assets/sprites/furniture/rose_coffer.png")
const Viaduct := preload("res://scripts/world/rose_viaduct.gd")
const City := preload("res://scripts/world/bell_city.gd")
var city: City
const MAP_W := 160
const MAP_H := 180
const SURFACE_Y := 8
const SPAWN_TILE := Vector2i(80, 10)
const FIRST_MINE_CHEST := Vector2i(72, 29)
const CAVERN_Y := 60
const ABYSS_Y := 120
const CHEST_KINDS := ["normal", "special", "high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"]
# Stock slots can request a local collectible of a given grade. Each choice is made
# from the physical chest's source and floor on its own seed stream.
const FIND_SLOTS := {
	"@offering": [1, 3], "@local": [1, 6], "@fine": [3, 5], "@prize": [4, 6], "@red": [6, 6]
}
const GATE_SHEET := preload("res://assets/sprites/furniture/vault_gates.png")
const HATCH_DEPTHS := [35, 70, 105, 140]
const NIGHT_SECONDS := 720.0
const SAFE_ZONE_TILES: int = 16
const DEEP_ROPE_FOOT := Vector2i(100,166)
const EXTRACT_HIT_RECOVERY := 1.25
const EXTRACT_HIT_GRACE_RADIUS := 224.0
const BOSS_BGM := {
	"mini_spider_queen": "bgm_boss_spider",
	"mini_fungal_colossus": "bgm_boss_fungal",
	"mini_crimson_duke": "bgm_boss_duke",
	"boss_warden": "bgm_boss_warden",
}
const BOSS_RED_REWARDS := {
	"mini_spider_queen": "find_oldmoon_astrolabe",
	"mini_fungal_colossus": "find_fossil_heart",
	"mini_crimson_duke": "relic_painting",
	"boss_warden": "relic_heart_of_moon",
}
const BOSS_REPEAT_RED_CHANCE := 0.12
# Repeat hunts have regional spoils even when the signature relic misses.
# Every pool is separate from terrain generation and regular chest rolls.
const TROPHY_POOLS := {
	"mini_spider_queen":["find_lens_grinding_jig","find_clinic_microscope","find_travelling_surgery"],
	"mini_fungal_colossus":["find_frost_decanter","find_gilt_prayer_hands","find_orchard_tongs"],
	"mini_crimson_duke":["find_ducal_tasting_chain","find_exile_crown","find_frostcellar_egg","find_raventown_sky_globe"],
	"boss_warden":["find_eclipse_monstrance","find_starbound_psalter","find_saints_beeswax_hand","find_ice_courier_baton"]
}
const BOSS_GATES := {
	"mini_spider_queen": [Vector2i(36, 45), preload("res://scenes/world/boss_arenas/spider_queen.tscn"), "蛛丝巢穴", Color("#e5afe6")],
	"mini_fungal_colossus": [Vector2i(118, 81), preload("res://scenes/world/boss_arenas/fungal_colossus.tscn"), "菌核温床", Color("#96f4c2")],
	"mini_crimson_duke": [Vector2i(46, 130), preload("res://scenes/world/boss_arenas/crimson_duke.tscn"), "血月长廊", Color("#f0a0a9")],
	"boss_warden": [Vector2i(88, 166), preload("res://scenes/world/boss_arenas/abyss_warden.tscn"), "封渊圣所", Color("#f4c57a")],
}
enum ExitAccess { READY, NEED_FARE, LEAVE_PACK, NEED_POWER, POWER_EXPIRING, NEED_WARDEN, NEED_CORE }
const EXIT_NAMES := {
	"free_hatch":"竖井闸门", "paid_cart":"矿车", "no_bag_hatch":"通风井",
	"power_gate":"供电秘道", "abyss_altar":"深渊圣坛",
}

var tile_world: TileWorld = null
var player: PlayerSide = null
var cam: Camera2D = null
var hud: HudBar = null
var inv_modal: InventoryModal = null
var _edge_flash: Control
var _flash_direction := Vector2.ZERO
var _flash_time := 0.0
var _danger_quiet := 0.0
var _field_treasure: TreasureRevealCard
var loot_modal: LootContainerModal = null
var camp_modal: MineCampModal
var map_overlay: RaidMapOverlay = null
var story_banner: StoryBanner = null
var guide_tracker: GuideTracker = null
var pause_modal: PauseMenuModal = null
var prop_layer: Node2D = null
var entity_layer: Node2D = null
var ui_overlay: Node2D = null
var atmosphere: AtmosphereEngine = null

var raid_seed: int = 104729
var raid_time_left: float = NIGHT_SECONDS
var _deep_score := false
var kills_count: int = 0
var _local_finds := {}
var _clock_cached := false
var max_depth_m: int = 0
var boss_defeated: bool = false
var raid_finished: bool = false
var _exit_fare_paid := 0

# 7 大类可搜索容器：{pos, cat, tier, title, locked, lock_progress, lock_dur, opened, spr, label, container: GridInventory}
const MineRivals := preload("res://scripts/world/mine_rivals.gd")
var rivals: MineRivals
var chests: Array[Dictionary] = []
# 上锁密室铁门：{pos, door_tiles: Array[Vector2i], unlocked: bool, spr: Sprite2D}
var locked_doors: Array[Dictionary] = []
# 符文拉杆解谜密室 + 打靶解谜密室
var puzzle_vaults: Array[Dictionary] = []
var target_puzzles: Array[Dictionary] = []
# 压板毒箭陷阱列表：{pos: Vector2, cd: float, dir_x: float}
var dart_traps: Array[Dictionary] = []
# 红卡绝密房门：{pos: Vector2, door_tiles: Array[Vector2i], unlocked: bool, lbl: Label}
var red_card_doors: Array[Dictionary] = []
# 肉鸽祝福祭坛
var blessing_altars: Array[Dictionary] = []
# 四个分层应急闸及轨道梯、逃生井、圣坛
var extractions: Array[Dictionary] = []
var _extract_smoke_cd: float = 0.0
var _extract_last_sec: int = -1
var _red_at_risk := false
var _pulse_left := 0.0
var _pulse_flash := 0.0
var _cargo_check := 0.0
const LEAVE_PACK_HOLD := 0.55
const RISK_HOLD := 0.36
var _risk_hold := {}
var _vent_hold_id := ""
var _vent_hold_device := -1
var _vent_hold_elapsed := 0.0
var _exit_interrupt := ""
var _exit_interrupt_left := 0.0
# 五大生态群系左右分区 + 地底黑市营地 + 本局生成的地标计数
var biome_layout: Dictionary = {}
var underground_camp: Dictionary = {}
var generated_pois: Array[String] = []
const Galleries := preload("res://scripts/world/mine_galleries.gd")
var _growth: Node2D

# 当前正在撬锁交互的目标（上锁容器或上锁铁门）
var _active_lock_target: Dictionary = {}
var _gate_segments: Dictionary = {}
var _cave_details: Dictionary = {}
var _open_chest: Dictionary = {}
var _lead: Dictionary = {}
var _first_cache: Dictionary = {}
var _journal_gate := ""
var _lead_pin: Node2D
var _escort := false
const RESCUE_REACH := 86.0  # Includes Vivian and the last foothold beside the gate.
var _rescue_chest := {}
var _core_drop: WorldDrop
var _vivian: Sprite2D
var _power_switch: Sprite2D
var _power_pos := Vector2.ZERO
var _power_left := 0.0
var _miasma_tick: float = 0.0
var _map_refresh_t: float = 0.0
const Ecology := preload("res://scripts/world/mine_ecology.gd")
var ecology: Ecology
var _night_sky: TextureRect
var _ambient: CanvasModulate
var _visited_biomes: Dictionary = {}
var _camp_greeted: bool = false
var _miasma_warn_stage: int = 0

var _mine_space: Node2D
var _vista: ShaderMaterial
var _fringe: ShaderMaterial
var _mine_world: TileWorld
var _mine_props: Node2D
var _mine_entities: Node2D
var _mine_chests: Array[Dictionary]
var _barrels: Array[ShootableProp] = []
var _support_revision := -1
var _mine_exits: Array[Dictionary]
var _boss_gates: Dictionary = {}
var _arenas: Dictionary[String, BossArena] = {}
var _arena: BossArena
var _arena_return := Vector2.ZERO
var _arena_switching := false
var _arena_fade: ColorRect


func _night_duration() -> float:
	return NIGHT_SECONDS + 30.0 * EstateBusiness.level("clock")


func _ready() -> void:
	raid_time_left = _night_duration()
	AudioManager.set_space_preset("cave")
	AudioManager.play_bgm("bgm_raid", -9.0)
	AudioManager.play_ambience("amb_mine_cave", -13.0)
	GameState.phoenix_revive_used = false
	raid_seed = GameState.current_raid_seed
	_setup_cave_backdrop_and_darkness()

	_mine_space = Node2D.new()
	_mine_space.name = "MineSpace"
	add_child(_mine_space)
	tile_world = TileWorld.new()
	tile_world.tile_mined.connect(_on_tile_mined)
	tile_world.noise_emitted.connect(_on_noise_emitted)
	_mine_space.add_child(tile_world)

	prop_layer = Node2D.new()
	prop_layer.z_index = 2
	_mine_space.add_child(prop_layer)

	entity_layer = Node2D.new()
	entity_layer.z_index = 4
	entity_layer.child_entered_tree.connect(_register_enemy)
	_mine_space.add_child(entity_layer)

	generate_underground(raid_seed)

	player = PlayerSide.new()
	player.tile_world = tile_world
	player.position = Vector2(landing_tile() * TileWorld.TILE_SIZE) + Vector2(TileWorld.TILE_SIZE * 0.5, 0)
	player.died.connect(_on_player_died)
	player.damage_received.connect(_on_player_damage_received)
	_mine_space.add_child(player)
	# The rear hand sits one layer below the body in both the mine and the arena.
	player.rig.z_index = ARENA_LAYERS.HUNTER_Z
	player.enable_cave_lantern()

	cam = Camera2D.new()
	cam.add_to_group("main_cam")
	cam.zoom = TileWorld.WORLD_ZOOM
	cam.limit_left = 2 * 16
	cam.limit_right = (MAP_W - 2) * 16
	cam.limit_top = 0
	cam.limit_bottom = MAP_H * 16
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 10.0
	player.add_child(cam)
	if not _rescue_chest.is_empty():
		# The full bridge fits inside the normal exploration view. Keep both approaches in frame.
		var half_view := Vector2i(cam.get_viewport_rect().size / cam.zoom * 0.5)
		var center := Vector2i((76 + 139) * TileWorld.TILE_SIZE / 2, 12 * TileWorld.TILE_SIZE)
		cam.limit_left = center.x - half_view.x
		cam.limit_right = center.x + half_view.x
		cam.limit_top = center.y - half_view.y
		cam.limit_bottom = center.y + half_view.y
		cam.position_smoothing_enabled = false
		cam.force_update_scroll()
		var viaduct := Viaduct.new()
		_mine_space.add_child(viaduct)
		viaduct.setup(cam)
	else:
		tile_world.sight = preload("res://scripts/world/mine_sight.gd").new()
		_set_depth_light(landing_tile().y - SURFACE_Y)
		if DisplayServer.get_name()!="headless":
			_vista = _depth_pass("DistantGalleries",-4,preload("res://scripts/effects/mine_depth.gdshader"))
			Galleries.bind(_vista)
			_vista.set_shader_parameter("drift",Vector2(posmod(raid_seed,97)-48,posmod(raid_seed,31)-15))
			_vista.set_shader_parameter("reverse",bool(raid_seed & 4))
			Galleries.bind(tile_world._light_sprite.material as ShaderMaterial)
			var rock := ShaderMaterial.new()
			rock.shader = preload("res://scripts/effects/mine_rock.gdshader")
			tile_world.bind_effect_terrain(rock)
			rock.set_shader_parameter("transitions",Vector2(CAVERN_Y,ABYSS_Y)*TileWorld.TILE_SIZE)
			rock.set_shader_parameter("offset",float(posmod(raid_seed,997)))
			tile_world.fg_layer.material = rock
			_vista.set_shader_parameter("caverns",preload("res://assets/sprites/backgrounds/living_caverns.png"))
			_vista.set_shader_parameter("transitions",Vector2(CAVERN_Y,ABYSS_Y)*TileWorld.TILE_SIZE)
			var stone := _depth_pass("BeyondTheLamp",19,preload("res://scripts/effects/mine_distance.gdshader"))
			stone.set_shader_parameter("offset",float(posmod(raid_seed,997)))
			tile_world.sight.strata = stone
			tile_world.liquids.bind_reflections(stone)
			stone.set_shader_parameter("transitions",Vector2(CAVERN_Y,ABYSS_Y)*TileWorld.TILE_SIZE)
			_fringe = _depth_pass("HangingRoots",19,preload("res://scripts/effects/mine_fringe.gdshader"))

	atmosphere = AtmosphereEngine.attach(self, "mine", tile_world, player, cam, float(SURFACE_Y * 16))
	atmosphere.is_blood_moon = GameState.has_raid_modifier("blood_moon")

	ui_overlay = Node2D.new()
	ui_overlay.z_index = 20
	ui_overlay.draw.connect(_draw_world_overlays)
	add_child(ui_overlay)

	hud = HudBar.new()
	add_child(hud)
	hud.bind_player(player, true)
	_mount_journal_lead()
	_field_treasure = TreasureRevealCard.attach(self)
	var danger := CanvasLayer.new()
	danger.layer = TreasureRevealCard.LAYER + 1
	add_child(danger)
	_edge_flash = Control.new()
	_edge_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	danger.add_child(_edge_flash)
	_edge_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_flash.draw.connect(_draw_incoming)
	hud.combat_readout.incoming_hit.connect(_show_incoming)

	map_overlay = RaidMapOverlay.new()
	add_child(map_overlay)
	map_overlay.setup(tile_world)
	if city!=null: map_overlay.district_column=MAP_W
	map_overlay.full_map_changed.connect(_sync_locks)

	inv_modal = InventoryModal.new()
	inv_modal.closed.connect(_sync_locks)
	inv_modal.item_dropped_to_world.connect(_on_item_dropped)
	add_child(inv_modal)

	loot_modal = LootContainerModal.new()
	loot_modal.treasure_card = _field_treasure
	loot_modal.closed.connect(_on_loot_closed)
	loot_modal.item_dropped_to_world.connect(_on_item_dropped)
	add_child(loot_modal)

	camp_modal = MineCampModal.new()
	camp_modal.at_counter = _at_camp
	camp_modal.closed.connect(_sync_locks)
	add_child(camp_modal)

	story_banner = StoryBanner.new()
	story_banner.compact = true
	add_child(story_banner)
	hud.narration = story_banner

	guide_tracker = GuideTracker.new()
	add_child(guide_tracker)
	guide_tracker.bind(cam, story_banner, true)
	GameState.complete_guide_step("enter_mine")
	if GameState.day >= 2 and GameState.is_guide_step_done("home_bond"):
		GameState.complete_guide_step("go_deeper")
	if FirstDay.stage().is_empty():
		guide_tracker.trigger_hint("mine_combat")
	elif FirstDay.stage()=="done" and GameState.day==3:
		guide_tracker.trigger_hint("listen")

	pause_modal = PauseMenuModal.new()
	pause_modal.closed.connect(_sync_locks)
	add_child(pause_modal)

	var transition_layer := CanvasLayer.new()
	transition_layer.layer = 45
	add_child(transition_layer)
	_arena_fade = ColorRect.new()
	_arena_fade.color = Color("#130f1b")
	_arena_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_layer.add_child(_arena_fade)
	_arena_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arena_fade.hide()

	_update_terraria_cave_lighting()
	_refresh_survey(14)
	_show_raid_intro_banner()
	if _rescue_chest.is_empty() and GameState.day>=4 and FirstDay.stage() in ["","done"]:
		rivals = MineRivals.new()
		_mine_space.add_child(rivals)
		rivals.start(self)
	if _rescue_chest.is_empty() and FirstDay.stage() in ["","done"]:
		ecology = Ecology.new()
		_mine_space.add_child(ecology)
		ecology.start(self)


func _depth_pass(label: String, order: int, shader: Shader) -> ShaderMaterial:
	var panel := ColorRect.new()
	panel.name = label
	panel.size = Vector2(MAP_W,MAP_H)*TileWorld.TILE_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = order
	var ink := ShaderMaterial.new()
	ink.shader = shader
	ink.set_shader_parameter("surface",float(SURFACE_Y*TileWorld.TILE_SIZE))
	panel.material = ink
	_mine_space.add_child(panel)
	return ink


func _setup_cave_backdrop_and_darkness() -> void:
	var background := CanvasLayer.new()
	background.layer = -50
	add_child(background)
	for texture: Texture2D in [preload("res://assets/sprites/backgrounds/bg_cave_parallax.png"), preload("res://assets/sprites/backgrounds/bg_day_sky.png")]:
		var backdrop := TextureRect.new()
		backdrop.texture = texture
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.add_child(backdrop)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_night_sky = backdrop
	_night_sky.modulate = Color("#8984b4")
	_ambient = CanvasModulate.new()
	add_child(_ambient)
	_set_depth_light(0)


func _set_depth_light(depth: int) -> void:
	_night_sky.modulate.a = 1.0 - smoothstep(0, 12, depth)
	# Keep CanvasModulate neutral white so TileWorld's Terraria RGB lightmap drives true darkness & torchlight!
	_ambient.color = Color.WHITE


func landing_tile() -> Vector2i:
	return RaidRoutes.ROUTES[GameState.raid_route].tile


func _is_in_safe_zone(tx: int, ty: int) -> bool:
	# Leave space to step off a long drop before the first pack can close in.
	if _journal_gate=="mini_crimson_duke" and GameState.raid_route=="crypt" and Rect2i(55,121,14,11).has_point(Vector2i(tx,ty)): return true
	if GameState.raid_route=="abyss" and Vector2i(tx,ty).distance_squared_to(DEEP_ROPE_FOOT)<=25: return true
	return Vector2i(tx,ty).distance_to(landing_tile()) < SAFE_ZONE_TILES or Vector2i(tx,ty).distance_to(SPAWN_TILE) < SAFE_ZONE_TILES


# Early crypt guards used to roll once per chest AND as ambient residents.
# Nearby caches share a sentinel. Keep the original random draws and stock.
func _shared_guard(at: Vector2, kind: String, tier: int) -> bool:
	if tier != 2 or kind not in ["skeleton","sniper_skeleton"]: return false
	if GameState.raid_route != "crypt" or GameState.day >= RaidRoutes.BOSS_OPEN_DAY["mini_crimson_duke"]: return false
	for node in entity_layer.get_children():
		if not node is CaveEnemy or node.kind not in ["skeleton","sniper_skeleton"]: continue
		if node.position.distance_squared_to(at) < 192*192: return true
	return false


# Reserve the deep exit's boarding space only when placing new enemies.
# Patrols can still enter it, pursue and hit a player waiting for the lift.
func _on_exit_platform(at: Vector2) -> bool:
	if at.y < (CAVERN_Y-3)*TileWorld.TILE_SIZE: return false
	for exit in extractions:
		if at.distance_squared_to(exit.pos) < 9*TileWorld.TILE_SIZE*TileWorld.TILE_SIZE: return true
	return false


func _depth_tier_for_ty(ty: int) -> int:
	if ty >= ABYSS_Y: return 3
	return 2 if ty >= CAVERN_Y else 1


func get_biome_at(tx: int, ty: int) -> String:
	if tx>=MAP_W and city!=null: return "catacombs"
	if ty >= ABYSS_Y:
		return "crimson_abyss"
	var side: String = "left" if tx < 80 else "right"
	if ty < CAVERN_Y:
		return str(biome_layout.get("l1_" + side, "mine"))
	return str(biome_layout.get("l2_" + side, "fungal"))


# One walkable gallery with shallow steps, a bypass above the encounter and
# a solid return path. Use the normal scene's search, drag, drop and exit code.
func _build_rescue_gallery(rng: RandomNumberGenerator) -> void:
	tile_world.ambient_light_floor = Color.WHITE
	tile_world.viaduct = true
	for x in range(48,MAP_W):
		var floor_y := Viaduct.level(x)
		for y in range(0,36):
			if x <= 75 or x >= 139 or y >= floor_y or y == 0:
				tile_world.set_tile(x,y,TileWorld.T_BEDROCK)
			if y == floor_y and x > 75 and x < 139:
				tile_world.set_tile(x,y,TileWorld.T_MOSS_COBBLE)
				tile_world.set_tile(x,y+1,TileWorld.T_BEDROCK)
		if x in Viaduct.LAMPS:
			var rose := Sprite2D.new()
			rose.texture = preload("res://assets/sprites/items/acc_rose_brooch.png")
			rose.scale = Vector2.ONE * 16.0 / rose.texture.get_width()
			rose.position = Vector2(x*16,floor_y*16-33)
			rose.material = CanvasItemMaterial.new()
			rose.material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			tile_world.set_fixture_light(Vector2i(x-1,floor_y-2),Color(0.95,0.54,0.4))
			prop_layer.add_child(rose)
	for x in range(Viaduct.BYPASS.position.x-2,Viaduct.BYPASS.position.x):
		tile_world.set_tile(x,Viaduct.BYPASS.position.y+1,TileWorld.T_PLATFORM)
	for x in range(Viaduct.BYPASS.position.x,Viaduct.BYPASS.end.x):
		tile_world.set_tile(x,Viaduct.BYPASS.position.y,TileWorld.T_PLATFORM)
	CaveEnemy.spawn(entity_layer,tile_world,Vector2(99*16,12*16),"slime",1)
	var station := GridInventory.new(4,3)
	FirstDay.stock_station(station)
	_spawn_typed_container(rng,Vector2(115*16,14*16),"locked_safe",1,false,"旧测站遗物箱",-1,station)
	_rescue_chest = chests.back()
	var coffer: Sprite2D = _rescue_chest.spr
	coffer.texture = ROSE_COFFER
	coffer.self_modulate = Color("#deb8a4")
	coffer.hframes = 3
	coffer.vframes = 1
	coffer.frame = 0 if not station.items.is_empty() else 2
	coffer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	coffer.scale = Vector2.ONE * 40.0 / ROSE_COFFER.get_height()
	coffer.position = _rescue_chest.pos - Vector2(0,19)
	var gate := Vector2(134*16,16*16)
	_register_extraction("rescue","旧测站撤离闸",gate,"free_hatch",3.0)
	_vivian = Sprite2D.new()
	_vivian.texture = preload("res://assets/sprites/characters/girl_vivian_sheet.png")
	_vivian.hframes = 6
	_vivian.flip_h = true
	_vivian.position = gate - Vector2(34,_vivian.texture.get_height()/2)
	prop_layer.add_child(_vivian)
	tile_world.set_fixture_light(Vector2i(132,14),Color(1.3,0.86,0.6))
	tile_world.set_fixture_light(Vector2i(115,12),Color(1.4,1.05,0.68))


func _carrying_rescue_core() -> bool:
	var uid := FirstDay.core_uid()
	return GameState.backpack.get_by_uid(uid) != null or GameState.rig_inv.get_by_uid(uid) != null


func _update_rescue_target() -> void:
	var uid := FirstDay.core_uid()
	if FirstDay.secured():
		var pos: Vector2 = extractions[0].pos if _escort else _vivian.position
		guide_tracker.point_to(pos,"撤离闸" if _escort else "薇薇安","开启撤离闸，带薇薇安回家" if _escort else "去撤离闸接应薇薇安")
	elif _carrying_rescue_core():
		guide_tracker.clear_world_target()
		var key := "Y" if UiFeedback.active_pad >= 0 else "Tab"
		guide_tracker.show_objective("[%s]  %s" % [key,Loc.t("晶核拖入安全箱")])
	elif is_instance_valid(_core_drop):
		guide_tracker.point_to(_core_drop.global_position,"晶核","捡回掉落的封渊晶核")
	else:
		for chest: Dictionary in chests:
			if chest.container != _rescue_chest.container and chest.container.get_by_uid(uid) != null:
				guide_tracker.point_to(chest.pos,"晶核","从%s取回晶核" % chest.title)
				return
		guide_tracker.point_to(_rescue_chest.pos,"旧测站","沿玫瑰记号找到旧测站遗物箱")


func generate_underground(seed_val: int) -> void:
	if is_instance_valid(city):
		city.free()
		city=null
	if City.opens(seed_val): city=City.new()
	if is_instance_valid(_growth): _growth.free()
	tile_world.setup_world(MAP_W+(City.WIDTH if city!=null else 0), MAP_H, true, true, true)
	for node: Node in _gate_segments.values() + _cave_details.values(): node.queue_free()
	for barrel in _barrels:
		if is_instance_valid(barrel): barrel.queue_free()
	_barrels.clear()
	_gate_segments.clear()
	_cave_details.clear()
	chests.clear()
	locked_doors.clear()
	red_card_doors.clear()
	puzzle_vaults.clear()
	target_puzzles.clear()
	dart_traps.clear()
	blessing_altars.clear()
	extractions.clear()
	generated_pois.clear()
	underground_camp.clear()
	_active_lock_target.clear()
	boss_defeated = false

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# 每局随机决定浅层/中层左右两翼生态群系分布！
	var swap_l1: bool = (rng.randi() % 2 == 0)
	var swap_l2: bool = (rng.randi() % 2 == 0)
	biome_layout = {
		"l1_left": "spider_den" if swap_l1 else "mine",
		"l1_right": "mine" if swap_l1 else "spider_den",
		"l2_left": "catacombs" if swap_l2 else "fungal",
		"l2_right": "fungal" if swap_l2 else "catacombs",
		"l3": "crimson_abyss",
	}

	if FirstDay.stage() == "rescue":
		_build_rescue_gallery(rng)
		tile_world.finish_generation()
		return

	var fnl := FastNoiseLite.new()
	fnl.seed = seed_val
	fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fnl.frequency = 0.048

	var ore_fnl := FastNoiseLite.new()
	ore_fnl.seed = seed_val + 7919
	ore_fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ore_fnl.frequency = 0.13

	var ore_threshold := 0.32 if GameState.has_raid_modifier("rich_veins") else 0.44

	# 1. Five-Biome Base Strata & Caves
	for y in range(SURFACE_Y, MAP_H):
		for x in range(MAP_W):
			if x <= 2 or x >= MAP_W - 3 or y >= MAP_H - 3:
				tile_world.set_tile(x, y, TileWorld.T_BEDROCK)
				continue
			var bio: String = get_biome_at(x, y)
			var bg_t: int = TileWorld.BG_CAVE_EARTH
			match bio:
				"mine": bg_t = TileWorld.BG_CAVE_EARTH if y < 34 else TileWorld.BG_CAVE_ROCK
				"spider_den": bg_t = TileWorld.BG_ASTRAL_WALL if (x + y) % 5 == 0 else TileWorld.BG_CAVE_ROCK
				"fungal": bg_t = TileWorld.BG_ALCH_WALL
				"catacombs": bg_t = TileWorld.BG_DUNGEON_WALL
				"crimson_abyss": bg_t = TileWorld.BG_CRIMSON_VELVET if y > 136 else TileWorld.BG_DUNGEON_WALL
			tile_world.set_bg(x, y, bg_t)

			var n: float = fnl.get_noise_2d(float(x), float(y) * 1.25)
			var threshold: float = 0.16 if y < 118 else 0.19
			if y > SURFACE_Y + 3 and n > threshold:
				if bio == "spider_den" and rng.randf() < 0.055:
					tile_world.set_tile(x, y, TileWorld.T_WEB)
				continue

			var tid: int = TileWorld.T_STONE
			if bio == "mine":
				tid = TileWorld.T_DIRT if (n < -0.10 or y < 22) else TileWorld.T_STONE
			elif bio == "spider_den":
				tid = TileWorld.T_MOSS_COBBLE if n > -0.12 else TileWorld.T_STONE
			elif bio == "fungal":
				tid = TileWorld.T_FUNGAL_ROCK if n > -0.22 else TileWorld.T_STONE
			elif bio == "catacombs":
				tid = TileWorld.T_DUNGEON_BRICK if n > -0.15 else TileWorld.T_MOSS_COBBLE
			else:
				tid = TileWorld.T_ABYSS_OBSIDIAN if n < 0.08 else TileWorld.T_FUNGAL_ROCK

			# A continuous vein has one mineral along its length.
			var vein := ore_fnl.get_noise_2d(x * 0.82, y * 1.17)
			if y > SURFACE_Y + 4 and vein > ore_threshold:
				var belt := fnl.get_noise_2d(x * 0.32 + 178, y * 0.41)
				if y < CAVERN_Y:
					tid = TileWorld.T_ORE_COPPER if y < 25 or belt < 0.05 else TileWorld.T_ORE_IRON
				elif y < ABYSS_Y:
					tid = TileWorld.T_ORE_IRON if belt < -0.16 else (TileWorld.T_ORE_GOLD if belt > 0.19 else TileWorld.T_ORE_MITHRIL)
				else:
					tid = TileWorld.T_ORE_GOLD if belt < -0.12 else TileWorld.T_ORE_BLOODSTONE
			if y == SURFACE_Y: tid = TileWorld.T_GRASS
			tile_world.set_tile(x, y, tid)

	# 2. Central Entry Shaft (Safe Zone Landing + Quick Descent)
	_carve_rect(76, SURFACE_Y - 2, 9, 6, TileWorld.BG_DUNGEON_WALL)
	for sy in range(SURFACE_Y, 45):
		for sx in range(78, 82):
			tile_world.set_tile(sx, sy, TileWorld.T_EMPTY)
			tile_world.set_bg(sx, sy, TileWorld.BG_DUNGEON_WALL)
		if sy % 5 == 0 and sy > SURFACE_Y + 2:
			for sx2 in range(78, 82):
				tile_world.set_tile(sx2, sy, TileWorld.T_PLATFORM)
		tile_world.set_tile(80, sy, TileWorld.T_ROPE)
		if sy == SURFACE_Y + 4:
			tile_world.set_tile(78, sy, TileWorld.T_TORCH)

	tile_world.set_tile(79, SPAWN_TILE.y, TileWorld.T_PLATFORM)
	tile_world.set_tile(80, SPAWN_TILE.y, TileWorld.T_PLATFORM)

	# Main interconnecting galleries across 3 layers
	_carve_winding_tunnel(rng, 80, 26, 22, 28, 3)
	_carve_winding_tunnel(rng, 80, 32, 138, 34, 3)
	_carve_winding_tunnel(rng, 44, 30, 52, 78, 3)
	_carve_winding_tunnel(rng, 114, 34, 106, 78, 3)
	_carve_winding_tunnel(rng, 24, 78, 136, 78, 3)
	_carve_winding_tunnel(rng, 28, 113, 132, 113, 3)
	_carve_winding_tunnel(rng, 52, 78, 56, 148, 3)
	_carve_winding_tunnel(rng, 106, 78, 104, 148, 3)
	_carve_winding_tunnel(rng, 56, 148, 80, 160, 4)
	_carve_winding_tunnel(rng, 104, 148, 80, 160, 4)

	# 2b. 天然垂直大竖井（Spelunky 式纵向动脉，支持【地下裂谷】词条翻倍！）
	var rift_xs: Array[int] = [44 + rng.randi_range(-4, 4), 114 + rng.randi_range(-4, 4)]
	if GameState.has_raid_modifier("abyss_rifts"):
		rift_xs.append(28 + rng.randi_range(-2, 3))
		rift_xs.append(132 + rng.randi_range(-3, 2))
	for rx in rift_xs:
		_carve_vertical_rift(rng, rx, 28, 146)
	Galleries.plan(tile_world,seed_val)
	generated_pois.append_array(Galleries.NAMES)

	# 2c. 6 类随机地标大房间模板 (POI Set-Pieces) + 隐藏富矿晶洞 + 中层黑市快递营地！
	_build_poi_miner_camp(rng, 22 + rng.randi_range(0, 14), 24 + rng.randi_range(0, 6))
	_build_poi_bridge_chasm(rng, 92 + rng.randi_range(-6, 12), 46 + rng.randi_range(0, 8))
	_build_poi_catacomb_hall(rng, 22 + rng.randi_range(0, 14), 86 + rng.randi_range(-4, 6))
	_build_poi_fungal_hall(rng, 96 + rng.randi_range(0, 18), 96 + rng.randi_range(-4, 6))
	_build_underground_camp(rng, 62 + rng.randi_range(-8, 18), 72 + rng.randi_range(-4, 6))

	var geode_cnt: int = 5 if GameState.has_raid_modifier("geode_surge") else 2
	for gi in range(geode_cnt):
		var gx: int = rng.randi_range(18, MAP_W - 22)
		var gy: int = rng.randi_range(34 + gi * 18, mini(142, 62 + gi * 22))
		_build_poi_crystal_geode(rng, gx, gy)

	# One deep hatch is powered from a different gallery. Every seed retains a free shallow exit.
	var powered_index := 2 + posmod(seed_val / 3, 2)
	var hatch_columns: Array[int] = [
		SPAWN_TILE.x, 34 if seed_val % 2 == 0 else 126,
		124 if seed_val % 2 == 0 else 36, 56 if seed_val % 3 == 0 else 104,
	]
	for i in range(HATCH_DEPTHS.size()):
		var dm: int = HATCH_DEPTHS[i]
		var htx := hatch_columns[i]
		var hty := SURFACE_Y + dm
		_carve_chamber_with_floor(htx - 5, hty - 6, 11, 6, TileWorld.T_MOSS_COBBLE, TileWorld.BG_DUNGEON_WALL)
		tile_world.set_tile(htx, hty - 3, TileWorld.T_LANTERN)
		var route := "free_hatch"
		var title := "竖井闸门"
		var duration := 6.0
		var fare := 0
		if i == powered_index:
			route = "power_gate"
			title = "拉闸秘道"
			duration = 3.0
		elif i == 1 and posmod(seed_val / 5, 3) != 0:
			if posmod(seed_val / 5, 3) == 1:
				route = "no_bag_hatch"
				title = "通风井 · 丢包撤离"
				duration = 4.0
			else:
				route = "paid_cart"
				fare = 60 + posmod(seed_val / 7, 7) * 10
				title = "支线矿车 · %s" % GameState.format_money(fare)
				duration = 2.0
		if route != "free_hatch" or GameState.raid_route != "abyss":
			_register_extraction("ext_hatch_%d" % dm, "%dm %s" % [dm, title],
				Vector2(htx, hty) * TileWorld.TILE_SIZE, route, duration)
			if fare > 0: extractions.back()["fare"] = fare
		if i == 1:
			# Use the gallery opposite the powered gate even when both depths bend west.
			var sx := 126 if hatch_columns[powered_index] < SPAWN_TILE.x else 34
			_power_pos = Vector2(sx + 3, hty) * TileWorld.TILE_SIZE
			_carve_chamber_with_floor(sx - 5, hty - 6, 11, 6, TileWorld.T_MOSS_COBBLE, TileWorld.BG_DUNGEON_WALL)
			_power_switch = Sprite2D.new()
			_power_switch.texture = preload("res://assets/sprites/furniture/exit_power_switch.png")
			_power_switch.hframes = 3
			_power_switch.position = _power_pos + Vector2(0, -32)
			prop_layer.add_child(_power_switch)

	var rail_tx: int = 136 if (seed_val % 2 == 0) else 24
	_carve_chamber_with_floor(rail_tx - 5, 89, 11, 6, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_DUNGEON_WALL)
	tile_world.set_tile(rail_tx - 3, 92, TileWorld.T_LANTERN)
	var fare := 60 + posmod(seed_val, 7) * 10
	_register_extraction("ext_rail", "应急矿车 · %s" % GameState.format_money(fare), Vector2(float(rail_tx * 16), 95.0 * 16.0), "paid_cart", 2.0)
	extractions.back()["fare"] = fare

	_carve_chamber_with_floor(76, 82, 9, 5, TileWorld.T_MOSS_COBBLE, TileWorld.BG_DUNGEON_WALL)
	tile_world.set_tile(80, 84, TileWorld.T_LANTERN)
	_register_extraction("ext_nobag", "通风井 · 丢包撤离", Vector2(80.0 * 16.0, 87.0 * 16.0),
		"no_bag_hatch", 4.0)

	# 4. 上锁密室 + 红卡绝密房 (Layer 2)
	var vault_locs: Array[Vector2i] = [Vector2i(36, 48), Vector2i(78, 66), Vector2i(118, 92)]
	if GameState.has_raid_modifier("extra_vaults"):
		vault_locs.append(Vector2i(52, 92))
		vault_locs.append(Vector2i(94, 126))
	if GameState.raid_route == "crypt":
		vault_locs.append(Vector2i(88,86))
		if rng.randf() < 0.65: _build_puzzle_vault(rng, 24, 98, 3)
	for vloc in vault_locs:
		_build_locked_vault(rng, vloc.x + rng.randi_range(-3, 3), vloc.y)
	# The gallery roof meets the red vault. Lay it first so it cannot bury the
	# cache, replace the door or open the sealed floor from below.
	_carve_chamber_with_floor(36, 122, 16, 8, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_CRIMSON_VELVET)
	_build_red_card_vault(rng, 44, 118)

	# 5. 两类解谜密室：符文拉杆密室 + 限时打靶水晶密室！
	_build_puzzle_vault(rng, 120, 26, 1)
	_build_puzzle_vault(rng, 68, 108, 2)
	_build_target_puzzle_vault(rng, 34, 61 if seed_val % 2 == 0 else 72)

	# 5b. 1层 & 2层区域小 Boss（矿道蛛母 / 菌窟腐化巨像）+ 爆裂火药桶与压板毒箭机关！
	_carve_chamber_with_floor(28, 38, 14, 7, TileWorld.T_MOSS_COBBLE, TileWorld.BG_CAVE_ROCK)
	_spawn_explosive_barrel(Vector2(32, 45) * TileWorld.TILE_SIZE)

	_carve_chamber_with_floor(110, 74, 14, 7, TileWorld.T_FUNGAL_ROCK, TileWorld.BG_DUNGEON_WALL)
	_spawn_explosive_barrel(Vector2(114, 81) * TileWorld.TILE_SIZE)

	# 3层前哨 Boss：猩红大公爵（血族祭廊 ~128m）
	_spawn_typed_container(rng, Vector2(40.0 * 16.0, 130.0 * 16.0), "high", 3, false)

	var barrels_placed: int = 0
	var gallery_has_barrel := false
	for bi in range(180):
		if barrels_placed >= 8: break
		var btx: int = rng.randi_range(22, MAP_W - 22)
		var bty: int = rng.randi_range(26, 140)
		if tile_world.get_tile(btx, bty) == TileWorld.T_EMPTY and tile_world.is_solid(btx, bty + 1):
			# The gallery is carved later. Keep its barrel on the walkway beyond the timber frame.
			if Rect2i(FIRST_MINE_CHEST - Vector2i(2, 4), Vector2i(6, 7)).has_point(Vector2i(btx, bty)):
				if gallery_has_barrel:
					continue
				gallery_has_barrel = true
				btx = FIRST_MINE_CHEST.x + 5
				bty = FIRST_MINE_CHEST.y - 1
			_spawn_explosive_barrel(Vector2((float(btx) + 0.5) * 16.0, float((bty + 1) * 16)))
			barrels_placed += 1
	for di in range(220):
		if dart_traps.size() >= 6: break
		var dtx: int = rng.randi_range(24, MAP_W - 24)
		var dty: int = rng.randi_range(58, 145)
		if tile_world.get_tile(dtx, dty) == TileWorld.T_EMPTY and tile_world.is_solid(dtx, dty + 1):
			dart_traps.append({"pos": Vector2((float(dtx) + 0.5) * 16.0, float((dty + 1) * 16)), "cd": 0.0, "dir_x": -1.0 if dart_traps.size() % 2 == 0 else 1.0})

	# 6. 肉鸽祝福祭坛 (2 座)
	_spawn_blessing_altar(rng, Vector2(36.0 * 16.0, 29.0 * 16.0), 0)
	_spawn_blessing_altar(rng, Vector2(82.0 * 16.0, 79.0 * 16.0), 1)

	# 7. Boss 房 — 深渊守坛圣所 (Layer 3)
	_carve_chamber_with_floor(64, 152, 33, 14, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_DUNGEON_WALL)
	for px_col in [69, 75, 85, 91]:
		tile_world.set_tile(px_col, 156, TileWorld.T_LANTERN)
		tile_world.set_tile(px_col, 160, TileWorld.T_PLATFORM)
		tile_world.set_tile(px_col + 1, 160, TileWorld.T_PLATFORM)
	_register_extraction("ext_altar", "底层深渊传送圣坛", Vector2(80.0 * 16.0, 165.0 * 16.0),
		"abyss_altar", 4.5)
	_spawn_typed_container(rng, Vector2(72.0 * 16.0, 165.0 * 16.0), "boss_room", 3, false)

	# Join the final doors to the main galleries after the rooms have stamped their walls.
	var outer_side := 1 if rail_tx > SPAWN_TILE.x else -1
	var switch_cell := tile_world.world_to_tile(_power_pos)
	for point: Vector2i in [switch_cell, Vector2i(hatch_columns[1], SURFACE_Y + HATCH_DEPTHS[1])]:
		_open_service_walkway(point, 52 if point.x < SPAWN_TILE.x else 106)
	# Keep the cart reachable from its own gallery even when the power switch
	# and the second hatch both land on the opposite side.
	_open_service_walkway(Vector2i(rail_tx - outer_side * 6,78), 53 if outer_side<0 else 105)
	_connect_exit_shaft(Vector2i(rail_tx - outer_side * 6, 78), rail_tx + outer_side * 8, Vector2i(rail_tx, 95))
	_connect_exit_shaft(Vector2i(90, 78), 88, Vector2i(80, 87))
	_connect_exit_shaft(Vector2i(56, 148), 60, Vector2i(67, 166))
	_connect_exit_shaft(Vector2i(104, 148), DEEP_ROPE_FOOT.x, Vector2i(93, DEEP_ROPE_FOOT.y))
	if GameState.raid_route=="abyss":
		var beacon := DEEP_ROPE_FOOT + Vector2i(-1,-3)
		tile_world.set_tile(beacon.x,beacon.y,TileWorld.T_LANTERN)
		tile_world.lantern_colors[beacon] = Color("f3ab65")*1.45
	for y in range(SPAWN_TILE.y + 1, SURFACE_Y + HATCH_DEPTHS[0]):
		tile_world.set_tile(SPAWN_TILE.x, y, TileWorld.T_ROPE)

	# 8. 高密度填充普通/特殊/高级/上锁容器 + 安全区外深度分级重兵！
	if GameState.raid_route != "shallow":
		var landing := landing_tile()
		_open_service_walkway(landing, 52 if GameState.raid_route == "crypt" else 100)
		for x in range(landing.x - 2, landing.x + 3):
			tile_world.set_tile(x, landing.y, TileWorld.T_MOSS_COBBLE)
			for y in range(landing.y - 4, landing.y): tile_world.set_tile(x,y,TileWorld.T_EMPTY)
		tile_world.set_tile(landing.x + 2, landing.y - 3, TileWorld.T_LANTERN)
	_connect_journal_gate()
	_populate_rich_containers_and_enemies(rng)
	for site in chests + dart_traps + extractions + blessing_altars:
		Galleries.reserve(tile_world,site.pos)
	for barrel in _barrels: Galleries.reserve(tile_world,barrel.position)
	Galleries.excavate(tile_world)
	_place_cave_details(seed_val)
	_place_boss_gates()
	# Some shafts are stamped after the trap roll. Discard conflicts without
	# rerolling the rest of the seeded map or placing darts on an exit timer.
	for i in range(dart_traps.size()-1,-1,-1):
		var at: Vector2 = dart_traps[i].pos
		var cell := tile_world.world_to_tile(at)
		if _is_in_safe_zone(cell.x,cell.y) or extractions.any(func(e):return e.pos.distance_to(at)<96) \
				or _boss_gates.values().any(func(g):return g.pos.distance_to(at)<80) \
				or not tile_world.is_solid(cell.x,cell.y) or tile_world.is_solid(cell.x,cell.y-1):
			dart_traps.remove_at(i)
	# Later shafts can remove the shelf of an already stocked room. A short one-way
	# ledge preserves that room's loot depth without sealing the passage below it.
	for chest in chests:
		if not chest.spr.visible: continue
		_clear_buried_cache(chest)
		if tile_world.prop_floor_y(chest.pos) <= chest.pos.y: continue
		for dx in [-6, 6]:
			var foot := tile_world.world_to_tile(chest.pos + Vector2(dx, 0))
			if tile_world.get_tile(foot.x, foot.y) == TileWorld.T_EMPTY:
				tile_world.set_tile(foot.x, foot.y, TileWorld.T_PLATFORM)
	_settle_mine_props()
	_extend_vault_landings()
	# A roll off the descent rope used to send the player down the next shaft.
	if GameState.raid_route == "abyss":
		for dx in range(2,6):
			var cell := DEEP_ROPE_FOOT + Vector2i(dx,0)
			if tile_world.get_tile(cell.x,cell.y)==TileWorld.T_EMPTY:
				tile_world.set_tile(cell.x,cell.y,TileWorld.T_PLATFORM)
	if city!=null:
		_mine_space.add_child(city)
		city.build(self)
	var fluid := preload("res://scripts/world/mine_liquids.gd").new()
	fluid.install(tile_world)
	preload("res://scripts/world/mine_springs.gd").fill(self,fluid,seed_val)
	tile_world.finish_generation()
	fluid.present()
	var growth := preload("res://scripts/world/mine_canopy.gd").new()
	_growth = growth
	growth.install(tile_world,seed_val,CAVERN_Y,ABYSS_Y)


# A marked hunt reopens the old access gallery. Leave other entrances, locked
# vaults and the encounter itself alone. A closed door never grants passage.
func _connect_journal_gate() -> void:
	_journal_gate = GameState.Journal.boss_target()
	if _journal_gate.is_empty() or GameState.day<RaidRoutes.BOSS_OPEN_DAY[_journal_gate]: return
	var cell: Vector2i = BOSS_GATES[_journal_gate][0]
	match _journal_gate:
		"mini_spider_queen":
			if GameState.raid_route=="shallow":
				_connect_exit_shaft(Vector2i(79,43),44,cell)
		"mini_fungal_colossus":
			if GameState.raid_route=="crypt":
				_connect_exit_shaft(Vector2i(62,78),108,cell)
		"mini_crimson_duke":
			if GameState.raid_route=="crypt":
				# The upper rope ends in a recessed, lit gallery. Break sightlines
				# from the blood hall before the last drop. Both ropes work uphill.
				_connect_exit_shaft(Vector2i(62,78),66,Vector2i(62,125))
				_connect_exit_shaft(Vector2i(62,125),59,cell)
				for x in range(61,68):
					tile_world.set_tile(x,125,TileWorld.T_DUNGEON_BRICK)
					for y in range(122,125):
						tile_world.set_bg(x,y,TileWorld.BG_CRIMSON_VELVET)
				tile_world.set_tile(63,122,TileWorld.T_LANTERN)
				tile_world.lantern_colors[Vector2i(63,122)]=Color("#fa9466")*1.55
		"boss_warden":
			if GameState.raid_route=="abyss":
				_open_service_walkway(cell,94)


func _place_boss_gates() -> void:
	for gate: Dictionary in _boss_gates.values():
		gate.art.queue_free()
	_boss_gates.clear()
	for kind: String in BOSS_GATES:
		var data: Array = BOSS_GATES[kind]
		var cell: Vector2i = data[0]
		# A barrel outside the fungal gate can otherwise destroy the threshold
		# and drop the returning player through the chamber floor.
		var left := -10 if kind=="mini_fungal_colossus" else -1
		for x in range(cell.x + left, cell.x + 2):
			tile_world.set_tile(x, cell.y, TileWorld.T_MANOR_BRICK)
			if x<cell.x-1: continue
			for y in range(cell.y - 3, cell.y):
				tile_world.set_tile(x, y, TileWorld.T_EMPTY)
		var gate := Node2D.new()
		gate.position = Vector2(cell * TileWorld.TILE_SIZE) + Vector2(8, 0)
		var opens: int = RaidRoutes.BOSS_OPEN_DAY[kind]
		var open := GameState.day >= opens
		gate.draw.connect(func():
			BossArena.draw_gate(gate, Vector2.ZERO, Color("#4a4050"), Color("#a38b82"),
				data[3], open, Time.get_ticks_msec() * 0.001))
		prop_layer.add_child(gate)
		tile_world.set_fixture_light(cell - Vector2i(0, 2), data[3] * (0.73 if open else 0.30))
		_boss_gates[kind] = {"id":kind, "pos":gate.position, "title":data[2], "art":gate, "opens":opens}


func _switch_boss_space(gate: Dictionary = {}) -> void:
	if raid_finished or _arena_switching: return
	if not gate.is_empty() and GameState.day < int(gate.opens): return
	_arena_switching = true
	_sync_locks()
	# The whole transition is out of combat, including the physics tick that installs the new floor.
	_arena_fade.modulate.a = 0.0
	_arena_fade.show()
	var fade := create_tween()
	fade.tween_property(_arena_fade, "modulate:a", 1.0, 0.16)
	var leaving: Node2D = _arena if _arena != null else _mine_space
	leaving.process_mode = Node.PROCESS_MODE_DISABLED
	await fade.finished
	if raid_finished: return
	if gate.is_empty():
		_leave_boss_space()
	else:
		_enter_boss_space(gate)
	await get_tree().physics_frame
	fade = create_tween()
	fade.tween_property(_arena_fade, "modulate:a", 0.0, 0.26)
	await fade.finished
	_arena_fade.hide()
	_arena_switching = false
	var active: Node2D = _arena if _arena != null else _mine_space
	active.process_mode = Node.PROCESS_MODE_INHERIT
	if _arena != null and is_instance_valid(_arena.boss):
		var info := NarrativeDB.get_boss_data(_arena.boss_kind)
		story_banner.show_line("", _arena.title + "  ·  " + str(info.name), "#" + _arena.light.to_html(false), 0.95, "", true)
	_sync_locks()


func _enter_boss_space(gate: Dictionary) -> void:
	_arena_return = gate.pos - Vector2(17, 0)
	_mine_world = tile_world
	_mine_props = prop_layer
	_mine_entities = entity_layer
	_mine_chests = chests
	_mine_exits = extractions
	for exit in _mine_exits:
		exit.active = false
		exit.progress = 0.0
	var kind: String = gate.id
	var first := not _arenas.has(kind)
	if first:
		var packed: PackedScene = BOSS_GATES[kind][1]
		_arenas[kind] = packed.instantiate() as BossArena
	_arena = _arenas[kind]
	_arena.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_arena)
	player.reparent(_arena)
	_mine_world.set_actor_lights({})
	remove_child(_mine_space)
	tile_world = _arena.world
	prop_layer = _arena.props
	entity_layer = _arena.fighters
	chests = _arena.chests
	extractions = _arena.exits
	if first:
		entity_layer.child_entered_tree.connect(_register_enemy)
		tile_world.noise_emitted.connect(_on_noise_emitted)
		_arena.start()
	_place_hunter_in_zone(_arena.feet(7), true)
	AudioManager.play_sfx("sfx_gate", -4.5, 0.03)
	if not _arena.cleared:
		AudioManager.play_bgm(str(BOSS_BGM.get(_arena.boss_kind, "bgm_boss")), -7.5, 0.65)


func _leave_boss_space() -> void:
	add_child(_mine_space)
	player.reparent(_mine_space)
	remove_child(_arena)
	_arena = null
	tile_world = _mine_world
	prop_layer = _mine_props
	entity_layer = _mine_entities
	chests = _mine_chests
	extractions = _mine_exits
	_place_hunter_in_zone(_arena_return, false)
	if rivals!=null: rivals.refresh_lamps()
	_refresh_survey()


func _place_hunter_in_zone(at: Vector2, in_arena: bool) -> void:
	player.switch_battlefield(tile_world, at)
	atmosphere.tile_world = tile_world
	atmosphere.ground_y_px = float(_arena.floor_row() * TileWorld.TILE_SIZE if in_arena else SURFACE_Y * TileWorld.TILE_SIZE)
	cam.zoom = Vector2.ONE if in_arena else TileWorld.WORLD_ZOOM
	cam.limit_left = 0 if in_arena else 2 * TileWorld.TILE_SIZE
	cam.limit_right = (tile_world.width if in_arena else MAP_W - 2) * TileWorld.TILE_SIZE
	cam.limit_bottom = tile_world.height * TileWorld.TILE_SIZE
	cam.position.y = -96.0 if in_arena else 0.0
	cam.offset = Vector2.ZERO
	cam.make_current()
	cam.reset_smoothing()
	cam.force_update_scroll()
	_set_depth_light(32 if in_arena else maxi(0, tile_world.world_to_tile(at).y - SURFACE_Y))
	_update_terraria_cave_lighting()
	ui_overlay.queue_redraw()


func _exit_tree() -> void:
	# Detached stages still own their loot and actors until the raid ends.
	for stage: BossArena in _arenas.values():
		if stage.get_parent() == null: stage.free()
	if is_instance_valid(_mine_space) and _mine_space.get_parent() == null:
		_mine_space.free()


func _place_cave_details(seed_val: int) -> void:
	for y in range(SURFACE_Y + 8, MAP_H - 2, 3):
		for x in range(4, MAP_W - 4, 4):
			var variant := absi(hash(Vector3i(x, y, seed_val)))
			if variant % 5 != 0 or tile_world.get_bg(x, y) in [TileWorld.BG_NONE, TileWorld.BG_DUNGEON_WALL, TileWorld.BG_ASTRAL_WALL]:
				continue
			if tile_world.get_tile(x, y) != TileWorld.T_EMPTY or not tile_world.is_solid(x, y + 1):
				continue
			var detail := Sprite2D.new()
			var zone := 2 if y >= ABYSS_Y else (1 if y >= CAVERN_Y else 0)
			detail.texture = load("res://assets/sprites/furniture/mine_details_%d.png" % zone)
			detail.hframes = 3
			detail.frame = (variant / 5) % 3
			detail.z_index = -3
			detail.position = Vector2(x * 16 + 8, (y + 1) * 16 - 13)
			prop_layer.add_child(detail)
			_cave_details[Vector2i(x,y)] = detail


func _fit_gate(tiles: Array[Vector2i], column: int) -> void:
	for row in range(tiles.size()):
		var coord := tiles[row]
		var part := Sprite2D.new()
		part.texture = GATE_SHEET
		part.region_enabled = true
		part.region_rect = Rect2(column * 16, row * 16, 16, 16)
		part.centered = false
		part.position = Vector2(coord * TileWorld.TILE_SIZE)
		prop_layer.add_child(part)
		_gate_segments[coord] = part


func _mount_journal_lead() -> void:
	var profile := GameState.Journal.trail()
	if profile<0: return
	for chest in chests:
		if int(chest.get("profile",-1))!=profile or chest.locked or MineContainerCatalog.is_concealed(tile_world,chest): continue
		if _lead.is_empty() or chest.get("lead_bay",false) or player.position.distance_squared_to(chest.pos)<player.position.distance_squared_to(_lead.pos):
			_lead=chest
		if chest.get("lead_bay",false): break
	if _lead.is_empty(): return
	# Keep the dossier's actual site visible among similar shelves. The pin is
	# only visible within sight, and never changes fog or chest intel.
	var setting := Sprite2D.new()
	setting.texture=MineContainerCatalog.BACKDROPS
	setting.hframes=MineContainerCatalog.THEMES.size()
	setting.frame=MineContainerCatalog.family(profile)
	setting.position=_lead.pos-Vector2(0,32)
	setting.z_index=-1
	setting.modulate=Color(.82,.8,.78)
	prop_layer.add_child(setting)
	_lead_pin=Node2D.new()
	_lead_pin.z_index=4
	_lead_pin.draw.connect(_draw_lead_pin)
	prop_layer.add_child(_lead_pin)
	_update_lead_pin()


func _draw_lead_pin() -> void:
	var ink := preload("res://scripts/ui/journal_ink.gd")
	ink.glyph(_lead_pin,Vector2.ZERO,"quill",InventorySkin.GOLD,2)
	for i in 3:
		_lead_pin.draw_rect(Rect2(-6+i*2,13+i*2,14-i*4,2),InventorySkin.GOLD)


func _update_lead_pin() -> void:
	if city!=null and city.inside:
		hud.journal_site=Vector2.INF
		if is_instance_valid(_lead_pin): _lead_pin.hide()
		return
	if not _journal_gate.is_empty() and _boss_gates.has(_journal_gate):
		var gate: Dictionary = _boss_gates[_journal_gate]
		var hunting: bool = _arena==null and GameState.day>=int(gate.opens) and not GameState.raid_run_buffs.get("journal_bosses",{}).has(_journal_gate)
		hud.journal_site=gate.pos if hunting else Vector2.INF
		return
	if _lead.is_empty(): return
	var at: Vector2=_lead.pos
	var surveyed: Dictionary=GameState.raid_run_buffs.get("surveyed",{})
	var pending := _arena==null and not surveyed.has(str(_lead.profile))
	hud.journal_site=at if pending else Vector2.INF
	_lead_pin.visible=pending and player.position.distance_to(at)<235.0 and tile_world.first_wall(player.position-Vector2(0,16),at-Vector2(0,16))==TileWorld.NO_WALL
	if _lead_pin.visible:
		var rise := 0.0 if AudioManager.reduce_flash else roundf(2.0*sin(raid_time_left*3.5))
		_lead_pin.position=at-Vector2(0,77+rise)


func _settle_mine_props() -> void:
	_support_revision = tile_world.terrain_revision
	for chest in chests:
		if chest.spr.visible: _seat_on_floor(chest)
	if not underground_camp.is_empty(): _seat_on_floor(underground_camp)
	for barrel in _barrels:
		if is_instance_valid(barrel):
			barrel.position.y = tile_world.prop_floor_y(barrel.position)


func _seat_on_floor(prop: Dictionary) -> void:
	var foot: Vector2 = prop.pos
	var y := tile_world.prop_floor_y(foot)
	prop.spr.position.y += y - foot.y
	prop.pos = Vector2(foot.x, y)


func _refresh_fittings() -> void:
	for vault: Dictionary in puzzle_vaults:
		var near := player.position.distance_to(vault.gate_pos) < 180.0
		vault.hint_lbl.visible = near
		for post: Dictionary in vault.pillars:
			post.lbl.visible = near and not vault.solved
	for tc: Vector2i in _gate_segments:
		_gate_segments[tc].visible = tile_world.get_tile(tc.x, tc.y) == TileWorld.T_DUNGEON_BRICK
	for tc: Vector2i in _cave_details:
		_cave_details[tc].visible = tile_world.get_tile(tc.x, tc.y) == TileWorld.T_EMPTY and tile_world.is_solid(tc.x, tc.y + 1)


func _extend_vault_landings() -> void:
	# Three tiles of stone leave the hunter standing on the very edge at melee
	# range. Extend only over open air after the seeded stock has been placed.
	for door in locked_doors:
		var cell := tile_world.world_to_tile(door.pos)
		for x in range(cell.x-6,cell.x-3):
			if tile_world.get_tile(x,cell.y)!=TileWorld.T_EMPTY: continue
			if tile_world.is_solid(x,cell.y-1) or tile_world.is_solid(x,cell.y-2): continue
			tile_world.set_tile(x,cell.y,TileWorld.T_PLATFORM)


func _open_service_walkway(landing: Vector2i, end_x: int) -> void:
	for x in range(mini(landing.x, end_x), maxi(landing.x, end_x) + 1):
		for y in range(landing.y - 3, landing.y):
			if tile_world.get_tile(x,y)!=TileWorld.T_ROPE: tile_world.set_tile(x, y, TileWorld.T_EMPTY)
		if not tile_world.is_solid(x, landing.y) and tile_world.get_tile(x,landing.y)!=TileWorld.T_ROPE:
			tile_world.set_tile(x, landing.y, TileWorld.T_PLATFORM)


func _connect_exit_shaft(top: Vector2i, shaft_x: int, bottom: Vector2i) -> void:
	for landing: Vector2i in [top, bottom]:
		_open_service_walkway(landing, shaft_x)
	for y in range(top.y - 3, bottom.y):
		for x in range(shaft_x - 1, shaft_x + 2):
			tile_world.set_tile(x, y, TileWorld.T_ROPE if x == shaft_x else TileWorld.T_EMPTY)
	# The rope must end over a landing, including on seeds with a natural rift.
	# Leave open approaches on both sides of the upper lip.
	for x in range(shaft_x-1,shaft_x+2):
		if not tile_world.is_solid(x,bottom.y):
			tile_world.set_tile(x,bottom.y,TileWorld.T_PLATFORM)
		if x!=shaft_x: tile_world.set_tile(x,top.y,TileWorld.T_PLATFORM)


func _carve_rect(rx: int, ry: int, rw: int, rh: int, bg_id: int) -> void:
	for yy in range(ry, ry + rh):
		for xx in range(rx, rx + rw):
			if tile_world.in_bounds(xx, yy) and tile_world.get_tile(xx, yy) != TileWorld.T_BEDROCK:
				tile_world.set_tile(xx, yy, TileWorld.T_EMPTY)
				if bg_id != TileWorld.BG_NONE: tile_world.set_bg(xx, yy, bg_id)


func _carve_vertical_rift(rng: RandomNumberGenerator, center_x: int, y_start: int, y_end: int) -> void:
	var cx: int = center_x
	for y in range(y_start, y_end):
		if y % 12 == 0:
			cx = clampi(cx + rng.randi_range(-2, 2), 14, MAP_W - 15)
		for dx in range(-2, 3):
			if tile_world.in_bounds(cx + dx, y) and tile_world.get_tile(cx + dx, y) != TileWorld.T_BEDROCK:
				tile_world.set_tile(cx + dx, y, TileWorld.T_EMPTY)
		if y % 7 == 0:
			var side: int = -1 if ((y / 7) % 2 == 0) else 1
			tile_world.set_tile(cx + side, y, TileWorld.T_PLATFORM)
			tile_world.set_tile(cx + side * 2, y, TileWorld.T_PLATFORM)
	generated_pois.append("vertical_rift")


func _build_poi_miner_camp(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	_carve_chamber_with_floor(vx, vy, 12, 6, TileWorld.T_MOSS_COBBLE, TileWorld.BG_DARK_TIMBER)
	for px in [vx + 2, vx + 9]:
		for py in range(vy + 1, vy + 5):
			tile_world.set_tile(px, py, TileWorld.T_WOOD_BEAM)
	_spawn_typed_container(rng, Vector2(float((vx + 4) * 16), float((vy + 6) * 16)), "normal", 1, false, "浅层更衣柜", 1)
	_spawn_typed_container(rng, Vector2(float((vx + 7) * 16), float((vy + 6) * 16)), "special", 1, false, "", 4)
	_spawn_explosive_barrel(Vector2(vx + 9, vy + 6) * TileWorld.TILE_SIZE)
	generated_pois.append("miner_camp")


func _build_poi_bridge_chasm(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	_carve_rect(vx, vy, 14, 11, TileWorld.BG_CAVE_ROCK)
	for x in range(vx, vx + 14):
		tile_world.set_tile(x, vy + 10, TileWorld.T_MOSS_COBBLE)
		if x >= vx + 2 and x <= vx + 11:
			# Bridge with 3 Cracked Floor trap tiles in the center!
			tile_world.set_tile(x, vy + 4, TileWorld.T_CRACKED_FLOOR if (x >= vx + 5 and x <= vx + 7) else TileWorld.T_PLATFORM)
	tile_world.set_tile(vx + 3, vy + 9, TileWorld.T_SPIKE)
	tile_world.set_tile(vx + 4, vy + 9, TileWorld.T_SPIKE)
	_spawn_typed_container(rng, Vector2(float((vx + 10) * 16), float((vy + 10) * 16)), "high", _depth_tier_for_ty(vy), false, "", 7)
	generated_pois.append("bridge_chasm")


func _build_poi_crystal_geode(rng: RandomNumberGenerator, cx: int, cy: int) -> void:
	var ore_t: int = TileWorld.T_ORE_BLOODSTONE if cy >= ABYSS_Y else (TileWorld.T_ORE_GOLD if cy >= CAVERN_Y else TileWorld.T_ORE_MITHRIL)
	for dy in range(-3, 4):
		for dx in range(-4, 5):
			var tx: int = cx + dx
			var ty: int = cy + dy
			if not tile_world.in_bounds(tx, ty) or tile_world.get_tile(tx, ty) == TileWorld.T_BEDROCK:
				continue
			var d2: float = float(dx * dx) / 14.0 + float(dy * dy) / 7.5
			if d2 <= 0.62:
				tile_world.set_tile(tx, ty, TileWorld.T_EMPTY)
				tile_world.set_bg(tx, ty, TileWorld.BG_ASTRAL_WALL)
			elif d2 <= 1.05:
				tile_world.set_tile(tx, ty, ore_t if rng.randf() < 0.72 else TileWorld.T_STONE)
	# A mineral lip belongs to the chamber even where it crosses a natural rift.
	for x in [cx - 1, cx]:
		tile_world.set_tile(x, cy + 2, TileWorld.T_STONE)
	_spawn_typed_container(rng, Vector2(float(cx * 16), float((cy + 2) * 16)), "special", _depth_tier_for_ty(cy), false, "", 34)
	generated_pois.append("crystal_geode")


func _build_poi_catacomb_hall(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	_carve_chamber_with_floor(vx, vy, 15, 6, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_DUNGEON_WALL)
	_carve_chamber_with_floor(vx + 3, vy + 6, 9, 5, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_CRIMSON_VELVET)
	# Cracked floor trap dropping straight into hidden basement chest!
	for cx in range(vx + 6, vx + 9):
		tile_world.set_tile(cx, vy + 5, TileWorld.T_CRACKED_FLOOR)
	_spawn_typed_container(rng, Vector2(float((vx + 7) * 16), float((vy + 11) * 16)), "locked_safe", 2, true, "", 29)
	generated_pois.append("catacomb_hall")


func _build_poi_fungal_hall(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	_carve_chamber_with_floor(vx, vy, 14, 8, TileWorld.T_FUNGAL_ROCK, TileWorld.BG_ALCH_WALL)
	for step_i in range(3):
		var sx: int = vx + 2 + step_i * 4
		var sy: int = vy + 5 - step_i
		tile_world.set_tile(sx, sy, TileWorld.T_PLATFORM)
		tile_world.set_tile(sx + 1, sy, TileWorld.T_PLATFORM)
	_spawn_typed_container(rng, Vector2(float((vx + 11) * 16), float((vy + 8) * 16)), "high", 2, false, "", 17)
	generated_pois.append("fungal_hall")


func _build_underground_camp(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	_carve_chamber_with_floor(vx, vy, 11, 6, TileWorld.T_MOSS_COBBLE, TileWorld.BG_DARK_TIMBER)
	tile_world.set_tile(vx + 5, vy + 4, TileWorld.T_TORCH)
	var cpos := Vector2(vx + 5.5, vy + 6) * TileWorld.TILE_SIZE
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/furniture/prop_workbench.png") as Texture2D
	spr.position = cpos + Vector2(0, -16)
	TileWorld.seat_prop(spr, 16, 20)
	prop_layer.add_child(spr)
	underground_camp = {"pos": cpos, "spr": spr, "lbl": null}
	generated_pois.append("underground_camp")


func _at_camp() -> bool:
	return _arena == null and not raid_finished and not underground_camp.is_empty() and (player.global_position + Vector2(0,-14)).distance_to(underground_camp.pos) < 42.0


func use_underground_camp() -> void:
	if not _at_camp(): return
	camp_modal.open_modal()
	_sync_locks()


func _carve_chamber_with_floor(rx: int, ry: int, rw: int, rh: int, wall_tile: int, bg_id: int) -> void:
	# A station built across a shaft keeps its rope and an opening in the floor.
	var shafts: Array[int] = []
	for x in range(rx + 1, rx + rw - 1):
		if tile_world.get_tile(x, ry + rh + 1) == TileWorld.T_ROPE:
			shafts.append(x)
	for yy in range(ry, ry + rh + 1):
		for xx in range(rx, rx + rw):
			if not tile_world.in_bounds(xx, yy): continue
			tile_world.set_bg(xx, yy, bg_id)
			if yy == ry + rh or yy == ry:
				if not (yy == ry and xx >= rx + rw / 2 - 2 and xx <= rx + rw / 2 + 2):
					tile_world.set_tile(xx, yy, wall_tile)
				else:
					tile_world.set_tile(xx, yy, TileWorld.T_PLATFORM)
			elif xx == rx or xx == rx + rw - 1:
				tile_world.set_tile(xx, yy, wall_tile if yy < ry + rh - 3 else TileWorld.T_EMPTY)
			else:
				tile_world.set_tile(xx, yy, TileWorld.T_EMPTY)

	for x in shafts:
		for y in range(ry + rh - 3, ry + rh + 1):
			tile_world.set_tile(x, y, TileWorld.T_ROPE)


func _carve_winding_tunnel(rng: RandomNumberGenerator, x0: int, y0: int, x1: int, y1: int, rad: int) -> void:
	var steps: int = maxi(12, int(Vector2(x1 - x0, y1 - y0).length()))
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var cx: int = int(lerpf(float(x0), float(x1), t) + sin(t * PI * 3.0) * 2.5)
		var cy: int = int(lerpf(float(y0), float(y1), t))
		# Scallop one shoulder of the excavation without narrowing its route.
		var swell := posmod(hash(Vector3i(cx/5,cy/6,raid_seed)),4)
		var extra := 1 if swell>0 else 0
		for dy in range(-rad-extra, rad+extra+1):
			for dx in range(-rad-extra, rad+extra+1):
				var side := dy if abs(x1-x0)>abs(y1-y0) else dx
				var radius := rad+extra if (side<0)==(swell==1) else rad
				if dx * dx + dy * dy <= radius * radius + 1:
					var tx: int = cx + dx
					var ty: int = cy + dy
					if tile_world.in_bounds(tx, ty) and tile_world.get_tile(tx, ty) != TileWorld.T_BEDROCK:
						if dx*dx+dy*dy<=rad*rad+1:
							tile_world.set_tile(tx,ty,TileWorld.T_EMPTY)
						elif tile_world.is_solid(tx,ty):
							tile_world.natural_cuts[Vector2i(tx,ty)] = TileWorld.T_EMPTY
		if i % 16 == 8:
			rng.randf()  # Preserve deterministic seed layout without placing free tunnel torches!


## 上锁密室：左壁设有上锁铁门（可用开锁器具直接撬开，也可用铁镐/炸药破墙），内含高级+特殊容器！
func _build_locked_vault(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	var vw: int = 10
	var vh: int = 6
	var d_tier: int = _depth_tier_for_ty(vy)
	# Carve approach vestibule on the left so player can reach the locked door easily
	_carve_rect(vx - 3, vy + 1, 3, vh - 1, TileWorld.BG_DUNGEON_WALL)
	for ax in range(vx - 3, vx):
		tile_world.set_tile(ax, vy + vh - 1, TileWorld.T_MOSS_COBBLE)

	var door_tiles: Array[Vector2i] = []
	for yy in range(vy, vy + vh):
		for xx in range(vx, vx + vw):
			if not tile_world.in_bounds(xx, yy): continue
			tile_world.set_bg(xx, yy, TileWorld.BG_DUNGEON_WALL)
			var border: bool = (xx == vx or xx == vx + vw - 1 or yy == vy or yy == vy + vh - 1)
			tile_world.set_tile(xx, yy, TileWorld.T_DUNGEON_BRICK if border else TileWorld.T_EMPTY)
			if xx == vx and yy >= vy + vh - 4 and yy < vy + vh - 1:
				door_tiles.append(Vector2i(xx, yy))

	var dpos := Vector2(float(vx * 16), float((vy + vh - 1) * 16))
	_fit_gate(door_tiles, 0)
	locked_doors.append({"pos": dpos, "door_tiles": door_tiles, "unlocked": false, "lbl": null})

	# Inside Vault: 1x High/Vault Container + 1x Special Container
	_spawn_typed_container(rng, Vector2(float((vx + 4) * 16), float((vy + vh - 1) * 16)), "locked_vault", d_tier, false)
	_spawn_typed_container(rng, Vector2(float((vx + 7) * 16), float((vy + vh - 1) * 16)), "special", d_tier, false)

	# Guard outside locked vault (if outside spawn safe zone)
	var post := Vector2(vx-2,vy+vh-1)*TileWorld.TILE_SIZE
	if not _is_in_safe_zone(vx - 2, vy + vh - 2) and not _on_exit_platform(post):
		CaveEnemy.spawn(entity_layer, tile_world, post, "skeleton", d_tier)



## 符文拉杆解谜密室：密室外 3 根符文柱，按石碑铭文顺序拉动全部共鸣后轰然开启石门，零消耗拿绝密宝匣！
func _build_puzzle_vault(rng: RandomNumberGenerator, vx: int, vy: int, pid: int) -> void:
	var vw: int = 10
	var vh: int = 6
	var d_tier: int = _depth_tier_for_ty(vy)
	# Carve puzzle courtyard on left (width 9)
	_carve_rect(vx - 9, vy, 9, vh, TileWorld.BG_ASTRAL_WALL)
	for fx in range(vx - 9, vx):
		tile_world.set_tile(fx, vy + vh - 1, TileWorld.T_MOSS_COBBLE)

	var gate_tiles: Array[Vector2i] = []
	for yy in range(vy, vy + vh):
		for xx in range(vx, vx + vw):
			if not tile_world.in_bounds(xx, yy): continue
			tile_world.set_bg(xx, yy, TileWorld.BG_ASTRAL_WALL)
			var border: bool = (xx == vx or xx == vx + vw - 1 or yy == vy or yy == vy + vh - 1)
			tile_world.set_tile(xx, yy, TileWorld.T_BEDROCK if border else TileWorld.T_EMPTY)
			if xx == vx and yy >= vy + vh - 4 and yy < vy + vh - 1:
				gate_tiles.append(Vector2i(xx, yy))
				tile_world.set_tile(xx, yy, TileWorld.T_DUNGEON_BRICK)

	# Deterministic shuffled 3-pillar order e.g. [1, 2, 0]
	var orders: Array = [[0, 2, 1], [1, 0, 2], [2, 0, 1], [1, 2, 0]]
	var chosen_order: Array = orders[(raid_seed + pid) % orders.size()]
	var syms: Array[String] = ["月", "血", "星"]

	var pillars: Array[Dictionary] = []
	for i in range(3):
		var px_pos := Vector2(float((vx - 8 + i * 3) * 16 + 8), float((vy + vh - 1) * 16))
		var pspr := Sprite2D.new()
		pspr.texture = preload("res://assets/sprites/furniture/rune_posts.png")
		pspr.hframes = 3
		pspr.vframes = 2
		pspr.frame_coords = Vector2i(i, 0)
		pspr.position = px_pos + Vector2(0, -16)
		prop_layer.add_child(pspr)
		var plbl := Label.new()
		plbl.text = "[%s]" % syms[i]
		plbl.position = px_pos + Vector2(-12, -44)
		plbl.add_theme_color_override("font_color", Color("#ded5d8"))
		prop_layer.add_child(plbl)
		pillars.append({"idx": i, "sym": syms[i], "pos": px_pos, "lit": false, "spr": pspr, "lbl": plbl})

	var hint_txt: String = "密室铭文 · %s → %s → %s" % [syms[int(chosen_order[0])], syms[int(chosen_order[1])], syms[int(chosen_order[2])]]
	var hlbl := Label.new()
	hlbl.text = hint_txt
	hlbl.position = Vector2(float((vx - 9) * 16), float((vy + 1) * 16))
	hlbl.add_theme_color_override("font_color", Color("#cfa8f5"))
	prop_layer.add_child(hlbl)

	_fit_gate(gate_tiles, 2)
	puzzle_vaults.append({
		"id": pid, "gate_tiles": gate_tiles,
		"gate_pos": Vector2(float(vx * 16), float((vy + vh - 1) * 16)),
		"order": chosen_order, "progress": 0, "solved": false,
		"pillars": pillars, "hint_lbl": hlbl
	})

	_spawn_typed_container(rng, Vector2(float((vx + 5) * 16), float((vy + vh - 1) * 16)), "puzzle_vault", d_tier, false)


func _spawn_blessing_altar(rng: RandomNumberGenerator, pos: Vector2, idx: int) -> void:
	var tc: Vector2i = tile_world.world_to_tile(pos)
	_carve_rect(tc.x - 2, tc.y - 3, 5, 4, TileWorld.BG_ASTRAL_WALL)
	for fx in range(tc.x - 2, tc.x + 3): tile_world.set_tile(fx, tc.y + 1, TileWorld.T_MOSS_COBBLE)
	var spr := Sprite2D.new()
	spr.texture = preload("res://assets/sprites/furniture/furn_star_altar.png")
	spr.position = Vector2(float(tc.x) * 16.0 + 8.0, float((tc.y + 1) * 16) - 16.0)
	prop_layer.add_child(spr)
	var buffs: Array[Dictionary] = [
		{"id": "pen", "name": "破甲赐福（本趟全攻击穿甲 +1）"},
		{"id": "mine", "name": "疾掘赐福（本趟挖矿提速 +35%）"},
		{"id": "speed", "name": "疾风赐福（本趟移速 +18%）"},
		{"id": "supply", "name": "弹药补给（恢复生命，获得猎魔淬银穿甲弹 ×15）"},
	]
	var pick: Dictionary = buffs[(idx + rng.randi_range(0, 3)) % buffs.size()]
	blessing_altars.append({"pos": Vector2(float(tc.x) * 16.0 + 8.0, float((tc.y + 1) * 16)), "used": false, "buff_id": str(pick["id"]), "name": str(pick["name"]), "spr": spr})


## 高密度生成 35+ 各级搜打撤容器 + 安全区外深度分级重兵！
func _populate_rich_containers_and_enemies(rng: RandomNumberGenerator) -> void:
	# Carve a short side gallery and a two-tile shelf for each guaranteed first chest.
	_carve_rect(FIRST_MINE_CHEST.x - 2, FIRST_MINE_CHEST.y - 4, 6, 4, TileWorld.BG_CAVE_ROCK)
	for site in [FIRST_MINE_CHEST, Vector2i(88, 35)]:
		var left := mini(site.x - 1, SPAWN_TILE.x - 1)
		var right := maxi(site.x + 1, SPAWN_TILE.x + 1)
		for x in range(left, right + 1):
			for y in range(site.y - 3, site.y):
				if x != SPAWN_TILE.x: tile_world.set_tile(x, y, TileWorld.T_EMPTY)
			if x != SPAWN_TILE.x and not tile_world.is_solid(x, site.y):
				tile_world.set_tile(x, site.y, TileWorld.T_PLATFORM)
		for x in range(site.x - 1, site.x + 1):
			tile_world.set_tile(x, site.y, TileWorld.T_MOSS_COBBLE)
		_spawn_typed_container(rng, Vector2(site * 16), "normal" if site.x < SPAWN_TILE.x else "special", 1, false)
		if site==FIRST_MINE_CHEST: _first_cache = chests.back()
	_dress_first_mine_bay()
	if GameState.raid_route=="shallow" and GameState.Finale.guild_cache_available(): _guild_cache()
	var focus_site := GameState.Journal.trail()
	var shallow_ok := focus_site>=0 and MineContainerCatalog.family(focus_site) not in [4,5]
	var local_lead := shallow_ok and GameState.raid_route=="shallow" and GameState.Journal.tracking() in GameState.Journal.LINES
	var crypt_lead := focus_site>=0 and not shallow_ok and GameState.raid_route=="crypt"
	var survey_chest: Dictionary = {}
	var container_counts: Dictionary = {"normal": 0, "special": 0, "high": 0, "locked_safe": 0}
	var mob_counts: Dictionary = {1: 0, 2: 0, 3: 0}
	var mob_caps: Dictionary = {1: 12, 2: 18, 3: 20}
	# The Duke's approach already has a two-person advance party. Reserve
	# their narrow stretch for the initial placement only. Guards of locked
	# caches, roaming beasts and later patrols can still cross the gallery.
	var blood_hall := Rect2i()
	if GameState.day>=9 and GameState.raid_route=="crypt" and _journal_gate=="mini_crimson_duke":
		var door: Vector2i = BOSS_GATES[_journal_gate][0]
		blood_hall = Rect2i(door-Vector2i(8,3),Vector2i(17,5))
	# On the first unguided descent don't start a pack on the mining platforms.
	# Enemies can still pursue from either branch, and the exit remains contested.
	var first_shift := GameState.raid_route=="shallow" and GameState.day==2 and FirstDay.stage()=="done"

	for _attempt in range(1800):
		var tx: int = rng.randi_range(10, MAP_W - 11)
		var ty: int = rng.randi_range(16, MAP_H - 14)
		if abs(tx - SPAWN_TILE.x) < 18 and ty > 148: continue
		for down in range(6):
			if tile_world.is_solid(tx,ty+1): break
			ty += 1
		if tile_world.get_tile(tx, ty) != TileWorld.T_EMPTY or tile_world.get_tile(tx, ty - 1) != TileWorld.T_EMPTY or not tile_world.is_solid(tx, ty + 1):
			continue
		var wpos := Vector2((float(tx) + 0.5) * 16.0, float((ty + 1) * 16))
		var sheltered := first_shift and absi(tx-SPAWN_TILE.x)<=11 and ty>=24 and ty<=36
		var d_tier: int = _depth_tier_for_ty(ty)

		# Align the chest to two floor tiles and preserve the interaction space at the exits.
		var chest_pos := Vector2((tx + 1) * 16, (ty + 1) * 16)
		if not sheltered and _can_place_raid_chest(tx, ty, chest_pos) and rng.randf() < 0.34:
			var roll: float = rng.randf()
			var cat: String = "normal"
			if roll < 0.14 and int(container_counts["locked_safe"]) < 5:
				cat = "locked_safe"
			elif roll < 0.30 and int(container_counts["high"]) < 6:
				cat = "high"
			elif roll < 0.56 and int(container_counts["special"]) < 9:
				cat = "special"
			elif int(container_counts["normal"]) < 16:
				cat = "normal"
			else:
				cat = ""
			if cat != "":
				container_counts[cat] = int(container_counts[cat]) + 1
				var theme_roll := posmod(raid_seed ^ (tx * 73856093) ^ (ty * 19349663), 210)
				var theme := MineContainerCatalog.scene_theme(get_biome_at(tx, ty), d_tier, theme_roll)
				var variant := posmod(raid_seed ^ (tx * 83492791) ^ (ty * 2654435761), 5)
				var profile := MineContainerCatalog.profile_for_site(theme, variant, cat == "locked_safe")
				# A tracked lead changes one mundane site, never adds a chest or forces a drop.
				var lead := focus_site >= 0 and cat in ["normal","special"] and (d_tier == 1 if local_lead else (d_tier == 2 if crypt_lead else (d_tier >= 2 or shallow_ok)))
				if lead:
					profile = focus_site
					focus_site = -1
				_spawn_typed_container(rng, chest_pos, cat, d_tier, cat == "locked_safe", "", profile)
				if lead and (local_lead or crypt_lead): survey_chest = chests.back()
				# Guard high/locked containers with an enemy outside safe zone!
				if cat in ["high", "locked_safe"] and not _is_in_safe_zone(tx, ty):
					var gk: String = "mimic" if (d_tier >= 2 and rng.randf() < 0.25) else ("skeleton" if d_tier >= 2 else "slime")
					var guard_tile := tile_world.world_to_tile(wpos+Vector2(22,0))
					if not _is_in_safe_zone(guard_tile.x,guard_tile.y) and not _on_exit_platform(wpos+Vector2(22,0)) and not _shared_guard(wpos+Vector2(22,0),gk,d_tier):
						CaveEnemy.spawn(entity_layer, tile_world, wpos + Vector2(22.0, 0), gk, d_tier)

				continue

		# Spawn 12 ecological enemies STRICTLY outside the 16-tile spawn safe zone, scaled by depth!
		if not sheltered and not _is_in_safe_zone(tx, ty) and not _is_in_safe_zone(tx, ty+1) and int(mob_counts[d_tier]) < int(mob_caps[d_tier]):
			var mkind: String = "slime"
			if d_tier == 1:
				var l1_pool: Array[String] = ["bat", "slime", "goblin_bomber", "cave_spider"]
				mkind = l1_pool[rng.randi_range(0, l1_pool.size() - 1)]
			elif d_tier == 2:
				var l2_pool: Array[String] = ["skeleton", "sniper_skeleton", "spore_bomber", "mimic", "skeleton"]
				mkind = l2_pool[rng.randi_range(0, l2_pool.size() - 1)]
			else:
				var l3_pool: Array[String] = ["shadow_assassin", "abyss_shieldbearer", "crimson_warlock", "lava_golem"]
				mkind = l3_pool[rng.randi_range(0, l3_pool.size() - 1)]
			# Spend this roll even if the post is blocked, preserving the seeded loot stream.
			if not _on_exit_platform(wpos) and not blood_hall.has_point(Vector2i(tx,ty+1)) and not _shared_guard(wpos,mkind,d_tier):
				CaveEnemy.spawn(entity_layer, tile_world, wpos, mkind, d_tier)
			mob_counts[d_tier] = int(mob_counts[d_tier]) + 1

	# A sparse roll can have no ordinary unlocked shelf on the target floor.
	# Reuse the unguarded east shelf and its already rolled, lower-tier stock.
	# The target must still be searched on the correct route and carried out.
	if (local_lead or crypt_lead) and survey_chest.is_empty():
		for chest in chests:
			if chest.pos != Vector2(88,35)*16 or chest.cat != "special": continue
			survey_chest = chest
			chest.profile = focus_site
			chest.title = MineContainerCatalog.PROFILES[focus_site][0]
			chest.spr.texture = MineContainerCatalog.ATLAS
			chest.spr.hframes = MineContainerCatalog.COLS
			chest.spr.vframes = 15
			chest.spr.frame_coords = MineContainerCatalog.frame(focus_site,0)
			# Never leave a chapel or garrison clue on the shallow floor.
			if local_lead: chest.lead_bay=true
			break
	if not survey_chest.is_empty():
		if crypt_lead: _place_crypt_lead(survey_chest)
		elif local_lead and not survey_chest.get("lead_bay",false): _place_survey_bay(survey_chest)


# The old garrison and chapel use the western gallery. Never reroll contents.
func _place_crypt_lead(chest: Dictionary) -> void:
	var start := landing_tile()
	for i in 26:
		var distance := 11+posmod(raid_seed+i,15) if i<15 else 11+i
		var site := start-Vector2i(distance,0)
		var at := Vector2(site)*TileWorld.TILE_SIZE
		if at.distance_to(_power_pos)<60: continue
		if extractions.any(func(e): return at.distance_to(e.pos)<72): continue
		if chests.any(func(c): return not is_same(c,chest) and at.distance_to(c.pos)<56): continue
		_open_service_walkway(site-Vector2i(2,0),start.x-2)
		chest.pos=at
		chest.spr.position=at-Vector2(0,19)
		chest.lead_bay=true
		var lamp := site-Vector2i(2,3)
		if tile_world.get_tile(lamp.x,lamp.y)==TileWorld.T_ROPE: break
		tile_world.set_tile(lamp.x,lamp.y,TileWorld.T_LANTERN)
		tile_world.lantern_colors[lamp]=MineContainerCatalog.LIGHTS[MineContainerCatalog.family(chest.profile)]*1.55
		break


# Continue one of the two walkways from the entry rope. Move the stocked
# shallow container, leaving depth, loot, guards and the random stream intact.
func _place_survey_bay(chest: Dictionary) -> void:
	var side := -1 if posmod(raid_seed + int(chest.profile),2) == 0 else 1
	var dist := 16 + posmod((raid_seed >> 2) + int(chest.profile)*3,10)
	for attempt in 24:
		var sign_x := side if attempt < 12 else -side
		var y := FIRST_MINE_CHEST.y if sign_x < 0 else 35
		var span := 15 + posmod(dist-15+attempt,12)
		var x := SPAWN_TILE.x + sign_x*span
		var at := Vector2(x,y)*TileWorld.TILE_SIZE
		var occupied := false
		for other in chests:
			if is_same(chest,other): continue
			if at.distance_to(other.pos)<64.0:
				occupied=true
				break
		if occupied: continue
		for dx in range(10,span+3):
			var column := SPAWN_TILE.x+dx*sign_x
			for row in range(y-3,y):
				if tile_world.is_solid(column,row): tile_world.set_tile(column,row,TileWorld.T_EMPTY)
			if tile_world.get_tile(column,y) in [TileWorld.T_EMPTY,TileWorld.T_WEB]:
				tile_world.set_tile(column,y,TileWorld.T_PLATFORM)
		chest.pos = at
		chest.lead_bay = true
		chest.spr.position = at-Vector2(0,19)
		var lamp := Vector2i(x+sign_x*2,y-3)
		if tile_world.get_tile(lamp.x,lamp.y)==TileWorld.T_EMPTY:
			tile_world.set_tile(lamp.x,lamp.y,TileWorld.T_LANTERN)
			tile_world.lantern_colors[lamp] = MineContainerCatalog.LIGHTS[MineContainerCatalog.family(chest.profile)]*1.55
		return


# An overlapping room can put a wall through an earlier geode or locker.
# Move the existing inventory to the closest free ledge on its original floor.
func _clear_buried_cache(chest: Dictionary) -> void:
	if chest.cat not in ["normal","special","high"]: return
	var cell := tile_world.world_to_tile(chest.pos - Vector2(6,1))
	if not tile_world.is_solid(cell.x,cell.y) and not tile_world.is_solid(cell.x+1,cell.y): return
	var depth := _depth_tier_for_ty(cell.y)
	var best: Vector2 = chest.pos
	var distance := INF
	for y in range(cell.y - 8, cell.y + 9):
		if _depth_tier_for_ty(y) != depth: continue
		for x in range(cell.x - 12, cell.x + 13):
			if tile_world.get_tile(x,y) != TileWorld.T_EMPTY or tile_world.get_tile(x,y-1) != TileWorld.T_EMPTY: continue
			if not tile_world.is_solid(x,y+1): continue
			var at := Vector2(x+1,y+1) * TileWorld.TILE_SIZE
			var d := at.distance_squared_to(chest.pos)
			if d < distance and _can_place_raid_chest(x,y,at,chest):
				best = at
				distance = d
	chest.spr.position += best - chest.pos
	chest.pos = best


func _can_place_raid_chest(tx: int, ty: int, center: Vector2, moving: Dictionary = {}) -> bool:
	# The caller has checked the left column and its supporting floor.
	if tile_world.get_tile(tx + 1, ty) != TileWorld.T_EMPTY or tile_world.get_tile(tx + 1, ty - 1) != TileWorld.T_EMPTY:
		return false
	if not tile_world.is_solid(tx + 1, ty + 1):
		return false
	for exit_point in extractions:
		if center.distance_squared_to(exit_point.pos) < 64.0 * 64.0: return false
	if center.distance_squared_to(_power_pos) < 48.0 * 48.0: return false
	for chest in chests:
		if not is_same(chest,moving) and center.distance_squared_to(chest.pos) < 52.0 * 52.0: return false
	return true


## 7 大类容器差异化生成与深度品质加权掉落表
func _guild_cache() -> void:
	# A side bay, outside the main search line. No key or extra roll on the world stream.
	var site := Vector2i(93,35)
	_carve_rect(90,31,6,4,TileWorld.BG_CAVE_ROCK)
	for x in range(90,96): tile_world.set_tile(x,35,TileWorld.T_MOSS_COBBLE)
	var lamp := Vector2i(91,32)
	tile_world.set_tile(lamp.x,lamp.y,TileWorld.T_LANTERN)
	tile_world.lantern_colors[lamp] = Color(1.8,1.21,0.54)
	var goods := GridInventory.new(4,3)
	goods.stock_loot(GameState.Finale.SCORE)
	goods.stock_loot("find_binding_clasp")
	goods.stock_loot("find_spur_gear")
	_spawn_typed_container(RandomNumberGenerator.new(),Vector2(site*16),"locked_safe",1,false,"商会封蜡匣",-1,goods)
	var chest: Dictionary = chests.back()
	chest.guild = true
	var coffer: Sprite2D = chest.spr
	coffer.texture = ROSE_COFFER
	coffer.hframes = 3
	coffer.vframes = 1
	coffer.frame = 0
	coffer.scale = Vector2.ONE*38.0/ROSE_COFFER.get_height()
	coffer.position = chest.pos-Vector2(0,18)
	coffer.self_modulate = Color("#ffe28d")


func _dress_first_mine_bay() -> void:
	var corner := FIRST_MINE_CHEST - Vector2i(2, 4)
	var frame := Sprite2D.new()
	frame.texture = preload("res://assets/sprites/furniture/prop_mine_timber_frame.png")
	frame.centered = false
	frame.position = Vector2(corner * TileWorld.TILE_SIZE)
	frame.z_index = -2
	tile_world.add_child(frame)
	var lamp := corner + Vector2i(4, 1)
	tile_world.set_tile(lamp.x, lamp.y, TileWorld.T_LANTERN)
	tile_world.lantern_colors[lamp] = Color(1.70, 1.61, 1.51)
	tile_world.set_tile(corner.x, corner.y + 2, TileWorld.T_TORCH)
	# The winding tunnel often leaves no wall behind the timber. Expose a
	# seam in the lintel instead; keep three tiles of walking headroom.
	for x in range(corner.x,corner.x+3):
		tile_world.set_tile(x,corner.y,TileWorld.T_ORE_COPPER)
	# Bring two existing iron tiles to the east gallery roof. Don't turn a
	# failed search for iron into extra ore, or break a special room.
	var remaining := 2
	for y in range(26,43):
		for x in range(84,106):
			if tile_world.get_tile(x,y)!=TileWorld.T_ORE_IRON: continue
			if y==31 and x in [86,87]: continue
			var dest := 85+remaining
			var original := tile_world.get_tile(dest,31)
			if original in [TileWorld.T_STONE,TileWorld.T_DIRT,TileWorld.T_EMPTY]:
				tile_world.set_tile(x,y,TileWorld.T_STONE)
				tile_world.set_tile(dest,31,TileWorld.T_ORE_IRON)
			remaining-=1
			if remaining==0: return


func _spawn_typed_container(rng: RandomNumberGenerator, pos: Vector2, cat: String, d_tier: int, is_locked: bool, fixed_title := "", profile := -1, contents: GridInventory = null) -> void:
	var frame_i := maxi(0, CHEST_KINDS.find(cat))
	var title: String = "矿工木箱"
	var grid_sz := Vector2i(5, 3)

	match cat:
		"normal":
			title = ["陈旧矿工木箱", "遗弃补给箱", "铁箍工具匣"][rng.randi_range(0, 2)]
			grid_sz = Vector2i(5, 3)
		"special":
			title = ["旧军械弹药箱", "炼金药剂木柜", "血族酒窖橡木桶"][rng.randi_range(0, 2)]
			grid_sz = Vector2i(6, 4)
		"high":
			title = "镀金密藏铁匣"
			grid_sz = Vector2i(7, 4)
		"locked_safe":
			title = "上锁沉重铁箱"
			grid_sz = Vector2i(7, 4)
		"locked_vault":
			title = "青砖宝库秘匣"
			grid_sz = Vector2i(7, 4)
		"puzzle_vault":
			title = "封渊符文古匣"
			grid_sz = Vector2i(7, 4)
		"boss_room":
			title = "封渊祭坛铁匣"
			grid_sz = Vector2i(8, 5)

	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/furniture/mine_containers.png") as Texture2D
	spr.hframes = CHEST_KINDS.size()
	spr.vframes = 3
	spr.frame_coords = Vector2i(frame_i, 0)
	var cover := Vector2i(-1, -1)
	if profile >= 0:
		spr.texture = MineContainerCatalog.ATLAS
		spr.hframes = MineContainerCatalog.COLS
		spr.vframes = 15
		spr.frame_coords = MineContainerCatalog.frame(profile, 0)
		if profile == 31:
			var floor_cell := tile_world.world_to_tile(pos - Vector2(0, 1))
			for dx in [-2, 1]:
				var wall := floor_cell + Vector2i(dx, 0)
				if tile_world.get_tile(wall.x, wall.y) not in [TileWorld.T_STONE, TileWorld.T_DIRT, TileWorld.T_FUNGAL_ROCK, TileWorld.T_ABYSS_OBSIDIAN]: continue
				if not tile_world.is_solid(wall.x, wall.y + 1): continue
				tile_world.set_tile(wall.x, wall.y, TileWorld.T_DIRT)
				cover = wall
				pos = Vector2((wall.x + 0.5) * TileWorld.TILE_SIZE, (wall.y + 1) * TileWorld.TILE_SIZE)
				spr.hide()
				break
	var to_floor := 19 if profile >= 0 else 15
	spr.position = pos - Vector2(0, to_floor)
	if not tile_world.viaduct: TileWorld.seat_prop(spr, to_floor, 16)
	prop_layer.add_child(spr)

	var lbl: Label = null
	var cinv := contents if contents != null else GridInventory.new(grid_sz.x, grid_sz.y)
	var finds_rng := RandomNumberGenerator.new()
	var cell := tile_world.world_to_tile(pos - Vector2(0, 1))
	var depth := _depth_tier_for_ty(cell.y)
	finds_rng.seed = raid_seed ^ (cell.x * 73856093) ^ (cell.y * 19349663)
	if not fixed_title.is_empty():
		title = fixed_title
	elif cat == "normal" and depth == 1 and title == "陈旧矿工木箱" and finds_rng.randf() < 0.5:
		title = "浅层更衣柜"
	if profile >= 0 and fixed_title.is_empty():
		title = str(MineContainerCatalog.PROFILES[profile][0])
	if contents == null:
		# Exposed rich caches have a chance of an intact lock. Do not change world RNG
		# or gate the tutorial, a buried cache, a puzzle reward or a boss drop.
		if cat=="high" and profile!=31 and not _is_in_safe_zone(cell.x,cell.y):
			is_locked = is_locked or posmod(finds_rng.seed ^ 0x118734,100)<[0,32,40,48][depth]
		_stock_container(cinv, rng, finds_rng, cat, title, d_tier, depth, fixed_title == "浅层更衣柜", profile)

	chests.append({
		"pos": pos, "cat": cat, "tier": d_tier, "title": title,
		"locked": is_locked, "lock_progress": 0.0, "lock_dur": 2.2,
		"opened": false, "spr": spr, "lbl": lbl, "container": cinv,
		"profile": profile, "cover": cover,
	})


func _stock_container(cinv: GridInventory, rng: RandomNumberGenerator, finds_rng: RandomNumberGenerator,
		cat: String, title: String, difficulty: int, depth: int, camp_locker := false, profile := -1) -> void:
	var source := ItemDB.MineCollectibles.chest_source(cat, title)
	var luck := (1.45 if GameState.has_raid_modifier("blood_moon") else 1.0) * (1.0 + GameState.get_loot_luck_bonus())
	var stock := _roll_container_loot(rng, cat, difficulty, luck)
	var gear_rng := RandomNumberGenerator.new()
	gear_rng.seed = finds_rng.state ^ 0x351f29
	if profile >= 0:
		var feature: Array = MineContainerCatalog.PROFILES[profile]
		var feature_rng := RandomNumberGenerator.new()
		feature_rng.seed = finds_rng.state ^ 0x96f37b
		if feature_rng.randf() < float(feature[3]):
			var signature := str(feature[2])
			if depth == 1:
				if signature == "pot_crimson_elixir": signature = "med_antidote"
				if signature == "ammo_silver_ap": signature = "ammo_lead"
			if signature.begins_with("ore_") and depth not in ItemDB.get_item(signature).museum_depths:
				signature = "item_rope" if signature == "ore_iron" else "item_torch"
			if signature not in stock:
				for i in range(stock.size()):
					if stock[i].begins_with("@") or stock[i].begins_with("key_"): continue
					if str(ItemDB.get_item(stock[i]).cat) in GearCraft.ROLLABLE: continue
					stock.remove_at(i)
					break
				stock.push_front(signature)
	var blood := GameState.has_raid_modifier("blood_moon")
	# The exposed reliquary has no gate. Never bundle its return fare with a jackpot.
	var outer_altar := cat == "boss_room" and source == "chapel"
	if outer_altar:
		var altar_rng := RandomNumberGenerator.new()
		altar_rng.seed = finds_rng.state ^ 0x529452
		stock.clear()
		if GameState.raid_route != "abyss" and altar_rng.randf() < 0.45:
			stock.assign(["relic_abyss_core","@offering"])
		else:
			stock.assign(["@prize","@offering"])
	if camp_locker: stock.push_front("find_shift_tally")
	if GameState.raid_route == "abyss" and depth == 3 and cat in RaidRoutes.PREMIUM:
		if finds_rng.randf() < 0.55:
			var red := ItemDB.MineCollectibles.roll(finds_rng,source,depth,6,6)
			if not red.is_empty() and ItemDB.get_item_rarity(red) == 6: stock.append(red)
	# Use an independent stream so tuning common stock never rerolls equipment or terrain.
	var exposed := cat in ["normal","special","high"] and profile!=31 and depth<3
	var common := RandomNumberGenerator.new()
	common.seed = finds_rng.state ^ 0x6b205
	var finds := {}
	# Everyday caches below the entry layer have one main prize and local
	# side goods. Keep intact consignments, reds and guarded vaults untouched.
	var cross_layer := (GameState.raid_route=="shallow" and depth>=2) or (GameState.raid_route=="crypt" and depth==3)
	var lean_stock := cat=="high" and profile!=31 and GameState.day<=30 and cross_layer
	var supply := RandomNumberGenerator.new()
	supply.seed = finds_rng.state ^ 0x19f35b
	var premium := false
	lean_stock = lean_stock and supply.randf()>=0.12
	for slot in stock:
		var id := slot
		if FIND_SLOTS.has(slot):
			var grades: Array = FIND_SLOTS[slot]
			id = ItemDB.MineCollectibles.roll(finds_rng, source, depth, grades[0], grades[1], luck)
			if lean_stock and not id.is_empty() and ItemDB.get_item_rarity(id)<6:
				var primary := slot=="@fine" and not premium
				premium = premium or primary
				var low := 2 if primary else 1
				var high := 5 if primary else 2
				var local := ItemDB.MineCollectibles.roll(supply,source,depth,low,high,luck)
				if not local.is_empty(): id = local
		if outer_altar and slot == "@prize" and id == "relic_abyss_core":
			id = ItemDB.MineCollectibles.roll(finds_rng,source,depth,4,4)
		if exposed and FIND_SLOTS.has(slot) and not id.is_empty():
			id = _ordinary_find(common,source,depth,id)
		if exposed and FIND_SLOTS.has(slot): id = _vary_find(common,source,depth,id)
		if id.is_empty() or finds.has(id): continue
		if GameState.raid_route == "shallow" and depth == 1 and ItemDB.get_item_rarity(id) > 3: continue
		if exposed and cat=="special" and id in ["ammo_silver_ap","ammo_abyss_tungsten"]:
			id = "ammo_lead" if depth==1 else "ammo_silver_ap"
		if id == "ammo_lead" and source == "armory":
			id = ["ammo_lead","ammo_bolt","ammo_arrow"][gear_rng.randi_range(0,2)]
		var kind: String = ItemDB.get_item(id).cat
		if kind == "loot":
			finds[id] = true
			if exposed: _local_finds[id] = true
		var qty := 12 if kind == "ammo" else (4 if id in ["item_torch", "item_platform"] else 1)
		if kind in GearCraft.ROLLABLE:
			var item := ItemInstance.create(id)
			item.roll_gear(RaidRoutes.gear_grade(gear_rng,GameState.raid_route,depth,cat,blood),gear_rng)
			cinv.stock_equipment(item)
		else: cinv.stock_loot(id, qty)
	if source == "armory" or (source in ["tools","vault"] and gear_rng.randf() < 0.22):
		cinv.stock_loot(GearCraft.roll_part(gear_rng,depth,3 if depth == 1 and GameState.raid_route == "shallow" else 5))
	if not outer_altar and finds.size() < 2 and finds_rng.randf() < (0.60 if cat == "normal" else 0.78):
		var extra := ItemDB.MineCollectibles.roll(finds_rng, source, depth, 1, 6, luck)
		if exposed and not extra.is_empty(): extra = _ordinary_find(common,source,depth,extra)
		if exposed: extra = _vary_find(common,source,depth,extra)
		if not extra.is_empty() and not finds.has(extra):
			cinv.stock_loot(extra)
			if exposed: _local_finds[extra] = true

	# A single forecast part per expedition. Never displace ordinary rolls,
	# tutorial contents, alarm rooms or the outer altar.
	if not _clock_cached and not camp_locker and cat in ["normal","special","high"] and profile!=31:
		var lead := EstateBusiness.mine_lead(source,depth)
		if not lead.is_empty():
			if not finds.has(lead) and not _local_finds.has(lead): cinv.stock_loot(lead)
			_clock_cached = true


func _vary_find(rng: RandomNumberGenerator, source: String, depth: int, id: String) -> String:
	if id.is_empty() or not id.begins_with("find_") or id in ["find_binding_clasp","find_scribing_awl"]: return id
	var grade := ItemDB.get_item_rarity(id)
	if grade>=5: return id
	var repeated := _local_finds.has(id)
	if not repeated and not GameState.museum_collection.has(id): return id
	if rng.randf() > (0.72 if repeated else 0.32): return id
	# Two middle-floor sources have just one blue. Let their local trade goods
	# appear instead of forcing the same instrument in every single cabinet.
	var low := 2 if repeated and id in ["find_choir_fork","find_telegram_key"] else grade
	for attempt in 5:
		var other := ItemDB.MineCollectibles.roll(rng,source,depth,low,grade)
		if other.is_empty() or other==id or _local_finds.has(other): continue
		if not GameState.museum_collection.has(other) or repeated: return other
	return id


func _ordinary_find(rng: RandomNumberGenerator, source: String, depth: int, id: String) -> String:
	# Restock an already searched room with local everyday goods. Keep lucky jackpots.
	var rank := ItemDB.get_item_rarity(id)
	if rank<=1 or rank>=5 or rng.randf() >= (.56 if depth==1 else .26): return id
	var replacement := ItemDB.MineCollectibles.roll(rng,source,depth,1,depth)
	return id if replacement.is_empty() else replacement


func _pick_random_from(rng: RandomNumberGenerator, arr: Array[String]) -> String:
	if arr.is_empty():
		return ""
	return arr[rng.randi_range(0, arr.size() - 1)]


func _pick_weighted_accessory(rng: RandomNumberGenerator) -> String:
	var all_acc: Array[String] = ItemDB.get_all_accessories()
	if all_acc.is_empty():
		return ""
	var total_w: float = 0.0
	var weights: Array[float] = []
	for aid in all_acc:
		# Smart duplicate protection: already-discovered accessories get 0.3x weight!
		var w: float = 0.30 if GameState.discovered_items.has(aid) else 1.0
		weights.append(w)
		total_w += w
	var roll: float = rng.randf() * total_w
	var acc: float = 0.0
	for i in range(all_acc.size()):
		acc += weights[i]
		if roll <= acc:
			return all_acc[i]
	return all_acc[all_acc.size() - 1]


func _roll_container_loot(rng: RandomNumberGenerator, cat: String, d_tier: int, luck: float) -> Array[String]:
	var out: Array[String] = []
	var min_t: int = 1 if d_tier == 1 else (2 if d_tier == 2 else 3)
	var max_t: int = 2 if d_tier == 1 else (4 if d_tier == 2 else 6)

	# Keep the existing world seed sequence for chest positions, collectibles and enemies.
	# Premium gear availability uses its own roll so future tuning preserves those layouts.
	var availability := RandomNumberGenerator.new()
	availability.seed = rng.state ^ 0x246ce71
	if cat == "normal":
		if d_tier == 1:
			out = [
				["@local", "@local", "item_torch"][rng.randi_range(0, 2)],
				["ammo_lead", "item_platform", "pot_heal"][rng.randi_range(0, 2)]
			]
		elif d_tier == 2:
			out = [
				["@local", "@fine", "gift_silk_amber"][rng.randi_range(0, 2)],
				["ammo_silver_ap", "item_bomb", "pot_heal"][rng.randi_range(0, 2)]
			]
		else:
			out = ["@local", ["ammo_silver_ap", "pot_crimson_elixir", "@fine"][rng.randi_range(0, 2)]]
		var gear_roll := rng.randf()
		if gear_roll < 0.22:
			var g_id: String
			if rng.randf() < 0.5:
				g_id = ItemDB.pick_random_weapon_by_tier(rng, min_t, max_t)
			else:
				g_id = _pick_random_from(rng, ItemDB.get_armors_by_tier(min_t, max_t))
			if gear_roll < 0.035 and not g_id.is_empty(): out.append(g_id)
		# Ultra-rare Keystone Accessory (0.25% base!)
		if rng.randf() < 0.0025 * luck:
			var a_id: String = _pick_weighted_accessory(rng)
			if a_id != "": out.append(a_id)
	elif cat == "special":
		out = [
			["ammo_silver_ap", "ammo_abyss_tungsten", "item_bomb"][clampi(d_tier - 1, 0, 2)],
			["pot_heal", "pot_feather", "pot_crimson_elixir"][clampi(d_tier - 1, 0, 2)],
			"gift_blood_wine" if (d_tier >= 2 and rng.randf() < 0.55) else "gift_silk_amber"
		]
		var gear_roll := rng.randf()
		if gear_roll < 0.42:
			var g2: String
			if rng.randf() < 0.5:
				g2 = ItemDB.pick_random_weapon_by_tier(rng, min_t, max_t)
			else:
				g2 = _pick_random_from(rng, ItemDB.get_bags_rigs_by_tier(min_t, max_t))
			if gear_roll < 0.07 and not g2.is_empty(): out.append(g2)
		# Ultra-rare Keystone Accessory (0.75% base!)
		if rng.randf() < 0.0075 * luck:
			var a2: String = _pick_weighted_accessory(rng)
			if a2 != "": out.append(a2)
	elif cat == "high":
		out = ["@fine", "@local", "ammo_silver_ap"]
		var hi_w: String
		if rng.randf() < 0.55:
			hi_w = ItemDB.pick_random_weapon_by_tier(rng, maxi(2, min_t), max_t)
		else:
			hi_w = _pick_random_from(rng, ItemDB.get_armors_by_tier(maxi(2, min_t), max_t))
		if availability.randf() < 0.12 and not hi_w.is_empty(): out.append(hi_w)
		if rng.randf() < (0.28 * float(d_tier) * luck):
			out.append("@fine")
		if d_tier >= 2 and rng.randf() < 0.22 * luck:
			out.append("@prize")
		# Ultra-rare Keystone Accessory (1.8% base!)
		if rng.randf() < 0.018 * luck:
			var a3: String = _pick_weighted_accessory(rng)
			if a3 != "": out.append(a3)
	elif cat in ["locked_safe", "locked_vault"]:
		out = ["@fine", "gift_blood_wine", "ammo_abyss_tungsten"]
		var lk_g: String
		if rng.randf() < 0.5:
			lk_g = ItemDB.pick_random_weapon_by_tier(rng, maxi(3, min_t), mini(6, max_t + 1))
		else:
			lk_g = _pick_random_from(rng, ItemDB.get_armors_by_tier(maxi(3, min_t), mini(6, max_t + 1)))
		if availability.randf() < 0.18 and not lk_g.is_empty(): out.append(lk_g)
		if rng.randf() < (0.30 * float(d_tier) * luck):
			out.append("@prize")
		# Ultra-rare Keystone Accessory (3.5% base!)
		if rng.randf() < 0.035 * luck:
			var a4: String = _pick_weighted_accessory(rng)
			if a4 != "": out.append(a4)
	elif cat == "puzzle_vault":
		out = ["@fine", "gift_blood_wine", "@prize", "ammo_abyss_tungsten"]
		var pz_g: String = ItemDB.pick_random_weapon_by_tier(rng, 4, 6)
		if availability.randf() < 0.24 and not pz_g.is_empty(): out.append(pz_g)
		# Ultra-rare Keystone Accessory (7.5% base!)
		if rng.randf() < 0.075 * luck:
			var a5: String = _pick_weighted_accessory(rng)
			if a5 != "": out.append(a5)
	elif cat == "boss_room":
		var boss_w: String = ItemDB.pick_random_weapon_by_tier(rng, 5, 6)
		var boss_a: String = _pick_random_from(rng, ItemDB.get_armors_by_tier(5, 6))
		out = ["@red", "@local"]
		if availability.randf() < 0.30:
			out.append(boss_w if availability.randf() < 0.55 else boss_a)
		# Ultra-rare Keystone Accessory (7.5% in Red-Card/Boss Chest!)
		if rng.randf() < 0.075 * luck:
			var a6: String = _pick_weighted_accessory(rng)
			if a6 != "": out.append(a6)
	return out


func _register_extraction(id: String, nm: String, pos: Vector2, kind: String, dur: float) -> void:
	var spr := Sprite2D.new()
	var art := "lockpick_hatch" if kind == "free_hatch" else kind
	spr.texture = load("res://assets/sprites/furniture/exit_%s.png" % art)
	spr.hframes = 3
	spr.position = pos + Vector2(0, -32)
	prop_layer.add_child(spr)
	var lamp_tile := tile_world.world_to_tile(pos - Vector2(0, 32))
	# 暗区突围风撤离点标识：统一使用醒目翡翠绿信号烟照明
	var hue := Color(0.28, 0.96, 0.58) if kind == "abyss_altar" else Color(0.32, 0.98, 0.52)
	tile_world.set_fixture_light(lamp_tile, hue)
	extractions.append({"id": id, "name": nm, "pos": pos, "kind": kind, "active": false, "progress": 0.0, "duration": dur, "spr": spr, "lamp_tile": lamp_tile, "hue": hue, "hit_recovery_left": 0.0})


func _trading() -> bool:
	return city!=null and city.convoy!=null and (city.stall.visible or city.convoy.counter.visible)


func _reading_in_danger() -> bool:
	return not pause_modal.visible and (inv_modal.visible or loot_modal.visible or map_overlay.full_map_open or camp_modal.visible or _trading())


func _show_incoming(direction: Vector2) -> void:
	if not _reading_in_danger(): return
	# The item still belongs to the original container. Free B for an immediate exit.
	if TarkovGridView.drag_state.has("pad_grid"): TarkovGridView.cancel_drag_restore()
	_flash_time = 0.68
	_flash_direction = direction
	_field_treasure.dismiss()
	_edge_flash.queue_redraw()


func _draw_incoming() -> void:
	if _flash_time <= 0: return
	var extent := _edge_flash.size
	var direction := _flash_direction if not _flash_direction.is_zero_approx() else Vector2.DOWN
	var horizontal := absf(direction.x) > absf(direction.y)
	var axis := Vector2(signf(direction.x),0) if horizontal else Vector2(0,signf(direction.y))
	var edge := (extent * (Vector2.ONE + axis) * .5).round()
	var tint := Color("#ff7467",minf(1.0,_flash_time*4.0))
	for i in 4:
		var half_size := Vector2(2,40-i*10) if horizontal else Vector2(40-i*10,2)
		_edge_flash.draw_rect(Rect2(edge-axis*(2+4*i)-half_size,half_size*2),tint.darkened(.12*i))
	var key := "B" if UiFeedback.active_pad>=0 else "Esc"
	var origin := edge-axis*34-Vector2(13,8)
	_edge_flash.draw_rect(Rect2(origin,Vector2(26,16)),Color(InventorySkin.INK,tint.a))
	InventorySkin.corners(_edge_flash,Rect2(origin,Vector2(26,16)),tint)
	_edge_flash.draw_string(InventorySkin.FONT,origin+Vector2(0,12),key,HORIZONTAL_ALIGNMENT_CENTER,26,10,tint)


func _on_player_damage_received(_amount: int, _cause: String) -> void:
	_danger_quiet = 1.6
	if _trading():
		city.stall.close_modal()
		city.convoy.counter.close_modal()
	# Only a hit inside the signal can grant return grace. Damage never stalls boarding.
	for ext in extractions:
		if not bool(ext.get("active", false)): continue
		if (player.global_position - Vector2(0,14)).distance_to(ext.pos) > 72.0: continue
		ext["hit_recovery_left"] = EXTRACT_HIT_RECOVERY


## 红卡绝密房（需消耗 1 张绝密红卡门禁开启，内藏必出 T6 大红与高阶饰品！）
func _build_red_card_vault(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	var vw: int = 10
	var vh: int = 6
	_carve_rect(vx - 3, vy + 1, 3, vh - 1, TileWorld.BG_CRIMSON_VELVET)
	for ax in range(vx - 3, vx): tile_world.set_tile(ax, vy + vh - 1, TileWorld.T_MOSS_COBBLE)
	var door_tiles: Array[Vector2i] = []
	for yy in range(vy, vy + vh):
		for xx in range(vx, vx + vw):
			if not tile_world.in_bounds(xx, yy): continue
			tile_world.set_bg(xx, yy, TileWorld.BG_CRIMSON_VELVET)
			var border: bool = (xx == vx or xx == vx + vw - 1 or yy == vy or yy == vy + vh - 1)
			tile_world.set_tile(xx, yy, TileWorld.T_BEDROCK if border else TileWorld.T_EMPTY)
			if xx == vx and yy >= vy + vh - 4 and yy < vy + vh - 1:
				door_tiles.append(Vector2i(xx, yy))
				tile_world.set_tile(xx, yy, TileWorld.T_DUNGEON_BRICK)
	var dpos := Vector2(float(vx * 16), float((vy + vh - 1) * 16))
	_fit_gate(door_tiles, 1)
	red_card_doors.append({"pos": dpos, "door_tiles": door_tiles, "unlocked": false, "lbl": null})
	_spawn_typed_container(rng, Vector2(float((vx + 5) * 16), float((vy + vh - 1) * 16)), "boss_room", 3, false, "始祖密室宝箱")


## 第二类解谜密室：限时打靶水晶密室（8 秒内击中门外 3 枚悬空水晶即可炸开石门！）
func _build_target_puzzle_vault(rng: RandomNumberGenerator, vx: int, vy: int) -> void:
	var vw: int = 10
	var vh: int = 6
	_carve_rect(vx - 8, vy, 8, vh, TileWorld.BG_ASTRAL_WALL)
	for fx in range(vx - 8, vx): tile_world.set_tile(fx, vy + vh - 1, TileWorld.T_MOSS_COBBLE)
	var gate_tiles: Array[Vector2i] = []
	for yy in range(vy, vy + vh):
		for xx in range(vx, vx + vw):
			if not tile_world.in_bounds(xx, yy): continue
			tile_world.set_bg(xx, yy, TileWorld.BG_ASTRAL_WALL)
			var border: bool = (xx == vx or xx == vx + vw - 1 or yy == vy or yy == vy + vh - 1)
			tile_world.set_tile(xx, yy, TileWorld.T_BEDROCK if border else TileWorld.T_EMPTY)
			if xx == vx and yy >= vy + vh - 4 and yy < vy + vh - 1:
				gate_tiles.append(Vector2i(xx, yy))
				tile_world.set_tile(xx, yy, TileWorld.T_DUNGEON_BRICK)
	var hlbl := Label.new()
	hlbl.text = "靶室机关 · 8 秒内击碎 3 枚晶靶开门"
	hlbl.position = Vector2(float((vx - 8) * 16), float((vy + 1) * 16))
	hlbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	prop_layer.add_child(hlbl)

	var tp: Dictionary = {
		"gate_tiles": gate_tiles, "gate_pos": Vector2(float(vx * 16), float((vy + vh - 1) * 16)),
		"solved": false, "timer": 0.0, "hits": 0, "targets": [], "lbl": hlbl
	}
	for i in range(3):
		var tpos := Vector2(float((vx - 7 + i * 2) * 16 + 8), float((vy + 2 + (i % 2)) * 16))
		var cprop: ShootableProp = ShootableProp.spawn_crystal_target(prop_layer, tpos, i, tp)
		cprop.triggered.connect(_on_target_crystal_hit)
		(tp["targets"] as Array).append(cprop)
	_fit_gate(gate_tiles, 3)
	target_puzzles.append(tp)
	_spawn_typed_container(rng, Vector2(float((vx + 5) * 16), float((vy + vh - 1) * 16)), "puzzle_vault", 2, false)


func _on_target_crystal_hit(prop: ShootableProp) -> void:
	var tp: Dictionary = prop.puzzle_ref
	if bool(tp.get("solved", false)): return
	if int(tp["hits"]) == 0:
		tp["timer"] = 8.0
	tp["hits"] = int(tp["hits"]) + 1
	AudioManager.play_sfx("sfx_reveal", -4.0, 0.12)
	if int(tp["hits"]) >= 3:
		tp["solved"] = true
		for gt in tp["gate_tiles"]:
			tile_world.set_tile(gt.x, gt.y, TileWorld.T_EMPTY)
		(tp["lbl"] as Label).text = "机关已解 · 密室石门开启"
		AudioManager.play_sfx("sfx_gate", -6.0, 0.05)
		Fx.play_vfx(self, "collect-burst", tp["gate_pos"] + Vector2(0, -24), 0.55)


func _spawn_explosive_barrel(pos: Vector2) -> void:
	var b: ShootableProp = ShootableProp.spawn_barrel(prop_layer, pos)
	_barrels.append(b)
	b.triggered.connect(func(p: ShootableProp):
		AudioManager.play_sfx("sfx_explosion", -2.0, 0.08)
		Fx.play_vfx(self, "barrel-explosion", p.global_position, 0.55, 0.0, false, false, 16)
		Fx.camera_shake(get_tree(), 5.0, 0.2)
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and (e as Node2D).global_position.distance_to(p.global_position) <= 74.0:
				if not tile_world.can_reach_enemy(p.hit_position(),e): continue
				if e.has_method("take_ballistic_hit"):
					e.call("take_ballistic_hit", 95, 30.0, 4, Vector2(0, -180), true, true)
		tile_world.explode_at(p.global_position, 3.2, 2))


func _on_tile_mined(tx: int, ty: int, tile_id: int, wpos: Vector2) -> void:
	for chest in chests:
		if chest.get("cover", Vector2i(-1, -1)) == Vector2i(tx, ty):
			chest.spr.show()
	var drop_id: String = str(TileWorld.TILE_META.get(tile_id, {}).get("drop", ""))
	if drop_id != "":
		var qty: int = 1
		if drop_id.begins_with("ore_"):
			GameState.record_quest_progress("mine_ores", 1)
			if randf() < float(GameState.get_accessory_modifiers()["double_ore_chance"]):
				qty = 2
		WorldDrop.spawn(entity_layer, tile_world, wpos, drop_id, qty)


func _on_noise_emitted(wpos: Vector2, radius: float) -> void:
	if ecology!=null: ecology.hear(wpos,radius)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("on_noise_heard"):
			e.call("on_noise_heard", wpos, radius)


func _roll_boss_red(kind: String, rng: RandomNumberGenerator, luck: float) -> String:
	var reward: String = BOSS_RED_REWARDS.get(kind, "")
	if reward.is_empty(): return ""
	# CaveEnemy records its discovery after dispatching the kill and its drops.
	if not GameState.discovered_mobs.has(kind) or rng.randf() < BOSS_REPEAT_RED_CHANCE * luck:
		return reward
	return ""


func _register_enemy(node: Node) -> void:
	if node is CaveEnemy and node.kind!="mine_rogue":
		if not node.killed.is_connected(_on_enemy_killed):
			node.killed.connect(_on_enemy_killed)
		if node.is_boss() and not node.boss_event.is_connected(_on_boss_event):
			node.boss_event.connect(_on_boss_event)


var _kill_rng := RandomNumberGenerator.new()


func _on_enemy_killed(kind: String, pos: Vector2) -> void:
	if raid_finished: return
	kills_count += 1
	if _arena != null and kind == _arena.boss_kind:
		_arena.cleared = true
		if kind == "boss_warden":
			_register_extraction("ext_sanctum", "封渊圣所 · 底层深渊传送圣坛",
				_arena.feet(_arena.room_tiles.x - 6), "abyss_altar", 4.5)
	if kind == "boss_warden":
		boss_defeated = true
		Fx.float_text(self, player.global_position, "深渊守坛骑士已讨伐！圣坛传送门解锁！", Color("#fae078"))
	var crng := _kill_rng
	var loot_at := _arena.loot_landing(pos) if _arena != null else pos
	if kind not in CaveEnemy.BOSS_KINDS:
		var depth := _arena.depth if _arena != null else _depth_tier_for_ty(tile_world.world_to_tile(pos).y)
		var drop := _mob_drop(crng.randi_range(0,99999), depth)
		if drop == 0: return
		var bag := GridInventory.new(6, 4)
		if drop == -1:
			bag.stock_loot("item_torch", crng.randi_range(1, 2))
		elif drop == 1:
			bag.stock_loot("ore_copper")
		elif drop <= 4 and crng.randf() < 0.50:
			bag.stock_loot(["ore_iron", "ore_mithril", "ore_gold"][drop-2])
		else:
			var gear_id := ItemDB.pick_random_weapon_by_tier(crng,drop,drop) if crng.randf() < 0.55 else _pick_random_from(crng,ItemDB.get_armors_by_tier(drop,drop))
			var item := ItemInstance.create(gear_id)
			item.roll_gear(drop, crng)
			bag.stock_equipment(item)
		if not bag.items.is_empty():
			_spawn_loot_bag(loot_at,bag,"怪物遗囊")
			if rivals!=null and _arena==null: rivals.mark_salvage(chests.back(),0)
		return
	var depth := _arena.depth if _arena!=null else _depth_tier_for_ty(tile_world.world_to_tile(pos).y)
	var spoils := _boss_spoils(kind,crng,depth,1.0+GameState.get_loot_luck_bonus())
	_spawn_loot_bag(loot_at,spoils,"首领遗匣")


func _boss_spoils(kind: String, crng: RandomNumberGenerator, depth: int, luck: float) -> GridInventory:
	var cinv := GridInventory.new(6,4)
	var repeat := GameState.discovered_mobs.has(kind)
	if kind == "mini_spider_queen":
		cinv.stock_loot("key_dungeon_gold", 1)
		cinv.stock_loot("gift_silk_amber", 2)
		if crng.randf() < 0.10 * luck: cinv.stock_loot(_pick_weighted_accessory(crng), 1)
	elif kind == "mini_fungal_colossus":
		cinv.stock_loot("key_crimson_red", 1)
		cinv.stock_loot("relic_idol", 1)
		if crng.randf() < 0.10 * luck: cinv.stock_loot(_pick_weighted_accessory(crng), 1)
	elif kind == "mini_crimson_duke":
		cinv.stock_loot("key_crimson_red", 1)
		if crng.randf() < 0.12 * luck: cinv.stock_loot(_pick_weighted_accessory(crng), 1)
	elif kind == "boss_warden":
		cinv.stock_loot("relic_abyss_core", 1)
		if crng.randf() < 0.18 * luck: cinv.stock_loot(_pick_weighted_accessory(crng), 1)
	_stock_boss_equipment(cinv,crng,kind,depth)
	var red := _roll_boss_red(kind,crng,luck)
	if not red.is_empty(): cinv.stock_loot(red)
	if repeat:
		var pool: Array = TROPHY_POOLS[kind].duplicate()
		var draws := 3 if kind=="mini_crimson_duke" else (2 if kind=="boss_warden" else 1)
		for draw in draws:
			cinv.stock_loot(pool.pop_at(crng.randi_range(0,pool.size()-1)))
	return cinv


# Single table per 100,000 kills, independent of luck and blood moon.
# -1 = torch, 1 = copper, 2..6 = item quality. No second equipment roll.
static func _mob_drop(roll: int, depth: int) -> int:
	if roll < 1800: return -1
	if roll < 3400: return 1
	if depth < 2: return 0
	var rare := roll - 3400
	var weights := [500, 160, 50, 12, 2] if depth == 2 else [800, 320, 110, 32, 6]
	for i in weights.size():
		rare -= int(weights[i])
		if rare < 0: return i + 2
	return 0


func _stock_enemy_equipment(bag: GridInventory, rng: RandomNumberGenerator, kind: String, pos: Vector2) -> bool:
	if kind not in CaveEnemy.BOSS_KINDS: return false
	var depth := _arena.depth if _arena != null else _depth_tier_for_ty(tile_world.world_to_tile(pos).y)
	return _stock_boss_equipment(bag,rng,kind,depth)


func _stock_boss_equipment(bag: GridInventory, rng: RandomNumberGenerator, kind: String, depth: int) -> bool:
	var boss := kind == "boss_warden"
	var chance := 0.30 if boss else 0.15
	if rng.randf()>=chance: return false
	var low := 4 if boss else maxi(1,depth-1)
	var high := 6 if boss else mini(5,depth+2)
	var gear_id := ItemDB.pick_random_weapon_by_tier(rng,low,high) if rng.randf()<0.55 else _pick_random_from(rng,ItemDB.get_armors_by_tier(low,high))
	var item := ItemInstance.create(gear_id)
	var source := "boss" if boss else "mini"
	item.roll_gear(RaidRoutes.gear_grade(rng,GameState.raid_route,depth,source,GameState.has_raid_modifier("blood_moon")),rng)
	bag.stock_equipment(item)
	return item in bag.items


# Keep both E interactions reachable when someone falls at a chest or a lift.
# Limit displacement to a single step along the same unobstructed ledge.
func _bag_foot(at: Vector2) -> Vector2:
	at.y = tile_world.prop_floor_y(at)
	var best := at
	var clearance := -1.0
	for offset in [0,20,-20,12,-12]:
		var spot := at+Vector2(offset,0)
		if offset!=0:
			if tile_world.prop_floor_y(spot)!=at.y: continue
			if tile_world.first_wall(at-Vector2(0,8),spot-Vector2(0,8))!=TileWorld.NO_WALL: continue
		var gap := 18.0*18.0
		for site in chests:
			gap = minf(gap,spot.distance_squared_to(site.pos))
		for lift in extractions:
			gap = minf(gap,spot.distance_squared_to(lift.pos))
		if gap>=18.0*18.0: return spot
		if gap>clearance:
			best = spot
			clearance = gap
	return best


func _spawn_loot_bag(pos: Vector2, cinv: GridInventory, title: String) -> void:
	var cspr := Sprite2D.new()
	cspr.texture = preload("res://assets/sprites/furniture/field_cache.png")
	cspr.hframes = 3
	cspr.vframes = 2
	cspr.frame_coords = Vector2i(0,int(title == "首领遗匣"))
	if _arena == null and not tile_world.viaduct:
		pos = _bag_foot(pos)
		TileWorld.seat_prop(cspr, 12, 14)
	cspr.position = pos + Vector2(0, -12)
	prop_layer.add_child(cspr)
	chests.append({
		"pos": pos, "cat": "corpse", "tier": 2, "title": title,
		"locked": false, "lock_progress": 0.0, "lock_dur": 0.0,
		"opened": false, "spr": cspr, "lbl": null, "container": cinv,
	})



func _leave_backpack(pos: Vector2) -> void:
	var carrier: ItemInstance = GameState.equip_slots.get("bag")
	var bag := GameState.backpack
	GameState.backpack = GridInventory.new(6, 5)
	if carrier != null:
		GameState.equip_slots.bag = null
		if carrier.insured:
			GameState.vent_carriers.append({"pile":bag,"uid":carrier.uid})
		var span := carrier.get_base_size()
		bag.resize_grid(maxi(bag.cols, mini(span.x, span.y)), bag.rows)
		while not bag.try_place_instance_auto(carrier):
			bag.resize_grid(bag.cols, bag.rows + 1)
	_spawn_loot_bag(pos + Vector2(48, 0), bag, "留下的背包")
	GameState.state_changed.emit()


func _on_item_dropped(inst: ItemInstance) -> void:
	if inst != null and player != null:
		_field_treasure.dropped(inst)
		var drop := WorldDrop.spawn(entity_layer, tile_world, player.global_position + Vector2(player.facing * 14.0, -14.0), inst.def_id, inst.count, inst)
		if drop != null: drop.discarded = not FirstDay.reserved(inst)
		if FirstDay.reserved(inst): _core_drop = drop


# The scene change is deferred. Freeze the old battlefield before building the
# receipt, including the frame in which a stray hit or a treatment can land.
func _seal_raid() -> void:
	raid_finished = true
	player.raid_resolved = true
	player.controls_locked = true
	for entity in entity_layer.get_children():
		entity.set_physics_process(false)


func _on_player_died(cause: String) -> void:
	if raid_finished: return
	_seal_raid()
	_finish_settlement(GameState.fail_raid_death(cause, kills_count, _raid_mined_blocks(), max_depth_m))


func trigger_extraction_success(ext_name: String) -> void:
	if not _rescue_chest.is_empty() and (not _escort or not FirstDay.secured()): return
	if raid_finished: return
	AudioManager.set_low_hp_tension(false)
	_seal_raid()
	_finish_settlement(GameState.complete_raid_extraction(ext_name, kills_count, _raid_mined_blocks(), max_depth_m, _exit_fare_paid, _escort))


func _raid_mined_blocks() -> int:
	return (_mine_world if _arena != null else tile_world).blocks_mined_count


func _finish_settlement(report: Dictionary) -> void:
	if not report.is_empty():
		_return_to_estate()
		return
	get_tree().paused = true
	var retry := AcceptDialog.new()
	retry.process_mode = Node.PROCESS_MODE_ALWAYS
	retry.title = "矿井结算"
	retry.dialog_text = "进度尚未保存。请检查存储空间，然后重试。"
	retry.ok_button_text = "重试保存"
	retry.dialog_hide_on_ok = false
	retry.confirmed.connect(func():
		if GameState.retry_raid_settlement().is_empty(): return
		retry.hide()
		get_tree().paused = false
		_return_to_estate())
	retry.canceled.connect(func(): retry.popup_centered.call_deferred())
	add_child(retry)
	retry.popup_centered()


func _return_to_estate() -> void:
	# Only a committed settlement reaches this point, including a successful save retry.
	AudioManager.set_low_hp_tension(false)
	if GameState.last_raid_report.get("extracted",false):
		AudioManager.play_sfx("sfx_extract_done",-2.5,0.02)
	else:
		AudioManager.play_sfx("sfx_raid_lost",-5.5,0.015)
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.call_deferred("change_scene_to_file", "res://scenes/world/homestead.tscn")


func _on_hud_menu_requested() -> void:
	if raid_finished or _arena_switching or inv_modal.visible or loot_modal.visible or camp_modal.visible or _trading() or map_overlay.full_map_open or pause_modal.visible:
		return
	pause_modal.open_modal(true)
	_sync_locks()


func _sync_locks() -> void:
	var sorting_items := inv_modal.visible or loot_modal.visible or camp_modal.visible or _trading() or (pause_modal != null and pause_modal.visible)
	var reading_map := map_overlay != null and map_overlay.full_map_open
	if sorting_items or reading_map or _arena_switching or pause_modal.visible: _risk_hold.clear()
	if (sorting_items or reading_map or _arena_switching) and not _vent_hold_id.is_empty(): _cancel_vent_hold()
	if map_overlay != null: map_overlay.visible = not sorting_items and _arena == null
	var danger := _danger_quiet > 0 or (_arena != null and not _arena.cleared)
	loot_modal.danger=danger
	if hud != null: hud.set_field_controls_visible(not sorting_items and not reading_map and not _arena_switching,inv_modal.visible,danger)
	if player != null:
		player.controls_locked = sorting_items or reading_map or _arena_switching
	if story_banner != null:
		story_banner.visible = not sorting_items and not reading_map and not _arena_switching
		story_banner.defer_routine(danger
			or (_field_treasure!=null and _field_treasure.visible) or (hud!=null and hud.exit_meter.visible))
	if guide_tracker != null:
		var boarding := hud != null and hud.exit_meter.visible
		guide_tracker.set_suppressed(sorting_items or reading_map or _arena != null or _arena_switching or boarding
			or (danger and not guide_tracker.guiding_exit())
			or (city!=null and city.inside and not guide_tracker.guiding_exit())
			or (not _rescue_chest.is_empty() and not extractions.is_empty() and player!=null
				and player.global_position.distance_to(extractions[0].pos)<=RESCUE_REACH))
		guide_tracker.align_below_status(hud.mine_hint_top())
		hud.stack_mine_hints(guide_tracker.hint_bottom())
	if _arena != null:
		if not _arena.cleared and _field_treasure.visible: _field_treasure.dismiss()
		_arena.combat_hud.visible = not sorting_items and not _arena_switching
	AudioManager.set_menu_muffle(sorting_items or reading_map)


func _process(delta: float) -> void:
	if raid_finished or player == null:
		return
	if tile_world.viaduct:
		var feet := player.global_position
		var col := floori(feet.x / TileWorld.TILE_SIZE)
		# Recovery for exceptional displacements. Normal walking is stopped by the tiles.
		if col < Viaduct.BAYS.front() or col >= Viaduct.BAYS.back() or feet.y > (Viaduct.level(col)+1)*TileWorld.TILE_SIZE:
			var safe_col := clampi(col,Viaduct.BAYS.front()+1,Viaduct.BAYS.back()-2)
			player.switch_battlefield(tile_world,Vector2((safe_col + 0.5)*TileWorld.TILE_SIZE,Viaduct.level(safe_col)*TileWorld.TILE_SIZE-1))
	if _flash_time>0:
		_flash_time = maxf(0,_flash_time-delta) if _reading_in_danger() else 0.0
		_edge_flash.queue_redraw()
	_danger_quiet = maxf(0,_danger_quiet-delta)
	if camp_modal.visible and not _at_camp(): camp_modal.close_modal()
	_sync_locks()
	if _arena_switching: return
	_update_lead_pin()

	if FirstDay.stage() != "rescue": raid_time_left -= delta
	_check_raid_narrative_beats()
	_update_cargo_pulse(delta)
	_update_raid_audio()
	if raid_time_left <= 0.0 and FirstDay.stage() != "rescue":
		_miasma_tick += delta
		if _miasma_tick >= 1.2:
			_miasma_tick = 0.0
			player.take_ballistic_damage(10, 0.0, 6, Vector2.ZERO, "破晓深渊瘴气侵蚀")

	if _arena != null:
		hud.raid_time_left = raid_time_left
		if BOSS_GATES.has(_arena.boss_kind):
			var arena_depth := maxi(1, int(BOSS_GATES[_arena.boss_kind][0].y) - SURFACE_Y)
			hud.raid_depth_m = arena_depth
			hud.raid_depth_tier = _depth_tier_for_ty(arena_depth + SURFACE_Y)
		_update_terraria_cave_lighting()
		_update_extractions_and_prompts(delta)
		ui_overlay.queue_redraw()
		return

	if _rescue_chest.is_empty() and _support_revision != tile_world.terrain_revision:
		_settle_mine_props()

	var cur_depth: int = maxi(0, int((player.global_position.y / 16.0) - float(SURFACE_Y)))
	_set_depth_light(cur_depth)
	if FirstDay.stage() == "done":
		if player.grapple_active: guide_tracker.trigger_hint("hook")
		if _depth_tier_for_ty(cur_depth + SURFACE_Y) == 2: guide_tracker.trigger_hint("second_layer")
	if cur_depth > max_depth_m:
		max_depth_m = cur_depth
		GameState.record_quest_progress("reach_depth", max_depth_m, true)

	# Update Target-Shoot Puzzle timers
	for tp in target_puzzles:
		if not bool(tp["solved"]) and float(tp["timer"]) > 0.0:
			tp["timer"] = float(tp["timer"]) - delta
			if float(tp["timer"]) <= 0.0:
				tp["hits"] = 0
				for cprop in tp["targets"]:
					(cprop as ShootableProp).reset_crystal()

	# Update Pressure-Plate Poison Dart Traps!
	var pfoot: Vector2 = player.global_position
	for dt in dart_traps:
		if float(dt["cd"]) > 0.0:
			dt["cd"] = float(dt["cd"]) - delta
		elif pfoot.distance_to(dt["pos"]) < 24.0:
			dt["cd"] = 3.2
			AudioManager.play_sfx("sfx_crossbow", -5.0, 0.15)
			CombatReadout.pop(self, &"trap", 0, CombatMarks.PAPER, dt["pos"])
			var d_origin: Vector2 = dt["pos"] + Vector2(-float(dt["dir_x"]) * 56.0, -14.0)
			var dart := Projectile.spawn(entity_layer, tile_world, d_origin, Vector2(float(dt["dir_x"]) * 340.0, 0.0),
				14, 70.0, Color("#6ee08a"), false, 0, 0, false, 2, 5.0, 0.0)
			dart.hit_cause = "古墓毒镖机关"
			dart.flight = Projectile.Flight.DART
			dart.poison_seconds = 12.0
	if hud != null:
		hud.raid_time_left = raid_time_left
		var display_depth := cur_depth
		if is_instance_valid(_arena) and BOSS_GATES.has(_arena.boss_kind):
			display_depth = maxi(1, int(BOSS_GATES[_arena.boss_kind][0].y) - SURFACE_Y)
		hud.raid_depth_m = display_depth
		hud.raid_depth_tier = _depth_tier_for_ty(display_depth + SURFACE_Y)

	if city!=null: city.tick()
	if ecology!=null: ecology.tick(delta)
	_update_active_lockpicking(delta)
	_update_terraria_cave_lighting()

	_update_extractions_and_prompts(delta)
	_map_refresh_t += delta
	if _map_refresh_t >= 0.25 and map_overlay != null:
		_map_refresh_t = 0.0
		_refresh_fittings()
		_refresh_survey()

	ui_overlay.queue_redraw()


func _update_terraria_cave_lighting() -> void:
	if tile_world == null or not tile_world.use_terraria_lighting or player == null:
		return
	var chest := player.global_position + Vector2(0, -16)
	if _vista!=null and _arena==null:
		var center := cam.get_screen_center_position().round()
		_vista.set_shader_parameter("center",center)
		_fringe.set_shader_parameter("center",center)
		_fringe.set_shader_parameter("hero",chest.round())
		_fringe.set_shader_parameter("half_view",cam.get_viewport_rect().size/cam.zoom*.5)
	var p_tile: Vector2i = tile_world.world_to_tile(chest)
	var cam_tile: Vector2i = tile_world.world_to_tile(cam.get_screen_center_position()) if cam != null else p_tile
	var h_bonus := GameState.get_helmet_light_bonus()
	# A lens emits forward. Only passive night vision and accessory effects
	# add omnidirectional light.
	var focused := player.rig.headlamp_strength() if player.rig!=null else 0.
	var ambient := maxf(0.,h_bonus-focused) if tile_world.sight!=null else h_bonus
	var p_rgb := Color(.98,.90,.72)*ambient
	if tile_world.sight==null: p_rgb += Color(.25,.26,.31)
	var lens := chest
	var beam_direction := Vector2.RIGHT
	var strength := 0.0
	var torch_tile := TileWorld.NO_WALL
	if player.rig != null:
		var rig := player.rig
		strength = focused
		if strength > 0.0:
			var origin := rig.get_lamp_origin(false)
			if EnemyAttackPattern.clear_segment(tile_world, chest, origin): lens = origin
			beam_direction = rig.headlamp_direction()
		if player.active_slot == 2 and rig.held_spr.is_visible_in_tree() and GameState.count_carried_item("item_torch") > 0:
			var flame := rig.get_lamp_origin(true)
			torch_tile = tile_world.world_to_tile(flame) if EnemyAttackPattern.clear_segment(tile_world, chest, flame) else p_tile
	if tile_world.sight != null:
		if not tile_world.sight.lamp:
			strength = 0
			p_rgb = Color.BLACK
		tile_world.sight.update(tile_world,chest,h_bonus,torch_tile!=TileWorld.NO_WALL)
	tile_world.set_personal_lights(torch_tile, lens, beam_direction, strength)
	if _arena != null: _arena.light_actor()
	tile_world.update_terraria_lighting(cam_tile, p_tile, p_rgb, SURFACE_Y)
	if player.rig != null:
		# Keep both hands above the multiply pass only in the free mine.
		# Arenas and the prologue retain their authored layer order.
		var separate := tile_world.sight!=null
		player.rig.z_index = tile_world._light_sprite.z_index+2 if separate else ARENA_LAYERS.HUNTER_Z
		player.rig.adapt_to_torchlight(tile_world.get_tile_light_rgb(p_tile.x,p_tile.y),separate)
	if atmosphere != null:
		atmosphere.active_biome = _arena.biome if _arena != null else get_biome_at(p_tile.x, p_tile.y)


# Only unsecured finds count. The safe, keychain and dispatched goods survive death.
static func red_exposed() -> bool:
	for grid: GridInventory in [GameState.backpack, GameState.rig_inv]:
		for it in grid.items:
			if it.raid_count <= 0 or not it.searched or it.insured: continue
			var data := ItemDB.get_item(it.def_id)
			if data.get("cat") == "loot" and data.get("rarity", 0) == 6: return true
	return false


func _update_cargo_pulse(delta: float) -> void:
	_cargo_check -= delta
	if _cargo_check <= 0.0:
		_cargo_check = 0.12
		_red_at_risk = red_exposed()
	_pulse_flash = maxf(0.0, _pulse_flash - delta * 3.5)
	if not _red_at_risk or player.controls_locked or (_arena != null and not _arena.cleared):
		_pulse_left = 0.0
		_pulse_flash = 0.0
		return
	_pulse_left -= delta
	if _pulse_left > 0: return
	var intensity := 0.0
	for ext in extractions:
		if ext.active:
			intensity = 0.45 + 0.55 * clampf(ext.progress / ext.duration, 0, 1)
			break
	_pulse_flash = 1.0
	_pulse_left = lerpf(1.18, 0.52, intensity)
	# The existing critical-health mix owns the heartbeat at low life.
	if GameState.hp * 4 >= GameState.get_max_hp():
		AudioManager.play_sfx("sfx_heartbeat", lerpf(-12.0,-6.5,intensity), 0.0, 450, 0.94 + intensity*0.14)


func _update_raid_audio() -> void:
	# Audio remains active when cave lighting is disabled. Arena coordinates
	# are local, so keep the previous depth until we return to the mine.
	var boss := _arena.boss_kind if _arena != null and not _arena.cleared else ""
	if _arena == null:
		for enemy in get_tree().get_nodes_in_group("enemy"):
			if enemy is Node2D and enemy.has_method("is_boss") and enemy.call("is_boss") and enemy.global_position.distance_to(player.global_position) <= 290.0:
				boss = str(enemy.get("kind"))
				break
		# A jump at the boundary should not keep restarting the exploration music.
		var row := tile_world.world_to_tile(player.global_position + Vector2.UP*16).y
		if row >= ABYSS_Y: _deep_score = true
		elif row < ABYSS_Y - 3: _deep_score = false
	if atmosphere != null: atmosphere.boss_tension = float(not boss.is_empty())
	if not boss.is_empty():
		AudioManager.play_bgm(str(BOSS_BGM.get(boss, "bgm_boss")), -7.5, 0.65)
	elif raid_time_left <= 60.0 or _red_at_risk:
		AudioManager.play_bgm("bgm_escape", -10.0, 1.55)
	elif _deep_score or GameState.has_raid_modifier("blood_moon"):
		AudioManager.play_bgm("bgm_raid_deep", -8.5)
	else:
		AudioManager.play_bgm("bgm_raid", -9.0)
	AudioManager.set_low_hp_tension(GameState.hp > 0 and float(GameState.hp) / maxf(1.0, float(GameState.get_max_hp())) < 0.25)


func _update_active_lockpicking(delta: float) -> void:
	if _active_lock_target.is_empty():
		return
	var ppos: Vector2 = player.global_position + Vector2(0, -14)
	var tpos: Vector2 = _active_lock_target["pos"]
	if ppos.distance_to(tpos) > 52.0:
		_active_lock_target.clear()
		Fx.float_text(self, player.global_position, "移动过远，撬锁中断！", Color("#e85d68"))
		return
	var lp_spd: float = 1.0 + float(GameState.get_accessory_modifiers()["lockpick_speed"])
	_active_lock_target["progress"] = float(_active_lock_target["progress"]) + delta * lp_spd
	if float(_active_lock_target["progress"]) >= float(_active_lock_target["dur"]):
		var tkind: String = str(_active_lock_target["kind"])
		var ref: Dictionary = _active_lock_target["ref"]
		_active_lock_target.clear()
		if tkind == "chest":
			ref["locked"] = false
			AudioManager.play_sfx("sfx_unlock", -7.0, 0.04)
			Fx.float_text(self, tpos, "开锁成功！", Color("#6ee08a"))
			_open_container(ref)
		elif tkind == "door":
			ref["unlocked"] = true
			for dt in ref["door_tiles"]:
				tile_world.set_tile(dt.x, dt.y, TileWorld.T_EMPTY)
			var dlbl: Label = ref.get("lbl")
			if is_instance_valid(dlbl): dlbl.text = "密室已开启"
			AudioManager.play_sfx("sfx_gate", -6.0, 0.04)
			Fx.play_vfx(self, "poof", tpos + Vector2(0, -20), 0.45)
			Fx.float_text(self, tpos, "密室铁门已撬开！", Color("#6ee08a"))


func _exit_access(ext: Dictionary, speed_mult: float) -> ExitAccess:
	match ext.kind:
		"paid_cart":
			if GameState.gold < int(ext.fare): return ExitAccess.NEED_FARE
		"no_bag_hatch":
			if _has_pack(): return ExitAccess.LEAVE_PACK
		"power_gate":
			if _power_left <= 0.0: return ExitAccess.NEED_POWER
			if not ext.active and _power_left < float(ext.duration) / _exit_speed(ext, speed_mult):
				return ExitAccess.POWER_EXPIRING
		"abyss_altar":
			if not boss_defeated:
				if GameState.raid_route == "abyss": return ExitAccess.NEED_WARDEN
				if GameState.count_carried_item("relic_abyss_core") == 0: return ExitAccess.NEED_CORE
	return ExitAccess.READY


func _exit_speed(ext: Dictionary, speed_mult: float) -> float:
	return 1.0 if ext.kind in ["paid_cart", "free_hatch"] else speed_mult


func _exit_detail(ext: Dictionary, access: ExitAccess, speed_mult: float) -> String:
	match access:
		ExitAccess.NEED_FARE: return "缺 %s" % GameState.format_money(int(ext.fare) - GameState.gold)
		ExitAccess.LEAVE_PACK: return "须卸背包"
		ExitAccess.NEED_POWER: return "先合总闸"
		ExitAccess.POWER_EXPIRING: return "即将断电"
		ExitAccess.NEED_WARDEN: return "须击败守坛骑士"
		ExitAccess.NEED_CORE: return "献祭或讨伐"
	var seconds := String.num(maxf(0.0, float(ext.duration) - float(ext.progress)) / _exit_speed(ext, speed_mult), 1).trim_suffix(".0") + " 秒"
	if ext.active:
		if ext.hit_recovery_left > 0 and (player.global_position - Vector2(0,14)).distance_to(ext.pos) > 72:
			return Loc.t("返回信号区")
		return "撤离中 · " + seconds
	match ext.kind:
		"free_hatch": return "免费 · " + seconds
		"paid_cart": return GameState.format_money(int(ext.fare)) + " · " + seconds
		"power_gate": return "供电 %d 秒" % ceili(_power_left)
		"abyss_altar":
			if not boss_defeated: return "献晶核 · " + seconds
	return seconds


func _exit_hint(ext: Dictionary) -> String:
	match ext.kind:
		"free_hatch": return "拉闸会引来附近的敌人。"
		"paid_cart": return "票价 %s，发车时扣款。" % GameState.format_money(int(ext.fare))
		"no_bag_hatch": return "背包留在井口，装备袋和安全箱可带出。"
		"power_gate": return "合闸后，90 秒内穿过秘道。"
		"abyss_altar":
			if boss_defeated: return "守坛骑士已倒下，可直接使用圣坛。"
			if GameState.raid_route == "abyss": return "击败本局的守坛骑士即可解封。"
			return "击败守坛骑士，或献一枚封渊晶核。"
	return ""


func _refresh_survey(radius := -1) -> void:
	if _arena != null: return
	var sites: Array[Dictionary] = []
	var extraction_speed := GameState.get_extract_speed_mult()
	var power_gate_id := ""
	for ext in extractions:
		var access := _exit_access(ext, extraction_speed)
		var tile := tile_world.world_to_tile(ext.pos)
		var site := {"id": ext.id, "kind": ext.kind, "name": ext.name, "short_name": EXIT_NAMES[ext.kind],
			"pos": ext.pos, "depth": maxi(0, tile.y - SURFACE_Y), "ready": access == ExitAccess.READY,
			"detail": _exit_detail(ext, access, extraction_speed), "hint": _exit_hint(ext), "via": ""}
		if ext.kind == "power_gate":
			power_gate_id = ext.id
			if access in [ExitAccess.NEED_POWER, ExitAccess.POWER_EXPIRING]: site.via = "power_switch"
		sites.append(site)
	if _power_switch != null:
		sites.append({"id":"power_switch", "kind":"power_switch", "pos":_power_pos, "name":"矿道总电闸",
		"short_name":"总电闸", "route":power_gate_id, "detail":"供电 %d 秒" % ceili(_power_left) if _power_left > 0 else "合闸供电 90 秒"})
	if not underground_camp.is_empty():
		var berth := "本趟货位可用 ×%d" % MineCamp.cargo_remaining() if MineCamp.cargo_remaining()>0 else "本趟货物已寄出"
		sites.append({"id":"mine_camp","kind":"mine_camp","pos":underground_camp.pos,"name":"铜牙索道营地",
			"short_name":"索道营地","detail":berth,"hint":berth + "。可在此补给，撤离请前往出口。"})
	if radius < 0:
		radius = roundi(12.0 * (1.0 + float(GameState.get_accessory_modifiers().fog_radius_bonus)))
	for gate: Dictionary in _boss_gates.values():
		sites.append({"id":gate.id, "kind":"boss_gate", "name":gate.title, "pos":gate.pos,
			"cleared": _arenas.has(gate.id) and _arenas[gate.id].cleared, "opens":gate.opens})
	if city!=null:
		if city.inside:
			if city.convoy.begun and city.convoy.active():
				sites.append({"pos":city.convoy.position,"kind":"passage","name":"灯车行"})
			if city.greetings.has(City.MARKET):
				sites.append({"pos":City.foot(City.MARKET),"kind":"passage","name":"鸦医暗市"})
			for col in [8,389]:
				sites.append({"pos":City.foot(col),"kind":"passage","name":"返回矿道","return_gate":true})
		else:
			sites.append({"pos":city.gate,"kind":"passage","name":"沉钟旧城"})
	map_overlay.reveal_around(tile_world.world_to_tile(player.global_position), sites, chests, radius)


# The same nearest fixture supplies the HUD prompt and the E-key action.
func _consider_interaction(best: Dictionary, from: Vector2, at: Vector2, reach: float, kind: String,
		data: Dictionary = {}, puzzle: Dictionary = {}) -> void:
	var distance := from.distance_squared_to(at)
	if distance >= reach*reach or distance >= float(best.distance): return
	best.merge({"distance":distance,"kind":kind,"data":data,"puzzle":puzzle},true)


func _nearby_interaction(at: Vector2) -> Dictionary:
	var best := {"kind":"","distance":INF}
	if _arena != null:
		for chest in chests:
			if not chest.container.items.is_empty():
				_consider_interaction(best,at,chest.pos-Vector2(0,14),38,"chest",chest)
		if float(best.distance) <= 18.0 * 18.0: return best
		if _arena.cleared:
			_consider_interaction(best,at,_arena.feet(4) - Vector2(0,14),44,"boss_return")
			if _arena.boss_kind != "boss_warden":
				_consider_interaction(best,at,_arena.feet(_arena.room_tiles.x - 4) - Vector2(0,14),44,"boss_return")
			for exit in extractions:
				_consider_interaction(best,at,exit.pos-Vector2(0,14),48,"exit",exit)
		return best
	if city!=null: city.interact(best,at)
	for gate: Dictionary in _boss_gates.values():
		_consider_interaction(best,at,gate.pos - Vector2(0,14),42,"boss_gate",gate)
	if _power_switch != null: _consider_interaction(best,at,_power_pos-Vector2(0,14),32,"power")
	for exit in extractions:
		var reach := RESCUE_REACH if exit.id == "rescue" else 48.0
		_consider_interaction(best,at,exit.pos-Vector2(0,14),reach,"exit",exit)
	if not underground_camp.is_empty():
		_consider_interaction(best,at,underground_camp.pos,42,"camp")
	for door in red_card_doors:
		if not door.unlocked: _consider_interaction(best,at,door.pos,42,"red_door",door)
	for door in locked_doors:
		if not door.unlocked: _consider_interaction(best,at,door.pos,42,"door",door)
	for vault in puzzle_vaults:
		if vault.solved: continue
		for pillar in vault.pillars: _consider_interaction(best,at,pillar.pos,30,"pillar",pillar,vault)
	for chest in chests:
		if chest.cat == "corpse" and chest.container.items.is_empty(): continue
		if MineContainerCatalog.is_concealed(tile_world, chest): continue
		var kind := "cellar" if chest.get("cellar",false) and chest.locked else "chest"
		var hit := Vector2(chest.pos.x,clampf(at.y,chest.pos.y-14,chest.pos.y))
		_consider_interaction(best,at,hit,36,kind,chest)
	for altar in blessing_altars:
		if not altar.used: _consider_interaction(best,at,altar.pos,38,"blessing",altar)
	return best


func _interaction_hint(target: Dictionary, speed_mult: float) -> String:
	var data: Dictionary = target.get("data",{})
	match target.kind:
		"convoy": return "E  灯车行"
		"chute": return "E  暗取货包"
		"night_stall": return "E  鸦医暗市"
		"cellar": return "E  银钥开窖 · 惊动守卫" if GameState.keychain.count_def("key_blood_cellar")>0 else "需要血族酒窖银钥"
		"city": return "E  沉钟旧城"
		"city_back": return "E  返回矿道"
		"cut_bell": return "E  剪断警铃"
		"boss_gate":
			if GameState.day < int(data.opens):
				return "%s · 第 %d 天苏醒" % [data.title, int(data.opens)]
			var prefix := "返回" if _arenas.has(data.id) else "挑战"
			return "E  %s%s" % [prefix, data.title]
		"boss_return": return "E  返回矿道"
		"power": return "E  拉下总电闸 · 秘道开放 90 秒" if _power_left <= 0.0 else "秘道供电中 · %d 秒" % ceili(_power_left)
		"camp": return "E  索道营地"
		"red_door": return "E  消耗 1 枚始祖密室纹章 · 持有 %d" % GameState.count_carried_item("key_crimson_red")
		"door", "chest":
			if target.kind == "chest" and (data.cat == "corpse" or not _rescue_chest.is_empty()):
				if data.container.items.is_empty(): return "已搜空"
				return "E  搜索%s" % data.title
			if target.kind == "chest" and not data.locked: return "E  %s" % data.title if not data.container.items.is_empty() else "E  已搜空"
			var name_tag := "矿道铁门" if target.kind == "door" else str(data.title)
			if GameState.count_any_vault_keys() > 0: return "E  钥匙开启 · " + name_tag
			return "E  撬开%s · 开锁器 %d" % [name_tag,GameState.count_carried_item("item_lockpick")]
		"pillar": return "E  拨动符文柱 · " + str(data.sym)
		"blessing": return "E  献祭 20 生命 · " + str(data.name)
		"exit":
			if not _rescue_chest.is_empty():
				if _carrying_rescue_core(): return "E  打开行囊 · 晶核放进安全箱"
				if not FirstDay.secured():
					if _rescue_chest.container.get_by_uid(FirstDay.core_uid()) != null: return "←  旧测站遗物箱"
					return "捡回封渊晶核"
				return "E  开闸撤离" if _escort else "E  接应薇薇安"
			var access := _exit_access(data,speed_mult)
			if access == ExitAccess.LEAVE_PACK:
				var count := int(GameState.equip_slots.get("bag") != null)
				for item in GameState.backpack.items: count += item.count
				return "E  按住卸包 · 留下 %d 件" % count
			var prefix := "E  " if access == ExitAccess.READY else ""
			return prefix + str(EXIT_NAMES[data.kind]) + " · " + _exit_detail(data,access,speed_mult)
	return ""


func _in_action() -> bool:
	return player._melee_phase != PlayerSide.MeleePhase.NONE or player.roll_timer>0 or player.reload_timer>0 or player._charge_hold_t>0 or player._action_cd>0


func _costly(target: Dictionary) -> bool:
	match target.kind:
		"door","red_door","blessing","cellar": return true
		"chest": return target.data.get("locked",false)
		"exit": return target.data.kind in ["paid_cart","abyss_altar"]
	return false


func _request_interaction(device := -1) -> void:
	if not _risk_hold.is_empty(): return
	var target := _nearby_interaction(player.global_position+Vector2(0,-14))
	if _in_action() and _costly(target):
		_risk_hold = {"device":device,"kind":target.kind,"data":target.data,"elapsed":0.0}
		return
	_try_interact_in_raid(device)


func _advance_risk_hold(target: Dictionary, delta: float) -> bool:
	if _risk_hold.is_empty(): return false
	var device := int(_risk_hold.device)
	var held := Input.is_key_pressed(KEY_E) if device<0 else Input.is_joy_button_pressed(device,JOY_BUTTON_A)
	if not held or player.controls_locked or target.kind!=_risk_hold.kind or not is_same(target.data,_risk_hold.data) or not _costly(target):
		_risk_hold.clear()
		return false
	_risk_hold.elapsed += delta
	if _risk_hold.elapsed < RISK_HOLD: return false
	_risk_hold.clear()
	_try_interact_in_raid(device)
	return true


func _update_extractions_and_prompts(delta: float) -> void:
	var ppos := player.global_position + Vector2(0,-14)
	_exit_interrupt_left = maxf(0.0,_exit_interrupt_left-delta)
	if not _vent_hold_id.is_empty():
		var held := Input.is_key_pressed(KEY_E) if _vent_hold_device < 0 else Input.is_joy_button_pressed(_vent_hold_device,JOY_BUTTON_A)
		_update_vent_hold(delta,ppos,held)
	var speed_mult := GameState.get_extract_speed_mult()
	var powered_seconds := minf(delta,_power_left)
	_power_left = maxf(0.0,_power_left-delta)
	if _arena == null and _power_switch != null:
		_power_switch.frame = 1 if _power_left > 0.0 else 0
	var target := _nearby_interaction(ppos)
	var prompt := ""
	if _advance_risk_hold(target,delta): return
	if not _risk_hold.is_empty() or (_in_action() and _costly(target)):
		var detail := Loc.t(_interaction_hint(target,speed_mult))
		for prefix: String in ["E  ", "E ", "A  ", "A "]:
			if detail.begins_with(prefix):
				detail = detail.trim_prefix(prefix)
				break
		prompt = "E  " + Loc.t("按住确认") + " · " + detail
	elif not _in_action():
		prompt = _interaction_hint(target,speed_mult)
	hud.journal_in_reach = not prompt.is_empty() and target.kind in ["chest","boss_gate"] and target.data.pos == hud.journal_site
	if _exit_interrupt_left > 0.0: prompt = _exit_interrupt
	if not _active_lock_target.is_empty():
		prompt = "开锁中 · %.1f 秒" % maxf(0.0,float(_active_lock_target.dur)-float(_active_lock_target.progress))

	# 5. Update Fixed Extractions
	_extract_smoke_cd = maxf(0.0, _extract_smoke_cd - delta)
	var boarding := {}
	var returning := false
	for ext in extractions:
		var fitting: Sprite2D = ext["spr"]
		var stage := (2 if float(ext.progress) >= float(ext.duration) * 0.65 else 1) if ext.active else 0
		if ext.kind == "power_gate" and _power_left > 0: stage = 2
		if fitting.frame != stage:
			fitting.frame = stage
			var hue: Color = ext.hue
			tile_world.set_fixture_light(ext.lamp_tile, hue * (1.0 + stage * 0.24))
		var epos: Vector2 = ext["pos"]
		var d: float = ppos.distance_to(epos)
		if not ext.active and d <= 175.0 and _extract_smoke_cd <= 0.0:
			_extract_smoke_cd = 2.8
			AudioManager.play_sfx_at("sfx_extract_smoke", epos, -11.5, 0.08, 220.0)
		var kind: String = str(ext["kind"])
		if ext.active:
			ext.hit_recovery_left = maxf(0.0,float(ext.get("hit_recovery_left",0.0)) - delta)
			var speed := _exit_speed(ext,speed_mult)
			var elapsed := powered_seconds if kind == "power_gate" else delta
			var progress := float(ext.progress) + elapsed * speed
			var finished := progress >= float(ext.duration) or is_equal_approx(progress,float(ext.duration))
			var access := _exit_access(ext,speed_mult)
			var outside := d > (RESCUE_REACH if ext.id == "rescue" else 72.0)
			returning = outside and ext.hit_recovery_left > 0.0 and d <= EXTRACT_HIT_GRACE_RADIUS
			var crossed_at_cutoff := not outside and access == ExitAccess.NEED_POWER and finished
			var cargo_missing := not _rescue_chest.is_empty() and not FirstDay.secured()
			if cargo_missing or (outside and not returning) or (access != ExitAccess.READY and not crossed_at_cutoff):
				ext.active = false
				ext.progress = 0.0
				ext.hit_recovery_left = 0.0
				AudioManager.play_sfx("sfx_extract_break", -5.0, 0.015, 350)
				if cargo_missing: continue
				var why := "离开撤离范围" if outside and not returning else ("秘道断电" if kind == "power_gate" else _exit_detail(ext,access,speed_mult))
				_exit_interrupt = "撤离中断 · " + why
				_exit_interrupt_left = 1.8
				prompt = _exit_interrupt
				continue
			boarding = ext
			if returning: continue
			ext.progress = progress
			var rem_t := maxf(0.0, ext.duration - ext.progress) / speed
			var rem_sec := int(ceilf(rem_t))
			if rem_sec > 0 and rem_sec <= 3 and rem_sec != _extract_last_sec:
				_extract_last_sec = rem_sec
				var at_east_gate := str(ext.id) == "rescue" and _escort
				AudioManager.play_sfx("sfx_east_gate" if at_east_gate else "sfx_extract_tick", -5.5, 0.0 if at_east_gate else 0.02, 220, 1.0 + float(3 - rem_sec) * 0.08)
			if finished:
				if hud != null: hud.exit_meter.hide()
				if kind == "paid_cart":
					_exit_fare_paid = int(ext.fare)
					EstateBusiness.ledger(-_exit_fare_paid,"矿车票",false)
					GameState.add_gold(-_exit_fare_paid)
				elif kind == "abyss_altar" and not boss_defeated:
					GameState.consume_carried_item("relic_abyss_core", 1)
				trigger_extraction_success(str(ext.name))
				return
	if boarding.is_empty(): _extract_last_sec = -1

	if hud != null:
		if boarding.is_empty() or player.controls_locked:
			hud.exit_meter.hide()
		else:
			hud.exit_meter.track(boarding,boarding.pos-ppos,_exit_speed(boarding,speed_mult),returning,_red_at_risk,_pulse_flash)
		hud.context_prompt = "" if player.controls_locked or not boarding.is_empty() else UiFeedback.interaction_hint(prompt)
		hud.context_bag = not hud.context_prompt.is_empty() and "按住卸包" in prompt
		hud.context_hold = _vent_hold_elapsed / LEAVE_PACK_HOLD if hud.context_bag else float(_risk_hold.get("elapsed",0))/RISK_HOLD

	if not _rescue_chest.is_empty():
		_update_rescue_target()
	elif _arena == null and guide_tracker != null and guide_tracker.guiding_exit():
		var has_loot := _has_extraction_cargo()
		guide_tracker.show_mine_cargo(has_loot)
		var nearest := INF
		var ready_exit: Dictionary = {}
		if has_loot:
			for ext in extractions:
				if _exit_access(ext, speed_mult) != ExitAccess.READY: continue
				var distance := ppos.distance_squared_to(ext.pos)
				if distance < nearest:
					nearest = distance
					ready_exit = ext
		if not has_loot and FirstDay.stage()=="done" and GameState.raid_route=="shallow" \
				and not _first_cache.is_empty() and not _first_cache.opened:
			guide_tracker.point_to(_first_cache.pos,"搜刮")
		elif ready_exit.is_empty():
			guide_tracker.clear_world_target()
		elif FirstDay.stage()=="done":
			guide_tracker.point_to(ready_exit.pos,EXIT_NAMES[ready_exit.kind])
		else:
			guide_tracker.set_world_target(ready_exit.pos.x, EXIT_NAMES[ready_exit.kind])

	if ui_overlay != null:
		ui_overlay.queue_redraw()


func _has_pack() -> bool:
	return GameState.equip_slots.get("bag") != null or not GameState.backpack.items.is_empty()


func _draw_world_overlays() -> void:
	var t_now := float(Time.get_ticks_msec()) * 0.001
	if _pulse_flash > 0.0:
		var center := player.global_position.round() + Vector2(0, -45)
		var light := Color("#ff4964")
		light.a = _pulse_flash
		for side in [-1,1]:
			for step in 3:
				var at := center + Vector2(side * (6+step*2+roundi((1-_pulse_flash)*4)),0)
				ui_overlay.draw_rect(Rect2(at-Vector2(1,3-step),Vector2(2,6-2*step)),light)
		ui_overlay.draw_rect(Rect2(center-Vector2(2,4),Vector2(4,8)),light)
		ui_overlay.draw_rect(Rect2(center-Vector2(4,2),Vector2(8,4)),light)
		ui_overlay.draw_rect(Rect2(center-Vector2(1,2),Vector2(2,3)),Color(1,.94,.75,_pulse_flash))
	var cam_cx := cam.get_screen_center_position().x if cam != null else 0.0
	for ext in extractions:
		var epos: Vector2 = ext["pos"]
		# 暗区突围风：撤离点升腾荧光绿信号烟雾（带像素风信号弹底光与随风飘散的绿烟柱）
		if tile_world.sight!=null and not ext.active and not tile_world.sight.sees(tile_world,epos-Vector2(0,20),5.0): continue
		if absf(epos.x - cam_cx) < 520.0:
			var flare_pos := epos + Vector2(0.0, -6.0)
			var pulse := 0.78 + 0.22 * sin(t_now * 7.5 + epos.x * 0.03)
			# 信号罐与地面荧光绿核心
			ui_overlay.draw_rect(Rect2(flare_pos + Vector2(-3.0, -2.0), Vector2(6.0, 4.0)), Color("#1d3326"))
			ui_overlay.draw_circle(flare_pos + Vector2(0.0, -3.0), 4.0 * pulse, Color(0.42, 1.0, 0.58, 0.78))
			ui_overlay.draw_circle(flare_pos + Vector2(0.0, -3.0), 9.0 * pulse, Color(0.20, 0.90, 0.45, 0.24))
			# 14 团连续升腾的像素风绿烟团
			for i in range(14):
				var frac := fmod(t_now * 0.42 + float(i) / 14.0 + epos.x * 0.0017, 1.0)
				var rise := frac * 94.0
				var sway := sin(t_now * 2.1 + frac * 5.2 + float(i) * 0.9) * (3.0 + frac * 11.0)
				var p_pos := flare_pos + Vector2(sway, -6.0 - rise)
				var rad := 3.5 + frac * 9.5
				var fade := smoothstep(0.0, 0.14, frac) * (1.0 - smoothstep(0.55, 1.0, frac))
				# Thin only the portion crossing the player's body at the exit.
				if is_instance_valid(player):
					fade *= lerpf(0.18,1.0,smoothstep(14.0,42.0,p_pos.distance_to(player.global_position-Vector2(0,16))))
				var smoke_col := Color(0.28, 0.95, 0.52, fade * 0.48).lerp(Color(0.12, 0.58, 0.34, fade * 0.32), frac)
				ui_overlay.draw_circle(p_pos, rad, smoke_col)
				if i % 2 == 0:
					ui_overlay.draw_circle(p_pos + Vector2(-1.5, -1.0), rad * 0.52, Color(0.55, 1.0, 0.72, fade * 0.24))

	if not _active_lock_target.is_empty():
		var lpos: Vector2 = _active_lock_target["pos"] + Vector2(-20, -36)
		var lr: float = clampf(float(_active_lock_target["progress"]) / maxf(0.1, float(_active_lock_target["dur"])), 0.0, 1.0)
		ui_overlay.draw_rect(Rect2(lpos, Vector2(40, 5)), Color("#100c16"))
		ui_overlay.draw_rect(Rect2(lpos + Vector2(1, 1), Vector2(38.0 * lr, 3)), Color("#fae078"))

	if player != null and GameState.has_chest_sonar_blessing():
		var ppos: Vector2 = player.global_position
		for ch in chests:
			var cinv: GridInventory = ch["container"]
			if cinv.items.is_empty(): continue
			var cpos: Vector2 = ch["pos"] + Vector2(0, -16)
			if ppos.distance_to(cpos) <= 240.0:
				ui_overlay.draw_arc(cpos, 11.0, 0.0, TAU, 16, Color(0.98, 0.88, 0.47, 0.65), 1.5)


func _unhandled_input(event: InputEvent) -> void:
	if _arena_switching:
		get_viewport().set_input_as_handled()
		return
	if raid_finished or inv_modal.visible or loot_modal.visible or camp_modal.visible or _trading() or (pause_modal != null and pause_modal.visible):
		return
	var switch_light: bool = (event is InputEventKey and event.keycode==KEY_L and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_RIGHT_STICK and event.pressed)
	if switch_light and not map_overlay.full_map_open and tile_world.sight != null:
		tile_world.sight.lamp = not tile_world.sight.lamp
		AudioManager.play_sfx("sfx_fit",-9,0.02,100,1.1 if tile_world.sight.lamp else .75)
		_update_terraria_cave_lighting()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START and not map_overlay.full_map_open:
			_on_hud_menu_requested()
			get_viewport().set_input_as_handled()
		elif not map_overlay.full_map_open and event.button_index == JOY_BUTTON_A:
			_request_interaction(event.device)
			get_viewport().set_input_as_handled()
		elif not map_overlay.full_map_open and event.button_index == JOY_BUTTON_Y:
			inv_modal.open_modal(false)
			_sync_locks()
			get_viewport().set_input_as_handled()
		elif _arena == null and (event.button_index == JOY_BUTTON_BACK or (map_overlay.full_map_open and event.is_action_pressed("ui_cancel"))):
			if not map_overlay.full_map_open: _refresh_survey()
			map_overlay.toggle_full_map()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M and _arena == null:
			if not map_overlay.full_map_open: _refresh_survey()
			map_overlay.toggle_full_map()
			var vp1: Viewport = get_viewport()
			if vp1 != null: vp1.set_input_as_handled()
		elif event.keycode == KEY_K and not map_overlay.full_map_open:
			pause_modal.open_moves(true)
			_sync_locks()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if map_overlay.full_map_open:
				map_overlay.toggle_full_map()
			else:
				pause_modal.open_modal(true)
				_sync_locks()
			var vp2: Viewport = get_viewport()
			if vp2 != null: vp2.set_input_as_handled()
		elif event.keycode in [KEY_TAB, KEY_I] and not map_overlay.full_map_open:
			inv_modal.open_modal(false)
			_sync_locks()
			var vp3: Viewport = get_viewport()
			if vp3 != null: vp3.set_input_as_handled()
		elif event.keycode == KEY_E and not map_overlay.full_map_open:
			var vp4: Viewport = get_viewport()
			if vp4 != null: vp4.set_input_as_handled()
			_request_interaction()


func pull_puzzle_pillar(pv: Dictionary, pillar_idx: int) -> bool:
	if bool(pv["solved"]): return true
	var ord: Array = pv["order"]
	var prog: int = int(pv["progress"])
	var pil: Dictionary = pv["pillars"][pillar_idx]
	if int(ord[prog]) == pillar_idx:
		pil["lit"] = true
		(pil["spr"] as Sprite2D).frame_coords = Vector2i(pillar_idx, 1)
		(pil["lbl"] as Label).add_theme_color_override("font_color", Color("#8ce6eb"))
		pv["progress"] = prog + 1
		AudioManager.play_sfx("sfx_reveal", -4.0, 0.1)
		Fx.play_vfx(self, "hex-sigil", pil["pos"] + Vector2(0, -16), 0.35)
		if int(pv["progress"]) >= 3:
			pv["solved"] = true
			for gt in pv["gate_tiles"]:
				tile_world.set_tile(gt.x, gt.y, TileWorld.T_EMPTY)
			(pv["hint_lbl"] as Label).text = "符文已合 · 密室石门开启"
			AudioManager.play_sfx("sfx_gate", -6.0, 0.05)
			Fx.play_vfx(self, "collect-burst", pv["gate_pos"] + Vector2(0, -24), 0.55)
			Fx.float_text(self, pv["gate_pos"], "机关已解 · 密室开启", Color("#fae078"))
		return true
	else:
		# Wrong sequence -> reset pillars + emit subtle noise
		pv["progress"] = 0
		for p2 in pv["pillars"]:
			p2["lit"] = false
			(p2["spr"] as Sprite2D).frame_coords = Vector2i(int(p2["idx"]), 0)
			(p2["lbl"] as Label).add_theme_color_override("font_color", Color("#ded5d8"))
		AudioManager.play_sfx("sfx_reject", -7.0, 0.06)
		Fx.float_text(self, pil["pos"], "顺序错误，符文已重置！", Color("#e85d68"))
		_on_noise_emitted(pil["pos"], 110.0)
		return false


func _open_container(chest: Dictionary) -> void:
	if city!=null and city.inside and chest.get("guarded",false):
		city.violation()
	var first_open: bool = not bool(chest.opened)
	if first_open:
		chest.opened = true
		GameState.record_quest_progress("open_containers", 1)
		GameState.Journal.opened(int(chest.get("profile",-1)))
		if str(chest.cat) in ["special", "high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"] and story_banner != null:
			var tc: Vector2i = tile_world.world_to_tile(chest.pos)
			var note: Dictionary = NarrativeDB.pick_undiscovered_lore(get_biome_at(tc.x, tc.y))
			if not note.is_empty():
				GameState.discovered_lore[str(note["id"])] = true
				map_overlay.record_note("残页 · %s" % str(note.title),str(note.text),Color("#d8cbd4"))
	var profile := int(chest.get("profile", -1))
	var feature: Array = MineContainerCatalog.PROFILES[profile] if profile >= 0 else []
	_on_noise_emitted(chest.pos, float(feature[4]) if not feature.is_empty() else 85.0)
	_open_chest = chest
	_update_chest_lid(true)
	player.rig.set_search_pose(true, chest.pos)
	var contents: GridInventory = chest.container
	# 新手首箱福利：全档打开的第一个箱子必出 1 件小于 2×2 安全箱的传世金色珍宝（1×2 封渊晶核）
	if chest.cat not in ["corpse","boss_room"] and FirstDay.stage().is_empty() and not GameState.has_guide_hint("first_chest_gold"):
		var has_small_gold := false
		for it in contents.items:
			var def: Dictionary = ItemDB.get_item(it.def_id)
			var sz := it.get_size()
			if int(def.get("rarity", 1)) >= 5 and sz.x <= 2 and sz.y <= 2:
				has_small_gold = true
				break
		if not has_small_gold:
			var gold_inst := ItemInstance.create("relic_abyss_core", 1, false, false)
			gold_inst.raid_count = 1
			if not contents.try_place_instance_auto(gold_inst):
				# Old first chests may be full or fragmented. Keep every physical item.
				contents.resize_grid(contents.cols,contents.rows+gold_inst.get_size().y)
				has_small_gold = contents.try_place_instance_auto(gold_inst)
			else: has_small_gold = true
		if has_small_gold: GameState.mark_guide_hint("first_chest_gold")
	contents.changed.connect(_on_chest_contents_changed)
	var icon := MineContainerCatalog.icon(profile) if profile >= 0 else null
	if chest.cat == "corpse":
		icon = AtlasTexture.new()
		icon.atlas = chest.spr.texture
		icon.region = Rect2(0,chest.spr.frame_coords.y*28,36,28)
	if chest.spr.texture == ROSE_COFFER:
		icon = AtlasTexture.new()
		icon.atlas = ROSE_COFFER
		icon.region = Rect2(0,0,ROSE_COFFER.get_height(),ROSE_COFFER.get_height())
	loot_modal.open_container(contents, str(chest.title), CHEST_KINDS.find(chest.cat), icon)
	_sync_locks()


func _update_chest_lid(is_open: bool) -> void:
	if _open_chest.is_empty(): return
	_set_lid(_open_chest,is_open)


func _set_lid(site: Dictionary, is_open: bool) -> void:
	var sprite: Sprite2D = site.spr
	var inventory: GridInventory = site.container
	var row := 2 if inventory.items.is_empty() else int(is_open)
	var profile := int(site.get("profile", -1))
	if site.cat == "corpse":
		sprite.frame_coords = Vector2i(row,sprite.frame_coords.y)
		return
	if sprite.texture == ROSE_COFFER:
		sprite.frame = row
		return
	sprite.frame_coords = MineContainerCatalog.frame(profile, row) if profile >= 0 else Vector2i(sprite.frame_coords.x, row)


func _on_chest_contents_changed() -> void:
	_update_chest_lid(true)


func _on_loot_closed() -> void:
	if not _open_chest.is_empty():
		var contents: GridInventory = _open_chest.container
		if contents.changed.is_connected(_on_chest_contents_changed): contents.changed.disconnect(_on_chest_contents_changed)
	player.rig.set_search_pose(false)
	_update_chest_lid(false)
	_open_chest = {}
	_sync_locks()
	if guide_tracker != null and _rescue_chest.is_empty() and _has_extraction_cargo():
		if FirstDay.stage().is_empty(): guide_tracker.trigger_hint("mine_extract")


func _has_extraction_cargo() -> bool:
	if not GameState.raid_shipment.is_empty(): return true
	for grid: GridInventory in [GameState.backpack, GameState.rig_inv, GameState.safe_box, GameState.keychain]:
		if grid.items.any(func(item: ItemInstance): return item.raid_count > 0): return true
	return false


func _cancel_vent_hold() -> void:
	_vent_hold_id = ""
	_vent_hold_elapsed = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: _cancel_vent_hold()


func _update_vent_hold(delta: float, at: Vector2, held: bool) -> void:
	var target := _nearby_interaction(at)
	if not held or player.controls_locked or player.roll_timer > 0 or player.reload_timer > 0 \
			or player._melee_phase != PlayerSide.MeleePhase.NONE or target.kind != "exit" \
			or target.data.id != _vent_hold_id or not _has_pack():
		_cancel_vent_hold()
		return
	_vent_hold_elapsed += delta
	if _vent_hold_elapsed < LEAVE_PACK_HOLD: return
	_cancel_vent_hold()
	_leave_backpack(target.data.pos)
	AudioManager.play_sfx("sfx_rummage")


func _try_interact_in_raid(device := -1) -> void:
	if raid_finished or _arena_switching or not _active_lock_target.is_empty(): return
	var target := _nearby_interaction(player.global_position + Vector2(0,-14))
	var data: Dictionary = target.get("data",{})
	match target.kind:
		"city","city_back": city.cross()
		"cut_bell": city.cut()
		"cellar": city.unlock()
		"convoy":
			city.convoy.counter.open_modal()
			_sync_locks()
		"chute": city.convoy.divert()
		"night_stall":
			city.stall.open_modal()
			_sync_locks()
		"boss_gate":
			if GameState.day >= int(data.opens):
				_switch_boss_space.call_deferred(data)
			else:
				AudioManager.play_sfx("sfx_reject", -8.0, 0.04)
		"boss_return":
			_switch_boss_space.call_deferred()
		"power":
			if _power_left <= 0.0:
				_power_left = 90.0
				AudioManager.play_sfx("sfx_fit", -6)
				story_banner.show_line("", "秘道供电 · 90 秒", "#a8d4ff", 2.2, "", true)
			return
		"camp":
			use_underground_camp()
		"red_door":
			var rd := data
			if GameState.consume_carried_item("key_crimson_red", 1) <= 0:
				Fx.float_text(self, rd["pos"], "需要始祖密室纹章", ItemDB.get_item_color("key_crimson_red"))
				return
			rd["unlocked"] = true
			for dt in rd["door_tiles"]: tile_world.set_tile(dt.x, dt.y, TileWorld.T_EMPTY)
			var rdlbl: Variant = rd.get("lbl")
			if rdlbl != null and is_instance_valid(rdlbl): (rdlbl as Label).text = "始祖密室已开启"
			AudioManager.play_sfx("sfx_reveal_high", -2.0, 0.05)
			Fx.play_vfx(self, "collect-burst", rd["pos"] + Vector2(0, -20), 0.55)
			return
		"door":
			var ld := data
			var used_k: String = GameState.consume_any_vault_key()
			if used_k != "":
				ld["unlocked"] = true
				for dt in ld["door_tiles"]: tile_world.set_tile(dt.x, dt.y, TileWorld.T_EMPTY)
				var knm: String = str(ItemDB.get_item(used_k).get("name", "密室钥匙"))
				var ldlbl: Variant = ld.get("lbl")
				if ldlbl != null and is_instance_valid(ldlbl): (ldlbl as Label).text = "已用%s开门" % knm
				Fx.float_text(self, ld["pos"], "用%s打开了密室" % knm, Color("#fae078"))
				AudioManager.play_sfx("sfx_gate", -6.0, 0.05)
				return
			if GameState.consume_carried_item("item_lockpick", 1) <= 0:
				Fx.float_text(self, ld["pos"], "需钥匙或开锁器（也可用炸药、铁镐破墙）", Color("#e85d68"))
				return
			AudioManager.play_sfx("sfx_rummage", -5.0, 0.1)
			_active_lock_target = {"kind": "door", "ref": ld, "pos": ld["pos"], "progress": 0.0, "dur": 2.0}
			return
		"pillar":
			pull_puzzle_pillar(target.puzzle,int(data.idx))
		"chest":
			var ch := data
			if bool(ch["locked"]):
				var used_ck: String = GameState.consume_any_vault_key()
				if used_ck != "":
					ch["locked"] = false
					var cknm: String = str(ItemDB.get_item(used_ck).get("name", "密室钥匙"))
					Fx.float_text(self, ch["pos"], "已用【%s】开箱" % cknm, Color("#fae078"))
					AudioManager.play_sfx("sfx_unlock", -7.0, 0.05)
				elif GameState.consume_carried_item("item_lockpick", 1) <= 0:
					Fx.float_text(self, ch["pos"], "上锁保险箱！需要钥匙或 1 把开锁器具", Color("#e85d68"))
					return
				else:
					AudioManager.play_sfx("sfx_rummage", -5.0, 0.1)
					_active_lock_target = {"kind": "chest", "ref": ch, "pos": ch["pos"], "progress": 0.0, "dur": float(ch["lock_dur"])}
					return
			_open_container(ch)
			return
		"blessing":
			var alt := data
			if GameState.hp <= 22:
				Fx.float_text(self, alt["pos"], "生命不足，无法献祭！", Color("#e85d68"))
				return
			alt["used"] = true
			GameState.hp -= 20
			var bid: String = str(alt["buff_id"])
			if bid == "pen": GameState.raid_run_buffs["pen_bonus"] = int(GameState.raid_run_buffs.get("pen_bonus", 0)) + 1
			elif bid == "mine": GameState.raid_run_buffs["mine_bonus"] = float(GameState.raid_run_buffs.get("mine_bonus", 0.0)) + 0.35
			elif bid == "speed": GameState.raid_run_buffs["speed_bonus"] = float(GameState.raid_run_buffs.get("speed_bonus", 0.0)) + 0.18
			elif bid == "supply":
				GameState.hp = GameState.get_max_hp()
				var remaining := GameState.rig_inv.add_item_auto("ammo_silver_ap", 15,false,true,true)
				remaining = GameState.backpack.add_item_auto("ammo_silver_ap", remaining,false,true,true)
				if remaining > 0: WorldDrop.spawn(entity_layer, tile_world, alt.pos, "ammo_silver_ap", remaining)
			AudioManager.play_sfx("sfx_arcane", -4.0, 0.08)
			Fx.play_vfx(self, "hex-sigil", alt["pos"] + Vector2(0, -16), 0.45)
			Fx.float_text(self, alt["pos"], "获得 %s" % str(alt["name"]), Color("#cfa8f5"))
			var s: Sprite2D = alt["spr"]
			if is_instance_valid(s): s.modulate = Color(0.45, 0.45, 0.5, 0.7)
			return
		"exit":
			if not _rescue_chest.is_empty():
				if not FirstDay.secured():
					if _carrying_rescue_core():
						inv_modal.open_modal(false)
						_sync_locks()
					else:
						_update_rescue_target()
						story_banner.show_line("薇薇安","先拿上晶核再走，可别白跑这一趟。","#eda2b3",2.0,"",true)
					return
				if not _escort:
					_escort = true
					_vivian.frame = 5
					story_banner.show_line("薇薇安","你真来了……这闸我实在拉不动了，搭把手。","#eda2b3",2.5,"",true)
					return
			var ext := data
			for other in extractions:
				if other.active: return
			var kind: String = str(ext["kind"])
			var access := _exit_access(ext, GameState.get_extract_speed_mult())
			if access == ExitAccess.LEAVE_PACK:
				_vent_hold_id = ext.id
				_vent_hold_device = device
				_vent_hold_elapsed = 0.0
				return
			if access != ExitAccess.READY: return
			_exit_interrupt_left = 0.0
			if kind == "free_hatch":
				_on_noise_emitted(ext.pos, 360.0)
			elif kind in ["paid_cart","power_gate"] and _arena == null:
				# Machinery draws nearby survivors, never a new wave or a loot-aware ambush.
				for enemy in get_tree().get_nodes_in_group("enemy"):
					if not enemy is CaveEnemy or enemy.hp <= 0 or enemy.is_boss(): continue
					var origin: Vector2 = ext.pos - Vector2(0,14)
					if enemy.global_position.distance_to(origin)>224: continue
					if tile_world.first_wall(origin,enemy.global_position-Vector2(0,14))==TileWorld.NO_WALL:
						enemy.on_noise_heard(origin,224.0)
			ext["active"] = true
			ext["progress"] = 0.0
			ext["hit_recovery_left"] = 0.0
			AudioManager.play_sfx("sfx_gate", -5.0, 0.05)
			Fx.play_vfx(self, "hunter-lift", ext["pos"] + Vector2(0, -24), 0.45)
			if GameState.has_partner_active("celine"):
				map_overlay.record_note("赛琳 · 提灯引路","闸门开了，别慌，我提着灯在门后等你。",Color("#a8d4ff"))
			return


func _show_raid_intro_banner() -> void:
	if story_banner == null:
		return
	var mod_names: PackedStringArray = PackedStringArray()
	for m in GameState.current_raid_modifiers:
		mod_names.append(str((m as Dictionary).get("name", "")))
	var mod_txt: String = ("今夜矿渊异象：%s。" % " / ".join(mod_names)) if not mod_names.is_empty() else "今夜矿渊格外安静。"
	map_overlay.record_note("第 %d 夜 · %s" % [GameState.day,RaidRoutes.ROUTES[GameState.raid_route].name],mod_txt + "\n" + "距破晓瘴气倒灌 %d:%02d" % [int(_night_duration()) / 60, int(_night_duration()) % 60],InventorySkin.GOLD)
	var pid: String = GameState.active_partner_id
	var gdef: Dictionary = ItemDB.get_girl(pid)
	if not gdef.is_empty():
		map_overlay.record_note("%s · 契约低语" % gdef.name,NarrativeDB.get_girl_line(pid,"raid_deploy"),Color(NarrativeDB.get_girl_color(pid)))


func _on_boss_event(boss_kind: String, stage: String) -> void:
	if story_banner == null:
		return
	var bdata: Dictionary = NarrativeDB.get_boss_data(boss_kind)
	if bdata.is_empty():
		return
	var line: String = str(bdata.get(stage, ""))
	if line != "":
		var ink := str(bdata.get("color","#ff5c6c"))
		map_overlay.record_note(bdata.name,line,Color(ink))
		var alert := str(bdata.name)
		var duration := 1.0
		match stage:
			"phase2":
				if boss_kind == "mini_fungal_colossus":
					var rooted := is_instance_valid(_arena) and _arena.boss_kind == boss_kind \
						and is_instance_valid(_arena.boss) and is_instance_valid(_arena.boss.arena_form)
					alert += " · " + ("躲开孢雨，反击两侧菌核" if rooted else "击碎菌核，打断回血")
					duration = 2.6
				else:
					var tactics := {"mini_spider_queen":"升入丝巢","mini_crimson_duke":"血月降临","boss_warden":"甲铸祭坛"}
					alert += " · " + str(tactics.get(boss_kind,"攻势增强"))
			"phase2_break": alert += " · 菌核已破" if boss_kind == "mini_fungal_colossus" else " · 护盾已破"
			"phase3": alert += " · 避开落雷"
			"death": alert += " · 已击败"
		story_banner.show_line("",alert,ink,duration,"",true)
		if stage == "death" and boss_kind == "boss_warden":
			story_banner.show_line("", "「上面天亮了吗？」", ink, 3.6)
	if stage == "encounter":
		var pid: String = str(bdata.get("partner_id", ""))
		var whisper: String = str(bdata.get("partner_whisper", ""))
		if pid != "" and whisper != "" and GameState.has_partner_active(pid):
			var gdef: Dictionary = ItemDB.get_girl(pid)
			map_overlay.record_note("%s · 契约共鸣" % gdef.name,whisper,Color(NarrativeDB.get_girl_color(pid)))


func _check_raid_narrative_beats() -> void:
	if story_banner == null or player == null:
		return
	var ptc: Vector2i = tile_world.world_to_tile(player.global_position)
	if _arena == null and ptc.y >= SURFACE_Y + 14:
		var bkey: String = get_biome_at(ptc.x, ptc.y)
		if not _visited_biomes.has(bkey):
			_visited_biomes[bkey] = true
			var bline: String = str(NarrativeDB.BIOME_ENTER_LINES.get(bkey, ""))
			if bline != "":
				map_overlay.record_note("矿渊见闻",bline,Color("#c4a8ae"))
	if not _camp_greeted and not underground_camp.is_empty():
		if player.global_position.distance_to(underground_camp["pos"]) < 96.0:
			_camp_greeted = true
			map_overlay.record_note("铜牙 · 索道营地",NarrativeDB.GOBLIN_CAMP_LINES.approach,InventorySkin.GOLD)
	# If a frame skips across two thresholds, play only the most urgent warning.
	if _miasma_warn_stage < 3 and raid_time_left <= 0.0:
		_miasma_warn_stage = 3
		AudioManager.play_sfx("sfx_miasma_surge", -5.0, 0.0)
		story_banner.show_line("", "瘴气倒灌 · 立即撤离", "#ff858c", 4.0, "", true)
	elif _miasma_warn_stage < 2 and raid_time_left <= 60.0:
		_miasma_warn_stage = 2
		AudioManager.play_sfx("sfx_miasma_near", -5.0, 0.0)
		story_banner.show_line("", "瘴气逼近 · 60 秒内撤离", "#ff858c", 3.5, "", true)
	elif _miasma_warn_stage < 1 and raid_time_left <= 180.0:
		_miasma_warn_stage = 1
		AudioManager.play_sfx("sfx_miasma_far", -8.0, 0.0)
		story_banner.show_line("", "瘴气将至 · 还剩 3 分钟", "#fae078", 3.0, "", true)
