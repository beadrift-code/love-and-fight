extends Resource
## Full-resolution engravings and 30 Hz lighting, shared across languages.
## Frames of rain, fire, and floating type are independently compressed for seeking.
const SIZE := Vector2i(1280, 560)
const FLECKS := Rect2i(32, 182, 576, 298)
const FPS := 30
const DURATION := 94.0
const TOTAL := 2820
const LIGHT := 10
const PLATES := 12

@export_storage var ink: Array[Image]
@export_storage var masks: Array[Image]
@export_storage var paper: Image
@export_storage var exposure: PackedFloat32Array
@export_storage var weather: Array[PackedByteArray]
@export_storage var languages: Dictionary


func valid() -> bool:
	if paper == null or paper.get_size() != SIZE: return false
	if exposure.size() != TOTAL * LIGHT * 2 or weather.size() != TOTAL: return false
	if ink.size() != PLATES or masks.size() != PLATES: return false
	for i in PLATES:
		if ink[i] == null or masks[i] == null: return false
		if ink[i].get_size() != SIZE or masks[i].get_size() != SIZE: return false
	for language in languages.values():
		if language.words.is_empty() or language.flecks.size() != TOTAL: return false
	return languages.has("zh")


func plane(packet: PackedByteArray, size: Vector2i) -> Image:
	var pixels := packet.decompress(size.x * size.y, FileAccess.COMPRESSION_DEFLATE)
	if pixels.size() != size.x * size.y: return null
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, pixels)
