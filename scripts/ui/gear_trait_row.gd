extends RefCounted
## One engraving reads the same on the bench, in inspection and when it fires.
static func strip(host: Control, affixes: Array, grade: int) -> void:
	var band := HFlowContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band.add_theme_constant_override("h_separation",8)
	band.add_theme_constant_override("v_separation",2)
	host.add_child(band)
	for affix: Dictionary in affixes:
		var row := InventorySkin.row(band,2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.picture(row,CombatMarks.texture(GearCraft.TRAIT_MARK[affix.id]),Vector2(13,13))
		InventorySkin.label(row,GearCraft.AFFIX[affix.id][0],ItemDB.get_rarity_info(grade).color.lerp(InventorySkin.PAPER,0.3))


static func add_to(host: Control, affix: Dictionary, grade: int, narrow := false) -> void:
	var id: String = affix.id
	var tint: Color = ItemDB.get_rarity_info(grade).color.lerp(InventorySkin.PAPER,0.25)
	var row := InventorySkin.row(host,5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.draw.connect(func():
		row.draw_rect(Rect2(Vector2.ZERO,row.size),Color("#10122296"))
		row.draw_rect(Rect2(0,0,15,row.size.y),Color(tint,0.11))
		row.draw_rect(Rect2(17,2,1,row.size.y-4),Color(tint,0.55)))
	InventorySkin.picture(row,CombatMarks.texture(GearCraft.TRAIT_MARK[id]),Vector2(15,15))
	var spec: Array = GearCraft.AFFIX[id]
	var name_tag := InventorySkin.label(row,str(spec[0]),tint)
	name_tag.custom_minimum_size.x = 42
	if narrow and Loc.lang=="en":
		name_tag.custom_minimum_size.x = 58
		name_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_tag.add_theme_constant_override("line_spacing",0)
	var text := str(spec[1])
	if "%d" in text: text = text % int(affix.value)
	var effect := InventorySkin.label(row,text,InventorySkin.PAPER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_constant_override("line_spacing",0)
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
