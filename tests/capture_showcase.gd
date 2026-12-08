extends Node
## 实机 1280×720 高清截图验收（新增：真塔科夫摸箱鉴定、7槽位装备+胸挂+大红背包、迷雾大地图、商人声望维修）

const OUT_DIR: String = "/Users/libenshi/.gemini/antigravity/brain/23532dc0-96c2-4b82-97c3-0ea38812bb01"


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("%s/%s" % [OUT_DIR, filename])


func _ready() -> void:
	AudioManager.muted = true
	SaveSystem.save_path = "user://love_and_fight_shot_tmp.json"
	GameState.reset_new_game()
	GameState.add_gold(1500)
	GameState.add_merchant_spent("smith", 700)
	await get_tree().process_frame

	# 1. Homestead + Smith Merchant (Lv.2 Rep + Repair + Insure + T1~T6 Color Tiers)
	var hs: HomesteadScene = (load("res://scenes/world/homestead.tscn") as PackedScene).instantiate() as HomesteadScene
	add_child(hs)
	await get_tree().process_frame
	hs.cam.position_smoothing_enabled = false
	GameState.apply_armor_wear(22.0)
	hs.shop_modal.open_shop("smith")
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_v2_merchant.png")
	hs.shop_modal.close_modal()

	# 2. Full 11-Slot Visual Paper-Doll + Tactical Rig + 8x6 Darkmoon Bag + Safe Box + Stash
	GameState.equip_item_by_id("primary", "wpn_bloodsword", true)
	GameState.equip_item_by_id("secondary", "wpn_scattergun", true)
	GameState.equip_item_by_id("helmet", "helm_iron_sallet", true)
	GameState.equip_item_by_id("armor", "arm_inquisitor_plate", true)
	GameState.equip_item_by_id("legs", "legs_t4_wind", true)
	GameState.equip_item_by_id("bag", "bag_darkmoon", false)
	GameState.equip_item_by_id("acc1", "acc_hermes_boots", true)
	GameState.equip_item_by_id("acc2", "acc_ricochet_prism", true)
	GameState.equip_item_by_id("acc3", "acc_phoenix_totem", false)
	GameState.apply_armor_wear(26.0)
	GameState.backpack.add_item_auto("relic_painting", 1)
	GameState.safe_box.add_item_auto("relic_heart_of_moon", 1)
	hs.inv_modal.open_modal(true)
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_v2_tarkov_7slot.png")
	hs.inv_modal.close_modal()
	hs.queue_free()
	await get_tree().process_frame

	# 3. Underground Raid + Authentic Tarkov Searchable Loot Container Modal (partially revealed + T6 Big Red!)
	GameState.prepare_night_raid(202699)
	var raid: AbyssRaidScene = (load("res://scenes/world/abyss_raid.tscn") as PackedScene).instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame
	raid.cam.position_smoothing_enabled = false
	raid.player.global_position = raid.extractions[0].pos + Vector2(-32, -6)
	raid.player.set_hotbar_slot(2)
	raid._update_terraria_cave_lighting()
	raid.map_overlay.reveal_around(raid.tile_world.world_to_tile(raid.player.global_position), raid.extractions, raid.chests, 22)
	await get_tree().create_timer(0.10).timeout
	await _snap("lf_v2_terraria_light.png")

	var test_box := GridInventory.new(4, 4)
	test_box.add_item_auto("relic_heart_of_moon", 1, false, true)
	test_box.add_item_auto("gift_blood_wine", 1, false, true)
	test_box.add_item_auto("ammo_abyss_tungsten", 15, false, false)
	test_box.add_item_auto("relic_idol", 1, false, false)
	raid.loot_modal.open_container(test_box, "封锁地牢绝密保险箱")
	await get_tree().create_timer(0.35).timeout
	await _snap("lf_v2_loot_search.png")
	raid.loot_modal.close_modal()

	# 4. M-Key Fog-of-War Full Exploration Map + Nightly Roguelike Modifiers
	raid.map_overlay.toggle_full_map()
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_v2_full_map.png")
	raid.queue_free()

	SaveSystem.delete_save()
	SaveSystem.save_path = SaveSystem.DEFAULT_SAVE_PATH
	get_tree().quit(0)
