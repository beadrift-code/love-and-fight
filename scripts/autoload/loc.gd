extends Node
## 全局多语言本地化管理器（支持 简体中文 / 繁體中文 / English / 日本語，动态模板、BBCode、全控件零闪烁实时切换）

signal language_changed(lang: String)

const SETTINGS_PATH := "user://language.cfg"
const SUPPORTED_LANGS := ["zh", "zh_tw", "en", "ja"]
const DICT_PATHS := {
	"zh_tw": "res://assets/loc/zh_tw.json",
	"en": "res://assets/loc/en.json",
	"ja": "res://assets/loc/ja.json",
}
const WINDOW_TITLES := {
	"zh": "鸦巢",
	"zh_tw": "鴉巢",
	"en": "Crow's Nest",
	"ja": "鴉の巣",
}

var lang: String = "zh"
var _dicts: Dictionary = {} # lang -> Dictionary
var _dyn_by_lang: Dictionary = {} # lang -> Array[Dictionary]
var _static_by_lang: Dictionary = {} # lang -> Array[Dictionary]
var _dict: Dictionary = {}
var _dyn_patterns: Array[Dictionary] = []
var _static_patterns: Array[Dictionary] = []
var _cache: Dictionary = {}
var _bbcode_rx: RegEx
var _cjk_span_rx: RegEx
var _price_rx := RegEx.new()
var _tracked_ids: Array[int] = []
var _tracked_set: Dictionary = {}


func _ready() -> void:
	preload("res://scripts/ui/coin_glyphs.gd").install()
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_price_rx.compile("(-?(?:\\d+[\\x{ed01}-\\x{ed03}]){1,3})$")
	_bbcode_rx = RegEx.new()
	_bbcode_rx.compile("(\\[/?[a-zA-Z0-9_=# ,.-]+\\])")
	_cjk_span_rx = RegEx.new()
	_cjk_span_rx.compile("[\\x{4E00}-\\x{9FFF}]+")
	_load_saved_lang()
	_activate_lang_data(lang)
	var tree := get_tree()
	if tree != null:
		tree.node_added.connect(_on_node_added)
		if tree.root != null:
			_register_subtree(tree.root)
		if lang != "zh":
			call_deferred("apply_tree")
	_apply_window_title()


func _ensure_lang_loaded(target: String) -> void:
	if target == "zh" or _dicts.has(target):
		return
	var path: String = str(DICT_PATHS.get(target, ""))
	var d: Dictionary = {}
	if not path.is_empty() and FileAccess.file_exists(path):
		var txt := FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			d = parsed
	_dicts[target] = d
	_dyn_by_lang[target] = _compile_dyn_patterns(d)
	_static_by_lang[target] = _compile_static_patterns(target)


func _activate_lang_data(target: String) -> void:
	_cache.clear()
	if target == "zh":
		_dict = {}
		_dyn_patterns = []
		_static_patterns = []
		return
	_ensure_lang_loaded(target)
	_dict = _dicts.get(target, {})
	_dyn_patterns = _dyn_by_lang.get(target, [])
	_static_patterns = _static_by_lang.get(target, [])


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


func _compile_dyn_patterns(d: Dictionary) -> Array[Dictionary]:
	var spec_rx := RegEx.new()
	spec_rx.compile("%(?:%|[-+0-9.]*[sdfx])")
	var compiled: Array[Dictionary] = []

	for k_var in d.keys():
		var k := str(k_var)
		if not ("%" in k):
			continue
		var v := str(d[k])
		var k_matches := spec_rx.search_all(k)
		if k_matches.is_empty():
			continue
		var cjk_cnt := _count_cjk(k)
		if cjk_cnt <= 0:
			continue

		var rx_str := "^"
		var pos := 0
		var arg_types: Array[String] = []
		var lit_len := 0
		var anchor := ""
		for m in k_matches:
			var lit := k.substr(pos, m.get_start() - pos)
			lit_len += lit.length()
			if lit.length() > anchor.length(): anchor = lit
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
				rx_str += "(.*?)"
				arg_types.append("str")
			pos = m.get_end()
		var tail := k.substr(pos)
		lit_len += tail.length()
		if tail.length() > anchor.length(): anchor = tail
		rx_str += _regex_escape(tail) + "$"

		if arg_types.is_empty():
			continue

		var v_matches := spec_rx.search_all(v)
		var out_parts: Array[String] = []
		var out_args: Array[int] = []
		var vpos := 0
		var arg_idx := 0
		for vm in v_matches:
			out_parts.append(v.substr(vpos, vm.get_start() - vpos))
			var vtok := vm.get_string()
			if vtok == "%%":
				out_args.append(-1)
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
				"anchor": anchor,
				"arg_types": arg_types,
				"out_parts": out_parts,
				"out_args": out_args,
				"score": cjk_cnt * 100 + lit_len,
			})

	compiled.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)
	return compiled


func _compile_static_patterns(target: String) -> Array[Dictionary]:
	var specs := []
	if target == "en":
		specs = [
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
	elif target == "ja":
		specs = [
			["^第\\s*(\\d+)\\s*天$", "$1日目"],
			["^第\\s*(\\d+)\\s*夜$", "第$1夜"],
			["^第\\s*(\\d+)\\s*日$", "$1日目"],
			["^阶段\\s*(\\d+)$", "フェーズ $1"],
			["^(\\d+)\\s*阶$", "Tier $1"],
			["^余\\s*(\\d+)\\s*格$", "空き $1"],
			["^(\\d+)金(\\d+)银(\\d+)铜$", "$1金 $2銀 $3銅"],
			["^(\\d+)金(\\d+)银$", "$1金 $2銀"],
			["^(\\d+)银(\\d+)铜$", "$1銀 $2銅"],
			["^(\\d+)金$", "$1金"],
			["^(\\d+)银$", "$1銀"],
			["^(\\d+)铜$", "$1銅"],
			["^([0-9.]+)\\s*秒$", "$1秒"],
			["^(\\d+)\\s*件$", "$1点"],
			["^(\\d+)\\s*格$", "$1マス"],
			["^(\\d+)\\s*层$", "第$1層"],
			["^舒适\\s*(\\d+)$", "快適 $1"],
			["^负重\\s*([0-9.]+)\\s*/\\s*([0-9.]+)\\s*kg$", "重量 $1 / $2 kg"],
		]
	elif target == "zh_tw":
		specs = [
			["^阶段\\s*(\\d+)$", "階段 $1"],
			["^(\\d+)\\s*阶$", "$1 階"],
			["^余\\s*(\\d+)\\s*格$", "餘 $1 格"],
			["^(\\d+)金(\\d+)银(\\d+)铜$", "$1金$2銀$3銅"],
			["^(\\d+)金(\\d+)银$", "$1金$2銀"],
			["^(\\d+)银(\\d+)铜$", "$1銀$2銅"],
			["^(\\d+)银$", "$1銀"],
			["^(\\d+)铜$", "$1銅"],
			["^(\\d+)\\s*层$", "$1 層"],
			["^舒适\\s*(\\d+)$", "舒適 $1"],
			["^负重\\s*([0-9.]+)\\s*/\\s*([0-9.]+)\\s*kg$", "負重 $1 / $2 kg"],
		]
	var out: Array[Dictionary] = []
	for sp in specs:
		var rx := RegEx.new()
		if rx.compile(sp[0]) == OK:
			out.append({"rx": rx, "rep": sp[1]})
	return out


func _load_saved_lang() -> void:
	var env_lang := OS.get_environment("GAME_LANG").strip_edges().to_lower()
	if env_lang in SUPPORTED_LANGS:
		lang = env_lang
		return
	if DisplayServer.get_name().contains("headless"):
		lang = "zh"
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := str(cfg.get_value("loc", "lang", "zh"))
		if saved in SUPPORTED_LANGS:
			lang = saved


func set_language(new_lang: String, persist := true) -> void:
	if new_lang not in SUPPORTED_LANGS or new_lang == lang:
		return
	lang = new_lang
	_activate_lang_data(lang)
	if persist and not DisplayServer.get_name().contains("headless"):
		var cfg := ConfigFile.new()
		cfg.set_value("loc", "lang", lang)
		cfg.save(SETTINGS_PATH)
	_apply_window_title()
	apply_tree()
	language_changed.emit(lang)


func is_english() -> bool:
	return lang == "en"


func is_cjk_trad() -> bool:
	return lang == "zh_tw"


func is_japanese() -> bool:
	return lang == "ja"


func _apply_window_title() -> void:
	if DisplayServer.get_name().contains("headless"):
		return
	DisplayServer.window_set_title(str(WINDOW_TITLES.get(lang, "鸦巢")))


func t(src: String) -> String:
	if lang == "zh" or src.is_empty() or not _has_cjk(src):
		return src
	if _dict.has(src):
		return str(_dict[src])
	if _cache.has(src):
		return str(_cache[src])
	var res := _translate_uncached(src, 0)
	if _cache.size() < 4096:
		_cache[src] = res
	return res


func _translate_uncached(src: String, depth: int) -> String:
	if src.is_empty() or not _has_cjk(src):
		return src
	if _dict.has(src):
		return str(_dict[src])
	if depth > 6:
		return src

	# Match complete captions before splitting their lines or stripping empty arguments.
	for p in _dyn_patterns:
		if not src.contains(p.anchor): continue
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

	if src.begins_with(" · "):
		return " · " + _translate_uncached(src.substr(3), depth + 1)

	var trimmed := src.strip_edges()
	if trimmed != src:
		var lead_len := src.find(trimmed)
		var lead := src.substr(0, lead_len) if lead_len > 0 else ""
		var trail := src.substr(lead_len + trimmed.length()) if lead_len >= 0 else ""
		var tr_mid := _translate_uncached(trimmed, depth + 1)
		if tr_mid != trimmed:
			return lead + tr_mid + trail

	if "\n" in src:
		var lines := src.split("\n")
		var out_lines := PackedStringArray()
		for ln in lines:
			out_lines.append(_translate_uncached(ln, depth + 1))
		return "\n".join(out_lines)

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
			if any_bb:
				return out

	for sp in _static_patterns:
		var srx: RegEx = sp["rx"]
		if srx.search(src) != null:
			return srx.sub(src, str(sp["rep"]), true)

	# Money icons are appended to captions after formatting and have no text translation.
	var price := _price_rx.search(src)
	if price != null:
		var label := src.left(price.get_start())
		var translated := _translate_uncached(label, depth + 1)
		if translated != label:
			return translated + price.get_string()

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
		["「", "」", "\"" if lang == "en" else "「", "\"" if lang == "en" else "」"],
		["【", "】", "[" if lang == "en" else "【", "]" if lang == "en" else "】"],
		["（", "）", "(" if lang == "en" else "（", ")" if lang == "en" else "）"],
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

	for sep in ["   ·   ", "  ·  ", "　·　", " · ", " | ", " / ", " — ", " - ", "　", "、", "；", "，"]:
		if sep in src:
			var parts := src.split(sep)
			# An effect, control hint or item name may itself contain the separator.
			if parts.size() > 2:
				var grouped := PackedStringArray()
				var start := 0
				while start < parts.size():
					var stop := mini(parts.size(), start + 8)
					while stop > start + 1 and not _dict.has(sep.join(parts.slice(start, stop))):
						stop -= 1
					grouped.append(sep.join(parts.slice(start, stop)))
					start = stop
				parts = grouped
			var out_p := PackedStringArray()
			var any_changed := false
			for part in parts:
				var tr_p := _translate_uncached(part, depth + 1)
				if tr_p != part:
					any_changed = true
				out_p.append(tr_p)
			if any_changed:
				var out_sep: String = sep
				if lang == "en":
					if sep == "　": out_sep = "  "
					elif sep == "、": out_sep = ", "
					elif sep == "，": out_sep = ", "
					elif sep == "；": out_sep = "; "
				elif lang == "ja":
					if sep == "，": out_sep = "、"
					elif sep == "；": out_sep = "、"
				return out_sep.join(out_p)

	if "：" in src:
		var idx := src.find("：")
		var left := src.substr(0, idx)
		var right := src.substr(idx + 1)
		var tl := _translate_uncached(left, depth + 1)
		var tr_r := _translate_uncached(right, depth + 1)
		if tl != left or tr_r != right:
			var colon := ": " if lang == "en" else "："
			return "%s%s%s" % [tl, colon, tr_r] if not tr_r.is_empty() else tl + colon.strip_edges()

	var x_idx := src.rfind(" ×")
	if x_idx > 0:
		var left := src.substr(0, x_idx)
		var tl := _translate_uncached(left, depth + 1)
		if tl != left:
			return tl + src.substr(x_idx)

	var p_open := src.rfind("（")
	if p_open > 0 and src.ends_with("）"):
		var left := src.substr(0, p_open)
		var inner := src.substr(p_open + 1, src.length() - p_open - 2)
		var tl := _translate_uncached(left, depth + 1)
		var ti := _translate_uncached(inner, depth + 1)
		if tl != left or ti != inner:
			return ("%s (%s)" if lang == "en" else "%s（%s）") % [tl, ti]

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

	var spans := _cjk_span_rx.search_all(src)
	if not spans.is_empty():
		var out_s := ""
		var pos := 0
		var any_s := false
		for sm in spans:
			out_s += src.substr(pos, sm.get_start() - pos)
			var chunk := sm.get_string()
			if _dict.has(chunk):
				out_s += str(_dict[chunk])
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
		if lang != "zh":
			call_deferred("_translate_node_by_id", node.get_instance_id())


func _translate_node_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if is_instance_valid(obj) and obj is Node:
		_translate_node(obj as Node, false)


func _process(_delta: float) -> void:
	if lang == "zh":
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
		_translate_node(obj as Node, false)
		i += 1


func apply_tree() -> void:
	var root := get_tree().root if get_tree() != null else null
	if root != null:
		_walk_translate(root, true)


func _walk_translate(node: Node, force_refresh: bool) -> void:
	if _is_translatable_node(node):
		_track_node(node)
	_translate_node(node, force_refresh)
	if force_refresh and node is CanvasItem: node.queue_redraw()
	for child in node.get_children():
		_walk_translate(child, force_refresh)


func _translate_prop(node: Node, prop: StringName, zh_meta: StringName, out_meta: StringName, lang_meta: StringName, force_refresh: bool) -> void:
	var cur := str(node.get(prop))
	var last_out := str(node.get_meta(out_meta, ""))
	if lang == "zh" or cur.is_empty() or (cur != last_out and not _has_cjk(cur)):
		if node.has_meta(zh_meta):
			if cur == last_out and not cur.is_empty():
				node.set(prop, str(node.get_meta(zh_meta)))
			node.remove_meta(zh_meta)
			node.remove_meta(out_meta)
			node.remove_meta(lang_meta)
		return
	var last_lang := str(node.get_meta(lang_meta, ""))
	if not force_refresh and cur == last_out and last_lang == lang:
		return
	var zh_src: String
	if cur == last_out and node.has_meta(zh_meta):
		zh_src = str(node.get_meta(zh_meta))
	else:
		if not _has_cjk(cur):
			return
		zh_src = cur
		node.set_meta(zh_meta, zh_src)
	var tr_val := t(zh_src)
	node.set(prop, tr_val)
	node.set_meta(out_meta, tr_val)
	node.set_meta(lang_meta, lang)


func _translate_menu_tips(menu: PopupMenu, force_refresh: bool) -> void:
	# Popup item tooltips belong to the menu, not to individual Control nodes.
	var saved: Dictionary = menu.get_meta(&"_loc_item_tips", {})
	if lang == "zh" and saved.is_empty(): return
	for index in menu.item_count:
		var current := menu.get_item_tooltip(index)
		var prior: Array = saved.get(index, [])
		if not prior.is_empty() and current == prior[1]:
			if not force_refresh and lang == prior[2]: continue
			current = prior[0]
		elif current.is_empty() or not _has_cjk(current):
			saved.erase(index)
			continue
		var localized := t(current)
		if menu.get_item_tooltip(index) != localized:
			menu.set_item_tooltip(index, localized)
		saved[index] = [current, localized, lang]
	if lang == "zh" or saved.is_empty():
		if menu.has_meta(&"_loc_item_tips"): menu.remove_meta(&"_loc_item_tips")
	else:
		menu.set_meta(&"_loc_item_tips", saved)


func _translate_node(node: Node, force_refresh := false) -> void:
	if not is_instance_valid(node):
		return

	if node is Label or node is Button or node is RichTextLabel:
		_translate_prop(node, &"text", &"_loc_zh_text", &"_loc_out_text", &"_loc_lang_text", force_refresh)

	if node is LineEdit or node is TextEdit:
		_translate_prop(node, &"placeholder_text", &"_loc_zh_ph", &"_loc_out_ph", &"_loc_lang_ph", force_refresh)

	if node is OptionButton:
		var ob := node as OptionButton
		_translate_menu_tips(ob.get_popup(), force_refresh)
		var cnt := ob.item_count
		if lang == "zh":
			if ob.has_meta(&"_loc_zh_items"):
				var zh_map: Dictionary = ob.get_meta(&"_loc_zh_items")
				for idx_var in zh_map.keys():
					var idx := int(idx_var)
					if idx < cnt: ob.set_item_text(idx, str(zh_map[idx_var]))
				ob.remove_meta(&"_loc_zh_items")
				ob.remove_meta(&"_loc_out_items")
				ob.remove_meta(&"_loc_lang_items")
		else:
			var zh_map: Dictionary = ob.get_meta(&"_loc_zh_items", {})
			var out_map: Dictionary = ob.get_meta(&"_loc_out_items", {})
			var last_l := str(ob.get_meta(&"_loc_lang_items", ""))
			for idx in cnt:
				var it := ob.get_item_text(idx)
				if not force_refresh and last_l == lang and str(out_map.get(idx, "")) == it:
					continue
				var src_it := str(zh_map[idx]) if (zh_map.has(idx) and str(out_map.get(idx, "")) == it) else it
				if not _has_cjk(src_it):
					continue
				zh_map[idx] = src_it
				var tr_it := t(src_it)
				ob.set_item_text(idx, tr_it)
				out_map[idx] = tr_it
			if not zh_map.is_empty():
				ob.set_meta(&"_loc_zh_items", zh_map)
				ob.set_meta(&"_loc_out_items", out_map)
				ob.set_meta(&"_loc_lang_items", lang)

	if node is PopupMenu:
		var pm := node as PopupMenu
		_translate_menu_tips(pm, force_refresh)
		var cnt := pm.item_count
		if lang == "zh":
			if pm.has_meta(&"_loc_zh_items"):
				var zh_map: Dictionary = pm.get_meta(&"_loc_zh_items")
				for idx_var in zh_map.keys():
					var idx := int(idx_var)
					if idx < cnt: pm.set_item_text(idx, str(zh_map[idx_var]))
				pm.remove_meta(&"_loc_zh_items")
				pm.remove_meta(&"_loc_out_items")
				pm.remove_meta(&"_loc_lang_items")
		else:
			var zh_map: Dictionary = pm.get_meta(&"_loc_zh_items", {})
			var out_map: Dictionary = pm.get_meta(&"_loc_out_items", {})
			var last_l := str(pm.get_meta(&"_loc_lang_items", ""))
			for idx in cnt:
				var it := pm.get_item_text(idx)
				if not force_refresh and last_l == lang and str(out_map.get(idx, "")) == it:
					continue
				var src_it := str(zh_map[idx]) if (zh_map.has(idx) and str(out_map.get(idx, "")) == it) else it
				if not _has_cjk(src_it):
					continue
				zh_map[idx] = src_it
				var tr_it := t(src_it)
				pm.set_item_text(idx, tr_it)
				out_map[idx] = tr_it
			if not zh_map.is_empty():
				pm.set_meta(&"_loc_zh_items", zh_map)
				pm.set_meta(&"_loc_out_items", out_map)
				pm.set_meta(&"_loc_lang_items", lang)

	if node is MenuButton:
		var popup := (node as MenuButton).get_popup()
		if popup != null:
			_translate_node(popup, force_refresh)

	if node is TabBar:
		var tb := node as TabBar
		var cnt := tb.tab_count
		if lang == "zh":
			if tb.has_meta(&"_loc_zh_tabs"):
				var zh_map: Dictionary = tb.get_meta(&"_loc_zh_tabs")
				for idx_var in zh_map.keys():
					var idx := int(idx_var)
					if idx < cnt: tb.set_tab_title(idx, str(zh_map[idx_var]))
				tb.remove_meta(&"_loc_zh_tabs")
				tb.remove_meta(&"_loc_out_tabs")
				tb.remove_meta(&"_loc_lang_tabs")
		else:
			var zh_map: Dictionary = tb.get_meta(&"_loc_zh_tabs", {})
			var out_map: Dictionary = tb.get_meta(&"_loc_out_tabs", {})
			var last_l := str(tb.get_meta(&"_loc_lang_tabs", ""))
			for idx in cnt:
				var tt := tb.get_tab_title(idx)
				if not force_refresh and last_l == lang and str(out_map.get(idx, "")) == tt:
					continue
				var src_tt := str(zh_map[idx]) if (zh_map.has(idx) and str(out_map.get(idx, "")) == tt) else tt
				if not _has_cjk(src_tt):
					continue
				zh_map[idx] = src_tt
				var tr_tt := t(src_tt)
				tb.set_tab_title(idx, tr_tt)
				out_map[idx] = tr_tt
			if not zh_map.is_empty():
				tb.set_meta(&"_loc_zh_tabs", zh_map)
				tb.set_meta(&"_loc_out_tabs", out_map)
				tb.set_meta(&"_loc_lang_tabs", lang)

	if node is TabContainer:
		var tc := node as TabContainer
		var cnt := tc.get_tab_count()
		if lang == "zh":
			if tc.has_meta(&"_loc_zh_tabs"):
				var zh_map: Dictionary = tc.get_meta(&"_loc_zh_tabs")
				for idx_var in zh_map.keys():
					var idx := int(idx_var)
					if idx < cnt: tc.set_tab_title(idx, str(zh_map[idx_var]))
				tc.remove_meta(&"_loc_zh_tabs")
				tc.remove_meta(&"_loc_out_tabs")
				tc.remove_meta(&"_loc_lang_tabs")
		else:
			var zh_map: Dictionary = tc.get_meta(&"_loc_zh_tabs", {})
			var out_map: Dictionary = tc.get_meta(&"_loc_out_tabs", {})
			var last_l := str(tc.get_meta(&"_loc_lang_tabs", ""))
			for idx in cnt:
				var tt := tc.get_tab_title(idx)
				if not force_refresh and last_l == lang and str(out_map.get(idx, "")) == tt:
					continue
				var src_tt := str(zh_map[idx]) if (zh_map.has(idx) and str(out_map.get(idx, "")) == tt) else tt
				if not _has_cjk(src_tt):
					continue
				zh_map[idx] = src_tt
				var tr_tt := t(src_tt)
				tc.set_tab_title(idx, tr_tt)
				out_map[idx] = tr_tt
			if not zh_map.is_empty():
				tc.set_meta(&"_loc_zh_tabs", zh_map)
				tc.set_meta(&"_loc_out_tabs", out_map)
				tc.set_meta(&"_loc_lang_tabs", lang)

	if node is Control:
		if not node.accessibility_name.is_empty() or node.has_meta(&"_loc_zh_an"):
			_translate_prop(node, &"accessibility_name", &"_loc_zh_an", &"_loc_out_an", &"_loc_lang_an", force_refresh)
		if not node.accessibility_description.is_empty() or node.has_meta(&"_loc_zh_ad"):
			_translate_prop(node, &"accessibility_description", &"_loc_zh_ad", &"_loc_out_ad", &"_loc_lang_ad", force_refresh)
		_translate_prop(node, &"tooltip_text", &"_loc_zh_tip", &"_loc_out_tip", &"_loc_lang_tip", force_refresh)

	if node is AcceptDialog:
		_translate_prop(node, &"dialog_text", &"_loc_zh_dlg", &"_loc_out_dlg", &"_loc_lang_dlg", force_refresh)

	if node is Window and node != get_tree().root:
		_translate_prop(node, &"title", &"_loc_zh_title", &"_loc_out_title", &"_loc_lang_title", force_refresh)
