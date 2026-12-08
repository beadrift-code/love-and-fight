class_name ShopModal
extends CanvasLayer
## 完整商人系统：3 位商人声望等级 (Lv.1~3)、铁匠维修与战前投保、炼金每日黑市特价、差异化溢价收购(1.2x)、暗区6阶品质标色

signal closed

var shop_kind: String = "smith"
var _smith_filter: String = "ranged"
var _title_lbl: Label = null
var _rep_lbl: Label = null
var _gold_lbl: Label = null
var _list_box: VBoxContainer = null
var _status_lbl: Label = null
var _bark_lbl: Label = null
var _util_box: HBoxContainer = null
var _filter_box: HBoxContainer = null


func _ready() -> void:
	layer = 31
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.05, 0.04, 0.08, 0.42)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.position = Vector2(26, 16)
	panel.size = Vector2(588, 328)
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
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

	var close_btn := Button.new()
	close_btn.text = "离开 [Esc]"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	_bark_lbl = Label.new()
	_bark_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark_lbl.add_theme_font_size_override("font_size", 11)
	_bark_lbl.add_theme_color_override("font_color", Color("#d8cbd4"))
	vbox.add_child(_bark_lbl)

	# Sub-bar: Reputation Level + Merchant Services (Repair / Insure / Premium Sell)
	_util_box = HBoxContainer.new()
	_util_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_util_box)

	_rep_lbl = Label.new()
	_rep_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rep_lbl.add_theme_color_override("font_color", Color("#cfa8f5"))
	_util_box.add_child(_rep_lbl)

	# Smithy category filter tabs (Ranged / Melee / Armor / Bags & Rigs / Ammo & Picks)
	_filter_box = HBoxContainer.new()
	_filter_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_filter_box)
	var tabs: Array[Array] = [
		["ranged", "枪械与弓弩"],
		["melee", "近战"],
		["armor", "护甲"],
		["bag_rig", "背包与装备袋"],
		["ammo_pick", "矿镐/穿甲弹"],
	]
	for t in tabs:
		var fk: String = str(t[0])
		var fb := Button.new()
		fb.text = str(t[1])
		fb.pressed.connect(func():
			_smith_filter = fk
			refresh_shop())
		_filter_box.add_child(fb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	_status_lbl = Label.new()
	_status_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	vbox.add_child(_status_lbl)


func open_shop(kind: String) -> void:
	shop_kind = kind
	visible = true
	var m_lvl: int = GameState.get_merchant_level(shop_kind)
	if _bark_lbl != null:
		_bark_lbl.text = NarrativeDB.get_merchant_line(shop_kind, "open_lv3" if m_lvl >= 3 else "open")
	refresh_shop()


func close_modal() -> void:
	visible = false
	closed.emit()


func refresh_shop() -> void:
	if _list_box == null:
		return
	for c in _list_box.get_children():
		c.queue_free()
	# Rebuild service buttons in _util_box (keep _rep_lbl at index 0)
	for i in range(_util_box.get_child_count() - 1, 0, -1):
		_util_box.get_child(i).queue_free()

	var m_lvl: int = GameState.get_merchant_level(shop_kind)
	var spent: int = int(GameState.merchant_spent.get(shop_kind, 0))
	var next_req: int = 600 if m_lvl == 1 else (1800 if m_lvl == 2 else 1800)
	_gold_lbl.text = "%d G" % GameState.gold
	_rep_lbl.text = "商人声望 Lv.%d (流水 %d/%dG)" % [m_lvl, spent, next_req]

	if shop_kind == "smith":
		_title_lbl.text = "巴林 · 军械与维修"
		var r_cost: int = GameState.get_repair_all_cost()
		var rep_btn := Button.new()
		rep_btn.text = "满耐久" if r_cost <= 0 else "维修护甲(%dG)" % r_cost
		rep_btn.disabled = (r_cost <= 0 or GameState.gold < r_cost)
		rep_btn.pressed.connect(func():
			var r: Dictionary = GameState.repair_all_equipped()
			_status_lbl.text = str(r.get("msg", ""))
			if bool(r.get("ok", false)):
				AudioManager.play_sfx("sfx_parry", -4.0, 0.08)
				if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line("smith", "repair")
			refresh_shop())
		_util_box.add_child(rep_btn)

		var i_cost: int = GameState.get_insure_all_cost()
		var ins_btn := Button.new()
		ins_btn.text = "全已投保" if i_cost <= 0 else "一键投保(%dG)" % i_cost
		ins_btn.disabled = (i_cost <= 0 or GameState.gold < i_cost)
		ins_btn.pressed.connect(func():
			var r2: Dictionary = GameState.insure_all_equipped()
			_status_lbl.text = str(r2.get("msg", ""))
			if bool(r2.get("ok", false)):
				AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
				if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line("smith", "insure")
			refresh_shop())
		_util_box.add_child(ins_btn)

	var sell_btn := Button.new()
	sell_btn.text = "溢价售出古董(1.2x)" if shop_kind == "furniture" else ("溢价售出矿石(1.2x)" if shop_kind == "alchemy" else "收购矿石奇物")
	sell_btn.pressed.connect(_on_sell_loot)
	_util_box.add_child(sell_btn)

	if _filter_box != null:
		_filter_box.visible = (shop_kind == "smith")

	if shop_kind == "smith":
		for id in ItemDB.get_shop_items("smith", _smith_filter):
			var pack_n: int = 30 if str(ItemDB.get_item(id).get("cat", "")) == "ammo" else 1
			_add_item_row(id, pack_n, m_lvl)
	elif shop_kind == "alchemy":
		_title_lbl.text = "鸦羽 · 炼金与黑市"
		_add_daily_black_market_rows()
		_add_item_row("item_lockpick", 3, m_lvl)
		_add_item_row("item_torch", 15, m_lvl)
		_add_item_row("item_platform", 15, m_lvl)
		_add_item_row("item_rope", 15, m_lvl)
		_add_item_row("item_bomb", 2, m_lvl)
		_add_item_row("pot_heal", 1, m_lvl)
		_add_item_row("pot_crimson_elixir", 1, m_lvl)
		_add_item_row("pot_feather", 1, m_lvl)
	elif shop_kind == "furniture":
		_title_lbl.text = "薇尔莉特 · 家具与房屋"
		_add_lair_expansion_rows()
		for fid in ItemDB.get_furniture_catalog():
			_add_furniture_row(fid, m_lvl)


func _add_daily_black_market_rows() -> void:
	var head := Label.new()
	head.text = "今日特价 · 七八折"
	head.add_theme_color_override("font_color", Color("#ff5c6c"))
	_list_box.add_child(head)
	for idx in range(GameState.daily_black_market.size()):
		var entry: Dictionary = GameState.daily_black_market[idx]
		var def_id: String = str(entry["def_id"])
		var d: Dictionary = ItemDB.get_item(def_id)
		var qty: int = int(entry["qty"])
		var cost: int = int(entry["price"])
		var sold: bool = bool(entry["sold"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_list_box.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s ×%d — %s" % [str(d.get("name", "")), qty, str(d.get("desc", ""))]
		lbl.add_theme_color_override("font_color", ItemDB.get_item_color(def_id))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "已售罄" if sold else "%dG 抢购" % cost
		btn.disabled = sold or (GameState.gold < cost)
		btn.pressed.connect(func():
			if GameState.gold < cost or bool(entry["sold"]): return
			if GameState.backpack.has_space_for(def_id, qty) or GameState.stash.has_space_for(def_id, qty):
				GameState.add_gold(-cost)
				GameState.add_merchant_spent("alchemy", cost)
				entry["sold"] = true
				var rem: int = GameState.backpack.add_item_auto(def_id, qty)
				if rem > 0: GameState.stash.add_item_auto(def_id, rem)
				AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
				_status_lbl.text = "黑市抢购成功：【%s ×%d】！" % [str(d.get("name", "")), qty]
				refresh_shop()
			else:
				_status_lbl.text = "背包与仓库空间已满！")
		row.add_child(btn)


func _add_item_row(def_id: String, pack_qty: int, m_lvl: int) -> void:
	var d: Dictionary = ItemDB.get_item(def_id)
	if d.is_empty(): return
	var req_r: int = int(d.get("req_rep", 1))
	var locked: bool = m_lvl < req_r
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_list_box.add_child(row)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(22, 22)
	var ip: String = str(d.get("icon", ""))
	if ip != "" and ResourceLoader.exists(ip):
		icon.texture = load(ip) as Texture2D
	row.add_child(icon)

	var disc: float = float(GameState.get_accessory_modifiers()["shop_discount"])
	var total_cost: int = maxi(1, int(round(float(int(d.get("price", 20)) * pack_qty) * (1.0 - disc))))
	var qty_txt: String = (" ×%d" % pack_qty) if pack_qty > 1 else ""
	var lbl := Label.new()
	lbl.text = str(d.name) + qty_txt
	lbl.tooltip_text = str(d.get("desc", ""))
	if d.cat == "ammo":
		var boxes := ceili(float(pack_qty) / int(d.max_stack))
		var weight := pack_qty * float(d.weight) + boxes * float(d.pack_weight)
		lbl.tooltip_text += "\n每盒 %d×%d 格 · 最多 %d 发\n本次 %d 发，含盒 %.2f kg" % [d.w, d.h, d.max_stack, pack_qty, weight]
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl.add_theme_color_override("font_color", ItemDB.get_item_color(def_id))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "需Lv.%d" % req_r if locked else "%dG 购买" % total_cost
	btn.disabled = locked or (GameState.gold < total_cost)
	btn.pressed.connect(func(): _buy_gear_item(def_id, pack_qty, total_cost))
	row.add_child(btn)


func _buy_gear_item(def_id: String, qty: int, cost: int) -> void:
	if GameState.gold < cost:
		_status_lbl.text = "金币不足！"
		return
	var d: Dictionary = ItemDB.get_item(def_id)
	var slot_nm: String = GameState.slot_for_item_cat(str(d.get("cat", "")))
	if slot_nm != "" and qty == 1:
		GameState.add_gold(-cost)
		GameState.add_merchant_spent(shop_kind, cost)
		var prev: ItemInstance = GameState.equip_item_by_id(slot_nm, def_id, false)
		if prev != null:
			if not GameState.backpack.try_place_instance_auto(prev):
				GameState.store_at_home(prev)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已购入并装备【%s】！（记得战前投保，原装备已退回行囊/仓库）" % str(d.get("name", ""))
		refresh_shop()
		return

	if ItemDB.is_keychain_item(def_id) and GameState.keychain.has_space_for(def_id, qty, true):
		GameState.add_gold(-cost)
		GameState.add_merchant_spent(shop_kind, cost)
		GameState.keychain.add_item_auto(def_id, qty, true)
		GameState._refresh_container_capacities()
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已购入【%s ×%d】挂入暗月钥匙串（阵亡不掉）！" % [str(d.get("name", "")), qty]
		if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line(shop_kind, "buy_red" if def_id == "key_crimson_red" else "buy")
	elif GameState.rig_inv.has_space_for(def_id, qty) and str(d.get("cat", "")) in ["ammo", "consumable"]:
		GameState.add_gold(-cost)
		GameState.add_merchant_spent(shop_kind, cost)
		GameState.rig_inv.add_item_auto(def_id, qty)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已购入【%s ×%d】装入战术胸挂！" % [str(d.get("name", "")), qty]
		if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line(shop_kind, "buy_red" if def_id == "key_crimson_red" else "buy")
	elif GameState.backpack.has_space_for(def_id, qty):
		GameState.add_gold(-cost)
		GameState.add_merchant_spent(shop_kind, cost)
		GameState.backpack.add_item_auto(def_id, qty)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已购入【%s ×%d】放入随身背包！" % [str(d.get("name", "")), qty]
		if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line(shop_kind, "buy_red" if def_id == "key_crimson_red" else "buy")
	elif GameState.stash.has_space_for(def_id, qty):
		GameState.add_gold(-cost)
		GameState.add_merchant_spent(shop_kind, cost)
		GameState.stash.add_item_auto(def_id, qty)
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "随身已满，【%s ×%d】已送入主宅仓库！" % [str(d.get("name", "")), qty]
		if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line(shop_kind, "buy_red" if def_id == "key_crimson_red" else "buy")
	else:
		_status_lbl.text = "所有网格空间已满，请先整理！"
	refresh_shop()


func _add_lair_expansion_rows() -> void:
	for i in range(1, GameState.lair_rooms.size()):
		var r: Dictionary = GameState.lair_rooms[i]
		if not bool(r.get("unlocked", false)):
			var row := HBoxContainer.new()
			_list_box.add_child(row)
			var cost: int = int(r.get("unlock_cost", 320))
			var lbl := Label.new()
			lbl.text = "★ 扩建新窝点：【%s】（18×8 室内空间，可入住新怪物娘）" % str(r.get("name", ""))
			lbl.add_theme_color_override("font_color", Color("#cfa8f5"))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var btn := Button.new()
			btn.text = "%dG 扩建" % cost
			btn.disabled = (GameState.gold < cost)
			btn.pressed.connect(func():
				var res: Dictionary = GameState.unlock_room(i)
				_status_lbl.text = str(res.get("msg", ""))
				if bool(res.get("ok", false)) and _bark_lbl != null:
					_bark_lbl.text = NarrativeDB.get_merchant_line("furniture", "expand")
				AudioManager.play_sfx("sfx_bell", -5.0, 0.05)
				refresh_shop())
			row.add_child(btn)


func _add_furniture_row(furn_id: String, m_lvl: int) -> void:
	var f: Dictionary = ItemDB.get_furniture(furn_id)
	if f.is_empty(): return
	var req_r: int = int(f.get("req_rep", 1))
	var locked: bool = m_lvl < req_r
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_list_box.add_child(row)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(24, 24)
	var sp: String = str(f.get("sprite", ""))
	if sp != "" and ResourceLoader.exists(sp):
		icon.texture = load(sp) as Texture2D
	row.add_child(icon)

	var owned: int = int(GameState.furniture_bag.get(furn_id, 0))
	var own_tag: String = (" [库存:%d]" % owned) if owned > 0 else ""
	var price: int = int(f.get("price", 100))

	var lbl := Label.new()
	lbl.text = "%s · %d×%d%s" % [f.name, int(f.tw), int(f.th), own_tag]
	lbl.tooltip_text = str(f.get("desc", ""))
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "需Lv.%d" % req_r if locked else "%dG 购入" % price
	btn.disabled = locked or (GameState.gold < price)
	btn.pressed.connect(func():
		var res: Dictionary = GameState.buy_furniture(furn_id)
		if bool(res.get("ok", false)):
			AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
			if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line("furniture", "buy")
		_status_lbl.text = str(res.get("msg", ""))
		refresh_shop())
	row.add_child(btn)


func _on_sell_loot() -> void:
	var res: Dictionary = GameState.sell_all_backpack_loot(shop_kind)
	var cnt: int = int(res.get("count", 0))
	if cnt > 0:
		AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		_status_lbl.text = "已收购 %d 件战利品，支付 +%d G 并提升商人声望！" % [cnt, int(res.get("gold", 0))]
		if _bark_lbl != null: _bark_lbl.text = NarrativeDB.get_merchant_line(shop_kind, "sell")
	else:
		_status_lbl.text = "随身背包里暂无可收购的普通矿石或非礼物奇物。"
	refresh_shop()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			close_modal()
			get_viewport().set_input_as_handled()
