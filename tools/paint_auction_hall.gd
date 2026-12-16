extends SceneTree
## Run with godot --headless --script res://tools/paint_auction_hall.gd.
## The back wall, table and masked walk cycles are baked at the UI's native resolution.
const OUT := "res://assets/sprites/auction/"
const DARK := "110f19"
const OAK := "423134"
const EDGE := "75523c"
const METAL := "9d7042"
const GILT := "d19b56"
const IVORY := "ffdf96"
var canvas: Image
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 4917
	canvas = Image.create(402,322,false,Image.FORMAT_RGBA8)
	walls()
	boards()
	for side in [-1,1]:
		drapery(side)
		chandelier(201+side*120)
		sconce(201+side*154)
	rostrum()
	grain()
	var err := canvas.save_png(OUT+"quiet_hall.png")
	canvas = Image.create(48*8,116*4,false,Image.FORMAT_RGBA8)
	for variant in 4:
		for pose in 8:
			patron(variant,pose)
	quit(0 if err==OK and canvas.save_png(OUT+"hall_crowd.png")==OK else 1)


func box(x: int,y: int,w: int,h: int,tone: String) -> void:
	canvas.fill_rect(Rect2i(x,y,w,h), Color(tone))


func bar(x: int,y: int,half: int,h: int,tone: String) -> void:
	box(x-half,y,half*2+1,h,tone)


func line(x: int,y: int,xx: int,yy: int,tone: String,w:=1) -> void:
	var steps := maxi(1,maxi(absi(xx-x),absi(yy-y)))
	for i in steps+1:
		var t := float(i)/steps
		box(roundi(lerpf(x,xx,t)),roundi(lerpf(y,yy,t)),w,w,tone)


func arch(cx: int,y: int,r: int,ink: String) -> void:
	for i in r+1:
		var x := roundi(sqrt(r*r-i*i))
		for sign_x in [-1,1]:
			box(cx+sign_x*x,y-i,1,1,ink)
			box(cx+sign_x*i,y-x,1,1,ink)
	box(cx-r,y,1,211-y,ink)
	box(cx+r,y,1,211-y,ink)


func walls() -> void:
	canvas.fill(Color("24252c"))
	for y in 211:
		var dx := roundi(sqrt(maxi(0,85*85-maxi(0,109-y)**2)))
		bar(201,y,dx,1,"323039")
	# Recessed panels, dull brass fillets, tall central niche.
	for sx in [-1,1]:
		for x in [139,101]:
			var cx: int = 201+sx*x
			bar(cx,72,15,119,DARK)
			bar(cx,74,14,116,"484042")
			bar(cx,76,13,113,"26242c")
			for sy in [-1,1]:
				for k in [-1,1]:
					line(cx+k*13,132+sy*47,cx+k*6,132+sy*55,"524034")
		for x in [34,39,44]:
			line(201+sx*(x+85),0,201+sx*(x+60),68,DARK,4)
	for k in 2:
		var r := 81 if k==0 else 157
		var y := 108 if k==0 else 76
		var inks := [DARK,"573d33","292128",EDGE,"372932","33242a","211b23","2c2327","4c352e","654736","221820",DARK]
		for i in inks.size(): arch(201,y,r+i,inks[i])
		if k==0:
			for n in 13:
				var a := PI*n/12.0
				line(201+roundi(84*cos(a)),108-roundi(84*sin(a)),201+roundi(89*cos(a)),108-roundi(89*sin(a)),DARK)
	for sx in [-1,1]:
		var x: int = 201+sx*87
		for i in 6:
			bar(x,103+i*2,10-i,2,[DARK,EDGE,"382931",DARK,"674837",OAK][i])
			bar(x,198+i*2,6+i,2,[OAK,EDGE,DARK,OAK,"2a2028",DARK][i])
		for dx in [-3,0,3]: box(x+dx,116,1,79,"4c3534")
	for y in [65,69,70,72,184,187,190,192,203,207]:
		var width := 104 if y<100 else 107
		for sx in [-1,1]:
			var x: int = 201+sx*width
			line(x,y,x+sx*110,y+(24 if y>120 else -24),EDGE if y%2==0 else DARK,2)
	for y in [185,188,190,204,208]:
		bar(201,y,80,2,DARK if y%2==0 else OAK)
	for sx in [-1,1]:
		for n in range(0,5):
			var dx: int = 201+sx*(20+n*34)
			box(dx,192,2,12,DARK)


func boards() -> void:
	for y in range(210,322):
		var t := (y-210)/112.0
		bar(201,y,202,1,["37252a","473032","422d2e","39272b"][floori(t*11)%4])
	for i in range(-14,15):
		line(201+i*21,210,201+i*57,321,"251a22")
	for i in 400:
		box(rng.randi_range(0,400),rng.randi_range(211,321),rng.randi_range(3,23),1,"523634" if i%2 else "2d1e26")
	for i in 3:
		var y := 265-i*11
		var r := 185-i*16
		bar(201,y,r,10,"18151d")
		bar(201,y+1,r,1,EDGE)
		bar(201,y+4,r-1,4,"33232a")
		for j in 10: bar(201,y-10+j,r-14+j,1,"4c3231")


func drapery(side: int) -> void:
	for y in 254:
		var w := roundi(10+31*pow(absf(y-138.0)/138,1.65))
		var x := 201+side*(201-w)
		for i in w:
			var fold := sin(22.0*i/w+y*.006)+.48*sin(52.0*i/w)
			var v := clampi(roundi(2+fold*1.5),0,4)
			box(x+i*side,y,1,1,["180f1c","25121f","301826","421b28","572331"][v])
		box(x,y,1,1,"73402e")
		box(x+side*2,y,1,1,"72332e")
	var knot := 201+side*189
	line(knot,143,knot+side*17,138,METAL,3)
	line(knot,142,knot+side*17,137,GILT)
	line(knot,146,knot-side*4,159,EDGE,2)
	for i in 10: bar(knot-side*4,159+i,1+i/4,1,METAL if i%3 else EDGE)


func flame(x: int,y: int) -> void:
	bar(x,y,1,5,"ff9e3f")
	bar(x,y+1,2,3,"ffbd57")
	box(x,y-2,1,6,"fff3be")
	bar(x,y+2,1,2,"fff6d9")
	bar(x,y+6,1,6,"c4915a")
	box(x-1,y+6,1,5,IVORY)
	bar(x,y+12,3,2,DARK)
	bar(x,y+12,2,1,METAL)


func chandelier(cx: int) -> void:
	for y in range(0,27,5):
		bar(cx,y,1,5,DARK)
		box(cx-1,y+1,1,3,EDGE)
	for i in [-1,1]:
		line(cx,23,cx+i*19,56,DARK,2)
		line(cx,24,cx+i*18,55,EDGE)
		line(cx,64,cx+i*17,58,DARK,2)
	bar(cx,26,2,45,DARK)
	box(cx+1,26,1,45,"785139")
	for i in 51:
		var d := absi(i-25)
		var top := 54-d*d/130
		box(cx+i-25,top,1,6,DARK)
		box(cx+i-25,top,1,1,METAL)
		box(cx+i-25,top+4,1,1,EDGE)
	for i in range(-2,3): flame(cx+11*i,41-i*i)
	for i in 8:
		bar(cx,67+i,4-i/2,1,METAL if i==2 else "382829")


func sconce(cx: int) -> void:
	bar(cx,111,4,28,DARK)
	bar(cx,114,2,22,EDGE)
	for i in 14:
		var w := mini(4,1+mini(i,13-i))
		bar(cx,103+i,w,1,METAL)
		bar(cx,103+i,w-1,1,"ffe298")
		box(cx,103+i,1,1,"fff2b8")
	bar(cx,117,6,2,DARK)
	bar(cx,117,5,1,GILT)
	bar(cx,120,3,2,METAL)
	bar(cx,129,4,2,DARK)


func rostrum() -> void:
	for y in 7: bar(201,252+y,61-absi(y-3)*6,1,"241721")
	for y in 60:
		var r := 37 if y<51 else 39+(y-51)/2
		bar(201,196+y,r,1,DARK)
		bar(201,196+y,r-2,1,OAK)
		bar(201,196+y,r-5,1,"211920")
		for side in [-1,1]: box(201+side*(r-4),196+y,1,1,EDGE)
	bar(201,251,42,1,METAL)
	# A low, draped velvet auction block with a lit upper plane and scalloped hem.
	for i in 95:
		var x := i-47
		var h := roundi(19+12*cos(x*.084))
		var fold := roundi(2.5+1.5*cos(x*.084)+.8*sin(x*.4))
		if absi(x)>36: h=37+roundi(4*sin(x*.8))
		for j in h:
			var v := clampi(fold+roundi(1.1*sin(j*.52-3*cos(x*.07)))-j/9,0,5)
			box(201+x,197+j,1,1,["311823","461c2a","592433","6d2938","813544","973b50"][v])
		box(201+x,196+h,1,1,EDGE)
		box(201+x,194+h,1,1,METAL)
		box(201+x,197+h,1,2,DARK)
	for i in 11:
		bar(201,188+i,40+roundi(i*.7),1,["562332","853044","903947","933949","9a3e4e","a44151","b24858","ac4955","963c4c","753043","582232"][i])
	bar(201,197,46,1,"c47b5d")


func grain() -> void:
	for y in 322:
		for x in 402:
			var c := canvas.get_pixel(x,y)
			var n := rng.randf_range(-.009,.009)
			var shade := 1.0-.18*absf(x-201)/201
			canvas.set_pixel(x,y,Color(c.r*shade+n,c.g*shade+n,c.b*shade+n))


func patron(variant: int,frame: int) -> void:
	# A single anonymous coat, with arm swing and four slightly different fits.
	var step := sin(TAU*frame/8.0)
	var x := frame*48+24+roundi(step)
	var y := variant*116+2+roundi(1.4*absf(step))
	var width := 12+variant%3
	var face := "ffffff"
	# Curved crown and tapered nape. No hats, hair or costumes to identify.
	var profile := [2,4,6,7,7,8,8,8,8,8,8,8,8,8,7,7,6,6,5,5]
	for i in profile.size():
		var r: int = profile[i]-int(variant==1)
		bar(x+int(variant==3 and i<12),y+i,r,1,face)
	bar(x,y+17,5,6,face)
	for i in range(22,72):
		var r := mini(width,8+(i-22))+maxi(0,i-52)/8
		bar(x,y+i,r,1,face)
	for side in [-1,1]:
		var swing := roundi(step*side*3)
		var arm: int = x+side*(width+2)
		line(x+side*6-2,y+20,arm-2,y+24,face,5)
		line(arm-3,y+25,arm-3+side*2,y+33,face,7)
		line(arm-3+side*2,y+33,arm-3+side*(2+swing/2),y+55+swing,face,7)
		bar(arm+side*(2+swing/2),y+60+swing,2,6,face)
		line(x+side*6-5,y+67,x+side*7-5,y+97+swing,face,10)
		bar(x+side*7,y+106+swing,5,1,face)
