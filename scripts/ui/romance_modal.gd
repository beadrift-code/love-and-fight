class_name RomanceModal
extends CanvasLayer

const Ledger := preload("res://scripts/ui/style_c.gd")
## 全 5 位怪物娘恋爱互动、分支选项对话、奇物赠礼、多窝点验收定居、恋人回礼与下矿契约缔结界面

signal closed
signal stories_requested(person: String)
var _letter: Button
var _bond: ProgressBar
signal conversation_opened(resident_id: String)
signal gift_presented(resident_id: String, item_id: String)

const GearUI := preload("res://scripts/ui/gear_ui.gd")
var _blessing: Label
const PANEL_HEIGHT := 218.0 # Includes the bottom margin.

# Each invitation needs to fit all three replies in that resident's compliment pool.
const COMPLIMENTS := {
	"vivian": "夸她今天的打扮 +6♥",
	"arachne": "夸她的针线活 +6♥",
	"luna": "夸她的颜色好看 +6♥",
	"ignis": "夸她会挑东西 +6♥",
	"celine": "说这身衣裳很衬她 +6♥",
}

var girl_id: String = "vivian"
var current_expr: int = 0

var _expression_tween: Tween
var _portrait_rect: TextureRect = null
var _portrait_atlas: AtlasTexture = null
var _name_lbl: Label = null
var _tier_lbl: Label = null
var _status_lbl: Label
var _lair_diag_lbl: Label = null
var _dialog_lbl: Label = null
var _actions_box: HFlowContainer
var _pacts_box: HFlowContainer
var _mode := 0
var _confirm_heart := false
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
	var panel := GearUI.panel()
	root.add_child(panel)
	Ledger.surface(panel,10,8)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_top = -PANEL_HEIGHT
	panel.offset_bottom = -6

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var pframe := Ledger.pane(row,5,5)
	pframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.custom_minimum_size = Vector2(128, 160)
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_atlas = AtlasTexture.new()
	_portrait_rect.texture = _portrait_atlas
	pframe.add_child(_portrait_rect)
	_letter=GearUI.action(_portrait_rect,"",func():
		var person := girl_id
		close_modal()
		stories_requested.emit(person))
	_letter.tooltip_text="领主手记"
	_letter.accessibility_name=_letter.tooltip_text
	_letter.size=Vector2(23,20)
	_letter.position=Vector2(0,140)
	_letter.draw.connect(func():
		var ink := preload("res://scripts/ui/journal_ink.gd")
		var glyph := ink.symbol(girl_id)
		ink.glyph(_letter,Vector2(11,10),glyph,ink.tone(glyph)))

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
	_tier_lbl.mouse_filter = Control.MOUSE_FILTER_PASS

	InventorySkin.menu_caption(_name_lbl)
	_name_lbl.add_theme_color_override("font_color",InventorySkin.GOLD)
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
	Ledger.key(close_btn)
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	# Keep the visit deadline out of the space shared by the name and tabs.
	var progress := InventorySkin.row(right,8)
	var flower:=Control.new()
	flower.custom_minimum_size=Vector2(13,13)
	flower.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.add_child(flower)
	flower.draw.connect(func():preload("res://scripts/ui/journal_ink.gd").glyph(flower,Vector2(6,6),"rose",Color("#ed8294")))
	_bond=GearUI.meter(progress,InventorySkin.GOLD,5)
	_bond.custom_minimum_size.x=84
	_bond.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_bond.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	_status_lbl = InventorySkin.label(progress, "", InventorySkin.SILVER)
	_status_lbl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var pact := Ledger.pane(right,7,4)
	pact.add_theme_stylebox_override("panel",InventorySkin.flat(Color("#321d29"),Color("#946c4a"),7,4))
	_blessing = InventorySkin.label(pact,"",InventorySkin.HEADING)
	_blessing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 独立台词框（与底部选项栏彻底分离，杜绝文字与按钮互相挤压）
	var speech_box := PanelContainer.new()
	speech_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Ledger.surface(speech_box,9,7,true)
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
	InventorySkin.menu_caption(_dialog_lbl)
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
	if _confirm_heart:
		_confirm_heart = false
		_refresh_view("已取消赠送，暗月之心仍在。")
	_mode = index
	for i in range(_tabs.size()):
		Ledger.nav(_tabs[i],i==index)
		_tabs[i].set_pressed_no_signal(i == index)
	_actions_box.visible = index == 0
	_gifts_box.visible = index == 1
	_pacts_box.visible = index == 2
	_lair_diag_lbl.visible = index == 2 or (index==0 and GameState.girls_state.get(girl_id,{}).get("status","")=="visiting" and int(_visit_stage.get(girl_id,0))>=2)


func open_for_girl(gid: String) -> void:
	girl_id = gid
	_letter.visible=GameState.Journal.enabled()
	_letter.queue_redraw()
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	_portrait_atlas.atlas = load(gdef["portrait"]) as Texture2D
	_set_mode(0)
	var tier: int = GameState.get_affection_tier(girl_id)
	current_expr = 1 if tier >= 2 else 0
	visible = true
	_refresh_view(_greeting_line())
	_tabs[0].grab_focus()
	conversation_opened.emit(gid)


func close_modal() -> void:
	_confirm_heart = false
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
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var settled: bool = (str(gs.get("status", "")) == "settled")
	var tier: int = GameState.get_affection_tier(girl_id)
	if not settled:
		var stage: int = int(_visit_stage.get(girl_id, 0))
		if stage == 0 and (bool(gs.get("talked_today", false)) or int(gs.get("affection", 0)) >= 20):
			stage = 2
			_visit_stage[girl_id] = 2
		var vkey: String = "visit" if stage == 0 else ("visit_chat" if stage == 1 else "visit_offer")
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, vkey)
	var rep: Dictionary = GameState.last_raid_report
	if int(rep.get("day_completed", -1)) == GameState.day - 1 and int(gs.get("last_return_day", -1)) != GameState.day:
		gs.last_return_day = GameState.day
		if not bool(rep.get("extracted", true)):
			current_expr = 3
			return "「%s」" % NarrativeDB.get_girl_line(girl_id, "injured")
		elif int(rep.get("finds_value", 0)) >= 450:
			current_expr = 1
			return "「%s」" % NarrativeDB.get_girl_line(girl_id, "big_loot")
	# Today’s homecoming expires tonight. Milestones can wait until the next visit.
	if int(gs.get("home_reply_day", -1)) == GameState.day and int(gs.get("last_return_day", -1)) != GameState.day:
		gs.last_return_day = GameState.day
		var loss := bool(gs.get("home_reply_loss", false))
		current_expr = 3 if loss else 1
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, "after_loss" if loss else "after_haul")
	var epilogue := GameState.Journal.ending(girl_id)
	if not epilogue.is_empty() and GameState.mark_guide_hint("journal_end_"+girl_id):
		current_expr=1
		return "「%s」" % Loc.t(epilogue)
	var memory: Array = NarrativeDB.NOTE_RESPONSES[girl_id]
	if GameState.discovered_lore.has(memory[0]) and GameState.mark_guide_hint("note_reply_" + girl_id):
		return "「%s」" % memory[1]
	# A large gift can carry the resident past more than one conversation.
	var heard := clampi(int(gs.get("heard_bond", 0)), 0, NarrativeDB.BOND_LINES[girl_id].size())
	if heard < mini(tier, NarrativeDB.BOND_LINES[girl_id].size()):
		gs.heard_bond = heard + 1
		return "「%s」" % NarrativeDB.BOND_LINES[girl_id][heard]
	if tier >= 4 and GameState.mark_guide_hint("vow_" + girl_id):
		current_expr = 2
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, "lv4_vow")
	var r_idx: int = int(gs.get("lair_idx", -1))
	var stars: int = int(GameState.evaluate_room(r_idx).get("stars", 1)) if r_idx >= 0 else 1
	if stars >= 5 and GameState.mark_guide_hint("five_star_" + girl_id):
		current_expr = 1
		return "「%s」" % NarrativeDB.get_girl_line(girl_id, "five_star")
	return "「%s」" % NarrativeDB.get_girl_line(girl_id, "daily")


func _best_room_status_text() -> Dictionary:
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var th_k: String = str(gdef.get("theme", "gothic_crimson"))
	var comfort_goal := int(gdef.get("req_comfort",60))
	var theme_goal := int(gdef.get("req_theme_score",45))
	var theme := Loc.t(ItemDB.get_theme_label(th_k))
	var best_msg := Loc.t("找家具商扩建客房，备好床和灯") + "\n" + Loc.t("舒适 %d  ·  %s %d") % [comfort_goal,theme,theme_goal]
	var best_gap := INF
	for r_idx in range(1, GameState.lair_rooms.size()):
		var r: Dictionary = GameState.lair_rooms[r_idx]
		if not bool(r.get("unlocked", false)): continue
		var res_id: String = str(r.get("resident_id", ""))
		if res_id != "" and res_id != girl_id: continue
		var chk: Dictionary = GameState.can_girl_move_into_room(girl_id, r_idx)
		var ev: Dictionary = GameState.evaluate_room(r_idx)
		var th_sc: int = int((ev.get("themes", {}) as Dictionary).get(th_k, 0))
		if bool(chk.get("ok", false)):
			return {"can": true, "text": "将入住【%s】 · 舒适 %d · %s %d" % [str(r["name"]), int(ev["comfort"]), ItemDB.get_theme_label(th_k), th_sc]}
		# Score the two essentials first. For a tie, show the room with the
		# smallest combined shortfall. Use the same order as actual invitations.
		var comfort := int(ev.get("comfort",0))
		var missing := PackedStringArray()
		if not ev.get("has_bed",false): missing.append(Loc.t("缺床"))
		if not ev.get("has_light",false): missing.append(Loc.t("缺灯"))
		var gap := 3.0*missing.size() + float(maxi(0,comfort_goal-comfort))/maxi(1,comfort_goal) + float(maxi(0,theme_goal-th_sc))/maxi(1,theme_goal)
		if gap>=best_gap: continue
		best_gap=gap
		best_msg=Loc.t(str(r.name))
		if not missing.is_empty(): best_msg+="  ·  "+"  ".join(missing)
		best_msg+="\n"+Loc.t("舒适 %d/%d  ·  %s %d/%d") % [comfort,comfort_goal,theme,th_sc,theme_goal]
	return {"can": false, "text": best_msg}


func _refresh_view(dialogue_text: String) -> void:
	_set_expression(current_expr)
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var settled: bool = (str(gs.get("status", "")) == "settled")

	var ink := preload("res://scripts/ui/journal_ink.gd")
	var dye := ink.dye(girl_id)
	var tier := GameState.get_affection_tier(girl_id)
	var levels := GameState.BOND_THRESHOLDS
	_bond.min_value=0
	_bond.max_value=levels[mini(tier,levels.size()-1)]
	_bond.value=GameState.get_affection(girl_id)
	_bond.add_theme_stylebox_override("fill",InventorySkin.flat(dye,dye,0,0))
	_name_lbl.add_theme_color_override("font_color",dye)
	GearUI.style_key(_letter,GameState.Journal.ready(girl_id))
	_letter.queue_redraw()
	_name_lbl.text = str(gdef.get("name", ""))
	_name_lbl.tooltip_text = str(gdef.get("title", ""))
	var residence := "已定居" if settled else "来访至第 %d 天" % (GameState.day + GameState.get_days_left_in_month())
	_tier_lbl.text = GameState.get_relationship_label(girl_id)
	var prefix := Loc.t("主契约") + "  ·  " if GameState.active_partner_id == girl_id else ""
	_blessing.text = prefix + Loc.t(gdef.get("blessing_name","")) + "   " + Loc.t(gdef.get("blessing_desc",""))
	_blessing.get_parent().visible = not _blessing.text.strip_edges().is_empty()
	_status_lbl.text = "好感 %s  ·  %s" % [NarrativeDB.affection_progress(girl_id), residence]
	_tier_lbl.tooltip_text = "%s · %s\n好感达到 500 后，交谈或赠礼可领定情回礼。800 解锁双契共鸣。" % [gdef.get("blessing_name", ""), gdef.get("blessing_desc", "")]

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

	_lair_diag_lbl.visible = _mode==2 or (_mode==0 and not settled and int(_visit_stage.get(girl_id,0))>=2)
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
			gbtn.set_meta("favorite",true)
			gbtn.tooltip_text = "她钟爱的礼物\n" + gbtn.tooltip_text
		gbtn.add_theme_constant_override("icon_max_width", 16)
		gbtn.disabled = bool(gs.get("gifted_today", false))
		if _confirm_heart and id == GameState.Finale.HEART: gbtn.text = "确认赠送暗月之心"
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
		b1.text = COMPLIMENTS.get(girl_id, "夸赞她的品味 +6♥")
		b1.pressed.connect(func(): _on_branch_talk(true))
		_actions_box.add_child(b1)

		var b2 := Button.new()
		b2.text = "聊聊今晚的矿道 +4♥"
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
		settle_btn.tooltip_text = "需有床、有灯，舒适度和主题分达标。邀请时或当天结束时入住首间合适的空客房。"
		settle_btn.pressed.connect(_on_invite_settle)
		_pacts_box.add_child(settle_btn)

	if settled:
		var ast_btn := Button.new()
		var claimed_ast: bool = bool(gs.get("assist_claimed_today", false))
		ast_btn.text = "今日协助已领" if claimed_ast else "领取今日庄园协助"
		ast_btn.disabled = claimed_ast
		ast_btn.pressed.connect(func():
			var ar := _social_action(GameState.claim_girl_daily_assist.bind(girl_id))
			if bool(ar["ok"]): AudioManager.play_sfx("sfx_bond_up", -4.5, 0.05)
			current_expr = 1
			_refresh_view(str(ar["msg"])))
		_pacts_box.add_child(ast_btn)

		var date_btn := Button.new()
		var dated_ok: bool = bool(gs.get("dated_today", false))
		date_btn.text = "今日约会完成" if dated_ok else "室内约会"
		date_btn.disabled = dated_ok
		date_btn.pressed.connect(func():
			var dr := _social_action(GameState.trigger_furniture_date.bind(girl_id,true),
				func(_r): return NarrativeDB.next_action_line(girl_id,"date"))
			if bool(dr["ok"]): AudioManager.play_sfx("sfx_bond_up", -5.5, 0.05)
			current_expr = 2 if bool(dr["ok"]) else 1
			var date_line: String = ("「%s」\n%s" % [dr.line, str(dr["msg"])]) if bool(dr["ok"]) else str(dr["msg"])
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
			var sr := _social_action(GameState.set_secondary_partner.bind(girl_id))
			if bool(sr["ok"]): AudioManager.play_sfx("sfx_bond_up", -3.5, 0.04)
			_refresh_view(str(sr["msg"])))
		_pacts_box.add_child(sub_btn)

	for buttons in [_actions_box,_pacts_box,_gifts_box]:
		for button in buttons.get_children():
			if button is Button:
				Ledger.key(button,button.get_meta("favorite",false) or (buttons==_actions_box and button.get_index()==0))


# The journal and the social panel share the same on-disk progress. Commit
# here, not in talk_to_girl, which is also part of the first-day transaction.
func _social_action(action: Callable, reply := Callable()) -> Dictionary:
	var before := GameState.to_save_dict()
	var result: Dictionary = action.call()
	if not result.get("ok",false): return result
	# next_action_line advances the resident's voice history and can unlock
	# a one-off memory. Save it together with the visit that caused it.
	if reply.is_valid(): result.line=reply.call(result)
	var error := EstateBusiness.receipt(before,"")
	if not error.is_empty():
		GameState.romance_changed.emit(girl_id)
		return {"ok":false,"msg":error}
	return result


func _advance_visit_stage(next_stage: int) -> void:
	_visit_stage[girl_id] = next_stage
	AudioManager.play_sfx("sfx_ui_click", -15.0, 0.10)
	current_expr = 1
	var key: String = "visit_chat" if next_stage == 1 else "visit_offer"
	var line: String = NarrativeDB.get_girl_line(girl_id, key)
	if next_stage >= 2:
		var res := _social_action(GameState.talk_to_girl.bind(girl_id,1))
		if not res.get("ok",false):
			_visit_stage[girl_id]=next_stage-1
			_refresh_view(res.get("msg","存档写入失败，请重试"))
			return
		var gain: int = int(res.get("gain", 0))
		if gain > 0:
			var reward := str(res.get("reward_msg", ""))
			_refresh_view("「%s」（好感 +%d）" % [line, gain] + ("\n" + reward if not reward.is_empty() else ""))
			return
	_refresh_view("「%s」" % line)


func _talk_line(result: Dictionary, romantic: bool, prev: bool) -> String:
	if not prev and GameState.Journal.ready(girl_id) and GameState.Journal.record(girl_id)[0]=="chat":
		result.finale=true
		return Loc.t(GameState.Journal.record(girl_id)[2])
	if result.gain==0: return NarrativeDB.next_action_line(girl_id,"talk_idle")
	return NarrativeDB.next_action_line(girl_id,"talk_romantic" if romantic else "talk_tactics")


func _on_branch_talk(romantic: bool) -> void:
	var prev := GameState.Journal.ready(girl_id)
	var res := _social_action(GameState.talk_to_girl.bind(girl_id,2 if romantic else 0),_talk_line.bind(romantic,prev))
	if not res.get("ok",false):
		_refresh_view(res.get("msg","存档写入失败，请重试"))
		return
	var gain: int = int(res.get("gain", 0))
	var rew: String = str(res.get("reward_msg", ""))
	AudioManager.play_sfx("sfx_affection" if gain > 0 else "sfx_ui_click", -12, 0.04)
	current_expr = 2 if romantic and gain>0 and not res.get("finale",false) else 1
	var line := "「%s」" % res.line
	if gain>0: line+="（好感 +%d）" % gain
	_refresh_view(line+(("\n"+rew) if rew!="" else ""))
	if res.get("finale",false): _letter.grab_focus()


func _gift_line(result: Dictionary, item_def_id: String) -> String:
	if result.is_fav: return NarrativeDB.gift_line(girl_id,item_def_id,true)
	return NarrativeDB.next_action_line(girl_id,"gift_normal")


func _on_gift(item_def_id: String) -> void:
	if not _confirm_heart and item_def_id == GameState.Finale.HEART and not GameState.seen_ending \
			and item_def_id not in GameState.displayed_trophies and GameState.count_all_owned(item_def_id) == 1:
		_confirm_heart = true
		_refresh_view("这是最后一颗暗月之心。真结局需要陈列它。再次选择可确认赠送，切换页签取消。")
		return
	_confirm_heart = false
	var res := _social_action(GameState.gift_item_to_girl.bind(girl_id,item_def_id),_gift_line.bind(item_def_id))
	if bool(res.get("ok", false)):
		var is_fav: bool = bool(res.get("is_fav", false))
		AudioManager.play_sfx("sfx_reveal_high" if is_fav else "sfx_reveal", -4.0, 0.08)
		gift_presented.emit(girl_id, item_def_id)
		current_expr = 2 if is_fav else 1
		var rew: String = str(res.get("reward_msg", ""))
		var thanks: String = res.line
		_refresh_view("「%s」  %s · 好感 +%d%s" % [thanks, res.get("item_name", ""), int(res.get("gain", 20)), ("\n" + rew) if rew != "" else ""])

	else:
		current_expr = 3
		_refresh_view(str(res.get("msg", "无法赠送")))


func _on_invite_settle() -> void:
	var res := _social_action(GameState.invite_girl_to_settle.bind(girl_id))
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_affection", -8.0, 0.05)
		current_expr = 1
		_refresh_view("「%s」（%s）" % [NarrativeDB.get_girl_line(girl_id, "settle"), str(res.get("msg", ""))])
	else:
		current_expr = 3
		_refresh_view("客房尚未备妥：%s" % str(res.get("msg", "")))


func choose_at_lift(id: String) -> Dictionary:
	if not GameState.girls_state.get(id,{}).get("status","") in ["settled","visiting"]:
		return {"ok":false,"msg":Loc.t("无法同行")}
	return _social_action(_activate_pact.bind(id))


func _activate_pact(id := girl_id) -> Dictionary:
	if GameState.secondary_partner_id == id:
		GameState.secondary_partner_id = GameState.active_partner_id
	GameState.active_partner_id = id
	GameState._refresh_container_capacities()
	GameState.state_changed.emit()
	return {"ok":true}


func _on_select_pact() -> void:
	var result := _social_action(_activate_pact)
	if not result.ok:
		_refresh_view(result.msg)
		return
	AudioManager.play_sfx("sfx_arcane", -5.0, 0.1)
	current_expr = 1
	var gd: Dictionary = ItemDB.get_girl(girl_id)
	_refresh_view("「%s」\n已缔结【%s】：%s" % [NarrativeDB.get_girl_line(girl_id, "pact_select"), str(gd.get("blessing_name", "")), str(gd.get("blessing_desc", ""))])


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
		return
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			close_modal()
			get_viewport().set_input_as_handled()
