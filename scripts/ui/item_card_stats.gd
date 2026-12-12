class_name ItemCardStats
extends VBoxContainer
## 共享像素风图形化装备数值卡（用于悬浮提示框、商店详情页等）：
## - 类别与品阶胶囊标签
## - 伤害/耐久进度条 + 1~6 阶穿甲/防护色格点
## - 自动对比当前身上同部位装备（绿升 ▲ / 红降 ▼）
## - 武器专属动作简短金标 + 独立分隔的故事短句

const CAT_LABELS := {
	"mod":"武器配件",
	"weapon": "武器", "helmet": "头盔", "armor": "胸甲", "legs": "腿甲",
	"bag": "背囊", "rig": "胸带", "pickaxe": "矿镐", "ammo": "弹药",
	"tool": "工具", "consumable": "补给", "keycard": "秘钥",
	"accessory": "奇物", "loot": "战利品", "gift": "赠礼", "furniture": "家具",
}

const SUBTYPE_SKILLS := {
	"sword": "右键弹反 · 蓄力突刺 · 跳升龙",
	"blade": "右键弹反 · 蓄力居合 · 落刃居合",
	"dagger": "右键侧闪 · 背刺必暴 · 凌空连刺",
	"spear": "右键挑空 · 蓄力冲锋 · 龙骑贯刺",
	"axe": "右键破防踢 · 裂地重劈 · 陨石坠击",
	"mace": "右键铁壁 · 震地浮空 · 陨石坠击",
	"flail": "右键牵引 · 按住左键持续旋转",
	"shield": "右键盾击 · 按住左键格挡",
	"shortbow": "右键后跃射 · 蓄力三连 · 空中悬停",
	"longbow": "右键后撤贯射 · 满弦穿透",
	"crossbow": "按住右键蓄瞄 · 松开发射重矢",
	"matchlock": "右键弹射标记 · 按住左键精瞄",
	"handcannon": "右键扇射击退 · 向下射击缓降",
}


func _init() -> void:
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func populate(def_id: String, inst: ItemInstance = null, show_compare: bool = true, max_w: int = 216, compact_uses := false) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	var d: Dictionary = ItemDB.get_item(def_id)
	if d.is_empty():
		return

	var cat: String = str(d.get("cat", ""))
	if inst != null and cat == "weapon": d = inst.combat_definition()
	var rarity: int = inst.display_grade() if inst != null else (1 if cat in GearCraft.ROLLABLE else int(d.get("rarity",1)))
	var rinfo: Dictionary = ItemDB.RARITY_META.get(rarity, {"name": "寻常", "color": InventorySkin.SILVER})
	var rcol: Color = rinfo.get("color", InventorySkin.SILVER)

	# 1. 胶囊标签行（品阶 + 类别/武器子类 + 投保标记）
	var tags := InventorySkin.row(self, 3)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_pill(tags, ItemDB.grade_name(rarity,cat), rcol, Color(rcol.r * 0.22, rcol.g * 0.22, rcol.b * 0.22, 0.95))
	var sub_lbl: String = ""
	if cat == "weapon":
		var sub: String = str(d.get("subtype", ""))
		sub_lbl = str(WeaponsCatalog.SUBTYPE_LABELS.get(sub, "武器"))
	else:
		sub_lbl = str(CAT_LABELS.get(cat, "物品"))
	_add_pill(tags, sub_lbl, InventorySkin.SILVER, InventorySkin.WELL)
	if inst != null and inst.issued:
		_add_pill(tags, "配给 · 不可出售", InventorySkin.SAFE, Color(0.10, 0.24, 0.22, 0.95))
	if inst != null and inst.insured:
		_add_pill(tags, "已投保", InventorySkin.SAFE, Color(0.10, 0.24, 0.22, 0.95))

	if inst != null and not inst.affixes.is_empty():
		for affix in inst.affixes:
			preload("res://scripts/ui/gear_trait_row.gd").add_to(self,affix,rarity)
	# 获取当前已装备同部位用于绿升红降对比
	var eq_def: Dictionary = {}
	if show_compare:
		var eq: ItemInstance = GameState.equip_slots.get(GameState.slot_for_item_def(str(d.get("id", ""))))
		if eq != null and eq != inst: eq_def = eq.combat_definition() if cat == "weapon" else ItemDB.get_item(eq.def_id)

	# 2. 按类别渲染图形化数值仪表区
	var bar_w: int = maxi(58, max_w - 118)
	if cat == "weapon":
		var dmg: int = int(d.get("damage", 18))
		var grade := int(d.get("rarity",1))
		var hint := "盾牌须配刀、剑或钉锤" if d.get("subtype") == "shield" else "低一阶伤害减 15%"
		InventorySkin.label(self,"武器 %d 阶　%s" % [grade,hint],InventorySkin.GOLD)
		var pellets: int = maxi(1, int(d.get("pellets", 1)))
		var eff_dmg: int = dmg * pellets
		var eq_dmg: int = int(eq_def.get("damage", 0)) * maxi(1, int(eq_def.get("pellets", 1))) if not eq_def.is_empty() else -1
		var dmg_txt: String = ("%d×%d" % [dmg, pellets]) if pellets > 1 else str(dmg)
		_add_stat_bar("伤害", clampf(float(eff_dmg) / 110.0, 0.06, 1.0), dmg_txt, Color("#e87a68"), bar_w, eff_dmg - eq_dmg if eq_dmg >= 0 else 0)

		var pen: int = int(d.get("pen_level", 1))
		var eq_pen: int = int(eq_def.get("pen_level", -1)) if not eq_def.is_empty() else -1
		_add_tier_pips("穿甲", pen, 6, Color("#edc78b"), pen - eq_pen if eq_pen >= 0 else 0)

		var crit_pct: int = int(round(float(d.get("crit_chance", 0.12)) * 100.0))
		var cd: float = maxf(0.1, float(d.get("cooldown", 0.35)))
		var unit := "箭" if d.get("subtype") in ["shortbow","longbow"] else ("矢" if d.get("subtype") == "crossbow" else "弹")
		var second_stat: String = (unit + "%d" % int(d.get("mag_size", 0))) if int(d.get("mag_size", 0)) > 0 else ("距%.0f" % PlayerSide.Moves.reach(d))
		var meta_row := InventorySkin.row(self, 6)
		meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.label(meta_row, "暴%d%%" % crit_pct, InventorySkin.GOLD)
		InventorySkin.label(meta_row, "速%.1f" % (1.0 / cd), InventorySkin.SILVER)
		InventorySkin.label(meta_row, second_stat, InventorySkin.MUTED)

		var sub_k: String = str(d.get("subtype", ""))
		if SUBTYPE_SKILLS.has(sub_k):
			var sk_lbl := InventorySkin.label(self, "◆ " + str(SUBTYPE_SKILLS[sub_k]), Color("#f0cf88"))
			sk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sk_lbl.custom_minimum_size.x = max_w
	elif cat in ["helmet", "armor", "legs"]:
		var ac: int = int(d.get("armor_class", rarity))
		var eq_ac: int = int(eq_def.get("armor_class", -1)) if not eq_def.is_empty() else -1
		_add_tier_pips("防护", ac, 6, Color("#79b9ff"), ac - eq_ac if eq_ac >= 0 else 0)

		var max_dur: float = inst.get_max_durability() if inst != null else float(d.get("max_durability", 50.0))
		var cur_dur: float = inst.durability if (inst != null and inst.get_max_durability() > 0.0) else max_dur
		var dur_txt: String = ("%d/%d" % [roundi(cur_dur), roundi(max_dur)]) if inst != null else ("%d" % roundi(max_dur))
		_add_stat_bar("耐久", clampf(cur_dur / maxf(1.0, max_dur), 0.0, 1.0), dur_txt, InventorySkin.SAFE, bar_w, 0)

		var hp_b: int = int(d.get("hp_bonus", 0))
		var eq_hp: int = int(eq_def.get("hp_bonus", -1)) if not eq_def.is_empty() else -1
		var sub_row := InventorySkin.row(self, 8)
		sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if hp_b > 0:
			var hp_str: String = "生命 +%d" % hp_b
			if eq_hp >= 0 and hp_b != eq_hp:
				hp_str += (" ▲+%d" % (hp_b - eq_hp)) if hp_b > eq_hp else (" ▼%d" % (hp_b - eq_hp))
			InventorySkin.label(sub_row, hp_str, InventorySkin.SAFE if (eq_hp < 0 or hp_b >= eq_hp) else InventorySkin.DANGER)
		if float(d.get("light_bonus", 0.0)) > 0.01:
			InventorySkin.label(sub_row, "矿灯 +%d%%" % int(round(float(d.get("light_bonus", 0.0)) * 100.0)), InventorySkin.GOLD)
		if float(d.get("speed_bonus", 0.0)) > 0.005:
			InventorySkin.label(sub_row, "移速 +%d%%" % int(round(float(d.get("speed_bonus", 0.0)) * 100.0)), Color("#8ce6eb"))
	elif cat == "bag":
		var gc: int = int(d.get("grid_cols", 6))
		var gr: int = int(d.get("grid_rows", 5))
		var cells: int = gc * gr
		var eq_cells: int = int(eq_def.get("grid_cols", 0)) * int(eq_def.get("grid_rows", 0)) if not eq_def.is_empty() else -1
		_add_stat_bar("容量", clampf(float(cells) / 70.0, 0.1, 1.0), "%d×%d (%d格)" % [gc, gr, cells], InventorySkin.GOLD, bar_w, cells - eq_cells if eq_cells >= 0 else 0)
		var cb: float = float(d.get("carry_bonus", 0.0))
		var eq_cb: float = float(eq_def.get("carry_bonus", -1.0)) if not eq_def.is_empty() else -1.0
		var cb_txt: String = "负重上限 +%.0f kg" % cb
		if eq_cb >= 0.0 and not is_equal_approx(cb, eq_cb):
			cb_txt += ("  ▲+%.0f" % (cb - eq_cb)) if cb > eq_cb else ("  ▼%.0f" % (cb - eq_cb))
		InventorySkin.label(self, cb_txt, InventorySkin.SAFE if (eq_cb < 0.0 or cb >= eq_cb) else InventorySkin.DANGER)
	elif cat == "rig":
		var rc: int = int(d.get("grid_cols", 3))
		var rr: int = int(d.get("grid_rows", 2))
		var rcells: int = rc * rr
		var eq_rc: int = int(eq_def.get("grid_cols", 0)) * int(eq_def.get("grid_rows", 0)) if not eq_def.is_empty() else -1
		_add_stat_bar("快取", clampf(float(rcells) / 24.0, 0.1, 1.0), "%d×%d (%d格)" % [rc, rr, rcells], InventorySkin.GOLD, bar_w, rcells - eq_rc if eq_rc >= 0 else 0)
		var rrow := InventorySkin.row(self, 8)
		rrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.label(rrow, "换弹 +%d%%" % int(round(float(d.get("reload_bonus", 0.0)) * 100.0)), InventorySkin.SAFE)
		InventorySkin.label(rrow, "用药 +%d%%" % int(round(float(d.get("med_speed_bonus", 0.0)) * 100.0)), Color("#8ce6eb"))
	elif cat == "loot" and inst != null and inst.searched and not FirstDay.reserved(inst):
		var area := maxi(1,inst.get_size().x * inst.get_size().y)
		var total := inst.unit_value() * inst.count
		if total > 0:
			var unit := GameState.format_money(roundi(float(total)/area)) if total >= area else "不足" + GameState.format_money(1)
			InventorySkin.label(self,"每格估值约 " + unit,InventorySkin.GOLD)
	elif cat == "ammo":
		if d.has("family"): InventorySkin.label(self,d.family + "专用",InventorySkin.GOLD)
		_add_tier_pips("穿甲", int(d.get("pen_level", 1)), 6, Color("#edc78b"), 0)
		var arow := InventorySkin.row(self, 8)
		arow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.label(arow, "伤害 ×%.2f" % float(d.get("dmg_mult", 1.0)), InventorySkin.GOLD)
		InventorySkin.label(arow, ("每支 %.2f kg" if d.has("family") else "每发 %.2f kg") % float(d.get("weight", 0.04)), InventorySkin.MUTED)
	elif cat == "pickaxe":
		_add_tier_pips("硬度", int(d.get("mine_power", rarity)), 6, Color("#8ce6eb"), 0)
		InventorySkin.label(self, "掘进冷却 %.2fs" % float(d.get("cooldown", 0.35)), InventorySkin.SILVER)

	if cat == "weapon":
		var slots := GearCraft.sockets_for(d)
		var parts := PackedStringArray()
		if inst != null:
			for slot in slots:
				if inst.sockets.has(slot): parts.append(ItemDB.get_item(inst.sockets[slot].def_id).name)
		var caption := "插槽 %d/%d" % [parts.size(),slots.size()]
		if not parts.is_empty(): caption += "　" + " · ".join(parts)
		var strip := InventorySkin.label(self,caption,InventorySkin.SILVER)
		strip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		strip.custom_minimum_size.x = max_w
	if cat == "mod": InventorySkin.label(self,"装配部位　" + GearCraft.SLOT_NAMES[d.slot],InventorySkin.SILVER)
	if cat == "loot":
		var use_text := GameState.collectible_uses(def_id, compact_uses)
		if not use_text.is_empty():
			var uses := InventorySkin.label(self, use_text, InventorySkin.SAFE)
			uses.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			uses.custom_minimum_size.x = max_w

	# 3. 独立分隔的故事/风味短句（自动滤掉已在上方图形化展示的冗余前缀行）
	var flavor: String = _extract_flavor(d)
	if flavor != "":
		InventorySkin.rule(self)
		var fl := InventorySkin.label(self, flavor, InventorySkin.MUTED)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.custom_minimum_size.x = max_w
		fl.add_theme_constant_override("line_spacing", 1)


func _extract_flavor(d: Dictionary) -> String:
	var raw: String = str(d.get("desc", "")).strip_edges()
	if raw == "":
		return ""
	var cat: String = str(d.get("cat", ""))
	# 武器/护甲/背包的 desc 第一行是旧的数值拼接行，有换行时只保留第二行纯故事短句！
	if cat in ["weapon", "helmet", "armor", "legs", "bag"] and raw.contains("\n"):
		var parts := raw.split("\n", false)
		if parts.size() >= 2:
			return parts[parts.size() - 1].strip_edges()
	if cat == "rig" and raw.begins_with("快取 "):
		return ""
	return raw


func _add_pill(parent: Control, text: String, col: Color, bg: Color) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", InventorySkin.flat(bg, Color(col.r, col.g, col.b, 0.55), 4, 0))
	parent.add_child(p)
	InventorySkin.label(p, text, col)


func _add_stat_bar(title: String, ratio: float, val_txt: String, col: Color, bar_w: int, delta: int) -> void:
	var row := InventorySkin.row(self, 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := InventorySkin.label(row, title, InventorySkin.MUTED)
	lbl.custom_minimum_size.x = 28

	var bar_host := Control.new()
	bar_host.custom_minimum_size = Vector2(bar_w, 8)
	bar_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_host.draw.connect(_draw_stat_bar.bind(bar_host, bar_w, clampf(ratio, 0.0, 1.0), col))
	row.add_child(bar_host)

	InventorySkin.label(row, val_txt, InventorySkin.PAPER)
	if delta != 0:
		var d_txt: String = ("▲+%d" % delta) if delta > 0 else ("▼%d" % delta)
		InventorySkin.label(row, d_txt, InventorySkin.SAFE if delta > 0 else InventorySkin.DANGER)


func _draw_stat_bar(host: Control, bar_w: int, r_clamped: float, col: Color) -> void:
	host.draw_rect(Rect2(0, 1, bar_w, 6), InventorySkin.INK)
	host.draw_rect(Rect2(1, 2, maxf(0.0, float(bar_w - 2) * r_clamped), 4), col)
	host.draw_rect(Rect2(0, 1, bar_w, 6), InventorySkin.LINE, false, 1.0)


func _add_tier_pips(title: String, filled: int, total: int, col: Color, delta: int) -> void:
	var row := InventorySkin.row(self, 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := InventorySkin.label(row, title, InventorySkin.MUTED)
	lbl.custom_minimum_size.x = 28

	var pip_host := Control.new()
	pip_host.custom_minimum_size = Vector2(total * 10, 8)
	pip_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_host.draw.connect(_draw_tier_pips.bind(pip_host, filled, total, col))
	row.add_child(pip_host)

	InventorySkin.label(row, "%d阶" % filled, InventorySkin.PAPER)
	if delta != 0:
		var d_txt: String = ("▲+%d" % delta) if delta > 0 else ("▼%d" % delta)
		InventorySkin.label(row, d_txt, InventorySkin.SAFE if delta > 0 else InventorySkin.DANGER)


func _draw_tier_pips(host: Control, filled: int, total: int, col: Color) -> void:
	for i in range(total):
		var rx: float = float(i * 10)
		var is_on: bool = i < filled
		host.draw_rect(Rect2(rx, 1, 7, 6), col if is_on else InventorySkin.INK)
		host.draw_rect(Rect2(rx, 1, 7, 6), col.lightened(0.25) if is_on else InventorySkin.LINE, false, 1.0)
