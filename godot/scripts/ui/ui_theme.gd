class_name UITheme
extends RefCounted

## 非战斗界面的统一设计系统（深青 + 金 + 青玉）。
## 只放设计 token 与控件工厂，不含任何玩法/数据逻辑：
##   - build_page() 负责「底 + 安全边距 + 根 VBox」
##   - title/body/muted/section/divider 负责排版层级
##   - panel()/badge()/button() 负责面板、徽章、按钮三套工厂
##   - faction_badge() 复用 assets/ui/badges/*.svg
## 视觉基准与主页 / 卡组编成页一致。

# ---- 设计 token -----------------------------------------------------------
const INK := Color(0.027, 0.067, 0.086)        # #071116 深青底
const INK_DEEP := Color(0.015, 0.035, 0.045)   # 压暗层 / 弹层遮罩
const GOLD := Color(0.910, 0.773, 0.455)       # #e8c574 主金
const GOLD_BRIGHT := Color(1.0, 0.886, 0.631)  # #ffe2a1 高光金
const JADE := Color(0.471, 0.906, 0.824)       # #78e7d2 青玉
const TEXT := Color(0.875, 0.910, 0.890)       # #dfe8e3 正文
const MUTED := Color(0.561, 0.639, 0.608)      # #8fa39b 次级文字
const SUBTLE := Color(0.435, 0.518, 0.490)     # #6f847d 弱化文字
const DANGER := Color(1.0, 0.608, 0.608)       # #ff9b9b 警示
const OK := Color(0.624, 0.910, 0.780)         # #9fe8c7 通过
const SPIRIT := Color(0.788, 0.655, 1.0)       # #c9a7ff 额外 / 九幽

# ---- 页面骨架 -------------------------------------------------------------
const SAFE_LEFT := 28
const SAFE_RIGHT := 68     # 给 main.gd 右上角「←」留位
const PAGE_RIGHT := 28
const PAGE_TOP := 18
const PAGE_BOTTOM := 20
const CARD_RADIUS := 8

const CORNER_DECOR := "res://assets/ui/decor/home_corner_topleft.svg"
const FACTION_BADGE := {
	"玄门": "res://assets/ui/badges/badge_men.svg",
	"四海": "res://assets/ui/badges/badge_hai.svg",
	"山精": "res://assets/ui/badges/badge_forest.svg",
	"九幽": "res://assets/ui/badges/badge_ghost.svg",
	"雷部": "res://assets/ui/badges/badge_thunder.svg",
	"中立": "res://assets/ui/badges/badge_neutral.svg",
}

static var _badge_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}

# ---- 页面骨架工厂 ---------------------------------------------------------

## 给一个非战斗界面铺好深青底、安全边距和根 VBox。返回的 VBox 由调用方填充。
static func build_page(host: Control) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)

	_add_corner_decor(host, false)
	_add_corner_decor(host, true)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", SAFE_LEFT)
	margin.add_theme_constant_override("margin_right", SAFE_RIGHT)
	margin.add_theme_constant_override("margin_top", PAGE_TOP)
	margin.add_theme_constant_override("margin_bottom", PAGE_BOTTOM)
	host.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	return root

## 顶部标题行：左标题 + 可选副标题，右侧留给调用方追加筛选控件。
static func header_row(title_text: String, subtitle: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(title_label(title_text))
	if subtitle != "":
		row.add_child(subtitle_label(subtitle))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	return row

# ---- 文字层级 -------------------------------------------------------------

static func title_label(text_value: String, size: int = 28) -> Label:
	var label := Label.new()
	label.text = text_value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", GOLD)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func subtitle_label(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", MUTED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func body_label(text_value: String, size: int = 16) -> Label:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", TEXT)
	label.add_theme_constant_override("line_spacing", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func muted_label(text_value: String, size: int = 13) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", MUTED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## 分节标题：左侧青玉短竖条 + 金色小标题。
static func section_label(text_value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var bar := ColorRect.new()
	bar.color = JADE
	bar.custom_minimum_size = Vector2(3, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", GOLD)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return row

static func footer_hint(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", SUBTLE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func divider() -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.28)
	rect.custom_minimum_size = Vector2(0, 1)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

# ---- 面板 / 徽章 ----------------------------------------------------------

## kind: card（默认）/ raised（强调）/ inset（内嵌暗槽）
static func panel_style(kind: String = "card") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(CARD_RADIUS)
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	match kind:
		"raised":
			style.bg_color = Color(0.035, 0.078, 0.094, 0.94)
			style.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.46)
		"inset":
			style.bg_color = Color(0.012, 0.030, 0.038, 0.72)
			style.border_color = Color(JADE.r, JADE.g, JADE.b, 0.24)
		_:
			style.bg_color = Color(0.027, 0.067, 0.086, 0.80)
			style.border_color = Color(JADE.r, JADE.g, JADE.b, 0.30)
	return style

static func panel(kind: String = "card") -> PanelContainer:
	var container := PanelContainer.new()
	container.add_theme_stylebox_override("panel", panel_style(kind))
	return container

## kind: gold（默认）/ jade / muted / spirit / danger
static func chip_style(kind: String = "gold") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(4)
	style.set_border_width_all(1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	match kind:
		"jade":
			style.bg_color = Color(0.047, 0.129, 0.122, 0.92)
			style.border_color = Color(JADE.r, JADE.g, JADE.b, 0.55)
		"muted":
			style.bg_color = Color(0.055, 0.078, 0.075, 0.80)
			style.border_color = Color(MUTED.r, MUTED.g, MUTED.b, 0.38)
		"spirit":
			style.bg_color = Color(0.086, 0.067, 0.129, 0.92)
			style.border_color = Color(SPIRIT.r, SPIRIT.g, SPIRIT.b, 0.55)
		"danger":
			style.bg_color = Color(0.141, 0.059, 0.059, 0.92)
			style.border_color = Color(DANGER.r, DANGER.g, DANGER.b, 0.55)
		_:
			style.bg_color = Color(0.106, 0.090, 0.043, 0.92)
			style.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	return style

static func badge(text_value: String, kind: String = "gold") -> Label:
	var label := Label.new()
	label.text = text_value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", _chip_text_color(kind))
	label.add_theme_stylebox_override("normal", chip_style(kind))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func _chip_text_color(kind: String) -> Color:
	match kind:
		"jade": return JADE
		"muted": return MUTED
		"spirit": return SPIRIT
		"danger": return DANGER
		_: return GOLD_BRIGHT

# ---- 按钮 -----------------------------------------------------------------

## kind: normal（默认）/ cta（主行动，金底深字）/ ghost（弱化）/ danger
static func button(text_value: String, kind: String = "normal") -> Button:
	var control := Button.new()
	control.text = text_value
	style_button(control, kind)
	return control

static func style_button(control: Button, kind: String = "normal") -> void:
	control.focus_mode = Control.FOCUS_NONE
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var fill_normal := Color(0.035, 0.075, 0.085, 0.86)
	var fill_hover := Color(0.090, 0.150, 0.130, 0.94)
	var fill_pressed := Color(0.055, 0.110, 0.100, 0.94)
	var border_normal := Color(GOLD.r, GOLD.g, GOLD.b, 0.42)
	var border_hover := GOLD
	var border_pressed := GOLD_BRIGHT
	var font_normal := Color(0.960, 0.900, 0.760)
	var font_hover := GOLD_BRIGHT
	var font_size := 15
	match kind:
		"cta":
			fill_normal = GOLD
			fill_hover = GOLD_BRIGHT
			fill_pressed = Color(0.600, 0.420, 0.160)
			border_normal = GOLD_BRIGHT
			border_hover = Color(1.0, 0.960, 0.850)
			border_pressed = GOLD
			font_normal = Color(0.055, 0.082, 0.070)
			font_hover = Color(0.055, 0.082, 0.070)
			font_size = 16
		"ghost":
			fill_normal = Color(0.0, 0.0, 0.0, 0.0)
			fill_hover = Color(0.090, 0.150, 0.130, 0.80)
			fill_pressed = Color(0.055, 0.110, 0.100, 0.80)
			border_normal = Color(0.0, 0.0, 0.0, 0.0)
			border_hover = Color(GOLD.r, GOLD.g, GOLD.b, 0.72)
			border_pressed = GOLD
			font_normal = MUTED
			font_hover = GOLD_BRIGHT
			font_size = 14
		"danger":
			fill_normal = Color(0.141, 0.059, 0.059, 0.92)
			fill_hover = Color(0.220, 0.086, 0.086, 0.96)
			fill_pressed = Color(0.110, 0.043, 0.043, 0.96)
			border_normal = Color(DANGER.r, DANGER.g, DANGER.b, 0.55)
			border_hover = DANGER
			border_pressed = Color(1.0, 0.780, 0.780)
			font_normal = DANGER
			font_hover = Color(1.0, 0.800, 0.800)
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_color_override("font_color", font_normal)
	control.add_theme_color_override("font_hover_color", font_hover)
	control.add_theme_color_override("font_pressed_color", font_hover)
	control.add_theme_color_override("font_focus_color", font_normal)
	control.add_theme_color_override("font_disabled_color", Color(0.520, 0.580, 0.560, 0.60))
	control.add_theme_stylebox_override("normal", _button_box(fill_normal, border_normal))
	control.add_theme_stylebox_override("hover", _button_box(fill_hover, border_hover))
	control.add_theme_stylebox_override("pressed", _button_box(fill_pressed, border_pressed))
	control.add_theme_stylebox_override("focus", _button_box(fill_normal, border_normal))
	control.add_theme_stylebox_override("disabled", _button_box(Color(0.060, 0.080, 0.078, 0.55), Color(0.240, 0.290, 0.270, 0.45)))

static func _button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

## 对外暴露的单态按钮样式工厂：state = normal / hover / pressed / focus / disabled。
static func button_style(kind: String = "normal", state: String = "normal") -> StyleBoxFlat:
	var probe := Button.new()
	style_button(probe, kind)
	var box := probe.get_theme_stylebox(state)
	probe.free()
	if box is StyleBoxFlat:
		return box as StyleBoxFlat
	return _button_box(Color(0.035, 0.075, 0.085, 0.86), GOLD)

static func back_button() -> Button:
	var control := button("←  返回主页", "ghost")
	control.custom_minimum_size = Vector2(120, 40)
	return control

# ---- 输入控件 -------------------------------------------------------------

static func style_line_edit(edit: LineEdit, min_width: float = 220.0, height: float = 40.0) -> void:
	edit.custom_minimum_size = Vector2(min_width, height)
	edit.add_theme_font_size_override("font_size", 15)
	edit.add_theme_color_override("font_color", TEXT)
	edit.add_theme_color_override("font_placeholder_color", Color(MUTED.r, MUTED.g, MUTED.b, 0.85))
	edit.add_theme_color_override("caret_color", JADE)
	edit.add_theme_stylebox_override("normal", _input_box(Color(0.020, 0.050, 0.060, 0.85), Color(JADE.r, JADE.g, JADE.b, 0.26)))
	edit.add_theme_stylebox_override("focus", _input_box(Color(0.024, 0.062, 0.074, 0.92), Color(JADE.r, JADE.g, JADE.b, 0.62)))

static func style_option(option: OptionButton, min_width: float = 120.0, height: float = 40.0) -> void:
	option.custom_minimum_size = Vector2(min_width, height)
	option.add_theme_font_size_override("font_size", 15)
	option.add_theme_color_override("font_color", TEXT)
	option.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	option.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	option.add_theme_stylebox_override("normal", _input_box(Color(0.035, 0.075, 0.085, 0.86), Color(GOLD.r, GOLD.g, GOLD.b, 0.36)))
	option.add_theme_stylebox_override("hover", _input_box(Color(0.090, 0.150, 0.130, 0.92), GOLD))
	option.add_theme_stylebox_override("pressed", _input_box(Color(0.055, 0.110, 0.100, 0.94), GOLD))
	option.add_theme_stylebox_override("focus", _input_box(Color(0.035, 0.075, 0.085, 0.86), GOLD))

static func style_check(check: CheckButton) -> void:
	check.add_theme_font_size_override("font_size", 16)
	check.add_theme_color_override("font_color", TEXT)
	check.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	check.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)

static func style_scroll(scroll: ScrollContainer) -> void:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

static func _input_box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

# ---- 门派徽记 / 难度色 ----------------------------------------------------

static func faction_texture(faction: String) -> Texture2D:
	var path := String(FACTION_BADGE.get(faction, FACTION_BADGE["中立"]))
	if _badge_cache.has(path):
		return _badge_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_badge_cache[path] = tex
	return tex

static func faction_badge(faction: String, size: float = 22.0) -> TextureRect:
	var tex := faction_texture(faction)
	if tex == null:
		return null
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## 下拉菜单 / 按钮用的小徽记：SVG 原图 256px，这里先缩到指定像素再给控件，
## 避免 OptionButton 按原始尺寸画图标。
static func faction_icon(faction: String, size_px: int = 18) -> Texture2D:
	var tex := faction_texture(faction)
	if tex == null:
		return null
	var key := "%s@%d" % [faction, size_px]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var img := tex.get_image()
	if img == null:
		return null
	var copy := img.duplicate() as Image
	if copy == null:
		return null
	copy.resize(size_px, size_px, Image.INTERPOLATE_BILINEAR)
	var small := ImageTexture.create_from_image(copy)
	_icon_cache[key] = small
	return small

## 残局试炼的 5 个难度（炼气 / 筑基 / 元婴 / 化身 / 大乘）。
static func tier_color(tier_id: String) -> Color:
	match tier_id:
		"qi": return Color(0.561, 0.886, 0.659)
		"zh": return Color(0.498, 0.910, 1.0)
		"yy": return SPIRIT
		"hs": return Color(1.0, 0.878, 0.541)
		"dc": return DANGER
		_: return MUTED

## 难度徽章（带难度色描边）。
static func tier_badge(text_value: String, tier_id: String) -> Label:
	var label := badge(text_value, "muted")
	var color := tier_color(tier_id)
	label.add_theme_color_override("font_color", color)
	var style := chip_style("muted")
	style.border_color = Color(color.r, color.g, color.b, 0.62)
	label.add_theme_stylebox_override("normal", style)
	return label

# ---- 装饰 -----------------------------------------------------------------

static func _add_corner_decor(host: Control, flip_h: bool) -> void:
	if not ResourceLoader.exists(CORNER_DECOR):
		return
	var tex := load(CORNER_DECOR) as Texture2D
	if tex == null:
		return
	var corner := TextureRect.new()
	corner.texture = tex
	corner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	corner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.modulate = Color(1.0, 1.0, 1.0, 0.16)
	corner.custom_minimum_size = Vector2(300, 300)
	if flip_h:
		corner.anchor_left = 1.0
		corner.anchor_right = 1.0
		corner.offset_left = -300.0
		corner.offset_right = 0.0
		corner.offset_top = -24.0
		corner.offset_bottom = 276.0
		corner.flip_h = true
	else:
		corner.offset_left = -24.0
		corner.offset_right = 276.0
		corner.offset_top = -24.0
		corner.offset_bottom = 276.0
	host.add_child(corner)
