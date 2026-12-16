extends Node
## Exercise the same tables, item descriptions and changing controls the game uses.

const Inspection := preload("res://scripts/ui/counter_item_card.gd")
const Terrace := preload("res://scripts/ui/terrace_modal.gd")
const FinalForm := preload("res://scripts/combat/arena_final_form.gd")
const Guests := preload("res://scripts/data/counter_patrons.gd")

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("LOCALIZATION: " + message)


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset_new_game()
	var before := Loc.lang
	var caption := Button.new()
	caption.text = "回收小屋"
	caption.tooltip_text = "开始首拍"
	caption.accessibility_name = "增加一银"
	caption.accessibility_description = "选择拍品"
	add_child(caption)
	var picker := OptionButton.new()
	add_child(picker)
	picker.add_item("暗月之心")
	picker.get_popup().set_item_tooltip(0,"封渊晶核")
	var cards := ItemCardStats.new()
	add_child(cards)
	# Existing language may already be English. Allow node_added translation to run.
	await get_tree().process_frame
	for lang in ["en", "ja", "zh_tw", "zh"]:
		Loc.set_language(lang, false)
		check(caption.text == Loc.t("回收小屋"), lang + " label")
		check(picker.get_item_text(0) == Loc.t("暗月之心"), lang + " menu")
		check(picker.get_popup().get_item_tooltip(0) == Loc.t("封渊晶核"), lang + " menu tooltip")
		check(caption.tooltip_text == Loc.t("开始首拍"), lang + " tooltip")
		check(caption.accessibility_name == Loc.t("增加一%s") % Loc.t("银"), lang + " accessible bid")
		check(caption.accessibility_description == Loc.t("选择拍品"), lang + " accessible description")
		var money := GameState.format_money(185)
		for key in ["与%s立誓", "首拍请用建议价拍卖随身安全箱里的封渊晶核"]:
			var param: String = "薇薇安" if key == "与%s立誓" else money
			var src: String = key % param if "%s" in key else key
			var expected := Loc.t(key) % Loc.t(param) if "%s" in key else Loc.t(key)
			check(Loc.t(src) == expected, lang + " " + key)
		var bill := "领主，教会第 %d 天来收税。欠税会先封一处设施或仓位。\n再过五天还没补齐，庄园也可能被查封。"
		check(Loc.t(bill % 60) == Loc.t(bill) % 60, lang + " multiline date")
		var gear := "防护 %.2f · 耐久 %d/%d · %.1f/%.0f kg%s%s"
		var values := [1.0,95,100,8.0,40.0,"",""]
		check(Loc.t(gear % values) == Loc.t(gear) % values, lang + " optional fields")
		check_conversation_text(lang, money)
		check_short_labels(lang)
		check_estate_text(lang, money)
		check_journal_text(lang)
		check_supply_text(lang, money)
		if lang == "en":
			check_english(cards)
	Loc.set_language("en",false)
	caption.text = "42"
	caption.tooltip_text = ""
	Loc.set_language("zh",false)
	check(caption.text == "42" and caption.tooltip_text.is_empty(), "switch must not restore stale text")
	check_residents()
	check_conversation_history()
	check_greeting_priority()
	Loc.set_language(before,false)
	print("TEXT LOCALIZATION: %d items, %d failures" % [ItemDB.ITEMS.size(), failures])
	get_tree().quit(1 if failures else 0)


func check_short_labels(lang: String) -> void:
	# The arena uses just the move name. Reports use the full attribution.
	for spec in FinalForm.MOVES.values():
		var caption := str(spec[2])
		var move := caption.get_slice(" · ", 1)
		check(lang == "zh" or Loc._dict.has(move), lang + " missing move " + move)
		check(Loc.t(move) == Loc.t(caption).get_slice(" · ", 1), lang + " move label " + move)
	var options := {}
	for id in Terrace.Invest.RESIDENTS:
		var option := Loc.t(RomanceModal.COMPLIMENTS[id])
		check(option.ends_with("+6♥") and not options.has(option), lang + " compliment " + id)
		options[option] = true
	for spec in [
		[" · 第 %d 天苏醒", [7]], [" · 第 %d 天开拍", [3]], ["移速 +%d%%", [2]], ["移速 %+d%%", [-2]],
		["负重 %+dkg", [-4]], ["防护 %d · 耐久 %d/%d · %.1f/%.0f kg%s%s", [5,95,100,8.0,40.0,"",""]]
	]:
		var key: String = spec[0]
		check(Loc.t(key % spec[1]) == Loc.t(key) % spec[1], lang + " formatted " + key)


func check_journal_text(lang: String) -> void:
	# Use the same line breaking and pixel font as the open journal.
	var label := Label.new()
	add_child(label)
	InventorySkin.menu_caption(label)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_constant_override("line_spacing", 1)
	for key in GameState.Journal.LINES:
		for row in GameState.Journal.LINES[key]:
			var compact: bool = key in GameState.Journal.TRADERS or row[0] == "wish"
			label.size = Vector2(216, 64 if compact else 81)
			_check_journal_line(label, lang, row[2])
	label.size = Vector2(216, 81)
	for ending in GameState.Journal.ENDINGS.values():
		_check_journal_line(label, lang, ending[1])
		_check_journal_line(label, lang, ending[2])
	label.free()
	for slots in GameState.Contracts.JOBS.values():
		for jobs in slots:
			for job in jobs:
				_check_journal_glyphs(Loc.t(job[1]), lang)
	for wish in GameState.Journey.WISHES.values():
		var gift := Loc.t(ItemDB.get_item(wish[0]).name)
		_check_journal_glyphs(gift, lang)
		var width := InventorySkin.MENU_FONT.get_string_size(gift, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		check(width <= 144, lang + " journal gift button " + gift)


func _check_journal_glyphs(words: String, lang: String) -> void:
	for i in words.length():
		var code := words.unicode_at(i)
		if code > 32 and not InventorySkin.MENU_FONT.has_char(code):
			check(false, lang + " missing journal glyph " + words[i] + " in " + words)


func _check_journal_line(label: Label, lang: String, line: String) -> void:
	check(lang == "zh" or Loc._dict.has(line), lang + " missing journal line " + line)
	label.text = Loc.t(line)
	_check_journal_glyphs(label.text, lang)
	check(label.get_line_count() <= label.get_visible_line_count(), lang + " journal overflow " + label.text)


func check_estate_text(lang: String, money: String) -> void:
	var font := Inspection.FONT
	for spec in [
		["开场应付 %s · 佣金 5%% · 建议起拍 %s", [money, GameState.format_money(2456)]],
		["本场再次转卖 · 佣金 %d%% · 建议起拍 %s", [15, money]],
		["试探保留上次出价 · 追高流拍扣 %s", [money]],
		["已试探 · 追高流拍扣 %s", [money]],
	]:
		var key: String = spec[0]
		check(Loc.t(key % spec[1]) == Loc.t(key) % spec[1], lang + " auction " + key)
	for family in Inspection.SHAPES.size():
		var id: String = Inspection.SHAPES[family][0]
		var hint: String = Inspection.judge(id,[0],31).hint
		check(hint == Inspection.FIRST_HINTS[family], lang + " first clue " + id)
		check(lang == "zh" or Loc._dict.has(hint), lang + " missing whole clue " + hint)
	for row in Inspection.MARKS + [Inspection.WEAR, Inspection.OUTLINES]:
		for clue in row:
			var words := Loc.t(clue)
			var normal := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
			var px := clampi(floori(11*58/maxf(normal,1.0)),8,11)
			check(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=58, lang + " clue width " + words)
	for i in Terrace.Invest.RESIDENTS.size():
		var guest := Loc.t(ItemDB.get_girl(Terrace.Invest.RESIDENTS[i]).name)
		var toast := guest + "   ·   " + Loc.t(Terrace.Hall.WORDS[i])
		check(font.get_string_size(toast,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=348, lang + " toast " + toast)
		for words in [Terrace.LINES[i], Terrace.SECOND_LINES[i]]:
			check(font.get_string_size(Loc.t(words),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=226, lang + " terrace " + words)
	for id in Guests.SELLER_LINES:
		for cue in Guests.SELLER_LINES[id]:
			var reply := Guests.seller_line(id,cue)
			var quote := reply + "\n" + "开价 %s" % money
			check(Loc.t(quote)==Loc.t(reply)+"\n"+Loc.t("开价 %s")%money, lang + " seller " + quote)
			check(font.get_string_size(Loc.t(reply),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=175, lang + " seller width " + reply)


func check_supply_text(lang: String, money: String) -> void:
	# A sale or restock can include a price, leftovers and a shortage in the same label.
	for entry in [
		["存 %d　取 %d", [63, 33]], ["仓库 %d 件", [2]], ["已入库 %d 件", [3]],
		["已出售 %d 件 · %s", [12, money]],
		["仓库取出 %d · 商人补购 %d · 花费 %s", [1, 2, money]],
		["已入库 %d 件 · 仓库取出 %d · 商人补购 %d · 花费 %s", [3, 1, 2, money]],
	]:
		for kept in [false, true]:
			for missing in [false, true]:
				var source: String = entry[0] % entry[1]
				var expected := Loc.t(entry[0]) % entry[1]
				if kept:
					source += " · " + "随身保留 %d 件" % 23
					expected += " · " + Loc.t("随身保留 %d 件") % 23
				if missing:
					source += " · " + "仍缺 %d" % 10
					expected += " · " + Loc.t("仍缺 %d") % 10
				check(Loc.t(source) == expected, lang + " supply text " + Loc.t(source))


func check_conversation_text(lang: String, money: String) -> void:
	var quotes := '"%s"' if lang == "en" else "「%s」"
	for gid in NarrativeDB.GIRL_LINES:
		var lines: Dictionary = NarrativeDB.GIRL_LINES[gid]
		for key in lines:
			if key == "color": continue
			var variants: Array = lines[key] if lines[key] is Array else [lines[key]]
			for raw: String in variants:
				var expected := quotes % Loc.t(raw)
				check(Loc.t("「%s」" % raw) == expected, lang + " quote " + raw)
		var buff := "今晚全攻击穿甲 +1"
		if gid == "vivian": buff = "今晚深渊移速 +10%"
		if gid == "ignis": buff = "今晚挖矿提速 +25%"
		var message := "「%s」\n好感 +8 · %s" % [lines.date_memory, buff]
		var result := quotes % Loc.t(lines.date_memory) + "\n" + Loc.t("好感 +%d") % 8 + " · " + Loc.t(buff)
		check(Loc.t(message) == result, lang + " date " + Loc.t(message))
	# With an appraisal on the board, there is one line each for the guest and the price.
	var prices := ["开价 %s · 可议", "开价 %s · 只让一点", "开价 %s"]
	var board_lines := ["老宅里清出来的，您看看？", "您看还要多久？我得走了。"]
	for price in prices + ["底价 %s"]:
		board_lines.append(price % GameState.format_money(98789))
	for guest in preload("res://scripts/data/counter_patrons.gd").VISITORS:
		board_lines.append(guest[2])
		for price in prices:
			var speech: String = guest[2] + "\n" + price % money
			check(Loc.t(speech) == Loc.t(guest[2]) + "\n" + Loc.t(price) % Loc.t(money), lang + " patron " + speech)
	var fee := Loc.t("每件限鉴定一次，费用不退")
	check(AuctionModal.FONT.get_string_size(fee, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= 260, lang + " expert fee width")
	for line: String in board_lines:
		var width := AuctionModal.FONT.get_string_size(Loc.t(line), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		check(width <= 175, lang + " counter line too wide " + Loc.t(line))


func check_english(cards: ItemCardStats) -> void:
	var format := RegEx.create_from_string("%(?:%|[-+0-9.]*[sdfx])")
	var samples := []
	for key: String in Loc._dict:
		if not "%" in key or key.begins_with("^"): continue
		var args := []
		var empty := []
		for match_result in format.search_all(key):
			var spec := match_result.get_string()
			if spec == "%%": continue
			if spec.ends_with("s"):
				args.append(GameState.format_money(185))
				empty.append("")
			else:
				args.append(3)
				empty.append(3)
		if not args.is_empty():
			samples.append(key % args)
			if key.contains("%s"): samples.append(key % empty)
	samples.append_array([
		"初级  " + GameState.format_money(10),
		"成交 · 02号\n实收 " + GameState.format_money(85) + " · 已抵欠 " + GameState.format_money(5) + "　盈亏 " + GameState.format_money(-15),
		"追价流拍 · 转至待领包裹\n流拍费实扣 " + GameState.format_money(80) + " · 另欠 " + GameState.format_money(50),
		"税期 8天 · 已备足", "箱内 · 搜索完毕",
		"第 3 天 · 来客 1 / 10", "契约同伴 · 薇薇安、赛琳",
		"战备 " + GameState.format_money(100) + " 或付维护费",
		"成交  " + GameState.format_money(101) + "\n鉴定费  " + GameState.format_money(10),
		"回收小屋 · [color=#ffe3ab]封渊晶核[/color]",
	])
	for item in ItemDB.ITEMS.values():
		samples.append(item.name)
		samples.append(item.get("desc", ""))
		samples.append(cards._extract_flavor(item))
		samples.append(ItemCardStats.brief_description(item))
	for note in NarrativeDB.LORE_NOTES:
		samples.append(note.text)
	for sample: String in samples:
		var translated := Loc.t(sample)
		check(not Loc._has_cjk(translated), "English fallback " + translated)


func check_residents() -> void:
	var endings := {}
	for gid in GameState.girls_state:
		var steps := NarrativeDB.ending_steps("vow",gid)
		endings[steps[1].text] = true
		check(steps[1].text.contains(ItemDB.get_girl(gid).name), "wrong vow partner " + gid)
	check(endings.size() == 5, "distinct vow endings")
	for id in NarrativeDB.GIFT_LINES:
		var item := ItemDB.get_item(id)
		var gid := str(item.get("fav_girl",""))
		check(gid in GameState.girls_state and item.get("gift_affection",0)>0, "favorite " + id)
		check(NarrativeDB.gift_line(gid,id,true) == NarrativeDB.GIFT_LINES[id], "gift " + id)
		check(NarrativeDB.gift_line(gid,id,false) == NarrativeDB.get_girl_line(gid,"gift_normal"), "neutral " + id)
	var room := RomanceModal.new()
	add_child(room)
	GameState.girls_state.vivian.status = "settled"
	GameState.day = 2
	GameState.last_raid_report = {"day_completed":1,"loot_value":900,"finds_value":2,"extracted":true}
	check(room._greeting_line().contains(NarrativeDB.get_girl_line("vivian","daily")), "old gear is not a new haul")
	GameState.day = 3
	GameState.last_raid_report = {"day_completed":2,"extracted":false}
	check(room._greeting_line().contains(NarrativeDB.get_girl_line("vivian","injured")), "return greeting")
	check(room._greeting_line().contains(NarrativeDB.get_girl_line("vivian","daily")), "return greeting is not repeated")
	GameState.discovered_lore.note_duke_butler = true
	check(room._greeting_line().contains(NarrativeDB.NOTE_RESPONSES.vivian[1]), "note response")
	GameState.stash.add_item_auto(GameState.Finale.HEART,1)
	room.open_for_girl("vivian")
	room._set_mode(1)
	room._on_gift(GameState.Finale.HEART)
	check(GameState.count_all_owned(GameState.Finale.HEART)==1, "last heart needs confirmation")
	room._set_mode(0)
	room._set_mode(1)
	room._on_gift(GameState.Finale.HEART)
	check(GameState.count_all_owned(GameState.Finale.HEART)==1, "leaving gift tab cancels confirmation")
	room._on_gift(GameState.Finale.HEART)
	check(GameState.count_all_owned(GameState.Finale.HEART)==0, "confirmed gift")
	room.queue_free()


func check_conversation_history() -> void:
	GameState.reset_new_game()
	var room := RomanceModal.new()
	add_child(room)
	for gid in NarrativeDB.GIRL_LINES:
		room.girl_id = gid
		var resident: Dictionary = GameState.girls_state[gid]
		resident.status = "settled"
		resident.affection = 800
		var lines: Dictionary = NarrativeDB.GIRL_LINES[gid]
		for memory in NarrativeDB.BOND_LINES[gid]:
			check(room._greeting_line().contains(memory), gid + " missed milestone")
		check(room._greeting_line().contains(lines.lv4_vow), gid + " vow after milestones")
		check(NarrativeDB.next_action_line(gid, "date") == lines.date_memory, gid + " first memory")
		for key in ["date", "talk_romantic", "talk_tactics", "talk_idle", "gift_normal"]:
			var seen := {}
			var count: int = lines[key].size() + int(key == "talk_romantic")
			for i in count:
				seen[NarrativeDB.next_action_line(gid, key)] = true
			check(seen.size() == count, gid + " repeated " + key)
		check(NarrativeDB.next_action_line(gid, "date") == lines.date[0], gid + " date cycle")
	var saved := GameState.to_save_dict()
	check(GameState.load_save_dict(saved), "restore conversations")
	for gid in NarrativeDB.GIRL_LINES:
		check(NarrativeDB.next_action_line(gid, "date") == NarrativeDB.GIRL_LINES[gid].date[1], gid + " date after load")
		check(GameState.girls_state[gid].get("heard_bond", 0) == 2, gid + " milestones after load")
	room.girl_id = "vivian"
	GameState.active_partner_id = room.girl_id
	for loss in [true, false]:
		GameState.last_raid_report = {"day_completed":GameState.day, "extracted":not loss, "finds_value":450}
		GameState._advance_to_next_day()
		GameState.last_raid_report.clear()
		var reply := NarrativeDB.get_girl_line("vivian", "after_loss" if loss else "after_haul")
		check(room._greeting_line().contains(reply), "follow-up after closing report")
		check(not room._greeting_line().contains(reply), "follow-up only once")
	room.queue_free()


func check_greeting_priority() -> void:
	GameState.reset_new_game()
	var room := RomanceModal.new()
	add_child(room)
	for gid in NarrativeDB.GIRL_LINES:
		room.girl_id = gid
		var resident: Dictionary = GameState.girls_state[gid]
		var lines: Dictionary = NarrativeDB.GIRL_LINES[gid]
		resident.status = "settled"
		resident.affection = 249
		var last_daily := NarrativeDB.get_girl_line(gid, "daily")
		var last_compliment := ""
		for i in lines.talk_romantic.size() + 1:
			last_compliment = NarrativeDB.next_action_line(gid, "talk_romantic")
		resident.affection = 250
		var compliment := NarrativeDB.next_action_line(gid, "talk_romantic")
		check(compliment == lines.close_compliment and compliment != last_compliment, gid + " first close compliment")
		var daily := NarrativeDB.get_girl_line(gid, "daily")
		check(daily != last_daily and daily == NarrativeDB.get_girl_line(gid, "daily"), gid + " new daily stays for today")
		resident.home_reply_day = GameState.day
		resident.home_reply_loss = true
		GameState.discovered_lore[NarrativeDB.NOTE_RESPONSES[gid][0]] = true
		check(room._greeting_line().contains(lines.after_loss), gid + " homecoming before note")
		check(room._greeting_line().contains(NarrativeDB.NOTE_RESPONSES[gid][1]), gid + " note still queued")
		check(room._greeting_line().contains(NarrativeDB.BOND_LINES[gid][0]), gid + " bond still queued")
	room.queue_free()
