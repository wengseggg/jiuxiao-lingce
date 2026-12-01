extends SceneTree

## Main scene smoke: verify the home flow wires all screens, the unified layout
## holds for every non-battle screen (real backdrop / no out-of-bounds controls /
## no big black frame), and 玩法说明 / 关于 keep their sections and scrolling.

const LayoutChecks := preload("res://tests/ui_layout_checks.gd")

const VIEW := Vector2(1280, 720)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var main = packed.instantiate()
	get_root().add_child(main)
	await process_frame
	main._ensure_all()
	await process_frame
	await process_frame
	var settings_ok: bool = main.settings != null and main.settings is SettingsScreen
	var rules_ok: bool = main.rules != null and main.rules is InfoScreen
	var trials_ok: bool = main.trials != null and main.trials is TrialScreen
	var art_ok: bool = ResourceLoader.exists("res://assets/heroes/main-menu.webp") \
		and ResourceLoader.exists("res://assets/heroes/qinglan.webp") \
		and ResourceLoader.exists("res://assets/heroes/chixiao.webp")
	var home_ok: bool = main.home != null and main.home.visible and not main.back_button.visible

	# 逐屏布局检查（战斗页由 battle_ui_smoke 覆盖）。
	var screens: Array = [
		[main.home, "主页"], [main.editor, "卡组编成"], [main.gallery, "图鉴"],
		[main.trials, "试炼"], [main.rules, "说明"], [main.settings, "设置"],
	]
	var layout_ok := true
	var layout_detail := ""
	for entry in screens:
		var screen: Control = entry[0]
		main._show(screen)
		await process_frame
		await process_frame
		var bounds := LayoutChecks.out_of_bounds(screen, VIEW)
		var blacks := LayoutChecks.opaque_black_blocks(screen, VIEW)
		var backdrop: bool = LayoutChecks.has_full_backdrop(screen, VIEW)
		var back_ok: bool = main.back_button.visible == (screen != main.home)
		if not bounds.is_empty() or not blacks.is_empty() or not backdrop or not back_ok:
			layout_ok = false
			layout_detail += " %s:bg=%s bounds=%s black=%s back=%s" % [
				entry[1], str(backdrop), str(bounds), str(blacks), str(back_ok),
			]

	# 玩法说明：四个分节 + 可滚动；关于页：版本信息。
	main._show(main.rules)
	await process_frame
	await process_frame
	var info_ok: bool = LayoutChecks.find_label(main.rules, "玩法说明") != null \
		and LayoutChecks.find_label(main.rules, "卡组规则") != null \
		and LayoutChecks.find_label(main.rules, "对局流程") != null \
		and LayoutChecks.find_label(main.rules, "关键词") != null \
		and LayoutChecks.find_label(main.rules, "操作") != null \
		and LayoutChecks.has_scroll(main.rules) \
		and LayoutChecks.out_of_bounds(main.rules, VIEW).is_empty()
	main.rules.setup("about")
	await process_frame
	await process_frame
	var about_ok: bool = LayoutChecks.find_label(main.rules, "关于九霄灵策") != null \
		and LayoutChecks.find_label_containing(main.rules, "Godot") != null \
		and LayoutChecks.out_of_bounds(main.rules, VIEW).is_empty()
	main.rules.setup("rules")
	await process_frame

	print("MAIN home=%s settings=%s rules=%s trials=%s art=%s layout=%s info=%s about=%s%s" % [
		str(home_ok), str(settings_ok), str(rules_ok), str(trials_ok), str(art_ok),
		str(layout_ok), str(info_ok), str(about_ok), layout_detail,
	])
	main.queue_free()
	quit(0 if home_ok and settings_ok and rules_ok and trials_ok and art_ok \
		and layout_ok and info_ok and about_ok else 1)
