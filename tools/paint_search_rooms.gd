extends "res://tools/paint_cavern_actors.gd"
## Native pixel backdrops, one 112 x 64 cell per MineContainerCatalog.THEMES entry.
const OAK := "623a34"
const WOOD := "93533a"
const EDGE := "c28352"
const IRON := "465069"
const SLATE := "242236"
const STEEL := "8592a2"
const GILT := "efb961"
const WINE := "79253e"
const LILAC := "b983b8"
const MOSS := "39847d"
const GLASS := "a0e0c9"

func _initialize() -> void:
	var atlas := Image.create(784,64,false,Image.FORMAT_RGBA8)
	for k in 7:
		cell = Image.create(112,64,false,Image.FORMAT_RGBA8)
		match k:
			0: quarters()
			1: tram()
			2: home()
			3: infirmary()
			4: sentry()
			5: chapel()
			6: grotto()
		atlas.blit_rect(cell,Rect2i(0,0,112,64),Vector2i(112*k,0))
	quit(0 if atlas.save_png("res://assets/sprites/furniture/hollows.png")==OK else 1)

func box(x: int,y: int,w: int,h: int,c: String) -> void:
	if not palette.has(c): palette[c]=Color(c)
	cell.fill_rect(Rect2i(x,y,w,h),palette[c])

func line(x: int,y: int,u: int,v: int,c: String,r:=0) -> void:
	stroke(Vector2i(x,y),Vector2i(u,v),c,r)

func board(x: int,y: int,w: int,h: int,c:=OAK,edge:=WOOD) -> void:
	box(x-1,y-1,w+2,h+2,INK)
	box(x,y,w,h,c)
	box(x,y,w,1,edge)
	box(x,y,1,h,edge)
	if w>10 and h>3:
		box(x+2,y+2,w/2,1,edge)
		px(x+w-2,y+1,edge)

func arch(x: int,bottom: int,w: int,h: int,c: String,trim: String) -> void:
	for i in range(-w,w+1):
		var lift := roundi(w*sqrt(1.0-float(i*i)/(w*w)))
		var y: int = bottom-h+w-lift
		box(x+i,y,1,bottom-y+1,c)
		box(x+i,y,1,2,trim)
	box(x-w,bottom-h+w,2,h-w,trim)
	box(x+w-1,bottom-h+w,2,h-w,trim)

func lamp(x: int,y: int,from_y: int,glow:=HOT) -> void:
	line(x,from_y,x,y-4,INK)
	for i in range(from_y,y-4,3): px(x+1,i,EDGE)
	board(x-3,y-4,7,9,BRASS_TONE,GILT)
	box(x-2,y-3,5,7,glow)
	box(x-1,y-2,3,5,CREAM)
	box(x-4,y-4,9,1,INK)
	box(x-4,y+4,9,1,INK)
	px(x,y+5,GILT)

const BRASS_TONE := "764332"

func post(x: int,y: int,steel:=false) -> void:
	var c := IRON if steel else OAK
	var edge := STEEL if steel else EDGE
	board(x,y,6,62-y,c,edge)
	box(x+4,y+2,1,57-y,SLATE)
	for dy in [y+2,52,57]:
		board(x-1,dy,8,3,SLATE,IRON)
		px(x+2,dy+1,edge)

func quarters() -> void:
	for i in 12: board(9+i*8,14,7,47,OAK,"744434")
	for x in [6,96]:
		post(x,11)
		var d := 1 if x<50 else -1
		line(x+3,31,x+22*d,12,INK,3)
		line(x+3,30,x+22*d,11,WOOD,1)
	board(4,9,104,6,OAK,EDGE)
	for x in [12,26,82,98]: px(x,12,GILT)
	# Stacked bunks with patched quilts and a crooked ladder.
	for y in [30,51]:
		board(14,y,31,5)
		board(16,y-5,27,4,"866353","c2a07a")
		oval(20,y-6,4,2,"b49c89")
		box(27,y-6,10,9,"3b5264")
		box(28,y-6,8,1,STEEL)
		box(30,y-6,1,9,"81927c")
	for x in [38,47]: line(x,22,x-4,60,EDGE,1)
	for j in 6: line(37-j,26+j*6,46-j,26+j*6,WOOD)
	for x in [73,84]:
		board(x,25,10,33,IRON,STEEL)
		for j in 3: box(x+2,28+j*2,6,1,SLATE)
		px(x+7,43,GILT)
		box(x+2,53,6,1,SLATE)
	lamp(62,24,15)
	board(4,61,102,2)

func wheel(x: int,y: int,r: int) -> void:
	oval(x,y,r,r,INK)
	oval(x,y,r-1,r-1,EDGE)
	oval(x,y,r-3,r-3,SLATE)
	for i in 8:
		var dir := Vector2.from_angle(i*PI/4+.2)
		line(x,y,x+roundi(dir.x*(r-3)),y+roundi(dir.y*(r-3)),WOOD)
	oval(x,y,3,3,IRON)
	oval(x,y,1,1,GILT)

func tram() -> void:
	# An open trestle with sagging chain and a pair of exposed hoist wheels.
	for x in [11,92]:
		post(x,6,true)
		line(x+2,17,x+(-18 if x>50 else 20),38,INK,3)
		line(x+2,17,x+(-18 if x>50 else 20),38,IRON,2)
		line(x,17,x+(-20 if x>50 else 18),38,STEEL)
	board(5,8,100,6,SLATE,STEEL)
	for x in range(9,105,8): line(x,9,x-3,12,EDGE,1)
	for x in range(19,85):
		var y: int = 14+roundi(11*sin(PI*(x-19)/66))
		box(x,y,1,2,INK)
		px(x,y,STEEL if x%3 else IRON)
	for x in [80,86]: line(x,15,x,36,IRON)
	wheel(83,39,12)
	wheel(20,46,11)
	lamp(29,27,14)
	for x in range(5,105,10): board(x,58,7,5)
	board(2,55,108,3,SLATE,STEEL)

func home() -> void:
	arch(55,61,37,59,"452637",WOOD)
	arch(55,57,29,51,SLATE,EDGE)
	arch(55,52,22,42,"565474","a86b58")
	arch(55,50,18,38,"d98958","ffc580")
	for x in [45,55,65]: box(x,13+absi(x-55)/3,2,33,SLATE)
	for y in [23,34]: box(36,y,39,2,SLATE)
	for s in [-1,1]:
		var x: int = 55+s*28
		for i in 41:
			var w := roundi(3+absf(23-i)*.50)
			for j in w:
				px(x-s*j,15+i,[WINE,"953f47","652239","471d33"][j/3%4])
		box(x-5,38,11,2,GILT)
		board(x-16,47,27,11)
		board(x-18,45,31,2,WOOD,EDGE)
		for j in 2:
			board(x-14+12*j,49,10,6)
			px(x-9+12*j,52,GILT)
		oval(x-2,41,4,3,IRON)
		box(x-4,36,5,5,STEEL)
		for j in 4:
			line(x-2,36,x-8+4*j,30+j%3,MOSS)
			oval(x-8+4*j,30+j%3,2,1,"84a86a")
	board(8,60,95,3)

func infirmary() -> void:
	arch(55,61,45,56,"142533",MOSS)
	for x in [11,74]:
		board(x,17,26,41,"162432",MOSS)
		for y in [30,42,54]:
			board(x,y,26,2,SLATE,MOSS)
			for j in 4:
				var bx: int = x+4+6*j
				var shade: String = [MOSS,"8b435b","647a97","977949"][(x+y/3+j)%4]
				var h: int = 4+(x+y+j*2)%4
				box(bx-2,y-h-1,5,h,shade)
				box(bx-1,y-h-3,3,2,shade)
				box(bx-1,y-h-4,3,1,EDGE)
				box(bx-1,y-h,1,h-2,GLASS)
				px(bx+1,y-h,CREAM)
		post(x+25,17,true)
	oval(56,16,11,11,INK)
	oval(56,16,10,10,GLASS)
	oval(56,16,9,9,"215653")
	box(54,9,5,15,GLASS)
	box(49,14,15,5,GLASS)
	board(10,60,92,3,SLATE,MOSS)

func sentry() -> void:
	for i in 6:
		for j in 4: board(13+j*21+(i%2)*3,17+i*7,20,6,SLATE,IRON)
	for x in [12,91]:
		post(x,8,true)
		board(x-4,6,14,5,IRON,STEEL)
		for j in 3: box(x-3+j*5,2,3,5,IRON)
		var d := 1 if x<50 else -1
		var a: int = x+3+d*12
		box(a-8,12,17,31,WINE)
		for i in 9: box(a-8+i,43,17-i*2,1,INK if i==8 else WINE)
		for s in [-1,1]:
			line(a+7*s,14,a+7*s,42,EDGE)
			line(a,30,a+s*5,24,GILT,1)
			line(a,35,a+s*5,29,EDGE)
		box(a-1,21,3,6,GILT)
		box(a,22,1,3,CREAM)
	board(5,11,101,4,IRON,STEEL)
	board(7,58,99,4,IRON,STEEL)
	lamp(55,22,15)

func chapel() -> void:
	# Rose tracery in three pointed windows.
	for n in 3:
		var x: int = 22+n*33
		var top := 2 if n==1 else 16
		for j in 15:
			box(x-j,top+j,2*j+1,59-top-j,INK)
			px(x-j,top+j,EDGE)
			px(x+j,top+j,EDGE)
		for j in range(-11,12):
			for y in range(top+4+absi(j),53):
				var v := absi(j)+y
				var color: String = ["673d67","9c536e","645083","536193"][posmod((y+j)/7+(y-j)/7,4)]
				px(x+j,y,SLATE if v%7==0 or (y-j)%7==0 or j==0 else color)
		for s in [-1,1]:
			board(x+13*s-1,top+15,3,44-top,SLATE,LILAC)
		var mid := top+16
		for i in 8:
			var d := Vector2.from_angle(i*TAU/8)
			oval(x+roundi(d.x*6),mid+roundi(d.y*6),2,2,INK)
			oval(x+roundi(d.x*6),mid+roundi(d.y*6),1,1,LILAC)
		oval(x,mid,3,3,GILT)
		oval(x,mid,1,1,CREAM)
	for x in [15,89]:
		board(x-4,51,18,7,IRON,STEEL)
		for i in 3:
			var y: int = 39+(i*5+x)%7
			box(x+4*i,y,2,51-y,"c19a77")
			box(x+4*i,y-3,2,3,HOT)
			px(x+4*i,y-2,CREAM)
	board(5,59,101,3,IRON,LILAC)

func grotto() -> void:
	for i in 22:
		var x: int = 5+i*5
		var h: int = 7+(i*17)%12
		oval(x,62,6,h,SLATE)
		oval(x,61,5,h-2,"304256")
		line(x-3,64-h,x+2,63-h,IRON)
	for x in [12,19,27,81,88,99]:
		var y: int = 12+(x*7)%26
		var tilt: int = (x%5)-2
		for j in range(y,57):
			var w := mini(5,(j-y)/2)
			var center: int = x+roundi((57-j)*tilt*.1)
			box(center-w,j,2*w+1,1,INK)
			if w>1:
				box(center-w+1,j,w,1,MOSS)
				box(center+1,j,w-1,1,"224060")
				px(center-w+1,j,GLASS if j<y+16 else "45a68c")
				px(center,j,"67cbb5")
		line(x-7,51,x+1,57,"496e68",1)
	for i in 12:
		var x: int = 8+i*8
		oval(x,59,5,4,SLATE)
		oval(x,57,4,2,"345766")
		px(x-1,56,GLASS)
