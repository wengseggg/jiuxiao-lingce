extends SceneTree

## Main scene smoke: verify the home flow wires all screens, including the
## new persistent settings screen.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var main = packed.instantiate()
	get_root().add_child(main)
	await process_frame
	await process_frame
	var settings_ok: bool = main.settings != null and main.settings is SettingsScreen
	var rules_ok: bool = main.rules != null and main.rules is InfoScreen
	var trials_ok: bool = main.trials != null and main.trials is TrialScreen
	var art_ok: bool = ResourceLoader.exists("res://assets/heroes/main-menu.webp") \
		and ResourceLoader.exists("res://assets/heroes/qinglan.webp") \
		and ResourceLoader.exists("res://assets/heroes/chixiao.webp")
	var home_ok: bool = main.home != null and main.home.visible and not main.back_button.visible
	print("MAIN home=%s settings=%s rules=%s trials=%s art=%s" % [str(home_ok), str(settings_ok), str(rules_ok), str(trials_ok), str(art_ok)])
	main.queue_free()
	quit(0 if home_ok and settings_ok and rules_ok and trials_ok and art_ok else 1)
