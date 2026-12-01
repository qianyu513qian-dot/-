class_name AppraisalManual
extends RefCounted
## 《渡灯镇公会鉴定全鉴》：鉴定百科全书。
## 分类总论人人可读；品目词条随验收补录；珍品补录页随对应物产见闻核实解锁。
## 品目名与轶闻文案均可改。

const BOOK_TITLE := "渡灯镇公会鉴定全鉴"

## 分类总论（人人可读）：给出门类级的工具禁忌与要诀
const CATEGORIES := [
	{ "id": "cat_herb", "cat": "草木", "title": "草木类总论（药草、野果、花束）",
		"body": "草木类[color=#c97a63]最忌火[/color]——火一燎，叶脉绒毛尽卷，气味也毁了，价值折半。\n验此类物：先掂分量——干得透、扎得紧的为佳；再以放大镜看叶脉绒毛——真货叶脉错落、绒毛自然；假货叶脉对称得可疑。闻味只是辅助，草木本就味淡。" },
	{ "id": "cat_beast", "cat": "兽物", "title": "兽物类总论（牙、尾、皮、巨角）",
		"body": "兽物经得起火。[color=#e0b354]先上秤[/color]——真兽牙压手；再火烤：真骨只出焦骨气，假货漆皮遇热起泡，一烧便知；末了放大镜看纹理——真纹错落如山水，假纹均匀如梳。" },
	{ "id": "cat_mineral", "cat": "矿物", "title": "矿物类总论（矿石、煤、晶石）",
		"body": "矿物火烧无碍，反是验色良方：真矿遇火不变色，假货颜料遇热起泡褪色。掂量看压手程度，放大镜看内部气泡——有气泡的多半是人造。" },
	{ "id": "cat_letter", "cat": "文书", "title": "文书类总论（信件、账册、魔法书）",
		"body": "文书[color=#c97a63]万万不可近火[/color]——一燎便是毁证，墨迹无从查验！验文书只有放大镜一途：真迹墨色浓淡不一、纸纹自然；伪迹墨色均一、纸纹规整得可疑。" },
	{ "id": "cat_goods", "cat": "器物", "title": "器物类总论（谢礼、护符、圣水壶）",
		"body": "器物看做工与印记。贵族与商队的谢礼多有专属徽记；圣物看戳记与水声。器物类一般:[color=#e0b354]先掂后照[/color]——掂分量，放大镜查徽记细节。" },
	{ "id": "cat_misc", "cat": "杂物", "title": "杂物类总论（赃物袋等）",
		"body": "杂物最考验眼力——袋中物未必是袋上写的。逐件取出、逐件过手，勿凭袋子的成色断定内容。" },
]

## 品目词条：每种战利品的专门页。lore 为关联见闻（核实后手册自动补录轶闻段）。
const ENTRIES := [
	{
		"name": "哥布林的耳朵", "cat": "兽物", "rarity": "常见",
		"form": "干瘪的哥布林左耳，切口参差。",
		"weight": "约 1-2 斤，轻而带脆骨",
		"smell": "腥膻刺鼻，久放更甚",
		"work": "耳廓软骨应有分节，耳道口带细毛",
		"fake": "市面假货多用驴耳染色冒充——驴耳更大、无耳道细毛；也有蜡制耳，遇热即软",
		"tools": "宜火烤与放大镜；上秤参考即可",
		"value_note": "公会按只收，约 6 G",
		"lore_id": "place_goblin_camp",
		"lore_note": "东侧林缘哥布林营地的猎凭。耳朵收得越多，说明营地越大……",
	},
	{
		"name": "生锈的短刀", "cat": "器物", "rarity": "常见",
		"form": "半掌长的铁短刀，锈迹斑驳。",
		"weight": "约 4-5 斤，坠手",
		"smell": "铁锈味，偶带血腥",
		"work": "刀格、刀茎、刃口层次分明；哥布林锻造血统差，刃口有锻痕",
		"fake": "假货常以木刀包铁皮——掂着轻，敲之声闷；也有把好刀故意做旧的，看锈是否入骨",
		"tools": "宜放大镜与上秤；火烤可验锈皮下的锻痕",
		"value_note": "约 8 G；若锈下是好铁，可值 15 G",
		"lore_id": "place_goblin_camp",
		"lore_note": "哥布林惯用的短刀。有铁匠说，哥布林的锻造血统其实不差，只是无人肯教他们淬火……",
	},
	{
		"name": "鼠王的尾巴", "cat": "兽物", "rarity": "少见",
		"form": "粗大的褐鼠尾，节上有环纹，尾尖无毛。",
		"weight": "约 2-3 斤（整条连根）",
		"smell": "潮湿地窖的霉味",
		"work": "真鼠尾环纹随体节排列，尾根有骨节；假货常用牛尾接鼠皮——环纹间距对不上",
		"fake": "牛尾冒充是老把戏：牛尾粗而无环纹，毛色也不同",
		"tools": "宜放大镜看环纹与骨节；上秤辅助",
		"value_note": "褐石地道只认鼠王尾，约 7 G",
		"lore_id": "place_rat_tunnels",
		"lore_note": "褐石地道深处鼠群的头领。鼠王现身的通道，鼠群就不会再走第二遍……",
	},
	{
		"name": "月光草", "cat": "草木", "rarity": "珍稀",
		"form": "细茎三叶，叶背有银色纹路，月下最明显。",
		"weight": "轻而有凉意，约半斤",
		"smell": "月下有淡淡清香，似薄荷又似雪",
		"work": "叶背银纹错落、根部带湿土的才是洼地正货",
		"fake": "市面假货以普通苜蓿染银粉冒充——银粉遇手即落；火一燎银纹尽失",
		"tools": "[color=#c97a63]切记忌火[/color]；宜放大镜看叶背银纹与暗处比看",
		"value_note": "上品可卖 15-20 G",
		"lore_id": "relic_moon_grass",
		"lore_note": "月光洼地的月圆之夜才有的一味药草。药铺掌柜说，月光草入药，治的是「心里发暗」的病……",
	},
	{
		"name": "野花束", "cat": "草木", "rarity": "常见",
		"form": "几束野花扎成的花束，花色杂。",
		"weight": "极轻",
		"smell": "花香清淡",
		"work": "扎束的手法能看出采花人用不用心",
		"fake": "无人伪造花束；但花里混毒草是老把戏——看花瓣颜色是否过于鲜艳",
		"tools": "放大镜看花瓣即可；无需上秤，[color=#c97a63]忌火[/color]",
		"value_note": "值不了几个钱，胜在心意",
		"lore_id": "place_moon_hollow",
		"lore_note": "渡灯镇的孩子常在洼地边缘采野花。老人们说，月光洼地的花夜里会发光——但谁也没真的见过……",
	},
	{
		"name": "信使的谢礼", "cat": "器物", "rarity": "常见",
		"form": "驿路信使亲笔的感谢信，附一小袋路费。",
		"weight": "轻",
		"smell": "墨香与皮革味",
		"work": "信使的火漆印应为驿路的青鸟戳——印迹清晰、按压有力才是正身",
		"fake": "伪造信使信是重罪；看火漆印的青鸟第三根尾羽——驿路的戳记尾羽是断的",
		"tools": "放大镜看火漆印即可；文书类[color=#c97a63]忌火[/color]",
		"value_note": "路费约 8 G，情面无价",
		"lore_id": "person_courier",
		"lore_note": "北向驿路的加急信使。风雨无阻，据说他送过一封救了半个镇子的信……",
	},
	{
		"name": "狼皮", "cat": "兽物", "rarity": "常见",
		"form": "整张森林狼皮，毛色灰青。",
		"weight": "约 8-10 斤，连头连尾",
		"smell": "腥膻，带山林雨气",
		"work": "剥皮完整、枪眼在躯干而非皮面花纹处才是好活",
		"fake": "狗皮染色冒充狼皮——狗毛卷曲、狼毛直挺；弹一下毛屑走向不同",
		"tools": "宜放大镜看毛根与枪眼；上秤辅助",
		"value_note": "约 12 G",
		"lore_id": "place_wolf_path",
		"lore_note": "深林狼径的狼。狼径的狼不咬镇上的人——它们只盯着商路上的货物……",
	},
	{
		"name": "狼牙", "cat": "兽物", "rarity": "常见",
		"form": "弯月形狼牙，牙尖有磨损裂口。",
		"weight": "单颗约 2-3 斤（连牙床）",
		"smell": "牙床带血腥",
		"work": "真狼牙根部有牙床骨节，牙面有纵向裂纹",
		"fake": "假狼牙多为兽骨磨制——骨面光滑无裂纹；也有树脂铸的，火烤即软",
		"tools": "宜火烤与放大镜；上秤辅助",
		"value_note": "约 9 G",
		"lore_id": "place_wolf_path",
		"lore_note": "深林狼径的狼牙。老猎户说，狼牙挂在门口，夜里的东西就不敢靠近——信不信由你。",
	},
	{
		"name": "铁矿石", "cat": "矿物", "rarity": "常见",
		"form": "暗红色矿石块，断面有金属光泽斑点。",
		"weight": "压手，约 12-15 斤",
		"smell": "铁腥味",
		"work": "断面斑点密而亮的含铁高；斑点稀疏散的含铁低",
		"fake": "有人拿普通褐石染色充铁矿——褐石断面无金属光泽；火烤不变色",
		"tools": "宜放大镜看断面光泽；上秤最准——铁矿压手",
		"value_note": "约 10 G 一块",
		"lore_id": "place_west_mine",
		"lore_note": "西坡露天矿的出产。矿工说西坡的矿脉越挖越深，深处的石头在夜里会发烫……",
	},
	{
		"name": "煤块", "cat": "矿物", "rarity": "常见",
		"form": "乌黑发亮的块状物，棱角锋利。",
		"weight": "压手，约 10-12 斤",
		"smell": "燃烧前的焦味",
		"work": "好煤棱角锋利、断口贝壳状光泽；劣煤暗淡多屑",
		"fake": "煤块无人伪造；但有人拿烧过的煤渣混好煤——渣轻而脆，一掰就碎",
		"tools": "宜上秤与掰验",
		"value_note": "约 6 G",
		"lore_id": "place_west_mine",
		"lore_note": "西坡矿的煤，渡灯镇一冬全靠它。",
	},
	{
		"name": "商队的谢礼", "cat": "器物", "rarity": "少见",
		"form": "山道商队的锦缎包，内附商队铜印的凭证。",
		"weight": "轻",
		"smell": "锦缎染料的香料味",
		"work": "商队铜印为一峰双驼戳——驼峰双圆相连，假印驼峰分离",
		"fake": "有人伪造商队凭证骗定金——看驼峰：双圆相连才是山道商队正戳",
		"tools": "放大镜看铜印即可",
		"value_note": "凭证本身是长期合作的信物，约 12 G",
		"lore_id": "person_caravan",
		"lore_note": "山道商队的信物。凭这枚印，在北边三座镇的商栈都能赊账……",
	},
	{
		"name": "盗匪的弯刀", "cat": "器物", "rarity": "少见",
		"form": "弧度很大的弯刀，刀背有锯齿。",
		"weight": "约 6-7 斤，挥砍顺手",
		"smell": "血腥与油腥混合",
		"work": "断桥盗匪的刀以缴获的军刀改锻——刀茎有军械戳磨平的痕迹",
		"fake": "弯刀难伪造；但有人拿民用柴刀冒充——柴刀无弧度、刀背无锯齿",
		"tools": "放大镜看刀茎戳痕；上秤辅助",
		"value_note": "约 15 G",
		"lore_id": "place_bandit_camp",
		"lore_note": "断桥盗匪营的刀。匪首说刀是从军需官手里「公平买来的」——没人信，但也没人敢深究。",
	},
	{
		"name": "无主的赃物袋", "cat": "杂物", "rarity": "少见",
		"form": "鼓囊囊的粗布口袋，袋口打的是水手结。",
		"weight": "不定，约 8-15 斤",
		"smell": "袋中物混杂的杂味",
		"work": "水手结说明货主跑过船——渡灯镇失窃的货大多出自河渡",
		"fake": "袋子无法伪造；但袋中物可能被人掉包——务必当面清点",
		"tools": "逐件过手查验即可；上秤辅助",
		"value_note": "视袋中物而定，约 18 G",
		"lore_id": "place_bandit_camp",
		"lore_note": "断桥盗匪的赃物袋。袋里的东西来路各异——银烛台、婴孩的鞋、半块碑拓……失主若是找来，记得归还。",
	},
	{
		"name": "魔物蜂蜜", "cat": "草木", "rarity": "珍稀",
		"form": "深琥珀色的蜜，浓稠挂壁，微泛紫光。",
		"weight": "一小罐约 5 斤",
		"smell": "辛香带甜，尾调有麻舌的刺感",
		"work": "滴纸不渗、挂壁成丝才是蜂崖原蜜；掺糖的滴纸即渗",
		"fake": "掺糖蜜是老把戏——滴纸即渗；更有用颜料调色的，遇水褪色",
		"tools": "宜放大镜看挂壁成丝；[color=#c97a63]火烤会毁蜜[/color]，切勿",
		"value_note": "约 16 G",
		"lore_id": "place_honey_cliff",
		"lore_note": "蜂崖的魔物蜂蜜。蜂崖的蜂不是普通的蜂——守蜜的人说，夜里能听见崖壁上有嗡鸣像在唱歌……",
	},
	{
		"name": "金色蜂蜡", "cat": "草木", "rarity": "少见",
		"form": "金黄色的蜡块，断面细腻如脂。",
		"weight": "约 4-5 斤",
		"smell": "蜜香浓郁持久",
		"work": "断面细腻无杂质的为巢心蜡；断面带蜂衣碎屑的为巢壳蜡",
		"fake": "假蜡以牛脂混颜料——断面油腻、闻之无蜜香；火烤一滴冒白烟",
		"tools": "宜放大镜看断面；[color=#c97a63]火烤会露馅但毁蜡[/color]，慎用",
		"value_note": "约 9 G",
		"lore_id": "place_honey_cliff",
		"lore_note": "蜂崖的巢心蜡，蜡烛匠肯出三倍价钱收——说是点这种蜡，夜里读书不伤眼。",
	},
	{
		"name": "贵族的小费", "cat": "器物", "rarity": "少见",
		"form": "河谷庄园徽记的金币数枚，以丝带系成一小串。",
		"weight": "轻而压手",
		"smell": "金 Burbank 无味，丝带有熏香",
		"work": "金币正面为河谷庄园的鸢尾徽——徽纹凸起、边缘有细齿；伪币徽纹平塌、边缘光滑",
		"fake": "鎏金铜币是常见的把戏——掂着轻、边缘无细齿；火烤即褪",
		"tools": "宜放大镜看徽纹与边缘细齿",
		"value_note": "约 20 G",
		"lore_id": "place_river_manor",
		"lore_note": "河谷庄园的小费。庄园的管家说，贵族的赏钱从来给得体面——前提是活儿办得体面。",
	},
	{
		"name": "白骨护符", "cat": "器物", "rarity": "珍稀",
		"form": "掌心大小的骨片护符，上刻环状符文，以发丝穿孔。",
		"weight": "轻而压手，约 3 斤",
		"smell": "陈年骨殖的冷味",
		"work": "符文为死文，笔画转角有刀顿——刻的人不懂文义，只会依样描",
		"fake": "假护符符文多有转错笔画、或以炭画冒充刻痕——炭画遇湿即糊",
		"tools": "宜放大镜看符文刀顿；[color=#c97a63]文书类总论的火禁同样适用[/color]",
		"value_note": "约 22 G",
		"lore_id": "place_bone_crypt",
		"lore_note": "枯骨墓穴的护符。墓穴的骨片护符据说能安眠——但戴上的人，梦见的都不是自己的梦……",
	},
	{
		"name": "陈旧的魔法书", "cat": "文书", "rarity": "珍稀",
		"form": "厚册魔法书，封皮革制，书脊有六道烫印。",
		"weight": "约 6-7 斤，厚重",
		"smell": "墨香陈郁，翻动时有微光 dust",
		"work": "书脊六道烫印、纸页对光看有纤维帘纹才是旧抄本",
		"fake": "新纸做旧是常见把戏——对光看纸色是否均匀；也有空壳假书，书页只有前几页",
		"tools": "[color=#c97a63]文书忌火[/color]；宜放大镜对光看纸纹与烫印",
		"value_note": "约 30 G",
		"lore_id": "relic_old_grimoire",
		"lore_note": "来历不明的魔法书。书里有几页被撕掉了——撕页的人不想让任何人读到那一章……",
	},
	{
		"name": "魔晶原石", "cat": "矿物", "rarity": "珍稀",
		"form": "半透明晶簇，暗处微微发光，触之微温。",
		"weight": "压手，约 10-14 斤",
		"smell": "无味，但贴近有细微嗡鸣",
		"work": "真魔晶暗处自光、触之微温；假晶以萤石冒充——暗处无光、触之冰凉",
		"fake": "萤石冒充是矿洞里的老骗局——带块磁石或等天黑便知",
		"tools": "宜暗处比看与上手；放大镜看晶体解理",
		"value_note": "约 25 G",
		"lore_id": "place_crystal_mine",
		"lore_note": "魔晶矿洞的原石。矿洞深处的魔晶光更盛——矿工们说，越往深处走，石头越像活物。",
	},
	{
		"name": "微光石英", "cat": "矿物", "rarity": "少见",
		"form": "乳白石英簇，暗处有微弱光晕。",
		"weight": "约 6-8 斤",
		"smell": "无味",
		"work": "晶面无裂隙、光晕均匀的为上品；光晕断续的下品",
		"fake": "以普通白石抛光冒充——暗处无光晕；真微光石英暗处自亮",
		"tools": "宜暗处比看；上秤辅助",
		"value_note": "约 14 G",
		"lore_id": "place_crystal_mine",
		"lore_note": "微光石英，烛匠和法爷都收。它不会亮很久——但足够照完一本厚书。",
	},
	{
		"name": "圣水壶", "cat": "器物", "rarity": "珍稀",
		"form": "铜制小壶，壶身有西望戳记，壶口以蜡封。",
		"weight": "约 5 斤（满壶）",
		"smell": "壶身铜绿味，开蜡有清冽水气",
		"work": "西望戳记为双塔夹一环——戳记歪斜、壶口封蜡粗糙的来路不明",
		"fake": "假圣水壶以井水充圣水——看壶身戳记与封蜡手法：巡礼团的封蜡必有一道指压纹",
		"tools": "宜放大镜看戳记与封蜡",
		"value_note": "约 24 G",
		"lore_id": "person_pilgrims",
		"lore_note": "西望巡礼团的圣水壶。巡礼团说这水来自圣地——而圣地在哪里，他们从不肯说。",
	},
	{
		"name": "食人魔的巨棒", "cat": "兽物", "rarity": "珍稀",
		"form": "半人高的木棒，棒头嵌有石块与碎骨。",
		"weight": "约 30 斤以上，两人合抬",
		"smell": "木腥与陈血",
		"work": "棒身的裂痕走向能看出挥击的力道——食人魔的力，一击足以碎骨",
		"fake": "无人伪造这东西；但棒上偶有别人的遗物——若见佩饰，记得寻找失主",
		"tools": "上秤与放大镜看棒身裂痕",
		"value_note": "约 28 G",
		"lore_id": "place_far_wastes",
		"lore_note": "远野荒原食人魔的巨棒。荒原的商队都说：见到巨棒，就说明它的主人不在了——也可能是它假装不在……",
	},
	{
		"name": "巨人的断角", "cat": "兽物", "rarity": "珍稀",
		"form": "比手臂还粗的角质断段，断面不齐，纵向裂纹。",
		"weight": "压手，约 15-20 斤",
		"smell": "角质冷香，断面带土腥",
		"work": "断面纵向裂纹是天然折断；锯口平整的必是赝品",
		"fake": "牛角伪造是老把戏——牛角细而无纵向裂纹；也有木雕包角皮的，掂着轻",
		"tools": "宜上秤与放大镜看断面",
		"value_note": "约 36 G",
		"lore_id": "relic_giant_horn",
		"lore_note": "远野荒原双头巨人的断角。两头的角并不对称，所以「断角」并不能告诉你它原来属于哪一头——也没人想知道。",
	},
	{
		"name": "守镇的谢意", "cat": "器物", "rarity": "纪念",
		"form": "镇公所出具的守镇凭证，盖有渡灯镇石灯纹印。",
		"weight": "轻",
		"smell": "印泥与蜡味",
		"work": "凭证无鉴定价值——心意而已",
		"fake": "无人伪造这东西",
		"tools": "无需检验",
		"value_note": "渡灯镇的谢意，无价",
		"lore_id": "event_siege_held",
		"lore_note": "守镇之夜的凭证。多年以后，孩子们还会指着它听老人讲那一夜的故事……",
	},
	{
		"name": "营救的谢礼", "cat": "器物", "rarity": "纪念",
		"form": "获救者家属的手写谢帖，附谢金。",
		"weight": "轻",
		"smell": "泪渍与墨香",
		"work": "无需检验——谢帖的真假，获救者自己会来证明",
		"fake": "无人伪造这东西",
		"tools": "无需检验",
		"value_note": "渡灯镇的谢意，无价",
		"lore_id": "person_courier",
		"lore_note": "营救归来时的谢帖。被救回的人说，在山道上的那一夜，是公会的灯火指引他们走出来的……",
	},
]


static func entry(loot_name: String) -> Dictionary:
	for e in ENTRIES:
		if str(e["name"]) == loot_name:
			return e
	return {}


static func has_entry(loot_name: String) -> bool:
	return not entry(loot_name).is_empty()


static func known_entries(known: Dictionary) -> Array:
	var out: Array = []
	for e in ENTRIES:
		if known.has(str(e["name"])):
			out.append(e)
	return out


static func unknown_count(known: Dictionary) -> int:
	return ENTRIES.size() - known_entries(known).size()


static func page_text(loot_name: String, known: Dictionary) -> String:
	var e: Dictionary = entry(loot_name)
	if e.is_empty():
		return "《全鉴》中暂无「%s」的条目。" % loot_name
	if not known.has(loot_name):
		return "[color=#8a7a5f]《全鉴》记有「%s」之名，条目尚未录得——待实物验收后补录。[/color]" % loot_name
	var weight_table := ""
	var kind := LootInspectView.kind_for_name(loot_name)
	if LootInspectView.KIND_BASE_WEIGHT.has(kind):
		var base: float = float(LootInspectView.KIND_BASE_WEIGHT[kind])
		weight_table = "[color=#e0b354]⚖ 分量对照（上秤即知成色）[/color]" 			+ "\n· 正品约 %.1f 斤　· 上乘可达 %.1f 斤　· 劣质约 %.1f 斤" 			+ "\n· 低于 %.1f 斤——多半是假货，[color=#c97a63]拒收为上[/color]" % [
			base, base * 1.35, base * 0.65, base * 0.30,
		]
	return "[color=#e0b354]%s · %s · %s[/color]\n形态：%s\n分量：%s\n气味：%s\n做工：%s\n常见赝法：%s\n检验要诀：%s\n市价：%s\n轶闻：%s\n

%s" % [
		str(e["name"]), str(e["cat"]), str(e["rarity"]),
		str(e["form"]), str(e["weight"]), str(e["smell"]),
		str(e["work"]), str(e["fake"]), str(e["tools"]),
		str(e["value_note"]), str(e.get("lore_note", "")), weight_table,
	]


static func toc_text(known: Dictionary, current: String) -> String:
	var text := "[color=#e0b354]【目录】[/color]（已录 %d / %d 则）" % [known_entries(known).size(), ENTRIES.size()]
	var last_cat := ""
	for e in ENTRIES:
		var n := str(e["name"])
		var cat := str(e["cat"])
		if cat != last_cat:
			text += "\n[b]— %s —[/b]" % cat
			last_cat = cat
		if known.has(n):
			var mark := "✔" if n == current else "·"
			text += "\n[url=%s]%s %s[/url]" % [n, mark, n]
		else:
			text += "\n· ？？？（未录）"
	return text


## 分类总论页（目录中的总论条目）
static func category_page(cat_id: String) -> String:
	for c in CATEGORIES:
		if str(c["id"]) == cat_id:
			return "[color=#e0b354]%s[/color]\n%s" % [str(c["title"]), str(c["body"])]
	return ""


## 分类总论页（兼容接口）
static func page_for_kind(kind: String) -> Dictionary:
	for c in CATEGORIES:
		if str(c["id"]) == kind:
			return { "title": str(c["title"]), "body": str(c["body"]), "std_weight": "", "fake_tells": "" }
	return {}