class_name BattleScreen
extends Control

signal return_home_requested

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
var surrender_layer: Control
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
var log_panel: Panel
var log_toggle: Button
var enemy_hand_row: HBoxContainer
var enemy_mana_bar: ProgressBar
var player_mana_bar: ProgressBar
var enemy_shields: Array = []
var player_shields: Array = []
var enemy_mana_crystals: Array = []
var player_mana_crystals: Array = []
var enemy_zone_labels: Array = []
var player_zone_labels: Array = []
var enemy_zone_slots: Array = []
var player_zone_slots: Array = []
var enemy_deck_label: Label
var enemy_extra_label: Label
var enemy_grave_label: Label
var player_deck_label: Label
var player_extra_label: Label
var player_grave_label: Label
var turn_label: Label
var end_button: Button
var message_label: Label
var vfx: BattleVfx
const ZONE_ART_PATHS := {
	"deck": "res://assets/ui/battle/zone_deck_3d.svg",
	"extra": "res://assets/ui/battle/zone_realm_3d.svg",
	"grave": "res://assets/ui/battle/zone_grave_3d.svg",
	"hero": "res://assets/ui/battle/zone_hero_frame_3d.svg",
}
var _last_game_over := false
var _seen_burned := 0
var _drag_uid: int = -1
var _drag_start: Vector2 = Vector2.ZERO
var _drag_active: bool = false
var _suppress_own_click: bool = false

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

	if ResourceLoader.exists("res://assets/art/backgrounds/bg_underworld_photo.jpg"):
		var photo := TextureRect.new()
		photo.texture = load("res://assets/art/backgrounds/bg_underworld_photo.jpg")
		photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.modulate = Color(0.75, 0.85, 0.84, 0.55)
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(photo)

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
	brand.add_theme_font_size_override("font_size", _font_size(24))
	brand.add_theme_color_override("font_color", Color("#f1d79a"))
	brand.add_theme_color_override("font_outline_color", Color("#071014"))
	brand.add_theme_constant_override("outline_size", 4)
	add_child(brand)
	var brand_sub := Label.new()
	brand_sub.text = "JIU XIAO LING CE  ·  灵策对局"
	brand_sub.position = Vector2(20, 35)
	brand_sub.size = Vector2(220, 14)
	brand_sub.add_theme_font_size_override("font_size", _font_size(9))
	brand_sub.add_theme_color_override("font_color", Color(0.63, 0.72, 0.65, 0.85))
	add_child(brand_sub)
	var badge := _panel_at(null, Rect2(360, 9, 320, 36), Color(0.07, 0.18, 0.20, 0.92), Color(0.48, 0.66, 0.55, 0.55))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_label = Label.new()
	turn_label.position = Vector2(368, 15)
	turn_label.size = Vector2(304, 24)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_label.add_theme_font_size_override("font_size", _font_size(15))
	turn_label.add_theme_color_override("font_color", Color("#ffe2a1"))
	add_child(turn_label)
	var new_button := _top_bar_button("新开一局", Rect2(1102, 9, 88, 36), Color("#e8c574"))
	new_button.pressed.connect(new_game)
	add_child(new_button)
	var surrender_button := _top_bar_button("投降", Rect2(1196, 9, 70, 36), Color("#ffb0a6"))
	surrender_button.pressed.connect(_show_surrender_confirm)
	add_child(surrender_button)

	# 双侧 2x2 资源区：四个独立块，不共用外框。
	_build_side_blocks()

	# Center: enemy hand backs, support row, enemy board, divider, player board, support row, hand.
	var enemy_hand_frame := _panel_at(null, Rect2(410, 56, 660, 44), Color(0.03, 0.08, 0.09, 0.66), Color(0.22, 0.36, 0.33, 0.46))
	enemy_hand_row = HBoxContainer.new()
	enemy_hand_row.position = Vector2(8, 6)
	enemy_hand_row.size = Vector2(644, 32)
	enemy_hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_hand_row.add_theme_constant_override("separation", 4)
	enemy_hand_frame.add_child(enemy_hand_row)

	enemy_zone_labels = _build_zone_row(Rect2(410, 104, 660, 28), true, enemy_zone_slots)
	var enemy_frame := _panel_at(null, Rect2(410, 136, 660, 132), Color(0.10, 0.055, 0.055, 0.62), Color(0.85, 0.42, 0.32, 0.72))
	enemy_board = HBoxContainer.new()
	enemy_board.position = Vector2(8, 4)
	enemy_board.size = Vector2(644, 124)
	enemy_board.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_board.add_theme_constant_override("separation", 4)
	enemy_frame.add_child(enemy_board)

	var divider := _small_text("—  战 场  —", Vector2(410, 284), Vector2(660, 18), Color(0.63, 0.61, 0.46))
	divider.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var player_label := _small_text("你的场面  ·  点灵兽选中，再点敌方目标攻击", Vector2(410, 306), Vector2(660, 18), Color(0.56, 0.85, 0.64))
	player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var player_frame := _panel_at(null, Rect2(410, 336, 660, 132), Color(0.035, 0.13, 0.10, 0.62), Color(0.34, 0.82, 0.55, 0.72))
	player_board = HBoxContainer.new()
	player_board.position = Vector2(8, 4)
	player_board.size = Vector2(644, 124)
	player_board.alignment = BoxContainer.ALIGNMENT_CENTER
	player_board.add_theme_constant_override("separation", 4)
	player_frame.add_child(player_board)

	player_zone_labels = _build_zone_row(Rect2(410, 472, 660, 28), false, player_zone_slots)

	# 侧堆（卡组/秘境/冥府）与角色已在 _build_side_blocks 中作为独立块创建。

	ability_row = HBoxContainer.new()
	ability_row.position = Vector2(410, 504)
	ability_row.size = Vector2(660, 30)
	ability_row.add_theme_constant_override("separation", 5)
	add_child(ability_row)
	message_label = Label.new()
	message_label.position = Vector2(410, 532)
	message_label.size = Vector2(660, 18)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", _font_size(11))
	message_label.add_theme_color_override("font_color", Color("#ffd28a"))
	add_child(message_label)
	hand_box = Control.new()
	hand_box.position = Vector2(410, 548)
	hand_box.size = Vector2(660, 166)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)

	# Left: permanent duel log (old full log, restored on the left).
	log_panel = _panel_at(null, Rect2(14, 54, 180, 660), Color(0.018, 0.055, 0.062, 0.92), Color(0.30, 0.44, 0.38, 0.58))
	log_panel.z_index = 30
	var log_label := Label.new()
	log_label.text = "灵策记录"
	log_label.position = Vector2(12, 10)
	log_label.size = Vector2(156, 28)
	log_label.add_theme_font_size_override("font_size", _font_size(16))
	log_label.add_theme_color_override("font_color", Color("#f1d79a"))
	log_panel.add_child(log_label)
	var log_sub := Label.new()
	log_sub.text = "DUEL LOG"
	log_sub.position = Vector2(13, 36)
	log_sub.size = Vector2(156, 16)
	log_sub.add_theme_font_size_override("font_size", _font_size(9))
	log_sub.add_theme_color_override("font_color", Color(0.55, 0.65, 0.60))
	log_panel.add_child(log_sub)
	log_view = RichTextLabel.new()
	log_view.position = Vector2(10, 58)
	log_view.size = Vector2(160, 588)
	log_view.scroll_following = true
	log_view.clip_contents = true
	log_view.add_theme_font_size_override("normal_font_size", _font_size(10))
	log_view.add_theme_color_override("default_color", Color(0.78, 0.84, 0.78))
	log_panel.add_child(log_view)

	# 结束回合固定在战场中央右侧。
	end_button = Button.new()
	end_button.text = "结束回合"
	end_button.position = Vector2(950, 278)
	end_button.size = Vector2(120, 40)
	end_button.z_index = 60
	end_button.add_theme_font_size_override("font_size", _font_size(12))
	end_button.add_theme_color_override("font_color", Color(0.06, 0.09, 0.08))
	end_button.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.57))
	end_button.add_theme_stylebox_override("normal", _action_style(Color(0.79, 0.59, 0.24), Color(1.0, 0.89, 0.63)))
	end_button.add_theme_stylebox_override("hover", _action_style(Color(0.88, 0.68, 0.32), Color(1.0, 0.96, 0.85)))
	end_button.add_theme_stylebox_override("pressed", _action_style(Color(0.60, 0.42, 0.16), Color(0.95, 0.87, 0.69)))
	end_button.add_theme_stylebox_override("disabled", _action_style(Color(0.10, 0.15, 0.14, 0.85), Color(0.28, 0.36, 0.32, 0.8)))
	end_button.pressed.connect(_on_end_turn)
	add_child(end_button)

	vfx = BattleVfx.new()
	add_child(vfx)
	_build_mulligan_layer()
	_build_choice_layer()
	_build_detail_layer()
	_build_surrender_layer()
	_capture_base_layout()
	_apply_wide_layout()
	if not get_viewport().size_changed.is_connected(_apply_wide_layout):
		get_viewport().size_changed.connect(_apply_wide_layout)

func _build_side_blocks() -> void:
	# 四个资源块各自独立，按 180° 对称分布到左右两列：
	# 我方左列：秘境（上）/ 冥府（下）；右列：卡组（上）/ 角色（下）。
	# 敌方镜像后：左列上方为其角色/卡组，右列上方为其冥府/秘境。
	var design := Vector2(1280, 720)
	var cell := 180.0
	var pile_h := 100.0
	var hero_h := 188.0
	var left_x := 210.0
	var right_x := design.x - 14.0 - cell
	var mid_y := 368.0
	var low_y := 474.0
	var p_extra := Rect2(left_x, mid_y, cell, pile_h)
	var p_grave := Rect2(left_x, low_y, cell, hero_h)
	var p_deck := Rect2(right_x, mid_y, cell, pile_h)
	var p_hero := Rect2(right_x, low_y, cell, hero_h)
	# 我方四个资源块整体下移贴底，块内相对间距保持 6px。
	var player_drop := 52.0
	var play_extra := Rect2(p_extra.position + Vector2(0, player_drop), p_extra.size)
	var play_grave := Rect2(p_grave.position + Vector2(0, player_drop), p_grave.size)
	var play_deck := Rect2(p_deck.position + Vector2(0, player_drop), p_deck.size)
	var play_hero := Rect2(p_hero.position + Vector2(0, player_drop), p_hero.size)
	player_extra_label = _build_pile_tile(play_extra, "秘境 · 0", Color("#315a6b"), "extra", false)
	player_grave_label = _build_pile_tile(play_grave, "冥府 · 0", Color("#4b4232"), "grave", false)
	player_deck_label = _build_pile_tile(play_deck, "卡组 · 0", Color("#2f5a43"), "deck", false)
	_build_hero_tile(play_hero, "player")
	# 敌方整体取我方布局绕画面中心 180° 旋转。
	var e_hero := _mirror_rect(p_hero, design)
	var e_deck := _mirror_rect(p_deck, design)
	var e_grave := _mirror_rect(p_grave, design)
	var e_extra := _mirror_rect(p_extra, design)
	_build_hero_tile(e_hero, "enemy")
	enemy_deck_label = _build_pile_tile(e_deck, "卡组 · 0", Color("#7a3d2e"), "deck", true)
	enemy_grave_label = _build_pile_tile(e_grave, "冥府 · 0", Color("#4b4232"), "grave", true)
	enemy_extra_label = _build_pile_tile(e_extra, "秘境 · 0", Color("#315a6b"), "extra", true)

func _mirror_rect(rect: Rect2, canvas: Vector2) -> Rect2:
	return Rect2(
		Vector2(canvas.x - rect.position.x - rect.size.x, canvas.y - rect.position.y - rect.size.y),
		rect.size
	)

func _tile_origin(local: Rect2, tile_size: Vector2, flipped: bool) -> Vector2:
	if not flipped:
		return local.position
	return Vector2(tile_size.x - local.position.x - local.size.x, tile_size.y - local.position.y - local.size.y)

func _zone_art(kind: String) -> Texture2D:
	var path := String(ZONE_ART_PATHS.get(kind, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

func _build_pile_tile(rect: Rect2, text: String, tint: Color, kind: String, flipped: bool) -> Label:
	var tile := _panel_at(null, rect, Color(0.035, 0.075, 0.082, 0.74), Color(0.32, 0.46, 0.40, 0.48))
	var tile_size := rect.size
	var tall := tile_size.y > 140.0
	var art_rect := Rect2(Vector2(6, 2), Vector2(tile_size.x - 12.0, 146)) if tall else Rect2(Vector2(8, 0), Vector2(tile_size.x - 16.0, 70))
	var label_rect := Rect2(Vector2(4, 150), Vector2(tile_size.x - 8.0, 32)) if tall else Rect2(Vector2(4, 68), Vector2(tile_size.x - 8.0, 28))
	var art := _zone_art(kind)
	if art != null:
		var art_rect_ctrl := TextureRect.new()
		art_rect_ctrl.position = _tile_origin(art_rect, tile_size, flipped)
		art_rect_ctrl.size = art_rect.size
		art_rect_ctrl.texture = art
		art_rect_ctrl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_rect_ctrl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art_rect_ctrl.flip_h = flipped
		art_rect_ctrl.flip_v = flipped
		art_rect_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art_rect_ctrl)
	var label := Label.new()
	label.text = text
	label.position = _tile_origin(label_rect, tile_size, flipped)
	label.size = label_rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _font_size(9))
	label.add_theme_color_override("font_color", Color("#e3d3a0"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_child(label)
	return label

func _build_hero_tile(rect: Rect2, side: String) -> void:
	var flipped: bool = side == "enemy"
	var tile_size := rect.size
	var tile := _panel_at(null, rect, Color(0.045, 0.09, 0.095, 0.80), Color(0.42, 0.52, 0.42, 0.55))
	var portrait_rect := Rect2(Vector2(4, 4), Vector2(tile_size.x - 8.0, 88))
	var hp_rect := Rect2(Vector2(4, 96), Vector2(tile_size.x - 8.0, 7))
	var mana_rect := Rect2(Vector2(4, 105), Vector2(tile_size.x - 8.0, 5))
	var status_rect := Rect2(Vector2(4, 116), Vector2(tile_size.x - 8.0, 34))
	var shield_rect := Rect2(Vector2((tile_size.x - 150.0) * 0.5, 154), Vector2(150, 14))
	var crystal_rect := Rect2(Vector2((tile_size.x - 164.0) * 0.5, 172), Vector2(164, 9))
	var portrait := TextureRect.new()
	portrait.position = _tile_origin(portrait_rect, tile_size, flipped)
	portrait.size = portrait_rect.size
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(portrait)
	var portrait_frame := Panel.new()
	portrait_frame.position = portrait.position
	portrait_frame.size = portrait_rect.size
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.02, 0.05, 0.06, 0.30)
	frame_style.border_color = Color(0.74, 0.60, 0.34, 0.85)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(5)
	portrait_frame.add_theme_stylebox_override("panel", frame_style)
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(portrait_frame)
	var frame_art := _zone_art("hero")
	if frame_art != null:
		var frame_overlay := TextureRect.new()
		frame_overlay.position = portrait.position
		frame_overlay.size = portrait_rect.size
		frame_overlay.texture = frame_art
		frame_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame_overlay.flip_h = flipped
		frame_overlay.flip_v = flipped
		frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(frame_overlay)
	var hp_bar := ProgressBar.new()
	hp_bar.position = _tile_origin(hp_rect, tile_size, flipped)
	hp_bar.size = hp_rect.size
	hp_bar.max_value = 30
	hp_bar.value = 30
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", _bar_style(Color("#241315") if flipped else Color("#0f241b")))
	hp_bar.add_theme_stylebox_override("fill", _bar_style(Color("#d9534f") if flipped else Color("#4f9a72")))
	tile.add_child(hp_bar)
	var mana_bar := ProgressBar.new()
	mana_bar.position = _tile_origin(mana_rect, tile_size, flipped)
	mana_bar.size = mana_rect.size
	mana_bar.max_value = 10
	mana_bar.value = 0
	mana_bar.show_percentage = false
	mana_bar.add_theme_stylebox_override("background", _bar_style(Color("#1d241d")))
	mana_bar.add_theme_stylebox_override("fill", _bar_style(Color("#c9a957") if flipped else Color("#7fd6ad")))
	tile.add_child(mana_bar)
	var status := Label.new()
	status.position = _tile_origin(status_rect, tile_size, flipped)
	status.size = status_rect.size
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", _font_size(8))
	status.add_theme_color_override("font_color", Color("#f0c8c0") if flipped else Color("#c7f0d3"))
	tile.add_child(status)
	var shields := _make_shield_row(_tile_origin(shield_rect, tile_size, flipped), 5, tile, Vector2(10, 14), 3)
	var crystals := _make_mana_crystals(_tile_origin(crystal_rect, tile_size, flipped), 10, tile, Vector2(6, 9), 2)
	if flipped:
		enemy_portrait = portrait
		enemy_hp_bar = hp_bar
		enemy_mana_bar = mana_bar
		enemy_status = status
		enemy_shields = shields
		enemy_mana_crystals = crystals
	else:
		player_portrait = portrait
		player_hp_bar = hp_bar
		player_mana_bar = mana_bar
		player_status = status
		player_shields = shields
		player_mana_crystals = crystals

func _pile_visual(parent: Control, origin: Vector2, tint: Color, dir: float = 1.0) -> void:
	for i in range(3):
		var card := Panel.new()
		card.position = origin + Vector2(i * 2.0, -i * 2.0) * dir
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
		mark.add_theme_font_size_override("font_size", _font_size(16))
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
	label.add_theme_font_size_override("font_size", _font_size(16))
	label.add_theme_color_override("font_color", Color("#ffe2a1"))
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)

func _make_shield_row(origin: Vector2, count: int, parent: Control, pip_size: Vector2, separation: int) -> Array:
	var row := HBoxContainer.new()
	row.position = origin
	row.size = Vector2(pip_size.x * float(count) + float(separation) * float(count - 1), pip_size.y)
	row.add_theme_constant_override("separation", separation)
	var panels: Array = []
	for i in range(count):
		var panel := Panel.new()
		panel.custom_minimum_size = pip_size
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := Label.new()
		mark.text = "◇"
		mark.add_theme_font_size_override("font_size", _font_size(9))
		mark.add_theme_color_override("font_color", Color("#ffe2a1"))
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(mark)
		row.add_child(panel)
		panels.append(panel)
	parent.add_child(row)
	return panels

func _make_mana_crystals(origin: Vector2, count: int, parent: Control, pip_size: Vector2, separation: int) -> Array:
	var row := HBoxContainer.new()
	row.position = origin
	row.size = Vector2(pip_size.x * float(count) + float(separation) * float(count - 1), pip_size.y)
	row.add_theme_constant_override("separation", separation)
	var panels: Array = []
	for i in range(count):
		var panel := Panel.new()
		panel.custom_minimum_size = pip_size
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(panel)
		panels.append(panel)
	parent.add_child(row)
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

func _build_zone_row(rect: Rect2, reverse: bool = false, slots_out: Array = []) -> Array:
	var row := HBoxContainer.new()
	row.position = rect.position
	row.size = rect.size
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	# labels 按 canonical 顺序存放：0=异象 / 1-3=符阵 / 4=法宝。
	# reverse 只改变视觉排布（对方镜像为 法宝 → 符阵×3 → 异象）。
	var labels: Array = []
	labels.resize(5)
	slots_out.resize(5)
	var slot_width := (rect.size.x - 12.0) / 5.0
	for pos in range(5):
		var idx := (4 - pos) if reverse else pos
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(slot_width, rect.size.y)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.035, 0.085, 0.085, 0.88)
		style.border_color = Color(0.30, 0.42, 0.38, 0.65)
		style.set_border_width_all(1)
		style.set_corner_radius_all(7)
		slot.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = "异象 · —" if idx == 0 else ("符阵 · —" if idx <= 3 else "法宝 · —")
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _font_size(9))
		label.add_theme_color_override("font_color", Color(0.62, 0.68, 0.62))
		label.clip_text = true
		slot.add_child(label)
		row.add_child(slot)
		labels[idx] = label
		slots_out[idx] = slot
	return labels

func _update_zone_labels(labels: Array, side: Dictionary, slots: Array = []) -> void:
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
	# 支援槽统一高亮：异象=青玉、符阵=金、法宝=金亮，空槽低对比。
	if slots.size() < 5:
		return
	var filled := [false, false, false, false, false]
	filled[0] = side.get("field", null) != null
	for i in range(3):
		filled[i + 1] = i < Array(side.get("traps", [])).size()
	filled[4] = side.get("weapon", null) != null
	var tints := [
		Color(0.47, 0.91, 0.82), Color(0.72, 0.60, 0.32), Color(0.72, 0.60, 0.32),
		Color(0.72, 0.60, 0.32), Color(0.91, 0.77, 0.46),
	]
	for i in range(5):
		var slot := slots[i] as Panel
		if slot == null:
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.06, 0.13, 0.13, 0.94) if filled[i] else Color(0.03, 0.075, 0.075, 0.85)
		style.border_color = tints[i] if filled[i] else Color(0.24, 0.34, 0.31, 0.6)
		style.set_border_width_all(2 if filled[i] else 1)
		style.set_corner_radius_all(7)
		slot.add_theme_stylebox_override("panel", style)
		labels[i].add_theme_color_override("font_color", Color(0.90, 0.93, 0.85) if filled[i] else Color(0.50, 0.57, 0.52))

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
	label.add_theme_font_size_override("font_size", _font_size(10))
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
	_seen_burned = 0
	if vfx != null:
		vfx.clear_all()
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
	message_label.text = "起手抽牌：%s（%s） vs %s。" % [
		String(game_data.hero(hero_id).get("name", hero_id)), faction,
		String(game_data.hero(enemy_hero).get("name", enemy_hero)),
	]
	_play_opening_draw()

func _play_opening_draw() -> void:
	# 先把起手牌铺到手上并播放逐张抽牌，动画结束才弹换牌框。
	_refresh()
	if DisplayServer.get_name() == "headless" or not _animations_on() or hand_box == null:
		_show_mulligan()
		return
	var cards := hand_box.get_children()
	for wrap in cards:
		wrap.modulate.a = 0.0
		wrap.scale = Vector2(0.86, 0.86)
		wrap.pivot_offset = wrap.size * 0.5
	var delay := 0.0
	for wrap in cards:
		var target_y: float = (wrap as Control).position.y
		(wrap as Control).position.y = target_y - 30.0
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_property(wrap, "modulate:a", 1.0, 0.16)
		tween.parallel().tween_property(wrap, "scale", Vector2.ONE, 0.16)
		tween.parallel().tween_property(wrap, "position:y", target_y, 0.20)
		AudioManager.sfx("draw", 0.95)
		delay += 0.13
	await get_tree().create_timer(delay + 0.18).timeout
	if not is_inside_tree():
		return
	_show_mulligan()

func _build_surrender_layer() -> void:
	surrender_layer = Control.new()
	surrender_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surrender_layer.z_index = 1400
	surrender_layer.visible = false
	add_child(surrender_layer)

func _clear_modal(layer: Control) -> void:
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()

func _show_surrender_confirm() -> void:
	if surrender_layer == null or (engine != null and bool(engine.state.get("game_over", false))):
		return
	_clear_modal(surrender_layer)
	surrender_layer.visible = true
	var box := _modal_root(surrender_layer, Vector2(520, 300))
	_modal_heading(box, "SURRENDER  ·  投降", "确认投降？", "本局将按失败结算，之后返回主界面。")
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	var cancel := _modal_button("继续对局", false, Vector2(130, 44))
	cancel.pressed.connect(func(): surrender_layer.visible = false)
	actions.add_child(cancel)
	var confirm := _modal_button("确认投降", true, Vector2(150, 44))
	confirm.pressed.connect(_confirm_surrender)
	actions.add_child(confirm)

func _confirm_surrender() -> void:
	if engine == null:
		return
	if not bool(engine.state.get("game_over", false)):
		engine.state["game_over"] = true
		engine.state["winner"] = "enemy"
		engine.state["surrender"] = true
		_last_game_over = false
		_refresh()
	_show_settlement()

func _show_settlement() -> void:
	if surrender_layer == null:
		return
	_clear_modal(surrender_layer)
	surrender_layer.visible = true
	var box := _modal_root(surrender_layer, Vector2(520, 340))
	_modal_heading(box, "RESULT  ·  对局结算", "本局结算", "")
	var info := Label.new()
	var turn_no := 0
	if engine != null:
		turn_no = int(engine.state.get("turn_no", engine.state.get("round", 0)))
	info.text = "结果：投降 · 失败\n回合：%d\n本局已结束，返回主界面后可重新开始。" % turn_no
	info.add_theme_font_size_override("font_size", _font_size(16))
	info.add_theme_color_override("font_color", Color("#e8f3ea"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(info)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(actions)
	var back := _modal_button("返回主界面", true, Vector2(190, 46))
	back.pressed.connect(func():
		surrender_layer.visible = false
		return_home_requested.emit()
	)
	actions.add_child(back)

func _capture_base_layout() -> void:
	for child in get_children():
		if child is Control and not child.has_meta("jx_base_rect"):
			var c := child as Control
			c.set_meta("jx_base_rect", Rect2(c.position, c.size))

func _apply_wide_layout() -> void:
	var vw := get_viewport_rect().size.x
	var dx := maxf(0.0, vw - 1280.0)
	for child in get_children():
		if not (child is Control) or not child.has_meta("jx_base_rect"):
			continue
		var c := child as Control
		var base: Rect2 = c.get_meta("jx_base_rect")
		if c == log_panel:
			c.position.x = 14.0
		elif base.size.x >= 1200.0 and base.position.y < 70.0 and base.size.y <= 80.0:
			c.size.x = 1280.0 + dx
		elif base.size.x >= 1200.0:
			continue
		elif base.position.y < 54.0 and base.position.x >= 690.0:
			c.position.x = base.position.x + dx
		elif base.position.x < 150.0:
			c.position.x = base.position.x
		elif base.position.x > 1100.0:
			c.position.x = base.position.x + dx
		else:
			c.position.x = base.position.x + dx * 0.5

func _font_size(base: int) -> int:
	# 战场文字整体放大；所有显式字号都从这里换算。
	return int(round(float(base) * 1.22))

func _top_bar_button(label_text: String, rect: Rect2, accent: Color) -> Button:
	var button := Button.new()
	button.text = label_text
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", _font_size(11))
	button.add_theme_color_override("font_color", accent)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.57))
	button.add_theme_stylebox_override("normal", _action_style(Color(0.035, 0.075, 0.077, 0.90), Color(accent.r, accent.g, accent.b, 0.55)))
	button.add_theme_stylebox_override("hover", _action_style(Color(0.08, 0.13, 0.11, 0.95), Color(accent.r, accent.g, accent.b, 0.92)))
	button.add_theme_stylebox_override("pressed", _action_style(Color(0.05, 0.10, 0.09, 0.95), Color(accent.r, accent.g, accent.b, 0.92)))
	button.add_theme_stylebox_override("disabled", _action_style(Color(0.08, 0.10, 0.10, 0.85), Color(0.28, 0.32, 0.30, 0.80)))
	return button

func _toggle_log() -> void:
	if log_panel == null:
		return
	log_panel.visible = not log_panel.visible
	if log_toggle != null:
		log_toggle.text = "收起" if log_panel.visible else "战报"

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

# ---------------------------------------------------------------------------
# Unified modal shell: deep-teal translucent scrim, gilt border, clear title
# hierarchy and home-CTA style buttons. Shared by mulligan / choice / detail.
# ---------------------------------------------------------------------------

func _modal_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.031, 0.075, 0.082, 0.97)
	style.border_color = Color(0.72, 0.60, 0.32, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 18
	return style

func _modal_root(layer: Control, panel_size: Vector2) -> VBoxContainer:
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.055, 0.062, 0.80)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.add_theme_stylebox_override("panel", _modal_style())
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	return box

func _modal_heading(box: VBoxContainer, kicker: String, title_text: String, hint_text: String) -> void:
	var kicker_label := Label.new()
	kicker_label.text = kicker
	kicker_label.add_theme_font_size_override("font_size", _font_size(10))
	kicker_label.add_theme_color_override("font_color", Color("#78e7d2"))
	box.add_child(kicker_label)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", _font_size(26))
	title.add_theme_color_override("font_color", Color("#e8c574"))
	box.add_child(title)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 2)
	rule.color = Color(0.72, 0.60, 0.32, 0.55)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	if hint_text != "":
		var hint := Label.new()
		hint.text = hint_text
		hint.add_theme_font_size_override("font_size", _font_size(12))
		hint.add_theme_color_override("font_color", Color("#9fb1ad"))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(hint)

func _modal_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 15 if primary else 12)
	if primary:
		button.add_theme_color_override("font_color", Color(0.06, 0.09, 0.08))
		button.add_theme_stylebox_override("normal", _action_style(Color(0.79, 0.59, 0.24), Color(1.0, 0.89, 0.63)))
		button.add_theme_stylebox_override("hover", _action_style(Color(0.88, 0.68, 0.32), Color(1.0, 0.96, 0.85)))
		button.add_theme_stylebox_override("pressed", _action_style(Color(0.60, 0.42, 0.16), Color(0.95, 0.87, 0.69)))
	else:
		button.add_theme_color_override("font_color", Color("#e8c574"))
		button.add_theme_stylebox_override("normal", _action_style(Color(0.035, 0.075, 0.077, 0.9), Color(0.34, 0.46, 0.40, 0.85)))
		button.add_theme_stylebox_override("hover", _action_style(Color(0.08, 0.13, 0.11, 0.95), Color(0.91, 0.77, 0.45)))
		button.add_theme_stylebox_override("pressed", _action_style(Color(0.05, 0.10, 0.09, 0.95), Color(0.91, 0.77, 0.45)))
	return button

func _show_card_detail(card_id: String) -> void:
	if detail_layer == null or card_id == "":
		return
	for child in detail_layer.get_children():
		child.queue_free()
	detail_layer.visible = true
	var box := _modal_root(detail_layer, Vector2(780, 440))
	var card_data := game_data.card(card_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	var face := CardViewScript.new()
	face.setup(card_id, card_data, _card_art(card_id), Vector2(232, 300), true)
	row.add_child(face)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	_modal_heading(info, "CARD  ·  卡牌详情", String(card_data.get("name", card_id)), "")
	var meta := Label.new()
	meta.text = "%d 费  ·  %s  ·  攻 %d / 命 %d" % [
		int(card_data.get("cost", 0)), String(card_data.get("type", "")),
		int(card_data.get("atk", 0)), int(card_data.get("hp", 0)),
	]
	meta.add_theme_font_size_override("font_size", _font_size(16))
	meta.add_theme_color_override("font_color", Color("#e8c574"))
	info.add_child(meta)
	var text := Label.new()
	text.text = String(card_data.get("text", ""))
	text.add_theme_font_size_override("font_size", _font_size(18))
	text.add_theme_color_override("font_color", Color("#e8f3ea"))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(text)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	var close := _modal_button("关闭  ·  Esc", true, Vector2(170, 44))
	close.pressed.connect(func(): detail_layer.visible = false)
	actions.add_child(close)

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
	var box := _modal_root(choice_layer, Vector2(720, 316))
	_modal_heading(box, "DISCOVER  ·  异象发现", String(pending.get("source", "观星")),
		"从发现的牌中选择一张加入手牌。")
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(cards)
	var entries: Array = Array(pending.get("entries", []))
	for i in range(entries.size()):
		var card_id := String(entries[i])
		var card_data := game_data.card(card_id)
		var card := CardViewScript.new()
		card.setup(card_id, card_data, _card_art(card_id), Vector2(112, 148), true)
		card.pressed.connect(_on_choice_pick.bind(i))
		card.connect("detail_requested", Callable(self, "_show_card_detail"))
		cards.add_child(card)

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
	var box := _modal_root(mulligan_layer, Vector2(780, 368))
	_modal_heading(box, "MULLIGAN  ·  起手调度", "起手换牌",
		"点卡面标记替换，再开始对局；换掉的牌会洗回命簿并抽回同样数量。")
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(cards)
	var p: Dictionary = engine.state["player"]
	for i in range(p["hand"].size()):
		var card_id := String(p["hand"][i])
		var card_data := game_data.card(card_id)
		var card := CardViewScript.new()
		card.setup(card_id, card_data, _card_art(card_id), Vector2(112, 148), true)
		card.pressed.connect(_toggle_mulligan.bind(i, card))
		card.connect("detail_requested", Callable(self, "_show_card_detail"))
		cards.add_child(card)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	mulligan_confirm = _modal_button("开始对局", true, Vector2(190, 46))
	mulligan_confirm.pressed.connect(confirm_mulligan)
	actions.add_child(mulligan_confirm)

func _toggle_mulligan(index: int, card) -> void:
	if mulligan_selected.has(index):
		mulligan_selected.erase(index)
		card.set_selected(false)
	else:
		mulligan_selected.append(index)
		card.set_selected(true)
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

func _guard_ids(board: Array) -> Array:
	var ids: Array = []
	for unit in board:
		if Array(unit.get("keywords", [])).has("guard") or bool(unit.get("guard", false)):
			ids.append(int(unit.get("uid", -1)))
	return ids

func _fill_slots(box: HBoxContainer, board: Array, own: bool) -> void:
	_clear(box)
	var targetable_ids: Array = []
	if not own and selected_unit >= 0:
		var guards := _guard_ids(board)
		for unit in board:
			var uid := int(unit.get("uid", -1))
			if guards.is_empty() or guards.has(uid):
				targetable_ids.append(uid)
	for i in range(5):
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(92, 120)
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.03, 0.06, 0.07, 0.5)
		slot_style.border_color = Color(0.30, 0.55, 0.46, 0.45) if own else Color(0.55, 0.32, 0.30, 0.45)
		slot_style.set_border_width_all(1)
		slot_style.set_corner_radius_all(7)
		slot.add_theme_stylebox_override("panel", slot_style)
		if i < board.size():
			var unit: Dictionary = board[i]
			var card: Button = _unit_card(unit, own, targetable_ids.has(int(unit.get("uid", -1))))
			card.position = Vector2(1, 1)
			card.size = Vector2(88, 116)
			if own:
				card.pressed.connect(_on_own_unit.bind(int(unit["uid"])))
			else:
				card.pressed.connect(_on_enemy_target.bind(int(unit["uid"])))
			card.connect("detail_requested", Callable(self, "_show_card_detail"))
			slot.add_child(card)
		else:
			var empty := Label.new()
			empty.text = ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ"][i]
			empty.add_theme_font_size_override("font_size", _font_size(20))
			empty.add_theme_color_override("font_color", Color(0.24, 0.34, 0.31, 0.75))
			empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			slot.add_child(empty)
		box.add_child(slot)

func _unit_card(unit: Dictionary, own: bool, targetable: bool = false) -> Button:
	var card_id := String(unit.get("card_id", ""))
	var card_data := game_data.card(card_id)
	var keywords: Array = []
	if bool(unit.get("shield", false)):
		keywords.append("shield")
	if String(card_data.get("tribe", "")).contains("龙"):
		keywords.append("dragon")
	var card := CardViewScript.new()
	card.setup(card_id, card_data, _card_art(card_id), Vector2(88, 116), true, keywords)
	card.set_selected(own and selected_unit == int(unit.get("uid", -1)))
	card.set_targetable(not own and targetable)
	card.set_exhausted(bool(unit.get("exhausted", false)))
	return card

func _drain_burn_events(s: Dictionary) -> void:
	var burns: Array = Array(s.get("burned", []))
	for i in range(_seen_burned, burns.size()):
		var entry: Dictionary = burns[i]
		if String(entry.get("side", "")) == "player":
			_play_burn_effect(String(entry.get("card_id", "")))
	_seen_burned = burns.size()

func _play_burn_effect(card_id: String) -> void:
	if not _animations_on() or card_id == "" or player_deck_label == null or hand_box == null:
		return
	var card_data: Dictionary = game_data.card(card_id)
	var face := CardViewScript.new()
	face.setup(card_id, card_data, _card_art(card_id), Vector2(86, 112), true)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.z_index = 2500
	var deck_center: Vector2 = player_deck_label.get_global_rect().get_center()
	var hand_center: Vector2 = hand_box.get_global_rect().get_center()
	face.global_position = deck_center - Vector2(43, 56)
	add_child(face)
	AudioManager.sfx("damage", 0.9)
	var tween := create_tween()
	tween.tween_property(face, "global_position", hand_center - Vector2(43, 56), 0.28)
	tween.parallel().tween_property(face, "modulate", Color(1.0, 0.45, 0.28, 1.0), 0.28)
	tween.tween_property(face, "scale", Vector2(0.2, 0.2), 0.20)
	tween.parallel().tween_property(face, "modulate:a", 0.0, 0.20)
	var burn_label := Label.new()
	burn_label.text = "手牌已满 · 爆牌"
	burn_label.position = hand_center + Vector2(-70, -84)
	burn_label.size = Vector2(140, 28)
	burn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	burn_label.add_theme_font_size_override("font_size", _font_size(16))
	burn_label.add_theme_color_override("font_color", Color("#ff9b7a"))
	burn_label.add_theme_color_override("font_outline_color", Color("#0a0f12"))
	burn_label.add_theme_constant_override("outline_size", 4)
	burn_label.z_index = 2501
	add_child(burn_label)
	var lt := create_tween()
	lt.tween_property(burn_label, "position:y", burn_label.position.y - 26.0, 0.55)
	lt.parallel().tween_property(burn_label, "modulate:a", 0.0, 0.55)
	tween.tween_callback(face.queue_free)
	lt.tween_callback(burn_label.queue_free)
	if vfx != null:
		vfx.play("damage", hand_center, {"text": "爆牌"})

func _animations_on() -> bool:
	return SettingsScreenScript.animations_enabled()

func _show_turn_banner(text: String) -> void:
	# Keep the battlefield clean; the top turn badge already shows the phase.
	message_label.text = text
	AudioManager.sfx("turn_start")
func _spawn_float(text: String, color: Color) -> void:
	if not _animations_on():
		return
	if vfx != null:
		var kind := "heal" if color.g > color.r else "damage"
		vfx.play(kind, Vector2(620, 260), {"text": text, "color": color})
	AudioManager.sfx("damage")
	if vfx != null and vfx.is_inside_tree():
		return
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", _font_size(26))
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

func close_overlay() -> bool:
	if surrender_layer != null and surrender_layer.visible:
		surrender_layer.visible = false
		return true
	if detail_layer != null and detail_layer.visible:
		detail_layer.visible = false
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if engine == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if mulligan_layer != null and mulligan_layer.visible:
		return
	if surrender_layer != null and surrender_layer.visible:
		if event.keycode == KEY_ESCAPE:
			surrender_layer.visible = false
			get_viewport().set_input_as_handled()
		return
	if detail_layer != null and detail_layer.visible:
		if event.keycode == KEY_ESCAPE:
			detail_layer.visible = false
			get_viewport().set_input_as_handled()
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
	_drain_burn_events(s)
	var over := bool(s.get("game_over", false))
	if over and not _last_game_over:
		if String(s.get("winner", "")) == "player":
			AudioManager.sfx("win")
		else:
			AudioManager.defeat()
	_last_game_over = over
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
	_update_zone_labels(enemy_zone_labels, e, enemy_zone_slots)
	_update_zone_labels(player_zone_labels, p, player_zone_slots)
	if enemy_hero_button != null:
		var hero_targetable := selected_unit >= 0 and _guard_ids(e["board"]).is_empty()
		enemy_hero_button.add_theme_stylebox_override("normal", _action_style(
			Color(0.30, 0.10, 0.10, 0.98) if hero_targetable else Color(0.17, 0.06, 0.06, 0.95),
			Color(1.0, 0.62, 0.62) if hero_targetable else Color(0.85, 0.42, 0.42)))
		enemy_hero_button.add_theme_stylebox_override("hover", _action_style(
			Color(0.40, 0.13, 0.13, 0.98), Color(1.0, 0.72, 0.72)))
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
		back.custom_minimum_size = Vector2(36, 32)
		back.add_theme_stylebox_override("panel", _board_style(Color(0.08, 0.22, 0.23, 0.95), Color(0.48, 0.66, 0.55, 0.72)))
		var mark := Label.new()
		mark.text = "灵"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size", _font_size(12))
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
			ability.add_theme_font_size_override("font_size", _font_size(11))
			ability.add_theme_color_override("font_color", Color("#78e7d2"))
			ability.add_theme_stylebox_override("normal", _action_style(Color(0.035, 0.12, 0.10, 0.95), Color(0.47, 0.91, 0.82)))
			ability.add_theme_stylebox_override("hover", _action_style(Color(0.06, 0.18, 0.15, 0.98), Color(0.62, 0.96, 0.88)))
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
			field_button.add_theme_font_size_override("font_size", _font_size(11))
			field_button.add_theme_color_override("font_color", Color("#e8c574"))
			field_button.add_theme_stylebox_override("normal", _action_style(Color(0.10, 0.085, 0.045, 0.95), Color(0.72, 0.60, 0.32)))
			field_button.add_theme_stylebox_override("hover", _action_style(Color(0.18, 0.14, 0.06, 0.98), Color(0.91, 0.77, 0.45)))
			field_button.pressed.connect(_on_field_activated)
			ability_row.add_child(field_button)
	for i in range(p["hand"].size()):
		var card_id := String(p["hand"][i])
		var card_data := game_data.card(card_id)
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		var button := CardViewScript.new()
		button.setup(card_id, card_data, _card_art(card_id), Vector2(110, 146), true)
		button.set_unplayable(s["turn"] != "player" or engine.cost_of("player", card_id) > int(p["mana"]) or bool(s["game_over"]))
		button.pressed.connect(_on_hand_card.bind(i))
		button.connect("detail_requested", Callable(self, "_show_card_detail"))
		wrap.custom_minimum_size = Vector2(110, 146)
		wrap.size = Vector2(110, 146)
		wrap.add_child(button)
		if engine.can_special_summon("player", i):
			var special := Button.new()
			special.text = "特殊召唤"
			special.custom_minimum_size = Vector2(84, 22)
			special.add_theme_font_size_override("font_size", _font_size(10))
			special.add_theme_color_override("font_color", Color("#e8c574"))
			special.add_theme_stylebox_override("normal", _action_style(Color(0.10, 0.085, 0.045, 0.95), Color(0.72, 0.60, 0.32)))
			special.add_theme_stylebox_override("hover", _action_style(Color(0.18, 0.14, 0.06, 0.98), Color(0.91, 0.77, 0.45)))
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

func _input(event: InputEvent) -> void:
	if engine == null or bool(engine.state.get("game_over", false)):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_unit_drag(event.position)
		else:
			_end_unit_drag(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_unit_drag(event.position)
		else:
			_end_unit_drag(event.position)

func _unit_uid_at(box: HBoxContainer, pos: Vector2) -> int:
	if box == null or engine == null:
		return -1
	var board: Array = Array(engine.state["player"]["board"]) if box == player_board else Array(engine.state["enemy"]["board"])
	for i in range(mini(board.size(), box.get_child_count())):
		var slot := box.get_child(i) as Control
		if slot == null or slot.get_child_count() == 0:
			continue
		var card := slot.get_child(0) as Control
		if card is Button and card.get_global_rect().has_point(pos):
			return int(board[i].get("uid", -1))
	return -1

func _begin_unit_drag(pos: Vector2) -> void:
	var uid := _unit_uid_at(player_board, pos)
	if uid < 0:
		return
	_drag_uid = uid
	_drag_start = pos
	_drag_active = true

func _end_unit_drag(pos: Vector2) -> void:
	if not _drag_active:
		return
	var uid := _drag_uid
	var start := _drag_start
	_drag_active = false
	_drag_uid = -1
	if pos.distance_to(start) < 16.0:
		return
	_suppress_own_click = true
	selected_unit = uid
	var target := _unit_uid_at(enemy_board, pos)
	if target < 0:
		if Array(engine.state["enemy"]["board"]).is_empty():
			_on_enemy_target(-1)
		else:
			selected_unit = -1
			message_label.text = "拖到敌方灵兽上再松手。"
			_refresh()
		return
	_on_enemy_target(target)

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
	if vfx != null:
		vfx.play("card_play", Vector2(640, 402), {"from": from})
	AudioManager.sfx("summon")
	var overlay := CardViewScript.new()
	overlay.setup(card_id, game_data.card(card_id), _card_art(card_id), Vector2(108, 126), true)
	overlay.size = Vector2(108, 126)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 800
	overlay.global_position = from - Vector2(54, 63)
	add_child(overlay)
	var tween := create_tween()
	tween.tween_property(overlay, "global_position", Vector2(640, 402), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(overlay, "modulate:a", 0.0, 0.28)
	tween.tween_callback(overlay.queue_free)


func _on_own_unit(uid: int) -> void:
	if _suppress_own_click:
		_suppress_own_click = false
		return
	if engine == null:
		return
	if selected_unit == uid:
		selected_unit = -1
		message_label.text = "已取消选中。"
		_refresh()
		return
	selected_unit = uid
	# 对面空场：点一下己方灵兽，默认直接攻击对方玩家。
	if Array(engine.state["enemy"]["board"]).is_empty():
		_on_enemy_target(-1)
		return
	message_label.text = "已选中灵兽，点敌方灵兽攻击。"
	_refresh()

func _on_enemy_target(uid: int) -> void:
	if engine == null or selected_unit < 0:
		message_label.text = "先点一只己方灵兽。"
		return
	var target: Variant = "hero" if uid < 0 else uid
	var foe_before := int(engine.state["enemy"]["hp"])
	var shield_before := 0
	if uid >= 0:
		for unit in engine.state["enemy"]["board"]:
			if int(unit.get("uid", -1)) == uid:
				shield_before = int(unit.get("shield", 0))
				break
	if vfx != null:
		vfx.play("attack", Vector2(760, 340), {"dir": 1.0})
	AudioManager.sfx("attack")
	var ok := engine.attack("player", selected_unit, target)
	if ok and uid >= 0:
		var shield_after := 0
		for unit in engine.state["enemy"]["board"]:
			if int(unit.get("uid", -1)) == uid:
				shield_after = int(unit.get("shield", 0))
				break
		if shield_after < shield_before and vfx != null:
			vfx.play("shield_break", Vector2(760, 340), {"value": shield_before - shield_after})
	message_label.text = "" if ok else "这个目标当前不能攻击。"
	if ok:
		var lost := foe_before - int(engine.state["enemy"]["hp"])
		if lost > 0: _spawn_float("-%d" % lost, Color("#ff8b7a"))
	selected_unit = -1
	_refresh()

func _on_special_summon(index: int) -> void:
	if engine == null:
		return
	if vfx != null:
		vfx.play("summon", Vector2(640, 430), {})
	AudioManager.sfx("summon")
	engine.special_summon("player", index)
	_refresh()

func _on_activated(uid: int) -> void:
	if engine == null:
		return
	if vfx != null:
		vfx.play("summon", Vector2(640, 430), {})
	AudioManager.sfx("summon")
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
	if vfx != null:
		vfx.play("attack", Vector2(640, 300), {"dir": -1.0})
	AudioManager.sfx("attack")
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
	var player_hp_before := int(engine.state["player"]["hp"])
	engine.ai_take_turn()
	if vfx != null and int(engine.state["player"]["hp"]) < player_hp_before:
		vfx.play("damage", Vector2(1060, 520), {})
	_refresh()
