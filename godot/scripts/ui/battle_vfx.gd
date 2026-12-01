class_name BattleVfx
extends Control

## 战斗特效层 v2（Godot 4.7 · GL Compatibility · 手机优先）。
##
## 职责
## - 唯一入口：play(kind, global_pos, data = {})
## - 对象池：跳字 / 光环、符文 / 光柱 / 粒子 / 刀光 / 碎片 / 卡影，
##   整局对局的热路径上不再 new 节点
## - 全体发射器共享的粒子硬上限（80；精简模式 40）
## - 连续重特效 / 掉帧时自动降级（v2），不改 set_low_spec 状态，只削装饰层
## - 空闲时 process 自动关闭，进入特效时才打开
##
## 刻意与布局解耦：调用方传 viewport/global 坐标，管理器自己换算到本地空间。
## 它不读写 battle_screen.gd、战斗引擎或任何 data。接入配方见 docs/vfx.md。
##
## v2 增量：破盾碎片分阶段炸开（环上起爆 + 重力弧线 + 亮边）、攻击朝向解析
## （Vector2 / 数值 dir / angle / from 四种来源）、召唤五层结构（双环 + 反向双符文
## + 光柱 + 双段粒子 + 名字）、卡影拖尾与残影、AutoDegrade 性能保护。

signal effect_played(kind: String, global_pos: Vector2)
signal idle

## 粒子硬上限（所有发射器合计），手机安全线。
const MAX_PARTICLES := 80
## 精简模式预算，正好是硬上限的一半。
const LOW_SPEC_PARTICLES := 40
## 精简模式下粒子/层数缩放。
const LOW_SPEC_SCALE := 0.55
## 同时存活的特效数量上限。
const MAX_ACTIVE := 28
const LOW_SPEC_ACTIVE := 12
## 层级：压在战场之上、选择/换牌/详情弹层（900/1000/1100）之下。
const Z_LAYER := 700
## 性能保护（v2）：连续重特效 / 掉帧时自动降级。
## 掉帧判定：平滑帧率低于 AUTO_DEGRADE_FPS 进入降级，高于 AUTO_RECOVER_FPS 恢复。
const AUTO_DEGRADE_FPS := 42.0
const AUTO_RECOVER_FPS := 55.0
## 窗口内重特效（粒子/光柱/卡影）数量达到上限时，本批特效降级。
const HEAVY_WINDOW := 1.2
const HEAVY_LIMIT := 8
const LOW_SPEC_HEAVY_LIMIT := 5
## 降级时粒子的二次缩放（在精简模式缩放之上叠加）。
const DEGRADE_SCALE := 0.5
## 每种池的容量上限；池满时丢弃新特效而不是无限增长。
const POOL_CAPS := {
	"float": 18,
	"ring": 10,
	"rune": 4,
	"beam": 4,
	"burst": 10,
	"shard": 14,
	"slash": 6,
	"card": 5
}
const SettingsScreenScript := preload("res://scripts/ui/settings_screen.gd")

const INK := Color("#071116")
const GOLD := Color("#e8c574")
const GOLD_DIM := Color("#b8944a")
const TEAL := Color("#2f7f7a")
const DAMAGE_COLOR := Color("#ff8b7a")
const HEAL_COLOR := Color("#8fe2a8")
const SHIELD_COLOR := Color("#7fd9d2")
const CRIT_COLOR := Color("#ffd166")

## 可选美术资源：存在就用，缺失/未导入就退回运行时自绘图。
const DOT_TEX_PATH := "res://assets/vfx/soft_dot.svg"
const SPARK_TEX_PATH := "res://assets/vfx/spark.svg"

var _enabled := true
var _low_spec := false
## 手机（OS.has_feature("mobile")）默认走精简模式；测试/桌面可关掉。
var _auto_low_spec := true
var _follow_settings := true
var _settings_animations := true
var _idle_announced := true

# 性能保护状态（v2）
var _auto_degrade := true
var _degraded := false
var _fps_avg := 60.0
var _heavy_stamps: Array = []
var _degrade_hits := 0

var _active: Array = []
var _pools: Dictionary = {}
var _node_particles: Dictionary = {}
var _node_tweens: Dictionary = {}
var _live_particles := 0

var _dot_tex: Texture2D
var _spark_tex: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = Z_LAYER
	set_process(false)
	var parent := get_parent()
	if parent is Control and not (parent is Container):
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh_settings()
	if _auto_low_spec and OS.has_feature("mobile"):
		set_low_spec(true)

# ---------------------------------------------------------------- public API

## 唯一的播放入口。
## kind: damage / heal / crit / hit / summon / attack / slash /
##       shield_break / card_play
## global_pos: 与 battle_screen 同一套坐标（1280x720 设计分辨率下的 global 坐标）。
## data: 见 docs/vfx.md；常用 value/text/color/crit/from/dir/float/ring/burst。
func play(kind: String, global_pos: Vector2, data: Dictionary = {}) -> void:
	if not _enabled or not _animations_allowed():
		return
	if not is_inside_tree():
		return
	if _active.size() >= _active_cap():
		return
	var local := _to_local(global_pos)
	match String(kind):
		"damage", "hit":
			_play_damage(local, data)
		"crit":
			var crit_data := data.duplicate()
			crit_data["crit"] = true
			_play_damage(local, crit_data)
		"heal":
			var heal_data := data.duplicate()
			heal_data["heal"] = true
			_play_damage(local, heal_data)
		"summon":
			_play_summon(local, data)
		"attack", "slash":
			_play_attack(local, data)
		"shield_break":
			_play_shield_break(local, data)
		"card_play":
			_play_card_play(local, data)
		_:
			push_warning("BattleVfx.play: 未知特效 kind='%s'" % String(kind))
			return
	effect_played.emit(String(kind), global_pos)

func set_low_spec(on: bool) -> void:
	if _low_spec == on:
		return
	_low_spec = on
	if on:
		# 立即回收重特效，避免切换瞬间还残留一堆粒子。
		var doomed: Array = []
		for entry in _active.duplicate():
			if bool(entry.get("heavy", false)):
				doomed.append(entry.get("node"))
		for node in doomed:
			if node != null and is_instance_valid(node):
				_finish(node, "")
	_update_idle()

func is_low_spec() -> bool:
	return _low_spec

func set_auto_low_spec(on: bool) -> void:
	_auto_low_spec = on

func set_enabled(on: bool) -> void:
	_enabled = on
	if not on:
		clear_all()

func is_enabled() -> bool:
	return _enabled

## 是否跟随「设置 → 动画」开关。测试里建议 set_follow_settings(false)。
func set_follow_settings(on: bool) -> void:
	_follow_settings = on
	if on:
		refresh_settings()
	else:
		_settings_animations = true

func refresh_settings() -> void:
	if not _follow_settings:
		return
	_settings_animations = SettingsScreenScript.animations_enabled()

func is_idle() -> bool:
	return _active.is_empty()

func active_count() -> int:
	return _active.size()

func live_particles() -> int:
	return _live_particles

func particle_budget() -> int:
	return LOW_SPEC_PARTICLES if _low_spec else MAX_PARTICLES

# ------------------------------------------------- v2 性能保护（AutoDegrade）

## 当前是否处于自动降级。降级不动 set_low_spec 状态，只是本批特效少装饰/少粒子。
func is_auto_degraded() -> bool:
	return _should_degrade()

## 关掉自动降级（例如桌面端想固定全特效）；测试里也可用来隔离性能逻辑。
func set_auto_degrade(on: bool) -> void:
	_auto_degrade = on
	if not on:
		_degraded = false

## 清空帧率/重特效窗口状态，让保护重新从“健康”开始。
func reset_perf_guard() -> void:
	_degraded = false
	_fps_avg = 60.0
	_heavy_stamps.clear()

## 调试/冒烟测试用的快照，不要当成业务接口。
func stats() -> Dictionary:
	var pool_sizes := {}
	for key in _pools.keys():
		var pool: Array = _pools[key]
		pool_sizes[key] = pool.size()
	return {
		"active": _active.size(),
		"live_particles": _live_particles,
		"budget": particle_budget(),
		"low_spec": _low_spec,
		"degraded": _should_degrade(),
		"fps": snappedf(_fps_avg, 0.1),
		"heavy_window": _heavy_stamps.size(),
		"degrade_hits": _degrade_hits,
		"enabled": _enabled,
		"processing": is_processing(),
		"pools": pool_sizes
	}

## 重开/离开战斗时清场：特效全部回收，池保留复用。
func clear_all() -> void:
	for entry in _active.duplicate():
		var node: Variant = entry.get("node")
		if node != null and is_instance_valid(node):
			_hide_effect(node)
	_active.clear()
	_node_particles.clear()
	_live_particles = 0
	for key in _node_tweens.keys():
		var raw: Variant = _node_tweens[key]
		if raw is Tween:
			var tw: Tween = raw
			tw.kill()
	_node_tweens.clear()
	for pool in _pools.values():
		var nodes: Array = pool
		for node in nodes:
			if node != null and is_instance_valid(node):
				_hide_effect(node)
	_update_idle()

# ---------------------------------------------------------------- effect impl

func _play_damage(local: Vector2, data: Dictionary) -> void:
	var heal := bool(data.get("heal", false))
	var crit := bool(data.get("crit", false))
	var amount := float(data.get("value", data.get("amount", 0.0)))
	if heal and amount < 0.0:
		amount = absf(amount)
	var color := HEAL_COLOR if heal else DAMAGE_COLOR
	if crit:
		color = CRIT_COLOR
	color = _data_color(data, color)

	var text := String(data.get("text", ""))
	if text.is_empty() and absf(amount) >= 0.5:
		text = ("+%d" if heal else "-%d") % int(round(absf(amount)))

	if bool(data.get("float", true)) and not text.is_empty():
		var font_size := 32 if crit else 24
		var rise := 34.0 if crit else 26.0
		_float_text(text, color, local + Vector2(0.0, -8.0), font_size, 0.68 if crit else 0.55, rise)
	if bool(data.get("ring", true)):
		_ring_effect(local, color, 42.0 if crit else 30.0, 0.34, crit)
		if crit and not _light_mode():
			_ring_effect(local, GOLD, 24.0, 0.26, false)
	if bool(data.get("burst", true)):
		_burst_effect(local, 22 if crit else 12, color, 175.0 if crit else 120.0, 0.42, 140.0)

func _play_summon(local: Vector2, data: Dictionary) -> void:
	var color := _data_color(data, GOLD)
	var light := _light_mode()
	var duration := 0.62 if light else 0.9
	# 层次 1：中心金环（最宽，打底）
	_ring_effect(local, GOLD, 58.0, duration * 1.05, false)
	# 层次 2：内青环 + 内外反向双符文
	if not light:
		_ring_effect(local, TEAL, 36.0, duration * 0.82, false)
		_rune_effect(local, GOLD, duration, 1.0)
		_rune_effect(local, GOLD_DIM, duration * 0.88, -1.0)
	# 层次 3：上升光柱
	if not light:
		_beam_effect(local, color, duration * 1.05)
	# 层次 4：上升金尘 + 顶端收束
	_burst_effect(local + Vector2(0.0, 8.0), 26, color, 130.0, 0.85, -90.0)
	if not light:
		_burst_effect(local + Vector2(0.0, -50.0), 12, GOLD, 90.0, 0.55, -15.0)
	# 层次 5：名字跳字
	var banner := String(data.get("text", ""))
	if not banner.is_empty():
		_float_text(banner, color, local + Vector2(0.0, -54.0), 20, 0.9, 16.0)

func _play_attack(local: Vector2, data: Dictionary) -> void:
	var color := _data_color(data, GOLD)
	var light := _light_mode()
	var aim := _resolve_attack_aim(local, data)
	var angle: float = aim["angle"]
	var sweep: float = aim["sweep"]
	var duration := 0.24 if light else 0.32
	_slash_effect(local, color, angle, duration, sweep)
	var tip := local + Vector2(cos(angle), sin(angle)) * 42.0
	_burst_effect(tip, 10, color, 160.0, 0.3, 80.0)
	if not light:
		_ring_effect(tip, color, 24.0, 0.22, false)

## 攻击朝向解析，优先级：from(Vector2 起点) > dir > angle > 默认向上。
## dir 支持 Vector2（朝向向量）和数值（>0 从左往右砍，<0 从右往左砍）——
## battle_screen 目前传的是 {"dir": 1.0} / {"dir": -1.0}。
func _resolve_attack_aim(local: Vector2, data: Dictionary) -> Dictionary:
	var raw_from: Variant = data.get("from", null)
	if raw_from is Vector2:
		var from_global: Vector2 = raw_from
		var from_local := _to_local(from_global)
		var delta := local - from_local
		if delta.length_squared() > 64.0:
			return {"angle": delta.angle(), "sweep": 1.0}
	var raw_dir: Variant = data.get("dir", null)
	if raw_dir is Vector2:
		var dir_vec: Vector2 = raw_dir
		if dir_vec.length_squared() > 0.0001:
			return {"angle": dir_vec.angle(), "sweep": 1.0}
	if typeof(raw_dir) == TYPE_FLOAT or typeof(raw_dir) == TYPE_INT:
		if float(raw_dir) < 0.0:
			return {"angle": PI, "sweep": -1.0}
		return {"angle": 0.0, "sweep": 1.0}
	if data.has("angle"):
		return {"angle": deg_to_rad(float(data["angle"])), "sweep": 1.0}
	# 默认：战斗页上下对置，刀光向上（从玩家区砍向对方区）。
	return {"angle": -PI * 0.5, "sweep": 1.0}

func _play_shield_break(local: Vector2, data: Dictionary) -> void:
	var color := _data_color(data, SHIELD_COLOR)
	var light := _light_mode()
	# 阶段 1：护盾本体高亮（两圈），随后炸开
	_ring_effect(local, SHIELD_COLOR, 40.0, 0.24, false)
	if not light:
		_ring_effect(local, GOLD, 33.0, 0.3, false)
	var shards := 4 if light else 6
	if not _low_spec and not light:
		shards = 8
	var start_radius := 30.0
	var i := 0
	while i < shards:
		var ang := TAU * float(i) / float(shards) + 0.2
		var start := local + Vector2(cos(ang), sin(ang)) * start_radius
		_shard_effect(start, color, ang, 0.42, 0.05)
		i += 1
	# 阶段 2：粉尘 + 金色碎屑（低配/降级只留碎片本体）
	if not light:
		_burst_effect(local, 16, color, 200.0, 0.45, 260.0)
		_burst_effect(local, 8, GOLD, 90.0, 0.5, 40.0)
	var banner := String(data.get("text", "破"))
	if not banner.is_empty():
		_float_text(banner, GOLD, local + Vector2(0.0, -26.0), 24, 0.5, 22.0)

func _play_card_play(local: Vector2, data: Dictionary) -> void:
	var light := _light_mode()
	var card := _acquire("card") as Node2D
	if card == null:
		return
	var start := local + Vector2(0.0, 104.0)
	var raw_from: Variant = data.get("from", null)
	if raw_from is Vector2:
		var from_global: Vector2 = raw_from
		start = _to_local(from_global)
	var duration := 0.22 if light else 0.28
	card.position = start
	card.rotation = 0.0
	card.scale = Vector2.ONE * (1.0 if light else 1.16)
	card.modulate = Color(1, 1, 1, 1)
	var body := card.get_child(0) as CanvasItem
	if body != null:
		body.visible = true
	var border := card.get_child(1) as Line2D
	if border != null:
		border.visible = true
		border.default_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.95)
	var glyph := card.get_child(2) as CanvasItem
	if glyph != null:
		glyph.visible = true
	var trail := card.get_child(3) as Line2D
	if trail != null:
		trail.visible = not light
		if trail.visible:
			# 短拖尾：从卡牌往“来向”拖 52px，跟随卡牌移动，不会越过落点。
			var motion := local - start
			if motion.length_squared() < 1.0:
				motion = Vector2(0.0, -1.0)
			trail.points = PackedVector2Array([Vector2.ZERO, -motion.normalized() * 52.0])
			trail.width = 3.0
			trail.default_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
			trail.scale = Vector2(1.0, 1.0)
			trail.modulate = Color(1, 1, 1, 1)
	_register(card, "card", duration + 0.3, true)
	var tw := create_tween()
	_track_tween(card, tw)
	tw.set_parallel(true)
	tw.tween_property(card, "position", local, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE * 0.86, duration + 0.08)
	tw.tween_property(card, "rotation", 0.06, duration)
	tw.tween_property(card, "modulate:a", 0.0, duration * 0.55).set_delay(duration * 0.45)
	if trail != null and trail.visible:
		tw.tween_property(trail, "scale", Vector2(1.0, 0.3), duration * 0.8)
		tw.tween_property(trail, "modulate:a", 0.0, duration)
	tw.chain().tween_callback(_finish.bind(card, "card"))
	# 落点光环 + 两段残影（低配/降级时省略）
	_ring_effect(local, GOLD, 30.0, 0.32, false)
	if not light:
		_card_ghost(start, local, 0.35, duration, 0.30)
		_card_ghost(start, local, 0.7, duration, 0.18)

## 卡影残影：沿 from->to 的路径在不同进度上留两张低透明度金边剪影。
func _card_ghost(from_pos: Vector2, to_pos: Vector2, progress: float, duration: float, alpha: float) -> void:
	var ghost := _acquire("card") as Node2D
	if ghost == null:
		return
	var glyph := ghost.get_child(2) as CanvasItem
	if glyph != null:
		glyph.visible = false
	var trail := ghost.get_child(3) as CanvasItem
	if trail != null:
		trail.visible = false
	var start := from_pos.lerp(to_pos, clampf(progress, 0.05, 0.92))
	ghost.position = start
	ghost.rotation = 0.04
	ghost.scale = Vector2.ONE * 1.06
	ghost.modulate = Color(1.0, 0.92, 0.74, alpha)
	_register(ghost, "card", duration + 0.2, false)
	var tw := create_tween()
	_track_tween(ghost, tw)
	tw.set_parallel(true)
	tw.tween_property(ghost, "position", to_pos, duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", Vector2.ONE * 0.88, duration * 0.5)
	tw.tween_property(ghost, "modulate:a", 0.0, duration * 0.45)
	tw.chain().tween_callback(_finish.bind(ghost, "card"))

# ---------------------------------------------------------------- primitives

func _float_text(text: String, color: Color, local: Vector2, font_size: int, duration: float, rise: float) -> void:
	var label := _acquire("float") as Label
	if label == null:
		return
	var size_px := font_size
	if _low_spec:
		size_px = int(round(float(size_px) * 0.85))
	label.text = text
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(INK.r, INK.g, INK.b, 0.95))
	label.add_theme_constant_override("outline_size", 5 if size_px >= 24 else 4)
	label.modulate = Color(1, 1, 1, 1)
	label.size = Vector2(240, 52)
	label.pivot_offset = label.size * 0.5
	label.position = local - label.size * 0.5
	label.scale = Vector2(0.72, 0.72)
	label.rotation = 0.0
	_register(label, "float", duration + 0.3, false)
	var tw := create_tween()
	_track_tween(label, tw)
	tw.set_parallel(true)
	tw.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "position:y", label.position.y - rise, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, duration * 0.55).set_delay(duration * 0.45)
	tw.chain().tween_callback(_finish.bind(label, "float"))

func _ring_effect(local: Vector2, color: Color, radius: float, duration: float, heavy: bool) -> void:
	var ring := _acquire("ring") as Line2D
	if ring == null:
		return
	var segments := 20 if _low_spec else 32
	ring.points = _circle_points(radius, segments)
	ring.width = 2.0 if _low_spec else 2.5
	ring.default_color = Color(color.r, color.g, color.b, 0.85)
	ring.position = local
	ring.rotation = 0.0
	ring.scale = Vector2(0.35, 0.35)
	ring.modulate = Color(1, 1, 1, 1)
	_register(ring, "ring", duration + 0.2, heavy)
	var tw := create_tween()
	_track_tween(ring, tw)
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE * 1.5, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(_finish.bind(ring, "ring"))

func _rune_effect(local: Vector2, color: Color, duration: float, spin: float = 1.0) -> void:
	var rune := _acquire("rune") as Node2D
	if rune == null:
		return
	for child in rune.get_children():
		if child is Line2D:
			var line := child as Line2D
			line.default_color = Color(color.r, color.g, color.b, 0.7)
	rune.position = local
	rune.rotation = 0.0
	rune.scale = Vector2(0.5, 0.5)
	rune.modulate = Color(1, 1, 1, 1)
	_register(rune, "rune", duration + 0.25, false)
	var tw := create_tween()
	_track_tween(rune, tw)
	tw.set_parallel(true)
	# spin 符号决定顺/逆时针；内外双符文用相反符号叠出层次。
	tw.tween_property(rune, "rotation", TAU * 0.32 * spin, duration)
	tw.tween_property(rune, "scale", Vector2.ONE * 1.35, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rune, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(_finish.bind(rune, "rune"))

## 召唤光柱：三层多边形（外辉/柱身/内芯）+ 两侧亮边，从地面向上抽起再淡出。
func _beam_effect(local: Vector2, color: Color, duration: float) -> void:
	var beam := _acquire("beam") as Node2D
	if beam == null:
		return
	var glow := beam.get_child(0) as Polygon2D
	if glow != null:
		glow.color = Color(color.r, color.g, color.b, 0.22)
	var body := beam.get_child(1) as Polygon2D
	if body != null:
		body.color = Color(1.0, 0.95, 0.8, 0.42)
	var edge_left := beam.get_child(2) as Line2D
	if edge_left != null:
		edge_left.default_color = Color(1.0, 1.0, 0.92, 0.6)
	var edge_right := beam.get_child(3) as Line2D
	if edge_right != null:
		edge_right.default_color = Color(1.0, 1.0, 0.92, 0.6)
	beam.position = local + Vector2(0.0, 16.0)
	beam.rotation = 0.0
	beam.scale = Vector2(0.7, 0.2)
	beam.modulate = Color(1, 1, 1, 1)
	_register(beam, "beam", duration + 0.25, true)
	var tw := create_tween()
	_track_tween(beam, tw)
	tw.set_parallel(true)
	tw.tween_property(beam, "scale", Vector2(1.0, 1.0), duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(beam, "modulate:a", 0.0, duration * 0.5).set_delay(duration * 0.5)
	tw.chain().tween_callback(_finish.bind(beam, "beam"))

## 刀光：主新月 + 亮芯 + 内层残月 + 刀尖楔形；sweep 的正负决定扫动方向。
func _slash_effect(local: Vector2, color: Color, angle: float, duration: float, sweep: float) -> void:
	var slash := _acquire("slash") as Node2D
	if slash == null:
		return
	var light := _light_mode()
	var body := slash.get_child(0) as Polygon2D
	if body != null:
		body.color = Color(color.r, color.g, color.b, 0.82)
	var core := slash.get_child(1) as Line2D
	if core != null:
		core.default_color = Color(1.0, 0.98, 0.9, 0.95)
		core.width = 1.6 if light else 2.2
	var inner := slash.get_child(2) as Polygon2D
	if inner != null:
		inner.visible = not light
		inner.color = Color(1.0, 0.94, 0.78, 0.34)
		inner.rotation = -sweep * 0.6
		inner.modulate = Color(1, 1, 1, 1)
	var tip := slash.get_child(3) as Polygon2D
	if tip != null:
		tip.visible = not light
		tip.color = Color(color.r, color.g, color.b, 0.9)
		tip.position = Vector2(72.0, 0.0)
		tip.rotation = 0.0
		tip.scale = Vector2(0.2, 0.2)
		tip.modulate = Color(1, 1, 1, 1)
	slash.position = local
	slash.rotation = angle - sweep * 0.45
	slash.scale = Vector2(0.42, 0.52)
	slash.modulate = Color(1, 1, 1, 1)
	_register(slash, "slash", duration + 0.22, false)
	var tw := create_tween()
	_track_tween(slash, tw)
	tw.set_parallel(true)
	tw.tween_property(slash, "rotation", angle + sweep * 0.32, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(slash, "scale", Vector2(1.16, 1.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(slash, "modulate:a", 0.0, duration * 0.65).set_delay(duration * 0.35)
	if inner != null and inner.visible:
		tw.tween_property(inner, "rotation", sweep * 0.2, duration)
	if tip != null and tip.visible:
		tw.tween_property(tip, "scale", Vector2.ONE, duration * 0.5)
		tw.tween_property(tip, "modulate:a", 0.0, duration * 0.5).set_delay(duration * 0.4)
	tw.chain().tween_callback(_finish.bind(slash, "slash"))

## 护盾碎片：从护环位置起爆，带重力弧线、旋转、收缩与亮边。
func _shard_effect(local: Vector2, color: Color, angle: float, duration: float, delay: float) -> void:
	var shard := _acquire("shard") as Node2D
	if shard == null:
		return
	var poly := shard.get_child(0) as Polygon2D
	if poly != null:
		poly.color = Color(color.r, color.g, color.b, 0.92)
	var edge := shard.get_child(1) as Line2D
	if edge != null:
		edge.default_color = Color(1.0, 1.0, 1.0, 0.85)
		edge.width = 1.0 if _low_spec else 1.3
	shard.position = local
	shard.rotation = angle
	shard.scale = Vector2.ONE * (0.9 if _light_mode() else 1.15)
	shard.modulate = Color(1, 1, 1, 1)
	_register(shard, "shard", duration + delay + 0.2, false)
	var dir_vec := Vector2(cos(angle), sin(angle))
	var target := local + dir_vec * 74.0 + Vector2(0.0, 22.0)
	var tw := create_tween()
	_track_tween(shard, tw)
	tw.set_parallel(true)
	tw.tween_property(shard, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(delay)
	tw.tween_property(shard, "rotation", angle + 2.4, duration).set_delay(delay)
	tw.tween_property(shard, "scale", shard.scale * 0.45, duration).set_delay(delay)
	tw.tween_property(shard, "modulate:a", 0.0, duration * 0.75).set_delay(delay + duration * 0.25)
	tw.chain().tween_callback(_finish.bind(shard, "shard"))

func _burst_effect(local: Vector2, want: int, color: Color, speed: float, lifetime: float, gravity_y: float) -> void:
	var count := _take_particle_budget(want)
	if count <= 0:
		return
	var particles := _acquire("burst") as CPUParticles2D
	if particles == null:
		return
	particles.amount = count
	particles.lifetime = lifetime
	particles.explosiveness = 0.92
	particles.initial_velocity_min = speed * 0.35
	particles.initial_velocity_max = speed
	particles.gravity = Vector2(0.0, gravity_y)
	particles.color = color
	particles.texture = _burst_texture()
	particles.position = local
	particles.rotation = 0.0
	particles.scale = Vector2.ONE
	particles.modulate = Color(1, 1, 1, 1)
	# one_shot 发射器靠 emitting 的 false -> true 跳变重新喷发（复用必需）。
	particles.emitting = false
	particles.emitting = true
	_live_particles += count
	_node_particles[particles] = count
	_register(particles, "burst", lifetime + 0.35, true)

# ---------------------------------------------------------------- pools

func _acquire(pool_key: String) -> Node:
	var pool: Array = _pools.get(pool_key, [])
	for node in pool:
		if node == null or not is_instance_valid(node):
			continue
		var reused := node as CanvasItem
		if reused != null and not reused.visible:
			_kill_tween(node)
			reused.visible = true
			return reused
	var cap := int(POOL_CAPS.get(pool_key, 8))
	if pool.size() >= cap:
		return null
	var created := _make(pool_key)
	if created == null:
		return null
	var fresh := created as CanvasItem
	if fresh == null:
		return null
	_kill_tween(created)
	fresh.visible = true
	pool.append(created)
	_pools[pool_key] = pool
	add_child(created)
	return created

func _make(pool_key: String) -> Node:
	match pool_key:
		"float":
			return _make_float()
		"ring":
			return _make_ring()
		"rune":
			return _make_rune()
		"beam":
			return _make_beam()
		"burst":
			return _make_burst()
		"shard":
			return _make_shard()
		"slash":
			return _make_slash()
		"card":
			return _make_card()
	return null

func _make_float() -> Label:
	var label := Label.new()
	label.size = Vector2(240, 52)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 120
	label.add_theme_color_override("font_outline_color", Color(INK.r, INK.g, INK.b, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	return label

func _make_ring() -> Line2D:
	var line := Line2D.new()
	line.points = _circle_points(32.0, 24)
	line.width = 2.0
	line.default_color = GOLD
	line.z_index = 40
	return line

func _make_rune() -> Node2D:
	var root := Node2D.new()
	root.z_index = 60
	var hexagon := Line2D.new()
	hexagon.points = _polygon_points(40.0, 6, 0.0)
	hexagon.width = 2.0
	hexagon.default_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.7)
	root.add_child(hexagon)
	var diamond := Line2D.new()
	diamond.points = _polygon_points(22.0, 4, PI * 0.25)
	diamond.width = 1.5
	diamond.default_color = Color(GOLD_DIM.r, GOLD_DIM.g, GOLD_DIM.b, 0.65)
	root.add_child(diamond)
	return root

func _make_burst() -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.local_coords = false
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 6.0
	particles.direction = Vector2(0.0, -1.0)
	particles.spread = 180.0
	particles.initial_velocity_min = 20.0
	particles.initial_velocity_max = 120.0
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.1
	particles.texture = _dot_texture()
	particles.z_index = 80
	return particles

func _make_shard() -> Node2D:
	var root := Node2D.new()
	root.z_index = 90
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(-4, -10),
		Vector2(6, 0),
		Vector2(-2, 11),
		Vector2(-9, 1),
	])
	poly.color = SHIELD_COLOR
	root.add_child(poly)
	# 亮边：让碎片在深青底上有“玻璃碴”高光
	var edge := Line2D.new()
	edge.points = PackedVector2Array([
		Vector2(-9, 1),
		Vector2(6, 0),
		Vector2(-4, -10),
	])
	edge.width = 1.0
	edge.default_color = Color(1.0, 1.0, 1.0, 0.85)
	root.add_child(edge)
	return root

func _make_slash() -> Node2D:
	var root := Node2D.new()
	root.z_index = 100
	var crescent := Polygon2D.new()
	crescent.polygon = _crescent_points(84.0, 46.0, 0.62)
	crescent.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.8)
	root.add_child(crescent)
	var core := Line2D.new()
	core.points = PackedVector2Array([Vector2(-70, 0), Vector2(70, 0)])
	core.width = 2.2
	core.default_color = Color(1.0, 0.98, 0.9, 0.95)
	root.add_child(core)
	# 内层残月（错位反向，形成双层刀光）
	var inner := Polygon2D.new()
	inner.polygon = _crescent_points(58.0, 34.0, 0.5)
	inner.color = Color(1.0, 0.94, 0.78, 0.34)
	root.add_child(inner)
	# 刀尖楔形
	var tip := Polygon2D.new()
	tip.polygon = PackedVector2Array([
		Vector2(-8, -6),
		Vector2(16, 0),
		Vector2(-8, 6),
	])
	tip.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.9)
	root.add_child(tip)
	return root

## 召唤光柱：外辉 / 柱身 / 内芯三层多边形 + 两侧亮边。
func _make_beam() -> Node2D:
	var root := Node2D.new()
	root.z_index = 70
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([
		Vector2(-30, 0),
		Vector2(30, 0),
		Vector2(42, -180),
		Vector2(-42, -180),
	])
	glow.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.22)
	root.add_child(glow)
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-12, 0),
		Vector2(12, 0),
		Vector2(22, -160),
		Vector2(-22, -160),
	])
	body.color = Color(1.0, 0.95, 0.8, 0.42)
	root.add_child(body)
	var edge_left := Line2D.new()
	edge_left.points = PackedVector2Array([Vector2(-12, 0), Vector2(-22, -160)])
	edge_left.width = 1.5
	edge_left.default_color = Color(1.0, 1.0, 0.92, 0.6)
	root.add_child(edge_left)
	var edge_right := Line2D.new()
	edge_right.points = PackedVector2Array([Vector2(12, 0), Vector2(22, -160)])
	edge_right.width = 1.5
	edge_right.default_color = Color(1.0, 1.0, 0.92, 0.6)
	root.add_child(edge_right)
	return root

func _make_card() -> Node2D:
	var root := Node2D.new()
	root.z_index = 150
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-40, -48),
		Vector2(40, -48),
		Vector2(40, 48),
		Vector2(-40, 48),
	])
	body.color = Color(0.05, 0.15, 0.16, 0.55)
	root.add_child(body)
	var border := Line2D.new()
	border.points = PackedVector2Array([
		Vector2(-40, -48),
		Vector2(40, -48),
		Vector2(40, 48),
		Vector2(-40, 48),
		Vector2(-40, -48),
	])
	border.width = 2.5
	border.default_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.95)
	root.add_child(border)
	var glyph := Line2D.new()
	glyph.points = PackedVector2Array([
		Vector2(0, -18),
		Vector2(16, 0),
		Vector2(0, 18),
		Vector2(-16, 0),
		Vector2(0, -18),
	])
	glyph.width = 1.5
	glyph.default_color = Color(1.0, 0.92, 0.72, 0.8)
	root.add_child(glyph)
	# 拖尾：从卡牌指向落点的金色引导线
	var trail := Line2D.new()
	trail.points = PackedVector2Array([Vector2.ZERO, Vector2(0.0, -104.0)])
	trail.width = 3.0
	trail.default_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	root.add_child(trail)
	return root

# ---------------------------------------------------------------- lifecycle

func _register(node: Node, pool_key: String, lifetime: float, heavy: bool) -> void:
	_active.append({
		"node": node,
		"pool": pool_key,
		"until": _now() + maxf(lifetime, 0.05),
		"heavy": heavy
	})
	if heavy:
		_note_heavy()
	_update_idle()

func _finish(node: Node, _pool_key: String) -> void:
	if node == null or not is_instance_valid(node):
		return
	_hide_effect(node)
	_release_particles(node)
	_forget(node)
	_update_idle()

func _hide_effect(node: Node) -> void:
	# 注意：rotation/scale 在 Node2D 与 Control 上各自实现，CanvasItem 没有，
	# 所以这里分类型复位，避免把管理器写成只认识某一种节点。
	var ci := node as CanvasItem
	if ci != null:
		ci.visible = false
		ci.modulate = Color(1, 1, 1, 1)
	if node is Node2D:
		var n2 := node as Node2D
		n2.rotation = 0.0
		n2.scale = Vector2.ONE
	elif node is Control:
		var ctl := node as Control
		ctl.rotation = 0.0
		ctl.scale = Vector2.ONE
	if node is CPUParticles2D:
		(node as CPUParticles2D).emitting = false

func _release_particles(node: Node) -> void:
	var spent := int(_node_particles.get(node, 0))
	if spent > 0:
		_live_particles = maxi(0, _live_particles - spent)
		_node_particles.erase(node)

func _forget(node: Node) -> void:
	var i := _active.size() - 1
	while i >= 0:
		var entry: Dictionary = _active[i]
		if entry.get("node") == node:
			_active.remove_at(i)
		i -= 1

## 空闲即关 process；有新特效时再打开。反复进出不会漏 tick。
func _update_idle() -> void:
	var busy := not _active.is_empty()
	if busy != is_processing():
		set_process(busy)
	if busy:
		_idle_announced = false
	elif not _idle_announced:
		_idle_announced = true
		# 回到空闲 = 画面已经安静下来，性能保护重新从健康状态起步。
		_degraded = false
		_fps_avg = 60.0
		_heavy_stamps.clear()
		idle.emit()

## 兜底回收：tween 负责正常结束，这里只处理异常（节点被外部释放/提前隐藏）。
## 同时做帧率采样（v2 性能保护的数据源）。
func _process(delta: float) -> void:
	_track_frame(delta)
	var now := _now()
	var i := _active.size() - 1
	while i >= 0:
		var entry: Dictionary = _active[i]
		var node: Variant = entry.get("node")
		if node == null or not is_instance_valid(node):
			_active.remove_at(i)
			i -= 1
			continue
		var ci := node as CanvasItem
		if ci == null or not ci.visible:
			_release_particles(node)
			_active.remove_at(i)
			i -= 1
			continue
		if now >= float(entry.get("until", 0.0)):
			_finish(node, String(entry.get("pool", "")))
		i -= 1
	_update_idle()

func _track_tween(node: Node, tw: Tween) -> void:
	_node_tweens[node] = tw

func _kill_tween(node: Node) -> void:
	var raw: Variant = _node_tweens.get(node, null)
	_node_tweens.erase(node)
	if raw is Tween:
		var tw: Tween = raw
		tw.kill()

# ---------------------------------------------------------------- helpers

func _active_cap() -> int:
	return LOW_SPEC_ACTIVE if _low_spec else MAX_ACTIVE

func _animations_allowed() -> bool:
	if not _follow_settings:
		return true
	return _settings_animations

## 粒子预算：先按精简模式 / 自动降级缩放请求量，再用全局硬上限夹住。
## 硬上限不变：普通 80、精简 40（降级只是让单次请求更小，不突破上限）。
func _take_particle_budget(want: int) -> int:
	if want <= 0:
		return 0
	var scaled := want
	if _low_spec:
		scaled = int(round(float(scaled) * LOW_SPEC_SCALE))
	if _should_degrade():
		scaled = int(round(float(scaled) * DEGRADE_SCALE))
	scaled = maxi(scaled, 1)
	var cap := particle_budget()
	var room := cap - _live_particles
	if room <= 0:
		return 0
	return clampi(scaled, 1, mini(room, 24))

# ------------------------------------------------- v2 自动降级内部实现

## 本批特效是否走“轻量版”：精简模式或自动降级都算。
func _light_mode() -> bool:
	return _low_spec or _should_degrade()

## 是否应该降级：掉帧（_degraded）、窗口内重特效太多、或粒子已占 75% 预算。
func _should_degrade() -> bool:
	if not _auto_degrade:
		return false
	if _degraded or _too_many_heavy():
		return true
	return _live_particles >= int(float(particle_budget()) * 0.75)

func _too_many_heavy() -> bool:
	_prune_heavy_stamps()
	var limit := LOW_SPEC_HEAVY_LIMIT if _low_spec else HEAVY_LIMIT
	return _heavy_stamps.size() >= limit

func _prune_heavy_stamps() -> void:
	var cutoff := _now_ms() - int(round(HEAVY_WINDOW * 1000.0))
	var kept: Array = []
	for stamp in _heavy_stamps:
		if int(stamp) >= cutoff:
			kept.append(stamp)
	_heavy_stamps = kept

func _note_heavy() -> void:
	_prune_heavy_stamps()
	_heavy_stamps.append(_now_ms())

func _now_ms() -> int:
	return Time.get_ticks_msec()

## 帧率采样 + 降级迟滞：低于 AUTO_DEGRADE_FPS 降级，高于 AUTO_RECOVER_FPS 恢复。
func _track_frame(delta: float) -> void:
	if delta <= 0.0001:
		return
	var instant := minf(1.0 / delta, 240.0)
	_fps_avg = lerpf(_fps_avg, instant, 0.12)
	if not _auto_degrade:
		return
	if not _degraded and _fps_avg < AUTO_DEGRADE_FPS:
		_degraded = true
		_degrade_hits += 1
	elif _degraded and _fps_avg > AUTO_RECOVER_FPS:
		_degraded = false

func _to_local(global_pos: Vector2) -> Vector2:
	if not is_inside_tree():
		return global_pos
	return get_global_transform().affine_inverse() * global_pos

func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

func _data_color(data: Dictionary, fallback: Color) -> Color:
	var raw: Variant = data.get("color", null)
	if raw is Color:
		var raw_color: Color = raw
		return raw_color
	if raw is String:
		var hex_text: String = raw
		if hex_text.length() >= 7:
			return Color(hex_text)
	return fallback

func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var count := maxi(segments, 8)
	var points := PackedVector2Array()
	var i := 0
	while i <= count:
		var ang := TAU * float(i) / float(count)
		points.append(Vector2(cos(ang), sin(ang)) * radius)
		i += 1
	return points

func _arc_points(radius: float, from_angle: float, to_angle: float, segments: int) -> PackedVector2Array:
	var count := maxi(segments, 2)
	var points := PackedVector2Array()
	var i := 0
	while i <= count:
		var ang := lerpf(from_angle, to_angle, float(i) / float(count))
		points.append(Vector2(cos(ang), sin(ang)) * radius)
		i += 1
	return points

func _crescent_points(radius: float, inner_radius: float, spread: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var outer := _arc_points(radius, -spread, spread, 18)
	var inner := _arc_points(inner_radius, spread, -spread, 18)
	for p in outer:
		points.append(p)
	for p in inner:
		points.append(p)
	return points

func _polygon_points(radius: float, sides: int, rotation: float) -> PackedVector2Array:
	var count := maxi(sides, 3)
	var points := PackedVector2Array()
	var i := 0
	while i <= count:
		var ang := rotation + TAU * float(i) / float(count)
		points.append(Vector2(cos(ang), sin(ang)) * radius)
		i += 1
	return points

# ---------------------------------------------------------------- textures

func _dot_texture() -> Texture2D:
	if _dot_tex != null:
		return _dot_tex
	_dot_tex = _try_texture(DOT_TEX_PATH)
	if _dot_tex == null:
		_dot_tex = _make_radial_texture(24)
	return _dot_tex

func _burst_texture() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var from_disk := _try_texture(SPARK_TEX_PATH)
	if from_disk != null:
		_spark_tex = from_disk
		return _spark_tex
	return _dot_texture()

func _try_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is Texture2D:
		return res as Texture2D
	return null

## 自绘的柔光点：不依赖任何美术资源，保证任何平台上都有粒子贴图。
func _make_radial_texture(px: int) -> Texture2D:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var center := float(px - 1) * 0.5
	var radius := maxf(float(px) * 0.5, 1.0)
	var y := 0
	while y < px:
		var x := 0
		while x < px:
			var dx := float(x) - center
			var dy := float(y) - center
			var dist := sqrt(dx * dx + dy * dy) / radius
			var alpha := clampf(1.0 - dist, 0.0, 1.0)
			alpha = alpha * alpha
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
			x += 1
		y += 1
	return ImageTexture.create_from_image(img)
