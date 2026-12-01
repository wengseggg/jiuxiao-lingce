extends Control

const HomeScreenScript := preload("res://scripts/ui/home_screen.gd")
const DeckEditorScript := preload("res://scripts/ui/deck_editor.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")
const GalleryScreenScript := preload("res://scripts/ui/gallery_screen.gd")
const TrialScreenScript := preload("res://scripts/ui/trial_screen.gd")
const InfoScreenScript := preload("res://scripts/ui/info_screen.gd")
const SettingsScreenScript := preload("res://scripts/ui/settings_screen.gd")

var home: Control
var editor: Control
var battle: Control
var trials: Control
var gallery: Control
var rules: Control
var settings: Control
var back_button: Button
var current_screen: Control

func _ready() -> void:
	SettingsScreenScript.apply_settings(SettingsScreenScript.read_settings())
	var font: Font = load("res://assets/fonts/NotoSansCJK-SC.otf")
	if font != null:
		var ui_theme := Theme.new()
		ui_theme.default_font = font
		ui_theme.default_font_size = 20
		theme = ui_theme

	home = HomeScreenScript.new()
	home.name = "主页"
	add_child(home)
	editor = DeckEditorScript.new()
	editor.name = "卡组编成"
	add_child(editor)
	battle = BattleScreenScript.new()
	battle.name = "战斗"
	add_child(battle)
	trials = TrialScreenScript.new()
	trials.name = "试炼"
	add_child(trials)
	gallery = GalleryScreenScript.new()
	gallery.name = "图鉴"
	add_child(gallery)
	rules = InfoScreenScript.new()
	rules.name = "玩法说明"
	rules.section = "rules"
	add_child(rules)
	settings = SettingsScreenScript.new()
	settings.name = "设置"
	add_child(settings)

	back_button = Button.new()
	back_button.text = "←"
	back_button.tooltip_text = "返回主页"
	back_button.custom_minimum_size = Vector2(44, 40)
	back_button.position = Vector2(10, 8)
	back_button.z_index = 500
	back_button.add_theme_font_size_override("font_size", 14)
	back_button.pressed.connect(func():
		AudioManager.sfx("back")
		_show(home)
	)
	add_child(back_button)

	home.battle_requested.connect(func(hero_id: String, faction: String, deck: Array, extra: Array):
		battle.start_battle(hero_id, faction, deck, extra)
		_show(battle)
	)
	home.trials_requested.connect(func(): _show(trials))
	home.deck_editor_requested.connect(func(): _show(editor))
	home.gallery_requested.connect(func(): _show(gallery))
	trials.trial_selected.connect(func(trial: Dictionary):
		battle.start_trial(trial)
		_show(battle)
	)
	home.rules_requested.connect(func(): _show(rules))
	home.settings_requested.connect(func(): _show(settings))
	editor.battle_requested.connect(func(hero_id: String, faction: String, deck: Array, extra: Array):
		battle.start_battle(hero_id, faction, deck, extra)
		_show(battle)
	)
	_show(home)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and current_screen != home:
			_show(home)
			get_viewport().set_input_as_handled()

func _show(screen: Control) -> void:
	current_screen = screen
	if screen == battle:
		AudioManager.music("battle")
	elif screen == home:
		AudioManager.music("home")
	for child in [home, editor, battle, trials, gallery, rules, settings]:
		if child != null:
			child.visible = child == screen
	back_button.visible = screen != home
