extends SceneTree

## UI 布局回归（QA 验收用，独立冒烟）：
## 1. 主页左侧菜单列宽 <= 230，且左侧没有不透明大黑底。
## 2. 主页有铺满视口的立绘背景（防止整屏大黑底）。
## 3. 战斗页五格支援槽存在（异象 / 符阵 ×3 / 法宝）。
## 4. 我方异象在左、敌方异象在右。
## 5. 侧堆 label 存在：卡组 / 秘境 / 冥府（敌我各一组）。
##
## 运行：godot --headless --path . --script res://tests/ui_layout_regression.gd
## 注：home_smoke.gd / battle_ui_smoke.gd 已包含同样的断言，test.sh 会自动覆盖；
## 本文件用于单独快速复验布局项。

const GameDataScript := preload("res://scripts/core/game_data.gd")
const HomeScreenScript := preload("res://scripts/ui/home_screen.gd")
const BattleScreenScript := preload("res://scripts/ui/battle_screen.gd")

const MENU_MAX_WIDTH := 230.0
const MENU_MIN_HEIGHT := 400.0
const MENU_LEFT_LIMIT := 30.0
const HERO_ART_MIN_COVER := 0.7
const OPAQUE_ALPHA := 0.85
const VIEW_SIZE := Vector2(1280, 720)

var failures: Array = []
var checks := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await _test_home_layout()
	await _test_battle_layout()
	if failures.is_empty():
		print("UI LAYOUT PASS  (%d checks)" % checks)
		quit(0)
	else:
		for failure in failures:
			printerr("FAIL: " + String(failure))
		printerr("%d/%d checks failed" % [failures.size(), checks])
		quit(1)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

# --- 主页 -------------------------------------------------------------------

func _test_home_layout() -> void:
	var home = HomeScreenScript.new()
	get_root().add_child(home)
	if home.size.x <= 0.0 or home.size.y <= 0.0:
		home.size = VIEW_SIZE
	await process_frame
	await process_frame

	var menu := _find_left_menu_column(home)
	var menu_w := -1.0
	if menu != null:
		menu_w = menu.size.x
	_check(menu != null, "主页左侧菜单列应存在（从菜单项『以身入局』向上定位）")
	_check(menu != null and menu_w <= MENU_MAX_WIDTH, "主页菜单宽应 <= 230，实际 %.1f" % menu_w)
	_check(_has_no_black_backdrop(home), "主页左侧不应有不透明大黑底")

	var view_area: float = home.size.x * home.size.y
	if view_area <= 0.0:
		view_area = VIEW_SIZE.x * VIEW_SIZE.y
	_check(_has_hero_backdrop(home), "主页应有覆盖视口的立绘背景，避免整屏大黑底")
	print("HOME menu_w=%.1f view=%s view_area=%.0f" % [menu_w, str(home.size), view_area])

	home.queue_free()
	await process_frame

# --- 战斗页 -----------------------------------------------------------------

func _test_battle_layout() -> void:
	var data: GameData = GameDataScript.load_default()
	var screen = BattleScreenScript.new()
	screen.game_data = data
	get_root().add_child(screen)
	if screen.size.x <= 0.0 or screen.size.y <= 0.0:
		screen.size = VIEW_SIZE
		await process_frame
	await process_frame

	var player_zones: Array = screen.player_zone_labels
	var enemy_zones: Array = screen.enemy_zone_labels
	print("BATTLE player_zones=%d enemy_zones=%d" % [player_zones.size(), enemy_zones.size()])
	_check(player_zones.size() == 5, "我方支援槽应为 5 格，实际 %d" % player_zones.size())
	_check(enemy_zones.size() == 5, "敌方支援槽应为 5 格，实际 %d" % enemy_zones.size())

	if player_zones.size() == 5 and enemy_zones.size() == 5:
		var player_anomaly := player_zones[0] as Label
		var enemy_anomaly := enemy_zones[0] as Label
		var player_weapon := player_zones[4] as Label
		var enemy_weapon := enemy_zones[4] as Label
		_check(player_anomaly != null and String(player_anomaly.text).begins_with("异象"),
			"我方第 1 格应为异象，实际 '%s'" % _label_text(player_anomaly))
		_check(enemy_anomaly != null and String(enemy_anomaly.text).begins_with("异象"),
			"敌方第 1 格应为异象，实际 '%s'" % _label_text(enemy_anomaly))
		_check(player_weapon != null and String(player_weapon.text).begins_with("法宝"),
			"我方第 5 格应为法宝，实际 '%s'" % _label_text(player_weapon))
		_check(enemy_weapon != null and String(enemy_weapon.text).begins_with("法宝"),
			"敌方第 5 格应为法宝，实际 '%s'" % _label_text(enemy_weapon))
		if player_anomaly != null and enemy_anomaly != null:
			var player_x := player_anomaly.get_global_rect().position.x
			var enemy_x := enemy_anomaly.get_global_rect().position.x
			print("BATTLE anomaly_x player=%.1f enemy=%.1f" % [player_x, enemy_x])
			_check(player_x < enemy_x, "我方异象应在左、敌方异象在右（我方 %.1f / 敌方 %.1f）" % [player_x, enemy_x])

	_check(_label_starts_with(screen.enemy_deck_label, "卡组"), "敌方侧堆应有『卡组』label")
	_check(_label_starts_with(screen.enemy_extra_label, "秘境"), "敌方侧堆应有『秘境』label")
	_check(_label_starts_with(screen.enemy_grave_label, "冥府"), "敌方侧堆应有『冥府』label")
	_check(_label_starts_with(screen.player_deck_label, "卡组"), "我方侧堆应有『卡组』label")
	_check(_label_starts_with(screen.player_extra_label, "秘境"), "我方侧堆应有『秘境』label")
	_check(_label_starts_with(screen.player_grave_label, "冥府"), "我方侧堆应有『冥府』label")

	screen.queue_free()
	await process_frame

# --- helpers ----------------------------------------------------------------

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

func _has_no_black_backdrop(home: Control) -> bool:
	return not _find_opaque_black_column(home)

func _find_opaque_black_column(node: Node) -> bool:
	if node is ColorRect:
		var rect := node as ColorRect
		if _is_left_column_block(rect) and rect.color.a > OPAQUE_ALPHA and _is_dark(rect.color):
			return true
	elif node is PanelContainer:
		var panel := node as PanelContainer
		var style := panel.get_theme_stylebox("panel")
		if style is StyleBoxFlat and _is_left_column_block(panel):
			var bg := (style as StyleBoxFlat).bg_color
			if bg.a > OPAQUE_ALPHA and _is_dark(bg):
				return true
	for child in node.get_children():
		if _find_opaque_black_column(child):
			return true
	return false

func _is_left_column_block(control: Control) -> bool:
	return control.position.x <= MENU_LEFT_LIMIT \
		and control.size.x <= 400.0 \
		and control.size.y >= 300.0

func _is_dark(color: Color) -> bool:
	return maxf(maxf(color.r, color.g), color.b) <= 0.08

func _has_hero_backdrop(home: Control) -> bool:
	var view_area: float = home.size.x * home.size.y
	if view_area <= 0.0:
		view_area = VIEW_SIZE.x * VIEW_SIZE.y
	for child in home.get_children():
		if child is TextureRect:
			var art := child as TextureRect
			if art.texture != null and art.size.x * art.size.y >= view_area * HERO_ART_MIN_COVER:
				return true
	return false

func _label_starts_with(label: Variant, prefix: String) -> bool:
	if label == null or not (label is Label):
		return false
	return String((label as Label).text).begins_with(prefix)

func _label_text(label: Variant) -> String:
	if label == null or not (label is Label):
		return "<null>"
	return String((label as Label).text)
