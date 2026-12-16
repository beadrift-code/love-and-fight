extends Node2D
## Native 640x360 Viewport Visual Audit Harness:
## Renders ALL 16 weapons/supplies (2 pages x 8), ALL 12 Armor+Helmet+Legs sets (2 pages x 6),
## AND the live InventoryModal Equipment UI paper doll!

const WEAPONS := [
	{"id": "wpn_blade_t5_crimson", "label": "刀 · 血爵佩刀"},
	{"id": "wpn_sword_t6_sovereign", "label": "剑 · 灰鸦圣剑"},
	{"id": "wpn_dag_t4_phantom", "label": "匕 · 慈悲短刃"},
	{"id": "wpn_spear_t6_longinus", "label": "枪 · 封渊长枪"},
	{"id": "wpn_axe_t4_exec", "label": "斧 · 断头台巨斧"},
	{"id": "wpn_mace_t4_inquisitor", "label": "锤 · 审判官重锤"},
	{"id": "wpn_flail_t4_hell", "label": "枷 · 炉火重连枷"},
	{"id": "wpn_shd_t6_aegis", "label": "盾 · 壁垒圣盾"},
	{"id": "wpn_sbow_t4_crimson", "label": "短弓 · 夜翼双弦"},
	{"id": "wpn_lbow_t6_starfall", "label": "长弓 · 旧月陨星"},
	{"id": "wpn_xbow_t5_phantom", "label": "弩 · 鸦羽连射弩"},
	{"id": "wpn_mlock_t6_abyss", "label": "长铳 · 教会审判"},
	{"id": "wpn_hcan_t4_mortar", "label": "短炮 · 矿道臼炮"},
	{"id": "pick_mithril", "label": "矿镐 · 秘银镐"},
	{"id": "item_torch", "label": "补给 · 火把"},
	{"id": "pot_heal", "label": "补给 · 红药"},
]

const ARMOR_SETS := [
	{"name": "01 无护甲 (Unarmored)", "arm": "", "helm": "", "legs": "", "wpn": "wpn_shortsword"},
	{"name": "02 T1 粗布棉甲 (crafts)", "arm": "arm_t1_padded", "helm": "helm_leather", "legs": "legs_t1_cloth", "wpn": "wpn_blade_t1_machete"},
	{"name": "03 T2 猎手风衣 (hunter)", "arm": "arm_hunter_coat", "helm": "helm_t2_steel", "legs": "legs_t2_scout", "wpn": "wpn_crossbow"},
	{"name": "04 T3 蛛丝软甲 (shadow)", "arm": "arm_t3_spider", "helm": "helm_t2_hood", "legs": "legs_t3_spider", "wpn": "wpn_dag_t3_fang"},
	{"name": "05 T4 审判铁甲 (guard)", "arm": "arm_inquisitor_plate", "helm": "helm_t4_inquisitor", "legs": "legs_t4_plate", "wpn": "wpn_mace_t4_inquisitor"},
	{"name": "06 T4 血爵礼装 (blood)", "arm": "arm_t4_bloodcoat", "helm": "helm_guild_vessel", "legs": "legs_guild_rose", "wpn": "wpn_blade_t5_crimson"},
	{"name": "07 T5 黑曜重铠 (obsidian)", "arm": "arm_t5_obsidian", "helm": "helm_abyss_crown", "legs": "legs_guild_dial", "wpn": "wpn_axe_t6_berserk"},
	{"name": "08 T5 秘银星纹 (astral)", "arm": "arm_t5_astral", "helm": "helm_guild_lens", "legs": "legs_t5_astral", "wpn": "wpn_spear_t6_longinus"},
	{"name": "09 T5 熔金大师 (crafts)", "arm": "arm_guild_gild", "helm": "helm_guild_kiln", "legs": "legs_guild_orbit", "wpn": "wpn_mlock_t5_dragoon"},
	{"name": "10 T6 猩红壁垒 (blood T6)", "arm": "arm_crimson_aegis", "helm": "helm_t6_crimson", "legs": "legs_t6_crimson", "wpn": "wpn_bloodsword"},
	{"name": "11 T6 封渊骑士 (holy T6)", "arm": "arm_t6_sovereign", "helm": "helm_t6_void", "legs": "legs_guild_saint", "wpn": "wpn_sword_t6_sovereign"},
	{"name": "12 T1 矿工皮甲 (explorer)", "arm": "arm_t1_leather", "helm": "helm_t1_miner", "legs": "legs_t1_leather", "wpn": "pick_iron"},
]

var _out_dir := ""
var _stage := Node2D.new()
var _ui_layer := CanvasLayer.new()


func _ready() -> void:
	_out_dir = OS.get_environment("LAF_AUDIT_DIR")
	if _out_dir.is_empty():
		_out_dir = ProjectSettings.globalize_path("res://recordings/audit")
	DirAccess.make_dir_recursive_absolute(_out_dir)

	var bg := ColorRect.new()
	bg.color = Color("#181320")
	bg.size = Vector2(640, 360)
	bg.z_index = -10
	add_child(bg)
	add_child(_stage)
	add_child(_ui_layer)

	call_deferred("_run_audit")


func _clear_stage() -> void:
	for c in _stage.get_children():
		c.queue_free()
	for c in _ui_layer.get_children():
		c.queue_free()


func _make_label(text: String, pos: Vector2, col := Color("#e8dfd8"), sz := 9) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _capture(filename: String) -> void:
	RenderingServer.force_draw(false)
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(filename)
	img.save_png(path)
	print("AUDIT SAVED: ", path)


func _render_weapons_page(start_idx: int, title: String, out_name: String) -> void:
	_clear_stage()
	GameState.equip_slots["armor"] = ItemInstance.create("arm_hunter_coat")
	GameState.equip_slots["helmet"] = ItemInstance.create("helm_leather")
	GameState.equip_slots["legs"] = ItemInstance.create("legs_t2_scout")

	_ui_layer.add_child(_make_label(title, Vector2(10, 4), Color("#ffcf86"), 10))
	var cols := 2
	var cell_w := 312.0
	var cell_h := 82.0
	for k in 8:
		var w: Dictionary = WEAPONS[start_idx + k]
		var gx := k % cols
		var gy := k / cols
		var bx := 8.0 + float(gx) * cell_w
		var by := 22.0 + float(gy) * cell_h

		var frame := ColorRect.new()
		frame.color = Color("#241d30")
		frame.position = Vector2(bx, by)
		frame.size = Vector2(cell_w - 6.0, cell_h - 4.0)
		_stage.add_child(frame)

		var gline := ColorRect.new()
		gline.color = Color("#4f3e63")
		gline.position = Vector2(bx + 6.0, by + 72.0)
		gline.size = Vector2(cell_w - 18.0, 1.0)
		_stage.add_child(gline)

		_ui_layer.add_child(_make_label(str(w["label"]), Vector2(bx + 6.0, by + 2.0), Color("#f2e6dc"), 9))

		for p_idx in 3:
			var rig := CharacterRig.new()
			rig.position = Vector2(bx + 54.0 + float(p_idx) * 94.0, by + 72.0)
			rig.scale = Vector2(0.86, 0.86)
			_stage.add_child(rig)
			rig.set_held_item(str(w["id"]))
			if p_idx == 0:
				rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
			elif p_idx == 1:
				rig._stride = 1.6
				rig.update_rig(0.016, CharacterRig.AnimState.RUN, 1, 0.0, false, false, 18.0)
			else:
				var def := ItemDB.get_item(str(w["id"]))
				var sub := str(def.get("subtype", ""))
				if sub in ["shortbow", "longbow", "crossbow", "matchlock", "handcannon"]:
					rig.set_combat_stance(0.75, false)
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, -0.18, false, false)
				elif sub == "shield":
					rig.set_combat_stance(0.0, true)
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
				elif sub == "flail":
					rig.set_combat_stance(0.5, false, -0.7, true)
					rig.trigger_swing(0, false, "")
					rig.update_rig(0.05, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
				elif str(w["id"]) in ["item_torch", "pot_heal"]:
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, -0.30, false, false)
				else:
					rig.trigger_swing(0, true, "thrust" if sub == "spear" else "")
					rig._swing = 0.55
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)

	await _capture(out_name)


func _render_armors_page(start_idx: int, title: String, out_name: String) -> void:
	_clear_stage()
	_ui_layer.add_child(_make_label(title, Vector2(10, 4), Color("#ffcf86"), 10))
	var cols := 3
	var cell_w := 208.0
	var cell_h := 164.0
	for k in 6:
		var s: Dictionary = ARMOR_SETS[start_idx + k]
		var gx := k % cols
		var gy := k / cols
		var bx := 8.0 + float(gx) * cell_w
		var by := 24.0 + float(gy) * cell_h

		var frame := ColorRect.new()
		frame.color = Color("#241d30")
		frame.position = Vector2(bx, by)
		frame.size = Vector2(cell_w - 6.0, cell_h - 6.0)
		_stage.add_child(frame)

		var gline := ColorRect.new()
		gline.color = Color("#544266")
		gline.position = Vector2(bx + 8.0, by + 144.0)
		gline.size = Vector2(cell_w - 22.0, 1.0)
		_stage.add_child(gline)

		_ui_layer.add_child(_make_label(str(s["name"]), Vector2(bx + 6.0, by + 4.0), Color("#f5e8de"), 9))

		GameState.equip_slots["armor"] = ItemInstance.create(str(s["arm"])) if not str(s["arm"]).is_empty() else null
		GameState.equip_slots["helmet"] = ItemInstance.create(str(s["helm"])) if not str(s["helm"]).is_empty() else null
		GameState.equip_slots["legs"] = ItemInstance.create(str(s["legs"])) if not str(s["legs"]).is_empty() else null

		for p_idx in 2:
			var rig := CharacterRig.new()
			rig.position = Vector2(bx + 56.0 + float(p_idx) * 86.0, by + 144.0)
			rig.scale = Vector2(1.55, 1.55)
			_stage.add_child(rig)
			rig.set_held_item(str(s["wpn"]))
			if p_idx == 0:
				rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
			else:
				rig._stride = 1.6
				rig.update_rig(0.016, CharacterRig.AnimState.RUN, 1, 0.0, false, false, 18.0)

	await _capture(out_name)


func _render_all_5_archetypes_matrix() -> void:
	_clear_stage()
	_ui_layer.add_child(_make_label("全 5 套原生 64px 护甲原型实机全检（待机 | 奔跑 | 翻滚起跳 | 翻滚抱团 | 斩击 | 弩瞄准）", Vector2(8, 3), Color("#ffcf86"), 9))
	var rows := [
		{"name": "无甲 (Bare)", "arm": "", "helm": "", "legs": "", "wpn": "wpn_shortsword"},
		{"name": "功能甲 (Utility)", "arm": "arm_t1_leather", "helm": "helm_t1_miner", "legs": "legs_t1_leather", "wpn": "pick_mithril"},
		{"name": "轻甲 (Light)", "arm": "arm_t3_spider", "helm": "helm_t2_hood", "legs": "legs_t3_spider", "wpn": "wpn_dag_t4_phantom"},
		{"name": "中甲 (Medium)", "arm": "arm_hunter_coat", "helm": "helm_leather", "legs": "legs_t2_scout", "wpn": "wpn_blade_t5_crimson"},
		{"name": "重甲 (Heavy)", "arm": "arm_t6_sovereign", "helm": "helm_t6_void", "legs": "legs_guild_saint", "wpn": "wpn_sword_t6_sovereign"},
	]
	var col_labels := ["IDLE", "RUN", "ROLL起跳", "ROLL抱团", "SLASH", "CROSSBOW"]
	for ci in col_labels.size():
		_ui_layer.add_child(_make_label(col_labels[ci], Vector2(108.0 + float(ci) * 86.0, 16.0), Color("#b9a8cc"), 8))

	for ri in rows.size():
		var r: Dictionary = rows[ri]
		var by := 27.0 + float(ri) * 66.0
		var band := ColorRect.new()
		band.color = Color("#241d30") if ri % 2 == 0 else Color("#1f182a")
		band.position = Vector2(6.0, by)
		band.size = Vector2(628.0, 63.0)
		_stage.add_child(band)

		var gline := ColorRect.new()
		gline.color = Color("#544266")
		gline.position = Vector2(90.0, by + 57.0)
		gline.size = Vector2(538.0, 1.0)
		_stage.add_child(gline)

		_ui_layer.add_child(_make_label(str(r["name"]), Vector2(10.0, by + 23.0), Color("#f5e8de"), 8))

		GameState.equip_slots["armor"] = ItemInstance.create(str(r["arm"])) if not str(r["arm"]).is_empty() else null
		GameState.equip_slots["helmet"] = ItemInstance.create(str(r["helm"])) if not str(r["helm"]).is_empty() else null
		GameState.equip_slots["legs"] = ItemInstance.create(str(r["legs"])) if not str(r["legs"]).is_empty() else null

		for ci in 6:
			var rig := CharacterRig.new()
			rig.position = Vector2(124.0 + float(ci) * 86.0, by + 57.0)
			rig.scale = Vector2(0.84, 0.84)
			_stage.add_child(rig)
			rig.set_held_item("wpn_xbow_t5_phantom" if ci == 5 else str(r["wpn"]))
			match ci:
				0:
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
				1:
					rig._stride = 1.6
					rig.update_rig(0.016, CharacterRig.AnimState.RUN, 1, 0.0, false, false, 18.0)
				2:
					rig._roll_time = 0.04
					rig.update_rig(0.016, CharacterRig.AnimState.ROLL, 1, 0.0, false, false)
				3:
					rig._roll_time = 0.14
					rig.update_rig(0.016, CharacterRig.AnimState.ROLL, 1, 0.0, false, false)
				4:
					rig.trigger_swing(0, true, "")
					rig._swing = 0.55
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
				5:
					rig.set_combat_stance(0.75, false)
					rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, -0.14, false, false)

	await _capture("audit_all_5_archetypes_roll.png")


func _render_all_42_armors() -> void:
	_clear_stage()
	_ui_layer.add_child(_make_label("全游戏 42 件胸甲实机总览（每件独立结构原型 + 独立染料材质）", Vector2(8, 3), Color("#ffcf86"), 9))
	var armor_ids: Array[String] = []
	for entry: Dictionary in ArmorBagsCatalog.LINES.data:
		if str(entry.get("slot", "")) == "armor":
			armor_ids.append(str(entry["id"]))
	var cols := 7
	var cell_w := 90.0
	var cell_h := 56.0
	for i in mini(42, armor_ids.size()):
		var aid := armor_ids[i]
		var def := ItemDB.get_item(aid)
		var gx := i % cols
		var gy := i / cols
		var bx := 6.0 + float(gx) * cell_w
		var by := 19.0 + float(gy) * cell_h
		var box := ColorRect.new()
		box.color = Color("#241d30") if (gx + gy) % 2 == 0 else Color("#1f182a")
		box.position = Vector2(bx, by)
		box.size = Vector2(cell_w - 3.0, cell_h - 3.0)
		_stage.add_child(box)
		var short_name := str(def.get("name", aid))
		if short_name.length() > 5:
			short_name = short_name.substr(0, 5)
		_ui_layer.add_child(_make_label("T%d %s" % [int(def.get("rarity", 1)), short_name], Vector2(bx + 2.0, by + 1.0), Color("#dcd2e6"), 7))
		GameState.equip_slots["armor"] = ItemInstance.create(aid)
		GameState.equip_slots["helmet"] = null
		GameState.equip_slots["legs"] = null
		var rig := CharacterRig.new()
		rig.position = Vector2(bx + 44.0, by + 51.0)
		rig.scale = Vector2(0.66, 0.66)
		_stage.add_child(rig)
		rig.set_held_item("wpn_shortsword")
		rig.update_rig(0.016, CharacterRig.AnimState.IDLE, 1, 0.0, false, false)
	await _capture("audit_all_42_armors.png")


func _run_audit() -> void:
	await _render_all_5_archetypes_matrix()
	await _render_all_42_armors()
	await _render_weapons_page(0, "近战武器全检（左:待机 IDLE | 中:奔跑 RUN | 右:挥击/格挡 ACTION）", "audit_weapons_melee.png")
	await _render_weapons_page(8, "远程与工具全检（左:待机 IDLE | 中:奔跑 RUN | 右:瞄准/使用 ACTION）", "audit_weapons_ranged_tools.png")
	await _render_armors_page(0, "护甲全检 01~06（无甲 / 粗布功能 / 猎手风衣 / 蛛丝轻甲 / 审判重甲 / 血爵中甲）", "audit_armors_page1.png")
	await _render_armors_page(6, "护甲全检 07~12（黑曜重铠 / 秘银中甲 / 熔金重铠 / 猩红重甲 / 封渊重甲 / 矿工功能甲）", "audit_armors_page2.png")

	# Live Inventory Modal with T6 Sovereign Holy Paladin armor
	_clear_stage()
	GameState.equip_slots["primary"] = ItemInstance.create("wpn_sword_t6_sovereign")
	GameState.equip_slots["secondary"] = ItemInstance.create("wpn_xbow_t5_phantom")
	GameState.equip_slots["pickaxe"] = ItemInstance.create("pick_mithril")
	GameState.equip_slots["armor"] = ItemInstance.create("arm_t6_sovereign")
	GameState.equip_slots["helmet"] = ItemInstance.create("helm_t6_void")
	GameState.equip_slots["legs"] = ItemInstance.create("legs_guild_saint")
	GameState.equip_slots["bag"] = ItemInstance.create("bag_darkmoon")
	GameState.equip_slots["rig"] = ItemInstance.create("rig_hunter")
	var modal: InventoryModal = preload("res://scripts/ui/inventory_modal.gd").new()
	add_child(modal)
	modal.open_modal(false, false)
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture("audit_inventory_ui.png")

	get_tree().quit(0)
