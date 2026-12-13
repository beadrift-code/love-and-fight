extends SceneTree
## Run after reel.py. Source images are transient. The .res file can be exported
## on every Godot desktop platform without a codec plugin or a custom file filter.
const Reel := preload("res://scripts/ui/opening_reel.gd")
const TOTAL := 62 * 30

func _initialize() -> void:
	var folder := OS.get_environment("W").path_join("raw")
	var reel := Reel.new()
	var paths := PackedStringArray()
	for i in TOTAL:
		paths.append(folder.path_join("%04d.webp" % i))
		reel.calm.append(i)
	for i in TOTAL:
		var path := folder.path_join("calm%04d.webp" % i)
		if FileAccess.file_exists(path):
			reel.calm[i] = paths.size()
			paths.append(path)
	reel.offsets.append(0)
	for path in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null or file.get_length() < 12:
			push_error("Missing frame: " + path)
			quit(1)
			return
		reel.offsets.append(reel.offsets[-1] + file.get_length())
		file.close()
	var data := PackedByteArray()
	for path in paths:
		data.append_array(FileAccess.get_file_as_bytes(path))
	reel.frames = data
	var err := ResourceSaver.save(reel,"res://assets/cinema/second_moon.res")
	print("REEL  ",paths.size()," frames / ",data.size()," bytes / ",error_string(err))
	quit(err)
