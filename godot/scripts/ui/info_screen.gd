class_name InfoScreen
extends Control

## 玩法说明 / 关于：分节标题 + 条目缩进 + 统一行距，整页可滚动。
## 内容与旧版一致，只是换成结构化渲染，不再是一大段文字。

const UIThemeScript := preload("res://scripts/ui/ui_theme.gd")

const RULES_SECTIONS := [
	{
		"title": "卡组规则",
		"items": [
			"主卡组 30 张：本命牌 + 任选一个非中立门派 + 中立牌",
			"额外卡区最多 10 张，规则相同",
			"同名卡通常 2 张；本命牌默认 1 张，个别卡牌例外",
		],
	},
	{
		"title": "对局流程",
		"items": [
			"开局 3 张起手，可点选换牌",
			"每回合修为 +1，最高 10",
			"召唤灵兽、发动术法、盖放符阵、装备法宝",
			"点己方灵兽选中，再点敌方灵兽或命火攻击",
			"结束回合后由对手行动",
		],
	},
	{
		"title": "关键词",
		"items": [
			"守御：敌方必须先攻击它",
			"灵盾：抵消一次伤害或破坏",
			"贯穿：攻击灵兽时溢出伤害打命火",
			"遗响：退场时触发",
			"符阵：敌方满足条件时自动发动",
		],
	},
	{
		"title": "操作",
		"items": [
			"点手牌出牌；费用不足会变灰",
			"卡面「详」打开完整效果",
			"左上角 ← 返回主页",
		],
	},
]

var section := "rules"

func setup(value: String) -> void:
	section = value
	if is_inside_tree():
		_build_ui()

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	for child in get_children():
		child.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root: VBoxContainer = UIThemeScript.build_page(self)
	var is_rules := section == "rules"

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(UIThemeScript.title_label("玩法说明" if is_rules else "关于九霄灵策"))
	head.add_child(UIThemeScript.subtitle_label(
		"卡组规则 · 对局流程 · 关键词 · 操作" if is_rules else "版本与当前完成度"
	))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var version_badge := UIThemeScript.badge("v%s" % str(ProjectSettings.get_setting("application/config/version", "5.7")), "muted")
	version_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(version_badge)

	root.add_child(UIThemeScript.divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIThemeScript.style_scroll(scroll)
	root.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	scroll.add_child(body)

	var sections: Array = RULES_SECTIONS if is_rules else _about_sections()
	for block in sections:
		body.add_child(_section_block(block))

	root.add_child(UIThemeScript.footer_hint("左上角 ← 返回主页  ·  内容可上下滚动"))

func _section_block(block: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UIThemeScript.section_label(String(block.get("title", ""))))

	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 12)
	box.add_child(indent)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	indent.add_child(content)

	for text in Array(block.get("texts", [])):
		content.add_child(UIThemeScript.body_label(String(text), 15))
	for item in Array(block.get("items", [])):
		var line := Label.new()
		line.text = "·  " + String(item)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 15)
		line.add_theme_color_override("font_color", UIThemeScript.TEXT)
		line.add_theme_constant_override("line_spacing", 6)
		content.add_child(line)
	return box

func _about_sections() -> Array:
	var version := str(ProjectSettings.get_setting("application/config/version", "5.7"))
	return [
		{
			"title": "版本",
			"items": [
				"九霄灵策 · Godot 版",
				"版本：%s" % version,
				"引擎：Godot 4.7.2",
				"卡牌：249 张",
				"测试：153 项规则 + UI smoke",
			],
		},
		{
			"title": "显示",
			"items": [
				"横屏游玩",
				"基准 1280×720，按屏幕等比缩放",
				"卡面满图绘，关键词图标，详情点「详」",
			],
		},
		{
			"title": "当前完成",
			"items": [
				"场景主页 / 卡组编辑 / 战斗 / 图鉴 / 设置 / 试炼",
				"新主界面 CG / 青岚与赤霄英雄立绘",
				"Web 式主页：分组菜单 / 英雄切换 / 预组横条 / AI 开局",
				"卡图网格编成 / 筛选 / 卡牌详情",
				"起手换牌 / 手动发现 / 五门派批次",
				"25 关残局试炼 / 固定开局",
				"手牌诱发（自动触发）",
				"出牌飞入反馈 / 设置持久化",
			],
		},
		{
			"title": "后续",
			"items": [
				"试炼任务判定与奖励结算",
				"手牌诱发 / 完整连锁",
				"更多卡牌专属效果",
			],
		},
	]
