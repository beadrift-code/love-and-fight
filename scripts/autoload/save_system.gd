extends Node

const DEFAULT_SAVE_PATH := "user://love_and_fight_save.json"
var save_path := DEFAULT_SAVE_PATH


func has_save() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")


func _read_state(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary: return {}
	return _validated_state(json.data)


func _validated_state(state: Dictionary) -> Dictionary:
	if not (state.get("day") is float or state.get("day") is int) or int(state.day) < 1: return {}
	if not state.get("equip_slots") is Dictionary or not state.get("backpack") is Array: return {}
	for key in ["day", "gold", "version"]:
		if state.has(key) and not (state[key] is float or state[key] is int): return {}
	for key in ["business", "girls_state", "guide_state", "date_bonuses", "primary_mag", "secondary_mag"]:
		if state.has(key) and not state[key] is Dictionary: return {}
	for key in ["backpack","rig_inv","safe_box","keychain","stash","home_parcels","manor_decor","placed_furniture","lair_rooms"]:
		if state.has(key) and (not state[key] is Array or not state[key].all(func(row): return row is Dictionary)): return {}
	for key in ["safe_box_size","keychain_size"]:
		if state.has(key) and not state[key] is Array: return {}
	for person in state.get("girls_state", {}).values():
		if not person is Dictionary: return {}
	var guide: Dictionary = state.get("guide_state", {})
	if not guide.get("seen_hints",[]) is Array or not guide.get("completed_steps",[]) is Array: return {}
	var version := int(state.get("version", 1))
	return state if version >= 1 and version <= 6 else {}


func has_backup() -> bool:
	return not _read_state(save_path + ".bak").is_empty()


func save_game() -> bool:
	return write_save(GameState.to_save_dict())


func write_save(state: Dictionary) -> bool:
	var destination := ProjectSettings.globalize_path(save_path)
	var previous: Dictionary = {}
	if FileAccess.file_exists(destination):
		previous = _read_state(destination)
		if previous.is_empty(): return false
		var backup := destination + ".bak"
		var copy := backup + ".%d.tmp" % OS.get_process_id()
		if DirAccess.copy_absolute(destination, copy) != OK: return false
		if DirAccess.rename_absolute(copy, backup) != OK:
			DirAccess.remove_absolute(copy)
			return false
	elif FileAccess.file_exists(destination + ".bak"):
		return false
	var saved := state.duplicate()
	saved.erase("tax_checkpoint")
	var checkpoint := _tax_checkpoint(state, previous)
	if not checkpoint.is_empty(): saved.tax_checkpoint = checkpoint
	return _write_atomic(destination, saved)


func _tax_checkpoint(state: Dictionary, previous: Dictionary) -> Dictionary:
	var day := int(state.day)
	var accounts: Dictionary = state.get("business", {})
	var debt := int(accounts.get("arrears", 0))
	var bill_day := int(accounts.get("closed_season", 0))
	var checkpoint := _checkpoint_in(previous)
	if debt > 0 and bool(accounts.get("foreclosure_armed", false)):
		if int(checkpoint.get("bill_day", 0)) == bill_day: return checkpoint
		if _is_pre_tax_state(previous, bill_day): return _snapshot_tax(previous, bill_day)
		return {}
	var due := ((day - 1) / 30 + 1) * 30
	if debt > 0 or bill_day >= due: return checkpoint
	if int(checkpoint.get("bill_day", 0)) != due: return _snapshot_tax(state, due)
	var checkpoint_day := int(checkpoint.state.day)
	if day >= due - 9 and day < due and checkpoint_day < due - 9:
		return _snapshot_tax(state, due)
	return checkpoint


func _snapshot_tax(state: Dictionary, bill_day: int) -> Dictionary:
	var snapshot := state.duplicate()
	snapshot.erase("tax_checkpoint")
	return {"bill_day": bill_day, "state": snapshot}


func _checkpoint_in(state: Dictionary) -> Dictionary:
	var checkpoint: Variant = state.get("tax_checkpoint")
	if not checkpoint is Dictionary or not checkpoint.get("state") is Dictionary: return {}
	var snapshot := _validated_state(checkpoint.state)
	if snapshot.is_empty() or not _is_pre_tax_state(snapshot, int(checkpoint.get("bill_day", 0))): return {}
	return checkpoint


func _is_pre_tax_state(state: Dictionary, bill_day: int) -> bool:
	var day := int(state.get("day", 0))
	var accounts: Variant = state.get("business", {})
	return accounts is Dictionary and bill_day > 0 and day > bill_day - 30 and day <= bill_day \
		and int(accounts.get("closed_season", 0)) < bill_day and int(accounts.get("arrears", 0)) == 0


func can_retry_tax(bill_day: int) -> bool:
	var saved := _read_state(save_path)
	return int(_checkpoint_in(saved).get("bill_day", 0)) == bill_day or _is_pre_tax_state(saved, bill_day)


func tax_retry_day() -> int:
	var checkpoint := _checkpoint_in(_read_state(save_path))
	return int(checkpoint.get("state", {}).get("day", 0))


func retry_tax_season() -> bool:
	if not EstateBusiness.is_foreclosed(): return false
	var failed := _read_state(save_path)
	var checkpoint := _checkpoint_in(failed)
	if int(checkpoint.get("bill_day", 0)) != int(GameState.business.get("closed_season", 0)): return false
	var path := ProjectSettings.globalize_path(save_path)
	if not _write_atomic(path + _archive_suffix() + ".foreclosed.json", failed): return false
	if not write_save(checkpoint.state): return false
	GameState.load_save_dict(checkpoint.state)
	GameState.raid_run_buffs.clear()
	return true


func _write_atomic(destination: String, state: Dictionary) -> bool:
	var pending := destination + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(state, "\t"))
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if written and DirAccess.rename_absolute(pending, destination) == OK: return true
	DirAccess.remove_absolute(pending)
	return false


func load_game() -> bool:
	var state := _read_state(save_path)
	if state.is_empty(): return false
	GameState.load_save_dict(state)
	GameState.raid_run_buffs.clear()
	return true


func _archive_suffix() -> String:
	return ".archived-%d-%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]


func _archive(path: String, suffix: String) -> bool:
	return not FileAccess.file_exists(path) or DirAccess.rename_absolute(path, path + suffix) == OK


func restore_backup() -> bool:
	var state := _read_state(save_path + ".bak")
	if state.is_empty(): return false
	var path := ProjectSettings.globalize_path(save_path)
	if not _archive(path, _archive_suffix()) or not _write_atomic(path, state): return false
	GameState.load_save_dict(state)
	GameState.raid_run_buffs.clear()
	return true


func archive_for_new_game() -> bool:
	var path := ProjectSettings.globalize_path(save_path)
	var backup := path + ".bak"
	var suffix := _archive_suffix()
	if not _archive(backup, suffix): return false
	if _archive(path, suffix): return true
	if FileAccess.file_exists(backup + suffix): DirAccess.rename_absolute(backup + suffix, backup)
	return false


func delete_save() -> void:
	for extension in ["", ".bak"]:
		var path := ProjectSettings.globalize_path(save_path + extension)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
