class_name ItemCardStats
extends VBoxContainer

const GearUI := preload("res://scripts/ui/gear_ui.gd")
## Quick comparison, supplementary effects and merchant inspection share one instance.
enum Page { QUICK, DETAILS, SHOP, INSPECT }
const TRAITS := preload("res://scripts/ui/gear_trait_row.gd")
const SIGNS := preload("res://scripts/ui/armor_marks.gd")
const CAT_LABELS := {
	"mod":"武器配件", "material":"矿井材料",
	"weapon": "武器", "helmet": "头盔", "armor": "胸甲", "legs": "腿甲",
	"bag": "背囊", "rig": "装备袋", "pickaxe": "矿镐", "ammo": "弹药",
	"tool": "工具", "consumable": "补给", "keycard": "秘钥",
	"accessory": "奇物", "loot": "战利品", "gift": "赠礼", "furniture": "家具",
}

const Moves := preload("res://scripts/combat/move_book.gd")
const FAMILY_MARKS := {
	"sword":&"parry", "blade":&"bleed", "dagger":&"crit", "spear":&"airborne",
	"axe":&"execute", "mace":&"shatter", "flail":&"hook", "shield":&"block",
	"shortbow":&"hunt", "longbow":&"crit", "crossbow":&"pin",
	"matchlock":&"powder", "handcannon":&"blast",
}


static func category(data: Dictionary) -> String:
	if data.cat=="weapon":
		var subtype := str(data.get("subtype", ""))
		var family := Loc.t(str(WeaponsCatalog.SUBTYPE_LABELS.get(subtype, "武器")))
		var role := Loc.t(str(data.get("combat_role", "")))
		return family + (" · " + role if not role.is_empty() else "")
	if data.cat=="mod": return "配件 · " + GearCraft.SLOT_NAMES[data.slot]
	return CAT_LABELS.get(data.cat,"物品")


static func has_details(data: Dictionary) -> bool:
	return data.cat in GearCraft.ROLLABLE or (data.cat in ["bag","rig","ammo","loot","material","pickaxe","consumable","accessory","keycard","tool","gift"] and not str(data.get("desc","")).is_empty())


static func brief_description(data: Dictionary) -> String:
	var raw := str(data.get("desc", ""))
	match data.get("cat"):
		"accessory", "pickaxe", "storage": return raw.get_slice(" · ", 0)
		"keycard": return "始祖密室专用 · 开门消耗 1 枚" if data.get("id") == "key_crimson_red" else "开启普通锁门或锁箱 · 消耗 1 把"
		"tool", "consumable", "gift": return raw.get_slice("。", 0)
	return raw


func _line(words: String, tone: Color, width: int) -> void:
	var line := InventorySkin.label(self,words,tone)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing",0 if Loc.lang=="en" else 1)
	line.custom_minimum_size.x = width


func _init() -> void:
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _delta(row: Control, value: int, suffix := "", lower_better := false) -> void:
	if value != 0:
		var good := value < 0 if lower_better else value > 0
		var tint:=InventorySkin.SAFE if good else InventorySkin.DANGER
		var chip:=InventorySkin.label(row,"%+d%s" % [value,suffix],tint)
		chip.add_theme_stylebox_override("normal",InventorySkin.flat(Color(tint,.14),Color(tint,.35),2,0))


func _cycle_dps(d: Dictionary) -> int:
	var shots := maxi(1,int(d.get("pellets",1)))
	var spent := shots if d.subtype in ["shortbow","longbow","crossbow"] else 1
	var reload := float(d.get("reload_time",0.0))*spent/maxi(1,int(d.get("mag_size",1)))
	return roundi(float(d.damage)*shots/maxf(.01,float(d.cooldown)+reload))


func populate(def_id: String, inst: ItemInstance = null, show_compare: bool = true, max_w: int = 216, compact_uses := false, page := Page.SHOP) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	var d: Dictionary = ItemDB.get_item(def_id)
	if d.is_empty():
		return

	var cat: String = str(d.get("cat", ""))
	if inst != null and cat == "weapon": d = inst.combat_definition()
	var rarity: int = inst.display_grade() if inst != null else (1 if cat in GearCraft.ROLLABLE else int(d.get("rarity",1)))
	var quick := page == Page.QUICK
	var damaged: bool = d.has("cut") and inst != null and inst.durability <= 0
	if page == Page.SHOP: InventorySkin.label(self,category(d),GearUI.SOFT)
	if inst != null:
		if inst.searched and not inst.finish.is_empty():
			var pct:=ItemInstance.Finish.bonus(inst.finish)
			_line(ItemInstance.Finish.caption(def_id,inst.finish)+("  +%d%%"%pct if pct else ""),GearUI.GOLD,max_w)
			if inst.finish.mark and not quick: _line(Loc.t(ItemInstance.Finish.SIGNS[def_id][1]),GearUI.SOFT,max_w)
		var warnings := PackedStringArray()
		if inst.issued: warnings.append("配给 · 不可出售")
		if inst.starter_cover: warnings.append("新手常保")
		elif inst.insured and inst.cover_eligible(): warnings.append("赔付一次")
		if not warnings.is_empty(): _line("    ".join(warnings),GearUI.MINT,max_w)
	if page == Page.DETAILS:
		if damaged: _line("破损 · 修复后生效",GearUI.LOSS,max_w)
		elif d.has("cut"): _style_details(d,inst,false,max_w,true)
		if not damaged: _affixes(inst,rarity,false)
		if cat == "weapon": _weapon_notes(d,inst,max_w)
		_notes(def_id,d,max_w,compact_uses)
		return

	var eq: ItemInstance
	var eq_def: Dictionary = {}
	if show_compare:
		eq = GameState.equip_slots.get(GameState.slot_for_item_def(def_id))
		if eq != null and eq != inst:
			eq_def = eq.combat_definition() if cat == "weapon" else ItemDB.get_item(eq.def_id)
			if cat in ["armor","helmet","legs"] and eq.durability<=0:
				eq_def = {"armor_class":0,"hp_bonus":0}

	# 2. 按类别渲染图形化数值仪表区
	if cat == "weapon":
		var dmg: int = int(d.get("damage", 18))
		var pellets: int = maxi(1, int(d.get("pellets", 1)))
		var eff_dmg: int = dmg * pellets
		var eq_dmg: int = int(eq_def.get("damage", 0)) * maxi(1, int(eq_def.get("pellets", 1))) if not eq_def.is_empty() else -1
		var dmg_txt: String = ("%d×%d" % [dmg, pellets]) if pellets > 1 else str(dmg)
		_add_stat_bar("伤害", clampf(float(eff_dmg) / 110.0, 0.06, 1.0), dmg_txt, Color("#e87a68"), max_w, eff_dmg - eq_dmg if eq_dmg >= 0 else 0)

		var pen: int = int(d.get("pen_level", 1))
		var eq_pen: int = int(eq_def.get("pen_level", -1)) if not eq_def.is_empty() else -1
		_add_tier_pips("穿甲", pen, 6, Color("#edc78b"), pen - eq_pen if eq_pen >= 0 else 0)

		var summary := InventorySkin.row(self,5)
		summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.picture(summary,CombatMarks.texture(FAMILY_MARKS[d.subtype],true),Vector2(10,10))
		InventorySkin.label(summary,Moves.range_label(d),GearUI.MINT)
		if d.wtype == "ranged":
			InventorySkin.label(summary,Moves.ammo_label(d) + " / %d" % d.mag_size,GearUI.GOLD)
		InventorySkin.label(summary,Loc.t("体力") + Moves.stamina_text(Moves.cost(d)),InventorySkin.SILVER)
		InventorySkin.label(summary,Loc.t("声程") + str(roundi(Moves.noise_radius(d))),InventorySkin.MUTED)
		if not eq_def.is_empty() and not quick:
			var compare := InventorySkin.row(self,3)
			InventorySkin.label(compare,"DPS %d" % _cycle_dps(d),InventorySkin.PAPER)
			_delta(compare,_cycle_dps(d)-_cycle_dps(eq_def))
			InventorySkin.label(compare,"◆ %d%%" % roundi(d.crit_chance*100),InventorySkin.GOLD)
			_delta(compare,roundi((d.crit_chance-eq_def.crit_chance)*100),"%")
			if d.wtype=="ranged" and eq_def.wtype=="ranged":
				var mag := InventorySkin.row(self,3)
				InventorySkin.label(mag,"▥ %d" % d.mag_size,InventorySkin.SILVER)
				_delta(mag,d.mag_size-eq_def.mag_size)
				InventorySkin.label(mag,"↻ %.2fs" % d.reload_time,InventorySkin.SILVER)
				_delta(mag,roundi((d.reload_time-eq_def.reload_time)*1000),"ms",true)
		if quick: _line(Loc.t(d.combat_risk),GearUI.SOFT,max_w)
		else: _weapon_notes(d,inst,max_w)
	elif cat in ["helmet", "armor", "legs"]:
		var broken := inst != null and inst.durability<=0
		var ac: int = 0 if broken else int(d.get("armor_class", rarity))
		var eq_ac: int = int(eq_def.get("armor_class", -1)) if not eq_def.is_empty() else -1
		_add_tier_pips("防护", ac, 6, Color("#79b9ff"), ac - eq_ac if eq_ac >= 0 else 0)

		var max_dur: float = inst.get_max_durability() if inst != null else float(d.get("max_durability", 50.0))
		var cur_dur: float = inst.durability if (inst != null and inst.get_max_durability() > 0.0) else max_dur
		var dur_txt: String = ("%d/%d" % [roundi(cur_dur), roundi(max_dur)]) if inst != null else ("%d" % roundi(max_dur))
		_add_stat_bar("耐久", clampf(cur_dur / maxf(1.0, max_dur), 0.0, 1.0), dur_txt, GearUI.LOSS if cur_dur < 0.35*max_dur else GearUI.MINT, max_w, 0)

		if broken:
			InventorySkin.label(self, "破损 · 修复后生效", InventorySkin.DANGER)
			return
		if d.has("cut"):
			_style_details(d,inst,show_compare,max_w,not quick)
		var hp_b := int(d.get("hp_bonus",0)) + (inst.bonus("vigor") if inst!=null else 0)
		var eq_hp := int(eq_def.get("hp_bonus",0)) + (eq.bonus("vigor") if eq.durability>0 else 0) if not eq_def.is_empty() else -1
		var sub_row := InventorySkin.row(self, 8)
		sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if hp_b > 0 or eq_hp > 0:
			var hp_str: String = "生命 +%d" % hp_b
			if eq_hp >= 0 and hp_b != eq_hp:
				hp_str += (" ▲+%d" % (hp_b - eq_hp)) if hp_b > eq_hp else (" ▼%d" % (hp_b - eq_hp))
			InventorySkin.label(sub_row, hp_str, InventorySkin.SAFE if (eq_hp < 0 or hp_b >= eq_hp) else InventorySkin.DANGER)
		if float(d.get("light_bonus", 0.0)) > 0.01 or float(eq_def.get("light_bonus",0))>0.01:
			InventorySkin.label(sub_row, "矿灯 +%d%%" % int(round(float(d.get("light_bonus", 0.0)) * 100.0)), InventorySkin.GOLD)
			if not eq_def.is_empty(): _delta(sub_row,roundi((float(d.get("light_bonus",0))-float(eq_def.get("light_bonus",0)))*100),"%")
		if float(d.get("speed_bonus", 0.0)) > 0.005:
			InventorySkin.label(sub_row, "移速 +%d%%" % int(round(float(d.get("speed_bonus", 0.0)) * 100.0)), Color("#8ce6eb"))
	elif cat == "bag":
		var gc: int = int(d.get("grid_cols", 6))
		var gr: int = int(d.get("grid_rows", 5))
		var cells: int = gc * gr
		var eq_cells: int = int(eq_def.get("grid_cols", 0)) * int(eq_def.get("grid_rows", 0)) if not eq_def.is_empty() else -1
		_add_stat_bar("容量", clampf(float(cells) / 80.0, 0.1, 1.0), "%d×%d (%d格)" % [gc, gr, cells], InventorySkin.GOLD, max_w, cells - eq_cells if eq_cells >= 0 else 0)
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
		_add_stat_bar("快取", clampf(float(rcells) / 24.0, 0.1, 1.0), "%d×%d (%d格)" % [rc, rr, rcells], InventorySkin.GOLD, max_w, rcells - eq_rc if eq_rc >= 0 else 0)
		var rrow := InventorySkin.row(self, 8)
		rrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.label(rrow, "换弹 +%d%%" % int(round(float(d.get("reload_bonus", 0.0)) * 100.0)), InventorySkin.SAFE)
		if not eq_def.is_empty(): _delta(rrow,roundi((float(d.get("reload_bonus",0))-float(eq_def.get("reload_bonus",0)))*100),"%")
		InventorySkin.label(rrow, "用药 +%d%%" % int(round(float(d.get("med_speed_bonus", 0.0)) * 100.0)), Color("#8ce6eb"))
		if not eq_def.is_empty(): _delta(rrow,roundi((float(d.get("med_speed_bonus",0))-float(eq_def.get("med_speed_bonus",0)))*100),"%")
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
		if int(d.get("bonus_pen", 0)) > 0:
			InventorySkin.label(arow, Loc.t("保底穿甲 +%d") % int(d.bonus_pen), InventorySkin.SAFE)
		InventorySkin.label(arow, ("每支 %.2f kg" if d.has("family") else "每发 %.2f kg") % float(d.get("weight", 0.04)), InventorySkin.MUTED)
	elif cat == "pickaxe":
		_add_tier_pips("镐力", int(d.get("pick_power", 1)), 3, Color("#8ce6eb"), int(d.pick_power)-int(eq_def.get("pick_power",d.pick_power)))
		var interval := GameState.pick_interval(float(d.get("mine_speed",1.0)))
		var timing := InventorySkin.row(self,4)
		InventorySkin.label(timing, "基础间隔 %.2f 秒" % interval, InventorySkin.SILVER)
		if not eq_def.is_empty(): _delta(timing,roundi((interval-GameState.pick_interval(float(eq_def.get("mine_speed",1.0))))*1000),"ms",true)

	_affixes(inst,rarity,quick)
	if page==Page.INSPECT and cat in ["weapon","helmet","armor","legs","bag","rig"] and not _extract_flavor(d).is_empty():
		var fold:=InventorySkin.action(self,"来历",Callable())
		fold.toggle_mode=true
		fold.custom_minimum_size.y=16
		var lore:=InventorySkin.label(self,_extract_flavor(d),GearUI.SOFT)
		lore.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		lore.hide()
		fold.toggled.connect(func(open:bool):
			lore.visible=open
			if open: AudioManager.play_sfx("sfx_page",-11))
	elif not quick or not has_details(d):
		_notes(def_id,d,max_w,compact_uses)
	elif cat=="consumable" and d.has("heal") and d.has("use_sec"):
		var row := InventorySkin.row(self,5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		InventorySkin.picture(row,CombatMarks.texture(&"heal"),Vector2(13,13))
		InventorySkin.label(row,"+%d" % int(d.heal),GearUI.MINT)
		InventorySkin.label(row,"%.1f s" % float(d.use_sec),GearUI.SOFT)
		if d.has("cures"):
			if d.cures in InventorySkin.SYMBOLS: InventorySkin.picture(row,InventorySkin.symbol(d.cures),Vector2(12,12))
			InventorySkin.label(row,{"bleed":"止血","poison":"清毒","fracture":"正骨","all":"净化 · 回满体力"}.get(d.cures,""),GearUI.GOLD)
	elif cat=="accessory":
		_line(brief_description(d),GearUI.MINT,max_w)
	elif cat in ["consumable","tool","gift","keycard","material"]:
		_line(brief_description(d),GearUI.WHITE,max_w)
	elif cat=="loot":
		var uses := GameState.collectible_uses(def_id,true)
		if not uses.is_empty(): _line(uses.get_slice("\n",0),GearUI.MINT,max_w)


func _affixes(inst: ItemInstance, grade: int, quick: bool) -> void:
	if inst==null or inst.affixes.is_empty(): return
	if get_child_count()>0: GearUI.rule(self)
	if quick:
		TRAITS.strip(self,inst.affixes,grade)
	else:
		for affix in inst.affixes: TRAITS.add_to(self,affix,grade,true)


func _weapon_notes(d: Dictionary, inst: ItemInstance, width: int) -> void:
	var sub: String = d.subtype
	var moves := Moves.form(sub)
	var primary := Loc.t("右键蓄瞄 %.2f 秒") % Moves.sight_seconds(d) if sub == "crossbow" else Loc.t("右键") + " " + Loc.t(str(moves[3]))
	if moves[5] != "": primary += "　·　" + Loc.t("蓄力") + " " + Loc.t(str(moves[5]))
	_line(primary,GearUI.GOLD,width)
	if sub == "shield": _line(Loc.t("配对 · 仅与剑、刀、钉头锤"),GearUI.SOFT,width)
	var stats := Loc.t("暴击 %d%%　间隔 %.2fs　磨甲 %s") % [roundi(d.crit_chance * 100),d.cooldown,Moves.stamina_text(float(d.armor_dmg))]
	_line(stats,InventorySkin.PAPER,width)
	if d.wtype == "ranged":
		var reload_sec := float(d.reload_time) / maxf(0.5,GameState.get_reload_speed_mult(inst))
		_line(Loc.t("装填 %.2fs　%s") % [reload_sec,Loc.t(str(d.get("note","")))],GearUI.MINT,width)
	else:
		_line(Loc.t(str(d.get("note",""))),GearUI.MINT,width)
	var slots := GearCraft.sockets_for(d)
	var parts := PackedStringArray()
	if inst != null:
		for slot in slots:
			if inst.sockets.has(slot): parts.append(ItemDB.get_item(inst.sockets[slot].def_id).name)
	var caption := "插槽 %d/%d" % [parts.size(),slots.size()]
	if not parts.is_empty(): caption += "　" + " · ".join(parts)
	_line(caption,GearUI.SOFT,width)


func _notes(def_id: String, d: Dictionary, width: int, compact: bool) -> void:
	if d.cat in ["loot","material"]:
		var uses := GameState.collectible_uses(def_id,compact)
		if not uses.is_empty(): _line(uses,GearUI.MINT,width)
	var flavor := _extract_flavor(d)
	if not flavor.is_empty():
		if get_child_count()>0: GearUI.rule(self)
		_line(flavor,GearUI.SOFT if has_details(d) else GearUI.WHITE,width)


func _style_details(d: Dictionary, inst: ItemInstance, compare: bool, width: int, detailed: bool) -> void:
	var ribbon := InventorySkin.row(self,3)
	SIGNS.badge(ribbon,d.cut)
	InventorySkin.label(ribbon,ArmorBagsCatalog.CUT_NAMES[d.cut])
	SIGNS.badge(ribbon,d.trait)
	InventorySkin.label(ribbon,ArmorBagsCatalog.TRAITS[d.trait],SIGNS.color(d.trait))
	var now := GameState.armor_profile()
	var next := GameState.armor_profile(d.cat,d)
	var active: bool = next.crest==d.trait
	if active: InventorySkin.label(ribbon,"×%d" % next.count,InventorySkin.GOLD)
	if detailed and d.cat=="armor":
		var note := InventorySkin.label(self,ArmorBagsCatalog.TRAIT_NOTES[d.trait],InventorySkin.GOLD)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = width
		var armor_line: String = ArmorBagsCatalog.CUT_NOTES[d.cut]
		if d.cut=="heavy" and d.rarity==6: armor_line = "移速 −7% · 翻滚冷却 +12% · 减伤 10% · 击退 −67.5%"
		elif d.cut=="heavy" and d.rarity<=2: armor_line += " · " + Loc.t("负重 +2kg")
		var spec := InventorySkin.label(self,armor_line,InventorySkin.SILVER)
		spec.custom_minimum_size.x = width
		spec.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif detailed and not active:
		InventorySkin.label(self,"同纹两件 · 受击磨损 −5%",InventorySkin.MUTED)
	if detailed and active:
		InventorySkin.label(self,"受击磨损 −5%" + (" · 移速 +2%" if next.count==3 else ""),InventorySkin.SAFE)
	if not compare: return
	var old: ItemInstance = GameState.equip_slots.get(d.cat)
	if inst!=null and inst==old: return
	var losses := PackedStringArray()
	var gains := PackedStringArray()
	if now.talent!="" and now.talent!=next.talent and now.talent!=now.crest: losses.append(ArmorBagsCatalog.TRAITS[now.talent])
	if now.crest!="" and (now.crest!=next.crest or now.count>next.count):
		var remaining := "→%d" % next.count if next.crest==now.crest else ""
		losses.append("%s×%d%s" % [ArmorBagsCatalog.TRAITS[now.crest],now.count,remaining])
	var delta := roundi(100.0*(float(next.speed)-float(now.speed)))
	if inst!=null: delta += inst.bonus("stride")
	if old!=null and old.durability>0: delta -= old.bonus("stride")
	if delta!=0: (gains if delta>0 else losses).append("移速 %+d%%" % delta)
	var load_delta := roundi(float(next.carry)-float(now.carry))
	if load_delta!=0: (gains if load_delta>0 else losses).append("负重 %+dkg" % load_delta)
	for group in [gains,losses]:
		if group.is_empty(): continue
		var positive: bool = group==gains
		var parts := PackedStringArray()
		for part in group: parts.append(Loc.t(part))
		var change := InventorySkin.label(self,("▲ " if positive else "▼ ")+"  ".join(parts),InventorySkin.SAFE if positive else InventorySkin.DANGER)
		change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		change.custom_minimum_size.x = width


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


func _add_stat_bar(title: String, ratio: float, val_txt: String, col: Color, max_w: int, delta: int) -> void:
	var row := InventorySkin.row(self, 5)
	row.custom_minimum_size.x = max_w
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := InventorySkin.label(row, title, GearUI.SOFT)
	lbl.custom_minimum_size.x = 24

	var bar_host := Control.new()
	# Reserve room for translated values and comparisons before growing the bar.
	bar_host.custom_minimum_size = Vector2(24,8)
	bar_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_host.draw.connect(_draw_stat_bar.bind(bar_host, clampf(ratio, 0.0, 1.0), col))
	row.add_child(bar_host)

	InventorySkin.label(row, val_txt, InventorySkin.PAPER)
	if delta != 0:
		var d_txt: String = ("▲+%d" % delta) if delta > 0 else ("▼%d" % delta)
		InventorySkin.label(row, d_txt, InventorySkin.SAFE if delta > 0 else InventorySkin.DANGER)


func _draw_stat_bar(host: Control, r_clamped: float, col: Color) -> void:
	var bar_w := roundi(host.size.x)
	var fill := roundi(float(bar_w-2)*r_clamped)
	host.draw_rect(Rect2(0,0,bar_w,8),GearUI.INK)
	host.draw_rect(Rect2(1,1,bar_w-2,6),GearUI.SLOT)
	if fill>0:
		host.draw_rect(Rect2(1,1,fill,6),col.darkened(.3))
		host.draw_rect(Rect2(1,1,fill,4),col)
		host.draw_rect(Rect2(1,1,fill,1),col.lightened(.24))
		host.draw_rect(Rect2(fill,1,1,6),col.lightened(.55))
	for i in range(1,5):
		host.draw_rect(Rect2(roundf(bar_w*i/5.),5,1,3),GearUI.INK)


func _add_tier_pips(title: String, filled: int, total: int, col: Color, delta: int) -> void:
	var row := InventorySkin.row(self, 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := InventorySkin.label(row, title, GearUI.SOFT)
	lbl.custom_minimum_size.x = 24

	var pip_host := Control.new()
	pip_host.custom_minimum_size = Vector2(total * 6, 8)
	pip_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pip_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_host.draw.connect(_draw_tier_pips.bind(pip_host, filled, total, col))
	row.add_child(pip_host)

	InventorySkin.label(row, str(filled), InventorySkin.PAPER)
	if delta != 0:
		var d_txt: String = ("▲+%d" % delta) if delta > 0 else ("▼%d" % delta)
		InventorySkin.label(row, d_txt, InventorySkin.SAFE if delta > 0 else InventorySkin.DANGER)


func _draw_tier_pips(host: Control, filled: int, total: int, col: Color) -> void:
	for i in range(total):
		var x := roundf(host.size.x*i/total)
		var w := roundf(host.size.x*(i+1)/total)-x-1
		var color := col if i<filled else GearUI.SEAM
		host.draw_rect(Rect2(x,0,w,8),GearUI.INK)
		host.draw_rect(Rect2(x+1,1,w-2,6),color.darkened(.28))
		host.draw_rect(Rect2(x+1,1,w-2,4),color if i<filled else GearUI.SLOT)
		host.draw_rect(Rect2(x+1,1,w-2,1),color.lightened(.28) if i<filled else color)
