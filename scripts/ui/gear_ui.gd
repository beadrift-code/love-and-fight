extends RefCounted
## Shared chrome for equipment, inspection, trade and the forge. Dimensions are game pixels.
const Chrome := InventorySkin.Chrome
const INK := Chrome.INK
const FACE := Chrome.FACE
const RECESS := Chrome.WELL
const SLOT := Chrome.SLOT
const SEAM := Chrome.LINE
const BRONZE := Chrome.BRONZE
const GOLD := Chrome.GOLD
const WHITE := Chrome.BONE
const SOFT := Chrome.SILVER
const QUIET := Chrome.QUIET
const MINT := Chrome.MINT
const LOSS := Chrome.LOSS


static func frame_style() -> StyleBoxTexture:
	return Chrome.panel()


static func panel() -> PanelContainer:
	var out := PanelContainer.new()
	out.add_theme_stylebox_override("panel",frame_style())
	out.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return out


static func inset(parent: Control, x := 6, y := 4, fill := RECESS) -> PanelContainer:
	var out := PanelContainer.new()
	out.add_theme_stylebox_override("panel",InventorySkin.flat(fill,SEAM,x,y))
	parent.add_child(out)
	return out


static func spring(parent: Control, vertical := false) -> Control:
	var gap := Control.new()
	if vertical: gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else: gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
	return gap


static func title(host: Control, mark: String, words: String) -> Label:
	var result := InventorySkin.heading(host,mark,words)
	result.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.get_parent().custom_minimum_size.y = 20
	InventorySkin.menu_caption(result)
	return result


static func rule(host: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = SEAM
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(line)


static func style_key(button: Button, major := false, tab := false) -> void:
	Chrome.key(button,major,tab)
	button.custom_minimum_size.y = maxf(18,button.custom_minimum_size.y)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if button is OptionButton:
		InventorySkin.style_item_menu(button.get_popup(),RECESS,SEAM,BRONZE)


static func style_tab(button: Button, selected: bool, compact := false) -> void:
	style_key(button,selected,true)
	if not compact: InventorySkin.menu_caption(button)
	button.custom_minimum_size.y = 18 if compact else 22


static func action(host: Control, words: String, callback := Callable(), major := false) -> Button:
	var b := Button.new()
	b.text = words
	if words in ["‹","›"]:
		b.text=""
		b.icon=Chrome.icon("left" if words=="‹" else "right")
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.accessibility_name="上一页" if words=="‹" else "下一页"
		b.tooltip_text=b.accessibility_name
	elif words.begins_with("‹ "):
		b.text=Loc.t(words).trim_prefix("‹ ")
		b.icon=Chrome.icon("back")
	style_key(b,major)
	if callback.is_valid(): b.pressed.connect(callback)
	host.add_child(b)
	return b


static func close_button(parent: Control, callback: Callable, hint: String) -> Button:
	var b := InventorySkin.close_button(parent,callback,hint)
	style_key(b)
	return b


static func disclosure(parent: Control, caption: String, target: Control, hint: String) -> Button:
	var b := InventorySkin.disclosure(parent,caption,target,hint)
	style_key(b)
	return b


static func meter(parent: Control, tint: Color, height := 3) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override("background",InventorySkin.flat(INK,INK,0,0))
	bar.add_theme_stylebox_override("fill",InventorySkin.flat(tint,tint,0,0))
	parent.add_child(bar)
	return bar


static func armor_condition(host: Control, list := false) -> void:
	var slots:=["helmet","armor","legs"]
	if list:
		var missing:={}
		for key in slots:
			var piece:ItemInstance=GameState.equip_slots[key]
			missing[key]=piece.get_max_durability()-piece.durability if piece else -1
		slots.sort_custom(func(a,b): return missing[a]>missing[b])
	for key: String in slots:
		var item: ItemInstance = GameState.equip_slots[key]
		var base := inset(host,4,4,FACE)
		base.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var holder: BoxContainer = InventorySkin.row(base,7) if list else InventorySkin.column(base,3)
		var art := InventorySkin.item_preview(item.def_id) if item!=null else InventorySkin.symbol(key)
		var caption: String = ItemDB.get_item(item.def_id).name if item!=null else GameState.ARMOR_LABELS[key]
		var picture := InventorySkin.picture(holder,art,Vector2(40,40) if list else Vector2(44,44),caption)
		var cell: BoxContainer = holder
		if list:
			cell = InventorySkin.column(holder,3)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var name_label := InventorySkin.label(cell,caption,WHITE if item!=null else QUIET)
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if item == null:
			picture.self_modulate = QUIET
			continue
		var maximum := maxi(1,roundi(item.get_max_durability()))
		var percent := ceili(item.durability*100.0/maximum)
		var tone := LOSS if percent<35 else (GOLD if percent<80 else MINT)
		var bar := meter(cell,tone)
		bar.value = percent
		picture.tooltip_text = "%s   %d / %d" % [caption,item.durability,maximum]
		var text := "%d / %d" % [item.durability,maximum] if list else "%d%%" % percent
		var value := InventorySkin.label(cell,text if percent>0 else "破损",tone)
		if not list: value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
