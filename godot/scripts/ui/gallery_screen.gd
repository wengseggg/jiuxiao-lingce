class_name GalleryScreen
extends Control

## 卡牌图鉴：顶部标题 + 搜索/筛选，卡图网格与卡组编成页一致（CardView 六列），
## 详情面板统一走 UITheme，深青底 + 金 + 青玉，不再是大黑框。

const CardViewScript := preload("res://scripts/ui/card_view.gd")
const UIThemeScript := preload("res://scripts/ui/ui_theme.gd")

const CARD_SIZE := Vector2(175, 185)

signal close_requested

var game_data: GameData
var grid: GridContainer
var type_filter: OptionButton
var faction_filter: OptionButton
var cost_filter: OptionButton
var search_edit: LineEdit
var count_label: Label
var detail_layer: Control
var art_cache: Dictionary = {}

func _ready() -> void:
	if game_data == null:
		game_data = GameData.load_default()
	_build_ui()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root: VBoxContainer = UIThemeScript.build_page(self)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back := UIThemeScript.button("←", "ghost")
	back.tooltip_text = "返回主页"
	back.custom_minimum_size = Vector2(44, 40)
	back.pressed.connect(func(): close_requested.emit())
	head.add_child(back)
	head.add_child(UIThemeScript.title_label("卡牌图鉴"))
	count_label = UIThemeScript.subtitle_label("")
	count_label.add_theme_font_size_override("font_size", 13)
	head.add_child(count_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "搜索卡名或效果"
	UIThemeScript.style_line_edit(search_edit, 220.0, 40.0)
	search_edit.text_changed.connect(func(_text: String): _refresh())
	head.add_child(search_edit)

	type_filter = OptionButton.new()
	UIThemeScript.style_option(type_filter, 112.0, 40.0)
	for item in [["all", "全部类型"], ["monster", "灵兽"], ["spell", "术法"], ["trap", "符阵"], ["field", "异象"], ["domain", "领域"], ["artifact", "法宝"], ["extra", "秘境"]]:
		type_filter.add_item(String(item[1]))
		type_filter.set_item_metadata(type_filter.item_count - 1, item[0])
	type_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(type_filter)

	faction_filter = OptionButton.new()
	UIThemeScript.style_option(faction_filter, 104.0, 40.0)
	var faction_items := ["全部", "玄门", "四海", "山精", "九幽", "雷部", "中立"]
	for i in range(faction_items.size()):
		var faction_key := String(faction_items[i])
		var faction_name := faction_key if i == 0 else game_data.faction_name(faction_key)
		var faction_icon: Texture2D = null
		if i > 0:
			faction_icon = UIThemeScript.faction_icon(faction_key, 18)
		if faction_icon != null:
			faction_filter.add_icon_item(faction_icon, faction_name)
		else:
			faction_filter.add_item(faction_name)
		faction_filter.set_item_metadata(faction_filter.item_count - 1, faction_key)
	faction_filter.get_popup().add_theme_constant_override("icon_max_width", 18)
	faction_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(faction_filter)

	cost_filter = OptionButton.new()
	UIThemeScript.style_option(cost_filter, 100.0, 40.0)
	for item in [["all", "全部费用"], ["0", "0 费"], ["1", "1 费"], ["2", "2 费"], ["3", "3 费"], ["4", "4 费"], ["5", "5 费"], ["6", "6 费"], ["7", "7 费"], ["8", "8费以上"]]:
		cost_filter.add_item(String(item[1]))
		cost_filter.set_item_metadata(cost_filter.item_count - 1, item[0])
	cost_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(cost_filter)

	root.add_child(UIThemeScript.divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIThemeScript.style_scroll(scroll)
	root.add_child(scroll)
	var grid_pad := MarginContainer.new()
	grid_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid_pad)
	grid = GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 12)
	grid_pad.add_child(grid)

	root.add_child(UIThemeScript.footer_hint("左上角 ← 返回主页  ·  点卡牌查看完整效果与费用/攻命"))

	_build_detail_layer()
	_refresh()

func _card_art(card_id: String) -> Texture2D:
	if art_cache.has(card_id):
		return art_cache[card_id]
	var path := String(game_data.art.get(card_id, ""))
	if path == "" or not ResourceLoader.exists(path):
		art_cache[card_id] = null
		return null
	var tex := load(path) as Texture2D
	art_cache[card_id] = tex
	return tex

func _refresh() -> void:
	for child in grid.get_children():
		child.queue_free()
	var type_wanted := String(type_filter.get_item_metadata(type_filter.selected))
	var faction_wanted := String(faction_filter.get_item_metadata(faction_filter.selected))
	var cost_wanted := String(cost_filter.get_item_metadata(cost_filter.selected))
	var query := search_edit.text.strip_edges().to_lower()
	var shown := 0
	for card_id_key in game_data.cards:
		var card_id := String(card_id_key)
		var card_data := game_data.card(card_id)
		var faction := String(card_data.get("faction", ""))
		if faction_wanted != "全部" and faction != faction_wanted:
			continue
		var ctype := String(card_data.get("type", ""))
		var is_extra := bool(card_data.get("extra", false))
		var is_domain := bool(card_data.get("domainEffect", false)) or String(card_data.get("type", "")) == "field"
		if type_wanted != "all":
			if type_wanted == "extra" and not is_extra:
				continue
			if type_wanted == "domain" and not is_domain:
				continue
			if type_wanted not in ["extra", "domain"] and (ctype != type_wanted or is_extra):
				continue
		var cost := int(card_data.get("cost", 0))
		if cost_wanted != "all":
			if cost_wanted == "8":
				if cost < 8: continue
			elif cost != int(cost_wanted):
				continue
		if query != "" and not String(card_data.get("name", "")).to_lower().contains(query) and not String(card_data.get("text", "")).to_lower().contains(query):
			continue
		var card := CardViewScript.new()
		card.setup(card_id, card_data, _card_art(card_id), CARD_SIZE, true)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_show_detail.bind(card_id))
		card.connect("detail_requested", Callable(self, "_show_detail"))
		grid.add_child(card)
		shown += 1
	count_label.text = "  ·  %d 张" % shown

# ---------------------------------------------------------------------------
# 统一风格的卡牌详情
# ---------------------------------------------------------------------------

func _build_detail_layer() -> void:
	detail_layer = Control.new()
	detail_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.z_index = 1000
	detail_layer.visible = false
	add_child(detail_layer)

func _show_detail(card_id: String) -> void:
	if detail_layer == null or card_id == "":
		return
	for child in detail_layer.get_children():
		child.queue_free()
	detail_layer.visible = true

	var bg := ColorRect.new()
	bg.color = Color(UIThemeScript.INK_DEEP.r, UIThemeScript.INK_DEEP.g, UIThemeScript.INK_DEEP.b, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(event: InputEvent):
		if (event is InputEventMouseButton and event.pressed) \
				or (event is InputEventScreenTouch and event.pressed):
			detail_layer.visible = false
	)
	detail_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.add_child(center)
	var panel := UIThemeScript.panel("raised")
	panel.custom_minimum_size = Vector2(900, 620)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)

	# 左侧大卡：名字左上、修为右上、攻/命左右下角，和卡面同一套锚点。
	var preview := _build_detail_card(card_id, Vector2(400, 560))
	row.add_child(preview)

	var data := game_data.card(card_id)
	var faction := String(data.get("faction", "中立"))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 10)
	row.add_child(info)

	info.add_child(UIThemeScript.muted_label("卡牌详情", 14))
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation", 8)
	info.add_child(badges)
	badges.add_child(UIThemeScript.badge(type_label(String(data.get("type", ""))), "jade"))
	badges.add_child(UIThemeScript.badge(game_data.faction_name(faction) if faction != "" else "中立", "muted"))
	if bool(data.get("extra", false)):
		badges.add_child(UIThemeScript.badge("额外卡区", "spirit"))
	info.add_child(UIThemeScript.divider())

	var text := Label.new()
	text.text = String(data.get("text", ""))
	text.add_theme_font_size_override("font_size", 18)
	text.add_theme_color_override("font_color", UIThemeScript.TEXT)
	text.add_theme_constant_override("line_spacing", 8)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(400, 300)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(text)

	var keywords := Array(data.get("keywords", []))
	if not keywords.is_empty():
		var key_row := HBoxContainer.new()
		key_row.add_theme_constant_override("separation", 6)
		info.add_child(key_row)
		key_row.add_child(UIThemeScript.muted_label("关键词", 13))
		for key in keywords:
			key_row.add_child(UIThemeScript.badge(keyword_label(String(key)), "spirit"))

	var close := UIThemeScript.button("关闭", "ghost")
	close.custom_minimum_size = Vector2(120, 42)
	close.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(func(): detail_layer.visible = false)
	info.add_child(close)

	# 手机上没有鼠标、底部按钮也可能被手势栏挡住；固定右上角关闭，任何尺寸都能点到。
	var top_close := UIThemeScript.button("× 关闭", "ghost")
	top_close.custom_minimum_size = Vector2(86, 42)
	top_close.anchor_left = 1.0
	top_close.anchor_right = 1.0
	top_close.anchor_top = 0.0
	top_close.anchor_bottom = 0.0
	top_close.offset_left = -100
	top_close.offset_right = -14
	top_close.offset_top = 14
	top_close.offset_bottom = 56
	top_close.z_index = 20
	top_close.pressed.connect(func(): detail_layer.visible = false)
	detail_layer.add_child(top_close)

func _build_detail_card(card_id: String, size: Vector2) -> Control:
	var data := game_data.card(card_id)
	var card_type := String(data.get("type", "monster"))
	var frame := CardViewScript.type_color_for(card_type)
	var card := Panel.new()
	card.custom_minimum_size = size
	card.clip_contents = true
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#081317")
	style.border_color = frame
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
	card.add_theme_stylebox_override("panel", style)

	var art := _card_art(card_id)
	if art != null:
		var image := TextureRect.new()
		image.texture = art
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(image)
	else:
		var wash := ColorRect.new()
		wash.color = Color(frame.r, frame.g, frame.b, 0.18)
		wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(wash)

	var top_shade := ColorRect.new()
	top_shade.color = Color(0.01, 0.03, 0.04, 0.62)
	top_shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_shade.offset_bottom = 110
	top_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(top_shade)
	var bottom_shade := ColorRect.new()
	bottom_shade.color = Color(0.01, 0.03, 0.04, 0.70)
	bottom_shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_shade.offset_top = -96
	bottom_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bottom_shade)

	var name := Label.new()
	name.text = String(data.get("name", card_id))
	name.position = Vector2(18, 12)
	name.size = Vector2(size.x - 108, 36)
	name.add_theme_font_size_override("font_size", 25)
	name.add_theme_color_override("font_color", UIThemeScript.GOLD)
	name.add_theme_color_override("font_outline_color", Color("#080b0e"))
	name.add_theme_constant_override("outline_size", 4)
	name.clip_text = true
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(name)

	var race := String(data.get("tribe", ""))
	if race != "":
		var race_label := Label.new()
		race_label.text = race
		race_label.position = Vector2(18, 48)
		race_label.size = Vector2(180, 22)
		race_label.add_theme_font_size_override("font_size", 14)
		race_label.add_theme_color_override("font_color", UIThemeScript.JADE)
		race_label.add_theme_color_override("font_outline_color", Color("#080b0e"))
		race_label.add_theme_constant_override("outline_size", 3)
		race_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(race_label)

	var cost_panel := Panel.new()
	cost_panel.position = Vector2(size.x - 62, 12)
	cost_panel.size = Vector2(46, 46)
	var cost_style := StyleBoxFlat.new()
	cost_style.bg_color = Color(0.06, 0.11, 0.11, 0.96)
	cost_style.border_color = UIThemeScript.GOLD
	cost_style.set_border_width_all(3)
	cost_style.set_corner_radius_all(23)
	cost_panel.add_theme_stylebox_override("panel", cost_style)
	cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cost_panel)
	var cost := Label.new()
	cost.text = str(int(data.get("cost", 0)))
	cost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 24)
	cost.add_theme_color_override("font_color", Color("#ffe1a0"))
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_panel.add_child(cost)

	if card_type == "monster":
		var atk := Label.new()
		atk.text = "攻 %d" % int(data.get("atk", 0))
		atk.position = Vector2(20, size.y - 52)
		atk.size = Vector2(130, 32)
		atk.add_theme_font_size_override("font_size", 25)
		atk.add_theme_color_override("font_color", Color("#ffd9a0"))
		atk.add_theme_color_override("font_outline_color", Color("#080b0e"))
		atk.add_theme_constant_override("outline_size", 4)
		atk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(atk)
		var hp := Label.new()
		hp.text = "命 %d" % int(data.get("hp", 0))
		hp.position = Vector2(size.x - 150, size.y - 52)
		hp.size = Vector2(130, 32)
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp.add_theme_font_size_override("font_size", 25)
		hp.add_theme_color_override("font_color", Color("#bdf0d4"))
		hp.add_theme_color_override("font_outline_color", Color("#080b0e"))
		hp.add_theme_constant_override("outline_size", 4)
		hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hp)
	return card

func close_overlay() -> bool:
	if detail_layer != null and detail_layer.visible:
		detail_layer.visible = false
		return true
	return false

func type_label(type_id: String) -> String:
	match type_id:
		"monster": return "灵兽"
		"spell": return "术法"
		"trap": return "符阵"
		"field": return "异象"
		"artifact": return "法宝"
		_: return type_id if type_id != "" else "卡牌"

func keyword_label(key: String) -> String:
	match key:
		"shield": return "灵盾"
		"guard": return "守御"
		"pierce": return "贯穿"
		"spell": return "法术"
		"dragon": return "龙脉"
		"echo": return "遗响"
		_: return key
