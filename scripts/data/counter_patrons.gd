extends RefCounted
## "who" and buyer seats describe the transaction. A patron is the person filling that role.

const NAMES := ["阿岚","索恩","洛温","米拉","赛勒","伊桑","维尔","柯林","安柏","瑞恩","海泽","波尔","诺伊","佩林","莫恩","西珀","里斯","温斯","达因","梅洛","费恩","尤里","奥兰","凯恩","菲尔","莱恩","艾丝","格雷","希尔","卢瑟","泰勒","泽恩"]
# Stable IDs index complete illustrations. Append rows rather than reordering saved identities.
const VISITORS := [
	["莉塔","扳道工","听，末班车进站了。"],
	["老布伦","矿井工头","井下干了半辈子，收工喽。"],
	["露易丝","电报员","趁着换班，跑来一趟。"],
	["吉米","报童","给我换辆送报的车，够吗？"],
	["沈婆婆","裁缝","这是老街改建时收的。"],
	["巴特","铸铜工","今儿炉子停了，出来转转。"],
	["林素","巡诊医生","北街还有个病人等我。"],
	["奥伦","钟表匠","小字都糊成一团喽。"],
	["贝拉","面包师","明早的面粉还差一袋。"],
	["辛格","摆渡人","潮退了，得赶回渡口。"],
	["妮妮","跑腿小妹","妈妈让我送来的！"],
	["埃丝特","女伯爵","祖宅的阁楼又满了。"],
	["西蒙","钱庄司事","咱们都省点时间，如何？"],
	["格蕾","火车司机","机务段腾库房，清出来的。"],
	["埃文","入殓师","托我出手的人已离开镇子。"],
	["阿雅","花商","用它换点春天的种子。"],
	["阿澄","学童","爷爷说，来这里问问。"],
	["塞缪尔","船长","箱子跟我出过两趟远洋。"],
	["艾达","采药人","山路太滑，我就不多跑了。"],
	["塞巴斯","小提琴手","剧院快开场了。"],
	["莫娜","马车夫","马还在外面淋雨呢。"],
	["戈登","牧羊人","山里带下来的，看看？"],
	["艾琳","女学生","那套旧书还给我留着呢。"],
	["凯","铁匠","师父叫我来碰碰运气。"],
	["程钰","茶商","今早才从南边回来。"],
	["佩吉","点灯人","趁天还亮，谈个价吧。"],
	["米洛","老站长","老车站拆下来的，轻点。"],
	["拉菲","戏法学徒","猜猜里头藏着什么？"],
	["黛薇","珠宝商","听说你眼光好。"],
	["芬恩","农场帮工","家里谷仓翻出来的。"],
	["玛莎","鱼贩","今天的鱼早早就卖完了。"],
	["里奥","唱诗班童声","老师在门口等我呢。"],
	["薇拉","剧院演员","以前演出时留下的。"],
	["雷德","退役少校","我只带得走一只行李箱。"],
	["阿宁","邮差","信都送完了，顺路来一趟。"],
	["伊芙","修院院长","修院换窗，还差些钱。"],
]
const PADDLES := [17,52,31,86,24,69]


# Price changes and their generic cues are saved by EstateBusiness. Only
# the words spoken at the counter depend on the person holding the parcel.
const SELLER_LINES := {
	3: { # 吉米
		"您这么上心，得再算算。": "这么抢手？早知道多喊点了！",
		"您看还要多久？我得走了。": "晚报要到了，快点成吗？",
		"慢慢看，价不变。": "您慢慢看。我数数零钱。",
		"涨点价，我才舍得卖。": "再添点，够我换个车铃。",
		"算了，再让您一点。": "便宜卖您，别耽误我送报！",
		"别再摸了，收不收？": "您买不买？我得跑啦！",
		"别家也开了价。": "街口那家也出价啦！",
	},
	10: { # 妮妮
		"您这么上心，得再算算。": "妈妈是不是说便宜了？",
		"您看还要多久？我得走了。": "我答应妈妈马上回去的。",
		"慢慢看，价不变。": "妈妈说就这个价。",
		"涨点价，我才舍得卖。": "那，能再多给一点吗？",
		"算了，再让您一点。": "少一点也行。就一点哦。",
		"别再摸了，收不收？": "我能跟妈妈说卖掉了吗？",
		"别家也开了价。": "刚才那家也想买！",
	},
	16: { # 阿澄
		"您这么上心，得再算算。": "咦，爷爷是不是少算了？",
		"您看还要多久？我得走了。": "糟了，快上课了！",
		"慢慢看，价不变。": "没记错，爷爷说了两遍。",
		"涨点价，我才舍得卖。": "我还想买个本子，行吗？",
		"算了，再让您一点。": "便宜点也行。上课铃响了！",
		"别再摸了，收不收？": "到底收不收呀？",
		"别家也开了价。": "前一家出的价我记下了。",
	},
	31: { # 里奥
		"您这么上心，得再算算。": "您这么喜欢？那我得想想。",
		"您看还要多久？我得走了。": "老师在门口招手了。",
		"慢慢看，价不变。": "您看吧，我默背一遍词。",
		"涨点价，我才舍得卖。": "买谱纸的钱也算上，成吗？",
		"算了，再让您一点。": "就收这么多吧，我得去排练。",
		"别再摸了，收不收？": "老师问，您收不收？",
		"别家也开了价。": "隔壁也跟老师报了价。",
	},
	35: { # 伊芙
		"您这么上心，得再算算。": "倒是我低估了这件东西。",
		"您看还要多久？我得走了。": "晚祷将近，还要多久？",
		"慢慢看，价不变。": "请慢慢看。仍是原价。",
		"涨点价，我才舍得卖。": "还差一块窗玻璃的钱。",
		"算了，再让您一点。": "赶在晚祷前，就少收些吧。",
		"别再摸了，收不收？": "请给我个准信吧。",
		"别家也开了价。": "已有一位善人出了价。",
	},
}


const VOICE_PACKS := {
	"aristocrat": {
		"您这么上心，得再算算。": "看来阁下颇有眼力，价钱得重新议过。",
		"您看还要多久？我得走了。": "我还有约在身，劳烦尽快定夺。",
		"慢慢看，价不变。": "请细看便是，仍是方才那个数。",
		"涨点价，我才舍得卖。": "这成色，再添些才配得上出手。",
		"算了，再让您一点。": "既是有缘，便让利一分与阁下。",
		"别再摸了，收不收？": "阁下可曾拿定主意？",
		"别家也开了价。": "城西那家行号也递过价帖。",
	},
	"scholar": {
		"您这么上心，得再算算。": "您看得这样仔细，莫非是我估低了？",
		"您看还要多久？我得走了。": "时辰不早了，请问还要多久？",
		"慢慢看，价不变。": "请仔细查验，价钱照旧。",
		"涨点价，我才舍得卖。": "若能再添些，我便安心让与您。",
		"算了，再让您一点。": "罢了，就照您方便，少收些吧。",
		"别再摸了，收不收？": "请轻些拿放。不知您意下如何？",
		"别家也开了价。": "来之前，另有铺子问过价。",
	},
	"officer": {
		"您这么上心，得再算算。": "行家一眼就看准了。这价得往上挪挪。",
		"您看还要多久？我得走了。": "我这儿不等人，痛快给个话。",
		"慢慢看，价不变。": "随便验，一口价，不虚标。",
		"涨点价，我才舍得卖。": "好东西不贱卖，再加点码。",
		"算了，再让您一点。": "行吧，看你爽快，让一步。",
		"别再摸了，收不收？": "验够了就定下来，收还是不收？",
		"别家也开了价。": "码头那边早有人盯着这箱货。",
	},
	"townsfolk": {
		"别再摸了，收不收？": "瞧得差不多了吧，您收不收？",
	},
}

const VOICE_ROLE := {
	11: "aristocrat", 12: "aristocrat", 19: "aristocrat", 24: "aristocrat", 28: "aristocrat", 32: "aristocrat",
	6: "scholar", 7: "scholar", 14: "scholar", 22: "scholar",
	1: "officer", 17: "officer", 26: "officer", 33: "officer",
}


const REQUEST_VOICE := {
	"child": ["请问这里有%s吗？", "\n我攒了 %s，现在就付！", "\n太好啦，就按 %s！"],
	"abbess": ["修院正寻一件%s。", "\n愿奉上 %s，不知可否割爱？", "\n多谢成全，谨付 %s。"],
	"aristocrat": ["听说阁下这里有件%s？", "\n我出 %s，现银结清。", "\n爽快，就按 %s 成交。"],
	"scholar": ["打听一下，您这儿有%s吗？", "\n我备了 %s，现结。", "\n承蒙让与，就按 %s 吧。"],
	"officer": ["我就缺一件%s。", "\n痛快点，%s 现结。", "\n好，%s，拿货交钱。"],
	"townsfolk": ["我想收一件%s。", "\n我出 %s，现结。", "\n就按 %s 成交吧。"],
}


static func request_lines(id: int) -> Array:
	var role: String = "townsfolk"
	if id in [3, 10, 16, 31]: role = "child"
	elif id == 35: role = "abbess"
	else: role = VOICE_ROLE.get(id, "townsfolk")
	return REQUEST_VOICE[role]


static func seller_line(id: int, cue: String) -> String:
	if SELLER_LINES.has(id):
		return SELLER_LINES[id].get(cue, cue)
	var pack: Dictionary = VOICE_PACKS.get(VOICE_ROLE.get(id, "townsfolk"), {})
	return pack.get(cue, cue)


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


static func origin(face: int, fallback: int) -> int:
	match face:
		1,5,23: return 0 # 工头、铸铜工、铁匠
		4,8,11,15,19,24,32: return 1 # 街市和旧宅
		2,7,12,28: return 2 # 仪器、印信
		0,3,9,13,17,20,26,34: return 3 # 运输线
		6,18,25,35: return 4 # 医务室和修院
	return fallback


static func seller(day: int, _kind: int, number := 1) -> Dictionary:
	# Shuffle a deck once per save. Consecutive guests never repeat inside a day,
	# and truncated days still cycle through all 36 opening visitors.
	var order := _shuffle(range(VISITORS.size()),_rng("window portraits"))
	var first := maxi(0,day-2) * 11
	# The introductory porter already occupies the first place in his queue.
	if not FirstDay.stage().is_empty() and day==int(GameState.guide_state.story.get("porter_day",2)):
		var seat := first%order.size()
		var porter := order.find(5)
		order[porter]=order[seat]
		order[seat]=5
	return portrait(order[(first+maxi(0,number-1)) % order.size()])


static func bidders(day: int, number: int) -> Array:
	var rng := _rng("auction/%d/%d" % [day,number])
	var names := _shuffle(NAMES.duplicate(),rng)
	var seats := []
	for i in BUYER_TRADES.size():
		var trades: Array = BUYER_TRADES[i]
		seats.append({"name":names[i],"trade":trades[rng.randi_range(0,trades.size()-1)],"paddle":paddle(i)})
	return seats
