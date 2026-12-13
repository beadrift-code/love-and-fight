extends "res://tests/expedition_flow.gd"
## Run without a display, using isolated save data.

func _run() -> void:
	SaveSystem.save_path="user://counter_kit_%d.json" % OS.get_process_id()
	AudioManager.muted=true
	GameState.reset_new_game()
	GameState.guide_state.dismissed=true
	GameState.prologue_seen=true
	_armor()
	_grips()
	await _smith()
	await _hold_sockets()
	SaveSystem.delete_save()
	print("TRADE LOADOUT | %d checks | %d failures" % [_checks,_failures])
	AudioManager.quit_game(1 if _failures else 0)


func _armor() -> void:
	for key in GameState.ARMOR_SHARE: GameState.equip_slots[key]=null
	var base:=GameState.resolve_armor_hit(GameState.get_armor_protection(),100,12,1,1)
	_check(base.flesh_dmg==100 and base.wear_by_slot.legs==0.0,"No gear, no reduction or wear")
	var head:=ItemInstance.create("helm_abyss_crown")
	GameState.equip_slots.helmet=head
	var protection:=GameState.get_armor_protection()
	var crown:=GameState.resolve_armor_hit(protection,100,12,1,1)
	_check(crown.flesh_dmg>=75 and crown.flesh_dmg<100,"A helmet cannot cover the torso or legs")
	_check(is_equal_approx(protection.rating,0.25*protection.coverage.helmet.grade),"Helmet contributes one quarter of the rating")
	var chest:=ItemInstance.create("arm_inquisitor_plate")
	var legs:=ItemInstance.create("legs_t1_cloth")
	GameState.equip_slots.armor=chest
	GameState.equip_slots.legs=legs
	protection=GameState.get_armor_protection()
	var combo:=GameState.resolve_armor_hit(protection,100,12,1,1)
	var expected:=0.0
	for key in ["armor","helmet","legs"]:
		var piece: ItemInstance=GameState.equip_slots[key]
		var sample:=ItemDB.ranked_hit(100,12,1,int(protection.coverage[key].grade),piece.durability,piece.get_max_durability(),1,0)
		var ratio:=0.5 if key=="armor" else 0.25
		expected+=ratio*float(sample.flesh_dmg)
		_check(is_equal_approx(combo.wear_by_slot[key],ratio*sample.armor_wear*(.90 if key=="armor" else 1.0)),key+" absorbs its directional share, with the Inquisitor guard reduction only on the chest")
	_check(combo.flesh_dmg==roundi(expected) and combo.flesh_dmg<crown.flesh_dmg,"Mixed plates weigh all three damage results")
	var before:=head.durability
	GameState.apply_armor_losses(combo.wear_by_slot)
	_check(head.durability<before and chest.durability<chest.get_max_durability(),"Durability is charged to each equipped piece")
	head.durability=0
	var broken:=GameState.resolve_armor_hit(GameState.get_armor_protection(),100,12,1,1)
	GameState.equip_slots.helmet=null
	var missing:=GameState.resolve_armor_hit(GameState.get_armor_protection(),100,12,1,1)
	_check(broken==missing and broken.flesh_dmg>combo.flesh_dmg,"Broken protection is equivalent to an empty slot")


func _grips() -> void:
	var rig:=CharacterRig.new()
	add_child(rig)
	var frames:=0
	for kind: String in CharacterRig.HELD_ANCHORS.data:
		var sheet:Texture2D=load("res://assets/sprites/characters/held_%s.png"%kind)
		var pixels:=sheet.get_image()
		var poses:Array=CharacterRig.HELD_ANCHORS.data[kind]
		for i in poses.size():
			var spot:=Vector2i(roundi(poses[i][0][0]*2),roundi(poses[i][0][1]*2))
			var ink:=false
			for x in range(-2,3):
				for y in range(-2,3):
					var point:=spot+Vector2i(60*i+x,y)
					if Rect2i(60*i,0,60,46).has_point(point) and pixels.get_pixelv(point).a>0.25: ink=true
			_check(ink,"Handle ink at %s %d" % [kind,i])
			frames+=1
	rig.set_held_item("wpn_flail_t3_spiked")
	for side in [-1,1]:
		for step in 24:
			var angle:=TAU*step/24.0
			rig.set_combat_stance(1,false,angle,true)
			rig.update_rig(1.0/60,CharacterRig.AnimState.RUN,side,angle,false,false,side*2.0)
			var grip:=rig._swing_handle
			_check(grip.visible and grip.global_position.distance_to(rig.hand_socket.global_position)<0.1,"Flail grip stays in the hand")
			_check(grip.to_global(rig.muzzle_socket.position).distance_to(rig.get_muzzle_global_pos())<0.1,"Chain remains on the moving handle")
	rig.set_combat_stance(0,false,0,false)
	_check(not rig._swing_handle.visible and rig.held_spr.self_modulate.a==1.0,"Return to the resting frame")
	rig._stride=0.0
	for i in 96:
		rig._advance_gait(1.0/60,true,0.5,1)
		_check(is_equal_approx(rig._stride,fposmod((i+1)/24.0,4.0)) or absf(rig._stride-4.0)<0.00001,"Stride follows half-pixel movement")
	var old:=rig._stride
	rig._advance_gait(1.0/60,true,0.0,1)
	_check(is_equal_approx(old,rig._stride),"Walking into a wall does not advance the stride")
	print("Checked ",frames," held item poses")
	rig.queue_free()


func _frames(total: int) -> void:
	for i in total: await get_tree().process_frame


func _smith() -> void:
	GameState.day=1
	GameState.gold=6000
	var shop:=ShopModal.new()
	add_child(shop)
	shop.open_shop("smith")
	shop._set_filter("parts")
	await _frames(5)
	_check(shop._offers.size()==GearCraft.PARTS.size(),"Every compatible part has an offer")
	_check(shop._offers.mod_amethyst_lens.locked,"Advanced parts are locked on the first day")
	var wallet:=GameState.gold
	shop._select("mod_amethyst_lens")
	shop._transact()
	_check(GameState.gold==wallet and GameState.backpack.count_def("mod_amethyst_lens")==0,"A locked part cannot be bought")
	shop._select("mod_lead_pommel")
	var price:=int(shop._offers.mod_lead_pommel.price)
	var bounds:=shop._panel.get_global_rect()
	shop._transact()
	await _frames(12)
	_check(GameState.gold==wallet-price and GameState.backpack.count_def("mod_lead_pommel")==1,"Purchased part goes to the backpack")
	_check(shop._status.visible and shop._panel.get_global_rect()==bounds,"The toast leaves the shop in place")
	await _frames(100)
	_check(not shop._status.visible and shop._panel.get_global_rect()==bounds,"Toast fades out without changing the panel")
	GameState.day=25
	GameState.merchant_spent.smith=1900
	shop.refresh_shop()
	for item in GearCraft.PARTS: _check(not shop._offers[item].locked,"Late part unlock "+item)
	shop.close_modal()
	shop.queue_free()


func _ctrl(held: bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=KEY_CTRL
	event.physical_keycode=KEY_CTRL
	event.pressed=held
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(4)


func _hold_sockets() -> void:
	GameState.equip_slots.primary=ItemInstance.create("wpn_mlock_t1_rust",1,true)
	GameState.equip_slots.secondary=ItemInstance.create("wpn_shortsword",1,true)
	var inv:=InventoryModal.new()
	add_child(inv)
	inv.open_modal(true)
	await _frames(4)
	for key in ["secondary","primary"]:
		var motion:=InputEventMouseMotion.new()
		motion.position=inv._slot_widgets[key].get_global_rect().get_center() if key=="secondary" else Vector2(2,3)
		motion.global_position=motion.position
		get_viewport().push_input(motion,true)
		await _frames(2)
		await _ctrl(true)
		_check(inv._page_weapon==GameState.equip_slots[key] and inv._weapon_page.visible,"Hold Ctrl for "+key)
		await _ctrl(false)
		_check(inv._page_weapon==null and not inv._weapon_page.visible,"Release Ctrl closes the socket page")
	inv.close_modal()
	inv.queue_free()
