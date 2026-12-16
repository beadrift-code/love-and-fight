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
		if node.is_visible_in_tree() and Loc.t(node.text) == Loc.t(words): return node
	return null


func _snap(id: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if output.is_empty(): return
	await get_tree().create_timer(1.50 if id=="auction_close_report" else 0.55).timeout
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var frame := get_viewport().get_texture().get_image()
	check(frame.save_png(output.path_join(id + ".png")) == OK, "写入实机帧失败")


func _check_forge_window(bench: WorkbenchModal) -> void:
	var snapshot := GameState.to_save_dict()
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	var part := ItemInstance.create("mod_rotary_mag")
	gun.quality = 3
	gun.affixes = [{"id":"quick","value":13},{"id":"breaker","value":30}]
	GameState.equip_item_instance("primary",gun)
	GameState.stash.try_place_instance_auto(part)
	GameState.stash.add_item_auto("ore_iron",1)
	GameState.gold = 1000
	bench._gear_uid = gun.uid
	bench.open_tab(0)
	await get_tree().process_frame
	check(_control_button(bench,"装入")==null,"Reforge view hides fitting actions")
	_click(bench.find_child("FittingPage",true,false))
	await get_tree().process_frame
	check(not bench._forge_footer.visible and bench._gear_uid==gun.uid,"Fitting has no paid reroll actions")
	var install := _control_button(bench,"装入")
	check(install!=null,"有适配件时提供安装入口")
	if install:
		bench._scroll.ensure_control_visible(install)
		await get_tree().process_frame
		await _snap("fitting_preview")
		_click(install)
		check(gun.sockets.get("breech",{}).get("uid")==part.uid,"点击安装后同一配件进入膛室")
	await get_tree().process_frame
	_click(bench.find_child("ReforgePage",true,false))
	await get_tree().process_frame
	var reforge := _control_button(bench,"普通重铸")
	check(reforge != null,"已装备武器显示重铸入口")
	if reforge:
		check(bench._forge_footer.is_ancestor_of(reforge) and not bench._scroll.is_ancestor_of(reforge), "Reforge controls stay outside the scroll view")
		await get_tree().process_frame
		reforge.grab_focus()
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = true
		get_viewport().push_input(event)
		await get_tree().create_timer(0.65).timeout
		event.pressed = false
		get_viewport().push_input(event)
		check(bench._last_forge_uid==gun.uid and bench._prior_traits.contains("快手") and gun.sockets.get("breech",{}).get("uid")==part.uid,"重铸结果对照原词条且保留实装配件")
		bench._scroll.scroll_vertical=0
		await _snap("reforge_result")
	bench.close_modal()
	GameState.load_save_dict(snapshot)

func _wait_for(counter: AuctionModal, target: AuctionModal.Phase) -> void:
	for frame in range(8000):
		if counter.phase == target: return
		await get_tree().process_frame
	check(false, "未到达阶段 %s，当前 %s" % [target,counter.phase])


func _watch_entrance(counter: AuctionModal, id: String) -> void:
	await _wait_for(counter,AuctionModal.Phase.ARRIVING)
	if not counter.gatehouse:
		check(counter._painting.find_children("*","Polygon2D").is_empty() and not counter._ledger.is_visible_in_tree(),"包厢不展示人脸和身份栏")
		await _wait_for(counter,AuctionModal.Phase.OFFER)
		var call := "%02d号喊价  %s" % [EstateBusiness.Patrons.paddle(counter._lead), GameState.format_money(counter.offer)]
		check(counter._props.price_line==call and counter._clock-counter._call_time<0.1,"最新号牌与现场喊价在同一帧出现")
		check(counter._floor.room.material is ShaderMaterial and counter._floor.people.visible and counter._floor.calls.size()==1 and counter._floor.calls[0].buyer==counter._lead and counter._floor.calls[0].amount==counter.offer,"大厅灯光独立，首笔浮价与真实买家和金额对应")
		return
	check(counter._painting.find_children("*","Polygon2D").is_empty() and not counter._speech.visible,"俯视桌面不展示来客和对白")
	await _wait_for(counter,AuctionModal.Phase.OFFER)
	check(counter._view.shadow_item.visible and not counter._card.revealed,"桌面只展示未查验来货")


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


func _walk_to(player: PlayerSide, x: float, climb := false) -> void:
	var up := InputEventKey.new()
	up.keycode = KEY_W
	up.pressed = climb
	if climb: Input.parse_input_event(up)
	var direction := signf(x-player.position.x)
	var input := InputEventKey.new()
	input.keycode = KEY_D if direction > 0 else KEY_A
	input.pressed = true
	Input.parse_input_event(input)
	Input.flush_buffered_events()
	for frame in range(320):
		await get_tree().physics_frame
		if (x-player.position.x)*direction <= 1.0: break
		# The window server may clear held input on focus loss during recording.
		# Reassert only the original held keys, preserving physics and the timeout.
		if not get_window().has_focus() and DisplayServer.get_name()!="headless":
			if climb and not Input.is_key_pressed(KEY_W): Input.parse_input_event(up)
			if not Input.is_key_pressed(input.keycode): Input.parse_input_event(input)
			Input.flush_buffered_events()
	if climb:
		up.pressed = false
		Input.parse_input_event(up)
	input.pressed = false
	Input.parse_input_event(input)
	Input.flush_buffered_events()
	for frame in 4: await get_tree().physics_frame


func _walk_upper_street(estate: HomesteadScene) -> void:
	var p := estate.player
	var ground := HomesteadScene.GROUND_Y * 16
	p.position = Vector2(41.4*16,ground-1)
	for frame in 6: await get_tree().physics_frame
	await _walk_to(p,34*16)
	check(absf(p.position.y-ground)<2,"横走到铁匠铺保持在街面")
	await _walk_to(p,42*16)
	await _walk_to(p,22*16,true)
	check(absf(p.position.y-(ground-64))<5 and estate._nearest_hotspot.get("kind")=="accounts","街面沿楼梯步行到二楼账房")
	_key(KEY_E)
	check(estate.workbench_modal.visible and estate.workbench_modal.current_tab==5,"二楼门打开账本")
	estate.workbench_modal.close_modal()
	await _walk_to(p,19.2*16)
	await _walk_to(p,29*16-8,true)
	check(absf(p.position.y-(ground-128))<5,"折返楼梯步行到三层平台")
	await _walk_to(p,24*16)
	await _snap("west_arcade")
	_key(KEY_E)
	check(estate.auction_modal.visible,"从三层门进入拍卖厅")
	estate.auction_modal.close_modal()


func _check_unsold_copper_rounding() -> void:
	GameState.reset_new_game()
	GameState.day = 3
	var crown := ItemInstance.create("helm_abyss_crown")
	var rng := RandomNumberGenerator.new()
	rng.seed = 461
	crown.roll_gear(4,rng)
	for condition in range(1,ceili(crown.get_max_durability())+1):
		crown.durability = condition
		if EstateBusiness.valuation(crown)==350: break
	check(EstateBusiness.valuation(crown)==350,"流拍回归使用估价 350 铜的四档旧冠")
	GameState.stash.try_place_instance_auto(crown)
	check(EstateBusiness.start_lot(crown,3500).is_empty(),"旧冠进入拍卖托管")
	var before := GameState.gold
	check(int(EstateBusiness.auction().fee)==49,"350 铜的 14% 流拍费精确到 49 铜")
	var legacy := GameState.to_save_dict()
	legacy.business.auction.fee = 50
	GameState.load_save_dict(legacy)
	check(int(EstateBusiness.auction().fee)==49,"读取尚未落槌的旧拍品时更正估费")
	check(EstateBusiness.settle_lot(true).is_empty(),"旧冠无人跟价后落槌")
	check(SaveSystem.load_game() and before-GameState.gold==49
		and int(EstateBusiness.auction().settlement.fee)==49 and GameState.stash.get_by_uid(crown.uid)!=null,
		"流拍扣款、回执与退回原物在读档后相符")


func _ready() -> void:
	AudioManager.muted = true
	SaveSystem.save_path = "user://estate_counter_test_%d.json" % OS.get_process_id()
	_check_unsold_copper_rounding()
	var stack_test := GridInventory.new()
	check(stack_test.add_item_auto("find_cap_badge",1)==0 and stack_test.add_item_auto("find_cap_badge",1)==0
		and stack_test.items.size()==1 and stack_test.count_def("find_cap_badge")==2, "同类帽徽合并不丢件")
	GameState.reset_new_game()
	GameState.patron_seed = 7
	GameState.prologue_seen = true
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await _walk_upper_street(estate)
	await _enter(estate,"auction")
	var c := estate.auction_modal
	check(c.visible and estate.player.controls_locked and c._welcome.visible and c._shelf_note.text.contains("第 3 天") and not c._main.visible,"休拍日可进迎宾页查看下场日期")
	_key(KEY_ESCAPE)
	GameState.day = 2
	await _enter(estate,"gatehouse")
	var shop := estate.gatehouse_modal
	await _watch_entrance(shop,"gatehouse")
	var v := EstateBusiness.visitor()
	var seller: Dictionary = v.patron.duplicate(true)
	var cost := int(v.offer)
	GameState.gold = maxi(GameState.gold, cost+ceili(cost*.22)+100)
	var balance := GameState.gold
	await _snap("shop_unknown")
	_click(shop._look)
	check(shop._card.visible and shop._card.lens and shop._card.unknown and not shop._card.revealed,"开镜只看局部")
	for i in 3:
		shop._card.examine(shop._card._site(i))
		shop._card._process(1.0)
		check(v.found.size()==i+1 and GameState.gold==balance,"物痕落盘，不扣费")
		if i==1: await _snap("shop_lens")
	check(EstateBusiness.evidence_rate(v)==14 and not shop._card.revealed,"物痕支持议价，不直接揭晓")
	check(int(v.old_offer)==cost and shop.offer==int(v.offer) and shop._bid==int(v.offer),"卖家改口时原价、现价和报价盘同步")
	cost = int(v.offer)
	check(shop.visible and not shop._card.visible and shop._lens.has_focus(),"第三次查验自动收镜，焦点回到出价")
	check(EstateBusiness.gatehouse_verdict({"bought":0,"sold":0,"spent":100})=="交了学费","只付鉴定费也计损失")
	_click(shop._lens)
	check(shop._senior.visible and shop._junior.visible and not shop._card.visible,"两级鉴定可选，密封时不露货物")
	var fee := EstateBusiness.appraisal_fee(int(v.offer),2)
	check(fee==100 and shop._senior.text.ends_with(GameState.format_money(100)) and shop._junior.text.ends_with(GameState.format_money(20)), "高级一金、初级两银")
	check(shop._junior.disabled and not EstateBusiness.appraise_parcel(1).is_empty(),"查完三处不能再付费定位")
	_click(shop._senior)
	if cost<fee: _click(shop._senior)
	var insight := shop._insight(v)
	var estimate := insight.get_slice("\n",1)
	check(int(v.get("expert",0))==2 and GameState.gold==balance-fee and "，" in insight.get_slice("\n",0)
		and estimate.begins_with("预计回收 ") and " 至 " in estimate,"高级鉴定按牌价获得线索和区间")
	check(not EstateBusiness.appraise_parcel(1).is_empty() and GameState.gold==balance-fee,"同一包裹不重复收费")
	await _snap("shop_estimate")
	shop.close_modal()
	check(SaveSystem.load_game(),"鉴定存档可读取")
	await _enter(estate,"gatehouse")
	check(EstateBusiness.visitor().found.size()==3 and shop._insight(EstateBusiness.visitor())==insight and not shop._senior.visible and shop._card.windows.size()==3,"重进柜台保留线索和估价，不能刷结果")
	check(shop.offer==cost and shop._bid==cost,"读档沿用查验后的卖家报价")
	check(_same_patron(shop._seller,seller) and seller.trade in shop._board_title.text,"读档后卖方身份与肖像一致")
	var speech := shop._speech
	await get_tree().process_frame
	check(Loc.t(shop._advice.text)==Loc.t(insight),"Appraisal keeps its translated clues and estimate")
	check(not speech.visible and shop._advice.visible and shop._advice.get_visible_line_count()==shop._advice.get_line_count() and shop._board.get_global_rect().encloses(shop._advice.get_global_rect()),"无对白，已付费鉴定完整保留在账本中")
	check(not str(ItemDB.get_item(v.id).name) in speech.text and shop._props.object==AuctionModal.PARCEL,"买前估价不揭晓具体品名")
	await _snap("gatehouse_full_speech")
	EstateBusiness.visitor().limit = 0.70
	if cost>=5:
		_click(shop._lens)
		_click(shop._view.booth.arrows[5])
		check(shop._bid==cost-1 and GameState.gold==balance-fee and not EstateBusiness.visitor().done,"递价前按当前报价调低一档，不会扣款")
	cost = shop._bid
	_click(shop._main)
	check(shop.phase==AuctionModal.Phase.LEAVING and shop._card.revealed and shop._props.object!=AuctionModal.PARCEL,"卖方接价即付款开箱")
	await _wait_for(shop,AuctionModal.Phase.DONE)
	await _snap("shop_verified")
	var spent := cost+fee
	check(EstateBusiness.gatehouse_book().expert_fees==fee,"成交保留全额鉴定费")
	check(GameState.gold==balance-spent and int(EstateBusiness.visitor().offer)==cost and GameState.stash.count_def(v.id)==1,"实际成交价和鉴定费各扣一次，实物入库")
	check(not EstateBusiness.parcel_bid(cost).is_empty() and GameState.gold==balance-spent,"禁止重复收货")
	var seen_faces := [int(seller.portrait)]
	var stock_in := EstateBusiness.resale_value(v.id,int(v.qty))
	var stock_out := 0
	var received := 0
	var buys := 1
	var sales := 0
	for number in range(2,EstateBusiness.VISITS_PER_DAY+1):
		_click(shop._main)
		var queued := EstateBusiness.visitor()
		check(queued.number==number and shop.phase==AuctionModal.Phase.ARRIVING and int(queued.patron.portrait) not in seen_faces,"下一位单独入场且不重复")
		seen_faces.append(int(queued.patron.portrait))
		shop.close_modal()
		check(SaveSystem.load_game(),"接待序号可读档")
		shop.open_modal()
		check(EstateBusiness.visitor().number==number and shop.phase==AuctionModal.Phase.OFFER,"重开柜台续接同一位")
		if queued.who==5 and sales==0:
			GameState.backpack.add_item_auto(queued.id,1)
			received += int(queued.offer)
			stock_out += EstateBusiness.resale_value(queued.id)
			sales += 1
			_click(shop._main)
		elif queued.who!=5 and buys==1:
			GameState.gold += int(queued.offer)
			shop._refresh()
			spent += int(queued.offer)
			stock_in += EstateBusiness.resale_value(queued.id,int(queued.qty))
			buys += 1
			_click(shop._main)
		else: _click(shop._pass)
		await _wait_for(shop,AuctionModal.Phase.DONE)
		check(shop._day_report.visible==(number==EstateBusiness.VISITS_PER_DAY),"只在第十位离场后自动出账")
	check(not EstateBusiness.next_visitor().is_empty(),"第十位离开后当日收摊")
	var book := EstateBusiness.gatehouse_book()
	check(book.spent==spent and book.received==received and book.stock_in==stock_in and book.stock_out==stock_out,"来客日结按交易时的货物估值和实际报价记账")
	check(book.gain-book.loss==received-spent+stock_in-stock_out,"每笔赚亏加总等于现金和货值净变动")
	check(book.bought==buys and book.sold==sales and book.passed==10-buys-sales,"每位客人只入账一次")
	await _snap("gatehouse_day_book")
	check(shop._day_report._close.has_focus(),"日结弹窗独占确认键")
	check(shop._day_report._overview.is_visible_in_tree() and not shop._day_report._details.visible,"回收结算先看总览")
	_key(KEY_LEFT)
	_key(KEY_ENTER)
	check(shop._day_report._details.is_visible_in_tree() and shop._day_report._more.has_focus(),"方向键可查看收支明细")
	_key(KEY_ENTER)
	check(shop._day_report._overview.is_visible_in_tree(),"收支明细可返回总览")
	check(shop._day_report._total.text==GameState.format_money(stock_in) and shop._day_report._stamp.modulate.a==1,"提前翻明细再返回时显示最终估值和评语")
	_click(shop._day_report._close)
	check(not shop.visible and SaveSystem.load_game() and EstateBusiness.visitor().book_seen,"收账离席后记录已读")
	shop.open_modal()
	check(not shop._day_report.visible and shop._main.text=="查看日结","已读日结可回看")
	_click(shop._main)
	check(shop._day_report.visible and EstateBusiness.gatehouse_book()==book,"查账不重记交易")
	var receipt := shop._day_report
	check(receipt._total.text==GameState.format_money(0) and receipt._stamp.modulate.a==0,"重看日结从零起数")
	receipt._reveal.custom_step(0.4)
	check(receipt._total.text!=GameState.format_money(0) and receipt._total.text!=GameState.format_money(stock_in) and receipt._stamp.modulate.a==0,"数额滚动时不露评语")
	receipt._reveal.custom_step(0.48)
	check(receipt._total.text==GameState.format_money(stock_in) and receipt._stamp.modulate.a==0,"估值停稳后留出读数时间")
	receipt._reveal.custom_step(0.6)
	check(receipt._stamp.modulate.a==1 and receipt._stamp.position.y==0 and receipt._stamp.scale==Vector2.ONE,"评语在预留位置落印")
	_key(KEY_ESCAPE)
	check(not shop.visible,"返回键可收账离席")
	GameState.day = 3
	var player_stock := GameState.to_save_dict()
	for grid in GameState.owned_grids(): grid.clear()
	GameState.stash.add_item_auto("find_map_roller",1)
	await _enter(estate,"auction")
	check(c._welcome.visible and c._shelf.get_child_count()==0 and c._shelf_note.text.contains("暂无合格拍品") and not c._main.visible,"仅有一金整的货时解释空货架且无法上拍")
	_key(KEY_ESCAPE)
	GameState.load_save_dict(player_stock)
	GameState.stash.add_item_auto("find_royal_orrery",1)
	# The 3x4 shelf needs at least 13 eligible pieces for paging.
	for i in 7: GameState.stash.add_item_auto("find_pharmacy_tabletpress",1,false,true,true)
	for sample in ["find_chainpipe_tongs","find_map_roller","find_pharmacy_tabletpress","find_rail_regulator","find_burnisher_wheel","find_vent_anemometer","find_hand_crank_drill","find_bore_corer"]: GameState.stash.add_item_auto(sample,1)
	await _enter(estate,"auction")
	var id := -1
	for i in c._lots.size():
		if c._lots[i].def_id=="find_royal_orrery": id=i
	check(c.phase == AuctionModal.Phase.WELCOME and c._welcome.visible and not c._price.visible,"入场先选货，选中前不显示起拍价")
	var eligible := c._lots.map(func(it): return it.def_id)
	check("find_pharmacy_tabletpress" in eligible and "find_chainpipe_tongs" not in eligible and "find_map_roller" not in eligible,"99 铜与 100 铜不入册，101 铜入册")
	for blocked in ["find_chainpipe_tongs","find_map_roller"]:
		var rejected: ItemInstance = GameState.stash.items.filter(func(it): return it.def_id==blocked)[0]
		var wallet := GameState.gold
		check(EstateBusiness.start_lot(rejected,99999).contains(EstateBusiness.AUCTION_VALUE_NOTICE) and GameState.gold==wallet and GameState.stash.get_by_uid(rejected.uid)==rejected and EstateBusiness.auction().is_empty(),"提高起价不能绕过门槛，拒收也不收费")
	check(c._shelf.get_child_count()==12 and c._shelf.columns==3 and c._pages.visible and not c._next.disabled,"拍品超过一页可翻页")
	_click(c._next)
	await get_tree().process_frame
	await get_tree().process_frame
	check(c._page==1 and c._shelf.get_child_count()>0,"翻页展示余下实物")
	_click(c._previous)
	await _snap("auction_welcome")
	_click(c._shelf.get_child(id))
	check(c.phase==AuctionModal.Phase.PREPARE and c._price.visible,"点击实物卡进入定价")
	_click(c._change_lot)
	await get_tree().process_frame
	await get_tree().process_frame
	check(c.phase==AuctionModal.Phase.WELCOME and EstateBusiness.auction().is_empty(),"选错可以返回重选且没有托管")
	_click(c._shelf.get_child(id))
	check(c._price.value()==2473 and c._price.fields[0].text=="24","按商人实收建议起价，拆分金银铜")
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
	var wallet_before_reset := GameState.gold
	_click(c._price_label)
	check(c._price.value()==c.recommended and GameState.gold==wallet_before_reset and c.phase==AuctionModal.Phase.PREPARE,"建议价只回填，不开拍")
	var predicted := c.recommended-EstateBusiness.commission_due({"commission_pct":EstateBusiness.commission_percent(c._lots[id])},c.recommended)
	check(GameState.format_money(predicted) in c._speech.text,"定价展示扣除进位佣金后的到账金额")
	await _snap("auction_price")
	c._price.fill(1792) # Explicitly choose the old low reserve for the alternating-buyer fixture.
	var uid := c._lots[id].uid
	var charge := EstateBusiness.opening_cost()
	var session_start := GameState.gold
	c._lots[id].cost_basis = 120
	balance=GameState.gold
	_click(c._main)
	check(GameState.stash.get_by_uid(uid)==null and GameState.gold==balance-charge,"拍品托管并仅扣净开场费")
	var a:=EstateBusiness.auction()
	var expected_estimate := int(a.base)
	var bidders: Array = a.patrons.duplicate(true)
	a.wallets=[12000,6500,6000,3500,1200,2400]
	a.caps=[4000,3000,2900,0,0,0]
	await _watch_entrance(c,"auction")
	check(a.bids.size()==1 and int(a.bids[0].amount)==1792,"数字输入成为第一口真实报价")
	var pending := EstateBusiness.next_bid(a)
	check(not pending.is_empty() and pending.buyer!=a.bids[0].buyer and pending.amount>1792,"第二口由另一席接价")
	c.close_modal()
	check(SaveSystem.load_game(),"从中途竞价存档恢复")
	await _enter(estate,"auction")
	a=EstateBusiness.auction()
	await _wait_for(c,AuctionModal.Phase.DECIDE)
	for i in bidders.size():
		check(_same_patron(c._patrons[i],bidders[i]),"买家重新入席保留身份和外貌")
	check(c._ledger.entries.back().name == bidders[c._lead].name,"报价流水读档后仍对应同一人")
	check(a.bids.size()>=2 and int(a.bids[1].buyer)==pending.buyer and int(a.bids[1].amount)==pending.amount,"读档保持待接报价")
	for n in range(1,a.bids.size()):
		check(a.bids[n].buyer!=a.bids[n-1].buyer and a.bids[n].amount>a.bids[n-1].amount,"不同席位轮替竞价")
	var pre_shill := int(EstateBusiness.last_real_bid(a).amount)
	check(c._shill10.visible and c._shill25.visible and Loc.t(c._main.text)==Loc.t("落槌成交"),"买家首次报价后由卖方选择追价或落槌")
	await _snap("auction_decide")
	# B-01: shill +10% succeeds because buyer 0 cap (4000) covers +10%
	c._shill10.grab_focus()
	_key(KEY_ENTER)
	check(a.active and not a.has("settlement"),"追价焦点回车不会落槌")
	await _wait_for(c,AuctionModal.Phase.DECIDE)
	var post_shill := int(EstateBusiness.last_real_bid(a).amount)
	check(post_shill > pre_shill and int(a.shills)==1,"追价 +10% 有买家跟价")
	await _snap("auction_shill_ok")
	# Reload while in DECIDE restores DECIDE state cleanly
	c.close_modal()
	check(SaveSystem.load_game(),"DECIDE 阶段读档成功")
	await _enter(estate,"auction")
	a = EstateBusiness.auction()
	check(c.phase==AuctionModal.Phase.DECIDE and int(EstateBusiness.last_real_bid(a).amount)==post_shill,"读档恢复追价后待落槌状态")
	_click(c._main)
	await _wait_for(c,AuctionModal.Phase.DONE)
	check(str(a.result).contains("%02d号" % EstateBusiness.Patrons.paddle(c._lead)),"成交回执使用胜出者牌号")
	var sale:=post_shill
	check(GameState.gold==balance-charge+sale-ceili(sale*0.05),"落槌成交扣手续费后只入账一次")
	balance=GameState.gold
	EstateBusiness.settle_lot()
	check(GameState.gold==balance and not EstateBusiness.auction().active,"再次结算无副作用")
	_click(c._main)
	await get_tree().process_frame
	await get_tree().process_frame
	check(c.phase==AuctionModal.Phase.WELCOME and c._props.deal_time < 0,"同场第二件重新选货，清除成交动画")
	_click(c._shelf.get_child(0))
	# B-01: shill overbid triggers 流拍 and returns exact item
	var lot2 := c._lots[0]
	var saved2 := lot2.to_dict()
	var open2 := c.recommended
	_click(c._main)
	var a2 := EstateBusiness.auction()
	expected_estimate += int(a2.base)
	a2.entry.fill(open2)
	a2.caps = [open2, 0, 0, 0, 0, 0]
	await _wait_for(c, AuctionModal.Phase.DECIDE)
	_click(c._shill25)
	check(c._props.price_line == c.result.get_slice("\n",0) and c._props.deal_time < 0,"流拍退场立即显示回执")
	await _wait_for(c,AuctionModal.Phase.DONE)
	check(c._props.deal_time < 0 and c.phase == AuctionModal.Phase.DONE and bool(a2.shill_failed),"追价超过所有人的预算立刻流拍")
	check(GameState.stash.get_by_uid(lot2.uid).to_dict()==saved2,"追价流拍原物同一 UID、成本与格位退回")
	_click(c._main)
	await get_tree().process_frame
	await get_tree().process_frame
	check(c.phase==AuctionModal.Phase.WELCOME,"同场第三件重新选货")
	_click(c._shelf.get_child(0))
	var item := c._lots[0]
	var saved:=item.to_dict()
	expected_estimate += EstateBusiness.valuation(item)
	var third_fee := EstateBusiness.fee(EstateBusiness.valuation(item),item.display_grade())
	c._price.fill(99999999)
	_click(c._main)
	await _wait_for(c,AuctionModal.Phase.DONE)
	check(c._props.deal_time < 0 and GameState.stash.get_by_uid(item.uid).to_dict()==saved,"流拍原物同一 UID、成本与格位")
	var sold_basis := 120
	for number in [4,5]:
		_click(c._main)
		await get_tree().process_frame
		await get_tree().process_frame
		_click(c._shelf.get_child(0))
		var opening := c.recommended
		sold_basis += c._lots[c._selected].trade_basis()
		expected_estimate += EstateBusiness.valuation(c._lots[c._selected])
		_click(c._main)
		var last := EstateBusiness.auction()
		last.entry.fill(opening)
		last.caps = [opening,0,0,0,0,0]
		await _wait_for(c,AuctionModal.Phase.DECIDE)
		_click(c._main)
		await _wait_for(c,AuctionModal.Phase.DONE)
		check(last.number==number and str(last.result).begins_with("成交"),"第四、五件拍品均可成交")
	var spare := ItemInstance.create("find_royal_orrery")
	check(GameState.stash.try_place_instance_auto(spare) and EstateBusiness.is_auctionable(spare)
		and GameState.stash.get_by_uid(spare.uid)==spare,"第六件为可上拍的独立实物")
	var sixth_before := spare.to_dict()
	check(c._day_report.visible and c._day_report._close.has_focus(),"第五件后自动展示收盘报告")
	check(EstateBusiness.start_lot(spare,EstateBusiness.valuation(spare))=="本场已结束，请查看收盘报告"
		and GameState.stash.get_by_uid(spare.uid)==spare and spare.to_dict()==sixth_before,"第五件后拒绝第六件并保留原物")
	var report := EstateBusiness.auction_report()
	check(report.complete and report.rows.size()==5 and report.sold==3 and report.rows[1].shill_failed and not report.rows[2].sold,"报告按顺序列出成交、暗托流拍与无人应价")
	check(report.rows[0].price==sale and report.rows[0].fee==ceili(sale*0.05) and report.opening==charge and report.basis==sold_basis,"报告使用落槌金额、实际佣金、开场净支与进货成本")
	check(report.cash==GameState.gold-session_start and report.profit==report.cash-sold_basis and report.unsold_fee==int(a2.fee)+third_fee,"逐笔净利与钱袋、两笔流拍费对账")
	check(report.valued_lots==5 and report.estimate==expected_estimate,"汇总五次上拍时的估值，包含流拍货")
	await _snap("auction_close_report")
	check(c._stage.get_global_rect().encloses(c._day_report._paper.get_global_rect()),"五件拍品总览完整显示在柜台内")
	check(c._day_report._overview.find_children("*","TextureRect",true,false).size()>=6,"总览展示五件拍品与评语印章")
	_click(c._day_report._more)
	await _snap("auction_report_details")
	check(c._day_report._details.is_visible_in_tree(),"五件拍品明细可展开")
	check(c._stage.get_global_rect().encloses(c._day_report._paper.get_global_rect()),"收盘报告完整显示在柜台内")
	c.close_modal()
	check(SaveSystem.load_game(),"未读的收盘报告随存档恢复")
	c.open_modal()
	var loaded := EstateBusiness.auction_report()
	check(c._day_report.visible and loaded.rows.size()==5 and loaded.profit==report.profit and loaded.cash==report.cash and loaded.rows[1].shill_failed,"重进不会改变五笔回执")
	var valid := SaveSystem.save_path
	SaveSystem.save_path = valid.path_join("missing/save.json")
	_click(c._day_report._close)
	check(c._day_report.visible and c._day_report._error.visible and not EstateBusiness.auction().get("book_seen",false),"记账失败可重试")
	SaveSystem.save_path = valid
	_click(c._day_report._close)
	check(not c.visible and EstateBusiness.auction().book_seen,"收账后离席")
	c.open_modal()
	check(not c._day_report.visible and c._main.text=="查看拍卖报告","当天可回看已读报告")
	_click(c._main)
	check(c._day_report.visible and GameState.gold==session_start+int(report.cash),"回看不重复扣费或发钱")
	_key(KEY_ESCAPE)
	var prior_book := GameState.to_save_dict()
	# Older session histories lack transaction amounts. Keep known outcomes available without invented totals.
	var old_session := EstateBusiness.auction()
	old_session.history[0].erase("settlement")
	old_session.history[0].erase("base")
	check(EstateBusiness.auction_report().valued_lots==4,"旧档缺失估值时不报完整总额")
	old_session.erase("book_seen")
	check(not EstateBusiness.auction_report().complete and EstateBusiness.auction_report().rows[0].sold,"旧回执可读且明确缺账")
	GameState.day += 1
	c.open_modal()
	check(c._day_report.visible,"跨日回来也能领取上场未读报告")
	check(c._day_report._total.text=="未完整留档","旧账估值缺失时保留提示")
	_click(c._day_report._close)
	GameState.day=EstateBusiness.next_auction_day()
	old_session.erase("book_seen")
	c.open_modal()
	check(c._day_report.visible,"开拍日保留上次未读回执")
	_click(c._day_report._close)
	check(c.visible and not c._day_report.visible and c.phase==AuctionModal.Phase.WELCOME and old_session.book_seen,"跨期收账后直接回到本期选品")
	c.close_modal()
	GameState.load_save_dict(prior_book)
	GameState.gold=1000
	GameState.stash.add_item_auto("ore_copper",4)
	check(EstateBusiness.upgrade("workshop")=="修缮完成" and EstateBusiness.level("workshop")==1,"修棚耗费钱料")
	var rows := GameState.stash.rows
	check(SaveSystem.load_game() and GameState.stash.rows==rows,"工棚与仓容读档")
	GameState.day=30
	GameState.business.profit=6000
	check(EstateBusiness.tax()==2470,"首季 60 金收益税单")
	await _check_forge_window(estate.workbench_modal)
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
	check(_control_button(estate.workbench_modal,"缴纳税款") != null,"税日可直接在庄园账本缴税")
	estate.workbench_modal.close_modal()
	estate.departure_modal.open_modal()
	estate.departure_modal._select_route("shallow")
	check(estate.departure_modal._routes.visible and not estate.departure_modal._launch.disabled,
		"税日选好矿层后直接启用下矿按钮")
	await _snap("tax")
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
	_test_gatehouse_margin()
	_test_expanded_pool()
	await _test_overdue_and_stash_seal(estate)
	_test_haggle_lines(shop)
	await _test_patrons(shop)
	_test_failed_return()
	_test_facilities()
	_test_calendar()
	_test_sale_proceeds()
	_test_auction_report_debt()
	_test_departure_with_pending_lot(estate)
	SaveSystem.delete_save()
	print("ESTATE BUSINESS: %d failures" % failures)
	get_tree().quit(1 if failures else 0)


func _test_departure_with_pending_lot(estate: HomesteadScene) -> void:
	GameState.reset_new_game()
	GameState.day = 30
	GameState.gold = 1400
	var lot := ItemInstance.create("find_royal_orrery")
	GameState.stash.try_place_instance_auto(lot)
	check(EstateBusiness.start_lot(lot,99999).is_empty(),"准备税日尚在竞价的拍品")
	var prior := GameState.to_save_dict()
	var on_disk := FileAccess.get_file_as_string(SaveSystem.save_path)
	var charge := mini(GameState.gold,int(EstateBusiness.auction().fee))
	var lift := estate.departure_modal
	lift.open_modal()
	lift._select_route("shallow")
	check(lift._routes.visible and EstateBusiness.auction().active and GameState.to_save_dict() == prior,
		"选矿层时保留未结拍品和税款")
	lift.close_modal()
	var path := SaveSystem.save_path
	SaveSystem.save_path = "user://missing_business_test_directory/fail.json"
	check(not GameState.begin_deployment("shallow",37,true).ok and EstateBusiness.auction().active
		and GameState.gold == prior.gold and EstateBusiness.tax_due_today() and GameState.stash.get_by_uid(lot.uid)==null,
		"出发写入失败时一并撤销拍卖结算、退件和扣税")
	SaveSystem.save_path = path
	check(FileAccess.get_file_as_string(path)==on_disk,"取消或失败后磁盘仍保留未结拍品")
	var remaining := maxi(0,EstateBusiness.tax()-int(prior.gold)+charge)
	var receipt := {}
	lift.chosen.disconnect(estate._depart_on_route)
	var record_departure := func(route: String): receipt.merge(GameState.begin_deployment(route,37,true))
	lift.chosen.connect(record_departure)
	lift.open_modal()
	lift._select_route("shallow")
	lift._launch.pressed.emit()
	lift.chosen.disconnect(record_departure)
	lift.chosen.connect(estate._depart_on_route)
	check(not lift.visible and receipt.get("ok",false) and not EstateBusiness.auction().active
		and not EstateBusiness.tax_due_today() and int(GameState.business.arrears)==remaining
		and GameState.stash.get_by_uid(lot.uid)!=null,"一次下矿操作直接出发，原物退回并结算税款")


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
			check(visit.haggled and visit.offer==maxi(1,roundi(first*0.8)) and not EstateBusiness.visit_action("haggle").is_empty(),"只可议价一次")
			check(EstateBusiness.visit_action("deal").is_empty(),"矿匣成交")
			var basis:=0
			for item in GameState.stash.items: basis+=item.cost_basis
			check(basis==visit.offer and EstateBusiness.gatehouse_book().spent==visit.offer,"矿匣和日结均记录议价后的完整购价")
		elif day==3:
			visit.limit=0.95
			EstateBusiness.visit_action("haggle")
			check(visit.done and not visit.accepted and EstateBusiness.gatehouse_book().passed==1,"议价失败计入送客")
		elif day==5:
			EstateBusiness.visit_action("deal")
			check(GameState.stash.count_def(visit.id)>0 and EstateBusiness._counter_collectible(visit.id),"逃兵仅出售旧藏品")
		elif day==7:
			GameState.backpack.add_item_auto(visit.id,1)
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


func _test_gatehouse_margin() -> void:
	GameState.reset_new_game()
	GameState.day = 2
	GameState.gold = 10000
	var v := EstateBusiness.visitor()
	var id := str(v.id)
	var worth := EstateBusiness.resale_value(id)
	# Mid-day migration: visitors before this one have no historical receipts.
	v.number = 9
	v.offer = worth+10
	check(EstateBusiness.visit_action("deal").is_empty(),"可高于估值收货")
	check(EstateBusiness.next_visitor().is_empty(),"切换到最后一位")
	var buyer := EstateBusiness.visitor()
	buyer.who = 5
	buyer.id = id
	buyer.offer = worth+50
	check(EstateBusiness.visit_action("deal").is_empty(),"最后一位买走原货")
	var book := EstateBusiness.gatehouse_book()
	check(book.first==9 and book.bought==1 and book.sold==1 and book.loss==10 and book.gain==50 and book.stock_in==book.stock_out and GameState.gold==10040,"同一件先收后售，净赚四十铜，不重复计算货值")
	GameState.day += 1
	check(EstateBusiness.gatehouse_book().is_empty(),"次日重新记账")


func _test_failed_return() -> void:
	GameState.reset_new_game()
	GameState.day=3
	var gear:=ItemInstance.create("arm_crimson_aegis")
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

	GameState.reset_new_game()
	GameState.day = 3
	var holder := ItemInstance.create("case_curios")
	GameState.stash.try_place_instance_auto(holder)
	var collectible := ItemInstance.create("find_royal_orrery")
	holder.case_inventory().try_place_instance_auto(collectible)
	var cheap_stack := ItemInstance.create("find_dovetail_gauge",2)
	GameState.backpack.try_place_instance_auto(cheap_stack)
	check(EstateBusiness.valuation(cheap_stack)>100 and cheap_stack not in EstateBusiness.lots() and not EstateBusiness.start_lot(cheap_stack,800).is_empty(),"低价品叠成高价整组仍不能上拍")
	check(collectible in EstateBusiness.lots() and EstateBusiness.start_lot(collectible,99999).is_empty(),"仓内陈列盒的实物可委托")
	check(SaveSystem.load_game(),"读档恢复陈列盒里的托管")
	var origin := GameState.stash.get_by_uid(holder.uid).case_inventory()
	check(origin.reserved_return.has_area() and origin.get_by_uid(collectible.uid)==null,"读档仍为陈列盒中原物留位")
	check(EstateBusiness.settle_lot(true).is_empty() and origin.get_by_uid(collectible.uid)!=null and not origin.reserved_return.has_area(),"流拍退回同一个陈列盒且解除留位")
	var minimum := ItemInstance.create("find_pharmacy_tabletpress")
	GameState.backpack.try_place_instance_auto(minimum)
	check(EstateBusiness.valuation(minimum)==101 and EstateBusiness.start_lot(minimum,81).is_empty() and EstateBusiness.auction().opening==81,"一金一铜实物可按八银一铜起拍，门槛只针对单件估值")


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
	check(known.size() == card_script.IDS.size() and known.size()>=50,"五类售客覆盖全部藏品鉴宝样本")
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
	var old_story := GameState.guide_state.duplicate(true)
	GameState.guide_state.story = {"stage":"done","porter_day":3}
	var faces := {5:true}
	for n in range(2,11): faces[EstateBusiness.Patrons.seller(3,0,n).portrait]=true
	check(faces.size()==10,"延迟到第三天的首单也不重用搬运工肖像")
	GameState.guide_state=old_story
	var outcomes := {}
	var bargains := false
	var overpriced := false
	var rng := RandomNumberGenerator.new()
	rng.seed = 842
	for seed_value in 240:
		var report := card_script.judge("find_porter_badge",[0,1,2],seed_value)
		outcomes["unknown" if report.unsure else ("right" if report.id=="find_porter_badge" else "wrong")] = true
		bargains = bargains or EstateBusiness._ask_price(1870,rng)<40
		overpriced = overpriced or EstateBusiness._ask_price(8,rng)>140
	check(outcomes.size()==3 and bargains and overpriced,"存在正确、误判、看不出和双向错价")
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
	legacy.business.erase("foreclosure_armed")
	GameState.load_save_dict(legacy)
	check(GameState.stash.closed_rows == 1 and GameState.business.get("sealed") == "stash","旧欠税档恢复主仓底行查封")
	var base_arrears := int(GameState.business.arrears)
	for _i in range(5):
		GameState._advance_to_next_day()
	check(GameState.day == 35 and not EstateBusiness.is_overdue() and int(GameState.business.arrears) == base_arrears, "宽限期最后一天不加收滞纳金")
	GameState._advance_to_next_day()
	check(GameState.day == 36 and EstateBusiness.is_overdue() and not EstateBusiness.is_foreclosed(),
		"未启用查封的旧档第 36 天仍可补缴欠税")
	var day36_arrears := int(GameState.business.arrears)
	var penalty := clampi(ceili(base_arrears * 0.05), 10, 250)
	check(day36_arrears == base_arrears + penalty, "旧档逾期每日加收 5% 滞纳金")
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
	# Repeatable buyers, varied day purses and the same public recommendation as the desk.
	for specimen: Array in [["find_burnisher_wheel",1],["find_rail_regulator",1],["find_royal_orrery",1]]:
		# Each sample starts on day 3. Never carry a day-108 ledger or sealed event backwards.
		GameState.reset_new_game()
		GameState.patron_seed = 104729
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
			var cash := GameState.gold
			var error := EstateBusiness.start_lot(lot,EstateBusiness.suggested_opening(lot))
			check(error.is_empty(),"按建议价开场 %s day=%d last_event=%d [%s]" % [id,GameState.day,GameState.journal.event,error])
			if not error.is_empty(): continue
			var session := EstateBusiness.auction()
			if not EstateBusiness.next_bid(session).is_empty():
				for round_index in 4:
					if EstateBusiness.next_bid(session).is_empty(): break
					check(EstateBusiness.record_bid().is_empty(),"真实开价")
				# Simulate a seller reading the public room signals rather than peeking at budgets.
				for step in 4:
					var mood := EstateBusiness.room_interest(session)
					if mood == "买家开始收牌" or (mood!="多席争抢" and not EstateBusiness.can_invite(session)): break
					var call := EstateBusiness.shill_bid(0.25 if mood == "多席争抢" else 0.10)
					check(call.ok,"追价写入")
					if not call.get("accepted",false): break
			check(EstateBusiness.settle_lot().is_empty(),"按最后真实报价结算")
			var proceeds := GameState.gold - cash
			if int(EstateBusiness.auction().settlement.price) == 0:
				check(GameState.stash.get_by_uid(lot.uid) != null,"未售出的样本归还仓库")
				GameState.stash.remove_by_uid(lot.uid)
			total += proceeds
			if proceeds > direct: premiums += 1
		print("ESTATE MARKET | ", id, " x",units," | mean ", snappedf(total/36.0,0.1)," | merchant ",direct," | premium ", premiums,"/36")
		if id == "find_royal_orrery": check(total > 36 * direct,"天球仪跨场次平均实收高于商人")
	check(EstateBusiness._visitor_who_for_day(4096) != EstateBusiness._visitor_who_for_day(4095),"长档排班无栈溢出和连客")


func _test_haggle_lines(shop: AuctionModal) -> void:
	GameState.reset_new_game()
	GameState.gold=5000
	for i in EstateBusiness.VISITORS.size():
		GameState.day=i+2
		var visit:=EstateBusiness.visitor()
		visit.welcomed=true
		visit.offer=100
		visit.limit=0.8
		visit.patience=0.55
		visit.walk_fraction=0.84 if i==1 else 0.69
		visit.concession=0.4
		shop.open_modal()
		var before:=GameState.gold
		if i==5:
			shop._negotiate()
			check(shop.offer==120 and not shop._speech.visible,"求购客接受提价，更新报价")
		elif i==0:
			shop._bid=80
			shop._activate()
			check(visit.accepted and GameState.gold==before-80 and int(visit.get("expert",0))==0,"无需鉴定直接砍到可接受价格")
		elif i==1:
			shop._bid=75
			shop._activate()
			check(visit.done and not visit.accepted and GameState.gold==before,"报价过低，客人离开，不扣货款")
		else:
			shop._bid=75
			shop._activate()
			check(visit.haggled and shop._bid==88 and shop._lens.visible and not shop._speech.visible,"卖家还价后仍可改价")
			if i==2:
				shop._activate()
				check(visit.accepted and GameState.gold==before-88,"照价收下按卖家回价成交")
			else:
				shop.close_modal()
				check(SaveSystem.load_game(),"恢复卖家回价")
				visit=EstateBusiness.visitor()
				shop.open_modal()
				_click(shop._lens)
				check(shop._price.visible and not shop._junior.visible and not shop._evidence.visible,"可编辑末次报价，不重复鉴定或锁价")
				for j in (8 if i==3 else 9): _click(shop._price.down[2])
				check(shop._bid==(80 if i==3 else 79) and GameState.gold==before,"改价不提前付款")
				_click(shop._main)
				if i==3:
					check(visit.accepted and visit.offer==80 and GameState.gold==before-80,"按原底线接受改价，准确扣款")
				else:
					check(visit.done and not visit.accepted and GameState.gold==before,"末次还价低于原底线则送客，不叠加折扣")
				check(not EstateBusiness.parcel_bid(80).is_empty(),"已离场不得重报")
		shop.close_modal()


func _test_patrons(shop: AuctionModal) -> void:
	GameState.reset_new_game()
	GameState.patron_seed = 347910
	var faces := {}
	var previous_face := -1
	for day in range(2,74):
		GameState.day = day
		var visit := EstateBusiness.visitor()
		var person: Dictionary = visit.patron
		var face := int(person.portrait)
		check(face != previous_face,"相邻门房来客不重复面孔")
		previous_face = face
		var queue := {}
		for position in range(1,11):
			var guest:=EstateBusiness.Patrons.seller(day,0,position)
			queue[guest.portrait]=true
		check(queue.size()==10,"一天十位不重样")
		if faces.has(face): continue
		faces[face]=true
		visit.welcomed=true
		shop.open_modal()
		check(shop._painting.find_children("*","Polygon2D").is_empty() and not shop._speech.visible and shop._seller==person,"回收小屋保留交易身份，隐藏来客及对白")
		if face%6==0: await _snap("visitor_%d" % face)
		shop.close_modal()
	check(faces.size()==36,"36 张来客肖像全部可达")
	var roster := EstateBusiness.Patrons.bidders(12,1)
	var names := {}
	var numbers := {}
	for seat in roster.size():
		names[roster[seat].name]=true
		numbers[EstateBusiness.Patrons.paddle(seat)]=true
	check(names.size()==6 and numbers.size()==6 and numbers.has(52),"同件拍品的六位买家牌号唯一")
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
	var lot := ItemInstance.create("find_pharmacy_tabletpress")
	GameState.stash.try_place_instance_auto(lot)
	check(EstateBusiness.start_lot(lot,EstateBusiness.valuation(lot)).is_empty(),"旧档可以买入拍卖场次")
	var auction := EstateBusiness.auction()
	auction.erase("patrons")
	var caps: Array = auction.caps.duplicate()
	check(EstateBusiness.auction().patrons.size() == 6 and auction.caps == caps,"旧拍卖场次补回买家并保留报价上限")


func _same_patron(actual: Dictionary, expected: Dictionary) -> bool:
	if actual.name != expected.name or actual.trade != expected.trade: return false
	return int(actual.get("portrait",-1))==int(expected.get("portrait",-1)) and int(actual.get("paddle",-1))==int(expected.get("paddle",-1))


func _test_auction_report_debt() -> void:
	GameState.reset_new_game()
	GameState.day = 3
	GameState.business.fees = 30
	GameState.gold = EstateBusiness.opening_cost()+30
	var initial := GameState.gold
	for i in EstateBusiness.LOTS_PER_SESSION:
		var item := ItemInstance.create("find_royal_orrery" if i==1 else "find_rail_regulator")
		GameState.stash.try_place_instance_auto(item)
		var price := EstateBusiness.valuation(item)
		check(EstateBusiness.start_lot(item,price).is_empty(),"债务对账场次可开拍")
		var lot := EstateBusiness.auction()
		lot.caps = [price if i==1 else 0,0,0,0,0,0]
		if i==4:
			var path := SaveSystem.save_path
			SaveSystem.save_path = path.path_join("missing/save.json")
			check(not EstateBusiness.settle_lot(true).is_empty() and EstateBusiness.auction_report().is_empty(),"第五件写入失败不会生成收盘报告")
			SaveSystem.save_path = path
		check(EstateBusiness.settle_lot(true).is_empty(),"流拍挂账与落槌偿欠完成入账")
	var book := EstateBusiness.auction_report()
	check(book.rows[0].cash==0 and book.rows[0].fee>0 and book.rows[0].old_debt==30,"此前欠费和本场未付流拍费分别记录")
	check(book.rows[1].cash==book.rows[1].price-book.rows[1].fee-book.rows[0].fee and GameState.business.fees==0,"落槌收入实际抵清首笔流拍欠费")
	check(book.cash==GameState.gold-initial and book.profit==book.cash+30,"上场旧债只影响钱袋，本场费用只扣一次")
