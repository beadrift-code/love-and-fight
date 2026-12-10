extends Node

var failures := 0
var output := OS.get_environment("LAF_AUCTION_FRAMES")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		get_viewport().push_input(event)


func _click(button: Control) -> void:
	_click_at(button.get_global_rect().get_center())


func _click_at(position: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _control_button(root: Node, words: String) -> Button:
	for node in root.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and node.text == words: return node
	return null


func _snap(id: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if output.is_empty(): return
	await get_tree().create_timer(0.55).timeout
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var frame := get_viewport().get_texture().get_image()
	check(frame.save_png(output.path_join(id + ".png")) == OK, "写入实机帧失败")


func _wait_for(counter: AuctionModal, target: AuctionModal.Phase) -> void:
	for frame in range(8000):
		if counter.phase == target: return
		await get_tree().process_frame
	check(false, "未到达阶段 %s，当前 %s" % [target,counter.phase])


func _watch_entrance(counter: AuctionModal, id: String) -> void:
	await _wait_for(counter,AuctionModal.Phase.ARRIVING)
	var bust := counter._bust
	var first_x := bust.position.x
	var first_y := bust.position.y
	var clip_dir := OS.get_environment("LAF_COUNTER_MOTION_FRAMES")
	var frame := 0
	var steady := true
	var saw_shadow := false
	while counter.phase == AuctionModal.Phase.ARRIVING and frame < 1000:
		steady = steady and bust.scale == Vector2.ONE and absf(bust.position.y-first_y) <= 2
		if counter._walk > 0.30 and counter._walk < 0.48:
			saw_shadow = saw_shadow or (bust.modulate.r < 0.22 and bust.modulate.a == 1)
		if not clip_dir.is_empty() and frame % 4 == 0:
			RenderingServer.force_draw(false)
			var path := clip_dir.path_join("%s_%03d.png" % [id,frame/4])
			check(get_viewport().get_texture().get_image().save_png(path)==OK,"记录来客进场帧")
		frame += 1
		await get_tree().process_frame
	check(steady and saw_shadow and absf(first_x-bust.position.x)>180,"来客等身侧入，在窗边保持实心剪影")
	check(counter.phase==AuctionModal.Phase.OFFER and bust.modulate==Color.WHITE,"人物完全显影后开始交易")
	if not clip_dir.is_empty():
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(clip_dir.path_join(id+"_end.png"))==OK,"记录来客停稳帧")


func _enter(estate: HomesteadScene, kind: String) -> void:
	for spot: Dictionary in estate._hotspots:
		if spot.kind == kind:
			estate.player.global_position = spot.pos + Vector2(0,16)
			estate.cam.reset_smoothing()
			await get_tree().physics_frame
			await get_tree().process_frame
			await get_tree().process_frame
			_key(KEY_E)
			return
	check(false, "庄园缺少 " + kind)


func _ready() -> void:
	AudioManager.muted = true
	SaveSystem.save_path = "user://estate_counter_test_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.prologue_seen = true
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await _enter(estate,"auction")
	var c := estate.auction_modal
	check(c.visible and estate.player.controls_locked and not c._main.visible,"首日仅预告场次")
	_key(KEY_ESCAPE)
	GameState.day = 2
	await _enter(estate,"gatehouse")
	var shop := estate.gatehouse_modal
	_click(shop._main)
	await _watch_entrance(shop,"gatehouse")
	var v := EstateBusiness.visitor()
	var seller: Dictionary = v.patron.duplicate(true)
	var cost := int(v.offer)
	var balance := GameState.gold
	await _snap("shop_unknown")
	_click(shop._lens)
	_click_at(shop._card.get_global_transform()*shop._card._site(0))
	_click_at(shop._card.get_global_transform()*shop._card._site(0))
	check(shop._card.found.size()==1 and shop._card.estimate.is_empty(),"重复线索不刷进度")
	shop.close_modal()
	check(SaveSystem.load_game(),"读取柜台存档")
	await _enter(estate,"gatehouse")
	check(shop._card.found.size()==1,"重进恢复线索")
	check(_same_patron(shop._seller,seller) and shop._slip.detail.contains(seller.trade),"读档后卖方身份与外貌一致")
	_click(shop._lens)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	check(shop._card.estimate.contains("%"),"第二处线索触发估价")
	check(shop._card.estimate_value.contains("含矿"),"落魄矿工估价含附带矿石区间")
	await _snap("shop_estimate")
	# B-06: verify 3-mark reload restores _estimate_progress == 1.0 without clipping
	_click_at(shop._card.get_global_transform()*shop._card._site(2))
	check(shop._card.found.size()==3,"可检出第三处线索")
	shop.close_modal()
	check(SaveSystem.load_game(),"三线索保存可读档")
	await _enter(estate,"gatehouse")
	check(shop._card.found.size()==3 and shop._card._estimate_progress==1.0,"三线索读档估价框不偏移")
	# B-05: verify haggle success updates visitor speech even for guest 0
	var pre_speech := shop._speech.text
	EstateBusiness.visitor().limit = 0.70
	_click(shop._haggle)
	check(shop._negotiated and shop._speech.text != pre_speech and shop._speech.text == AuctionModal.NEGOTIATED_LINES[0],"议价成功后落魄矿工台词更新")
	cost = int(EstateBusiness.visitor().offer)
	_click(shop._main)
	await _wait_for(shop,AuctionModal.Phase.DONE)
	check(GameState.gold==balance-cost and GameState.stash.count_def(v.id)==1,"按价收货，实物入库")
	check(not EstateBusiness.visit_action("deal").is_empty() and GameState.gold==balance-cost,"禁止重复收货")
	shop.close_modal()
	GameState.day = 3
	GameState.stash.add_item_auto("find_royal_orrery",1)
	await _enter(estate,"auction")
	var id := -1
	for i in c._lots.size():
		if c._lots[i].def_id=="find_royal_orrery": id=i
	c._picker.select(id)
	c._select_lot(id)
	check(c._price.value()==1792 and c._price.fields[0].text=="17","起价拆分金银铜")
	for bad in ["","0","-1","1.25","xx","1000000"]:
		c._price.fill(0)
		c._price.fields[0].text=bad
		c._price.fields[0].text_changed.emit(bad)
		check(c._main.disabled,"非法起价不得成交")
	# B-01: 1-copper exploit is blocked by 60% floor
	c._price.fill(1)
	check(c._main.disabled and not EstateBusiness.start_lot(c._lots[id], 1).is_empty(),"禁止 1 铜零风险起拍漏洞")
	c._price.fields[0].text=""
	c._price.fields[1].text="11"
	c._price.fields[2].text="15"
	c._price._normalize()
	check(c._price.value()==125 and c._price.fields[2].text=="5","自动进位")
	c._price.fill(c.recommended)
	await _snap("auction_price")
	var uid := c._lots[id].uid
	var charge := EstateBusiness.opening_cost()
	balance=GameState.gold
	_click(c._main)
	check(GameState.stash.get_by_uid(uid)==null and GameState.gold==balance-charge,"拍品托管并仅扣净开场费")
	var a:=EstateBusiness.auction()
	var bidders: Array = a.patrons.duplicate(true)
	a.caps=[4000,3000,2900,0,0,0]
	await _watch_entrance(c,"auction")
	check(a.bids.size()==1 and int(a.bids[0].amount)==1792,"数字输入成为第一口真实报价")
	c.close_modal()
	check(SaveSystem.load_game(),"从中途竞价存档恢复")
	await _enter(estate,"auction")
	a=EstateBusiness.auction()
	await _wait_for(c,AuctionModal.Phase.DECIDE)
	for i in bidders.size():
		check(_same_patron(c._patrons[i],bidders[i]),"买家重新入席保留身份和外貌")
	check(c._ledger.entries.back().name == bidders[c._lead].name,"报价流水读档后仍对应同一人")
	var pre_shill := int(EstateBusiness.last_real_bid(a).amount)
	check(c._shill10.visible and c._shill25.visible and c._main.text=="落槌成交","自然竞价僵持后进入暗托/落槌决策")
	await _snap("auction_decide")
	# B-01: shill +10% succeeds because buyer 0 cap (4000) covers +10%
	_click(c._shill10)
	await _wait_for(c,AuctionModal.Phase.DECIDE)
	var post_shill := int(EstateBusiness.last_real_bid(a).amount)
	check(post_shill > pre_shill and int(a.shills)==1,"暗托 +10% 逼出买家更高接价")
	await _snap("auction_shill_ok")
	# Reload while in DECIDE restores DECIDE state cleanly
	c.close_modal()
	check(SaveSystem.load_game(),"DECIDE 阶段读档成功")
	await _enter(estate,"auction")
	a = EstateBusiness.auction()
	check(c.phase==AuctionModal.Phase.DECIDE and int(EstateBusiness.last_real_bid(a).amount)==post_shill,"读档恢复暗托后待落槌状态")
	_click(c._main)
	await _wait_for(c,AuctionModal.Phase.DONE)
	check(str(a.result).contains(bidders[c._lead].name),"成交回执使用胜出者姓名")
	var sale:=post_shill
	check(GameState.gold==balance-charge+sale-ceili(sale*0.05),"落槌成交扣手续费后只入账一次")
	balance=GameState.gold
	EstateBusiness.settle_lot()
	check(GameState.gold==balance and not EstateBusiness.auction().active,"再次结算无副作用")
	_click(c._main)
	check(c.phase==AuctionModal.Phase.PREPARE,"同场第二件")
	# B-01: shill overbid triggers 流拍 and returns exact item
	var lot2 := c._lots[0]
	var saved2 := lot2.to_dict()
	var open2 := c.recommended
	_click(c._main)
	var a2 := EstateBusiness.auction()
	a2.caps = [open2, 0, 0, 0, 0, 0]
	await _wait_for(c, AuctionModal.Phase.DECIDE)
	_click(c._shill25)
	await _wait_for(c,AuctionModal.Phase.DONE)
	check(c.phase == AuctionModal.Phase.DONE and bool(a2.shill_failed),"暗托抬爆立刻流拍")
	check(GameState.stash.get_by_uid(lot2.uid).to_dict()==saved2,"暗托流拍原物同一 UID、成本与格位退回")
	_click(c._main)
	check(c.phase==AuctionModal.Phase.PREPARE,"同场第三件")
	var item := c._lots[0]
	var saved:=item.to_dict()
	c._price.fill(99999999)
	_click(c._main)
	await _wait_for(c,AuctionModal.Phase.DONE)
	check(GameState.stash.get_by_uid(item.uid).to_dict()==saved,"流拍原物同一 UID、成本与格位")
	c.close_modal()
	GameState.gold=1000
	GameState.stash.add_item_auto("ore_copper",4)
	check(EstateBusiness.upgrade("workshop")=="修缮完成" and EstateBusiness.level("workshop")==1,"修棚耗费钱料")
	var rows := GameState.stash.rows
	check(SaveSystem.load_game() and GameState.stash.rows==rows,"工棚与仓容读档")
	GameState.day=30
	GameState.business.profit=6000
	check(EstateBusiness.tax()==2470,"首季 60 金收益税单")
	estate.workbench_modal.open_facility("workshop")
	check(estate.workbench_modal.current_tab==5,"Workshop entrance")
	await _snap("workshop")
	for key: String in EstateBusiness.FACILITIES:
		var link := _control_button(estate.workbench_modal,str(EstateBusiness.FACILITIES[key][0]))
		check(link != null,"设施有可达的导航入口 · " + key)
		if link == null: continue
		_click(link)
		await get_tree().process_frame
		await get_tree().process_frame
		check(estate.workbench_modal._facility_focus == key,"从面板切换设施 · " + key)
		if key != "workshop": await _snap(key)
	var ledger := _control_button(estate.workbench_modal,"庄园账本")
	_click(ledger)
	await get_tree().process_frame
	await get_tree().process_frame
	var entries := _control_button(estate.workbench_modal,"本季流水")
	check(entries != null,"可以展开实际收支")
	if entries != null: _click(entries)
	await _snap("accounts")
	estate.workbench_modal.close_modal()
	estate.departure_modal.open_modal()
	estate.departure_modal._choose("shallow")
	check(estate.departure_modal._tax.visible and not estate.departure_modal.tax_confirmed,"Tax confirmation at the lift")
	await _snap("tax")
	check(not estate.departure_modal._routes.visible,"核税时收起选矿层界面")
	var reselect := _control_button(estate.departure_modal,"重选矿层")
	_click(reselect)
	check(estate.departure_modal._routes.visible and not estate.departure_modal.tax_confirmed,"返回路线不会提前确认税单")
	estate.departure_modal._choose("shallow")
	estate.departure_modal.close_modal()
	var prior := GameState.gold
	check(not GameState.begin_deployment("shallow",37).ok and GameState.gold==prior,"确认前不得缴税出发")
	check(GameState.begin_deployment("shallow",37,true).ok and not EstateBusiness.tax_due_today(),"确认税单才出发")
	check(GameState.business.arrears==2470-prior and GameState.business.deadline==35,"欠款冻结给五日宽限")
	check(GameState.business.sealed=="workshop","暂封已修设施")
	var stack:=ItemInstance.create("ore_copper",3)
	stack.cost_basis=10
	var part:=stack.split_off(2)
	check(part.cost_basis==6 and stack.cost_basis==4,"拆堆成本守恒，余数留末份")
	_test_season()
	_test_sellers()
	_test_expanded_pool()
	await _test_overdue_and_stash_seal(estate)
	_test_haggle_lines(shop)
	await _test_patrons(shop)
	_test_failed_return()
	_test_facilities()
	_test_calendar()
	_test_sale_proceeds()
	SaveSystem.delete_save()
	print("ESTATE BUSINESS: %d failures" % failures)
	get_tree().quit(1 if failures else 0)


func _test_season() -> void:
	check(GameState.stash.closed_rows==1,"查封仓库只关闭扩建行")
	for day in range(31,36):
		GameState._advance_to_next_day()
		check(GameState.day==day and GameState.begin_deployment("shallow",47).ok,"宽限仍可下井")
	var bill := int(GameState.business.arrears)
	var money := GameState.gold
	var pledge := ItemInstance.create("relic_heart_of_moon",1)
	GameState.store_at_home(pledge)
	var value:=EstateBusiness.valuation(pledge)*60/100
	var extra := maxi(0,bill-money-value)
	GameState.gold+=extra
	var before:=GameState.to_save_dict()
	check(EstateBusiness.apply_tax([pledge.uid],GameState.gold,false).is_empty(),"宽限末日可以自选抵扣")
	check(GameState.business.arrears==0 and EstateBusiness.level("workshop")==1 and GameState.stash.closed_rows==0,"补缴后解封")
	check(GameState.gold==maxi(0,value+money+extra-bill),"抵押找零准确")
	check(EstateBusiness.receipt(before,"").is_empty() and SaveSystem.load_game() and GameState.business.arrears==0,"新税季读档后已还欠款不再征收")
	GameState.day=60
	GameState.business.profit=0
	check(EstateBusiness.tax()==3500,"第二季基础税")
	GameState.seen_ending=true
	check(EstateBusiness.tax()==0 and not EstateBusiness.tax_due_today(),"剧情免税")
	var legacy:=GameState.to_save_dict()
	legacy.erase("business")
	GameState.load_save_dict(legacy)
	check(GameState.business.is_empty(),"旧档从零开始记账")


func _test_sellers() -> void:
	GameState.reset_new_game()
	GameState.gold=10000
	for day in range(2,8):
		GameState.day=day
		var visit:=EstateBusiness.visitor()
		check(visit.who==day-2 and visit==EstateBusiness.visitor(),"同日访客稳定")
		if day==2:
			visit.limit=0.70
			var first:=int(visit.offer)
			EstateBusiness.visit_action("haggle")
			check(visit.haggled and visit.offer<first and not EstateBusiness.visit_action("haggle").is_empty(),"只可议价一次")
			check(EstateBusiness.visit_action("deal").is_empty(),"矿匣成交")
			var basis:=0
			for item in GameState.stash.items: basis+=item.cost_basis
			check(basis==visit.offer,"矿匣产物继承完整购价")
		elif day==3:
			visit.limit=0.95
			EstateBusiness.visit_action("haggle")
			check(visit.done and not visit.accepted,"议价失败当日收摊")
		elif day==5:
			EstateBusiness.visit_action("deal")
			var armor: ItemInstance = GameState.stash.items.back()
			check(armor.durability < armor.get_max_durability(),"逃兵出售有真实磨损的护具")
		elif day==7:
			GameState.backpack.add_item_auto("ore_copper",1)
			var previous:=GameState.gold
			check(EstateBusiness.visit_action("deal").is_empty() and GameState.gold==previous+visit.offer,"信使求购按价给钱")
		else: check(EstateBusiness.visit_action("pass").is_empty() and visit.done,"允许送客")
	GameState.day=8
	var active:=EstateBusiness.visitor()
	var original_path:=SaveSystem.save_path
	SaveSystem.save_path="user://missing_business_test_directory/fail.json"
	var previous:=GameState.to_save_dict()
	check(not EstateBusiness.visit_action("deal").is_empty() and not EstateBusiness.visitor().done and GameState.gold==previous.gold,"存档失败不扣款也不成交")
	SaveSystem.save_path=original_path
	check(EstateBusiness.visitor().id==active.id,"重试时仍为同批来货")


func _test_failed_return() -> void:
	GameState.reset_new_game()
	GameState.day=3
	var gear:=ItemInstance.create("arm_hunter_coat")
	gear.durability=8
	gear.insured=true
	gear.cost_basis=71
	GameState.stash.try_place_instance_auto(gear)
	var original:=gear.to_dict()
	var value:=EstateBusiness.valuation(gear)
	var charge:=EstateBusiness.opening_cost()
	GameState.gold=charge
	check(EstateBusiness.start_lot(gear,99999).is_empty(),"真实装备托管")
	check(not GameState.stash.can_place(ItemInstance.create("ore_iron"),gear.gx,gear.gy,false),"退件格位受保护")
	check(SaveSystem.load_game() and GameState.stash.reserved_return.has_area(),"读档恢复托管")
	check(EstateBusiness.settle_lot(true).is_empty(),"未出价流拍")
	check(GameState.stash.get_by_uid(gear.uid).to_dict()==original and int(GameState.business.fees)==EstateBusiness.fee(value,gear.display_grade()),"同一装备带成本耐久投保退回，费用记欠")


func _test_facilities() -> void:
	GameState.reset_new_game()
	GameState.gold=50000
	GameState.stash.add_item_auto("ore_iron",32)
	GameState.stash.add_item_auto("ore_copper",24)
	for key in EstateBusiness.FACILITIES:
		for rank in [1,2]:
			EstateBusiness.upgrade(key)
			check(EstateBusiness.level(key)==rank,"Site upgrade "+key)
	check(MineCamp.cargo_remaining()==5 and RaidRoutes.quote("crypt",0,40).fee==40,"Winch upgrades")
	EstateBusiness.harvest()
	var received:=GameState.stash.count_def("med_antidote")
	EstateBusiness.harvest()
	check(received>=2 and GameState.stash.count_def("med_antidote")==received,"One delivery a day")
	var armor: ItemInstance=GameState.equip_slots.armor
	armor.durability=4
	var price:=GameState.get_repair_all_cost()
	var balance:=GameState.gold
	check(GameState.repair_all_equipped().ok and armor.cost_basis==price and GameState.gold==balance-price,"Discounted actual repair cost")


func _test_calendar() -> void:
	GameState.reset_new_game()
	var tax_days := 0
	for today in range(1,36):
		check(GameState.day==today,"Calendar advances once per night")
		if EstateBusiness.tax_due_today(): tax_days+=1
		if today==30: GameState.gold=30
		check(GameState.begin_deployment("shallow",500+today,today==30).ok,"Scheduled departure")
		if today==30:
			check(SaveSystem.load_game() and not EstateBusiness.tax_due_today(),"Reload cannot issue a second bill")
		if today%3==0: GameState.fail_raid_death("calendar",0,0,0)
		else: GameState.complete_raid_extraction("calendar",0,0,0)
	check(GameState.day==36 and tax_days==1 and int(GameState.business.get("arrears",0))>0,"35 nights, one bill, unpaid balance carried past grace")


func _test_expanded_pool() -> void:
	GameState.reset_new_game()
	GameState.business.facilities = {"gate": 2}
	var card_script := preload("res://scripts/ui/counter_item_card.gd")
	var seen_ids := {}
	var known := {}
	for who in range(5):
		for id: String in EstateBusiness.VISITOR_POOLS[who]: known[id] = true
	check(known.size() == 22 and card_script.IDS.size() == 22,"五类售客可生成全部 22 件鉴宝样本")
	for i in card_script.IDS.size():
		var id: String = card_script.IDS[i]
		var art := InventorySkin.item_preview(id)
		check(known.has(id) and art.resource_path == "res://assets/sprites/items/inspection/%s.png" % id,"鉴宝收入货池并绑定检视图 · "+id)
		var pixels := Image.new()
		if pixels.load_png_from_buffer(FileAccess.get_file_as_bytes(art.resource_path)) != OK:
			check(false,"无法读取鉴宝热点贴图 · "+id)
			continue
		for uv: Vector2 in card_script.SITES[i]:
			var texel := Vector2i(uv * Vector2(pixels.get_size()))
			check(pixels.get_pixelv(texel).a > 0.5,"鉴宝热点位于物件实体上 · "+id)
	var prev_who := -1
	for d in range(8, 28):
		GameState.day = d
		var v := EstateBusiness.visitor()
		check(int(v.who) != prev_who, "第 8 天起访客不连续重复")
		prev_who = int(v.who)
		seen_ids[str(v.id)] = true
		if int(v.who) != 5:
			check(str(v.id) in card_script.IDS, "访客来货 %s 均有放大镜特征数据" % str(v.id))
	check(seen_ids.size() >= 8, "扩展门房货池覆盖多样藏品（实测 %d 种）" % seen_ids.size())


func _test_overdue_and_stash_seal(estate: HomesteadScene) -> void:
	GameState.reset_new_game()
	GameState.day = 30
	GameState.gold = 100
	GameState.stash.add_item_auto("find_royal_orrery", 1)
	check(GameState.begin_deployment("shallow", 91, true).ok, "无设施欠税亦可出发进入宽限")
	check(GameState.business.get("sealed", "") == "stash" and GameState.stash.closed_rows == 1, "无已修设施时改封主仓底行")
	var legacy := GameState.to_save_dict()
	legacy.business.erase("sealed")
	GameState.load_save_dict(legacy)
	check(GameState.stash.closed_rows == 1 and GameState.business.get("sealed") == "stash","旧欠税档恢复主仓底行查封")
	var base_arrears := int(GameState.business.arrears)
	for _i in range(5):
		GameState._advance_to_next_day()
	check(GameState.day == 35 and not EstateBusiness.is_overdue() and int(GameState.business.arrears) == base_arrears, "宽限期最后一天不加收滞纳金")
	GameState._advance_to_next_day()
	check(GameState.day == 36 and EstateBusiness.is_overdue(), "第 36 天进入逾期状态")
	var day36_arrears := int(GameState.business.arrears)
	check(day36_arrears > base_arrears, "逾期每日加收 5% 滞纳金")
	var lot := EstateBusiness.lots()[0]
	check(EstateBusiness.start_lot(lot, EstateBusiness.min_opening(EstateBusiness.valuation(lot))).contains("逾期"), "逾期期间教会暂禁拍卖")
	var desk := estate.workbench_modal
	desk.open_facility("")
	await _snap("overdue")
	GameState.gold = day36_arrears + 500
	desk.refresh_ui()
	await get_tree().process_frame
	await get_tree().process_frame
	var pay := _control_button(desk,"现金补缴")
	check(pay != null and not pay.disabled,"账本提供补缴入口")
	if pay != null: _click(pay)
	check(GameState.gold == 500 and int(GameState.business.arrears) == 0,"从账本实际补缴逾期欠税")
	desk.close_modal()
	check(not EstateBusiness.is_overdue() and GameState.stash.closed_rows == 0 and GameState.business.get("sealed", "") == "", "清缴后立刻解封并恢复拍卖资格")


func _test_sale_proceeds() -> void:
	# Use actual settlement, with the opening charge and commission, across a full preference cycle.
	GameState.reset_new_game()
	for specimen: Array in [["find_porter_badge",1],["find_porter_badge",3],["find_tram_punch",1],["find_royal_orrery",1]]:
		var id: String = specimen[0]
		var units: int = specimen[1]
		var premiums := 0
		var total := 0
		var direct := 0
		for dealer in ["smith","alchemy","furniture"]:
			direct = maxi(direct,GameState.merchant_buyback_price(id,dealer) * units)
		for n in range(36):
			GameState.day = 3*(n+1)
			var lot := ItemInstance.create(id,units)
			lot.uid = 700000 + n
			GameState.stash.try_place_instance_auto(lot)
			var base := EstateBusiness.valuation(lot)
			var cash := GameState.gold
			var error := EstateBusiness.start_lot(lot,roundi(base*0.8))
			check(error.is_empty(),"按建议价开场")
			if not error.is_empty(): continue
			check(EstateBusiness.settle_lot(true).is_empty(),"真实竞价结算")
			var proceeds := GameState.gold - cash
			total += proceeds
			if proceeds > direct: premiums += 1
		print("ESTATE MARKET | ", id, " x",units," | mean ", snappedf(total/36.0,0.1)," | merchant ",direct," | premium ", premiums,"/36")
		if id == "find_royal_orrery": check(total > 36 * direct,"天球仪跨场次平均实收高于商人")
	check(EstateBusiness._visitor_who_for_day(4096) != EstateBusiness._visitor_who_for_day(4095),"长档排班无栈溢出和连客")


func _test_haggle_lines(shop: AuctionModal) -> void:
	GameState.reset_new_game()
	for i in EstateBusiness.VISITORS.size():
		GameState.day = i+2
		var visit := EstateBusiness.visitor()
		visit.welcomed = true
		visit.limit = 0.70
		shop.open_modal()
		shop._negotiate()
		check(shop._speech.text == AuctionModal.NEGOTIATED_LINES[i],"六位访客议价后显示各自回应")
		shop.close_modal()


func _test_patrons(shop: AuctionModal) -> void:
	GameState.reset_new_game()
	GameState.patron_seed = 347910
	var faces := {}
	var coats := {}
	var rough_portraits := 0
	var previous_face := -1
	for day in range(2,74):
		GameState.day = day
		var visit := EstateBusiness.visitor()
		var person: Dictionary = visit.patron
		faces[int(person.face)] = true
		coats[int(person.coat)] = true
		check(int(person.face) != previous_face,"相邻门房来客不重复面孔")
		previous_face = int(person.face)
		if int(person.face) >= 16 and int(person.coat) >= 8 and rough_portraits < 4:
			visit.welcomed = true
			shop.open_modal()
			check(shop._bust.visible and shop._seller == person,"普通镇民穿破旧衣物实际入场")
			await _snap("workworn_%d" % rough_portraits)
			rough_portraits += 1
			shop.close_modal()
	check(faces.size()==24 and coats.size() >= 12 and rough_portraits==4,"门房出现全部 24 张面孔与破旧服装")
	var roster := EstateBusiness.Patrons.bidders(12,1)
	var names := {}
	var portraits := {}
	for buyer: Dictionary in roster:
		names[buyer.name] = true
		portraits[buyer.face] = true
	check(names.size() == 6 and portraits.size() == 6,"同件拍品的六位买家可以清楚区分")
	check(roster != EstateBusiness.Patrons.bidders(12,2),"次件拍品生成新一组来客")
	var seed_before := GameState.patron_seed
	GameState.patron_seed += 1
	check(roster != EstateBusiness.Patrons.bidders(12,1),"不同庄园档的来客不同")
	GameState.patron_seed = seed_before
	GameState.day = 12
	var visit := EstateBusiness.visitor()
	var original_goods := str(visit.id)
	visit.erase("patron")
	var legacy := GameState.to_save_dict()
	legacy.erase("patron_seed")
	GameState.load_save_dict(legacy)
	var upgraded := EstateBusiness.visitor()
	check(upgraded.has("patron") and upgraded.id == original_goods,"旧门房来货补生身份并保留商品")
	GameState.load_save_dict(legacy)
	check(upgraded.patron == EstateBusiness.visitor().patron,"同一旧档迁移后外貌稳定")
	var lot := ItemInstance.create("find_cap_badge")
	GameState.stash.try_place_instance_auto(lot)
	check(EstateBusiness.start_lot(lot,EstateBusiness.valuation(lot)).is_empty(),"旧档可以买入拍卖场次")
	var auction := EstateBusiness.auction()
	auction.erase("patrons")
	var caps: Array = auction.caps.duplicate()
	check(EstateBusiness.auction().patrons.size() == 6 and auction.caps == caps,"旧拍卖场次补回买家并保留报价上限")


func _same_patron(actual: Dictionary, expected: Dictionary) -> bool:
	if actual.name != expected.name or actual.trade != expected.trade: return false
	for key in ["face","coat","dye","build","fastener"]:
		if int(actual[key]) != int(expected[key]): return false
	return true
