class_name ShopOfferTile
extends Button

const Showcase := preload("res://scripts/ui/item_showcase.gd")
const GearUI := preload("res://scripts/ui/gear_ui.gd")
## A selectable shelf slot. Its value, quantity and lock remain readable without opening the detail panel.

var offer: Dictionary
var _art_ref: Texture2D
var selected := false:
	set(value):
		selected = value
		queue_redraw()


func setup(data: Dictionary) -> void:
	offer = data
	flat = true
	custom_minimum_size = Vector2(246,68) if offer.type in ["repair","insure","relief"] else Vector2(60,62)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = str(offer.name)
	accessibility_name = "%s，%s" % [offer.name, GameState.format_money(int(offer.price))]
	if offer.type=="insure": accessibility_name=tooltip_text
	if offer.get("locked",false) and offer.has("unlock"):
		tooltip_text += "\n需 " + str(offer.unlock)
		accessibility_name += "，需 " + str(offer.unlock)
	if offer.type == "sell":
		var item: ItemInstance = offer.instance
		tooltip_text = "点击确认出售 %s ×%d · 格位 %d,%d" % [offer.name, offer.qty, item.gx+1, item.gy+1]
		accessibility_name = "%s，%s" % [tooltip_text, GameState.format_money(int(offer.price))]
	if offer.type == "barter":
		var inputs := PackedStringArray()
		for id: String in offer.needs: inputs.append("%s ×%d" % [ItemDB.get_item(id).name, offer.needs[id]])
		tooltip_text = "%s → %s ×%d" % ["、".join(inputs), offer.name, offer.qty]
		accessibility_name = tooltip_text
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_art_ref=art_for(offer,true)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


static func art_for(data: Dictionary, small := false) -> Texture2D:
	if not data.has("item"): return data.get("art")
	var id := str(data.item)
	# The full 450-piece gallery has a separate, bounded cache. Shelves retain
	# only the native collectible icons, while the focused lot gets a painting.
	if small and ItemDB.get_item(id).get("cat")=="loot": return InventorySkin.item_icon(id)
	return InventorySkin.item_preview(id)


## Weapon inspection paintings are cropped to their silhouette. Give a bow's height
## the same display span as a rifle's length, at both shelf and inspection sizes.
static func weapon_display_rect(source: Vector2, area: Rect2) -> Rect2:
	var span := minf(area.size.x, area.size.y) - 2
	var drawn := (source * span / maxf(source.x, source.y)).round()
	return Rect2((area.get_center() - drawn / 2).round(), drawn)


func _draw() -> void:
	if offer.is_empty(): return
	var rect := Rect2(Vector2.ZERO, size)
	var accent: Color = offer.color
	var down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var travel := 1 if down else 0
	var pointed := is_hovered() or has_focus()
	var live := pointed or selected
	draw_rect(rect,InventorySkin.INLAY.lerp(accent,.13 if live else .015))
	draw_rect(rect.grow(-.5),InventorySkin.GILT if selected else (InventorySkin.Chrome.FOCUS if pointed else Color("#383b49")),false,1)
	if live: InventorySkin.corners(self,rect.grow(-2),InventorySkin.Chrome.FOCUS if pointed else InventorySkin.GILT)
	if offer.type in ["repair","insure","relief"]:
		var at := Vector2(10,10+travel)
		InventorySkin.draw_icon(self,_art_ref,Rect2(at,Vector2(54,54)),false,Color.WHITE,3.0)
		draw_string(InventorySkin.MENU_FONT,at+Vector2(54,28),Loc.t(offer.name),HORIZONTAL_ALIGNMENT_LEFT,99,11,GearUI.GOLD if selected else GearUI.WHITE)
		if offer.price>0:
			InventorySkin.draw_money(self,at+Vector2(150,19),offer.price,9,false,offer.price>GameState.gold,80)
		elif offer.type=="repair":
			InventorySkin.draw_icon(self,InventorySkin.symbol("armor"),Rect2(at+Vector2(178,17),Vector2(18,18)),false,GearUI.MINT,1.5)
		if selected: draw_rect(Rect2(1,2,2,size.y-4),GearUI.GOLD)
		if is_hovered() or has_focus(): InventorySkin.corners(self,rect.grow(-2),GearUI.GOLD)
		return
	var unavailable: bool = offer.get("sold",false) or offer.get("locked",false)
	var art_area := Rect2(4,4+travel,size.x-8,size.y-19)
	if _art_ref!=null:
		var area := Showcase.fit(_art_ref,art_area.grow(-1))
		if offer.has("item") and ItemDB.get_item(offer.item).get("cat")=="weapon":
			var span := minf(art_area.size.x,art_area.size.y)
			var square := Rect2(art_area.get_center()-Vector2.ONE*span*.5, Vector2.ONE*span)
			InventorySkin.weapon_thumbnail(self,_art_ref,square,false,Color("#8e91a2") if unavailable else Color(1.15,1.13,1.10))
		else:
			if pointed and not down: area.position.y-=1
			draw_texture_rect(_art_ref,Rect2(area.position+Vector2(0,2),area.size),false,Color("#090918ab"))
			draw_texture_rect(_art_ref,area,false,Color("#9595a6") if unavailable else Color.WHITE)
	var y := size.y-15+travel
	draw_rect(Rect2(2,y-1,size.x-4,1),GearUI.BRONZE if selected else Color("#303343"))
	draw_rect(Rect2(2,y,size.x-4,13-travel),Color("#35292d") if selected else GearUI.INK)
	if not unavailable and offer.has("item") and ItemDB.get_item_rarity(offer.item)>1:
		draw_rect(Rect2(3,y-1,size.x-6 if live else 9,1),accent if live else accent.darkened(.22))
	var cant_afford: bool = (not unavailable and offer.type not in ["sell","cargo"] and offer.price > GameState.gold)
	if offer.type == "barter":
		var x := 4
		for id: String in offer.needs:
			InventorySkin.draw_item(self, id, Rect2(x, y, 14, 14))
			draw_string(InventorySkin.FONT, Vector2(x + 15, y + 11), str(offer.needs[id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, InventorySkin.SILVER)
			x += 27
	else:
		InventorySkin.draw_money(self, Vector2(4, y + 1), int(offer.price), 9, unavailable or not live, cant_afford, size.x-8)
	if offer.qty > 1:
		var qty := "×%d" % int(offer.qty)
		var w := InventorySkin.FONT.get_string_size(qty, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_rect(Rect2(size.x - w - 4, 4, w + 3, 10), GearUI.INK)
		draw_string(InventorySkin.FONT, Vector2(size.x - w - 2, 12), qty, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, InventorySkin.PAPER)
	if offer.has("item"):
		var def := ItemDB.get_item(offer.item)
		if live and def.has("cut"):
			const Marks := preload("res://scripts/ui/armor_marks.gd")
			if not unavailable: Marks.paint(self,Vector2(3,5),def.cut,Marks.color(def.cut))
			Marks.paint(self,Vector2(size.x-10,5),def.trait,Marks.color(def.trait))
	if unavailable:
		draw_rect(Rect2(3,4,14,14),GearUI.INK)
		draw_texture(InventorySkin.Chrome.icon("check" if offer.get("sold",false) else "lock"),Vector2(4,5))
	if selected:
		for i in 3: draw_rect(Rect2(2,roundf(size.y*.5)-7+i,3-i,9-i*2),InventorySkin.GOLD)
