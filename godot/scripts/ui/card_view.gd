class_name CardView
extends Button

## Full-art card surface for the battlefield/hand. Effect text is tooltip-only.

var _selected := false
var _exhausted := false

func setup(card_id: String, card_data: Dictionary, art: Texture2D, size: Vector2, show_stats: bool = true, extra_keywords: Array = []) -> void:
	custom_minimum_size = size
	clip_contents = true
	flat = false
	text = ""
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "%s\n%s" % [String(card_data.get("name", card_id)), String(card_data.get("text", ""))]
	_apply_style(Color(0.06, 0.09, 0.12, 0.95), Color(0.20, 0.28, 0.26, 1.0), 1)

	var bg := ColorRect.new()
	bg.color = Color("#0e1820")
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

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.78)
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -size.y * 0.42
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var cost := Label.new()
	cost.text = str(int(card_data.get("cost", 0)))
	cost.add_theme_font_size_override("font_size", 22)
	cost.add_theme_color_override("font_color", Color("#ffe2a1"))
	cost.add_theme_color_override("font_outline_color", Color("#10151a"))
	cost.add_theme_constant_override("outline_size", 6)
	cost.position = Vector2(6, 2)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cost)

	var keywords := HBoxContainer.new()
	keywords.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	keywords.offset_left = -78
	keywords.offset_right = -6
	keywords.offset_top = 4
	keywords.alignment = BoxContainer.ALIGNMENT_END
	keywords.add_theme_constant_override("separation", 2)
	keywords.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var keys: Array = Array(card_data.get("keywords", [])).duplicate()
	for k in extra_keywords:
		if not keys.has(k):
			keys.append(k)
	for key in keys.slice(0, 3):
		var chip := Label.new()
		chip.text = _keyword_glyph(String(key))
		chip.add_theme_font_size_override("font_size", 13)
		chip.add_theme_color_override("font_color", Color("#0b1014"))
		chip.add_theme_stylebox_override("normal", _chip_style(String(key)))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keywords.add_child(chip)
	add_child(keywords)

	var name := Label.new()
	name.text = String(card_data.get("name", card_id))
	name.add_theme_font_size_override("font_size", 15)
	name.add_theme_color_override("font_color", Color("#f3dfb0"))
	name.add_theme_color_override("font_outline_color", Color("#080b0e"))
	name.add_theme_constant_override("outline_size", 4)
	name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	name.offset_left = 6
	name.offset_right = -6
	name.offset_top = -24
	name.offset_bottom = -2
	name.clip_text = true
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name)

	if show_stats:
		var stats := Label.new()
		stats.text = "攻 %d   命 %d" % [int(card_data.get("atk", 0)), int(card_data.get("hp", 0))]
		stats.add_theme_font_size_override("font_size", 15)
		stats.add_theme_color_override("font_color", Color("#e8f3ea"))
		stats.add_theme_color_override("font_outline_color", Color("#080b0e"))
		stats.add_theme_constant_override("outline_size", 4)
		stats.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		stats.offset_left = -92
		stats.offset_top = -44
		stats.offset_right = -6
		stats.offset_bottom = -24
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(stats)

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
