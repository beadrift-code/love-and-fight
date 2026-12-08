extends AbyssRaidScene
## Same raid and equipment as normal play. Z toggles between the close view and exploration scale.

const DETAIL_ZOOM := TileWorld.WORLD_ZOOM * 2.0

@export var preview_save_path := "user://first_chest_art_preview.json"

func _ready() -> void:
	SaveSystem.save_path = preview_save_path
	GameState.reset_new_game()
	GameState.prepare_night_raid(202699)
	super._ready()
	player.position = Vector2(FIRST_MINE_CHEST * TileWorld.TILE_SIZE) + Vector2(28, -1)
	player.set_hotbar_slot(1)
	cam.zoom = DETAIL_ZOOM
	cam.reset_smoothing()
	cam.force_update_scroll()
	_update_terraria_cave_lighting()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z:
		Fx.finish_camera_punch(cam)
		cam.zoom = TileWorld.WORLD_ZOOM if cam.zoom == DETAIL_ZOOM else DETAIL_ZOOM
		cam.reset_smoothing()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
