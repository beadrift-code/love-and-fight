extends Control
## The same mounted artwork is used for sale lots and for goods under examination.

const Desk := preload("res://scripts/ui/estate_desk.gd")
const FONT := Desk.FONT

const GOLD := InventorySkin.GOLD
const PAPER := InventorySkin.PAPER
const MUTED := InventorySkin.SILVER
const ART := Rect2(14,38,150,124)
const IDS := [
	"find_porter_badge", "find_tuition_medal", "find_rook_seal",
	"arm_inquisitor_plate", "ammo_silver_ap", "med_antidote",
	"find_cap_badge", "find_cask_seal", "find_ore_streakplate",
	"find_spur_gear", "find_points_key", "find_lens_loupe",
	"find_mourning_locket", "find_meridian_compass", "find_theater_opera_lens",
	"find_engine_plate", "find_pilgrim_lantern", "relic_chalice",
	"arm_t3_brigandine", "arm_t4_bloodcoat", "ammo_abyss_tungsten", "med_splint",
]
# Observations are indexed by physical feature. Similar features are deliberately shared across lookalikes.
const MARKS := [
	["深刻编号", "磨亮的铜边", "皮革挂耳"],
	["灯与书的浅纹", "磨亮的铜边", "褪色织带"],
	["鸦首刻面", "磨亮的铜边", "底部反刻字"],
	["分片锻纹", "松动的铆钉", "皮革挂耳"],
	["成排银尖", "匣盖包角", "木匣搭扣"],
	["绿色药液", "瓶颈蜡封", "药师标签"],
	["双脚别针", "磨亮的铜边", "交叉矿镐"],
	["扭合铁丝", "压扁铅饼", "未剪丝尾"],
	["三色矿痕", "无釉白瓷", "边角崩口"],
	["对合凿点", "黄铜齿缘", "中心轴孔"],
	["方孔匙口", "磨黑铁柄", "椭圆匙环"],
	["月桂铰盖", "厚玻璃镜片", "黄铜转轴"],
	["黑珐琅盖", "双页铰链", "浅色发缕"],
	["蚀刻子午线", "黄铜罗盘壳", "偏指磁针"],
	["珠母镜筒", "厚玻璃镜片", "黄铜目镜"],
	["日出浮雕", "磨亮的铜边", "穿钉耳孔"],
	["分格云母窗", "黄铜提环", "烟熏暗面"],
	["镀金杯沿", "浮雕杯壁", "底座瓣纹"],
	["分片锻纹", "松动的铆钉", "靛色衬里"],
	["礼装金纹", "暗红下摆", "束袖护片"],
	["黑钨弹芯", "匣盖包角", "木匣搭扣"],
	["橡木夹板", "麻布绑带", "成对木柄"],
]
const SITES := [
	[Vector2(.48,.67), Vector2(.82,.82), Vector2(.51,.20)],
	[Vector2(.52,.59), Vector2(.86,.73), Vector2(.49,.16)],
	[Vector2(.37,.14), Vector2(.30,.73), Vector2(.60,.88)],
	[Vector2(.48,.45), Vector2(.72,.28), Vector2(.25,.76)],
	[Vector2(0.280,0.619), Vector2(0.435,0.144), Vector2(0.494,0.806)],
	[Vector2(0.279,0.632), Vector2(0.337,0.160), Vector2(0.798,0.660)],
	[Vector2(0.226,0.704), Vector2(0.550,0.304), Vector2(0.450,0.425)],
	[Vector2(0.121,0.218), Vector2(0.360,0.446), Vector2(0.788,0.489)],
	[Vector2(0.493,0.511), Vector2(0.693,0.268), Vector2(0.640,0.861)],
	[Vector2(0.514,0.890), Vector2(0.840,0.497), Vector2(0.570,0.581)],
	[Vector2(0.164,0.839), Vector2(0.507,0.461), Vector2(0.688,0.111)],
	[Vector2(0.745,0.382), Vector2(0.240,0.525), Vector2(0.493,0.468)],
	[Vector2(0.240,0.587), Vector2(0.493,0.569), Vector2(0.783,0.656)],
	[Vector2(0.435,0.312), Vector2(0.284,0.756), Vector2(0.593,0.604)],
	[Vector2(0.502,0.439), Vector2(0.226,0.582), Vector2(0.826,0.368)],
	[Vector2(0.502,0.282), Vector2(0.836,0.675), Vector2(0.150,0.739)],
	[Vector2(0.334,0.604), Vector2(0.518,0.042), Vector2(0.721,0.688)],
	[Vector2(0.289,0.121), Vector2(0.613,0.357), Vector2(0.485,0.868)],
	[Vector2(0.197,0.478), Vector2(0.463,0.540), Vector2(0.729,0.853)],
	[Vector2(0.495,0.692), Vector2(0.279,0.790), Vector2(0.162,0.344)],
	[Vector2(0.327,0.458), Vector2(0.482,0.101), Vector2(0.196,0.804)],
	[Vector2(0.616,0.137), Vector2(0.438,0.530), Vector2(0.241,0.875)],
]

var item_id := ""
var caption := ""
var note := ""
signal observed
signal lens_changed(active: bool)

var quantity := 1
var condition := 1.0
var extra_range := Vector2i.ZERO
var extra_tag := ""
var stock := -1
var unknown := false
var revealed := false
var lens := false
var found: Array[int] = []
var estimate := ""
var estimate_value := ""
var lens_pos := ART.get_center()
var _art := TextureRect.new()
var _material := ShaderMaterial.new()
var _key_site := -1
var _estimate_tween: Tween
var _estimate_progress := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_material.shader = preload("res://scripts/ui/counter_lens.gdshader")
	_art.material = _material
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_art)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func display(id: String, sample := -1, units := 1, condition_factor := 1.0, bundle_range := Vector2i.ZERO, bundle_tag := "") -> void:
	quantity = units
	condition = condition_factor
	extra_range = bundle_range
	extra_tag = bundle_tag
	stock = sample
	item_id = id
	caption = ""
	note = ""
	unknown = sample >= 0
	revealed = false
	lens = false
	found.clear()
	estimate = ""
	estimate_value = ""
	if _estimate_tween: _estimate_tween.kill()
	_estimate_progress = 0.0
	_key_site = -1
	_art.texture = InventorySkin.item_preview(item_id)
	if _art.texture == null:
		_art.texture = InventorySkin.symbol("sealed")
	var native := _art.texture.get_size().max(Vector2.ONE)
	_art.size = (native * minf(ART.size.x/native.x, ART.size.y/native.y)).round()
	_art.position = (ART.get_center()-_art.size/2).round()
	lens_pos = ART.get_center()
	_sync_lens()


func toggle_lens() -> void:
	if not unknown or revealed: return
	lens = not lens
	lens_changed.emit(lens)
	_key_site = -1
	if lens: grab_focus()
	_sync_lens()


func reveal() -> void:
	revealed = true
	lens = false
	_sync_lens()


func _site(index: int) -> Vector2:
	return _art.position + _art.size * Vector2(SITES[stock][index])


func examine(at: Vector2) -> void:
	if not lens or revealed: return
	lens_pos = at
	var nearest := -1
	var distance := 12.0
	for i in range(3):
		var gap := at.distance_to(_site(i))
		if gap <= distance:
			nearest = i
			distance = gap
	if nearest >= 0 and nearest not in found:
		found.append(nearest)
		observed.emit()
		if found.size() >= 2: _appraise()
	_sync_lens()


func restore_marks(saved: Array) -> void:
	if not unknown: return
	for index in saved:
		if int(index) in [0,1,2] and int(index) not in found: found.append(int(index))
	if found.size() >= 2:
		_appraise(false)
		_estimate_progress = 1.0
	_sync_lens()


func _appraise(animate := true) -> void:
	# Equal priors. Each matching observation strongly outweighs mismatches across the expanded catalogue.
	var total := 0
	var winner := 0
	var strongest := 0
	for candidate in range(IDS.size()):
		var weight := 1
		for feature in found:
			if MARKS[candidate][feature] == MARKS[stock][feature]: weight *= 7
		total += weight
		if weight > strongest:
			strongest = weight
			winner = candidate
	var confidence := float(strongest)/total
	var data := ItemDB.get_item(IDS[winner])
	var value := maxi(1,roundi(int(data.sell_value)*quantity*condition))
	var spread := 0.12 + (1.0-confidence)*0.55
	var lo := maxi(1, floori(value * (1.0 - spread))) + extra_range.x
	var hi := ceili(value * (1.0 + spread)) + extra_range.y
	estimate = "%s  %d%%" % [data.name,roundi(confidence*100)]
	var prefix := extra_tag + " " if not extra_tag.is_empty() else ""
	estimate_value = "%s%s～%s" % [prefix, GameState.format_money(lo), GameState.format_money(hi)]

	if animate and found.size() == 2:
		AudioManager.play_sfx("sfx_rummage",-12)
		_estimate_tween = create_tween()
		_estimate_tween.tween_method(_open_estimate,0.0,1.0,0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	elif found.size() >= 2:
		if _estimate_tween: _estimate_tween.kill()
		_estimate_progress = 1.0


func _open_estimate(value: float) -> void:
	_estimate_progress = value
	queue_redraw()


func _sync_lens() -> void:
	_material.set_shader_parameter("obscured", unknown and not revealed)
	_material.set_shader_parameter("examining", lens)
	_material.set_shader_parameter("lens_uv", (lens_pos-_art.position)/_art.size.max(Vector2.ONE))
	_material.set_shader_parameter("art_size", _art.size)
	if unknown:
		for i in range(3):
			var spot := Vector2(-5,-5) if i in found else Vector2(SITES[stock][i])
			_material.set_shader_parameter("mark_%d" % i,spot)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not unknown or revealed: return
	if event is InputEventMouseMotion and lens:
		lens_pos = event.position.clamp(ART.position,ART.end)
		_sync_lens()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if ART.has_point(event.position):
			if not lens: toggle_lens()
			examine(event.position)
			accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and lens:
			_key_site = posmod(_key_site + (-1 if event.keycode in [KEY_LEFT,KEY_UP] else 1),3)
			lens_pos = _site(_key_site)
			_sync_lens()
			accept_event()
		elif event.is_action_pressed("ui_accept"):
			if not lens: toggle_lens()
			else: examine(lens_pos)
			accept_event()


func _line(words: String, y: int, color := PAPER, font_size := 12) -> void:
	draw_string(FONT, Vector2(7,y), words,HORIZONTAL_ALIGNMENT_CENTER,size.x-14,font_size,color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Desk.INK)
	draw_rect(Rect2(Vector2.ZERO,size),Desk.EDGE,false,1)
	var mat := ART.grow(4)
	draw_rect(mat,Desk.FELT)
	draw_rect(mat,Desk.EDGE,false,1)
	InventorySkin.corners(self,mat,Desk.BRASS)
	for i in range(3):
		if unknown and not revealed:
			draw_rect(Rect2(73+i*13,227,8,2),Desk.BRASS if i in found else Desk.EDGE)
	if has_focus() and lens: InventorySkin.corners(self,ART.grow(1),GOLD)
	var known := not unknown or revealed
	var title := "来历待辨"
	if known and not item_id.is_empty():
		title = str(ItemDB.get_item(item_id).name)
	draw_line(Vector2(12,30),Vector2(size.x-12,30),Desk.EDGE)
	_line(title,22,Desk.BRASS,14)
	if not unknown:
		_line(caption,188)
		_line(note,211,MUTED)
	elif revealed:
		_line("收货后核验",191)
	elif found.is_empty():
		_line("尘封的旧物",182,MUTED)
		_line("用放大镜查看细部",205)
	else:
		_line(" · ".join(found.map(func(i): return MARKS[stock][i])),179,PAPER,10)
		if estimate.is_empty():
			_line("再找一处独立痕迹",204,MUTED)
		else:
			var rise := roundi(7*(1-_estimate_progress))
			draw_rect(Rect2(17,184+rise, size.x-34,35-rise),Desk.RAISED)
			draw_line(Vector2(17,184+rise),Vector2(size.x-17,184+rise),GOLD)
			_line(estimate,198+rise,GOLD)
			_line(estimate_value,214+rise,PAPER,11 if estimate_value.length() > 10 else 12)
