class_name TrialScreen
extends Control

signal trial_selected(trial: Dictionary)

## 25 exported trial configurations. A trial is a curated starting state:
## hand + player board + enemy board + mana, followed by a normal battle.
## 本轮只统一视觉：难度徽章 + 目标/提示 + 奖励/起手修为，列表与其它界面同一套 token。

const UIThemeScript := preload("res://scripts/ui/ui_theme.gd")
const ROW_HEIGHT := 92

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
	var root: VBoxContainer = UIThemeScript.build_page(self)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(UIThemeScript.title_label("残局试炼"))
	count_label = UIThemeScript.subtitle_label("")
	count_label.add_theme_font_size_override("font_size", 13)
	head.add_child(count_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)

	tier_filter = OptionButton.new()
	UIThemeScript.style_option(tier_filter, 150.0, 40.0)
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

	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 10)
	root.add_child(hint_row)
	hint_row.add_child(UIThemeScript.muted_label("选择一个残局，按配置起手；战斗仍按正常对局继续。", 14))
	var hint_spacer := Control.new()
	hint_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_row.add_child(hint_spacer)
	var hint_badge := UIThemeScript.badge("5 个难度 · 25 关", "jade")
	hint_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_row.add_child(hint_badge)

	root.add_child(UIThemeScript.divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIThemeScript.style_scroll(scroll)
	root.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

	root.add_child(UIThemeScript.footer_hint("点击残局直接以该配置开局  ·  右上角 ← 返回主页"))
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
		list_box.add_child(_trial_row(trial, tier))
		shown += 1
	count_label.text = "  ·  %d 个" % shown

func _on_trial_pressed(trial: Dictionary) -> void:
	trial_selected.emit(trial)

func _trial_row(trial: Dictionary, tier: String) -> Button:
	var row := UIThemeScript.button("", "normal")
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.pressed.connect(_on_trial_pressed.bind(trial))

	var inner := HBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 16
	inner.offset_right = -16
	inner.offset_top = 10
	inner.offset_bottom = -10
	inner.add_theme_constant_override("separation", 14)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(inner)

	var tier_box := VBoxContainer.new()
	tier_box.custom_minimum_size = Vector2(92, 0)
	tier_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tier_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(tier_box)
	var tier_chip := UIThemeScript.tier_badge(String(trial.get("tierName", tier)), tier)
	tier_chip.custom_minimum_size = Vector2(88, 26)
	tier_box.add_child(tier_chip)

	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(words)
	var title := Label.new()
	title.text = String(trial.get("title", ""))
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", UIThemeScript.GOLD_BRIGHT)
	title.clip_text = true
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(title)
	var task := Label.new()
	task.text = "目标：" + String(trial.get("task", ""))
	task.add_theme_font_size_override("font_size", 13)
	task.add_theme_color_override("font_color", UIThemeScript.TEXT)
	task.clip_text = true
	task.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(task)
	var steps := Label.new()
	steps.text = "提示：" + String(trial.get("steps", ""))
	steps.add_theme_font_size_override("font_size", 12)
	steps.add_theme_color_override("font_color", UIThemeScript.MUTED)
	steps.clip_text = true
	steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(steps)

	var rewards := VBoxContainer.new()
	rewards.custom_minimum_size = Vector2(176, 0)
	rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	rewards.add_theme_constant_override("separation", 6)
	rewards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(rewards)
	var reward_id := String(trial.get("reward", ""))
	var reward_name := reward_id
	if reward_id != "":
		var reward_data := game_data.card(reward_id)
		reward_name = String(reward_data.get("name", reward_id))
	var reward_chip := UIThemeScript.badge("奖励 · %s" % reward_name if reward_id != "" else "无奖励", "gold")
	reward_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	rewards.add_child(reward_chip)
	var mana_chip := UIThemeScript.badge("起手 %d 修为" % int(trial.get("mana", 0)), "muted")
	mana_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	rewards.add_child(mana_chip)
	return row
