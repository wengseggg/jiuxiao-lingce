class_name GalleryScreen
extends Control

const CardViewScript := preload("res://scripts/ui/card_view.gd")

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
	var bg := ColorRect.new()
	bg.color = Color("#071116")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 46)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(44, 0)
	head.add_child(pad)
	var title := Label.new()
	title.text = "卡牌图鉴"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	head.add_child(title)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", Color("#9fb1ad"))
	head.add_child(count_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "搜索卡名或效果"
	search_edit.custom_minimum_size = Vector2(190, 38)
	search_edit.text_changed.connect(func(_text: String): _refresh())
	head.add_child(search_edit)
	type_filter = OptionButton.new()
	type_filter.custom_minimum_size = Vector2(112, 38)
	for item in [["all", "全部类型"], ["monster", "灵兽"], ["spell", "术法"], ["trap", "符阵"], ["field", "异象"], ["domain", "领域"], ["artifact", "法宝"], ["extra", "秘境"]]:
		type_filter.add_item(item[1])
		type_filter.set_item_metadata(type_filter.item_count - 1, item[0])
	type_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(type_filter)
	faction_filter = OptionButton.new()
	faction_filter.custom_minimum_size = Vector2(104, 38)
	for item in ["全部", "玄门", "四海", "山精", "九幽", "雷部", "中立"]:
		faction_filter.add_item(item)
	faction_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(faction_filter)
	cost_filter = OptionButton.new()
	cost_filter.custom_minimum_size = Vector2(96, 38)
	for item in [["all", "全部费用"], ["0", "0 费"], ["1", "1 费"], ["2", "2 费"], ["3", "3 费"], ["4", "4 费"], ["5", "5 费"], ["6", "6 费"], ["7", "7 费"], ["8", "8费以上"]]:
		cost_filter.add_item(item[1])
		cost_filter.set_item_metadata(cost_filter.item_count - 1, item[0])
	cost_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(cost_filter)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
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
	var faction_wanted := faction_filter.get_item_text(faction_filter.selected)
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
		card.setup(card_id, card_data, _card_art(card_id), Vector2(142, 184), true)
		card.pressed.connect(_show_detail.bind(card_id))
		grid.add_child(card)
		shown += 1
	count_label.text = "  ·  %d 张" % shown

func _build_detail_layer() -> void:
	detail_layer = Control.new()
	detail_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.z_index = 1000
	detail_layer.visible = false
	add_child(detail_layer)

func _show_detail(card_id: String) -> void:
	for child in detail_layer.get_children():
		child.queue_free()
	detail_layer.visible = true
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.03, 0.04, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 420)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)
	var art := _card_art(card_id)
	if art != null:
		var image := TextureRect.new()
		image.texture = art
		image.custom_minimum_size = Vector2(250, 360)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(image)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)
	var data := game_data.card(card_id)
	var title := Label.new()
	title.text = String(data.get("name", card_id))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	info.add_child(title)
	var meta := Label.new()
	meta.text = "%d费  ·  %s  ·  %d/%d" % [int(data.get("cost", 0)), String(data.get("faction", "")), int(data.get("atk", 0)), int(data.get("hp", 0))]
	meta.add_theme_font_size_override("font_size", 16)
	meta.add_theme_color_override("font_color", Color("#9fb1ad"))
	info.add_child(meta)
	var text := Label.new()
	text.text = String(data.get("text", ""))
	text.add_theme_font_size_override("font_size", 20)
	text.add_theme_color_override("font_color", Color("#e8f3ea"))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(430, 200)
	info.add_child(text)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(110, 40)
	close.pressed.connect(func(): detail_layer.visible = false)
	info.add_child(close)
