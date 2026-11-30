extends SceneTree

## Web-parity home smoke: both hero selectors, the preset strip, and the
## battle_requested payload used by main.gd.

const HomeScreenScript := preload("res://scripts/ui/home_screen.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var home = HomeScreenScript.new()
	var emitted: Array = []
	home.battle_requested.connect(func(hero_id: String, faction: String, deck: Array, extra: Array):
		emitted.append([hero_id, faction, deck, extra])
	)
	get_root().add_child(home)
	await process_frame
	await process_frame
	var hero_ok: bool = home.hero_buttons.size() == 2
	var preset_ok: bool = home.preset_box.get_child_count() == 5
	home._select_hero("chixiao")
	await process_frame
	var chixiao_ok: bool = home.selected_hero_id == "chixiao" and home.preset_box.get_child_count() == 5
	home._select_preset(String(home.game_data.presets_for("chixiao")[0].get("code", "")))
	home._start_battle()
	var battle_ok: bool = emitted.size() == 1 \
		and String(emitted[0][0]) == "chixiao" \
		and Array(emitted[0][2]).size() == 30
	print("HOME heroes=%s presets=%s chixiao=%s battle=%s" % [
		str(hero_ok), str(preset_ok), str(chixiao_ok), str(battle_ok),
	])
	home.queue_free()
	quit(0 if hero_ok and preset_ok and chixiao_ok and battle_ok else 1)
