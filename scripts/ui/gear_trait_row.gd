extends RefCounted
## One engraving reads the same on the bench, in inspection and when it fires.
static func add_to(host: Control, affix: Dictionary, grade: int) -> void:
	var id: String = affix.id
	var tint: Color = ItemDB.get_rarity_info(grade).color
	var row := InventorySkin.row(host,5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	InventorySkin.picture(row,CombatMarks.texture(GearCraft.TRAIT_MARK[id]),Vector2(15,15))
	var spec: Array = GearCraft.AFFIX[id]
	InventorySkin.label(row,str(spec[0]),tint)
	var text := str(spec[1])
	if "%d" in text: text = text % int(affix.value)
	var effect := InventorySkin.label(row,text,InventorySkin.PAPER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
