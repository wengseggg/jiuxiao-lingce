class_name DeckEditor
extends Control

signal battle_requested(hero_id: String, faction: String, deck: Array, extra: Array)

## Prototype deck editor for the new rule:
## hero signature cards + one chosen non-neutral faction + neutral cards.
## Mobile/web first: big touch targets, one column pool, one column deck.

const DEFAULT_HERO := "qinglan"
const DEFAULT_FACTION := "玄门"

var game_data: GameData
var rules: DeckRules

var hero_id: String = DEFAULT_HERO
var faction: String = DEFAULT_FACTION
var deck: Array = []
var extra: Array = []
var search_text: String = ""
var type_filter: String = "all"
var editing_extra: bool = false
var art_cache: Dictionary = {}

var hero_option: OptionButton
var faction_option: OptionButton
var type_option: OptionButton
var search_edit: LineEdit
var pool_box: VBoxContainer
var deck_box: VBoxContainer
var extra_box: VBoxContainer
var count_label: Label
var status_label: Label
var pool_title: Label
var extra_toggle: CheckButton
var battle_button: Button

func _ready() -> void:
	if game_data == null:
		game_data = GameData.load_default()
	rules = DeckRules.new(game_data)
	_build_ui()
	hero_id = DEFAULT_HERO
	faction = game_data.hero(DEFAULT_HERO).get("faction", DEFAULT_FACTION)
	_sync_options()
	_load_saved_or_preset()
	_refresh()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("#0b1018")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	root.add_child(title_row)
	var title_pad := Control.new()
	title_pad.custom_minimum_size = Vector2(42, 0)
	title_row.add_child(title_pad)
	var title := Label.new()
	title.text = "九霄灵策  ·  卡组编成"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	title_row.add_child(title)
	var rule := Label.new()
	rule.text = "本命牌 + 任选单门派 + 中立牌  ·  主卡组 30  ·  同名上限按卡牌"
	rule.add_theme_color_override("font_color", Color("#9fb1ad"))
	rule.add_theme_font_size_override("font_size", 15)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(rule)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)
	top.add_child(_small_label("角色"))
	hero_option = OptionButton.new()
	hero_option.custom_minimum_size = Vector2(180, 44)
	for h in game_data.heroes:
		hero_option.add_item(String(h.get("name", h.get("id", ""))))
	hero_option.item_selected.connect(_on_hero_selected)
	top.add_child(hero_option)

	top.add_child(_small_label("门派"))
	faction_option = OptionButton.new()
	faction_option.custom_minimum_size = Vector2(130, 44)
	for f in rules.available_factions():
		faction_option.add_item(String(f))
	faction_option.item_selected.connect(_on_faction_selected)
	top.add_child(faction_option)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var preset_button := Button.new()
	preset_button.text = "载入预组"
	preset_button.custom_minimum_size = Vector2(120, 44)
	preset_button.pressed.connect(_load_preset)
	top.add_child(preset_button)
	var clear_button := Button.new()
	clear_button.text = "清空"
	clear_button.custom_minimum_size = Vector2(80, 44)
	clear_button.pressed.connect(_clear_deck)
	top.add_child(clear_button)
	var save_button := Button.new()
	save_button.text = "保存"
	save_button.custom_minimum_size = Vector2(80, 44)
	save_button.pressed.connect(_save_deck)
	top.add_child(save_button)
	battle_button = Button.new()
	battle_button.text = "用这套开战"
	battle_button.custom_minimum_size = Vector2(132, 44)
	battle_button.pressed.connect(_on_start_battle)
	top.add_child(battle_button)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	left.add_child(filters)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "搜索卡名或效果"
	search_edit.custom_minimum_size = Vector2(260, 44)
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.text_changed.connect(func(text: String): search_text = text; _refresh_pool())
	filters.add_child(search_edit)
	type_option = OptionButton.new()
	type_option.custom_minimum_size = Vector2(130, 44)
	for item in [["all", "全部类型"], ["monster", "灵兽"], ["spell", "术法"], ["trap", "符阵"], ["field", "异象"], ["artifact", "法宝"]]:
		type_option.add_item(item[1])
		type_option.set_item_metadata(type_option.item_count - 1, item[0])
	type_option.item_selected.connect(func(_index: int):
		type_filter = String(type_option.get_item_metadata(type_option.selected))
		_refresh_pool()
	)
	filters.add_child(type_option)
	extra_toggle = CheckButton.new()
	extra_toggle.text = "额外卡区"
	extra_toggle.custom_minimum_size = Vector2(130, 44)
	extra_toggle.toggled.connect(func(on: bool): editing_extra = on; _refresh_pool())
	filters.add_child(extra_toggle)

	pool_title = Label.new()
	pool_title.text = "可选卡牌"
	pool_title.add_theme_color_override("font_color", Color("#c9d7d2"))
	left.add_child(pool_title)

	var pool_scroll := ScrollContainer.new()
	pool_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(pool_scroll)
	pool_box = VBoxContainer.new()
	pool_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_box.add_theme_constant_override("separation", 5)
	pool_scroll.add_child(pool_box)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(440, 0)
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)

	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_color", Color("#f0d79d"))
	right.add_child(count_label)

	var deck_scroll := ScrollContainer.new()
	deck_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(deck_scroll)
	var deck_wrap := VBoxContainer.new()
	deck_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_wrap.add_theme_constant_override("separation", 4)
	deck_scroll.add_child(deck_wrap)
	deck_box = VBoxContainer.new()
	deck_box.add_theme_constant_override("separation", 4)
	deck_wrap.add_child(deck_box)
	var extra_label := Label.new()
	extra_label.text = "额外卡区"
	extra_label.add_theme_color_override("font_color", Color("#c9a7ff"))
	deck_wrap.add_child(extra_label)
	extra_box = VBoxContainer.new()
	extra_box.add_theme_constant_override("separation", 4)
	deck_wrap.add_child(extra_box)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0, 64)
	status_label.add_theme_font_size_override("font_size", 13)
	right.add_child(status_label)

func _small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("#8fa39b"))
	label.custom_minimum_size = Vector2(44, 44)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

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

func _on_hero_selected(index: int) -> void:
	hero_id = String(game_data.heroes[index].get("id", DEFAULT_HERO))
	var hero_data := game_data.hero(hero_id)
	var preferred := String(hero_data.get("faction", DEFAULT_FACTION))
	if rules.available_factions().has(preferred):
		faction = preferred
		_sync_options()
	_load_saved_or_preset()
	_refresh()

func _on_faction_selected(index: int) -> void:
	var factions := rules.available_factions()
	if index < 0 or index >= factions.size():
		return
	faction = String(factions[index])
	_load_saved_or_preset()
	_refresh()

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
				return
	_load_preset()

func _load_preset() -> void:
	var preset_data := rules.preset_for(hero_id, faction)
	if preset_data.is_empty():
		deck = []
		extra = []
		_set_status("没有找到该角色/门派的预组，请从卡池手动编成。", Color("#ffd28a"))
		return
	deck = Array(preset_data.get("deck", [])).duplicate()
	extra = Array(preset_data.get("extra", [])).duplicate()
	_set_status("已载入预组「%s」。" % String(preset_data.get("name", "")), Color("#9fe8c7"))

func _clear_deck() -> void:
	deck.clear()
	extra.clear()
	_refresh()

func _save_deck() -> void:
	var result := rules.validate(deck, extra, hero_id, faction)
	if not result["ok"]:
		_set_status("保存失败：%s" % String(result["errors"][0]), Color("#ff9b9b"))
		return
	var dir := DirAccess.open("user://")
	if dir != null and not dir.dir_exists("decks"):
		dir.make_dir("decks")
	var file := FileAccess.open(_saved_path(), FileAccess.WRITE)
	if file == null:
		_set_status("保存失败：无法写入 user://decks。", Color("#ff9b9b"))
		return
	file.store_string(JSON.stringify({
		"hero": hero_id,
		"faction": faction,
		"deck": deck,
		"extra": extra,
		"updatedAt": Time.get_unix_time_from_system(),
	}, "\t"))
	_set_status("已保存到 %s。" % _saved_path(), Color("#9fe8c7"))

func _saved_path() -> String:
	return "user://decks/%s_%s.json" % [hero_id, game_data.faction_code(faction)]

func _refresh() -> void:
	_refresh_count()
	_refresh_pool()
	_refresh_deck()
	var result := rules.validate(deck, extra, hero_id, faction)
	if battle_button != null:
		battle_button.disabled = not bool(result["ok"])
	if result["ok"]:
		_set_status("规则通过：%s + 中立 + %s本命牌。" % [faction, game_data.hero(hero_id).get("name", hero_id)], Color("#8fe2a8"))
	elif not result["errors"].is_empty():
		_set_status(" · ".join(result["errors"].slice(0, 3)), Color("#ff9b9b"))
	elif not result["warnings"].is_empty():
		_set_status(" · ".join(result["warnings"]), Color("#ffd28a"))

func _refresh_count() -> void:
	var main_total := deck.size()
	var extra_total := extra.size()
	count_label.text = "主卡组 %d/30   ·   额外 %d/10" % [main_total, extra_total]

func _refresh_pool() -> void:
	if pool_box == null:
		return
	for child in pool_box.get_children():
		child.queue_free()
	var pool := rules.available_pool(hero_id, faction, editing_extra)
	var query := search_text.strip_edges().to_lower()
	pool_title.text = "额外卡牌（秘境 / 英灵）" if editing_extra else "可选卡牌  ·  %s + 中立 + 本命牌" % faction
	for card_data in pool:
		if type_filter != "all" and String(card_data.get("type", "")) != type_filter:
			continue
		if query != "" and not String(card_data.get("name", "")).to_lower().contains(query) and not String(card_data.get("text", "")).to_lower().contains(query):
			continue
		var card_id := String(card_data.get("id", ""))
		var count := _count_in_deck(card_id)
		var limit := rules.max_copies(card_data, hero_id)
		var tag := _card_tag(card_data)
		var button := Button.new()
		var art := _art_texture(card_id)
		if art != null:
			button.icon = art
			button.add_theme_constant_override("icon_max_width", 38)
		button.text = "%d费  %s  ·  %s  ·  %s   %d/%d" % [
			int(card_data.get("cost", 0)),
			String(card_data.get("name", card_id)),
			_type_label(String(card_data.get("type", ""))),
			tag,
			count,
			limit,
		]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 54)
		button.tooltip_text = String(card_data.get("text", ""))
		button.disabled = count >= limit
		button.pressed.connect(_on_add_card.bind(card_id))
		pool_box.add_child(button)

func _refresh_deck() -> void:
	if deck_box == null:
		return
	for child in deck_box.get_children():
		child.queue_free()
	for child in extra_box.get_children():
		child.queue_free()
	var grouped := _group_counts(deck)
	for card_id in grouped.keys():
		var card_data := game_data.card(String(card_id))
		deck_box.add_child(_deck_row(card_id, int(grouped[card_id]), false))
	var extra_grouped := _group_counts(extra)
	for card_id in extra_grouped.keys():
		var card_data := game_data.card(String(card_id))
		extra_box.add_child(_deck_row(card_id, int(extra_grouped[card_id]), true))

func _deck_row(card_id: String, count: int, is_extra: bool) -> HBoxContainer:
	var card_data := game_data.card(card_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var art := _art_texture(card_id)
	if art != null:
		var icon := TextureRect.new()
		icon.texture = art
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var label := Label.new()
	label.text = "%d× %s  ·  %s" % [count, String(card_data.get("name", card_id)), _card_tag(card_data)]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color("#dfe8e3"))
	label.add_theme_font_size_override("font_size", 14)
	row.add_child(label)
	var remove := Button.new()
	remove.text = "−"
	remove.custom_minimum_size = Vector2(44, 40)
	remove.pressed.connect(_on_remove_card.bind(card_id, is_extra))
	row.add_child(remove)
	return row

func _on_add_card(card_id: String) -> void:
	var card_data := game_data.card(card_id)
	if card_data.is_empty():
		return
	var target := extra if bool(card_data.get("extra", false)) else deck
	var limit := 10 if bool(card_data.get("extra", false)) else 30
	if target.size() >= limit:
		_set_status("卡组已满。" if limit == 30 else "额外卡区已满。", Color("#ffd28a"))
		return
	if _count_in_list(target, card_id) >= rules.max_copies(card_data, hero_id):
		_set_status("「%s」已达到同名上限。" % String(card_data.get("name", card_id)), Color("#ffd28a"))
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
		_set_status("卡组不合法，先修正：%s" % String(result["errors"][0]), Color("#ff9b9b"))
		return
	battle_requested.emit(hero_id, faction, deck.duplicate(), extra.duplicate())

func get_deck() -> Array:
	return deck.duplicate()

func get_extra() -> Array:
	return extra.duplicate()

func validate_current() -> Dictionary:
	return rules.validate(deck, extra, hero_id, faction)
