class_name ShopModal
extends CanvasLayer

const Ledger := preload("res://scripts/ui/style_c.gd")
const Showcase := preload("res://scripts/ui/item_showcase.gd")
const GearUI := preload("res://scripts/ui/gear_ui.gd")

const SALE := preload("res://scripts/ui/sale_confirmation.gd")

signal closed
signal stories_requested(person: String)

const STORES := {
	"smith": ["巴林", "军械维修铺", 0, ["stock", "sell", "service", "barter", "contracts"]],
	"alchemy": ["鸦羽", "炼金黑市", 1, ["stock", "sell", "black", "barter", "contracts"]],
	"furniture": ["薇尔莉特", "木作行", 2, ["stock", "sell", "rooms", "barter", "contracts"]],
}
const PAGES := {"stock":"货架", "sell":"出售", "service":"整备", "black":"今日特价", "rooms":"扩建", "barter":"换物", "contracts":"委托"}
const FILTERS := {"ranged":"远程", "melee":"近战", "armor":"护甲", "bag_rig":"携行", "ammo_pick":"弹药与镐", "parts":"配件"}
const SUPPLIES := {"item_lockpick":3, "item_torch":15, "item_platform":15, "item_rope":15, "item_bomb":2,
	"pot_heal":1, "med_bandage":1, "pot_crimson_elixir":1, "pot_feather":1}

var shop_kind := "smith"
var _section := "stock"
var _last_section := {}
var _smith_filter := "ranged"
var _selection := ""
var _offers: Dictionary = {}
var _tiles: Dictionary = {}
var _panel: PanelContainer
var _tabs: HBoxContainer
var _filters: VBoxContainer
var _speech: Label
var _shop_title: Label
var _grid: GridContainer
var _scroll: ScrollContainer
var _portrait: TextureRect
var _merchant: Label
var _rep: ProgressBar
var _rank: Label
var _gold_box: HBoxContainer
var _shelf_head: HBoxContainer
var _shelf_label: Label
var _source_picker: OptionButton
var _filter_toggle: Button
var _armor_filters: Array[OptionButton] = []
var _source_icon: TextureRect
var _source := EstateBuyback.BACKPACK
var _batch_quote := {}
var _empty: Label
var _empty_box: VBoxContainer
var _empty_icon: TextureRect
var _detail_panel: PanelContainer
var _service_gear: VBoxContainer
var _inspect: Control
var _featured: Texture2D
var _reveal: Tween
var _raise := 0
var _item_name: Label
var _inspect_button: Button
var _more: Button
var _summary: Label
var _stats_scroll: ScrollContainer
var _inspection: VBoxContainer
var _stats: ItemCardStats
var _facts: Label
var _cost_items: VBoxContainer
var _own_materials: CheckBox
var _action: Button
var _price: HBoxContainer
var _columns: HBoxContainer
var _board: VBoxContainer
var _sell_all: Button
var _status: Label
var _notice_tween: Tween
var _portrait_sheet: Texture2D
var _bark := ""


func _ready() -> void:
	layer = 31
	hide()
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Ledger.DIM
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = GearUI.panel()
	root.add_child(_panel)
	Ledger.surface(_panel,8,7)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var body := InventorySkin.column(_panel, 4)
	var header := InventorySkin.row(body, 8)
	_shop_title=InventorySkin.label(header,"",InventorySkin.HEADING)
	InventorySkin.engrave(_shop_title)
	_shop_title.custom_minimum_size.x=105
	_shop_title.clip_text=true
	_columns = InventorySkin.row(body,6)
	var host := Ledger.pane(_columns,6,6)
	host.custom_minimum_size.x=124
	var side := InventorySkin.column(host,3)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(98, 98)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_portrait.draw.connect(func(): InventorySkin.corners(_portrait,Rect2(Vector2.ZERO,_portrait.size),GearUI.GOLD))
	side.add_child(_portrait)
	var who := InventorySkin.column(side, 2)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_merchant = InventorySkin.label(who, "", InventorySkin.GOLD)
	InventorySkin.engrave(_merchant)
	_merchant.clip_text=true
	_merchant.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_rank = InventorySkin.label(who, "", InventorySkin.SILVER)
	_rank.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_rank.clip_text=true
	_rep = ProgressBar.new()
	_rep.show_percentage = false
	_rep.custom_minimum_size = Vector2(80, 3)
	_rep.add_theme_stylebox_override("background", InventorySkin.flat(InventorySkin.INK, InventorySkin.LINE, 0, 0))
	_rep.add_theme_stylebox_override("fill", InventorySkin.flat(InventorySkin.GOLD, InventorySkin.GOLD, 0, 0))
	who.add_child(_rep)
	_tabs = InventorySkin.row(header, 3)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_gold_box = InventorySkin.money_box(header, GameState.gold)
	Ledger.key(GearUI.close_button(header,close_modal,"离开商店 · Esc"))
	GearUI.rule(body)

	body.move_child(_columns,-1)
	_board = InventorySkin.column(body,8)
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.hide()
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tray := Ledger.pane(_columns,5,5)
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shelf := InventorySkin.column(tray, 4)
	_filters = InventorySkin.column(side,3)
	_speech = InventorySkin.label(side,"",InventorySkin.SILVER)
	_speech.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_speech.custom_minimum_size.x=105
	_speech.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_speech.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_speech.max_lines_visible=7
	_speech.clip_text=true
	for key: String in FILTERS:
		var tab := GearUI.action(_filters, FILTERS[key], _set_filter.bind(key))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.icon = InventorySkin.symbol({"ranged":"primary","melee":"secondary","armor":"armor","bag_rig":"bag","ammo_pick":"pickaxe","parts":"rig"}[key])
		tab.clip_text = true
		tab.set_meta("key", key)
	_shelf_head = InventorySkin.row(shelf, 6)
	_source_icon = InventorySkin.picture(_shelf_head, null, Vector2(20, 20))
	_source_picker = OptionButton.new()
	_source_picker.fit_to_longest_item = false
	_source_picker.custom_minimum_size.x = 107
	_source_picker.add_theme_font_override("font", InventorySkin.FONT)
	_source_picker.add_theme_font_size_override("font_size", 9)
	GearUI.style_key(_source_picker)
	_source_picker.tooltip_text = "选择背包、庄园仓库或具体的收纳箱"
	_source_picker.accessibility_name = "收购物品所在位置"
	_source_picker.item_selected.connect(_choose_source)
	_shelf_head.add_child(_source_picker)
	_shelf_label = InventorySkin.label(_shelf_head, "", InventorySkin.SILVER)
	_shelf_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_shelf_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_shelf_label.mouse_filter=Control.MOUSE_FILTER_PASS
	_filter_toggle = GearUI.action(_shelf_head,"筛选")
	_filter_toggle.toggle_mode = true
	_filter_toggle.toggled.connect(func(_active: bool): _show_filters(true))
	_armor_picker("全部部位",{"helmet":"头盔","armor":"胸甲","legs":"腿甲"},"cat")
	_armor_picker("全部结构",ArmorBagsCatalog.CUT_NAMES,"cut")
	_armor_picker("全部特性",ArmorBagsCatalog.TRAITS,"trait")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	_scroll.add_child(_grid)
	_empty_box = InventorySkin.column(shelf, 6)
	_empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty_icon = InventorySkin.picture(_empty_box, null, Vector2(56,48))
	_empty_icon.modulate = InventorySkin.SILVER
	_empty = InventorySkin.label(_empty_box, "", InventorySkin.SILVER)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sell_all = GearUI.action(shelf, "", _sell_everything)
	_sell_all.tooltip_text = EstateBuyback.BULK_HINT
	_detail_panel = PanelContainer.new()
	_detail_panel.custom_minimum_size.x = 198
	Ledger.surface(_detail_panel,7,6,true)
	_columns.add_child(_detail_panel)
	var detail := InventorySkin.column(_detail_panel, 2)
	_inspect = Control.new()
	_inspect.custom_minimum_size = Vector2(0, 56)
	_inspect.mouse_filter = Control.MOUSE_FILTER_PASS
	_inspect.draw.connect(_draw_inspect)
	detail.add_child(_inspect)
	_service_gear = InventorySkin.column(detail,4)
	_service_gear.alignment = BoxContainer.ALIGNMENT_CENTER
	_service_gear.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var identity := InventorySkin.row(detail,3)
	_item_name = InventorySkin.label(identity, "")
	InventorySkin.menu_caption(_item_name)
	_item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_name.max_lines_visible = 2
	_item_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_item_name.mouse_filter = Control.MOUSE_FILTER_PASS
	GearUI.rule(detail)
	_summary = InventorySkin.label(detail,"",InventorySkin.GOLD)
	_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_stats_scroll = ScrollContainer.new()
	_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(_stats_scroll)
	var stats_col := InventorySkin.column(_stats_scroll, 3)
	stats_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cost_items = InventorySkin.column(stats_col, 1)
	_inspection = InventorySkin.column(stats_col,3)
	_stats = ItemCardStats.new()
	_inspection.add_child(_stats)
	_facts = InventorySkin.label(_inspection, "", InventorySkin.SILVER)
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_facts.mouse_filter = Control.MOUSE_FILTER_PASS
	_more = GearUI.action(identity,"详情")
	_more.toggle_mode = true
	_more.tooltip_text = "查看词条、技能与来历"
	_more.toggled.connect(func(_on: bool): _layout_inspection())
	_inspect_button = GearUI.disclosure(identity,"检视",_inspection,"查看属性、对比与来历")
	_inspect_button.toggled.connect(func(_on: bool):
		_more.set_pressed_no_signal(false)
		_layout_inspection())
	_own_materials = CheckBox.new()
	GearUI.style_key(_own_materials)
	_own_materials.add_theme_font_size_override("font_size", 9)
	detail.add_child(_own_materials)
	_own_materials.toggled.connect(func(_on: bool): refresh_shop())
	var trade := InventorySkin.row(detail,5)
	_action = GearUI.action(trade, "", _transact, true)
	_action.draw.connect(func():
		if not _price.visible or _action.disabled:return
		var income := bool(_action.get_meta("income",false))
		var tone := InventorySkin.SAFE if income else InventorySkin.GOLD
		var start := Vector2(4 if income else 12,3)
		var end := Vector2(12 if income else 4,3)
		_action.draw_line(start,end,tone,2)
		for dy in [-2,2]: _action.draw_line(end,end+Vector2(-3 if income else 3,dy),tone,1))
	InventorySkin.menu_caption(_action)
	for b in [_action,_sell_all,_more,_inspect_button]:
		Ledger.key(b,b==_action)
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_price = InventorySkin.money_box(trade)
	# A sibling of the shop panel cannot change the shelf's minimum size.
	_status = InventorySkin.label(root,"",InventorySkin.SAFE)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.clip_text = true
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_stylebox_override("normal",InventorySkin.flat(Color("#16131cee"),Color.TRANSPARENT,9,5))
	_status.hide()


func _notify_trade(message: String, ok: bool) -> void:
	if _notice_tween: _notice_tween.kill()
	_status.text = message
	_status.visible = not message.is_empty()
	if message.is_empty(): return
	_status.add_theme_color_override("font_color",InventorySkin.SAFE if ok else InventorySkin.DANGER)
	var canvas := get_viewport().get_visible_rect().size
	var font := _status.get_theme_font("font")
	var px := _status.get_theme_font_size("font_size")
	var width := minf(canvas.x-28,font.get_string_size(Loc.t(message),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+30)
	var height := font.get_multiline_string_size(message,HORIZONTAL_ALIGNMENT_CENTER,width-20,px).y + 14
	_status.size = Vector2(width,height)
	_status.position = Vector2(roundf((canvas.x-width)/2),canvas.y-40-height)
	_status.modulate.a = 0
	_notice_tween = create_tween()
	_notice_tween.tween_property(_status,"modulate:a",1.0,0.11)
	_notice_tween.parallel().tween_property(_status,"position:y",canvas.y-59-height,1.65)
	_notice_tween.parallel().tween_property(_status,"modulate:a",0.0,0.36).set_delay(1.29)
	_notice_tween.tween_callback(_status.hide)


func open_shop(kind: String) -> void:
	if not STORES.has(kind): return
	shop_kind = kind
	_section = _last_section.get(kind,"stock")
	_source = EstateBuyback.BACKPACK
	_selection = ""
	_inspect_button.button_pressed = _section=="stock"
	_own_materials.set_pressed_no_signal(false)
	_scroll.scroll_vertical = 0
	_notify_trade("",true)
	_bark = NarrativeDB.get_merchant_line(kind, "open_lv3" if GameState.get_merchant_level(kind) >= 3 else "open")
	for node in _tabs.get_children():
		_tabs.remove_child(node)
		node.queue_free()
	for key: String in STORES[kind][3]:
		var tab := GearUI.action(_tabs, PAGES[key], _set_section.bind(key))
		tab.custom_minimum_size.x = 39
		tab.set_meta("key", key)
	show()
	refresh_shop()
	_focus_section()


func _focus_section() -> void:
	for tab: Button in _tabs.get_children():
		if tab.get_meta("key") == _section:
			tab.grab_focus()
			return


func close_modal() -> void:
	if has_node("CoverDialog"):
		$CoverDialog.close_dialog()
		return
	if has_node("SaleConfirmation"):
		$SaleConfirmation._finish(false)
		return
	hide()
	closed.emit()


func _set_section(key: String) -> void:
	if _section!=key: AudioManager.play_sfx("sfx_page",-12.0,.025,100)
	_section = key
	_last_section[shop_kind] = key
	_selection = ""
	_inspect_button.button_pressed = false
	_own_materials.set_pressed_no_signal(false)
	_scroll.scroll_vertical = 0
	_notify_trade("",true)
	refresh_shop()
	var focused := get_viewport().gui_get_focus_owner()
	if focused!=null and _tabs.is_ancestor_of(focused): _focus_section()


func _set_filter(key: String) -> void:
	_smith_filter = key
	_set_section("stock")


func _armor_picker(title: String, options: Dictionary, field: String) -> void:
	var chooser := OptionButton.new()
	chooser.fit_to_longest_item = false
	chooser.custom_minimum_size.x = 68
	chooser.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chooser.add_theme_font_override("font",InventorySkin.FONT)
	chooser.add_theme_font_size_override("font_size",9)
	GearUI.style_key(chooser)
	chooser.accessibility_name = title
	chooser.add_item(title)
	chooser.set_meta("field",field)
	for key in options:
		chooser.add_item(options[key])
		chooser.set_item_metadata(chooser.item_count-1,key)
	chooser.item_selected.connect(func(_i:int): _set_filter("armor"))
	_shelf_head.add_child(chooser)
	_armor_filters.append(chooser)


func _show_filters(available: bool) -> void:
	var expanded := available and _filter_toggle.button_pressed
	var terms := PackedStringArray()
	for picker in _armor_filters:
		picker.visible=expanded
		if picker.selected>0: terms.append(picker.get_item_text(picker.selected))
	_filter_toggle.visible=available
	_filter_toggle.text=Loc.t("筛选") if expanded or terms.is_empty() else " · ".join(terms)
	_filter_toggle.tooltip_text=Loc.t("筛选")
	_filter_toggle.accessibility_name=Loc.t("筛选")+" "+ " ".join(terms)
	Ledger.nav(_filter_toggle,expanded or not terms.is_empty())
	_shelf_label.visible=not available
	_filter_toggle.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if expanded else Control.SIZE_EXPAND_FILL
	_filter_toggle.clip_text=not expanded


func _matches_armor(id: String) -> bool:
	var d := ItemDB.get_item(id)
	for picker in _armor_filters:
		if picker.selected>0 and d.get(picker.get_meta("field"))!=picker.get_item_metadata(picker.selected): return false
	return true


func _choose_source(index: int) -> void:
	_source = int(_source_picker.get_item_metadata(index))
	_selection = ""
	_scroll.scroll_vertical = 0
	_notify_trade("",true)
	refresh_shop()


func _show_sources() -> void:
	_source_picker.clear()
	_source_picker.add_item("随身背包")
	_source_picker.set_item_metadata(0, EstateBuyback.BACKPACK)
	_source_picker.add_item("庄园仓库")
	_source_picker.set_item_metadata(1, EstateBuyback.WAREHOUSE)
	var selected := 1 if _source == EstateBuyback.WAREHOUSE else 0
	var icon_id := ""
	for holder in GameState.stash.items:
		if not StashCases.TYPES.has(holder.def_id): continue
		var index := _source_picker.item_count
		_source_picker.add_item("%s · %d,%d" % [StashCases.TYPES[holder.def_id].name, holder.gx + 1, holder.gy + 1])
		_source_picker.set_item_metadata(index, holder.uid)
		if holder.uid == _source:
			selected = index
			icon_id = holder.def_id
	_source_picker.select(selected)
	_source = int(_source_picker.get_item_metadata(selected))
	if _source == EstateBuyback.BACKPACK: _source_icon.texture = InventorySkin.item_icon("bag_delver")
	elif _source == EstateBuyback.WAREHOUSE: _source_icon.texture = InventorySkin.symbol("stash")
	else: _source_icon.texture = InventorySkin.item_icon(icon_id)


func _header() -> void:
	var shop: Array = STORES[shop_kind]
	var lvl := GameState.get_merchant_level(shop_kind)
	var spent: int = GameState.merchant_spent.get(shop_kind, 0)
	_shop_title.text = shop[1]
	_merchant.text = shop[0]
	if lvl>=3:
		_rep.max_value=mini(lvl*2,10)
		_rep.value=GameState.Journal.steps(shop_kind)
		_rep.tooltip_text=Loc.t("已满阶") if lvl>=6 else Loc.t("人物故事  %d / %d") % [_rep.value,_rep.max_value]
	else:
		# A story rank can precede its equivalent spend threshold. Display
		# whichever route is closer to the next rank, never a negative fill.
		var chapters := GameState.Journal.steps(shop_kind)
		var start := 600 if lvl==2 else 0
		var trade := maxf(0.0,float(spent-start)/(1200.0 if lvl==2 else 600.0))
		var story := maxf(0.0,(chapters-2*(lvl-1))*.5)
		_rep.max_value=100
		_rep.value=roundf(100*maxf(trade,story))
		_rep.tooltip_text=Loc.t("人物故事  %d / %d")%[chapters,2*lvl]+"\n"+Loc.t("交易进度  %d / %d")%[spent,1800 if lvl==2 else 600]
	_rank.text = Loc.t(GameState.Journal.rank_name(shop_kind, lvl))
	_merchant.tooltip_text = _rep.tooltip_text
	_merchant.mouse_filter = Control.MOUSE_FILTER_PASS
	InventorySkin.set_money_box(_gold_box, GameState.gold)
	_portrait.tooltip_text = _bark
	if _portrait_sheet == null: _portrait_sheet = load("res://assets/sprites/portraits/market_merchants.png")
	var face := AtlasTexture.new()
	face.atlas = _portrait_sheet
	var cell := _portrait_sheet.get_height()
	face.region = Rect2(int(shop[2]) * cell, 0, cell, cell)
	face.filter_clip = true
	_portrait.texture = face
	for bar: BoxContainer in [_tabs, _filters]:
		for b: Button in bar.get_children():
			var active: bool = b.get_meta("key") == (_section if bar == _tabs else _smith_filter)
			GearUI.style_tab(b, active, bar == _filters)
			Ledger.nav(b,active,bar==_filters)
	_filters.visible = shop_kind == "smith" and _section == "stock"
	_speech.visible = not _filters.visible
	_speech.text = _bark


func _add(data: Dictionary) -> void:
	data.get_or_add("qty", 1)
	data.get_or_add("color", InventorySkin.GOLD)
	data.get_or_add("req", 1)
	data["locked"] = int(data.req) > GameState.get_merchant_level(shop_kind)
	if data.type in ["stock","black","barter"]:
		var grade: int = data.instance.quality if data.has("instance") else 1
		var gate := GameState.merchant_gear_requirement(data.item,grade)
		if not gate.is_empty():
			data.req = gate.rep
			data.open_day = gate.day
			data.unlock = gate.reason
			data.locked = not str(gate.reason).is_empty()
	_offers[data.key] = data


func _stock(id: String, qty: int, market_index := -1) -> void:
	var d := ItemDB.get_item(id)
	if d.is_empty(): return
	var price := maxi(1, roundi(int(d.get("price", 20)) * qty * (1.0 - float(GameState.get_accessory_modifiers().shop_discount))))
	var offer := {"key":id, "item":id, "type":"stock", "name":d.name, "qty":qty, "price":price,
		"color":ItemDB.get_rarity_info(1).color if d.cat in GearCraft.ROLLABLE else ItemDB.get_item_color(id), "req":d.get("req_rep", 1), "desc":d.get("desc", "")}
	if market_index >= 0:
		var entry: Dictionary = GameState.daily_black_market[market_index]
		if entry.has("gear"):
			var item := ItemInstance.from_dict(entry.gear)
			offer["instance"] = item
			offer.color = ItemDB.get_rarity_info(item.quality).color
		offer.merge({"key":"market%d_%d"%[GameState.day,market_index], "type":"black", "index":market_index,
			"price":int(entry.price), "sold":bool(entry.sold), "req":1}, true)
	_add(offer)


func _catalogue() -> void:
	_offers.clear()
	match _section:
		"stock":
			match shop_kind:
				"smith":
					for id in ItemDB.get_shop_items("smith", _smith_filter):
						if _smith_filter=="armor" and not _matches_armor(id): continue
						_stock(id, 30 if ItemDB.get_item(id).cat == "ammo" else 1)
				"alchemy":
					for id: String in SUPPLIES: _stock(id, SUPPLIES[id])
				"furniture":
					for id in ItemDB.get_furniture_catalog():
						var f := ItemDB.get_furniture(id)
						_add({"key":id, "type":"furniture", "name":f.name, "art":InventorySkin.furniture_preview(id), "price":f.price,
							"req":f.get("req_rep",1), "desc":f.desc, "color":InventorySkin.SAFE})
			if shop_kind != "smith":
				for id: String in GameState.Contracts.SPECIALTIES[shop_kind]: _stock(id,1)
		"black":
			for i in GameState.daily_black_market.size():
				var entry: Dictionary = GameState.daily_black_market[i]
				_stock(entry.def_id, entry.qty, i)
		"barter":
			for key: String in EstateCollection.BARTERS:
				var trade: Dictionary = EstateCollection.BARTERS[key]
				if trade.merchant != shop_kind: continue
				var goods := ItemDB.get_item(trade.out)
				_add({"key":key, "item":trade.out, "type":"barter", "name":goods.name, "qty":trade.qty,
					"needs":trade.needs, "price":0, "color":ItemDB.get_item_color(trade.out), "desc":goods.desc})
		"rooms":
			for i in range(1, GameState.lair_rooms.size()):
				var room: Dictionary = GameState.lair_rooms[i]
				if room.get("unlocked", false): continue
				var path := "res://assets/sprites/furniture/room_%s.png" % room.get("wallpaper", "manor_stone")
				var kit: Dictionary = EstateCollection.ROOM_MATERIALS.get(i, {})
				_add({"key":"room%d"%i,"type":"room","index":i,"name":room.name,
					"price":GameState.room_expansion_cost(i, _own_materials.button_pressed),
					"needs":kit.get("needs", {}) if _own_materials.button_pressed else {}, "credit":kit.get("credit", 0),
					"art":load(path) if ResourceLoader.exists(path) else preload("res://assets/sprites/furniture/room_manor_stone.png"),
					"desc":"扩建后可布置家具，邀请居民入住。"})
		"service":
			_add({"key":"relief","type":"relief","name":"矿工救急装","price":0,
				"art":InventorySkin.item_preview("pick_relief_iron"), "desc":"救济镐、巡夜剑、8 火把与 2 绷带。\n持币低于 8\ued02 且无武器时每日可领一次，已有物资补足配给。"})
			_add({"key":"repair","type":"repair","name":"维修装备","price":GameState.get_repair_all_cost(),
				"art":InventorySkin.item_preview(GameState.equip_slots.armor.def_id) if GameState.equip_slots.armor!=null else InventorySkin.symbol("armor"), "desc":GameState.repair_terms()})
			_add({"key":"insure","type":"insure","name":"阵亡保全","price":0,
				"art":_insured_art(), "desc":"仅保穿戴装备 · 配件单保 · 赔付一次"})
		"sell":
			_show_sources()
			for it in EstateBuyback.storage(_source).items:
				var quote := EstateBuyback.quote(shop_kind, _source, it.uid)
				if quote.is_empty(): continue
				var d := ItemDB.get_item(it.def_id)
				_add({"key":"sell%d"%it.uid,"type":"sell","instance":it,"item":it.def_id,"name":d.name,
					"qty":it.count,"price":quote.gold,"quote":quote,"color":ItemDB.get_rarity_info(it.display_grade()).color,"desc":d.get("desc","")})


func _show_contracts() -> void:
	for child in _board.get_children():
		_board.remove_child(child)
		child.queue_free()
	var level := GameState.get_merchant_level(shop_kind)
	var total := int(GameState.merchant_spent.get(shop_kind,0))
	var progress := Loc.t("已满阶")
	if level<6:
		var left := level*2-GameState.Journal.steps(shop_kind)
		progress=Loc.t("晋阶还差 %d 章") % left
		if level<3: progress+="  "+Loc.t("或 %d 交易进度") % [(600 if level==1 else 1800)-total]
	var head := InventorySkin.row(_board,5)
	var title := InventorySkin.heading(head,"scale",Loc.t(GameState.Journal.rank_name(shop_kind, level))+"  ·  "+progress)
	title.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
	InventorySkin.menu_caption(title)
	if GameState.Journal.enabled():
		var link := GearUI.action(head,"领主手记",func():
			var id := shop_kind
			close_modal()
			stories_requested.emit(id),GameState.Journal.ready(shop_kind))
		link.name="LordJournal"
	var terms := InventorySkin.label(_board,"交付会扣除材料。带回类只算本趟新收获。",InventorySkin.SILVER)
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for key: String in GameState.contracts:
		var q: Dictionary = GameState.contracts[key]
		if q.merchant != shop_kind: continue
		var amount := GameState.quest_progress(q)
		var box := GearUI.panel()
		_board.add_child(box)
		var line := InventorySkin.row(box,8)
		var icon := preload("res://scripts/ui/journal_ink.gd").job_icon(q)
		InventorySkin.picture(line,icon,Vector2(26,26),q.title)
		var job := InventorySkin.column(line,1)
		job.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var name_label := InventorySkin.label(job,("◆ " if GameState.Journal.tracking()==key else "")+Loc.t(q.title).get_slice(" · ",0))
		InventorySkin.label(job,GameState.Journal.brief(key),InventorySkin.SILVER)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		InventorySkin.menu_caption(name_label)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InventorySkin.label(line,"%d / %d" % [amount,q.target],InventorySkin.SILVER)
		var receipt := GameState.Journal.contract_reward(q)
		InventorySkin.label(line,receipt.replace("    ","\n"),InventorySkin.MUTED if q.claimed else InventorySkin.GOLD)
		var label := "已完成" if q.claimed else ("交付" if q.qtype == "delivery" else "领取")
		var button := GearUI.action(line,label,_review_contract.bind(key,int(q.cycle)),true)
		button.custom_minimum_size = Vector2(65,23)
		button.disabled = q.claimed or amount < int(q.target)
	GearUI.rule(_board)
	var unlocks := InventorySkin.row(_board,12)
	InventorySkin.heading(unlocks,"primary","专属供货")
	for id: String in GameState.Contracts.SPECIALTIES[shop_kind]:
		var gate := GameState.merchant_gear_requirement(id)
		InventorySkin.picture(unlocks,InventorySkin.item_icon(id),Vector2(28,28),ItemDB.get_item(id).name)
		var info := InventorySkin.column(unlocks,2)
		InventorySkin.label(info,ItemDB.get_item(id).name,ItemDB.get_item_color(id))
		InventorySkin.label(info,"已解锁" if gate.reason == "" else "第 %d 天 · 声望 %d 阶" % [gate.day,gate.rep],InventorySkin.SILVER)
	var renewal := InventorySkin.label(_board,"完成委托后，次日换新。第四阶起只看人物故事。",InventorySkin.MUTED)
	renewal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _review_contract(key: String,cycle: int) -> void:
	var q: Dictionary=GameState.contracts.get(key,{})
	if q.is_empty() or q.cycle!=cycle: return
	if q.qtype=="delivery":
		preload("res://scripts/ui/sale_confirmation.gd").delivery(self,q,func(_receipt): _claim_contract(key,cycle))
	else: _claim_contract(key,cycle)


func _claim_contract(key: String, cycle: int) -> void:
	if not _board.is_visible_in_tree() or not key.begins_with(shop_kind): return
	var result := GameState.claim_contract(key,cycle)
	_notify_trade(result.msg,result.ok)
	UiFeedback.result(_rank,result.ok,"sfx_bell")
	refresh_shop()
	_focus_section()


func refresh_shop(select_first := true) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var focus_was_on_shelf := focus != null and _grid.is_ancestor_of(focus)
	var sell := _section == "sell"
	var half := Vector2(314,172)
	_panel.offset_left = -half.x
	_panel.offset_right = half.x
	_panel.offset_top = -half.y
	_panel.offset_bottom = half.y
	_grid.columns = 1 if _section=="service" else 4
	_header()
	_catalogue()
	_board.visible = _section == "contracts"
	_columns.visible = not _board.visible
	if _board.visible: _show_contracts()
	for n in _grid.get_children():
		_grid.remove_child(n)
		n.queue_free()
	_tiles.clear()
	for tab: Button in _tabs.get_children(): tab.focus_neighbor_bottom=NodePath()
	for key: String in _offers:
		var tile := ShopOfferTile.new()
		tile.setup(_offers[key])
		_grid.add_child(tile)
		_tiles[key] = tile
		if sell:
			tile.pressed.connect(_ask_sale.bind(_offers[key].quote))
			tile.mouse_entered.connect(_select.bind(key))
		else:
			tile.pressed.connect(_select.bind(key))
		tile.focus_entered.connect(_select.bind(key))
	_scroll.visible = not _offers.is_empty()
	_detail_panel.visible = not _offers.is_empty()
	_empty_box.visible = _offers.is_empty()
	_empty.text = "房间均已扩建" if _section == "rooms" else ("这里没有可收购的物品" if sell else "暂无符合条件的商品")
	if _empty_box.visible:
		_empty_icon.texture = preload("res://assets/sprites/furniture/room_manor_stone.png") if _section == "rooms" else InventorySkin.item_preview("bag_delver")
	_source_icon.visible = _section == "sell"
	_source_picker.visible = _section == "sell"
	_shelf_label.text = "每份限购一次" if _section == "black" else ""
	if _section == "sell":
		var bonus: String = {"furniture":"收古董 +20%", "alchemy":"收矿石 +20%", "smith":"收装备 +10%"}.get(shop_kind, "")
		_shelf_label.text = Loc.t("选中后确认") + ("" if bonus.is_empty() else " · " + Loc.t(bonus))
	_shelf_label.tooltip_text = _shelf_label.text
	var armor_shelf := shop_kind=="smith" and _section=="stock" and _smith_filter=="armor"
	_show_filters(armor_shelf)
	_shelf_head.visible = armor_shelf or _source_picker.visible or not _shelf_label.text.is_empty()
	_batch_quote = EstateBuyback.quote(shop_kind, _source) if _section == "sell" and _source == EstateBuyback.BACKPACK else {}
	_sell_all.visible = int(_batch_quote.get("count", 0)) > 0
	if _sell_all.visible: _sell_all.text = "出售背包散货 · %d 件　+%s" % [_batch_quote.count, GameState.format_money(_batch_quote.gold)]
	_select(_selection if _offers.has(_selection) else (str(_offers.keys()[0]) if select_first and not _offers.is_empty() else ""))
	if focus_was_on_shelf:
		if _tiles.has(_selection): _tiles[_selection].grab_focus()
		else: _focus_section()


func _select(key: String) -> void:
	if _tiles.has(_selection): _tiles[_selection].selected = false
	var changing := _selection!=key
	if changing:
		_more.set_pressed_no_signal(false)
		Ledger.settle(_inspect)
	_selection = key
	if _tiles.has(key):
		_tiles[key].selected = true
		if _section=="service":
			for tab: Button in _tabs.get_children():
				tab.focus_neighbor_bottom=tab.get_path_to(_tiles[key])
	var offer: Dictionary = _offers.get(key, {})
	for child in _service_gear.get_children():
		_service_gear.remove_child(child)
		child.queue_free()
	_featured = ShopOfferTile.art_for(offer)
	_inspect.texture_filter = Showcase.sampling(_featured)
	if changing and visible:
		if _reveal and _reveal.is_valid(): _reveal.kill()
		_raise=-2
		_reveal=create_tween()
		_reveal.tween_method(_lift,-2,0,.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_service_gear.visible = offer.get("type") in ["repair","insure"]
	_inspect.visible = not _service_gear.visible
	if offer.get("type")=="repair": GearUI.armor_condition(_service_gear,true)
	elif offer.get("type")=="insure":
		var policies := GameState.Cover.quote(GameState.equip_slots)
		InventorySkin.label(_service_gear,Loc.t("待保装备")+"  ×%d"%policies.gear.size(),InventorySkin.SILVER)
		InventorySkin.label(_service_gear,Loc.t("待保配件")+"  ×%d"%policies.parts.size(),InventorySkin.SILVER)
		InventorySkin.label(_service_gear,"赔付一次后失效",InventorySkin.GOLD)
		InventorySkin.label(_service_gear,"配件单保 · 弹药与补给不赔",InventorySkin.SILVER)
	_inspect.queue_redraw()
	_inspection.move_child(_facts, 0 if offer.get("type") == "sell" else 1)
	_stats_scroll.scroll_vertical = 0
	_summary.text = ""
	_own_materials.visible = offer.get("type") == "room" and int(offer.get("credit", 0)) > 0
	if _own_materials.visible: _own_materials.text = "自备材料 · 抵 %s" % GameState.format_money(int(offer.credit))
	for child in _cost_items.get_children():
		_cost_items.remove_child(child)
		child.queue_free()
	var needs: Dictionary = offer.get("needs", {})
	for id: String in needs:
		var cost := InventorySkin.row(_cost_items, 4)
		var item := ItemDB.get_item(id)
		InventorySkin.picture(cost, InventorySkin.item_icon(id), Vector2(18,18), item.source)
		var have := GameState.count_all_owned(id)
		InventorySkin.label(cost, "%s %d/%d" % [item.name, have, needs[id]], InventorySkin.SAFE if have >= int(needs[id]) else InventorySkin.DANGER)
	if offer.is_empty():
		_item_name.text = "选择货品" if not _offers.is_empty() else ""
		_item_name.add_theme_color_override("font_color", InventorySkin.SILVER)
		_stats.hide()
		_facts.text = ""
		_inspect.tooltip_text = ""
		_facts.tooltip_text = ""
		_item_name.tooltip_text = ""
		_action.hide()
		_price.hide()
		_layout_inspection()
		return
	_action.show()
	_item_name.text = "耐久" if offer.type=="repair" else ("" if offer.type=="insure" else offer.name)
	_item_name.add_theme_color_override("font_color", offer.color)
	_facts.tooltip_text = offer.get("desc","")
	_item_name.tooltip_text = str(offer.name) + ("\n" + _facts.tooltip_text if not _facts.tooltip_text.is_empty() else "")
	_inspect.tooltip_text = _item_name.tooltip_text
	if offer.has("item"):
		_stats.show()
		var d_s := ItemDB.get_item(str(offer.item))
		var weight_s := float(d_s.get("weight", 0)) * int(offer.qty)
		if d_s.has("pack_weight"): weight_s += ceili(float(offer.qty) / int(d_s.max_stack)) * float(d_s.pack_weight)
		if offer.has("instance"): weight_s = offer.instance.get_weight_kg()
		var meta_s := "%d×%d 格 · %.2f kg" % [int(d_s.get("w", 1)), int(d_s.get("h", 1)), weight_s]
		if str(d_s.get("cat", "")) == "ammo":
			var unit := "支" if d_s.has("family") else "发"
			if offer.type != "sell":
				_summary.text = "%s用 · 每份 %d %s" % [d_s.get("family","枪械"),int(offer.qty),unit]
			meta_s = "可叠 %d %s · " % [int(d_s.max_stack),unit] + meta_s
		if offer.type == "sell":
			var line: Dictionary = offer.quote.stacks[offer.instance.uid]
			_facts.tooltip_text = meta_s
			meta_s = "格位 %d,%d · %.2f kg" % [int(line.item.gx) + 1, int(line.item.gy) + 1, weight_s]
			if offer.qty > 1: meta_s = "每件 %s × %d\n" % [GameState.format_money(line.unit), offer.qty] + meta_s
			var cash_rate := EstateBusiness.cash_rate(offer.item,shop_kind,offer.instance)
			if cash_rate<1.0:
				_summary.text = ("声望折价" if ItemDB.get_item_rarity(offer.item)==5 and offer.instance.cost_basis>0 and GameState.get_merchant_level(shop_kind)<3 else "近期已收") + " · 现收 %d%%" % roundi(cash_rate*100)
				meta_s += "\n" + _summary.text
			elif EstateCollection.AURAS.has(offer.item):
				var owned := int(GameState.exhibit_stock().get(offer.item, {}).get("count", 0))
				_summary.text = "持有 %d 件 · %s" % [owned, "已陈列" if offer.item in GameState.displayed_trophies else "尚未陈列"]
				meta_s += "\n" + _summary.text
		elif int(offer.qty) > 1:
			meta_s += " · 每份 ×%d" % int(offer.qty)
		_facts.text = meta_s
		_facts.show()
	else:
		_stats.hide()
		_facts.text = _details(offer)
		_facts.show()
	var verb := "购买"
	match offer.type:
		"sell": verb = "售出此件" if offer.qty == 1 else "售出此组"
		"black": verb = "购入特价"
		"relief": verb = "领取救济"
		"repair": verb = offer.name
		"insure": verb = "阵亡保全"
		"room": verb = "扩建"
	var unavailable := ""
	if offer.get("sold", false): unavailable = "今日已售罄"
	elif offer.locked:
		unavailable = "需商人声望 %d" % offer.req
		if offer.has("unlock"):
			unavailable = "尚未解锁"
			_summary.text = "需 " + str(offer.unlock)
			_inspect.tooltip_text = _summary.text
			_facts.text = _summary.text + "\n" + _facts.text
			_facts.tooltip_text = _facts.text
	elif offer.type == "relief": unavailable = GameState.relief_status()
	elif offer.type == "insure":
		var pending := GameState.Cover.quote(GameState.equip_slots)
		if pending.gear.is_empty() and pending.parts.is_empty(): unavailable = GameState.equipment_service_status(false)
	elif _section == "service" and offer.price == 0: unavailable = GameState.equipment_service_status(true)
	elif _section != "sell" and GameState.gold < offer.price: unavailable = "钱币不足"
	elif not GameState.missing_material(needs).is_empty(): unavailable = "材料不足"
	_action.set_meta("income",offer.type=="sell")
	_action.queue_redraw()
	_action.disabled = not unavailable.is_empty()
	_action.text = unavailable if _action.disabled else verb
	if offer.type == "relief" and not _action.disabled: _action.text = "免费领取"
	if offer.type == "barter" and not _action.disabled: _action.text = "交换 ×%d" % offer.qty
	var amount := int(offer.price)
	_price.visible = amount > 0
	if _price.visible: InventorySkin.set_money_box(_price,amount,"+" if _section == "sell" else "−")
	_action.tooltip_text = "%s · %s" % [_action.text,GameState.format_money(amount)] if _price.visible else _action.text
	if offer.type=="room" and not _action.disabled:
		var cash_after := GameState.gold-amount
		if not GameState.seen_ending and EstateBusiness.funding_gap(-amount)>0:
			_summary.text = Loc.t("购后税金缺口 ")+GameState.format_money(EstateBusiness.funding_gap(-amount))
		else: _summary.text = "扩建后余 " + GameState.format_money(cash_after)
		_action.tooltip_text += "\n"+_summary.text
	elif not _action.disabled and (offer.type=="furniture" or (offer.type in ["stock","black"] and GameState.slot_for_item_cat(ItemDB.get_item(offer.item).cat)!="")):
		var warning := EstateBusiness.development_warning(amount)
		if not warning.is_empty():
			_summary.text = warning
			_action.tooltip_text += "\n"+warning
	if offer.locked and offer.has("unlock"): _action.tooltip_text = _summary.text
	_action.accessibility_name = _action.tooltip_text
	_layout_inspection()


func _layout_inspection() -> void:
	var selected := _offers.has(_selection)
	_inspect_button.visible = selected and not _service_gear.visible
	_inspect_button.text = "返回" if _inspect_button.button_pressed else "检视"
	_stats_scroll.scroll_vertical = 0
	_inspection.visible = _inspect_button.visible and _inspect_button.button_pressed
	var offer: Dictionary = _offers.get(_selection,{})
	_more.visible = _inspection.visible and offer.has("item") and ItemCardStats.has_details(ItemDB.get_item(offer.item))
	if _inspection.visible and offer.has("item"):
		var page := ItemCardStats.Page.DETAILS if _more.visible and _more.button_pressed else ItemCardStats.Page.QUICK
		_more.text = "简览" if page==ItemCardStats.Page.DETAILS else "详情"
		_stats.populate(offer.item,offer.get("instance"),offer.type!="sell",168,false,page)
		_stats.visible = _stats.get_child_count()>0
	_summary.visible = selected and not _summary.text.is_empty() and (not _inspection.visible or _section=="stock")
	_stats_scroll.visible = _inspection.visible or _cost_items.get_child_count() > 0
	# Keep the action bar anchored. Simple comparisons give the art more room.
	_inspect.custom_minimum_size.y = 104 if _inspection.visible and not (_more.visible and _more.button_pressed) and not _cost_items.get_child_count() else 56
	_inspect.size_flags_vertical = Control.SIZE_FILL if _stats_scroll.visible else Control.SIZE_EXPAND_FILL


func _details(offer: Dictionary) -> String:
	if offer.has("item"):
		var d := ItemDB.get_item(offer.item)
		var lines := PackedStringArray()
		if offer.type == "sell":
			lines.append("每件 %s　×%d" % [GameState.format_money(GameState.merchant_buyback_price(offer.item, shop_kind, offer.instance)), offer.qty])
		elif d.cat == "ammo":
			if d.has("family"): lines.append("%s专用　每份 %d 支" % [d.family,offer.qty])
			else: lines.append("穿甲 %d　每份 %d 发" % [d.get("pen_level",1), offer.qty])
		elif d.has("damage"):
			lines.append("伤害 %d　穿甲 %d" % [d.damage, d.get("pen_level", 1)])
		elif d.has("armor_class"):
			lines.append("防护 %d　耐久 %d" % [d.armor_class, d.get("max_durability", d.get("durability",0))])
		elif d.has("grid_cols"):
			lines.append("容量 %d × %d" % [d.grid_cols, d.grid_rows])
		elif d.has("heal"):
			lines.append("回复 %d 生命　%.1f 秒" % [d.heal, d.get("use_sec",0)])
		elif d.has("buff_feather"):
			lines.append("免疫坠落　%d 秒" % int(d.buff_feather))
		else:
			lines.append(ItemCardStats.brief_description(d))
		var weight := float(d.get("weight",0)) * int(offer.qty)
		if d.has("pack_weight"): weight += ceili(float(offer.qty) / int(d.max_stack)) * float(d.pack_weight)
		lines.append("%d×%d 格　%.2f kg" % [d.w,d.h,weight])
		if offer.qty > 1 and offer.type != "sell": lines.append("每份 ×%d" % offer.qty)
		return "\n".join(lines)
	if offer.type == "furniture":
		var f := ItemDB.get_furniture(offer.key)
		return "%d×%d 格　舒适 +%d\n装修库存　%d" % [f.tw,f.th,f.comfort,int(GameState.furniture_bag.get(offer.key,0))]
	if offer.type == "room":
		var room: Dictionary = GameState.lair_rooms[offer.index]
		return "%d×%d 格\n%s" % [room.tw, room.th, offer.desc]
	return offer.desc


func _lift(value: int) -> void:
	if _raise==value: return
	_raise=value
	_inspect.queue_redraw()


func _draw_inspect() -> void:
	var offer: Dictionary = _offers.get(_selection,{})
	if offer.is_empty(): return
	var dims := Vector2i.ZERO
	if offer.has("item"):
		var d := ItemDB.get_item(offer.item)
		dims=Vector2i(int(d.w),int(d.h))
	var rect := Rect2(Vector2.ZERO,_inspect.size)
	preload("res://scripts/ui/counter_niche.gd").draw(_inspect,shop_kind)
	if _featured == null: return
	var area := Showcase.fit(_featured,Rect2(13,5,rect.size.x-26,rect.size.y-21))
	area.position.y += _raise
	_inspect.draw_texture_rect(_featured,Rect2(area.position+Vector2(1,2),area.size),false,Color("#030510ac"))
	_inspect.draw_texture_rect(_featured,area,false)
	Showcase.footprint(_inspect,dims,Vector2(rect.end.x-7,7),offer.color)


func _buy_item(id: String, qty: int, cost: int) -> Dictionary:
	var reason := str(GameState.merchant_gear_requirement(id).get("reason",""))
	if not reason.is_empty(): return {"ok":false,"msg":"未解锁 · " + reason}
	var d := ItemDB.get_item(id)
	var where := ""
	var purchased := ItemInstance.create(id,qty)
	purchased.cost_basis = cost
	if ItemDB.is_keychain_item(id) and GameState.keychain.has_space_for(id, qty, true):
		purchased.insured = true
		GameState.keychain.try_place_instance_auto(purchased)
		GameState._refresh_container_capacities()
		where = "已挂入钥匙串"
	elif d.cat in ["ammo","consumable"] and GameState.rig_inv.has_space_for(id, qty):
		GameState.rig_inv.try_place_instance_auto(purchased)
		where = "已放入装备袋"
	elif GameState.backpack.has_space_for(id, qty):
		GameState.backpack.try_place_instance_auto(purchased)
		where = "已放入背包"
	elif GameState.stash.has_space_for(id, qty):
		GameState.stash.try_place_instance_auto(purchased)
		where = "已送入仓库"
	else: return {"ok":false, "msg":"背包与仓库已满"}
	EstateBusiness.ledger(-cost,"商店购货",false)
	GameState.add_gold(-cost)
	GameState.add_merchant_spent(shop_kind, cost)
	return {"ok":true, "msg":"%s　%s ×%d" % [where,d.name,qty]}


func _transact() -> void:
	var key := _selection
	if _section == "sell":
		if _offers.has(key): _ask_sale(_offers[key].quote)
		return
	_catalogue()
	if not _offers.has(key):
		refresh_shop()
		return
	var offer: Dictionary = _offers[key]
	if offer.locked or offer.get("sold",false) or (offer.type != "sell" and offer.price > GameState.gold):
		refresh_shop()
		return
	if offer.type=="insure":
		preload("res://scripts/ui/cover_dialog.gd").open(self,refresh_shop)
		return
	var before := GameState.to_save_dict()
	var res: Dictionary
	var bark := "buy"
	match offer.type:
		"stock": res = _buy_item(offer.item, offer.qty, offer.price)
		"black":
			var overflow := GameState.backpack.copy_layout().add_item_auto(offer.item,offer.qty)
			if overflow > 0 and not GameState.stash.has_space_for(offer.item, overflow):
				res = {"ok":false,"msg":"背包与仓库已满"}
			else:
				GameState.daily_black_market[offer.index].sold = true
				var goods: ItemInstance = offer.instance if offer.has("instance") else ItemInstance.create(offer.item,offer.qty)
				goods.cost_basis = int(offer.price)
				if not GameState.backpack.try_place_instance_auto(goods): GameState.store_at_home(goods)
				EstateBusiness.ledger(-int(offer.price),"黑市购货",false)
				GameState.add_gold(-offer.price)
				GameState.add_merchant_spent(shop_kind, offer.price)
				res = {"ok":true,"msg":"已购入　%s ×%d" % [offer.name,offer.qty]}
		"furniture": res = GameState.buy_furniture(key)
		"barter": res = GameState.trade_collectibles(shop_kind, key)
		"room":
			res = GameState.unlock_room(offer.index, _own_materials.button_pressed)
			bark = "expand"
		"relief": res = GameState.claim_miner_relief()
		"repair":
			res = GameState.repair_all_equipped()
			bark = "repair"
	if res.get("ok",false) and offer.type!="relief" and not SaveSystem.save_game():
		GameState.load_save_dict(before)
		GameState.gold_changed.emit(GameState.gold)
		GameState.furniture_changed.emit()
		res = {"ok":false,"msg":"存档写入失败，交易已撤销"}
	if res.get("ok",false):
		_bark = NarrativeDB.get_merchant_line(shop_kind, "buy_red" if offer.get("item","") == "key_crimson_red" else bark)
	UiFeedback.result(_gold_box, res.get("ok", false), "sfx_forge" if offer.type == "repair" else ("sfx_bell" if offer.type == "room" else "sfx_coin"))
	_notify_trade(str(res.get("msg","")),res.get("ok",false))
	refresh_shop()


func _sell_everything() -> void:
	if _section == "sell" and not _batch_quote.is_empty(): _ask_sale(_batch_quote)


func _ask_sale(shown: Dictionary) -> void:
	SALE.ask(self, shown, _settle_sale)


func _settle_sale(shown: Dictionary) -> void:
	var result := EstateBuyback.settle(shown)
	UiFeedback.result(_gold_box, result.ok and result.count > 0, "sfx_coin")
	if result.ok and result.count > 0:
		_bark = NarrativeDB.get_merchant_line(shop_kind,"sell")
		_selection = ""
	_notify_trade(result.msg,result.ok)
	refresh_shop(false)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		if has_node("CoverDialog") or has_node("SaleConfirmation"): return
		var keys: Array=STORES[shop_kind][3]
		var delta := -1 if event.button_index==JOY_BUTTON_LEFT_SHOULDER else 1
		_set_section(keys[posmod(keys.find(_section)+delta,keys.size())])
		_focus_section()
		UiFeedback.focus_tick()
		get_viewport().set_input_as_handled()
		return
	if visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E)):
		close_modal()
		get_viewport().set_input_as_handled()


func _insured_art() -> Texture2D:
	for slot in ["armor","helmet","primary","secondary","legs"]:
		var item: ItemInstance=GameState.equip_slots.get(slot)
		if item!=null and not item.insured:
			return InventorySkin.item_preview(item.def_id)
	return InventorySkin.symbol("armor")
