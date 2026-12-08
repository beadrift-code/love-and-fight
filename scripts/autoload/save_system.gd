extends Node
## JSON 本地持久化存档系统

const DEFAULT_SAVE_PATH: String = "user://love_and_fight_save.json"
var save_path: String = DEFAULT_SAVE_PATH


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	var payload: String = JSON.stringify(GameState.to_save_dict(), "\t")
	f.store_string(payload)
	f.close()
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	GameState.load_save_dict(parsed as Dictionary)
	return true


func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
