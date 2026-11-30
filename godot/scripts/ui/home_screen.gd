class_name HomeScreen
extends Control

signal battle_requested(hero_id: String, faction: String, deck: Array, extra: Array)
signal trials_requested
signal deck_editor_requested
signal gallery_requested
signal rules_requested
signal settings_requested

## Web-home parity: left grouped menu, centered wordmark, two hero labels over
## the CG, bottom preset strip and a single AI start panel.

const HERO_ART := "res://assets/heroes/main-menu.webp"
const UTILITY_HEIGHT := 34

var game_data: GameData
var selected_hero_id := "qinglan"
var selected_preset_code := ""
var preset_buttons: Array = []
var hero_buttons: Dictionary = {}
var role_label: Label
var preset_box: HBoxContainer
var status_label: Label
var start_button: Button

func _ready() -> void:
	if game_data == null:
		game_data = GameData.load_default()
	selected_hero_id = "qinglan"
	_build_ui()
	_sync_selected_preset()
	_apply_preset_highlight()
	_refresh_hero_state()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = Color("#050a0d")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)

	if ResourceLoader.exists(HERO_ART):
		var bg := TextureRect.new()
		bg.texture = load(HERO_ART)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(0.96, 0.94, 1.0, 0.88)
		add_child(bg)

	var left_shade := ColorRect.new()
	left_shade.color = Color(0.01, 0.025, 0.035, 0.74)
	left_shade.anchor_left = 0
	left_shade.anchor_right = 0.27
	left_shade.anchor_top = 0
	left_shade.anchor_bottom = 1
	add_child(left_shade)
	var top_shade := ColorRect.new()
	top_shade.color = Color(0.01, 0.02, 0.03, 0.46)
	top_shade.anchor_left = 0
	top_shade.anchor_right = 1
	top_shade.anchor_top = 0
	top_shade.anchor_bottom = 0.17
	add_child(top_shade)
	var bottom_shade := ColorRect.new()
	bottom_shade.color = Color(0.01, 0.02, 0.03, 0.72)
	bottom_shade.anchor_left = 0
	bottom_shade.anchor_right = 1
	bottom_shade.anchor_top = 0.72
	bottom_shade.anchor_bottom = 1
	add_child(bottom_shade)

	_build_brand()
	_build_utility()
	_build_title()
	_build_menu()
	_build_hero_labels()
	_build_preset_strip()
	_build_action_panel()

func _brand_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 12)
	panel.size = Vector2(286, 66)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.06, 0.07, 0.72)
	style.border_color = Color(0.72, 0.52, 0.25, 0.34)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	return panel

func _build_brand() -> void:
	var panel := _brand_panel()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var seal := Label.new()
	seal.text = "九"
	seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.custom_minimum_size = Vector2(38, 38)
	seal.add_theme_font_size_override("font_size", 24)
	seal.add_theme_color_override("font_color", Color("#ffe2a1"))
	var seal_style := StyleBoxFlat.new()
	seal_style.bg_color = Color(0.05, 0.09, 0.09, 0.9)
	seal_style.border_color = Color("#b98b3e")
	seal_style.set_border_width_all(1)
	seal_style.set_corner_radius_all(19)
	seal.add_theme_stylebox_override("normal", seal_style)
	row.add_child(seal)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	row.add_child(words)
	var title := Label.new()
	title.text = "九霄灵策"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	words.add_child(title)
	var sub := Label.new()
	sub.text = "JIU XIAO LING CE"
	sub.add_theme_font_size_override("font_size", 9)
	sub.add_theme_color_override("font_color", Color("#8fa39b"))
	words.add_child(sub)

func _build_utility() -> void:
	var row := HBoxContainer.new()
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.offset_left = -492
	row.offset_right = -18
	row.offset_top = 14
	row.offset_bottom = 14 + UTILITY_HEIGHT
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	row.add_child(_utility_button("阵", "传送阵", _on_portal))
	row.add_child(_utility_button("乐", "音乐", _on_music))
	row.add_child(_utility_button("全", "全屏", _on_fullscreen))
	row.add_child(_utility_button("设", "设置", func(): settings_requested.emit()))

func _utility_button(glyph: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = "%s  %s" % [glyph, text]
	button.custom_minimum_size = Vector2(108, UTILITY_HEIGHT)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("#f2e2bf"))
	button.add_theme_stylebox_override("normal", _glass_style(Color(0.03, 0.07, 0.08, 0.82), Color(0.34, 0.28, 0.18, 0.62)))
	button.add_theme_stylebox_override("hover", _glass_style(Color(0.10, 0.14, 0.12, 0.92), Color("#c9973d")))
	button.pressed.connect(action)
	return button

func _build_title() -> void:
	var kicker := Label.new()
	kicker.text = "EASTERN MYTH × CARD DUEL"
	kicker.set_anchors_preset(Control.PRESET_TOP_WIDE)
	kicker.offset_top = 18
	kicker.offset_bottom = 40
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 13)
	kicker.add_theme_color_override("font_color", Color("#c9973d"))
	add_child(kicker)
	var title := Label.new()
	title.text = "九霄灵策"
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 34
	title.offset_bottom = 112
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 62)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	title.add_theme_color_override("font_outline_color", Color("#090b0e"))
	title.add_theme_constant_override("outline_size", 8)
	add_child(title)
	var subtitle := Label.new()
	subtitle.text = "东方神话      ·      修为预算      ·      连锁做场"
	subtitle.set_anchors_preset(Control.PRESET_TOP_WIDE)
	subtitle.offset_top = 108
	subtitle.offset_bottom = 134
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color("#c7d6d1"))
	add_child(subtitle)

func _build_menu() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 88)
	panel.size = Vector2(296, 570)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.035, 0.04, 0.78)
	style.border_color = Color(0.22, 0.34, 0.30, 0.48)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	box.add_child(_group_label("对局功能"))
	box.add_child(_menu_entry("身", "以身入局", "账号 · 6 个卡组槽", _start_battle))
	box.add_child(_menu_entry("卷", "灵策编辑", "30 张 · 本命 / 门派", func(): deck_editor_requested.emit()))
	box.add_child(_menu_entry("鉴", "卡牌图鉴", "249 张 · 全卡收录", func(): gallery_requested.emit()))
	box.add_child(_menu_entry("门", "门派系列", "六大门派 · 自由编成", _on_factions))
	box.add_child(_menu_entry("诀", "玩法说明", "召唤 · 连锁 · 修为", func(): rules_requested.emit()))
	box.add_child(_menu_entry("炼", "上古试炼", "机制教学 · 实战残局", func(): trials_requested.emit()))

	box.add_child(_group_label("联机与其他"))
	var create_room := _menu_entry("联", "创建房间", "邀请好友对战", _on_online)
	create_room.disabled = true
	create_room.tooltip_text = "联机后置，当前为单机版。"
	box.add_child(create_room)
	var join_room := _menu_entry("入", "加入房间", "输入房间号", _on_online)
	join_room.disabled = true
	join_room.tooltip_text = "联机后置，当前为单机版。"
	box.add_child(join_room)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	role_label = Label.new()
	role_label.add_theme_font_size_override("font_size", 12)
	role_label.add_theme_color_override("font_color", Color("#8fa39b"))
	role_label.text = "当前角色\n守卷人 · 青岚"
	box.add_child(role_label)
	var version := Label.new()
	version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "3.5"))
	version.add_theme_font_size_override("font_size", 10)
	version.add_theme_color_override("font_color", Color("#5f716b"))
	box.add_child(version)

func _group_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("#8fa39b"))
	label.custom_minimum_size = Vector2(0, 18)
	return label

func _menu_entry(glyph: String, title: String, sub: String, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 52)
	button.add_theme_stylebox_override("normal", _glass_style(Color(0.035, 0.075, 0.075, 0.64), Color(0.15, 0.26, 0.22, 0.62)))
	button.add_theme_stylebox_override("hover", _glass_style(Color(0.09, 0.15, 0.12, 0.9), Color("#c9973d")))
	button.add_theme_stylebox_override("pressed", _glass_style(Color(0.05, 0.11, 0.10, 0.92), Color("#e8c574")))
	button.add_theme_stylebox_override("focus", _glass_style(Color(0.05, 0.11, 0.10, 0.92), Color("#e8c574")))
	button.pressed.connect(action)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -8
	row.offset_top = 5
	row.offset_bottom = -5
	row.add_theme_constant_override("separation", 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var icon := Label.new()
	icon.text = glyph
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.custom_minimum_size = Vector2(32, 32)
	icon.add_theme_font_size_override("font_size", 17)
	icon.add_theme_color_override("font_color", Color("#f3dfb0"))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.add_theme_color_override("font_color", Color("#f1e2ba"))
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(title_label)
	var sub_label := Label.new()
	sub_label.text = sub
	sub_label.add_theme_font_size_override("font_size", 10)
	sub_label.add_theme_color_override("font_color", Color("#8fa39b"))
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(sub_label)
	return button

func _build_hero_labels() -> void:
	hero_buttons["chixiao"] = _hero_button("chixiao", "龙渊君 · 赤霄", "四海 · 四海龙脉的执剑者", Vector2(320, 440), Vector2(330, 104))
	hero_buttons["qinglan"] = _hero_button("qinglan", "守卷人 · 青岚", "玄门 · 天书第九卷的守夜人", Vector2(820, 382), Vector2(360, 112))

func _hero_button(hero_id: String, title: String, sub: String, pos: Vector2, size: Vector2) -> Button:
	var button := Button.new()
	button.position = pos
	button.size = size
	button.add_theme_stylebox_override("normal", _glass_style(Color(0.01, 0.03, 0.04, 0.42), Color(0.35, 0.28, 0.17, 0.32)))
	button.add_theme_stylebox_override("hover", _glass_style(Color(0.06, 0.10, 0.09, 0.72), Color("#c9973d")))
	button.add_theme_stylebox_override("pressed", _glass_style(Color(0.05, 0.09, 0.08, 0.82), Color("#e8c574")))
	button.pressed.connect(func(): _select_hero(hero_id))
	add_child(button)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_right = -8
	box.offset_top = 6
	box.offset_bottom = -5
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var kicker := Label.new()
	kicker.text = sub
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", Color("#b8cbc4"))
	kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(kicker)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 25)
	name_label.add_theme_color_override("font_color", Color("#f3dfb0"))
	name_label.add_theme_color_override("font_outline_color", Color("#080b0e"))
	name_label.add_theme_constant_override("outline_size", 5)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	var power := Dictionary(game_data.hero(hero_id).get("power", {}))
	var badge := Label.new()
	badge.text = "%s   ·   职业技能 · Lv1" % String(power.get("name", "职业技能"))
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", Color("#e8c574"))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(badge)
	return button

func _build_preset_strip() -> void:
	var caption := Label.new()
	caption.text = "当前预组  ·  点击切换"
	caption.position = Vector2(320, 548)
	caption.size = Vector2(220, 20)
	caption.add_theme_font_size_override("font_size", 12)
	caption.add_theme_color_override("font_color", Color("#c9d7d2"))
	add_child(caption)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(320, 570)
	scroll.size = Vector2(600, 88)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	preset_box = HBoxContainer.new()
	preset_box.custom_minimum_size = Vector2(0, 86)
	preset_box.add_theme_constant_override("separation", 6)
	scroll.add_child(preset_box)
	_refresh_preset_strip()

func _build_action_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(932, 532)
	panel.size = Vector2(330, 158)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.035, 0.04, 0.78)
	style.border_color = Color(0.22, 0.34, 0.30, 0.48)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var mode := Label.new()
	mode.text = "AI 对战  ·  单人模式"
	mode.add_theme_font_size_override("font_size", 13)
	mode.add_theme_color_override("font_color", Color("#c7d6d1"))
	box.add_child(mode)
	var diff := HBoxContainer.new()
	diff.add_theme_constant_override("separation", 6)
	box.add_child(diff)
	var diff_label := Label.new()
	diff_label.text = "AI 难度"
	diff_label.add_theme_font_size_override("font_size", 11)
	diff_label.add_theme_color_override("font_color", Color("#8fa39b"))
	diff.add_child(diff_label)
	var hard := Label.new()
	hard.text = "普通"
	hard.add_theme_font_size_override("font_size", 11)
	hard.add_theme_color_override("font_color", Color("#f3dfb0"))
	diff.add_child(hard)
	start_button = Button.new()
	start_button.text = "进入对局\nAI 对战 · 本地开局"
	start_button.custom_minimum_size = Vector2(0, 54)
	start_button.add_theme_font_size_override("font_size", 17)
	start_button.add_theme_stylebox_override("normal", _action_style(Color("#c9973d"), Color("#ffe2a1")))
	start_button.add_theme_stylebox_override("hover", _action_style(Color("#e0ae52"), Color("#fff6d8")))
	start_button.add_theme_stylebox_override("pressed", _action_style(Color("#9a6c28"), Color("#f3dfb0")))
	start_button.pressed.connect(_start_battle)
	box.add_child(start_button)
	status_label = Label.new()
	status_label.text = "原创东方神话卡牌 · 249 张卡池 · 30 张牌组"
	status_label.add_theme_font_size_override("font_size", 9)
	status_label.add_theme_color_override("font_color", Color("#6f847d"))
	box.add_child(status_label)
	var footer := Label.new()
	footer.text = "原创东方神话卡牌 · 249 张卡池 · 30 张牌组 · AI 对战"
	footer.position = Vector2(320, 690)
	footer.size = Vector2(800, 20)
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color("#6f847d"))
	add_child(footer)

func _refresh_preset_strip() -> void:
	if preset_box == null or game_data == null:
		return
	for child in preset_box.get_children():
		child.queue_free()
	preset_buttons.clear()
	var presets := game_data.presets_for(selected_hero_id)
	for preset in presets:
		var code := String(preset.get("code", ""))
		var button := Button.new()
		button.custom_minimum_size = Vector2(112, 84)
		button.text = "%s\n%s" % [code, String(preset.get("name", ""))]
		button.tooltip_text = String(preset.get("tagline", ""))
		button.add_theme_font_size_override("font_size", 11)
		button.add_theme_stylebox_override("normal", _glass_style(Color(0.035, 0.07, 0.075, 0.82), Color(0.20, 0.30, 0.26, 0.7)))
		button.add_theme_stylebox_override("hover", _glass_style(Color(0.08, 0.13, 0.11, 0.92), Color("#c9973d")))
		button.add_theme_stylebox_override("pressed", _glass_style(Color(0.06, 0.11, 0.09, 0.92), Color("#e8c574")))
		button.pressed.connect(func(): _select_preset(code))
		preset_box.add_child(button)
		preset_buttons.append({"code": code, "button": button})
	_apply_preset_highlight()

func _apply_preset_highlight() -> void:
	for entry in preset_buttons:
		var button: Button = entry["button"]
		var selected: bool = String(entry["code"]) == selected_preset_code
		var style := _glass_style(Color(0.10, 0.14, 0.10, 0.94) if selected else Color(0.035, 0.07, 0.075, 0.82), Color("#e8c574") if selected else Color(0.20, 0.30, 0.26, 0.7))
		button.add_theme_stylebox_override("normal", style)

func _sync_selected_preset() -> void:
	if game_data == null:
		return
	var presets := game_data.presets_for(selected_hero_id)
	if presets.is_empty():
		selected_preset_code = ""
		return
	if not presets.any(func(p): return String(p.get("code", "")) == selected_preset_code):
		selected_preset_code = String(presets[0].get("code", ""))

func _select_hero(hero_id: String) -> void:
	selected_hero_id = hero_id
	selected_preset_code = ""
	_sync_selected_preset()
	_apply_preset_highlight()
	_refresh_hero_state()
	_refresh_preset_strip()

func _select_preset(code: String) -> void:
	selected_preset_code = code
	_apply_preset_highlight()
	_refresh_hero_state()

func _refresh_hero_state() -> void:
	for hero_id in hero_buttons.keys():
		var button: Button = hero_buttons[hero_id]
		var selected := String(hero_id) == selected_hero_id
		var style := _glass_style(Color(0.06, 0.10, 0.09, 0.78) if selected else Color(0.01, 0.03, 0.04, 0.38), Color("#e8c574") if selected else Color(0.35, 0.28, 0.17, 0.32))
		button.add_theme_stylebox_override("normal", style)
	var hero := game_data.hero(selected_hero_id)
	if role_label != null:
		role_label.text = "当前角色\n%s" % String(hero.get("name", selected_hero_id))

func _start_battle() -> void:
	_sync_selected_preset()
	var preset := {}
	for p in game_data.presets_for(selected_hero_id):
		if String(p.get("code", "")) == selected_preset_code:
			preset = p
			break
	if preset.is_empty():
		return
	battle_requested.emit(
		selected_hero_id, String(preset.get("faction", "玄门")),
		Array(preset.get("deck", [])), Array(preset.get("extra", []))
	)

func _on_portal() -> void:
	_set_status("传送阵：联机入口后置，当前使用单机对局。")

func _on_music() -> void:
	_set_status("音乐模块将在后续版本接入。")

func _on_fullscreen() -> void:
	if DisplayServer.get_name() != "headless":
		var next := DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(next)

func _on_factions() -> void:
	_set_status("门派系列：当前卡池已包含玄门 / 四海 / 山精 / 九幽 / 雷部 / 中立。")

func _on_online() -> void:
	_set_status("联机后置，当前为单机版。")

func _set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text
		status_label.add_theme_color_override("font_color", Color("#ffd28a"))

func _glass_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _action_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
