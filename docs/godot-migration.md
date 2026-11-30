# Godot 重建 · 迁移记录

## 目标

- 首发：**Android + Web**。
- 后期：PC，复用同一 Godot 工程。
- 现有 Web 修复版：冻结为规则参考和测试基准，不再作为新功能主战场。
- 首选 Godot 4.7.x stable；当前工程在 4.7.2 上验证。

## 已完成（第一块垂直切片）

| 项 | 状态 | 位置 |
|---|---|---|
| 卡牌/角色/预组/试炼数据导出 | ✅ | `godot/data/*.json` |
| 卡图导出（92 张 WebP） | ✅ | `godot/assets/cards/` |
| 中文字体子集（716KB） | ✅ | `godot/assets/fonts/` |
| 新卡组规则 | ✅ | `godot/scripts/core/deck_rules.gd` |
| 卡组编辑器 | ✅ | `godot/scripts/ui/deck_editor.gd` |
| 战斗引擎 V1（玄门套部分效果/符阵/法宝/AI） | 🟡 | `godot/scripts/core/battle_engine.gd`；部分主动/反应效果待补 |
| 战斗界面 V0 | ✅ | `godot/scripts/ui/battle_screen.gd` |
| Headless 规则/效果测试（74 项） | ✅ | `godot/tests/run_tests.gd` |
| Web 导出 | ✅ | `godot/build/web/`，手机竖屏横屏提示 |
| Android APK | ⏳ | 需要 SDK/JDK 或云端 CI |
| 卡组编辑器 UI smoke | ✅ | `godot/tests/ui_smoke.gd` |

## 新卡组规则

主卡组 30 张：

1. 当前角色的本命牌（可以跨门派）；
2. 一个任选的非中立门派；
3. 中立牌。

不能混第二个门派。额外卡区最多 10 张，规则相同。

默认同名上限：

- 普通牌 2；
- 本命牌 1；
- 卡牌数据 `maxCopies` 显式覆盖。

旧 Web 预组 12 套混多个门派，已重建为 10 套合法预组（2 角色 × 5 门派），旧数据保存在 `godot/data/legacy_presets.json`。

## 下一阶段

1. **扩展效果移植**：守卷人玄门套已完成 V1；下一步按门派移植其余卡牌，并补连锁/遗响。
2. **战斗 UI 打磨**：卡图、目标箭头、动画、手机横屏布局、起手换牌。
3. **卡组编辑器增强**：卡图缩略图、拖拽、额外卡区分栏、搜索/费用筛选。
4. **导出验证**：安装 Web/Android export templates，跑真机与浏览器。
5. **联机最后做**：房主权威 + 命令/快照，不复用 PeerJS。

## 迁移原则

- 不逐行翻译 2.3 万行 Web JS。
- 规则以 `docs/timing.md` 为准；Web 只作为行为参考。
- 引擎不依赖 Node/UI；UI 只发命令、渲染快照。
- 每个门派/机制移植后必须有 headless 测试。
- 单机战斗稳定前不做联机。
- 多代理不并行改同一个 Godot 核心文件。

## 风险

- 249 张卡的特效数量大，必须分批，不可一次性重写。
- 手机 GPU/内存与 Web 包体需要实测；字体和卡图已先压缩。
- Android 导出需要 SDK/JDK，当前手机环境不具备。
- Godot 的 Control 布局在手机横屏/Web 缩放下需要真机校对；当前 headless 只能验证节点树，不能替代截图。
- 素材授权需在发布前确认（字体为 OFL，卡图来自现有项目）。
