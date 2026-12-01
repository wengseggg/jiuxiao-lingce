extends SceneTree
const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
func _init() -> void: _run.call_deferred()
func _play(data, preset, seed_value: int) -> Dictionary:
	var e = BattleEngineScript.new(data)
	e.start(String(preset.get("hero","qinglan")), Array(preset["deck"]), String(preset.get("hero","chixiao")), Array(preset["deck"]), seed_value, Array(preset.get("extra",[])), Array(preset.get("extra",[])))
	var guard := 0
	while not bool(e.state["game_over"]) and int(e.state["turn_count"]) < 36 and guard < 40:
		guard += 1
		e.ai_take_turn_for(String(e.state["turn"]))
	return {"winner": String(e.state.get("winner","")), "turns": int(e.state["turn_count"])}
func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var seeds: Array = []
	for i in range(32):
		seeds.append(101 + i * 17)
	for preset in data.presets:
		var wins := 0; var turns := 0
		for s in seeds:
			var r := _play(data, preset, int(s))
			if String(r["winner"]) == "player": wins += 1
			turns += int(r["turns"])
		print("%s 镜像: 先手%d/%d胜 平均回合=%.1f" % [String(preset.get("name", "?")), wins, seeds.size(), float(turns)/float(seeds.size())])
	quit(0)
