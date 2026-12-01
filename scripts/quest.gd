class_name Quest
extends RefCounted
## 委托：生成（按职阶模板加权抽题）、成功率（职阶对照建议等级为主，职业小修正）、
## 战利品与鉴定线索（做工/分量/气味，与《全鉴》词条同源）、
## 营救 / 守镇 / 侦查 / 打假等特制构造器。

enum QuestType { SUBJUGATION, GATHER, ESCORT }

const TYPE_NAMES := ["讨伐", "采集", "护送"]
const HARD_LEVEL := 3  ## 单人硬闯此级以上：风险显著上升

static var fake_mul := 1.0  ## 打假成功后假货出现率减半（由 main 驱动）

const CLASS_MATCH := {
	QuestType.SUBJUGATION: [Adventurer.ClassType.WARRIOR, Adventurer.ClassType.MAGE],
	QuestType.GATHER: [Adventurer.ClassType.ROGUE],
	QuestType.ESCORT: [Adventurer.ClassType.PRIEST, Adventurer.ClassType.WARRIOR],
}

const TEMPLATES := [
	{ "type": QuestType.SUBJUGATION, "lv": 1, "titles": ["讨伐哥布林营地", "清理地道鼠群", "清剿石灯小径的闹事者", "驱逐林道抢食的野狗"], "loot": [["哥布林的耳朵", 6], ["生锈的短刀", 8], ["鼠王的尾巴", 7]] },
	{ "type": QuestType.GATHER, "lv": 1, "titles": ["采集月光草", "捡拾野果与药草", "拾取河滩鹅卵石", "采割南滩芦苇"], "loot": [["月光草", 7], ["野花束", 5]] },
	{ "type": QuestType.ESCORT, "lv": 1, "titles": ["护送加急信使", "护送药材铺进货", "送孩童回乡下老家"], "loot": [["信使的谢礼", 8]] },
	{ "type": QuestType.SUBJUGATION, "lv": 2, "titles": ["猎杀森林狼群", "驱逐伤人野兽", "驱逐骚扰矿工的石貂"], "loot": [["狼皮", 12], ["狼牙", 9]] },
	{ "type": QuestType.GATHER, "lv": 2, "titles": ["开采露天铁矿", "采买山货干货", "挖取陶土黏土"], "loot": [["铁矿石", 10], ["煤块", 6]] },
	{ "type": QuestType.ESCORT, "lv": 2, "titles": ["护送商队过山道", "护送铁匠赴镇集", "押运新铸农具"], "loot": [["商队的谢礼", 12]] },
	{ "type": QuestType.SUBJUGATION, "lv": 3, "titles": ["清剿盗匪营地", "追剿逃散的匪哨"], "loot": [["盗匪的弯刀", 15], ["无主的赃物袋", 18]] },
	{ "type": QuestType.GATHER, "lv": 3, "titles": ["采集悬崖魔蜂蜜", "崖壁采蜜补给", "收集矿洞晶砂"], "loot": [["魔物蜂蜜", 16], ["金色蜂蜡", 9]] },
	{ "type": QuestType.ESCORT, "lv": 3, "titles": ["护卫贵族出游", "护送账房押运岁入"], "loot": [["贵族的小费", 20]] },
	{ "type": QuestType.SUBJUGATION, "lv": 4, "titles": ["净化骷髅墓穴", "镇压墓穴躁动的尸骸"], "loot": [["白骨护符", 22], ["陈旧的魔法书", 30]] },
	{ "type": QuestType.GATHER, "lv": 4, "titles": ["深入魔晶矿洞", "采集月下晶苔"], "loot": [["魔晶原石", 25], ["微光石英", 14]] },
	{ "type": QuestType.ESCORT, "lv": 4, "titles": ["护送圣地巡礼团", "护送巡礼团残队"], "loot": [["圣水壶", 24]] },
	{ "type": QuestType.SUBJUGATION, "lv": 5, "titles": ["驱逐食人魔", "讨伐双头巨人", "远野斥候清扫"], "loot": [["食人魔的巨棒", 28], ["巨人的断角", 36]] },
]

var type: int = QuestType.SUBJUGATION
var title: String = ""
var req_level: int = 1
var req_power: int = 10
var reward: int = 20
var duration: float = 1.5
var loot_name: String = ""
var loot_value: int = 6
var lore_id := ""
var board_note := ""
var rescue_for := ""  ## 营救委托：目标熟客的 regular_id；空为普通委托
var deadline_day := 0  ## 营救/守镇委托的限时（天）；0 为无限期
var defense := false  ## 怪物攻城当日的守镇委托
var defense_points := 0  ## 成功归来时为防线贡献的点数
var scout := false  ## 攻城前的具名侦查委托
var crackdown := false  ## 打假委托：查清假货来路后假货出现率暂降


static func generate(max_lv: int, flags: Dictionary = {}) -> Quest:
	var choices: Array = []
	var weights: Array = []
	var total := 0.0
	for t in TEMPLATES:
		if int(t["lv"]) > max_lv:
			continue
		for ttitle in t["titles"]:
			var title_str := str(ttitle)
			var w := WorldLore.title_weight(title_str, flags)
			choices.append({ "tpl": t, "title": title_str })
			weights.append(w)
			total += w
	var chosen: Dictionary = choices[0]
	if total > 0.0:
		var r := randf() * total
		for i in choices.size():
			r -= float(weights[i])
			if r <= 0.0:
				chosen = choices[i]
				break
	return _from_template(chosen["tpl"], str(chosen["title"]), flags)


static func generate_with_title(qtitle: String, max_lv: int, flags: Dictionary = {}) -> Quest:
	for t in TEMPLATES:
		if int(t["lv"]) > max_lv:
			continue
		for ttitle in t["titles"]:
			if str(ttitle) == qtitle:
				return _from_template(t, qtitle, flags)
	return generate(max_lv, flags)


static func fill_opening_board(max_lv: int, flags: Dictionary, count: int = 5) -> Array:
	var list: Array = []
	for _i in count:
		list.append(generate(max_lv, flags))
	if flags.get("full_moon", false):
		_ensure_title(list, "采集月光草", max_lv, flags)
	if flags.get("pass_fog", false) and max_lv >= 2:
		_ensure_title(list, "护送商队过山道", max_lv, flags)
	return list


static func _ensure_title(list: Array, qtitle: String, max_lv: int, flags: Dictionary) -> void:
	for q in list:
		if q.title == qtitle:
			return
	var fresh: Quest = generate_with_title(qtitle, max_lv, flags)
	if list.is_empty():
		list.append(fresh)
		return
	# 从后往前替换一条不同标题的，避免挤掉另一条已保证的告示
	for i in range(list.size() - 1, -1, -1):
		var existing: Quest = list[i]
		if existing.title != "采集月光草" and existing.title != "护送商队过山道":
			list[i] = fresh
			return
	list[list.size() - 1] = fresh


static func _from_template(tpl: Dictionary, qtitle: String, flags: Dictionary) -> Quest:
	var q := Quest.new()
	q.type = tpl["type"]
	q.title = qtitle
	q.req_level = int(tpl["lv"])
	q.req_power = q.req_level * 9 + randi_range(0, 8)
	q.reward = 14 + q.req_level * 11 + randi_range(0, 6)
	q.duration = 1.0 + randf_range(0.0, 1.4)
	q.lore_id = WorldLore.id_for_title(q.title)
	var loot_pool: Array = WorldLore.loot_for_title(q.title)
	if loot_pool.is_empty():
		loot_pool = tpl["loot"]
	var loot: Array = loot_pool[randi_range(0, loot_pool.size() - 1)]
	q.loot_name = loot[0]
	q.loot_value = loot[1]
	WorldLore.apply_world_modifiers(q, flags)
	return q


func type_name() -> String:
	return TYPE_NAMES[type]


func is_hard() -> bool:
	return req_level >= HARD_LEVEL


## 成功率：队伍最高职阶对照建议等级是主因（0.35–0.95），职业匹配与人数做小修正
static func party_success_rate(members: Array, q: Quest) -> float:
	if members.is_empty():
		return 0.05
	var best_tier := 1
	var classes: Array = []
	for m in members:
		var a: Adventurer = m
		best_tier = maxi(best_tier, clampi(a.level, 1, 5))
		if not classes.has(a.class_type):
			classes.append(a.class_type)
	var gap := best_tier - q.req_level
	var rate := 0.15
	if gap >= 1:
		rate = 0.95
	elif gap == 0:
		rate = 0.85
	elif gap == -1:
		rate = 0.60
	elif gap == -2:
		rate = 0.35
	var preferred: Array = CLASS_MATCH.get(q.type, [])
	var unique_matches := 0
	for c in classes:
		if preferred.has(c):
			unique_matches += 1
	var has_match := unique_matches > 0
	if has_match:
		rate += 0.08
	if unique_matches >= 2:
		rate += 0.05
	if members.size() >= 2 and classes.has(Adventurer.ClassType.PRIEST):
		rate += 0.03
	if members.size() >= 2:
		rate += minf(0.12, 0.04 * float(members.size() - 1))
	if not has_match:
		rate -= 0.08
	if members.size() == 1 and q.req_level >= HARD_LEVEL:
		rate -= 0.15
	if members.size() == 1 and q.req_level >= 4:
		rate -= 0.08
	if members.size() == 2 and q.req_level >= 4:
		rate -= 0.06
	return clampf(rate, 0.05, 0.98)


## 组队同行：人多搭手，委托耗时缩短（每多 1 人 -8%，最多 -24%；单人不变）
static func party_duration(base: float, size: int) -> float:
	var cut := minf(0.24, 0.08 * float(maxi(0, size - 1)))
	return base * (1.0 - cut)


## 风险是否已经很高（失败时才可能触发重伤/失踪/消失等后果）
static func is_risky(members: Array, q: Quest) -> bool:
	return party_success_rate(members, q) < 0.45


## 限时营救委托（熟客失踪后挂上委托板）
static func make_rescue(target_name: String, tier: int, target_id: String, deadline: int) -> Quest:
	var q := Quest.new()
	q.type = QuestType.ESCORT
	q.title = "营救 %s" % target_name
	q.req_level = maxi(1, tier)
	q.req_power = q.req_level * 9
	q.reward = 60 + tier * 20
	q.duration = 1.0
	q.loot_name = "营救的谢礼"
	q.loot_value = 10
	q.rescue_for = target_id
	q.deadline_day = deadline
	q.board_note = "⏳ 限时营救！须在第 %d 天前把他（她）平安带回来。" % deadline
	return q


## 怪物攻城当日的守镇委托
static func make_defense(def: Dictionary, deadline: int) -> Quest:
	var q := Quest.new()
	q.type = int(def["type"])
	q.title = str(def["title"])
	q.req_level = int(def["lv"])
	q.req_power = q.req_level * 9
	q.reward = int(def["reward"])
	q.duration = float(def["dur"])
	q.loot_name = "守镇的谢意"
	q.loot_value = 6
	q.defense = true
	q.defense_points = int(def["points"])
	q.deadline_day = deadline
	q.board_note = "⚔ 哥布林逼近镇口！今日之内完成，为防线出力。"
	return q


## 攻城前的具名侦查委托
static func make_scout(deadline: int) -> Quest:
	var q := Quest.new()
	q.type = QuestType.GATHER
	q.title = "侦查林缘的动静"
	q.req_level = 2
	q.req_power = 18
	q.reward = 30
	q.duration = 1.0
	q.loot_name = "林缘的见闻"
	q.loot_value = 8
	q.scout = true
	q.deadline_day = deadline
	q.board_note = "👁 具名侦查委托：摸清哥布林的动向，守镇才有准备。"
	return q


## 打假委托（收下假货两天后上板）：查清假货来路，成功后假货率暂降
static func make_crackdown(deadline: int) -> Quest:
	var q := Quest.new()
	q.type = QuestType.GATHER
	q.title = "追查假货的来路"
	q.req_level = 1
	q.req_power = 12
	q.reward = 32
	q.duration = 1.0
	q.loot_name = "假货摊的账本"
	q.loot_value = 8
	q.crackdown = true
	q.deadline_day = deadline
	q.board_note = "🔍 市面上流着一批假货。查出它们从哪来，大家收货才安心。"
	return q


## 验收鉴定：品质四档 + 三条鉴定线索（做工/分量/气味）。
## 线索优先取自《全鉴》词条（做工/赝法/气味与手册同源，玩家能对上）；
## 分量线索带实测数字（基准分量 × 品质倍率），与手册的分量对照表直接可比。
const CLUE_POOLS := {
	"fake": {
		"work": ["纹路太整齐了，像是刻意做出的旧痕。", "这打磨的手法……怎么看怎么别扭。"],
		"weight": ["掂着轻飘飘的，不像实打实的料。", "分量偏轻，跟来路对不上。"],
		"smell": ["凑近了闻，只有一股松油味。", "没什么血腥气，倒有点像颜料。"],
	},
	"inferior": {
		"work": ["边缘卷了口，还有几处磕碰。", "做工粗糙，凑合能用。"],
		"weight": ["分量倒是实在，可惜料子一般。", "不算压手，但也不是空壳。"],
		"smell": ["带着一股泥腥味。", "闻着有点发霉。"],
	},
	"common": {
		"work": ["做工中规中矩，挑不出大毛病。", "纹路清晰，是正经手法。"],
		"weight": ["分量正常，在手里挺稳当。", "掂着不轻不重，正合适。"],
		"smell": ["有淡淡的血腥气，是刚到手的东西。", "气味正常，没什么异味。"],
	},
	"fine": {
		"work": ["纹路细腻，打磨得极好，是行家手里出来的。", "做工精细得挑不出一丝毛病。"],
		"weight": ["压手！是实打实的好料。", "分量沉实，料子纯粹。"],
		"smell": ["有股淡淡的草木清香。", "凑近能闻到金属的冷香。"],
	},
}
const TIER_SUMMARY := {
	"fake": "综合来看——这东西八成是假的。",
	"inferior": "成色一般，值不了几个钱。",
	"common": "正经货色，市价收了不亏。",
	"fine": "上乘好货！能卖个好价钱。",
}
const KIND_BASE_WEIGHT := {
	"tusk": 3.0, "herb": 0.6, "crystal": 11.0, "letter": 0.5, "horn": 16.0, "chunk": 7.0,
}
const TIER_WEIGHT_MULT := { "fake": 0.30, "inferior": 0.65, "common": 1.0, "fine": 1.35 }


func roll_loot() -> Dictionary:
	var r := randf()
	var tier := "common"
	var value := loot_value
	var fake := false
	if r < 0.10 * fake_mul:
		tier = "fake"
		fake = true
		value = 1
	elif r < 0.50:
		tier = "inferior"
		value = maxi(1, int(round(loot_value * 0.4)))
	elif r < 0.85:
		tier = "common"
	else:
		tier = "fine"
		value = int(round(loot_value * 2.5))
	# 线索优先取自《全鉴》词条（做工/赝法/气味与手册同源，玩家能对上）；分量带实测数字
	var clues := {}
	var entry := {}
	for e2 in AppraisalManual.ENTRIES:
		if str(e2["name"]) == loot_name:
			entry = e2
			break
	for kind in ["work", "weight", "smell"]:
		var pool: Array = CLUE_POOLS[tier][kind]
		var line := str(pool[randi_range(0, pool.size() - 1)])
		match kind:
			"weight":
				var base := float(KIND_BASE_WEIGHT.get(LootInspectView.kind_for_name(loot_name), 7.0))
				var w := base * float(TIER_WEIGHT_MULT.get(tier, 1.0))
				line = "上秤一称，约 %.1f 斤——%s" % [w, line]
			"work":
				if tier == "fake" and entry.has("fake") and str(entry["fake"]) != "":
					line = str(entry["fake"])
				elif entry.has("work") and str(entry["work"]) != "":
					line = str(entry["work"])
			"smell":
				if entry.has("smell") and str(entry["smell"]) != "":
					line = str(entry["smell"])
		clues[kind] = line
	var desc := "「东西是我亲手带回来的，成色您给掌掌眼。」"
	return {
		"name": loot_name, "desc": desc, "value": value,
		"fake": fake, "tier": tier, "clues": clues,
	}


## 按品质掷三条线索（公证检验台复用）
static func roll_clues(tier: String) -> Dictionary:
	var clues := {}
	for kind in ["work", "weight", "smell"]:
		var pool: Array = CLUE_POOLS[tier][kind]
		clues[kind] = pool[randi_range(0, pool.size() - 1)]
	return clues


static func risk_note(members: Array, q: Quest) -> String:
	if members.is_empty() or q == null:
		return ""
	var best_tier := 1
	var preferred: Array = CLASS_MATCH.get(q.type, [])
	var has_match := false
	for m in members:
		best_tier = maxi(best_tier, clampi(m.level, 1, 5))
		if preferred.has(m.class_type):
			has_match = true
	if members.size() == 1 and q.req_level >= HARD_LEVEL:
		return "等级低于建议，单人硬闯高难委托，风险明显更高"
	if best_tier < q.req_level:
		return "队伍等级低于建议等级，失败风险明显更高"
	if not has_match:
		return "队伍里缺少擅长此类委托的职业，过程会更坎坷"
	if q.req_level >= HARD_LEVEL and members.size() >= 2:
		return "高难委托，小队同行更稳妥"
	return ""


func to_dict() -> Dictionary:
	return {
		"type": type,
		"title": title,
		"req_level": req_level,
		"req_power": req_power,
		"reward": reward,
		"duration": duration,
		"loot_name": loot_name,
		"loot_value": loot_value,
		"lore_id": lore_id,
		"board_note": board_note,
		"rescue_for": rescue_for,
		"deadline_day": deadline_day,
		"defense": defense,
		"defense_points": defense_points,
		"scout": scout,
		"crackdown": crackdown,
	}


static func from_dict(d: Dictionary) -> Quest:
	var q := Quest.new()
	q.type = int(d.get("type", QuestType.SUBJUGATION))
	q.title = str(d.get("title", ""))
	q.req_level = int(d.get("req_level", 1))
	q.req_power = int(d.get("req_power", 10))
	q.reward = int(d.get("reward", 20))
	q.duration = float(d.get("duration", 1.5))
	q.loot_name = str(d.get("loot_name", ""))
	q.loot_value = int(d.get("loot_value", 6))
	q.lore_id = str(d.get("lore_id", ""))
	q.board_note = str(d.get("board_note", ""))
	q.rescue_for = str(d.get("rescue_for", ""))
	q.deadline_day = int(d.get("deadline_day", 0))
	q.defense = bool(d.get("defense", false))
	q.defense_points = int(d.get("defense_points", 0))
	q.scout = bool(d.get("scout", false))
	q.crackdown = bool(d.get("crackdown", false))
	if q.lore_id.is_empty():
		q.lore_id = WorldLore.id_for_title(q.title)
	return q
