extends Node
## 实机 1280×720 高清渲染截图巡检器（非无头模式，完整测试灯光、视差、立绘、塔科夫旋转网格、家具装修与地底挖矿战斗）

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
	await get_tree().process_frame

	# 1. Main Menu Title Screen
	var mm: Control = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	add_child(mm)
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_shot_1_title.png")
	mm.queue_free()
	await get_tree().process_frame

	# 2. Daytime Surface: Market Street (Left Wing)
	GameState.add_gold(900)
	var hs: HomesteadScene = (load("res://scenes/world/homestead.tscn") as PackedScene).instantiate() as HomesteadScene
	add_child(hs)
	await get_tree().process_frame
	hs.cam.position_smoothing_enabled = false
	hs.player.global_position = Vector2(50.0 * 16.0, 33.0 * 16.0)
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_shot_2_market.png")

	# 3. Furnish Monster Lair #1, Settle Vivian, and Toggle B-Key Furniture Build Mode!
	GameState.buy_furniture("furn_coffin_bed")
	GameState.buy_furniture("furn_vanity_mirror")
	GameState.buy_furniture("furn_velvet_drape")
	GameState.buy_furniture("furn_chandelier")
	GameState.buy_furniture("furn_dining_table")
	GameState.place_furniture_from_bag("furn_coffin_bed", 106, 31)
	GameState.place_furniture_from_bag("furn_vanity_mirror", 112, 30)
	GameState.place_furniture_from_bag("furn_velvet_drape", 115, 30)
	GameState.place_furniture_from_bag("furn_chandelier", 109, 26)
	GameState.invite_girl_to_settle("vivian")

	hs.player.global_position = Vector2(104.0 * 16.0, 33.0 * 16.0)
	hs.toggle_build_mode()
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_shot_3_lair_build.png")
	hs.toggle_build_mode()

	# 4. Vivian 128x160 Portrait Romance & Contract Modal
	GameState.backpack.add_item_auto("gift_blood_wine", 1)
	GameState.backpack.add_item_auto("gift_silk_amber", 1)
	hs.romance_modal.open_for_girl("vivian")
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_shot_4_vivian_romance.png")
	hs.romance_modal.close_modal()

	# 5. Tarkov Multi-Cell Rotatable Grid Inventory + Safe Box + 10x8 Manor Stash
	GameState.equipped_weapon = "wpn_bloodsword"
	GameState.equipped_pickaxe = "pick_iron"
	GameState.backpack.add_item_auto("relic_painting", 1) # 2x3
	var m_rot := ItemInstance.create("wpn_musket", 1)     # 3x1 rotated 90 deg to 1x3!
	GameState.backpack.place_instance(m_rot, 3, 1, true)
	GameState.safe_box.add_item_auto("relic_idol", 1)     # 2x2 fills safe box!
	GameState.stash.add_item_auto("wpn_astral_staff", 1)
	GameState.stash.add_item_auto("relic_chalice", 1)
	GameState.stash.add_item_auto("ore_bloodstone", 7)
	hs.inv_modal.open_modal(true)
	await get_tree().create_timer(0.15).timeout
	await _snap("lf_shot_5_tarkov_grid.png")
	hs.inv_modal.close_modal()
	hs.queue_free()
	await get_tree().process_frame

	# 6. Nightly Random-Seed Underground Raid (Dynamic Torch/Lantern Lighting + Crimson Beam + Extraction Cage)
	GameState.prepare_night_raid(202688)
	var raid: AbyssRaidScene = (load("res://scenes/world/abyss_raid.tscn") as PackedScene).instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame
	raid.cam.position_smoothing_enabled = false
	raid.player.global_position = Vector2(78.0 * 16.0, 45.0 * 16.0)
	# Spawn a nearby skeleton & fire a Crimson Moonbeam + Astral Bouncing Orb for action showcase!
	CaveEnemy.spawn(raid.entity_layer, raid.tile_world, Vector2(85.0 * 16.0, 45.0 * 16.0), "skeleton")
	Projectile.spawn(raid.entity_layer, raid.tile_world, Vector2(81.0 * 16.0, 44.0 * 16.0),
		Vector2(220.0, 0.0), 28, 150.0, Color("#e85d68"), true, 0, 2, true)
	Fx.play_vfx(raid, "sword-slash", Vector2(79.5 * 16.0, 44.0 * 16.0), 0.48, 0.0)
	await get_tree().create_timer(0.18).timeout
	await _snap("lf_shot_6_abyss_raid.png")
	raid.queue_free()

	SaveSystem.delete_save()
	SaveSystem.save_path = SaveSystem.DEFAULT_SAVE_PATH
	get_tree().quit(0)
