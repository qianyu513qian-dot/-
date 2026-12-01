extends Node2D
## 《公会前台》主控制器：时间流逝、客流、派单、战利品验收、酒馆与日循环。
## 布局坐标对照背景图校准（原图 1456x1008 → 视口 1280x720）。

const SECONDS_PER_HOUR := 20.0
const HOURS_OPEN := 10.0
const QUEUE_CAPACITY := 4
const BOARD_MAX := 6
const COMMISSION_RATE := 0.3
const SAFE_PRICE_RATE := 0.7  ## 稳妥价：不查验直接收下时，按上乘价的七成入账
const DRINKS := [["麦酒", 8], ["烤肉", 15]]
const STOCK_DEFAULT := {"麦酒": 10, "烤肉": 6}
const RESTOCK_PRICE := {"麦酒": [4, 5], "烤肉": [9, 3]}  ## 单价, 每次进货件数
const SAVE_PATH := "user://guild_inn_save.json"
const SAVE_VERSION := 3  ## v3：余波/处置/菜单/公证/情报/特供/教学等字段入档；v2 档仍按深档读取

# 坐标基于带家具完整底板（1456x816 缩放 0.8824 -> 1285x720，左右各裁 2px -> 1280x720）
# 映射: x' = x*0.8824 - 2.4, y' = y*0.8824。家具已烤入底板，小人走前方地板纵深。
const COUNTER_POS := Vector2(430, 545)
const QUEUE_SLOTS: Array[Vector2] = [
	Vector2(350, 548), Vector2(265, 556), Vector2(180, 545), Vector2(95, 556),
]
const BOARD_AREA := Rect2(50, 273, 177, 133)
## 等队友位：想组队的冒险者在这里等同类凑队，不占排队位、不会被误派单
const WAIT_SLOTS: Array[Vector2] = [
	Vector2(498, 552), Vector2(566, 556), Vector2(634, 550),
	Vector2(498, 610), Vector2(566, 614), Vector2(634, 608),
]
var wait_taken: Array = [null, null, null, null, null, null]


func free_wait_slot() -> int:
	for i in wait_taken.size():
		if wait_taken[i] == null or not is_instance_valid(wait_taken[i]):
			return i
	return -1
# 凳子坐面位置（底板内建凳子：左桌左右两凳 + 右桌左凳），坐下时底边落在凳面上
const SEATS: Array[Vector2] = [Vector2(720, 478), Vector2(906, 481), Vector2(1089, 478)]
const TAVERN_FLOOR_Y := 566.0  ## 凳前地板行走线（进出座位的中途航点）
const SIT_SCALE := 0.88  ## 坐姿透视缩小
const SPAWN_POS := Vector2(-60, 555)
const EXIT_X := -60.0

const CLASS_TIPS := "职业擅长：战士→讨伐/护送，法师→讨伐，盗贼→采集，牧师→护送。等队友的冒险者会按倾向自动组队；高难委托更适合组队，单人硬闯风险更大，但不会被拦下。"
const PARTY_MIN := 2
const PARTY_MAX := 4
const CLASS_WANTED := {
	Adventurer.ClassType.WARRIOR: [Quest.QuestType.SUBJUGATION, Quest.QuestType.ESCORT],
	Adventurer.ClassType.MAGE: [Quest.QuestType.SUBJUGATION],
	Adventurer.ClassType.ROGUE: [Quest.QuestType.GATHER],
	Adventurer.ClassType.PRIEST: [Quest.QuestType.ESCORT],
}

# 公开职阶（冒险者与店面同一套；名称可改）。店阶决定委托板能挂多高；升阶要过两道门槛：口碑与
# 本阶委托成绩够了，还得花钱改建——改建会实实在在记在店面上。
const RANKS := [
	{ "name": "见习", "rep_need": 0, "deeds_need": 0, "cost": 0, "perk": "——", "board": 6 },
	{ "name": "铜牌", "rep_need": 45, "deeds_need": 3, "cost": 300, "perk": "委托板扩到 8 张", "board": 8 },
	{ "name": "铁牌", "rep_need": 60, "deeds_need": 5, "cost": 650, "perk": "委托板 10 张，增设小队待命处（酒水每单 +1 G）", "board": 10 },
	{ "name": "银牌", "rep_need": 75, "deeds_need": 8, "cost": 1100, "perk": "委托板 12 张，酒菜更讲究（上酒口碑 +3）", "board": 12 },
	{ "name": "金牌", "rep_need": 90, "deeds_need": 12, "cost": 1800, "perk": "委托板 14 张，正式牌匾（客流更旺 ×0.9）", "board": 14 },
]

var money := 100
var day := 1
var hour := 0.0
var closing := false
var started := false
var report_mode := ""
var spawn_timer := 4.0
var quests: Array[Quest] = []
var adventurers: Array[Adventurer] = []
var seat_taken: Array = [null, null, null]
var selected: Adventurer = null
var pending_loot: Dictionary = {}
var pending_adv: Adventurer = null
var pending_revealed: Dictionary = {}  ## 已鉴定的线索：kind -> 文案
var pending_inspect_count := 0
var loot_btn_mode := "inspect"  ## "inspect" 验收中 / "result" 结算单
var panel_time_cost := 0.0  ## 面板操作累计的游戏分钟（关面板时推进时钟）
var pending_followups: Array = []  ## {title, due_day, mul} 上等物产触发的追加订单
var crackdown_due := -1  ## 打假委托到货日（-1 无）
var crackdown_posted := false
var fake_quiet_until := 0  ## 打假成功后假货减少到这一天
var income := {"commission": 0, "loot": 0, "drink": 0}
var rep := 50  ## 口碑 0-100，影响客流速度
var day_start_rep := 50
var stock: Dictionary = STOCK_DEFAULT.duplicate()
var restock_spent := 0
var drinks_served := 0
var overnight_quests: Array = []  ## 打烊时尚未归来、次日补结的冒险者存档（字典）
var _loaded_deep := false
var lore_unlocked: Dictionary = {}  ## id -> {level, day, source}
var lore_filter := "all"
var lore_selected := ""
var party_draft: Array[Adventurer] = []
var board_for_party := false
var _party_seq := 1
var shop_rank := 0  ## 店面职阶 0 见习 .. 4 金牌
var rank_deeds := 0  ## 本阶成功委托数（升阶成绩之一）
var regulars_state: Dictionary = {}  ## id -> 熟客状态（关系/阶段/目标/存亡）
var faction_attitude: Dictionary = { "manor": 0, "caravan": 0, "pilgrims": 0, "bandits": -1 }
var today_festival: Dictionary = {}
# 怪物攻城：铺垫 → 侦查 → 风声已明 → 守镇 → 战后。必须有预兆，不凭空砸下来。
# 第二场「远野攻势」在首场守住、冷却结束且店阶达银牌后触发，强度更高。
var siege := {
	"wave": 0,
	"active": false, "phase": "", "target_day": 0, "scout_posted": false, "scout_done": false,
	"defense_points": 0, "strength": 4, "held": false, "decided": false,
	"done": false, "cooldown_until_day": 0, "warned": false, "log": "",
	"first_held": false,
}
var siege_defenders: Array = []  ## 参与过守镇委托的熟客 id（战后结算用）
const SIEGE_WAVES := [
	{
		"name": "哥布林攻城", "prep_min": 8, "prep_max": 11, "strength": 4, "drain": 2,
		"unlock_lore": "place_goblin_camp", "unlock_day": 15, "need_tier": 1,
		"quests": [
			{ "title": "守卫镇口", "type": Quest.QuestType.SUBJUGATION, "lv": 2, "reward": 35, "points": 2, "dur": 0.6 },
			{ "title": "护卫镇口石灯", "type": Quest.QuestType.ESCORT, "lv": 1, "reward": 30, "points": 2, "dur": 0.5 },
			{ "title": "抢修镇口栅栏", "type": Quest.QuestType.GATHER, "lv": 1, "reward": 20, "points": 1, "dur": 0.4 },
			{ "title": "护送镇民进酒馆", "type": Quest.QuestType.ESCORT, "lv": 1, "reward": 20, "points": 1, "dur": 0.4 },
		],
	},
	{
		"name": "远野攻势", "prep_min": 10, "prep_max": 12, "strength": 8, "drain": 4,
		"unlock_lore": "place_far_wastes", "unlock_day": 0, "need_tier": 3,
		"quests": [
			{ "title": "守镇口·远野先锋", "type": Quest.QuestType.SUBJUGATION, "lv": 4, "reward": 90, "points": 3, "dur": 0.8 },
			{ "title": "护卫石灯·长夜", "type": Quest.QuestType.ESCORT, "lv": 3, "reward": 70, "points": 2, "dur": 0.7 },
			{ "title": "抢修外栅", "type": Quest.QuestType.GATHER, "lv": 2, "reward": 45, "points": 1, "dur": 0.5 },
			{ "title": "护送老弱进酒馆", "type": Quest.QuestType.ESCORT, "lv": 2, "reward": 45, "points": 1, "dur": 0.5 },
		],
	},
]
var game_over := false
var ending_kind := ""
var debt := 0
var debt_crisis_start := -1  ## 进入欠债危机的第一天（-1 = 未在危机中）
var fake_payback_due := -1  ## 收下假货后买主追款日（-1 无）
var fake_payback_amount := 0
var muted := false
var book_mode := false
var book_page_id := ""  ## 当前翻到的《全鉴》条目（战利品名或 cat_ 总论 id）
var manual_unlocked: Dictionary = {}  ## 已补录的《全鉴》条目：条目名 -> true
var manual_archived: Dictionary = {}  ## 留样进册的词条：条目名 -> 留样日（该页获得柜台留样比对）
var special_orders: Array = []  ## 特供清单 {item, faction, due_day}
var special_penalty_faction := ""  ## 违约的势力（3 日内其委托报酬 ×0.9）
var special_penalty_until := 0
var intel_state: Dictionary = {}  ## 见闻处置状态：id -> {sold, suppressed, stale, posted}
var notary_jobs: Array = []  ## 公证暂扣 {item, tier, fee, faction, due_day}
var notary_inspect_job: Dictionary = {}  ## 正在检验台上查验的公证件（非空 = 公证模式）
var pending_case: Dictionary = {}  ## 待拍板的熟客个案 {id, kind}
var audio_a: AudioStreamPlayer
var audio_b: AudioStreamPlayer
var audio_music: AudioStreamPlayer
var audio_flip := false
var current_music := ""
var pair_bonds: Dictionary = {}  ## 熟客两两关系："a|b" -> { "co": 组队次数, "quarrel_until": 0 }
# 第一日教学：只在新存档第 1 天生效。不做成教程关——引导全走现有日志，做完即安静。
var tutorial := {
	"active": false, "dispatch": false, "loot": false, "serve": false,
	"novice_spawned": false, "drink_spawned": false,
}
var storage: Array = []  ## 入库战利品 {name, value, day_in}
var kitchen := {"食材": 0}  ## 送厨转成的食材份数
var menu_price_tier := 1.0  ## 今日定价档 0.8/1.0/1.2/1.5
var today_menu: Array = []  ## 今日挂出的菜名
var menu_locked := false  ## 开门后菜单锁定，营业中不能改挂
var serves_done := 0  ## 累计上菜次数（熟练出餐条件之一）
var serving_adv: Adventurer = null  ## 正在服务台出餐的客人
var pending_sale_value := 0  ## 处置单上这笔战利品的市价
var recommend_for: Adventurer = null  ## 另荐模式：正在给这位冒险者推荐别的告示
var quest_ban_type := -1  ## 镇公所临时禁的委托类型（当天有效）
var quest_ban_until := 0
const NOVICE_CHANCE := 0.15  ## 过路客里新人的比例
const NOVICE_PROMOTE_WINS := 3  ## 新人转正：在你这里成功 3 次（相处到「熟了」的份上）才并入班底
const DEBT_CRISIS_LIMIT := 100  ## 欠债进入危机的门槛（进危机，不再当天判负）
const DEBT_CRISIS_DAYS := 7  ## 危机补救窗口：连续欠债超过这么多天，钥匙才被收走
const FAKE_PAYBACK_MIN := 1  ## 收下假货后买主追款的延迟（天）
const FAKE_PAYBACK_MAX := 3
# 验收处置与库房
const STORAGE_BASE := 8       ## 见习库位
const STORAGE_PER_RANK := 4   ## 每升一阶 +4
const STORAGE_CAP := 20       ## 库位上限（金牌）
const STORAGE_FEST_MUL := 1.25  ## 节庆日市价上浮
const STORAGE_DROP_DAYS := 3  ## 入库超过 N 天没卖 → 跌价
const STORAGE_DROP_MUL := 0.8
const KITCHEN_DISH := "柜台香炖"  ## 送厨食材做成的菜
const KITCHEN_DISH_PRICE := 12
# 今日菜单
const MENU_SLOTS_BASE := 3    ## 见习最多 3 道
const MENU_SLOTS_CAP := 5     ## 金牌最多 5 道
const PRICE_TIERS := [[0.8, "低价 80%"], [1.0, "标准 100%"], [1.2, "高价 120%"], [1.5, "节庆 150%"]]
const SERVE_QUICK_WINS := 10  ## 累计上菜 N 次也可熟练出餐
# 特供订单（P3）：信使提前送达的清单，到期当日打烊前用库房里的货交割
const SPECIAL_ORDER_LEAD_DAYS := [2, 3]  ## 提前天数
const SPECIAL_PAY_MUL := 1.35  ## 履约按市价上浮
const SPECIAL_PENALTY_MUL := 0.9  ## 违约后 3 日该势力委托报酬 ×0.9
const SPECIAL_PENALTY_DAYS := 3
const SPECIAL_COURIER_CHANCE := 0.3  ## 每日信使上门概率（未达上限时）
# 情报行动（P3）：见闻详情底部的处置——公开上板 / 私下卖给势力 / 压住
const INTEL_PRICE_HEARSAY := [12, 14]   ## 听闻未核的卖价区间
const INTEL_PRICE_CONFIRMED := [16, 20] ## 已核实的卖价区间
const INTEL_POST_REP := 1               ## 公开上板（共享情报）的口碑
const INTEL_STALE_CHANCE := 0.6         ## 压住后消息过时效的概率
const RUMOR_CHANCE := 0.05              ## 过路客兜售传闻的概率
const RUMOR_PRICE := [6, 10]            ## 传闻卖价区间

# 柜台公证（P3）：委托人请公会出具真/存疑/假的柜台意见
const NOTARY_CHANCE := 0.10   ## 非节日刷客里公证委托人的比例
const NOTARY_FEE := [8, 15]   ## 意见正确时的酬谢
const NOTARY_DAYS := [1, 2]   ## 暂扣天数（到期打烊自动按存疑退回）

# 熟客个案（P3）：每人每 40–60 天一件拍板，当天上门、当面了结
const CASE_CYCLE := [40, 20]  ## 周期 40 天 + 随机 0–20
# 时令酒水：对应物产见闻核实后上架；山道起雾商路断时会从菜单消失
const SEASONAL_DRINKS := {
	"月光特调": { "price": 20, "relic": "relic_moon_grass" },
	"魔蜂蜜酒": { "price": 22, "relic": "relic_dark_honey" },
}

# 节气节日：由天数推导（同月圆/起雾，不单独存档）。cycle/offset 决定落在哪天。
const FESTIVALS := [
	{ "key": "lantern", "name": "石灯祭", "cycle": 20, "offset": 0, "spawn_mul": 1.3, "drink_bonus": 1, "restock_mul": 1.0, "board_extra": 2, "rep_end": 1, "drink_patience_mul": 0.7, "rule": "今天客人等酒没那么耐心——上菜要利落。", "log": "今天是石灯祭，镇口的石灯一盏盏点了起来，路上全是人。" },
	{ "key": "spring", "name": "商路开春", "cycle": 30, "offset": 15, "spawn_mul": 1.15, "drink_bonus": 0, "restock_mul": 0.8, "board_extra": 1, "rep_end": 0, "escort_bias": 2, "quest_dur_mul": 0.85, "rule": "路上的队伍都赶着趁好天气，委托回得比平时快。", "log": "商路开春，第一批商队进了镇，护送的活也多起来。" },
	{ "key": "harvest", "name": "秋收节", "cycle": 40, "offset": 25, "spawn_mul": 1.1, "drink_bonus": 0, "restock_mul": 1.1, "board_extra": 1, "rep_end": 0, "gather_bias": 2, "meat_bonus": 3, "herb_price_mul": 1.2, "kitchen_herb_bonus": true, "rule": "采集来的草木今天在市面和厨房都更值钱。", "log": "秋收节到了，桌上的肉菜都比平时香。" },
	{ "key": "pilgrimage", "name": "巡礼团路过", "cycle": 25, "offset": 5, "spawn_mul": 1.1, "drink_bonus": 0, "restock_mul": 1.0, "board_extra": 1, "rep_end": 2, "escort_bias": 1.5, "pure_drink_chance": 0.35, "drink_patience_mul": 0.8, "rule": "巡礼的人多，座周转得快——酒要上得勤。", "log": "西望巡礼团路过渡灯镇，店里多了几张虔诚的面孔。" },
]
# 势力态度：接/推他们的委托会慢慢改变；好感影响佣金分成、招牌委托与攻城时的驰援
const FACTION_NAMES := { "manor": "河谷庄园", "caravan": "山道商队", "pilgrims": "西望巡礼团", "bandits": "断桥盗匪" }
const FACTION_BY_LORE := {
	"place_river_manor": "manor", "person_caravan": "caravan", "place_gray_pass": "caravan",
	"person_pilgrims": "pilgrims", "place_west_sanctum": "pilgrims", "place_bandit_camp": "bandits",
}
const ABSENT_LETTERS := ["我还在外面。别来找我。", "事情比想得复杂。等我消息。"]
const WOUNDED_LETTERS := ["养伤的日子有点闷，不过汤不错。", "伤口好得差不多了，过几天就回去。"]

@onready var floor_node: Node2D = $Floor
@onready var board_marker: Line2D = $Markers/BoardMarker
@onready var counter_marker: Line2D = $Markers/CounterMarker
@onready var seat_markers: Array[Line2D] = [$Markers/SeatMarker1, $Markers/SeatMarker2, $Markers/SeatMarker3]
@onready var day_label: Label = $UI/TopBar/VBox/RowTop/DayLabel
@onready var clock_label: Label = $UI/TopBar/VBox/RowTop/ClockLabel
@onready var time_bar: ProgressBar = $UI/TopBar/VBox/RowTop/TimeBar
@onready var money_label: Label = $UI/TopBar/VBox/RowTop/MoneyLabel
@onready var income_label: Label = $UI/TopBar/VBox/RowTop/IncomeLabel
@onready var rep_label: Label = $UI/TopBar/VBox/RowTop/RepLabel
@onready var stock_label: Label = $UI/TopBar/VBox/RowTop/StockLabel
@onready var board_button: Button = $UI/TopBar/VBox/RowBtns/BoardButton
@onready var stock_button: Button = $UI/TopBar/VBox/RowBtns/StockButton
@onready var lore_button: Button = $UI/TopBar/VBox/RowBtns/LoreButton
@onready var lore_panel: PanelContainer = $UI/LorePanel
@onready var lore_hint: Label = $UI/LorePanel/LoreBox/LoreHint
@onready var lore_filter_row: HBoxContainer = $UI/LorePanel/LoreBox/LoreFilter
@onready var lore_list: VBoxContainer = $UI/LorePanel/LoreBox/LoreScroll/LoreList
@onready var lore_detail: Label = $UI/LorePanel/LoreBox/LoreDetail
@onready var lore_close: Button = $UI/LorePanel/LoreBox/LoreClose
@onready var stock_panel: PanelContainer = $UI/StockPanel
@onready var stock_info: Label = $UI/StockPanel/StockBox/StockInfo
@onready var buy_ale_btn: Button = $UI/StockPanel/StockBox/BuyRow/BuyAleBtn
@onready var buy_meat_btn: Button = $UI/StockPanel/StockBox/BuyRow/BuyMeatBtn
@onready var stock_close: Button = $UI/StockPanel/StockBox/StockClose
@onready var shop_label: Label = $UI/TopBar/VBox/RowTop/ShopLabel
@onready var renov_button: Button = $UI/TopBar/VBox/RowBtns/RenovButton
@onready var renov_panel: PanelContainer = $UI/RenovPanel
@onready var renov_info: Label = $UI/RenovPanel/RenovBox/RenovInfo
@onready var renov_buy_btn: Button = $UI/RenovPanel/RenovBox/RenovBuyBtn
@onready var renov_close: Button = $UI/RenovPanel/RenovBox/RenovClose
@onready var mute_btn: Button = $UI/TopBar/VBox/RowBtns/MuteButton
@onready var dim_rect: ColorRect = $UI/Dim
@onready var log_text: RichTextLabel = $UI/BottomLog/LogText
@onready var adv_panel: PanelContainer = $UI/AdvPanel
@onready var adv_title: Label = $UI/AdvPanel/AdvBox/AdvTitle
@onready var adv_info: Label = $UI/AdvPanel/AdvBox/AdvInfo
@onready var adv_btn_board: Button = $UI/AdvPanel/AdvBox/AdvBtnBoard
@onready var adv_btn_tavern: Button = $UI/AdvPanel/AdvBox/AdvBtnTavern
@onready var adv_btn_other: Button = $UI/AdvPanel/AdvBox/AdvBtnOther
@onready var adv_btn_wait: Button = $UI/AdvPanel/AdvBox/AdvBtnWait
@onready var adv_btn_close: Button = $UI/AdvPanel/AdvBox/AdvBtnClose
@onready var board_panel: PanelContainer = $UI/BoardPanel
@onready var board_hint: Label = $UI/BoardPanel/BoardBox/BoardHint
@onready var board_list: VBoxContainer = $UI/BoardPanel/BoardBox/BoardScroll/BoardList
@onready var board_close: Button = $UI/BoardPanel/BoardBox/BoardClose
@onready var loot_panel: PanelContainer = $UI/LootPanel
@onready var loot_title: Label = $UI/LootPanel/LootBox/LootTitle
@onready var loot_say: Label = $UI/LootPanel/LootBox/LootRow/LootSide/LootSay
@onready var loot_desc: Label = $UI/LootPanel/LootBox/LootRow/LootSide/LootDesc
@onready var loot_btn: Button = $UI/LootPanel/LootBox/LootBtn
@onready var loot_close: Button = $UI/LootPanel/LootBox/LootClose
@onready var loot_view: LootInspectView = $UI/LootPanel/LootBox/LootRow/LootView
@onready var book_page: RichTextLabel = $UI/LootPanel/LootBox/LootRow/LootSide/BookPage
@onready var scale_btn: Button = $UI/LootPanel/LootBox/LootTools/ScaleBtn
@onready var lens_btn: Button = $UI/LootPanel/LootBox/LootTools/LensBtn
@onready var flame_btn: Button = $UI/LootPanel/LootBox/LootTools/FlameBtn
@onready var manual_btn: Button = $UI/LootPanel/LootBox/LootTools/ManualBtn
@onready var loot_tools: HBoxContainer = $UI/LootPanel/LootBox/LootTools
@onready var result_row: HBoxContainer = $UI/LootPanel/LootBox/ResultRow
@onready var dispose_sell_btn: Button = $UI/LootPanel/LootBox/ResultRow/SellBtn
@onready var dispose_store_btn: Button = $UI/LootPanel/LootBox/ResultRow/StoreBtn
@onready var dispose_kitchen_btn: Button = $UI/LootPanel/LootBox/ResultRow/KitchenBtn
@onready var dispose_archive_btn: Button = $UI/LootPanel/LootBox/ResultRow/ArchiveBtn
@onready var storage_info: Label = $UI/StockPanel/StockBox/StorageInfo
@onready var storage_list: VBoxContainer = $UI/StockPanel/StockBox/StorageScroll/StorageList
@onready var menu_panel: PanelContainer = $UI/MenuPanel
@onready var menu_list: VBoxContainer = $UI/MenuPanel/MenuBox/MenuScroll/MenuList
@onready var menu_materials: Label = $UI/MenuPanel/MenuBox/MenuMaterials
@onready var menu_price_row: HBoxContainer = $UI/MenuPanel/MenuBox/PriceRow
@onready var menu_close_btn: Button = $UI/MenuPanel/MenuBox/MenuCloseBtn
@onready var intel_post_btn: Button = $UI/LorePanel/LoreBox/IntelActionRow/IntelPostBtn
@onready var intel_sell_btn: Button = $UI/LorePanel/LoreBox/IntelActionRow/IntelSellBtn
@onready var intel_hold_btn: Button = $UI/LorePanel/LoreBox/IntelActionRow/IntelHoldBtn
@onready var report_menu_btn: Button = $UI/ReportPanel/ReportBox/ReportMenuRow/ReportMenuBtn
@onready var service_panel: PanelContainer = $UI/ServicePanel
@onready var service_view: TavernServiceView = $UI/ServicePanel/ServiceBox/ServiceRow/ServiceView
@onready var service_title: Label = $UI/ServicePanel/ServiceBox/ServiceTitle
@onready var service_hint: Label = $UI/ServicePanel/ServiceBox/ServiceHint
@onready var pour_btn: Button = $UI/ServicePanel/ServiceBox/ServiceBtns/PourBtn
@onready var flip_btn: Button = $UI/ServicePanel/ServiceBox/ServiceBtns/FlipBtn
@onready var serve_btn: Button = $UI/ServicePanel/ServiceBox/ServiceBtns/ServeBtn
@onready var quick_serve_btn: Button = $UI/ServicePanel/ServiceBox/ServiceBtns/QuickServeBtn
@onready var service_back_btn: Button = $UI/ServicePanel/ServiceBox/ServiceBtns/ServiceBackBtn
@onready var report_panel: PanelContainer = $UI/ReportPanel
@onready var report_title: Label = $UI/ReportPanel/ReportBox/ReportTitle
@onready var report_body: Label = $UI/ReportPanel/ReportBox/ReportBody
@onready var report_btn: Button = $UI/ReportPanel/ReportBox/ReportBtn


func _ready() -> void:
	randomize()
	var th := UITheme.make_theme()
	for c in $UI.get_children():
		if c is Control:
			c.theme = th
	$UI.process_mode = Node.PROCESS_MODE_ALWAYS
	board_button.pressed.connect(func(): open_board(null))
	board_close.pressed.connect(func():
		board_panel.hide()
		expanded_quest = null
		recommend_for = null
		selected = null
		board_for_party = false
	)
	adv_btn_board.pressed.connect(func():
		if not pending_case.is_empty() and selected != null and is_instance_valid(selected) and selected.is_regular and str(selected.regular_id) == str(pending_case.get("id", "")):
			_case_decide({"grell_solo": "stamp", "mira_pick": "mira", "quille_prove": "accept"}.get(str(pending_case.get("kind", "")), ""))
			adv_panel.hide()
			selected = null
			return
		if selected != null and bool(selected.notary):
			var who := selected
			adv_panel.hide()
			_accept_notary(who)
		elif selected != null:
			adv_panel.hide()
			open_board(selected, true)
	)
	adv_btn_other.pressed.connect(func():
		if not pending_case.is_empty() and selected != null and is_instance_valid(selected) and selected.is_regular and str(selected.regular_id) == str(pending_case.get("id", "")):
			_case_decide({"grell_solo": "convince", "mira_pick": "other"}.get(str(pending_case.get("kind", "")), ""))
			adv_panel.hide()
			selected = null
			return
		if selected != null and is_instance_valid(selected) and str(selected.carries_rumor) != "":
			_buy_rumor(selected)
		else:
			_start_recommend()
	)
	adv_btn_wait.pressed.connect(func():
		if not pending_case.is_empty() and selected != null and is_instance_valid(selected) and selected.is_regular and str(selected.regular_id) == str(pending_case.get("id", "")):
			_case_decide("defer")
			adv_panel.hide()
			selected = null
			return
		_defer_visit()
	)
	loot_btn.pressed.connect(_on_loot_accept)
	loot_close.pressed.connect(_on_loot_reject)
	dispose_sell_btn.pressed.connect(_dispose_sell)
	dispose_store_btn.pressed.connect(_dispose_store)
	dispose_kitchen_btn.pressed.connect(_dispose_kitchen)
	dispose_archive_btn.pressed.connect(_dispose_archive)
	report_menu_btn.pressed.connect(open_menu_panel)
	menu_close_btn.pressed.connect(func(): menu_panel.hide())
	intel_post_btn.pressed.connect(func(): _intel_act("post"))
	intel_sell_btn.pressed.connect(func(): _intel_act("sell"))
	intel_hold_btn.pressed.connect(func(): _intel_act("hold"))
	scale_btn.pressed.connect(func(): loot_view.weigh())
	lens_btn.pressed.connect(func(): loot_view.toggle_lens())
	manual_btn.pressed.connect(toggle_book)
	flame_btn.button_down.connect(func(): loot_view.start_flame())
	flame_btn.button_up.connect(func(): loot_view.stop_flame())
	loot_view.inspected.connect(_on_view_inspected)
	pour_btn.button_down.connect(func(): service_view.start_pour())
	pour_btn.button_up.connect(func(): service_view.stop_pour())
	flip_btn.pressed.connect(func(): service_view.flip_meat())
	serve_btn.pressed.connect(func(): _on_service_prepared(service_view.evaluate()))
	quick_serve_btn.pressed.connect(func(): _on_service_prepared("good"))
	service_back_btn.pressed.connect(_back_out_service)
	report_btn.pressed.connect(_on_report_btn)
	stock_button.pressed.connect(open_stock_panel)
	lore_button.pressed.connect(open_lore_panel)
	lore_close.pressed.connect(func(): lore_panel.hide())
	_build_lore_filters()
	stock_close.pressed.connect(func(): stock_panel.hide())
	buy_ale_btn.pressed.connect(func(): buy_stock("麦酒"))
	buy_meat_btn.pressed.connect(func(): buy_stock("烤肉"))
	renov_button.pressed.connect(open_renov_panel)
	renov_close.pressed.connect(func(): renov_panel.hide())
	renov_buy_btn.pressed.connect(buy_shop_renov)
	mute_btn.pressed.connect(toggle_mute)
	book_page.meta_clicked.connect(func(meta: Variant) -> void:
		book_page_id = str(meta)
		book_page.text = _book_page_text()
	)
	audio_a = AudioStreamPlayer.new()
	audio_b = AudioStreamPlayer.new()
	audio_music = AudioStreamPlayer.new()
	add_child(audio_a)
	add_child(audio_b)
	add_child(audio_music)
	audio_flip = false
	current_music = ""
	load_game()
	if not _loaded_deep:
		# 无档（或浅档）：初始化开局状态——委托板、见闻、默认菜单、第一日教学
		_refill_opening_board()
		ensure_starting_lore(true)
		tutorial = { "active": true, "dispatch": false, "loot": false, "serve": false,
			"novice_spawned": false, "drink_spawned": false }
		today_menu = ["麦酒", "烤肉", KITCHEN_DISH]
	ensure_regulars_state()
	_show_startup_panel()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()


func _show_startup_panel() -> void:
	if game_over:
		show_ending(ending_kind)
		return
	if report_mode == "report" or (closing and adventurers.is_empty()):
		show_report()
		return
	if closing:
		log_line("打烊尚未结束，正在送走店里剩下的客人……")
		return
	show_opening()


## 开店卡：第 1 天教学短卡；第 2 天起只写当天要办的事
func show_opening() -> void:
	report_mode = "opening"
	# 营业中读档=欢迎回来；夜结后的开店卡（hour==0）即使有待补结也是"开店准备"
	var mid_day := _loaded_deep and hour > 0.01
	if mid_day:
		report_title.text = "📜 欢迎回来 — 第 %d 天" % day
		var weather := WorldLore.day_banner(day, world_flags())
		report_body.text = "现在是 %s（%s）。店里的客人、委托板和尚未结算的委托都会按离开时的进度继续。\n\n未在打烊前归来的委托，会在开门后补结。" % [clock_str(), weather]
		report_btn.text = "🔔 继续营业"
		report_menu_btn.visible = false
		report_panel.show()
		return
	if day == 1 and bool(tutorial.get("active", false)):
		# 第一天：两三句，看完就开门；不露菜单入口
		report_title.text = "📜 公会前台 — 第一天"
		report_body.text = "第一天，慢一点：看看告示给人派活，收一次货，照顾一下座位上的客人。\n\n%s\n20:00 打烊。祝生意兴隆！" % CLASS_TIPS
	else:
		# 第 2 天起：只写当天要办的事（路况 / 补结 / 节庆 / 特供 / 公证）
		report_title.text = "📜 第 %d 天 · 开店准备" % day
		var lines2 := PackedStringArray()
		lines2.append(WorldLore.day_banner(day, world_flags()))
		if not overnight_quests.is_empty():
			lines2.append("夜里还有 %d 项委托未归——点「开始营业」后立刻补结。" % overnight_quests.size())
		if today_festival.has("name"):
			var ftxt := "今日节庆：%s" % str(today_festival["name"])
			if today_festival.has("rule"):
				ftxt += "（%s）" % str(today_festival["rule"])
			lines2.append(ftxt)
		for so in special_orders:
			var left := int(so["due_day"]) - day
			lines2.append("特供：%s要【%s】——%s" % [
				str(FACTION_NAMES[so["faction"]]), str(so["item"]),
				"今天到期，打烊前交割" if left <= 0 else "还差 %d 天" % left,
			])
		for nj in notary_jobs:
			lines2.append("公证：暂扣的【%s】%s出意见" % [
				str(nj["item"]),
				"今天须" if day >= int(nj["due_day"]) else "第 %d 天前" % int(nj["due_day"]),
			])
		report_body.text = "\n".join(lines2)
	report_btn.text = "🔔 开始营业"
	report_menu_btn.visible = not menu_locked and not (day == 1 and bool(tutorial.get("active", false)))
	report_panel.show()


func _on_report_btn() -> void:
	report_panel.hide()
	if game_over:
		reset_save()
		return
	if report_mode == "opening":
		started = true
		menu_locked = true  # 开门后今日菜单锁定
		report_menu_btn.visible = false
		log_line("[color=#e0b354]第 %d 天，公会开门营业！[/color]" % day)
		play_sfx("day")
		# 夜间补结：玩家看过开店卡、点下开门后才结算
		if not overnight_quests.is_empty():
			settle_overnight()
		elif hour <= 0.01 and day == 1:
			log_line("点击排队的冒险者，为他们派发委托。")
		if hour <= 0.01:
			_announce_world()
		save_game()
	elif report_mode == "report":
		new_day()


func _process(delta: float) -> void:
	if not started:
		return
	_blink_markers()
	if not closing:
		hour += delta / SECONDS_PER_HOUR
		if hour >= HOURS_OPEN:
			start_closing()
		else:
			if hour < HOURS_OPEN - 1.5 and not (siege["active"] and day == int(siege["target_day"])):
				spawn_timer -= delta
				if spawn_timer <= 0.0:
					spawn_adventurer()
					# 口碑越高客人来得越勤；节气节日与金牌牌匾再乘各自系数
					spawn_timer = randf_range(6.0, 13.0) * lerpf(1.5, 0.55, rep / 100.0) \
						* (0.9 if shop_rank >= 4 else 1.0) \
						* float(today_festival.get("spawn_mul", 1.0)) \
						* (1.3 if debt_crisis_start >= 0 else 1.0)  # 欠债危机：客人绕着走
			if quests.size() < board_max() + int(today_festival.get("board_extra", 0)) and randf() < delta * 0.10:
				quests.append(Quest.generate(max_level(), world_flags()))
				if board_panel.visible:
					rebuild_board_list()
		_tutorial_tick()
		for a in adventurers.duplicate():
			if a.state == Adventurer.State.ON_QUEST and hour >= a.return_hour:
				quest_return(a)
	update_hud()


## 第一日教学的后半段：下午保证来一位要酒的客人
func _tutorial_tick() -> void:
	if not bool(tutorial.get("active", false)) or bool(tutorial.get("serve", false)):
		return
	if bool(tutorial.get("dispatch", false)) and hour >= 12.5 and not bool(tutorial.get("drink_spawned", false)):
		var waiting := adventurers.any(func(a: Adventurer) -> bool: return a.state == Adventurer.State.WAIT_DRINK)
		if not waiting and free_seat() >= 0:
			tutorial["drink_spawned"] = true
			drink_spawn_request = true

var drink_spawn_request := false  ## 教学标记：下一次刷客改为纯喝酒客人


func _blink_markers() -> void:
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.005)
	board_marker.modulate = Color(1, 1, 1, 0.8)
	var has_delivery := adventurers.any(func(a: Adventurer) -> bool: return a.state == Adventurer.State.DELIVER)
	counter_marker.visible = has_delivery
	counter_marker.modulate = Color(1, 1, 1, pulse)
	for i in seat_markers.size():
		var s = seat_taken[i]
		seat_markers[i].visible = s != null and is_instance_valid(s) and s.state == Adventurer.State.WAIT_DRINK
		seat_markers[i].modulate = Color(1, 1, 1, pulse)


func max_level() -> int:
	# 店阶是委托板等级的唯一上限；口碑只影响客流、抽查、定价空间
	return shop_rank + 1


func board_max() -> int:
	# 像样的委托板随店面职阶一起升级
	return int(RANKS[shop_rank]["board"])


func rank_name_for_level(lv: int) -> String:
	return str(RANKS[clampi(lv - 1, 0, RANKS.size() - 1)]["name"])


## 熟客的点名意向：def 里 wanted 字符串 → 委托类型
func _wanted_from_def(def: Dictionary) -> int:
	match str(def.get("wanted", "")):
		"subjugation":
			return Quest.QuestType.SUBJUGATION
		"gather":
			return Quest.QuestType.GATHER
		"escort":
			return Quest.QuestType.ESCORT
		_:
			return -1


## 熟客盯上的那张告示（先找带 TA 在意的地名的，再退而求同类）
func _quest_type_word(t: int) -> String:
	match t:
		Quest.QuestType.SUBJUGATION:
			return "讨伐"
		Quest.QuestType.GATHER:
			return "采集"
		Quest.QuestType.ESCORT:
			return "护送"
	return "委托"


func _eyeing_quest(a: Adventurer) -> Quest:
	var def: Dictionary = Regulars.def(a.regular_id) if a.is_regular else {}
	var words: Array = def.get("pet_words", [])
	var fallback: Quest = null
	for q in quests:
		if bool(q.defense) or q.rescue_for != "":
			continue
		if int(q.type) != int(a.wanted_type):
			continue
		for w in words:
			if str(q.title).contains(str(w)):
				return q
		if fallback == null:
			fallback = q
	return fallback


## 公开称呼：职阶 + 职类（如「铜牌战士」），用于日志与面板，不泄露姓名
func rank_class(a: Adventurer) -> String:
	return "%s%s" % [rank_name_for_level(a.level), a.class_name_str()]


func rep_title() -> String:
	if rep < 30:
		return "无名小馆"
	elif rep < 55:
		return "街边小馆"
	elif rep < 80:
		return "小有名气"
	return "远近闻名"


func add_rep(v: int) -> void:
	if v == 0:
		return
	rep = clampi(rep + v, 0, 100)
	if v > 0:
		log_line("★口碑 +%d（%d · %s）" % [v, rep, rep_title()])
	else:
		log_line("[color=#c97a63]★口碑 %d（%d · %s）[/color]" % [v, rep, rep_title()])


func clock_str() -> String:
	var h := 10.0 + hour
	return "%d:%02d" % [int(h), int(hour * 60.0) % 60]


func total_income() -> int:
	return income["commission"] + income["loot"] + income["drink"]


func update_hud() -> void:
	# 顶栏只留最关键的数字；月圆/起雾等路况写在开门日志与委托板提示里
	var weather := ""
	var flags: Dictionary = world_flags()
	if bool(flags.get("full_moon", false)):
		weather = " · 月圆"
	elif bool(flags.get("pass_fog", false)):
		weather = " · 山道起雾"
	day_label.text = "第 %d 天%s" % [day, weather]
	clock_label.text = clock_str()
	time_bar.value = minf(hour, HOURS_OPEN)
	if debt_crisis_start >= 0:
		money_label.text = "💰 %d G · 欠债，还 %d 天" % [money, maxi(1, DEBT_CRISIS_DAYS - (day - debt_crisis_start))]
	else:
		money_label.text = "💰 %d G" % money
	income_label.text = "今日 +%d G" % total_income()
	rep_label.text = "★ %d %s" % [rep, rep_title()]
	stock_label.text = "🍺%d 🍖%d" % [stock["麦酒"], stock["烤肉"]]
	shop_label.text = "🏛 %s" % str(RANKS[shop_rank]["name"])
	# 模态面板（委托板/验收/日结）打开时压暗店堂
	if dim_rect != null:
		dim_rect.visible = board_panel.visible or loot_panel.visible or report_panel.visible 			or service_panel.visible or menu_panel.visible or stock_panel.visible 			or lore_panel.visible or renov_panel.visible
	_update_music()
	if renov_panel != null and renov_panel.visible:
		refresh_renov_ui()
	_refresh_lore_button()


func _update_music() -> void:
	# 随情境换曲：普通营业 / 节庆 / 攻城与风声已明；静音时停曲
	var track := "tavern"
	if muted or game_over:
		track = ""
	elif bool(siege["active"]) and (int(siege["target_day"]) - day <= 2 or siege["phase"] == "siege"):
		track = "siege"
	elif today_festival.has("name"):
		track = "festival"
	if track == current_music:
		return
	current_music = track
	if track == "":
		audio_music.stop()
		return
	audio_music.stream = TavernMusic.get_stream(track)
	audio_music.play()


func gold(v: int) -> String:
	return "[color=#e0b354]+%d G[/color]" % v


func log_line(text: String) -> void:
	log_text.append_text("[color=#8a7a5f]%s[/color]  %s\n" % [clock_str(), text])


func success_rate(a: Adventurer, q: Quest) -> float:
	return Quest.party_success_rate([a], q)


func dispatch_members() -> Array:
	if board_for_party:
		# 自发组队的小队：队长在前台，队员在待命处
		if selected != null and is_instance_valid(selected) and selected.party_id != "" and selected.is_party_leader:
			var out: Array = [selected]
			out.append_array(_party_mates(selected))
			return out
		var live: Array = []
		for a in party_draft:
			if is_instance_valid(a) and (a.state == Adventurer.State.QUEUEING or a.state == Adventurer.State.WAIT_PARTY or a.state == Adventurer.State.FORMED_READY):
				live.append(a)
		return live
	if selected != null and is_instance_valid(selected):
		# 想组队的客人不接受单人派单（等队友位凑满会整队来）
		if selected.party_intent == Adventurer.PartyIntent.SEEK and selected.party_id == "" and selected.state != Adventurer.State.FORMED_READY:
			return []
		return [selected]
	return []


# ---------- 冒险者流 ----------

func spawn_adventurer(force_regular_id := "") -> void:
	var a := Adventurer.new()
	a.setup(max_level())
	# 熟客班底：约四成刷客会是熟面孔（能被认出、有关系和目标）；其余是过路客
	var reg: Dictionary = _eligible_regular(force_regular_id)
	# 第一日教学：上午的第一位来客固定是一位新人，问"今天有什么活"
	var tutorial_novice := false
	if bool(tutorial.get("active", false)) and not bool(tutorial.get("dispatch", false)) and not bool(tutorial.get("novice_spawned", false)) and force_regular_id == "":
		tutorial["novice_spawned"] = true
		tutorial_novice = true
		reg = {}
		a.novice = true
		a.level = 1
		a.power = a.level * 8 + randi_range(0, 4) + Adventurer.CLASS_POWER[a.class_type]
		a.party_intent = Adventurer.PartyIntent.SOLO
		a.drink_only = false
	if bool(tutorial.get("active", false)):
		a.patience_seconds *= 1.6  # 第一天时间压力更松
	if drink_spawn_request:
		drink_spawn_request = false
		a.drink_only = true
		a.party_intent = Adventurer.PartyIntent.SOLO
	if not reg.is_empty():
		# 熟客走 setup_as_regular：名字/职业/等级/意向/关系阶段一次到位
		a.setup_as_regular(reg, regulars_state.get(str(reg["id"]), {}))
		a.regular_stage = Regulars.stage_for(int(regulars_state.get(str(reg["id"]), {}).get("rel", 0)))
		var wt := _wanted_from_def(reg)
		if wt >= 0:
			a.wanted_type = wt  # 熟客点名自己想接的类型（格雷讨伐/米拉护送/雀儿采集）
	a.position = SPAWN_POS
	if not a.is_regular and not tutorial_novice:
		var drink_chance := float(today_festival.get("pure_drink_chance", 0.2))
		# 新人出道：第一次来接委托的年轻人
		if randf() < NOVICE_CHANCE:
			a.novice = true
			a.level = 1
			a.power = a.level * 8 + randi_range(0, 4) + Adventurer.CLASS_POWER[a.class_type]
			a.party_intent = Adventurer.PartyIntent.SEEK
		# 纯喝酒型：不接委托，进门直奔酒馆
		elif randf() < drink_chance:
			a.drink_only = true
			a.party_intent = Adventurer.PartyIntent.SOLO
		# 过路客兜售传闻：花钱买一条还没记下的见闻（记为 hearsay）
		elif randf() < RUMOR_CHANCE:
			var unknown: Array = []
			for e2 in WorldLore.ENTRIES:
				if not lore_unlocked.has(str(e2["id"])):
					unknown.append(str(e2["id"]))
			if not unknown.is_empty():
				a.carries_rumor = unknown[randi_range(0, unknown.size() - 1)]
				a.rumor_price = randi_range(RUMOR_PRICE[0], RUMOR_PRICE[1])
		# 公证委托人：带一件物品请公会出具柜台意见（非节日日）
		elif not today_festival.has("name") and randf() < NOTARY_CHANCE:
			a.notary = true
			a.party_intent = Adventurer.PartyIntent.SOLO
			var pool3: Array = []
			for e3 in AppraisalManual.ENTRIES:
				pool3.append(str(e3["name"]))
			a.notary_item = pool3[randi_range(0, pool3.size() - 1)]
			var r3 := randf()
			a.notary_tier = "fake" if r3 < 0.15 else ("inferior" if r3 < 0.5 else ("common" if r3 < 0.9 else "fine"))
			a.notary_fee = randi_range(NOTARY_FEE[0], NOTARY_FEE[1])
			a.notary_faction = ["manor", "caravan", "pilgrims"][randi_range(0, 2)]
	# 等队友者按职业倾向锁定想接的委托类型
	if a.party_intent == Adventurer.PartyIntent.SEEK and not a.drink_only:
		var pool: Array = CLASS_WANTED[a.class_type]
		a.wanted_type = pool[randi_range(0, pool.size() - 1)]
	floor_node.add_child(a)
	a.arrived.connect(_on_adv_arrived.bind(a))
	a.patience_out.connect(_on_adv_impatient.bind(a))
	var qsize := _queue_count()
	adventurers.append(a)
	var wi := free_wait_slot()
	if not a.drink_only and a.party_intent == Adventurer.PartyIntent.SEEK and wi >= 0 and not bool(tutorial.get("active", false)):
		# 想组队：去等待队友位，不进排队（不会被误派单），等同类凑队后一起到前台
		a.state = Adventurer.State.WAIT_PARTY
		a.queue_index = -1
		wait_taken[wi] = a
		a.move_to(WAIT_SLOTS[wi])
	elif qsize < QUEUE_CAPACITY or a.drink_only:
		a.state = Adventurer.State.ENTERING
		a.queue_index = qsize
		a.move_to(QUEUE_SLOTS[mini(qsize, QUEUE_SLOTS.size() - 1)])
	elif free_seat() >= 0:
		send_to_tavern(a, "pure")
		log_line("队伍已满，一位%s（%s）先进酒馆歇脚。" % [rank_class(a), a.intent_name()])
	else:
		log_line("[color=#c97a63]队伍和酒馆都满了，一位%s转身离去。[/color]" % rank_class(a))
		add_rep(-2)
		leave(a)
	save_game()



func _queue_count() -> int:
	var n := 0
	for a in adventurers:
		if a.state == Adventurer.State.ENTERING or a.state == Adventurer.State.QUEUEING:
			n += 1
	return n


func free_seat() -> int:
	for i in seat_taken.size():
		var s = seat_taken[i]
		if s == null or not is_instance_valid(s):
			return i
	return -1


func send_to_tavern(a: Adventurer, purpose := "wait") -> bool:
	var i := free_seat()
	if i < 0:
		return false
	seat_taken[i] = a
	a.seat_index = i
	a.queue_index = -1
	a.stop_patience()
	a.bubble = ""
	a.tavern_purpose = purpose
	if purpose == "wait":
		a.taverned = true
	a.state = Adventurer.State.TO_TAVERN
	# 坐姿：缩小+面朝桌子，路径先走到凳前地板再跳上凳面
	a.size_scale = SIT_SCALE
	a._facing = -1.0 if i == 1 else 1.0
	a.move_path([Vector2(SEATS[i].x, TAVERN_FLOOR_Y), SEATS[i]])
	return true


func _on_adv_arrived(a: Adventurer) -> void:
	match a.state:
		Adventurer.State.ENTERING:
			if a.drink_only:
				if free_seat() >= 0:
					send_to_tavern(a, "pure")
					log_line("一位%s进门直奔酒馆：「来一杯！」" % rank_class(a))
					save_game()
				else:
					log_line("酒馆坐满了，一位%s到别处喝去了。" % rank_class(a))
					leave(a)
				return
			a.state = Adventurer.State.QUEUEING
			a.start_patience()
			# 第一日教学：第一位新人不催 patience，问一句"今天有什么活"
			if bool(tutorial.get("active", false)) and not bool(tutorial.get("dispatch", false)) and bool(a.novice):
				a.stop_patience()
				log_line("[color=#e0b354]一位新人%s在告示前打量：「今天有什么活？」[/color]" % a.class_name_str())
				log_line("点他，再打开委托板挑一张告示盖章派出。")
			if a.is_regular:
				var st: Dictionary = regulars_state.get(a.regular_id, {})
				var stage := Regulars.stage_for(int(st.get("rel", 0)))
				if not bool(st.get("met", false)):
					st["met"] = true
					log_line("[color=#e0b354]%s[/color]" % Regulars.hello_line(a.regular_id, stage))
					unlock_lore(Regulars.lore_id(a.regular_id), "confirmed", "熟客上门")
				elif bool(st.get("was_wounded", false)):
					st["was_wounded"] = false
					a.set_wounded_look(false)
					log_line("%s 活动了一下肩膀：「伤总算好了。」又站回了队伍里。" % a.adv_name)
				else:
					# 初次问候之后名字已经报过，之后只写称呼与意向
					log_line("%s（%s）又来了。" % [rank_class(a), a.intent_name()])
			elif bool(a.notary):
				log_line("一位%s捧着用布包好的物件走进来：「麻烦掌柜掌个眼，出个柜台意见——%d G 酬谢。」" % [
					rank_class(a), int(a.notary_fee),
				])
			elif str(a.carries_rumor) != "":
				var re2: Dictionary = WorldLore.entry(str(a.carries_rumor))
				log_line("一位%s凑到柜台边压低声音：「我知道些「%s」的事……%d G，我就说给你听。」" % [
					rank_class(a), str(re2.get("title", "远处")), int(a.rumor_price),
				])
			else:
				log_line("一位%s（%s）来到柜台前排队。" % [rank_class(a), a.intent_name()])
			if a.state == Adventurer.State.WAIT_PARTY:
				log_line("一位%s在等待队友位坐下——想凑一支%s小队。" % [rank_class(a), _quest_type_word(int(a.wanted_type))])
			# 带意向的来客：进门就找板上看中的告示（日志只写职阶称呼，不泄露姓名）
			if int(a.wanted_type) >= 0 and not a.drink_only and a.state == Adventurer.State.QUEUEING:
				var eye: Quest = _eyeing_quest(a)
				if eye != null:
					log_line("这位%s进门就盯着【%s】的告示看。" % [rank_class(a), eye.title])
				else:
					log_line("这位%s扫了一眼委托板，好像没找到想接的活。" % rank_class(a))
			_try_form_parties()
			save_game()
		Adventurer.State.DEPARTING:
			a.visible = false
			a.state = Adventurer.State.ON_QUEST
			save_game()
		Adventurer.State.RETURNING:
			a.state = Adventurer.State.DELIVER
			a.bubble = "quest"
			a.start_patience(45.0)
			log_line("%s 完成了【%s】，在前台等待验收。" % [_party_log_name(a), a.assigned_quest.title])
			save_game()
		Adventurer.State.TO_TAVERN:
			a.state = Adventurer.State.SEATED
			var tw := create_tween()
			tw.tween_interval(randf_range(1.2, 3.0))
			tw.tween_callback(func(): _place_order(a))
			save_game()
		Adventurer.State.RETURN_TO_QUEUE:
			a.visible = true
			a.queue_index = _queue_count()
			a.state = Adventurer.State.QUEUEING
			a.start_patience()
			log_line("这位客人喝完一杯，回到队伍继续等委托。")
			_reflow_queue()
			_try_form_parties()
			save_game()
		Adventurer.State.FORMED_READY:
			pass
		Adventurer.State.LEAVING:
			_remove(a)
			_reflow_queue()
			save_game()


## 今日可选的菜品目录（含材料来源）；山道雾照旧掐掉时令酒
func menu_catalog() -> Array:
	var catalog: Array = [
		{ "name": "麦酒", "price": 8, "src": "酒水库存" },
		{ "name": "烤肉", "price": 15, "src": "酒水库存" },
		{ "name": KITCHEN_DISH, "price": KITCHEN_DISH_PRICE, "src": "厨房食材" },
	]
	var fog: bool = world_flags().get("pass_fog", false)
	for key in SEASONAL_DRINKS.keys():
		var sd: Dictionary = SEASONAL_DRINKS[key]
		if not fog and WorldLore.level_rank(WorldLore.known_level(lore_unlocked, str(sd["relic"]))) >= WorldLore.level_rank("confirmed"):
			catalog.append({ "name": key, "price": int(sd["price"]), "src": "时令" })
	return catalog


func menu_slots() -> int:
	return clampi(MENU_SLOTS_BASE + shop_rank, MENU_SLOTS_BASE, MENU_SLOTS_CAP)


## 开门前默认菜单：按目录顺序挂满槽位
func default_menu() -> Array:
	var names: Array = []
	for d in menu_catalog():
		if names.size() >= menu_slots():
			break
		names.append(str(d["name"]))
	return names


func dish_ready(dname: String) -> bool:
	if dname == KITCHEN_DISH:
		return int(kitchen.get("食材", 0)) > 0
	if stock.has(dname):
		return int(stock[dname]) > 0
	return true  # 时令酒不受库存/材料限制（见闻核实即供）


## 开门前的菜单卡片
func open_menu_panel() -> void:
	rebuild_menu_list()
	menu_panel.show()


func rebuild_menu_list() -> void:
	for c in menu_list.get_children():
		c.queue_free()
	for d in menu_catalog():
		var chk := CheckButton.new()
		chk.text = "%s · %d G（%s）" % [str(d["name"]), int(d["price"]), str(d["src"])]
		chk.button_pressed = today_menu.has(str(d["name"]))
		chk.disabled = menu_locked
		chk.pressed.connect(func():
			if menu_locked:
				return
			if chk.button_pressed:
				if today_menu.size() >= menu_slots():
					chk.button_pressed = false
					log_line("[color=#c97a63]今天的灶就 %d 个位置——先撤一道才能挂新的。[/color]" % menu_slots())
					return
				today_menu.append(str(d["name"]))
			else:
				today_menu.erase(str(d["name"]))
			save_game()
		)
		menu_list.add_child(chk)
	var stock_note := "酒水库存：🍺麦酒 %d · 🍖烤肉 %d　|　厨房食材：%d 份" % [
		int(stock["麦酒"]), int(stock["烤肉"]), int(kitchen.get("食材", 0)),
	]
	menu_materials.text = stock_note + "
定价只影响每单收入（高价单笔多收、低价薄利多销）；开门后不能改挂、不能改价。"
	# 定价档按钮
	for i in menu_price_row.get_children():
		i.queue_free()
	for tier in PRICE_TIERS:
		var b := Button.new()
		var festival_tier: bool = float(tier[0]) >= 1.5
		b.text = str(tier[1])
		b.disabled = menu_locked or (festival_tier and not today_festival.has("name"))
		if is_equal_approx(float(tier[0]), menu_price_tier):
			b.add_theme_stylebox_override("normal", UITheme.button_box(Color(0.58, 0.40, 0.16, 0.98)))
		b.pressed.connect(func():
			if menu_locked:
				return
			menu_price_tier = float(tier[0])
			log_line("今日定价：%s。" % str(tier[1]))
			rebuild_menu_list()
			save_game()
		)
		menu_price_row.add_child(b)


func available_drinks() -> Array:
	var menu: Array = []
	for d in DRINKS:
		menu.append({ "name": d[0], "price": d[1] })
	var fog: bool = world_flags().get("pass_fog", false)
	for key in SEASONAL_DRINKS.keys():
		var s: Dictionary = SEASONAL_DRINKS[key]
		# 时令酒水：物产见闻核实后上架；山道起雾商路断时会从菜单消失
		if not fog and WorldLore.level_rank(WorldLore.known_level(lore_unlocked, str(s["relic"]))) >= WorldLore.level_rank("confirmed"):
			menu.append({ "name": key, "price": int(s["price"]) })
	return menu


func _place_order(a: Adventurer) -> void:
	if closing or not is_instance_valid(a) or a.state != Adventurer.State.SEATED:
		return
	var menu: Array = available_drinks()
	# 只点今日挂出的菜；全没挂时退回目录，避免 deadlock
	var on_menu: Array = menu.filter(func(d: Dictionary) -> bool: return today_menu.has(str(d["name"])) and dish_ready(str(d["name"])))
	if not on_menu.is_empty():
		menu = on_menu
	elif not today_menu.is_empty():
		log_line("今日菜单上的菜都做不出来——客人只好点别的。")
	var d: Dictionary = menu[randi_range(0, menu.size() - 1)]
	a.order_name = str(d["name"])
	a.order_price = int(d["price"])
	a.state = Adventurer.State.WAIT_DRINK
	a.bubble = "beer"
	if bool(tutorial.get("active", false)) and not bool(tutorial.get("serve", false)):
		a.start_patience(600.0)  # 教学期等酒不催
		log_line("座位上有客人等酒——点他，上一次餐。")
	else:
		a.start_patience(38.0 * float(today_festival.get("drink_patience_mul", 1.0)))
	log_line("座位上的%s点了一份%s。" % [rank_class(a), a.order_name])
	save_game()


## 点了餐的客人：打开服务台（亲手上菜），完成后 _complete_serve 结账
func _serve_drink(a: Adventurer) -> void:
	if not dish_ready(a.order_name):
		play_sfx("bad")
		add_rep(-3)
		log_line("[color=#c97a63]客人想要的%s暂时做不出来！快去【🛒 进货】补货或送些食材进厨房。[/color]" % a.order_name)
		return
	if serving_adv != null and is_instance_valid(serving_adv):
		return  # 服务台一次只做一份
	serving_adv = a
	a.stop_patience()
	var kind := "ale"
	if a.order_name == "烤肉" or a.order_name.ends_with("炖"):
		kind = "meat"
	service_view.setup(kind)
	service_title.text = "出餐：%s（%d G 单）" % [a.order_name, a.order_price]
	service_hint.text = "麦酒按住倾倒到金线附近；烤肉两面都翻到金黄。端上去见真章。"
	var quick_ok: bool = (shop_rank >= 1 or serves_done >= SERVE_QUICK_WINS) and not today_festival.has("name")
	quick_serve_btn.visible = quick_ok
	quick_serve_btn.text = "熟练出餐（按良好结算）"
	flip_btn.visible = kind == "meat"
	pour_btn.visible = kind == "ale"
	get_tree().paused = true
	service_panel.show()


## 端上桌：按成色结算小费与口碑
func _on_service_prepared(quality: String) -> void:
	if serving_adv == null or not is_instance_valid(serving_adv):
		return
	var a := serving_adv
	serving_adv = null
	get_tree().paused = false
	service_panel.hide()
	# 消耗食材/库存
	if a.order_name == KITCHEN_DISH:
		kitchen["食材"] = maxi(0, int(kitchen.get("食材", 0)) - 1)
	elif stock.has(a.order_name):
		stock[a.order_name] = maxi(0, int(stock[a.order_name]) - 1)
	drinks_served += 1
	serves_done += 1
	var price := int(round(float(a.order_price) * menu_price_tier))
	price += 1 if shop_rank >= 2 else 0  # 铁牌改建：酒水每单 +1 G
	price += int(today_festival.get("drink_bonus", 0))  # 节日溢价（石灯祭 +1）
	if a.order_name == "烤肉":
		price += int(today_festival.get("meat_bonus", 0))  # 秋收节的肉菜
	var tip := 0
	match quality:
		"perfect":
			tip = 3
		"good":
			tip = 1
		"burnt":
			price = maxi(1, price / 2)
			tip = -2
	money += price + tip
	income["drink"] += price + tip
	if bool(tutorial.get("active", false)) and not bool(tutorial.get("serve", false)):
		tutorial["serve"] = true
		log_line("[color=#e0b354]第一份餐点端上去了——柜台的三件事你都亲手过了一遍。[/color]")
	var rep := 0
	match quality:
		"perfect":
			rep = 3
		"good":
			rep = 2
		"burnt":
			rep = -1
	if shop_rank >= 3 and rep > 0:
		rep += 1  # 银牌改建：酒菜更讲究
	if rep != 0:
		add_rep(rep)
	if quality == "burnt":
		log_line("[color=#c97a63]这份%s端上去时已经凉了/烤过了——客人皱了皱眉。[/color]" % a.order_name)
	if a.is_regular:
		_add_rel(a.regular_id, Regulars.TAVERN_REL)
		if SEASONAL_DRINKS.has(a.order_name):
			_add_rel(a.regular_id, 1)
			log_line("%s 尝了一口%s：「这就是用镇上的物产调的？名不虚传。」" % [rank_class(a), a.order_name])
	a.bubble = ""
	a.state = Adventurer.State.DRINKING
	play_sfx("serve")
	log_line("为这位%s送上%s，%s%s。" % [rank_class(a), a.order_name, gold(price), "（含小费 %d G）" % tip if tip != 0 else ""])
	_try_tavern_lore(a)
	save_game()
	var tw := create_tween()
	tw.tween_interval(randf_range(4.0, 7.0))
	tw.tween_callback(func():
		if is_instance_valid(a) and a.state == Adventurer.State.DRINKING:
			log_line("这位%s心满意足地离开了。" % rank_class(a))
			leave(a)
	)


## 服务台暂退：这份单先放着，不消耗库存
func _back_out_service() -> void:
	if serving_adv != null and is_instance_valid(serving_adv):
		serving_adv.start_patience(38.0 if not bool(tutorial.get("active", false)) else 600.0)
	serving_adv = null
	get_tree().paused = false
	service_panel.hide()


func _on_adv_impatient(a: Adventurer) -> void:
	match a.state:
		Adventurer.State.QUEUEING:
			var wait_txt := "等队友等得不耐烦" if a.party_intent == Adventurer.PartyIntent.SEEK else "等得不耐烦"
			log_line("[color=#c97a63]一位%s %s，拂袖而去。[/color]" % [rank_class(a), wait_txt])
			add_rep(-4)
			leave(a)
		Adventurer.State.DELIVER:
			loot_panel.hide()
			pending_adv = null
			pending_loot = {}
			pending_revealed = {}
			pending_inspect_count = 0
			log_line("[color=#c97a63]一位%s把战利品往柜台一搁就跑了，来不及验收！[/color]" % rank_class(a))
			add_rep(-5)
			leave(a)
		Adventurer.State.WAIT_PARTY:
			log_line("[color=#c97a63]一位%s等队友等得不耐烦，离开了等待位。[/color]" % rank_class(a))
			add_rep(-4)
			leave(a)
		Adventurer.State.WAIT_DRINK:
			log_line("[color=#c97a63]一位%s没等到酒，气冲冲地走了。[/color]" % rank_class(a))
			add_rep(-4)
			leave(a)


## 等位喝酒的接委托型客人：喝完回到队伍，耐心重置，本次拜访不再喝酒
func _return_to_queue(a: Adventurer) -> void:
	var from_x := 0.0
	if a.seat_index >= 0:
		from_x = SEATS[a.seat_index].x
		seat_taken[a.seat_index] = null
		a.seat_index = -1
	a.stop_patience()
	a.bubble = ""
	a.size_scale = 1.0
	a.tavern_purpose = ""
	var idx := _queue_count()
	if idx >= QUEUE_CAPACITY:
		leave(a)
		return
	a.queue_index = idx
	a.state = Adventurer.State.RETURN_TO_QUEUE
	a.visible = true
	a.move_path([Vector2(from_x, TAVERN_FLOOR_Y), QUEUE_SLOTS[mini(idx, QUEUE_SLOTS.size() - 1)]])
	save_game()


## 自发组队：等队友者按想接的委托类型凑满 2 人即自动成队，来前台等派单
func _try_form_parties() -> void:
	for t in Quest.TYPE_NAMES.size():
		var members: Array = []
		for a in adventurers:
			if is_instance_valid(a) and a.state == Adventurer.State.WAIT_PARTY \

					and a.party_intent == Adventurer.PartyIntent.SEEK \

					and a.party_id == "" \

					and int(a.wanted_type) == t \

					and not bool(a.drink_only):
				members.append(a)
		if members.size() < PARTY_MIN:
			continue
		# 委托板上得有该类委托；等位的人在等告示——等不来就催一张上板
		var board_has := false
		for q in quests:
			if q.type == t and q.rescue_for == "" and not bool(q.defense):
				board_has = true
				break
		if not board_has:
			if quests.size() < board_max() + 2:
				_generate_of_type(t, 1)
				log_line("等待队友位的人催来了新告示——一张%s类委托挂上了板。" % Quest.TYPE_NAMES[t])
				board_has = true
			else:
				continue
		# 凑成：清空等待位，队长到柜台待命
		for a in members:
			for wi in wait_taken.size():
				if wait_taken[wi] == a:
					wait_taken[wi] = null
		members.sort_custom(func(x: Adventurer, y: Adventurer) -> bool: return x.position.y < y.position.y)
		var pid := "p%d" % _party_seq
		_party_seq += 1
		var names := _member_names(members)
		for i2 in members.size():
			var a: Adventurer = members[i2]
			a.party_id = pid
			a.is_party_leader = i2 == 0
			a.stop_patience()
			a.bubble = ""
			a.queue_index = -1
			a.state = Adventurer.State.FORMED_READY
			a.visible = i2 == 0
			if i2 == 0:
				a.move_to(COUNTER_POS)
		party_draft.assign(members)
		for a in members:
			a.in_party_draft = true
		# 队员不再隐藏：整队站到前台旁的小队位（组队的观感）
		for i2 in members.size():
			var m: Adventurer = members[i2]
			m.visible = true
			m.size_scale = 0.86  # 小队列队时略缩，像站在前台旁
			m.move_to(COUNTER_POS + Vector2(46 + i2 * 44, 8 + (i2 % 2) * 14))
		log_line("[color=#e0b354]等待队友的%s凑成了%s小队（%d 人），一起来到前台等派单。[/color]" % [names, Quest.TYPE_NAMES[t], members.size()])
		save_game()


func leave(a: Adventurer) -> void:
	for wi in wait_taken.size():
		if wait_taken[wi] == a:
			wait_taken[wi] = null
	_remove_from_draft(a)
	if a.party_id != "" and (a.is_party_leader or a.state == Adventurer.State.DELIVER or a.state == Adventurer.State.RETURNING):
		for mate in _party_mates(a):
			_remove(mate)
	if a.seat_index >= 0:
		# 从凳子上起身：先跳回凳前地板，再沿走线离场
		var from_x: float = SEATS[a.seat_index].x
		seat_taken[a.seat_index] = null
		a.seat_index = -1
		a.stop_patience()
		a.bubble = ""
		a.size_scale = 1.0
		a.state = Adventurer.State.LEAVING
		a.move_path([Vector2(from_x, TAVERN_FLOOR_Y), Vector2(EXIT_X, TAVERN_FLOOR_Y)])
		save_game()
		return
	a.stop_patience()
	a.bubble = ""
	a.state = Adventurer.State.LEAVING
	a.move_to(Vector2(EXIT_X, a.position.y))
	save_game()


func _remove(a: Adventurer) -> void:
	_remove_from_draft(a)
	if a.seat_index >= 0:
		seat_taken[a.seat_index] = null
	adventurers.erase(a)
	a.queue_free()
	_maybe_show_report()


func _maybe_show_report() -> void:
	if closing and adventurers.is_empty() and not report_panel.visible:
		show_report()


func _reflow_queue() -> void:
	var queue := adventurers.filter(func(a: Adventurer) -> bool:
		return a.state == Adventurer.State.ENTERING or a.state == Adventurer.State.QUEUEING)
	queue.sort_custom(func(x: Adventurer, y: Adventurer) -> bool: return x.queue_index < y.queue_index)
	for i in queue.size():
		queue[i].queue_index = i
		queue[i].move_to(QUEUE_SLOTS[i])


# ---------- 委托 ----------

func quest_return(a: Adventurer) -> void:
	if a.party_id != "" and not a.is_party_leader:
		if a.quest_success:
			a.visible = false
			a.state = Adventurer.State.ON_QUEST
		elif a.wounded_return:
			_apply_wounded_return(a)
		else:
			_apply_fail_consequences(a)
			if is_instance_valid(a) and a.state != Adventurer.State.WOUNDED_RETURN:
				_remove(a)
		save_game()
		return
	var title := a.assigned_quest.title if a.assigned_quest != null else "委托"
	var who := _party_log_name(a)
	if a.quest_success:
		a.visible = true
		a.position = SPAWN_POS
		a.state = Adventurer.State.RETURNING
		a.move_to(COUNTER_POS)
		if bool(tutorial.get("active", false)) and bool(tutorial.get("dispatch", false)) and not bool(tutorial.get("loot", false)):
			a.start_patience(600.0)  # 教学期交货不催
			log_line("他带回了战利品——点击收下即可；也可以先用检验台的工具验一验再决定。")
		# 新人转正：要在你这里做成满 NOVICE_PROMOTE_WINS 单才并入班底
		if bool(a.novice) and not a.is_regular:
			a.novice_wins += 1
			if a.novice_wins >= NOVICE_PROMOTE_WINS:
				_convert_novice(a)
			else:
				log_line("%s 又顺利交了一份委托（%d/%d），对你这儿的规矩越来越熟了。" % [
					rank_class(a), a.novice_wins, NOVICE_PROMOTE_WINS,
				])
		# 打假委托成功：假货率暂时减半
		if a.assigned_quest != null and bool(a.assigned_quest.crackdown):
			fake_quiet_until = day + 10
			Quest.fake_mul = 0.5
			crackdown_due = -1
			crackdown_posted = false
			log_line("[color=#e0b354]假货的来路查清楚了——南市那个摊子被镇公所端了。这阵子收货可以放心些。[/color]")
	elif a.wounded_return:
		_apply_wounded_return(a)
	else:
		log_line("[color=#c97a63]%s 的【%s】失败了，没有回店……[/color]" % [who, title])
		_unlock_quest_lore(a.assigned_quest, "hearsay", "失败的委托")
		if a.assigned_quest != null and a.assigned_quest.rescue_for != "":
			_mark_gone(a.assigned_quest.rescue_for, "救援失败")
		_apply_fail_consequences(a)
		if is_instance_valid(a) and a.state != Adventurer.State.WOUNDED_RETURN:
			_remove(a)
	save_game()


## 失败后果：只有熟客且派单时风险已经很高，才可能重伤 / 失踪（限时营救）/ 消失。过路客从轻处理。
func _apply_fail_consequences(a: Adventurer) -> void:
	if a == null or not is_instance_valid(a) or not a.is_regular or not a.risky:
		return
	var st: Dictionary = regulars_state.get(a.regular_id, {})
	if st.is_empty() or bool(st.get("gone", false)):
		return
	var roll := randf()
	var name: String = str(Regulars.def(a.regular_id).get("name", a.adv_name))
	if roll < 0.50:
		st["wounded_until_day"] = day + 3
		st["was_wounded"] = true
		_add_rel(a.regular_id, 1)
		a.wounded_return = true
		a.visible = true
		a.position = SPAWN_POS
		a.state = Adventurer.State.WOUNDED_RETURN
		a.set_wounded_look(true)
		a.move_to(COUNTER_POS)
		log_line("[color=#c97a63]%s 被同伴抬了回来——伤得不轻，得好生休养几天。[/color]" % name)
	elif roll < 0.85:
		st["absent_until_day"] = day + 3
		var rq: Quest = Quest.make_rescue(name, int(st.get("level", 1)), a.regular_id, day + 3)
		quests.insert(0, rq)
		if board_panel.visible:
			rebuild_board_list()
		log_line("[color=#c97a63]%s 一行人没有回来。委托板上出现了限时营救告示——第 %d 天前得把他们找回来。[/color]" % [name, day + 3])
		_remove(a)
	else:
		st["gone"] = true
		log_line("[color=#c97a63]%s 从此再没有出现。渡灯镇的人们偶尔还会提起这个名字。[/color]" % name)
		_remove(a)


## 重伤归来的到场处理：到柜台前露个面，歇一会儿后回家休养
func _apply_wounded_return(a: Adventurer) -> void:
	a.state = Adventurer.State.WOUNDED_RETURN
	a.visible = true
	a.set_wounded_look(true)
	log_line("%s 被扶到柜台前。这几天他（她）只能养伤，接不了活。" % a.adv_name)
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(func():
		if is_instance_valid(a):
			log_line("%s 回家养伤去了。" % a.adv_name)
			leave(a)
	)


func _dispatch(a: Adventurer, q: Quest) -> void:
	_dispatch_group([a], q)


func _dispatch_group(members: Array, q: Quest) -> void:
	var live: Array = []
	for m in members:
		if is_instance_valid(m) and (m.state == Adventurer.State.QUEUEING or m.state == Adventurer.State.FORMED_READY):
			live.append(m)
	if live.is_empty() or q == null:
		return
	var rate := Quest.party_success_rate(live, q)
	var ok := randf() < rate
	var risky := (not ok) and Quest.is_risky(live, q)
	var dur := q.duration * float(today_festival.get("quest_dur_mul", 1.0))
	var ret := hour + Quest.party_duration(dur, live.size())
	var pid := ""
	if live.size() >= PARTY_MIN:
		pid = "p%d" % _party_seq
		_party_seq += 1
	quests.erase(q)
	# 选边时刻：还有别的队伍等同一类告示、而板上已经没有——他们看在眼里
	for other in adventurers:
		if not is_instance_valid(other) or other == live[0]:
			continue
		if pid != "" and other.party_id == pid:
			continue  # 同队的不算

		if other.state != Adventurer.State.FORMED_READY or not other.is_party_leader:
			continue
		if int(other.wanted_type) != int(q.type):
			continue
		var still_has := false
		for qq in quests:
			if int(qq.type) == int(q.type) and not bool(qq.defense) and qq.rescue_for == "":
				still_has = true
				break
		if not still_has:
			log_line("[color=#c97a63]另一支等%s的队伍看着告示被揭走，站在原地没说话。[/color]" % Quest.TYPE_NAMES[q.type])
			other.patience = maxf(0.15, other.patience - 0.3)
			if other.is_regular:
				_add_rel(other.regular_id, -1)
	var names := _member_names(live)
	for i in live.size():
		var a: Adventurer = live[i]
		_remove_from_draft(a)
		a.quest_success = ok
		a.assigned_quest = q
		a.return_hour = ret
		a.party_id = pid
		a.is_party_leader = pid != "" and i == 0
		a.risky = risky
		a.stop_patience()
		a.bubble = ""
		a.state = Adventurer.State.DEPARTING
		a.move_to(Vector2(EXIT_X, a.position.y))
	if live.size() >= PARTY_MIN:
		log_line("小队（%s）接下【%s】（预估 %d%%），一起出发！" % [names, q.title, int(round(rate * 100))])
	else:
		log_line("%s 接下【%s】（预估 %d%%），出发！" % [names, q.title, int(round(rate * 100))])
	if bool(tutorial.get("active", false)) and not bool(tutorial.get("dispatch", false)):
		# 教学第一课是"盖章"，与这一单成败无关
		tutorial["dispatch"] = true
		log_line("[color=#e0b354]第一份委托派出去了——等他回来交货。[/color]")
	if ok:
		add_rep(2 + int(round(rate * 2.0)))
		_faction_on_result(q, true)
		# 侦查委托成功：攻城前的准备
		if bool(q.scout):
			siege["scout_done"] = true
			log_line("[color=#e0b354]侦查回来了：哥布林确实在林子深处集结。准备得越早，守镇越有底。[/color]")
		# 本阶委托成绩（升阶门槛之一）
		if q.req_level == shop_rank + 1:
			rank_deeds += 1
			log_line("本阶委托成绩：%d / %d" % [rank_deeds, int(RANKS[shop_rank]["deeds_need"])])
		# 守镇委托计分 + 参与者记录
		if bool(q.defense):
			siege["defense_points"] += int(q.defense_points)
			log_line("防线出力 +%d（当前 %d）。" % [int(q.defense_points), int(siege["defense_points"])])
		# 新人出道：第一次委托干得漂亮，有半数会成为新熟客
		# 熟客两两关系网：组过队就会互相认识
		if live.size() >= 2:
			var regs: Array = []
			for m in live:
				if m.is_regular:
					regs.append(m.regular_id)
			for i in regs.size():
				for j in range(i + 1, regs.size()):
					var bk: String = Regulars.bond_key(str(regs[i]), str(regs[j]))
					var bond: Dictionary = pair_bonds.get(bk, { "co": 0, "quarrel_until": 0 })
					bond["co"] = int(bond.get("co", 0)) + 1
					pair_bonds[bk] = bond
		# 新人的单子计数在 quest_return 成功归来时结算
		for r in live:
			if r.is_regular:
				_add_rel(r.regular_id, Regulars.SUCCESS_REL)
				# 熟客可以在你这家店里慢慢升阶
				var st: Dictionary = regulars_state[r.regular_id]
				if int(st.get("level", 1)) < 5 and randf() < 0.2:
					st["level"] = int(st["level"]) + 1
					r.level = int(st["level"])
					log_line("[color=#e0b354]%s 在你这家公会升到了 %s（Lv%d）。[/color]" % [
						r.adv_name, rank_name_for_level(int(st["level"])), r.level,
					])
	else:
		add_rep(-3)
		_faction_on_result(q, false)
	selected = null
	board_for_party = false
	board_panel.hide()
	adv_panel.hide()
	_reflow_queue()
	save_game()


# ---------- 点击 ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not started:
			return
		var pos: Vector2 = event.position
		var best: Adventurer = null
		var best_d := 1e9
		for a in adventurers:
			if not a.visible:
				continue
			if not (a.state == Adventurer.State.QUEUEING or a.state == Adventurer.State.DELIVER or a.state == Adventurer.State.WAIT_DRINK or a.state == Adventurer.State.FORMED_READY):
				continue
			# 命中判定：整个贴图范围（头顶到底脚+余量），点头部也有效
			var h: float = Adventurer.SPRITE_H * a.size_scale
			var rect := Rect2(a.position.x - 34, a.position.y - h - 12, 68, h + 18)
			if not rect.has_point(pos):
				continue
			var d := pos.distance_to(a.position + Vector2(0, -h * 0.5))
			if d < best_d:
				best = a
				best_d = d
		if best != null:
			_click_adventurer(best)
			get_viewport().set_input_as_handled()
			return
		if BOARD_AREA.has_point(pos) and not closing:
			open_board(null)


func _click_adventurer(a: Adventurer) -> void:
	match a.state:
		Adventurer.State.QUEUEING:
			selected = a
			fill_adv_panel(a)
			adv_panel.show()
		Adventurer.State.WAIT_PARTY:
			selected = a
			fill_adv_panel(a)
			adv_panel.show()
		Adventurer.State.FORMED_READY:
			# 自发小队的队长在柜台待命：点他打开小队面板
			if a.is_party_leader:
				selected = a
				fill_adv_panel(a)
				adv_panel.show()
		Adventurer.State.DELIVER:
			open_loot_panel(a)
		Adventurer.State.WAIT_DRINK:
			_serve_drink(a)


# ---------- 面板 ----------

func _regular_panel_line(id: String) -> String:
	var stage := Regulars.stage_for(int(regulars_state.get(id, {}).get("rel", 0)))
	return "%s · 目标：%s" % [Regulars.stage_name(stage), Regulars.goal_text(id, stage)]


func fill_adv_panel(a: Adventurer) -> void:
	# 先把按钮全部复位（显隐+文案，防上一位客人残留文字与行为错位），再按来客类型填写
	adv_btn_board.visible = true
	adv_btn_board.disabled = false
	adv_btn_board.text = "查看委托板（派发委托）"
	adv_btn_other.visible = true
	adv_btn_other.disabled = false
	adv_btn_other.text = "另荐一张告示"
	adv_btn_wait.visible = true
	adv_btn_wait.disabled = false
	adv_btn_wait.text = "暂缓（1 小时内不催）"
	adv_btn_tavern.visible = true
	adv_btn_tavern.disabled = false
	adv_btn_tavern.text = "请去酒馆先喝一杯"
	# 自发小队的队长：展示小队（匿名），按钮只留选委托
	if a.state == Adventurer.State.FORMED_READY and a.is_party_leader:
		var mates: Array = _party_mates(a)
		var classes: Array = []
		for m in [a] + mates:
			if is_instance_valid(m) and not classes.has(m.class_name_str()):
				classes.append(m.class_name_str())
		adv_title.text = "一支自发小队（%d 人）" % (mates.size() + 1)
		adv_info.text = "成员：%s

等着接一份%s类委托。" % ["、".join(classes), Quest.TYPE_NAMES[a.wanted_type]]
		adv_btn_other.visible = false
		adv_btn_wait.visible = false
		adv_btn_tavern.visible = false
		adv_btn_board.text = "为小队挑选委托"
		adv_panel.show()
		return
	# 面板只写公开信息：职阶、职类、战力、意向；不写姓名/熟客/阶段
	adv_title.text = "%s · %s" % [rank_class(a), a.intent_name()]
	adv_info.text = "战力 %d
%s" % [a.power, a.intent_line()]
	var seats_left := 0
	for i in seat_taken.size():
		if seat_taken[i] == null or not is_instance_valid(seat_taken[i]):
			seats_left += 1
	adv_btn_tavern.text = "请去酒馆喝一杯（空位 %d）" % seats_left
	adv_btn_tavern.disabled = seats_left == 0 or a.taverned
	if a.taverned:
		adv_btn_tavern.text = "已请过一轮酒（喝完会回到队伍）"
	if a.is_solo_intent():
		adv_btn_board.text = "查看委托板（独自接单）"
	else:
		# 想组队的客人不给单人派单——TA 会在等待位等同类凑队，凑满自动来前台
		adv_btn_board.text = "等同类伙伴凑队（凑满 2 人会自动来前台）"
		adv_btn_board.disabled = true
	# 熟客个案：当天这位的拍板面板
	if not pending_case.is_empty() and a.is_regular and str(a.regular_id) == str(pending_case.get("id", "")):
		var ckind := str(pending_case.get("kind", ""))
		match ckind:
			"grell_solo":
				adv_title.text = "%s · 有事相求" % rank_class(a)
				adv_info.text = "东边出了档高难活，只有他自己想去——独行硬闯，凶多吉少。

「你盖章我就走。不让走，我也认。」"
				adv_btn_board.text = "盖章，让他独行去"
				adv_btn_other.text = "劝他等一队再走"
				adv_btn_wait.text = "暂缓，再想想"
				adv_btn_wait.disabled = false
				adv_btn_tavern.visible = false
			"mira_pick":
				adv_title.text = "%s · 两队相争" % rank_class(a)
				adv_info.text = "同一张护送告示，米拉这边和另一支队伍都想要。

告示只有一张——给谁，由你说了算。"
				adv_btn_board.text = "把告示给米拉这边"
				adv_btn_other.text = "让另一队先来"
				adv_btn_wait.visible = false
				adv_btn_tavern.visible = false
			"quille_prove":
				adv_title.text = "%s · 有冤要申" % rank_class(a)
				adv_info.text = "一袋被指偷窃的证物——镇上都说东西是雀儿拿的。

她把袋子拍在柜台上：「你给掌掌眼。」"
				adv_btn_board.text = "接下证物袋，上检验台"
				adv_btn_other.visible = false
				adv_btn_wait.visible = false
				adv_btn_tavern.visible = false
		return
	# 等队友位上的客人：不可派单，可请酒防暴躁
	if a.state == Adventurer.State.WAIT_PARTY:
		var waiting_n := 0
		for x in adventurers:
			if is_instance_valid(x) and x.state == Adventurer.State.WAIT_PARTY and int(x.wanted_type) == int(a.wanted_type):
				waiting_n += 1
		adv_title.text = "%s · 等队友中" % rank_class(a)
		adv_info.text = "TA 在等待队友位想凑一支%s小队（现有 %d 人，凑满 2 人自动成队来前台）。

不能单独派单；可以请TA去酒馆喝一杯等位。" % [
			_quest_type_word(int(a.wanted_type)), waiting_n,
		]
		adv_btn_board.visible = false
		adv_btn_other.visible = false
		adv_btn_wait.visible = false
		var wait_seats := 0
		for i2 in seat_taken.size():
			if seat_taken[i2] == null or not is_instance_valid(seat_taken[i2]):
				wait_seats += 1
		adv_btn_tavern.text = "请去酒馆喝一杯等位（空位 %d）" % wait_seats
		adv_btn_tavern.disabled = wait_seats == 0
		return
	# 公证委托人：面板显示请求，主按钮接单
	if bool(a.notary):
		adv_title.text = "%s · 想请公会掌眼" % rank_class(a)
		adv_info.text = "TA 捧来一件用布包好的物件（不在此展示），请公会出具真/存疑/假的柜台意见。

酬谢 %d G；物件暂扣 1–2 天，逾期未出意见按「存疑」退回。" % int(a.notary_fee)
		adv_btn_board.text = "接下公证（酬谢 %d G）" % int(a.notary_fee)
		adv_btn_other.visible = false
		adv_btn_wait.visible = false
		adv_btn_tavern.visible = false
		return
	# 过路客兜售传闻：复用"另荐"按钮位
	if str(a.carries_rumor) != "":
		var re3: Dictionary = WorldLore.entry(str(a.carries_rumor))
		adv_info.text = "一位不愿露面的消息贩子。

TA 手里有「%s」的传闻——买下来会记进见闻（听闻未核）。" % str(re3.get("title", "远处"))
		adv_btn_other.text = "买下传闻（%d G）" % int(a.rumor_price)
		adv_btn_other.disabled = money < int(a.rumor_price)
		adv_btn_wait.visible = false
		adv_btn_tavern.visible = false
		return
	# 意向操作：另荐 / 暂缓
	adv_btn_other.visible = not a.drink_only
	adv_btn_wait.visible = not a.drink_only
	adv_btn_wait.disabled = a.deferred_once
	adv_btn_wait.text = "暂缓（1 小时内不催）" if not a.deferred_once else "已暂缓过一次"
func open_board(a: Adventurer, as_party := false) -> void:
	expanded_quest = null
	board_for_party = as_party and a != null and a.is_party_leader and a.party_id != ""
	if board_for_party:
		selected = a
		var mates: Array = _party_mates(a)
		var classes: Array = []
		for m in [a] + mates:
			if is_instance_valid(m) and not classes.has(m.class_name_str()):
				classes.append(m.class_name_str())
		board_hint.text = "为一支%d人小队（%s）挑选委托，职业互补会更稳：" % [mates.size() + 1, "、".join(classes)]
	else:
		selected = a
		if a != null:
			board_hint.text = "为一位%s（战力 %d · %s）挑选委托：" % [rank_class(a), a.power, a.intent_name()]
		else:
			board_hint.text = "先在前台点击排队的冒险者，再来这里派发委托。当前仅可浏览："
	var flags := world_flags()
	if flags.get("full_moon", false):
		board_hint.text += "
今夜月圆，采集月光草的告示会比往常多。"
	if flags.get("pass_fog", false):
		board_hint.text += "
灰脊山道起雾，护送委托增多，路上也更费时间。"
	if today_festival.has("rule"):
		board_hint.text += "
今日节庆：%s" % str(today_festival["rule"])
	if today_festival.has("rule"):
		board_hint.text += "
今日节庆：%s" % str(today_festival["rule"])
	rebuild_board_list()
	board_panel.show()



## 展开查看详情的委托（再点一次才派出）
var expanded_quest: Quest = null


func rebuild_board_list() -> void:
	for c in board_list.get_children():
		c.queue_free()
	if quests.is_empty():
		var l := Label.new()
		l.text = "委托板上暂时没有新委托……"
		board_list.add_child(l)
		return
	var members: Array = dispatch_members()
	# 在场冒险者的点名意向：匹配的告示加"TA想要"标记，玩家不用翻日志
	var wanted := {}
	for a2 in adventurers:
		if not is_instance_valid(a2) or a2.drink_only or a2.assigned_quest != null:
			continue
		if a2.state != Adventurer.State.QUEUEING and a2.state != Adventurer.State.FORMED_READY and a2.state != Adventurer.State.WAIT_PARTY:
			continue
		var eye: Quest = _eyeing_quest(a2)
		if eye != null:
			wanted[eye] = ("这位" if not a2.is_regular else "") + _quest_type_word(int(a2.wanted_type)) + "想要"
	for q in quests:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 14)
		var risk := ""
		if not members.is_empty():
			risk = Quest.risk_note(members, q)
		if expanded_quest == q:
			# 展开态：详情 + 再点一次确认派出
			var dur := q.duration * float(today_festival.get("quest_dur_mul", 1.0))
			if members.size() >= PARTY_MIN:
				dur = Quest.party_duration(dur, members.size())
			var detail := "【%s】%s\n建议 Lv%d · 约 %.1f 小时 · 报酬 %d G · 战利品：%s" % [
				q.type_name(), q.title, q.req_level, dur, q.reward, q.loot_name,
			]
			if q.board_note != "":
				detail += "\n%s" % q.board_note
			if risk != "":
				detail += "\n%s" % risk
			if wanted.has(q):
				detail += "\n🎯 %s——正合TA心意" % wanted[q]
			if not members.is_empty():
				detail += "\n（再点一次派出；预估成功率见派单日志）"
			else:
				detail += "\n（前台没有人待命，无法派出）"
			btn.text = detail
		else:
			# 收起态：两行——类型·标题 / 建议等级·报酬（+在场意向标记）
			var mark := ""
			if wanted.has(q):
				mark = "\n🎯 %s——正合TA心意" % wanted[q]
			btn.text = "【%s】%s\n建议 Lv%d · 报酬 %d G%s%s" % [
				q.type_name(), q.title, q.req_level, q.reward, mark,
				"　▸ 详情" if expanded_quest == null else "",
			]
		btn.pressed.connect(func():
			if expanded_quest == q:
				expanded_quest = null
				_on_quest_picked(q)
			else:
				expanded_quest = q
				rebuild_board_list()
		)
		board_list.add_child(btn)


## 买下过路客的传闻：扣钱、记 hearsay、TA 卖完就走
func _buy_rumor(a: Adventurer) -> void:
	if a == null or not is_instance_valid(a) or str(a.carries_rumor) == "":
		return
	var price := int(a.rumor_price)
	var rid := str(a.carries_rumor)
	if money < price:
		log_line("[color=#c97a63]钱袋不够——那位消息贩子撇撇嘴走了。[/color]")
		leave(a)
		selected = null
		adv_panel.hide()
		return
	money -= price
	unlock_lore(rid, "hearsay", "传闻购买")
	log_line("你花了 %s 听完「%s」的传闻——记进了见闻（听闻未核，待核实）。" % [gold(-price), str(WorldLore.entry(rid).get("title", rid))])
	a.carries_rumor = ""
	adv_panel.hide()
	selected = null
	play_sfx("coin")
	save_game()
	leave(a)


## 另荐：玩家从委托板挑一张别的告示推荐给TA
func _start_recommend() -> void:
	if selected == null or not is_instance_valid(selected) or selected.drink_only:
		return
	recommend_for = selected
	adv_panel.hide()
	open_board(selected, false)
	var q: Quest = _eyeing_quest(selected)
	if q != null:
		board_hint.text = "TA 本来盯着【%s】。要另荐就点一张别的告示——关系好更容易被听劝：" % q.title
	else:
		board_hint.text = "为这位%s另荐一张告示——点一张想推荐给TA的委托：" % rank_class(selected)


## 听劝掷骰：信赖必听；熟了七成半；相识一半；过路客四成
func _recommend_chance(a: Adventurer) -> float:
	if not a.is_regular:
		return 0.4
	match Regulars.stage_for(int(regulars_state.get(a.regular_id, {}).get("rel", 0))):
		2:
			return 1.0
		1:
			return 0.75
		_:
			return 0.5


func _attempt_recommend(a: Adventurer, q: Quest) -> void:
	recommend_for = null
	if not is_instance_valid(a) or a.state != Adventurer.State.QUEUEING and a.state != Adventurer.State.FORMED_READY:
		return
	if int(q.type) == int(a.wanted_type):
		log_line("%s 看到你点了【%s】：「这张我也看上了。」" % [rank_class(a), q.title])
		_dispatch_or_group(a, q)
		return
	var chance := _recommend_chance(a)
	if randf() < chance:
		log_line("[color=#e0b354]%s 听了你的另荐，接下了【%s】。[/color]" % [rank_class(a), q.title])
		_dispatch_or_group(a, q)
	else:
		log_line("[color=#c97a63]%s 摇了摇头：「我更想接%s。」[/color]" % [rank_class(a), Quest.TYPE_NAMES[a.wanted_type]])
		if a.is_regular:
			_add_rel(a.regular_id, -1)
		a.patience = maxf(0.15, a.patience - 0.25)
	save_game()


func _dispatch_or_group(a: Adventurer, q: Quest) -> void:
	if a.is_party_leader and a.party_id != "":
		_dispatch_group([a] + _party_mates(a), q)
	else:
		_dispatch(a, q)


## 暂缓：1 游戏小时内不催TA（每位客人只暂缓一次）
func _defer_visit() -> void:
	if selected == null or not is_instance_valid(selected) or selected.drink_only or selected.deferred_once:
		return
	selected.deferred_once = true
	selected.stop_patience()
	selected.start_patience(20.0)  # 1 游戏小时 = 20 实秒
	log_line("%s 点了点头：「行，我再等等。」（1 小时内不催TA）" % rank_class(selected))
	adv_btn_wait.disabled = true
	adv_btn_wait.text = "已暂缓过一次"
	save_game()


func _on_quest_picked(q: Quest) -> void:
	expanded_quest = null
	if recommend_for != null and is_instance_valid(recommend_for):
		var a := recommend_for
		recommend_for = null
		board_panel.hide()
		_attempt_recommend(a, q)
		return
	var members: Array = dispatch_members()
	if members.is_empty():
		return
	for m in members:
		if m.state != Adventurer.State.QUEUEING and m.state != Adventurer.State.FORMED_READY:
			return
	if board_for_party and members.size() >= PARTY_MIN:
		_dispatch_group(members, q)
	else:
		_dispatch(members[0], q)


func open_loot_panel(a: Adventurer) -> void:
	pending_adv = a
	pending_loot = a.assigned_quest.roll_loot()
	pending_revealed = {}
	pending_inspect_count = 0
	panel_time_cost = 0.0
	loot_view.setup(str(pending_loot["tier"]), str(pending_loot["name"]))
	# 《全鉴》补录：首次验收的战利品会记录进手册
	book_page_id = str(pending_loot["name"])
	if not manual_unlocked.has(book_page_id):
		manual_unlocked[book_page_id] = true
		log_line("[color=#e0b354]《鉴定全鉴》补录条目：%s。[/color]" % book_page_id)
	loot_title.text = "🎁 一位%s带回了战利品" % rank_class(a)
	book_mode = false
	loot_view.visible = true
	book_page.visible = false
	_refresh_loot_desc()
	_refresh_loot_btn()
	# 验收鉴定中：暂停游戏世界（时间/耐心/刷客全停）
	get_tree().paused = true
	loot_panel.show()


## 收下按钮文案：佣金 + 未查验时的稳妥价标注
func _refresh_loot_btn() -> void:
	if pending_adv == null or not is_instance_valid(pending_adv):
		return
	var txt := "收下战利品（佣金 +%d G）" % int(round(pending_adv.assigned_quest.reward * COMMISSION_RATE))
	if pending_inspect_count == 0:
		txt += "\n未查验 · 按稳妥价收"
	loot_btn.text = txt


## 检验台工具完成时由 LootInspectView 发出；揭示线索并消耗冒险者耐心
func _on_view_inspected(kind: String) -> void:
	if pending_loot.is_empty() or pending_revealed.has(kind):
		return
	var has_adv: bool = pending_adv != null and is_instance_valid(pending_adv)
	if not has_adv:
		# 公证检验模式：无交货者可催，只揭示线索
		pending_revealed[kind] = str(pending_loot["clues"][kind])
		pending_inspect_count += 1
		panel_time_cost += 10.0
		loot_view.flash_clue(kind)
		if kind == "smell" and loot_view.flame_progress >= 1.0 and loot_view.loot_kind in ["herb", "letter"]:
			var loss_mul2 := 0.5 if loot_view.loot_kind == "herb" else 0.3
			pending_loot["value"] = 0
			pending_loot["clues"]["smell"] = "一股焦糊味——原本的气味被烧没了。"
			pending_revealed["smell"] = "一股焦糊味——原本的气味被烧没了。"
			log_line("[color=#c97a63]你把火凑得太近，燎着了%s……委托人的脸都绿了。[/color]" % pending_loot["name"])
		_refresh_loot_desc()
		return
	pending_revealed[kind] = str(pending_loot["clues"][kind])
	pending_inspect_count += 1
	panel_time_cost += 10.0
	pending_adv.patience = maxf(0.0, pending_adv.patience - 0.12)
	# 火焰风险：草木/文书类被火燎到——价值受损，原本的线索也被毁
	if kind == "smell" and loot_view.flame_progress >= 1.0 and loot_view.loot_kind in ["herb", "letter"]:
		var loss_mul := 0.5 if loot_view.loot_kind == "herb" else 0.3
		pending_loot["value"] = maxi(1, int(round(float(pending_loot["value"]) * loss_mul)))
		pending_loot["clues"]["smell"] = "一股焦糊味——原本的气味被烧没了。"
		pending_revealed["smell"] = "一股焦糊味——原本的气味被烧没了。"
		log_line("[color=#c97a63]你把火凑得太近，燎着了%s……价值受损，气味也无从分辨了。[/color]" % pending_loot["name"])
	loot_view.flash_clue(kind)
	if pending_adv.patience <= 0.0:
		pending_adv._draining = false
		loot_panel.hide()
		get_tree().paused = false
		advance_game_time(panel_time_cost)
		_on_adv_impatient(pending_adv)
		pending_adv = null
		return
	_refresh_loot_desc()


## 兼容入口：直接判定某条线索（测试用）
func _inspect_loot(kind: String) -> void:
	_on_view_inspected(kind)


func toggle_book() -> void:
	book_mode = not book_mode
	# 检验台始终可见；手册只覆盖右侧栏
	book_page.visible = book_mode
	if book_mode:
		if book_page_id == "":
			# 默认翻到当前待验战利品的条目
			book_page_id = str(pending_loot.get("name", ""))
			if book_page_id == "" or not AppraisalManual.has_entry(book_page_id):
				book_page_id = "cat_" + loot_view.loot_kind
		book_page.text = _book_page_text()
	loot_view.queue_redraw()


func _book_page_text() -> String:
	# 《全鉴》页面 = 目录 + 当前条目页（品类总论或品目词条）
	var text: String = AppraisalManual.toc_text(manual_unlocked, book_page_id)
	text += "\n\n[i]—— 翻至页首点选条目 ——[/i]\n\n"
	if book_page_id.begins_with("cat_"):
		text += AppraisalManual.category_page(book_page_id)
	elif book_page_id != "":
		text += AppraisalManual.page_text(book_page_id, manual_unlocked)
		# 留样进册的词条：补上柜台留样比对（更清楚的标准分量与赝法辨识）
		if manual_archived.has(book_page_id):
			var kind: String = LootInspectView.kind_for_name(book_page_id)
			var std_w: float = float(LootInspectView.KIND_BASE_WEIGHT.get(kind, 7.0))
			var fmt := "\n\n[color=#e0b354]🔬 柜台留样比对（第 %d 天留样）[/color]\n标准分量约 %.0f 斤上下——上秤即知真伪。\n留样在手边，赝品的合模线与刮痕一比立现。"
			text += fmt % [int(manual_archived[book_page_id]), std_w]
	return text


func _refresh_loot_desc() -> void:
	if pending_loot.is_empty():
		return
	if pending_adv == null and not notary_inspect_job.is_empty():
		loot_say.text = "公证查验：%s

委托人请公会出具真/存疑/假的柜台意见。
酬谢 %d G；用工具查验后再去库房出意见——意见与真伪不符会砸招牌。" % [
			str(pending_loot["name"]), int(notary_inspect_job.get("fee", 0)),
		]
		var ntext := "已查线索：
🔍 做工：%s
⚖ 分量：%s
🔥 气味：%s" % [
			str(pending_revealed.get("work", "（尚未查验）")),
			str(pending_revealed.get("weight", "（尚未查验）")),
			str(pending_revealed.get("smell", "（尚未查验）")),
		]
		loot_desc.text = ntext
		return
	var a := pending_adv
	# 左上：对方说辞（不出现姓名）
	loot_say.text = "委托：【%s】\n战利品：%s\n\n对方说：「%s」" % [
		a.assigned_quest.title, pending_loot["name"], pending_loot["desc"],
	]
	# 下方：已查线索（满三条出现综合句）
	var text := "已查线索：\n🔍 做工：%s\n⚖ 分量：%s\n🔥 气味：%s" % [
		str(pending_revealed.get("work", "（尚未查验）")),
		str(pending_revealed.get("weight", "（尚未查验）")),
		str(pending_revealed.get("smell", "（尚未查验）")),
	]
	if pending_inspect_count >= 3:
		text += "\n\n%s" % str(Quest.TIER_SUMMARY.get(str(pending_loot["tier"]), ""))
	if a != null and is_instance_valid(a) and float(a.patience) < 0.35:
		text += "\n\n（交货的人开始不耐烦地敲着柜台了……）"
	loot_desc.text = text
	_refresh_loot_btn()


## 拒收：原物退还。收到假货=帮冒险者把关；错退真货=掌柜眼拙
func _on_loot_reject() -> void:
	get_tree().paused = false
	advance_game_time(panel_time_cost)
	if not notary_inspect_job.is_empty():
		# 公证检验模式：只是合上检验台，不算拒收
		loot_close.text = "拒收（原物退还）"
		notary_inspect_job = {}
		pending_loot = {}
		pending_revealed = {}
		pending_inspect_count = 0
		panel_time_cost = 0.0
		loot_panel.hide()
		save_game()
		return
	if bool(tutorial.get("active", false)) and not bool(tutorial.get("loot", false)):
		tutorial["loot"] = true
		log_line("[color=#e0b354]第一件货过手了——是收是退，你已经有了自己的判断。[/color]")
	if pending_adv == null or not is_instance_valid(pending_adv):
		loot_panel.hide()
		return
	var a := pending_adv
	var tier := str(pending_loot.get("tier", "common"))
	var name: String = str(pending_loot.get("name", "战利品"))
	loot_panel.hide()
	if tier == "fake":
		add_rep(1)
		log_line("[color=#e0b354]你指出%s是假的——交货的人一拍大腿：「多谢掌柜掌眼！回头我非找南市那个骗子算账不可！」[/color]" % name)
		unlock_lore("rumor_counterfeit", "hearsay", "拒收假货")
	else:
		add_rep(-1)
		if a.is_regular:
			_add_rel(a.regular_id, -1)
		log_line("[color=#c97a63]你拒收了%s。交货的人有点失望，抱着东西走了。[/color]" % name)
	a.bubble = ""
	a.stop_patience()
	leave(a)
	pending_adv = null
	pending_loot = {}
	pending_revealed = {}
	pending_inspect_count = 0
	save_game()


func _on_loot_accept() -> void:
	get_tree().paused = false
	advance_game_time(panel_time_cost)
	if bool(tutorial.get("active", false)) and not bool(tutorial.get("loot", false)):
		tutorial["loot"] = true
		log_line("[color=#e0b354]第一件货过手了——是收是退，你已经有了自己的判断。[/color]")
	if pending_adv == null or not is_instance_valid(pending_adv):
		loot_panel.hide()
		return
	var a := pending_adv
	var v: int = pending_loot["value"]
	# 稳妥价：一件都没查验就收下，按上乘价的七成入账（不赌真假，也不赌成色）
	var blind := pending_inspect_count == 0
	if blind:
		v = int(round(a.assigned_quest.loot_value * 2.5 * SAFE_PRICE_RATE))
	# 秋收节：草木类今天更值钱（无论查验与否）
	if today_festival.has("herb_price_mul") and LootInspectView.kind_for_name(str(pending_loot["name"])) == "herb":
		v = int(round(float(v) * float(today_festival["herb_price_mul"])))
	var faction_mult := faction_reward_mult(a.assigned_quest)
	# 镇上的规矩：河谷庄园态度差时会来抽成
	var manor_cut := 0.88 if int(faction_attitude.get("manor", 0)) <= -2 else 1.0
	var commission := int(round(a.assigned_quest.reward * COMMISSION_RATE * faction_mult * manor_cut))
	money += commission
	income["commission"] += commission
	# 盲收：系统不揭真相——不判假、不扣口碑、不排追款/打假，也不因隐藏上乘追加订单
	if pending_loot["fake"] and blind:
		log_line("收下%s（未查验，按稳妥价估值）；委托佣金 %s。" % [pending_loot["name"], gold(commission)])
	elif pending_loot["fake"]:
		# 已查验的假货：看清了还收——余波照旧，但货不能按真品处置
		log_line("[color=#c97a63]回收了%s……查验之下竟是假货！这种货不能按真品出手，佣金刚结清。[/color]" % pending_loot["name"])
		add_rep(-2)
		# 余波①：买主可能在一两天后找上门追款（口碑越低，越容易被人揪住）
		if fake_payback_due < 0 and randf() < clampf(0.75 - rep * 0.005, 0.25, 0.7):
			fake_payback_due = day + randi_range(FAKE_PAYBACK_MIN, FAKE_PAYBACK_MAX)
			fake_payback_amount = 8 + randi_range(0, 6)
		# 余波②：两天后公会贴出打假委托
		if crackdown_due < 0:
			crackdown_due = day + 2
			crackdown_posted = false
		_unlock_quest_lore(a.assigned_quest, "hearsay", "假货验收")
		unlock_lore("rumor_counterfeit", "hearsay", "假货验收")
	else:
		log_line("回收%s，变卖 %s；委托佣金 %s。" % [pending_loot["name"], gold(v), gold(commission)])
		# 余波③：上等物产的消息传开，老主顾次日送来追加订单（已查验的真品才传得开）
		if not blind and str(pending_loot.get("tier", "")) == "fine":
			pending_followups.append({ "title": "追加订单·%s" % str(pending_loot["name"]), "due_day": day + 1, "mul": 1.25 })
		if blind:
			_unlock_quest_lore(a.assigned_quest, "hearsay", "战利品验收")
		else:
			_unlock_quest_lore(a.assigned_quest, "confirmed", "战利品验收")
		var relic_id := WorldLore.id_for_loot(str(pending_loot["name"]))
		if relic_id != "":
			unlock_lore(relic_id, "confirmed", "战利品验收")
	a.bubble = ""
	a.stop_patience()
	# 营救委托验收成功：失踪的熟客被平安带回，关系大幅前进
	if a.assigned_quest != null and a.assigned_quest.rescue_for != "":
		var rid := a.assigned_quest.rescue_for
		var st: Dictionary = regulars_state.get(rid, {})
		if not st.is_empty() and not bool(st.get("gone", false)):
			st["absent_until_day"] = 0
			_add_rel(rid, 4)
			log_line("[color=#e0b354]%s 被平安带回了渡灯镇——记得是这间公会把他们带回来的。[/color]" % str(Regulars.def(rid).get("name", rid)))
	var mates: Array = _party_mates(a)
	for mate in mates:
		log_line("同行的%s也随队回来，拿了分润后离开了。" % rank_class(mate))
		leave(mate)
	if free_seat() >= 0 and randf() < 0.5:
		send_to_tavern(a)
		log_line("一位%s决定去酒馆喝一杯庆祝。" % rank_class(a))
	else:
		log_line("%s 拿着报酬离开了。" % _party_log_name(a))
		leave(a)
	_clear_party_id(a)
	pending_adv = null
	if pending_loot["fake"] and not blind:
		# 已验假货：不能按真品处置，直接收尾
		_finish_disposal()
		return
	# 第一天教学：不教处置——按当时计价自动变卖入账
	if bool(tutorial.get("active", false)):
		money += v
		income["loot"] += v
		log_line("货款入账 %s。" % gold(v))
		_finish_disposal()
		return
	# 处置单：佣金已入账，这笔货的市价等你选变卖 / 入库 / 送厨 / 留册
	pending_sale_value = v
	loot_btn_mode = "result"
	_show_disposal()
	save_game()


## 处置单：收下之后必选的三条去向
func _show_disposal() -> void:
	# 处置单继续留在验收面板上（检验台换成语义说明），期间世界保持暂停
	loot_panel.show()
	get_tree().paused = true
	loot_title.text = "处置：%s" % str(pending_loot["name"])
	loot_say.text = "验收已毕。这笔货市价约 %d G，怎么处置？" % pending_sale_value
	loot_desc.text = "马上变卖：立即入账，不占库位。
入库待涨：占 1 库位（%d/%d）；节庆日市价上浮 %d%%，囤过 %d 天没卖会跌到 %d%%。
送厨：交给厨房当食材（现有 %d 份），第二天能做成【%s】。" % [
		storage.size(), storage_capacity(), int(round((STORAGE_FEST_MUL - 1.0) * 100)), STORAGE_DROP_DAYS,
		int(round(STORAGE_DROP_MUL * 100)), int(kitchen.get("食材", 0)), KITCHEN_DISH,
	]
	if not special_orders.is_empty():
		loot_desc.text += "（库房正为【%s】备着特供货——别误卖。）" % str(special_orders[0]["item"])
	loot_tools.visible = false
	loot_btn.visible = false
	loot_close.visible = false
	result_row.visible = true


func storage_capacity() -> int:
	return mini(STORAGE_BASE + shop_rank * STORAGE_PER_RANK, STORAGE_CAP)


## 库房里一件货的当前市价
func storage_price(item: Dictionary) -> int:
	var mul := STORAGE_FEST_MUL if today_festival.has("name") else 1.0
	if day - int(item.get("day_in", day)) >= STORAGE_DROP_DAYS:
		mul *= STORAGE_DROP_MUL
	return maxi(1, int(round(float(item.get("value", 0)) * mul)))


func _dispose_sell() -> void:
	money += pending_sale_value
	income["loot"] += pending_sale_value
	log_line("变卖%s，入账 %s。" % [str(pending_loot["name"]), gold(pending_sale_value)])
	play_sfx("coin")
	_finish_disposal()


func _dispose_store() -> void:
	if storage.size() >= storage_capacity():
		log_line("[color=#c97a63]库房满了（%d/%d）——先卖掉一些存货，或者马上变卖。[/color]" % [storage.size(), storage_capacity()])
		return
	storage.append({ "name": str(pending_loot["name"]), "value": pending_sale_value, "day_in": day })
	log_line("%s 入库待涨（%d/%d）。节庆日卖价更好，囤太久会跌。" % [str(pending_loot["name"]), storage.size(), storage_capacity()])
	_finish_disposal()


func _dispose_kitchen() -> void:
	var gain := 1
	if today_festival.has("kitchen_herb_bonus") and LootInspectView.kind_for_name(str(pending_loot["name"])) == "herb":
		gain = 2
	kitchen["食材"] = int(kitchen.get("食材", 0)) + gain
	log_line("%s 送去厨房当食材了（现有 %d 份）——明天可以做成【%s】。" % [str(pending_loot["name"]), int(kitchen["食材"]), KITCHEN_DISH])
	_finish_disposal()

## 留册：留一份进《全鉴》——不入账，占 1 库位至当日打烊；该页获得柜台留样比对
func _dispose_archive() -> void:
	var lname := str(pending_loot["name"])
	if manual_archived.has(lname):
		log_line("[color=#c97a63]《全鉴》里已经有「%s」的留样了——同一词条只留一次。[/color]" % lname)
		return
	if not AppraisalManual.has_entry(lname):
		log_line("[color=#c97a63]《全鉴》还没有「%s」的条目，留样无从比对——先变卖、入库或送厨吧。[/color]" % lname)
		return
	if storage.size() >= storage_capacity():
		log_line("[color=#c97a63]库房满了（%d/%d）——留样也要占一个位置。[/color]" % [storage.size(), storage_capacity()])
		return
	manual_archived[lname] = day
	storage.append({ "name": lname, "value": 0, "day_in": day, "sample": true })
	log_line("[color=#e0b354]留了一份%s进《全鉴》（打烊后归还）——这一页补上了柜台留样比对。[/color]" % lname)
	_finish_disposal()


func _finish_disposal() -> void:
	result_row.visible = false
	loot_tools.visible = true
	loot_btn.visible = true
	loot_close.visible = true
	loot_btn_mode = "inspect"
	loot_panel.hide()
	get_tree().paused = false
	pending_loot = {}
	pending_revealed = {}
	pending_inspect_count = 0
	panel_time_cost = 0.0
	save_game()


# ---------- 日循环 ----------

func start_closing() -> void:
	closing = true
	log_line("[color=#e0b354]—— 20:00，打烊时间 ————[/color]")
	# 特供订单：到期当日打烊前交割
	_special_settle_at_closing()
	# 公证：到期的未出意见按存疑退回
	_notary_settle_at_closing()
	# 个案：今天没拍板的顺延几天再来
	if not pending_case.is_empty():
		var cid := str(pending_case.get("id", ""))
		if regulars_state.has(cid):
			regulars_state[cid]["case_due_day"] = day + 3 + randi_range(0, 3)
		pending_case = {}
	# 留样只留到当日打烊
	var freed := 0
	for it in storage.duplicate():
		if bool(it.get("sample", false)):
			storage.erase(it)
			freed += 1
	if freed > 0:
		log_line("《全鉴》留样已归还（%d 份），库位腾了出来。" % freed)
	if bool(tutorial.get("active", false)):
		var done: Array = []
		if bool(tutorial.get("dispatch", false)):
			done.append("盖了章、派了工")
		if bool(tutorial.get("loot", false)):
			done.append("收了货")
		if bool(tutorial.get("serve", false)):
			done.append("上了菜")
		if done.is_empty():
			log_line("第一天过得很快——明天试试派一份委托、收一次货、照顾一下座位。")
		else:
			log_line("[color=#e0b354]第一天：%s。[/color]" % "、".join(done))
		log_line("明天客人会更多，时间也会更紧。")
		tutorial["active"] = false
	if int(today_festival.get("rep_end", 0)) > 0:
		add_rep(int(today_festival["rep_end"]))
	_night_knock()
	for a in adventurers.duplicate():
		match a.state:
			Adventurer.State.ENTERING, Adventurer.State.QUEUEING, Adventurer.State.RETURNING, \
			Adventurer.State.DELIVER, Adventurer.State.TO_TAVERN, Adventurer.State.SEATED, \
			Adventurer.State.WAIT_DRINK, Adventurer.State.DRINKING:
				leave(a)
			Adventurer.State.ON_QUEST, Adventurer.State.DEPARTING:
				_stash_overnight(a)
	save_game()
	if adventurers.is_empty():
		show_report()
	else:
		log_line("送走最后的客人后结算今日账目……")


func _stash_overnight(a: Adventurer) -> void:
	var title := "委托"
	if a.assigned_quest != null:
		title = a.assigned_quest.title
	if a.party_id != "" and not a.is_party_leader:
		overnight_quests.append(a.to_dict())
		_remove(a)
		return
	log_line("%s 深夜才归，【%s】的结算顺延到明天（今日无收入）。" % [_party_log_name(a), title])
	overnight_quests.append(a.to_dict())
	_remove(a)


func settle_overnight() -> void:
	if overnight_quests.is_empty():
		return
	var pending: Array = overnight_quests.duplicate()
	overnight_quests.clear()
	var restored: Array = []
	for data in pending:
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var a := _restore_adventurer(data, false)
		if a.assigned_quest == null:
			_remove(a)
			continue
		restored.append(a)
	for a in restored:
		if not is_instance_valid(a):
			continue
		if a.party_id != "" and not a.is_party_leader:
			continue
		log_line("%s 连夜赶回，公会开始补结【%s】。" % [_party_log_name(a), a.assigned_quest.title])
		quest_return(a)
	for a in restored:
		if not is_instance_valid(a):
			continue
		if a.party_id != "" and not a.is_party_leader:
			quest_return(a)


func show_ending(kind: String) -> void:
	get_tree().paused = false
	game_over = true
	ending_kind = kind
	report_mode = "ending"
	var stats := "最终天数 %d · 口碑 %d（%s） · 钱袋 %d G · 欠债 %d G" % [day, rep, rep_title(), money, debt]
	match kind:
		"win_far":
			report_title.text = "🏁 结局：渡灯镇的灯没有灭"
			report_body.text = "远野的攻势被挡在了镇口之外。石灯一盏盏重新亮起的时候，全镇都在传——是那间不起眼的小公会，守住了渡灯镇。\n\n%s\n\n这间小小的公会，成了远近闻名的金字招牌。" % stats
		"loss_far":
			report_title.text = "🕯 结局：灯火熄灭的那一夜"
			report_body.text = "远野的攻势踏过了镇口。栅栏、石灯和酒馆的欢声，都没能留住。\n\n你的名字被写进了见闻录，渡灯镇还在——但夜晚的灯火，从此再没有亮起。\n\n%s" % stats
		"loss_debt":
			report_title.text = "🏚 结局：债主收走了钥匙"
			report_body.text = "欠债 %d G，账本再也记不下去了。公会的大门被贴上封条，渡灯镇还在——只是石灯下，再没有那个掌柜的身影。\n\n%s" % [debt, stats]
	report_btn.text = "🔄 重新开始"
	report_panel.show()


func show_report() -> void:
	report_mode = "report"
	report_title.text = "🌙 第 %d 天 · 打烊结算" % day
	var overnight_note := ""
	if not overnight_quests.is_empty():
		overnight_note = "\n另有 %d 项委托将于明日开门时补结。" % overnight_quests.size()
	# 账本数字为主；路况/势力/见闻放附注
	report_menu_btn.visible = false
	var appendix := "\n—— 附注 ——\n%s" % WorldLore.day_banner(day, world_flags())
	if today_festival.has("name"):
		appendix += "\n节庆：%s" % str(today_festival["name"])
	appendix += "\n势力态度：河谷庄园 %+d · 山道商队 %+d · 西望巡礼团 %+d" % [
		int(faction_attitude["manor"]), int(faction_attitude["caravan"]), int(faction_attitude["pilgrims"]),
	]
	appendix += _today_lore_report()
	report_body.text = "委托佣金：%d G\n战利品变卖：%d G\n酒馆收入：%d G（售出 %d 份）\n进货支出：-%d G\n——————————\n今日总增收：%d G\n口碑：%d（%s，今日 %+d）\n库存剩余：🍺麦酒 %d · 🍖烤肉 %d\n钱袋余额：%d G%s%s" % [
		income["commission"], income["loot"], income["drink"], drinks_served,
		restock_spent, total_income() - restock_spent, rep, rep_title(), rep - day_start_rep,
		stock["麦酒"], stock["烤肉"], money, overnight_note, appendix,
	]
	report_btn.text = "🌅 开始新的一天"
	report_panel.show()
	save_game()


func new_day() -> void:
	day += 1
	hour = 0.0
	closing = false
	started = false  # 开店卡期间世界冻结：时钟不走、不刷客；点「开始营业」才恢复
	# 夜里先结账、备好新一天的状态
	if day > 1:
		tutorial["active"] = false  # 教学只陪第一天
	menu_locked = false
	menu_price_tier = 1.0
	today_menu = default_menu()
	income = {"commission": 0, "loot": 0, "drink": 0}
	day_start_rep = rep
	drinks_served = 0
	restock_spent = 0
	today_festival = festival_of(day)
	_siege_progress()
	# 过期的限时营救：窗口期一过，失踪的熟客就此消失
	for q in quests.duplicate():
		if q.rescue_for != "" and q.deadline_day < day:
			quests.erase(q)
			_mark_gone(q.rescue_for, "救援的窗口期过去了")
	_refill_opening_board()
	spawn_timer = randf_range(3.0, 6.0)
	# 夜间补结推迟到玩家点「开始营业」之后（开店卡会预告）
	save_game()
	log_line("今天的委托板换了新告示，最高难度 Lv%d。" % max_level())
	_absent_regular_letters()
	_announce_world()
	_ensure_case_cycles()
	_maybe_start_case()
	_special_courier()
	# 未到期的特供：每天提醒备货
	for so in special_orders:
		var left := int(so["due_day"]) - day
		if left > 0:
			log_line("特供备忘：%s的【%s】还差 %d 天到期——备货放进库房。" % [
				str(FACTION_NAMES[so["faction"]]), str(so["item"]), left,
			])
	# 欠债还钱：当日收入优先还债。欠过线进的是危机窗口，不是当天判负
	var paydown: int = mini(debt, money)
	if paydown > 0:
		debt -= paydown
		money -= paydown
		log_line("用当日的收入还了 %d G 欠债（还剩 %d G）。" % [paydown, debt])
	if debt >= DEBT_CRISIS_LIMIT:
		if debt_crisis_start < 0:
			debt_crisis_start = day
			log_line("[color=#c97a63]欠债 %d G——债主放了话：%d 天内还不上，就收走这间店的钥匙。[/color]" % [debt, DEBT_CRISIS_DAYS])
		elif not game_over and day - debt_crisis_start > DEBT_CRISIS_DAYS:
			show_ending("loss_debt")
			return
		else:
			var left := DEBT_CRISIS_DAYS - (day - debt_crisis_start)
			log_line("[color=#c97a63]债主的期限还剩 %d 天——店里人心惶惶，客人少了，进货也贵了。[/color]" % maxi(0, left))
	elif debt_crisis_start >= 0:
		debt_crisis_start = -1
		log_line("[color=#e0b354]债总算还到线下了。债主的脸色好看了一些，店里也松了口气。[/color]")
	# 昨日余波：假货被买主认出，追款上门
	if fake_payback_due >= 0 and day >= fake_payback_due:
		var back: int = mini(money, fake_payback_amount)
		money -= back
		debt += fake_payback_amount - back
		add_rep(-2)
		log_line("[color=#c97a63]前几天收下的假货被买主认了出来——货款 %d G 被追回，店里的名声也跟着受损。[/color]" % fake_payback_amount)
		fake_payback_due = -1
		fake_payback_amount = 0
	# 昨日余波：上等物产的追加订单今天上板
	for fu in pending_followups.duplicate():
		if day >= int(fu["due_day"]):
			var fq: Quest = Quest.generate_with_title(str(fu["title"]), max_level(), world_flags())
			fq.title = str(fu["title"])
			fq.reward = int(round(fq.reward * float(fu["mul"])))
			fq.board_note = "老主顾点名续货，酬劳加了价。"
			quests.append(fq)
			log_line("[color=#e0b354]听了前两天那批上等货的消息，一位老主顾托信使送来了追加订单。[/color]")
			pending_followups.erase(fu)
	# 昨日余波：打假委托上板
	if crackdown_due >= 0 and day >= crackdown_due and not crackdown_posted:
		quests.insert(0, Quest.make_crackdown(day + 3))
		crackdown_posted = true
		log_line("[color=#c97a63]那批假货闹得人心惶惶，公会贴出了追查假货来路的委托。[/color]")
	# 打假成功后的安静期结束，假货率恢复如常
	if fake_quiet_until > 0 and day > fake_quiet_until:
		fake_quiet_until = 0
		Quest.fake_mul = 1.0
	# 状态就绪，进入开店卡（菜单可改，点「开始营业」才真正开门）
	show_opening()


# ---------- 进货 / 口碑 / 存档 ----------

func open_stock_panel() -> void:
	refresh_stock_ui()
	stock_panel.show()


func refresh_stock_ui() -> void:
	var crisis_note := "\n⚠ 欠债危机中：货源紧张，进货涨价两成五。" if debt_crisis_start >= 0 else ""
	stock_info.text = "当前库存：🍺麦酒 %d · 🍖烤肉 %d\n售价：麦酒 8 G / 烤肉 15 G\n厨房食材：%d 份\n钱袋：%d G%s" % [
		stock["麦酒"], stock["烤肉"], int(kitchen.get("食材", 0)), money, crisis_note,
	]
	# 库房：入库战利品逐件变卖
	for c in storage_list.get_children():
		c.queue_free()
	storage_info.text = "库房（%d/%d）——节庆日卖价上浮，囤过 %d 天会跌价：" % [
		storage.size(), storage_capacity(), STORAGE_DROP_DAYS,
	]
	if storage.is_empty():
		var empty := Label.new()
		empty.text = "库房空空如也。验收时选「入库待涨」的货会放在这里。"
		storage_list.add_child(empty)
	for i in storage.size():
		var item: Dictionary = storage[i]
		if bool(item.get("sample", false)):
			var lb := Label.new()
			lb.text = "《全鉴》留样：%s（打烊后归还）" % str(item["name"])
			storage_list.add_child(lb)
			continue
		if bool(item.get("notary", false)):
			var jidx := -1
			for j in notary_jobs.size():
				if str(notary_jobs[j]["item"]) == str(item["name"]):
					jidx = j
					break
			var nl := Label.new()
			if jidx >= 0:
				nl.text = "公证暂扣：%s（第 %d 天前出意见——真/存疑/假）" % [str(item["name"]), int(notary_jobs[jidx]["due_day"])]
			else:
				nl.text = "公证暂扣：%s" % str(item["name"])
			storage_list.add_child(nl)
			if jidx >= 0:
				var hrow := HBoxContainer.new()
				var vb := Button.new()
				vb.text = "真"
				vb.pressed.connect(func(): _notary_verdict(jidx, "real"))
				var ub := Button.new()
				ub.text = "存疑"
				ub.pressed.connect(func(): _notary_verdict(jidx, "unsure"))
				var fb := Button.new()
				fb.text = "假"
				fb.pressed.connect(func(): _notary_verdict(jidx, "fake"))
				hrow.add_child(vb)
				hrow.add_child(ub)
				hrow.add_child(fb)
				storage_list.add_child(hrow)
			continue
		var b := Button.new()
		var tag := ""
		for so in special_orders:
			if str(so["item"]) == str(item["name"]):
				tag = "（特供备货）"
				break
		b.text = "卖 %s%s（市价 %d G）" % [str(item["name"]), tag, storage_price(item)]
		var idx := i
		b.pressed.connect(func():
			if idx >= storage.size():
				return
			var it: Dictionary = storage[idx]
			var gain: int = storage_price(it)
			money += gain
			income["loot"] += gain
			storage.remove_at(idx)
			play_sfx("coin")
			log_line("从库房卖出%s，入账 %s。" % [str(it["name"]), gold(gain)])
			refresh_stock_ui()
			update_hud()
			save_game()
		)
		storage_list.add_child(b)
	buy_ale_btn.text = "🍺 麦酒 +5（-%d G）" % [RESTOCK_PRICE["麦酒"][0] * RESTOCK_PRICE["麦酒"][1]]
	buy_meat_btn.text = "🍖 烤肉 +3（-%d G）" % [RESTOCK_PRICE["烤肉"][0] * RESTOCK_PRICE["烤肉"][1]]


func buy_stock(kind: String) -> void:
	var unit: int = RESTOCK_PRICE[kind][0]
	var count: int = RESTOCK_PRICE[kind][1]
	var crisis_mul := 1.25 if debt_crisis_start >= 0 else 1.0  # 欠债危机：供应商也敢加价
	var cost: int = int(round(unit * count * float(today_festival.get("restock_mul", 1.0)) * crisis_mul))
	# 山道起雾商队误期：偶发进不到货
	if world_flags().get("pass_fog", false) and randf() < 0.25:
		log_line("[color=#c97a63]山道起雾，商队误了期——今天进不到%s。[/color]" % kind)
		return
	if money < cost:
		log_line("[color=#c97a63]钱袋不够进货%s（需要 %d G）。[/color]" % [kind, cost])
		return
	money -= cost
	restock_spent += cost
	stock[kind] += count
	play_sfx("coin")
	log_line("补货：%s +%d，支出 %s。" % [kind, count, gold(-cost)])
	if stock_panel.visible:
		refresh_stock_ui()
	update_hud()
	save_game()


func collect_save_data() -> Dictionary:
	var quest_list: Array = []
	for q in quests:
		quest_list.append(q.to_dict())
	var adv_list: Array = []
	for a in adventurers:
		if is_instance_valid(a):
			adv_list.append(a.to_dict())
	return {
		"version": SAVE_VERSION,
		"day": day, "money": money, "rep": rep, "hour": hour,
		"stock_ale": stock["麦酒"], "stock_meat": stock["烤肉"],
		"day_start_rep": day_start_rep,
		"income_commission": income["commission"],
		"income_loot": income["loot"],
		"income_drink": income["drink"],
		"restock_spent": restock_spent,
		"drinks_served": drinks_served,
		"spawn_timer": spawn_timer,
		"closing": closing,
		"report_mode": report_mode,
		"quests": quest_list,
		"adventurers": adv_list,
		"overnight": overnight_quests.duplicate(),
		"lore": lore_unlocked.duplicate(true),
		"shop_rank": shop_rank,
		"rank_deeds": rank_deeds,
		"regulars": regulars_state.duplicate(true),
		"extra_regulars": Regulars.EXTRA_DEFS.duplicate(true),
		"tutorial": tutorial.duplicate(true),
		"storage": storage.duplicate(true),
		"kitchen": kitchen.duplicate(true),
		"menu_price_tier": menu_price_tier,
		"today_menu": today_menu.duplicate(true),
		"menu_locked": menu_locked,
		"serves_done": serves_done,
		"faction_attitude": faction_attitude.duplicate(true),
		"siege": siege.duplicate(true),
		"manual": manual_unlocked.duplicate(true),
		"manual_archived": manual_archived.duplicate(true),
		"special_orders": special_orders.duplicate(true),
		"special_penalty_faction": special_penalty_faction,
		"special_penalty_until": special_penalty_until,
		"intel_state": intel_state.duplicate(true),
		"notary_jobs": notary_jobs.duplicate(true),
		"pending_case": pending_case.duplicate(true),
		"game_over": game_over,
		"debt": debt,
		"debt_crisis_start": debt_crisis_start,
		"ending_kind": ending_kind,
		"fake_payback_due": fake_payback_due,
		"fake_payback_amount": fake_payback_amount,
		"pending_followups": pending_followups.duplicate(true),
		"crackdown_due": crackdown_due,
		"crackdown_posted": crackdown_posted,
		"fake_quiet_until": fake_quiet_until,
	}


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(collect_save_data()))
	f.close()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	apply_save_data(data)


func apply_save_data(data: Dictionary) -> void:
	day = int(data.get("day", 1))
	money = int(data.get("money", 100))
	rep = clampi(int(data.get("rep", 50)), 0, 100)
	day_start_rep = clampi(int(data.get("day_start_rep", rep)), 0, 100)
	stock = STOCK_DEFAULT.duplicate()
	stock["麦酒"] = int(data.get("stock_ale", STOCK_DEFAULT["麦酒"]))
	stock["烤肉"] = int(data.get("stock_meat", STOCK_DEFAULT["烤肉"]))
	if int(data.get("version", 1)) < 2:
		# v1 及更早的浅档才走降级；v2 档按深档读取（缺的新字段用默认值补齐）
		_loaded_deep = false
		return
	_loaded_deep = true
	hour = float(data.get("hour", 0.0))
	closing = bool(data.get("closing", false))
	report_mode = str(data.get("report_mode", ""))
	spawn_timer = float(data.get("spawn_timer", 4.0))
	income = {
		"commission": int(data.get("income_commission", 0)),
		"loot": int(data.get("income_loot", 0)),
		"drink": int(data.get("income_drink", 0)),
	}
	restock_spent = int(data.get("restock_spent", 0))
	drinks_served = int(data.get("drinks_served", 0))
	quests.clear()
	var qlist: Variant = data.get("quests", [])
	if qlist is Array:
		for q in qlist:
			if q is Dictionary:
				quests.append(Quest.from_dict(q))
	overnight_quests = []
	var olist: Variant = data.get("overnight", [])
	if olist is Array:
		for item in olist:
			if item is Dictionary:
				overnight_quests.append(item)
	_clear_adventurers()
	var alist: Variant = data.get("adventurers", [])
	if alist is Array:
		for item in alist:
			if item is Dictionary:
				_restore_adventurer(item, true)
	lore_unlocked = {}
	var ldata: Variant = data.get("lore", {})
	if ldata is Dictionary:
		for k in ldata.keys():
			var item: Variant = ldata[k]
			if item is Dictionary:
				lore_unlocked[str(k)] = {
					"level": str(item.get("level", "hearsay")),
					"day": int(item.get("day", day)),
					"source": str(item.get("source", "")),
				}
	shop_rank = clampi(int(data.get("shop_rank", 0)), 0, RANKS.size() - 1)
	rank_deeds = int(data.get("rank_deeds", 0))
	game_over = bool(data.get("game_over", false))
	debt = int(data.get("debt", 0))
	debt_crisis_start = int(data.get("debt_crisis_start", -1))
	ending_kind = str(data.get("ending_kind", ""))
	fake_payback_due = int(data.get("fake_payback_due", -1))
	fake_payback_amount = int(data.get("fake_payback_amount", 0))
	pending_followups = []
	var pudata: Variant = data.get("pending_followups", [])
	if pudata is Array:
		for item in pudata:
			if item is Dictionary:
				pending_followups.append(item)
	crackdown_due = int(data.get("crackdown_due", -1))
	crackdown_posted = bool(data.get("crackdown_posted", false))
	fake_quiet_until = int(data.get("fake_quiet_until", 0))
	if fake_quiet_until > day:
		Quest.fake_mul = 0.5
	var sdata: Variant = data.get("siege", {})
	if sdata is Dictionary:
		for k in siege.keys():
			if sdata.has(k):
				siege[k] = sdata[k]
	manual_unlocked = {}
	manual_archived = {}
	special_orders = []
	special_penalty_faction = ""
	special_penalty_until = 0
	intel_state = {}
	notary_jobs = []
	var mdata: Variant = data.get("manual", {})
	if mdata is Dictionary:
		for k in mdata.keys():
			manual_unlocked[str(k)] = true
	manual_archived = {}
	var adata: Variant = data.get("manual_archived", {})
	if adata is Dictionary:
		for k in adata.keys():
			manual_archived[str(k)] = int(adata[k])
	special_orders = []
	var spdata: Variant = data.get("special_orders", [])
	if spdata is Array:
		for item in spdata:
			if item is Dictionary:
				special_orders.append(item)
	special_penalty_faction = str(data.get("special_penalty_faction", ""))
	special_penalty_until = int(data.get("special_penalty_until", 0))
	pending_case = {}
	var pcdata: Variant = data.get("pending_case", {})
	if pcdata is Dictionary and not pcdata.is_empty():
		pending_case = pcdata
	notary_jobs = []
	var njdata: Variant = data.get("notary_jobs", [])
	if njdata is Array:
		for njitem in njdata:
			if njitem is Dictionary:
				notary_jobs.append(njitem)
	intel_state = {}
	var idata: Variant = data.get("intel_state", {})
	if idata is Dictionary:
		for k in idata.keys():
			if idata[k] is Dictionary:
				intel_state[str(k)] = idata[k]
	regulars_state = {}
	var regdata: Variant = data.get("regulars", {})
	if regdata is Dictionary:
		for k in regdata.keys():
			var ritem: Variant = regdata[k]
			if ritem is Dictionary:
				regulars_state[str(k)] = ritem
	# 转正的新人熟客定义随存档恢复（否则重启后"新熟人"会消失）
	Regulars.EXTRA_DEFS = []
	var xdata: Variant = data.get("extra_regulars", [])
	if xdata is Array:
		for item in xdata:
			if item is Dictionary:
				Regulars.EXTRA_DEFS.append(item)
	ensure_regulars_state()
	# 第一日教学状态：旧档没有此键时保持关闭
	tutorial = {
		"active": false, "dispatch": false, "loot": false, "serve": false,
		"novice_spawned": false, "drink_spawned": false,
	}
	var tdata: Variant = data.get("tutorial", {})
	if tdata is Dictionary:
		for k in tutorial.keys():
			if tdata.has(k):
				tutorial[k] = bool(tdata[k])
	if day > 1:
		tutorial["active"] = false
	storage = []
	var stdta: Variant = data.get("storage", [])
	if stdta is Array:
		for item in stdta:
			if item is Dictionary:
				storage.append(item)
	kitchen = { "食材": 0 }
	var kdata: Variant = data.get("kitchen", {})
	if kdata is Dictionary:
		kitchen["食材"] = int(kdata.get("食材", 0))
	menu_price_tier = float(data.get("menu_price_tier", 1.0))
	today_menu = []
	var menudata: Variant = data.get("today_menu", [])
	if menudata is Array:
		for dname in menudata:
			today_menu.append(str(dname))
	menu_locked = bool(data.get("menu_locked", false))
	serves_done = int(data.get("serves_done", 0))
	faction_attitude = { "manor": 0, "caravan": 0, "pilgrims": 0, "bandits": -1 }
	var fdata: Variant = data.get("faction_attitude", {})
	if fdata is Dictionary:
		for k in FACTION_NAMES.keys():
			if fdata.has(k):
				faction_attitude[k] = clampi(int(fdata[k]), -3, 3)
	ensure_starting_lore(true)
	_refresh_board_notes()
	_rebuild_party_draft()


func _restore_adventurer(data: Dictionary, resume_motion: bool) -> Adventurer:
	var a := Adventurer.new()
	a.apply_save(data)
	floor_node.add_child(a)
	a.arrived.connect(_on_adv_arrived.bind(a))
	a.patience_out.connect(_on_adv_impatient.bind(a))
	adventurers.append(a)
	if a.seat_index >= 0 and a.seat_index < seat_taken.size():
		seat_taken[a.seat_index] = a
	if resume_motion:
		_resume_adventurer(a)
	return a


func _resume_adventurer(a: Adventurer) -> void:
	match a.state:
		Adventurer.State.ENTERING, Adventurer.State.QUEUEING:
			if a.queue_index >= 0 and a.queue_index < QUEUE_SLOTS.size():
				a.move_to(QUEUE_SLOTS[a.queue_index])
		Adventurer.State.DEPARTING, Adventurer.State.LEAVING:
			var y := a.position.y if a.position.y > 0.0 else TAVERN_FLOOR_Y
			a.visible = true
			a.move_to(Vector2(EXIT_X, y))
		Adventurer.State.ON_QUEST:
			a.visible = false
		Adventurer.State.RETURNING:
			a.visible = true
			a.move_to(COUNTER_POS)
		Adventurer.State.DELIVER:
			a.visible = true
			a.position = COUNTER_POS
			a.bubble = "quest"
		Adventurer.State.TO_TAVERN:
			if a.seat_index >= 0:
				a.move_path([Vector2(SEATS[a.seat_index].x, TAVERN_FLOOR_Y), SEATS[a.seat_index]])
		Adventurer.State.SEATED:
			if a.seat_index >= 0:
				a.position = SEATS[a.seat_index]
				a.size_scale = SIT_SCALE
			var tw := create_tween()
			tw.tween_interval(randf_range(1.2, 3.0))
			tw.tween_callback(func(): _place_order(a))
		Adventurer.State.WAIT_DRINK:
			if a.seat_index >= 0:
				a.position = SEATS[a.seat_index]
				a.size_scale = SIT_SCALE
			a.bubble = "beer"
		Adventurer.State.DRINKING:
			if a.seat_index >= 0:
				a.position = SEATS[a.seat_index]
				a.size_scale = SIT_SCALE
			var tw2 := create_tween()
			tw2.tween_interval(randf_range(4.0, 7.0))
			tw2.tween_callback(func():
				if is_instance_valid(a) and a.state == Adventurer.State.DRINKING:
					log_line("这位%s心满意足地离开了。" % rank_class(a))
					leave(a)
			)
		Adventurer.State.WOUNDED_RETURN:
			a.visible = true
			a.set_wounded_look(true)
			a.move_to(COUNTER_POS)
		Adventurer.State.FORMED_READY:
			# 自发小队存档恢复：队长回到前台待命，队员隐藏
			a.visible = a.is_party_leader
			if a.is_party_leader:
				a.position = COUNTER_POS


func _clear_adventurers() -> void:
	party_draft.clear()
	board_for_party = false
	for a in adventurers.duplicate():
		if is_instance_valid(a):
			if a.seat_index >= 0 and a.seat_index < seat_taken.size():
				seat_taken[a.seat_index] = null
			a.queue_free()
	adventurers.clear()
	seat_taken = [null, null, null]
	selected = null
	pending_adv = null
	pending_loot = {}


func reset_save() -> void:
	get_tree().paused = false
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	_clear_adventurers()
	overnight_quests.clear()
	lore_unlocked.clear()
	lore_selected = ""
	Adventurer.reset_name_pool()
	_loaded_deep = false
	day = 1
	money = 100
	rep = 50
	day_start_rep = 50
	shop_rank = 0
	rank_deeds = 0
	regulars_state = {}
	Regulars.EXTRA_DEFS.clear()
	tutorial = {
		"active": true, "dispatch": false, "loot": false, "serve": false,
		"novice_spawned": false, "drink_spawned": false,
	}
	storage = []
	kitchen = { "食材": 0 }
	menu_price_tier = 1.0
	today_menu = ["麦酒", "烤肉", KITCHEN_DISH]
	menu_locked = false
	serves_done = 0
	serving_adv = null
	faction_attitude = { "manor": 0, "caravan": 0, "pilgrims": 0, "bandits": -1 }
	game_over = false
	ending_kind = ""
	debt = 0
	debt_crisis_start = -1
	fake_payback_due = -1
	fake_payback_amount = 0
	pending_followups.clear()
	crackdown_due = -1
	crackdown_posted = false
	fake_quiet_until = 0
	Quest.fake_mul = 1.0
	book_mode = false
	book_page_id = ""
	manual_archived = {}
	special_orders = []
	special_penalty_faction = ""
	special_penalty_until = 0
	manual_unlocked = {}
	siege = {
		"wave": 0, "active": false, "phase": "", "target_day": 0, "scout_posted": false,
		"scout_done": false, "defense_points": 0, "strength": 4, "held": false,
		"decided": false, "done": false, "cooldown_until_day": 0, "warned": false,
		"log": "", "first_held": false,
	}
	stock = STOCK_DEFAULT.duplicate()
	restock_spent = 0
	drinks_served = 0
	income = {"commission": 0, "loot": 0, "drink": 0}
	_refill_opening_board()
	hour = 0.0
	closing = false
	started = false
	spawn_timer = 4.0
	report_mode = ""
	if log_text != null:
		log_text.clear()
	log_line("[color=#e0b354]进度已重置，从第 1 天重新开始。[/color]")
	ensure_starting_lore(true)
	if stock_panel.visible:
		refresh_stock_ui()
	update_hud()
	show_opening()
	save_game()


# ---------- 世界见闻 ----------

func ensure_starting_lore(silent := true) -> void:
	for id in WorldLore.STARTING_IDS:
		unlock_lore(id, "confirmed", "开店", silent)


func unlock_lore(id: String, level: String, source: String, silent := false) -> bool:
	if id.is_empty():
		return false
	var e: Dictionary = WorldLore.entry(id)
	if e.is_empty():
		return false
	var prev: Dictionary = lore_unlocked.get(id, {})
	var prev_rank := WorldLore.level_rank(str(prev.get("level", "")))
	var new_rank := WorldLore.level_rank(level)
	if new_rank <= prev_rank:
		return false
	lore_unlocked[id] = { "level": level, "day": day, "source": source }
	if not silent:
		var kind := WorldLore.kind_name(int(e.get("kind", 0)))
		if prev.is_empty():
			log_line("[color=#e0b354]见闻已记：%s（%s）[/color]" % [e["title"], kind])
		else:
			log_line("[color=#e0b354]见闻补全：%s（已核实）[/color]" % e["title"])
		_refresh_lore_button()
		if lore_panel.visible:
			rebuild_lore_list()
	return true


func _unlock_quest_lore(q: Quest, level: String, source: String) -> void:
	if q == null:
		return
	var id := q.lore_id
	if id.is_empty():
		id = WorldLore.id_for_title(q.title)
	if id != "":
		unlock_lore(id, level, source)
	# 信使、巡礼、商队委托同时揭开相关地点
	if q.title == "护送加急信使":
		unlock_lore("place_post_road", level, source)
	elif q.title == "护送商队过山道":
		unlock_lore("person_caravan", level, source)
	elif q.title == "护送圣地巡礼团":
		unlock_lore("place_west_sanctum", level, source)


func _try_tavern_lore(a: Adventurer) -> void:
	var chat: Dictionary = WorldLore.pick_tavern_chat(lore_unlocked, day, rep, world_flags())
	if chat.is_empty():
		return
	log_line("%s 一边喝着%s，一边说：「%s」" % [rank_class(a), a.order_name, chat["line"]])
	if bool(chat.get("do_unlock", false)) and str(chat.get("id", "")) != "":
		unlock_lore(str(chat["id"]), "hearsay", "酒馆闲聊")


func _today_lore_titles() -> Array:
	var titles: Array = []
	for id in lore_unlocked.keys():
		var rec: Dictionary = lore_unlocked[id]
		if int(rec.get("day", 0)) != day:
			continue
		var e: Dictionary = WorldLore.entry(str(id))
		if not e.is_empty():
			titles.append(e["title"])
	return titles


func _today_lore_report() -> String:
	var titles: Array = _today_lore_titles()
	if titles.is_empty():
		return "\n\n今日未见新的见闻。"
	return "\n\n今日新记下见闻：%s。" % "、".join(titles)


func _refresh_lore_button() -> void:
	if lore_button == null:
		return
	lore_button.text = "📖 见闻"


func _build_lore_filters() -> void:
	for c in lore_filter_row.get_children():
		c.queue_free()
	var opts := [["all", "全部"], ["place", "地点"], ["person", "人物"], ["rumor", "传闻"], ["relic", "物证"]]
	for opt in opts:
		var btn := Button.new()
		btn.text = opt[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_lore_filter.bind(opt[0]))
		lore_filter_row.add_child(btn)


func _on_lore_filter(fid: String) -> void:
	lore_filter = fid
	rebuild_lore_list()


func open_lore_panel() -> void:
	if lore_selected.is_empty() or not lore_unlocked.has(lore_selected):
		# 默认打开最近记下的一条
		var latest := ""
		var latest_day := -1
		for id in lore_unlocked.keys():
			var d := int(lore_unlocked[id].get("day", 0))
			if d >= latest_day:
				latest_day = d
				latest = str(id)
		lore_selected = latest
	rebuild_lore_list()
	lore_panel.show()


func rebuild_lore_list() -> void:
	for c in lore_list.get_children():
		c.queue_free()
	var n := lore_unlocked.size()
	var total := WorldLore.entry_count()
	lore_hint.text = "已记录 %d / %d 则。委托归来、验收战利品、酒馆闲聊都会写下新条目。尚未听过的不列在这里。" % [n, total]
	var shown := 0
	for e in WorldLore.all_entries():
		var id: String = e["id"]
		if not lore_unlocked.has(id):
			continue
		if lore_filter == "place" and int(e["kind"]) != WorldLore.Kind.PLACE:
			continue
		if lore_filter == "person" and int(e["kind"]) != WorldLore.Kind.PERSON:
			continue
		if lore_filter == "rumor" and int(e["kind"]) != WorldLore.Kind.RUMOR:
			continue
		if lore_filter == "relic" and int(e["kind"]) != WorldLore.Kind.RELIC:
			continue
		shown += 1
		var rec: Dictionary = lore_unlocked[id]
		var level := str(rec.get("level", "hearsay"))
		var mark := "已核实" if level == "confirmed" else "听闻"
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 14)
		btn.text = "【%s·%s】%s\n%s" % [WorldLore.kind_name(int(e["kind"])), mark, e["title"], e["summary"]]
		btn.pressed.connect(_on_lore_picked.bind(id))
		lore_list.add_child(btn)
	if shown == 0:
		var empty := Label.new()
		empty.text = "这一类还没有记下任何见闻。"
		lore_list.add_child(empty)
	_show_lore_detail(lore_selected)


func _on_lore_picked(id: String) -> void:
	lore_selected = id
	_show_lore_detail(id)


func _show_lore_detail(id: String) -> void:
	if id.is_empty() or not lore_unlocked.has(id):
		lore_detail.text = "先从上面点开一则已记下的见闻。"
		return
	var e: Dictionary = WorldLore.entry(id)
	var rec: Dictionary = lore_unlocked[id]
	var level := str(rec.get("level", "hearsay"))
	var mark := "已核实" if level == "confirmed" else "听闻未核"
	lore_detail.text = "%s（%s · %s）\n记下于第 %d 天 · 来源：%s\n\n%s" % [
		e["title"], WorldLore.kind_name(int(e["kind"])), mark,
		int(rec.get("day", 1)), str(rec.get("source", "未知")),
		WorldLore.body_for(e, level),
	]
	_refresh_intel_actions(id)


# ---------- 情报行动（见闻详情底部） ----------

func _intel_rec(id: String) -> Dictionary:
	if not intel_state.has(id):
		intel_state[id] = { "sold": false, "suppressed": false, "stale": false, "posted": false }
	return intel_state[id]


func _refresh_intel_actions(id: String) -> void:
	var row := $UI/LorePanel/LoreBox/IntelActionRow
	if id.is_empty() or not lore_unlocked.has(id):
		row.visible = false
		return
	row.visible = true
	var rec: Dictionary = _intel_rec(id)
	var level := str(lore_unlocked[id].get("level", "hearsay"))
	var fid0 := str(FACTION_BY_LORE.get(id, ""))
	intel_post_btn.text = "📢 公开上板"
	intel_post_btn.disabled = rec.get("posted", false) or rec.get("suppressed", false) or rec.get("stale", false) or level != "confirmed"
	intel_sell_btn.text = "💰 私下卖出（%d–%d G）" % [INTEL_PRICE_CONFIRMED[0], INTEL_PRICE_CONFIRMED[1]] if level == "confirmed" else "💰 私下卖出（%d–%d G）" % [INTEL_PRICE_HEARSAY[0], INTEL_PRICE_HEARSAY[1]]
	var sell_hint := ""
	if fid0 != "":
		sell_hint = "（会得罪%s）" % str(FACTION_NAMES[fid0])
	intel_sell_btn.text += sell_hint
	intel_sell_btn.disabled = rec.get("sold", false) or rec.get("suppressed", false) or rec.get("stale", false)
	intel_hold_btn.text = "🤐 压住这条消息"
	intel_hold_btn.disabled = rec.get("sold", false) or rec.get("suppressed", false) or rec.get("stale", false)


func _intel_act(act: String) -> void:
	var id := lore_selected
	if id.is_empty() or not lore_unlocked.has(id):
		return
	var rec: Dictionary = _intel_rec(id)
	var e: Dictionary = WorldLore.entry(id)
	var title := str(e.get("title", id))
	var level := str(lore_unlocked[id].get("level", "hearsay"))
	var fid0 := str(FACTION_BY_LORE.get(id, ""))
	match act:
		"post":
			if level != "confirmed" or bool(rec.get("posted", false)) or bool(rec.get("stale", false)) or bool(rec.get("suppressed", false)):
				return
			var q: Quest = Quest.generate(max_level(), world_flags())
			q.board_note = "【情报上板】依据你记下的「%s」——今日可接。" % title
			quests.append(q)
			rec["posted"] = true
			add_rep(INTEL_POST_REP)
			log_line("[color=#e0b354]你把「%s」公开上了委托板——共享情报，街坊都领你的情。[/color]" % title)
		"sell":
			if bool(rec.get("sold", false)) or bool(rec.get("stale", false)) or bool(rec.get("suppressed", false)):
				return
			var pool: Array = ["manor", "caravan", "pilgrims"]
			if fid0 != "" and pool.has(fid0):
				pool.erase(fid0)
			var buyer: String = str(pool[randi_range(0, pool.size() - 1)])
			var lo: int = INTEL_PRICE_CONFIRMED[0] if level == "confirmed" else INTEL_PRICE_HEARSAY[0]
			var hi: int = INTEL_PRICE_CONFIRMED[1] if level == "confirmed" else INTEL_PRICE_HEARSAY[1]
			var price := randi_range(lo, hi)
			money += price
			faction_attitude[buyer] = clampi(int(faction_attitude.get(buyer, 0)) + 1, -3, 3)
			var extra := ""
			if fid0 != "" and FACTION_NAMES.has(fid0):
				faction_attitude[fid0] = clampi(int(faction_attitude.get(fid0, 0)) - 1, -3, 3)
				extra = "；%s事后得知，脸色很不好看（态度 −1）" % str(FACTION_NAMES[fid0])
			rec["sold"] = true
			play_sfx("coin")
			log_line("你私下把「%s」卖给了%s，得 %s，他们的态度更好了%s。" % [title, str(FACTION_NAMES[buyer]), gold(price), extra])
		"hold":
			if bool(rec.get("sold", false)) or bool(rec.get("stale", false)) or bool(rec.get("suppressed", false)):
				return
			rec["suppressed"] = true
			if randf() < INTEL_STALE_CHANCE:
				rec["stale"] = true
				log_line("[color=#c97a63]「%s」被你压在了手里——过了几天，这条消息没了时效，卖不出也上不了板。[/color]" % title)
			else:
				log_line("「%s」被你压在了手里——先按着不动，兴许还有用。" % title)
	_refresh_intel_actions(id)
	rebuild_lore_list()
	update_hud()
	save_game()


# ---------- 柜台公证 ----------

## 接下公证：物件暂扣入库占位，同时打开检验台供玩家查验
func _accept_notary(a: Adventurer) -> void:
	if a == null or not is_instance_valid(a) or not bool(a.notary):
		return
	if storage.size() >= storage_capacity():
		log_line("[color=#c97a63]库房满了——公证的物件没地方暂扣，先腾个位置。[/color]")
		return
	var job := {
		"item": str(a.notary_item), "tier": str(a.notary_tier),
		"fee": int(a.notary_fee), "faction": str(a.notary_faction),
		"due_day": day + int(NOTARY_DAYS[randi_range(0, NOTARY_DAYS.size() - 1)]),
	}
	notary_jobs.append(job)
	storage.append({ "name": str(a.notary_item), "value": 0, "day_in": day, "notary": true })
	log_line("公证暂扣：%s（第 %d 天前出意见）。先用检验台查验，再到【🛒 进货】的库房里出意见。" % [
		str(a.notary_item), int(job["due_day"]),
	])
	a.notary = false
	a.notary_item = ""
	leave(a)
	selected = null
	_open_notary_inspect(job)
	save_game()


## 公证检验台：伪 pending_loot 驱动，pending_adv 为空——工具可用、不扣耐心
func _open_notary_inspect(job: Dictionary) -> void:
	notary_inspect_job = job
	pending_loot = {
		"name": str(job["item"]), "tier": str(job["tier"]),
		"clues": Quest.roll_clues(str(job["tier"])),
		"value": 0, "fake": str(job["tier"]) == "fake", "desc": "公证件——委托人请公会出具柜台意见。",
	}
	pending_adv = null
	pending_revealed = {}
	pending_inspect_count = 0
	panel_time_cost = 0.0
	loot_view.setup(str(pending_loot["tier"]), str(pending_loot["name"]))
	book_page_id = str(pending_loot["name"])
	if not manual_unlocked.has(book_page_id) and AppraisalManual.has_entry(book_page_id):
		manual_unlocked[book_page_id] = true
	_loot_buttons_for_notary()
	_refresh_loot_desc()
	get_tree().paused = true
	loot_panel.show()


## 公证模式下按钮区：收下/拒收/处置行都藏，仅留"合上检验台"
func _loot_buttons_for_notary() -> void:
	loot_title.text = "公证查验：%s" % str(notary_inspect_job.get("item", ""))
	loot_btn.visible = false
	loot_close.visible = true
	loot_close.text = "合上检验台（意见在库房出）"
	result_row.visible = false


func _close_notary_inspect() -> void:
	loot_panel.hide()
	get_tree().paused = false
	advance_game_time(panel_time_cost)
	loot_close.text = "拒收（原物退还）"
	notary_inspect_job = {}
	pending_loot = {}
	pending_revealed = {}
	pending_inspect_count = 0
	panel_time_cost = 0.0
	save_game()


## 出意见：对=酬谢+势力+1；错=口碑-2+势力-1；存疑=半酬。物件退回
func _notary_verdict(idx: int, verdict: String) -> void:
	if idx >= notary_jobs.size():
		return
	var job: Dictionary = notary_jobs[idx]
	# 熟客个案的证物意见：判对 rel+3，判错 rel-2
	if job.has("case_id"):
		var cid := str(job["case_id"])
		var cname := str(Regulars.def(cid).get("name", cid))
		notary_jobs.remove_at(idx)
		for it2 in storage.duplicate():
			if bool(it2.get("notary", false)) and str(it2["name"]) == str(job["item"]):
				storage.erase(it2)
				break
		var agree: bool = (verdict == "fake") == (str(job["tier"]) == "fake")
		if verdict == "unsure":
			log_line("你说「拿不准」。%s抿着嘴把证物袋收了回去。" % cname)
		elif agree:
			_add_rel(cid, 3)
			log_line("[color=#e0b354]你验完证物袋给出意见——和事实对上了。%s长出一口气：「这公会的眼光，信得过。」[/color]" % cname)
		else:
			_add_rel(cid, -2)
			log_line("[color=#c97a63]你验完证物袋给出意见——却和事实相反。%s看着你，眼睛里的光暗了下去。[/color]" % cname)
		if not pending_case.is_empty() and str(pending_case.get("id", "")) == cid:
			pending_case = {}
			regulars_state[cid]["case_due_day"] = day + CASE_CYCLE[0] + randi_range(0, CASE_CYCLE[1])
		refresh_stock_ui()
		update_hud()
		save_game()
		return
	var tier := str(job["tier"])
	var fname := str(FACTION_NAMES.get(str(job["faction"]), "委托人"))
	notary_jobs.remove_at(idx)
	# 库房占位退回
	for it in storage.duplicate():
		if bool(it.get("notary", false)) and str(it["name"]) == str(job["item"]):
			storage.erase(it)
			break
	var fee := int(job["fee"])
	if verdict == "unsure":
		var half := maxi(1, int(round(float(fee) * 0.5)))
		money += half
		income["loot"] += half
		log_line("柜台意见「存疑」：物件交还，%s付了一半酬谢 %s。" % [fname, gold(half)])
	elif (verdict == "real") == (tier != "fake"):
		# 意见与真伪相符（real 对非假；fake 对假）
		money += fee
		income["loot"] += fee
		faction_attitude[str(job["faction"])] = clampi(int(faction_attitude.get(str(job["faction"]), 0)) + 1, -3, 3)
		play_sfx("coin")
		log_line("[color=#e0b354]柜台意见「%s」验对了——%s付了 %s，对公会的眼光更信了几分。[/color]" % [
			"真" if verdict == "real" else "假", fname, gold(fee),
		])
	else:
		add_rep(-2)
		faction_attitude[str(job["faction"])] = clampi(int(faction_attitude.get(str(job["faction"]), 0)) - 1, -3, 3)
		log_line("[color=#c97a63]柜台意见「%s」出错了——%s拂袖而去，公会的名声受损（口碑 -2）。[/color]" % [
			"真" if verdict == "real" else "假", fname,
		])
	refresh_stock_ui()
	update_hud()
	save_game()


## 打烊：到期的公证未出意见 → 按存疑退回
func _notary_settle_at_closing() -> void:
	for i in range(notary_jobs.size() - 1, -1, -1):
		var job: Dictionary = notary_jobs[i]
		if day >= int(job["due_day"]):
			_notary_verdict(i, "unsure")
			log_line("公证的%s到了期限，按「存疑」退回了委托人。" % str(job["item"]))


# ---------- 熟客个案 ----------

## 每日检查：谁的个案到期了——当天强制请TA上门拍板
func _maybe_start_case() -> void:
	if not pending_case.is_empty():
		return
	for id in regulars_state.keys():
		var st: Dictionary = regulars_state[id]
		if bool(st.get("gone", false)) or int(st.get("wounded_until_day", 0)) > day:
			continue
		if day < int(st.get("case_due_day", 0)):
			continue
		var kind := ""
		match str(id):
			"reg_grell":
				kind = "grell_solo"
			"reg_mira":
				kind = "mira_pick"
			"reg_quille":
				kind = "quille_prove"
			_:
				kind = "none"
		if kind == "none":
			st["case_due_day"] = day + CASE_CYCLE[0] + randi_range(0, CASE_CYCLE[1])
			continue
		pending_case = { "id": str(id), "kind": kind }
		var name := str(Regulars.def(str(id)).get("name", id))
		log_line("[color=#e0b354]%s 一进门就说：今天有件事，得请你拍板。[/color]" % name)
		spawn_adventurer(str(id))
		break


## 拍板：后果只改 rel 与随后几天的人际
func _case_decide(choice: String) -> void:
	var id := str(pending_case.get("id", ""))
	var kind := str(pending_case.get("kind", ""))
	if id == "" or not regulars_state.has(id):
		return
	var name := str(Regulars.def(id).get("name", id))
	var st: Dictionary = regulars_state[id]
	match kind:
		"grell_solo":
			# 格雷要独行接一张高危委托：盖章 / 劝他等队 / 暂缓
			match choice:
				"stamp":
					if randf() < 0.5:
						_add_rel(id, 2)
						log_line("[color=#e0b354]你给%s的独行委托盖了章——他回来了：「还是你懂我。」[/color]" % name)
					else:
						_add_rel(id, -1)
					st["wounded_until_day"] = day + 3
					st["was_wounded"] = true
					log_line("[color=#c97a63]%s 独行受了伤回来。他没怪你，但你心里不好受。[/color]" % name)
				"convince":
					_add_rel(id, 1)
					log_line("你劝%s等一队再走。他皱了皱眉，但点了头——「就听你一回。」" % name)
				_:
					log_line("你说「再想想」。%s耸耸肩：「行，不急今天。」" % name)
		"mira_pick":
			# 两队抢同一张护送告示：给米拉这边 / 让另一队先来
			match choice:
				"mira":
					_add_rel(id, 2)
					log_line("[color=#e0b354]你把告示给了%s这边——她带着队走了，另一支队伍认了。[/color]" % name)
				_:
					_add_rel(id, -1)
					log_line("[color=#c97a63]你让另一队先接了告示。%s没说什么，但记下了。[/color]" % name)
		"quille_prove":
			# 雀儿被指偷窃——证物袋请你掌眼：接下走检验台，意见按真伪影响 rel
			if choice == "accept":
				var tier := "fake" if randf() < 0.4 else ("common" if randf() < 0.6 else "inferior")
				var job := {
					"item": "被指偷窃的证物袋", "tier": tier, "fee": 0,
					"faction": "", "due_day": day + 2, "case_id": id,
				}
				notary_jobs.append(job)
				storage.append({ "name": "被指偷窃的证物袋", "value": 0, "day_in": day, "notary": true })
				log_line("雀儿把证物袋拍在柜台上：「你给掌掌眼——到底是不是我拿的。」")
				_open_notary_inspect(job)
				return
			log_line("你说「先放放」。雀儿咬着嘴唇走了。")
	# 个案了结：排下一轮
	pending_case = {}
	st["case_due_day"] = day + CASE_CYCLE[0] + randi_range(0, CASE_CYCLE[1])
	save_game()


func world_flags() -> Dictionary:
	return WorldLore.world_flags(day, lore_unlocked)


func _refill_opening_board() -> void:
	# 限时营救告示不会被日常刷新挤掉
	var rescues: Array[Quest] = []
	for q in quests:
		if q.rescue_for != "":
			rescues.append(q)
	quests = rescues
	# 攻城当天：委托板几乎都是守镇委托
	if siege["active"] and day == int(siege["target_day"]):
		var wdef: Dictionary = SIEGE_WAVES[int(siege["wave"])]
		for qd in wdef["quests"]:
			quests.append(Quest.make_defense(qd, int(siege["target_day"])))
		log_line("委托板上只剩下守镇口的告示。")
		return
	var count := 7 + int(today_festival.get("board_extra", 0))
	var filled: Array = Quest.fill_opening_board(max_level(), world_flags(), count)
	for q in filled:
		quests.append(q)
	# 势力态度：谁来发委托——好感势力的招牌委托上板，交恶的下板
	var signature := {
		"manor": "护卫贵族出游", "caravan": "护送商队过山道", "pilgrims": "护送圣地巡礼团",
	}
	for f in ["manor", "caravan", "pilgrims"]:
		var att := int(faction_attitude.get(f, 0))
		var sig: String = signature[f]
		var has := false
		for q in quests:
			if q.title == sig:
				has = true
				break
		if att >= 2 and not has:
			quests.append(Quest.generate_with_title(sig, max_level(), world_flags()))
		elif att <= -2 and has:
			for q in quests.duplicate():
				if q.title == sig:
					quests.erase(q)
	# 镇公所禁令：被禁类型的委托撤下
	if quest_ban_type >= 0 and quest_ban_until >= day:
		for q in quests.duplicate():
			if q.type == quest_ban_type:
				quests.erase(q)
	# 节日偏向：商路开春多护送、秋收多采集、巡礼团路过多护送
	if today_festival.has("escort_bias"):
		_generate_of_type(Quest.QuestType.ESCORT, int(round(float(today_festival["escort_bias"])) - 1))
	if today_festival.has("gather_bias"):
		_generate_of_type(Quest.QuestType.GATHER, int(round(float(today_festival["gather_bias"])) - 1))


func _refresh_board_notes() -> void:
	var flags: Dictionary = world_flags()
	for q in quests:
		WorldLore.apply_board_note(q, flags)


func _announce_world() -> void:
	var evts: Array = WorldLore.day_opening_lines(day, lore_unlocked, max_level())
	for ev in evts:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		var line := str(ev.get("log", ""))
		if line != "":
			log_line("[color=#e0b354]%s[/color]" % line)
		var uid := str(ev.get("unlock_id", ""))
		if uid != "":
			unlock_lore(uid, str(ev.get("unlock_level", "hearsay")), "镇上传闻")


func _remove_from_draft(a: Adventurer) -> void:
	if a == null:
		return
	if a in party_draft:
		party_draft.erase(a)
	if is_instance_valid(a):
		a.in_party_draft = false


func _rebuild_party_draft() -> void:
	party_draft.clear()
	for a in adventurers:
		if is_instance_valid(a) and a.in_party_draft and a.state == Adventurer.State.QUEUEING:
			if party_draft.size() < PARTY_MAX:
				party_draft.append(a)
			else:
				a.in_party_draft = false


func _member_names(members: Array) -> String:
	# 日常日志匿名：只报职类组合
	var bits: Array = []
	for m in members:
		if is_instance_valid(m) and not bits.has(m.class_name_str()):
			bits.append(m.class_name_str())
	return "、".join(bits)


func _party_log_name(a: Adventurer) -> String:
	# 日常日志匿名：单人=职阶职类；小队="一行（职类…）"
	if a == null:
		return "冒险者"
	if a.party_id == "":
		return rank_class(a)
	var mates: Array = _party_mates(a)
	var classes: Array = []
	for m in [a] + mates:
		if is_instance_valid(m) and not classes.has(m.class_name_str()):
			classes.append(m.class_name_str())
	return "一行（%s）" % "、".join(classes)


func _party_mates(a: Adventurer) -> Array:
	var out: Array = []
	if a == null or a.party_id == "":
		return out
	for other in adventurers:
		if other == a or not is_instance_valid(other):
			continue
		if other.party_id == a.party_id:
			out.append(other)
	return out


func _clear_party_id(a: Adventurer) -> void:
	if a == null or not is_instance_valid(a):
		return
	a.party_id = ""
	a.is_party_leader = false


# ---------- 熟客 / 店面职阶 / 改建 ----------

func ensure_regulars_state() -> void:
	for def in Regulars.DEFS:
		var id := str(def["id"])
		if regulars_state.has(id):
			continue
		var st: Dictionary = Regulars.blank_state(def)
		st["gone"] = false
		st["absent_until_day"] = 0
		st["wounded_until_day"] = 0
		st["was_wounded"] = false
		st["case_due_day"] = day + CASE_CYCLE[0] + randi_range(0, CASE_CYCLE[1])
		regulars_state[id] = st


## 熟客个案周期：旧档补 case_due_day
func _ensure_case_cycles() -> void:
	for id in regulars_state.keys():
		var st: Dictionary = regulars_state[id]
		if not st.has("case_due_day"):
			st["case_due_day"] = day + CASE_CYCLE[0] + randi_range(0, CASE_CYCLE[1])


func _eligible_regular(force_id := "") -> Dictionary:
	# 熟客出现机会约四成，其余为过路客；符合条件的熟客里随机挑一位
	var cands: Array = []
	if force_id != "":
		var fd: Dictionary = Regulars.def(force_id)
		var fst: Dictionary = regulars_state.get(force_id, {})
		if not fd.is_empty() and not bool(fst.get("gone", false)) \
				and day >= int(fst.get("absent_until_day", 0)) \
				and day >= int(fst.get("wounded_until_day", 0)) \
				and not _regular_on_site(force_id):
			return fd
		return {}
	if force_id == "" and randf() > Regulars.SPAWN_REGULAR_CHANCE:
		return {}
	for def in Regulars.DEFS:
		var id := str(def["id"])
		var st: Dictionary = regulars_state.get(id, {})
		if bool(st.get("gone", false)):
			continue
		if day < int(st.get("absent_until_day", 0)):
			continue
		if day < int(st.get("wounded_until_day", 0)):
			continue
		if _regular_on_site(id):
			continue
		var tier: int = int(def.get("level", 1))
		if tier > shop_rank + 2:
			continue
		var unlock: Dictionary = def.get("unlock", {})
		if not unlock.is_empty():
			var lid := str(unlock.get("lore_id", ""))
			var need_rank := WorldLore.level_rank(str(unlock.get("lore_level", "hearsay")))
			if WorldLore.level_rank(WorldLore.known_level(lore_unlocked, lid)) < need_rank:
				continue
			if tier > shop_rank + 1:
				continue
		cands.append(def)
	if cands.is_empty():
		return {}
	return cands[randi_range(0, cands.size() - 1)]


func _regular_on_site(id: String) -> bool:
	for a in adventurers:
		if is_instance_valid(a) and a.is_regular and a.regular_id == id:
			return true
	return false


func _add_rel(id: String, v: int) -> void:
	var st: Dictionary = regulars_state.get(id, {})
	if st.is_empty() or bool(st.get("gone", false)):
		return
	st["rel"] = maxi(0, int(st.get("rel", 0)) + v)
	var stage := Regulars.stage_for(int(st["rel"]))
	if stage > int(st.get("stage", 0)):
		st["stage"] = stage
		add_rep(1)
		# 同步在场小人的名牌阶段
		for a in adventurers:
			if is_instance_valid(a) and a.is_regular and a.regular_id == id:
				a.regular_stage = stage
		log_line("[color=#e0b354]%s 和这家公会的关系往前走了一步：%s。[/color]" % [
			str(Regulars.def(id).get("name", id)), Regulars.stage_name(stage),
		])


func _apply_failure_consequence(a: Adventurer) -> void:
	# 只有熟客、且风险已经很高（派单时预估成功率 < 45%）的失败，才会走到这里。
	var st: Dictionary = regulars_state.get(a.regular_id, {})
	if st.is_empty() or bool(st.get("gone", false)):
		return
	var roll := randf()
	var name: String = str(Regulars.def(a.regular_id).get("name", a.adv_name))
	if roll < 0.50:
		# 重伤归来：休养几天，只能养好伤再出门
		st["wounded_until_day"] = day + 3
		st["was_wounded"] = true
		st["rel"] = int(st.get("rel", 0)) + 1
		a.wounded_return = true
		a.visible = true
		a.position = SPAWN_POS
		a.state = Adventurer.State.WOUNDED_RETURN
		a.set_wounded_look(true)
		a.move_to(COUNTER_POS)
		log_line("[color=#c97a63]%s 被同伴抬了回来——伤得不轻，得好生休养几天。[/color]" % name)
	elif roll < 0.85:
		# 失踪：委托板上出现限时营救
		st["absent_until_day"] = day + 3
		var rq: Quest = Quest.make_rescue(name, int(st.get("level", 1)), a.regular_id, day + 3)
		quests.insert(0, rq)
		if board_panel.visible:
			rebuild_board_list()
		log_line("[color=#c97a63]%s 一行人没有回来。委托板上出现了限时营救告示——第 %d 天前得把他们找回来。[/color]" % [name, day + 3])
	else:
		# 少数人会就此消失，只在见闻与闲聊里留下名字
		st["gone"] = true
		log_line("[color=#c97a63]%s 从此再没有出现。渡灯镇的人们偶尔还会提起这个名字。[/color]" % name)


func _mark_gone(id: String, reason: String) -> void:
	var st: Dictionary = regulars_state.get(id, {})
	if st.is_empty():
		return
	st["gone"] = true
	st["absent_until_day"] = 0
	log_line("[color=#c97a63]%s 从此再没有出现——%s。[/color]" % [str(Regulars.def(id).get("name", id)), reason])


func open_renov_panel() -> void:
	refresh_renov_ui()
	renov_panel.show()


func refresh_renov_ui() -> void:
	if shop_rank >= RANKS.size() - 1:
		renov_info.text = "这块金牌已经挂在大门上了。渡灯镇的冒险者们都知道：想接最险的活，就来你这里。"
		renov_buy_btn.text = "✔ 已到顶"
		renov_buy_btn.disabled = true
		return
	var next: Dictionary = RANKS[shop_rank + 1]
	var rep_ok := rep >= int(next["rep_need"])
	var deeds_ok := rank_deeds >= int(next["deeds_need"])
	renov_info.text = "当前职阶：%s（可挂 Lv%d 委托）\n下一阶：%s（可挂 Lv%d 委托）\n\n口碑：%d / %d %s\n本阶委托成功：%d / %d %s\n改建费用：%d G（钱袋 %d G）\n\n改建后：\n· 委托板扩到 %d 张\n· %s" % [
		str(RANKS[shop_rank]["name"]), shop_rank + 1,
		str(next["name"]), shop_rank + 2,
		rep, int(next["rep_need"]), "✔" if rep_ok else "✘",
		rank_deeds, int(next["deeds_need"]), "✔" if deeds_ok else "✘",
		int(next["cost"]), money,
		int(next["board"]), str(next["perk"]),
	]
	renov_buy_btn.text = "支付 %d G，升到 %s" % [int(next["cost"]), str(next["name"])]
	renov_buy_btn.disabled = not (rep_ok and deeds_ok)


func toggle_mute() -> void:
	muted = not muted
	mute_btn.text = "🔇" if muted else "🔊"


func play_sfx(sound: String) -> void:
	if muted:
		return
	var p := audio_b if audio_flip else audio_a
	audio_flip = not audio_flip
	p.stream = SFX.get_stream(sound)
	p.play()


func play_rank_up_log() -> void:
	var cur: Dictionary = RANKS[shop_rank]
	log_line("[color=#e0b354]★ 公会升阶！你的店面正式挂上「%s」——现在可以挂 Lv%d 的委托了。[/color]" % [cur["name"], shop_rank + 1])
	log_line("改建记在了店面上：%s" % cur["perk"])


# ---------- 怪物攻城 / 人事店务 ----------

## 关面板后按操作数推进时钟；同时推进排队耐心（模拟"你在验货时其他人在等"）
func advance_game_time(minutes: float) -> void:
	if minutes <= 0.0:
		return
	hour += minutes / 60.0
	for a in adventurers:
		if is_instance_valid(a) and a._draining:
			a.patience = maxf(0.0, a.patience - minutes / 60.0 * SECONDS_PER_HOUR / a.patience_seconds)
	if hour >= HOURS_OPEN and not closing:
		start_closing()


func festival_of(p_day: int) -> Dictionary:
	for f in FESTIVALS:
		if p_day % int(f["cycle"]) == int(f["offset"]) % int(f["cycle"]):
			return f
	return {}


func _siege_progress() -> void:
	if bool(siege["done"]):
		if day >= int(siege["cooldown_until_day"]):
			siege["done"] = false
			siege["decided"] = false
		return
	if not bool(siege["active"]):
		# 两场攻城：第一场哥布林（第 15 天起，预兆期更长）；第二场远野攻势（首场守住且冷却结束、店阶银牌以上）
		var wave: int = 1 if bool(siege.get("first_held", false)) else 0
		var wdef: Dictionary = SIEGE_WAVES[wave]
		if day < int(wdef["unlock_day"]):
			return
		if wave == 1:
			if day < int(siege["cooldown_until_day"]):
				return
			if shop_rank < int(wdef["need_tier"]):
				return
		if WorldLore.level_rank(WorldLore.known_level(lore_unlocked, str(wdef["unlock_lore"]))) < WorldLore.level_rank("confirmed"):
			return
		siege["wave"] = wave
		siege["active"] = true
		siege["phase"] = "omen"
		siege["target_day"] = day + randi_range(int(wdef["prep_min"]), int(wdef["prep_max"]))
		siege["strength"] = int(wdef["strength"])
		if wave == 0:
			unlock_lore("rumor_woods_wrong", "hearsay", "林中异动")
			log_line("[color=#c97a63]最近东侧林道有点不对劲……采药回来的人说，林子深处有眼睛在盯着他们。[/color]")
		else:
			log_line("[color=#c97a63]远野的风带来了不安的消息：荒原上的篝火，比去年多了三倍。[/color]")
		return
	var dl: int = int(siege["target_day"]) - day
	if dl <= -1:
		# 攻城次日：结算胜败与战后痕迹
		_siege_settle()
		return
	if dl == 6:
		# 预兆中段：让玩家在准备期里就感觉到林子不对
		log_line("[color=#c97a63]猎户们说，这几天林缘的猎物少得反常——像有什么东西把它们赶走了。[/color]")
	if dl == 0:
		# 攻城当天：守镇委托上板，酒馆变避难处
		_siege_day_setup()
		return
	if dl <= 3:
		# 狩猎委托变密：打怪、清巢一类突然增多，地点往镇边收
		var q: Quest = Quest.generate(max_level(), world_flags())
		var tries := 0
		while q.type != Quest.QuestType.SUBJUGATION and tries < 20:
			q = Quest.generate(max_level(), world_flags())
			tries += 1
		quests.append(q)
	if dl == 3 and not bool(siege["scout_posted"]):
		siege["phase"] = "hunt"
		siege["scout_posted"] = true
		quests.insert(0, Quest.make_scout(int(siege["target_day"]) - 1))
		log_line("公会贴出了具名侦查委托：先摸清哥布林的动向，才守得住镇子。")
	if dl <= 2 and not bool(siege["warned"]):
		siege["phase"] = "warned"
		siege["warned"] = true
		log_line("[color=#c97a63]风声紧了。过路客少了，物价也开始涨。[/color]")
		_regulars_decide_stay()


func _regulars_decide_stay() -> void:
	for id in regulars_state.keys():
		var st: Dictionary = regulars_state[id]
		if bool(st.get("gone", false)) or int(st.get("absent_until_day", 0)) > 0:
			continue
		if randf() < 0.6:
			st["siege_stay"] = true
			log_line("%s 决定留下来：「守镇，算我一个。」" % str(Regulars.def(str(id)).get("name", id)))
		else:
			st["absent_until_day"] = int(siege["target_day"]) + 2
			log_line("%s 先把家里人安顿去了亲戚家，攻城那几天不在镇上。" % str(Regulars.def(str(id)).get("name", id)))


func _siege_day_setup() -> void:
	var wdef: Dictionary = SIEGE_WAVES[int(siege["wave"])]
	siege["phase"] = "siege"
	log_line("[color=#c97a63]%s打到镇口了！酒馆临时当作避难处，库存消耗得很快。[/color]" % str(wdef["name"]))
	var drain: int = int(wdef["drain"])
	stock["麦酒"] = maxi(0, int(stock["麦酒"]) - drain)
	stock["烤肉"] = maxi(0, int(stock["烤肉"]) - drain)
	# 留下来的熟客带家伙到场，再补一两位帮忙的镇民
	for id in regulars_state.keys():
		var st: Dictionary = regulars_state[id]
		if bool(st.get("gone", false)) or bool(st.get("siege_stay", false)) == false:
			continue
		if int(st.get("absent_until_day", 0)) > day or int(st.get("wounded_until_day", 0)) > day:
			continue
		if _queue_count() >= QUEUE_CAPACITY:
			break
		spawn_adventurer(str(id))
		log_line("%s 带着家伙来了：「守镇，算我一个。」" % str(Regulars.def(str(id)).get("name", id)))
	while _queue_count() < 2:
		spawn_adventurer()


func _siege_settle() -> void:
	var wdef: Dictionary = SIEGE_WAVES[int(siege["wave"])]
	var pts: int = int(siege["defense_points"])
	var strength: int = int(wdef["strength"])
	if bool(siege["scout_done"]):
		strength -= 1
	for f in ["manor", "caravan", "pilgrims"]:
		if int(faction_attitude.get(f, 0)) >= 2:
			strength -= 1
			log_line("[color=#e0b354]%s 派来了人手和物资，帮了大忙。[/color]" % FACTION_NAMES[f])
	siege["held"] = pts >= strength
	siege["decided"] = true
	siege["done"] = true
	siege["active"] = false
	siege["cooldown_until_day"] = day + 25
	if int(siege["wave"]) == 0:
		siege["first_held"] = bool(siege["held"])
	for q in quests.duplicate():
		if bool(q.defense):
			quests.erase(q)
	if siege["held"]:
		var reward := 100 if int(siege["wave"]) == 0 else 300
		money += reward
		add_rep(8)
		unlock_lore("event_siege_held", "confirmed", "守镇")
		log_line("[color=#e0b354]进攻被打退了。镇上凑了 %d G 谢礼，当晚还办了场小小的石灯祭。[/color]" % reward)
	else:
		add_rep(-6)
		var shortfall := 120 + 180 * int(siege["wave"])
		var paid: int = mini(money, shortfall)
		money -= paid
		debt += shortfall - paid
		stock["麦酒"] = int(stock["麦酒"] / 2)
		stock["烤肉"] = int(stock["烤肉"] / 2)
		unlock_lore("event_siege_breach", "hearsay", "守镇失利")
		log_line("[color=#c97a63]栅栏破了几个口子。修补花了 %d G，库存也折损了一半。[/color]" % shortfall)
	for id in siege_defenders:
		var st: Dictionary = regulars_state.get(str(id), {})
		if st.is_empty() or bool(st.get("gone", false)):
			continue
		if randf() < 0.3:
			st["wounded_until_day"] = day + 3
			st["was_wounded"] = true
			log_line("%s 在守镇时受了伤，得休养几天。" % str(Regulars.def(str(id)).get("name", id)))
		elif randf() < 0.15:
			st["absent_until_day"] = day + 4
			var rq: Quest = Quest.make_rescue(str(Regulars.def(str(id)).get("name", id)), int(st.get("level", 1)), str(id), day + 4)
			quests.insert(0, rq)
			log_line("%s 追着溃逃的敌人出了镇，一夜未归……委托板上出现了营救告示。" % str(Regulars.def(str(id)).get("name", id)))
	siege_defenders.clear()
	# 第二场（远野攻势）结算即触发结局
	if int(siege["wave"]) == 1:
		show_ending("win_far" if bool(siege["held"]) else "loss_far")


func _roll_quest_ban() -> void:
	# 镇上的规矩：镇公所偶尔临时禁一类委托（当天有效）
	if randf() < 0.15:
		quest_ban_type = randi_range(0, Quest.TYPE_NAMES.size() - 1)
		quest_ban_until = day
		log_line("[color=#c97a63]镇公所贴出告示：%s类委托今日暂禁——河谷庄园的执事要查告示。[/color]" % Quest.TYPE_NAMES[quest_ban_type])
	else:
		quest_ban_type = -1


func _convert_novice(a: Adventurer) -> void:
	var def := {
		"id": "reg_n%06d" % (randi() % 1000000),
		"name": a.adv_name, "class_type": a.class_type, "level": 1, "intent": "any",
		"title": "在你这里接过第一份委托的新人",
		"goals": [
			"在新公会站稳脚跟。",
			"把渡灯镇的路认全。",
		],
		"hellos": [
			"%s 推门进来，朝你挥了挥手。「又来啦。」" % a.adv_name,
			"%s 熟练地挂好武器。「今天有什么活？」" % a.adv_name,
		],
	}
	Regulars.register_extra(def)
	ensure_regulars_state()
	log_line("[color=#e0b354]%s 在你这儿做成了一单又一单，人也熟了——从今往后，你也是这间店的老熟人了。[/color]" % a.adv_name)


func buy_shop_renov() -> void:
	var next: Dictionary = RANKS[shop_rank + 1]
	var cost: int = int(next["cost"])
	if rep < int(next["rep_need"]) or rank_deeds < int(next["deeds_need"]):
		log_line("[color=#c97a63]升到 %s 还差些火候：口碑与本阶委托成绩都要够。[/color]" % str(next["name"]))
		return
	if money < cost:
		log_line("[color=#c97a63]改建%s的钱不够（需要 %d G）。[/color]" % [str(next["name"]), cost])
		return
	money -= cost
	shop_rank += 1
	rank_deeds = 0
	play_rank_up_log()
	refresh_renov_ui()
	update_hud()
	save_game()


func _absent_regular_letters() -> void:
	# 不在店里的熟客，偶尔托人捎信或由镇上传话——让人觉得店门关了，世界还在转
	for id in regulars_state.keys():
		var st: Dictionary = regulars_state[id]
		if bool(st.get("gone", false)):
			continue
		var name: String = str(Regulars.def(str(id)).get("name", id))
		if day < int(st.get("wounded_until_day", 0)) and randf() < 0.4:
			log_line("📩 %s 托人捎来口信：「%s」" % [name, WOUNDED_LETTERS[randi_range(0, WOUNDED_LETTERS.size() - 1)]])
		elif int(st.get("absent_until_day", 0)) > day and randf() < 0.4:
			log_line("📩 收到 %s 的信：「%s」" % [name, ABSENT_LETTERS[randi_range(0, ABSENT_LETTERS.size() - 1)]])


## 打烊后偶有人敲门——不是每天都有，也不做成第二班经营
func _night_knock() -> void:
	if randf() > 0.25:
		return
	# 优先：失踪熟客的线索（营救窗口多一天）
	for id in regulars_state.keys():
		var st: Dictionary = regulars_state[id]
		if int(st.get("absent_until_day", 0)) > day and not bool(st.get("gone", false)):
			st["absent_until_day"] += 1
			log_line("[color=#e0b354]深夜有人敲门：「我在雨里见到 %s 了！还活着。」营救窗口多了一天。[/color]" % str(Regulars.def(str(id)).get("name", id)))
			return
	if randf() < 0.5:
		# 不愿白天露面的委托人：留下一封高价委托
		var q: Quest = Quest.generate(max_level(), world_flags())
		q.reward = int(round(q.reward * 1.2))
		q.board_note = "深夜委托，酬劳加两成。"
		quests.append(q)
		log_line("深夜有人敲门。门口没人，只有一封压着石子的委托信——酬劳比平时高两成。")
	else:
		log_line("深夜有敲门声。开门一看，是只蹲在石灯下的猫。")


# ---------- 特供订单 ----------

func special_order_cap() -> int:
	return 2 if shop_rank >= 1 else 1


## 每日信使：有机会送来一份特供清单（写在开门日志里，不占新 UI）
func _special_courier() -> void:
	if special_orders.size() >= special_order_cap() or randf() > SPECIAL_COURIER_CHANCE:
		return
	var candidates: Array = []
	for q in quests:
		if bool(q.defense) or q.rescue_for != "":
			continue
		var lname := str(q.loot_name)
		if lname != "" and AppraisalManual.has_entry(lname) and not candidates.has(lname):
			candidates.append(lname)
	if candidates.is_empty():
		return
	var item: String = candidates[randi_range(0, candidates.size() - 1)]
	var fkeys: Array = ["manor", "caravan", "pilgrims"]
	var fid: String = fkeys[randi_range(0, fkeys.size() - 1)]
	var due := day + int(SPECIAL_ORDER_LEAD_DAYS[randi_range(0, SPECIAL_ORDER_LEAD_DAYS.size() - 1)])
	special_orders.append({ "item": item, "faction": fid, "due_day": due })
	log_line("[color=#e0b354]📩 信使送来一份特供清单：%s想要【%s】——第 %d 天打烊前交割（放库房里备着）。[/color]" % [
		str(FACTION_NAMES[fid]), item, due,
	])


## 打烊交割：到期订单检查库房
func _special_settle_at_closing() -> void:
	for so in special_orders.duplicate():
		if day != int(so["due_day"]):
			continue
		var fname: String = str(FACTION_NAMES[so["faction"]])
		var delivered: Dictionary = {}
		for it in storage:
			if not bool(it.get("sample", false)) and str(it["name"]) == str(so["item"]):
				delivered = it
				break
		if not delivered.is_empty():
			var pay: int = maxi(1, int(round(float(storage_price(delivered)) * SPECIAL_PAY_MUL)))
			storage.erase(delivered)
			money += pay
			income["loot"] += pay
			faction_attitude[so["faction"]] = clampi(int(faction_attitude.get(so["faction"], 0)) + 1, -3, 3)
			special_orders.erase(so)
			play_sfx("coin")
			log_line("[color=#e0b354]特供交割：%s收下%s，按市价 %.0f%% 结了 %s，态度更好了。[/color]" % [
				fname, str(so["item"]), SPECIAL_PAY_MUL * 100, gold(pay),
			])
		else:
			special_orders.erase(so)
			faction_attitude[so["faction"]] = clampi(int(faction_attitude.get(so["faction"], 0)) - 1, -3, 3)
			special_penalty_faction = str(so["faction"])
			special_penalty_until = day + SPECIAL_PENALTY_DAYS
			log_line("[color=#c97a63]特供违约：库房里没有%s要的%s。态度坏了，接下来 %d 天他们的委托报酬只肯给九成。[/color]" % [
				fname, str(so["item"]), SPECIAL_PENALTY_DAYS,
			])


func faction_for_quest(q: Quest) -> String:
	if q == null:
		return ""
	return str(FACTION_BY_LORE.get(q.lore_id, ""))


func faction_reward_mult(q: Quest) -> float:
	var fid := faction_for_quest(q)
	if fid == "":
		return 1.0
	var att := int(faction_attitude.get(fid, 0))
	var mult := 1.0
	if att >= 2:
		mult = 1.15
	elif att <= -2:
		mult = 0.85
	# 特供违约：3 日内该势力委托报酬 ×0.9
	if fid == special_penalty_faction and day <= special_penalty_until:
		mult *= SPECIAL_PENALTY_MUL
	return mult


func _faction_on_result(q: Quest, ok: bool) -> void:
	var fid := faction_for_quest(q)
	if fid == "":
		return
	var delta := 0
	if fid == "bandits":
		# 剿匪成功，盗匪对你更不客气；失手了他们反而得意
		delta = -1 if ok else 1
	else:
		delta = 1 if ok else -1
	faction_attitude[fid] = clampi(int(faction_attitude.get(fid, 0)) + delta, -3, 3)


func _generate_of_type(qtype: int, count: int) -> void:
	var tries := 0
	var added := 0
	while added < count and tries < 40:
		tries += 1
		var q: Quest = Quest.generate(max_level(), world_flags())
		if q.type == qtype:
			quests.append(q)
			added += 1
