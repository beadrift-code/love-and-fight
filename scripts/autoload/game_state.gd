extends Node
## 全局状态机 v2：
## - 7 槽位装备纸娃娃（主武器/副武器/矿镐/头盔/胸甲/胸挂/背包）+ 实时耐久 + 主动投保 + 负重超重计算
## - 4 大网格容器（随身动态背包 / 战术胸挂 / 秘银安全箱 / 可扩建主宅仓库）
## - 弹匣当前子弹数与穿甲弹种类管理
## - 3 位商人声望等级 (Lv.1~3) 与每日黑市刷新库存
## - 4 间可扩展怪物窝点 + 全 5 位怪物娘状态/升阶回礼/契约能力
## - 肉鸽深渊夜象词条 + 局内临时祝福 + 结算推进

signal state_changed
signal gold_changed(new_gold: int)
signal carrier_replaced
signal furniture_changed
signal romance_changed(girl_id: String)

var day: int = 1
var gold: int = 450

# 11 大装备槽位（主武器/副武器/矿镐/头盔/胸甲/腿甲/装备袋/背包 + 3 个泰拉式奇物饰品槽）
var equip_slots: Dictionary = {
	"primary": null,
	"secondary": null,
	"pickaxe": null,
	"helmet": null,
	"armor": null,
	"legs": null,
	"rig": null,
	"bag": null,
	"acc1": null,
	"acc2": null,
	"acc3": null,
}
var phoenix_revive_used: bool = false

# 当前远程武器弹匣状态：{mag_count: int, ammo_id: String}
var primary_mag: Dictionary = {"count": 0, "ammo_id": "ammo_lead"}
var secondary_mag: Dictionary = {"count": 8, "ammo_id": "ammo_bolt"}

# 兼容快捷读写属性
var equipped_weapon: String:
	get:
		var inst: ItemInstance = equip_slots.get("primary")
		return inst.def_id if inst != null else ""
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

# 暗区异常健康状态（流血 / 坠落骨折减速 / 菌窟中毒）
var bleeding_time: float = 0.0
var fracture_time: float = 0.0
var poison_time: float = 0.0

var ward_used := false
# 商人悬赏委托任务板
var active_quests: Array[Dictionary] = []
# 大红战利品陈列架 & 图鉴收集进度
var displayed_trophies: Array[String] = []
var discovered_items: Dictionary = {}
var museum_collection: Dictionary = {}
var museum_origins: Dictionary = {}
const MUSEUM_SURVEY := 20
const MUSEUM_STASH := 80
const MUSEUM_SAFE := 180
const MUSEUM_DISCOUNT := 300
var discovered_mobs: Dictionary = {}
var discovered_lore: Dictionary = {}
var known_combat_marks: Dictionary = {}
var prologue_seen: bool = false
var seen_ending: bool = false
const Journey := preload("res://scripts/data/estate_journey.gd")
const Finale := preload("res://scripts/data/estate_finale.gd")
var finale := {"kills":{},"returned":false}
var guide_state: Dictionary = {
	"dismissed": false,
	"completed_steps": [],
	"seen_hints": [],
}
var divination_active_today: bool = false
var blood_feast_hp_bonus: int = 0

# 5 大塔科夫空间网格（背包 / 战术胸挂 / 秘银安全箱 / 暗月钥匙串 / 主宅仓库）
var backpack: GridInventory = GridInventory.new(6, 5):
	set(value):
		if value == backpack: return
		backpack = value
		carrier_replaced.emit()
var rig_inv: GridInventory = GridInventory.new(3, 2):
	set(value):
		if value == rig_inv: return
		rig_inv = value
		carrier_replaced.emit()
var safe_box: GridInventory = GridInventory.new(2, 2)
var keychain: GridInventory = GridInventory.new(2, 2)
const STASH_ROWS := [14, 20, 26, 32]
const STASH_UPGRADE_COSTS := [350, 750, 1400]
var stash_level := 0
var restock_targets: Dictionary = {}
var restock_unload := true
var stash: GridInventory = GridInventory.new(10, STASH_ROWS[0], true)
var home_parcels: Array[ItemInstance] = []

# 商人声望（累计交易额 -> Lv.1: 0, Lv.2: 600, Lv.3: 1800）与每日特价库存
const Contracts := preload("res://scripts/data/merchant_contracts.gd")
const Journal := preload("res://scripts/data/lord_journal.gd")
var journal: Dictionary = Journal.blank()
# The two Old City factions and the first night a defeated captain can return.
var bell_pacts := {"guild":0,"watch":0,"return_day":0}
var contracts := {}
var merchant_spent: Dictionary = {"smith": 0, "furniture": 0, "alchemy": 0}
var daily_black_market: Array[Dictionary] = []

# 家具与 4 间窝点
var furniture_bag: Dictionary = {}
var lair_rooms: Array = []
var manor_decor: Array = []
var placed_furniture: Array = []
var _next_furn_uid: int = 1

# 5 位怪物娘状态 + 主/副双契约共鸣（好感 Lv.4 永夜誓约解锁副契约！）
var girls_state: Dictionary = {}
var business: Dictionary = {}
var patron_seed := 0
var current_visitor_id: String = "vivian"
var active_partner_id: String = "vivian"
var secondary_partner_id: String = ""

# 肉鸽夜晚战局参数：随机种子、夜象词条、局内临时肉鸽祝福
var raid_route := "shallow"
var raid_entry_fee := 0
var paid_crypt_day := 0
var vent_carriers: Array[Dictionary] = []
var raid_shipment := {}
var relief_day := 0
var current_raid_seed: int = 104729
var current_raid_modifiers: Array[Dictionary] = []
var raid_run_buffs: Dictionary = {}  # {"pen_bonus": 0, "mine_bonus": 0.0, "speed_bonus": 0.0, "blast_bonus": 0.0}
var date_bonuses := {}
var pending_raid_settlement := {}
var pending_return_chime := false
var last_raid_report: Dictionary = {}


func _ready() -> void:
	reset_new_game()


const DEFAULT_ROOMS := [
	{"idx": 0, "name": "领主宅大厅", "unlocked": true, "unlock_cost": 0, "tx": 82, "ty": 25, "tw": 18, "th": 8, "wallpaper": "manor_stone", "resident_id": "player"},
	{"idx": 1, "name": "东翼绯红客室", "unlocked": true, "unlock_cost": 0, "tx": 102, "ty": 25, "tw": 18, "th": 8, "wallpaper": "gothic_crimson", "resident_id": ""},
	{"idx": 2, "name": "二层西翼星月阁楼", "unlocked": false, "unlock_cost": 320, "tx": 82, "ty": 16, "tw": 18, "th": 8, "wallpaper": "astral_mystic", "resident_id": ""},
	{"idx": 3, "name": "二层东翼绯红密室", "unlocked": false, "unlock_cost": 420, "tx": 102, "ty": 16, "tw": 18, "th": 8, "wallpaper": "lava_hearth", "resident_id": ""},
	{"idx": 4, "name": "三层西翼幽光花房", "unlocked": false, "unlock_cost": 560, "tx": 82, "ty": 7, "tw": 18, "th": 8, "wallpaper": "glow_alchemy", "resident_id": ""},
	{"idx": 5, "name": "三层东翼织影阁楼", "unlocked": false, "unlock_cost": 680, "tx": 102, "ty": 7, "tw": 18, "th": 8, "wallpaper": "spider_silk", "resident_id": ""},
]
const DEFAULT_RESIDENTS := {
	"vivian": {"id": "vivian", "status": "visiting", "affection": 10, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": true, "reward_claimed": false},
	"arachne": {"id": "arachne", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
	"luna": {"id": "luna", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
	"ignis": {"id": "ignis", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
	"celine": {"id": "celine", "status": "away", "affection": 0, "lair_idx": -1, "talked_today": false, "gifted_today": false, "pact_unlocked": false, "reward_claimed": false},
}


func reset_new_game() -> void:
	patron_seed = randi_range(1,2147483646)
	business = {}
	day = 1
	raid_route = "shallow"
	paid_crypt_day = 0
	vent_carriers.clear()
	raid_entry_fee = 0
	raid_shipment = {}
	relief_day = 0
	gold = 450
	feather_buff_time = 0.0
	stamina = 100.0
	raid_run_buffs.clear()
	date_bonuses.clear()
	pending_raid_settlement.clear()
	current_raid_modifiers.clear()

	equip_slots["primary"] = ItemInstance.starter("wpn_shortsword")
	equip_slots["secondary"] = ItemInstance.starter("wpn_crossbow")
	equip_slots["pickaxe"] = ItemInstance.starter("pick_copper")
	equip_slots["helmet"] = ItemInstance.starter("helm_leather")
	equip_slots["armor"] = ItemInstance.starter("arm_hunter_coat")
	equip_slots["legs"] = ItemInstance.starter("legs_t1_cloth")
	equip_slots["rig"] = ItemInstance.starter("rig_scout")
	equip_slots["bag"] = ItemInstance.starter("bag_delver")
	equip_slots["acc1"] = null
	equip_slots["acc2"] = null
	equip_slots["acc3"] = null
	phoenix_revive_used = false

	bleeding_time = 0.0
	fracture_time = 0.0
	poison_time = 0.0
	ward_used = false
	displayed_trophies = []
	discovered_items = {}
	museum_collection = {}
	museum_origins = {}
	discovered_mobs = {}
	discovered_lore = {}
	known_combat_marks = {}
	prologue_seen = false
	seen_ending = false
	finale = {"kills":{},"returned":false}
	guide_folded = false
	guide_state = {
		"dismissed": false,
		"completed_steps": [],
		"seen_hints": [],
	}
	divination_active_today = false
	blood_feast_hp_bonus = 0

	primary_mag = {"count": 0, "ammo_id": "ammo_lead"}
	secondary_mag = {"count": 8, "ammo_id": "ammo_bolt"}

	backpack = GridInventory.new(6, 5)
	rig_inv = GridInventory.new(3, 2)
	safe_box = GridInventory.new(2, 2)
	keychain = GridInventory.new(2, 2)
	keychain.accepts_filter = Callable(ItemDB, "is_keychain_item")
	stash_level = 0
	restock_targets.clear()
	restock_unload = true
	stash = GridInventory.new(10, STASH_ROWS[stash_level], true)

	# 钥匙串预置一把矿工工头室钥匙，阵亡永久保留！
	keychain.add_item_auto("key_miner_foreman", 1, true)

	home_parcels.clear()
	# The half box and lockpick roll leave two cells in the starter rig.
	rig_inv.add_item_auto("ammo_bolt", 30)
	rig_inv.issue_lockpicks(3)
	# Pack the kit against the left edge so a long weapon can use the full height.
	backpack.place_instance(ItemInstance.create("item_platform", 15), 0, 0, false)
	backpack.place_instance(ItemInstance.create("item_rope", 12), 2, 0, false)
	backpack.place_instance(ItemInstance.create("item_torch", 12), 0, 1, false)
	backpack.place_instance(ItemInstance.create("pot_heal", 2), 1, 1, false)
	backpack.place_instance(ItemInstance.create("med_bandage", 3), 2, 1, false)

	stash.add_item_auto("pot_feather", 1)
	stash.add_item_auto("ammo_silver_ap", 12)
	stash.add_item_auto("med_antidote", 1)
	stash.add_item_auto("med_splint", 1)
	stash.add_item_auto("item_bomb", 2)

	merchant_spent = {"smith": 0, "furniture": 0, "alchemy": 0}
	_roll_daily_black_market()
	active_quests.clear()
	_roll_daily_quests()
	journal = Journal.blank()
	bell_pacts={"guild":0,"watch":0,"return_day":0}
	contracts.clear()
	Contracts.renew(contracts,day)

	furniture_bag = {"furn_candelabra": 1, "furn_rose_vase": 1}
	_next_furn_uid = 1
	lair_rooms = DEFAULT_ROOMS.duplicate(true)
	manor_decor = []
	placed_furniture = []
	preload("res://scripts/world/manor_layout.gd").seed_rooms()
	_seed_furniture("furn_oak_bed", 0, 85, 31)
	_seed_furniture("furn_candelabra", 0, 90, 31)
	_seed_furniture("furn_candelabra", 1, 105, 31)

	girls_state = DEFAULT_RESIDENTS.duplicate(true)
	current_visitor_id = "vivian"
	active_partner_id = "vivian"
	secondary_partner_id = ""
	current_raid_seed = 104729
	pending_return_chime = false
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
	if inst == null: return null
	var result := change_equipped(slot_name, inst)
	return result.previous if result.ok else inst


const SHIELD_PARTNERS := ["sword","blade","mace"]


func hand_type(gear: ItemInstance) -> String:
	return str(ItemDB.get_item(gear.def_id).get("subtype","")) if gear != null else ""


func valid_hands(main: ItemInstance, offhand: ItemInstance) -> bool:
	var a := hand_type(main)
	var b := hand_type(offhand)
	if a == "shield": return b in SHIELD_PARTNERS
	if b == "shield": return a in SHIELD_PARTNERS
	return true


func paired_shield() -> ItemInstance:
	var main: ItemInstance = equip_slots.primary
	var other: ItemInstance = equip_slots.secondary
	if hand_type(main) == "shield" and hand_type(other) in SHIELD_PARTNERS: return main
	if hand_type(other) == "shield" and hand_type(main) in SHIELD_PARTNERS: return other
	return null


func _restore_hands() -> void:
	# Legacy saves / a defeated partner must never destroy an insured shield.
	if valid_hands(equip_slots.primary,equip_slots.secondary): return
	for slot in ["primary","secondary"]:
		if hand_type(equip_slots[slot]) != "shield": continue
		store_at_home(equip_slots[slot])
		equip_slots[slot] = null


func loaded_rounds() -> int:
	if primary_mag.ammo_id not in ItemDB.ammunition(equip_slots.primary): return 0
	return maxi(0,int(primary_mag.count))


func _upgrade_magazines() -> void:
	for slot in ["primary","secondary"]:
		var gear: ItemInstance = equip_slots[slot]
		var mag := primary_mag if slot == "primary" else secondary_mag
		var id := str(mag.get("ammo_id",""))
		var kinds := ItemDB.ammunition(gear)
		if id in kinds or kinds.is_empty(): continue
		# Old bows used lead. Preserve their loaded count. Return costly special ammo intact.
		if id != "ammo_lead" and int(mag.count) > 0:
			if ItemDB.get_item(id).get("cat") == "ammo": deliver_home_supply(id,int(mag.count),stash)
			mag.count = 0
			mag.erase("raid_count")
		mag.ammo_id = ItemDB.default_ammo(gear)


func change_equipped(slot_name: String, inst: ItemInstance, include_stash := false) -> Dictionary:
	if not equip_slots.has(slot_name): return {"ok":false,"msg":"未知装备位"}
	var prev: ItemInstance = equip_slots.get(slot_name)
	if prev == inst: return {"ok":true,"previous":prev}
	var refund := {}
	if slot_name in ["primary","secondary"]:
		var main: ItemInstance = inst if slot_name == "primary" else equip_slots.primary
		var other: ItemInstance = inst if slot_name == "secondary" else equip_slots.secondary
		if not valid_hands(main,other):
			return {"ok":false,"msg":"盾牌须搭配刀、剑或钉锤。换用其他武器请先卸盾。"}
		var magazine := primary_mag if slot_name == "primary" else secondary_mag
		if prev != null and prev.magazine_capacity() > 0 and int(magazine.count) > 0:
			refund = plan_ammo_return(magazine.ammo_id, magazine.count, include_stash)
			if not refund.problem.is_empty(): return {"ok":false,"msg":refund.problem}
			refund.found = take_magazine_rounds(magazine, magazine.count)
		magazine.count = 0
		magazine.ammo_id = ItemDB.default_ammo(inst)
		magazine.erase("raid_count")
	equip_slots[slot_name] = inst
	if not refund.is_empty(): store_returned_rounds(refund.ammo_id, refund.returns, refund.found)
	_refresh_container_capacities()
	hp = mini(hp, get_max_hp())
	state_changed.emit()
	return {"ok":true,"previous":prev}


func equip_item_by_id(slot_name: String, def_id: String, insured: bool = false) -> ItemInstance:
	var inst: ItemInstance = ItemInstance.create(def_id, 1, insured)
	return equip_item_instance(slot_name, inst)


func swap_primary_secondary_weapons() -> void:
	var p: ItemInstance = equip_slots.get("primary")
	var s: ItemInstance = equip_slots.get("secondary")
	if s == null or not valid_hands(p,s):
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
		"legs": return "legs"
		"rig": return "rig"
		"bag": return "bag"
		"accessory":
			for sk in ["acc1", "acc2", "acc3"]:
				if equip_slots.get(sk) == null:
					return sk
			return "acc1"
	return ""


## 按物品定义智能选择装备槽位：远程武器优先匹配远程槽（默认 secondary），近战武器优先匹配近战槽（默认 primary），防止远程覆盖近战！
func slot_for_item_def(def_id: String) -> String:
	var def: Dictionary = ItemDB.get_item(def_id)
	var cat: String = str(def.get("cat", ""))
	if cat != "weapon":
		return slot_for_item_cat(cat)
	var is_ranged: bool = str(def.get("wtype", "")) == "ranged"
	var p_inst: ItemInstance = equip_slots.get("primary")
	var s_inst: ItemInstance = equip_slots.get("secondary")
	if def.get("subtype") == "shield":
		return "secondary" if hand_type(p_inst) in SHIELD_PARTNERS else "primary"
	if hand_type(p_inst) == "shield": return "secondary"
	if hand_type(s_inst) == "shield": return "primary"
	var p_ranged: bool = p_inst != null and str(ItemDB.get_item(p_inst.def_id).get("wtype", "")) == "ranged"
	var s_ranged: bool = s_inst != null and str(ItemDB.get_item(s_inst.def_id).get("wtype", "")) == "ranged"
	if is_ranged:
		if s_inst == null or s_ranged:
			return "secondary"
		if p_ranged:
			return "primary"
		return "secondary"
	else:
		if p_inst == null or not p_ranged:
			return "primary"
		if not s_ranged:
			return "secondary"
		return "primary"


func armor_cut() -> String:
	var chest: ItemInstance = equip_slots.get("armor")
	return str(ItemDB.get_item(chest.def_id).get("cut","")) if chest != null and chest.durability>0 else ""


func armor_trait() -> String:
	var chest: ItemInstance = equip_slots.get("armor")
	return str(ItemDB.get_item(chest.def_id).get("trait","")) if chest != null and chest.durability>0 else ""


# Preview a replacement without modifying live equipment or generating any random affixes.
func armor_profile(slot := "", preview: Dictionary = {}) -> Dictionary:
	var chest: Dictionary = {}
	var worn := 0
	var crest := ""
	var pair := ""
	var boot_speed := 0.0
	for key in ARMOR_SHARE:
		var part: ItemInstance = equip_slots.get(key)
		var piece := preview if key == slot else (ItemDB.get_item(part.def_id) if part != null and part.durability>0 else {})
		if not piece.has("trait"): continue
		if key=="armor": chest = piece
		if key=="legs": boot_speed = float(piece.speed_bonus)
		var mark: String = piece.trait
		if mark==crest or mark==pair:
			worn += 1
			crest = mark
		elif crest.is_empty():
			crest = mark
			worn = 1
		else: pair = mark
	var material: String = chest.get("cut","")
	var talent: String = chest.get("trait","")
	var speed := boot_speed + (.02 if worn==3 else 0.0)
	if material=="light": speed += .04
	if material=="heavy": speed -= .07
	return {"cut":material, "talent":talent, "crest":crest if worn>=2 else "", "count":worn,
		"speed":speed, "carry":4.0 if talent=="explorer" else 0.0,
		"knock":(.5 if material=="heavy" else (1.15 if material=="light" else 1.0))*(.75 if talent=="guard" else 1.0),
		"wear":.95 if worn>=2 else 1.0, "chest_wear":(.8 if material=="medium" else 1.0)*(.9 if talent=="guard" else 1.0)}


## 综合装备加成
func get_accessory_modifiers() -> Dictionary:
	var m: Dictionary = {
		"speed_bonus": 0.0, "extra_jumps": 0, "jump_bonus": 0.0, "no_fall_dmg": false,
		"roll_cd_mult": 1.0, "roll_iframe_bonus": 0.0, "roll_crit_window": 0.0, "grapple_range_bonus": 0.0,
		"low_gravity": 0.0, "roll_stam_mult": 1.0, "wall_slide": false,
		"no_knockback": false, "hp_bonus": 0, "immune_poison": false,
		"immune_bleed": false, "immune_fracture": false, "immune_spike": false,
		"thorns_pct": 0.0, "hp_regen": 0.0, "armor_class_bonus": 0,
		"revive_totem": false, "lifesteal_bonus": 0.0, "med_speed_bonus": 0.0,
		"heal_bonus": 0.0, "melee_spd_bonus": 0.0, "melee_kb_bonus": 0.0,
		"melee_reach_bonus": 0.0, "ranged_crit_bonus": 0.0, "proj_speed_bonus": 0.0,
		"bow_dmg_bonus": 0.0, "ammo_save_chance": 0.0, "gun_dmg_bonus": 0.0, "gun_explosive_rounds": false,
		"blast_bonus": 0.0, "pen_bonus": 0, "all_dmg_bonus": 0.0,
		"all_crit_bonus": 0.0, "reload_bonus": 0.0, "pierce_bonus": 0,
		"bounce_bonus": 0, "bounce_dmg_bonus": 0.0, "crit_mult_bonus": 0.0, "low_hp_dmg_bonus": 0.0, "low_hp_spd_bonus": 0.0,
		"armor_dmg_bonus": 0.0, "noise_mult": 1.0, "mine_bonus": 0.0,
		"reach_bonus": 0.0, "light_bonus": 0.0, "chest_sonar": false,
		"loot_luck": 0.0, "lockpick_speed": 0.0, "lockpick_save": 0.0,
		"extract_speed": 0.0, "carry_bonus": 0.0, "double_ore_chance": 0.0,
		"stamina_max_bonus": 0.0, "stamina_regen_bonus": 0.0,
		"shop_discount": 0.0, "sell_bonus": 0.0, "insure_discount": 0.0,
		"repair_discount": 0.0, "gift_affection_bonus": 0.0, "fog_radius_bonus": 0.0,
	}
	var seen: Dictionary = {}
	for sk in ["acc1", "acc2", "acc3"]:
		var inst: ItemInstance = equip_slots.get(sk)
		if inst == null or seen.has(inst.def_id):
			continue
		seen[inst.def_id] = true
		var d: Dictionary = ItemDB.get_item(inst.def_id)
		for k in m.keys():
			if not d.has(k):
				continue
			var cur: Variant = m[k]
			var v: Variant = d[k]
			if cur is bool:
				m[k] = bool(cur) or bool(v)
			elif k in ["roll_cd_mult", "roll_stam_mult", "noise_mult"]:
				m[k] = float(cur) * float(v)
			elif cur is int:
				m[k] = int(cur) + int(v)
			else:
				m[k] = float(cur) + float(v)
	for id in displayed_trophies:
		var aura: Dictionary = EstateCollection.AURAS.get(id, {})
		if not aura.is_empty():
			m[aura.stat] += aura.value
	if business.get("salon",{}).has("originals"):
		m.carry_bonus+=preload("res://scripts/data/estate_salon.gd").load_bonus()*.1
	m.speed_bonus += armor_bonus("stride") * 0.01
	m.hp_bonus += armor_bonus("vigor")
	var profile := armor_profile()
	m.speed_bonus += profile.speed
	m.carry_bonus += profile.carry
	m.knock_mult = profile.knock
	m.armor_wear_mult = profile.wear
	m.chest_wear_mult = profile.chest_wear
	match profile.cut:
		"light": m.roll_cd_mult *= .85
		"heavy": m.roll_cd_mult *= 1.12
	match profile.talent:
		"blood":
			m.lifesteal_bonus += .03
			m.heal_bonus -= .15
		"holy":
			m.immune_fracture = true
			m.immune_bleed = true
		"hunter": m.all_crit_bonus += .04
		"shadow":
			m.noise_mult *= .7
			m.roll_iframe_bonus += .04
		"crafts": m.repair_discount += .15
	# 全局 6 条属性硬上限（防数值崩坏）
	m["speed_bonus"] = minf(0.65, float(m["speed_bonus"]))
	m["crit_mult_bonus"] = minf(0.75, float(m["crit_mult_bonus"]))
	m["lifesteal_bonus"] = minf(0.14, float(m["lifesteal_bonus"]))
	if museum_collection.size() >= MUSEUM_SURVEY: m["fog_radius_bonus"] += 0.05
	if museum_collection.size() >= MUSEUM_DISCOUNT: m["shop_discount"] += 0.05
	m["shop_discount"] = minf(0.50, float(m["shop_discount"]))
	m["repair_discount"] = minf(0.50, float(m["repair_discount"]))
	m["insure_discount"] = minf(0.50, float(m["insure_discount"]))
	return m


func get_accessory_speed_bonus() -> float:
	return float(get_accessory_modifiers()["speed_bonus"])


func get_accessory_mine_bonus() -> float:
	return float(get_accessory_modifiers()["mine_bonus"])


func get_reach_bonus() -> float:
	return float(get_accessory_modifiers()["reach_bonus"])


func has_knockback_immunity() -> bool:
	return bool(get_accessory_modifiers()["no_knockback"])


func get_loot_luck_bonus() -> float:
	return float(get_accessory_modifiers()["loot_luck"])


func get_max_stamina() -> float:
	return max_stamina + float(get_accessory_modifiers()["stamina_max_bonus"])


func get_med_speed_mult() -> float:
	var mult: float = 1.0 + float(get_accessory_modifiers()["med_speed_bonus"])
	var rig_inst: ItemInstance = equip_slots.get("rig")
	if rig_inst != null:
		mult += float(ItemDB.get_item(rig_inst.def_id).get("med_speed_bonus", 0.0))
	return mult


func active_weapon_data() -> Dictionary:
	var weapon: ItemInstance = equip_slots.primary
	return weapon.combat_definition() if weapon != null else {}


func armor_bonus(key: String) -> int:
	var total := 0
	for slot in ["helmet","armor","legs"]:
		var item: ItemInstance = equip_slots[slot]
		if item != null and item.durability > 0: total += item.bonus(key)
	return total


func owned_gear(include_stash := true) -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for item: ItemInstance in equip_slots.values():
		if item != null and ItemDB.get_item(item.def_id).get("cat") in GearCraft.ROLLABLE: out.append(item)
	var grids := [backpack, rig_inv, safe_box]
	if include_stash: grids.append(stash)
	for grid: GridInventory in grids:
		for item in grid.items:
			if item.searched and ItemDB.get_item(item.def_id).get("cat") in GearCraft.ROLLABLE: out.append(item)
	return out


func gear_location(item: ItemInstance) -> String:
	var worn := {"primary":"主手","secondary":"副手","helmet":"头部","armor":"胸部","legs":"腿部"}
	var slot: Variant = equip_slots.find_key(item)
	if worn.has(slot): return worn[slot]
	for entry in [[backpack,"背包"], [rig_inv,"装备袋"], [safe_box,"安全箱"], [stash,"仓库"]]:
		if entry[0].get_by_uid(item.uid) == item:
			return "%s %d,%d" % [entry[1], item.gx + 1, item.gy + 1]
	return ""


func loaded_magazine(weapon: ItemInstance) -> Dictionary:
	if weapon != null and weapon == equip_slots.primary: return primary_mag
	if weapon != null and weapon == equip_slots.secondary: return secondary_mag
	return {}


func plan_ammo_return(ammo_id: String, count: int, include_stash: bool, part_dest: GridInventory = null,
		part_cells := 0, layouts := {}) -> Dictionary:
	var destinations: Array = []
	var returns: Array[Dictionary] = []
	var left := count
	if include_stash:
		for place in StashCases.case_plan(stash,ammo_id,count):
			var holder := stash.get_by_uid(place.uid)
			returns.append({"destination":holder,"place":"弹药箱 %d,%d" % [holder.gx+1,holder.gy+1],"count":place.count})
			left -= int(place.count)
		destinations.append([stash, "仓库"])
	destinations.append([rig_inv, "装备袋"])
	destinations.append([backpack, "背包"])
	for entry: Array in destinations:
		if left == 0: break
		var grid: GridInventory = entry[0]
		var layout: GridInventory = layouts.get(grid,grid)
		var space := layout.capacity_for_stack(ammo_id,left,false,null,part_cells if grid == part_dest else 0)
		if space > 0:
			returns.append({"destination":entry[0], "place":entry[1], "count":space})
			left -= space
	var problem := "还需腾出 %d 发%s的空间" % [left, ItemDB.get_item(ammo_id).name] if left > 0 else ""
	return {"ammo_id":ammo_id, "returns":returns, "problem":problem}


func take_magazine_rounds(mag: Dictionary, count: int) -> int:
	var taken := mini(count, int(mag.count))
	var found := mini(taken, int(mag.get("raid_count",0)))
	mag.count -= taken
	if found > 0: mag.raid_count = int(mag.raid_count) - found
	if int(mag.get("raid_count",0)) == 0: mag.erase("raid_count")
	return found


func store_returned_rounds(ammo_id: String, returns: Array, found := 0, notify := true) -> Array[GridInventory]:
	var changed_grids: Array[GridInventory] = []
	for entry: Dictionary in returns:
		var grid: GridInventory = entry.destination.case_inventory() if entry.destination is ItemInstance else entry.destination
		var marked := mini(found, int(entry.count))
		if marked > 0: grid.add_item_auto(ammo_id, marked, false, true, true, false)
		if entry.count > marked: grid.add_item_auto(ammo_id, entry.count-marked, false, true, false, false)
		found -= marked
		changed_grids.append(grid)
	if notify:
		for grid in changed_grids: grid.changed.emit()
	return changed_grids


func excess_rounds_after_removal(weapon: ItemInstance, slots: Array) -> int:
	var mag := loaded_magazine(weapon)
	if mag.is_empty(): return 0
	var capacity := weapon.magazine_capacity(slots)
	if capacity >= weapon.magazine_capacity(): return 0
	return maxi(0, int(mag.get("count",0)) - capacity)


func fitting_problem(gear: ItemInstance, part: ItemInstance, replace := false) -> String:
	if gear == null or not gear.searched: return "请选择已鉴定的武器"
	if part == null or not part.searched: return "请先鉴定配件"
	var def := ItemDB.get_item(part.def_id)
	var slot: String = def.get("slot","")
	if def.get("cat") != "mod" or slot not in GearCraft.sockets_for(ItemDB.get_item(gear.def_id)):
		return "武器没有对应插槽"
	if not replace and gear.sockets.has(slot): return "%s已占用，请先拆下原配件" % GearCraft.SLOT_NAMES[slot]
	return ""


func fit_part(gear: ItemInstance, part: ItemInstance, origin: GridInventory, include_stash := true,
		open_loot: GridInventory = null, replace := false, preview_only := false) -> Dictionary:
	if not owned_gear(include_stash).has(gear):
		return {"ok":false,"msg":"请先收取这件武器"}
	var problem := fitting_problem(gear,part,replace)
	if not problem.is_empty(): return {"ok":false,"msg":problem}
	var from_open_loot := not include_stash and open_loot != null and origin == open_loot
	if origin == null or origin.get_by_uid(part.uid) != part or (not from_open_loot and origin not in owned_grids(include_stash,false)):
		return {"ok":false,"msg":"配件已不在原位置"}
	var def := ItemDB.get_item(part.def_id)
	var slot: String = def.slot
	if gear.sockets.has(slot):
		return _move_socket_part(gear,slot,backpack,Vector2i(-1,-1),include_stash,part,origin,preview_only)
	if preview_only: return {"ok":true,"msg":"","swap":false}
	gear.sockets[slot] = part.to_dict()
	origin.remove_by_uid(part.uid)
	state_changed.emit()
	return {"ok":true,"msg":"已装入%s" % str(def.name)}


func remove_fitting_at(gear: ItemInstance, slot: String, uid: int, dest: GridInventory,
		cell: Vector2i, include_stash := false, preview_only := false) -> Dictionary:
	if not owned_gear(include_stash).has(gear) or not gear.sockets.has(slot) or int(gear.sockets[slot].get("uid",0)) != uid:
		return {"ok":false,"msg":"插槽内容已变化"}
	var carried := [backpack,rig_inv,safe_box]
	if include_stash: carried.append(stash)
	if dest not in carried: return {"ok":false,"msg":"请把配件拖到随身背包"}
	return _move_socket_part(gear,slot,dest,cell,include_stash,null,null,preview_only)


func _move_socket_part(gear: ItemInstance, slot: String, dest: GridInventory, cell: Vector2i,
		include_stash: bool, incoming: ItemInstance = null, origin: GridInventory = null, preview_only := false) -> Dictionary:
	# Check the post-move free space while the live gun and both inventories are intact.
	var cursor := ItemInstance._next_uid
	var removed := ItemInstance.from_dict(gear.sockets[slot])
	var layout := dest.copy_layout()
	var layouts := {dest:layout}
	if origin != null:
		if origin != dest: layouts[origin] = origin.copy_layout()
		layouts[origin].remove_by_uid(incoming.uid,false)
	var spot := layout.find_spot_for(removed) if cell.x < 0 else {"x":cell.x,"y":cell.y,"rot":removed.rotated}
	if not spot.has("x") or not layout.place_instance(removed,spot.x,spot.y,spot.rot,false):
		ItemInstance._next_uid = cursor
		return {"ok":false,"msg":"背包没有空间放回旧配件" if incoming != null else "这个位置放不下配件"}
	var mag := loaded_magazine(gear)
	var bonus := int(GearCraft.PARTS[incoming.def_id][6].get("mag",0)) if incoming != null else 0
	var excess := maxi(0,int(mag.get("count",0))-gear.magazine_capacity([slot],bonus))
	var refund := {}
	if excess > 0:
		refund = plan_ammo_return(mag.ammo_id,excess,include_stash,null,0,layouts)
		if not refund.problem.is_empty():
			ItemInstance._next_uid = cursor
			return {"ok":false,"msg":refund.problem}
	# Both the hover cue and the commit use the same return-space calculation.
	if preview_only:
		ItemInstance._next_uid = cursor
		return {"ok":true,"msg":"","swap":incoming!=null,"return_cell":Vector2i(spot.x,spot.y),"refund":excess}
	var changed_grids: Array[GridInventory] = [dest]
	if incoming != null:
		origin.remove_by_uid(incoming.uid,false)
		gear.sockets[slot] = incoming.to_dict()
		if origin != dest: changed_grids.append(origin)
	else:
		gear.sockets.erase(slot)
	dest.place_instance(removed,spot.x,spot.y,spot.rot,false)
	if excess > 0:
		for grid in store_returned_rounds(mag.ammo_id,refund.returns,take_magazine_rounds(mag,excess),false):
			if grid not in changed_grids: changed_grids.append(grid)
	for grid in changed_grids: grid.changed.emit()
	state_changed.emit()
	var message := "已替换 · 旧配件已回背包" if incoming != null else "已卸下%s" % str(ItemDB.get_item(removed.def_id).name)
	if excess > 0: message += " · 退回 %d 发" % excess
	return {"ok":true,"msg":message}


func strip_parts(gear: ItemInstance, dest: GridInventory, only_slot := "", at_home := false) -> Dictionary:
	var include_stash := at_home or dest == stash
	if not owned_gear(include_stash).has(gear) or dest not in [stash,backpack,rig_inv,safe_box]:
		return {"ok":false,"msg":"请先收取武器"}
	var slots: Array = gear.sockets.keys() if only_slot.is_empty() else [only_slot]
	if slots.is_empty() or not gear.sockets.has(slots[0]): return {"ok":false,"msg":"插槽已空"}
	if dest.free_cells() < slots.size(): return {"ok":false,"msg":"空间不足，配件仍在武器上"}
	for slot in slots:
		if not dest.accepts_def(gear.sockets[slot].def_id): return {"ok":false,"msg":"这个容器无法收纳配件"}
	var loaded := loaded_magazine(gear)
	var surplus := excess_rounds_after_removal(gear,slots)
	var refund := {}
	if surplus > 0:
		refund = plan_ammo_return(loaded.ammo_id,surplus,include_stash,dest,slots.size())
		if not refund.problem.is_empty(): return {"ok":false,"msg":refund.problem}
	var parts: Array[ItemInstance] = []
	for slot in slots:
		parts.append(ItemInstance.from_dict(gear.sockets[slot]))
		gear.sockets.erase(slot)
	if surplus > 0:
		store_returned_rounds(loaded.ammo_id,refund.returns,take_magazine_rounds(loaded,surplus))
	for part in parts: dest.try_place_instance_auto(part)
	state_changed.emit()
	return {"ok":true,"msg":"已拆下 %d 件配件" % slots.size() + (" · 退回 %d 发" % surplus if surplus > 0 else "")}


func reforge_cost(item: ItemInstance, master: bool) -> int:
	if not master and Journal.smith_final_blow(): return 0
	var base := (150 if master else 55) + ItemDB.get_item_rarity(item.def_id) * (35 if master else 15)
	return base - Journal.perk("smith")*4


func reforge_material(master: bool) -> String:
	if not master: return "ore_iron"
	if count_all_owned("ore_bloodstone") == 0 and count_all_owned("harvest_shade") > 0:
		return "harvest_shade"
	return "ore_bloodstone"


func reforge_gear(item: ItemInstance, master: bool) -> Dictionary:
	if not owned_gear().has(item): return {"ok":false,"msg":"请先收取装备"}
	var cost := reforge_cost(item, master)
	var ore := reforge_material(master)
	if gold < cost or count_all_owned(ore) < 1: return {"ok":false,"msg":"钱币或矿石不足"}
	var before := to_save_dict()
	var rng := RandomNumberGenerator.new()
	var roll := rng.randf()
	var grade := (5 if roll < 0.14 else (4 if roll < 0.74 else 3)) if master else (4 if roll < 0.08 else (3 if roll < 0.45 else 2))
	if master: grade = maxi(grade,item.quality)
	if item.forge_value_limit < 0:
		item.forge_value_limit = item.unit_value()
		for part: Dictionary in item.sockets.values():
			item.forge_value_limit -= int(GearCraft.PARTS[part.def_id][4])
	item.roll_gear(grade, rng)
	consume_any_owned(ore,1)
	if cost>0:
		EstateBusiness.ledger(-cost,"装备重铸",false)
		add_gold(-cost)
	record_quest_progress("reforge",1)
	if not SaveSystem.save_game():
		load_save_dict(before)
		return {"ok":false,"msg":"未能保存，词条和材料已恢复"}
	hp = mini(hp,get_max_hp())
	state_changed.emit()
	return {"ok":true,"msg":"重铸完成 · %s" % ItemDB.grade_name(grade,ItemDB.get_item(item.def_id).cat)}


func _restore_legacy_parts(records: Dictionary) -> void:
	var owned := owned_gear()
	owned.append_array(home_parcels)
	for weapon_id: String in records:
		var gear: ItemInstance
		for item in owned:
			if item.def_id == weapon_id:
				gear = item
				break
		var def := ItemDB.get_item(weapon_id)
		if not records[weapon_id] is Array: continue
		for old: String in records[weapon_id]:
			var id := GearCraft.legacy_part(old,def)
			if id.is_empty(): continue
			var part := ItemInstance.create(id)
			var slot: String = GearCraft.PARTS[id][1]
			if gear != null and slot in GearCraft.sockets_for(def) and not gear.sockets.has(slot):
				gear.sockets[slot] = part.to_dict()
			else: store_at_home(part)


func owned_grids(include_stash := true, attach_empty_cases := true) -> Array[GridInventory]:
	var grids: Array[GridInventory] = [backpack, rig_inv, safe_box]
	if include_stash: grids.append_array(StashCases.storage_grids(stash, attach_empty_cases))
	return grids


func relief_status() -> String:
	if relief_day == day: return "今日已领取"
	if gold >= 80: return "持币低于 8\ued02 可领"
	for item: ItemInstance in stash.items + home_parcels:
		if ItemDB.get_item(item.def_id).get("cat") == "weapon" and item.durability != 0: return "仓库仍有可用武器"
	return ""


func claim_miner_relief() -> Dictionary:
	var reason := relief_status()
	if not reason.is_empty(): return {"ok":false,"msg":reason}
	var before := to_save_dict()
	relief_day = day
	var available := {}
	var stock: Array = equip_slots.values() + home_parcels
	for grid in owned_grids(): stock.append_array(grid.items)
	for item: ItemInstance in stock:
		if item != null and item.durability != 0:
			available[item.def_id] = int(available.get(item.def_id, 0)) + item.count
	for slot: String in ["primary","pickaxe"]:
		var id := "wpn_shortsword" if slot == "primary" else "pick_relief_iron"
		if available.has(id): continue
		if equip_slots.get(slot) == null: equip_item_by_id(slot,id,true)
		else: deliver_home_supply(id,1,backpack,true)
	for entry in [["item_torch",8],["med_bandage",2]]:
		var id: String = entry[0]
		var target: int = entry[1]
		_pack_stored_supply(id, target - count_carried_item(id), StashCases.storage_grids(stash), [backpack, rig_inv])
		var need := maxi(0, target - int(available.get(id, 0)))
		if need > 0: deliver_home_supply(id, need, backpack)
	state_changed.emit()
	var message := "巴林已按现有物资补齐救急装，随身放不下的物资寄回仓库。"
	if not SaveSystem.save_game():
		load_save_dict(before)
		return {"ok":false,"msg":"未能保存，请重试"}
	return {"ok":true,"msg":message}


func buy_stash_case(id: String) -> Dictionary:
	if not StashCases.TYPES.has(id): return {"ok":false,"msg":"请选择收纳箱"}
	var price: int = StashCases.TYPES[id].price
	if gold < price: return {"ok":false,"msg":"钱币不足"}
	var item := ItemInstance.create(id)
	if not stash.try_place_instance_auto(item): return {"ok":false,"msg":"仓库没有可摆放箱体的连续空位"}
	EstateBusiness.ledger(-price,"仓库扩建",false)
	add_gold(-price)
	return {"ok":true,"msg":"收纳箱已放入仓库","item":item}


func count_all_owned(def_id: String) -> int:
	var amount := count_carried_item(def_id)
	for grid in StashCases.storage_grids(stash,false): amount += grid.count_def(def_id,true)
	return amount


func consume_any_owned(def_id: String, amount: int) -> int:
	var got: int = consume_carried_item(def_id, amount)
	for grid in StashCases.storage_grids(stash,false):
		if got >= amount: break
		got += grid.consume_def(def_id, amount - got,true,{},FirstDay.protected_uid(def_id))
	return got


const ORE_RECIPES := {
	"recover_gland": {"out":"pot_feather", "qty":1, "ores":{"harvest_gland":2}},
	"recover_resin": {"out":"med_bandage", "qty":1, "ores":{"harvest_resin":1}},
	"recover_pinion": {"out":"item_lockpick", "qty":1, "ores":{"harvest_pinion":1}},
	"recover_silk": {"out":"item_rope", "qty":4, "ores":{"harvest_silk":1}},
	"recover_ivory": {"out":"med_splint", "qty":1, "ores":{"harvest_ivory":2}},
	"recover_jaw": {"out":"ore_iron", "qty":1, "ores":{"harvest_jaw":1}},
	"recover_sac": {"out":"med_antidote", "qty":1, "ores":{"harvest_sac":2}},
	"recover_lens": {"out":"ore_mithril", "qty":1, "ores":{"harvest_lens":3}},
	"recover_plate": {"out":"ore_iron", "qty":1, "ores":{"harvest_plate":2}},
	"recover_pact": {"out":"ore_bloodstone", "qty":1, "ores":{"harvest_pact":3}},
	"recover_heart": {"out":"ore_iron", "qty":2, "ores":{"harvest_heart":1}},
	"forge_pommel":{"out":"mod_lead_pommel","qty":1,"ores":{"ore_iron":2}},
	"forge_string":{"out":"mod_shadow_string","qty":1,"ores":{"ore_iron":1,"ore_mithril":1}},
	"forge_shroud":{"out":"mod_brass_shroud","qty":1,"ores":{"ore_copper":3,"ore_mithril":1}},
	"craft_lockpick": {"out": "item_lockpick", "qty": 2, "ores": {"ore_iron": 1}},
	"craft_bomb": {"out": "item_bomb", "qty": 2, "ores": {"ore_copper": 2}},
	"craft_ap_ammo": {"out": "ammo_silver_ap", "qty": 15, "ores": {"ore_iron": 1, "ore_mithril": 1}},
	"craft_elixir": {"out": "pot_crimson_elixir", "qty": 2, "ores": {"ore_bloodstone": 1}},
	"craft_rope": {"out": "item_rope", "qty": 10, "ores": {"ore_copper": 1}},
	"foundry_type": {"out":"ammo_lead", "qty":18, "ores":{"find_printer_slug":1}},
	"riveted_pommel": {"out":"mod_lead_pommel", "qty":1, "ores":{"find_rail_spike":2, "find_washer_stack":2}},
	"wrapped_grip": {"out":"mod_silver_wrap", "qty":1, "ores":{"find_suture_bobbin":1, "ore_mithril":1}},
	"washed_gauze": {"out":"med_bandage", "qty":3, "ores":{"find_gauze_roll":1, "find_locker_soap":1}},
}


func missing_material(needs: Dictionary) -> String:
	for id: String in needs:
		var have := count_all_owned(id)
		if have < int(needs[id]):
			return "%s　%d/%d" % [ItemDB.get_item(id).name, have, needs[id]]
	return ""


func collectible_uses(id: String, compact := false) -> String:
	var uses := PackedStringArray()
	if EstateCollection.AURAS.has(id):
		var aura: String = EstateCollection.AURAS[id].label
		uses.append("陈列 · " + aura.get_slice(" · ", 1) if compact else "主宅陈列 · " + aura)
	for recipe: Dictionary in ORE_RECIPES.values():
		if recipe.ores.has(id): uses.append("制作" + str(ItemDB.get_item(recipe.out).name))
	for trade: Dictionary in EstateCollection.BARTERS.values():
		if trade.needs.has(id): uses.append("换取" + str(ItemDB.get_item(trade.out).name))
	for kit: Dictionary in EstateCollection.ROOM_MATERIALS.values():
		if kit.needs.has(id):
			uses.append("木作行扩建抵料")
			break
	for q in active_quests:
		if q.get("item") == id and not q.claimed: uses.append("待交付 · " + str(q.title))
	for q: Dictionary in contracts.values():
		if q.item == id and not q.claimed:
			uses.append("%s委托 · 交付 %d 件" % [Contracts.NAMES[q.merchant],q.target])
	var favorite: String = ItemDB.get_item(id).get("fav_girl", "")
	if not favorite.is_empty() and favorite != "any":
		uses.append(str(ItemDB.get_girl(favorite).name) + "喜爱")
	return ("\n" if compact else "　/　").join(uses)


func _take_materials(needs: Dictionary) -> void:
	for id: String in needs:
		consume_any_owned(id, int(needs[id]))


func trade_collectibles(merchant: String, offer_id: String) -> Dictionary:
	var offer: Dictionary = EstateCollection.BARTERS.get(offer_id, {})
	if offer.get("merchant", "") != merchant or offer.is_empty():
		return {"ok":false, "msg":"该柜台没有这项交换"}
	var missing := missing_material(offer.needs)
	if not missing.is_empty(): return {"ok":false, "msg":"缺少 " + missing}
	_take_materials(offer.needs)
	deliver_home_supply(offer.out, offer.qty, backpack)
	state_changed.emit()
	return {"ok":true, "msg":"已换取 %s ×%d" % [ItemDB.get_item(offer.out).name, offer.qty]}


func craft_supply_from_ores(recipe_id: String) -> Dictionary:
	var rec: Dictionary = ORE_RECIPES.get(recipe_id, {})
	if rec.is_empty(): return {"ok": false, "msg": "未知配方"}
	var missing := missing_material(rec.ores)
	if not missing.is_empty(): return {"ok":false, "msg":"缺少 " + missing}
	_take_materials(rec.ores)
	deliver_home_supply(str(rec["out"]), int(rec["qty"]), backpack)
	state_changed.emit()
	return {"ok": true, "msg": "已制成%s ×%d" % [ItemDB.get_item(rec.out).name, rec.qty]}


# ==============================================================================
# 商人悬赏委托任务板
# ==============================================================================
func _roll_daily_quests() -> void:
	# The mine trip advances the day. A promised delivery must still be there on return.
	var delivery := EstateCollection.delivery(0)
	var earned: Array[Dictionary] = []
	for prior in active_quests:
		# Work done underground cannot be handed in until the next morning.
		# A previously earned claim also survives a later unsuccessful outing.
		if prior.get("qtype")!="delivery" and not prior.claimed and int(prior.progress)>=int(prior.target):
			if prior.get("payable",false) or last_raid_report.get("extracted",false):
				prior.payable = true
				earned.append(prior)
		if prior.get("qtype") == "delivery":
			delivery = EstateCollection.delivery(int(prior.get("order", 0)) + 1) if prior.claimed else prior
			break
	var pool: Array[Dictionary] = [
		{"id": "q_kill", "merchant": "smith", "title": "清理地底怪物", "qtype": "kill_mobs", "target": 4, "progress": 0, "reward_gold": 180, "reward_item": "ammo_silver_ap", "claimed": false},
		{"id": "q_loot", "merchant": "furniture", "title": "深度容器搜刮", "qtype": "open_containers", "target": 3, "progress": 0, "reward_gold": 200, "reward_item": "key_dungeon_gold", "claimed": false},
		{"id": "q_mine", "merchant": "alchemy", "title": "采集地底矿脉", "qtype": "mine_ores", "target": 5, "progress": 0, "reward_gold": 160, "reward_item": "item_lockpick", "claimed": false},
		{"id": "q_depth", "merchant": "smith", "title": "下探至中层 65m", "qtype": "reach_depth", "target": 65, "progress": 0, "reward_gold": 260, "reward_item": "key_dungeon_gold", "claimed": false},
		{"id": "q_boss", "merchant": "alchemy", "title": "讨伐矿渊强敌或守坛骑士", "qtype": "kill_boss", "target": 1, "progress": 0, "reward_gold": 420, "reward_item": "key_crimson_red", "claimed": false},
	]
	active_quests.clear()
	active_quests.append_array(earned)
	for i in pool.size():
		if active_quests.size()>=2: break
		var next := pool[(day+i)%pool.size()]
		if earned.any(func(q): return q.id==next.id): continue
		active_quests.append(next.duplicate(true))
	active_quests.append(delivery)


func quest_progress(q: Dictionary) -> int:
	if q.get("qtype") == "delivery" and not q.claimed:
		return Journal.stock(q.item,int(q.target))
	return int(q.progress)


func record_quest_progress(qtype: String, amount: int, is_max_mode: bool = false) -> void:
	if qtype == "delivery": return
	if qtype=="reach_depth": raid_run_buffs.journal_depth=maxi(amount,int(raid_run_buffs.get("journal_depth",0)))
	if qtype in ["reforge","mine_ores","kill_mobs","kill:bat","kill:slime","open_containers"]:
		Journal.earn(qtype,amount)
	var changed: bool = false
	for q: Dictionary in active_quests + contracts.values():
		if bool(q.get("claimed", false)) or str(q.get("qtype", "")) != qtype or int(q.progress) >= int(q.target):
			continue
		if is_max_mode:
			if amount > int(q["progress"]):
				q["progress"] = mini(int(q["target"]), amount)
				changed = true
		else:
			q["progress"] = mini(int(q["target"]), int(q["progress"]) + amount)
			changed = true
	if changed:
		state_changed.emit()


func claim_contract(key: String, cycle: int) -> Dictionary:
	var q: Dictionary = contracts.get(key,{})
	if q.is_empty() or int(q.cycle) != cycle or q.claimed or quest_progress(q) < int(q.target):
		return {"ok":false,"msg":"委托尚未完成或已经交付"}
	var before := to_save_dict()
	var receipt := Journal.contract_reward(q)
	q.claimed = true
	q.claimed_day = day
	if journal.pinned==key: journal.pinned=""
	q.progress = q.target
	if q.qtype == "delivery" and Journal.stock(q.item, q.target,true) != int(q.target):
		load_save_dict(before)
		return {"ok":false,"msg":"交付材料不足"}
	merchant_spent[q.merchant] = int(merchant_spent.get(q.merchant,0)) + int(q.rep)
	if not SaveSystem.save_game():
		load_save_dict(before)
		return {"ok":false,"msg":"存档失败，委托已保留"}
	state_changed.emit()
	return {"ok":true,"msg":receipt}


func ready_bounties() -> Array[int]:
	var ready: Array[int] = []
	for i in active_quests.size():
		var q := active_quests[i]
		if q.get("payable",false) and not q.claimed and q.qtype!="delivery" and quest_progress(q)>=int(q.target):
			ready.append(i)
	return ready


func claim_quest_reward(q_idx: int) -> Dictionary:
	return _claim_bounties([q_idx])


func claim_return_bounties() -> Dictionary:
	return _claim_bounties(ready_bounties())


func _claim_bounties(indices: Array[int]) -> Dictionary:
	if indices.is_empty(): return {"ok":false,"msg":"奖励已领取"}
	var before := to_save_dict()
	var result := {}
	for index in indices:
		result = _grant_bounty(index)
		if not result.ok:
			load_save_dict(before)
			return result
	if not SaveSystem.save_game():
		load_save_dict(before)
		return {"ok":false,"msg":"存档写入失败，请重试"}
	return result


func _grant_bounty(q_idx: int) -> Dictionary:
	if q_idx < 0 or q_idx >= active_quests.size(): return {"ok": false, "msg": "无效委托"}
	var q: Dictionary = active_quests[q_idx]
	if bool(q.get("claimed", false)): return {"ok": false, "msg": "奖励已领取"}
	if quest_progress(q) < int(q.target): return {"ok": false, "msg": "委托进度尚未完成"}
	q["claimed"] = true
	if journal.pinned=="bounty"+str(q_idx): journal.pinned=""
	if q.get("qtype") == "delivery":
		if Journal.stock(q.item,int(q.target),true)!=int(q.target):
			return {"ok":false,"msg":"交付材料不足"}
		q.progress = q.target
	var rg: int = int(q["reward_gold"])
	EstateBusiness.ledger(rg,"委托赏金")
	add_gold(rg)
	add_merchant_spent(str(q["merchant"]), rg)
	var ritem: String = str(q.get("reward_item", ""))
	if ritem != "":
		var qty: int = 12 if str(ItemDB.get_item(ritem).get("cat", "")) == "ammo" else (2 if ritem == "item_lockpick" else 1)
		deliver_home_supply(ritem, qty, backpack)
	state_changed.emit()
	return {"ok": true, "msg": "委托完成！获得 +%s 与【%s】！" % [format_money(rg), str(ItemDB.get_item(ritem).get("name", ""))]}


# ==============================================================================
# 怪物娘每日家园生产协助、大红陈列架、图鉴与一键补给预设
# ==============================================================================
func claim_girl_daily_assist(girl_id: String) -> Dictionary:
	var gs: Dictionary = girls_state.get(girl_id, {})
	if str(gs.get("status", "")) != "settled":
		return {"ok": false, "msg": "邀请她入住客房后，每天可领取一次协助。"}
	if bool(gs.get("assist_claimed_today", false)):
		return {"ok": false, "msg": "今日协助已领，明天再来。"}
	gs["assist_claimed_today"] = true
	var r_ev: Dictionary = evaluate_room(int(gs.get("lair_idx", -1)))
	var mult: int = 2 if int(r_ev.get("stars", 0)) >= 5 else 1
	var star_tag: String = "五星房间 · 协助加倍　" if mult == 2 else ""
	var msg: String = ""
	if girl_id == "vivian":
		blood_feast_hp_bonus = 15 * mult
		hp = get_max_hp()
		deliver_home_supply("pot_heal", 1 * mult, backpack)
		msg = "%s薇薇安 · 今日生命上限 +%d，猩红愈合药剂 ×%d" % [star_tag, blood_feast_hp_bonus, mult]
	elif girl_id == "arachne":
		deliver_home_supply("item_lockpick", 2 * mult, rig_inv, true)
		deliver_home_supply("med_bandage", 1 * mult, rig_inv)
		msg = "%s阿拉克涅 · 秘银开锁器具 ×%d，粗麻止血绷带 ×%d" % [star_tag, 2 * mult, mult]
	elif girl_id == "luna":
		deliver_home_supply("pot_crimson_elixir", 1 * mult, backpack)
		deliver_home_supply("med_antidote", 1 * mult, backpack)
		msg = "%s露娜 · 浓缩血髓合剂 ×%d，草药清毒剂 ×%d" % [star_tag, mult, mult]
	elif girl_id == "ignis":
		for k in ["helmet", "armor", "legs"]:
			var inst: ItemInstance = equip_slots.get(k)
			if inst != null and inst.get_max_durability() > 0.0:
				inst.durability = inst.get_max_durability()
		deliver_home_supply("ore_gold", 2 * mult, backpack)
		msg = "%s伊格妮丝 · 已免费修好穿戴的护甲，古脉金矿 ×%d" % [star_tag, 2 * mult]
	elif girl_id == "celine":
		divination_active_today = true
		deliver_home_supply("med_splint", 1 * mult, rig_inv)
		msg = "%s赛琳 · 今晚地图标出未埋藏的高级箱、锁箱和密室宝箱。橡木正骨夹板 ×%d" % [star_tag, mult]
	state_changed.emit()
	return {"ok": true, "msg": msg, "doubled": mult == 2}


## 将深渊摸出的 T4~T6 珍宝/大红直接转化为奢华家具放入装修背包！
func convert_relic_to_furniture(relic_item_id: String) -> Dictionary:
	var target_fid := ItemDB.furnishing_for_relic(relic_item_id)
	if target_fid == "":
		return {"ok": false, "msg": "该物品无法转化为奢华家具"}
	if count_all_owned(relic_item_id) <= 0:
		return {"ok": false, "msg": "背包与仓库中没有该赤红秘宝"}
	consume_any_owned(relic_item_id, 1)
	furniture_bag[target_fid] = int(furniture_bag.get(target_fid, 0)) + 1
	furniture_changed.emit()
	state_changed.emit()
	return {"ok": true, "furn_id": target_fid, "msg": "已将【%s】精工装裱为【%s】，已收入家具箱。" % [
		str(ItemDB.get_item(relic_item_id).get("name", "")),
		str(ItemDB.get_furniture(target_fid).get("name", ""))
	]}


## 每位住客每日可约会一次。
func trigger_furniture_date(girl_id: String, good_choice: bool = true) -> Dictionary:
	var gs: Dictionary = girls_state.get(girl_id, {})
	if str(gs.get("status", "")) != "settled":
		return {"ok": false, "msg": "邀请她入住客房后才能约会。"}
	if bool(gs.get("dated_today", false)):
		return {"ok": false, "msg": "今天已经约会过了。"}
	var ev: Dictionary = evaluate_room(int(gs.get("lair_idx", -1)))
	if not bool(ev.get("has_interactive", false)):
		return {"ok": false, "msg": "在她房里摆一件互动陈设就能约会。藏酒柜、梳妆镜、壁炉或星图圆桌都行。"}
	gs["dated_today"] = true
	var gain: int = 8 if good_choice else 4
	gs["affection"] = int(gs.get("affection", 0)) + gain
	var buff_txt: String = ""
	if good_choice:
		if girl_id == "vivian":
			date_bonuses["speed_bonus"] = float(date_bonuses.get("speed_bonus", 0.0)) + 0.10
			buff_txt = "今晚深渊移速 +10%"
		elif girl_id == "ignis":
			date_bonuses["mine_bonus"] = float(date_bonuses.get("mine_bonus", 0.0)) + 0.25
			buff_txt = "今晚挖矿提速 +25%"
		else:
			date_bonuses["pen_bonus"] = int(date_bonuses.get("pen_bonus", 0)) + 1
			buff_txt = "今晚全攻击穿甲 +1"
	var reward := _check_tier_reward(girl_id)
	romance_changed.emit(girl_id)
	state_changed.emit()
	var message := "好感 +%d" % gain + (" · " + buff_txt if not buff_txt.is_empty() else "")
	return {"ok":true,"gain":gain,"msg":message+("\n"+reward if not reward.is_empty() else "")}


## 双契约共鸣：当任意怪物娘达 Lv.4 永夜誓约(800好感)时，可同时激活副契约！
func can_use_dual_pact() -> bool:
	for gid in girls_state.keys():
		if get_affection_tier(str(gid)) >= 4:
			return true
	return false


func set_secondary_partner(girl_id: String) -> Dictionary:
	if not can_use_dual_pact():
		return {"ok": false, "msg": "需至少有 1 位同伴达到 4 阶【永夜誓约】（800 好感）才可解锁双契约共鸣！"}
	if girl_id == active_partner_id:
		return {"ok": false, "msg": "她已经是主契约同伴。"}
	if not bool(girls_state.get(girl_id, {}).get("pact_unlocked", false)):
		return {"ok": false, "msg": "还没和她缔结契约。"}
	secondary_partner_id = girl_id
	_refresh_container_capacities()
	state_changed.emit()
	return {"ok": true, "msg": "★ 双契约共鸣已激活：主契约【%s】+ 副契约【%s】同时生效！" % [
		str(ItemDB.get_girl(active_partner_id).get("name", "")),
		str(ItemDB.get_girl(secondary_partner_id).get("name", ""))
	]}


func has_partner_active(girl_id: String) -> bool:
	return active_partner_id == girl_id or (secondary_partner_id == girl_id and can_use_dual_pact())


func exhibit_stock() -> Dictionary:
	var stock := {}
	var exhibits := EstateCollection.exhibit_ids()
	for grid in owned_grids(true, false):
		for item in grid.items:
			if FirstDay.reserved(item) or not item.searched or item.count <= 0 or item.def_id not in exhibits: continue
			var entry: Dictionary = stock.get_or_add(item.def_id, {"count":0, "item":item, "grid":grid})
			entry.count += item.count
			if entry.item.insured and not item.insured:
				entry.item = item
				entry.grid = grid
	return stock


func mount_trophy_to_pedestal(def_id: String) -> Dictionary:
	if def_id not in EstateCollection.AURAS and def_id not in EstateCollection.OTHER_EXHIBITS:
		return {"ok":false, "msg":"这件藏品不属于主宅陈列架"}
	if displayed_trophies.has(def_id):
		return {"ok": false, "msg": "该绝密珍品已在展示架陈列！"}
	var entry: Dictionary = exhibit_stock().get(def_id, {})
	if entry.is_empty(): return {"ok":false, "msg":"带回已鉴定的实物后即可上架"}
	var item: ItemInstance = entry.item
	var grid: GridInventory = entry.grid
	var index := grid.items.find(item)
	var basis := item.cost_basis
	var found := item.take_units(1)
	if item.count == 0: grid.items.remove_at(index)
	var known: Variant = discovered_items.get(def_id)
	displayed_trophies.append(def_id)
	discovered_items[def_id] = true
	if not SaveSystem.save_game():
		displayed_trophies.erase(def_id)
		if known == null: discovered_items.erase(def_id)
		else: discovered_items[def_id] = known
		if item.count == 0: grid.items.insert(index, item)
		item.count += 1
		item.cost_basis = basis
		item.raid_count += found
		return {"ok":false, "msg":"存档写入失败，藏品已保留，可重新上架"}
	grid.changed.emit()
	state_changed.emit()
	furniture_changed.emit()
	var message := "已陈列 %s" % ItemDB.get_item(def_id).name
	if EstateCollection.AURAS.has(def_id):
		message += "　" + str(EstateCollection.AURAS[def_id].label)
	elif def_id == FirstDay.EGG: message += "　" + EstateCollection.EGG_EFFECT
	return {"ok":true, "msg":message}


func discover_item(def_id: String) -> void:
	if def_id != "" and not discovered_items.has(def_id):
		discovered_items[def_id] = true


func discover_mob(kind: String) -> void:
	if kind != "" and not discovered_mobs.has(kind):
		discovered_mobs[kind] = true


const RESTOCK_TARGETS: Array[Dictionary] = [
	{"id": "equipped_ammo", "want": 60, "dest": "rig"},
	{"id": "item_lockpick", "want": 4, "dest": "rig"},
	{"id": "pot_heal", "want": 2, "dest": "bp"},
	{"id": "med_bandage", "want": 4, "dest": "bp"},
	{"id": "med_splint", "want": 1, "dest": "bp"},
	{"id": "item_torch", "want": 15, "dest": "bp"},
	{"id": "item_platform", "want": 15, "dest": "bp"},
]


func stash_rows() -> int:
	return int(STASH_ROWS[stash_level]) + int(business.get("facilities",{}).get("workshop",0)) + (2 if museum_collection.size() >= MUSEUM_STASH else 0)


func upgrade_stash() -> bool:
	if stash_level >= STASH_UPGRADE_COSTS.size() or gold < STASH_UPGRADE_COSTS[stash_level]:
		return false
	var cost: int = STASH_UPGRADE_COSTS[stash_level]
	stash_level += 1
	stash.resize_grid(10, stash_rows())
	EstateBusiness.ledger(-cost,"仓库扩建",false)
	add_gold(-cost)
	return true


func _supply_ammo(slot: String) -> String:
	var weapon: ItemInstance = equip_slots.get(slot)
	var kinds := ItemDB.ammunition(weapon)
	if kinds.is_empty(): return ""
	var mag := primary_mag if slot == "primary" else secondary_mag
	var id := str(mag.get("ammo_id",""))
	return id if id in kinds else ItemDB.default_ammo(weapon)


func restock_item_id(entry: Dictionary) -> String:
	if entry.id != "equipped_ammo": return str(entry.id)
	var main := _supply_ammo("primary")
	return main if not main.is_empty() else _supply_ammo("secondary")


func restock_entries() -> Array[Dictionary]:
	# Resolve both hands once. Two bows share the same target and never double the quote.
	var supplies: Array[Dictionary] = RESTOCK_TARGETS.slice(1)
	var ammo := RESTOCK_TARGETS[0]
	var main := restock_item_id(ammo)
	var other := _supply_ammo("secondary")
	if not other.is_empty() and other != main:
		supplies.push_front({"id":other,"want":ammo.want,"dest":ammo.dest})
	if not main.is_empty():
		supplies.push_front({"id":main,"want":ammo.want,"dest":ammo.dest})
	return supplies


# A full expedition load is expensive to replace after an early wipe.
# Only change untouched defaults. A player-entered zero still means skip.
const STARTER_SUPPLIES := {"ammo_lead":18,"ammo_arrow":18,"ammo_bolt":18,
	"ammo_silver_ap":6,"ammo_abyss_tungsten":2,"item_lockpick":1,
	"pot_heal":1,"med_bandage":2,"med_splint":1,"item_torch":5,"item_platform":4}

const SECOND_SUPPLIES := {"ammo_lead":24,"ammo_arrow":24,"ammo_bolt":24,"item_lockpick":2,
	"pot_heal":1,"med_bandage":2,"med_splint":1,"item_torch":6,"item_platform":6}


func restock_amount(entry: Dictionary) -> int:
	var id := restock_item_id(entry)
	if restock_targets.has(id): return int(restock_targets[id])
	if day>=2 and (day<=30 or (day<=35 and int(business.get("arrears",0))>0)):
		return int(STARTER_SUPPLIES.get(id,entry.want))
	if day>=31 and id in ["ammo_silver_ap","ammo_abyss_tungsten"]: return int(STARTER_SUPPLIES[id])
	if day>=31 and (day<=60 or (day<=65 and int(business.get("arrears",0))>0)):
		return int(SECOND_SUPPLIES.get(id,STARTER_SUPPLIES.get(id,entry.want)))
	return int(entry.want)


func _pack_stored_supply(id: String, qty: int, stores: Array[GridInventory], bags: Array[GridInventory]) -> int:
	var taken := 0
	for store in stores:
		for stock: ItemInstance in store.items.duplicate():
			if stock.def_id != id or not stock.searched: continue
			for bag in bags:
				if taken >= qty: return taken
				taken += store.transfer_to(stock, bag, qty - taken)
	return taken


func restock_carried(id: String, rig: GridInventory, pack: GridInventory) -> int:
	var available := rig.count_def(id,true) + pack.count_def(id,true)
	if ItemDB.get_item(id).get("cat") == "ammo": return available
	return available + safe_box.count_def(id,true) + keychain.count_def(id,true)


# Keep the selected reserve on the character. Deposit only unprotected, identified
# supplies, using the same chest/warehouse rules for both the preview and receipt.
func _stow_surplus(entries: Array[Dictionary], storage: GridInventory, rig: GridInventory, pack: GridInventory) -> Dictionary:
	var result := {"returned":0,"kept":0}
	if not restock_unload: return result
	for entry in entries:
		var goal := restock_amount(entry)
		if goal<=0: continue
		var id := str(entry.id)
		var excess := restock_carried(id,rig,pack)-goal
		if excess<=0: continue
		for bag: GridInventory in [pack,rig]:
			for item: ItemInstance in bag.items.duplicate():
				if excess<=0: break
				if item.def_id!=id or not item.searched or item.insured or item.issued: continue
				var qty := mini(item.count,excess)
				var plan := StashCases.delivery_plan(storage,item,qty)
				var moved := StashCases.deliver(bag,item,storage,plan)
				result.returned+=moved
				result.kept+=qty-moved
				excess-=qty
	return result


func _restock(storage: GridInventory, rig: GridInventory, pack: GridInventory) -> Dictionary:
	var entries := restock_entries()
	var surplus := _stow_surplus(entries,storage,rig,pack)
	var stock_grids := StashCases.storage_grids(storage)
	var budget := gold
	var discount := float(get_accessory_modifiers().shop_discount)
	var stocked := 0
	var purchased := 0
	var lines := {}
	var missing := 0
	# Pack owned supplies first so purchased goods cannot take their last free cells.
	for buy in [false, true]:
		for entry in entries:
			var id := str(entry.id)
			var carried := restock_carried(id,rig,pack)
			var need := maxi(0, restock_amount(entry) - carried)
			if need == 0: continue
			var bags: Array[GridInventory] = [pack]
			if entry.dest == "rig": bags.push_front(rig)
			if buy:
				var price := maxi(1, roundi(float(ItemDB.get_item(id).get("price", 1)) * (1.0 - discount)))
				var allowed := mini(need, floori(float(budget) / price))
				var remaining := allowed
				if allowed>0:
					var goods := ItemInstance.create(id,allowed)
					goods.cost_basis = allowed*price
					for bag in bags:
						if bag.try_place_instance_auto(goods):
							remaining = 0
							break
						remaining = goods.count
				var bought := allowed - remaining
				var line: Vector3i=lines.get(id,Vector3i.ZERO)
				lines[id]=Vector3i(line.x,bought,need-bought)
				budget -= bought * price
				purchased += bought
				missing += need - bought
			else:
				var moved := _pack_stored_supply(id, need, stock_grids, bags)
				stocked += moved
				lines[id]=Vector3i(moved,0,0)
	return {"ok": stocked+purchased+int(surplus.returned)>0, "stored":stocked, "bought":purchased,"lines":lines,
		"returned":surplus.returned, "kept":surplus.kept, "cost":gold-budget, "missing":missing}


func restock_quote() -> Dictionary:
	var next_uid := ItemInstance._next_uid
	var quote := _restock(stash.copy_layout(),rig_inv.copy_layout(),backpack.copy_layout())
	ItemInstance._next_uid = next_uid
	return quote


func quick_restock_preset() -> Dictionary:
	var result := _restock(stash, rig_inv, backpack)
	if result.cost > 0:
		add_gold(-int(result.cost))
		add_merchant_spent("alchemy", result.cost)
		EstateBusiness.ledger(-int(result.cost),"出征补给",false)
	if result.returned > 0 and result.stored + result.bought > 0:
		result.msg = "已入库 %d 件 · 仓库取出 %d · 商人补购 %d · 花费 %s" % [result.returned, result.stored, result.bought, format_money(result.cost)]
	elif result.returned > 0:
		result.msg = "已入库 %d 件" % result.returned
	else:
		result.msg = "仓库取出 %d · 商人补购 %d · 花费 %s" % [result.stored, result.bought, format_money(result.cost)]
	if result.kept>0: result.msg += " · " + "随身保留 %d 件" % result.kept
	if result.missing > 0:
		result.msg += " · " + "仍缺 %d" % result.missing
	elif not result.ok and result.kept==0:
		result.msg = "常备物资已备齐"
	return result


func carrier_contents_fit(slot: String, carrier_id := "") -> bool:
	if slot != "bag" and slot != "rig":
		return true
	var grid := backpack if slot == "bag" else rig_inv
	var definition := ItemDB.get_item(carrier_id)
	var cols := int(definition.get("grid_cols", 6 if slot == "bag" else 3))
	var rows := int(definition.get("grid_rows", 5 if slot == "bag" else 2))
	if cols >= grid.cols and rows >= grid.rows:
		return true
	return grid.copy_layout().set_dimensions(cols, rows).is_empty()


func deliver_home_supply(id: String, qty: int, preferred: GridInventory, insured := false) -> void:
	var remaining := preferred.add_item_auto(id, qty, insured)
	if preferred != stash and remaining > 0:
		remaining = stash.add_item_auto(id, remaining, insured)
	var limit := int(ItemDB.get_item(id).get("max_stack", 1))
	while remaining > 0:
		var part := mini(remaining, limit)
		home_parcels.append(ItemInstance.create(id, part, insured))
		remaining -= part


func store_at_home(item: ItemInstance) -> void:
	if not stash.try_place_instance_auto(item):
		home_parcels.append(item)


func collect_home_parcels() -> int:
	var collected := 0
	for item: ItemInstance in home_parcels.duplicate():
		var before := item.count
		if stash.try_place_instance_auto(item):
			home_parcels.erase(item)
			collected += before
		else:
			collected += before - item.count
	return collected


func _refresh_container_capacities() -> Array[Dictionary]:
	var recovered: Array[Dictionary] = []
	var bag_inst: ItemInstance = equip_slots.get("bag")
	var bc: int = 6
	var br: int = 5
	if bag_inst != null:
		var bd: Dictionary = ItemDB.get_item(bag_inst.def_id)
		bc = int(bd.get("grid_cols", 6))
		br = int(bd.get("grid_rows", 5))
	var ov_b: Array[ItemInstance] = backpack.set_dimensions(bc, br)
	for it in ov_b:
		_store_carrier_overflow(it,recovered)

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
			_store_carrier_overflow(it2,recovered)

	stash.resize_grid(10, stash_rows())
	if museum_collection.size() >= MUSEUM_SAFE:
		safe_box.resize_grid(2, 3)
	if has_partner_active("luna"):
		safe_box.resize_grid(3, 2)
	var alc_lvl: int = get_merchant_level("alchemy")
	if alc_lvl >= 3:
		keychain.resize_grid(3, 3)
	elif alc_lvl >= 2:
		keychain.resize_grid(3, 2)
	return recovered


func _store_carrier_overflow(item: ItemInstance, recovered: Array[Dictionary]) -> void:
	var find := _return_line(item,0)
	if not find.is_empty(): recovered.append(find)
	item.raid_count = 0
	store_at_home(item)


func get_total_weight_kg() -> float:
	var w: float = backpack.total_weight_kg() + rig_inv.total_weight_kg() + safe_box.total_weight_kg() + keychain.total_weight_kg()
	for k in equip_slots.keys():
		var inst: ItemInstance = equip_slots[k]
		if inst != null:
			w += inst.get_weight_kg()
	return w + _magazine_weight("primary", primary_mag) + _magazine_weight("secondary", secondary_mag)


func _magazine_weight(slot: String, magazine: Dictionary) -> float:
	var gun: ItemInstance = equip_slots.get(slot)
	if gun == null: return 0.0
	var size := gun.magazine_capacity()
	var rounds := clampi(int(magazine.get("count", 0)), 0, size)
	return rounds * float(ItemDB.get_item(str(magazine.get("ammo_id", ""))).get("weight", 0.0))


func get_max_carry_kg() -> float:
	var base: float = 28.0 + float(get_accessory_modifiers()["carry_bonus"])
	if armor_cut()=="heavy" and ItemDB.get_item_rarity(equip_slots.armor.def_id)<=2: base += 2.0
	var bag_inst: ItemInstance = equip_slots.get("bag")
	if bag_inst != null:
		base += float(ItemDB.get_item(bag_inst.def_id).get("carry_bonus", 0.0))
	if has_partner_active("ignis"):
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


func get_reload_speed_mult(gun: ItemInstance = equip_slots.primary) -> float:
	var mult: float = 1.0 + float(get_accessory_modifiers()["reload_bonus"])
	var rig_inst: ItemInstance = equip_slots.get("rig")
	if rig_inst != null:
		mult += float(ItemDB.get_item(rig_inst.def_id).get("reload_bonus", 0.0))
	if gun != null: mult *= 1 + gun.bonus("quick") * 0.01
	return mult


func get_helmet_light_bonus() -> float:
	var b: float = float(get_accessory_modifiers()["light_bonus"])
	var h: ItemInstance = equip_slots.get("helmet")
	if h != null and h.durability>0:
		b += float(ItemDB.get_item(h.def_id).get("light_bonus", 0.0))
	return b


const ARMOR_SHARE := {"armor":0.5,"helmet":0.25,"legs":0.25}
const ARMOR_HIGH := {"armor":0.4,"helmet":0.5,"legs":0.1}
const ARMOR_LOW := {"armor":0.35,"helmet":0.1,"legs":0.55}
const ARMOR_LABELS := {"armor":"身甲","helmet":"头盔","legs":"腿甲"}


func get_armor_protection() -> Dictionary:
	var mods := get_accessory_modifiers()
	var bonus := int(mods.armor_class_bonus)
	var score := 0.0
	var current := 0.0
	var capacity := 0.0
	var coverage := {}
	for key in ARMOR_SHARE:
		var part: ItemInstance = equip_slots.get(key)
		var remaining := maxf(0.0,part.durability) if part != null else 0.0
		var cap := part.get_max_durability() if part != null else 0.0
		var grade := 0
		if remaining>0 and cap>0:
			grade = int(ItemDB.get_item(part.def_id).get("armor_class",0))
			if grade>0: grade = clampi(grade+bonus,0,7)
			score += grade*float(ARMOR_SHARE[key])*clampf(remaining/cap,0.0,1.0)
		coverage[key] = {"grade":grade,"cur":remaining,"cap":cap}
		current += remaining
		capacity += cap
	return {"armor_class":roundi(score),"rating":score,"cur_dur":current,"max_dur":capacity,"coverage":coverage,
		"wear":mods.armor_wear_mult, "chest_wear":mods.chest_wear_mult}


# A body-wide hit samples the same incoming attack against each piece separately.
# Missing gear keeps its unprotected share. Resolve shields, effects and HP only once.
func resolve_armor_hit(protection: Dictionary, raw: float, wear: float, pen: int, rank: int, distribution := ARMOR_SHARE) -> Dictionary:
	var total := 0.0
	var guarded := 0.0
	var losses := {}
	for key in ARMOR_SHARE:
		var zone: Dictionary = protection.coverage[key]
		var share: float = distribution[key]
		var hit := ItemDB.ranked_hit(raw,wear,pen,int(zone.grade),zone.cur,zone.cap,rank,0)
		total += float(hit.flesh_dmg)*share
		losses[key] = float(hit.armor_wear)*share*float(protection.wear)
		if hit.outcome == "block": guarded += share
	losses.armor *= float(protection.chest_wear)
	return {"flesh_dmg":maxi(1,roundi(total)),"wear_by_slot":losses,"outcome":"block" if guarded>=0.5 else "hit"}


func apply_armor_wear(wear: float) -> PackedStringArray:
	var losses := {}
	for key in ARMOR_SHARE: losses[key] = wear*float(ARMOR_SHARE[key])
	return apply_armor_losses(losses)


func apply_armor_losses(losses: Dictionary) -> PackedStringArray:
	var warnings := PackedStringArray()
	var changed := false
	for key in ARMOR_SHARE:
		var part: ItemInstance = equip_slots.get(key)
		var loss := float(losses.get(key,0.0))
		if part == null or part.durability <= 0.0 or loss<=0.0: continue
		var previous := part.durability
		var threshold := part.get_max_durability()*0.2
		part.durability = maxf(0.0,previous-loss*maxf(0.0,1-part.bonus("tempered")*0.01))
		changed = true
		if part.durability<=0: warnings.append(ARMOR_LABELS[key]+"破损")
		elif previous>threshold and part.durability<=threshold: warnings.append(ARMOR_LABELS[key]+"耐久低于两成")
	if changed:
		hp = mini(hp,get_max_hp())
		state_changed.emit()
	return warnings


## 统计玩家钥匙串+胸挂+背包+安全箱中的某物品总量，并优先从钥匙串与胸挂消耗
func count_carried_item(def_id: String) -> int:
	var total := keychain.count_def(def_id,true) + rig_inv.count_def(def_id,true) + backpack.count_def(def_id,true) + safe_box.count_def(def_id,true)
	if def_id == FirstDay.CORE and FirstDay.secured() and FirstDay.stage() == "auction": total -= 1
	return total


func consume_carried_item(def_id: String, amount: int = 1) -> int:
	var got := 0
	var protected_uid := FirstDay.protected_uid(def_id)
	for grid: GridInventory in [keychain,rig_inv,backpack,safe_box]:
		if got >= amount: break
		got += grid.consume_def(def_id,amount-got,true,{},protected_uid)
	return got


func consume_any_vault_key() -> String:
	for kid in ["key_miner_foreman", "key_spider_sanctum", "key_fungal_lab", "key_dungeon_gold", "key_blood_cellar"]:
		if consume_carried_item(kid, 1) > 0:
			return kid
	return ""


func count_any_vault_keys() -> int:
	var total: int = 0
	for kid in ["key_miner_foreman", "key_spider_sanctum", "key_fungal_lab", "key_dungeon_gold", "key_blood_cellar"]:
		total += count_carried_item(kid)
	return total


## Search the rig first, choosing the highest penetration available within each container.
func reload_ammo_id() -> String:
	for grid: GridInventory in [rig_inv,backpack]:
		for id: String in ItemDB.ammunition(equip_slots.primary):
			if grid.count_def(id,true) > 0: return id
	return ""


func _take_reload_rounds(rig: GridInventory, pack: GridInventory, id: String, count: int, provenance := {}) -> int:
	var from_rig := rig.consume_def(id,count,true,provenance)
	return from_rig + pack.consume_def(id,count-from_rig,true,provenance)


func reload_primary_weapon() -> Dictionary:
	var w_inst: ItemInstance = equip_slots.get("primary")
	if w_inst == null:
		return {"ok": false, "msg": "未装备武器"}
	var mag_sz := w_inst.magazine_capacity()
	if mag_sz <= 0:
		return {"ok": false, "msg": "该武器无需弹药"}
	var cur_cnt: int = int(primary_mag.get("count", 0))
	var need: int = mag_sz - cur_cnt
	if need <= 0:
		return {"ok": false, "msg": "弹匣已满"}

	var chosen := reload_ammo_id()
	if chosen == "":
		return {"ok":false,"msg":"装备袋与背包内弹药耗尽！","mark":&"empty"}

	# If switching ammo type in magazine, refund remaining old ammo back to rig/backpack
	var provenance := {"found":0}
	var old_aid: String = str(primary_mag.get("ammo_id", chosen))
	if cur_cnt > 0 and old_aid != chosen:
		var next_uid := ItemInstance._next_uid
		var rig_trial := rig_inv.copy_layout()
		var pack_trial := backpack.copy_layout()
		_take_reload_rounds(rig_trial,pack_trial,chosen,mag_sz)
		var missing := pack_trial.add_item_auto(old_aid,rig_trial.add_item_auto(old_aid,cur_cnt))
		ItemInstance._next_uid = next_uid
		if missing > 0:
			return {"ok":false,"msg":"请先腾出旧弹药的盒位","mark":&"ammo_space"}
		var loaded := _take_reload_rounds(rig_inv,backpack,chosen,mag_sz,provenance)
		var refund := plan_ammo_return(old_aid, cur_cnt, false)
		store_returned_rounds(old_aid, refund.returns, int(primary_mag.get("raid_count",0)))
		primary_mag = {"ammo_id":chosen, "count":loaded}
		if provenance.found > 0: primary_mag.raid_count = provenance.found
		state_changed.emit()
		return {"ok": true, "loaded": loaded, "ammo_id": chosen, "mag_count": loaded}

	var taken := _take_reload_rounds(rig_inv,backpack,chosen,need,provenance)
	if provenance.found > 0: primary_mag.raid_count = int(primary_mag.get("raid_count",0)) + int(provenance.found)
	primary_mag["ammo_id"] = chosen
	primary_mag["count"] = cur_cnt + taken
	state_changed.emit()
	return {"ok": true, "loaded": taken, "ammo_id": chosen, "mag_count": int(primary_mag["count"])}


## 铁匠维修所有已装备护甲/头盔/腿甲（阶梯维修费：lost_dur * (0.8 + 0.45 * tier)）
func has_starter_repair_discount(inst: ItemInstance) -> bool:
	if inst==null or not inst.insured or day<2 or day>30 or EstateBusiness.next_tax_day()!=30: return false
	if seen_ending or int(business.get("profit",0))>=EstateBusiness.FREIGHT_PROFIT_LIMIT: return false
	return inst.def_id in ["helm_leather","arm_hunter_coat","legs_t1_cloth"]


func repair_weight(inst: ItemInstance) -> int:
	if inst==null or inst.get_max_durability()<=inst.durability or inst.get_max_durability()<=0: return 0
	var rate := 0.8+0.45*maxi(1,ItemDB.get_item_rarity(inst.def_id))
	rate *= float(ArmorBagsCatalog.REPAIR.get(ItemDB.get_item(inst.def_id).get("cut",""),1.0))
	var missing := inst.get_max_durability()-inst.durability
	var retail := int(ItemDB.get_item(inst.def_id).get("price",0))
	if retail>0: rate = minf(rate, .42 * retail / inst.get_max_durability())
	var cost := maxi(1,roundi(missing*rate))
	return (cost+1)/2 if has_starter_repair_discount(inst) else cost


func equipment_service_status(repair: bool) -> String:
	if repair:
		for slot in ["helmet", "armor", "legs"]:
			if equip_slots.get(slot) != null: return "护具无需维修"
		return "未穿戴护具"
	return "已投保" if equip_slots.values().any(func(item): return item != null) else "没有可投保的装备"


func repair_terms() -> String:
	for slot in ["helmet","armor","legs"]:
		var piece: ItemInstance = equip_slots[slot]
		if has_starter_repair_discount(piece) and repair_weight(piece)>0:
			return "首季收益不足 35\ued01 时，投保的初始护甲维修半价。"
	return "修复已穿戴护甲的耐久。"


func get_repair_all_cost() -> int:
	var cost := 0
	for slot in ["helmet","armor","legs"]: cost += repair_weight(equip_slots[slot])
	var disc: float = float(get_accessory_modifiers()["repair_discount"])
	return maxi(0, int(round(float(cost) * (1.0-0.15*EstateBusiness.level("workshop")) * (1.0 - clampf(disc, 0.0, 0.50)))))


func patch_equipped() -> Dictionary:
	var piece: ItemInstance
	var loss := 0.0
	for slot in ["armor","helmet","legs"]:
		var worn: ItemInstance = equip_slots[slot]
		if worn==null or repair_weight(worn)==0: continue
		var gap := worn.get_max_durability()-worn.durability
		if gap>loss:
			loss = gap
			piece = worn
	if piece==null: return {"ok":false,"msg":equipment_service_status(true)}
	var missing := missing_material({"harvest_plate":1})
	if not missing.is_empty(): return {"ok":false,"msg":missing}
	consume_any_owned("harvest_plate",1)
	var restored := minf(12.0,loss)
	piece.durability += restored
	state_changed.emit()
	return {"ok":true,"msg":"耐久恢复 +%d"%ceili(restored)}


func repair_all_equipped() -> Dictionary:
	var cost: int = get_repair_all_cost()
	if cost <= 0:
		return {"ok": false, "msg": equipment_service_status(true)}
	if gold < cost:
		return {"ok": false, "msg": "钱币不足（维修需 %s）" % format_money(cost)}
	EstateBusiness.ledger(-cost,"护具维修",false)
	add_gold(-cost)
	add_merchant_spent("smith", cost)
	var total_weight := 0
	for k in ["helmet","armor","legs"]: total_weight += repair_weight(equip_slots[k])
	var left := cost
	for k in ["helmet","armor","legs"]:
		var inst: ItemInstance = equip_slots[k]
		var weight := repair_weight(inst)
		if weight==0: continue
		var allocation := left*weight/total_weight
		inst.cost_basis += allocation
		left -= allocation
		total_weight -= weight
		inst.durability = inst.get_max_durability()
	state_changed.emit()
	return {"ok": true, "msg": "已花 %s 将头盔、胸甲与腿甲全部修复至满耐久！" % format_money(cost)}


const Cover := preload("res://scripts/data/raid_cover.gd")


func get_insure_all_cost() -> int:
	return insurance_for(equip_slots)


func insurance_for(slots: Dictionary) -> int:
	return Cover.quote(slots).gear_cost


func insure_all_equipped() -> Dictionary:
	return buy_cover(Cover.quote(equip_slots),true,false)


func buy_cover(shown: Dictionary,gear: bool,parts: bool,save := false) -> Dictionary:
	var offer := Cover.quote(equip_slots)
	if shown!=offer: return {"ok":false,"msg":"装备或报价有变，请核对当前配装"}
	var cost := Cover.cost(offer,gear,parts)
	if cost<=0: return {"ok":false,"msg":equipment_service_status(false)}
	if gold<cost: return {"ok":false,"msg":"钱币不足（投保需 %s）"%format_money(cost)}
	var prior := to_save_dict() if save else {}
	EstateBusiness.ledger(-cost,"装备投保",false)
	add_gold(-cost)
	add_merchant_spent("smith",cost)
	Cover.apply(equip_slots,gear,parts)
	if save and not SaveSystem.save_game():
		load_save_dict(prior)
		return {"ok":false,"msg":"存档失败，未扣款"}
	state_changed.emit()
	return {"ok":true,"msg":"已投保 · 赔付一次后失效"}


# ==============================================================================
# 商人声望等级 (Lv.1 ~ Lv.3) 与每日黑市刷新
# ==============================================================================
func get_merchant_level(m_id: String, pending := 0) -> int:
	var sp: int = int(merchant_spent.get(m_id, 0))+pending
	# Trade opens existing goods. Chapters alone grant the upper three ranks.
	var trade := 3 if sp>=1800 else (2 if sp>=600 else 1)
	return maxi(trade,Journal.standing(m_id))


func add_merchant_spent(m_id: String, amount: int) -> void:
	merchant_spent[m_id] = int(merchant_spent.get(m_id, 0)) + maxi(0, amount)
	state_changed.emit()


## All counters, including black market and loadout, check the same specialist and day.
func merchant_gear_requirement(id: String, rolled := 1) -> Dictionary:
	var data := ItemDB.get_item(id)
	if data.get("cat","") not in GearCraft.ROLLABLE and not GearCraft.PARTS.has(id): return {}
	var grade := clampi(maxi(rolled,ItemDB.get_item_rarity(id)),1,6)
	var days := [1,1,RaidRoutes.BOSS_OPEN_DAY.mini_spider_queen,RaidRoutes.BOSS_OPEN_DAY.mini_fungal_colossus,
		RaidRoutes.BOSS_OPEN_DAY.mini_crimson_duke,RaidRoutes.BOSS_OPEN_DAY.boss_warden]
	var unlock_day := int(days[grade-1])
	var rep := maxi(int(data.get("req_rep",1)),1 + (grade - 1) / 2)
	var reasons := PackedStringArray()
	if day < unlock_day: reasons.append("第 %d 天" % unlock_day)
	var merchant := Contracts.specialist(id)
	if get_merchant_level(merchant) < rep: reasons.append("%s声望 %d" % [Contracts.NAMES[merchant],rep])
	return {"day":unlock_day,"rep":rep,"reason":" · ".join(reasons)}


func _roll_daily_black_market() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 9973 + 42
	var pool: Array[String] = [
		"ammo_abyss_tungsten", "pot_crimson_elixir", "item_bomb",
		"gift_silk_amber", "gift_blood_wine", "helm_iron_sallet", "rig_hunter", "wpn_crossbow"
	]
	daily_black_market.clear()
	for i in range(3):
		var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
		var d: Dictionary = ItemDB.get_item(pick)
		var qty: int = 10 if str(d.get("cat", "")) == "ammo" else (2 if pick == "item_bomb" else 1)
		var disc_price: int = maxi(15, int(round(float(int(d.get("price", 100)) * qty) * 0.78)))
		var entry := {"def_id":pick, "qty":qty, "price":disc_price, "sold":false}
		if d.cat in GearCraft.ROLLABLE:
			var item := ItemInstance.create(pick)
			item.roll_gear(3,rng)
			entry["gear"] = item.to_dict()
			entry.price = maxi(disc_price, roundi(item.unit_value() * 1.2))
			# Roll the daily lot before substituting supplies so the rest of the seed,
			# including later item UIDs and auction demand, stays stable across saves.
			if not str(merchant_gear_requirement(pick,item.quality).get("reason","")).is_empty():
				var fallback: String = ["item_bomb","med_bandage","pot_heal"][i]
				entry = {"def_id":fallback,"qty":1,"sold":false,
					"price":maxi(1,roundi(float(ItemDB.get_item(fallback).price)*0.78))}
		daily_black_market.append(entry)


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
	var base_hp: int = 100 + blood_feast_hp_bonus + int(get_accessory_modifiers()["hp_bonus"])
	for k in ["helmet", "armor", "legs"]:
		var inst: ItemInstance = equip_slots.get(k)
		if inst != null and inst.durability>0:
			base_hp += int(ItemDB.get_item(inst.def_id).get("hp_bonus", 0))
	if has_partner_active("vivian"):
		base_hp += get_affection_tier("vivian") * 6
	return base_hp


func get_pickaxe_power() -> int:
	var pk: ItemInstance = equip_slots.get("pickaxe")
	if pk == null:
		return 1
	return maxi(1, int(ItemDB.get_item(pk.def_id).get("pick_power", 1)))


static func pick_interval(speed: float) -> float:
	return 0.22 / maxf(0.5, speed)


func get_mine_speed_mult() -> float:
	var pk: ItemInstance = equip_slots.get("pickaxe")
	var spd: float = float(ItemDB.get_item(pk.def_id).get("mine_speed", 1.0)) if pk != null else 1.0
	if has_partner_active("ignis"):
		spd *= 1.45
	spd += get_accessory_mine_bonus() + float(raid_run_buffs.get("mine_bonus", 0.0))
	return spd * (1.12 if armor_trait()=="crafts" else 1.0)


func get_extra_pen_bonus() -> int:
	var b: int = int(raid_run_buffs.get("pen_bonus", 0)) + int(get_accessory_modifiers()["pen_bonus"])
	if has_partner_active("luna"):
		b += 1
	return b


func has_double_jump_blessing() -> bool:
	return has_partner_active("vivian") or int(get_accessory_modifiers()["extra_jumps"]) > 0


func get_total_extra_jumps() -> int:
	return (1 if has_partner_active("vivian") else 0) + int(get_accessory_modifiers()["extra_jumps"])


func get_lifesteal_amount(damage_dealt: int, source_id: String = equipped_weapon) -> int:
	var ratio: float = float(get_accessory_modifiers()["lifesteal_bonus"])
	if not source_id.is_empty():
		ratio += float(ItemDB.get_item(source_id).get("lifesteal", 0.0))
	if has_partner_active("vivian"):
		ratio += 0.08 + float(get_affection_tier("vivian")) * 0.03
	# 生命偷取全局硬上限 14%
	ratio = minf(0.14, ratio)
	if ratio <= 0.0:
		return 0
	return maxi(1, int(round(float(damage_dealt) * ratio)))


func get_extract_speed_mult() -> float:
	var mult: float = 1.35 if has_partner_active("celine") else 1.0
	mult += float(get_accessory_modifiers()["extract_speed"])
	return mult


func has_chest_sonar_blessing() -> bool:
	return has_partner_active("celine") or bool(get_accessory_modifiers()["chest_sonar"])


## 十进制货币格式化：10 铜 = 1 银，10 银 = 1 金（内部 gold 以铜币为单位，存档与数值 100% 兼容）
static func format_money(copper: int) -> String:
	return preload("res://scripts/ui/coin_glyphs.gd").amount(copper)


static func money_coin_color(copper: int) -> Color:
	var v: int = abs(copper)
	if v >= 100: return Color("#edc78b")  # 金币
	if v >= 10: return Color("#d4dce6")   # 银币
	return Color("#d88c5a")               # 铜币


func add_gold(delta: int) -> void:
	gold = maxi(0, gold + delta)
	gold_changed.emit(gold)
	state_changed.emit()


# ==============================================================================
# 家具与窝点装修评分
# ==============================================================================
func buy_furniture(furn_id: String) -> Dictionary:
	var fdef: Dictionary = ItemDB.get_furniture(furn_id)
	if fdef.get("commission",false): return {"ok":false,"msg":"请到庄园大厅订制"}
	if fdef.is_empty():
		return {"ok": false, "msg": "未知家具"}
	var price: int = int(fdef.get("price", 100))
	if gold < price:
		return {"ok": false, "msg": "钱币不足（需 %s）" % format_money(price)}
	EstateBusiness.ledger(-price,"家具购置",false)
	add_gold(-price)
	add_merchant_spent("furniture", price)
	furniture_bag[furn_id] = int(furniture_bag.get(furn_id, 0)) + 1
	furniture_changed.emit()
	return {"ok": true, "msg": "已购入【%s】，已收入家具箱（按 B 摆放）" % str(fdef.get("name", ""))}


func room_expansion_cost(room_idx: int, use_materials: bool) -> int:
	var full_price := int(lair_rooms[room_idx].get("unlock_cost", 300))
	var kit: Dictionary = EstateCollection.ROOM_MATERIALS.get(room_idx, {})
	return maxi(0, full_price - int(kit.get("credit", 0))) if use_materials else full_price


func unlock_room(room_idx: int, use_materials := false) -> Dictionary:
	if room_idx < 0 or room_idx >= lair_rooms.size():
		return {"ok": false, "msg": "无效房间"}
	var r: Dictionary = lair_rooms[room_idx]
	if bool(r.get("unlocked", false)):
		return {"ok": false, "msg": "该客房已扩建"}
	var cost := room_expansion_cost(room_idx, use_materials)
	if gold < cost:
		return {"ok": false, "msg": "钱币不足（扩建需 %s）" % format_money(cost)}
	if use_materials:
		var kit: Dictionary = EstateCollection.ROOM_MATERIALS.get(room_idx, {})
		if kit.is_empty(): return {"ok":false, "msg":"这间房没有备料方案"}
		var missing := missing_material(kit.needs)
		if not missing.is_empty(): return {"ok":false, "msg":"缺少 " + missing}
		_take_materials(kit.needs)
	if cost>0: EstateBusiness.ledger(-cost,"客房扩建",false)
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
		return {"ok": false, "msg": "请摆放在已解锁的室内或客房内"}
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
		if pf.has("mx"): continue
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


func install_manor_furniture(piece: Dictionary) -> bool:
	var id := str(piece.furn_id)
	if int(furniture_bag.get(id,0)) <= 0 or ItemDB.get_furniture(id).is_empty(): return false
	furniture_bag[id] = int(furniture_bag[id]) - 1
	piece.uid = _next_furn_uid
	_next_furn_uid += 1
	placed_furniture.append(piece)
	return true


func pickup_furniture_at(tx: int, ty: int) -> Dictionary:
	for i in range(placed_furniture.size() - 1, -1, -1):
		var pf: Dictionary = placed_furniture[i]
		if pf.has("mx"): continue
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
		return {"valid": false, "comfort": 0, "has_bed": false, "has_light": false, "has_luxury": false, "has_interactive": false, "set_tier": 0, "stars": 0, "daily_aff": 0, "themes": {}}
	var r: Dictionary = lair_rooms[room_idx]
	if not bool(r.get("unlocked", false)):
		return {"valid": false, "comfort": 0, "has_bed": false, "has_light": false, "has_luxury": false, "has_interactive": false, "set_tier": 0, "stars": 0, "daily_aff": 0, "themes": {}}
	var comfort: int = 10
	var has_bed: bool = false
	var has_light: bool = false
	var has_luxury: bool = false
	var has_interactive: bool = false
	var themes: Dictionary = {}
	var theme_counts: Dictionary = {}
	var wp: String = str(r.get("wallpaper", "manor_stone"))
	if wp != "manor_stone":
		themes[wp] = 14
		comfort += 8
	for pf in preload("res://scripts/world/manor_layout.gd").pieces(room_idx):
		var fdef: Dictionary = ItemDB.get_furniture(str(pf["furn_id"]))
		if fdef.is_empty():
			continue
		var c: int = int(fdef.get("comfort", 0))
		comfort += c
		var role: String = str(fdef.get("role", ""))
		if role == "bed": has_bed = true
		elif role == "light": has_light = true
		if bool(fdef.get("luxury", false)): has_luxury = true
		if bool(fdef.get("interactive", false)) or str(pf["furn_id"]) in ["furn_dining_table", "furn_vanity_mirror", "furn_fireplace", "furn_bookshelf", "furn_cauldron", "furn_spider_loom"]:
			has_interactive = true
		var th: String = str(fdef.get("theme", "neutral"))
		themes[th] = int(themes.get(th, 0)) + c
		if th != "neutral":
			theme_counts[th] = int(theme_counts.get(th, 0)) + 1

	var max_th_cnt: int = 0
	for tk in theme_counts.keys():
		max_th_cnt = maxi(max_th_cnt, int(theme_counts[tk]))
	var set_tier: int = 5 if max_th_cnt >= 5 else (3 if max_th_cnt >= 3 else 0)
	if set_tier == 5:
		comfort = int(round(float(comfort) * 1.50))
	elif set_tier == 3:
		comfort = int(round(float(comfort) * 1.25))

	if Journey.gifted(str(r.get("resident_id",""))): comfort += Journey.COMFORT
	if r.get("resident_id","")!="": comfort += Journal.perk("furniture")*2
	if r.get("resident_id","")=="vivian" and FirstDay.EGG in displayed_trophies: comfort += 10
	var valid: bool = has_bed and has_light
	var stars: int = 0
	if valid:
		stars = 1
		if comfort >= 65: stars = 2
		if comfort >= 95 and set_tier >= 3: stars = 3
		if comfort >= 140 and (set_tier >= 3 or has_luxury): stars = 4
		if comfort >= 180 and (set_tier >= 5 or (set_tier >= 3 and has_luxury)): stars = 5
	var daily_aff: int = 0 if stars == 0 else [0, 1, 2, 3, 4, 6][stars]
	return {
		"valid": valid, "has_bed": has_bed, "has_light": has_light,
		"has_luxury": has_luxury, "has_interactive": has_interactive,
		"set_tier": set_tier, "stars": stars, "daily_aff": daily_aff,
		"comfort": comfort, "themes": themes,
	}


# ==============================================================================
# 5 位怪物娘好感、升阶回礼、窝点定居与月度轮换
# ==============================================================================
func get_affection(girl_id: String) -> int:
	return int(girls_state.get(girl_id, {}).get("affection", 0))


const BOND_THRESHOLDS := [100,250,500,800]


func get_affection_tier(girl_id: String) -> int:
	var aff: int = get_affection(girl_id)
	for i in BOND_THRESHOLDS.size():
		if aff < BOND_THRESHOLDS[i]: return i
	return BOND_THRESHOLDS.size()


func get_relationship_label(girl_id: String) -> String:
	var labels: Array[String] = ["初识", "熟识", "暗月挚友", "绯夜恋人", "永夜誓约"]
	return labels[clampi(get_affection_tier(girl_id), 0, 4)]


func can_girl_move_into_room(girl_id: String, room_idx: int) -> Dictionary:
	if room_idx <= 0 or room_idx >= lair_rooms.size():
		return {"ok": false, "msg": "请选择客房"}
	var r: Dictionary = lair_rooms[room_idx]
	if not bool(r.get("unlocked", false)):
		return {"ok": false, "msg": "客房尚未扩建"}
	var cur_res: String = str(r.get("resident_id", ""))
	if cur_res != "" and cur_res != girl_id:
		return {"ok": false, "msg": "该客房已有住客"}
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
		return {"ok": true, "msg": "已入住客房", "room_idx": int(gs.get("lair_idx", 1))}
	var last_reason: String = "尚无达标客房"
	for r_idx in range(1, lair_rooms.size()):
		var chk: Dictionary = can_girl_move_into_room(girl_id, r_idx)
		if bool(chk.get("ok", false)):
			gs["status"] = "settled"
			gs["lair_idx"] = r_idx
			gs["pact_unlocked"] = true
			gs["affection"] = int(gs.get("affection", 0)) + 15
			lair_rooms[r_idx]["resident_id"] = girl_id
			var reward := _check_tier_reward(girl_id)
			romance_changed.emit(girl_id)
			state_changed.emit()
			return {"ok": true, "room_idx": r_idx, "msg": "已入住【%s】 · 好感 +15" % str(lair_rooms[r_idx]["name"])+("\n"+reward if not reward.is_empty() else "")}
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
		gain = 4 + bonus_gain
		gs["affection"] = int(gs.get("affection", 0)) + gain
	# A conversation can itself cross the chapter threshold. A return visit
	# after a gift can also finish it, without another daily affection gain.
	Journal.earn("chat",1,girl_id)
	gs["pact_unlocked"] = true
	var reward_msg: String = _check_tier_reward(girl_id)
	romance_changed.emit(girl_id)
	state_changed.emit()
	return {"ok": true, "gain": gain, "affection": int(gs["affection"]), "tier": get_affection_tier(girl_id), "reward_msg": reward_msg}


func owned_gifts() -> Dictionary:
	var options := {}
	for grid in owned_grids():
		for item in grid.items:
			if int(ItemDB.get_item(item.def_id).get("gift_affection", 0)) > 0:
				options[item.def_id] = int(options.get(item.def_id, 0)) + item.count
	return options


func gift_affection_gain(girl_id: String, idef: Dictionary) -> int:
	var base := int(idef.get("gift_affection",0))
	if base <= 0: return 0
	if idef.get("fav_girl","any") == girl_id: base += 8
	return roundi(base * (1.0 + float(get_accessory_modifiers()["gift_affection_bonus"])))


func gift_item_to_girl(girl_id: String, item_def_id: String) -> Dictionary:
	if not girls_state.has(girl_id):
		return {"ok": false, "msg": "目标不存在"}
	var gs: Dictionary = girls_state[girl_id]
	if bool(gs.get("gifted_today", false)):
		return {"ok": false, "msg": "今天已送过礼，明天可以再送。"}
	var idef: Dictionary = ItemDB.get_item(item_def_id)
	var base_aff: int = int(idef.get("gift_affection", 0))
	if base_aff <= 0:
		return {"ok": false, "msg": "她对这件普通物品没兴趣"}
	var consumed := consume_any_owned(item_def_id, 1)
	if consumed == 0:
		return {"ok": false, "msg": "背包或仓库中没有该礼物"}
	var fav: String = str(idef.get("fav_girl", "any"))
	var final_gain := gift_affection_gain(girl_id,idef)
	gs["gifted_today"] = true
	gs["affection"] = int(gs.get("affection", 0)) + final_gain
	var reward_msg: String = _check_tier_reward(girl_id)
	romance_changed.emit(girl_id)
	state_changed.emit()
	return {
		"ok": true, "gain": final_gain, "is_fav": fav == girl_id,
		"item_name": str(idef.get("name", "")), "affection": int(gs["affection"]), "reward_msg": reward_msg
	}


## 好感达到 3 阶（绯夜恋人 500+）自动回赠专属传说武器/装备至主宅仓库！
func _check_tier_reward(girl_id: String) -> String:
	var gs: Dictionary = girls_state.get(girl_id, {})
	if bool(gs.get("reward_claimed", false)) or get_affection_tier(girl_id) < 3:
		return ""
	gs["reward_claimed"] = true
	var gdef: Dictionary = ItemDB.get_girl(girl_id)
	var rew_id: String = str(gdef.get("reward_item", ""))
	if rew_id != "":
		var parcels_before := home_parcels.size()
		deliver_home_supply(rew_id, 1, stash, true)
		var iname: String = str(ItemDB.get_item(rew_id).get("name", rew_id))
		return ("定情回礼【%s】已转至待领包裹" if home_parcels.size() > parcels_before else "定情回礼【%s】已存入庄园仓库") % iname
	return ""


# ==============================================================================
# 肉鸽夜晚词条、出击、撤离结算、阵亡投保判定与收购
# ==============================================================================
func _return_line(item: ItemInstance, remaining: int) -> Dictionary:
	if item.raid_count <= 0 or not item.searched or ItemDB.get_item(item.def_id).get("cat") != "loot": return {}
	return {"id":item.def_id,"uid":item.uid,"qty":item.raid_count,"remaining":remaining,"value":item.unit_value()*item.raid_count}


func _settle_raid_finds(extracted: bool, finds: Array = []) -> Array[String]:
	var first_reds: Array[String] = []
	for mag: Dictionary in [primary_mag,secondary_mag]:
		var qty := mini(int(mag.count), int(mag.get("raid_count",0)))
		if extracted and qty > 0:
			finds.append({"id":mag.ammo_id,"uid":0,"qty":qty,"remaining":0,"value":qty*int(ItemDB.get_item(mag.ammo_id).sell_value)})
		mag.erase("raid_count")
	var carried: Array[ItemInstance] = []
	for bag: GridInventory in [backpack, rig_inv, safe_box, keychain]:
		carried.append_array(bag.items)
	for item: ItemInstance in equip_slots.values():
		if item != null: carried.append(item)
	for item in carried:
		if item.def_id == Finale.SCORE and item.raid_count>0 and (extracted or item in safe_box.items):
			finale.guild_cache = true
		var entry := _return_line(item,item.raid_count)
		if not entry.is_empty():
			if item.finish.get("mark",false): entry.inscribed=true
			finds.append(entry)
			if extracted:
				discover_item(item.def_id)
				if not museum_collection.has(item.def_id):
					if ItemDB.get_item_rarity(item.def_id) == 6: first_reds.append(item.def_id)
					if ItemDB.get_item(item.def_id).get("cat")=="loot":
						var partners: Array[String] = []
						for id in [active_partner_id,secondary_partner_id]:
							if id!="" and has_partner_active(id) and girls_state.get(id,{}).get("pact_unlocked",false):
								partners.append(id)
						museum_origins[item.def_id] = {"day":day,"route":raid_route,"partners":partners}
				museum_collection[item.def_id] = int(museum_collection.get(item.def_id, 0)) + item.raid_count
		var bare_value := item.unit_value() if extracted and item.raid_count > 0 and entry.is_empty() else 0
		for part: Dictionary in item.sockets.values():
			var part_value := int(GearCraft.PARTS[part.def_id][4])
			bare_value -= part_value
			if extracted and int(part.get("raid_count",0)) > 0:
				finds.append({"id":part.def_id,"uid":part.uid,"qty":1,"remaining":0,"value":part_value})
			if part.has("raid_count"): part.raid_count = 0
		# Equipment and supplies are appraised, but are never auto-sold or deposited with curios.
		if bare_value > 0 and item.searched:
			finds.append({"id":item.def_id,"uid":item.uid,"qty":item.raid_count,"remaining":0,"value":bare_value*item.raid_count})
		item.raid_count = 0
	return first_reds


func _raid_receipt(extracted: bool, exit_fee: int, recovered: Array[Dictionary] = []) -> Dictionary:
	var finds := recovered.duplicate()
	var home_qty := 0
	for entry in finds: home_qty += int(entry.qty)
	var first_reds := _settle_raid_finds(extracted,finds)
	var value := 0
	for entry in finds: value += int(entry.value)
	return {"extracted":extracted,"route":raid_route,"entry_fee":raid_entry_fee,"exit_fee":exit_fee,
		"bell_ledger":raid_run_buffs.get("bell_ledger",{}).duplicate(true),
		"city_buys":raid_run_buffs.get("city_buys",{}).duplicate(),
		"shipment":raid_shipment.duplicate(true),"finds":finds,"finds_value":value,"first_reds":first_reds,"home_recovered":home_qty}


## Plan on copies. Commit the same physical moves only once the complete return slip is on disk.
func handle_return_finds(sell: bool, apply := false, shown := {}) -> Dictionary:
	var entries: Array = last_raid_report.get("finds", [])
	var live := {"backpack":backpack, "rig_inv":rig_inv, "safe_box":safe_box, "keychain":keychain}
	var preview := {}
	var first_uid := ItemInstance._next_uid
	var result := {"count":0, "coins":0, "basis":0, "left":0, "lines":[]}
	var revised := entries.duplicate(true)
	var warehouse: GridInventory
	if entries.any(func(e: Dictionary): return int(e.get("remaining", 0)) > 0):
		for source: String in live: preview[source] = live[source].copy_layout()
		warehouse = stash if sell else stash.copy_layout()
		ItemInstance._next_uid = first_uid
		result = _move_return_finds(sell, preview, warehouse, revised)
		ItemInstance._next_uid = first_uid
	if apply and not shown.is_empty() and result != shown:
		return {"count":0, "coins":0, "left":result.left + result.count, "changed":true}
	if not apply or result.count == 0: return result
	var state := to_save_dict()
	for source: String in preview: state[source] = preview[source].to_array()
	if not sell: state.stash = warehouse.to_array()
	state.last_raid_report.finds = revised
	state.gold += result.coins
	if sell: record_sale_step(state.guide_state)
	if result.coins>0:
		for line: Dictionary in result.lines:
			EstateBusiness.record_supply(state.business,line.item.def_id,line.count)
		EstateBusiness.post_sale(state.business,"商人回收",result.coins,int(result.basis))
	if result.coins > 0: state.merchant_spent.smith = int(merchant_spent.get("smith", 0)) + int(result.coins)
	if not SaveSystem.write_save(state):
		return {"count":0, "coins":0, "left":result.left + result.count, "saved":false}
	_move_return_finds(sell, live, stash, entries)
	if result.coins > 0:
		guide_state = state.guide_state
		business = state.business.duplicate(true)
		merchant_spent.smith = state.merchant_spent.smith
		add_gold(result.coins)
	result.saved = true
	return result


func _move_return_finds(sell: bool, grids: Dictionary, warehouse: GridInventory, entries: Array) -> Dictionary:
	var handled := 0
	var proceeds := 0
	var basis := 0
	var pending := 0
	var lines := []
	for entry: Dictionary in entries:
		var amount := int(entry.remaining)
		if amount <= 0: continue
		for source: String in grids:
			var grid: GridInventory = grids[source]
			var item := grid.get_by_uid(int(entry.uid))
			if item == null or not item.searched or item.def_id != entry.id: continue
			if FirstDay.reserved(item): break
			amount = mini(amount,item.count)
			pending += amount
			var moved := 0
			var line := {"item":item.to_dict(), "source":source}
			if sell:
				var unit := EstateBuyback.bulk_price(item,"smith")
				if source != "backpack" or unit < 0: break
				proceeds += unit * amount
				basis += item.cost_for(amount)
				line["unit"] = unit
				moved = amount
				item.take_units(moved)
				if item.count == 0: grid.remove_by_uid(item.uid)
				else: grid.changed.emit()
			else:
				var places := StashCases.delivery_plan(warehouse,item,amount)
				line["places"] = places
				var received: Variant = entry.get("auction_received",{}) if EstateBusiness.is_auctionable(item) else null
				moved = StashCases.deliver(grid,item,warehouse,places,received)
				if moved > 0 and received is Dictionary:
					entry["auction_received"] = received
			if moved > 0:
				line["count"] = moved
				lines.append(line)
			handled += moved
			entry.remaining = int(entry.remaining) - moved
			break
	return {"count":handled, "coins":proceeds, "basis":basis, "left":pending-handled, "lines":lines}


func departure_quote(route: String) -> Dictionary:
	return RaidRoutes.quote(route, RaidRoutes.readiness(equip_slots), gold)


func begin_deployment(route: String, custom_seed := -1, accept_tax := false, pledges: Array = []) -> Dictionary:
	if FirstDay.stage() == "rescue":
		route = "shallow"
		custom_seed = FirstDay.SEED
	if EstateBusiness.is_foreclosed(): return {"ok": false, "msg": "庄园已被查封"}
	var fare := departure_quote(route)
	if not fare.ok: return fare
	if EstateBusiness.tax_due_today() and not accept_tax: return {"ok":false,"msg":"请先核对本季税单"}
	var prior := to_save_dict()
	var has_lot := bool(EstateBusiness.auction().get("active",false)) and FirstDay.stage() != "auction"
	if has_lot:
		var error := EstateBusiness.settle_lot(true,false)
		if not error.is_empty(): return {"ok":false,"msg":error}
		fare = departure_quote(route)
		if not fare.ok:
			load_save_dict(prior)
			return fare
	if EstateBusiness.tax_due_today():
		var error := EstateBusiness.apply_tax(pledges,gold-int(fare.fee),true)
		if not error.is_empty():
			if has_lot: load_save_dict(prior)
			return {"ok":false,"msg":error}
	if fare.fee > 0:
		if route=="crypt": paid_crypt_day = day
		EstateBusiness.ledger(-int(fare.fee),"入井维护",false)
		add_gold(-int(fare.fee))
	prepare_night_raid(custom_seed, route)
	raid_entry_fee = int(fare.fee)
	if not SaveSystem.save_game():
		load_save_dict(prior)
		raid_run_buffs.clear()
		return {"ok":false,"msg":"出发存档失败，请检查存储空间并重试"}
	if has_lot: gold_changed.emit(gold)
	return fare


func prepare_night_raid(custom_seed: int = -1, route := "shallow") -> int:
	vent_carriers.clear()
	raid_route = route if RaidRoutes.ROUTES.has(route) else "shallow"
	raid_entry_fee = 0
	raid_shipment = {}
	ward_used = false
	_settle_raid_finds(false)
	if custom_seed > 0:
		current_raid_seed = custom_seed
	else:
		current_raid_seed = int(Time.get_ticks_usec() % 899999) + day * 1337 + 100000
	hp = get_max_hp()
	stamina = max_stamina
	bleeding_time = 0.0
	fracture_time = 0.0
	poison_time = 0.0
	feather_buff_time = 0.0
	raid_run_buffs = {"pen_bonus": 0, "mine_bonus": 0.0, "speed_bonus": 0.0, "blast_bonus": 0.0}
	raid_run_buffs.merge(date_bonuses, true)
	# 每次下矿确保玩家至少自带 3 套开锁器具（放入胸挂/背包），用于上锁容器和密室铁门。
	var have_lp: int = count_carried_item("item_lockpick")
	if have_lp < 3:
		var need_lp: int = 3 - have_lp
		var rem_lp: int = rig_inv.issue_lockpicks(need_lp)
		if rem_lp > 0:
			backpack.issue_lockpicks(rem_lp)
	_roll_raid_modifiers(current_raid_seed)
	_refresh_container_capacities()
	return current_raid_seed


func _roll_raid_modifiers(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 331
	var pool: Array[Dictionary] = [
		{"id": "rich_veins", "name": "富矿脉动", "desc": "地下富矿生成率 +55%", "ore_mult": 1.55},
		{"id": "blood_moon", "name": "血月狂潮", "desc": "怪物生命 +20%，密匣出现传世与赤红秘宝的概率大幅提升", "enemy_hp_mult": 1.20, "loot_luck": 1.45},
		{"id": "extra_vaults", "name": "古堡密室涌现", "desc": "第二层额外生成 2 座封锁青砖宝库！", "extra_vaults": 2},
		{"id": "quiet_abyss", "name": "幽光静谧", "desc": "挖矿与开枪噪音传播范围减半", "noise_mult": 0.55},
		{"id": "abyss_rifts", "name": "地下裂谷", "desc": "纵贯三层的天然垂直大竖井数量翻倍，下探极快！", "extra_rifts": 2},
		{"id": "geode_surge", "name": "晶洞爆发", "desc": "地底额外生成 3 座隐藏富矿晶洞，挖矿收益暴涨！", "extra_geodes": 3},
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


# Only recover the actual insured carrier left in the vent pile, never its contents.
func _settle_vent_bags() -> void:
	for entry in vent_carriers:
		var pile: GridInventory = entry.pile
		var carrier := pile.get_by_uid(entry.uid)
		if carrier == null or not carrier.insured: continue
		pile.remove_by_uid(carrier.uid)
		if not carrier.starter_cover:
			carrier.insured = false
		if equip_slots.bag == null: equip_slots.bag = carrier
		elif not stash.try_place_instance_auto(carrier): home_parcels.append(carrier)
	vent_carriers.clear()


func complete_raid_extraction(extract_name: String, kills: int, blocks_mined: int, max_depth_m: int, exit_fee := 0, escorted := false) -> Dictionary:
	if not pending_raid_settlement.is_empty(): return retry_raid_settlement()
	var prior := to_save_dict()
	var rescue := FirstDay.stage() == "rescue"
	if rescue and (not escorted or not FirstDay.secured()): return {}
	if rescue:
		safe_box.get_by_uid(FirstDay.core_uid()).raid_count = 1
	var loot_val: int = backpack.total_sell_value() + rig_inv.total_sell_value() + safe_box.total_sell_value()
	pending_return_chime = true
	last_raid_report = _raid_receipt(true,exit_fee)
	if not rescue:
		Contracts.on_return(last_raid_report.finds)
		if not last_raid_report.finds.is_empty(): complete_guide_step("extract_loot")
		Finale.on_extraction()
		Journey.on_return(last_raid_report)
	last_raid_report.merge({
		"title": "成功撤离深渊！",
		"subtitle": "经由【%s】安全返回鸦巢" % extract_name,
		"kills": kills, "blocks_mined": blocks_mined, "max_depth_m": max_depth_m,
		"loot_value": loot_val, "lost_items": 0, "day_completed": day,
	})
	if not rescue:
		Journal.returned(last_raid_report)
		EstateBusiness.stamp_freight(last_raid_report)
	_settle_vent_bags()
	_refresh_container_capacities()
	_advance_to_next_day()
	if rescue:
		FirstDay.rescue_return()
		last_raid_report.rescue_core = FirstDay.core_uid()
	return _commit_raid_settlement(prior)


func _commit_raid_settlement(prior: Dictionary) -> Dictionary:
	if SaveSystem.save_game(): return last_raid_report
	var candidate := to_save_dict()
	load_save_dict(prior)
	pending_raid_settlement = candidate
	return {}


func retry_raid_settlement() -> Dictionary:
	if pending_raid_settlement.is_empty() or not SaveSystem.write_save(pending_raid_settlement): return {}
	load_save_dict(pending_raid_settlement)
	pending_return_chime = true
	return last_raid_report


func fail_raid_death(cause: String, kills: int, blocks_mined: int, max_depth_m: int) -> Dictionary:
	if not pending_raid_settlement.is_empty(): return retry_raid_settlement()
	var prior := to_save_dict()
	var cover := Cover.new()
	var outcome := cover.resolve(true)
	var lost_count := int(outcome.lost_items)
	_settle_vent_bags()
	var insured_fittings := cover.returned
	# Guarantee starter fallback tools so player is never soft-locked
	_restore_hands()
	if equip_slots["primary"] == null:
		equip_slots["primary"] = ItemInstance.starter("wpn_shortsword")
	if equip_slots["pickaxe"] == null:
		equip_slots["pickaxe"] = ItemInstance.starter("pick_copper")
	if equip_slots["bag"] == null:
		equip_slots["bag"] = ItemInstance.starter("bag_delver")
	if equip_slots["rig"] == null:
		equip_slots["rig"] = ItemInstance.starter("rig_scout")
	var recovered := _refresh_container_capacities()
	pending_return_chime = true
	last_raid_report = _raid_receipt(false,0,recovered)
	last_raid_report.merge(outcome)
	last_raid_report.merge({
		"title": "深渊失陷 · 紧急救回",
		"loss_cause":cause,
		"subtitle": "%s（安全箱与已投保装备已保全，遗失 %d 件未投保物资）" % [cause, lost_count],
		"kills": kills, "blocks_mined": blocks_mined, "max_depth_m": max_depth_m,
		"loot_value": safe_box.total_sell_value(), "lost_items": lost_count, "day_completed": day,
	})
	if FirstDay.stage() == "rescue":
		hp = get_max_hp()
		stamina = get_max_stamina()
		bleeding_time = 0.0
		fracture_time = 0.0
		poison_time = 0.0
		raid_run_buffs.clear()
	else:
		_advance_to_next_day()
	if insured_fittings > 0:
		last_raid_report.subtitle += "　领地收回了 %d 件单独投保的配件，可从仓库或待领取包裹取回。" % insured_fittings
	if relief_status().is_empty():
		last_raid_report.subtitle += "　可前往巴林的整备柜台领取矿工救急装。"
	return _commit_raid_settlement(prior)


## 支持商人差异化溢价收购（furniture 商高价收古董 1.2x，alchemy 商高价收矿石 1.2x）
const GEAR_BUYBACK_CATS := ["weapon", "pickaxe", "helmet", "armor", "legs", "bag", "rig", "accessory", "mod"]

func loot_buyback_price(def_id: String, merchant_kind: String, individual := false, physical: ItemInstance = null,
		prior_units := 0, prior_payment := 0) -> int:
	var d := ItemDB.get_item(def_id)
	if d.get("cat", "") != "loot": return -1
	if not individual and (int(d.get("rarity", 1)) >= 5 or int(d.get("gift_affection", 0)) != 0): return -1
	var unit := float(d.get("sell_value", 10))
	if physical!=null and physical.def_id==def_id and not physical.finish.is_empty():
		unit = float(physical.unit_value())
	var tag: String = d.get("buyback_tag", "")
	if (merchant_kind == "furniture" and tag == "antique") or (merchant_kind == "alchemy" and tag == "ore"):
		unit *= 1.20
	return roundi(unit * EstateBusiness.cash_rate(def_id,merchant_kind,physical,prior_units,prior_payment) * (1.0 + float(get_accessory_modifiers()["sell_bonus"])))


func merchant_buyback_price(def_id: String, merchant_kind: String, instance: ItemInstance = null) -> int:
	var d := ItemDB.get_item(def_id)
	if d.is_empty() or (instance != null and (instance.issued or not instance.searched)): return -1
	var cat: String = str(d.get("cat", ""))
	if cat == "loot":
		return loot_buyback_price(def_id, merchant_kind, true, instance)
	if cat in ["gift", "keycard", "furniture", "storage"] or int(d.get("gift_affection", 0)) != 0:
		return -1
	var base_val: float = float(d.get("sell_value", 0))
	if instance != null and (not instance.affixes.is_empty() or not instance.sockets.is_empty()): base_val = instance.unit_value()
	if base_val <= 0.0:
		base_val = floor(float(d.get("price", 0)) * 0.45)
	if base_val <= 0.0:
		return -1
	if instance != null and instance.get_max_durability() > 0:
		base_val *= .35 + .65 * clampf(instance.durability/instance.get_max_durability(),0,1)
	# 铁匠巴林高价回收闲置/替换下来的武器护甲与携行装备 (+10%)
	if merchant_kind == "smith" and cat in GEAR_BUYBACK_CATS:
		base_val *= 1.10
	return maxi(1, roundi(base_val * (1.0 + float(get_accessory_modifiers()["sell_bonus"]))))


func sell_all_backpack_loot(merchant_kind: String = "smith") -> Dictionary:
	return sell_backpack_loot(merchant_kind)


func sell_backpack_loot(merchant_kind: String, only: ItemInstance = null) -> Dictionary:
	if only != null and backpack.get_by_uid(only.uid) != only: return EstateBuyback.settle({})
	return EstateBuyback.settle(EstateBuyback.quote(merchant_kind, EstateBuyback.BACKPACK, only.uid if only != null else 0))


func _advance_to_next_day() -> void:
	if current_visitor_id != "" and girls_state.has(current_visitor_id):
		if str(girls_state[current_visitor_id].get("status", "")) == "visiting":
			invite_girl_to_settle(current_visitor_id)
	day += 1
	Journal.new_day()
	EstateBusiness.on_new_day()
	date_bonuses.clear()
	raid_run_buffs.clear()
	blood_feast_hp_bonus = 0
	hp = get_max_hp()
	stamina = max_stamina
	bleeding_time = 0.0
	fracture_time = 0.0
	poison_time = 0.0
	divination_active_today = false
	_roll_daily_black_market()
	_roll_daily_quests()
	Contracts.renew(contracts,day)

	for gid in girls_state.keys():
		var gs: Dictionary = girls_state[gid]
		gs["talked_today"] = false
		gs["gifted_today"] = false
		gs["assist_claimed_today"] = false
		gs["dated_today"] = false
		if str(gs.get("status", "")) == "settled":
			if gid == active_partner_id and int(last_raid_report.get("day_completed", -1)) == day - 1:
				var loss := not bool(last_raid_report.get("extracted", true))
				if loss or int(last_raid_report.get("finds_value", 0)) >= 450:
					gs.home_reply_day = day
					gs.home_reply_loss = loss
			var ev: Dictionary = evaluate_room(int(gs.get("lair_idx", -1)))
			gs["affection"] = int(gs.get("affection", 0)) + maxi(1, int(ev.get("daily_aff", 1)))

	var new_vacancy: bool = current_visitor_id != "" and girls_state.get(current_visitor_id,{}).get("status","") == "settled"
	if (get_day_in_month() == 1 or (new_vacancy and day >= 4)) and FirstDay.stage() != "rescue":
		if current_visitor_id != "" and girls_state.has(current_visitor_id):
			if str(girls_state[current_visitor_id].get("status", "")) == "visiting":
				girls_state[current_visitor_id]["status"] = "away"
		var candidates: Array[String] = []
		for gid in ["vivian", "arachne", "luna", "ignis", "celine"]:
			if str(girls_state[gid].get("status", "")) != "settled":
				candidates.append(gid)
		if not candidates.is_empty():
			var idx := candidates.find(current_visitor_id)
			current_visitor_id = candidates[(idx + 1) % candidates.size()] if idx >= 0 else candidates[0]
			girls_state[current_visitor_id]["status"] = "visiting"
		else:
			current_visitor_id = ""
	state_changed.emit()


func to_save_dict() -> Dictionary:
	var eq_out: Dictionary = {}
	for k in equip_slots.keys():
		var inst: ItemInstance = equip_slots[k]
		eq_out[k] = inst.to_dict() if inst != null else null
	var parcels_out: Array = []
	for item in home_parcels:
		parcels_out.append(item.to_dict())
	return {
		"version": 6, "cover_version":1, "business": business.duplicate(true), "patron_seed":patron_seed, "relief_day": relief_day, "raid_route": raid_route, "home_parcels": parcels_out, "day": day, "gold": gold,
		"ward_used": ward_used, "paid_crypt_day":paid_crypt_day, "raid_entry_fee":raid_entry_fee, "raid_shipment":raid_shipment.duplicate(true),
		"equip_slots": eq_out,
		"primary_mag": primary_mag.duplicate(),
		"secondary_mag": secondary_mag.duplicate(),
		"backpack": backpack.to_array(),
		"rig_inv": rig_inv.to_array(),
		"safe_box_size": [safe_box.cols, safe_box.rows],
		"keychain_size": [keychain.cols, keychain.rows],
		"safe_box": safe_box.to_array(),
		"keychain": keychain.to_array(),
		"stash_level": stash_level,
		"restock_targets": restock_targets.duplicate(),
		"restock_unload": restock_unload,
		"stash": stash.to_array(),
		"merchant_spent": merchant_spent.duplicate(true),
		"contracts": contracts.duplicate(true),
		"journal": journal.duplicate(true),
		"bell_pacts":bell_pacts.duplicate(),
		"furniture_bag": furniture_bag.duplicate(true),
		"lair_rooms": lair_rooms.duplicate(true),
		"manor_decor": manor_decor.duplicate(true),
		"placed_furniture": placed_furniture.duplicate(true),
		"next_furn_uid": _next_furn_uid,
		"girls_state": girls_state.duplicate(true),
		"current_visitor_id": current_visitor_id,
		"active_partner_id": active_partner_id,
		"secondary_partner_id": secondary_partner_id,
		"date_bonuses":date_bonuses.duplicate(), "blood_feast_hp_bonus":blood_feast_hp_bonus,
		"divination_active_today":divination_active_today,
		"black_market": daily_black_market.duplicate(true),
		"active_quests": active_quests.duplicate(true),
		"displayed_trophies": displayed_trophies.duplicate(),
		"last_raid_report": last_raid_report.duplicate(true),
		"museum_collection": museum_collection.duplicate(),
		"museum_origins": museum_origins.duplicate(true),
		"discovered_items": discovered_items.duplicate(true),
		"discovered_mobs": discovered_mobs.duplicate(true),
		"discovered_lore": discovered_lore.duplicate(true),
		"known_combat_marks": known_combat_marks.duplicate(),
		"prologue_seen": prologue_seen,
		"seen_ending": seen_ending, "finale":finale.duplicate(true),
		"guide_state": guide_state.duplicate(true),
	}


# Offers, reports and discovery keys can refer to items outside a physical inventory.
# Remap them before any lookup filters an old definition out of a save.
func _migrate_item_ids(value: Variant) -> void:
	if value is Dictionary:
		for old_id in ItemInstance.RETIRED_IDS:
			if value.has(old_id):
				var new_id: String = ItemInstance.RETIRED_IDS[old_id]
				if not value.has(new_id): value[new_id] = value[old_id]
				value.erase(old_id)
	elif not value is Array:
		return
	for key in (value.keys() if value is Dictionary else range(value.size())):
		var child: Variant = value[key]
		if child is String and ItemInstance.RETIRED_IDS.has(child):
			value[key] = ItemInstance.RETIRED_IDS[child]
		elif child is Dictionary or child is Array:
			_migrate_item_ids(child)


func load_save_dict(d: Dictionary) -> bool:
	if not SaveSystem.Schema.valid(d): return false
	# Restore into fresh containers. Keep original object references for rollback,
	# especially grids currently bound to a UI. Publish one notification on success.
	var previous := {}
	for prop in get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.name not in ["equipped_weapon","equipped_armor","equipped_pickaxe"]:
			previous[prop.name] = get(prop.name)
	var uid := ItemInstance._next_uid
	var blocked := is_blocking_signals()
	set_block_signals(true)
	equip_slots = equip_slots.duplicate()
	backpack = GridInventory.new(6,5)
	rig_inv = GridInventory.new(3,2)
	girls_state = DEFAULT_RESIDENTS.duplicate(true)
	lair_rooms = DEFAULT_ROOMS.duplicate(true)
	furniture_bag = {}
	placed_furniture = []
	discovered_lore = {}
	merchant_spent = {"smith":0,"alchemy":0,"furniture":0}
	primary_mag = {"count":0,"ammo_id":"ammo_lead"}
	secondary_mag = {"count":0,"ammo_id":"ammo_bolt"}
	home_parcels = []
	active_quests = []
	displayed_trophies = []
	daily_black_market = []
	var applied := _apply_snapshot(d.duplicate(true))
	if not applied:
		for key in previous: set(key,previous[key])
		ItemInstance._next_uid = uid
	set_block_signals(blocked)
	if applied: state_changed.emit()
	return applied


func _apply_snapshot(d: Dictionary) -> bool:
	_migrate_item_ids(d)
	pending_raid_settlement = {}
	date_bonuses = d.get("date_bonuses", {}).duplicate()
	patron_seed = int(d.get("patron_seed",104729))
	business = d.business.duplicate(true) if d.get("business") is Dictionary else {}
	EstateBusiness.restore_counter_numbers(business)
	pending_return_chime = false
	last_raid_report = d.last_raid_report.duplicate(true) if d.get("last_raid_report") is Dictionary else {}
	paid_crypt_day = int(d.get("paid_crypt_day",0))
	raid_entry_fee = maxi(0,int(d.get("raid_entry_fee",0)))
	raid_shipment = d.raid_shipment.duplicate(true) if d.get("raid_shipment") is Dictionary else {}
	museum_origins = d.museum_origins.duplicate(true) if d.get("museum_origins") is Dictionary else {}
	museum_collection = d.museum_collection.duplicate() if d.get("museum_collection") is Dictionary else {}
	day = maxi(1, int(d.get("day", 1)))
	relief_day = clampi(int(d.get("relief_day",0)),0,day)
	raid_route = str(d.get("raid_route","shallow")) if RaidRoutes.ROUTES.has(d.get("raid_route","shallow")) else "shallow"
	ward_used = bool(d.get("ward_used",false))
	gold = maxi(0, int(d.get("gold", 450)))
	active_partner_id = str(d.get("active_partner_id", "vivian"))
	secondary_partner_id = str(d.get("secondary_partner_id", ""))
	if secondary_partner_id == active_partner_id: secondary_partner_id = ""
	current_visitor_id = str(d.get("current_visitor_id", "vivian"))

	# Old stacks may split during load. Reserve every physical UID before allocating one.
	var saved_instances: Array = d.equip_slots.values() if d.get("equip_slots") is Dictionary else []
	for key in ["backpack","rig_inv","safe_box","keychain","stash","home_parcels"]:
		if d.get(key) is Array: saved_instances.append_array(d[key])
	var saved_market: Array = d.black_market if d.get("black_market") is Array else []
	for offer in saved_market:
		if offer is Dictionary and offer.get("gear") is Dictionary: saved_instances.append(offer.gear)
	var lot: Dictionary = business.get("auction", {})
	if business.get("first_auction",{}).get("active",false): lot = business.first_auction
	if lot.get("item") is Dictionary: saved_instances.append(lot.item)
	saved_instances.append_array(business.get("salon",{}).get("originals",{}).values())
	for raw in saved_instances:
		if raw is Dictionary: ItemInstance.reserve_saved_ids(raw)
	if d.has("equip_slots") and d["equip_slots"] is Dictionary:
		var eq_in: Dictionary = d["equip_slots"]
		for k in equip_slots.keys():
			var raw: Variant = eq_in.get(k, null)
			equip_slots[k] = ItemInstance.from_dict(raw as Dictionary) if raw is Dictionary else null
	if d.has("primary_mag") and d["primary_mag"] is Dictionary:
		primary_mag = (d["primary_mag"] as Dictionary).duplicate()
	if d.has("secondary_mag") and d["secondary_mag"] is Dictionary:
		secondary_mag = (d["secondary_mag"] as Dictionary).duplicate()

	for k in d.get("girls_state",{}):
		if not girls_state.has(k): girls_state[k]={}
		girls_state[k].merge(d.girls_state[k],true)
	journal = d.get("journal",Journal.blank()).duplicate(true)
	var ties = d.get("bell_pacts",{})
	if not ties is Dictionary: ties={}
	bell_pacts={"guild":clampi(int(ties.get("guild",0)),-3,3),"watch":clampi(int(ties.get("watch",0)),-3,3),
		"return_day":maxi(0,int(ties.get("return_day",0)))}
	contracts = d.get("contracts",{}).duplicate(true)
	Contracts.renew(contracts,day)
	if d.has("merchant_spent") and d["merchant_spent"] is Dictionary:
		merchant_spent = (d["merchant_spent"] as Dictionary).duplicate(true)
	stash_level = clampi(int(d.get("stash_level", 0)), 0, STASH_ROWS.size() - 1)
	stash = GridInventory.new(10, STASH_ROWS[stash_level], true)
	restock_targets = {}
	# Existing players keep the old refill-only behaviour until they opt in.
	restock_unload = d.get("restock_unload",false)==true
	var saved_targets: Variant = d.get("restock_targets", {})
	if saved_targets is Dictionary:
		for id in saved_targets:
			restock_targets[str(id)] = clampi(int(saved_targets[id]), 0, 999)
	backpack.reserved_return = Rect2i()
	rig_inv.reserved_return = Rect2i()
	backpack.clear()
	rig_inv.clear()
	safe_box = GridInventory.new(2, 2)
	keychain = GridInventory.new(2, 2)
	keychain.accepts_filter = Callable(ItemDB, "is_keychain_item")
	var safe_size: Array = d.get("safe_box_size", [2, 2])
	if safe_size.size() == 2: safe_box.resize_grid(clampi(int(safe_size[0]), 2, 3), clampi(int(safe_size[1]), 2, 3))
	var key_size: Array = d.get("keychain_size", [2, 2])
	if key_size.size() == 2: keychain.resize_grid(clampi(int(key_size[0]), 2, 3), clampi(int(key_size[1]), 2, 3))
	_refresh_container_capacities()
	home_parcels.clear()
	for raw in d.get("home_parcels", []):
		if raw is Dictionary: home_parcels.append(ItemInstance.from_dict(raw))
	if lot.get("active",false):
		var held := ItemInstance.from_dict(lot.item)
		if lot.has("base"):
			lot.fee = EstateBusiness.fee(int(lot.base),held.display_grade())
		var storage: GridInventory = EstateBusiness.auction_stores().get(lot.source)
		if storage != null: storage.reserved_return = Rect2i(Vector2i(held.gx,held.gy),held.get_size())
	var displaced := stash.load_array(d.get("stash", []))
	displaced.append_array(safe_box.load_array(d.get("safe_box", [])))
	displaced.append_array(keychain.load_array(d.get("keychain", [])))
	displaced.append_array(rig_inv.load_array(d.get("rig_inv", [])))
	displaced.append_array(backpack.load_array(d.get("backpack", [])))
	if lot.get("active",false) and str(lot.source).begins_with("case_"):
		var holder := stash.get_by_uid(str(lot.source).trim_prefix("case_").to_int())
		if holder != null:
			var held := ItemInstance.from_dict(lot.item)
			holder.case_inventory().reserved_return = Rect2i(Vector2i(held.gx,held.gy),held.get_size())
	for item in displaced:
		store_at_home(item)
	EstateBusiness.refresh_seal()
	_restore_hands()
	_upgrade_magazines()
	if not d.has("cover_version"): Cover.migrate_starters()
	if d.has("furniture_bag") and d["furniture_bag"] is Dictionary:
		furniture_bag = (d["furniture_bag"] as Dictionary).duplicate(true)
	if d.has("lair_rooms") and d["lair_rooms"] is Array:
		lair_rooms = (d["lair_rooms"] as Array).duplicate(true)
	manor_decor = d.get("manor_decor", []).duplicate(true) if d.get("manor_decor", []) is Array else []
	if manor_decor.is_empty(): preload("res://scripts/world/manor_layout.gd").seed_rooms()
	if d.has("placed_furniture") and d["placed_furniture"] is Array:
		placed_furniture = (d["placed_furniture"] as Array).duplicate(true)
	preload("res://scripts/world/manor_layout.gd").clear_old_threshold()
	# Keep a valid new game's next ID across reloads. Legacy saves may
	# lack the counter or point it at furniture already installed.
	_next_furn_uid = maxi(1, int(d.get("next_furn_uid", 20)))
	for piece in placed_furniture:
		if piece is Dictionary: _next_furn_uid=maxi(_next_furn_uid,int(piece.get("uid",0))+1)
	# Older saves only recorded whether the daily assistance had been claimed.
	var vivian: Dictionary = girls_state.get("vivian", {})
	var legacy_bonus := 0
	if vivian.get("assist_claimed_today", false):
		legacy_bonus = 30 if evaluate_room(int(vivian.get("lair_idx",-1))).get("stars",0) >= 5 else 15
	blood_feast_hp_bonus = int(d.get("blood_feast_hp_bonus", legacy_bonus))
	divination_active_today = bool(d.get("divination_active_today", girls_state.get("celine", {}).get("assist_claimed_today",false)))
	if d.has("weapon_mods") and d["weapon_mods"] is Dictionary:
		_restore_legacy_parts(d.weapon_mods)
	active_quests.clear()
	if d.has("active_quests") and d["active_quests"] is Array and not (d["active_quests"] as Array).is_empty():
		for q in d["active_quests"]:
			if q is Dictionary: active_quests.append((q as Dictionary).duplicate(true))
		if not active_quests.any(func(q: Dictionary): return q.get("qtype") == "delivery"):
			active_quests.append(EstateCollection.delivery(0))
	else:
		_roll_daily_quests()
	displayed_trophies.clear()
	if d.get("displayed_trophies") is Array:
		for tr in d.displayed_trophies:
			if not displayed_trophies.has(str(tr)): displayed_trophies.append(str(tr))
	discovered_items = d.discovered_items.duplicate(true) if d.get("discovered_items") is Dictionary else {}
	for id: String in museum_collection:
		if int(museum_collection[id]) > 0: discover_item(id)
	discovered_mobs = d.discovered_mobs.duplicate(true) if d.get("discovered_mobs") is Dictionary else {}
	if d.has("discovered_lore") and d["discovered_lore"] is Dictionary:
		discovered_lore = (d["discovered_lore"] as Dictionary).duplicate(true)
	known_combat_marks = d.known_combat_marks.duplicate() if d.get("known_combat_marks") is Dictionary else {}
	prologue_seen = bool(d.get("prologue_seen", true))
	seen_ending = bool(d.get("seen_ending", false))
	finale = Finale.from_save(d)
	if d.get("guide_state") is Dictionary:
		var gs: Dictionary = d["guide_state"]
		guide_folded = false
		guide_state = {
			"dismissed": bool(gs.get("dismissed", false)),
			"completed_steps": (gs.get("completed_steps", []) as Array).duplicate(),
			"seen_hints": (gs.get("seen_hints", []) as Array).duplicate(),
		}
		if gs.get("story") is Dictionary and gs.story.get("stage","") in FirstDay.STAGES:
			guide_state.story = gs.story.duplicate(true)
	else:
		guide_state = {
			"dismissed": day >= 3,
			"completed_steps": [],
			"seen_hints": [],
		}
	if d.get("black_market") is Array:
		daily_black_market.clear()
		for offer in d.black_market:
			if offer is Dictionary and ItemDB.ITEMS.has(offer.get("def_id","")):
				daily_black_market.append(offer.duplicate(true))
	else: _roll_daily_black_market()
	hp = get_max_hp()
	return true


const GUIDE_STEP_ORDER: Array[String] = [
	"talk_vivian",
	"enter_mine",
	"extract_loot",
	"sell_loot",
	"home_bond",
	"go_deeper",
]


func record_sale_step(progress: Dictionary) -> void:
	var steps: Array = progress.completed_steps
	if steps.has("extract_loot") and not steps.has("sell_loot"):
		steps.append("sell_loot")
		if GUIDE_STEP_ORDER.all(func(step): return steps.has(step)): progress.dismissed = true


func is_guide_step_done(step_id: String) -> bool:
	var arr: Array = guide_state.get("completed_steps", [])
	return arr.has(step_id)


func complete_guide_step(step_id: String) -> bool:
	if not FirstDay.stage().is_empty(): return false
	var arr: Array = guide_state.get("completed_steps", [])
	if arr.has(step_id):
		return false
	arr.append(step_id)
	guide_state["completed_steps"] = arr
	if current_guide_step_id() == "":
		guide_state["dismissed"] = true
	state_changed.emit()
	return true


func current_guide_step_id() -> String:
	if bool(guide_state.get("dismissed", false)):
		return ""
	if not FirstDay.stage().is_empty():
		return "" if FirstDay.stage() == "done" else FirstDay.stage()
	var arr: Array = guide_state.get("completed_steps", [])
	for sid in GUIDE_STEP_ORDER:
		if not arr.has(sid):
			return sid
	return ""


func has_guide_hint(hint_id: String) -> bool:
	var arr: Array = guide_state.get("seen_hints", [])
	return arr.has(hint_id)


func mark_guide_hint(hint_id: String) -> bool:
	var arr: Array = guide_state.get("seen_hints", [])
	if arr.has(hint_id):
		return false
	arr.append(hint_id)
	guide_state["seen_hints"] = arr
	return true


var guide_folded := false

func fold_guide(folded: bool) -> void:
	guide_folded = folded
	if not folded: guide_state.dismissed = false
	state_changed.emit()


func dismiss_guide() -> void:
	guide_state["dismissed"] = true
	state_changed.emit()
