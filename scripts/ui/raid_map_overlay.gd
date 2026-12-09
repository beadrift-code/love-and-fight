class_name RaidMapOverlay
extends CanvasLayer
## Both map views share a compact, one-pixel-per-tile survey texture.

const FOG := Color("#201c2a")
const PLAYER := Color("#ff6778")
const EXIT := Color("#71deaf")
const SPECIAL_EXIT := Color("#8ce6eb")
const CHEST := Color("#f6cf71")

class MapView extends Control:
	var region := Rect2i(0, 0, 1, 1)
	var texture: ImageTexture
	var pins: Array[Dictionary] = []
	var player_tile: Vector2i

	func map_rect() -> Rect2:
		var factor := minf(size.x / region.size.x, size.y / region.size.y)
		var rect_size := Vector2(region.size) * factor
		return Rect2((size - rect_size) * 0.5, rect_size)

	func view_point(tile: Vector2) -> Vector2:
		var rect := map_rect()
		return rect.position + (tile - Vector2(region.position) + Vector2(0.5, 0.5)) * rect.size / Vector2(region.size)

	func _draw() -> void:
		if texture == null: return
		var rect := map_rect()
		if minf(rect.size.x, rect.size.y) < 5.0: return
		draw_texture_rect_region(texture, rect, Rect2(region))
		for pin in pins:
			var at := view_point(pin.tile).floor()
			if rect.grow(-2).has_point(at):
				if pin.get("site", false):
					draw_rect(Rect2(at - Vector2(2, 0), Vector2(5, 2)), pin.color)
					draw_rect(Rect2(at - Vector2(1, 2), Vector2(3, 2)), pin.color)
				else:
					draw_rect(Rect2(at - Vector2(2, 1), Vector2(4, 3)), pin.color)
					draw_rect(Rect2(at, Vector2(1, 1)), Color("#4b394a"))
		var at := view_point(player_tile).floor()
		if rect.grow(-2).has_point(at):
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), Color("#2d1727"))
			draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), PLAYER)

	func _get_tooltip(at: Vector2) -> String:
		for pin in pins:
			if at.distance_to(view_point(pin.tile)) <= 5:
				return pin.label
		return ""

var tile_world: TileWorld
var explored := PackedByteArray()
var explored_count := 0
var full_map_open := false
var _raid: bool
var _bounds: Vector2i
var _image: Image
var _texture: ImageTexture
var _colors: Array[Color] = []
var _mini: MapView
var _full: MapView
var _mini_frame: PanelContainer
var _panel: PanelContainer
var _info: Label
var _sites: Label
var _player := Vector2i.ZERO
var _center := Vector2i.ZERO
var _zoom := 1
var _dragging := false

func setup(world: TileWorld, is_raid: bool = true) -> void:
	tile_world = world
	_bounds = Vector2i(world.width, world.height)
	_raid = is_raid
	explored.resize(_bounds.x * _bounds.y)
	_image = Image.create_empty(_bounds.x, _bounds.y, false, Image.FORMAT_RGB8)
	_image.fill(FOG)
	_texture = ImageTexture.create_from_image(_image)
	for tile in range(TileWorld.T_WEB + 1):
		_colors.append(_color_for_tile(tile))
	layer = 22
	_build_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mini_frame = PanelContainer.new()
	root.add_child(_mini_frame)
	_mini_frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_mini_frame.offset_left = -100
	_mini_frame.offset_right = -6
	_mini_frame.offset_top = 6
	_mini_frame.offset_bottom = 71
	_mini_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_frame.visible = _raid
	_mini = MapView.new()
	_mini.texture = _texture
	_mini.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_frame.add_child(_mini)

	_panel = PanelContainer.new()
	root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -249
	_panel.offset_right = 249
	_panel.offset_top = -139
	_panel.offset_bottom = 139
	_panel.hide()
	var stack := VBoxContainer.new()
	_panel.add_child(stack)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var title := Label.new()
	title.text = "深渊地图  #%d" % GameState.current_raid_seed if _raid else "领地地图"
	title.add_theme_color_override("font_color", Color("#edc586"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	for spec in [["−", -1], ["＋", 1], ["定位", 2], ["全图", 3], ["关闭 [M]", 4]]:
		var btn := Button.new()
		btn.text = spec[0]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_map_action.bind(int(spec[1])))
		bar.add_child(btn)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(main)
	_full = MapView.new()
	_full.texture = _texture
	_full.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full.gui_input.connect(_map_input)
	main.add_child(_full)
	_sites = Label.new()
	_sites.add_theme_font_size_override("font_size", 11)
	_sites.custom_minimum_size.x = 174
	_sites.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	main.add_child(_sites)
	_sites.visible = _raid
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 10)
	stack.add_child(_info)

func toggle_full_map() -> void:
	full_map_open = not full_map_open
	_panel.visible = full_map_open
	_mini_frame.visible = _raid and not full_map_open
	_dragging = false
	if full_map_open:
		if not _raid: _survey_estate()
		_map_action(3)

func _survey_estate() -> void:
	for y in range(_bounds.y):
		for x in range(_bounds.x):
			_remember(x, y)
	_texture.update(_image)

func _map_action(action: int) -> void:
	match action:
		-1: _zoom = maxi(1, _zoom / 2)
		1: _zoom = mini(8, _zoom * 2)
		2:
			_center = _player
			_zoom = 2
		3:
			_center = _bounds / 2
			_zoom = 1
		4:
			toggle_full_map()
			return
	_frame(_full, _center, _bounds / _zoom)
	_center = _full.region.get_center()

func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var rect := _full.map_rect()
			var fraction: Vector2 = (event.position - rect.position) / rect.size
			var anchor := Vector2(_full.region.position) + fraction * Vector2(_full.region.size)
			_zoom = mini(8, _zoom * 2) if event.button_index == MOUSE_BUTTON_WHEEL_UP else maxi(1, _zoom / 2)
			var span := _bounds / _zoom
			_center = Vector2i((anchor + (Vector2(0.5, 0.5) - fraction) * Vector2(span)).round())
			_frame(_full, _center, span)
			_center = _full.region.get_center()
		_full.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var span := _full.region.size
		_center -= Vector2i((event.relative * Vector2(span) / _full.map_rect().size).round())
		_frame(_full, _center, span)
		_center = _full.region.get_center()
		_full.accept_event()

func _frame(view: MapView, center: Vector2i, span: Vector2i) -> void:
	span = span.clamp(Vector2i.ONE, _bounds)
	view.region = Rect2i((center - span / 2).clamp(Vector2i.ZERO, _bounds - span), span)
	view.queue_redraw()

func _remember(x: int, y: int) -> bool:
	var index := y * _bounds.x + x
	var tile := tile_world.get_tile(x, y)
	var sky := tile == TileWorld.T_EMPTY and tile_world.get_bg(x, y) == TileWorld.BG_NONE
	var value := 255 if sky else tile + 1
	if explored[index] == value: return false
	if explored[index] == 0: explored_count += 1
	explored[index] = value
	_image.set_pixel(x, y, Color("#67657a") if sky else _colors[tile])
	return true

func reveal_around(player_tile: Vector2i, extractions: Array, chests: Array, radius: int = 12) -> void:
	_player = player_tile
	var changed := false
	for y in range(maxi(0, _player.y - radius), mini(_bounds.y, _player.y + radius + 1)):
		for x in range(maxi(0, _player.x - radius), mini(_bounds.x, _player.x + radius + 1)):
			if Vector2i(x, y).distance_squared_to(_player) <= radius * radius and _remember(x, y):
				changed = true
	if changed: _texture.update(_image)
	var pins: Array[Dictionary] = []
	var names := PackedStringArray()
	for ext in extractions:
		var color := EXIT if ext.get("kind", "") == "lockpick_hatch" else SPECIAL_EXIT
		if not _raid and ext.get("kind", "") in ["shop", "coach", "gate"]:
			color = CHEST
		var label := str(ext.get("name", ext.get("label", "")))
		if _raid:
			match ext.get("kind", ""):
				"free_hatch": label += " · 免费 6 秒"
				"paid_cart": label += " · 2 秒"
				"no_bag_hatch": label += " · 4 秒"
				"power_gate": label += " · %s" % ("供电 %d 秒" % ceili(ext.power_left) if ext.get("power_left", 0.0) > 0 else "需合闸")
		if ext.get("active", false): label += "  撤离中"
		pins.append({"tile": tile_world.world_to_tile(ext.pos), "color": color, "label": label, "site": true})
		names.append(label)
	var sonar := _raid and GameState.has_chest_sonar_blessing()
	for chest in chests:
		if chest.opened: continue
		var pt := tile_world.world_to_tile(chest.pos)
		if not tile_world.in_bounds(pt.x, pt.y): continue
		var sensed: bool = GameState.divination_active_today and chest.cat in ["high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"]
		if explored[pt.y * _bounds.x + pt.x] != 0 or sonar or sensed:
			pins.append({"tile": pt, "color": PLAYER if sensed else CHEST, "label": str(chest.get("title", "宝箱"))})
	for view: MapView in [_mini, _full]:
		view.pins = pins
		view.player_tile = _player
		view.queue_redraw()
	_frame(_mini, _player, Vector2i(88, 58))
	if _raid:
		var effects := PackedStringArray()
		for effect in GameState.current_raid_modifiers: effects.append(effect.name)
		_sites.text = "撤离点\n" + "\n".join(names) + "\n\n今晚夜象\n" + " · ".join(effects)
		_info.text = "已探 %.1f%%  ·  红 人物    青 撤离点    金 宝箱" % (100.0 * explored_count / (_bounds.x * _bounds.y))
	else:
		_info.text = "红 人物    金 西门、商铺与驿站    青 工坊、仓库与升降井"

func _color_for_tile(tid: int) -> Color:
	match tid:
		TileWorld.T_EMPTY: return Color("#333042")
		TileWorld.T_GRASS: return Color("#80aa65")
		TileWorld.T_DIRT: return Color("#966849")
		TileWorld.T_STONE: return Color("#776e82")
		TileWorld.T_MOSS_COBBLE: return Color("#606d72")
		TileWorld.T_DUNGEON_BRICK: return Color("#52667c")
		TileWorld.T_FUNGAL_ROCK: return Color("#49878e")
		TileWorld.T_ABYSS_OBSIDIAN: return Color("#783d53")
		TileWorld.T_ORE_COPPER: return Color("#d28256")
		TileWorld.T_ORE_IRON: return Color("#b2a8a8")
		TileWorld.T_ORE_MITHRIL: return Color("#72c6cf")
		TileWorld.T_ORE_GOLD: return Color("#ebc76c")
		TileWorld.T_ORE_BLOODSTONE: return Color("#eb7888")
		TileWorld.T_TORCH, TileWorld.T_LANTERN: return Color("#ebc780")
		TileWorld.T_BEDROCK: return Color("#474351")
	return Color("#8b7969")
