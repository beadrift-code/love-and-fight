extends Control
## The three front elevations use one 336 px atlas cell each. Animations use
## elapsed scene time only. No visual effect consumes a game RNG draw.
const Investment := preload("res://scripts/data/estate_terrace.gd")
const BACK := preload("res://assets/sprites/terrace/overlook.png")
const SHEET := preload("res://assets/sprites/terrace/works.png")
const CAST := preload("res://assets/sprites/terrace/residents.png")
# Original art has asymmetric capes, so the pivot lies between the feet.
const FEET := [97,229,356,95,231,362]
const CROP := [Rect2(36,2,92,148),Rect2(171,2,100,148),Rect2(302,2,106,148),
	Rect2(40,152,96,148),Rect2(170,152,90,148),Rect2(312,152,90,148)]
const INKS := [Color("#ff9a91"),Color("#f6ca76"),Color("#85ebff")]
const X := [149,320,491]
const FLOOR := 270
const STARS := [
	[Vector2(-61,-10),Vector2(-37,-24),Vector2(-13,-10),Vector2(0,-17),Vector2(13,-10),Vector2(37,-24),Vector2(61,-10),Vector2(28,-6),Vector2(0,19),Vector2(-28,-6),Vector2(-61,-10)],
	[Vector2(-48,-21),Vector2(-39,3),Vector2(-23,18),Vector2(0,23),Vector2(23,18),Vector2(39,3),Vector2(48,-21)],
	[Vector2(-46,-18),Vector2(-62,-4),Vector2(-36,2),Vector2(-46,-18),Vector2(0,14),Vector2(41,-13),Vector2(56,-4),Vector2(30,3),Vector2(41,-13)]
]
var selected := 0
var clean := false
var t := 0.0
var rise := 1.0
var lit := -1
var festival := -1.0
var exchange := 1.0
var guest := ""
var plate: Texture2D
var sky := -1
var glow := GradientTexture2D.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	glow.width=96
	glow.height=96
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1,.5)
	glow.gradient=Gradient.new()
	glow.gradient.offsets=PackedFloat32Array([0,.28,1])
	glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.5),Color(1,1,1,0)])
	update_display()


func update_display() -> void:
	var state := Investment.book()
	guest=state.get("garden","")
	if not guest.is_empty() and guest not in Investment.guests(): guest=""
	var id: String = state.get("cabinet","")
	plate=InventorySkin.item_preview(id) if not id.is_empty() else null
	sky=int(state.get("orrery","-1"))


func commission(index: int) -> void:
	lit=index
	rise=0
	AudioManager.play_sfx("sfx_unlock",-4,.02)
	update_display()


func celebrate() -> void:
	festival=0
	AudioManager.play_sfx("sfx_bond_up",-6,.02)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	t+=delta
	exchange=minf(1,exchange+delta*1.8)
	if rise<1:
		var prior := rise
		rise=minf(1,rise+delta*.8)
		if prior<.6 and rise>=.6:
			AudioManager.play_sfx(["sfx_wish_vivian","sfx_exhibit","sfx_star_cast"][lit],-4,.02)
	if festival>=0:
		festival+=delta
		if festival>8: festival=-1
	queue_redraw()


func _halo(p: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(glow,Rect2((p-Vector2.ONE*r).round(),Vector2.ONE*roundf(2*r)),false,c)


func _spark(p: Vector2, c: Color, radius: float) -> void:
	var r := maxi(1,roundi(radius))
	var xy := p.round()
	if r>1:
		draw_rect(Rect2(xy-Vector2(r,0),Vector2(2*r+1,1)),c)
		draw_rect(Rect2(xy-Vector2(0,r),Vector2(1,2*r+1)),c)
	draw_rect(Rect2(xy,Vector2.ONE),Color(1,1,.92,c.a))


func _draw() -> void:
	draw_texture_rect(BACK,Rect2(0,0,640,360),false)
	for k in 44:
		var blink := pow(maxf(0,sin(t*1.4+k*8.51)),5)
		if blink>.08: _spark(Vector2(74+k*73%488,7+k*37%104),Color(.82,.88,1,blink),2*blink)
	for x in [39,599]:
		_halo(Vector2(x,124),33,Color(1,.47,.1,.16+.03*cos(t*6+x)))
	if sky>=0: _chart()
	if festival>=0: _lanterns()
	for index in 3: _place(index)
	if not clean:
		var at := Vector2(X[selected],282)
		draw_rect(Rect2(at-Vector2(30,0),Vector2(60,1)),Color("#ffe3ac"))
		for dx in range(-4,5): draw_rect(Rect2(at+Vector2(dx,-4+abs(dx)),Vector2(1,9-2*abs(dx))),INKS[selected])


func _place(i: int) -> void:
	var x: int = X[i]
	var owns := Investment.built(Investment.IDS[i])
	if not owns and clean: return
	if not owns and i!=selected:
		var at:=Vector2(x,FLOOR-26)
		var tone:=Color(INKS[i],.53)
		if i==0:
			for j in 5: draw_circle((at+Vector2.from_angle(j*TAU/5)*7).round(),4,tone,false,1)
			draw_line(at+Vector2(0,9),at+Vector2(0,19),tone,1)
		elif i==1:
			draw_rect(Rect2(at-Vector2(10,10),Vector2(20,22)),tone,false,2)
			draw_rect(Rect2(at+Vector2(-14,12),Vector2(28,2)),tone)
		else:
			draw_arc(at,12,0,TAU,18,tone,1)
			for dx in [-8,0,8]: _spark(at+Vector2(dx,dx*.5),tone,2)
		return
	var fraction := smoothstep(.0,.73,rise) if i==lit else 1.0
	var ink: Color = INKS[i]
	var height := roundi(168*fraction)
	if height==0: return
	var c := Color.WHITE if owns else Color(.73,.83,1,.48)
	if owns:
		_halo(Vector2(x,FLOOR-60),97,Color(ink,.12*fraction))
		draw_set_transform(Vector2(x,FLOOR-1),0,Vector2(1,.13))
		draw_circle(Vector2.ZERO,75,Color(.09,.04,.14,.64*fraction))
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(SHEET,Rect2(x-84,FLOOR-height,168,height),Rect2(i*336,336-height*2,336,height*2),c)
	if not owns: return
	if i==lit and rise<1:
		var alpha := 1-smoothstep(.66,1,rise)
		_halo(Vector2(x,FLOOR-height),79,Color(ink,alpha*.65))
		draw_rect(Rect2(x-80,FLOOR-height,160,2),Color("#ffeac0",alpha))
		for j in 38:
			var age := fmod(rise*2.4+j*.38,1.0)
			_spark(Vector2(x-76+j*47%153,FLOOR-height+age*59-7),Color(ink,alpha*(1-age)),j%4)
	if fraction<1: return
	match i:
		0: _garden(x)
		1: _exhibit(x)
		2: _instrument(x)


func _person(row: int, feet: Vector2, flip: bool, appear: float) -> void:
	var source: Rect2 = CROP[row]
	var lean := smoothstep(.0,.22,appear)
	var dy := roundf((1-lean)*4)
	draw_set_transform(feet.round(),0,Vector2(1,.18))
	draw_circle(Vector2.ZERO,16,Color(.06,.045,.11,.57*appear))
	draw_set_transform(feet.round(),0,Vector2(-1 if flip else 1,1))
	var left := (source.position.x-int(FEET[row]))*.5
	var body := Rect2(Vector2(left,dy-73),source.size*.5)
	draw_texture_rect_region(CAST,body,source,Color(1,1,1,appear))
	draw_set_transform(Vector2.ZERO)
	if row==5: _halo(feet+Vector2(-15,-27),17,Color(.28,1,.92,appear*.35))


func _garden(x: int) -> void:
	for side in [-1,1]:
		_halo(Vector2(x+side*25,177),24,Color(1,.63,.17,.37+.08*sin(t*5+side)))
		_halo(Vector2(x+side*56,252),28,Color(1,.48,.16,.32+.08*cos(t*9+side)))
	var visitor := Investment.RESIDENTS.find(guest)
	_person(0,Vector2(x-18 if visitor>=0 else x,272),false,1)
	if visitor>=0:
		var fade := smoothstep(0,1,exchange) if selected==0 else 1.0
		_person(visitor+1,Vector2(x+17+12*(1-fade),272),true,fade)
	for n in 13:
		var a := fmod(t*.22+n*.239,1)
		var point := Vector2(x-67+(n*31)%134+sin(t*2+n)*10,130+a*137).round()
		draw_rect(Rect2(point,Vector2(2+int(sin(n+t)>0),2)),Color("#ff797c",sin(a*PI)*.86))


func _exhibit(x: int) -> void:
	if plate==null: return
	var fade := smoothstep(0,1,exchange) if selected==1 else 1.0
	var pos := Vector2(x,189+roundf(sin(t*1.7)*2+7*(1-fade)))
	_halo(pos,43,Color(.98,.6,.14,.31*fade))
	var span := (plate.get_size()*71.0/maxf(plate.get_width(),plate.get_height())).round()
	draw_texture_rect(plate,Rect2((pos-span*.5).round(),span),false,Color(1,1,1,fade))
	for n in 5:
		var a := fmod(t*.38+.2*n,1.0)
		_spark(pos+Vector2(sin(t*1.3+n*3)*34,34-a*69),Color(1,.87,.49,sin(a*PI)),2)


func _instrument(x: int) -> void:
	var p := Vector2(x,169)
	_halo(p,25+sin(t*2)*4,Color(.15,.87,1,.58))
	for i in 3:
		var orbit := t*(.74+i*.19)+TAU*i/3.0
		var at := p+Vector2(cos(orbit)*(42+9*i),sin(orbit)*(17+6*i)).rotated(-.28)
		_halo(at,10,Color(.4,.69,1,.6))
		_spark(at,Color("#aff6ff"),3)
	_spark(p,Color("#deffff"),3+sin(t*3)*2)


func _chart() -> void:
	var pts: Array = STARS[sky]
	var phase := smoothstep(0,1,exchange) if selected==2 else 1.0
	var at := Vector2(436,70)
	var trace := phase*(pts.size()-1)
	for i in pts.size():
		var point: Vector2 = at+pts[i]
		if i>0:
			var from: Vector2 = at+pts[i-1]
			var until := from.lerp(point,clampf(trace-i+1,0,1))
			draw_line(from,until,Color(.62,.89,1,.6),1)
		if i>trace: break
		_halo(point,10,Color(.43,.77,1,.47))
		_spark(point,Color("#d2f7ff"),2.7+sin(t*2+i))
	var comet := fmod(t,4.5)
	if comet<1:
		var head := Vector2(360-204*comet,98*comet)
		for k in 16: draw_rect(Rect2((head+Vector2(2*k,-k)).round(),Vector2(2,1)),Color(.71,.98,1,(1-k/16.0)*sin(comet*PI)))
		_spark(head,Color(1,1,1,sin(comet*PI)),3)


func _lanterns() -> void:
	for n in 42:
		var age := festival-float(n*37%47)*.068
		if age<=0: continue
		var life := smoothstep(0,.44,age)*(1-smoothstep(7,8,festival))
		var p := Vector2(90+n*73%461+sin(n+age*1.3)*12,241-age*(42+n*11%42)).round()
		if p.y< -14: continue
		var s := .5+.25*(n%4)
		_halo(p,23*s,Color(1,.49,.16,life*(.49+.08*sin(8*t+n))))
		if n%4==0:
			_spark(p,Color(1,.8,.27,life),2)
			continue
		# Translucent silk on bamboo hoops. The flame and tassels move
		# independently of the rising shell.
		draw_set_transform(p,0,Vector2(s,s))
		var edge := Color("#862736",life)
		var gold := Color("#ffb14a",life)
		var core := Color("#fff5b0",life)
		draw_rect(Rect2(-5,-7,10,13),edge)
		draw_rect(Rect2(-6,-5,12,9),Color("#e25e2b",life))
		draw_rect(Rect2(-4,-6,8,11),gold)
		draw_rect(Rect2(-3,-6,6,10),Color("#ffd761",life))
		draw_rect(Rect2(-2,-4,4,8),core)
		draw_rect(Rect2(-4,-8,8,2),edge)
		draw_rect(Rect2(-3,-8,6,1),gold)
		for dy in [-4,3]: draw_rect(Rect2(-5,dy,10,1),Color("#ff9934",life*.64))
		draw_rect(Rect2(-4,5,8,2),edge)
		draw_rect(Rect2(-3,5,6,1),gold)
		draw_rect(Rect2(-1,2+roundf(sin(t*11+n)),2,3),core)
		draw_rect(Rect2(0,7,1,2),edge)
		draw_rect(Rect2(roundf(sin(t*3+n))-1,9,2,2),gold)
		draw_set_transform(Vector2.ZERO)
