extends Control
## The two tracks pair retained engravings by ID first. A replacement is never
## presented as an upgrade just because it happens to occupy the same column.
const Niche := preload("res://scripts/ui/counter_niche.gd")
const G := preload("res://scripts/ui/gear_ui.gd")
const Showcase := preload("res://scripts/ui/item_showcase.gd")
const Face := preload("res://scripts/ui/inventory_skin.gd")
var pairs: Array[Dictionary] = []
var old_grade := 1
var new_grade := 1
var reveal := 1.0


static func compare(before: Array, after: Array) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var pending := after.duplicate()
	for a: Dictionary in before:
		var b := {}
		var match_index := pending.find_custom(func(candidate): return candidate.id == a.id)
		if match_index>=0: b = pending.pop_at(match_index)
		entries.append({"old":a,"new":b})
	for pair in entries:
		if pair.new.is_empty() and not pending.is_empty(): pair.new = pending.pop_front()
	for b in pending: entries.append({"old":{},"new":b})
	for pair in entries:
		var old: Dictionary = pair.old
		var current: Dictionary = pair.new
		if old.is_empty(): pair.kind = "add"
		elif current.is_empty(): pair.kind = "lost"
		elif old.id!=current.id: pair.kind = "swap"
		elif old.value==current.value: pair.kind = "same"
		else: pair.kind = "up" if current.value>old.value else "down"
	return entries


func setup(before: Array, after: Array, previous: int, grade: int, animate: bool) -> void:
	pairs = compare(before,after)
	old_grade = previous
	new_grade = grade
	custom_minimum_size.y = 38
	mouse_filter = Control.MOUSE_FILTER_PASS
	var text := PackedStringArray()
	for pair in pairs:
		var a: Dictionary = pair.old
		var b: Dictionary = pair.new
		text.append("%s  →  %s" % [Loc.t(GearCraft.affix_text(a,old_grade)) if not a.is_empty() else "—",
			Loc.t(GearCraft.affix_text(b,new_grade)) if not b.is_empty() else "—"])
	tooltip_text = "\n".join(text)
	accessibility_name = tooltip_text
	if animate and not AudioManager.reduce_flash:
		reveal = 0
		create_tween().tween_method(_turn,0.0,1.0,.54)


func _turn(t: float) -> void:
	reveal = t
	queue_redraw()


func _draw() -> void:
	var margin := 68
	var span := floorf((size.x-margin)/maxi(1,pairs.size()))
	for track in 2:
		var y := 20*track
		var tone: Color = ItemDB.get_rarity_info(old_grade if track==0 else new_grade).color
		draw_string(Face.FONT,Vector2(1,y+11),Loc.t("重铸前" if track==0 else "重铸后"),HORIZONTAL_ALIGNMENT_LEFT,margin-3,9,G.SOFT if track==0 else G.WHITE)
		for i in 6:
			draw_rect(Rect2(1+8*i,y+14,6,2),tone if i<(old_grade if track==0 else new_grade) else G.SEAM)
		for j in pairs.size():
			var box := Rect2(margin+j*span,y,span-4,18)
			if track==1:
				var joint:=box.position+Vector2(floorf(box.size.x*.5),-1)
				for step in 3:
					draw_rect(Rect2(joint+Vector2(step-3,step-1),Vector2(7-step*2,1)),G.GOLD)
			var pair := pairs[j]
			var data: Dictionary = pair.old if track==0 else pair.new
			var mark := ""
			if track==0 and pair.kind in ["lost","swap"]: mark = "−"
			if track==1:
				mark = {"swap":"+","add":"+","up":"↑","down":"↓","same":"="}.get(pair.kind,"")
			var delta := G.MINT if mark in ["+","↑"] else (G.LOSS if mark in ["−","↓"] else G.SOFT)
			var base := G.INK.lerp(delta,.07 if track==0 else .14)
			draw_rect(box,base)
			draw_rect(Rect2(box.position,Vector2(2,18)),delta if not data.is_empty() else G.SEAM)
			if data.is_empty():
				var empty := Loc.t("素坯") if track==0 and old_grade==1 and j==0 else "—"
				draw_string(Face.FONT,box.position+Vector2(7,12),empty,HORIZONTAL_ALIGNMENT_LEFT,-1,9,G.QUIET)
				continue
			var progress := clampf((reveal-j*.18)*2.1,0.0,1.0) if track else 1.0
			var p := box.position+Vector2(5,roundf((1-progress)*2))
			draw_texture_rect(CombatMarks.texture(GearCraft.TRAIT_MARK[data.id]),Rect2(p+Vector2(0,2),Vector2(14,14)),false)
			var spec: Array = GearCraft.AFFIX[data.id]
			var suffix := str(int(data.value)) + ("%" if "%%" in spec[1] else "") if "%d" in spec[1] else ""
			var name_width := box.size.x - (64 if not suffix.is_empty() else 38)
			draw_string(Face.FONT,p+Vector2(17,12),Loc.t(spec[0]),HORIZONTAL_ALIGNMENT_LEFT,name_width,9,G.SOFT if track==0 else G.WHITE)
			if not suffix.is_empty():
				draw_string(Face.FONT,Vector2(box.end.x-46,p.y+12),suffix,HORIZONTAL_ALIGNMENT_RIGHT,27,11 if track else 10,delta if mark in ["↑","↓"] else tone)
			draw_string(Face.MENU_FONT,Vector2(box.end.x-16,p.y+13),mark,HORIZONTAL_ALIGNMENT_CENTER,14,14,delta)
			if progress<1:
				var edge := box.position.x+floorf(box.size.x*progress)
				draw_rect(Rect2(edge,y,box.end.x-edge,18),Color(base,.84))
				draw_rect(Rect2(edge,y,1,18),G.GOLD)


static func draw_mount(c: Control, art: Texture2D, color: Color, heat: float, impact: float) -> void:
	Niche.draw(c,"smith",heat)
	Niche.exhibit(c,art)
	if heat<=0 and impact<=0: return
	var center := c.size.floor()/2
	var power := clampf(maxf(heat,impact),0,1)
	var warm := G.BRONZE.lerp(G.GOLD,power)
	var reach := floorf((c.size.x*.36)*power)
	if reach>0:
		c.draw_rect(Rect2(floorf(center.x)-reach,c.size.y-7,2*reach,2),warm)
	if AudioManager.reduce_flash: return
	if impact>0:
		c.draw_rect(Rect2(Vector2.ZERO,c.size).grow(-4),Color(color,impact*.18))
		Face.corners(c,Rect2(Vector2.ZERO,c.size).grow(-3),Color(G.GOLD,impact))
	for i in 16:
		var t := fmod(heat*.95+float(i*7)/16,1.0) if heat>0 else 1.0-impact
		var dx := (float(i*13%17)-8)*.10
		var rise := (1-pow(1-t,2))*c.size.y*(.24+.54*float(i*29%19)/18)
		var at := Vector2(center.x+dx*center.x*(.75+.32*t),c.size.y-10-rise).round()
		var ember := Color(G.GOLD if i%3 else G.WHITE,power*(1-t)*.94)
		c.draw_rect(Rect2(at,Vector2(1,2 if i%3 else 1)),ember)


static func repair_stand(c: Control, art: Texture2D, ratio: float, equipped: bool) -> void:
	Niche.draw(c,"smith")
	if not equipped:
		c.draw_texture_rect(art,Rect2((c.size*.5).floor()-Vector2(12,12),Vector2(24,24)),false,G.SOFT)
		return
	Niche.exhibit(c,art,Color("#ccc9ca") if ratio>=1 else Color.WHITE)
	if ratio>=1: return
	var origin := (c.size*.5).floor()
	for i in range(1,ceili((1-ratio)*3)+1):
		var path := PackedVector2Array()
		var p := origin + Vector2(9*(i-2),-15+i*3)
		for step in 5:
			path.append(p)
			p+=Vector2(3 if (step+i)%2 else -5,4)
		c.draw_polyline(path,Color("#160f17"),2)
		c.draw_polyline(path,Face.DANGER if ratio<.35 else G.BRONZE,1)
