class_name BattleScreen
extends Control

## Thin UI over BattleEngine V0. It intentionally shows only what the engine
## supports today: draw, mana, summon, attack, guard, fatigue, simple AI.

const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const CardViewScript := preload("res://scripts/ui/card_view.gd")

var game_data: GameData
var rules: DeckRules
var engine: BattleEngine
var selected_unit: int = -1
var loadout_hero: String = "qinglan"
var loadout_faction: String = "玄门"
var loadout_deck: Array = []
var loadout_extra: Array = []
var has_custom_loadout: bool = false
var mulligan_layer: Control
var mulligan_selected: Array = []
var mulligan_confirm: Button
var choice_layer: Control
var detail_layer: Control
var art_cache: Dictionary = {}
var last_banner_key: String = ""
var enemy_hp_bar: ProgressBar
var player_hp_bar: ProgressBar
var enemy_hero_button: Button

var player_status: Label
var enemy_status: Label
var enemy_board: HBoxContainer
var player_board: HBoxContainer
var hand_box: HBoxContainer
var ability_row: HBoxContainer
var log_view: RichTextLabel
var turn_label: Label
var end_button: Button
var message_label: Label

func _ready() -> void:
	if game_data == null:
		game_data = GameData.load_default()
	rules = DeckRulesScript.new(game_data)
	_build_ui()
	new_game()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#071318")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#0a2025"), Color("#0b1519"), Color("#050a0e")])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.width = 1280
	grad_tex.height = 720
	grad_tex.fill_from = Vector2(0, 0)
	grad_tex.fill_to = Vector2(1, 1)
	var scene_bg := TextureRect.new()
	scene_bg.texture = grad_tex
	scene_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene_bg.stretch_mode = TextureRect.STRETCH_SCALE
	scene_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scene_bg)

	# Dotted battlefield grid, close to the HTML version.
	var dot := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	dot.fill(Color(0, 0, 0, 0))
	dot.set_pixel(14, 14, Color(0.30, 0.62, 0.55, 0.16))
	var dot_tex := ImageTexture.create_from_image(dot)
	var dots := TextureRect.new()
	dots.texture = dot_tex
	dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dots.stretch_mode = TextureRect.STRETCH_TILE
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dots)

	if ResourceLoader.exists("res://assets/heroes/chixiao.webp"):
		var hero_bg := TextureRect.new()
		hero_bg.texture = load("res://assets/heroes/chixiao.webp")
		hero_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hero_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hero_bg.modulate = Color(0.58, 0.70, 0.74, 0.30)
		hero_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hero_bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)
	var header_pad := Control.new()
	header_pad.custom_minimum_size = Vector2(46, 0)
	header.add_child(header_pad)
	var title := Label.new()
	title.text = "九霄灵策"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	header.add_child(title)
	turn_label = Label.new()
	turn_label.add_theme_font_size_override("font_size", 20)
	turn_label.add_theme_color_override("font_color", Color("#ffe2a1"))
	turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(turn_label)
	var new_button := Button.new()
	new_button.text = "新开一局"
	new_button.custom_minimum_size = Vector2(96, 38)
	new_button.pressed.connect(new_game)
	header.add_child(new_button)
	end_button = Button.new()
	end_button.text = "结束回合"
	end_button.custom_minimum_size = Vector2(120, 38)
	end_button.add_theme_stylebox_override("normal", _action_style(Color("#6d4a16"), Color("#e8c574")))
	end_button.add_theme_stylebox_override("hover", _action_style(Color("#8a5f1d"), Color("#ffe2a1")))
	end_button.add_theme_stylebox_override("pressed", _action_style(Color("#4c330f"), Color("#f3dfb0")))
	end_button.pressed.connect(_on_end_turn)
	header.add_child(end_button)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# Left: both heroes.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(210, 0)
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	var enemy_panel := PanelContainer.new()
	enemy_panel.add_theme_stylebox_override("panel", _board_style(Color(0.10, 0.05, 0.06, 0.72), Color(0.55, 0.25, 0.22, 0.7)))
	left.add_child(enemy_panel)
	var enemy_box := VBoxContainer.new()
	enemy_box.add_theme_constant_override("separation", 2)
	enemy_panel.add_child(enemy_box)
	var enemy_portrait := TextureRect.new()
	enemy_portrait.texture = load("res://assets/heroes/chixiao.webp")
	enemy_portrait.custom_minimum_size = Vector2(190, 135)
	enemy_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	enemy_box.add_child(enemy_portrait)
	enemy_status = Label.new()
	enemy_status.add_theme_font_size_override("font_size", 13)
	enemy_status.add_theme_color_override("font_color", Color("#ffb3b3"))
	enemy_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_box.add_child(enemy_status)
	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.max_value = 30
	enemy_hp_bar.value = 30
	enemy_hp_bar.show_percentage = false
	enemy_hp_bar.custom_minimum_size = Vector2(0, 10)
	enemy_hp_bar.add_theme_stylebox_override("background", _bar_style(Color("#241315")))
	enemy_hp_bar.add_theme_stylebox_override("fill", _bar_style(Color("#d9534f")))
	enemy_box.add_child(enemy_hp_bar)
	enemy_hero_button = Button.new()
	enemy_hero_button.text = "攻击敌方命火"
	enemy_hero_button.custom_minimum_size = Vector2(0, 30)
	enemy_hero_button.add_theme_font_size_override("font_size", 12)
	enemy_hero_button.pressed.connect(_on_enemy_target.bind(-1))
	enemy_box.add_child(enemy_hero_button)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)

	var player_panel := PanelContainer.new()
	player_panel.add_theme_stylebox_override("panel", _board_style(Color(0.05, 0.12, 0.10, 0.72), Color(0.25, 0.55, 0.38, 0.7)))
	left.add_child(player_panel)
	var player_box := VBoxContainer.new()
	player_box.add_theme_constant_override("separation", 2)
	player_panel.add_child(player_box)
	var player_portrait := TextureRect.new()
	var ling_tex := load("res://assets/cards/ling_hu.webp") as Texture2D
	if ling_tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = ling_tex
		var tex_size := ling_tex.get_size()
		atlas.region = Rect2(tex_size.x * 0.05, tex_size.y * 0.16, tex_size.x * 0.90, tex_size.y * 0.58)
		player_portrait.texture = atlas
	player_portrait.custom_minimum_size = Vector2(190, 135)
	player_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	player_box.add_child(player_portrait)
	player_status = Label.new()
	player_status.add_theme_font_size_override("font_size", 13)
	player_status.add_theme_color_override("font_color", Color("#b9f0c9"))
	player_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_box.add_child(player_status)
	player_hp_bar = ProgressBar.new()
	player_hp_bar.max_value = 30
	player_hp_bar.value = 30
	player_hp_bar.show_percentage = false
	player_hp_bar.custom_minimum_size = Vector2(0, 10)
	player_hp_bar.add_theme_stylebox_override("background", _bar_style(Color("#0f241b")))
	player_hp_bar.add_theme_stylebox_override("fill", _bar_style(Color("#4f9a72")))
	player_box.add_child(player_hp_bar)
	ability_row = HBoxContainer.new()
	ability_row.add_theme_constant_override("separation", 4)
	left.add_child(ability_row)

	# Center: board and hand.
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 3)
	body.add_child(center)
	var enemy_label := Label.new()
	enemy_label.text = "对手场面"
	enemy_label.add_theme_font_size_override("font_size", 13)
	enemy_label.add_theme_color_override("font_color", Color("#ff9f9f"))
	center.add_child(enemy_label)
	enemy_board = HBoxContainer.new()
	enemy_board.custom_minimum_size = Vector2(0, 112)
	enemy_board.add_theme_constant_override("separation", 6)
	var enemy_frame := PanelContainer.new()
	enemy_frame.add_theme_stylebox_override("panel", _board_style(Color(0.18, 0.10, 0.10, 0.32), Color(0.55, 0.25, 0.22, 0.45)))
	enemy_frame.add_child(enemy_board)
	center.add_child(enemy_frame)
	var player_label := Label.new()
	player_label.text = "你的场面  ·  点灵兽选中，再点敌方目标攻击"
	player_label.add_theme_font_size_override("font_size", 13)
	player_label.add_theme_color_override("font_color", Color("#8fe2a8"))
	center.add_child(player_label)
	player_board = HBoxContainer.new()
	player_board.custom_minimum_size = Vector2(0, 112)
	player_board.add_theme_constant_override("separation", 6)
	var player_frame := PanelContainer.new()
	player_frame.add_theme_stylebox_override("panel", _board_style(Color(0.08, 0.16, 0.13, 0.32), Color(0.25, 0.55, 0.38, 0.45)))
	player_frame.add_child(player_board)
	center.add_child(player_frame)
	var hand_label := Label.new()
	hand_label.text = "手牌"
	hand_label.add_theme_font_size_override("font_size", 13)
	hand_label.add_theme_color_override("font_color", Color("#c9d7d2"))
	center.add_child(hand_label)
	hand_box = HBoxContainer.new()
	hand_box.add_theme_constant_override("separation", 4)
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(hand_box)
	message_label = Label.new()
	message_label.add_theme_font_size_override("font_size", 13)
	message_label.add_theme_color_override("font_color", Color("#ffd28a"))
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.add_child(message_label)

	# Right: log and weapon.
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(280, 0)
	right_panel.add_theme_stylebox_override("panel", _board_style(Color(0.03, 0.07, 0.08, 0.62), Color(0.24, 0.36, 0.33, 0.55)))
	body.add_child(right_panel)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right_panel.add_child(right)
	var log_label := Label.new()
	log_label.text = "灵策记录"
	log_label.add_theme_font_size_override("font_size", 18)
	log_label.add_theme_color_override("font_color", Color("#f3dfb0"))
	right.add_child(log_label)
	log_view = RichTextLabel.new()
	log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_view.scroll_following = true
	log_view.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(log_view)
	var hero_attack_button := Button.new()
	hero_attack_button.text = "法宝攻击"
	hero_attack_button.custom_minimum_size = Vector2(0, 42)
	hero_attack_button.add_theme_stylebox_override("normal", _action_style(Color("#12352c"), Color("#4f9a72")))
	hero_attack_button.add_theme_stylebox_override("hover", _action_style(Color("#1a4a3d"), Color("#8fe2a8")))
	hero_attack_button.pressed.connect(_on_hero_attack)
	right.add_child(hero_attack_button)

	_build_mulligan_layer()
	_build_choice_layer()
	_build_detail_layer()

func start_default() -> void:
	has_custom_loadout = false
	loadout_hero = "qinglan"
	loadout_faction = "玄门"
	loadout_deck = []
	loadout_extra = []
	new_game()

func start_battle(hero_id: String, faction: String, deck: Array, extra: Array) -> void:
	var result := rules.validate(deck, extra, hero_id, faction)
	if not bool(result["ok"]):
		message_label.text = "卡组不合法：%s" % String(result["errors"][0])
		return
	loadout_hero = hero_id
	loadout_faction = faction
	loadout_deck = deck.duplicate()
	loadout_extra = extra.duplicate()
	has_custom_loadout = true
	new_game()

func new_game() -> void:
	selected_unit = -1
	var hero_id := loadout_hero
	var faction := loadout_faction
	var deck: Array = loadout_deck
	var extra: Array = loadout_extra
	if not has_custom_loadout:
		var preset_data := rules.preset_for("qinglan", "玄门")
		if preset_data.is_empty():
			message_label.text = "找不到观星玄门预组。"
			return
		hero_id = "qinglan"
		faction = "玄门"
		deck = Array(preset_data["deck"])
		extra = Array(preset_data.get("extra", []))
	var enemy_hero := "chixiao" if hero_id != "chixiao" else "qinglan"
	var enemy_preset := rules.preset_for(enemy_hero, faction)
	if enemy_preset.is_empty():
		var candidates: Array = []
		for p in game_data.presets:
			if String(p.get("hero", "")) == enemy_hero:
				candidates.append(p)
		if candidates.is_empty():
			message_label.text = "找不到对手预组。"
			return
		enemy_preset = candidates[0]
	engine = BattleEngineScript.new(game_data)
	engine.start(
		hero_id, deck,
		enemy_hero, Array(enemy_preset["deck"]),
		randi(), extra, Array(enemy_preset.get("extra", [])), false
	)
	message_label.text = "起手换牌：%s（%s） vs %s。" % [
		String(game_data.hero(hero_id).get("name", hero_id)), faction,
		String(game_data.hero(enemy_hero).get("name", enemy_hero)),
	]
	_show_mulligan()

func _build_mulligan_layer() -> void:
	mulligan_layer = Control.new()
	mulligan_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mulligan_layer.z_index = 1000
	mulligan_layer.visible = false
	add_child(mulligan_layer)

func _build_detail_layer() -> void:
	detail_layer = Control.new()
	detail_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.z_index = 1100
	detail_layer.visible = false
	add_child(detail_layer)

func _show_card_detail(card_id: String) -> void:
	if detail_layer == null or card_id == "":
		return
	for child in detail_layer.get_children():
		child.queue_free()
	detail_layer.visible = true
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	detail_layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 430)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)
	var art_path := String(game_data.art.get(card_id, ""))
	if art_path != "" and ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.texture = load(art_path)
		art.custom_minimum_size = Vector2(280, 390)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(art)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var card_data := game_data.card(card_id)
	var title := Label.new()
	title.text = String(card_data.get("name", card_id))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	info.add_child(title)
	var meta := Label.new()
	meta.text = "%d费  ·  %s  ·  %d/%d" % [
		int(card_data.get("cost", 0)), String(card_data.get("type", "")),
		int(card_data.get("atk", 0)), int(card_data.get("hp", 0)),
	]
	meta.add_theme_font_size_override("font_size", 18)
	meta.add_theme_color_override("font_color", Color("#9fb1ad"))
	info.add_child(meta)
	var text := Label.new()
	text.text = String(card_data.get("text", ""))
	text.add_theme_font_size_override("font_size", 22)
	text.add_theme_color_override("font_color", Color("#e8f3ea"))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(420, 180)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(text)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(120, 44)
	close.pressed.connect(func(): detail_layer.visible = false)
	info.add_child(close)

func _build_choice_layer() -> void:
	choice_layer = Control.new()
	choice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_layer.z_index = 900
	choice_layer.visible = false
	add_child(choice_layer)

func _show_choice() -> void:
	if engine == null or choice_layer == null:
		return
	var pending: Dictionary = engine.state.get("pending_choice", {})
	if pending.is_empty():
		choice_layer.visible = false
		return
	for child in choice_layer.get_children():
		child.queue_free()
	choice_layer.visible = true
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 360)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var title := Label.new()
	title.text = String(pending.get("source", "观星"))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	box.add_child(title)
	var hint := Label.new()
	hint.text = "从发现的牌中选择一张加入手牌。"
	hint.add_theme_color_override("font_color", Color("#9fb1ad"))
	box.add_child(hint)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(cards)
	var entries: Array = Array(pending.get("entries", []))
	for i in range(entries.size()):
		var card_id := String(entries[i])
		var card_data := game_data.card(card_id)
		var button := Button.new()
		button.text = "%d费  %s" % [int(card_data.get("cost", 0)), String(card_data.get("name", card_id))]
		button.custom_minimum_size = Vector2(210, 120)
		button.tooltip_text = String(card_data.get("text", ""))
		var art_path := String(game_data.art.get(card_id, ""))
		if art_path != "" and ResourceLoader.exists(art_path):
			button.icon = load(art_path) as Texture2D
			button.add_theme_constant_override("icon_max_width", 44)
		button.pressed.connect(_on_choice_pick.bind(i))
		cards.add_child(button)

func _on_choice_pick(index: int) -> void:
	if engine == null:
		return
	engine.resolve_choice(index)
	choice_layer.visible = false
	_refresh()

func _show_mulligan() -> void:
	if engine == null or mulligan_layer == null:
		return
	for child in mulligan_layer.get_children():
		child.queue_free()
	mulligan_selected.clear()
	mulligan_layer.visible = true
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mulligan_layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mulligan_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 420)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var title := Label.new()
	title.text = "起手换牌"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	box.add_child(title)
	var hint := Label.new()
	hint.text = "点击要替换的牌，然后开始对局；换掉的牌会洗回命簿并抽回同样数量。"
	hint.add_theme_color_override("font_color", Color("#9fb1ad"))
	box.add_child(hint)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(cards)
	var p: Dictionary = engine.state["player"]
	for i in range(p["hand"].size()):
		var card_id := String(p["hand"][i])
		var card_data := game_data.card(card_id)
		var button := Button.new()
		button.toggle_mode = true
		button.text = "%d费  %s" % [int(card_data.get("cost", 0)), String(card_data.get("name", card_id))]
		button.custom_minimum_size = Vector2(210, 120)
		button.tooltip_text = String(card_data.get("text", ""))
		var art_path := String(game_data.art.get(card_id, ""))
		if art_path != "" and ResourceLoader.exists(art_path):
			button.icon = load(art_path) as Texture2D
			button.add_theme_constant_override("icon_max_width", 44)
		button.toggled.connect(func(on: bool): _on_mulligan_toggled(i, on))
		cards.add_child(button)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	mulligan_confirm = Button.new()
	mulligan_confirm.text = "开始对局"
	mulligan_confirm.custom_minimum_size = Vector2(180, 46)
	mulligan_confirm.pressed.connect(confirm_mulligan)
	actions.add_child(mulligan_confirm)

func _on_mulligan_toggled(index: int, on: bool) -> void:
	if on:
		if not mulligan_selected.has(index):
			mulligan_selected.append(index)
	else:
		mulligan_selected.erase(index)
	if mulligan_confirm != null:
		mulligan_confirm.text = "开始对局" if mulligan_selected.is_empty() else "换 %d 张并开始" % mulligan_selected.size()

func confirm_mulligan() -> void:
	if engine == null or mulligan_layer == null:
		return
	engine.finish_mulligan(mulligan_selected.duplicate())
	mulligan_selected.clear()
	mulligan_layer.visible = false
	_refresh()

func _action_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style

func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	return style

func _board_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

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

func _fill_slots(box: HBoxContainer, board: Array, own: bool) -> void:
	_clear(box)
	for i in range(5):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(104, 112)
		slot.add_theme_stylebox_override("panel", _board_style(Color(0.03, 0.06, 0.07, 0.55), Color(0.18, 0.28, 0.26, 0.55)))
		if i < board.size():
			var unit: Dictionary = board[i]
			var card: Button = _unit_card(unit, own)
			if own:
				card.pressed.connect(_on_own_unit.bind(int(unit["uid"])))
			else:
				card.pressed.connect(_on_enemy_target.bind(int(unit["uid"])))
			card.connect("detail_requested", Callable(self, "_show_card_detail"))
			slot.add_child(card)
		else:
			var empty := Label.new()
			empty.text = "空位"
			empty.add_theme_font_size_override("font_size", 12)
			empty.add_theme_color_override("font_color", Color(0.28, 0.38, 0.35, 0.8))
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			slot.add_child(empty)
		box.add_child(slot)

func _unit_card(unit: Dictionary, own: bool) -> Button:
	var card_id := String(unit.get("card_id", ""))
	var card_data := game_data.card(card_id)
	var keywords: Array = []
	if bool(unit.get("shield", false)):
		keywords.append("shield")
	if String(card_data.get("tribe", "")).contains("龙"):
		keywords.append("dragon")
	var card := CardViewScript.new()
	card.setup(card_id, card_data, _card_art(card_id), Vector2(104, 112), true, keywords)
	card.set_selected(own and selected_unit == int(unit.get("uid", -1)))
	card.set_exhausted(bool(unit.get("exhausted", false)))
	return card

func _show_turn_banner(text: String) -> void:
	var banner := Label.new()
	banner.text = text
	banner.add_theme_font_size_override("font_size", 40)
	banner.add_theme_color_override("font_color", Color("#ffe2a1"))
	banner.add_theme_color_override("font_outline_color", Color("#0a0f12"))
	banner.add_theme_constant_override("outline_size", 8)
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 82
	banner.offset_bottom = 142
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.z_index = 700
	add_child(banner)
	banner.modulate.a = 0.0
	banner.scale = Vector2(1.15, 1.15)
	banner.pivot_offset = Vector2(640, 30)
	var tween := create_tween()
	tween.tween_property(banner, "modulate:a", 1.0, 0.16)
	tween.parallel().tween_property(banner, "scale", Vector2.ONE, 0.16)
	tween.tween_interval(0.55)
	tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	tween.tween_callback(banner.queue_free)

func _spawn_float(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#080b0e"))
	label.add_theme_constant_override("outline_size", 6)
	label.position = Vector2(640, 300)
	label.z_index = 750
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", 240.0, 0.55)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.55)
	tween.tween_callback(label.queue_free)

func _unhandled_input(event: InputEvent) -> void:
	if engine == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if mulligan_layer != null and mulligan_layer.visible:
		return
	if detail_layer != null and detail_layer.visible:
		return
	if event.keycode == KEY_SPACE:
		_on_end_turn()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_H:
		_on_hero_attack()
		get_viewport().set_input_as_handled()

func _refresh() -> void:
	if engine == null:
		return
	var s: Dictionary = engine.state
	var p: Dictionary = s["player"]
	var e: Dictionary = s["enemy"]
	var weapon_text := "无"
	if p["weapon"] != null:
		weapon_text = "%s %d/%d" % [
			game_data.card(String(p["weapon"]["card_id"])).get("name", ""),
			int(p["weapon"]["atk"]), int(p["weapon"]["durability"]),
		]
	player_status.text = "你  %d 命火  ·  修为 %d/%d  ·  牌库 %d  ·  法宝 %s" % [
		int(p["hp"]), int(p["mana"]), int(p["max_mana"]), p["deck"].size(), weapon_text,
	]
	enemy_status.text = "对手  %d 命火  ·  修为 %d/%d  ·  牌库 %d" % [
		int(e["hp"]), int(e["mana"]), int(e["max_mana"]), e["deck"].size(),
	]
	if enemy_hp_bar != null:
		enemy_hp_bar.max_value = 30
		enemy_hp_bar.value = int(e["hp"])
	if player_hp_bar != null:
		player_hp_bar.max_value = 30
		player_hp_bar.value = int(p["hp"])
	turn_label.text = "%s  ·  第 %d 回合" % [
		"你的回合" if s["turn"] == "player" else "对手回合",
		int(s["turn_count"]),
	]
	turn_label.add_theme_color_override("font_color", Color("#8fe2a8") if s["turn"] == "player" else Color("#ff9f9f"))
	var banner_key := "%s-%s" % [str(s["turn"]), str(s["turn_count"])]
	if banner_key != last_banner_key and not bool(s["game_over"]):
		last_banner_key = banner_key
		_show_turn_banner("你的回合" if s["turn"] == "player" else "对手回合")
	end_button.disabled = s["turn"] != "player" or bool(s["game_over"])
	_clear(enemy_board)
	_clear(player_board)
	_clear(hand_box)
	_clear(ability_row)
	_fill_slots(enemy_board, e["board"], false)
	_fill_slots(player_board, p["board"], true)
	for unit in p["board"]:
		if String(unit.get("card_id", "")) in ["ling_hu", "zhen_shi"] and not bool(unit.get("used_ability_turn", false)):
			var ability := Button.new()
			ability.text = "主动技" if String(unit["card_id"]) == "zhen_shi" else "吞月"
			ability.custom_minimum_size = Vector2(96, 38)
			ability.pressed.connect(_on_activated.bind(int(unit["uid"])))
			ability_row.add_child(ability)
	for i in range(p["hand"].size()):
		var card_id := String(p["hand"][i])
		var card_data := game_data.card(card_id)
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		var button := CardViewScript.new()
		button.setup(card_id, card_data, _card_art(card_id), Vector2(108, 126), true)
		button.disabled = s["turn"] != "player" or engine.cost_of("player", card_id) > int(p["mana"]) or bool(s["game_over"])
		button.pressed.connect(_on_hand_card.bind(i))
		button.connect("detail_requested", Callable(self, "_show_card_detail"))
		wrap.add_child(button)
		if engine.can_special_summon("player", i):
			var special := Button.new()
			special.text = "特殊召唤"
			special.custom_minimum_size = Vector2(140, 30)
			special.pressed.connect(_on_special_summon.bind(i))
			wrap.add_child(special)
		hand_box.add_child(wrap)
	var lines: Array = []
	for entry in s["log"].slice(maxi(0, s["log"].size() - 10)):
		lines.append(String(entry))
	log_view.text = "\n".join(lines)
	if bool(s["game_over"]):
		message_label.text = "对局结束：%s" % ("你赢了" if s["winner"] == "player" else "你输了")
	if choice_layer != null and not choice_layer.visible and not Dictionary(s.get("pending_choice", {})).is_empty():
		_show_choice()

func _clear(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()

func _on_hand_card(index: int) -> void:
	if engine == null:
		return
	engine.play_card("player", index)
	_refresh()

func _on_own_unit(uid: int) -> void:
	selected_unit = -1 if selected_unit == uid else uid
	message_label.text = "已选中灵兽，点敌方灵兽或命火攻击。" if selected_unit >= 0 else "已取消选中。"
	_refresh()

func _on_enemy_target(uid: int) -> void:
	if engine == null or selected_unit < 0:
		message_label.text = "先点一只己方灵兽。"
		return
	var target: Variant = "hero" if uid < 0 else uid
	var foe_before := int(engine.state["enemy"]["hp"])
	var ok := engine.attack("player", selected_unit, target)
	message_label.text = "" if ok else "这个目标当前不能攻击。"
	if ok:
		var lost := foe_before - int(engine.state["enemy"]["hp"])
		if lost > 0: _spawn_float("-%d" % lost, Color("#ff8b7a"))
	selected_unit = -1
	_refresh()

func _on_special_summon(index: int) -> void:
	if engine == null:
		return
	engine.special_summon("player", index)
	_refresh()

func _on_activated(uid: int) -> void:
	if engine == null:
		return
	engine.use_activated("player", uid)
	_refresh()

func _on_hero_attack() -> void:
	if engine == null:
		return
	var guards: Array = []
	for unit in engine.state["enemy"]["board"]:
		if Array(unit.get("keywords", [])).has("guard"):
			guards.append(unit)
	if not guards.is_empty():
		engine.hero_attack("player", int(guards[0]["uid"]))
	else:
		engine.hero_attack("player", "hero")
	_refresh()

func _on_end_turn() -> void:
	if engine == null or engine.state["turn"] != "player" or bool(engine.state["game_over"]):
		return
	engine.end_turn("player")
	_refresh()
	await get_tree().create_timer(0.7).timeout
	if engine == null or bool(engine.state["game_over"]):
		return
	engine.ai_take_turn()
	_refresh()
