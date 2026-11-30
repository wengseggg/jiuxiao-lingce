extends SceneTree

## Headless test runner:
## godot --headless --path godot --script res://tests/run_tests.gd

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
const DeckEditorScript := preload("res://scripts/ui/deck_editor.gd")

var failures: Array = []
var checks := 0

func _init() -> void:
	var data: GameData = GameDataScript.load_default()
	_test_data(data)
	_test_presets(data)
	_test_new_deck_rule(data)
	_test_battle(data)
	_test_mulligan(data)
	_test_manual_discover(data)
	_test_chixiao_effects(data)
	_test_neutral_batch(data)
	_test_shanjiang_batch(data)
	_test_jiuyou_batch(data)
	_test_leibu_batch(data)
	_test_sihai_batch(data)
	_test_xuanmen_rest(data)
	_test_sihai_rest(data)
	_test_shanjiang_rest(data)
	_test_jiuyou_rest(data)
	_test_card_effects(data)
	_test_activated_effects(data)
	if failures.is_empty():
		print("GODOT TESTS PASS  (%d checks)" % checks)
		quit(0)
	else:
		for failure in failures:
			printerr("FAIL: " + String(failure))
		printerr("%d/%d checks failed" % [failures.size(), checks])
		quit(1)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _test_data(data: GameData) -> void:
	_check(data.card_count() == 249, "expected 249 cards, got %d" % data.card_count())
	_check(data.heroes.size() == 2, "expected 2 heroes")
	_check(data.presets.size() == 10, "expected 10 legal presets, got %d" % data.presets.size())
	_check(data.trials.size() == 25, "expected 25 trials")
	_check(data.faction_list().size() == 5, "expected 5 non-neutral factions")

func _test_presets(data: GameData) -> void:
	var rules: DeckRules = DeckRulesScript.new(data)
	for preset_data in data.presets:
		var result := rules.validate(
			Array(preset_data.get("deck", [])),
			Array(preset_data.get("extra", [])),
			String(preset_data.get("hero", "")),
			String(preset_data.get("faction", "")),
		)
		_check(bool(result["ok"]), "preset %s should be legal: %s" % [
			String(preset_data.get("code", "")), str(result["errors"]),
		])
		_check(Array(preset_data.get("deck", [])).size() == 30, "preset main deck should be 30")

func _test_new_deck_rule(data: GameData) -> void:
	var rules: DeckRules = DeckRulesScript.new(data)
	var preset_data := rules.preset_for("qinglan", "雷部")
	_check(not preset_data.is_empty(), "qinglan + 雷部 preset should exist")
	var deck := Array(preset_data.get("deck", []))
	var extra := Array(preset_data.get("extra", []))

	var good := rules.validate(deck, extra, "qinglan", "雷部")
	_check(bool(good["ok"]), "signature + 雷部 + neutral should be legal: %s" % str(good["errors"]))
	_check(deck.has("ling_hu"), "qinglan 雷部 deck should keep the signature 灵狐少女")

	var neutral_card := ""
	for card_data in data.cards.values():
		if String(card_data.get("faction", "")) == "中立" and not bool(card_data.get("extra", false)) and not bool(card_data.get("token", false)):
			neutral_card = String(card_data.get("id", ""))
			break
	_check(neutral_card != "", "expected at least one neutral card")
	if neutral_card != "":
		_check(rules.legal_for_faction(data.card(neutral_card), "qinglan", "雷部"), "neutral card should be legal")

	var wrong_faction := deck.duplicate()
	var shi_index := wrong_faction.find("ling_hu")
	wrong_faction[shi_index] = "shi_ling" # 山精, chosen faction is 雷部
	var bad := rules.validate(wrong_faction, extra, "qinglan", "雷部")
	_check(not bool(bad["ok"]), "wrong faction card should fail")
	_check(_contains_text(bad["errors"], "山精"), "wrong faction error should mention 山精")

	var other_signature := deck.duplicate()
	other_signature[0] = "bai_chi" # chixiao signature, not qinglan
	var bad_sig := rules.validate(other_signature, extra, "qinglan", "雷部")
	_check(not bool(bad_sig["ok"]), "other hero's signature should fail")

	var too_many := deck.duplicate()
	too_many.append("ling_hu")
	var bad_size := rules.validate(too_many, extra, "qinglan", "雷部")
	_check(not bool(bad_size["ok"]), "31 cards should fail size validation")

	_check(rules.max_copies(data.card("ling_hu"), "qinglan") == 1, "normal signature max copies should be 1")
	_check(rules.max_copies(data.card("bai_chi"), "chixiao") == 2, "explicit maxCopies should be respected")
	_check(rules.max_copies(data.card("shi_ling"), "qinglan") == 2, "normal card max copies should be 2")

func _test_editor(data: GameData) -> void:
	var editor: DeckEditor = DeckEditorScript.new()
	editor.game_data = data
	get_root().add_child(editor)
	_check(editor.get_deck().size() == 30, "deck editor should load a 30-card preset")
	_check(bool(editor.validate_current()["ok"]), "deck editor default preset should validate")
	editor.queue_free()

func _test_battle(data: GameData) -> void:
	var preset_data := DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start("qinglan", Array(preset_data["deck"]), "chixiao", Array(preset_data["deck"]), 42)
	_check(int(engine.state["player"]["max_mana"]) == 1, "turn 1 max mana should be 1")
	_check(int(engine.state["player"]["hand"].size()) == 4, "opening hand should be 4 after draw")
	_check(engine.state["turn"] == "player", "player should start")
	engine.end_turn("player")
	_check(engine.state["turn"] == "enemy", "turn should pass to enemy")
	engine.ai_take_turn()
	_check(engine.state["turn"] == "player", "AI turn should return to player")
	_check(int(engine.state["player"]["max_mana"]) == 2, "turn 2 max mana should be 2")

func _test_mulligan(data: GameData) -> void:
	var preset_data := DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start(
		"qinglan", Array(preset_data["deck"]), "chixiao", Array(preset_data["deck"]),
		123, Array(preset_data.get("extra", [])), Array(preset_data.get("extra", [])), false
	)
	_check(String(engine.state["phase"]) == "mulligan", "start(auto_start=false) should enter mulligan")
	_check(int(engine.state["player"]["hand"].size()) == 3, "mulligan should start with 3 cards")
	_check(engine.finish_mulligan([0]), "finish_mulligan should succeed")
	_check(String(engine.state["phase"]) == "playing", "mulligan should enter playing phase")
	_check(int(engine.state["player"]["hand"].size()) == 4, "after mulligan the player should have 4 cards")
	_check(int(engine.state["player"]["max_mana"]) == 1, "first turn should have 1 mana")

func _test_neutral_batch(data: GameData) -> void:
	var tan := _fresh_engine(data)
	tan.state["player"]["hand"] = ["v4_0_19","v4_0_19","v4_0_19","v4_0_19","v4_0_19","v4_0_19"]
	tan.state["player"]["deck"] = ["v4_0_19", "v4_0_19"]
	tan._resolve_spell("player", "tan_lang")
	_check(tan.state["player"]["board"].size() == 1, "贪狼玉壶 at 6+ hand should summon a token")

	var press := _fresh_engine(data)
	press.state["enemy"]["max_mana"] = 5
	press._resolve_spell("player", "lingmai_yazhi")
	_check(int(press.state["enemy"]["max_mana"]) == 4, "灵脉压制 should reduce enemy max mana by 1")
	press._set_field("enemy", "qinglan_night")
	press.state["enemy"]["max_mana"] = 5
	press._resolve_spell("player", "lingmai_yazhi")
	_check(int(press.state["enemy"]["max_mana"]) == 3, "灵脉压制 should reduce by 2 against a field")

	var n4 := _fresh_engine(data)
	n4.state["player"]["deck"] = ["v4_n_1"]
	n4._resolve_spell("player", "v4_n_4")
	_check(n4.state["player"]["board"].size() == 1, "开卷引灵 should summon a token after drawing a minion")

	var n6 := _fresh_engine(data)
	n6._resolve_spell("player", "v4_n_6")
	_check(n6.state["player"]["board"].size() == 1, "补灵引 should summon a token")

	var dan := _fresh_engine(data)
	dan.state["player"]["max_mana"] = 3
	dan.state["player"]["mana"] = 3
	dan._resolve_spell("player", "xiuwei_dan")
	_check(int(dan.state["player"]["max_mana"]) == 4, "修为丹 should increase max mana")

	var pozhen := _fresh_engine(data)
	pozhen._set_trap("enemy", "qinglan_seal")
	var hand_before: int = pozhen.state["player"]["hand"].size()
	pozhen._resolve_spell("player", "pozhen_fu")
	_check(pozhen.state["enemy"]["traps"].is_empty() and pozhen.state["player"]["hand"].size() == hand_before + 1, "破阵符 should destroy a trap and draw 1")

	var intercept := _fresh_engine(data)
	intercept._set_trap("player", "jiemai_fu")
	var enemy_hand_before: int = intercept.state["enemy"]["hand"].size()
	intercept._summon("enemy", "v4_0_15")
	_check(intercept.state["enemy"]["hand"].size() == enemy_hand_before - 1, "截脉符 should make the summoner discard 1")

	var dragon_trap := _fresh_engine(data)
	dragon_trap._set_trap("player", "zhanlong_fu")
	dragon_trap._summon("enemy", "bai_chi")
	_check(dragon_trap.state["enemy"]["board"].is_empty() and dragon_trap.state["enemy"]["deck"].has("bai_chi"), "斩龙符 should return the dragon to deck")

func _test_jiuyou_rest(data: GameData) -> void:
	var swarm := _fresh_engine(data)
	swarm.state["player"]["grave"] = ["v4_0_15", "v4_0_15", "v4_0_15"]
	swarm._resolve_spell("player", "v4_1_21")
	_check(swarm._side("player")["board"].size() == 2, "百魂出冢 at 3+ grave should summon 2 tokens")

	var settle := _fresh_engine(data)
	settle.state["player"]["grave"] = ["v4_1_01", "v4_1_03"]
	var settle_hp := int(settle.state["enemy"]["hp"])
	settle._resolve_spell("player", "v4_1_23")
	_check(int(settle.state["enemy"]["hp"]) == settle_hp - 3, "冥府清算 with 2 Jiuyou cards should deal 3")

	var court := _fresh_engine(data)
	court._set_trap("player", "v4_1_28")
	court.state["player"]["grave"] = ["v4_0_15", "v4_0_15", "v4_0_15"]
	var court_attacker := court._summon("enemy", "v4_0_15")
	var court_hp := int(court.state["player"]["hp"])
	court.attack("enemy", int(court_attacker["uid"]), "hero")
	_check(int(court.state["player"]["hp"]) == court_hp, "冥契断罪 at 3+ grave should negate the attack")

	var judge := _fresh_engine(data)
	judge._set_trap("player", "v4_1_29")
	judge._summon("enemy", "bai_chi")
	_check(judge._side("enemy")["board"].is_empty(), "择罪冥阵 should bounce a 4+ attack summon")

func _test_shanjiang_rest(data: GameData) -> void:
	var ape := _fresh_engine(data)
	ape._summon("player", "shan_token")
	ape._summon("player", "shan_token")
	ape.state["enemy"]["armor"] = 0
	var ape_hp := int(ape.state["enemy"]["hp"])
	ape._summon("player", "v4_2_17")
	_check(int(ape.state["enemy"]["hp"]) == ape_hp - 3, "群岭猿君 should deal up to 3 face")

	var deploy := _fresh_engine(data)
	deploy.state["player"]["deck"] = ["v4_2_27", "v4_0_15"]
	deploy._summon("player", "v4_2_10")
	_check(deploy._side("player")["traps"].size() == 1, "布阵山童 should set a Shanjiang trap")

	var guard_trap := _fresh_engine(data)
	guard_trap._set_trap("player", "v4_2_28")
	guard_trap._summon("player", "shan_token")
	var guard_attacker := guard_trap._summon("enemy", "v4_0_15")
	var guard_hp := int(guard_trap.state["player"]["hp"])
	guard_trap.attack("enemy", int(guard_attacker["uid"]), "hero")
	_check(int(guard_trap.state["player"]["hp"]) == guard_hp, "守山阵 should negate the attack")

	var echo := _fresh_engine(data)
	echo._set_trap("player", "v4_2_29")
	echo._summon("player", "shan_token")
	var echo_hp := int(echo.state["enemy"]["hp"])
	echo._summon("enemy", "v4_0_15")
	_check(int(echo.state["enemy"]["hp"]) == echo_hp - 1, "群岭回响 should damage face per Shanjiang")

func _test_sihai_rest(data: GameData) -> void:
	var seek := _fresh_engine(data)
	seek._summon("player", "v4_3_09")
	_check(int(seek.state["player"]["dragon_soul"]) == 1, "龙子寻潮 should gain 1 soul")

	var flood := _fresh_engine(data)
	flood.state["player"]["dragon_soul"] = 4
	var young := flood._summon("player", "v4_3_13")
	_check(int(young.get("atk", 0)) >= 6, "万魂化蛟 should scale with dragon soul")

	var dead := _fresh_engine(data)
	var dead_unit := dead._summon("player", "v4_3_06")
	dead._destroy(dead_unit, true)
	_check(int(dead.state["player"]["dragon_soul"]) == 1, "海主遗魂 should grant 1 soul")

	var trap := _fresh_engine(data)
	trap._set_trap("player", "v4_3_27")
	trap.state["player"]["dragon_soul"] = 1
	trap._summon("enemy", "bai_chi")
	_check(trap._side("enemy")["board"].is_empty(), "逆鳞断潮 with soul should destroy the summon")

	var wall := _fresh_engine(data)
	wall._set_trap("player", "v4_3_28")
	wall._summon("player", "bai_chi")
	var attacker := wall._summon("enemy", "v4_0_15")
	var hp_before := int(wall.state["player"]["hp"])
	wall.attack("enemy", int(attacker["uid"]), "hero")
	_check(int(wall.state["player"]["hp"]) == hp_before, "龙庭潮壁 should negate the attack")

func _test_xuanmen_rest(data: GameData) -> void:
	var fu := _fresh_engine(data)
	fu.state["player"]["deck"] = ["qinglan_seal", "v4_0_15"]
	fu._summon("player", "fu_lu")
	_check(fu.state["player"]["hand"].has("qinglan_seal"), "符箓童子 should draw a random trap")

	var bury := _fresh_engine(data)
	bury.state["player"]["deck"] = ["v4_0_20"]
	bury._summon("player", "v4_0_09")
	_check(bury._side("player")["board"].size() == 2, "葬卷起符 should summon a spirit when a spell is milled")

	var orbit := _fresh_engine(data)
	var orbit_target := orbit._summon("enemy", "v4_0_15")
	var orbit_hp := int(orbit_target["hp"])
	orbit._resolve_spell("player", "v4_0_20", int(orbit_target["uid"]))
	_check(int(orbit_target["hp"]) == orbit_hp - 2, "星陨定轨 should deal 2")

	var return_trap := _fresh_engine(data)
	return_trap._set_trap("player", "v4_0_27")
	return_trap._summon("enemy", "bai_chi")
	_check(return_trap._side("enemy")["board"].is_empty() and return_trap._side("enemy")["deck"].has("bai_chi"), "星轨遣返 should return a 4+ attack summon to deck")

	var mirror := _fresh_engine(data)
	mirror._set_trap("player", "v4_0_28")
	var mirror_attacker := mirror._summon("enemy", "v4_0_15")
	var mirror_hp := int(mirror.state["player"]["hp"])
	mirror.attack("enemy", int(mirror_attacker["uid"]), "hero")
	_check(int(mirror.state["player"]["hp"]) == mirror_hp, "镜星卸劲 should negate the attack")

func _test_sihai_batch(data: GameData) -> void:
	var soul := _fresh_engine(data)
	soul._resolve_spell("player", "v4_3_19")
	_check(int(soul.state["player"]["dragon_soul"]) == 1, "焚魂击命 without soul should gain 1 soul")
	soul._resolve_spell("player", "v4_3_19")
	var enemy_hp_s := int(soul.state["enemy"]["hp"])
	_check(int(soul.state["player"]["dragon_soul"]) == 0, "焚魂击命 with soul should spend it")
	_check(int(soul.state["enemy"]["hp"]) == enemy_hp_s, "焚魂击命 face damage should be absorbed before check")

	var young := _fresh_engine(data)
	young.state["player"]["dragon_soul"] = 2
	young._resolve_spell("player", "v4_3_21")
	_check(young._side("player")["board"].size() == 2, "双蛟出海 with 2 soul should summon 2 young")

	var tide := _fresh_engine(data)
	tide._summon("player", "bai_chi")
	var atk_before := int(tide._side("player")["board"][0]["atk"])
	tide._resolve_spell("player", "v4_3_22")
	_check(int(tide._side("player")["board"][0]["atk"]) == atk_before + 1, "四海龙潮 should buff Sihai +1/+1")

	var echo := _fresh_engine(data)
	echo.state["player"]["grave"] = ["bai_chi", "xuan_jiao", "long_zun"]
	var echo_hp := int(echo.state["enemy"]["hp"])
	echo._resolve_spell("player", "v4_3_24")
	_check(int(echo.state["enemy"]["hp"]) == echo_hp - 3, "龙墓回响 with 3 grave dragons should deal 3")

	var rattle := _fresh_engine(data)
	var young_unit := rattle._summon("player", "you_jiao")
	rattle.state["player"]["dragon_soul"] = 1
	rattle._destroy(young_unit, true)
	_check(rattle._side("player")["board"].size() == 2, "幼蛟供奉 with soul should summon 2 young")

	var guard := _fresh_engine(data)
	guard._summon("player", "bai_chi")
	var guard_unit := guard._summon("player", "long_yuan")
	_check(int(guard_unit.get("atk", 0)) >= 3, "龙渊守卫 with another dragon should gain +1/+1")

func _test_leibu_batch(data: GameData) -> void:
	var general := _fresh_engine(data)
	general._summon("enemy", "v4_0_15")
	general._summon("enemy", "v4_0_15")
	general._summon("enemy", "v4_0_15")
	general.state["enemy"]["armor"] = 0
	var enemy_hp_lj := int(general.state["enemy"]["hp"])
	general._summon("player", "lei_jiang")
	_check(int(general.state["enemy"]["hp"]) == enemy_hp_lj - 1, "雷部天将 should deal 1 face with 3 enemy minions")

	var marshal := _fresh_engine(data)
	var marshal_unit := marshal._summon("player", "v4_4_05")
	var other_lb := marshal._summon("player", "si_lei")
	_check(int(marshal_unit.get("atk", 0)) == 6 or int(marshal_unit.get("atk", 0)) == 8, "贯雷雷帅 should gain stats with another Leibu minion")

	var girl := _fresh_engine(data)
	var before_girl := int(girl.state["enemy"]["hp"])
	girl.state["player"]["cards_played_turn"] = 1
	girl._summon("player", "v4_4_14")
	_check(int(girl.state["enemy"]["hp"]) == before_girl - 3, "连霆雷女 with combo should deal 3 face")

	var talisman := _fresh_engine(data)
	var before_talisman := int(talisman.state["enemy"]["hp"])
	talisman.state["player"]["spells_cast_turn"] = 1
	talisman._resolve_spell("player", "v4_4_19")
	_check(int(talisman.state["enemy"]["hp"]) == before_talisman - 2, "应雷符 with a prior spell should deal 2 face")

	var bind := _fresh_engine(data)
	bind._set_trap("player", "v4_4_27")
	bind._summon("enemy", "bai_chi")
	_check(bind._side("enemy")["board"].is_empty(), "雷缚符阵 should destroy a 4+ attack summon")

	var pool := _fresh_engine(data)
	pool._set_trap("player", "v4_4_28")
	var attacker := pool._summon("enemy", "v4_0_15")
	var player_hp_lb := int(pool.state["player"]["hp"])
	pool.attack("enemy", int(attacker["uid"]), "hero")
	_check(int(pool.state["player"]["hp"]) == player_hp_lb, "雷池雷君 should negate an attack")

func _test_jiuyou_batch(data: GameData) -> void:
	var revive := _fresh_engine(data)
	revive.state["player"]["grave"] = ["v4_0_15"]
	revive._resolve_spell("player", "fan_hun")
	_check(revive._side("player")["board"].size() == 1, "返魂灯 should revive a 3-cost minion")

	var gui_xu := _fresh_engine(data)
	gui_xu._summon("enemy", "v4_0_15")
	gui_xu._summon("enemy", "v4_0_15")
	gui_xu._summon("enemy", "v4_0_15")
	gui_xu._resolve_spell("player", "gui_xu")
	_check(gui_xu._side("enemy")["board"].is_empty(), "归墟之眼 should destroy all minions")

	var mill := _fresh_engine(data)
	mill.state["player"]["deck"] = ["v4_1_01", "v4_1_16"]
	mill._resolve_spell("player", "yinhun")
	_check(mill.state["player"]["grave"].size() >= 2, "引魂幡 should mill 2 cards")

	var bai_du := _fresh_engine(data)
	bai_du.state["player"]["grave"] = ["v4_0_15"]
	bai_du._summon("player", "bai_du")
	_check(bai_du._side("player")["board"].size() == 2, "黄泉摆渡人 should revive a minion")

	var judge := _fresh_engine(data)
	judge.state["player"]["grave"] = ["v4_0_15", "v4_0_15", "v4_0_15", "v4_0_15", "v4_0_15", "v4_0_15"]
	var enemy_hp := int(judge.state["enemy"]["hp"])
	judge._summon("player", "v4_1_14")
	_check(int(judge.state["enemy"]["hp"]) == enemy_hp - 4, "判命冥侯 at 6+ grave minions should deal 4")

	var trap := _fresh_engine(data)
	trap._set_trap("player", "v4_1_27")
	trap.state["player"]["deck"] = ["v4_0_15", "v4_0_15"]
	var trap_enemy_hp := int(trap.state["enemy"]["hp"])
	trap._summon("enemy", "v4_0_15")
	_check(int(trap.state["enemy"]["hp"]) == trap_enemy_hp - 2, "召魂咒阵 should damage the summoner when a minion is milled")

func _test_shanjiang_batch(data: GameData) -> void:
	var heal := _fresh_engine(data)
	heal.state["player"]["hp"] = 20
	heal._summon("player", "rong_tuan")
	_check(int(heal.state["player"]["hp"]) == 21, "绒团灵兽 alone should heal 1")

	var xiao := _fresh_engine(data)
	xiao._summon("player", "shan_xiao")
	_check(xiao._side("player")["board"].size() == 2, "山魈 should summon 1 token")

	var baigui := _fresh_engine(data)
	baigui._resolve_spell("player", "baigui")
	_check(baigui._side("player")["board"].size() == 2, "百鬼夜行 should summon 2 tokens with a small board")

	var buff := _fresh_engine(data)
	buff._summon("player", "shan_token")
	buff._summon("player", "shan_token")
	buff._summon("player", "shan_token")
	var before_atk := int(buff._side("player")["board"][0]["atk"])
	buff._resolve_spell("player", "v4_2_22")
	_check(int(buff._side("player")["board"][0]["atk"]) == before_atk + 2, "山主号令 at 3+ should give +2/+2")

	var rattle := _fresh_engine(data)
	var stone := rattle._summon("player", "v4_2_06")
	rattle._destroy(stone, true)
	_check(rattle._side("player")["board"].size() == 2, "石冢石精 should summon 2 tokens on death")

	var rock := _fresh_engine(data)
	var target := rock._summon("enemy", "v4_0_15")
	rock._summon("player", "shan_token")
	rock._summon("player", "shan_token")
	rock._summon("player", "shan_token")
	var target_hp := int(target["hp"])
	rock._resolve_spell("player", "v4_2_26", int(target["uid"]))
	_check(int(target["hp"]) == target_hp - 4, "落石咒 at 3+ should deal 4")

func _test_chixiao_effects(data: GameData) -> void:
	var tide := _fresh_engine(data)
	var dragon := tide._summon("enemy", "bai_chi")
	var normal := tide._summon("enemy", "v4_0_15")
	var dragon_hp := int(dragon.get("hp", 0))
	var normal_hp := int(normal.get("hp", 0))
	tide._resolve_spell("player", "chixiao_tide", int(dragon.get("uid", -1)))
	_check(int(dragon.get("hp", 0)) == dragon_hp - 3, "龙渊怒潮 should deal 3 to a dragon")
	tide._resolve_spell("player", "chixiao_tide", int(normal.get("uid", -1)))
	_check(int(normal.get("hp", 0)) == normal_hp - 2, "龙渊怒潮 should deal 2 to a non-dragon")

	var alone := _fresh_engine(data)
	var white_alone := alone._summon("player", "bai_chi")
	_check(not bool(white_alone.get("shield", false)), "云梦白螭 alone should not gain shield")
	var shield := _fresh_engine(data)
	shield._summon("player", "xuan_jiao")
	var white := shield._summon("player", "bai_chi")
	_check(bool(white.get("shield", false)), "云梦白螭 should gain shield when another dragon is already in play")

	var sword := _fresh_engine(data)
	sword._equip("player", "chixiao_sword")
	_check(int(sword.state["player"]["weapon"]["durability"]) == 2, "龙渊赤霄剑 should equip with 2 durability")

	var scale := _fresh_engine(data)
	var attacker := scale._summon("player", "v4_0_15")
	scale._set_trap("enemy", "chixiao_scale")
	var attacker_hp := int(attacker.get("hp", 0))
	scale.attack("player", int(attacker.get("uid", -1)), "hero")
	_check(int(attacker.get("hp", 0)) == attacker_hp - 2, "逆鳞龙阵 should deal 2 to the attacker")
	_check(scale._side("enemy")["traps"].is_empty(), "逆鳞龙阵 should be consumed")

	var long_zun := _fresh_engine(data)
	var victim_a := long_zun._summon("enemy", "v4_0_15")
	var victim_b := long_zun._summon("enemy", "v4_0_15")
	var victim_a_hp := int(victim_a.get("hp", 0))
	var victim_b_hp := int(victim_b.get("hp", 0))
	long_zun._summon("player", "long_zun")
	_check(int(victim_a.get("hp", 0)) == victim_a_hp - 2 and int(victim_b.get("hp", 0)) == victim_b_hp - 2, "云梦龙尊 should deal 2 to all enemy minions")

	var xuan := _fresh_engine(data)
	xuan._summon("player", "bai_chi")
	xuan._summon("player", "long_zun")
	var xuan_unit := xuan._summon("player", "xuan_jiao")
	_check(bool(xuan_unit.get("shield", false)), "赤瞳玄蛟 should gain shield with 2 other dragons")

	var court := _fresh_engine(data)
	var court_dragon := court._summon("player", "bai_chi")
	var court_atk := int(court_dragon.get("atk", 0))
	court._set_field("player", "chixiao_court")
	_check(int(court_dragon.get("atk", 0)) == court_atk + 1, "四海龙庭 should buff a dragon by 1 attack")

func _test_manual_discover(data: GameData) -> void:
	var engine := _fresh_engine(data)
	engine.state["player"]["hand"].clear()
	engine.state["player"]["deck"] = ["v4_0_19", "v4_0_24"]
	var chosen := engine._discover("player", 2, [], "观星童子")
	_check(not Dictionary(engine.state["pending_choice"]).is_empty(), "player discover should create a pending choice")
	_check(engine.state["player"]["hand"].has(chosen), "auto-picked discover card should be in hand before choice")
	var entries: Array = Array(engine.state["pending_choice"]["entries"])
	var alt_index := 1 if String(entries[0]) == chosen else 0
	var alt := String(entries[alt_index])
	_check(engine.resolve_choice(alt_index), "resolve_choice should accept a valid candidate")
	_check(engine.state["player"]["hand"].has(alt) and not engine.state["player"]["hand"].has(chosen), "manual choice should replace the auto-picked card")
	_check(engine.state["player"]["deck"].has(chosen), "the replaced card should return to the deck")
	_check(Dictionary(engine.state["pending_choice"]).is_empty(), "pending choice should clear after resolving")

	var wrap := _fresh_engine(data)
	wrap.state["player"]["hand"].clear()
	wrap.state["player"]["deck"] = ["v4_0_19", "v4_0_15"]
	wrap._battlecry("player", {"card_id": "v4_0_10", "name": "双卷星临"})
	_check(not Dictionary(wrap.state["pending_choice"]).is_empty(), "双卷星临 should wait for the player's choice")
	_check(String(wrap.state["pending_choice"].get("effect", "")) == "shuangjuan", "双卷星临 should defer its armor effect")
	var wrap_entries: Array = Array(wrap.state["pending_choice"]["entries"])
	var spell_index := -1
	for i in range(wrap_entries.size()):
		if String(wrap_entries[i]) == "v4_0_19":
			spell_index = i
	_check(spell_index >= 0, "双卷星临 candidates should include the spell")
	wrap.resolve_choice(spell_index)
	_check(int(wrap.state["player"]["armor"]) == 1, "choosing a spell for 双卷星临 should grant 1 armor")

func _fresh_engine(data: GameData) -> BattleEngine:
	var preset_data := DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start(
		"qinglan", Array(preset_data["deck"]), "chixiao", Array(preset_data["deck"]), 99,
		Array(preset_data.get("extra", [])), Array(preset_data.get("extra", []))
	)
	engine.state["player"]["mana"] = 10
	engine.state["player"]["max_mana"] = 10
	engine.state["player"]["hand"] = []
	engine.state["player"]["board"] = []
	engine.state["player"]["traps"] = []
	engine.state["player"]["field"] = null
	engine.state["player"]["weapon"] = null
	engine.state["enemy"]["board"] = []
	engine.state["enemy"]["traps"] = []
	engine.state["enemy"]["hp"] = 30
	engine.state["enemy"]["armor"] = 0
	return engine

func _unit(data: GameData, card_id: String, uid: int, side: String = "enemy") -> Dictionary:
	var card_data := data.card(card_id)
	var keywords := Array(card_data.get("keywords", []))
	return {
		"uid": uid,
		"card_id": card_id,
		"name": String(card_data.get("name", card_id)),
		"atk": int(card_data.get("atk", 0)),
		"hp": int(card_data.get("hp", 1)),
		"max_hp": int(card_data.get("hp", 1)),
		"exhausted": false,
		"keywords": keywords,
		"shield": keywords.has("shield"),
		"dead": false,
		"trap_token_used": false,
	}

func _test_card_effects(data: GameData) -> void:
	# 守星护卷：手牌有术法时获得 2 护甲
	var e := _fresh_engine(data)
	e.state["player"]["hand"] = ["v4_0_15", "qinglan_astral"]
	e.play_card("player", 0)
	_check(int(e.state["player"]["armor"]) == 2, "守星护卷 should grant 2 armor with a spell in hand")

	# 天书夜穹：玄门术法费用 -1
	e = _fresh_engine(data)
	e.state["player"]["field"] = {"card_id": "qinglan_night"}
	_check(e.cost_of("player", "yinling") == 1, "天书夜穹 should reduce 引灵符 to 1")
	e.state["player"]["field"] = null
	_check(e.cost_of("player", "yinling") == 2, "引灵符 should cost 2 without the field")

	# 守夜禁制：敌方召唤时破坏
	e = _fresh_engine(data)
	e.state["enemy"]["traps"] = [{"card_id": "qinglan_seal", "set_turn": 0}]
	e.state["player"]["hand"] = ["v4_0_15"]
	e.play_card("player", 0)
	_check(e.state["player"]["board"].is_empty(), "守夜禁制 should destroy the summoned minion")

	# 灵狐少女：每张术法 +1 攻；第二张额外 +1/+1
	e = _fresh_engine(data)
	var fox := _unit(data, "ling_hu", 700, "player")
	e.state["player"]["board"] = [fox]
	e._after_spell("player")
	e._after_spell("player")
	_check(int(fox["atk"]) == 6, "灵狐少女 should be 6 atk after two spells (actual %d)" % int(fox["atk"]))
	_check(int(fox["hp"]) == 6, "灵狐少女 should be 6 hp after its second-spell trigger (actual %d)" % int(fox["hp"]))

	# 裂空符：破坏攻击力 4 以下灵兽
	e = _fresh_engine(data)
	var prey := _unit(data, "v4_0_15", 701, "enemy")
	e.state["enemy"]["board"] = [prey]
	e.state["player"]["hand"] = ["lie_kong"]
	e.play_card("player", 0)
	_check(e.state["enemy"]["board"].is_empty(), "裂空符 should kill the 2/1 minion")

	# 星陨落阵：敌方全体 1 伤
	e = _fresh_engine(data)
	e.state["enemy"]["board"] = [
		_unit(data, "v4_0_15", 710, "enemy"),
		_unit(data, "v4_0_15", 711, "enemy"),
		_unit(data, "v4_0_15", 712, "enemy"),
	]
	e.state["player"]["hand"] = ["v4_0_26"]
	e.play_card("player", 0)
	var all_one := true
	for unit in e.state["enemy"]["board"]:
		all_one = all_one and int(unit["hp"]) == 1
	_check(all_one, "星陨落阵 should deal 1 to all enemy minions")

	# 万象秘境：玄袍 + 灵狐 -> 玄门天师
	e = _fresh_engine(data)
	e.state["player"]["extra"] = ["tian_shi"]
	e.state["player"]["hand"] = ["wan_xiang", "xuan_pao", "ling_hu"]
	e.play_card("player", 0)
	var has_tian_shi := false
	for unit in e.state["player"]["board"]:
		if String(unit["card_id"]) == "tian_shi":
			has_tian_shi = true
	_check(has_tian_shi, "万象秘境 should summon 玄门天师 from the extra deck")
	_check(e.state["player"]["extra"].is_empty(), "玄门天师 should leave the extra deck")

	# 法宝攻击：有守御时不能打脸
	e = _fresh_engine(data)
	var guard := _unit(data, "v4_0_15", 720, "enemy")
	e.state["enemy"]["board"] = [guard]
	e.state["player"]["weapon"] = {"card_id": "qinglan_lamp", "atk": 2, "durability": 3}
	_check(not e.hero_attack("player", "hero"), "weapon attack must not bypass guard")
	_check(e.hero_attack("player", 720), "weapon attack should hit the guard")
	_check(int(guard["hp"]) == 0 or e.state["enemy"]["board"].is_empty(), "weapon should damage/kill the guard")

	# 降临特殊召唤：灵狐少女 / 双卷星临
	e = _fresh_engine(data)
	e.state["player"]["hand"] = ["ling_hu"]
	e.state["player"]["spells_cast_turn"] = 1
	_check(e.can_special_summon("player", 0), "灵狐少女 should be special summonable after a spell")
	_check(e.special_summon("player", 0), "灵狐少女 special summon should succeed")
	_check(e.state["player"]["board"].size() == 1, "灵狐少女 special summon should create a body")

	e = _fresh_engine(data)
	e.state["player"]["hand"] = ["v4_0_10"]
	e.state["player"]["spells_cast_turn"] = 2
	_check(e.can_special_summon("player", 0), "双卷星临 should be special summonable after two spells")
	_check(e.special_summon("player", 0), "双卷星临 special summon should succeed")

	e = _fresh_engine(data)
	e.state["player"]["hand"] = ["ling_hu"]
	e.state["player"]["spells_cast_turn"] = 0
	_check(not e.can_special_summon("player", 0), "灵狐少女 should not be special summonable without a spell")

	# 额外卡：器灵·万象（引灵 + 非引灵）
	e = _fresh_engine(data)
	e.state["player"]["extra"] = ["res_neutral"]
	e.state["player"]["hand"] = ["wan_xiang", "guanxing", "v4_0_15"]
	e.play_card("player", 0)
	var has_res_neutral := false
	for unit in e.state["player"]["board"]:
		if String(unit["card_id"]) == "res_neutral":
			has_res_neutral = true
	_check(has_res_neutral, "万象秘境 should summon 器灵·万象 with tuner + non-tuner")

	# 额外卡：星轨灵枢（共鸣 3）
	e = _fresh_engine(data)
	e.state["player"]["extra"] = ["res_astral"]
	e.state["player"]["hand"] = ["wan_xiang", "guanxing", "v4_0_15", "v4_0_08"]
	e.play_card("player", 0)
	var has_res_astral := false
	for unit in e.state["player"]["board"]:
		if String(unit["card_id"]) == "res_astral":
			has_res_astral = true
	_check(has_res_astral, "万象秘境 should summon 星轨灵枢 with resonance 3")

	# 完整单局不崩溃
	e = _fresh_engine(data)
	for _i in range(30):
		if bool(e.state["game_over"]):
			break
		e.end_turn("player")
		e.ai_take_turn()
	_check(not e.state["log"].is_empty(), "AI game should produce a log")
	_check(int(e.state["turn_count"]) > 0, "AI game should advance turns")
	_check(bool(e.state["game_over"]), "AI-only game should reach a winner")

func _test_activated_effects(data: GameData) -> void:
	var e := _fresh_engine(data)
	var fox := _unit(data, "ling_hu", 800, "player")
	e.state["player"]["board"] = [fox]
	e.state["player"]["spells_cast_turn"] = 1
	_check(e.use_activated("player", 800), "灵狐少女 active should be usable after a spell")
	_check(int(fox["atk"]) == 4 and int(fox["hp"]) == 6, "灵狐少女 active should give +1/+1")
	_check(not e.use_activated("player", 800), "灵狐少女 active should be once per turn")

	e = _fresh_engine(data)
	var master := _unit(data, "zhen_shi", 801, "player")
	e.state["player"]["board"] = [master]
	e.state["player"]["mana"] = 5
	_check(e.use_activated("player", 801), "玄门阵师 active should summon a token")
	_check(e.state["player"]["board"].size() == 2, "玄门阵师 should add one token")
	_check(int(e.state["player"]["mana"]) == 3, "玄门阵师 should cost 2 mana")

	e = _fresh_engine(data)
	e.state["player"]["hand"] = ["qinglan_astral"]
	e.state["enemy"]["hand"] = ["xuan_pao"]
	e.play_card("player", 0)
	var has_xuan_pao := false
	for unit in e.state["enemy"]["board"]:
		if String(unit["card_id"]) == "xuan_pao":
			has_xuan_pao = true
	_check(has_xuan_pao, "玄袍法师 should special summon when the opponent casts a spell")

func _contains_text(items: Array, text: String) -> bool:
	for item in items:
		if String(item).contains(text):
			return true
	return false
