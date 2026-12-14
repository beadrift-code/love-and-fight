class_name FirstDay
extends RefCounted
## Only new campaigns opt in. The story travels with the save, independently of HUD visibility.

const SEED := 202699
const CORE := "relic_abyss_core"
const EGG := "find_frostcellar_egg"
const OPENING := 384
const BUDGETS := [640,800,320,280,345,310]
const COMPETITION := [384,468,545,620]
const OFFER := 28
const EGG_MARKS := ["一线蓝釉","袖珍铰链","椭圆底托"]
const EGG_SITES := [Vector2(.48,.27),Vector2(.72,.55),Vector2(.48,.83)]
const STAGES := ["briefing", "rescue", "reunion", "tax", "auction", "receipt", "visitor", "reveal", "done"]
const OBJECTIVES := {
	"briefing":"听巴林报信", "rescue":"去东边竖井找薇薇安", "reunion":"与薇薇安交谈",
	"tax":"听管家交代税期", "auction":"上楼拍卖封渊晶核", "receipt":"收起首拍结算单",
	"visitor":"到楼下回收小屋见鉴定师", "reveal":"查看首单藏品",
}


static func start() -> void:
	GameState.reset_new_game()
	GameState.guide_state.story = {"stage":"briefing", "core_uid":0}
	GameState.girls_state.vivian.status = "away"
	GameState.girls_state.vivian.pact_unlocked = false
	GameState.current_visitor_id = ""
	GameState.active_partner_id = ""
	GameState.equip_slots.primary = ItemInstance.starter("wpn_mlock_t1_rust")
	GameState.equip_slots.secondary = ItemInstance.starter("wpn_shortsword")
	GameState.primary_mag = {"count":2,"ammo_id":"ammo_lead"}
	GameState.rig_inv.consume_def("ammo_bolt",30,true)
	GameState.rig_inv.add_item_auto("ammo_lead",30)
	GameState.secondary_mag = {"count":0,"ammo_id":"ammo_lead"}
	GameState.backpack.add_item_auto("mod_brass_shroud",1)
	GameState.hp = GameState.get_max_hp()
	GameState.state_changed.emit()


static func stage() -> String:
	return GameState.guide_state.get("story",{}).get("stage","")


static func special_auction() -> bool:
	return stage() in ["auction","receipt"]


static func special_guest() -> bool:
	return stage() in ["visitor","reveal"]


static func first_seller() -> Dictionary:
	var patron := EstateBusiness.Patrons.portrait(5)
	patron.trade = "搬运工"
	var worth := int(ItemDB.get_item(EGG).sell_value)
	return {"day":GameState.day,"number":1,"who":0,"patron":patron,"id":EGG,"qty":1,
		"contents":[{"id":EGG,"count":1,"worth":worth}],"offer":OFFER,"worth":worth,
		"opinion_seed":SEED,"limit":0.78,"haggled":false,"done":false,"accepted":false,"found":[],"result":"","first":true}


static func core_uid() -> int:
	return int(GameState.guide_state.get("story",{}).get("core_uid",0))


static func secured() -> bool:
	var item := GameState.safe_box.get_by_uid(core_uid())
	return item != null and item.def_id == CORE and item.searched


static func protected_uid(def_id: String) -> int:
	if def_id == CORE and stage() in ["rescue","reunion","tax","auction"]:
		return core_uid()
	return -1


static func reserved(item: ItemInstance) -> bool:
	return item != null and item.uid > 0 and item.uid == protected_uid(item.def_id)


static func advance(next: String) -> void:
	GameState.guide_state.story.stage = next


# Persist conversations separately. Inventory, expedition and trade transitions
# use their own existing transaction so an unsuccessful write rolls both back.
static func finish_dialogue(expected: String) -> bool:
	if stage() != expected: return false
	var before := GameState.to_save_dict()
	match expected:
		"briefing":
			GameState.prologue_seen = true
			advance("rescue")
		"reunion":
			var talk := GameState.talk_to_girl("vivian")
			GameState.guide_state.story.gain = talk.gain
			GameState.active_partner_id = "vivian"
			advance("tax")
		"tax": advance("auction")
		"receipt": advance("visitor")
		"reveal":
			GameState.guide_state.story.porter_day = GameState.day
			advance("done")
		_: return false
	if not SaveSystem.save_game():
		GameState.load_save_dict(before)
		return false
	GameState.state_changed.emit()
	return true


static func stock_station(grid: GridInventory) -> void:
	for store: GridInventory in [grid,GameState.safe_box,GameState.backpack,GameState.rig_inv]:
		if reserved(store.get_by_uid(core_uid())): return
	var core := ItemInstance.create(CORE,1,false,false)
	core.raid_count = 1
	grid.place_instance(core,1,0,false)
	GameState.guide_state.story.core_uid = core.uid


static func rescue_return() -> void:
	GameState.girls_state.vivian.status = "visiting"
	GameState.current_visitor_id = "vivian"
	GameState.mark_guide_hint("first_chest_gold")
	advance("reunion")


static func dialogue() -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	match stage():
		"briefing":
			var balin := {"title":"东井的灯","speaker":"巴林 · 老铁匠","format":"dialogue",
				"portrait":"res://assets/sprites/portraits/market_merchants.png","square":true}
			pages.append(balin.merged({"text":"小子，薇薇安下东井已经三天没上来，井口只留了朵玫瑰……","next":"回应"}))
			pages.append({"title":"东井的灯","speaker":"领主","format":"dialogue","color":"#a9d4ea",
				"portrait":"res://assets/sprites/portraits/manor_cast.png","portrait_region":Rect2(86,42,128,128),
				"reply":true,"text":"我这就下去看看。"})
			pages.append(balin.merged({"text":"早猜到你要去。这套家伙给你备好了，井下黑，顺着玫瑰找——务必活着带她回来。","next":"接过装备"}))
		"reunion":
			pages.append({"title":"门廊重逢","speaker":"薇薇安","color":"#ed99ac","format":"dialogue",
				"portrait":ItemDB.get_girl("vivian").portrait,"text":"我就知道……你会来的。\n井下黑成那样……你真认出了我留下的玫瑰？","next":"回应"})
			pages.append({"title":"门廊重逢","speaker":"领主","format":"dialogue",
				"text":"最后一朵旁边，灯还亮着。走吧，门还给你留着。","next":"继续"})
		"tax":
			pages.append({"title":"契约","rose":true,"speaker":"主契约生效 · 薇薇安好感 +%d" % int(GameState.guide_state.story.gain),
				"format":"dialogue","text":"下次下井，可在空中再借力一跃。\n日常交谈或赠礼，都能加深彼此羁绊。","next":"听管家汇报"})
		_: return []
	return pages
