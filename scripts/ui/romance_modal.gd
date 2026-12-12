class_name RomanceModal
extends CanvasLayer
## 全 5 位怪物娘恋爱互动、分支选项对话、奇物赠礼、多窝点验收定居、恋人回礼与下矿契约缔结界面

signal closed
signal conversation_opened(resident_id: String)
signal gift_presented(resident_id: String, item_id: String)

var girl_id: String = "vivian"
var current_expr: int = 0

var _expression_tween: Tween
var _portrait_rect: TextureRect = null
var _portrait_atlas: AtlasTexture = null
var _name_lbl: Label = null
var _tier_lbl: Label = null
var _lair_diag_lbl: Label = null
var _dialog_lbl: Label = null
var _actions_box: HFlowContainer
var _pacts_box: HFlowContainer
var _mode := 0
var _tabs: Array[Button] = []
var _gifts_box: HFlowContainer
var _visit_stage: Dictionary = {}  # girl_id -> 0(打招呼) / 1(闲聊) / 2(谈留宿与回礼)


func _ready() -> void:
	layer = 32
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := InventorySkin.panel()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_top = -156
	panel.offset_bottom = -6

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var pframe := PanelContainer.new()
	pframe.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.WELL, InventorySkin.LINE, 3, 3))
	pframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pframe)
	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.custom_minimum_size = Vector2(86, 108)
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_atlas = AtlasTexture.new()
	_portrait_rect.texture = _portrait_atlas
	pframe.add_child(_portrait_rect)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	row.add_child(right)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	right.add_child(header)
	_name_lbl = InventorySkin.label(header, "", InventorySkin.GOLD)
	_tier_lbl = InventorySkin.label(header, "", InventorySkin.SILVER)
	_tier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tier_lbl.mouse_filter = Control.MOUSE_FILTER_PASS

	var group := ButtonGroup.new()
	for caption in ["交谈", "赠礼", "契约与居所"]:
		var tab := Button.new()
		var index := _tabs.size()
		tab.text = caption
		tab.toggle_mode = true
		tab.button_group = group
		tab.pressed.connect(func(): _set_mode(index))
		header.add_child(tab)
		_tabs.append(tab)
	var close_btn := Button.new()
	close_btn.text = "告别 E"
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	InventorySkin.rule(right)

	# 独立台词框（与底部选项栏彻底分离，杜绝文字与按钮互相挤压）
	var speech_box := PanelContainer.new()
	speech_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	speech_box.add_theme_stylebox_override("panel", InventorySkin.flat(InventorySkin.WELL, InventorySkin.LINE, 8, 5))
	right.add_child(speech_box)
	var speech_scroll := ScrollContainer.new()
	speech_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	speech_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	speech_box.add_child(speech_scroll)
	var speech_col := VBoxContainer.new()
	speech_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speech_col.add_theme_constant_override("separation", 3)
	speech_scroll.add_child(speech_col)
	_dialog_lbl = InventorySkin.label(speech_col, "", InventorySkin.PAPER)
	_dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_lbl.add_theme_constant_override("line_spacing", 3)
	_lair_diag_lbl = InventorySkin.label(speech_col, "", InventorySkin.SAFE)
	_lair_diag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lair_diag_lbl.add_theme_constant_override("line_spacing", 2)

	# 底部独立交互按钮栏
	_actions_box = HFlowContainer.new()
	_gifts_box = HFlowContainer.new()
	_pacts_box = HFlowContainer.new()
	for choices in [_actions_box, _gifts_box, _pacts_box]:
		choices.add_theme_constant_override("h_separation", 5)
		choices.add_theme_constant_override("v_separation", 3)
		right.add_child(choices)


func _set_mode(index: int) -> void:
	_mode = index
	for i in range(_tabs.size()):
		_tabs[i].set_pressed_no_signal(i == index)
	_actions_box.visible = index == 0
	_gifts_box.visible = index == 1
	_pacts_box.visible = index == 2
	_lair_diag_lbl.visible = index == 2


func open_for_girl(gid: String) -> void:
	girl_id = gid
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	_portrait_atlas.atlas = load(gdef["portrait"]) as Texture2D
	_set_mode(0)
	var tier: int = GameState.get_affection_tier(girl_id)
	current_expr = 1 if tier >= 2 else 0
	visible = true
	_refresh_view(_greeting_line())
	conversation_opened.emit(gid)


func close_modal() -> void:
	visible = false
	closed.emit()


func _set_expression(expr_idx: int) -> void:
	current_expr = clampi(expr_idx, 0, 3)
	if _portrait_atlas != null:
		_portrait_atlas.region = Rect2(float(current_expr * 128), 0.0, 128.0, 160.0)
		if _expression_tween: _expression_tween.kill()
		_portrait_rect.pivot_offset = _portrait_rect.size * Vector2(.5,.92)
		var tilt: float = [0.0,-.034,.056,-.064][current_expr]
		var stretch: float = [1.0,.964,1.069,.943][current_expr]
		_expression_tween = _portrait_rect.create_tween().set_trans(Tween.TRANS_SINE)
		_expression_tween.tween_property(_portrait_rect,"rotation",tilt,.125)
		_expression_tween.parallel().tween_property(_portrait_rect,"scale:y",stretch,.125)
		_expression_tween.tween_property(_portrait_rect,"rotation",0.0,.32)
		_expression_tween.parallel().tween_property(_portrait_rect,"scale:y",1.0,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _greeting_line() -> String:
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var settled: bool = (str(gs.get("status", "")) == "settled")
	var tier: int = GameState.get_affection_tier(girl_id)
	var th_nm: String = ItemDB.get_theme_label(str(gdef.get("theme", "gothic_crimson")))
	if not settled:
		var stage: int = int(_visit_stage.get(girl_id, 0))
		if stage == 0 and (bool(gs.get("talked_today", false)) or int(gs.get("affection", 0)) >= 20):
			stage = 2
			_visit_stage[girl_id] = 2
		var vkey: String = "visit" if stage == 0 else ("visit_chat" if stage == 1 else "visit_offer")
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, vkey)
	var rep: Dictionary = GameState.last_raid_report
	if not rep.is_empty():
		if not bool(rep.get("extracted", true)):
			current_expr = 3
			return "「%s」" % NarrativeDB.get_girl_line(girl_id, "injured")
		elif int(rep.get("loot_value", 0)) >= 450:
			current_expr = 1
			return "「%s」" % NarrativeDB.get_girl_line(girl_id, "big_loot")
	var r_idx: int = int(gs.get("lair_idx", -1))
	var stars: int = int(GameState.evaluate_room(r_idx).get("stars", 1)) if r_idx >= 0 else 1
	if tier >= 4:
		current_expr = 2
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, "lv4_vow")
	if stars >= 5:
		current_expr = 1
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, "five_star")
	return "「%s」" % NarrativeDB.get_girl_line(girl_id, "daily")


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

	_name_lbl.text = str(gdef.get("name", ""))
	_name_lbl.tooltip_text = str(gdef.get("title", ""))
	var residence := "已定居" if settled else "到访还剩 %d 天" % GameState.get_days_left_in_month()
	var tier := GameState.get_affection_tier(girl_id)
	var progress := str(aff)
	if tier < GameState.BOND_THRESHOLDS.size(): progress += "/%d" % GameState.BOND_THRESHOLDS[tier]
	_tier_lbl.text = "%s · 羁绊 %s · %s" % [GameState.get_relationship_label(girl_id), progress, residence]
	_tier_lbl.tooltip_text = "%s · %s\n羁绊达到 500（绯夜恋人）可获定情回礼，800 解锁双契共鸣" % [gdef.get("blessing_name", ""), gdef.get("blessing_desc", "")]

	var room_diag: Dictionary = {"can": false, "text": ""}
	if settled:
		var r_idx: int = int(gs.get("lair_idx", 1))
		var ev: Dictionary = GameState.evaluate_room(r_idx)
		var st_n: int = int(ev.get("stars", 1))
		var set_t: int = int(ev.get("set_tier", 0))
		var set_txt: String = (" | %d件套装共鸣" % set_t) if set_t > 0 else ""
		_lair_diag_lbl.text = "◆ 定居于【%s】 %d★ | 舒适 %d%s（每日 +%d♥%s）" % [
			str(GameState.lair_rooms[r_idx]["name"]), st_n, int(ev.get("comfort", 0)), set_txt,
			int(ev.get("daily_aff", 3)), " · 满星协助双倍" if st_n >= 5 else ""
		]
	else:
		room_diag = _best_room_status_text()
		_lair_diag_lbl.text = str(room_diag["text"])

	_dialog_lbl.text = dialogue_text

	for choices in [_gifts_box, _actions_box, _pacts_box]:
		for old in choices.get_children():
			choices.remove_child(old)
			old.queue_free()

	var gifts := GameState.owned_gifts()
	for id: String in gifts:
		var idef := ItemDB.get_item(id)
		var gbtn := Button.new()
		gbtn.text = "%s ×%d  +%d♥" % [idef.name, gifts[id], GameState.gift_affection_gain(girl_id,idef)]
		gbtn.icon = InventorySkin.item_icon(id)
		gbtn.tooltip_text = str(idef.desc)
		if idef.get("fav_girl") == girl_id:
			gbtn.add_theme_color_override("font_color", InventorySkin.GOLD)
			gbtn.tooltip_text = "她钟爱的礼物\n" + gbtn.tooltip_text
		gbtn.add_theme_constant_override("icon_max_width", 16)
		gbtn.disabled = bool(gs.get("gifted_today", false))
		gbtn.pressed.connect(_on_gift.bind(id))
		_gifts_box.add_child(gbtn)

	if _gifts_box.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "今天的礼物已送达。" if gs.get("gifted_today", false) else "背包和仓库里暂时没有可赠送的礼物。"
		_gifts_box.add_child(empty)

	# 徐徐推进的对话选项：初见打招呼 -> 闲聊熟络 -> 谈留宿与回礼 -> 日常互动
	var vstage: int = int(_visit_stage.get(girl_id, 0))
	if not settled and vstage == 0:
		var b_hi := Button.new()
		b_hi.text = "寒暄两句"
		b_hi.pressed.connect(func(): _advance_visit_stage(1))
		_actions_box.add_child(b_hi)

		var b_mine := Button.new()
		b_mine.text = "问问井下的动静"
		b_mine.pressed.connect(func(): _on_branch_talk(false))
		_actions_box.add_child(b_mine)
	elif not settled and vstage == 1:
		var b_stay := Button.new()
		b_stay.text = "问她想不想留下来"
		b_stay.pressed.connect(func(): _advance_visit_stage(2))
		_actions_box.add_child(b_stay)

		var b_mine2 := Button.new()
		b_mine2.text = "聊聊今晚的矿道"
		b_mine2.pressed.connect(func(): _on_branch_talk(false))
		_actions_box.add_child(b_mine2)
	elif not bool(gs.get("talked_today", false)):
		var b1 := Button.new()
		b1.text = "夸赞她的品味"
		b1.pressed.connect(func(): _on_branch_talk(true))
		_actions_box.add_child(b1)

		var b2 := Button.new()
		b2.text = "聊聊今晚的矿道"
		b2.pressed.connect(func(): _on_branch_talk(false))
		_actions_box.add_child(b2)
	else:
		var b3 := Button.new()
		b3.text = "再坐会儿"
		b3.pressed.connect(func(): _on_branch_talk(false))
		_actions_box.add_child(b3)

	if not settled:
		var settle_btn := Button.new()
		settle_btn.text = "邀请入住 +15♥"
		settle_btn.disabled = not bool(room_diag["can"])
		settle_btn.pressed.connect(_on_invite_settle)
		_pacts_box.add_child(settle_btn)

	if settled:
		var ast_btn := Button.new()
		var claimed_ast: bool = bool(gs.get("assist_claimed_today", false))
		ast_btn.text = "今日协助已领" if claimed_ast else "领取今日庄园协助"
		ast_btn.disabled = claimed_ast
		ast_btn.pressed.connect(func():
			var ar: Dictionary = GameState.claim_girl_daily_assist(girl_id)
			if bool(ar["ok"]): AudioManager.play_sfx("sfx_bond_up", -4.5, 0.05)
			current_expr = 1
			_refresh_view(str(ar["msg"])))
		_pacts_box.add_child(ast_btn)

		var date_btn := Button.new()
		var dated_ok: bool = bool(gs.get("dated_today", false))
		date_btn.text = "今日约会完成" if dated_ok else "室内约会"
		date_btn.disabled = dated_ok
		date_btn.pressed.connect(func():
			var dr: Dictionary = GameState.trigger_furniture_date(girl_id, true)
			if bool(dr["ok"]): AudioManager.play_sfx("sfx_bond_up", -5.5, 0.05)
			current_expr = 2 if bool(dr["ok"]) else 1
			var date_line: String = ("「%s」\n%s" % [NarrativeDB.get_girl_line(girl_id, "date"), str(dr["msg"])]) if bool(dr["ok"]) else str(dr["msg"])
			_refresh_view(date_line))
		_pacts_box.add_child(date_btn)

	var pact_btn := Button.new()
	var is_active: bool = (GameState.active_partner_id == girl_id)
	pact_btn.text = "★ 主契约中" if is_active else "设为主契约"
	pact_btn.disabled = is_active
	pact_btn.pressed.connect(_on_select_pact)
	_pacts_box.add_child(pact_btn)

	if GameState.can_use_dual_pact() and not is_active:
		var sub_btn := Button.new()
		var is_sub: bool = (GameState.secondary_partner_id == girl_id)
		sub_btn.text = "★ 副契约共鸣中" if is_sub else "设为副契约(双共鸣)"
		sub_btn.disabled = is_sub
		sub_btn.pressed.connect(func():
			var sr: Dictionary = GameState.set_secondary_partner(girl_id)
			if bool(sr["ok"]): AudioManager.play_sfx("sfx_bond_up", -3.5, 0.04)
			_refresh_view(str(sr["msg"])))
		_pacts_box.add_child(sub_btn)


func _advance_visit_stage(next_stage: int) -> void:
	_visit_stage[girl_id] = next_stage
	AudioManager.play_sfx("sfx_ui_click", -15.0, 0.10)
	current_expr = 1
	var key: String = "visit_chat" if next_stage == 1 else "visit_offer"
	var line: String = NarrativeDB.get_girl_line(girl_id, key)
	if next_stage >= 2:
		var res: Dictionary = GameState.talk_to_girl(girl_id, 1)
		var gain: int = int(res.get("gain", 0))
		if gain > 0:
			_refresh_view("「%s」（好感 +%d）" % [line, gain])
			return
	_refresh_view("「%s」" % line)


func _on_branch_talk(romantic: bool) -> void:
	var res: Dictionary = GameState.talk_to_girl(girl_id, 2 if romantic else 0)
	var gain: int = int(res.get("gain", 0))
	var rew: String = str(res.get("reward_msg", ""))
	AudioManager.play_sfx("sfx_affection" if gain > 0 else "sfx_ui_click", -12, 0.04)
	if gain > 0:
		current_expr = 2 if romantic else 1
		var line: String = NarrativeDB.get_girl_line(girl_id, "talk_romantic" if romantic else "talk_tactics")
		_refresh_view("「%s」（好感 +%d）%s" % [line, gain, ("\n" + rew) if rew != "" else ""])
	else:
		current_expr = 1
		_refresh_view("「%s」" % NarrativeDB.get_girl_line(girl_id, "talk_idle"))


func _on_gift(item_def_id: String) -> void:
	var res: Dictionary = GameState.gift_item_to_girl(girl_id, item_def_id)
	if bool(res.get("ok", false)):
		var is_fav: bool = bool(res.get("is_fav", false))
		AudioManager.play_sfx("sfx_reveal_high" if is_fav else "sfx_reveal", -4.0, 0.08)
		gift_presented.emit(girl_id, item_def_id)
		current_expr = 2 if is_fav else 1
		var rew: String = str(res.get("reward_msg", ""))
		var thanks: String = NarrativeDB.get_girl_line(girl_id, "gift_fav" if is_fav else "gift_normal")
		_refresh_view("「%s」  %s · 好感 +%d%s" % [thanks, res.get("item_name", ""), int(res.get("gain", 20)), ("\n" + rew) if rew != "" else ""])

	else:
		current_expr = 3
		_refresh_view(str(res.get("msg", "无法赠送")))


func _on_invite_settle() -> void:
	var res: Dictionary = GameState.invite_girl_to_settle(girl_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_affection", -8.0, 0.05)
		current_expr = 1
		_refresh_view("「%s」（%s）" % [NarrativeDB.get_girl_line(girl_id, "settle"), str(res.get("msg", ""))])
	else:
		current_expr = 3
		_refresh_view("「客房还差一点条件：%s」" % str(res.get("msg", "")))


func _on_select_pact() -> void:
	if GameState.secondary_partner_id == girl_id:
		GameState.secondary_partner_id = GameState.active_partner_id
	GameState.active_partner_id = girl_id
	GameState._refresh_container_capacities()
	GameState.state_changed.emit()
	AudioManager.play_sfx("sfx_arcane", -5.0, 0.1)
	current_expr = 1
	var gd: Dictionary = ItemDB.get_girl(girl_id)
	_refresh_view("「%s」\n已缔结【%s】：%s" % [NarrativeDB.get_girl_line(girl_id, "pact_select"), str(gd.get("blessing_name", "")), str(gd.get("blessing_desc", ""))])


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			close_modal()
			get_viewport().set_input_as_handled()
