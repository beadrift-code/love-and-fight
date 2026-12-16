extends Node
## Real catalogue, transfers, paper doll, controls and hit callbacks. Set LAF_ARMOR_VIEW to capture a visual pass.
var checks := 0
var failures := 0
var output := OS.get_environment("LAF_ARMOR_VIEW")

func verify(test: bool, label: String) -> void:
	checks += 1
	if not test:
		push_error(label)
		failures += 1


func _ready() -> void:
	await get_tree().process_frame
	SaveSystem.save_path = "user://armor_fixture_%d.json" % OS.get_process_id()
	AudioManager.muted = true
	GameState.reset_new_game()
	GameState.dismiss_guide()
	GameState.prologue_seen = true
	for slot in GameState.equip_slots: GameState.equip_slots[slot] = null
	_gallery_and_manor()
	_catalogue()
	_effects()
	await _interface()
	SaveSystem.delete_save()
	print("ARMOR FLOW | %d checks | %d failures" % [checks,failures])
	AudioManager.quit_game(1 if failures else 0)


func _gallery_and_manor() -> void:
	const Hall := preload("res://scripts/world/manor_stage.gd")
	var bounds := Rect2(Vector2.ZERO,InventorySkin.THUMBNAILS.get_size())
	var used := {}
	for id: String in InventorySkin.GALLERY.data:
		var icon := InventorySkin.item_icon(id) as AtlasTexture
		var plate := InventorySkin.item_preview(id)
		verify(icon != null and icon.region.has_area() and bounds.encloses(icon.region) and not used.has(icon.region.position),"Unique atlas cell "+id)
		if icon!=null: used[icon.region.position]=true
		verify(plate != null and plate.resource_path == InventorySkin.PLATES+id+".png" and plate.get_size().length_squared()>icon.get_size().length_squared(),"Fitted inspection plate "+id)
		verify(InventorySkin.equipment_picture(id,Vector2(26,26))==icon and InventorySkin.equipment_picture(id,Vector2(120,100))==plate,"Art by size "+id)
	var source: Image = Hall.GUESTS.get_image()
	for row in Hall.PEOPLE.size()-1:
		for view in 5:
			var keys := {}
			for phase in range(1,5):
				var cell := source.get_region(Rect2i(Vector2i(view*6+phase,row)*Vector2i(Hall.CEL),Vector2i(Hall.CEL)))
				if not cell.is_invisible(): keys[hash(cell.get_data())]=true
			verify(keys.size()==4,"Four walk keys for %s in view %d"%[Hall.PEOPLE[row+1],view])
	var old := GameState.equip_slots.duplicate()
	var pages := {"helmet":Hall.HEADS,"armor":Hall.BODIES,"legs":Hall.BOOTS,"bag":Hall.PACKS,"rig":Hall.PACKS}
	for slot: String in pages:
		var sheet: Image = pages[slot].get_image()
		var occupied := {}
		for id: String in ItemDB.get_items_by_cat(slot):
			GameState.equip_slots[slot]=ItemInstance.create(id)
			var index := Hall._outfit_row(slot)
			var row := index if slot not in ["bag","rig"] else index+(5 if slot=="rig" else -1)
			var count := 3 if slot=="rig" else sheet.get_width()/64
			var complete := index>0 and not occupied.has(row) and (row+1)*60<=sheet.get_height()
			for col in count:
				complete=complete and not sheet.get_region(Rect2i(64*col,60*row,64,60)).is_invisible()
			verify(complete,"Manor layer, every view and chair pose "+id)
			occupied[row]=true
	GameState.equip_slots.merge(old,true)


func _catalogue() -> void:
	var kit := CharacterRig.new()
	add_child(kit)
	var ids := ItemDB.get_shop_items("smith","armor")
	verify(ids.size()==102,"Full stock")
	var art := {}
	var combinations := {}
	var legacy := 0
	for tier in range(1,7):
		var pool := ItemDB.get_armors_by_tier(tier,tier)
		var features := {}
		verify(pool.size()==17,"Seventeen armor drops at grade "+str(tier))
		for id in pool:
			var d := ItemDB.get_item(id)
			verify(ids.has(id) and d.req_rep==ceili(tier/2.0),"Merchant source "+id)
			var part := ItemInstance.create(id)
			var slot := GameState.slot_for_item_def(id)
			verify(slot==d.cat and part.get_max_durability()>0,"Wearable "+id)
			GameState.equip_slots[slot] = part
			kit._update_equipment()
			var layer: int = {"helmet":CharacterRig.Part.HELMET,"armor":CharacterRig.Part.PLATE,"legs":CharacterRig.Part.GAITERS}[slot]
			var sprite: Sprite2D = kit._layers[layer]
			if d.has("guild_row"):
				verify(sprite.visible and sprite.texture.resource_path.ends_with("guild_"+slot+".png") and sprite.frame_coords.y==int(d.guild_row),"Wardrobe "+id)
				kit._set_pose(CharacterRig.Pose.SINK)
				verify(sprite.frame_coords.x==26 and sprite.frame_coords.y==int(d.guild_row),"Action pose "+id)
				kit._set_pose(0)
				if slot=="armor": verify(kit._sleeve.frame==int(d.guild_row),"Sleeve "+id)
				if slot=="legs": verify(kit._gait.dyes==d.dyes and kit._gait.plated==(d.cut=="heavy"),"Walking gait "+id)
			else:
				legacy += 1
				var old := part.to_dict()
				old.erase("armor_capacity")
				old.affixes = [{"id":"reinforce","value":4}]
				old.durability = roundf(float(d.legacy_durability)*1.04)/2.0
				var restored := ItemInstance.from_dict(old)
				verify(is_equal_approx(restored.durability,restored.get_max_durability()*.5),"Old condition "+id)
				old.durability=0
				verify(ItemInstance.from_dict(old).durability==0.0,"Broken save "+id)
			part.insured = true
			part.durability *= .43
			var copy := ItemInstance.from_dict(JSON.parse_string(JSON.stringify(part.to_dict())))
			verify(copy.uid==part.uid and copy.insured and copy.def_id==id and is_equal_approx(copy.durability,part.durability),"Save/load "+id)
			var icon := InventorySkin.item_icon(id)
			var preview := InventorySkin.item_preview(id)
			verify(icon!=null and preview!=null and icon!=preview and preview.get_width()>=100 and not art.has(preview.resource_path),"Independent catalogue artwork "+id)
			art[preview.resource_path] = true
			if slot=="armor":
				features[d.trait]=true
				combinations[d.cut+"."+d.trait] = true
		verify(features.size()==7,"Seven choices "+str(tier))
	verify(combinations.size()==21 and legacy==36,"All seven crests cover all three structures, all legacy IDs")
	# Each live outfit must drive its own layers and only one pair of arms.
	for id: String in ids:
		var slot: String = ItemDB.get_item(id).cat
		GameState.equip_slots[slot] = ItemInstance.create(id)
		for side in [1,-1]:
			kit.update_rig(.1,CharacterRig.AnimState.RUN,side,0.0 if side==1 else PI,false,false,side*5)
			var part: int = {"helmet":CharacterRig.Part.HELMET,"armor":CharacterRig.Part.PLATE,"legs":CharacterRig.Part.GAITERS}[slot]
			verify(kit._motion.is_visible_in_tree() and kit._body_art.is_visible_in_tree() and not kit._sleeve.visible
					and kit._body_art.transform.x.x==side and kit._layers[part].get_meta("fabric_id")==id,"Single live outfit "+id)
	kit.free()
	# Explicit outfits use the layered renderer. Keep every joint check on it.
	var layered := CharacterRig.new()
	layered.outfit = GameState.equip_slots
	add_child(layered)
	_wear_motion(layered, ids)
	layered.free()


func _wear_motion(kit: CharacterRig, ids: Array) -> void:
	# Only the atlas bank changes across the two catalogues. The wearable
	# joints must keep their identity through every pose, stride and reversal.
	var helmet_atlases := {}
	var unique_rows := {"helmet":{}, "armor":{}, "legs":{}}
	var slots := {"helmet":CharacterRig.Part.HELMET, "armor":CharacterRig.Part.PLATE, "legs":CharacterRig.Part.GAITERS}
	for id: String in ids:
		var def := ItemDB.get_item(id)
		var slot: String = def.cat
		var item := ItemInstance.create(id)
		GameState.equip_slots[slot] = item
		var layer: Sprite2D = kit._layers[slots[slot]]
		kit.update_equipment_preview(0.2)
		var bank := int(def.get("guild_row",def.get("wear_row",-1)))
		var joint := bank + 12 if def.has("guild_row") else bank
		if slot == "helmet":
			var open_face := id not in kit._detail.CLOSED
			verify(layer.get_index() > kit._detail.get_index() and kit._detail.face.visible == open_face, "Visor over portrait "+id)
			# The neutral gaze sits five texels forward and ten above the shoulder.
			# Check the painted aperture as well as the attachment transform.
			if open_face:
				if not helmet_atlases.has(layer.texture):
					helmet_atlases[layer.texture] = layer.texture.get_image()
				var pixels: Image = helmet_atlases[layer.texture]
				var cell := Vector2i(layer.texture.get_size()) / Vector2i(layer.hframes, layer.vframes)
				var clear := true
				for pose in CharacterRig.SHOULDERS.size():
					var pivot := Vector2i(pose * cell.x + cell.x / 2, (layer.frame_coords.y + 1) * cell.y)
					var eye := pivot + Vector2i(CharacterRig.SHOULDERS[pose]) + Vector2i(5, -10)
					clear = clear and pixels.get_pixelv(eye).a == 0.0
				verify(clear, "Eye unobstructed in every pose "+id)
		var shown := layer
		if id in ["legs_t1_cloth","legs_t1_leather"]:
			shown = kit._detail.stand
			verify(not layer.visible and shown.frame == (7 if id=="legs_t1_cloth" else 15), "Tailored standing boots "+id)
		var tag := "%s/%d" % [shown.texture.resource_path,shown.frame]
		verify(shown.is_visible_in_tree() and bank == layer.frame_coords.y and not unique_rows[slot].has(tag),"Distinct outfit "+id)
		unique_rows[slot][tag] = true
		var registered := true
		for pose in CharacterRig.Pose.size():
			kit._dress_pose(pose,false,0.0)
			registered = registered and layer.frame_coords == Vector2i(pose,bank)
			if id in CharacterRig.HEADLAMP_HELMETS:
				var lens := kit._body_art.to_local(kit.get_lamp_origin(false))
				registered = registered and lens.is_equal_approx(kit._shoulder + Vector2(8.5,-15.5))
		verify(registered,"Every pose keeps its row and anchors "+id)
		for side in [1,-1]:
			kit.update_rig(0.1,CharacterRig.AnimState.RUN,side,0.0 if side==1 else PI,false,false,side*5)
			if slot=="armor":
				var aligned := kit._detail._pauldron.frame_coords == Vector2i(joint,0) and kit._detail.position==kit._shoulder
				aligned = aligned and kit._motion.visible and not kit._sleeve.visible and kit._motion.row==bank
				for sprite in [kit._sleeve,kit._upper_sleeve,kit._hook_sleeve]:
					aligned = aligned and sprite.frame==bank and sprite.texture==kit._motion.sleeve
				verify(aligned and kit._detail._tails.frame_coords.y == joint, "Independent shoulder and sleeves "+id)
			elif slot=="legs":
				verify(kit._gait.visible and kit._gait.boot_row==joint and not layer.visible,"Running boots "+id)
			else:
				verify(kit._detail.helm==id and kit.facing==side and layer.visible,"Facing and head "+id)
	for slot in slots:
		verify(unique_rows[slot].size()==(42 if slot=="armor" else 30),"Atlas coverage "+slot)
	GameState.equip_slots.armor = ItemInstance.create("arm_guild_abyss")
	kit.update_rig(0.16,CharacterRig.AnimState.RUN,1,0.3,false,false,7)
	verify(kit._detail._pendant.visible and kit._detail._pendant.rotation>0.0,"Belt lamp follows movement")
	GameState.equip_slots.armor = ItemInstance.create("arm_guild_wine")
	kit.update_rig(0.1,CharacterRig.AnimState.RUN,1,0.3,false,false,7)
	verify(kit._detail._tails.frame_coords.x>0 and not kit._detail._pendant.visible,"Silk lifts without the previous lamp")
	for slot in slots: GameState.equip_slots[slot] = null
	kit.update_rig(0.1,CharacterRig.AnimState.RUN,1,0.3,false,false,7)
	verify(kit._detail.vest.visible and kit._detail.hair.visible and kit._detail.face.visible and not kit._mantle.visible, "No hat or coat replaces the missing gear")
	GameState.equip_slots.helmet = ItemInstance.create("helm_guild_rag")
	kit.update_rig(.1,CharacterRig.AnimState.IDLE,1,0.,false,false,0.)
	verify(kit._detail.mask.visible and kit._detail.face.visible and not kit._detail.hair.visible,"Bandanna covers lower face")
	GameState.equip_slots.helmet = ItemInstance.create("helm_guild_deep")
	kit.update_rig(.1,CharacterRig.AnimState.IDLE,1,0.,false,false,0.)
	verify(not kit._detail.face.visible and not kit._detail.mask.visible,"Face stays inside closed visor")
	GameState.equip_slots.helmet = null
	kit.update_rig(.1,CharacterRig.AnimState.RUN,1,0.,false,false,5.)
	verify(not kit._detail._pauldron.visible and not kit._detail._tails.visible and not kit._sleeve.visible and kit._gait.boot_row==-1 and kit._gait.sleeve==null,"Undress mid-stride")


func _effects() -> void:
	for slot in GameState.ARMOR_SHARE: GameState.equip_slots[slot] = null
	GameState.active_partner_id = ""
	GameState.secondary_partner_id = ""
	var fragile := ItemInstance.create("arm_guild_rat")
	var target := ItemInstance.create("pot_heal")
	var base := ItemDB.calc_search_duration(target)
	var mining := GameState.get_mine_speed_mult()
	GameState.equip_slots.armor = fragile
	var mods := GameState.get_accessory_modifiers()
	verify(mods.roll_cd_mult<1 and mods.noise_mult<1 and mods.knock_mult>1,"Stealth and light are independent")
	GameState.equip_slots.armor = ItemInstance.create("arm_guild_clock")
	verify(is_equal_approx(GameState.get_mine_speed_mult(),mining*1.12),"Workshop mining")
	GameState.equip_slots.armor = ItemInstance.create("arm_guild_sapper")
	verify(is_equal_approx(ItemDB.calc_search_duration(target),base*.82),"Explorer search")
	GameState.equip_slots.helmet = ItemInstance.create("helm_guild_deep")
	var pair := GameState.armor_profile()
	verify(pair.count==2 and pair.crest=="explorer" and pair.carry==4 and pair.knock==.5 and pair.wear==.95,"Heavy plus explore plus two pieces")
	var original := GameState.equip_slots.armor as ItemInstance
	var before := GameState.armor_profile("armor",ItemDB.get_item("arm_guild_wine"))
	verify(before.carry==0 and before.count==1 and GameState.equip_slots.armor==original,"Preview never swaps the real chest")
	GameState.equip_slots.legs = ItemInstance.create("legs_guild_star")
	var full := GameState.armor_profile()
	verify(full.count==3 and is_equal_approx(full.speed, .01),"Three pieces count the boot speed and heavy penalty")
	original.durability = 0
	verify(GameState.armor_trait()=="" and GameState.armor_profile().count==2 and GameState.armor_profile().carry==0,"Two pieces without the active chest")
	var actor := PlayerSide.new()
	add_child(actor)
	actor.set_physics_process(false)
	var plate := ItemInstance.create("arm_crimson_aegis")
	GameState.equip_slots.armor = plate
	GameState.hp=40
	actor.on_dealt_damage_to_enemy(100)
	verify(GameState.hp==43 and actor.has_node("ArmorCue_blood"),"Blood returns actual health")
	var med := "pot_heal"
	GameState.backpack.clear()
	GameState.backpack.add_item_auto(med,2)
	var amount := roundi(float(ItemDB.get_item(med).heal)*.85)
	verify(actor.try_drink_potion(med) and actor.med_timer>0 and GameState.hp==43,"Quick healing requires channel")
	verify(not actor.try_drink_potion(med) and GameState.backpack.count_def(med)==2,"No repeated consumption during treatment")
	actor.med_timer=0
	actor._complete_med_channel()
	verify(GameState.hp==43+amount and GameState.backpack.count_def(med)==1,"Blood reduces quick healing")
	GameState.hp = 43
	actor.med_item_id=med
	actor._complete_med_channel()
	verify(GameState.hp==43+amount,"Blood reduces channelled healing")
	plate.durability = 1.0
	actor.take_ballistic_damage(10,40,6,Vector2(80,0))
	verify(plate.durability==0 and actor.has_node("ArmorCue_heavy") and actor.has_node("ArmorCue_armor"),"Metal and shatter cues")
	GameState.equip_slots.armor=ItemInstance.create("arm_guild_choir")
	actor._invuln_timer=0
	actor.take_ballistic_damage(10,10,5,Vector2.ZERO,"测试",null,PlayerSide.Impact.CRUSH)
	verify(actor.has_node("ArmorCue_holy") and GameState.fracture_time==0,"Holy hit prevents fracture")
	actor.free()


func shot(file: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	verify(get_viewport().get_texture().get_image().save_png(output.path_join(file+".png"))==OK,file)


func _interface() -> void:
	GameState.reset_new_game()
	GameState.dismiss_guide()
	GameState.prologue_seen=true
	GameState.gold=5300
	GameState.add_merchant_spent("smith",2000)
	GameState.equip_item_by_id("bag","bag_t6_void_pack")
	GameState.equip_item_by_id("helmet","helm_guild_deep")
	GameState.equip_item_by_id("armor","arm_guild_abyss")
	GameState.equip_item_by_id("legs","legs_guild_star")
	GameState.apply_armor_wear(29)
	GameState.hp=GameState.get_max_hp()
	GameState.backpack.clear()
	for id in ["arm_guild_night","arm_guild_fox","helm_guild_moth","helm_guild_clock","arm_guild_wine","legs_guild_saint","helm_guild_stag","legs_guild_rag","arm_t4_bloodcoat"]:
		GameState.backpack.add_item_auto(id,1)
	var estate: HomesteadScene = load("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	await get_tree().process_frame
	var shop := estate.shop_modal
	shop.open_shop("smith")
	shop._set_filter("armor")
	verify(shop._offers.size()==102,"All armor on shelf")
	shop._armor_filters[0].select(2)
	shop._armor_filters[1].select(3)
	shop._armor_filters[2].select(1)
	shop._set_filter("armor")
	verify(shop._offers.size()==2 and shop._offers.has("arm_guild_sapper") and shop._offers.has("arm_guild_abyss"),"Intersection of armor filters")
	shop._armor_filters[1].select(0)
	shop._armor_filters[2].select(0)
	shop._set_filter("armor")
	shop._select("arm_guild_fox")
	await shot("smith")
	shop._inspect_button.button_pressed = true
	shop._layout_inspection()
	await shot("details")
	shop.close_modal()
	var inv := estate.inv_modal
	inv.open_modal(false)
	await get_tree().process_frame
	var tip := inv._pointer
	tip.set_process(false)
	tip._tip_item = GameState.backpack.items[0]
	tip._tip_source = inv._bp_view
	tip._present(tip._tip_item,null)
	tip._card.show()
	await get_tree().process_frame
	tip._card.reset_size()
	tip._position_card(inv._bp_view.item_screen_center(tip._tip_item),inv._pack)
	await get_tree().process_frame
	verify(not tip._card.get_rect().intersects(inv._equipment.get_rect()) and get_viewport().get_visible_rect().encloses(tip._card.get_rect()),"Compare leaves the hunter visible")
	verify(inv._style.visible and inv._style.get_child_count()>=5,"Active resonance")
	await shot("loadout")
	inv.close_modal()
	estate.queue_free()
	await get_tree().process_frame
