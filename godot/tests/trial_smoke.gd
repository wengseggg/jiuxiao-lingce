extends SceneTree

## Trial smoke: exported trial data can initialize a real battle state and
## the trial list can be built/filtered headlessly.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
const TrialScreenScript := preload("res://scripts/ui/trial_screen.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var rules: DeckRules = DeckRulesScript.new(data)
	var trial: Dictionary = data.trials[0]
	var preset := rules.preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start_trial(
		trial, "qinglan", Array(preset.get("deck", [])),
		"chixiao", Array(preset.get("deck", [])), 7,
		Array(trial.get("extra", [])), []
	)
	var hand_ok: bool = Array(engine.state["player"]["hand"]).size() == Array(trial.get("hand", [])).size()
	var board_ok: bool = Array(engine.state["player"]["board"]).size() == Array(trial.get("playerBoard", [])).size()
	var mana_ok: bool = int(engine.state["player"]["mana"]) == int(trial.get("mana", 0))
	var meta_ok: bool = String(Dictionary(engine.state["trial"]).get("id", "")) == String(trial.get("id", ""))

	var battle = BattleScreenScript.new()
	battle.game_data = data
	get_root().add_child(battle)
	await process_frame
	battle.start_trial(trial)
	await process_frame
	var battle_ok: bool = battle.engine != null and not battle.mulligan_layer.visible \
		and String(Dictionary(battle.engine.state.get("trial", {})).get("id", "")) == String(trial.get("id", ""))

	var screen = TrialScreenScript.new()
	screen.game_data = data
	get_root().add_child(screen)
	await process_frame
	await process_frame
	var list_ok: bool = screen.list_box.get_child_count() == 25
	screen.tier_filter.select(1)
	screen._refresh()
	await process_frame
	var filtered_ok: bool = screen.list_box.get_child_count() > 0 and screen.list_box.get_child_count() < 25
	print("TRIAL hand=%s board=%s mana=%s meta=%s list=%s filtered=%s battle=%s" % [
		str(hand_ok), str(board_ok), str(mana_ok), str(meta_ok), str(list_ok), str(filtered_ok), str(battle_ok),
	])
	screen.queue_free()
	battle.queue_free()
	quit(0 if hand_ok and board_ok and mana_ok and meta_ok and list_ok and filtered_ok and battle_ok else 1)
