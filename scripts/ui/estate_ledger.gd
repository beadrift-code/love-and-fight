extends RefCounted
## The same saved funds and target as the HUD, steward and departure check.
const Desk := preload("res://scripts/ui/estate_desk.gd")
const Chrome := InventorySkin.Chrome
const Gear := preload("res://scripts/ui/gear_ui.gd")


static func _amount(parent: Control, heading: String, amount: int, color: Color, align: HorizontalAlignment) -> Label:
	var col := InventorySkin.column(parent,2)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Desk.label(col,heading,Desk.QUIET).horizontal_alignment=align
	var value := Desk.label(col,GameState.format_money(amount),color)
	value.horizontal_alignment=align
	return value


static func summary(parent: Control) -> void:
	var due := EstateBusiness.current_tax_target()
	var gap := EstateBusiness.funding_gap()
	var arrears := int(GameState.business.get("arrears",0))
	var term := "今日应缴" if EstateBusiness.tax_due_today() else Loc.t("第 %d 天缴税")%EstateBusiness.next_tax_day()
	if arrears>0 and not EstateBusiness.tax_due_today(): term="须补欠税"
	var row := InventorySkin.row(parent,7)
	row.draw.connect(func():
		var rect := Rect2(Vector2.ZERO,row.size)
		var w := Desk.SKYLINE.get_width()
		var h := Desk.SKYLINE.get_height()
		var crop := Rect2(0,maxf(0,h*.62-rect.size.y*.5),w,minf(h,w*rect.size.y/maxf(1.0,rect.size.x)))
		crop.position.y=minf(crop.position.y,h-crop.size.y)
		row.draw_texture_rect_region(Desk.SKYLINE,rect,crop,Color(.6,.58,.72,.55))
		# The skyline doubles as a permanent record of estate investment.
		var levels: Dictionary=GameState.business.get("facilities",{})
		for i in 5:
			var place: String=["gate","cellar","clock","winch","workshop"][i]
			var src: Rect2=Desk.FRONT[place]
			var extent := (src.size * minf(32.0/src.size.x,39.0/src.size.y)).round()
			var at := Vector2(floorf(row.size.x*.58+(i-2)*33-extent.x*.5),rect.end.y-extent.y)
			var level:=int(levels.get(place,0))
			var shade:=Color("#48465a") if level==0 else (Color("#b8adb1") if level==1 else Color.WHITE)
			row.draw_texture_rect_region(Desk.GATE if place=="gate" else Desk.BUILDINGS,Rect2(at,extent),src,shade)
			if level==2: row.draw_rect(Rect2(at.x+extent.x*.5,rect.end.y-5,2,3),Desk.BRASS))
	InventorySkin.picture(row,InventorySkin.item_preview("find_wax_matrix_book"),Vector2(48,44))
	Desk.label(row,"庄园账本",Desk.BRASS).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Desk.label(row,"第 %d 天"%GameState.day,Desk.CREAM)
	row.add_spacer(false).size_flags_horizontal=Control.SIZE_SHRINK_END
	var values := InventorySkin.column(Gear.inset(parent,9,6),5)
	if GameState.seen_ending:
		Desk.label(values,"终章已定 · 庄园免税",Chrome.MINT)
	else:
		var amounts := InventorySkin.row(values,6)
		var tint := Chrome.MINT if gap==0 else (Desk.RED if arrears>0 or EstateBusiness.tax_days_left()<=3 else Desk.BRASS)
		_amount(amounts,"现金",GameState.gold,Desk.CREAM,HORIZONTAL_ALIGNMENT_LEFT)
		_amount(amounts,term,due,Desk.BRASS,HORIZONTAL_ALIGNMENT_CENTER).name="TaxBill"
		var value := _amount(amounts,"现金缺口" if gap>0 else "缴后可用",gap if gap>0 else GameState.gold-due,Desk.RED if gap>0 else Chrome.MINT,HORIZONTAL_ALIGNMENT_RIGHT)
		value.name="TaxBalance"
		InventorySkin.menu_caption(value,14)
		value.accessibility_name = Loc.t("现金缺口" if gap>0 else "缴后可用")+" "+value.text
		var meter := Gear.meter(values,tint,6)
		meter.name="TaxFunding"
		meter.max_value=maxi(1,due)
		meter.value=mini(GameState.gold,due)
		meter.draw.connect(func():
			for n in range(1,10):
				meter.draw_rect(Rect2(roundf(meter.size.x*n*.1),0,1,meter.size.y),Chrome.INK))
	var net := InventorySkin.row(values,6)
	Desk.label(net,"本季应税收益",Desk.QUIET)
	Desk.label(net,GameState.format_money(int(GameState.business.get("profit",0))))
	Gear.spring(net)
	if not GameState.seen_ending:
		var status := Loc.t("距税期 %d 天")%EstateBusiness.tax_days_left()
		if EstateBusiness.tax_due_today(): status="今日缴税"
		if arrears>0: status="须补欠税"
		if gap==0: status="税款已备足"
		if arrears>0 and GameState.business.get("foreclosure_armed",false):
			var left := int(GameState.business.get("deadline",0)) - GameState.day
			status = Loc.t("今日补缴 · 明日查封") if left<=0 else Loc.t("补缴还剩 %d 天")%left
		var hint := Desk.label(net,status,Chrome.MINT if gap==0 else Desk.BRASS)
		if EstateBusiness.next_tax_day()>=120 and arrears==0:
			hint.mouse_filter=Control.MOUSE_FILTER_PASS
			hint.tooltip_text="第四季起不再运货抵税，底税 17\ued01。\n应税收益超 40\ued01 部分按半计入底税（上限 85\ued01），累进税另算。"


static func details(parent: Control) -> void:
	var accounts: Dictionary=GameState.business.get("accounts",{})
	var entries := InventorySkin.column(parent,3)
	var toggle := Gear.disclosure(parent,"本季流水",entries,"查看经营收支与成本")
	Desk.button_style(toggle)
	toggle.name="LedgerToggle"
	toggle.icon=InventorySkin.symbol("scale")
	parent.move_child(toggle,entries.get_index())
	if EstateBusiness.next_tax_day()>=120 and not GameState.seen_ending:
		var detail := Desk.label(entries,"第四季起不再运货抵税，底税 17\ued01。\n应税收益超 40\ued01 部分按半计入底税（上限 85\ued01），累进税另算。",Desk.QUIET)
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for category: String in accounts:
		var amount := int(accounts[category])
		if amount==0: continue
		var entry := InventorySkin.row(entries,4)
		Desk.label(entry,category,Desk.QUIET).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Desk.label(entry,("+" if amount>0 else "")+GameState.format_money(amount),Desk.RED if amount<0 else Chrome.MINT)
	toggle.disabled=entries.get_child_count()==0
