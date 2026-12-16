extends "res://scripts/ui/terrace_stage.gd"
## Same feet, lantern light and time base as the outdoor terrace. Effects live
## entirely in presentation time. Reselecting or replaying never edits the save.
const Salon := preload("res://scripts/data/estate_salon.gd")
const ROOM := preload("res://assets/sprites/terrace/salon.png")
const FEAST := preload("res://assets/sprites/terrace/revel.png")
const CASE_X := [145,320,495]
const TINT := [Color("#ff8599"),Color("#aef4ff"),Color("#c598ff")]
const TOASTS := [Color("#ff6383"),Color("#d4a9ff"),Color("#8bf4ff"),Color("#ff983f"),Color("#fff3bc")]
var mode := 0
var change := 1.0
var gain:=0
var gift_earned:=false
var play := -1.0
var touring := false
var featured := ""
var company: Array[String]=[]
var displays: Array[Texture2D]=[]


func present(tab: int, focus: int, who: String, pieces: Array) -> void:
	touring=false
	mode=tab
	selected=focus
	featured=who
	company=Investment.guests()
	company.erase(who)
	if who!="": company.push_front(who)
	displays.clear()
	for id: String in pieces: displays.append(null if id=="" else InventorySkin.item_preview(id))
	change=0
	play=-1


func perform() -> void:
	gain=0
	gift_earned=false
	play=0
	AudioManager.play_sfx(["sfx_unlock","sfx_bond_up","sfx_exhibit"][mode],-4,.02)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	super._process(delta)
	change=minf(1,change+delta*2.7)
	if play<0: return
	var prior := play
	play+=delta
	if mode==1 and prior<1.2 and play>=1.2: AudioManager.play_sfx("sfx_wish_"+featured,-3)
	if mode==1 and prior<1.91 and play>=1.91: AudioManager.play_sfx("sfx_affection",-6)
	if mode==1 and prior<3.3 and play>=3.3: AudioManager.play_sfx("sfx_star_cast",-8)
	if mode!=1 and not touring and prior<.48 and play>=.48: AudioManager.play_sfx("sfx_curio",-6)
	if play>(7.0 if mode==1 else 1.7): play=-1


func _draw() -> void:
	draw_texture_rect(ROOM,Rect2(0,0,640,360),false,Color("#e5dbff") if mode==0 else Color.WHITE)
	for p in [Vector2(44,130),Vector2(595,130),Vector2(320,53)]:
		_halo(p,62,Color(1,.51,.14,.25+.03*cos(t*7+p.x)))
	draw_rect(Rect2(0,0,640,360),Color(.04,.016,.095,.2 if mode!=1 else .09))
	for i in 38:
		var age := fmod(t*.11+i*.177,1)
		var point := Vector2(50+i*89%534+sin(i+t)*6,270-age*188)
		_spark(point,Color(1,.87,.5,.48*sin(PI*age)),1)
	if mode==1:
		_dinner()
		return
	var idx := [0,2,1]
	idx.erase(selected)
	idx.append(selected)
	for k: int in idx: _stand(k)
	if not clean:
		var x: int=CASE_X[selected]
		var p := Vector2(x,284)
		draw_rect(Rect2(x-36,284,72,1),Color("#efc37b"))
		for dx in range(-4,5): draw_rect(Rect2(p+Vector2(dx,-4+abs(dx)),Vector2(1,9-abs(dx)*2)),Color("#fff0b7"))


func _stand(i: int) -> void:
	var active := selected==i
	var fade := smoothstep(.0,1,change) if active else 1.0
	var delay := .0 if active else .18*(1+i)
	var lift := smoothstep(delay,delay+.7,play) if play>=0 and (active or mode==0) else 1.0
	var x: int=CASE_X[i]
	var tone: Color=TINT[i]
	var spot := Vector2(x,197)
	var dim := Color.WHITE if active or clean else Color(.73,.73,.85)
	if active:
		draw_colored_polygon(PackedVector2Array([Vector2(314,75),Vector2(326,75),Vector2(x+64,268),Vector2(x-64,268)]),Color(1,.8,.38,.07*fade))
	_halo(spot,117,Color(tone,.11+.23*float(active)*fade))
	draw_set_transform(Vector2(x,270),0,Vector2(1,.12))
	draw_circle(Vector2.ZERO,70,Color(.05,.02,.06,.72))
	draw_set_transform(Vector2.ZERO)
	var y := 273+roundi((1-lift)*19)
	var ht := 184 if active else 147
	var reveal := Color(dim,dim.a*(.25+.75*lift))
	if mode==0:
		draw_texture_rect_region(SHEET,Rect2(x-ht/2,y-ht,ht,ht),Rect2(336,0,336,336),reveal)
		var art := displays[i]
		if art!=null:
			var span := (art.get_size()*(ht*.459)/maxf(art.get_width(),art.get_height())).round()
			var center := Vector2(x,y-ht*.462+roundf(sin(1.85*t+i)*1.7))
			_halo(center,47,Color(1,.64,.17,.34))
			draw_texture_rect(art,Rect2((center-span*.5).round(),span),false,Color(dim,lift*(.61+.39*fade)))
			_glitter(center,ht*.22,Color("#ffd484"))
	else:
		var art := InventorySkin.furniture_preview(Salon.RARE[i])
		var w := roundi(art.get_width()*float(ht)/art.get_height())
		draw_texture_rect(art,Rect2(x-w/2,y-ht,w,ht),false,reveal)
		var center := Vector2(x,y-ht*.46)
		_halo(center,30+sin(t*2)*4,Color(tone,.22))
		if i==0:
			for k in 3:
				var phase := fmod(t*.57+k*.37,1)
				var at := (center+Vector2(13+phase*16+sin(t*4+k)*4,-16-phase*44)).round()
				var ink := Color("#ffdb8a",sin(phase*PI))
				draw_rect(Rect2(at,Vector2(4,3)),ink)
				draw_rect(Rect2(at+Vector2(3,-6),Vector2(1,7)),ink)
				draw_rect(Rect2(at+Vector2(4,-6),Vector2(3,2)),ink)
		elif i==1:
			for j in 7:
				var a := fmod(t*1.4+j*.31,1)
				var q := Vector2(x+sin(41*j)*w*.26,y-ht*(.61-.36*a))
				draw_rect(Rect2(q.round(),Vector2(1,5)),Color(tone,sin(PI*a)))
				_spark(q,tone,1)
			_glitter(center-Vector2(0,ht*.24),w*.4,tone)
		else:
			for j in 6:
				var a := .5+.5*sin(t*2.7+j*2)
				_halo(center+Vector2((j-2.5)*w*.09,(j%3-1)*9),9,Color(1,.62,.22,a*.64))
			_glitter(center,ht*.28,tone)
	if play>=0 and (active or mode==0):
		var age := maxf(0,play-delay)
		var alpha := 1-smoothstep(.15,1.3,age)
		_halo(Vector2(x,y-ht*lift),85,Color(1,.79,.42,alpha*.46))
		for j in 27:
			var a := j*2.4
			var radius := 28+age*(35+j%8*5)
			_spark(spot+Vector2(cos(a),sin(a))*radius+Vector2(0,24*age*age),Color(tone,alpha),j%4)


func _glitter(at: Vector2, amount: float, c: Color) -> void:
	for n in 9:
		var a := fmod(t*.4+n*.27,1)
		_spark(at+Vector2(sin(t+n*27)*amount,(1-2*a)*amount),Color(c,sin(PI*a)),1+n%3)


func _dinner() -> void:
	var row := Investment.RESIDENTS.find(featured)
	var ink: Color=TOASTS[maxi(0,row)]
	var phase := 1.0 if play<0 else smoothstep(0,1.05,play)
	if play>=0:
		for i in 4:
			var age := fposmod(play-i*.83,3.3)
			var origin := Vector2(149+i*119,99+(i*37)%66)
			if play<i*.83 or age>1.6: continue
			for k in 30:
				var r := Vector2.from_angle(k*2.4)
				var p := origin+r*(age*(38+k%5*5))+Vector2(0,age*age*28)
				_spark(p,Color(ink,1-age/1.6),2)
	var n := company.size()+1
	var reach := smoothstep(1.06,1.91,play)*(1-smoothstep(2.13,2.9,play))
	var lean := reach*minf(8.0,81.0/maxi(1,n-1)*.21)
	for i in n:
		var idx := (n-1)/2 + (-i/2 if i%2==0 else 1+i/2)
		var person := 0 if i==0 else Investment.RESIDENTS.find(company[i-1])+1
		var side := -1 if idx<n*.5 else 1
		var x := 320.0+(idx-(n-1)*.5)*minf(81,318.0/maxi(1,n-1))
		var appear := phase if i!=1 else minf(phase,.24+.76*change)
		var lift := sin(smoothstep(1.1,2.65,play)*PI)*4 if i<2 else 0.0
		if i<2: x-=side*lean
		var feet := Vector2(x+side*(1-appear)*96,233+sin(2.6*t+i)-lift)
		_halo(feet-Vector2(0,42),68,Color(ink,.34*appear))
		if i==1 and gain>0 and play>1.37 and play<3.9:
			var fill:=smoothstep(1.37,2.02,play)
			var pos:=(feet-Vector2(25,116+6*fill)).round()
			draw_rect(Rect2(pos,Vector2(50,17)),Color("#241b2d"))
			draw_rect(Rect2(pos+Vector2(2,13),Vector2(roundf(46*fill),2)),ink)
			draw_string(InventorySkin.FONT,pos+Vector2(0,11),"+%d"%roundi(gain*fill),HORIZONTAL_ALIGNMENT_CENTER,50,11,ink)
			preload("res://scripts/ui/journal_ink.gd").glyph(self,pos+Vector2(8,6),"rose",Color("#ed8294"))
			if gift_earned and fill>=1: _spark(pos+Vector2(40,7),Color("#ffd784"),4)
		var crop: Rect2=CROP[person]
		var origin := (crop.position.x-int(FEET[person]))*.5
		draw_set_transform(feet.round(),0,Vector2(1.45*(-1 if side>0 else 1),1.45))
		draw_texture_rect_region(CAST,Rect2(Vector2(origin,-73),crop.size*.5),crop,Color(1,1,1,appear))
		draw_set_transform(Vector2.ZERO)
	draw_set_transform(Vector2(320,275),0,Vector2(1,.086))
	draw_circle(Vector2.ZERO,198,Color(.04,.02,.08,.74))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(FEAST,Rect2(114,145,412,135),Rect2(8,58,1238,410))
	for x in [147,492]:
		_halo(Vector2(x,157),37,Color(1,.58,.12,.39+.09*cos(8*t+x)))
		_spark(Vector2(x,156+sin(t*11)),Color("#ffd784"),2)
	if play<0: return
	if n>1 and play>1.05 and play<2.92:
		# Place the two raised cups between the actual host and guest, even
		# when the seating changes from a pair to the full six-person table.
		var gap := minf(81,318.0/(n-1))
		var meet := Vector2(320+(gap*.5 if n%2 else 0.0),156)
		for side in [-1,1]:
			var at := meet+Vector2(side*lerpf(gap*.42,5.5,reach),32*(1-reach))
			# Articulated sleeve and cuff follow the goblet stem.
			var shoulder := meet+Vector2(side*(gap*.5-lean-5),168-meet.y)
			var wrist := at+Vector2(side*2,8)
			var elbow := shoulder.lerp(wrist,.5)+Vector2(side*2,6)
			var sleeve: Color=Color("#343045") if side<0 else [Color("#842337"),Color("#60405b"),Color("#75c0d1"),Color("#784029"),Color("#806c91")][row]
			var edge := Color("#24192f")
			var hand := Color("#eedace") if side<0 or row!=1 else Color("#a36556")
			var trim := Color("#e9b45e") if side<0 else hand.lightened(.24)
			for layer in 2:
				for part in 15:
					var blend := part/14.0
					var p := shoulder.lerp(elbow,2*blend) if part<7 else elbow.lerp(wrist,2*blend-1)
					var radius := (5 if part<5 else 4)-(1 if layer else 0)
					var cloth := sleeve.lightened(.09*sin(part*1.8))
					if part in [5,11]: cloth=trim.darkened(.16)
					if part>=12: cloth=hand
					draw_circle(p.round(),radius,edge if not layer else cloth)
					if layer:
						draw_rect(Rect2(p.round()-Vector2(1,radius-1),Vector2(2,1)),cloth.lightened(.34))
						draw_rect(Rect2(p.round()+Vector2(0,radius-1),Vector2(1,1)),cloth.darkened(.3))
			for k in 3:
				draw_rect(Rect2(elbow.round()+Vector2(side*(k+1),k-1),Vector2(1,1)),trim)
			draw_circle(wrist.round(),2,hand.lightened(.2))
			draw_set_transform(at.round(),-side*.18*reach)
			draw_rect(Rect2(-5,-1,11,5),Color("#4a2030"))
			draw_rect(Rect2(-4,0,9,5),Color("#e9af56"))
			draw_rect(Rect2(-4,0,9,2),Color("#ad203d"))
			draw_rect(Rect2(-3,1,1,3),Color("#fff4cb"))
			draw_rect(Rect2(-2,5,5,2),Color("#b57536"))
			draw_rect(Rect2(0,6,1,5),Color("#ffdf9d"))
			draw_rect(Rect2(-3,10,7,2),Color("#f0ba76"))
			draw_set_transform(Vector2.ZERO)
		var glint := sin(PI*smoothstep(1.87,2.28,play))
		_halo(meet,27,Color(1,.73,.33,glint*.7))
		_spark(meet,Color("#fff0a4",glint),glint*7)
	for j in 78:
		var age := fposmod(play*.35+j*.163,1)
		var pos := Vector2(40+j*137%562+sin(j+t*2)*23,52+age*246)
		var color := Color(ink,sin(PI*age)*smoothstep(0,1,play)*(1-smoothstep(5.9,7,play)))
		if row==0:
			draw_rect(Rect2(pos.round(),Vector2(3,2)),color)
			draw_rect(Rect2((pos+Vector2(1,signf(sin(t*4+j)))).round(),Vector2(2,2)),color)
		else: _spark(pos,color,1+j%3)
