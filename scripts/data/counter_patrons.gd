extends RefCounted
## "who" and buyer seats describe the transaction. A patron is the person filling that role.

const NAMES := ["阿岚","索恩","洛温","米拉","赛勒","伊桑","维尔","柯林","安柏","瑞恩","海泽","波尔","诺伊","佩林","莫恩","西珀","里斯","温斯","达因","梅洛","费恩","尤里","奥兰","凯恩","菲尔","莱恩","艾丝","格雷","希尔","卢瑟","泰勒","泽恩"]
# Stable IDs index complete illustrations. Append rows rather than reordering saved identities.
const VISITORS := [
	["莉塔","扳道工","末班车要进站了。"],
	["老布伦","矿井工头","井下干了半辈子，该歇了。"],
	["露易丝","电报员","趁着换班，跑来一趟。"],
	["吉米","报童","我想换辆送报的车！"],
	["沈婆婆","裁缝","这是老街拆迁时收的。"],
	["巴特","铸铜工","今儿炉子停了，出来转转。"],
	["林素","巡诊医生","我还得去北街出诊。"],
	["奥伦","钟表匠","老了，眼睛跟不上了。"],
	["贝拉","面包师","明早得再买一袋面粉。"],
	["辛格","摆渡人","潮退了，得赶回渡口。"],
	["妮妮","跑腿小妹","妈妈让我送来的！"],
	["埃丝特","女伯爵","祖宅里有太多旧东西。"],
	["西蒙","银行经理","做笔干脆的买卖吧。"],
	["格蕾","火车司机","机务段腾库房，清出来的。"],
	["埃文","入殓师","托我出手的人已离开镇子。"],
	["阿雅","花商","用它换点春天的种子。"],
	["阿澄","小学生","爷爷说，来这里问问。"],
	["塞缪尔","船长","箱子跟我出过两趟远洋。"],
	["艾达","采药人","山路太滑，我就不多跑了。"],
	["尤里","小提琴手","剧院快开场了。"],
	["莫娜","马车夫","马还在外面淋雨呢。"],
	["戈登","牧羊人","山里带下来的，看看？"],
	["艾琳","女学生","我攒钱想买套旧书。"],
	["凯","铁匠","师父叫我来碰碰运气。"],
	["程钰","茶商","今早才从南边回来。"],
	["佩吉","点灯人","趁天还亮，谈个价吧。"],
	["米洛","老站长","老车站的东西，留个念想。"],
	["拉菲","戏法学徒","猜猜里头藏着什么？"],
	["黛薇","珠宝商","听说你眼光好。"],
	["芬恩","农场帮工","家里谷仓翻出来的。"],
	["玛莎","鱼贩","今天的鱼早早就卖完了。"],
	["里奥","唱诗班童声","老师在门口等我呢。"],
	["薇拉","剧院演员","以前演出时留下的。"],
	["雷德","退役少校","我只带得走一只行李箱。"],
	["阿宁","邮差","信都送完了，顺路来一趟。"],
	["伊芙","修院院长","修院要换一批新窗。"],
]
const PADDLES := [17,52,31,86,24,69]


static func portrait(id: int) -> Dictionary:
	var row: Array = VISITORS[id]
	return {"portrait":id, "name":row[0], "trade":row[1]}


static func paddle(seat: int) -> int:
	return PADDLES[seat] if seat >= 0 and seat < PADDLES.size() else -1


const BUYER_TRADES := [
	["没落勋爵","古堡管家","遗产代办","巡游鉴藏家"],
	["矿契持有人","岩脉勘探员","选矿师","矿运商"],
	["修院司库","圣堂抄录员","巡礼人","礼器修复师"],
	["退伍军需官","城门守备","商队护卫","马厩军士"],
	["钟楼技师","齿轮匠","仪器商","升降机监工"],
	["戏院管事","杂货行东主","旅舍掌柜","集市采购人"],
]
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


static func seller(day: int, _kind: int, number := 1) -> Dictionary:
	# Shuffle a deck once per save. Consecutive guests never repeat inside a day,
	# and truncated days still cycle through all 36 opening visitors.
	var order := _shuffle(range(VISITORS.size()),_rng("window portraits"))
	var first := maxi(0,day-2) * 11
	# The introductory porter already occupies the first place in his queue.
	if day==2 and not FirstDay.stage().is_empty(): order.insert(0,order.pop_at(order.find(5)))
	return portrait(order[(first+maxi(0,number-1)) % order.size()])


static func bidders(day: int, number: int) -> Array:
	var rng := _rng("auction/%d/%d" % [day,number])
	var names := _shuffle(NAMES.duplicate(),rng)
	var seats := []
	for i in BUYER_TRADES.size():
		var trades: Array = BUYER_TRADES[i]
		seats.append({"name":names[i],"trade":trades[rng.randi_range(0,trades.size()-1)],"paddle":paddle(i)})
	return seats
