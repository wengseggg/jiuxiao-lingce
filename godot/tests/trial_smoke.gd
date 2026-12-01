extends SceneTree

## Trial smoke: exported trial data can initialize a real battle state, the trial
## list can be built/filtered headlessly, and the unified layout holds (backdrop,
## no out-of-bounds, key controls, tier badges / 目标 / 提示 / 奖励 / 起手修为).

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
const TrialScreenScript := preload("res://scripts/ui/trial_screen.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")
const LayoutChecks := preload("res://tests/ui_layout_checks.gd")

const VIEW := Vector2(1280, 720)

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

	# 统一布局：底图 / 无越界 / 无大黑框 / 标题与难度筛选存在。
	var bounds := LayoutChecks.out_of_bounds(screen, VIEW)
	var blacks := LayoutChecks.opaque_black_blocks(screen, VIEW)
	var layout_ok: bool = LayoutChecks.has_full_backdrop(screen, VIEW) \
		and bounds.is_empty() and blacks.is_empty() \
		and LayoutChecks.find_label(screen, "残局试炼") != null \
		and screen.tier_filter != null and screen.tier_filter.item_count >= 6 \
		and LayoutChecks.has_scroll(screen)

	# 列表行：难徽章 / 目标 / 提示 / 奖励 / 起手修为。
	var row_ok := false
	if screen.list_box.get_child_count() > 0:
		var row := screen.list_box.get_child(0) as Button
		if row != null:
			var row_text := LayoutChecks.texts(row)
			row_ok = row_text.contains("目标：") and row_text.contains("提示：") \
				and row_text.contains("起手 ") \
				and (row_text.contains("奖励") or row_text.contains("无奖励"))
	var count_ok: bool = screen.count_label != null and String(screen.count_label.text).contains("个")

	screen.tier_filter.select(1)
	screen._refresh()
	await process_frame
	var filtered_ok: bool = screen.list_box.get_child_count() > 0 and screen.list_box.get_child_count() < 25
	print("TRIAL hand=%s board=%s mana=%s meta=%s list=%s filtered=%s battle=%s layout=%s row=%s count=%s bounds=%s blacks=%s" % [
		str(hand_ok), str(board_ok), str(mana_ok), str(meta_ok), str(list_ok), str(filtered_ok),
		str(battle_ok), str(layout_ok), str(row_ok), str(count_ok), str(bounds), str(blacks),
	])
	screen.queue_free()
	battle.queue_free()
	quit(0 if hand_ok and board_ok and mana_ok and meta_ok and list_ok and filtered_ok \
		and battle_ok and layout_ok and row_ok and count_ok else 1)
