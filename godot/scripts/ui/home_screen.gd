class_name HomeScreen
extends Control

signal battle_requested(hero_id: String, faction: String, deck: Array, extra: Array)
signal trials_requested
signal deck_editor_requested
signal gallery_requested
signal rules_requested
signal settings_requested

## Clean home layout on a fixed 1280x720 canvas (project stretch keeps it whole
## on 20:9 phones). Four zones: left menu rail, centered wordmark, right hero
## selector, and one bottom band shared by the preset strip and the start CTA.
## Every block is a container child, so nothing is positioned by hand and no
## label can collide with another.

const HERO_ART := "res://assets/heroes/main-menu.webp"
const SCENE_PHOTO := "res://assets/art/backgrounds/bg_cloud_gate_photo.jpg"
const CORNER_DECOR := "res://assets/ui/decor/home_corner_topleft.svg"
const FACTION_BADGE := {
	"玄门": "res://assets/ui/badges/badge_men.svg",
	"四海": "res://assets/ui/badges/badge_hai.svg",
	"山精": "res://assets/ui/badges/badge_forest.svg",
	"九幽": "res://assets/ui/badges/badge_ghost.svg",
	"雷部": "res://assets/ui/badges/badge_thunder.svg",
	"中立": "res://assets/ui/badges/badge_neutral.svg",
}
const PAGE_MARGIN := 18
const LEFT_RAIL_WIDTH := 216
const RIGHT_RAIL_WIDTH := 306.0
const MENU_ENTRY_HEIGHT := 46
const UTILITY_HEIGHT := 30
const PRESET_BUTTON_SIZE := Vector2(124, 80)
const BOTTOM_BAND_HEIGHT := 153

var game_data: GameData
var selected_hero_id := "qinglan"
var selected_preset_code := ""
var preset_buttons: Array = []
var hero_buttons: Dictionary = {}
var role_label: Label
var faction_badge: TextureRect
var preset_box: HBoxContainer
var preset_caption: Label
var preset_tagline: Label
var status_label: Label
var start_button: Button
var account_layer: Control
var account_user: String = ""
var account_message: Label
var account_mode: String = "login"
var accounts: Dictionary = {}
const ACCOUNT_PATH := "user://accounts.json"
var badge_cache: Dictionary = {}

func _ready() -> void:
	if game_data == null:
		game_data = GameData.load_default()
	selected_hero_id = "qinglan"
	_build_ui()
	_load_accounts()
	_sync_selected_preset()
	_apply_preset_highlight()
	_refresh_hero_state()

# ---------------------------------------------------------------------------
# Shell
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", PAGE_MARGIN + LEFT_RAIL_WIDTH + PAGE_MARGIN)
	margin.add_theme_constant_override("margin_right", PAGE_MARGIN)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	margin.add_child(columns)
	columns.add_child(_build_center_column())
	columns.add_child(_build_right_column())

	# The menu column is its own anchored zone on the left edge, so it keeps an
	# exact 216px width no matter how the centre/right columns are filled. It is
	# added last so the full-rect margin above can never swallow its clicks.
	var rail := _build_left_rail()
	rail.anchor_left = 0.0
	rail.anchor_right = 0.0
	rail.anchor_top = 0.0
	rail.anchor_bottom = 1.0
	rail.offset_left = PAGE_MARGIN
	rail.offset_right = PAGE_MARGIN + LEFT_RAIL_WIDTH
	rail.offset_top = 14
	rail.offset_bottom = -14
	add_child(rail)

	# 音乐 / 全屏 / 设置：右上角同一水平线。
	var utility := _build_utility()
	utility.anchor_left = 1.0
	utility.anchor_right = 1.0
	utility.anchor_top = 0.0
	utility.anchor_bottom = 0.0
	utility.offset_left = -240
	utility.offset_right = -14
	utility.offset_top = 14
	utility.offset_bottom = 44
	add_child(utility)
	_build_account_layer()

func _build_background() -> void:
	var base := ColorRect.new()
	base.color = Color(0.02, 0.04, 0.05)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)

	# 主界面只用「女法师 + 龙」原画；不再叠 AI 山门/云海图。
	if ResourceLoader.exists(HERO_ART):
		var bg := TextureRect.new()
		bg.texture = load(HERO_ART)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(1.0, 1.0, 1.0, 1.0)
		add_child(bg)

	# Soft scrims live inside their own layer, so the left menu zone stays the
	# only narrow left-edge Control of the home screen.
	var atmosphere := Control.new()
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(atmosphere)

	var left_scrim := ColorRect.new()
	left_scrim.color = Color(0.015, 0.035, 0.045, 0.24)
	left_scrim.anchor_left = 0.0
	left_scrim.anchor_right = 0.255
	left_scrim.anchor_top = 0.0
	left_scrim.anchor_bottom = 1.0
	left_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.add_child(left_scrim)

	var bottom_scrim := ColorRect.new()
	bottom_scrim.color = Color(0.015, 0.035, 0.045, 0.40)
	bottom_scrim.anchor_left = 0.0
	bottom_scrim.anchor_right = 1.0
	bottom_scrim.anchor_top = 0.71
	bottom_scrim.anchor_bottom = 1.0
	bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.add_child(bottom_scrim)

	var top_scrim := ColorRect.new()
	top_scrim.color = Color(0.015, 0.035, 0.045, 0.16)
	top_scrim.anchor_left = 0.0
	top_scrim.anchor_right = 1.0
	top_scrim.anchor_top = 0.0
	top_scrim.anchor_bottom = 0.15
	top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.add_child(top_scrim)

	_add_corner_decor(atmosphere)

func _add_corner_decor(atmosphere: Control) -> void:
	if not ResourceLoader.exists(CORNER_DECOR):
		return
	var corner_tex := load(CORNER_DECOR) as Texture2D
	if corner_tex == null:
		return
	var top_corner := TextureRect.new()
	top_corner.texture = corner_tex
	top_corner.position = Vector2(-24, -24)
	top_corner.size = Vector2(512, 512)
	top_corner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_corner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_corner.modulate = Color(1.0, 1.0, 1.0, 0.32)
	atmosphere.add_child(top_corner)

	var bottom_corner := TextureRect.new()
	bottom_corner.texture = corner_tex
	bottom_corner.anchor_left = 0.0
	bottom_corner.anchor_right = 0.0
	bottom_corner.anchor_top = 1.0
	bottom_corner.anchor_bottom = 1.0
	bottom_corner.offset_left = -24.0
	bottom_corner.offset_right = 488.0
	bottom_corner.offset_top = -488.0
	bottom_corner.offset_bottom = 24.0
	bottom_corner.flip_v = true
	bottom_corner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bottom_corner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bottom_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_corner.modulate = Color(1.0, 1.0, 1.0, 0.26)
	atmosphere.add_child(bottom_corner)

# ---------------------------------------------------------------------------
# Left rail: brand + grouped menu + current role / version
# ---------------------------------------------------------------------------

func _build_left_rail() -> VBoxContainer:
	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(LEFT_RAIL_WIDTH, 0)
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_theme_constant_override("separation", 4)
	rail.add_child(_build_brand())

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = Color(0.62, 0.54, 0.32, 0.35)
	rail.add_child(divider)

	rail.add_child(_group_label("对局功能"))
	rail.add_child(_menu_entry("身", "以身入局", "注册 · 登录 · 本机档案", _on_account))
	rail.add_child(_menu_entry("卷", "灵策编辑", "30 张 · 本命 / 门派", func(): deck_editor_requested.emit()))
	rail.add_child(_menu_entry("鉴", "卡牌图鉴", "249 张 · 全卡收录", func(): gallery_requested.emit()))
	rail.add_child(_menu_entry("门", "门派系列", "六大门派 · 自由编成", _on_factions))
	rail.add_child(_menu_entry("诀", "玩法说明", "召唤 · 连锁 · 修为", func(): rules_requested.emit()))
	rail.add_child(_menu_entry("炼", "上古试炼", "机制教学 · 实战残局", func(): trials_requested.emit()))

	rail.add_child(_group_label("联机与其他"))
	var create_room := _menu_entry("联", "创建房间", "邀请好友对战", _on_online)
	create_room.disabled = true
	create_room.modulate = Color(1.0, 1.0, 1.0, 0.45)
	create_room.tooltip_text = "联机后置，当前为单机版。"
	rail.add_child(create_room)
	var join_room := _menu_entry("入", "加入房间", "输入房间号", _on_online)
	join_room.disabled = true
	join_room.modulate = Color(1.0, 1.0, 1.0, 0.45)
	join_room.tooltip_text = "联机后置，当前为单机版。"
	rail.add_child(join_room)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(spacer)

	var role_row := HBoxContainer.new()
	role_row.custom_minimum_size = Vector2(0, 40)
	role_row.add_theme_constant_override("separation", 9)
	rail.add_child(role_row)
	faction_badge = _badge_rect("玄门", 28.0)
	if faction_badge != null:
		faction_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		faction_badge.tooltip_text = "当前角色所属门派"
		role_row.add_child(faction_badge)
	role_label = Label.new()
	role_label.add_theme_font_size_override("font_size", 11)
	role_label.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	role_label.custom_minimum_size = Vector2(0, 32)
	role_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	role_label.text = "当前角色 · 玄门\n守卷人 · 青岚"
	role_row.add_child(role_label)

	var version := Label.new()
	version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "5.5"))
	version.add_theme_font_size_override("font_size", 10)
	version.add_theme_color_override("font_color", Color(0.37, 0.44, 0.42))
	version.custom_minimum_size = Vector2(0, 14)
	rail.add_child(version)
	return rail

func _build_brand() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 44)
	row.add_theme_constant_override("separation", 10)

	var seal := Label.new()
	seal.text = "九"
	seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.custom_minimum_size = Vector2(40, 40)
	seal.add_theme_font_size_override("font_size", 22)
	seal.add_theme_color_override("font_color", Color(1.0, 0.89, 0.63))
	var seal_style := StyleBoxFlat.new()
	seal_style.bg_color = Color(0.05, 0.09, 0.09, 0.9)
	seal_style.border_color = Color(0.72, 0.55, 0.24)
	seal_style.set_border_width_all(1)
	seal_style.set_corner_radius_all(20)
	seal.add_theme_stylebox_override("normal", seal_style)
	row.add_child(seal)

	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var title := Label.new()
	title.text = "九霄灵策"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	words.add_child(title)
	var sub := Label.new()
	sub.text = "JIU XIAO LING CE"
	sub.add_theme_font_size_override("font_size", 9)
	sub.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	words.add_child(sub)
	return row

func _group_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	label.custom_minimum_size = Vector2(0, 18)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _menu_entry(glyph: String, title: String, sub: String, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, MENU_ENTRY_HEIGHT)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _glass_style(Color(0.02, 0.05, 0.06, 0.28), Color(0.62, 0.54, 0.32, 0.18)))
	button.add_theme_stylebox_override("hover", _glass_style(Color(0.09, 0.15, 0.12, 0.9), Color(0.79, 0.59, 0.24)))
	button.add_theme_stylebox_override("pressed", _glass_style(Color(0.05, 0.11, 0.10, 0.92), Color(0.91, 0.77, 0.45)))
	button.add_theme_stylebox_override("focus", _glass_style(Color(0.05, 0.11, 0.10, 0.92), Color(0.91, 0.77, 0.45)))
	button.pressed.connect(func():
		AudioManager.sfx("click", 0.98)
		action.call()
	)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_top = 3
	row.offset_right = -8
	row.offset_bottom = -3
	row.add_theme_constant_override("separation", 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)

	var icon := Label.new()
	icon.text = glyph
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.custom_minimum_size = Vector2(30, 30)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.add_theme_font_size_override("font_size", 16)
	icon.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 14)
	title_label.add_theme_color_override("font_color", Color(0.94, 0.88, 0.73))
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(title_label)
	var sub_label := Label.new()
	sub_label.text = sub
	sub_label.add_theme_font_size_override("font_size", 10)
	sub_label.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(sub_label)
	return button

# ---------------------------------------------------------------------------
# Center column: wordmark + bottom preset strip
# ---------------------------------------------------------------------------

func _build_center_column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	col.add_child(_build_title())

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	col.add_child(_build_preset_strip())
	return col

func _build_title() -> VBoxContainer:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 2)

	var kicker := Label.new()
	kicker.text = "EASTERN MYTH   ×   CARD DUEL"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 12)
	kicker.add_theme_color_override("font_color", Color(0.79, 0.59, 0.24))
	block.add_child(kicker)

	var title := Label.new()
	title.text = "九霄灵策"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.05))
	title.add_theme_constant_override("outline_size", 9)
	block.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "东方神话    ·    修为预算    ·    连锁做场"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.84, 0.82))
	block.add_child(subtitle)
	return block

func _build_preset_strip() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, BOTTOM_BAND_HEIGHT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.06, 0.72)
	style.border_color = Color(0.79, 0.59, 0.24, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)

	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 4)
	panel.add_child(block)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	block.add_child(head)
	var caption := Label.new()
	caption.text = "当前预组"
	caption.add_theme_font_size_override("font_size", 12)
	caption.add_theme_color_override("font_color", Color(0.79, 0.84, 0.82))
	head.add_child(caption)
	preset_caption = Label.new()
	preset_caption.text = "点击切换"
	preset_caption.add_theme_font_size_override("font_size", 12)
	preset_caption.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	preset_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_caption.clip_text = true
	head.add_child(preset_caption)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 82)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	block.add_child(scroll)
	preset_box = HBoxContainer.new()
	preset_box.custom_minimum_size = Vector2(0, 80)
	preset_box.add_theme_constant_override("separation", 8)
	scroll.add_child(preset_box)

	preset_tagline = Label.new()
	preset_tagline.text = "选好预组后点右下「进入对局」，或在灵策编辑里自由编成。"
	preset_tagline.custom_minimum_size = Vector2(0, 16)
	preset_tagline.add_theme_font_size_override("font_size", 10)
	preset_tagline.add_theme_color_override("font_color", Color(0.47, 0.55, 0.52))
	preset_tagline.clip_text = true
	block.add_child(preset_tagline)

	_refresh_preset_strip()
	return panel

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
		button.custom_minimum_size = PRESET_BUTTON_SIZE
		button.text = "%s\n%s" % [code, String(preset.get("name", ""))]
		button.tooltip_text = String(preset.get("tagline", ""))
		button.add_theme_font_size_override("font_size", 11)
		button.add_theme_stylebox_override("normal", _glass_style(Color(0.035, 0.07, 0.075, 0.82), Color(0.20, 0.30, 0.26, 0.7)))
		button.add_theme_stylebox_override("hover", _glass_style(Color(0.08, 0.13, 0.11, 0.92), Color(0.79, 0.59, 0.24)))
		button.add_theme_stylebox_override("pressed", _glass_style(Color(0.06, 0.11, 0.09, 0.92), Color(0.91, 0.77, 0.45)))
		button.pressed.connect(func(): _select_preset(code))
		preset_box.add_child(button)
		preset_buttons.append({"code": code, "button": button})
	_apply_preset_highlight()

func _apply_preset_highlight() -> void:
	for entry in preset_buttons:
		var button: Button = entry["button"]
		var selected: bool = String(entry["code"]) == selected_preset_code
		var fill := Color(0.10, 0.14, 0.10, 0.94) if selected else Color(0.035, 0.07, 0.075, 0.82)
		var border := Color(0.91, 0.77, 0.45) if selected else Color(0.20, 0.30, 0.26, 0.7)
		button.add_theme_stylebox_override("normal", _glass_style(fill, border))

# ---------------------------------------------------------------------------
# Right column: utility row, hero selector, start CTA
# ---------------------------------------------------------------------------

func _load_accounts() -> void:
	accounts = {}
	if not FileAccess.file_exists(ACCOUNT_PATH):
		return
	var file := FileAccess.open(ACCOUNT_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		accounts = Dictionary(parsed.get("accounts", {}))
		var last := String(parsed.get("last", ""))
		if last != "" and accounts.has(last):
			account_user = last

func _save_accounts() -> void:
	var file := FileAccess.open(ACCOUNT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"accounts": accounts, "last": account_user}))

func _hash_password(password: String, salt: String) -> String:
	return ("jx:" + salt + ":" + password).sha256_text()

func _on_account() -> void:
	account_mode = "profile" if account_user != "" else "login"
	_rebuild_account_layer()
	account_layer.visible = true

func _build_account_layer() -> void:
	account_layer = Control.new()
	account_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	account_layer.z_index = 2000
	account_layer.visible = false
	add_child(account_layer)

func _rebuild_account_layer() -> void:
	if account_layer == null:
		return
	for child in account_layer.get_children():
		account_layer.remove_child(child)
		child.queue_free()
	var scrim := ColorRect.new()
	scrim.color = Color(0.01, 0.03, 0.04, 0.82)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	account_layer.add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	account_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 360)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.075, 0.08, 0.98)
	style.border_color = Color(0.72, 0.60, 0.32, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = "以身入局 · 账号"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#e8c574"))
	box.add_child(title)
	var hint := Label.new()
	hint.text = "本机账号：注册 / 登录后保存 6 个卡组槽与对局记录。"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#9fb1ad"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)

	if account_user != "":
		var who := Label.new()
		who.text = "当前账号：%s" % account_user
		who.add_theme_font_size_override("font_size", 18)
		who.add_theme_color_override("font_color", Color("#78e7d2"))
		box.add_child(who)
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(spacer)
		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_END
		actions.add_theme_constant_override("separation", 10)
		box.add_child(actions)
		var logout := _account_button("退出登录", false)
		logout.pressed.connect(func():
			account_user = ""
			account_mode = "login"
			_save_accounts()
			_rebuild_account_layer()
		)
		actions.add_child(logout)
		var back := _account_button("返回", true)
		back.pressed.connect(func(): account_layer.visible = false)
		actions.add_child(back)
		return

	var user_edit := LineEdit.new()
	user_edit.placeholder_text = "账号名（2–16 字）"
	user_edit.custom_minimum_size = Vector2(0, 42)
	user_edit.add_theme_font_size_override("font_size", 16)
	box.add_child(user_edit)
	var pass_edit := LineEdit.new()
	pass_edit.placeholder_text = "密码（至少 4 位）"
	pass_edit.secret = true
	pass_edit.custom_minimum_size = Vector2(0, 42)
	pass_edit.add_theme_font_size_override("font_size", 16)
	box.add_child(pass_edit)

	account_message = Label.new()
	account_message.text = "第一次使用请先注册；没有账号可游客进入。"
	account_message.add_theme_font_size_override("font_size", 12)
	account_message.add_theme_color_override("font_color", Color("#9fb1ad"))
	account_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(account_message)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	var guest := _account_button("游客进入", false)
	guest.pressed.connect(func():
		account_user = "游客"
		account_layer.visible = false
	)
	actions.add_child(guest)
	var register := _account_button("注册", false)
	register.pressed.connect(func():
		var name := user_edit.text.strip_edges()
		var password := pass_edit.text
		if name.length() < 2 or name.length() > 16:
			account_message.text = "账号名需 2–16 字。"
			return
		if password.length() < 4:
			account_message.text = "密码至少 4 位。"
			return
		if accounts.has(name):
			account_message.text = "账号已存在，请直接登录。"
			return
		var salt := str(Time.get_unix_time_from_system()) + str(randi())
		accounts[name] = {"salt": salt, "hash": _hash_password(password, salt)}
		account_user = name
		_save_accounts()
		account_layer.visible = false
		_set_status("账号已注册并登录：%s" % name)
	)
	actions.add_child(register)
	var login := _account_button("登录", true)
	login.pressed.connect(func():
		var name := user_edit.text.strip_edges()
		var password := pass_edit.text
		var record: Variant = accounts.get(name, null)
		if not (record is Dictionary):
			account_message.text = "账号不存在，请先注册。"
			return
		var rec := Dictionary(record)
		if _hash_password(password, String(rec.get("salt", ""))) != String(rec.get("hash", "")):
			account_message.text = "密码不正确。"
			return
		account_user = name
		_save_accounts()
		account_layer.visible = false
		_set_status("已登录：%s" % name)
	)
	actions.add_child(login)
	var close := _account_button("关闭", false)
	close.pressed.connect(func(): account_layer.visible = false)
	actions.add_child(close)

func _account_button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(100, 40)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("#0a0f12") if primary else Color("#e8c574"))
	var fill := Color(0.79, 0.59, 0.24) if primary else Color(0.035, 0.075, 0.077, 0.95)
	var border := Color(1.0, 0.89, 0.63) if primary else Color(0.34, 0.46, 0.40, 0.9)
	button.add_theme_stylebox_override("normal", _action_style(fill, border))
	button.add_theme_stylebox_override("hover", _action_style(fill.lightened(0.12), border.lightened(0.15)))
	button.add_theme_stylebox_override("pressed", _action_style(fill.darkened(0.10), border))
	return button

func close_overlay() -> bool:
	if account_layer != null and account_layer.visible:
		account_layer.visible = false
		return true
	return false

func _build_right_column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(RIGHT_RAIL_WIDTH, 0)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)

	# Everything below the utility row is one bottom-anchored stack: the hero
	# selector sits directly above the start CTA and shares its bottom edge.
	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(top_spacer)

	col.add_child(_build_hero_labels())
	col.add_child(_build_action_panel())
	return col

func _build_utility() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, UTILITY_HEIGHT)
	row.add_theme_constant_override("separation", 4)
	row.add_child(_utility_button("音乐", _on_music))
	row.add_child(_utility_button("全屏", _on_fullscreen))
	row.add_child(_utility_button("设置", func(): settings_requested.emit()))
	return row

func _utility_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, UTILITY_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color(0.95, 0.89, 0.75))
	button.add_theme_stylebox_override("normal", _glass_style(Color(0.03, 0.07, 0.08, 0.78), Color(0.34, 0.28, 0.18, 0.62)))
	button.add_theme_stylebox_override("hover", _glass_style(Color(0.10, 0.14, 0.12, 0.92), Color(0.79, 0.59, 0.24)))
	button.pressed.connect(func():
		AudioManager.sfx("click", 0.98)
		action.call()
	)
	return button

func _build_hero_labels() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	hero_buttons["chixiao"] = _hero_button("chixiao", "龙渊君 · 赤霄", "四海 · 四海龙脉的执剑者")
	hero_buttons["qinglan"] = _hero_button("qinglan", "守卷人 · 青岚", "玄门 · 天书第九卷的守夜人")
	for hero_id in ["chixiao", "qinglan"]:
		box.add_child(hero_buttons[hero_id])
	return box

func _hero_button(hero_id: String, title: String, sub: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(RIGHT_RAIL_WIDTH, 92)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _glass_style(Color(0.02, 0.05, 0.06, 0.42), Color(0.35, 0.28, 0.17, 0.32)))
	button.add_theme_stylebox_override("hover", _glass_style(Color(0.06, 0.10, 0.09, 0.80), Color(0.79, 0.59, 0.24)))
	button.add_theme_stylebox_override("pressed", _glass_style(Color(0.05, 0.09, 0.08, 0.86), Color(0.91, 0.77, 0.45)))
	button.pressed.connect(func(): _select_hero(hero_id))

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_top = 8
	box.offset_right = -44
	box.offset_bottom = -8
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)

	var kicker := Label.new()
	kicker.text = sub
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", Color(0.72, 0.80, 0.77))
	kicker.clip_text = true
	kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(kicker)

	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	name_label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.05))
	name_label.add_theme_constant_override("outline_size", 5)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)

	var power := Dictionary(game_data.hero(hero_id).get("power", {}))
	var badge := Label.new()
	badge.text = "%s   ·   职业技能 · Lv1" % String(power.get("name", "职业技能"))
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", Color(0.91, 0.77, 0.45))
	badge.clip_text = true
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(badge)

	var hero_faction := String(game_data.hero(hero_id).get("faction", "玄门"))
	var emblem := _badge_rect(hero_faction, 26.0)
	if emblem != null:
		emblem.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		emblem.offset_left = -36.0
		emblem.offset_right = -10.0
		emblem.offset_top = 10.0
		emblem.offset_bottom = 36.0
		emblem.tooltip_text = "%s门派徽记" % hero_faction
		button.add_child(emblem)
	return button

func _build_action_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(RIGHT_RAIL_WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.06, 0.72)
	style.border_color = Color(0.79, 0.59, 0.24, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var mode := Label.new()
	mode.text = "AI 对战   ·   单人模式"
	mode.add_theme_font_size_override("font_size", 13)
	mode.add_theme_color_override("font_color", Color(0.78, 0.84, 0.82))
	box.add_child(mode)

	var diff := HBoxContainer.new()
	diff.add_theme_constant_override("separation", 8)
	box.add_child(diff)
	var diff_label := Label.new()
	diff_label.text = "AI 难度"
	diff_label.add_theme_font_size_override("font_size", 11)
	diff_label.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	diff.add_child(diff_label)
	var hard := Label.new()
	hard.text = "普通"
	hard.add_theme_font_size_override("font_size", 11)
	hard.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	diff.add_child(hard)

	start_button = Button.new()
	start_button.text = "进入对局  ·  AI 对战"
	start_button.custom_minimum_size = Vector2(0, 54)
	start_button.add_theme_font_size_override("font_size", 17)
	start_button.add_theme_stylebox_override("normal", _action_style(Color(0.79, 0.59, 0.24), Color(1.0, 0.89, 0.63)))
	start_button.add_theme_stylebox_override("hover", _action_style(Color(0.88, 0.68, 0.32), Color(1.0, 0.96, 0.85)))
	start_button.add_theme_stylebox_override("pressed", _action_style(Color(0.60, 0.42, 0.16), Color(0.95, 0.87, 0.69)))
	start_button.pressed.connect(_start_battle)
	box.add_child(start_button)

	status_label = Label.new()
	status_label.text = "原创东方神话卡牌 · 249 张卡池 · 30 张牌组"
	status_label.add_theme_font_size_override("font_size", 9)
	status_label.add_theme_color_override("font_color", Color(0.43, 0.52, 0.49))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0, 26)
	box.add_child(status_label)
	return panel

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

func _current_preset() -> Dictionary:
	if game_data == null:
		return {}
	for p in game_data.presets_for(selected_hero_id):
		if String(p.get("code", "")) == selected_preset_code:
			return p
	return {}

func _sync_selected_preset() -> void:
	if game_data == null:
		return
	var presets := game_data.presets_for(selected_hero_id)
	if presets.is_empty():
		selected_preset_code = ""
		return
	var found := false
	for p in presets:
		if String(p.get("code", "")) == selected_preset_code:
			found = true
			break
	if not found:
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
		var fill := Color(0.06, 0.10, 0.09, 0.78) if selected else Color(0.02, 0.05, 0.06, 0.42)
		var border := Color(0.91, 0.77, 0.45) if selected else Color(0.35, 0.28, 0.17, 0.32)
		button.add_theme_stylebox_override("normal", _glass_style(fill, border))
	var hero := game_data.hero(selected_hero_id)
	var hero_faction := String(hero.get("faction", ""))
	if role_label != null:
		role_label.text = "当前角色 · %s\n%s" % [hero_faction, String(hero.get("name", selected_hero_id))]
	if faction_badge != null:
		faction_badge.texture = _badge_texture(hero_faction)
	if preset_caption != null:
		var preset := _current_preset()
		if preset.is_empty():
			preset_caption.text = "点击切换"
			if preset_tagline != null:
				preset_tagline.text = "选好预组后点右下「进入对局」，或在灵策编辑里自由编成。"
		else:
			preset_caption.text = "「%s」· %s" % [
				String(preset.get("name", "")), String(preset.get("role", "")),
			]
			if preset_tagline != null:
				preset_tagline.text = String(preset.get("tagline", ""))

func _start_battle() -> void:
	_sync_selected_preset()
	var preset := _current_preset()
	if preset.is_empty():
		return
	battle_requested.emit(
		selected_hero_id, String(preset.get("faction", "玄门")),
		Array(preset.get("deck", [])), Array(preset.get("extra", []))
	)

# ---------------------------------------------------------------------------
# Misc actions
# ---------------------------------------------------------------------------

func _on_music() -> void:
	var audio: Variant = AudioManager.instance()
	if audio == null:
		_set_status("音频管理器未就绪。")
		return
	if audio.is_music_playing():
		audio.stop_music(0.4)
		_set_status("音乐已关闭。")
	else:
		audio.play_music(false, 0.8)
		_set_status("音乐已开启。")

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
		status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.54))

# ---------------------------------------------------------------------------
# Styles
# ---------------------------------------------------------------------------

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

# ---------------------------------------------------------------------------
# Faction art (assets/ui/badges/*.svg, transparent vector icons)
# ---------------------------------------------------------------------------

func _badge_texture(faction: String) -> Texture2D:
	var path := String(FACTION_BADGE.get(faction, FACTION_BADGE["中立"]))
	if badge_cache.has(path):
		return badge_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	badge_cache[path] = tex
	return tex

func _badge_rect(faction: String, size: float) -> TextureRect:
	var tex := _badge_texture(faction)
	if tex == null:
		return null
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
