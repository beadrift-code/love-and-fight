class_name InventorySkin
extends RefCounted
## Shared native-pixel surfaces for the pack, the hunter's equipment and a searched container.

const Chrome := preload("res://scripts/ui/pixel_chrome.gd")
const INK := Chrome.INK
const WELL := Chrome.WELL
const TILE := Chrome.SLOT
const LINE := Chrome.LINE
const PAPER := Chrome.BONE
const SILVER := Chrome.SILVER
const MUTED := Chrome.QUIET
const GOLD := Chrome.GOLD
const SAFE := Chrome.MINT
const DANGER := Chrome.LOSS
const FONT := preload("res://assets/fonts/game_pixel_font.tres")
const MENU_FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const Trim := preload("res://scripts/ui/counter_trim.gd")
const MARKS := preload("res://assets/sprites/ui/ui_inventory_marks.png")
const SYMBOLS := ["bag","rig","safe","stash","primary","secondary","pickaxe","helmet","armor","legs","charm","scale","coin","lantern","search","sealed","bleed","fracture","poison"]


static func frame_style() -> StyleBoxTexture:
	return Chrome.panel()


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",frame_style())
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return p


static func flat(fill: Color, edge: Color, padx := 4, pady := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.content_margin_left = padx
	s.content_margin_right = padx
	s.content_margin_top = pady
	s.content_margin_bottom = pady
	return s


static func column(parent: Control, gap := 3) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation",gap)
	parent.add_child(result)
	return result


static func row(parent: Control, gap := 4) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation",gap)
	parent.add_child(result)
	return result


static func label(parent: Control, words: String, color := PAPER) -> Label:
	var result := Label.new()
	result.text = words
	result.add_theme_font_size_override("font_size",9)
	result.add_theme_color_override("font_color",color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


## Full-size menus have room for the native 12px CJK strokes used at the counters.
static func menu_caption(control: Control, font_size := 12) -> void:
	control.add_theme_font_override("font", MENU_FONT)
	control.add_theme_font_size_override("font_size", font_size)


static func symbol(key: String) -> AtlasTexture:
	var sub := AtlasTexture.new()
	sub.atlas = MARKS
	sub.region = Rect2(SYMBOLS.find(key)*12,0,12,12)
	sub.filter_clip = true
	return sub


static func heading(parent: Control, key: String, title: String, color := GOLD) -> Label:
	var group := row(parent,4)
	var mark := TextureRect.new()
	mark.texture = symbol(key)
	mark.modulate = color
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	group.add_child(mark)
	return label(group,title,color)


static func rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


static func action(parent: Control, words: String, pressed := Callable(), primary := false) -> Button:
	var b := Button.new()
	b.text = words
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_key(b, primary)
	if pressed.is_valid(): b.pressed.connect(pressed)
	parent.add_child(b)
	return b


static func style_key(b: Button, primary: bool) -> void:
	Chrome.key(b,primary)


static func style_tab(button: Button, selected: bool, compact := false) -> void:
	Chrome.key(button,selected,true)
	menu_caption(button, 9 if compact else 12)


static func disclosure(parent: Control, caption: String, target: Control, hint: String) -> Button:
	var button := action(parent, caption)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.toggle_mode = true
	button.tooltip_text = hint
	button.accessibility_name = hint
	button.toggled.connect(target.set_visible)
	target.hide()
	return button


static func close_button(parent: Control, callback: Callable, hint: String) -> Button:
	var button := action(parent, "×", callback)
	button.custom_minimum_size.x = 20
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.tooltip_text = hint
	button.accessibility_name = hint
	return button


static func slot(canvas: Control, rect: Rect2, fill := TILE, edge := LINE) -> void:
	# Recessed wells keep shared seams thin, even in the 10 px search grid.
	if rect.size.x < 5 or rect.size.y < 5: return
	canvas.draw_rect(rect,INK)
	var inner := rect.grow(-1)
	canvas.draw_rect(inner,fill)
	canvas.draw_rect(Rect2(inner.position,Vector2(inner.size.x,1)),edge.darkened(.28))
	canvas.draw_rect(Rect2(inner.position+Vector2.DOWN,Vector2(1,inner.size.y-1)),edge.darkened(.42))
	canvas.draw_rect(Rect2(inner.position.x+1,inner.end.y-1,inner.size.x-1,1),fill.lightened(.055))


static func corners(canvas: Control, rect: Rect2, color: Color) -> void:
	var end := rect.end - Vector2.ONE
	for x: float in [rect.position.x,end.x]:
		for y: float in [rect.position.y,end.y]:
			var top := Vector2(x,y)
			canvas.draw_rect(Rect2(top - Vector2(3 if x==end.x else 0,0),Vector2(4,1)),color)
			canvas.draw_rect(Rect2(top - Vector2(0,3 if y==end.y else 0),Vector2(1,4)),color)


static func draw_icon(canvas: Control, tex: Texture2D, box: Rect2, rotated := false, tint := Color.WHITE, max_scale := 1.0, paired_pixels := false) -> void:
	if tex == null: return
	var source := tex.get_size()
	var displayed := Vector2(source.y,source.x) if rotated else source
	var scale_factor := minf(max_scale,minf(box.size.x/displayed.x,box.size.y/displayed.y))
	if paired_pixels and scale_factor >= 0.5:
		scale_factor = floorf(scale_factor * 2.0) / 2.0
	elif scale_factor > 1.0:
		scale_factor = floorf(scale_factor)
	var size := (source*scale_factor).round()
	if rotated:
		canvas.draw_set_transform(box.get_center().round(),PI/2,Vector2.ONE)
		canvas.draw_texture_rect(tex,Rect2((-size/2).round(),size),false,tint)
		canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	else:
		canvas.draw_texture_rect(tex,Rect2((box.get_center()-size/2).round(),size),false,tint)


const GALLERY := preload("res://scripts/data/gallery_regions.json")
const THUMBNAILS := preload("res://assets/sprites/items/gallery/thumbs.png")
const PLATES := "res://assets/sprites/items/gallery/"

static var _icons: Dictionary = {}
static var _previews: Dictionary = {}
static var _equipment_previews: Dictionary = {}
static var _furniture: Dictionary = {}
const FURNITURE_ART := preload("res://scripts/data/furniture_art.json")
const FURNITURE_SHEET := preload("res://assets/sprites/furniture/market_catalogue.png")


static func furniture_preview(id: String) -> Texture2D:
	if not _furniture.has(id):
		var layout: Dictionary = FURNITURE_ART.data
		var commission: int = layout.commissions.find(id)
		if commission>=0:
			var rare := AtlasTexture.new()
			rare.atlas=preload("res://assets/sprites/terrace/revel.png")
			rare.region=[Rect2(16,550,360,652),Rect2(376,541,452,666),Rect2(828,530,422,686)][commission]
			rare.filter_clip=true
			_furniture[id]=rare
			return rare
		var index: int = layout.items.find(id)
		if index < 0:
			var def := ItemDB.get_furniture(id)
			return load(def.sprite) if def.has("sprite") else null
		var columns: int = layout.columns
		var side: int = layout.cell * 2
		var art := AtlasTexture.new()
		art.atlas = FURNITURE_SHEET
		art.region = Rect2(index % columns * side, index / columns * side, side, side).grow(-4)
		art.filter_clip = true
		_furniture[id] = art
	return _furniture[id]


# Only rotate the thumbnail inside the already allocated footprint. A narrow
# upright grid cell can contain a horizontal source painting, or vice versa.
static func weapon_pose(source: Vector2, space: Vector2, rotated: bool) -> Vector2:
	# The cell dimensions already include the player's rotation. Derive a
	# single final angle from the source orientation and the destination.
	var turn := PI*.5 if rotated else 0.0
	var long_side := maxf(source.x,source.y)
	var short_side := minf(source.x,source.y)
	if long_side >= short_side*1.45:
		if minf(space.x,space.y) >= maxf(space.x,space.y)*.87:
			turn = -PI*.25 if source.x>source.y else PI*.25
		elif (source.x>source.y) == (space.x>space.y):
			turn = 0.0
		else:
			turn = -PI*.5 if source.x>source.y else PI*.5
	var span := Vector2(absf(cos(turn)),absf(sin(turn)))*source.x
	span += Vector2(absf(sin(turn)),absf(cos(turn)))*source.y
	return Vector2(turn,minf(space.x/span.x,space.y/span.y))


static func weapon_thumbnail(canvas: Control, texture: Texture2D, box: Rect2, rotated := false, tint := Color(1.15,1.13,1.10)) -> void:
	if texture==null or box.size.x<=0 or box.size.y<=0: return
	var dims := texture.get_size()
	var pose := weapon_pose(dims,box.size,rotated)
	var span := dims*pose.y
	var dst := Rect2(-span*.5,span)
	canvas.draw_set_transform(box.get_center()+Vector2.DOWN,pose.x)
	canvas.draw_texture_rect(texture,dst,false,Color("#060710d4"))
	canvas.draw_set_transform(box.get_center(),pose.x)
	canvas.draw_texture_rect(texture,dst,false,tint)
	canvas.draw_set_transform(Vector2.ZERO)


# The small plate is inked separately at the physical resolution of a
# 1080p slot. Do not quantize its size a second time as a 2x legacy sprite.
static func equipment_picture(id: String, space: Vector2) -> Texture2D:
	if GALLERY.data.has(id):
		var long_item := id.begins_with("wpn_") or id.begins_with("pick_")
		if maxf(space.x,space.y) <= (62 if long_item else 44): return item_icon(id)
	return item_preview(id)


static func draw_item(canvas: Control, id: String, box: Rect2, rotated := false, tint := Color.WHITE) -> void:
	if GALLERY.data.has(id):
		draw_icon(canvas,equipment_picture(id,box.size),box,rotated,tint)
		return
	if ItemDB.get_item(id).get("cat") == "loot":
		draw_icon(canvas, item_icon(id), box, rotated, tint, 2.0, true)
		return
	var detailed := item_preview(id)
	if detailed == null: return
	var data := ItemDB.get_item(id)
	if (data.has("cut") and minf(box.size.x,box.size.y)>=25) or (data.get("cat")=="weapon" and maxf(box.size.x,box.size.y)>=29):
		draw_icon(canvas,detailed,box,rotated,tint)
		return
	var logical := detailed.get_size() / 2.0
	if rotated: logical = Vector2(logical.y, logical.x)
	var tex := detailed if box.size.x >= logical.x and box.size.y >= logical.y else item_icon(id)
	draw_icon(canvas, tex, box, rotated, tint, 2.0, true)


static func item_preview(id: String) -> Texture2D:
	# The large catalogue plates have a separate memory budget from equipment previews.
	var collectible: bool = ItemDB.get_item(id).get("cat") == "loot"
	var cache := _previews if collectible else _equipment_previews
	var limit := 32 if collectible else 256
	if not cache.has(id):
		if cache.size() >= limit: cache.erase(cache.keys()[0])
		var path := (PLATES if GALLERY.data.has(id) else "res://assets/sprites/items/inspection/") + id + ".png"
		cache[id] = load(path) if ResourceLoader.exists(path) else item_icon(id)
	return cache[id]


static func item_icon(id: String) -> Texture2D:
	if not _icons.has(id):
		if GALLERY.data.has(id):
			var r: Array = GALLERY.data[id]
			var icon := AtlasTexture.new()
			icon.atlas = THUMBNAILS
			icon.region = Rect2(r[0],r[1],r[2],r[3])
			icon.filter_clip = true
			_icons[id] = icon
			return icon
		var path: String = ItemDB.get_item(id).get("icon","")
		_icons[id] = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
	return _icons[id]


static func style_item_menu(popup: PopupMenu, fill: Color, seam: Color, brass: Color) -> void:
	popup.add_theme_stylebox_override("panel",Chrome.panel(6,4,true,fill))
	popup.add_theme_stylebox_override("hover",flat(seam,brass,2,1))
	popup.add_theme_font_override("font",MENU_FONT)
	popup.add_theme_font_size_override("font_size",12)
	popup.add_theme_constant_override("v_separation",6)
	popup.add_theme_color_override("font_color",PAPER)


static func weapon_menu(owner: Control, item: ItemInstance, dest: GridInventory, primary_label: String, primary: Callable, transfer := Callable(), at_home := false, anchor_to_slot := false, local_anchor := Vector2.INF, inspect := Callable(), quick := Callable()) -> void:
	var menu := PopupMenu.new()
	style_item_menu(menu,Color("#191b28"),Color("#454758"),Color("#9d7955"))
	owner.add_child(menu)
	var loose := GearCraft.PARTS.has(item.def_id)
	if inspect.is_valid(): menu.add_item("查看武器插槽",3)
	menu.add_item(primary_label,0)
	if quick.is_valid(): menu.add_item("快速转移",4)
	if not loose and not item.sockets.is_empty():
		if transfer.is_valid(): menu.add_item("移装到另一把武器…",2)
		menu.add_item("拆下全部配件",1)
	menu.id_pressed.connect(func(id: int):
		if id == 0: primary.call()
		elif id == 2: transfer.call()
		elif id == 3: inspect.call()
		elif id == 4: quick.call()
		elif id == 1:
			var result := GameState.strip_parts(item,dest,"",at_home)
			owner.tooltip_text = result.msg
			AudioManager.play_sfx("sfx_fit" if result.ok else "sfx_reject",-6.0)
		owner.queue_redraw())
	menu.popup_hide.connect(func():
		menu.queue_free()
		if anchor_to_slot and owner.is_visible_in_tree():
			_restore_menu_focus.call_deferred(owner))
	var anchor := local_anchor
	if not anchor.is_finite():
		anchor = Vector2(0, owner.size.y) if anchor_to_slot else owner.get_local_mouse_position()
	menu.position = owner.get_screen_transform() * anchor
	menu.popup()
	if anchor_to_slot: menu.set_focused_item(0)


static func _restore_menu_focus(owner: Control) -> void:
	if not is_instance_valid(owner) or not owner.is_visible_in_tree(): return
	var focus := owner.get_viewport().gui_get_focus_owner()
	if focus == null or focus == owner: owner.grab_focus()


# Style C. One logical pixel is three physical pixels at 1080p.
const SLATE := Color("#161821")
const RECESS_C := Color("#12141b")
const INLAY := Color("#20232e")
const HAIRLINE := Color("#2d303c")
const GILT := Color("#a99776")
const HEADING := Color("#e8d6b3")
const SECONDARY := Color("#8f93a2")


static func engrave(label_: Label, pixels := 12) -> void:
	menu_caption(label_,pixels)
	label_.add_theme_color_override("font_shadow_color", Color("#090a0f"))
	label_.add_theme_constant_override("shadow_offset_x",0)
	label_.add_theme_constant_override("shadow_offset_y",1)


# Matching flexible wings keep the caption on the centre line. A long
# translation can borrow space from the empty wing before the row grows.
static func ledger_title(parent: Control, mark: String, caption: String) -> HBoxContainer:
	var balance := Control.new()
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(balance)
	var title := heading(parent,mark,caption,HEADING)
	title.get_parent().custom_minimum_size.y = 20
	engrave(title)
	var actions := row(parent,3)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.alignment = BoxContainer.ALIGNMENT_END
	return actions


static func ledger_key(button: Button, selected := false) -> void:
	var role := "brass" if selected else "steel"
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var mode := "pressed" if state=="hover_pressed" else str(state)
		button.add_theme_stylebox_override(state,Chrome.face(role,mode,4,2))
	button.add_theme_color_override("font_color",HEADING if selected else PAPER)


static func step_frame(canvas: Control, area: Rect2, ink := GILT) -> void:
	canvas.draw_rect(area.grow(-.5),ink,false,1)
	for dx in [-1,1]:
		for dy in [-1,1]:
			var corner := Vector2(area.position.x if dx>0 else area.end.x-1,area.position.y if dy>0 else area.end.y-1)
			for p in [Vector2(1,5),Vector2(2,5),Vector2(3,5),Vector2(3,4),Vector2(3,3),Vector2(4,3),Vector2(5,3),Vector2(5,2),Vector2(5,1)]:
				canvas.draw_rect(Rect2(corner+p*Vector2(dx,dy),Vector2.ONE),ink)


static func inlaid_slot(canvas: Control, box: Rect2, item: ItemInstance = null, secure := false) -> void:
	var line := GILT.darkened(.32) if secure else HAIRLINE.lightened(.08)
	var fill := RECESS_C if secure else Color("#1a1b22")
	if item != null and item.searched:
		var grade := item.display_grade()
		var tone: Color = ItemDB.get_rarity_info(grade).color
		line = tone.darkened(.12) if grade>1 else Color("#616575")
		fill = INLAY.lerp(tone,.13 if grade>1 else .025)
	canvas.draw_rect(box,line)
	canvas.draw_rect(box.grow(-1),fill)
	canvas.draw_rect(Rect2(box.position+Vector2.ONE,Vector2(box.size.x-2,1)),Color("#00000044"))


static func item_slot(canvas: Control, rect: Rect2, item: ItemInstance) -> void:
	var grade := item.display_grade()
	var color: Color = ItemDB.get_rarity_info(grade).color
	var inner := rect.grow(-1)
	var base := Color("#252636").lerp(color,.12)
	slot(canvas,rect,base,base.lightened(.15))
	# A coloured enamel lip and stepped stud above the art, separated from wear below.
	canvas.draw_rect(Rect2(inner.position,Vector2(inner.size.x,2)),color.darkened(.26))
	canvas.draw_rect(Rect2(inner.position+Vector2.RIGHT,Vector2(inner.size.x-2,1)),color)
	var x := floorf(inner.get_center().x)
	canvas.draw_rect(Rect2(x-2,inner.position.y,5,2),color)
	canvas.draw_rect(Rect2(x-1,inner.position.y+2,3,1),color.lightened(.12))
	if grade>=4 and item.searched:
		var rim := color.lerp(PAPER,.22)
		corners(canvas,inner,rim if grade>=5 else color.darkened(.28))
		for i in mini(grade-3,floori(inner.size.x/4)):
			canvas.draw_rect(Rect2(inner.end.x-3-i*3,inner.position.y,1,2),PAPER)


static func condition_bar(canvas: Control, rect: Rect2, item: ItemInstance) -> void:
	if not item.searched: return
	var maximum := item.get_max_durability()
	if maximum<=0.0: return
	var d := ItemDB.get_item(item.def_id)
	if d.has("cut"): preload("res://scripts/ui/armor_marks.gd").corners(canvas,rect,item,d)
	elif item.durability>=maximum: return
	var ratio := clampf(item.durability/maximum,0,1)
	var bar := Rect2(rect.position.x+3,rect.end.y-4,rect.size.x-6,2)
	canvas.draw_rect(bar,DANGER if ratio<=0 else INK)
	canvas.draw_rect(Rect2(bar.position,Vector2(roundf(bar.size.x*ratio),2)),DANGER if ratio<0.35 else (SAFE if ratio>=.8 else GOLD))


static func picture(parent: Control, texture: Texture2D, span: Vector2, hint := "") -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = span
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE if hint.is_empty() else Control.MOUSE_FILTER_PASS
	icon.tooltip_text = hint
	icon.accessibility_name = hint
	parent.add_child(icon)
	return icon


const COIN_GOLD := Color("#f2c96b")
const COIN_SILVER := Color("#d6e2f0")
const COIN_COPPER := Color("#d88952")


## 分解十进制币值（10铜=1银，10银=1金）为 [{count, color, tip}]
static func split_coins(copper: int) -> Array[Dictionary]:
	var v: int = abs(copper)
	var g: int = v / 100
	var s: int = (v % 100) / 10
	var c: int = v % 10
	var out: Array[Dictionary] = []
	if g > 0: out.append({"n": g, "col": COIN_GOLD, "tip": "%d 金币" % g})
	if s > 0: out.append({"n": s, "col": COIN_SILVER, "tip": "%d 银币" % s})
	if c > 0 or out.is_empty(): out.append({"n": c, "col": COIN_COPPER, "tip": "%d 铜币" % c})
	return out


## 在 _draw() 画布中直接绘制「金/银/铜像素货币图标 + 数字」（零文字）
static func draw_money(canvas: Control, pos: Vector2, copper: int, font_size: int = 9, muted: bool = false, danger: bool = false, max_width := INF) -> float:
	var x: float = pos.x
	var tex: Texture2D = symbol("coin")
	var coins: Array[Dictionary] = split_coins(copper)
	var digit_width := 6.0 if copper < 0 else 0.0
	for item in coins:
		digit_width += FONT.get_string_size(str(item.n),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var compact := digit_width + 16.0*coins.size()-4.0 > max_width
	var icon_size := 8.0 if compact else 11.0
	var gap := 1.0 if compact else 4.0
	if copper < 0:
		canvas.draw_string(FONT, Vector2(x, pos.y + 10.0), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DANGER)
		x += 6.0
	for item in coins:
		var col: Color = item["col"]
		var ic_col: Color = col.darkened(.24) if muted else col
		var txt_col: Color = MUTED if muted else (DANGER if danger else col)
		var num_s: String = str(int(item["n"]))
		canvas.draw_string(FONT, Vector2(x, pos.y + 10.0), num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, txt_col)
		x += FONT.get_string_size(num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 1.0
		canvas.draw_texture_rect(tex, Rect2(x, pos.y+floorf((11.0-icon_size)/2), icon_size, icon_size), false, ic_col)
		x += icon_size + gap
	return x - pos.x - gap


## 在容器里创建一个「金/银/铜像素货币图标 + 数字」横排控件
static func money_box(parent: Control, copper: int = 0) -> HBoxContainer:
	var box := row(parent, 3)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_money_box(box, copper)
	return box


static func set_money_box(box: HBoxContainer, copper: int, prefix: String = "") -> void:
	if box == null:
		return
	var text := box.get_node_or_null("Amount") as Label
	if text==null:
		text=label(box,"")
		text.name="Amount"
		menu_caption(text)
	text.text=prefix+GameState.format_money(copper)
	text.add_theme_color_override("font_color",DANGER if copper<0 else (SAFE if prefix=="+" else PAPER))
	var tips: PackedStringArray = []
	for item in split_coins(copper): tips.append(str(item.tip))
	box.tooltip_text = prefix + GameState.format_money(copper)
	box.accessibility_name = prefix + ("-" if copper<0 else "") + " ".join(tips)


static func chevrons(canvas: Control, at: Vector2, tone := GOLD) -> void:
	for offset in [0,7]:
		for y in range(-3,4):
			canvas.draw_rect(Rect2(at+Vector2(offset-2*absi(y),2*y),Vector2(4,2)),tone)


static func focus_brackets(canvas: Control, box: Rect2, color := GOLD) -> void:
	for x in [0,1]:
		for y in [0,1]:
			var origin := box.position + Vector2(x,y) * box.size
			canvas.draw_rect(Rect2(origin-Vector2(7*x,2*y),Vector2(7,2)),color)
			canvas.draw_rect(Rect2(origin-Vector2(2*x,7*y),Vector2(2,7)),color)


static func metal_slider(slider: HSlider) -> void:
	var track := flat(WELL,LINE,2,3)
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",flat(Color("#686e7d"),SILVER,2,3))
	slider.add_theme_stylebox_override("grabber_area_highlight",flat(Color("#b89566"),GOLD,2,3))
	for key in ["grabber","grabber_highlight"]:
		var cap := Image.create_empty(9,14,false,Image.FORMAT_RGBA8)
		cap.fill_rect(Rect2i(1,0,7,14),INK)
		cap.fill_rect(Rect2i(0,1,9,12),INK)
		cap.fill_rect(Rect2i(2,1,5,11),GOLD if key=="grabber_highlight" else Color("#b5946c"))
		cap.fill_rect(Rect2i(3,3,1,6),PAPER)
		cap.fill_rect(Rect2i(2,11,5,2),Color("#73553f"))
		slider.add_theme_icon_override(key,ImageTexture.create_from_image(cap))
