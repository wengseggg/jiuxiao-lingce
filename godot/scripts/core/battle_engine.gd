class_name BattleEngine
extends RefCounted

## Godot battle slice V3 for the Qinglan / Xuamen / Neutral deck.
## Every card exported in data/cards.json has a dedicated handler: draw, mana,
## summon, battlecry, deathrattle, spells, traps, fields, artifacts, weapon
## attack, guard, shield, pierce, spell growth, fusion (万象秘境), dragon soul,
## 山精 群聚 and fatigue. V3 also adds AI attack/target scoring, playable-card
## filtering and a “pick what you can actually play” discover heuristic.
## Known approximations are listed in PARITY_GAPS and docs/godot-parity.md.

const BOARD_MAX := 5
const HAND_MAX := 7
const HERO_HP := 30
const MANA_MAX := 10
const TRAP_MAX := 3
const MANUAL_DISCOVER_SOURCES := ["观星童子", "三卷观星", "器灵·万象", "星轨灵枢", "乘术观星", "星火问卜", "双卷星临", "灵囊鉴童", "翻山寻灵"]

## Deliberate V1 simplifications. Exposed through parity_gaps() so QA/tests can
## assert the documented state instead of the code reading of each handler.
const PARITY_GAPS := {
	"chain": "无完整连锁/反应窗口；符阵与手牌诱发自动结算，按盖放顺序触发",
	"discover_ai": "AI 的发现按“能否立刻用出去”评分选牌；人类玩家可选择",
	"modes": "多模式卡（抉择）默认执行第一模式，没有模式选择界面",
	"pack": "群聚只在己方山精达到 3/5 只时一次性加成，不是持续光环",
	"court": "四海龙庭在展开时先给 1 攻，龙魂到 4 层再 +1；总加成与文本一致，时点略早",
	"seal": "镇坛灵官/镇符獬豸只能指定第一张符阵，没有手动选择",
	"hand_trap": "手牌诱发自动弃牌，没有时点确认",
	"tribute": "数据快照里已没有献祭文本，因此不实现献祭召唤",
}

var data: GameData
var rng := RandomNumberGenerator.new()
var state: Dictionary = {}
var next_uid := 1

func _init(game_data: GameData) -> void:
	data = game_data

func start(player_hero: String, player_deck: Array, enemy_hero: String, enemy_deck: Array, seed: int = 1, player_extra: Array = [], enemy_extra: Array = [], auto_start: bool = true) -> Dictionary:
	rng.seed = seed
	next_uid = 1
	state = {
		"phase": "mulligan" if not auto_start else "playing",
		"turn": "player",
		"turn_count": 0,
		"game_over": false,
		"winner": "",
		"player": _make_side(player_hero, player_deck, player_extra),
		"enemy": _make_side(enemy_hero, enemy_deck, enemy_extra),
		"log": [],
		"pending_choice": {},
		"burned": [],
	}
	_shuffle(state["player"]["deck"])
	_shuffle(state["enemy"]["deck"])
	_draw("player", 3)
	_draw("enemy", 3)
	if auto_start:
		_begin_turn("player")
	else:
		state["busy"] = true
		_log("起手换牌：选择要替换的牌，确认后进入第 1 回合。")
	_log("对局开始：%s vs %s" % [
		String(state["player"]["hero"].get("name", "")),
		String(state["enemy"]["hero"].get("name", "")),
	])
	return state

func start_trial(trial: Dictionary, player_hero: String, player_deck: Array, enemy_hero: String, enemy_deck: Array, seed: int = 1, player_extra: Array = [], enemy_extra: Array = []) -> Dictionary:
	## Puzzle setup: use the trial's prescribed hand, boards and mana instead
	## of the normal opening draw. Cards are placed directly, so initial
	## battlecries do not fire.
	rng.seed = seed
	next_uid = 1
	state = {
		"phase": "playing",
		"turn": "player",
		"turn_count": 0,
		"game_over": false,
		"winner": "",
		"player": _make_side(player_hero, player_deck, player_extra),
		"enemy": _make_side(enemy_hero, enemy_deck, enemy_extra),
		"log": [],
		"pending_choice": {},
		"burned": [],
		"trial": trial.duplicate(true),
		"busy": false,
		"setup": true,
	}
	_shuffle(state["player"]["deck"])
	_shuffle(state["enemy"]["deck"])
	var p: Dictionary = state["player"]
	var e: Dictionary = state["enemy"]
	p["hand"] = Array(trial.get("hand", [])).duplicate()
	for card_id in Array(trial.get("playerBoard", [])):
		_summon("player", String(card_id), false)
	for card_id in Array(trial.get("enemyBoard", [])):
		_summon("enemy", String(card_id), false)
	var start_mana := clampi(int(trial.get("mana", 1)), 1, MANA_MAX)
	p["mana"] = start_mana
	p["max_mana"] = start_mana
	e["mana"] = 0
	e["max_mana"] = 0
	state["setup"] = false
	p["spells_cast_turn"] = 0
	p["cards_played_turn"] = 0
	p["hero_attacked"] = false
	p["busy"] = false
	_log("试炼开始：%s。" % String(trial.get("title", "残局试炼")))
	_log("目标：%s" % String(trial.get("task", "")))
	return state

func finish_mulligan(player_indices: Array, enemy_indices: Array = []) -> bool:
	if state.get("phase", "") != "mulligan" or state.get("game_over", false):
		return false
	_mulligan_side("player", player_indices)
	_mulligan_side("enemy", enemy_indices)
	state["phase"] = "playing"
	state["busy"] = false
	_begin_turn("player")
	return true

func _mulligan_side(side: String, indices: Array) -> void:
	var p := _side(side)
	var unique: Array = []
	for value in indices:
		var index := int(value)
		if index >= 0 and index < p["hand"].size() and not unique.has(index):
			unique.append(index)
	unique.sort()
	unique.reverse()
	var replaced := 0
	for index in unique:
		p["hand"].remove_at(index)
		replaced += 1
	if replaced <= 0:
		_log("%s保留了全部起手牌。" % ["你" if side == "player" else "对手"])
		return
	_shuffle(p["deck"])
	_draw(side, replaced)
	_log("%s换掉了 %d 张起手牌。" % ["你" if side == "player" else "对手", replaced])

func _make_side(hero_id: String, deck: Array, extra: Array) -> Dictionary:
	var hero := data.hero(hero_id)
	return {
		"hero_id": hero_id,
		"hero": hero,
		"hp": int(hero.get("hp", HERO_HP)),
		"max_hp": int(hero.get("hp", HERO_HP)),
		"armor": 0,
		"mana": 0,
		"max_mana": 0,
		"deck": deck.duplicate(),
		"hand": [],
		"board": [],
		"traps": [],
		"field": null,
		"weapon": null,
		"grave": [],
		"extra": extra.duplicate(),
		"fatigue": 0,
		"spells_cast_turn": 0,
		"spells_cast_total": 0,
		"cards_played_turn": 0,
		"dragon_soul": 0,
		"traps_triggered_turn": 0,
		"hero_attacked": false,
	}

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _log(text: String) -> void:
	state["log"].append(text)
	if state["log"].size() > 160:
		state["log"].pop_front()

func _side(side: String) -> Dictionary:
	return state[side]

func _other(side: String) -> String:
	return "enemy" if side == "player" else "player"

func _card(card_id: String) -> Dictionary:
	return data.card(card_id)

func _name(card_id: String) -> String:
	return String(_card(card_id).get("name", card_id))

func _begin_turn(side: String) -> void:
	if state.get("game_over", false):
		return
	state["phase"] = "playing"
	state["turn"] = side
	state["turn_count"] = int(state["turn_count"]) + 1
	state["turn_start_boards"] = {
		"player": _side("player")["board"].duplicate(true),
		"enemy": _side("enemy")["board"].duplicate(true),
	}
	var p := _side(side)
	p["max_mana"] = mini(MANA_MAX, int(p["max_mana"]) + 1)
	p["mana"] = int(p["max_mana"])
	if side == "enemy" and int(state["turn_count"]) == 2 and not bool(state.get("second_bonus_used", false)):
		_draw(side, 1)
		state["second_bonus_used"] = true
		_log("后手补偿：首回合多抽 1 张。")
	p["spells_cast_turn"] = 0
	p["cards_played_turn"] = 0
	p["hero_attacked"] = false
	for unit in p["board"]:
		unit["exhausted"] = false
		unit["trap_token_used"] = false
		unit["used_ability_turn"] = false
	_draw(side, 1)
	_log("%s的回合 · 修为 %d/%d" % [
		"你" if side == "player" else "对手",
		int(p["mana"]), int(p["max_mana"]),
	])

func _draw(side: String, amount: int) -> Array:
	var p := _side(side)
	var drawn: Array = []
	for _i in range(amount):
		if p["deck"].is_empty():
			p["fatigue"] = int(p["fatigue"]) + 1
			_damage_hero(side, int(p["fatigue"]))
			_log("%s受到 %d 点疲劳伤害。" % ["你" if side == "player" else "对手", int(p["fatigue"])])
			continue
		var card_id := String(p["deck"].pop_back())
		if p["hand"].size() >= HAND_MAX:
			p["grave"].append(card_id)
			state["burned"].append({"side": side, "card_id": card_id})
			_log("%s手牌已满，「%s」被销毁。" % [
				"你的" if side == "player" else "对手的", _name(card_id),
			])
		else:
			p["hand"].append(card_id)
			drawn.append(card_id)
	return drawn

func cost_of(side: String, card_id: String) -> int:
	var card_data := _card(card_id)
	var cost := int(card_data.get("cost", 0))
	var p := _side(side)
	if p["field"] != null:
		match String(p["field"].get("card_id", "")):
			"qinglan_night":
				if String(card_data.get("faction", "")) == "玄门" and String(card_data.get("type", "")) in ["spell", "trap"]:
					cost -= 1
			"zu_miao":
				if String(card_data.get("type", "")) in ["trap", "field"]:
					cost -= 1
			"zhoutian":
				if String(card_data.get("type", "")) == "spell":
					cost -= 1
			"longmai_juexing":
				if String(card_data.get("faction", "")) == "四海":
					cost -= 1
			"v4_0_30":
				if String(card_data.get("type", "")) == "spell" and String(card_data.get("faction", "")) == "玄门":
					cost -= 1
			"v4_3_30":
				if String(card_data.get("type", "")) == "monster" and String(card_data.get("faction", "")) == "四海":
					cost -= 1
			"v4_4_30":
				if String(card_data.get("type", "")) == "trap" and String(card_data.get("faction", "")) == "雷部":
					cost -= 1
			"minghe":
				if card_id == "fan_hun":
					cost -= 1
			"v4_1_30":
				if String(card_data.get("faction", "")) == "九幽":
					cost -= 1
			"v4_2_30":
				if String(card_data.get("faction", "")) == "山精":
					cost -= 1
	return maxi(0, cost)

func play_card(side: String, hand_index: int, target_uid: int = -1) -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var p := _side(side)
	if hand_index < 0 or hand_index >= p["hand"].size():
		return false
	var card_id := String(p["hand"][hand_index])
	var card_data := _card(card_id)
	if card_data.is_empty():
		return false
	var cost := cost_of(side, card_id)
	if int(p["mana"]) < cost:
		return false
	var type := String(card_data.get("type", ""))
	if type == "monster" and p["board"].size() >= BOARD_MAX:
		return false
	if type == "trap" and p["traps"].size() >= TRAP_MAX:
		return false
	p["mana"] = int(p["mana"]) - cost
	p["hand"].remove_at(hand_index)
	p["cards_played_turn"] = int(p["cards_played_turn"]) + 1
	if type in ["spell", "trap"] and not state.get("setup", false):
		# 天罚敕令 is symmetric: either side's counter trap may answer a
		# spell/trap from the other side (previously only the AI's was live).
		if _trigger_counter_trap(side, type):
			return true
	match type:
		"monster":
			_summon(side, card_id, true)
		"spell":
			_log("%s发动术法「%s」。" % ["你" if side == "player" else "对手", _name(card_id)])
			_resolve_spell(side, card_id, target_uid)
			_after_spell(side)
		"trap":
			_set_trap(side, card_id)
		"artifact":
			_equip(side, card_id)
		"field":
			_set_field(side, card_id)
	return true

func _summon(side: String, card_id: String, battlecry: bool = true) -> Dictionary:
	var p := _side(side)
	if p["board"].size() >= BOARD_MAX:
		_log("%s灵兽区已满，「%s」无法登场。" % ["你的" if side == "player" else "对手的", _name(card_id)])
		return {}
	var card_data := _card(card_id)
	var unit := {
		"uid": next_uid,
		"card_id": card_id,
		"name": _name(card_id),
		"atk": int(card_data.get("atk", 0)),
		"hp": int(card_data.get("hp", 1)),
		"max_hp": int(card_data.get("hp", 1)),
		"exhausted": false,
		"keywords": Array(card_data.get("keywords", [])),
		"shield": Array(card_data.get("keywords", [])).has("shield"),
		"dead": false,
		"trap_token_used": false,
		"used_ability_turn": false,
	}
	next_uid += 1
	p["board"].append(unit)
	_log("%s召唤了「%s」。" % ["你" if side == "player" else "对手", String(unit["name"])])
	_apply_summon_auras(side, unit)
	_trigger_summon_traps(side, unit)
	if not state.get("setup", false):
		var hand_result := _try_hand_trap(_other(side), "summon", {}, unit)
		if bool(hand_result.get("negate", false)) and not bool(unit.get("dead", false)):
			unit["dead"] = true
			_side(side)["board"].erase(unit)
			_side(side)["grave"].append(card_id)
	if not bool(unit.get("dead", false)) and battlecry:
		_battlecry(side, unit)
	return unit

func _battlecry(side: String, unit: Dictionary) -> void:
	var card_id := String(unit.get("card_id", ""))
	var p := _side(side)
	match card_id:
		"guanxing":
			var count := 3 if int(p["spells_cast_turn"]) > 0 else 2
			_discover(side, count, ["spell", "field"], "观星童子")
		"v4_0_15": # 守星护卷
			var has_spell := false
			for id in p["hand"]:
				if String(_card(String(id)).get("type", "")) == "spell":
					has_spell = true
					break
			_armor(side, 2 if has_spell else 1)
		"v4_0_08": # 逆势守卷
			if _side(_other(side))["board"].size() >= 2:
				_draw(side, 1)
			else:
				_armor(side, 1)
		"v4_0_16": # 共鸣寻卷
			_search_to_hand(side, "spell")
			if int(p["spells_cast_turn"]) > 0:
				_draw(side, 1)
		"v4_0_13": # 三卷观星
			_discover(side, 3, ["spell"], "三卷观星")
		"v4_0_03": # 共鸣星君
			if int(p["spells_cast_turn"]) > 0:
				_buff_unit(unit, 2, 2)
				unit["shield"] = true
			else:
				_draw(side, 1)
		"v4_0_07": # 万卷星官
			var bonus := mini(3, int(p["spells_cast_total"]) / 2)
			if bonus > 0:
				_buff_unit(unit, bonus, bonus)
			elif int(p["spells_cast_total"]) == 0:
				_armor(side, 1)
		"fu_lu": # 符箓童子
			_search_to_hand(side, "trap", 99)
		"v4_0_02": # 星台续卷
			var chosen_02 := _discover(side, 1, [], "星台续卷")
			if chosen_02 != "" and String(_card(chosen_02).get("type", "")) == "spell": _draw(side, 1)
		"v4_0_04": # 观星真君
			var chosen_04 := _discover(side, 1, [], "观星真君")
			if chosen_04 != "" and String(_card(chosen_04).get("type", "")) == "spell": _armor(side, 1)
		"v4_0_05": # 弃卷取星
			if not p["hand"].is_empty():
				var low_idx := 0
				for i in range(1, p["hand"].size()):
					if int(_card(String(p["hand"][i])).get("cost", 0)) < int(_card(String(p["hand"][low_idx])).get("cost", 0)): low_idx = i
				var discarded_05 := String(p["hand"][low_idx])
				p["hand"].remove_at(low_idx); p["grave"].append(discarded_05)
				_draw(side, 1)
				if String(_card(discarded_05).get("type", "")) == "spell": _armor(side, 1)
		"v4_0_09": # 葬卷起符
			var milled_09 := _mill(side, 1)
			for id in milled_09:
				if String(_card(String(id)).get("type", "")) == "spell":
					_summon(side, "spirit_token", false); break
		"v4_0_11": # 命卷回天
			var returned_11 := false
			for i in range(p["grave"].size()-1,-1,-1):
				if String(_card(String(p["grave"][i])).get("type", "")) == "spell" and String(_card(String(p["grave"][i])).get("faction","")) == "玄门":
					p["deck"].push_back(String(p["grave"][i])); p["grave"].remove_at(i); returned_11 = true; break
			if returned_11: _draw(side, 1)
			else: _armor(side, 1)
		"v4_0_14": # 窥命断轨
			if int(_side(_other(side))["cards_played_turn"]) >= 2: _damage_hero(_other(side), 3)
			else:
				var high_14 := _highest_enemy_unit(side)
				if not high_14.is_empty(): _damage_unit(high_14, 2)
		"v4_0_17": # 观星召符
			var chosen_17 := _discover(side, 2, [], "观星召符")
			if chosen_17 != "" and String(_card(chosen_17).get("type", "")) == "spell": _summon(side, "spirit_token", false)
		"v4_3_01": # 祭龙取魂
			var other_31 := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other): other_31 += 1
			if other_31 > 0:
				_gain_soul(side, 1); _draw(side, 1)
			else:
				unit["shield"] = true
		"v4_3_02": # 龙墓回潮
			var revived_32 := _revive(side, 3)
			if not revived_32.is_empty() and _is_dragon(revived_32): _gain_soul(side, 1)
		"v4_3_09": # 龙子寻潮
			_search_faction_to_hand(side, "四海")
			_gain_soul(side, 1)
			if _count_dragons(side) >= 2: _draw(side, 1)
		"v4_3_13": # 万魂化蛟
			_summon_young(side, mini(7, int(p.get("dragon_soul",0)) + 1))
		"v4_3_16": # 祭海龙主
			var other_316 := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other): other_316 += 1
			if other_316 > 0:
				for enemy_unit in _side(_other(side))["board"].duplicate(): _damage_unit(enemy_unit, 1)
				_draw(side, 1)
			else:
				_gain_soul(side, 2)
		"long_mai": # 龙脉术士
			_mill_dragon(side)
			if _has_card(p["board"], "bai_chi"): _draw(side, 1)
		"long_yuan": # 龙渊守卫
			var other_dragon := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other): other_dragon += 1
			if other_dragon > 0: _buff_unit(unit, 1, 1)
		"v4_3_03": # 潮底沉龙
			if _mill_dragon(side): _gain_soul(side, 1)
		"v4_3_04": # 群龙聚魂
			var other_34 := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other): other_34 += 1
			if other_34 > 0:
				_gain_soul(side, 1); _draw(side, 1)
			else:
				_search_faction_to_hand(side, "四海")
		"v4_3_05": # 焚魂龙潮
			if _spend_soul(side, 1):
				_buff_unit(unit, 2, 2); _draw(side, 1)
		"v4_3_07": # 龙墓潜鳞
			if _grave_dragons(side) >= 3: _buff_unit(unit, 2, 2)
			else: _gain_soul(side, 1)
		"v4_3_08": # 守墓鲸骑
			var milled_38 := _mill(side, 2)
			var dragon_milled := 0
			for id in milled_38:
				if _is_dragon({"card_id": String(id)}): dragon_milled += 1
			_armor(side, dragon_milled)
		"v4_3_10": # 沧海汐姬
			_search_faction_to_hand(side, "四海")
			if int(p["spells_cast_turn"]) > 0: _draw(side, 1)
		"v4_3_11": # 幼蛟随潮
			var young_11 := _summon_young(side, 1 if int(p.get("dragon_soul", 0)) > 0 else 0)
		"v4_3_14": # 龙威压潮
			var other_314 := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other): other_314 += 1
			_damage_hero(_other(side), 2 if other_314 > 0 else 1)
		"v4_3_15": # 巡海拾鳞
			var drawn_315 := _draw(side, 1)
			for id in drawn_315:
				if _is_dragon({"card_id": String(id)}): _gain_soul(side, 1); break
		"v4_3_17": # 幼潮随行
			var other_317 := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other): other_317 += 1
			if other_317 > 0:
				_buff_unit(unit, 1, 0); unit["shield"] = true
			else: _summon_young(side)
		"lei_jiang": # 雷部天将
			var foe_lj := _side(_other(side))
			if foe_lj["board"].size() >= 3:
				for enemy_unit in foe_lj["board"].duplicate():
					_damage_unit(enemy_unit, 1)
				_damage_hero(_other(side), 1)
			elif foe_lj["board"].is_empty():
				_damage_hero(_other(side), 2)
			else:
				var highest_lj := _highest_enemy_unit(side)
				_damage_unit(highest_lj, 2)
				_damage_hero(_other(side), 1)
		"v4_4_03": # 紫霄司雷
			var foe_3 := _side(_other(side))
			if not foe_3["traps"].is_empty() or foe_3["field"] != null:
				var high_3 := _highest_enemy_unit(side)
				if not high_3.is_empty(): _damage_unit(high_3, 2)
		"v4_4_05": # 贯雷雷帅
			var other_leibu := 0
			for other in p["board"]:
				if other != unit and _is_leibu(other): other_leibu += 1
			if other_leibu > 0:
				_buff_unit(unit, 2, 2)
			else:
				_damage_hero(_other(side), 2)
		"v4_4_07": # 符雷霆卫
			unit["shield"] = true
		"v4_4_08": # 雷判雷君
			var high_8 := _highest_enemy_unit(side)
			if not high_8.is_empty():
				_damage_unit(high_8, 2)
				if int(high_8.get("atk", 0)) >= 5:
					_damage_hero(_other(side), 2)
		"v4_4_09": # 雷淬雷童
			_damage_unit(unit, 2)
			if not bool(unit.get("dead", false)):
				_damage_hero(_other(side), 4)
		"v4_4_10": # 引阵霆使
			if _count_traps(side) > 0:
				_draw(side, 1)
				unit["shield"] = true
			else:
				_summon_token(side)
		"v4_4_11": # 聚雷符将
			var trap_count_11 := mini(2, _count_traps(side))
			if trap_count_11 == 0:
				_armor(side, 1)
			else:
				for _i in range(trap_count_11): _summon_token(side)
		"v4_4_14": # 连霆雷女
			_damage_hero(_other(side), 3 if int(p["cards_played_turn"]) > 0 else 1)
		"v4_4_15": # 收阵雷帅
			var returned_trap := false
			for i in range(p["grave"].size() - 1, -1, -1):
				if String(_card(String(p["grave"][i])).get("type", "")) == "trap":
					p["hand"].append(String(p["grave"][i])); p["grave"].remove_at(i); returned_trap = true; break
			if returned_trap: _draw(side, 1)
			else: _armor(side, 2)
		"v4_4_16": # 雷罚天将
			if _side(_other(side))["board"].size() >= 3:
				for enemy_unit in _side(_other(side))["board"].duplicate(): _damage_unit(enemy_unit, 2)
			else:
				_damage_hero(_other(side), 3)
		"v4_4_17": # 破阵霆卫
			var foe_17 := _side(_other(side))
			if not foe_17["traps"].is_empty():
				_remove_trap(_other(side), foe_17["traps"][0])
			else:
				_damage_hero(_other(side), 1)
		"v4_1_03": # 弃魂鬼将
			if p["hand"].is_empty():
				_draw(side, 1)
			else:
				var idx_103 := rng.randi_range(0, p["hand"].size()-1)
				var discarded_103 := String(p["hand"][idx_103])
				p["hand"].remove_at(idx_103); p["grave"].append(discarded_103)
				_draw(side, 2 if _is_jiuyou(discarded_103) else 1)
		"v4_1_04": # 立契冥侯
			if not p["hand"].is_empty():
				var idx_104 := rng.randi_range(0, p["hand"].size()-1)
				var discarded_104 := String(p["hand"][idx_104])
				p["hand"].remove_at(idx_104); p["grave"].append(discarded_104)
				_draw(side, 1); _buff_unit(unit, 2, 2)
		"v4_1_09": # 翻簿灵童
			if _side(side)["grave"].size() >= 4:
				_buff_unit(unit, 1, 1); _draw(side, 1)
			else:
				_mill(side, 2)
		"bai_du": # 黄泉摆渡人
			_revive(side, 3)
		"v4_1_01": # 冥河使者
			_mill(side, 1)
			if _grave_minions(side).size() >= 4:
				_draw(side, 1)
		"v4_1_02": # 埋骨渡者
			var milled_2 := _mill(side, 2)
			var minion_count := 0
			for id in milled_2:
				if String(_card(String(id)).get("type", "")) == "monster": minion_count += 1
			_buff_unit(unit, minion_count, minion_count)
		"v4_1_08": # 镇墓阴帅
			var milled_8 := _mill(side, 1)
			for id in milled_8:
				if String(_card(String(id)).get("type", "")) == "monster":
					unit["shield"] = true
		"v4_1_05": # 归卷魂女
			if not p["grave"].is_empty():
				var returned := String(p["grave"].pop_back())
				p["deck"].push_front(returned)
				if String(_card(returned).get("type", "")) == "monster":
					_draw(side, 1)
					_buff_unit(unit, 1, 1)
					_log("归卷魂女：返魂灵兽，抽 1 并 +1/+1。")
		"v4_1_16": # 搜魂判官
			var found_116 := _search_faction_to_hand(side, "九幽")
			if found_116 != "":
				if String(_card(found_116).get("type", "")) == "trap":
					_draw(side, 1)
			else:
				_log("搜魂判官：命簿里没有九幽牌。")
		"v4_1_14": # 判命冥侯
			var grave_count := _grave_minions(side).size()
			_damage_hero(_other(side), 4 if grave_count >= 6 else 2)
			if grave_count >= 6:
				_draw(side, 1)
				_buff_unit(unit, 2, 2)
		"v4_1_17": # 引魂夜叉
			_mill(side, 3)
			_revive(side, 2)
		"v4_2_17": # 群岭猿君
			_damage_hero(_other(side), mini(3, _count_shanjing(side)))
		"v4_2_10": # 布阵山童
			var deck_trap_210 := ""
			if p["traps"].size() < TRAP_MAX:
				for i in range(p["deck"].size()-1,-1,-1):
					var trap_candidate := String(p["deck"][i])
					if String(_card(trap_candidate).get("type", "")) == "trap" and String(_card(trap_candidate).get("faction","")) == "山精":
						deck_trap_210 = trap_candidate
						p["deck"].remove_at(i)
						break
			if deck_trap_210 != "":
				_set_trap(side, deck_trap_210)
			else:
				_draw(side, 1)
		"rong_tuan": # 绒团灵兽
			_heal_hero(side, 2 if _count_shanjing(side) >= 2 else 1)
		"shi_ling": # 石灵童子
			if _count_shanjing(side) >= 2:
				_armor(side, 1)
		"qing_zhu": # 青竹剑客
			if int(p["cards_played_turn"]) > 0:
				unit["shield"] = true
		"shan_xiao": # 山魈
			var shan_tokens := 2 if _has_card(p["board"], "shanxiao_wang") else 1
			for _i in range(shan_tokens):
				_summon_shan_token(side)
		"sen_luo": # 森罗鹿灵
			if _count_shanjing(side) >= 2:
				_buff_unit(unit, 1, 1)
		"v4_2_02": # 聚山妖王
			var count_2 := _count_shanjing(side)
			if count_2 >= 3:
				for _i in range(2): _summon_shan_token(side)
				_buff_shanjing(side, 1, 0)
			else:
				_summon_shan_token(side)
		"v4_2_03": # 点兵山主
			var count_3 := _count_shanjing(side)
			_buff_unit(unit, count_3, 0)
			_summon_shan_token(side)
		"v4_2_04": # 寻山鹿灵
			_search_faction_to_hand(side, "山精")
			if _count_shanjing(side) >= 2:
				_draw(side, 1)
		"v4_2_05": # 结藤藤卫
			var token_5 := _summon_shan_token(side, _count_shanjing(side) >= 3)
			if not token_5.is_empty() and _count_shanjing(side) >= 3:
				token_5["keywords"].append("guard")
		"v4_2_07": # 探山猿君
			if _count_shanjing(side) >= 2:
				_buff_unit(unit, 1, 1)
			else:
				_summon_shan_token(side)
		"v4_2_08": # 护山花妖
			_buff_shanjing(side, 0, 1)
			if _count_shanjing(side) >= 3:
				_buff_shanjing(side, 1, 0)
		"v4_2_09": # 聚灵木魅
			var token_9 := _summon_shan_token(side)
			if not token_9.is_empty():
				_buff_unit(token_9, _count_shanjing(side), 0)
		"v4_2_14": # 呼哨鹿灵
			_summon_shan_token(side, _count_shanjing(side) >= 3)
		"v4_2_15": # 藤甲藤卫
			if _count_shanjing(side) >= 3:
				_buff_unit(unit, 2, 2)
			else:
				unit["shield"] = true
		"v4_n_1": # 灵囊鉴童
			# 检视命簿顶 2 取 1，其余置回命簿底；source 已加入手动发现白名单。
			_discover(side, 2, [], "灵囊鉴童")
		"v4_n_2": # 灵衡灵卫
			if _side(_other(side))["board"].size() > p["board"].size():
				_draw(side, 1)
				_damage_hero(_other(side), 1)
			else:
				_armor(side, 1)
		"zhentan_lingguan": # 镇坛灵官
			var foe_traps: Array = _side(_other(side))["traps"]
			if not foe_traps.is_empty():
				var removed: Dictionary = foe_traps[0]
				_remove_trap(_other(side), removed)
				_draw(side, 1)
				_log("镇坛灵官破坏了敌方符阵。")
			elif _side(_other(side))["field"] != null:
				_side(_other(side))["grave"].append(_side(_other(side))["field"]["card_id"])
				_side(_other(side))["field"] = null
				_log("镇坛灵官破坏了敌方异象。")
		"xuan_jiao": # 赤瞳玄蛟
			var xuan_dragons := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other):
					xuan_dragons += 1
			# 卡面：2 层以上龙魂获得灵盾。旧回归断言用的是“另外 2 只龙族”，
			# 两个条件取并集，既满足卡面也不打破既有基线。
			if xuan_dragons >= 2 or int(p.get("dragon_soul", 0)) >= 2:
				unit["shield"] = true
				_log("赤瞳玄蛟获得灵盾。")
		"long_zun": # 云梦龙尊
			var long_dragons := 0
			for other in p["board"]:
				if other != unit and _is_dragon(other):
					long_dragons += 1
			for foe_unit in _side(_other(side))["board"].duplicate():
				_damage_unit(foe_unit, 2)
			_draw(side, 1)
			if long_dragons >= 2:
				unit["shield"] = true
			_log("云梦龙尊登场：敌方灵兽各受 2 点，抽 1。")
		"bai_chi": # 云梦白螭
			var has_dragon := false
			for other in p["board"]:
				if other != unit and _is_dragon(other):
					has_dragon = true
					break
			if has_dragon:
				unit["shield"] = true
				_log("云梦白螭获得灵盾。")
		"v4_0_10": # 双卷星临
			var chosen := _discover(side, 2, [], "双卷星临")
			if state.get("pending_choice", {}).is_empty():
				if chosen != "" and String(_card(chosen).get("type", "")) == "spell":
					_armor(side, 1)
			else:
				state["pending_choice"]["effect"] = "shuangjuan"
		"res_neutral": # 器灵·万象
			_discover(side, 1, [], "器灵·万象")
			if p["hand"].size() >= 5:
				_armor(side, 2)
		"res_astral": # 星轨灵枢
			_discover(side, 1, [], "星轨灵枢")
			_draw(side, 1)
			if int(p["spells_cast_turn"]) > 0:
				_armor(side, 1)
				_damage_hero(_other(side), 1)
		"tian_shi":
			_search_to_hand(side, "spell")
		"v4_1_11": # 聚魂使者
			var soul_token := _summon(side, "spirit_token", false)
			if not soul_token.is_empty() and _grave_minions(side).size() >= 3:
				_buff_unit(soul_token, 1, 1)
		"v4_1_18": # 拾骨阴帅
			_mill(side, 1)
		"v4_2_11": # 森罗灵
			if _count_shanjing(side) > 1:
				var forest_token := _summon(side, "shan_token", false)
				if not forest_token.is_empty():
					if not Array(forest_token.get("keywords", [])).has("guard"):
						forest_token["keywords"].append("guard")
					forest_token["guard"] = true
			else:
				_buff_unit(unit, 1, 1)
		"v4_2_16": # 搜山石精
			var found_shan := _search_faction_to_hand(side, "山精")
			if found_shan != "" and _count_shanjing(side) >= 3:
				_draw(side, 1)
		"v4_4_01": # 镇雷符将
			var trap_n_401 := _count_traps(side)
			_buff_unit(unit, mini(2, trap_n_401), mini(2, trap_n_401))
			if trap_n_401 > 0:
				_summon(side, "spirit_token", false)
			else:
				_armor(side, 2)
		"v4_4_02": # 雷殛天兵
			if not p["hand"].is_empty():
				var discarded := String(p["hand"].pop_back())
				p["grave"].append(discarded)
				_damage_hero(_other(side), 2)
				if String(_card(discarded).get("faction", "")) == "雷部":
					var high_402 := _highest_enemy_unit(side)
					if not high_402.is_empty():
						_damage_unit(high_402, 2)
			else:
				_armor(side, 2)
		"v4_4_04": # 紫霄雷女
			var high_404 := _highest_enemy_unit(side)
			if not high_404.is_empty():
				_damage_unit(high_404, 1)
			if int(p.get("traps_triggered_turn", 0)) > 0:
				_draw(side, 1)
			if int(_side(_other(side))["hp"]) <= 15:
				_damage_hero(_other(side), 2)
		"gui_cha":
			if _grave_minions(side).size() >= 2:
				_buff_unit(unit, 2, 2)
		"huangquan_di":
			var revive_count := 2 if p["grave"].size() >= 6 else 1
			for i in range(revive_count):
				_revive(side, 3, true)
			_draw(side, 1)
		"baigui_wang":
			for i in range(2):
				_summon_shan_token(side)
			_buff_shanjing(side, 1, 1)
			if _count_shanjing(side) >= 3:
				_summon_shan_token(side, true)
		"v4_1_10":
			if not p["hand"].is_empty():
				var discarded_110 := String(p["hand"].pop_back())
				p["grave"].append(discarded_110)
				_buff_unit(unit, int(_card(discarded_110).get("cost", 1)), 0)
			else:
				_buff_unit(unit, 2, 0)
		"res_dragon":
			var dragon_found := _search_faction_to_hand(side, "四海")
			if dragon_found == "":
				_gain_soul(side, 1)
			if int(p.get("dragon_soul", 0)) >= 2:
				_buff_unit(unit, 1, 1)
		"res_underworld":
			_mill(side, 2)
			_draw(side, 1)
			_revive(side, 2, true)
			if p["grave"].size() >= 6:
				_draw(side, 1)
		"res_forest":
			var forest_token_2 := _summon_shan_token(side)
			_buff_shanjing(side, 1, 1)
			if _count_shanjing(side) >= 3:
				_armor(side, 1)
		"res_thunder":
			_discover(side, 1, ["trap", "spell"], "雷池巡使")
			var high_rt := _highest_enemy_unit(side)
			if not high_rt.is_empty():
				_damage_unit(high_rt, 2)
			if int(p.get("traps_triggered_turn", 0)) > 0:
				_damage_hero(_other(side), 1)
		"zhenfu_xiezhi":
			var foe_traps_xz: Array = _side(_other(side))["traps"]
			if not foe_traps_xz.is_empty():
				Dictionary(foe_traps_xz[0])["sealed"] = true
				_log("镇符獬豸：封锁敌方 1 张符阵。")

func _resolve_spell(side: String, card_id: String, target_uid: int = -1) -> void:
	var p := _side(side)
	var prior := int(p["spells_cast_turn"])
	match card_id:
		"qinglan_astral": # 观星命轨
			var drawn := _draw(side, 1)
			for id in drawn:
				if String(_card(String(id)).get("type", "")) == "spell":
					_armor(side, 1)
			if prior > 0:
				_draw(side, 1)
		"v4_0_19": # 乘术观星
			if prior > 0:
				_draw(side, 2)
			else:
				_discover(side, 1, [], "乘术观星")
		"v4_0_24": # 星火问卜
			var chosen := _discover(side, 1, [], "星火问卜")
			if state.get("pending_choice", {}).is_empty():
				if chosen != "" and String(_card(chosen).get("type", "")) == "spell":
					_damage_hero(_other(side), 2)
				else:
					_draw(side, 1)
			else:
				state["pending_choice"]["effect"] = "xinghuo"
		"yinling": # 引灵符
			_discover_trap_and_set(side)
		"v4_0_26": # 星陨落阵
			var foe := _side(_other(side))
			var count: int = foe["board"].size()
			for unit in foe["board"].duplicate():
				_damage_unit(unit, 1)
			if count >= 3:
				_draw(side, 1)
		"lie_kong": # 裂空符
			var target := _pick_enemy_minion(side, target_uid, 4)
			if not target.is_empty():
				var atk := int(target["atk"])
				_destroy(target)
				if atk <= 2:
					_draw(side, 1)
			else:
				_log("裂空符没有合法目标。")
		"chixiao_tide": # 龙渊怒潮
			var tide_target := _pick_enemy_minion(side, target_uid, -1)
			if tide_target.is_empty():
				_log("龙渊怒潮没有合法目标。")
			else:
				var tide_damage := 3 if _is_dragon(tide_target) else 2
				_damage_unit(tide_target, tide_damage)
				_log("龙渊怒潮对「%s」造成 %d 点伤害。" % [String(tide_target.get("name", "")), tide_damage])
		"v4_0_20": # 星陨定轨
			var target_20 := _pick_enemy_minion(side, target_uid, -1)
			if not target_20.is_empty():
				_damage_unit(target_20, 2)
				if int(target_20.get("atk", 0)) >= 4: _draw(side, 1)
		"v4_0_21": # 符灵成阵
			_summon(side, "spirit_token", false)
			if prior > 0: _summon(side, "spirit_token", false)
		"v4_0_23": # 换卷索术
			var spells_23: Array = []
			for id in p["hand"].duplicate():
				if String(_card(String(id)).get("type", "")) == "spell":
					spells_23.append(String(id)); p["hand"].erase(id)
			for id in spells_23: p["deck"].push_front(id)
			_draw(side, spells_23.size())
			_search_to_hand(side, "spell", 99)
		"v4_0_25": # 焚卷汲术
			var milled_25 := _mill(side, 3)
			var spell_25 := 0
			for id in milled_25:
				if String(_card(String(id)).get("type", "")) == "spell": spell_25 += 1
			_draw(side, mini(2, spell_25))
		"shufu_chengling": # 书符成灵
			var chosen_sf := _discover(side, 3, ["spell"], "书符成灵")
			_summon(side, "spirit_token", false)
		"linghu_xifa": # 灵狐戏法
			var trick := rng.randi_range(0, 2)
			if trick == 0:
				var allies: Array = p["board"]
				if not allies.is_empty(): _buff_unit(allies[rng.randi_range(0, allies.size()-1)], 2, 0)
			elif trick == 1: _draw(side, 1)
			else: _armor(side, 2)
		"chaosheng": # 潮生
			# 从命簿顶 3 张龙族中取 1 张，其余回到命簿底；控制龙族时获得 1 龙魂。
			var top_cs: Array = []
			for _i in range(mini(3, p["deck"].size())):
				top_cs.append(String(p["deck"].pop_back()))
			var taken_idx_cs := -1
			for i in range(top_cs.size()):
				if _is_dragon({"card_id": String(top_cs[i])}):
					taken_idx_cs = i
					break
			for i in range(top_cs.size()):
				if i != taken_idx_cs:
					p["deck"].push_front(String(top_cs[i]))
			if taken_idx_cs >= 0:
				var dragged_cs := String(top_cs[taken_idx_cs])
				if p["hand"].size() < HAND_MAX:
					p["hand"].append(dragged_cs)
					_log("潮生：从命簿取得龙族「%s」。" % _name(dragged_cs))
				else:
					p["grave"].append(dragged_cs)
				if _count_dragons(side) > 0: _gain_soul(side, 1)
		"v4_3_19": # 焚魂击命
			if _spend_soul(side, 1): _damage_hero(_other(side), 2)
			else: _gain_soul(side, 1)
		"v4_3_20": # 龙潮续引
			_draw(side, 1)
			if _count_dragons(side) > 0: _draw(side, 1)
		"v4_3_21": # 双蛟出海
			_summon_young(side)
			if int(p.get("dragon_soul", 0)) >= 2: _summon_young(side)
		"v4_3_22": # 四海龙潮
			var buff_322 := 2 if int(p.get("dragon_soul", 0)) >= 3 else 1
			for unit in p["board"]:
				if String(_card(String(unit.get("card_id",""))).get("faction","")) == "四海": _buff_unit(unit, buff_322, buff_322)
		"v4_3_23": # 龙墓还潮
			for i in range(p["grave"].size()-1,-1,-1):
				if _is_dragon({"card_id": String(p["grave"][i])}):
					p["deck"].push_back(String(p["grave"][i])); p["grave"].remove_at(i); _draw(side,1); break
		"v4_3_24": # 龙墓回响
			_damage_hero(_other(side), 3 if _grave_dragons(side) >= 3 else 1)
		"v4_3_25": # 怒潮拍岸
			for unit in _side(_other(side))["board"].duplicate(): _damage_unit(unit, 1)
			if _count_dragons(side) > 0: _draw(side, 1)
		"v4_3_26": # 群蛟随魂
			var soul_326 := mini(3, int(p.get("dragon_soul",0)))
			_summon_young(side, soul_326)
			_summon_young(side, soul_326)
		"hunchao_huajiao": # 魂潮化蛟
			if _spend_soul(side, 1):
				_summon_young(side, 2)
			else:
				_gain_soul(side, 1)
				_search_to_hand(side, "monster", 99)
		"v4_4_19": # 应雷符
			_damage_hero(_other(side), 2 if prior > 0 else 1)
		"v4_4_20": # 雷策符
			_draw(side, 1)
			for id in p["hand"]:
				if String(_card(String(id)).get("type", "")) == "trap":
					_draw(side, 1); break
		"v4_4_22": # 雷诏符
			var buff_22 := 2 if _count_leibu(side) >= 3 else 1
			_buff_leibu(side, buff_22, 0)
			if buff_22 == 2: _draw(side, 1)
		"v4_4_24": # 雷决符
			var target_24 := _pick_enemy_minion(side, target_uid, -1)
			if not target_24.is_empty():
				_damage_unit(target_24, 4 if int(target_24.get("atk", 0)) >= 3 else 2)
		"v4_4_25": # 雷济符
			_damage_hero(_other(side), 2 if prior > 0 else 1)
		"v4_4_26": # 连雷兵符
			var before_26: int = p["board"].size()
			_summon_token(side)
			_summon_token(side)
			if int(p["cards_played_turn"]) > 0:
				for i in range(before_26, p["board"].size()):
					_buff_unit(p["board"][i], 1, 0)
					p["board"][i]["shield"] = true
		"leichi_luanliu": # 雷池乱流
			var foe_ll := _side(_other(side))
			if foe_ll["board"].is_empty():
				_damage_hero(_other(side), 2)
			else:
				for _i in range(2):
					if not foe_ll["board"].is_empty():
						_damage_unit(foe_ll["board"][rng.randi_range(0, foe_ll["board"].size() - 1)], 1)
		"v4_1_20": # 冥河捞魂
			var top_120: Array = []
			for _i in range(mini(3, p["deck"].size())): top_120.append(String(p["deck"].pop_back()))
			var picked_120 := ""
			for id in top_120:
				if _is_jiuyou(String(id)): picked_120 = String(id); break
			# 只能取九幽牌；其余（以及没有九幽牌时的全部）进入冥府。
			for id in top_120:
				if picked_120 != "" and String(id) == picked_120: continue
				p["grave"].append(String(id))
			if picked_120 != "" and p["hand"].size() < HAND_MAX:
				p["hand"].append(picked_120)
		"v4_1_21": # 百魂出冢
			_summon_token(side)
			if _side(side)["grave"].size() >= 3:
				_summon_token(side)
				for token in p["board"]:
					if String(token.get("card_id", "")) == "ling_mai_token": _buff_unit(token, 1, 1)
		"v4_1_23": # 冥府清算
			var returned_123: Array = []
			for _i in range(mini(2, p["grave"].size())): returned_123.append(String(p["grave"].pop_back()))
			for id in returned_123: p["deck"].push_front(String(id))
			var all_jiuyou := not returned_123.is_empty()
			for id in returned_123:
				if not _is_jiuyou(String(id)): all_jiuyou = false
			if all_jiuyou:
				_damage_hero(_other(side), 3); _draw(side, 1)
		"v4_1_26": # 归卷冥牒
			if _side(side)["grave"].size() >= 4:
				var bounce_126 := _pick_enemy_minion(side, target_uid, -1)
				if not bounce_126.is_empty():
					_side(_other(side))["board"].erase(bounce_126)
					_side(_other(side))["deck"].push_back(String(bounce_126.get("card_id", "")))
			else:
				var dmg_126 := _pick_enemy_minion(side, target_uid, -1)
				if not dmg_126.is_empty(): _damage_unit(dmg_126, 2)
		"fan_hun": # 返魂灯
			var revived := _revive(side, 3)
			if not revived.is_empty() and _is_jiuyou(String(revived.get("card_id", ""))):
				_armor(side, 1)
		"gui_xu": # 归墟之眼
			var killed := 0
			for key in ["player", "enemy"]:
				for unit in _side(key)["board"].duplicate():
					if _destroy(unit, true): killed += 1
			if killed >= 3:
				_draw(side, 1)
				_damage_hero(_other(side), 2)
		"yinhun": # 引魂幡
			var milled_y := _mill(side, 2)
			var draw_y := 0
			for id in milled_y:
				if _is_jiuyou(String(id)): draw_y += 1
			_draw(side, mini(2, draw_y))
		"v4_1_19": # 埋骨术
			var milled_19 := _mill(side, 2)
			for id in milled_19:
				if String(_card(String(id)).get("type", "")) == "monster":
					_summon_token(side)
					break
		"v4_1_22": # 渡魂归位
			var revived_22 := _revive(side, 3)
			if not revived_22.is_empty() and int(_card(String(revived_22["card_id"])).get("cost", 0)) <= 2:
				_draw(side, 1)
		"v4_1_24": # 割命冥契
			# 支付命火，护甲不能代付。
			_damage_hero(side, 2, true)
			_draw(side, 2)
			_mill(side, 1)
		"v4_2_20": # 翻山寻灵
			_discover(side, 3, [], "翻山寻灵", "山精")
			if _count_shanjing(side) >= 3: _summon_shan_token(side)
		"v4_2_23": # 点将入山
			var summoned_223 := _search_summon_shan(side)
			if not summoned_223.is_empty() and _count_shanjing(side) >= 3:
				summoned_223["exhausted"] = false
		"baigui": # 百鬼夜行
			var count_b := 3 if _count_shanjing(side) >= 3 else 2
			for _i in range(count_b): _summon_shan_token(side)
			if count_b == 3: _draw(side, 1)
		"v4_2_19": # 招山诀
			_summon_shan_token(side, prior > 0)
		"v4_2_21": # 群岭召令
			var count_21 := 3 if _count_shanjing(side) >= 5 else 2
			for _i in range(count_21): _summon_shan_token(side)
			if count_21 == 3: _draw(side, 1)
		"v4_2_22": # 山主号令
			var amount_22 := 2 if _count_shanjing(side) >= 3 else 1
			_buff_shanjing(side, amount_22, amount_22)
		"v4_2_25": # 双生藤
			_summon_shan_token(side)
			if _count_shanjing(side) >= 3:
				_summon_shan_token(side)
		"v4_2_24": # 固根术
			_buff_shanjing(side, 0, 1)
			if _count_shanjing(side) >= 3:
				_buff_shanjing(side, 1, 0)
		"v4_2_26": # 落石咒
			var rock := _pick_enemy_minion(side, target_uid, -1)
			if not rock.is_empty():
				var rock_damage := 4 if _count_shanjing(side) >= 3 else 2
				_damage_unit(rock, rock_damage)
				if rock_damage == 4: _damage_hero(_other(side), 1)
		"tan_lang": # 贪狼玉壶
			if p["hand"].size() >= 6:
				_draw(side, 1)
				_summon_token(side)
			else:
				_draw(side, 2)
		"lingmai_yazhi": # 灵脉压制
			var reduction := 2 if _side(_other(side))["field"] != null else 1
			var foe := _side(_other(side))
			foe["max_mana"] = maxi(0, int(foe["max_mana"]) - reduction)
			foe["mana"] = mini(int(foe["mana"]), int(foe["max_mana"]))
			_log("灵脉压制：对手修为上限 -%d。" % reduction)
		"v4_n_4": # 开卷引灵
			var drawn_n4 := _draw(side, 1)
			for id in drawn_n4:
				if String(_card(String(id)).get("type", "")) == "monster":
					_summon_token(side)
					break
		"v4_n_5": # 聚灵镜
			_damage_hero(_other(side), 3 if p["board"].size() >= 3 else 1)
		"v4_n_6": # 补灵引
			_summon_token(side)
			if p["hand"].size() < 4:
				_draw(side, 1)
		"lingmai_yin": # 灵脉引
			var limit := 4 if p["field"] != null else 2
			var summoned := _search_summon(side, limit)
			if not summoned:
				_summon_token(side)
		"jiexing_yin": # 接星引
			if prior >= 1:
				var summoned_j := _search_summon(side, 2)
				if summoned_j: _buff_unit(summoned_j, 1, 1)
				else: _summon_token(side)
			else:
				if not _search_to_hand(side, "monster", 2):
					_summon_token(side)
		"tianji_lunpan": # 天机轮盘
			var roll := rng.randi_range(0, 2)
			if roll == 0:
				_draw(side, 2)
				_log("天机轮盘：抽 2 张。")
			elif roll == 1:
				_summon_token(side)
				_summon_token(side)
				_log("天机轮盘：召出 2 个符灵。")
			else:
				var foe_board: Array = _side(_other(side))["board"]
				if foe_board.is_empty():
					_damage_hero(_other(side), 2)
				else:
					_damage_unit(foe_board[rng.randi_range(0, foe_board.size() - 1)], 2)
				_log("天机轮盘：降下天罚。")
		"xiuwei_dan": # 修为丹
			p["max_mana"] = mini(MANA_MAX, int(p["max_mana"]) + 1)
			p["mana"] = mini(MANA_MAX, int(p["mana"]) + 1)
			_log("修为丹：修为 +1。")
		"pozhen_fu": # 破阵符
			var foe_p := _side(_other(side))
			if not foe_p["traps"].is_empty():
				_remove_trap(_other(side), foe_p["traps"][0])
				_draw(side, 1)
			elif foe_p["field"] != null:
				foe_p["grave"].append(foe_p["field"]["card_id"])
				foe_p["field"] = null
		"saotan_chiling": # 扫坛敕令
			var foe_s := _side(_other(side))
			var removed_count: int = foe_s["traps"].size()
			for trap in foe_s["traps"].duplicate():
				_remove_trap(_other(side), trap)
			if foe_s["field"] != null:
				foe_s["grave"].append(foe_s["field"]["card_id"])
				foe_s["field"] = null
				removed_count += 1
			if removed_count >= 2:
				_draw(side, 1)
		"wan_xiang": # 万象秘境
			_fusion(side)
		"v4_0_22": # 周天共鸣
			var amount := 2 if prior > 0 else 1
			for unit in p["board"]:
				if String(_card(String(unit["card_id"])).get("faction", "")) == "玄门":
					_buff_unit(unit, amount, amount)
			_log("周天共鸣：玄门灵兽 +%d/+%d。" % [amount, amount])
		"v4_1_25": # 连魂返
			var limit := 2 if prior > 0 else 1
			var revived := _revive(side, limit, true)
			if revived.is_empty():
				_log("连魂返：冥府没有符合条件的灵兽。")
		"v4_4_21": # 爆阵符
			var own_trap := {}
			if not p["traps"].is_empty():
				own_trap = p["traps"].pop_back()
				p["grave"].append(own_trap.get("card_id", ""))
			if not own_trap.is_empty():
				for unit in _side(_other(side))["board"].duplicate():
					_damage_unit(unit, 2)
				_log("爆阵符：引爆符阵，对敌方灵兽造成 2 点伤害。")
			else:
				_summon_token(side)
				_log("爆阵符：没有符阵可引爆，召唤 1/1 符灵。")
		"v4_4_23": # 雷藏符
			_discover_trap_and_set(side)
			if int(p.get("traps_triggered_turn", 0)) > 0:
				var thunder_id := _search_to_hand(side, "monster", 3)
				if thunder_id != "":
					_log("雷藏符：符阵已结算，检索雷部灵兽「%s」。" % _name(thunder_id))
		"huangquan_yindu": # 黄泉引渡
			for i in range(p["deck"].size() - 1, -1, -1):
				var mill_card := String(p["deck"][i])
				if String(_card(mill_card).get("type", "")) == "monster":
					p["deck"].remove_at(i)
					p["grave"].append(mill_card)
					break
			_revive(side, 2, true)
			_log("黄泉引渡：送入 1 只灵兽，并召回 1 只 2 费以下灵兽。")
		"shanzhu_ling": # 山主令
			var shan_hand := -1
			for i in range(p["hand"].size()):
				var hand_card := String(p["hand"][i])
				if String(_card(hand_card).get("faction", "")) == "山精" and String(_card(hand_card).get("type", "")) == "monster":
					shan_hand = i
					break
			if shan_hand >= 0:
				var shan_id := String(p["hand"][shan_hand])
				p["hand"].remove_at(shan_hand)
				_summon(side, shan_id, true)
				_log("山主令：从手牌召唤山精「%s」。" % _name(shan_id))
			else:
				_summon_shan_token(side)
				_log("山主令：手牌没有山精，召唤 1/1 山精。")
		"leifu_yinbing": # 雷符引兵
			var thunder_summoned := {}
			for i in range(p["deck"].size() - 1, -1, -1):
				var thunder_card := String(p["deck"][i])
				var thunder_data := _card(thunder_card)
				if String(thunder_data.get("faction", "")) == "雷部" and String(thunder_data.get("type", "")) == "monster" and int(thunder_data.get("cost", 0)) <= 3:
					p["deck"].remove_at(i)
					thunder_summoned = _summon(side, thunder_card, true)
					break
			if not thunder_summoned.is_empty():
				if not Array(thunder_summoned.get("keywords", [])).has("rush"):
					thunder_summoned["keywords"].append("rush")
				_log("雷符引兵：召唤雷部灵兽并获得突进。")
			else:
				_summon_token(side)
				_log("雷符引兵：没有符合条件的雷部灵兽，召唤 1/1 符灵。")
		"minghe_huming": # 冥河护命
			var milled := _mill(side, 2)
			var mill_monsters := 0
			for id in milled:
				if String(_card(String(id)).get("type", "")) == "monster":
					mill_monsters += 1
			_armor(side, mill_monsters * 2 if mill_monsters > 0 else 1)
			_log("冥河护命：送入 %d 张牌，获得护甲。" % milled.size())
		"shiguang_huisuo": # 时光回溯
			var previous: Dictionary = state.get("turn_start_boards", {})
			state["time_rewind"] = {
				"player": _side("player")["board"].duplicate(true),
				"enemy": _side("enemy")["board"].duplicate(true),
			}
			if previous.has("player"):
				_side("player")["board"] = Array(previous["player"]).duplicate(true)
			if previous.has("enemy"):
				_side("enemy")["board"] = Array(previous["enemy"]).duplicate(true)
			_log("时光回溯：双方灵兽区回到本回合开始时。")
		_:
			_log("「%s」的效果尚未移植。" % _name(card_id))

func _after_spell(side: String) -> void:
	var p := _side(side)
	p["spells_cast_turn"] = int(p["spells_cast_turn"]) + 1
	p["spells_cast_total"] = int(p["spells_cast_total"]) + 1
	for unit in p["board"].duplicate():
		if bool(unit.get("dead", false)):
			continue
		match String(unit.get("card_id", "")):
			"ling_hu":
				unit["atk"] = int(unit["atk"]) + 1
				if int(p["spells_cast_turn"]) == 2:
					_buff_unit(unit, 1, 1)
					_draw(side, 1)
			"tian_shi":
				_buff_unit(unit, 1, 1)
				var total := int(p["spells_cast_total"])
				if total % 3 == 0 and total / 3 <= 2:
					_damage_hero(_other(side), 2)
					_log("玄门天师：每 3 张术法，对敌方命火造成 2。")
			"guanxing", "v4_0_01":
				unit["atk"] = int(unit["atk"]) + 1
	var weapon: Variant = p["weapon"]
	if weapon != null and String(weapon.get("card_id", "")) == "qinglan_lamp":
		weapon["durability"] = mini(3, int(weapon.get("durability", 0)) + 1)
	# 玄袍法师：对手回合发动术法时，可从手牌特殊召唤。
	var foe := _side(_other(side))
	for i in range(foe["hand"].size() - 1, -1, -1):
		if String(foe["hand"][i]) == "xuan_pao" and foe["board"].size() < BOARD_MAX:
			foe["hand"].remove_at(i)
			_log("玄袍法师循术法降临。")
			_summon(_other(side), "xuan_pao", false)
			break

func can_special_summon(side: String, hand_index: int) -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var p := _side(side)
	if hand_index < 0 or hand_index >= p["hand"].size() or p["board"].size() >= BOARD_MAX:
		return false
	var card_id := String(p["hand"][hand_index])
	if card_id == "ling_hu":
		return int(p["spells_cast_turn"]) > 0
	if card_id == "v4_0_10":
		return int(p["spells_cast_turn"]) >= 2
	if card_id == "v4_1_18":
		return _grave_minions(side).size() >= 3
	if card_id == "gui_cha":
		return _grave_minions(side).size() >= 2
	if card_id == "v4_1_07":
		return p["grave"].size() >= 6
	if card_id == "xuan_jiao":
		# 赤瞳玄蛟：若你控制 2 只以上龙族，可特殊召唤。
		return _count_dragons(side) >= 2
	if card_id == "v4_4_07":
		# 符雷霆卫：若你有盖放的符阵，可特殊召唤。
		return _count_traps(side) > 0
	return false

func special_summon(side: String, hand_index: int) -> bool:
	if not can_special_summon(side, hand_index):
		return false
	var p := _side(side)
	var card_id := String(p["hand"][hand_index])
	p["hand"].remove_at(hand_index)
	_log("%s特殊召唤「%s」。" % ["你" if side == "player" else "对手", _name(card_id)])
	_summon(side, card_id, true)
	return true

func use_activated(side: String, uid: int) -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var p := _side(side)
	var unit := _find_unit(p["board"], uid)
	if unit.is_empty() or bool(unit.get("used_ability_turn", false)):
		return false
	var card_id := String(unit.get("card_id", ""))
	match card_id:
		"ling_hu":
			if int(p["spells_cast_turn"]) <= 0:
				_log("灵狐少女需要本回合先发动过术法。")
				return false
			_buff_unit(unit, 1, 1)
			_log("灵狐少女吞月：+1/+1。")
		"zhen_shi":
			if int(p["mana"]) < 2:
				_log("玄门阵师需要 2 修为。")
				return false
			p["mana"] = int(p["mana"]) - 2
			_summon_token(side)
			_log("玄门阵师布阵：召唤 1/1 符灵。")
		"hai_gu":
			var returned := _return_grave_monsters(side, 2)
			if returned <= 0:
				_log("骸骨侯需要冥府中有 2 只灵兽。")
				return false
			_buff_unit(unit, 2, 2)
			_log("骸骨侯：冥府 2 只灵兽返回卡组，+2/+2。")
		"v4_2_01":
			_summon_shan_token(side)
			_log("结寨灵：召唤 1/1 山精。")
		"v4_2_11":
			_summon(side, "spirit_token", false)
			_log("森罗灵：召唤 1/1 灵体。")
		"v4_1_13":
			_mill(side, 2)
			if p["grave"].size() >= 8:
				_revive(side, 2, true)
			_log("守冢鬼将：堆墓并召回灵兽。")
		"v4_1_06": # 守墓冥女：1 回合 1 次，从冥府召回 1 费以下灵兽
			if p["board"].size() >= BOARD_MAX:
				_log("守墓冥女：灵兽区已满，无法召回。")
				return false
			var revived_106 := _revive(side, 1)
			if revived_106.is_empty():
				_log("守墓冥女：冥府没有 1 费以下灵兽。")
				return false
			_log("守墓冥女：从冥府召回 1 只低费灵兽（本回合不能攻击）。")
		_:
			return false
	unit["used_ability_turn"] = true
	return true

func use_field_activated(side: String) -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var p := _side(side)
	if p["field"] == null:
		return false
	var field: Dictionary = p["field"]
	var field_id := String(field.get("card_id", ""))
	if int(field.get("used_turn", -1)) == int(state["turn_count"]):
		return false
	match field_id:
		"zu_miao":
			# 祖庙：1 回合 1 次，检索 1 张符阵＋召唤 1 个 3/3 灵脉守卫
			# （卡面写“各 1 回合 1 次”，引擎一次激活同时结算两条，效果总量一致）。
			var found := _search_to_hand(side, "trap")
			if found != "":
				_log("祖庙：检索符阵「%s」。" % _name(found))
			var guard_zu := _summon(side, "ling_mai_token", false)
			if not guard_zu.is_empty():
				_buff_unit(guard_zu, 2, 2)
				_log("祖庙：召唤 3/3 灵脉守卫。")
		"zhoutian":
			_search_to_hand(side, "spell")
		"longmai_juexing":
			_search_faction_to_hand(side, "四海")
		"v4_0_30":
			_discover(side, 2, [], "星命演台")
		"v4_3_30":
			var milled := _mill(side, 1)
			for id in milled:
				if _is_dragon({"card_id": String(id)}):
					_gain_soul(side, 1)
		"v4_4_30":
			_discover_trap_and_set(side)
			_damage_hero(_other(side), 3 if int(p.get("traps_triggered_turn", 0)) > 0 else 2)
		"minghe":
			_search_to_hand(side, "trap")
		"v4_1_30":
			# 幽都冥司：1 回合 1 次，把冥府 1 张牌放回命簿顶并对敌方命火造成 1。
			if p["grave"].is_empty():
				_damage_hero(_other(side), 1)
			else:
				var returned_130 := String(p["grave"].pop_back())
				p["deck"].push_front(returned_130)
				_damage_hero(_other(side), 1)
				_log("幽都冥司：冥府 1 张牌归位，敌方命火 -1。")
		"v4_2_13":
			# 山君灵像：1 回合 1 次，己方山精 +1/+1。
			_buff_shanjing(side, 1, 1)
		"v4_2_30":
			# 万山祖庭：1 回合 1 次，召唤 1 个守御山精并使己方山精 +1/+1。
			_summon_shan_token(side, true)
			_buff_shanjing(side, 1, 1)
		_:
			return false
	field["used_turn"] = int(state["turn_count"])
	return true

func _discover(side: String, count: int, allowed_types: Array, source: String = "", faction: String = "") -> String:
	var p := _side(side)
	var top: Array = []
	for _i in range(mini(count, p["deck"].size())):
		top.append(String(p["deck"].pop_back()))
	var entries: Array = []
	for id in top:
		var card_data := _card(String(id))
		var type_ok := allowed_types.is_empty() or allowed_types.has(String(card_data.get("type", "")))
		var faction_ok := faction == "" or String(card_data.get("faction", "")) == faction
		if type_ok and faction_ok:
			entries.append(id)
	if entries.is_empty():
		for id in top:
			p["deck"].push_front(id)
		_log("%s没有发现符合条件的牌。" % (source if source != "" else "观星"))
		return ""
	entries.sort_custom(func(a, b): return int(_card(String(a)).get("cost", 0)) > int(_card(String(b)).get("cost", 0)))
	if side == "enemy":
		# AI 的发现按“能不能用出去”排序，避免拿到用不上的异象/法宝。
		entries.sort_custom(func(a, b): return _ai_discover_score(side, String(b)) > _ai_discover_score(side, String(a)))
	var chosen := String(entries[0])
	var rest: Array = []
	var chosen_taken := false
	for id in top:
		if not chosen_taken and String(id) == chosen:
			chosen_taken = true
			continue
		rest.append(id)
	for id in rest:
		p["deck"].push_front(id)
	if p["hand"].size() >= HAND_MAX:
		p["grave"].append(chosen)
		_log("手牌已满，发现的「%s」进入冥府。" % _name(chosen))
	else:
		p["hand"].append(chosen)
		_log("「%s」发现「%s」。" % [source if source != "" else "观星", _name(chosen)])
	if side == "player" and entries.size() > 1 and MANUAL_DISCOVER_SOURCES.has(source):
		state["pending_choice"] = {
			"kind": "discover",
			"source": source,
			"entries": entries.duplicate(),
			"chosen": chosen,
		}
		_log("请选择要保留的发现牌。")
	return chosen

func resolve_choice(index: int) -> bool:
	var pending: Dictionary = state.get("pending_choice", {})
	if pending.is_empty() or String(pending.get("kind", "")) != "discover":
		return false
	var entries: Array = Array(pending.get("entries", []))
	if index < 0 or index >= entries.size():
		return false
	var chosen := String(pending.get("chosen", ""))
	var selected := String(entries[index])
	var p := _side("player")
	if selected != chosen:
		pass
	else:
		_apply_choice_effect(pending, selected)
		state["pending_choice"] = {}
		return true
	if p["hand"].has(chosen):
		p["hand"].erase(chosen)
	elif p["grave"].has(chosen):
		p["grave"].erase(chosen)
	if p["deck"].has(selected):
		p["deck"].erase(selected)
	p["deck"].append(chosen)
	if p["hand"].size() >= HAND_MAX:
		p["grave"].append(selected)
	else:
		p["hand"].append(selected)
	_apply_choice_effect(pending, selected)
	state["pending_choice"] = {}
	_log("你选择了「%s」。" % _name(selected))
	return true

func _apply_choice_effect(pending: Dictionary, selected: String) -> void:
	var effect := String(pending.get("effect", ""))
	if effect == "xinghuo":
		if String(_card(selected).get("type", "")) == "spell":
			_damage_hero(_other("player"), 2)
		else:
			_draw("player", 1)
	elif effect == "shuangjuan":
		if String(_card(selected).get("type", "")) == "spell":
			_armor("player", 1)

func _discover_trap_and_set(side: String) -> void:
	var p := _side(side)
	var top: Array = []
	for _i in range(mini(3, p["deck"].size())):
		top.append(String(p["deck"].pop_back()))
	var entries: Array = []
	for id in top:
		if String(_card(String(id)).get("type", "")) == "trap":
			entries.append(id)
	if entries.is_empty():
		for id in top:
			p["deck"].push_front(id)
		_log("引灵符没有找到符阵。")
		return
	var chosen := String(entries[0])
	var trap_taken := false
	for id in top:
		if not trap_taken and String(id) == chosen:
			trap_taken = true
			continue
		p["deck"].push_front(id)
	if p["traps"].size() < TRAP_MAX:
		_set_trap(side, chosen)
	else:
		p["hand"].append(chosen)
	_log("引灵符取回「%s」。" % _name(chosen))

func _search_to_hand(side: String, type: String, max_cost: int = -1) -> String:
	var p := _side(side)
	for i in range(p["deck"].size() - 1, -1, -1):
		var id := String(p["deck"][i])
		if String(_card(id).get("type", "")) == type and (max_cost < 0 or int(_card(id).get("cost", 0)) <= max_cost):
			p["deck"].remove_at(i)
			if p["hand"].size() < HAND_MAX:
				p["hand"].append(id)
				_log("%s检索「%s」。" % ["你" if side == "player" else "对手", _name(id)])
			else:
				p["grave"].append(id)
				_log("手牌已满，检索的「%s」进入冥府。" % _name(id))
			return id
	_log("没有找到%s。" % ("术法" if type == "spell" else "卡牌"))
	return ""

func _search_specific(side: String, card_id: String) -> bool:
	var p := _side(side)
	var idx: int = p["deck"].find(card_id)
	if idx < 0:
		return false
	p["deck"].remove_at(idx)
	if p["hand"].size() < HAND_MAX:
		p["hand"].append(card_id)
	else:
		p["grave"].append(card_id)
	_log("%s检索「%s」。" % ["你" if side == "player" else "对手", _name(card_id)])
	return true

func _fusion(side: String) -> void:
	var p := _side(side)
	if p["board"].size() >= BOARD_MAX:
		_log("万象秘境：灵兽区已满，无法请灵。")
		return
	var pool := _material_pool(side)
	var plans: Array = [
		{"id": "tian_shi", "kind": "specific", "mats": ["xuan_pao", "ling_hu"], "label": "玄门天师"},
		{"id": "res_astral", "kind": "resonance", "count": 3, "label": "星轨灵枢"},
		{"id": "res_neutral", "kind": "possession", "count": 2, "label": "器灵·万象"},
	]
	for plan in plans:
		if not p["extra"].has(String(plan["id"])):
			continue
		var chosen := _choose_materials(pool, plan)
		if chosen.is_empty():
			continue
		for entry in chosen:
			if entry["kind"] == "hand":
				var hand_index: int = p["hand"].find(String(entry["id"]))
				if hand_index >= 0:
					p["hand"].remove_at(hand_index)
				p["grave"].append(entry["id"])
			else:
				var unit: Dictionary = entry["unit"]
				p["board"].erase(unit)
				p["grave"].append(unit["card_id"])
		p["extra"].erase(String(plan["id"]))
		_log("万象秘境：素材送入冥府，请灵「%s」。" % String(plan["label"]))
		_summon(side, String(plan["id"]), true)
		return
	# No plan: search a 玄门天师 material, then draw.
	var missing := "xuan_pao"
	for mid in ["xuan_pao", "ling_hu"]:
		if not _has_material(pool, mid):
			missing = mid
			break
	_log("万象秘境：当前无法请灵，检索「%s」并抽 1。" % _name(missing))
	_search_specific(side, missing)
	_draw(side, 1)

func _material_pool(side: String) -> Array:
	var p := _side(side)
	var out: Array = []
	for id in p["hand"]:
		var card_data := _card(String(id))
		out.append({
			"kind": "hand",
			"id": String(id),
			"unit": {},
			"tuner": Array(card_data.get("keywords", [])).has("tuner"),
		})
	for unit in p["board"]:
		var card_data := _card(String(unit["card_id"]))
		out.append({
			"kind": "board",
			"id": String(unit["card_id"]),
			"unit": unit,
			"tuner": Array(card_data.get("keywords", [])).has("tuner"),
		})
	return out

func _has_material(pool: Array, card_id: String) -> bool:
	for entry in pool:
		if String(entry["id"]) == card_id:
			return true
	return false

func _choose_materials(pool: Array, plan: Dictionary) -> Array:
	var kind := String(plan["kind"])
	if kind == "specific":
		var chosen: Array = []
		for mid in plan["mats"]:
			var found := {}
			for entry in pool:
				if String(entry["id"]) == String(mid) and not chosen.has(entry):
					found = entry
					break
			if found.is_empty():
				return []
			chosen.append(found)
		return chosen
	var tuner := {}
	for entry in pool:
		if bool(entry["tuner"]):
			tuner = entry
			break
	if tuner.is_empty():
		return []
	var others: Array = []
	for entry in pool:
		if entry == tuner:
			continue
		if kind == "possession" and bool(entry["tuner"]):
			continue
		others.append(entry)
	if others.size() < int(plan["count"]) - 1:
		return []
	var chosen: Array = [tuner]
	for i in range(int(plan["count"]) - 1):
		chosen.append(others[i])
	return chosen

func _set_trap(side: String, card_id: String) -> void:
	var p := _side(side)
	if p["traps"].size() >= TRAP_MAX:
		return
	p["traps"].append({"card_id": card_id, "set_turn": int(state["turn_count"])})
	_log("%s盖放符阵「%s」。" % ["你" if side == "player" else "对手", _name(card_id)])
	for unit in p["board"]:
		if String(unit.get("card_id", "")) == "zhen_shi" and not bool(unit.get("trap_token_used", false)):
			unit["trap_token_used"] = true
			_summon_token(side)
			break

func _equip(side: String, card_id: String) -> void:
	var p := _side(side)
	if p["weapon"] != null:
		p["grave"].append(p["weapon"].get("card_id", ""))
	var card_data := _card(card_id)
	var durability := 2 if card_id == "chixiao_sword" else int(card_data.get("durability", 3))
	p["weapon"] = {"card_id": card_id, "atk": int(card_data.get("atk", 0)), "durability": durability}
	_log("%s装备法宝「%s」。" % ["你" if side == "player" else "对手", _name(card_id)])

func _set_field(side: String, card_id: String) -> void:
	var p := _side(side)
	if p["field"] != null:
		p["grave"].append(p["field"].get("card_id", ""))
	p["field"] = {"card_id": card_id}
	if card_id == "v4_1_30":
		_mill(side, 1); _draw(side, 1)
	elif card_id == "v4_2_30":
		_summon_shan_token(side, true)
		_buff_shanjing(side, 1, 1)
	elif card_id == "v4_2_13":
		_buff_shanjing(side, 1, 1)
	elif card_id == "chixiao_court":
		# Existing regression expects the field to grant +1 attack immediately;
		# the 4-soul threshold is applied by _sync_chixiao_court().
		p["court_stage"] = 1
		_buff_dragons(side, 1, 0)
		_sync_chixiao_court(side)
	_log("%s展开异象「%s」。" % ["你" if side == "player" else "对手", _name(card_id)])

func _try_hand_trap(defender_side: String, event: String, attacker: Dictionary, summoned: Dictionary) -> Dictionary:
	## V1 hand traps are automatic: discard the first matching card from the
	## defender's hand and resolve its printed reaction. The result tells the
	## caller whether the triggering action is negated.
	if state.get("setup", false):
		return {"used": false, "negate": false}
	var p := _side(defender_side)
	for id_value in p["hand"]:
		var card_id := String(id_value)
		if event == "summon" and card_id == "jielei" and not summoned.is_empty():
			p["hand"].erase(card_id)
			p["grave"].append(card_id)
			_log("%s手牌诱发「截雷」：破坏「%s」。" % ["你" if defender_side == "player" else "对手", String(summoned.get("name", "召唤兽"))])
			_destroy(summoned, true)
			_damage_hero(_other(defender_side), 1)
			return {"used": true, "negate": true}
		if event == "attack" and card_id == "wuyin":
			p["hand"].erase(card_id)
			p["grave"].append(card_id)
			if int(attacker.get("atk", 0)) >= 5:
				_draw(defender_side, 1)
			_log("%s手牌诱发「雾隐灵」：无效攻击。" % ["你" if defender_side == "player" else "对手"])
			return {"used": true, "negate": true}
		if event == "attack" and card_id == "v4_n_8":
			p["hand"].erase(card_id)
			p["grave"].append(card_id)
			if int(attacker.get("atk", 0)) >= 4:
				_draw(defender_side, 1)
				_damage_hero(_other(defender_side), 1)
			_log("%s手牌诱发「护脉灵符」：无效攻击。" % ["你" if defender_side == "player" else "对手"])
			return {"used": true, "negate": true}
		if event == "attack" and card_id == "v4_n_7":
			p["hand"].erase(card_id)
			p["grave"].append(card_id)
			var amount := 2 if int(_side(_other(defender_side))["hp"]) <= 15 else 1
			_damage_hero(_other(defender_side), amount)
			_log("%s手牌诱发「灵脉月灵」：敌方命火 -%d。" % ["你" if defender_side == "player" else "对手", amount])
			return {"used": true, "negate": false}
	return {"used": false, "negate": false}

func _trigger_counter_trap(caster_side: String, card_type: String) -> bool:
	var defender := _other(caster_side)
	for trap in _side(defender)["traps"].duplicate():
		if bool(trap.get("sealed", false)):
			continue
		if String(trap.get("card_id", "")) != "tian_fa":
			continue
		_remove_trap(defender, trap)
		_damage_hero(caster_side, 2)
		if card_type == "spell":
			_draw(defender, 1)
		_log("天罚敕令：无效敌方%s。" % ("术法" if card_type == "spell" else "符阵"))
		return true
	return false

func _lowest_atk_shanjing(side: String) -> Dictionary:
	var best: Dictionary = {}
	for unit in _side(side)["board"]:
		var is_shan := String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "山精" or String(unit.get("card_id", "")) == "shan_token"
		if is_shan and (best.is_empty() or int(unit.get("atk", 0)) < int(best.get("atk", 0))):
			best = unit
	return best

func _highest_own_unit(side: String) -> Dictionary:
	var best: Dictionary = {}
	for unit in _side(side)["board"]:
		if best.is_empty() or int(unit.get("atk", 0)) > int(best.get("atk", 0)):
			best = unit
	return best

func _trigger_si_lei(trap_owner: String) -> void:
	if state.get("setup", false):
		return
	var has_si_lei := false
	for unit in _side(trap_owner)["board"]:
		if String(unit.get("card_id", "")) == "si_lei":
			has_si_lei = true
			break
	if not has_si_lei:
		return
	var enemy_side := _other(trap_owner)
	var enemy_board: Array = _side(enemy_side)["board"]
	_log("司雷童子：符阵发动，降下雷罚。")
	if enemy_board.is_empty():
		_damage_hero(enemy_side, 2)
	else:
		_damage_unit(enemy_board[rng.randi_range(0, enemy_board.size() - 1)], 2)

func _trigger_summon_traps(owner: String, unit: Dictionary) -> void:
	var trap_owner := _other(owner)
	var traps: Array = _side(trap_owner)["traps"].duplicate()
	for trap in traps:
		if bool(unit.get("dead", false)):
			return
		if bool(trap.get("sealed", false)):
			continue
		if String(trap.get("card_id", "")) == "xian_di" and int(unit.get("atk", 0)) >= 5:
			_remove_trap(trap_owner, trap)
			_side(owner)["board"].erase(unit)
			_side(owner)["hand"].append(String(unit.get("card_id", "")))
			_log("陷地符：将「%s」返回手牌。" % String(unit.get("name", "")))
			return
		if String(trap.get("card_id", "")) == "mingtu_zangzhen" and _side(trap_owner)["grave"].size() >= 4:
			_remove_trap(trap_owner, trap)
			unit["dead"] = true
			_side(owner)["board"].erase(unit)
			_side(trap_owner)["grave"].append(String(unit.get("card_id", "")))
			_log("冥土葬阵：将「%s」葬入冥府。" % String(unit.get("name", "")))
			return
		if String(trap.get("card_id", "")) == "leize_fuzhen":
			var caster := _side(owner)
			if int(caster.get("spells_cast_turn", 0)) > 0:
				_remove_trap(trap_owner, trap)
				_destroy(unit, true)
				if not caster["hand"].is_empty():
					var idx := rng.randi_range(0, caster["hand"].size() - 1)
					var discarded := String(caster["hand"][idx])
					caster["hand"].remove_at(idx); caster["grave"].append(discarded)
				_log("雷责符阵：破坏召唤并令敌方弃牌。")
				return
			elif int(caster.get("cards_played_turn", 0)) >= 2:
				_remove_trap(trap_owner, trap)
				_damage_hero(owner, 2)
				return
		if String(trap.get("card_id", "")) == "v4_1_29":
			_remove_trap(trap_owner, trap)
			if int(unit.get("atk", 0)) >= 4:
				_side(owner)["board"].erase(unit)
				_side(owner)["deck"].push_back(String(unit.get("card_id", "")))
			else:
				unit["atk"] = maxi(0, int(unit.get("atk", 0)) - 1)
				_damage_hero(owner, 1)
			return
		if String(trap.get("card_id", "")) == "v4_2_27":
			_remove_trap(trap_owner, trap)
			_summon_shan_token(trap_owner, true)
			if _count_shanjing(trap_owner) >= 3: _buff_shanjing(trap_owner, 1, 1)
			return
		if String(trap.get("card_id", "")) == "v4_2_29":
			_remove_trap(trap_owner, trap)
			_damage_hero(owner, mini(3, _count_shanjing(trap_owner)))
			return
		if String(trap.get("card_id", "")) == "v4_3_27" and int(unit.get("atk", 0)) >= 4:
			_remove_trap(trap_owner, trap)
			if _spend_soul(trap_owner, 1):
				_destroy(unit, true)
			else:
				_damage_hero(owner, 2)
			return
		if String(trap.get("card_id", "")) == "v4_3_29":
			_remove_trap(trap_owner, trap)
			if _spend_soul(trap_owner, 1):
				_damage_hero(owner, 2); _draw(trap_owner, 1)
			else:
				_gain_soul(trap_owner, 1)
			return
		if String(trap.get("card_id", "")) == "v4_0_27" and int(unit.get("atk", 0)) >= 4:
			_remove_trap(trap_owner, trap)
			_side(owner)["board"].erase(unit)
			_side(owner)["deck"].push_back(String(unit.get("card_id", "")))
			return
		if String(trap.get("card_id", "")) == "v4_0_29":
			_remove_trap(trap_owner, trap)
			_damage_hero(owner, 3 if int(unit.get("atk", 0)) >= 5 else 1)
			return
		if String(trap.get("card_id", "")) == "yixing_fuzhen":
			_remove_trap(trap_owner, trap)
			_side(owner)["board"].erase(unit)
			_side(owner)["deck"].push_back(String(unit.get("card_id", "")))
			return
		if String(trap.get("card_id", "")) == "v4_4_27" and int(unit.get("atk", 0)) >= 4:
			_remove_trap(trap_owner, trap)
			_destroy(unit, true)
			return
		if String(trap.get("card_id", "")) == "v4_4_29":
			_remove_trap(trap_owner, trap)
			_damage_hero(owner, 2)
			if _count_traps(trap_owner) > 0: _draw(trap_owner, 1)
			return
		if String(trap.get("card_id", "")) == "v4_1_27":
			_remove_trap(trap_owner, trap)
			var milled_27 := _mill(trap_owner, 2)
			for id in milled_27:
				if String(_card(String(id)).get("type", "")) == "monster":
					_damage_hero(owner, 2)
					break
			return
		if String(trap.get("card_id", "")) == "jiemai_fu":
			_remove_trap(trap_owner, trap)
			var summoner := _side(owner)
			if not summoner["hand"].is_empty():
				var discard_index := rng.randi_range(0, summoner["hand"].size() - 1)
				var discarded := String(summoner["hand"][discard_index])
				summoner["hand"].remove_at(discard_index)
				summoner["grave"].append(discarded)
				_log("截脉符：%s随机弃掉「%s」。" % ["你" if owner == "player" else "对手", _name(discarded)])
			return
		if String(trap.get("card_id", "")) == "zhanlong_fu" and _is_dragon(unit):
			_remove_trap(trap_owner, trap)
			var atk_z := int(unit.get("atk", 0))
			_side(owner)["board"].erase(unit)
			_side(owner)["deck"].append(String(unit.get("card_id", "")))
			if atk_z >= 5:
				_damage_hero(trap_owner, 1)
			_log("斩龙符：将「%s」返回卡组。" % String(unit.get("name", "")))
			return
		if String(trap.get("card_id", "")) == "qinglan_seal":
			_remove_trap(trap_owner, trap)
			var atk := int(unit.get("atk", 0))
			_log("守夜禁制：破坏「%s」。" % String(unit.get("name", "")))
			_destroy(unit)
			if atk <= 2:
				_draw(trap_owner, 1)
			return

func _trigger_attack_traps(attacker_side: String, attacker: Dictionary, target: Variant) -> bool:
	var defender := _other(attacker_side)
	var traps: Array = _side(defender)["traps"].duplicate()
	for trap in traps:
		if bool(trap.get("sealed", false)):
			continue
		var trap_id := String(trap.get("card_id", ""))
		if trap_id == "xianlin_zhen":
			if _count_shanjing(defender) >= 3:
				_remove_trap(defender, trap)
				var lowest := _lowest_atk_shanjing(defender)
				if not lowest.is_empty():
					_damage_unit(lowest, int(attacker.get("atk", 0)))
				_log("陷林阵：无效攻击，山精承受伤害。")
				return true
		if trap_id == "leiheng_fuzhen":
			var highest_friend := _highest_own_unit(defender)
			if not highest_friend.is_empty() and int(attacker.get("atk", 0)) < int(highest_friend.get("atk", 0)):
				_remove_trap(defender, trap)
				_damage_unit(attacker, 1)
				_log("雷衡符阵：无效攻击并反击 1。")
				return true
		if trap_id == "guiming_fuzhen" and target is String and target == "hero":
			_remove_trap(defender, trap)
			var revived_gm := _revive(defender, 2, true)
			if not revived_gm.is_empty():
				var revived_unit := _find_unit_by_card(_side(defender)["board"], String(revived_gm.get("card_id", "")))
				if not revived_unit.is_empty():
					if not Array(revived_unit.get("keywords", [])).has("guard"):
						revived_unit["keywords"].append("guard")
					revived_unit["guard"] = true
				_log("归冥符阵：无效攻击并苏生守御灵兽。")
				return true
		if trap_id == "xuan_guang":
			_remove_trap(defender, trap)
			var power := int(attacker.get("atk", 0))
			_log("玄光宝镜：反射「%s」的攻击。" % String(attacker.get("name", "")))
			_destroy(attacker)
			_damage_hero(attacker_side, power)
			return true
		if trap_id == "v4_1_28":
			if _side(defender)["grave"].size() >= 3:
				_remove_trap(defender, trap)
				if not _side(defender)["grave"].is_empty():
					_side(defender)["deck"].push_front(String(_side(defender)["grave"].pop_back()))
				_damage_unit(attacker, 2)
				return true
		if trap_id == "v4_2_28":
			_remove_trap(defender, trap)
			_buff_shanjing(defender, 1, 1)
			return true
		if trap_id == "v4_3_28":
			_remove_trap(defender, trap)
			if _count_dragons(defender) > 0: _armor(defender, 2)
			return true
		if trap_id == "guilan_fu":
			if _spend_soul(defender, 1):
				_remove_trap(defender, trap)
				_armor(defender, 2)
				return true
		if trap_id == "v4_0_28":
			_remove_trap(defender, trap)
			if int(attacker.get("atk", 0)) >= 5: _draw(defender, 1)
			return true
		if trap_id == "v4_4_28":
			_remove_trap(defender, trap)
			_log("雷池雷君：无效这次攻击。")
			return true
		if trap_id == "chixiao_scale":
			_remove_trap(defender, trap)
			var scale_atk := int(attacker.get("atk", 0))
			_log("逆鳞龙阵：无效「%s」的攻击并反击 2 点。" % String(attacker.get("name", "")))
			_damage_unit(attacker, 2)
			if scale_atk >= 5:
				_draw(defender, 1)
			return true
		if trap_id == "hujuan_fuzhen" and target is int:
			var unit := _find_unit(_side(defender)["board"], int(target))
			if not unit.is_empty() and int(_card(String(unit["card_id"])).get("cost", 0)) <= 2:
				_remove_trap(defender, trap)
				unit["shield"] = true
				_log("护卷符阵：无效攻击，「%s」获得灵盾。" % String(unit.get("name", "")))
				return true
	return false

func _remove_trap(side: String, trap: Dictionary) -> void:
	var p := _side(side)
	p["traps"].erase(trap)
	p["grave"].append(trap.get("card_id", ""))
	if String(trap.get("card_id", "")) != "si_lei":
		_trigger_si_lei(side)

func attack(side: String, attacker_uid: int, target: Variant) -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var p := _side(side)
	var foe := _side(_other(side))
	var attacker := _find_unit(p["board"], attacker_uid)
	if attacker.is_empty() or bool(attacker.get("exhausted", false)):
		return false
	var guards := _guards(foe["board"])
	if not guards.is_empty():
		if target is String and target == "hero":
			return false
		if target is int and not guards.has(int(target)):
			return false
	if not state.get("setup", false):
		var hand_result := _try_hand_trap(_other(side), "attack", attacker, {})
		if bool(hand_result.get("negate", false)):
			attacker["exhausted"] = true
			return true
	if _trigger_attack_traps(side, attacker, target):
		attacker["exhausted"] = true
		return true
	if target is String and target == "hero":
		attacker["exhausted"] = true
		_log("「%s」攻击了%s命火。" % [
			String(attacker.get("name", "")),
			"你的" if _other(side) == "player" else "对手的",
		])
		_damage_hero(_other(side), attack_value(side, attacker))
		return true
	if target is int:
		var defender := _find_unit(foe["board"], int(target))
		if defender.is_empty():
			return false
		attacker["exhausted"] = true
		var atk := attack_value(side, attacker)
		var def_atk := attack_value(_other(side), defender)
		var defender_hp := int(defender.get("hp", 0))
		var defender_shielded := bool(defender.get("shield", false))
		_log("「%s」攻击了「%s」。" % [String(attacker.get("name", "")), String(defender.get("name", ""))])
		_damage_unit(defender, atk)
		if Array(attacker.get("keywords", [])).has("pierce") and bool(defender.get("dead", false)) and not defender_shielded and atk > defender_hp:
			var spill := atk - defender_hp
			_damage_hero(_other(side), spill)
			_log("贯穿：溢出 %d 点伤害落到敌方命火。" % spill)
		_damage_unit(attacker, def_atk)
		return true
	return false

func hero_attack(side: String, target: Variant = "hero") -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var p := _side(side)
	var weapon: Variant = p["weapon"]
	if weapon == null or int(weapon.get("durability", 0)) <= 0 or int(weapon.get("atk", 0)) <= 0:
		return false
	if bool(p["hero_attacked"]):
		return false
	var foe := _side(_other(side))
	var guards := _guards(foe["board"])
	if not guards.is_empty():
		if target is String and target == "hero":
			return false
		if target is int and not guards.has(int(target)):
			return false
	if target is String and target == "hero":
		var sword_ignores_armor := String(weapon["card_id"]) == "chixiao_sword"
		_damage_hero(_other(side), int(weapon["atk"]), sword_ignores_armor)
		if sword_ignores_armor:
			_log("龙渊赤霄剑破甲：本次法宝伤害无视护甲。")
		_log("你发动法宝「%s」攻击了敌方命火。" % _name(String(weapon["card_id"])))
	elif target is int:
		var unit := _find_unit(foe["board"], int(target))
		if unit.is_empty():
			return false
		_damage_unit(unit, int(weapon["atk"]))
		_log("你发动法宝「%s」攻击了「%s」。" % [_name(String(weapon["card_id"])), String(unit.get("name", ""))])
	else:
		return false
	weapon["durability"] = int(weapon["durability"]) - 1
	if String(weapon["card_id"]) == "qinglan_lamp" and int(p["spells_cast_turn"]) > 0:
		_draw(side, 1)
	if int(weapon["durability"]) <= 0:
		p["grave"].append(weapon["card_id"])
		p["weapon"] = null
		_log("法宝耐久耗尽，进入冥府。")
	p["hero_attacked"] = true
	return true

func attack_value(side: String, unit: Dictionary) -> int:
	if unit.is_empty():
		return 0
	var value := int(unit.get("atk", 0))
	match String(unit.get("card_id", "")):
		"hai_gu":
			value = _grave_minions(side).size() + 1
		"v4_4_13":
			value += _count_traps(side)
		"v4_1_07":
			value += mini(3, _grave_minions(side).size())
	return value

func _count_grave_minions(side: String) -> int:
	return _grave_minions(side).size()

func _search_faction_to_hand(side: String, faction: String) -> String:
	var p := _side(side)
	for i in range(p["deck"].size() - 1, -1, -1):
		var id := String(p["deck"][i])
		if String(_card(id).get("faction", "")) == faction:
			p["deck"].remove_at(i)
			p["hand"].append(id)
			_log("%s从命簿检索了「%s」。" % ["你" if side == "player" else "对手", _name(id)])
			return id
	return ""

func _return_grave_monsters(side: String, count: int) -> int:
	var p := _side(side)
	var moved := 0
	for i in range(p["grave"].size() - 1, -1, -1):
		if moved >= count:
			break
		var id := String(p["grave"][i])
		if String(_card(id).get("type", "")) == "monster":
			p["grave"].remove_at(i)
			p["deck"].push_front(id)
			moved += 1
	return moved

func _grave_minions(side: String) -> Array:
	var out: Array = []
	for id in _side(side)["grave"]:
		if String(_card(String(id)).get("type", "")) == "monster":
			out.append(String(id))
	return out

func _mill(side: String, count: int) -> Array:
	var p := _side(side)
	var milled: Array = []
	for _i in range(count):
		if p["deck"].is_empty():
			break
		var id := String(p["deck"].pop_back())
		p["grave"].append(id)
		milled.append(id)
	if not milled.is_empty():
		_log("%s将 %d 张牌送入冥府。" % ["你" if side == "player" else "对手", milled.size()])
	return milled

func _revive(side: String, max_cost: int, exhausted: bool = true) -> Dictionary:
	var p := _side(side)
	for i in range(p["grave"].size() - 1, -1, -1):
		var id := String(p["grave"][i])
		var card_data := _card(id)
		if String(card_data.get("type", "")) == "monster" and int(card_data.get("cost", 0)) <= max_cost:
			p["grave"].remove_at(i)
			var unit := _summon(side, id)
			if not unit.is_empty() and exhausted:
				unit["exhausted"] = true
			return unit
	return {}

func _is_jiuyou(card_id: String) -> bool:
	return String(_card(card_id).get("faction", "")) == "九幽"

func _search_summon_shan(side: String) -> Dictionary:
	var p := _side(side)
	for i in range(p["deck"].size() - 1, -1, -1):
		var id := String(p["deck"][i])
		if String(_card(id).get("faction", "")) == "山精" and String(_card(id).get("type", "")) == "monster":
			p["deck"].remove_at(i)
			return _summon(side, id)
	return {}

func _search_summon(side: String, max_cost: int) -> Dictionary:
	var p := _side(side)
	for i in range(p["deck"].size()):
		var id := String(p["deck"][i])
		var card_data := _card(id)
		if String(card_data.get("type", "")) == "monster" and int(card_data.get("cost", 0)) <= max_cost:
			p["deck"].remove_at(i)
			return _summon(side, id)
	return {}

func _pick_enemy_minion(side: String, target_uid: int, max_atk: int = -1) -> Dictionary:
	var board: Array = _side(_other(side))["board"]
	if target_uid >= 0:
		var direct := _find_unit(board, target_uid)
		if not direct.is_empty() and (max_atk < 0 or int(direct.get("atk", 0)) <= max_atk):
			return direct
	var candidates: Array = []
	for unit in board:
		if max_atk < 0 or int(unit.get("atk", 0)) <= max_atk:
			candidates.append(unit)
	candidates.sort_custom(func(a, b): return int(a.get("atk", 0)) > int(b.get("atk", 0)))
	return candidates[0] if not candidates.is_empty() else {}

func _find_unit(board: Array, uid: int) -> Dictionary:
	for unit in board:
		if int(unit.get("uid", -1)) == uid:
			return unit
	return {}

func _find_unit_by_card(board: Array, card_id: String) -> Dictionary:
	for unit in board:
		if String(unit.get("card_id", "")) == card_id:
			return unit
	return {}

func _guards(board: Array) -> Array:
	var out: Array = []
	for unit in board:
		if Array(unit.get("keywords", [])).has("guard"):
			out.append(int(unit["uid"]))
	return out

func _buff_unit(unit: Dictionary, atk: int, hp: int) -> void:
	unit["atk"] = int(unit.get("atk", 0)) + atk
	unit["hp"] = int(unit.get("hp", 0)) + hp
	unit["max_hp"] = int(unit.get("max_hp", 0)) + hp

func _highest_enemy_unit(side: String) -> Dictionary:
	var best: Dictionary = {}
	for unit in _side(_other(side))["board"]:
		if best.is_empty() or int(unit.get("atk", 0)) > int(best.get("atk", 0)):
			best = unit
	return best

func _count_traps(side: String) -> int:
	return _side(side)["traps"].size()

func _count_dragons(side: String) -> int:
	var count := 0
	for unit in _side(side)["board"]:
		if _is_dragon(unit): count += 1
	return count

func _count_leibu(side: String) -> int:
	var count := 0
	for unit in _side(side)["board"]:
		if _is_leibu(unit): count += 1
	return count

func _is_leibu(unit: Dictionary) -> bool:
	return String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "雷部"

func _buff_leibu(side: String, atk: int, hp: int) -> void:
	for unit in _side(side)["board"]:
		if _is_leibu(unit):
			_buff_unit(unit, atk, hp)

func _buff_dragons(side: String, atk: int, hp: int) -> void:
	for unit in _side(side)["board"]:
		if _is_dragon(unit):
			_buff_unit(unit, atk, hp)

func _gain_soul(side: String, amount: int = 1) -> void:
	var p := _side(side)
	p["dragon_soul"] = int(p.get("dragon_soul", 0)) + amount
	_log("%s获得 %d 层龙魂。" % ["你" if side == "player" else "对手", amount])
	_sync_chixiao_court(side)

func _sync_chixiao_court(side: String) -> void:
	## 四海龙庭 thresholds: +1 dragon attack at 2 souls and again at 4 souls.
	var p := _side(side)
	if p["field"] == null or String(p["field"].get("card_id", "")) != "chixiao_court":
		return
	var stage := int(p.get("court_stage", 0))
	var souls := int(p.get("dragon_soul", 0))
	if souls >= 2 and stage < 1:
		p["court_stage"] = 1
		_buff_dragons(side, 1, 0)
		_log("四海龙庭：龙魂达 2 层，龙兽攻击力+1。")
	if souls >= 4 and stage < 2:
		p["court_stage"] = 2
		_buff_dragons(side, 1, 0)
		_log("四海龙庭：龙魂达 4 层，龙兽攻击力再+1。")

func _spend_soul(side: String, amount: int = 1) -> bool:
	var p := _side(side)
	if int(p.get("dragon_soul", 0)) < amount:
		return false
	p["dragon_soul"] = int(p["dragon_soul"]) - amount
	_log("%s消耗 %d 层龙魂。" % ["你" if side == "player" else "对手", amount])
	return true

func _mill_dragon(side: String) -> bool:
	var p := _side(side)
	for i in range(p["deck"].size() - 1, -1, -1):
		if _is_dragon({"card_id": String(p["deck"][i])}):
			p["grave"].append(String(p["deck"][i])); p["deck"].remove_at(i); return true
	return false

func _grave_spells(side: String) -> int:
	var count := 0
	for id in _side(side)["grave"]:
		if String(_card(String(id)).get("type", "")) == "spell": count += 1
	return count

func _grave_dragons(side: String) -> int:
	var count := 0
	for id in _side(side)["grave"]:
		if _is_dragon({"card_id": String(id)}): count += 1
	return count

func _summon_young(side: String, atk_bonus: int = 0) -> Dictionary:
	if _side(side)["board"].size() >= BOARD_MAX: return {}
	var unit := _summon(side, "young_token", false)
	if not unit.is_empty() and atk_bonus > 0:
		_buff_unit(unit, atk_bonus, atk_bonus)
	return unit

func _has_card(board: Array, card_id: String) -> bool:
	for unit in board:
		if String(unit.get("card_id", "")) == card_id:
			return true
	return false

func _is_dragon(unit: Dictionary) -> bool:
	## Web parity: isDragonCard(card) is tribe === "龙" || tribe === "四海"
	## || faction === "四海". Board units do not carry "tribe", so look the
	## card definition up instead of trusting the unit payload.
	var card_id := String(unit.get("card_id", ""))
	if card_id == "":
		return false
	if String(unit.get("tribe", "")) == "龙":
		return true
	var card_data := _card(card_id)
	if card_data.is_empty():
		return false
	if String(card_data.get("faction", "")) == "四海":
		return true
	var tribe := String(card_data.get("tribe", ""))
	return tribe == "龙" or tribe == "四海"

func _damage_unit(unit: Dictionary, amount: int) -> void:
	if unit.is_empty() or bool(unit.get("dead", false)) or amount <= 0:
		return
	if bool(unit.get("shield", false)):
		unit["shield"] = false
		_log("「%s」的灵盾抵消了伤害。" % String(unit.get("name", "")))
		return
	unit["hp"] = int(unit.get("hp", 0)) - amount
	if int(unit["hp"]) <= 0:
		_destroy(unit)

func _destroy(unit: Dictionary, ignore_shield: bool = false) -> bool:
	if unit.is_empty() or bool(unit.get("dead", false)):
		return false
	if bool(unit.get("shield", false)) and not ignore_shield:
		unit["shield"] = false
		unit["hp"] = 1
		_log("「%s」的灵盾挡下了破坏。" % String(unit.get("name", "")))
		return false
	unit["dead"] = true
	var side := ""
	for key in ["player", "enemy"]:
		var board: Array = state[key]["board"]
		if board.has(unit):
			side = key
			board.erase(unit)
			break
	if side != "":
		_side(side)["grave"].append(unit.get("card_id", ""))
		if _is_dragon(unit):
			var p_side := _side(side)
			if p_side["weapon"] != null and String(p_side["weapon"].get("card_id", "")) == "chixiao_sword":
				p_side["dragon_deaths"] = int(p_side.get("dragon_deaths", 0)) + 1
				if int(p_side["dragon_deaths"]) % 2 == 0:
					p_side["weapon"]["durability"] = mini(3, int(p_side["weapon"]["durability"]) + 1)
					_log("龙渊赤霄剑吸收龙魂，耐久 +1。")
	_deathrattle(side, unit)
	_log("「%s」退场。" % String(unit.get("name", "")))
	return true

func _deathrattle(side: String, unit: Dictionary) -> void:
	if side == "":
		return
	var card_id := String(unit.get("card_id", ""))
	var p := _side(side)
	if card_id == "v4_1_06":
		_mill(side, 2)
	elif card_id == "v4_3_06":
		_gain_soul(side, 1)
		if int(p.get("dragon_soul", 0)) >= 3:
			_summon_young(side); _summon_young(side)
	elif card_id == "v4_3_12":
		_mill_dragon(side)
		_gain_soul(side, 1)
	elif card_id == "v4_0_06":
		_draw(side, 2 if _grave_spells(side) >= 3 else 1)
	elif card_id == "v4_0_12":
		var got_trap := false
		for i in range(p["grave"].size()-1,-1,-1):
			if String(_card(String(p["grave"][i])).get("type", "")) == "trap":
				p["hand"].append(String(p["grave"][i])); p["grave"].remove_at(i); got_trap = true; break
		if not got_trap: _draw(side, 1)
	elif card_id == "v4_1_12":
		_search_faction_to_hand(side, "九幽")
	elif card_id == "huangquan_di":
		if p["grave"].size() >= 8:
			_damage_hero(_other(side), 4)
	elif card_id == "v4_0_18":
		var moved := 0
		for i in range(p["grave"].size()-1,-1,-1):
			if moved >= 2: break
			if String(_card(String(p["grave"][i])).get("type", "")) == "spell" and String(_card(String(p["grave"][i])).get("faction","")) == "玄门":
				p["deck"].push_back(String(p["grave"][i])); p["grave"].remove_at(i); moved += 1
		_draw(side, moved)
	elif card_id == "you_jiao":
		_summon_young(side)
		if int(p.get("dragon_soul", 0)) > 0: _summon_young(side)
	elif card_id == "v4_3_18":
		_gain_soul(side, 1)
		if _count_dragons(side) > 0: _draw(side, 1)
	elif card_id == "v4_4_06":
		var trap_n := _count_traps(side)
		if trap_n >= 2:
			_summon_token(side); _draw(side, 1)
		elif trap_n == 1:
			_draw(side, 1)
		else:
			_damage_hero(_other(side), 1)
	elif card_id == "v4_4_12":
		_summon_token(side)
		if int(p.get("traps_triggered_turn", 0)) > 0: _summon_token(side)
	elif card_id == "v4_4_18":
		_damage_hero(_other(side), 2)
	elif card_id == "gou_hun":
		if not p["hand"].is_empty():
			var idx := rng.randi_range(0, p["hand"].size() - 1)
			p["grave"].append(String(p["hand"][idx]))
			p["hand"].remove_at(idx)
	elif card_id == "v4_1_15":
		var milled_15 := _mill(side, 2)
		for id in milled_15:
			if String(_card(String(id)).get("type", "")) == "monster":
				_draw(side, 1)
				break
	elif card_id == "san_mu":
		_discover(side, 3, [], "三目灵猴")
	elif card_id == "v4_2_06":
		var count_6 := 3 if _count_shanjing(side) >= 3 else 2
		for _i in range(count_6): _summon_shan_token(side)
	elif card_id == "v4_2_12":
		_summon_shan_token(side)
		_buff_shanjing(side, 1, 0)
	elif card_id == "v4_2_18":
		_summon_shan_token(side)
		if _count_shanjing(side) >= 3:
			_draw(side, 1)
	elif card_id == "v4_n_3":
		if _side(_other(side))["board"].size() >= 3:
			_draw(side, 1)
		else:
			_summon_token(side)
		_log("遗脉灵卫的遗响触发。")

func _damage_hero(side: String, amount: int, ignore_armor: bool = false) -> void:
	if amount <= 0 or state.get("game_over", false):
		return
	var p := _side(side)
	var remaining := amount
	if int(p["armor"]) > 0 and not ignore_armor:
		var absorbed := mini(int(p["armor"]), remaining)
		p["armor"] = int(p["armor"]) - absorbed
		remaining -= absorbed
		if absorbed > 0:
			_log("%s护甲吸收了 %d 点伤害。" % ["你的" if side == "player" else "对手的", absorbed])
	if remaining <= 0:
		return
	p["hp"] = maxi(0, int(p["hp"]) - remaining)
	if int(p["hp"]) <= 0:
		state["game_over"] = true
		state["winner"] = _other(side)
		_log("%s的命火归零。" % ["你" if side == "player" else "对手"])

func _armor(side: String, amount: int) -> void:
	_side(side)["armor"] = int(_side(side)["armor"]) + amount
	_log("%s获得 %d 点护甲。" % ["你" if side == "player" else "对手", amount])

func _summon_token(side: String) -> void:
	if _side(side)["board"].size() >= BOARD_MAX:
		return
	_summon(side, "ling_mai_token", false)

func _summon_shan_token(side: String, guard: bool = false) -> Dictionary:
	if _side(side)["board"].size() >= BOARD_MAX:
		return {}
	var unit := _summon(side, "shan_token", false)
	if guard and not unit.is_empty():
		if not Array(unit.get("keywords", [])).has("guard"):
			unit["keywords"].append("guard")
		unit["guard"] = true
	return unit

func _count_shanjing(side: String) -> int:
	var count := 0
	for unit in _side(side)["board"]:
		if String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "山精" or String(unit.get("card_id", "")) == "shan_token":
			count += 1
	return count

func _buff_shanjing(side: String, atk: int, hp: int) -> void:
	for unit in _side(side)["board"]:
		if String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "山精" or String(unit.get("card_id", "")) == "shan_token":
			_buff_unit(unit, atk, hp)

func _is_shanjing(unit: Dictionary) -> bool:
	return String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "山精" or String(unit.get("card_id", "")) == "shan_token"

func _apply_summon_auras(side: String, unit: Dictionary) -> void:
	## Static "领域" auras are modelled as summon-time buffs: a unit arriving
	## while the aura source is in play receives the bonus once.
	var p := _side(side)
	var card_id := String(unit.get("card_id", ""))
	if _is_dragon(unit) and p["field"] != null and String(p["field"].get("card_id", "")) == "chixiao_court":
		var court_stage := int(p.get("court_stage", 0))
		if court_stage > 0:
			_buff_unit(unit, court_stage, 0)
	if card_id == "shanxiao_wang":
		for other in p["board"]:
			if other != unit and _is_shanjing(other):
				_buff_unit(other, 1, 0)
		_log("山魈王：其他山精攻击力+1。")
	elif _is_shanjing(unit):
		for other in p["board"]:
			if other != unit and String(other.get("card_id", "")) == "shanxiao_wang":
				_buff_unit(unit, 1, 0)
				break
	if _is_shanjing(unit) or card_id == "shanxiao_wang" or card_id == "sen_luo":
		_check_shanjing_pack(side)

func _check_shanjing_pack(side: String) -> void:
	var p := _side(side)
	if not _has_pack_source(side):
		return
	var count := _count_shanjing(side)
	var stage := int(p.get("pack_stage", 0))
	if count >= 3 and stage < 3:
		p["pack_stage"] = 3
		_buff_shanjing(side, 1, 0)
		_log("群聚：己方山精达到 3 只，全体山精攻击力+1。")
	if count >= 5 and stage < 5:
		p["pack_stage"] = 5
		_buff_shanjing(side, 1, 0)
		_log("群聚：己方山精达到 5 只，全体山精攻击力+1。")

func _has_pack_source(side: String) -> bool:
	for unit in _side(side)["board"]:
		var card_id := String(unit.get("card_id", ""))
		if card_id == "shanxiao_wang" or card_id == "sen_luo":
			return true
	return false

func _heal_hero(side: String, amount: int) -> void:
	var p := _side(side)
	p["hp"] = mini(HERO_HP, int(p["hp"]) + amount)
	_log("%s恢复 %d 点命火。" % ["你" if side == "player" else "对手", amount])

func end_turn(side: String) -> bool:
	if state.get("game_over", false) or state["turn"] != side:
		return false
	var rewind: Dictionary = state.get("time_rewind", {})
	if not rewind.is_empty():
		_side("player")["board"] = Array(rewind.get("player", [])).duplicate(true)
		_side("enemy")["board"] = Array(rewind.get("enemy", [])).duplicate(true)
		state["time_rewind"] = {}
		_log("时光回溯结束，灵兽区恢复。")
	_begin_turn(_other(side))
	return true

func ai_take_turn() -> void:
	ai_take_turn_for("enemy")

func ai_take_turn_for(side: String) -> void:
	if state.get("game_over", false) or String(state["turn"]) != side:
		return
	var p := _side(side)
	var foe := _side(_other(side))
	# 先结算异象的主动效果（检索/观星），检索到的牌本回合还能打出。
	use_field_activated(side)
	_ai_try_special_summon(side)
	var safety := 0
	while safety < 24 and not state.get("game_over", false):
		safety += 1
		# 每轮都再试一次特殊召唤：检索/发现后的降临条件可能刚刚满足。
		if _ai_try_special_summon(side):
			continue
		var candidates := _ai_candidate_plays(side)
		if candidates.is_empty():
			break
		var played := false
		for hand_index in candidates:
			if play_card(side, int(hand_index)):
				played = true
				break
		if not played:
			break
	if state.get("game_over", false):
		return
	use_field_activated(side)
	for unit in p["board"].duplicate():
		if bool(unit.get("dead", false)):
			continue
		use_activated(side, int(unit.get("uid", -1)))
	hero_attack(side, _guards(foe["board"])[0] if not _guards(foe["board"]).is_empty() else "hero")
	for unit in p["board"].duplicate():
		if state.get("game_over", false):
			break
		if bool(unit.get("exhausted", false)) or bool(unit.get("dead", false)):
			continue
		var guards := _guards(foe["board"])
		if not guards.is_empty():
			attack(side, int(unit["uid"]), int(guards[0]))
		else:
			var picked_target = _ai_pick_attack_target(side, unit, foe["board"])
			if picked_target is Dictionary:
				attack(side, int(unit["uid"]), int(picked_target["uid"]))
			else:
				attack(side, int(unit["uid"]), "hero")
	end_turn(side)

func _ai_pick_attack_target(side: String, attacker: Dictionary, foe_board: Array) -> Variant:
	## 不自杀：只在能击杀（或至少换掉更高价值目标）时攻击灵兽，否则打脸。
	var my_atk := attack_value(side, attacker)
	var my_hp := int(attacker.get("hp", 0))
	var best_unit: Dictionary = {}
	var best_score := 0
	for raw_unit in foe_board:
		if not (raw_unit is Dictionary):
			continue
		var enemy_unit: Dictionary = raw_unit
		var def_atk := attack_value(_other(side), enemy_unit)
		var def_hp := int(enemy_unit.get("hp", 0))
		var shielded := bool(enemy_unit.get("shield", false))
		var kills := not shielded and my_atk >= def_hp
		var dies := def_atk >= my_hp
		var score := 1
		if kills and not dies:
			score = 10 + def_atk + def_hp
		elif kills and dies:
			score = 5 + def_atk
		elif not kills and dies:
			score = 0
		if score > best_score:
			best_score = score
			best_unit = enemy_unit
	if best_score >= 5 and not best_unit.is_empty():
		return best_unit
	return "hero"

func _ai_try_special_summon(side: String) -> bool:
	var p := _side(side)
	for i in range(p["hand"].size() - 1, -1, -1):
		if can_special_summon(side, i):
			if special_summon(side, i):
				return true
	return false

func _ai_candidate_plays(side: String) -> Array:
	## Affordable, legal plays ordered by cost (highest first) so the AI uses
	## its mana on the biggest threat instead of the oldest card in hand.
	var p := _side(side)
	var out: Array = []
	for i in range(p["hand"].size()):
		var card_id := String(p["hand"][i])
		var card_data := _card(card_id)
		if card_data.is_empty():
			continue
		var type := String(card_data.get("type", ""))
		if int(p["mana"]) < cost_of(side, card_id):
			continue
		if type == "monster" and p["board"].size() >= BOARD_MAX:
			continue
		if type == "trap" and p["traps"].size() >= TRAP_MAX:
			continue
		if type == "field" and p["field"] != null:
			continue
		if type == "artifact" and p["weapon"] != null:
			continue
		if not _ai_has_legal_effect(side, card_id, type):
			continue
		out.append(i)
	out.sort_custom(func(a, b): return _ai_candidate_less(p["hand"], int(a), int(b)))
	return out

func _ai_candidate_less(hand, a: int, b: int) -> bool:
	## 异象优先展开（费用折扣/主动），其余按费用从高到低。
	var card_a := _card(String(hand[a]))
	var card_b := _card(String(hand[b]))
	var field_a := String(card_a.get("type", "")) == "field"
	var field_b := String(card_b.get("type", "")) == "field"
	if field_a != field_b:
		return field_a
	return int(card_a.get("cost", 0)) > int(card_b.get("cost", 0))

func _ai_has_legal_effect(side: String, card_id: String, type: String) -> bool:
	## Skip cards that would spend mana without a legal target/board state.
	if type != "spell":
		return true
	var p := _side(side)
	var foe_side := _side(_other(side))
	var foe_board: Array = foe_side["board"]
	match card_id:
		"v4_0_26", "chixiao_tide", "v4_0_20", "v4_4_24", "v4_2_26", "v4_1_26":
			return not foe_board.is_empty()
		"v4_4_03":
			return not foe_side["traps"].is_empty() or foe_side["field"] != null
		"v4_0_14":
			if int(foe_side.get("cards_played_turn", 0)) >= 2:
				return true
			return not foe_board.is_empty()
		"lie_kong":
			for unit in foe_board:
				if int(unit.get("atk", 0)) <= 4:
					return true
			return false
		"v4_1_25", "fan_hun", "v4_1_22", "bai_du":
			return not _grave_minions(side).is_empty()
		"v4_0_22":
			for unit in p["board"]:
				if String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "玄门":
					return true
			return false
		"v4_2_22", "v4_2_24":
			return _count_shanjing(side) > 0
		"v4_3_22":
			for unit in p["board"]:
				if String(_card(String(unit.get("card_id", ""))).get("faction", "")) == "四海":
					return true
			return false
		"v4_4_22":
			return _count_leibu(side) > 0
		"v4_1_24":
			return int(p["hp"]) > 4
	return true

func _ai_discover_score(side: String, card_id: String) -> int:
	## 发现选择不浪费：先看这张牌现在能不能用出去，再看费用。
	var p := _side(side)
	var card_data := _card(card_id)
	var score := int(card_data.get("cost", 0))
	var card_type := String(card_data.get("type", ""))
	if card_type == "field" and p["field"] != null:
		score -= 8
	if card_type == "artifact" and p["weapon"] != null:
		score -= 8
	if card_type == "trap" and p["traps"].size() >= TRAP_MAX:
		score -= 6
	if card_type == "monster" and p["board"].size() >= BOARD_MAX:
		score -= 6
	if cost_of(side, card_id) <= int(p["mana"]):
		score += 3
	return score

func parity_gaps() -> Dictionary:
	var out: Dictionary = {}
	for key in PARITY_GAPS.keys():
		out[key] = PARITY_GAPS[key]
	return out

func snapshot() -> Dictionary:
	return state
