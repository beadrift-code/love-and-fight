class_name CombatMarks
extends RefCounted
## Native UI pixels. Atlas order matches tools/pixel_art/combat_marks.py.
const ATLAS := preload("res://assets/vfx/combat_marks.png")
const SIZE := Vector2(16, 16)
const BADGES := preload("res://assets/vfx/combat_badges.png")
const BADGE_SIZE := Vector2(10, 10)
const BADGE_STEP := 12
const INK := Color("#201924")
const PAPER := Color("#f2e5cc")
const GOLD := Color("#edc47c")
const ROSE := Color("#eea0a2")
const MINT := Color("#acd3b2")
const KEYS := [
	&"block", &"shatter", &"opening", &"bleed", &"crit", &"execute", &"pin", &"airborne",
	&"powder", &"hunt", &"stun", &"burn", &"poison", &"fracture", &"slow", &"parry",
	&"phoenix", &"ward", &"heal", &"jam", &"reload", &"empty", &"feather", &"core",
	&"totem", &"blast", &"hemorrhage", &"combo", &"hook", &"swap", &"fall", &"trap",
	&"patrol", &"landing", &"ammo_space",
]
const GUIDE := {
	&"block": "格挡", &"shatter": "护甲碎裂", &"opening": "破绽 · 近战命中可处决",
	&"bleed": "流血", &"crit": "暴击", &"execute": "处决", &"pin": "钉墙 · 近战可背刺",
	&"airborne": "浮空 · 远程追射增伤", &"powder": "火药 · 近战可引爆", &"hunt": "猎标 · 近战增伤",
	&"stun": "眩晕", &"burn": "灼烧", &"poison": "中毒", &"fracture": "骨折", &"slow": "迟缓",
	&"parry": "完美弹反 · 下击必暴", &"phoenix": "不死鸟 · 复生护身", &"ward": "壁垒护身",
	&"heal": "回复生命", &"jam": "卡壳", &"reload": "完美装填 · 首弹增强", &"empty": "弹药耗尽",
	&"feather": "羽落疾行", &"core": "击破两侧菌核", &"totem": "击破守护图腾", &"blast": "火药引爆",
	&"hemorrhage": "放血", &"combo": "连携出招", &"hook": "飞索牵引", &"swap": "瞬切连携",
	&"fall": "跌伤", &"trap": "伏击", &"patrol": "巡逻队接近", &"landing": "缓冲着陆 · 化解高处坠落",
	&"ammo_space": "退弹位不足 · 整理装备袋或背包",
}


static func region(mark: StringName) -> Rect2:
	var index := KEYS.find(mark)
	return Rect2(Vector2(index % 8, floori(index / 8.0)) * SIZE, SIZE)


static func badge_region(mark: StringName) -> Rect2:
	var index := KEYS.find(mark)
	return Rect2(Vector2(index % 8, floori(index / 8.0)) * BADGE_SIZE, BADGE_SIZE)


static func texture(mark: StringName, badge := false) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = BADGES if badge else ATLAS
	icon.region = badge_region(mark) if badge else region(mark)
	return icon


## A refreshed or newly observed effect starts its countdown at the observed duration.
static func remaining_fraction(clocks: Dictionary, mark: StringName, seconds: float) -> float:
	if seconds <= 0.0:
		clocks.erase(mark)
		return 0.0
	var clock: Vector2 = clocks.get(mark, Vector2.ZERO)
	if seconds > clock.x:
		clock.y = seconds
	clocks[mark] = Vector2(seconds, clock.y)
	return clampf(seconds / maxf(seconds, clock.y), 0, 1)
