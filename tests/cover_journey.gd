extends "res://tests/loss_journey.gd"
## Start from a private day-three save with a fitted muzzle. Buy the rig if needed.
var _rig_id := 0
var _part_id := 0


var _repeat := false


func campaign() -> void:
	_repeat=home.report_modal.visible and GameState.last_raid_report.get("claims",0)==2
	if _repeat:
		if GameState.equip_slots.rig.insured or GameState.equip_slots.primary.sockets.muzzle.insured: await fail("reload restored spent cover")
		home.report_modal.close_modal()
		await frames(8)
	await super.campaign()


func enter(route: String) -> void:
	if _repeat:
		await super.enter(route)
		return
	# The current first commission no longer guarantees this particular rig.
	if not GameState.backpack.items.any(func(it): return it.def_id=="rig_t2_bandolier"):
		await street(34,"shop")
		var shop=home.shop_modal
		await press(shop._tabs.get_child(0))
		for tab in shop._filters.get_children():
			if tab.get_meta("key","")=="bag_rig": await press(tab)
		await press(shop._tiles.get("rig_t2_bandolier"))
		await press(shop._action)
		shop.close_modal()
		await frames(8)
	await tap(KEY_TAB)
	var inv := home.inv_modal
	if not inv.visible: await fail("home kit")
	for item in GameState.backpack.items:
		if item.def_id=="rig_t2_bandolier":
			_rig_id=item.uid
			inv._bp_view.equip_instance(item,"rig")
			break
	await frames(24)
	if GameState.equip_slots.rig.uid!=_rig_id: await fail("rig not equipped")
	var gun: ItemInstance=GameState.equip_slots.primary
	_part_id=int(gun.sockets.muzzle.uid)
	var cash := GameState.gold
	await press(inv._insure_btn)
	var dialog=inv.get_node("CoverDialog")
	var price := int(dialog._offer.gear_cost)+int(dialog._offer.part_cost)
	if dialog._gear.disabled or dialog._parts.disabled: await fail("missing quotes")
	await capture("before")
	for b: Button in [dialog._gear,dialog._parts]:
		b.grab_focus()
		await tap(KEY_ENTER)
		if not b.button_pressed: await fail("option")
		await frames(44)
	if GameState.gold!=cash or gun.sockets.muzzle.insured: await fail("preview committed")
	await capture("quote")
	await press(dialog._buy)
	if GameState.gold!=cash-price or not gun.sockets.muzzle.insured or not GameState.equip_slots.rig.insured:
		await fail("purchase")
	trace("paid %d rig %d part %d"%[price,_rig_id,_part_id])
	await capture("paid")
	await press(dialog._back)
	await tap(KEY_TAB)
	await super.enter(route)


func _inspect_receipt() -> void:
	await super._inspect_receipt()
	var report := GameState.last_raid_report
	var kit := GameState.equip_slots
	if _repeat:
		if report.claims!=0 or not report.losses.has("rig_t2_bandolier") or not report.losses.has("mod_brass_shroud"):
			await fail("unpaid repeat payout")
		if not kit.primary.starter_cover or not kit.primary.sockets.is_empty(): await fail("starter gun")
		trace("COVER REPEAT PASS")
		return
	if not report.has("claims") or report.claims!=2 or not kit.primary.starter_cover or kit.rig.uid!=_rig_id or kit.rig.insured:
		await fail("base payout")
	if int(kit.primary.sockets.muzzle.uid)!=_part_id or kit.primary.sockets.muzzle.insured or GameState.primary_mag.count!=0:
		await fail("part payout")
	if not report.losses.has("ammo_lead") or not report.protected_items.claimed.has("mod_brass_shroud"):
		await fail("manifest")
	trace("COVER LIVE PASS")
