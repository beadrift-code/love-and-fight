extends Node
## 全局状态机：10天月历、金币、装备栏、塔科夫三维网格(背包/安全箱/主宅仓库)、窝点装修评分、怪物娘好感与搜打撤结算

signal state_changed
signal gold_changed(new_gold: int)
signal furniture_changed
signal romance_changed(girl_id: String)

var day: int = 1
var gold: int = 380

var equipped_weapon: String = "wpn_shortsword"
var equipped_pickaxe: String = "pick_copper"
var equipped_armor: String = "arm_hunter_coat"

var hp: int = 125
var feather_buff_time: float = 0.0

var backpack: GridInventory = GridInventory.new(6, 5)
var safe_box: GridInventory = GridInventory.new(2, 2)
var stash: GridInventory = GridInventory.new(10, 8)

# 玩家已购买待摆放的家具库存: furn_id -> count
var furniture_bag: Dictionary = {}

# 地表房间与怪物窝点列表
# 瓦片坐标对应 HomesteadScene (220 x 45 tiles, 地表草坪高度 y = 33)
var lair_rooms: Array = []
var placed_furniture: Array = []
var _next_furn_uid: int = 1

# 怪物娘状态与当前助战契约伙伴
var girls_state: Dictionary = {}
var current_visitor_id: String = "vivian"
var active_partner_id: String = "vivian"

# 当前夜晚下探随机种子与最近一局结算报告
var current_raid_seed: int = 104729
var last_raid_report: Dictionary = {}


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	day = 1
	gold = 380
	equipped_weapon = "wpn_shortsword"
	equipped_pickaxe = "pick_copper"
	equipped_armor = "arm_hunter_coat"
	feather_buff_time = 0.0

	backpack = GridInventory.new(6, 5)
	safe_box = GridInventory.new(2, 2)
	stash = GridInventory.new(10, 8)

	# 新手出击补给直接装入塔科夫网格背包
	backpack.add_item_auto("item_torch", 20)
	backpack.add_item_auto("item_platform", 25)
	backpack.add_item_auto("item_bomb", 4)
	backpack.add_item_auto("pot_heal", 2)
	# 主宅仓库预置一把备用连弩和几块矿石体验旋转拼格
	stash.add_item_auto("wpn_crossbow", 1)
	stash.add_item_auto("pot_feather", 1)

	furniture_bag = {
		"furn_candelabra": 1,
		"furn_rose_vase": 1,
	}

	_next_furn_uid = 1
	lair_rooms = [
		{
			"idx": 0, "name": "领主主宅大厅", "unlocked": true, "unlock_cost": 0,
			"tx": 82, "ty": 25, "tw": 18, "th": 8,
			"wallpaper": "manor_stone", "resident_id": "player"
		},
		{
			"idx": 1, "name": "东翼一号怪物窝点", "unlocked": true, "unlock_cost": 0,
			"tx": 102, "ty": 25, "tw": 18, "th": 8,
			"wallpaper": "gothic_crimson", "resident_id": ""
		},
		{
			"idx": 2, "name": "二层星月阁楼窝点", "unlocked": false, "unlock_cost": 320,
			"tx": 92, "ty": 16, "tw": 18, "th": 8,
			"wallpaper": "astral_mystic", "resident_id": ""
		},
	]
	placed_furniture = []
	# 主宅预摆一张暗橡木床与银烛台；一号窝点预摆一盏烛台引导玩家继续买棺材床装修
	_seed_furniture("furn_oak_bed", 0, 85, 31)
	_seed_furniture("furn_candelabra", 0, 90, 31)
	_seed_furniture("furn_candelabra", 1, 105, 31)

	girls_state = {
		"vivian": {
			"id": "vivian", "status": "visiting", "affection": 18,
			"lair_idx": -1, "talked_today": false, "gifted_today": false,
			"pact_unlocked": true, "story_stage": 0
		},
		"arachne": {"id": "arachne", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "story_stage": 0},
		"luna": {"id": "luna", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "story_stage": 0},
		"ignis": {"id": "ignis", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "story_stage": 0},
		"celine": {"id": "celine", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "story_stage": 0},
	}
	current_visitor_id = "vivian"
	active_partner_id = "vivian"
	current_raid_seed = 104729
	last_raid_report = {}
	hp = get_max_hp()
	_refresh_safe_box_capacity()
	state_changed.emit()


func _seed_furniture(furn_id: String, room_idx: int, tx: int, ty: int) -> void:
	var uid: int = _next_furn_uid
	_next_furn_uid += 1
	placed_furniture.append({"uid": uid, "furn_id": furn_id, "room_idx": room_idx, "tx": tx, "ty": ty})


func get_month() -> int:
	return ((day - 1) / 10) + 1


func get_day_in_month() -> int:
	return ((day - 1) % 10) + 1


func get_days_left_in_month() -> int:
	return 10 - get_day_in_month()


func get_max_hp() -> int:
	var base_hp: int = 100
	var arm: Dictionary = ItemDB.get_item(equipped_armor)
	base_hp += int(arm.get("hp_bonus", 0))
	if active_partner_id == "vivian":
		base_hp += get_affection_tier("vivian") * 5
	return base_hp


func get_defense() -> int:
	var arm: Dictionary = ItemDB.get_item(equipped_armor)
	return int(arm.get("defense", 0))


func get_pickaxe_power() -> int:
	var pk: Dictionary = ItemDB.get_item(equipped_pickaxe)
	return maxi(1, int(pk.get("pick_power", 1)))


func get_mine_speed_mult() -> float:
	var pk: Dictionary = ItemDB.get_item(equipped_pickaxe)
	var spd: float = float(pk.get("mine_speed", 1.0))
	if active_partner_id == "ignis":
		spd *= 1.45
	return spd


func has_double_jump_blessing() -> bool:
	return active_partner_id == "vivian"


func get_lifesteal_amount(damage_dealt: int) -> int:
	if active_partner_id != "vivian":
		return 0
	var tier: int = get_affection_tier("vivian")
	var ratio: float = 0.08 + float(tier) * 0.03
	return maxi(1, int(round(float(damage_dealt) * ratio)))


func get_extract_speed_mult() -> float:
	if active_partner_id == "celine":
		return 1.35
	return 1.0


func add_gold(delta: int) -> void:
	gold = maxi(0, gold + delta)
	gold_changed.emit(gold)
	state_changed.emit()


func _refresh_safe_box_capacity() -> void:
	if active_partner_id == "luna":
		safe_box.resize_grid(3, 2)


# ==============================================================================
# 家具购买、扩建房间与泰拉式窝点评分
# ==============================================================================
func buy_furniture(furn_id: String) -> Dictionary:
	var fdef: Dictionary = ItemDB.get_furniture(furn_id)
	if fdef.is_empty():
		return {"ok": false, "msg": "未知家具"}
	var price: int = int(fdef.get("price", 100))
	if gold < price:
		return {"ok": false, "msg": "金币不足（需 %dG）" % price}
	add_gold(-price)
	furniture_bag[furn_id] = int(furniture_bag.get(furn_id, 0)) + 1
	furniture_changed.emit()
	return {"ok": true, "msg": "已购入【%s】放入装修背包（按 B 键摆放）" % str(fdef.get("name", ""))}


func unlock_room(room_idx: int) -> Dictionary:
	if room_idx < 0 or room_idx >= lair_rooms.size():
		return {"ok": false, "msg": "无效房间"}
	var r: Dictionary = lair_rooms[room_idx]
	if bool(r.get("unlocked", false)):
		return {"ok": false, "msg": "该窝点已扩建"}
	var cost: int = int(r.get("unlock_cost", 300))
	if gold < cost:
		return {"ok": false, "msg": "金币不足（扩建需 %dG）" % cost}
	add_gold(-cost)
	r["unlocked"] = true
	furniture_changed.emit()
	state_changed.emit()
	return {"ok": true, "msg": "成功扩建【%s】！" % str(r.get("name", ""))}


func set_room_wallpaper(room_idx: int, theme_key: String) -> void:
	if room_idx >= 0 and room_idx < lair_rooms.size():
		var r: Dictionary = lair_rooms[room_idx]
		r["wallpaper"] = theme_key
		furniture_changed.emit()
		_check_auto_settle_visitor()


func find_room_at_tile(tx: int, ty: int) -> int:
	for i in range(lair_rooms.size()):
		var r: Dictionary = lair_rooms[i]
		if not bool(r.get("unlocked", false)):
			continue
		var rx: int = int(r["tx"])
		var ry: int = int(r["ty"])
		var rw: int = int(r["tw"])
		var rh: int = int(r["th"])
		if tx > rx and tx < rx + rw - 1 and ty > ry and ty < ry + rh:
			return i
	return -1


func can_place_furniture(furn_id: String, tx: int, ty: int) -> Dictionary:
	var fdef: Dictionary = ItemDB.get_furniture(furn_id)
	if fdef.is_empty():
		return {"ok": false, "msg": "未知家具"}
	var fw: int = int(fdef.get("tw", 1))
	var fh: int = int(fdef.get("th", 1))
	var room_idx: int = find_room_at_tile(tx, ty)
	if room_idx < 0:
		return {"ok": false, "msg": "请摆放在已解锁的室内或怪物窝点内"}
	var r: Dictionary = lair_rooms[room_idx]
	var rx: int = int(r["tx"])
	var ry: int = int(r["ty"])
	var rw: int = int(r["tw"])
	var rh: int = int(r["th"])
	# tx, ty represents top-left tile of furniture footprint (fw x fh)
	if tx < rx + 1 or tx + fw > rx + rw - 1 or ty < ry + 1 or ty + fh > ry + rh:
		return {"ok": false, "msg": "超出房间墙体边界"}
	var is_ceiling: bool = bool(fdef.get("ceiling", false))
	if is_ceiling:
		if ty != ry + 1:
			return {"ok": false, "msg": "吊灯需贴紧房间天花板摆放"}
	# Check overlap with existing placed furniture
	for pf in placed_furniture:
		var odef: Dictionary = ItemDB.get_furniture(str(pf["furn_id"]))
		var ow: int = int(odef.get("tw", 1))
		var oh: int = int(odef.get("th", 1))
		var ox: int = int(pf["tx"])
		var oy: int = int(pf["ty"])
		if tx < ox + ow and tx + fw > ox and ty < oy + oh and ty + fh > oy:
			return {"ok": false, "msg": "与其他家具位置重叠"}
	return {"ok": true, "room_idx": room_idx}


func place_furniture_from_bag(furn_id: String, tx: int, ty: int) -> Dictionary:
	if int(furniture_bag.get(furn_id, 0)) <= 0:
		return {"ok": false, "msg": "库存中没有该家具"}
	var chk: Dictionary = can_place_furniture(furn_id, tx, ty)
	if not bool(chk.get("ok", false)):
		return chk
	furniture_bag[furn_id] = int(furniture_bag[furn_id]) - 1
	var uid: int = _next_furn_uid
	_next_furn_uid += 1
	placed_furniture.append({
		"uid": uid,
		"furn_id": furn_id,
		"room_idx": int(chk["room_idx"]),
		"tx": tx,
		"ty": ty,
	})
	furniture_changed.emit()
	_check_auto_settle_visitor()
	return {"ok": true, "uid": uid}


func pickup_furniture_at(tx: int, ty: int) -> Dictionary:
	for i in range(placed_furniture.size() - 1, -1, -1):
		var pf: Dictionary = placed_furniture[i]
		var fdef: Dictionary = ItemDB.get_furniture(str(pf["furn_id"]))
		var fw: int = int(fdef.get("tw", 1))
		var fh: int = int(fdef.get("th", 1))
		var ox: int = int(pf["tx"])
		var oy: int = int(pf["ty"])
		if tx >= ox and tx < ox + fw and ty >= oy and ty < oy + fh:
			var fid: String = str(pf["furn_id"])
			placed_furniture.remove_at(i)
			furniture_bag[fid] = int(furniture_bag.get(fid, 0)) + 1
			furniture_changed.emit()
			return {"ok": true, "furn_id": fid}
	return {"ok": false}


func evaluate_room(room_idx: int) -> Dictionary:
	if room_idx < 0 or room_idx >= lair_rooms.size():
		return {"valid": false, "comfort": 0, "has_bed": false, "has_light": false, "themes": {}}
	var r: Dictionary = lair_rooms[room_idx]
	if not bool(r.get("unlocked", false)):
		return {"valid": false, "comfort": 0, "has_bed": false, "has_light": false, "themes": {}}
	var comfort: int = 10  # Base enclosed room comfort
	var has_bed: bool = false
	var has_light: bool = false
	var themes: Dictionary = {}
	var wp: String = str(r.get("wallpaper", "manor_stone"))
	if wp != "manor_stone":
		themes[wp] = 12  # Theme wallpaper bonus!
		comfort += 8
	for pf in placed_furniture:
		if int(pf.get("room_idx", -1)) != room_idx:
			continue
		var fdef: Dictionary = ItemDB.get_furniture(str(pf["furn_id"]))
		if fdef.is_empty():
			continue
		var c: int = int(fdef.get("comfort", 0))
		comfort += c
		var role: String = str(fdef.get("role", ""))
		if role == "bed":
			has_bed = true
		elif role == "light":
			has_light = true
		var th: String = str(fdef.get("theme", "neutral"))
		themes[th] = int(themes.get(th, 0)) + c
	return {
		"valid": has_bed and has_light,
		"has_bed": has_bed,
		"has_light": has_light,
		"comfort": comfort,
		"themes": themes,
	}


# ==============================================================================
# 怪物娘好感、恋爱阶梯、窝点定居与月度轮转
# ==============================================================================
func get_affection(girl_id: String) -> int:
	var g: Dictionary = girls_state.get(girl_id, {})
	return int(g.get("affection", 0))


func get_affection_tier(girl_id: String) -> int:
	var aff: int = get_affection(girl_id)
	if aff >= 160:
		return 4
	elif aff >= 110:
		return 3
	elif aff >= 65:
		return 2
	elif aff >= 30:
		return 1
	return 0


func get_relationship_label(girl_id: String) -> String:
	var labels: Array[String] = ["初遇访客", "契约房客", "暗月挚友", "绯夜恋人", "永夜誓约"]
	return labels[clampi(get_affection_tier(girl_id), 0, 4)]


func can_girl_move_into_room(girl_id: String, room_idx: int) -> Dictionary:
	if room_idx <= 0 or room_idx >= lair_rooms.size():
		return {"ok": false, "msg": "请选择怪物窝点（主宅除外）"}
	var r: Dictionary = lair_rooms[room_idx]
	if not bool(r.get("unlocked", false)):
		return {"ok": false, "msg": "窝点尚未扩建"}
	var cur_res: String = str(r.get("resident_id", ""))
	if cur_res != "" and cur_res != girl_id:
		return {"ok": false, "msg": "该窝点已有住客"}
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var ev: Dictionary = evaluate_room(room_idx)
	if not bool(ev.get("has_bed", false)):
		return {"ok": false, "msg": "缺少床榻（如绯红丝绒棺材床）"}
	if not bool(ev.get("has_light", false)):
		return {"ok": false, "msg": "缺少室内光源（烛台或吊灯）"}
	var req_c: int = int(gdef.get("req_comfort", 60))
	var req_t: int = int(gdef.get("req_theme_score", 45))
	var th_key: String = str(gdef.get("theme", "gothic_crimson"))
	var cur_c: int = int(ev.get("comfort", 0))
	var themes_d: Dictionary = ev.get("themes", {})
	var cur_t: int = int(themes_d.get(th_key, 0))
	if cur_c < req_c:
		return {"ok": false, "msg": "舒适度不足（当前 %d / 需 %d）" % [cur_c, req_c]}
	if cur_t < req_t:
		return {"ok": false, "msg": "【%s】主题分不足（当前 %d / 需 %d）" % [ItemDB.get_theme_label(th_key), cur_t, req_t]}
	return {"ok": true, "comfort": cur_c, "theme_score": cur_t}


func invite_girl_to_settle(girl_id: String) -> Dictionary:
	if not girls_state.has(girl_id):
		return {"ok": false, "msg": "未知角色"}
	var gs: Dictionary = girls_state[girl_id]
	if str(gs.get("status", "")) == "settled":
		return {"ok": true, "msg": "已定居窝点！", "room_idx": int(gs.get("lair_idx", 1))}
	var last_reason: String = "尚无达标窝点"
	for r_idx in range(1, lair_rooms.size()):
		var chk: Dictionary = can_girl_move_into_room(girl_id, r_idx)
		if bool(chk.get("ok", false)):
			gs["status"] = "settled"
			gs["lair_idx"] = r_idx
			gs["pact_unlocked"] = true
			gs["affection"] = int(gs.get("affection", 0)) + 20
			lair_rooms[r_idx]["resident_id"] = girl_id
			romance_changed.emit(girl_id)
			state_changed.emit()
			return {"ok": true, "room_idx": r_idx, "msg": "已正式搬入【%s】永久定居！好感 +20！" % str(lair_rooms[r_idx]["name"])}
		else:
			last_reason = str(chk.get("msg", last_reason))
	return {"ok": false, "msg": last_reason}


func _check_auto_settle_visitor() -> void:
	if current_visitor_id != "":
		var gs: Dictionary = girls_state.get(current_visitor_id, {})
		if str(gs.get("status", "")) == "visiting":
			# Do not silently steal dialog surprise, just let UI highlight ready-to-move-in!
			state_changed.emit()


func talk_to_girl(girl_id: String) -> Dictionary:
	if not girls_state.has(girl_id):
		return {"ok": false}
	var gs: Dictionary = girls_state[girl_id]
	var gain: int = 0
	if not bool(gs.get("talked_today", false)):
		gs["talked_today"] = true
		gain = 8
		gs["affection"] = int(gs.get("affection", 0)) + gain
	gs["pact_unlocked"] = true
	romance_changed.emit(girl_id)
	state_changed.emit()
	return {"ok": true, "gain": gain, "affection": int(gs["affection"]), "tier": get_affection_tier(girl_id)}


func gift_item_to_girl(girl_id: String, item_def_id: String) -> Dictionary:
	if not girls_state.has(girl_id):
		return {"ok": false, "msg": "目标不存在"}
	var gs: Dictionary = girls_state[girl_id]
	if bool(gs.get("gifted_today", false)):
		return {"ok": false, "msg": "今天已经送过礼物啦，明天再来吧~"}
	var idef: Dictionary = ItemDB.get_item(item_def_id)
	var base_aff: int = int(idef.get("gift_affection", 0))
	if base_aff <= 0:
		return {"ok": false, "msg": "她对这件普通物品没兴趣"}
	# Consume 1 from backpack, safe_box, or stash
	var consumed: int = backpack.consume_def(item_def_id, 1)
	if consumed == 0:
		consumed = safe_box.consume_def(item_def_id, 1)
	if consumed == 0:
		consumed = stash.consume_def(item_def_id, 1)
	if consumed == 0:
		return {"ok": false, "msg": "背包或仓库中没有该礼物"}
	var fav: String = str(idef.get("fav_girl", "any"))
	var final_gain: int = base_aff + (10 if fav == girl_id else 0)
	gs["gifted_today"] = true
	gs["affection"] = int(gs.get("affection", 0)) + final_gain
	romance_changed.emit(girl_id)
	state_changed.emit()
	return {
		"ok": true,
		"gain": final_gain,
		"is_fav": fav == girl_id,
		"item_name": str(idef.get("name", "")),
		"affection": int(gs["affection"]),
	}


# ==============================================================================
# 夜晚搜打撤出击、撤离结算、阵亡掉落与日历推进
# ==============================================================================
func prepare_night_raid(custom_seed: int = -1) -> int:
	if custom_seed > 0:
		current_raid_seed = custom_seed
	else:
		current_raid_seed = int(Time.get_ticks_usec() % 899999) + day * 1337 + 100000
	hp = get_max_hp()
	feather_buff_time = 0.0
	_refresh_safe_box_capacity()
	return current_raid_seed


func complete_raid_extraction(extract_name: String, kills: int, blocks_mined: int, max_depth_m: int) -> Dictionary:
	var loot_val: int = backpack.total_sell_value() + safe_box.total_sell_value()
	last_raid_report = {
		"extracted": true,
		"title": "成功撤离深渊！",
		"subtitle": "经由【%s】安全返回暗月领地" % extract_name,
		"kills": kills,
		"blocks_mined": blocks_mined,
		"max_depth_m": max_depth_m,
		"loot_value": loot_val,
		"lost_items": 0,
		"day_completed": day,
	}
	_advance_to_next_day()
	SaveSystem.save_game()
	return last_raid_report


func fail_raid_death(cause: String, kills: int, blocks_mined: int, max_depth_m: int) -> Dictionary:
	# Tarkov extraction rule: Safe box & equipped primary tools survive; uninsured backpack loot is lost!
	var lost_count: int = 0
	var surviving: Array[ItemInstance] = []
	for it in backpack.items:
		if it.insured:
			surviving.append(it)
		else:
			lost_count += it.count
	backpack.items = surviving
	backpack.changed.emit()

	last_raid_report = {
		"extracted": false,
		"title": "深渊失陷 · 紧急救回",
		"subtitle": "%s（安全箱与已装备工具已保留，背包遗失 %d 件战利品）" % [cause, lost_count],
		"kills": kills,
		"blocks_mined": blocks_mined,
		"max_depth_m": max_depth_m,
		"loot_value": safe_box.total_sell_value(),
		"lost_items": lost_count,
		"day_completed": day,
	}
	_advance_to_next_day()
	SaveSystem.save_game()
	return last_raid_report


func sell_all_backpack_loot() -> Dictionary:
	var sold_gold: int = 0
	var sold_cnt: int = 0
	for i in range(backpack.items.size() - 1, -1, -1):
		var it: ItemInstance = backpack.items[i]
		var idef: Dictionary = ItemDB.get_item(it.def_id)
		var cat: String = str(idef.get("cat", ""))
		# Only auto-sell raw ores & non-gift relics; keep tools, potions, weapons, and monster-girl gifts safe!
		if cat == "loot" and int(idef.get("gift_affection", 0)) == 0:
			sold_gold += int(idef.get("sell_value", 10)) * it.count
			sold_cnt += it.count
			backpack.items.remove_at(i)
	if sold_cnt > 0:
		backpack.changed.emit()
		add_gold(sold_gold)
	return {"count": sold_cnt, "gold": sold_gold}


func _advance_to_next_day() -> void:
	# Auto-check if current visitor's lair is ready before month ends
	if current_visitor_id != "" and girls_state.has(current_visitor_id):
		var vgs: Dictionary = girls_state[current_visitor_id]
		if str(vgs.get("status", "")) == "visiting":
			invite_girl_to_settle(current_visitor_id)

	day += 1
	hp = get_max_hp()

	# Daily passive affection gain from cozy settled lairs & reset daily talk/gift flags
	for gid in girls_state.keys():
		var gs: Dictionary = girls_state[gid]
		gs["talked_today"] = false
		gs["gifted_today"] = false
		if str(gs.get("status", "")) == "settled":
			var l_idx: int = int(gs.get("lair_idx", -1))
			var ev: Dictionary = evaluate_room(l_idx)
			var daily_bonus: int = clampi(int(ev.get("comfort", 0)) / 25, 2, 6)
			gs["affection"] = int(gs.get("affection", 0)) + daily_bonus

	# Condensed Monthly Rotation (Every 10 days: Day 11, 21, 31...)
	if get_day_in_month() == 1:
		if current_visitor_id != "" and girls_state.has(current_visitor_id):
			var old_gs: Dictionary = girls_state[current_visitor_id]
			if str(old_gs.get("status", "")) == "visiting":
				old_gs["status"] = "away"
		# Pick a new unsettled monster girl to visit this month!
		var candidates: Array[String] = []
		for gid in ["vivian", "arachne", "luna", "ignis", "celine"]:
			var gs2: Dictionary = girls_state[gid]
			if str(gs2.get("status", "")) != "settled":
				candidates.append(gid)
		if not candidates.is_empty():
			var pick_idx: int = (get_month() - 1) % candidates.size()
			current_visitor_id = candidates[pick_idx]
			girls_state[current_visitor_id]["status"] = "visiting"
		else:
			current_visitor_id = ""
	state_changed.emit()


# ==============================================================================
# 序列化存档接口
# ==============================================================================
func to_save_dict() -> Dictionary:
	return {
		"version": 1,
		"day": day,
		"gold": gold,
		"equipped_weapon": equipped_weapon,
		"equipped_pickaxe": equipped_pickaxe,
		"equipped_armor": equipped_armor,
		"backpack": backpack.to_array(),
		"safe_box": safe_box.to_array(),
		"stash": stash.to_array(),
		"furniture_bag": furniture_bag.duplicate(true),
		"lair_rooms": lair_rooms.duplicate(true),
		"placed_furniture": placed_furniture.duplicate(true),
		"next_furn_uid": _next_furn_uid,
		"girls_state": girls_state.duplicate(true),
		"current_visitor_id": current_visitor_id,
		"active_partner_id": active_partner_id,
	}


func load_save_dict(d: Dictionary) -> void:
	day = maxi(1, int(d.get("day", 1)))
	gold = maxi(0, int(d.get("gold", 380)))
	equipped_weapon = str(d.get("equipped_weapon", "wpn_shortsword"))
	equipped_pickaxe = str(d.get("equipped_pickaxe", "pick_copper"))
	equipped_armor = str(d.get("equipped_armor", "arm_hunter_coat"))
	active_partner_id = str(d.get("active_partner_id", "vivian"))
	current_visitor_id = str(d.get("current_visitor_id", "vivian"))
	_refresh_safe_box_capacity()

	backpack.load_array(d.get("backpack", []))
	safe_box.load_array(d.get("safe_box", []))
	stash.load_array(d.get("stash", []))

	if d.has("furniture_bag") and d["furniture_bag"] is Dictionary:
		furniture_bag = (d["furniture_bag"] as Dictionary).duplicate(true)
	if d.has("lair_rooms") and d["lair_rooms"] is Array:
		lair_rooms = (d["lair_rooms"] as Array).duplicate(true)
	if d.has("placed_furniture") and d["placed_furniture"] is Array:
		placed_furniture = (d["placed_furniture"] as Array).duplicate(true)
	_next_furn_uid = maxi(10, int(d.get("next_furn_uid", 20)))
	if d.has("girls_state") and d["girls_state"] is Dictionary:
		for k in d["girls_state"].keys():
			girls_state[k] = (d["girls_state"][k] as Dictionary).duplicate(true)
	hp = get_max_hp()
	state_changed.emit()
