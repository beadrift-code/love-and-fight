class_name TreasureRevealCard
extends Control
## Discovery follows the appraisal of a container item.

const FACE := preload("res://assets/sprites/ui/ui_treasure_folio.png")
const HALO := preload("res://assets/sprites/ui/ui_treasure_glow.png")
const CARD_SIZE := Vector2(154, 206)
const DURATION := 1.2
const LAYER := 35
const EMBER := Color("#f5989f")
const GILT := Color("#ffda97")
const FIELD := Color("#492a39")
const OXBLOOD := Color("#8c354e")

var _uid := 0
var item_id := ""
var elapsed := 0.0
var _panel_anchor: Control
var _source := Vector2.INF
var _art: Texture2D
var _data: Dictionary


static func attach(host: Node) -> TreasureRevealCard:
	var overlay := CanvasLayer.new()
	overlay.name = "TreasureDiscovery"
	overlay.layer = LAYER
	host.add_child(overlay)
	var card := TreasureRevealCard.new()
	overlay.add_child(card)
	return card


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dismiss()


var _flight: Tween


func to_slot(at: Vector2) -> void:
	if not visible or (_flight and _flight.is_running()): return
	set_process(false)
	if AudioManager.reduce_flash:
		dismiss()
		return
	var center := card_rect().get_center()
	pivot_offset=center
	_flight=create_tween()
	_flight.set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_flight.tween_property(self,"scale",Vector2(.07,.07),.21)
	_flight.tween_property(self,"position",at-center,.21)
	_flight.chain().tween_callback(dismiss)


func reveal(item: ItemInstance, panel: Control = null, source := Vector2.INF) -> void:
	if item == null or not item.searched or item.treasure_revealed: return
	var data := ItemDB.get_item(item.def_id)
	if data.get("cat") != "loot" or (data.get("rarity") != 6 and not FirstDay.reserved(item)): return
	dismiss()
	item.treasure_revealed = true
	GameState.discover_item(item.def_id)
	_uid = item.uid
	item_id = item.def_id
	_data = data
	accessibility_name = "发现珍宝 · %s · %s · %d×%d 格" % [data.name,GameState.format_money(data.sell_value),data.w,data.h]
	_art = InventorySkin.item_preview(item_id)
	_panel_anchor = panel
	_source = source
	elapsed = 0.0
	self_modulate.a = 1.0
	show()
	set_process(true)
	queue_redraw()
	AudioManager.play_sfx("sfx_treasure", -4.0, 0.03)


func dropped(item: ItemInstance) -> void:
	if visible and item.uid==_uid: dismiss()


func dismiss_from(panel: Control) -> void:
	if _panel_anchor == panel: dismiss()


func dismiss() -> void:
	if _flight: _flight.kill()
	_flight=null
	scale=Vector2.ONE
	position=Vector2.ZERO
	pivot_offset=Vector2.ZERO
	hide()
	set_process(false)
	item_id = ""
	_art = null
	_panel_anchor = null
	_source = Vector2.INF


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		dismiss()
		return
	self_modulate.a = 1.0 - smoothstep(0.99, DURATION, elapsed)
	queue_redraw()


func card_rect() -> Rect2:
	var safe := get_viewport_rect().grow(-12)
	var region := safe
	if is_instance_valid(_panel_anchor) and _panel_anchor.is_visible_in_tree():
		var panel := _panel_anchor.get_global_rect().grow(10)
		var right := maxf(0, safe.end.x - panel.end.x)
		var left := maxf(0, panel.position.x - safe.position.x)
		if maxf(right, left) >= CARD_SIZE.x * 0.65:
			region.size.x = maxf(right, left)
			if right >= left: region.position.x = panel.end.x
		elif safe.end.y - panel.end.y >= CARD_SIZE.y * 0.65:
			region = Rect2(Vector2(safe.position.x, panel.end.y), Vector2(safe.size.x, safe.end.y - panel.end.y))
	else:
		region.position.x += safe.size.x * 0.52
		region.size.x *= 0.48
	var fit := minf(1.0, minf(region.size.x / CARD_SIZE.x, region.size.y / CARD_SIZE.y))
	var extent := (CARD_SIZE * fit).round()
	return Rect2((region.get_center() - extent * 0.5).round(), extent)


func _draw() -> void:
	if item_id.is_empty(): return
	var rect := card_rect()
	var intro := smoothstep(0.0, 0.20, elapsed)
	var leave := smoothstep(0.99, DURATION, elapsed)
	var overshoot := sin(PI * clampf((elapsed - 0.08) / 0.19, 0, 1))
	var centre := rect.get_center() + Vector2(0, 21 * (1 - intro) - 3 * overshoot - 7 * leave)
	var scale_factor := rect.size / CARD_SIZE
	var pop := Vector2(0.67 + 0.33 * intro, 0.84 + 0.16 * intro) + Vector2.ONE * (0.028 * overshoot)
	var face_scale := scale_factor * pop
	var top_left := (centre - CARD_SIZE * face_scale * 0.5).round()
	if _source.is_finite(): _draw_trail(_source, rect.get_center() - Vector2(0, 14))
	draw_set_transform(top_left, 0, face_scale)
	_draw_corona()
	draw_texture(FACE, Vector2.ZERO)
	_draw_treasure(Rect2(22, 39, 109, 91), intro)
	_draw_foil()
	_spark(Vector2(77,24), GILT)
	draw_rect(Rect2(65,24,5,1), GILT.darkened(0.25))
	draw_rect(Rect2(84,24,5,1), GILT.darkened(0.25))
	var title: String = Loc.t(_data.name)
	var title_size := 12 if InventorySkin.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= 132 else 9
	draw_string(InventorySkin.FONT, Vector2(0, 153), title, HORIZONTAL_ALIGNMENT_CENTER, CARD_SIZE.x, title_size, InventorySkin.PAPER)
	InventorySkin.draw_money(self, Vector2(21, 163), _data.sell_value, 12)
	for y in int(_data.h):
		for x in int(_data.w):
			draw_rect(Rect2(132 - (int(_data.w)-x)*4, 168 - int(_data.h)*2 + y*4, 3, 3), InventorySkin.SILVER)


	# Track this instance, not just another copy of the same collectible.
	var state := custody()
	var color := InventorySkin.SAFE if state in ["safe","freight"] else (GILT if state=="bag" else InventorySkin.SILVER)
	var plate := Rect2(68,181,18,17)
	draw_rect(plate,InventorySkin.INK)
	InventorySkin.corners(self,plate,color)
	draw_texture_rect(InventorySkin.symbol("stash" if state=="freight" else state),Rect2(70,182,14,14),false,color)
	if state=="freight":
		draw_rect(Rect2(79,192,9,7),InventorySkin.INK)
		draw_polyline(PackedVector2Array([Vector2(80,195),Vector2(82,197),Vector2(86,193)]),color,2)


func custody() -> String:
	if GameState.safe_box.get_by_uid(_uid)!=null: return "safe"
	if GameState.backpack.get_by_uid(_uid)!=null or GameState.rig_inv.get_by_uid(_uid)!=null: return "bag"
	var receipt := GameState.raid_shipment
	if int(receipt.get("uid",-1))==_uid: return "freight"
	for prior in receipt.get("earlier",[]):
		if int(prior.get("uid",-1))==_uid: return "freight"
	return "stash"


func _draw_trail(from: Vector2, to: Vector2) -> void:
	if elapsed >= 0.33: return
	var t := clampf(elapsed / 0.25, 0, 1)
	var bend := (from + to) * 0.5 + Vector2(0, -30)
	var strength := 1.0 - smoothstep(0.12, 0.33, elapsed)
	draw_texture_rect(HALO, Rect2(from - Vector2(25,25), Vector2(50,50)), false, Color(1, 0.85, 0.78, strength))
	draw_arc(from, 4 + 19 * t, 0, TAU, 16, Color(1, 0.75, 0.49, strength), 1)
	for i in 9:
		var head := maxf(0, t - i * 0.033)
		var point := from.lerp(bend, head).lerp(bend.lerp(to, head), head)
		var sz := 3 if i < 3 else 2
		draw_rect(Rect2(point.round(), Vector2(sz,sz)), Color(1, 0.70, 0.48, strength * (1 - i / 10.0)))


func _draw_corona() -> void:
	var centre := Vector2(77, 87)
	var bloom := 1.0 - smoothstep(0.12, 0.72, elapsed)
	var burst := smoothstep(0.0, 0.32, elapsed)
	var glow_size := Vector2(324, 360) * (0.94 + 0.09 * burst)
	draw_texture_rect(HALO, Rect2(centre - glow_size / 2, glow_size), false, Color(1, 0.66, 0.76, 1))
	for x: float in [8, 145]:
		draw_texture_rect(HALO, Rect2(Vector2(x, 92) - Vector2(38, 69), Vector2(76, 138)), false,
			Color(1, 0.55, 0.66, 0.46 + 0.32 * bloom))
	for i in 18:
		var angle := i * TAU / 18 + 0.065 * sin(i * 2.7) + 0.065 * elapsed
		var reach := 0.86 + 0.15 * sin(i * 2.1) + burst * 0.12
		var axis := Vector2.from_angle(angle) * Vector2(145, 168) * reach
		var root := centre + axis * 0.43
		var waist := centre + axis * 0.73
		var tip := centre + axis
		var side := axis.orthogonal().normalized() * (2.8 + 2.4 * (1 + cos(i * 4.1)))
		var tint := GILT if i % 3 == 0 else EMBER
		var vivid := Color(tint, 0.27 + 0.35 * bloom)
		var fade := Color(tint, 0.0)
		draw_polygon(PackedVector2Array([root, waist + side, tip + side * 0.12, tip - side * 0.12, waist - side]),
			PackedColorArray([fade, vivid, fade, fade, vivid]))
		var phase := fmod(elapsed * 0.73 + i * 0.618, 1.0)
		var petal := centre + Vector2.from_angle(angle) * Vector2(117, 132) * (0.84 + phase * 0.31)
		var glint := sin(PI * phase)
		if i % 3 == 1 and glint > 0.55:
			_spark(petal, Color(GILT, glint * 0.86))
		else:
			draw_rect(Rect2(petal.round(), Vector2(2,2)), Color(EMBER, glint * 0.92))


func _draw_foil() -> void:
	# A single traveling highlight crosses the engraved dial, then lights the seal.
	var t := clampf((elapsed - 0.12) / 0.63, 0, 1)
	var shine := sin(PI * t)
	var a := -PI * 0.8 + t * PI * 1.45
	if shine > 0.01:
		draw_arc(Vector2(76,86), 44, a - 0.32, a, 8, Color(GILT, shine * 0.78), 1)
		_spark(Vector2(76,86) + Vector2.from_angle(a) * 44, Color(GILT, shine))
	var rim := sin(PI * clampf(elapsed / 0.66, 0, 1))
	if rim > 0.0:
		for side: float in [5, 148]:
			var y := 31 + t * 136
			draw_line(Vector2(side, y - 7).round(), Vector2(side, y + 7).round(), Color(GILT, rim))
			_spark(Vector2(side, y), Color(EMBER, rim))
	var seal := sin(PI * clampf((elapsed - 0.55) / 0.38, 0, 1))
	if seal > 0.02:
		draw_texture_rect(HALO, Rect2(61,178,30,30), false, Color(1, 0.85, 0.8, seal))
		_spark(Vector2(75,192), Color(GILT, seal))


func _draw_object(box: Rect2) -> void:
	var tex_size := _art.get_size()
	var factor := minf(box.size.x / tex_size.x, box.size.y / tex_size.y)
	var span := (tex_size * factor).round()
	var bounds := Rect2((box.get_center() - span / 2).round(), span)
	draw_texture_rect(_art, bounds, false)
	# Sample only the illustration's opaque pixels as the narrow reflection crosses its surface.
	var sweep := (elapsed - 0.13) / 0.56
	if sweep <= 0 or sweep >= 1: return
	var front := lerpf(-9, span.x + span.y * 0.52 + 9, sweep)
	for y in range(0, int(span.y), 2):
		var strip := Rect2(floorf(front - y * 0.52), y, 7, 2).intersection(Rect2(Vector2.ZERO, span))
		if not strip.has_area(): continue
		var source := Rect2(strip.position * tex_size / span, strip.size * tex_size / span)
		draw_texture_rect_region(_art, Rect2(bounds.position + strip.position, strip.size), source,
			Color(2.5, 1.84, 1.38, 0.76))


# Each discovery moves a part of the object or a motif from its inscription.
func _draw_treasure(art: Rect2, intro: float) -> void:
	var centre := art.get_center().round()
	var sweep := clampf(elapsed / 0.86, 0, 1)
	var wave := sin(sweep * PI)
	var gold := InventorySkin.GOLD
	var silver := InventorySkin.SILVER
	var display := art
	match item_id:
		"relic_painting":
			_draw_object(art)
			var shutter := floorf(art.size.x * 0.5 * (1.0 - intro))
			if shutter > 0:
				draw_rect(Rect2(art.position, Vector2(shutter, art.size.y)), FIELD)
				draw_rect(Rect2(art.end.x - shutter, art.position.y, shutter, art.size.y), FIELD)
			InventorySkin.corners(self, art.grow(1).grow_individual(-shutter, 0, -shutter, 0), GILT)
			return
		"relic_heart_of_moon":
			var beat := sin(PI * clampf(elapsed / 0.42, 0, 1))
			display = art.grow(roundf(4 * beat))
			for i in 6:
				var normal := Vector2.from_angle(i * TAU / 6)
				var mid := centre + normal * 30
				draw_line(mid, (mid + normal.rotated(0.26) * (20 * beat)).round(), EMBER)
		"find_royal_orrery":
			for i in 2:
				var tilt := -0.35 if i == 0 else 0.40
				_draw_orbit(centre, Vector2(50, 25 + i * 3), tilt, TAU * sweep, gold.darkened(0.45))
				var planet := Vector2(cos(sweep * TAU + i * PI) * 50, sin(sweep * TAU + i * PI) * 25)
				_spark(centre + planet.rotated(tilt), EMBER if i == 0 else silver)
		"find_founder_watch":
			for i in 12:
				var direction := Vector2.UP.rotated(i * TAU / 12)
				draw_line((centre + direction * 39).round(), (centre + direction * 42).round(), gold.darkened(0.4))
		"find_rift_goblet":
			var ruby := Color("#ff6b87")
			for i in 5:
				var ray := Vector2.UP.rotated((i - 2) * 0.39)
				draw_line((centre + ray * 25).round(), (centre + ray * (25 + 20 * wave)).round(), ruby.lerp(gold, wave))
		"find_fossil_heart":
			var beat := sin(PI * clampf(elapsed / 0.32, 0, 1)) + sin(PI * clampf((elapsed - 0.34) / 0.38, 0, 1))
			display = art.grow(roundf(beat * 2))
			for i in 3:
				var direction := Vector2.DOWN.rotated(i * TAU / 3)
				var joint := centre + direction * 18
				draw_line(joint.round(), (joint + direction.rotated(0.5) * (10 * beat)).round(), EMBER)
		"find_oldmoon_astrolabe":
			var stars := [Vector2(-23, -13), Vector2(-12, -24), Vector2(4, -19), Vector2(18, -24), Vector2(25, -8)]
			for i in stars.size() - 1:
				var lit := clampf(sweep * 4 - i, 0, 1)
				if lit <= 0: break
				var start: Vector2 = centre + Vector2(stars[i]) * 1.72
				draw_line(start, start.lerp(centre + Vector2(stars[i + 1]) * 1.72, lit).round(), silver)
				_spark(start, gold)
		"find_last_chime":
			display.position.x += roundf(sin(sweep * TAU * 2) * (1 - sweep) * 2)
			for i in 2:
				var edge := 29.0 + fposmod(sweep + i * 0.5, 1.0) * 16.0
				draw_arc(centre, edge, -0.7, 0.7, 7, silver.darkened(0.25))
				draw_arc(centre, edge, PI - 0.7, PI + 0.7, 7, silver.darkened(0.25))
		"find_homeward_musicbox":
			for i in 3:
				var rise := clampf(sweep * 1.6 - i * 0.28, 0, 1)
				if rise <= 0: continue
				var note := (centre + Vector2(-34 + i * 26, -15 - rise * 23)).round()
				draw_rect(Rect2(note, Vector2(3, 2)), gold)
				draw_line(note + Vector2(2, 0), note + Vector2(2, -4), gold)
				draw_line(note + Vector2(2, -4), note + Vector2(4, -3), gold)
	_draw_object(display)
	if item_id == "find_founder_watch":
		var face := centre + Vector2(-7, 8)
		draw_line(face, (face + Vector2.UP.rotated(sweep * TAU * 0.8) * 12).round(), InventorySkin.INK, 1)
		_spark(face, gold)
	elif item_id == "find_rift_goblet":
		_spark(centre + Vector2(0, -12), EMBER.lerp(Color.WHITE, wave))
	elif item_id == "find_homeward_musicbox" and intro < 1:
		draw_rect(Rect2(art.position, Vector2(art.size.x, roundf(art.size.y * (1 - intro)))), FIELD)


func _draw_orbit(centre: Vector2, axes: Vector2, tilt: float, end: float, color: Color) -> void:
	var prev := centre + Vector2(axes.x, 0).rotated(tilt)
	for i in range(1, 25):
		var angle := end * i / 24
		var next := centre + (Vector2(cos(angle), sin(angle)) * axes).rotated(tilt)
		draw_line(prev.round(), next.round(), color)
		prev = next


func _spark(at: Vector2, color: Color) -> void:
	var p := at.round()
	draw_rect(Rect2(p - Vector2(2, 0), Vector2(5, 1)), color)
	draw_rect(Rect2(p - Vector2(0, 2), Vector2(1, 5)), color)
	draw_rect(Rect2(p, Vector2.ONE), Color(Color.WHITE, color.a))


func review(item: ItemInstance) -> void:
	if visible or not item.treasure_revealed or not item.searched: return
	_uid=item.uid
	item_id=item.def_id
	_data=ItemDB.get_item(item_id)
	_art=InventorySkin.item_preview(item_id)
	elapsed=.36
	self_modulate.a=1.0
	show()
	set_process(true)
	queue_redraw()
