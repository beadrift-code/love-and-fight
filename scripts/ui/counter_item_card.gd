extends Control
## The same mounted artwork is used for sale lots and for goods under examination.

const Desk := preload("res://scripts/ui/estate_desk.gd")
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
const FONT := Desk.FONT

const PAPER := CounterSkin.INK
const ART := Rect2(19,12,118,118)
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
	"find_shift_tally",
	"find_heel_plate",
	"find_shift_whistle",
	"find_rail_spike",
	"find_washer_stack",
	"find_worm_pair",
	"find_bread_stamp",
	"find_goblet_marker",
	"find_wax_stamp_handle",
	"find_binding_clasp",
	"find_music_cylinder",
	"find_porcelain_cameo",
	"find_cotter_pin",
	"find_bottle_ticket",
	"find_relay_contact",
	"find_map_dividers",
	"find_date_wheel",
	"find_iris_diaphragm",
	"find_signal_flag",
	"find_rail_waybill",
	"find_semaphore_bolt",
	"find_ticket_roll",
	"find_signal_lens",
	"find_vow_tablet",
	"find_pill_tile",
	"find_gauze_roll",
	"find_eye_cup",
	"find_suture_bobbin",
	"find_ceramic_inhaler",
	"find_apothecary_beam",
	"find_first_rail_spike",
	"find_nightingale_whistle",
	"find_judges_balance",
	"find_ice_courier_baton",
	"find_moonmilk_flask",
	"find_pump_gauge",
	"find_vent_fan",
	"find_charter_engine_model",
	"find_choir_rosette",
	"find_choir_fork",
	"find_exile_crown",
	"find_optics_cap",
	"find_hand_transit",
	"find_opal_raven_mask",
	"find_lamp_wick_lift",
	"find_telegram_key",
	"find_rail_feeler",
	"find_bell_rope_tassel",
	"find_silver_thurible",
	"find_black_tide_pearl",
]
# A loupe can distinguish broad silhouettes before individual marks resolve.
const SHAPES := [
	["find_porter_badge","find_tuition_medal","find_cap_badge","find_shift_tally","find_binding_clasp","find_porcelain_cameo","find_bottle_ticket","find_vow_tablet","find_choir_rosette","find_opal_raven_mask","find_bell_rope_tassel"],
	["find_rook_seal","find_cask_seal","find_spur_gear","find_washer_stack","find_worm_pair","find_bread_stamp","find_wax_stamp_handle","find_date_wheel","find_vent_fan","find_lamp_wick_lift"],
	["find_lens_loupe","find_meridian_compass","find_mourning_locket","find_founder_watch","find_oldmoon_astrolabe","find_shift_whistle","find_goblet_marker","find_iris_diaphragm","find_signal_lens","find_suture_bobbin","find_nightingale_whistle","find_pump_gauge","find_exile_crown","find_optics_cap","find_black_tide_pearl"],
	["find_engine_plate","find_ore_streakplate","find_points_key","find_heel_plate","find_rail_spike","find_cotter_pin","find_relay_contact","find_map_dividers","find_signal_flag","find_rail_waybill","find_semaphore_bolt","find_pill_tile","find_apothecary_beam","find_first_rail_spike","find_ice_courier_baton","find_judges_balance","find_charter_engine_model","find_choir_fork","find_hand_transit","find_telegram_key","find_rail_feeler"],
	["find_theater_opera_lens","find_pilgrim_lantern","relic_chalice","find_rift_goblet","find_music_cylinder","find_ticket_roll","find_gauze_roll","find_eye_cup","find_ceramic_inhaler","find_moonmilk_flask","find_silver_thurible"],
]
const FIRST_HINTS := [
	"薄薄一片。背后有别针吗？",
	"花纹压上去的？看看边缘。",
	"一手就能握住。翻过来瞧瞧。",
	"矿上用的？找找有没有井号。",
	"里头是空的。底下呢？",
]
const FAMILY_HINTS := ["能别在衣襟上，还是挂着用的？","印章，还是机器上的零件？","这么小，倒能随身带着。","矿上用的？也许是工具。","是个容器？也可能只剩个筒。"]
# Observations are indexed by physical feature. Similar features are deliberately shared across lookalikes.
const MARKS := [
	["深刻编号", "磨亮的铜边", "皮革挂耳"],
	["灯与书的浅纹", "磨亮的铜边", "交错的织纹"],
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
	["深刻编号","磨亮的铜边","绳孔缺角"],
	["弧形铁边","密排钉眼","边角崩口"],
	["斜面吹口","窄指孔","褪色挂绳"],
	["方棱平头","磨黑铁柄","锈蚀钉尖"],
	["叠合圆片","磨亮的铜边","中心轴孔"],
	["对合凿点","黄铜齿缘","螺旋槽"],
	["浅刻麦穗","圆形木柄","底部反刻字"],
	["环形扣","磨亮的铜边","交错的织纹"],
	["深色木柄","黄铜箍","底部刻印"],
	["双脚别针","黄铜折页","双排钉眼"],
	["密排凸钉","黄铜筒身","中心轴孔"],
	["瓷面浅纹","磨亮的铜边","皮革挂耳"],
	["开叉针脚","磨黑铁柄","椭圆匙环"],
	["深刻编号","磨亮的铜边","细链挂耳"],
	["对合凿点","薄片弹簧","铆接铜片"],
	["双脚尖端","黄铜转轴","刻度弧线"],
	["深刻编号","黄铜齿缘","中心轴孔"],
	["薄片叠合","黄铜刻环","中央空孔"],
	["褪色布角","磨黑木柄","包边针脚"],
	["班次编号","褪色墨迹","纸角磨损"],
	["螺帽刻印","磨黑铁柄","螺旋槽"],
	["深刻编号","锯齿纸边","中空卷芯"],
	["嵌色镜面","厚玻璃镜片","磨亮的铜边"],
	["灯与书的浅纹","磨亮的铜边","挂绳孔"],
	["浅刻格线","无釉白瓷","边角崩口"],
	["灰白织纹","交错的织纹","中空卷芯"],
	["弧形杯沿","半透杯壁","椭圆底托"],
	["交缠细线","窄轴槽","中心轴孔"],
	["小孔瓷嘴","无釉白瓷","底座瓣纹"],
	["对称刻度","黄铜转轴","悬秤挂耳"],
	["方棱平头","交错的织纹","银钉无锈"],
	["斜面吹口","银色短翅","腹下气孔"],
	["秤钩印泥","黄铜转轴","盘底煤灰"],
	["羽形封帽","中空杖杆","底部封蜡"],
	["小孔瓶嘴","半透杯壁","半幅星图"],
	["刻度弧线", "黄铜转轴", "红针卡在警戒线"],
	["四片薄叶", "磨亮的铜边", "叶尖积灰"],
	["井架横梁", "黄铜转轴", "笼内红蜡封"],
	["四瓣银花", "交错的织纹", "红缎后的别针"],
	["两臂平行", "银柄上的小钟", "叉尖锉平"],
	["冠尖高低错落", "雪花镂孔", "两把银匙的柄"],
	["环形底沿", "磨亮的铜边", "绒布上的圆印"],
	["横置镜筒", "黄铜转轴", "底盘一圈刻度"],
	["鸦首刻面", "层叠的黑羽", "鸦喙泛红光"],
	["铜钮细齿", "磨亮的铜边", "齿间扁灯芯"],
	["黑色圆钮", "黄铜转轴", "右侧触点磨亮"],
	["四片薄叶", "黄铜转轴", "钢片厚薄不一"],
	["绞合绳纹", "交错的织纹", "穗丝散开"],
	["弧形镂孔", "三股吊链", "炉底香灰"],
	["环形底沿", "珠面流彩", "海沟横贯珠面"],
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
	[Vector2(0.32910,0.20968), Vector2(0.76074,0.50000), Vector2(0.35059,0.77859)],
	[Vector2(0.32910,0.20905), Vector2(0.76074,0.50000), Vector2(0.27051,0.75672)],
	[Vector2(0.38574,0.34164), Vector2(0.68262,0.47361), Vector2(0.35059,0.77859)],
	[Vector2(0.35146,0.20605), Vector2(0.61406,0.49902), Vector2(0.37533,0.76465)],
	[Vector2(0.30957,0.15689), Vector2(0.89355,0.47361), Vector2(0.35059,0.77859)],
	[Vector2(0.32910,0.21047), Vector2(0.76074,0.49893), Vector2(0.35059,0.78098)],
	[Vector2(0.29980,0.29167), Vector2(0.74512,0.40919), Vector2(0.35059,0.78098)],
	[Vector2(0.26175,0.14355), Vector2(0.71474,0.45020), Vector2(0.36004,0.78027)],
	[Vector2(0.31543,0.43286), Vector2(0.76074,0.50000), Vector2(0.35059,0.77915)],
	[Vector2(0.32910,0.21007), Vector2(0.76074,0.49826), Vector2(0.34668,0.77951)],
	[Vector2(0.32910,0.20898), Vector2(0.76074,0.49805), Vector2(0.35059,0.77930)],
	[Vector2(0.33009,0.20996), Vector2(0.76082,0.49902), Vector2(0.34957,0.78027)],
	[Vector2(0.32910,0.20968), Vector2(0.74902,0.48240), Vector2(0.46973,0.62903)],
	[Vector2(0.32910,0.20898), Vector2(0.76074,0.49805), Vector2(0.35059,0.77930)],
	[Vector2(0.32910,0.20968), Vector2(0.77832,0.45308), Vector2(0.35059,0.77859)],
	[Vector2(0.32910,0.21092), Vector2(0.67090,0.58137), Vector2(0.13379,0.72270)],
	[Vector2(0.35840,0.16895), Vector2(0.76074,0.49902), Vector2(0.35059,0.78027)],
	[Vector2(0.32910,0.21016), Vector2(0.76074,0.49900), Vector2(0.35059,0.77988)],
	[Vector2(0.32910,0.20968), Vector2(0.76074,0.50000), Vector2(0.37598,0.77859)],
	[Vector2(0.32910,0.20968), Vector2(0.76074,0.50000), Vector2(0.35059,0.77859)],
	[Vector2(0.32910,0.20968), Vector2(0.76074,0.52346), Vector2(0.39746,0.69648)],
	[Vector2(0.32910,0.20968), Vector2(0.76855,0.59384), Vector2(0.35059,0.77859)],
	[Vector2(0.32910,0.20996), Vector2(0.76074,0.49902), Vector2(0.35059,0.78027)],
	[Vector2(0.41987,0.22168), Vector2(0.66132,0.46582), Vector2(0.35363,0.78418)],
	[Vector2(0.32910,0.20968), Vector2(0.76074,0.50000), Vector2(0.35059,0.77859)],
	[Vector2(0.32910,0.20968), Vector2(0.76074,0.50000), Vector2(0.34277,0.75220)],
	[Vector2(0.33013,0.20996), Vector2(0.70406,0.40723), Vector2(0.35363,0.79199)],
	[Vector2(0.32910,0.20968), Vector2(0.71582,0.50000), Vector2(0.35059,0.77859)],
	[Vector2(0.34277,0.22279), Vector2(0.76074,0.50000), Vector2(0.35059,0.77926)],
	[Vector2(0.46973,0.19118), Vector2(0.74707,0.52647), Vector2(0.45996,0.72647)],
	[Vector2(.39721,.21973),Vector2(.62056,.52441),Vector2(.53934,.65723)],
	[Vector2(.36035,.23607),Vector2(.61816,.5176),Vector2(.35254,.81085)],
	[Vector2(.39941,.22329),Vector2(.54004,.55662),Vector2(.36035,.83013)],
	[Vector2(.39796,.21973),Vector2(.61953,.52441),Vector2(.5379,.7041)],
	[Vector2(.39941,.21706),Vector2(.61816,.51944),Vector2(.35254,.81317)],
	[Vector2(0.32799,0.25293),Vector2(0.49038,0.39746),Vector2(0.65919,0.36816)],
	[Vector2(0.76074,0.28755),Vector2(0.48535,0.47530),Vector2(0.62793,0.91601)],
	[Vector2(0.44124,0.54590),Vector2(0.55449,0.10449),Vector2(0.70833,0.27832)],
	[Vector2(0.49707,0.41718),Vector2(0.38965,0.76915),Vector2(0.83105,0.18323)],
	[Vector2(0.57158,0.42676),Vector2(0.50107,0.78223),Vector2(0.41987,0.04590)],
	[Vector2(0.49316,0.21289),Vector2(0.70410,0.58789),Vector2(0.35645,0.83398)],
	[Vector2(0.57910,0.79743),Vector2(0.80957,0.27767),Vector2(0.34863,0.38241)],
	[Vector2(0.86621,0.23375),Vector2(0.26074,0.29874),Vector2(0.50488,0.76834)],
	[Vector2(0.26465,0.41132),Vector2(0.62793,0.27244),Vector2(0.20605,0.69338)],
	[Vector2(0.72949,0.48240),Vector2(0.49707,0.45601),Vector2(0.39160,0.17742)],
	[Vector2(0.87402,0.21289),Vector2(0.38574,0.45117),Vector2(0.68652,0.68945)],
	[Vector2(0.52246,0.39443),Vector2(0.15332,0.81085),Vector2(0.75879,0.72874)],
	[Vector2(0.50000,0.15918),Vector2(0.46333,0.47559),Vector2(0.63692,0.84668)],
	[Vector2(0.41040,0.78223),Vector2(0.38385,0.24902),Vector2(0.51217,0.64551)],
	[Vector2(0.51855,0.67842),Vector2(0.34668,0.20406),Vector2(0.54590,0.34722)],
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
const SCAN_TIME := 0.30
var _polish := 0.0
var _heat := 0.0
var _stop_at := Vector2.ZERO
var _held_direction := Vector2.ZERO
var _repeat_wait := 0.0
var _contact := -1
var _rest := 0.0

func art_bounds() -> Rect2:
	return Rect2(18,39,142,142) if compact else ART
var stock := -1
var _shine := 0.0
var guided := false
var _glint_time := 0.0
var wear := 0
const WEAR := ["边缘磨损","细密擦痕","缝里积灰","一小块污渍"]
const OUTLINES := ["薄片饰物","带纹零件","掌中小件","矿场旧物","中空器物"]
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
	_polish = 0
	_heat = 0
	_rest = 0
	_contact = -1
	_shine = 0.0
	opinion_seed = seed_value
	guided = false
	wear = 0
	stop_scan()
	stock = sample
	item_id = id
	caption = ""
	note = ""
	unknown = sample >= 0 or (compact and id == FirstDay.EGG)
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


func float_lot(clock: float) -> void:
	if not compact:
		_art.position.y = roundf(ART.get_center().y-_art.size.y/2 + 2*sin(clock*2.3))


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


func _mark_uv(index: int) -> Vector2:
	return FirstDay.EGG_SITES[index] if item_id == FirstDay.EGG else SITES[stock][index]


func _site(index: int) -> Vector2:
	return _art.position + _art.size * _mark_uv(index)


func _nearest(at: Vector2, reach: float) -> int:
	var nearest := -1
	for i in 3:
		if i in found: continue
		var gap := at.distance_to(_site(i))
		if gap < reach:
			nearest = i
			reach = gap
	return nearest


func _move_lens(at: Vector2) -> void:
	lens_pos = at.clamp(art_bounds().position,art_bounds().end)
	if spinning and not verifying and (lens_pos.distance_to(_stop_at)>5 or lens_pos.distance_to(_site(pending_mark))>13):
		spinning = false
		elapsed = 0
		pending_mark = -1
	_contact = _nearest(lens_pos,22)
	var revisiting := -1
	for index in found:
		if lens_pos.distance_to(_site(index))<=12: revisiting = index
	if revisiting != _key_site:
		_key_site = revisiting
		queue_redraw()
	_heat = (1.0-smoothstep(6,22,lens_pos.distance_to(_site(_contact)))) if _contact>=0 else 0.0
	_sync_lens()


func examine(at: Vector2) -> void:
	if not lens or revealed or verifying: return
	_move_lens(at)
	if spinning: return
	var nearest := _nearest(lens_pos,12)
	if nearest>=0:
		pending_mark = nearest
		_stop_at = lens_pos
		_begin_scan(false)


func restore_marks(saved: Array) -> void:
	if not unknown: return
	for index in saved:
		if int(index) in [0,1,2] and int(index) not in found: found.append(int(index))
	if not found.is_empty(): _appraise()
	_sync_lens()


func _appraise() -> void:
	opinion = judge(item_id,found,opinion_seed)
	candidates_changed.emit()

static func family_of(id: String) -> int:
	for i in SHAPES.size():
		if id in SHAPES[i]: return i
	return -1


# Broad clues are shared. Cross-checking the third mark reveals the
# specific tooling; looking at the most distinctive point first cannot skip it.
func clue_for(site: int) -> String:
	return observed_clue(item_id,site,found.size(),wear)


static func observed_clue(id: String, site: int, count: int, wear_index: int) -> String:
	if id==FirstDay.EGG: return FirstDay.EGG_MARKS[site]
	if count==3: return MARKS[IDS.find(id)][site]
	if site==0: return OUTLINES[family_of(id)]
	if site==1: return MARKS[IDS.find(id)][1]
	return WEAR[wear_index]


func guide_site() -> int:
	for i in 3:
		var at := (absi(opinion_seed)+i)%3
		if at not in found: return at
	return -1


static func judge(id: String, marks: Array, seed_value: int) -> Dictionary:
	if id==FirstDay.EGG:
		return {"hint":["蓝釉……老冰窖的色。","这铰链能开，里面有东西。","封口完好。您自己定。"][int(marks.back())]} if not marks.is_empty() else {}
	if id not in IDS or marks.is_empty(): return {}
	var family := family_of(id)
	if family < 0: return {}
	if marks.size()==1: return {"hint":FIRST_HINTS[family]}
	if marks.size()==2: return {"hint":FAMILY_HINTS[family],"unsure":false}
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/final" % seed_value).hash()
	if rng.randf() < 0.24: return {"unsure":true}
	var confidence := rng.randi_range(5,7)
	var guess := id
	if rng.randf()>=confidence/10.0:
		var options: Array[String] = []
		for other: String in SHAPES[family]:
			if other==id or not EstateBusiness.possible_parcel(other,GameState.day): continue
			options.append(other)
			for mark in marks:
				if MARKS[IDS.find(other)][mark]==MARKS[IDS.find(id)][mark]: options.append(other)
		if not options.is_empty(): guess = options[rng.randi_range(0,options.size()-1)]
	return {"id":guess,"confidence":confidence,"unsure":false}

func _begin_scan(final_check: bool) -> void:
	verifying = final_check
	spinning = true
	elapsed = 0
	if not final_check: _sync_lens()
	_ring.queue_redraw()

func stop_scan() -> void:
	_cancel_press()
	spinning = false
	verifying = false
	pending_mark = -1
	elapsed = 0
	_ring.queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if _shine > 0:
		_shine = maxf(0,_shine-delta)
		_ring.queue_redraw()
	if lens and not verifying:
		if guided:
			_glint_time += delta
			_ring.queue_redraw()
		if has_focus() and not _held_direction.is_zero_approx():
			_repeat_wait -= delta
			if _repeat_wait<=0:
				_repeat_wait = .065
				_move_lens(lens_pos+_held_direction*6)
		_rest = maxf(0,_rest-delta)
		if _armed and not spinning and _rest<=0: examine(lens_pos)
		if _polish>0:
			_polish = maxf(0,_polish-delta)
			_sync_lens()
	if not spinning: return
	elapsed += delta
	if not verifying: _sync_lens()
	_ring.queue_redraw()
	if elapsed < (1.15 if verifying else SCAN_TIME): return
	var final_check := verifying
	var index := pending_mark
	if final_check: stop_scan()
	else:
		spinning = false
		pending_mark = -1
		elapsed = 0
		_rest = .35
	if final_check:
		reveal()
		_shine = 1.05
		if FirstDay.stage() == "reveal" and item_id == FirstDay.EGG:
			AudioManager.play_sfx("sfx_curio", -5.0, 0.0)
		else:
			AudioManager.play_sfx("sfx_appraised", -7, 0.02)
		verification_finished.emit()
	elif index>=0 and index not in found:
		found.append(index)
		_appraise()
		observed.emit()
		if index not in found: return
		_polish = .57
		_move_lens(lens_pos)
		var clue: String = clue_for(index)
		var pitch := .96 if "铜" in clue or "铁" in clue else 1.0
		AudioManager.play_sfx("sfx_clue", -8, .012, 90, pitch + .07 * (found.size() - 1))
		if not _pointer_press and has_focus() and not Input.get_connected_joypads().is_empty():
			Input.start_joy_vibration(Input.get_connected_joypads()[0],.13,.04,.08)

func _draw_ring() -> void:
	if guided and lens and guide_site()>=0 and not spinning:
		var p := _site(guide_site()).round()
		var radius := 6 + roundi(2*sin(_glint_time*6))
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
			var t: Vector2 = p+dir*radius
			_ring.draw_rect(Rect2(t-Vector2(2,2),Vector2(5,5)),Color("#2f2025"))
			_ring.draw_rect(Rect2(t-Vector2.ONE,Vector2(3,3)),Color("#ffe594"))
	if _shine > 0:
		var t := 1.0-_shine/1.05
		for i in 12:
			var pos := art_bounds().get_center()+Vector2.RIGHT.rotated(TAU*i/12+0.19*t)*(49+28*t)
			var radius := sin(PI*t)*float(2+i%4)
			var gold := Color(1.0,0.86,0.52,sin(PI*t))
			_ring.draw_line(pos-Vector2(radius,0),pos+Vector2(radius,0),gold,1)
			_ring.draw_line(pos-Vector2(0,radius),pos+Vector2(0,radius),gold,1)
	if not verifying:
		if lens or _armed:
			var at := lens_pos.round()
			var r := 26 if _armed else 24
			if _polish>.36: at.x += roundf(sin(_polish*83.0))
			if spinning or _heat>.06:
				var fill := minf(1,elapsed/SCAN_TIME) if spinning else _heat*.08
				_ring.draw_arc(at,r+4,-PI*.5,TAU*fill-PI*.5,48,CounterSkin.CREAM,2)
			if _polish>0 and not found.is_empty():
				var origin := _site(int(found.back()))
				var f := _polish/.57
				for k in 5:
					var tip := origin+Vector2.from_angle(k*TAU/5+.4)*(9+18*(1-f))
					_ring.draw_rect(Rect2(tip.round(),Vector2(2,2)),Color(1,.89,.66,f))
			_ring.draw_arc(at,r+1,0,TAU,64,CounterSkin.INK,4)
			_ring.draw_arc(at,r,0,TAU,64,CounterSkin.GOLD,2)
			_ring.draw_arc(at,r-4,3.6,4.65,12,Color("#fff7dbaf"),1)
			var ink := CounterSkin.CREAM if _heat>0.3 else CounterSkin.GOLD
			for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var point := at + direction * r
				_ring.draw_rect(Rect2(point - Vector2.ONE, Vector2(3,3)), CounterSkin.INK)
				_ring.draw_rect(Rect2(point, Vector2.ONE), ink)
			var sign_x := -1 if at.x > art_bounds().end.x - 22 else 1
			var sign_y := -1 if at.y > art_bounds().end.y - 22 else 1
			for i in range(17, 29):
				var point := at + Vector2(sign_x, sign_y) * i
				_ring.draw_rect(Rect2(point - Vector2.ONE, Vector2(4,4)), CounterSkin.INK)
				_ring.draw_rect(Rect2(point, Vector2(2,2)), ink)
		return
	var at := art_bounds().get_center() if verifying else _site(pending_mark)
	var angle := elapsed*TAU*1.6
	if verifying:
		var scan_y := art_bounds().position.y + art_bounds().size.y * clampf(elapsed/1.15,0,1)
		for i in 8:
			_ring.draw_rect(Rect2(18,scan_y-i,142,1),Color(1,0.84,0.49,0.68/(i+1)))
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
		_material.set_shader_parameter("focus",maxf(_heat*.52,_polish/.57 if not spinning else minf(1,elapsed/SCAN_TIME)))
		_material.set_shader_parameter("gloss",_polish/.57)
		_material.set_shader_parameter("evidence_uv",_mark_uv(int(found.back())) if not found.is_empty() else Vector2(-1,-1))
	queue_redraw()


func _cancel_press() -> void:
	_held_direction = Vector2.ZERO
	if _armed and spinning and not verifying:
		spinning = false
		pending_mark = -1
		elapsed = 0
	_armed = false
	_pointer_press = false
	_material.set_shader_parameter("depressed", false)
	_ring.queue_redraw()
	queue_redraw()


func _arm(at: Vector2, pointer: bool) -> void:
	if _armed: return
	if not lens: toggle_lens()
	_armed = true
	_pointer_press = pointer
	UiFeedback.press_tick()
	_move_lens(at)


func _release(pointer: bool) -> void:
	if _armed and pointer == _pointer_press: _cancel_press()


func _gui_input(event: InputEvent) -> void:
	if not unknown or revealed or verifying: return
	if event is InputEventMouseMotion and (lens or _armed):
		_held_direction = Vector2.ZERO
		_move_lens(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and art_bounds().has_point(event.position):
			grab_focus()
			_arm(event.position, true)
			accept_event()
		elif not event.pressed and _pointer_press:
			_release(true)
			accept_event()
	elif event.is_action("ui_accept"):
		if event.is_action_pressed("ui_accept"): _arm(lens_pos, false)
		elif event.is_action_released("ui_accept"): _release(false)
		accept_event()
	elif lens:
		for action in ["ui_left","ui_right","ui_up","ui_down"]:
			if not event.is_action(action): continue
			var step: Vector2 = {"ui_left":Vector2.LEFT,"ui_right":Vector2.RIGHT,"ui_up":Vector2.UP,"ui_down":Vector2.DOWN}[action]
			if event.is_action_pressed(action) and step!=_held_direction:
				_held_direction = step
				_repeat_wait = .28
				_move_lens(lens_pos+step*10)
			elif event.is_action_released(action) and _held_direction==step:
				_held_direction = Vector2.ZERO
			accept_event()
			break


func _line(words: String, y: int, color := PAPER, font_size := 12) -> void:
	var localized := Loc.t(words)
	var width := size.x - 14
	var measured := FONT.get_string_size(localized, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if measured > width: font_size = maxi(8, floori(font_size * width / measured))
	draw_string(FONT, Vector2(7,y), localized, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _draw() -> void:
	if item_id.is_empty(): return
	if not compact:
		_draw_plinth()
		return
	var known := not unknown or revealed
	var title := str(ItemDB.get_item(item_id).name) if known else "封存旧物"
	draw_rect(Rect2(3,0,172,27),Color("#161e1bd7"))
	_line(title,19,CounterSkin.GOLD,13)
	var center := art_bounds().get_center()
	# Brass turntable. Keep every clue in item UV space, including long narrow items.
	for band in [[81,"#201619"],[80,"#95623d"],[79,"#e3ba73"],[78,"#38261e"],[75,"#142329"],[72,"#233737"]]:
		draw_circle(center,band[0],Color(band[1]))
	for i in 60:
		var v := Vector2.RIGHT.rotated(i*TAU/60)
		draw_line((center+v*77).round(),(center+v*(72 if i%5==0 else 75)).round(),CounterSkin.GOLD)
	for r in [67,54,35]:
		draw_arc(center,r,0,TAU,96,Color("#aaad852a"))
	draw_rect(Rect2(3,193,172,43),Color("#131c19eb"))
	if known:
		_line("基础估值" if revealed else caption,209,CounterSkin.CREAM)
		var value := int(ItemDB.get_item(item_id).sell_value)*quantity if revealed else EstateBusiness.resale_value(item_id,quantity)
		_line(GameState.format_money(value),229,CounterSkin.GOLD,14)
	else:
		var words := "开镜寻找物痕" if not lens else "按住移动 · 停留细看"
		if not found.is_empty():
			var mark := _key_site if lens and _key_site in found else int(found.back())
			words = "物痕 · " + str(clue_for(mark))
		_line(words,211,CounterSkin.CREAM)
		# Keep learned clues visible when the lens moves, including after reloading.
		for i in 3:
			var at := Vector2(71+i*18,225)
			draw_circle(at,4,CounterSkin.INK)
			draw_circle(at,3,CounterSkin.GOLD if i in found else Color("#556660"))
			var rect := Rect2(60*i,248,58,28)
			draw_rect(rect.grow(-1),Color("#cda971") if i in found else Color("#34251d"))
			var name_tag := "·"
			if i in found:
				name_tag = clue_for(i)
			var translated := Loc.t(name_tag)
			var measured := FONT.get_string_size(translated,HORIZONTAL_ALIGNMENT_CENTER,-1,11).x
			draw_string(FONT,rect.position+Vector2(0,18),translated,HORIZONTAL_ALIGNMENT_CENTER,58,clampi(floori(11*58/maxf(measured,1)),8,11),CounterSkin.INK if i in found else CounterSkin.GOLD)


func _draw_plinth() -> void:
	var center := Vector2(78,135)
	for i in 14:
		var width := 87.0 - i*4
		draw_colored_polygon(PackedVector2Array([Vector2(60,-16),Vector2(96,-16),center+Vector2(width,0),center-Vector2(width,0)]),Color(1,0.79,0.51,0.024))
	for i in 6:
		draw_circle(Vector2(78,73),74-i*8,Color(1,0.67,0.35,0.042))
	draw_style_box(CounterSkin.frame(CounterSkin.WINE),Rect2(12,134,132,34))
	for y in [136,162]:
		draw_style_box(CounterSkin.frame(CounterSkin.BRASS),Rect2(8,y,140,8))
	for i in 11:
		var x := 14+i*12
		draw_arc(Vector2(x+4,143),6,0,PI,10,Color("#e2a965"))
	draw_set_transform(center,0,Vector2(1,0.15))
	for band in [[72,"#3b1524"],[71,"#fbd799"],[69,"#a46741"],[66,"#782138"],[60,"#9f3046"],[44,"#60152b"],[27,"#311020"]]:
		draw_circle(Vector2.ZERO,band[0],Color(band[1]))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(CounterSkin.seal(false),Rect2(66,140,24,27),false)
