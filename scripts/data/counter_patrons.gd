extends RefCounted
## "who" and buyer seats describe the transaction. A patron is the person filling that role.

const NAMES := ["阿岚","索恩","洛温","米拉","赛勒","伊桑","维尔","柯林","安柏","瑞恩","海泽","波尔","诺伊","佩林","莫恩","西珀","里斯","温斯","达因","梅洛","费恩","尤里","奥兰","凯恩","菲尔","莱恩","艾丝","格雷","希尔","卢瑟","泰勒","泽恩"]
const SELLER_TRADES := [
	["竖井掌灯人","斜井支架工","矿车挂钩工","洗矿工"],
	["巡镇货郎","旧书摊主","遗物经纪","钟楼估价师"],
	["河港转运商","边关押货人","渡口掮客","弹药跑商"],
	["退役斥候","返乡哨兵","负伤护路员","解甲骑手"],
	["温室药师","巡诊助手","野地采药人","酒窖配剂师"],
	["票号跑街","驿站信差","商团采办","账房代理"],
]
const BUYER_TRADES := [
	["没落勋爵","古堡管家","遗产代办","巡游鉴藏家"],
	["矿契持有人","岩脉勘探员","选矿师","矿运商"],
	["修院司库","圣堂抄录员","巡礼人","礼器修复师"],
	["退伍军需官","城门守备","商队护卫","马厩军士"],
	["钟楼技师","齿轮匠","仪器商","升降机监工"],
	["戏院管事","杂货行东主","旅舍掌柜","集市采购人"],
]
# Smock, cravat, satchel, gambeson, herb coat, doublet, tool apron, abbey mantle.
const SELLER_COATS := [[0,6,8,9,12,14],[1,2,5,10,13],[2,3,9,10,14],[3,0,10,11,13],[4,6,12,15],[2,1,7,9,13]]
const BUYER_COATS := [[5,1,7,13],[0,6,2,9,14],[7,1,4,10,15],[3,2,5,11],[6,0,1,9,12],[1,2,5,8,13]]
const DYES := [Color("#315955"),Color("#844051"),Color("#495d84"),Color("#765641"),Color("#6a477d"),Color("#728052"),Color("#896c40"),Color("#525969"),Color("#9b5244"),Color("#486c87")]


static func _rng(key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%s" % [GameState.patron_seed,key]).hash()
	return rng


static func _shuffle(values: Array, rng: RandomNumberGenerator) -> Array:
	for i in range(values.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var held: Variant = values[j]
		values[j] = values[i]
		values[i] = held
	return values


static func _person(rng: RandomNumberGenerator, person_name: String, face: int, trades: Array, coats: Array) -> Dictionary:
	var trade: String = trades[rng.randi_range(0,trades.size()-1)]
	var coat: int = coats[rng.randi_range(0,coats.size()-1)]
	var dye := rng.randi_range(0,DYES.size()-1)
	var build := rng.randi_range(-2,2)
	# Worn clothes use practical ties, patches or a small keepsake.
	var fastening := rng.randi_range(-2,5 if coat >= 8 else 7)
	return {"name":person_name,"trade":trade,"face":face,"coat":coat,"dye":dye,"build":build,"fastener":maxi(-1,fastening)}


static func seller(day: int, kind: int, number := 1) -> Dictionary:
	var visit := maxi(0,day-2)
	var rng := _rng("gate/%d" % day)
	# Alternate two disjoint casts. Shuffle each block again when it returns.
	var cast := _shuffle(range(24),_rng("gate cast"))
	var half := (visit/12)%2 * 12
	var block := _shuffle(cast.slice(half,half+12),_rng("gate block/%d" % (visit/12)))
	var face: int = block[visit%12]
	if number > 1:
		var others := range(24)
		others.erase(face)
		face = _shuffle(others,_rng("queue faces/%d" % day))[number-2]
		rng = _rng("gate/%d/%d" % [day,number])
	return _person(rng,NAMES[rng.randi_range(0,NAMES.size()-1)],face,SELLER_TRADES[kind],SELLER_COATS[kind])


static func bidders(day: int, number: int) -> Array:
	var rng := _rng("auction/%d/%d" % [day,number])
	var faces := _shuffle(range(24),rng)
	var names := _shuffle(NAMES.duplicate(),rng)
	var seats := []
	for i in BUYER_TRADES.size():
		seats.append(_person(rng,names[i],faces[i],BUYER_TRADES[i],BUYER_COATS[i]))
	return seats
