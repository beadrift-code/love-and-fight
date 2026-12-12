extends "res://tools/paint_cavern_actors.gd"
## Closed, open, spent. Two neutral designs, independent of chest contents.

func _initialize() -> void:
	var atlas := Image.create(108,56,false,Image.FORMAT_RGBA8)
	for row in 2:
		for state in 3:
			cell = Image.create(36,28,false,Image.FORMAT_RGBA8)
			oval(18,25,15,2,"120d20aa")
			if row == 0:
				var top := 10 if state != 2 else 18
				for y in range(top,26):
					var w := mini(10,7+mini(y-top,25-y))
					for x in range(-w,w+1):
						var ink := "794036" if x<5 else "472637"
						if x<-4 or x==2: ink="a05538"
						if abs(x)==w or y==25: ink=INK
						px(18+x,y,ink)
				oval(18,top,8,3,INK)
				oval(18,top,7,2,"d1945e")
				if state!=0: oval(18,top,6,2,"321831")
				if state==0:
					stroke(Vector2i(15,10),Vector2i(13,6),"9d5140",2)
					stroke(Vector2i(19,10),Vector2i(22,6),"b16947",2)
					stroke(Vector2i(14,11),Vector2i(22,11),HOT)
				for x in [12,23]: stroke(Vector2i(x,top+3),Vector2i(x,24),"402137")
				oval(18,top+5,3,2,"442639")
				oval(18,top+5,2,2,"ecbc77")
				px(18,top+5,INK)
			else:
				cell.fill_rect(Rect2i(3,13,30,13),Color(INK))
				cell.fill_rect(Rect2i(4,15,28,9),Color("453555"))
				cell.fill_rect(Rect2i(5,17,25,5),Color("663054"))
				var top := 7 if state==0 else (2 if state==1 else 10)
				cell.fill_rect(Rect2i(4,top,28,15-top),Color(INK))
				cell.fill_rect(Rect2i(5,top+1,26,12-top),Color("9f4450" if state==0 else "251630"))
				for x in [6,10,25,29]:
					stroke(Vector2i(x,top),Vector2i(x,24),"bd794c")
					px(x,top,CREAM)
				for y in [top+1,14,23]:
					stroke(Vector2i(4,y),Vector2i(31,y),"d08b57")
					for x in [5,9,15,19,26,30]: px(x,y,CREAM)
				shape([Vector2(11,13),Vector2(18,16),Vector2(25,13),Vector2(18,23)],"ffcf82")
				oval(18,17,3,4,INK)
				oval(18,17,1,2,"f1d9a6")
			if state==2:
				for y in 28:
					for x in 36:
						cell.set_pixel(x,y,cell.get_pixel(x,y).darkened(0.58))
			atlas.blit_rect(cell,Rect2i(0,0,36,28),Vector2i(state*36,row*28))
	quit(atlas.save_png("res://assets/sprites/furniture/field_cache.png"))
