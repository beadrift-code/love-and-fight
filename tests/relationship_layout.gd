extends Node
## Exercise translated strings in the actual 640 × 360 controls.
var failures := 0
var headers := 0
var wishes := 0
var crest_pages := 0
var context := ""


func check(condition: bool, detail: String) -> void:
	if not condition:
		failures += 1
		push_error(context + " " + detail)


func settle() -> void:
	for frame in 4:
		await get_tree().process_frame


func fits(label: Label) -> void:
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	check(width <= label.size.x + 0.5, "clipped: " + label.text)
	check(label.get_global_rect().end.x <= 640, label.text)


func click_button(button: Button) -> void:
	var viewport := get_viewport()
	var center := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	viewport.push_input(motion, true)
	await get_tree().process_frame
	check(viewport.gui_get_hovered_control() == button, "mouse missed " + button.text)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)
		await get_tree().process_frame
	await settle()


func _ready() -> void:
	await settle()
	var before := Loc.lang
	var bench := WorkbenchModal.new()
	add_child(bench)
	var room := RomanceModal.new()
	add_child(room)
	for language in ["zh", "zh_tw", "en", "ja"]:
		Loc.set_language(language, false)
		GameState.reset_new_game()
		for gid: String in NarrativeDB.GIRL_LINES:
			var guest: Dictionary = GameState.girls_state[gid]
			for mode in ["visiting", "settled"]:
				guest.status = mode
				guest.lair_idx = 1 if mode == "settled" else -1
				for score in [10, 125, 375, 620, 880, 12500]:
					GameState.day = 993 if score == 12500 else 1
					guest.affection = score
					context = "%s %s %s %d" % [language, gid, mode, score]
					room.open_for_girl(gid)
					await settle()
					headers += 1
					fits(room._name_lbl)
					fits(room._tier_lbl)
					fits(room._status_lbl)
					check(room._tier_lbl.text == Loc.t(GameState.get_relationship_label(gid)), "title")
					var status := "已定居" if mode == "settled" else "来访至第 %d 天" % (GameState.day + GameState.get_days_left_in_month())
					var progress := NarrativeDB.affection_progress(gid)
					var expected := Loc.t("好感 %s  ·  %s") % [progress, Loc.t(status)]
					check(room._status_lbl.text == expected, room._status_lbl.text + " / " + expected)
					for tab in room._tabs:
						check(tab.get_global_rect().end.x <= 640, tab.text)
				room.close_modal()
			guest.affection = 880
		GameState.day = 1
		bench.open_journal()
		await settle()
		var book := bench._list_box.get_node("Journal")
		for phase in ["track", "offer", "confirm", "completed"]:
			for gid: String in NarrativeDB.GIRL_LINES:
				context = "%s %s %s" % [language, gid, phase]
				var wish: Array = GameState.Journey.WISHES[gid]
				if phase == "offer":
					GameState.stash.add_item_auto(wish[0], 1)
				if phase == "completed":
					if not GameState.finale.has("keepsakes"): GameState.finale.keepsakes = {}
					GameState.finale.keepsakes[gid] = true
				book.present(gid, false)
				await settle()
				if phase == "confirm":
					var give := book.find_child("Offer", true, false) as Button
					check(give != null, "missing gift button")
					if give == null: continue
					await click_button(give)
				wishes += 1
				var visible_area := bench._scroll.get_global_rect()
				check(book.size.x <= visible_area.size.x, "journal wider than view")
				var found_wish := false
				var found_score := false
				for label: Label in book.find_children("*", "Label", true, false):
					if label.text == Loc.t(wish[2]):
						found_wish = true
						check(label.get_visible_line_count() >= label.get_line_count(), "wish clipped")
					if label.text == Loc.t("好感 %s") % "880":
						found_score = true
				check(found_wish and found_score, "wish or affection missing")
				var expected_buttons := ["Track"] if phase == "track" else ["Offer"]
				if phase == "confirm": expected_buttons.append("Cancel")
				if phase == "completed": expected_buttons.clear()
				for key in expected_buttons:
					var action := book.find_child(key, true, false) as Button
					check(action != null, "missing " + key)
					if action == null: continue
					check(visible_area.encloses(action.get_global_rect()), key + " outside journal " + str(action.get_global_rect()) + " / " + str(visible_area))
					check(action.get_global_rect().end.x <= 640, key + " outside screen")
				if phase == "confirm":
					var cancel := book.find_child("Cancel", true, false) as Button
					if cancel == null: continue
					check(cancel.has_focus(), "cancellation should have focus")
					await click_button(cancel)
					check(book.find_child("Cancel", true, false) == null, "cancel")
					check(book.find_child("Offer", true, false).has_focus(), "restore focus")
		for completed in [false, true]:
			context = "%s crests %s" % [language, completed]
			GameState.seen_ending = completed
			book.present("vivian", true)
			crest_pages += 1
			await settle()
			check(book.size.x <= bench._scroll.size.x, "crests wider than view")
			for caption: Label in book.find_children("*", "Label", true, false):
				if caption.autowrap_mode == TextServer.AUTOWRAP_OFF:
					fits(caption)
				else:
					check(caption.get_visible_line_count() >= caption.get_line_count(), "route clipped")
		bench.close_modal()
		GameState.reset_new_game()
		GameState.restock_unload = true
		bench.open_tab(3)
		bench._stock_count.text = "存 %d　取 %d" % [63, 33] + " · " + "随身保留 %d 件" % 23 + " · " + "仍缺 %d" % 10
		bench._stock_price.show()
		InventorySkin.set_money_box(bench._stock_price, 12345)
		await settle()
		context = language + " restock"
		fits(bench._stock_count)
		check(bench._restock_button.get_global_rect().end.x <= 640, "button outside screen")
		bench.close_modal()
		for day in [15, 45, 59]:
			context = "%s freight day %d" % [language, day]
			GameState.day = day
			GameState.business.accounts = {"商人回收": 5499 if day < 59 else 5500}
			GameState.business.freight_day = day
			GameState.business.freight_credit = 2999 if day > 30 else 599
			bench.open_facility("")
			await settle()
			var seals := bench.find_child("FreightSeals", true, false) as Label
			check(seals != null, "missing freight credit")
			if seals != null:
				for caption in seals.get_parent().get_children():
					if caption is Label: fits(caption)
			check(bench._panel.get_global_rect().end.x <= 640, "ledger outside screen")
			bench.close_modal()
		for day in [91,120]:
			context = "%s ledger day %d" % [language, day]
			GameState.day=day
			GameState.business.closed_season=90
			GameState.business.profit=17237
			GameState.gold=254 if day==91 else 124595
			bench.open_facility("")
			await settle()
			var expected := EstateBusiness.current_tax_target()
			for key in ["TaxBill","TaxBalance"]:
				var amount := bench.find_child(key,true,false) as Label
				check(amount!=null,"missing "+key)
				if amount:
					fits(amount)
					check(amount.text==GameState.format_money(expected if key=="TaxBill" else absi(expected-GameState.gold)),key+" amount")
			check(bench.find_child("FreightSeals",true,false)==null,"expired freight credit")
			var meter := bench.find_child("TaxFunding",true,false) as ProgressBar
			check(meter!=null and meter.max_value==expected and meter.value==mini(expected,GameState.gold),"tax fill")
			var toggle := bench.find_child("LedgerToggle",true,false) as Button
			if toggle: await click_button(toggle)
			check(bench._list_box.size.x<=bench._scroll.size.x,"bill wider than scroll")
			var door := bench.find_child("HallLink",true,false) as Button
			check(door!=null,"missing hall entry")
			if door:
				await click_button(door)
				check(bench.terrace!=null and bench.terrace.hall.is_visible_in_tree(),"direct hall entry")
				if bench.terrace:
					bench.terrace.back()
					await settle()
					check(bench.find_child("HallLink",true,false).has_focus(),"return to hall link")
			bench.close_modal()
	Loc.set_language(before, false)
	print("RELATIONSHIP LAYOUT: %d headers, %d wishes, %d crest pages, %d failures" % [headers, wishes, crest_pages, failures])
	get_tree().quit(1 if failures else 0)
