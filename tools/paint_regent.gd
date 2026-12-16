extends SceneTree
## Source drawings for the travelling lord. Run with godot --headless -s tools/paint_regent.gd.
## Draw in integer texels. A period is air, # is a shared contour, capitals are speculars.
const OUT := "res://assets/sprites/characters/"
const COLORS := {
	"B":"ab6354","#":"120f20","n":"211a30","v":"312941","u":"49435f","l":"756681","L":"aca1b1",
	"h":"301c2a","a":"563240","b":"835051","e":"bc6951","p":"ec906c","s":"ffce99","S":"fff2d8",
	"r":"46172d","w":"782034","c":"ac3444","C":"ee6550","g":"8f5941","o":"d89b58","G":"ffdf92"
}
const FELT := [
	".........########..........",
	".......##uulLLlluu#........",
	"......#vuulluuuvvvv#.......",
	"......#uvvvvvvnnnvv#.......",
	".....#vvvvnnnnnrrrw#.......",
	".....#nnnnrrrrGGoCc#..###..",
	".....#rrwwwcccoho#ulluvvn#.",
	"..###wwcccrrrrooonuvvnn##..",
	".#uullllluuuuuvvnnn####....",
	"#uvvvvnnnnnnnnn####........",
	".######nnnn####............"]
const HAIR := [
	"......#######.....",
	"....##bbbbbaa##...",
	"...#abBeebbbbaa#..",
	"..#abbbaaaabbbaa#.",
	"..#baaaahaaahbaa#.",
	".#aaahahaaaahhaa#.",
	".#haahhaahahhhha#."]
# Sparse profile. Keep the cheek as one connected light cluster.
const FACE := [
	".....##########...",
	"...##aabbbaaaah#..",
	"..#aabbaaahaaph#..",
	"..#baaaahhaheps#..",
	".#aahhaahhheess#..",
	".#hhhaahhehssss#..",
	"#haahahsepessss#..",
	".#aahhhpepsSSSSs#.",
	".#hhahhheepsssss#.",
	"#hhhhhhohepppss#..",
	"..###hh##hepess#..",
	".....##..#heeh#...",
	".........#heh#...."]
const JACKET := [
	".######..#..###..",
	".#louuv#hhe#ug#..",
	"..#vuvv#he#cc#...",
	"...#uvvrrcCCw#...",
	"..#uluvwcCCGo#...",
	".#uvvuorrrco#u#..",
	"#vlvvvuovnrcwug#.",
	"#uvnnnvuongcwvg#.",
	"#nvvvuuvugnwrvg#.",
	".#nvvnuuvgono#...",
	"..#nvnvuvnnGnv#..",
	"..#nvnnvunnnnv#..",
	"..#nvnvvuuno#v#..",
	"..#nnnvvvnnnn#...",
	"..#hhhaaoGGoh#...",
	"..#aaaahoahoah#..",
	".#nvuvuugoo#gv#..",
	".#vvvvuug#n#vu#..",
	"#vnvvug#...#nv#..",
	"#nnvug#.....#ug#.",
	"#vuug#.......#g#.",
	".#gg#.........#.."]
const VEST := [
	".....####....",
	"...##epe##...",
	"..#vl#pplv#..",
	".#vunwcllv#..",
	"#uunncGnuuv#.",
	"#uuunwrnnuv#.",
	"#nvunrcwnvv#.",
	".#nuunrnvv#..",
	".#nvun#nnv#..",
	".#nvvnGnnv#..",
	".#nvvnvnnv#..",
	".#nvunonvv#..",
	".#nvunvnnv#..",
	".#nvunonvv#..",
	".#aahogGha#..",
	".#hhhgghah#..",
	"#nvvvnnnvvv#.",
	"#nnvnn#nvvn#.",
	".#####.####.."]
const GLOVE := [
	"..###..",
	".#bba#.",
	"#abbaa#",
	"#aahba#",
	".#aha#.",
	"..###.."]
const IDLE := [
	"....#########....",
	"...#nvvnnvvvu#...",
	"...#nvvnnvvuu#...",
	"...#nvn##nvuv#...",
	"..#nvun##nvuv#...",
	"..#nvvn#.#vvu#...",
	"..#nvv#..#vuv#...",
	"..#nvn#..#vuv#...",
	"..#nvn#..#nvu#...",
	".#aahh#..#bbaa#..",
	".#ahhh#..#aaha#..",
	".#ahn#...#aahn#..",
	".#ahn#...#bhn#...",
	".#ahn#...#ahn#...",
	".#ahn#...#aahn#..",
	".#hah#...#aaabh#.",
	"#haabh#..#habbaa#",
	"#######..########"]
const LEATHER := [
	"....#########....",
	"...#nvun#nvvv#...",
	"...#nvvn#nvuuv#..",
	"...#nvun#nvuuv#..",
	"..#nvvn##nvuu#...",
	"..#nvu#..#nvu#...",
	"..#nvv#..#vuu#...",
	".#bbba#.#gbbbg#..",
	".#ahha#.#bahae#..",
	".#gaha#.#ogbao#..",
	".#hahh#..#bahh#..",
	".#hah#...#abha#..",
	".#hah#...#bahh#..",
	".#bgh#...#obbh#..",
	".#aah#...#aabb#..",
	".#habh#..#aahab#.",
	"#ahabh#..#habbbg#",
	"#######..########"]
var sheet: Image
var pivot := Vector2i.ZERO

func dot(x:int,y:int,key:String) -> void:
	if key != ".": sheet.set_pixelv(pivot+Vector2i(x,y),Color(COLORS[key]))


func stamp(x:int,y:int,rows:Array) -> void:
	for j in rows.size():
		for i in rows[j].length(): dot(x+i,y+j,rows[j][i])


func head(index:int) -> void:
	# Two cuts of the same portrait. Leave the upper edge open inside helmets.
	for fitted in [false,true]:
		pivot=Vector2i(24+48*index,24+48*int(fitted))
		var top := -16
		for j in range(3 if fitted else 0, FACE.size()):
			stamp(-9,top+j,[FACE[j]])
		var y:int = -11 + [-1,0,1,0,0][index]
		# The brow is separate from the nose and the pupil has a single catchlight.
		if index==3:
			stamp(3,y+1,["h##s","psSs"])
		else:
			stamp(3,y,["h###","SS#s","Sa#s"])
			if index==4: stamp(3,y,["ph##"])
		if fitted: dot(-7,-13,".")
		dot(1,-7,"G")
		dot(0,-7,"h")

# The coat has two separate hems. Draw the garnet lining behind the boots,
# the nearer lapel just above them. Folds travel down the seam with a phase lag.
func train(frame:int,front:bool) -> void:
	pivot=Vector2i(32+(frame%8)*48,24+(2+int(frame/8)+(2 if front else 0))*48)
	var amount := float(frame)/15.0
	var lines:Array[Vector2i]=[]
	for i in 20:
		var u := i/19.
		var x := -3.0 - u*(5.+amount*18.) - sin(u*PI)*amount*2.
		var y := 8.0 + u*(13.-amount*13.) + sin(u*PI*2.-amount*6.)*amount*1.7
		y -= sin(u*PI)*amount*3.0
		var center := Vector2(x,y)
		if not front: center+=Vector2(3.0-amount*1.4,amount*6.5-1.)*u
		else: center+=Vector2(-1.,-1.5*amount)*u
		var width := (4.0 if front else 6.0)*(1.0-pow(u,2.0))+.4
		var norm := Vector2(1.-.94*amount,.2+amount).normalized()
		var a := (center-norm*width).round()
		var b := (center+norm*width).round()
		lines.append(Vector2i(a))
		lines.push_front(Vector2i(b))
	var poly := PackedVector2Array()
	for p in lines: poly.append(Vector2(p))
	for j in range(-7,23):
		for i in range(-31,10):
			if not Geometry2D.is_point_in_polygon(Vector2(i,j),poly): continue
			var u := clampf((j-6.)/15.*(1.-amount)+(-i-3.)/23.*amount,0.,1.)
			var fold := (i+3.+u*5.)*(1.-amount)+(j-7.+u+sin(u*PI)*3.)*amount
			if not front: fold -= amount*3.2
			var tone := "v" if front else "w"
			if fold < -2: tone="n" if front else "r"
			elif fold < -.2: tone="u" if front else "c"
			elif fold > 1.6: tone="n" if front else "r"
			dot(i,j,tone)
	for i in lines.size():
		var a := lines[i]
		var b := lines[(i+1)%lines.size()]
		var n := maxi(1,maxi(absi(a.x-b.x),absi(a.y-b.y)))
		for k in n:
			var p := Vector2(a).lerp(Vector2(b),float(k)/n).round()
			if front and i<18:
				dot(int(p.x)-int(amount<.55),int(p.y)-int(amount>=.55),"g" if i%9 else "o")
			dot(int(p.x),int(p.y),"#")


func _initialize() -> void:
	var poses:Array=load("res://scripts/entities/character_rig.gd").SHOULDERS
	sheet=Image.create(40*poses.size(),96,false,Image.FORMAT_RGBA8)
	for i in poses.size():
		pivot=Vector2i(i*40+20,48)+Vector2i(poses[i])
		stamp(-12,-22,FELT)
		pivot.y+=48
		if i in [2,3,4,5]:
			# Keep the collar at the sternum. The belt trails the chest during a stride.
			for y in JACKET.size():
				stamp(-8-clampi((y-6)/3,0,4),y-6,[JACKET[y]])
		else:
			stamp(-8,-6,JACKET)
	var result := sheet.save_png(OUT+"regent_wear.png")
	assert(result == OK)
	sheet=Image.create(384,288,false,Image.FORMAT_RGBA8)
	for i in 5: head(i)
	pivot=Vector2i(24+48*5,24)
	stamp(-9,-20,HAIR)
	pivot.x+=48
	stamp(-3,-3,GLOVE)
	pivot.x+=48
	stamp(-8,-18,IDLE)
	pivot.y += 48
	stamp(-8,-18,LEATHER)
	pivot.x -= 48
	stamp(-6,-4,VEST)
	pivot.x -= 48
	stamp(-3,-9,["####hhhhhhh##","#nvuvvvuvvvn#",".#rwwwwwwrn#.","..#rrwnnnn#..","...#######..."])
	for i in 16:
		train(i,false)
		train(i,true)
	result = sheet.save_png(OUT+"regent_tailor.png")
	assert(result == OK)
	quit()
