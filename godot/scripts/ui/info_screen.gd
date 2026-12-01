class_name InfoScreen
extends Control

## 玩法说明 / 关于：分节标题 + 条目缩进 + 统一行距，整页可滚动。
## 内容与旧版一致，只是换成结构化渲染，不再是一大段文字。

const UIThemeScript := preload("res://scripts/ui/ui_theme.gd")

const RULES_SECTIONS := [
	{
		"title": "卡组规则",
		"items": [
			"主卡组必须正好 30 张：本命牌 + 任选一个非中立门派 + 中立牌",
			"额外卡区最多 10 张，只能放秘境卡；通过「万象秘境」等请灵效果登场",
			"同名卡通常最多 2 张；本命牌默认 1 张，卡面 maxCopies 有例外",
			"六个宗门：玄门、四海、沧澜山、九幽谷、紫霄阁、中立；卡面种族签只表示归属",
			"卡组不合法时无法进入对局，编成页会列出具体原因",
		],
	},
	{
		"title": "胜负条件",
		"items": [
			"双方命火初始 30；命火降到 0 即失败，另一方获胜",
			"牌库抽空后继续抽会受疲劳伤害；每抽一次疲劳 +1，伤害递增",
			"战斗中可点右上角「投降」，按失败结算并返回主界面",
		],
	},
	{
		"title": "对局流程",
		"items": [
			"起手：双方各抽 3 张并进入换牌；可标记任意张洗回命簿，重抽同样数量",
			"第 1 回合：先手抽 1 张后行动；后手首个回合额外补抽 1 张（后手补偿）",
			"回合开始：修为上限 +1（最高 10）并回满；抽 1 张；重置己方攻击与主动技",
			"主要阶段：支付修为打出灵兽 / 术法 / 符阵 / 异象 / 法宝；灵兽区最多 5 只，符阵最多 3 张，异象每方 1 张",
			"战斗阶段：点己方灵兽选中，再点敌方灵兽或命火；每只灵兽每回合攻击 1 次",
			"结束回合：交给对手（AI 行动）；手牌上限 7 张，满手继续抽会爆牌进冥府",
		],
	},
	{
		"title": "召唤机制",
		"items": [
			"通常召唤：从手牌支付修为，把灵兽放入灵兽区；灵兽区满 5 只时不能再召唤",
			"登场效果：灵兽落场后触发「登场」；召唤成功也会触发敌方召唤时符阵与手牌诱发",
			"特殊召唤：卡牌效果、符阵、异象、遗响等可直接召唤；同样受 5 只上限",
			"秘境 / 额外卡区：满足素材和条件后从额外卡区请灵（如万象秘境、玄门天师、云梦龙尊）",
			"衍生物：符灵、灵脉守卫、山灵守卫等 token，离场后不进入卡组",
			"调律：作为秘境请灵的素材标签；具体素材组合写在卡面「秘境」文本里",
		],
	},
	{
		"title": "关键词",
		"items": [
			"守御：己方有守御灵兽时，敌方只能先攻击守御单位，不能直接打命火或其他灵兽",
			"灵盾：抵消一次伤害或一次破坏；触发后消失",
			"贯穿：攻击灵兽并击杀时，溢出伤害打到敌方命火；目标有灵盾时不溢出",
			"突进：登场当回合即可攻击；特殊召唤的突进单位也能立即行动",
			"遗响：单位退场 / 被破坏时触发；先结算遗响，再检查胜负",
			"符阵：盖放后等待敌方满足条件自动发动；同一时点按盖放顺序结算",
			"异象：持续生效的场地牌，每方 1 张；部分异象有每回合 1 次的主动效果",
			"法宝：装备给英雄，提供攻击 / 耐久或持续效果",
			"龙脉 / 龙魂：龙族体系资源；部分卡消耗龙魂，或按龙魂层数获得加成",
			"调律：秘境请灵素材标签；隐匿等未实装标签以卡面效果文本为准",
		],
	},
	{
		"title": "时点与结算",
		"items": [
			"本作采用自动时点：不设手动连锁 / 响应窗口，满足条件的效果按固定顺序自动结算",
			"召唤时点：灵兽落场 → 召唤时符阵 → 敌方手牌诱发 → 登场效果",
			"攻击时点：宣言攻击 → 攻击时符阵 / 手牌诱发 → 伤害结算 → 贯穿 / 遗响",
			"术法时点：发动术法 → 反制符阵 → 术法效果 → 「每当你发动术法」类效果",
			"回合结束：先结算时光回溯等持续到回合末的效果，再交换行动权",
			"多个效果同时触发时，按盖放 / 登场 / 施加顺序结算；当前没有玩家手动排序",
			"发现 / 观星：从牌库顶取指定数量，选 1 张入手，其余置底；手牌满时改为进入冥府",
			"AI 与玩家共用同一套结算规则；AI 不自杀、不空放，优先可击杀或等价交换",
		],
	},
	{
		"title": "操作",
		"items": [
			"点手牌出牌；修为不足会变灰；需要目标时再点敌方灵兽或命火",
			"点卡面「详」查看完整效果、关键词与攻命；长按 / 拖动卡池可上下翻动",
			"右上角 ← 返回主页；战斗中右上角「投降」可结算并返回",
			"设置页可调音乐 / 音效 / 动画 / 全屏；手牌上限 7 张",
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
		"卡组 · 胜负 · 流程 · 召唤 · 关键词 · 时点 · 操作" if is_rules else "版本与当前完成度"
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

	root.add_child(UIThemeScript.footer_hint("右上角 ← 返回主页  ·  内容可上下滚动"))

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
