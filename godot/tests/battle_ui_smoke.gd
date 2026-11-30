extends SceneTree

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var rules: DeckRules = DeckRulesScript.new(data)
	var preset := rules.preset_for("qinglan", "雷部")
	var screen = BattleScreenScript.new()
	screen.game_data = data
	get_root().add_child(screen)
	await process_frame
	await process_frame
	var ok := screen.engine != null and int(screen.engine.state["player"]["hand"].size()) == 4
	screen.start_battle("qinglan", "雷部", Array(preset["deck"]), Array(preset["extra"]))
	await process_frame
	var custom_ok := screen.engine != null \
		and String(screen.engine.state["player"]["hero_id"]) == "qinglan" \
		and int(screen.engine.state["player"]["deck"].size()) + int(screen.engine.state["player"]["hand"].size()) == 30
	print("BATTLE UI default=%s custom_loadout=%s hand=%d" % [
		str(ok), str(custom_ok),
		int(screen.engine.state["player"]["hand"].size()) if screen.engine != null else -1,
	])
	screen.queue_free()
	quit(0 if ok and custom_ok else 1)
