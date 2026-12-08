class_name WorkbenchModal
extends CanvasLayer
## 领主主宅多功能工坊界面：
## - Tab 0: 矿石锻造与武器改装附魔台（消音器/扩容/血晶穿甲/嗜血符文 + 矿石手搓开锁器/炸弹/穿甲弹/绳索）
## - Tab 1: 商人每日悬赏委托板（追踪击杀/摸箱/挖矿/下探/讨伐进度，领取金币、声望与专属金库/红卡钥匙！）
## - Tab 2: 大红战利品陈列室 & 奇物/怪物图鉴收集
## - Tab 3: 一键出击补给预设（一键配齐开锁器/绷带/夹板/药水/火把/平台/弹药）

signal closed

var current_tab: int = 0
var _tab_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _status_lbl: Label = null


func _ready() -> void:
	layer = 33
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.08, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(26, 16)
	panel.size = Vector2(588, 328)
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	vb.add_child(header)

	var names: Array[String] = ["锻造与改装", "悬赏", "陈列与图鉴", "出击补给"]
	for i in range(names.size()):
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.pressed.connect(func():
			current_tab = i
			refresh_ui())
		header.add_child(b)
		_tab_btns.append(b)

	var close_b := Button.new()
	close_b.text = "关闭 [Esc]"
	close_b.pressed.connect(close_modal)
	header.add_child(close_b)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 5)
	sc.add_child(_list_box)

	_status_lbl = Label.new()
	_status_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	vb.add_child(_status_lbl)


func open_tab(tab_idx: int = 0) -> void:
	current_tab = clampi(tab_idx, 0, 3)
	visible = true
	refresh_ui()


func close_modal() -> void:
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _list_box == null: return
	for c in _list_box.get_children(): c.queue_free()
	for i in range(_tab_btns.size()):
		_tab_btns[i].set_pressed_no_signal(i == current_tab)

	if current_tab == 0:
		_render_forge_and_mods()
	elif current_tab == 1:
		_render_bounty_quests()
	elif current_tab == 2:
		_render_trophies_and_codex()
	elif current_tab == 3:
		_render_restock_preset()


func _render_forge_and_mods() -> void:
	var wpn_id: String = GameState.equipped_weapon
	var wname: String = str(ItemDB.get_item(wpn_id).get("name", wpn_id))
	var h1 := Label.new()
	h1.text = "◆ 当前主手武器改装/附魔：【%s】（持有金币 %dG | 铜:%d 铁:%d 秘银:%d 金:%d 血晶:%d）" % [
		wname, GameState.gold,
		GameState.count_all_owned("ore_copper"), GameState.count_all_owned("ore_iron"),
		GameState.count_all_owned("ore_mithril"), GameState.count_all_owned("ore_gold"),
		GameState.count_all_owned("ore_bloodstone")
	]
	h1.add_theme_color_override("font_color", Color("#fae078"))
	_list_box.add_child(h1)

	for mid in ItemDB.WEAPON_MODS.keys():
		var md: Dictionary = ItemDB.WEAPON_MODS[mid]
		var installed: bool = GameState.has_weapon_mod(wpn_id, mid)
		var row := HBoxContainer.new()
		_list_box.add_child(row)
		var ore_s: String = ""
		for oid in (md["cost_ores"] as Dictionary).keys():
			ore_s += "%s×%d " % [str(ItemDB.get_item(str(oid)).get("name", "")).left(2), int(md["cost_ores"][oid])]
		var lbl := Label.new()
		lbl.text = "【%s】%s (消耗: %s+ %dG)" % [str(md["name"]), str(md["desc"]), ore_s, int(md["cost_gold"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "已安装" if installed else "改装附魔"
		btn.disabled = installed
		btn.pressed.connect(func():
			var r: Dictionary = GameState.install_weapon_mod(wpn_id, mid)
			_status_lbl.text = str(r["msg"])
			if bool(r["ok"]): AudioManager.play_sfx("sfx_parry", -4.0, 0.08)
			refresh_ui())
		row.add_child(btn)

	var h2 := Label.new()
	h2.text = "\n◆ 矿石手工锻造/炼金配方（直接把挖回的矿变成下矿神装！）"
	h2.add_theme_color_override("font_color", Color("#cfa8f5"))
	_list_box.add_child(h2)
	for rid: String in GameState.ORE_RECIPES:
		var rec: Dictionary = GameState.ORE_RECIPES[rid]
		var ingredients := PackedStringArray()
		for ore_id: String in rec.ores:
			ingredients.append("%s ×%d" % [ItemDB.get_item(ore_id).name, rec.ores[ore_id]])
		var row2 := HBoxContainer.new()
		_list_box.add_child(row2)
		var l2 := Label.new()
		l2.text = "%s ×%d（%s）" % [ItemDB.get_item(rec.out).name, rec.qty, " + ".join(ingredients)]
		l2.add_theme_color_override("font_color", ItemDB.get_item_color(rec.out))
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(l2)
		var b2 := Button.new()
		b2.text = "锻造合成"
		b2.pressed.connect(func():
			var r2: Dictionary = GameState.craft_supply_from_ores(rid)
			_status_lbl.text = str(r2["msg"])
			if bool(r2["ok"]): AudioManager.play_sfx("sfx_coin", -4.0, 0.1)
			refresh_ui())
		row2.add_child(b2)


func _render_bounty_quests() -> void:
	var h := Label.new()
	h.text = "◆ 今日商人悬赏委托（完成后领取高额金币、商人声望与专属金库/红卡门禁钥匙！）"
	h.add_theme_color_override("font_color", Color("#fae078"))
	_list_box.add_child(h)

	for i in range(GameState.active_quests.size()):
		var q: Dictionary = GameState.active_quests[i]
		var done: bool = int(q["progress"]) >= int(q["target"])
		var claimed: bool = bool(q["claimed"])
		var rname: String = str(ItemDB.get_item(str(q["reward_item"])).get("name", ""))
		var row := HBoxContainer.new()
		_list_box.add_child(row)
		var lbl := Label.new()
		lbl.text = "【%s】进度: %d / %d  |  奖励: %dG + [%s]" % [
			str(q["title"]), int(q["progress"]), int(q["target"]), int(q["reward_gold"]), rname
		]
		lbl.add_theme_color_override("font_color", Color("#6ee08a") if done else Color("#ded5d8"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "已领取" if claimed else ("领取悬赏!" if done else "进行中")
		btn.disabled = claimed or not done
		btn.pressed.connect(func():
			var r: Dictionary = GameState.claim_quest_reward(i)
			_status_lbl.text = str(r["msg"])
			if bool(r["ok"]): AudioManager.play_sfx("sfx_bell", -3.0, 0.06)
			refresh_ui())
		row.add_child(btn)


func _render_trophies_and_codex() -> void:
	var h := Label.new()
	h.text = "主宅珍品陈列架"
	h.add_theme_color_override("font_color", Color("#ff5c6c"))
	_list_box.add_child(h)

	for tid in ["relic_heart_of_moon", "relic_painting", "relic_idol", "relic_chalice", "relic_abyss_core"]:
		var d: Dictionary = ItemDB.get_item(tid)
		var mounted: bool = GameState.displayed_trophies.has(tid)
		var own: int = GameState.count_all_owned(tid)
		var row := HBoxContainer.new()
		_list_box.add_child(row)
		var icon := TextureRect.new()
		icon.texture = load(d.icon)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(20,20)
		row.add_child(icon)
		var lbl := Label.new()
		lbl.text = "★ %s (估值 %dG) — %s" % [str(d.get("name", "")), int(d.get("sell_value", 0)), "已永久陈列于主宅！" if mounted else ("持有 %d 件" % own)]
		lbl.add_theme_color_override("font_color", ItemDB.get_item_color(tid))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "已陈列" if mounted else "上架陈列"
		btn.disabled = mounted or own <= 0
		btn.pressed.connect(func():
			var r: Dictionary = GameState.mount_trophy_to_pedestal(tid)
			_status_lbl.text = str(r["msg"])
			if bool(r["ok"]): AudioManager.play_sfx("sfx_reveal_high", -3.0, 0.05)
			refresh_ui())
		row.add_child(btn)

	var codex := Label.new()
	codex.text = "\n◆ 暗月图鉴收集进度：已鉴定物品 %d / %d 种  |  已讨伐怪物 %d 种" % [
		GameState.discovered_items.size(), ItemDB.ITEMS.size(), GameState.discovered_mobs.size()
	]
	codex.add_theme_color_override("font_color", Color("#8ce6eb"))
	_list_box.add_child(codex)


func _render_restock_preset() -> void:
	var h := Label.new()
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.text = "◆ 一键出击战术补给预设\n点击下方按钮将自动按当前缺口补齐：\n• 秘银开锁器具补至 3 把   • 野战止血绷带补至 2 卷   • 外科固定夹板补至 1 副\n• 猩红愈合药剂补至 2 瓶   • 火把补至 15 支   • 木平台补至 20 块   • 通用弹药补至 30 发"
	_list_box.add_child(h)

	var btn := Button.new()
	btn.text = "⚡ 一键补齐全部出击物资 (持有 %dG)" % GameState.gold
	btn.custom_minimum_size = Vector2(260, 34)
	btn.pressed.connect(func():
		var r: Dictionary = GameState.quick_restock_preset()
		_status_lbl.text = str(r["msg"])
		if bool(r["ok"]): AudioManager.play_sfx("sfx_coin", -4.0, 0.08)
		refresh_ui())
	_list_box.add_child(btn)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			close_modal()
			var vp: Viewport = get_viewport()
			if vp != null: vp.set_input_as_handled()
