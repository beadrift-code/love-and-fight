class_name AbyssRaidScene
extends Node2D
## 夜晚随机种子三层横版地底搜打撤（160×180 瓦片）：
## - 第一层(0~55m)：荒废矿道 + 固定撤离点1【浅层主竖井吊笼】(中轴主井底部，稳妥读条撤离)
## - 第二层(55~115m)：幽光菌窟与封锁青砖宝库(需铁镐或炸药破墙) + 固定撤离点2【中层轨道升降梯】(拉闸轰鸣守点20秒)
## - 第三层(115~170m)：绯红深渊与守坛骑士 Boss 圣所 + 固定撤离点3【深渊传送圣坛】(击杀守卫或献祭晶核直返)

const MAP_W: int = 160
const MAP_H: int = 180
const SURFACE_Y: int = 8

var tile_world: TileWorld = null
var player: PlayerSide = null
var cam: Camera2D = null
var hud: HudBar = null
var inv_modal: InventoryModal = null
var prop_layer: Node2D = null
var entity_layer: Node2D = null
var ui_overlay: Node2D = null

var raid_seed: int = 104729
var raid_time_left: float = 720.0
var kills_count: int = 0
var max_depth_m: int = 0
var boss_defeated: bool = false
var raid_finished: bool = false

# Loot chests: {uid, pos: Vector2, tier: int, opened: bool, spr: Sprite2D, loot: Array}
var chests: Array[Dictionary] = []

# 3 Fixed Extraction Points: {id, name, pos: Vector2, kind: String, active: bool, progress: float, duration: float}
var extractions: Array[Dictionary] = []
var _holdout_wave_spawned: int = 0
var _miasma_tick: float = 0.0


func _ready() -> void:
	AudioManager.play_bgm("bgm_raid", -9.0)
	raid_seed = GameState.current_raid_seed
	_setup_cave_backdrop_and_darkness()

	tile_world = TileWorld.new()
	tile_world.tile_mined.connect(_on_tile_mined)
	tile_world.noise_emitted.connect(_on_noise_emitted)
	add_child(tile_world)

	prop_layer = Node2D.new()
	prop_layer.z_index = 2
	add_child(prop_layer)

	entity_layer = Node2D.new()
	entity_layer.z_index = 4
	add_child(entity_layer)

	generate_underground(raid_seed)

	player = PlayerSide.new()
	player.tile_world = tile_world
	player.position = Vector2(80.0 * 16.0, float((SURFACE_Y + 2) * 16))
	player.died.connect(_on_player_died)
	add_child(player)
	player.enable_cave_lantern()

	cam = Camera2D.new()
	cam.limit_left = 2 * 16
	cam.limit_right = (MAP_W - 2) * 16
	cam.limit_top = 0
	cam.limit_bottom = MAP_H * 16
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 10.0
	player.add_child(cam)

	ui_overlay = Node2D.new()
	ui_overlay.z_index = 20
	ui_overlay.draw.connect(_draw_world_extraction_bars)
	add_child(ui_overlay)

	hud = HudBar.new()
	add_child(hud)
	hud.bind_player(player, true)

	inv_modal = InventoryModal.new()
	inv_modal.closed.connect(func(): player.controls_locked = false)
	add_child(inv_modal)


func _setup_cave_backdrop_and_darkness() -> void:
	var pb := ParallaxBackground.new()
	add_child(pb)
	var pl := ParallaxLayer.new()
	pl.motion_scale = Vector2(0.25, 0.25)
	pl.motion_mirroring = Vector2(640, 360)
	pb.add_child(pl)
	var spr := Sprite2D.new()
	spr.centered = false
	spr.texture = load("res://assets/sprites/backgrounds/bg_cave_parallax.png") as Texture2D
	pl.add_child(spr)

	if not DisplayServer.get_name().contains("headless"):
		var dark := CanvasModulate.new()
		dark.color = Color(0.32, 0.29, 0.42, 1.0)
		add_child(dark)


# ==============================================================================
# 随机种子三层地下城生成器（随机洞穴/矿脉/密室 + 固定规律撤离点）
# ==============================================================================
func generate_underground(seed_val: int) -> void:
	tile_world.setup_world(MAP_W, MAP_H, true, true)
	chests.clear()
	extractions.clear()
	boss_defeated = false

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var fnl := FastNoiseLite.new()
	fnl.seed = seed_val
	fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fnl.frequency = 0.048

	var ore_fnl := FastNoiseLite.new()
	ore_fnl.seed = seed_val + 7919
	ore_fnl.noise_type = FastNoiseLite.TYPE_CELLULAR
	ore_fnl.frequency = 0.11

	# 1. Base strata & organic Simplex cavern network
	for y in range(SURFACE_Y, MAP_H):
		for x in range(MAP_W):
			if x <= 2 or x >= MAP_W - 3 or y >= MAP_H - 3:
				tile_world.set_tile(x, y, TileWorld.T_BEDROCK)
				continue

			var bg_t: int = TileWorld.BG_CAVE_EARTH if y < 32 else (TileWorld.BG_CAVE_ROCK if y < 120 else TileWorld.BG_DUNGEON_WALL)
			tile_world.set_bg(x, y, bg_t)

			var n: float = fnl.get_noise_2d(float(x), float(y) * 1.25)
			# Carve natural winding caves where n > 0.20
			var threshold: float = 0.18 if y < 118 else 0.21
			if y > SURFACE_Y + 3 and n > threshold:
				continue

			# Solid biome block selection
			var tid: int = TileWorld.T_STONE
			if y < 24:
				tid = TileWorld.T_DIRT if (n < -0.05 or y < 13) else TileWorld.T_STONE
			elif y < 60:
				tid = TileWorld.T_DIRT if n < -0.35 else TileWorld.T_STONE
			elif y < 120:
				tid = TileWorld.T_FUNGAL_ROCK if n > -0.18 else TileWorld.T_STONE
			else:
				tid = TileWorld.T_ABYSS_OBSIDIAN if n < 0.05 else TileWorld.T_FUNGAL_ROCK

			# Ore vein pockets
			var on: float = ore_fnl.get_noise_2d(float(x), float(y))
			if on > -0.26:
				var r_ore: float = rng.randf()
				if y < 62:
					if r_ore < 0.14:
						tid = TileWorld.T_ORE_COPPER
					elif y > 26 and r_ore < 0.22:
						tid = TileWorld.T_ORE_IRON
				elif y < 120:
					if r_ore < 0.10:
						tid = TileWorld.T_ORE_IRON
					elif r_ore < 0.18:
						tid = TileWorld.T_ORE_MITHRIL
					elif r_ore < 0.23:
						tid = TileWorld.T_ORE_GOLD
				else:
					if r_ore < 0.13:
						tid = TileWorld.T_ORE_BLOODSTONE
					elif r_ore < 0.21:
						tid = TileWorld.T_ORE_GOLD
					elif r_ore < 0.26:
						tid = TileWorld.T_ORE_MITHRIL

			tile_world.set_tile(x, y, tid)

	# 2. Carve Main Central Entry Shaft (tx 78..81, ty SURFACE_Y..44) + Fixed Extraction #1
	_carve_rect(76, SURFACE_Y - 2, 9, 6, TileWorld.BG_DUNGEON_WALL)
	for sy in range(SURFACE_Y, 45):
		for sx in range(78, 82):
			tile_world.set_tile(sx, sy, TileWorld.T_EMPTY)
			tile_world.set_bg(sx, sy, TileWorld.BG_DUNGEON_WALL)
		if sy % 5 == 0 and sy > SURFACE_Y + 2:
			for sx2 in range(78, 82):
				tile_world.set_tile(sx2, sy, TileWorld.T_PLATFORM)
		if sy % 9 == 4:
			tile_world.set_tile(78, sy, TileWorld.T_TORCH)

	# Fixed Extraction #1 Chamber at (tx=80, ty=45)
	_carve_chamber_with_floor(73, 39, 15, 7, TileWorld.T_MOSS_COBBLE, TileWorld.BG_DUNGEON_WALL)
	tile_world.set_tile(75, 42, TileWorld.T_LANTERN)
	tile_world.set_tile(85, 42, TileWorld.T_LANTERN)
	_register_extraction(
		"ext_shaft", "浅层主竖井吊笼",
		Vector2(80.0 * 16.0, 45.0 * 16.0),
		"instant_channel", 7.0,
		"res://assets/sprites/furniture/prop_elevator_cage.png", Vector2(0, -32)
	)

	# Carve Layer 1 horizontal exploration galleries branching left & right from shaft
	_carve_winding_tunnel(rng, 80, 26, 26, 28, 3)
	_carve_winding_tunnel(rng, 80, 34, 134, 36, 3)
	# Continuation shaft segments to Layer 2 so player can either mine freely OR follow ruined shafts!
	_carve_winding_tunnel(rng, 44, 30, 52, 74, 3)
	_carve_winding_tunnel(rng, 114, 36, 106, 78, 3)

	# 3. Layer 2: Horizontal Rail Corridor + Fixed Extraction #2 (Mid-Layer Rail Elevator)
	var ext2_left: bool = (seed_val % 2 == 0)
	var ext2_tx: int = 22 if ext2_left else 138
	_carve_winding_tunnel(rng, 32, 94, 128, 94, 4)
	_carve_winding_tunnel(rng, 52, 74, 68, 94, 3)
	_carve_winding_tunnel(rng, 106, 78, 94, 94, 3)
	_carve_winding_tunnel(rng, 68 if ext2_left else 94, 94, ext2_tx, 94, 4)

	_carve_chamber_with_floor(ext2_tx - 6, 89, 13, 7, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_DUNGEON_WALL)
	tile_world.set_tile(ext2_tx - 4, 92, TileWorld.T_LANTERN)
	tile_world.set_tile(ext2_tx + 4, 92, TileWorld.T_LANTERN)
	_register_extraction(
		"ext_rail", "中层轨道升降梯",
		Vector2(float(ext2_tx * 16), 95.0 * 16.0),
		"noisy_holdout", 18.0,
		"res://assets/sprites/furniture/prop_elevator_cage.png", Vector2(0, -32)
	)

	# 3 Sealed Layer-2 Dungeon Brick Treasure Vaults (Require Iron Pickaxe OR Bomb to breach!)
	var vault_xs: Array[int] = [38, 80, 120]
	for i in range(vault_xs.size()):
		var vx: int = vault_xs[i] + rng.randi_range(-5, 5)
		var vy: int = 68 + i * 11
		_build_sealed_dungeon_vault(rng, vx, vy, 1)

	# Place some dungeon spike traps along Layer 2 cavern floors
	for sx in range(28, 132, 9):
		var sy_check: int = rng.randi_range(66, 110)
		if tile_world.get_tile(sx, sy_check) == TileWorld.T_EMPTY and tile_world.is_solid(sx, sy_check + 1):
			tile_world.set_tile(sx, sy_check, TileWorld.T_SPIKE)

	# 4. Layer 3: Crimson Abyss Passages + Abyss Sanctuary Boss Room + Fixed Extraction #3
	_carve_winding_tunnel(rng, 62, 95, 54, 142, 3)
	_carve_winding_tunnel(rng, 98, 95, 106, 144, 3)
	_carve_winding_tunnel(rng, 54, 142, 80, 160, 4)
	_carve_winding_tunnel(rng, 106, 144, 80, 160, 4)

	# Grand Abyss Sanctuary (tx 64..96, ty 152..166)
	_carve_chamber_with_floor(64, 152, 33, 14, TileWorld.T_DUNGEON_BRICK, TileWorld.BG_DUNGEON_WALL)
	for px_col in [69, 75, 85, 91]:
		tile_world.set_tile(px_col, 156, TileWorld.T_LANTERN)
		tile_world.set_tile(px_col, 160, TileWorld.T_PLATFORM)
		tile_world.set_tile(px_col + 1, 160, TileWorld.T_PLATFORM)

	_register_extraction(
		"ext_altar", "底层深渊传送圣坛",
		Vector2(80.0 * 16.0, 165.0 * 16.0),
		"abyss_altar", 4.5,
		"res://assets/sprites/furniture/prop_abyss_altar.png", Vector2(0, -24)
	)

	# Spawn Abyss Altar Warden Boss & Sanctuary Crimson Reliquary Chest!
	var boss: CaveEnemy = CaveEnemy.spawn(entity_layer, tile_world, Vector2(86.0 * 16.0, 165.0 * 16.0), "boss_warden")
	boss.killed.connect(_on_enemy_killed)
	_spawn_loot_chest(Vector2(72.0 * 16.0, 165.0 * 16.0), 2, ["wpn_bloodsword", "relic_painting", "gift_blood_wine"])

	# 5. Populate Layer 1..3 Exploration Loot Chests & Cave Monsters
	_populate_chests_and_monsters(rng)


func _carve_rect(rx: int, ry: int, rw: int, rh: int, bg_id: int) -> void:
	for yy in range(ry, ry + rh):
		for xx in range(rx, rx + rw):
			if tile_world.in_bounds(xx, yy) and tile_world.get_tile(xx, yy) != TileWorld.T_BEDROCK:
				tile_world.set_tile(xx, yy, TileWorld.T_EMPTY)
				if bg_id != TileWorld.BG_NONE:
					tile_world.set_bg(xx, yy, bg_id)


func _carve_chamber_with_floor(rx: int, ry: int, rw: int, rh: int, wall_tile: int, bg_id: int) -> void:
	for yy in range(ry, ry + rh + 1):
		for xx in range(rx, rx + rw):
			if not tile_world.in_bounds(xx, yy):
				continue
			tile_world.set_bg(xx, yy, bg_id)
			if yy == ry + rh or yy == ry:
				if not (yy == ry and xx >= rx + rw / 2 - 2 and xx <= rx + rw / 2 + 2):
					tile_world.set_tile(xx, yy, wall_tile)
				else:
					tile_world.set_tile(xx, yy, TileWorld.T_PLATFORM)
			elif xx == rx or xx == rx + rw - 1:
				if yy < ry + rh - 3:
					tile_world.set_tile(xx, yy, wall_tile)
				else:
					tile_world.set_tile(xx, yy, TileWorld.T_EMPTY)
			else:
				tile_world.set_tile(xx, yy, TileWorld.T_EMPTY)


func _carve_winding_tunnel(rng: RandomNumberGenerator, x0: int, y0: int, x1: int, y1: int, rad: int) -> void:
	var steps: int = maxi(12, int(Vector2(x1 - x0, y1 - y0).length()))
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var cx: int = int(lerpf(float(x0), float(x1), t) + sin(t * PI * 3.0) * 2.5)
		var cy: int = int(lerpf(float(y0), float(y1), t))
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if dx * dx + dy * dy <= rad * rad + 1:
					var tx: int = cx + dx
					var ty: int = cy + dy
					if tile_world.in_bounds(tx, ty) and tile_world.get_tile(tx, ty) != TileWorld.T_BEDROCK:
						tile_world.set_tile(tx, ty, TileWorld.T_EMPTY)
		if i % 16 == 8 and rng.randf() < 0.55:
			tile_world.set_tile(cx, cy, TileWorld.T_TORCH)


func _build_sealed_dungeon_vault(rng: RandomNumberGenerator, vx: int, vy: int, tier: int) -> void:
	# Completely enclosed T_DUNGEON_BRICK vault (9x6) so the player MUST mine with Iron Pickaxe or blast open with a Bomb!
	var vw: int = 9
	var vh: int = 6
	for yy in range(vy, vy + vh):
		for xx in range(vx, vx + vw):
			if not tile_world.in_bounds(xx, yy):
				continue
			tile_world.set_bg(xx, yy, TileWorld.BG_DUNGEON_WALL)
			var border: bool = (xx == vx or xx == vx + vw - 1 or yy == vy or yy == vy + vh - 1)
			tile_world.set_tile(xx, yy, TileWorld.T_DUNGEON_BRICK if border else TileWorld.T_EMPTY)
	tile_world.set_tile(vx + 2, vy + 2, TileWorld.T_LANTERN)
	var pool: Array[String] = ["gift_blood_wine", "relic_chalice", "relic_idol", "wpn_astral_staff", "wpn_musket"]
	var loot: Array[String] = [
		"gift_blood_wine",
		pool[rng.randi_range(1, pool.size() - 1)],
		"ore_gold"
	]
	_spawn_loot_chest(Vector2(float((vx + 5) * 16), float((vy + vh - 1) * 16)), tier, loot)


func _populate_chests_and_monsters(rng: RandomNumberGenerator) -> void:
	var placed_chests: int = 0
	var placed_mobs: int = 0
	for _attempt in range(520):
		var tx: int = rng.randi_range(12, MAP_W - 13)
		var ty: int = rng.randi_range(16, MAP_H - 16)
		# Keep spawn shaft clear
		if abs(tx - 80) < 9 and ty < 48:
			continue
		if abs(tx - 80) < 18 and ty > 148:
			continue
		if tile_world.get_tile(tx, ty) == TileWorld.T_EMPTY and tile_world.get_tile(tx, ty - 1) == TileWorld.T_EMPTY and tile_world.is_solid(tx, ty + 1):
			var wpos := Vector2((float(tx) + 0.5) * 16.0, float((ty + 1) * 16))
			if placed_chests < 11 and rng.randf() < 0.25:
				var tier: int = 0 if ty < 58 else (1 if ty < 120 else 2)
				var cloot: Array[String] = _roll_chest_loot(rng, tier)
				_spawn_loot_chest(wpos, tier, cloot)
				placed_chests += 1
			elif placed_mobs < 26:
				var mkind: String = "slime"
				if ty < 58:
					mkind = "bat" if rng.randf() < 0.48 else "slime"
				elif ty < 120:
					var r2: float = rng.randf()
					mkind = "mimic" if r2 < 0.16 else ("skeleton" if r2 < 0.65 else "bat")
				else:
					mkind = "skeleton" if rng.randf() < 0.68 else "mimic"
				var enemy: CaveEnemy = CaveEnemy.spawn(entity_layer, tile_world, wpos, mkind)
				enemy.killed.connect(_on_enemy_killed)
				placed_mobs += 1


func _roll_chest_loot(rng: RandomNumberGenerator, tier: int) -> Array[String]:
	if tier == 0:
		var opts: Array[String] = ["ore_iron", "item_bomb", "pot_heal", "gift_silk_amber", "relic_chalice"]
		return ["ore_copper", opts[rng.randi_range(0, opts.size() - 1)]]
	elif tier == 1:
		var opts2: Array[String] = ["gift_blood_wine", "relic_chalice", "relic_idol", "ore_mithril", "pot_feather"]
		return [opts2[rng.randi_range(0, 2)], opts2[rng.randi_range(2, opts2.size() - 1)]]
	else:
		var opts3: Array[String] = ["relic_painting", "relic_idol", "gift_blood_wine", "ore_bloodstone"]
		return [opts3[rng.randi_range(0, 1)], opts3[rng.randi_range(2, 3)]]


func _spawn_loot_chest(pos: Vector2, tier: int, loot_list: Array) -> void:
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/furniture/prop_loot_chests.png") as Texture2D
	spr.hframes = 3
	spr.frame = clampi(tier, 0, 2)
	spr.position = pos + Vector2(0, -12)
	prop_layer.add_child(spr)
	chests.append({
		"pos": pos,
		"tier": tier,
		"opened": false,
		"spr": spr,
		"loot": loot_list.duplicate(),
	})


func _register_extraction(id: String, nm: String, pos: Vector2, kind: String, dur: float, sprite_path: String, off: Vector2) -> void:
	var spr := Sprite2D.new()
	spr.texture = load(sprite_path) as Texture2D
	spr.position = pos + off
	prop_layer.add_child(spr)

	var lbl := Label.new()
	lbl.text = "▲ " + nm
	lbl.position = pos + Vector2(-72, off.y - 28)
	lbl.custom_minimum_size = Vector2(144, 16)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	prop_layer.add_child(lbl)

	extractions.append({
		"id": id,
		"name": nm,
		"pos": pos,
		"kind": kind,
		"active": false,
		"progress": 0.0,
		"duration": dur,
	})


# ==============================================================================
# 事件回调与固定撤离点推进逻辑
# ==============================================================================
func _on_tile_mined(_tx: int, _ty: int, tile_id: int, wpos: Vector2) -> void:
	var meta: Dictionary = TileWorld.TILE_META.get(tile_id, {})
	var drop_id: String = str(meta.get("drop", ""))
	if drop_id != "":
		WorldDrop.spawn(entity_layer, tile_world, wpos, drop_id, 1)


func _on_noise_emitted(wpos: Vector2, radius: float) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("on_noise_heard"):
			e.call("on_noise_heard", wpos, radius)


func _on_enemy_killed(kind: String, _pos: Vector2) -> void:
	kills_count += 1
	if kind == "boss_warden":
		boss_defeated = true
		Fx.float_text(self, player.global_position, "深渊守坛骑士已讨伐！圣坛传送门解锁！", Color("#fae078"))


func _on_player_died(cause: String) -> void:
	if raid_finished:
		return
	raid_finished = true
	GameState.fail_raid_death(cause, kills_count, tile_world.blocks_mined_count, max_depth_m)
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")


func trigger_extraction_success(ext_name: String) -> void:
	if raid_finished:
		return
	raid_finished = true
	AudioManager.play_sfx("sfx_bell", -2.0, 0.05)
	GameState.complete_raid_extraction(ext_name, kills_count, tile_world.blocks_mined_count, max_depth_m)
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")


func _process(delta: float) -> void:
	if raid_finished or player == null:
		return

	raid_time_left -= delta
	if raid_time_left <= 0.0:
		_miasma_tick += delta
		if _miasma_tick >= 1.2:
			_miasma_tick = 0.0
			player.take_damage(8, Vector2.ZERO, "破晓深渊瘴气侵蚀")

	var cur_depth: int = maxi(0, int((player.global_position.y / 16.0) - float(SURFACE_Y)))
	if cur_depth > max_depth_m:
		max_depth_m = cur_depth
	if hud != null:
		hud.raid_time_left = raid_time_left
		hud.raid_depth_m = cur_depth

	_update_extractions_and_prompts(delta)
	ui_overlay.queue_redraw()


func _update_extractions_and_prompts(delta: float) -> void:
	var ppos: Vector2 = player.global_position + Vector2(0, -14)
	var prompt: String = ""
	var speed_mult: float = GameState.get_extract_speed_mult()

	# 1. Check nearby unopened Chest
	for ch in chests:
		if not bool(ch["opened"]) and ppos.distance_to(ch["pos"]) < 34.0:
			prompt = "按 [E] 开启深渊宝箱"
			break

	# 2. Update 3 Fixed Extraction Points
	var nearest_ext_txt: String = ""
	var best_ext_d: float = 999999.0
	for ext in extractions:
		var epos: Vector2 = ext["pos"]
		var d: float = ppos.distance_to(epos)
		if d < best_ext_d:
			best_ext_d = d
			var dv: Vector2 = epos - ppos
			var arrow: String = "↑" if dv.y < -24 else ("↓" if dv.y > 24 else ("←" if dv.x < 0 else "→"))
			nearest_ext_txt = "%s 最近撤离[%s] %dm" % [arrow, str(ext["name"]), int(d / 16.0)]

		var kind: String = str(ext["kind"])
		var is_act: bool = bool(ext["active"])

		if is_act:
			if d <= 86.0:
				ext["progress"] = float(ext["progress"]) + delta * speed_mult
				var left_s: float = maxf(0.0, float(ext["duration"]) - float(ext["progress"]))
				prompt = "▲ 【%s】撤离读条中... %.1fs（请留在撤离区！）" % [str(ext["name"]), left_s]

				# Noisy mid-layer rail holdout spawns ambush monsters!
				if kind == "noisy_holdout":
					_on_noise_emitted(epos, 240.0)
					var prog_ratio: float = float(ext["progress"]) / maxf(1.0, float(ext["duration"]))
					if prog_ratio > 0.25 and _holdout_wave_spawned == 0:
						_holdout_wave_spawned = 1
						_spawn_holdout_ambush(epos)
					elif prog_ratio > 0.65 and _holdout_wave_spawned == 1:
						_holdout_wave_spawned = 2
						_spawn_holdout_ambush(epos)

				if float(ext["progress"]) >= float(ext["duration"]):
					trigger_extraction_success(str(ext["name"]))
					return
			else:
				if kind != "noisy_holdout":
					ext["active"] = false
					ext["progress"] = 0.0
				else:
					prompt = "⚠ 已离开【%s】范围，请返回吊笼内完成撤离！" % str(ext["name"])
		elif d < 46.0:
			if kind == "abyss_altar" and not boss_defeated and GameState.backpack.count_def("relic_abyss_core") <= 0 and GameState.safe_box.count_def("relic_abyss_core") <= 0:
				prompt = "▲ 【深渊传送圣坛】需先讨伐深渊守坛骑士或持有深渊传送晶核！"
			else:
				prompt = "按 [E] 启动撤离点 — 【%s】(%.0f秒)" % [str(ext["name"]), float(ext["duration"]) / speed_mult]

	if hud != null:
		hud.context_prompt = prompt if prompt != "" else nearest_ext_txt


func _spawn_holdout_ambush(epos: Vector2) -> void:
	Fx.float_text(self, epos + Vector2(0, -36), "升降梯轰鸣惊动了洞穴怪物！", Color("#e85d68"))
	AudioManager.play_sfx("sfx_bell", -5.0, 0.12)
	for side in [-1, 1]:
		var sp_pos: Vector2 = epos + Vector2(side * 84.0, -18.0)
		var tc: Vector2i = tile_world.world_to_tile(sp_pos)
		var mkind: String = "bat" if tile_world.is_solid(tc.x, tc.y) else "skeleton"
		if mkind == "bat":
			sp_pos = epos + Vector2(side * 68.0, -34.0)
		var e: CaveEnemy = CaveEnemy.spawn(entity_layer, tile_world, sp_pos, mkind)
		e.alert_timer = 15.0
		e.killed.connect(_on_enemy_killed)


func _draw_world_extraction_bars() -> void:
	for ext in extractions:
		if bool(ext["active"]):
			var pos: Vector2 = ext["pos"] + Vector2(-24, -52)
			var ratio: float = clampf(float(ext["progress"]) / maxf(0.1, float(ext["duration"])), 0.0, 1.0)
			ui_overlay.draw_rect(Rect2(pos, Vector2(48, 6)), Color("#100c16"))
			ui_overlay.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(46.0 * ratio, 4)), Color("#8ce6eb"))


func _unhandled_input(event: InputEvent) -> void:
	if raid_finished or inv_modal.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB, KEY_I]:
			inv_modal.open_modal(false)
			player.controls_locked = true
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E:
			_try_interact_in_raid()
			get_viewport().set_input_as_handled()


func _try_interact_in_raid() -> void:
	var ppos: Vector2 = player.global_position + Vector2(0, -14)
	# 1. Open Chest
	for ch in chests:
		if not bool(ch["opened"]) and ppos.distance_to(ch["pos"]) < 36.0:
			ch["opened"] = true
			var spr: Sprite2D = ch["spr"]
			if is_instance_valid(spr):
				spr.modulate = Color(0.55, 0.55, 0.62, 0.85)
			AudioManager.play_sfx("sfx_rummage", -4.0, 0.08)
			Fx.play_vfx(self, "collect-burst", ch["pos"] + Vector2(0, -12), 0.40)
			var loot_arr: Array = ch["loot"]
			for lid in loot_arr:
				WorldDrop.spawn(entity_layer, tile_world, ch["pos"] + Vector2(0, -10), str(lid), 1)
			return

	# 2. Activate Fixed Extraction Point
	for ext in extractions:
		if not bool(ext["active"]) and ppos.distance_to(ext["pos"]) < 48.0:
			var kind: String = str(ext["kind"])
			if kind == "abyss_altar" and not boss_defeated:
				if GameState.backpack.consume_def("relic_abyss_core", 1) == 0:
					if GameState.safe_box.consume_def("relic_abyss_core", 1) == 0:
						Fx.float_text(self, ext["pos"], "需讨伐守坛骑士或献祭深渊晶核！", Color("#e85d68"))
						return
			ext["active"] = true
			ext["progress"] = 0.0
			AudioManager.play_sfx("sfx_bell", -4.0, 0.06)
			Fx.play_vfx(self, "flare", ext["pos"] + Vector2(0, -24), 0.45)
			return
