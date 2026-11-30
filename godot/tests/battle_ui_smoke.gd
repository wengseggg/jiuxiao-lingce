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
	var ok: bool = screen.engine != null \
		and screen.mulligan_layer != null and screen.mulligan_layer.visible \
		and int(screen.engine.state["player"]["hand"].size()) == 3
	screen.confirm_mulligan()
	await process_frame
	ok = ok and int(screen.engine.state["player"]["hand"].size()) == 4 \
		and String(screen.engine.state["phase"]) == "playing"

	screen.start_battle("qinglan", "雷部", Array(preset["deck"]), Array(preset["extra"]))
	await process_frame
	var custom_open: bool = screen.mulligan_layer.visible and int(screen.engine.state["player"]["hand"].size()) == 3
	screen.confirm_mulligan()
	await process_frame
	var custom_ok: bool = custom_open \
		and String(screen.engine.state["player"]["hero_id"]) == "qinglan" \
		and int(screen.engine.state["player"]["deck"].size()) + int(screen.engine.state["player"]["hand"].size()) == 30
	# Directly exercise the manual discover overlay.
	screen.engine.state["player"]["hand"].clear()
	screen.engine.state["player"]["deck"] = ["v4_0_19", "v4_0_24"]
	screen.engine._discover("player", 2, [], "观星童子")
	screen._refresh()
	var choice_open: bool = screen.choice_layer.visible
	screen._on_choice_pick(0)
	await process_frame
	var choice_closed: bool = not screen.choice_layer.visible \
		and Dictionary(screen.engine.state["pending_choice"]).is_empty()
	print("BATTLE UI default_mulligan=%s custom_loadout=%s choice=%s hand=%d" % [
		str(ok), str(custom_ok), str(choice_open and choice_closed),
		int(screen.engine.state["player"]["hand"].size()) if screen.engine != null else -1,
	])
	screen.queue_free()
	quit(0 if ok and custom_ok and choice_open and choice_closed else 1)
