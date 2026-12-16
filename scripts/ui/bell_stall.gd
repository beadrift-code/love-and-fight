extends CanvasLayer
## Neutral trades use the same physical stacks as the mine. One consignment per run.
signal closed
const ART := preload("res://assets/sprites/backgrounds/bell_city/apothecary.png")
const GOODS := {
	"pot_feather":[78,"45 秒疾行 · 免坠伤"],
	"pot_crimson_elixir":[145,"禁药 · 回复 120 生命并净化"],
	"key_blood_cellar":[495,"礼拜堂下的酒窖 · 开锁会惊动守卫"]}
var at_counter: Callable
var selected := "pot_feather"
var slots: Array[ShopOfferTile]=[]
var balance: HBoxContainer
var after_title: Label
var remaining: HBoxContainer
var title: Label
var detail: Label
var status: Label
var confirm: Button

func _ready() -> void:
	layer=35
	hide()
	var shade := ColorRect.new()
	shade.color=Color(.04,.025,.08,.72)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := InventorySkin.panel()
	center.add_child(panel)
	var body := InventorySkin.column(panel,7)
	var head := InventorySkin.row(body,6)
	InventorySkin.heading(head,"stash","鸦医暗市").get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
	balance=InventorySkin.money_box(head)
	InventorySkin.close_button(head,close_modal,"返回矿道 · Esc")
	InventorySkin.rule(body)
	var halves := InventorySkin.row(body,12)
	InventorySkin.picture(halves,ART,Vector2(112,96))
	var shelf := InventorySkin.column(halves,5)
	var goods := InventorySkin.row(shelf,5)
	for id: String in GOODS:
		var tile := ShopOfferTile.new()
		var def := ItemDB.get_item(id)
		tile.setup({"type":"cargo","item":id,"name":def.name,"qty":1,"price":GOODS[id][0],
			"color":ItemDB.get_rarity_info(def.rarity).color})
		tile.custom_minimum_size=Vector2(80,62)
		tile.pressed.connect(choose.bind(id))
		slots.append(tile)
		goods.add_child(tile)
	title=InventorySkin.label(shelf,"",InventorySkin.GOLD)
	detail=InventorySkin.label(shelf,"",InventorySkin.SILVER)
	InventorySkin.rule(body)
	var bar := InventorySkin.row(body,6)
	after_title=InventorySkin.label(bar,"购后余额",InventorySkin.MUTED)
	remaining=InventorySkin.money_box(bar)
	status=InventorySkin.label(bar,"",InventorySkin.GOLD)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	confirm=InventorySkin.action(bar,"购买",buy,true)

func open_modal() -> void:
	if not at_counter.call(): return
	show()
	choose(selected)

func close_modal() -> void:
	if not visible: return
	hide()
	closed.emit()

func _input(event: InputEvent) -> void:
	if visible and ((event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_E,KEY_TAB]) or event.is_action_pressed("ui_cancel")):
		close_modal()
		get_viewport().set_input_as_handled()

func destination() -> GridInventory:
	if selected=="key_blood_cellar":
		return GameState.keychain if GameState.keychain.has_space_for(selected,1,true) else null
	if GameState.rig_inv.has_space_for(selected): return GameState.rig_inv
	return GameState.backpack if GameState.backpack.has_space_for(selected) else null

func blocked() -> String:
	if GameState.raid_run_buffs.get("city_buys",{}).has(selected): return "已售罄"
	if GameState.gold<GOODS[selected][0]: return "钱币不足"
	if destination()==null: return "钥匙串已满" if selected=="key_blood_cellar" else "背包已满"
	return ""

func choose(id: String) -> void:
	selected=id
	if visible: slots[GOODS.keys().find(id)].grab_focus()
	var price: int=GOODS[id][0]
	for i in slots.size():
		slots[i].selected=GOODS.keys()[i]==id
		slots[i].modulate.a=.48 if GameState.raid_run_buffs.get("city_buys",{}).has(GOODS.keys()[i]) else 1.
	title.text=Loc.t(ItemDB.get_item(id).name)
	detail.text=Loc.t(GOODS[id][1])
	var reason := blocked()
	var bag := destination()
	confirm.icon=InventorySkin.symbol("rig" if bag==GameState.rig_inv else ("sealed" if bag==GameState.keychain else "bag")) if bag!=null else null
	confirm.disabled=not reason.is_empty()
	after_title.visible=reason.is_empty()
	remaining.visible=reason.is_empty()
	InventorySkin.set_money_box(balance,GameState.gold)
	InventorySkin.set_money_box(remaining,maxi(0,GameState.gold-price))
	status.text=Loc.t(reason) if confirm.disabled else EstateBusiness.spending_note(price).strip_edges()

func buy() -> void:
	if not visible or not at_counter.call(): return
	if not blocked().is_empty():
		choose(selected)
		return
	var item := ItemInstance.create(selected,1,selected=="key_blood_cellar")
	var price: int=GOODS[selected][0]
	item.cost_basis=price
	if not destination().try_place_instance_auto(item): return
	GameState.raid_run_buffs.get_or_add("city_buys",{})[selected]=price
	EstateBusiness.ledger(-price,"旧城摊位",false)
	GameState.add_gold(-price)
	UiFeedback.result(confirm,true,"sfx_pack")
	choose(selected)
