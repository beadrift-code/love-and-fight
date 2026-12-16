extends "res://tests/season_pressure.gd"
## Cold-load the actual first-season save left by season_pressure.tscn. Plan
## upgrades only against the current wallet, stock and visible shop prices.
const Terrace := preload("res://scripts/data/estate_terrace.gd")
var plan := OS.get_environment("LAF_SECOND_PLAN")
var purchases := []
var jobs := []
var forged := 0
var next_forge := 35


func _run() -> void:
	bill_day=60
	await super._run()


func _start_balance() -> void:
	var journal_file := log_dir.path_join("season.json")
	var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(journal_file))
	verify(plan in ["save","grow","rush","terrace"],"unknown investment plan")
	verify(previous.player==profile and int(previous.series)==series and int(previous.next_day)==31,"first-season journal belongs to this run")
	verify(FirstDay.stage()=="done" and GameState.day==31 and EstateBusiness.next_tax_day()==60 and EstateBusiness.current_tax_target()>0 and int(GameState.business.get("arrears",0))==0,"first season settled")
	wallet=GameState.gold
	verify(wallet==int(previous.cash) and GameState.last_raid_report.is_empty(),"first-season receipt closed and balance persisted")
	if plan=="save": return
	purchases=[[31,"wpn_mlock_t3_carbine" if skilled else "wpn_mlock_t2_iron"],[39,"helm_t2_steel"]]
	jobs=[[33,"workshop"],[40,"winch"]]
	if skilled or plan=="rush":
		purchases.append([42,"legs_t2_iron"])
		jobs.append([43,"gate"])
	if plan=="rush":
		purchases.append([45,"arm_t2_chain"])
		jobs.append_array([[46,"workshop"],[48,"winch"]])


func _reserve_material(id: String) -> bool:
	if GameState.day>=51 or plan=="save": return false
	if id=="ore_iron" and forged<_forge_goal(): return true
	return jobs.any(func(job): return EstateBusiness.FACILITIES[job[1]][1]==id)


func _forge_goal() -> int:
	if plan=="save": return 0
	return 4 if plan=="rush" else (2 if skilled else 1)


func _reserve_cash() -> int:
	# Leave operating cash for two or three bad nights, stop building on day 51.
	return 120 if plan=="rush" else 300


func _buy_upgrade(id: String) -> bool:
	var slot := GameState.slot_for_item_def(id)
	var old: ItemInstance = GameState.equip_slots[slot]
	var shop := ShopModal.new()
	add_child(shop)
	shop.open_shop("smith")
	shop._set_filter("ranged" if ItemDB.get_item(id).cat=="weapon" else "armor")
	var offer: Dictionary = shop._offers.get(id,{})
	if offer.is_empty() or offer.locked or wallet<int(offer.price)+GameState.get_insure_all_cost()+ceili(float(offer.price)*0.12)+_reserve_cash():
		shop.free()
		return false
	var before := {}
	for source in [GameState.backpack,GameState.stash]:
		for it in source.items: before[it.uid] = true
	shop._selection=id
	shop._transact()
	verify(GameState.equip_slots[slot]==old,"purchase preserves loadout")
	for source in [GameState.backpack,GameState.stash]:
		for it in source.items:
			if it.def_id!=id or before.has(it.uid): continue
			var grid := TarkovGridView.new()
			grid.stash_access=true
			grid.bind_inventory(source,GameState.stash if source==GameState.backpack else GameState.backpack,18)
			grid.equip_instance(it,slot)
			grid.free()
			break
	shop.free()
	var bought: ItemInstance = GameState.equip_slots[slot]
	verify(bought!=null and bought.def_id==id,"player equipped "+id)
	if stopping: return false
	_book("gear",-int(offer.price))
	# Keep the previous owned piece, not its resale estimate.
	if old!=null and GameState.backpack.get_by_uid(old.uid)!=null:
		verify(GameState.backpack.transfer_to(old,GameState.stash)==1,"store displaced gear")
	var price := GameState.get_insure_all_cost()
	verify(price>0 and GameState.insure_all_equipped().ok and bought.insured,"insure the upgrade")
	_book("insurance",-price)
	daily.upgrade=id
	verify(SaveSystem.save_game(),"save insurance")
	_check_disk("upgrade")
	return true


# An optional recording starts from this run's actual save, not a wallet grant.
func _development() -> void:
	_regular_upgrades()
	if stopping: return
	if plan=="grow" and skilled and GameState.day==57 and OS.get_environment("LAF_TERRACE_CAPTURE")=="1":
		verify(SaveSystem.save_game(),"capture clean day-57 save")
		verify(DirAccess.copy_absolute(SaveSystem.save_path,log_dir.path_join("terrace_entry.json"))==OK,"copy recording checkpoint")
	if plan!="terrace" or GameState.day>=60: return
	# Both profiles check the same surplus after ordinary development.
	for i in Terrace.IDS.size():
		var key: String = Terrace.IDS[i]
		if Terrace.built(key) or GameState.day<[36,45,54][i]: continue
		var q := Terrace.quote(key)
		daily.considered=key
		daily.available=q.free
		if not q.ok: break
		var target := EstateBusiness.current_tax_target()
		var credit := EstateBusiness.freight_credit()
		var stock := _inventory(GameState.to_save_dict())
		verify(Terrace.commission(key).is_empty() and Terrace.built(key),"terrace completion")
		_book("terrace",-int(q.cost))
		daily.project=key
		daily.retained=wallet
		verify(wallet>=Terrace.reserve() and target==EstateBusiness.current_tax_target(),"tax and working cash protected")
		verify(credit==EstateBusiness.freight_credit() and stock==_inventory(GameState.to_save_dict()),"terrace is not merchandise")
		_check_disk("terrace "+key)
		break


func _regular_upgrades() -> void:
	var day := GameState.day
	if plan=="save" or day>=51: return
	if not purchases.is_empty() and day>=purchases[0][0] and _buy_upgrade(purchases[0][1]):
		purchases.pop_front()
	if stopping: return
	if not jobs.is_empty() and day>=jobs[0][0]:
		var key: String = jobs[0][1]
		var rank := EstateBusiness.level(key)
		var price := EstateBusiness.upgrade_price(key,rank)
		var ore: String = EstateBusiness.FACILITIES[key][1]
		var stock := GameState.count_all_owned(ore)
		var need := 2+rank*2
		if wallet>=price+_reserve_cash() and stock>=need:
			EstateBusiness.upgrade(key)
			verify(EstateBusiness.level(key)==rank+1 and GameState.count_all_owned(ore)==stock-need,"facility materials")
			_book("build",-price)
			jobs.pop_front()
			daily.facility=key
			daily.materials={ore:need}
			_check_disk("facility")
	if plan=="rush" and day in [43,49] and GameState.stash_level<2:
		var price: int = GameState.STASH_UPGRADE_COSTS[GameState.stash_level]
		if wallet>=price+_reserve_cash():
			verify(GameState.upgrade_stash(),"expand warehouse")
			_book("invest",-price)
			verify(SaveSystem.save_game(),"save warehouse")
			_check_disk("warehouse")
	if forged<_forge_goal() and day>=next_forge:
		var target: ItemInstance = GameState.equip_slots.primary
		if target.def_id=="wpn_shortsword": target=GameState.equip_slots.secondary
		if target.def_id=="wpn_mlock_t1_rust" or GameState.count_all_owned("ore_iron")<1: return
		var price := GameState.reforge_cost(target,false)
		if wallet<price+_reserve_cash(): return
		var before := GameState.count_all_owned("ore_iron")
		verify(GameState.reforge_gear(target,false).ok and GameState.count_all_owned("ore_iron")==before-1,"reforge consumes iron")
		_book("reforge",-price)
		forged+=1
		next_forge=day+4
		daily.rolled=target.quality
		daily.get_or_add("materials",{})
		daily.materials.ore_iron=int(daily.materials.get("ore_iron",0))+1
		_check_disk("reforge")


# Mine one exposed seam on a trip if an upcoming improvement needs it.
# No generated tiles, inventory grants or cost approximations.
func _mine_materials() -> void:
	if plan=="save" or GameState.day>=50 or GameState.hp<35: return
	var id := ""
	if not jobs.is_empty():
		var key: String = jobs[0][1]
		var material: String = EstateBusiness.FACILITIES[key][1]
		if GameState.count_all_owned(material)<2+2*EstateBusiness.level(key): id=material
	if id.is_empty() and GameState.count_all_owned("ore_iron")<_forge_goal()-forged: id="ore_iron"
	if id.is_empty(): return
	await _mine_ore(id)
