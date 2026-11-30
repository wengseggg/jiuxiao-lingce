class_name HomeScreen
extends Control

signal quick_battle_requested
signal deck_editor_requested

const HERO_ART := "res://assets/heroes/chixiao.webp"
const CARD_ART := "res://assets/cards/ling_hu.webp"

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var base := ColorRect.new()
	base.color = Color("#070b12")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#0d1b2a"), Color("#101a20"), Color("#080b12")])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.width = 1600
	grad_tex.height = 900
	grad_tex.fill_from = Vector2(0, 0)
	grad_tex.fill_to = Vector2(1, 1)
	var bg := TextureRect.new()
	bg.texture = grad_tex
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)

	if ResourceLoader.exists(HERO_ART):
		var art := TextureRect.new()
		art.texture = load(HERO_ART)
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.offset_left = 760
		art.offset_top = 0
		art.offset_right = 0
		art.offset_bottom = 0
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(0.9, 0.9, 0.95, 0.55)
		add_child(art)
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.05, 0.08, 0.45)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.offset_left = 760
		add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 36)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	margin.add_child(columns)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 16)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)

	var kicker := Label.new()
	kicker.text = "东方神话 · 卡牌对战"
	kicker.add_theme_font_size_override("font_size", 20)
	kicker.add_theme_color_override("font_color", Color("#c9973d"))
	left.add_child(kicker)

	var title := Label.new()
	title.text = "九霄灵策"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	left.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "守卷人 · 青岚     /     龙渊君 · 赤霄"
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color("#c7d6d1"))
	left.add_child(subtitle)

	var line := HSeparator.new()
	line.custom_minimum_size = Vector2(0, 2)
	left.add_child(line)

	var intro := Label.new()
	intro.text = "本命牌 + 任选单门派 + 中立牌。\n以符阵、法宝与灵兽，争夺九霄命火。"
	intro.add_theme_font_size_override("font_size", 22)
	intro.add_theme_color_override("font_color", Color("#9fb1ad"))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(500, 90)
	left.add_child(intro)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	left.add_child(spacer)

	var start := _menu_button("开始对局", "守卷人 · 玄门预组")
	start.pressed.connect(func(): quick_battle_requested.emit())
	left.add_child(start)

	var deck := _menu_button("卡组编成", "调整本命牌、门派与额外卡区")
	deck.pressed.connect(func(): deck_editor_requested.emit())
	left.add_child(deck)

	var footer := Label.new()
	footer.text = "v%s  ·  Godot 单机原型" % str(ProjectSettings.get_setting("application/config/version", "1.0"))
	footer.add_theme_font_size_override("font_size", 15)
	footer.add_theme_color_override("font_color", Color("#63736f"))
	left.add_child(footer)

	var right := Control.new()
	right.custom_minimum_size = Vector2(380, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)

	var quote := Label.new()
	quote.text = "「卷中自有星河，\n  落笔即是天命。」"
	quote.add_theme_font_size_override("font_size", 24)
	quote.add_theme_color_override("font_color", Color("#e8d7ad"))
	quote.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	quote.offset_left = 0
	quote.offset_top = -160
	quote.offset_right = 390
	quote.offset_bottom = -80
	quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(quote)

func _menu_button(title: String, subtitle: String) -> Button:
	var button := Button.new()
	button.text = "%s\n%s" % [title, subtitle]
	button.custom_minimum_size = Vector2(440, 78)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color("#f3dfb0"))
	button.add_theme_color_override("font_hover_color", Color("#fff1c9"))
	button.add_theme_stylebox_override("normal", _style(Color("#111c23"), Color("#33463f")))
	button.add_theme_stylebox_override("hover", _style(Color("#1b2a2d"), Color("#c9973d")))
	button.add_theme_stylebox_override("pressed", _style(Color("#263b35"), Color("#f3dfb0")))
	button.add_theme_stylebox_override("focus", _style(Color("#1b2a2d"), Color("#f3dfb0")))
	return button

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style
