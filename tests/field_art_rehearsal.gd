extends Node2D
## Check presentation using real tile occlusion, drops, inventory, rig and card.
const RED := "find_oldmoon_astrolabe"
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _ready() -> void:
	SaveSystem.save_path = "user://field_art_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	var crosshair := PlayerSide._get_crosshair_cursor().get_image()
	var hotspot := PlayerSide.CURSOR_CENTER
	check(crosshair.get_size()==Vector2i.ONE*(hotspot*2+1) and crosshair.get_pixel(hotspot,hotspot)==Color.WHITE,"Cursor hotspot matches the centre pixel")
	for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var axis: Vector2i = Vector2i.ONE*hotspot + dir*10
		var side := Vector2i(-dir.y,dir.x)
		check(crosshair.get_pixelv(axis+side).r>.9 and crosshair.get_pixelv(axis+side*2).r<.2 and crosshair.get_pixelv(axis+side*2).a==1.0,"Each sight arm has a bright core and an opaque outline")
	var world := TileWorld.new()
	add_child(world)
	world.setup_world(40,24,true,false,true)
	for x in 40: world.set_tile(x,9,TileWorld.T_STONE)
	world.set_tile(10,8,TileWorld.T_STONE)
	var canopy := preload("res://scripts/world/mine_canopy.gd").new()
	canopy.install(world,301,12,18)
	check(canopy.supports(10,10),"Natural roof anchors")
	world.set_tile(10,9,TileWorld.T_EMPTY)
	check(not canopy.supports(10,10),"Removing support releases decorations")
	check(MineContainerCatalog.BACKDROPS.get_size()==Vector2(784,64),"All seven room cells")
	var foot := Vector2(11, 8) * TileWorld.TILE_SIZE
	world.set_tile(10,8,TileWorld.T_EMPTY)
	world.set_tile(11,8,TileWorld.T_PLATFORM)
	check(world.prop_floor_y(foot)==foot.y, "A single supporting edge keeps the prop on a ledge")
	world.set_tile(11,8,TileWorld.T_EMPTY)
	check(world.prop_floor_y(foot)==9 * TileWorld.TILE_SIZE, "A removed ledge exposes the next floor")
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	GameState.prepare_night_raid(1709)
	add_child(raid)
	check(raid.tile_world.bg_layer.material == TileWorld.CAVE_WALL_MATERIAL, "Original cave wall material")
	var lighting := raid.tile_world._light_sprite.material as ShaderMaterial
	check(lighting != null and lighting.shader == preload("res://scripts/effects/mine_light.gdshader")
		and "blend_mul" in lighting.shader.code, "Pixel-centred mine light multiplies the scene")
	var grounded := true
	for chest in raid.chests:
		if chest.spr.visible:
			var wall := raid.tile_world.world_to_tile(chest.pos - Vector2(0,1))
			if chest.cat == "boss_room":
				check(not raid.tile_world.is_solid(wall.x,wall.y),"Vault floor is clear above the sealed slab")
			grounded = grounded and chest.pos.y == raid.tile_world.prop_floor_y(chest.pos) and chest.spr.z_index < 0
	check(grounded, "Exposed containers rest on a floor behind solid foreground tiles")
	for barrel in raid._barrels:
		check(barrel.position.y == raid.tile_world.prop_floor_y(barrel.position) and barrel._spr.z_index < 0, "Barrel rests on the terrain")
	var cave := raid.tile_world
	var cell := Vector2i(20,46)
	cave.update_terraria_lighting(cell,cell,Color(1.05,0.82,0.42),raid.SURFACE_Y)
	var held_light := cave.get_tile_light_rgb(cell.x,cell.y)
	cave.update_terraria_lighting(cell,cell+Vector2i(48,0),Color(1.05,0.82,0.42),raid.SURFACE_Y)
	check(held_light.r > 0.99 and cave.get_tile_light_rgb(cell.x,cell.y).r < 0.8, "The old location darkens when the torch moves")
	var probe := RandomNumberGenerator.new()
	var seeds := {}
	for s in 10000:
		probe.seed = s
		seeds[raid._mob_drop(probe.randi_range(0,99999),1)] = s
		if seeds.has(1) and seeds.has(0): break
	for kind in ["bat","slime","goblin_bomber","cave_spider","skeleton","mimic","spore_bomber","sniper_skeleton","shadow_assassin","abyss_shieldbearer","crimson_warlock","lava_golem"]:
		var n := raid.chests.size()
		raid._kill_rng.seed = seeds[0]
		raid._on_enemy_killed(kind,raid.player.position)
		check(raid.chests.size() == n,kind+" creates no empty bag on a missed roll")
		raid._kill_rng.seed = seeds[1]
		var enemy := CaveEnemy.spawn(raid.entity_layer,raid.tile_world,raid.player.position,kind)
		enemy.is_split_child = true
		enemy.hp = 0
		enemy._die()
		if kind=="spore_bomber":
			check(enemy._rupturing and raid.chests.size()==n,"A bursting sac cannot drop a second bag before the flash ends")
			enemy._physics_process(EnemyAttackPattern.RUPTURE_TIME+.01)
		var bag: Dictionary = raid.chests.back()
		check(raid.chests.size() == n+1 and bag.cat=="corpse" and not bag.container.items.is_empty(),kind+" one bag")
		check(bag.container.items.all(func(it): return not it.searched and it.raid_count==it.count),kind+" hidden provenance")
	check(not raid.entity_layer.get_children().any(func(n): return n is WorldDrop),"No loose drops")
	var box := GridInventory.new(6,4)
	box.stock_loot("ore_bloodstone")
	box.stock_loot(RED)
	raid._spawn_loot_bag(raid.player.position,box,"首领遗匣")
	var cache: Dictionary = raid.chests.back()
	raid._open_container(cache)
	var modal := raid.loot_modal
	var red: ItemInstance = box.items[1]
	modal._on_take_all_revealed()
	check(box.items.size()==2 and not modal.treasure_card.visible,"No bulk pickup before searching")
	modal._process(modal._search_dur+0.01)
	check(box.items[0].searched and modal._box_view._reveal_uid==box.items[0].uid and not red.searched,"Gold flashes at appraisal only")
	modal.close_modal()
	raid._open_container(cache)
	check(modal._searching_inst == red and not modal.treasure_card.visible,"Resume at unknown item")
	modal._process(modal._search_dur+0.01)
	check(red.treasure_revealed and modal.treasure_card.visible and box.items.has(red),"Discovery precedes transfer")
	modal.close_modal()
	raid._open_container(cache)
	check(not modal.treasure_card.visible,"No duplicate reveal")
	GameState.backpack.clear()
	modal._on_take_all_revealed()
	check(box.items.is_empty() and cache.spr.frame_coords.x==2 and GameState.backpack.get_by_uid(red.uid) != null,"Take all keeps identity and empties cache")
	modal.close_modal()
	raid.free()
	var rig := CharacterRig.new()
	add_child(rig)
	GameState.equip_slots.helmet = ItemInstance.create("helm_t6_crimson")
	GameState.equip_slots.armor = ItemInstance.create("arm_t6_sovereign")
	GameState.equip_slots.legs = ItemInstance.create("legs_t1_cloth")
	rig.update_rig(0.02,CharacterRig.AnimState.RUN,-1,PI,false,false)
	check(rig._detail.helm == "helm_t6_crimson" and rig._detail._tails.visible,"Moving plate and visor")
	GameState.equip_slots.helmet = null
	GameState.equip_slots.armor = null
	rig.update_rig(0.02,CharacterRig.AnimState.IDLE,1,0,false,false)
	check(rig._detail.helm.is_empty() and not rig._detail._tails.visible,"No stale parts on unequip")
	var poses := {}
	var cycle := CharacterRig.STRIDE_PIXELS
	for step in 24:
		rig.update_rig(1.0 / 60,CharacterRig.AnimState.RUN,1,0,false,false,cycle/24)
		poses[snappedf(rig._gait.phase,0.001)] = true
	check(poses.size() == 24 and rig._gait.visible and not rig._layers[CharacterRig.Part.LEGS].visible, "Distance drives one continuous gait without duplicate legs")
	var before := rig._stride
	rig.update_rig(0.2,CharacterRig.AnimState.IDLE,1,0,false,false,0)
	check(rig._stride == before and not rig._gait.visible and rig._detail.stand.visible and rig._detail.stand.frame == 7 and not rig._layers[CharacterRig.Part.LEGS].visible, "Stopping plants the boots without resetting the step")
	rig.update_rig(1.0/60, CharacterRig.AnimState.RUN, -1, PI, false, false, 3.0)
	check(is_equal_approx(rig._stride, fposmod(before - 0.25,4.0)), "Backpedalling reverses the gait")
	check(not rig._detail.stand.visible and rig._gait.visible, "Reversing shows one moving pair")
	GameState.equip_slots.legs = null
	rig.update_rig(.2,CharacterRig.AnimState.IDLE,1,0,false,false,0)
	check(not rig._detail.stand.visible and not rig._gait.visible and rig._layers[CharacterRig.Part.LEGS].visible, "Bare legs return when cloth boots are removed")
	print("FIELD ART | %d checks | %d failures" % [checks,failures])
	SaveSystem.delete_save()
	AudioManager.quit_game(0 if failures == 0 else 1)
