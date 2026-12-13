extends Control
## The filled cells always mean progress already earned. Only the arrow changes
## the countdown to the time left to return after knockback.
enum Phase { BOARDING, RETURNING }
const FONT := preload("res://assets/fonts/fusion_pixel_12.ttf")
const SIZE := Vector2(206,26)
const INK := Color("#161423")
const BRASS := Color("#efc181")
const MINT := Color("#91e3b5")
const CORAL := Color("#ff9981")
const LABELS := ["撤离中","返回信号区"]
var phase := Phase.BOARDING
var fraction := 0.0
var remaining := 0.0
var _icon := -1
var _east_gate := false
var _bearing := RaidMapOverlay.Bearing.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = SIZE
	_bearing.position = Vector2(4,4)
	_bearing.size = Vector2(17,17)
	_bearing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bearing)
	hide()


func track(exit: Dictionary, to_exit: Vector2, speed: float, returning: bool) -> void:
	phase = Phase.RETURNING if returning else Phase.BOARDING
	_east_gate = str(exit.get("id","")) == "rescue" and not returning
	fraction = clampf(float(exit.progress)/maxf(0.1,exit.duration),0,1)
	remaining = float(exit.hit_recovery_left) if returning else maxf(0,exit.duration-exit.progress)/speed
	_icon = RaidMapOverlay.MARK_KINDS.find(exit.kind)
	_bearing.visible = returning
	if returning:
		_bearing.direction = to_exit
		_bearing.queue_redraw()
	accessibility_name = "%s  %s  %s" % [exit.name,Loc.t(LABELS[phase]),_clock()]
	show()
	queue_redraw()


func _clock() -> String:
	return "%.1fs" % (ceilf(remaining*10)/10.0)


func _draw() -> void:
	var accent := MINT if phase==Phase.BOARDING else BRASS
	if _east_gate and remaining > 0.0 and remaining <= 3.0:
		var clock := "00:00:0%d" % ceili(remaining)
		draw_rect(Rect2(65,-21,76,19),Color("#1b0a16ed"))
		draw_rect(Rect2(67,-3,72,1),Color("#cc7a4c"))
		draw_string(FONT,Vector2(65,-7),clock,HORIZONTAL_ALIGNMENT_CENTER,76,12,Color("#ff8464"))
	if phase==Phase.RETURNING and remaining <= 0.5: accent = CORAL
	draw_rect(Rect2(2,0,202,26),INK)
	draw_rect(Rect2(0,2,206,22),INK)
	draw_rect(Rect2(2,2,202,22),Color("#2a2631"))
	draw_rect(Rect2(2,1,202,1),Color("#65505b"))
	InventorySkin.corners(self,Rect2(1,1,204,24),accent)
	if phase==Phase.BOARDING and _icon>=0:
		var cell := RaidMapOverlay.MARK_SIZE
		draw_texture_rect_region(RaidMapOverlay.SURVEY_MARKS,Rect2(Vector2(7,7),cell),Rect2(Vector2(_icon*cell.x,0),cell))
	draw_string(FONT,Vector2(24,17),Loc.t(LABELS[phase]),HORIZONTAL_ALIGNMENT_LEFT,66,12,accent)
	draw_rect(Rect2(90,8,72,10),INK)
	draw_rect(Rect2(92,10,68,6),Color("#4b414b"))
	var filled := floori(68*fraction)
	if filled > 0:
		var tint := MINT if phase==Phase.BOARDING else Color("#c9965d")
		draw_rect(Rect2(92,10,filled,6),tint.darkened(0.19))
		draw_rect(Rect2(92,10,filled,2),tint)
		draw_rect(Rect2(91+filled,10,1,6),Color("#fff0ce"))
	for x in [109,126,143]: draw_rect(Rect2(x,10,1,6),INK)
	draw_string(FONT,Vector2(163,17),_clock(),HORIZONTAL_ALIGNMENT_RIGHT,36,12,accent)
