class_name Regulars
extends RefCounted
## 熟客班底与相处阶段。下列姓名均为暂用名，以后可改。
## 过路客没有相处阶段，也没有个人目标推进。

const STAGE_NAMES := ["相识", "熟了", "信赖"]
const STAGE_THRESHOLDS := [5, 12]  ## rel 达到 5 → 熟了；达到 12 → 信赖
const SPAWN_REGULAR_CHANCE := 0.4  ## 三位都见过之后，刷客时熟客再上门的概率
const SUCCESS_REL := 2
const TAVERN_REL := 1

## 新人出道转正的熟客（动态注册，随存档保存）
static var EXTRA_DEFS: Array = []

## 开局三位熟客（暂用名）。intent: solo/seek/any，只是倾向，不是硬锁。
const DEFS := [
	{
		"id": "reg_grell", "name": "格雷", "class_type": 0, "level": 2, "intent": "solo", "wanted": "subjugation", "pet_words": ["东侧林道"], "no_party": true,
		"lore_id": "person_grell",
		"title": "独行的战士，想把东侧林道清开",
		"goals": [
			"想把东侧林道摸清楚，好少让过路的人吃亏。",
			"东侧林道最近不太平，他想把它清开。",
			"林道若能通畅，也许能把生意做到更远——他暂时还没把这话说明。",
		],
		"hellos": [
			"格雷把斧子往柜台边一靠：「初次见面。东侧林道最近不太平，我一个人去正好。」",
			"格雷点了点头：「还是我。林道那边，我比谁都熟。」",
			"格雷把肩膀靠在柜台上：「有活就叫我。东边那条路，我想一直看着。」",
		],
	},
	{
		"id": "reg_mira", "name": "米拉", "class_type": 3, "level": 2, "intent": "seek", "wanted": "escort", "pet_words": [],
		"lore_id": "person_mira",
		"title": "常在酒馆等人组队的牧师",
		"goals": [
			"还在找合得来的同伴，习惯在柜台等人组队。",
			"已经把这家酒馆当成等人组队的地方。",
			"她渐渐把这里当成歇脚的地方——至于会不会一直留在渡灯镇，还早着。",
		],
		"hellos": [
			"米拉朝你点点头，站到队伍末尾：「今天总能等到合得来的人吧。」",
			"米拉熟门熟路地找了个位置：「还是在这儿等队友最省事。」",
			"米拉笑了笑：「这儿等着，心里踏实。」",
		],
	},
	{
		"id": "reg_quille", "name": "雀儿", "class_type": 2, "level": 2, "intent": "any", "wanted": "gather", "pet_words": ["月光洼地"],
		"lore_id": "person_quille",
		"title": "常去月光洼地采药的盗贼，正在攒钱",
		"goals": [
			"常去月光洼地采药，正在攒一笔钱。",
			"洼地的路越来越熟，钱也在一点点攒。",
			"安家的钱渐渐有了着落——以后要不要在镇上住下来，她还没说。",
		],
		"hellos": [
			"雀儿几乎是溜进店里的，压低声音：「月光洼地的货，我这趟想换出个好价钱。」",
			"雀儿扬了扬下巴：「洼地我熟。有采集的活，优先给我。」",
			"雀儿把钱袋拍了拍：「攒得差不多了。还是先做手头的活。」",
		],
	},
]


static func def(id: String) -> Dictionary:
	for d in DEFS:
		if d["id"] == id:
			return d
	for d in EXTRA_DEFS:
		if d["id"] == id:
			return d
	return {}


static func all_defs() -> Array:
	var out: Array = DEFS.duplicate()
	out.append_array(EXTRA_DEFS)
	return out


## 新人转正：注册为动态熟客
static func register_extra(def: Dictionary) -> bool:
	var id := str(def.get("id", ""))
	if id.is_empty() or not def(id).is_empty():
		return false
	EXTRA_DEFS.append(def)
	return true


## 熟客两两之间的关系键（组过队就会互相认识）
static func bond_key(a: String, b: String) -> String:
	var pair := [a, b]
	pair.sort()
	return "%s|%s" % [pair[0], pair[1]]


static func starting_ids() -> PackedStringArray:
	var ids: PackedStringArray = []
	for d in DEFS:
		ids.append(str(d["id"]))
	return ids


static func all_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for d in DEFS:
		names.append(str(d["name"]))
	return names


static func lore_id(id: String) -> String:
	return str(def(id).get("lore_id", ""))


static func title_of(id: String) -> String:
	return str(def(id).get("title", ""))


static func stage_for(rel: int) -> int:
	var stage := 0
	for t in STAGE_THRESHOLDS:
		if rel >= int(t):
			stage += 1
	return stage


static func stage_name(stage: int) -> String:
	return STAGE_NAMES[clampi(stage, 0, STAGE_NAMES.size() - 1)]


static func goal_text(id: String, stage: int) -> String:
	var goals: Array = def(id).get("goals", [])
	if goals.is_empty():
		return ""
	return str(goals[clampi(stage, 0, goals.size() - 1)])


static func hello_line(id: String, stage: int) -> String:
	var lines: Array = def(id).get("hellos", [])
	if lines.is_empty():
		return ""
	return str(lines[clampi(stage, 0, lines.size() - 1)])


static func blank_state(def: Dictionary) -> Dictionary:
	return {
		"met": false,
		"rel": 0,
		"stage": 0,
		"level": int(def.get("level", 2)),
	}