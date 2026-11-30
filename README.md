# 九霄灵策

东方神话卡牌项目，当前是双轨开发：

- **Web 修复版**：完整可玩，作为规则/测试参考。发布文件：`九霄灵策 · 东方神话卡牌（修复版）.html`
- **Godot 重建版**：新主线，手机 + Web 优先。工程：`godot/`

## 快速开始

```bash
npm install
npm run build:check   # Web 发布物与源码一致
npm run smoke         # Web 启动/一回合冒烟
npm test              # 17 项 Playwright 回归

# Godot（需要 Godot 4.7.x）
GODOT_BIN=/path/to/godot npm run godot:test
```

## 文档

- [项目规则](AGENTS.md)
- [一页 GDD](docs/gdd.md)
- [时点/连锁契约](docs/timing.md)
- [Godot 迁移记录](docs/godot-migration.md)
- [Godot 工程说明](godot/README.md)
- [云端构建与云电脑](docs/cloud-build.md)
- [Web 修复说明](修复说明.md)
