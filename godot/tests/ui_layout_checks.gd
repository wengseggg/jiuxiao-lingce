extends RefCounted

## 全界面布局回归的共享只读工具：查找控件、检查越界 / 不透明大黑块 / 底图，
## 以及卡面 CardView 的字段自检。只被 tests/*.gd 预加载使用，不参与游戏逻辑。

# ---------------------------------------------------------------- 查找控件

static func buttons(root: Node) -> Array:
	var found: Array = []
	_collect_buttons(root, found)
	return found

static func _collect_buttons(node: Node, found: Array) -> void:
	if node is Button:
		found.append(node as Button)
	for child in node.get_children():
		_collect_buttons(child, found)

static func labels(root: Node) -> Array:
	var found: Array = []
	_collect_labels(root, found)
	return found

static func _collect_labels(node: Node, found: Array) -> void:
	if node is Label:
		found.append(node as Label)
	for child in node.get_children():
		_collect_labels(child, found)

static func find_button(root: Node, text_value: String) -> Button:
	for button in buttons(root):
		if String(button.text) == text_value:
			return button
	return null

static func find_button_containing(root: Node, needle: String) -> Button:
	for button in buttons(root):
		if String(button.text).contains(needle):
			return button
	return null

static func find_label(root: Node, text_value: String) -> Label:
	for label in labels(root):
		if String(label.text) == text_value:
			return label
	return null

static func find_label_containing(root: Node, needle: String) -> Label:
	for label in labels(root):
		if String(label.text).contains(needle):
			return label
	return null

static func count_labels_containing(root: Node, needle: String) -> int:
	var total := 0
	for label in labels(root):
		if String(label.text).contains(needle):
			total += 1
	return total

## 整棵子树里所有 Label / Button 文本，便于一次断言多个关键字。
static func texts(root: Node) -> String:
	var parts := PackedStringArray()
	for label in labels(root):
		parts.append(String(label.text))
	for button in buttons(root):
		parts.append(String(button.text))
	return "\n".join(parts)

## CardView 是带 detail_requested 信号的 Button（图鉴 / 编成 / 战斗共用）。
static func card_faces(root: Node) -> Array:
	var found: Array = []
	_collect_card_faces(root, found)
	return found

static func _collect_card_faces(node: Node, found: Array) -> void:
	if node is Button and node.has_signal("detail_requested"):
		found.append(node as Button)
	for child in node.get_children():
		_collect_card_faces(child, found)

static func has_scroll(root: Node) -> bool:
	if root is ScrollContainer:
		return true
	for child in root.get_children():
		if has_scroll(child):
			return true
	return false

# ---------------------------------------------------------------- 布局检查

## 返回越界控件描述数组（空数组 = 全部在 1280×720 视口内）。
## 跳过：TextureRect 装饰、ScrollContainer 内部可滚动内容、clip_contents 子树。
static func out_of_bounds(root: Control, viewport: Vector2, tolerance: float = 6.0) -> Array:
	var problems: Array = []
	_scan_bounds(root, viewport, tolerance, problems, false)
	return problems

static func _scan_bounds(node: Node, viewport: Vector2, tolerance: float, problems: Array, clipped: bool) -> void:
	for child in node.get_children():
		if not (child is Control):
			continue
		var control := child as Control
		if not control.is_visible_in_tree():
			continue
		if not clipped and not (control is TextureRect):
			var rect := control.get_global_rect()
			if rect.size.x > 0.0 and rect.size.y > 0.0:
				if rect.position.x < -tolerance or rect.position.y < -tolerance \
						or rect.end.x > viewport.x + tolerance or rect.end.y > viewport.y + tolerance:
					problems.append("%s rect=%s" % [String(control.get_path()), str(rect)])
		if control is ScrollContainer:
			continue
		_scan_bounds(control, viewport, tolerance, problems, clipped or control.clip_contents)

## 返回「不透明近黑大块」描述数组。整页底图 / 全屏弹层遮罩（覆盖 >= 90% 视口）
## 以及半透明 scrim 都放行，只抓真正的大黑框。
static func opaque_black_blocks(root: Control, viewport: Vector2) -> Array:
	var problems: Array = []
	_scan_black(root, viewport, problems)
	return problems

static func _scan_black(node: Node, viewport: Vector2, problems: Array) -> void:
	var min_area: float = 200.0 * 120.0
	var page_area: float = viewport.x * viewport.y
	for child in node.get_children():
		if child is ColorRect:
			var rect := child as ColorRect
			if rect.is_visible_in_tree() and _is_opaque_black(rect.color):
				var area := rect.get_global_rect().size.x * rect.get_global_rect().size.y
				if area >= min_area and area < page_area * 0.90:
					problems.append("%s color=%s" % [String(rect.get_path()), str(rect.color)])
		elif child is PanelContainer:
			var panel := child as PanelContainer
			if panel.is_visible_in_tree():
				var style := panel.get_theme_stylebox("panel")
				if style is StyleBoxFlat:
					var bg := (style as StyleBoxFlat).bg_color
					var area := panel.get_global_rect().size.x * panel.get_global_rect().size.y
					if _is_opaque_black(bg) and area >= min_area and area < page_area * 0.90:
						problems.append("%s style_bg=%s" % [String(panel.get_path()), str(bg)])
		_scan_black(child, viewport, problems)

static func _is_opaque_black(color: Color) -> bool:
	return color.a >= 0.97 and maxf(maxf(color.r, color.g), color.b) <= 0.06

## 页面是否有铺满视口的底图（ColorRect 或 TextureRect），避免「黑底空界面」。
static func has_full_backdrop(root: Control, viewport: Vector2) -> bool:
	for child in root.get_children():
		if not (child is Control):
			continue
		var control := child as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		if rect.size.x < viewport.x * 0.98 or rect.size.y < viewport.y * 0.98:
			continue
		if control is ColorRect and (control as ColorRect).color.a >= 0.5:
			return true
		if control is TextureRect and (control as TextureRect).texture != null:
			return true
	return false

# ---------------------------------------------------------------- 卡面自检

## 检查一张 CardView 的字段：名称 / 费用 / 类型 / 攻命 / 「详」/ 门派徽记不遮字。
static func card_view_report(card: Button, data: Dictionary) -> Dictionary:
	var report := {
		"name": false,
		"cost": false,
		"type": false,
		"type_absent": false,
		"race": false,
		"stats": false,
		"stats_sym": false,
		"detail": false,
		"badge": false,
		"badge_clear": false,
	}
	var name_text := String(data.get("name", ""))
	var cost_text := str(int(data.get("cost", 0)))
	var type_text := String({
		"monster": "灵兽", "spell": "术法", "trap": "符阵",
		"field": "异象", "artifact": "法宝",
	}.get(String(data.get("type", "")), "卡牌"))
	var name_label: Label = null
	var cost_panel: Control = null
	var type_label_found := false
	var atk_label: Label = null
	var hp_label: Label = null
	var tribe_text := String(data.get("tribe", ""))
	for label in labels(card):
		var text := String(label.text)
		if name_label == null and text == name_text:
			name_label = label
			report["name"] = true
		if text == type_text:
			type_label_found = true
		if tribe_text != "" and text == tribe_text:
			report["race"] = true
		if text == cost_text and label.get_parent() is Panel:
			cost_panel = label.get_parent() as Control
			report["cost"] = true
		if text.begins_with("攻 "):
			atk_label = label
		if text.begins_with("命 "):
			hp_label = label
	report["stats"] = atk_label != null and hp_label != null
	if atk_label != null and hp_label != null:
		var ar := atk_label.get_global_rect()
		var hr := hp_label.get_global_rect()
		report["stats_sym"] = absf(ar.position.y - hr.position.y) <= 2.0 \
			and ar.position.x < card.get_global_rect().get_center().x \
			and hr.position.x > card.get_global_rect().get_center().x
	report["detail"] = find_button(card, "详") != null
	report["type_absent"] = not type_label_found
	var frame_box := card.get_theme_stylebox("normal")
	if frame_box is StyleBoxFlat:
		var border: Color = (frame_box as StyleBoxFlat).border_color
		report["type"] = border.a > 0.5 and border.s > 0.25

	var badge_rect := Rect2()
	var badge_found := false
	for child in card.get_children():
		if child is TextureRect:
			var texture_rect := child as TextureRect
			if texture_rect.texture != null and texture_rect.size.x > 0.0 and texture_rect.size.x <= 26.0:
				badge_found = true
				badge_rect = texture_rect.get_global_rect()
	report["badge"] = badge_found
	if badge_found:
		var badge_clear := false
		if name_label != null:
			badge_clear = not badge_rect.intersects(name_label.get_global_rect(), true)
			if cost_panel != null:
				badge_clear = badge_clear and not badge_rect.intersects(cost_panel.get_global_rect(), true)
		report["badge_clear"] = badge_clear and card.get_global_rect().encloses(badge_rect)
	return report

## 在一棵界面树里找第一张卡面，返回 [CardView, card_id]；找不到返回空数组。
static func first_card_face(root: Node) -> Array:
	var found := card_faces(root)
	if found.is_empty():
		return []
	return [found[0]]
