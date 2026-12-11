extends Control
## The same mounted artwork is used for sale lots and for goods under examination.

const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT

const GOLD := InventorySkin.GOLD
const PAPER := CounterSkin.INK
const MUTED := CounterSkin.FADED
const ART := Rect2(14,38,150,124)
const IDS := [
	"find_porter_badge",
	"find_tuition_medal",
	"find_rook_seal",
	"find_cap_badge",
	"find_cask_seal",
	"find_ore_streakplate",
	"find_spur_gear",
	"find_points_key",
	"find_lens_loupe",
	"find_mourning_locket",
	"find_meridian_compass",
	"find_theater_opera_lens",
	"find_engine_plate",
	"find_pilgrim_lantern",
	"relic_chalice",
	"find_founder_watch",
	"find_oldmoon_astrolabe",
	"find_rift_goblet",
]
# A loupe can distinguish broad silhouettes before individual marks resolve.
const SHAPES := [
	["find_porter_badge","find_tuition_medal","find_cap_badge"],
	["find_rook_seal","find_cask_seal","find_spur_gear"],
	["find_lens_loupe","find_meridian_compass","find_mourning_locket","find_founder_watch","find_oldmoon_astrolabe"],
	["find_engine_plate","find_ore_streakplate","find_points_key"],
	["find_theater_opera_lens","find_pilgrim_lantern","relic_chalice","find_rift_goblet"],
]
const FAMILY_HINTS := ["像是别在衣襟上的。","像是压过印的，也可能只是个零件。","像件随身的小器物。","像是矿上用过的旧件。","瞧着是个器皿，也可能是筒壳。"]
# Observations are indexed by physical feature. Similar features are deliberately shared across lookalikes.
const MARKS := [
	["深刻编号", "磨亮的铜边", "皮革挂耳"],
	["灯与书的浅纹", "磨亮的铜边", "褪色织带"],
	["鸦首刻面", "磨亮的铜边", "底部反刻字"],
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
	["升笼时刻","黄铜表壳","双页铰链"],
	["中央空孔","黄铜刻环","星位游标"],
	["深红杯壁","镀金杯沿","底座瓣纹"],
]
const SITES := [
	[Vector2(.48,.67), Vector2(.82,.82), Vector2(.51,.20)],
	[Vector2(.52,.59), Vector2(.86,.73), Vector2(.49,.16)],
	[Vector2(.37,.14), Vector2(.30,.73), Vector2(.60,.88)],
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
	[Vector2(.52,.54),Vector2(.56,.16),Vector2(.31,.64)],
	[Vector2(.50,.59),Vector2(.85,.58),Vector2(.68,.49)],
	[Vector2(.48,.28),Vector2(.51,.08),Vector2(.50,.88)],
]

var item_id := ""
var caption := ""
var note := ""
signal observed
signal lens_changed(active: bool)

var quantity := 1
var compact := false
var opinion_seed := 0
var opinion: Dictionary = {}
var spinning := false
var elapsed := 0.0
var pending_mark := -1
var verifying := false
var _ring := Control.new()
signal verification_finished
const SCAN_TIME := 0.75

func art_bounds() -> Rect2:
	return Rect2(11,30,128,91) if compact else ART
var stock := -1
var unknown := false
var revealed := false
var lens := false
var found: Array[int] = []
var lens_pos := ART.get_center()
var _art := TextureRect.new()
var _material := ShaderMaterial.new()
var _key_site := -1
var _armed := false
var _pointer_press := false
var _press_at := Vector2.ZERO
signal candidates_changed


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_material.shader = preload("res://scripts/ui/counter_lens.gdshader")
	_art.material = _material
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_art)
	add_child(_ring)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(_cancel_press)
	visibility_changed.connect(_cancel_press)


func display(id: String, sample := -1, units := 1, seed_value := 0) -> void:
	quantity = units
	opinion_seed = seed_value
	stop_scan()
	stock = sample
	item_id = id
	caption = ""
	note = ""
	unknown = sample >= 0
	revealed = false
	lens = false
	found.clear()
	opinion.clear()
	_key_site = -1
	_art.texture = InventorySkin.item_preview(item_id)
	if _art.texture == null:
		_art.texture = InventorySkin.symbol("sealed")
	var native := _art.texture.get_size().max(Vector2.ONE)
	_art.size = (native * minf(art_bounds().size.x/native.x, art_bounds().size.y/native.y)).round()
	_art.position = (art_bounds().get_center()-_art.size/2).round()
	lens_pos = art_bounds().get_center()
	_sync_lens()


func toggle_lens() -> void:
	if not unknown or revealed or spinning: return
	_cancel_press()
	lens = not lens
	lens_changed.emit(lens)
	_key_site = -1
	if lens:
		AudioManager.play_sfx("sfx_lens", -11, 0.03, 140)
		grab_focus()
		_appraise()
	else: candidates_changed.emit()
	_sync_lens()


func reveal() -> void:
	revealed = true
	lens = false
	_sync_lens()


func _site(index: int) -> Vector2:
	return _art.position + _art.size * Vector2(SITES[stock][index])


func examine(at: Vector2) -> void:
	if not lens or revealed or spinning: return
	lens_pos = at
	var nearest := -1
	var distance := 12.0
	for i in range(3):
		var gap := at.distance_to(_site(i))
		if gap <= distance:
			nearest = i
			distance = gap
	if nearest >= 0 and nearest not in found:
		pending_mark = nearest
		_begin_scan(false)
	_sync_lens()


func restore_marks(saved: Array) -> void:
	if not unknown: return
	for index in saved:
		if int(index) in [0,1,2] and int(index) not in found: found.append(int(index))
	if not found.is_empty(): _appraise()
	_sync_lens()


func _appraise() -> void:
	opinion = judge(item_id,found,opinion_seed)
	candidates_changed.emit()

static func judge(id: String, marks: Array, seed_value: int) -> Dictionary:
	if marks.size()<2 or id not in IDS: return {}
	var family := -1
	for i in SHAPES.size():
		if id in SHAPES[i]:
			family = i
			break
	if family < 0: return {}
	if marks.size()==2: return {"hint":FAMILY_HINTS[family],"unsure":false}
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/final" % seed_value).hash()
	if rng.randf() < 0.38: return {"unsure":true}
	var confidence := rng.randi_range(4,6)
	var guess := id
	if rng.randf()>=confidence/10.0:
		var options: Array[String] = []
		for other: String in SHAPES[family]:
			if other==id: continue
			options.append(other)
			for mark in marks:
				if MARKS[IDS.find(other)][mark]==MARKS[IDS.find(id)][mark]: options.append(other)
		if not options.is_empty(): guess = options[rng.randi_range(0,options.size()-1)]
	return {"id":guess,"confidence":confidence,"unsure":false}

func _begin_scan(final_check: bool) -> void:
	verifying = final_check
	spinning = true
	elapsed = 0
	if not final_check: AudioManager.play_sfx("sfx_lens", -11, 0.03, 140)
	_ring.queue_redraw()

func stop_scan() -> void:
	_cancel_press()
	spinning = false
	verifying = false
	pending_mark = -1
	elapsed = 0
	_ring.queue_redraw()

func _process(delta: float) -> void:
	if not spinning or not is_visible_in_tree(): return
	elapsed += delta
	_ring.queue_redraw()
	if elapsed < (1.15 if verifying else SCAN_TIME): return
	var final_check := verifying
	var index := pending_mark
	stop_scan()
	if final_check:
		reveal()
		AudioManager.play_sfx("sfx_appraised", -7, 0.02)
		verification_finished.emit()
	elif index>=0 and index not in found:
		found.append(index)
		observed.emit()
		_appraise()
		_sync_lens()
		AudioManager.play_sfx("sfx_clue", -13, 0.04)

func _draw_ring() -> void:
	if not spinning:
		if lens or _armed:
			var at := lens_pos.round()
			var r := 15 if _armed else 18
			var ink := CounterSkin.GOLD if _armed else CounterSkin.FADED
			for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var point := at + direction * r
				_ring.draw_rect(Rect2(point - Vector2.ONE, Vector2(3,3)), CounterSkin.INK)
				_ring.draw_rect(Rect2(point, Vector2.ONE), ink)
			var sign_x := -1 if at.x > art_bounds().end.x - 22 else 1
			var sign_y := -1 if at.y > art_bounds().end.y - 22 else 1
			for i in range(12, 21):
				var point := at + Vector2(sign_x, sign_y) * i
				_ring.draw_rect(Rect2(point - Vector2.ONE, Vector2(4,4)), CounterSkin.INK)
				_ring.draw_rect(Rect2(point, Vector2(2,2)), ink)
		return
	var at := art_bounds().get_center() if verifying else _site(pending_mark)
	var angle := elapsed*TAU*1.6
	_ring.draw_circle(at,12,Color("#202226de"))
	_ring.draw_arc(at,10,0,TAU,32,Desk.EDGE,1.0)
	_ring.draw_arc(at,10,angle,angle+4.4,26,Desk.BRASS,2.0)
	_ring.draw_line(at+Vector2(2,2),at+Vector2(5,5),Desk.CREAM,2)
	_ring.draw_arc(at-Vector2.ONE,4,0,TAU,16,Desk.CREAM,1.0)

func _sync_lens() -> void:
	_material.set_shader_parameter("obscured", unknown and not revealed)
	_material.set_shader_parameter("examining", lens)
	_material.set_shader_parameter("depressed", _armed)
	_ring.queue_redraw()
	_material.set_shader_parameter("lens_uv", (lens_pos-_art.position)/_art.size.max(Vector2.ONE))
	_material.set_shader_parameter("art_size", _art.size)
	if unknown:
		for i in range(3):
			var spot := Vector2(-5,-5) if i in found else Vector2(SITES[stock][i])
			_material.set_shader_parameter("mark_%d" % i,spot)
	queue_redraw()


func _cancel_press() -> void:
	_armed = false
	_pointer_press = false
	_material.set_shader_parameter("depressed", false)
	_ring.queue_redraw()
	queue_redraw()


func _arm(at: Vector2, pointer: bool) -> void:
	_armed = true
	_pointer_press = pointer
	_press_at = at
	lens_pos = at
	UiFeedback.press_tick()
	_sync_lens()


func _release(at: Vector2, pointer: bool) -> void:
	if not _armed or pointer != _pointer_press: return
	var valid := not pointer or (art_bounds().has_point(at) and at.distance_to(_press_at) <= 8)
	_cancel_press()
	if not valid: return
	var was_open := lens
	if not lens: toggle_lens()
	if pointer or was_open: examine(at)


func _gui_input(event: InputEvent) -> void:
	if not unknown or revealed or spinning: return
	if event is InputEventMouseMotion and (lens or _armed):
		if _pointer_press and event.position.distance_to(_press_at) > 8:
			_cancel_press()
		lens_pos = event.position.clamp(art_bounds().position,art_bounds().end)
		_sync_lens()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and art_bounds().has_point(event.position):
			grab_focus()
			_arm(event.position, true)
			accept_event()
		elif not event.pressed and _pointer_press:
			_release(event.position, true)
			accept_event()
	elif event.is_action("ui_accept"):
		if event.is_action_pressed("ui_accept"): _arm(lens_pos, false)
		elif event.is_action_released("ui_accept"): _release(lens_pos, false)
		accept_event()
	elif lens:
		var prev := event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up")
		var next := event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down")
		if prev or next:
			_cancel_press()
			_key_site = posmod(_key_site + (-1 if prev else 1), 3)
			lens_pos = _site(_key_site)
			UiFeedback.focus_tick()
			_sync_lens()
			accept_event()


func _line(words: String, y: int, color := PAPER, font_size := 12) -> void:
	draw_string(FONT, Vector2(7,y), Loc.t(words),HORIZONTAL_ALIGNMENT_CENTER,size.x-14,font_size,color)


func _draw() -> void:
	draw_style_box(CounterSkin.frame(CounterSkin.VELLUM),Rect2(Vector2.ZERO,size))
	var mat := art_bounds().grow(3)
	draw_style_box(CounterSkin.frame(CounterSkin.MOSS if compact else CounterSkin.WINE),mat)
	if compact and unknown:
		for i in 3:
			var at := Vector2(size.x/2-15+i*15,size.y-10)
			draw_circle(at,3,CounterSkin.FADED)
			draw_circle(at,2,CounterSkin.RUBRIC if i in found else Color("#cfb78c"))
	if has_focus() and lens: InventorySkin.corners(self,art_bounds().grow(1),GOLD)
	var known := not unknown or revealed
	var title := "来历待辨"
	if known and not item_id.is_empty():
		title = str(ItemDB.get_item(item_id).name)
	var divider := 24 if compact else 30
	draw_line(Vector2(12,divider),Vector2(size.x-12,divider),Desk.EDGE)
	_line(title,18 if compact else 22,CounterSkin.INK,12 if compact else 14)
	if compact:
		if known:
			_line("预估价值" if revealed else caption,142,MUTED)
			_line(GameState.format_money(EstateBusiness.resale_value(item_id)*quantity),159,CounterSkin.RUBRIC,14)
		elif not found.is_empty():
			var mark := _key_site if lens and _key_site in found else int(found.back())
			_line("物痕 · " + str(MARKS[stock][mark]),148,PAPER)
		else:
			_line("查验物痕",145,MUTED)
		return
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
		_line("已辨痕迹  %d / 3" % found.size(),205,MUTED)
