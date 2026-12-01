class_name BattleScreen
extends Control

## Thin UI over BattleEngine V0. It intentionally shows only what the engine
## supports today: draw, mana, summon, attack, guard, fatigue, simple AI.

const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const CardViewScript := preload("res://scripts/ui/card_view.gd")
const SettingsScreenScript := preload("res://scripts/ui/settings_screen.gd")
const ACTIVE_ABILITY_LABELS := {"ling_hu": "吞月", "zhen_shi": "主动技", "hai_gu": "归冥", "v4_2_01": "结寨", "v4_2_11": "森罗", "v4_1_13": "守冢"}

var game_data: GameData
var rules: DeckRules
var engine: BattleEngine
var selected_unit: int = -1
var loadout_hero: String = "qinglan"
var loadout_faction: String = "玄门"
var loadout_deck: Array = []
var loadout_extra: Array = []
var has_custom_loadout: bool = false
var trial_mode: bool = false
var trial_data: Dictionary = {}
var mulligan_layer: Control
var mulligan_selected: Array = []
var mulligan_confirm: Button
var choice_layer: Control
var detail_layer: Control
var art_cache: Dictionary = {}
var last_banner_key: String = ""
var enemy_hp_bar: ProgressBar
var player_hp_bar: ProgressBar
var enemy_portrait: TextureRect
var player_portrait: TextureRect
var enemy_hero_button: Button

var player_status: Label
var enemy_status: Label
var enemy_board: HBoxContainer
var player_board: HBoxContainer
var hand_box: Control
var ability_row: HBoxContainer
var log_view: RichTextLabel
var enemy_hand_row: HBoxContainer
var enemy_mana_bar: ProgressBar
var player_mana_bar: ProgressBar
var enemy_shields: Array = []
var player_shields: Array = []
var enemy_mana_crystals: Array = []
var player_mana_crystals: Array = []
var enemy_zone_labels: Array = []
var player_zone_labels: Array = []
var enemy_deck_label: Label
var enemy_extra_label: Label
var enemy_grave_label: Label
var player_deck_label: Label
var player_extra_label: Label
var player_grave_label: Label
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
	bg.color = Color("#071116")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#0b2a2b"), Color("#07161a"), Color("#041012")])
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

	if ResourceLoader.exists("res://assets/heroes/main-menu.webp"):
		var hero_bg := TextureRect.new()
		hero_bg.texture = load("res://assets/heroes/main-menu.webp")
		hero_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hero_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hero_bg.modulate = Color(0.34, 0.62, 0.62, 0.24)
		hero_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hero_bg)

	var dot := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	dot.fill(Color(0, 0, 0, 0))
	dot.set_pixel(13, 13, Color(0.45, 0.78, 0.65, 0.12))
	var dots := TextureRect.new()
	dots.texture = ImageTexture.create_from_image(dot)
	dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dots.stretch_mode = TextureRect.STRETCH_TILE
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dots)

	# Top bar
	var top := _panel_at(null, Rect2(0, 0, 1280, 54), Color(0.015, 0.055, 0.065, 0.94), Color(0.55, 0.45, 0.24, 0.55))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var brand := Label.new()
	brand.text = "九霄灵策"
	brand.position = Vector2(20, 5)
	brand.size = Vector2(230, 30)
	brand.add_theme_font_size_override("font_size", 24)
	brand.add_theme_color_override("font_color", Color("#f1d79a"))
	brand.add_theme_color_override("font_outline_color", Color("#071014"))
	brand.add_theme_constant_override("outline_size", 4)
	add_child(brand)
	var brand_sub := Label.new()
	brand_sub.text = "JIU XIAO LING CE  ·  灵策对局"
	brand_sub.position = Vector2(20, 35)
	brand_sub.size = Vector2(220, 14)
	brand_sub.add_theme_font_size_override("font_size", 9)
	brand_sub.add_theme_color_override("font_color", Color(0.63, 0.72, 0.65, 0.85))
	add_child(brand_sub)
	var badge := _panel_at(null, Rect2(470, 9, 340, 36), Color(0.07, 0.18, 0.20, 0.92), Color(0.48, 0.66, 0.55, 0.55))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_label = Label.new()
	turn_label.position = Vector2(478, 15)
	turn_label.size = Vector2(324, 24)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_label.add_theme_font_size_override("font_size", 15)
	turn_label.add_theme_color_override("font_color", Color("#ffe2a1"))
	add_child(turn_label)
	var new_button := Button.new()
	new_button.text = "新开一局"
	new_button.position = Vector2(940, 9)
	new_button.size = Vector2(112, 36)
	new_button.add_theme_font_size_override("font_size", 12)
	new_button.pressed.connect(new_game)
	add_child(new_button)

	# Left: enemy then player hero cards.
	var enemy_panel := _panel_at(null, Rect2(14, 64, 240, 184), Color(0.08, 0.13, 0.14, 0.90), Color(0.58, 0.30, 0.25, 0.62))
	enemy_portrait = TextureRect.new()
	enemy_portrait.position = Vector2(9, 9)
	enemy_portrait.size = Vector2(52, 72)
	enemy_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	enemy_panel.add_child(enemy_portrait)
	enemy_status = Label.new()
	enemy_status.position = Vector2(68, 8)
	enemy_status.size = Vector2(110, 58)
	enemy_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_status.add_theme_font_size_override("font_size", 10)
	enemy_status.add_theme_color_override("font_color", Color("#f0c8c0"))
	enemy_panel.add_child(enemy_status)
	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.position = Vector2(68, 72)
	enemy_hp_bar.size = Vector2(110, 7)
	enemy_hp_bar.max_value = 30
	enemy_hp_bar.value = 30
	enemy_hp_bar.show_percentage = false
	enemy_hp_bar.add_theme_stylebox_override("background", _bar_style(Color("#241315")))
	enemy_hp_bar.add_theme_stylebox_override("fill", _bar_style(Color("#d9534f")))
	enemy_panel.add_child(enemy_hp_bar)
	enemy_mana_bar = ProgressBar.new()
	enemy_mana_bar.position = Vector2(68, 84)
	enemy_mana_bar.size = Vector2(110, 5)
	enemy_mana_bar.max_value = 10
	enemy_mana_bar.value = 0
	enemy_mana_bar.show_percentage = false
	enemy_mana_bar.add_theme_stylebox_override("background", _bar_style(Color("#1d241d")))
	enemy_mana_bar.add_theme_stylebox_override("fill", _bar_style(Color("#c9a957")))
	enemy_panel.add_child(enemy_mana_bar)
	enemy_shields = _make_shield_row(Vector2(68, 92), 5)
	enemy_mana_crystals = _make_mana_crystals(Vector2(68, 128), 10)
	enemy_hero_button = Button.new()
	enemy_hero_button.text = "攻击敌方命火"
	enemy_hero_button.position = Vector2(68, 148)
	enemy_hero_button.size = Vector2(110, 27)
	enemy_hero_button.add_theme_font_size_override("font_size", 10)
	enemy_hero_button.pressed.connect(_on_enemy_target.bind(-1))
	enemy_panel.add_child(enemy_hero_button)

	var player_panel := _panel_at(null, Rect2(880, 480, 180, 220), Color(0.06, 0.14, 0.12, 0.92), Color(0.28, 0.62, 0.42, 0.70))
	player_portrait = TextureRect.new()
	player_portrait.position = Vector2(9, 9)
	player_portrait.size = Vector2(52, 72)
	player_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	player_panel.add_child(player_portrait)
	player_status = Label.new()
	player_status.position = Vector2(68, 8)
	player_status.size = Vector2(110, 58)
	player_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_status.add_theme_font_size_override("font_size", 10)
	player_status.add_theme_color_override("font_color", Color("#c7f0d3"))
	player_panel.add_child(player_status)
	player_hp_bar = ProgressBar.new()
	player_hp_bar.position = Vector2(68, 72)
	player_hp_bar.size = Vector2(110, 7)
	player_hp_bar.max_value = 30
	player_hp_bar.value = 30
	player_hp_bar.show_percentage = false
	player_hp_bar.add_theme_stylebox_override("background", _bar_style(Color("#0f241b")))
	player_hp_bar.add_theme_stylebox_override("fill", _bar_style(Color("#4f9a72")))
	player_panel.add_child(player_hp_bar)
	player_mana_bar = ProgressBar.new()
	player_mana_bar.position = Vector2(68, 84)
	player_mana_bar.size = Vector2(110, 5)
	player_mana_bar.max_value = 10
	player_mana_bar.value = 0
	player_mana_bar.show_percentage = false
	player_mana_bar.add_theme_stylebox_override("background", _bar_style(Color("#1d241d")))
	player_mana_bar.add_theme_stylebox_override("fill", _bar_style(Color("#7fd6ad")))
	player_panel.add_child(player_mana_bar)
	player_shields = _make_shield_row(Vector2(68, 92), 5)
	player_mana_crystals = _make_mana_crystals(Vector2(68, 128), 10)

	# Center: enemy hand backs, two boards, hand.
	var enemy_hand_frame := _panel_at(null, Rect2(230, 56, 640, 44), Color(0.03, 0.08, 0.09, 0.66), Color(0.22, 0.36, 0.33, 0.46))
	enemy_hand_row = HBoxContainer.new()
	enemy_hand_row.position = Vector2(8, 5)
	enemy_hand_row.size = Vector2(624, 34)
	enemy_hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_hand_row.add_theme_constant_override("separation", 4)
	enemy_hand_frame.add_child(enemy_hand_row)

	var enemy_label := _small_text("对手场面  ·  手牌", Vector2(238, 102), Vector2(400, 18), Color(0.77, 0.55, 0.50))
	var enemy_frame := _panel_at(null, Rect2(230, 132, 640, 160), Color(0.10, 0.055, 0.055, 0.62), Color(0.85, 0.42, 0.32, 0.72))
	enemy_board = HBoxContainer.new()
	enemy_board.position = Vector2(8, 7)
	enemy_board.size = Vector2(624, 146)
	enemy_board.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_board.add_theme_constant_override("separation", 5)
	enemy_frame.add_child(enemy_board)

	var divider := _small_text("—  战 场  —", Vector2(230, 294), Vector2(268, 18), Color(0.63, 0.61, 0.46))
	divider.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var player_label := _small_text("你的场面  ·  点灵兽选中，再点敌方目标攻击", Vector2(238, 298), Vector2(660, 18), Color(0.56, 0.85, 0.64))
	var player_frame := _panel_at(null, Rect2(230, 320, 640, 160), Color(0.035, 0.13, 0.10, 0.62), Color(0.34, 0.82, 0.55, 0.72))
	player_board = HBoxContainer.new()
	player_board.position = Vector2(8, 7)
	player_board.size = Vector2(624, 146)
	player_board.alignment = BoxContainer.ALIGNMENT_CENTER
	player_board.add_theme_constant_override("separation", 5)
	player_frame.add_child(player_board)

	enemy_zone_labels = _build_zone_row(100, true)
	player_zone_labels = _build_zone_row(486)

	# Left under enemy: deck + grave.
	var enemy_piles := _panel_at(null, Rect2(14, 250, 210, 150), Color(0.04, 0.09, 0.10, 0.86), Color(0.36, 0.42, 0.30, 0.52))
	_pile_visual(enemy_piles, Vector2(14, 14), Color("#7a3d2e"))
	_relic_icon(enemy_piles, Vector2(58, 14), "境", Color("#315a6b"), "circle")
	_relic_icon(enemy_piles, Vector2(14, 74), "冥", Color("#4b4232"), "arch")
	enemy_deck_label = _rail_label(Vector2(100, 14), "卡组 · 0", 10)
	enemy_extra_label = _rail_label(Vector2(100, 48), "秘境 · 0", 10)
	enemy_grave_label = _rail_label(Vector2(100, 82), "冥府 · 0", 10)

	# Right rail: end turn and player piles.
	var player_piles := _panel_at(null, Rect2(880, 250, 180, 170), Color(0.04, 0.09, 0.09, 0.84), Color(0.42, 0.44, 0.30, 0.52))
	_pile_visual(player_piles, Vector2(14, 46), Color("#2f5a43"))
	_relic_icon(player_piles, Vector2(58, 46), "境", Color("#315a6b"), "circle")
	_relic_icon(player_piles, Vector2(14, 106), "冥", Color("#4b4232"), "arch")

	player_deck_label = _rail_label(Vector2(100, 46), "卡组 · 0", 9)
	player_extra_label = _rail_label(Vector2(100, 76), "秘境 · 0", 9)
	player_grave_label = _rail_label(Vector2(100, 106), "冥府 · 0", 9)

	ability_row = HBoxContainer.new()
	ability_row.position = Vector2(230, 512)
	ability_row.size = Vector2(640, 28)
	ability_row.add_theme_constant_override("separation", 5)
	add_child(ability_row)
	message_label = Label.new()
	message_label.position = Vector2(230, 540)
	message_label.size = Vector2(640, 16)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 11)
	message_label.add_theme_color_override("font_color", Color("#ffd28a"))
	add_child(message_label)
	var hand_label := _small_text("手 牌  ·  HAND", Vector2(236, 536), Vector2(300, 14), Color(0.63, 0.72, 0.65))
	hand_box = Control.new()
	hand_box.position = Vector2(230, 546)
	hand_box.size = Vector2(640, 180)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)

	# Right: duel log and actions.
	var log_panel := _panel_at(null, Rect2(1070, 54, 196, 652), Color(0.018, 0.055, 0.062, 0.86), Color(0.30, 0.44, 0.38, 0.58))
	var log_label := Label.new()
	log_label.text = "灵策记录"
	log_label.position = Vector2(14, 10)
	log_label.size = Vector2(166, 28)
	log_label.add_theme_font_size_override("font_size", 18)
	log_label.add_theme_color_override("font_color", Color("#f1d79a"))
	log_panel.add_child(log_label)
	var log_sub := Label.new()
	log_sub.text = "DUEL LOG  ·  对局记录"
	log_sub.position = Vector2(15, 36)
	log_sub.size = Vector2(166, 16)
	log_sub.add_theme_font_size_override("font_size", 9)
	log_sub.add_theme_color_override("font_color", Color(0.55, 0.65, 0.60))
	log_panel.add_child(log_sub)
	log_view = RichTextLabel.new()
	log_view.position = Vector2(12, 60)
	log_view.size = Vector2(172, 425)
	log_view.scroll_following = true
	log_view.add_theme_font_size_override("normal_font_size", 11)
	log_view.add_theme_color_override("default_color", Color(0.78, 0.84, 0.78))
	log_panel.add_child(log_view)

	end_button = Button.new()
	end_button.text = "结束回合"
	end_button.position = Vector2(10, 500)
	end_button.size = Vector2(172, 38)
	end_button.add_theme_font_size_override("font_size", 14)
	end_button.add_theme_stylebox_override("normal", _action_style(Color("#6d4a16"), Color("#e8c574")))
	end_button.add_theme_stylebox_override("hover", _action_style(Color("#8a5f1d"), Color("#ffe2a1")))
	end_button.add_theme_stylebox_override("pressed", _action_style(Color("#4c330f"), Color("#f3dfb0")))
	end_button.pressed.connect(_on_end_turn)
	log_panel.add_child(end_button)
	var hero_attack_button := Button.new()
	hero_attack_button.text = "法宝攻击"
	hero_attack_button.position = Vector2(10, 550)
	hero_attack_button.size = Vector2(172, 38)
	hero_attack_button.add_theme_font_size_override("font_size", 12)
	hero_attack_button.add_theme_stylebox_override("normal", _action_style(Color("#12352c"), Color("#4f9a72")))
	hero_attack_button.add_theme_stylebox_override("hover", _action_style(Color("#1a4a3d"), Color("#8fe2a8")))
	hero_attack_button.pressed.connect(_on_hero_attack)
	log_panel.add_child(hero_attack_button)
	_build_mulligan_layer()
	_build_choice_layer()
	_build_detail_layer()

func _pile_visual(parent: Control, origin: Vector2, tint: Color) -> void:
	for i in range(3):
		var card := Panel.new()
		card.position = origin + Vector2(i * 2, -i * 2)
		card.size = Vector2(38, 52)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(tint.r, tint.g, tint.b, 0.72)
		style.border_color = Color(0.72, 0.60, 0.36, 0.8)
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		card.add_theme_stylebox_override("panel", style)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(card)
		var mark := Label.new()
		mark.text = "策"
		mark.add_theme_font_size_override("font_size", 16)
		mark.add_theme_color_override("font_color", Color(1, 0.88, 0.58, 0.55))
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mark)

func _relic_icon(parent: Control, origin: Vector2, glyph: String, tint: Color, shape: String) -> void:
	var panel := Panel.new()
	panel.position = origin
	panel.size = Vector2(40, 46)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(tint.r, tint.g, tint.b, 0.70)
	style.border_color = Color(0.72, 0.60, 0.36, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22 if shape == "circle" else 12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var label := Label.new()
	label.text = glyph
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#ffe2a1"))
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)

func _make_shield_row(origin: Vector2, count: int) -> Array:
	var row := HBoxContainer.new()
	row.position = origin
	row.size = Vector2(132, 32)
	row.add_theme_constant_override("separation", 3)
	var panels: Array = []
	for i in range(count):
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(24, 30)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := Label.new()
		mark.text = "◇"
		mark.add_theme_font_size_override("font_size", 12)
		mark.add_theme_color_override("font_color", Color("#ffe2a1"))
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(mark)
		row.add_child(panel)
		panels.append(panel)
	add_child(row)
	return panels

func _make_mana_crystals(origin: Vector2, count: int) -> Array:
	var row := HBoxContainer.new()
	row.position = origin
	row.size = Vector2(132, 16)
	row.add_theme_constant_override("separation", 2)
	var panels: Array = []
	for i in range(count):
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(10, 14)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(panel)
		panels.append(panel)
	add_child(row)
	return panels

func _update_shields(panels: Array, hp: int, tint: Color) -> void:
	for i in range(panels.size()):
		var panel: Panel = panels[i]
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(7)
		style.set_border_width_all(2)
		var active := hp > i * 6
		style.bg_color = Color(tint.r, tint.g, tint.b, 0.82) if active else Color(0.04, 0.06, 0.07, 0.8)
		style.border_color = tint.lightened(0.30) if active else Color(0.16, 0.22, 0.20, 0.8)
		panel.add_theme_stylebox_override("panel", style)

func _update_mana(panels: Array, mana: int, max_mana: int) -> void:
	for i in range(panels.size()):
		var panel: Panel = panels[i]
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(2)
		style.set_border_width_all(2)
		if i < mana:
			style.bg_color = Color("#7fd6ad")
			style.border_color = Color("#d8ffe9")
		elif i < max_mana:
			style.bg_color = Color("#345a4a")
			style.border_color = Color("#5f8a72")
		else:
			style.bg_color = Color(0.06, 0.09, 0.08, 0.8)
			style.border_color = Color(0.14, 0.20, 0.18, 0.8)
		panel.add_theme_stylebox_override("panel", style)

func _build_zone_row(y: float, reverse: bool = false) -> Array:
	var row := HBoxContainer.new()
	row.position = Vector2(268, y)
	row.size = Vector2(640, 28)
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	var labels: Array = []
	for pos in range(5):
		var idx := (4 - pos) if reverse else pos
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(121, 28)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.035, 0.085, 0.085, 0.88)
		style.border_color = Color(0.55, 0.46, 0.28, 0.55) if idx == 0 else Color(0.28, 0.42, 0.37, 0.55)
		style.set_border_width_all(2)
		style.set_corner_radius_all(7)
		slot.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = "异象 · —" if idx == 0 else ("符阵 · —" if idx <= 3 else "法宝 · —")
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_color_override("font_color", Color(0.72, 0.78, 0.67))
		label.clip_text = true
		slot.add_child(label)
		row.add_child(slot)
		labels.append(label)
	return labels

func _update_zone_labels(labels: Array, side: Dictionary) -> void:
	if labels.size() < 5:
		return
	var field_name := "—"
	if side.get("field", null) != null:
		field_name = String(game_data.card(String(side["field"].get("card_id", ""))).get("name", "—"))
	labels[0].text = "异象 · %s" % field_name
	for i in range(3):
		var trap_name := "—"
		if i < Array(side.get("traps", [])).size():
			trap_name = String(game_data.card(String(side["traps"][i].get("card_id", ""))).get("name", "—"))
		labels[i + 1].text = "符阵 · %s" % trap_name
	var weapon_name := "—"
	if side.get("weapon", null) != null:
		weapon_name = String(game_data.card(String(side["weapon"].get("card_id", ""))).get("name", "—"))
	labels[4].text = "法宝 · %s" % weapon_name

func _rail_label(pos: Vector2, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = Vector2(108, 30)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#d9c891"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label

func _panel_at(parent: Control, rect: Rect2, fill: Color, border: Color) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel", _board_style(fill, border))
	if parent == null:
		add_child(panel)
	else:
		parent.add_child(panel)
	return panel

func _small_text(text: String, pos: Vector2, size: Vector2, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = size
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label

func start_default() -> void:
	has_custom_loadout = false
	trial_mode = false
	trial_data = {}
	loadout_hero = "qinglan"
	loadout_faction = "玄门"
	loadout_deck = []
	loadout_extra = []
	new_game()

func start_battle(hero_id: String, faction: String, deck: Array, extra: Array) -> void:
	trial_mode = false
	trial_data = {}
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

func start_trial(trial: Dictionary) -> void:
	trial_mode = true
	trial_data = trial.duplicate(true)
	var preset_data := rules.preset_for("qinglan", "玄门")
	if preset_data.is_empty():
		preset_data = rules.preset_for("qinglan", "雷部")
	if preset_data.is_empty():
		message_label.text = "找不到试炼所需预组。"
		return
	var enemy_preset := rules.preset_for("chixiao", "玄门")
	if enemy_preset.is_empty():
		enemy_preset = rules.preset_for("chixiao", "四海")
	engine = BattleEngineScript.new(game_data)
	engine.start_trial(
		trial, "qinglan", Array(preset_data.get("deck", [])),
		"chixiao", Array(enemy_preset.get("deck", [])),
		randi(), Array(trial.get("extra", [])), Array(enemy_preset.get("extra", []))
	)
	selected_unit = -1
	if mulligan_layer != null:
		mulligan_layer.visible = false
	_refresh()
	message_label.text = "试炼目标：%s" % String(trial.get("task", ""))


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
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style

func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	return style

func _board_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func _hero_art(hero_id: String) -> Texture2D:
	var path := "res://assets/heroes/%s.webp" % hero_id
	if not ResourceLoader.exists(path):
		path = "res://assets/heroes/chixiao.webp"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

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
		slot.custom_minimum_size = Vector2(108, 132)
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
			empty.text = ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ"][i]
			empty.add_theme_font_size_override("font_size", 22)
			empty.add_theme_color_override("font_color", Color(0.24, 0.34, 0.31, 0.75))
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
	card.setup(card_id, card_data, _card_art(card_id), Vector2(104, 128), true, keywords)
	card.set_selected(own and selected_unit == int(unit.get("uid", -1)))
	card.set_exhausted(bool(unit.get("exhausted", false)))
	return card

func _animations_on() -> bool:
	return SettingsScreenScript.animations_enabled()

func _show_turn_banner(text: String) -> void:
	# Keep the battlefield clean; the top turn badge already shows the phase.
	message_label.text = text
func _spawn_float(text: String, color: Color) -> void:
	if not _animations_on():
		return
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#0a0f12"))
	label.add_theme_constant_override("outline_size", 5)
	label.position = Vector2(620, 260)
	label.size = Vector2(80, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", 210.0, 0.55)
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
	if player_portrait != null:
		player_portrait.texture = _hero_art(String(p.get("hero_id", "qinglan")))
	if enemy_portrait != null:
		enemy_portrait.texture = _hero_art(String(e.get("hero_id", "chixiao")))
	player_status.text = "%s\n命火 %d/30  ·  修为 %d/%d\n牌库 %d  ·  %s" % [
		String(game_data.hero(String(p.get("hero_id", "qinglan"))).get("name", "守卷人")),
		int(p["hp"]), int(p["mana"]), int(p["max_mana"]), p["deck"].size(), weapon_text,
	]
	enemy_status.text = "%s\n命火 %d/30  ·  修为 %d/%d\n牌库 %d" % [
		String(game_data.hero(String(e.get("hero_id", "chixiao"))).get("name", "对手")),
		int(e["hp"]), int(e["mana"]), int(e["max_mana"]), e["deck"].size(),
	]
	if player_mana_bar != null:
		player_mana_bar.max_value = 10
		player_mana_bar.value = int(p["mana"])
	if enemy_mana_bar != null:
		enemy_mana_bar.max_value = 10
		enemy_mana_bar.value = int(e["mana"])
	_update_zone_labels(enemy_zone_labels, e)
	_update_zone_labels(player_zone_labels, p)
	if enemy_deck_label != null:
		enemy_deck_label.text = "卡组 · %d" % Array(e["deck"]).size()
	if enemy_extra_label != null:
		enemy_extra_label.text = "秘境 · %d" % Array(e.get("extra", [])).size()
	if enemy_grave_label != null:
		enemy_grave_label.text = "冥府 · %d" % Array(e["grave"]).size()
	if player_deck_label != null:
		player_deck_label.text = "卡组 · %d" % Array(p["deck"]).size()
	if player_extra_label != null:
		player_extra_label.text = "秘境 · %d" % Array(p.get("extra", [])).size()
	if player_grave_label != null:
		player_grave_label.text = "冥府 · %d" % Array(p["grave"]).size()
	if enemy_hp_bar != null:
		enemy_hp_bar.max_value = 30
		enemy_hp_bar.value = int(e["hp"])
	if player_hp_bar != null:
		player_hp_bar.max_value = 30
		player_hp_bar.value = int(p["hp"])
	_update_shields(enemy_shields, int(e["hp"]), Color("#d9534f"))
	_update_shields(player_shields, int(p["hp"]), Color("#4f9a72"))
	_update_mana(enemy_mana_crystals, int(e["mana"]), int(e["max_mana"]))
	_update_mana(player_mana_crystals, int(p["mana"]), int(p["max_mana"]))
	turn_label.text = "%s  ·  第 %d 回合" % [
		"你的回合" if s["turn"] == "player" else "对手回合",
		int(s["turn_count"]),
	]
	turn_label.add_theme_color_override("font_color", Color("#8fe2a8") if s["turn"] == "player" else Color("#ff9f9f"))
	var banner_key := "%s-%s" % [str(s["turn"]), str(s["turn_count"])]
	if banner_key != last_banner_key and not bool(s["game_over"]):
		last_banner_key = banner_key
		if trial_mode:
			message_label.text = "试炼目标：%s" % String(trial_data.get("task", ""))
		else:
			message_label.text = ""
	end_button.disabled = s["turn"] != "player" or bool(s["game_over"])
	_clear(enemy_board)
	_clear(player_board)
	_clear(hand_box)
	_clear(ability_row)
	_clear(enemy_hand_row)
	for i in range(mini(8, Array(e["hand"]).size())):
		var back := PanelContainer.new()
		back.custom_minimum_size = Vector2(38, 44)
		back.add_theme_stylebox_override("panel", _board_style(Color(0.08, 0.22, 0.23, 0.95), Color(0.48, 0.66, 0.55, 0.72)))
		var mark := Label.new()
		mark.text = "灵"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size", 12)
		mark.add_theme_color_override("font_color", Color("#d6c17b"))
		back.add_child(mark)
		enemy_hand_row.add_child(back)
	_fill_slots(enemy_board, e["board"], false)
	_fill_slots(player_board, p["board"], true)
	for unit in p["board"]:
		var active_id := String(unit.get("card_id", ""))
		if ACTIVE_ABILITY_LABELS.has(active_id) and not bool(unit.get("used_ability_turn", false)):
			var ability := Button.new()
			ability.text = ACTIVE_ABILITY_LABELS[active_id]
			ability.custom_minimum_size = Vector2(96, 30)
			ability.add_theme_font_size_override("font_size", 11)
			ability.add_theme_stylebox_override("normal", _action_style(Color("#12352c"), Color("#4f9a72")))
			ability.add_theme_stylebox_override("hover", _action_style(Color("#1a4a3d"), Color("#8fe2a8")))
			ability.pressed.connect(_on_activated.bind(int(unit["uid"])))
			ability_row.add_child(ability)
	var field_data: Variant = p.get("field", null)
	if field_data != null and field_data is Dictionary:
		var field_id := String(field_data.get("card_id", ""))
		if not field_id.is_empty() and int(field_data.get("used_turn", -1)) != int(engine.state.get("turn_count", 0)):
			var field_button := Button.new()
			var field_name := String(game_data.card(field_id).get("name", field_id))
			field_button.text = "领域 · %s" % field_name
			field_button.custom_minimum_size = Vector2(150, 30)
			field_button.add_theme_font_size_override("font_size", 11)
			field_button.add_theme_stylebox_override("normal", _action_style(Color("#3a2b10"), Color("#c9a957")))
			field_button.add_theme_stylebox_override("hover", _action_style(Color("#5a4218"), Color("#ffe2a1")))
			field_button.pressed.connect(_on_field_activated)
			ability_row.add_child(field_button)
	for i in range(p["hand"].size()):
		var card_id := String(p["hand"][i])
		var card_data := game_data.card(card_id)
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		var button := CardViewScript.new()
		button.setup(card_id, card_data, _card_art(card_id), Vector2(110, 146), true)
		button.disabled = s["turn"] != "player" or engine.cost_of("player", card_id) > int(p["mana"]) or bool(s["game_over"])
		button.pressed.connect(_on_hand_card.bind(i))
		button.connect("detail_requested", Callable(self, "_show_card_detail"))
		wrap.custom_minimum_size = Vector2(110, 146)
		wrap.size = Vector2(110, 146)
		wrap.add_child(button)
		if engine.can_special_summon("player", i):
			var special := Button.new()
			special.text = "特殊召唤"
			special.custom_minimum_size = Vector2(84, 22)
			special.pressed.connect(_on_special_summon.bind(i))
			wrap.add_child(special)
		hand_box.add_child(wrap)
	_layout_hand_fan()
	var lines: Array = []
	for entry in s["log"].slice(maxi(0, s["log"].size() - 10)):
		lines.append(String(entry))
	log_view.text = "\n".join(lines)
	if bool(s["game_over"]):
		message_label.text = "对局结束：%s" % ("你赢了" if s["winner"] == "player" else "你输了")
	elif trial_mode:
		message_label.text = "试炼目标：%s" % String(trial_data.get("task", ""))
	else:
		var zone_parts: Array = []
		if p["field"] != null:
			zone_parts.append("异象 · %s" % String(game_data.card(String(p["field"].get("card_id", ""))).get("name", "")))
		if not Array(p["traps"]).is_empty():
			var trap_names: Array = []
			for trap in p["traps"]:
				trap_names.append(String(game_data.card(String(trap.get("card_id", ""))).get("name", "")))
			zone_parts.append("符阵 · %s" % " / ".join(trap_names))
		message_label.text = "    ".join(zone_parts)
	if choice_layer != null and not choice_layer.visible and not Dictionary(s.get("pending_choice", {})).is_empty():
		_show_choice()

func _layout_hand_fan() -> void:
	if hand_box == null:
		return
	var cards := hand_box.get_children()
	var n := cards.size()
	if n == 0:
		return
	var card_w := 110.0
	var card_h := 146.0
	var step := 114.0
	if n > 1:
		step = minf(114.0, (hand_box.size.x - card_w) / float(n - 1))
	var total := step * float(n - 1) + card_w
	var start_x := (hand_box.size.x - total) * 0.5
	var mid := (float(n) - 1.0) * 0.5
	for i in range(n):
		var wrap := cards[i] as Control
		if wrap == null:
			continue
		var t := 0.0 if mid == 0.0 else (float(i) - mid) / mid
		wrap.size = Vector2(card_w, card_h)
		wrap.pivot_offset = Vector2(card_w * 0.5, card_h)
		wrap.position = Vector2(start_x + step * float(i), 9.0 + absf(t) * 10.0)
		wrap.rotation_degrees = t * 4.2
		wrap.z_index = i + 1

func _clear(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()

func _on_hand_card(index: int) -> void:
	if engine == null:
		return
	var p: Dictionary = engine.state["player"]
	var card_id := String(p["hand"][index]) if index >= 0 and index < p["hand"].size() else ""
	var origin := Vector2.ZERO
	if card_id != "" and index < hand_box.get_child_count():
		var wrap := hand_box.get_child(index) as Control
		if wrap != null:
			origin = wrap.global_position + wrap.size * 0.5
	engine.play_card("player", index)
	_refresh()
	if card_id != "" and origin != Vector2.ZERO and _animations_on():
		_animate_play(card_id, origin)

func _animate_play(card_id: String, from: Vector2) -> void:
	var overlay := CardViewScript.new()
	overlay.setup(card_id, game_data.card(card_id), _card_art(card_id), Vector2(108, 126), true)
	overlay.size = Vector2(108, 126)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 800
	overlay.global_position = from - Vector2(54, 63)
	add_child(overlay)
	var tween := create_tween()
	tween.tween_property(overlay, "global_position", Vector2(586, 260), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(overlay, "modulate:a", 0.0, 0.28)
	tween.tween_callback(overlay.queue_free)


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

func _on_field_activated() -> void:
	if engine == null:
		return
	engine.use_field_activated("player")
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
