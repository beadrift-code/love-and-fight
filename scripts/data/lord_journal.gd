extends RefCounted
## Permanent journal, separate from the three trade bands and the daily bounty list.
## Only the current step of a story can earn progress. A pin never grants credit.
const LINES = preload("res://scripts/data/journal_catalog.gd").LINES
const TRADERS := ["smith","alchemy","furniture","auction","gatehouse"]
const FRIENDS := ["vivian","arachne","luna","ignis","celine"]
const PATHS := {
	"smith":["巴林","熄炉名单"], "alchemy":["鸦羽","瓶中的呼吸"], "furniture":["薇尔莉特","燕子归来"],
	"auction":["拍卖管事","靠门的买家"], "gatehouse":["驻店鉴定师","掌眼"],
	"vivian":["薇薇安","最后一班列车"],"arachne":["阿拉克涅","星线"],"luna":["露娜","第一滴晨露"],
	"ignis":["伊格妮丝","炉心之名"],"celine":["赛琳","无名唱诗班"],"steward":["庄园管家","父亲的工契"],
	"market":["生意","钟楼重响"], "events":["限时","节庆委托"], "survey":["寻访","矿道勘察"]
}
const TRADE_REWARD := 120
const BOND_REWARD := 20
const RANKS := ["","陌生","熟客","可信之人","挚友","盟友","生死之交"]
const SMITH_RANKS := ["","老熟人","老主顾","可信之人","挚友","盟友","生死之交"]

static func rank_name(key: String, level: int) -> String:
	var table: Array = SMITH_RANKS if key == "smith" else RANKS
	return str(table[clampi(level, 0, table.size() - 1)])
const TOWNS := ["破败领地","矿区小镇","繁荣领地","商贸中心","王国名城"]
const THRESHOLDS := [0,5,18,40,75]
const SITES := [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,22,23,25,26,27,28,29,32,34]
# These emblems are decor, not inventory. Their identity is distinct from the original gift.
const ENDINGS := {
	"vivian":["find_tram_punch","你的票也剪了个月牙。收好呀，回来还得给我验呢。","黄昏一到，全镇都能听见了。你听，最后那一拍。"],
	"arachne":["find_oldmoon_astrolabe","把帘子拉上试试。瞧，星星全落在咱俩枕头上了。","广场上那群孩子，一人扯住一根线。瞧，又牵出个新星座。"],
	"luna":["find_votive_ladle","明早咱俩比比，看谁先在窗台上找到第一滴露水！","我把小勺挂在井边了。再低一点……好啦，这下小个子也够得着！"],
	"ignis":["find_graphite_crucible","这炉小火，刚够暖两双手。","搭档，往街那头看。我爹的炉火，又照到那儿了！"],
	"celine":["find_choir_rosette","你回来时，我会在门边轻轻哼那一段。","石阶上又有人唱起了他们的名字。"],
	"steward":["find_founder_watch","老爷的信，我收进书桌了。钥匙只给自家人。","信已贴在广场上。工契也一户户送还了，各家的钥匙，各家收着。"]
}
const MEMORIES := {"vivian":9,"arachne":15,"luna":15,"ignis":4,"celine":25}
const GOALS := {
	"ore":"带回本趟获得的矿石","curio":"带回本趟找到的藏品","rare":"带回本趟找到的蓝色及以上藏品","return":"安全撤离",
	"reforge":"在工坊重铸装备","kill_mobs":"击败矿井敌人","kill:bat":"击败蝙蝠","kill:slime":"击败史莱姆",
	"mine_ores":"采掘矿脉","depth":"下探深度（米）","open_containers":"搜索容器","boss":"讨伐首领并撤离",
	"chat":"与她交谈","auction":"拍品成交","bid":"成交时累计有效出价","win":"高于起拍价成交",
	"clean":"不雇暗托，让拍品成交","gold":"售出金色及以上拍品","inspect":"查验新的物痕","pass":"婉拒收购",
	"visit":"接待来客","bargain":"议价后成交","buy":"收下一件旧物","check":"请鉴定师估价",
	"find":"低于估值收货","pair":"一笔收购至少两件旧物","restore":"修复钟楼专场藏品"
}
const BONUS := {"smith":"重铸工费减免","alchemy":"高级估价精度","furniture":"舒适度加成","auction":"流拍费减免","gatehouse":"凭物痕议价"}
const BADGES := {"smith":"find_spur_gear","alchemy":"find_chem_retort","furniture":"find_scribing_awl",
	"auction":"find_tax_die","gatehouse":"find_mourning_locket","steward":"find_founder_watch",
	"market":"find_rail_regulator","events":"find_ticket_roll","survey":"find_map_dividers"}
const SITE := preload("res://scripts/data/mine_container_catalog.gd")


static func blank() -> Dictionary:
	return {"version":1,"steps":{},"marks":{},"choices":{},"sites":{},"pinned":"","event":-1,"sealed":false,"festivals":0,"stamps":{}}


static func _int_in(x: Variant, hi: int, lo := 0) -> bool:
	return (x is int or x is float) and is_finite(x) and x>=lo and x<=hi and int(x)==x


static func valid(d: Variant, day: int) -> bool:
	if not d is Dictionary or d.get("version")!=1: return false
	if not d.get("pinned") is String or not d.get("sealed") is bool: return false
	if not _int_in(d.get("event"),maxi(-1,(day-2)/3),-1) or not _int_in(d.get("festivals"),day): return false
	if d.sealed and d.event<0: return false
	if not d.get("stamps",{}) is Dictionary: return false
	for id in d.get("stamps",{}):
		if not id is String or not id.is_valid_int() or id!=str(int(id)) or int(id)<0 or int(id)>=LINES.events.size(): return false
		if not d.stamps[id] is bool or not d.stamps[id]: return false
	if d.get("stamps",{}).size()>d.festivals: return false
	for key in ["steps","marks","choices","sites"]:
		if not d.get(key) is Dictionary: return false
	for k in d.steps:
		if not LINES.has(k) or k=="events" or not _int_in(d.steps[k],LINES[k].size()): return false
	for k in d.choices:
		if not (k in FRIENDS or k=="steward") or d.steps.get(k,0)!=LINES[k].size() or d.choices[k] not in ["home","square"]: return false
	for k in ENDINGS:
		if d.steps.get(k,0)==LINES[k].size() and not d.choices.has(k): return false
	for k in d.sites:
		if not k is String or not k.is_valid_int() or int(k) not in SITES or k!=str(int(k)) or not d.sites[k] is bool or not d.sites[k]: return false
	for k in d.marks:
		if k=="survey":
			var site: Variant = d.marks[k]
			if not _int_in(site,34) or int(site) not in SITES: return false
			if d.sites.has(str(int(site))): return false
		else:
			if not LINES.has(k) or (k=="events" and d.event<0): return false
			var i := int(d.event)%LINES.events.size() if k=="events" else int(d.steps.get(k,0))
			if i>=LINES[k].size() or not _int_in(d.marks[k],LINES[k][i][1],1): return false
	if d.sealed and d.marks.get("events",0)!=LINES.events[int(d.event)%LINES.events.size()][1]: return false
	if d.pinned!="" and not (PATHS.has(d.pinned) or d.pinned in ["smith0","smith1","alchemy0","alchemy1","furniture0","furniture1","bounty0","bounty1","bounty2"]): return false
	return true


static func enabled() -> bool:
	return GameState.day>=2 and FirstDay.stage() in ["","done"] and not EstateBusiness.is_foreclosed()


static func steps(k: String) -> int:
	return int(GameState.journal.steps.get(k,0))


static func standing(k: String) -> int:
	return mini(6,1+steps(k)/2) if k in TRADERS else 1


static func smith_final_blow() -> bool:
	# The second job in the finale waives ordinary labour once. Its saved
	# reforge mark is the receipt, including when the player leaves mid-chapter.
	return enabled() and steps("smith")==LINES.smith.size()-1 and progress("smith")==1


static func perk(k: String) -> int:
	return maxi(standing(k)-3,0)


const ORDER_FAME_CAP := 12


static func order_fame() -> int:
	var orders := 0
	for c: Dictionary in GameState.contracts.values():
		orders += int(c.get("cycle",0))+int(c.get("claimed",false))
	return mini(ORDER_FAME_CAP,orders)


static func contract_reward(q: Dictionary) -> String:
	var reward := Loc.t("交易进度 +%d") % q.rep
	if not q.claimed and order_fame()<ORDER_FAME_CAP:
		reward+="    "+Loc.t("领地声望 +1")
	return reward


static func renown() -> int:
	var total: int = GameState.journal.sites.size()
	for n in GameState.journal.steps.values(): total+=int(n)
	return total+mini(10,int(GameState.journal.festivals))+order_fame()


static func town() -> int:
	var value := renown()
	for i in range(4,0,-1):
		if value>=THRESHOLDS[i]: return i
	return 0


static func period() -> int:
	return maxi(0,(GameState.day-2)/3)


static func event_id() -> int:
	var d := GameState.journal
	return int(d.event) if d.sealed else period()


static func current_site() -> int:
	return int(GameState.journal.marks.get("survey",-1))


static func index(k: String) -> int:
	if k=="events": return event_id()%LINES.events.size()
	if k=="survey":
		for id in SITES:
			if not GameState.journal.sites.has(str(id)): return id
		return -1
	return steps(k)


static func record(k: String) -> Array:
	var i := index(k)
	if k=="survey":
		if i<0: return []
		return ["site:"+str(i),1,SITE.THEMES[SITE.family(i)]]
	if not LINES.has(k) or i>=LINES[k].size(): return []
	return LINES[k][i]


static func token(k: String) -> String:
	if GameState.contracts.has(k): return k+"/"+str(int(GameState.contracts[k].cycle))
	if k.begins_with("bounty"):
		var i := int(k.right(1))
		var jobs := GameState.active_quests
		return k+"/"+str(GameState.day)+"/"+str(jobs[i].id) if i<jobs.size() else ""
	return k+"/"+str(event_id() if k=="events" else index(k))


static func bond_goal(k: String, ahead := false) -> int:
	if not k in FRIENDS or done(k): return 0
	var need := 0
	for i in 3:
		if steps(k)>=3+2*i: need=GameState.BOND_THRESHOLDS[i]
		if ahead and GameState.get_affection(k)<GameState.BOND_THRESHOLDS[i]:
			return GameState.BOND_THRESHOLDS[i]
	return need if not ahead else 0


static func locked(k: String) -> String:
	if not enabled(): return "完成首日引导"
	if k in FRIENDS:
		var girl: Dictionary = GameState.girls_state.get(k,{})
		if girl.get("status","away")=="away": return "尚未来访"
		var need := bond_goal(k)
		if GameState.get_affection(k)<need: return "好感 %d / %d" % [GameState.get_affection(k),need]
	if k=="events" and int(GameState.journal.event)==period() and not GameState.journal.sealed and int(GameState.journal.marks.get("events",0))==0:
		return "本期已完成"
	return ""


static func target_site(kind: String,k: String) -> int:
	if kind.begins_with("site:"): return int(kind.get_slice(":",1))
	if kind=="wish": return MEMORIES[k]
	return -1


static func owner_item(k: String) -> String:
	if k in FRIENDS: return GameState.Journey.WISHES[k][0]
	return BADGES.get(k,"")


static func ending(k: String) -> String:
	var choice: String=GameState.journal.choices.get(k,"")
	if choice=="" or not ENDINGS.has(k): return ""
	return ENDINGS[k][1 if choice=="home" else 2]


static func stock(id: String, amount: int, take := false) -> int:
	# Only expend identified, unreserved physical stacks at the estate.
	var n := 0
	for grid: GridInventory in GameState.owned_grids(true,false):
		for it in grid.items.duplicate():
			if it.def_id!=id or not it.searched or it.issued or it.insured or it.for_auction or FirstDay.reserved(it): continue
			var use := mini(amount-n,it.count)
			n+=use
			if take:
				it.take_units(use)
				if it.count==0: grid.remove_by_uid(it.uid)
				else: grid.changed.emit()
			if n==amount: return n
	return n


static func progress(k: String) -> int:
	var row := record(k)
	if row.is_empty(): return 0
	var kind: String = row[0]
	var d := GameState.journal
	if k=="survey": return int(current_site()==index(k))
	if k=="events" and int(d.event)!=event_id():
		if not kind.begins_with("hand:"): return 0
	if kind.begins_with("hand:"): return stock(kind.get_slice(":",1),int(row[1]))
	if kind=="wish" and GameState.Journey.gifted(k): return 1
	return int(d.marks.get(k,0))


static func done(k: String) -> bool:
	if GameState.contracts.has(k): return GameState.contracts[k].claimed
	if k.begins_with("bounty"):
		var i := int(k.right(1))
		return i>=GameState.active_quests.size() or GameState.active_quests[i].claimed
	return record(k).is_empty()


static func ready(k: String) -> bool:
	if k.is_empty() or done(k) or not locked(k).is_empty(): return false
	if not PATHS.has(k):
		var q := classic(k)
		return not q.is_empty() and GameState.quest_progress(q)>=int(q.target)
	return progress(k)>=int(record(k)[1])


static func classic(k: String) -> Dictionary:
	if GameState.contracts.has(k): return GameState.contracts[k]
	if k.begins_with("bounty") and int(k.right(1))<GameState.active_quests.size(): return GameState.active_quests[int(k.right(1))]
	return {}


static func pin(k: String) -> String:
	if not enabled() or done(k) or not locked(k).is_empty(): return "委托已变化"
	var before := GameState.to_save_dict()
	GameState.journal.pinned = "" if GameState.journal.pinned==k else k
	if GameState.journal.pinned!="": GameState.finale.trail=""
	return EstateBusiness.receipt(before,"")


static func tracking() -> String:
	var k: String = GameState.journal.pinned
	if k.is_empty() or done(k) or not locked(k).is_empty(): return ""
	return k


static func wanted() -> String:
	var k := tracking()
	if k.is_empty(): return ""
	var q := classic(k)
	if not q.is_empty(): return str(q.get("item",""))
	var op: String = record(k)[0]
	if op.begins_with("hand:"): return op.get_slice(":",1)
	if op=="wish" and not GameState.Journey.gifted(k): return owner_item(k)
	return ""


static func boss_target() -> String:
	var k := tracking()
	if not LINES.has(k) or ready(k): return ""
	var kind: String = record(k)[0]
	return kind.get_slice(":",1) if kind.begins_with("boss:") else ""


static func trail() -> int:
	var k := tracking()
	if not PATHS.has(k) or ready(k): return -1
	return target_site(record(k)[0],k)


static func brief(k: String) -> String:
	var q := classic(k)
	if q.is_empty(): return goal(k)
	var kind: String=q.qtype
	if kind=="delivery": return Loc.t("交付")+"  "+Loc.t(ItemDB.get_item(q.item).name)
	var op: String={"return_ore":"ore","return_curio":"curio","reach_depth":"depth","kill_boss":"boss"}.get(kind,kind)
	return Loc.t(GOALS.get(op,q.title))


static func field_note() -> Array:
	var k := tracking()
	if k.is_empty(): return []
	var q := classic(k)
	var row := record(k)
	var kind: String=q.qtype if not q.is_empty() else row[0]
	var target: int=q.target if not q.is_empty() else row[1]
	var n := GameState.quest_progress(q) if not q.is_empty() else progress(k)
	var buffs := GameState.raid_run_buffs
	if kind in ["return_ore","return_curio","ore","curio","rare"]:
		for grid in GameState.owned_grids(false,false):
			for item in grid.items:
				if not item.searched or item.raid_count<=0: continue
				var ore := item.def_id.begins_with("ore_")
				if kind in ["ore","return_ore"]:
					if not ore: continue
				elif not item.def_id.begins_with("find_") and not item.def_id.begins_with("relic_"): continue
				elif kind=="rare" and ItemDB.get_item_rarity(item.def_id)<3: continue
				n+=item.raid_count
	elif kind=="boss": n+=buffs.get("journal_bosses",{}).size()
	elif kind.begins_with("boss:") and buffs.get("journal_bosses",{}).has(kind.get_slice(":",1)): n+=1
	elif buffs.get("surveyed",{}).has(str(target_site(kind,k))): n+=1
	var words := brief(k)
	var site := target_site(kind,k)
	if site>=0: words=Loc.t(SITE.PROFILES[site][0])
	if kind.begins_with("boss:"): words=Loc.t(GameState.Journey.CRESTS[kind.get_slice(":",1)][0])
	if kind=="depth": n=maxi(n,int(buffs.get("journal_depth",0)))
	return [Loc.t("撤离") if n>=target else words,mini(target,n),target]


static func goal(k: String) -> String:
	var q := classic(k)
	if not q.is_empty(): return Loc.t(q.title)
	var row := record(k)
	if row.is_empty(): return Loc.t("已完成")
	var op: String = row[0]
	if op=="depth": return Loc.t(GOALS.depth)+"  ·  "+Loc.t("撤离")
	if op.begins_with("hand:"): return Loc.t("交付")+"  "+Loc.t(ItemDB.get_item(op.get_slice(":",1)).name)
	var site := target_site(op,k)
	if site>=0:
		return (Loc.t("调查%s") % Loc.t(SITE.PROFILES[site][0]))+"  ·  "+Loc.t("撤离")
	if op.begins_with("boss:"):
		var boss := Loc.t(GameState.Journey.CRESTS[op.get_slice(":",1)][0])
		return (Loc.t("击败%s") % boss)+"  ·  "+Loc.t("撤离")
	return Loc.t(GOALS.get(op,op))


static func count_text(k: String) -> String:
	var q := classic(k)
	if not q.is_empty(): return "%d / %d" % [GameState.quest_progress(q),q.target]
	if done(k): return ""
	return "%d / %d" % [progress(k),record(k)[1]]


static func owner(k: String) -> String:
	return str(classic(k).get("merchant",k))


## Keep the next move separate from the character's line and from the receipt.
static func lead(k: String) -> String:
	if not LINES.has(k) or done(k) or ready(k): return ""
	var kind: String = record(k)[0]
	if k in FRIENDS:
		var status: String = GameState.girls_state.get(k,{}).get("status","away")
		if status=="away": return Loc.t("第 %d 天驿车换客") % (GameState.day+GameState.get_days_left_in_month()+1)
		if not locked(k).is_empty() or kind=="chat":
			return Loc.t("领主宅 · 客房") if status=="settled" else Loc.t("东街 · 驿车旁")
	var site := target_site(kind,k)
	if site>=0:
		if SITE.family(site) in [4,5]: return Loc.t("中层古墓 · 西廊")
		return Loc.t("浅层 · 竖井两侧")
	if kind.begins_with("boss:"):
		var boss := kind.get_slice(":",1)
		var opens: int = RaidRoutes.BOSS_OPEN_DAY[boss]
		if GameState.day<opens: return Loc.t("第 %d 天开放") % opens
		if boss=="boss_warden":
			var shortfall := int(RaidRoutes.ROUTES.abyss.requirement)-RaidRoutes.readiness(GameState.equip_slots)
			if shortfall>0: return Loc.t("深渊直降")+" · "+Loc.t("战备还差 %s") % GameState.format_money(shortfall)
		return Loc.t({"mini_spider_queen":"浅层西侧 · 蛛丝巢穴","mini_fungal_colossus":"中层东侧 · 菌核温床",
			"mini_crimson_duke":"中层向下 · 血月长廊","boss_warden":"深渊直降 · 封渊圣所"}[boss])
	if kind in ["auction","bid","win"]:
		var d := EstateBusiness.next_auction_day()
		if d!=GameState.day: return Loc.t("第 %d 天开拍") % d
		return Loc.t("拍卖行 · 单件估值须高于 1 金")
	if kind in ["pass","visit","buy","find","inspect","bargain"]:
		var guest: Dictionary = GameState.business.get("visitor",{})
		if int(guest.get("day",0))==GameState.day and guest.get("done",false) and int(guest.get("number",0))>=10: return Loc.t("明日再来")
		if kind in ["pass","visit","buy","find"]: return Loc.t("回收小屋 · 柜台")
	if kind in ["inspect","bargain"]: return Loc.t("回收小屋 · 用放大镜找物痕")
	match kind:
		"hand:med_bandage": return Loc.t("炼金铺 · 补给")
		"mine_ores","ore","hand:ore_copper": return Loc.t("浅层 · 西侧矿棚")
		"hand:ore_iron": return Loc.t("浅层 · 东侧矿道")
		"depth": return Loc.t("中层古墓") if GameState.get_pickaxe_power()>=2 else Loc.t("中层古墓 · 建议镐力 2")
		"reforge":
			if k=="smith" and steps(k)==LINES.smith.size()-1:
				return Loc.t("这次普通重铸免工费") if smith_final_blow() else Loc.t("第二次选普通重铸，免工费")
			return Loc.t("锻造 · 按住重铸")
		"rare","curio": return Loc.t("翻找容器，把藏品带回来")
		"open_containers","kill:bat","kill:slime": return Loc.t("浅层 · 竖井两侧")
		"kill_mobs": return Loc.t("矿井杀敌数可累计")
	return ""


static func ready_keys() -> Array[String]:
	var result: Array[String] = []
	var candidates := [tracking()] + PATHS.keys() + GameState.contracts.keys()
	for i in mini(3,GameState.active_quests.size()): candidates.append("bounty"+str(i))
	for k: String in candidates:
		if not k in result and ready(k): result.append(k)
	return result


static func first_ready() -> String:
	var pending := ready_keys()
	return pending[0] if not pending.is_empty() else ""

static func earn(kind: String, amount := 1, person := "") -> void:
	if amount<=0 or not enabled(): return
	var d := GameState.journal
	for k: String in LINES:
		if not person.is_empty() and person!=k: continue
		var row := record(k)
		if row.is_empty() or row[0]!=kind or not locked(k).is_empty(): continue
		if k=="events" and int(d.event)!=period():
			if d.sealed: continue
			d.event = period()
			d.marks.erase(k)
		var current := int(d.marks.get(k,0))
		d.marks[k] = mini(row[1],maxi(current,amount) if kind=="depth" else current+amount)
		if k=="events" and d.marks[k]==row[1]: d.sealed=true


static func opened(profile: int) -> void:
	if profile<0 or not enabled(): return
	GameState.raid_run_buffs.get_or_add("surveyed",{})[str(profile)] = true


static func returned(report: Dictionary) -> void:
	if not report.get("extracted",false) or not enabled(): return
	earn("return")
	earn("depth",int(report.max_depth_m))
	for find_row: Dictionary in report.finds:
		var id: String = find_row.id
		var qty := int(find_row.qty)
		if id.begins_with("ore_"): earn("ore",qty)
		if id.begins_with("find_") or id.begins_with("relic_"):
			earn("curio",qty)
			if ItemDB.get_item_rarity(id)>=3: earn("rare",qty)
	for site: String in GameState.raid_run_buffs.get("surveyed",{}):
		earn("site:"+site)
		if index("survey")==int(site): GameState.journal.marks.survey = int(site)
		for who: String in FRIENDS:
			if MEMORIES[who]==int(site): earn("wish",1,who)
	for boss: String in GameState.raid_run_buffs.get("journal_bosses",{}):
		earn("boss:"+boss)
		earn("boss")


static func new_day() -> void:
	var d := GameState.journal
	if not d.sealed and int(d.event)!=period():
		d.marks.erase("events")
		if d.pinned=="events" and (GameState.day-2)%3==0: d.pinned=""
	# A daily slot cannot silently switch the pin to tomorrow's job.
	if str(d.pinned).begins_with("bounty"): d.pinned=""


static func branching(k: String) -> bool:
	return (k in FRIENDS or k=="steward") and index(k)==LINES[k].size()-1


static func collect(k: String, expected: String, choice := "") -> String:
	if not ready(k) or token(k)!=expected: return "委托已变化"
	if not PATHS.has(k):
		var result := GameState.claim_contract(k,int(GameState.contracts[k].cycle)) if GameState.contracts.has(k) else GameState.claim_quest_reward(int(k.right(1)))
		return "" if result.ok else result.msg
	var d := GameState.journal
	var row := record(k)
	if branching(k) and choice not in ["home","square"]: return "选个安放的地方"
	var before := GameState.to_save_dict()
	if str(row[0]).begins_with("hand:"):
		if stock(str(row[0]).get_slice(":",1),row[1],true)!=int(row[1]):
			GameState.load_save_dict(before)
			return "交付材料不足"
	if branching(k): d.choices[k]=choice
	if k=="survey": d.sites[str(index(k))]=true
	elif k=="events":
		d.get_or_add("stamps",{})[str(index(k))]=true
		d.event=event_id()
		d.sealed=false
		d.festivals=int(d.festivals)+1
	else:
		d.steps[k]=steps(k)+1
		if k in FRIENDS:
			GameState.girls_state[k].affection=GameState.get_affection(k)+BOND_REWARD
			GameState._check_tier_reward(k)
		if k in GameState.Contracts.JOBS:
			GameState.merchant_spent[k]=int(GameState.merchant_spent.get(k,0))+TRADE_REWARD
			if k=="alchemy": GameState._refresh_container_capacities()
	d.marks.erase(k)
	# Follow the chosen narrative across chapters, never into a different
	# contract, a rotation or a locked objective.
	if d.pinned==k and (k not in LINES or k=="events" or done(k) or locked(k)!=""): d.pinned=""
	var err := EstateBusiness.receipt(before,"")
	if err=="" and k in FRIENDS: GameState.romance_changed.emit(k)
	return err
