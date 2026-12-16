extends "res://tests/rivals_flow.gd"
const Fluid := preload("res://scripts/world/mine_liquids.gd")
var w: TileWorld
var f: Fluid

func _amount() -> int:
	var mass := 0
	for units: int in f.levels.values(): mass+=absi(units)
	return mass

func _settle(n: int) -> void:
	for i in n: f.step()

func _box() -> void:
	for at: Vector2i in f.levels.keys(): f.set_level(at,0)
	for x in range(41,56):
		for y in range(24,33):
			w.set_tile(x,y,TileWorld.T_STONE if x in [41,55] or y==32 else TileWorld.T_EMPTY)

func _gravity(signum: int) -> void:
	_box()
	for x in range(44,52):
		w.set_tile(x,27,TileWorld.T_STONE)
		w.set_tile(x,29,TileWorld.T_PLATFORM)
		if x in [44,51]:
			w.set_tile(x,26,TileWorld.T_STONE)
			w.set_tile(x,25,TileWorld.T_STONE)
		else:
			f.set_level(Vector2i(x,26),64*signum)
			f.set_level(Vector2i(x,25),48*signum)
	var mass := _amount()
	_settle(6)
	_check(f._active.is_empty(),"Closed pool goes to sleep")
	_check(not w.damage_tile(47,27,5,1).broken and f._active.is_empty(),"Crack does not drain")
	_check(w.damage_tile(47,27,80,1).broken,"Normal mining releases flow")
	f.step()
	_check((f.level(Vector2i(47,27))!=0)==(signum>0),"Lava advances more slowly than water")
	_settle(360)
	_check(_amount()==mass,"Conserve volume through falling and spreading")
	_check(absi(f.level(Vector2i(48,31)))>=36 and absi(f.level(Vector2i(52,31)))>=36,"Pool spreads below one-way platform")
	_check(w.liquid_lights.has(Vector2i(48,31))==(signum<0) and not w.liquid_lights.has(Vector2i(47,27)),"Only lava emits light and it moves with the stream")
	w.set_tile(47,31,TileWorld.T_STONE)
	_check(_amount()==mass and f.level(Vector2i(47,31))==0,"Moving boundary displaces volume")
	# Leave a known drain below the blast, independent of the seeded floor.
	for y in range(33,37):
		w.set_tile(47,y,TileWorld.T_EMPTY)
		w.set_tile(46,y,TileWorld.T_STONE)
		w.set_tile(48,y,TileWorld.T_STONE)
	w.set_tile(47,37,TileWorld.T_STONE)
	w.explode_at(w.tile_to_world_center(47,31),1.2,3)
	_settle(60)
	_check(_amount()==mass and absi(f.level(Vector2i(47,36)))>0 and not w.is_solid(47,32),"Blast reopens drainage")

func _pipe() -> void:
	_box()
	for x in range(43,54):
		for y in range(25,31): w.set_tile(x,y,TileWorld.T_STONE)
	for x in range(42,55): f.set_level(Vector2i(x,31),64)
	for y in range(26,31): f.set_level(Vector2i(42,y),64)
	var mass := _amount()
	_settle(180)
	_check(absi(f.level(Vector2i(42,28))-32)<=1 and absi(f.level(Vector2i(54,28))-32)<=1,"Connected chambers equalise through a submerged tunnel")
	_check(_amount()==mass and f._active.is_empty(),"Pressure reaches rest without creating liquid")

func _lights() -> void:
	# An isolated chamber keeps the measurements independent of ambient plants.
	var chamber := TileWorld.new()
	add_child(chamber)
	chamber.setup_world(36,32,true,true,true)
	chamber.finish_generation()
	var light := Fluid.new()
	light.install(chamber)
	var origin := Vector2i(18,24)
	var lens := chamber.tile_to_world_center(18,24)
	var dim := Color(.14,.15,.18)
	chamber.set_personal_lights(TileWorld.NO_WALL,lens,Vector2.RIGHT,.45)
	chamber.update_terraria_lighting(origin,origin,dim,1)
	var bright := chamber.get_tile_light_rgb(23,24)
	_check(bright.r>.80 and chamber.get_tile_light_rgb(13,24).r<.25,"Front beam and dim back")
	chamber.set_personal_lights(TileWorld.NO_WALL,lens,Vector2.LEFT,.45)
	chamber.update_terraria_lighting(origin,origin,dim,1)
	_check(chamber.get_tile_light_rgb(23,24).r<.25 and chamber.get_tile_light_rgb(13,24).r>.80,"Facing change clears old beam")
	chamber.set_tile(16,24,TileWorld.T_STONE)
	chamber.update_terraria_lighting(origin,origin,dim,1)
	_check(chamber.get_tile_light_rgb(16,24).r>.80 and chamber.get_tile_light_rgb(13,24).r<.25,"Light stops at first rock")
	chamber.set_personal_lights(TileWorld.NO_WALL,lens,Vector2.RIGHT,0)
	chamber.update_terraria_lighting(origin,origin,dim,1)
	var dark := chamber.get_tile_light_rgb(23,24)
	light.set_level(Vector2i(23,24),64)
	chamber.update_terraria_lighting(origin,origin,dim,1)
	_check(chamber.get_tile_light_rgb(23,24)==dark,"Water contributes no light in darkness")
	light.set_level(Vector2i(23,24),-64)
	chamber.update_terraria_lighting(origin,origin,dim,1)
	var bounce := chamber.get_tile_light_rgb(22,24)
	_check(bounce.r>.85 and bounce.r>bounce.b*2.,"Red light falls onto neighbouring tile")
	light.set_level(Vector2i(24,24),64)
	light._quench(Vector2i(23,24),Vector2i(24,24))
	chamber.update_terraria_lighting(origin,origin,dim,1)
	_check(chamber.get_tile_light_rgb(22,24).r<.25,"Extinguishing lava removes bounce")
	chamber.free()


func _actors() -> void:
	_box()
	var p := mine.player
	p.position = Vector2(48.5,32)*16
	var mob := CaveEnemy.spawn(mine.entity_layer,w,Vector2(50.5,32)*16,"skeleton")
	var golem := CaveEnemy.spawn(mine.entity_layer,w,Vector2(52.5,32)*16,"lava_golem")
	var health := GameState.hp
	var initial := mob.hp
	for x in range(42,55):
		for y in range(29,32): f.set_level(Vector2i(x,y),64)
	p.velocity = Vector2(144,480)
	p._apply_liquid(.016,false,false)
	_check(p._immersion==3 and p.velocity.y<40 and p.velocity.x<144,"Drag, buoyancy and fall protection")
	p._resolve_landing(GameState.get_accessory_modifiers())
	_check(health==GameState.hp,"No fall damage in deep water")
	p._apply_liquid(.016,true,false)
	_check(p.velocity.y< -150,"Swim out")
	mob.burn_t = 2
	mob._liquid_contact(.016)
	_check(mob.burn_t==0 and mob._liquid_depth>1,"Water extinguishes enemy")
	for at: Vector2i in f.levels: f.set_level(at,-64)
	p._apply_liquid(.016,false,false)
	var heated := GameState.hp
	p._apply_liquid(.016,false,false)
	_check(heated<health and heated==GameState.hp,"Bounded heat ticks")
	mob._liquid_contact(.016)
	golem._liquid_contact(.016)
	_check(mob.hp<initial and golem.hp==golem.max_hp,"Lava burns enemy but native golem resists")
	f.set_level(Vector2i(47,31),64)
	f._quench(Vector2i(48,31),Vector2i(47,31))
	_check(not w.is_solid(48,31),"Never entomb actor")
	_box()
	w.set_tile(44,31,TileWorld.T_ROPE)
	f.set_level(Vector2i(44,31),-64)
	f.set_level(Vector2i(45,31),64)
	_settle(4)
	_check(w.get_tile(44,31)==TileWorld.T_ROPE,"Rope survives cooling")
	_box()
	f.set_level(Vector2i(42,31),-64)
	f.set_level(Vector2i(43,31),64)
	_settle(6)
	_check(w.is_solid(42,31) and not w.liquid_lights.has(Vector2i(42,31)),"Cold contact creates non-luminous rock")
	_check(w.damage_tile(42,31,50,1).broken,"Crust can be mined with starting pick")

func _run() -> void:
	SaveSystem.save_path="user://fluids_%d.json"%OS.get_process_id()
	for site in [202699,461406,416333,1709,460541,12474,98063,77526,3304]:
		_build(11,["shallow","crypt","abyss"][site%3],site)
		w=mine.tile_world
		f=w.liquids
		var mass := _amount()
		var before := f.levels.duplicate()
		_settle(24)
		_check(_amount()==mass and f.levels==before and f._active.is_empty(),"Settled on generation %d"%site)
		var bands := [false,false,false]
		var safe := true
		for at: Vector2i in f.levels:
			if w.is_solid(at.x,at.y) or mine._is_in_safe_zone(at.x,at.y): safe=false
			if f.level(at)<0: bands[2]=true
			else: bands[0 if at.y<60 else 1]=true
		_check(not bands.has(false) and safe,"Wet strata and safe entry %d"%site)
		if site==202699:
			_gravity(1)
			_gravity(-1)
			_pipe()
			_lights()
			_actors()
		await _remove()
	print("LIQUIDS | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)
