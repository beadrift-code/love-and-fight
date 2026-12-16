class_name GuideTracker
extends CanvasLayer
## 「有骨架、不保姆」6 步非强制契约指引条 + 屏幕边缘柔和路标 + 首次触达微提示分发器
## - 左上角单行极简目标条（可展开看 6 步总览，可一键收起，6 步全清自动退场）
## - 仅在目标超出当前视野时显示屏幕边缘暗金小箭头，走近自动淡出
## - 支持乱序提前完成，绝不灰屏按头、绝不锁死任何功能

const VIEW_W := 640.0
const VIEW_H := 360.0
const GOLD := Color("#edc586")
const GOLD_DIM := Color("#a88b5e")
const TEXT_LIGHT := Color("#f2ebf4")
const TEXT_DONE := Color("#7c7288")

const STEP_META := {
	"talk_vivian": {
		"title": "与大厅里的薇薇安交谈",
		"short": "薇薇安",
		"vivian_tip": "契约这就算定了。东边那口竖井，去看一眼吧。可得好好地回来。",
	},
	"enter_mine": {
		"title": "整备随身背包，前往东侧竖井下矿",
		"short": "深渊竖井",
		"vivian_tip": "弹药和绷带塞进背包，从东边竖井下吧。别空手往里闯。",
	},
	"extract_loot": {
		"title": "在深渊搜刮宝物并活着撤离",
		"short": "撤离点",
		"vivian_tip": "",
	},
	"sell_loot": {
		"title": "出售带回的战利品",
		"short": "拍卖柜台",
		"vivian_tip": "这堆宝贝，你打算留着落灰？\n散货直接在回执里出掉，值钱的留着上集市或拍卖厅。",
	},
	"home_bond": {
		"title": "添置家具或赠礼，加深契约",
		"short": "客房 / 薇薇安",
		"vivian_tip": "这么空的屋子，连只花瓶也没有？哄我高兴，赐福自然少不了你的。\n按 B 摆放家具，或赠送礼物。",
	},
	"go_deeper": {
		"title": "选择更深的矿层",
		"short": "深渊竖井",
		"vivian_tip": "你已经摸清这里的规矩了。下一趟去多深，你自己定。",
	},
}

const ONE_TIME_HINTS := {
	"gift":["薇薇安","投其所好比乱花钱管用，送对东西，人家自然记你一笔。","#eda2b3"],
	"hook":["深渊手记","钩爪挂住岩壁后可以借力腾跃，再按一次松开。","#edc586"],
	"second_layer":["深渊手记","这里是第二矿层。打开矿图，先找一条能走的退路。","#edc586"],
	"tab_stash": ["深渊手记", "庄园仓库留在地面。随身背包和装备袋会带下矿，贵重小件可放入安全箱。", "#edc586"],
	"auction": ["薇薇安", "挑件好货上拍，别把起拍价喊太高——冷了场可不好看。", "#edc586"],
	"build": ["薇尔莉特", "客房星级越高，住客每天越舒心；布置到五星，每日协助物资也会翻倍。", "#edc586"],
	"listen": ["巴林", "敲石头会招来矿兽。L 收灯，听脚步。", "#e4bd84"],
	"bootprints": ["巴林", "昨夜井下有靴声。有人赶在咱们前面开箱。", "#e4bd84"],
	"mine_loot": ["深渊手记", "靠近容器搜刮，留意撤离路线。", "#c8d6e8"],
	"mine_combat": ["深渊手记", "左键攻击 · 空格跳 · Shift 翻滚 · K 招式", "#e8b4a0"],
	"mine_extract": ["深渊手记", "贵重小件放安全箱，装不下先留每格价值高的。打开矿图选出口。", "#6ee08a"],
	"church_debt": ["庄园管家", "税期将近，请尽早去二楼账房核对税单，别等教会封了设施才筹钱。", "#e06c75"],
}

var _root: Control
var _bar_panel: PanelContainer
var _title_lbl: Label
var _fold_btn: Button
var _expand_btn: Button
var _list_panel: PanelContainer
var _list_box: VBoxContainer
var _edge_left: PanelContainer
var _edge_left_lbl: Label
var _edge_right: PanelContainer
var _edge_right_lbl: Label

var _expanded := false
var _suppressed := false
var _last_step := ""
var _pulse_t := 0.0
var _point := Vector2.INF
var _diamond: Label
var _objective := ""
var _target_world_x := NAN
var _target_label := ""
var _in_mine := false
var _mine_has_cargo := false
var _cam_ref: Camera2D = null
var _banner_ref: StoryBanner = null


func _ready() -> void:
	layer = 26
	_build_ui()
	GameState.state_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if GameState.state_changed.is_connected(_refresh):
		GameState.state_changed.disconnect(_refresh)


func bind(cam: Camera2D, banner: StoryBanner = null, in_mine := false) -> void:
	_in_mine = in_mine
	_expand_btn.visible = not in_mine
	_cam_ref = cam
	_banner_ref = banner
	_refresh()


func set_suppressed(sup: bool) -> void:
	if _suppressed == sup: return
	_suppressed = sup
	_sync_visibility()


func show_objective(words: String) -> void:
	if _objective == words: return
	_objective = words
	_refresh()


func point_to(pos: Vector2, caption: String, objective := "") -> void:
	_point = pos
	_target_label = caption
	show_objective(objective)


func set_world_target(world_x: float, label_text: String = "") -> void:
	_point = Vector2.INF
	_target_world_x = world_x
	_target_label = label_text


func clear_world_target() -> void:
	_point = Vector2.INF
	_target_world_x = NAN
	_target_label = ""


func show_mine_cargo(has_cargo: bool) -> void:
	if _mine_has_cargo == has_cargo: return
	_mine_has_cargo = has_cargo
	_refresh()


func guiding_exit() -> bool:
	return _in_mine and _last_step == "extract_loot"


func _active_step() -> String:
	if _in_mine and FirstDay.stage()=="done":
		if GameState.day==2 and not GameState.guide_state.dismissed and not GameState.is_guide_step_done("extract_loot") \
				and GameState.Journal.tracking().is_empty() and GameState.finale.get("trail","")=="":
			return "extract_loot"
		return ""
	if FirstDay.stage() != "": return GameState.current_guide_step_id() if not _in_mine or FirstDay.stage() == "rescue" else ""
	if not _in_mine: return GameState.current_guide_step_id()
	if GameState.guide_state.get("dismissed", false) or GameState.is_guide_step_done("extract_loot"): return ""
	return "extract_loot"


func _step_title(step: String) -> String:
	if FirstDay.OBJECTIVES.has(step): return _objective if not _objective.is_empty() else FirstDay.OBJECTIVES[step]
	if _in_mine and step == "extract_loot":
		return "携带物资，前往撤离点" if _mine_has_cargo else "搜刮物资并撤离"
	return STEP_META.get(step, {}).get("title", "")


func trigger_hint(hint_id: String, urgent: bool = false) -> void:
	if GameState.guide_state.dismissed or FirstDay.stage() not in ["","done"]: return
	if _banner_ref == null or DisplayServer.get_name().contains("headless"):
		return
	if not ONE_TIME_HINTS.has(hint_id):
		return
	if not GameState.mark_guide_hint(hint_id):
		return
	var h: Array = ONE_TIME_HINTS[hint_id]
	var message := str(h[1])
	if hint_id == "listen" and UiFeedback.active_pad >= 0:
		message = "敲石头会招来矿兽。按右摇杆收灯，听脚步。"
	if hint_id == "mine_combat" and UiFeedback.active_pad >= 0:
		message = "RT 攻击 · B 翻滚 · ↑ 换弹 · → 切枪"
	_banner_ref.show_line(str(h[0]), message, str(h[2]), 4.8, "", urgent)


func complete_step(step_id: String, show_next_tip: bool = true) -> void:
	var changed := GameState.complete_guide_step(step_id)
	if not changed:
		return
	_pulse_t = 1.0
	if FirstDay.stage().is_empty() and show_next_tip and _banner_ref != null and not DisplayServer.get_name().contains("headless"):
		var next_id := _active_step()
		if next_id != "" and STEP_META.has(next_id):
			var tip: String = str(STEP_META[next_id].get("vivian_tip", ""))
			if tip != "" and GameState.mark_guide_hint("step_tip_" + next_id):
				_banner_ref.show_line("薇薇安", tip, "#edc586", 5.2)
		elif next_id == "" and STEP_META.has("go_deeper"):
			if GameState.mark_guide_hint("step_tip_done"):
				_banner_ref.show_line("薇薇安", str(STEP_META["go_deeper"]["vivian_tip"]), "#edc586", 5.0)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_diamond = Label.new()
	_diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diamond.add_theme_font_size_override("font_size",13)
	_diamond.add_theme_color_override("font_color",GOLD)
	_diamond.add_theme_color_override("font_outline_color",Color("#180f15"))
	_diamond.add_theme_constant_override("outline_size",3)
	_diamond.hide()
	_root.add_child(_diamond)

	# 左上角极简单行契约目标条（严格避开顶部热键栏 0..38px）
	_bar_panel = PanelContainer.new()
	_bar_panel.position = Vector2(8.0, 42.0)
	_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_panel.add_theme_stylebox_override("panel", _make_box_style(0.84))
	_root.add_child(_bar_panel)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 5)
	_bar_panel.add_child(hb)

	var icon := Label.new()
	icon.text = "◆"
	icon.add_theme_font_size_override("font_size", 10)
	icon.add_theme_color_override("font_color", GOLD)
	hb.add_child(icon)

	_title_lbl = Label.new()
	UiFeedback.reading_changed.connect(_resize_title)
	_title_lbl.add_theme_color_override("font_color", TEXT_LIGHT)
	hb.add_child(_title_lbl)

	_expand_btn = _make_tiny_btn("▾", func():
		_expanded = not _expanded
		_expand_btn.text = "▴" if _expanded else "▾"
		_rebuild_list()
		_list_panel.visible = _expanded)
	hb.add_child(_expand_btn)

	_fold_btn = _make_tiny_btn("−", func():
		GameState.fold_guide(not GameState.guide_folded))
	hb.add_child(_fold_btn)

	# 可选展开的 6 步总览清单
	_list_panel = PanelContainer.new()
	_bar_panel.resized.connect(_position_list)
	_position_list()
	_list_panel.visible = false
	_list_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_list_panel.add_theme_stylebox_override("panel", _make_box_style(0.90))
	_root.add_child(_list_panel)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 3)
	_list_panel.add_child(_list_box)

	# 屏幕左右边缘柔和方向标（仅目标在屏幕外时显现）
	_edge_left = _make_edge_pill(Vector2(6.0, VIEW_H * 0.5 - 12.0))
	_edge_left_lbl = _edge_left.get_child(0) as Label
	_root.add_child(_edge_left)

	_edge_right = _make_edge_pill(Vector2(VIEW_W - 92.0, VIEW_H * 0.5 - 12.0))
	_edge_right_lbl = _edge_right.get_child(0) as Label
	_root.add_child(_edge_right)


static func _make_box_style(opacity: float) -> StyleBoxTexture:
	return InventorySkin.Chrome.panel(7,4,true,Color(InventorySkin.WELL,opacity))


static func _make_tiny_btn(txt: String, on_click: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(14, 14)
	b.add_theme_font_size_override("font_size", 9)
	b.add_theme_color_override("font_color", GOLD_DIM)
	b.add_theme_color_override("font_hover_color", GOLD)
	InventorySkin.Chrome.key(b,false,false,1,1)
	b.pressed.connect(on_click)
	return b


static func _make_edge_pill(pos: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_box_style(0.76))
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", GOLD)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


func _refresh() -> void:
	var folded := GameState.guide_folded
	_title_lbl.visible = not folded
	_expand_btn.visible = not folded and not _in_mine
	_fold_btn.text = "+" if folded else "−"
	_fold_btn.tooltip_text = "恢复指引" if folded else "隐藏新手指引"
	_list_panel.visible = _expanded and not folded and not _in_mine
	var current := _active_step()
	_last_step = current
	_title_lbl.text = _step_title(current)
	_resize_title()
	if _expanded and not folded: _rebuild_list()
	_sync_visibility()


func align_below_status(top: int) -> void:
	if _bar_panel.position.y==top: return
	_bar_panel.position.y=top
	_position_list()


func hint_bottom() -> int:
	return ceili(_bar_panel.get_global_rect().end.y)+3 if _bar_panel.is_visible_in_tree() else 42


func _position_list() -> void:
	_list_panel.position = _bar_panel.position + Vector2(0,maxf(24,_bar_panel.size.y+3))


func _resize_title() -> void:
	var px := UiFeedback.reading_size(10)
	var width := _title_lbl.get_theme_font("font").get_string_size(Loc.t(_title_lbl.text),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.custom_minimum_size.x = minf(300,ceilf(width)+3)
	_title_lbl.add_theme_font_size_override("font_size",px)
	_bar_panel.reset_size()


func _rebuild_list() -> void:
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	var current := _active_step()
	var steps: Array[String] = ["extract_loot"] if _in_mine else GameState.GUIDE_STEP_ORDER
	if FirstDay.stage() not in ["","done"]:
		steps = []
		for stage: String in ["briefing","rescue","reunion","tax","auction","visitor"]:
			steps.append(stage)
		if current == "receipt": current = "auction"
		if current == "reveal": current = "visitor"
	for step in steps:
		var done := GameState.is_guide_step_done(step)
		if FirstDay.stage() not in ["","done"]: done = steps.find(step) < steps.find(current)
		var mark := "● " if done else ("◆ " if step == current else "· ")
		var label := InventorySkin.label(_list_box, "")
		label.text = mark + Loc.t(_step_title(step))
		label.add_theme_color_override("font_color", TEXT_DONE if done else (GOLD if step == current else Color("#b8aec4")))


func _sync_visibility() -> void:
	visible = not _suppressed and not _last_step.is_empty()
	if not visible:
		_edge_left.visible = false
		_edge_right.visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - delta * 2.2)
		_bar_panel.modulate = Color(1.0 + _pulse_t * 0.25, 1.0 + _pulse_t * 0.18, 1.0, 1.0)
	else:
		_bar_panel.modulate = Color.WHITE

	# 更新屏幕左右边缘方向标（190 格庄园防迷路）
	_edge_left.visible = false
	_edge_right.visible = false
	_diamond.hide()
	if _point.is_finite() and _cam_ref != null:
		var screen := _cam_ref.get_canvas_transform() * _point
		var right := screen.x >= VIEW_W
		var on_screen := screen.x >= 0 and not right and screen.y >= 0 and screen.y < VIEW_H
		var caption := Loc.t(_target_label)
		if on_screen: _diamond.text = "◆"
		elif right: _diamond.text = caption + " ▸"
		elif screen.x < 0: _diamond.text = "◂ " + caption
		else: _diamond.text = ("↑ " if screen.y < 0 else "↓ ") + caption
		_diamond.reset_size()
		var x := clampf(screen.x - _diamond.size.x/2,6,VIEW_W-_diamond.size.x-6)
		_diamond.position = Vector2(x,clampf(screen.y - 54,68,VIEW_H-44)).round()
		_diamond.show()
		return
	if is_nan(_target_world_x) or _cam_ref == null:
		return
	var cx := _cam_ref.get_screen_center_position().x
	var dx := _target_world_x - cx
	var abs_dx := absf(dx)
	if abs_dx < 190.0:
		return
	var alpha := clampf((abs_dx - 190.0) / 110.0, 0.0, 0.90)
	var nm := _target_label if _target_label != "" else str(STEP_META.get(_last_step, {}).get("short", "目标"))
	nm = Loc.t(nm)
	if dx < 0.0:
		_edge_left_lbl.text = "◂ " + nm
		_edge_left.visible = true
		_edge_left.modulate.a = alpha
	else:
		_edge_right_lbl.text = nm + " ▸"
		_edge_right.visible = true
		_edge_right.modulate.a = alpha
		_edge_right.position.x = VIEW_W - _edge_right.size.x - 6.0
