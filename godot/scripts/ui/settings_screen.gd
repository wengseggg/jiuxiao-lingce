class_name SettingsScreen
extends Control

## Persistent local settings for the Godot build.
## Kept UI-only: gameplay rules never read this file.
## 本轮只统一视觉：分组卡片 + 统一开关/下拉样式 + 底部状态&重置操作条。

const UIThemeScript := preload("res://scripts/ui/ui_theme.gd")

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

# ---------------------------------------------------------------------------
# 视觉
# ---------------------------------------------------------------------------

func _build_ui(settings: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root: VBoxContainer = UIThemeScript.build_page(self)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(UIThemeScript.title_label("设置"))
	head.add_child(UIThemeScript.subtitle_label("设置保存在本机，不会影响卡牌规则或线上账号。"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var version_badge := UIThemeScript.badge("v%s" % str(ProjectSettings.get_setting("application/config/version", "5.7")), "muted")
	version_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(version_badge)

	root.add_child(UIThemeScript.divider())

	var groups := HBoxContainer.new()
	groups.add_theme_constant_override("separation", 14)
	root.add_child(groups)
	groups.add_child(_group_card("显示", "窗口模式与垂直同步", [
		_build_fullscreen_row(settings), _build_vsync_row(settings),
	]))
	groups.add_child(_group_card("画面", "战斗动画与界面缩放", [
		_build_animation_row(settings), _build_scale_row(settings),
	]))
	groups.add_child(_group_card("本机数据", "设置只写在本机，不同步账号", [
		_info_row("设置文件", "user://settings.json"),
		_info_row("生效方式", "切换后立即保存并应用"),
	]))

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(filler)

	var footer := UIThemeScript.panel("card")
	root.add_child(footer)
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 14)
	footer.add_child(foot_row)
	status_label = UIThemeScript.muted_label("", 13)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_row.add_child(status_label)
	var reset := UIThemeScript.button("恢复默认设置", "danger")
	reset.custom_minimum_size = Vector2(160, 42)
	reset.pressed.connect(func():
		write_settings(defaults())
		apply_settings(defaults())
		reload()
		_set_status("已恢复默认设置。", UIThemeScript.OK)
	)
	foot_row.add_child(reset)

	root.add_child(UIThemeScript.footer_hint("右上角 ← 返回主页  ·  设置文件：user://settings.json"))
	_set_status("调整后会立即保存并应用。", UIThemeScript.MUTED)

func _group_card(title_text: String, hint: String, rows: Array) -> PanelContainer:
	var card := UIThemeScript.panel("card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(350, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(UIThemeScript.section_label(title_text))
	box.add_child(UIThemeScript.muted_label(hint, 12))
	for row in rows:
		box.add_child(row)
	var tail := Control.new()
	tail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tail)
	return card

func _build_fullscreen_row(settings: Dictionary) -> CheckButton:
	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "全屏显示"
	fullscreen_check.custom_minimum_size = Vector2(0, 46)
	UIThemeScript.style_check(fullscreen_check)
	fullscreen_check.button_pressed = bool(settings.get("fullscreen", false))
	fullscreen_check.toggled.connect(func(on: bool): _save_changed("fullscreen", on))
	return fullscreen_check

func _build_vsync_row(settings: Dictionary) -> CheckButton:
	vsync_check = CheckButton.new()
	vsync_check.text = "垂直同步"
	vsync_check.custom_minimum_size = Vector2(0, 46)
	UIThemeScript.style_check(vsync_check)
	vsync_check.button_pressed = bool(settings.get("vsync", true))
	vsync_check.toggled.connect(func(on: bool): _save_changed("vsync", on))
	return vsync_check

func _build_animation_row(settings: Dictionary) -> CheckButton:
	animation_check = CheckButton.new()
	animation_check.text = "战斗动画"
	animation_check.custom_minimum_size = Vector2(0, 46)
	UIThemeScript.style_check(animation_check)
	animation_check.button_pressed = bool(settings.get("animations", true))
	animation_check.toggled.connect(func(on: bool): _save_changed("animations", on))
	return animation_check

func _build_scale_row(settings: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 46)
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = "界面缩放"
	label.custom_minimum_size = Vector2(104, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UIThemeScript.TEXT)
	row.add_child(label)
	scale_option = OptionButton.new()
	UIThemeScript.style_option(scale_option, 128.0, 44.0)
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
	row.add_child(scale_option)
	var tail := Control.new()
	tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tail)
	return row

func _info_row(key_text: String, value_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 30)
	row.add_theme_constant_override("separation", 10)
	var key_label := UIThemeScript.muted_label(key_text, 13)
	key_label.custom_minimum_size = Vector2(104, 0)
	key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(key_label)
	var value_label := Label.new()
	value_label.text = value_text
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 13)
	value_label.add_theme_color_override("font_color", UIThemeScript.TEXT)
	value_label.clip_text = true
	row.add_child(value_label)
	return row

# ---------------------------------------------------------------------------
# 行为（未改）
# ---------------------------------------------------------------------------

func _save_changed(key: String, value: Variant) -> void:
	if _loading:
		return
	var settings := read_settings()
	settings[key] = value
	if not write_settings(settings):
		_set_status("保存失败：无法写入 user://settings.json。", Color(1.0, 0.61, 0.61))
		return
	apply_settings(settings)
	_set_status("已保存：%s。" % _label_for(key, value), UIThemeScript.OK)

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
