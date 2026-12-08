class_name RomanceModal
extends CanvasLayer
## 怪物娘恋爱互动、多表情 128×160 像素立绘对话、奇物赠礼、窝点定居验收与下矿契约缔结界面

signal closed

var girl_id: String = "vivian"
var current_expr: int = 0  # 0=常态优雅, 1=开心露虎牙, 2=害羞脸红, 3=轻哼不满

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
	panel.position = Vector2(28, 22)
	panel.size = Vector2(584, 316)
	root.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	panel.add_child(hbox)

	# Left: 128x160 Crisp Pixel Portrait + Blessing Card
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(140, 0)
	left_v.add_theme_constant_override("separation", 6)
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

	# Right: Character Title, Lair Readiness, Dialogue Box & Romance Buttons
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 6)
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
	_gifts_box.add_theme_constant_override("separation", 6)
	right_v.add_child(_gifts_box)

	_actions_box = HBoxContainer.new()
	_actions_box.add_theme_constant_override("separation", 6)
	right_v.add_child(_actions_box)


func open_for_girl(gid: String) -> void:
	girl_id = gid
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
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var settled: bool = (str(gs.get("status", "")) == "settled")
	var tier: int = GameState.get_affection_tier(girl_id)
	if girl_id != "vivian":
		var gd: Dictionary = ItemDB.get_girl(girl_id)
		return "「我是%s·%s。听说这座暗月领地每晚都能通往古老深渊？若能为我准备一间合心意的【%s】窝点，我就留下来助你一臂之力。」" % [
			str(gd.get("title", "")), str(gd.get("name", "")), ItemDB.get_theme_label(str(gd.get("theme", "")))
		]
	if not settled:
		return "「贵安，领主大人。我是夜裔血族的薇薇安……马车虽然遮光，但睡久了腰还是会酸呢。要是在月底（还剩 %d 天）前，你能去集市买张【绯红丝绒棺材床】和几件哥特家具把东翼窝点布置好，本小姐就勉为其难搬进来住下~」" % GameState.get_days_left_in_month()
	match tier:
		0, 1:
			return "「唔，这间绯红窝点的丝绒触感与烛光温度都恰到好处！既然收了你的房租礼遇，今晚下探深渊时记得带上我的鲜血契约——在空中张开蝠翼二段跳，可别摔进尖刺坑里了哦。」"
		2:
			return "「你回来啦！每次看你浑身硝烟从升降井上来，我都忍不住担心……咳，才不是特意在等！喏，我的鲜血虹吸契约已经为你强化了，命中猎物时能吸取更多生命。」"
		3:
			return "「嘘……今晚月色这么好，先别急着看战利品嘛。坐到我的丝绒榻边来，让我听听你在幽光菌窟里又遇到了什么奇事……只要有你在身边，永夜也变得温暖起来了。」"
		_:
			return "「无论是深渊底层的古神守卫，还是漫长岁月的孤寂，从缔结永夜誓约的这一刻起，我的蝠翼、鲜血与心都只属于你一人，亲爱的领主大人♥」"


func _refresh_view(dialogue_text: String) -> void:
	_set_expression(current_expr)
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var gs: Dictionary = GameState.girls_state.get(girl_id, {})
	var aff: int = int(gs.get("affection", 0))
	var settled: bool = (str(gs.get("status", "")) == "settled")

	_name_lbl.text = "♥ %s · %s" % [str(gdef.get("name", "")), str(gdef.get("title", ""))]
	var status_str: String = "已定居窝点" if settled else ("驿站到访中(剩%d天)" % GameState.get_days_left_in_month())
	_tier_lbl.text = "关系: %s\n好感: ♥ %d\n状态: %s\n\n【契约赐福】\n%s" % [
		GameState.get_relationship_label(girl_id), aff, status_str, str(gdef.get("blessing_name", ""))
	]

	# Lair diagnostic for Room 1 / Room 2
	if settled:
		var r_idx: int = int(gs.get("lair_idx", 1))
		var ev: Dictionary = GameState.evaluate_room(r_idx)
		_lair_diag_lbl.text = "◆ 定居于【%s】 | 舒适度 %d（每日清晨自动 +%d 好感）" % [
			str(GameState.lair_rooms[r_idx]["name"]), int(ev.get("comfort", 0)),
			clampi(int(ev.get("comfort", 0)) / 25, 2, 6)
		]
	else:
		var chk1: Dictionary = GameState.can_girl_move_into_room(girl_id, 1)
		var ev1: Dictionary = GameState.evaluate_room(1)
		var th_k: String = str(gdef.get("theme", "gothic_crimson"))
		var th_sc: int = int((ev1.get("themes", {}) as Dictionary).get(th_k, 0))
		if bool(chk1.get("ok", false)):
			_lair_diag_lbl.text = "★【东翼一号窝点】已达标！(舒适 %d/%d | %s %d/%d) 点击下方即可邀请定居！" % [
				int(ev1.get("comfort", 0)), int(gdef.get("req_comfort", 60)),
				ItemDB.get_theme_label(th_k), th_sc, int(gdef.get("req_theme_score", 45))
			]
		else:
			_lair_diag_lbl.text = "◆ 东翼窝点进度：%s | 舒适 %d/%d | %s %d/%d" % [
				str(chk1.get("msg", "")), int(ev1.get("comfort", 0)), int(gdef.get("req_comfort", 60)),
				ItemDB.get_theme_label(th_k), th_sc, int(gdef.get("req_theme_score", 45))
			]

	_dialog_lbl.text = dialogue_text

	# Rebuild Gift buttons
	for c in _gifts_box.get_children():
		c.queue_free()
	for c in _actions_box.get_children():
		c.queue_free()

	var gift_ids: Array[String] = ["gift_blood_wine", "gift_silk_amber", "ore_bloodstone", "relic_painting"]
	for gid_item in gift_ids:
		var total_have: int = GameState.backpack.count_def(gid_item) + GameState.safe_box.count_def(gid_item) + GameState.stash.count_def(gid_item)
		if total_have > 0:
			var idef: Dictionary = ItemDB.get_item(gid_item)
			var gbtn := Button.new()
			gbtn.text = "赠【%s】(%d)" % [str(idef.get("name", "")), total_have]
			gbtn.disabled = bool(gs.get("gifted_today", false))
			gbtn.pressed.connect(func(): _on_gift(gid_item))
			_gifts_box.add_child(gbtn)

	# Action Buttons
	var talk_btn := Button.new()
	talk_btn.text = "日常交谈 (+8♥)" if not bool(gs.get("talked_today", false)) else "继续闲聊"
	talk_btn.pressed.connect(_on_talk)
	_actions_box.add_child(talk_btn)

	if not settled:
		var settle_btn := Button.new()
		settle_btn.text = "邀请入住达标窝点!"
		var can_any: bool = bool(GameState.can_girl_move_into_room(girl_id, 1).get("ok", false)) or bool(GameState.can_girl_move_into_room(girl_id, 2).get("ok", false))
		settle_btn.disabled = not can_any
		settle_btn.pressed.connect(_on_invite_settle)
		_actions_box.add_child(settle_btn)

	var pact_btn := Button.new()
	var is_active: bool = (GameState.active_partner_id == girl_id)
	pact_btn.text = "★ 当前助战契约中" if is_active else "缔结今夜助战契约"
	pact_btn.disabled = is_active
	pact_btn.pressed.connect(_on_select_pact)
	_actions_box.add_child(pact_btn)


func _on_talk() -> void:
	var res: Dictionary = GameState.talk_to_girl(girl_id)
	var gain: int = int(res.get("gain", 0))
	AudioManager.play_sfx("sfx_bell", -7.0, 0.12)
	if gain > 0:
		current_expr = 2 if GameState.get_affection_tier(girl_id) >= 2 else 1
		_refresh_view("「哼哼，算你还有点品味，每天都记得来陪我说话~ 地下第二层的封锁青砖宝库要是挖不动，记得带两颗黑火药爆破弹直接炸开暗道，里面常藏着我最爱的百年蔷薇血酿哦！」（好感 +%d）" % gain)
	else:
		current_expr = 1
		_refresh_view("「地下共有三处固定撤离点：浅层主竖井吊笼最稳妥；中层轨道升降梯拉闸后会轰鸣引怪 20 秒；底层深渊圣坛则由守坛骑士镇守。量力而行，平安回来才是最重要的！」")


func _on_gift(item_def_id: String) -> void:
	var res: Dictionary = GameState.gift_item_to_girl(girl_id, item_def_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_reveal", -5.0, 0.08)
		current_expr = 2 if bool(res.get("is_fav", false)) else 1
		var msg: String = "「呀……竟然是【%s】？！这醇厚的暗月香气……咳、咳！看在你这么拼命从深渊带回来的份上，本小姐就好好收下啦♥」（好感 +%d！）" % [
			str(res.get("item_name", "")), int(res.get("gain", 20))
		]
		_refresh_view(msg)
	else:
		current_expr = 3
		_refresh_view(str(res.get("msg", "无法赠送")))


func _on_invite_settle() -> void:
	var res: Dictionary = GameState.invite_girl_to_settle(girl_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("sfx_bell", -3.0, 0.05)
		current_expr = 1
		_refresh_view("「哇……绯红丝绒与柔和的烛火，简直比古堡老家的寝宫还要舒心！从今天起我就是这里的正式女主人……不对，正式房客啦！」（%s）" % str(res.get("msg", "")))
	else:
		current_expr = 3
		_refresh_view("「唔，窝点好像还差一点点条件呢：%s。去薇尔莉特的家具商行看看吧！」" % str(res.get("msg", "")))


func _on_select_pact() -> void:
	GameState.active_partner_id = girl_id
	GameState._refresh_safe_box_capacity()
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
