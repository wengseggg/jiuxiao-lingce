# 时点与连锁契约

这份文档是规则与代码之间的契约。改规则时先改这里，再改实现（Web `src/game.inline.js` / Godot `godot/scripts/core/`），最后补回归用例。

> Godot 重建期：Godot 是新的主实现；Web 版是行为参考。Godot 战斗引擎 V0 目前只实现抽牌、修为、召唤、攻击、守御、疲劳和简单 AI，术法/符阵/遗响/连锁仍待移植。

## 0. 不变量

- 灵兽区最多 5，符阵区最多 3，异象 1，秘境 1，手牌上限 8。
- 主卡组 30 张；同名普通卡最多 2，本命卡同名最多 1。
- 命火初始 30；修为上限 1→10；疲劳伤害逐次递增。
- 任何“自动处理”都必须留下日志或可见提示。
- 客机不维护真实规则状态；房主是唯一权威。

## 1. 回合状态机

`startGame` → 起手抽牌 → `runMulligan` → `beginTurn(firstSide)`。

`beginTurn(side)` 的顺序：

1. `state.turn = side`，`busy = true`。
2. 修为上限 +1（最多 10）；“灵脉压制”只扣本回合 `mana`，不永久扣 `maxMana`。
3. `mana = maxMana - 本回合压制 + bonusMana`。
4. 重置 `powerUsed / normalUsed / heroAttacked / spellsThisTurn / extraSummonsThisTurn / trapsResolvedThisTurn / cardsPlayedThisTurn`。
5. 重置己方灵兽的 `exhausted / justSummoned / trapTokenUsed / usedAbilities`。
6. 抽 1 张；抽牌可能触发疲劳或手牌上限销毁。
7. 玩家回合 `busy = false`；AI 回合进入 `aiTurn()`。
8. 客机不执行 `beginTurn`，由快照重建后同步计时器。

## 2. 出牌时点

`canPlayCard` 先检查：回合、费用、灵兽区/符阵区、献祭数量、特殊条件。`executeCard` 再扣费、离手、写日志、进入对应分支。

- **灵兽**：献祭 → 离手 → `summonMinion` → 召唤响应窗口 → 登场效果。
- **符阵**：扣费 → 离手 → 放入 `traps`（记录 `setTurn`）→ 盖放触发。
- **法宝**：扣费 → 离手 → 替换旧法宝 → 进入法宝区。
- **异象**：扣费 → 离手 → 替换旧异象 → 领域生效。
- **术法**：扣费 → 离手 → 进入冥府 → `castSpellResolve` 开连锁 → 逆序结算 → 被无效则不结算。

召唤/术法事件必须带 `event.side = 发动者`。响应类符阵只在 `event.side !== 自己` 时进入连锁。

## 3. 攻击时点

`getAttackTargets(attacker)` 决定合法目标：

- 对手有守御：只能打守御灵兽，不能打命火/其他灵兽/法宝。
- 无守御：可打灵兽、命火、法宝。
- 突进：召唤当回合只能打灵兽；冲锋可打任意合法目标。
- 扰魔：不能被敌方术法指定；不阻挡攻击。

`performAttack` 顺序：宣言 → 攻击时点连锁 → 结算伤害 → 破坏/遗响 → 耐久/胜负检查。法宝攻击同样受守御约束。

## 4. 连锁

- 速度：术法 1，符阵 2，反击符阵 3。
- 后发先至：`runChain` 逆序结算。
- 同一张卡在一组连锁中只能发动 1 次。
- `getChainOptions(side, event, links)` 只返回该方合法响应；己方行动不触发己方“响应攻击/召唤”符阵。
- 玩家窗口 `openChainPrompt` 遇到未完成的 `ui.choice`（发现/检索）时必须等待，不能覆盖弹窗。
- 连锁结算中 `state.inChainResolution = true`；结算完必须复位。
- 被无效的链节不执行效果，但已支付的费用/已离手的牌按原规则处理。

## 5. 遗响 / 发现 / 墓地

`destroyMinion`：

1. 灵盾优先抵消一次破坏。
2. 标记 `dead`、移出战场、写入拥有者墓地。
3. 非衍生物触发遗响；遗响可能 `await discoverTop(...)`。
4. 发现/检索从命簿取牌；手牌满 8 时送冥府，不能突破上限。
5. 遗响是异步的：后续攻击的连锁窗口必须排队等待，避免覆盖选择框。

## 6. 联机契约

- 客机连接后发 `hello {heroId, deckId}`；房主等待短暂时间后用客机选择建局。
- 客机发 `cmd`：`play / attack / power / ability / end`；目标带本地 `side`。
- 房主用 `netHostTarget` 把客机的 `player/enemy` 映射到房主的 `enemy/player`。
- 快照由 `netMakeSnapshot('guest')` 生成，`netApplySnapshot` 按观察者视角重建：
  - 客机的 `player` 永远是本地自己；所有 `board/traps/weapon/field.owner` 都要转换。
  - `maxHp` 必须随快照发送。
  - 日志按客机视角转换“你/对手”，并清理 HTML。
- 客机收到终局快照必须显示结算面板。
- 连接关闭/错误/加入超时必须 `netTeardown()`：清 peer、conn、pending Promise、计时器、状态文字。
- 正式域名不暴露 `window.__DUEL__`；本地/`file://` 才允许测试接口。

## 6.5 卡组编成（Godot 重建版新规则）

- 主卡组 30 张，只能由以下三类组成：
  1. 当前角色的本命牌（可跨门派）；
  2. 一个任选的非中立门派；
  3. 中立牌。
- 不能混第二个非中立门派；额外卡区最多 10 张，规则相同。
- 同名上限：普通 2，本命 1；卡牌数据 `maxCopies` 显式值时优先。
- 旧 Web 预组混多个门派，Godot 版已重建为 10 套合法预组（2 角色 × 5 门派）。
- 代码：`godot/scripts/core/deck_rules.gd`；编辑器：`godot/scripts/ui/deck_editor.gd`。

## 7. 已知未完成

- **M14**：法宝攻击、秘境召唤、激活技期间的 `busy` 保护未全部补齐；Esc 已不会关闭 `closable:false` 弹窗。
- **L6**：8 张手牌的重叠布局未调整。
- **L7**：我方灵兽格 I→V 镜像未改（可能是有意设计）。
- **L11/L13**：战报统计口径未统一。
- **L12**：标签页切回后的特效队列未清理。
- **L14**：157 张占位卡图未补。

## 8. 改规则流程

1. 改本文件，写清时点、归属、失败分支。
2. 在 `tests/regression.md` 加一条可复现用例。
3. 改 `src/game.inline.js`，只做最小改动。
4. `python3 tools/build.py && npm run smoke && npm test`。
5. 在 `docs/evidence/` 留截图或日志。
