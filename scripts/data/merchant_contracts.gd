extends RefCounted

const NAMES := {"smith":"铁匠","alchemy":"炼金师","furniture":"木作师"}
const SPECIALTIES := {
	"smith":["wpn_sword_t3_bastard","wpn_blade_t5_crimson"],
	"alchemy":["wpn_mlock_t3_carbine","wpn_hcan_t5_hellfire"],
	"furniture":["wpn_lbow_t3_silver","wpn_lbow_t5_dragonbone"],
}
# Two independent jobs per counter. Alternate after hand-in, never on accepting or loading.
const JOBS := {
	"smith":[
		[["kill_mobs","清理巷道 · 击败矿井敌人",5,160],["kill:slime","清理渗水区 · 击败史莱姆",3,180]],
		[["reforge","回炉试制 · 在工坊重铸装备",1,220],["delivery","修补轨道 · 交付粗铜矿石",4,120,"ore_copper"]]],
	"alchemy":[
		[["return_ore","矿样研究 · 撤离带回新矿石",3,160],["mine_ores","勘探矿床 · 采掘矿脉",6,160]],
		[["kill:bat","清理药圃 · 击败蝙蝠",2,140],["delivery","矿医补给 · 交付寒铁矿石",2,160,"ore_iron"]]],
	"furniture":[
		[["return_curio","旧物修复 · 撤离带回新藏品",1,180],["open_containers","寻找旧料 · 搜索容器",4,140]],
		[["delivery","修复量具 · 交付木工划锥",1,220,"find_scribing_awl"],["delivery","整理账册 · 交付簿册黄铜搭襻",1,220,"find_binding_clasp"]]],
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
			if not prior.is_empty() and int(prior.get("claimed_day",0)) in [0,day]: continue
			var cycle := int(prior.get("cycle",-1)) + 1
			var pool: Array = JOBS[merchant][slot]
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
