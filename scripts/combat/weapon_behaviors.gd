class_name WeaponBehaviors
extends RefCounted
## 13 类武器专属玩法行为库（近战 8 类 + 远程 5 类）：
## - 差异化连击段数（匕首 4 连 / 剑刀枪 3 连 / 斧锤 2 段重击）
## - 按住左键蓄力/持续技能（匕首穿刺、刀拔刀居合、剑突刺、斧裂地劈、锤震地浮空、连枷越转越猛、长枪冲锋钉墙、盾持续格挡、短弓三连射、长弓拉满必暴穿透、火绳枪精瞄）
## - 右键武器专属副技能（仅剑/刀/盾保留弹反；匕首侧闪、斧重踢破防、锤铁壁格挡、连枷远距链击、长枪挑空、短弓后跃射、长弓弓臂推拒、弩破城钉墙重矢、火绳枪枪托猛砸引爆火药、短筒炮黑火药爆跳）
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
	var wtype: String = str(wdef.get("wtype", "melee"))
	var subtype: String = str(wdef.get("subtype", "sword"))
	var center: Vector2 = p.global_position + Vector2(0, -19)
	if absf(target_pos.x - center.x) > 4.0:
		p.facing = 1 if (target_pos.x - center.x) >= 0.0 else -1
	var aim_dir: Vector2 = (target_pos - center).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(p.facing, 0)

	# 1. 剑 / 刀 / 盾（及无子类的入门剑）：正统弹反（剑享 0.28s 宽窗口 + 高削韧）
	if wtype == "melee" and subtype in ["sword", "blade", "shield", ""]:
		var win: float = 0.28 if subtype == "sword" else (0.26 if subtype == "shield" else 0.23)
		return p.try_parry(win)

	if p._alt_skill_cd > 0.0 or p.roll_timer > 0.0 or p.med_timer > 0.0:
		return false

	match subtype:
		"dagger":
			# 疾步侧闪：低耐力快闪后撤/侧移，方便绕背刺杀
			if GameState.stamina < 10.0: return false
			GameState.stamina -= 10.0
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.45
			p._invuln_timer = maxf(p._invuln_timer, 0.18)
			var hop_dir: float = -float(p.facing)
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing, Color(0.81, 0.66, 0.96, 0.58))
			p.velocity = Vector2(hop_dir * 225.0, -95.0 if p.is_on_floor() else p.velocity.y * 0.5)
			AudioManager.play_sfx("sfx_slash", -7.0, 0.22)
			Fx.play_vfx(p.get_parent(), "poof", p.global_position + Vector2(0, -10), 0.32)
			Fx.float_text(p.get_parent(), p.global_position + Vector2(0, -22), "侧闪", Color("#8ce6eb"), 0.90)
			return true

		"axe":
			# 破防重踢：近身猛踹推开怪群、高额破韧并打断起手
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.85
			if p.rig != null: p.rig.trigger_swing(0, false, "kick")
			p.velocity.x += float(p.facing) * 75.0
			AudioManager.play_sfx("sfx_heavy_swing", -5.0, 0.15)
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), center + Vector2(p.facing * 8.0, 4.0), Vector2(p.facing, -0.1), 36.0, 0.42, "axe")
			Fx.play_vfx(p.get_parent(), "blunt-hit", center + Vector2(p.facing * 20.0, 2.0), 0.45)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var dvec: Vector2 = e2d.global_position - p.global_position
				if absf(dvec.y) < 34.0 and absf(dvec.x) <= 46.0 and signf(dvec.x if absf(dvec.x) > 2.0 else float(p.facing)) == float(p.facing):
					if e.has_method("apply_poise_damage"):
						var broke: bool = bool(e.call("apply_poise_damage", 42.0, Vector2(p.facing * 230.0, -80.0)))
						if broke:
							Fx.float_text(p.get_parent(), e2d.global_position + Vector2(0, -26), "◆ 破防踢!", Color("#fae078"), 1.18)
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
			AudioManager.play_sfx("sfx_parry", -5.0, 0.12)
			Fx.play_vfx(p.get_parent(), "shield-block", center + Vector2(p.facing * 10, 0), 0.42)
			Fx.float_text(p.get_parent(), p.global_position + Vector2(0, -24), "铁壁架势", Color("#8ce6eb"), 0.95)
			return true

		"flail":
			# 远距链球猛击：直线甩出 1.35 倍射程打断远处射手/术士
			p._alt_skill_cd = 0.95
			if p.rig != null: p.rig.trigger_swing(1, true)
			var reach_f: float = float(wdef.get("reach", 70.0)) * 1.35
			p._flail_fx_timer = 0.24
			p._flail_fx_target = center + aim_dir * reach_f
			AudioManager.play_sfx("sfx_heavy_swing", -4.0, 0.1)
			WeaponVfx.spawn_slam_shock(p.get_parent(), p._flail_fx_target, 34.0, "flail")
			Fx.play_vfx(p.get_parent(), "hammer-smash", p._flail_fx_target, 0.48)
			var base_d: int = int(round(float(wdef.get("damage", 30)) * 1.15))
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				if (e2d.global_position + Vector2(0, -14)).distance_to(p._flail_fx_target) <= 30.0:
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", base_d, float(wdef.get("armor_dmg", 18.0)) * 1.3,
							int(wdef.get("pen_level", 2)), aim_dir * 220.0, false, true, 40.0, true, 3.6)
					p.notify_landed_hit("melee")
			return true

		"spear":
			# 挑空枪花：把面前敌人挑飞至【浮空】，接 X 切弓空中追射！
			p._cancel_melee_swing()
			p._alt_skill_cd = 0.90
			if p.rig != null: p.rig.trigger_swing(1, true, "uppercut")
			AudioManager.play_sfx("sfx_slash", -4.0, 0.08)
			WeaponVfx.spawn_slash(p.get_parent(), center, Vector2(p.facing * 0.65, -0.75).normalized(), 58.0, "spear", 1, true, int(wdef.get("rarity", 2)))
			Fx.play_vfx(p.get_parent(), "sword-slash", center + Vector2(p.facing * 26, -8), 0.50, -0.75 * p.facing)
			var base_sp: int = int(round(float(wdef.get("damage", 24)) * 0.90))
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var dv: Vector2 = (e2d.global_position + Vector2(0, -14)) - center
				if dv.length() <= 68.0 and signf(dv.x if absf(dv.x) > 4.0 else float(p.facing)) == float(p.facing):
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", base_sp, float(wdef.get("armor_dmg", 12.0)),
							int(wdef.get("pen_level", 2)), Vector2(p.facing * 45.0, -230.0), false, true, 26.0, true, 3.0)
					if e.has_method("apply_launch_airborne"):
						e.call("apply_launch_airborne", 0.78, -235.0)
					p.notify_landed_hit("melee")
			return true

		"shortbow":
			# 翻羽后跃射：向后腾跃拉开距离，同时朝目标补一发猎标箭！
			if GameState.stamina < 12.0: return false
			GameState.stamina -= 12.0
			p._alt_skill_cd = 1.05
			p._invuln_timer = maxf(p._invuln_timer, 0.20)
			if p.rig != null: p.rig.trigger_recoil()
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing, Color(0.52, 0.94, 0.66, 0.55))
			p.velocity = Vector2(-signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing)) * 185.0, -205.0)
			AudioManager.play_sfx("sfx_crossbow", -4.0, 0.1)
			var pr := Projectile.spawn(p.get_parent(), p.tile_world, center, aim_dir * 450.0,
				int(wdef.get("damage", 18)), 110.0, Color("#6ee08a"), true, 0, 0, false,
				int(wdef.get("pen_level", 1)) + GameState.get_extra_pen_bonus(), 8.0, 0.30)
			pr.applies_mark = true
			pr.shooter = p
			Fx.float_text(p.get_parent(), p.global_position + Vector2(0, -24), "后跃猎标!", Color("#6ee08a"), 0.95)
			return true

		"longbow":
			# 弓臂推拒：近身自保推开贴脸怪并小幅后撤
			p._alt_skill_cd = 0.85
			if p.rig != null: p.rig.trigger_swing(0, false, "buttstroke")
			p.velocity.x = -float(p.facing) * 120.0
			AudioManager.play_sfx("sfx_slash", -5.0, 0.14)
			WeaponVfx.spawn_slash(p.get_parent(), center, Vector2(p.facing, 0), 38.0, "longbow", 0, false)
			Fx.play_vfx(p.get_parent(), "blunt-hit", center + Vector2(p.facing * 18, 0), 0.38)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if is_instance_valid(e) and (e as Node2D).global_position.distance_to(p.global_position) <= 44.0:
					if e.has_method("apply_poise_damage"):
						e.call("apply_poise_damage", 24.0, Vector2(p.facing * 195.0, -70.0))
					e.set("velocity", Vector2(p.facing * 190.0, -70.0))
			return true

		"crossbow":
			# 破城钉墙重矢：发射高冲击重型钢钉，将靠墙目标死死钉在岩壁上！
			var mag_c: int = int(GameState.primary_mag.get("count", 0))
			if mag_c <= 0:
				p.start_reload()
				return false
			GameState.primary_mag["count"] = mag_c - 1
			GameState.state_changed.emit()
			p._alt_skill_cd = 1.45
			if p.rig != null: p.rig.trigger_recoil()
			AudioManager.play_sfx("sfx_crossbow", -2.5, 0.06)
			Fx.directional_shake(p.get_tree(), -aim_dir, 2.8, 0.10)
			var c_dmg: int = int(round(float(wdef.get("damage", 22)) * 1.35))
			var bpr := Projectile.spawn(p.get_parent(), p.tile_world, center, aim_dir * 520.0,
				c_dmg, 275.0, Color("#8ce6eb"), true, 0, 0, false,
				int(wdef.get("pen_level", 2)) + 1 + GameState.get_extra_pen_bonus(),
				float(wdef.get("armor_dmg", 12.0)) * 1.4, 0.25)
			bpr.applies_wall_pin = true
			bpr.poise_dmg = 34.0
			bpr.hitstop_dur = 0.045
			bpr.shooter = p
			Fx.float_text(p.get_parent(), p.global_position + Vector2(0, -24), "钉墙重矢!", Color("#8ce6eb"), 0.96)
			return true

		"matchlock":
			# 枪托猛砸：近身自保高削韧砸击，若目标身上有【火药】直接当场引爆！
			p._alt_skill_cd = 0.80
			if p.rig != null: p.rig.trigger_swing(0, false, "buttstroke")
			AudioManager.play_sfx("sfx_heavy_swing", -4.5, 0.12)
			WeaponVfx.spawn_slash(p.get_parent(), center, Vector2(p.facing, 0.15).normalized(), 40.0, "matchlock", 0, false)
			Fx.play_vfx(p.get_parent(), "blunt-hit", center + Vector2(p.facing * 20, 0), 0.44)
			var butt_d: int = maxi(14, int(round(float(wdef.get("damage", 36)) * 0.55)))
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var dv2: Vector2 = e2d.global_position - p.global_position
				if absf(dv2.y) < 34.0 and absf(dv2.x) <= 46.0 and signf(dv2.x if absf(dv2.x) > 2.0 else float(p.facing)) == float(p.facing):
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", butt_d, 16.0, int(wdef.get("pen_level", 2)),
							Vector2(p.facing * 210.0, -80.0), false, true, 32.0, true, 3.4)
					p.notify_landed_hit("melee")
			return true

		"handcannon":
			# 黑火药爆跳：朝准星开炮反冲弹飞自身（可做二段火箭跳或紧急脱离），并给贴身怪挂满【火药】！
			p._alt_skill_cd = 1.35
			if p.rig != null: p.rig.trigger_recoil()
			AudioManager.play_sfx("sfx_shotgun", -2.5, 0.06)
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), center + aim_dir * 10.0, aim_dir, 58.0, 0.55, "handcannon")
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing, Color(1.0, 0.58, 0.32, 0.55))
			Fx.play_vfx(p.get_parent(), "muzzle-shotgun", center + aim_dir * 12.0, 0.48, aim_dir.angle())
			Fx.directional_shake(p.get_tree(), -aim_dir, 4.6, 0.13)
			p.velocity = -aim_dir * 265.0
			p.velocity.y = clampf(p.velocity.y, -285.0, 180.0)
			p._peak_fall_speed = 0.0
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				if (e2d.global_position + Vector2(0, -14)).distance_to(center + aim_dir * 24.0) <= 56.0:
					if e.has_method("apply_powder_coat"):
						e.call("apply_powder_coat", 6.0)
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", maxi(12, int(wdef.get("damage", 20))), 18.0,
							int(wdef.get("pen_level", 2)), aim_dir * 210.0, false, true, 28.0, false, 3.5)
					p.notify_landed_hit("ranged")
			return true
	return false


## 按住左键蓄满后松开（或达到阈值触发）的专属重招！
static func execute_charged_attack(p: PlayerSide, wdef: Dictionary, target_pos: Vector2, charge_held: float) -> bool:
	var subtype: String = str(wdef.get("subtype", "sword"))
	var req: float = charge_threshold(subtype)
	if req <= 0.0 or charge_held < req:
		return false
	var center: Vector2 = p.global_position + Vector2(0, -19)
	if absf(target_pos.x - center.x) > 4.0:
		p.facing = 1 if (target_pos.x - center.x) >= 0.0 else -1
	var aim_dir: Vector2 = (target_pos - center).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(p.facing, 0)
	var base_dmg: float = float(wdef.get("damage", 22))
	var armor_dmg: float = float(wdef.get("armor_dmg", 12.0))
	var pen: int = int(wdef.get("pen_level", 1)) + GameState.get_extra_pen_bonus()
	var hit_nodes: Array = []

	match subtype:
		"dagger":
			# 暗影穿刺：化影穿过前方敌人并全部判定为背刺 + 2层流血！
			if p.rig != null: p.rig.trigger_swing(2, true, "spin")
			p._invuln_timer = maxf(p._invuln_timer, 0.24)
			var dash_vec := Vector2(signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing)) * 88.0, 0.0)
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing, Color(0.82, 0.65, 0.98, 0.62))
			WeaponVfx.spawn_iaido_line(p.get_parent(), center, center + dash_vec * 1.15, "dagger")
			AudioManager.play_sfx("sfx_slash", -3.0, 0.12)
			Fx.play_vfx(p.get_parent(), "dagger-flurry", center + dash_vec * 0.5, 0.56, dash_vec.angle())
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var dx: float = e2d.global_position.x - p.global_position.x
				if absf(e2d.global_position.y - p.global_position.y) < 34.0 and signf(dx) == signf(dash_vec.x) and absf(dx) <= 98.0:
					if e.has_method("add_bleed_stacks"): e.call("add_bleed_stacks", 2)
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 2.15)), armor_dmg * 1.3, pen + 1,
							Vector2(signf(dash_vec.x) * 110.0, -60.0), true, true, 24.0, true, 3.5)
						hit_nodes.append(e)
			p.velocity.x = signf(dash_vec.x) * 290.0
			p._action_cd = 0.28

		"blade":
			# 拔刀居合：宽幅疾风血月斩 + 直接叠 3 层流血！
			if p.rig != null: p.rig.trigger_swing(2, true, "iaido")
			var reach_b: float = float(wdef.get("reach", 48.0)) * 1.65
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing, Color(1.0, 0.35, 0.48, 0.60))
			WeaponVfx.spawn_iaido_line(p.get_parent(), center - aim_dir * 12.0, center + aim_dir * reach_b, "blade")
			WeaponVfx.spawn_slash(p.get_parent(), center, aim_dir, reach_b * 0.92, "blade", 0, true, int(wdef.get("rarity", 3)))
			AudioManager.play_sfx("sfx_slash", -2.0, 0.05)
			Fx.play_vfx(p.get_parent(), "heavy-cleave", center + aim_dir * 38.0, 0.68, aim_dir.angle())
			Fx.camera_punch_zoom(p.get_tree(), 1.045, 0.10)
			p.velocity.x += signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing)) * 135.0
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var to_e: Vector2 = (e2d.global_position + Vector2(0, -16)) - center
				if to_e.length() <= reach_b and to_e.normalized().dot(aim_dir) > -0.15:
					if e.has_method("add_bleed_stacks"): e.call("add_bleed_stacks", 3)
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.85)), armor_dmg * 1.35, pen + 1,
							aim_dir * 210.0, true, true, 34.0, true, 4.4)
						hit_nodes.append(e)
			p._action_cd = 0.36

		"sword":
			# 贯步突刺：前冲高穿破韧直刺
			if p.rig != null: p.rig.trigger_swing(2, true)
			var reach_sw: float = float(wdef.get("reach", 46.0)) * 1.55
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing)
			WeaponVfx.spawn_thrust(p.get_parent(), center, aim_dir, reach_sw, "sword", 2, true, int(wdef.get("rarity", 2)))
			p.velocity.x += signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing)) * 150.0
			AudioManager.play_sfx("sfx_heavy_swing", -3.5, 0.08)
			Fx.play_vfx(p.get_parent(), "sword-slash", center + aim_dir * 34.0, 0.58, aim_dir.angle())
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var to_e2: Vector2 = ((e as Node2D).global_position + Vector2(0, -16)) - center
				if to_e2.length() <= reach_sw and to_e2.normalized().dot(aim_dir) > 0.35:
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.65)), armor_dmg * 1.4, pen + 1,
							aim_dir * 230.0, true, true, 42.0, true, 3.8)
						hit_nodes.append(e)
			p._action_cd = 0.32

		"axe":
			# 裂地重劈：高跳蓄势劈穿前方整片敌人
			if p.rig != null: p.rig.trigger_swing(1, true, "slam")
			var reach_ax: float = float(wdef.get("reach", 48.0)) * 1.50
			WeaponVfx.spawn_slash(p.get_parent(), center, aim_dir, reach_ax, "axe", 0, true, int(wdef.get("rarity", 3)))
			WeaponVfx.spawn_slam_shock(p.get_parent(), p.global_position + Vector2(p.facing * 28, 0), 58.0, "axe")
			AudioManager.play_sfx("sfx_heavy_swing", -2.0, 0.06)
			Fx.play_vfx(p.get_parent(), "heavy-cleave", center + aim_dir * 34.0, 0.68, aim_dir.angle())
			Fx.play_vfx(p.get_parent(), "ground-slam", p.global_position + Vector2(p.facing * 28, 0), 0.52)
			Fx.camera_punch_zoom(p.get_tree(), 1.05, 0.11)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var to_e3: Vector2 = ((e as Node2D).global_position + Vector2(0, -16)) - center
				if to_e3.length() <= reach_ax and to_e3.normalized().dot(aim_dir) > -0.1:
					var low_bonus: float = 1.45 if (float(e.get("hp")) < float(e.get("max_hp")) * 0.4 or float(e.get("vulnerable_t")) > 0.0) else 1.0
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.90 * low_bonus)), armor_dmg * 1.6, pen + 1,
							(aim_dir + Vector2(0, -0.3)).normalized() * 280.0, true, true, 58.0, true, 5.0)
						hit_nodes.append(e)
			p._action_cd = 0.44

		"mace":
			# 震地冲击波：巨额碎甲 + 震飞周围敌人进入【浮空】！
			if p.rig != null: p.rig.trigger_swing(1, true, "slam")
			WeaponVfx.spawn_slash(p.get_parent(), center, Vector2(p.facing, 0.35).normalized(), 54.0, "mace", 0, true, int(wdef.get("rarity", 3)))
			WeaponVfx.spawn_slam_shock(p.get_parent(), p.global_position + Vector2(p.facing * 22, 0), 74.0, "mace")
			AudioManager.play_sfx("sfx_explosion", -4.0, 0.08)
			AudioManager.play_sfx("sfx_heavy_swing", -2.5, 0.05)
			Fx.play_vfx(p.get_parent(), "ground-slam", p.global_position + Vector2(p.facing * 22, 0), 0.62)
			Fx.camera_punch_zoom(p.get_tree(), 1.05, 0.11)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				if (e as Node2D).global_position.distance_to(p.global_position + Vector2(p.facing * 18, 0)) <= 76.0:
					if e.has_method("take_combat_hit"):
						e.call("take_combat_hit", int(round(base_dmg * 1.65)), armor_dmg * 2.4, pen + 1,
							Vector2(p.facing * 110.0, -220.0), false, true, 68.0, true, 5.2)
						hit_nodes.append(e)
					if e.has_method("apply_launch_airborne"):
						e.call("apply_launch_airborne", 0.75, -230.0)
			p._action_cd = 0.45

		"spear":
			# 贯列冲锋：突进贯穿整列敌人，撞墙直接【钉墙】！
			if p.rig != null: p.rig.trigger_swing(2, true)
			var c_dir: float = signf(aim_dir.x if absf(aim_dir.x) > 0.05 else float(p.facing))
			WeaponVfx.spawn_afterimage(p.get_parent(), p.global_position, p.facing, Color(0.45, 0.89, 1.0, 0.60))
			WeaponVfx.spawn_thrust(p.get_parent(), center, Vector2(c_dir, 0.0), 96.0, "spear", 2, true, int(wdef.get("rarity", 3)))
			p.velocity.x = c_dir * 280.0
			AudioManager.play_sfx("sfx_heavy_swing", -3.5, 0.08)
			Fx.play_vfx(p.get_parent(), "sword-slash", center + Vector2(c_dir * 42.0, 0), 0.62, 0.0 if c_dir > 0 else PI)
			for e in p.get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e): continue
				var e2d := e as Node2D
				var dx_s: float = e2d.global_position.x - p.global_position.x
				if absf(e2d.global_position.y - p.global_position.y) < 34.0 and signf(dx_s) == c_dir and absf(dx_s) <= 104.0:
					if e.has_method("take_combat_hit"):
						var hres: Dictionary = e.call("take_combat_hit", int(round(base_dmg * 1.60)), armor_dmg * 1.35, pen + 1,
							Vector2(c_dir * 260.0, -40.0), true, true, 38.0, true, 4.0)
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
			GameState.primary_mag["count"] = mag_s - shots
			GameState.state_changed.emit()
			if p.rig != null: p.rig.trigger_recoil()
			AudioManager.play_sfx("sfx_crossbow", -3.5, 0.08)
			for si in range(shots):
				var ang_off: float = (float(si) - float(shots - 1) * 0.5) * 0.11
				var spr := Projectile.spawn(p.get_parent(), p.tile_world, center, aim_dir.rotated(ang_off) * 480.0,
					int(round(base_dmg * 0.88)), 85.0, Color("#6ee08a"), true, 0, 0, false, pen, armor_dmg, 0.25)
				spr.applies_mark = true
				spr.shooter = p
			p._action_cd = 0.26
			return true

		"longbow":
			# 满弦狙杀：拉满弓弦后射出高速穿透必暴重矢！
			var mag_l: int = int(GameState.primary_mag.get("count", 0))
			if mag_l <= 0:
				p.start_reload()
				return true
			GameState.primary_mag["count"] = mag_l - 1
			GameState.state_changed.emit()
			if p.rig != null: p.rig.trigger_recoil()
			WeaponVfx.spawn_muzzle_cone(p.get_parent(), center + aim_dir * 10.0, aim_dir, 42.0, 0.22, "longbow")
			AudioManager.play_sfx("sfx_crossbow", -2.0, 0.05)
			Fx.directional_shake(p.get_tree(), -aim_dir, 3.2, 0.11)
			Fx.camera_punch_zoom(p.get_tree(), 1.035, 0.09)
			var lpr := Projectile.spawn(p.get_parent(), p.tile_world, center, aim_dir * 760.0,
				int(round(base_dmg * 1.60)), 240.0, Color("#fae078"), true, 0,
				int(wdef.get("pierce", 1)) + 2, false, pen + 1, armor_dmg * 1.5, 1.0, 0.02, 0.0, 1.85)
			lpr.poise_dmg = 38.0
			lpr.hitstop_dur = 0.052
			lpr.shake_base = 3.6
			lpr.shooter = p
			Fx.float_text(p.get_parent(), p.global_position + Vector2(0, -24), "★ 满弦贯杀!", Color("#fae078"), 1.08)
			p._action_cd = 0.34
			return true

		"matchlock":
			# 抵肩精瞄狙击：零散布、穿甲 +1、伤害 ×1.35 并挂满【火药】！
			var mag_m: int = int(GameState.primary_mag.get("count", 0))
			if mag_m <= 0:
				p.start_reload()
				return true
			GameState.primary_mag["count"] = mag_m - 1
			GameState.state_changed.emit()
			if p.rig != null: p.rig.trigger_recoil()
			WeaponVfx.spawn_iaido_line(p.get_parent(), center + aim_dir * 14.0, center + aim_dir * 125.0, "matchlock")
			AudioManager.play_sfx("sfx_gunshot", -1.5, 0.05)
			Fx.play_vfx(p.get_parent(), "muzzle-pistol", center + aim_dir * 16.0, 0.45, aim_dir.angle())
			p.velocity.x -= aim_dir.x * 95.0
			Fx.directional_shake(p.get_tree(), -aim_dir, 4.4, 0.12)
			Fx.camera_punch_zoom(p.get_tree(), 1.04, 0.09)
			var mpr := Projectile.spawn(p.get_parent(), p.tile_world, center, aim_dir * 760.0,
				int(round(base_dmg * 1.38)), 300.0, Color("#fae078"), true, 0,
				int(wdef.get("pierce", 0)) + 1, false, pen + 1, armor_dmg * 1.55, 0.55)
			mpr.applies_powder = true
			mpr.poise_dmg = 48.0
			mpr.hitstop_dur = 0.060
			mpr.shake_base = 4.5
			mpr.shooter = p
			p._action_cd = 0.46
			return true
		_:
			return false

	if not hit_nodes.is_empty():
		p.notify_landed_hit("melee")
		CombatFeedback.apply_local_hitstop(p, hit_nodes, 0.095, false)
	return true
