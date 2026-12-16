extends Control
## Work order on the estate ledger. The joining animation is visual only;
## inputs and the finished object have already changed hands in one save.
const Desk := preload("res://scripts/ui/estate_desk.gd")
const Trim := preload("res://scripts/ui/counter_trim.gd")
var _ids: Array[String] = []
var _art: Array[Texture2D] = []
var _captions: Array[String] = []
var _have: Array[bool] = []
var _time := 1.0
var _quote := ""


func configure(job: Dictionary, complete: bool, just_finished := false) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(284,80)
	size_flags_horizontal = SIZE_EXPAND_FILL
	_quote = Loc.t("商人回收")+" "+GameState.format_money(EstateBusiness.resale_value(job.output))
	var receipt:Dictionary=GameState.business.get("clock_receipt",{})
	var output_name:=Loc.t(ItemDB.get_item(job.output).name)
	if complete and receipt.get("id","")==job.output and int(receipt.get("day",0))==EstateBusiness.commission_day():
		var finish:=ItemInstance.Finish.read(job.output,receipt.get("finish"))
		if not finish.is_empty():
			_quote=ItemInstance.Finish.caption(job.output,finish)+"  "+GameState.format_money(receipt.direct)
	_art.clear()
	_ids.assign([job.part,job.mate,job.output])
	_have.assign([complete or EstateBusiness.has_material(job.part),complete or EstateBusiness.has_material(job.mate),complete])
	for id in _ids: _art.append(InventorySkin.item_preview(id))
	_captions.assign([job.where,"回收小屋",output_name])
	_time = 0.0 if just_finished else 1.0
	set_process(just_finished)
	tooltip_text = "%s + %s → %s" % [ItemDB.get_item(job.part).name,ItemDB.get_item(job.mate).name,ItemDB.get_item(job.output).name]
	queue_redraw()


func _process(delta: float) -> void:
	_time = minf(1.0,_time+delta/.86)
	if _time>=1.0: set_process(false)
	queue_redraw()


func _label_at(x: float, y: int, width: int, title: String, color: Color) -> void:
	var words := Loc.t(title)
	var measured := Desk.FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	var px := clampi(floori(width*11.0/maxf(1,measured)),8,11)
	draw_string(Desk.FONT,Vector2(x-width/2,y),words,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)


func _draw() -> void:
	if _ids.is_empty(): return
	if _have[2] and _time>=1.0:
		var tray:=Rect2(3,3,size.x-6,74)
		draw_style_box(InventorySkin.Chrome.panel(1,1,true,Desk.FELT),tray)
		var span:=_art[2].get_size()
		span=(span*(62/maxf(span.x,span.y))).round()
		draw_texture_rect(_art[2],Rect2((Vector2(45,40)-span*.5).round(),span),false)
		var middle:=floorf(size.x*.5)+39
		_label_at(middle,31,int(size.x)-100,_captions[2],Desk.BRASS)
		_label_at(middle,52,int(size.x)-100,_quote,Desk.CREAM)
		return
	var pitch := floorf(size.x/3)
	var centers := [Vector2(pitch*.5,26).round(),Vector2(pitch*1.5,26).round(),Vector2(pitch*2.5,26).round()]
	var target: Vector2 = centers[2]
	for i in 3:
		var c: Vector2 = centers[i]
		if i<2:
			var m := c+Vector2(floorf(pitch*.5),0)
			draw_rect(Rect2(m-Vector2(5,1),Vector2(11,2)),Desk.BRASS)
			if i==0: draw_rect(Rect2(m-Vector2(1,5),Vector2(2,10)),Desk.BRASS)
			else:
				for k in 5:
					for d in [-1,1]: draw_rect(Rect2(m+Vector2(4-k,d*k),Vector2(2,2)),Desk.BRASS)
		draw_style_box(InventorySkin.Chrome.panel(0,0,true,Desk.FELT),Rect2(c-Vector2(26,25),Vector2(52,50)))
		if _have[i]:
			for j in 5:
				draw_circle(c,22-j*3,Color(1,.78,.35,.055))
		var lit := _have[i] and (i!=2 or _time>.4)
		var col := Color.WHITE if lit else Color(.62,.65,.65,.73)
		var dim := _art[i].get_size()
		var peak := sin(PI*clampf((_time-.4)/.60,0,1)) if i==2 else 0.0
		var wh := (dim*((38+peak*6)/maxf(dim.x,dim.y))).round()
		draw_texture_rect(_art[i],Rect2((c-wh*.5).round(),wh),false,col)
		if i<2:
			_label_at(c.x,64,int(pitch)-6,ItemDB.get_item(_ids[i]).name,Desk.CREAM)
			_label_at(c.x,78,int(pitch)-6,("已使用" if _have[2] else "已备齐") if lit else _captions[i],Color("#96d0aa") if lit else Desk.BRASS)
		else:
			_label_at(c.x,64,int(pitch)-6,_captions[i],Desk.BRASS)
			_label_at(c.x,78,int(pitch)-6,_quote,Desk.CREAM)
	if _time<.40:
		for i in 2:
			for k in 9:
				var t := clampf(_time/.40-k*.027,0,1)
				var start: Vector2 = centers[i]
				var p := start.lerp(target,t)-Vector2(0,(17-8*i)*sin(PI*t))
				draw_rect(Rect2(p.round(),Vector2(3,3)),Color(1,.82,.43,1-k*.09))
	elif _time<1.0:
		var t := (_time-.4)/.6
		for i in 16:
			var p := target+Vector2.from_angle(i*TAU/16)*(12+22*t)
			draw_rect(Rect2(p.round(),Vector2(2,3)),Color(1,.9,.6,1-t))
