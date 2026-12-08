class_name RaidMapOverlay
extends CanvasLayer
## 地底战争迷雾小地图 + 按 M 键展开的全图探索大地图（显示已探明岩层/空洞/矿脉/宝箱/3 处固定撤离点与今晚肉鸽词条）

var tile_world: TileWorld = null
var map_w: int = 160
var map_h: int = 180
var explored: PackedByteArray = PackedByteArray()
var explored_count: int = 0

var full_map_open: bool = false
var _map_img: Image = null
var _map_tex: ImageTexture = null

var _mini_frame: PanelContainer = null
var _mini_rect: TextureRect = null
var _full_panel: PanelContainer = null
var _full_rect: TextureRect = null
var _full_info_lbl: Label = null
var _player_marker_mini: ColorRect = null
var _player_marker_full: ColorRect = null


func setup(world: TileWorld) -> void:
	tile_world = world
	map_w = world.width
	map_h = world.height
	explored.resize(map_w * map_h)
	explored.fill(0)
	explored_count = 0

	_map_img = Image.create(map_w, map_h, false, Image.FORMAT_RGBA8)
	_map_img.fill(Color(0.06, 0.05, 0.09, 0.92))
	_map_tex = ImageTexture.create_from_image(_map_img)

	layer = 22
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Compact Top-Right Corner Minimap (below hint pill)
	_mini_frame = PanelContainer.new()
	_mini_frame.position = Vector2(544, 38)
	_mini_frame.size = Vector2(88, 98)
	_mini_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mini_frame)

	_mini_rect = TextureRect.new()
	_mini_rect.texture = _map_tex
	_mini_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mini_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mini_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_frame.add_child(_mini_rect)

	_player_marker_mini = ColorRect.new()
	_player_marker_mini.color = Color("#ff5c6c")
	_player_marker_mini.size = Vector2(3, 3)
	_mini_rect.add_child(_player_marker_mini)

	# Full-Screen / Centered M-Key Exploration Map Modal
	_full_panel = PanelContainer.new()
	_full_panel.position = Vector2(80, 22)
	_full_panel.size = Vector2(480, 316)
	_full_panel.visible = false
	root.add_child(_full_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	_full_panel.add_child(hb)

	_full_rect = TextureRect.new()
	_full_rect.texture = _map_tex
	_full_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_full_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_full_rect.custom_minimum_size = Vector2(260, 294)
	hb.add_child(_full_rect)

	_player_marker_full = ColorRect.new()
	_player_marker_full.color = Color("#ff5c6c")
	_player_marker_full.size = Vector2(5, 5)
	_full_rect.add_child(_player_marker_full)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	hb.add_child(rv)

	var title := Label.new()
	title.text = "◆ 深渊勘探战争迷雾图 [M]"
	title.add_theme_color_override("font_color", Color("#fae078"))
	rv.add_child(title)

	_full_info_lbl = Label.new()
	_full_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_full_info_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_full_info_lbl)

	var close_b := Button.new()
	close_b.text = "关闭地图 [M / Esc]"
	close_b.pressed.connect(toggle_full_map)
	rv.add_child(close_b)


func toggle_full_map() -> void:
	full_map_open = not full_map_open
	if _full_panel != null:
		_full_panel.visible = full_map_open
	if _mini_frame != null:
		_mini_frame.visible = not full_map_open


func reveal_around(player_tile: Vector2i, extractions: Array, chests: Array, radius: int = 12) -> void:
	if tile_world == null or _map_img == null:
		return
	var changed: bool = false
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var tx: int = player_tile.x + dx
			var ty: int = player_tile.y + dy
			if tx < 0 or tx >= map_w or ty < 0 or ty >= map_h:
				continue
			var idx: int = ty * map_w + tx
			if explored[idx] == 0:
				explored[idx] = 1
				explored_count += 1
				changed = true
			_map_img.set_pixel(tx, ty, _color_for_tile(tile_world.get_tile(tx, ty)))

	# Always stamp Fixed Extractions: emerald green for 35m/70m/105m/140m Lockpick Hatches, cyan for Rail/Altar!
	for ext in extractions:
		var ep: Vector2i = tile_world.world_to_tile(ext["pos"])
		var ecol: Color = Color("#6ee08a") if str(ext.get("kind", "")) == "lockpick_hatch" else Color("#8ce6eb")
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var ex: int = clampi(ep.x + ox, 0, map_w - 1)
				var ey: int = clampi(ep.y + oy, 0, map_h - 1)
				_map_img.set_pixel(ex, ey, ecol)

	# Stamp discovered unopened chests as bright gold dots
	for ch in chests:
		if bool(ch.get("opened", false)):
			continue
		var cp: Vector2i = tile_world.world_to_tile(ch["pos"])
		if cp.x >= 0 and cp.x < map_w and cp.y >= 0 and cp.y < map_h:
			var div_show: bool = GameState.divination_active_today and str(ch.get("cat", "")) in ["high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"]
			if explored[cp.y * map_w + cp.x] == 1 or GameState.has_chest_sonar_blessing() or div_show:
				_map_img.set_pixel(cp.x, cp.y, Color("#ff5c6c") if div_show else Color("#fae078"))

	if changed or true:
		_map_tex.update(_map_img)

	# Update red player markers on minimap & full map
	var nx: float = float(player_tile.x) / float(map_w)
	var ny: float = float(player_tile.y) / float(map_h)
	if _mini_rect != null and _player_marker_mini != null:
		_player_marker_mini.position = Vector2(nx * _mini_rect.size.x - 1.5, ny * _mini_rect.size.y - 1.5)
	if _full_rect != null and _player_marker_full != null:
		_player_marker_full.position = Vector2(nx * _full_rect.size.x - 2.5, ny * _full_rect.size.y - 2.5)

	if _full_info_lbl != null:
		var pct: float = (float(explored_count) / float(map_w * map_h)) * 100.0
		var mods_txt: String = ""
		for m in GameState.current_raid_modifiers:
			mods_txt += "• %s：%s\n" % [str(m["name"]), str(m["desc"])]
		var ext_txt: String = ""
		for ext2 in extractions:
			var st_s: String = "撤离中!" if bool(ext2["active"]) else "就绪"
			ext_txt += "• %s (%s)\n" % [str(ext2["name"]), st_s]
		_full_info_lbl.text = "种子: #%d | 已探索: %.1f%%\n\n【今晚深渊夜象词条】\n%s\n【固定撤离点 (青点)】\n%s\n图例: 红=自己 | 青=撤离 | 金=宝箱" % [
			GameState.current_raid_seed, pct, mods_txt, ext_txt
		]


func _color_for_tile(tid: int) -> Color:
	match tid:
		TileWorld.T_EMPTY, TileWorld.T_TORCH, TileWorld.T_LANTERN:
			return Color("#181322")
		TileWorld.T_PLATFORM:
			return Color("#a17456")
		TileWorld.T_DIRT:
			return Color("#593b31")
		TileWorld.T_STONE, TileWorld.T_MOSS_COBBLE:
			return Color("#46425c")
		TileWorld.T_DUNGEON_BRICK:
			return Color("#2d6885")
		TileWorld.T_FUNGAL_ROCK:
			return Color("#2b566e")
		TileWorld.T_ABYSS_OBSIDIAN:
			return Color("#3a1b2b")
		TileWorld.T_ORE_COPPER, TileWorld.T_ORE_IRON:
			return Color("#9c9ab5")
		TileWorld.T_ORE_MITHRIL:
			return Color("#49a6bf")
		TileWorld.T_ORE_GOLD:
			return Color("#dba948")
		TileWorld.T_ORE_BLOODSTONE:
			return Color("#e85d68")
		TileWorld.T_BEDROCK:
			return Color("#100c16")
	return Color("#38354a")
