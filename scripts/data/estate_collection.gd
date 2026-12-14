class_name EstateCollection
extends RefCounted

# Display order also fixes each object's place on the two manor shelves.
const AURAS := {
	"relic_painting": {"stat":"gift_affection_bonus", "value":0.10, "label":"王庭礼仪 · 赠礼好感 +10%"},
	"relic_heart_of_moon": {"stat":"hp_bonus", "value":6, "label":"旧月庇佑 · 生命上限 +6"},
	"find_royal_orrery": {"stat":"mine_bonus", "value":0.05, "label":"星轨校准 · 采掘速度 +5%"},
	"find_founder_watch": {"stat":"repair_discount", "value":0.05, "label":"工时铭刻 · 维修费 −5%"},
	"find_rift_goblet": {"stat":"heal_bonus", "value":0.06, "label":"守坛圣酿 · 药品治疗量 +6%"},
	"find_fossil_heart": {"stat":"stamina_regen_bonus", "value":0.05, "label":"古脉回声 · 体力恢复 +5%"},
	"find_oldmoon_astrolabe": {"stat":"fog_radius_bonus", "value":0.10, "label":"旧月航线 · 探图半径 +10%"},
	"find_last_chime": {"stat":"insure_discount", "value":0.05, "label":"终祷余音 · 投保费 −5%"},
	"find_homeward_musicbox": {"stat":"carry_bonus", "value":1.5, "label":"归航小调 · 负重上限 +1.5 kg"},
}
const OTHER_EXHIBITS := ["relic_idol", "relic_chalice", "relic_abyss_core", FirstDay.EGG]
const EGG_EFFECT := "冰窖旧藏 · 薇薇安的房间舒适度 +10"

const BARTERS := {
	"smith_fasteners": {"merchant":"smith", "needs":{"find_cotter_pin":2, "find_washer_stack":1}, "out":"item_lockpick", "qty":2},
	"smith_waybill": {"merchant":"smith", "needs":{"find_rail_waybill":2}, "out":"ammo_lead", "qty":15},
	"alchemy_glass": {"merchant":"alchemy", "needs":{"find_eye_cup":1, "find_powder_fold":1}, "out":"pot_heal", "qty":1},
	"alchemy_inhaler": {"merchant":"alchemy", "needs":{"find_ceramic_inhaler":1}, "out":"med_antidote", "qty":2},
	"alchemy_extract": {"merchant":"alchemy", "needs":{"harvest_resin":1, "harvest_gland":1}, "out":"pot_heal", "qty":1},
	"woodworker_tools": {"merchant":"furniture", "needs":{"find_scribing_awl":1}, "out":"item_platform", "qty":12},
}

const DELIVERIES := [
	{"item":"find_signal_flag", "qty":1, "merchant":"smith", "title":"找回调车手旗", "gold":26, "reward":"ammo_lead"},
	{"item":"find_gauze_roll", "qty":2, "merchant":"alchemy", "title":"为矿医补齐敷料", "gold":36, "reward":"pot_heal"},
	{"item":"find_binding_clasp", "qty":1, "merchant":"furniture", "title":"修复领地账簿", "gold":46, "reward":"item_lockpick"},
	{"item":"find_relay_contact", "qty":1, "merchant":"smith", "title":"接通矿井信号铃", "gold":54, "reward":"ammo_silver_ap"},
]

# A customer can supply actual fittings in lieu of part of the normal cash price.
const ROOM_MATERIALS := {
	2: {"needs":{"find_rail_spike":2, "find_spur_gear":1}, "credit":64},
	3: {"needs":{"find_oil_felt":2, "find_binding_clasp":1}, "credit":72},
	4: {"needs":{"find_pump_flap":1, "find_washer_stack":2}, "credit":88},
	5: {"needs":{"find_telegraph_spool":1, "find_suture_bobbin":1}, "credit":116},
}

const GIFTS := {
	"find_goblet_marker":["vivian",9], "find_frost_decanter":["vivian",24],
	"find_altar_linen":["arachne",13], "find_suture_bobbin":["arachne",12],
	"find_ceramic_inhaler":["luna",14], "find_clinic_microscope":["luna",25],
	"find_ore_streakplate":["ignis",13], "find_rail_regulator":["ignis",24],
	"find_map_dividers":["celine",14], "find_moon_phase_tiles":["celine",25],
}


static func exhibit_ids() -> Array:
	return AURAS.keys() + OTHER_EXHIBITS


static func delivery(index: int) -> Dictionary:
	var order := posmod(index, DELIVERIES.size())
	var d: Dictionary = DELIVERIES[order]
	return {"id":"deliver_" + str(d.item), "qtype":"delivery", "item":d.item, "order":order,
		"merchant":d.merchant, "title":d.title, "target":d.qty, "progress":0,
		"reward_gold":d.gold, "reward_item":d.reward, "claimed":false}
