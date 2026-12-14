extends TextureRect

const FOIL := preload("res://scripts/ui/vow.gdshader")
const CARDS := {
	"zh": preload("res://assets/cinema/vow_zh.png"),
	"zh_tw": preload("res://assets/cinema/vow_zh_tw.png"),
	"ja": preload("res://assets/cinema/vow_ja.png"),
	"en": preload("res://assets/cinema/vow_en.png")
}

var quiet := false
var language := ""
var foil := ShaderMaterial.new()


func setup(lang: String, reduced: bool) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foil.shader = FOIL
	material = foil
	quiet = reduced
	foil.set_shader_parameter("quiet", quiet)
	select_language(lang)


func select_language(lang: String) -> void:
	language = lang if CARDS.has(lang) else "zh"
	texture = CARDS[language]


func present(seconds: float) -> void:
	foil.set_shader_parameter("seconds", seconds)
