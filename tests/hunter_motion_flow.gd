extends Node
## Exercise the live layered renderer, with no explicit NPC outfit override.
const KITS := {"hunter":"arm_hunter_coat","light":"arm_t3_spider","heavy":"arm_t5_obsidian","utility":"arm_t1_padded","unarmored":""}
const ITEMS := ["wpn_shortsword","wpn_blade_t5_crimson","wpn_dag_t4_phantom","wpn_spear_t6_longinus",
	"wpn_axe_t4_exec","wpn_mace_t4_inquisitor","wpn_flail_t4_hell","wpn_shd_t6_aegis",
	"wpn_sbow_t4_crimson","wpn_lbow_t6_starfall","wpn_xbow_t5_phantom","wpn_mlock_t6_abyss",
	"wpn_hcan_t4_mortar","item_torch","pot_heal"]
const RUN := CharacterRig.AnimState.RUN
const IDLE := CharacterRig.AnimState.IDLE
var checks := 0
var failures := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<12: push_error(msg)


func _ready() -> void:
	SaveSystem.save_path = "user://motion_%d.json"%OS.get_process_id()
	GameState.reset_new_game()
	var rig := CharacterRig.new()
	add_child(rig)
	for family: String in KITS:
		GameState.equip_slots.armor = null if KITS[family]=="" else ItemInstance.create(KITS[family])
		for id: String in ITEMS:
			rig.set_held_item(id)
			rig.update_rig(.1,RUN,1,0,false,false,0)
			check(rig._detail.armor==KITS[family] and rig.held_spr.is_visible_in_tree(),family+" / "+id)
			var right := _cycle(rig,1)
			var left := _cycle(rig,-1)
			var mirrored := true
			for i in right.size():
				if right[i].distance_to(left[i]*Vector2(-1,1))>.02: mirrored=false
			check(mirrored,"Both feet and grip mirror together "+id)
			if rig._held_kind in ["shortbow","longbow","crossbow","matchlock","handcannon"]:
				for side in [-1,1]:
					for pitch in [-1.25,0.,1.25]:
						var target := Vector2(0,-45)+Vector2(side*cos(pitch),sin(pitch))*160
						var muzzle := rig.pose_ranged_shot(target,true)
						rig.update_rig(.016,RUN,side,target.angle(),false,false,side*2)
						check(muzzle.distance_to(rig.get_muzzle_global_pos())<.01 and rig.held_spr.global_transform.x.normalized().dot(muzzle.direction_to(target))>.999,"Release mismatch "+id)
						check(rig.hand_socket.global_position.distance_to(rig._motion.to_global(rig._motion.wrist))<.01,"Stale wrist on firing tick "+id)
					for state in [CharacterRig.AnimState.JUMP,CharacterRig.AnimState.FALL,CharacterRig.AnimState.HANG]:
						var mark := Vector2(160*side,-23)
						rig.update_rig(.04,state,side,mark.angle(),false,false)
						rig.grip_hook(state==CharacterRig.AnimState.HANG,Vector2(0,-80))
						var port := rig.pose_ranged_shot(mark,false)
						check(rig._motion.shoulder.distance_to(rig._motion.wrist)<24 and rig._motion.hooked==(state==CharacterRig.AnimState.HANG),"Air reach and hook "+id)
						rig.update_rig(.016,state,side,mark.angle(),false,false)
						check(port.distance_to(rig.get_muzzle_global_pos())<.01,"Air shot held "+id)
					rig.grip_hook(false,Vector2.ZERO)
			rig.update_rig(.22,IDLE,1,0,false,false,0.)
			check(not rig._motion.running and rig._motion.visible,"Plant on stop "+id)
			rig.set_search_pose(true)
			rig.update_rig(.02,IDLE,1,0,false,false)
			check(not rig._motion.visible and not rig.held_spr.is_visible_in_tree() and rig._body_art.is_visible_in_tree() and rig._layers[CharacterRig.Part.SHIRT].frame_coords.x==CharacterRig.Pose.KNEEL,"No stray arms during search "+id)
			rig.set_search_pose(false)
			if rig._held_kind in ["sword","blade","spear","axe","mace","dagger","shield","flail"]:
				for side in [-1,1]:
					_ground_transitions(rig,side)
	rig.free()
	print("HUNTER MOTION | %d checks | %d failures"%[checks,failures])
	AudioManager.quit_game(1 if failures else 0)


func _cycle(rig: CharacterRig, side: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var angle := PI if side<0 else 0.
	var distance := CharacterRig.STRIDE_PIXELS/24.
	var connected := true
	var smooth := true
	var phases := {}
	for i in 24:
		rig.update_rig(1./60.,RUN,side,angle,false,false,side*distance)
		var p := rig.hand_socket.global_position
		if p.distance_to(rig._motion.to_global(rig._motion.wrist))>.01: connected=false
		if i>0 and points.back().distance_to(p)>2.5: smooth=false
		points.append(p)
		phases[snappedf(rig._motion.cycle,.001)]=true
	var label := rig._detail.armor+" "+rig._held_id
	check(phases.size()==24 and rig._motion.visible and rig._gait.visible and not rig._layers[CharacterRig.Part.LEGS].visible and rig._body_art.is_visible_in_tree() and not rig.rear_arm.visible,"Single gait "+label)
	check(connected and smooth and points.front().distance_to(points.back())<2.5,"Hand discontinuity "+label)
	check(points.any(func(p: Vector2)->bool: return p.distance_to(points.front())>1.25),"Fixed grip "+label)
	return points


func _ground_transitions(rig: CharacterRig, side: int) -> void:
	var label := rig._detail.armor+" "+rig._held_id+" "+str(side)
	var dt := 1./60.
	var angle := PI if side<0 else 0.
	rig.update_rig(.1,RUN,side,angle,false,false,0.)
	for step in 3:
		if step==2 and rig._held_kind=="dagger": continue # airborne spin key
		var entry := rig.hand_socket.global_position
		rig.trigger_windup(12*dt,step,step==2)
		rig.update_rig(0.,RUN,side,angle,false,false,0.)
		check(entry.distance_to(rig.hand_socket.global_position)<.02,"Windup starts from carried grip "+label)
		var stride := rig._stride
		var planted := true
		for i in range(1,12):
			rig.sync_melee_pose(PlayerSide.MeleePhase.WINDUP,(12-i)*dt,{})
			rig.update_rig(dt,RUN,side,angle,false,false,side*2.)
			if not rig._motion.visible or rig._motion.cycle==stride*.25 or not rig._gait.visible or rig._gait.global_position.distance_to(rig.global_position)>.01: planted=false
			stride=rig._stride
		check(planted,"Feet continue on the ground during windup "+label)
		rig.trigger_swing(step,step==2,"",true)
		rig.sync_melee_pose(PlayerSide.MeleePhase.ACTIVE,.09,{"active":.09})
		rig.update_rig(0.,RUN,side,angle,false,false,0.)
		var impact := rig.hand_socket.global_position
		var edge := rig.get_muzzle_global_pos()
		# The flail handle is painted diagonally. Its end marker, not the
		# atlas rectangle's horizontal edge, defines the axis of the grip.
		var axis := impact.direction_to(edge) if rig._held_kind=="flail" else rig.held_spr.global_transform.x.normalized()
		check(rig._motion.visible and side*impact.x>16. and axis.x*side>.999 and absf(axis.y)<.01,"Contact on first active tick "+label)
		rig.update_rig(dt,RUN,side,angle,false,false,0.)
		check(impact.distance_to(rig.hand_socket.global_position)<.02 and edge.distance_to(rig.get_muzzle_global_pos())<.02,"Hit-stop holds both points "+label)
		var ground_clear := true
		for i in 12:
			rig.sync_melee_pose(PlayerSide.MeleePhase.RECOVERY,(12-i)*dt,{"recovery":12*dt})
			rig.update_rig(dt,RUN,side,angle,false,false,side*2.)
			if rig._held_kind in ["axe","mace"]:
				var extent := Vector2(49,16) if rig._held_kind=="axe" else Vector2(50,12)
				if rig.held_spr.to_global(extent).y>0.01: ground_clear=false
		if rig._held_kind in ["axe","mace"]: check(ground_clear,"Heavy head above ground "+label)
		var last := rig.hand_socket.global_position
		rig.cancel_swing()
		rig.update_rig(0.,RUN,side,angle,false,false,0.)
		check(last.distance_to(rig.hand_socket.global_position)<1.,"Recovery lands on current stride "+label)
	for guard in [false,true]:
		rig.set_combat_stance(1.,guard)
		rig.update_rig(.08,RUN,side,angle,false,false,side*3.)
		check(rig._motion.visible and rig._motion.running and rig._motion.intent>0.99,"Moving charge or guard "+label)
	rig.set_combat_stance(0.,false)
	rig.update_rig(.1,IDLE,side,angle,false,false,0.)
