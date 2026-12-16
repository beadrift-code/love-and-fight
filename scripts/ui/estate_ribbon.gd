extends RefCounted
## The upper bar always separates spendable coins from protected funds.
## Nothing on the playfield catches pointer events outside the two rails.
const Chrome := InventorySkin.Chrome
const Desk := preload("res://scripts/ui/estate_desk.gd")
const Terrace := preload("res://scripts/data/estate_terrace.gd")
const TOP := Rect2(8,5,624,38)
const BOTTOM := Rect2(8,296,624,56)
const PRIMARY := Rect2(488,310,132,28)
const VIEW := Rect2(492,12,62,24)
const BACK := Rect2(558,12,62,24)
const PREV := Rect2(304,310,32,28)
const NEXT := Rect2(340,310,32,28)
const TITLE := Rect2(68,302,224,20)
const NOTE := Rect2(68,324,224,18)
const MONEY := Rect2(380,310,100,28)
var spendable: Label
var locked: Label
var emblem: TextureRect
var quote_tip := ""


static func plate(parent: Control, rect: Rect2, compact := true) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",Chrome.panel(6,2,compact,Color("#181b2bf7")))
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(p)
	p.position=rect.position
	p.size=rect.size
	return p


static func mark(parent: Control, icon: Texture2D, at: Rect2) -> TextureRect:
	var pic := InventorySkin.picture(parent,icon,at.size)
	pic.position=at.position
	pic.size=at.size
	return pic


static func rule(parent: Control, at: Rect2) -> void:
	var line := ColorRect.new()
	line.position=at.position
	line.size=at.size
	line.color=Color("#5b4e49")
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func mount(host: Control) -> void:
	plate(host,TOP)
	plate(host,BOTTOM,false)
	rule(host,Rect2(299,13,1,22))
	rule(host,Rect2(392,13,1,22))
	rule(host,Rect2(484,13,1,22))
	for i in 2:
		var x := 303+92*i
		mark(host,InventorySkin.symbol("coin" if i==0 else "sealed"),Rect2(x+2,10,11,11))
		var caption := InventorySkin.label(host,["可用余款","预留"][i],Chrome.SILVER)
		caption.position=Vector2(x+13,10)
		caption.size=Vector2(72,12)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var cash := Desk.label(host,"",Chrome.MINT if i==0 else Chrome.GOLD)
		cash.position=Vector2(x,21)
		cash.size=Vector2(86,17)
		cash.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cash.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		cash.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		cash.mouse_filter=Control.MOUSE_FILTER_STOP
		if i==0: spendable=cash
		else: locked=cash
	var inset := Panel.new()
	inset.position=Vector2(20,304)
	inset.size=Vector2(40,40)
	inset.add_theme_stylebox_override("panel",Chrome.panel(0,0,true,Chrome.INK))
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(inset)
	emblem=mark(host,null,Rect2(24,308,32,32))
	rule(host,Rect2(296,309,1,30))


func refresh(value: int, art: Texture2D) -> void:
	emblem.texture=art
	spendable.text=GameState.format_money(value)
	locked.text=GameState.format_money(Terrace.reserve())
	quote_tip=Loc.t("现金")+"  "+GameState.format_money(GameState.gold)+"\n"
	quote_tip+="− "+Loc.t("预计应缴")+"  "+GameState.format_money(EstateBusiness.current_tax_target())+"\n"
	quote_tip+="− "+Loc.t("拍卖欠费")+"  "+GameState.format_money(int(GameState.business.get("fees",0)))+"\n"
	quote_tip+="− "+Loc.t("周转金")+"  "+GameState.format_money(Terrace.BUFFER)
	for text in [spendable,locked]:
		text.tooltip_text=quote_tip
		text.accessibility_name=(Loc.t("可用余款") if text==spendable else Loc.t("预留"))+" "+text.text


func offer(action: Button, price: Label, quote: Dictionary, command: String) -> void:
	var amount := GameState.format_money(quote.cost)
	price.text = amount
	price.add_theme_font_size_override("font_size",12)
	price.add_theme_constant_override("line_spacing",-1)
	if quote.ok:
		var remainder := Loc.t("付后余 %s") % GameState.format_money(int(quote.free)-int(quote.cost))
		price.text += "\n"+remainder
		fit_line(price,10)
	action.disabled=not quote.ok
	action.text=command if quote.ok else quote.reason
	action.tooltip_text=quote_tip
	if quote.reason=="余款不足":
		action.text=Loc.t("还差 ")+GameState.format_money(quote.short)
		action.tooltip_text=action.text+"\n"+quote_tip
	action.accessibility_name=action.text+" "+price.text.replace("\n"," ")


# A translated name can fill the rail before its slot number is appended.
# Recalculate from the native size each time, including after a shorter name.
static func fit_line(label: Label, px := 12) -> void:
	var font := label.get_theme_font("font")
	while px>9 and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>label.size.x:
		px-=1
	label.add_theme_font_size_override("font_size",px)


static func decorate(button: Button, symbol: String, help := "") -> void:
	button.icon=Chrome.icon(symbol)
	button.add_theme_constant_override("h_separation",4)
	if not help.is_empty():
		button.accessibility_name=help
		button.tooltip_text=help
	if button.text.is_empty(): button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER


static func hold_fill(button: Button, fill: ColorRect, fraction: float) -> void:
	if not fill.has_meta("original_caption"):
		fill.set_meta("original_caption",button.text)
		button.text = Loc.t("松开取消")
	fill.show()
	fill.position=Vector2(3,button.size.y-5)
	fill.size=Vector2(roundf((button.size.x-6)*clampf(fraction,0,1)),3)


static func end_hold(button: Button, fill: ColorRect) -> void:
	fill.hide()
	if fill.has_meta("original_caption"):
		button.text = fill.get_meta("original_caption")
		fill.remove_meta("original_caption")
