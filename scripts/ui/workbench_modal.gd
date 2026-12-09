class_name WorkbenchModal
extends CanvasLayer
## Equipment, commissions, trophies and raid supplies in the estate workshop.

signal closed
var current_tab := 0
var _tab_btns: Array[Button] = []
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _status_lbl: Label
var _balance: Label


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
	_balance = InventorySkin.heading(header, "coin", "")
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
	_balance.text = str(GameState.gold)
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
		var row := InventorySkin.row(_card(_list_box))
		var name_lbl := InventorySkin.label(row, mod.name)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		name_lbl.tooltip_text = mod.desc
		for ore: String in mod.cost_ores: _ingredient(row, ore, mod.cost_ores[ore])
		InventorySkin.heading(row, "coin", str(mod.cost_gold))
		var button := InventorySkin.action(row, "已安装" if installed else "安装", func(): _result(GameState.install_weapon_mod(weapon,id),"sfx_parry"))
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


func _restock() -> void:
	InventorySkin.heading(_list_box,"rig","随身补给")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	_list_box.add_child(grid)
	for entry in GameState.RESTOCK_TARGETS:
		var id: String = entry.id
		var have := GameState.count_carried_item(id)
		var row := InventorySkin.row(_card(grid), 6)
		row.custom_minimum_size = Vector2(161,54)
		InventorySkin.picture(row, InventorySkin.item_preview(id), Vector2(42,45), ItemDB.get_item(id).desc)
		var info := InventorySkin.column(row)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		InventorySkin.label(info,ItemDB.get_item(id).name)
		InventorySkin.label(info,"%d / %d" % [have,entry.want],InventorySkin.SAFE if have >= entry.want else InventorySkin.GOLD)
	InventorySkin.action(_list_box,"补齐缺口",func(): _result(GameState.quick_restock_preset(),"sfx_coin"),true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_E]:
		close_modal()
		get_viewport().set_input_as_handled()
