class_name PrologueCinematic
extends CanvasLayer
## 八幕全屏暗黑哥特像素序幕：
## - Ken Burns 运镜 + 交叉淡化 + 动画电影黑边 + 时间地点字幕卡 + 片名巨幕
## - 每幕事件时间轴（闪白 / 震屏 / 雷击 / 敲门 / 点火 / 血眸苏醒）
## - 配音管线：assets/audio/vo/<vo>.(ogg|wav|mp3) 存在即自动播放、字幕按配音时长同步打字、播完自动翻页
## - 配乐管线：assets/audio/bgm_prologue.* 存在即使用（否则回退 bgm_boss），配音时自动闪避压低

signal finished

const CG_PATHS := {
	"pale_moon": "res://assets/sprites/cutscenes/prologue_01_pale_moon.png",
	"abyss_warden": "res://assets/sprites/cutscenes/prologue_05_abyss_warden.png",
	"father_shaft": "res://assets/sprites/cutscenes/prologue_06_father_shaft.png",
	"church": "res://assets/sprites/cutscenes/prologue_07_church.png",
	"edict_lantern": "res://assets/sprites/cutscenes/prologue_02_edict_lantern.png",
	"ignite_torch": "res://assets/sprites/cutscenes/prologue_03_ignite_torch.png",
	"exiles": "res://assets/sprites/cutscenes/prologue_08_exiles.png",
	"vivian_door": "res://assets/sprites/cutscenes/prologue_04_vivian_door.png",
}

const ANIM_CLIPS := {
	"pale_moon": {"path": "res://assets/sprites/cutscenes/anim_01_pale_moon.png", "cols": 8, "frames": 95, "fps": 12.0, "tail_loop": 24},
	"ignite_torch": {"path": "res://assets/sprites/cutscenes/anim_03_ignite_torch.png", "cols": 8, "frames": 95, "fps": 12.0, "tail_loop": 36},
	"vivian_door": {"path": "res://assets/sprites/cutscenes/anim_04_vivian_door.png", "cols": 8, "frames": 94, "fps": 12.0, "tail_loop": 36},
}
const ANIM_FRAME_W := 320.0
const ANIM_FRAME_H := 180.0

const GOLD := Color("#edc586")
const GOLD_DIM := Color(0.93, 0.77, 0.53, 0.42)
const INK := Color(0.035, 0.028, 0.055, 0.97)
const TEXT_MAIN := Color("#f2ebf0")
const TEXT_MUTED := Color("#b5a4b8")

const TOP_BAR_H := 24.0
const BOT_BAR_H := 86.0
const VIEW_W := 640.0
const VIEW_H := 360.0
const KB_SECONDS := 13.0
const BGM_DB := -7.5
const AMB_OUTDOOR_DB := -11.5
const AMB_INDOOR_DB := -21.0

# 血眸位置（对齐 prologue_05 原画暗处）
const WARDEN_EYES := [
	Vector2(24, 217), Vector2(74, 195), Vector2(90, 220), Vector2(83, 240), Vector2(114, 229),
	Vector2(129, 263), Vector2(169, 232), Vector2(460, 248), Vector2(512, 265), Vector2(526, 222),
	Vector2(533, 238), Vector2(552, 227), Vector2(564, 206), Vector2(600, 196), Vector2(605, 232),
]

var _root: Control
var _stage: Control
var _cg_prev: TextureRect
var _cg_curr: TextureRect
var _curr_anim: Dictionary = {}
var _curr_atlas: AtlasTexture
var _glow_layer: Control
var _glow_tex: Texture2D
var _vfx_layer: Control
var _title_overlay: Control
var _caption_lbl: Label
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _frame_layer: Control
var _subtitle_box: Control
var _portrait_frame: PanelContainer
var _portrait_atlas: AtlasTexture
var _speaker_lbl: Label
var _body_lbl: Label
var _prompt_lbl: Label
var _fade_rect: ColorRect

var _vo_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _fx_players: Array[AudioStreamPlayer] = []

var _beats: Array[Dictionary] = []
var _idx := 0
var _beat_time := 0.0
var _crossfade_t := 1.0
var _crossfade_dur := 0.9
var _typing_chars := 0.0
var _type_speed := 30.0
var _full_text := ""
var _type_done := false
var _vo_len := 0.0
var _vo_done_t := -1.0
var _fired: Dictionary = {}
var _torch_ignited := false
var _flash_alpha := 0.0
var _flash_color := Color.WHITE
var _shake := 0.0
var _lightning_alpha := 0.0
var _next_lightning_t := 2.4
var _bars_t := 0.0
var _closing := false
var _audio_on := true
var _on_done: Callable = Callable()

var _rain: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _ash: Array[Dictionary] = []
var _motes: Array[Dictionary] = []


func _ready() -> void:
	layer = 48
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_particles()
	_build_ui()
	_build_audio()


# ------------------------------------------------------------------ setup
func _init_particles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90711
	for i in range(110):
		_rain.append({"x": rng.randf_range(0.0, VIEW_W + 120.0), "y": rng.randf_range(TOP_BAR_H, VIEW_H - BOT_BAR_H),
			"len": rng.randf_range(8.0, 22.0), "spd": rng.randf_range(260.0, 400.0), "alpha": rng.randf_range(0.16, 0.46)})
	for i in range(36):
		_embers.append({"x": rng.randf_range(405.0, 472.0), "y": rng.randf_range(TOP_BAR_H + 14.0, 175.0),
			"vx": rng.randf_range(-16.0, 14.0), "vy": rng.randf_range(-44.0, -18.0), "sz": rng.randf_range(1.2, 2.5), "phase": rng.randf_range(0.0, TAU)})
	for i in range(46):
		_ash.append({"x": rng.randf_range(0.0, VIEW_W), "y": rng.randf_range(TOP_BAR_H, VIEW_H - BOT_BAR_H),
			"vx": rng.randf_range(-6.0, 6.0), "vy": rng.randf_range(-26.0, -8.0), "sz": rng.randf_range(1.0, 2.4), "phase": rng.randf_range(0.0, TAU)})
	for i in range(40):
		_motes.append({"x": rng.randf_range(0.0, VIEW_W), "y": rng.randf_range(TOP_BAR_H, VIEW_H - BOT_BAR_H),
			"vx": rng.randf_range(-7.0, 7.0), "vy": rng.randf_range(-10.0, -3.0), "sz": rng.randf_range(1.0, 2.2), "phase": rng.randf_range(0.0, TAU)})


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(8, int(roundf(float(size) * 0.78))))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_gui_input)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.016, 0.035, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	# 震屏作用于整个画面舞台（原画 + 特效），黑边与字幕保持稳定
	_stage = Control.new()
	_stage.size = Vector2(VIEW_W, VIEW_H)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)
	_cg_prev = _make_cg_rect()
	_stage.add_child(_cg_prev)
	_cg_curr = _make_cg_rect()
	_stage.add_child(_cg_curr)
	_glow_tex = _make_soft_glow_tex(128)
	_glow_layer = Control.new()
	_glow_layer.size = Vector2(VIEW_W, VIEW_H)
	_glow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_layer.material = add_mat
	_glow_layer.draw.connect(_draw_glows)
	_stage.add_child(_glow_layer)
	_vfx_layer = Control.new()
	_vfx_layer.size = Vector2(VIEW_W, VIEW_H)
	_vfx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_layer.draw.connect(_draw_vfx)
	_stage.add_child(_vfx_layer)

	# 片名巨幕
	_title_overlay = Control.new()
	_title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.modulate.a = 0.0
	_root.add_child(_title_overlay)
	var tbox := VBoxContainer.new()
	tbox.position = Vector2(0, 92)
	tbox.size = Vector2(VIEW_W, 110)
	tbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tbox.add_theme_constant_override("separation", 6)
	tbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(tbox)
	var t_main := _label(tbox, "LOVE AND FIGHT", 40, GOLD)
	t_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_main.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.06, 1.0))
	t_main.add_theme_constant_override("outline_size", 6)
	t_main.add_theme_color_override("font_shadow_color", Color(0.85, 0.15, 0.22, 0.55))
	t_main.add_theme_constant_override("shadow_offset_x", 0)
	t_main.add_theme_constant_override("shadow_offset_y", 3)
	var t_sub := _label(tbox, "灰  鸦  纪  事   ·   序  幕", 12, Color("#e8dbe4"))
	t_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08, 1.0))
	t_sub.add_theme_constant_override("outline_size", 4)

	# 电影黑边（开场从 0 展开）
	_top_bar = ColorRect.new()
	_top_bar.color = INK
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_bar)
	_bot_bar = ColorRect.new()
	_bot_bar.color = INK
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bot_bar)
	_frame_layer = Control.new()
	_frame_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_layer.draw.connect(_draw_cinema_frame)
	_root.add_child(_frame_layer)

	# 时间地点字幕卡（画面内左上）
	_caption_lbl = _label(_root, "", 10, Color("#ead9c2"))
	_caption_lbl.position = Vector2(16, TOP_BAR_H + 8)
	_caption_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05, 1.0))
	_caption_lbl.add_theme_constant_override("outline_size", 4)

	var top_lbl := _label(_root, "灰鸦领地纪事 · 序幕", 10, TEXT_MUTED)
	top_lbl.position = Vector2(14, 5)
	var skip := Button.new()
	skip.text = "跳过 [Esc]"
	skip.position = Vector2(VIEW_W - 82, 2)
	skip.custom_minimum_size = Vector2(72, 19)
	skip.add_theme_font_size_override("font_size", 8)
	skip.pressed.connect(_request_finish)
	_root.add_child(skip)

	# 底部字幕
	_subtitle_box = MarginContainer.new()
	_subtitle_box.position = Vector2(18, VIEW_H - BOT_BAR_H + 8)
	_subtitle_box.size = Vector2(VIEW_W - 36, BOT_BAR_H - 16)
	_subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_subtitle_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_box.add_child(row)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.visible = false
	_portrait_frame.custom_minimum_size = Vector2(54, 66)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.08, 0.06, 0.12, 1.0)
	psb.border_color = GOLD
	psb.set_border_width_all(1)
	psb.set_content_margin_all(2)
	_portrait_frame.add_theme_stylebox_override("panel", psb)
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_frame)
	var prect := TextureRect.new()
	prect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_atlas = AtlasTexture.new()
	prect.texture = _portrait_atlas
	_portrait_frame.add_child(prect)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_speaker_lbl = _label(head, "", 12, GOLD)
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_lbl = _label(head, "", 10, GOLD)
	_body_lbl = _label(col, "", 12, TEXT_MAIN)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.02, 0.015, 0.035, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade_rect)


func _make_cg_rect() -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size = Vector2(VIEW_W, VIEW_H)
	return tr


func _build_audio() -> void:
	_vo_player = AudioStreamPlayer.new()
	add_child(_vo_player)
	_bgm_player = AudioStreamPlayer.new()
	add_child(_bgm_player)
	_bgm_player.finished.connect(func():
		if visible and not _closing and _audio_on and _bgm_player.stream != null:
			_bgm_player.play())
	_amb_player = AudioStreamPlayer.new()
	add_child(_amb_player)
	_amb_player.finished.connect(func():
		if visible and not _closing and _audio_on and _amb_player.stream != null:
			_amb_player.play())
	for i in range(6):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_fx_players.append(p)


static func _find_stream(base: String) -> AudioStream:
	for ext in ["ogg", "wav", "mp3"]:
		var p := "%s.%s" % [base, ext]
		if ResourceLoader.exists(p):
			return load(p) as AudioStream
	return null


func _chan_db(kind: String) -> float:
	var lin := AudioManager.master_vol * (AudioManager.bgm_vol if kind == "bgm" else AudioManager.sfx_vol)
	return -80.0 if lin <= 0.001 else linear_to_db(lin)


func _play_fx(sfx_name: String, db: float, pitch: float = 1.0) -> void:
	if not _audio_on:
		return
	var stream := _find_stream("res://assets/audio/" + sfx_name)
	if stream == null:
		stream = _find_stream("res://assets/audio/%s_01" % sfx_name)
	if stream == null:
		return
	for p in _fx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch
			p.volume_db = db + _chan_db("sfx")
			p.play()
			return


# ------------------------------------------------------------------ beats
func _beat_configs() -> Array[Dictionary]:
	return [
		{"cg": "pale_moon", "vfx": "pale_moon", "caption": "旧历 0 年 · 灰脊山谷", "amb_db": -16.0,
			"zoom_from": 1.16, "zoom_to": 1.03, "pan_from": Vector2(0, -10), "pan_to": Vector2(-8, 4),
			"events": [[0.32, "fx", "sfx_prologue_meteor", -2.5, 1.0], [0.35, "impact", 0.95, 9.5]]},
		{"cg": "abyss_warden", "vfx": "abyss_warden", "caption": "永夜矿渊 · 最深处", "amb_db": -26.0,
			"zoom_from": 1.02, "zoom_to": 1.14, "pan_from": Vector2(0, 8), "pan_to": Vector2(0, -6), "title_at": 1.95,
			"events": [[1.85, "fx", "sfx_prologue_warden", -2.0, 1.0], [1.95, "impact_red", 0.78, 7.0]]},
		{"cg": "father_shaft", "vfx": "father_shaft", "caption": "十年前 · 三号竖井", "amb_db": -19.0,
			"zoom_from": 1.12, "zoom_to": 1.02, "pan_from": Vector2(-14, 0), "pan_to": Vector2(10, 2),
			"events": [[0.85, "fx", "sfx_bell", -14.0, 0.85]]},
		{"cg": "church", "vfx": "church", "caption": "如今 · 暗月庄园门前", "amb_db": AMB_OUTDOOR_DB,
			"zoom_from": 1.03, "zoom_to": 1.12, "pan_from": Vector2(6, 6), "pan_to": Vector2(-6, -4),
			"events": [[0.22, "lightning", 0.62, 6.5], [0.24, "fx", "sfx_prologue_thunder", -3.0, 1.0],
				[4.2, "lightning", 0.30, 2.2], [4.25, "fx", "sfx_prologue_thunder", -11.0, 0.95]]},
		{"cg": "edict_lantern", "vfx": "edict_lantern", "caption": "灰鸦古堡 · 大厅", "amb_db": AMB_INDOOR_DB,
			"zoom_from": 1.09, "zoom_to": 1.02, "pan_from": Vector2(-10, 2), "pan_to": Vector2(8, -3),
			"events": []},
		{"cg": "ignite_torch", "vfx": "ignite_torch", "caption": "", "amb_db": AMB_INDOOR_DB,
			"zoom_from": 1.03, "zoom_to": 1.11, "pan_from": Vector2(6, 6), "pan_to": Vector2(-6, -6),
			"events": [[0.38, "fx", "sfx_prologue_ignite", -2.5, 1.0], [0.42, "ignite"], [0.44, "impact_gold", 0.56, 3.8]]},
		{"cg": "exiles", "vfx": "exiles", "caption": "同一夜 · 断崖", "amb_db": AMB_OUTDOOR_DB,
			"zoom_from": 1.14, "zoom_to": 1.02, "pan_from": Vector2(-10, -6), "pan_to": Vector2(8, 4),
			"events": [[1.55, "lightning", 0.32, 2.2], [1.60, "fx", "sfx_prologue_thunder", -10.5, 0.96]]},
		{"cg": "vivian_door", "vfx": "vivian_door", "caption": "", "amb_db": -14.0,
			"zoom_from": 1.08, "zoom_to": 1.02, "pan_from": Vector2(10, -4), "pan_to": Vector2(-4, 2), "portrait_frame": 3,
			"events": [[0.08, "fx", "sfx_prologue_knock3", -2.0, 1.0], [0.14, "knock"], [0.48, "knock"], [0.82, "knock"],
				[2.55, "lightning", 0.34, 2.0], [2.60, "fx", "sfx_prologue_thunder", -10.0, 0.98]]},
	]


func _build_prologue_beats() -> Array[Dictionary]:
	var raw := NarrativeDB.PROLOGUE_STEPS
	var configs := _beat_configs()
	var out: Array[Dictionary] = []
	for i in range(raw.size()):
		var step: Dictionary = raw[i].duplicate(true)
		var cfg: Dictionary = configs[mini(i, configs.size() - 1)]
		for k in cfg.keys():
			step[k] = cfg[k]
		out.append(step)
	return out


func play_prologue(on_done: Callable = Callable()) -> void:
	_on_done = on_done
	if DisplayServer.get_name().contains("headless"):
		_finish_immediately()
		return
	_audio_on = not AudioManager.muted
	_beats = _build_prologue_beats()
	_closing = false
	_bars_t = 0.0
	visible = true
	_fade_rect.modulate.a = 1.0
	_cg_prev.texture = null
	_cg_prev.modulate.a = 0.0

	AudioManager.stop_bgm()
	AudioManager.stop_ambience()
	if _audio_on:
		var bgm := _find_stream("res://assets/audio/bgm_prologue")
		if bgm == null:
			bgm = _find_stream("res://assets/audio/bgm_boss")
		if bgm != null:
			_bgm_player.stream = bgm
			_bgm_player.volume_db = -40.0
			_bgm_player.play()
			create_tween().tween_property(_bgm_player, "volume_db", BGM_DB + _chan_db("bgm"), 2.5)
		var amb := _find_stream("res://assets/audio/amb_prologue_rain")
		if amb == null:
			amb = _find_stream("res://assets/audio/amb_harbor")
		if amb != null:
			_amb_player.stream = amb
			_amb_player.volume_db = -20.0 + _chan_db("bgm")
			_amb_player.play()

	_enter_beat(0, true)
	create_tween().tween_property(_fade_rect, "modulate:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _enter_beat(index: int, first: bool = false) -> void:
	if index >= _beats.size():
		_request_finish()
		return
	_idx = index
	_beat_time = 0.0
	_fired.clear()
	_torch_ignited = false
	_lightning_alpha = 0.0
	_next_lightning_t = 3.0
	_vo_done_t = -1.0

	var beat: Dictionary = _beats[_idx]
	var cg_key := str(beat.get("cg", ""))
	if not first and _cg_curr.texture != null:
		if _cg_curr.texture is AtlasTexture:
			var snap := AtlasTexture.new()
			snap.atlas = (_cg_curr.texture as AtlasTexture).atlas
			snap.region = (_cg_curr.texture as AtlasTexture).region
			_cg_prev.texture = snap
		else:
			_cg_prev.texture = _cg_curr.texture
		_cg_prev.position = _cg_curr.position
		_cg_prev.size = _cg_curr.size
		_cg_prev.modulate = Color(_cg_curr.modulate.r, _cg_curr.modulate.g, _cg_curr.modulate.b, 1.0)
		_crossfade_t = 0.0
	else:
		_crossfade_t = 1.0

	_curr_anim = {}
	var anim_cfg: Dictionary = ANIM_CLIPS.get(cg_key, {})
	if not anim_cfg.is_empty() and ResourceLoader.exists(str(anim_cfg.path)):
		var sheet := load(str(anim_cfg.path)) as Texture2D
		if sheet != null:
			_curr_anim = anim_cfg
			_curr_atlas = AtlasTexture.new()
			_curr_atlas.atlas = sheet
			_curr_atlas.region = Rect2(0.0, 0.0, ANIM_FRAME_W, ANIM_FRAME_H)
			_cg_curr.texture = _curr_atlas
	if _curr_anim.is_empty():
		var path: String = str(CG_PATHS.get(cg_key, ""))
		var tex: Texture2D = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
		_cg_curr.texture = tex
	_cg_curr.modulate = Color(1, 1, 1, 0.0 if _crossfade_t < 1.0 else 1.0)
	_apply_ken_burns(0.0)

	_caption_lbl.text = str(beat.get("caption", ""))
	_caption_lbl.modulate.a = 0.0
	_speaker_lbl.text = str(beat.get("speaker", ""))
	_speaker_lbl.add_theme_color_override("font_color", Color(str(beat.get("color", "#edc586"))))
	_full_text = str(beat.get("text", ""))
	_body_lbl.text = _full_text
	_body_lbl.visible_characters = 0
	_typing_chars = 0.0
	_type_done = false

	var ppath: String = str(beat.get("portrait", ""))
	if ppath != "" and ResourceLoader.exists(ppath):
		_portrait_atlas.atlas = load(ppath) as Texture2D
		_portrait_atlas.region = Rect2(float(int(beat.get("portrait_frame", 0))) * 128.0, 0.0, 128.0, 160.0)
		_portrait_frame.visible = true
	else:
		_portrait_frame.visible = false

	# 纯音乐 + 电影音效模式（不播语音），打字机流畅推进
	_vo_player.stop()
	_vo_len = 0.0
	var delay := 0.55 if first else 0.32
	_type_speed = 28.0
	_typing_chars = -delay * _type_speed

	_prompt_lbl.text = ("踏入灰鸦庄园 [Space] ▸" if _idx >= _beats.size() - 1 else "继续 [Space] ▸")
	_prompt_lbl.modulate.a = 0.0
	_frame_layer.queue_redraw()


func _start_vo(for_idx: int) -> void:
	if for_idx == _idx and not _closing and _vo_player.stream != null:
		_vo_player.play()


func _apply_ken_burns(progress: float) -> void:
	var beat: Dictionary = _beats[_idx]
	var t := clampf(progress, 0.0, 1.0)
	var e := t * t * (3.0 - 2.0 * t)
	var has_anim := not _curr_anim.is_empty()
	var z := lerpf(1.01, 1.04, e) if has_anim else lerpf(float(beat.get("zoom_from", 1.02)), float(beat.get("zoom_to", 1.09)), e)
	var pan: Vector2 = Vector2.ZERO if has_anim else (beat.get("pan_from", Vector2.ZERO) as Vector2).lerp(beat.get("pan_to", Vector2.ZERO) as Vector2, e)
	var sz := Vector2(VIEW_W * z, VIEW_H * z)
	_cg_curr.size = sz
	_cg_curr.position = (Vector2(VIEW_W, VIEW_H) - sz) * 0.5 + pan


func _step_anim_clip() -> void:
	if _curr_anim.is_empty() or _curr_atlas == null:
		return
	var total := int(_curr_anim.frames)
	var cols := int(_curr_anim.cols)
	var fps := float(_curr_anim.fps)
	var raw_f := int(floor(_beat_time * fps))
	var f_idx := raw_f
	if raw_f >= total:
		var tail := mini(int(_curr_anim.get("tail_loop", 24)), total - 1)
		var span := maxi(1, tail - 1)
		var over := (raw_f - (total - 1)) % (span * 2)
		var offset := over if over <= span else (span * 2 - over)
		f_idx = clampi((total - 1) - offset, 0, total - 1)
	_curr_atlas.region = Rect2(float(f_idx % cols) * ANIM_FRAME_W, float(f_idx / cols) * ANIM_FRAME_H, ANIM_FRAME_W, ANIM_FRAME_H)


# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if not visible:
		return
	_bars_t = minf(1.0, _bars_t + delta / 1.4)
	_layout_bars()
	if _closing:
		return
	_beat_time += delta
	var beat: Dictionary = _beats[_idx]
	var mode := str(beat.get("vfx", ""))

	if _crossfade_t < 1.0:
		_crossfade_t = minf(1.0, _crossfade_t + delta / _crossfade_dur)
		var ce := _crossfade_t * _crossfade_t * (3.0 - 2.0 * _crossfade_t)
		_cg_curr.modulate.a = ce
		_cg_prev.modulate.a = 1.0 - ce
	_apply_ken_burns(_beat_time / KB_SECONDS)
	_step_anim_clip()

	# 事件时间轴
	var events: Array = beat.get("events", [])
	for i in range(events.size()):
		var ev: Array = events[i]
		if _fired.has(i) or _beat_time < float(ev[0]):
			continue
		_fired[i] = true
		_fire_event(ev)

	# 片名巨幕
	var title_at := float(beat.get("title_at", -1.0))
	if title_at >= 0.0:
		var tt := _beat_time - title_at
		var ta := 0.0
		if tt > 0.0:
			ta = smoothstep(0.0, 0.5, tt) * (1.0 - smoothstep(4.2, 5.6, tt))
		_title_overlay.modulate.a = ta
		_title_overlay.scale = Vector2.ONE
	else:
		_title_overlay.modulate.a = maxf(0.0, _title_overlay.modulate.a - delta * 2.5)

	# 时间地点卡
	_caption_lbl.modulate.a = smoothstep(0.6, 1.4, _beat_time) * (1.0 - smoothstep(5.5, 6.5, _beat_time))

	# 点火亮度
	if mode == "ignite_torch":
		var b := 0.5 if not _torch_ignited else lerpf(1.26, 1.0, clampf((_beat_time - 0.42) / 0.6, 0.0, 1.0))
		_cg_curr.modulate.r = b
		_cg_curr.modulate.g = b * (0.94 if _torch_ignited else 0.92)
		_cg_curr.modulate.b = b * (0.86 if _torch_ignited else 1.06)
	elif mode == "father_shaft":
		var f := 0.9 + 0.04 * sin(_beat_time * 1.3)
		_cg_curr.modulate.r = f
		_cg_curr.modulate.g = f
		_cg_curr.modulate.b = f * 1.04
	else:
		_cg_curr.modulate.r = 1.0
		_cg_curr.modulate.g = 1.0
		_cg_curr.modulate.b = 1.0

	# 随机远雷
	if mode in ["church", "exiles", "vivian_door", "pale_moon"]:
		_next_lightning_t -= delta
		if _next_lightning_t <= 0.0:
			_lightning_alpha = maxf(_lightning_alpha, 0.16)
			_next_lightning_t = randf_range(4.5, 7.5)
			_play_fx("sfx_prologue_thunder", -14.0, randf_range(0.88, 1.04))

	_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.8)
	_lightning_alpha = maxf(0.0, _lightning_alpha - delta * 2.6)
	_shake = maxf(0.0, _shake - delta * 14.0)
	var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake if _shake > 0.05 else Vector2.ZERO
	_stage.position = off.round()

	_step_particles(delta, mode)
	_glow_layer.queue_redraw()
	_vfx_layer.queue_redraw()

	# 室外/室内雨声动态混音 + 史诗配乐保真输出
	if _audio_on and _amb_player.playing:
		var amb_target := float(beat.get("amb_db", AMB_INDOOR_DB)) + _chan_db("bgm")
		_amb_player.volume_db = lerpf(_amb_player.volume_db, amb_target, clampf(delta * 2.5, 0.0, 1.0))
	if _audio_on and _bgm_player.playing and _beat_time > 2.5:
		var bgm_target := BGM_DB + _chan_db("bgm")
		_bgm_player.volume_db = lerpf(_bgm_player.volume_db, bgm_target, clampf(delta * 2.0, 0.0, 1.0))

	# 打字机
	if not _type_done:
		_typing_chars += delta * _type_speed
		var shown := clampi(int(_typing_chars), 0, _full_text.length())
		_body_lbl.visible_characters = shown
		if shown >= _full_text.length():
			_type_done = true
	else:
		_prompt_lbl.modulate.a = 0.55 + 0.45 * sin(_beat_time * 3.8)

	# 有配音：播完 1.3 秒自动翻页
	if _vo_len > 0.0 and _vo_done_t >= 0.0 and _type_done and _beat_time - _vo_done_t > 1.3:
		_go_next()


func _fire_event(ev: Array) -> void:
	match str(ev[1]):
		"fx":
			_play_fx(str(ev[2]), float(ev[3]), float(ev[4]))
		"impact":
			_flash_color = Color(0.92, 0.97, 1.0)
			_flash_alpha = float(ev[2])
			_shake = float(ev[3])
		"impact_red":
			_flash_color = Color(1.0, 0.36, 0.40)
			_flash_alpha = float(ev[2])
			_shake = float(ev[3])
		"impact_gold":
			_flash_color = Color(1.0, 0.78, 0.40)
			_flash_alpha = float(ev[2])
			_shake = float(ev[3])
		"lightning":
			_lightning_alpha = float(ev[2])
			_shake = maxf(_shake, float(ev[3]))
		"knock":
			_shake = maxf(_shake, 3.5)
		"ignite":
			_torch_ignited = true


func _layout_bars() -> void:
	var e := 1.0 - pow(1.0 - _bars_t, 3.0)
	var th := TOP_BAR_H * e
	var bh := BOT_BAR_H * e
	_top_bar.position = Vector2.ZERO
	_top_bar.size = Vector2(VIEW_W, th)
	_bot_bar.position = Vector2(0, VIEW_H - bh)
	_bot_bar.size = Vector2(VIEW_W, bh)
	_subtitle_box.modulate.a = smoothstep(0.7, 1.0, _bars_t)
	_frame_layer.modulate.a = smoothstep(0.8, 1.0, _bars_t)


func _step_particles(delta: float, mode: String) -> void:
	if mode in ["edict_lantern", "vivian_door", "church", "exiles"]:
		var mul := 0.6 if mode == "edict_lantern" else 1.15
		for r in _rain:
			r.x -= float(r.spd) * 0.28 * mul * delta
			r.y += float(r.spd) * mul * delta
			if float(r.y) > VIEW_H - BOT_BAR_H:
				r.y = TOP_BAR_H - randf_range(4.0, 30.0)
				r.x = randf_range(0.0, VIEW_W + 120.0)
	if mode == "ignite_torch" and _torch_ignited:
		for e in _embers:
			e.x += (float(e.vx) + sin(_beat_time * 2.5 + float(e.phase)) * 9.0) * delta
			e.y += float(e.vy) * delta
			if float(e.y) < TOP_BAR_H:
				e.y = randf_range(108.0, 162.0)
				e.x = randf_range(412.0, 466.0)
	if mode in ["abyss_warden", "pale_moon"]:
		for a in _ash:
			a.x += (float(a.vx) + sin(_beat_time * 1.7 + float(a.phase)) * 5.0) * delta
			a.y += float(a.vy) * delta
			if float(a.y) < TOP_BAR_H:
				a.y = VIEW_H - BOT_BAR_H
				a.x = randf_range(0.0, VIEW_W)
	if mode in ["edict_lantern", "father_shaft"]:
		for m in _motes:
			m.x += (float(m.vx) + sin(_beat_time * 1.4 + float(m.phase)) * 4.0) * delta
			m.y += float(m.vy) * delta
			if float(m.y) < TOP_BAR_H:
				m.y = VIEW_H - BOT_BAR_H - 4.0
				m.x = randf_range(0.0, VIEW_W)


static func _make_soft_glow_tex(sz: int = 128) -> Texture2D:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.8)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _glow(pos: Vector2, r: float, col: Color, a: float) -> void:
	if _glow_tex == null or a <= 0.002:
		return
	var rect := Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	_glow_layer.draw_texture_rect(_glow_tex, rect, false, Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0)))


func _draw_glows() -> void:
	if _beats.is_empty():
		return
	var mode := str(_beats[_idx].get("vfx", ""))
	var t := _beat_time
	match mode:
		"pale_moon":
			_glow(Vector2(320, 212), 145.0, Color(0.42, 0.85, 1.0), 0.22 + 0.08 * sin(t * 2.1))
		"abyss_warden":
			var beat_pulse := pow(maxf(0.0, sin(t * 2.6)), 6.0)
			_glow(Vector2(324, 138), 165.0, Color(0.75, 0.90, 1.0), 0.14 + 0.14 * beat_pulse)
			_glow(Vector2(324, 138), 90.0, Color(1.0, 0.28, 0.36), 0.08 + 0.20 * beat_pulse)
			for i in range(WARDEN_EYES.size()):
				var open := smoothstep(0.6 + i * 0.11, 0.9 + i * 0.11, t)
				if open <= 0.0:
					continue
				var blink := 0.75 + 0.25 * sin(t * 3.0 + i)
				_glow(WARDEN_EYES[i] + Vector2(2, 1), 11.0, Color(1.0, 0.15, 0.18), 0.28 * open * blink)
		"father_shaft":
			var dying := 0.14 + 0.07 * sin(t * 7.0) * sin(t * 2.3)
			_glow(Vector2(205, 152), 62.0, Color(1.0, 0.70, 0.34), maxf(0.0, dying))
			_glow(Vector2(429, 200), 140.0, Color(0.45, 0.62, 0.92), 0.10 + 0.04 * sin(t * 0.9))
		"church":
			var f1 := 0.22 + 0.06 * sin(t * 9.1) + 0.03 * sin(t * 17.3)
			_glow(Vector2(210, 126), 74.0, Color(1.0, 0.56, 0.18), f1)
			_glow(Vector2(388, 174), 64.0, Color(1.0, 0.56, 0.18), f1 * 0.9)
		"edict_lantern":
			var fl := 0.20 + 0.045 * sin(t * 5.6) + 0.022 * sin(t * 13.1)
			_glow(Vector2(196, 178), 145.0, Color(1.0, 0.68, 0.28), fl)
		"ignite_torch":
			if _torch_ignited:
				var flare := maxf(0.0, 1.0 - (t - 0.42) / 0.6)
				var fk := 0.24 + 0.05 * sin(t * 8.2) + 0.03 * sin(t * 17.5)
				_glow(Vector2(438, 118), 195.0, Color(1.0, 0.58, 0.18), fk + flare * 0.38)
		"exiles":
			var beacon := 0.28 + 0.08 * sin(t * 2.2)
			_glow(Vector2(198, 102), 54.0 + 6.0 * sin(t * 2.2), Color(1.0, 0.76, 0.32), beacon)
			_glow(Vector2(410, 214), 48.0, Color(0.42, 0.92, 1.0), 0.16 + 0.06 * sin(t * 3.1))
			_glow(Vector2(512, 221), 30.0, Color(0.58, 0.78, 1.0), 0.18 + 0.05 * sin(t * 4.0))
		"vivian_door":
			var fv := 0.20 + 0.04 * sin(t * 6.4) + 0.02 * sin(t * 14.2)
			_glow(Vector2(52, 108), 170.0, Color(1.0, 0.62, 0.24), fv)


func _draw_rain(x_min: float, x_max: float, y_min: float, y_max: float, alpha_mul: float) -> void:
	for r in _rain:
		if float(r.x) < x_min or float(r.x) > x_max or float(r.y) < y_min or float(r.y) > y_max:
			continue
		var p1 := Vector2(r.x, r.y)
		_vfx_layer.draw_line(p1, p1 + Vector2(-float(r.len) * 0.3, float(r.len)), Color(0.76, 0.84, 0.99, float(r.alpha) * alpha_mul), 1.0)


func _draw_vfx() -> void:
	if _beats.is_empty():
		return
	var mode := str(_beats[_idx].get("vfx", ""))
	var t := _beat_time
	match mode:
		"pale_moon":
			for a in _ash:
				var tw := 0.35 + 0.45 * sin(t * 2.4 + float(a.phase))
				_vfx_layer.draw_rect(Rect2(Vector2(a.x, a.y), Vector2(a.sz, a.sz)), Color(0.84, 0.93, 1.0, tw * 0.55))
		"abyss_warden":
			for i in range(WARDEN_EYES.size()):
				var open := smoothstep(0.6 + i * 0.11, 0.9 + i * 0.11, t)
				if open <= 0.0:
					continue
				var p: Vector2 = WARDEN_EYES[i]
				var blink := 0.75 + 0.25 * sin(t * 3.0 + i)
				_vfx_layer.draw_rect(Rect2(p, Vector2(2, 1)), Color(1.0, 0.35, 0.32, open * blink))
				_vfx_layer.draw_rect(Rect2(p + Vector2(4, 0), Vector2(2, 1)), Color(1.0, 0.35, 0.32, open * blink))
			for a in _ash:
				var gl := 0.4 + 0.5 * sin(t * 4.0 + float(a.phase))
				_vfx_layer.draw_rect(Rect2(Vector2(a.x, a.y), Vector2(a.sz, a.sz)), Color(1.0, 0.42, 0.30, gl * 0.6))
		"father_shaft":
			for i in range(5):
				var sy := fmod(t * 9.0 + i * 11.0, 55.0)
				_vfx_layer.draw_circle(Vector2(214 + sin(t * 1.2 + i) * 3.0, 138 - sy), 2.0 + sy * 0.06, Color(0.8, 0.82, 0.88, 0.16 * (1.0 - sy / 55.0)))
			for m in _motes:
				var tw := 0.3 + 0.4 * sin(t * 2.0 + float(m.phase))
				_vfx_layer.draw_rect(Rect2(Vector2(m.x, m.y), Vector2(m.sz, m.sz)), Color(0.75, 0.82, 0.95, tw * 0.35))
		"church":
			_draw_rain(0, VIEW_W + 120, 0, VIEW_H, 0.85)
		"edict_lantern":
			_draw_rain(268, 372, 26, 162, 0.6)
			for m in _motes:
				var tw := 0.3 + 0.4 * sin(t * 2.0 + float(m.phase))
				_vfx_layer.draw_rect(Rect2(Vector2(m.x, m.y), Vector2(m.sz, m.sz)), Color(1.0, 0.86, 0.55, tw * 0.45))
		"ignite_torch":
			if _torch_ignited:
				for e in _embers:
					var g := 0.55 + 0.45 * sin(t * 6.0 + float(e.phase))
					_vfx_layer.draw_rect(Rect2(Vector2(e.x, e.y), Vector2(e.sz, e.sz)), Color(1.0, 0.76, 0.28, g * 0.88))
		"exiles":
			_draw_rain(0, VIEW_W + 120, 0, VIEW_H, 0.8)
		"vivian_door":
			_draw_rain(286, 568, 0, VIEW_H, 0.82)

	if _lightning_alpha > 0.005:
		_vfx_layer.draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.84, 0.9, 1.0, _lightning_alpha))
	if _flash_alpha > 0.005:
		_vfx_layer.draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha))
	# 暗角
	for i in range(6):
		var a := (6 - i) * 0.045
		var pad := float(i) * 5.0
		_vfx_layer.draw_rect(Rect2(0, TOP_BAR_H + pad, VIEW_W, 5), Color(0.02, 0.015, 0.04, a))
		_vfx_layer.draw_rect(Rect2(0, VIEW_H - BOT_BAR_H - pad - 5.0, VIEW_W, 5), Color(0.02, 0.015, 0.04, a * 1.25))
		_vfx_layer.draw_rect(Rect2(pad, 0, 5, VIEW_H), Color(0.02, 0.015, 0.04, a * 0.8))
		_vfx_layer.draw_rect(Rect2(VIEW_W - pad - 5.0, 0, 5, VIEW_H), Color(0.02, 0.015, 0.04, a * 0.8))


func _draw_cinema_frame() -> void:
	_frame_layer.draw_line(Vector2(0, TOP_BAR_H), Vector2(VIEW_W, TOP_BAR_H), GOLD_DIM, 1.0)
	_frame_layer.draw_line(Vector2(0, VIEW_H - BOT_BAR_H), Vector2(VIEW_W, VIEW_H - BOT_BAR_H), GOLD_DIM, 1.0)
	var cx := VIEW_W * 0.5
	var by := VIEW_H - BOT_BAR_H
	_frame_layer.draw_colored_polygon(PackedVector2Array([Vector2(cx, by - 3), Vector2(cx + 4, by), Vector2(cx, by + 3), Vector2(cx - 4, by)]), GOLD)
	var total := _beats.size()
	var start_x := VIEW_W - 18.0 - float(total - 1) * 11.0
	for i in range(total):
		var px := start_x + float(i) * 11.0
		var py := VIEW_H - 10.0
		var r := 3.2 if i == _idx else 2.2
		var col := GOLD if i == _idx else (Color(0.8, 0.7, 0.55, 0.55) if i < _idx else Color(0.45, 0.4, 0.52, 0.45))
		_frame_layer.draw_colored_polygon(PackedVector2Array([Vector2(px, py - r), Vector2(px + r, py), Vector2(px, py + r), Vector2(px - r, py)]), col)


# ------------------------------------------------------------------ input / flow
func _advance() -> void:
	if _closing:
		return
	if not _type_done:
		_body_lbl.visible_characters = _full_text.length()
		_typing_chars = float(_full_text.length())
		_type_done = true
		return
	_go_next()


func _go_next() -> void:
	_play_fx("sfx_ui_click", -10.0, 0.9)
	_enter_beat(_idx + 1, false)


func _request_finish() -> void:
	if _closing:
		return
	_closing = true
	_vo_player.stop()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_fade_rect, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(_bgm_player, "volume_db", -60.0, 0.9)
	tw.tween_property(_amb_player, "volume_db", -60.0, 0.9)
	tw.chain().tween_callback(_finish_immediately)


func _finish_immediately() -> void:
	_bgm_player.stop()
	_amb_player.stop()
	_vo_player.stop()
	visible = false
	_closing = false
	AudioManager.play_bgm("bgm_hub", -9.0)
	var cb := _on_done
	_on_done = Callable()
	finished.emit()
	if cb.is_valid():
		cb.call()


func _on_root_gui_input(event: InputEvent) -> void:
	if visible and not _closing and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			_advance()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_request_finish()
			get_viewport().set_input_as_handled()
