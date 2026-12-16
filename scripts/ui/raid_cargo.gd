extends VBoxContainer
## A single view for a projected loss and its settled receipt.
const CounterSkin := preload("res://scripts/ui/counter_skin.gd")
var _lead_find: Control

const KEPT_SOURCES := {"safe":"安全箱","keys":"钥匙串","starter":"新手常保","claimed":"已赔付 · 需续保","fittings":"配件返还","freight":"索道已送达","insured":"投保保全"}


static func kept_manifest(report: Dictionary,preview := false) -> Dictionary:
	var groups: Dictionary = report.get("protected_items",{}).duplicate(true)
	var shipment: Dictionary = report.get("shipment",{})
	if not shipment.is_empty():
		var freight := {}
		var receipts: Array = shipment.get("earlier",[]).duplicate()
		receipts.append(shipment)
		for receipt: Dictionary in receipts:
			freight[receipt.id] = int(freight.get(receipt.id,0))+int(receipt.count)
		groups.freight=freight
	var kept := {}
	for source: String in KEPT_SOURCES:
		var contents: Dictionary=groups.get(source,{})
		for id: String in contents:
			var row: Dictionary=kept.get_or_add(id,{"qty":0,"sources":[]})
			row.qty+=int(contents[id])
			var label: String=KEPT_SOURCES[source]
			if source in ["claimed","fittings"]:
				row.payout=true
				if preview: label="赔付一次" if source=="claimed" else "配件寄回 · 一次"
				elif source=="fittings" and report.has("claims"): label="配件寄回 · 需续保"
			row.sources.append(Loc.t(label)+" ×%d"%int(contents[id]))
	return kept


var _previous_tray := {}


static func count_label(groups:int,units:int)->String:
	if Loc.is_english():
		return ("%d lot" if groups==1 else "%d lots")%groups+" · "+("%d pc" if units==1 else "%d pcs")%units
	return Loc.t("%d组 · %d件")%[groups,units]


func populate(report: Dictionary,celebrate := false,preview := false) -> void:
	for node in get_children():
		remove_child(node)
		node.queue_free()
	_lead_find=null
	add_theme_constant_override("separation",6)
	var parent := self
	var lost: Dictionary=report.get("losses",{})
	var kept := kept_manifest(report,preview)
	if not preview and kept.is_empty() and lost.is_empty() and int(report.lost_items)==0:
		hide()
		return
	show()
	# Allocate extra width to the fuller side, with enough space for either title.
	const MIN_TRAY := 126
	const TRAY_SPACE := 464 # 496 minus gap, borders and padding.
	var one_tray := not preview and ((lost.is_empty() and int(report.lost_items)==0 and not kept.is_empty()) or (kept.is_empty() and not lost.is_empty()))
	var next_tray := {}
	var pitch := 38
	var columns := Vector2i()
	# Try a single row at full size, then two rows at 32–38px. For bigger
	# hauls maximize cell size within the same 114px height on both sides.
	for rows in range(1,15):
		columns=Vector2i(ceili(float(lost.size())/rows),ceili(float(kept.size())/rows))
		var capacity := maxi(1,columns.x+columns.y)
		pitch=mini(38,mini(114/rows,TRAY_SPACE/capacity))
		if not one_tray: pitch=mini(pitch,(TRAY_SPACE-MIN_TRAY)/maxi(1,maxi(columns.x,columns.y)))
		if pitch==38 or (rows==2 and pitch>=32) or (rows>=3 and pitch>=114/(rows+1)): break
	var halves := InventorySkin.row(parent,8)
	var info := InventorySkin.row(parent,6)
	info.visible=not lost.is_empty() or not kept.is_empty()
	var icon := InventorySkin.picture(info,InventorySkin.symbol("bag"),Vector2(14,14))
	var caption := InventorySkin.label(info,"")
	InventorySkin.menu_caption(caption)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var detail := InventorySkin.label(info,"",InventorySkin.SAFE)
	detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.mouse_filter=Control.MOUSE_FILTER_PASS
	var price := InventorySkin.money_box(info)
	var group := ButtonGroup.new()
	for secured in [false,true]:
		var items := kept if secured else lost
		if one_tray and items.is_empty(): continue
		var ids := items.keys()
		if not secured:
			ids.sort_custom(func(a,b): return int(items[a].value)>int(items[b].value))
		var tone := InventorySkin.SAFE if secured else InventorySkin.DANGER
		var symbol := "safe" if secured else "bag"
		var panel := PanelContainer.new()
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var tray_width := maxi(MIN_TRAY,(columns.y if secured else columns.x)*pitch)
		panel.custom_minimum_size.x=tray_width+10
		panel.add_theme_stylebox_override("panel",InventorySkin.flat(InventorySkin.INK.lerp(tone,.045),InventorySkin.LINE.lerp(tone,.42),4,4))
		halves.add_child(panel)
		var stack := InventorySkin.column(panel,3)
		var header := InventorySkin.row(stack,4)
		var heading := "已保全物资" if secured else "遗失物资"
		if preview: heading="阵亡保留" if secured else "阵亡遗失"
		var label := InventorySkin.label(header,heading,tone)
		InventorySkin.menu_caption(label)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var total := 0
		for row: Dictionary in items.values(): total+=int(row.qty)
		if not secured: total=int(report.lost_items)
		label.clip_text=true
		var units := InventorySkin.label(header,count_label(ids.size(),total),InventorySkin.SILVER)
		units.add_theme_font_size_override("font_size",9)
		if ids.is_empty():
			var empty := "没有保住物资" if secured else ("货物无损" if total==0 else "遗失明细未留档")
			var note := InventorySkin.label(stack,empty,InventorySkin.MUTED)
			note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			note.size_flags_vertical=Control.SIZE_EXPAND_FILL
			note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			continue
		var grid := GridContainer.new()
		grid.name="KeptGrid" if secured else "LostGrid"
		grid.columns=mini(ids.size(),tray_width/pitch)
		grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		grid.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation",2)
		grid.add_theme_constant_override("v_separation",2)
		stack.add_child(grid)
		for id: String in ids:
			var row: Dictionary=items[id]
			var cell := item_button(grid,group,pitch)
			var color: Color=ItemDB.get_rarity_info(ItemDB.get_item_rarity(id)).color
			var qty := int(row.qty)
			var key := symbol+"/"+id
			next_tray[key]=qty
			if preview and not _previous_tray.is_empty() and _previous_tray.get(key,0)!=qty:
				cell.modulate=InventorySkin.GOLD
				cell.create_tween().tween_property(cell,"modulate",Color.WHITE,.38)
			var title := Loc.t(ItemDB.get_item(id).name)+"  ×%d"%qty
			var value := int(row.get("value",0))
			var where := "  ·  ".join(row.get("sources",[]))
			cell.accessibility_name=Loc.t(label.text)+" · "+title+" · "+(where if secured else GameState.format_money(value))
			var select := func():
				cell.button_pressed=true
				icon.texture=InventorySkin.symbol(symbol)
				icon.modulate=tone
				caption.text=title
				caption.add_theme_color_override("font_color",InventorySkin.PAPER)
				price.visible=not secured and (preview or lost.size()>1 or value!=int(report.get("lost_value",0)))
				if not secured: InventorySkin.set_money_box(price,value)
				detail.text=where
				detail.tooltip_text=where
				detail.custom_minimum_size.x=minf(260,detail.get_theme_font("font").get_string_size(where,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x+3)
			var payout := bool(row.get("payout",false))
			cell.draw.connect(func():
				draw_find(cell,id,color,qty,false,tone)
				if payout: cell.draw_texture_rect(InventorySkin.symbol("safe"),Rect2(1,1,11,11),false,InventorySkin.GOLD))
			_lead_find=bind_find(cell,select,celebrate,_lead_find)
	_previous_tray=next_tray


static func item_button(grid: GridContainer,group: ButtonGroup,pitch: int) -> Button:
	var cell := Button.new()
	grid.add_child(cell)
	cell.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	cell.custom_minimum_size=Vector2.ONE*(pitch-2)
	cell.toggle_mode=true
	cell.button_group=group
	cell.flat=true
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		cell.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	return cell


static func bind_find(cell: Button,select: Callable,celebrate: bool,lead: Control) -> Control:
	cell.pressed.connect(select)
	cell.mouse_entered.connect(select)
	cell.focus_entered.connect(select)
	if lead==null:
		lead=cell
		select.call()
	if celebrate and not AudioManager.reduce_flash:
		cell.modulate=Color("#665964")
		var reveal := cell.create_tween()
		reveal.tween_interval(.05 + .025 * mini(11,cell.get_index()))
		reveal.tween_property(cell,"modulate",Color.WHITE,.16)
	return lead


static func draw_find(cell: Button,id: String,color: Color,amount: int,first: bool,accent := InventorySkin.GOLD,selling := false,sale_count := 0) -> void:
	var bounds := Rect2(Vector2.ZERO,cell.size)
	var sale := selling and sale_count>0
	var active := cell.button_pressed and not selling
	var edge := accent if sale or active else InventorySkin.LINE.lerp(color,.14)
	var face := InventorySkin.TILE if active or sale else InventorySkin.WELL
	InventorySkin.slot(cell,bounds,face.lerp(color,.08 if active else .025),edge)
	var inset := 4 if cell.size.x>=32 else 2
	InventorySkin.draw_item(cell,id,bounds.grow(-inset),false,Color("#777887") if selling and not sale else Color.WHITE)
	var bar := cell.size.x-6 if active else minf(cell.size.x-6,7)
	cell.draw_rect(Rect2(3,cell.size.y-3,bar,2 if active else 1),color if active else color.darkened(.32 if ItemDB.get_item_rarity(id)<3 else .07))
	if active or sale: InventorySkin.corners(cell,bounds,InventorySkin.Chrome.FOCUS if cell.has_focus() else accent)
	if sale:
		amount = sale_count
		cell.draw_texture_rect(InventorySkin.symbol("coin"),Rect2(2,2,12,12),false)
	elif first:
		cell.draw_rect(Rect2(1,1,6,2),InventorySkin.GOLD)
		cell.draw_rect(Rect2(1,1,2,6),InventorySkin.GOLD)
	if (amount>1 or sale) and cell.size.x>=18:
		var qty := str(amount)
		var width := mini(ceili(InventorySkin.FONT.get_string_size(qty,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x)+3,int(cell.size.x)-2)
		var pos := cell.size-Vector2(width+1,13)
		cell.draw_rect(Rect2(pos,Vector2(width,11)),Color(InventorySkin.INK,.85 if active else .70))
		cell.draw_string(InventorySkin.FONT,pos+Vector2(0,9),qty,HORIZONTAL_ALIGNMENT_CENTER,width,9,InventorySkin.GOLD if sale or active else InventorySkin.SILVER)
