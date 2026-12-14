extends ColorRect
## Preview both sides of a defeat without mutating the live kit.
const Cargo := preload("res://scripts/ui/raid_cargo.gd")
var _offer: Dictionary
var _gear: Button
var _parts: Button
var _buy: Button
var _back: Button
var _exposure: HBoxContainer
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
	center.add_child(panel)
	var body := InventorySkin.column(panel,6)
	body.custom_minimum_size.x=496
	var title := InventorySkin.row(body,6)
	InventorySkin.menu_caption(InventorySkin.heading(title,"safe","阵亡保全"))
	InventorySkin.label(title,"赔付一次后失效",InventorySkin.GOLD).size_flags_horizontal=SIZE_EXPAND_FILL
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
		b.toggled.connect(func(_on: bool): _preview())
	_cargo=Cargo.new()
	_cargo.custom_minimum_size.y=162
	_cargo.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(_cargo)
	var risk := InventorySkin.row(body,6)
	InventorySkin.label(risk,"损失物资总估值",InventorySkin.DANGER)
	_exposure=InventorySkin.money_box(risk)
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
	InventorySkin.Chrome.key(button,button.button_pressed,true)
	var mark := "◆ " if button.button_pressed else "◇ "
	button.text=Loc.t(title)+"  ×%d"%count
	if count>0: button.text=mark+button.text+"    "+GameState.format_money(price)


func _preview() -> void:
	_option(_gear,"待保装备",_offer.gear.size(),_offer.gear_cost)
	_option(_parts,"待保配件",_offer.parts.size(),_offer.part_cost)
	var cost := GameState.Cover.cost(_offer,_gear.button_pressed,_parts.button_pressed)
	var preview := GameState.Cover.new().resolve(false,_gear.button_pressed,_parts.button_pressed)
	_cargo.populate(preview,false,true)
	InventorySkin.set_money_box(_exposure,preview.lost_value)
	InventorySkin.set_money_box(_amount,cost)
	_amount.visible=cost>0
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
