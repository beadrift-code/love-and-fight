extends Node2D
## Per-resident behaviour. The parent owns all damage, locks, and attack clocks.
enum Mutation { NONE, BLOOD, CRYSTAL, WRAITH, FUNGUS, VETERAN, RAGE }
const CRESTS := preload("res://assets/sprites/monsters/mutation_mantles.png")
const ORES := [TileWorld.T_ORE_COPPER,TileWorld.T_ORE_IRON,TileWorld.T_ORE_MITHRIL,TileWorld.T_ORE_GOLD]
var mine: Node2D
var body: CaveEnemy
var world: TileWorld
var home: Vector2
var mutation := Mutation.NONE
var resting := false
var shell := 0
var stomach: ItemInstance
var _crest: Sprite2D
var _post := Vector2.INF
var _escort: CaveEnemy
var _time := 0.0
var _poll := 0.0
var _cool := 0.0
var _mend := 0.0
var _shimmer := 0.0
var _search := false
var _webbed := false
var _watch := 0.0

func start(manager: Node2D, mob: CaveEnemy, affix: int, active: bool) -> void:
	mine = manager
	body = mob
	world = mob.tile_world
	home = mob.position
	z_index = 4
	_time = fposmod(home.x*.032,3.0)
	_poll = fposmod(home.y*.015,.25)
	if not active:
		match body.kind:
			"bat": _roost()
			"lava_golem","cave_spider": resting = true
			"goblin_bomber","sniper_skeleton": _find_post()
	mutation = affix as Mutation
	if mutation!=Mutation.NONE:
		_crest = Sprite2D.new()
		_crest.texture = CRESTS
		_crest.hframes = 6
		_crest.frame = mutation-1
		_crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_crest.scale = Vector2.ONE*clampf(mob.hit_radius/16.0,.68,1.23)
		_crest.position.y = mob._rest_y
		add_child(_crest)
		if mutation==Mutation.CRYSTAL: shell = maxi(6,roundi(body.max_hp*.27))

func _roost() -> void:
	var tile := world.world_to_tile(home)
	for dy in range(1,9):
		if world.is_solid(tile.x,tile.y-dy):
			var at := world.tile_to_world_center(tile.x,tile.y-dy)+Vector2(0,27)
			if at.y>home.y or world.is_solid(tile.x,tile.y-dy+2): return
			body.position = at
			home = at
			_post = Vector2(tile.x,tile.y-dy)
			resting = true
			return

func _find_post() -> void:
	var t := world.world_to_tile(home)
	var best := 0.0
	for dx in range(-5,6):
		for dy in range(-3,4):
			if body.kind=="goblin_bomber":
				if world.get_tile(t.x+dx,t.y+dy) not in ORES: continue
				var rank := 12.0-absf(dx)-absf(dy)
				if rank > best:
					_post = world.tile_to_world_center(t.x+dx,t.y+dy)
					best = rank
			elif dy<=0 and absi(dx)<=3 and world.is_solid(t.x+dx,t.y+dy):
				if world.is_solid(t.x+dx,t.y+dy-1) or world.is_solid(t.x+dx,t.y+dy-2): continue
				var rank := -float(dy)*3.0-absf(dx)
				if rank>best:
					best = rank
					_post = world.tile_to_world_center(t.x+dx,t.y+dy)-Vector2(0,8)
	if body.kind=="goblin_bomber" and not _post.is_finite():
		for site in mine.raid.chests:
			if home.distance_to(site.pos)<90: _post = site.pos; break

func wake(share := false) -> void:
	if not resting: return
	resting = false
	body._spr.flip_v = false
	body._act_cd = maxf(body._act_cd,.48)
	_sound("sfx_bat_wing" if body.kind=="bat" else ("sfx_mine_break" if body.kind=="lava_golem" else "sfx_beast_coil"))
	if body.kind=="cave_spider" and not _webbed and body.is_on_floor():
		_webbed = true
		body._leave_pounce_web(body.position)
	if share and body.kind=="bat":
		for peer: CaveEnemy in mine.residents:
			if not is_instance_valid(peer) or peer==body or peer.kind!="bat" or peer.position.distance_to(body.position)>95: continue
			if world.first_wall(body.position-Vector2(0,8),peer.position-Vector2(0,8))==TileWorld.NO_WALL:
				peer.habit.wake()
				peer._act_cd = maxf(peer._act_cd,.85)

func heard(at: Vector2, radius: float) -> void:
	var d := at.distance_to(body.position)
	if resting and (body.kind!="lava_golem" or (radius>=105 and d<150) or d<43): wake(true)

func _sound(id: String) -> void:
	AudioManager.play_sfx_at(id,body.position,-9.0,.06,300)

func _eat() -> void:
	if stomach!=null: return
	for node in get_tree().get_nodes_in_group("fallen_ore"):
		var drop := node as WorldDrop
		if drop.tile_world!=world or drop.is_queued_for_deletion() or not drop._grounded: continue
		if body.position.distance_to(drop.position)>26 or not drop._found_in_raid: continue
		if drop._original==null or drop._original.issued or drop._original.insured: continue
		if mine.raid.rivals!=null and mine.raid.rivals.protected(drop._original): continue
		if world.first_wall(body.position-Vector2(0,6),drop.position)!=TileWorld.NO_WALL: continue
		stomach = drop._original
		drop.queue_free()
		_sound("sfx_devour")
		return

func _find_escort() -> void:
	var best := 152.0
	_escort = null
	for peer: CaveEnemy in mine.residents:
		if not is_instance_valid(peer) or peer.hp<=0 or peer.kind not in ["sniper_skeleton","crimson_warlock","goblin_bomber"]: continue
		var distance := body.position.distance_to(peer.position)
		if distance<best and absf(body.position.y-peer.position.y)<55 and world.can_reach_enemy(body.position-Vector2(0,12),peer):
			best = distance
			_escort = peer

func consider(target: CharacterBody2D, dt: float) -> CharacterBody2D:
	_time += dt
	_cool = maxf(0,_cool-dt)
	_shimmer = maxf(0,_shimmer-dt)
	_poll -= dt
	if _poll <= 0:
		_poll = .28
		if body.kind=="slime": _eat()
		if body.kind=="abyss_shieldbearer": _find_escort()
	if mutation==Mutation.FUNGUS and body.hp < body.max_hp:
		_mend += dt
		if _mend>=3.8 and _cool<=0:
			_mend = 0.0
			_heal(.045)
	elif mutation==Mutation.RAGE and body.hp*3<=body.max_hp and body._act_cd>0:
		body._act_cd -= dt*.38
	var distance := body.position.distance_to(target.position) if target!=null else INF
	if resting:
		var disturbed := distance<50
		match body.kind:
			"bat":
				disturbed = disturbed or not world.is_solid(int(_post.x),int(_post.y)) or (target!=null and distance<136 and (target is CaveEnemy or world.sight.lamp or world.sight.carrying_flame))
			"cave_spider": disturbed = distance<86
			"lava_golem": disturbed = distance<65 or (distance<128 and absf(target.velocity.y)>205)
		if disturbed: wake(true)
	if body.kind=="shadow_assassin" and target==null:
		_watch = 0
		_search = false
	if body.kind=="shadow_assassin" and target is PlayerSide and body._telegraph_t<=0:
		var busy: bool = target.med_timer>0 or not mine.raid._open_chest.is_empty()
		if busy and not _search:
			body._act_cd = minf(body._act_cd,.24)
			_sound("sfx_beast_coil")
		_search = busy
		if not busy and distance>105 and body.alert_timer<=0 and _watch<1.1:
			_watch += dt
			body._act_cd = maxf(body._act_cd,.18)
			body._spr.modulate = Color(.66,.63,.85,.76)
	if body.kind=="skeleton" and body.position.distance_to(home)>146 and distance>54 and body._telegraph_t<=0: return null
	return target

func hold(dt: float) -> void:
	body.velocity.x = 0
	if body.kind!="bat":
		body.velocity.y = minf(320,body.velocity.y+660*dt)
		body.move_and_slide()
	else:
		body.velocity = Vector2.ZERO
	body._combat_art(CaveEnemy.Pose.REST)

# Let the weapon clear the hunter's silhouette after contact. Never step
# backwards off a ledge or cross through someone who just dodged behind us.
func release_step(target: CharacterBody2D) -> float:
	if target==null or absf(body.position.x-home.x)>190: return 0.0
	var back := 1 if body._spr.flip_h else -1
	var distance := (body.position.x-target.position.x)*back
	if distance<0 or distance>body.hit_radius+19: return 0.0
	var foot := world.world_to_tile(body.position+Vector2(back*13,4))
	if world.is_solid(foot.x,foot.y-1) or world.is_solid(foot.x,foot.y-2): return 0.0
	if not world.is_solid(foot.x,foot.y) and not world.is_platform(foot.x,foot.y): return 0.0
	return back*57.0

func steer(target: CharacterBody2D, dt: float) -> void:
	if body._telegraph_t>0 or body._bat_windup>0 or body._hop_attacking or body._fuse_t>0 or body._bat_dive>0 or body._strike_pose>0 or body._recover_left>0 or body._knockback_t>0: return
	var x := body.position.x
	var direction := signf(target.position.x-x) if target!=null else 0.0
	var range_x := absf(target.position.x-x) if target!=null else INF
	var wish := INF
	match body.kind:
		"skeleton":
			if target==null and (absf(home.x-x)>46 or body.alert_timer<=0):
				wish = clampf((home.x+sin(_time*.84)*30-x)*2.4,-54,54)
		"sniper_skeleton":
			if target==null and _post.is_finite() and body.alert_timer<=0:
				wish = clampf((_post.x-x)*3,-56,56)
				if body.is_on_floor() and _post.y<body.position.y-8 and absf(_post.x-x)<56: body.velocity.y = -247
			elif target!=null and range_x>103: wish = 0
		"goblin_bomber":
			if target==null and _post.is_finite() and body.alert_timer<=0:
				wish = clampf((_post.x-x)*2,-45,45)
			elif target!=null and (body.hp*3<body.max_hp or range_x<92):
				wish = -direction*86
		"abyss_shieldbearer":
			if is_instance_valid(_escort) and _escort.hp>0 and range_x>45:
				wish = clampf((_escort.position.x+direction*36-x)*2.3,-66,66)
		"shadow_assassin":
			if target!=null and _watch<1.1 and range_x>105 and not _search: wish = direction*22
		"cave_spider":
			if target==null and body.alert_timer<=0: wish = clampf((home.x-x)*2.0,-48,48)
			elif target!=null and range_x>74: wish = 0
		"crimson_warlock":
			if target!=null and range_x<96: wish = -direction*95
	if _shimmer>0 and mutation==Mutation.WRAITH: wish = -direction*158.0
	if is_finite(wish):
		body.velocity.x = move_toward(body.velocity.x,wish,dt*780)
		if target==null and absf(body.velocity.x)>5: body._spr.flip_h = body.velocity.x<0
	elif mutation==Mutation.RAGE and body.hp*3<=body.max_hp and absf(body.velocity.x)>25:
		body.velocity.x = clampf(body.velocity.x*1.15,-121,121)
	if body.kind not in ["bat","crimson_warlock"] and body.is_on_floor() and body.velocity.y>=0 and absf(body.velocity.x)>8:
		var foot := world.world_to_tile(body.position+Vector2(signf(body.velocity.x)*11,3))
		if not world.is_solid(foot.x,foot.y) and not world.is_platform(foot.x,foot.y) and not world.is_solid(foot.x,foot.y+1): body.velocity.x = 0

func pose(frame: int) -> void:
	var sprite := body._spr
	var breath := sin(_time*3.5)
	if resting:
		if body.kind=="bat":
			sprite.flip_v = true
			sprite.scale.x *= .74
			sprite.rotation = .06*breath
		else:
			sprite.scale *= Vector2(1.09,.64+.035*breath)
			sprite.position.y = roundf(body._rest_y*.65)
			sprite.modulate = Color(.65,.63,.73)
	elif body.dormant_mimic:
		var twitch := pow(maxf(0,cos(_time*2.4)),9)
		sprite.scale.y *= 1+.13*twitch
		sprite.position.y -= roundf(2*twitch)
	elif frame<=CaveEnemy.Pose.WALK_C and body.kind=="goblin_bomber" and _post.is_finite() and body.position.distance_to(_post)<32 and body.quarry==null:
		sprite.rotation = (.18+.14*breath)*(-1 if sprite.flip_h else 1)
	if stomach!=null: sprite.modulate = Color(1.43,1.05,.76)
	if _crest!=null:
		_crest.position = sprite.position+Vector2(0,roundf(breath))
		_crest.flip_h = sprite.flip_h
		_crest.visible = not body.dormant_mimic and (mutation!=Mutation.CRYSTAL or shell>0)
		_crest.modulate.a = .86+breath*.12
		if mutation==Mutation.WRAITH and _shimmer>0: sprite.modulate = Color(.69,.85,1.5,.48)
		if mutation==Mutation.RAGE and body.hp*3<=body.max_hp: sprite.modulate = Color(1.5,.74,.55)
	if body.dormant_mimic or stomach!=null or _crest!=null: queue_redraw()

func _draw() -> void:
	if body.dormant_mimic and cos(_time*2.4)>.86:
		for tooth in [-5,-1,4]:
			draw_rect(Rect2(tooth,-11,2,3),Color("#fff2cd"))
	if stomach!=null:
		draw_rect(Rect2(-3,-10,7,5),Color("#89483b"))
		draw_rect(Rect2(-2,-10,4,2),Color("#f6c58a"))
	if mutation==Mutation.WRAITH and _shimmer>0:
		for i in range(1,4):
			var spr := body._spr
			var size := spr.texture.get_size()/Vector2(spr.hframes,spr.vframes)
			var dst := Rect2(spr.position-Vector2(body.velocity.x*.04*i,0)-size*spr.scale*.5,size*spr.scale)
			if spr.flip_h: dst.size.x *= -1
			draw_texture_rect_region(spr.texture,dst,Rect2(Vector2(spr.frame_coords)*size,size),Color(.6,.76,1.5,.15*_shimmer/.4))

func intercept(damage: int, execution: bool, front: bool) -> int:
	wake()
	if mutation==Mutation.FUNGUS: _cool = 2.4
	if execution or damage<=0: return damage
	match mutation:
		Mutation.CRYSTAL:
			if shell<=0: return damage
			var caught := mini(shell,damage)
			shell -= caught
			if shell==0:
				_crest.hide()
				_sound("sfx_armor_break")
				Fx.play_vfx(body.get_parent(),"poof",body.position-Vector2(0,12),.35)
			return damage-caught
		Mutation.VETERAN:
			if front and _cool<=0 and body._recover_left<=0 and body.vulnerable_t<=0:
				_cool = 4.5
				body._act_cd = minf(body._act_cd,.26)
				_sound("sfx_plate_fail")
				return maxi(1,damage/2)
		Mutation.WRAITH:
			if _cool<=0:
				_cool = 4.0
				_shimmer = .55
				body._act_cd = maxf(body._act_cd,.55)
	return damage

func landed() -> void:
	if mutation==Mutation.BLOOD and _cool<=0 and body.hp>0:
		_cool = 1.5
		_heal(.09)

func _heal(fraction: float) -> void:
	var amount := mini(body.max_hp-body.hp,maxi(1,roundi(body.max_hp*fraction)))
	if amount<=0: return
	body.hp += amount
	if body.visible: CombatReadout.pop(body,&"heal",amount,CombatMarks.MINT)

func fungal() -> bool:
	return mutation==Mutation.FUNGUS

func fallen(credited: bool) -> void:
	if stomach!=null:
		var drop := WorldDrop.spawn(body.get_parent(),world,body.position-Vector2(0,9),stomach.def_id,stomach.count,stomach,stomach.raid_count>0)
		drop._waiting_for_player_to_leave = false
		stomach = null
	mine.fallen(body,credited)
