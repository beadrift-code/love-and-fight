extends "res://tools/paint_cavern_actors.gd"
## Pixel puppets. Coordinates relative to a planted hip, with separate hand and foot keys.
const CAST := {
	"goblin_bomber":Vector2i(46,44), "mimic":Vector2i(38,32),
	"skeleton":Vector2i(50,48), "sniper_skeleton":Vector2i(56,48),
	"shadow_assassin":Vector2i(70,50), "crimson_warlock":Vector2i(68,60),
	"abyss_shieldbearer":Vector2i(70,58), "lava_golem":Vector2i(60,48),
}
const STEEL := "514863"
const EDGE := "8da5b6"
const ICE := "c4f2ec"
const BRASS := "ae6235"
const GOLD := "ffca68"
const RUBY := "fa4164"
const BONE := "d8b497"
const SOOT := "33253e"
const STRIDE := [0,4,0,-4,2,6,-1,1,3,4,6,3]
const HEAVE := [0,-1,0,-1,2,-1,3,-3,3,2,1,2]
const LEAN := [0,1,0,-1,-2,4,-4,0,-3,-2,3,1]
var f: int
var hip: Vector2i
var chest: Vector2i
var eye: Vector2i
var charged: bool
var release: bool

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	for kind in CAST:
		var size: Vector2i = CAST[kind]
		var atlas := Image.create(size.x*12,size.y,false,Image.FORMAT_RGBA8)
		for i in 12:
			f = i
			charged = f in WIND or f == 7
			release = f in ATTACK
			cell = Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
			hip = Vector2i(size.x/2-2+roundi(LEAN[f]*0.5),size.y-14+HEAVE[f])
			chest = hip+Vector2i(LEAN[f],-10)
			eye = chest+Vector2i(3,-7)
			match kind:
				"mimic": mimic()
				"lava_golem": golem()
				"goblin_bomber": goblin()
				"skeleton","sniper_skeleton": revenant(kind == "sniper_skeleton")
				"shadow_assassin","crimson_warlock": specter(kind == "crimson_warlock")
				"abyss_shieldbearer": knight()
			atlas.blit_rect(cell,Rect2i(Vector2i.ZERO,size),Vector2i(i*size.x,0))
		if atlas.save_png(ROOT+kind+".png") != OK:
			quit(1)
			return
	quit()

func gem(at: Vector2i, w: int, h: int, c: String, glint: String) -> void:
	oval(at.x,at.y,w+1,h+1,INK)
	oval(at.x,at.y,w,h,c)
	stroke(at+Vector2i(-w+1,-h+1),at+Vector2i(w-1,-h+1),glint)
	px(at.x-w+1,at.y-h+2,glint)

func bar(a: Vector2i, b: Vector2i, r: int, c: String, light: String) -> void:
	stroke(a,b,INK,r+1)
	stroke(a,b,c,r)
	stroke(a+Vector2i.UP*r,b+Vector2i.UP*r,light)

func flash(at: Vector2i, c: String, r:=3) -> void:
	stroke(at-Vector2i(r,0),at+Vector2i(r,0),c)
	stroke(at-Vector2i(0,r+1),at+Vector2i(0,r+1),c)
	oval(at.x,at.y,1,1,CREAM)

func boots(radius: int, tone: String, trim: String) -> void:
	for side in [-1,1]:
		var dx: int = (5+STRIDE[f])*side
		var foot := Vector2i(cell.get_width()/2-2+dx,cell.get_height()-3)
		if (f == 0 and side == -1) or (f == 2 and side == 1): foot.y -= 2
		var knee := (foot+hip)/2+Vector2i(3+HEAVE[f],0)
		bar(hip,knee,radius,tone,STEEL)
		bar(knee,foot,radius,tone,trim)
		gem(knee,radius+1,radius,STEEL,trim)
		bar(foot+Vector2i.LEFT,foot+Vector2i(3,0),1,SOOT,trim)

func cloak(length: int, c: String, highlight: String, seam: String) -> void:
	for j in 3:
		var anchor := chest+Vector2i(-4,j*3)
		var tail := anchor+Vector2i(-length+j*3,6+j*4+roundi(3*sin(f*1.6+j))-(6 if release else 0))
		var fold := (anchor+tail)/2+Vector2i(-1,2)
		shape([anchor,fold+Vector2i(-2,-3),tail,tail+Vector2i(4,2),hip+Vector2i(0,2)],INK)
		shape([anchor,fold+Vector2i(-1,-2),tail+Vector2i(2,0),hip],c)
		stroke(anchor,fold,highlight,1)
		stroke(fold,tail+Vector2i.RIGHT,highlight)
		stroke(fold+Vector2i(3,2),tail+Vector2i(4,1),seam)

func goblin() -> void:
	# Brass goggles, powder satchel, overarm throw.
	var moss := "568a49"
	var lime := "c4ea76"
	chest.y += 3
	eye = chest+Vector2i(3,-6)
	boots(1,SOOT,moss)
	gem(chest+Vector2i(-7,3),5,7,"704134",GOLD)
	for j in 3:
		bar(chest+Vector2i(-10+j*3,4),chest+Vector2i(-11+j*3,-4),1,"9d413e",HOT)
	gem(chest+Vector2i(0,5),6,6,"93482d",HOT)
	bar(chest+Vector2i(-3,0),hip+Vector2i(4,-1),1,BRASS,GOLD)
	bar(hip+Vector2i(-4,-1),hip+Vector2i(5,-1),1,SOOT,BRASS)
	gem(hip+Vector2i(2,-1),1,1,HOT,CREAM)
	var ear := eye+Vector2i(-11,-3)
	shape([ear,eye,eye+Vector2i(-3,5)],INK)
	shape([ear+Vector2i(1,1),eye,eye+Vector2i(-3,4)],moss)
	gem(eye,5,5,moss,lime)
	bar(eye+Vector2i(-5,-3),eye+Vector2i(4,-4),1,BRASS,HOT)
	for j in [-2,3]:
		gem(eye+Vector2i(j,-1),2,2,SOOT,GOLD)
		px(eye.x+j,eye.y-1,JADE if f!=6 else RUBY)
	stroke(eye+Vector2i(3,1),eye+Vector2i(7,1),lime)
	stroke(eye+Vector2i(0,3),eye+Vector2i(4,3),INK)
	px(eye.x+1,eye.y+3,CREAM)
	var hand := chest+Vector2i(7,7)
	if charged: hand = chest+Vector2i(-9,-4 if f==4 else -8)
	if release: hand = chest+Vector2i(9,-5 if f==5 else 2)
	bar(chest+Vector2i(-3,0),hand,1,moss,lime)
	if not release:
		var powder := hand+Vector2i(1,-4)
		gem(powder,4,4,SOOT,EDGE)
		stroke(powder+Vector2i(0,-4),powder+Vector2i(3,-6),BRASS)
		if charged: flash(powder+Vector2i(3,-6),HOT,2)
	gem(hand,2,1,moss,lime)

func mimic() -> void:
	# Hinged lid. Sleep is completely sealed. The first twitch exposes the pupil.
	var pivot := Vector2i(6,19+HEAVE[f])
	var lift: int = [0,5,4,6,9,17,2,14,13,16,12,6][f]
	var tip := pivot+Vector2i(25-lift/2,-lift)
	if f != 0:
		for side in [-1,1]:
			bar(Vector2i(18+side*8,25),Vector2i(18+side*(11+STRIDE[f]/2),29),1,"75426e",RUBY)
		shape([pivot,tip,Vector2i(31,24),Vector2i(7,25)],"3c132d")
		var pupil := Vector2i(19,20-lift/3)
		gem(pupil,4,3,RUBY,HOT)
		stroke(pupil-Vector2i.UP*2,pupil+Vector2i.UP*2,INK)
		if release:
			var tongue := Vector2i(35,13+HEAVE[f]*3)
			bar(Vector2i(22,21),tongue,1,"bd2958",RUBY)
	bar(Vector2i(9,25),Vector2i(28,25),4,"733641",BRASS)
	bar(Vector2i(6,28),Vector2i(31,28),1,BRASS,GOLD)
	for x in [9,26]:
		bar(Vector2i(x,21),Vector2i(x,28),1,BRASS,HOT)
	for i in 7:
		var q := Vector2i(Vector2(pivot).lerp(Vector2(tip),i/6.0))
		if f != 0:
			stroke(q,q+Vector2i(1,3+i%2),BONE)
			stroke(Vector2i(10+3*i,22),Vector2i(11+3*i,19-i%2),CREAM)
	var up := Vector2i(-lift/5,-4)
	bar(pivot+up,tip+up,3,"9b4933",HOT)
	bar(pivot,tip,1,BRASS,GOLD)
	for t in [0.12,0.52,0.90]:
		var at := Vector2i(Vector2(pivot).lerp(Vector2(tip),t))
		bar(at,at+up,1,BRASS,GOLD)
	gem((pivot+tip)/2,2,2,BRASS,CREAM)
	if f==0: px(18,20,INK)


func revenant(sniper: bool) -> void:
	var cloth := "234258" if sniper else "803247"
	var trim := JADE if sniper else HOT
	boots(1,STEEL,BONE)
	cloak(12,cloth,trim,STEEL)
	bar(chest,hip,2,SOOT,BONE)
	for i in 4:
		var rib := chest+Vector2i(-4+i%2,1+i*2)
		bar(rib,rib+Vector2i(8,1),0,BONE,CREAM)
	stroke(chest,hip,BONE)
	bar(hip+Vector2i(-4,0),hip+Vector2i(4,0),1,cloth,BRASS)
	gem(eye,5,5,BONE,CREAM)
	bar(eye+Vector2i(0,4),eye+Vector2i(4,4),1,BONE,CREAM)
	for j in 3: px(eye.x+2*j,eye.y+4,SOOT)
	for j in [-1,4]:
		gem(eye+Vector2i(j,0),1,1,INK,SOOT)
		px(eye.x+j,eye.y,trim)
	if sniper:
		gem(eye+Vector2i(-2,-4),6,3,cloth,EDGE)
		bar(eye+Vector2i(-6,-3),eye+Vector2i(6,-3),1,STEEL,ICE)
		gem(eye+Vector2i(4,-1),2,2,"3c172a",BRASS)
		px(eye.x+4,eye.y-1,RUBY)
		if f==9: flash(eye+Vector2i(5,-1),RUBY)
	else:
		bar(eye+Vector2i(-5,-4),eye+Vector2i(4,-4),1,cloth,RUBY)
		stroke(eye+Vector2i(-5,-4),eye+Vector2i(-12,-7+STRIDE[f]),cloth,1)
	var shoulder := chest+Vector2i(-4,0)
	var hand := chest+Vector2i(6,6)
	if charged: hand = chest+Vector2i(0,-1)
	if release: hand = chest+Vector2i(4,0)
	bar(shoulder,hand,1,STEEL,BONE)
	gem(shoulder,3,2,STEEL,EDGE)
	if sniper:
		var pivot := hand+Vector2i(7,0 if charged or release else 3)
		bar(hand+Vector2i(-4,0),pivot,1,BRASS,EDGE)
		for side in [-1,1]:
			var end := pivot+Vector2i(-3,7*side)
			stroke(end,hand,EDGE)
			bar(pivot,end,0,STEEL,ICE)
		if charged: stroke(hand,pivot+Vector2i(6,0),RUBY)
	else:
		var angle: float = [-1.22,-1.16,-1.26,-1.31,-1.06,-0.1,-1.84,-1.55,-0.62,-0.24,0.26,-0.73][f]
		var d := Vector2.from_angle(angle)
		var tip := hand+Vector2i(d*(9 if release else 14))
		bar(hand-Vector2i(d*11),tip,1,"794235",BRASS)
		bar(tip-Vector2i(d*5),tip,1,EDGE,ICE)
		stroke(tip-Vector2i(d*6),tip-Vector2i(d*4+d.orthogonal()*4),GOLD)
		if f==9: flash(tip,HOT)
	gem(hand,1,1,BONE,CREAM)

func specter(mage: bool) -> void:
	var dark := "602140" if mage else "332556"
	var fold := "a63353" if mage else "53459a"
	var trim := HOT if mage else "b19cff"
	var glow := RUBY if mage else "90faff"
	if mage:
		var hover := roundi(2*sin(f*1.5))
		hip.y += hover
		chest.y += hover
		eye.y += hover
		for j in 5:
			var root := chest+Vector2i(j*2-5,4)
			var end := root+Vector2i(-7+j*2,14+(j%2)*5+HEAVE[f])
			shape([root+Vector2i(-5,0),end,root+Vector2i(4,0)],INK)
			shape([root+Vector2i(-3,0),end+Vector2i.UP,root+Vector2i(3,0)],dark)
			stroke(root,end+Vector2i.UP,fold)
			px(end.x,end.y+1,trim)
	else: boots(2,SOOT,fold)
	cloak(18,dark,fold,trim)
	gem(chest+Vector2i(0,4),5,7,dark,fold)
	bar(chest+Vector2i(-5,0),hip+Vector2i(4,0),1,fold,trim)
	gem(eye+Vector2i(-2,-1),7,7,fold,trim)
	gem(eye+Vector2i(1,1),4,4,INK,dark)
	bar(eye+Vector2i(-5,-1),eye+Vector2i(1,-7),1,dark,trim)
	stroke(eye+Vector2i(1,-7),eye+Vector2i(6,-1),trim)
	stroke(eye+Vector2i(-2,0),eye+Vector2i(1,1),glow)
	px(eye.x+4,eye.y,glow)
	bar(eye+Vector2i(-6,5),eye+Vector2i(5,4),1,dark,fold)
	if mage:
		for j in [-1,1]:
			var horn := eye+Vector2i(j*7,-2)
			bar(horn,horn+Vector2i(j*2,-6),1,BRASS,GOLD)
			stroke(horn+Vector2i(j*2,-6),horn+Vector2i(j*1,-9),GOLD)
		gem(eye+Vector2i(1,-4),1,2,RUBY,CREAM)
		var palm := chest+Vector2i(10,4)
		if charged: palm += Vector2i(-2,-9)
		if release: palm += Vector2i(7,-2)
		bar(chest+Vector2i(-3,1),palm,2,dark,fold)
		gem(palm,2,1,BRASS,GOLD)
		var orb := palm+Vector2i(0,-6 if not charged else -9)
		var radius := 5 if charged else 3
		if not release:
			gem(orb,radius,radius,"961d4b",RUBY)
			flash(orb,GOLD,radius-1)
			for i in 7:
				var p := orb+Vector2i(Vector2.from_angle(i*TAU/7+f*.4)*(radius+2))
				px(p.x,p.y,RUBY)
		else: flash(palm+Vector2i(4,-3),RUBY,4)
	else:
		for side in [-1,1]:
			var hand := chest+Vector2i(7*side,7)
			if charged: hand += Vector2i(-6,-9 if side < 0 else -3)
			if release: hand += Vector2i(6,-9 if f==5 else -2)
			bar(chest+Vector2i(3*side,0),hand,1,SOOT,fold)
			var tip := hand+Vector2i(9*side,(-4 if charged or release else 6))
			bar(hand,tip,1,STEEL,ICE)
			stroke(hand+Vector2i(0,-2),hand+Vector2i(0,2),GOLD)
			gem(hand,1,1,fold,trim)
			if f==9: flash(tip,glow,2)

func knight() -> void:
	boots(2,STEEL,ICE)
	cloak(16,"3a2747","95314e",BRASS)
	gem(chest+Vector2i(-1,5),9,8,STEEL,EDGE)
	for i in 3:
		bar(chest+Vector2i(-7,3+i*3),chest+Vector2i(6,5+i*3),1,SOOT,EDGE)
	var helm := eye+Vector2i(0,-2)
	gem(helm,7,8,STEEL,ICE)
	for j in [-1,1]:
		var horn := helm+Vector2i(j*6,-3)
		bar(horn,horn+Vector2i(j*4,-6),1,BRASS,GOLD)
		stroke(horn+Vector2i(j*4,-6),horn+Vector2i(j*4,-10),GOLD)
	bar(helm+Vector2i(-4,0),helm+Vector2i(7,-1),1,INK,EDGE)
	stroke(helm+Vector2i(-2,0),helm+Vector2i(6,-1),HOT)
	bar(helm+Vector2i(3,-4),helm+Vector2i(3,6),0,BRASS,GOLD)
	gem(chest+Vector2i(-8,0),6,4,STEEL,EDGE)
	var center := chest+Vector2i(9,4)
	if charged: center += Vector2i(-3,-3)
	if release: center += Vector2i(6,1)
	bar(chest,center,2,STEEL,EDGE)
	for band in 3:
		var w := 9-band
		var h := 14-band
		var border: String = [INK,GOLD,"26364b"][band]
		shape([center+Vector2i(-w,-h+4),center+Vector2i(1,-h),center+Vector2i(w,-h+5),center+Vector2i(w,h-6),center+Vector2i(1,h),center+Vector2i(-w,h-5)],border)
	for j in [-1,1]:
		stroke(center,center+Vector2i(6*j,-6),BRASS,1)
		stroke(center,center+Vector2i(6*j,-7),GOLD)
		stroke(center+Vector2i(j*5,-2),center+Vector2i(j*4,5),EDGE)
	stroke(center+Vector2i(0,-9),center+Vector2i(0,10),GOLD)
	gem(center,3,4,BRASS,HOT)
	if charged or release: flash(center,CREAM,5)
	else: gem(center,1,2,RUBY,HOT)

func golem() -> void:
	boots(3,SOOT,HOT)
	var lava := "ff642c"
	var glow := CREAM if charged else GOLD
	var core := chest+Vector2i(0,3)
	gem(core,12,12,"3e3246",STEEL)
	for j in [-1,1]:
		var shoulder := chest+Vector2i(j*10,0)
		var hand := shoulder+Vector2i(j*6,11)
		if charged: hand += Vector2i(-1,-20 if f==4 else -24)
		elif release: hand += Vector2i(1 if j>0 else 8,2)
		else: hand.y += STRIDE[f]*j
		bar(shoulder,hand,4,"512e3a",lava)
		gem(shoulder,6,6,SOOT,STEEL)
		gem(hand,6,6,STEEL,EDGE)
		for i in 3:
			var knuckle := hand+Vector2i(-4+i*4,2)
			bar(knuckle,knuckle+Vector2i(0,3),1,SOOT,lava)
		stroke(shoulder+Vector2i(-3,3),shoulder,lava)
		stroke(shoulder,shoulder+Vector2i(4,1),glow)
		for k in 3:
			var start := core+Vector2i(0,k*3)
			bar(start,start+Vector2i(j*8,-4),1,SOOT,lava)
	gem(eye+Vector2i(-1,0),7,6,SOOT,STEEL)
	bar(eye+Vector2i(-4,0),eye+Vector2i(6,0),1,INK,lava)
	stroke(eye,eye+Vector2i(4,0),glow)
	gem(core,4,5,"aa3340",lava)
	gem(core,2,3,lava,glow)
	if charged: flash(core,glow,5)
