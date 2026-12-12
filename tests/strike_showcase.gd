extends Node2D
## Graphics-only exercise of production slash and skill effects without a combat simulation.
const VFX := preload("res://scripts/combat/weapon_vfx.gd")
const STROKE := preload("res://scripts/combat/stroke_light.gd")
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const LABELS := ["反手上挑","蓄力突刺","环扫","落地冲击","重击回旋","终结斩"]

func _draw() -> void:
	draw_rect(Rect2(0,0,640,360),Color("10101c"))
	for i in LABELS.size():
		var top := Vector2(6+211*(i%3),5+177*(i/3))
		draw_rect(Rect2(top,Vector2(205,170)),Color("191a2a"))
		draw_line(top+Vector2(70,135),top+Vector2(135,135),Color("b37a51"))
		draw_string(FONT,top+Vector2(0,156),LABELS[i],HORIZONTAL_ALIGNMENT_CENTER,205,12,Color("f6d49a"))

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit()
		return
	var out := OS.get_environment("LAF_STRIKES")
	var effects := [
		VFX.spawn_slash(self,Vector2(90,69),Vector2.RIGHT,58,"sword",1),
		VFX.play_motion(self,Vector2(269,69),Vector2.RIGHT,VFX.Strike.POINT-VFX.Strike.DRAW,90,0.22,VFX.CHARGED),
		VFX.spawn_spin_ring(self,Vector2(530,72),60),
		VFX.spawn_slam_shock(self,Vector2(108,291),88),
		VFX.spawn_spin_ring(self,Vector2(319,249),60,"mace"),
		VFX.finishing_stroke(self,Vector2(507,246),Vector2.RIGHT,VFX.Strike.EDGE,59)]
	var modes := [STROKE.Mode.ARC,STROKE.Mode.POINT,STROKE.Mode.WHIRL,STROKE.Mode.GROUND,STROKE.Mode.WHIRL,STROKE.Mode.ARC]
	for i in effects.size():
		var fx: WeaponVfx = effects[i]
		if fx == null or fx._ink == null or fx._ink.mode != modes[i] or fx.flip_v != (i==0):
			push_error("Missing or misoriented stroke: "+LABELS[i])
			get_tree().quit(1)
			return
		fx.set_physics_process(false)
	for j in 24:
		for fx: WeaponVfx in effects:
			fx._physics_process(fx._duration/25.0)
		await RenderingServer.frame_post_draw
		if j==6 and not out.is_empty():
			get_viewport().get_texture().get_image().save_png(out)
	for fx: WeaponVfx in effects:
		fx._physics_process(fx._duration*.1)
		if not fx.is_queued_for_deletion():
			get_tree().quit(1)
			return
	print("STRIKE SHOWCASE: 6 effects, 24 samples each, 0 failures")
	get_tree().quit()
