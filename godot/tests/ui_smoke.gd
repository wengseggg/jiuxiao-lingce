extends SceneTree

## Headless UI smoke: build the real deck editor, wait for its first layout,
## then verify the default preset and validation state.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckEditorScript := preload("res://scripts/ui/deck_editor.gd")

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
	editor.queue_free()
	quit(0 if ok else 1)
