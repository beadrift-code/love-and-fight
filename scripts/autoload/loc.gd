extends Node
## 全局中英双语本地化管理器（中文原文即 Key，支持全动态模板、BBCode、全控件类型与零闪烁实时切换）

signal language_changed(lang: String)

const SETTINGS_PATH := "user://language.cfg"
const EN_DICT_PATH := "res://assets/loc/en.json"

var lang: String = "zh"
var _en: Dictionary = {}
var _cache: Dictionary = {}
var _dyn_patterns: Array[Dictionary] = []
var _static_patterns: Array[Dictionary] = []
var _bbcode_rx: RegEx
var _cjk_span_rx: RegEx
var _tracked_ids: Array[int] = []
var _tracked_set: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_bbcode_rx = RegEx.new()
	_bbcode_rx.compile("(\\[/?[a-zA-Z0-9_=# ,.-]+\\])")
	_cjk_span_rx = RegEx.new()
	_cjk_span_rx.compile("[\\x{4E00}-\\x{9FFF}]+")
	_load_dict()
	_build_patterns()
	_load_saved_lang()
	var tree := get_tree()
	if tree != null:
		tree.node_added.connect(_on_node_added)
		if tree.root != null:
			_register_subtree(tree.root)
		if lang == "en":
			call_deferred("apply_tree")
	_apply_window_title()


func _load_dict() -> void:
	if not FileAccess.file_exists(EN_DICT_PATH):
		return
	var txt := FileAccess.get_file_as_string(EN_DICT_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		_en = parsed


func _count_cjk(s: String) -> int:
	var n := 0
	for i in s.length():
		var code := s.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			n += 1
	return n


func _has_cjk(s: String) -> bool:
	for i in s.length():
		var code := s.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func _regex_escape(s: String) -> String:
	var out := ""
	var specials := ".^$*+?()[]{}\\|"
	for i in s.length():
		var ch := s.substr(i, 1)
		if ch in specials:
			out += "\\" + ch
		else:
			out += ch
	return out


func _build_patterns() -> void:
	# 1. Auto-compile every % format template in en.json into a dynamic regex matcher
	var spec_rx := RegEx.new()
	spec_rx.compile("%(?:%|[-+0-9.]*[sdfx])")
	var compiled: Array[Dictionary] = []

	for k_var in _en.keys():
		var k := str(k_var)
		if not ("%" in k):
			continue
		var v := str(_en[k])
		var k_matches := spec_rx.search_all(k)
		if k_matches.is_empty():
			continue
		var cjk_cnt := _count_cjk(k)
		if cjk_cnt <= 0:
			continue

		# Build regex from source template k
		var rx_str := "^"
		var pos := 0
		var arg_types: Array[String] = []
		var lit_len := 0
		for m in k_matches:
			var lit := k.substr(pos, m.get_start() - pos)
			lit_len += lit.length()
			rx_str += _regex_escape(lit)
			var tok := m.get_string()
			if tok == "%%":
				rx_str += "%"
			elif tok.ends_with("d") or tok.ends_with("x"):
				rx_str += "([-+]?\\d+)"
				arg_types.append("num")
			elif tok.ends_with("f"):
				rx_str += "([-+]?\\d+(?:\\.\\d+)?)"
				arg_types.append("num")
			else:
				# %s
				var is_last_and_end := (m.get_end() == k.length())
				rx_str += "(.+)" if is_last_and_end else "(.+?)"
				arg_types.append("str")
			pos = m.get_end()
		var tail := k.substr(pos)
		lit_len += tail.length()
		rx_str += _regex_escape(tail) + "$"

		if arg_types.is_empty():
			continue

		# Parse target template v into literal chunks + argument indices
		var v_matches := spec_rx.search_all(v)
		var out_parts: Array[String] = []
		var out_args: Array[int] = []
		var vpos := 0
		var arg_idx := 0
		for vm in v_matches:
			out_parts.append(v.substr(vpos, vm.get_start() - vpos))
			var vtok := vm.get_string()
			if vtok == "%%":
				out_args.append(-1) # literal %
			else:
				out_args.append(arg_idx)
				arg_idx += 1
			vpos = vm.get_end()
		out_parts.append(v.substr(vpos))

		if arg_idx != arg_types.size():
			continue

		var rx := RegEx.new()
		if rx.compile(rx_str) == OK:
			compiled.append({
				"rx": rx,
				"arg_types": arg_types,
				"out_parts": out_parts,
				"out_args": out_args,
				"score": cjk_cnt * 100 + lit_len,
			})

	compiled.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)
	_dyn_patterns = compiled

	# 2. Extra handy fallback patterns for dynamic UI strings
	var specs := [
		["^第\\s*(\\d+)\\s*天$", "Day $1"],
		["^第\\s*(\\d+)\\s*夜$", "Night $1"],
		["^第\\s*(\\d+)\\s*日$", "Day $1"],
		["^阶段\\s*(\\d+)$", "Phase $1"],
		["^(\\d+)\\s*阶$", "Tier $1"],
		["^余\\s*(\\d+)\\s*格$", "$1 Free"],
		["^(\\d+)金(\\d+)银(\\d+)铜$", "$1g $2s $3c"],
		["^(\\d+)金(\\d+)银$", "$1g $2s"],
		["^(\\d+)银(\\d+)铜$", "$1s $2c"],
		["^(\\d+)金$", "$1g"],
		["^(\\d+)银$", "$1s"],
		["^(\\d+)铜$", "$1c"],
		["^([0-9.]+)\\s*秒$", "$1s"],
		["^(\\d+)\\s*件$", "$1"],
		["^(\\d+)\\s*格$", "$1 slots"],
		["^(\\d+)\\s*层$", "Depth $1"],
		["^舒适\\s*(\\d+)$", "Comfort $1"],
		["^负重\\s*([0-9.]+)\\s*/\\s*([0-9.]+)\\s*kg$", "Weight $1 / $2 kg"],
	]
	for sp in specs:
		var rx := RegEx.new()
		if rx.compile(sp[0]) == OK:
			_static_patterns.append({"rx": rx, "rep": sp[1]})


func _load_saved_lang() -> void:
	var env_lang := OS.get_environment("GAME_LANG").strip_edges().to_lower()
	if env_lang in ["zh", "en"]:
		lang = env_lang
		return
	if DisplayServer.get_name().contains("headless"):
		lang = "zh"
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := str(cfg.get_value("loc", "lang", "zh"))
		if saved in ["zh", "en"]:
			lang = saved


func set_language(new_lang: String, persist := true) -> void:
	if new_lang not in ["zh", "en"] or new_lang == lang:
		return
	lang = new_lang
	_cache.clear()
	if persist and not DisplayServer.get_name().contains("headless"):
		var cfg := ConfigFile.new()
		cfg.set_value("loc", "lang", lang)
		cfg.save(SETTINGS_PATH)
	_apply_window_title()
	apply_tree()
	language_changed.emit(lang)


func is_english() -> bool:
	return lang == "en"


func _apply_window_title() -> void:
	if DisplayServer.get_name().contains("headless"):
		return
	DisplayServer.window_set_title("Crow's Nest" if lang == "en" else "鸦巢")


func t(src: String) -> String:
	if lang != "en" or src.is_empty() or not _has_cjk(src):
		return src
	if _en.has(src):
		return str(_en[src])
	if _cache.has(src):
		return str(_cache[src])
	var res := _translate_uncached(src, 0)
	if _cache.size() < 4096:
		_cache[src] = res
	return res


func _translate_uncached(src: String, depth: int) -> String:
	if src.is_empty() or not _has_cjk(src):
		return src
	if _en.has(src):
		return str(_en[src])
	if depth > 6:
		return src

	# Preserve leading/trailing spaces
	var trimmed := src.strip_edges()
	if trimmed != src:
		var lead_len := src.find(trimmed)
		var lead := src.substr(0, lead_len) if lead_len > 0 else ""
		var trail := src.substr(lead_len + trimmed.length()) if lead_len >= 0 else ""
		var tr_mid := _translate_uncached(trimmed, depth + 1)
		if tr_mid != trimmed:
			return lead + tr_mid + trail

	# 1. Multi-line strings: translate line by line
	if "\n" in src:
		var lines := src.split("\n")
		var out_lines := PackedStringArray()
		for ln in lines:
			out_lines.append(_translate_uncached(ln, depth + 1))
		return "\n".join(out_lines)

	# 2. BBCode tags: translate segments outside [...] tags
	if "[" in src and "]" in src:
		var bb_matches := _bbcode_rx.search_all(src)
		if not bb_matches.is_empty():
			var out := ""
			var pos := 0
			var any_bb := false
			for bm in bb_matches:
				var seg := src.substr(pos, bm.get_start() - pos)
				if not seg.is_empty():
					var ts := _translate_uncached(seg, depth + 1)
					if ts != seg:
						any_bb = true
					out += ts
				out += bm.get_string()
				pos = bm.get_end()
			var rem := src.substr(pos)
			if not rem.is_empty():
				var tr_rem := _translate_uncached(rem, depth + 1)
				if tr_rem != rem:
					any_bb = true
				out += tr_rem
			if any_bb and not _has_cjk(out):
				return out

	# 3. Dynamic % template patterns compiled from en.json
	for p in _dyn_patterns:
		var rx: RegEx = p["rx"]
		var m := rx.search(src)
		if m != null:
			var arg_types: Array = p["arg_types"]
			var out_parts: Array = p["out_parts"]
			var out_args: Array = p["out_args"]
			var built := str(out_parts[0])
			for i in out_args.size():
				var aidx: int = out_args[i]
				if aidx == -1:
					built += "%"
				else:
					var cap := m.get_string(aidx + 1)
					if str(arg_types[aidx]) == "str":
						cap = _translate_uncached(cap, depth + 1)
					built += cap
				built += str(out_parts[i + 1])
			return built

	# 4. Static regex patterns
	for sp in _static_patterns:
		var srx: RegEx = sp["rx"]
		if srx.search(src) != null:
			return srx.sub(src, str(sp["rep"]), true)

	# 5. Strip decorative prefixes/suffixes (icons, arrows, brackets)
	var prefixes := ["✓ ", "○ ", "✗ ", "✦ ", "● ", "◆ ", "▪ ", "• ", "▸ ", "◂ ", "→ ", "← ", "▲ ", "▼ ", "★ ", "☆ "]
	for pre in prefixes:
		if src.begins_with(pre):
			var rest := src.substr(pre.length())
			var tr_r := _translate_uncached(rest, depth + 1)
			if tr_r != rest:
				return pre + tr_r

	var suffixes := [" ▸", " ◂", " ✓", " →", " ←", "…", "..."]
	for suf in suffixes:
		if src.ends_with(suf):
			var base := src.substr(0, src.length() - suf.length())
			var tr_b := _translate_uncached(base, depth + 1)
			if tr_b != base:
				return tr_b + suf

	var wrappers := [
		["「", "」", "\"", "\""],
		["【", "】", "[", "]"],
		["（", "）", "(", ")"],
		["[ ", " ]", "[ ", " ]"],
		["[", "]", "[", "]"],
		["(", ")", "(", ")"],
	]
	for w in wrappers:
		var l_w: String = w[0]
		var r_w: String = w[1]
		if src.begins_with(l_w) and src.ends_with(r_w) and src.length() > l_w.length() + r_w.length():
			var inner := src.substr(l_w.length(), src.length() - l_w.length() - r_w.length())
			var tr_i := _translate_uncached(inner, depth + 1)
			if tr_i != inner:
				return str(w[2]) + tr_i + str(w[3])

	# 6. Compound delimiters
	for sep in ["   ·   ", "  ·  ", " · ", " | ", " / ", " — ", " - ", "　", "；", "，"]:
		if sep in src:
			var parts := src.split(sep)
			var out_p := PackedStringArray()
			var any_changed := false
			for part in parts:
				var tr_p := _translate_uncached(part, depth + 1)
				if tr_p != part:
					any_changed = true
				out_p.append(tr_p)
			if any_changed:
				var en_sep: String = sep
				if sep == "　":
					en_sep = "  "
				elif sep == "，":
					en_sep = ", "
				elif sep == "；":
					en_sep = "; "
				return en_sep.join(out_p)

	# 7. Colon key: value split
	if "：" in src:
		var idx := src.find("：")
		var left := src.substr(0, idx)
		var right := src.substr(idx + 1)
		var tl := _translate_uncached(left, depth + 1)
		var tr_r := _translate_uncached(right, depth + 1)
		if tl != left or tr_r != right:
			return "%s: %s" % [tl, tr_r] if not tr_r.is_empty() else tl + ":"

	# 8. Trailing quantity/stat suffix (e.g. "铁矿 ×3", "生命 +10")
	var x_idx := src.rfind(" ×")
	if x_idx > 0:
		var left := src.substr(0, x_idx)
		var tl := _translate_uncached(left, depth + 1)
		if tl != left:
			return tl + src.substr(x_idx)

	# 9. Trailing parenthetical "(...)" or "（...）"
	var p_open := src.rfind("（")
	if p_open > 0 and src.ends_with("）"):
		var left := src.substr(0, p_open)
		var inner := src.substr(p_open + 1, src.length() - p_open - 2)
		var tl := _translate_uncached(left, depth + 1)
		var ti := _translate_uncached(inner, depth + 1)
		if tl != left or ti != inner:
			return "%s (%s)" % [tl, ti]

	# 10. Space-separated mixed tokens (e.g. "[E] 交谈", "HP 100/100 护甲 20")
	if " " in src:
		var toks := src.split(" ")
		if toks.size() >= 2:
			var out_t := PackedStringArray()
			var any_t := false
			for tk in toks:
				var tr_tk := _translate_uncached(tk, depth + 1)
				if tr_tk != tk:
					any_t = true
				out_t.append(tr_tk)
			if any_t:
				return " ".join(out_t)

	# 11. Last-resort CJK span lookup inside mixed ASCII/symbol strings
	var spans := _cjk_span_rx.search_all(src)
	if not spans.is_empty():
		var out_s := ""
		var pos := 0
		var any_s := false
		for sm in spans:
			out_s += src.substr(pos, sm.get_start() - pos)
			var chunk := sm.get_string()
			if _en.has(chunk):
				out_s += str(_en[chunk])
				any_s = true
			else:
				out_s += chunk
			pos = sm.get_end()
		out_s += src.substr(pos)
		if any_s:
			return out_s

	return src


func _is_translatable_node(node: Node) -> bool:
	return (
		node is Control
		or node is PopupMenu
		or node is AcceptDialog
		or node is Window
	)


func _track_node(node: Node) -> void:
	var id := node.get_instance_id()
	if not _tracked_set.has(id):
		_tracked_set[id] = true
		_tracked_ids.append(id)


func _register_subtree(node: Node) -> void:
	if _is_translatable_node(node):
		_track_node(node)
	for child in node.get_children():
		_register_subtree(child)


func _on_node_added(node: Node) -> void:
	if _is_translatable_node(node):
		_track_node(node)
		if lang == "en":
			call_deferred("_translate_node_by_id", node.get_instance_id())


func _translate_node_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if is_instance_valid(obj) and obj is Node:
		_translate_node(obj as Node)


func _process(_delta: float) -> void:
	if lang != "en":
		return
	var i := 0
	while i < _tracked_ids.size():
		var id := _tracked_ids[i]
		var obj := instance_from_id(id)
		if not is_instance_valid(obj) or not (obj is Node):
			_tracked_set.erase(id)
			_tracked_ids[i] = _tracked_ids[_tracked_ids.size() - 1]
			_tracked_ids.pop_back()
			continue
		_translate_node(obj as Node)
		i += 1


func apply_tree() -> void:
	var root := get_tree().root if get_tree() != null else null
	if root != null:
		_walk_translate(root)


func _walk_translate(node: Node) -> void:
	if _is_translatable_node(node):
		_track_node(node)
	_translate_node(node)
	for child in node.get_children():
		_walk_translate(child)


func _translate_node(node: Node) -> void:
	if not is_instance_valid(node):
		return

	if node is Label or node is Button or node is RichTextLabel:
		var cur: String = node.text
		if lang == "en":
			if not cur.is_empty() and cur != str(node.get_meta(&"_loc_last_en", "")) and _has_cjk(cur):
				node.set_meta(&"_loc_zh_text", cur)
				var tr_txt := t(cur)
				if tr_txt != cur:
					node.text = tr_txt
					node.set_meta(&"_loc_last_en", tr_txt)
		else:
			if node.has_meta(&"_loc_zh_text"):
				node.text = str(node.get_meta(&"_loc_zh_text"))
				node.remove_meta(&"_loc_zh_text")
				node.remove_meta(&"_loc_last_en")

	if node is LineEdit or node is TextEdit:
		var ph: String = node.placeholder_text
		if lang == "en":
			if not ph.is_empty() and _has_cjk(ph):
				node.set_meta(&"_loc_zh_ph", ph)
				var tr_ph := t(ph)
				if tr_ph != ph:
					node.placeholder_text = tr_ph
		elif node.has_meta(&"_loc_zh_ph"):
			node.placeholder_text = str(node.get_meta(&"_loc_zh_ph"))
			node.remove_meta(&"_loc_zh_ph")

	if node is OptionButton:
		var ob := node as OptionButton
		var cnt := ob.item_count
		if lang == "en":
			var zh_map: Dictionary = ob.get_meta(&"_loc_zh_items", {})
			for idx in cnt:
				var it := ob.get_item_text(idx)
				if _has_cjk(it):
					zh_map[idx] = it
					var tr_it := t(it)
					if tr_it != it:
						ob.set_item_text(idx, tr_it)
			if not zh_map.is_empty():
				ob.set_meta(&"_loc_zh_items", zh_map)
		elif ob.has_meta(&"_loc_zh_items"):
			var zh_map: Dictionary = ob.get_meta(&"_loc_zh_items")
			for idx_var in zh_map.keys():
				var idx := int(idx_var)
				if idx < cnt:
					ob.set_item_text(idx, str(zh_map[idx_var]))
			ob.remove_meta(&"_loc_zh_items")

	if node is PopupMenu:
		var pm := node as PopupMenu
		var cnt := pm.item_count
		if lang == "en":
			var zh_map: Dictionary = pm.get_meta(&"_loc_zh_items", {})
			for idx in cnt:
				var it := pm.get_item_text(idx)
				if _has_cjk(it):
					zh_map[idx] = it
					var tr_it := t(it)
					if tr_it != it:
						pm.set_item_text(idx, tr_it)
			if not zh_map.is_empty():
				pm.set_meta(&"_loc_zh_items", zh_map)
		elif pm.has_meta(&"_loc_zh_items"):
			var zh_map: Dictionary = pm.get_meta(&"_loc_zh_items")
			for idx_var in zh_map.keys():
				var idx := int(idx_var)
				if idx < cnt:
					pm.set_item_text(idx, str(zh_map[idx_var]))
			pm.remove_meta(&"_loc_zh_items")

	if node is MenuButton:
		var popup := (node as MenuButton).get_popup()
		if popup != null:
			_translate_node(popup)

	if node is TabBar:
		var tb := node as TabBar
		var cnt := tb.tab_count
		if lang == "en":
			var zh_map: Dictionary = tb.get_meta(&"_loc_zh_tabs", {})
			for idx in cnt:
				var tt := tb.get_tab_title(idx)
				if _has_cjk(tt):
					zh_map[idx] = tt
					var tr_tt := t(tt)
					if tr_tt != tt:
						tb.set_tab_title(idx, tr_tt)
			if not zh_map.is_empty():
				tb.set_meta(&"_loc_zh_tabs", zh_map)
		elif tb.has_meta(&"_loc_zh_tabs"):
			var zh_map: Dictionary = tb.get_meta(&"_loc_zh_tabs")
			for idx_var in zh_map.keys():
				var idx := int(idx_var)
				if idx < cnt:
					tb.set_tab_title(idx, str(zh_map[idx_var]))
			tb.remove_meta(&"_loc_zh_tabs")

	if node is TabContainer:
		var tc := node as TabContainer
		var cnt := tc.get_tab_count()
		if lang == "en":
			var zh_map: Dictionary = tc.get_meta(&"_loc_zh_tabs", {})
			for idx in cnt:
				var tt := tc.get_tab_title(idx)
				if _has_cjk(tt):
					zh_map[idx] = tt
					var tr_tt := t(tt)
					if tr_tt != tt:
						tc.set_tab_title(idx, tr_tt)
			if not zh_map.is_empty():
				tc.set_meta(&"_loc_zh_tabs", zh_map)
		elif tc.has_meta(&"_loc_zh_tabs"):
			var zh_map: Dictionary = tc.get_meta(&"_loc_zh_tabs")
			for idx_var in zh_map.keys():
				var idx := int(idx_var)
				if idx < cnt:
					tc.set_tab_title(idx, str(zh_map[idx_var]))
			tc.remove_meta(&"_loc_zh_tabs")

	if node is Control:
		var tip: String = node.tooltip_text
		if lang == "en":
			if not tip.is_empty() and _has_cjk(tip):
				node.set_meta(&"_loc_zh_tip", tip)
				var tr_tip := t(tip)
				if tr_tip != tip:
					node.tooltip_text = tr_tip
		elif node.has_meta(&"_loc_zh_tip"):
			node.tooltip_text = str(node.get_meta(&"_loc_zh_tip"))
			node.remove_meta(&"_loc_zh_tip")

	if node is AcceptDialog:
		var dt: String = node.dialog_text
		if lang == "en":
			if not dt.is_empty() and _has_cjk(dt):
				node.set_meta(&"_loc_zh_dlg", dt)
				node.dialog_text = t(dt)
		elif node.has_meta(&"_loc_zh_dlg"):
			node.dialog_text = str(node.get_meta(&"_loc_zh_dlg"))
			node.remove_meta(&"_loc_zh_dlg")

	if node is Window and node != get_tree().root:
		var wt: String = node.title
		if lang == "en":
			if not wt.is_empty() and _has_cjk(wt):
				node.set_meta(&"_loc_zh_title", wt)
				node.title = t(wt)
		elif node.has_meta(&"_loc_zh_title"):
			node.title = str(node.get_meta(&"_loc_zh_title"))
			node.remove_meta(&"_loc_zh_title")
