extends RefCounted

const NAMES := {"smith":"铁匠","alchemy":"炼金商","furniture":"家具商"}
const SPECIALTIES := {
	"smith":["wpn_sword_t3_bastard","wpn_blade_t5_crimson"],
	"alchemy":["wpn_mlock_t3_carbine","wpn_hcan_t5_hellfire"],
	"furniture":["wpn_lbow_t3_silver","wpn_lbow_t5_dragonbone"],
}
const BOOKKEEPING_TITLE := "整理账册 · 交付账簿黄铜搭扣"
# Two independent jobs per counter. Alternate after hand-in, never on accepting or loading.
const JOBS := {
	"smith":[
		[["kill_mobs","清理巷道 · 击败矿井敌人",5,160],["kill:slime","清理渗水区 · 击败史莱姆",3,180]],
		[["reforge","回炉试制 · 在工坊重铸装备",1,220],["delivery","修补轨道 · 交付粗铜矿石",4,120,"ore_copper"]]],
	"alchemy":[
		[["return_ore","矿样研究 · 本趟采获并带回矿石",3,160],["mine_ores","勘探矿床 · 采掘矿脉",6,160]],
		[["kill:bat","清理药圃 · 击败蝙蝠",2,140],["delivery","矿医补给 · 交付寒铁矿石",2,160,"ore_iron"]]],
	"furniture":[
		[["return_curio","旧物修复 · 本趟拾取并带回藏品",1,180],["open_containers","寻找旧料 · 搜索容器",4,140]],
		[["delivery","修复量具 · 交付木工划锥",1,220,"find_scribing_awl"],["delivery",BOOKKEEPING_TITLE,1,220,"find_binding_clasp"]]],
}


# Append-only so cycle zero/one and accepted legacy jobs keep their exact terms.
const MORE := {
	"smith0":[
		["kill:bat","风箱清障",4,140],
		["kill:slime","抽干水坑",6,150],
		["kill_mobs","护送工头",10,160],
		["reach_depth","勘测支柱",60,170],
		["open_containers","遗落的铁具",6,180],
		["mine_ores","矿脉取样",8,190],
		["kill_boss","清剿首领",1,200]
	],
	"smith1":[
		["delivery","铁轨铆钉",2,180,"ore_iron"],
		["delivery","换传动轮",1,180,"find_spur_gear"],
		["return_ore","试炼一炉",5,160],
		["delivery","修补枕木",1,180,"find_rail_spike"],
		["reforge","二次淬火",2,180],
		["delivery","固定车轴",1,180,"find_cotter_pin"],
		["delivery","轴承检修",1,180,"find_ball_race"]
	],
	"alchemy0":[
		["return_curio","回收试样",2,140],
		["reach_depth","检查地下水",80,150],
		["delivery","止血纱布",1,180,"find_gauze_roll"],
		["mine_ores","荧光矿脉",9,170],
		["delivery","洗眼器皿",1,180,"find_eye_cup"],
		["open_containers","寻找试剂",5,190]
	],
	"alchemy1":[
		["kill:slime","清洁水源",5,140],
		["delivery","救护站补货",3,180,"med_bandage"],
		["delivery","陶制雾化器",1,180,"find_ceramic_inhaler"],
		["kill_mobs","护送医师",7,170],
		["return_ore","萃取矿盐",4,180],
		["delivery","替换温度计套",1,180,"find_thermometer_sheath"]
	],
	"furniture0":[
		["mine_ores","挑选石板",4,140],
		["delivery","酒窖补漏",1,180,"find_tap_cork"],
		["return_curio","老宅清点",3,160],
		["reach_depth","找回旧木料",55,170],
		["delivery","宴席名牌",1,180,"find_goblet_marker"],
		["open_containers","搬空旧宅",8,190]
	],
	"furniture1":[
		["delivery","定制门牌",1,180,"find_printer_slug"],
		["delivery","誊写家谱",1,180,"find_ink_sandshaker"],
		["delivery","茶点时分",1,180,"find_dessert_tongs"],
		["delivery","裁一扇帘",1,180,"find_altar_linen"],
		["delivery","绘制地契",1,180,"find_map_dividers"],
		["delivery","礼堂座次",1,180,"find_pew_number"]
	],
}


static func specialist(id: String) -> String:
	for merchant: String in SPECIALTIES:
		if id in SPECIALTIES[merchant]: return merchant
	return "smith"


static func renew(records: Dictionary, day: int) -> void:
	for merchant: String in JOBS:
		for slot in JOBS[merchant].size():
			var key := merchant + str(slot)
			var prior: Dictionary = records.get(key,{})
			# Older saves store the original caption with the accepted terms.
			if prior.get("item","")=="find_binding_clasp": prior.title=BOOKKEEPING_TITLE
			if not prior.is_empty() and int(prior.get("claimed_day",0)) in [0,day]: continue
			var cycle := int(prior.get("cycle",-1)) + 1
			var pool: Array = JOBS[merchant][slot] + MORE[key]
			var def: Array = pool[cycle % pool.size()]
			records[key] = {"merchant":merchant,"cycle":cycle,"qtype":def[0],"title":def[1],"target":def[2],
				"rep":def[3],"item":def[4] if def.size() > 4 else "","progress":0,"claimed":false,"claimed_day":0}


static func on_return(finds: Array) -> void:
	var ore := 0
	var curios := 0
	for line: Dictionary in finds:
		var id := str(line.id)
		if id.begins_with("ore_"): ore += int(line.qty)
		elif id.begins_with("find_") or id.begins_with("relic_"): curios += int(line.qty)
	if ore: GameState.record_quest_progress("return_ore",ore)
	if curios: GameState.record_quest_progress("return_curio",curios)
