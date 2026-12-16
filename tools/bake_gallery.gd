extends SceneTree
## Two independent native pixel levels. Work only from the project inspection
## masters. Material ramps come from the worn sprites, including guild dyes.
const ITEMS := "res://assets/sprites/items/"
const GALLERY := ITEMS+"gallery/"
const INK := Color("171323")
const TYPES := ["arm","helm","legs","bag","rig","wpn","acc","pick","mod"]
const CELL := 96
const COLUMNS := 16

func _init() -> void:
	var dyes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var ids: Array[String] = []
	for file in DirAccess.get_files_at(ITEMS+"inspection"):
		if file.ends_with(".png") and file.get_slice("_",0) in TYPES: ids.append(file.get_basename())
	ids.sort()
	var icons := Image.create_empty(CELL*COLUMNS,CELL*ceili(float(ids.size())/COLUMNS),false,Image.FORMAT_RGBA8)
	var regions := {}
	for i in ids.size():
		var id := ids[i]
		var master := Image.load_from_file(ProjectSettings.globalize_path(ITEMS+"inspection/"+id+".png"))
		master.convert(Image.FORMAT_RGBA8)
		var palette: Array[Color] = []
		for swatch in dyes.get(id,[]): palette.append(Color(swatch))
		var long_item := id.begins_with("wpn_") or id.begins_with("pick_")
		var icon := paint(master,94 if long_item else 64,palette,true)
		var corner := Vector2i(i%COLUMNS,i/COLUMNS)*CELL
		icons.blit_rect(icon,icon.get_used_rect(),corner)
		var size := icon.get_used_rect().size
		regions[id]=[corner.x,corner.y,size.x,size.y]
		var plate := paint(master,208,palette,false)
		plate.resize(plate.get_width()*2,plate.get_height()*2,Image.INTERPOLATE_NEAREST)
		if plate.save_png(GALLERY+id+".png")!=OK: quit(1);return
	if icons.save_png(GALLERY+"thumbs.png")!=OK: quit(1);return
	var file := FileAccess.open("res://scripts/data/gallery_regions.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(regions,"",true)+"\n")
	file.close()
	print("GALLERY ",ids.size()," plates, ",dyes.size()," wearable palettes")
	quit()

func paint(master: Image, extent: int, dyes: Array[Color], small: bool) -> Image:
	# Filter at the target size before quantizing, so a buckle crossing two
	# sample centres survives. Keep translucent edge colours out of the metal.
	var src := master.get_region(master.get_used_rect())
	var wh := src.get_size()
	var dims := (Vector2(wh)*float(extent-2)/maxi(wh.x,wh.y)).round()
	src.fix_alpha_edges()
	src.resize(int(dims.x),int(dims.y),Image.INTERPOLATE_LANCZOS)
	var soft := src.duplicate() as Image
	soft.resize(maxi(1,int(dims.x/3)),maxi(1,int(dims.y/3)),Image.INTERPOLATE_BILINEAR)
	soft.resize(int(dims.x),int(dims.y),Image.INTERPOLATE_BILINEAR)
	var out := Image.create_empty(int(dims.x)+2,int(dims.y)+2,false,Image.FORMAT_RGBA8)
	var threshold := .27 if small else .44
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x,y)
			if c.a < threshold: continue
			var lum := c.get_luminance()
			var contrast := lum-soft.get_pixel(x,y).get_luminance()
			var tone := clampf(lum*(1.34 if small else 1.12)+contrast*(.64 if small else .36),0,1)
			var base := Color(c.r,c.g,c.b,1)*((tone+.025)/(lum+.026))
			if not dyes.is_empty():
				var dye := dyes[0].lerp(dyes[1],minf(1,tone*3))
				if tone>.333: dye=dyes[1].lerp(dyes[2],minf(1,(tone-.333)*2.5))
				# Keep rubies, lamp glass, dyed linings and gilding independent.
				var gilt := c.r>c.b*1.44 and c.g>c.b*1.12 and c.g>.29
				if gilt: dye=dyes[3].lerp(Color("fff0be"),maxf(0,tone-.6)*2)
				var amount := .56 if small else .46
				if c.s>.46 and not gilt: amount *= .33
				if gilt: amount *= .65
				base=base.lerp(dye,amount)
			var levels := 16.0 if small else 32.0
			var lift := roundf(tone*levels)/levels-tone
			c=Color(base.r+lift,base.g+lift,base.b+lift,1).clamp()
			c=c.lightened(.03 if small else .01)
			if tone<.16: c=c.lerp(INK,.55*(1.0-tone/.16))
			out.set_pixel(x+1,y+1,c)
	# One uninterrupted silhouette at the icon scale, a thinner ink edge on plates.
	for y in out.get_height():
		for x in out.get_width():
			if out.get_pixel(x,y).a>0: continue
			for step: Vector2i in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
				var at := Vector2i(x-1,y-1)+step
				if at.x>=0 and at.y>=0 and at.x<dims.x and at.y<dims.y and src.get_pixelv(at).a>=threshold:
					out.set_pixel(x,y,INK)
					break
	return out.get_region(out.get_used_rect())
