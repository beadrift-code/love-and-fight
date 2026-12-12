extends SceneTree
## godot --headless --script res://tools/paint_cavern_actors.gd
## Native-size, right-facing animation strips. Column order is CaveEnemy.Pose.
const ROOT := "res://assets/sprites/monsters/cavern/"
const INK := "141228"
const CREAM := "fff1c8"
const HOT := "ffb54f"
const JADE := "79ffd1"
const WIND := [4,8,9]
const ATTACK := [5,10]
const SIZES := {"bat":Vector2i(48,28),"cave_spider":Vector2i(48,28),"spore_bomber":Vector2i(36,32)}
var cell: Image
var palette := {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	for kind in SIZES:
		var size: Vector2i = SIZES[kind]
		var sheet := Image.create(size.x*12,size.y,false,Image.FORMAT_RGBA8)
		for f in 12:
			cell = Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
			match kind:
				"bat": bat(f)
				"cave_spider": spider(f)
				"spore_bomber": spore(f)
			sheet.blit_rect(cell,Rect2i(Vector2i.ZERO,size),Vector2i(size.x*f,0))
		if sheet.save_png(ROOT+kind+".png") != OK:
			quit(1)
			return
	quit()


func px(x: int, y: int, ink: String) -> void:
	if x < 0 or y < 0 or x >= cell.get_width() or y >= cell.get_height(): return
	if not palette.has(ink): palette[ink] = Color(ink)
	cell.set_pixel(x,y,palette[ink])


func oval(x: int, y: int, w: int, h: int, ink: String) -> void:
	for i in range(-h,h+1):
		var dx := roundi(w*sqrt(maxf(0,1.0-float(i*i)/(h*h))))
		for j in range(-dx,dx+1): px(x+j,y+i,ink)


func stroke(a: Vector2i, b: Vector2i, ink: String, radius := 0) -> void:
	var steps := maxi(1,maxi(absi(a.x-b.x),absi(a.y-b.y)))
	for i in steps+1:
		var p := Vector2i(Vector2(a).lerp(Vector2(b),float(i)/steps).round())
		if radius: oval(p.x,p.y,radius,radius,ink)
		else: px(p.x,p.y,ink)


func shape(points: Array, ink: String) -> void:
	var boundary := PackedVector2Array(points)
	for y in cell.get_height():
		for x in cell.get_width():
			if Geometry2D.is_point_in_polygon(Vector2(x,y),boundary): px(x,y,ink)


func bat(f: int) -> void:
	# Shoulder, wrist, three independently hinged membrane fingers and scalloped edge.
	var span: int = [22,18,12,19,16,23,13,20,12,9,21,17][f]
	var tip: int = [2,13,25,6,2,13,19,0,1,3,7,15][f]
	var elbow: int = [6,11,16,7,6,12,12,5,5,6,8,13][f]
	var y: int = [15,13,11,14,16,13,16,14,17,17,14,13][f]
	var x := 23 + (2 if f in ATTACK else -1 if f == 6 else 0)
	for s: int in [-1,1]:
		var shoulder := Vector2i(x+s*3,y)
		var joint := Vector2i(x+s*9,elbow)
		var claw := Vector2i(clampi(x+s*span,1,46),tip)
		var finger := Vector2i(x+s*(span*2/3),mini(26,elbow+11))
		var root := Vector2i(x+s*6,y+6)
		var outer := Vector2i(claw.x-s,mini(26,tip+9))
		var web := [shoulder,joint,claw,outer,Vector2i(finger.x+s*2,finger.y-5),finger,Vector2i(x+s*8,y+1),root]
		shape(web,"6c2855")
		shape([joint,claw,outer-Vector2i(0,4),finger-Vector2i(0,6)],"b34066")
		shape([joint,shoulder,root,Vector2i(finger.x,y-1)],"8d355f")
		for i in web.size(): stroke(web[i-1],web[i],INK)
		for dest: Vector2i in [finger,root,claw]:
			stroke(joint,dest,"39234e",1)
			stroke(joint,dest,"855795")
		stroke(shoulder,joint,INK,1)
		stroke(shoulder,joint,"a989c2")
		stroke(joint,claw,"ff9194")
		stroke(joint,joint+Vector2i(s,-3),CREAM)
		px(claw.x,claw.y,HOT)
	oval(x,y+2,6,7,INK)
	oval(x,y+2,5,6,"42295b")
	oval(x+1,y+3,3,4,"90588c")
	for s: int in [-1,1]:
		var top := Vector2i(x+6*s,y-10)
		shape([top,Vector2i(x+1*s,y-5),Vector2i(x+6*s,y+1)],INK)
		stroke(top+Vector2i(-s,2),Vector2i(x+4*s,y-3),"e87186")
	oval(x+1,y-2,6,5,INK)
	oval(x,y-4,5,2,"61447d")
	stroke(Vector2i(x-4,y-5),Vector2i(x,y-7),"b488c5")
	for eye: int in [x-1,x+4]:
		oval(eye,y-2,1,1,"f44e55" if f in WIND else HOT)
		if f != 6: px(eye,y-3,CREAM)
		stroke(Vector2i(eye,y+1),Vector2i(eye,y+(3 if f in ATTACK else 2)),CREAM)
	if f in WIND:
		oval(x+1,y-5,1,1,"ff5469")
		px(x+1,y-6,CREAM)


func spider(f: int) -> void:
	var x: int = [21,22,22,20,19,24,18,21,18,20,23,21][f]
	var y: int = [16,15,17,16,14,16,18,14,12,13,17,18][f]
	var gait: int = [0,3,0,-3,1,2,-1,0,2,-2,3,1][f]
	# Alternate diagonal pairs. During the windup both forelegs rise clear of the ground.
	for side: int in [-1,1]:
		for i in 4:
			var step := gait*(1 if i%2==0 else -1)*side
			var raised := side==1 and i>=2 and f in WIND
			var knee := Vector2i(x+side*(7+3*i),y-5+i+step/2)
			var toe := Vector2i(clampi(x+side*(8+4*i)+step,1,46),26-maxi(0,step))
			if raised:
				knee.y = 3+i
				toe.y = 9 if f==4 else (5 if f==8 else 2)
			if side==1 and f in ATTACK: toe.y -= i*3
			var hip := Vector2i(x+side*3,y+1)
			stroke(hip,knee,INK,2)
			stroke(knee,toe,INK,1)
			stroke(hip,knee,"386078",1)
			stroke(knee,toe,"528999")
			oval(knee.x,knee.y,1,1,"c58451")
			px(knee.x,knee.y-1,CREAM if raised else JADE)
			px(toe.x,toe.y,INK)
	oval(x-5,y-1,10,8,INK)
	oval(x-5,y-2,9,6,"244258")
	oval(x-6,y-4,7,4,"326c78")
	oval(x-8,y-5,4,2,"4fa3a2")
	stroke(Vector2i(x-11,y-6),Vector2i(x-7,y-8),JADE)
	for i in 3:
		var p := Vector2i(x-9+i*4,y-5)
		stroke(p,p+Vector2i(2,3),INK,1)
		stroke(p,p+Vector2i(2,2),"e05265" if i!=1 else HOT)
		px(p.x,p.y,CREAM)
	var head := Vector2i(x+7,y+(0 if f in ATTACK else 1))
	oval(head.x,head.y,7,6,INK)
	oval(head.x,head.y-2,6,3,"284357")
	stroke(head+Vector2i(-4,-4),head+Vector2i(2,-5),"478897")
	for i in 4:
		var eye := head+Vector2i(i*3-3,-1 if i in [1,2] else -3)
		oval(eye.x,eye.y,1,1,"fe4953")
		if f!=6: px(eye.x,eye.y,CREAM)
	for j in [0,5]:
		var lip := head+Vector2i(j,2)
		var fang := lip+Vector2i(4 if f in ATTACK else 1,3)
		stroke(lip,fang,"ac8396",1)
		stroke(lip,fang,CREAM)
		px(fang.x-1,fang.y+1,CREAM)
	if f in WIND:
		oval(head.x+7,head.y+1,3 if f==9 else 2,2,JADE)
		px(head.x+7,head.y,CREAM)


func spore(f: int) -> void:
	var r: int = [12,11,10,13,14,10,12,16,13,15,11,14][f]
	var y: int = [17,16,15,18,15,13,20,16,17,19,14,20][f]
	var x: int = [17,16,17,18,17,19,15,18,16,17,18,17][f]
	var danger := f in WIND or f==7
	var rim := "ff9650" if danger else "bce976"
	var hue := "e84933" if danger else "5a9d55"
	var foot := 30 if f not in ATTACK else 26
	for s: int in [-1,1]:
		var knee := Vector2i(x+9*s,22)
		stroke(Vector2i(x,y),knee,INK,2)
		stroke(knee,Vector2i(x+s*12,foot),INK,1)
		stroke(knee,Vector2i(x+s*12,foot-1),"a68e78")
		oval(x+s*4,foot-2,3,2,INK)
	oval(x,y+5,8,7,INK)
	oval(x,y+6,6,4,"453958")
	for i in [-2,4]:
		oval(x+i,y+6,1,2,INK if f==6 else HOT)
		px(x+i,y+5,CREAM)
	var height := 14 if f==7 else (12 if danger else 10)
	oval(x,y-2,r,height,INK)
	oval(x,y-2,r-1,height-1,hue)
	oval(x,y+3,r,4,INK)
	oval(x,y+3,r-1,3,"943357" if danger else "326367")
	for i in range(-r+3,r-2,3):
		stroke(Vector2i(x+i,y+1),Vector2i(x+i*4/5,y+4),rim)
	oval(x,y,r-1,2,rim)
	oval(x,y-3,r-2,4,hue)
	oval(x-3,y-7,5,3,rim)
	for v: Vector2i in [Vector2i(-7,-6),Vector2i(1,-8),Vector2i(7,-5),Vector2i(-2,-3)]:
		oval(x+v.x,y+v.y,2,1,"a6333d" if danger else "29705a")
		oval(x+v.x,y+v.y-1,1,1,CREAM)
	if f == 7:
		for i in range(-1,2):
			oval(x+10*i,4+absi(i)*2,2,2,HOT)
			px(x+10*i,3+absi(i)*2,CREAM)
