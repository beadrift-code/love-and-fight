extends SceneTree
## Pack a single exportable Godot resource from the master artwork, cameras and type.
const Movie := preload("res://scripts/ui/unbolted_reel.gd")
var source_dir := OS.get_environment("W")


func read_track(name: String) -> Array[PackedByteArray]:
	var file := FileAccess.open(source_dir.path_join(name), FileAccess.READ)
	var track: Array[PackedByteArray] = []
	var packet := PackedByteArray()
	for frame in Movie.TOTAL:
		var length := file.get_32()
		if length > 0: packet = file.get_buffer(length)
		assert(not packet.is_empty())
		track.append(packet)
	assert(file.get_position() == file.get_length())
	return track


func read_text(locale: String) -> Dictionary:
	var file := FileAccess.open(source_dir.path_join(locale+".ink"), FileAccess.READ)
	var words: Array[Dictionary] = []
	var lines := FileAccess.get_file_as_string(source_dir.path_join(locale+".cues"))
	for line in lines.split("\n", false):
		var fields := line.split_floats(" ",false)
		assert(fields.size() == 13)
		var w := int(fields[6])
		var h := int(fields[7])
		var data := file.get_buffer(w*h*3)
		# Stack the coverage and both optical diffusion masks vertically.
		var mask := Image.create_from_data(w,h*3,false,Image.FORMAT_L8,data)
		assert(mask != null)
		words.append({
			"rect":Rect2(fields[4],fields[5],w,h),
			"mask":mask,
			"time":Vector4(fields[0],fields[1],fields[2],fields[3]),
			"tint":Vector3(fields[8],fields[9],fields[10])/255.0,
			"style":int(fields[11]),"ash":fields[12]>0
		})
	assert(file.get_position()==file.get_length())
	return {"words":words,"flecks":read_track(locale+".specks")}


func _initialize() -> void:
	var reel := Movie.new()
	var file := FileAccess.open(source_dir.path_join("plates.bin"),FileAccess.READ)
	var w := Movie.SIZE.x
	var h := Movie.SIZE.y
	for i in Movie.PLATES:
		reel.ink.append(Image.create_from_data(w,h,false,Image.FORMAT_RGB8,file.get_buffer(w*h*3)))
		reel.masks.append(Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,file.get_buffer(w*h*4)))
	assert(file.get_position()==file.get_length())
	reel.paper=Image.create_from_data(w,h,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(source_dir.path_join("paper.bin")))
	reel.exposure=FileAccess.get_file_as_bytes(source_dir.path_join("beams.bin")).to_float32_array()
	reel.weather=read_track("weather.bin")
	for lang in ["zh","en","zh_tw","ja"]:
		reel.languages[lang]=read_text(lang)
	if not reel.valid():
		push_error("Incomplete source material")
		quit(1)
		return
	var path := "res://assets/cinema/unbolted.res"
	var err := ResourceSaver.save(reel,path,ResourceSaver.FLAG_COMPRESS)
	print("UNBOLTED ",reel.exposure.size()/20," frames and ",reel.languages.keys()," — ",error_string(err))
	quit(err)
