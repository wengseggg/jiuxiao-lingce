class_name CardView
extends Button

signal detail_requested(card_id: String)

## Full-art card surface for the battlefield/hand. Effect text is tooltip-only.

var _selected := false
var _exhausted := false
var _card_id := ""

func setup(card_id: String, card_data: Dictionary, art: Texture2D, size: Vector2, show_stats: bool = true, extra_keywords: Array = []) -> void:
	_card_id = card_id
	custom_minimum_size = size
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	clip_contents = true
	flat = false
	text = ""
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "%s\n%s" % [String(card_data.get("name", card_id)), String(card_data.get("text", ""))]
	_apply_style(Color(0.035, 0.065, 0.075, 0.97), Color(0.70, 0.55, 0.30, 0.95), 2)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	resized.connect(func(): pivot_offset = size * 0.5)
	var s: float = clampf(size.x / 108.0, 0.66, 1.25)
	var faction := String(card_data.get("faction", "中立"))
	var card_type := String(card_data.get("type", "monster"))
	var fac_color := _faction_color(faction)

	var bg := ColorRect.new()
	bg.color = Color("#081317")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	if art != null:
		var image := TextureRect.new()
		image.texture = art
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(image)
	else:
		var wash := ColorRect.new()
		wash.color = fac_color.darkened(0.58)
		wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(wash)
		var glow := ColorRect.new()
		glow.color = Color(fac_color.r, fac_color.g, fac_color.b, 0.28)
		glow.set_anchors_preset(Control.PRESET_CENTER)
		glow.offset_left = -54
		glow.offset_top = -54
		glow.offset_right = 54
		glow.offset_bottom = 54
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(glow)
		var glyph := Label.new()
		var type_glyph := {"monster": "灵", "spell": "术", "trap": "符", "field": "境", "artifact": "宝"}
		glyph.text = String(type_glyph.get(card_type, "策"))
		glyph.add_theme_font_size_override("font_size", int(30 * s))
		glyph.add_theme_color_override("font_color", fac_color.lightened(0.25))
		glyph.add_theme_color_override("font_outline_color", Color("#080b0e"))
		glyph.add_theme_constant_override("outline_size", 5)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(glyph)

	# Inner gilt frame, like the HTML card shell.
	var inner := Panel.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 3
	inner.offset_top = 3
	inner.offset_right = -3
	inner.offset_bottom = -3
	var inner_style := StyleBoxFlat.new()
	inner_style.bg_color = Color(0, 0, 0, 0)
	inner_style.border_color = Color(0.92, 0.79, 0.47, 0.55)
	inner_style.set_border_width_all(1)
	inner_style.set_corner_radius_all(5)
	inner.add_theme_stylebox_override("panel", inner_style)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inner)

	if card_type == "monster":
		var shade := ColorRect.new()
		shade.color = Color(0.015, 0.025, 0.035, 0.82)
		shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		shade.offset_top = -size.y * 0.38
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)
	else:
		var top_shade := ColorRect.new()
		top_shade.color = Color(0.015, 0.025, 0.035, 0.46)
		top_shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
		top_shade.offset_bottom = size.y * 0.30
		top_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(top_shade)

	# Cost gem.
	var cost_panel := Panel.new()
	cost_panel.position = Vector2(4, 4)
	cost_panel.size = Vector2(23 * s, 23 * s)
	var cost_style := StyleBoxFlat.new()
	cost_style.bg_color = Color(0.07, 0.10, 0.10, 0.96)
	cost_style.border_color = Color(0.92, 0.78, 0.44, 0.95)
	cost_style.set_border_width_all(1)
	cost_style.set_corner_radius_all(int(5 * s))
	cost_panel.add_theme_stylebox_override("panel", cost_style)
	cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cost_panel)
	var cost := Label.new()
	cost.text = str(int(card_data.get("cost", 0)))
	cost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", int(14 * s))
	cost.add_theme_color_override("font_color", Color("#ffe1a0"))
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_panel.add_child(cost)

	# Faction / type ribbon.
	var type_text: String = String({"monster": "灵兽", "spell": "术法", "trap": "符阵", "field": "异象", "artifact": "法宝"}.get(card_type, "卡牌"))
	var meta := Label.new()
	meta.text = "%s · %s" % [type_text, faction]
	meta.position = Vector2(5, 29 * s)
	meta.size = Vector2(62 * s, 12 * s)
	meta.add_theme_font_size_override("font_size", int(8 * s))
	meta.add_theme_color_override("font_color", fac_color.lightened(0.22))
	meta.clip_text = true
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(meta)

	# Keyword chips, top-right.
	var keywords := HBoxContainer.new()
	keywords.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	keywords.offset_left = -58 * s
	keywords.offset_right = -4
	keywords.offset_top = 4
	keywords.alignment = BoxContainer.ALIGNMENT_END
	keywords.add_theme_constant_override("separation", 2)
	keywords.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var keys: Array = Array(card_data.get("keywords", [])).duplicate()
	for k in extra_keywords:
		if not keys.has(k):
			keys.append(k)
	for key in keys.slice(0, 2):
		var chip := Label.new()
		chip.text = _keyword_glyph(String(key))
		chip.add_theme_font_size_override("font_size", int(10 * s))
		chip.add_theme_color_override("font_color", Color("#0b1014"))
		chip.add_theme_stylebox_override("normal", _chip_style(String(key)))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keywords.add_child(chip)
	add_child(keywords)

	# Name plate.
	var plate := Panel.new()
	plate.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	plate.offset_top = -25 * s
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(0.025, 0.055, 0.06, 0.94)
	plate_style.border_color = Color(0.74, 0.60, 0.34, 0.75)
	plate_style.border_width_top = 1
	plate.add_theme_stylebox_override("panel", plate_style)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var name := Label.new()
	name.text = String(card_data.get("name", card_id))
	name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	name.offset_left = 5
	name.offset_right = -24 * s
	name.offset_top = -20 * s
	name.offset_bottom = -2
	name.add_theme_font_size_override("font_size", int(11 * s))
	name.add_theme_color_override("font_color", Color("#f3dfb0"))
	name.add_theme_color_override("font_outline_color", Color("#080b0e"))
	name.add_theme_constant_override("outline_size", 3)
	name.clip_text = true
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name)

	if show_stats and card_type == "monster":
		var stats := Label.new()
		stats.text = "攻 %d   命 %d" % [int(card_data.get("atk", 0)), int(card_data.get("hp", 0))]
		stats.position = Vector2(4, size.y - 36 * s)
		stats.size = Vector2(size.x - 8, 14 * s)
		stats.z_index = 5
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stats.add_theme_font_size_override("font_size", int(9 * s))
		stats.add_theme_color_override("font_color", Color("#e8f3ea"))
		stats.add_theme_color_override("font_outline_color", Color("#080b0e"))
		stats.add_theme_constant_override("outline_size", 3)
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(stats)

	# Small detail affordance in the name plate.
	var detail := Button.new()
	detail.text = "详"
	detail.add_theme_font_size_override("font_size", int(9 * s))
	detail.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	detail.offset_left = -21 * s
	detail.offset_top = -21 * s
	detail.offset_right = -3
	detail.offset_bottom = -3
	detail.mouse_filter = Control.MOUSE_FILTER_STOP
	detail.add_theme_stylebox_override("normal", _mini_style(Color(0.06, 0.10, 0.10, 0.95), Color(0.62, 0.54, 0.36, 0.9)))
	detail.add_theme_stylebox_override("hover", _mini_style(Color(0.12, 0.18, 0.16, 0.95), Color("#f3dfb0")))
	detail.pressed.connect(func(): detail_requested.emit(_card_id))
	add_child(detail)

func _on_hover(entered: bool) -> void:
	if disabled:
		return
	z_index = 20 if entered else 0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(1.06, 1.06) if entered else Vector2.ONE, 0.10)

func set_selected(value: bool) -> void:
	_selected = value
	if value:
		_apply_style(Color(0.10, 0.14, 0.15, 0.98), Color("#f3dfb0"), 3)
	else:
		_apply_style(Color(0.06, 0.09, 0.12, 0.95), Color(0.20, 0.28, 0.26, 1.0), 1)

func set_exhausted(value: bool) -> void:
	_exhausted = value
	modulate = Color(0.55, 0.55, 0.6) if value else Color.WHITE

func _apply_style(fill: Color, border: Color, width: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("normal", style)
	add_theme_stylebox_override("hover", style)
	add_theme_stylebox_override("pressed", style)
	add_theme_stylebox_override("focus", style)

func _mini_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	return style

func _chip_style(key: String) -> StyleBoxFlat:
	var colors := {
		"shield": Color("#8fd7ff"),
		"guard": Color("#ffd28a"),
		"pierce": Color("#ff9b9b"),
		"spell": Color("#c9b6ff"),
		"dragon": Color("#8fe2a8"),
	}
	var style := StyleBoxFlat.new()
	style.bg_color = colors.get(key, Color("#c7d6d1"))
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	return style

func _keyword_glyph(key: String) -> String:
	match key:
		"shield": return "盾"
		"guard": return "守"
		"pierce": return "贯"
		"spell": return "法"
		"dragon": return "龙"
		"trap": return "符"
		_: return "·"

func _faction_color(faction: String) -> Color:
	match faction:
		"玄门": return Color("#8fffe0")
		"四海": return Color("#7fe8ff")
		"山精": return Color("#8be081")
		"九幽": return Color("#c9a7ff")
		"雷部": return Color("#ffe08a")
		_: return Color("#c7d6d1")
