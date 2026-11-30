extends SceneTree

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var preset: Dictionary = DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var e: BattleEngine = BattleEngineScript.new(data)
	e.start("qinglan", Array(preset["deck"]), "chixiao", Array(preset["deck"]), 7)
	e.state["player"]["hand"] = []
	e.state["player"]["deck"] = ["qinglan_seal", "v4_0_15"]
	e.state["player"]["field"] = {"card_id": "minghe", "used_turn": -1}
	var cost_ok: bool = e.cost_of("player", "fan_hun") == 2
	var first_ok: bool = e.use_field_activated("player")
	var hand_ok: bool = e.state["player"]["hand"].has("qinglan_seal")
	var second_ok: bool = not e.use_field_activated("player")
	print("MINGHE cost=%s first=%s hand=%s second=%s" % [str(cost_ok), str(first_ok), str(hand_ok), str(second_ok)])
	quit(0 if cost_ok and first_ok and hand_ok and second_ok else 1)
