extends SceneTree

## Headless settings smoke:
## read defaults, build the real settings screen, persist a change, restore.

const SettingsScreenScript := preload("res://scripts/ui/settings_screen.gd")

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
	print("SETTINGS UI built=%s persisted=%s scale=%s" % [str(built), str(persisted), str(scaled)])
	screen.queue_free()
	quit(0 if built and persisted and scaled else 1)
