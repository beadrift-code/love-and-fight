class_name ShopModal
extends CanvasLayer
## 白昼暗月集市三家店铺当面交易界面（单一购买入口：铁匠军械铺 / 哥特家具与扩建行 / 炼金补给铺）

signal closed

var shop_kind: String = "smith"
var _title_lbl: Label = null
var _gold_lbl: Label = null
var _list_box: VBoxContainer = null
var _status_lbl: Label = null


func _ready() -> void:
	layer = 31
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.05, 0.04, 0.08, 0.78)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.position = Vector2(36, 20)
	panel.size = Vector2(568, 320)
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_color_override("font_color", Color("#fae078"))
	header.add_child(_title_lbl)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_color_override("font_color", Color("#dba948"))
	header.add_child(_gold_lbl)

	var sell_btn := Button.new()
	sell_btn.text = "出售背包矿石奇物"
	sell_btn.pressed.connect(_on_sell_loot)
	header.add_child(sell_btn)

	var close_btn := Button.new()
	close_btn.text = "离开 [Esc]"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	_status_lbl = Label.new()
	_status_lbl.text = "欢迎光临！夜晚搜打撤带回的矿石与奇物可在此换取金币。"
	_status_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	vbox.add_child(_status_lbl)


func open_shop(kind: String) -> void:
	shop_kind = kind
	visible = true
	refresh_shop()


func close_modal() -> void:
	visible = false
	closed.emit()


func refresh_shop() -> void:
	if _list_box == null:
		return
	for c in _list_box.get_children():
		c.queue_free()

	_gold_lbl.text = "持有金币: %d G  " % GameState.gold

	if shop_kind == "smith":
		_title_lbl.text = "⚒ 巴林铁匠与军械铺（矿镐 · 泰拉魔剑 · 火铳）"
		for id in ItemDB.get_shop_items("smith"):
			_add_item_row(id, 1)
	elif shop_kind == "alchemy":
		_title_lbl.text = "⚗ 鸦羽炼金与杂货铺（火把 · 木平台 · 爆破弹 · 灵药）"
		_add_item_row("item_torch", 10)
		_add_item_row("item_platform", 15)
		_add_item_row("item_bomb", 2)
		_add_item_row("pot_heal", 1)
		_add_item_row("pot_feather", 1)
	elif shop_kind == "furniture":
		_title_lbl.text = "🕯 薇尔莉特哥特家具与窝点商行（购入后回窝点按 B 摆放）"
		_add_lair_expansion_rows()
		for fid in ItemDB.get_furniture_catalog():
			_add_furniture_row(fid)


func _add_item_row(def_id: String, pack_qty: int) -> void:
	var d: Dictionary = ItemDB.get_item(def_id)
	if d.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list_box.add_child(row)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(24, 24)
	var ip: String = str(d.get("icon", ""))
	if ip != "" and ResourceLoader.exists(ip):
		icon.texture = load(ip) as Texture2D
	row.add_child(icon)

	var total_cost: int = int(d.get("price", 20)) * pack_qty
	var qty_txt: String = (" ×%d" % pack_qty) if pack_qty > 1 else ""
	var equipped_tag: String = ""
	if def_id in [GameState.equipped_weapon, GameState.equipped_pickaxe, GameState.equipped_armor]:
		equipped_tag = " [已装备]"

	var lbl := Label.new()
	lbl.text = "%s%s%s — %s" % [str(d.get("name", "")), qty_txt, equipped_tag, str(d.get("desc", ""))]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "%d G 购买" % total_cost
	btn.disabled = (GameState.gold < total_cost)
	btn.pressed.connect(func(): _buy_gear_item(def_id, pack_qty, total_cost))
	row.add_child(btn)


func _buy_gear_item(def_id: String, qty: int, cost: int) -> void:
	if GameState.gold < cost:
		_status_lbl.text = "金币不足！"
		return
	var d: Dictionary = ItemDB.get_item(def_id)
	var cat: String = str(d.get("cat", ""))
	# Auto-equip upgraded pickaxe/weapon/armor if desired, moving old one to Stash/Backpack!
	if cat in ["weapon", "pickaxe", "armor"] and qty == 1:
		GameState.add_gold(-cost)
		var prev_id: String = ""
		if cat == "weapon":
			prev_id = GameState.equipped_weapon
			GameState.equipped_weapon = def_id
		elif cat == "pickaxe":
			prev_id = GameState.equipped_pickaxe
			GameState.equipped_pickaxe = def_id
		elif cat == "armor":
			prev_id = GameState.equipped_armor
			GameState.equipped_armor = def_id
			GameState.hp = GameState.get_max_hp()
		if prev_id != "" and prev_id != def_id:
			if GameState.backpack.add_item_auto(prev_id, 1, true) > 0:
				GameState.stash.add_item_auto(prev_id, 1, true)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已购入并直接披挂【%s】！（原装备已收回行囊/仓库）" % str(d.get("name", ""))
		GameState.state_changed.emit()
		refresh_shop()
		return

	if GameState.backpack.has_space_for(def_id, qty):
		GameState.add_gold(-cost)
		GameState.backpack.add_item_auto(def_id, qty)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已购入【%s ×%d】放入随身网格背包！" % [str(d.get("name", "")), qty]
	elif GameState.stash.has_space_for(def_id, qty):
		GameState.add_gold(-cost)
		GameState.stash.add_item_auto(def_id, qty)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "随身背包已满，【%s ×%d】已送入主宅大仓库！" % [str(d.get("name", "")), qty]
	else:
		_status_lbl.text = "背包与主宅仓库空间均已满，请先整理！"
	refresh_shop()


func _add_lair_expansion_rows() -> void:
	for i in range(1, GameState.lair_rooms.size()):
		var r: Dictionary = GameState.lair_rooms[i]
		if not bool(r.get("unlocked", false)):
			var row := HBoxContainer.new()
			_list_box.add_child(row)
			var cost: int = int(r.get("unlock_cost", 320))
			var lbl := Label.new()
			lbl.text = "★ 窝点扩建工程：【%s】（18×8 新楼层，可容纳新怪物娘定居）" % str(r.get("name", ""))
			lbl.add_theme_color_override("font_color", Color("#cfa8f5"))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var btn := Button.new()
			btn.text = "%d G 扩建" % cost
			btn.disabled = (GameState.gold < cost)
			btn.pressed.connect(func():
				var res: Dictionary = GameState.unlock_room(i)
				_status_lbl.text = str(res.get("msg", ""))
				AudioManager.play_sfx("sfx_bell", -5.0, 0.05)
				refresh_shop())
			row.add_child(btn)


func _add_furniture_row(furn_id: String) -> void:
	var f: Dictionary = ItemDB.get_furniture(furn_id)
	if f.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list_box.add_child(row)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 28)
	var sp: String = str(f.get("sprite", ""))
	if sp != "" and ResourceLoader.exists(sp):
		icon.texture = load(sp) as Texture2D
	row.add_child(icon)

	var owned: int = int(GameState.furniture_bag.get(furn_id, 0))
	var own_tag: String = (" [库存:%d]" % owned) if owned > 0 else ""
	var price: int = int(f.get("price", 100))

	var lbl := Label.new()
	lbl.text = "%s (%d×%d格)%s — %s" % [
		str(f.get("name", "")), int(f.get("tw", 1)), int(f.get("th", 1)), own_tag, str(f.get("desc", ""))
	]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "%d G 购入" % price
	btn.disabled = (GameState.gold < price)
	btn.pressed.connect(func():
		var res: Dictionary = GameState.buy_furniture(furn_id)
		if bool(res.get("ok", false)):
			AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = str(res.get("msg", ""))
		refresh_shop())
	row.add_child(btn)


func _on_sell_loot() -> void:
	var res: Dictionary = GameState.sell_all_backpack_loot()
	var cnt: int = int(res.get("count", 0))
	if cnt > 0:
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已收购 %d 件矿石/普通奇物，支付 +%d G！" % [cnt, int(res.get("gold", 0))]
	else:
		_status_lbl.text = "随身背包里暂无可收购的矿石或普通奇物。"
	refresh_shop()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			close_modal()
			get_viewport().set_input_as_handled()
