# 九霄灵策 · Godot 重建版

目标平台：**手机（Android 优先）+ Web**，PC 后期复用同一工程。  
当前是**可运行的垂直切片**，v4.4 手牌改为 HTML 式扇形叠放、卡牌放大到 3:4；v4.3 战斗 UI 补齐符阵/秘境/卡组/冥府区、右侧头像、中右结束回合和卡框；v4.2 已按网页版重排战斗 UI；v4.1 已补豆包/即梦 AI 卡图（当前 101/249）；v4.0 已把全部 249 张卡接入专属效果处理；v3.9 已补 10 张缺失灵兽效果；v3.8 已补 7 张缺失法术；v3.7 已补手牌诱发；v3.6 已补网页版主界面复刻、新主界面 CG、两英雄立绘、卡图编成、试炼入口、设置页和战斗反馈。

## 当前状态

| 模块 | 状态 | 说明 |
|---|---|---|
| 数据导出 | ✅ | 249 卡、2 角色、25 试炼、92 张卡图、10 套合法预组 |
| 主界面/英雄美术 | ✅ | 新 CG 背景；青岚/赤霄英雄立绘 |
| 主界面布局 | ✅ | 左侧分组菜单 / 中央标题 / 英雄信息 / 预组横条 / AI 开局面板 |
| 战斗界面 | ✅ | 顶部状态栏 / 左侧对手 / 右侧玩家头像 / 对手手牌 / 双战场 / 符阵区 / 秘境区 / 卡组区 / 冥府区 / 中右结束回合 / 右侧灵策记录 |
| 新卡组规则 | ✅ | 本命牌 + 任选单门派 + 中立牌 |
| 卡组编辑器 | ✅ | 卡图网格、搜索/类型/费用筛选、卡牌详情、保存/预组，可直接用当前卡组开战 |
| 战斗引擎 V1 | ✅ | 抽牌/修为/召唤/战吼/术法/符阵/法宝/守御/疲劳/简单 AI |
| 战斗界面 V1 | ✅ | 起手换牌、手动发现、赤霄/四海核心牌效、出牌飞入/伤害数字、编辑器传入卡组；完整单局 |
| 卡牌效果移植 | ✅ | 249 张均有专属处理；夺舍/时光回溯/镇符等复杂机制为 V1 简化实现 |
| 设置/存档 | ✅ | 全屏、垂直同步、战斗动画、界面缩放；本机 JSON 持久化 |
| 残局试炼 | ✅ | 25 个试炼配置；按固定手牌/场面/修为开局 |
| 联机 | ⏳ | 首版不做；先单机 |
| Web 导出 | ✅ | `godot/build/web/`，手机横屏提示 + PWA |
| Android 导出 | ⏳ | 需要 Android SDK/JDK；建议云端 CI |

## 已打通的主循环

0. 开局先看 3 张起手，点击换牌后进入第 1 回合。
0. 从主页「残局试炼」选择一个固定残局，直接按配置开局。
0. 观星/发现时从候选牌中手动选一张；双卷星临会在选牌后再结算护甲；AI 仍自动选。
1. 在「卡组编辑」选角色/门派，增删卡牌，规则校验通过。
2. 点「用这套开战」。
3. 自动切到「战斗测试」，使用当前 30 张主卡组 + 额外卡区开局。
4. 打完一局后「新开一局」仍使用同一套牌。

卡池/手牌/场面使用满图绘卡面；无专属立绘的卡牌使用门派色 + 首字占位，不再出现黑块；战场卡只显示费用、名称、攻命和关键词图标，卡牌效果放在悬停 tooltip 中；每张卡有“详”按钮，手机点开可看大图和完整效果。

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
  scripts/core/battle_engine.gd # 无 UI 的战斗引擎
  scripts/ui/main.gd            # 主题/字体/入口
  scripts/ui/deck_editor.gd     # 卡组编辑器
  scripts/ui/battle_screen.gd   # 战斗界面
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
  tests/settings_smoke.gd       # 设置保存/恢复 smoke
  tests/gallery_smoke.gd        # 图鉴筛选 smoke
  tests/main_smoke.gd           # 主场景接线 smoke
  tests/trial_smoke.gd          # 试炼配置开局 smoke
  tests/home_smoke.gd           # 主界面英雄/预组/开局接线 smoke
  tests/handtrap_smoke.gd       # 四张手牌诱发测试
  tests/spell_parity_smoke.gd   # 7 张缺失法术测试
  tests/monster_effects_smoke.gd # 10 张缺失灵兽效果测试
  tests/remaining_effects_smoke.gd # 剩余 25 张卡效果测试
  tests/battle_ui_smoke.gd      # 战斗界面 smoke
  tools/export_web_data.mjs     # 从 Web 修复版重新导出
  tools/build_presets.py        # 生成 10 套合法预组（读取 data/decks 覆盖）
```

## 在电脑上打开

1. 安装 **Godot 4.7.x stable**（当前工程按 4.7.2 验证）。
2. 用编辑器打开 `godot/project.godot`。
3. F5 运行。主场景是主页，从菜单进入对局 / 编成 / 图鉴 / 设置。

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

当前结果（Godot 4.7.2）：

```text
GODOT TESTS PASS (153 checks)
UI deck size=30 extra=3 ok=true pool_cards=70
UI 雷部 deck size=30 ok=true has_signature=true
BATTLE UI default_mulligan=true custom_loadout=true choice=true hand=1
SETTINGS UI built=true persisted=true scale=true
GALLERY all=249 monsters=122 searched=6
MAIN home=true settings=true rules=true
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

- 战斗引擎/界面仍按门派分批移植，部分手牌诱发、连锁和试炼尚未完成。
- 额外卡区、拖拽换序、手机横屏细节仍需继续打磨。
- 当前手机 proot 环境的 Godot OpenGL 后端无法稳定渲染（headless 正常），界面视觉需要在电脑编辑器或真机确认。
- 联机未开始。
- 旧 Web 版仍是完整可玩版本；Godot 版在功能对齐前不要替换它。

## 云端构建

见 `docs/cloud-build.md`：Web 已本地构建；APK 需要 GitHub Actions 或云电脑（账号/付费环节由你操作）。

## 素材说明

- 中文字体：Noto Sans CJK SC 子集，SIL Open Font License。

## v4.4 变更

- 手牌从平铺小卡改为扇形叠放：边缘卡旋转/下压，中间抬高，最多 8 张自动收紧。
- 手牌卡放大到 104×138 的 3:4 比例，卡名/攻命/费用更清楚。
- 截图见 `docs/evidence/battle-ui-v4.4.png`。

## v4.3 变更

- 补齐战斗区：符阵区、秘境区、卡组区、冥府区。
- 我方头像移至右下，结束回合移至战场中右侧。
- 卡框按 HTML 版重做：费用宝石、门派/类型、关键词、名称条、攻命、详情按钮。

## v4.2 变更

- 战斗 UI 按网页版重排：顶部对局栏、左侧双方命火/修为、上方对手手牌、中央双战场、底部手牌、右侧灵策记录。
- 空位改为罗马数字站位，增加异象/符阵状态行、领域与主动技按钮。
- 截图见 `docs/evidence/battle-ui-v4.2.png`。

## v4.1 变更

- 豆包/即梦接入：新增 9 张真实 AI 卡图（幼蛟、双卷星临、共鸣星君、葬骨摆渡、守冢鬼将等）。
- 当前卡图 101/249；豆包免费额度/即梦积分触发限流，剩余 148 张继续补。

## v4.0 变更

- 最后 25 张卡接入专属处理：领域费用/主动、反击符阵、召唤/攻击响应符阵、剩余九幽/雷部/山精灵兽、夺舍卡、时光回溯、镇符獬豸。
- 新增领域主动按钮，战斗界面可直接发动异象。
- 全部 249 张卡已有专属效果分支；复杂机制（夺舍/回溯/镇符）为 V1 简化。

## v3.9 变更

- 接入 10 张缺失灵兽：聚魂使者、葬骨摆渡、拾骨阴帅、森罗灵、搜山石精、镇雷符将、雷殛天兵、紫霄雷女、骸骨侯、蓄雷童子。
- 新增登场/遗响/特殊召唤/主动技/领域攻击力处理，并暴露新的主动技按钮。

## v3.8 变更

- 接入 7 张缺失法术：连魂返、爆阵符、雷藏符、黄泉引渡、山主令、雷符引兵、冥河护命。
- 覆盖复活、引爆己方符阵、盖放符阵、冥府检索/复活、手牌山精召唤、雷部检索召唤、冥河护甲。

## v3.7 变更

- 接入四张手牌诱发：截雷（敌方召唤时破坏并扣命火）、雾隐灵 / 护脉灵符（无效攻击）、灵脉月灵（攻击时反伤）。
- 手牌诱发当前为自动发动，触发时写入战斗日志；后续可加选择窗口。
- 试炼初始摆放期间不触发手牌诱发。

## v3.6 变更

- 主界面按 Web 版重排：左侧分组菜单、中央大标题、两英雄信息、底部预组横条、右侧 AI 开局面板、顶部传送阵/音乐/全屏/设置。
- 英雄和预组可点击切换；「以身入局」和「进入对局」使用当前选择的英雄/预组。
- 联机入口保留但禁用，当前仍为单机版。

## v3.5 变更

- 主界面背景替换为新版青龙/术士 CG，并裁出青岚、赤霄英雄立绘。
- 战斗界面玩家/对手头像改用新英雄立绘；原「灵狐」卡图不再充当玩家头像。
- 去除源图右下角水印区域（背景取上部 1240px，英雄裁切不含水印）。

## v3.4 变更

- 新增「残局试炼」主页入口与 25 关列表，按试炼配置的手牌、双方场面、修为直接开局。
- 试炼开局不触发初始战吼；任务目标显示在战斗提示栏。

## v3.3 变更

- 卡组编辑器从文字按钮列表改为 4 列卡图网格，增加类型/费用筛选、卡牌详情弹层和费用曲线。
- 无立绘卡牌增加门派色首字占位，避免黑卡。
- 新增设置页：全屏、垂直同步、战斗动画开关、界面缩放；设置持久化到 `user://settings.json`。
- 战斗界面加入出牌飞入反馈，动画开关会同时影响回合横幅/伤害数字。
- 图鉴增加搜索、类型、门派、费用筛选。
- 新增 settings/gallery/main smoke，共 153 项规则测试 + 11 个 UI/场景 smoke。
- 新增残局试炼入口与 `start_trial` 引擎开局；25 个试炼按固定手牌/场面/修为进入战斗。
- 卡图：来自现有 Web 版导出，发布前请确认素材授权。


## PC / Windows

- 导出预设：`Windows Desktop`
- 本地构建：`godot/build/pc/jiuxiao-lingce.exe`
- 打包：`九霄灵策-PC-v3.1-win64.zip`
- CI：`.github/workflows/godot-pc.yml`
- 鼠标悬停卡牌查看效果；点「详」打开完整效果。
