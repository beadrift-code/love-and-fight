extends Node2D
## Native-pixel combat cues. Attached to the actor so the origin follows a jump or a roll.
const Marks := preload("res://scripts/ui/armor_marks.gd")
var kind := ""
var broken := false
var elapsed := 0.0
var duration := .42


static func flash(actor: Node2D, cue: String, shattered := false) -> void:
	if not actor.is_inside_tree(): return
	# Keep Boss Arenas crisp & uncluttered (skip minor armor/holy floating dot noise unless armor actually shatters)
	if actor.get_parent() is BossArena and not shattered:
		return
	var id := "ArmorCue_"+cue
	var fx := actor.get_node_or_null(id)
	if fx != null:
		if not shattered: return
		fx.elapsed = 0.0
		fx.broken = true
		return
	fx = new()
	fx.name = id
	fx.kind = cue
	fx.broken = shattered
	fx.duration = .85 if cue in ["helmet","armor","legs"] else (.22 if cue=="heavy" else .45)
	fx.z_index = 16
	actor.add_child(fx)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed>=duration:
		queue_free()
		return
	modulate.a = 1.0-smoothstep(.58,1.0,elapsed/duration)
	queue_redraw()


func _draw() -> void:
	var t := elapsed/duration
	var heart := Vector2(0,-17)
	match kind:
		"blood":
			for i in 5:
				var angle := TAU*i/5.0+t*1.7
				var tip := heart+Vector2.from_angle(angle)*(1.0-t)*21
				draw_rect(Rect2(tip.round(),Vector2(2,2)),Color("ee435d"))
				draw_rect(Rect2((tip+Vector2.from_angle(angle-.23)*3).round(),Vector2.ONE),Color("ae1e46"))
		"heavy":
			for i in 8:
				var axis := Vector2.from_angle(i*TAU/8+.18)
				var point := heart+axis*(6+t*(13+i%3*4))+Vector2.DOWN*10*t*t
				draw_line((point-axis*4).round(),point.round(),Color("d49349"),2)
				draw_rect(Rect2(point.round(),Vector2(2,2)),Color("fff0b1"))
		"holy":
			for i in 12:
				var p := heart+Vector2.from_angle(i*PI/6.0)*(7+12*t)
				draw_rect(Rect2(p.round(),Vector2(2,2)),Color("f4c664"))
			Marks.paint(self,heart-Vector2(3,3),"holy",Color("fff8ba"))
		_:
			var corner := Vector2({"helmet":-14,"armor":-4,"legs":6}[kind],-48-floorf(t*6))
			Marks.paint(self,corner,kind,Color("ff644f") if broken else Color("ffbf59"))
			if broken: draw_line(corner+Vector2(-1,7),corner+Vector2(7,-1),Color("ffe5c0"),1)
