extends Node2D
## Fixed outfits on live rigs, then a staged search in the rescue gallery.
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const LABELS := ["灰鸦猎手","审判铁甲","封渊骑士"]
const SLOTS := ["helmet","armor","legs","bag","rig"]
const LOOKS := [
	["helm_leather","arm_hunter_coat","","",""],
	["helm_t4_inquisitor","arm_inquisitor_plate","legs_t4_plate","bag_darkmoon","rig_t4_commando"],
	["helm_t6_crimson","arm_t6_sovereign","legs_t6_crimson","bag_t6_void_pack","rig_t6_sovereign"]
]
var outfits := []
var dolls: Array[CharacterRig] = []
var out := OS.get_environment("LAF_DRESS")
var stage := true
var age := 0.0

func _draw() -> void:
	if not stage: return
	draw_rect(Rect2(0,0,640,360),Color("10111f"))
	for i in 3:
		var x := 109+i*211
		var color := Color(["cf7857","80b5dd","f26678"][i])
		draw_rect(Rect2(x-103,6,206,348),Color("191a29"))
		for j in 26:
			draw_circle(Vector2(x,175),145-j*4,Color(color,.006))
		draw_arc(Vector2(x,164),94,0,TAU,64,Color(color,.2))
		for y in [37,287]:
			draw_line(Vector2(x-64,y),Vector2(x+64,y),Color(color,.53))
			draw_circle(Vector2(x,y),3,color)
		draw_string(FONT,Vector2(x-94,320),LABELS[i],HORIZONTAL_ALIGNMENT_CENTER,188,16,Color("ffe6ba"))

func _process(delta: float) -> void:
	if not stage: return
	age += delta
	var st := CharacterRig.AnimState.RUN if age>1.7 and age<3.2 else CharacterRig.AnimState.IDLE
	var original := GameState.equip_slots.duplicate()
	for i in dolls.size():
		GameState.equip_slots.merge(outfits[i],true)
		var side := 1 if age<3.3 or age>4.75 else -1
		dolls[i].update_rig(delta,st,side,0.38 if side>0 else PI-0.38,false,false)
	GameState.equip_slots.merge(original,true)

func shot(label: String, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label+".png"))

func _ready() -> void:
	if DisplayServer.get_name()=="headless" or out.is_empty():
		get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.save_path = "user://wardrobe_%d.json" % OS.get_process_id()
	AudioManager.muted = false
	AudioManager.set_volumes(0.9,0.5,0.9,false)
	GameState.reset_new_game()
	for i in 3:
		var set_items := {}
		for j in SLOTS.size():
			var id: String = LOOKS[i][j]
			var item := ItemInstance.create(id) if id!="" else null
			if item: item.quality = [1,5,6][i]
			set_items[SLOTS[j]] = item
		outfits.append(set_items)
		var doll := CharacterRig.new()
		add_child(doll)
		doll.scale = Vector2.ONE*4.0
		doll.position = Vector2(109+i*211,262)
		dolls.append(doll)
	await shot("wardrobe",0.75)
	await shot("stride",1.50)
	await shot("mirror",1.68)
	await shot("idle",1.35)
	stage = false
	queue_redraw()
	for doll in dolls: doll.queue_free()
	seed(524)
	FirstDay.start()
	FirstDay.finish_dialogue("briefing")
	GameState.begin_deployment("shallow")
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	for actor in raid.entity_layer.get_children():
		if actor is CaveEnemy: actor.queue_free()
	raid.cam.position_smoothing_enabled = false
	raid.player.position = Vector2(103*16,12*16)
	raid.player.set_hotbar_slot(2)
	await shot("arrival",.6)
	var cache := GridInventory.new(6,4)
	cache.stock_loot("ore_bloodstone")
	cache.stock_loot("find_oldmoon_astrolabe")
	var red: ItemInstance = cache.items[1]
	raid._spawn_loot_bag(Vector2(102*16,12*16),cache,"首领遗匣")
	var chest: Dictionary = raid.chests.back()
	await shot("sealed",0.75)
	raid._open_container(chest)
	var modal := raid.loot_modal
	await shot("search",0.32)
	await shot("gold",maxf(0.1,modal._search_dur-modal._search_elapsed+0.18))
	await shot("reveal",maxf(0.1,modal._search_dur-modal._search_elapsed+0.36))
	var ok := red.treasure_revealed and modal.treasure_card.visible and cache.items.has(red)
	await shot("results",1.15)
	modal._on_take_all_revealed()
	await shot("taken",0.62)
	ok = ok and cache.items.is_empty() and GameState.backpack.get_by_uid(red.uid) != null
	modal.close_modal()
	await shot("empty",0.6)
	raid.queue_free()
	await get_tree().process_frame
	SaveSystem.delete_save()
	AudioManager.quit_game(0 if ok else 1)
