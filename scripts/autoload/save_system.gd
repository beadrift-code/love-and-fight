extends Node
## JSON 本地持久化存档系统

const DEFAULT_SAVE_PATH: String = "user://love_and_fight_save.json"
var save_path: String = DEFAULT_SAVE_PATH


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	return write_save(GameState.to_save_dict())


func write_save(state: Dictionary) -> bool:
	var destination := ProjectSettings.globalize_path(save_path)
	var pending := destination + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(state, "\t"))
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if written and DirAccess.rename_absolute(pending,destination) == OK: return true
	DirAccess.remove_absolute(pending)
	return false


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
