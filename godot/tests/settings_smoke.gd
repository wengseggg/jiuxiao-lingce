extends SceneTree

## Headless settings smoke:
## read defaults, build the real settings screen, check the unified layout and
## key controls, persist a change, restore.

const SettingsScreenScript := preload("res://scripts/ui/settings_screen.gd")
const LayoutChecks := preload("res://tests/ui_layout_checks.gd")

const VIEW := Vector2(1280, 720)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var test_path := "res://tests/.settings_smoke.json"
	ProjectSettings.set_setting(SettingsScreenScript.SETTINGS_PATH_SETTING, test_path)
	var defaults := SettingsScreenScript.defaults()
	var screen = SettingsScreenScript.new()
	get_root().add_child(screen)
	await process_frame
	await process_frame
	var built: bool = screen.fullscreen_check != null \
		and screen.vsync_check != null \
		and screen.animation_check != null \
		and screen.scale_option != null

	# 统一布局：底图 / 无越界 / 无大黑框 / 标题 + 三组卡片 + 恢复默认按钮。
	var bounds := LayoutChecks.out_of_bounds(screen, VIEW)
	var blacks := LayoutChecks.opaque_black_blocks(screen, VIEW)
	var layout_ok: bool = LayoutChecks.has_full_backdrop(screen, VIEW) \
		and bounds.is_empty() and blacks.is_empty() \
		and LayoutChecks.find_label(screen, "设置") != null \
		and LayoutChecks.find_label(screen, "显示") != null \
		and LayoutChecks.find_label(screen, "画面") != null \
		and LayoutChecks.find_label(screen, "本机数据") != null \
		and LayoutChecks.find_button(screen, "恢复默认设置") != null \
		and LayoutChecks.find_label_containing(screen, "返回主页") != null

	var before := SettingsScreenScript.read_settings()
	screen._save_changed("animations", false)
	var after := SettingsScreenScript.read_settings()

	var persisted := not bool(after.get("animations", true))
	screen._save_changed("ui_scale", 1.1)
	var scaled := absf(float(SettingsScreenScript.read_settings().get("ui_scale", 0.0)) - 1.1) < 0.001
	SettingsScreenScript.write_settings(defaults)
	SettingsScreenScript.apply_settings(defaults)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	ProjectSettings.set_setting(SettingsScreenScript.SETTINGS_PATH_SETTING, null)
	print("SETTINGS UI built=%s layout=%s persisted=%s scale=%s bounds=%s blacks=%s" % [
		str(built), str(layout_ok), str(persisted), str(scaled), str(bounds), str(blacks),
	])
	screen.queue_free()
	quit(0 if built and layout_ok and persisted and scaled else 1)
