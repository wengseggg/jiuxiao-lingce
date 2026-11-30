extends Control

const DeckEditorScript := preload("res://scripts/ui/deck_editor.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")

func _ready() -> void:
	var font: Font = load("res://assets/fonts/NotoSansCJK-SC.otf")
	if font != null:
		var ui_theme := Theme.new()
		ui_theme.default_font = font
		ui_theme.default_font_size = 16
		theme = ui_theme
	var tabs := TabContainer.new()
	tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tabs)
	var editor := DeckEditorScript.new()
	editor.name = "卡组编辑"
	tabs.add_child(editor)
	var battle := BattleScreenScript.new()
	battle.name = "战斗测试"
	tabs.add_child(battle)
	editor.battle_requested.connect(func(hero_id: String, faction: String, deck: Array, extra: Array):
		battle.start_battle(hero_id, faction, deck, extra)
		tabs.current_tab = 1
	)
