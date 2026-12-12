extends Node
## Capture via --write-movie at 24fps. Only the opening checkpoint is staged.
var out := OS.get_environment("LAF_GUIDE_CAPTURE")


func _hold(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	if not out.is_empty():
		get_viewport().get_texture().get_image().save_png(out.path_join(label+".png"))


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	SaveSystem.save_path = "user://estate_showcase_%d.json" % OS.get_process_id()
	AudioManager.muted = false
	AudioManager.set_volumes(1.0,0.50,0.92,false)
	seed(524)
	FirstDay.start()
	GameState.day = 2
	GameState.prologue_seen = true
	GameState.gold = 450
	GameState.patron_seed = 104729
	FirstDay.advance("rescue")
	var station := GridInventory.new(4,3)
	FirstDay.stock_station(station)
	var core := station.items[0]
	core.searched = true
	station.transfer_to(core,GameState.safe_box)
	FirstDay.advance("auction")
	var home := preload("res://scenes/world/homestead.tscn").instantiate() as HomesteadScene
	add_child(home)
	home.cam.position_smoothing_enabled = false
	home.player.position = home.STREET.door_feet(home.STREET.AUCTION_DOOR,home.GROUND_Y)
	await _hold(1.25)
	await _shot("market")
	var hall := home.auction_modal
	hall.open_modal()
	await _hold(1.0)
	hall._activate()
	for i in 1300:
		if hall.phase == AuctionModal.Phase.DECIDE: break
		await get_tree().process_frame
	if hall.phase != AuctionModal.Phase.DECIDE:
		push_error("No winning bid")
		AudioManager.quit_game(1)
		return
	await _hold(1.1)
	await _shot("bid")
	hall._shill(0.25)
	await _shot("announce")
	await _hold(1.6)
	hall._activate()
	await _hold(0.15)
	await _shot("lift")
	await _hold(0.29)
	await _shot("sold")
	await _hold(2.9)
	hall._close_day_report()
	home.player.position = home.STREET.door_feet(home.STREET.GATEHOUSE_DOOR,home.GROUND_Y)
	await _hold(1.4)
	var shop := home.gatehouse_modal
	shop.open_modal()
	await _hold(0.6)
	shop._activate()
	await _hold(3.4)
	await _shot("listening")
	shop._toggle_lens()
	await _hold(0.5)
	shop._card.examine(shop._card._site(0))
	await _hold(1.4)
	await _shot("lens")
	shop._activate()
	await _hold(1.57)
	await _shot("unveiled")
	await _hold(3)
	shop.close_modal()
	home.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	SaveSystem.delete_save()
	AudioManager.quit_game(0 if FirstDay.stage()=="reveal" else 1)
