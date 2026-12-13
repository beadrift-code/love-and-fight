extends RefCounted
## Native-pixel mounts for existing inspection paintings. The 640x360 viewport
## is the only raster pass. Never stretch an item to match a cell's aspect.
const Chrome := InventorySkin.Chrome
const RIM := Color("#624c42")
const HINGE := Color("#c49b63")
const DARK := Color("#121320")


# Preserve the square pixels of atlas art and small inventory sprites.
# The larger inspection paintings need interpolation when reduced.
static func sampling(texture: Texture2D) -> CanvasItem.TextureFilter:
	if texture == null or maxi(texture.get_width(),texture.get_height()) <= 128:
		return CanvasItem.TEXTURE_FILTER_NEAREST
	return CanvasItem.TEXTURE_FILTER_LINEAR


static func fit(texture: Texture2D, area: Rect2) -> Rect2:
	if texture==null or area.size.x<=0 or area.size.y<=0: return Rect2()
	var src := texture.get_size()
	var scale := minf(4.0,minf(area.size.x/src.x,area.size.y/src.y))
	if scale > 1.0 and sampling(texture) == CanvasItem.TEXTURE_FILTER_NEAREST:
		scale = floorf(scale)
	var span := (src*scale).round().max(Vector2.ONE)
	return Rect2((area.get_center()-span*.5).round(),span)


static func footprint(canvas: Control, dims: Vector2i, right: Vector2, tone: Color) -> void:
	if dims.x<=0 or dims.y<=0: return
	var cell := 3 if maxi(dims.x,dims.y)>3 else 4
	var start := right-Vector2(dims.x*cell,0)
	canvas.draw_rect(Rect2(start-Vector2(2,2),Vector2(dims*cell)+Vector2(3,3)),Color("#10111ce6"))
	for j in dims.y:
		for i in dims.x:
			canvas.draw_rect(Rect2(start+Vector2(i,j)*cell,Vector2.ONE*(cell-1)),tone)


static func mount(canvas: Control, size: Vector2, accent: Color) -> void:
	var x := floorf(size.x*.5)
	var y := floorf(size.y*.5)
	var big := size.x>=110
	var area := Rect2(Vector2.ZERO,size)
	var velvet := Color("#222234").lerp(accent,.075)
	canvas.draw_style_box(Chrome.panel(0,0,true,DARK),area)
	# Folds recede towards the dark outside edge. Facets are deliberately stepped.
	canvas.draw_rect(area.grow(-3),velvet.darkened(.24))
	var span := int(minf(size.x*.45,size.y*.68))
	for side in [-1,1]:
		for i in 4:
			var edge := roundf((x-4)*i/4.0)
			var thick := roundf((x-4)*(i+1)/4.0)-edge
			canvas.draw_rect(Rect2(x+side*edge-(thick if side<0 else 0),4,thick,size.y-10),velvet.darkened(i*.055))
	var glow := velvet.lerp(accent,.12)
	for n in range(3,0,-1):
		var r := roundi(span*n/4.0)
		var tip := mini(r,roundi(y-6))
		var c := velvet.lerp(glow,(4-n)/3.0)
		# An eight-sided seal behind the object.
		canvas.draw_rect(Rect2(x-r,y-floorf(tip*.5),2*r,2*floorf(tip*.5)),c)
		for k in 4:
			var w := r-floorf(r*(k+1)*.125)
			var h := floorf(tip*(5+k)*.125)
			canvas.draw_rect(Rect2(x-w,y-h,2*w,2*h),c)
	if big:
		for side in [-1,1]:
			var post := 7 if side<0 else int(size.x)-8
			canvas.draw_rect(Rect2(post,11,1,size.y-22),RIM)
			for i in 3:
				canvas.draw_rect(Rect2(post-i,y-4+i,1+i*2,9-i*2),[RIM,HINGE,Chrome.BRONZE][i])
			canvas.draw_rect(Rect2(post,y-2,1,4),Chrome.GOLD)
			var b := 10 if side<0 else int(size.x)-19
			canvas.draw_rect(Rect2(b,6,9,1),RIM)
		for i in 4:
			canvas.draw_rect(Rect2(x-9+i*3,3+i,19-i*6,1),RIM)
		canvas.draw_rect(Rect2(x-1,3,3,3),accent.lerp(Chrome.GOLD,.4))
		canvas.draw_rect(Rect2(x,3,1,1),Chrome.BONE)
	var half := floorf(size.x*.36)
	canvas.draw_rect(Rect2(x-half-2,size.y-6,half*2+4,2),Chrome.INK)
	canvas.draw_rect(Rect2(x-half,size.y-7,half*2,1),RIM)
	canvas.draw_rect(Rect2(x-floorf(half*.54),size.y-7,2*floorf(half*.54),1),accent.lerp(HINGE,.55))


static func present(canvas: Control, texture: Texture2D, accent: Color, dims := Vector2i.ZERO, lift := 0) -> void:
	mount(canvas,canvas.size,accent)
	if texture==null: return
	var border := 12 if canvas.size.x>=110 else 5
	var box := Rect2(border,6,canvas.size.x-border*2,canvas.size.y-14)
	var target := fit(texture,box)
	target.position.y-=lift
	canvas.draw_texture_rect(texture,Rect2(target.position+Vector2(1,2),target.size),false,Color("#09081599"))
	canvas.draw_texture_rect(texture,target,false)
	footprint(canvas,dims,Vector2(canvas.size.x-7,7),accent.lerp(Chrome.GOLD,.32))


static func slot(canvas: Control, area: Rect2, accent: Color, selected: bool, hover: bool, down: bool) -> void:
	var base := Chrome.WELL.lerp(accent,.075)
	var color := Color("#46333a") if selected else base
	if down: color=color.darkened(.24)
	elif hover: color=color.lightened(.06)
	canvas.draw_rect(area,Chrome.INK)
	canvas.draw_rect(area.grow(-1),Chrome.GOLD if selected else (Chrome.BRONZE if hover else Chrome.LINE))
	canvas.draw_rect(area.grow(-2),color)
	canvas.draw_rect(Rect2(3,3,area.size.x-6,1),color.lightened(.1))
	var cx := floorf(area.size.x*.5)
	canvas.draw_rect(Rect2(cx-10,1,20,2),accent)
	for i in 3:
		canvas.draw_rect(Rect2(cx-2+i,3+i,5-2*i,1),accent)
	if selected or hover:
		InventorySkin.corners(canvas,area.grow(-1),Chrome.BONE if hover else Chrome.GOLD)
