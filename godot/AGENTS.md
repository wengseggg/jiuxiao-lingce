# 九霄灵策 · 项目规则（轻量工作室）

这是一个双轨卡牌项目：Web 修复版（规则参考）与 Godot 4 重建版（新主线）。先读：

1. `docs/gdd.md` — 一页设计目标
2. `docs/timing.md` — 时点 / 连锁 / 联机契约
3. `docs/workflow.md` — 三角色流程
4. `tests/regression.md` — 45 项缺陷回归清单
5. `godot/README.md`、`docs/godot-migration.md` — Godot 重建状态
6. `docs/cloud-build.md` — 云端/云电脑与账号付费边界

## 唯一可信路径

| 用途 | 路径 |
|---|---|
| 原始导出页（只读） | `source/九霄灵策 · 东方神话卡牌.html` |
| 游戏脚本源（可改） | `src/game.inline.js` |
| 修复样式（可改） | `src/fix.css` |
| 构建脚本 | `tools/build.py` |
| 发布物（不要手改） | `九霄灵策 · 东方神话卡牌（修复版）.html` |
| 缺陷报告与证据（只读） | `bug-report/jiuxiao-lingce-bug-report/` |
| Godot 重建工程 | `godot/` |
| Godot 数据（导出快照） | `godot/data/` |
| Godot 卡组规则/编辑器 | `godot/scripts/core/deck_rules.gd`、`godot/scripts/ui/deck_editor.gd` |
| 旧测试草稿（非权威） | `testenv/` |

`work-inline.css`、`testenv/` 是历史草稿；不要从它们构建。

## 构建与测试

```bash
npm install              # 首次
npm run build            # 重新生成发布 HTML
npm run build:check      # 只检查发布物是否与源一致
npm run smoke            # 启动 + 一局 AI 回合冒烟
npm test                 # 17 项 Playwright 回归
npm run check            # build:check + smoke + test
npm run godot:test       # Godot 规则 + 编辑器 headless 测试
npm run godot:build-presets
```

发布 HTML 约 23MB。**不要**用 `cat` 整读 `src/game.inline.js`；用 `grep` 定位函数，再用带 offset 的 `read` 看上下文。

## 修改规则

1. **Web 轨只改 `src/game.inline.js` 和 `src/fix.css`**，然后 `npm run build`；**Godot 轨改 `godot/scripts/`、`godot/scenes/`、`godot/data/`**。
2. **不要手改发布 HTML**；不要改 `source/` 原始文件。
3. 用函数名做锚点，不用行号；行号会随修改漂移。
4. 一次只做一个可验证的改动，不做顺手重构。
5. 保持卡图 base64 数据完整；不要重新生成或删除 `CARD_IMAGES`。
6. 修改规则前先改 `docs/timing.md`，再改代码。
7. 改完必须补/更新 `tests/regression.md` 的对应行。
8. 大改（战斗引擎/联机协议/拆分模块）先写 ADR，不要直接动。
9. 删除/覆盖用户文件前先确认；导出用 `python3 tools/build.py --export`。
10. 正式域名不暴露 `window.__DUEL__`；测试只在 `file://` / localhost 使用。
11. Godot 规则改动先改 `docs/timing.md`，再改 `godot/scripts/core/`。
12. `godot/data/presets.json` 由 `godot/tools/build_presets.py` 生成，不手改。
13. Godot 卡组规则：本命牌 + 任选一个非中立门派 + 中立牌；额外卡区同规则。

## 三个辅助角色

主代理负责实现与最终决策。需要时按 `docs/workflow.md` 启动：

- **设计/规则审查**：只读，产出时点、边界、验收标准。
- **QA**：只读代码，可写测试，产出复现步骤、截图、严重级别。
- **代码审查**：只读 diff，重点看竞态、阵营映射、弹窗清理、边界与转义。

不要开 49 个代理；不要多个代理同时改同一个 `game.inline.js`。

## 缺陷分级

- **C**：玩不下去 / 软锁 / 联机不可用。
- **H**：主功能明显坏掉或严重误导。
- **M**：特定场面、规则不一致、联机细节。
- **L**：文案、体验、无障碍、内容完整度。

修复顺序：C → H → M → L。C/H 必须有回归用例；M 尽量有。

## 完成定义（DoD）

一次改动只有同时满足以下条件才算完成：

- [ ] `python3 tools/build.py --check` 通过
- [ ] `npm run smoke` 通过，无 `pageerror`
- [ ] `npm test` 全绿
- [ ] `tests/regression.md` 对应项已更新
- [ ] 规则改动同步了 `docs/timing.md`
- [ ] 有截图/日志（复杂修复放 `docs/evidence/`）
- [ ] 没有手改发布 HTML
- [ ] 发布物 SHA-256 已记录（如导出）
- [ ] Godot 改动：`npm run godot:test` 通过（153 项 + 编辑器/战斗/设置/图鉴/试炼/主界面/手牌诱发/法术/灵兽/收尾卡/主场景 smoke）

## 当前基线

- Web 修复版 SHA-256：`7a792695de8e28b9e5f88fd7529ba8d52ddc882cddc41fbd951f526a756ad86d`
- 45 项报告中：38 项已修，M14 部分（Esc 已修、忙锁未补），L6/L7/L11/L12/L13/L14 未动。
- Godot 4.7.2：Web 式主界面、单门派卡组规则、卡组编辑器卡图网格、设置页、25 关残局试炼入口、战斗引擎/界面 V1 已完成（部分主动/反应效果待补）；`godot:test` 153 项 + 编辑器/战斗/设置/图鉴/试炼/主界面/手牌诱发/法术/灵兽/收尾卡/主场景 smoke 通过；Web 构建已产出并在手机浏览器验证；Android APK 已通过 GitHub Actions 构建并在手机上安装验证。
- Godot 迁移状态见 `docs/godot-migration.md`。

## 当前不做

- Godot 功能对齐前，不替换现有 Web 版；Web 只修 C/H，新功能进 Godot。
- 不在没有回归基线时重写战斗引擎。
- 不为“用上 75 个技能”而增加文档。
- 不补 157 张占位卡图（单独内容排期）。
- 联机后置：先把单机战斗和卡组编辑器做稳。
