extends SceneTree

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")

func _init() -> void:
	_run.call_deferred()

func _swap_sides(e) -> void:
	var tp = e.state["player"]
	e.state["player"] = e.state["enemy"]
	e.state["enemy"] = tp

func _play_one(data, p_preset: Dictionary, e_preset: Dictionary, seed_value: int) -> Dictionary:
	var e = BattleEngineScript.new(data)
	e.start(
		String(p_preset.get("hero", "qinglan")), Array(p_preset["deck"]),
		String(e_preset.get("hero", "chixiao")), Array(e_preset["deck"]),
		seed_value, Array(p_preset.get("extra", [])), Array(e_preset.get("extra", []))
	)
	var guard := 0
	while not bool(e.state["game_over"]) and int(e.state["turn_count"]) < 36 and guard < 40:
		guard += 1
		e.ai_take_turn_for(String(e.state["turn"]))
	return {
		"winner": String(e.state.get("winner", "")),
		"turns": int(e.state["turn_count"]),
		"p_hp": int(e.state["player"]["hp"]),
		"e_hp": int(e.state["enemy"]["hp"]),
	}

func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var rules: DeckRules = DeckRulesScript.new(data)
	var control: Dictionary = rules.preset_for("qinglan", "玄门")
	var presets: Array = data.presets
	var seeds: Array = []
	for i in range(32):
		seeds.append(101 + i * 17)
	for p in presets:
		var wins := 0
		var losses := 0
		var turns := 0
		var hp_sum := 0
		for s in seeds:
			var r := _play_one(data, p, control, int(s))
			if String(r["winner"]) == "player": wins += 1
			elif String(r["winner"]) == "enemy": losses += 1
			turns += int(r["turns"])
			hp_sum += int(r["p_hp"])
		print("%s vs 控制组: %d胜/%d负 平均回合=%.1f 平均命火=%.1f" % [
			String(p.get("name", p.get("id", "?"))), wins, losses,
			float(turns) / seeds.size(), float(hp_sum) / seeds.size(),
		])
	quit(0)
