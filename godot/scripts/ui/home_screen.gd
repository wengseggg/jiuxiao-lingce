class_name HomeScreen
extends Control

signal quick_battle_requested
signal deck_editor_requested
signal gallery_requested
signal rules_requested
signal settings_requested

const HERO_ART := "res://assets/heroes/chixiao.webp"

func _ready() -> void:
	_build_ui()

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
		bg.modulate = Color(0.72, 0.80, 0.84, 0.55)
		add_child(bg)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.07, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.02, 0.06, 0.08, 0.95), Color(0.02, 0.05, 0.07, 0.30), Color(0.01, 0.02, 0.03, 0.85)])
	gradient.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = gradient
	grad_tex.width = 1280
	grad_tex.height = 720
	grad_tex.fill_from = Vector2(0, 0)
	grad_tex.fill_to = Vector2(1, 0)
	var grad_rect := TextureRect.new()
	grad_rect.texture = grad_tex
	grad_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grad_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(grad_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	margin.add_child(columns)

	var menu_panel := PanelContainer.new()
	menu_panel.custom_minimum_size = Vector2(286, 0)
	var menu_style := StyleBoxFlat.new()
	menu_style.bg_color = Color(0.03, 0.07, 0.08, 0.82)
	menu_style.border_color = Color(0.30, 0.48, 0.40, 0.55)
	menu_style.set_border_width_all(1)
	menu_style.set_corner_radius_all(10)
	menu_style.content_margin_left = 14
	menu_style.content_margin_right = 14
	menu_style.content_margin_top = 14
	menu_style.content_margin_bottom = 14
	menu_panel.add_theme_stylebox_override("panel", menu_style)
	columns.add_child(menu_panel)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 7)
	menu_panel.add_child(menu)

	var brand := Label.new()
	brand.text = "九霄"
	brand.add_theme_font_size_override("font_size", 34)
	brand.add_theme_color_override("font_color", Color("#f3dfb0"))
	menu.add_child(brand)
	var brand_sub := Label.new()
	brand_sub.text = "JIU XIAO LING CE"
	brand_sub.add_theme_font_size_override("font_size", 10)
	brand_sub.add_theme_color_override("font_color", Color("#7f958d"))
	menu.add_child(brand_sub)

	var line := HSeparator.new()
	menu.add_child(line)
	var group_label := Label.new()
	group_label.text = "对局功能"
	group_label.add_theme_font_size_override("font_size", 12)
	group_label.add_theme_color_override("font_color", Color("#9fb1ad"))
	menu.add_child(group_label)

	var battle_button := _menu_entry("战", "开始对局", "守卷人 · 玄门预组")
	battle_button.pressed.connect(func(): quick_battle_requested.emit())
	menu.add_child(battle_button)
	var deck_button := _menu_entry("卷", "灵策编辑", "30 张 · 本命 / 门派")
	deck_button.pressed.connect(func(): deck_editor_requested.emit())
	menu.add_child(deck_button)
	var gallery := _menu_entry("鉴", "卡牌图鉴", "249 张 · 全卡收录")
	gallery.pressed.connect(func(): gallery_requested.emit())
	menu.add_child(gallery)
	var rules := _menu_entry("诀", "玩法说明", "召唤 · 符阵 · 修为")
	rules.pressed.connect(func(): rules_requested.emit())
	menu.add_child(rules)
	var settings := _menu_entry("设", "设置", "版本 · 显示 · 信息")
	settings.pressed.connect(func(): settings_requested.emit())
	menu.add_child(settings)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(spacer)
	var current := Label.new()
	current.text = "当前角色\n守卷人 · 青岚"
	current.add_theme_font_size_override("font_size", 15)
	current.add_theme_color_override("font_color", Color("#c7d6d1"))
	menu.add_child(current)
	var version := Label.new()
	version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "2.8"))
	version.add_theme_font_size_override("font_size", 11)
	version.add_theme_color_override("font_color", Color("#5f716b"))
	menu.add_child(version)

	var wall := VBoxContainer.new()
	wall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wall.add_theme_constant_override("separation", 8)
	columns.add_child(wall)
	var kicker := Label.new()
	kicker.text = "EASTERN MYTH × CARD DUEL"
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", Color("#c9973d"))
	wall.add_child(kicker)
	var title := Label.new()
	title.text = "九霄灵策"
	title.add_theme_font_size_override("font_size", 78)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	wall.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "东方神话   ·   修为预算   ·   连锁做场"
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color("#b8cbc4"))
	wall.add_child(subtitle)
	var rule := Label.new()
	rule.text = "本命牌 + 任选单门派 + 中立牌\n以符阵、法宝与灵兽，争夺九霄命火。"
	rule.add_theme_font_size_override("font_size", 18)
	rule.add_theme_color_override("font_color", Color("#9fb1ad"))
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wall.add_child(rule)
	var wall_spacer := Control.new()
	wall_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wall.add_child(wall_spacer)

	var deck_strip := HBoxContainer.new()
	deck_strip.add_theme_constant_override("separation", 10)
	wall.add_child(deck_strip)
	var deck_info := Label.new()
	deck_info.text = "当前预组  ·  守卷人 / 玄门\n30 张主卡组 + 3 张额外"
	deck_info.add_theme_font_size_override("font_size", 14)
	deck_info.add_theme_color_override("font_color", Color("#c7d6d1"))
	deck_strip.add_child(deck_info)
	var launch := Button.new()
	launch.text = "进入对局"
	launch.custom_minimum_size = Vector2(180, 48)
	launch.add_theme_font_size_override("font_size", 20)
	launch.pressed.connect(func(): quick_battle_requested.emit())
	deck_strip.add_child(launch)

func _menu_entry(glyph: String, title: String, sub: String) -> Button:
	var button := Button.new()
	button.text = "%s   %s\n     %s" % [glyph, title, sub]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 58)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("#e8d7ad"))
	button.add_theme_color_override("font_hover_color", Color("#fff1c9"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.10, 0.10, 0.65)
	normal.border_color = Color(0.18, 0.30, 0.26, 0.55)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 10
	normal.content_margin_right = 8
	var hover := normal.duplicate()
	hover.bg_color = Color(0.10, 0.18, 0.15, 0.85)
	hover.border_color = Color("#c9973d")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", hover)
	return button
