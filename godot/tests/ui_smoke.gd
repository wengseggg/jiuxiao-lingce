extends SceneTree

## Headless UI smoke: build the real deck editor, wait for its first layout,
## verify default preset + validation state, the unified layout (backdrop /
## no out-of-bounds controls / no big black frame), the shared CardView field
## contract and the card detail layer.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckEditorScript := preload("res://scripts/ui/deck_editor.gd")
const CardViewScript := preload("res://scripts/ui/card_view.gd")
const LayoutChecks := preload("res://tests/ui_layout_checks.gd")

const VIEW := Vector2(1280, 720)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var data: GameData = GameDataScript.load_default()
	var editor: DeckEditor = DeckEditorScript.new()
	editor.game_data = data
	get_root().add_child(editor)
	await process_frame
	await process_frame
	var deck := editor.get_deck()
	var result := editor.validate_current()
	var grid_ok: bool = editor.pool_box is GridContainer and editor.pool_box.get_child_count() > 0
	print("UI deck size=%d extra=%d ok=%s errors=%s pool_cards=%d" % [
		deck.size(), editor.get_extra().size(), str(result["ok"]), str(result["errors"]),
		editor.pool_box.get_child_count() if editor.pool_box != null else -1,
	])
	var ok := deck.size() == 30 and bool(result["ok"]) and deck.has("wan_xiang") and deck.has("v4_0_03") and grid_ok

	# 统一布局：底图 / 无越界 / 无大黑框 / 标题 + 5 列卡池 + 卡组栏 + 「详」。
	var bounds := LayoutChecks.out_of_bounds(editor, VIEW)
	var blacks := LayoutChecks.opaque_black_blocks(editor, VIEW)
	var layout_ok: bool = LayoutChecks.has_full_backdrop(editor, VIEW) \
		and bounds.is_empty() and blacks.is_empty() \
		and LayoutChecks.find_label(editor, "卡组编成") != null \
		and editor.pool_box is GridContainer and editor.pool_box.columns == 5 \
		and editor.deck_box != null and editor.extra_box != null \
		and LayoutChecks.find_button(editor.pool_box, "详") != null \
		and LayoutChecks.has_scroll(editor)

	# 卡池拖动：卡面按钮上的上下拖动必须带动父级 ScrollContainer（任意卡面可翻）。
	var drag_ok := false
	var pool_card: Control = null
	for pool_child in editor.pool_box.get_children():
		var faces := LayoutChecks.card_faces(pool_child)
		if not faces.is_empty():
			pool_card = faces[0]
			break
	if pool_card != null:
		var scroll: Node = pool_card.get_parent()
		while scroll != null and not (scroll is ScrollContainer):
			scroll = scroll.get_parent()
		if scroll is ScrollContainer:
			var before: int = scroll.scroll_vertical
			var drag_event := InputEventScreenDrag.new()
			drag_event.relative = Vector2(0, -60)
			pool_card._on_card_drag(drag_event)
			await process_frame
			drag_ok = scroll.scroll_vertical > before
	layout_ok = layout_ok and drag_ok

	# 卡面字段探针（图鉴 / 编成 / 战斗共用同一套 CardView）。
	var monster_id := ""
	for key in data.cards:
		if String(data.card(String(key)).get("type", "")) == "monster":
			monster_id = String(key)
			break
	var probe = CardViewScript.new()
	probe.setup(monster_id, data.card(monster_id), null, Vector2(150, 160), true)
	editor.add_child(probe)
	await process_frame
	await process_frame
	var report: Dictionary = LayoutChecks.card_view_report(probe, data.card(monster_id))
	var card_ok: bool = bool(report["name"]) and bool(report["cost"]) and bool(report["type"]) and bool(report["type_absent"]) and bool(report["race"]) and bool(report["stats_sym"]) \
		and bool(report["stats"]) and bool(report["detail"]) \
		and bool(report["badge"]) and bool(report["badge_clear"])
	probe.queue_free()
	await process_frame

	# 详情层：能打开、有「关闭」、面板不越界，关闭按钮生效。
	editor._show_detail(monster_id)
	await process_frame
	await process_frame
	var close_button := LayoutChecks.find_button_containing(editor.detail_layer, "关闭")
	var detail_ok: bool = editor.detail_layer != null and editor.detail_layer.visible \
		and close_button != null \
		and LayoutChecks.out_of_bounds(editor.detail_layer, VIEW).is_empty()
	if close_button != null:
		close_button.emit_signal("pressed")
		await process_frame
		detail_ok = detail_ok and not editor.detail_layer.visible

	# Switch to a different chosen faction: qinglan signature + 雷部 + neutral.
	var factions := editor.rules.available_factions()
	var thunder_index := factions.find("雷部")
	if thunder_index >= 0:
		editor._on_faction_selected(thunder_index)
		await process_frame
		var thunder_deck := editor.get_deck()
		var thunder_result := editor.validate_current()
		print("UI 雷部 deck size=%d ok=%s has_signature=%s" % [
			thunder_deck.size(), str(thunder_result["ok"]), str(thunder_deck.has("ling_hu")),
		])
		ok = ok and thunder_deck.size() == 30 and bool(thunder_result["ok"]) and thunder_deck.has("ling_hu")
	print("UI layout=%s card=%s detail=%s drag=%s bounds=%s blacks=%s" % [
		str(layout_ok), str(card_ok), str(detail_ok), str(drag_ok), str(bounds), str(blacks),
	])
	editor.queue_free()
	quit(0 if ok and layout_ok and card_ok and detail_ok else 1)
