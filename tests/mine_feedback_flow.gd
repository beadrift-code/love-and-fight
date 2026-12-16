extends "res://tests/expedition_flow.gd"
## Drive the live mine at 60 Hz. Only the final estate handoff is intercepted.
class TestMine extends AbyssRaidScene:
	var boarded := ""
	func trigger_extraction_success(exit_name: String) -> void:
		boarded = exit_name
		raid_finished = true


func _frames(count: int) -> void:
	for i in count: await get_tree().physics_frame


func _walk(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_A
	event.pressed = down
	event.window_id = get_window().get_window_id()
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _run() -> void:
	SaveSystem.save_path = "user://feedback_%d.json" % OS.get_process_id()
	AudioManager.muted = DisplayServer.get_name() == "headless"
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.gold = 6500
	GameState.prepare_night_raid(EXPEDITION_SEED,"crypt")
	GameState.equip_slots.primary = ItemInstance.create("wpn_mlock_t2_iron")
	GameState.equip_slots.secondary = ItemInstance.create("wpn_sword_t3_bastard")
	GameState.primary_mag = {"ammo_id":"ammo_lead","count":0}
	GameState.secondary_mag = {"ammo_id":"","count":0}
	GameState.rig_inv.clear()
	GameState.rig_inv.add_item_auto("ammo_lead",16)
	var raid := TestMine.new()
	add_child(raid)
	for mob in get_tree().get_nodes_in_group("enemy"): mob.free()
	var player := raid.player
	var meter := raid.hud.exit_meter
	var cart: Dictionary = raid.extractions.filter(func(e): return e.id == "ext_rail")[0]
	# Start just beyond interaction range so the shorter counter step ends near x = -34.
	player.position = cart.pos + Vector2(-49,-1)
	player.set_hotbar_slot(0)
	raid.cam.position_smoothing_enabled = false
	raid.cam.reset_smoothing()
	raid.cam.force_update_scroll()
	await _frames(40)
	await _check_gauges(raid.hud)
	_tap_key(KEY_R)
	_check(player.reload_timer > 0,"R starts a live reload")
	await _frames(roundi(player.reload_total * 60 * 0.52))
	_check(player.perfect_reload_ready(),"The gold input cue is active in the same interval as the game")
	await _capture("01-timing.png",0)
	_tap_key(KEY_R)
	_check(player._active_reload_buff,"A tap on the visible gold band prepares the bonus")
	await _frames(42)
	var foe := CaveEnemy.spawn(raid.entity_layer,raid.tile_world,player.position+Vector2(52,0),"abyss_shieldbearer",2)
	_check(player.rig.z_index - 1 > raid.entity_layer.z_index + foe._spr.z_index,"At contact the hunter and rear hand remain above ordinary enemy art")
	foe.armor_dur = 1
	foe._spr.flip_h = true
	seed(88532)
	player._attack_with_weapon(foe.global_position-Vector2(0,16))
	await _frames(13)
	_check(foe.vulnerable_t > 0 and player._swap_combo_t > 0 and not player._active_reload_buff,"A real hit breaks armor and opens the follow-up")
	_check(player.swap_followup_ready() and foe.opening_fraction()>0 and foe.opening_fraction()<=1,"Both clocks are live")
	var stamina := GameState.stamina
	GameState.stamina = 0
	_check(not player.swap_followup_ready(),"Cannot offer a follow-up without stamina")
	GameState.stamina = stamina
	await _capture("02-opening.png",0)
	await _frames(7)
	player.facing = 1
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_RIGHT
	event.pressed = true
	get_viewport().push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event,true)
	await _frames(8)
	_check(GameState.equipped_weapon=="wpn_sword_t3_bastard" and (not is_instance_valid(foe) or foe.vulnerable_t<=0),"D-pad follow-up consumes the opening")
	await _capture("03-counter.png",0)
	await _frames(34)
	if is_instance_valid(foe): foe.free()
	var gold := GameState.gold
	_tap_key(KEY_E)
	await _frames(48)
	_check(cart.active and cart.progress > 0,"Start the same cart with the game input")
	_check(meter.visible and meter.phase == HudBar.ExitMeter.Phase.BOARDING and not raid.hud._prompt_lbl.visible,"Only the compact meter is shown during boarding")
	var readout := raid.hud.combat_readout
	readout.teach(&"parry")
	_check(readout._hint == &"" and readout._hints.is_empty() and not GameState.known_combat_marks.has(&"parry"),"Boarding clears queued lessons without marking them as read")
	await _capture("04-boarding.png",0)
	var banked: float = cart.progress
	player.take_ballistic_damage(24,5,5,Vector2(500,-86),"盾卫")
	await _frames(13)
	_check(cart.active and cart.progress>banked,"Damage inside the signal does not stop boarding")
	_check(meter.phase == HudBar.ExitMeter.Phase.BOARDING and is_equal_approx(meter.fraction,cart.progress/cart.duration),"The meter advances after a hit")
	await _capture("05-hit.png",0)
	await _frames(20)
	banked = cart.progress
	await _frames(3)
	_check(player.position.x - cart.pos.x > 72 and cart.active and is_equal_approx(cart.progress,banked) and GameState.gold==gold,"Out of range freezes the cart and defers payment")
	_check(meter.phase == HudBar.ExitMeter.Phase.RETURNING and meter._bearing.direction.x<0 and is_equal_approx(meter.remaining,cart.hit_recovery_left),"Arrow points to the cart with the actual remaining grace time")
	await _capture("06-return.png",0)
	_walk(true)
	for step in 50:
		if player.position.x <= cart.pos.x + 42: break
		await get_tree().physics_frame
	_walk(false)
	await _frames(8)
	_check(cart.active and cart.progress > banked,"The exit resumes from the stored value")
	_check(meter.phase == HudBar.ExitMeter.Phase.BOARDING and not meter._bearing.visible and is_equal_approx(meter.remaining,cart.duration-cart.progress),"Back inside uses the boarding clock")
	await _capture("07-resume.png",0)
	await _frames(78)
	_check(raid.boarded==cart.name and GameState.gold==gold-cart.fare,"A completed boarding charges only once")
	_check(not meter.visible,"Handoff removes the meter")
	readout.teach(&"parry")
	_check(readout._hints.has(&"parry"),"Unread hints can trigger again after boarding")
	_invalid_swap(raid)
	_hotbar_and_timing(raid)
	raid.free()
	SaveSystem.delete_save()
	print("MINE FEEDBACK | %d checks | %d failures" % [_checks,_failures])
	AudioManager.quit_game(int(_failures>0))


func _check_gauges(hud: HudBar) -> void:
	var hp: Rect2 = hud._hp_bar.get_parent().get_global_rect()
	var travel: Rect2 = hud._time_lbl.get_parent().get_global_rect()
	var stamina := GameState.stamina
	var clock := hud.raid_time_left
	_check(hud._stam_bar.is_visible_in_tree() and hud._roll_step > 0,"Full stamina keeps a roll scale in the mine")
	_check(hud._loaded==0 and hud._ammo_track.is_visible_in_tree() and hud._ammo_icon.texture!=null,"Empty magazine shows its own ammunition")
	GameState.stamina = 1
	GameState.feather_buff_time = 1
	await _frames(3)
	_check(hud._hp_bar.get_parent().get_global_rect()==hp and hud._time_lbl.get_parent().get_global_rect()==travel,"Spending stamina and adding a condition leave health and travel in place")
	_check(hud._condition_row.visible and hud._condition_row.get_global_rect().position.y>=hud._ammo_track.get_global_rect().end.y,"Condition badges occupy their own row")
	for seconds: int in [91,90,31,30]:
		hud.raid_time_left = seconds
		hud._update_dynamic_labels()
		_check(hud._danger==(2 if seconds<=30 else (1 if seconds<=90 else 0)),"Clock warning at %s seconds" % seconds)
	hud.raid_time_left = clock
	GameState.stamina = stamina
	GameState.feather_buff_time = 0
	hud._update_dynamic_labels()


func _invalid_swap(raid: TestMine) -> void:
	var player := raid.player
	var spare := ItemInstance.create("wpn_mlock_t2_iron")
	spare.affixes = [{"id":"switch","value":20}]
	GameState.equip_slots.secondary = spare
	GameState.secondary_mag = {"ammo_id":"ammo_arrow","count":4}
	var stamina := GameState.stamina
	player.notify_landed_hit("melee")
	_check(not player.swap_followup_ready(),"Incompatible ammunition cannot light up the action")
	GameState.secondary_mag = {"ammo_id":"ammo_lead","count":1}
	_check(player.swap_followup_ready(),"A valid spare can follow up")
	player.med_timer = 0.1
	_check(not player.swap_followup_ready(),"Healing locks the follow-up")
	player.med_timer = 0
	GameState.secondary_mag.count = 0
	_check(not player.swap_followup_ready(),"Empty spare has no action cue")
	player.trigger_weapon_swap()
	_check(GameState.equip_slots.primary == spare and raid.hud.combat_readout._trait_id != "switch" and GameState.stamina == stamina,
		"Plain swap to an empty spare consumes nothing and cannot trigger the switch affix")


func _hotbar_and_timing(raid: TestMine) -> void:
	var player := raid.player
	player.reload_total = 1.0
	player._reload_jammed = false
	for remaining: float in [0.581,0.58,0.30,0.299]:
		player.reload_timer = remaining
		_check(player.perfect_reload_ready() == (remaining in [0.58,0.30]),"Both ends of the timing band are inclusive at %s" % remaining)
	player.reload_timer = 0.5
	player._reload_jammed = true
	_check(not player.perfect_reload_ready(),"A jam hides the input even inside the gold band")
	var icon := raid.hud._slot_icons[0]
	for id: String in ItemDB.get_items_by_cat("weapon"):
		raid.hud._set_weapon_icon(id)
		if icon.texture == null:
			_check(false,"Missing shortcut art " + id)
			continue
		var dims := icon.texture.get_size()
		var fitted := dims * minf(icon.size.x / dims.x,icon.size.y / dims.y)
		var bounds := icon.get_transform() * Rect2((icon.size-fitted)*0.5,fitted)
		var safe := Rect2(2,3,26,26)
		_check(icon.texture.resource_path == "res://assets/sprites/items/gallery/%s.png" % id,"Shortcut uses its equipment gallery plate " + id)
		_check(safe.encloses(bounds),"Shortcut must fit under the stripe " + id)
	raid.hud._set_weapon_icon("")
	_check(icon.texture == null,"Unequipping clears the last weapon image")
