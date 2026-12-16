extends ColorRect
## Preview both sides of a defeat without mutating the live kit.
const Cargo := preload("res://scripts/ui/raid_cargo.gd")
var _offer: Dictionary
var _gear: Button
var _parts: Button
var _buy: Button
var _back: Button
var _exposure: HBoxContainer
var _saved: HBoxContainer
var _amount: HBoxContainer
var _wallet: HBoxContainer
var _cargo: Cargo
var _notice: Label
var _previous: Control
var _refresh_host: Callable


static func open(host: CanvasLayer,refresh: Callable) -> void:
	if host.has_node("CoverDialog") or not host.visible: return
	var dialog := new()
	dialog.name="CoverDialog"
	dialog._refresh_host=refresh
	host.add_child(dialog)


func _ready() -> void:
	# The equipment doll and its animated layers draw above the pack.
	z_index=40
	color=Color("#100e1cdd")
	process_mode=PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_previous=get_viewport().gui_get_focus_owner()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	preload("res://scripts/ui/style_c.gd").surface(panel,9,8)
	center.add_child(panel)
	var body := InventorySkin.column(panel,6)
	body.custom_minimum_size.x=496
	var title := InventorySkin.row(body,6)
	InventorySkin.menu_caption(InventorySkin.label(title,"阵亡保全",InventorySkin.HEADING))
	InventorySkin.label(title,"赔付一次后失效",InventorySkin.MUTED).size_flags_horizontal=SIZE_EXPAND_FILL
	_wallet=InventorySkin.money_box(title)
	_back=InventorySkin.close_button(title,close_dialog,"返回")
	InventorySkin.rule(body)
	var options := InventorySkin.row(body,8)
	_gear=InventorySkin.action(options,"")
	_parts=InventorySkin.action(options,"")
	for b: Button in [_gear,_parts]:
		b.custom_minimum_size.y=25
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.toggle_mode=true
		b.draw.connect(func():
			if b.disabled:return
			var at := Vector2(5,floorf(b.size.y*.5)-6)
			var ink := InventorySkin.SAFE if b.button_pressed else InventorySkin.MUTED
			b.draw_rect(Rect2(at,Vector2(12,10)),ink,false,1)
			b.draw_line(at+Vector2(1,9),at+Vector2(6,13),ink)
			b.draw_line(at+Vector2(6,13),at+Vector2(11,9),ink)
			if b.button_pressed:
				b.draw_line(at+Vector2(2,4),at+Vector2(5,7),ink,2)
				b.draw_line(at+Vector2(5,7),at+Vector2(10,2),ink,2))
		b.toggled.connect(func(on: bool):
			_preview()
			if is_visible_in_tree():
				AudioManager.play_sfx("sfx_safe_lock",-13,.01,95,1.12 if on else .9)
				preload("res://scripts/ui/style_c.gd").settle(_saved.get_child(0)))
	_cargo=Cargo.new()
	_cargo.custom_minimum_size.y=132
	_cargo.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(_cargo)
	var risk := InventorySkin.row(body,6)
	InventorySkin.label(risk,"损失物资总估值",InventorySkin.SILVER)
	_exposure=InventorySkin.money_box(risk)
	InventorySkin.label(risk,"").size_flags_horizontal=SIZE_EXPAND_FILL
	InventorySkin.label(risk,"减损",InventorySkin.SAFE)
	_saved=InventorySkin.money_box(risk)

	InventorySkin.rule(body)
	var footer := InventorySkin.row(body,8)
	_notice=InventorySkin.label(footer,"",InventorySkin.SILVER)
	_notice.size_flags_horizontal=SIZE_EXPAND_FILL
	_notice.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_notice.mouse_filter=MOUSE_FILTER_PASS
	_amount=InventorySkin.money_box(footer)
	_buy=InventorySkin.action(footer,"确认投保",_purchase,true)
	InventorySkin.menu_caption(_buy)
	_buy.custom_minimum_size=Vector2(92,24)
	_reset()
	get_viewport().gui_focus_changed.connect(_trap)
	_focus_option()


func _focus_option() -> void:
	if not _gear.disabled: _gear.grab_focus()
	elif not _parts.disabled: _parts.grab_focus()
	else: _back.grab_focus()


func _trap(control: Control) -> void:
	if is_visible_in_tree() and not is_ancestor_of(control): _focus_option()


func _reset() -> void:
	_offer=GameState.Cover.quote(GameState.equip_slots)
	InventorySkin.set_money_box(_wallet,GameState.gold)
	_gear.disabled=_offer.gear.is_empty()
	_parts.disabled=_offer.parts.is_empty()
	_gear.set_pressed_no_signal(false)
	_parts.set_pressed_no_signal(false)
	_preview()


func _option(button: Button,title: String,count: int,price: int) -> void:
	InventorySkin.ledger_key(button,button.button_pressed)
	var mark := "     "
	button.text=Loc.t(title)+"  ×%d"%count
	button.text=mark+button.text
	if count>0 and (not button.button_pressed or (_gear.button_pressed and _parts.button_pressed)):
		button.text+="    "+GameState.format_money(price)
	button.tooltip_text=Loc.t(title)+"  ×%d  "%count+GameState.format_money(price)
	button.accessibility_name=button.tooltip_text


func _preview() -> void:
	_option(_gear,"装备",_offer.gear.size(),_offer.gear_cost)
	_option(_parts,"配件",_offer.parts.size(),_offer.part_cost)
	var cost := GameState.Cover.cost(_offer,_gear.button_pressed,_parts.button_pressed)
	var preview := GameState.Cover.new().resolve(false,_gear.button_pressed,_parts.button_pressed)
	_cargo.populate(preview,false,true)
	for grid in _cargo.find_children("*","GridContainer",true,false):
		for cell in grid.get_children():
			if cell.get_index()/grid.columns==(grid.get_child_count()-1)/grid.columns:
				cell.focus_neighbor_bottom=cell.get_path_to(_buy if cost>0 and cost<=GameState.gold else _back)
			if cell.get_index()<grid.columns:
				var option:=_parts if _parts.has_focus() or _gear.disabled else _gear
				if not option.disabled: cell.focus_neighbor_top=cell.get_path_to(option)
	var base := GameState.Cover.new().resolve(false,false,false)
	InventorySkin.set_money_box(_saved,maxi(0,int(base.lost_value)-int(preview.lost_value)))
	InventorySkin.set_money_box(_exposure,preview.lost_value)
	# One currency mark for secondary amounts. The exact mixed-denomination
	# premium stays alongside Confirm and all tooltips retain their breakdown.
	_exposure.get_child(0).text=str(int(preview.lost_value))+"\ued03"
	_saved.get_child(0).text=str(maxi(0,int(base.lost_value)-int(preview.lost_value)))+"\ued03"
	InventorySkin.set_money_box(_amount,cost)
	_amount.visible=cost>0
	_amount.tooltip_text=Loc.t("保费")+" · "+GameState.format_money(cost)
	_saved.get_child(0).add_theme_color_override("font_color",InventorySkin.SAFE)
	_amount.get_child(0).add_theme_color_override("font_color",InventorySkin.GOLD)
	_buy.disabled=cost==0 or cost>GameState.gold
	_message("钱币不足" if cost>GameState.gold else "配件单保 · 弹药与补给不赔",InventorySkin.DANGER if cost>GameState.gold else InventorySkin.SILVER)


func _message(words: String,tone: Color) -> void:
	_notice.text=Loc.t(words)
	_notice.tooltip_text=_notice.text
	_notice.add_theme_color_override("font_color",tone)


func _purchase() -> void:
	if _buy.disabled or not is_visible_in_tree(): return
	var result := GameState.buy_cover(_offer,_gear.button_pressed,_parts.button_pressed,true)
	_reset()
	_message(result.msg,InventorySkin.SAFE if result.ok else InventorySkin.DANGER)
	UiFeedback.result(_wallet,result.ok,"sfx_coin")
	_focus_option()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode in [KEY_E,KEY_I,KEY_TAB]):
		get_viewport().set_input_as_handled()
		close_dialog()


func close_dialog() -> void:
	if not is_inside_tree(): return
	get_viewport().gui_focus_changed.disconnect(_trap)
	get_parent().remove_child(self)
	if _refresh_host.is_valid(): _refresh_host.call()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree(): _previous.grab_focus()
	queue_free()
