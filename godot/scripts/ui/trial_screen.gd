class_name TrialScreen
extends Control

signal trial_selected(trial: Dictionary)

## 25 exported trial configurations. A trial is a curated starting state:
## hand + player board + enemy board + mana, followed by a normal battle.

var game_data: GameData
var list_box: VBoxContainer
var tier_filter: OptionButton
var count_label: Label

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
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var title := Label.new()
	title.text = "残局试炼"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	head.add_child(title)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", Color("#9fb1ad"))
	head.add_child(count_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	tier_filter = OptionButton.new()
	tier_filter.custom_minimum_size = Vector2(150, 40)
	tier_filter.add_item("全部难度")
	tier_filter.set_item_metadata(0, "all")
	var seen_tiers: Dictionary = {}
	for trial_data in game_data.trials:
		var tier_id := String(trial_data.get("tier", ""))
		if tier_id == "" or seen_tiers.has(tier_id):
			continue
		seen_tiers[tier_id] = true
		tier_filter.add_item(String(trial_data.get("tierName", tier_id)))
		tier_filter.set_item_metadata(tier_filter.item_count - 1, tier_id)
	tier_filter.item_selected.connect(func(_i): _refresh())
	head.add_child(tier_filter)

	var hint := Label.new()
	hint.text = "选择一个残局，按配置起手。按目标练习；战斗仍按正常对局继续。"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("#8fa39b"))
	root.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(list_box)
	_refresh()

func _refresh() -> void:
	if list_box == null:
		return
	for child in list_box.get_children():
		child.queue_free()
	var wanted := String(tier_filter.get_item_metadata(tier_filter.selected))
	var shown := 0
	for trial in game_data.trials:
		var tier := String(trial.get("tier", ""))
		if wanted != "all" and tier != wanted:
			continue
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 74)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 16)
		row.text = "【%s】%s\n%s" % [
			String(trial.get("tierName", tier)), String(trial.get("title", "")),
			String(trial.get("task", "")),
		]
		row.tooltip_text = "%s\n\n步骤：%s" % [
			String(trial.get("desc", "")), String(trial.get("steps", "")),
		]
		row.pressed.connect(func(): trial_selected.emit(trial))
		list_box.add_child(row)
		shown += 1
	count_label.text = "  ·  %d 个" % shown
