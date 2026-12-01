extends SceneTree

## 音频资源探针（第二轮）：确认 2 首 BGM + 10 个音效真的导入、能加载、能循环、能经 AudioManager 播放，
## 并验证 play_music("home"/"battle") 切歌、旧签名 play_music(false, fade) 兼容、play_defeat() 可用。
##
## 用法（不需要打开编辑器）：
##   GODOT_BIN=/root/.local/godot/Godot_v4.7.2-stable_linux.arm64
##   "$GODOT_BIN" --headless --path . --script res://assets/audio/tools/probe_audio.gd
##
## 期望最后一行：AUDIO PROBE PASS
## 缺文件、时长不符、音乐没进循环模式、切歌失败、missing_assets() 非空 → 打印 FAIL 并以退出码 1 结束。

const MUSIC_SPEC := {
	"home": ["res://assets/audio/music/main_theme.wav", 40.0],
	"battle": ["res://assets/audio/music/battle_theme.wav", 36.0],
}
const SFX_SPEC := {
	"click": 0.09,
	"draw": 0.30,
	"summon": 0.90,
	"attack": 0.36,
	"damage": 0.42,
	"win": 1.60,
	"defeat": 2.20,
	"turn_start": 0.60,
	"block": 0.30,
	"back": 0.12,
}
const TOLERANCE := 0.02


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array = []

	for track in MUSIC_SPEC.keys():
		var spec: Array = MUSIC_SPEC[track]
		_check(String(spec[0]), float(spec[1]), failures)

	for key in SFX_SPEC.keys():
		_check("res://assets/audio/sfx/%s.wav" % String(key), float(SFX_SPEC[key]), failures)

	var manager: Variant = _manager()
	if manager == null:
		failures.append("audio_manager.gd 实例化失败")
	else:
		# 1) 按场景切歌
		for track in MUSIC_SPEC.keys():
			if not bool(manager.play_music(String(track))):
				failures.append("play_music(%s) 返回 false" % String(track))
				continue
			var current := String(manager.get_music_track())
			var stream: AudioStream = manager.get_music_stream()
			var loop_ok := false
			if stream is AudioStreamWAV:
				var wav := stream as AudioStreamWAV
				loop_ok = wav.loop_mode != AudioStreamWAV.LOOP_DISABLED
				print("MUSIC %s loop_mode=%d loop_end=%d mix_rate=%d" % [
					track, wav.loop_mode, wav.loop_end, wav.mix_rate
				])
			print("MUSIC track=%s playing=%s volume=%.2f" % [
				current, str(manager.is_music_playing()), float(manager.get_music_volume())
			])
			if current != String(track):
				failures.append("切歌失败：期望 %s，实际 %s" % [String(track), current])
			if not loop_ok:
				failures.append("%s BGM 没有进入循环模式" % String(track))
			manager.stop_music()

		# 2) 旧签名兼容：play_music(false, 0.5) 应保持/回到 home 并淡入
		if not bool(manager.play_music(false, 0.5)):
			failures.append("旧签名 play_music(false, 0.5) 不再兼容")
		else:
			print("MUSIC legacy play_music(false, 0.5) ok track=%s" % String(manager.get_music_track()))
		manager.stop_music()

		# 3) 失败提示
		if not bool(manager.play_defeat()):
			failures.append("play_defeat() 返回 false")

		# 4) 10 个音效
		for key in SFX_SPEC.keys():
			if not bool(manager.play_sfx(String(key))):
				failures.append("play_sfx(%s) 返回 false" % String(key))
		# 5) 别名
		for alias in ["tap", "hurt", "guard", "turn", "lose", "return"]:
			if not bool(manager.play_sfx(String(alias))):
				failures.append("别名 play_sfx(%s) 返回 false" % String(alias))

		var missing: Array = manager.missing_assets()
		print("MISSING %s" % str(missing))
		if not missing.is_empty():
			failures.append("missing_assets() 非空：%s" % str(missing))
		print("AVAILABLE music=%s sfx=%s" % [
			str(manager.available_music()), str(manager.available_sfx())
		])

	if failures.is_empty():
		print("AUDIO PROBE PASS tracks=2 sfx=%d" % SFX_SPEC.size())
		quit(0)
		return
	for item in failures:
		print("FAIL %s" % String(item))
	print("AUDIO PROBE FAIL")
	quit(1)


func _check(path: String, expected: float, failures: Array) -> AudioStream:
	if not ResourceLoader.exists(path):
		failures.append("缺少资源 %s" % path)
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		failures.append("加载失败 %s" % path)
		return null
	var length := _length(stream)
	var ok := absf(length - expected) <= TOLERANCE
	print("%s %s length=%.3fs expect=%.3fs %s" % [
		"OK" if ok else "BAD", path, length, expected, _details(stream)
	])
	if not ok:
		failures.append("时长不符 %s（实测 %.3fs，期望 %.3fs）" % [path, length, expected])
	return stream


func _length(stream: AudioStream) -> float:
	if stream != null and stream.has_method("get_length"):
		return float(stream.call("get_length"))
	return 0.0


func _details(stream: AudioStream) -> String:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		return "mix_rate=%d format=%d bytes=%d loop=%d" % [
			wav.mix_rate, wav.format, wav.data.size(), wav.loop_mode
		]
	return "class=%s" % stream.get_class()


func _manager() -> Variant:
	var script_ref := load("res://scripts/core/audio_manager.gd") as GDScript
	if script_ref == null:
		return null
	var node: Node = script_ref.new()
	node.name = "AudioManagerProbe"
	get_root().add_child(node)
	return node
