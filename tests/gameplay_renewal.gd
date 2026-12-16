extends Node
## Exercise the input path as well as the settlement and save boundaries.
const Card := preload("res://scripts/ui/counter_item_card.gd")
var checked := 0
var failed := 0


func check(ok: bool, message: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error(message)


func _ready() -> void:
	await get_tree().process_frame
	AudioManager.muted = true
	SaveSystem.save_path = "user://gameplay_renewal_%d.json" % OS.get_process_id()
	GameState.reset_new_game()
	GameState.dismiss_guide()
	_lens()
	_parcels()
	_session()
	_protection()
	SaveSystem.delete_save()
	print("GAMEPLAY RENEWAL | %d checks | %d failures" % [checked,failed])
	AudioManager.quit_game(1 if failed else 0)


func _button(card: Card, at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	card._gui_input(event)


func _move(card: Card, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	card._gui_input(event)


func _pad(card: Card, action: StringName, pressed: bool) -> void:
	var command := InputEventAction.new()
	command.action = action
	command.pressed = pressed
	card._gui_input(command)


func _lens() -> void:
	var card := Card.new()
	card.compact = true
	add_child(card)
	card.display(Card.IDS[0],0,1,879)
	card.toggle_lens()
	var first := card._site(0)
	var empty := card.art_bounds().position+Vector2(3,3)
	_button(card,first,true)
	card._process(.21)
	_button(card,first,false)
	card._process(.5)
	check(not card.spinning and card.found.is_empty(),"Early release cancels a partial observation")
	_button(card,first,true)
	card._process(.22)
	_move(card,empty)
	card._process(.36)
	check(card.found.is_empty() and card._heat==0,"Sliding off the clue interrupts the dwell")
	_move(card,first)
	check(card._heat>.98,"A clue glints under the glass")
	card._process(.16)
	check(card.found.is_empty(),"A new dwell cannot inherit partial progress")
	card._process(.15)
	_button(card,first,false)
	check(card.found==[0] and card.opinion.has("hint") and not card.revealed,"Holding and stopping discovers just the first mark")
	var here := card.lens_pos
	_pad(card,"ui_right",true)
	_pad(card,"ui_right",false)
	check(card.lens_pos==here+Vector2(10,0),"Directional focus nudges freely, without snapping to evidence")
	card._process(.4)
	var delta := (card._site(1)-card.lens_pos)/10
	for axis in ["x","y"]:
		var step: String = ("ui_right" if delta.x>0 else "ui_left") if axis=="x" else ("ui_down" if delta.y>0 else "ui_up")
		for i in absi(roundi(delta[axis])):
			_pad(card,step,true)
			_pad(card,step,false)
	_pad(card,"ui_accept",true)
	card._process(.31)
	_pad(card,"ui_accept",false)
	check(card.found==[0,1] and not card.opinion.has("id"),"Two marks found with mouse and directional actions give a family only")
	_move(card,first)
	check(card._key_site==0,"A found mark can be revisited")
	card.queue_free()


func _parcels() -> void:
	GameState.day = 7
	for scenario in [[.44,86],[.52,100],[.60,122]]:
		var v := EstateBusiness._make_visitor(1,0)
		v.offer=100
		v.patience=scenario[0]
		var opinion_seed := int(v.opinion_seed)
		for i in 3:
			check(EstateBusiness.inspect_mark(v.id,opinion_seed,i).is_empty(),"Record a genuine mark")
			if i==1: check(v.offer==100 and v.has("reaction"),"Price warning precedes the possible revision")
		check(v.offer==scenario[1] and int(v.old_offer)==100,"Third observation follows seller temperament")
		check(SaveSystem.load_game(),"Parcel reload")
		v=EstateBusiness.visitor()
		check(EstateBusiness.inspect_mark(v.id,opinion_seed,2).is_empty() and v.offer==scenario[1] and v.found.size()==3,"Reload and revisit cannot change price twice")
	var protected := FirstDay.first_seller()
	protected.found = [0,1,2]
	protected.patience = .61
	EstateBusiness._watch_lens(protected)
	check(protected.offer==28 and not protected.has("old_offer"),"Opening guest always accepts 28 copper")
	var negotiated := {"haggled":true,"offer":87,"found":[2,1,0],"patience":.6}
	EstateBusiness._watch_lens(negotiated)
	check(negotiated.offer==87,"A bargain cannot be repriced")
	var preview := EstateBusiness._make_visitor(1,0)
	var path := SaveSystem.save_path
	SaveSystem.save_path = "user://missing_renewal_dir_%d/fail.json" % OS.get_process_id()
	check(not EstateBusiness.inspect_mark(preview.id,preview.opinion_seed,0).is_empty() and EstateBusiness.visitor().found.is_empty(),"Failed evidence save rolls back")
	SaveSystem.save_path = path


func _session() -> void:
	GameState.reset_new_game()
	GameState.day=9
	var purse: Array = []
	var seats: Array = []
	for index in 5:
		var item:=ItemInstance.create("find_rail_regulator")
		GameState.stash.try_place_instance_auto(item)
		var opening := EstateBusiness.valuation(item)
		check(EstateBusiness.start_lot(item,opening).is_empty(),"New physical lot in the same room")
		var a := EstateBusiness.auction()
		if index==0:
			a.wallets[0]=opening+1
			purse=a.wallets.duplicate()
			seats=a.patrons.duplicate(true)
		check(a.wallets==purse and a.patrons==seats,"Same people and remaining money across lots")
		check(a.placed==[0,1,1,1,2][index],"Only sold lots reduce demand")
		a.entry.fill(opening) # Isolate purse limits from willingness to enter.
		a.caps=[opening*2,0 if index==0 else opening,0,0,0,0]
		if index==2:
			a.caps.fill(0)
			check(EstateBusiness.settle_lot().is_empty() and GameState.stash.get_by_uid(item.uid)!=null,"Unsold physical lot returned")
		else:
			check(EstateBusiness.record_bid().is_empty(),"Opening bid")
			var buyer := int(EstateBusiness.last_real_bid(a).buyer)
			check(buyer==(0 if index==0 else 1),"Spent buyer cannot bid beyond the remaining purse")
			if index==1:
				var attempt := EstateBusiness.shill_bid(.25)
				check(attempt.ok and not attempt.accepted,"Failed shill does not spend any buyer money")
			else:
				if index==0:
					var path := SaveSystem.save_path
					SaveSystem.save_path="user://missing_renewal_dir_%d/no.json" % OS.get_process_id()
					check(not EstateBusiness.settle_lot().is_empty(),"Failed hammer save reports failure")
					SaveSystem.save_path=path
					var rolled := EstateBusiness.auction()
					check(rolled.active and rolled.wallets==purse,"Restored purse, bid and escrow after write failure")
				check(EstateBusiness.settle_lot().is_empty() and EstateBusiness.settle_lot().is_empty(),"Settlement is idempotent")
				purse[buyer]=int(purse[buyer])-opening
		check(SaveSystem.load_game() and EstateBusiness.auction().wallets==purse,"Only the actual sale spends the gross amount once")
	var invalid := GameState.to_save_dict()
	invalid.business.auction.wallets[1] = -1
	check(not SaveSystem.Schema.valid(invalid),"Negative buyer balance rejected")
	GameState.day+=3
	check(EstateBusiness.auction().is_empty(),"New session starts fresh")


func _protection() -> void:
	GameState.reset_new_game()
	GameState.active_partner_id = ""
	GameState.secondary_partner_id = ""
	for key in GameState.equip_slots: GameState.equip_slots[key] = null
	var hunter:=PlayerSide.new()
	add_child(hunter)
	hunter.set_physics_process(false)
	var counts: Dictionary = {}
	for d in ArmorBagsCatalog.build_all().values():
		if d.cat not in ["helmet","armor","legs"]: continue
		var slot: String=d.cat
		counts[slot]=int(counts.get(slot,0))+1
		var piece := ItemInstance.create(d.id)
		piece.affixes = []
		GameState.equip_slots[slot] = piece
		check(GameState.get_max_hp()==100+int(d.hp_bonus),"Single intact protection bonus "+d.id)
		var mods := GameState.get_accessory_modifiers()
		if slot=="armor":
			match GameState.armor_cut():
				"light": check(mods.roll_cd_mult<1,"Light roll cooldown")
				"medium":
					var expected := 5.0*(1.15 if d.armor_class==6 else .7)*.80*(.9 if d.trait=="guard" else 1.)
					check(is_equal_approx(GameState.resolve_armor_hit(GameState.get_armor_protection(),40,10,6,0).wear_by_slot.armor,expected),"Medium plate durability "+d.id)
				"heavy": check(mods.speed_bonus<0,"Heavy movement penalty")
				_: check(false,"Missing armor cut")
			match GameState.armor_trait():
				"crafts": check(is_equal_approx(mods.repair_discount,.15),"Smith discount")
				"guard": check(mods.chest_wear_mult<=.90,"Guard chest wear")
				"shadow": check(is_equal_approx(mods.noise_mult,.70) and mods.roll_iframe_bonus>.03,"Stealth")
				"hunter": check(is_equal_approx(mods.all_crit_bonus,.04),"Hunter critical chance")
				"holy": check(mods.immune_fracture and mods.immune_bleed,"Holy immunities")
				"explorer": check(mods.carry_bonus==4,"Explorer capacity")
				"blood": check(mods.lifesteal_bonus>0 and mods.heal_bonus<0,"Blood pact trade-off")
				_: check(false,"Missing armor trait")
		piece.durability=0
		check(GameState.get_max_hp()==100 and GameState.armor_cut().is_empty() and GameState.get_helmet_light_bonus()==0 and hunter.rig.headlamp_strength()==0 and GameState.get_accessory_speed_bonus()==0,"Broken effects disabled "+d.id)
		GameState.equip_slots[slot]=null
	check(counts=={"helmet":30,"armor":42,"legs":30},"Complete armor catalogue")
	for key in ["helm_t6_crimson","arm_crimson_aegis","legs_t6_crimson"]:
		var piece := ItemInstance.create(key)
		piece.affixes=[]
		GameState.equip_slots[GameState.slot_for_item_def(key)]=piece
	GameState.hp=GameState.get_max_hp()
	check(GameState.hp==240,"Full base health cap")
	var protection := GameState.get_armor_protection()
	var high := GameState.resolve_armor_hit(protection,40,10,3,3,GameState.ARMOR_HIGH)
	var low := GameState.resolve_armor_hit(protection,40,10,3,3,GameState.ARMOR_LOW)
	check(high.wear_by_slot.helmet>high.wear_by_slot.legs and low.wear_by_slot.legs>low.wear_by_slot.helmet,"Directional wear")
	check(hunter.take_ballistic_damage(40,10,3,Vector2(100,0)) and is_equal_approx(hunter.velocity.x,32.5) and GameState.hp==233,"Real high armor mitigation and knockback")
	hunter._invuln_timer=0
	GameState.stamina=100
	var before:=GameState.get_armor_protection()
	check(hunter.try_dodge_roll() and not hunter.take_ballistic_damage(40,10,3,Vector2.ZERO) and before==GameState.get_armor_protection(),"A dodge prevents damage and wear")
	GameState.apply_armor_wear(2000)
	check(GameState.hp==100 and GameState.get_max_hp()==100,"Breaking armor clamps health safely")
	GameState.gold=10000
	var cost:=GameState.get_repair_all_cost()
	check(cost>0 and GameState.repair_all_equipped().ok and GameState.gold==10000-cost and GameState.get_max_hp()==240 and GameState.hp==100,"Repair restores capacity without healing")
	hunter.queue_free()
