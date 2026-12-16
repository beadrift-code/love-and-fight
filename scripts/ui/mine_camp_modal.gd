class_name MineCampModal
extends CanvasLayer

signal closed

var at_counter: Callable
var _slots: GridContainer
var _art: TextureRect
var _name: Label
var _destination: Label
var _status: Label
var _balance: HBoxContainer
var _postage: HBoxContainer
var _hold_uid := -1
var _held := 0.0
const POST_HOLD := .36
var _send: Button
var _buy: Button
var _close_btn: Button
var _selected_uid := 0
var _quote := {}


func _ready() -> void:
	layer = 35
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.045,0.04,0.07,0.68)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	center.add_child(panel)
	var body := InventorySkin.column(panel,5)
	var head := InventorySkin.row(body,7)
	InventorySkin.heading(head,"stash","铜牙索道营地").get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_balance = InventorySkin.money_box(head)
	_close_btn = InventorySkin.close_button(head,close_modal,"返回矿道 · Esc")
	InventorySkin.rule(body)
	var halves := InventorySkin.row(body,10)
	var pack := InventorySkin.column(halves,3)
	InventorySkin.heading(pack,"bag","背包",InventorySkin.SILVER)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(208,129)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pack.add_child(scroll)
	_slots = GridContainer.new()
	_slots.columns = 3
	_slots.add_theme_constant_override("h_separation",3)
	_slots.add_theme_constant_override("v_separation",3)
	scroll.add_child(_slots)
	var detail := InventorySkin.column(halves,3)
	detail.custom_minimum_size.x = 193
	_name = InventorySkin.label(detail,"",InventorySkin.GOLD)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_art = InventorySkin.picture(detail,null,Vector2(175,70))
	var recipients := ScrollContainer.new()
	recipients.custom_minimum_size.y = 25
	recipients.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(recipients)
	var address := InventorySkin.row(recipients,4)
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InventorySkin.picture(address,InventorySkin.symbol("stash"),Vector2(12,12),"收件位置")
	_destination = InventorySkin.label(address,"",InventorySkin.SILVER)
	_destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_destination.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var postage_row := InventorySkin.row(detail,5)
	_send = InventorySkin.action(postage_row,"托运",_dispatch,true)
	_send.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send.icon=InventorySkin.symbol("stash")
	_send.button_down.connect(func():
		_hold_uid=_selected_uid
		_held=0.0)
	_send.button_up.connect(_reset_hold.call_deferred)
	_send.focus_exited.connect(_reset_hold)
	_send.mouse_exited.connect(func():
		if not UiFeedback.navigating:_reset_hold())
	_send.draw.connect(func():
		if _held>0: _send.draw_rect(Rect2(2,_send.size.y-4,(_send.size.x-4)*_held/POST_HOLD,2),InventorySkin.GOLD))
	_postage = InventorySkin.money_box(postage_row,MineCamp.POSTAGE)
	InventorySkin.rule(body)
	var supplies := InventorySkin.row(body,5)
	InventorySkin.heading(supplies,"rig","应急包",InventorySkin.SILVER)
	for entry in [["med_bandage",2],["item_lockpick",1]]:
		InventorySkin.picture(supplies,InventorySkin.item_icon(entry[0]),Vector2(22,20),ItemDB.get_item(entry[0]).name)
		InventorySkin.label(supplies,"×%d" % entry[1])
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	supplies.add_child(space)
	_buy = InventorySkin.action(supplies,"购买",_buy_supplies)
	InventorySkin.money_box(supplies,MineCamp.KIT_PRICE)
	_status = InventorySkin.label(body,"",InventorySkin.SAFE)
	_status.custom_minimum_size.y = 14


func open_modal() -> void:
	_selected_uid = 0
	_status.text = ""
	_status.hide()
	_refresh()
	show()
	_focus_primary()


func _focus_primary() -> void:
	for tile in _slots.get_children():
		if tile is Button and tile.is_visible_in_tree() and not tile.disabled:
			tile.grab_focus()
			return
	for btn: Button in [_send, _buy, _close_btn]:
		if btn != null and btn.is_visible_in_tree() and not btn.disabled:
			btn.grab_focus()
			return


func _refresh() -> void:
	var had_slot_focus := false
	for tile in _slots.get_children():
		if tile is Control and tile.has_focus(): had_slot_focus = true
		_slots.remove_child(tile)
		tile.queue_free()
	var stock := GameState.backpack.items.filter(func(it: ItemInstance): return it.searched)
	var val_of := func(it: ItemInstance) -> int: return 0 if it.unit_value() <= 0 else EstateBusiness.valuation(it)
	stock.sort_custom(func(a: ItemInstance,b: ItemInstance): return val_of.call(a) > val_of.call(b))
	var posted := MineCamp.cargo_remaining()==0
	if not stock.is_empty() and GameState.backpack.get_by_uid(_selected_uid) == null: _selected_uid = stock[0].uid
	for item: ItemInstance in stock:
		var tile := ShopOfferTile.new()
		tile.setup({"type":"cargo","item":item.def_id,"name":ItemDB.get_item(item.def_id).name,"qty":item.count,
			"price":val_of.call(item),"color":ItemDB.get_rarity_info(item.display_grade()).color})
		tile.custom_minimum_size = Vector2(61,55)
		tile.set_meta("uid",item.uid)
		tile.disabled = posted
		if posted:
			tile.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			tile.pressed.connect(_select.bind(item.uid))
		_slots.add_child(tile)
	_select(_selected_uid)
	if had_slot_focus and visible: _focus_primary()
	var kit := MineCamp.supply_offer()
	_buy.disabled = not kit.ok
	_buy.tooltip_text = kit.msg if not kit.ok else "绷带 ×2、开锁器 ×1，装入装备袋或背包"
	_buy.accessibility_name = "购买应急包 · " + GameState.format_money(MineCamp.KIT_PRICE)
	InventorySkin.set_money_box(_balance,GameState.gold)


func _select(uid: int) -> void:
	_selected_uid = uid
	var shipment := GameState.raid_shipment
	var posted := MineCamp.cargo_remaining()==0
	for tile: ShopOfferTile in _slots.get_children():
		tile.selected = not posted and int(tile.get_meta("uid")) == uid
	var item := GameState.backpack.get_by_uid(uid)
	_quote = MineCamp.offer(item)
	var id := ""
	var quantity := 0
	var ink := InventorySkin.MUTED
	if posted:
		id = str(shipment.id)
		quantity = int(shipment.count)
		ink = ItemDB.get_rarity_info(int(shipment.grade)).color
	elif item != null:
		id = item.def_id
		quantity = item.count
		ink = ItemDB.get_rarity_info(item.display_grade()).color
	_art.texture = InventorySkin.item_preview(id) if not id.is_empty() else InventorySkin.symbol("bag")
	_name.text = "没有已鉴定货物" if id.is_empty() else str(ItemDB.get_item(id).name)
	if quantity > 1: _name.text += " ×%d" % quantity
	_name.add_theme_color_override("font_color",ink)
	var labels := PackedStringArray()
	for place in (shipment.places if posted else _quote.get("places",[])):
		labels.append(str(place.place) if int(place.count) == 1 else "%s ×%d" % [place.place,place.count])
	var location := "、".join(labels)
	_destination.text = location if posted or _quote.ok else str(_quote.msg)
	_destination.tooltip_text = "收件位置 · " + location if posted or _quote.ok else _destination.text
	_destination.mouse_filter = Control.MOUSE_FILTER_PASS
	_send.text = "已送达" if posted else "托运 · 余 %d 组" % MineCamp.cargo_remaining()
	var fee := int(_quote.get("fee",MineCamp.POSTAGE))
	InventorySkin.set_money_box(_postage,fee)
	if not posted and MineCamp.cargo_remaining()==1: _send.text=Loc.t("按住托运")+" · 1"
	if not posted and _quote.ok: _destination.text+="  ·  "+Loc.t("余款")+" "+GameState.format_money(GameState.gold-fee)
	_send.tooltip_text = "剩余货位 %d/%d · 每组运费 %s · 货值至少 %s" % [MineCamp.cargo_remaining(),MineCamp.cargo_limit(),GameState.format_money(fee),GameState.format_money(MineCamp.MIN_CARGO_VALUE)]
	_send.accessibility_name = _send.text if posted else "托运这组货物 · " + GameState.format_money(fee)
	_postage.visible = not posted
	_send.disabled = posted or not _quote.ok


func _reset_hold() -> void:
	_hold_uid=-1
	_held=0
	_send.queue_redraw()


func _process(delta: float) -> void:
	if _hold_uid<0 or not visible or MineCamp.cargo_remaining()!=1 or not _send.button_pressed: return
	var prev:=_held
	_held=minf(_held+delta,POST_HOLD)
	if prev<POST_HOLD and _held>=POST_HOLD: AudioManager.play_sfx("sfx_safe_lock",-11,.02)
	_send.queue_redraw()


func _dispatch() -> void:
	if _send.disabled: return
	if MineCamp.cargo_remaining()==1 and (_hold_uid!=_selected_uid or _held<POST_HOLD):
		UiFeedback.mark_result(_send,false)
		return
	_reset_hold()
	if not visible or not at_counter.call():
		close_modal()
		return
	var result := MineCamp.dispatch(GameState.backpack.get_by_uid(_selected_uid),_quote)
	_status.text = result.msg
	_status.show()
	_status.add_theme_color_override("font_color",InventorySkin.SAFE if result.ok else InventorySkin.DANGER)
	if result.ok: AudioManager.play_sfx("sfx_bell",-3.0)
	_refresh()


func _buy_supplies() -> void:
	if not visible or not at_counter.call():
		close_modal()
		return
	var result := MineCamp.buy_supplies()
	_status.text = result.msg
	_status.show()
	_status.add_theme_color_override("font_color",InventorySkin.SAFE if result.ok else InventorySkin.DANGER)
	if result.ok: AudioManager.play_sfx("sfx_coin",-4.0)
	_refresh()


func close_modal() -> void:
	if not visible: return
	_reset_hold()
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E,KEY_TAB])):
		close_modal()
		get_viewport().set_input_as_handled()
