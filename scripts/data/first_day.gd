class_name FirstDay
extends RefCounted
## Only new campaigns opt in. The story travels with the save, independently of HUD visibility.

const SEED := 202699
const CORE := "relic_abyss_core"
const EGG := "find_frostcellar_egg"
const OPENING := 384
const BUDGETS := [542,710,320,280,345,310]
const OFFER := 28
const EGG_MARKS := ["一线蓝釉","袖珍铰链","椭圆底托"]
const EGG_SITES := [Vector2(.48,.27),Vector2(.72,.55),Vector2(.48,.83)]
const STAGES := ["briefing", "rescue", "reunion", "tax", "auction", "receipt", "visitor", "reveal", "done"]
const OBJECTIVES := {
	"briefing":"听巴林报信", "rescue":"去东边竖井找薇薇安", "reunion":"与薇薇安交谈",
	"tax":"听管家交代税期", "auction":"去楼上拍卖行拍卖封渊晶核", "receipt":"收起首拍结算单",
	"visitor":"去楼下回收小屋见鉴定师", "reveal":"查看首单藏品",
}


static func start() -> void:
	GameState.reset_new_game()
	GameState.guide_state.story = {"stage":"briefing", "core_uid":0}
	GameState.girls_state.vivian.status = "away"
	GameState.girls_state.vivian.pact_unlocked = false
	GameState.current_visitor_id = ""
	GameState.active_partner_id = ""
	GameState.equip_slots.primary = ItemInstance.create("wpn_mlock_t1_rust",1,true)
	GameState.equip_slots.secondary = ItemInstance.create("wpn_shortsword",1,true)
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
		"reveal": advance("done")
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
			pages.append({"title":"数日后", "speaker":"鸦巢 · 第 1 日", "text":"雨夜借宿的薇薇安，三天前独自下了矿。"})
			for words in ["领主，薇薇安女士从东边竖井下去，已经三天多没回来了。\n井底的人说，撤离闸那头还有灯亮着。",
					"这身家伙先拿去。按住 Ctrl，把包里的铜罩拖进空槽。",
					"背包下面那只小箱是你随身带的。值钱的小件拖进去，\n就算没撤出来也能保住。东边的竖井还开着，快去吧。"]:
				pages.append({"title":"东井的灯", "speaker":"巴林 · 老铁匠","portrait":"res://assets/sprites/portraits/market_merchants.png",
					"square":true,"format":"dialogue","text":words})
			pages.back().next = "查看行囊"
		"reunion":
			pages.append({"title":"门廊重逢","speaker":"薇薇安","color":"#ed99ac","format":"dialogue",
				"portrait":ItemDB.get_girl("vivian").portrait,"text":"你居然沿着那些记号找到了我。……这份人情，我会记着。","next":"回应"})
		"tax":
			pages.append({"title":"门廊重逢","rose":true,"speaker":"薇薇安   好感 +%d" % int(GameState.guide_state.story.gain),
				"portrait":ItemDB.get_girl("vivian").portrait,"color":"#ed99ac","format":"dialogue",
				"text":"相处和选择会改变好感。可以在人物页查看她的心意。","next":"听管家汇报"})
		_: return []
	return pages
