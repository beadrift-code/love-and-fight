class_name AccessoriesCatalog
extends RefCounted
## 52 件泰拉瑞亚式唯一奇物饰品（无品阶 rarity=0，极低爆率，每件都拥有独一无二的真实玩法机制！）


static func _acc(id: String, name: String, group: String, price: int, desc: String, fx: Dictionary) -> Dictionary:
	var d: Dictionary = {
		"id": id, "name": name, "cat": "accessory", "rarity": 0, "req_rep": 99,
		"w": 1, "h": 1, "max_stack": 1, "weight": 0.25,
		"price": price, "sell_value": int(round(float(price) * 0.65)),
		"acc_group": group,
		"icon": "res://assets/sprites/items/ico_acc_%s.png" % group,
		"desc": "【无阶奇物】" + desc,
	}
	for k in fx.keys():
		d[k] = fx[k]
	return d


static func build_all() -> Dictionary:
	var items: Dictionary = {}
	var list: Array[Dictionary] = [
		# ==================== 机动与平台跳跃类 (10) ====================
		_acc("acc_hermes_boots", "暗月疾风长靴", "boot", 320, "移动速度永久 +22%，跑刀搜刮神装！", {"speed_bonus": 0.22}),
		_acc("acc_cloud_bottle", "云朵秘瓶", "bottle", 340, "赋予额外 +1 次空中二段跳（可与薇薇安叠加）！", {"extra_jumps": 1}),
		_acc("acc_blizzard_bottle", "寒霜旋风瓶", "bottle", 380, "额外 +1 次空中跳且跳跃高度 +12%！", {"extra_jumps": 1, "jump_bonus": 0.12}),
		_acc("acc_lucky_horseshoe", "幸运秘银马蹄铁", "charm", 360, "永久免疫高处坠落伤害与坠落骨折！", {"no_fall_dmg": true}),
		_acc("acc_frog_leg", "沼泽蛙腿护符", "boot", 310, "跳跃高度 +24%，轻松跃上高台矿道！", {"jump_bonus": 0.24}),
		_acc("acc_shadow_cape", "暗影瞬步披风", "cloak", 620, "【暗影刺客核心】翻滚冷却 -40%，翻滚后 1.5 秒内下一击必定暴击！", {"roll_cd_mult": 0.60, "roll_iframe_bonus": 0.16, "roll_crit_window": 1.5}),
		_acc("acc_grapple_spool", "秘银钩爪卷轴", "gear", 300, "钩爪发射射程 +45%，洞穴摆荡如履平地！", {"grapple_range_bonus": 0.45}),
		_acc("acc_feather_pendant", "羽翼缓降坠饰", "cloak", 330, "下落重力降低 32%，宛如羽毛般轻盈滑翔！", {"low_gravity": 0.32}),
		_acc("acc_sprint_anklet", "疾风脚环", "boot", 290, "翻滚耐力消耗 -40%，移动速度 +10%！", {"roll_stam_mult": 0.60, "speed_bonus": 0.10}),
		_acc("acc_wall_claws", "攀岩虎爪", "gear", 280, "接触岩壁时自动减速缓降并重置摔落高度！", {"wall_slide": true}),

		# ==================== 防御、生存与免疫类 (12) ====================
		_acc("acc_cobalt_shield", "秘银抗衡圆盾", "shield", 400, "永久免疫击退并提升 +20 生命上限！", {"no_knockback": true, "hp_bonus": 20}),
		_acc("acc_bezoar", "菌窟解毒牛黄", "gem", 310, "永久免疫【孢子中毒】持续掉血！", {"immune_poison": true}),
		_acc("acc_adhesive_bandage", "炼金止血绷带卷", "gem", 310, "永久免疫【流血】异常状态！", {"immune_bleed": true}),
		_acc("acc_brace_splint", "黑铁护骨支架", "gear", 310, "永久免疫【骨折减速】异常状态！", {"immune_fracture": true}),
		_acc("acc_obsidian_skull", "黑曜石骷髅头", "charm", 350, "永久免疫地牢尖刺机关伤害！", {"immune_spike": true}),
		_acc("acc_thorns_ring", "荆棘反伤指环", "ring", 580, "【重甲反伤核心】受击向攻击者反弹 120% 荆棘伤害！", {"thorns_pct": 1.20}),
		_acc("acc_band_regen", "猩红再生手环", "ring", 540, "每 2 秒自动恢复 3 点生命值！", {"hp_regen": 1.5}),
		_acc("acc_life_crystal_charm", "生命水晶护心镜", "gem", 600, "最大生命上限永久 +65！", {"hp_bonus": 65}),
		_acc("acc_iron_skin_brooch", "铁肤圣盾胸针", "shield", 680, "【圣盾坦克核心】护甲等效防弹等级 +1（可突破至 7 级防弹）！", {"armor_class_bonus": 1}),
		_acc("acc_phoenix_totem", "不死鸟复活图腾", "charm", 880, "【不死狂战核心】每局濒死复活回复 50% 血量并获得 3 秒无敌狂暴！", {"revive_totem": true}),
		_acc("acc_vampire_fang", "始祖吸血鬼獠牙", "gem", 720, "【嗜血站撸核心】全攻击附带 10% 生命偷取！", {"lifesteal_bonus": 0.10}),
		_acc("acc_med_pouch", "战地急救魔囊", "gear", 350, "打药/绷带读条提速 +35%，治疗效果 +20%！", {"med_speed_bonus": 0.35, "heal_bonus": 0.20}),

		# ==================== 战斗与武器专精类 (14) ====================
		_acc("acc_feral_claws", "狂野兽爪手套", "glove", 620, "【极速近战核心】所有近战武器攻击速度 +35%！", {"melee_spd_bonus": 0.35}),
		_acc("acc_titan_glove", "泰坦力量拳套", "glove", 600, "近战击退 +65%，近战攻击范围 +28%！", {"melee_kb_bonus": 0.65, "melee_reach_bonus": 0.28}),
		_acc("acc_sniper_scope", "暗月狙击瞄准镜", "eye", 680, "【远程狙杀核心】远程暴击率 +28%，弹道初速 +40%！", {"ranged_crit_bonus": 0.28, "proj_speed_bonus": 0.40}),
		_acc("acc_magic_quiver", "秘法箭袋", "gear", 660, "【弓弩箭雨核心】弓/弩伤害 +28%，40% 概率射击不消耗弹药！", {"bow_dmg_bonus": 0.28, "ammo_save_chance": 0.40}),
		_acc("acc_gunpowder_horn", "炼金黑火药号角", "gear", 720, "【爆破枪手核心】火绳枪/短筒炮伤害 +32% 且全部子弹附带范围爆炸！", {"gun_dmg_bonus": 0.32, "blast_bonus": 0.35, "gun_explosive_rounds": true}),
		_acc("acc_shark_tooth", "深渊鲨齿项链", "charm", 680, "所有攻击护甲穿透等级 +1，破甲无阻！", {"pen_bonus": 1}),
		_acc("acc_destroyer_emblem", "毁灭者纹章", "charm", 720, "全武器伤害 +22%，全暴击率 +12%！", {"all_dmg_bonus": 0.22, "all_crit_bonus": 0.12}),
		_acc("acc_quick_loader", "疾速弹匣扣", "gear", 560, "所有远程武器换弹速度 +45%！", {"reload_bonus": 0.45}),
		_acc("acc_pierce_sigil", "贯甲符文印记", "gem", 680, "【贯通穿透核心】所有远程弹道额外穿透 +2 名敌人！", {"pierce_bonus": 2}),
		_acc("acc_ricochet_prism", "折光弹射棱镜", "gem", 760, "【弹射弹幕核心】所有远程弹道岩壁反弹 +3 次，每次反弹增伤 +25%！", {"bounce_bonus": 3, "bounce_dmg_bonus": 0.25}),
		_acc("acc_executioner_seal", "处刑者暴击印玺", "ring", 740, "【一击必杀核心】暴击伤害倍率直接跃升至 2.20×！", {"crit_mult_bonus": 0.70}),
		_acc("acc_berserk_heart", "狂战士血心", "gem", 720, "【压血狂战核心】生命低于 50% 时全伤害 +55%、近战攻速 +30%！", {"low_hp_dmg_bonus": 0.55, "low_hp_spd_bonus": 0.30}),
		_acc("acc_armor_shredder", "碎甲锯齿护符", "gear", 380, "对敌人护甲耐久的破坏力 +45%！", {"armor_dmg_bonus": 0.45}),
		_acc("acc_silent_muzzle", "寂静暗影消音符", "cloak", 350, "开火与挖矿传播噪音降低 45%，极难惊动怪群！", {"noise_mult": 0.55}),

		# ==================== 挖矿、探索与撤离类 (10) ====================
		_acc("acc_miner_band", "深渊疾掘指环", "ring", 340, "矿镐挖掘速度 +30%，挖掘与搭平台触及距离 +20px！", {"mine_bonus": 0.30, "reach_bonus": 20.0}),
		_acc("acc_night_owl_lens", "夜枭幽光镜片", "eye", 330, "地下照明视野半径大幅扩大 +0.85！", {"light_bonus": 0.85}),
		_acc("acc_treasure_sonar", "寻宝共鸣罗盘", "eye", 450, "永久隔墙微光探测附近容器位置（无需赛琳契约）！", {"chest_sonar": true}),
		_acc("acc_lucky_charm", "摸金暗月护符", "charm", 840, "【欧皇摸金核心】大金/大红/奇物爆率大幅提升 +60%！", {"loot_luck": 0.60}),
		_acc("acc_master_lockpick", "盗圣万能撬锁戒", "ring", 680, "【盗圣密室核心】撬锁提速 +80%，且 50% 概率不消耗开锁器！", {"lockpick_speed": 0.80, "lockpick_save": 0.50}),
		_acc("acc_extract_beacon", "空间折跃信标", "gem", 640, "所有撤离点读条速度加快 +45%！", {"extract_speed": 0.45}),
		_acc("acc_pack_mule", "驼兽负重腰带", "gear", 560, "随身最大负重上限永久 +18kg！", {"carry_bonus": 18.0}),
		_acc("acc_bomb_satchel", "爆破大师火药袋", "gear", 580, "投掷黑火药爆破弹威力与范围 +50%！", {"blast_bonus": 0.50}),
		_acc("acc_ore_magnet", "富矿共鸣磁石", "gem", 580, "挖掘矿脉时有 50% 概率双倍收获矿石！", {"double_ore_chance": 0.50}),
		_acc("acc_stamina_flask", "永动耐力琉璃瓶", "bottle", 350, "耐力上限 +40 且耐力回复速度 +35%！", {"stamina_max_bonus": 40.0, "stamina_regen_bonus": 0.35}),

		# ==================== 经济、社交与辅助类 (6) ====================
		_acc("acc_discount_card", "黑市贵宾折价卡", "charm", 420, "在全镇三位商人处购物永久享 8.5 折优惠！", {"shop_discount": 0.15}),
		_acc("acc_greedy_coin", "贪婪黄金古币", "charm", 420, "出售矿石与战利品获得的金币额外 +18%！", {"sell_bonus": 0.18}),
		_acc("acc_insurance_seal", "暗月契约保单印", "ring", 340, "战前装备投保费用永久减免 35%！", {"insure_discount": 0.35}),
		_acc("acc_repair_kit", "矮人便携修甲盒", "gear", 330, "铁匠铺护甲维修费用永久减免 40%！", {"repair_discount": 0.40}),
		_acc("acc_rose_brooch", "永夜蔷薇胸针", "charm", 390, "赠送怪物娘礼物时获得的好感度额外 +25%！", {"gift_affection_bonus": 0.25}),
		_acc("acc_abyss_compass", "深渊测绘魔仪", "eye", 380, "迷雾大地图探索揭示半径永久扩大 +65%！", {"fog_radius_bonus": 0.65}),
	]
	for d in list:
		items[str(d["id"])] = d
	return items
