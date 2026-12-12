class_name GuideTracker
extends CanvasLayer
## 「有骨架、不保姆」6 步非强制契约指引条 + 屏幕边缘柔和路标 + 首次触达微提示分发器
## - 左上角单行极简目标条（可展开看 6 步总览，可一键关闭，6 步全清自动退场）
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
		"vivian_tip": "门既已开，契约便算生效。十日之内，你需活着带回深渊里的东西——先去右侧竖井看看吧。",
	},
	"enter_mine": {
		"title": "整备随身行囊，前往右侧竖井下矿",
		"short": "深渊竖井",
		"vivian_tip": "把弹药和药品放进随身背包，从庄园东侧的竖井下矿。",
	},
	"extract_loot": {
		"title": "在深渊搜刮宝物并活着撤离",
		"short": "撤离点",
		"vivian_tip": "",
	},
	"sell_loot": {
		"title": "出售带回的战利品",
		"short": "拍卖柜台",
		"vivian_tip": "沾着矿尘的宝贝留着生锈可换不来子弹——可以在撤离回执上出售散货，也可以带去集市或拍卖柜台。",
	},
	"home_bond": {
		"title": "添置家具或赠礼，加深契约",
		"short": "客房 / 薇薇安",
		"vivian_tip": "这间屋子未免太冷清了些。按 B 添件摆设，或者送份像样的礼物——心情好时，我给你的赐福也会更慷慨。",
	},
	"go_deeper": {
		"title": "十日将尽，向更深层深渊进发",
		"short": "深渊竖井",
		"vivian_tip": "你已经摸清这里的规矩了。剩下的日子，自己决定怎么活下去吧。",
	},
}

const ONE_TIME_HINTS := {
	"gift":["薇薇安","送对心意的礼物，好感会增加得更多。","#eda2b3"],
	"hook":["深渊手记","钩索挂住岩壁后可以借力腾跃，再按一次松开。","#edc586"],
	"second_layer":["深渊手记","这里是第二矿层。打开矿图，先找一条能走的退路。","#edc586"],
	"tab_stash": ["薇薇安", "宅邸仓库留在地面。随身背包和装备袋会带下矿，贵重小件可放入安全箱。", "#edc586"],
	"auction": ["薇薇安", "选一件拍品，参考建议起拍价。起拍价过高容易流拍。", "#edc586"],
	"build": ["薇薇安", "选择家具摆进客房可提升星级，住户越满意，赋予你的战斗契约越强。", "#edc586"],
	"mine_loot": ["深渊手记", "靠近容器搜刮，留意撤离路线。", "#c8d6e8"],
	"mine_combat": ["深渊手记", "左键攻击 · Shift 翻滚 · R 换弹 · X 切换武器 · Z 近景", "#e8b4a0"],
	"mine_extract": ["深渊手记", "贵重小件放安全箱，装不下先留每格价值高的。打开矿图选出口。", "#6ee08a"],
	"church_debt": ["薇薇安", "教会的税单不等人，逾期未缴会加收滞纳金甚至查封门户。", "#e06c75"],
}

var _root: Control
var _bar_panel: PanelContainer
var _title_lbl: Label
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


func _active_step() -> String:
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
	if hint_id == "mine_combat" and UiFeedback.active_pad >= 0:
		message = "RT 攻击 · B 翻滚 · ↑ 换弹 · → 切枪 · 按右摇杆变焦"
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
	_bar_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar_panel.add_theme_stylebox_override("panel", _make_box_style(0.84, Color(0.93, 0.77, 0.52, 0.55)))
	_root.add_child(_bar_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	_bar_panel.add_child(hb)

	var icon := Label.new()
	icon.text = "✦"
	icon.add_theme_font_size_override("font_size", 10)
	icon.add_theme_color_override("font_color", GOLD)
	hb.add_child(icon)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 10)
	_title_lbl.add_theme_color_override("font_color", TEXT_LIGHT)
	hb.add_child(_title_lbl)

	_expand_btn = _make_tiny_btn("▾", func():
		_expanded = not _expanded
		_expand_btn.text = "▴" if _expanded else "▾"
		_rebuild_list()
		_list_panel.visible = _expanded)
	hb.add_child(_expand_btn)

	var close_btn := _make_tiny_btn("×", func():
		GameState.dismiss_guide())
	close_btn.tooltip_text = "隐藏新手指引"
	hb.add_child(close_btn)

	# 可选展开的 6 步总览清单
	_list_panel = PanelContainer.new()
	_list_panel.position = Vector2(8.0, 66.0)
	_list_panel.visible = false
	_list_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_list_panel.add_theme_stylebox_override("panel", _make_box_style(0.90, Color(0.55, 0.45, 0.65, 0.55)))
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


static func _make_box_style(bg_a: float, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.10, bg_a)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 5
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func _make_tiny_btn(txt: String, on_click: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(14, 14)
	b.add_theme_font_size_override("font_size", 9)
	b.add_theme_color_override("font_color", GOLD_DIM)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	b.pressed.connect(on_click)
	return b


static func _make_edge_pill(pos: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_box_style(0.76, Color(0.93, 0.77, 0.52, 0.50)))
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", GOLD)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


func _refresh() -> void:
	var current := _active_step()
	_last_step = current
	_title_lbl.text = _step_title(current)
	if _expanded: _rebuild_list()
	_sync_visibility()


func _rebuild_list() -> void:
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	var current := _active_step()
	var steps: Array[String] = ["extract_loot"] if _in_mine else GameState.GUIDE_STEP_ORDER
	if not FirstDay.stage().is_empty():
		steps = []
		for stage: String in ["briefing","rescue","reunion","tax","auction","visitor"]:
			steps.append(stage)
		if current == "receipt": current = "auction"
		if current == "reveal": current = "visitor"
	for step in steps:
		var done := GameState.is_guide_step_done(step)
		if not FirstDay.stage().is_empty(): done = steps.find(step) < steps.find(current)
		var mark := "✓ " if done else ("✦ " if step == current else "· ")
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
