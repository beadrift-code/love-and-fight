extends "res://tests/rivals_flow.gd"
## Exercise generation, material pairing, mining and light ownership on live maps.
const Galleries := preload("res://scripts/world/mine_galleries.gd")

func _run() -> void:
	SaveSystem.save_path = "user://gallery_ecology_%s.json"%OS.get_process_id()
	var variants := [{},{},{}]
	for map_seed in [202699,461406,416333,1709,460541,12474,98063,77526,3304]:
		var route: String = ["shallow","crypt","abyss"][map_seed%3]
		_build(23,route,map_seed)
		var w := mine.tile_world
		_check(w.natural_cuts.is_empty(),"No pending gallery edits")
		for tier in 3:
			var hall: Vector4i = Galleries.HALLS[tier]
			var space := 0
			var heights: Array[int] = []
			var colonies := 0
			var longest_drop := 0
			var gap := 0
			for x in range(hall.x-hall.z+3,hall.x+hall.z-2):
				var height := 0
				var ground := false
				for y in range(hall.y-hall.w,hall.y+5):
					if not w.is_solid(x,y) and y<hall.y: height+=1
					if y>=hall.y-2 and (w.is_platform(x,y) or w.is_solid(x,y) or w.get_tile(x,y)==TileWorld.T_ROPE): ground=true
					if w.growth_lights.has(Vector2i(x,y)): colonies+=1
				gap=0 if ground else gap+1
				longest_drop=maxi(gap,longest_drop)
				heights.append(height)
				space+=height
			variants[tier][hash(heights)]=true
			var label := "%d / %s" % [map_seed,Galleries.NAMES[tier]]
			_check(space>hall.z*hall.w,"Broad open crossing "+label)
			_check(longest_drop<=3,"No unbroken falls on the crossing "+label)
			_check(colonies>0,"Living light source "+label)
		var cell: Vector2i = w.growth_lights.keys()[0]
		w.set_tile(cell.x,cell.y+1,TileWorld.T_EMPTY)
		_check(not w.growth_lights.has(cell) and not mine._growth.colonies.has(cell),"Excavation removes both light and colony")
		await _remove()
	for samples in variants: _check(samples.size()>=6,"Cave arches vary with seed")
	print("GALLERIES | %d checks | %d failures"%[_checks,_failures])
	await AudioManager.quit_game(1 if _failures else 0)
