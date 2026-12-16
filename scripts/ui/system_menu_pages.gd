extends VBoxContainer
## Main menu and pause share the same tabs, mixer controls and input rules.

var actions: VBoxContainer
var settings: VBoxContainer
var tabs: Array[Button] = []
var sliders := {}
var readings := {}
var settings_open := false
var _languages := {}
var _resolution: OptionButton
var _caps: Label
var _front_caption := ""
var _front_focus: Control
var _reading: Button
var _drag_channel := ""


func _ready() -> void:
	get_window().size_changed.connect(_on_window_resized)


func _on_window_resized() -> void:
	if settings_open and is_instance_valid(_resolution): _refresh_display()


func _device_tabs(pad: bool) -> void:
	if _caps: _caps.visible=pad
	tabs[0].text = ("LB  " if pad else "") + Loc.t(_front_caption)
	tabs[1].text = Loc.t("设置") + ("  RB" if pad else "")


func build(front_caption: String) -> void:
	_front_caption = front_caption
	add_theme_constant_override("separation",8)
	var strip := InventorySkin.row(self,4)
	for caption in [front_caption,"设置"]:
		var button := InventorySkin.action(strip,caption)
		button.tooltip_text = "设置 · RB" if not tabs.is_empty() else front_caption + " · LB"
		button.toggle_mode = true
		button.button_pressed = tabs.is_empty()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 22
		preload("res://scripts/ui/style_c.gd").nav(button,tabs.is_empty())
		button.pressed.connect(set_page.bind(not tabs.is_empty()))
		tabs.append(button)
	UiFeedback.input_family_changed.connect(_device_tabs)
	_device_tabs(UiFeedback.active_pad >= 0)
	InventorySkin.rule(self)
	actions = InventorySkin.column(self,4)
	settings = InventorySkin.column(self,6)
	for channel: String in ["master","bgm","sfx"]:
		_add_fader(channel,{"master":"主音量","bgm":"音乐","sfx":"音效"}[channel])
	_add_display_row()
	var line := InventorySkin.row(settings,6)
	InventorySkin.menu_caption(InventorySkin.label(line,"对白与引导字号"))
	_reading = InventorySkin.action(line,"",func(): UiFeedback.set_reading_level((UiFeedback.reading_level+1)%3))
	_reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.tooltip_text = "目标、交互和对话"
	_caps=InventorySkin.label(self,"[A] "+Loc.t("确定")+"    [B] "+Loc.t("返回"),InventorySkin.SILVER)
	_caps.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_caps.visible=UiFeedback.active_pad>=0
	_caps.add_theme_font_size_override("font_size",9)
	UiFeedback.reading_changed.connect(_preview_reading)
	_preview_reading()
	_add_language_row()
	settings.hide()
	refresh_volumes()


func _preview_reading() -> void:
	_reading.text = Loc.t(["标准","大号","特大"][UiFeedback.reading_level])
	_reading.tooltip_text = Loc.t("目标、交互和对话")
	InventorySkin.menu_caption(_reading,UiFeedback.reading_size(11))


func restore_front(fallback: Control = null) -> void:
	if is_instance_valid(_front_focus) and _front_focus.is_visible_in_tree() and not (_front_focus is Button and _front_focus.disabled):
		_front_focus.grab_focus()
	elif fallback: fallback.grab_focus()
	else: tabs[0].grab_focus()


func set_page(to_settings: bool, audible := true) -> void:
	var changed := settings_open != to_settings
	if not audible: _front_focus = null
	if to_settings and changed:
		var focus := get_viewport().gui_get_focus_owner()
		if focus and actions.is_ancestor_of(focus): _front_focus = focus
	if changed and not _drag_channel.is_empty():
		AudioManager.save_volumes()
		_drag_channel = ""
	settings_open = to_settings
	for i in tabs.size(): preload("res://scripts/ui/style_c.gd").nav(tabs[i],i==int(to_settings))
	tabs[0].set_pressed_no_signal(not to_settings)
	tabs[1].set_pressed_no_signal(to_settings)
	actions.visible = not to_settings
	settings.visible = to_settings
	if to_settings:
		refresh_volumes()
		_refresh_display()
		for key: String in ["reduce_shake","reduce_flash"]:
			_sync_switch(key)
	if changed and audible:
		AudioManager.play_sfx("sfx_page",-6.0,0.045)
		if to_settings: tabs[1].grab_focus()
		else: restore_front()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventJoypadButton or not event.pressed: return
	if event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		set_page(event.button_index == JOY_BUTTON_RIGHT_SHOULDER)
		get_viewport().set_input_as_handled()


func _add_fader(channel: String, caption: String) -> void:
	var line := InventorySkin.row(settings,6)
	var label := InventorySkin.label(line,caption)
	InventorySkin.menu_caption(label)
	label.custom_minimum_size.x = 38
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(98,21)
	slider.focus_mode = Control.FOCUS_ALL
	slider.step = 1
	slider.tick_count = 11
	slider.accessibility_name = caption
	slider.tooltip_text = caption + " · 拖动或左右调节"
	line.add_child(slider)
	InventorySkin.metal_slider(slider)
	var value := InventorySkin.label(line,"",InventorySkin.GOLD)
	InventorySkin.menu_caption(value)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 32
	sliders[channel] = slider
	readings[channel] = value
	slider.gui_input.connect(func(event: InputEvent):
		if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			slider.value += 5 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -5
			slider.accept_event()
		elif event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
			slider.value += 5 if event.keycode == KEY_RIGHT else -5
			slider.accept_event())
	slider.draw.connect(func():
		if slider.has_focus():
			InventorySkin.corners(slider,Rect2(Vector2.ZERO,slider.size),InventorySkin.GOLD))
	var sync_light:=func():
		slider.self_modulate=Color.WHITE if slider.has_focus() or (slider.is_inside_tree() and slider.get_viewport().gui_get_hovered_control()==slider) else Color("#babcc9")
		slider.queue_redraw()
	for signal_ in [slider.focus_entered,slider.focus_exited,slider.mouse_entered,slider.mouse_exited]:
		signal_.connect(sync_light)
	sync_light.call()
	slider.value_changed.connect(_adjust.bind(channel))
	slider.drag_started.connect(func(): _drag_channel = channel)
	slider.drag_ended.connect(func(changed: bool):
		_drag_channel = ""
		if changed: AudioManager.save_volumes())


func _add_display_row() -> void:
	var line := InventorySkin.row(settings,6)
	var caption := InventorySkin.label(line,"画面尺寸　F11")
	InventorySkin.menu_caption(caption)
	_resolution = OptionButton.new()
	_resolution.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resolution.custom_minimum_size.y = 22
	_resolution.accessibility_name = caption.text
	_resolution.tooltip_text = "按 F11 切换 720p 和 1080p。"
	InventorySkin.menu_caption(_resolution)
	InventorySkin.Chrome.key(_resolution)
	InventorySkin.style_item_menu(_resolution.get_popup(),InventorySkin.WELL,InventorySkin.LINE,InventorySkin.GOLD)
	for size: Vector2i in UiFeedback.WINDOW_SIZES:
		_resolution.add_item("%d × %d" % [size.x,size.y])
	line.add_child(_resolution)
	_resolution.get_popup().about_to_popup.connect(_refresh_display)
	_resolution.item_selected.connect(func(index: int):
		if not UiFeedback.apply_window_size(UiFeedback.WINDOW_SIZES[index]): _refresh_display()
		_resolution.grab_focus())


func _refresh_display() -> void:
	for i in UiFeedback.WINDOW_SIZES.size():
		var size: Vector2i = UiFeedback.WINDOW_SIZES[i]
		_resolution.set_item_disabled(i,not UiFeedback.fits_screen(size))
	_resolution.select(UiFeedback.WINDOW_SIZES.find(get_window().size))
	if _resolution.selected < 0:
		_resolution.text = "%d × %d" % [get_window().size.x,get_window().size.y]


func _sync_switch(key: String) -> void:
	var button := settings.find_child(key,true,false) as Button
	var on := bool(AudioManager.get(key))
	button.set_pressed_no_signal(on)
	button.icon=InventorySkin.Chrome.icon("switch_on" if on else "switch_off")


func _add_language_row() -> void:
	var block := InventorySkin.column(settings, 4)
	var options := InventorySkin.row(block,4)
	var label := InventorySkin.label(options, "战斗演出")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key: String in ["reduce_shake","reduce_flash"]:
		var button := InventorySkin.action(options,"减震" if key=="reduce_shake" else "弱闪",func():
			AudioManager.set(key,not bool(AudioManager.get(key)))
			_sync_switch(key)
			AudioManager.save_volumes())
		button.name = key
		button.tooltip_text = "减轻画面震动" if key == "reduce_shake" else "降低闪光亮度"
		InventorySkin.menu_caption(button)
		button.custom_minimum_size = Vector2(60,20)
		button.toggle_mode = true
		_sync_switch(key)
	InventorySkin.menu_caption(label)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_child(grid)
	for pair in [["zh", "简体中文"], ["zh_tw", "繁體中文"], ["en", "English"], ["ja", "日本語"]]:
		var code: String = pair[0]
		var title: String = pair[1]
		var b := InventorySkin.action(grid, title, func(): _pick_lang(code))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 20
		b.name="Language_"+code
		InventorySkin.menu_caption(b)
		_languages[code]=b
	_show_language(Loc.lang)
	Loc.language_changed.connect(_show_language)


func _show_language(active: String) -> void:
	for code: String in _languages:
		var button: Button=_languages[code]
		button.set_pressed_no_signal(active==code)
		button.icon=InventorySkin.Chrome.icon("check") if active==code else null


func _pick_lang(target: String) -> void:
	# A second press on the current language does not emit language_changed.
	if target==Loc.lang: _show_language(target)
	else: Loc.set_language(target)
	AudioManager.play_sfx("sfx_ui_click", -7.0, 0.04)


func refresh_volumes() -> void:
	for channel: String in sliders:
		var amount := roundi(float(AudioManager.get(channel+"_vol"))*100)
		sliders[channel].set_value_no_signal(amount)
		readings[channel].text = "%d%%" % amount


func _adjust(amount: float, channel: String) -> void:
	var level := amount / 100.0
	AudioManager.set_volumes(level if channel=="master" else AudioManager.master_vol,
		level if channel=="bgm" else AudioManager.bgm_vol,
		level if channel=="sfx" else AudioManager.sfx_vol, _drag_channel != channel)
	readings[channel].text = "%d%%" % roundi(amount)
	AudioManager.play_sfx("sfx_menu_tune",-7.0,0.0,65,0.76+level*0.52)
