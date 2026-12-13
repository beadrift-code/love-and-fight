extends Node2D
## Reserve the head space for the existing greeting or gift reaction while it plays.
const Ink := preload("res://scripts/ui/journal_ink.gd")
const J := preload("res://scripts/data/lord_journal.gd")
var key: String
var hero: Node2D
var _wait := 0.0
var _mark := ""


func mount(parent: Node2D, k: String, player: Node2D, at := Vector2.ZERO) -> void:
	key=k
	hero=player
	position=at
	if parent is Sprite2D: position=Vector2(0,parent.get_rect().position.y-10)
	z_index=5
	parent.add_child(self)


func _process(delta: float) -> void:
	_wait-=delta
	if _wait>0: return
	_wait=.22
	var reaction := get_parent().get_node_or_null("Reaction")
	visible=is_instance_valid(hero) and not hero.controls_locked and (reaction==null or not reaction.visible)
	if not visible: return
	var dist := absf(hero.global_position.x-global_position.x)
	visible=dist<180 and J.enabled() and not J.done(key) and (dist<76 or J.ready(key) or J.tracking()==key)
	if not visible: return
	var next := Ink.symbol(key)
	if next!=_mark:
		_mark=next
		queue_redraw()


func _draw() -> void:
	if _mark=="": return
	var tone := Ink.tone(_mark)
	draw_rect(Rect2(-7,-6,15,13),Color("#191625df"))
	draw_rect(Rect2(-5,-8,11,17),Color("#191625df"))
	draw_rect(Rect2(-1,8,3,2),tone)
	Ink.glyph(self,Vector2.ZERO,_mark,tone)
