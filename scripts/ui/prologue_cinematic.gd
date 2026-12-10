class_name PrologueCinematic
extends CanvasLayer
## 电影级五幕互动开场序幕（纯新制画面，零旧素材复用，两处宿命交互 + 严格单 BGM 互斥）：
## 1. 黑屏水滴扩散 →「还要再来一次吗？」→【交互 1：逆转时间】→ 水波时光倒流坍缩成正中亮点
## 2. Match Cut 匹配剪辑 → 夜空亮点急速膨胀成扑面烈焰陨石球 → 极致压迫震屏白屏撞击
## 3. 死寂黑屏 → 暗血红「10:00:00」真实跳动倒计时
## 4. 黑暗中睁开猩红双眸 → 失焦拉焦清晰浮现薇薇安特写 →「我可以借宿一晚上吗？好心人。」→【交互 2：为她开门】
## 5. 黑屏压轴片名「LOVE AND FIGHT」→ 淡入第 1 天灰鸦庄园并恢复庄园配乐

signal finished

const VIEW_W := 640.0
const VIEW_H := 360.0

const SHADER_RIPPLE := preload("res://scripts/effects/prologue_ripple.gdshader")
const SHADER_METEOR := preload("res://scripts/effects/prologue_meteor.gdshader")
const SHADER_FOCUS := preload("res://scripts/effects/prologue_focus.gdshader")
const VIVIAN_CG_PATH := "res://assets/sprites/cutscenes/prologue_vivian_closeup.png"

# 薇薇安特写原画实测双眼 UV 坐标（误差 < 0.001）
const VIVIAN_EYE_L := Vector2(0.4484, 0.3716)
const VIVIAN_EYE_R := Vector2(0.5498, 0.3722)

const GOLD := Color("#edc586")
const BLOOD_RED := Color("#e02235")
const TEXT_WHITE := Color("#f4edf2")
const TEXT_MUTED := Color("#a899ad")

const TOTAL_DUR := 38.0
const GATE1_TIME := 5.2
const GATE2_TIME := 32.0
const GATE1_AUTO_WAIT := 7.0
const GATE2_AUTO_WAIT := 8.0

var _root: Control
var _stage: Control
var _ripple_rect: ColorRect
var _ripple_mat: ShaderMaterial
var _meteor_rect: ColorRect
var _meteor_mat: ShaderMaterial
var _vivian_rect: TextureRect
var _vivian_mat: ShaderMaterial
var _glow_layer: Control
var _glow_tex: Texture2D
var _overlay_fx: Control
var _countdown_lbl: Label
var _sub_lbl: Label
var _prompt_btn: Button
var _title_box: VBoxContainer
var _title_line: Control
var _skip_btn: Button
var _fade_rect: ColorRect

var _bgm_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _fx_players: Array[AudioStreamPlayer] = []

var _time := 0.0
var _real_t := 0.0
var _active := false
var _closing := false
var _audio_on := true
var _prev_bgm_track := ""
var _prev_bgm_db := -9.0
var _fired: Dictionary = {}
var _last_cd_sec := -1
var _cd_pulse := 0.0
var _shake := 0.0
var _gate_active := 0      # 0=无, 1=等待逆转时间, 2=等待为她开门
var _gate_done: Dictionary = {}
var _gate_idle_t := 0.0
var _on_done: Callable = Callable()

# 扑面火星粒子 & 雨丝粒子
var _sparks: Array[Dictionary] = []
var _rain: Array[Dictionary] = []


func _ready() -> void:
	layer = 48
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_particles()
	_build_ui()
	_build_audio()


func _init_particles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	for i in range(64):
		_sparks.append({
			"ang": rng.randf_range(0.0, TAU),
			"r": rng.randf_range(4.0, 260.0),
			"spd": rng.randf_range(120.0, 320.0),
			"sz": rng.randf_range(1.2, 2.8),
			"warm": rng.randf() > 0.25,
		})
	for i in range(85):
		_rain.append({
			"x": rng.randf_range(0.0, VIEW_W + 100.0),
			"y": rng.randf_range(0.0, VIEW_H),
			"len": rng.randf_range(10.0, 22.0),
			"spd": rng.randf_range(260.0, 380.0),
			"alpha": rng.randf_range(0.14, 0.38),
		})


static func _make_soft_glow_tex(sz: int = 128) -> Texture2D:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.8)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_gui_input)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.012, 0.025, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	# 震屏舞台
	_stage = Control.new()
	_stage.size = Vector2(VIEW_W, VIEW_H)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)

	# Phase 1: 水滴波纹与倒流 Shader 层
	_ripple_rect = ColorRect.new()
	_ripple_rect.size = Vector2(VIEW_W, VIEW_H)
	_ripple_rect.color = Color.WHITE
	_ripple_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ripple_mat = ShaderMaterial.new()
	_ripple_mat.shader = SHADER_RIPPLE
	_ripple_rect.material = _ripple_mat
	_stage.add_child(_ripple_rect)

	# Phase 2: 陨石直扑镜头 Shader 层
	_meteor_rect = ColorRect.new()
	_meteor_rect.size = Vector2(VIEW_W, VIEW_H)
	_meteor_rect.color = Color.WHITE
	_meteor_rect.visible = false
	_meteor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meteor_mat = ShaderMaterial.new()
	_meteor_mat.shader = SHADER_METEOR
	_meteor_rect.material = _meteor_mat
	_stage.add_child(_meteor_rect)

	# Phase 4: 薇薇安猩红双眸 + 失焦拉焦特写层
	_vivian_rect = TextureRect.new()
	_vivian_rect.size = Vector2(VIEW_W, VIEW_H)
	_vivian_rect.pivot_offset = Vector2(VIEW_W * 0.5, VIEW_H * 0.42)
	_vivian_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vivian_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_vivian_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vivian_rect.visible = false
	_vivian_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vivian_mat = ShaderMaterial.new()
	_vivian_mat.shader = SHADER_FOCUS
	_vivian_mat.set_shader_parameter("u_eye_left", VIVIAN_EYE_L)
	_vivian_mat.set_shader_parameter("u_eye_right", VIVIAN_EYE_R)
	_vivian_rect.material = _vivian_mat
	_stage.add_child(_vivian_rect)

	# 柔和叠加辉光层（血红倒计时背光，零硬边光圈）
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

	# 火星冲脸 / 雨丝前景粒子层
	_overlay_fx = Control.new()
	_overlay_fx.size = Vector2(VIEW_W, VIEW_H)
	_overlay_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_fx.draw.connect(_draw_overlay_fx)
	_stage.add_child(_overlay_fx)

	# Phase 3: 居中暗血红倒计时
	_countdown_lbl = Label.new()
	_countdown_lbl.text = "10:00:00"
	_countdown_lbl.position = Vector2(0.0, 146.0)
	_countdown_lbl.size = Vector2(VIEW_W, 70.0)
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 44)
	_countdown_lbl.add_theme_color_override("font_color", BLOOD_RED)
	_countdown_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.04, 0.95))
	_countdown_lbl.add_theme_constant_override("outline_size", 5)
	_countdown_lbl.modulate.a = 0.0
	_countdown_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_countdown_lbl)

	# 极简电影字幕（无黑盒、无杂边）
	_sub_lbl = Label.new()
	_sub_lbl.position = Vector2(36.0, 276.0)
	_sub_lbl.size = Vector2(VIEW_W - 72.0, 36.0)
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	_sub_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.015, 0.04, 0.96))
	_sub_lbl.add_theme_constant_override("outline_size", 4)
	_sub_lbl.modulate.a = 0.0
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_sub_lbl)

	# 两处宿命交互按钮（极简暗金描边，平时隐藏）
	_prompt_btn = Button.new()
	_prompt_btn.position = Vector2(VIEW_W * 0.5 - 110.0, 314.0)
	_prompt_btn.size = Vector2(220.0, 26.0)
	_prompt_btn.add_theme_font_size_override("font_size", 11)
	_prompt_btn.add_theme_color_override("font_color", GOLD)
	_prompt_btn.add_theme_color_override("font_hover_color", Color("#fff5df"))
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.06, 0.04, 0.09, 0.72)
	sb_n.border_color = Color(0.93, 0.77, 0.52, 0.65)
	sb_n.set_border_width_all(1)
	sb_n.set_corner_radius_all(2)
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.18, 0.05, 0.09, 0.88)
	sb_h.border_color = GOLD
	_prompt_btn.add_theme_stylebox_override("normal", sb_n)
	_prompt_btn.add_theme_stylebox_override("hover", sb_h)
	_prompt_btn.add_theme_stylebox_override("pressed", sb_h)
	_prompt_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_prompt_btn.visible = false
	_prompt_btn.pressed.connect(_trigger_gate)
	_root.add_child(_prompt_btn)

	# Phase 5: 结尾片名落款 LOVE AND FIGHT
	_title_box = VBoxContainer.new()
	_title_box.position = Vector2(0.0, 134.0)
	_title_box.size = Vector2(VIEW_W, 96.0)
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override("separation", 8)
	_title_box.modulate.a = 0.0
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_box)

	var t_main := Label.new()
	t_main.text = "LOVE AND FIGHT"
	t_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_main.add_theme_font_size_override("font_size", 36)
	t_main.add_theme_color_override("font_color", GOLD)
	t_main.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.04, 1.0))
	t_main.add_theme_constant_override("outline_size", 5)
	t_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_child(t_main)

	_title_line = Control.new()
	_title_line.custom_minimum_size = Vector2(VIEW_W, 12.0)
	_title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_line.draw.connect(_draw_title_filigree)
	_title_box.add_child(_title_line)

	# 右上极淡跳过提示
	_skip_btn = Button.new()
	_skip_btn.text = "跳过 [Esc]"
	_skip_btn.position = Vector2(VIEW_W - 80.0, 8.0)
	_skip_btn.custom_minimum_size = Vector2(70.0, 18.0)
	_skip_btn.add_theme_font_size_override("font_size", 10)
	_skip_btn.modulate.a = 0.48
	_skip_btn.pressed.connect(_request_finish)
	_root.add_child(_skip_btn)

	# 全屏淡入淡出黑幕
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.015, 0.012, 0.025, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade_rect)


func _build_audio() -> void:
	_bgm_player = AudioStreamPlayer.new()
	add_child(_bgm_player)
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
	for ext in ["mp3", "ogg", "wav"]:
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
		return
	for p in _fx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch
			p.volume_db = db + _chan_db("sfx")
			p.play()
			return


func _stop_all_fx() -> void:
	for p in _fx_players:
		p.stop()


func play_prologue(on_done: Callable = Callable()) -> void:
	_on_done = on_done
	if DisplayServer.get_name().contains("headless"):
		_finish_immediately()
		return

	# 彻底停止场景正在播放的全局 BGM 与环境音，避免双背景音乐叠加！
	_prev_bgm_track = AudioManager._current_bgm
	_prev_bgm_db = AudioManager._bgm_base_db
	AudioManager.stop_bgm()
	AudioManager.stop_ambience()

	_audio_on = not AudioManager.muted
	_time = 0.0
	_real_t = 0.0
	_active = true
	_closing = false
	_fired.clear()
	_gate_done.clear()
	_gate_active = 0
	_gate_idle_t = 0.0
	_last_cd_sec = -1
	_cd_pulse = 0.0
	_shake = 0.0

	if _vivian_rect.texture == null and ResourceLoader.exists(VIVIAN_CG_PATH):
		_vivian_rect.texture = load(VIVIAN_CG_PATH) as Texture2D

	visible = true
	_root.modulate.a = 1.0
	_fade_rect.color.a = 1.0
	_prompt_btn.visible = false
	_apply_timeline(0.0, 0.0)

	# 仅播放序幕专属 Lyria 3.5 暗黑哥特原声配乐
	if _audio_on:
		var bgm := _find_stream("res://assets/audio/bgm_prologue")
		if bgm != null:
			_bgm_player.stream = bgm
			_bgm_player.volume_db = -30.0 + _chan_db("bgm")
			_bgm_player.play()
			var btw := create_tween()
			btw.tween_property(_bgm_player, "volume_db", -12.0 + _chan_db("bgm"), 3.0)
		var rain := _find_stream("res://assets/audio/amb_prologue_rain")
		if rain != null:
			_amb_player.stream = rain
			_amb_player.volume_db = -80.0
			_amb_player.play()

	var ftw := create_tween()
	ftw.tween_property(_fade_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE)


func _once(key: String) -> bool:
	if _fired.has(key):
		return false
	_fired[key] = true
	return true


func _trigger_gate() -> void:
	if _gate_active == 0 or _closing:
		return
	var g := _gate_active
	_gate_done[g] = true
	_gate_active = 0
	_gate_idle_t = 0.0
	_prompt_btn.visible = false
	if g == 1:
		# 玩家亲手逆转时间：瞬时微震 + 立即进入水波倒流
		_shake = maxf(_shake, 3.0)
		_time = 5.6
		_once("rewind")
		_play_fx("sfx_prologue_rewind", -1.5, 0.90)
	elif g == 2:
		# 玩家亲手为薇薇安开门：低沉回响切入压轴片名落款
		_play_fx("sfx_prologue_warden", -10.5, 0.78)
		_time = 32.5


func _process(delta: float) -> void:
	if not visible or not _active or _closing:
		return
	var dt := minf(delta, 0.05)
	_real_t += dt

	if _gate_active != 0:
		_gate_idle_t += dt
		var limit := GATE1_AUTO_WAIT if _gate_active == 1 else GATE2_AUTO_WAIT
		if _gate_idle_t >= limit:
			_trigger_gate()
		else:
			_apply_timeline(_time, dt)
			return

	_time += dt
	if not _gate_done.has(1) and _time >= GATE1_TIME and _time < 5.6:
		_time = GATE1_TIME
		_gate_active = 1
		_gate_idle_t = 0.0
	elif not _gate_done.has(2) and _time >= GATE2_TIME and _time < 32.5:
		_time = GATE2_TIME
		_gate_active = 2
		_gate_idle_t = 0.0

	_apply_timeline(_time, dt)
	if _time >= TOTAL_DUR:
		_request_finish()


func _apply_timeline(t: float, dt: float) -> void:
	_ripple_rect.visible = false
	_meteor_rect.visible = false
	_vivian_rect.visible = false
	_countdown_lbl.modulate.a = 0.0
	_sub_lbl.modulate.a = 0.0
	_title_box.modulate.a = 0.0
	_prompt_btn.visible = false

	_shake = maxf(0.0, _shake - dt * 16.0)
	_cd_pulse = maxf(0.0, _cd_pulse - dt * 2.4)

	# ── PHASE 1 (0.0s ~ 9.6s): 黑屏水滴扩散 →「还要再来一次吗？」→【交互 1】→ 水波倒流成亮点 ──
	if t < 9.6:
		_ripple_rect.visible = true
		if t >= 0.4 and _once("drop1"):
			_play_fx("sfx_prologue_drop", -2.5, 0.96)
		if t >= 2.2 and _once("drop2"):
			_play_fx("sfx_prologue_drop", -5.5, 0.84)

		if t < 5.6:
			var p1 := clampf((t - 0.4) / 4.6, 0.0, 1.0)
			var p2 := clampf((t - 2.2) / 3.2, 0.0, 1.0)
			var breath := sin(_real_t * 1.9) * 0.025 if _gate_active == 1 else 0.0
			_ripple_mat.set_shader_parameter("u_radius", ease(p1, 0.55) * 0.74 + breath)
			_ripple_mat.set_shader_parameter("u_radius2", ease(p2, 0.55) * 0.46 - breath * 0.6)
			_ripple_mat.set_shader_parameter("u_intensity", 0.95)
			_ripple_mat.set_shader_parameter("u_pinpoint", 0.0)
			_ripple_mat.set_shader_parameter("u_time", _real_t)

			_sub_lbl.text = "还要再来一次吗？"
			_sub_lbl.modulate.a = _fade_band(t, 1.4, 2.5, 5.4, 5.6)

			if _gate_active == 1:
				_prompt_btn.text = "[ 点击 / 按任意键 · 逆转时间 ]"
				_prompt_btn.visible = true
				_prompt_btn.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_real_t * 3.8))
		else:
			if _once("rewind"):
				_play_fx("sfx_prologue_rewind", -1.5, 0.90)
			var rp := clampf((t - 5.6) / 4.0, 0.0, 1.0)
			var rev := ease(rp, 2.15)
			_ripple_mat.set_shader_parameter("u_radius", lerpf(0.74, 0.0, rev))
			_ripple_mat.set_shader_parameter("u_radius2", lerpf(0.46, 0.0, minf(rev * 1.25, 1.0)))
			_ripple_mat.set_shader_parameter("u_intensity", lerpf(0.95, 1.0, rp))
			_ripple_mat.set_shader_parameter("u_pinpoint", smoothstep(0.68, 1.0, rp))
			_ripple_mat.set_shader_parameter("u_time", 12.0 - t * 2.4)

			_sub_lbl.text = "还要再来一次吗？"
			_sub_lbl.modulate.a = clampf(1.0 - rp * 2.8, 0.0, 1.0)

	# ── PHASE 2 (9.6s ~ 16.0s): Match Cut 陨石直扑镜头 → 极致压迫震屏白屏撞击 ──
	elif t < 16.0:
		_meteor_rect.visible = true
		var mp := clampf((t - 9.6) / 6.0, 0.0, 1.0)
		if _once("approach"):
			_play_fx("sfx_prologue_approach", -1.0, 0.94)
			if _audio_on and _bgm_player.playing:
				create_tween().tween_property(_bgm_player, "volume_db", -5.5 + _chan_db("bgm"), 3.2)
		if t >= 15.45 and _once("impact"):
			_stop_all_fx()
			_play_fx("sfx_prologue_meteor", 2.0, 0.92)
			_shake = 20.0

		var flash := smoothstep(0.91, 1.0, mp)
		if t >= 15.6:
			flash = 1.0
		_meteor_mat.set_shader_parameter("u_progress", mp)
		_meteor_mat.set_shader_parameter("u_time", t - 9.6)
		_meteor_mat.set_shader_parameter("u_flash", flash)

		if mp > 0.25 and t < 15.6:
			_shake = maxf(_shake, pow(mp, 2.5) * 14.5)
		_step_sparks(dt, mp)

	# ── PHASE 3 (16.0s ~ 23.8s): 死寂黑屏 → 暗血红「10:00:00」真实跳动倒计时 ──
	elif t < 23.8:
		if _once("dead_silence"):
			if _audio_on and _bgm_player.playing:
				create_tween().tween_property(_bgm_player, "volume_db", -17.5 + _chan_db("bgm"), 0.5)

		if t >= 17.2 and t < 23.4:
			var cd_t := t - 17.2
			var sec_idx := clampi(int(floor(cd_t)), 0, 6)
			var rem := 36000 - sec_idx
			var hh := rem / 3600
			var mm := (rem % 3600) / 60
			var ss := rem % 60
			_countdown_lbl.text = "%02d:%02d:%02d" % [hh, mm, ss]
			if sec_idx != _last_cd_sec:
				_last_cd_sec = sec_idx
				_cd_pulse = 1.0
				_play_fx("sfx_prologue_countdown", -2.0 + float(sec_idx) * 0.25, 0.92 + float(sec_idx) * 0.02)
			_countdown_lbl.modulate.a = _fade_band(t, 17.2, 17.7, 22.7, 23.4)

	# ── PHASE 4 (23.8s ~ 32.5s): 黑暗睁开猩红双眸 → 失焦拉焦现身薇薇安 →【交互 2】──
	elif t < 32.5:
		_vivian_rect.visible = true
		if _once("eyes_open"):
			_play_fx("sfx_prologue_warden", -7.5, 0.85)
			if _audio_on and _amb_player.playing:
				create_tween().tween_property(_amb_player, "volume_db", -12.5 + _chan_db("sfx"), 1.6)
			if _audio_on and _bgm_player.playing:
				create_tween().tween_property(_bgm_player, "volume_db", -8.0 + _chan_db("bgm"), 2.4)

		var eyes_open := smoothstep(24.0, 26.0, t)
		var reveal := smoothstep(26.3, 29.2, t)
		var blur := 1.0 - smoothstep(26.5, 29.7, t)
		var zoom_p := clampf((t - 26.3) / 6.2, 0.0, 1.0)
		var out_a := 1.0 - smoothstep(32.25, 32.5, t)

		_vivian_rect.scale = Vector2.ONE * lerpf(1.0, 1.055, ease(zoom_p, 0.7))
		_vivian_rect.modulate.a = out_a
		_vivian_mat.set_shader_parameter("u_eyes_open", eyes_open)
		_vivian_mat.set_shader_parameter("u_reveal", reveal)
		_vivian_mat.set_shader_parameter("u_blur", blur)
		_vivian_mat.set_shader_parameter("u_time", _real_t)

		_sub_lbl.text = "「我可以借宿一晚上吗？好心人。」"
		_sub_lbl.modulate.a = _fade_band(t, 29.8, 30.5, 32.25, 32.5)

		if _gate_active == 2:
			_prompt_btn.text = "[ 为她开门 ]"
			_prompt_btn.visible = true
			_prompt_btn.modulate.a = 0.65 + 0.35 * (0.5 + 0.5 * sin(_real_t * 3.4))

		_step_rain(dt)

	# ── PHASE 5 (32.5s ~ 38.0s): 黑屏留白 → 压轴片名落款 LOVE AND FIGHT ──
	else:
		if _once("title_phase"):
			if _audio_on and _amb_player.playing:
				create_tween().tween_property(_amb_player, "volume_db", -80.0, 1.2)
			if _audio_on and _bgm_player.playing:
				create_tween().tween_property(_bgm_player, "volume_db", -7.0 + _chan_db("bgm"), 1.5)
		_title_box.modulate.a = _fade_band(t, 33.2, 34.2, 36.7, 37.8)
		_title_line.queue_redraw()

	# 震屏位移
	if _shake > 0.1:
		_stage.position = Vector2(
			sin(_real_t * 95.0) * _shake * 0.65,
			cos(_real_t * 112.0) * _shake * 0.55
		)
	else:
		_stage.position = Vector2.ZERO

	_glow_layer.queue_redraw()
	_overlay_fx.queue_redraw()


func _step_sparks(dt: float, mp: float) -> void:
	for s in _sparks:
		s["r"] = float(s["r"]) + float(s["spd"]) * (0.5 + mp * 2.6) * dt
		if float(s["r"]) > 380.0:
			s["r"] = fmod(float(s["r"]), 28.0) + 6.0


func _step_rain(dt: float) -> void:
	for d in _rain:
		d["x"] = float(d["x"]) - 65.0 * dt
		d["y"] = float(d["y"]) + float(d["spd"]) * dt
		if float(d["y"]) > VIEW_H + 24.0 or float(d["x"]) < -24.0:
			d["y"] = -14.0
			d["x"] = fmod(float(d["x"]) + VIEW_W + 140.0, VIEW_W + 100.0)


func _draw_glows() -> void:
	if _glow_tex == null:
		return
	# Phase 3 血红倒计时柔和背光（完全无硬边光圈）
	if _time >= 17.2 and _time < 23.4:
		var a := _countdown_lbl.modulate.a * (0.20 + _cd_pulse * 0.22)
		if a > 0.005:
			var rx := 220.0 + _cd_pulse * 32.0
			var ry := 105.0 + _cd_pulse * 18.0
			var rect := Rect2(VIEW_W * 0.5 - rx, VIEW_H * 0.5 - ry, rx * 2.0, ry * 2.0)
			_glow_layer.draw_texture_rect(_glow_tex, rect, false, Color(0.88, 0.08, 0.14, a))


func _draw_overlay_fx() -> void:
	# Phase 2 陨石冲脸火星粒子
	if _time >= 9.6 and _time < 15.6:
		var mp := clampf((_time - 9.6) / 6.0, 0.0, 1.0)
		var center := Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
		for s in _sparks:
			var ang: float = s["ang"]
			var r: float = s["r"]
			var dir := Vector2(cos(ang), sin(ang))
			var p1 := center + dir * r
			var p2 := center + dir * (r + 5.0 + mp * 18.0)
			var col := Color(1.0, 0.65, 0.25, 0.30 + mp * 0.62) if s["warm"] else Color(0.75, 0.90, 1.0, 0.22 + mp * 0.50)
			_overlay_fx.draw_line(p1, p2, col, float(s["sz"]))
	# Phase 4 薇薇安雨夜斜雨丝
	elif _time >= 26.3 and _time < 32.5:
		var rain_a := smoothstep(26.3, 28.5, _time) * (1.0 - smoothstep(32.25, 32.5, _time))
		if rain_a > 0.02:
			for d in _rain:
				var x: float = d["x"]
				var y: float = d["y"]
				var l: float = d["len"]
				_overlay_fx.draw_line(Vector2(x, y), Vector2(x - l * 0.22, y + l), Color(0.72, 0.78, 0.92, float(d["alpha"]) * rain_a), 1.0)


func _draw_title_filigree() -> void:
	var w := _title_line.size.x
	var cx := w * 0.5
	var y := 6.0
	_title_line.draw_line(Vector2(cx - 108.0, y), Vector2(cx - 10.0, y), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 1.0)
	_title_line.draw_line(Vector2(cx + 10.0, y), Vector2(cx + 108.0, y), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 1.0)
	var pts := PackedVector2Array([
		Vector2(cx, y - 3.5), Vector2(cx + 3.5, y),
		Vector2(cx, y + 3.5), Vector2(cx - 3.5, y),
	])
	_title_line.draw_colored_polygon(pts, BLOOD_RED)


static func _fade_band(t: float, in0: float, in1: float, out0: float, out1: float) -> float:
	if t < in0 or t > out1:
		return 0.0
	if t < in1:
		return clampf((t - in0) / maxf(in1 - in0, 0.001), 0.0, 1.0)
	if t > out0:
		return clampf(1.0 - (t - out0) / maxf(out1 - out0, 0.001), 0.0, 1.0)
	return 1.0


func _on_root_gui_input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	if _gate_active != 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_trigger_gate()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_request_finish()
		elif _gate_active != 0 and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			get_viewport().set_input_as_handled()
			_trigger_gate()


func _request_finish() -> void:
	if _closing:
		return
	_closing = true
	_active = false
	_gate_active = 0
	_prompt_btn.visible = false
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	if _bgm_player.playing:
		tw.tween_property(_bgm_player, "volume_db", -50.0, 0.45)
	if _amb_player.playing:
		tw.tween_property(_amb_player, "volume_db", -50.0, 0.45)
	tw.chain().tween_callback(_finish_immediately)


func _finish_immediately() -> void:
	_active = false
	_closing = false
	_gate_active = 0
	visible = false
	_bgm_player.stop()
	_amb_player.stop()
	_stop_all_fx()
	# 序幕彻底结束后，再恢复原本的庄园背景音乐（杜绝双 BGM 叠加）
	if not _prev_bgm_track.is_empty():
		var track := _prev_bgm_track
		var db := _prev_bgm_db
		_prev_bgm_track = ""
		AudioManager.play_bgm(track, db)
	finished.emit()
	if _on_done.is_valid():
		var cb := _on_done
		_on_done = Callable()
		cb.call()
