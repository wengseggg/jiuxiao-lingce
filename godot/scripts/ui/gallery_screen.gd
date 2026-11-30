class_name GalleryScreen
extends Control

const CardViewScript := preload("res://scripts/ui/card_view.gd")

var game_data: GameData
var grid: GridContainer
var filter: OptionButton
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
	filter = OptionButton.new()
	filter.custom_minimum_size = Vector2(150, 38)
	for item in ["全部", "玄门", "四海", "山精", "九幽", "雷部", "中立"]:
		filter.add_item(item)
	filter.item_selected.connect(func(_i): _refresh())
	head.add_child(filter)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 6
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
	var wanted := filter.get_item_text(filter.selected)
	var shown := 0
	for card_id_key in game_data.cards:
		var card_id := String(card_id_key)
		var card_data := game_data.card(card_id)
		if wanted != "全部" and String(card_data.get("faction", "")) != wanted:
			continue
		var card := CardViewScript.new()
		card.setup(card_id, card_data, _card_art(card_id), Vector2(150, 190), true)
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
