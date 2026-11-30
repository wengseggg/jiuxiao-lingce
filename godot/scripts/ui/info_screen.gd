class_name InfoScreen
extends Control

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
	var bg := ColorRect.new()
	bg.color = Color("#071116")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(44, 0)
	root.add_child(pad)
	var title := Label.new()
	title.text = "玩法说明" if section == "rules" else "设置"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#f3dfb0"))
	root.add_child(title)
	var body := Label.new()
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_color_override("font_color", Color("#d5e2dc"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if section == "rules":
		body.text = """卡组规则
· 主卡组 30 张：本命牌 + 任选一个非中立门派 + 中立牌
· 额外卡区最多 10 张，规则相同
· 同名卡通常 2 张；本命牌默认 1 张，个别卡牌例外

对局流程
· 开局 3 张起手，可点选换牌
· 每回合修为 +1，最高 10
· 召唤灵兽、发动术法、盖放符阵、装备法宝
· 点己方灵兽选中，再点敌方灵兽或命火攻击
· 结束回合后由对手行动

关键词
· 守御：敌方必须先攻击它
· 灵盾：抵消一次伤害或破坏
· 贯穿：攻击灵兽时溢出伤害打命火
· 遗响：退场时触发
· 符阵：敌方满足条件时自动发动

操作
· 点手牌出牌；费用不足会变灰
· 卡面「详」打开完整效果
· 左上角返回主页"""
	else:
		body.text = """九霄灵策 · Godot 版

版本：%s
引擎：Godot 4.7.2
卡牌：249 张
测试：153 项规则 + UI smoke

显示
· 横屏游玩
· 基准 1280×720，expand 铺满屏幕
· 卡面满图绘，关键词图标，详情点「详」

当前完成
· 场景主页 / 卡组编辑 / 战斗 / 图鉴 / 设置 / 试炼
· 新主界面 CG / 青岚与赤霄英雄立绘
· Web 式主页：分组菜单 / 英雄切换 / 预组横条 / AI 开局
· 卡图网格编成 / 筛选 / 卡牌详情
· 起手换牌 / 手动发现 / 五门派批次
· 25 关残局试炼 / 固定开局
· 手牌诱发（自动触发）
· 7 张缺失法术效果
· 10 张缺失灵兽效果
· 最后 25 张卡效果 + 领域主动
· 出牌飞入反馈 / 设置持久化

后续
· 试炼任务判定与奖励结算
· 手牌诱发/完整连锁
· 更多卡牌专属效果""" % str(ProjectSettings.get_setting("application/config/version", "3.1"))
	root.add_child(body)
	var back_hint := Label.new()
	back_hint.text = "左上角 ← 返回主页"
	back_hint.add_theme_font_size_override("font_size", 13)
	back_hint.add_theme_color_override("font_color", Color("#6f847d"))
	root.add_child(back_hint)
