extends Resource
## The 320×180 lossless frames use nearest-neighbour display at 640×360. Only one is
## decoded at a time, including when the player presses skip or pauses at the door.
@export_storage var offsets: PackedInt32Array
@export_storage var calm: PackedInt32Array
@export_storage var frames: PackedByteArray


func frame_at(index: int, reduced: bool) -> Image:
	if index < 0 or index >= calm.size(): return null
	var slot := calm[index] if reduced else index
	if slot < 0 or slot + 1 >= offsets.size(): return null
	var start := offsets[slot]
	var end := offsets[slot+1]
	if start < 0 or end > frames.size() or end <= start: return null
	var result := Image.new()
	if result.load_webp_from_buffer(frames.slice(start,end)) != OK: return null
	if result.get_size() not in [Vector2i(320,180), Vector2i(640,360)]: return null
	if result.get_format() != Image.FORMAT_RGB8: result.convert(Image.FORMAT_RGB8)
	return result
