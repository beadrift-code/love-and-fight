extends CanvasLayer
signal closed
var cart: Node2D
var buy: Button
var rob: Button
var purse: HBoxContainer
var fee: HBoxContainer
var terms: Label
var route: Label
var itinerary: Label
var shelf: HBoxContainer
var guild: Label
var watch: Label
var panel: Control
var armed := false

func _ready() -> void:
	layer=35
	hide()
	var shade := ColorRect.new()
	shade.color=Color(.035,.04,.085,.7)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel=InventorySkin.panel()
	center.add_child(panel)
	var body := InventorySkin.column(panel,7)
	var head := InventorySkin.row(body,6)
	InventorySkin.picture(head,cart.GUILD,Vector2(23,23))
	route=InventorySkin.label(head,"",InventorySkin.GOLD)
	route.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	purse=InventorySkin.money_box(head)
	InventorySkin.close_button(head,close_modal,"返回矿道 · Esc")
	InventorySkin.rule(body)
	var display := InventorySkin.row(body,11)
	var coach := InventorySkin.column(display,4)
	InventorySkin.picture(coach,cart.COACH,Vector2(112,48))
	shelf=InventorySkin.row(coach,3)
	var offer := InventorySkin.column(display,5)
	var parties := InventorySkin.row(offer,5)
	InventorySkin.picture(parties,cart.GUILD,Vector2(18,18))
	guild=InventorySkin.label(parties,"",InventorySkin.SAFE)
	InventorySkin.picture(parties,cart.RAVEN,Vector2(18,20))
	watch=InventorySkin.label(parties,"",InventorySkin.GOLD)
	var pack := InventorySkin.row(offer,5)
	InventorySkin.picture(pack,InventorySkin.item_icon("pot_heal"),Vector2(23,23))
	InventorySkin.label(pack,"愈合药 ×1 · 营地通行")
	fee=InventorySkin.money_box(pack)
	terms=InventorySkin.label(offer,"",InventorySkin.SILVER)
	var path := InventorySkin.row(body,4)
	InventorySkin.picture(path,InventorySkin.symbol("lantern"),Vector2(14,14))
	itinerary=InventorySkin.label(path,"",InventorySkin.SILVER)
	InventorySkin.rule(body)
	var buttons := InventorySkin.row(body,8)
	rob=InventorySkin.action(buttons,"劫车",_rob)
	rob.add_theme_color_override("font_color",InventorySkin.DANGER)
	var space := Control.new()
	space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	buttons.add_child(space)
	buy=InventorySkin.action(buttons,"签订商契",cart.buy,true)

func open_modal() -> void:
	if not cart.at_cart(): return
	armed=false
	rob.text=Loc.t("劫车")
	route.text=Loc.t("灯车行")+"   →   "+Loc.t(cart.route_name())
	itinerary.text=Loc.t("西市  →  暗渠  →  ")+Loc.t(cart.route_name())+"     "+Loc.t("随车抵达  赤鸦团 +1")
	guild.text=Loc.t("灯车行")+" %+d"%int(GameState.bell_pacts.guild)
	watch.text=Loc.t("赤鸦团")+" %+d"%int(GameState.bell_pacts.watch)
	InventorySkin.set_money_box(purse,GameState.gold)
	InventorySkin.set_money_box(fee,cart.price())
	for child in shelf.get_children():
		shelf.remove_child(child)
		child.queue_free()
	for item in cart.freight.items:
		InventorySkin.picture(shelf,InventorySkin.item_icon(item.def_id),Vector2(20,20),ItemDB.get_item(item.def_id).name)
	var reason: String=cart.blocked()
	buy.disabled=not reason.is_empty()
	terms.text=Loc.t(reason if buy.disabled else "伤人或搜营即毁约")
	terms.add_theme_color_override("font_color",InventorySkin.SILVER)
	show()
	if not buy.disabled: buy.grab_focus()
	else: rob.grab_focus()
	panel.modulate.a=.4
	create_tween().tween_property(panel,"modulate:a",1.,.14)
	AudioManager.play_sfx("sfx_page")

func _rob() -> void:
	if not visible or not cart.at_cart(): return
	if armed:
		cart.rob()
		return
	armed=true
	rob.text=Loc.t("确认劫车")
	terms.add_theme_color_override("font_color",InventorySkin.DANGER)
	terms.text=Loc.t("灯车行 −2 · 赤鸦团 −1") if not cart.travel_pass and not cart.recognized else Loc.t("毁约 · 两方交恶")
	AudioManager.play_sfx("sfx_brace")

func close_modal() -> void:
	if not visible: return
	hide()
	closed.emit()

func _input(event: InputEvent) -> void:
	if visible and ((event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_E,KEY_TAB]) or event.is_action_pressed("ui_cancel")):
		close_modal()
		get_viewport().set_input_as_handled()
