extends RefCounted

const GUN := "wpn_mlock_t5_dragoon"
const SILVER := "ammo_silver_ap"


static func run(host: Node, check: Callable) -> void:
	_home_and_save(check)
	_field_capacity(check)
	_other_weapon_families(check)
	_menus(host,check)
	GameState.reset_new_game()


static func _start(receiver: String) -> void:
	GameState.reset_new_game()
	GameState.equip_item_instance("primary",ItemInstance.create(GUN,1,true))
	GameState.equip_item_instance("secondary",ItemInstance.create(receiver))
	for grid: GridInventory in [GameState.stash,GameState.backpack,GameState.rig_inv,GameState.safe_box]:
		grid.clear()
	GameState.primary_mag = {"ammo_id":SILVER,"count":5}
	GameState.secondary_mag = {"ammo_id":"ammo_lead","count":2}


static func _fit(weapon: ItemInstance, id: String, insured := false) -> ItemInstance:
	var part := ItemInstance.create(id,1,insured)
	part.raid_count = 1
	GameState.stash.try_place_instance_auto(part)
	GameState.fit_part(weapon,part,GameState.stash)
	return part


static func _home_and_save(check: Callable) -> void:
	_start("wpn_mlock_t4_silver")
	var donor: ItemInstance = GameState.equip_slots.primary
	var target: ItemInstance = GameState.equip_slots.secondary
	var rotary := _fit(donor,"mod_rotary_mag",true)
	var shroud := _fit(donor,"mod_brass_shroud")
	var stock := _fit(donor,"mod_walnut_stock")
	var occupied := _fit(target,"mod_brass_shroud")
	var container := ItemInstance.create("case_ammo")
	GameState.stash.try_place_instance_auto(container)
	GameState.primary_mag.count = 8
	donor.affixes = [{"id":"light","value":9}]
	target.affixes = [{"id":"hush","value":18}]
	var before := GameState.to_save_dict()
	var next_uid := ItemInstance._next_uid
	var plan := WeaponPartTransfer.preview(donor,target,true)
	check.call(plan.problem.is_empty() and plan.moving.keys() == ["breech"] and plan.staying == {"muzzle":"槽位已占用","stock":"无此槽位"}, "An occupied muzzle and an unavailable stock stay with the donor")
	check.call(plan.target_after.magazine_capacity() == 8 and target.magazine_capacity() == 5 and plan.surplus == 3 and plan.returns[0].destination == container, "Home preview shows the real capacity change and a three-round refund to the ammo case")
	check.call(next_uid == ItemInstance._next_uid and before == GameState.to_save_dict(), "Opening a quote is read-only, including an unopened storage case and the UID counter")
	var original_cash := GameState.gold
	var mount_record := rotary.to_dict()
	var value := donor.unit_value() + target.unit_value()
	var mass := donor.get_weight_kg() + target.get_weight_kg()
	var ok: bool = plan.commit().ok
	check.call(ok and target.sockets.get("breech") == mount_record and donor.sockets.muzzle.uid == shroud.uid and donor.sockets.stock.uid == stock.uid and target.sockets.muzzle.uid == occupied.uid, "The original insured part and its provenance move, with other sockets kept in place")
	check.call(GameState.primary_mag == {"ammo_id":SILVER,"count":5} and GameState.secondary_mag == {"ammo_id":"ammo_lead","count":2} and container.case_inventory().count_def(SILVER) == 3 and GameState.stash.count_def(SILVER) == 0, "Only the donor unloads and all three silver rounds enter the actual warehouse case")
	check.call(donor.insured and not target.insured and donor.affixes[0].id == "light" and target.affixes[0].id == "hush" and mass > 0 and is_equal_approx(mass,donor.get_weight_kg()+target.get_weight_kg()) and value == donor.unit_value()+target.unit_value() and GameState.gold == original_cash, "Weapon traits, insurance, total fitting weight and trade value are conserved")
	check.call(not plan.commit().ok and container.case_inventory().count_def(SILVER) == 3, "Submitting the same successful preview twice cannot duplicate a part or a cartridge")
	var saved := SaveSystem.save_game() and SaveSystem.load_game()
	var restored: ItemInstance = GameState.equip_slots.secondary
	var restored_case := GameState.stash.get_by_uid(container.uid)
	check.call(saved and restored.uid == target.uid and int(restored.sockets.breech.uid) == rotary.uid and restored.sockets.breech.insured and int(restored.sockets.breech.raid_count) == 1 and restored_case.case_inventory().count_def(SILVER) == 3 and GameState.secondary_mag.count == 2, "Saving and opening the actual save file restores the mounted copy, case rounds and second magazine")


static func _field_capacity(check: Callable) -> void:
	_start(GUN)
	var donor: ItemInstance = GameState.equip_slots.primary
	var twin: ItemInstance = GameState.equip_slots.secondary
	var part := _fit(donor,"mod_rotary_mag",true)
	GameState.primary_mag.count = 8
	GameState.backpack = GridInventory.new(2,1)
	GameState.rig_inv = GridInventory.new(2,1)
	GameState.rig_inv.add_item_auto(SILVER,58)
	GameState.backpack.add_item_auto(SILVER,60)
	var remote := ItemInstance.create(GUN)
	GameState.stash.try_place_instance_auto(remote)
	var mystery := ItemInstance.create("wpn_mlock_t4_silver",1,false,false)
	GameState.stash.try_place_instance_auto(mystery)
	var chest_weapon := ItemInstance.create(GUN)
	var chest := GridInventory.new(6,4)
	chest.try_place_instance_auto(chest_weapon)
	check.call(WeaponPartTransfer.targets(donor,false) == [twin] and not WeaponPartTransfer.preview(donor,remote,false).commit().ok and not WeaponPartTransfer.preview(remote,twin,false).commit().ok, "The field can transfer between identical equipped models and cannot use remote warehouse guns")
	check.call(not WeaponPartTransfer.targets(donor,true).has(mystery) and not WeaponPartTransfer.preview(donor,chest_weapon,false).commit().ok and not WeaponPartTransfer.preview(donor,donor,true).commit().ok, "Uncollected loot, hidden items and the same physical weapon are invalid receivers")
	var plan := WeaponPartTransfer.preview(donor,twin,false)
	check.call(not plan.problem.is_empty() and plan.problem.contains("1 发") and not plan.commit().ok and GameState.rig_inv.count_def(SILVER) == 58 and GameState.primary_mag.count == 8 and donor.sockets.breech.uid == part.uid and twin.sockets.is_empty(), "Insufficient field room rejects the whole move even when part of the refund fits")
	GameState.backpack.items[0].count = 59
	plan = WeaponPartTransfer.preview(donor,twin,false)
	check.call(plan.problem.is_empty() and plan.returns.size() == 2 and plan.returns[0].destination == GameState.rig_inv and plan.returns[0].count == 2 and plan.returns[1].destination == GameState.backpack and plan.returns[1].count == 1, "Two full grids can accept two and one of the returned rounds through partial stacks")
	GameState.backpack.items[0].insured = true
	check.call(not plan.commit().ok and twin.sockets.is_empty() and GameState.rig_inv.count_def(SILVER) == 58, "Changing stack insurance before confirming cannot consume the source or mix refunds into insured ammunition")
	GameState.backpack.items[0].insured = false
	twin.affixes = [{"id":"polish","value":8}]
	check.call(not plan.commit().ok and twin.sockets.is_empty(), "A receiver reforged after the preview requires a refreshed comparison")
	plan = WeaponPartTransfer.preview(donor,twin,false)
	var observed: Array[bool] = []
	var observe := func(): observed.append(GameState.rig_inv.count_def(SILVER) == 60 and GameState.backpack.count_def(SILVER) == 60 and GameState.primary_mag.count == 5 and twin.sockets.has("breech") and not donor.sockets.has("breech"))
	GameState.rig_inv.changed.connect(observe, Object.CONNECT_ONE_SHOT)
	GameState.backpack.changed.connect(observe, Object.CONNECT_ONE_SHOT)
	check.call(plan.commit().ok and observed == [true,true] and GameState.stash.count_def(SILVER) == 0 and GameState.safe_box.items.is_empty(), "Both inventory observers see a fully committed field transfer and no rounds reach protected storage")
	GameState.secondary_mag = {"ammo_id":"ammo_lead","count":4}
	plan = WeaponPartTransfer.preview(twin,donor,false)
	check.call(plan.surplus == 0 and plan.commit().ok and donor.sockets.breech.uid == part.uid and GameState.secondary_mag.count == 4, "A full pack still permits a direct return from the secondary when its four rounds fit the base gun")


static func _other_weapon_families(check: Callable) -> void:
	GameState.reset_new_game()
	var starter: ItemInstance = GameState.equip_slots.primary
	var spear := ItemInstance.create("wpn_spear_t4_silver")
	GameState.equip_item_instance("secondary",spear)
	var pommel := _fit(starter,"mod_lead_pommel")
	var loose_rounds := GameState.stash.count_def("ammo_lead")
	var plan := WeaponPartTransfer.preview(starter,spear,true)
	check.call(plan.surplus == 0 and plan.commit().ok and spear.sockets.grip.uid == pommel.uid and spear.bonus("poise") == 25 and GameState.stash.count_def("ammo_lead") == loose_rounds, "Moving the starter sword's pommel to a spear transfers poise without generating ammunition")
	var from := ItemInstance.create("wpn_lbow_t3_silver")
	var receiver := ItemInstance.create("wpn_xbow_t3_repeat")
	GameState.equip_item_instance("primary",from)
	GameState.equip_item_instance("secondary",receiver)
	_fit(from,"mod_shadow_string")
	_fit(from,"mod_amethyst_lens")
	plan = WeaponPartTransfer.preview(from,receiver,false)
	var predicted := plan.target_after.combat_definition()
	var base := receiver.combat_definition()
	var upgraded: bool = predicted.proj_speed > base.proj_speed and predicted.noise < base.noise
	upgraded = upgraded and predicted.crit_chance > float(base.get("crit_chance",0.12))
	check.call(upgraded and plan.commit().ok and receiver.combat_definition() == predicted and from.sockets.is_empty(), "Bowstring and lens transfer from a longbow to a crossbow with the exact speed, noise and critical chance shown")


static func _menus(host: Node, check: Callable) -> void:
	_start("wpn_mlock_t4_silver")
	var donor: ItemInstance = GameState.equip_slots.primary
	var target: ItemInstance = GameState.equip_slots.secondary
	var part := _fit(donor,"mod_brass_shroud")
	var reserve := ItemInstance.create("wpn_lbow_t3_silver")
	GameState.stash.try_place_instance_auto(reserve)
	var inventory := InventoryModal.new()
	host.add_child(inventory)
	inventory.open_modal(true)
	var slot: EquipmentSlot = inventory._slot_widgets.primary
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	slot._gui_input(right)
	var menu := slot.get_child(slot.get_child_count()-1) as PopupMenu
	check.call(menu != null and menu.get_item_index(2) >= 0 and menu.get_item_index(1) >= 0, "A fitted hand-slot offers direct transfer alongside the existing strip action")
	menu.id_pressed.emit(2)
	menu.hide()
	var overlay := inventory._transfer
	var index := overlay._choices.find(reserve)
	overlay._picker.select(index)
	overlay._picker.item_selected.emit(index)
	check.call(overlay.visible and overlay._apply.disabled and overlay._plan.staying.get("muzzle") == "无此槽位", "Selecting an incompatible bow explains the mismatch and disables confirmation")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	overlay._input(escape)
	check.call(inventory.visible and not overlay.visible and donor.sockets.muzzle.uid == part.uid and target.sockets.is_empty(), "Escape cancels only the transfer, without changing either gun")
	inventory.close_modal()
	inventory.free()
	var forge := WorkbenchModal.new()
	host.add_child(forge)
	forge.open_tab(0)
	var action: Button
	for button: Button in forge.find_children("*","Button",true,false):
		if button.text == "移装配件": action = button
	if action != null: action.pressed.emit()
	check.call(action != null and forge._transfer.visible and forge._transfer._plan.target == target and not forge._transfer._apply.disabled, "The forge card opens with a compatible owned receiver selected")
	forge._transfer._apply.pressed.emit()
	check.call(not forge._transfer.visible and forge._status_lbl.text.contains("已移装 1 件") and target.sockets.muzzle.uid == part.uid, "The workshop confirmation moves the part and refreshes the forge card")
	forge.close_modal()
	forge.free()
	var loose := ItemInstance.create(GUN)
	GameState.backpack.try_place_instance_auto(loose)
	var loose_part := _fit(loose,"mod_rotary_mag")
	var loot := LootContainerModal.new()
	host.add_child(loot)
	var container := GridInventory.new(6,4)
	var treasure_gun := ItemInstance.create(GUN)
	container.try_place_instance_auto(treasure_gun)
	loot.open_container(container,"军械箱")
	loot._bp_view._handle_right_click(loose.gx,loose.gy)
	menu = loot._bp_view.get_child(loot._bp_view.get_child_count()-1) as PopupMenu
	menu.id_pressed.emit(2)
	menu.hide()
	check.call(loot._transfer.visible and not loot._transfer._choices.has(reserve) and not loot._transfer._choices.has(treasure_gun) and loot._transfer._source == loose, "The actual loot-screen backpack starts a transfer without offering chest loot or the estate stash")
	loot._transfer._apply.pressed.emit()
	check.call(loot.visible and not loot._transfer.visible and GameState.backpack.get_by_uid(loose.uid) == loose and loose.sockets.is_empty() and donor.sockets.breech.uid == loose_part.uid, "Field confirmation keeps the search open and the donor in its original pack cell")
	loot.close_modal()
	loot.free()
