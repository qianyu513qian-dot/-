class_name WorldLore
extends RefCounted
## 世界见闻目录：地点、人物、传闻与物证。玩家不离开柜台，世界靠委托、战利品和酒馆闲聊展开。

enum Kind { PLACE, PERSON, RUMOR, RELIC }

const KIND_NAMES := ["地点", "人物", "传闻", "物证"]
const STARTING_IDS: PackedStringArray = ["place_town", "place_guild"]

## title -> 地点或人物条目
const TITLE_IDS := {
	"讨伐哥布林营地": "place_goblin_camp",
	"清理地道鼠群": "place_rat_tunnels",
	"采集月光草": "place_moon_hollow",
	"捡拾野果与药草": "place_east_trail",
	"护送加急信使": "person_courier",
	"猎杀森林狼群": "place_wolf_path",
	"驱逐伤人野兽": "place_wolf_path",
	"开采露天铁矿": "place_west_mine",
	"护送商队过山道": "place_gray_pass",
	"清剿盗匪营地": "place_bandit_camp",
	"采集悬崖魔蜂蜜": "place_honey_cliff",
	"护卫贵族出游": "place_river_manor",
	"净化骷髅墓穴": "place_bone_crypt",
	"深入魔晶矿洞": "place_crystal_mine",
	"护送圣地巡礼团": "person_pilgrims",
	"驱逐食人魔": "place_far_wastes",
	"讨伐双头巨人": "place_far_wastes",
}

## 与标题对应的战利品池，避免「清理地道鼠群」抽出哥布林耳朵这类错位。
const TITLE_LOOT := {
	"讨伐哥布林营地": [["哥布林的耳朵", 6], ["生锈的短刀", 8]],
	"清理地道鼠群": [["鼠王的尾巴", 7]],
	"采集月光草": [["月光草", 7]],
	"捡拾野果与药草": [["野花束", 5]],
}

const LOOT_IDS := {
	"月光草": "relic_moon_grass",
	"哥布林的耳朵": "relic_goblin_ear",
	"鼠王的尾巴": "relic_rat_tail",
	"魔物蜂蜜": "relic_dark_honey",
	"无主的赃物袋": "relic_bandit_bag",
	"陈旧的魔法书": "relic_old_grimoire",
	"圣水壶": "relic_holy_flask",
	"巨人的断角": "relic_giant_horn",
}

const ENTRIES := [
	{
		"id": "place_town", "kind": Kind.PLACE, "layer": 1, "title": "渡灯镇",
		"summary": "驿路与河谷交会处的小镇，公会前台就开在主街上。",
		"hearsay": "过路人把这里叫做渡灯镇，说镇口有一排石灯给夜行的人看路。",
		"confirmed": "渡灯镇坐落在北向驿路与河谷的交会处。镇口石灯夜里常亮，灯油由公会和铁匠铺轮流添。主街不长，东头通林道，西头连麦田与矿坡，南边能看见河。你的柜台就开在灯列尽头。",
	},
	{
		"id": "place_guild", "kind": Kind.PLACE, "layer": 1, "title": "渡灯镇公会前台",
		"summary": "冒险者公会在本镇的接待处，柜台左侧是委托板，右侧通酒馆座位。",
		"hearsay": "镇里人都知道，要挂委托或喝一杯，去灯列尽头那间公会前台。",
		"confirmed": "这里既是公会分处，也是一家小酒馆。委托板上的告示来自镇上住户、过路商队和偶尔的外地信函。公会抽成三成，是总处的老规矩，不是掌柜私定。每天10:00开门，20:00打烊。",
	},
	{
		"id": "place_east_trail", "kind": Kind.PLACE, "layer": 1, "title": "东侧林道",
		"summary": "镇东出城就能走到的林缘小路，盛产野果与药草。",
		"hearsay": "有人说镇东那条林道一拐弯就有浆果，也有人被荆棘刮破过靴子。",
		"confirmed": "出东门沿着车辙走不久，路面就变成落叶铺的小径。药草和野果多长在溪边，下午能看到镇上孩子来采。再往里走，树影会突然变密——那已是狼出没的地界。",
	},
	{
		"id": "place_moon_hollow", "kind": Kind.PLACE, "layer": 1, "title": "月光洼地",
		"summary": "东侧林道深处的浅洼，月圆之夜会长出浅蓝色的月光草。",
		"hearsay": "药铺的人惦记着一片会发蓝光的洼地，说要等月圆才采得到好草。",
		"confirmed": "洼地藏在林道偏离车辙的一侧，雨后积着浅水。月圆那几夜，岸边会抽出浅蓝色的月光草，药铺提前就来公会挂采集委托。白天看去只是普通湿地，几乎认不出。",
	},
	{
		"id": "place_goblin_camp", "kind": Kind.PLACE, "layer": 1, "title": "林缘哥布林营地",
		"summary": "东侧林道拐弯处的破营地，常抢过路人的干粮。",
		"hearsay": "林道拐弯附近有一股油脂烧焦的味道，像有人在不该生火的地方煮饭。",
		"confirmed": "营地就在林道一块被砍秃的空地里，帐篷是破布和树枝搭的。哥布林专截过路的干粮和铁锅，极少进城。地上常见啃过的骨头和削坏的短刀。",
	},
	{
		"id": "place_rat_tunnels", "kind": Kind.PLACE, "layer": 1, "title": "褐石地道",
		"summary": "镇南旧采石留下的地道，鼠患年年复返。",
		"hearsay": "镇南那条废矿道又有悉索声，有人丢了粮袋，怪到老鼠头上。",
		"confirmed": "褐石地道是当年采石留下的巷道，入口在镇南土坡后面。潮湿、低矮，墙上还留着凿痕。鼠群把过冬的粮食拖进最深处，领头的一只被采药人叫做鼠王。每年清一次，隔季又会回来。",
	},
	{
		"id": "place_post_road", "kind": Kind.PLACE, "layer": 1, "title": "北向驿路",
		"summary": "穿过渡灯镇、通往山道和更北城镇的官道。",
		"hearsay": "信使都走北向那条官道，晴天一日能到灰脊山道脚下。",
		"confirmed": "驿路从镇口石灯下穿过，路面铺着旧石板，车辙很深。南来的商队在此歇脚，北去的信使往往天不亮就出发。路上每隔一段有里程碑，字迹已有些模糊。",
	},
	{
		"id": "person_courier", "kind": Kind.PERSON, "layer": 1, "title": "驿路信使",
		"summary": "跑加急信件的官差与雇工，是公会的常客。",
		"hearsay": "常有气喘吁吁的人进店，只喝半杯麦酒就要赶路，说自己是信使。",
		"confirmed": "信使受驿站或雇主差遣，送信走北向驿路。他们很少在镇里过夜，却常来公会雇护送——加急信件不敢托给不认识的商队。谢礼多是小袋硬币，偶尔夹着下一站的路条。",
	},
	{
		"id": "person_grell", "kind": Kind.PERSON, "layer": 1, "title": "格雷（暂用名）",
		"summary": "常走东侧林道的独行战士，是公会前台的熟面孔。",
		"hearsay": "店里来过一个名叫格雷的战士，说自己常走东侧林道，不太爱跟人结伴。",
		"confirmed": "格雷是渡灯镇东头出来的战士，几乎不跟人组队。他惦记着把东侧林道清开，好让过路的人少吃亏。斧子靠在柜台边时，多半是又要从东门出去。",
	},
	{
		"id": "person_mira", "kind": Kind.PERSON, "layer": 1, "title": "米拉（暂用名）",
		"summary": "常在酒馆等人组队的牧师，喜欢在柜台边凑齐同伴再出发。",
		"hearsay": "有个叫米拉的牧师常来店里，总站在队伍末尾，等人跟她一起走。",
		"confirmed": "米拉是本镇的牧师，疗伤和护送都拿得起来，却很少独自出远门。她习惯在这家酒馆等合得来的队友，柜台上的小队告示她比谁都盯得紧。",
	},
	{
		"id": "person_quille", "kind": Kind.PERSON, "layer": 1, "title": "雀儿（暂用名）",
		"summary": "常去月光洼地采药的盗贼，正在一点一点攒钱。",
		"hearsay": "有人看见一个叫雀儿的盗贼溜进店里，说要去月光洼地采药，好像在攒一笔钱。",
		"confirmed": "雀儿手脚轻，专跑月光洼地一带的采集。她不怎么提家里的事，只说要先把钱袋攒厚实。月圆前后，她几乎一定会来看委托板。",
	},
	{
		"id": "rumor_ale_source", "kind": Kind.RUMOR, "layer": 1, "title": "麦酒与烤肉从哪来",
		"summary": "店里的酒菜并不是凭空出现的，各有镇里的来路。",
		"hearsay": "有酒客指着杯子说，这麦酒是镇西麦田酿的，烤肉则看季节。",
		"confirmed": "麦酒用的是镇西麦田的大麦，由铁匠铺隔壁那户酿酒。烤肉平时是东侧林道打来的野味，入冬后更多靠山道商队带来的腌肉。进货价便是按这个来路算的。",
	},
	{
		"id": "rumor_stone_lamps", "kind": Kind.RUMOR, "layer": 1, "title": "镇口的石灯",
		"summary": "渡灯镇之名，来自给夜行商队看路的那一排石灯。",
		"hearsay": "有人说这镇子因为石灯得名，灯灭的夜，商队会在城外等到天亮。",
		"confirmed": "石灯立在镇口驿路两侧，比人略高，罩子是铁的。灯油由公会和铁匠铺轮流添，算作对过路商队的招呼。灯灭的夜里，有的车队宁可靠在土坡下，也不进城摸黑。",
	},
	{
		"id": "rumor_counterfeit", "kind": Kind.RUMOR, "layer": 1, "title": "南市的假货摊",
		"summary": "流动摊贩会把刷了漆的骨头当成墓穴里淘来的护符。",
		"hearsay": "有酒客提醒：南市有个摊最爱说「墓穴里淘的」，十个里九个是假的。",
		"confirmed": "南市每隔几日会出现流动摊，专卖「从枯骨墓穴淘来」的护符和草药。十件里有九件是普通骨头刷漆，或普通药草染了色。冒险者有时也会误收这类东西，拿到公会前台来交差。",
	},
	{
		"id": "rumor_guild_cut", "kind": Kind.RUMOR, "layer": 1, "title": "公会的三成抽成",
		"summary": "抽成不是掌柜私定，而是公会总处留下的规矩。",
		"hearsay": "有人喝多了会抱怨抽成太狠，也有人说没有公会牌子就没人敢挂委托。",
		"confirmed": "三成抽成是公会总处对所有分处的统一规矩，用来养委托板、石灯灯油和万一的抚恤。不少冒险者私下抱怨，可没这块牌子，镇上住户也不肯把报酬先押在生人身上。",
	},
	{
		"id": "rumor_front_party", "kind": Kind.RUMOR, "layer": 1, "title": "前台的组队规矩",
		"summary": "愿意同行的人可以在柜台等队友，再一起接下高难告示。",
		"hearsay": "有人说高难的告示，前台会让愿意同行的人在柜台等着凑齐再走。一个人硬闯的，回来的少。",
		"confirmed": "这是渡灯镇公会的老规矩：愿组队的人可以在柜台等队友，两人到四人即可出发。坚持单打的也不拦，只是灰脊山道或更远的告示，一个人接会更险。",
	},
	{
		"id": "relic_moon_grass", "kind": Kind.RELIC, "layer": 1, "title": "月光草",
		"summary": "月圆之夜采自月光洼地的浅蓝色药草。",
		"hearsay": "药铺把一种会发淡蓝光的草叫作月光草，说只有月圆才采得到。",
		"confirmed": "干透后仍带一点冷色。药铺用来配安神和退烧的方子，鲜叶比干草更贵。假货常见，多是普通野草染青。真草在灯下会显出极浅的蓝边。",
	},
	{
		"id": "relic_goblin_ear", "kind": Kind.RELIC, "layer": 1, "title": "哥布林的耳朵",
		"summary": "林缘营地常见的战利品，镇上用来兑换清剿证明。",
		"hearsay": "有人把一只尖耳朵扔在柜台上，说这就是清剿的凭证。",
		"confirmed": "哥布林耳朵边缘有一层粗糙的硬毛，尖端略向后勾。镇民习惯用耳朵数来证明营地被扫过，故而委托报酬常按这个算。风干后发硬，不易造假，但仍有人拿牲畜耳朵染色来骗。",
	},
	{
		"id": "relic_rat_tail", "kind": Kind.RELIC, "layer": 1, "title": "鼠王的尾巴",
		"summary": "褐石地道深处那只领头鼠的尾巴，又粗又光。",
		"hearsay": "清过地道的人说，领头那只老鼠尾巴几乎有小臂长。",
		"confirmed": "所谓鼠王，是地道里最大的一只，尾巴无毛、有疤，比普通地道鼠粗一圈。交到前台的尾巴根部常还带着咬痕。把它带走之后，鼠群会乱上一段时间，但隔季往往又会推出下一只。",
	},
	{
		"id": "place_wolf_path", "kind": Kind.PLACE, "layer": 2, "title": "深林狼径",
		"summary": "东侧林道再往里的兽径，狼群沿此迁徙、猎食。",
		"hearsay": "有樵夫不敢再进深林，说兽径上的脚印比狗大，而且是成群的。",
		"confirmed": "狼径是野兽踩出来的土槽，避开人走的林道，却多次贴近采药人的习惯路线。伤人的多是被春猎或饥冬逼近林缘的那几群。地面常见碎骨和一簇簇灰褐的毛。",
	},
	{
		"id": "place_west_mine", "kind": Kind.PLACE, "layer": 2, "title": "西坡露天矿",
		"summary": "镇西土坡上的露天采坑，出铁和煤，供应本镇铁匠铺。",
		"hearsay": "铁匠铺的煤和铁，据说就来自镇西那个露天坑。",
		"confirmed": "西坡被挖成一层层台地，雨天积水，晴天扬土。铁和煤的露头都不深，够本镇铁匠铺用，却撑不起外运。委托多是在雨季后清塌方、或赶走占坑的野兽。",
	},
	{
		"id": "place_gray_pass", "kind": Kind.PLACE, "layer": 2, "title": "灰脊山道",
		"summary": "北上商路必经的隘口，雾大坡陡，商队常在此雇向导。",
		"hearsay": "北去的人都会提到灰脊山道，说那里的雾能把路标吃掉。",
		"confirmed": "山道贴着灰白色的岩脊盘上去，最窄处只能错开一辆马车。春秋多雾，路标要摸着走。山道南侧有一座断桥，再往里便是盗匪爱占的位置。商队过山，几乎都要在渡灯镇雇护送。",
	},
	{
		"id": "person_caravan", "kind": Kind.PERSON, "layer": 2, "title": "山道商队",
		"summary": "走北向驿路和灰脊山道的货商，冬天给渡灯镇送来腌肉。",
		"hearsay": "有穿着尘土外套的人在酒馆里算账，说自己的车还停在镇口石灯下。",
		"confirmed": "商队多从更南的城镇北上，在渡灯镇补粮、雇护卫，再闯灰脊山道。他们带来的腌肉和粗布，是本镇入冬后的重要货源。谢礼除了钱，有时是一包外地香料。",
	},
	{
		"id": "place_bandit_camp", "kind": Kind.PLACE, "layer": 2, "title": "断桥盗匪营",
		"summary": "灰脊山道南侧断桥后方的营地，专截过路货车。",
		"hearsay": "山道附近有人丢了货，说断桥后面有人拦路，也不报官。",
		"confirmed": "旧桥在一场春洪里断了，商队改走下方的浅滩。盗匪便把营扎在桥堍的乱石后，专挑雾天截车。营里能翻到各处商号的货袋，来路很杂，因此叫「无主」。",
	},
	{
		"id": "place_honey_cliff", "kind": Kind.PLACE, "layer": 2, "title": "蜂崖",
		"summary": "南边河谷的陡崖，岩缝里住着带魔性的蜂群。",
		"hearsay": "南边河谷有人被蛰得脸肿，发誓说悬崖上有会发光的蜂蜜。",
		"confirmed": "蜂崖是河南岸一道近乎直立的岩石，下午会被晒得很热。魔物蜂在岩缝筑巢，蜜色暗金，带轻微的麻舌感，药铺和酿酒户都肯出高价。采蜜要沿铁钉踩上去，比打仗还怕失手。",
	},
	{
		"id": "place_river_manor", "kind": Kind.PLACE, "layer": 2, "title": "河谷庄园",
		"summary": "河对岸的贵族别院，偶尔雇人出游护卫。",
		"hearsay": "河对岸那片白墙红瓦，听说是外地贵族的别院，平常不让闲人靠近。",
		"confirmed": "庄园在河南岸的缓坡上，从镇南能看见它的白墙。主人不常住，却会在好季节来此出游，雇渡灯镇公会的人沿河护卫。他们付给小费很大方，对林中的狼和盗匪也很忌惮。",
	},
	{
		"id": "rumor_mountain_fog", "kind": Kind.RUMOR, "layer": 2, "title": "山道上的雾",
		"summary": "灰脊山道一起雾，商队就会积在渡灯镇等向导。",
		"hearsay": "酒馆里有人抱怨车队已经在镇口等了两天，只因为山道上全是雾。",
		"confirmed": "灰脊山道的雾多从岩脊北坡涌下来，能把路标和断桥一起吞没。这种时候商队宁肯多付几天店钱，也要在渡灯镇等向导。公会委托板上的护送告示，也往往在这种时候变密。",
	},
	{
		"id": "relic_dark_honey", "kind": Kind.RELIC, "layer": 2, "title": "魔物蜂蜜",
		"summary": "蜂崖岩缝里割下的暗金色蜂蜜，带轻微麻舌。",
		"hearsay": "有人形容一种蜜「吃下去舌头会麻」，说是悬崖上魔物蜂产的。",
		"confirmed": "色比普通山蜜更深，近看有细小的金砂感。药铺拿它入药，酿酒户拿它兑麦酒。真蜜在室温下也不易结晶；假货常是普通蜂蜜加辛料，麻感来得更冲、去得也更快。",
	},
	{
		"id": "relic_bandit_bag", "kind": Kind.RELIC, "layer": 2, "title": "无主的赃物袋",
		"summary": "断桥营地里翻出的杂货袋，里面的物什来路很杂。",
		"hearsay": "清剿回来的人提着一只没印记的布袋，说里面什么商号的东西都有。",
		"confirmed": "袋子本身只是粗麻布，没有统一的商号印。里面可能是硬币、香料、甚至别人的家书。公会回收时只按物估值，来路已无法追认，故称无主。偶尔能从家书上读到更北城镇的名字。",
	},
	{
		"id": "place_bone_crypt", "kind": Kind.PLACE, "layer": 3, "title": "枯骨墓穴",
		"summary": "驿路东边的旧葬地，近年有白骨自行走动的说法。",
		"hearsay": "东边旧葬地夜里有人看见灯火，说骨头会自己走路。",
		"confirmed": "墓穴在驿路偏东的荒坡下，入口用旧石板盖着，上面的姓氏已磨平。近年有骸骨离棺走动，护符和旧书被翻出来，散在甬道里。净化委托多来自怕被惊扰的附近农户，而非骑士团。",
	},
	{
		"id": "place_crystal_mine", "kind": Kind.PLACE, "layer": 3, "title": "魔晶矿洞",
		"summary": "枯骨墓穴一带地下的矿脉，矿石自己会发微光。",
		"hearsay": "有矿工不肯再下东边的洞，说石头自己会亮，亮得让人不安。",
		"confirmed": "矿洞的巷道比褐石地道更深，壁上嵌着会发冷光的晶体。原石在黑暗里能看见轮廓，石英则只在敲开后闪一下。洞与墓穴的甬道有一处塌通，这或许解释了为什么墓里会出现矿石碎渣。",
	},
	{
		"id": "place_west_sanctum", "kind": Kind.PLACE, "layer": 3, "title": "西望圣地",
		"summary": "巡礼团口中西方的圣所。渡灯镇的人多半没有亲自去过。",
		"hearsay": "巡礼的人朝西行礼，说圣地在很远的地方，能洗净一路上沾的晦气。",
		"confirmed": "没有本镇居民能画出圣地的准确位置，只知道在驿路更西、还要翻过两道岭。巡礼团在镇里借宿时会颂歌、补水，并把空壶接到公会来请人护送一程。关于圣地本身，目前也只能记到这一步。",
	},
	{
		"id": "person_pilgrims", "kind": Kind.PERSON, "layer": 3, "title": "西望巡礼团",
		"summary": "前往西望圣地的行者，路过时会雇护送并补水。",
		"hearsay": "驿路上有人听见颂歌，说是一队要去西边圣地的人。",
		"confirmed": "巡礼团人数不定，穿着朴素，壶是铜的或陶的，用来盛他们认为洁净的水。他们很少在酒馆里久坐，却会把护送委托挂到公会。谢礼里常见一只空的圣水壶，或者一枚没有流通价值的祝祷徽章。",
	},
	{
		"id": "place_far_wastes", "kind": Kind.PLACE, "layer": 3, "title": "远野荒原",
		"summary": "驿路尽头之外的开阔地，有食人魔和双头巨人出没的传闻。",
		"hearsay": "极北回来的商队说，过了山道还有一片没路的荒原，住着比马车还高的东西。",
		"confirmed": "荒原在灰脊山道更北，没有固定的官道。食人魔扛着木棒占岩棚，双头巨人则在更开阔的砾石地游荡。这类委托极少挂到渡灯镇，一旦出现，说明已经有商队或农户被逼到要向这边求援。",
	},
	{
		"id": "rumor_walking_bones", "kind": Kind.RUMOR, "layer": 3, "title": "会走路的白骨",
		"summary": "东边旧葬地夜里有灯火，也有骸骨离棺的说法。",
		"hearsay": "有人发誓在东边荒坡看见过自己移动的白骨，也有人说那只是月光和树枝。",
		"confirmed": "农户的说法很一致：先是夜里有一点不像灯笼的光，后来羊栏被掀，地上留下没有皮肉的脚印。公会把这类事情写成「净化」委托，而不是普通的驱兽。至于是亡灵还是有人在墓穴里作祟，账本里还没有定论。",
	},
	{
		"id": "relic_old_grimoire", "kind": Kind.RELIC, "layer": 3, "title": "陈旧的魔法书",
		"summary": "从枯骨墓穴翻出的旧册，纸页发脆，墨迹已退。",
		"hearsay": "有人在酒馆里翻一本发霉的书，说是墓穴里捡的，字已经认不全了。",
		"confirmed": "封面没有题名，内页是褪色的符线和短句，夹杂着本地已经不用的计量单位。它不像新写的骗局，更像被人带进墓穴、又被留下的东西。公会按成色回收，真正读得懂的人，本镇还没出现过。",
	},
	{
		"id": "relic_holy_flask", "kind": Kind.RELIC, "layer": 3, "title": "圣水壶",
		"summary": "巡礼团补水用的壶，有的还留着颂歌时贴上的蜡封。",
		"hearsay": "路过的巡礼者用一只刻了纹的壶接井水，说这是去圣地路上用的。",
		"confirmed": "壶身常见简单的波浪纹，塞子上有时还留着已经裂开的蜡。里面如果还有水，并不比井水更甜，但巡礼团仍坚持用它。空壶被当作谢礼留下时，肩带往往已经磨得发白。",
	},
	{
		"id": "relic_giant_horn", "kind": Kind.RELIC, "layer": 3, "title": "巨人的断角",
		"summary": "远野荒原上双头巨人折断的角，沉重，断面不齐。",
		"hearsay": "有商队展示过一段比小臂还粗的角，说是荒原上的巨人留下的。",
		"confirmed": "角质层有纵向裂纹，断面像是被砸断而不是锯开的。两头的角并不对称，所以「断角」并不能告诉你它原来属于哪一头。拿到这种东西的人，往往已经不想再谈荒原上的细节。",
	},
]

const TAVERN_CHATS := [
	{ "id": "rumor_ale_source", "min_day": 1, "min_rep": 0, "requires": [], "line": "这麦酒是镇西麦田酿的，烤肉啊，夏天吃林子里的野味，冬天就等山道商队的腌肉了。" },
	{ "id": "rumor_stone_lamps", "min_day": 1, "min_rep": 0, "requires": [], "line": "咱们这镇子叫渡灯镇，就因为镇口那排石灯。灯油是公会和铁匠铺轮流添的，灭了的夜，商队宁可在城外等到天亮。" },
	{ "id": "rumor_guild_cut", "min_day": 1, "min_rep": 0, "requires": [], "line": "别怪掌柜抽成狠，三成是公会总处的老规矩。没有这块牌子，谁敢把报酬先押在生人身上？" },
	{ "id": "rumor_front_party", "min_day": 1, "min_rep": 0, "requires": [], "line": "高难的告示啊，前台都让愿意同行的人在柜台等队友。硬要一个人去闯山道的，回来的少。当然，也有人就是不愿结伴。" },
	{ "id": "rumor_counterfeit", "min_day": 1, "min_rep": 0, "requires": [], "line": "你验收战利品可得留个心眼。南市有个流动摊，最爱说是「墓穴里淘的」，十个里九个是刷了漆的骨头。" },
	{ "id": "place_post_road", "min_day": 1, "min_rep": 0, "requires": [], "line": "信使都走镇口那条北向驿路，晴天的话，一日就能赶到灰脊山道脚下。" },
	{ "id": "rumor_mountain_fog", "min_day": 2, "min_rep": 0, "requires": ["place_post_road"], "line": "灰脊山道这几日全是雾，路标都看不见。商队的车还停在石灯下面，说要等向导才肯走。" },
	{ "id": "place_west_mine", "min_day": 2, "min_rep": 0, "requires": [], "line": "铁匠铺的煤和铁，都是镇西那个露天坑里挖的。雨季一塌方，他们就往委托板上贴告示。" },
	{ "id": "rumor_walking_bones", "min_day": 4, "min_rep": 40, "requires": ["place_east_trail"], "line": "东边旧葬地那些夜里啊，有人看见不像灯笼的光，还说白骨会自己走路。我是不敢过去。" },
	{ "id": "person_pilgrims", "min_day": 5, "min_rep": 55, "requires": ["place_post_road"], "line": "驿路上有人听见颂歌。一队要去西边圣地的巡礼者，说要在咱们镇里补水，再雇人护送一程。" },
]

const FOG_LORE_IDS := ["place_gray_pass", "person_caravan", "rumor_mountain_fog"]
const MOON_CYCLE := 8
const FOG_CYCLE := 5

const CONFIRMED_CHATS := [
	{ "id": "place_goblin_camp", "line": "林缘那个哥布林营地又在冒烟。你们不是清过一回吗？隔不了多久，他们又搬回来了。" },
	{ "id": "place_rat_tunnels", "line": "褐石地道又有悉索声。鼠王的尾巴交上来之后，安静了没两日。" },
	{ "id": "place_east_trail", "line": "东侧林道这几日浆果倒是不少，不过再往里走，脚印就有点不对劲了。" },
	{ "id": "place_moon_hollow", "line": "药铺还惦记着月光洼地，说再过几日元就会圆，到时候草才发得出蓝光。" },
	{ "id": "place_post_road", "line": "北向驿路的石板又被车辙压深了一截，信使天不亮就从镇口出去。" },
	{ "id": "place_west_mine", "line": "西坡那个露天坑晴天扬土，铁匠铺的人一边骂一边还得往里挖。" },
	{ "id": "place_gray_pass", "line": "灰脊山道今天路标还看得见。商队过得比起雾那几日顺多了。" },
	{ "id": "place_bandit_camp", "line": "断桥后面那伙人消停了没几天，雾一来，又有商队不敢走浅滩。" },
	{ "id": "person_courier", "line": "驿路信使还是老样子，进门只喝半杯麦酒，信封一揣又要走。" },
	{ "id": "person_caravan", "line": "山道商队的车又停在石灯下补粮。他们说再往北，没有向导就不敢走。" },
	{ "id": "rumor_front_party", "line": "这几日柜台前又有人在等队友。高难告示一贴出来，愿意同行的就凑在一块儿看。" },
]


static func entry(id: String) -> Dictionary:
	for e in ENTRIES:
		if e["id"] == id:
			return e
	return {}


static func all_entries() -> Array:
	return ENTRIES.duplicate()


static func entry_count() -> int:
	return ENTRIES.size()


static func kind_name(kind: int) -> String:
	if kind < 0 or kind >= KIND_NAMES.size():
		return "见闻"
	return KIND_NAMES[kind]


static func id_for_title(title: String) -> String:
	return str(TITLE_IDS.get(title, ""))


static func id_for_loot(loot_name: String) -> String:
	return str(LOOT_IDS.get(loot_name, ""))


static func loot_for_title(title: String) -> Array:
	if TITLE_LOOT.has(title):
		return TITLE_LOOT[title]
	return []


static func body_for(e: Dictionary, level: String) -> String:
	if level == "confirmed" and str(e.get("confirmed", "")) != "":
		return str(e["confirmed"])
	return str(e.get("hearsay", e.get("confirmed", "")))


static func level_rank(level: String) -> int:
	if level == "confirmed":
		return 2
	if level == "hearsay":
		return 1
	return 0


static func is_full_moon(p_day: int) -> bool:
	return p_day > 0 and p_day % MOON_CYCLE == 0


static func knows_pass(unlocked: Dictionary) -> bool:
	for id in FOG_LORE_IDS:
		if unlocked.has(id):
			return true
	return false


static func is_pass_fog(p_day: int, unlocked: Dictionary) -> bool:
	return p_day > 0 and p_day % FOG_CYCLE == 0 and knows_pass(unlocked)


static func world_flags(p_day: int, unlocked: Dictionary) -> Dictionary:
	return {
		"full_moon": is_full_moon(p_day),
		"pass_fog": is_pass_fog(p_day, unlocked),
	}


static func known_level(unlocked: Dictionary, id: String) -> String:
	if not unlocked.has(id):
		return ""
	var rec: Variant = unlocked[id]
	if rec is Dictionary:
		return str(rec.get("level", "hearsay"))
	return ""


static func known_layer(unlocked: Dictionary) -> int:
	var best := 1
	for id in unlocked.keys():
		var e: Dictionary = entry(str(id))
		if not e.is_empty():
			best = maxi(best, int(e.get("layer", 1)))
	return best


static func day_banner(p_day: int, flags: Dictionary) -> String:
	var bits: Array = ["第 %d 天" % p_day]
	if flags.get("full_moon", false):
		bits.append("月圆")
	if flags.get("pass_fog", false):
		bits.append("山道起雾")
	return " · ".join(bits)


static func title_weight(title: String, flags: Dictionary) -> float:
	var w := 1.0
	if flags.get("full_moon", false) and title == "采集月光草":
		w *= 36.0  # 标题扩充后保持"月圆夜月光草垄断板面"的体感
	if flags.get("pass_fog", false):
		if title == "护送商队过山道":
			w *= 6.0
		elif title.begins_with("护送"):
			w *= 2.5
	return w


static func board_note_for(title: String, flags: Dictionary) -> String:
	if flags.get("full_moon", false) and title == "采集月光草":
		return "月圆之夜，今夜好采"
	if flags.get("pass_fog", false) and title == "护送商队过山道":
		return "山道起雾，路标难辨，风险更高"
	if flags.get("pass_fog", false) and (title == "护送加急信使" or title == "护送圣地巡礼团"):
		return "今日山道有雾，护送更费时"
	return ""


static func apply_board_note(q: Quest, flags: Dictionary) -> void:
	q.board_note = board_note_for(q.title, flags)


static func apply_world_modifiers(q: Quest, flags: Dictionary) -> void:
	apply_board_note(q, flags)
	if flags.get("pass_fog", false) and (q.title == "护送商队过山道" or q.title == "护送加急信使"):
		q.duration += 0.4
		q.req_power = int(round(float(q.req_power) * 1.1))


static func _chat_allowed(chat: Dictionary, unlocked: Dictionary, p_day: int, p_rep: int) -> bool:
	if int(chat.get("min_day", 1)) > p_day:
		return false
	if int(chat.get("min_rep", 0)) > p_rep:
		return false
	for req in chat.get("requires", []):
		if not unlocked.has(str(req)):
			return false
	var e: Dictionary = entry(str(chat.get("id", "")))
	if e.is_empty():
		return true
	var layer := int(e.get("layer", 1))
	var known := known_layer(unlocked)
	if layer >= 3 and known < 2:
		return false
	if layer > known + 1:
		return false
	return true


static func pick_tavern_chat(unlocked: Dictionary, p_day: int, p_rep: int, flags: Dictionary = {}) -> Dictionary:
	if flags.is_empty():
		flags = world_flags(p_day, unlocked)
	var condition: Array = _condition_chats(unlocked, flags)
	var unheard: Array = []
	for chat in TAVERN_CHATS:
		if not _chat_allowed(chat, unlocked, p_day, p_rep):
			continue
		if unlocked.has(str(chat["id"])):
			continue
		var item := { "id": chat["id"], "line": chat["line"], "do_unlock": true }
		# 当天状况相关的未听条目优先
		if flags.get("pass_fog", false) and str(chat["id"]) == "rumor_mountain_fog":
			condition.append(item)
		elif flags.get("full_moon", false) and str(chat["id"]) == "place_moon_hollow":
			condition.append(item)
		else:
			unheard.append(item)
	var flavor: Array = []
	for chat in CONFIRMED_CHATS:
		var id := str(chat["id"])
		if known_level(unlocked, id) != "confirmed":
			continue
		flavor.append({ "id": id, "line": chat["line"], "do_unlock": false })
	var pool: Array = []
	if not condition.is_empty():
		pool = condition
	elif not unheard.is_empty():
		pool = unheard
	else:
		pool = flavor
	if pool.is_empty():
		return {}
	return pool[randi_range(0, pool.size() - 1)]


static func _condition_chats(unlocked: Dictionary, flags: Dictionary) -> Array:
	var out: Array = []
	if flags.get("full_moon", false):
		var lv := known_level(unlocked, "place_moon_hollow")
		if lv == "confirmed":
			out.append({
				"id": "place_moon_hollow",
				"line": "月光洼地今晚一定亮得像浸了蓝墨水。药铺的人天没亮就把采集委托送到板上了。",
				"do_unlock": false,
			})
		elif lv == "hearsay":
			out.append({
				"id": "place_moon_hollow",
				"line": "听说那片会发蓝光的洼地，今晚月圆，正是采草的时候。板上那张采集告示恐怕会抢手。",
				"do_unlock": false,
			})
		else:
			out.append({
				"id": "place_moon_hollow",
				"line": "最近镇上在传：今夜月圆，东边林子里有片洼地会发出浅蓝色的光，药铺抢着要那里的草。",
				"do_unlock": true,
			})
	if flags.get("pass_fog", false):
		var lv := known_level(unlocked, "place_gray_pass")
		if lv == "confirmed":
			out.append({
				"id": "place_gray_pass",
				"line": "灰脊山道的雾又把路标吞了。商队还停在石灯下面，今晚板上护送的告示肯定比往常多。",
				"do_unlock": false,
			})
		else:
			out.append({
				"id": "rumor_mountain_fog",
				"line": "最近镇上在传：灰脊山道连日起雾，北去的车子都不敢走，都挤在镇口等向导。",
				"do_unlock": not unlocked.has("rumor_mountain_fog"),
			})
	return out


static func day_opening_lines(p_day: int, unlocked: Dictionary, _max_lv: int = 1) -> Array:
	var flags: Dictionary = world_flags(p_day, unlocked)
	var out: Array = []
	if flags.get("full_moon", false):
		var lv := known_level(unlocked, "place_moon_hollow")
		if lv == "confirmed":
			out.append({
				"log": "今夜月圆。月光洼地会浸一层蓝光，药铺已经把采集委托送到板上了。",
				"unlock_id": "",
				"unlock_level": "",
			})
		elif lv == "hearsay":
			out.append({
				"log": "今夜月圆。镇上又在传，林子里那片洼地会发蓝光，正是采月光草的时候。",
				"unlock_id": "",
				"unlock_level": "",
			})
		else:
			out.append({
				"log": "最近镇上在传：今夜月圆，东边林子里有一片洼地会发出浅蓝色的光，药铺抢着要那里的草。",
				"unlock_id": "place_moon_hollow",
				"unlock_level": "hearsay",
			})
	if flags.get("pass_fog", false):
		var lv := known_level(unlocked, "place_gray_pass")
		if lv == "confirmed":
			out.append({
				"log": "灰脊山道今日起雾，路标都被吞了。商队还停在镇口石灯下，委托板上的护送告示会比往常多。",
				"unlock_id": "",
				"unlock_level": "",
			})
		else:
			out.append({
				"log": "最近镇上在传：灰脊山道连日起雾，北去的车子都不敢走。",
				"unlock_id": "rumor_mountain_fog",
				"unlock_level": "hearsay",
			})
	# 非月圆、非起雾的日子，每隔两天补一句镇上传闻，形成闭环
	if not flags.get("full_moon", false) and not flags.get("pass_fog", false) and p_day % 3 == 1:
		var rumor: Dictionary = _idle_town_rumor(unlocked)
		if not rumor.is_empty():
			out.append(rumor)
	return out


static func _idle_town_rumor(unlocked: Dictionary) -> Dictionary:
	var cands: Array = [
		{ "id": "place_post_road", "log": "最近镇上在传：加急信都走镇口那条北向驿路，晴天一日就能赶到山道脚下。" },
		{ "id": "rumor_stone_lamps", "log": "最近镇上在传：镇口那排石灯的油，是公会和铁匠铺轮流添的，灭了的夜商队宁可靠在城外。" },
		{ "id": "rumor_ale_source", "log": "最近镇上在传：这店里的麦酒是镇西麦田酿的，烤肉夏天吃林子里的野味。" },
		{ "id": "rumor_front_party", "log": "最近镇上在传：高难的告示，前台会让愿意同行的人在柜台等队友，硬要一个人闯的风险更大。" },
	]
	if unlocked.has("place_east_trail") and not unlocked.has("place_moon_hollow"):
		cands.insert(0, { "id": "place_moon_hollow", "log": "最近镇上在传：东侧林道再往里有一片洼地，月圆时会抽出浅蓝色的草，药铺早就盯上了。" })
	if unlocked.has("place_post_road") and not unlocked.has("rumor_mountain_fog"):
		cands.insert(0, { "id": "rumor_mountain_fog", "log": "最近镇上在传：北去的商队在灰脊山道遇上雾，有的车已经折回镇口等向导。" })
	for c in cands:
		if not unlocked.has(str(c["id"])):
			return { "log": c["log"], "unlock_id": c["id"], "unlock_level": "hearsay" }
	return {}
