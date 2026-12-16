class_name RaidMapOverlay
extends CanvasLayer
## Both map views share a compact, one-pixel-per-tile survey texture.

signal full_map_changed

const FOG := Color("#201c2a")
const PLAYER := Color("#ff6778")
const SPECIAL_EXIT := Color("#8ce6eb")
const CHEST := Color("#f6cf71")
const SURVEY_MARKS := preload("res://assets/sprites/ui/mine_survey_marks.png")
const MARK_KINDS := ["free_hatch", "paid_cart", "no_bag_hatch", "power_gate", "abyss_altar", "power_switch", "chest", "opened"]
const MARK_SIZE := Vector2(11, 11)

class Bearing extends Control:
	var direction := Vector2.ZERO

	func _draw() -> void:
		var at := (size * 0.5).floor()
		if direction.is_zero_approx():
			draw_rect(Rect2(at - Vector2(4,4),Vector2(9,9)),InventorySkin.SAFE,false)
			draw_rect(Rect2(at - Vector2.ONE,Vector2(3,3)),InventorySkin.SAFE)
			return
		var unit := Vector2.RIGHT.rotated(snappedf(direction.angle(), PI / 4.0))
		var tip := (at + unit * 5).round()
		draw_line((at - unit * 4).round(), tip, InventorySkin.GOLD, 2)
		for side: int in [-1, 1]:
			draw_line(tip, (tip - unit * 4 + unit.orthogonal() * 3 * side).round(), InventorySkin.GOLD, 2)

class MapView extends Control:
	var region := Rect2i(0, 0, 1, 1)
	var texture: ImageTexture
	var pins: Array[Dictionary] = []
	var player_tile: Vector2i
	var guide_id := ""
	var goal_id := ""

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
		var active: Dictionary = {}
		for pin in pins:
			if not guide_id.is_empty() and pin.get("id", "") == guide_id:
				active = pin
			else:
				_draw_pin(pin, rect)
		if not active.is_empty(): _draw_pin(active, rect)

		var at := view_point(player_tile).floor()
		if rect.grow(-2).has_point(at):
			# Leave the destination readable when the player stands on its marker.
			if not active.is_empty() and rect.grow(-10).has_point(at) and at.distance_to(view_point(active.tile)) < 6.0:
				InventorySkin.corners(self,Rect2(at-Vector2(10,10),Vector2(21,21)),PLAYER)
			else:
				draw_rect(Rect2(at - Vector2(2,2), Vector2(5,5)), InventorySkin.INK)
				draw_rect(Rect2(at - Vector2.ONE,Vector2(3,3)), PLAYER)

	func _draw_pin(pin: Dictionary, rect: Rect2) -> void:
		var at := view_point(pin.tile).floor()
		if not rect.has_point(at):
			if guide_id.is_empty() or pin.get("id","")!=guide_id: return
			var direction := at-rect.get_center()
			var extent := rect.size*.5-Vector2(10,10)
			at=(rect.get_center()+direction/maxf(absf(direction.x)/extent.x,absf(direction.y)/extent.y)).round()
			draw_line(at,at+direction.normalized()*10,InventorySkin.GOLD,2)
		if pin.get("icon") == null:
			draw_rect(Rect2(at - Vector2(2, 0), Vector2(5, 2)), pin.color)
			draw_rect(Rect2(at - Vector2(1, 2), Vector2(3, 2)), pin.color)
			return
		var id: String = pin.get("id", "")
		if not guide_id.is_empty() and id == guide_id:
			var badge := Rect2(at - Vector2(8, 8), Vector2(17, 17))
			draw_rect(badge, Color(InventorySkin.INK, 0.97))
			InventorySkin.corners(self, badge, InventorySkin.GOLD)
		elif not goal_id.is_empty() and id == goal_id:
			InventorySkin.corners(self, Rect2(at - Vector2(6, 6), Vector2(13, 13)), SPECIAL_EXIT)
		draw_texture(pin.icon, at - Vector2(5, 5), pin.get("tint", Color.WHITE))
		if pin.get("sensed", false): draw_rect(Rect2(at + Vector2(2, -4), Vector2(2, 2)), PLAYER)

	func pin_at(at: Vector2, routes_only := false) -> Dictionary:
		if not map_rect().has_point(at): return {}
		var nearest := {}
		var best := 36.0
		for i in range(pins.size() - 1, -1, -1):
			var pin := pins[i]
			if routes_only and str(pin.get("route", "")).is_empty(): continue
			var point := view_point(pin.tile)
			var distance := at.distance_squared_to(point)
			if distance < best and map_rect().has_point(point):
				best = distance
				nearest = pin
		return nearest

	func _get_tooltip(at: Vector2) -> String:
		return pin_at(at).get("label", "")

var tile_world: TileWorld
var explored := PackedByteArray()
var explored_count := 0
var full_map_open := false
var _raid: bool
var _bounds: Vector2i
var district_column := 0
var _district_counts := [0,0]

func _district() -> Rect2i:
	if district_column==0: return Rect2i(Vector2i.ZERO,_bounds)
	if _player.x<district_column: return Rect2i(0,0,district_column,_bounds.y)
	return Rect2i(district_column,20,_bounds.x-district_column,120)

var _image: Image
var _texture: ImageTexture
var _colors: Array[Color] = []
var _mini: MapView
var _full: MapView
var _mini_frame: PanelContainer
var _panel: PanelContainer
var _info: Label
var _icons := {}
var _routes := {}
var _return_gate := {}
var _route_list: VBoxContainer
var _route_widgets := {}
var _keep_order := false
var _zoom_label: Label
var _auto: Button
var _route_note: Label
var _night: Label
var _journal: VBoxContainer
var _journal_button: Button
var _compass: PanelContainer
var _bearing: Bearing
var _guide_icon: TextureRect
var _guide_label: Label
var tracked_exit := ""
var _guide_id := ""
var _player := Vector2i.ZERO
var _center := Vector2i.ZERO
var _zoom := 1
var _dragging := false
var _drag_origin := Vector2.ZERO
var _drag_center := Vector2i.ZERO
var _panned := false

func setup(world: TileWorld, is_raid: bool = true) -> void:
	tile_world = world
	_bounds = Vector2i(world.width, world.height)
	_raid = is_raid
	explored.resize(_bounds.x * _bounds.y)
	_image = Image.create_empty(_bounds.x, _bounds.y, false, Image.FORMAT_RGB8)
	_image.fill(FOG)
	_texture = ImageTexture.create_from_image(_image)
	for tile in range(TileWorld.T_BRICK_PLATFORM + 1):
		_colors.append(_color_for_tile(tile))
	if _raid:
		for i in MARK_KINDS.size():
			var icon := AtlasTexture.new()
			icon.atlas = SURVEY_MARKS
			icon.region = Rect2(Vector2(i * MARK_SIZE.x, 0), MARK_SIZE)
			icon.filter_clip = true
			_icons[MARK_KINDS[i]] = icon
		_icons["mine_camp"] = InventorySkin.symbol("stash")
	layer = 22
	_build_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mini_frame = InventorySkin.panel()
	root.add_child(_mini_frame)
	_mini_frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_mini_frame.offset_left = -100
	_mini_frame.offset_right = -6
	_mini_frame.offset_top = 6
	_mini_frame.offset_bottom = 71
	_mini_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_frame.visible = _raid
	_mini = MapView.new()
	_mini.clip_contents = true
	_mini.texture = _texture
	_mini.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_frame.add_child(_mini)

	if _raid:
		_compass = PanelContainer.new()
		root.add_child(_compass)
		_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_compass.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.INK, InventorySkin.LINE, 4, 1))
		_compass.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_compass.offset_right = -6
		_compass.offset_left = -6
		_compass.offset_top = 73
		_compass.offset_bottom = 73
		_compass.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		var compass_row := InventorySkin.row(_compass, 3)
		compass_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bearing = Bearing.new()
		_bearing.custom_minimum_size = Vector2(13, 13)
		_bearing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		compass_row.add_child(_bearing)
		_guide_icon = InventorySkin.picture(compass_row, null, MARK_SIZE)
		_guide_label = InventorySkin.label(compass_row, "", InventorySkin.PAPER)

	_panel = InventorySkin.panel()
	root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -278 if _raid else -249
	_panel.offset_right = 278 if _raid else 249
	_panel.offset_top = -143
	_panel.offset_bottom = 143
	_panel.hide()
	var stack := VBoxContainer.new()
	_panel.add_child(stack)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var title := InventorySkin.label(bar, "矿道勘测图" if _raid else "领地地图", InventorySkin.GOLD)
	InventorySkin.menu_caption(title)
	if _raid:
		title.tooltip_text = "%s · 种子 %d" % [RaidRoutes.ROUTES[GameState.raid_route].name, GameState.current_raid_seed]
		title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zoom_label = InventorySkin.label(bar,"×1",InventorySkin.SILVER)
	for spec in [["−", -1], ["＋", 1], ["定位", 2], ["全图", 3]]:
		var btn := InventorySkin.action(bar, spec[0], _map_action.bind(int(spec[1])))
		btn.accessibility_name = {-1:"缩小地图",1:"放大地图",2:"定位玩家",3:"查看全图"}[int(spec[1])]
	var close := InventorySkin.close_button(bar,toggle_full_map,"关闭地图 · M")
	InventorySkin.rule(stack)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(main)
	_full = MapView.new()
	_full.clip_contents = true
	_full.texture = _texture
	_full.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full.gui_input.connect(_map_input)
	main.add_child(_full)
	if _raid:
		var inset := PanelContainer.new()
		inset.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.WELL,InventorySkin.LINE,5,4))
		main.add_child(inset)
		var side := InventorySkin.column(inset, 3)
		side.custom_minimum_size.x = 248 if Loc.is_english() else 211
		var rail := InventorySkin.column(side,3)
		var journal_scroll := ScrollContainer.new()
		journal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		journal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		journal_scroll.focus_mode = Control.FOCUS_ALL
		journal_scroll.accessibility_name = "本趟矿井见闻"
		side.add_child(journal_scroll)
		_journal = InventorySkin.column(journal_scroll,4)
		_journal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_journal_button = InventorySkin.disclosure(bar,"见闻",journal_scroll,"阅读本趟发现的残页和对话")
		bar.move_child(_journal_button,1)
		_journal_button.toggled.connect(func(on: bool):
			rail.visible = not on
			if on: _journal_button.remove_theme_color_override("font_color"))
		var heading := InventorySkin.row(rail)
		var routes_title := InventorySkin.label(heading, "撤离路线", InventorySkin.GOLD)
		InventorySkin.menu_caption(routes_title)
		routes_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_auto = InventorySkin.action(heading, "就近推荐", _track.bind(""))
		_auto.toggle_mode = true
		_auto.tooltip_text = "按直线距离推荐当前可用的出口"
		_route_list = InventorySkin.column(rail, 2)
		InventorySkin.rule(rail)
		_route_note = InventorySkin.label(rail, "", InventorySkin.PAPER)
		_route_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_night = InventorySkin.label(rail, "", InventorySkin.MUTED)
		_night.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_night.add_theme_font_size_override("font_size", 9)
	InventorySkin.rule(stack)
	var foot := InventorySkin.row(stack, 4)
	bar.move_child(close,-1)
	_info = InventorySkin.label(foot, "", InventorySkin.SILVER)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _raid:
		InventorySkin.picture(foot, _icons.chest, MARK_SIZE)
		InventorySkin.label(foot, "未搜", InventorySkin.SILVER)
		InventorySkin.picture(foot, _icons.opened, MARK_SIZE)
		InventorySkin.label(foot, "有余货", InventorySkin.SILVER)
		InventorySkin.picture(foot, _icons.mine_camp, MARK_SIZE)
		InventorySkin.label(foot, "营地", InventorySkin.SILVER)

func record_note(speaker: String, words: String, ink: Color) -> void:
	if _journal == null or words.is_empty(): return
	var entry := InventorySkin.column(_journal,1)
	_journal.move_child(entry,0)
	InventorySkin.label(entry,speaker,ink)
	var line := InventorySkin.label(entry,words,InventorySkin.SILVER)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.rule(entry)
	if not _journal.is_visible_in_tree(): _journal_button.add_theme_color_override("font_color",InventorySkin.GOLD)


func toggle_full_map() -> void:
	full_map_open = not full_map_open
	_panel.visible = full_map_open
	_mini_frame.visible = _raid and not full_map_open
	if _raid: _compass.visible = not full_map_open and not _guide_id.is_empty()
	_dragging = false
	if full_map_open:
		_keep_order=false
		if _raid: _journal_button.button_pressed = false
		if not _raid: _survey_estate()
		else: _update_guidance()
		_map_action(3)
		AudioManager.play_sfx("sfx_page",-7.0,0.04)
		if _raid:
			var focused: Button = _route_widgets[tracked_exit].button if _route_widgets.has(tracked_exit) else _auto
			focused.grab_focus()
	full_map_changed.emit()

func _survey_estate() -> void:
	for y in range(_bounds.y):
		for x in range(_bounds.x):
			_remember(x, y)
	_texture.update(_image)

func _map_action(action: int) -> void:
	var previous := _zoom
	match action:
		-1: _zoom = maxi(1, _zoom / 2)
		1: _zoom = mini(8, _zoom * 2)
		2:
			_center = _player
			_zoom = 2
		3:
			_center = _district().get_center()
			_zoom = 1
		4:
			toggle_full_map()
			return
	_zoom_label.text = "×%d" % _zoom
	if previous != _zoom and action != 3: UiFeedback.focus_tick()
	_frame(_full, _center, _district().size / _zoom)
	_center = _full.region.get_center()

func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drag_origin = event.position
				_drag_center = _center
				_panned = false
			elif _raid and _dragging and not _panned:
				var pin := _full.pin_at(event.position, true)
				if not pin.is_empty(): _track(pin.route)
			_dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var rect := _full.map_rect()
			var fraction: Vector2 = (event.position - rect.position) / rect.size
			var anchor := Vector2(_full.region.position) + fraction * Vector2(_full.region.size)
			_zoom = mini(8, _zoom * 2) if event.button_index == MOUSE_BUTTON_WHEEL_UP else maxi(1, _zoom / 2)
			var span := _district().size / _zoom
			if span == _full.region.size: return
			_zoom_label.text = "×%d" % _zoom
			UiFeedback.focus_tick()
			_center = Vector2i((anchor + (Vector2(0.5, 0.5) - fraction) * Vector2(span)).round())
			_frame(_full, _center, span)
			_center = _full.region.get_center()
		_full.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var movement: Vector2 = event.position - _drag_origin
		if movement.length_squared() < 9 and not _panned: return
		_panned = true
		var span := _full.region.size
		_center = _drag_center - Vector2i((movement * Vector2(span) / _full.map_rect().size).round())
		_frame(_full, _center, span)
		_center = _full.region.get_center()
		_full.accept_event()

func _frame(view: MapView, center: Vector2i, span: Vector2i) -> void:
	var area := _district()
	span = span.clamp(Vector2i.ONE, area.size)
	view.region = Rect2i((center - span / 2).clamp(area.position, area.end - span), span)
	view.queue_redraw()

func _remember(x: int, y: int) -> bool:
	var index := y * _bounds.x + x
	var tile := tile_world.get_tile(x, y)
	var sky := tile == TileWorld.T_EMPTY and tile_world.get_bg(x, y) == TileWorld.BG_NONE
	var value := 255 if sky else tile + 1
	if explored[index] == value: return false
	if explored[index] == 0:
		explored_count += 1
		_district_counts[int(district_column>0 and x>=district_column)]+=1
	explored[index] = value
	_image.set_pixel(x, y, Color("#67657a") if sky else _colors[tile])
	return true

func reveal_around(player_tile: Vector2i, extractions: Array, chests: Array, radius: int = 12) -> void:
	_player = player_tile
	var changed := false
	var eye := player_tile + Vector2i.UP
	if tile_world.sight != null:
		radius = mini(radius, ceili(tile_world.sight.reveal_radius) + maxi(0,radius-12))
	for y in range(maxi(0, _player.y - radius), mini(_bounds.y, _player.y + radius + 1)):
		for x in range(maxi(0, _player.x - radius), mini(_bounds.x, _player.x + radius + 1)):
			var at := Vector2i(x,y)
			if at.distance_squared_to(_player) > radius * radius: continue
			if tile_world.sight != null and not tile_world.sight.surveys(tile_world,eye,at): continue
			if _remember(x,y):
				changed = true
	if changed: _texture.update(_image)
	var pins: Array[Dictionary] = []
	var sonar := _raid and GameState.has_chest_sonar_blessing()
	var trail := GameState.Journey.target() if _raid else ""
	var site := GameState.Journal.trail() if _raid else -1
	if _raid and trail.is_empty(): trail=GameState.Journal.wanted()
	var wanted := ItemDB.get_item(trail) if not trail.is_empty() else {}
	for chest in chests:
		if MineContainerCatalog.is_concealed(tile_world, chest): continue
		var pt := tile_world.world_to_tile(chest.pos)
		if not tile_world.in_bounds(pt.x, pt.y): continue
		if not _district().has_point(pt): continue
		var known: bool = chest.opened
		var remaining := 0
		if known:
			var stock: GridInventory = chest.container
			remaining = stock.items.size()
			if remaining == 0: continue
		var sensed: bool = not known and (chest.get("guild",false) or (GameState.divination_active_today and chest.cat in ["high", "locked_safe", "locked_vault", "puzzle_vault", "boss_room"]))
		var seen := pt + Vector2i.UP if tile_world.sight != null and pt.y>0 else pt
		if not known and explored[seen.y * _bounds.x + seen.x] == 0 and not sonar and not sensed: continue
		var label := str(chest.get("title", "宝箱"))
		if known: label += " · 余 %d 组" % remaining
		# Highlight possible sources only. Never inspect a sealed inventory or unmask fog.
		var marker := Color.WHITE
		if not known and site>=0 and int(chest.get("profile",-1))==site:
			marker=Color("#72dfc0")
			label+=" · "+Loc.t("调查")
		elif not known and wanted.has("museum_source") and wanted.has("museum_depths"):
			var source := ItemDB.MineCollectibles.chest_source(chest.cat,chest.title)
			var depth := 3 if pt.y>=AbyssRaidScene.ABYSS_Y else (2 if pt.y>=AbyssRaidScene.CAVERN_Y else 1)
			if source==wanted.museum_source and depth in wanted.museum_depths:
				marker = Color("#ffb240")
				label += " · 心愿货源"
		pins.append({"tile": pt, "label": label, "icon": _icons.get("opened" if known else "chest"), "sensed": sensed,"tint":marker})
	_routes.clear()
	_return_gate.clear()
	for ext in extractions:
		var tile := tile_world.world_to_tile(ext.pos)
		var label := str(ext.get("name", ext.get("label", "")))
		var kind: String = ext.get("kind", "")
		if not _raid:
			pins.append({"tile":tile, "label":label, "color":CHEST if kind in ["shop","coach","gate"] else SPECIAL_EXIT})
			continue
		if not _district().has_point(tile): continue
		if kind=="passage":
			if ext.get("return_gate",false) and (_return_gate.is_empty() or tile.distance_squared_to(_player)<_return_gate.tile.distance_squared_to(_player)):
				_return_gate={"tile":tile,"kind":"passage","name":label}
			pins.append({"tile":tile,"label":label,"color":Color("#94ebe2")})
			continue
		if kind == "boss_gate":
			if tile_world.in_bounds(tile.x,tile.y) and explored[tile.y * _bounds.x + tile.x] != 0:
				var open := GameState.day >= int(ext.opens)
				var cleared: bool = ext.get("cleared",false)
				var detail_text := " · 第 %d 天苏醒" % int(ext.opens)
				if open: detail_text = " · 已讨伐" if cleared else " · 首领关"
				pins.append({"tile":tile, "label":label + detail_text,
					"color":Color("#cdbd96") if cleared else (Color("#ef9c83") if open else Color("#8a8594"))})
			continue
		var id: String = ext.get("id", "")
		if id.is_empty() or not _icons.has(kind): continue
		if kind == "mine_camp" and (not tile_world.in_bounds(tile.x,tile.y) or explored[tile.y * _bounds.x + tile.x] == 0): continue
		var route: Dictionary = ext.duplicate()
		route.tile = tile
		_routes[id] = route
		var ready: bool = route.get("ready", true)
		var detail: String = route.get("detail", "")
		var tooltip := label if detail.is_empty() else label + "\n" + detail
		pins.append({"tile":tile, "label":tooltip, "icon":_icons[kind], "id":id,
			"route":route.get("route", id), "tint":Color.WHITE if ready else Color("#b3a7ad")})
	for view: MapView in [_mini, _full]:
		view.pins = pins
		view.player_tile = _player
		view.queue_redraw()
	_frame(_mini, _player, Vector2i(88, 58))
	if _raid:
		_update_guidance()
		_info.text = "已探 %.1f%%" % (100.0 * _district_counts[int(_district().position.x>0)] / _district().get_area())
		_info.tooltip_text = "点选标记可追踪撤离点"
		_info.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		_info.text = "红 人物    金 西门、商铺与驿站    青 工坊、仓库与升降井"


func _track(id: String) -> void:
	if not id.is_empty() and not _routes.has(id): return
	var previous := tracked_exit
	tracked_exit = "" if id == tracked_exit else id
	if previous != tracked_exit and full_map_open:
		AudioManager.play_sfx("sfx_survey_pin" if not tracked_exit.is_empty() else "sfx_page",-7.0,0.025)
	_update_guidance()


func _update_guidance() -> void:
	if not _routes.has(tracked_exit): tracked_exit = ""
	var choice: Dictionary = _routes.get(tracked_exit, {})
	if choice.is_empty():
		var best := INF
		var fallback: Dictionary = {}
		for route: Dictionary in _routes.values():
			if route.kind in ["power_switch","mine_camp"]: continue
			if not route.get("ready", true):
				if route.kind == "no_bag_hatch" and (fallback.is_empty() or _player.distance_squared_to(route.tile) < _player.distance_squared_to(fallback.tile)):
					fallback = route
				continue
			var distance := _player.distance_squared_to(route.tile)
			if distance < best:
				best = distance
				choice = route
		if choice.is_empty(): choice = fallback if _return_gate.is_empty() else _return_gate
	var target: Dictionary = _routes.get(choice.get("via", ""), choice)
	_guide_id = target.get("id", "")
	for view: MapView in [_mini, _full]:
		view.guide_id = _guide_id
		view.goal_id = tracked_exit
		view.queue_redraw()
	_compass.visible = not full_map_open and not target.is_empty()
	if not target.is_empty():
		var offset := Vector2(Vector2i(target.tile) - _player)
		_bearing.direction = offset
		_bearing.queue_redraw()
		_guide_icon.texture = InventorySkin.symbol("lantern") if target.kind=="passage" else _icons[target.kind]
		var distance := "%d m" % roundi(offset.length())
		var condition := str(target.get("detail",""))
		if target.get("ready",true) and target.kind=="paid_cart": condition=condition.get_slice(" · ",0)
		elif target.get("ready",true) and target.kind!="power_gate" and target.kind!="power_switch": condition=""
		if target.kind=="passage": condition=Loc.t(target.name)
		_guide_label.text = distance if condition.is_empty() else "%s  %s" % [condition,distance]
		var arrived: bool = offset.is_zero_approx() and target.get("ready",true)
		_guide_label.add_theme_color_override("font_color",InventorySkin.SAFE if arrived else InventorySkin.PAPER)
		_guide_label.mouse_filter = Control.MOUSE_FILTER_PASS
		_guide_label.tooltip_text = "%s · %s" % [str(target.name),str(target.get("detail",""))]
		_guide_label.accessibility_name = "%s · %s" % [_guide_label.tooltip_text,distance]
	if full_map_open:
		_route_note.text = choice.get("hint", "")
		_update_route_list(str(choice.get("id", "")))


func _update_route_list(featured: String) -> void:
	for id: String in _route_widgets.keys():
		if _routes.has(id): continue
		var old: Button = _route_widgets[id].button
		_route_list.remove_child(old)
		old.queue_free()
		_route_widgets.erase(id)
	var routes := _routes.values()
	routes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if _keep_order and full_map_open and _route_widgets.size()==routes.size() and _route_widgets.has(a.id) and _route_widgets.has(b.id):
			return _route_widgets[a.id].button.get_index()<_route_widgets[b.id].button.get_index()
		if a.id == featured or b.id == featured: return a.id == featured and b.id != featured
		if a.get("ready",true)!=b.get("ready",true): return a.get("ready",true)
		return int(a.get("depth", 0)) < int(b.get("depth", 0)))
	var row_index := 0
	for route: Dictionary in routes:
		if route.kind in ["power_switch","mine_camp"]: continue
		var id: String = route.id
		if not _route_widgets.has(id):
			var button := InventorySkin.action(_route_list, "", _track.bind(id))
			button.toggle_mode = true
			button.custom_minimum_size.y = 18 if Loc.is_english() else 20
			var row := InventorySkin.row(button, 4)
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			row.offset_left = 5
			row.offset_right = -5
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			InventorySkin.picture(row, _icons[route.kind], MARK_SIZE)
			var name_label := InventorySkin.label(row, "")
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var detail := InventorySkin.label(row, "")
			detail.add_theme_font_size_override("font_size", 9)
			_route_widgets[id] = {"button":button, "name_label":name_label, "detail":detail}
		var widgets: Dictionary = _route_widgets[id]
		var button: Button = widgets.button
		if button.get_index() != row_index: _route_list.move_child(button, row_index)
		row_index += 1
		var active := id == featured
		if widgets.get("featured") != active:
			widgets.featured = active
			preload("res://scripts/ui/style_c.gd").nav(button, active, true)
		button.set_pressed_no_signal(id == tracked_exit)
		var name_text := "%d m  %s" % [int(route.get("depth", 0)), Loc.t(route.get("short_name", route.name))]
		for other: Dictionary in routes:
			if other.id!=route.id and other.name==route.name:
				name_text=("← " if route.tile.x<_player.x else "→ ")+name_text
				break
		widgets.name_label.text = name_text
		widgets.name_label.add_theme_color_override("font_color", InventorySkin.GOLD if active else InventorySkin.PAPER)
		widgets.detail.text = Loc.t(route.get("detail", ""))
		widgets.detail.add_theme_color_override("font_color", InventorySkin.SAFE if route.get("ready", true) else InventorySkin.MUTED)
		widgets.button.tooltip_text = Loc.t(route.name) + " · " + str(widgets.detail.text)
		var status := Loc.t("已追踪" if id == tracked_exit else "推荐出口") + " · " if active else ""
		widgets.button.accessibility_name = status + name_text + " · " + str(widgets.detail.text)
	var previous:=_auto
	for row:Button in _route_list.get_children():
		previous.focus_neighbor_bottom=previous.get_path_to(row)
		row.focus_neighbor_top=row.get_path_to(previous)
		previous=row
	previous.focus_neighbor_bottom=previous.get_path_to(_auto)
	_auto.focus_neighbor_top=_auto.get_path_to(previous)
	_keep_order=full_map_open
	_auto.set_pressed_no_signal(tracked_exit.is_empty())
	var effects := PackedStringArray()
	for effect in GameState.current_raid_modifiers: effects.append(effect.name)
	_night.visible = not effects.is_empty()
	_night.text = "夜象 · " + " · ".join(effects)


func _color_for_tile(tid: int) -> Color:
	match tid:
		TileWorld.T_EMPTY: return Color("#333042")
		TileWorld.T_GRASS: return Color("#80aa65")
		TileWorld.T_DIRT: return Color("#966849")
		TileWorld.T_STONE: return Color("#776e82")
		TileWorld.T_MOSS_COBBLE: return Color("#606d72")
		TileWorld.T_DUNGEON_BRICK: return Color("#52667c")
		TileWorld.T_BRICK_PLATFORM: return Color("#b4a19c")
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
