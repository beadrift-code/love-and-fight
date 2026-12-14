extends Node2D
## Native Godot art proof. No world events, input, inventory or saves.
const Habit := preload("res://scripts/entities/mine_habit.gd")
const Habitat := preload("res://scripts/world/mine_ecology.gd")
const Harvest := preload("res://scripts/data/mine_harvest.gd")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var idx := 0
	for id: String in Harvest.items():
		var center := Vector2(70+idx%6*100,198+idx/6*89)
		var art := Sprite2D.new()
		art.texture = InventorySkin.item_preview(id)
		art.position = center
		art.scale = Vector2.ONE*.5
		add_child(art)
		var small := Sprite2D.new()
		small.texture = InventorySkin.item_icon(id)
		small.position = center+Vector2(34,28)
		small.scale = Vector2.ONE*.5
		add_child(small)
		idx += 1
	var samples := ["skeleton","lava_golem","shadow_assassin","slime","abyss_shieldbearer","crimson_warlock"]
	for i in 6:
		var x := 70+i*100
		var entrance := Sprite2D.new()
		entrance.texture = Habitat.DENS
		entrance.hframes = 6
		entrance.frame = i
		entrance.position = Vector2(x,43)
		add_child(entrance)
		var mob := CaveEnemy.spawn(self,null,Vector2(x,136),samples[i],2)
		mob.set_physics_process(false)
		var habit := Habit.new()
		mob.add_child(habit)
		mob.habit = habit
		habit.start(self,mob,i+1,true)
		mob._combat_art(CaveEnemy.Pose.REST)
	for i in 5: await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		var out := OS.get_environment("LAF_LIVE_DIR")
		if not out.is_empty(): get_viewport().get_texture().get_image().save_png(out+"/ecology.png")
	await AudioManager.quit_game(0)

func _draw() -> void:
	draw_rect(Rect2(0,0,640,360),Color("130f1b"))
	for x in range(70,571,100):
		for pair in [[14,57],[80,59],[159,80],[248,80]]:
			var y: int = pair[0]
			var h: int = pair[1]
			draw_rect(Rect2(x-45,y+2,90,h-4),Color("211c2a"))
			draw_rect(Rect2(x-43,y,86,h),Color("211c2a"))
			draw_rect(Rect2(x-43,y+h-1,86,1),Color("4c3941"))
			draw_rect(Rect2(x-4,y+h-1,8,1),Color("976c51"))
	for y in [149,338]:
		draw_rect(Rect2(24,y,592,1),Color("5a3e41"))
		draw_rect(Rect2(317,y-2,6,5),Color("af7450"))
		draw_rect(Rect2(319,y-3,2,7),Color("f8ce89"))
