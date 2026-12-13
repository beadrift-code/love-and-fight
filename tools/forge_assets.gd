extends SceneTree
## Run through GODOT_BIN=… node tools/pixel_art/guild.mjs. The wear pass never touches inventory illustrations.
func _init() -> void:
	var root := OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().has("--wear-only"):
		quit(_bake_wardrobe(root))
		return
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/data/armor_lines.json"))
	var sheets := {}
	for name in ["helm","coatA","coatB","legs"]:
		var master := Image.load_from_file("res://tools/pixel_art/masters/guild/"+name+".png")
		var cols := 5 if name.begins_with("coat") else 3
		var count := 15 if cols==5 else 18
		var cells := _split(master,cols,count)
		if cells.size()!=count:
			printerr(name," expected ",count," parts, found ",cells.size())
			quit(1)
			return
		sheets[name] = cells
	for row in catalog:
		if not row.has("row"): continue
		var idx := int(row.row)
		var atlas := "helm" if row.slot=="helmet" else "legs"
		if row.slot=="armor":
			atlas = "coatA" if idx<15 else "coatB"
			idx %= 15
		var plate: Image = sheets[atlas][idx]
		var path := "res://assets/sprites/items/"
		plate.resize(plate.get_width()*2,plate.get_height()*2,Image.INTERPOLATE_LANCZOS)
		if plate.save_png(path+"inspection/"+row.id+".png")!=OK: quit(1); return
		var icon := plate
		var s := icon.get_size()
		var dims := (Vector2(s)*23.0/float(maxi(s.x,s.y))).round()
		icon.resize(int(dims.x),int(dims.y),Image.INTERPOLATE_LANCZOS)
		for y in int(dims.y):
			for x in int(dims.x):
				var px := icon.get_pixel(x,y)
				if px.a < .33: px = Color.TRANSPARENT
				else:
					px = Color(px.r*1.34,px.g*1.34,px.b*1.34,1)
				icon.set_pixel(x,y,px)
		icon.resize(int(dims.x*2),int(dims.y*2),Image.INTERPOLATE_NEAREST)
		if icon.save_png(path+row.id+".png")!=OK: quit(1); return
	quit(_bake_wardrobe(root))


func _bake_wardrobe(root: String) -> int:
	var sizes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root.path_join("sizes.json")))
	for key: String in sizes:
		if not key.is_valid_identifier() or not (key.begins_with("guild_") or key.begins_with("worn_")):
			return 1
		var size := Vector2i(sizes[key][0], sizes[key][1])
		var pixels := FileAccess.get_file_as_bytes(root.path_join(key + ".rgba"))
		if pixels.size() != size.x * size.y * 4: return 1
		var page := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels)
		if page.save_png("res://assets/sprites/characters/" + key + ".png") != OK: return 1
	return 0

# Isolate artwork by connected alpha, so a plume or a cloak may overhang the regular cell.
func _split(img: Image, columns: int, count: int) -> Dictionary:
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var raw := img.get_data()
	var cells := {}
	var seen := PackedByteArray()
	seen.resize(w*h)
	var dirs := [-1,1,w,-w]
	for pos in w*h:
		if seen[pos] or raw[pos*4+3]<115: continue
		var queue := PackedInt32Array([pos])
		seen[pos] = 1
		var head := 0
		var bounds := Rect2i(pos%w,pos/w,1,1)
		while head<queue.size():
			var here := queue[head]
			head += 1
			var p := Vector2i(here%w,here/w)
			if not bounds.has_point(p): bounds = bounds.merge(Rect2i(p,Vector2i.ONE))
			for delta: int in dirs:
				var nb := here+delta
				if nb<0 or nb>=w*h or seen[nb] or raw[nb*4+3]<115: continue
				if absi(nb%w-p.x)>1: continue
				seen[nb] = 1
				queue.append(nb)
		if head<1500: continue
		var center := bounds.get_center()
		var number := int(center.x*columns/w)+int(center.y*(count/columns)/h)*columns
		if cells.has(number):
			printerr("overlap ",number,bounds)
			return {}
		var out := Image.create(bounds.size.x+4,bounds.size.y+4,false,Image.FORMAT_RGBA8)
		for at in queue:
			var point := Vector2i(at%w,at/w)
			var dest := point-bounds.position+Vector2i(2,2)
			var color := img.get_pixelv(point)
			color.a = clampf(color.a*1.03,0,1)
			out.set_pixelv(dest,color)
			for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var other: Vector2i = point+offset
				if other.x<0 or other.y<0 or other.x>=w or other.y>=h: continue
				var edge := img.get_pixelv(other)
				if edge.a>.07 and edge.a<.45: out.set_pixelv(dest+offset,edge)
		print("plate ",number," ",bounds)
		cells[number] = out
	return cells
