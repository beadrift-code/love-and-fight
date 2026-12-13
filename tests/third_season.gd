extends "res://tests/season_pressure.gd"
## Read a paid season-two or season-three checkpoint. No added equipment, money or tax resets.
const Terrace := preload("res://scripts/data/estate_terrace.gd")
const Salon := preload("res://scripts/data/estate_salon.gd")
var plan := OS.get_environment("LAF_THIRD_PLAN")


func _run() -> void:
	bill_day=120 if OS.get_environment("LAF_CONTINUE_FOURTH")=="1" else 90
	await super._run()


func _start_balance() -> void:
	wallet=GameState.gold
	verify(plan in ["keep","host"],"unknown plan")
	verify(FirstDay.stage()=="done" and GameState.day==bill_day-29 and EstateBusiness.next_tax_day()==bill_day,"load next season")
	verify(GameState.last_raid_report.is_empty() and GameState.patron_seed==104729*(series+1),"journal linked to actual save")
	verify(int(GameState.business.get("arrears",0))==0 and EstateBusiness.freight_credit()==0,"previous bill clear")


func _development() -> void:
	if GameState.day>=bill_day: return
	var day := GameState.day-(bill_day-30)
	# Both branches also budget for warehouse expansion from actual savings.
	if day>=8 and GameState.stash_level==0:
		var price: int = GameState.STASH_UPGRADE_COSTS[0]
		if wallet>=price+Terrace.reserve():
			verify(GameState.upgrade_stash(),"expand with ordinary savings")
			_book("invest",-price)
			verify(SaveSystem.save_game(),"save warehouse")
			_check_disk("expanded storage")
	if plan=="keep" and skilled and day==29:
		verify(SaveSystem.save_game(),"capture before tax")
		verify(DirAccess.copy_absolute(SaveSystem.save_path,log_dir.path_join("salon_entry.json"))==OK,"recording checkpoint")
	if plan!="host" or day<8: return
	var guests := Terrace.guests()
	var guest := guests[0] if not guests.is_empty() else ""
	var offers := ["museum","supper"]+Salon.RARE
	for i in offers.size():
		var key: String=offers[i]
		if day<[8,10,12,16,20][i] or Salon.owned(key): continue
		var q := Salon.quote(key,guest)
		if not q.ok: continue
		var tax := EstateBusiness.current_tax_target()
		var credit := EstateBusiness.freight_credit()
		var before := _inventory(GameState.to_save_dict())
		var bond := GameState.get_affection(guest)
		var reward := ""
		if key=="supper" and not GameState.girls_state[guest].get("reward_claimed",false) and bond+Salon.BOND>=GameState.BOND_THRESHOLDS[2]:
			reward=ItemDB.get_girl(guest).get("reward_item","")
		verify(Salon.purchase(key,guest).is_empty(),"purchase "+key)
		_book("salon",-int(q.cost))
		daily.project=key
		daily.held=Terrace.reserve()
		daily.retained=wallet
		verify(wallet>=Terrace.reserve() and tax==EstateBusiness.current_tax_target(),"protected tax")
		var after := _inventory(GameState.to_save_dict())
		if not reward.is_empty():
			daily.gift=reward
			_adjust(before.stock,reward,1)
			verify(GameState.girls_state[guest].reward_claimed and after.uids.has_all(before.uids.keys()),"bond gift, existing inventory retained")
			verify(after.uids.size()<=before.uids.size()+1,"at most one additional gift UID")
		else: verify(before.uids==after.uids,"unchanged inventory identity")
		verify(credit==EstateBusiness.freight_credit() and before.stock==after.stock and before.basis==after.basis,"no duplicate stock")
		if key=="supper":
			verify(GameState.get_affection(guest)==bond+Salon.BOND and not Salon.quote(key,guest).ok,"honoured once")
		else: verify(Salon.owned(key),"stored ownership")
		_check_disk("salon "+key)
		break
