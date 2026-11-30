class_name SettingsScreen
extends Control

## Persistent local settings for the Godot build.
## Kept UI-only: gameplay rules never read this file.

const SETTINGS_PATH := "user://settings.json"
const SETTINGS_PATH_SETTING := "lingce/settings_path"
const UI_SCALES: Array = [0.9, 1.0, 1.1, 1.25]
const SCALE_LABELS: Array = ["90%", "100%", "110%", "125%"]

var fullscreen_check: CheckButton
var vsync_check: CheckButton
var animation_check: CheckButton
var scale_option: OptionButton
var status_label: Label
var _loading := false

static func defaults() -> Dictionary:
	return {
		"fullscreen": false,
		"vsync": true,
		"animations": true,
		"ui_scale": 1.0,
	}

static func settings_path() -> String:
	return String(ProjectSettings.get_setting(SETTINGS_PATH_SETTING, SETTINGS_PATH))

static func read_settings() -> Dictionary:
	var settings := defaults()
	var path := settings_path()
	if not FileAccess.file_exists(path):
		return settings
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return settings
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return settings
	for key in settings.keys():
		if parsed.has(key):
			var value: Variant = parsed[key]
			if key == "ui_scale":
				settings[key] = clampf(float(value), 0.8, 1.5)
			else:
				settings[key] = bool(value)
	return settings

static func write_settings(settings: Dictionary) -> bool:
	var merged := defaults()
	for key in merged.keys():
		if settings.has(key):
			merged[key] = settings[key]
	var file := FileAccess.open(settings_path(), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(merged, "\t"))
	return true

static func apply_settings(settings: Dictionary) -> void:
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings.get("fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if bool(settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED
		)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.content_scale_factor = clampf(float(settings.get("ui_scale", 1.0)), 0.8, 1.5)

static func animations_enabled() -> bool:
	return bool(read_settings().get("animations", true))

func _ready() -> void:
	reload()

func reload() -> void:
	var settings := read_settings()
	_loading = true
	_build_ui(settings)
	_loading = false

func _build_ui(settings: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("#071116")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var title := Label.new()
	title.text = "设置"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	root.add_child(title)
	var hint := Label.new()
	hint.text = "设置保存在本机，不会影响卡牌规则或线上账号。"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("#8fa39b"))
	root.add_child(hint)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.07, 0.08, 0.72)
	style.border_color = Color(0.20, 0.34, 0.30, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	panel.add_child(rows)

	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "全屏显示"
	fullscreen_check.custom_minimum_size = Vector2(0, 46)
	fullscreen_check.button_pressed = bool(settings.get("fullscreen", false))
	fullscreen_check.toggled.connect(func(on: bool): _save_changed("fullscreen", on))
	rows.add_child(fullscreen_check)

	vsync_check = CheckButton.new()
	vsync_check.text = "垂直同步"
	vsync_check.custom_minimum_size = Vector2(0, 46)
	vsync_check.button_pressed = bool(settings.get("vsync", true))
	vsync_check.toggled.connect(func(on: bool): _save_changed("vsync", on))
	rows.add_child(vsync_check)

	animation_check = CheckButton.new()
	animation_check.text = "战斗动画"
	animation_check.custom_minimum_size = Vector2(0, 46)
	animation_check.button_pressed = bool(settings.get("animations", true))
	animation_check.toggled.connect(func(on: bool): _save_changed("animations", on))
	rows.add_child(animation_check)

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 12)
	rows.add_child(scale_row)
	var scale_label := Label.new()
	scale_label.text = "界面缩放"
	scale_label.custom_minimum_size = Vector2(160, 46)
	scale_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scale_row.add_child(scale_label)
	scale_option = OptionButton.new()
	scale_option.custom_minimum_size = Vector2(160, 46)
	for i in range(UI_SCALES.size()):
		scale_option.add_item(SCALE_LABELS[i])
		scale_option.set_item_metadata(i, UI_SCALES[i])
	var current_scale := float(settings.get("ui_scale", 1.0))
	var selected := 1
	for i in range(UI_SCALES.size()):
		if absf(float(UI_SCALES[i]) - current_scale) < 0.001:
			selected = i
			break
	scale_option.select(selected)
	scale_option.item_selected.connect(func(index: int):
		_save_changed("ui_scale", float(scale_option.get_item_metadata(index)))
	)
	scale_row.add_child(scale_option)

	var reset := Button.new()
	reset.text = "恢复默认设置"
	reset.custom_minimum_size = Vector2(180, 44)
	reset.pressed.connect(func():
		write_settings(defaults())
		apply_settings(defaults())
		reload()
		_set_status("已恢复默认设置。", Color("#9fe8c7"))
	)
	rows.add_child(reset)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color("#9fb1ad"))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(status_label)
	_set_status("调整后会立即保存并应用。", Color("#8fa39b"))

func _save_changed(key: String, value: Variant) -> void:
	if _loading:
		return
	var settings := read_settings()
	settings[key] = value
	if not write_settings(settings):
		_set_status("保存失败：无法写入 user://settings.json。", Color("#ff9b9b"))
		return
	apply_settings(settings)
	_set_status("已保存：%s。" % _label_for(key, value), Color("#9fe8c7"))

func _label_for(key: String, value: Variant) -> String:
	match key:
		"fullscreen": return "全屏" if bool(value) else "窗口"
		"vsync": return "垂直同步开" if bool(value) else "垂直同步关"
		"animations": return "战斗动画开" if bool(value) else "战斗动画关"
		"ui_scale": return "界面缩放 %d%%" % int(round(float(value) * 100.0))
		_: return key

func _set_status(text: String, color: Color) -> void:
	if status_label != null:
		status_label.text = text
		status_label.add_theme_color_override("font_color", color)
