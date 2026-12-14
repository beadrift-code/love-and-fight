extends Node2D
## Local noise, residents and finite nests. Never advances the loot or map RNG.
const Habit := preload("res://scripts/entities/mine_habit.gd")
const Harvest := preload("res://scripts/data/mine_harvest.gd")
const DENS := preload("res://assets/sprites/monsters/mine_dens.png")
const CELL := TileWorld.TILE_SIZE
const MAX_SAMPLES := 6
const PULSE := 1.15
var raid: AbyssRaidScene
var world: TileWorld
var rng := RandomNumberGenerator.new()
var dens: Array[Dictionary] = []
var residents: Array[CaveEnemy] = []
var alarm_count := 0
var spawned := 0
var samples := 0
var _elapsed := 0.0
var _rest := 0.0
var _danger := false

func start(scene: AbyssRaidScene) -> void:
	raid = scene
	world = scene.tile_world
	z_index = 1
	rng.seed = scene.raid_seed ^ 0x5287af
	_danger = GameState.has_raid_modifier("blood_moon")
	var counts := [0,0,0,0]
	# Try the edge of an existing service gallery first. The remaining
	# entrances are beside their species' natural spawn sites.
	for shelf in [[35,69,97,"cave_spider"],[78,30,94,"skeleton"],[130,34,69,"shadow_assassin"],[166,64,97,"abyss_shieldbearer"]]:
		var row: int = shelf[0]
		var tier := raid._depth_tier_for_ty(row)
		var span: int = shelf[2]-shelf[1]+1
		var offset := posmod(raid.raid_seed ^ (row*271),span)
		for i in span:
			var cell := Vector2i(shelf[1]+(offset+i)%span,row)
			if _place_near(cell,shelf[3],tier,2):
				counts[tier] += 1
				break
	for node in raid.entity_layer.get_children():
		if not node is CaveEnemy or not Harvest.SOURCES.has(node.kind): continue
		var mob := node as CaveEnemy
		var tier := mob.depth_tier
		if counts[tier] < [0,4,6,7][tier] and _place_near(world.world_to_tile(mob.position),mob.kind,tier): counts[tier] += 1
		join(mob)
	world.topology_changed.connect(_on_change)

static func mutation_rate(tier: int, day: int, danger: bool) -> float:
	if day < 4: return 0.0
	if tier == 1: return 0.012 if day >= 7 else 0.0
	if danger: return 0.15
	return 0.10 if tier >= 3 else 0.05

func join(mob: CaveEnemy, reinforcement := false) -> void:
	if mob.habit != null or mob.is_boss() or mob.is_split_child or mob.crew > 0: return
	var mutation := 0
	if not reinforcement and rng.randf() < mutation_rate(mob.depth_tier,GameState.day,_danger):
		mutation = rng.randi_range(1,6)
		if mob.kind=="spore_bomber" and mutation in [1,4]: mutation = 2
	var behaviour := Habit.new()
	mob.habit = behaviour
	mob.add_child(behaviour)
	residents.append(mob)
	behaviour.start(self,mob,mutation,reinforcement)

func _clear(cell: Vector2i) -> bool:
	if not world.is_solid(cell.x,cell.y) and not world.is_platform(cell.x,cell.y): return false
	if world.get_tile(cell.x,cell.y) in [TileWorld.T_BEDROCK, TileWorld.T_MANOR_BRICK]: return false
	for dx in [-1,0,1]:
		for dy in range(1,4):
			if world.is_solid(cell.x+dx,cell.y-dy): return false
	return true

func _place_near(origin: Vector2i, kind: String, tier: int, margin := 5) -> bool:
	for dx in ([0] if margin==2 else [0,-2,2,-4,4]):
		for dy in range(-1,margin):
			var cell := origin+Vector2i(dx,dy)
			if not _clear(cell) or raid._is_in_safe_zone(cell.x,cell.y-1) or raid._is_in_safe_zone(cell.x,cell.y): continue
			if raid._depth_tier_for_ty(cell.y)!=tier: continue
			if world.get_tile(cell.x,cell.y-1)==TileWorld.T_ROPE: continue
			var at := world.tile_to_world_center(cell.x,cell.y)-Vector2(0,CELL*.5)
			if _reserved(at): continue
			var skin := 0
			match kind:
				"cave_spider": skin = 1
				"skeleton","sniper_skeleton","mimic": skin = 2
				"spore_bomber","slime": skin = 3
				"crimson_warlock","shadow_assassin","abyss_shieldbearer","lava_golem": skin = 4
			var spr := Sprite2D.new()
			spr.texture = DENS
			spr.hframes = 6
			spr.frame = skin
			spr.position = at
			spr.offset.y = -28
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(spr)
			var hatch := kind
			if hatch in ["mimic","sniper_skeleton"]: hatch = "skeleton"
			if skin == 4: hatch = "shadow_assassin" if kind=="shadow_assassin" else "abyss_shieldbearer"
			dens.append({"at":at,"cell":cell,"sprite":spr,"kind":hatch,"tier":tier,
				"heat":0.0,"pulse":0.0,"rest":0.0,"spent":false,"source":at})
			return true
	return false

func _reserved(at: Vector2) -> bool:
	if raid.rivals!=null:
		for plan in raid.rivals.routes:
			if at.distance_to(plan.origin)<70: return true
	if raid._power_pos.distance_to(at)<58: return true
	for den in dens:
		if at.distance_to(den.at) < 202: return true
	for exit in raid.extractions:
		if at.distance_to(exit.pos) < 130: return true
	for gate: Dictionary in raid._boss_gates.values():
		if at.distance_to(gate.pos) < 116: return true
	for chest in raid.chests:
		if at.distance_to(chest.pos) < 64: return true
	return false

func _draw() -> void:
	# The amber chip embedded directly in the mineable support identifies
	# the tile. Drawn at the same world scale as the cracks in the rock.
	for den in dens:
		if den.spent or not den.sprite.visible: continue
		var at: Vector2 = den.at
		var phase := _elapsed*4.0 if den.pulse<=0 else _elapsed*21.0
		var glow := Color("ffda85") if den.pulse<=0 else Color("ff8c74")
		draw_rect(Rect2(at-Vector2(6,2),Vector2(12,5)),Color("49343a"))
		draw_rect(Rect2(at-Vector2(3,1),Vector2(6,6)),Color("935445"))
		draw_rect(Rect2(at-Vector2(2,0),Vector2(4,3)),glow)
		for side in [-1,1]:
			var spark := at+Vector2(side*roundf(8+sin(phase)*2),-roundf(9+cos(phase)*3))
			draw_rect(Rect2(spark,Vector2(2,2)),glow)

func _pulse_light(den: Dictionary, active: bool) -> void:
	var cell: Vector2i = den.cell+Vector2i.UP
	if active:
		if world._fixture_lights.has(cell): return
		den.bright = true
		world.set_fixture_light(cell,Color(.87,.39,.18))
	elif den.get("bright",false):
		den.bright = false
		world._fixture_lights.erase(cell)
		world._dirty_lighting(cell)

func _on_change(cell: Vector2i) -> void:
	for den in dens:
		if cell != den.cell or world.is_solid(cell.x,cell.y) or world.is_platform(cell.x,cell.y): continue
		if not den.spent:
			AudioManager.play_sfx_at("sfx_crate_smash",den.at,-6.0,.08,280)
			Fx.play_vfx(self,"poof",den.at-Vector2(0,12),.46)
			_quiet(den.at,18.0)
		den.spent = true
		den.sprite.hide()

func hear(at: Vector2, radius: float) -> void:
	if raid._arena != null or raid.raid_finished or _rest > 0: return
	var tile := world.world_to_tile(at)
	if raid._is_in_safe_zone(tile.x,tile.y): return
	for den in dens:
		if den.spent or den.rest>0 or den.pulse>0: continue
		var distance := at.distance_to(den.at)
		var reach := clampf(radius+70.0,85.0,350.0)
		if distance >= reach: continue
		var open := world.first_wall(den.at-Vector2(0,14),at-Vector2(0,9))==TileWorld.NO_WALL
		var weight := clampf(radius/142.0,.22,1.25)*(1.0-.52*distance/reach)
		den.heat += weight if open else weight*.24
		den.source = at
		if den.heat >= (1.65 if den.tier==1 else 1.15):
			den.pulse = PULSE
			_pulse_light(den,true)
			alarm_count += 1
			AudioManager.play_sfx_at("sfx_beast_coil",den.at,-5.0,.04,370.0)
			break

func _quiet(at: Vector2, duration: float) -> void:
	for den in dens:
		if not den.spent and at.distance_to(den.at)<190:
			den.heat = 0.0
			den.pulse = 0.0
			_pulse_light(den,false)
			den.rest = maxf(den.rest,duration)

func fallen(mob: CaveEnemy, credited: bool) -> void:
	residents.erase(mob)
	_quiet(mob.position,12.0)
	if not credited or samples>=MAX_SAMPLES or mob.is_split_child: return
	if mob.habit.mutation==0 and rng.randf() > [.0,.23,.27,.31][mob.depth_tier]: return
	samples += 1
	var item := "harvest_"+str(Harvest.SOURCES[mob.kind][0])
	WorldDrop.spawn(raid.entity_layer,world,mob.position-Vector2(0,9),item)

func _can_arrive(at: Vector2) -> bool:
	var distance := raid.player.position.distance_to(at)
	if distance < 95.0 or distance > 390.0 or _rest>0: return false
	if raid.rivals!=null and raid.rivals.contest_near(raid.player.position): return false
	var count := 0
	for actor in residents:
		if is_instance_valid(actor) and actor.hp>0 and actor.position.distance_to(raid.player.position)<184:
			count += 1
	return count < 3

func tick(dt: float) -> void:
	if raid._arena!=null or raid._arena_switching or raid.raid_finished: return
	_elapsed += dt
	queue_redraw()
	_rest = maxf(0.0,_rest-dt)
	var tile := world.world_to_tile(raid.player.position)
	var safe := raid._is_in_safe_zone(tile.x,tile.y) or raid._on_exit_platform(raid.player.position)
	for den in dens:
		if den.spent: continue
		den.rest = maxf(0,den.rest-dt)
		den.heat = maxf(0,den.heat-dt*.083)
		var spr: Sprite2D = den.sprite
		var at: Vector2 = den.at
		var pulse: float = den.pulse
		spr.visible = world.sight==null or world.sight.sees(world,at-Vector2(0,15),3.0)
		spr.position = at+Vector2(roundf(sin(_elapsed*43.0)*1.8),0) if pulse>0 else at
		spr.modulate = Color(1.6,1.04,.83) if pulse>0 else Color.WHITE.lerp(Color(1.4,1.1,.94),minf(1.0,den.heat*.8))
		if pulse<=0: continue
		den.pulse = maxf(0,pulse-dt)
		if den.pulse>0: continue
		_pulse_light(den,false)
		den.heat = 0.0
		den.rest = 6.0
		if safe or not _clear(den.cell) or not _can_arrive(at): continue
		den.spent = true
		spr.position = at
		spr.hide()
		_rest = 12.0
		var mob := CaveEnemy.spawn(raid.entity_layer,world,at-Vector2(0,2),den.kind,den.tier)
		join(mob,true)
		mob.on_noise_heard(den.source,480)
		mob._act_cd = maxf(.72,mob._act_cd)
		AudioManager.play_sfx_at("sfx_crate_smash",at,-7,.08,340)
		Fx.play_vfx(self,"poof",at-Vector2(0,14),.5)
		spawned += 1
