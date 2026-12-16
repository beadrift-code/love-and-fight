extends "res://tests/rivals_flow.gd"
## Inspect the same lightmap the scene uses, including in headless mode.
func _run() -> void:
	SaveSystem.save_path = "user://vision_%s.json"%OS.get_process_id()
	var world := TileWorld.new()
	add_child(world)
	world.setup_world(96,52,true,true,true)
	world.sight = TileWorld.MineSight.new()
	var sight := world.sight
	sight.lamp = false
	var observer := Vector2i(12,32)
	var lamp := Vector2i(50,32)
	var at := world.tile_to_world_center(lamp.x,lamp.y)
	world.set_tile(lamp.x,lamp.y,TileWorld.T_LANTERN)
	world.finish_generation()
	sight.update(world,world.tile_to_world_center(observer.x,observer.y),0.,false)
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	sight._build_mask(world,observer)
	_check(sight.sees(world,at) and sight._mask.get_pixelv(lamp-sight._region.position).r>.99,"Distant lit chamber remains visible in direct line of sight")
	var sample := world.get_tile_light_rgb(48,32)
	world.update_terraria_lighting(observer,Vector2i(40,32),Color.BLACK)
	_check(world.get_tile_light_rgb(48,32)==sample,"Walking with the lamp shuttered does not move static lighting")
	for y in world.height: world.set_tile(49,y,TileWorld.T_STONE)
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	_check(not sight.sees(world,at) and world.get_tile_light_rgb(49,32).r>.3 and world.get_tile_light_rgb(48,32).r==0,"One tile of stone blocks sight and diffuse light")
	world.set_tile(49,32,TileWorld.T_EMPTY)
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	_check(sight.sees(world,at) and world.get_tile_light_rgb(48,32).r>.3,"Opening the wall restores light without moving")
	world.set_tile(50,32,TileWorld.T_EMPTY)
	var target := world.tile_to_world_center(43,32)
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	var shadow := sight.exposure(world,target)
	_check(shadow<.7 and not sight.sees(world,target),"An unlit distant hunter stays concealed")
	world.set_actor_lights({},[Vector4(at.x,at.y,PI,1.)])
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	_check(sight.exposure(world,target)>shadow+.25 and sight.sees(world,target),"Patrol beam reveals a hunter with the lamp off")
	world.set_actor_lights({},[Vector4(at.x,at.y,0.,1.)])
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	_check(sight.exposure(world,target)==shadow and not sight.sees(world,target),"Turning the patrol away restores concealment")
	world.set_actor_lights({})
	world.add_dynamic_light(target,Color(1,.65,.35),.12)
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	_check(sight.sees(world,target) and world.patrol_beams.is_empty(),"Combat flash illuminates the passage independently")
	world._process(.13)
	world.update_terraria_lighting(observer,observer,Color.BLACK)
	_check(not sight.sees(world,target),"Flash leaves no residual light")
	world.queue_free()
	await _patrol()
	print("MINE VISION | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)

func _patrol() -> void:
	_build(11,"shallow",202699)
	for other in mine.entity_layer.get_children():
		if other is CaveEnemy: other.queue_free()
	var world := mine.tile_world
	world.sight.lamp = false
	mine.player.set_hotbar_slot(0)
	mine.player.position = Vector2(32.5,77.99)*16
	var at := Vector2(39.9,77.99)*16
	var body := CaveEnemy.spawn(mine.entity_layer,world,at,"mine_rogue",2)
	body.crew = 27
	var actor := preload("res://scripts/entities/mine_scavenger.gd").new()
	body.scavenger = actor
	body.add_child(actor)
	actor.begin(mine.rivals,{"origin":at,"role":actor.Role.BRIGAND,"crew":27,"site":mine.rivals.routes[0].site},body)
	world.rivals.append(body)
	actor._face = 1
	mine.rivals.refresh_lamps()
	mine._update_terraria_cave_lighting()
	_check(actor._sight(mine.player)==null,"Unlit player stays outside visual contact behind the patrol")
	actor._face = -1
	mine.rivals.refresh_lamps()
	mine._update_terraria_cave_lighting()
	_check(actor._sight(mine.player)==mine.player,"The actual scout acquires the player when its lamp turns")
	for y in range(74,78): world.set_tile(36,y,TileWorld.T_STONE)
	mine._update_terraria_cave_lighting()
	mine.rivals.refresh_lamps()
	_check(actor._sight(mine.player)==null and not world.patrol_beams.is_empty(),"A wall stops detection without extinguishing the patrol lamp")
	await _remove()
