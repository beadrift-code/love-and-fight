extends Node
## Phase-two practice fixture. After setup only the hunter is driven.
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveSystem.save_path = "user://duke_%d.json" % OS.get_process_id()
	AudioManager.muted = DisplayServer.get_name()=="headless"
	AudioManager.set_volumes(0.90,0.62,0.93,false)
	GameState.reset_new_game()
	GameState.prologue_seen = true
	GameState.dismiss_guide()
	GameState.day = RaidRoutes.BOSS_OPEN_DAY.boss_warden
	seed(45033)
	GameState.prepare_night_raid(460541,"abyss")
	GameState.equip_item_by_id("primary","wpn_sword_t6_sovereign",true)
	GameState.equip_item_by_id("armor","arm_inquisitor_plate",true)
	GameState.equip_item_by_id("helmet","helm_t4_inquisitor",true)
	GameState.equip_item_by_id("legs","legs_t4_plate",true)
	GameState.hp = GameState.get_max_hp()
	GameState.stamina = GameState.get_max_stamina()
	var raid := preload("res://scenes/world/abyss_raid.tscn").instantiate() as AbyssRaidScene
	add_child(raid)
	await get_tree().process_frame
	await raid._switch_boss_space(raid._boss_gates["mini_crimson_duke"])
	var stage := raid._arena
	var boss := stage.boss
	var p := raid.player
	p.position = stage.feet(26)
	p.set_hotbar_slot(0)
	raid.cam.reset_smoothing()
	boss._enter_arena_final_form()
	var form := boss.arena_form
	var state := ""
	var frame := 0
	for i in 1350:
		await get_tree().physics_frame
		if not is_instance_valid(boss) or boss.hp<=0:
			print("victory ",i)
			for j in 187: await get_tree().physics_frame
			break
		var tag := str(form.cycle,"/",form.beat,"/",form.move)
		if state!=tag:
			frame = 0
			state = tag
		var at: Vector2 = boss.melee_target(p.position)
		var gap := at-p.position
		var aim := InputEventMouseMotion.new()
		aim.position = get_viewport().get_canvas_transform()*at
		get_viewport().push_input(aim,true)
		var walk := 0
		var attack := false
		if form.beat == 1 and form.move == 2 and form.cycle == 0:
			if frame == 0: Input.action_press("jump")
			if frame == 9: p.toggle_grapple(at)
			if frame == 15: Input.action_release("jump")
		if form.beat == 2 and form.move == 2:
			attack = (frame < 12 or (frame>=15 and frame<=24)) and form.cycle==0
			if form.cycle>0:
				if frame==24: Input.action_press("jump")
				if frame==38: p.toggle_grapple(at)
				if frame==50: Input.action_release("jump")
				if frame==71: p.release_grapple(true)
			elif frame==48: p.release_grapple(true)
		if form.move != 2 and form.beat == 1:
			if frame == (22 if form.cycle==0 else 27):
				walk = -1 if p.position.x>510 else 1
				Input.action_press("move_right" if walk==1 else "move_left")
				p.try_dodge_roll()
		if form.beat == 3:
			if absf(gap.x)>36: walk = int(signf(gap.x))
			if form.cycle==1 and frame>88: walk=1 if p.position.x<630 else 0
			attack = (frame>=7 and frame < 76 or form.cycle>1) and absf(gap.x)<59
			if form.cycle==2:
				attack = false
				if frame>=12 and frame<65:
					p._advance_weapon_charge("sword",1.0/60.0)
				if frame==65:
					var ok := WeaponBehaviors.execute_charged_attack(p,GameState.active_weapon_data(),at,p._charge_hold_t)
					print("CHARGE ",ok," hp ",boss.hp," gap ",gap)
					p._charge_hold_t = 0
				if frame>88: attack = absf(gap.x)<59
		if walk == 1: Input.action_press("move_right")
		else: Input.action_release("move_right")
		if walk == -1: Input.action_press("move_left")
		else: Input.action_release("move_left")
		if form.beat==1 and form.move==2 and form.cycle==0 and frame==29: attack = true
		if attack and p._action_cd <= 0 and p.roll_timer<=0 and p._melee_phase == 0:
			p._queue_strike(at,"")
			print("CUT ",i," air ",not p.is_on_floor()," step ",p._combo_step," hp ",boss.hp)
		if frame%9 == 0:
			print(i," ",tag," ",p.position.round()," core ",at.round()," hp ",boss.hp," hunter ",GameState.hp," hook ",p.grapple_active," stam ",int(GameState.stamina))
		frame += 1
	SaveSystem.delete_save()
	AudioManager.quit_game()
