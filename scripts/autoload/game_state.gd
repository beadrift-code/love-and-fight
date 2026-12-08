extends Node
## 全局状态机 v2：
## - 7 槽位装备纸娃娃（主武器/副武器/矿镐/头盔/胸甲/胸挂/背包）+ 实时耐久 + 主动投保 + 负重超重计算
## - 4 大网格容器（随身动态背包 / 战术胸挂 / 秘银安全箱 / 10×8 主宅仓库）
## - 弹匣当前子弹数与穿甲弹种类管理
## - 3 位商人声望等级 (Lv.1~3) 与每日黑市刷新库存
## - 4 间可扩展怪物窝点 + 全 5 位怪物娘状态/升阶回礼/契约能力
## - 肉鸽深渊夜象词条 + 局内临时祝福 + 结算推进

signal state_changed
signal gold_changed(new_gold: int)
signal furniture_changed
signal romance_changed(girl_id: String)

var day: int = 1
var gold: int = 450

# 7 大装备槽位（存储 ItemInstance，直接保留耐久度与投保状态！）
var equip_slots: Dictionary = {
	"primary": null,
	"secondary": null,
	"pickaxe": null,
	"helmet": null,
	"armor": null,
	"rig": null,
	"bag": null,
}

# 当前远程武器弹匣状态：{mag_count: int, ammo_id: String}
var primary_mag: Dictionary = {"count": 8, "ammo_id": "ammo_lead"}
var secondary_mag: Dictionary = {"count": 8, "ammo_id": "ammo_lead"}

# 兼容快捷读写属性
var equipped_weapon: String:
	get:
		var inst: ItemInstance = equip_slots.get("primary")
		return inst.def_id if inst != null else "wpn_shortsword"
	set(v):
		equip_item_by_id("primary", v, true)

var equipped_pickaxe: String:
	get:
		var inst: ItemInstance = equip_slots.get("pickaxe")
		return inst.def_id if inst != null else "pick_copper"
	set(v):
		equip_item_by_id("pickaxe", v, true)

var equipped_armor: String:
	get:
		var inst: ItemInstance = equip_slots.get("armor")
		return inst.def_id if inst != null else "arm_hunter_coat"
	set(v):
		equip_item_by_id("armor", v, true)

var hp: int = 125
var stamina: float = 100.0
var max_stamina: float = 100.0
var feather_buff_time: float = 0.0

# 4 大塔科夫空间网格
var backpack: GridInventory = GridInventory.new(6, 5)
var rig_inv: GridInventory = GridInventory.new(3, 2)
var safe_box: GridInventory = GridInventory.new(2, 2)
var stash: GridInventory = GridInventory.new(10, 8)

# 商人声望（累计交易额 -> Lv.1: 0, Lv.2: 600, Lv.3: 1800）与每日特价库存
var merchant_spent: Dictionary = {"smith": 0, "furniture": 0, "alchemy": 0}
var daily_black_market: Array[Dictionary] = []

# 家具与 4 间窝点
var furniture_bag: Dictionary = {}
var lair_rooms: Array = []
var placed_furniture: Array = []
var _next_furn_uid: int = 1

# 5 位怪物娘状态
var girls_state: Dictionary = {}
var current_visitor_id: String = "vivian"
var active_partner_id: String = "vivian"

# 肉鸽夜晚战局参数：随机种子、夜象词条、局内临时肉鸽祝福
var current_raid_seed: int = 104729
var current_raid_modifiers: Array[Dictionary] = []
var raid_run_buffs: Dictionary = {}  # {"pen_bonus": 0, "mine_bonus": 0.0, "speed_bonus": 0.0, "blast_bonus": 0.0}
var last_raid_report: Dictionary = {}


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	day = 1
	gold = 450
	feather_buff_time = 0.0
	stamina = 100.0
	raid_run_buffs.clear()
	current_raid_modifiers.clear()

	equip_slots["primary"] = ItemInstance.create("wpn_shortsword", 1, true)
	equip_slots["secondary"] = ItemInstance.create("wpn_crossbow", 1, true)
	equip_slots["pickaxe"] = ItemInstance.create("pick_copper", 1, true)
	equip_slots["helmet"] = ItemInstance.create("helm_leather", 1, true)
	equip_slots["armor"] = ItemInstance.create("arm_hunter_coat", 1, true)
	equip_slots["rig"] = ItemInstance.create("rig_scout", 1, true)
	equip_slots["bag"] = ItemInstance.create("bag_delver", 1, true)

	primary_mag = {"count": 8, "ammo_id": "ammo_lead"}
	secondary_mag = {"count": 8, "ammo_id": "ammo_lead"}

	backpack = GridInventory.new(6, 5)
	rig_inv = GridInventory.new(3, 2)
	safe_box = GridInventory.new(2, 2)
	stash = GridInventory.new(10, 8)

	# 战术胸挂预置弹药、开锁器具和急救药，背包预置矿道物资
	rig_inv.add_item_auto("ammo_lead", 30)
	rig_inv.add_item_auto("ammo_silver_ap", 15)
	rig_inv.add_item_auto("item_lockpick", 4, true)
	rig_inv.add_item_auto("pot_heal", 2)

	backpack.add_item_auto("item_torch", 20)
	backpack.add_item_auto("item_platform", 25)
	backpack.add_item_auto("item_bomb", 4)

	stash.add_item_auto("pot_feather", 2)
	stash.add_item_auto("ammo_silver_ap", 20)

	merchant_spent = {"smith": 0, "furniture": 0, "alchemy": 0}
	_roll_daily_black_market()

	furniture_bag = {"furn_candelabra": 1, "furn_rose_vase": 1}
	_next_furn_uid = 1
	lair_rooms = [
		{"idx": 0, "name": "领主主宅大厅", "unlocked": true, "unlock_cost": 0, "tx": 82, "ty": 25, "tw": 18, "th": 8, "wallpaper": "manor_stone", "resident_id": "player"},
		{"idx": 1, "name": "东翼一号怪物窝点", "unlocked": true, "unlock_cost": 0, "tx": 102, "ty": 25, "tw": 18, "th": 8, "wallpaper": "gothic_crimson", "resident_id": ""},
		{"idx": 2, "name": "二层西翼星月阁楼", "unlocked": false, "unlock_cost": 320, "tx": 82, "ty": 16, "tw": 18, "th": 8, "wallpaper": "astral_mystic", "resident_id": ""},
		{"idx": 3, "name": "二层东翼绯红密室", "unlocked": false, "unlock_cost": 420, "tx": 102, "ty": 16, "tw": 18, "th": 8, "wallpaper": "lava_hearth", "resident_id": ""},
	]
	placed_furniture = []
	_seed_furniture("furn_oak_bed", 0, 85, 31)
	_seed_furniture("furn_candelabra", 0, 90, 31)
	_seed_furniture("furn_candelabra", 1, 105, 31)

	girls_state = {
		"vivian": {"id": "vivian", "status": "visiting", "affection": 18, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": true, "reward_claimed": false},
		"arachne": {"id": "arachne", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
		"luna": {"id": "luna", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
		"ignis": {"id": "ignis", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
		"celine": {"id": "celine", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
	}
	current_visitor_id = "vivian"
	active_partner_id = "vivian"
	current_raid_seed = 104729
	last_raid_report = {}
	hp = get_max_hp()
	_refresh_container_capacities()
	state_changed.emit()


func _seed_furniture(furn_id: String, room_idx: int, tx: int, ty: int) -> void:
	var uid: int = _next_furn_uid
	_next_furn_uid += 1
	placed_furniture.append({"uid": uid, "furn_id": furn_id, "room_idx": room_idx, "tx": tx, "ty": ty})


# ==============================================================================
# 7 槽位装备管理、主副手切换、负重、维修与投保
# ==============================================================================
func equip_item_instance(slot_name: String, inst: ItemInstance) -> ItemInstance:
	if not equip_slots.has(slot_name) or inst == null:
		return inst
	var prev: ItemInstance = equip_slots.get(slot_name)
	equip_slots[slot_name] = inst
	if slot_name == "primary":
		var d: Dictionary = ItemDB.get_item(inst.def_id)
		primary_mag["count"] = mini(int(primary_mag.get("count", 0)), maxi(0, int(d.get("mag_size", 0))))
	elif slot_name == "secondary":
		var d2: Dictionary = ItemDB.get_item(inst.def_id)
		secondary_mag["count"] = mini(int(secondary_mag.get("count", 0)), maxi(0, int(d2.get("mag_size", 0))))
	_refresh_container_capacities()
	hp = mini(hp, get_max_hp())
	state_changed.emit()
	return prev


func equip_item_by_id(slot_name: String, def_id: String, insured: bool = false) -> ItemInstance:
	var inst: ItemInstance = ItemInstance.create(def_id, 1, insured)
	return equip_item_instance(slot_name, inst)


func swap_primary_secondary_weapons() -> void:
	var p: ItemInstance = equip_slots.get("primary")
	var s: ItemInstance = equip_slots.get("secondary")
	if s == null:
		return
	equip_slots["primary"] = s
	equip_slots["secondary"] = p
	var tmp_mag: Dictionary = primary_mag.duplicate()
	primary_mag = secondary_mag.duplicate()
	secondary_mag = tmp_mag
	state_changed.emit()


func slot_for_item_cat(cat: String) -> String:
	match cat:
		"weapon": return "primary"
		"pickaxe": return "pickaxe"
		"helmet": return "helmet"
		"armor": return "armor"
		"rig": return "rig"
		"bag": return "bag"
	return ""


func _refresh_container_capacities() -> void:
	var bag_inst: ItemInstance = equip_slots.get("bag")
	var bc: int = 6
	var br: int = 5
	if bag_inst != null:
		var bd: Dictionary = ItemDB.get_item(bag_inst.def_id)
		bc = int(bd.get("grid_cols", 6))
		br = int(bd.get("grid_rows", 5))
	var ov_b: Array[ItemInstance] = backpack.set_dimensions(bc, br)
	for it in ov_b:
		stash.try_place_instance_auto(it)

	var rig_inst: ItemInstance = equip_slots.get("rig")
	var rc: int = 3
	var rr: int = 2
	if rig_inst != null:
		var rd: Dictionary = ItemDB.get_item(rig_inst.def_id)
		rc = int(rd.get("grid_cols", 3))
		rr = int(rd.get("grid_rows", 2))
	var ov_r: Array[ItemInstance] = rig_inv.set_dimensions(rc, rr)
	for it2 in ov_r:
		if not backpack.try_place_instance_auto(it2):
			stash.try_place_instance_auto(it2)

	if active_partner_id == "luna":
		safe_box.resize_grid(3, 2)


func get_total_weight_kg() -> float:
	var w: float = backpack.total_weight_kg() + rig_inv.total_weight_kg() + safe_box.total_weight_kg()
	for k in equip_slots.keys():
		var inst: ItemInstance = equip_slots[k]
		if inst != null:
			w += inst.get_weight_kg()
	return w


func get_max_carry_kg() -> float:
	var base: float = 28.0
	var bag_inst: ItemInstance = equip_slots.get("bag")
	if bag_inst != null:
		base += float(ItemDB.get_item(bag_inst.def_id).get("carry_bonus", 0.0))
	if active_partner_id == "ignis":
		base += 8.0
	return base


## 0 = 正常, 1 = 黄色超重 (-15%移速), 2 = 红色严重超重 (-32%移速)
func get_encumbrance_tier() -> int:
	var ratio: float = get_total_weight_kg() / maxf(1.0, get_max_carry_kg())
	if ratio >= 1.15:
		return 2
	elif ratio >= 0.88:
		return 1
	return 0


func get_reload_speed_mult() -> float:
	var mult: float = 1.0
	var rig_inst: ItemInstance = equip_slots.get("rig")
	if rig_inst != null:
		mult += float(ItemDB.get_item(rig_inst.def_id).get("reload_bonus", 0.0))
	return mult


func get_helmet_light_bonus() -> float:
	var h: ItemInstance = equip_slots.get("helmet")
	if h == null:
		return 0.0
	return float(ItemDB.get_item(h.def_id).get("light_bonus", 0.0))


func get_armor_protection() -> Dictionary:
	# 优先以胸甲防护为主，头盔提供额外减伤与综合防护
	var arm: ItemInstance = equip_slots.get("armor")
	var helm: ItemInstance = equip_slots.get("helmet")
	var ac: int = 0
	var cur_d: float = 0.0
	var max_d: float = 0.0
	if arm != null and arm.durability > 0.0:
		var ad: Dictionary = ItemDB.get_item(arm.def_id)
		ac = int(ad.get("armor_class", 0))
		cur_d = arm.durability
		max_d = float(ad.get("max_durability", 50.0))
	if helm != null and helm.durability > 0.0:
		var hd: Dictionary = ItemDB.get_item(helm.def_id)
		if int(hd.get("armor_class", 0)) > ac:
			ac = int(hd.get("armor_class", 0))
		cur_d += helm.durability * 0.4
		max_d += float(hd.get("max_durability", 35.0)) * 0.4
	return {"armor_class": ac, "cur_dur": cur_d, "max_dur": max_d}


func apply_armor_wear(wear: float) -> void:
	if wear <= 0.0:
		return
	var arm: ItemInstance = equip_slots.get("armor")
	if arm != null and arm.durability > 0.0:
		arm.durability = maxf(0.0, arm.durability - wear)
	var helm: ItemInstance = equip_slots.get("helmet")
	if helm != null and helm.durability > 0.0:
		helm.durability = maxf(0.0, helm.durability - wear * 0.35)
	state_changed.emit()


## 统计玩家胸挂+背包中的某物品总量，并优先从胸挂消耗（符合塔科夫战术胸挂逻辑！）
func count_carried_item(def_id: String) -> int:
	return rig_inv.count_def(def_id) + backpack.count_def(def_id) + safe_box.count_def(def_id)


func consume_carried_item(def_id: String, amount: int = 1) -> int:
	var need: int = amount
	var got: int = rig_inv.consume_def(def_id, need)
	need -= got
	if need > 0:
		got += backpack.consume_def(def_id, need)
		need = amount - got
	if need > 0:
		got += safe_box.consume_def(def_id, need)
	return got


## 为当前主武器从胸挂/背包寻找最高穿透或可用弹药装填！
func reload_primary_weapon() -> Dictionary:
	var w_inst: ItemInstance = equip_slots.get("primary")
	if w_inst == null:
		return {"ok": false, "msg": "未装备武器"}
	var wd: Dictionary = ItemDB.get_item(w_inst.def_id)
	var mag_sz: int = int(wd.get("mag_size", 0))
	if mag_sz <= 0:
		return {"ok": false, "msg": "该武器无需弹药"}
	var cur_cnt: int = int(primary_mag.get("count", 0))
	var need: int = mag_sz - cur_cnt
	if need <= 0:
		return {"ok": false, "msg": "弹匣已满"}

	# Prefer highest-penetration ammo carried in rig first, then backpack!
	var ammo_order: Array[String] = ["ammo_abyss_tungsten", "ammo_silver_ap", "ammo_lead"]
	var chosen: String = ""
	for aid in ammo_order:
		if rig_inv.count_def(aid) > 0:
			chosen = aid
			break
	if chosen == "":
		for aid2 in ammo_order:
			if backpack.count_def(aid2) > 0:
				chosen = aid2
				break
	if chosen == "":
		return {"ok": false, "msg": "胸挂与背包内弹药耗尽！"}

	# If switching ammo type in magazine, refund remaining old ammo back to rig/backpack
	var old_aid: String = str(primary_mag.get("ammo_id", chosen))
	if cur_cnt > 0 and old_aid != chosen:
		var rem_r: int = rig_inv.add_item_auto(old_aid, cur_cnt)
		if rem_r > 0:
			backpack.add_item_auto(old_aid, rem_r)
		cur_cnt = 0
		need = mag_sz

	var taken: int = consume_carried_item(chosen, need)
	primary_mag["ammo_id"] = chosen
	primary_mag["count"] = cur_cnt + taken
	state_changed.emit()
	return {"ok": true, "loaded": taken, "ammo_id": chosen, "mag_count": int(primary_mag["count"])}


## 铁匠维修所有已装备护甲/头盔
func get_repair_all_cost() -> int:
	var cost: int = 0
	for k in ["helmet", "armor"]:
		var inst: ItemInstance = equip_slots.get(k)
		if inst != null:
			var md: float = inst.get_max_durability()
			if md > 0.0 and inst.durability < md:
				cost += maxi(8, int(round((md - inst.durability) * 1.4)))
	return cost


func repair_all_equipped() -> Dictionary:
	var cost: int = get_repair_all_cost()
	if cost <= 0:
		return {"ok": false, "msg": "头盔与护甲耐久均满，无需维修。"}
	if gold < cost:
		return {"ok": false, "msg": "金币不足（维修需 %dG）" % cost}
	add_gold(-cost)
	add_merchant_spent("smith", cost)
	for k in ["helmet", "armor"]:
		var inst: ItemInstance = equip_slots.get(k)
		if inst != null and inst.get_max_durability() > 0.0:
			inst.durability = inst.get_max_durability()
	state_changed.emit()
	return {"ok": true, "msg": "已花 %dG 将所有护甲与头盔修复至满耐久！" % cost}


## 战前一键投保当前所有未投保装备（按估值 12% 收费）
func get_insure_all_cost() -> int:
	var cost: int = 0
	for k in equip_slots.keys():
		var inst: ItemInstance = equip_slots[k]
		if inst != null and not inst.insured:
			var p: int = int(ItemDB.get_item(inst.def_id).get("price", 80))
			cost += maxi(10, int(round(float(p) * 0.12)))
	return cost


func insure_all_equipped() -> Dictionary:
	var cost: int = get_insure_all_cost()
	if cost <= 0:
		return {"ok": false, "msg": "所有披挂装备均已投保！"}
	if gold < cost:
		return {"ok": false, "msg": "金币不足（投保需 %dG）" % cost}
	add_gold(-cost)
	add_merchant_spent("smith", cost)
	for k in equip_slots.keys():
		var inst: ItemInstance = equip_slots[k]
		if inst != null:
			inst.insured = true
	state_changed.emit()
	return {"ok": true, "msg": "已花 %dG 为全部穿戴装备投保（阵亡后 100%% 寄回）！" % cost}


# ==============================================================================
# 商人声望等级 (Lv.1 ~ Lv.3) 与每日黑市刷新
# ==============================================================================
func get_merchant_level(m_id: String) -> int:
	var sp: int = int(merchant_spent.get(m_id, 0))
	if sp >= 1800:
		return 3
	elif sp >= 600:
		return 2
	return 1


func add_merchant_spent(m_id: String, amount: int) -> void:
	merchant_spent[m_id] = int(merchant_spent.get(m_id, 0)) + maxi(0, amount)
	state_changed.emit()


func _roll_daily_black_market() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 9973 + 42
	var pool: Array[String] = [
		"ammo_abyss_tungsten", "pot_crimson_elixir", "item_bomb",
		"gift_silk_amber", "gift_blood_wine", "helm_iron_sallet", "rig_hunter"
	]
	daily_black_market.clear()
	for i in range(3):
		var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
		var d: Dictionary = ItemDB.get_item(pick)
		var qty: int = 10 if str(d.get("cat", "")) == "ammo" else (2 if pick == "item_bomb" else 1)
		var disc_price: int = maxi(15, int(round(float(int(d.get("price", 100)) * qty) * 0.78)))
		daily_black_market.append({"def_id": pick, "qty": qty, "price": disc_price, "sold": false})


# ==============================================================================
# 基础属性、契约加成与月历
# ==============================================================================
func get_month() -> int:
	return ((day - 1) / 10) + 1


func get_day_in_month() -> int:
	return ((day - 1) % 10) + 1


func get_days_left_in_month() -> int:
	return 10 - get_day_in_month()


func get_max_hp() -> int:
	var base_hp: int = 100
	var arm: ItemInstance = equip_slots.get("armor")
	if arm != null:
		base_hp += int(ItemDB.get_item(arm.def_id).get("hp_bonus", 0))
	if active_partner_id == "vivian":
		base_hp += get_affection_tier("vivian") * 6
	return base_hp


func get_pickaxe_power() -> int:
	var pk: ItemInstance = equip_slots.get("pickaxe")
	if pk == null:
		return 1
	return maxi(1, int(ItemDB.get_item(pk.def_id).get("pick_power", 1)))


func get_mine_speed_mult() -> float:
	var pk: ItemInstance = equip_slots.get("pickaxe")
	var spd: float = float(ItemDB.get_item(pk.def_id).get("mine_speed", 1.0)) if pk != null else 1.0
	if active_partner_id == "ignis":
		spd *= 1.45
	spd += float(raid_run_buffs.get("mine_bonus", 0.0))
	return spd


func get_extra_pen_bonus() -> int:
	var b: int = int(raid_run_buffs.get("pen_bonus", 0))
	if active_partner_id == "luna":
		b += 1
	return b


func has_double_jump_blessing() -> bool:
	return active_partner_id == "vivian"


func get_lifesteal_amount(damage_dealt: int) -> int:
	if active_partner_id != "vivian":
		return 0
	var ratio: float = 0.08 + float(get_affection_tier("vivian")) * 0.03
	return maxi(1, int(round(float(damage_dealt) * ratio)))


func get_extract_speed_mult() -> float:
	return 1.35 if active_partner_id == "celine" else 1.0


func has_chest_sonar_blessing() -> bool:
	return active_partner_id == "celine"


func add_gold(delta: int) -> void:
	gold = maxi(0, gold + delta)
	gold_changed.emit(gold)
	state_changed.emit()


# ==============================================================================
# 家具与窝点装修评分
# ==============================================================================
func buy_furniture(furn_id: String) -> Dictionary:
	var fdef: Dictionary = ItemDB.get_furniture(furn_id)
	if fdef.is_empty():
		return {"ok": false, "msg": "未知家具"}
	var price: int = int(fdef.get("price", 100))
	if gold < price:
		return {"ok": false, "msg": "金币不足（需 %dG）" % price}
	add_gold(-price)
	add_merchant_spent("furniture", price)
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
	add_merchant_spent("furniture", cost)
	r["unlocked"] = true
	furniture_changed.emit()
	state_changed.emit()
	return {"ok": true, "msg": "成功扩建【%s】！" % str(r.get("name", ""))}


func set_room_wallpaper(room_idx: int, theme_key: String) -> void:
	if room_idx >= 0 and room_idx < lair_rooms.size():
		lair_rooms[room_idx]["wallpaper"] = theme_key
		furniture_changed.emit()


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
	if tx < rx + 1 or tx + fw > rx + rw - 1 or ty < ry + 1 or ty + fh > ry + rh:
		return {"ok": false, "msg": "超出房间墙体边界"}
	if bool(fdef.get("ceiling", false)) and ty != ry + 1:
		return {"ok": false, "msg": "吊灯需贴紧房间天花板摆放"}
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
	placed_furniture.append({"uid": uid, "furn_id": furn_id, "room_idx": int(chk["room_idx"]), "tx": tx, "ty": ty})
	furniture_changed.emit()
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
	var comfort: int = 10
	var has_bed: bool = false
	var has_light: bool = false
	var themes: Dictionary = {}
	var wp: String = str(r.get("wallpaper", "manor_stone"))
	if wp != "manor_stone":
		themes[wp] = 14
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
	return {"valid": has_bed and has_light, "has_bed": has_bed, "has_light": has_light, "comfort": comfort, "themes": themes}


# ==============================================================================
# 5 位怪物娘好感、升阶回礼、窝点定居与月度轮换
# ==============================================================================
func get_affection(girl_id: String) -> int:
	return int(girls_state.get(girl_id, {}).get("affection", 0))


func get_affection_tier(girl_id: String) -> int:
	var aff: int = get_affection(girl_id)
	if aff >= 160: return 4
	elif aff >= 110: return 3
	elif aff >= 65: return 2
	elif aff >= 30: return 1
	return 0


func get_relationship_label(girl_id: String) -> String:
	var labels: Array[String] = ["初遇访客", "契约房客", "暗月挚友", "绯夜恋人", "永夜誓约"]
	return labels[clampi(get_affection_tier(girl_id), 0, 4)]


func can_girl_move_into_room(girl_id: String, room_idx: int) -> Dictionary:
	if room_idx <= 0 or room_idx >= lair_rooms.size():
		return {"ok": false, "msg": "请选择怪物窝点"}
	var r: Dictionary = lair_rooms[room_idx]
	if not bool(r.get("unlocked", false)):
		return {"ok": false, "msg": "窝点尚未扩建"}
	var cur_res: String = str(r.get("resident_id", ""))
	if cur_res != "" and cur_res != girl_id:
		return {"ok": false, "msg": "该窝点已有住客"}
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var ev: Dictionary = evaluate_room(room_idx)
	if not bool(ev.get("has_bed", false)):
		return {"ok": false, "msg": "缺少床榻"}
	if not bool(ev.get("has_light", false)):
		return {"ok": false, "msg": "缺少光源"}
	var req_c: int = int(gdef.get("req_comfort", 60))
	var req_t: int = int(gdef.get("req_theme_score", 45))
	var th_key: String = str(gdef.get("theme", "gothic_crimson"))
	var cur_c: int = int(ev.get("comfort", 0))
	var cur_t: int = int((ev.get("themes", {}) as Dictionary).get(th_key, 0))
	if cur_c < req_c:
		return {"ok": false, "msg": "舒适度不足 (%d/%d)" % [cur_c, req_c]}
	if cur_t < req_t:
		return {"ok": false, "msg": "【%s】主题分不足 (%d/%d)" % [ItemDB.get_theme_label(th_key), cur_t, req_t]}
	return {"ok": true, "comfort": cur_c, "theme_score": cur_t}


func invite_girl_to_settle(girl_id: String) -> Dictionary:
	if not girls_state.has(girl_id):
		return {"ok": false, "msg": "未知角色"}
	var gs: Dictionary = girls_state[girl_id]
	if str(gs.get("status", "")) == "settled":
		return {"ok": true, "msg": "已定居窝点", "room_idx": int(gs.get("lair_idx", 1))}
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


func talk_to_girl(girl_id: String, bonus_gain: int = 0) -> Dictionary:
	if not girls_state.has(girl_id):
		return {"ok": false}
	var gs: Dictionary = girls_state[girl_id]
	var gain: int = 0
	if not bool(gs.get("talked_today", false)):
		gs["talked_today"] = true
		gain = 8 + bonus_gain
		gs["affection"] = int(gs.get("affection", 0)) + gain
	gs["pact_unlocked"] = true
	var reward_msg: String = _check_tier_reward(girl_id)
	romance_changed.emit(girl_id)
	state_changed.emit()
	return {"ok": true, "gain": gain, "affection": int(gs["affection"]), "tier": get_affection_tier(girl_id), "reward_msg": reward_msg}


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
	var consumed: int = consume_carried_item(item_def_id, 1)
	if consumed == 0:
		consumed = stash.consume_def(item_def_id, 1)
	if consumed == 0:
		return {"ok": false, "msg": "背包或仓库中没有该礼物"}
	var fav: String = str(idef.get("fav_girl", "any"))
	var final_gain: int = base_aff + (10 if fav == girl_id else 0)
	gs["gifted_today"] = true
	gs["affection"] = int(gs.get("affection", 0)) + final_gain
	var reward_msg: String = _check_tier_reward(girl_id)
	romance_changed.emit(girl_id)
	state_changed.emit()
	return {
		"ok": true, "gain": final_gain, "is_fav": fav == girl_id,
		"item_name": str(idef.get("name", "")), "affection": int(gs["affection"]), "reward_msg": reward_msg
	}


## 好感达到 3 阶（绯夜恋人 110+）自动回赠专属传说武器/装备至主宅仓库！
func _check_tier_reward(girl_id: String) -> String:
	var gs: Dictionary = girls_state.get(girl_id, {})
	if bool(gs.get("reward_claimed", false)) or get_affection_tier(girl_id) < 3:
		return ""
	gs["reward_claimed"] = true
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var rew_id: String = str(gdef.get("reward_item", ""))
	if rew_id != "":
		stash.add_item_auto(rew_id, 1, true)
		var iname: String = str(ItemDB.get_item(rew_id).get("name", rew_id))
		return "★ 恋人定情回礼：已赠予【%s】存入主宅大仓库！" % iname
	return ""


# ==============================================================================
# 肉鸽夜晚词条、出击、撤离结算、阵亡投保判定与收购
# ==============================================================================
func prepare_night_raid(custom_seed: int = -1) -> int:
	if custom_seed > 0:
		current_raid_seed = custom_seed
	else:
		current_raid_seed = int(Time.get_ticks_usec() % 899999) + day * 1337 + 100000
	hp = get_max_hp()
	stamina = max_stamina
	feather_buff_time = 0.0
	raid_run_buffs = {"pen_bonus": 0, "mine_bonus": 0.0, "speed_bonus": 0.0, "blast_bonus": 0.0}
	# 每次下矿确保玩家至少自带 3 套开锁器具（放入胸挂/背包），随时可开上锁容器与每层撤离小锁！
	var have_lp: int = count_carried_item("item_lockpick")
	if have_lp < 3:
		var need_lp: int = 3 - have_lp
		var rem_lp: int = rig_inv.add_item_auto("item_lockpick", need_lp, true)
		if rem_lp > 0:
			backpack.add_item_auto("item_lockpick", rem_lp, true)
	_roll_raid_modifiers(current_raid_seed)
	_refresh_container_capacities()
	return current_raid_seed


func _roll_raid_modifiers(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 331
	var pool: Array[Dictionary] = [
		{"id": "rich_veins", "name": "富矿脉动", "desc": "地下富矿生成率 +55%", "ore_mult": 1.55},
		{"id": "blood_moon", "name": "血月狂潮", "desc": "怪物血量+20%，但宝箱出金/大红概率大幅飙升！", "enemy_hp_mult": 1.20, "loot_luck": 1.45},
		{"id": "extra_vaults", "name": "古堡密室涌现", "desc": "第二层额外生成 2 座封锁青砖宝库！", "extra_vaults": 2},
		{"id": "quiet_abyss", "name": "幽光静谧", "desc": "挖矿与开枪噪音传播范围减半", "noise_mult": 0.55},
	]
	current_raid_modifiers.clear()
	var idx1: int = rng.randi_range(0, pool.size() - 1)
	var idx2: int = (idx1 + rng.randi_range(1, pool.size() - 1)) % pool.size()
	current_raid_modifiers.append(pool[idx1])
	current_raid_modifiers.append(pool[idx2])


func has_raid_modifier(mod_id: String) -> bool:
	for m in current_raid_modifiers:
		if str(m.get("id", "")) == mod_id:
			return true
	return false


func complete_raid_extraction(extract_name: String, kills: int, blocks_mined: int, max_depth_m: int) -> Dictionary:
	var loot_val: int = backpack.total_sell_value() + rig_inv.total_sell_value() + safe_box.total_sell_value()
	last_raid_report = {
		"extracted": true, "title": "成功撤离深渊！",
		"subtitle": "经由【%s】安全返回暗月领地" % extract_name,
		"kills": kills, "blocks_mined": blocks_mined, "max_depth_m": max_depth_m,
		"loot_value": loot_val, "lost_items": 0, "day_completed": day,
	}
	_advance_to_next_day()
	SaveSystem.save_game()
	return last_raid_report


func fail_raid_death(cause: String, kills: int, blocks_mined: int, max_depth_m: int) -> Dictionary:
	var lost_count: int = 0
	for inv_ref in [backpack, rig_inv]:
		var surv: Array[ItemInstance] = []
		for it in inv_ref.items:
			if it.insured:
				surv.append(it)
			else:
				lost_count += it.count
		inv_ref.items = surv
		inv_ref.changed.emit()

	# Uninsured non-starter equipped gear drops; insured gear returns cleanly!
	for slot_k in ["primary", "secondary", "helmet", "armor", "rig", "bag"]:
		var eq: ItemInstance = equip_slots.get(slot_k)
		if eq != null and not eq.insured:
			lost_count += 1
			equip_slots[slot_k] = null
	# Guarantee starter fallback tools so player is never soft-locked
	if equip_slots["primary"] == null:
		equip_slots["primary"] = ItemInstance.create("wpn_shortsword", 1, true)
	if equip_slots["pickaxe"] == null:
		equip_slots["pickaxe"] = ItemInstance.create("pick_copper", 1, true)
	if equip_slots["bag"] == null:
		equip_slots["bag"] = ItemInstance.create("bag_delver", 1, true)
	if equip_slots["rig"] == null:
		equip_slots["rig"] = ItemInstance.create("rig_scout", 1, true)
	_refresh_container_capacities()

	last_raid_report = {
		"extracted": false, "title": "深渊失陷 · 紧急救回",
		"subtitle": "%s（安全箱与已投保装备已保全，遗失 %d 件未投保物资）" % [cause, lost_count],
		"kills": kills, "blocks_mined": blocks_mined, "max_depth_m": max_depth_m,
		"loot_value": safe_box.total_sell_value(), "lost_items": lost_count, "day_completed": day,
	}
	_advance_to_next_day()
	SaveSystem.save_game()
	return last_raid_report


## 支持商人差异化溢价收购（furniture 商高价收古董 1.2x，alchemy 商高价收矿石 1.2x）
func sell_all_backpack_loot(merchant_kind: String = "smith") -> Dictionary:
	var sold_gold: int = 0
	var sold_cnt: int = 0
	for i in range(backpack.items.size() - 1, -1, -1):
		var it: ItemInstance = backpack.items[i]
		var idef: Dictionary = ItemDB.get_item(it.def_id)
		var cat: String = str(idef.get("cat", ""))
		if cat == "loot" and int(idef.get("gift_affection", 0)) == 0:
			var base_v: float = float(idef.get("sell_value", 10))
			var btag: String = str(idef.get("buyback_tag", ""))
			if (merchant_kind == "furniture" and btag == "antique") or (merchant_kind == "alchemy" and btag == "ore"):
				base_v *= 1.20
			sold_gold += int(round(base_v)) * it.count
			sold_cnt += it.count
			backpack.items.remove_at(i)
	if sold_cnt > 0:
		backpack.changed.emit()
		add_gold(sold_gold)
		add_merchant_spent(merchant_kind, sold_gold)
	return {"count": sold_cnt, "gold": sold_gold}


func _advance_to_next_day() -> void:
	if current_visitor_id != "" and girls_state.has(current_visitor_id):
		if str(girls_state[current_visitor_id].get("status", "")) == "visiting":
			invite_girl_to_settle(current_visitor_id)
	day += 1
	hp = get_max_hp()
	stamina = max_stamina
	_roll_daily_black_market()

	for gid in girls_state.keys():
		var gs: Dictionary = girls_state[gid]
		gs["talked_today"] = false
		gs["gifted_today"] = false
		if str(gs.get("status", "")) == "settled":
			var ev: Dictionary = evaluate_room(int(gs.get("lair_idx", -1)))
			gs["affection"] = int(gs.get("affection", 0)) + clampi(int(ev.get("comfort", 0)) / 25, 2, 6)

	if get_day_in_month() == 1:
		if current_visitor_id != "" and girls_state.has(current_visitor_id):
			if str(girls_state[current_visitor_id].get("status", "")) == "visiting":
				girls_state[current_visitor_id]["status"] = "away"
		var candidates: Array[String] = []
		for gid in ["vivian", "arachne", "luna", "ignis", "celine"]:
			if str(girls_state[gid].get("status", "")) != "settled":
				candidates.append(gid)
		if not candidates.is_empty():
			current_visitor_id = candidates[(get_month() - 1) % candidates.size()]
			girls_state[current_visitor_id]["status"] = "visiting"
		else:
			current_visitor_id = ""
	state_changed.emit()


func to_save_dict() -> Dictionary:
	var eq_out: Dictionary = {}
	for k in equip_slots.keys():
		var inst: ItemInstance = equip_slots[k]
		eq_out[k] = inst.to_dict() if inst != null else null
	return {
		"version": 2, "day": day, "gold": gold,
		"equip_slots": eq_out,
		"primary_mag": primary_mag.duplicate(),
		"secondary_mag": secondary_mag.duplicate(),
		"backpack": backpack.to_array(),
		"rig_inv": rig_inv.to_array(),
		"safe_box": safe_box.to_array(),
		"stash": stash.to_array(),
		"merchant_spent": merchant_spent.duplicate(true),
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
	gold = maxi(0, int(d.get("gold", 450)))
	active_partner_id = str(d.get("active_partner_id", "vivian"))
	current_visitor_id = str(d.get("current_visitor_id", "vivian"))

	if d.has("equip_slots") and d["equip_slots"] is Dictionary:
		var eq_in: Dictionary = d["equip_slots"]
		for k in equip_slots.keys():
			var raw: Variant = eq_in.get(k, null)
			equip_slots[k] = ItemInstance.from_dict(raw as Dictionary) if raw is Dictionary else null
	if d.has("primary_mag") and d["primary_mag"] is Dictionary:
		primary_mag = (d["primary_mag"] as Dictionary).duplicate()
	if d.has("secondary_mag") and d["secondary_mag"] is Dictionary:
		secondary_mag = (d["secondary_mag"] as Dictionary).duplicate()

	_refresh_container_capacities()
	backpack.load_array(d.get("backpack", []))
	rig_inv.load_array(d.get("rig_inv", []))
	safe_box.load_array(d.get("safe_box", []))
	stash.load_array(d.get("stash", []))

	if d.has("merchant_spent") and d["merchant_spent"] is Dictionary:
		merchant_spent = (d["merchant_spent"] as Dictionary).duplicate(true)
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
	_roll_daily_black_market()
	hp = get_max_hp()
	state_changed.emit()
