extends RefCounted
## The number and the seal share one timeline. The seal lives in a reserved slot.

static func reserve_stamp(slot: Control, stamp: Control, label: Label, verdict: String, max_width: int) -> void:
	# Layout happens before the global translation pass. Measure in the active language.
	label.text = Loc.t(verdict)
	for size in [24, 18, 16, 14, 12]:
		label.add_theme_font_size_override("font_size", size)
		if label.get_combined_minimum_size().x <= max_width: break
	slot.custom_minimum_size = stamp.get_combined_minimum_size()
	stamp.size = slot.custom_minimum_size
	stamp.pivot_offset = (stamp.size * Vector2(0.5, 1)).round()


static func play(owner: Node, amount: int, total: Label, stamp: Control) -> Tween:
	stamp.modulate.a = 0.0
	var reveal := owner.create_tween()
	if amount > 0:
		var count_up := func(progress: float):
			total.text = GameState.format_money(amount * floori(progress * 32) / 32)
		reveal.tween_method(count_up,0.0,1.0,0.82).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_interval(0.18)
	reveal.tween_method(_lower.bind(stamp),0.0,1.0,0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	reveal.tween_property(stamp,"scale",Vector2(1.045,0.94),0.045)
	reveal.tween_property(stamp,"scale",Vector2.ONE,0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return reveal


static func finish(amount: int, total: Label, stamp: Control) -> void:
	if amount >= 0: total.text = GameState.format_money(amount)
	_lower(1.0,stamp)


static func _lower(progress: float, stamp: Control) -> void:
	stamp.modulate.a = minf(1.0,progress * 4.0)
	stamp.position.y = roundf(lerpf(-16.0,0.0,progress))
	stamp.scale = Vector2.ONE * lerpf(1.18,1.0,progress)
