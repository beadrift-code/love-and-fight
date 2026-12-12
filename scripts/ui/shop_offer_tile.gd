class_name ShopOfferTile
extends Button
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
	custom_minimum_size = Vector2(68, 62)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = str(offer.name)
	accessibility_name = "%s，%s" % [offer.name, GameState.format_money(int(offer.price))]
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
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	if offer.has("item"):
		var cat: String = str(ItemDB.get_item(offer.item).get("cat", ""))
		if cat in ["weapon", "pickaxe", "helmet", "armor", "legs", "rig", "bag", "accessory"]:
			_art_ref = InventorySkin.item_preview(offer.item)
		else:
			_art_ref = InventorySkin.item_icon(offer.item)


static func draw_goods(canvas: Control, data: Dictionary, area: Rect2) -> void:
	if data.has("item"):
		var cat: String = str(ItemDB.get_item(data.item).get("cat", ""))
		if cat in ["weapon", "pickaxe", "helmet", "armor", "legs", "rig", "bag", "accessory"]:
			var art := InventorySkin.item_preview(data.item)
			if art != null:
				canvas.draw_texture_rect(art, weapon_display_rect(art.get_size(), area), false)
		else:
			InventorySkin.draw_item(canvas, data.item, area)
	elif data.get("art") != null:
		InventorySkin.draw_icon(canvas, data.art, area, false, Color.WHITE, 3.0, true)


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
	var edge := InventorySkin.GOLD if selected or is_hovered() or has_focus() else InventorySkin.LINE
	InventorySkin.slot(self, rect, InventorySkin.INK if down else InventorySkin.WELL.lerp(accent, 0.12 if selected else 0.045), edge)
	draw_rect(Rect2(2, 1, size.x - 4, 2), accent)
	var art_area := Rect2(4, 4 + travel, size.x - 8, size.y - 19)
	if offer.type == "sell" and ItemDB.get_item(offer.item).has("museum_source"):
		InventorySkin.draw_icon(self, InventorySkin.item_icon(offer.item), art_area, false, Color.WHITE, 2.0, true)
	else:
		draw_goods(self, offer, art_area)
	var y := size.y - 15 + travel
	draw_rect(Rect2(1, y, size.x - 2, 14 - travel), Color("#201e2a"))
	var unavailable: bool = offer.get("sold", false) or offer.get("locked", false)
	var cant_afford: bool = (not unavailable and offer.type not in ["sell","cargo"] and offer.price > GameState.gold)
	if offer.type == "barter":
		var x := 4
		for id: String in offer.needs:
			InventorySkin.draw_item(self, id, Rect2(x, y, 14, 14))
			draw_string(InventorySkin.FONT, Vector2(x + 15, y + 11), str(offer.needs[id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, InventorySkin.SILVER)
			x += 27
	else:
		InventorySkin.draw_money(self, Vector2(4, y + 1), int(offer.price), 9, unavailable, cant_afford, size.x-8)
	if offer.qty > 1:
		var qty := "×%d" % int(offer.qty)
		var w := InventorySkin.FONT.get_string_size(qty, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_rect(Rect2(size.x - w - 4, 4, w + 3, 10), InventorySkin.INK)
		draw_string(InventorySkin.FONT, Vector2(size.x - w - 2, 12), qty, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, InventorySkin.PAPER)
	if unavailable:
		draw_rect(Rect2(2, 4, 14, 14), InventorySkin.INK)
		if offer.get("sold", false):
			draw_line(Vector2(5,12), Vector2(8,14), InventorySkin.SAFE, 2)
			draw_line(Vector2(8,14), Vector2(13,7), InventorySkin.SAFE, 2)
		else:
			draw_rect(Rect2(6, 6, 6, 6), InventorySkin.SILVER, false, 1)
			draw_rect(Rect2(4, 10, 10, 6), InventorySkin.GOLD)
			draw_rect(Rect2(8, 12, 2, 2), InventorySkin.WELL)
	if selected: draw_rect(Rect2(3, size.y - 2, size.x - 6, 1), InventorySkin.GOLD)
	if is_hovered() or has_focus(): InventorySkin.corners(self, rect.grow(-2 if down else -1), InventorySkin.GOLD)
