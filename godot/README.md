# 九霄灵策 · Godot 重建版

目标平台：**手机（Android 优先）+ Web**，PC 后期复用同一工程。  
当前是**可运行的第一块垂直切片**，不是完整游戏。

## 当前状态

| 模块 | 状态 | 说明 |
|---|---|---|
| 数据导出 | ✅ | 249 卡、2 角色、25 试炼、92 张卡图、10 套合法预组 |
| 新卡组规则 | ✅ | 本命牌 + 任选单门派 + 中立牌 |
| 卡组编辑器 | ✅ | 规则校验、卡图缩略图、保存/预组，可直接用当前卡组开战 |
| 战斗引擎 V1 | ✅ | 抽牌/修为/召唤/战吼/术法/符阵/法宝/守御/疲劳/简单 AI |
| 战斗界面 V1 | ✅ | 起手换牌、手动发现、赤霄/四海核心牌效、编辑器传入卡组；完整单局 |
| 卡牌效果移植 | 🟡 | 守卷人/玄门套 V1 已覆盖抽牌/术法/符阵/法宝/融合；玄袍反应召唤、双卷特殊召唤、灵狐/阵师主动技、星轨/器灵待补 |
| 联机 | ⏳ | 首版不做；先单机 |
| Web 导出 | ✅ | `godot/build/web/`，手机横屏提示 + PWA |
| Android 导出 | ⏳ | 需要 Android SDK/JDK；建议云端 CI |

## 已打通的主循环

0. 开局先看 3 张起手，点击换牌后进入第 1 回合。
0. 观星/发现时从候选牌中手动选一张；双卷星临会在选牌后再结算护甲；AI 仍自动选。
1. 在「卡组编辑」选角色/门派，增删卡牌，规则校验通过。
2. 点「用这套开战」。
3. 自动切到「战斗测试」，使用当前 30 张主卡组 + 额外卡区开局。
4. 打完一局后「新开一局」仍使用同一套牌。

卡池/手牌/场面使用满图绘卡面；战场卡只显示费用、名称、攻命和关键词图标，卡牌效果放在悬停 tooltip 中；每张卡有“详”按钮，手机点开可看大图和完整效果。

## 规则：卡组编成

一套主卡组 30 张，只能包含：

1. **当前角色的本命牌**（可以跨门派）；
2. **一个任选的非中立门派**的牌；
3. **中立牌**。

主卡组不能混第二个门派。额外卡区最多 10 张，遵循同样的门派规则，只放 `extra` 卡。

默认同名上限：

- 普通牌 2 张；
- 本命牌 1 张；
- 卡牌数据显式写了 `maxCopies` 的，按数据（例如 `bai_chi` / `xuan_jiao` 为 2）。

## 目录

```text
godot/
  project.godot
  scenes/main.tscn              # 启动场景（当前是卡组编辑器）
  scripts/core/game_data.gd     # JSON 数据加载
  scripts/core/deck_rules.gd    # 新卡组规则
  scripts/core/battle_engine.gd # 无 UI 的战斗引擎 V0
  scripts/ui/main.gd            # 主题/字体/入口
  scripts/ui/deck_editor.gd     # 卡组编辑器
  scripts/ui/battle_screen.gd   # 战斗测试 V0
  data/cards.json               # 249 卡（从 Web 版导出）
  data/heroes.json
  data/presets.json             # 10 套合法单门派预组
  data/decks/qinglan_xuamen.json # 手工优化的守卷人玄门卡组（覆盖 JX-Q-MEN）
  data/trials.json
  data/art_manifest.json
  assets/cards/                 # 92 张 WebP
  assets/heroes/
  assets/fonts/NotoSansCJK-SC.otf
  tests/run_tests.gd            # 153 项规则/引擎测试
  tests/ui_smoke.gd             # 编辑器节点树 smoke
  tests/battle_ui_smoke.gd      # 战斗界面 smoke
  tools/export_web_data.mjs     # 从 Web 修复版重新导出
  tools/build_presets.py        # 生成 10 套合法预组（读取 data/decks 覆盖）
```

## 在电脑上打开

1. 安装 **Godot 4.7.x stable**（当前工程按 4.7.2 验证）。
2. 用编辑器打开 `godot/project.godot`。
3. F5 运行。主场景是卡组编辑器。

手机/Web 优先的设置已经写好：

- 1600×900 逻辑分辨率，`canvas_items` 拉伸；
- `gl_compatibility` 渲染，兼容 Web/移动端；
- 鼠标模拟触控；
- 控件最小高度 40–54px，适合触屏；
- 内嵌 Noto Sans CJK 子集字体（约 716KB），避免中文方块。

## Headless 测试

```bash
cd godot
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.arm64 bash test.sh
```

或分别跑：

```bash
godot --headless --path godot --script res://tests/run_tests.gd
godot --headless --path godot --script res://tests/ui_smoke.gd
```

当前结果：

```text
GODOT TESTS PASS (153 checks)
UI deck size=30 extra=3 ok=true
UI 雷部 deck size=30 ok=true has_signature=true
BATTLE UI engine=true hand=4 turn=player
```

## 重新导出数据

Web 修复版仍然是数据/规则参考：

```bash
cd godot
node tools/export_web_data.mjs   # 需要项目根目录已 npm install playwright
python3 tools/build_presets.py   # 生成 10 套合法预组
```

注意：`build_presets.py` 会把旧 `presets.json` 备份为 `legacy_presets.json`。

## Web 构建（已跑通）

```bash
cd godot
GODOT_BIN=/path/to/godot bash export_web.sh
cd build/web
python3 -m http.server 8099
```

手机与电脑同一网络时打开 `http://<电脑IP>:8099/`；手机竖屏会显示“请横屏”提示。  
Web 构建约 84MB，已包含 `index.wasm` / `index.pck` / PWA manifest。

## Android 构建

需要 Android SDK + JDK + debug keystore。当前手机环境不具备，建议用 GitHub Actions 或云桌面。仓库已带：

- `.github/workflows/godot-web.yml`
- `.github/workflows/godot-android.yml`（debug APK 脚手架，需在真实 runner 跑一次确认 SDK 路径）
- `godot/export_presets.cfg`（Web + Android 预设）

当前尚未实际产出 APK。

## 已知限制

- 战斗引擎/界面 V0 **只实现基础规则**：召唤、攻击、守御、疲劳、简单 AI；术法/符阵/遗响/连锁/试炼尚未移植。
- 卡组编辑器与战斗界面目前用文字/按钮，卡图缩略图、拖拽、动画下一步再加。
- 当前手机 proot 环境的 Godot OpenGL 后端无法稳定渲染（headless 正常），界面视觉需要在电脑编辑器或真机确认。
- 联机未开始。
- 旧 Web 版仍是完整可玩版本；Godot 版在功能对齐前不要替换它。

## 云端构建

见 `docs/cloud-build.md`：Web 已本地构建；APK 需要 GitHub Actions 或云电脑（账号/付费环节由你操作）。

## 素材说明

- 中文字体：Noto Sans CJK SC 子集，SIL Open Font License。
- 卡图：来自现有 Web 版导出，发布前请确认素材授权。


## PC / Windows

- 导出预设：`Windows Desktop`
- 本地构建：`godot/build/pc/jiuxiao-lingce.exe`
- 打包：`九霄灵策-PC-v3.1-win64.zip`
- CI：`.github/workflows/godot-pc.yml`
- 鼠标悬停卡牌查看效果；点「详」打开完整效果。
