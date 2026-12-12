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
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	GameState.prepare_night_raid(1709)
	add_child(raid)
	for kind in ["bat","slime","goblin_bomber","cave_spider","skeleton","mimic","spore_bomber","sniper_skeleton","shadow_assassin","abyss_shieldbearer","crimson_warlock","lava_golem"]:
		var n := raid.chests.size()
		var enemy := CaveEnemy.spawn(raid.entity_layer,raid.tile_world,raid.player.position,kind)
		enemy.is_split_child = true
		enemy._die()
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
	rig.update_rig(0.02,CharacterRig.AnimState.RUN,-1,PI,false,false)
	check(rig._detail.helm == "helm_t6_crimson" and rig._detail._tails.visible,"Moving plate and visor")
	GameState.equip_slots.helmet = null
	GameState.equip_slots.armor = null
	rig.update_rig(0.02,CharacterRig.AnimState.IDLE,1,0,false,false)
	check(rig._detail.helm.is_empty() and not rig._detail._tails.visible,"No stale parts on unequip")
	print("FIELD ART | %d checks | %d failures" % [checks,failures])
	SaveSystem.delete_save()
	AudioManager.quit_game(0 if failures == 0 else 1)
