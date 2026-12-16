extends Node2D
## A human combatant shares CaveEnemy's collision, hit reactions and status timers.
## Decisions and carried goods are local to this person, including while off camera.
enum Role { PICKER, BRIGAND, LOOKOUT }
enum Action { APPROACH, SEARCH, INVESTIGATE, FIGHT, RETREAT, BANDAGE, LEAVE, WATCH }
const Crew := preload("res://scripts/world/mine_crew.gd")
var squad: Crew
var profile := ""
var _check_bags := 1.2
var _call := 0.0
var _rush := false
var _settle := 0.0
var _shaded := 0.0
var _post := Vector2.INF
var _guarding := false
var _guard_cd := 0.0
var commander := false
var rallied := false
var shout := 0.
var rally_left := 0.
const TITLES := ["拾荒客","劫道匪","巡巷弩手"]
const SCARVES := [Color("e48b36"),Color("d94947"),Color("5bbcaf")]
var body: CaveEnemy
var director: Node2D
var plan: Dictionary
var title := ""
var pack := GridInventory.new(6,5)
var rig := CharacterRig.new()
var role := Role.PICKER
var action := Action.APPROACH
var _ranged := false
var _wind := 0.0
var _recover := .38
var _clock := 0.0
var _face := 1
var _mark := Vector2.ZERO
var _enemy: CharacterBody2D
var _look_in := 0.0
var _shooting := false
var _interest := Vector2.INF
var _sound_left := 0.0
var _leaving := false
var _timer := 0.0
var _exit := Vector2.INF
var _escape_time := 3.25
var _exit_revision := -1
var _warning := Node2D.new()
var _path := PackedVector2Array()
var _path_left := 0.0
var _stuck := 0.0
var _taken := 0
var _pocket_time := 0.0
var _pocket_from := Vector2.ZERO
var _last_x := 0.0
var _glow: Texture2D
var _edge := Node2D.new()
var _climbing := false
var _line := Vector2.INF
var _line_time := 0.
var _line_ready := 0.
const CAST := .31

func begin(manager: Node2D, itinerary: Dictionary, host: CaveEnemy) -> void:
	director = manager
	plan = itinerary
	body = host
	role = plan.role
	profile = plan.get("profile","scrounger" if role==0 else "hirelings")
	squad = plan.get("squad")
	if squad!=null:
		squad.members.append(self)
		_face = squad.direction
		# Hold the mouth of the chamber while the partner crosses to the cache.
		var approach: PackedVector2Array = director.path(plan.origin,plan.site.pos)
		var slot := mini(2,approach.size()/3) if role==Role.LOOKOUT else maxi(0,approach.size()-2)
		_post = approach[slot] if not approach.is_empty() else plan.origin
	commander=plan.get("captain",false)
	title = "鸦旗尉·赫岚" if commander else TITLES[role]
	_ranged = role==Role.LOOKOUT
	_last_x = body.position.x
	var tier := body.depth_tier
	var coat: String = ["arm_t1_padded","arm_t2_chain","arm_hunter_coat"][role]
	if tier==3 and role==Role.BRIGAND: coat = "arm_t3_brigandine"
	if squad!=null and tier==3 and role!=Role.PICKER: coat = "arm_t3_spider" if _ranged else "arm_t5_obsidian"
	var hood: String = ["helm_leather","helm_t1_miner","helm_t2_hood"][role]
	if commander:
		coat="arm_inquisitor_plate"
		hood="helm_guild_raven"
		rig.scale=Vector2.ONE*1.32
		director.raid.city.convoy.captain=body
	rig.outfit = {"primary":_worn("wpn_crossbow" if _ranged else "wpn_shortsword"),
		"armor":_worn(coat),"helmet":_worn(hood),"bag":_worn("bag_delver")}
	if squad!=null and role==Role.BRIGAND:
		rig.outfit.secondary = _worn("wpn_shd_t4_tower" if tier==3 else "wpn_shd_t2_kite")
	var armor := ItemDB.get_item(coat)
	body.armor_class = int(armor.get("armor_class",1))
	body.max_armor_dur = float(armor.get("max_durability",35.0))
	body.armor_dur = rig.outfit.armor.durability
	body.max_hp = [53,84,68][role] + (tier-1)*38
	if commander:
		body.max_hp=330 if GameState.day<12 else (490 if GameState.day<30 else 680)
		body.max_poise=115.
		body.poise=body.max_poise
	body.hp = body.max_hp
	body.contact_dmg = [10,16,13][role] + (tier-1)*6
	body.attack_pen = tier + int(role!=Role.PICKER)
	if commander:
		body.contact_dmg+=7
		body.attack_pen+=1
	if squad!=null and tier==3:
		body.max_poise += 14
		body.poise = body.max_poise
	if _ranged: _provisions("ammo_bolt",9)
	_provisions("med_bandage",1)
	add_child(rig)
	rig.footfall.connect(_footstep)
	rig.set_held_item(rig.outfit.primary.def_id)
	rig.modulate = [Color("ffdcaa"),Color("ffbda5"),Color("abdcff")][role]
	_glow = TileWorld.make_radial_light_texture(32)
	_edge.z_index = 9
	add_child(_edge)
	_edge.draw.connect(_draw_details)
	_warning.z_index = 17
	add_child(_warning)
	_warning.draw.connect(_draw_warning)
	modulate = Color(.34,.28,.29,.28)
	create_tween().tween_property(self,"modulate",Color.WHITE,.65).set_trans(Tween.TRANS_SINE)
	AudioManager.play_sfx_at("sfx_step_wood",body.position,-6,.07,325)

func _worn(id: String) -> ItemInstance:
	var item := ItemInstance.create(id)
	if item.durability>0: item.durability = ceil(item.durability*.58)
	item.issued = true
	return item

func _provisions(id: String, count: int) -> void:
	var stack := ItemInstance.create(id,count)
	stack.issued = true
	pack.try_place_instance_auto(stack)

func _footstep() -> void:
	if _climbing or not body.is_on_floor(): return
	AudioManager.play_sfx_at("sfx_step_wood" if _taken>0 else "sfx_step",body.position,-8,.05,280)

func _change(next: Action) -> void:
	if action==next: return
	if action==Action.SEARCH and _taken>0:
		_leaving = true
		if squad!=null: squad.carrying_out = true
		if not plan.site.opened: director.abandoned(self,plan.site)
	elif action==Action.SEARCH and not plan.site.opened:
		director.raid._set_lid(plan.site,false)
	_timer = 0
	action = next
	_path_left = 0
	rig.set_search_pose(next in [Action.SEARCH,Action.LEAVE,Action.BANDAGE],plan.site.pos if next==Action.SEARCH else plan.origin)
	if next==Action.WATCH: director.record(self,"watch")
	if next==Action.SEARCH:
		director.raid._set_lid(plan.site,true)
		director.record(self,"search")
		AudioManager.play_sfx_at("sfx_rummage",body.position,-5,.05,360)
		director.make_noise(self,body.position,115)
	elif next==Action.LEAVE:
		if _exit!=plan.origin:
			director.make_noise(self,_exit,360.0)
			AudioManager.play_sfx_at("sfx_gate",_exit,-7,.04,440)
			director.record(self,"hatch")
		else:
			AudioManager.play_sfx_at("sfx_pack",body.position,-5,.08,290)
	elif next==Action.BANDAGE:
		AudioManager.play_sfx_at("sfx_rummage",body.position,-7,.08,230)

func hear(at: Vector2, radius: float) -> void:
	if director.noise_crew==body.crew: return
	if _leaving or action in [Action.FIGHT,Action.LEAVE] or at.distance_to(body.position)<8: return
	if action==Action.SEARCH and (squad==null or radius<155): return
	var clear := body.tile_world.first_wall(body.position-Vector2(0,14),at-Vector2(0,10))==TileWorld.NO_WALL
	if not clear and at.distance_to(body.position)>radius*.48: return
	_interest = at
	_sound_left = 3.8 if radius>=300 else 2.2
	if role==Role.PICKER and radius>155:
		_leaving = true
	else:
		director.record(self,"heard")

func interrupt() -> void:
	_drop_line()
	_wind = 0.0
	_rush = false
	_shooting = false
	rig.set_combat_stance(0)
	_recover = .48
	rig.cancel_swing()

func struck(wild: bool) -> void:
	rig.trigger_hurt()
	_timer = 0
	if not wild:
		if plan.get("garrison",false): director.raid.city.violation()
		var hero := body._observer
		if is_instance_valid(hero):
			_interest = hero.position
			_sound_left = 3.3
	_look_in = 0
	if not commander and (body.hp<body.max_hp*.34 or (role==Role.PICKER and _taken>0)): _leaving = true

func _sight(hero: PlayerSide) -> CharacterBody2D:
	var world := body.tile_world
	var eye := body.global_position-Vector2(0,19)
	var radius := 222.0 if _ranged else 176.0
	var best: CharacterBody2D
	var truce: bool=plan.get("garrison",false) and director.raid.city.permits(plan)
	if hero!=null and hero.tile_world==world and not truce:
		var tile := world.world_to_tile(hero.position)
		var reach := radius * world.sight.exposure(world,hero.global_position-Vector2(0,16))
		if _sound_left>0: reach = maxf(195,reach)
		if commander: reach=maxf(310,reach)
		if plan.has("perch") and absf(body.position.y-hero.position.y)<=272:
			reach=maxf(reach,325. if plan.get("mobilized",false) else 302.)
		if plan.get("mobilized",false) and absf(body.position.y-hero.position.y)<54:
			reach=maxf(reach,286 if _ranged else 245)
		var sheltered: bool = director.raid._is_in_safe_zone(tile.x,tile.y)
		if squad!=null and sheltered:
			# Keep the drop clear. Once boots are on this gallery the landing
			# cannot be used as a firing position immune to retaliation.
			var close_to_lift: bool = Vector2(director.raid.landing_tile()).distance_to(hero.position/16)<10
			var landed := hero.is_on_floor() and not close_to_lift and absf(hero.position.y-body.position.y)<25
			if landed or (_sound_left>0 and _interest.distance_to(hero.position)<72): sheltered = false
		if not sheltered and hero.position.distance_to(body.position)<reach \
			and world.first_wall(eye,hero.global_position-Vector2(0,16))==TileWorld.NO_WALL:
			best = hero
			radius = body.position.distance_to(hero.position)
	if squad!=null:
		# Do not abandon the cache to chase every animal in the gallery.
		# A nearby creature can still draw a guard off or interrupt the search.
		if best is PlayerSide:
			radius = minf(radius,48)
		elif not _ranged:
			radius = minf(radius,68)
	for node in get_tree().get_nodes_in_group("enemy"):
		var target := node as CaveEnemy
		if target==null or target.crew==body.crew or target.tile_world!=world or target.is_boss() or target.dormant_mimic: continue
		if target.hp<=0 or target.is_queued_for_deletion(): continue
		var d := target.position.distance_to(body.position)
		if d>=radius or not world.can_reach_enemy(eye,target): continue
		if squad!=null and not _ranged and d>40 and target.position.distance_to(_post)>113 and target.position.distance_to(plan.origin)>64: continue
		best = target
		radius = d
	return best

func step(dt: float, hero: PlayerSide) -> void:
	if director.raid.raid_finished or plan.done: return
	_clock += dt
	rally_left=maxf(0,rally_left-dt)
	shout=maxf(0,shout-dt)
	if commander:
		_leaving=false
		if not rallied and body.hp<=body.max_hp*.62 and body.hp>0:
			_rally()
	_call = maxf(0,_call-dt)
	_pocket_time = maxf(0,_pocket_time-dt)
	_settle = maxf(0,_settle-dt)
	_guard_cd = maxf(0,_guard_cd-dt)
	_sound_left = maxf(0,_sound_left-dt)
	_look_in -= dt
	_path_left -= dt
	_recover = maxf(0,_recover-dt)
	_climbing = false
	body.velocity.y = minf(340,body.velocity.y+700*dt)
	var hurt := body.pinned_t>0 or body.airborne_t>0 or body._stun_t>0 or body.vulnerable_t>0 or body._flinch_t>0
	if hurt:
		interrupt()
		if body.pinned_t>0: body.velocity = Vector2.ZERO
		body.pinned_t = maxf(0,body.pinned_t-dt)
		body.airborne_t = maxf(0,body.airborne_t-dt)
		body._stun_t = maxf(0,body._stun_t-dt)
		body._flinch_t = maxf(0,body._flinch_t-dt)
		if body.vulnerable_t>0:
			body.vulnerable_t = maxf(0,body.vulnerable_t-dt)
			if body.vulnerable_t<=0: body.poise = body.max_poise
		body.velocity.x = move_toward(body.velocity.x,0,340*dt)
		_timer = 0
	elif shout>.52:
		body.velocity.x=0
	elif _line.is_finite():
		_reel(dt)
	elif _wind>0:
		_wind = maxf(0,_wind-dt)
		body.velocity.x = move_toward(body.velocity.x,0,850*dt)
		if _rush and _wind>0 and _wind<=.17 and body.is_on_floor():
			var remaining := (_mark.x-body.position.x)*_face-19.0
			if remaining>0 and _floor_ahead(_face):
				body.velocity.x = _face*minf(220,remaining/maxf(dt,.001))
		if _wind<=0: _release()
	else:
		if _look_in<=0:
			_look_in = .13
			_enemy = _sight(hero)
		if is_instance_valid(_enemy) and not _enemy.is_queued_for_deletion() and not (_enemy is CaveEnemy and _enemy.hp<=0):
			_engage(_enemy,dt)
		else:
			_consider_salvage(dt)
			_errand(dt)
	if plan.done or body.hp<=0: return
	if _climbing: body.move_in_mine()
	else: body._slide_with_wall_slam(dt)
	if body.hp<=0: return
	var dx := body.position.x - _last_x
	_last_x = body.position.x
	var state := CharacterRig.AnimState.IDLE
	if hurt: state = CharacterRig.AnimState.HURT
	elif _line.is_finite() and _line_time>=CAST: state = CharacterRig.AnimState.TOW
	elif _climbing: state = CharacterRig.AnimState.HAUL
	elif not body.is_on_floor(): state = CharacterRig.AnimState.FALL if body.velocity.y>0 else CharacterRig.AnimState.JUMP
	elif absf(dx)>.1: state = CharacterRig.AnimState.RUN
	var angle := 0.0 if _face>0 else PI
	if _wind>0: angle = (body.position-Vector2(0,19)).angle_to_point(_mark)
	body._spr.flip_h = _face<0
	if squad!=null and role==Role.BRIGAND:
		var bracing := action in [Action.WATCH,Action.INVESTIGATE] or (action==Action.FIGHT and _settle<=0 and _recover<.28)
		_guard(bracing and not hurt and _wind<=0 and _guard_cd<=0 and body.is_on_floor() and body.armor_dur>0)
	rig.update_rig(dt,state,_face,angle,false,body._hurt_flash>0,dx)
	if _line.is_finite(): rig.grip_hook(true,_line)
	_edge.queue_redraw()
	_warning.queue_redraw()
	if _clock>.7:
		var faded := smoothstep(_escape_time-.57,_escape_time,_timer) if action==Action.LEAVE else 0.0
		_shaded = move_toward(_shaded,1.0 if action==Action.WATCH and _call<=0 else 0.0,dt*5)
		modulate = Color.WHITE.lerp(Color(.62,.56,.68),_shaded).lerp(Color(.30,.27,.34,.28),faded)

func _rally() -> void:
	rallied=true
	interrupt()
	shout=1.08
	director.record(self,"rally")
	director.raid.city._say("赤鸦，向旗集结！",body.position,body)
	AudioManager.play_sfx_at("sfx_brace",body.position,0,.04,420)
	rig.trigger_windup(.56)
	for mate in body.tile_world.rivals:
		if not is_instance_valid(mate) or mate.crew!=body.crew or mate.position.distance_to(body.position)>360: continue
		if body.tile_world.first_wall(body.position-Vector2(0,16),mate.position-Vector2(0,16))!=TileWorld.NO_WALL: continue
		var actor=mate.scavenger
		actor.rally_left=4.2
		if mate!=body: actor.hear(body.position,360)

func _guard(up: bool) -> void:
	if up==_guarding: return
	_guarding = up
	rig.set_held_item(rig.outfit.secondary.def_id if up else rig.outfit.primary.def_id)
	rig.set_combat_stance(.58 if up else 0.0,up)

func catch_front_hit(force: Vector2) -> float:
	if commander and shout>.28 and _face*force.x<0 and body.vulnerable_t<=0: return .62
	if not _guarding or force.x*_face>=-5 or body.vulnerable_t>0 or body._stun_t>0: return 0.0
	var reduction := float(ItemDB.get_item(rig.outfit.secondary.def_id).block_pct)
	_guard(false)
	_guard_cd = 2.9
	director.record(self,"block")
	AudioManager.play_sfx_at("sfx_parry",body.position,-6,.04,320)
	return reduction

func signal_contact(caller: bool) -> void:
	_call = .46 if caller else .32
	if caller: AudioManager.play_sfx_at("sfx_brace",body.position,-3.0,.07,390)

func _floor_ahead(side: int) -> bool:
	var w := body.tile_world
	var t := w.world_to_tile(body.position+Vector2(side*11,-5))
	return not w.is_solid(t.x,t.y) and not w.is_solid(t.x,t.y-1) and (w.is_solid(t.x,t.y+1) or w.is_platform(t.x,t.y+1))

func _drop_line() -> void:
	if not _line.is_finite(): return
	rig.grip_hook(false,_line)
	_line=Vector2.INF
	_line_ready=_clock+2.6
	_settle=.35
	_path_left=0.

func _try_line(target: PlayerSide) -> bool:
	if not plan.get("grappler",false) or _clock<_line_ready or not body.is_on_floor(): return false
	var ledge: Vector2=plan.perch
	if ledge.y>body.position.y-42 or body.position.distance_to(ledge)>288: return false
	var world := body.tile_world
	var cell := world.world_to_tile(ledge)
	if not world.is_platform(cell.x,cell.y) or not world.grapple_anchors.has(cell): return false
	if world.first_wall(body.position-Vector2(0,18),ledge-Vector2(0,3))!=TileWorld.NO_WALL: return false
	if world.first_wall(ledge-Vector2(0,18),target.position-Vector2(0,16))!=TileWorld.NO_WALL: return false
	_line=ledge
	_line_time=0
	body.velocity=Vector2.ZERO
	_face=-1 if ledge.x<body.position.x else 1
	director.record(self,"hook")
	AudioManager.play_sfx_at("sfx_grapple_fire",body.position,-6,.06,360)
	return true

func _reel(dt: float) -> void:
	var world := body.tile_world
	var cell := world.world_to_tile(_line)
	var hand := body.position-Vector2(0,18)
	if _line_time>1.6 or not world.is_platform(cell.x,cell.y) or world.first_wall(hand,_line-Vector2(0,3))!=TileWorld.NO_WALL:
		_drop_line()
		return
	_line_time+=dt
	if _line_time<CAST:
		body.velocity=Vector2.ZERO
		return
	if _line_time-dt<CAST:
		AudioManager.play_sfx_at("sfx_grapple_latch",_line,-4,.04,380)
	var gap := _line-Vector2(0,10)-body.position
	if gap.length()<4.:
		body.velocity=Vector2.ZERO
		director.record(self,"perched")
		_drop_line()
		return
	_climbing=true
	body.velocity=(gap/maxf(.001,dt)).limit_length(310.)

func _engage(target: CharacterBody2D, dt: float) -> void:
	var distance := target.position.distance_to(body.position)
	if role==Role.PICKER and (target is PlayerSide or _taken>0): _leaving = true
	if _clock>49 and not plan.get("home_guard",false): _leaving = true
	if squad!=null and action==Action.SEARCH and _taken>0: _leaving = true
	if _leaving and distance>42 and _stuck<.7:
		_retreat(dt)
		return
	_change(Action.FIGHT)
	_interest = target.position
	_sound_left = 1.45
	_face = -1 if target.position.x<body.position.x else 1
	var can_shoot := _ranged and pack.count_def("ammo_bolt")>0 and distance>46
	var rush := false
	if squad!=null:
		if target is PlayerSide and body.tile_world.first_wall(body.position-Vector2(0,19),target.position-Vector2(0,16))==TileWorld.NO_WALL:
			if plan.get("garrison",false): director.raid.city.convoy.engaged=true
			squad.report(self,target.position)
		if target is PlayerSide and not _leaving and _try_line(target): return
		if _settle>0 or (target is PlayerSide and director._clock<squad.surprise_until):
			body.velocity.x = move_toward(body.velocity.x,0,800*dt)
			return
		# Back away only onto usable floor. A cornered lookout can still defend itself.
		if can_shoot and distance<101 and body.is_on_floor() and _floor_ahead(-_face) and _recover>.08:
			body.velocity.x = move_toward(body.velocity.x,-_face*78.0,700*dt)
			return
		rush = not _ranged and distance>38 and distance<71 and absf(body.position.y-target.position.y)<22 and body.is_on_floor() and _floor_ahead(_face)
	var reach := 71.0 if rush else 39.0
	if can_shoot:
		reach = 320. if plan.has("perch") else (275. if plan.get("mobilized",false) else 202.)
	if distance>reach:
		if plan.has("perch") and can_shoot:
			body.velocity.x=0
			return
		_follow(target.position,dt,145 if commander else (115 if rally_left>0 else 93))
		return
	body.velocity.x = move_toward(body.velocity.x,0,750*dt)
	if _recover>0: return
	_mark = target.position - Vector2(0,clampf(target.hit_radius*.8,7,16) if target is CaveEnemy else 16.0)
	if body.tile_world.first_wall(body.position-Vector2(0,16),_mark)!=TileWorld.NO_WALL: return
	var wind := .55 if can_shoot else (.41 if rush else .34)
	if squad!=null and target is PlayerSide:
		var travel := maxf(distance-34.0,0.0)/295.0 if can_shoot else 0.0
		if not squad.commit(self,wind+travel): return
	_guard(false)
	_enemy = target
	_rush = rush
	_wind = wind
	_recover = 1.75 if can_shoot else 1.28
	if rally_left>0: _recover*=.76
	_shooting = can_shoot
	if can_shoot:
		rig.set_combat_stance(.85)
		AudioManager.play_sfx_at("sfx_draw_string" if squad!=null else "sfx_fit",body.position,-6,.05,330)
	else:
		rig.trigger_windup(_wind)
		if rush: AudioManager.play_sfx_at("sfx_chain_swing",body.position,-8,.05,315)
	director.record(self,"aim" if can_shoot else ("rush" if rush else "windup"))

func _release() -> void:
	if squad!=null:
		_settle = .20 if _shooting else .33
		if _rush: body.velocity.x = 0
	_rush = false
	var origin := body.position-Vector2(0,17)
	var dir := origin.direction_to(_mark)
	var world := body.tile_world
	if _shooting:
		_shooting = false
		rig.set_combat_stance(0)
		if not pack.consume_def("ammo_bolt",1): return
		var muzzle := rig.pose_ranged_shot(_mark,true)
		if world.first_wall(origin,muzzle)!=TileWorld.NO_WALL: return
		var shot := Projectile.spawn(body.get_parent(),world,muzzle,muzzle.direction_to(_mark)*295,body.contact_dmg,93,Color("ffe2ad"),false,0,0,false,body.attack_pen,9)
		shot.crew = body.crew
		shot.shooter = body
		shot.flight = Projectile.Flight.BOLT
		AtmosphereEngine.flash(body.get_parent(),muzzle,Color(.72,.53,.31,.48),38,.09)
		shot.hit_cause = title
		shot.attack_rank = body.combat_rank()
		AudioManager.play_sfx_at("sfx_crossbow",muzzle,-5,.04,435)
		director.make_noise(self,body.position,145)
		director.record(self,"bolt")
		return
	rig.trigger_strike(dir,0,false)
	WeaponVfx.spawn_slash(body.get_parent(),origin,dir,43,"blade")
	AudioManager.play_sfx_at("sfx_slash",origin,-6,.06,330)
	director.make_noise(self,body.position,80)
	director.record(self,"swing")
	if not is_instance_valid(_enemy) or _enemy.is_queued_for_deletion(): return
	var now := _enemy.position-Vector2(0,13)
	if origin.distance_to(now)>44 or origin.direction_to(now).dot(dir)<.4 or world.first_wall(origin,now)!=TileWorld.NO_WALL: return
	AtmosphereEngine.flash(body.get_parent(),now,Color(.96,.62,.29,.68),63,.12)
	var force := Vector2(_face*130,-68)
	if _enemy is PlayerSide:
		_enemy.take_ballistic_damage(body.contact_dmg,9.0,body.attack_pen,force,title,body)
	elif _enemy is CaveEnemy:
		_enemy.crossfire(body.contact_dmg,9.0,body.attack_pen,force)

func _consider_salvage(dt: float) -> void:
	if squad!=null or _leaving or _taken>0 or action==Action.SEARCH or plan.site.cat=="corpse": return
	if _sound_left>0 or director.salvage.is_empty(): return
	_check_bags -= dt
	if _check_bags>0: return
	_check_bags = .65
	var site: Dictionary = director.nearby_salvage(self)
	if site.is_empty(): return
	plan.site = site
	_path_left = 0.0
	director.record(self,"salvage")

func _errand(dt: float) -> void:
	var mate := squad.partner(self) if squad!=null else null
	var escort: bool = mate!=null and squad.carrying_out and mate._taken>0
	if not plan.get("home_guard",false) and (_clock>49 or (not _leaving and not director.available(plan.site) and not escort and (squad==null or _sound_left<=0))): _leaving = true
	if body.hp<body.max_hp*.54 and pack.count_def("med_bandage")>0 and body.is_on_floor():
		_change(Action.BANDAGE)
		body.velocity.x = 0
		_timer += dt
		if _timer>=1.3:
			pack.consume_def("med_bandage",1)
			body.hp = mini(body.max_hp,body.hp+18)
			body.bleed_t = 0
			AudioManager.play_sfx_at("sfx_heal",body.position,-8,.05,240)
			_timer = 0
		return
	if _leaving:
		_retreat(dt)
		return
	if plan.has("intercept"):
		if body.position.distance_to(plan.intercept)>18 and _clock<6.:
			_change(Action.INVESTIGATE)
			_follow(plan.intercept,dt,117.)
			return
		plan.erase("intercept")
	if plan.has("perch"):
		var post: Vector2=plan.perch
		_watch(plan.origin if plan.grappler and body.position.y>post.y+40 else post,dt)
		return
	if _sound_left>0 and _interest.is_finite() and role!=Role.PICKER:
		_change(Action.INVESTIGATE)
		# On a shared lead keep the rear post until the front has made room.
		# An isolated sentry still investigates noises independently.
		if _ranged and mate!=null and not mate._leaving and absf(mate.body.position.y-body.position.y)<24:
			var side := signf(_interest.x-body.position.x)
			var gap: float = (mate.body.position.x-body.position.x)*side
			if side!=0 and gap>=0 and gap<54 and mate._sound_left>0:
				_face = int(side)
				body.velocity.x = move_toward(body.velocity.x,0,760*dt)
				return
		if _interest.distance_to(body.position)>18: _follow(_interest,dt,74.0)
		else: body.velocity.x = 0
		return
	if plan.get("home_guard",false):
		# The watch stays on duty even after the lockers have been opened.
		if plan.get("mobilized",false) and body.position.x>plan.site.pos.x+16:
			_change(Action.APPROACH)
			_follow(plan.site.pos,dt,80.)
			return
		var shift := fmod(_clock+(.0 if _ranged else 5.),13.)
		var end: Vector2 = plan.origin if shift<6.5 else plan.site.pos
		if absf(end.x-body.position.x)>12:
			_change(Action.INVESTIGATE)
			_follow(end,dt,42.)
		else:
			_watch(end,dt)
		return
	if squad!=null:
		if escort:
			if body.position.distance_to(mate.body.position)>54:
				_change(Action.RETREAT)
				_follow(mate.body.position,dt,92)
			else: _watch(body.position,dt)
			return
		var covering := (_ranged or (squad.profile=="outriders" and role==Role.BRIGAND and squad.members.any(func(a):return a.role==0 and not a._leaving)))
		if director._clock<squad.haul_at or (covering and mate!=null and not mate._leaving):
			_watch(_post,dt)
			return
	var site: Dictionary = plan.site
	if body.position.distance_to(site.pos)>23 or not body.is_on_floor():
		_change(Action.APPROACH)
		_follow(site.pos,dt,53.0)
		if _stuck>2.3: _leaving = true
		return
	if body.tile_world.first_wall(body.position-Vector2(0,14),site.pos-Vector2(0,12))!=TileWorld.NO_WALL:
		_leaving = true
		return
	_change(Action.SEARCH)
	body.velocity.x = 0
	_timer += dt
	if _timer < ((1.8 if profile in ["prospector","fence"] else 2.35) if _taken==0 else 1.05): return
	_timer = 0
	if not _steal(site) or _taken>=(2 if role==Role.PICKER or squad!=null else 1):
		_leaving = true

func _watch(post: Vector2, dt: float) -> void:
	if body.position.distance_to(post)>12:
		_change(Action.APPROACH)
		_follow(post,dt,69)
		if _stuck>2.3: _leaving = true
		return
	_change(Action.WATCH)
	_face = squad.direction
	body.velocity.x = move_toward(body.velocity.x,0,760*dt)

func _steal(site: Dictionary) -> bool:
	# Recheck at the instant the hand reaches the item. The player always wins a tie.
	if not director.available(site) or body.position.distance_to(site.pos)>24: return false
	var stock: GridInventory = site.container
	if GameState.day<6 and stock.items.size()<=1: return false
	var best: ItemInstance
	var price := -1.0
	for item in stock.items:
		if director.protected(item) or pack.total_weight_kg()+item.get_weight_kg()>8.0: continue
		if not pack.find_spot_for(item).ok: continue
		var score := float(item.unit_value()*item.count)/float(item.get_size().x*item.get_size().y)
		if profile in ["prospector","fence"] and ItemDB.get_item(item.def_id).cat=="loot":
			score *= 1.65
		if price<score:
			price = score
			best = item
	if best==null: return false
	if stock.transfer_to(best,pack)<=0: return false
	_taken += 1
	if best.display_grade()>=4 or price>=1800:
		_leaving = true
		director.record(self,"jackpot",best.uid)
	_pocket_time = .48
	_pocket_from = site.pos-Vector2(0,16)
	AudioManager.play_sfx_at("sfx_pack",body.position,-5,.04,370)
	director.record(self,"took",best.uid)
	return true

# If the way back was mined out, use a connected free lift. Brigands will
# also take this shortcut voluntarily. Their boarding never owns the player's timer.
func _choose_exit() -> void:
	_exit_revision = body.tile_world.terrain_revision
	_exit = plan.origin
	_escape_time = 3.25
	var home: PackedVector2Array = director.path(body.position,_exit)
	if not home.is_empty() and role!=Role.BRIGAND: return
	var limit := 32 if home.is_empty() else home.size()+3
	for hatch in director.raid.extractions:
		if hatch.kind!="free_hatch": continue
		var route: PackedVector2Array = director.path(body.position,hatch.pos)
		if route.is_empty() or route.size()>=limit: continue
		limit = route.size()
		_exit = hatch.pos
		_escape_time = hatch.duration

func _retreat(dt: float) -> void:
	if _exit_revision!=body.tile_world.terrain_revision or not _exit.is_finite():
		_choose_exit()
	if body.position.distance_to(_exit)>14 or not body.is_on_floor():
		_change(Action.RETREAT)
		_follow(_exit,dt,95.0-pack.total_weight_kg()*3.2)
		return
	_change(Action.LEAVE)
	body.velocity.x = 0
	_timer += dt
	if _timer>=_escape_time:
		director.depart(self,true)
		AudioManager.play_sfx_at("sfx_step_wood",body.position,-6,.04,280)
		body.queue_free()

func _follow(goal: Vector2, dt: float, speed: float) -> void:
	if _path_left<=0:
		_path_left = .34
		_path = director.path(body.position,goal)
	if absf(body.velocity.x)<3 and absf(body.velocity.y)<3: _stuck += dt
	else: _stuck = maxf(0,_stuck-dt)
	var next := goal
	if not _path.is_empty():
		while _path.size()>1 and body.position.distance_to(_path[0])<10: _path.remove_at(0)
		next = _path[0]
	var delta := next-body.position
	var tile := body.tile_world.world_to_tile(body.position-Vector2(0,9))
	var on_rope := body.tile_world.get_tile(tile.x,tile.y)==TileWorld.T_ROPE
	# A diagonal graph edge from a rope to a shelf still needs vertical
	# clearance. Rise to its lip before stepping sideways and letting go.
	if on_rope and delta.y < -1.0 and absf(delta.x)>=8 and absf(delta.x)<=24 and not body.is_on_floor():
		body.velocity = Vector2(0,-68)
		_climbing = true
		return
	if on_rope and absf(delta.y)>7 and absf(delta.x)<8:
		body.velocity = Vector2(delta.x*9,signf(delta.y)*68)
		_climbing = true
		return
	if absf(delta.x)>1: _face = -1 if delta.x<0 else 1
	var desired := signf(delta.x)*speed
	if absf(delta.x)<2: desired = 0
	if body.is_on_floor():
		var x := tile.x+_face
		if delta.y < -8 or body.is_on_wall(): body.velocity.y = -180
		elif not (body.tile_world.is_solid(x,tile.y+1) or body.tile_world.is_platform(x,tile.y+1) or body.tile_world.get_tile(x,tile.y)==TileWorld.T_ROPE) and delta.y<7:
			desired = 0
	body.velocity.x = move_toward(body.velocity.x,desired,dt*700)

func fall() -> void:
	if plan.done: return
	if not body._wild_death: director.raid.kills_count += 1
	interrupt()
	_change(Action.RETREAT)
	director.depart(self,false)
	var drops := pack
	for item in drops.items: item.searched = false
	# Worn kit cannot be sold as newly minted treasure. Preserve actual wear and
	# leave a single usable piece alongside the original cargo and unspent supplies.
	var salvage: ItemInstance = rig.outfit.primary if role!=Role.BRIGAND else rig.outfit.armor
	if salvage==rig.outfit.armor: salvage.durability = body.armor_dur
	if salvage.durability!=0 and (not plan.get("home_guard",false) or role==Role.BRIGAND):
		salvage.searched = false
		if not drops.try_place_instance_auto(salvage):
			drops.resize_grid(drops.cols,drops.rows+salvage.get_size().y)
			drops.try_place_instance_auto(salvage)
	if commander:
		director.raid.city.lost_captain(body,not body._wild_death)
		if not body._wild_death:
			drops.resize_grid(drops.cols,drops.rows+2)
			drops.add_item_auto("find_rook_seal",1,false,false,true)
	director.raid._spawn_loot_bag(body.position,drops,"鸦旗尉的印匣" if commander else "拾荒者的行囊")
	director.mark_salvage(director.raid.chests.back(),body.crew)
	AudioManager.play_sfx_at("sfx_pack",body.position,-4,.04,350)
	Fx.play_vfx(body.get_parent(),"poof",body.position-Vector2(0,15),.40)

func _lamp_anchor() -> Vector2:
	return rig._body_art.position.round()+Vector2(-_face*10,0)

func patrol_pose() -> Vector4:
	var at := _edge.to_global(_lamp_anchor()).snapped(Vector2(2,2))
	var chest := body.global_position-Vector2(0,17)
	if body.tile_world.first_wall(chest,at)!=TileWorld.NO_WALL: at = chest
	var aim := Vector2(_face,.045+.12*sin(_clock*1.9+body.crew)).angle()
	return Vector4(at.x,at.y,snappedf(aim,.025),snappedf(1.-.58*_shaded,.05))

func _draw_details() -> void:
	if not body.visible: return
	var anchor := rig._body_art.position.round()-Vector2(0,5)
	var dye: Color = SCARVES[role]
	if profile=="fence": dye = dye.lerp(Color("c573dd"),.64)
	elif profile=="outriders": dye = dye.lerp(Color("ffc755"),.56)
	elif profile=="prospector": dye = dye.lerp(Color("a7c778"),.6)
	if plan.get("garrison",false):
		dye=Color("#ef3546")
		_edge.draw_rect(Rect2(anchor-Vector2(5,13),Vector2(10,2)),Color("#ffce72"))
	if commander:
		if shout>0:
			var wave := 1.-shout/1.08
			if shout>.28:
				_edge.draw_arc(anchor,25.,-.98 if _face>0 else PI-.98,.98 if _face>0 else PI+.98,12,Color(1.,.74,.32,shout),3.)
			for i in 18:
				var flake := Vector2.from_angle(i*TAU/18)*Vector2(105,45)*wave
				_edge.draw_rect(Rect2(anchor+flake.round(),Vector2(4,3)),Color(1,.66,.18,1-wave))
	if rally_left>0:
		for i in 3:
			var life := fmod(_clock*1.7+i*.33,1.)
			_edge.draw_rect(Rect2(anchor+Vector2(i*9-8,13-life*35),Vector2(2,5)),Color(1,.6,.08,1-life))
	var loose := roundf(sin(_clock*9)*2)
	for i in (14 if commander else 7):
		var point := anchor + Vector2(-_face*(i*2+3),floorf(i*.7)+loose*i*.3).round()
		_edge.draw_rect(Rect2(point,Vector2(3,5)),dye.darkened(.36))
		_edge.draw_rect(Rect2(point,Vector2(3,2)),dye)
	_edge.draw_rect(Rect2(anchor-Vector2(6,2),Vector2(13,4)),dye)
	var lamp := _lamp_anchor()
	var glow := (.82+sin(_clock*8.0)*.1)*(1.0-.58*_shaded)
	_edge.draw_texture_rect(_glow,Rect2(lamp-Vector2(13,13),Vector2(26,26)),false,Color(1,.47,.09,glow))
	_edge.draw_rect(Rect2(lamp-Vector2(2,2),Vector2(4,5)),Color("ffe196"))
	if _taken>0:
		var pouch := lamp+Vector2(-_face*2,5)
		_edge.draw_rect(Rect2(pouch-Vector2(4,0),Vector2(8,8)),Color("68432f"))
		_edge.draw_rect(Rect2(pouch-Vector2(3,0),Vector2(6,2)),Color("ffcb76"))
		# The glint belongs to a successful transfer. It follows the real bag
		# and shares the actor's occlusion instead of revealing hidden loot.
		if _pocket_time>0:
			var t := 1.0-_pocket_time/.48
			var at := (to_local(_pocket_from).lerp(pouch,t)+Vector2.UP*24*sin(t*PI)).round()
			_edge.draw_texture_rect(_glow,Rect2(at-Vector2(17,17),Vector2(34,34)),false,Color(1,.65,.12,.96))
			_edge.draw_rect(Rect2(at-Vector2(4,1),Vector2(8,2)),Color("ffbd47"))
			_edge.draw_rect(Rect2(at-Vector2(1,5),Vector2(2,10)),Color("ffe79e"))
			_edge.draw_rect(Rect2(at-Vector2(2,2),Vector2(4,4)),Color("fffde6"))
		elif action in [Action.RETREAT,Action.LEAVE]:
			var pulse := pow(maxf(0,sin(_clock*6.5)),4)
			_edge.draw_texture_rect(_glow,Rect2(pouch-Vector2(10,10),Vector2(20,20)),false,Color(1,.6,.12,pulse*.9))

func _draw_warning() -> void:
	if not body.visible: return
	if _line.is_finite():
		var hand := to_local(rig.hook_grip())
		var tip := hand.lerp(to_local(_line),clampf(_line_time/CAST,0,1))
		_warning.draw_line(hand,tip,Color("#291a28"),4)
		_warning.draw_line(hand,tip,Color("#f1ba73"),1.5)
		_warning.draw_set_transform(tip.round(),hand.angle_to_point(tip))
		var size := PlayerSide.HARDWARE_SIZE
		_warning.draw_texture_rect_region(PlayerSide.HARDWARE,Rect2(-size*.5,size),
			Rect2(Vector2((6 if _line_time>=CAST else 5)*size.x,0),size))
		_warning.draw_set_transform(Vector2.ZERO)
	if _call>0:
		var beacon := rig._body_art.position.round()+Vector2(0,-10)
		var flash := smoothstep(0,.14,_call)
		_warning.draw_texture_rect(_glow,Rect2(beacon-Vector2(16,16),Vector2(32,32)),false,Color(1,.33,.06,flash*.8))
		for side in [-1,1]:
			var tip := beacon+Vector2(side*(7+roundf((.46-_call)*17)),0)
			_warning.draw_rect(Rect2(tip,Vector2(3,2)),Color(1,.81,.48,flash))
