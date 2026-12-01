extends SceneTree

## Battle UI smoke: default mulligan, editor loadout, unified layout (backdrop /
## no out-of-bounds / no big black frame), five support slots with the player
## anomaly on the left and the enemy anomaly on the right, labelled side piles,
## CardView field contract, and the mulligan / choice / detail overlays.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")
const LayoutChecks := preload("res://tests/ui_layout_checks.gd")

const VIEW := Vector2(1280, 720)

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
	if screen.size.x <= 0.0 or screen.size.y <= 0.0:
		screen.size = VIEW
		await process_frame
	var ok: bool = screen.engine != null \
		and screen.mulligan_layer != null and screen.mulligan_layer.visible \
		and int(screen.engine.state["player"]["hand"].size()) == 3

	# 统一布局：底图 / 无越界 / 无大黑框。
	var bounds := LayoutChecks.out_of_bounds(screen, VIEW)
	var blacks := LayoutChecks.opaque_black_blocks(screen, VIEW)
	var layout_ok: bool = LayoutChecks.has_full_backdrop(screen, VIEW) \
		and bounds.is_empty() and blacks.is_empty()

	# 换牌弹层：3 张起手卡 + 「开始对局」按钮 + 卡面字段。
	var mulligan_cards := LayoutChecks.card_faces(screen.mulligan_layer)
	var mulligan_ok: bool = mulligan_cards.size() == 3 \
		and LayoutChecks.find_button_containing(screen.mulligan_layer, "开始对局") != null \
		and LayoutChecks.out_of_bounds(screen.mulligan_layer, VIEW).is_empty()
	var card_ok := false
	if not mulligan_cards.is_empty():
		var first_id := String(screen.engine.state["player"]["hand"][0])
		var first_data := data.card(first_id)
		var report: Dictionary = LayoutChecks.card_view_report(mulligan_cards[0], first_data)
		var is_monster := String(first_data.get("type", "")) == "monster"
		card_ok = bool(report["name"]) and bool(report["cost"]) and bool(report["type"]) and bool(report["type_absent"]) \
			and bool(report["detail"]) and bool(report["badge"]) and bool(report["badge_clear"])
		if is_monster:
			card_ok = card_ok and bool(report["race"]) and bool(report["stats_sym"]) and bool(report["stats"])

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

	# 五格支援槽 + 异象左右顺序 + 侧堆 label。
	var zones_ok: bool = screen.player_zone_labels.size() == 5 and screen.enemy_zone_labels.size() == 5
	var anomaly_ok: bool = false
	if zones_ok:
		var player_anomaly := screen.player_zone_labels[0] as Label
		var enemy_anomaly := screen.enemy_zone_labels[0] as Label
		anomaly_ok = player_anomaly != null and enemy_anomaly != null \
			and String(player_anomaly.text).begins_with("异象") \
			and String(enemy_anomaly.text).begins_with("异象") \
			and player_anomaly.get_global_rect().position.x < enemy_anomaly.get_global_rect().position.x
	var piles_ok: bool = _label_starts_with(screen.enemy_deck_label, "卡组") \
		and _label_starts_with(screen.enemy_extra_label, "秘境") \
		and _label_starts_with(screen.enemy_grave_label, "冥府") \
		and _label_starts_with(screen.player_deck_label, "卡组") \
		and _label_starts_with(screen.player_extra_label, "秘境") \
		and _label_starts_with(screen.player_grave_label, "冥府")

	# 详情弹层：能打开、有「关闭」、关闭按钮生效。
	var detail_card_id := String(screen.engine.state["player"]["hand"][0])
	screen._show_card_detail(detail_card_id)
	await process_frame
	await process_frame
	var detail_close := LayoutChecks.find_button_containing(screen.detail_layer, "关闭")
	var detail_ok: bool = screen.detail_layer != null and screen.detail_layer.visible \
		and detail_close != null \
		and LayoutChecks.out_of_bounds(screen.detail_layer, VIEW).is_empty()
	if detail_close != null:
		detail_close.emit_signal("pressed")
		await process_frame
		detail_ok = detail_ok and not screen.detail_layer.visible

	# 选择弹层：打开时有卡面可选，选中后关闭。
	screen.engine.state["player"]["hand"].clear()
	screen.engine.state["player"]["deck"] = ["v4_0_19", "v4_0_24"]
	screen.engine._discover("player", 2, [], "观星童子")
	screen._refresh()
	var choice_open: bool = screen.choice_layer.visible
	var choice_cards := LayoutChecks.card_faces(screen.choice_layer)
	var choice_ok: bool = choice_open and choice_cards.size() >= 1 \
		and LayoutChecks.out_of_bounds(screen.choice_layer, VIEW).is_empty()
	screen._on_choice_pick(0)
	await process_frame
	var choice_closed: bool = not screen.choice_layer.visible \
		and Dictionary(screen.engine.state["pending_choice"]).is_empty()

	# 投降：右上按钮 → 确认 → 结算 → 返回主页信号。
	var returned := [false]
	screen.return_home_requested.connect(func(): returned[0] = true)
	var surrender_button := LayoutChecks.find_button_containing(screen, "投降")
	var surrender_ok := false
	if surrender_button != null:
		surrender_button.emit_signal("pressed")
		await process_frame
		var confirm := LayoutChecks.find_button_containing(screen.surrender_layer, "确认投降")
		if confirm != null:
			confirm.emit_signal("pressed")
			await process_frame
			var back := LayoutChecks.find_button_containing(screen.surrender_layer, "返回主界面")
			surrender_ok = back != null and bool(screen.engine.state.get("game_over", false))
			if back != null:
				back.emit_signal("pressed")
				await process_frame
				surrender_ok = surrender_ok and returned[0] and not screen.surrender_layer.visible

	print("BATTLE UI default_mulligan=%s custom_loadout=%s choice=%s zones=%s anomaly_order=%s piles=%s layout=%s mulligan=%s card=%s detail=%s choice_cards=%d hand=%d bounds=%s blacks=%s" % [
		str(ok), str(custom_ok), str(choice_open and choice_closed), str(zones_ok), str(anomaly_ok),
		str(piles_ok), str(layout_ok), str(mulligan_ok), str(card_ok), str(detail_ok),
		choice_cards.size(),
		int(screen.engine.state["player"]["hand"].size()) if screen.engine != null else -1,
		str(bounds), str(blacks),
	])
	print("BATTLE surrender=%s" % str(surrender_ok))
	screen.queue_free()
	quit(0 if ok and custom_ok and choice_open and choice_closed and zones_ok and anomaly_ok \
		and piles_ok and layout_ok and mulligan_ok and card_ok and detail_ok and choice_ok \
		and surrender_ok else 1)

func _label_starts_with(label: Variant, prefix: String) -> bool:
	if label == null or not (label is Label):
		return false
	return String((label as Label).text).begins_with(prefix)
