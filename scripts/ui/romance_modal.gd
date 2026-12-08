class_name RomanceModal
extends CanvasLayer
## 全 5 位怪物娘恋爱互动、分支选项对话、奇物赠礼、多窝点验收定居、恋人回礼与下矿契约缔结界面

signal closed

var girl_id: String = "vivian"
var current_expr: int = 0

var _portrait_rect: TextureRect = null
var _portrait_atlas: AtlasTexture = null
var _name_lbl: Label = null
var _tier_lbl: Label = null
var _lair_diag_lbl: Label = null
var _dialog_lbl: Label = null
var _actions_box: HBoxContainer = null
var _gifts_box: HBoxContainer = null


func _ready() -> void:
	layer = 32
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.05, 0.03, 0.08, 0.80)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.position = Vector2(24, 18)
	panel.size = Vector2(592, 324)
	root.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	panel.add_child(hbox)

	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(142, 0)
	left_v.add_theme_constant_override("separation", 5)
	hbox.add_child(left_v)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.custom_minimum_size = Vector2(128, 160)
	_portrait_atlas = AtlasTexture.new()
	_portrait_atlas.atlas = load("res://assets/sprites/portraits/vivian_portraits.png") as Texture2D
	_portrait_atlas.region = Rect2(0, 0, 128, 160)
	_portrait_rect.texture = _portrait_atlas
	left_v.add_child(_portrait_rect)

	_tier_lbl = Label.new()
	_tier_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tier_lbl.add_theme_color_override("font_color", Color("#e85d68"))
	left_v.add_child(_tier_lbl)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 5)
	hbox.add_child(right_v)

	var top_bar := HBoxContainer.new()
	right_v.add_child(top_bar)

	_name_lbl = Label.new()
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_lbl.add_theme_color_override("font_color", Color("#fae078"))
	top_bar.add_child(_name_lbl)

	var close_btn := Button.new()
	close_btn.text = "告别 [Esc]"
	close_btn.pressed.connect(close_modal)
	top_bar.add_child(close_btn)

	_lair_diag_lbl = Label.new()
	_lair_diag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lair_diag_lbl.add_theme_color_override("font_color", Color("#8ce6eb"))
	right_v.add_child(_lair_diag_lbl)

	var dlg_panel := PanelContainer.new()
	dlg_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(dlg_panel)

	_dialog_lbl = Label.new()
	_dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	dlg_panel.add_child(_dialog_lbl)

	_gifts_box = HBoxContainer.new()
	_gifts_box.add_theme_constant_override("separation", 5)
	right_v.add_child(_gifts_box)

	_actions_box = HBoxContainer.new()
	_actions_box.add_theme_constant_override("separation", 5)
	right_v.add_child(_actions_box)


func open_for_girl(gid: String) -> void:
	girl_id = gid
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	if _portrait_rect != null:
		_portrait_rect.modulate = gdef.get("tint", Color.WHITE)
	var tier: int = GameState.get_affection_tier(girl_id)
	current_expr = 1 if tier >= 2 else 0
	visible = true
	_refresh_view(_greeting_line())


func close_modal() -> void:
	visible = false
	closed.emit()


func _set_expression(expr_idx: int) -> void:
	current_expr = clampi(expr_idx, 0, 3)
	if _portrait_atlas != null:
		_portrait_atlas.region = Rect2(float(current_expr * 128), 0.0, 128.0, 160.0)


func _greeting_line() -> String:
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var settled: bool = (str(gs.get("status", "")) == "settled")
	var tier: int = GameState.get_affection_tier(girl_id)
	var th_nm: String = ItemDB.get_theme_label(str(gdef.get("theme", "gothic_crimson")))
	if not settled:
		return "「贵安，领主大人。我是%s·%s。如果在月底（还剩 %d 天）前，你能为我布置一间达标的【%s】主题窝点，我就正式搬进来长住，并把【%s】契约赐福借给你下探深渊！」" % [
			str(gdef.get("title", "")), str(gdef.get("name", "")),
			GameState.get_days_left_in_month(), th_nm, str(gdef.get("blessing_name", ""))
		]
	if tier >= 3:
		return "「你平安从深渊回来真是太好了♥ 这间【%s】窝点每天都让我感到安心。只要有你在身边，哪怕是绝密大红也比不上与你共度的永夜时光。」" % th_nm
	return "「欢迎回到领地！这间【%s】窝点布置得真合我心意。今晚下探记得带上我的【%s】契约，遇到重甲精英时别忘了换穿甲弹！」" % [
		th_nm, str(gdef.get("blessing_name", ""))
	]


func _best_room_status_text() -> Dictionary:
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var th_k: String = str(gdef.get("theme", "gothic_crimson"))
	var best_msg: String = "暂无可用空闲窝点（可去家具商行扩建新楼层）"
	for r_idx in range(1, GameState.lair_rooms.size()):
		var r: Dictionary = GameState.lair_rooms[r_idx]
		if not bool(r.get("unlocked", false)): continue
		var res_id: String = str(r.get("resident_id", ""))
		if res_id != "" and res_id != girl_id: continue
		var chk: Dictionary = GameState.can_girl_move_into_room(girl_id, r_idx)
		var ev: Dictionary = GameState.evaluate_room(r_idx)
		var th_sc: int = int((ev.get("themes", {}) as Dictionary).get(th_k, 0))
		if bool(chk.get("ok", false)):
			return {"can": true, "text": "★【%s】已达标！(舒适 %d | %s %d) 可立即邀请定居！" % [str(r["name"]), int(ev["comfort"]), ItemDB.get_theme_label(th_k), th_sc]}
		best_msg = "◆【%s】进度：%s | 舒适 %d/%d | %s %d/%d" % [
			str(r["name"]), str(chk.get("msg", "")), int(ev["comfort"]), int(gdef.get("req_comfort", 60)),
			ItemDB.get_theme_label(th_k), th_sc, int(gdef.get("req_theme_score", 45))
		]
	return {"can": false, "text": best_msg}


func _refresh_view(dialogue_text: String) -> void:
	_set_expression(current_expr)
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var aff: int = int(gs.get("affection", 0))
	var settled: bool = (str(gs.get("status", "")) == "settled")

	_name_lbl.text = "♥ %s · %s" % [str(gdef.get("name", "")), str(gdef.get("title", ""))]
	var status_str: String = "已定居窝点" if settled else ("驿站到访中(剩%d天)" % GameState.get_days_left_in_month())
	_tier_lbl.text = "关系: %s\n好感: ♥ %d (110赠传说装备)\n状态: %s\n\n【契约赐福】\n%s" % [
		GameState.get_relationship_label(girl_id), aff, status_str, str(gdef.get("blessing_name", ""))
	]

	var room_diag: Dictionary = {"can": false, "text": ""}
	if settled:
		var r_idx: int = int(gs.get("lair_idx", 1))
		var ev: Dictionary = GameState.evaluate_room(r_idx)
		var st_n: int = int(ev.get("stars", 1))
		var set_t: int = int(ev.get("set_tier", 0))
		var set_txt: String = (" | %d件套装共鸣!" % set_t) if set_t > 0 else ""
		_lair_diag_lbl.text = "◆ 定居于【%s】 %d★ | 舒适 %d%s（每日 +%d♥%s）" % [
			str(GameState.lair_rooms[r_idx]["name"]), st_n, int(ev.get("comfort", 0)), set_txt,
			int(ev.get("daily_aff", 3)), " · 满星协助双倍!" if st_n >= 5 else ""
		]
	else:
		room_diag = _best_room_status_text()
		_lair_diag_lbl.text = str(room_diag["text"])

	_dialog_lbl.text = dialogue_text

	for c in _gifts_box.get_children(): c.queue_free()
	for c in _actions_box.get_children(): c.queue_free()

	for gid_item in ["gift_blood_wine", "gift_silk_amber", "ore_bloodstone", "relic_chalice", "relic_idol", "relic_painting", "relic_heart_of_moon"]:
		var total_have: int = GameState.count_carried_item(gid_item) + GameState.stash.count_def(gid_item)
		if total_have > 0:
			var idef: Dictionary = ItemDB.get_item(gid_item)
			var gbtn := Button.new()
			gbtn.text = "赠【%s】(%d)" % [str(idef.get("name", "")).left(6), total_have]
			gbtn.disabled = bool(gs.get("gifted_today", false))
			gbtn.pressed.connect(func(): _on_gift(gid_item))
			_gifts_box.add_child(gbtn)

	# Branching Dialogue Options!
	if not bool(gs.get("talked_today", false)):
		var b1 := Button.new()
		b1.text = "夸赞她的品味 (+14♥)"
		b1.pressed.connect(func(): _on_branch_talk(true))
		_actions_box.add_child(b1)

		var b2 := Button.new()
		b2.text = "聊今晚深渊战术 (+8♥)"
		b2.pressed.connect(func(): _on_branch_talk(false))
		_actions_box.add_child(b2)
	else:
		var b3 := Button.new()
		b3.text = "继续闲聊"
		b3.pressed.connect(func(): _on_branch_talk(false))
		_actions_box.add_child(b3)

	if not settled:
		var settle_btn := Button.new()
		settle_btn.text = "邀请入住达标窝点!"
		settle_btn.disabled = not bool(room_diag["can"])
		settle_btn.pressed.connect(_on_invite_settle)
		_actions_box.add_child(settle_btn)

	if settled:
		var ast_btn := Button.new()
		var claimed_ast: bool = bool(gs.get("assist_claimed_today", false))
		ast_btn.text = "今日协助已领" if claimed_ast else "领取今日家园协助!"
		ast_btn.disabled = claimed_ast
		ast_btn.pressed.connect(func():
			var ar: Dictionary = GameState.claim_girl_daily_assist(girl_id)
			if bool(ar["ok"]): AudioManager.play_sfx("sfx_reveal_high", -4.0, 0.08)
			current_expr = 1
			_refresh_view(str(ar["msg"])))
		_actions_box.add_child(ast_btn)

		var date_btn := Button.new()
		var dated_ok: bool = bool(gs.get("dated_today", false))
		date_btn.text = "今日约会完成" if dated_ok else "室内家具约会(+12♥)"
		date_btn.disabled = dated_ok
		date_btn.pressed.connect(func():
			var dr: Dictionary = GameState.trigger_furniture_date(girl_id, true)
			if bool(dr["ok"]): AudioManager.play_sfx("sfx_bell", -4.0, 0.08)
			current_expr = 1
			_refresh_view(str(dr["msg"])))
		_actions_box.add_child(date_btn)

	var pact_btn := Button.new()
	var is_active: bool = (GameState.active_partner_id == girl_id)
	pact_btn.text = "★ 主契约中" if is_active else "设为主契约"
	pact_btn.disabled = is_active
	pact_btn.pressed.connect(_on_select_pact)
	_actions_box.add_child(pact_btn)

	if GameState.can_use_dual_pact() and not is_active:
		var sub_btn := Button.new()
		var is_sub: bool = (GameState.secondary_partner_id == girl_id)
		sub_btn.text = "★ 副契约共鸣中" if is_sub else "设为副契约(双共鸣)"
		sub_btn.disabled = is_sub
		sub_btn.pressed.connect(func():
			var sr: Dictionary = GameState.set_secondary_partner(girl_id)
			if bool(sr["ok"]): AudioManager.play_sfx("sfx_reveal_high", -4.0, 0.06)
			_refresh_view(str(sr["msg"])))
		_actions_box.add_child(sub_btn)


func _on_branch_talk(romantic: bool) -> void:
	var res: Dictionary = GameState.talk_to_girl(girl_id, 6 if romantic else 0)
	var gain: int = int(res.get("gain", 0))
	var rew: String = str(res.get("reward_msg", ""))
	AudioManager.play_sfx("sfx_bell", -7.0, 0.12)
	if gain > 0:
		current_expr = 2 if romantic else 1
		var line: String = "「呀……突然这么直白地夸我，真是狡猾呢♥ 下次下矿可得把最好的战利品带给我看！」" if romantic else "「地下第二层的青砖密室藏着高概率出 T5 大金与 T6 绝密大红的保险箱，多带几颗黑火药炸弹与穿甲银弹最稳妥！」"
		_refresh_view("%s（好感 +%d）%s" % [line, gain, ("\n" + rew) if rew != "" else ""])
	else:
		current_expr = 1
		_refresh_view("「今晚下探时按 M 随时看战争迷雾大地图确认固定撤离点方位，按 Shift 翻滚躲开守坛骑士的二阶段红光弹幕哦！」")


func _on_gift(item_def_id: String) -> void:
	var res: Dictionary = GameState.gift_item_to_girl(girl_id, item_def_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_reveal_high" if bool(res.get("is_fav", false)) else "sfx_reveal", -4.0, 0.08)
		current_expr = 2 if bool(res.get("is_fav", false)) else 1
		var rew: String = str(res.get("reward_msg", ""))
		_refresh_view("「竟然送我【%s】？！本小姐最喜欢这件奇物了♥」（好感 +%d！）%s" % [
			str(res.get("item_name", "")), int(res.get("gain", 20)), ("\n" + rew) if rew != "" else ""
		])
	else:
		current_expr = 3
		_refresh_view(str(res.get("msg", "无法赠送")))


func _on_invite_settle() -> void:
	var res: Dictionary = GameState.invite_girl_to_settle(girl_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_bell", -3.0, 0.05)
		current_expr = 1
		_refresh_view("「哇……这间主题窝点太舒服了！从今天起我就正式定居在这里啦♥」（%s）" % str(res.get("msg", "")))
	else:
		current_expr = 3
		_refresh_view("「窝点还差一点条件：%s」" % str(res.get("msg", "")))


func _on_select_pact() -> void:
	GameState.active_partner_id = girl_id
	GameState._refresh_container_capacities()
	GameState.state_changed.emit()
	AudioManager.play_sfx("sfx_arcane", -5.0, 0.1)
	current_expr = 1
	var gd: Dictionary = ItemDB.get_girl(girl_id)
	_refresh_view("已缔结【%s】助战契约：%s" % [str(gd.get("blessing_name", "")), str(gd.get("blessing_desc", ""))])


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			close_modal()
			get_viewport().set_input_as_handled()
