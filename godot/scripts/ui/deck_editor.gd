class_name DeckEditor
extends Control

signal battle_requested(hero_id: String, faction: String, deck: Array, extra: Array)

## Deck editor for the Godot rule set:
## hero signature cards + one chosen non-neutral faction + neutral cards.
## Layout on the fixed 1280x720 canvas: one header line (hero / faction / search
## / filters), one status line (30/30, 3/10, cost curve, actions) and a body split
## into the card-art grid (5 per row, CardView reuse) and a scrollable deck list.

const CardViewScript := preload("res://scripts/ui/card_view.gd")
const DEFAULT_HERO := "qinglan"
const DEFAULT_FACTION := "玄门"
const FACTION_BADGE := {
	"玄门": "res://assets/ui/badges/badge_men.svg",
	"四海": "res://assets/ui/badges/badge_hai.svg",
	"山精": "res://assets/ui/badges/badge_forest.svg",
	"九幽": "res://assets/ui/badges/badge_ghost.svg",
	"雷部": "res://assets/ui/badges/badge_thunder.svg",
	"中立": "res://assets/ui/badges/badge_neutral.svg",
}
const POOL_COLUMNS := 5
const POOL_CARD_SIZE := Vector2(150, 160)
const DECK_PANEL_WIDTH := 384.0
const LIST_ROW_HEIGHT := 34

var game_data: GameData
var rules: DeckRules

var hero_id: String = DEFAULT_HERO
var faction: String = DEFAULT_FACTION
var deck: Array = []
var extra: Array = []
var search_text: String = ""
var type_filter: String = "all"
var cost_filter: String = "all"
var editing_extra: bool = false
var art_cache: Dictionary = {}
var badge_cache: Dictionary = {}

var hero_option: OptionButton
var faction_option: OptionButton
var faction_badge: TextureRect
var type_option: OptionButton
var cost_option: OptionButton
var search_edit: LineEdit
var pool_box: GridContainer
var pool_count_label: Label
var pool_title: Label
var deck_box: VBoxContainer
var extra_box: VBoxContainer
var deck_section_label: Label
var extra_section_label: Label
var count_label: Label
var extra_count_label: Label
var curve_label: Label
var status_label: Label
var extra_toggle: CheckButton
var battle_button: Button
var detail_layer: Control

func _ready() -> void:
	if game_data == null:
		game_data = GameData.load_default()
	rules = DeckRules.new(game_data)
	_build_ui()
	hero_id = DEFAULT_HERO
	faction = game_data.hero(DEFAULT_HERO).get("faction", DEFAULT_FACTION)
	_sync_options()
	_load_saved_or_preset()

# ---------------------------------------------------------------------------
# Shell
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.043, 0.063, 0.082)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	root.add_child(_build_header())
	root.add_child(_build_status_bar())
	root.add_child(_build_body())

	_build_detail_layer()

func _build_header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 44)
	row.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = "卡组编成"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	title.custom_minimum_size = Vector2(104, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)

	row.add_child(_small_label("角色"))
	hero_option = OptionButton.new()
	hero_option.custom_minimum_size = Vector2(176, 40)
	for h in game_data.heroes:
		hero_option.add_item(String(h.get("name", h.get("id", ""))))
	hero_option.item_selected.connect(_on_hero_selected)
	row.add_child(hero_option)

	row.add_child(_small_label("门派"))
	faction_option = OptionButton.new()
	faction_option.custom_minimum_size = Vector2(120, 40)
	faction_option.add_theme_constant_override("icon_max_width", 18)
	for f in rules.available_factions():
		var faction_key := String(f)
		var faction_name := game_data.faction_name(faction_key)
		var faction_tex := _badge_texture(faction_key)
		if faction_tex != null:
			faction_option.add_icon_item(faction_tex, faction_name)
		else:
			faction_option.add_item(faction_name)
	faction_option.item_selected.connect(_on_faction_selected)
	row.add_child(faction_option)

	faction_badge = _badge_rect(String(faction), 26.0)
	if faction_badge != null:
		faction_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		faction_badge.tooltip_text = "当前门派徽记"
		row.add_child(faction_badge)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "搜索卡名或效果"
	search_edit.custom_minimum_size = Vector2(200, 40)
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.text_changed.connect(func(text: String): search_text = text; _refresh_pool())
	row.add_child(search_edit)

	type_option = OptionButton.new()
	type_option.custom_minimum_size = Vector2(112, 40)
	for item in [["all", "全部类型"], ["monster", "灵兽"], ["spell", "术法"], ["trap", "符阵"], ["field", "异象"], ["artifact", "法宝"]]:
		type_option.add_item(item[1])
		type_option.set_item_metadata(type_option.item_count - 1, item[0])
	type_option.item_selected.connect(func(_index: int):
		type_filter = String(type_option.get_item_metadata(type_option.selected))
		_refresh_pool()
	)
	row.add_child(type_option)

	cost_option = OptionButton.new()
	cost_option.custom_minimum_size = Vector2(104, 40)
	for item in [["all", "全部费用"], ["0", "0 费"], ["1", "1 费"], ["2", "2 费"], ["3", "3 费"], ["4", "4 费"], ["5", "5 费"], ["6", "6 费"], ["7", "7 费"], ["8", "8费以上"]]:
		cost_option.add_item(item[1])
		cost_option.set_item_metadata(cost_option.item_count - 1, item[0])
	cost_option.item_selected.connect(func(_index: int):
		cost_filter = String(cost_option.get_item_metadata(cost_option.selected))
		_refresh_pool()
	)
	row.add_child(cost_option)
	return row

func _build_status_bar() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 42)
	row.add_theme_constant_override("separation", 10)

	count_label = Label.new()
	count_label.custom_minimum_size = Vector2(190, 0)
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_color", Color(0.94, 0.84, 0.62))
	count_label.add_theme_stylebox_override("normal", _count_chip_style(Color(0.06, 0.12, 0.11, 0.92), Color(0.79, 0.59, 0.24)))
	row.add_child(count_label)

	extra_count_label = Label.new()
	extra_count_label.custom_minimum_size = Vector2(146, 0)
	extra_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	extra_count_label.add_theme_font_size_override("font_size", 15)
	extra_count_label.add_theme_color_override("font_color", Color(0.79, 0.65, 1.0))
	extra_count_label.add_theme_stylebox_override("normal", _count_chip_style(Color(0.09, 0.07, 0.14, 0.92), Color(0.62, 0.51, 0.90)))
	row.add_child(extra_count_label)

	curve_label = Label.new()
	curve_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curve_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	curve_label.add_theme_font_size_override("font_size", 12)
	curve_label.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	curve_label.clip_text = true
	row.add_child(curve_label)

	var preset_button := Button.new()
	preset_button.text = "载入预组"
	preset_button.custom_minimum_size = Vector2(104, 40)
	preset_button.pressed.connect(_load_preset)
	row.add_child(preset_button)
	var clear_button := Button.new()
	clear_button.text = "清空"
	clear_button.custom_minimum_size = Vector2(68, 40)
	clear_button.pressed.connect(_clear_deck)
	row.add_child(clear_button)
	var save_button := Button.new()
	save_button.text = "保存"
	save_button.custom_minimum_size = Vector2(68, 40)
	save_button.pressed.connect(_save_deck)
	row.add_child(save_button)
	battle_button = Button.new()
	battle_button.text = "用这套开战"
	battle_button.custom_minimum_size = Vector2(132, 40)
	battle_button.add_theme_stylebox_override("normal", _cta_style(Color(0.79, 0.59, 0.24), Color(1.0, 0.89, 0.63)))
	battle_button.add_theme_stylebox_override("hover", _cta_style(Color(0.88, 0.68, 0.32), Color(1.0, 0.96, 0.85)))
	battle_button.add_theme_stylebox_override("pressed", _cta_style(Color(0.60, 0.42, 0.16), Color(0.95, 0.87, 0.69)))
	battle_button.pressed.connect(_on_start_battle)
	row.add_child(battle_button)
	return row

func _build_body() -> HBoxContainer:
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)

	var pool_head := HBoxContainer.new()
	pool_head.custom_minimum_size = Vector2(0, 28)
	pool_head.add_theme_constant_override("separation", 8)
	left.add_child(pool_head)
	pool_title = Label.new()
	pool_title.text = "可选卡牌"
	pool_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pool_title.add_theme_font_size_override("font_size", 14)
	pool_title.add_theme_color_override("font_color", Color(0.79, 0.84, 0.82))
	pool_head.add_child(pool_title)
	pool_count_label = Label.new()
	pool_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pool_count_label.add_theme_font_size_override("font_size", 12)
	pool_count_label.add_theme_color_override("font_color", Color(0.44, 0.52, 0.49))
	pool_head.add_child(pool_count_label)
	extra_toggle = CheckButton.new()
	extra_toggle.text = "额外卡区"
	extra_toggle.custom_minimum_size = Vector2(0, 28)
	extra_toggle.add_theme_font_size_override("font_size", 12)
	extra_toggle.tooltip_text = "查看秘境 / 英灵额外卡池"
	extra_toggle.toggled.connect(func(on: bool): editing_extra = on; _refresh_pool())
	pool_head.add_child(extra_toggle)

	var pool_scroll := ScrollContainer.new()
	pool_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(pool_scroll)
	pool_box = GridContainer.new()
	pool_box.columns = POOL_COLUMNS
	pool_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_box.add_theme_constant_override("h_separation", 8)
	pool_box.add_theme_constant_override("v_separation", 6)
	pool_scroll.add_child(pool_box)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(DECK_PANEL_WIDTH, 0)
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)

	var deck_head := HBoxContainer.new()
	deck_head.custom_minimum_size = Vector2(0, 24)
	deck_head.add_theme_constant_override("separation", 8)
	right.add_child(deck_head)
	var deck_title := Label.new()
	deck_title.text = "当前卡组"
	deck_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deck_title.add_theme_font_size_override("font_size", 14)
	deck_title.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	deck_head.add_child(deck_title)
	var deck_hint := Label.new()
	deck_hint.text = "点 × 移除"
	deck_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	deck_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deck_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_hint.add_theme_font_size_override("font_size", 11)
	deck_hint.add_theme_color_override("font_color", Color(0.44, 0.52, 0.49))
	deck_head.add_child(deck_hint)

	var deck_scroll := ScrollContainer.new()
	deck_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	right.add_child(deck_scroll)
	var deck_wrap := VBoxContainer.new()
	deck_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_wrap.add_theme_constant_override("separation", 3)
	deck_scroll.add_child(deck_wrap)

	deck_section_label = _section_label("主卡组")
	deck_wrap.add_child(deck_section_label)
	deck_box = VBoxContainer.new()
	deck_box.add_theme_constant_override("separation", 2)
	deck_wrap.add_child(deck_box)
	extra_section_label = _section_label("额外卡区")
	deck_wrap.add_child(extra_section_label)
	extra_box = VBoxContainer.new()
	extra_box.add_theme_constant_override("separation", 2)
	deck_wrap.add_child(extra_box)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0, 48)
	status_label.add_theme_font_size_override("font_size", 12)
	right.add_child(status_label)
	return body

func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(0, 18)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.79, 0.59, 0.24))
	return label

func _small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(40, 40)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	return label

func _cta_style(fill: Color, border: Color) -> StyleBoxFlat:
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

func _count_chip_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

# ---------------------------------------------------------------------------
# Options / persistence (unchanged behaviour)
# ---------------------------------------------------------------------------

func _sync_options() -> void:
	var hero_index := 0
	for i in game_data.heroes.size():
		if String(game_data.heroes[i].get("id", "")) == hero_id:
			hero_index = i
			break
	hero_option.set_block_signals(true)
	hero_option.select(hero_index)
	hero_option.set_block_signals(false)

	var faction_index := 0
	var factions := rules.available_factions()
	for i in factions.size():
		if String(factions[i]) == faction:
			faction_index = i
			break
	faction_option.set_block_signals(true)
	faction_option.select(faction_index)
	faction_option.set_block_signals(false)
	if factions.size() > 0:
		faction = String(factions[faction_index])
	if faction_badge != null:
		faction_badge.texture = _badge_texture(faction)

func _on_hero_selected(index: int) -> void:
	hero_id = String(game_data.heroes[index].get("id", DEFAULT_HERO))
	var hero_data := game_data.hero(hero_id)
	var preferred := String(hero_data.get("faction", DEFAULT_FACTION))
	if rules.available_factions().has(preferred):
		faction = preferred
		_sync_options()
	_load_saved_or_preset()

func _on_faction_selected(index: int) -> void:
	var factions := rules.available_factions()
	if index < 0 or index >= factions.size():
		return
	faction = String(factions[index])
	_load_saved_or_preset()

func _load_saved_or_preset() -> void:
	var saved := _saved_path()
	if FileAccess.file_exists(saved):
		var file := FileAccess.open(saved, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				deck = parsed.get("deck", [])
				extra = parsed.get("extra", [])
				if parsed.has("hero"):
					hero_id = String(parsed["hero"])
				if parsed.has("faction"):
					faction = String(parsed["faction"])
				_sync_options()
				_refresh()
				return
	_load_preset()

func _load_preset() -> void:
	var preset_data := rules.preset_for(hero_id, faction)
	if preset_data.is_empty():
		deck = []
		extra = []
		_refresh()
		_set_status("没有找到该角色/门派的预组，请从卡池手动编成。", Color(1.0, 0.82, 0.54))
		return
	deck = Array(preset_data.get("deck", [])).duplicate()
	extra = Array(preset_data.get("extra", [])).duplicate()
	_refresh()
	_set_status("已载入预组「%s」。" % String(preset_data.get("name", "")), Color(0.62, 0.91, 0.78))

func _clear_deck() -> void:
	deck.clear()
	extra.clear()
	_refresh()

func _save_deck() -> void:
	var result := rules.validate(deck, extra, hero_id, faction)
	if not result["ok"]:
		_set_status("保存失败：%s" % String(result["errors"][0]), Color(1.0, 0.61, 0.61))
		return
	var dir := DirAccess.open("user://")
	if dir != null and not dir.dir_exists("decks"):
		dir.make_dir("decks")
	var file := FileAccess.open(_saved_path(), FileAccess.WRITE)
	if file == null:
		_set_status("保存失败：无法写入 user://decks。", Color(1.0, 0.61, 0.61))
		return
	file.store_string(JSON.stringify({
		"hero": hero_id,
		"faction": faction,
		"deck": deck,
		"extra": extra,
		"updatedAt": Time.get_unix_time_from_system(),
	}, "\t"))
	_set_status("已保存到 %s。" % _saved_path(), Color(0.62, 0.91, 0.78))

func _saved_path() -> String:
	return "user://decks/%s_%s.json" % [hero_id, game_data.faction_code(faction)]

# ---------------------------------------------------------------------------
# Refresh
# ---------------------------------------------------------------------------

func _refresh() -> void:
	if faction_badge != null:
		faction_badge.texture = _badge_texture(faction)
		faction_badge.tooltip_text = "%s门派徽记" % faction
	_refresh_count()
	_refresh_curve()
	_refresh_pool()
	_refresh_deck()
	var result := rules.validate(deck, extra, hero_id, faction)
	if battle_button != null:
		battle_button.disabled = not bool(result["ok"])
	if result["ok"]:
		_set_status("规则通过：%s + 中立 + %s本命牌。" % [faction, game_data.hero(hero_id).get("name", hero_id)], Color(0.56, 0.89, 0.66))
	elif not result["errors"].is_empty():
		_set_status(" · ".join(result["errors"].slice(0, 3)), Color(1.0, 0.61, 0.61))
	elif not result["warnings"].is_empty():
		_set_status(" · ".join(result["warnings"]), Color(1.0, 0.82, 0.54))

func _refresh_count() -> void:
	if count_label == null:
		return
	count_label.text = "主卡组 %d / 30" % deck.size()
	extra_count_label.text = "额外 %d / 10" % extra.size()
	count_label.add_theme_color_override(
		"font_color", Color(0.56, 0.89, 0.66) if deck.size() == 30 else Color(0.94, 0.84, 0.62)
	)
	extra_count_label.add_theme_color_override(
		"font_color", Color(0.79, 0.65, 1.0) if extra.size() <= 10 else Color(1.0, 0.61, 0.61)
	)
	if deck_section_label != null:
		deck_section_label.text = "主卡组 · %d 张" % deck.size()
		extra_section_label.text = "额外卡区 · %d 张" % extra.size()

func _refresh_curve() -> void:
	if curve_label == null:
		return
	var buckets: Array = []
	for i in range(9):
		buckets.append(0)
	var weighted := 0
	for card_id in deck:
		var cost := int(game_data.card(String(card_id)).get("cost", 0))
		buckets[mini(8, cost)] += 1
		weighted += cost
	var pieces: Array = []
	for i in range(9):
		if int(buckets[i]) > 0:
			pieces.append("%d费:%d" % [i, int(buckets[i])])
	var avg := 0.0 if deck.is_empty() else float(weighted) / float(deck.size())
	curve_label.text = "费用曲线  " + ("  ".join(pieces) if not pieces.is_empty() else "—") + "   ·   平均 %.1f 费" % avg
	curve_label.tooltip_text = curve_label.text

func _refresh_pool() -> void:
	if pool_box == null:
		return
	for child in pool_box.get_children():
		child.queue_free()
	var pool := rules.available_pool(hero_id, faction, editing_extra)
	var query := search_text.strip_edges().to_lower()
	var shown := 0
	pool_title.text = "额外卡牌 · 秘境 / 英灵" if editing_extra else "可选卡牌  ·  %s + 中立 + 本命牌" % faction
	for card_data in pool:
		if type_filter != "all" and String(card_data.get("type", "")) != type_filter:
			continue
		var cost := int(card_data.get("cost", 0))
		if not _cost_matches(cost):
			continue
		if query != "" and not String(card_data.get("name", "")).to_lower().contains(query) and not String(card_data.get("text", "")).to_lower().contains(query):
			continue
		var card_id := String(card_data.get("id", ""))
		var count := _count_in_deck(card_id)
		var limit := rules.max_copies(card_data, hero_id)
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		wrap.custom_minimum_size = Vector2(POOL_CARD_SIZE.x, POOL_CARD_SIZE.y + 20)
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card := CardViewScript.new()
		card.setup(card_id, card_data, _art_texture(card_id), POOL_CARD_SIZE, true)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.tooltip_text = "%d费 · %s\n%s\n\n左键加入卡组，点「详」看大图。" % [
			cost, _type_label(String(card_data.get("type", ""))), String(card_data.get("text", "")),
		]
		card.pressed.connect(_on_add_card.bind(card_id))
		card.connect("detail_requested", Callable(self, "_show_detail"))
		card.disabled = count >= limit
		if card.disabled:
			card.modulate = Color(0.55, 0.58, 0.62, 0.72)
		wrap.add_child(card)
		var meta := Label.new()
		meta.text = "%s  ·  %d/%d" % [_card_tag(card_data), count, limit]
		meta.custom_minimum_size = Vector2(0, 16)
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		meta.add_theme_font_size_override("font_size", 11)
		meta.add_theme_color_override("font_color", Color(0.62, 0.69, 0.67) if count < limit else Color(1.0, 0.61, 0.61))
		wrap.add_child(meta)
		pool_box.add_child(wrap)
		shown += 1
	pool_count_label.text = "·  %d 张" % shown

func _cost_matches(cost: int) -> bool:
	if cost_filter == "all":
		return true
	if cost_filter == "8":
		return cost >= 8
	return cost == int(cost_filter)

func _refresh_deck() -> void:
	if deck_box == null:
		return
	for child in deck_box.get_children():
		child.queue_free()
	for child in extra_box.get_children():
		child.queue_free()
	var grouped := _group_counts(deck)
	var keys := grouped.keys()
	keys.sort_custom(_compare_cards)
	for card_id in keys:
		deck_box.add_child(_deck_row(String(card_id), int(grouped[card_id]), false))
	if deck.is_empty():
		deck_box.add_child(_list_hint("卡池里点卡牌加入主卡组"))
	var extra_grouped := _group_counts(extra)
	var extra_keys := extra_grouped.keys()
	extra_keys.sort_custom(_compare_cards)
	for card_id in extra_keys:
		extra_box.add_child(_deck_row(String(card_id), int(extra_grouped[card_id]), true))
	if extra.is_empty():
		extra_box.add_child(_list_hint("额外卡区还没有卡牌"))

func _list_hint(text: String) -> Label:
	var hint := Label.new()
	hint.text = text
	hint.custom_minimum_size = Vector2(0, 26)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.40, 0.47, 0.45))
	return hint

func _compare_cards(a: String, b: String) -> bool:
	var card_a := game_data.card(a)
	var card_b := game_data.card(b)
	var cost_a := int(card_a.get("cost", 0))
	var cost_b := int(card_b.get("cost", 0))
	if cost_a != cost_b:
		return cost_a < cost_b
	return String(card_a.get("name", a)) < String(card_b.get("name", b))

func _deck_row(card_id: String, count: int, is_extra: bool) -> HBoxContainer:
	var card_data := game_data.card(card_id)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, LIST_ROW_HEIGHT)
	row.add_theme_constant_override("separation", 6)

	var cost_chip := Label.new()
	cost_chip.text = str(int(card_data.get("cost", 0)))
	cost_chip.custom_minimum_size = Vector2(24, 24)
	cost_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_chip.add_theme_font_size_override("font_size", 12)
	cost_chip.add_theme_color_override("font_color", Color(1.0, 0.89, 0.63))
	var chip_style := StyleBoxFlat.new()
	chip_style.bg_color = Color(0.07, 0.10, 0.10, 0.96)
	chip_style.border_color = Color(0.72, 0.55, 0.24)
	chip_style.set_border_width_all(1)
	chip_style.set_corner_radius_all(4)
	chip_style.content_margin_left = 2
	chip_style.content_margin_right = 2
	cost_chip.add_theme_stylebox_override("normal", chip_style)
	row.add_child(cost_chip)

	var card_faction := String(card_data.get("faction", ""))
	var emblem := _badge_rect(card_faction if card_faction != "" else "中立", 16.0)
	if emblem != null:
		emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		emblem.tooltip_text = card_faction if card_faction != "" else "中立"
		row.add_child(emblem)

	var name_label := Label.new()
	name_label.text = String(card_data.get("name", card_id))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.90))
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)

	var tag := Label.new()
	tag.text = _card_tag(card_data)
	tag.custom_minimum_size = Vector2(44, 0)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", Color(0.56, 0.64, 0.61))
	row.add_child(tag)

	var amount := Label.new()
	amount.text = "×%d" % count
	amount.custom_minimum_size = Vector2(32, 0)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount.add_theme_font_size_override("font_size", 13)
	amount.add_theme_color_override("font_color", Color(0.94, 0.84, 0.62))
	row.add_child(amount)

	var remove := Button.new()
	remove.text = "×"
	remove.custom_minimum_size = Vector2(30, 28)
	remove.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	remove.add_theme_font_size_override("font_size", 12)
	remove.tooltip_text = "从卡组移除一张"
	remove.pressed.connect(_on_remove_card.bind(card_id, is_extra))
	row.add_child(remove)
	return row

# ---------------------------------------------------------------------------
# Card detail overlay (unchanged)
# ---------------------------------------------------------------------------

func _build_detail_layer() -> void:
	detail_layer = Control.new()
	detail_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_layer.z_index = 1200
	detail_layer.visible = false
	add_child(detail_layer)

func _show_detail(card_id: String) -> void:
	if detail_layer == null or card_id == "":
		return
	for child in detail_layer.get_children():
		child.queue_free()
	detail_layer.visible = true
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.03, 0.04, 0.95)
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
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 430)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)
	var art := _art_texture(card_id)
	if art != null:
		var image := TextureRect.new()
		image.texture = art
		image.custom_minimum_size = Vector2(240, 360)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(image)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)
	var data := game_data.card(card_id)
	var title := Label.new()
	title.text = "%s  ·  %s" % [String(data.get("name", card_id)), _card_tag(data)]
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69))
	info.add_child(title)
	var meta := Label.new()
	meta.text = "%d费  ·  %s  ·  %s" % [
		int(data.get("cost", 0)), _type_label(String(data.get("type", ""))),
		String(data.get("faction", "中立")),
	]
	meta.add_theme_font_size_override("font_size", 16)
	meta.add_theme_color_override("font_color", Color(0.62, 0.69, 0.67))
	info.add_child(meta)
	var text := Label.new()
	text.text = String(data.get("text", ""))
	text.add_theme_font_size_override("font_size", 19)
	text.add_theme_color_override("font_color", Color(0.91, 0.95, 0.92))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(430, 210)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(text)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(110, 42)
	close.pressed.connect(func(): detail_layer.visible = false)
	info.add_child(close)

func close_overlay() -> bool:
	if detail_layer != null and detail_layer.visible:
		detail_layer.visible = false
		return true
	return false

# ---------------------------------------------------------------------------
# Deck mutations (unchanged behaviour)
# ---------------------------------------------------------------------------

func _on_add_card(card_id: String) -> void:
	var card_data := game_data.card(card_id)
	if card_data.is_empty():
		return
	var target := extra if bool(card_data.get("extra", false)) else deck
	var limit := 10 if bool(card_data.get("extra", false)) else 30
	if target.size() >= limit:
		_set_status("卡组已满。" if limit == 30 else "额外卡区已满。", Color(1.0, 0.82, 0.54))
		return
	if _count_in_list(target, card_id) >= rules.max_copies(card_data, hero_id):
		_set_status("「%s」已达到同名上限。" % String(card_data.get("name", card_id)), Color(1.0, 0.82, 0.54))
		return
	target.append(card_id)
	_refresh()

func _on_remove_card(card_id: String, is_extra: bool) -> void:
	var target := extra if is_extra else deck
	var index := target.find(card_id)
	if index >= 0:
		target.remove_at(index)
	_refresh()

func _count_in_deck(card_id: String) -> int:
	return _count_in_list(deck, card_id) + _count_in_list(extra, card_id)

func _count_in_list(list: Array, card_id: String) -> int:
	var n := 0
	for value in list:
		if String(value) == card_id:
			n += 1
	return n

func _group_counts(list: Array) -> Dictionary:
	var out: Dictionary = {}
	for value in list:
		var card_id := String(value)
		out[card_id] = int(out.get(card_id, 0)) + 1
	return out

func _card_tag(card_data: Dictionary) -> String:
	if bool(card_data.get("extra", false)):
		return "额外"
	if String(card_data.get("signatureOwner", "")) != "":
		return "本命"
	var faction := String(card_data.get("faction", "中立"))
	return faction if faction != "" else "中立"

func _type_label(type_id: String) -> String:
	match type_id:
		"monster": return "灵兽"
		"spell": return "术法"
		"trap": return "符阵"
		"field": return "异象"
		"artifact": return "法宝"
		_: return type_id

func _set_status(text: String, color: Color) -> void:
	if status_label == null:
		return
	status_label.text = text
	status_label.add_theme_color_override("font_color", color)

func _art_texture(card_id: String) -> Texture2D:
	if art_cache.has(card_id):
		return art_cache[card_id]
	var path := String(game_data.art.get(card_id, ""))
	if path == "" or not ResourceLoader.exists(path):
		art_cache[card_id] = null
		return null
	var tex := load(path) as Texture2D
	art_cache[card_id] = tex
	return tex

func _on_start_battle() -> void:
	var result := rules.validate(deck, extra, hero_id, faction)
	if not bool(result["ok"]):
		_set_status("卡组不合法，先修正：%s" % String(result["errors"][0]), Color(1.0, 0.61, 0.61))
		return
	battle_requested.emit(hero_id, faction, deck.duplicate(), extra.duplicate())

func get_deck() -> Array:
	return deck.duplicate()

func get_extra() -> Array:
	return extra.duplicate()

func validate_current() -> Dictionary:
	return rules.validate(deck, extra, hero_id, faction)

# ---------------------------------------------------------------------------
# Faction art (assets/ui/badges/*.svg, transparent vector icons)
# ---------------------------------------------------------------------------

func _badge_texture(faction_name: String) -> Texture2D:
	var path := String(FACTION_BADGE.get(faction_name, FACTION_BADGE["中立"]))
	if badge_cache.has(path):
		return badge_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	badge_cache[path] = tex
	return tex

func _badge_rect(faction_name: String, size: float) -> TextureRect:
	var tex := _badge_texture(faction_name)
	if tex == null:
		return null
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
