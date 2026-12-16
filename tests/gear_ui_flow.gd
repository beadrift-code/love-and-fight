extends Node
## Drive the real layout at native resolution. Never touch the player's save.
var failures := 0
var checks := 0
var largest := Vector2.ZERO
var tallest := ""


func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		push_error(text)
		failures += 1


func settle(frames := 3) -> void:
	for i in frames: await get_tree().process_frame


func _ready() -> void:
	SaveSystem.save_path = "user://outfit_ui_%d.json" % OS.get_process_id()
	var locale := OS.get_environment("LAF_DETAIL_LANG")
	if locale in Loc.SUPPORTED_LANGS: Loc.set_language(locale,false)
	AudioManager.muted = true
	GameState.reset_new_game()
	GameState.dismiss_guide()
	GameState.prologue_seen = true
	GameState.gold = 100000
	var inv := InventoryModal.new()
	add_child(inv)
	inv.open_modal(true)
	await settle()
	_panels(inv)
	inv._switch_bank(true)
	await settle()
	var bag:=inv._pack.get_global_rect()
	var inspect:=inv._inspect.get_global_rect()
	var rail_rect:=inv._equipment.get_global_rect()
	check(bag.end.x<=inspect.position.x and inspect.end.x<=rail_rect.position.x,"Personal page keeps pack left and outfit right")
	check(inv._bp_view.focus_neighbor_left.is_empty() and inv._inspect._details.get_node(inv._inspect._details.focus_neighbor_left)==inv._bp_view,"Backpack is the left limit of personal navigation")
	inv._switch_bank(false)
	await settle()
	_panels(inv)
	check(inv._bp_view.get_node(inv._bp_view.focus_neighbor_right)==inv._stash_view,"Warehouse replaces inspection in the middle")
	inv.close_modal()
	GameState.equip_item_by_id("bag","bag_t6_void_pack")
	GameState.equip_item_by_id("rig","rig_t6_sovereign")
	GameState.equip_item_by_id("helmet","helm_guild_deep")
	GameState.equip_item_by_id("armor","arm_guild_abyss")
	GameState.equip_item_by_id("legs","legs_guild_star")
	GameState.equip_item_by_id("primary","wpn_mlock_t5_dragoon")
	GameState.keychain.resize_grid(3,3)
	GameState.safe_box.resize_grid(3,2)
	GameState.backpack.clear()
	GameState.backpack.add_item_auto("arm_guild_night",1)
	GameState.backpack.add_item_auto("mod_brass_shroud",1)
	var gun: ItemInstance = GameState.equip_slots.primary
	gun.quality = 6
	gun.affixes = [{"id":"switch","value":20},{"id":"breaker","value":35},{"id":"eclipse","value":50}]
	gun.sockets.breech = ItemInstance.create("mod_rotary_mag").to_dict()
	inv.open_modal(true)
	await settle()
	_panels(inv)
	inv._help.button_pressed = true
	await settle()
	_panels(inv)
	inv._help.button_pressed = false
	await settle()
	var rail := inv._equipment.get_rect()
	inv._open_weapon_page(gun,inv._slot_widgets.primary)
	await settle()
	check(inv._equipment.get_rect()==rail,"Changing the equipment rail must not move its anchors")
	var socket: WeaponSocketSlot = inv._socket_widgets[0]
	inv._bp_view._handle_left_click(GameState.backpack.items[1].gx,GameState.backpack.items[1].gy)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(328,182)
	move.relative = Vector2(10,5)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(move,true)
	await settle()
	check(inv._pointer._drag_box.has_point(move.position),"Carried part follows the viewport pointer between panels")
	check(socket.drop_rect().size.x>socket.size.x and socket.preview_accepts(TarkovGridView.drag_state.inst),"The whole matching socket row accepts a part")
	check(not inv._socket_widgets[1].preview_accepts(TarkovGridView.drag_state.inst),"A wrong socket cannot show a valid target")
	# Simulate losing GUI capture on reflow. The viewport release still lands once.
	var release := InputEventMouseButton.new()
	release.position = socket.drop_rect().get_center()
	release.button_index = MOUSE_BUTTON_LEFT
	TarkovGridView.drag_state.fresh_press = true
	inv._pointer._input(release)
	await settle()
	check(TarkovGridView.drag_state.is_empty(),"Lost capture still commits the release on the highlighted row")
	check("55%" in socket.get_meta("effect").text,"Fitted effect shown next to its socket")
	socket.grab_focus()
	await _press_pad_a()
	check(not gun.sockets.has("muzzle") and GameState.backpack.count_def("mod_brass_shroud")==1,"Pad removes fitted part to pack")
	var loose: ItemInstance
	for part in GameState.backpack.items:
		if part.def_id=="mod_brass_shroud": loose = part
	if loose!=null:
		inv._bp_view.select_item(loose)
		inv._bp_view.grab_focus()
		await _press_pad_a()
		check(gun.sockets.get("muzzle",{}).get("uid",-1)==loose.uid and GameState.backpack.count_def("mod_brass_shroud")==0,"Pad reinstalls the exact selected attachment")
		check(GameState.strip_parts(gun,GameState.backpack,"muzzle").ok,"Can remove installed part")
	inv.refresh_ui()
	check(not socket.get_meta("effect").visible and not "55%" in inv._weapon_notice.text,"Removed effect disappears")
	inv._close_weapon_page()
	await _pack_pad(inv)
	inv.close_modal()
	inv.open_modal(false)
	await settle()
	if not OS.get_environment("LAF_REVIEW_DIR").is_empty() and DisplayServer.get_name() != "headless":
		await _capture_weapon_cards(inv)
	await _cards(inv)
	inv.close_modal()
	inv.free()
	await _moves()
	await _forge(gun)
	await _shop()
	await _pad_counter()
	_preview_and_compare()
	SaveSystem.delete_save()
	print("GEAR UI | %d checks | %d failures | largest %s %s" % [checks,failures,largest,tallest])
	AudioManager.quit_game(1 if failures else 0)


func _pack_pad(inv: InventoryModal) -> void:
	GameState.safe_box.clear()
	GameState.backpack.add_item_auto("ammo_lead",10)
	var stack: ItemInstance
	for item in GameState.backpack.items:
		if item.def_id == "ammo_lead": stack = item
	check(stack!=null,"Pad pack fixture")
	if stack==null: return
	inv._bp_view.grab_focus()
	inv._bp_view.select_item(stack)
	await _press_pad_a(JOY_BUTTON_BACK)
	check(stack.count==5 and GameState.backpack.count_def(stack.def_id)==10,"Pad splits without loss")
	await _press_pad_a(JOY_BUTTON_RIGHT_STICK)
	check(TarkovGridView.drag_state.get("inst")==stack,"R3 carries exact stack")
	if TarkovGridView.drag_state.is_empty(): return
	await _press_pad_a(JOY_BUTTON_X)
	check(TarkovGridView.drag_state.get("cur_rot")==(not stack.rotated),"Pad rotates preview only")
	await _press_pad_a(JOY_BUTTON_B)
	check(inv.visible and TarkovGridView.drag_state.is_empty() and GameState.backpack.get_by_uid(stack.uid)==stack,"B restores original")
	await _press_pad_a(JOY_BUTTON_RIGHT_STICK)
	UiFeedback._pad_connection_changed(UiFeedback.active_pad,false)
	check(TarkovGridView.drag_state.is_empty() and stack.count==5,"Disconnect cancels carry safely")
	await _press_pad_a(JOY_BUTTON_RIGHT_STICK)
	for j in 6:
		await _press_pad_a(JOY_BUTTON_RIGHT_SHOULDER)
		if inv._sb_view.has_focus(): break
	check(inv._sb_view.has_focus(),"Shoulder reaches safe box")
	if not inv._sb_view.has_focus():
		TarkovGridView.cancel_drag_restore()
		return
	await _press_pad_a(JOY_BUTTON_DPAD_RIGHT)
	await _press_pad_a(JOY_BUTTON_DPAD_RIGHT)
	await _press_pad_a()
	check(GameState.backpack.get_by_uid(stack.uid)==stack and not TarkovGridView.drag_state.is_empty(),"No partial placement at right edge")
	await _press_pad_a(JOY_BUTTON_DPAD_LEFT)
	await _press_pad_a()
	check(GameState.safe_box.get_at(1,0)==stack and GameState.backpack.count_def(stack.def_id)==5 and TarkovGridView.drag_state.is_empty(),"Pad drops at precise cell with UID and count")
	inv._help.button_pressed=true
	await settle()
	_panels(inv)
	inv._help.button_pressed=false


func _press_pad_a(code := JOY_BUTTON_A) -> void:
	for down in [true,false]:
		var button := InputEventJoypadButton.new()
		button.button_index=code
		button.pressed=down
		get_viewport().push_input(button,true)
		await get_tree().process_frame
	await settle()


func _moves() -> void:
	var original: ItemInstance = GameState.equip_slots.primary
	var menu := PauseMenuModal.new()
	add_child(menu)
	menu.open_moves(true)
	for id: String in ItemDB.get_items_by_cat("weapon"):
		GameState.equip_slots.primary = ItemInstance.create(id)
		for advanced in [false,true]:
			menu._show_moves(false,advanced)
			await settle()
			var body := menu._moves
			var panel := body.get_parent().get_parent() as Control
			var table := body.find_children("*","GridContainer",true,false)[0] as GridContainer
			var rows := table.get_child_count()/3 - 1
			check(get_viewport().get_visible_rect().encloses(panel.get_global_rect()),"Moves fit " + id)
			check(rows <= (8 if advanced else 5) and rows >= 3,"Move group length " + id)
			check(body.is_ancestor_of(get_viewport().gui_get_focus_owner()),"Move tabs retain focus " + id)
	menu.close_modal()
	menu.free()
	GameState.equip_slots.primary = original


func _panels(inv: InventoryModal) -> void:
	var pack := inv._pack.get_rect()
	var stash := inv._stash_box.get_rect()
	var gear := inv._equipment.get_rect()
	var screen := get_viewport().get_visible_rect()
	check(screen.encloses(pack) and screen.encloses(gear) and screen.encloses(stash),"Equipment fits the viewport %s %s %s" % [pack,stash,gear])
	check(not pack.intersects(stash) and not stash.intersects(gear),"No overlapping columns")
	check(pack.position.y==gear.position.y and pack.end.y==stash.end.y and pack.end.y==gear.end.y,"Aligned panel edges")


func _capture_weapon_cards(inv: InventoryModal) -> void:
	var tip := inv._pointer
	var slot: EquipmentSlot = inv._slot_widgets.primary
	var at := slot.get_global_rect().get_center()
	tip.set_process(false)
	tip._tip_source = slot
	tip._tip_item = slot.item
	tip._expanded = false
	tip._present(slot.item,slot)
	tip._card.show()
	for filename in ["weapon-glance.png","weapon-details.png"]:
		if filename == "weapon-details.png":
			var event := InputEventKey.new()
			event.keycode = KEY_F2
			event.pressed = true
			get_viewport().push_input(event,true)
			check(tip._expanded,"F2 from the equipped weapon")
		await settle()
		tip._card.reset_size()
		tip._position_card(at,inv._equipment)
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		var path := OS.get_environment("LAF_REVIEW_DIR").path_join(filename)
		check(frame != null and frame.save_png(path) == OK,filename)
	tip.dismiss()


func _cards(inv: InventoryModal) -> void:
	var tip := inv._pointer
	tip.set_process(false)
	var at := inv._bp_view.item_screen_center(GameState.backpack.items[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2811
	var n := 0
	for id: String in ItemDB.ITEMS:
		var d := ItemDB.get_item(id)
		if d.cat=="loot" and id not in ["find_oldmoon_astrolabe","find_lens_loupe"]: continue
		var item := ItemInstance.create(id)
		if d.cat in GearCraft.ROLLABLE:
			item.quality = 6
			item.affixes = GearCraft.roll_affixes(d,6,rng)
			item.insured = true
		tip._tip_source = inv._bp_view
		tip._tip_item = item
		tip._present(item,null)
		tip._card.show()
		await settle(2)
		_check_card(inv,at,id,true)
		if tip._switch.visible:
			var ev := InputEventKey.new()
			ev.keycode = KEY_F2
			ev.pressed = true
			get_viewport().push_input(ev,true)
			await settle(2)
			check(tip._expanded,"F2 opens details for "+id)
			_check_card(inv,at,id,false)
			if d.cat=="weapon":
				_fill_slots(item,d)
				tip._present(item,null)
				await settle(2)
				_check_card(inv,at,id+" + parts",false)
		tip.dismiss()
		n += 1
	check(n>=200,"Whole equipment catalogue traversed")
	var sealed := ItemInstance.create("arm_guild_fox")
	sealed.searched = false
	tip._present(sealed,null)
	check(not tip._hero.visible and not tip._metadata.visible,"Sealed items must not expose their painting or dimensions")
	check(not tip._stats.visible and not tip._price_box.visible and not tip._switch.visible and not tip._kind.visible,"Sealed items hide their attributes and details")


func _fill_slots(item: ItemInstance, data: Dictionary) -> void:
	var slots := GearCraft.sockets_for(data)
	for mod_id: String in GearCraft.PARTS:
		var slot: String = GearCraft.PARTS[mod_id][1]
		if slot in slots and not item.sockets.has(slot):
			item.sockets[slot] = ItemInstance.create(mod_id).to_dict()
	check(item.sockets.size()==slots.size(),"Fully populated inspection for "+item.def_id)


func _check_card(inv: InventoryModal, at: Vector2, id: String, quick: bool) -> void:
	var tip := inv._pointer
	tip._card.reset_size()
	tip._position_card(at,inv._pack)
	var box := tip._card.get_rect()
	if box.size.y>largest.y: tallest = id
	largest = largest.max(box.size)
	check(get_viewport().get_visible_rect().encloses(box) and not box.intersects(inv._equipment.get_rect()) and not box.intersects(inv._pack.get_rect()),"Card %s %s" % [id,box])
	check(tip._plate.visible==quick and tip._hero.visible!=quick and tip._metadata.visible!=quick,"Only one display in %s" % id)
	if quick: check(box.size.y<=238,"Glance card too tall %s %s" % [id,box.size])


func _forge(gun: ItemInstance) -> void:
	GameState.stash.add_item_auto("ore_iron",1)
	var bench := WorkbenchModal.new()
	add_child(bench)
	bench._gear_uid = gun.uid
	bench.open_tab(0)
	await settle()
	check(bench._forge_footer.visible and not bench._fitting,"Default task is reforge")
	var fitting: Button=bench.find_child("FittingPage",true,false)
	fitting.grab_focus()
	await _press_pad_a()
	check(bench._fitting and not bench._forge_footer.visible and bench._gear_uid==gun.uid,"Pad opens fitting without paid actions")
	check(bench.find_child("FittingPage",true,false).has_focus(),"Fitting restores pad focus")
	check(bench._list_box.size.y<=bench._scroll.size.y,"All three sockets visible without scrolling")
	check(get_viewport().get_visible_rect().encloses(bench._panel.get_global_rect()),"Forge fits the viewport")
	for tab in bench._tab_btns:
		if not tab.visible: continue
		check(bench._panel.get_global_rect().encloses(tab.get_global_rect()),"Tab inside frame "+tab.text)
	var balance := GameState.gold
	var repair: Button = bench.find_child("RepairPage",true,false)
	repair.grab_focus()
	await _press_pad_a()
	check(bench._show_repairs and bench._list_box.size.y<=bench._scroll.size.y and GameState.gold==balance,"Repair tab shows all three conditions before payment")
	bench.open_tab(0)
	await settle()
	for expected in [0,3,4,5,1,2,5,4,0]:
		if bench.current_tab!=expected:
			var press := InputEventJoypadButton.new()
			press.pressed=true
			press.button_index=JOY_BUTTON_RIGHT_SHOULDER if expected in bench._active_pages() else JOY_BUTTON_Y
			get_viewport().push_input(press,true)
			press=press.duplicate()
			press.pressed=false
			get_viewport().push_input(press,true)
			await settle()
		check(bench.current_tab==expected and bench._tab_btns[expected].has_focus(),"Controller page "+str(expected))
		check(bench._tab_btns.filter(func(tab): return tab.visible).size()==3,"Only related tabs appear")
		check(get_viewport().get_visible_rect().encloses(bench._panel.get_global_rect()),"Group fits the viewport")
		if expected==4:
			bench.find_child("CurrentCover",true,false).pressed.emit()
			check(bench.has_node("CoverDialog") and GameState.gold==balance,"Preview does not charge the uncommitted kit")
			bench.get_node("CoverDialog").close_dialog()
			await settle()
	bench._gear_uid=gun.uid
	bench.open_tab(0)
	await settle()
	var ref: Button
	for btn: Button in bench._forge_footer.find_children("*","Button",true,false):
		if btn.text==Loc.t("普通重铸"): ref = btn
	check(ref!=null and not ref.disabled,"Forge opens with a funded reforge choice")
	var ore := GameState.count_all_owned("ore_iron")
	if ref!=null:
		ref.grab_focus()
		await _press_pad_a()
		check(bench._reforge_button==null and GameState.gold==balance,"Tap never commits paid reforge")
		ref.button_down.emit()
		bench._controller_change(0,false)
		bench._process(0.6)
		check(bench._reforge_button==null and GameState.gold==balance,"Disconnect cancels paid reforge")
		ref.button_down.emit()
	bench._process(0.15)
	check(bench._reforge_button==ref and ref!=null,"The hold starts before switching tasks")
	bench._forge_page(true)
	bench._process(0.75)
	check(bench._reforge_button==null and GameState.count_all_owned("ore_iron")==ore,"Recipe switch cancels a pending hold")
	await settle()
	check(not bench._forge_footer.visible and not bench._list_box.find_children("*","Button",true,false).is_empty(),"Recipes hide paid reforge actions")
	bench._forge_page(false)
	await settle()
	check(bench._forge_footer.visible and bench._gear_uid==gun.uid and balance==GameState.gold,"Switching back preserves equipment and funds")
	var loud := bench._reforge_stats(gun)
	gun.affixes.append({"id":"hush","value":20})
	check(bench._reforge_stats(gun)["声程"]<loud["声程"],"Hush affects the noise shown on the bench")
	gun.affixes.pop_back()
	var prior := gun.affixes.duplicate(true)
	var price := GameState.reforge_cost(gun,false)
	for button: Button in bench._forge_footer.find_children("*","Button",true,false):
		if button.text != Loc.t("普通重铸"): continue
		button.grab_focus()
		var hold := InputEventJoypadButton.new()
		hold.pressed=true
		hold.button_index=JOY_BUTTON_A
		get_viewport().push_input(hold,true)
		await get_tree().create_timer(0.7).timeout
		hold=hold.duplicate()
		hold.pressed=false
		get_viewport().push_input(hold,true)
		break
	await settle()
	check(is_instance_valid(bench._result_tracks) and bench._old_roll==prior and bench._result_tracks.pairs.size()==3,"Show all three original traits, even after a downgrade")
	check(GameState.gold==balance-price and GameState.count_all_owned("ore_iron")==ore-1,"Single reforge charge")
	check(bench._list_box.size.y<=bench._scroll.size.y and get_viewport().get_visible_rect().encloses(bench._panel.get_global_rect()),"Result rows fit without scrolling")
	bench.open_tab(3)
	await settle()
	check(bench._list_box.size.y<=bench._scroll.size.y and bench._restock_button.is_visible_in_tree(),"All supply targets fit with the pinned quote")
	bench.close_modal()
	bench.free()


func _preview_and_compare() -> void:
	const Finish := preload("res://scripts/ui/forge_finish.gd")
	var old := [{"id":"light","value":17},{"id":"quick","value":13},{"id":"switch","value":20}]
	var now := [{"id":"quick","value":15},{"id":"light","value":12},{"id":"hush","value":21}]
	var pairs := Finish.compare(old,now)
	check(pairs[0].kind=="down" and pairs[1].kind=="up" and pairs[2].kind=="swap","Compare retained traits by ID before replacements")
	check(Finish.compare(old,[])[0].kind=="lost" and Finish.compare([],now)[0].kind=="add" and Finish.compare(old,old)[0].kind=="same","Gained, removed and unchanged traits have different marks")
	GameState.reset_new_game()
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	GameState.equip_item_instance("primary",gun)
	var drum := ItemInstance.create("mod_rotary_mag")
	gun.sockets.breech = drum.to_dict()
	GameState.primary_mag = {"count":8,"ammo_id":"ammo_silver_ap"}
	GameState.backpack = GridInventory.new(1,1)
	GameState.rig_inv = GridInventory.new(2,1)
	var blocker := ItemInstance.create("mod_brass_shroud")
	GameState.backpack.try_place_instance_auto(blocker)
	var chest := GridInventory.new(3,2)
	var part := ItemInstance.create("mod_silver_bore")
	chest.try_place_instance_auto(part)
	var loot := LootContainerModal.new()
	add_child(loot)
	loot.open_container(chest,"旧军械弹药箱")
	loot._box_view._handle_left_click(part.gx,part.gy)
	var uid := ItemInstance._next_uid
	var state := GameState.to_save_dict()
	check(not loot._weapons[0].preview_accepts(part) and GameState.to_save_dict()==state and uid==ItemInstance._next_uid,"Full pack rejects swap on hover without mutating the save")
	GameState.backpack.remove_by_uid(blocker.uid)
	GameState.rig_inv.try_place_instance_auto(blocker)
	state = GameState.to_save_dict()
	var blocked := GameState.fit_part(gun,part,chest,false,chest,true,true)
	check(not blocked.ok and not GameState.fit_part(gun,part,chest,false,chest,true).ok and state==GameState.to_save_dict() and ItemInstance._next_uid==uid,"When excess rounds cannot fit, both preview and commit refuse the exchange")
	GameState.rig_inv.remove_by_uid(blocker.uid)
	state = GameState.to_save_dict()
	var plan := TarkovGridView.install_held_part(gun,false,true)
	check(plan.ok and plan.return_cell==Vector2i.ZERO and plan.refund==3 and uid==ItemInstance._next_uid and GameState.to_save_dict()==state,"Hover updates after freeing a cell and reserves the exact three rounds")
	loot._weapons[0].drop_held_item()
	check(GameState.backpack.get_at(0,0)!=null and GameState.backpack.get_at(0,0).uid==drum.uid and GameState.rig_inv.count_def("ammo_silver_ap")==3 and GameState.primary_mag.count==5 and gun.sockets.breech.uid==part.uid,"Committed return matches the preview")
	check(loot._bp_view._arrivals.has(drum.uid),"Highlight the returned fitting")
	loot.close_modal()
	loot.free()


func _pad_counter() -> void:
	var price := preload("res://scripts/ui/counter_price_input.gd").new()
	add_child(price)
	price.fill(120)
	price.fields[0].grab_focus()
	var submits := [0]
	price.submitted.connect(func(): submits[0]+=1)
	await _press_pad_a(JOY_BUTTON_DPAD_UP)
	await _press_pad_a(JOY_BUTTON_DPAD_RIGHT)
	await _press_pad_a(JOY_BUTTON_DPAD_DOWN)
	await _press_pad_a(JOY_BUTTON_DPAD_RIGHT)
	await _press_pad_a(JOY_BUTTON_DPAD_UP)
	check(price.value()==211 and price.fields[2].has_focus(),"Pad edits gold, silver and copper")
	await _press_pad_a()
	check(submits[0]==1,"One pad release submits the price once")
	price.free()


func _shop() -> void:
	var shop := ShopModal.new()
	add_child(shop)
	shop.open_shop("smith")
	await _press_pad_a(JOY_BUTTON_RIGHT_SHOULDER)
	check(shop._section=="sell" and shop._tabs.is_ancestor_of(get_viewport().gui_get_focus_owner()),"Pad changes to sell with focus")
	await _press_pad_a(JOY_BUTTON_LEFT_SHOULDER)
	check(shop._section=="stock","Pad returns to stock")
	shop._set_filter("armor")
	check(shop._filter_toggle.visible and shop._armor_filters.all(func(f):return not f.visible),"Filter tray starts folded")
	shop._filter_toggle.button_pressed=true
	await settle()
	check(shop._armor_filters.all(func(f):return f.is_visible_in_tree() and shop._panel.get_global_rect().encloses(f.get_global_rect()) and get_viewport().get_visible_rect().encloses(f.get_global_rect())),"All armor filters fit")
	shop._filter_toggle.button_pressed=false
	shop._select("arm_guild_fox")
	shop._inspect_button.button_pressed = true
	await settle()
	var action := shop._action.get_global_rect()
	check(shop._more.visible and shop._stats_scroll.get_v_scroll_bar().max_value<=shop._stats_scroll.size.y,"Armor comparison fits the shelf")
	shop._more.button_pressed = true
	await settle()
	check(shop._action.get_global_rect()==action and shop._action.is_visible_in_tree(),"Merchant action stays put during inspection")
	shop._set_section("service")
	shop._select("repair")
	await settle()
	check(shop._service_gear.get_child_count()==3 and shop._service_gear.is_visible_in_tree() and not shop._inspect.visible,"Repair displays each actual armor piece")
	check(shop._grid.columns==1 and shop._scroll.get_global_rect().encloses(shop._grid.get_global_rect()),"The three service rows fit the shelf")
	shop.close_modal()
	shop.open_shop("alchemy")
	shop._set_section("stock")
	shop._select("pot_heal")
	await settle()
	check(shop._featured!=null and shop._featured==InventorySkin.item_preview("pot_heal"),"Apothecary opens the inspection painting")
	var stage := shop._inspect.get_global_rect()
	check(stage.size.y>=140 and not stage.intersects(shop._action.get_global_rect()),"Full shop painting fits above the action")
	shop.close_modal()
	shop.open_shop("furniture")
	shop._set_section("stock")
	shop._select(shop._tiles.keys()[0])
	await settle()
	check(shop._featured!=null and shop._inspect.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Enlarged furniture uses native pixel sampling")
	shop.close_modal()
	shop.free()
