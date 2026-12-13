extends Node
## Movement and combat controls only. Driven once per physics tick in the live arena.
var driver: Node
var _style := "ranged"
var _final_beat := -1
var _final_move := -1
var _final_dodge := 0.0
var _final_mark_count := 0
var _pressure_pilot := true
var _root_last_beat := -1
var _root_hook_used := false
var _root_dodge_goal := 0.0
var _rain_exit_x := INF
var _eave_aware := true
var _dir_key: int = 0
var _jump_wait := 0.0
var _counter := 0
var _rift_checks := 0
var _assault_waves := 0
var _last_warning := 0.0
var _hook_fires := 0
var _hook_latches := 0
var _hook_was_active := false
var _jump_release := 0
var _next_hook_frame := 0
var _is_inside_rift := false
var _openings := 0
var _counter_window := false
var _window_age := 0.0
var _last_recovery := 0.0
var _shot_count := 0
var _swing_count := 0
var _roll_count := 0
var _heals := 0

func _move_key(code:Key,down:bool) -> void:
	driver.key(code,down)

func _use_assault_cover(hunter: PlayerSide, stage: BossArena, skill: Node2D) -> bool:
	if _jump_release > 0:
		_jump_release -= 1
		if _jump_release == 0: _move_key(KEY_SPACE,false)
	var attached := hunter.grapple_active and hunter._grapple_enemy == null
	if attached and not _hook_was_active: _hook_latches += 1
	_hook_was_active = attached
	if skill == null:
		if attached or hunter.grapple_flying: hunter.release_grapple(true)
		_last_warning = 0.0
		return false
	if skill.warning_left > _last_warning + 0.3:
		_assault_waves += 1
	_last_warning = skill.warning_left
	match skill.pattern:
		0:
			if attached or hunter.grapple_flying: hunter.release_grapple(true)
			_go(0)
			if not skill.threatens(hunter.position): return true
			var near := INF
			for column: Rect2 in skill.safe_columns:
				var dest := clampf(column.get_center().x,42.0,stage.world.width*16.0-42.0)
				if absf(dest-hunter.position.x)<absf(near-hunter.position.x): near=dest
			if is_finite(near):
				var move := signi(roundi(near-hunter.position.x))
				_go(move)
				if move!=0 and skill.warning_left>0.0 and skill.warning_left<0.22: hunter.try_dodge_roll()
			return true
		1:
			_go(0)
			if skill.warning_left > 0.45 and skill.warning_left < 1.07 and not hunter.grapple_active and not hunter.grapple_flying and Engine.get_physics_frames() >= _next_hook_frame:
				var closest := 170.0
				var best := Vector2.INF
				for cell in stage.world.grapple_anchors:
					var center := stage.world.tile_to_world_center(cell.x, cell.y)
					var dist := hunter.position.distance_to(center)
					if dist < closest and center.y < hunter.position.y - 38:
						best = center
						closest = dist
				if best.is_finite():
					hunter.toggle_grapple(best)
					_hook_fires += 1
					_next_hook_frame = Engine.get_physics_frames() + 14
			elif skill.warning_left > 0.0 and skill.warning_left<0.24 and hunter.is_on_floor() and _jump_release == 0:
				_move_key(KEY_SPACE,true)
				_jump_release = 5
			return true
		2:
			if hunter.grapple_active or hunter.grapple_flying: hunter.release_grapple(false)
			_go(0)
			return true
		3, 4, 5:
			if attached or hunter.grapple_flying: hunter.release_grapple(true)
			_go(0)
			if not skill.threatens(hunter.position): return true
			var x := hunter.position.x
			var safe_x := INF
			for distance in [17, 29, 44, 60, 78, 95, 116, 135]:
				for side in [-1, 1]:
					var candidate := x + float(side * distance)
					if candidate<42.0 or candidate>stage.world.width*16.0-42: continue
					if not skill.threatens(Vector2(candidate-3,hunter.position.y)) and not skill.threatens(Vector2(candidate+3,hunter.position.y)):
						safe_x = candidate
						break
				if is_finite(safe_x): break
			if is_finite(safe_x):
				var dir := signi(roundi(safe_x - x))
				_go(dir)
				if dir!=0 and skill.warning_left>0.0 and skill.warning_left<0.24: hunter.try_dodge_roll()
			return true
	return false


func _control_rooted(hunter: PlayerSide, boss: CaveEnemy, stage: BossArena) -> void:
	var form := boss.arena_form
	var ranged := _style == "ranged"
	var core := boss.melee_target(hunter.position)
	var side := signf(core.x - boss.position.x)
	var distance := 93.0 if ranged else 29.0
	var destination := core.x + side * distance
	var shelter := INF
	var vertical := stage.room_tiles.y * 16.0
	if form.beat in [0, 1, 2]:
		for tile in range(4, stage.room_tiles.x - 4):
			var x := stage.feet(tile).x
			if not is_finite(stage.world.arena_platform_contact(Vector2(x, 38), Vector2(x, vertical)).y): continue
			if absf(destination - x) < absf(destination - shelter): shelter = x
		if is_finite(shelter): destination = shelter
	if _eave_aware and form.beat in [1, 2] and form._rain_shelf.has_area():
		if form.beat != _root_last_beat and form.beat == 1:
			_rain_exit_x = _shelter_escape(hunter, boss, destination)
		var warned: bool = form.beat == 2 or form.elapsed > 0.23
		if warned and is_finite(_rain_exit_x):
			destination = _rain_exit_x
	if _jump_wait > 0.0:
		_jump_wait -= 1.0 / 60.0
		if _jump_wait <= 0.0: _move_key(KEY_SPACE, false)
	if form.beat == 3 and form.elapsed > 0.36 and hunter.is_on_floor() and not hunter.grapple_flying and _jump_wait <= 0.0 \
			and hunter.position.y > boss.position.y - 30.0:
		_move_key(KEY_SPACE, true)
		_jump_wait = 0.42
	if hunter.med_timer > 0.0:
		_go(0)
		return
	if form.beat in [0, 2] and is_finite(shelter) and absf(destination - hunter.position.x) < 12.0 \
			and float(GameState.hp) / GameState.get_max_hp() < 0.54:
		if hunter.start_smart_medical_channel():
			_heals += 1
			_go(0)
			return
	if form.beat != _root_last_beat:
		if form.beat == 3: _root_hook_used = false
		if form.beat == 5:
			_root_dodge_goal = _pick_orbit_exit(hunter, boss, destination)
			if hunter.grapple_active or hunter.grapple_flying: hunter.release_grapple(true)
		_root_last_beat = form.beat
	if form.beat in [3, 4]:
		if hunter.grapple_active and not _hook_was_active:
			_hook_latches += 1
		_hook_was_active = hunter.grapple_active
		if not _root_hook_used and form.beat == 3 and form.elapsed > 0.06:
			_root_hook_used = true
			var closest := 142.0 if _eave_aware else 94.0
			var anchor := Vector2.INF
			for cell: Vector2i in stage.world.grapple_anchors:
				var mark := stage.world.grapple_target(cell)
				if mark.y > boss.position.y - 54.0 or mark.y < boss.position.y - 139.0: continue
				var parked: Vector2 = form.to_local(mark + Vector2(0, 2)) if _eave_aware else form.to_local(mark - Vector2(0, 16))
				var eruption: Rect2 = form._root_ledge.grow(13.0) if _eave_aware else form._root_ledge
				if eruption.has_point(parked): continue
				var offset := (hunter.position - Vector2(0, 18)).distance_to(mark) if _eave_aware else absf(hunter.position.x - mark.x)
				if offset >= closest: continue
				closest = offset
				anchor = mark
			if anchor.is_finite():
				hunter.toggle_grapple(anchor)
				_hook_fires += 1
		if hunter.grapple_active or hunter.grapple_flying:
			_go(0)
			return
	if form.beat in [5, 6]:
		destination = _root_dodge_goal
		if form.beat == 5 and form.elapsed > 0.12 and absf(destination - hunter.position.x) > 48.0:
			if hunter.try_dodge_roll(): _roll_count += 1
		if form.beat == 6 and form.elapsed > 1.34:
			destination = lerpf(destination, core.x + side * distance, 0.56)
	var dx := destination - hunter.position.x
	_go(signi(roundi(dx)) if absf(dx) > 5.0 else 0)
	var can_chip: bool = not _eave_aware and not ranged and form.beat in [1, 2] and is_finite(shelter) and absf(destination - hunter.position.x) < 16.0
	if (form.beat != 7 and not can_chip) or hunter._action_cd > 0.0 or hunter.reload_timer > 0.0 \
			or hunter._melee_phase != PlayerSide.MeleePhase.NONE: return
	if ranged and int(GameState.primary_mag.count) <= 0:
		hunter.start_reload()
		return
	var weapon := GameState.active_weapon_data()
	var d := (hunter.position - Vector2(0, 19)).distance_to(core)
	if ranged and d > 240.0: return
	if not ranged and d > float(weapon.get("reach", 42)) + boss.hit_radius - 4.0: return
	if ranged:
		var flight := d / maxf(1.0, float(weapon.get("proj_speed", 460.0)))
		core.y -= 0.5 * EnemyAttackPattern.GRAVITY * float(weapon.get("gravity_scale", 0.0)) * flight * flight
		_shot_count += 1
	else:
		_swing_count += 1
	_counter += 1
	if ranged and _eave_aware:
		var old_side := hunter.facing
		_aim(core)
		hunter.perform_primary_action(core)
	else:
		hunter.perform_primary_action(core)


func _aim(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = get_viewport().get_canvas_transform() * at
	get_viewport().push_input(motion, true)


func _ranged_has_left_turn(hunter: PlayerSide, target: Vector2) -> bool:
	return hunter.facing == signi(roundi(target.x - hunter.position.x)) and hunter.rig.facing == hunter.facing


func _shelter_escape(hunter: PlayerSide, boss: CaveEnemy, counter_x: float) -> float:
	var form := boss.arena_form
	var shelf: Rect2 = form._rain_shelf
	var best := hunter.position.x
	var best_score := -INF
	var world_x := form.to_local(hunter.position).x
	for side in [-1.0, 1.0]:
		for pad in [18.0, 37.0, 56.0]:
			var x: float = shelf.position.x - pad if side < 0.0 else shelf.end.x + pad
			var at: Vector2 = form.to_global(Vector2(x, -16))
			if at.x <= boss.arena_bounds.position.x + 14 or at.x >= boss.arena_bounds.end.x - 14: continue
			var space := 34.0
			for row: PackedVector2Array in form._rain_rows:
				for drop in row:
					if drop.y < -26.0: continue
					space = minf(space, absf(x - drop.x))
			var score := space * 2.3 - absf(x - world_x) * 0.7 - absf(at.x - counter_x) * 0.22
			if score > best_score:
				best_score = score
				best = at.x
	return best


func _pick_orbit_exit(hunter: PlayerSide, boss: CaveEnemy, counter_x: float) -> float:
	var form := boss.arena_form
	var best := counter_x
	var best_score := -INF
	for step in [-142, -110, -78, -50, -26, 0, 26, 50, 78, 110, 142]:
		var x := hunter.position.x + float(step)
		if x < boss.arena_bounds.position.x + 24.0 or x > boss.arena_bounds.end.x - 24.0: continue
		var floor_body := form.to_local(Vector2(x, boss.position.y - 16.0))
		var space := 40.0
		for row: Array in form._fan_rows:
			for shot in row:
				for point: Vector2 in shot.preview:
					space = minf(space, floor_body.distance_to(point))
		var score := space * 3.0 - absf(x - counter_x) * 0.28 - absf(step) * 0.25
		if form._counter_gap.has_point(floor_body): score += 76.0
		if score > best_score:
			best_score = score
			best = x
	return best


func _control_final_form(hunter: PlayerSide, boss: CaveEnemy, stage: BossArena) -> void:
	var form := boss.arena_form
	var ranged := _style == "ranged"
	var core := boss.melee_target(hunter.position)
	var side := -1.0 if hunter.position.x < core.x else 1.0
	var desired := core.x + side * (85.0 if ranged else 23.0)
	if _jump_wait > 0.0:
		_jump_wait -= 1.0/60.0
		if _jump_wait <= 0.0: _move_key(KEY_SPACE, false)
	if hunter.med_timer > 0.0:
		_go(0)
		return
	if float(GameState.hp) / GameState.get_max_hp() < 0.46 and form.beat in [0, 3]:
		if hunter.start_smart_medical_channel():
			_heals += 1
			_go(0)
			return
	var new_attack: bool = form.beat == 1 and (_final_beat != 1 or _final_move != form._move_index)
	var followup: bool = _pressure_pilot and form.beat == 2 and form._marks.size() > _final_mark_count
	if new_attack or followup:
		_final_dodge = _pick_final_route(hunter, stage, boss, desired)
		_final_move = form._move_index
		_final_mark_count = form._marks.size()
	_final_beat = form.beat
	if form.beat in [1, 2]:
		var difference := _final_dodge - hunter.position.x
		_go(signi(roundi(difference)) if absf(difference) > 6.0 else 0)
		var now := form.to_local(hunter.position - Vector2(0, 16))
		if not _pressure_pilot and form.beat == 1 and (form.move in [1, 3]) and form.elapsed > 0.31 and hunter.is_on_floor() and _jump_wait <= 0.0:
			var need_jump := false
			for mark in form._marks:
				if mark.contains(now) or mark.contains(Vector2(_final_dodge - boss.position.x, now.y)):
					need_jump = true
			if need_jump:
				_move_key(KEY_SPACE, true)
				_jump_wait = 0.43
		var can_roll: bool = form.beat == 1 and form.elapsed > 0.21
		if _pressure_pilot and form.beat == 2 and not form._marks.is_empty():
			var next = form._marks[-1]
			can_roll = not next.fired and next.delay - form.elapsed < 0.31
		if can_roll and absf(difference) > 57:
			if hunter.try_dodge_roll():
				_roll_count += 1
		return
	var dx := desired - hunter.position.x
	_go(signi(roundi(dx)) if absf(dx) > (8.0 if ranged else 4.0) else 0)
	if form.beat != 3 or hunter._action_cd > 0.0 or hunter.reload_timer > 0.0 \
			or hunter._melee_phase != PlayerSide.MeleePhase.NONE: return
	if ranged and int(GameState.primary_mag.count) <= 0:
		hunter.start_reload()
		return
	var weapon := GameState.active_weapon_data()
	var d := (hunter.position - Vector2(0, 19)).distance_to(core)
	if ranged:
		if d > 230.0: return
		var flight := d / maxf(1.0, float(weapon.get("proj_speed", 460.0)))
		core.y -= 0.5 * EnemyAttackPattern.GRAVITY * float(weapon.get("gravity_scale", 0.0)) * flight * flight
		_shot_count += 1
	elif d > float(weapon.get("reach", 42)) + boss.hit_radius - 4.0:
		if hunter.is_on_floor() and absf(core.x - hunter.position.x) < 33.0 and _jump_wait <= 0.0:
			_move_key(KEY_SPACE, true)
			_jump_wait = 0.25
		return
	else:
		_swing_count += 1
	_counter += 1
	hunter.perform_primary_action(core)


func _pick_final_route(hunter: PlayerSide, stage: BossArena, boss: CaveEnemy, desired: float) -> float:
	var form := boss.arena_form
	var best := hunter.position.x
	var best_score := -INF
	var safe_y: float = form.to_local(hunter.position - Vector2(0, 14)).y if _pressure_pilot else maxf(hunter.position.y - boss.position.y - 16.0, -42.0)
	for shift: float in [0, -26, 26, -48, 48, -74, 74, -103, 103, -128, 128]:
		var x := hunter.position.x + shift
		if x < boss.arena_bounds.position.x + 16.0 or x > boss.arena_bounds.end.x - 16.0: continue
		var body := Vector2(x - boss.position.x, safe_y)
		var hazard: bool = _pressure_pilot and form._charged_lane.has_area() and form._charged_lane.grow(13.0).has_point(body)
		for mark in form._marks:
			if _pressure_pilot and mark.fired: continue
			if mark.contains(body) or mark.contains(body + Vector2(12.0, 0.0)) or mark.contains(body - Vector2(12.0, 0.0)):
				hazard = true
				break
		var gap := 42.0
		for shot in form._shots:
			if _pressure_pilot and shot.fired and form.elapsed - shot.delay > 0.22: continue
			var point := Geometry2D.get_closest_point_to_segment(body, shot.path[0], shot.path[-1])
			gap = minf(gap, body.distance_to(point))
		var score := gap * 2.8 - absf(x - desired) * 0.24 - absf(shift) * 0.20 - (150.0 if hazard else 0.0)
		if _pressure_pilot:
			score = minf(18.0, gap) * (1.25 if form.beat == 2 else 2.1) - absf(x - desired) * 0.36 - absf(shift) * 0.34
			if hazard: score -= 180.0
		if score > best_score:
			best_score = score
			best = x
	return best


func _control_duel(hunter: PlayerSide,boss: CaveEnemy,stage: BossArena) -> void:
	if hunter.controls_locked: return
	if is_instance_valid(boss.arena_form):
		if boss.kind == "mini_fungal_colossus":
			_control_rooted(hunter, boss, stage)
		else:
			_control_final_form(hunter, boss, stage)
		return
	var skill := get_tree().get_first_node_in_group("arena_boss_assault") as Node2D
	if _use_assault_cover(hunter, stage, skill): return
	var ranged := _style=="ranged"
	var w := GameState.active_weapon_data()
	var gap := absf(hunter.position.x-boss.position.x)
	var direction := signf(hunter.position.x-boss.position.x)
	if direction==0.0: direction = -1.0
	var target_at := boss.position - Vector2(0,boss.hit_radius*0.97)
	var object: ShootableProp
	if boss.kind in ["mini_fungal_colossus","boss_warden"]:
		for prop: ShootableProp in boss._active_boss_nodes:
			if is_instance_valid(prop) and not prop.hit_once and (object==null or prop.position.distance_to(hunter.position)<object.position.distance_to(hunter.position)):
				object = prop
	if is_instance_valid(object):
		target_at = object.hit_position()
	var opening := boss._arena_recovery_left
	if opening>0.0 and _last_recovery<=0.0:
		_openings += 1
		_counter_window = true
		_window_age = 0.0
	_window_age += 1.0/60.0
	var target_x := target_at.x
	var shore := 54.0
	var far_side := stage.world.width*16.0 - shore
	var range_goal := 100.0 if ranged else minf(75.0,boss.hit_radius + float(w.get("reach",42))*0.55)
	if is_instance_valid(object) and not ranged: range_goal = 28.0
	var goal_x := clampf(target_x + direction*range_goal,shore,far_side)
	var imminent := false
	var dodge_goal := NAN
	if boss._lightning_t>0.0 and hunter.position.distance_to(boss._lightning_target)<EnemyAttackPattern.LIGHTNING_RADIUS+12.0:
		dodge_goal = boss._lightning_target.x+_free_side(boss._lightning_target.x,far_side,shore,hunter.position.x)*52.0
		imminent = boss._lightning_t<0.32
	elif boss._queen_landing.is_finite() and absf(hunter.position.x-boss._queen_landing.x)<CaveEnemy.QUEEN_LANDING_RADIUS+9.0:
		dodge_goal = boss._queen_landing.x+_free_side(boss._queen_landing.x,far_side,shore,hunter.position.x)*63.0
	elif boss._blink_pending and absf(hunter.position.x-boss._blink_destination.x)<76.0 and boss._telegraph_t<0.39:
		dodge_goal = hunter.position.x + _free_side(boss._blink_destination.x,far_side,shore,hunter.position.x)*68.0
		imminent = boss._telegraph_t<0.24
	var fields := get_tree().get_nodes_in_group("arena_boss_hazard")
	var danger: Node2D
	for field: Node2D in fields:
		if field.threatens(hunter.position, 7.0):
			danger = field
			break
	if is_instance_valid(danger):
		if not _is_inside_rift:
			_rift_checks += 1
		_is_inside_rift = true
		if not is_finite(dodge_goal):
			var escape := INF
			var candidates := [danger.position.x - danger.radius - 11.0, danger.position.x + danger.radius + 11.0]
			for edge: float in candidates:
				if edge < shore or edge > far_side: continue
				var safe := true
				for field: Node2D in fields:
					if field.threatens(Vector2(edge, hunter.position.y),4.0): safe = false
				if safe and absf(edge-hunter.position.x) < absf(escape-hunter.position.x): escape = edge
			if is_finite(escape):
				dodge_goal = escape
				imminent = danger.remaining < 0.3
	else:
		_is_inside_rift = false
	if not is_finite(dodge_goal) and hunter.med_timer<=0.0:
		for node: Node in boss.get_parent().get_children():
			if not node is Projectile or node.from_player: continue
			var projectile := node as Projectile
			var body := hunter.position-Vector2(0,16)
			var until := (body-projectile.position).dot(projectile.vel)/maxf(1,projectile.vel.length_squared())
			if until < 0.095 or until > 0.27: continue
			if body.distance_to(projectile.position+projectile.vel*until+Vector2(0,0.5*EnemyAttackPattern.GRAVITY*projectile.gravity_scale*until*until))<26.0:
				dodge_goal = hunter.position.x+_free_side(boss.position.x,far_side,shore,hunter.position.x)*57.0
				imminent = until<0.21
				break
	if is_finite(dodge_goal):
		var dest := clampf(dodge_goal,shore,far_side)
		var step := signi(roundi(dest - hunter.position.x))
		_go(step)
		if imminent and step!=0:
			if hunter.try_dodge_roll(): _roll_count += 1
			elif not is_instance_valid(danger) and boss._lightning_t <= 0.0: hunter.try_parry()
		return
	if hunter.med_timer>0.0 or hunter.roll_timer>0.0:
		_go(0)
		return
	var hp_ratio := float(GameState.hp)/GameState.get_max_hp()
	if hp_ratio < 0.60 and gap > 100.0 and boss._telegraph_t <=0.0:
		_go(0)
		if hunter.start_smart_medical_channel():
			_heals += 1
			return
	if not ranged and is_instance_valid(object) and target_at.y < hunter.position.y - 43.0 and absf(hunter.position.x - target_at.x)<43.0:
		if _jump_wait<=0.0 and hunter.is_on_floor():
			_move_key(KEY_SPACE,true)
			_jump_wait = 0.40
	if _jump_wait>0.0:
		_jump_wait-=1.0/60.0
		if _jump_wait<0.27: _move_key(KEY_SPACE,false)
	_go(signi(roundi(goal_x-hunter.position.x)) if absf(goal_x-hunter.position.x)>9.0 else 0)
	if hunter._action_cd>0.0 or hunter._melee_phase!=PlayerSide.MeleePhase.NONE or hunter.reload_timer>0.0: return
	if ranged and int(GameState.primary_mag.count)<=0:
		hunter.start_reload()
		return
	var pivot := hunter.position-Vector2(0,22)
	var dist := pivot.distance_to(target_at)
	if (ranged and dist > 260) or (not ranged and dist > float(w.get("reach",42))+(boss.hit_radius if object==null else 13)-4): return
	if ranged:
		var flight := dist/maxf(1.0,float(w.get("proj_speed",460.0)))
		if not is_instance_valid(object): target_at += boss.velocity*minf(flight,0.28)
		target_at.y -= 0.5*EnemyAttackPattern.GRAVITY*float(w.get("gravity_scale",0.0))*flight*flight
		_shot_count += 1
	else:
		_swing_count += 1
	if opening>0.0 and _counter_window:
		_counter_window = false
		_counter += 1
	hunter.perform_primary_action(target_at)


func _free_side(origin: float, right: float, left: float, current: float) -> float:
	if origin<left+68.0: return 1.0
	if origin>right-68.0: return -1.0
	return -1.0 if current<origin else 1.0


func _go(direction: int) -> void:
	if direction==_dir_key:
		if direction!=0:
			var key := KEY_A if direction<0 else KEY_D
			if not Input.is_key_pressed(key): _move_key(key,true)
		return
	if _dir_key!=0: _move_key(KEY_A if _dir_key<0 else KEY_D,false)
	_dir_key = direction
	if direction!=0: _move_key(KEY_A if direction<0 else KEY_D,true)
