extends "res://tests/field_ui_rehearsal.gd"
## Only reads a copy of a previous season checkpoint. Never opens a user slot.
var film := OS.get_environment("LAF_DETAIL_FILM")=="1"

var _last_draw := -1

# A covered macOS window can stop drawing while fixed-rate simulation continues.
# Keep the capture and its frame_post_draw wait in sync, only in this review scene.
func _process(delta: float) -> void:
	if not recording or DisplayServer.get_name()=="headless": return
	if _last_draw==Engine.get_frames_drawn():
		RenderingServer.force_draw(false,delta)
	_last_draw=Engine.get_frames_drawn()


func pause_for(n: int) -> void:
	for frame in (n if film else 4): await get_tree().process_frame

func capture(id: String, span := 85) -> void:
	await pause_for(16)
	print("DETAIL ",id," ",Engine.get_process_frames())
	await snap(id+".png")
	await pause_for(span)

func press(button: Control) -> void:
	move_to(button)
	await pause_for(8)
	mouse(button,true)
	await pause_for(6)
	mouse(button,false)
	await pause_for(6)

func tap(code: Key) -> void:
	key(code,true)
	key(code,false)

func _ready() -> void:
	var source := OS.get_environment("LAF_DETAIL_PATH")
	SaveSystem.save_path="user://review_%d.json"%OS.get_process_id()
	var dest := ProjectSettings.globalize_path(SaveSystem.save_path)
	check(not source.is_empty() and DirAccess.copy_absolute(source,dest)==OK and SaveSystem.load_game(),"checkpoint copy")
	if failures>0: return finish()
	var lang := OS.get_environment("LAF_DETAIL_LANG")
	if not lang.is_empty(): Loc.set_language(lang,false)
	AudioManager.muted=false
	AudioManager.set_volumes(.94,.44,.95,false)
	var estate: HomesteadScene=preload("res://scenes/world/homestead.tscn").instantiate()
	add_child(estate)
	estate.cam.position_smoothing_enabled=false
	await hold(38)
	var inv=estate.inv_modal
	inv.open_modal(true)
	await hold(18)
	var slot: EquipmentSlot=inv._slot_widgets.primary
	slot.grab_focus()
	UiFeedback.navigating=true
	await hold(13)
	check(inv.visible and inv._pointer._card.visible,"equipped card")
	await capture("equipment")
	tap(KEY_F2)
	await capture("detail")
	check(inv._pointer._hero.is_visible_in_tree(),"Equipment inspection")
	tap(KEY_F2)
	inv._slot_widgets.armor.grab_focus()
	await hold(14)
	tap(KEY_F2)
	await capture("armor")
	check(inv._pointer._hero.is_visible_in_tree() and inv._pointer._tip_source == inv._slot_widgets.armor,"Armor inspection")
	move_to(slot)
	await hold(12)
	slot.grab_focus()
	tap(KEY_ENTER)
	await pause_for(12)
	move_to(inv._pack)
	await capture("sockets")
	inv.close_modal()
	await pause_for(16)
	var shop=estate.shop_modal
	shop.open_shop("smith")
	shop._set_filter("ranged")
	await pause_for(8)
	await capture("smith",68)
	await press(shop._tiles.values()[2])
	await capture("chosen")
	await press(shop._inspect_button)
	await capture("compare")
	check(shop._inspection.is_visible_in_tree(),"Shop inspection")
	await press(shop._filters.get_child(2))
	await capture("armor-shop")
	await press(shop._inspect_button)
	await capture("armor-compare")
	if not film:
		shop._set_section("service")
		await capture("service")
		shop._set_section("sell")
		await capture("sell")
	shop.close_modal()
	await pause_for(16)
	shop.open_shop("alchemy")
	shop._set_section("stock")
	await pause_for(12)
	await press(shop._tiles.pot_heal)
	await capture("potion")
	shop.close_modal()
	await pause_for(16)
	shop.open_shop("furniture")
	shop._set_section("stock")
	await pause_for(16)
	await press(shop._tiles.values()[2])
	await capture("furniture")
	shop.close_modal()
	estate.queue_free()
	await pause_for(3)
	GameState.prepare_night_raid(461406,"crypt")
	var raid: AbyssRaidScene=preload("res://scenes/world/abyss_raid.tscn").instantiate()
	add_child(raid)
	raid.cam.position_smoothing_enabled=false
	await pause_for(22)
	var player=raid.player
	var cart: Dictionary=raid.extractions.filter(func(e): return e.id=="ext_rail")[0]
	player.position=cart.pos+Vector2(-64,-1)
	player.set_hotbar_slot(0)
	raid.cam.reset_smoothing()
	raid.cam.force_update_scroll()
	await hold(26)
	await snap("mine.png")
	print("DETAIL encounter ",Engine.get_process_frames())
	var foe: CaveEnemy
	var range_to_mob := 225.0
	for mob in get_tree().get_nodes_in_group("enemy"):
		if mob is CaveEnemy and mob.global_position.distance_to(player.position)<range_to_mob:
			foe=mob
			range_to_mob=mob.global_position.distance_to(player.position)
	check(is_instance_valid(foe),"Nearby encounter")
	var started_loading := false
	for frame in 184:
		if frame in [1,32,94,130,170] and is_instance_valid(foe):
			player._attack_with_weapon(foe.global_position-Vector2(0,16))
		if frame==48:
			tap(KEY_R)
			started_loading=player.reload_timer>0
		if frame==85: await snap("reload.png")
		if frame>85 and player.perfect_reload_ready(): tap(KEY_R)
		if frame==159: await snap("duel.png")
		if frame==178: await snap("hit.png")
		await get_tree().process_frame
	check(started_loading and not raid.raid_finished and GameState.hp>0,"Live reload and encounter")
	if not film:
		GameState.poison_time=10
		GameState.bleeding_time=6
		GameState.stamina=11
		raid.raid_time_left=27
		await hold(3)
		await snap("condition.png")
	print("DETAIL end ",Engine.get_process_frames())
	raid.queue_free()
	await hold(15)
	finish()

func finish() -> void:
	SaveSystem.delete_save()
	print("DETAIL REVIEW | ",failures," failures")
	AudioManager.quit_game(int(failures>0))
