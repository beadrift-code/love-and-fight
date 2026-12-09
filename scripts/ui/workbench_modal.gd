class_name WorkbenchModal
extends CanvasLayer
## Equipment, commissions, trophies and raid supplies in the estate workshop.

signal closed
var current_tab := 0
var _tab_btns: Array[Button] = []
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _status_lbl: Label
var _restock_button: Button
var _museum_page := 0
var _museum_collected_only := false
var _museum_rarity := 0
var _museum_depth := 0
var _museum_source := ""
var _museum_selected := ""
var _show_pedestals := false
const MUSEUM_PAGE_SIZE := 6
var _balance_box: HBoxContainer


func _ready() -> void:
	layer = 33
	hide()
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.08, 0.45)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -286
	panel.offset_right = 286
	panel.offset_top = -153
	panel.offset_bottom = 153
	var body := InventorySkin.column(panel, 5)
	var header := InventorySkin.row(body, 5)
	for title: String in ["锻造", "悬赏", "陈列", "补给"]:
		_tab_btns.append(InventorySkin.action(header, title, open_tab.bind(_tab_btns.size())))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(space)
	_balance_box = InventorySkin.money_box(header, GameState.gold)
	var close := InventorySkin.action(header, "×", close_modal)
	close.tooltip_text = "关闭 · Esc"
	close.accessibility_name = "关闭工坊"
	InventorySkin.rule(body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_list_box = InventorySkin.column(_scroll, 4)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl = InventorySkin.label(body, "", InventorySkin.SAFE)
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_PASS


func open_tab(idx := 0) -> void:
	current_tab = clampi(idx, 0, 3)
	_scroll.scroll_vertical = 0
	_status_lbl.text = ""
	show()
	refresh_ui()


func close_modal() -> void:
	hide()
	closed.emit()


func refresh_ui() -> void:
	for n in _list_box.get_children():
		_list_box.remove_child(n)
		n.queue_free()
	InventorySkin.set_money_box(_balance_box, GameState.gold)
	for i in _tab_btns.size():
		var tab := _tab_btns[i]
		tab.add_theme_stylebox_override("normal", InventorySkin.flat(InventorySkin.TILE, InventorySkin.GOLD if i == current_tab else InventorySkin.LINE, 8, 2))
		tab.add_theme_color_override("font_color", InventorySkin.GOLD if i == current_tab else InventorySkin.SILVER)
	match current_tab:
		0: _forge()
		1: _bounties()
		2: _trophies()
		3: _restock()


func _card(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.WELL, InventorySkin.LINE, 5, 3))
	parent.add_child(panel)
	return panel


func _result(res: Dictionary, sound: String) -> void:
	if res.get("ok", false): AudioManager.play_sfx(sound, -4.0, 0.08)
	_status_lbl.text = str(res.get("msg", ""))
	_status_lbl.tooltip_text = _status_lbl.text
	refresh_ui()


func _ingredient(row: Control, id: String, qty: int) -> void:
	var have := GameState.count_all_owned(id)
	InventorySkin.picture(row, InventorySkin.item_icon(id), Vector2(16,16), "%s　%d / %d" % [ItemDB.get_item(id).name, have, qty])
	InventorySkin.label(row, "×%d" % qty, InventorySkin.SILVER if have >= qty else InventorySkin.DANGER)


func _forge() -> void:
	var weapon := GameState.equipped_weapon
	var equipped := InventorySkin.row(_list_box)
	InventorySkin.picture(equipped, InventorySkin.item_icon(weapon), Vector2(26,21))
	InventorySkin.label(equipped, ItemDB.get_item(weapon).get("name","主手"), InventorySkin.GOLD)
	for id: String in ItemDB.WEAPON_MODS:
		var mod: Dictionary = ItemDB.WEAPON_MODS[id]
		var installed := GameState.has_weapon_mod(weapon, id)
		var card_col := InventorySkin.column(_card(_list_box), 2)
		var top_row := InventorySkin.row(card_col, 6)
		var name_lbl := InventorySkin.label(top_row, mod.name, InventorySkin.GOLD if not installed else InventorySkin.SAFE)
		var eff_lbl := InventorySkin.label(top_row, str(mod.desc), InventorySkin.MUTED)
		eff_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eff_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var bot_row := InventorySkin.row(card_col, 6)
		for ore: String in mod.cost_ores: _ingredient(bot_row, ore, mod.cost_ores[ore])
		var sp_m := Control.new()
		sp_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_row.add_child(sp_m)
		InventorySkin.money_box(bot_row, int(mod.cost_gold))
		var button := InventorySkin.action(bot_row, "已安装" if installed else "安装", func(): _result(GameState.install_weapon_mod(weapon,id),"sfx_parry"))
		button.tooltip_text = mod.desc
		button.disabled = installed
	InventorySkin.heading(_list_box, "pickaxe", "配方")
	for id: String in GameState.ORE_RECIPES:
		var recipe: Dictionary = GameState.ORE_RECIPES[id]
		var row := InventorySkin.row(_card(_list_box))
		InventorySkin.picture(row, InventorySkin.item_icon(recipe.out), Vector2(25,21))
		var title := InventorySkin.label(row, "%s ×%d" % [ItemDB.get_item(recipe.out).name,recipe.qty])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ore: String in recipe.ores: _ingredient(row, ore, recipe.ores[ore])
		InventorySkin.action(row, "锻造", func(): _result(GameState.craft_supply_from_ores(id),"sfx_coin"))


func _bounties() -> void:
	for i in GameState.active_quests.size():
		var q: Dictionary = GameState.active_quests[i]
		var done: bool = q.progress >= q.target
		var row := InventorySkin.row(_card(_list_box), 8)
		var portrait := AtlasTexture.new()
		portrait.atlas = preload("res://assets/sprites/portraits/market_merchants.png")
		var side := portrait.atlas.get_height()
		portrait.region = Rect2(int(ShopModal.STORES[q.merchant][2])*side,0,side,side)
		InventorySkin.picture(row, portrait, Vector2(38,38), ShopModal.STORES[q.merchant][0])
		var progress := InventorySkin.column(row, 2)
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.label(progress, q.title)
		var lower := InventorySkin.row(progress)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(90,5)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = q.target
		bar.value = q.progress
		bar.add_theme_stylebox_override("background", InventorySkin.flat(InventorySkin.INK,InventorySkin.LINE,0,0))
		bar.add_theme_stylebox_override("fill", InventorySkin.flat(InventorySkin.SAFE,InventorySkin.SAFE,0,0))
		lower.add_child(bar)
		InventorySkin.label(lower,"%d/%d" % [q.progress,q.target],InventorySkin.SILVER)
		InventorySkin.picture(row, InventorySkin.item_icon(q.reward_item), Vector2(28,28), ItemDB.get_item(q.reward_item).name)
		InventorySkin.heading(row, "coin", str(q.reward_gold))
		var button := InventorySkin.action(row, "已领取" if q.claimed else ("领取" if done else "进行中"),func(): _result(GameState.claim_quest_reward(i),"sfx_bell"))
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.disabled = q.claimed or not done


func _trophies() -> void:
	var header := InventorySkin.row(_list_box, 6)
	var ids := ItemDB.get_items_by_cat("loot")
	var museum_title := InventorySkin.heading(header, "stash", "古堡藏品图鉴　%d / %d" % [GameState.museum_collection.size(), ids.size()])
	museum_title.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InventorySkin.action(header, "图鉴" if _show_pedestals else "陈列架", func():
		_show_pedestals = not _show_pedestals
		refresh_ui())
	if not _show_pedestals:
		if _museum_selected.is_empty(): _museum_cards(ids)
		else: _inspect_collectible(_museum_selected)
		return
	for id: String in ["relic_heart_of_moon","relic_painting","relic_idol","relic_chalice","relic_abyss_core"]:
		var d := ItemDB.get_item(id)
		var owned := GameState.count_all_owned(id)
		var mounted := GameState.displayed_trophies.has(id)
		var row := InventorySkin.row(_card(_list_box), 8)
		var display := ItemDB.furnishing_for_relic(id)
		var art := InventorySkin.item_preview(id) if display.is_empty() else InventorySkin.furniture_preview(display)
		InventorySkin.picture(row, art, Vector2(42,32), d.desc)
		var title := InventorySkin.label(row, d.name, ItemDB.get_item_color(id))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.heading(row, "coin", str(d.sell_value))
		InventorySkin.label(row, "×%d" % owned, InventorySkin.SILVER)
		var button := InventorySkin.action(row, "已陈列" if mounted else "上架",func(): _result(GameState.mount_trophy_to_pedestal(id),"sfx_reveal_high"))
		button.disabled = mounted or owned <= 0
	var counts := InventorySkin.row(_list_box)
	InventorySkin.heading(counts,"search","已鉴定 %d/%d" % [GameState.discovered_items.size(),ItemDB.ITEMS.size()])
	InventorySkin.label(counts,"已讨伐 %d 种" % GameState.discovered_mobs.size(),InventorySkin.SILVER)


func _museum_cards(ids: Array[String]) -> void:
	var filters := InventorySkin.row(_list_box, 4)
	var grades := PackedStringArray(["全部品质"])
	for rank in range(1, 7): grades.append(ItemDB.get_rarity_info(rank).name)
	var grade := _museum_filter(filters, grades, _museum_rarity, func(i: int):
		_museum_rarity = i
		_museum_refilter())
	if _museum_rarity: grade.add_theme_color_override("font_color", ItemDB.get_rarity_info(_museum_rarity).color)
	_museum_filter(filters, PackedStringArray(["全部矿层", "浅层", "中层", "深层"]), _museum_depth, func(i: int):
		_museum_depth = i
		_museum_refilter())
	var sources := PackedStringArray([""])
	sources.append_array(PackedStringArray(ItemDB.MineCollectibles.SOURCES.keys()))
	var titles := PackedStringArray(["全部容器"])
	for key in ItemDB.MineCollectibles.SOURCES: titles.append(ItemDB.MineCollectibles.SOURCES[key])
	_museum_filter(filters, titles, sources.find(_museum_source), func(i: int):
		_museum_source = sources[i]
		_museum_refilter())
	InventorySkin.action(filters, "已带回" if _museum_collected_only else "全部藏品", func():
		_museum_collected_only = not _museum_collected_only
		_museum_refilter())
	ids = ids.filter(func(id: String):
		var item := ItemDB.get_item(id)
		return (not _museum_collected_only or GameState.museum_collection.has(id)) \
			and (_museum_rarity == 0 or item.rarity == _museum_rarity) \
			and (_museum_depth == 0 or _museum_depth in item.museum_depths) \
			and (_museum_source.is_empty() or item.museum_source == _museum_source))
	var browser := InventorySkin.row(_list_box, 5)
	ids.sort_custom(func(a: String, b: String):
		var rarity := ItemDB.get_item_rarity(a) - ItemDB.get_item_rarity(b)
		return rarity < 0 if rarity != 0 else a < b)
	var pages := maxi(1, ceili(float(ids.size()) / MUSEUM_PAGE_SIZE))
	_museum_page = clampi(_museum_page, 0, pages - 1)
	InventorySkin.action(browser, "‹", func(): _museum_page -= 1; refresh_ui()).disabled = _museum_page == 0
	InventorySkin.label(browser, "%d / %d" % [_museum_page + 1, pages])
	InventorySkin.action(browser, "›", func(): _museum_page += 1; refresh_ui()).disabled = _museum_page + 1 >= pages
	var milestones := [[GameState.MUSEUM_SEARCH, "鉴定速度 +15%"], [GameState.MUSEUM_STASH, "仓库 +2 行"],
		[GameState.MUSEUM_SAFE, "安全箱 +1 行"], [GameState.MUSEUM_DISCOUNT, "商店减价 5%"]]
	var matches := InventorySkin.label(browser, "共 %d 种" % ids.size(), InventorySkin.MUTED)
	matches.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for milestone in milestones:
		if GameState.museum_collection.size() < int(milestone[0]):
			InventorySkin.label(browser, "%d 种 · %s" % milestone, InventorySkin.GOLD)
			break
	if ids.is_empty():
		InventorySkin.label(_list_box, "这些条件下还没有带回藏品。" if _museum_collected_only else "此处没有该品质的藏品。")
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_child(grid)
	for index in range(_museum_page * MUSEUM_PAGE_SIZE, mini(ids.size(), (_museum_page + 1) * MUSEUM_PAGE_SIZE)):
		var id := ids[index]
		var data := ItemDB.get_item(id)
		var owned := int(GameState.museum_collection.get(id, 0))
		var panel := _card(grid)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := InventorySkin.row(panel, 6)
		var art := InventorySkin.picture(row, InventorySkin.item_preview(id), Vector2(52, 51), data.desc)
		if owned == 0: art.modulate = Color("#78717a")
		var info := InventorySkin.column(row, 1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.label(info, data.name, ItemDB.get_item_color(id))
		var source_label := InventorySkin.label(info, data.source, InventorySkin.SILVER)
		source_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var status := "带回 ×%d" % owned if owned else "待带回"
		InventorySkin.label(info, "%s · %s" % [status, GameState.format_money(int(data.sell_value))], InventorySkin.SAFE if owned else InventorySkin.MUTED)

		var inspect := Button.new()
		inspect.flat = true
		inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		inspect.tooltip_text = "检视%s" % data.name
		inspect.accessibility_name = inspect.tooltip_text
		var outline := InventorySkin.flat(Color.TRANSPARENT, ItemDB.get_item_color(id), 0, 0)
		outline.draw_center = false
		for state: String in ["hover", "pressed", "focus"]: inspect.add_theme_stylebox_override(state, outline)
		inspect.pressed.connect(_museum_open.bind(id))
		panel.add_child(inspect)


func _museum_filter(parent: Control, choices: PackedStringArray, selected: int, on_select: Callable) -> OptionButton:
	var menu := OptionButton.new()
	menu.fit_to_longest_item = true
	menu.add_theme_stylebox_override("normal", InventorySkin.flat(InventorySkin.TILE, InventorySkin.LINE))
	for title in choices: menu.add_item(title)
	menu.select(selected)
	menu.item_selected.connect(on_select)
	parent.add_child(menu)
	return menu


func _museum_refilter() -> void:
	_museum_page = 0
	_scroll.scroll_vertical = 0
	refresh_ui()


func _museum_open(id: String) -> void:
	_museum_selected = id
	_scroll.scroll_vertical = 0
	refresh_ui()


func _inspect_collectible(id: String) -> void:
	var item := ItemDB.get_item(id)
	InventorySkin.action(_list_box, "‹ 返回图鉴", _museum_open.bind("")).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := InventorySkin.row(_card(_list_box), 12)
	var image_panel := _card(row)
	InventorySkin.picture(image_panel, InventorySkin.item_preview(id), Vector2(117, 116))
	var details := InventorySkin.column(row, 5)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InventorySkin.label(details, item.name, ItemDB.get_item_color(id))
	InventorySkin.label(details, "%s　·　%d×%d 格　·　%d 克" % [
		GameState.format_money(item.sell_value), item.w, item.h, roundi(item.weight * 1000)], InventorySkin.GOLD)
	InventorySkin.label(details, item.source, InventorySkin.SILVER)
	if item.has("other_source"):
		InventorySkin.label(details, item.other_source, InventorySkin.SILVER)
	InventorySkin.rule(details)
	var lore := InventorySkin.label(details, item.desc)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var owned := int(GameState.museum_collection.get(id, 0))
	InventorySkin.label(details, "带回 ×%d" % owned if owned else "待带回", InventorySkin.SAFE if owned else InventorySkin.MUTED)


func _restock() -> void:
	InventorySkin.heading(_list_box,"rig","随身补给")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	_list_box.add_child(grid)
	for entry in GameState.RESTOCK_TARGETS:
		var id := GameState.restock_item_id(entry)
		if id.is_empty(): continue
		var have := GameState.count_carried_item(id)
		var row := InventorySkin.row(_card(grid), 6)
		row.custom_minimum_size = Vector2(161,54)
		InventorySkin.picture(row, InventorySkin.item_preview(id), Vector2(42,45), ItemDB.get_item(id).desc)
		var info := InventorySkin.column(row)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		InventorySkin.label(info,ItemDB.get_item(id).name)
		var counts := InventorySkin.row(info, 1)
		InventorySkin.label(counts, "%d /" % have, InventorySkin.SILVER)
		var target := SpinBox.new()
		target.min_value = 0
		target.max_value = 999
		target.value = GameState.restock_amount(entry)
		target.custom_minimum_size.x = 54
		target.get_line_edit().add_theme_font_override("font", InventorySkin.FONT)
		target.get_line_edit().add_theme_font_size_override("font_size", 12)
		target.tooltip_text = "随身目标数量（0 跳过）"
		counts.add_child(target)
		target.value_changed.connect(func(value: float):
			GameState.restock_targets[id] = int(value)
			_refresh_restock_quote())
	_restock_button = InventorySkin.action(_list_box, "", func(): _result(GameState.quick_restock_preset(), "sfx_coin"), true)
	_refresh_restock_quote()


func _refresh_restock_quote() -> void:
	var quote := GameState.restock_quote()
	_restock_button.text = "补齐 · 仓库 %d 件 · 直购 %s" % [quote.stored, GameState.format_money(int(quote.cost))]
	if quote.missing > 0: _restock_button.text += " · 仍缺 %d" % quote.missing
	_restock_button.disabled = not quote.ok
	if not quote.ok and quote.missing == 0: _restock_button.text = "常备物资已备齐"


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_E]:
		close_modal()
		get_viewport().set_input_as_handled()
