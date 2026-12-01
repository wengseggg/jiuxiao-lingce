extends SceneTree

## 音频资源探针：确认 40s 音乐 + 6 个音效真的导入、能加载、能循环、能经 AudioManager 播放。
##
## 用法（不需要打开编辑器）：
##   GODOT_BIN=/root/.local/godot/Godot_v4.7.2-stable_linux.arm64
##   "$GODOT_BIN" --headless --path . --script res://assets/audio/tools/probe_audio.gd
##
## 期望最后一行：AUDIO PROBE PASS
## 缺文件、时长不符、音乐没进循环模式、missing_assets() 非空 → 打印 FAIL 并以退出码 1 结束。

const MUSIC_PATH := "res://assets/audio/music/main_theme.wav"
const MUSIC_SECONDS := 40.0
const SFX_SPEC := {
	"click": 0.09,
	"draw": 0.30,
	"summon": 0.90,
	"attack": 0.36,
	"damage": 0.42,
	"win": 1.60,
}
const TOLERANCE := 0.02


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array = []

	var music := _check(MUSIC_PATH, MUSIC_SECONDS, failures)
	var manager: Variant = _manager()
	if manager == null:
		failures.append("audio_manager.gd 实例化失败")
	elif music != null:
		if not bool(manager.play_music()):
			failures.append("play_music() 返回 false")
		var stream: AudioStream = manager.get_music_stream()
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			print("MUSIC loop_mode=%d loop_end=%d mix_rate=%d" % [wav.loop_mode, wav.loop_end, wav.mix_rate])
			if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				failures.append("音乐没有进入循环模式")
		print("MUSIC playing=%s volume=%.2f" % [str(manager.is_music_playing()), float(manager.get_music_volume())])
		manager.stop_music()

	for key in SFX_SPEC.keys():
		_check("res://assets/audio/sfx/%s.wav" % String(key), float(SFX_SPEC[key]), failures)

	if manager != null:
		for key in SFX_SPEC.keys():
			if not bool(manager.play_sfx(String(key))):
				failures.append("play_sfx(%s) 返回 false" % String(key))
		var missing: Array = manager.missing_assets()
		print("MISSING %s" % str(missing))
		if not missing.is_empty():
			failures.append("missing_assets() 非空：%s" % str(missing))

	if failures.is_empty():
		print("AUDIO PROBE PASS music=%.3fs sfx=%d" % [MUSIC_SECONDS, SFX_SPEC.size()])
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
