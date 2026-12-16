extends PanelContainer
## Persistent item plate, independent of the floating detail cards in the mine.
const Gear := preload("res://scripts/ui/gear_ui.gd")
const Art := preload("res://scripts/ui/item_showcase.gd")
signal act(item: ItemInstance, source: Control, socket: bool)
var item: ItemInstance
var source: Control
var title: Label
var category: Label
var painting: Control
var _stats: ItemCardStats
var _scroll: ScrollContainer
var _facts: VBoxContainer
var _value: Label
var _weight: Label
var _size: Label
var _amount: Label
var _action: Button
var _sockets: Button
var _details: Button
var _tex: Texture2D
var _tint := Color.WHITE
var _grade := 1
var _signature := 0
var _flip := false
var _mounted := false
var _age := 0.0

func _ready() -> void:
	var body := InventorySkin.column(self,4)
	var heading := InventorySkin.row(body)
	InventorySkin.ledger_title(heading,"search","物品检视")
	Gear.rule(body)
	title = InventorySkin.label(body,"",InventorySkin.PAPER)
	InventorySkin.engrave(title,14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	category = InventorySkin.label(body,"",Gear.SOFT)
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	category.clip_text = true
	painting = Control.new()
	painting.size_flags_vertical=Control.SIZE_EXPAND_FILL
	painting.mouse_filter=Control.MOUSE_FILTER_IGNORE
	painting.draw.connect(_draw_plate)
	body.add_child(painting)
	_facts = InventorySkin.column(body,3)
	_amount = _row("stash","每格估值")
	_value = _row("coin","估值")
	_weight = _row("scale","重量")
	_size = _row("bag","占格")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y=64
	_scroll.focus_mode=Control.FOCUS_ALL
	_scroll.follow_focus=true
	body.add_child(_scroll)
	_stats=ItemCardStats.new()
	_scroll.add_child(_stats)
	_scroll.hide()
	Gear.rule(body)
	var actions := InventorySkin.row(body,3)
	_details = Gear.action(actions,"详情",flip)
	_sockets = Gear.action(actions,"插槽",_request.bind(true))
	_action = Gear.action(actions,"",_request.bind(false),true)
	for b: Button in [_details,_sockets,_action]:
		InventorySkin.ledger_key(b,b==_action)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.clip_text=true
		b.custom_minimum_size=Vector2(34,22)
	_details.tooltip_text="F2 / L3"

func _row(icon: String, caption: String) -> Label:
	var record := InventorySkin.column(_facts,3)
	Gear.rule(record)
	var line := InventorySkin.row(record,4)
	InventorySkin.picture(line,InventorySkin.symbol(icon),Vector2(13,13)).modulate=InventorySkin.GILT
	var key := InventorySkin.label(line,caption,InventorySkin.SECONDARY.lightened(.24))
	key.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	key.clip_text=true
	var label := InventorySkin.label(line,"",InventorySkin.PAPER)
	InventorySkin.menu_caption(label,11)
	return label

func valid() -> bool:
	if item==null or not is_instance_valid(source) or (not _mounted and not source.is_visible_in_tree()): return false
	if source is EquipmentSlot: return source.item==item and GameState.equip_slots.get(source.key)==item
	return source is LootContentsView and source.inventory!=null and source.inventory.get_by_uid(item.uid)==item

func _request(socket: bool) -> void:
	if not _mounted and valid() and item.searched and TarkovGridView.drag_state.is_empty():
		act.emit(item,source,socket)

func present(next: ItemInstance, origin: Control, mounted := false) -> void:
	var known := next!=null and next.searched
	var sig := hash([next.uid,next.def_id,next.count,next.quality,next.durability,next.affixes,next.sockets,next.rotated,next.insured]) if known else -1
	if next==item and origin==source and sig==_signature and mounted==_mounted: return
	if is_instance_valid(source) and source is LootContentsView: source.reviewed_uid = -1
	if is_instance_valid(source) and source is EquipmentSlot:
		source.reviewed = false
		source.queue_redraw()
	if known and origin is EquipmentSlot:
		origin.reviewed = true
		origin.queue_redraw()
	if known and origin is LootContentsView: origin.reviewed_uid = next.uid
	_mounted=mounted
	item=next
	source=origin
	_signature=sig
	_age=0.0
	_flip=false
	_scroll.hide()
	_facts.visible=known
	category.visible=known
	_details.text="详情"
	_details.visible=known
	_action.visible=known and not mounted and not FirstDay.reserved(next)
	_sockets.hide()
	if not known:
		title.tooltip_text=""
		title.text="未鉴定物品" if next!=null else "空槽"
		title.add_theme_color_override("font_color",Gear.SOFT)
		category.text=""
		_tex=null
		_grade=0
		painting.queue_redraw()
		return
	var data := ItemDB.get_item(item.def_id)
	_tex=InventorySkin.item_preview(item.def_id)
	painting.texture_filter=Art.sampling(_tex)
	_grade=item.display_grade()
	_tint=ItemDB.get_rarity_info(_grade).color
	title.text=Loc.t(data.name)
	title.tooltip_text=title.text
	title.add_theme_color_override("font_color",_tint.lerp(InventorySkin.PAPER,.28))
	category.text=Loc.t(ItemCardStats.category(data)) + ("  ×%d"%item.count if item.count>1 else "")
	if not item.finish.is_empty(): category.text=ItemInstance.Finish.caption(item.def_id,item.finish)
	var dims:=item.get_size()
	var total:=item.unit_value()*item.count
	_value.text=GameState.format_money(total)
	_amount.text=GameState.format_money(roundi(float(total)/maxi(1,dims.x*dims.y)))
	_amount.get_parent().get_parent().visible=data.cat=="loot" and not FirstDay.reserved(item)
	_weight.text="%.2f kg"%item.get_weight_kg()
	_size.text="%d × %d"%[dims.x,dims.y]
	_sockets.visible=not mounted and data.cat=="weapon" and not GearCraft.sockets_for(data).is_empty()
	_action.text="卸下" if source is EquipmentSlot else ("穿戴" if not GameState.slot_for_item_def(item.def_id).is_empty() else "操作")
	painting.queue_redraw()
	if mounted: flip(false)

func flip(play := true) -> void:
	if not valid() or not item.searched: return
	_flip=not _flip
	_scroll.visible=_flip
	_facts.visible=not _flip
	category.visible=not _flip or ItemDB.get_item(item.def_id).cat=="mod"
	_details.text="简览" if _flip else "详情"
	if _flip:
		var width:=maxi(112,floori(size.x)-32)
		_stats.populate(item.def_id,item,source is LootContentsView,width,false,ItemCardStats.Page.INSPECT)
		var data:=ItemDB.get_item(item.def_id)
		if _stats.get_child_count()==0:
			var words:=Loc.t(str(data.get("desc","")))
			if not words.is_empty():
				var lore:=InventorySkin.label(_stats,words,Gear.SOFT)
				lore.custom_minimum_size.x=width
				lore.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		# Short fitting notes leave the space to the existing illustration.
		_scroll.custom_minimum_size.y = 64 if data.cat=="mod" else 146
		_scroll.scroll_vertical=0
	if play: AudioManager.play_sfx("sfx_page",-10)

func _process(delta: float) -> void:
	if is_visible_in_tree() and _age<.24:
		_age+=delta
		painting.queue_redraw()

func _draw_plate() -> void:
	var area:=Rect2(Vector2.ZERO,painting.size)
	if area.size.y<5: return
	var center:=area.get_center().floor()
	painting.draw_rect(area,Color("#11141b"))
	painting.draw_rect(area.grow(-.5),Color("#484955"),false,1)
	InventorySkin.step_frame(painting,area.grow(-3),InventorySkin.GILT)
	if _tex==null:return
	var power:=.043 if _grade>=5 else .014
	for i in range(12,0,-1):
		painting.draw_circle(center,minf(area.size.x,area.size.y)*.039*i,Color(_tint,power))
	var dst:=Art.fit(_tex,area.grow(-13))
	var lift:=0 if AudioManager.reduce_shake else roundi(4*(1.0-smoothstep(0,.2,_age)))
	dst.position.y+=lift-2
	painting.draw_texture_rect(_tex,Rect2(dst.position+Vector2(1,3),dst.size),false,Color(0,0,0,.52))
	painting.draw_texture_rect(_tex,dst,false)
	if not item.finish.is_empty(): preload("res://scripts/ui/clock_seal.gd").badge(painting,Vector2(area.end.x-16,16),item.def_id,item.finish)
	for i in _grade:
		var pos:=Vector2(center.x+7*(i-(_grade-1)*.5),area.end.y-8)
		painting.draw_set_transform(pos,PI*.25)
		painting.draw_rect(Rect2(-2,-2,4,4),_tint.darkened(.32))
		painting.draw_rect(Rect2(-1,-1,2,2),_tint.lightened(.3))
	painting.draw_set_transform(Vector2.ZERO)
