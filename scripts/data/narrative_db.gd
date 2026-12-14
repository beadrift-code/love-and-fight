class_name NarrativeDB
extends RefCounted
## 过场、住客对白、矿井见闻与终章。

## 八幕序幕：text 为字幕（可含舞台提示），voice 为配音台本，vo 为配音文件 id（assets/audio/vo/<id>.mp3|wav|ogg）
const PROLOGUE_STEPS: Array[Dictionary] = [
	{
		"speaker": "旁白", "color": "#c4a8ae", "portrait": "", "vo": "vo_prologue_01",
		"text": "三百年前，一颗苍白的天石砸穿了灰脊山谷。\n它没有熄灭——它沉在地底，跳动了整整三百年。",
		"voice": "三百年前，一颗苍白的天石，砸穿了灰脊山谷。它没有熄灭……它沉在地底，跳动了，整整三百年。"
	},
	{
		"speaker": "旁白", "color": "#c4a8ae", "portrait": "", "vo": "vo_prologue_02",
		"text": "矿脉像血管一样搏动，异族在黑暗里降生。\n而在矿渊最深处，有什么东西……正在醒来。",
		"voice": "矿脉像血管一样搏动，异族在黑暗里降生。而在矿渊的最深处……有什么东西，正在醒来。"
	},
	{
		"speaker": "旁白", "color": "#c4a8ae", "portrait": "", "vo": "vo_prologue_03",
		"text": "灰鸦家世代镇守这口深井。十年前，父亲提着黄铜矿灯下了井。\n人没有回来。只有那盏灯，被矿车送回了地面。",
		"voice": "灰鸦家，世代镇守这口深井。十年前，我父亲提着黄铜矿灯，下了井。人，没有回来。只有那盏灯，被矿车送回了地面。"
	},
	{
		"speaker": "旁白", "color": "#c4a8ae", "portrait": "", "vo": "vo_prologue_04",
		"text": "教会撤走驻军、封死商路，只留下一纸赎罪重税。\n月底交不出税银，灰鸦古堡将以「净化异端」之名付之一炬。",
		"voice": "教会撤走了驻军，封死了商路，只留下一纸赎罪重税。月底交不出税银，灰鸦古堡，将以净化异端之名，付之一炬。"
	},
	{
		"speaker": "巴林 · 老铁匠", "color": "#edc586", "portrait": "", "vo": "vo_prologue_05",
		"text": "（磕了磕烟斗）白袍子的话撂死了。你爹留下的旧镐和短剑，我都磨好了。\n要么连夜跑路……要么，下井。",
		"voice": "白袍子的话，撂死了。你爹留下的旧镐和短剑，我都给你磨好了。要么，连夜跑路……要么，下井。"
	},
	{
		"speaker": "领主", "color": "#8ce6eb", "portrait": "", "vo": "vo_prologue_06",
		"text": "（划亮火柴，点燃火把）跑？领主册上还挂着我的名字。\n这房子再破，也姓灰鸦。——井底下欠我家的，我亲手去讨。",
		"voice": "跑？领主册上，还挂着我的名字。这房子再破，也姓灰鸦。井底下欠我家的……我亲手，去讨回来。"
	},
	{
		"speaker": "旁白", "color": "#c4a8ae", "portrait": "", "vo": "vo_prologue_07",
		"text": "那一夜，灰鸦古堡亮起了十年来的第一盏灯。\n风雨里，那些同样无处可归的异类……正循着那道光，走来。",
		"voice": "那一夜，灰鸦古堡，亮起了十年来的第一盏灯。而在风雨里，那些同样无处可归的异类……正循着那道光，走来。"
	},
	{
		"speaker": "薇薇安 · 夜裔血族", "color": "#ff7a8a", "portrait": "res://assets/sprites/portraits/vivian_portraits.png", "vo": "vo_prologue_08",
		"text": "（门外敲了三下，斗篷还在滴水）\n开个门怎么这么慢啊……外面雨下得真大，灰鸦家的小领主，不请我进去避避雨吗？",
		"voice": "开个门怎么这么慢啊……外面雨下得真大，灰鸦家的小领主，不请我进去避避雨吗？"
	},
]

const GIRL_LINES: Dictionary = {
	"vivian": {
		"color": "#ff7a8a",
		"visit": "井底这身灰可算洗掉了。茶壶还是那把？替我倒半杯，手还有点发抖。",
		"visit_chat": "三年没回你这儿，楼梯第三阶怎么还响？……算了，总比井底下安生。让我歇两天。",
		"visit_offer": "楼上那间背光的屋子还空着吧？铺点暗红丝绒，先借我落个脚。酒杯我自己带，一对。",
		"daily": [
			"靴子脱门口。茶在壶里。哎，别拿那只杯子，缺了个口。",
			"领口扣好。最上头那颗。你低点头，我来。",
			"走路怎么没声儿？我刚才跟你的大衣说了半天话。",
			"谁把红帘子洗了？……白衬衣呢？快去捞！",
			"我说要半杯。你家这杯子，腰长得可真靠上。",
			"楼下在烤面包？奇怪，我都多少年没馋过这个了。",
		],
		"big_loot": "抱这么紧，谁跟你抢呀？先放下。你两只手都在抖。",
		"injured": "回来了？正好，替我端杯子。……手怎么这么凉？",
		"five_star": "正午了？我还以为天没亮。……这帘子挑得好。",
		"lv4_vow": "当初说好借一晚的。你要是还算房钱，往后就按一辈子算吧。",
		"talk_romantic": [
			"领口这圈？隔那么远你看得清？过来。",
			"有眼光。这件我挑了整整一个下午。",
			"今天倒会说话。来，跟镜子里那位也说一遍。",
		],
		"talk_tactics": [
			"古堡的酒窖里，别嫌桶旧。我们家最舍不得喝的那几桶，外头连漆都没剩。",
			"贵重的小件先收进安全箱。上回你站在箱子跟前发呆，急死我了。",
			"认得那间王座厅吗？小时候我在里头喊一声，走到门口还能听见。",
			"要带酒回来，瓶子跟石头分开放。别又让我闻着香味洗你的背包。",
		],
		"talk_idle": [
			"你坐着。我把这页看完。",
			"别晃杯子，听。雨停了。",
			"发什么愣？往里挪挪，给我也留点地方。",
			"茶凉了？换我的，还没动过。",
			"不许偷看。信还没写到你呢。",
			"你说，我听着。刚才说到那个欠你钱的了。",
		],
		"gift_normal": [
			"特意带给我的？那我可收下了。",
			"放我这儿吧。明天改了主意，我也不还。",
			"我都伸手了，你倒是松开呀。",
			"嘘，别说花了多少。我想先猜。",
			"好吧，今天的茶算我请。",
		],
		"gift_fav": "这圈蜡封，跟我家酒窖里的一模一样。去拿两个杯子来。",
		"settle": "门能从里头锁上吧？好。……我那只箱子挺重，劳驾搭把手。",
		"pact_select": "踩空了就踩我的影子。我可不想再去井口找人。",
		"date": [
			"哼了两句就走调，你可不许笑。站墙边干嘛？过来，陪我从头唱。",
			"一、二、三。你踩到我的裙子了。别松手，接着跳。",
			"蒙上眼睛猜哪杯贵。猜中了？再来，我刚才分明换过的。",
			"窗帘拉开一条缝就行。把晚霞落在墙上那一小块指给我看。",
		],
		"raid_deploy": "底下要是踩空，记得还有我的影子。",
		"close_daily": [
			"你昨晚少踩了一级台阶。嗯，第三阶。怎么，腿还疼？",
			"梳妆台右边那个抽屉，我腾出来了。你的东西老往我这儿跑。",
		],
		"after_loss": "热的。两只手捧着，这回别替我端了。",
		"after_haul": "瞧你胳膊上这圈印子。昨晚那包东西，抱着睡的？",
		"close_compliment": "慢着，刚才那句再说一遍。我这回保证不笑。",
		"date_memory": "小时候我躲到桌布底下，等着舞会散场。父亲总会弯腰问，小姐，最后一支肯赏脸吗？",
		"return_safe": "靴子留外头就行。钥匙在老地方。",
	},
	"arachne": {
		"color": "#cfa8f5",
		"visit": "灯拿低点。你门轴上缠的那团丝是我的，刚才有人动过门。",
		"visit_chat": "嘘。让我听一会儿。……真好，刚才打哈欠的就我一个。",
		"visit_offer": "我想要间安静的屋子，挂幅紫丝幔。衣裳有破的，搁窗边。",
		"daily": [
			"左袖又成流苏了。脱下来。手怎么还在里头？",
			"别动那团线，我数到八十七了。八十……啧。",
			"钩爪绳搁窗边了。换了股新线，摸得出来吗？",
			"睡了。谁来都说我不在。你也算。",
			"这颗扣子在地上滚了一早上。谁的？",
			"地上那一圈别扫。我正拿它量地毯呢。",
		],
		"big_loot": "放地上，慢点。听见没？背带里有一股线断了。",
		"injured": "站住，袖口翻过来。上回我补的那三针，一针都没崩。",
		"five_star": "好久没一回就穿过针了。这盏灯别挪啊。",
		"lv4_vow": "我剪过一次丝，才好不容易听见自己在想什么。现在我想，跟你把日子过下去。",
		"talk_romantic": [
			"你看得出我换了线？翻过来。背面更好看。",
			"喜欢这个颜色？留了一截，拿去。",
			"那我就照这个样子再做一件。手伸过来，给你量。",
		],
		"talk_tactics": [
			"暗穴里别光看脚底。抬头，那些圆鼓鼓的茧也在动。",
			"走暗穴贴着墙也没用。网拉在拐角上，先看清了再转弯。",
			"上回说的那个拐角，我给你画个样子。别拿走，墨还湿着。",
			"从井下回来，绳子摊开晾。上次一解开，里头长了朵蘑菇。",
		],
		"talk_idle": [
			"帮个忙，两只手撑开。就这么撑着。",
			"线头在你背后。转半圈。反了。",
			"嗯，你说。我闭着眼也听得见。",
			"我嘴里叼着针呢，你问点能点头的。",
			"别替我捡，那截线是给地上的小家伙留的。",
			"嗯？我在想，你这件衬衫到底还剩多少原来的布。",
		],
		"gift_normal": [
			"手上全是线。搁门边，等会儿我自己拆。",
			"先说好，裹东西那根绳也归我。",
			"拿近点。我没戴眼镜……好了，看清了，喜欢。",
			"等我把手擦干净再接。别急。",
		],
		"gift_fav": "真的有根丝在里头。过来，迎着光看，整根都没断。",
		"settle": "屋里漏不漏风，吊根丝就知道。你看，动都没动。",
		"pact_select": "绳子加长了。昨晚试过，够得着屋顶。",
		"date": [
			"这头你捏着，我往回编。松点，手指都白了。",
			"你先睡一会儿。到我打哈欠的时候，换你念。",
			"挑个花样。……这只乌鸦？行，嘴歪了也不许拆。",
			"你把线松开试试。瞧，两只袖子缝一块儿了。谁叫你老逗我。",
		],
		"raid_deploy": "钩爪绳拉两下。嗯，走吧。",
		"close_daily": [
			"你的脚步好认。快到我门前，总要轻两步。",
			"坐这边，背借我靠会儿。针收好了。",
		],
		"after_loss": "袖口补得太紧了吧。手伸进来，我给你放一针。",
		"after_haul": "包带给我。断的那股线找着了。",
		"close_compliment": "再往下夸，我可要拆了重织一遍给你看了。",
		"date_memory": "以前一闭眼，全是母巢的嗡嗡声。昨晚倒好，听你在门外解那个死结，听着听着睡着了。",
		"return_safe": "包给我挂起来。你去洗手。",
	},
	"luna": {
		"color": "#68f2e8",
		"visit": "水壶响了第三声啦！你听不见吗？让我进去，我会关火。",
		"visit_chat": "你家有好多小响声。地板吱一声，隔壁也吱一声。它们在说什么呀？",
		"visit_offer": "小药架能放床边吗？我一翻身，瓶子就滚得到处都是。",
		"daily": [
			"肩上那团发光的苔藓，能送给我吗？它跟了你一路呢。",
			"水壶烧开的时候会咕嘟咕嘟唱歌耶……人类家里有意思的小声音好多哦。",
			"你打个哈欠，我也想打。奇怪，我又不用吸气。",
			"刚才掉进来一滴雨。嘿，我比昨天大了一滴。",
			"手给我。你看，隔着我的手，指头还有五根！",
			"我把石头从小到大排好了。最小的那颗不见了，帮我找找？",
		],
		"big_loot": "我把手背在后面啦。能凑近一点点看吗？我怕碰化了。",
		"injured": "你回来得正好。水壶刚响第一声，我还没来得及害怕呢。",
		"five_star": "我在屋里蹦了三下。架子上的瓶子一只也没倒！",
		"lv4_vow": "昨晚我把身上的光全收起来了。你一进门还是叫了我的名字。你怎么认出我的呀？",
		"talk_romantic": [
			"咦，我的边边亮起来了。你再夸一句，我想看看能亮到哪儿。",
			"我也喜欢这个颜色！一半是窗外的天，一半是我。",
			"你刚才说的时候，我是不是也笑了？我想看！",
		],
		"talk_tactics": [
			"菌窟里圆滚滚的孢子虫会炸开，毒雾可呛人了。你带清毒剂了吗？",
			"我记得药瓶装在木柜里。开门的时候慢一点，瓶子碰在一起可响啦。",
			"你在井下喊过自己的名字吗？我试过。回来那声，比我还小。",
			"药瓶上写的字怕水。我帮你念，你拿着。",
		],
		"talk_idle": [
			"你听。楼上的人又把鞋踢掉了。等一等，还有一只。",
			"嘘，泡泡快破了。",
			"这儿晒得到太阳。分你一半。",
			"等一等，我有一小块还在椅子底下。",
			"如果我把眼睛闭上，你还能看见对面的窗户吗？",
			"刚刚那声是你的肚子，还是我的？",
			"我在等那滴水往下滑。你看，它拐弯了！",
		],
		"gift_normal": [
			"给我的呀？我去给它腾个地方！",
			"我先记一下。今天、你的名字、还有这个。",
			"我接住了！没从底下漏出去吧？",
			"先不拆。猜三次才拆。",
			"我拿去给窗台上的方方看。你也来！",
		],
		"gift_fav": "先生桌上也有一个。写字的时候纸老往下滑，他就拿这个压着。",
		"settle": "这间是我的？那我把名字写在门上。写歪了也认得吧？",
		"pact_select": "安全箱里又多了一列。看，是我往旁边挤了挤。",
		"date": [
			"你写半个字，我补一半。咦，咱俩想的怎么不一样？",
			"我吹个泡泡，你从那边看。里面的我也是倒着的吗？",
			"咱们给这些石头起名字吧。圆的这颗，叫它方方好不好？",
			"我会学雨声了。你敲两下窗台，我就从小雨开始。",
		],
		"raid_deploy": "我把安全箱撑大了一点。多出来的地方，你想放什么？",
		"close_daily": [
			"我知道你还没睡着。你睡着以后，鼻子会吹一个很短的哨。",
			"今天想亮一点，还是暗一点？你闭着眼睛说停。",
		],
		"after_loss": "水壶一响你就醒了。后来我把它搬去隔壁了。",
		"after_haul": "你昨天让我看的那件宝贝，我能画下来吗？",
		"close_compliment": "刚才那句，我能写在杯子底下吗？喝到最后一口就看得见。",
		"date_memory": "有一天我可能连你都忘了。到时候你大声叫我名字，好不好？多叫几次。",
		"return_safe": "听脚步我就猜是你！",
	},
	"ignis": {
		"color": "#ff9e68",
		"visit": "小领主，烟囱怎么光冒黑烟？让一让，我给你把火拨旺。",
		"visit_chat": "这炉子谁砌的？手艺真好。往里一坐，连尾巴尖都暖得着。",
		"visit_offer": "楼上给我留个暖和的屋子吧。往后你下井我管火——咱俩就算搭档了。",
		"daily": [
			"昨晚烤糊了一张凳子。你要是看见一张上头蒙了布的，别坐。",
			"你去问问巴林，炭钱能不能退。他那炉火我一口气就能吹旺。",
			"这屋子怎么连柱子都是木头？我打个喷嚏还得捂着嘴。等有钱了，换黑曜石！",
			"三十七，三十八……搭档，手挪挪。你压着那枚也算。",
			"够买两斤肉了！啊，欠的炭钱。那就一斤。",
			"谁说龙不怕烫？舌头也没长鳞啊。",
		],
		"big_loot": "快倒出来，搭档！我就爱听这一声。",
		"injured": "回来就好。往炉边挪挪，今天这把火，够咱俩烤一宿。",
		"five_star": "我在地板上打了个滚。尾巴没碰着墙！",
		"lv4_vow": "手摊开。烫吧？逆鳞，给你了。……我有点儿舍不得。你可收好。",
		"talk_romantic": [
			"那当然！我挑东西一向……等等，角上冒烟了没？",
			"看上哪件了？先说好，我挑中的可贵。",
			"你再说一遍，慢点。我记在账本空白那页。",
		],
		"talk_tactics": [
			"裂谷里那些红矿，你见过吧？在底下看着还小，真背起来可够沉的。",
			"包满了，铜牙那儿还有条索道。算上运费也值，就先把东西送回来。",
			"矿装满了就回来。我还没见过长了腿自己跑掉的矿。",
			"往裂谷去？替我瞧瞧，底下那片红，跟我这片鳞哪个亮？",
			"运费也算进去啊，搭档。上回咱俩白高兴了一晚上。",
		],
		"talk_idle": [
			"猜我手里几枚铜子儿。猜中归你。",
			"让让，我尾巴麻了。",
			"今天咱俩都歇会儿。账本合上。",
			"坐我左边，右边这只角今天老挂你袖子。",
			"闻见没？……糟了，我的面包！",
			"我闭一会儿眼。钱数到哪儿了你替我记着。",
		],
		"gift_normal": [
			"送我？等会儿，我腾只手。",
			"哈哈，白捡一笔！这可得记在好日子那页。",
			"我才没猜错。刚才那是头一猜。",
			"搭档，这笔怎么记？算了，今天不记账。",
		],
		"gift_fav": "血晶！你闻闻。我们那儿一下雨，满山都是这股味。",
		"settle": "先说好啊，床归我，床底下也归我。总得有个地方藏钱。",
		"pact_select": "挖不动了就叫我。大声点，底下回音好听！",
		"date": [
			"掰手腕，三局两胜。尾巴不算手，当然能用！",
			"你撒盐，我管火。焦的那面归我。",
			"咱俩各写一样想买的东西，折起来。三、二、一，开！",
			"炉子边给你留了块地儿。靠过来点，角我往那边偏。",
		],
		"raid_deploy": "搭档，这一趟挖多少？先说个数，回来对账！",
		"close_daily": [
			"床底下给你腾了半边。放吧，我不偷看。……怎么没听见钱响？",
			"账上这笔叫杂费。别细看，给你过生日用的。",
		],
		"after_loss": "昨晚火没灭。我也没睡。你要是再问，我可就说睡了。",
		"after_haul": "昨晚的账，算了三遍都一样多。你也数数，过过瘾。",
		"close_compliment": "你可是我挑的。夸我眼光好，也算夸你自己吧？",
		"date_memory": "以前数完钱，还得分。后来数完了，半天不知道该干嘛。……搭档，这枚咱俩一人一半。",
		"return_safe": "留了半锅汤。锅把烫，拿布垫着。",
	},
	"celine": {
		"color": "#a8d4ff",
		"visit": "我在井口数了三遍，山谷里多了一盏灯。原来是你回来了。",
		"visit_chat": "五十年没淋过雨了。让我在檐下再站一会儿，好吗？",
		"visit_offer": "能给我留一间放得下星图桌的屋子吗？这样，你在井下也能认得回家的路。",
		"daily": [
			"雾起来了。出门多带两卷绷带吧。祷告就免了，我试过。",
			"昨晚你在灯下算账，算到面包都硬了。今天先吃吧。",
			"走廊尽头那扇窗又开了。风一吹，挂在那儿的钥匙就响。",
			"鸽子又来讨面包了。我明明说过，昨天是最后一次。",
			"钟楼慢了两分钟。先别调，井口还有人往这边跑。",
			"今天看见一个人，在井口把两只靴子的泥都刮干净了。准是要去见谁。",
		],
		"big_loot": "先坐下。往常进门要喊我一声，今天连这口气都没匀出来。",
		"injured": "数到最后一盏灯的时候，我听见你上楼了。今晚可以早些熄灯。",
		"five_star": "昨晚看书看到睡着。醒来，书还摊在膝上。五十年了，头一回。",
		"lv4_vow": "我想在这儿多留几年。……这话得年年跟你说一遍，才放心。",
		"talk_romantic": [
			"这身衣裳，头一次有人夸。以前大家穿得都一样。",
			"谢谢。左边那枚扣子……是不是缝歪了？",
			"那我明天还穿这件。",
		],
		"talk_tactics": [
			"竖井开闸，响声传得很远。先看看周围，别让它们堵了退路。",
			"矿图上记着出口。别等瘴气漫上来才展开看，手抖的时候，字也跟着抖。",
			"那盏灯若是晃得厉害，就停一停。等自己的手稳下来。",
			"从前我们在井口等人，先听见的总是脚步，过一会儿才看得见灯。",
		],
		"talk_idle": [
			"慢点走，楼梯第三阶有点松。",
			"坐吧。今天我也没什么话，正好。",
			"听见钟声了吗？还差最后一下。",
			"书签呢？劳驾，抬一下手肘。",
			"方才那句，容我想想怎么接。",
			"我正好想听听，今天楼下都来了些什么人。",
		],
		"gift_normal": [
			"谢谢。让我自己拿一会儿吧。",
			"我记下今天的日子了。免得往后只记得是谁送的。",
			"我可以现在就打开吗？",
			"谢谢。包得这样仔细，倒有点舍不得拆。",
		],
		"gift_fav": "旧礼拜堂那只杯子。缺口在这儿。那天水不够，每人只能抿一口。",
		"settle": "门上能写我的名字吗？只写赛琳就好。",
		"pact_select": "井下若看见墙那边有一点光，就停一停，仔细找找。",
		"date": [
			"我指一颗星，你猜它的名字。猜不着也好，我们另取一个。",
			"借我一只手。这支舞，我只记得开头四步。",
			"这本书，我们一人念一页。唱的地方就一起吧。",
			"要是明晚也这么晴，咱们把椅子搬到外头去。",
		],
		"raid_deploy": "我在井口等你。回来的路，记得抬头看。",
		"close_daily": [
			"你睡着了，我就擅自把书翻了一页。结果没忍住，读完了。",
			"你坐近些。我总忘了自己的手凉，碰着你就想缩回来。",
		],
		"after_loss": "醒了？方才有人来敲门。我说领主还睡着，请明天再来。",
		"after_haul": "门槛底下还有一枚铜子儿。收好，免得你把账又算一遍。",
		"close_compliment": "出门前我还在想，你会不会留意。",
		"date_memory": "铁匠铺对面那家面包房，你去过吗？老板的爷爷，是当年从三号井里出来的。",
		"return_safe": "欢迎回来。门口那把椅子空着。",
	},
}

const MERCHANT_LINES: Dictionary = {
	"smith": {
		"name": "巴林",
		"open": "巴林：「又用胸口接的？你爹也这德行。脱下来，我瞅瞅。」",
		"open_lv3": "巴林：「墙角那块黑布，掀开瞧瞧。别人来可别多嘴。」",
		"repair": "巴林：「妥了。试着走两步，还硌不硌？」",
		"insure": "巴林：「保单我收着。真落在井下了，我找人给你捞。」",
		"sell": "巴林：「钱数数。刚才有人跟我说话，我怕少给你一枚。」",
		"buy": "巴林：「收好。门口那桶水别碰，烫的。」",
	},
	"furniture": {
		"name": "薇尔莉特",
		"open": "薇尔莉特：「靴底在毯子上蹭两下。对，旧的那块。您府上这回缺什么？」",
		"open_lv3": "薇尔莉特：「里头请。那几件好东西我连价签都没挂，等您先挑。」",
		"sell": "薇尔莉特：「钱和收据都在这儿。下回若是成套的，可别拆着卖呀。」",
		"buy": "薇尔莉特：「抬进屋时把门开足些。上回磕掉那点漆，我可还记得。」",
		"expand": "薇尔莉特：「楼上我这就叫人去收拾。得多配几把钥匙了。」",
	},
	"alchemy": {
		"name": "鸦羽",
		"open": "鸦羽：「要什么自己指。绷带、夹板、清毒剂，右手边。纹章？来路免问。」",
		"open_lv3": "鸦羽：「底格也开了。看归看，别拔瓶塞。」",
		"sell": "鸦羽：「钱在秤边。有新鲜的菌子，下次先送到我这里。」",
		"buy": "鸦羽：「拿好。别和吃的搁一处。」",
		"buy_red": "鸦羽：「这枚纹章沾过三位审判官的血。要是能活着爬出来，别急着洗，留点血痂给我。」",
	},
}

const GOBLIN_CAMP_LINES: Dictionary = {
	"approach": "老板，货挂这头，庄园那头收。您还往下走？那捎点绷带吧。",
	"courier_ok": "铜牙：「走喽！您两手一空，庄园仓库又得挪地方了。」",
	"supply_ok": "铜牙：「绷带，开锁器，都齐了。那块干净纱布？嘘，没上账。」",
	"no_gold": "铜牙：「老板，您再掏掏？就差那几个子儿，我也好给您发车呀。」",
}

const BOSS_LINES: Dictionary = {
	"mini_spider_queen": {
		"name": "织影蛛后",
		"color": "#cfa8f5",
		"partner_id": "arachne",
		"encounter": "咔哒，咔哒。外头亮，别往外爬。都到茧里来。",
		"partner_whisper": "它在数。还跟从前一样，数到我就停了。",
		"phase2": "灭了那盏灯！还有一只在外头！",
		"death": "阿拉克涅，织完这匹布就睡吧。",
	},
	"mini_fungal_colossus": {
		"name": "腐菌巨像",
		"color": "#6ee08a",
		"partner_id": "luna",
		"encounter": "……好冷。往土里来。土里暖和……",
		"partner_whisper": "它好痛苦……等孢子落完，壳里的菌核就会露出来。",
		"phase2": "壳开了。听见了……整座矿在喘气。",
		"phase2_break": "菌丝断了……风灌进来了……",
		"death": "……跑吧，露娜……往有灯的地方跑……",
	},
	"mini_crimson_duke": {
		"name": "猩红大公爵",
		"color": "#ff5c6c",
		"partner_id": "vivian",
		"encounter": "一脚泥。灰鸦家如今就这点礼数？",
		"partner_whisper": "他连我的血味都认不出了。小时候我躲在哪间屋，他都找得到。",
		"phase2": "失礼了，灰鸦家的。这一曲跳完，我竟然出汗了。",
		"death": "薇薇安的香水。替我带句话。叫她别回来。",
	},
	"boss_warden": {
		"name": "深渊守坛骑士",
		"color": "#fae078",
		"partner_id": "ignis",
		"encounter": "站住。前面是旧月封渊坛。不管你是灰鸦家还是教会的狗——往前一步，死。",
		"partner_whisper": "搭档，我认得这声音。我们家那座巢塌下来之前，他也在点名。",
		"phase2": "骑士团，报数。……还有人吗？举盾。",
		"phase2_break": "盾碎了。小子，脚下倒是站得稳。",
		"phase3": "三百年了。你也听听，这石头底下的雷。",
		"death": "……甲太重了，总算能坐会儿……灰鸦家的小子，上面天亮了吗？",
	},
}

const BIOME_ENTER_LINES: Dictionary = {
	"mine": "【废弃矿坑】枕木烂透了。脚下偶尔还有一截铁轨，顺着它能走一段。",
	"spider_den": "【蛛丝暗穴】头顶挂满丝茧，脚步放轻，别踩进毒网。",
	"fungal": "【幽光菌窟】闻着发甜，嗓子却开始发痒了。当心会炸开的孢子虫。",
	"catacombs": "【哥特古堡遗迹】往日的王座厅沉到了井下。脚步声在石柱间来回响，留神刺客。",
	"crimson_abyss": "【血晶黑曜裂谷】每隔几息，靴底就跟着石头一震。往前走，先掂量掂量身上的甲。",
}

const LORE_NOTES: Array[Dictionary] = [
	{"id": "note_miner_14", "title": "折成方块的烟纸", "biome": "mine", "text": "礼拜四。烟丝全潮了。井下明明没风，火苗却一直往黑洞里扯，像下面有张嘴在吸气。明天领完工钱老子就不干了。"},
	{"id": "note_celine_prayer", "title": "夹在祈祷书里的纸条", "biome": "mine", "text": "主教拉来两车生铁，要在天黑前焊死三号竖井。里面还有二十三个活人呢。修女袍搁椅背上了。救人算异端，那我不当了。"},
	{"id": "note_arachne_silk", "title": "沾紫晶粉的碎布", "biome": "spider_den", "text": "母巢又吞了两只迷路的幼蛛，八只眼红得发黑。今晚就剪断精神丝，往地表爬。"},
	{"id": "note_luna_log74", "title": "焦黑实验笔记·74页", "biome": "fungal", "text": "74号学会叫我「先生」了，还往我兜里塞了块带泥的秘银。前面的记录我都烧了。露娜，明早若没人烧热水，顺着火光往上走。"},
	{"id": "note_duke_butler", "title": "撕半的管家备忘录", "biome": "catacombs", "text": "大公爵喝光了最后三瓶未净化的血晶。我把薇薇安小姐推进通风井，替她扣上井盖。她只来得及抓走半瓶老酒。"},
	{"id": "note_church_order", "title": "火漆密信残片", "biome": "catacombs", "text": "灰鸦领主已越过旧井封条。严守井口。若携《暗月之心》返回，以私通异端论，当场处决。古堡充公。"},
	{"id": "note_father_1", "title": "父亲手记·其一", "biome": "mine", "text": "翻遍地窖才看懂《暗月封渊契》。哪来的发财矿权。灰鸦家世世代代，拿自家的血脉当塞子，堵着旧月那道裂口。"},
	{"id": "note_father_2", "title": "父亲手记·其二", "biome": "catacombs", "text": "守坛骑士跟那身甲长在一块儿了。我问，算上我儿子呢？他说，灰鸦家再添几代也按不住。得找地底的老族帮忙。"},
	{"id": "note_father_3", "title": "父亲手记·末页", "biome": "crimson_abyss", "text": "灯油干了。瘴气漫到腰了。小子，教会的话一个字别信。上去要是碰见没家可回的异类，搭个伙吧。屋里人多，冬天没那么冷。"},
	{"id": "note_goblin_ledger", "title": "铜牙的油污账本", "biome": "any", "text": "周二，灰鸦小子托我捎回一幅破画，运费一金八银。腿都折了还讨价还价。下次那包六银五铜的补给里，多塞卷干净纱布。"},
]

const ENDINGS: Dictionary = {
	"normal": {
		"title": "结局 A · 灰鸦重燃",
		"steps": [
			{"speaker": "终幕", "color": "#edc586", "portrait": "", "text": "守坛骑士倒下那天，裂谷底的闷雷停了。\n你把装满金银的铁箱摔在税官脚边，当众撕碎了压了十年的赎罪催缴令。"},
			{"speaker": "领主", "color": "#8ce6eb", "portrait": "", "text": "听，井底又响了。火把递我。\n这趟挣的，咱们自己留。"},
		]
	},
	"vow": {
		"title": "结局 B · 永夜誓约",
		"steps": [
			{"speaker": "终幕", "color": "#ff7a8a", "portrait": "", "text": "王都送来的请帖还搁在门外。\n你沿着修好的楼梯上楼，在一扇熟悉的门前停下。"},
			{"speaker": "领主", "color": "#8ce6eb", "portrait": "", "text": "天还要冷下去，教会也迟早会来找麻烦。\n明天再说。今晚把靴子脱在门口，不下井了。"},
		]
	},
	"true": {
		"title": "真结局 · 暗月庇护所",
		"steps": [
			{"speaker": "终幕", "color": "#68f2e8", "portrait": "", "text": "你把《暗月之心》放上圣座。地底那颗跳了三百年的心，静了片刻。\n那一夜，瘴气没有越过庄园的门槛。五间房的灯第一次一同亮到天明。"},
			{"speaker": "终幕", "color": "#edc586", "portrait": "", "text": "「上面天亮了吗？」你想起守坛骑士最后那句话。晨光正一点点照进山谷。\n门外响起轻轻的叩门声。这回，你立刻开了门。"},
		]
	},
}


const GIFT_LINES: Dictionary = {
	"find_goblet_marker": "这片铜叶挂在你杯子上。省得有人又说，拿错了才喝我的酒。",
	"find_frost_decanter": "瞧，壶底的葡萄根结霜了。去把窗关上，酒再放一会儿。",
	"relic_painting": "别翻到背面去。……原来你也看见那行字了。那时候屋子确实冷。",
	"find_altar_linen": "小船上，每回来一个人就添一针白线？针给我。今天添一针。",
	"find_suture_bobbin": "这道切口留得好，拽多紧也不会散。你那截老开线的袖口，总算有救了。",
	"find_ceramic_inhaler": "往壶里呵口气，蓝釉上就有扇小门。你低下头来，我指给你看。",
	"find_clinic_microscope": "先别擦！我记得这朵花。先生问我从镜子里看见了什么，我说，黄的。",
	"find_ore_streakplate": "金的，红的，灰的。搭档，咱们打个赌，我闭着眼也认得出老家的矿。",
	"find_rail_regulator": "这么小的两颗铁球，就能拽住一整笼人？好家伙，得给做它的人敬一杯。",
	"find_map_dividers": "他们用它量铁轨。我想量量，从最后一盏灯到井口，还差多少步。",
	"find_moon_phase_tiles": "你扶住这两块。我记得水先从哪儿流出来。那会儿听见水声，大家就肯再等一等。"
}

const BOND_LINES: Dictionary = {
	"vivian": ["你敲门的声音，我已经认得了。","酒窖那把小钥匙，替我收好。想喝就自己去拿。"],
	"arachne": ["别动，量量你的袖长。","我睡着的时候，门口那根丝就交给你了。"],
	"luna": ["你看，杯子上画了你的名字。","下次听见水壶响，咱们都不用急，等它唱完吧。"],
	"ignis": ["给你留了个凳子，坐！","我的账本也借你看。最后那页写的是咱俩的打算。"],
	"celine": ["今夜的第一盏灯，归你来点。","我记得每个回家的人。你的脚步声，隔着雨也听得清。"]
}

const NOTE_RESPONSES: Dictionary = {
	"vivian": ["note_duke_butler","原来那晚，是他替我把井盖关上的。给我一会儿，好吗？"],
	"arachne": ["note_arachne_silk","看见布边那个结了吗？剪断它的时候，我头一次听见自己的心跳。"],
	"luna": ["note_luna_log74","先生的字！我还以为，他只记得七十四这个数呢。"],
	"ignis": ["note_father_3","老爷子算得明白。冬天挤一屋，光柴钱就能省一半。"],
	"celine": ["note_celine_prayer","二十三个。我每数过一个，就把灯往井口挪一点。"]
}

const VOW_LINES: Dictionary = {
	"vivian": "你敲了一下，门就开了。薇薇安端着两只杯子说「瞧，开个门能有多难？」",
	"arachne": "阿拉克涅剪掉门框上那根报信的丝。「往后听脚步就够了。你的，我认得。」",
	"luna": "手刚抬起来，露娜就在门里叫了你的名字。\n你没应，想再听一遍。她果然又叫了一声。",
	"ignis": "炉边两把椅子挨着。伊格妮丝把账本推到你面前，翻到新的一页。\n「搭档，往后这笔钱，咱们怎么花？」",
	"celine": "赛琳提着灯陪你走完最后三级台阶。到了门口，你接过灯，吹灭了。\n她空着的那只手牵住了你。"
}


static func gift_line(gid: String, item_id: String, favorite: bool) -> String:
	if favorite:
		if GIFT_LINES.has(item_id): return GIFT_LINES[item_id]
		if ItemDB.get_girl(gid).get("fav_gift", "") == item_id: return get_girl_line(gid, "gift_fav")
	return get_girl_line(gid, "gift_normal")


static func ending_steps(key: String, partner: String) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	steps.assign(ENDINGS[key].steps.duplicate(true))
	if key == "vow" and VOW_LINES.has(partner):
		steps[1].speaker = "终幕"
		steps[1].text = VOW_LINES[partner]
	return steps


static func affection_progress(gid: String) -> String:
	var tier := GameState.get_affection_tier(gid)
	var progress := str(GameState.get_affection(gid))
	if tier < GameState.BOND_THRESHOLDS.size():
		progress += "/%d" % GameState.BOND_THRESHOLDS[tier]
	return progress


# Consume a line only on a completed interaction. Opening a tab or translating a
# label must never advance a conversation. Older saves start with an empty history.
static func next_action_line(gid: String, key: String) -> String:
	var resident: Dictionary = GameState.girls_state[gid]
	var lines: Array = GIRL_LINES[gid][key]
	var tier := GameState.get_affection_tier(gid)
	if key == "date" and tier >= 1 and not resident.get("shared_memory", false):
		resident.shared_memory = true
		return GIRL_LINES[gid].date_memory
	if not resident.get("line_visits") is Dictionary:
		resident.line_visits = {}
	var history: Dictionary = resident.line_visits
	var cursor := maxi(0, int(history.get(key, 0)))
	if key == "talk_romantic" and tier >= 2:
		# On the first compliment after a promotion, let her answer in the new voice.
		if cursor > 0 and not resident.get("heard_close_compliment", false):
			cursor = lines.size()
		resident.heard_close_compliment = true
		lines = lines + [GIRL_LINES[gid].close_compliment]
	history[key] = cursor + 1
	return lines[cursor % lines.size()]


static func get_girl_line(gid: String, key: String) -> String:
	var d: Dictionary = GIRL_LINES.get(gid, GIRL_LINES["vivian"])
	var val: Variant = d.get(key, "")
	if val is Array:
		var arr: Array = val
		var index := GameState.day + GIRL_LINES.keys().find(gid)
		if key == "daily" and GameState.get_affection_tier(gid) >= 2:
			# Start the longer rotation on a new line. Reopening today keeps it stable.
			var resident: Dictionary = GameState.girls_state[gid]
			if not resident.has("close_daily_start"):
				resident.close_daily_start = GameState.day
			index = arr.size() + GameState.day - int(resident.close_daily_start)
			arr = arr + d.close_daily
		if arr.is_empty(): return ""
		return str(arr[posmod(index, arr.size())])
	return str(val)


static func get_girl_color(gid: String) -> String:
	return str((GIRL_LINES.get(gid, {}) as Dictionary).get("color", "#edc586"))


static func get_merchant_line(shop_kind: String, key: String) -> String:
	var d: Dictionary = MERCHANT_LINES.get(shop_kind, MERCHANT_LINES["smith"])
	return str(d.get(key, d.get("open", "")))


static func get_boss_data(boss_kind: String) -> Dictionary:
	return BOSS_LINES.get(boss_kind, {})


static func pick_undiscovered_lore(biome: String) -> Dictionary:
	var fallback: Dictionary = {}
	for note in LORE_NOTES:
		var nid: String = str(note["id"])
		if GameState.discovered_lore.has(nid):
			continue
		if str(note["biome"]) == biome or str(note["biome"]) == "any":
			return note
		if fallback.is_empty():
			fallback = note
	return fallback
