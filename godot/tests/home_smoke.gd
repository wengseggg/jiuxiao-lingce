extends SceneTree

## Web-parity home smoke: both hero selectors, the preset strip, the
## battle_requested payload used by main.gd, and the unified home layout:
## menu width <= 230, no opaque black menu backdrop, hero art covering the
## viewport, no out-of-bounds controls.

const HomeScreenScript := preload("res://scripts/ui/home_screen.gd")
const LayoutChecks := preload("res://tests/ui_layout_checks.gd")

const MENU_MAX_WIDTH := 230.0
const MENU_MIN_HEIGHT := 400.0
const MENU_LEFT_LIMIT := 30.0
const HERO_ART_MIN_COVER := 0.7
const VIEW := Vector2(1280, 720)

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
	if home.size.x <= 0.0 or home.size.y <= 0.0:
		home.size = VIEW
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

	var menu := _find_left_menu_column(home)
	var blacks := LayoutChecks.opaque_black_blocks(home, VIEW)
	var menu_ok: bool = menu != null and menu.size.x <= MENU_MAX_WIDTH and blacks.is_empty()
	var art_ok: bool = _has_hero_backdrop(home)
	var bounds := LayoutChecks.out_of_bounds(home, VIEW)
	var layout_ok: bool = LayoutChecks.has_full_backdrop(home, VIEW) and bounds.is_empty() \
		and menu != null and _find_button_with_label(home, "以身入局") != null
	print("HOME heroes=%s presets=%s chixiao=%s battle=%s menu_w=%s menu_ok=%s art=%s layout=%s bounds=%s blacks=%s" % [
		str(hero_ok), str(preset_ok), str(chixiao_ok), str(battle_ok),
		str(menu.size.x if menu != null else -1.0), str(menu_ok), str(art_ok),
		str(layout_ok), str(bounds), str(blacks),
	])
	home.queue_free()
	quit(0 if hero_ok and preset_ok and chixiao_ok and battle_ok and menu_ok and art_ok and layout_ok else 1)

## The left menu rail is found from a real menu entry, so the check survives
## container-based rewrites of the home screen.
func _find_left_menu_column(home: Control) -> Control:
	var entry := _find_button_with_label(home, "以身入局")
	if entry == null:
		return null
	var node: Node = entry
	while node != null:
		if node is Control:
			var control := node as Control
			if control.size.x > 1.0 and control.size.x <= MENU_MAX_WIDTH \
					and control.size.y >= MENU_MIN_HEIGHT:
				return control
		node = node.get_parent()
	return null

func _find_button_with_label(node: Node, needle: String) -> Button:
	if node is Button and _node_has_label_text(node, needle):
		return node as Button
	for child in node.get_children():
		var found := _find_button_with_label(child, needle)
		if found != null:
			return found
	return null

func _node_has_label_text(node: Node, needle: String) -> bool:
	if node is Label and String((node as Label).text) == needle:
		return true
	for child in node.get_children():
		if _node_has_label_text(child, needle):
			return true
	return false

func _has_hero_backdrop(home: Control) -> bool:
	var view_area: float = home.size.x * home.size.y
	if view_area <= 0.0:
		view_area = VIEW.x * VIEW.y
	for child in home.get_children():
		if child is TextureRect:
			var art := child as TextureRect
			if art.texture != null and art.size.x * art.size.y >= view_area * HERO_ART_MIN_COVER:
				return true
	return false
