extends AbyssRaidScene
## Same raid and equipment as normal play.

@export var preview_save_path := "user://first_chest_art_preview.json"

func _ready() -> void:
	SaveSystem.save_path = preview_save_path
	GameState.reset_new_game()
	GameState.prepare_night_raid(202699)
	super._ready()
	player.position = Vector2(FIRST_MINE_CHEST * TileWorld.TILE_SIZE) + Vector2(28, -1)
	player.set_hotbar_slot(1)
	cam.reset_smoothing()
	cam.force_update_scroll()
	_update_terraria_cave_lighting()
