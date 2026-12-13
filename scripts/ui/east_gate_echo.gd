extends CanvasLayer
## Shown only when a committed rescue returns to the porch. No game state
## changes or input capture, and no delay in advancing the story.
const GATE: Texture2D = preload("res://assets/cinema/return_gate.png")
var _curtain := Control.new()
var _age := 0.0
var _modal: StoryCutsceneModal
var _line := AudioStreamPlayer.new()


func start(parent: Node, modal: StoryCutsceneModal) -> void:
	layer = 46
	parent.add_child(self)
	_modal = modal
	_curtain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.draw.connect(_paint_gate)
	add_child(_line)
	_line.bus = &"Signals"
	_line.volume_db = -2.0
	if not AudioManager.muted:
		_line.stream = load("res://assets/audio/sfx_vivian_return.wav")
		AudioManager.play_sfx("sfx_lift_latch",-9.0,0.0)


func _process(delta: float) -> void:
	if not is_instance_valid(_modal) or not _modal.visible or _modal._idx != 0:
		queue_free()
		return
	var was := _age
	_age += delta
	if was < 0.34 and _age >= 0.34 and _line.stream != null: _line.play()
	if _age < 1.02:
		_curtain.queue_redraw()
	else:
		_curtain.hide()
		if not _line.playing: queue_free()


func _paint_gate() -> void:
	var size := _curtain.size
	var center := size.x * 0.5
	var motion := smoothstep(0.0,0.72,_age)
	var glow := (1.0-smoothstep(0.26,1.0,_age)) * (0.12 if AudioManager.reduce_flash else 0.39)
	_curtain.draw_rect(Rect2(Vector2.ZERO,size),Color(1.0,0.61,0.20,glow))
	if AudioManager.reduce_shake: return
	# The same two leaves from the terrace opening, in reverse on the way home.
	var half := Vector2(GATE.get_width() / 2.0, GATE.get_height())
	var slide := roundf((center+1.0) * motion)
	for side in [0,1]:
		var offset := -slide if side == 0 else slide
		var dest := Rect2(center * side + offset, 0, center, size.y)
		var region := Rect2(Vector2(half.x * side, 0), half)
		_curtain.draw_texture_rect_region(GATE, dest, region)
