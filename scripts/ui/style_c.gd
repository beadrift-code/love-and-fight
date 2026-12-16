extends RefCounted
## Shared ledger surfaces. Never change a control's minimum size on selection.
const GearUI := preload("res://scripts/ui/gear_ui.gd")
const Trim := preload("res://scripts/ui/ledger_trim.gd")
const FACE := Color("#1a1b22")
const EDGE := InventorySkin.Chrome.STEEL
const DIM := Color("#080b12ed")


static func surface(p: PanelContainer, x := 7, y := 6, inset := false) -> void:
	var style := InventorySkin.flat(FACE if inset else InventorySkin.SLATE, InventorySkin.HAIRLINE if inset else EDGE,x,y)
	p.add_theme_stylebox_override("panel",style)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not p.has_meta("ledger_frame"):
		p.set_meta("ledger_frame",true)
		p.draw.connect(func():
			var area := Rect2(Vector2.ZERO,p.size)
			if not inset:
				InventorySkin.step_frame(p,area.grow(-2),InventorySkin.GILT.darkened(.3))
			else:
				InventorySkin.corners(p,area.grow(-1),EDGE))


static func pane(parent: Control, x := 6, y := 5) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	surface(p,x,y,true)
	return p


static func section(parent: Control, words: String) -> Label:
	var row := InventorySkin.row(parent,5)
	for i in 2:
		var line := ColorRect.new()
		line.color = InventorySkin.HAIRLINE
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.custom_minimum_size = Vector2(4,1)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
	var title := InventorySkin.label(row,words,InventorySkin.HEADING)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.move_child(title,1)
	InventorySkin.engrave(title)
	return title


static func field(canvas: Control, box: Rect2, tint := InventorySkin.GILT) -> void:
	canvas.draw_rect(box,InventorySkin.RECESS_C)
	canvas.draw_rect(box.grow(-.5),EDGE,false,1)
	InventorySkin.step_frame(canvas,box.grow(-3),tint.darkened(.22))


static func key(button: Button, active := false) -> void:
	InventorySkin.ledger_key(button,active)
	button.add_theme_color_override("font_hover_color",Color("#fff2ce"))
	button.add_theme_color_override("font_pressed_color",Color("#ebd5a3"))


static func tax_visible() -> bool:
	return not GameState.seen_ending and FirstDay.stage() not in ["briefing","rescue","reunion","tax"]


# Cash already on hand. Unsold finds are never counted as tax reserves.
static func reserves(host: Control, width: int, compact := false) -> VBoxContainer:
	var col := InventorySkin.column(host,2)
	col.custom_minimum_size.x = width
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if compact: col.set_meta("compact",true)
	refresh_reserves(col)
	return col


static func refresh_reserves(col: VBoxContainer) -> void:
	for child in col.get_children():
		col.remove_child(child)
		child.queue_free()
	var due := EstateBusiness.current_tax_target()
	var gap := EstateBusiness.funding_gap()
	var funded := 100 if due<=0 else clampi(floori(100.0*(due-gap)/due),0,100)
	var ink := InventorySkin.SAFE if gap==0 else (InventorySkin.DANGER if EstateBusiness.tax_days_left()<=3 or EstateBusiness.is_overdue() else InventorySkin.HEADING)
	var deadline := Loc.t("距税期 %d 天")%EstateBusiness.tax_days_left()
	if EstateBusiness.tax_due_today(): deadline=Loc.t("今日缴税")
	elif EstateBusiness.is_overdue(): deadline=Loc.t("须补欠税")
	var head := InventorySkin.row(col,2)
	InventorySkin.label(head,deadline,ink).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not col.has_meta("compact"): InventorySkin.label(head,"%d%%"%funded,ink)
	var bar := GearUI.meter(col,ink,4)
	bar.value=funded
	if col.has_meta("compact"):
		bar.mouse_filter=Control.MOUSE_FILTER_PASS
		bar.tooltip_text=Loc.t("应缴")+" "+GameState.format_money(due)+" · %d%%"%funded
		return
	var line := InventorySkin.label(col,Loc.t("应缴")+"  "+GameState.format_money(due),InventorySkin.PAPER)
	line.clip_text=true
	line.mouse_filter=Control.MOUSE_FILTER_PASS
	line.tooltip_text=line.text+"  ·  "+Loc.t("税款还差 %s")%GameState.format_money(gap)


# A brief material response. Superseded previews must not pile up tweens.
static func settle(target: Control) -> void:
	if not target.is_inside_tree(): return
	if target.has_meta("ink_tween"):
		var prior: Tween=target.get_meta("ink_tween")
		if prior and prior.is_valid(): prior.kill()
	target.self_modulate=Color.WHITE
	if AudioManager.reduce_flash: return
	target.self_modulate=Color("#b7bbc5")
	var track:=target.create_tween()
	target.set_meta("ink_tween",track)
	track.tween_property(target,"self_modulate",Color.WHITE,.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func fit_line(label: Label, width: float, start: int, minimum: int) -> void:
	var font:=label.get_theme_font("font")
	var size:=start
	while size>minimum and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
		size-=1
	label.add_theme_font_size_override("font_size",size)


# Navigation is quiet until the player moves to it. Copper marks the current
# destination, ivory brackets track input focus independently.
static func nav(button: Button, active: bool, rail := false) -> void:
	key(button,active)
	for state in ["normal","disabled","hover","pressed","hover_pressed"]:
		var face := StyleBoxFlat.new()
		var live: bool = state!="normal" and state!="disabled"
		face.bg_color = Color("#382f2a") if active else Color.TRANSPARENT
		if state in ["hover","hover_pressed"]: face.bg_color = Color("#35313b")
		if state=="pressed" and not button.toggle_mode: face.bg_color=Color("#67452d")
		face.border_color = Color("#cc9859") if active else (Color("#8d8791") if live else Color.TRANSPARENT)
		face.border_width_left = 2 if rail else 0
		face.border_width_bottom = 0 if rail else 2
		face.content_margin_left = 5
		face.content_margin_right = 5
		face.content_margin_top = 2
		face.content_margin_bottom = 2
		button.add_theme_stylebox_override(state,face)
	button.add_theme_color_override("font_color",InventorySkin.HEADING if active else Color("#b6b7c3"))


static func field_panel(panel: PanelContainer, x: int, y: int) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color=Color("#0e101cdb")
	bg.content_margin_left=x
	bg.content_margin_right=x
	bg.content_margin_top=y
	bg.content_margin_bottom=y
	panel.add_theme_stylebox_override("panel",bg)
	panel.draw.connect(func():
		panel.draw_rect(Rect2(1,panel.size.y-1,panel.size.x-2,1),Color("#7266568a"))
		InventorySkin.corners(panel,Rect2(Vector2.ONE,panel.size-Vector2(2,2)),Color("#ac906686")))
