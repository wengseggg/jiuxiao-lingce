extends SceneTree

const GameDataScript := preload("res://scripts/core/game_data.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var screen = BattleScreenScript.new()
	screen.game_data = data
	get_root().add_child(screen)
	await process_frame
	await process_frame
	var ok := screen.engine != null and int(screen.engine.state["player"]["hand"].size()) == 4
	print("BATTLE UI engine=%s hand=%d turn=%s" % [
		str(screen.engine != null),
		int(screen.engine.state["player"]["hand"].size()) if screen.engine != null else -1,
		String(screen.engine.state["turn"]) if screen.engine != null else "",
	])
	screen.queue_free()
	quit(0 if ok else 1)
