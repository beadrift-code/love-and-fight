extends Node
## 全局中英双语本地化管理器（中文原文即 Key，支持实时切换与持久化，零侵入兼容全部界面）

signal language_changed(lang: String)

const SETTINGS_PATH := "user://language.cfg"
const EN_DICT_PATH := "res://assets/loc/en.json"

var lang: String = "zh"
var _en: Dictionary = {}
var _patterns: Array[Dictionary] = []
var _scan_accum: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_dict()
	_build_patterns()
	_load_saved_lang()
	var tree := get_tree()
	if tree != null:
		tree.node_added.connect(_on_node_added)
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


func _build_patterns() -> void:
	var specs := [
		["^第\\s*(\\d+)\\s*天$", "Day $1"],
		["^第\\s*(\\d+)\\s*夜$", "Night $1"],
		["^第\\s*(\\d+)\\s*日$", "Day $1"],
		["^阶段\\s*(\\d+)$", "Phase $1"],
		["^(\\d+)\\s*阶$", "Tier $1"],
		["^余\\s*(\\d+)\\s*格$", "$1 Free"],
		["^(\\d+)金(\\d+)银$", "$1g $2s"],
		["^(\\d+)金$", "$1g"],
		["^(\\d+)银$", "$1s"],
		["^已出售\\s*(\\d+)\\s*件$", "Sold $1"],
		["^已入库\\s*(\\d+)\\s*件$", "Stashed $1"],
		["^随身保留\\s*(\\d+)\\s*件$", "Kept $1"],
		["^金红/礼物已留\\s*(\\d+)\\s*件$", "$1 Rare/Gifts Kept"],
		["^救回\\s*(\\d+)\\s*件$", "Recovered $1"],
		["^最深\\s*(\\d+)\\s*m$", "Max Depth $1m"],
		["^开锁中\\s*·\\s*([0-9.]+)\\s*秒$", "Lockpicking · $1s"],
		["^([0-9.]+)\\s*秒$", "$1s"],
		["^负重\\s*([0-9.]+)\\s*/\\s*([0-9.]+)\\s*kg$", "Weight $1 / $2 kg"],
		["^舒适\\s*(\\d+)$", "Comfort $1"],
	]
	for sp in specs:
		var rx := RegEx.new()
		if rx.compile(sp[0]) == OK:
			_patterns.append({"rx": rx, "rep": sp[1]})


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


func _has_cjk(s: String) -> bool:
	for i in s.length():
		var code := s.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func t(src: String) -> String:
	if lang != "en" or src.is_empty() or not _has_cjk(src):
		return src
	if _en.has(src):
		return str(_en[src])
	var trimmed := src.strip_edges()
	if trimmed != src and _en.has(trimmed):
		return str(_en[trimmed])
	# Pattern matching for common dynamic numeric phrases
	for p in _patterns:
		var rx: RegEx = p["rx"]
		if rx.search(trimmed) != null:
			return rx.sub(trimmed, str(p["rep"]), true)
	# Line-by-line translation for multi-line strings
	if "\n" in src:
		var lines := src.split("\n")
		var out_lines := PackedStringArray()
		for ln in lines:
			out_lines.append(t(ln))
		return "\n".join(out_lines)
	# Compound delimiter translation (" · ", "  ·  ", " / ", "　", "：")
	for sep in ["   ·   ", "  ·  ", " · ", " / ", "　"]:
		if sep in src:
			var parts := src.split(sep)
			var out_p := PackedStringArray()
			var any_changed := false
			for part in parts:
				var tr_p := t(part)
				if tr_p != part:
					any_changed = true
				out_p.append(tr_p)
			if any_changed:
				var en_sep: String = "  " if sep == "　" else sep
				return en_sep.join(out_p)
	if "：" in src:
		var idx := src.find("：")
		var left := src.substr(0, idx)
		var right := src.substr(idx + 1)
		var tl := t(left)
		var tr_r := t(right)
		if tl != left or tr_r != right:
			return "%s: %s" % [tl, tr_r]
	return src


func _on_node_added(node: Node) -> void:
	if lang != "en":
		return
	if node is Control or node is AcceptDialog:
		call_deferred("_translate_node_by_id", node.get_instance_id())


func _translate_node_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if is_instance_valid(obj) and obj is Node:
		_translate_node(obj as Node)


func _process(delta: float) -> void:
	if lang != "en":
		return
	_scan_accum += delta
	if _scan_accum >= 0.22:
		_scan_accum = 0.0
		var root := get_tree().root if get_tree() != null else null
		if root != null:
			_walk_translate(root)


func apply_tree() -> void:
	var root := get_tree().root if get_tree() != null else null
	if root != null:
		_walk_translate(root)


func _walk_translate(node: Node) -> void:
	_translate_node(node)
	for child in node.get_children():
		_walk_translate(child)


func _translate_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is Label or node is Button or node is RichTextLabel:
		var cur: String = node.text
		if lang == "en":
			if _has_cjk(cur):
				node.set_meta(&"_loc_zh_text", cur)
				var tr_txt := t(cur)
				if tr_txt != cur:
					node.text = tr_txt
		else:
			if node.has_meta(&"_loc_zh_text"):
				node.text = str(node.get_meta(&"_loc_zh_text"))
				node.remove_meta(&"_loc_zh_text")
	if node is Control:
		var tip: String = node.tooltip_text
		if lang == "en":
			if _has_cjk(tip):
				node.set_meta(&"_loc_zh_tip", tip)
				var tr_tip := t(tip)
				if tr_tip != tip:
					node.tooltip_text = tr_tip
		else:
			if node.has_meta(&"_loc_zh_tip"):
				node.tooltip_text = str(node.get_meta(&"_loc_zh_tip"))
				node.remove_meta(&"_loc_zh_tip")
	if node is AcceptDialog:
		var dt: String = node.dialog_text
		if lang == "en":
			if _has_cjk(dt):
				node.set_meta(&"_loc_zh_dlg", dt)
				node.dialog_text = t(dt)
		elif node.has_meta(&"_loc_zh_dlg"):
			node.dialog_text = str(node.get_meta(&"_loc_zh_dlg"))
			node.remove_meta(&"_loc_zh_dlg")
