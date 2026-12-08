class_name AccessoriesCatalog
extends RefCounted
## 52 件无阶核心奇物（旧月以太在矿渊角落凝结的法则残片，极低爆率，每件改写一种构筑规则）


static func _acc(id: String, name: String, group: String, size: Vector2i, price: int, desc: String, fx: Dictionary) -> Dictionary:
	var d: Dictionary = {
		"id": id, "name": name, "cat": "accessory", "rarity": 0, "req_rep": 99,
		"w": size.x, "h": size.y, "max_stack": 1, "weight": 0.25,
		"price": price, "sell_value": int(round(float(price) * 0.65)),
		"acc_group": group,
		"icon": "res://assets/sprites/items/%s.png" % id,
		"desc": desc,
	}
	for k in fx.keys():
		d[k] = fx[k]
	return d


static func build_all() -> Dictionary:
	var items: Dictionary = {}
	var list: Array[Dictionary] = [
		# ==================== 机动与平台类 (10) ====================
		_acc("acc_hermes_boots", "暗月疾风长靴", "boot", Vector2i(2, 3), 320, "移速 +22% · 传闻出自失踪信使之手，鞋跟总带着一股穿堂冷风。", {"speed_bonus": 0.22}),
		_acc("acc_cloud_bottle", "云朵秘瓶", "bottle", Vector2i(2, 3), 340, "空中额外 +1 段跳跃 · 玻璃瓶里锁着一团潮湿山雾，踩空时能托住你的脚底。", {"extra_jumps": 1}),
		_acc("acc_blizzard_bottle", "寒霜旋风瓶", "bottle", Vector2i(2, 3), 380, "空中额外 +1 跳，跳跃高度 +12% · 晃动时会听见北境冬夜的呼啸声。", {"extra_jumps": 1, "jump_bonus": 0.12}),
		_acc("acc_lucky_horseshoe", "秘银马蹄铁", "charm", Vector2i(2, 2), 360, "免疫高处坠落伤与骨折 · 老矿工钉在竖井绞盘上的护身铁，磨得发亮。", {"no_fall_dmg": true}),
		_acc("acc_frog_leg", "沼泽蛙腿护符", "boot", Vector2i(1, 2), 310, "跳跃高度 +24% · 菌窟毒沼干制而成的怪异骨饰，却让人身轻如燕。", {"jump_bonus": 0.24}),
		_acc("acc_shadow_cape", "暗影瞬步披风", "cloak", Vector2i(2, 3), 620, "翻滚冷却 -40%，翻滚后 1.5 秒内下一击必暴 · 猩红王庭影卫遗留的黑绒短篷。", {"roll_cd_mult": 0.60, "roll_iframe_bonus": 0.16, "roll_crit_window": 1.5}),
		_acc("acc_grapple_spool", "秘银钩爪卷轴", "gear", Vector2i(2, 2), 300, "钩爪射程 +45% · 绕满细密秘银丝的黄铜线轴，收放几乎没有声响。", {"grapple_range_bonus": 0.45}),
		_acc("acc_feather_pendant", "夜枭羽翼坠饰", "cloak", Vector2i(1, 2), 330, "下落重力降低 32% · 银托上嵌着一根不会沾灰的黑羽，令坠落缓如飘叶。", {"low_gravity": 0.32}),
		_acc("acc_sprint_anklet", "疾风脚环", "boot", Vector2i(1, 2), 290, "翻滚耐力消耗 -40%，移速 +10% · 刻着细碎风纹的旧银环，适合在狭窄矿道周旋。", {"roll_stam_mult": 0.60, "speed_bonus": 0.10}),
		_acc("acc_wall_claws", "攀岩虎爪", "gear", Vector2i(2, 2), 280, "贴壁自动缓降并重置摔落高度 · 早期探矿队用来攀爬竖井岩壁的铁爪。", {"wall_slide": true}),

		# ==================== 防御、生存与免疫类 (12) ====================
		_acc("acc_cobalt_shield", "秘银抗衡圆盾", "shield", Vector2i(2, 3), 400, "免疫击退，生命上限 +20 · 封渊守卫遗落的微型纹章盾，任凭重击也寸步不退。", {"no_knockback": true, "hp_bonus": 20}),
		_acc("acc_bezoar", "菌窟解毒牛黄", "gem", Vector2i(1, 2), 310, "免疫【孢子中毒】 · 长期吞食荧光菌的地下异兽结石，散发辛辣药香。", {"immune_poison": true}),
		_acc("acc_adhesive_bandage", "炼金止血绷带卷", "gem", Vector2i(1, 2), 310, "免疫【流血】 · 浸过凝血树脂的永干布带，伤口刚裂开便会发紧收口。", {"immune_bleed": true}),
		_acc("acc_brace_splint", "黑铁护骨支架", "gear", Vector2i(2, 2), 310, "免疫【骨折减速】 · 审判庭重步兵绑在胫骨外侧的暗铁护架。", {"immune_fracture": true}),
		_acc("acc_obsidian_skull", "黑曜石骷髅头", "charm", Vector2i(2, 2), 350, "免疫地牢尖刺机关伤 · 裂谷焦土里雕出的小小颅骨，触手冰凉却极硬。", {"immune_spike": true}),
		_acc("acc_thorns_ring", "荆棘反伤指环", "ring", Vector2i(1, 1), 580, "受击向攻击者反弹 120% 伤害 · 戒圈内侧长着细刺，血债必当加倍奉还。", {"thorns_pct": 1.20}),
		_acc("acc_band_regen", "猩红再生手环", "ring", Vector2i(1, 1), 540, "每 2 秒自动回复 3 点生命 · 暗红宝石像脉搏一样缓慢明灭。", {"hp_regen": 1.5}),
		_acc("acc_life_crystal_charm", "生命水晶护心镜", "gem", Vector2i(2, 2), 600, "生命上限 +65 · 矿渊深层析出的温热晶核，贴在胸口仿佛多了一颗心脏。", {"hp_bonus": 65}),
		_acc("acc_iron_skin_brooch", "铁肤圣盾胸针", "shield", Vector2i(2, 2), 680, "护甲等效防弹等级 +1（可突破至 7 级） · 教会昔日赐予前锋骑士的铁蔷薇徽章。", {"armor_class_bonus": 1}),
		_acc("acc_phoenix_totem", "不死鸟复活图腾", "charm", Vector2i(2, 3), 880, "每局濒死复活回复 50% 血量并获 3 秒无敌 · 焦黑木雕里封着一缕未熄的余烬。", {"revive_totem": true}),
		_acc("acc_vampire_fang", "始祖血族獠牙", "gem", Vector2i(1, 2), 720, "全攻击附带 10% 生命偷取 · 猩红王庭旧祭坛上供奉的断牙，见血便会轻颤。", {"lifesteal_bonus": 0.10}),
		_acc("acc_med_pouch", "战地急救魔囊", "gear", Vector2i(2, 3), 350, "用药读条 +35%，治疗效果 +20% · 缝着鸦羽标记的旧皮囊，总能第一时间摸到绷带。", {"med_speed_bonus": 0.35, "heal_bonus": 0.20}),

		# ==================== 战斗与武器专精类 (14) ====================
		_acc("acc_feral_claws", "狂野兽爪手套", "glove", Vector2i(2, 2), 620, "近战攻速 +35% · 兽皮指套浸满深渊躁气，握上刀柄便不自觉加快挥斩。", {"melee_spd_bonus": 0.35}),
		_acc("acc_titan_glove", "泰坦力量拳套", "glove", Vector2i(2, 2), 600, "近战击退 +65%，攻击范围 +28% · 沉重的黑铁护手，挥出的每一击都像矿车撞击。", {"melee_kb_bonus": 0.65, "melee_reach_bonus": 0.28}),
		_acc("acc_sniper_scope", "暗月狙击瞄具", "eye", Vector2i(2, 2), 680, "远程暴击 +28%，弹速 +40% · 磨制极精的紫晶镜片，在昏暗长廊里也能锁死要害。", {"ranged_crit_bonus": 0.28, "proj_speed_bonus": 0.40}),
		_acc("acc_magic_quiver", "秘法箭袋", "gear", Vector2i(2, 3), 660, "弓弩伤害 +28%，40% 概率不耗弹 · 袋底刻着微弱空间符文，箭矢总比数出来的多几支。", {"bow_dmg_bonus": 0.28, "ammo_save_chance": 0.40}),
		_acc("acc_gunpowder_horn", "炼金黑火药号角", "gear", Vector2i(2, 2), 720, "火枪/短炮伤害 +32% 且子弹附带范围爆破 · 角内火药受潮不熄，震声如雷。", {"gun_dmg_bonus": 0.32, "blast_bonus": 0.35, "gun_explosive_rounds": true}),
		_acc("acc_shark_tooth", "深渊鲨齿项链", "charm", Vector2i(1, 2), 680, "全攻击穿甲等级 +1 · 惨白锯齿串成的骨链，专咬重甲缝隙。", {"pen_bonus": 1}),
		_acc("acc_destroyer_emblem", "毁灭者纹章", "charm", Vector2i(1, 2), 720, "全伤害 +22%，全暴击 +12% · 残破战旗上扯下的铜徽，沾满三百年未干的杀意。", {"all_dmg_bonus": 0.22, "all_crit_bonus": 0.12}),
		_acc("acc_quick_loader", "疾速弹匣扣", "gear", Vector2i(2, 2), 560, "远程换弹速度 +45% · 猎魔老兵自制的弹簧快拔扣，盲装也不卡壳。", {"reload_bonus": 0.45}),
		_acc("acc_pierce_sigil", "贯甲符文印记", "gem", Vector2i(1, 2), 680, "远程弹道额外穿透 +2 敌 · 细如发丝的银色刻石，令弹丸势如破竹。", {"pierce_bonus": 2}),
		_acc("acc_ricochet_prism", "折光弹射棱镜", "gem", Vector2i(1, 2), 760, "远程弹道岩壁反弹 +3 次，每次反弹增伤 +25% · 旧月碎晶磨成的多面体，改写了弹道走向。", {"bounce_bonus": 3, "bounce_dmg_bonus": 0.25}),
		_acc("acc_executioner_seal", "处刑者暴击印玺", "ring", Vector2i(1, 1), 740, "暴击伤害倍率跃升至 2.20× · 审判庭处刑官的冷铁私章，出手便不留活口。", {"crit_mult_bonus": 0.70}),
		_acc("acc_berserk_heart", "狂战士血心", "gem", Vector2i(2, 2), 720, "生命低于 50% 时全伤害 +55%、近战攻速 +30% · 越是濒死，这颗赤红矿石跳得越疯。", {"low_hp_dmg_bonus": 0.55, "low_hp_spd_bonus": 0.30}),
		_acc("acc_armor_shredder", "碎甲锯齿护符", "gear", Vector2i(2, 2), 380, "对敌护甲耐久破坏 +45% · 铁匠铺淘汰下来的倒钩齿轮，刮在铁甲上格外刺耳。", {"armor_dmg_bonus": 0.45}),
		_acc("acc_silent_muzzle", "寂静暗影消音符", "cloak", Vector2i(1, 3), 350, "开火与挖矿噪音 -45% · 织影蛛丝缠绕的哑铜环，把动静吞进阴影里。", {"noise_mult": 0.55}),

		# ==================== 挖矿、探索与撤离类 (10) ====================
		_acc("acc_miner_band", "深渊疾掘指环", "ring", Vector2i(1, 1), 340, "挖矿速度 +30%，触及距离 +20px · 老矿工代代相传的粗铜戒，戴上后挥镐格外顺手。", {"mine_bonus": 0.30, "reach_bonus": 20.0}),
		_acc("acc_night_owl_lens", "夜枭幽光镜片", "eye", Vector2i(2, 2), 330, "地下照明视野半径 +0.85 · 淡琥珀色单片镜，能在极黑矿道里多看清几步退路。", {"light_bonus": 0.85}),
		_acc("acc_treasure_sonar", "寻宝共鸣罗盘", "eye", Vector2i(2, 2), 450, "隔墙微光感知附近容器 · 指针从不指北，只会朝黑暗里藏着贵重物的方向轻颤。", {"chest_sonar": true}),
		_acc("acc_lucky_charm", "暗月眷顾护符", "charm", Vector2i(1, 2), 840, "高阶遗物与奇物出现率 +60% · 一枚两面都刻着残月的古银币，不知换过多少主人的命。", {"loot_luck": 0.60}),
		_acc("acc_master_lockpick", "盗圣万能撬锁戒", "ring", Vector2i(1, 2), 680, "撬锁提速 +80%，50% 概率不耗开锁器 · 戒托里藏着三根极细的秘银暗针。", {"lockpick_speed": 0.80, "lockpick_save": 0.50}),
		_acc("acc_extract_beacon", "空间折跃信标", "gem", Vector2i(1, 2), 640, "所有撤离点读条加快 +45% · 刻满封渊坐标的冷银棱柱，让你在瘴气合拢前抢出几秒。", {"extract_speed": 0.45}),
		_acc("acc_pack_mule", "驼兽负重腰带", "gear", Vector2i(2, 3), 560, "最大负重上限 +18kg · 宽厚牛皮束腰，背起整幅古画也不至于喘不过气。", {"carry_bonus": 18.0}),
		_acc("acc_bomb_satchel", "爆破大师火药袋", "gear", Vector2i(2, 3), 580, "黑火药爆破弹威力与范围 +50% · 沾满硫磺味的旧帆布袋，专炸最厚的密室青砖。", {"blast_bonus": 0.50}),
		_acc("acc_ore_magnet", "富矿共鸣磁石", "gem", Vector2i(2, 2), 580, "挖矿 50% 概率双倍收获 · 矿渊天然生成的黑磁石，能把碎岩里的好矿全吸出来。", {"double_ore_chance": 0.50}),
		_acc("acc_stamina_flask", "永动耐力琉璃瓶", "bottle", Vector2i(2, 3), 350, "耐力上限 +40，回复速度 +35% · 瓶里晃着永远不会见底的淡绿薄荷露。", {"stamina_max_bonus": 40.0, "stamina_regen_bonus": 0.35}),

		# ==================== 经济、社交与测绘类 (6) ====================
		_acc("acc_discount_card", "黑市贵宾折价卡", "charm", Vector2i(1, 2), 420, "全镇三位商人处购物 8.5 折 · 边境黑市老主顾才认的暗纹铜牌。", {"shop_discount": 0.15}),
		_acc("acc_greedy_coin", "贪婪黄金古币", "charm", Vector2i(1, 1), 420, "售出矿石与战利品金币 +18% · 边缘被咬过牙印的旧金币，商人们见了总愿意多给点价。", {"sell_bonus": 0.18}),
		_acc("acc_insurance_seal", "暗月契约保单印", "ring", Vector2i(1, 1), 340, "战前装备投保费 -35% · 巴林亲手刻的铁印章，盖上去的装备他会多上点心。", {"insure_discount": 0.35}),
		_acc("acc_repair_kit", "矮人便携修甲盒", "gear", Vector2i(2, 3), 330, "铁匠铺修甲费 -40% · 装满铆钉与小铁锤的油布盒，省下巴林不少工夫。", {"repair_discount": 0.40}),
		_acc("acc_rose_brooch", "永夜蔷薇胸针", "charm", Vector2i(1, 1), 390, "赠礼好感度 +25% · 暗红丝绒衬底的旧银蔷薇，别在衣领上显得不那么像个粗鲁矿工。", {"gift_affection_bonus": 0.25}),
		_acc("acc_abyss_compass", "深渊测绘魔仪", "eye", Vector2i(2, 2), 380, "迷雾大地图揭示半径 +65% · 父亲那代勘探队留下的黄铜测距仪，能提前摸清矿道脉络。", {"fog_radius_bonus": 0.65}),
	]
	for d in list:
		items[str(d["id"])] = d
	return items
