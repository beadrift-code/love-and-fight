extends Node
## Optional full-resolution UI captures using an isolated test inventory.
var failures := 0
var inv: InventoryModal
var folder := OS.get_environment("LAF_WARDROBE")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _wait() -> void:
	for i in 18:
		await get_tree().process_frame


func _snap(tag: String) -> void:
	await _wait()
	var screen := get_viewport().get_visible_rect()
	var third := inv._inspect.get_rect() if inv._personal else inv._stash_box.get_rect()
	var gear := inv._equipment.get_rect()
	var pack := inv._pack.get_rect()
	_check(screen.encloses(gear) and screen.encloses(pack) and screen.encloses(third),tag+" viewport")
	_check(not gear.intersects(pack) and not gear.intersects(third) and not pack.intersects(third),tag+" overlap")
	_check(inv._nav.is_visible_in_tree(),tag+" navigation")
	for grid: Control in [inv._rig_view,inv._bp_view,inv._sb_view,inv._kc_view]:
		_check(pack.encloses(grid.get_global_rect()),tag+" pouch")
	if inv._personal:
		_check(third.encloses(inv._inspect.painting.get_global_rect()),tag+" item picture")
		_check(inv._inspect.painting.size.y >= 64,tag+" artwork size")
		_check(inv._slot_widgets.size()==11,tag+" all slots")
	if folder.is_empty(): return
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	_check(img.get_size()==Vector2i(1920,1080),"Native capture dimensions")
	_check(img.save_png(folder.path_join(tag+".png"))==OK,tag)


func _hover(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = Vector2(2,0)
	get_viewport().push_input(event,true)


func _check_thumbnails() -> void:
	var checks := 0
	for id: String in ItemDB.get_items_by_cat("weapon"):
		var texture := InventorySkin.item_preview(id)
		_check(texture!=null,id+" has no preview")
		if not texture: continue
		var item := ItemInstance.create(id)
		for rotated: bool in [false,true]:
			var cells := item.get_size_for_rot(rotated)
			for space: Vector2 in [Vector2(33,30),Vector2(cells)*13-Vector2(5,6),Vector2(cells)*26-Vector2(5,6)]:
				var source := texture.get_size()
				var pose := InventorySkin.weapon_pose(source,space,rotated)
				var projected := Vector2(absf(cos(pose.x)),absf(sin(pose.x)))
				var span := Vector2(projected.dot(source),projected.dot(Vector2(source.y,source.x)))*pose.y
				_check(span.x<=space.x+.01 and span.y<=space.y+.01,id+" clipped")
				# A proportionally fitted image must completely fill its limiting axis.
				_check(maxf(span.x/space.x,span.y/space.y)>=.999,id+" undersized")
				if maxf(source.x,source.y)>=minf(source.x,source.y)*1.45:
					if minf(space.x,space.y)>=maxf(space.x,space.y)*.87:
						_check(absf(span.x-span.y)<.01,id+" diagonal")
					else:
						_check((span.x>span.y)==(space.x>space.y),id+" wrong axis")
				checks += 1
	print("THUMBNAILS | ",checks," fits")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveSystem.save_path = "user://wardrobe_%d.json" % OS.get_process_id()
	var locale := OS.get_environment("LAF_DETAIL_LANG")
	if locale in Loc.SUPPORTED_LANGS: Loc.set_language(locale,false)
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = 8
	GameState.gold = 127842
	GameState.equip_item_by_id("helmet","helm_guild_deep")
	GameState.equip_item_by_id("armor","arm_guild_abyss")
	GameState.equip_item_by_id("legs","legs_guild_star")
	GameState.equip_item_by_id("primary","wpn_mlock_t5_dragoon")
	GameState.equip_item_by_id("secondary","wpn_shortsword")
	GameState.backpack.clear()
	for id in ["find_royal_orrery","wpn_shortsword","pot_heal","ore_iron","ammo_lead","mod_brass_shroud"]:
		GameState.backpack.add_item_auto(id,1)
	GameState.rig_inv.add_item_auto("pot_heal",2)
	GameState.safe_box.add_item_auto("ore_iron",3)
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await _wait()
	inv = estate.inv_modal
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	get_viewport().push_input(tab,true)
	tab.pressed = false
	get_viewport().push_input(tab,true)
	_check(inv.visible and inv._personal,"Tab opens the personal page")
	await _wait()
	var relic: ItemInstance = GameState.backpack.items[0]
	_hover(inv._bp_view.item_screen_center(relic))
	await _snap("relic")
	_check(inv._inspect.item==relic,"Inspect the hovered backpack item")
	_hover(inv._slot_widgets.primary.get_global_rect().get_center())
	await _snap("primary")
	_check(inv._inspect.item==GameState.equip_slots.primary and inv._inspect._sockets.visible,"Main slot")
	_hover(inv._slot_widgets.armor.get_global_rect().get_center())
	await _snap("armor")
	_check(inv._inspect.item==GameState.equip_slots.armor,"Armor slot")
	inv._inspect.flip()
	await _snap("details")
	_check(inv._inspect._scroll.visible,"Details in the right rail")
	inv._tabs[1].pressed.emit()
	await _snap("stash")
	inv._tabs[0].pressed.emit()
	await _wait()
	_hover(inv._slot_widgets.primary.get_global_rect().get_center())
	await _wait()
	inv._inspect._sockets.pressed.emit()
	await _snap("sockets")
	_check(inv._page_weapon==GameState.equip_slots.primary and inv._inspect.item==inv._page_weapon,"Socket view retains item")
	_hover(inv._bp_view.item_screen_center(GameState.backpack.items.back()))
	await _snap("part")
	_check(inv._inspect.item.def_id=="mod_brass_shroud","Inspect the selected fitting alongside its host")
	inv._close_weapon_page()
	inv.close_modal()
	GameState.equip_item_by_id("bag","bag_t6_void_pack")
	GameState.equip_item_by_id("rig","rig_t6_sovereign")
	GameState.keychain.resize_grid(3,3)
	GameState.safe_box.resize_grid(3,2)
	inv.open_personal()
	await _wait()
	inv._bp_view.grab_focus()
	inv._bp_view.select_item(GameState.backpack.items[1])
	for pressed in [true,false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_DPAD_LEFT
		pad.pressed = pressed
		get_viewport().push_input(pad,true)
	_check(inv._bp_view.selected_item()==relic,"D-pad selects the first item")
	await _snap("large")
	_check(inv._inspect.item == relic,"Navigation follows the selected item")
	_hover(Vector2(320,12))
	await _wait()
	inv._help.button_pressed = true
	await _snap("help")
	inv._help.button_pressed = false
	# A sealed card must not retain the previous name or allow a hidden action.
	relic.searched = false
	inv._inspect.present(relic, inv._bp_view)
	_check(not inv._inspect._facts.visible and inv._inspect._tex==null and not inv._inspect._action.visible and inv._inspect.title.tooltip_text.is_empty(),"Sealed item")
	relic.searched = true
	inv.close_modal()
	_check_thumbnails()
	GameState.backpack.clear()
	for id in ["wpn_lbow_t2_ironwood","wpn_shortsword","wpn_mlock_t5_dragoon","wpn_axe_t1_hatchet","wpn_xbow_t2_heavy","wpn_blade_t2_saber","wpn_shd_t2_kite","wpn_spear_t1_pike"]:
		GameState.backpack.add_item_auto(id,1)
	inv.open_personal()
	await _wait()
	_hover(inv._bp_view.item_screen_center(GameState.backpack.items[0]))
	await _snap("collection")
	inv.close_modal()
	inv.open_modal(false)
	await _wait()
	_check(not inv._inspect.visible and not inv._nav.visible and not inv._pointer.docked,"Underground retains field controls")
	inv.close_modal()
	print("WARDROBE | ", failures, " failures")
	AudioManager.quit_game(1 if failures else 0)
