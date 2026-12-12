extends RefCounted


static func run(host: Node, check: Callable) -> void:
	_loose_parts(host,check)
	_manual_swap(host,check)
	_reload_stores(host,check)
	_skills_and_ward(host,check)
	GameState.reset_new_game()


static func _loose_parts(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.backpack.clear()
	GameState.stash.clear()
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	GameState.equip_item_instance("primary",gun)
	var spare := ItemInstance.create(gun.def_id)
	GameState.stash.try_place_instance_auto(spare)
	var chest := GridInventory.new(4,3)
	chest.stock_loot("mod_rotary_mag")
	var part := chest.items[0]
	part.insured = true
	part.raid_count = 1
	var loot := LootContainerModal.new()
	host.add_child(loot)
	loot.open_container(chest,"旧军械弹药箱")
	check.call(not WeaponPartTransfer.preview(part,gun,false).commit().ok,"A still-sealed armory fitting cannot be installed")
	loot._process(2.0)
	check.call(part.searched and not WeaponPartTransfer.preview(part,gun,false).commit().ok,"Appraising a part in the chest does not yet grant ownership")
	loot._box_view._quick_transfer_at(part.gx,part.gy)
	part = GameState.backpack.get_by_uid(part.uid)
	loot.close_modal()
	loot.free()
	var panel := InventoryModal.new()
	host.add_child(panel)
	panel.open_modal(false)
	panel._slot_widgets.primary.pressed.emit()
	check.call(panel._weapon_page.visible and panel._page_weapon==gun and panel._weapon_mag.text.contains("/ 5"),
		"Clicking the equipped gun opens its fitted sockets and current capacity")
	var breech: WeaponSocketSlot
	for socket in panel._socket_widgets:
		if socket.socket_key=="breech": breech=socket
	check.call(breech!=null and breech.accepts(part),"The weapon page provides a matching drop target")
	if breech != null:
		panel._bp_view._handle_left_click(part.gx,part.gy)
		breech.drop_held_item()
	check.call(gun.sockets.get("breech",{}).get("uid")==part.uid and gun.sockets.breech.insured
		and gun.sockets.breech.raid_count==1 and GameState.backpack.get_by_uid(part.uid)==null
		and panel._weapon_mag.text.contains("/ 8"),"Dragging fits the same insured part and updates the gun page without closing it")
	panel.close_modal()
	panel.free()
	var fresh := ItemInstance.create("mod_rotary_mag")
	GameState.backpack.try_place_instance_auto(fresh)
	check.call(not WeaponPartTransfer.preview(fresh,gun,false).commit().ok and GameState.backpack.get_by_uid(fresh.uid) == fresh and not WeaponPartTransfer.preview(fresh,spare,false).commit().ok,"Occupied mounts and a remote warehouse gun leave the fitting untouched")
	GameState.stash.try_place_instance_auto(ItemInstance.create("case_ammo"))
	var before := GameState.to_save_dict()
	var next_uid := ItemInstance._next_uid
	var plan := WeaponPartTransfer.preview(fresh,spare,true)
	check.call(plan.problem.is_empty() and before == GameState.to_save_dict() and next_uid == ItemInstance._next_uid,"Inspecting a loose part at home leaves unopened cases, physical IDs and inventory unchanged")
	GameState.backpack.transfer_to(fresh,GameState.safe_box)
	check.call(not plan.commit().ok and spare.sockets.is_empty(),"Moving a loose fitting before confirming invalidates its original preview")
	var available := true
	for id: String in GearCraft.PARTS:
		var slot: String = GearCraft.PARTS[id][1]
		var model := "wpn_spear_t6_longinus"
		if slot in GearCraft.SOCKETS.bow: model = "wpn_sbow_t6_eclipse"
		elif slot in GearCraft.SOCKETS.gun: model = "wpn_mlock_t6_abyss"
		var weapon := ItemInstance.create(model)
		GameState.equip_item_instance("primary",weapon)
		var fitting := ItemInstance.create(id)
		GameState.backpack.try_place_instance_auto(fitting)
		var fit := WeaponPartTransfer.preview(fitting,weapon,false)
		available = available and ResourceLoader.exists(ItemDB.get_item(id).icon) and ResourceLoader.exists("res://assets/sprites/items/inspection/%s.png" % id)
		available = available and fit.problem.is_empty() and fit.commit().ok and weapon.sockets[slot].uid == fitting.uid
	check.call(available,"All twelve loose fittings have both artwork sizes and mount into their corresponding physical weapon family")


static func _manual_swap(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon",1,true)
	GameState.equip_item_instance("primary",gun)
	GameState.primary_mag = {"count":5,"ammo_id":"ammo_silver_ap"}
	var twin := ItemInstance.create(gun.def_id)
	GameState.backpack = GridInventory.new(5,2)
	GameState.backpack.try_place_instance_auto(twin)
	GameState.rig_inv = GridInventory.new(1,1)
	GameState.safe_box = GridInventory.new(1,1)
	var ammo_case := ItemInstance.create("case_ammo")
	GameState.stash.try_place_instance_auto(ammo_case)
	var pack := InventoryModal.new()
	host.add_child(pack)
	pack.open_modal(false)
	var before := GameState.to_save_dict()
	pack._bp_view.equip_instance(twin,"primary")
	check.call(GameState.to_save_dict() == before and pack._info_lbl.text.contains("5 发"),"A full field pack rejects a manual weapon exchange and preserves both guns, the magazine and the warehouse")
	pack.close_modal()
	pack.open_modal(true)
	pack._bp_view.equip_instance(twin,"primary")
	check.call(GameState.equip_slots.primary == twin and GameState.primary_mag.count == 0 and GameState.backpack.get_by_uid(gun.uid) == gun and ammo_case.case_inventory().count_def("ammo_silver_ap") == 5,"The same swap at home unloads the exact rounds to the ammo case and the replacement begins empty")
	GameState.primary_mag = {"count":4,"ammo_id":"ammo_abyss_tungsten"}
	GameState.swap_primary_secondary_weapons()
	check.call(GameState.equip_slots.secondary == twin and GameState.secondary_mag.count == 4 and GameState.primary_mag.count == 8,"Quick swapping the two equipped hands keeps each weapon's magazine attached")
	pack._unequip_slot("secondary")
	check.call(GameState.equip_slots.secondary == null and GameState.secondary_mag.count == 0 and ammo_case.case_inventory().count_def("ammo_abyss_tungsten") == 4 and GameState.backpack.get_by_uid(twin.uid) == twin,"Taking a loaded secondary off the paper doll returns the rounds before clearing that hand")
	pack.close_modal()
	pack.free()

	GameState.backpack.remove_by_uid(gun.uid)
	GameState.equip_item_instance("primary",gun)
	var drum := ItemInstance.create("mod_rotary_mag")
	gun.sockets.breech = drum.to_dict()
	GameState.primary_mag = {"count":8,"ammo_id":"ammo_silver_ap"}
	GameState.backpack = GridInventory.new(4,1)
	GameState.rig_inv = GridInventory.new(1,1)
	GameState.backpack.place_instance(ItemInstance.create("mod_lead_pommel"),2,0,false)
	var blocker := ItemInstance.create("mod_brass_shroud")
	GameState.backpack.place_instance(blocker,3,0,false)
	before = GameState.to_save_dict()
	check.call(not GameState.strip_parts(gun,GameState.backpack).ok and GameState.to_save_dict() == before,"A failed strip preserves the drum and its loaded rounds when only the ammo footprint fits")
	GameState.backpack.remove_by_uid(blocker.uid)
	var stripped := GameState.strip_parts(gun,GameState.backpack)
	check.call(stripped.ok and GameState.primary_mag.count == 5 and GameState.backpack.count_def("ammo_silver_ap") == 3 and GameState.backpack.get_at(3,0).uid == drum.uid and gun.sockets.is_empty(),"Removing the drum fits the two-cell ammo box into the only adjacent cells and the real fitting into the isolated cell")
	GameState.backpack.remove_by_uid(drum.uid)
	gun.sockets.breech = drum.to_dict()
	GameState.primary_mag.count = 8
	GameState.backpack = GridInventory.new(1,1)
	GameState.rig_inv = GridInventory.new(2,1)
	var case_rounds := ammo_case.case_inventory().count_def("ammo_silver_ap")
	stripped = GameState.strip_parts(gun,GameState.backpack)
	check.call(stripped.ok and GameState.backpack.get_by_uid(drum.uid) != null and GameState.rig_inv.count_def("ammo_silver_ap") == 3 and ammo_case.case_inventory().count_def("ammo_silver_ap") == case_rounds,"In the field a one-cell pack takes the returned fitting while the rig receives its three rounds")
	GameState.backpack.remove_by_uid(drum.uid)
	gun.sockets.breech = drum.to_dict()
	GameState.primary_mag.count = 8
	stripped = GameState.strip_parts(gun,GameState.backpack,"breech",true)
	check.call(stripped.ok and GameState.backpack.get_by_uid(drum.uid) != null and ammo_case.case_inventory().count_def("ammo_silver_ap") == case_rounds+3 and GameState.rig_inv.count_def("ammo_silver_ap") == 3,"The same one-cell pack in the estate returns the excess to the physical ammo case")


static func _reload_stores(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	GameState.equip_item_by_id("primary","wpn_mlock_t5_dragoon")
	GameState.rig_inv.clear()
	GameState.backpack.clear()
	GameState.safe_box.clear()
	GameState.safe_box.add_item_auto("ammo_lead",30)
	GameState.rig_inv.add_item_auto("ammo_silver_ap",12,false,false)
	var player := PlayerSide.new()
	host.add_child(player)
	check.call(not player.start_reload() and GameState.reload_ammo_id().is_empty(),"Protected and unappraised rounds alone cannot start the reload animation")
	GameState.rig_inv.add_item_auto("ammo_lead",1)
	GameState.backpack.add_item_auto("ammo_lead",1)
	GameState.primary_mag = {"count":1,"ammo_id":"ammo_silver_ap"}
	var loaded := GameState.reload_primary_weapon()
	check.call(loaded.ok and loaded.loaded == 2 and GameState.primary_mag.ammo_id == "ammo_lead" and GameState.safe_box.count_def("ammo_lead") == 30 and GameState.rig_inv.count_def("ammo_silver_ap",true) == 1,"A caliber change replaces the old round and draws the two identified rounds exclusively from rig and pack")
	GameState.rig_inv.consume_def("ammo_silver_ap",1,true)
	GameState.rig_inv.add_item_auto("ammo_lead",1)
	var began := player.start_reload()
	GameState.rig_inv.consume_def("ammo_lead",1,true)
	player.reload_timer = player.reload_total * 0.5
	check.call(began and not player.start_reload() and not player._active_reload_buff and GameState.primary_mag.count == 2,"A perfect-timing press after losing the reserve cannot grant a bonus or create ammunition")
	GameState.gold = 0
	GameState.stash.clear()
	GameState.stash.add_item_auto("ammo_lead",60)
	var uid := ItemInstance._next_uid
	var quote := GameState.restock_quote()
	var preview_kept_ids := uid == ItemInstance._next_uid
	var packed := GameState.quick_restock_preset()
	check.call(quote.stored == 60 and packed.stored == quote.stored and GameState.restock_carried("ammo_lead",GameState.rig_inv,GameState.backpack) == 60 and GameState.safe_box.count_def("ammo_lead") == 30,"The restock quote and order both fill the usable reserve even with protected rounds in the secure box")
	check.call(preview_kept_ids and GameState.rig_inv.count_def("ammo_silver_ap",true) == 0 and GameState.rig_inv.count_def("ammo_silver_ap") == 12,"Previewing the reserve consumes no physical IDs and the sealed silver box survives resupply intact")
	GameState.rig_inv = GridInventory.new(2,1)
	GameState.backpack = GridInventory.new(1,1)
	GameState.rig_inv.add_item_auto("ammo_silver_ap",60)
	GameState.primary_mag = {"count":1,"ammo_id":"ammo_lead"}
	var snapshot := GameState.to_save_dict()
	var failure := GameState.reload_primary_weapon()
	check.call(not failure.ok and failure.mark==&"ammo_space" and snapshot==GameState.to_save_dict(),"An incompatible full reserve gives the storage icon and preserves both cartridges and the loaded round")
	player.free()


static func _skills_and_ward(host: Node, check: Callable) -> void:
	GameState.reset_new_game()
	var arena := Node2D.new()
	host.add_child(arena)
	var world := TileWorld.new()
	arena.add_child(world)
	world.setup_world(24,24,false,false)
	var player := PlayerSide.new()
	player.tile_world = world
	player.position = Vector2(96,96)
	arena.add_child(player)
	var sounds: Array[float] = []
	world.noise_emitted.connect(func(_pos: Vector2, radius: float): sounds.append(radius))
	var bow := ItemInstance.create("wpn_sbow_t6_eclipse")
	bow.affixes = [{"id":"tether","value":1},{"id":"breaker","value":35}]
	GameState.equip_item_instance("primary",bow)
	for id: String in ["mod_twin_pulley","mod_shadow_string"]:
		var mod := ItemInstance.create(id)
		GameState.stash.try_place_instance_auto(mod)
		GameState.fit_part(bow,mod,GameState.stash)
	var data := bow.combat_definition()
	var target := player.global_position + Vector2(120,-19)
	GameState.primary_mag = {"count":3,"ammo_id":"ammo_arrow"}
	player._slingshot_t = 0.4
	WeaponBehaviors.execute_charged_attack(player,data,target,1)
	var shots := arena.get_children().filter(func(node: Node): return node is Projectile)
	var volley := shots.size() == 3
	for shot: Projectile in shots:
		volley = volley and shot.crit_chance == 1 and shot.spent_round.ammo == "ammo_arrow"
		volley = volley and is_equal_approx(shot.armor_dmg,float(data.armor_dmg)*float(ItemDB.get_item("ammo_arrow").armor_dmg_mult))
	check.call(volley and GameState.primary_mag.count == 0 and player._slingshot_t == 0,"A three-arrow charged release consumes three real cartridges, uses their armor damage and spends one tether opportunity")
	check.call(sounds.size() == 1 and is_equal_approx(sounds[0],float(data.noise)) and is_equal_approx(player._action_cd,0.26/1.18),"One fitted volley emits one reduced mine noise and uses the pulley recovery")
	player._action_cd = 0
	check.call(not WeaponBehaviors.perform_alt_skill(player,data,target),"Retreat requires an arrow")
	GameState.primary_mag.count = 1
	WeaponBehaviors.perform_alt_skill(player,data,target)
	var retreat: Projectile = arena.get_children().filter(func(node: Node): return node is Projectile).back()
	var armored := CaveEnemy.spawn(arena,world,retreat.position+Vector2(10,10),"skeleton",2)
	var expected := ItemDB.compute_ballistic_damage(retreat.damage,float(ItemDB.get_item(bow.def_id).armor_dmg)*1.35,retreat.pen_level,armored.armor_class,armored.armor_dur,armored.max_armor_dur)
	retreat._physics_process(0.01)
	check.call(is_equal_approx(armored.max_armor_dur-armored.armor_dur,float(expected.armor_wear)) and armored.marked_t > 0,"A real backstep arrow applies its 35 percent breaker bonus to the guard's armor and marks the target")
	armored.free()
	check.call(retreat.crit_chance < 1 and retreat.spent_round.get("ammo") == "ammo_arrow" and GameState.primary_mag.count == 0 and is_equal_approx(player._alt_skill_cd,1.05/1.18),"The following retreat shot has normal critical chance and spends its own arrow")
	var gun := ItemInstance.create("wpn_mlock_t5_dragoon")
	GameState.equip_item_instance("primary",gun)
	for id: String in ["mod_walnut_stock","mod_brass_shroud","mod_silver_bore"]:
		var mod := ItemInstance.create(id)
		GameState.stash.try_place_instance_auto(mod)
		GameState.fit_part(gun,mod,GameState.stash)
	GameState.primary_mag = {"count":1,"ammo_id":"ammo_abyss_tungsten"}
	player.velocity = Vector2.ZERO
	WeaponBehaviors.execute_charged_attack(player,gun.combat_definition(),target,1)
	var bullet: Projectile = arena.get_children().filter(func(node: Node): return node is Projectile).back()
	check.call(is_equal_approx(player.velocity.x,-95.0*0.65) and is_equal_approx(sounds.back(),float(gun.combat_definition().noise)) and bullet.pen_level == maxi(5,int(ItemDB.get_item("ammo_abyss_tungsten").pen_level))+2,"A precision shot honors stock recoil, shroud noise, barrel penetration and its actual ammunition")
	var spear := ItemInstance.create("wpn_spear_t6_longinus")
	spear.affixes = [{"id":"tether","value":1},{"id":"hush","value":25}]
	spear.sockets.edge = ItemInstance.create("mod_venom_oil").to_dict()
	GameState.equip_item_instance("primary",spear)
	player._slingshot_t = 0.4
	WeaponBehaviors.start_plunge_dive(player,"spear",Vector2.DOWN,12,3,10,0.1,1.5,100,1)
	var foe := CaveEnemy.spawn(arena,world,player.global_position+Vector2(10,0),"skeleton",1)
	foe.hp = 1000
	GameState.equip_item_instance("primary",bow)
	player._update_plunge_dive(0.01)
	check.call(foe.toxin_t == 4 and player._slingshot_t == 0 and player._plunge_data.crit == 1 and is_equal_approx(sounds.back(),39.0),"A quiet venom spear keeps its own on-hit effect and spent tether when the player changes weapon during the dive")
	foe.free()
	player._plunge_active = false
	var armor: ItemInstance = GameState.equip_slots.armor
	armor.affixes = [{"id":"oath","value":1}]
	GameState.hp = 1
	GameState.poison_time = 8
	player._status_tick_t = 1.6
	var deaths: Array[String] = []
	player.died.connect(func(cause: String): deaths.append(cause))
	player._physics_process(0.01)
	check.call(GameState.ward_used and GameState.hp == 1 and player.rescue_mark == &"ward" and is_equal_approx(player._invuln_timer,1.5) and deaths.is_empty(),"A lethal poison tick spends the red ward and grants its full protection interval")
	player._status_tick_t = 1.6
	player._physics_process(0.01)
	player.take_ballistic_damage(30,0,6,Vector2.ZERO,"高处坠落",null,PlayerSide.Impact.FALL)
	check.call(GameState.hp == 1 and deaths.is_empty(),"A poison tick or landing immediately after a rescue respects the seal's protection interval")
	SaveSystem.save_game()
	GameState.ward_used = false
	SaveSystem.load_game()
	check.call(GameState.ward_used,"Loading the run keeps a spent armor seal spent")
	GameState.hp = 1
	GameState.bleeding_time = 8
	player._status_tick_t = 1.6
	player._invuln_timer = 0
	player._physics_process(0.01)
	check.call(GameState.hp == 0 and deaths.size() == 1,"A second lethal status tick cannot reuse the armor ward")
	arena.free()
