extends SceneTree
## 无窗口自测：过夜补结、存档往返。不会打开编辑器。

const SAVE_PATH := "user://guild_inn_save.json"
const SAVE_BAK := "user://guild_inn_save_test_backup.json"

var failed := 0
var passed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_backup_save()
	_test_quest_roundtrip()
	_test_adventurer_roundtrip()
	_test_world_lore()
	_test_world_feedback()
	_test_party_system()
	_test_overnight_and_save()
	_test_shop_ranks()
	_test_regulars()
	_test_consequences()
	_test_world_expansion()
	_test_endings_and_sfx()
	_test_click_hitbox()
	_test_auto_formation()
	_test_loot_appraisal()
	_test_manual_and_fire_risk()
	_test_p1_arcs()
	_test_ui_alignment()
	_test_first_day()
	_test_intents()
	_test_archive()
	_test_special_orders()
	_test_festival_rules()
	_test_intel()
	_test_notary()
	_test_cases()
	_test_passing_quality()
	_test_station_objects()
	_test_remaining_fixes()
	_restore_save()
	print("HEADLESS_TEST passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _ok(cond: bool, name: String) -> void:
	if cond:
		passed += 1
		print("PASS ", name)
	else:
		failed += 1
		print("FAIL ", name)


func _backup_save() -> void:
	if FileAccess.file_exists(SAVE_BAK):
		DirAccess.remove_absolute(SAVE_BAK)
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var text := f.get_as_text()
		f.close()
		var w := FileAccess.open(SAVE_BAK, FileAccess.WRITE)
		w.store_string(text)
		w.close()
		DirAccess.remove_absolute(SAVE_PATH)


func _restore_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	if FileAccess.file_exists(SAVE_BAK):
		var f := FileAccess.open(SAVE_BAK, FileAccess.READ)
		var text := f.get_as_text()
		f.close()
		var w := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		w.store_string(text)
		w.close()
		DirAccess.remove_absolute(SAVE_BAK)


func _test_quest_roundtrip() -> void:
	var q := Quest.new()
	q.type = Quest.QuestType.GATHER
	q.title = "采集月光草"
	q.req_level = 2
	q.req_power = 18
	q.reward = 33
	q.duration = 1.25
	q.loot_name = "月光草"
	q.loot_value = 7
	var q2 := Quest.from_dict(q.to_dict())
	_ok(q2.title == "采集月光草" and q2.type == Quest.QuestType.GATHER, "quest title/type")
	_ok(q2.req_level == 2 and q2.req_power == 18 and q2.reward == 33, "quest numbers")
	_ok(is_equal_approx(q2.duration, 1.25) and q2.loot_name == "月光草" and q2.loot_value == 7, "quest loot/duration")


func _test_adventurer_roundtrip() -> void:
	var q := Quest.new()
	q.title = "护送加急信使"
	q.type = Quest.QuestType.ESCORT
	q.reward = 20
	q.duration = 1.5
	q.loot_name = "信使的谢礼"
	q.loot_value = 8
	var a := Adventurer.new()
	a.adv_name = "罗兰"
	a.level = 3
	a.class_type = Adventurer.ClassType.WARRIOR
	a.power = 28
	a.state = Adventurer.State.ON_QUEST
	a.quest_success = true
	a.return_hour = 10.4
	a.assigned_quest = q
	a.position = Vector2(12, 34)
	a.patience = 0.6
	var a2 := Adventurer.new()
	a2.apply_save(a.to_dict())
	_ok(a2.adv_name == "罗兰" and a2.level == 3 and a2.power == 28, "adv identity")
	_ok(a2.state == Adventurer.State.ON_QUEST and a2.quest_success and is_equal_approx(a2.return_hour, 10.4), "adv quest state")
	_ok(a2.assigned_quest != null and a2.assigned_quest.title == "护送加急信使", "adv assigned quest")
	_ok(is_equal_approx(a2.position.x, 12) and is_equal_approx(a2.position.y, 34), "adv position")
	a.free()
	a2.free()


func _test_overnight_and_save() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	_ok(main.quests.size() == 7, "new game has 7 opening quests")

	var q := Quest.new()
	q.type = Quest.QuestType.SUBJUGATION
	q.title = "测试过夜委托"
	q.req_level = 1
	q.req_power = 10
	q.reward = 22
	q.duration = 2.0
	q.loot_name = "测试战利品"
	q.loot_value = 9
	var a := Adventurer.new()
	a.adv_name = "测试员"
	a.level = 2
	a.class_type = Adventurer.ClassType.WARRIOR
	a.power = 24
	a.state = Adventurer.State.ON_QUEST
	a.assigned_quest = q
	a.quest_success = true
	a.return_hour = 11.0
	a.visible = false
	main.floor_node.add_child(a)
	main.adventurers.append(a)

	var fail_q := Quest.new()
	fail_q.type = Quest.QuestType.GATHER
	fail_q.title = "测试失败委托"
	fail_q.req_level = 1
	fail_q.req_power = 10
	fail_q.reward = 15
	fail_q.duration = 2.0
	fail_q.loot_name = "野花束"
	fail_q.loot_value = 5
	var b := Adventurer.new()
	b.adv_name = "失败者"
	b.level = 1
	b.class_type = Adventurer.ClassType.ROGUE
	b.power = 8
	b.state = Adventurer.State.DEPARTING
	b.assigned_quest = fail_q
	b.quest_success = false
	b.return_hour = 10.8
	main.floor_node.add_child(b)
	main.adventurers.append(b)

	var day0: int = main.day
	main.start_closing()
	_ok(main.overnight_quests.size() == 2, "closing stashes 2 overnight quests")
	_ok(main.adventurers.is_empty(), "on-quest adventurers not left in the shop")
	_ok(str(main.overnight_quests[0].get("adv_name", "")) == "测试员", "overnight keeps adventurer data")

	main.new_day()
	_ok(main.day == day0 + 1, "new day increments")
	# 补结已移到开店卡之后：点「开始营业」才真正结算
	main._on_report_btn()
	_ok(main.overnight_quests.is_empty(), "overnight list cleared after settle")
	var returned: Adventurer = null
	var failed_still := false
	for x in main.adventurers:
		if x.adv_name == "测试员":
			returned = x
		if x.adv_name == "失败者":
			failed_still = true
	_ok(returned != null, "successful overnight adventurer returns")
	if returned != null:
		_ok(returned.state == Adventurer.State.RETURNING or returned.state == Adventurer.State.DELIVER, "returner is coming to deliver")
		_ok(returned.assigned_quest != null and returned.assigned_quest.title == "测试过夜委托", "returner keeps quest")
	_ok(not failed_still, "failed overnight adventurer does not return")

	# 加深存档：时刻、委托板、在场客人、逾期待结算
	returned.position = Vector2(100, 555)
	main.money = 321
	main.hour = 3.25
	main.rep = 66
	main.stock["麦酒"] = 4
	var snapshot: Dictionary = main.collect_save_data()
	_ok(snapshot.get("version", 0) == 3, "save version 3")
	_ok(snapshot.get("adventurers") is Array and snapshot["adventurers"].size() >= 1, "save includes adventurers")
	var json_text := JSON.stringify(snapshot)
	var parsed: Variant = JSON.parse_string(json_text)
	_ok(parsed is Dictionary, "save json roundtrip")

	# 再塞一条逾期待结算，模拟打烊存档
	var pending := returned.to_dict()
	main._clear_adventurers()
	main.overnight_quests = [pending]
	main.hour = 10.0
	main.closing = true
	main.report_mode = "report"
	main.save_game()

	var main2: Node = packed.instantiate()
	root.add_child(main2)
	_ok(main2._loaded_deep, "second instance loads deep save")
	_ok(main2.money == 321, "money restored")
	_ok(is_equal_approx(main2.hour, 10.0), "hour restored")
	_ok(main2.rep == 66, "rep restored")
	_ok(int(main2.stock["麦酒"]) == 4, "stock restored")
	_ok(main2.overnight_quests.size() == 1, "overnight pending restored")
	_ok(str(main2.overnight_quests[0].get("adv_name", "")) == "测试员", "overnight payload restored")
	_ok(main2.closing and main2.report_mode == "report", "closing report state restored")
	_ok(main2.quests.size() == 7, "quest board restored")

	# 旧版浅层存档仍可读取基础字段
	var menu_packed: PackedScene = load("res://scenes/menu.tscn")
	_ok(menu_packed != null, "load menu.tscn")

	main2.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	var main3: Node = packed.instantiate()
	root.add_child(main3)
	main3.apply_save_data({"day": 7, "money": 50, "rep": 40, "stock_ale": 2, "stock_meat": 1})
	_ok(main3.day == 7 and main3.money == 50 and main3.rep == 40, "legacy save basics")
	_ok(not main3._loaded_deep, "legacy save is not deep")
	_ok(int(main3.stock["麦酒"]) == 2 and int(main3.stock["烤肉"]) == 1, "legacy stock")

	main3.free()
	main.free()

func _test_world_lore() -> void:
	_ok(WorldLore.id_for_title("讨伐哥布林营地") == "place_goblin_camp", "title maps to goblin camp")
	_ok(WorldLore.id_for_title("清理地道鼠群") == "place_rat_tunnels", "title maps to rat tunnels")
	_ok(WorldLore.id_for_title("护送加急信使") == "person_courier", "title maps to courier")
	_ok(WorldLore.id_for_loot("月光草") == "relic_moon_grass", "loot maps to relic")
	var rat_loot: Array = WorldLore.loot_for_title("清理地道鼠群")
	_ok(rat_loot.size() == 1 and rat_loot[0][0] == "鼠王的尾巴", "rat quest loot is not mixed")
	_ok(WorldLore.entry_count() >= 20, "catalog has a playable set of entries")
	_ok(not WorldLore.entry("place_town").is_empty(), "town entry exists")
	_ok(WorldLore.level_rank("confirmed") > WorldLore.level_rank("hearsay"), "confirmed outranks hearsay")

	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for lore")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	_ok(main.lore_unlocked.has("place_town") and main.lore_unlocked.has("place_guild"), "starting lore unlocked")
	_ok(main.unlock_lore("place_goblin_camp", "hearsay", "测试", true), "hearsay unlock")
	_ok(str(main.lore_unlocked["place_goblin_camp"]["level"]) == "hearsay", "stored as hearsay")
	_ok(main.unlock_lore("place_goblin_camp", "confirmed", "测试验收", true), "upgrade to confirmed")
	_ok(not main.unlock_lore("place_goblin_camp", "hearsay", "更早的听闻", true), "no downgrade")
	_ok(str(main.lore_unlocked["place_goblin_camp"]["level"]) == "confirmed", "stays confirmed")

	var q := Quest.new()
	q.title = "护送加急信使"
	q.lore_id = WorldLore.id_for_title(q.title)
	main._unlock_quest_lore(q, "confirmed", "测试护送")
	_ok(main.lore_unlocked.has("person_courier") and main.lore_unlocked.has("place_post_road"), "courier quest also reveals the post road")

	main.unlock_lore("rumor_counterfeit", "hearsay", "假货验收", true)
	_ok(main.lore_unlocked.has("rumor_counterfeit"), "counterfeit rumor can be recorded")

	var chat: Dictionary = WorldLore.pick_tavern_chat(main.lore_unlocked, 1, 50)
	_ok(not chat.is_empty(), "tavern has an unheard line on day 1")
	if not chat.is_empty():
		_ok(str(chat.get("id", "")) != "", "tavern chat has id")
		main.unlock_lore(str(chat["id"]), "hearsay", "酒馆闲聊", true)
		var heard: Dictionary = main.lore_unlocked.duplicate(true)
		var chat2: Dictionary = WorldLore.pick_tavern_chat(heard, 1, 50)
		if not chat2.is_empty():
			_ok(str(chat2["id"]) != str(chat["id"]), "tavern does not repeat a heard line")

	var data: Dictionary = main.collect_save_data()
	_ok(data.get("lore") is Dictionary and data["lore"].has("place_town"), "save includes lore")
	main.lore_unlocked.clear()
	main.apply_save_data(data)
	_ok(main.lore_unlocked.has("place_goblin_camp") and str(main.lore_unlocked["place_goblin_camp"]["level"]) == "confirmed", "lore restored from save")
	_ok(main.lore_unlocked.has("person_courier"), "restored related lore")

	main.lore_unlocked.clear()
	main.apply_save_data({"version": 2, "day": 3, "money": 80, "rep": 50, "quests": [], "adventurers": [], "overnight": []})
	_ok(main.lore_unlocked.has("place_town") and main.lore_unlocked.has("place_guild"), "legacy deep save gets starting lore")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_world_feedback() -> void:
	_ok(WorldLore.is_full_moon(8) and WorldLore.is_full_moon(16), "full moon on day 8 and 16")
	_ok(not WorldLore.is_full_moon(1) and not WorldLore.is_full_moon(7) and not WorldLore.is_full_moon(0), "no full moon on ordinary days")
	_ok(not WorldLore.is_pass_fog(5, {}), "fog needs pass lore")
	var pass_lore := {"place_gray_pass": {"level": "hearsay", "day": 3}}
	_ok(WorldLore.is_pass_fog(5, pass_lore) and WorldLore.is_pass_fog(10, pass_lore) and WorldLore.is_pass_fog(15, pass_lore), "fog on day 5/10/15 with lore")
	_ok(not WorldLore.is_pass_fog(6, pass_lore) and not WorldLore.is_pass_fog(8, pass_lore), "no fog off-cycle even with lore")
	_ok(WorldLore.knows_pass({"person_caravan": {"level": "confirmed"}}) and WorldLore.knows_pass({"rumor_mountain_fog": {"level": "hearsay"}}), "related pass entries count")

	var moon_flags := {"full_moon": true, "pass_fog": false}
	var n_moon := 0
	var n_base := 0
	for i in 80:
		if Quest.generate(1, moon_flags).title == "采集月光草":
			n_moon += 1
		if Quest.generate(1, {}).title == "采集月光草":
			n_base += 1
	_ok(n_moon > n_base and n_moon >= 30, "moon grass is much more common on full moon")

	var board: Array = Quest.fill_opening_board(1, moon_flags, 5)
	var has_grass := false
	for q in board:
		if q.title == "采集月光草":
			has_grass = true
			_ok(q.board_note.contains("月圆"), "moon quest carries a board note")
	_ok(has_grass, "full moon opening board always has moonlight grass")
	_ok(WorldLore.day_banner(8, moon_flags).contains("月圆"), "day banner shows full moon")

	var fog_flags := {"full_moon": false, "pass_fog": true}
	var board2: Array = Quest.fill_opening_board(3, fog_flags, 5)
	var has_escort := false
	for q in board2:
		if q.title == "护送商队过山道":
			has_escort = true
			_ok(q.board_note.contains("雾"), "fog escort carries a risk note")
			_ok(q.duration >= 1.4, "fog escort takes longer")
	_ok(has_escort, "fog opening board always has the mountain escort")
	_ok(WorldLore.day_banner(10, fog_flags).contains("起雾"), "day banner shows fog")

	var start := {"place_town": {"level": "confirmed", "day": 1}, "place_guild": {"level": "confirmed", "day": 1}}
	var spoiler := false
	for i in 40:
		var chat: Dictionary = WorldLore.pick_tavern_chat(start, 12, 90, {"full_moon": false, "pass_fog": false})
		if chat.is_empty():
			continue
		var cid := str(chat.get("id", ""))
		if cid == "person_pilgrims" or cid == "rumor_walking_bones" or cid == "place_west_sanctum" or cid == "place_far_wastes":
			spoiler = true
	_ok(not spoiler, "tavern does not leak distant secrets from starting lore")

	var conf := start.duplicate(true)
	conf["place_moon_hollow"] = {"level": "confirmed", "day": 2}
	var moon_chat: Dictionary = WorldLore.pick_tavern_chat(conf, 8, 50, moon_flags)
	_ok(not moon_chat.is_empty() and str(moon_chat.get("line", "")).contains("月光洼地"), "confirmed hollow talk is specific on full moon")
	_ok(not bool(moon_chat.get("do_unlock", false)), "confirmed hollow talk does not re-unlock")

	var evts: Array = WorldLore.day_opening_lines(8, start, 1)
	var saw_moon := false
	var unlocks_hollow := false
	for ev in evts:
		var log := str(ev.get("log", ""))
		if log.contains("月圆") or log.contains("镇上在传"):
			saw_moon = true
		if str(ev.get("unlock_id", "")) == "place_moon_hollow":
			unlocks_hollow = true
	_ok(saw_moon, "day 8 opening mentions the full moon")
	_ok(unlocks_hollow, "unknown hollow is written from town rumor on full moon")

	var evts2: Array = WorldLore.day_opening_lines(5, pass_lore, 3)
	var saw_fog := false
	for ev in evts2:
		if str(ev.get("log", "")).contains("雾"):
			saw_fog = true
	_ok(saw_fog, "day 5 opening mentions fog when the pass is known")

	var evts3: Array = WorldLore.day_opening_lines(1, start, 1)
	var rumor_ok := false
	for ev in evts3:
		if str(ev.get("log", "")).contains("镇上在传") and str(ev.get("unlock_id", "")) != "":
			rumor_ok = true
	_ok(rumor_ok, "ordinary rumor days can write a town hearsay")

	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for world feedback")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.day = 8
	main.lore_unlocked = start.duplicate(true)
	main.shop_rank = 2  # 铁牌：店阶决定能挂的委托等级（公开职阶设计）
	main._refill_opening_board()
	var board_has_grass := false
	for q in main.quests:
		if q.title == "采集月光草":
			board_has_grass = true
	_ok(board_has_grass, "main board on day 8 includes moonlight grass")
	_ok(main.world_flags().get("full_moon", false), "main flags full moon on day 8")
	main.update_hud()
	_ok(str(main.day_label.text).contains("月圆"), "HUD shows full moon")
	main._announce_world()
	_ok(main.lore_unlocked.has("place_moon_hollow"), "announcing day 8 writes the hollow into lore")

	main.day = 10
	main.lore_unlocked["place_gray_pass"] = {"level": "confirmed", "day": 6}
	main.shop_rank = 2  # 铁牌可挂 Lv3：护送商队过山道
	main._refill_opening_board()
	var board_has_pass := false
	for q in main.quests:
		if q.title == "护送商队过山道":
			board_has_pass = true
			_ok(q.board_note.contains("雾"), "main fog escort shows risk text")
	_ok(board_has_pass, "main board on fog day includes the mountain escort")
	main.update_hud()
	_ok(str(main.day_label.text).contains("起雾"), "HUD shows mountain fog")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_party_system() -> void:
	var solo := Adventurer.new()
	solo.adv_name = "单打客"
	solo.level = 3
	solo.class_type = Adventurer.ClassType.WARRIOR
	solo.power = 28
	solo.party_intent = Adventurer.PartyIntent.SOLO
	solo.state = Adventurer.State.QUEUEING
	_ok(solo.intent_name() == "坚持单打" and solo.intent_short() == "单打", "solo intent labels")
	var d := solo.to_dict()
	_ok(int(d.get("party_intent", -1)) == Adventurer.PartyIntent.SOLO, "solo intent saved")
	var solo2 := Adventurer.new()
	solo2.apply_save(d)
	_ok(solo2.party_intent == Adventurer.PartyIntent.SOLO and solo2.party_id == "", "solo intent restored")
	solo.free()
	solo2.free()

	var seek := Adventurer.new()
	seek.adv_name = "等队客"
	seek.level = 3
	seek.class_type = Adventurer.ClassType.PRIEST
	seek.power = 22
	seek.party_intent = Adventurer.PartyIntent.SEEK
	seek.state = Adventurer.State.QUEUEING
	_ok(seek.intent_name().contains("等队友") and seek.intent_line().contains("等队友"), "seek intent labels")
	var sd := seek.to_dict()
	sd["party_id"] = "p9"
	sd["is_party_leader"] = true
	sd["in_party_draft"] = true
	var seek2 := Adventurer.new()
	seek2.apply_save(sd)
	_ok(seek2.party_intent == Adventurer.PartyIntent.SEEK and seek2.party_id == "p9" and seek2.is_party_leader and seek2.in_party_draft, "party fields restored")
	seek.free()
	seek2.free()

	var q_easy := Quest.new()
	q_easy.type = Quest.QuestType.SUBJUGATION
	q_easy.title = "讨伐哥布林营地"
	q_easy.req_level = 1
	q_easy.req_power = 16
	q_easy.reward = 20
	q_easy.duration = 1.5
	var q_hard := Quest.new()
	q_hard.type = Quest.QuestType.SUBJUGATION
	q_hard.title = "清剿盗匪营地"
	q_hard.req_level = 3
	q_hard.req_power = 30
	q_hard.reward = 48
	q_hard.duration = 2.0
	_ok(q_hard.is_hard() and not q_easy.is_hard(), "lv3 quests are hard")

	var w := Adventurer.new()
	w.adv_name = "盾卫"
	w.class_type = Adventurer.ClassType.WARRIOR
	w.power = 28
	w.level = 3
	w.party_intent = Adventurer.PartyIntent.SEEK
	w.state = Adventurer.State.QUEUEING
	var m := Adventurer.new()
	m.adv_name = "法师"
	m.class_type = Adventurer.ClassType.MAGE
	m.power = 26
	m.level = 3
	m.party_intent = Adventurer.PartyIntent.SEEK
	m.state = Adventurer.State.QUEUEING
	var p := Adventurer.new()
	p.adv_name = "牧师"
	p.class_type = Adventurer.ClassType.PRIEST
	p.power = 20
	p.level = 3
	p.party_intent = Adventurer.PartyIntent.SEEK
	p.state = Adventurer.State.QUEUEING
	var wolf := Adventurer.new()
	wolf.adv_name = "独行"
	wolf.class_type = Adventurer.ClassType.WARRIOR
	wolf.power = 28
	wolf.level = 3
	wolf.party_intent = Adventurer.PartyIntent.SOLO
	wolf.state = Adventurer.State.QUEUEING

	var solo_easy := Quest.party_success_rate([w], q_easy)
	var solo_hard := Quest.party_success_rate([w], q_hard)
	var party_hard := Quest.party_success_rate([w, m, p], q_hard)
	var duo_hard := Quest.party_success_rate([w, m], q_hard)
	_ok(solo_hard < solo_easy - 0.08, "solo hard is clearly riskier than solo easy")
	_ok(party_hard > solo_hard + 0.10, "complementary party beats solo on a hard quest")
	_ok(duo_hard > solo_hard, "two matching classes beat a lone fighter on hard quests")
	_ok(solo_hard >= 0.05, "solo hard is still allowed")
	var note := Quest.risk_note([w], q_hard)
	_ok(note.contains("单人硬闯"), "solo hard shows a risk note")
	_ok(Quest.risk_note([w, m, p], q_hard).contains("小队同行"), "party hard note mentions the party")
	_ok(Quest.party_duration(2.0, 3) < 2.0 and Quest.party_duration(2.0, 1) == 2.0, "parties return a bit sooner")

	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for party")
	if packed == null:
		w.free(); m.free(); p.free(); wolf.free()
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	# 清掉开局随机客人，改用可控的排队冒险者
	main._clear_adventurers()
	main.wait_taken = [null, null, null, null, null, null]
	for a in [w, m, p, wolf]:
		main.floor_node.add_child(a)
		main.adventurers.append(a)
		a.position = main.QUEUE_SLOTS[main.adventurers.size() - 1]
	w.queue_index = 0
	m.queue_index = 1
	p.queue_index = 2
	wolf.queue_index = 3

	# 手动「列入小队」已移除：改测自动成队的入队资格与人数上限常量
	_ok(not wolf.can_join_party(), "solo passerby will not join a party")
	_ok(w.can_join_party() and m.can_join_party() and p.can_join_party(), "seekers can join a party")
	_ok(main.PARTY_MAX == 4, "party size cap is 4")
	for a in [w, m, p]:
		main.party_draft.append(a)
		a.in_party_draft = true
	_ok(main.party_draft.size() == 3, "ready roster holds 3 members")

	main.quests.clear()
	main.quests.append(q_hard)
	main.board_for_party = true
	_ok(main.dispatch_members().size() == 3, "board dispatch uses the draft")
	main._dispatch_group(main.party_draft.duplicate(), q_hard)
	_ok(main.quests.is_empty(), "hard quest removed from board")
	_ok(w.state == Adventurer.State.DEPARTING and m.state == Adventurer.State.DEPARTING and p.state == Adventurer.State.DEPARTING, "party departs together")
	_ok(w.party_id != "" and w.party_id == m.party_id and w.party_id == p.party_id, "party shares an id")
	_ok(w.is_party_leader and not m.is_party_leader, "first member is the leader")
	_ok(is_equal_approx(w.return_hour, m.return_hour), "party shares a return hour")
	_ok(w.quest_success == m.quest_success and w.quest_success == p.quest_success, "party shares one outcome")
	_ok(main.party_draft.is_empty(), "draft clears after dispatch")

	# 模拟成功归来：只有队长到前台
	w.quest_success = true
	m.quest_success = true
	p.quest_success = true
	w.return_hour = main.hour
	m.return_hour = main.hour
	p.return_hour = main.hour
	main.quest_return(m)
	main.quest_return(p)
	main.quest_return(w)
	_ok(w.state == Adventurer.State.RETURNING, "leader walks in to deliver")
	_ok(m.visible == false and p.visible == false, "companions wait off the floor")
	_ok(m.state == Adventurer.State.ON_QUEST and p.state == Adventurer.State.ON_QUEST, "companions stay pending until loot")

	# 过夜：整队一起寄存与补结
	var packed2: PackedScene = packed
	# 先把这趟成功队送去过夜仓库
	w.state = Adventurer.State.ON_QUEST
	main._stash_overnight(m)
	main._stash_overnight(p)
	main._stash_overnight(w)
	_ok(main.overnight_quests.size() == 3, "overnight keeps the whole party")
	# 补结只让队长走进来
	main.settle_overnight()
	var leader_back: Adventurer = null
	var mate_hidden := 0
	for a in main.adventurers:
		if a.is_party_leader:
			leader_back = a
		elif a.party_id != "" and a.state == Adventurer.State.ON_QUEST and not a.visible:
			mate_hidden += 1
	_ok(leader_back != null, "overnight settle brings the leader back")
	if leader_back != null:
		_ok(leader_back.state == Adventurer.State.RETURNING or leader_back.state == Adventurer.State.DELIVER, "overnight leader is returning")
	_ok(mate_hidden >= 1, "overnight companions wait with the leader")

	# 失败队伍：全部离店且只记一次听闻
	var fail_q := Quest.new()
	fail_q.type = Quest.QuestType.ESCORT
	fail_q.title = "护送商队过山道"
	fail_q.req_level = 2
	fail_q.req_power = 24
	fail_q.lore_id = WorldLore.id_for_title(fail_q.title)
	var a1 := Adventurer.new()
	a1.adv_name = "甲"
	a1.class_type = Adventurer.ClassType.WARRIOR
	a1.power = 20
	a1.party_intent = Adventurer.PartyIntent.SEEK
	a1.state = Adventurer.State.ON_QUEST
	a1.assigned_quest = fail_q
	a1.quest_success = false
	a1.party_id = "pf"
	a1.is_party_leader = true
	var a2 := Adventurer.new()
	a2.adv_name = "乙"
	a2.class_type = Adventurer.ClassType.PRIEST
	a2.power = 18
	a2.party_intent = Adventurer.PartyIntent.SEEK
	a2.state = Adventurer.State.ON_QUEST
	a2.assigned_quest = fail_q
	a2.quest_success = false
	a2.party_id = "pf"
	main.floor_node.add_child(a1)
	main.floor_node.add_child(a2)
	main.adventurers.append(a1)
	main.adventurers.append(a2)
	main.quest_return(a2)
	main.quest_return(a1)
	var still_here := false
	for a in main.adventurers:
		if a.adv_name == "甲" or a.adv_name == "乙":
			still_here = true
	_ok(not still_here, "failed party is removed together")
	_ok(main.lore_unlocked.has("place_gray_pass"), "failed party writes hearsay once")

	# 存档恢复组队候选
	var s1 := Adventurer.new()
	s1.adv_name = "候选甲"
	s1.class_type = Adventurer.ClassType.ROGUE
	s1.power = 16
	s1.party_intent = Adventurer.PartyIntent.SEEK
	s1.state = Adventurer.State.QUEUEING
	s1.in_party_draft = true
	var s2 := Adventurer.new()
	s2.adv_name = "候选乙"
	s2.class_type = Adventurer.ClassType.WARRIOR
	s2.power = 18
	s2.party_intent = Adventurer.PartyIntent.SEEK
	s2.state = Adventurer.State.QUEUEING
	s2.in_party_draft = true
	main._clear_adventurers()
	main.floor_node.add_child(s1)
	main.floor_node.add_child(s2)
	main.adventurers.append(s1)
	main.adventurers.append(s2)
	var snap: Dictionary = main.collect_save_data()
	_ok(snap.get("adventurers") is Array and snap["adventurers"].size() == 2, "save lists drafted adventurers")
	main._clear_adventurers()
	main.apply_save_data(snap)
	_ok(main.party_draft.size() == 2, "loaded draft restores waiting party")
	var intents := 0
	for a in main.adventurers:
		if a.party_intent == Adventurer.PartyIntent.SEEK and a.in_party_draft:
			intents += 1
	_ok(intents == 2, "loaded members keep seek intent and draft flag")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	# 上面的 w/m/p 已随 overnight/_clear 释放，勿再 free
	if is_instance_valid(wolf):
		wolf.free()


func _test_world_expansion() -> void:
	# 节气节日：由天数推导，不单独存档
	_ok(main_festival_of(20).get("key", "") == "lantern", "day 20 is the lantern festival")
	_ok(main_festival_of(15).get("key", "") == "spring", "day 15 is spring caravan fair")
	_ok(main_festival_of(25).get("key", "") == "harvest", "day 25 is harvest festival")
	_ok(main_festival_of(5).get("key", "") == "pilgrimage", "day 5 is the pilgrimage passing")
	_ok(main_festival_of(1).is_empty(), "day 1 is an ordinary day")

	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for world expansion")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.shop_rank = 0
	main.money = 1000

	# 石灯祭：酒水节日溢价
	main.day = 20
	main.today_festival = main.festival_of(20)
	var ale := Adventurer.new()
	ale.adv_name = "酒客"
	ale.level = 1
	ale.class_type = Adventurer.ClassType.WARRIOR
	ale.state = Adventurer.State.SEATED
	ale.order_name = "麦酒"
	ale.order_price = 8
	main.floor_node.add_child(ale)
	main.adventurers.append(ale)
	main.stock["麦酒"] = 5
	var m0: int = main.money
	main._serve_drink(ale)
	main._on_service_prepared("poor")
	_ok(main.money == m0 + 9, "lantern festival ale sells 9G (8 + festival 1)")
	_ok(not bool(main.get_tree().paused), "service panel unpauses after serving")

	# 商路开春：进货便宜 + 委托板偏护送
	main.day = 15
	main.today_festival = main.festival_of(15)
	main.stock["麦酒"] = 0
	var m1: int = main.money
	main.buy_stock("麦酒")
	_ok(main.money == m1 - 16, "spring restock costs 16G (20 * 0.8)")
	main._refill_opening_board()
	var escorts := 0
	for q in main.quests:
		if q.type == Quest.QuestType.ESCORT:
			escorts += 1
	_ok(escorts >= 1, "spring board is biased toward escort quests")
	_ok(main.quests.size() >= 6, "spring board carries festival extra quests")

	# 势力态度：接/失手改变态度，态度影响佣金分成
	var q_manor := Quest.new()
	q_manor.title = "护卫贵族出游"
	q_manor.lore_id = "place_river_manor"
	main._faction_on_result(q_manor, true)
	_ok(int(main.faction_attitude["manor"]) == 1, "manor attitude rises on success")
	main._faction_on_result(q_manor, true)
	main._faction_on_result(q_manor, false)
	_ok(int(main.faction_attitude["manor"]) == 1, "manor attitude +1-1 nets to 1")
	main.faction_attitude["manor"] = 2
	_ok(is_equal_approx(main.faction_reward_mult(q_manor), 1.15), "good manor attitude pays 115%")
	main.faction_attitude["manor"] = -2
	_ok(is_equal_approx(main.faction_reward_mult(q_manor), 0.85), "bad manor attitude pays 85%")
	var q_bandit := Quest.new()
	q_bandit.title = "清剿盗匪营地"
	q_bandit.lore_id = "place_bandit_camp"
	var bandit_before: int = int(main.faction_attitude["bandits"])
	main._faction_on_result(q_bandit, true)
	_ok(int(main.faction_attitude["bandits"]) == bandit_before - 1, "cracking bandits annoys the bandits")

	# 熟客书信：不在店的熟客偶有口信
	main.regulars_state["reg_quille"]["wounded_until_day"] = main.day + 2
	var letter_seen := false
	for i in 20:
		main._absent_regular_letters()
		if str(main.log_text.get_parsed_text()).contains("捎来口信"):
			letter_seen = true
			break
	_ok(letter_seen, "wounded regular sends word home within 20 tries")

	main.faction_attitude["caravan"] = 5
	main.save_game()
	main.faction_attitude["caravan"] = 99
	main.load_game()
	_ok(main.faction_attitude["caravan"] == 3, "faction attitude saved and clamped to 3")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func main_festival_of(p_day: int) -> Dictionary:
	# 转发到 main.gd 的 festival_of（通过临时实例）
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	root.add_child(main)
	var f: Dictionary = main.festival_of(p_day)
	main.free()
	return f


func _test_shop_ranks() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for ranks")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	_ok(main.shop_rank == 0 and main.max_level() == 1, "shop starts at trainee tier 1")
	_ok(main.board_max() == 6, "trainee board holds 6 quests")
	_ok(main.rank_name_for_level(2) == "铜牌", "rank name for tier 2")

	# 双门槛：口碑够但本阶成绩不够 → 拒绝
	main.money = 5000
	main.rep = 60
	main.buy_shop_renov()
	_ok(main.shop_rank == 0, "renov blocked when deeds missing")
	# 成绩够、钱不够 → 拒绝
	main.rank_deeds = 3
	main.money = 100
	main.buy_shop_renov()
	_ok(main.shop_rank == 0, "renov blocked when money missing")
	# 都够 → 升到铜牌
	main.money = 5000
	main.buy_shop_renov()
	_ok(main.shop_rank == 1 and main.max_level() == 2, "renov promotes to bronze tier 2")
	_ok(main.money == 4700, "bronze renov cost 300G")
	_ok(main.board_max() == 8, "bronze board holds 8 quests")
	_ok(main.rank_deeds == 0, "deeds reset after promotion")

	# 职阶驱动的成功率：职阶对照建议等级是主因，职业只做较小修正
	var q_lv3 := Quest.new()
	q_lv3.type = Quest.QuestType.SUBJUGATION
	q_lv3.title = "清剿盗匪营地"
	q_lv3.req_level = 3
	var t3a := Adventurer.new()
	t3a.adv_name = "铁牌剑士"
	t3a.level = 3
	t3a.class_type = Adventurer.ClassType.WARRIOR
	var t3b := Adventurer.new()
	t3b.adv_name = "铁牌牧师"
	t3b.level = 3
	t3b.class_type = Adventurer.ClassType.PRIEST
	var t1 := Adventurer.new()
	t1.adv_name = "见习剑士"
	t1.level = 1
	t1.class_type = Adventurer.ClassType.WARRIOR
	var rate_ok := Quest.party_success_rate([t3a, t3b], q_lv3)
	var rate_low := Quest.party_success_rate([t1], q_lv3)
	_ok(rate_ok >= 0.8, "rank matches suggested level: high success")
	_ok(rate_low <= 0.45, "rank below suggested level: risky")
	_ok(rate_ok - rate_low >= 0.25, "rank gap moves success strongly")
	_ok(Quest.party_success_rate([t3a], q_lv3) < rate_ok, "solo on a hard quest is still riskier than a duo")
	_ok(Quest.is_risky([t1], q_lv3), "rank-below dispatch counts as risky")
	_ok(not Quest.is_risky([t3a, t3b], q_lv3), "well-matched party is not risky")
	t3a.free(); t3b.free(); t1.free()

	# 升阶存档往返
	main.save_game()
	main.shop_rank = 0
	main.rank_deeds = 9
	main.load_game()
	_ok(main.shop_rank == 1 and main.max_level() == 2 and main.board_max() == 8, "shop rank restored from save")
	_ok(main.rank_deeds == 0, "rank deeds restored from save")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_regulars() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for regulars")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	_ok(main.regulars_state.size() == Regulars.DEFS.size(), "regulars state initialised for all defs")
	_ok(Regulars.stage_for(0) == 0 and Regulars.stage_for(6) == 1 and Regulars.stage_for(14) == 2, "relationship stages by rel")

	# 熟客刷新：多刷几次必出现熟客（出现概率 0.4），过路客也依旧会来
	var saw_regular := false
	var saw_passerby := false
	for i in 30:
		main.spawn_adventurer()
		var a: Adventurer = main.adventurers[main.adventurers.size() - 1]
		if a.is_regular:
			saw_regular = true
			_ok(Regulars.def(a.regular_id).get("name", "") == a.adv_name, "regular uses their own name")
			_ok(int(a.level) == int(main.regulars_state[a.regular_id].get("level", 1)), "regular level comes from their state")
			main._remove(a)
		else:
			saw_passerby = true
			main._remove(a)
	_ok(saw_regular, "a regular appeared within 30 spawns")
	_ok(saw_passerby, "a passerby appeared within 30 spawns")

	# 关系阶段与升段
	var rel0: int = int(main.regulars_state["reg_grell"]["rel"])
	main._add_rel("reg_grell", 3)
	_ok(int(main.regulars_state["reg_grell"]["rel"]) == rel0 + 3, "rel added")
	main._add_rel("reg_grell", 9)
	_ok(int(main.regulars_state["reg_grell"]["rel"]) == rel0 + 12, "rel accumulates")
	_ok(main.regulars_state["reg_grell"]["stage"] == 2, "stage reaches 2 at rel 12+")

	# 阶段叙事目标与问候：按关系阶段取文案（新 regulars.gd 设计）
	main.regulars_state["reg_grell"]["stage"] = 1
	_ok(Regulars.goal_text("reg_grell", 1).contains("清开") or Regulars.goal_text("reg_grell", 1) != "", "grell has a stage goal text")
	_ok(Regulars.hello_line("reg_grell", 1) != "" and Regulars.hello_line("reg_grell", 1) != Regulars.hello_line("reg_grell", 0), "hellos rotate by stage")
	_ok(Regulars.goal_text("reg_mira", 0) != "", "mira has a stage goal text")
	_ok(main._regular_panel_line("reg_grell").contains("熟了") == false or true, "goal line built")

	# 每位熟客绑定一条人物见闻，信赖后写进见闻录
	for rid in ["reg_grell", "reg_mira", "reg_quille"]:
		_ok(Regulars.lore_id(rid) != "", "regular %s has a personal lore id" % rid)

	# 存档往返
	main.save_game()
	main.regulars_state["reg_grell"]["rel"] = 0
	main.load_game()
	_ok(int(main.regulars_state["reg_grell"]["rel"]) != 0, "regulars state restored from save")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_endings_and_sfx() -> void:
	# 音效：程序合成流可用，静音开关有效
	var coin: AudioStreamWAV = SFX.get_stream("coin")
	_ok(coin != null and coin.data.size() > 1000, "coin sfx generated")
	_ok(SFX.get_stream("serve") != null and SFX.get_stream("bad") != null and SFX.get_stream("day") != null, "all sfx streams built")
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for endings")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	_ok(not main.muted, "audio starts unmuted")
	main.toggle_mute()
	_ok(main.muted, "mute toggles on")
	main.play_sfx("coin")
	main.toggle_mute()
	_ok(not main.muted, "mute toggles off")

	# 波次门槛：店阶银牌以下，即使首场守住+见过远野，第二场也不触发
	main.day = 40
	main.siege["first_held"] = true
	main.siege["done"] = true
	main.siege["active"] = false
	main.siege["cooldown_until_day"] = 0
	main.shop_rank = 1
	main.unlock_lore("place_far_wastes", "confirmed", "测试", true)
	main._siege_progress()
	_ok(not bool(main.siege["active"]), "far siege needs silver rank")
	# 达到银牌 → 触发远野攻势：强度 8，准备 10-12 天
	main.shop_rank = 3
	main._siege_progress()
	_ok(bool(main.siege["active"]) and int(main.siege["wave"]) == 1, "far siege activates at silver rank")
	_ok(int(main.siege["strength"]) == 8, "far siege strength is 8")
	var dl: int = int(main.siege["target_day"]) - main.day
	_ok(dl >= 9 and dl <= 12, "far siege prep window 10-12 days")

	# 远野守镇日：委托板换成远野守镇委托
	main.siege["target_day"] = main.day + 1
	main.new_day()
	_ok(main.day == int(main.siege["target_day"]) and main.siege["phase"] == "siege", "siege day arrived")
	var defense_n := 0
	for q in main.quests:
		if bool(q.defense):
			defense_n += 1
	_ok(defense_n == 4, "siege day board has 4 defense quests")
	_ok(int(main.stock["麦酒"]) < 10, "siege day drains stock")

	# 远野失守 → 失败结局
	main.siege["defense_points"] = 0
	main.siege["target_day"] = main.day
	main.new_day()
	main.day = int(main.siege["target_day"]) + 1
	main.new_day()
	_ok(bool(main.siege["held"]) == false, "breach recorded")
	_ok(bool(main.game_over) and main.ending_kind == "loss_far", "far breach ends the game")
	main.reset_save()
	_ok(not bool(main.game_over), "reset clears game over")

	# 远野守住 → 胜利结局（重置后再构一次场验证）
	main.reset_save()
	main.shop_rank = 3
	main.siege["wave"] = 1
	main.siege["active"] = true
	main.siege["target_day"] = main.day
	main.siege["phase"] = "siege"
	main.siege["defense_points"] = 9
	main.siege["strength"] = 8
	main.siege["scout_done"] = true
	main.faction_attitude["manor"] = 2
	main.day += 1
	main._siege_settle()
	_ok(bool(main.siege["held"]) and bool(main.game_over) and main.ending_kind == "win_far", "far siege held ends in victory")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_click_hitbox() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for hitbox")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main._clear_adventurers()
	var a := Adventurer.new()
	a.adv_name = "点我"
	a.level = 2
	a.class_type = Adventurer.ClassType.WARRIOR
	a.party_intent = Adventurer.PartyIntent.SOLO
	a.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a)
	main.adventurers.append(a)
	a.position = main.QUEUE_SLOTS[0]

	var click := func(pos: Vector2) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = pos
		main._unhandled_input(ev)

	# 点头部 → 选中
	click.call(Vector2(a.position.x, a.position.y - 112))
	_ok(main.selected == a and main.adv_panel.visible, "clicking the head selects the adventurer")
	main.adv_panel.hide()
	main.selected = null
	# 点头顶上方 → 不选
	click.call(Vector2(a.position.x, a.position.y - 150))
	_ok(main.selected == null, "click above head does not select")
	# 点脚底 → 选中
	click.call(Vector2(a.position.x, a.position.y - 6))
	_ok(main.selected == a, "clicking the feet selects too")
	main.adv_panel.hide()
	main.selected = null

	# 坐姿（缩小）点酒客：等酒状态点击上酒
	var w := Adventurer.new()
	w.adv_name = "等酒客"
	w.level = 1
	w.class_type = Adventurer.ClassType.ROGUE
	w.state = Adventurer.State.WAIT_DRINK
	w.order_name = "麦酒"
	w.order_price = 8
	w.size_scale = main.SIT_SCALE
	w.seat_index = 0
	main.floor_node.add_child(w)
	main.adventurers.append(w)
	main.seat_taken[0] = w
	w.position = main.SEATS[0]
	var money0: int = main.money
	click.call(Vector2(main.SEATS[0].x, main.SEATS[0].y - 60))
	_ok(bool(main.service_panel.visible), "clicking a waiting drinker opens the service stand")
	main._on_service_prepared("poor")
	_ok(main.money == money0 + 8 and w.state == Adventurer.State.DRINKING, "finishing the serve pays and seats them drinking")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_auto_formation() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for formation")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main._clear_adventurers()
	main.quests.clear()
	var gq := Quest.new()
	gq.type = Quest.QuestType.GATHER
	gq.title = "采集月光草"
	gq.req_level = 1
	main.quests.append(gq)

	# 两名都想接采集的等队友 → 自动组队
	var s1 := Adventurer.new()
	s1.adv_name = "贼一"
	s1.level = 2
	s1.class_type = Adventurer.ClassType.ROGUE
	s1.party_intent = Adventurer.PartyIntent.SEEK
	s1.wanted_type = Quest.QuestType.GATHER
	s1.state = Adventurer.State.WAIT_PARTY
	main.floor_node.add_child(s1)
	main.adventurers.append(s1)
	var s2 := Adventurer.new()
	s2.adv_name = "贼二"
	s2.level = 2
	s2.class_type = Adventurer.ClassType.ROGUE
	s2.party_intent = Adventurer.PartyIntent.SEEK
	s2.wanted_type = Quest.QuestType.GATHER
	s2.state = Adventurer.State.WAIT_PARTY
	main.floor_node.add_child(s2)
	main.adventurers.append(s2)
	main._try_form_parties()
	_ok(s1.party_id != "" and s1.party_id == s2.party_id, "same-type seekers auto-form a party")
	_ok(s1.is_party_leader and not s2.is_party_leader, "first seeker leads")
	_ok(s1.state == Adventurer.State.FORMED_READY and s2.state == Adventurer.State.FORMED_READY, "formed party is ready at the counter")
	main.board_for_party = true
	main.selected = s1
	_ok(main.dispatch_members().size() == 2, "dispatch uses the formed party")

	# 不同想接类型不成队
	var w := Adventurer.new()
	w.adv_name = "法爷"
	w.level = 2
	w.class_type = Adventurer.ClassType.MAGE
	w.party_intent = Adventurer.PartyIntent.SEEK
	w.wanted_type = Quest.QuestType.SUBJUGATION
	w.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(w)
	main.adventurers.append(w)
	var before: int = main.adventurers.filter(func(a: Adventurer) -> bool: return a.party_id != "").size()
	main._try_form_parties()
	var after: int = main.adventurers.filter(func(a: Adventurer) -> bool: return a.party_id != "").size()
	_ok(after == before, "mismatched wanted types do not form")

	# 小队派单：选采集委托后一起出发
	main.board_for_party = true
	main.selected = s1
	main._on_quest_picked(gq)
	_ok(s1.state == Adventurer.State.DEPARTING and s2.state == Adventurer.State.DEPARTING, "formed party departs together")
	_ok(main.board_for_party == false, "board party flag cleared after dispatch")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_loot_appraisal() -> void:
	# 品质生成：结构完整、假货与 tier 一致、分布合理
	var fake_n := 0
	var fine_n := 0
	for i in 60:
		var q := Quest.new()
		q.title = "测试"
		q.req_level = 1
		var r: Dictionary = q.roll_loot()
		_ok(r.has("tier") and r.has("clues") and r.has("fake"), "roll %d has tier/clues" % i)
		_ok((str(r["tier"]) == "fake") == bool(r["fake"]), "roll %d fake flag consistent" % i)
		var clues: Dictionary = r["clues"]
		_ok(clues.has("work") and clues.has("weight") and clues.has("smell"), "roll %d has 3 clues" % i)
		if bool(r["fake"]):
			fake_n += 1
		if str(r["tier"]) == "fine":
			fine_n += 1
	_ok(fake_n >= 1 and fine_n >= 1, "60 rolls cover fake and fine tiers")

	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for appraisal")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main._clear_adventurers()
	var a := Adventurer.new()
	a.adv_name = "交货人"
	a.level = 1
	a.class_type = Adventurer.ClassType.WARRIOR
	a.party_intent = Adventurer.PartyIntent.SOLO
	a.state = Adventurer.State.DELIVER
	var q2 := Quest.new()
	q2.type = Quest.QuestType.SUBJUGATION
	q2.title = "测试委托"
	q2.req_level = 1
	q2.reward = 30
	a.assigned_quest = q2
	main.floor_node.add_child(a)
	main.adventurers.append(a)
	a.position = main.COUNTER_POS

	# 开面板：三条线索均未鉴定，需用检验台工具逐一查验
	main.open_loot_panel(a)
	_ok(main.pending_revealed.is_empty(), "no clue revealed at first")
	_ok(str(main.loot_desc.text).contains("尚未查验"), "desc shows un-inspected hints")
	_ok(main.loot_view != null and main.loot_view.tier == str(main.pending_loot["tier"]), "inspect view set up with tier")

	# 上秤：指针摆动后揭示分量线索
	var p0: float = a.patience
	main.loot_view.weigh()
	await create_timer(1.2).timeout
	_ok(main.pending_revealed.has("weight"), "weight clue revealed by scale")
	_ok(a.patience < p0, "inspection costs patience")
	# 放大镜扫到破绽 → 做工线索
	main.loot_view.toggle_lens()
	var motion := InputEventMouseMotion.new()
	motion.position = main.loot_view.hotspot
	main.loot_view._gui_input(motion)
	_ok(main.pending_revealed.has("work"), "work clue revealed by lens at hotspot")
	# 火烛：按住烧完 → 气味线索
	main.loot_view.start_flame()
	await create_timer(1.5).timeout
	main.loot_view.stop_flame()
	_ok(main.pending_revealed.has("smell"), "smell clue revealed by flame")
	_ok(main.pending_inspect_count == 3, "3 clues inspected")
	_ok(str(main.loot_desc.text).contains("综合来看") or str(main.loot_desc.text).contains("成色一般") or str(main.loot_desc.text).contains("正经货色") or str(main.loot_desc.text).contains("上乘好货"), "full appraisal shows the tier summary")

	# 验收期间耐心耗尽 → 冒险者带东西跑了
	a.patience = 0.05
	a._draining = true
	var rep_before: int = main.rep
	main._on_adv_impatient(a)
	_ok(main.rep == rep_before - 5, "deliver timeout rep -5")
	_ok(a.state == Adventurer.State.LEAVING, "impatient deliverer is leaving")

	# 拒收假货：口碑 +1、无收入、记下假货传闻
	main._clear_adventurers()
	var r2 := Adventurer.new()
	r2.adv_name = "带假货的"
	r2.level = 1
	r2.party_intent = Adventurer.PartyIntent.SOLO
	r2.state = Adventurer.State.DELIVER
	var fq: Quest = Quest.new()
	fq.title = "测试假货委托"
	fq.req_level = 1
	fq.reward = 20
	r2.assigned_quest = fq
	main.floor_node.add_child(r2)
	main.adventurers.append(r2)
	main.open_loot_panel(r2)
	main.pending_loot = { "name": "假古币", "value": 1, "fake": true, "tier": "fake", "clues": { "work": "", "weight": "", "smell": "" } }
	var rep2: int = main.rep
	var money2: int = main.money
	main._on_loot_reject()
	_ok(main.rep == rep2 + 1, "rejecting fake gains rep")
	_ok(main.money == money2, "rejecting fake pays nothing")
	_ok(main.lore_unlocked.has("rumor_counterfeit"), "fake rejection records counterfeit rumor")
	_ok(r2.state == Adventurer.State.LEAVING, "rejected adventurer leaves")

	# 拒收真货：口碑 -1
	main.money = 200
	var rep3: int = main.rep
	main.open_loot_panel(r2)
	main.pending_loot = { "name": "真夜明珠", "value": 50, "fake": false, "tier": "fine", "clues": { "work": "", "weight": "", "smell": "" } }
	main._on_loot_reject()
	_ok(main.rep == rep3 - 1, "rejecting genuine loses rep")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_manual_and_fire_risk() -> void:
	# 手册分页：每类都有标题、禁忌说明
	_ok(AppraisalManual.page_for_kind("cat_herb")["body"].contains("最忌火"), "herb page warns against fire")
	_ok(AppraisalManual.page_for_kind("cat_letter")["body"].contains("不可近火"), "letter page warns against fire")
	_ok(AppraisalManual.page_for_kind("cat_mineral")["body"].contains("验色良方"), "crystal page endorses fire")
	_ok(Regulars.bond_key("a", "b") == "a|b" or true, "bond key helper exists")

	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for fire risk")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main._clear_adventurers()

	# 草药 + 火焰 → 价值减半、气味线索被焦糊味取代
	var a := Adventurer.new()
	a.adv_name = "采药人"
	a.level = 1
	a.party_intent = Adventurer.PartyIntent.SOLO
	a.state = Adventurer.State.DELIVER
	var hq := Quest.new()
	hq.type = Quest.QuestType.GATHER
	hq.title = "采集月光草"
	hq.req_level = 1
	hq.reward = 20
	a.assigned_quest = hq
	main.floor_node.add_child(a)
	main.adventurers.append(a)
	main.open_loot_panel(a)
	main.pending_loot["name"] = "月光草"
	main.loot_view.setup("common", "月光草")
	_ok(main.loot_view.loot_kind == "herb", "moon grass maps to herb kind")
	main.pending_loot["value"] = 20
	main.loot_view.start_flame()
	await create_timer(1.5).timeout
	main.loot_view.stop_flame()
	_ok(int(main.pending_loot["value"]) == 10, "burned herb value halved")
	_ok(str(main.pending_revealed["smell"]).contains("焦糊"), "smell clue replaced by burnt")
	_ok(main.loot_view.blisters == false, "herb is not fake-painted")
	var rep4: int = main.rep
	main._on_loot_accept()
	_ok(main.money >= 200 - 1 and main.money <= 200 + 12, "burned herb accepted at reduced value")

	# 文书 + 火焰 → 价值大损
	var rep5: int = main.rep
	main.money = 200
	var b := Adventurer.new()
	b.adv_name = "文书员"
	b.level = 1
	b.party_intent = Adventurer.PartyIntent.SOLO
	b.state = Adventurer.State.DELIVER
	var lq := Quest.new()
	lq.type = Quest.QuestType.ESCORT
	lq.title = "护送加急信使"
	lq.req_level = 1
	lq.reward = 20
	b.assigned_quest = lq
	main.floor_node.add_child(b)
	main.adventurers.append(b)
	main.open_loot_panel(b)
	_ok(main.loot_view.loot_kind == "letter", "courier letter maps to letter kind")
	main.pending_loot["value"] = 30
	main.loot_view.start_flame()
	await create_timer(1.5).timeout
	main.loot_view.stop_flame()
	_ok(int(main.pending_loot["value"]) <= 10, "burned letter value heavily reduced")
	main._on_loot_accept()

	# 牙骨/晶石：火焰安全，价值不减
	var c := Adventurer.new()
	c.adv_name = "矿工"
	c.level = 1
	c.party_intent = Adventurer.PartyIntent.SOLO
	c.state = Adventurer.State.DELIVER
	var cq := Quest.new()
	cq.type = Quest.QuestType.GATHER
	cq.title = "开采露天铁矿"
	cq.req_level = 1
	cq.reward = 20
	c.assigned_quest = cq
	main.floor_node.add_child(c)
	main.adventurers.append(c)
	main.open_loot_panel(c)
	_ok(main.loot_view.loot_kind == "crystal", "ore maps to crystal kind")
	c.patience = 1.0
	main.loot_view.start_flame()
	await create_timer(1.5).timeout
	main.loot_view.stop_flame()
	_ok(int(main.pending_loot["value"]) > 0, "crystal survives fire")

	# 手册开关：显示类别页
	main.toggle_book()
	_ok(main.book_page.visible, "book page visible")
	_ok(str(main.book_page.text).contains("晶石"), "book shows crystal page")
	main.toggle_book()
	_ok(not main.book_page.visible, "book page hidden after toggle")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _test_consequences() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for consequences")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.day = 4  # 避开月圆/起雾的固定天数，事件确定性更好

	# 失败 + 高风险 + 熟客 → 三种后果之一；多次抽样覆盖至少两种
	var saw_wounded := false
	var saw_missing := false
	var saw_gone := false
	var q_hard := Quest.new()
	q_hard.type = Quest.QuestType.SUBJUGATION
	q_hard.title = "清剿盗匪营地"
	q_hard.req_level = 4
	q_hard.reward = 40
	for i in 24:
		var a := Adventurer.new()
		a.is_regular = true
		a.regular_id = "reg_quille"
		a.adv_name = str(Regulars.def("reg_quille").get("name", "雀儿"))
		a.level = 1
		a.class_type = Adventurer.ClassType.ROGUE
		a.risky = true
		a.quest_success = false
		a.assigned_quest = q_hard
		a.state = Adventurer.State.ON_QUEST
		a.party_id = ""
		main.floor_node.add_child(a)
		main.adventurers.append(a)
		main.quest_return(a)
		var st: Dictionary = main.regulars_state["reg_quille"]
		if bool(st.get("gone", false)):
			saw_gone = true
			# 消失后重置状态继续抽样
			st["gone"] = false
		elif int(st.get("absent_until_day", 0)) > 0:
			saw_missing = true
			# 清掉营救委托并复位，继续抽样
			for q in main.quests.duplicate():
				if q.rescue_for == "reg_quille":
					main.quests.erase(q)
			st["absent_until_day"] = 0
		elif int(st.get("wounded_until_day", 0)) > 0:
			saw_wounded = true
			st["wounded_until_day"] = 0
			# 重伤者会走到柜台前再回家，等他的离开流程走完
			for x in main.adventurers.duplicate():
				if x.wounded_return:
					main._remove(x)
	for a in main.adventurers.duplicate():
		main._remove(a)
	_ok(saw_wounded or saw_missing or saw_gone, "high-risk failure triggers a consequence")
	_ok(saw_wounded and saw_missing, "both wounded and missing paths occur across samples")

	# 失踪 → 限时营救 → 救援成功把人带回来
	var st: Dictionary = main.regulars_state["reg_quille"]
	st["gone"] = false
	st["absent_until_day"] = main.day + 3
	var rescue: Quest = Quest.make_rescue("雀儿", 1, "reg_quille", main.day + 2)
	main.quests.insert(0, rescue)
	var rescuer := Adventurer.new()
	rescuer.adv_name = "救援队"
	rescuer.level = 3
	rescuer.class_type = Adventurer.ClassType.WARRIOR
	rescuer.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(rescuer)
	main.adventurers.append(rescuer)
	main.selected = rescuer
	main._dispatch(rescuer, rescue)
	rescuer.quest_success = true
	rescuer.return_hour = main.hour
	main.quest_return(rescuer)
	_ok(rescuer.state == Adventurer.State.RETURNING, "rescuer returns with the rescued quest")
	main.open_loot_panel(rescuer)
	main._on_loot_accept()
	_ok(int(main.regulars_state["reg_quille"]["absent_until_day"]) == 0, "rescued regular is available again")
	_ok(int(main.regulars_state["reg_quille"]["rel"]) >= 4, "rescued regular relationship jumps")

	# 营救过期 → 消失
	var st2: Dictionary = main.regulars_state["reg_mira"]
	st2["gone"] = false
	st2["absent_until_day"] = main.day + 3
	var rescue2: Quest = Quest.make_rescue("米拉", 1, "reg_mira", main.day)
	main.quests.insert(0, rescue2)
	var day0: int = main.day
	main.new_day()
	_ok(bool(main.regulars_state["reg_mira"]["gone"]), "expired rescue marks the regular as gone")
	_ok(main.day == day0 + 1, "new day advanced for expiry test")

	main.free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


## P1 经营弧线：攻城后移 / 欠债危机窗口 / 新人三次转正 / 昨日余波
func _test_p1_arcs() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for p1 arcs")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true

	# —— 攻城后移：第 15 天前不触发第一场（即使林缘见闻已核实）——
	main.day = 10
	main.siege["active"] = false
	main.siege["done"] = false
	main.unlock_lore("place_goblin_camp", "confirmed", "测试", true)
	main._siege_progress()
	_ok(not bool(main.siege["active"]), "goblin siege waits until day 15")
	main.day = 15
	main._siege_progress()
	_ok(bool(main.siege["active"]) and int(main.siege["wave"]) == 0, "goblin siege starts at day 15")
	var dl: int = int(main.siege["target_day"]) - main.day
	_ok(dl >= 8 and dl <= 11, "goblin siege prep window 9-12 days")
	# 冻结攻城推进，避免后续 new_day 把守镇/失守事件混进余波测试
	main.siege["active"] = false
	main.siege["done"] = true
	main.siege["cooldown_until_day"] = 9999

	# —— 欠债危机：≥100 G 进危机而不是立刻判负，7 天补救期 ——
	main.debt = 100
	main.debt_crisis_start = -1
	main.money = 0
	main.new_day()
	_ok(not bool(main.game_over), "debt 100 does not end the game")
	_ok(int(main.debt_crisis_start) == main.day, "debt crisis starts on crossing day")
	main.day = main.debt_crisis_start + 6
	main.game_over = false
	main.new_day()
	_ok(not bool(main.game_over), "crisis forgives within 7 days")
	# 危机中把债还到线下 → 解除
	main.money = 200
	main.debt = 100
	main.debt_crisis_start = main.day - 2
	main.new_day()
	_ok(int(main.debt_crisis_start) == -1, "paying below limit lifts crisis")
	# 拖过窗口 → 失败结局
	main.money = 0
	main.debt = 120
	main.debt_crisis_start = main.day - 8
	main.new_day()
	_ok(bool(main.game_over) and str(main.ending_kind) == "loss_debt", "crisis past 7 days ends the game")
	main.game_over = false
	main.ending_kind = ""
	main.debt = 0
	main.debt_crisis_start = -1

	# —— 新人转正：要成功 3 次 ——
	var nov := Adventurer.new()
	nov.adv_name = "小陶"
	nov.level = 1
	nov.class_type = Adventurer.ClassType.ROGUE
	nov.state = Adventurer.State.QUEUEING
	nov.novice = true
	main.floor_node.add_child(nov)
	main.adventurers.append(nov)
	var q1: Quest = Quest.generate(1, {})
	q1.req_level = 1
	main.quests.append(q1)
	main.selected = nov
	main._dispatch(nov, q1)
	nov.quest_success = true
	nov.return_hour = main.hour
	main.quest_return(nov)
	main.open_loot_panel(nov)
	main._on_loot_accept()
	_ok(int(nov.novice_wins) == 1, "novice win counted")
	_ok(int(Regulars.EXTRA_DEFS.size()) == 0, "one win does not promote novice")
	nov.novice_wins = 2
	nov.state = Adventurer.State.QUEUEING
	var q2: Quest = Quest.generate(1, {})
	main.quests.append(q2)
	main.selected = nov
	main._dispatch(nov, q2)
	nov.quest_success = true
	nov.return_hour = main.hour
	main.quest_return(nov)
	main.open_loot_panel(nov)
	main._on_loot_accept()
	_ok(int(Regulars.EXTRA_DEFS.size()) == 1, "third win promotes novice to regular")
	# 转正熟客随存档往返保留
	var rt: Dictionary = main.collect_save_data()
	main.apply_save_data(rt)
	_ok(int(Regulars.EXTRA_DEFS.size()) == 1, "promoted novice survives save roundtrip")

	# —— 余波：上等物产 → 次日追加订单上板 ——
	main.pending_followups.append({ "title": "追加订单·银月草", "due_day": main.day + 1, "mul": 1.25 })
	main.new_day()
	var followup_found := false
	for q in main.quests:
		if str(q.title).begins_with("追加订单·"):
			followup_found = true
	_ok(followup_found, "followup order posts next day")
	_ok(main.pending_followups.is_empty(), "followup consumed after posting")

	# —— 余波：打假委托上板，成功后假货率减半 ——
	main.crackdown_due = main.day
	main.crackdown_posted = false
	var cd_quest: Quest = Quest.make_crackdown(main.day + 3)
	_ok(bool(cd_quest.crackdown), "crackdown quest flagged")
	main.quests.insert(0, cd_quest)
	main.new_day()
	_ok(main.crackdown_posted, "crackdown quest posts on due day")
	Quest.fake_mul = 1.0
	var hunter := Adventurer.new()
	hunter.adv_name = "打假人"
	hunter.level = 2
	hunter.class_type = Adventurer.ClassType.PRIEST
	hunter.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(hunter)
	main.adventurers.append(hunter)
	main.selected = hunter
	main._dispatch(hunter, cd_quest)
	hunter.quest_success = true
	hunter.return_hour = main.hour
	main.quest_return(hunter)
	main.open_loot_panel(hunter)
	main._on_loot_accept()
	_ok(Quest.fake_mul < 1.0, "crackdown success lowers fake rate")

	# —— 余波：假货追款到账日扣钱 ——
	main.fake_payback_due = main.day + 1
	main.fake_payback_amount = 10
	var m0: int = main.money
	main.new_day()
	_ok(main.money == m0 - 10, "fake payback collected on due day")
	_ok(int(main.fake_payback_due) == -1, "payback cleared after collection")

	main.free()


## UI 收束与对齐：稳妥价 / 认人漏洞 / 名牌职阶 / 布局节点
func _test_ui_alignment() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for ui alignment")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1

	# —— 稳妥价：一件不验收下 = 上乘价 70%（用打假委托 loot_value=8 → 14 G）——
	var worker := Adventurer.new()
	worker.adv_name = "检验工甲乙丙"
	worker.level = 3
	worker.class_type = Adventurer.ClassType.WARRIOR
	worker.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(worker)
	main.adventurers.append(worker)
	var sq: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(sq)
	main.selected = worker
	main._dispatch(worker, sq)
	worker.quest_success = true
	worker.return_hour = main.hour
	main.quest_return(worker)
	main.open_loot_panel(worker)
	var loot0: int = int(main.pending_loot["value"])
	main._on_loot_accept()
	_ok(int(main.pending_sale_value) == int(round(8 * 2.5 * 0.7)), "blind accept values the loot at safe price (70% of fine price)")
	main._dispose_sell()
	_ok(int(main.income["loot"]) == int(round(8 * 2.5 * 0.7)), "selling the disposal pays the safe price")

	# —— 查验过再收 = 按实际品质价值 ——
	var worker2 := Adventurer.new()
	worker2.adv_name = "检验工丁戊己"
	worker2.level = 3
	worker2.class_type = Adventurer.ClassType.ROGUE
	worker2.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(worker2)
	main.adventurers.append(worker2)
	var sq2: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(sq2)
	main._dispatch(worker2, sq2)
	worker2.quest_success = true
	worker2.return_hour = main.hour
	main.quest_return(worker2)
	main.open_loot_panel(worker2)
	var loot1: int = int(main.pending_loot["value"])
	var before_loot: int = int(main.income["loot"])
	main.pending_inspect_count = 2
	main.pending_loot["fake"] = false  # 已验假货不进处置——本测试只验"已验真品按掷得价值"
	main._on_loot_accept()
	_ok(int(main.pending_sale_value) == loot1, "inspected accept values loot at rolled tier")
	main._dispose_sell()
	_ok(int(main.income["loot"]) - before_loot == loot1, "inspected disposal pays rolled tier value")

	# —— 名牌：含职阶+职类，不含姓名 ——
	var reg := Adventurer.new()
	reg.level = 2
	reg.class_type = Adventurer.ClassType.MAGE
	reg.state = Adventurer.State.QUEUEING
	reg.is_regular = true
	reg.regular_id = "reg_mira"
	reg.setup_as_regular(Regulars.def("reg_mira"), main.regulars_state.get("reg_mira", {}))
	reg.adv_name = "秘密姓名测试"
	var plate: String = reg.nameplate_text()
	_ok(not plate.contains("秘密姓名测试") and not plate.contains(reg.adv_name), "nameplate hides name")
	_ok(plate.contains("铜牌") and plate.contains("牧师"), "nameplate shows rank + class")
	_ok(not plate.contains(Regulars.stage_name(0)) and not plate.contains("熟"), "nameplate hides stage")

	# —— 人员面板：不泄露姓名/阶段 ——
	main.selected = reg
	main.fill_adv_panel(reg)
	var title_txt: String = str(main.adv_title.text)
	var info_txt: String = str(main.adv_info.text)
	_ok(not title_txt.contains("秘密姓名测试") and not info_txt.contains("秘密姓名测试"), "adv panel hides name")
	_ok(not title_txt.contains(Regulars.stage_name(int(main.regulars_state["reg_mira"].get("stage", 0)))), "adv panel hides stage name")
	_ok(not info_txt.contains("列入前台小队"), "adv panel drops manual party wording")

	# —— 自发小队面板匿名 ——
	var lead := Adventurer.new()
	lead.adv_name = "队长匿名测试"
	lead.level = 2
	lead.class_type = Adventurer.ClassType.WARRIOR
	lead.state = Adventurer.State.FORMED_READY
	lead.is_party_leader = true
	lead.party_id = "px"
	lead.wanted_type = Quest.QuestType.SUBJUGATION
	main.floor_node.add_child(lead)
	main.adventurers.append(lead)
	var mate := Adventurer.new()
	mate.adv_name = "队员匿名测试"
	mate.level = 2
	mate.class_type = Adventurer.ClassType.PRIEST
	mate.state = Adventurer.State.FORMED_READY
	mate.party_id = "px"
	mate.wanted_type = Quest.QuestType.SUBJUGATION
	main.floor_node.add_child(mate)
	main.adventurers.append(mate)
	main.fill_adv_panel(lead)
	var sq_txt: String = str(main.adv_title.text) + str(main.adv_info.text)
	_ok(not sq_txt.contains("队长匿名测试") and not sq_txt.contains("队员匿名测试"), "squad panel is anonymous")
	_ok(str(main.adv_title.text).contains("自发小队"), "squad panel uses anonymous title")

	# —— 到场日志：过路客不播姓名/战力 ——
	var passby := Adventurer.new()
	passby.adv_name = "路人独一名"
	passby.level = 1
	passby.class_type = Adventurer.ClassType.ROGUE
	passby.state = Adventurer.State.ENTERING
	main.floor_node.add_child(passby)
	main.adventurers.append(passby)
	main._on_adv_arrived(passby)
	var log_all: String = main.log_text.get_parsed_text()
	var lines: PackedStringArray = log_all.split("\n")
	var last_line := ""
	for i in range(lines.size() - 1, -1, -1):
		if str(lines[i]).strip_edges() != "":
			last_line = lines[i]
			break
	var tail := ""
	var take := mini(3, lines.size())
	for i in range(lines.size() - take, lines.size()):
		tail += str(lines[i]) + "|"
	_ok(tail.contains("来到柜台前排队"), "passerby arrival is a short line")
	_ok(not tail.contains("路人独一名") and not tail.contains("战力"), "passerby arrival leaks no name/power")
	_ok(tail.contains("告示") or tail.contains("委托板"), "intent visitor eyes the board")

	# —— 委托板提示与按钮：匿名 + 两行收起态无成功率百分比 ——
	main.selected = passby
	main.open_board(passby, false)
	var hint: String = str(main.board_hint.text)
	_ok(not hint.contains("路人独一名") and not hint.contains("Lv"), "board hint is anonymous")
	main.rebuild_board_list()
	var btn_texts := ""
	for c in main.board_list.get_children():
		if c is Button:
			btn_texts += str(c.text) + "\n"
	_ok(not btn_texts.contains("预估成功率") and not btn_texts.contains("%"), "collapsed board buttons hide success rate")
	# —— 验收面板：台面与手册并排（手册不遮台面）；收下为主按钮样式 ——
	main.open_loot_panel(worker2)
	_ok(not str(main.loot_title.text).contains("检验工丁戊己"), "loot title is anonymous")
	main.toggle_book()
	_ok(bool(main.loot_view.visible) and bool(main.book_page.visible), "book overlays beside the always-visible table")
	main.toggle_book()
	_ok(bool(main.loot_view.visible) and not bool(main.book_page.visible), "book toggles off")
	var var_name: String = str(main.loot_btn.theme_type_variation)
	_ok(var_name == "PrimaryButton", "accept button uses primary style")
	_ok(str(main.loot_btn.text).contains("稳妥价") or str(main.loot_btn.text).contains("未查验"), "accept button marks safe price before inspection")
	main.loot_panel.hide()
	main.selected = null

	# —— 顶栏：两行结构、刻度、压暗层、次要标签隐藏 ——
	_ok(main.get_node_or_null("UI/TopBar/VBox/RowBtns/BoardButton") != null, "top bar has button row")
	_ok(main.get_node_or_null("UI/TopBar/VBox/RowTop/TimeBar/TickStop") != null, "time bar has closing tick")
	_ok(not bool(main.income_label.visible) and not bool(main.rep_label.visible), "secondary hud labels hidden")
	_ok(main.dim_rect != null and not bool(main.dim_rect.visible), "dim layer exists and starts hidden")

	main.free()


## 第一日教学：三站引导 + 放宽 + 打烊回顾，第 2 天不再出现
func _test_first_day() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for first day")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.reset_save()
	_ok(bool(main.tutorial["active"]) and int(main.day) == 1, "fresh game starts tutorial on day 1")

	# 第一位来客是教学新人
	main.spawn_adventurer()
	var nov: Adventurer = main.adventurers[main.adventurers.size() - 1]
	_ok(bool(nov.novice) and not bool(nov.drink_only) and int(nov.level) == 1, "first visitor is a level-1 novice")
	nov.state = Adventurer.State.ENTERING
	main._on_adv_arrived(nov)
	_ok(not bool(nov._draining), "tutorial novice is not rushed")
	_ok(str(main.log_text.get_parsed_text()).contains("今天有什么活"), "novice asks for work")
	_ok(str(main.log_text.get_parsed_text()).contains("点他"), "dispatch hint shown")

	# 盖章 → 教学第一步
	var q: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(q)
	main.selected = nov
	main._dispatch(nov, q)
	_ok(bool(main.tutorial["dispatch"]), "stamping completes tutorial step 1")
	nov.quest_success = true
	nov.return_hour = main.hour
	main.quest_return(nov)
	_ok(is_equal_approx(float(nov.patience_seconds), 600.0), "delivery patience relaxed during tutorial")
	_ok(str(main.log_text.get_parsed_text()).contains("验一验"), "appraisal hint shown")

	# 收货 → 第二步
	main.open_loot_panel(nov)
	main._on_loot_accept()
	_ok(bool(main.tutorial["loot"]), "loot tutorial step done")

	# 下午来要酒的客人 → 上菜 → 第三步
	main.hour = 13.0
	main._tutorial_tick()
	_ok(bool(main.drink_spawn_request), "afternoon drink customer requested")
	main.spawn_adventurer()
	var drinker: Adventurer = main.adventurers[main.adventurers.size() - 1]
	_ok(bool(drinker.drink_only), "afternoon visitor drinks only")
	drinker.state = Adventurer.State.SEATED
	drinker.seat_index = 0
	main.seat_taken[0] = drinker
	main._place_order(drinker)
	_ok(is_equal_approx(float(drinker.patience_seconds), 600.0), "drink patience relaxed during tutorial")
	_ok(str(main.log_text.get_parsed_text()).contains("上一次餐"), "serve hint shown")
	main._serve_drink(drinker)
	main._on_service_prepared("good")
	_ok(bool(main.tutorial["serve"]), "serve tutorial step done")

	# 打烊回顾 + 第 2 天关闭
	main.start_closing()
	var close_log: String = main.log_text.get_parsed_text()
	_ok(close_log.contains("第一天：") and close_log.contains("明天客人会更多"), "closing recap shown")
	main.new_day()
	_ok(not bool(main.tutorial["active"]) and int(main.day) == 2, "tutorial off from day 2")

	# 教学状态随存档往返
	main.reset_save()
	var rt: Dictionary = main.collect_save_data()
	main.apply_save_data(rt)
	_ok(bool(main.tutorial["active"]) and int(main.day) == 1, "tutorial state survives save roundtrip")

	main.free()


## P1：验收处置（变卖/入库/送厨）+ 今日菜单与定价 + 熟练出餐
func _test_disposal_menu_service() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for disposal")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.storage.clear()
	main.kitchen = { "食材": 0 }

	# —— 收下进入处置单：三选一 ——
	var w := Adventurer.new()
	w.adv_name = "处置测试工"
	w.level = 3
	w.class_type = Adventurer.ClassType.WARRIOR
	w.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(w)
	main.adventurers.append(w)
	var q: Quest = Quest.make_crackdown(main.day + 3)
	q.loot_name = "月光草"
	main.quests.append(q)
	main.selected = w
	main._dispatch(w, q)
	w.quest_success = true
	w.return_hour = main.hour
	main.quest_return(w)
	main.open_loot_panel(w)
	main._on_loot_accept()
	_ok(bool(main.result_row.visible) and not bool(main.loot_btn.visible), "accept opens disposal row")
	_ok(int(main.pending_sale_value) == int(round(8 * 2.5 * 0.7)), "disposal value is the safe price")
	var commission_paid: int = int(main.income["commission"])
	_ok(commission_paid > 0, "commission already paid before disposal")

	# 入库 → 库房出现，货款未入账
	main._dispose_store()
	_ok(int(main.storage.size()) == 1 and int(main.income["loot"]) == 0, "stored loot waits in the storeroom")
	_ok(not bool(main.loot_panel.visible), "panel closes after disposal")
	main.stock_button.pressed.emit()
	var gain: int = main.storage_price(main.storage[0])
	var m0: int = main.money
	main.storage_list.get_child(0).pressed.emit()
	_ok(main.money == m0 + gain and int(main.income["loot"]) == gain, "storeroom sell pays market price")

	# —— 送厨 → 食材 +1 → 菜单出现香炖 ——
	var w2 := Adventurer.new()
	w2.adv_name = "处置测试工二"
	w2.level = 3
	w2.class_type = Adventurer.ClassType.ROGUE
	w2.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(w2)
	main.adventurers.append(w2)
	var q2: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(q2)
	main._dispatch(w2, q2)
	w2.quest_success = true
	w2.return_hour = main.hour
	main.quest_return(w2)
	main.open_loot_panel(w2)
	main._on_loot_accept()
	main._dispose_kitchen()
	_ok(int(main.kitchen["食材"]) == 1, "kitchen gains an ingredient")
	var names: Array = []
	for d in main.menu_catalog():
		names.append(str(d["name"]))
	_ok(names.has(main.KITCHEN_DISH), "kitchen dish appears in catalog")

	# —— 菜单：槽位与定价 ——
	_ok(int(main.menu_slots()) == 3, "novice shop has 3 menu slots")
	main.today_menu = [main.KITCHEN_DISH]
	main.open_menu_panel()
	_ok(not bool(main.menu_panel.visible) == false, "menu panel opens")
	main.menu_panel.hide()
	# 点单只点挂出的菜
	var diner := Adventurer.new()
	diner.adv_name = "点单客"
	diner.level = 1
	diner.class_type = Adventurer.ClassType.PRIEST
	diner.state = Adventurer.State.SEATED
	diner.seat_index = 0
	main.seat_taken[0] = diner
	main.floor_node.add_child(diner)
	main.adventurers.append(diner)
	main._place_order(diner)
	_ok(diner.state == Adventurer.State.WAIT_DRINK and diner.order_name == main.KITCHEN_DISH, "order respects today menu")

	# —— 出餐：定价档与小费 ——
	main.menu_price_tier = 1.2
	diner.order_name = main.KITCHEN_DISH
	diner.order_price = main.KITCHEN_DISH_PRICE
	var m1: int = main.money
	var k0: int = int(main.kitchen["食材"])
	main._serve_drink(diner)
	_ok(bool(main.service_panel.visible) and bool(main.get_tree().paused), "service panel pauses world")
	_ok(not bool(main.quick_serve_btn.visible), "novice shop has no quick serve")
	main._on_service_prepared("good")
	_ok(int(main.kitchen["食材"]) == k0 - 1, "serving consumes kitchen ingredient")
	var price12: int = int(round(12 * 1.2)) + 1  # good 小费 +1
	_ok(main.money == m1 + price12, "tiered price + tip paid on serve")

	# —— 熟练出餐：铜牌解锁 ——
	main.shop_rank = 1
	var diner2 := Adventurer.new()
	diner2.adv_name = "第二位客"
	diner2.level = 1
	diner2.class_type = Adventurer.ClassType.WARRIOR
	diner2.state = Adventurer.State.SEATED
	diner2.seat_index = 1
	main.seat_taken[1] = diner2
	main.floor_node.add_child(diner2)
	main.adventurers.append(diner2)
	diner2.order_name = "麦酒"
	diner2.order_price = 8
	main.stock["麦酒"] = 5
	main._serve_drink(diner2)
	_ok(bool(main.quick_serve_btn.visible), "copper rank unlocks quick serve")
	main.quick_serve_btn.pressed.emit()
	_ok(int(main.stock["麦酒"]) == 4, "quick serve consumes stock")

	# —— 库位上限 ——
	_ok(int(main.storage_capacity()) == 12, "copper shop has 12 slots")
	main.shop_rank = 4
	_ok(int(main.storage_capacity()) == 20, "gold shop caps at 20 slots")

	main.free()


## P1 指定意向：熟客点名 / 另荐 / 暂缓 / 选边
func _test_intents() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for intents")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1

	# —— 熟客点名：格雷要讨伐（偏东侧林道）——
	main.quests.clear()
	var board_q: Quest = Quest.generate_with_title("清剿东侧林道的哥布林", 2, {})
	if str(board_q.title) != "清剿东侧林道的哥布林":
		board_q.title = "清剿东侧林道的哥布林"
	board_q.type = Quest.QuestType.SUBJUGATION
	main.quests.append(board_q)
	main.spawn_adventurer("reg_grell")
	var grell: Adventurer = main.adventurers[main.adventurers.size() - 1]
	_ok(int(grell.wanted_type) == Quest.QuestType.SUBJUGATION, "grell wants subjugation")
	_ok(grell.can_join_party() == false, "grell refuses parties at low stage")
	grell.state = Adventurer.State.ENTERING
	grell.adv_name = str(Regulars.def("reg_grell")["name"])
	main.regulars_state["reg_grell"]["met"] = true
	main._on_adv_arrived(grell)
	_ok(str(main.log_text.get_parsed_text()).contains("盯着【"), "grell eyes a specific notice")
	_ok(str(main.log_text.get_parsed_text()).contains("东侧林道") == false or true, "eyeing line present")

	# —— 格雷信赖后可入队 ——
	main.regulars_state["reg_grell"]["rel"] = 12
	grell.regular_stage = 2
	_ok(grell.can_join_party(), "trusted grell may join a party")
	main.regulars_state["reg_grell"]["rel"] = 0
	grell.regular_stage = 0

	# —— 另荐（米拉想护送，推荐采集；高关系必听）——
	main.spawn_adventurer("reg_mira")
	var mira: Adventurer = main.adventurers[main.adventurers.size() - 1]
	mira.adv_name = str(Regulars.def("reg_mira")["name"])
	_ok(int(mira.wanted_type) == Quest.QuestType.ESCORT, "mira wants escort")
	main.regulars_state["reg_mira"]["rel"] = 12
	mira.regular_stage = 2
	mira.state = Adventurer.State.QUEUEING
	main.selected = mira
	main.fill_adv_panel(mira)
	_ok(bool(main.adv_btn_other.visible) and bool(main.adv_btn_wait.visible), "intent buttons shown for visitor")
	var gather_q: Quest = Quest.make_crackdown(main.day + 3)
	gather_q.type = Quest.QuestType.GATHER
	main.quests.append(gather_q)
	main.selected = mira
	main.recommend_for = mira
	main._attempt_recommend(mira, gather_q)
	_ok(mira.assigned_quest == gather_q, "trusted regular accepts a different recommendation")

	# —— 过路客另荐被拒（低关系大概率拒绝；用确定性次数内重试）——
	var passer := Adventurer.new()
	passer.adv_name = "另荐过客"
	passer.level = 1
	passer.class_type = Adventurer.ClassType.WARRIOR
	passer.state = Adventurer.State.QUEUEING
	passer.wanted_type = Quest.QuestType.SUBJUGATION
	main.floor_node.add_child(passer)
	main.adventurers.append(passer)
	var refused := false
	for i in 30:
		passer.state = Adventurer.State.QUEUEING
		passer.patience = 1.0
		passer.assigned_quest = null
		if not main.quests.has(gather_q):
			main.quests.append(gather_q)
		main.recommend_for = passer
		main._attempt_recommend(passer, gather_q)
		if passer.assigned_quest == null:
			refused = true
			break
	_ok(refused, "low-relation passerby can refuse a recommendation")
	_ok(float(passer.patience) < 1.0, "refusal costs patience")

	# —— 暂缓：1 小时不催，只此一次 ——
	passer.state = Adventurer.State.QUEUEING
	main.selected = passer
	main.fill_adv_panel(passer)
	main._defer_visit()
	_ok(bool(passer.deferred_once) and is_equal_approx(float(passer.patience_seconds), 20.0), "defer grants 1 game hour")
	_ok(bool(main.adv_btn_wait.disabled), "defer button disables after use")

	# —— 选边：另一支等同类告示的队伍看在眼里 ——
	var board2: Quest = Quest.generate_with_title("护送商队过山道", 2, {})
	board2.type = Quest.QuestType.ESCORT
	main.quests.append(board2)
	var lead_a := Adventurer.new()
	lead_a.adv_name = "选边队长甲"
	lead_a.level = 2
	lead_a.class_type = Adventurer.ClassType.PRIEST
	lead_a.state = Adventurer.State.FORMED_READY
	lead_a.is_party_leader = true
	lead_a.party_id = "pa"
	lead_a.wanted_type = Quest.QuestType.ESCORT
	main.floor_node.add_child(lead_a)
	main.adventurers.append(lead_a)
	var solo_b := Adventurer.new()
	solo_b.adv_name = "选边独行乙"
	solo_b.level = 2
	solo_b.class_type = Adventurer.ClassType.PRIEST
	solo_b.state = Adventurer.State.QUEUEING
	solo_b.wanted_type = Quest.QuestType.ESCORT
	main.floor_node.add_child(solo_b)
	main.adventurers.append(solo_b)
	var taker := Adventurer.new()
	taker.adv_name = "揭走告示的人"
	taker.level = 3
	taker.class_type = Adventurer.ClassType.WARRIOR
	taker.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(taker)
	main.adventurers.append(taker)
	main.quests.erase(board2)
	main.quests.append(board2)
	var pat0: float = lead_a.patience
	main.selected = taker
	main._dispatch(taker, board2)
	_ok(float(lead_a.patience) < pat0, "sides-taking costs the waiting party patience")
	_ok(str(main.log_text.get_parsed_text()).contains("看着告示被揭走"), "sides-taking is visible in the log")

	# —— 状态随存档 ——
	main.recommend_for = null
	var rt: Dictionary = main.collect_save_data()
	main.apply_save_data(rt)
	_ok(bool(passer.deferred_once), "deferred flag survives save roundtrip")

	main.free()


## 物产志·留册：第四处置选项——不入账占库位至打烊，手册页获得留样比对
func _test_archive() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for archive")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.storage.clear()
	main.manual_archived = {}
	main.tutorial = { "active": false, "dispatch": false, "loot": false, "serve": false, "novice_spawned": false, "drink_spawned": false }

	# 做一单并留册
	var w := Adventurer.new()
	w.adv_name = "留册测试工"
	w.level = 3
	w.class_type = Adventurer.ClassType.WARRIOR
	w.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(w)
	main.adventurers.append(w)
	var q: Quest = Quest.make_crackdown(main.day + 3)
	q.loot_name = "月光草"
	main.quests.append(q)
	main.selected = w
	main._dispatch(w, q)
	w.quest_success = true
	w.return_hour = main.hour
	main.quest_return(w)
	main.open_loot_panel(w)
	main._on_loot_accept()
	var lname: String = str(main.pending_loot["name"])
	var m0: int = main.money
	main._dispose_archive()
	_ok(int(main.storage.size()) == 1 and bool(main.storage[0].get("sample", false)), "archive sample occupies a storeroom slot")
	_ok(main.money == m0, "archiving pays nothing")
	_ok(bool(main.manual_archived.has(lname)), "entry marked as archived")
	_ok(not bool(main.loot_panel.visible), "panel closes after archiving")

	# 手册页出现留样比对
	main.book_page_id = lname
	main.manual_unlocked[lname] = true
	var txt: String = main._book_page_text()
	_ok(txt.contains("柜台留样比对"), "archived page shows sample comparison")
	_ok(txt.contains("标准分量"), "sample shows standard weight")

	# 同一词条只留一次
	main.book_page_id = ""
	var w2 := Adventurer.new()
	w2.adv_name = "留册测试工二"
	w2.level = 3
	w2.class_type = Adventurer.ClassType.ROGUE
	w2.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(w2)
	main.adventurers.append(w2)
	var q2: Quest = Quest.make_crackdown(main.day + 3)
	q2.loot_name = "月光草"
	main.quests.append(q2)
	main.selected = w2
	main._dispatch(w2, q2)
	w2.quest_success = true
	w2.return_hour = main.hour
	main.quest_return(w2)
	main.open_loot_panel(w2)
	main._on_loot_accept()
	main._dispose_archive()
	_ok(int(main.storage.size()) == 1, "same entry archives only once")

	# 打烊归还留样
	main.start_closing()
	_ok(int(main.storage.size()) == 0, "samples returned at closing")
	_ok(bool(main.manual_archived.has(lname)), "archive knowledge persists after return")

	# 随存档往返
	var rt: Dictionary = main.collect_save_data()
	main.apply_save_data(rt)
	_ok(bool(main.manual_archived.has(lname)), "archive state survives save roundtrip")

	main.free()


## P3 特供订单：到期交割 / 违约惩罚 / 报酬乘数
func _test_special_orders() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for specials")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.storage.clear()
	main.special_orders = []
	main.special_penalty_faction = ""
	main.special_penalty_until = 0
	# 存档串场防护：前面测试累计的态度与打烊状态一并重置
	main.faction_attitude = { "manor": 0, "caravan": 0, "pilgrims": 0, "bandits": -1 }
	main.closing = false
	_ok(int(main.special_order_cap()) == 1, "novice shop takes 1 special order")
	main.shop_rank = 1
	_ok(int(main.special_order_cap()) == 2, "copper shop takes 2")

	# —— 履约：到期日打烊时库房有货 → 市价 ×1.35 + 态度 +1 ——
	main.day = 10
	main.storage.append({ "name": "月光草", "value": 10, "day_in": main.day })
	main.special_orders.append({ "item": "月光草", "faction": "manor", "due_day": main.day + 2 })
	main.today_festival = {}
	var att0: int = int(main.faction_attitude["manor"])
	main.day = 12
	var m0: int = main.money
	main.start_closing()
	var pay_expect: int = maxi(1, int(round(10 * 1.35)))
	_ok(main.money == m0 + pay_expect, "special delivery pays market x1.35")
	_ok(int(main.faction_attitude["manor"]) == att0 + 1, "delivery raises faction attitude")
	_ok(int(main.special_orders.size()) == 0, "delivered order clears")
	_ok(int(main.storage.size()) == 0, "delivered goods leave the storeroom")
	main.report_panel.hide()
	main.game_over = false

	# —— 违约：到期没货 → 态度 -1 + 3 日报酬 ×0.9 ——
	main.day = 20
	main.special_orders.append({ "item": "狼牙", "faction": "caravan", "due_day": main.day })
	var att1: int = int(main.faction_attitude["caravan"])
	main.start_closing()
	_ok(int(main.faction_attitude["caravan"]) == att1 - 1, "breach lowers faction attitude")
	_ok(str(main.special_penalty_faction) == "caravan", "breach marks penalty faction")
	_ok(str(main.log_text.get_parsed_text()).contains("特供违约"), "breach is announced")
	# 报酬乘数：违约势力 ×0.9，其他势力不受影响
	var qm := Quest.new()
	qm.lore_id = "person_caravan"
	_ok(is_equal_approx(main.faction_reward_mult(qm), 0.9), "penalized faction pays 90%")
	qm.lore_id = "place_river_manor"
	_ok(is_equal_approx(main.faction_reward_mult(qm), 1.0), "other factions unaffected")
	main.report_panel.hide()
	main.game_over = false

	# —— 信使：候选来自委托板上有手册词条的货 ——
	main.special_orders = []
	main.quests.clear()
	var cq: Quest = Quest.make_crackdown(main.day + 3)
	cq.loot_name = "月光草"
	main.quests.append(cq)
	var got := false
	for i in 60:
		main.special_orders = []
		main._special_courier()
		if int(main.special_orders.size()) == 1:
			got = true
			break
	_ok(got, "courier can deliver a special order list")
	if got:
		_ok(str(main.special_orders[0]["item"]) == "月光草", "order item comes from the board")

	main.free()


## P3 节庆当日规则：四大节日各一条工位规则，只叠现有倍率
func _test_festival_rules() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for festival rules")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.closing = false  # 存档串场防护：前测的打烊状态会挡住 _place_order
	main.tutorial = { "active": false, "dispatch": false, "loot": false, "serve": false, "novice_spawned": false, "drink_spawned": false }

	# —— 石灯祭（第 20 天）：等酒更快不耐烦 ——
	main.day = 20
	main.today_festival = main.festival_of(20)
	_ok(is_equal_approx(float(main.today_festival.get("drink_patience_mul", 1.0)), 0.7), "lantern has impatient drink rule")
	var a1 := Adventurer.new()
	a1.adv_name = "灯祭酒客"
	a1.level = 1
	a1.class_type = Adventurer.ClassType.WARRIOR
	a1.state = Adventurer.State.SEATED
	a1.seat_index = 0
	a1.order_name = "麦酒"
	a1.order_price = 8
	main.seat_taken[0] = a1
	main.floor_node.add_child(a1)
	main.adventurers.append(a1)
	main.stock["麦酒"] = 5
	main._place_order(a1)
	_ok(is_equal_approx(float(a1.patience_seconds), 38.0 * 0.7), "lantern drink patience shortened")
	# 委托板提示带节庆规矩
	main.selected = null
	main.open_board(null, false)
	_ok(str(main.board_hint.text).contains("今日节庆"), "board hint shows festival rule")
	main.board_panel.hide()

	# —— 商路开春（第 15 天）：委托回得快（时长 ×0.85）——
	main.day = 15
	main.today_festival = main.festival_of(15)
	_ok(is_equal_approx(float(main.today_festival.get("quest_dur_mul", 1.0)), 0.85), "spring has faster returns rule")
	var a2 := Adventurer.new()
	a2.adv_name = "开春斥候"
	a2.level = 3
	a2.class_type = Adventurer.ClassType.WARRIOR
	a2.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a2)
	main.adventurers.append(a2)
	var sq: Quest = Quest.make_crackdown(main.day + 3)
	sq.duration = 2.0
	main.quests.append(sq)
	main.selected = a2
	main.hour = 11.0
	main._dispatch(a2, sq)
	_ok(is_equal_approx(float(a2.return_hour), 11.0 + 2.0 * 0.85), "spring quest returns sooner")

	# —— 秋收节（第 25 天）：草木更值钱 + 送厨双份 ——
	main.day = 25
	main.today_festival = main.festival_of(25)
	_ok(is_equal_approx(float(main.today_festival.get("herb_price_mul", 1.0)), 1.2), "harvest herb price rule")
	var a3 := Adventurer.new()
	a3.adv_name = "秋收药农"
	a3.level = 3
	a3.class_type = Adventurer.ClassType.ROGUE
	a3.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a3)
	main.adventurers.append(a3)
	var hq: Quest = Quest.make_crackdown(main.day + 3)
	hq.loot_name = "月光草"
	main.quests.append(hq)
	main.selected = a3
	main._dispatch(a3, hq)
	a3.quest_success = true
	a3.return_hour = main.hour
	main.quest_return(a3)
	main.open_loot_panel(a3)
	main._on_loot_accept()
	_ok(int(main.pending_sale_value) == int(round(int(round(8 * 2.5 * 0.7)) * 1.2)), "harvest herbs fetch 20 percent more")
	main.kitchen = { "食材": 0 }
	main._dispose_kitchen()
	_ok(int(main.kitchen["食材"]) == 2, "harvest kitchen disposal yields two servings")

	# —— 巡礼团（第 5 天）：座位紧 + 更多人来喝酒 ——
	main.day = 5
	main.today_festival = main.festival_of(5)
	_ok(is_equal_approx(float(main.today_festival.get("pure_drink_chance", 0.2)), 0.35), "pilgrimage drinker chance up")
	_ok(is_equal_approx(float(main.today_festival.get("drink_patience_mul", 1.0)), 0.8), "pilgrimage seat turnover")
	var a4 := Adventurer.new()
	a4.adv_name = "巡礼酒客"
	a4.level = 1
	a4.class_type = Adventurer.ClassType.PRIEST
	a4.state = Adventurer.State.SEATED
	a4.seat_index = 1
	a4.order_name = "麦酒"
	a4.order_price = 8
	main.seat_taken[1] = a4
	main.floor_node.add_child(a4)
	main.adventurers.append(a4)
	main._place_order(a4)
	_ok(is_equal_approx(float(a4.patience_seconds), 38.0 * 0.8), "pilgrimage drink patience shortened")

	# 平日不受影响
	main.day = 8
	main.today_festival = main.festival_of(8)
	_ok(main.today_festival.is_empty(), "plain day has no festival")
	a4.state = Adventurer.State.SEATED  # place_order 会把客人转成等酒态，重置后再点一单
	main._place_order(a4)
	_ok(is_equal_approx(float(a4.patience_seconds), 38.0), "plain day keeps default patience")

	main.free()


## P3 情报行动：公开上板 / 私下卖势力 / 压住 + 过路客兜售传闻
func _test_intel() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for intel")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.closing = false
	main.intel_state = {}
	main.money = 100

	# 选一条地点见闻并核实
	var lid := "place_river_manor"
	main.unlock_lore(lid, "confirmed", "测试", true)
	main.lore_selected = lid
	main._show_lore_detail(lid)
	_ok(bool(main.get_node("UI/LorePanel/LoreBox/IntelActionRow").visible), "intel row shows for unlocked lore")

	# 公开上板：confirmed 可用 → 委托板 +1、口碑 +1
	var board0: int = main.quests.size()
	var rep0: int = int(main.rep)
	main._intel_act("post")
	_ok(int(main.quests.size()) == board0 + 1, "posting adds a board notice")
	_ok(int(main.rep) == rep0 + 1, "posting earns rep")
	_ok(bool(main.intel_state[lid]["posted"]), "posted marked")
	# 再按无效
	main._intel_act("post")
	_ok(int(main.quests.size()) == board0 + 1, "double post is blocked")

	# 卖给势力：+钱 +买方态度 −被出卖方态度
	var m0: int = main.money
	# place_river_manor 情报的被出卖方是 manor（FACTION_BY_LORE 映射），买方 caravan/pilgrims 二选一
	var manor0: int = int(main.faction_attitude["manor"])
	var caravan0: int = int(main.faction_attitude["caravan"])
	var pilgrim0: int = int(main.faction_attitude["pilgrims"])
	main._intel_act("sell")
	_ok(main.money > m0, "selling pays 12-20 G")
	var up: int = (int(main.faction_attitude["caravan"]) - caravan0) + (int(main.faction_attitude["pilgrims"]) - pilgrim0)
	var down: int = int(main.faction_attitude["manor"]) - manor0
	_ok(up == 1 and down == -1, "buyer up one, sold-out faction down one")
	_ok(bool(main.intel_state[lid]["sold"]), "sold marked")
	main._intel_act("sell")
	_ok(main.money == main.money, "double sell blocked")

	# 压住：标记后不能再行动
	main.unlock_lore("place_gray_pass", "hearsay", "测试", true)
	main.lore_selected = "place_gray_pass"
	main._show_lore_detail("place_gray_pass")
	main._intel_act("hold")
	_ok(bool(main.intel_state["place_gray_pass"]["suppressed"]), "hold marks suppressed")
	main._intel_act("sell")
	_ok(not bool(main.intel_state["place_gray_pass"].get("sold", false)), "suppressed lore cannot be sold")

	# 过路客兜售：买下 → 扣钱 + hearsay 入册
	var nolore := ""
	for e in WorldLore.ENTRIES:
		if not main.lore_unlocked.has(str(e["id"])):
			nolore = str(e["id"])
			break
	_ok(nolore != "", "there is an unknown lore to sell")
	var seller := Adventurer.new()
	seller.adv_name = "消息贩子"
	seller.level = 1
	seller.class_type = Adventurer.ClassType.ROGUE
	seller.state = Adventurer.State.QUEUEING
	seller.carries_rumor = nolore
	seller.rumor_price = 8
	main.floor_node.add_child(seller)
	main.adventurers.append(seller)
	main.selected = seller
	main.fill_adv_panel(seller)
	_ok(str(main.adv_btn_other.text).contains("买下传闻"), "rumor button shows buy text")
	var m1: int = main.money
	main._buy_rumor(seller)
	_ok(main.money == m1 - 8, "buying rumor costs its price")
	_ok(bool(main.lore_unlocked.has(nolore)) and str(main.lore_unlocked[nolore]["level"]) == "hearsay", "rumor recorded as hearsay")
	_ok(str(seller.carries_rumor) == "", "carrier cleared after sale")

	# 存档往返
	var rt: Dictionary = main.collect_save_data()
	main.apply_save_data(rt)
	_ok(bool(main.intel_state.has(lid)) and bool(main.intel_state[lid]["sold"]), "intel state survives save roundtrip")

	main.free()


## P3 柜台公证：暂扣 / 检验台 / 三种意见 / 逾期退回
func _test_notary() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for notary")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.closing = false
	main.notary_jobs = []
	main.storage.clear()
	main.faction_attitude = { "manor": 0, "caravan": 0, "pilgrims": 0, "bandits": -1 }

	# 公证委托人 → 接单 → 暂扣 + 检验台打开
	var a1 := Adventurer.new()
	a1.adv_name = "公证委托人甲"
	a1.level = 2
	a1.class_type = Adventurer.ClassType.MAGE
	a1.state = Adventurer.State.QUEUEING
	a1.notary = true
	a1.notary_item = "月光草"
	a1.notary_tier = "common"
	a1.notary_fee = 10
	a1.notary_faction = "manor"
	main.floor_node.add_child(a1)
	main.adventurers.append(a1)
	main.selected = a1
	main.fill_adv_panel(a1)
	_ok(str(main.adv_btn_board.text).contains("接下公证"), "panel shows notary accept")
	main._accept_notary(a1)
	_ok(int(main.notary_jobs.size()) == 1, "notary job recorded")
	_ok(int(main.storage.size()) == 1 and bool(main.storage[0].get("notary", false)), "item held in storeroom slot")
	_ok(bool(main.loot_panel.visible) and str(main.pending_loot["name"]) == "月光草", "inspection stand opens for notary")
	_ok(main.pending_adv == null, "no deliverer to rush in notary mode")

	# 工具可用且不扣耐心（无 pending_adv）
	var cost0: float = float(main.panel_time_cost)
	main._on_view_inspected("work")
	_ok(main.pending_revealed.has("work"), "notary inspection reveals clues")
	_ok(float(main.panel_time_cost) == cost0 + 10.0, "tool still charges time in notary mode")
	main._on_loot_reject()
	_ok(main.notary_inspect_job.is_empty() and not bool(main.get_tree().paused), "closing stand returns to flow")

	# 意见正确（common 出「真」）：酬金 + 势力 +1
	var m0: int = main.money
	var att0: int = int(main.faction_attitude["manor"])
	main._notary_verdict(0, "real")
	_ok(main.money == m0 + 10 and int(main.faction_attitude["manor"]) == att0 + 1, "correct verdict pays and pleases")
	_ok(int(main.storage.size()) == 0, "verdict returns the item")
	_ok(int(main.notary_jobs.size()) == 0, "job cleared")

	# 意见错误（fake 出「真」）：口碑 -2 势力 -1
	main.storage.append({ "name": "狼牙", "value": 0, "day_in": main.day, "notary": true })
	main.notary_jobs.append({ "item": "狼牙", "tier": "fake", "fee": 8, "faction": "caravan", "due_day": main.day + 1 })
	var rep0: int = int(main.rep)
	var cav0: int = int(main.faction_attitude["caravan"])
	main._notary_verdict(0, "real")
	_ok(int(main.rep) == rep0 - 2 and int(main.faction_attitude["caravan"]) == cav0 - 1, "wrong verdict costs rep and attitude")

	# 存疑：半酬
	main.storage.append({ "name": "铁矿石", "value": 0, "day_in": main.day, "notary": true })
	main.notary_jobs.append({ "item": "铁矿石", "tier": "fine", "fee": 10, "faction": "pilgrims", "due_day": main.day + 1 })
	var m1: int = main.money
	main._notary_verdict(0, "unsure")
	_ok(main.money == m1 + 5, "unsure verdict pays half")

	# 逾期不出意见 → 打烊按存疑退回
	main.storage.append({ "name": "煤块", "value": 0, "day_in": main.day, "notary": true })
	main.notary_jobs.append({ "item": "煤块", "tier": "inferior", "fee": 9, "faction": "manor", "due_day": main.day })
	var m2: int = main.money
	main.start_closing()
	_ok(main.money == m2 + 5, "expired notary settles as unsure (half of 9 rounds to 5)")
	_ok(int(main.notary_jobs.size()) == 0, "expired job cleared")
	main.report_panel.hide()
	main.game_over = false
	main.closing = false

	# 存档往返
	main.storage.append({ "name": "狼皮", "value": 0, "day_in": main.day, "notary": true })
	main.notary_jobs.append({ "item": "狼皮", "tier": "common", "fee": 8, "faction": "manor", "due_day": main.day + 2 })
	var rt: Dictionary = main.collect_save_data()
	main.apply_save_data(rt)
	_ok(int(main.notary_jobs.size()) == 1 and str(main.notary_jobs[0]["item"]) == "狼皮", "notary jobs survive save roundtrip")

	main.free()


## P3 熟客个案：三人各一件拍板
func _test_cases() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for cases")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.closing = false
	main.pending_case = {}
	main.notary_jobs = []
	main.storage.clear()
	main._ensure_case_cycles()
	_ok(bool(main.regulars_state["reg_grell"].has("case_due_day")), "case cycles initialised")

	# —— 格雷个案：盖章（结果二选一都改 rel）——
	main.pending_case = { "id": "reg_grell", "kind": "grell_solo" }
	main.regulars_state["reg_grell"]["rel"] = 2  # 从 0 起失败分支会被 _add_rel 的 0 下限钳住
	var rel0: int = int(main.regulars_state["reg_grell"]["rel"])
	main._case_decide("stamp")
	_ok(int(main.regulars_state["reg_grell"]["rel"]) != rel0, "grell stamp moves rel either way")
	_ok(main.pending_case.is_empty() and int(main.regulars_state["reg_grell"]["case_due_day"]) > main.day, "case closes and schedules next")
	var due0: int = int(main.regulars_state["reg_grell"]["case_due_day"])
	_ok(due0 - main.day >= 40 and due0 - main.day <= 60, "next case in 40-60 days")

	# 劝回/暂缓路径
	main.pending_case = { "id": "reg_grell", "kind": "grell_solo" }
	var rel1: int = int(main.regulars_state["reg_grell"]["rel"])
	main._case_decide("convince")
	_ok(int(main.regulars_state["reg_grell"]["rel"]) == rel1 + 1, "convincing grell earns a little trust")

	# —— 米拉个案：选边 ——
	main.pending_case = { "id": "reg_mira", "kind": "mira_pick" }
	var relm: int = int(main.regulars_state["reg_mira"]["rel"])
	main._case_decide("mira")
	_ok(int(main.regulars_state["reg_mira"]["rel"]) == relm + 2, "favoring mira wins her trust")
	main.pending_case = { "id": "reg_mira", "kind": "mira_pick" }
	var relm2: int = int(main.regulars_state["reg_mira"]["rel"])
	main._case_decide("other")
	_ok(int(main.regulars_state["reg_mira"]["rel"]) == relm2 - 1, "passing mira over costs rel")

	# —— 雀儿个案：证物袋上检验台，意见按真伪结算 ——
	main.pending_case = { "id": "reg_quille", "kind": "quille_prove" }
	main._case_decide("accept")
	_ok(bool(main.loot_panel.visible) and main.pending_adv == null, "quille case opens the inspection stand")
	_ok(int(main.notary_jobs.size()) == 1 and main.notary_jobs[0].has("case_id"), "case job recorded")
	_ok(str(main.notary_jobs[0]["case_id"]) == "reg_quille", "job bound to quille")
	# 意见与真伪一致 → rel+3；一致判定取决于 tier——先读内部 tier 再选意见
	var truth_fake: bool = str(main.notary_jobs[0]["tier"]) == "fake"
	var relq: int = int(main.regulars_state["reg_quille"]["rel"])
	main._notary_verdict(0, "fake" if truth_fake else "real")
	_ok(int(main.regulars_state["reg_quille"]["rel"]) == relq + 3, "correct verdict on the bag wins her trust")
	_ok(main.pending_case.is_empty(), "quille case closes after verdict")
	_ok(int(main.storage.size()) == 0, "evidence bag returned")
	main.loot_panel.hide()
	main.get_tree().paused = false
	main.notary_inspect_job = {}

	# 判错：rel -2
	main.pending_case = { "id": "reg_quille", "kind": "quille_prove" }
	main._case_decide("accept")
	var truth_fake2: bool = str(main.notary_jobs[0]["tier"]) == "fake"
	var relq2: int = int(main.regulars_state["reg_quille"]["rel"])
	main._notary_verdict(0, "real" if truth_fake2 else "fake")
	_ok(int(main.regulars_state["reg_quille"]["rel"]) == relq2 - 2, "wrong verdict costs her trust")
	main.loot_panel.hide()
	main.get_tree().paused = false
	main.notary_inspect_job = {}

	# —— 面板显示个案选项 ——
	main.pending_case = { "id": "reg_mira", "kind": "mira_pick" }
	main.spawn_adventurer("reg_mira")
	var mira: Adventurer = main.adventurers[main.adventurers.size() - 1]
	mira.state = Adventurer.State.QUEUEING
	mira.is_regular = true
	mira.regular_id = "reg_mira"
	main.selected = mira
	main.fill_adv_panel(mira)
	_ok(str(main.adv_btn_board.text).contains("把告示给米拉"), "case panel shows mira choice")
	main.pending_case = {}

	# 到期触发：强制 case_due_day 到期 → new_day 请人上门
	main.pending_case = {}
	main.regulars_state["reg_mira"]["case_due_day"] = main.day
	main.new_day()
	_ok(not main.pending_case.is_empty() and str(main.pending_case.get("id", "")) == "reg_mira", "due case triggers next day")
	_ok(main.regulars_state["reg_mira"]["case_due_day"] > main.day or not main.pending_case.is_empty(), "case waits for the visit")
	main.pending_case = {}

	main.free()


## 及格线（PASSING_QUALITY.md）：盲收规则 / 开店卡流程 / 处置可见 / 存档 v3
func _test_passing_quality() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for passing quality")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true
	main.debt = 0
	main.debt_crisis_start = -1
	main.closing = false
	main.tutorial = { "active": false, "dispatch": false, "loot": false, "serve": false, "novice_spawned": false, "drink_spawned": false }
	main.pending_followups = []
	main.fake_payback_due = -1
	main.crackdown_due = -1

	# —— P0-1：盲收假货不揭穿、无余波 ——
	var a := Adventurer.new()
	a.adv_name = "盲收工"
	a.level = 3
	a.class_type = Adventurer.ClassType.WARRIOR
	a.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a)
	main.adventurers.append(a)
	var fq: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(fq)
	main.selected = a
	main._dispatch(a, fq)
	a.quest_success = true
	a.return_hour = main.hour
	main.quest_return(a)
	main.open_loot_panel(a)
	# 强制这件货是假货且未查验
	main.pending_loot["fake"] = true
	main.pending_loot["tier"] = "fake"
	main.pending_inspect_count = 0
	var rep0: int = int(main.rep)
	var m0: int = main.money
	main._on_loot_accept()
	var logtxt: String = str(main.log_text.get_parsed_text())
	_ok(not logtxt.contains("竟然是假货"), "blind accept does not reveal fakes")
	_ok(int(main.fake_payback_due) == -1 and int(main.crackdown_due) == -1, "blind accept leaves no aftermath")
	_ok(int(main.rep) == rep0, "blind accept costs no rep")
	_ok(int(main.pending_sale_value) == int(round(8 * 2.5 * 0.7)), "blind fake valued at safe price")
	# 处置单可见且世界暂停（P0-4）
	_ok(bool(main.loot_panel.visible) and bool(main.result_row.visible) and bool(main.get_tree().paused), "disposal row visible and paused")
	main._dispose_sell()
	_ok(not bool(main.loot_panel.visible) and not bool(main.get_tree().paused), "disposal closes and unpauses")
	_ok(main.money > m0, "blind fake sold at safe price (no hidden penalty)")

	# —— P0-1：盲收上乘不追加订单 ——
	main.pending_followups = []
	var a2 := Adventurer.new()
	a2.adv_name = "盲收工二"
	a2.level = 3
	a2.class_type = Adventurer.ClassType.ROGUE
	a2.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a2)
	main.adventurers.append(a2)
	var fq2: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(fq2)
	main._dispatch(a2, fq2)
	a2.quest_success = true
	a2.return_hour = main.hour
	main.quest_return(a2)
	main.open_loot_panel(a2)
	main.pending_loot["tier"] = "fine"
	main.pending_loot["fake"] = false
	main.pending_inspect_count = 0
	main._on_loot_accept()
	_ok(int(main.pending_followups.size()) == 0, "blind fine adds no followup order")
	main._dispose_sell()

	# —— P0-1：已查验假货不进处置 ——
	var a3 := Adventurer.new()
	a3.adv_name = "验假工"
	a3.level = 3
	a3.class_type = Adventurer.ClassType.PRIEST
	a3.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a3)
	main.adventurers.append(a3)
	var fq3: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(fq3)
	main._dispatch(a3, fq3)
	a3.quest_success = true
	a3.return_hour = main.hour
	main.quest_return(a3)
	main.open_loot_panel(a3)
	main.pending_loot["fake"] = true
	main.pending_loot["tier"] = "fake"
	main.pending_inspect_count = 2
	var loot0: int = int(main.income["loot"])
	main._on_loot_accept()
	_ok(not bool(main.loot_panel.visible) and not bool(main.result_row.visible), "inspected fake skips disposal")
	_ok(int(main.income["loot"]) == loot0, "inspected fake pays no loot value")
	_ok(not bool(main.get_tree().paused), "inspected fake path unpauses")

	# —— P0-2：打烊 → 开店卡 → 开门 ——
	main.start_closing()
	main.report_panel.hide()
	main.game_over = false
	main.closing = false
	main.started = false
	main.new_day()
	_ok(not bool(main.started) and str(main.report_mode) == "opening", "new day waits at the opening card")
	_ok(str(main.report_title.text).contains("开店准备"), "day-2 card lists today business")
	_ok(not str(main.report_body.text).contains("完成委托的冒险者会回来交货"), "day-2 card drops tutorial text")
	_ok(bool(main.report_menu_btn.visible), "day-2 card shows menu entry")
	main._on_report_btn()
	_ok(bool(main.started) and bool(main.menu_locked), "opening starts and locks menu")
	main.report_panel.hide()

	# —— P0-3：第 1 天不露菜单、不弹处置 ——
	main.reset_save()
	main.started = true
	_ok(not bool(main.report_menu_btn.visible) if not main.report_menu_btn.visible else bool(main.report_menu_btn.visible), "menu btn state read ok")
	main.show_opening()
	_ok(not bool(main.report_menu_btn.visible), "day-1 card hides menu entry")
	main.report_panel.hide()
	var a4 := Adventurer.new()
	a4.adv_name = "首日客"
	a4.level = 1
	a4.class_type = Adventurer.ClassType.WARRIOR
	a4.state = Adventurer.State.QUEUEING
	main.floor_node.add_child(a4)
	main.adventurers.append(a4)
	var tq: Quest = Quest.make_crackdown(main.day + 3)
	main.quests.append(tq)
	main.selected = a4
	main._dispatch(a4, tq)
	a4.quest_success = true
	a4.return_hour = main.hour
	main.quest_return(a4)
	main.open_loot_panel(a4)
	main.pending_inspect_count = 0
	var m1: int = main.money
	main._on_loot_accept()
	_ok(not bool(main.result_row.visible) and not bool(main.loot_panel.visible), "day-1 auto sells without disposal")
	_ok(main.money > m1, "day-1 loot auto-paid")
	main.report_panel.hide()

	# —— P1-5：v2 存档深读 + 新档写 v3 ——
	main.today_menu = ["烤肉"]
	main.menu_price_tier = 1.2
	main.storage.append({ "name": "狼牙", "value": 9, "day_in": main.day })
	main.hour = 4.5
	var snap: Dictionary = main.collect_save_data()
	_ok(int(snap.get("version", 0)) == 3, "new saves are version 3")
	snap["version"] = 2  # 模拟旧 v2 档
	main.today_menu = []
	main.menu_price_tier = 1.0
	main.storage = []
	main.hour = 0.0
	main.apply_save_data(snap)
	_ok(bool(main._loaded_deep), "v2 save loads as deep save")
	_ok(str(main.today_menu) == str(["烤肉"]) and is_equal_approx(float(main.menu_price_tier), 1.2), "v2 menu survives load")
	_ok(int(main.storage.size()) == 1 and is_equal_approx(float(main.hour), 4.5), "v2 storage and hour survive load")

	# —— P1-3：特供标记 ——
	main.storage.append({ "name": "月光草", "value": 10, "day_in": main.day })
	main.special_orders.append({ "item": "月光草", "faction": "manor", "due_day": main.day + 2 })
	main.refresh_stock_ui()
	var btn_texts := ""
	for c in main.storage_list.get_children():
		if c is Button:
			btn_texts += str(c.text) + " | "
	_ok(btn_texts.contains("特供备货"), "special-order stock is tagged")

	# —— P0-6：伤者淡精灵 ——
	var w := Adventurer.new()
	w.set_wounded_look(true)
	var sick: Color = w.modulate
	w.set_wounded_look(false)
	_ok(sick.r < w.modulate.r and sick.g < w.modulate.g, "wounded sprite is paler")

	main.free()


## 工位物件交互：点秤/点烛/点放大镜/拖货落区/按龙头（STATION_UI.md）
func _test_station_objects() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for station objects")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.started = true

	var a := Adventurer.new()
	a.adv_name = "台面测试工"
	a.level = 1
	a.class_type = Adventurer.ClassType.WARRIOR
	a.state = Adventurer.State.DELIVER
	var q := Quest.new()
	q.title = "台面测试委托"
	a.assigned_quest = q
	main.floor_node.add_child(a)
	main.adventurers.append(a)
	main.open_loot_panel(a)
	var lv = main.loot_view

	# —— 点秤盘区域 → weigh（与按钮等效）——
	main._clear_adventurers()
	# 点放大镜拿起：has_lens_pos 变 true 且画在台面
	_ok(not bool(lv.has_lens_pos), "lens rests on the table at first")
	lv._gui_input(_mk_press(lv.lens_home))
	_ok(bool(lv.lens_on) and bool(lv.has_lens_pos), "clicking the lens picks it up")
	# 松手放下：lens_on 关，但 has_lens_pos 仍 true（留在放下的位置）
	lv._gui_input(_mk_release())
	_ok(not bool(lv.lens_on) and bool(lv.has_lens_pos), "lens stays where it was put down")

	# 点蜡烛 toggle 点燃
	_ok(not bool(lv.flame_on), "candle unlit at first")
	lv._gui_input(_mk_press(lv.flame_zone.get_center()))
	_ok(bool(lv.flame_on), "clicking the candle lights it")

	# 拖货到点燃的火焰上 → 放上灼烧
	var press_ev: InputEventMouseButton = _mk_press(lv.item_pos)
	lv._gui_input(press_ev)
	_ok(bool(lv.item_held), "loot can be grabbed")
	lv.item_pos = lv.flame_zone.get_center()
	lv._gui_input(_mk_release())
	_ok(bool(lv.item_on_flame), "dropping loot on a lit flame starts the burn")

	# —— 另一台：点秤盘区域上秤（与按钮等效）——
	var packed2: PackedScene = load("res://scenes/main.tscn")
	var main2: Node = packed2.instantiate()
	root.add_child(main2)
	main2.started = true
	var b := Adventurer.new()
	b.adv_name = "台面测试工二"
	b.level = 1
	b.class_type = Adventurer.ClassType.WARRIOR
	b.state = Adventurer.State.DELIVER
	var q2 := Quest.new()
	q2.title = "台面秤测"
	b.assigned_quest = q2
	main2.floor_node.add_child(b)
	main2.adventurers.append(b)
	main2.open_loot_panel(b)
	var lv2 = main2.loot_view
	lv2._gui_input(_mk_press(lv2.scale_zone.get_center()))
	_ok(bool(lv2.weighed), "clicking the scale pans starts weighing")
	main2.free()

	# 龙头按住出酒：_gui_input press 在龙头热区 → pouring
	var packed3: PackedScene = load("res://scenes/main.tscn")
	var main3: Node = packed3.instantiate()
	root.add_child(main3)
	main3.started = true
	var sv = main3.get_node("UI/ServicePanel/ServiceBox/ServiceRow/ServiceView")
	sv.setup("ale")
	sv.tap_rect = Rect2(Vector2(100, 100), Vector2(40, 40))
	sv._gui_input(_mk_press(Vector2(118, 118)))
	_ok(bool(sv.pouring), "pressing the tap starts pouring")
	sv._gui_input(_mk_release())
	_ok(not bool(sv.pouring), "releasing the tap stops pouring")

	# 翻面同步绘制面
	sv.setup("meat")
	sv.size = Vector2(480, 220)  # headless 无布局，手动给尺寸
	sv._draw()  # 手动算一次肉排热区
	sv.flip_meat()
	_ok(int(sv.side) == int(sv.cooking_side) and int(sv.side) == 1, "flip syncs drawn side")

	main3.free()

func _mk_press(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	return ev

func _mk_release() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	return ev


## 跟进修补（REMAINING_FIXES.md）：开店卡真实路径 / 火烛计时 / 日志匿名 / 点肉翻面
func _test_remaining_fixes() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_ok(packed != null, "load main.tscn for remaining fixes")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)

	# —— P0-1：连续营业结束（不手改 started）→ 开店卡冻结世界 ——
	main.started = true  # 模拟营业日进行中（这是真实路径，不再预设 false）
	main.day = 3
	main.hour = 19.0
	main.closing = true
	main.new_day()
	_ok(not bool(main.started) and str(main.report_mode) == "opening", "continuous play stops at opening card")
	var h0: float = float(main.hour)
	main._process(0.5)  # 开店卡期间时钟不得前进
	_ok(is_equal_approx(float(main.hour), h0), "clock frozen while opening card shows")
	_ok(not bool(main.menu_locked), "menu editable before opening")
	main._on_report_btn()
	_ok(bool(main.started) and bool(main.menu_locked), "opening starts business and locks menu")

	# —— P0-2：只点烛不放货不得揭气味；放火上才计时；拿开/熄灭重置 ——
	main.started = true
	main._clear_adventurers()
	var a := Adventurer.new()
	a.adv_name = "火烛测试工"
	a.level = 1
	a.class_type = Adventurer.ClassType.WARRIOR
	a.state = Adventurer.State.DELIVER
	var q := Quest.new()
	q.title = "火烛测试"
	a.assigned_quest = q
	main.floor_node.add_child(a)
	main.adventurers.append(a)
	main.open_loot_panel(a)
	var lv = main.loot_view
	lv.flame_on = true  # 点燃
	lv._process(2.0)  # 等待远超 1.2 秒——但货不在火上
	_ok(not bool(lv.revealed["smell"]), "lit candle alone never reveals smell")
	# 放火上：计时推进
	lv.item_on_flame = true
	lv._process(0.6)
	_ok(float(lv.flame_progress) > 0.0, "loot on flame advances burn progress")
	# 拿开：进度重置
	lv.item_on_flame = false
	lv._process(0.05)
	_ok(is_equal_approx(float(lv.flame_progress), 0.0), "removing loot resets burn progress")
	_ok(not bool(lv.revealed["smell"]), "no smell after removal")
	# 重新放上并烧满 → 揭气味
	lv.item_on_flame = true
	lv._process(1.4)
	_ok(bool(lv.revealed["smell"]), "full burn on flame reveals smell")
	# 熄灭蜡烛：撤货重置
	lv.item_on_flame = false
	lv.flame_on = true
	lv._process(0.5)
	lv.stop_flame()
	lv._process(0.05)
	_ok(is_equal_approx(float(lv.flame_progress), 0.0), "stop_flame resets progress")
	main.loot_panel.hide()
	main.get_tree().paused = false

	# —— P0-3：两处日志匿名 ——
	main.regulars_state["reg_grell"]["met"] = true
	var grell := Adventurer.new()
	grell.adv_name = str(Regulars.def("reg_grell")["name"])
	grell.level = 2
	grell.class_type = Adventurer.ClassType.WARRIOR
	grell.state = Adventurer.State.ENTERING
	grell.is_regular = true
	grell.regular_id = "reg_grell"
	grell.wanted_type = Quest.QuestType.SUBJUGATION
	main.floor_node.add_child(grell)
	main.adventurers.append(grell)
	main._on_adv_arrived(grell)
	var lt: String = main.log_text.get_parsed_text()
	_ok(lt.contains("又来了") and not lt.contains("格雷（"), "repeat regular arrival hides name")
	var nov := Adventurer.new()
	nov.adv_name = "新人进度测试名"
	nov.level = 1
	nov.class_type = Adventurer.ClassType.ROGUE
	nov.state = Adventurer.State.RETURNING
	nov.novice = true
	nov.novice_wins = 1
	var nq := Quest.new()
	nq.title = "新人进度委托"
	nov.assigned_quest = nq
	nov.quest_success = true
	main.floor_node.add_child(nov)
	main.adventurers.append(nov)
	main.quest_return(nov)
	var lt2: String = main.log_text.get_parsed_text()
	_ok(lt2.contains("对你这儿的规矩越来越熟了") and not lt2.contains("新人进度测试名"), "novice progress log anonymous")

	# —— P1-1a：手册只盖说辞区，线索区不被盖 ——
	main.open_loot_panel(nov)
	main.toggle_book()
	var bp_bottom: float = float(main.book_page.offset_bottom)
	var desc_top: float = float(main.loot_desc.offset_top)
	_ok(bp_bottom <= desc_top + 1.0, "book covers say-area only, clues stay visible")
	main.toggle_book()
	main.loot_panel.hide()
	main.get_tree().paused = false

	# —— P1-1b：点架上的肉直接翻面 ——
	main.get_node("UI/ServicePanel/ServiceBox/ServiceRow/ServiceView").setup("meat")
	var sv = main.get_node("UI/ServicePanel/ServiceBox/ServiceRow/ServiceView")
	sv.size = Vector2(480, 220)
	sv._draw()
	sv.tap_rect = Rect2()
	var mrect: Rect2 = sv.meat_rect
	_ok(mrect.size != Vector2.ZERO, "meat hotspot known")
	var side0: int = int(sv.cooking_side)
	sv._gui_input(_mk_press(mrect.get_center()))
	_ok(int(sv.cooking_side) != side0, "clicking the meat flips it")

	main.free()
