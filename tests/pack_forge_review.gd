extends "res://tests/field_ui_rehearsal.gd"
## Standalone review. Read a campaign checkpoint into a disposable slot.
var film := OS.get_environment("LAF_DETAIL_FILM")=="1"
var _last_draw := -1

func _process(delta: float) -> void:
	if not recording or DisplayServer.get_name()=="headless": return
	if _last_draw==Engine.get_frames_drawn(): RenderingServer.force_draw(false,delta)
	_last_draw=Engine.get_frames_drawn()


func wait_for(frames: int) -> void:
	for i in (frames if film else mini(frames,5)): await get_tree().process_frame


func shot(label: String, frames := 45) -> void:
	print("PACK FRAME ",label," ",Engine.get_process_frames())
	await snap(label+".png")
	await wait_for(frames)


func motion(where: Vector2, down: bool) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position=where
	ev.relative=Vector2(2,0)
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(ev,true)


func click_at(where: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.position=where
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=down
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(ev,true)


func drag(start: Vector2, end: Vector2, label: String, via := Vector2.INF) -> void:
	motion(start,false)
	await wait_for(8)
	click_at(start,true)
	await wait_for(6)
	check(not TarkovGridView.drag_state.is_empty(),"Picked up "+label)
	var at := start
	for point: Vector2 in ([via,end] if via.is_finite() else [end]):
		var span := 29 if film else 4
		for i in span:
			motion(at.lerp(point,smoothstep(0,span,i+1)).round(),true)
			await get_tree().process_frame
		if point!=end: await shot("wrong",31)
		at=point
	await wait_for(4)
	await shot(label+"-target",25)
	click_at(end,false)
	motion(Vector2(338,34),false)
	await wait_for(6)
	check(TarkovGridView.drag_state.is_empty(),"Committed "+label)
	await shot(label,36)


func locate(inv: GridInventory, id: String) -> ItemInstance:
	for it in inv.items:
		if it.def_id==id: return it
	return null


func visit(raid: AbyssRaidScene, id: String) -> void:
	for chest: Dictionary in raid.chests:
		if chest.cat!="normal" or locate(chest.container,id)==null: continue
		raid.player.position=chest.pos+Vector2(0,-6)
		raid.cam.reset_smoothing()
		raid.cam.force_update_scroll()
		raid._open_container(chest)
		print("PACK BOX ",chest.title)
		return
	check(false,"Missing chest "+id)


func search(raid: AbyssRaidScene, id: String, label: String) -> void:
	visit(raid,id)
	if failures: return
	var box := raid.loot_modal
	var target := locate(box.container_inv,id)
	await wait_for(14)
	var point := box._box_view.item_screen_center(target)
	motion(point,false)
	await wait_for(3)
	if not target.searched:
		key(KEY_E,true)
		key(KEY_E,false)
	await wait_for(8)
	await shot(label+"-search",6)
	for frame in 480:
		if target.searched: break
		await get_tree().process_frame
	check(target.searched,"Identification "+label)
	await wait_for(6)
	await shot(label+"-found",45)


func _ready() -> void:
	var source := OS.get_environment("LAF_DETAIL_PATH")
	SaveSystem.save_path="user://pack_forge_review_%d.json"%OS.get_process_id()
	var dest := ProjectSettings.globalize_path(SaveSystem.save_path)
	check(not source.is_empty() and DirAccess.copy_absolute(source,dest)==OK and SaveSystem.load_game(),"Save copy")
	if failures: return finish()
	var lang := OS.get_environment("LAF_DETAIL_LANG")
	if lang in Loc.SUPPORTED_LANGS: Loc.set_language(lang,false)
	AudioManager.muted=DisplayServer.get_name()=="headless"
	AudioManager.set_volumes(.94,.44,.95,false)
	var gun: ItemInstance = GameState.equip_slots.primary
	var shop := ShopModal.new()
	add_child(shop)
	shop.open_shop("smith")
	shop._set_filter("parts")
	for id in ["mod_silver_bore","mod_brass_shroud"]:
		shop._select(id)
		check(not shop._action.disabled,"Shop can sell "+id)
		shop._transact()
		check(locate(GameState.backpack,id)!=null,"Purchased "+id)
	shop.close_modal()
	shop.queue_free()
	if failures: return finish()
	GameState.prepare_night_raid(460541,"crypt")
	var raid: AbyssRaidScene=preload("res://scenes/world/abyss_raid.tscn").instantiate()
	add_child(raid)
	raid.cam.position_smoothing_enabled=false
	await wait_for(26)
	var entry := raid.player.position
	var loot := raid.loot_modal
	await search(raid,"mod_rotary_mag","case")
	if failures: return finish()
	var part := locate(loot.container_inv,"mod_rotary_mag")
	await drag(loot._box_view.item_screen_center(part),loot._weapons[0].get_global_rect().get_center(),"chest-fit")
	check(gun.sockets.get("breech",{}).get("uid")==part.uid,"Fitted from the case")
	if failures: return finish()
	loot.close_modal()
	await wait_for(7)
	# Use the six rounds already in this save. The smaller replacement must
	# return the surplus through normal inventory rules.
	var bag_ammo := GameState.backpack.count_def("ammo_lead")+GameState.rig_inv.count_def("ammo_lead")
	var total_ammo := bag_ammo+int(GameState.primary_mag.count)
	key(KEY_R,true)
	key(KEY_R,false)
	await wait_for(14)
	await shot("reload",5)
	for frame in 180:
		if raid.player.reload_timer<=0: break
		await get_tree().process_frame
	var loaded := int(GameState.primary_mag.count)
	check(loaded==gun.magazine_capacity() and loaded>6,"Loaded the larger magazine")
	if failures: return finish()
	await wait_for(10)
	await search(raid,"ore_iron","cart")
	if failures: return finish()
	move_to(loot._take_all)
	mouse(loot._take_all,true)
	await wait_for(7)
	mouse(loot._take_all,false)
	await wait_for(5)
	await shot("collect")
	check(GameState.count_all_owned("ore_iron")>0,"Ore collected")
	loot.close_modal()
	if failures: return finish()
	raid.player.position = entry
	raid.cam.reset_smoothing()
	raid.cam.force_update_scroll()
	var inv := raid.inv_modal
	inv.open_modal(false)
	await wait_for(14)
	motion(Vector2(343,26),false)
	await shot("pack")
	var main: EquipmentSlot = inv._slot_widgets.primary
	main.grab_focus()
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	await wait_for(18)
	check(inv._weapon_page.visible and inv._socket_widgets.size()>=2,"Opened weapon page")
	if failures: return finish()
	var first: WeaponSocketSlot=inv._socket_widgets[0]
	var second: WeaponSocketSlot=inv._socket_widgets[1]
	var silver := locate(GameState.backpack,"mod_silver_bore")
	var shroud := locate(GameState.backpack,"mod_brass_shroud")
	await shot("rail",33)
	await drag(inv._bp_view.item_screen_center(shroud),first.drop_rect().get_center(),"attach",second.get_global_rect().get_center())
	if failures: return finish()
	await drag(inv._bp_view.item_screen_center(silver),second.get_global_rect().get_center(),"replace")
	check(GameState.backpack.get_by_uid(part.uid)!=null and gun.sockets.get("breech",{}).get("uid")==silver.uid,"Returned the old part")
	var returned := GameState.rig_inv.count_def("ammo_lead")+GameState.backpack.count_def("ammo_lead")
	check(loaded>gun.magazine_capacity() and int(GameState.primary_mag.count)==gun.magazine_capacity() and returned+int(GameState.primary_mag.count)==total_ammo,"Surplus rounds are conserved")
	print("PACK REFUND ",loaded," -> ",GameState.primary_mag.count,", returned ",loaded-int(GameState.primary_mag.count),", reserve ",returned)
	if failures: return finish()
	await wait_for(27)
	var landing := GameState.backpack.find_spot_for(shroud)
	var cell := Vector2i(landing.x,landing.y)
	await drag(first.get_global_rect().get_center(),inv._bp_view.get_global_transform()*inv._bp_view._rect_at(cell).get_center(),"remove")
	check(GameState.backpack.get_by_uid(shroud.uid)!=null and not gun.sockets.has("muzzle"),"Removed into an empty cell")
	inv.close_modal()
	if failures: return finish()
	raid._seal_raid()
	check(not GameState.complete_raid_extraction(raid.extractions[0].name,raid.kills_count,raid._raid_mined_blocks(),raid.max_depth_m).is_empty(),"Return to estate")
	raid.queue_free()
	await wait_for(2)
	if failures: return finish()
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	estate.cam.position_smoothing_enabled=false
	if estate.report_modal.visible: estate.report_modal.close_modal()
	var bench := estate.workbench_modal
	bench._gear_uid=gun.uid
	bench.open_tab(0)
	await wait_for(18)
	var button: Button
	for option: Button in bench._forge_footer.find_children("*","Button",true,false):
		if option.text==Loc.t("普通重铸"): button=option
	check(button!=null and not button.disabled,"Can afford the normal recipe")
	if failures: return finish()
	move_to(button)
	var ore := GameState.count_all_owned("ore_iron")
	var before := GameState.gold
	var price := GameState.reforge_cost(gun,false)
	var roll := gun.affixes.duplicate(true)
	var fitted := gun.sockets.duplicate(true)
	await shot("forge",75)
	var pressed_at := button.get_global_rect().get_center()
	click_at(pressed_at,true)
	await hold(21)
	await shot("heat",1)
	check(GameState.gold==before and GameState.count_all_owned("ore_iron")==ore,"No debit before commit")
	await hold(16)
	click_at(pressed_at,false)
	motion(Vector2(336,17),false)
	await shot("strike",28)
	await hold(20)
	await shot("after",145)
	check(bench._last_forge_uid==gun.uid and bench._old_roll==roll and gun.sockets==fitted,"Previous roll and fittings intact")
	check(bench._list_box.size.y<=bench._scroll.size.y,"Result fits")
	check(GameState.gold==before-price and GameState.count_all_owned("ore_iron")==ore-1,"Exactly one debit")
	print("PACK ROLL ",roll," -> ",gun.affixes," price ",price," ore ",ore," day ",GameState.day)
	print("PACK END ",Engine.get_process_frames())
	bench.close_modal()
	estate.queue_free()
	await wait_for(4)
	var rolled := gun.affixes.duplicate(true)
	var restored := SaveSystem.load_game()
	# Nested JSON records use floats for integral fields on reload. Compare their wire values.
	var saved_parts: Dictionary = JSON.parse_string(JSON.stringify(fitted))
	check(restored and GameState.equip_slots.primary.affixes==rolled and GameState.equip_slots.primary.sockets==saved_parts and GameState.gold==before-price and GameState.count_all_owned("ore_iron")==ore-1,"Reload reflects the same charge and gear")
	finish()


func finish() -> void:
	TarkovGridView.cancel_drag_restore()
	SaveSystem.delete_save()
	print("PACK REVIEW | ",failures," failures")
	AudioManager.quit_game(int(failures>0))
