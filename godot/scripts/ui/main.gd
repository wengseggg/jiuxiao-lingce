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
	# 桌面/测试保持 16:9 设计画布；手机改为 expand，铺满 20:9 屏幕不再留黑边。
	if OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		var win := get_window()
		if win != null:
			win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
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
	back_button = Button.new()
	back_button.text = "←"
	back_button.tooltip_text = "返回主页"
	back_button.custom_minimum_size = Vector2(44, 40)
	back_button.anchor_left = 1.0
	back_button.anchor_right = 1.0
	back_button.anchor_top = 0.0
	back_button.anchor_bottom = 0.0
	back_button.offset_left = -58
	back_button.offset_right = -14
	back_button.offset_top = 10
	back_button.offset_bottom = 50
	back_button.z_index = 500
	back_button.add_theme_font_size_override("font_size", 14)
	back_button.pressed.connect(func():
		AudioManager.sfx("back")
		_show(home)
	)
	add_child(back_button)

	home.battle_requested.connect(func(hero_id: String, faction: String, deck: Array, extra: Array):
		_ensure_screen("battle").start_battle(hero_id, faction, deck, extra)
		_show(battle)
	)
	home.trials_requested.connect(func(): _show(_ensure_screen("trials")))
	home.deck_editor_requested.connect(func(): _show(_ensure_screen("editor")))
	home.gallery_requested.connect(func(): _show(_ensure_screen("gallery")))
	home.rules_requested.connect(func(): _show(_ensure_screen("rules")))
	home.settings_requested.connect(func(): _show(_ensure_screen("settings")))
	editor = null
	_show(home)

func _ensure_screen(key: String) -> Control:
	match key:
		"editor":
			if editor == null:
				editor = DeckEditorScript.new()
				editor.name = "卡组编成"
				editor.battle_requested.connect(func(hero_id: String, faction: String, deck: Array, extra: Array):
					_ensure_screen("battle").start_battle(hero_id, faction, deck, extra)
					_show(battle)
				)
				add_child(editor)
			return editor
		"battle":
			if battle == null:
				battle = BattleScreenScript.new()
				battle.name = "战斗"
				battle.return_home_requested.connect(func(): _show(home))
				add_child(battle)
			return battle
		"trials":
			if trials == null:
				trials = TrialScreenScript.new()
				trials.name = "试炼"
				trials.trial_selected.connect(func(trial: Dictionary):
					_ensure_screen("battle").start_trial(trial)
					_show(battle)
				)
				add_child(trials)
			return trials
		"gallery":
			if gallery == null:
				gallery = GalleryScreenScript.new()
				gallery.name = "图鉴"
				gallery.close_requested.connect(func(): _show(home))
				add_child(gallery)
			return gallery
		"rules":
			if rules == null:
				rules = InfoScreenScript.new()
				rules.name = "玩法说明"
				rules.section = "rules"
				add_child(rules)
			return rules
		"settings":
			if settings == null:
				settings = SettingsScreenScript.new()
				settings.name = "设置"
				add_child(settings)
			return settings
	return home

func _ensure_all() -> void:
	for key in ["editor", "battle", "trials", "gallery", "rules", "settings"]:
		_ensure_screen(key)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if current_screen != null and current_screen.has_method("close_overlay") \
					and current_screen.call("close_overlay"):
				get_viewport().set_input_as_handled()
				return
			if current_screen != home:
				_show(home)
				get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if current_screen != null and current_screen.has_method("close_overlay") \
				and current_screen.call("close_overlay"):
			return
		if current_screen != null and current_screen != home:
			_show(home)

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
