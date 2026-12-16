extends SceneTree
## Original 1:1 pixel keys. Run from the project root with --headless --script.
## Ink, shade, fabric, fold, rim, leather, trim, glint, skin, shadow.
const COLORS := [
	"16131d 211f2d 343348 484960 73728a 604236 ab8053 e9cc88 936044 382730",
	"12131c 22232e 363847 5d5d6a 9998a5 655044 be9760 f2e5c6 807477 282533",
	"15101f 231a2e 352943 514160 796477 603847 a56b50 e4c380 995c42 332030",
	"241822 64514a 998779 bfb3a1 e1d5bc 854e3c b97a51 f6cb97 dd996d 543133",
	"190f18 35232a 4b332a 76503b 9d7854 59301d bf8544 ffd789 985d36 302126"]
const CLOTH := [
	"..000000..000..",".0433343003320.","043223232322120","032112232211110","021111112121110",".0112211111100.","..0000000000..."]
const MAIL := [
	".000000.00000..","04474330434330.","034432134322120","032221032221310","021111021112110","012223012111210",".0000000000000."]
const ROLL := [
	"..00000000.....",".0434333430000.","044323223244430","033232123232320","022111212311210",".0112221122210.","..00000000000.."]
const BRACER := [
	"...0000000000..",".0043433673640.","043532222623520","032522111621510","021521212612510",".0011111111100.","...000000000..."]
const VAMBRACE := [
	"..0000000000...","00433474444600.","043332333336320","032212222226210","021111112216110","012223322221110",".0000000000000."]
const SKIN := [
	"...00000000....",".007888886600..","076888888885600","085666686665850","056655565555510",".0955595999900.","..0000000000..."]
const EPAULET := [
	"...0000..","..067640.",".06333430","063222230","062112220",".05511210","..000000."]
const PLATE := [
	"...00000...","..0477430..",".044443330.","04333222230","06322211120","04666666660",".034333320.", "..0221120..","...00000..."]
const SLEEVE := ["..0000..",".044430.","04332330","03222210","0211210.",".01110..","..000..."]
const FIST := [".0000..","054460.","0253350",".032230","0511110",".00000."]
const PALM := ["..00...","00540..","0533000","0233430",".012220","..0000."]
const DRAW := [".000..","053400","025320",".00320",".0110.","..00.."]
const GAUNTLET := ["..0000.",".047430","0632320","0321210","0212110",".00000."]
const HAND := [".0000..","076860.","0686860",".065560","0559590",".00000."]

func _initialize() -> void:
	var sheet := Image.create(96,80,false,Image.FORMAT_RGBA8)
	for family in COLORS.size():
		var palette: PackedStringArray = COLORS[family].split(" ")
		var parts := [CLOTH,BRACER,EPAULET,FIST,PALM,DRAW]
		match family:
			1: parts = [MAIL,VAMBRACE,PLATE,GAUNTLET,PALM,DRAW]
			2: parts[2] = SLEEVE
			3: parts = [ROLL,SKIN,SLEEVE,HAND,PALM,DRAW]
			4: parts[2] = PLATE
		for col in parts.size():
			var rows: Array = parts[col]
			for y in rows.size():
				var line: String = rows[y]
				for x in line.length():
					if line[x]==".": continue
					var key := int(line[x])
					if family==3 and col>=4: key = [0,9,5,6,8,5,7,7,8,9][key]
					var px := col*16+(16-line.length())/2+x
					var py := family*16+(16-rows.size())/2+y
					sheet.set_pixel(px,py,Color(palette[key]))
	quit(sheet.save_png("res://assets/sprites/characters/hunter_arms.png"))
