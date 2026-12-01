# assets/vfx —— 战斗特效贴图（可选）

特效层 `scripts/ui/battle_vfx.gd` 是**程序化自绘**的：光环是 `Line2D`、刀光是
`Polygon2D`、卡影是 `Polygon2D + Line2D`、粒子贴图缺失时会用
`Image.create()` 现场生成 24×24 径向柔光点。所以本目录**不是必需资源**，
删掉整套 PNG/SVG 游戏也能跑，只是粒子少了点细节。

**v2（破盾碎片 / 攻击朝向 / 召唤光柱 / 卡影拖尾）没有新增二进制资源**：
碎片亮边、光柱三层多边形、刀光的内层残月与刀尖、卡影拖尾/残影全部是
`Line2D` / `Polygon2D` 现画；只有粒子的两张贴图仍然走本目录（可选）。

## 文件

| 文件 | 尺寸 | 用途 |
|---|---|---|
| `soft_dot.svg` | 64×64 | 粒子基础贴图：柔光圆点（召唤金尘、受击火星、破盾碎屑兜底） |
| `spark.svg` | 48×48 | 火花贴图：四角星，刀光 / 暴击的爆发粒子优先使用它 |

## 加载规则（见 battle_vfx.gd 顶部 `DOT_TEX_PATH` / `SPARK_TEX_PATH`）

1. `ResourceLoader.exists(path)` 为真且 `load()` 返回 `Texture2D` → 用磁盘贴图；
2. 导入失败、文件被删、无导入缓存 → 自动退回运行时生成的柔光点，**不会报错、不会崩**；
3. 贴图只在第一次用到粒子时加载一次，之后缓存在 `_dot_tex` / `_spark_tex`。

## 改图约定

- 保持**白色 + 透明度**，颜色由 `CPUParticles2D.color` 调制（金 `#e8c574`、青
  `#7fd9d2`、受伤红 `#ff8b7a` 等都靠它染）。直接把贴图做成金色会导致颜色叠黑。
- 正方形画布、图案居中、四周留透明边，避免粒子边缘被裁切。
- SVG 里必须写 `width` / `height`（px）+ `viewBox`，Godot 4 的 thorvg 导入器按它
  决定位图尺寸；不要用外部 `href`、滤镜或 script。
- 改完跑一次 `godot --headless --path . --import` 让 `.import` 缓存更新。

## 新增贴图

在 `battle_vfx.gd` 顶部加常量路径，并在 `_dot_texture()` / `_burst_texture()`
里加一条“磁盘优先、自绘兜底”的分支即可；不要把贴图路径散落在特效函数里。
