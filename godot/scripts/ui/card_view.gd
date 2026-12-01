class_name CardView
extends Button

signal detail_requested(card_id: String)

## Full-art card surface for the battlefield/hand. Effect text is tooltip-only.

# 门派徽记（与主页/编成页共用 assets/ui/badges/*.svg）
const FACTION_BADGE := {
	"玄门": "res://assets/ui/badges/badge_men.svg",
	"四海": "res://assets/ui/badges/badge_hai.svg",
	"山精": "res://assets/ui/badges/badge_forest.svg",
	"九幽": "res://assets/ui/badges/badge_ghost.svg",
	"雷部": "res://assets/ui/badges/badge_thunder.svg",
	"中立": "res://assets/ui/badges/badge_neutral.svg",
}

# 统一视觉 token：深青底 + 金 + 青玉 + 灰绿文字（与主页 CTA / 全界面一致）
const C_GOLD := Color(0.910, 0.773, 0.455)
# 卡牌类型只靠外框颜色区分，不在卡面写类型文字。
const FACTION_LABEL := {"玄门": "玄门", "四海": "四海", "山精": "沧澜山", "九幽": "九幽谷", "雷部": "紫霄阁", "中立": "中立"}
const TYPE_COLORS := {
	"monster": Color("#5ec9a6"),   # 灵兽（后续改生灵）青玉
	"spell": Color("#6fa8ff"),     # 术法（后续改法术）湛蓝
	"trap": Color("#d77b8b"),      # 符阵 绯红
	"field": Color("#b08bd6"),     # 异象 紫
	"artifact": Color("#e2b25f"),  # 法宝 琥珀
}
const C_GOLD_DIM := Color(0.700, 0.550, 0.300)
const C_ROSE := Color(1.000, 0.624, 0.624)
const C_TEXT := Color(0.949, 0.875, 0.690)

static var _badge_cache: Dictionary = {}

var _selected := false
var _type_color: Color = C_GOLD_DIM
var _exhausted := false
var _targetable := false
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
	var s: float = clampf(size.x / 108.0, 0.66, 1.25)
	var pad := roundf(4.0 * s)
	var faction := String(card_data.get("faction", "中立"))
	var card_type := String(card_data.get("type", "monster"))
	var type_color := type_color_for(card_type)
	_type_color = type_color
	var fac_color := _faction_color(faction)
	_apply_style(Color(0.035, 0.065, 0.075, 0.97), type_color.darkened(0.18), 3)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	gui_input.connect(_on_card_drag)
	resized.connect(func(): pivot_offset = size * 0.5)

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

	# Cost gem（统一 14s 字号 / 4s 内边距）。
	var cost_panel := Panel.new()
	cost_panel.position = Vector2(pad, pad)
	cost_panel.size = Vector2(22.0 * s, 22.0 * s)
	var cost_style := StyleBoxFlat.new()
	cost_style.bg_color = Color(0.06, 0.11, 0.11, 0.96)
	cost_style.border_color = C_GOLD
	cost_style.set_border_width_all(2)
	cost_style.set_corner_radius_all(int(6 * s))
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

	# 门派角标（SVG 徽记，右上角；缺图时退回门派首字）。
	var badge_size := roundf(18.0 * s)
	var badge_pos := Vector2(size.x - pad - badge_size, pad)
	var badge_panel := Panel.new()
	badge_panel.position = badge_pos - Vector2(1, 1)
	badge_panel.size = Vector2(badge_size + 2.0, badge_size + 2.0)
	var badge_panel_style := StyleBoxFlat.new()
	badge_panel_style.bg_color = Color(0.02, 0.05, 0.06, 0.55)
	badge_panel_style.set_corner_radius_all(int((badge_size + 2.0) * 0.5))
	badge_panel.add_theme_stylebox_override("panel", badge_panel_style)
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge_panel)
	var badge := TextureRect.new()
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(badge_size, badge_size)
	badge.texture = _badge_texture(faction)
	badge.position = badge_pos
	badge.size = Vector2(badge_size, badge_size)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	if badge.texture == null:
		var fallback := Label.new()
		fallback.text = String(FACTION_LABEL.get(faction, faction)).substr(0, 1)
		fallback.position = badge.position
		fallback.size = badge.size
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback.add_theme_font_size_override("font_size", int(10 * s))
		fallback.add_theme_color_override("font_color", fac_color)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fallback)

	# 种族签：灵兽/修士等占这一格；不再写「灵兽」这种大类型。
	var tribe := String(card_data.get("tribe", ""))
	if tribe != "":
		var race_label := Label.new()
		race_label.text = tribe
		race_label.position = Vector2(pad, 27.0 * s)
		race_label.size = Vector2(46.0 * s, 12.0 * s)
		race_label.add_theme_font_size_override("font_size", int(8.5 * s))
		race_label.add_theme_color_override("font_color", fac_color.lightened(0.28))
		race_label.clip_text = true
		race_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(race_label)

	# Keyword chips, top-right below the faction badge.
	var keywords := HBoxContainer.new()
	keywords.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	keywords.offset_left = -58 * s
	keywords.offset_right = -pad
	keywords.offset_top = 26.0 * s
	keywords.offset_bottom = 42.0 * s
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

	# Name plate（统一 11s 字号 / 上下 4s 内边距）。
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
	name.offset_right = -22 * s
	name.offset_top = -20 * s
	name.offset_bottom = -3
	name.add_theme_font_size_override("font_size", int(11 * s))
	name.add_theme_color_override("font_color", C_TEXT)
	name.add_theme_color_override("font_outline_color", Color("#080b0e"))
	name.add_theme_constant_override("outline_size", 3)
	name.clip_text = true
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name)

	if show_stats and card_type == "monster":
		# 攻击力在左下、命在右下，左右对称。
		var corner_w := 34.0 * s
		var corner_y := size.y - 41.0 * s
		var atk := Label.new()
		atk.text = "攻 %d" % int(card_data.get("atk", 0))
		atk.position = Vector2(pad, corner_y)
		atk.size = Vector2(corner_w, 14.0 * s)
		atk.z_index = 5
		atk.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		atk.add_theme_font_size_override("font_size", int(9.5 * s))
		atk.add_theme_color_override("font_color", Color("#ffd9a0"))
		atk.add_theme_color_override("font_outline_color", Color("#080b0e"))
		atk.add_theme_constant_override("outline_size", 3)
		atk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(atk)
		var hp := Label.new()
		hp.text = "命 %d" % int(card_data.get("hp", 0))
		hp.position = Vector2(size.x - pad - corner_w, corner_y)
		hp.size = Vector2(corner_w, 14.0 * s)
		hp.z_index = 5
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp.add_theme_font_size_override("font_size", int(9.5 * s))
		hp.add_theme_color_override("font_color", Color("#bdf0d4"))
		hp.add_theme_color_override("font_outline_color", Color("#080b0e"))
		hp.add_theme_constant_override("outline_size", 3)
		hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hp)

	# 详情按钮（统一 9s 字号 / 3px 内边距）。
	var detail := Button.new()
	detail.text = "详"
	detail.add_theme_font_size_override("font_size", int(9 * s))
	detail.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	detail.offset_left = -19 * s
	detail.offset_top = -19 * s
	detail.offset_right = -3
	detail.offset_bottom = -3
	detail.mouse_filter = Control.MOUSE_FILTER_STOP
	detail.add_theme_color_override("font_color", C_TEXT)
	detail.add_theme_stylebox_override("normal", _mini_style(Color(0.06, 0.10, 0.10, 0.95), Color(0.62, 0.54, 0.36, 0.9)))
	detail.add_theme_stylebox_override("hover", _mini_style(Color(0.12, 0.18, 0.16, 0.95), C_TEXT))
	detail.pressed.connect(func(): detail_requested.emit(_card_id))
	add_child(detail)

static func type_color_for(card_type: String) -> Color:
	return Color(TYPE_COLORS.get(card_type, C_GOLD_DIM))

func _on_card_drag(event: InputEvent) -> void:
	# 卡面按钮会吃掉触摸拖动；把拖动转给最近的 ScrollContainer，
	# 这样在卡池任意卡面上都能上下翻动，同时保留点击。
	var drag_y := 0.0
	if event is InputEventScreenDrag:
		drag_y = event.relative.y
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		drag_y = event.relative.y
	if absf(drag_y) < 0.5:
		return
	var node: Node = get_parent()
	while node != null and not (node is ScrollContainer):
		node = node.get_parent()
	if node is ScrollContainer:
		node.scroll_vertical -= int(drag_y)
		accept_event()

func _on_hover(entered: bool) -> void:
	if disabled:
		return
	z_index = 20 if entered else 0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(1.06, 1.06) if entered else Vector2.ONE, 0.10)

## 选中：金边加粗 + 提亮；目标：玫红边；不可出牌：灰边压暗。
func set_selected(value: bool) -> void:
	_selected = value
	_refresh_state()

func set_exhausted(value: bool) -> void:
	_exhausted = value
	_refresh_state()

func set_targetable(value: bool) -> void:
	_targetable = value
	_refresh_state()

func set_unplayable(value: bool) -> void:
	disabled = value
	_refresh_state()

func _refresh_state() -> void:
	if _selected:
		_apply_style(Color(0.10, 0.15, 0.145, 0.98), C_GOLD, 3)
	elif _targetable:
		_apply_style(Color(0.13, 0.075, 0.08, 0.98), C_ROSE, 3)
	else:
		_apply_style(Color(0.035, 0.065, 0.075, 0.97), _type_color.darkened(0.18), 3)
	if _exhausted:
		modulate = Color(0.55, 0.57, 0.60, 1.0)
	elif disabled:
		modulate = Color(0.62, 0.65, 0.64, 1.0)
	else:
		modulate = Color.WHITE

func _apply_style(fill: Color, border: Color, width: int) -> void:
	add_theme_stylebox_override("normal", _style(fill, border, width))
	add_theme_stylebox_override("hover", _style(fill.lightened(0.08), border.lightened(0.20), width))
	add_theme_stylebox_override("pressed", _style(fill.darkened(0.10), border, width))
	add_theme_stylebox_override("focus", _style(fill, border, width))
	var dim := fill.darkened(0.35)
	dim.a = fill.a
	add_theme_stylebox_override("disabled", _style(dim, Color(0.24, 0.30, 0.29, 0.85), 1))

func _style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(maxi(1, width))
	style.set_corner_radius_all(6)
	return style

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
		"rush": return "突"
		"tuner": return "调"
		"elusive": return "隐"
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

func _badge_texture(faction: String) -> Texture2D:
	var path := String(FACTION_BADGE.get(faction, FACTION_BADGE["中立"]))
	if _badge_cache.has(path):
		return _badge_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_badge_cache[path] = tex
	return tex
