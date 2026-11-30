extends SceneTree
const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
func _init() -> void:
	var data: GameData = GameDataScript.load_default()
	var preset := DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start("qinglan", Array(preset["deck"]), "chixiao", Array(preset["deck"]), 7, Array(preset["extra"]), Array(preset["extra"]))
	var turns := 0
	while not bool(engine.state["game_over"]) and turns < 40:
		turns += 1
		engine.end_turn("player")
		engine.ai_take_turn()
	print("game_over=%s winner=%s turns=%d player_hp=%d enemy_hp=%d" % [
		str(engine.state["game_over"]), String(engine.state["winner"]), turns,
		int(engine.state["player"]["hp"]), int(engine.state["enemy"]["hp"]),
	])
	print("\n".join(engine.state["log"].slice(-12)))
	quit(0)
