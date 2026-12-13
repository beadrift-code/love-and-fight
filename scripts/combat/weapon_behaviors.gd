class_name WeaponBehaviors
extends RefCounted
## 13 类武器专属玩法行为库（近战 8 类 + 远程 5 类）：
## - 差异化连击段数（匕首 4 连 / 剑刀枪 3 连 / 斧锤 2 段重击）
## - 按住左键蓄力/持续技能（匕首穿刺、刀拔刀居合、剑突刺、斧裂地劈、锤震地浮空、连枷越转越猛、长枪冲锋钉墙、盾持续格挡、短弓三连射、长弓拉满必暴穿透、火绳枪精瞄）
## - 仅剑、刀可弹反。盾与近战联动，链枷牵引，弓后撤，弩蓄瞄，火绳铳弹射，手炮扇射。
## - 空中下劈（空中按住 S + 左键：命中敌人或机关向上弹起）


static func combo_max_steps(subtype: String) -> int:
	match subtype:
		"dagger": return 4
		"axe", "mace": return 2
		"flail", "shield": return 2
		_: return 3


static func combo_step_mult(subtype: String, step: int) -> float:
	match subtype:
		"dagger":
			return [0.92, 0.96, 1.05, 1.38][clampi(step, 0, 3)]
		"axe", "mace":
			return [1.05, 1.42][clampi(step, 0, 1)]
		"flail", "shield":
			return [1.0, 1.28][clampi(step, 0, 1)]
		_:
			return [1.0, 1.05, 1.35][clampi(step, 0, 2)]


static func shot_sound(subtype: String) -> String:
	match subtype:
		"shortbow": return "sfx_wpn_shortbow"
		"longbow": return "sfx_wpn_longbow"
		"handcannon": return "sfx_shotgun"
		"matchlock": return "sfx_gunshot"
		_: return "sfx_crossbow"


static func charge_threshold(subtype: String) -> float:
	match subtype:
		"dagger": return 0.28
		"sword": return 0.34
		"spear": return 0.36
		"blade": return 0.40
		"mace": return 0.44
		"axe": return 0.46
		"shortbow": return 0.30
		"longbow": return 0.52
		"matchlock": return 0.36
		"flail", "shield": return 0.18
		_: return 0.0


## 右键武器专属副技能路由（返回 true 表示已触发）
static func perform_alt_skill(p: PlayerSide, wdef: Dictionary, target_pos: Vector2) -> bool:
	if GameState.stamina < PlayerSide.Moves.ALT_COST or p.reload_timer > 0 or p._plunge_active: return false
	if not _perform_alt(p,wdef,target_pos): return false
	p.spend_stamina(PlayerSide.Moves.ALT_COST)
	return true


static func _perform_alt(p: PlayerSide, wdef: Dictionary, target_pos: Vector2) -> bool:
	var wtype: String = str(wdef.get("wtype", "melee"))
	var subtype: String = str(wdef.get("subtype", "sword"))
	var center: Vector2 = p.global_position + Vector2(0, -19)
	if absf(target_pos.x - center.x) > 4.0:
		p.facing = 1 if (target_pos.x - center.x) >= 0.0 else -1
	var aim_dir: Vector2 = (target_pos - center).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(p.facing, 0)

	if wtype == "melee" and subtype in ["sword","blade"]:
		return p.try_parry(PlayerSide.Moves.parry_seconds(wdef))

	if p._alt_skill_cd > 0.0 or p.roll_timer > 0.0 or p.med_timer > 0.0:
		return false

	match subtype:
		"dagger":
			# 疾步侧闪：低耐力快闪后撤/侧移，方便绕背刺杀
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.45
			p._invuln_timer = maxf(p._invuln_timer, 0.18)
			var hop_dir: float = -float(p.facing)
			WeaponVfx.spawn_afterimage(p.rig, Color(0.81, 0.66, 0.96, 0.58))
			if p.rig != null: p.rig.trigger_strike(Vector2(p.facing, 0), 0, false, "sidestep")
			p.velocity = Vector2(hop_dir * 225.0, -95.0 if p.is_on_floor() else p.velocity.y * 0.5)
			AudioManager.play_sfx("sfx_dodge", -6.0, 0.10, 0, 1.25)
			AudioManager.play_sfx("sfx_wpn_dagger_swing", -4.5, 0.12)
			AtmosphereEngine.flash(p.get_parent(), center, Color("#b980f0"), 48.0, 0.14)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center, aim_dir, 6, Color("#d4a8ff"))
			Fx.play_vfx(p.get_parent(), "poof", p.global_position + Vector2(0, -10), 0.32)
			return true

		"axe":
			# 破防重踢：近身猛踹推开怪群、高额破韧并打断起手
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.85
			if p.rig != null: p.rig.trigger_strike(Vector2(p.facing, 0), 0, false, "kick")
			p.velocity.x += float(p.facing) * 75.0
			AudioManager.play_sfx("sfx_wpn_axe_swing", -3.5, 0.08)
			AtmosphereEngine.flash(p.get_parent(), center + Vector2(p.facing * 12.0, 0.0), Color("#ff8a3d"), 56.0, 0.15)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center + Vector2(p.facing * 10.0, 2.0), Vector2(p.facing, -0.35), 7, Color("#ffaa55"))
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), center + Vector2(p.facing * 8.0, 4.0), Vector2(p.facing, -0.1), 36.0, 0.42, "axe")
			for e in p.get_tree().get_nodes_in_group("enemy"):
				var dvec := (e as CaveEnemy).melee_target(center) - center
				if absf(dvec.y) < 34.0 and absf(dvec.x) <= 46.0 and signf(dvec.x if absf(dvec.x) > 2.0 else float(p.facing)) == float(p.facing):
					if not p.can_reach_enemy(e): continue
					if e.has_method("apply_poise_damage"):
						e.call("apply_poise_damage", 42.0, Vector2(p.facing * 230.0, -80.0))
					e.set("velocity", Vector2(p.facing * 210.0, -75.0))
					if e.has_method("try_apply_wall_pin"):
						e.call("try_apply_wall_pin", float(p.facing), 1.35)
			return true

		"mace":
			# 铁壁架势：短暂霸体减伤 65%，顶住攻击反手砸甲
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.90
			p._shield_guard_timer = 0.45
			p._iron_brace_timer = 0.45
			AudioManager.play_sfx("sfx_parry", -4.0, 0.08, 0, 0.85)
			AudioManager.play_sfx("sfx_armor_block", -5.0, 0.08)
			AtmosphereEngine.flash(p.get_parent(), center + Vector2(p.facing * 8.0, 0.0), Color("#edc586"), 52.0, 0.16)
			Fx.play_vfx(p.get_parent(), "shield-block", center + Vector2(p.facing * 10, 0), 0.42)
			return true

		"shield":
			var other: ItemInstance = GameState.equip_slots.secondary
			if GameState.paired_shield() == null or other == null: return false
			var partner := other.combat_definition()
			var move := str(partner.subtype)
			p._alt_skill_cd = float(wdef.get("bash_cooldown",1.1))
			p._shield_guard_timer = 0.66
			p._cancel_melee_swing()
			p.begin_step(p.facing,52.0)
			if p.rig != null: p.rig.trigger_strike(aim_dir,1,true,"thrust")
			WeaponVfx.play_motion(p.get_parent(),center,aim_dir,WeaponVfx.Art.GUARD,62,0.28)
			AudioManager.play_sfx("sfx_armor_block",-4.0,0.08)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not e is CaveEnemy or not p.can_reach_enemy(e): continue
				var offset: Vector2 = e.melee_target(center) - center
				if offset.length() > (86 if move=="sword" else 70) or offset.dot(aim_dir)<-3: continue
				if move == "blade": e.add_bleed_stacks(2)
				var dmg := roundi((wdef.damage*0.65 + partner.damage*0.8) * p.attack_factor(subtype,GameState.get_accessory_modifiers()))
				e.take_combat_hit(dmg,partner.armor_dmg,partner.pen_level,aim_dir*float(wdef.knockback),false,true,55 if move=="mace" else 24,true,2.0,other,{},WeaponVfx.Strike.GUARD,center)
				p.notify_landed_hit("melee")
			return true

		"flail":
			# Hook the nearest visible target along the cast. Heavy anchors pull the hunter.
			var reach := PlayerSide.Moves.reach(wdef)*1.9
			var hooked: CaveEnemy = null
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not e is CaveEnemy or e.hp <= 0: continue
				var offset: Vector2 = e.melee_target(center)-center
				if offset.dot(aim_dir) < 0 or absf(offset.cross(aim_dir)) > e.hit_radius+10: continue
				if offset.length() > reach or not p.can_reach_enemy(e): continue
				reach = offset.length()
				hooked = e
			p._alt_skill_cd = 0.95
			p._flail_fx_timer = 0.24
			p._flail_sweep_radius = 0
			p._flail_fx_target = center + aim_dir*reach
			if hooked != null: p._flail_fx_target = hooked.melee_target(center)
			elif p.tile_world != null:
				var cell := p.tile_world.first_wall(center,p._flail_fx_target)
				if cell != TileWorld.NO_WALL: p._flail_fx_target = p.tile_world.tile_to_world_center(cell.x,cell.y)-aim_dir*8
			if p.rig != null: p.rig.trigger_strike(aim_dir,1,true)
			AudioManager.play_sfx("sfx_chain_swing",-3.0,0.08)
			PhysicsFx.spawn_impact_sparks(p.get_parent(),p.tile_world,p._flail_fx_target,-aim_dir,8,Color("#f5c26b"))
			if hooked != null:
				var heavy := hooked.is_boss() or hooked.mob_weight >= 2
				var pull := Vector2.ZERO
				if heavy: p.begin_step(aim_dir.x,minf(96,reach))
				else:
					pull = Vector2(-signf(aim_dir.x)*clampf((reach-26)*3.4,0,330),-55)
					hooked.apply_stun(0.36)
				hooked.take_combat_hit(roundi(wdef.damage*0.95*p.attack_factor(subtype,GameState.get_accessory_modifiers())),wdef.armor_dmg*1.25,wdef.pen_level,pull,false,true,38.0,true,2.0,null,{},WeaponVfx.Strike.LINK,center)
				p.notify_landed_hit("melee")
			return true

		"spear":
			# 挑空枪花：把面前敌人挑飞至【浮空】，接 X 切弓空中追射！
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.90
			if p.rig != null: p.rig.trigger_strike(Vector2(p.facing, 0), 1, true, "uppercut")
			AudioManager.play_sfx("sfx_spear_thrust", -3.0, 0.08, 0, 1.08)
			AtmosphereEngine.flash(p.get_parent(), center + Vector2(p.facing * 16.0, -8.0), Color("#68f2e8"), 54.0, 0.14)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center, Vector2(p.facing * 0.65, -0.75), 6, Color("#8ef6ff"))
			WeaponVfx.spawn_slash(p.get_parent(), center, Vector2(p.facing * 0.65, -0.75).normalized(), 58.0, "spear", 1, true, int(wdef.get("rarity", 2)), true)
			var base_sp := roundi(float(wdef.damage) * 0.90 * p.attack_factor(subtype,GameState.get_accessory_modifiers()))
			for e in p.get_tree().get_nodes_in_group("enemy"):
				var dv := (e as CaveEnemy).melee_target(center,14.0) - center
				if dv.length() <= 68.0 and signf(dv.x if absf(dv.x) > 4.0 else float(p.facing)) == float(p.facing):
					if not p.can_reach_enemy(e): continue
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", base_sp, float(wdef.get("armor_dmg", 12.0)),
							int(wdef.get("pen_level", 2)), Vector2(p.facing * 45.0, -230.0), false, true, 26.0, true, 3.0,null,{},WeaponVfx.Strike.POINT,center)
					if e.has_method("apply_launch_airborne"):
						e.call("apply_launch_airborne", 0.78, -235.0)
					p.notify_landed_hit("melee")
			return true

		"shortbow","longbow","crossbow","matchlock","handcannon":
			if p._action_cd > 0 or p.grapple_active and subtype in ["shortbow","longbow"]: return false
			if GameState.loaded_rounds() <= 0:
				p.start_reload()
				return false
			_ranged_technique(p,wdef,target_pos)
			return true
	return false


static func _ranged_technique(p: PlayerSide, data: Dictionary, target: Vector2) -> void:
	var family: String = data.subtype
	var native := ItemDB.get_item(data.id) # apply_ranged_skill_gear adds the string and lens once.
	var ammo: String = GameState.primary_mag.ammo_id
	var found := GameState.take_magazine_rounds(GameState.primary_mag,1)
	var launch := p.begin_ranged_shot(target)
	var direction := launch.x
	var muzzle := launch.origin
	var force := 150.0
	var power := 1.0
	var crit := float(native.crit_chance)
	var pierce := int(data.get("pierce",0))
	var bounces := 0
	var count := 1
	var color := Color("#91e7d0")
	p._alt_skill_cd = p.weapon_recovery(1.05)
	p._action_cd = maxf(0.22,float(data.cooldown))
	match family:
		"shortbow","longbow":
			var swift := family == "shortbow"
			p.begin_step(-p.facing,104.0 if swift else 82.0)
			p.velocity.y = -208 if swift else -149
			p._invuln_timer = maxf(p._invuln_timer,0.17)
			WeaponVfx.spawn_afterimage(p.rig,Color("#83e8b4a0"))
			if p.rig != null: p.rig.trigger_strike(direction,0,false,"retreat_shot")
			if not swift:
				force = 270
				pierce += 1
				power = 1.25
		"crossbow":
			var focus := clampf(p._sight_time/PlayerSide.Moves.sight_seconds(data),0.0,1.0)
			power = lerpf(1.25,1.95,focus)
			crit += lerpf(0.14,0.40,focus)
			force = 275
			color = Color("#ffdb73") if focus >= 1 else Color("#8ce6eb")
			if focus >= 1.0:
				WeaponVfx.charged_stroke(p.get_parent(),muzzle,direction,WeaponVfx.Strike.POINT,50)
		"matchlock":
			# The tracer ricochets off rock and exposes a target for a melee follow-up.
			bounces = 2
			power = 1.35
			color = Color("#ffc45e")
			p.eject_spent_case(false)
		"handcannon":
			count = 5
			if direction.y > 0.5 and p.velocity.y > 0:
				p.velocity.y = -150
				p.cushion_fall()
			power = 1.45
			force = 360
			p.begin_step(-p.facing,44.0)
			p._alt_skill_cd = p.weapon_recovery(1.35)
			color = Color("#ff9063")
			p.eject_spent_case(true)
	var prepared := p.consume_reload_bonus()
	var impact_power := power * float(data.pellets if count > 1 else 1) / count
	impact_power *= p.attack_factor(family,GameState.get_accessory_modifiers()) * (1.3 if prepared else 1.0)
	var spent := {"ammo":ammo,"spent":true,"found":found>0}
	var tether := p.consume_tether_crit()
	var speed := float(native.proj_speed)*(1.4 if family == "crossbow" else 1.0)
	var lift := -float(data.get("aim_lift",0.0))*absf(direction.x)*signf(direction.x)
	WeaponVfx.spawn_muzzle_cone(p.get_parent(),muzzle,direction,44.0,0.46 if count>1 else 0.0,family,p.rig)
	AudioManager.play_sfx(shot_sound(family),-3,0.05)
	for i in count:
		var ray := direction.rotated(lift + (i-2)*0.17 if count>1 else lift)
		var projectile := Projectile.spawn(p.get_parent(),p.tile_world,muzzle,ray*speed,
			maxi(1,roundi(data.damage*impact_power)),force/count,color,true,bounces,pierce,false,
			data.pen_level+GameState.get_extra_pen_bonus()+int(prepared),data.armor_dmg*power/count,minf(1,crit),data.gravity_scale)
		projectile.air_drag = data.air_drag
		projectile.flight = Projectile.weapon_flight(family)
		projectile.applies_mark = family in ["shortbow","matchlock"]
		projectile.applies_powder = family in ["matchlock","handcannon"]
		projectile.applies_wall_pin = family == "crossbow"
		projectile.poise_dmg = (34.0 if count == 1 else 12.0) * float(data.get("poise_mult",1.0))
		if i == count / 2: projectile.strike = WeaponVfx.strike_for(family,true)
		projectile.apply_ranged_skill_gear(p,Vector2.ZERO,ammo,tether,found>0)
		projectile.spent_round = spent
	p.emit_weapon_noise(data)
	GameState.state_changed.emit()


## 按住左键蓄满后松开（或达到阈值触发）的专属重招！
static func execute_charged_attack(p: PlayerSide, wdef: Dictionary, target_pos: Vector2, charge_held: float) -> bool:
	if p.med_timer > 0 or p.roll_timer > 0 or p._plunge_active or p.reload_timer > 0: return false
	if GameState.stamina < PlayerSide.Moves.CHARGE_COST: return false
	if wdef.get("wtype","") == "ranged" and GameState.loaded_rounds() <= 0:
		p.start_reload()
		return false
	if not _release_charge(p,wdef,target_pos,charge_held): return false
	p.spend_stamina(PlayerSide.Moves.CHARGE_COST)
	return true


static func _release_charge(p: PlayerSide, wdef: Dictionary, target_pos: Vector2, charge_held: float) -> bool:
	var subtype: String = str(wdef.get("subtype", "sword"))
	var strike := WeaponVfx.strike_for(subtype, true)
	var req: float = charge_threshold(subtype)
	if req <= 0.0 or charge_held < req:
		return false
	var center: Vector2 = p.global_position + Vector2(0, -19)
	if absf(target_pos.x - center.x) > 4.0:
		p.facing = 1 if (target_pos.x - center.x) >= 0.0 else -1
	var aim_dir: Vector2 = (target_pos - center).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(p.facing, 0)
	var mods := GameState.get_accessory_modifiers()
	var base_dmg := float(wdef.damage) * p.attack_factor(subtype,mods)
	var armor_dmg := float(wdef.armor_dmg)
	var pen := int(wdef.pen_level) + GameState.get_extra_pen_bonus()
	if wdef.wtype == "ranged" and p.consume_reload_bonus():
		base_dmg *= 1.3
		pen += 1
	if wdef.wtype == "melee": armor_dmg *= 1.0 + float(mods.armor_dmg_bonus)
	var hit_nodes: Array = []

	match subtype:
		"dagger":
			# 暗影穿刺：化影穿过前方敌人并全部判定为背刺 + 2层流血！
			WeaponVfx.spawn_afterimage(p.rig, Color(0.82, 0.65, 0.98, 0.62))
			if p.rig != null: p.rig.trigger_strike(Vector2(p.facing, 0), 2, true, "thrust")
			p._invuln_timer = maxf(p._invuln_timer, 0.24)
			var dash_vec := Vector2(signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing)) * 116.0, 0.0)
			WeaponVfx.charged_stroke(p.get_parent(), center, dash_vec.normalized(), strike, dash_vec.length())
			AudioManager.play_sfx("sfx_dodge", -5.5, 0.08, 0, 1.30)
			AudioManager.play_sfx("sfx_wpn_dagger_swing", -2.5, 0.08)
			AtmosphereEngine.flash(p.get_parent(), center, Color("#c78dff"), 62.0, 0.16)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center, dash_vec.normalized(), 9, Color("#dfadff"))
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or int(e.get("hp")) <= 0: continue
				var offset := (e as CaveEnemy).melee_target(center) - center
				var dx := offset.x
				if absf(offset.y) < 34.0 and signf(dx) == signf(dash_vec.x) and absf(dx) <= 126.0:
					if not p.can_reach_enemy(e): continue
					if e.has_method("add_bleed_stacks"):
						e.call("add_bleed_stacks", 2)
						if int(e.get("hp")) <= 0: continue
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 2.15)), armor_dmg * 1.3, pen + 1,
							Vector2(signf(dash_vec.x) * 110.0, -60.0), true, true, 24.0, true, 3.5, null, {}, strike, center)
						hit_nodes.append(e)
			p.begin_step(dash_vec.x,94.0)
			p._action_cd = 0.28

		"blade":
			# 拔刀居合：宽幅疾风血月斩 + 直接叠 3 层流血！
			WeaponVfx.spawn_afterimage(p.rig, Color(1.0, 0.35, 0.48, 0.60))
			if p.rig != null: p.rig.trigger_strike(aim_dir, 2, true, "iaido")
			var reach_b: float = PlayerSide.Moves.reach(wdef) * 1.65
			WeaponVfx.charged_stroke(p.get_parent(), center, aim_dir, strike, reach_b)
			AudioManager.play_sfx("sfx_weapon_swap", -4.0, 0.06, 0, 1.18)
			AudioManager.play_sfx("sfx_wpn_blade_swing", -1.5, 0.06)
			AtmosphereEngine.flash(p.get_parent(), center + aim_dir * 16.0, Color("#ff4d6a"), 68.0, 0.17)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center + aim_dir * 14.0, aim_dir, 10, Color("#ff758c"))
			Fx.directional_shake(p.get_tree(), aim_dir, 3.8, 0.11)
			p.begin_step(aim_dir.x,62.0)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or int(e.get("hp")) <= 0: continue
				var to_e := (e as CaveEnemy).melee_target(center) - center
				if to_e.length() <= reach_b and to_e.normalized().dot(aim_dir) > -0.15:
					if not p.can_reach_enemy(e): continue
					if e.has_method("add_bleed_stacks"):
						e.call("add_bleed_stacks", 3)
						if int(e.get("hp")) <= 0: continue
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.85)), armor_dmg * 1.35, pen + 1,
							aim_dir * 210.0, true, true, 34.0, true, 4.4, null, {}, strike, center)
						hit_nodes.append(e)
			p._action_cd = 0.36

		"sword":
			# 贯步突刺：前冲高穿破韧直刺
			WeaponVfx.spawn_afterimage(p.rig)
			if p.rig != null: p.rig.trigger_strike(aim_dir, 2, true, "thrust")
			var reach_sw: float = PlayerSide.Moves.reach(wdef) * 1.55
			WeaponVfx.charged_stroke(p.get_parent(), center, aim_dir, strike, reach_sw)
			p.begin_step(aim_dir.x,68.0)
			AudioManager.play_sfx("sfx_slash", -2.0, 0.06, 0, 1.06)
			AudioManager.play_sfx("sfx_weapon_ready", -5.0, 0.08)
			AtmosphereEngine.flash(p.get_parent(), center + aim_dir * 18.0, Color("#dceeff"), 64.0, 0.15)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center + aim_dir * 14.0, aim_dir, 8, Color("#e8f4ff"))
			Fx.directional_shake(p.get_tree(), aim_dir, 3.4, 0.10)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or int(e.get("hp")) <= 0: continue
				var to_e2: Vector2 = (e as CaveEnemy).melee_target(center) - center
				if to_e2.length() <= reach_sw and to_e2.normalized().dot(aim_dir) > 0.35:
					if not p.can_reach_enemy(e): continue
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.65)), armor_dmg * 1.4, pen + 1,
							aim_dir * 230.0, true, true, 42.0, true, 3.8, null, {}, strike, center)
						hit_nodes.append(e)
			p._action_cd = 0.32

		"axe":
			# 裂地重劈：高跳蓄势劈穿前方整片敌人
			if p.rig != null: p.rig.trigger_strike(aim_dir, 1, true, "slam")
			p.begin_step(aim_dir.x,32.0)
			var reach_ax: float = PlayerSide.Moves.reach(wdef) * 1.50
			WeaponVfx.charged_stroke(p.get_parent(), center, aim_dir, strike, reach_ax)
			if p.is_on_floor():
				WeaponVfx.spawn_slam_shock(p.get_parent(), p.global_position + Vector2(p.facing * 28, 0), 58.0, "axe")
			AudioManager.play_sfx("sfx_wpn_axe_swing", -1.8, 0.06)
			AudioManager.play_sfx("sfx_meteor_slam", -4.0, 0.08)
			AtmosphereEngine.flash(p.get_parent(), p.global_position + Vector2(p.facing * 24, -4), Color("#ff7b33"), 76.0, 0.18)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, p.global_position + Vector2(p.facing * 26, -2), Vector2(p.facing, -0.5), 12, Color("#ff9c47"))
			Fx.directional_shake(p.get_tree(), Vector2(p.facing, 0.6).normalized(), 5.0, 0.14)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or int(e.get("hp")) <= 0: continue
				var to_e3: Vector2 = (e as CaveEnemy).melee_target(center) - center
				if to_e3.length() <= reach_ax and to_e3.normalized().dot(aim_dir) > -0.1:
					if not p.can_reach_enemy(e): continue
					var low_bonus: float = 1.45 if (float(e.get("hp")) < float(e.get("max_hp")) * 0.4 or float(e.get("vulnerable_t")) > 0.0) else 1.0
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.90 * low_bonus)), armor_dmg * 1.6, pen + 1,
							(aim_dir + Vector2(0, -0.3)).normalized() * 280.0, true, true, 58.0, true, 5.0, null, {}, strike, center)
						hit_nodes.append(e)
			p._action_cd = 0.44

		"mace":
			# 震地冲击波：巨额碎甲 + 震飞周围敌人进入【浮空】！
			var hammer_dir := Vector2(p.facing, 0.35).normalized()
			var shock_center := p.global_position + Vector2(p.facing * 18, 0)
			p.begin_step(aim_dir.x,22.0)
			var shock_radius := 89.0
			if p.rig != null: p.rig.trigger_strike(hammer_dir, 1, true, "slam")
			WeaponVfx.charged_stroke(p.get_parent(), shock_center, Vector2.RIGHT, strike, shock_radius)
			if p.is_on_floor():
				WeaponVfx.spawn_slam_shock(p.get_parent(), shock_center, shock_radius, "mace")
			else:
				WeaponVfx.spawn_spin_ring(p.get_parent(), shock_center, shock_radius, "mace")
			AudioManager.play_sfx("sfx_wpn_mace_swing", -2.0, 0.06)
			AudioManager.play_sfx("sfx_meteor_slam", -2.5, 0.06, 0, 0.88)
			AtmosphereEngine.flash(p.get_parent(), shock_center + Vector2(0, -6), Color("#fae078"), 84.0, 0.20)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, shock_center, Vector2(0, -1), 14, Color("#ffe08a"))
			Fx.directional_shake(p.get_tree(), Vector2(0, 1), 5.8, 0.16)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or int(e.get("hp")) <= 0: continue
				if (e as CaveEnemy).melee_target(shock_center,0.0).distance_to(shock_center) <= shock_radius:
					if not p.can_reach_enemy(e): continue
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.65)), armor_dmg * 2.4, pen + 1,
							Vector2(p.facing * 110.0, -220.0), false, true, 68.0, true, 5.2, null, {}, strike, center)
						hit_nodes.append(e)
					if e.has_method("apply_launch_airborne"):
						e.call("apply_launch_airborne", 0.75, -230.0)
			p._action_cd = 0.45

		"spear":
			# 贯列冲锋：突进贯穿整列敌人，撞墙直接【钉墙】！
			WeaponVfx.spawn_afterimage(p.rig, Color(0.45, 0.89, 1.0, 0.60))
			var c_dir: float = signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing))
			var rush_dir := Vector2(c_dir, 0)
			if p.rig != null: p.rig.trigger_strike(rush_dir, 2, true, "rush_thrust")
			WeaponVfx.charged_stroke(p.get_parent(), center, rush_dir, strike, 134.0)
			p.begin_step(c_dir,102.0)
			AudioManager.play_sfx("sfx_spear_thrust", -2.0, 0.06, 0, 0.94)
			AudioManager.play_sfx("sfx_dodge", -6.0, 0.08, 0, 1.15)
			AtmosphereEngine.flash(p.get_parent(), center + rush_dir * 24.0, Color("#68f2e8"), 68.0, 0.16)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, center + rush_dir * 18.0, rush_dir, 10, Color("#8af8f0"))
			Fx.directional_shake(p.get_tree(), rush_dir, 4.0, 0.12)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or int(e.get("hp")) <= 0: continue
				var offset := (e as CaveEnemy).melee_target(center) - center
				var dx_s := offset.x
				if absf(offset.y) < 34.0 and signf(dx_s) == c_dir and absf(dx_s) <= 134.0:
					if not p.can_reach_enemy(e): continue
					if e.has_method("take_combat_hit"):
						var hres: Dictionary = e.call("take_combat_hit", int(round(base_dmg * 1.60)), armor_dmg * 1.35, pen + 1,
							Vector2(c_dir * 260.0, -40.0), true, true, 38.0, true, 4.0, null, {}, strike, center)
						if not bool(hres.get("killed", false)) and e.has_method("try_apply_wall_pin"):
							e.call("try_apply_wall_pin", c_dir, 1.60)
						hit_nodes.append(e)
			p._action_cd = 0.36

		"shortbow":
			# 疾风三连扇射：一次倾泻 3 支带【猎手标记】的快箭！
			var mag_s: int = int(GameState.primary_mag.get("count", 0))
			if mag_s <= 0:
				p.start_reload()
				return true
			var shots: int = mini(3, mag_s)
			var cartridge: String = GameState.primary_mag.ammo_id
			var tether := p.consume_tether_crit()
			var found := GameState.take_magazine_rounds(GameState.primary_mag, shots)
			GameState.state_changed.emit()
			var launch := p.begin_ranged_shot(target_pos)
			var muzzle := launch.origin
			aim_dir = launch.x
			AudioManager.play_sfx(shot_sound(subtype), -3.0, 0.08)
			AudioManager.play_sfx("sfx_dodge", -7.0, 0.08, 0, 1.35)
			AtmosphereEngine.flash(p.get_parent(), muzzle, Color("#6ee08a"), 54.0, 0.13)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, muzzle, aim_dir, 6, Color("#8ef5a8"))
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), muzzle, aim_dir, 35.0, 0.0, subtype)
			var volley_power := maxf(0.88,0.45*float(wdef.pellets))
			var native := ItemDB.get_item(wdef.id)
			for si in range(shots):
				var ang_off: float = (float(si) - float(shots - 1) * 0.5) * 0.11 - 0.035 * absf(aim_dir.x) * signf(aim_dir.x)
				var spr := Projectile.spawn(p.get_parent(), p.tile_world, muzzle, aim_dir.rotated(ang_off) * (float(native.proj_speed)+20.0),
					roundi(base_dmg * volley_power), 85.0, Color("#6ee08a"), true, 0, 0, false, pen, armor_dmg, maxf(0.25,native.crit_chance),
					float(wdef.get("gravity_scale", 0.40)))
				spr.air_drag = float(wdef.get("air_drag", 0.35))
				spr.strike = strike
				spr.poise_dmg = 9.0
				spr.flight = Projectile.Flight.ARROW
				spr.applies_mark = true
				spr.apply_ranged_skill_gear(p, Vector2.ZERO, cartridge, tether, si < found)
			p.emit_weapon_noise(wdef)
			p._action_cd = p.weapon_recovery(0.26)
			return true

		"longbow":
			# 满弦狙杀：拉满弓弦后射出高速穿透必暴重矢（保留合理远距重矢微下坠）！
			var mag_l: int = int(GameState.primary_mag.get("count", 0))
			if mag_l <= 0:
				p.start_reload()
				return true
			var cartridge: String = GameState.primary_mag.ammo_id
			var found := GameState.take_magazine_rounds(GameState.primary_mag, 1)
			GameState.state_changed.emit()
			var launch := p.begin_ranged_shot(target_pos)
			var muzzle := launch.origin
			aim_dir = launch.x
			AudioManager.play_sfx(shot_sound(subtype), -1.5, 0.05)
			AudioManager.play_sfx("sfx_parry_perfect", -8.0, 0.05, 0, 1.35)
			Fx.directional_shake(p.get_tree(), -aim_dir, 3.2, 0.11)
			Fx.camera_punch_zoom(p.get_tree(), 1.035, 0.09)
			var lb_syn: Dictionary = apply_aerial_ranged_synergy(p, "longbow", aim_dir, false)
			var lb_grav: float = maxf(0.12, float(wdef.get("gravity_scale", 0.22)) * 0.72)
			var lb_lift: float = -0.018 * absf(aim_dir.x) * signf(aim_dir.x)
			AtmosphereEngine.flash(p.get_parent(), muzzle, Color("#fae078"), 68.0, 0.16)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, muzzle, aim_dir, 8, Color("#ffe89c"))
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), muzzle, aim_dir, 42.0, 0.22, subtype)
			var lpr := Projectile.spawn(p.get_parent(), p.tile_world, muzzle, aim_dir.rotated(lb_lift) * (float(ItemDB.get_item(wdef.id).proj_speed)+150.0),
				int(round(base_dmg * 1.60 * float(lb_syn["dmg_mult"]))), 240.0, Color("#fae078"), true, 0,
				int(wdef.get("pierce", 0)) + 2, false, pen + 1 + int(lb_syn["pen_bonus"]), armor_dmg * 1.5, 1.0, lb_grav, 0.0, 1.85)
			lpr.air_drag = 0.18
			lpr.strike = strike
			lpr.flight = Projectile.Flight.ARROW
			lpr.poise_dmg = 38.0 * float(wdef.get("poise_mult",1.0))
			lpr.hitstop_dur = 0.052
			lpr.shake_base = 3.6
			lpr.apply_ranged_skill_gear(p, lb_syn.vel_add, cartridge, false, found > 0)
			p.emit_weapon_noise(wdef)
			CombatReadout.pop(p, &"combo")
			p._action_cd = p.weapon_recovery(0.34)
			return true

		"matchlock":
			# 抵肩精瞄狙击：零散布、穿甲 +1、伤害 ×1.35 并挂满【火药】！
			var mag_m: int = int(GameState.primary_mag.get("count", 0))
			if mag_m <= 0:
				p.start_reload()
				return true
			var cartridge: String = GameState.primary_mag.ammo_id
			var found := GameState.take_magazine_rounds(GameState.primary_mag, 1)
			GameState.state_changed.emit()
			var recoil_x := aim_dir.x
			var launch := p.begin_ranged_shot(target_pos)
			var muzzle := launch.origin
			aim_dir = launch.x
			p.eject_spent_case(false)
			AudioManager.play_sfx("sfx_gunshot", -1.2, 0.05)
			AudioManager.play_sfx("sfx_explosion", -7.5, 0.06, 0, 1.28)
			AtmosphereEngine.flash(p.get_parent(), muzzle, Color("#ffaa44"), 78.0, 0.16)
			PhysicsFx.spawn_impact_sparks(p.get_parent(), p.tile_world, muzzle, aim_dir, 9, Color("#ffc466"))
			p.apply_weapon_recoil(recoil_x * 95.0)
			Fx.directional_shake(p.get_tree(), -aim_dir, 4.4, 0.12)
			Fx.camera_punch_zoom(p.get_tree(), 1.04, 0.09)
			var ml_syn: Dictionary = apply_aerial_ranged_synergy(p, "matchlock", aim_dir, false)
			if str(ml_syn["tag"]) != "":
				CombatReadout.pop(p, &"combo")
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), muzzle, aim_dir, 46.0, 0.09, subtype, p.rig)
			var mpr := Projectile.spawn(p.get_parent(), p.tile_world, muzzle, aim_dir * (float(ItemDB.get_item(wdef.id).proj_speed)+120.0),
				int(round(base_dmg * 1.38 * float(ml_syn["dmg_mult"]))), 300.0, Color("#fae078"), true, 0,
				int(wdef.get("pierce", 0)) + 1, false, pen + 1 + int(ml_syn["pen_bonus"]), armor_dmg * 1.55, minf(1.0, 0.55 + float(ml_syn["crit_bonus"])), 0.09)
			mpr.air_drag = 0.24
			mpr.strike = strike
			mpr.flight = Projectile.Flight.ROUND
			mpr.applies_powder = true
			mpr.poise_dmg = 48.0 * float(wdef.get("poise_mult",1.0))
			mpr.hitstop_dur = 0.060
			mpr.shake_base = 4.5
			mpr.apply_ranged_skill_gear(p, ml_syn.vel_add, cartridge, float(ml_syn.crit_bonus) >= 1.0, found > 0)
			p.emit_weapon_noise(wdef)
			p._action_cd = 0.46
			return true
		_:
			return false

	p._action_cd = p.weapon_recovery(p._action_cd)
	p.emit_weapon_noise(wdef)
	if not hit_nodes.is_empty():
		if strike in [WeaponVfx.Strike.DRAW, WeaponVfx.Strike.HEW, WeaponVfx.Strike.BELL]:
			Fx.camera_punch_zoom(p.get_tree(), 1.045, 0.10)
		p.notify_landed_hit("melee")
		var stop: float = {WeaponVfx.Strike.FANG: 0.06, WeaponVfx.Strike.POINT: 0.075, WeaponVfx.Strike.BELL: 0.11}.get(strike, 0.09)
		CombatFeedback.apply_local_hitstop(p, hit_nodes, stop, false)
	return true


## ==================== 运动态 × 武器联动系统 ====================
## 1. 跳跃上升期近战派生（Rising Attack）：根据武器类型赋予升龙挑空、凌空连刺、斜上飞刺或空中蓄势
static func apply_rising_melee_bonus(p: PlayerSide, subtype: String, aim_dir: Vector2, melee_data: Dictionary) -> void:
	match subtype:
		"sword", "blade":
			# 升龙上挑：轻度二次托举 + 剑弧上扬 + 挑空击飞 + 15% 增伤
			p.velocity.y = minf(p.velocity.y, -155.0)
			melee_data["dmg"] = int(round(float(melee_data.get("dmg", 18)) * 1.15))
			melee_data["aim_dir"] = (aim_dir + Vector2(0.0, -0.52)).normalized()
			melee_data["up_launch"] = true
			melee_data["style"] = "rise_cut"
			melee_data["rising_tag"] = "升龙斩"
			WeaponVfx.spawn_afterimage(p.rig, Color(1.0, 0.88, 0.56, 0.45))
		"dagger":
			# 凌空连刺：赋予 0.16s 微滞空，空中也能连砍不掉落
			p._air_hover_t = maxf(p._air_hover_t, 0.16)
			p.velocity.y = minf(p.velocity.y, -25.0)
			melee_data["rising_tag"] = "凌空刺"
			melee_data["style"] = "air_stab"
		"spear":
			# 斜上飞刺：沿瞄准方向斜上突刺一段，强势制空
			var boost_dir: Vector2 = aim_dir
			if boost_dir.y > -0.18:
				boost_dir = Vector2(signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing)) * 0.72, -0.69).normalized()
			p.velocity += boost_dir * 165.0
			melee_data["reach"] = float(melee_data.get("reach", 48.0)) * 1.15
			melee_data["rising_tag"] = "飞刺"
			melee_data["style"] = "sky_thrust"
			WeaponVfx.spawn_afterimage(p.rig, Color(0.55, 0.90, 1.0, 0.45))
		"shield":
			p._shield_guard_timer = maxf(p._shield_guard_timer,0.7)
			melee_data.kb *= 1.55
			melee_data.style = "thrust"
		"flail":
			melee_data.reach += 12.0
			melee_data.poise_dmg *= 1.30
			p._air_hover_t = maxf(p._air_hover_t,0.12)
		"axe", "mace":
			# 重武上升期提前举高蓄势，缩短前摇便于在最高点砸出
			melee_data["windup"] = float(melee_data.get("windup", 0.14)) * 0.85
			melee_data["rising_tag"] = "凌空蓄势"
			melee_data["style"] = "loft_cleave"


## 2. 高速下坠期重型武器俯冲派生（Plunge / Dive Attack）：返回 true 表示进入持续俯冲状态
static func start_plunge_dive(p: PlayerSide, subtype: String, aim_dir: Vector2, dmg: int, pen: int, armor_dmg: float, crit: float, crit_mult: float, kb: float, noise_mult: float) -> bool:
	if subtype not in ["axe", "mace", "spear", "flail"]:
		return false
	p._cancel_melee_swing()
	p._plunge_active = true
	p.cushion_fall()
	p._plunge_subtype = subtype
	p._plunge_start_y = p.global_position.y
	p._plunge_hit_ids.clear()
	var dive_dir := Vector2.DOWN
	if subtype == "spear":
		# 龙骑兵斜插：沿鼠标斜下方高速俯冲
		var sx: float = aim_dir.x if absf(aim_dir.x) > 0.15 else float(p.facing) * 0.48
		dive_dir = Vector2(clampf(sx, -0.76, 0.76), maxf(0.65, aim_dir.y)).normalized()
		p.velocity = dive_dir * 455.0
		p.facing = 1 if dive_dir.x >= 0.0 else -1
	elif subtype == "flail":
		# 旋链钻坠：脚下高速旋转铁球多段刮伤
		p.velocity = Vector2(p.velocity.x * 0.45, maxf(p.velocity.y, 330.0))
	else:
		# 斧 / 锤：陨石坠击垂直加速下砸
		p.velocity = Vector2(float(p.facing) * 32.0, maxf(p.velocity.y, 435.0))
	p._plunge_dir = dive_dir
	var weapon: ItemInstance = GameState.equip_slots.primary
	var tether := p.consume_tether_crit()
	p._plunge_data = {
		"dmg": dmg, "pen": pen, "armor_dmg": armor_dmg,
		"crit": 1.0 if tether else crit, "crit_mult": crit_mult, "kb": kb, "gear": weapon,
	}
	p._action_cd = p.weapon_recovery(0.28)
	if p.tile_world != null:
		var quiet := weapon.noise_factor() if weapon != null else 1.0
		p.tile_world.noise_emitted.emit(p.global_position,52.0 * noise_mult * quiet)
	p.refresh_plunge_pose()
	WeaponVfx.spawn_afterimage(p.rig, Color(1.0, 0.72, 0.36, 0.62))
	AudioManager.play_sfx(str(CombatFeedback.get_feel(subtype).get("swing_sfx", "sfx_heavy_swing")), -4.0, 0.10)
	return true


## 3. 空中 & 钩爪远程联动（悬停速射 / 缓降狙击 / 短筒炮反冲跳与缓冲炮 / 飞索脱身射 / 挂墙狙击）
static func apply_aerial_ranged_synergy(p: PlayerSide, subtype: String, aim_dir: Vector2, is_cannon: bool) -> Dictionary:
	var res := {
		"dmg_mult": 1.0,
		"crit_bonus": 0.0,
		"pen_bonus": 0,
		"vel_add": Vector2.ZERO,
		"tag": "",
	}
	# A. 钩爪状态下的远程联动
	if p.grapple_active:
		if p.is_hanging_from_hook() and not is_cannon:
			# 挂在岩壁/天花板上稳态悬吊狙击：不松钩，+15% 暴击、+1 穿甲
			res["crit_bonus"] = 0.15
			res["pen_bonus"] = 1
			res["tag"] = "★ 悬吊狙击！"
		else:
			# 飞索飞行中开火 / 短筒炮挂墙开火：自动松钩 + 后空翻反冲脱身 + 0.22s 无敌帧 + 25% 增伤！
			p.release_grapple(false)
			p.velocity = -aim_dir * (255.0 if is_cannon else 210.0) + Vector2(0.0, -145.0)
			p._peak_fall_speed = 0.0
			p._invuln_timer = maxf(p._invuln_timer, 0.22)
			res["dmg_mult"] = 1.25
			res["crit_bonus"] = 0.18
			res["tag"] = "★ 飞索脱身射！"
			WeaponVfx.spawn_afterimage(p.rig, Color(1.0, 0.84, 0.48, 0.58))
			if p.rig != null: p.rig.trigger_strike(aim_dir, 0, false, "release_flip")
		return res

	# B. 脱钩惯性窗口（Slingshot Momentum）：继承飞行初速度 + 20% 增伤 + 1 穿甲
	if p._slingshot_t > 0.0:
		var gear: ItemInstance = GameState.equip_slots.primary
		if gear != null and gear.bonus("tether") > 0:
			res.crit_bonus = 1.0
			CombatReadout.trigger_trait(p,gear,"tether")
		p._slingshot_t = 0.0
		res["dmg_mult"] = 1.20
		res["pen_bonus"] = 1
		res["vel_add"] = p._slingshot_vel * 0.42
		res["tag"] = "★ 惯性射击！"
		WeaponVfx.spawn_afterimage(p.rig, Color(0.55, 0.90, 1.0, 0.52))
		if p.rig != null: p.rig.trigger_strike(aim_dir, 0, false, "momentum_shot")
		return res

	# C. 空中常规运动态联动
	if not p.is_on_floor():
		if is_cannon and aim_dir.y > 0.38:
			if p.velocity.y < 145.0:
				# 黑火药反冲跃升（Rocket Jump）！
				p.velocity.y = -325.0
				p.velocity.x -= aim_dir.x * 150.0
				p.cushion_fall()
				res["dmg_mult"] = 1.15
				res["tag"] = "★ 反冲跃升！"
				WeaponVfx.spawn_afterimage(p.rig, Color(1.0, 0.52, 0.24, 0.60))
				if p.rig != null: p.rig.trigger_strike(aim_dir, 0, false, "rocket")
			else:
				# 高空落地缓冲炮：瞬间抵消坠落速度（免摔伤）！
				p.velocity.y = -155.0
				p.velocity.x -= aim_dir.x * 95.0
				p.cushion_fall()
				res["dmg_mult"] = 1.20
				res["tag"] = "★ 缓冲炮！"
				if p.rig != null: p.rig.trigger_strike(aim_dir, 0, false, "cushion")
				res["braked_fall"] = true
			PhysicsFx.spawn_dust_burst(p.get_parent(), p.tile_world, p.global_position, Vector2.UP, 7)
		elif subtype in ["shortbow", "crossbow"]:
			# 短弓 / 弩空中速射：短暂滞空悬停 0.14s，方便躲技能补箭
			p._air_hover_t = maxf(p._air_hover_t, 0.14)
			p.velocity.y = minf(p.velocity.y, 18.0)
		elif subtype in ["longbow", "matchlock"] and (p._air_slowfall_t > 0.0 or p.velocity.y > 55.0):
			# 长弓 / 火绳枪凌空缓降狙击：高暴击与增伤
			res["dmg_mult"] = 1.15
			res["crit_bonus"] = 0.22
			res["tag"] = "★ 凌空狙击！"
			if p.rig != null: p.rig.trigger_strike(aim_dir, 0, false, "air_snipe")
	return res


## 4. 钩爪飞索近战突袭（Grapple Strike）：按 8 类近战武器差异化演出 + 高动能增伤/破韧
static func perform_grapple_melee_strike(p: PlayerSide, wdef: Dictionary, target_pos: Vector2, dmg: int, pen: int, armor_dmg: float, crit: float, crit_mult: float, kb: float) -> bool:
	var subtype: String = str(wdef.get("subtype", "sword"))
	var center: Vector2 = p.global_position + Vector2(0, -19)
	var hooked: Node2D = p._grapple_enemy if (p._grapple_enemy != null and is_instance_valid(p._grapple_enemy)) else null
	var aim_dir: Vector2 = ((hooked.global_position + Vector2(0, -16)) - center).normalized() if hooked != null else (target_pos - center).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(p.facing, 0.0)
	if absf(aim_dir.x) > 0.05:
		p.facing = 1 if aim_dir.x >= 0.0 else -1

	p.release_grapple(false)
	p._cancel_melee_swing()
	p._peak_fall_speed = 0.0
	p._invuln_timer = maxf(p._invuln_timer, 0.24)
	p._action_cd = p.weapon_recovery(0.30)
	p.emit_weapon_noise(wdef)
	WeaponVfx.spawn_afterimage(p.rig, Color(1.0, 0.80, 0.42, 0.68))
	AtmosphereEngine.flash(p.get_parent(), center, Color(1.0, 0.78, 0.36, 0.45), 68.0, 0.14)

	var dmg_m: float = 1.35
	var poise_v: float = 42.0
	var reach: float = maxf(62.0, PlayerSide.Moves.reach(wdef) * 1.32)
	var kb_v: float = kb * 1.45
	var stun_t: float = 0.0
	var force_crit: bool = false
	var strike_style := "hook_cut"

	match subtype:
		"dagger":
			# 飞索穿身绕背刺：高速穿过目标落至其身后，必暴 + 流血！
			dmg_m = 1.55; poise_v = 26.0; force_crit = true
			p.velocity = aim_dir * 310.0 + Vector2(0.0, -75.0)
			strike_style = "hook_thrust"
			WeaponVfx.spawn_thrust(p.get_parent(), center, aim_dir, reach, "dagger", 3, true, 3)
			AudioManager.play_sfx("sfx_grapple_strike", -2.5, 0.10)
		"axe", "mace":
			# 飞索重劈/重砸：把牵引速度转成满蓄力震地重击！
			dmg_m = 1.48; poise_v = 68.0; reach += 16.0; kb_v = kb * 1.75
			p.velocity = Vector2(aim_dir.x * 210.0, -85.0)
			strike_style = "hook_crush"
			WeaponVfx.spawn_slash(p.get_parent(), center, aim_dir, reach, subtype, 0, true)
			AudioManager.play_sfx("sfx_heavy_swing", -2.5, 0.08)
		"shield":
			# 飞索攻城撞：人肉攻城锤，超强击退拍墙触发撞墙伤害 + 眩晕！
			dmg_m = 1.25; poise_v = 72.0; kb_v = maxf(340.0, kb * 2.1); stun_t = 1.1
			p.velocity = aim_dir * 260.0 + Vector2(0.0, -60.0)
			p._shield_guard_timer = maxf(p._shield_guard_timer, 0.55)
			strike_style = "hook_bash"
			WeaponVfx.spawn_slam_shock(p.get_parent(), center + aim_dir * 18.0, reach, "shield", aim_dir)
			AudioManager.play_sfx("sfx_parry", -2.0, 0.08)
		"flail":
			# 飞索旋链：360° 宽范围铁球横扫
			dmg_m = 1.32; poise_v = 44.0; reach += 18.0
			p.velocity = aim_dir * 220.0 + Vector2(0.0, -85.0)
			strike_style = "hook_sweep"
			p._flail_fx_timer = 0.24
			p._flail_sweep_radius = reach - 7.0
			p._flail_spin_angle = aim_dir.angle()
			WeaponVfx.spawn_spin_ring(p.get_parent(), center, reach, "flail")
			AudioManager.play_sfx("sfx_heavy_swing", -3.5, 0.12)
		"spear":
			# 飞索龙枪贯刺：超长距离穿透直线突刺
			dmg_m = 1.40; poise_v = 46.0; reach += 22.0
			p.velocity = aim_dir * 320.0 + Vector2(0.0, -65.0)
			strike_style = "hook_thrust"
			WeaponVfx.spawn_thrust(p.get_parent(), center, aim_dir, reach, "spear", 2, true, 3)
			AudioManager.play_sfx("sfx_grapple_strike", -2.5, 0.08)
		_:
			# 剑 / 刀：高速飞索居合穿刺斩
			dmg_m = 1.38; poise_v = 40.0; reach += 12.0
			p.velocity = aim_dir * 285.0 + Vector2(0.0, -75.0)
			WeaponVfx.spawn_slash(p.get_parent(), center, aim_dir, reach, subtype, 2, true, 3)
			AudioManager.play_sfx("sfx_grapple_strike", -2.0, 0.08)

	if p.rig != null:
		p.rig.trigger_strike(aim_dir, 2, true, strike_style)
	CombatReadout.pop(p, &"hook")
	Fx.directional_shake(p.get_tree(), aim_dir, 4.4, 0.12)
	Fx.camera_punch_zoom(p.get_tree(), 1.036, 0.08)

	var hit_nodes: Array[Node] = []
	for e in p.get_tree().get_nodes_in_group("enemy"):
		var to_e := (e as CaveEnemy).melee_target(center) - center
		var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 16.0
		var dot_ok: bool = (subtype == "flail") or (to_e.length() < 26.0) or (to_e.normalized().dot(aim_dir) > 0.05)
		if to_e.length() <= reach + hit_r and dot_ok:
			if not p.can_reach_enemy(e): continue
			var is_c: bool = force_crit or (randf() < crit + 0.20)
			var fd: int = int(round(float(dmg) * dmg_m * (crit_mult if is_c else 1.0)))
			var kvec: Vector2 = (to_e.normalized() if to_e.length() > 4.0 else aim_dir) * kb_v + Vector2(0.0, -65.0)
			if e.has_method("take_combat_hit"):
				e.call("take_combat_hit", fd, armor_dmg * 1.4, pen + 1, kvec, is_c, true, poise_v, true, 4.2,null,{},WeaponVfx.strike_for(subtype,true),center)
			elif e.has_method("take_ballistic_hit"):
				e.call("take_ballistic_hit", fd, armor_dmg * 1.4, pen + 1, kvec, is_c, true)
			if stun_t > 0.0 and e.has_method("apply_stun"):
				e.call("apply_stun", stun_t)
			if subtype in ["dagger", "blade"] and e.has_method("add_bleed_stacks"):
				e.call("add_bleed_stacks", 2)
			hit_nodes.append(e)
	if not hit_nodes.is_empty():
		p.notify_landed_hit("melee")
		CombatFeedback.apply_local_hitstop(p, hit_nodes, 0.082, false)
	return true
