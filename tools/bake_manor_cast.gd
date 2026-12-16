extends SceneTree
## Offline packer for the modular paper doll and the original manor cast.
const DIR := "res://assets/sprites/characters/"
const DIMS := {"heads":Vector2i(5,31),"bodies":Vector2i(32,43),"boots":Vector2i(32,31),"packs":Vector2i(5,12)}
const CELL := Vector2i(64,60)
const HIP := [Vector2i(18,41),Vector2i(18,41),Vector2i(21,41),Vector2i(18,43),Vector2i(18,41),Vector2i(19,42)]

func source(id: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(DIR+id+".png"))
	img.convert(Image.FORMAT_RGBA8)
	return img

func field_portrait(target: Image) -> void:
	var base := source("regent_tailor")
	var felt := source("regent_wear")
	var helms := [source("worn_helmet"),source("guild_helmet")]
	var visors: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0].path_join("visors.json")))
	for i in visors.size():
		var origin := Vector2i(160,i*60+29)
		var rect := Rect2i(48,0 if i<=1 else 48,48,48)
		if not visors[i]:
			target.blend_rect(base,rect,origin-Vector2i(24,24))
		if i==0:
			target.blend_rect(base,Rect2i(240,0,48,48),origin-Vector2i(24,24))
		elif i==1:
			target.blend_rect(felt,Rect2i(0,0,40,48),origin-Vector2i(20,24))
		else:
			var bank := int(i>12)
			var row := i-1-12*bank
			target.blend_rect(helms[bank],Rect2i(0,row*48,40,48),origin-Vector2i(20,24))

func cel(img: Image, x: int, y: int) -> Image:
	return img.get_region(Rect2i(50*x,54*y,50,54))

# One chibi proportion throughout, including Vivian. Keep each companion's
# headdress, wings, horns and lantern. Use a locked palette across sources.
func guests() -> Image:
	var common := source("manor_people")
	var axis := source("manor_axial")
	var side := source("manor_side_seats")
	var diagonal := source("manor_resident_walk")
	var rose := source("manor_walk")
	var cast := Image.create_empty(32*64,5*60,false,Image.FORMAT_RGBA8)
	for actor in range(1,6):
		for column in 32:
			var seat := column>=30
			var v := column/6 if not seat else (1 if column==30 else 3)
			var phase := column%6 if not seat else 0
			var step := phase in [1,3]
			var back := v>2
			var sprite: Image
			if seat: sprite=cel(side,2+int(back),actor)
			elif v==2: sprite=cel(side,int(step),actor)
			elif v in [0,4]:
				sprite=cel(axis,2*int(back)+int(step),actor)
				if phase==3 and actor!=5: sprite.flip_x()
			elif actor==1 and phase in [1,2,3,4]:
				sprite=cel(rose,phase-1,2+int(back))
			elif step: sprite=cel(diagonal,2*int(back)+int(phase==3),actor-2)
			else: sprite=cel(common,3 if phase==5 and not back else int(back),actor)
			var box := sprite.get_used_rect()
			var pivot: Vector2i = HIP[actor] if seat else Vector2i(25,box.end.y)
			var at := Vector2i(32,40 if seat else 56)-pivot
			# Resample once at native size. Keep a solid one-texel silhouette
			# while pulling the dark fabrics away from the stained wood floor.
			var polished := Image.create_empty(50,54,false,Image.FORMAT_RGBA8)
			var accent: Color = [Color.WHITE,Color("cf3543"),Color("9b6ca3"),Color("50cddd"),Color("e06c49"),Color("b7a3e1")][actor]
			for y in 54:
				for x in 50:
					var c := sprite.get_pixel(x,y)
					if c.a<.45: continue
					c.a=1
					var l := c.get_luminance()
					var fabric := y>23 and c.s>.21
					if fabric: c=c.lerp(accent*(l*1.7+.08),.22)
					var t := roundf(l*13.0)/13.0-l
					c=Color(c.r*1.08+t,c.g*1.055+t,c.b*1.04+t,1).clamp()
					if l<.21: c=c.lerp(Color("1a1426"),.57)
					polished.set_pixel(x,y,c)
			var dst := Vector2i(column*64,(actor-1)*60)+at
			cast.blit_rect(polished,Rect2i(0,0,50,54),dst)
		finish_guest(cast,actor)
	return cast

# Eye sockets are registered on each actor's own front, diagonal and
# side key. Keep the catchlight on the lit side even on the return step.
const EYES := [
	[Vector3i(29,36,18),Vector3i(32,38,17),Vector3i(37,0,18)],
	[Vector3i(28,35,18),Vector3i(33,39,17),Vector3i(38,0,17)],
	[Vector3i(29,36,21),Vector3i(32,38,20),Vector3i(37,0,20)],
	[Vector3i(31,37,19),Vector3i(36,41,18),Vector3i(41,0,18)],
	[Vector3i(29,36,17),Vector3i(34,40,17),Vector3i(39,0,17)]
]
const GEMS := ["aa3145","b16e97","53c6e1","fc9837","ac89dd"]

func face(img: Image, actor: int, v: int) -> void:
	var eyes: Vector3i = EYES[actor-1][v]
	var dark := Color("31182a") if actor!=3 else Color("202542")
	var iris := Color(GEMS[actor-1])
	for x: int in [eyes.x,eyes.y]:
		if x==0: continue
		var y := eyes.z
		var dx := 1 if x==eyes.x and v<2 else -1
		if img.get_pixel(x,y).a<.5: continue
		img.set_pixel(x,y-1,dark)
		img.set_pixel(x-dx,y-1,dark)
		img.set_pixel(x+dx,y-1,dark)
		img.set_pixel(x,y,dark)
		img.set_pixel(x+dx,y,dark)
		img.set_pixel(x,y+1,iris)
		img.set_pixel(x+dx,y+1,dark)
		img.set_pixel(x-dx,y,Color("fff4e2"))
		if actor!=2: img.set_pixel(x-dx,y+1,Color("ffe7cd") if actor!=3 else Color("d6ffff"))

# Two distinct passing keys. The outer hem follows the planted foot a
# frame late. Keep the centre of the supporting foot on its original texel.
func passing_key(img: Image, actor: int, v: int, phase: int) -> void:
	var direction := -1 if phase==2 else 1
	var knee := 44 if actor!=3 else 43
	var source_frame := img.duplicate() as Image
	for y in range(29,56):
		var lag := direction if y>=knee else 0
		if actor==4: lag=0 # plate and boots
		for x in range(3,61):
			var offset := lag
			if abs(x-32)<4: offset=0
			if actor==4 and y>=46:
				# The passing boot lifts while its partner holds the contact.
				var lifted := (x<32 if phase==2 else x>=32)
				if lifted and x in range(24,42):
					img.set_pixel(x,y,source_frame.get_pixel(x,y+2))
					continue
			if v==2 and y<knee and abs(x-32)<7:
				offset=direction if y>=34 and y<=40 else 0
			if offset!=0:
				img.set_pixel(x,y,source_frame.get_pixel(x-offset,y))

# On the second side contact the near sleeve comes forward while the
# extended boot recedes into shadow. Leave hair, horns and chair keys alone.
func side_contact(img: Image, actor: int) -> void:
	var original := img.duplicate() as Image
	var sleeve: Color = [Color("82293e"),Color("58364e"),Color("428aa4"),Color("6d4131"),Color("827396")][actor-1]
	var cuff: Color = [Color("ffcbae"),Color("eed2ae"),Color("b2ffff"),Color("dd9f55"),Color("e2d9ee")][actor-1]
	for y in range(42,56):
		for x in range(15,54):
			var color := original.get_pixel(x,y)
			if color.a==0: continue
			img.set_pixel(x,y,color.darkened(.23) if x>35 else color.lightened(.055))
	# The upper sleeve pivots about the shoulder, four pixels forward at
	# the cuff. Celine keeps her hand on the moving lantern.
	if actor==5:
		# The lantern and its supporting wrist travel as a unit.
		for y in range(36,50):
			for x in range(38,47):
				if x>=40: img.set_pixel(x,y,Color.TRANSPARENT)
		img.blit_rect(original,Rect2i(38,36,10,14),Vector2i(39,35))
		return
	if actor==1:
		# The trailing hand was in front of the skirt on the other contact.
		for y in range(36,45):
			for x in range(26,33):
				if original.get_pixel(x,y).a>0:
					img.set_pixel(x,y,Color("802539") if x<30 else Color("581e31"))
		for y in range(39,45): img.set_pixel(31-(y-39)/2,y,Color("ad4250"))
	for j in 10:
		var x := 30+roundi(pow(j/9.0,1.55)*9.)
		var y := 28+j
		for n in range(-2,3):
			img.set_pixel(x+n,y,sleeve.lightened(.22) if n==-1 else (sleeve.darkened(.52) if abs(n)==2 else sleeve))
		if j>=8: img.set_pixel(x,y,cuff)
	for x in range(38,42):
		img.set_pixel(x,37,cuff)
		img.set_pixel(x,38,sleeve.darkened(.4))

func finish_guest(atlas: Image, actor: int) -> void:
	var dy := (actor-1)*60
	for v in 5:
		var origin := Vector2i(v*6*64,dy)
		var still := atlas.get_region(Rect2i(origin,CELL))
		if v<3: face(still,actor,v)
		var joint: int = [25,24,27,26,24][actor-1]
		for phase in 6:
			var dest := origin+Vector2i(phase*64,0)
			var cel_image := atlas.get_region(Rect2i(dest,CELL))
			var lift := 1 if phase in [2,4] else 0
			# Join at the collar. Keep flow below the collar, including the
			# lantern, sleeves, skirt, wings and tail of each separate key.
			cel_image.fill_rect(Rect2i(0,0,64,joint),Color.TRANSPARENT)
			cel_image.blit_rect(still,Rect2i(0,lift,64,joint),Vector2i.ZERO)
			if phase in [1,3,5]:
				for x in range(29,36):
					if cel_image.get_pixel(x,joint).a==0:
						cel_image.set_pixel(x,joint,still.get_pixel(x,joint))
			if phase in [2,4] and not (actor==1 and v in [1,3]):
				passing_key(cel_image,actor,v,phase)
			if phase==3 and v==2: side_contact(cel_image,actor)
			if phase==3 and actor==5 and v in [0,4]: passing_key(cel_image,actor,v,4)
			# A single dark rim is enough on lit floor tiles. Keep the gaps
			# between spider limbs open instead of expanding thin silhouettes.
			var edge := cel_image.duplicate() as Image
			for y in range(2,56):
				for x in range(5,59):
					var color := cel_image.get_pixel(x,y)
					if color.a<.9: continue
					if cel_image.get_pixel(x-1,y).a==0 or cel_image.get_pixel(x,y+1).a==0 or cel_image.get_pixel(x+1,y).a==0:
						edge.set_pixel(x,y,color.lerp(Color("1d1429"),.50))
			atlas.blit_rect(edge,Rect2i(Vector2i.ZERO,CELL),dest)


func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	for key in DIMS:
		var size: Vector2i = DIMS[key]*CELL
		var img := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(dir.path_join(key)))
		if key=="heads": field_portrait(img)
		if img.save_png(DIR+"hall_"+key+".png")!=OK: quit(1);return
	quit(guests().save_png(DIR+"hall_guests.png"))
