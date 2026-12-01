class_name Adventurer
extends Node2D
## 冒险者小人：数据、贴图渲染（AI 生成的 Q 版棋子风角色）与移动/耐心状态。状态转换决策在 main.gd。
## 贴图面朝右；向左移动时水平翻转。名牌/耐心条/气泡/阴影由代码绘制。

enum ClassType { WARRIOR, MAGE, ROGUE, PRIEST }
enum PartyIntent { SOLO, SEEK }
enum State { ENTERING, QUEUEING, ON_QUEST, DEPARTING, RETURNING, DELIVER, TO_TAVERN, SEATED, WAIT_DRINK, DRINKING, LEAVING, WOUNDED_RETURN, RETURN_TO_QUEUE, FORMED_READY, WAIT_PARTY }

signal arrived
signal patience_out

const CLASS_NAMES := ["战士", "法师", "盗贼", "牧师"]
const CLASS_COLORS: Array[Color] = [Color("#a8433a"), Color("#5c6f8e"), Color("#5f7350"), Color("#d9b54a")]
const CLASS_POWER := [6, 4, 2, 0]
const SHEET: Array[Texture2D] = [
	preload("res://textures/adv_warrior.png"),
	preload("res://textures/adv_mage.png"),
	preload("res://textures/adv_rogue.png"),
	preload("res://textures/adv_priest.png"),
]
const SPRITE_H := 128.0  ## 游戏内统一身高（px），与底板内建家具尺度匹配（柜台高约 1.1 倍身高）
const OUTLINE := Color("#2b1c10")
const NAMES := ["罗兰", "艾拉", "格罗姆", "莉娜", "塞德里克", "薇拉", "布伦丹", "莫甘娜", "卡尔文", "菲奥娜",
	"德里克", "安洁莉卡", "高文", "梅林达", "奥斯汀", "温蒂", "哈罗德", "伊莎贝拉", "雷欧", "娜塔莎",
	"波里斯", "赛琳娜", "尤利安", "葛丽泰", "马库斯", "阿德拉", "雨果", "碧翠丝", "贝奥武夫", "艾德温"]

var adv_name := ""
var level := 1
var class_type: int = ClassType.WARRIOR
var power := 10
var state: int = State.ENTERING
var patience := 1.0
var patience_seconds := 50.0
var assigned_quest: Quest = null
var quest_success := false
var return_hour := -1.0
var bubble := ""  ## "" | "quest" | "beer"
var order_name := ""
var order_price := 0
var seat_index := -1
var queue_index := -1
var party_intent: int = PartyIntent.SOLO
var party_id := ""
var is_party_leader := false
var in_party_draft := false
var is_regular := false  ## 熟客班底（可被认出、有关系和目标）；false 为过路客
var regular_id := ""  ## 对应 Regulars.DEFS 的 id
var regular_stage := 0  ## 0 相识 / 1 熟了 / 2 信赖
var novice := false  ## 新人出道：第一次来接委托的年轻人
var novice_wins := 0  ## 新人在你这里完成的委托数（攒够才并入班底）
var risky := false  ## 派单时风险已很高（失败才可能触发重伤/失踪/消失）
var wounded_return := false  ## 失败后重伤归来（到柜台露面后回家休养）
var wanted_type: int = Quest.QuestType.SUBJUGATION  ## 等队友者想接的委托类型（按职业倾向）
var taverned := false  ## 本次拜访已被请去酒馆喝过一轮（不再重复请）
var drink_only := false  ## 纯喝酒型：不接委托，喝完就走
var tavern_purpose := ""
var deferred_once := false  ## 被"暂缓"过一次（不再重复暂缓）
var carries_rumor := ""  ## 过路客兜售的传闻：未解锁的 lore id；空为无
var notary := false  ## 公证委托人：带一件物品请公会出柜台意见
var notary_item := ""
var notary_tier := ""  ## 物件真实品质（内部，不外露）
var notary_fee := 0
var notary_faction := ""
var rumor_price := 0  ## 传闻开价
## tavern_purpose: "wait" 等位后回队列 / "celebrate" 交任庆祝 / "pure" 纯喝酒

var _target := Vector2.ZERO
var _has_target := false
var _speed := 150.0
var _walk_t := 0.0
var _t := 0.0
var _draining := false
var _facing := 1.0
var _hair: Color = Color("#3a2a1c")
var waypoints: Array[Vector2] = []
var size_scale := 1.0  ## 坐下时缩小（远景透视）

static var _name_pool: Array = []


func setup(max_lv: int) -> void:
	# 名字池洗牌抽签，同一营业日内不重名
	if _name_pool.is_empty():
		_name_pool = NAMES.duplicate()
		_name_pool.shuffle()
	adv_name = _name_pool.pop_back()
	level = randi_range(maxi(1, max_lv - 1), max_lv + 1)
	class_type = randi_range(0, 3)
	power = level * 8 + randi_range(0, level * 4) + CLASS_POWER[class_type]
	patience_seconds = randf_range(42.0, 58.0)
	# 难度升高后，更常有人愿在柜台等队友；约四到六成坚持单打
	var solo_chance := 0.55 if max_lv <= 2 else 0.38
	party_intent = PartyIntent.SOLO if randf() < solo_chance else PartyIntent.SEEK
	if party_intent == PartyIntent.SEEK:
		patience_seconds += randf_range(8.0, 16.0)
	modulate = Color(1.03, 0.98, 0.90, 1.0)  # 轻微暖色滤镜，融入背景灯光


## 伤者外观：精灵调淡偏灰，一眼能看出状态不好；恢复时回到暖色
func set_wounded_look(wounded: bool) -> void:
	if wounded:
		modulate = Color(0.82, 0.80, 0.76, 1.0)
	else:
		modulate = Color(1.03, 0.98, 0.90, 1.0)


func class_name_str() -> String:
	return CLASS_NAMES[class_type]


func is_solo_intent() -> bool:
	return party_intent == PartyIntent.SOLO


func intent_short() -> String:
	if in_party_draft:
		return "小队"
	if party_intent == PartyIntent.SEEK:
		return "等队友"
	return "单打"


func intent_name() -> String:
	if drink_only:
		return "来喝酒的"
	if party_intent == PartyIntent.SEEK:
		return "等队友·想接%s" % Quest.TYPE_NAMES[wanted_type]
	return "坚持单打"


func wanted_type_name() -> String:
	return Quest.TYPE_NAMES[wanted_type]


func intent_line() -> String:
	if party_intent == PartyIntent.SOLO:
		return "意向：习惯独行，看中委托就会独自出发。"
	return "意向：在柜台等队友，凑齐一队会一起出发；等不及也会独自接单（高难委托风险更高）。"


func can_join_party() -> bool:
	# 个别熟客（如格雷）默认拒绝搭伙——关系到「信赖」才有例外。
	if is_regular and bool(Regulars.def(regular_id).get("no_party", false)) and regular_stage < 2:
		return false
	# 过路客仍按意向：坚持单打的不进小队；熟客的独行只是倾向，可以列入。
	if state != State.QUEUEING:
		return false
	if party_intent == PartyIntent.SEEK:
		return true
	return is_regular


func nameplate_text() -> String:
	# 公开信息：职阶 + 职类 + 组队意向。不显示姓名、熟客标记、相处阶段。
	var rc := "%s%s" % [rank_title(), class_name_str()]
	if novice:
		return "新人·%s" % rc
	if party_intent == PartyIntent.SEEK:
		return "%s · 等队友·%s" % [rc, wanted_type_name()]
	return "%s · %s" % [rc, intent_short()]


## 公开职阶称谓（与 main.gd RANKS 同一套：见习/铜牌/铁牌/银牌/金牌）
func rank_title() -> String:
	const RANK_NAMES := ["见习", "铜牌", "铁牌", "银牌", "金牌"]
	return str(RANK_NAMES[clampi(level, 1, 5) - 1])


func setup_as_regular(p_def: Dictionary, saved: Dictionary) -> void:
	is_regular = true
	regular_id = str(p_def.get("id", ""))
	adv_name = str(p_def.get("name", ""))
	class_type = int(p_def.get("class_type", ClassType.WARRIOR))
	level = int(saved.get("level", p_def.get("level", 2)))
	power = level * 8 + randi_range(0, level * 4) + CLASS_POWER[class_type]
	patience_seconds = randf_range(42.0, 58.0)
	var intent := str(p_def.get("intent", "any"))
	if intent == "solo":
		party_intent = PartyIntent.SOLO
	elif intent == "seek":
		party_intent = PartyIntent.SEEK
		patience_seconds += randf_range(8.0, 16.0)
	else:
		if randf() < 0.55:
			party_intent = PartyIntent.SOLO
		else:
			party_intent = PartyIntent.SEEK
			patience_seconds += randf_range(8.0, 16.0)
	regular_stage = Regulars.stage_for(int(saved.get("rel", 0)))
	modulate = Color(1.03, 0.98, 0.90, 1.0)
	reserve_name(adv_name)


func move_to(pos: Vector2) -> void:
	waypoints.clear()
	_target = pos
	_has_target = true


## 多段路径：依次走完 points 后触发 arrived
func move_path(points: Array[Vector2]) -> void:
	waypoints = points.duplicate()
	_target = waypoints.pop_front()
	_has_target = true


func start_patience(seconds := -1.0) -> void:
	if seconds > 0.0:
		patience_seconds = seconds
	patience = 1.0
	_draining = true


func stop_patience() -> void:
	_draining = false


func _process(delta: float) -> void:
	_t += delta
	if _has_target:
		_walk_t += delta
		var d: Vector2 = _target - position
		var dist := d.length()
		if absf(d.x) > 4.0:
			_facing = signf(d.x)
		if dist <= _speed * delta or dist < 2.0:
			position = _target
			if waypoints.size() > 0:
				_target = waypoints.pop_front()
			else:
				_has_target = false
				arrived.emit()
		else:
			position += d.normalized() * _speed * delta
	if _draining:
		patience -= delta / patience_seconds
		if patience <= 0.0:
			patience = 0.0
			_draining = false
			patience_out.emit()
	queue_redraw()


func _draw() -> void:
	var sitting := state == State.SEATED or state == State.WAIT_DRINK or state == State.DRINKING
	var h := SPRITE_H * size_scale
	var bob := sin(_walk_t * 9.0) * 2.0 if _has_target else sin(_t * 2.2) * (0.4 if sitting else 0.8)
	var tilt := sin(_walk_t * 9.0) * 0.04 if _has_target else 0.0
	var tex := SHEET[class_type]
	var w := h * tex.get_width() / tex.get_height()
	# 坐姿：整体下蹲压缩（0.9），底边陷入凳面 2px；影子落在凳下地面
	var squash := 0.9 if sitting else 1.0
	var eff_h := h * squash
	var bottom := -2.0 if sitting else 0.0
	if sitting:
		draw_set_transform(Vector2(0, 36), 0.0, Vector2(0.8, 0.3))
		draw_circle(Vector2.ZERO, 13.0, Color(0.08, 0.04, 0.0, 0.18))
	else:
		draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 15.0 - bob * 0.3, Color(0.08, 0.04, 0.0, 0.30))
	# 角色贴图（起伏+摇摆+朝向翻转），脚底对齐节点原点
	draw_set_transform(Vector2(0, -bob), tilt, Vector2(_facing, 1.0))
	draw_texture_rect(tex, Rect2(-w / 2.0, bottom - eff_h, w, eff_h), false)
	if sitting:
		# 垂在袍摆前的小短脚（袍色加深）
		var foot_c: Color = CLASS_COLORS[class_type].darkened(0.4)
		draw_circle(Vector2(-6.0, bottom - 3.0), 3.4, foot_c)
		draw_circle(Vector2(6.0, bottom - 3.0), 3.4, foot_c)
	# 喝酒举杯（参考图喝酒角色的姿势）
	if state == State.DRINKING:
		var mx := w * 0.30
		var my := -eff_h * 0.48
		draw_rect(Rect2(mx, my, 9, 11), Color("#d98e3a"))
		draw_rect(Rect2(mx, my - 3, 9, 4), Color("#f7f0df"))
		draw_arc(Vector2(mx + 11, my + 5), 3.5, -PI / 2.0, PI / 2.0, 8, Color("#d98e3a"), 2.0)
	draw_set_transform(Vector2.ZERO)
	# 名牌
	var font := UITheme.ui_font()
	var name_txt := nameplate_text()
	var wname := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string_outline(font, Vector2(-wname / 2.0, -eff_h - 8), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.75))
	draw_string(font, Vector2(-wname / 2.0, -eff_h - 8), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.ink())
	# 耐心条
	if _draining:
		var bw := 32.0
		draw_rect(Rect2(-bw / 2.0, -eff_h - 4, bw, 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(-bw / 2.0 + 1, -eff_h - 3, (bw - 2) * patience, 2), Color.GREEN.lerp(Color.RED, 1.0 - patience))
	# 状态气泡
	if bubble != "":
		var bp := Vector2(w / 2.0 + 6.0, -eff_h + 14.0)
		draw_circle(bp, 11.0, Color("#f5e9d0"))
		draw_arc(bp, 11.0, 0.0, TAU, 24, OUTLINE, 2.0)
		if bubble == "quest":
			draw_string(font, bp + Vector2(-4, 7), "!", HORIZONTAL_ALIGNMENT_CENTER, 8, 18, Color("#a33d2e"))
		elif bubble == "beer":
			draw_rect(Rect2(bp + Vector2(-5, -5), Vector2(9, 9)), Color("#d98e3a"))
			draw_rect(Rect2(bp + Vector2(-5, -8), Vector2(9, 3.5)), Color("#f7f0df"))


static func reset_name_pool() -> void:
	_name_pool.clear()


static func reserve_name(n: String) -> void:
	if n.is_empty():
		return
	if _name_pool.is_empty():
		_name_pool = NAMES.duplicate()
		_name_pool.shuffle()
	_name_pool.erase(n)


func to_dict() -> Dictionary:
	var d := {
		"adv_name": adv_name,
		"level": level,
		"class_type": class_type,
		"power": power,
		"state": state,
		"position": [position.x, position.y],
		"patience": patience,
		"patience_seconds": patience_seconds,
		"draining": _draining,
		"quest_success": quest_success,
		"return_hour": return_hour,
		"bubble": bubble,
		"order_name": order_name,
		"order_price": order_price,
		"seat_index": seat_index,
		"queue_index": queue_index,
		"party_intent": party_intent,
		"party_id": party_id,
		"is_party_leader": is_party_leader,
		"in_party_draft": in_party_draft,
		"is_regular": is_regular,
		"regular_id": regular_id,
		"regular_stage": regular_stage,
		"risky": risky,
		"wounded_return": wounded_return,
		"novice": novice,
		"novice_wins": novice_wins,
		"wanted_type": wanted_type,
		"taverned": taverned,
		"drink_only": drink_only,
		"tavern_purpose": tavern_purpose,
		"deferred_once": deferred_once,
		"carries_rumor": carries_rumor,
		"rumor_price": rumor_price,
		"notary": notary,
		"notary_item": notary_item,
		"notary_tier": notary_tier,
		"notary_fee": notary_fee,
		"notary_faction": notary_faction,
		"size_scale": size_scale,
		"facing": _facing,
	}
	if assigned_quest != null:
		d["assigned_quest"] = assigned_quest.to_dict()
	return d


func apply_save(d: Dictionary) -> void:
	adv_name = str(d.get("adv_name", ""))
	level = int(d.get("level", 1))
	class_type = int(d.get("class_type", ClassType.WARRIOR))
	power = int(d.get("power", 10))
	state = int(d.get("state", State.ENTERING))
	var pos: Variant = d.get("position", [0.0, 0.0])
	if pos is Array and pos.size() >= 2:
		position = Vector2(float(pos[0]), float(pos[1]))
	patience = float(d.get("patience", 1.0))
	patience_seconds = float(d.get("patience_seconds", 50.0))
	_draining = bool(d.get("draining", false))
	quest_success = bool(d.get("quest_success", false))
	return_hour = float(d.get("return_hour", -1.0))
	bubble = str(d.get("bubble", ""))
	order_name = str(d.get("order_name", ""))
	order_price = int(d.get("order_price", 0))
	seat_index = int(d.get("seat_index", -1))
	queue_index = int(d.get("queue_index", -1))
	party_intent = int(d.get("party_intent", PartyIntent.SOLO))
	party_id = str(d.get("party_id", ""))
	is_party_leader = bool(d.get("is_party_leader", false))
	in_party_draft = bool(d.get("in_party_draft", false))
	is_regular = bool(d.get("is_regular", false))
	regular_id = str(d.get("regular_id", ""))
	regular_stage = int(d.get("regular_stage", 0))
	risky = bool(d.get("risky", false))
	wounded_return = bool(d.get("wounded_return", false))
	novice = bool(d.get("novice", false))
	novice_wins = int(d.get("novice_wins", 0))
	wanted_type = int(d.get("wanted_type", Quest.QuestType.SUBJUGATION))
	taverned = bool(d.get("taverned", false))
	drink_only = bool(d.get("drink_only", false))
	tavern_purpose = str(d.get("tavern_purpose", ""))
	deferred_once = bool(d.get("deferred_once", false))
	carries_rumor = str(d.get("carries_rumor", ""))
	rumor_price = int(d.get("rumor_price", 0))
	notary = bool(d.get("notary", false))
	notary_item = str(d.get("notary_item", ""))
	notary_tier = str(d.get("notary_tier", "common"))
	notary_fee = int(d.get("notary_fee", 0))
	notary_faction = str(d.get("notary_faction", ""))
	size_scale = float(d.get("size_scale", 1.0))
	_facing = float(d.get("facing", 1.0))
	var qdata: Variant = d.get("assigned_quest", null)
	if qdata is Dictionary:
		assigned_quest = Quest.from_dict(qdata)
	else:
		assigned_quest = null
	modulate = Color(1.03, 0.98, 0.90, 1.0)
	reserve_name(adv_name)
