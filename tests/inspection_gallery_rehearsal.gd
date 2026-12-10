extends Node

var output := OS.get_environment("LAF_INSPECTION_FRAMES")


func snap(name: String) -> void:
	if output.is_empty(): return
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var image := get_viewport().get_texture().get_image()
	assert(image.save_png(output.path_join(name+".png"))==OK)


func _ready() -> void:
	AudioManager.muted = true
	GameState.prologue_seen = true
	var ids := ItemDB.get_items_by_cat("loot")
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/pixel_art/masters/inspection/catalogue.json"))
	var files := {}
	for entry: Dictionary in manifest:
		files[entry.id] = entry
	assert(ids.size()==450 and files.size()==450)
	for id: String in ids:
		var entry: Dictionary = files[id]
		assert(entry.status in ["generated","preserved"])
		var texture := InventorySkin.item_preview(id)
		assert(texture.resource_path=="res://assets/sprites/items/inspection/%s.png" % id)
		if entry.status=="generated": assert(maxi(texture.get_width(),texture.get_height())==512)
		assert(FileAccess.get_sha256(texture.resource_path)==str(entry.sha256))
	assert(InventorySkin._previews.size()<=32)
	var estate: HomesteadScene = preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	estate.workbench_modal.open_tab(2)
	for id in ["find_strap_keeper","find_rescue_diving_helm","find_exile_crown"]:
		estate.workbench_modal._museum_open(id)
		await snap(id)
	estate.workbench_modal.close_modal()
	GameState.day = 3
	GameState.stash.add_item_auto("find_exile_crown")
	estate.auction_modal.open_modal()
	for i in estate.auction_modal._lots.size():
		if estate.auction_modal._lots[i].def_id == "find_exile_crown":
			estate.auction_modal._select_lot(i)
			break
	await snap("auction_inspection")
	estate.auction_modal.close_modal()
	print("INSPECTION ART: 450 catalogue textures loaded, hashes match, cache bounded")
	get_tree().quit()
