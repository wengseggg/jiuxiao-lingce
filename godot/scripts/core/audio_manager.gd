class_name AudioManager
extends Node

## 九霄灵策 · 音频管理器（v1，纯播放层）
##
## 设计约束：
## - 只负责“把声音放出来”，不读战斗状态、不改 UI、不改玩法；是否接入主页/战斗由 UI 侧决定。
## - 未注册 autoload（project.godot 不在本模块修改范围），因此用惰性单例：
##     AudioManager.instance().play_sfx("click")
##     AudioManager.instance().play_music()
##     AudioManager.instance().set_music_volume(0.6)
##   也可以在别的脚本里 preload 本文件后 load(...).instance()。
## - 静态快捷方法 AudioManager.sfx("attack") / AudioManager.music() 在拿不到单例时静默返回 false，
##   绝不因为音频问题打断游戏逻辑。
## - 资源缺失时用内置程序化合成顶替：没有 assets/audio/** 也不会失声，
##   有正式 wav/ogg 文件时优先用文件。

const MUSIC_PATHS: Array = [
	"res://assets/audio/music/main_theme.ogg",
	"res://assets/audio/music/main_theme.wav",
]
const SFX_DIR := "res://assets/audio/sfx/"
const SFX_NAMES: Array = ["click", "draw", "summon", "attack", "damage", "win"]
const SFX_ALIASES := {
	"tap": "click",
	"press": "click",
	"ui": "click",
	"card": "draw",
	"pick": "draw",
	"cast": "summon",
	"play": "summon",
	"summoning": "summon",
	"hit": "attack",
	"strike": "attack",
	"hurt": "damage",
	"damaged": "damage",
	"victory": "win",
	"defeat": "win",
	"lose": "win",
}
const SFX_POOL_SIZE := 8
const DEFAULT_MUSIC_VOLUME := 0.55
const DEFAULT_SFX_VOLUME := 0.80
const SILENT_DB := -80.0

## 兜底合成参数：正式资源缺失时才用，音质明显不如 assets/audio 里的成品。
const FALLBACK_MUSIC_RATE := 8000
const FALLBACK_MUSIC_SECONDS := 12.0
const FALLBACK_SFX_RATE := 22050

static var _singleton: Node = null

var music_player: AudioStreamPlayer = null
var sfx_players: Array = []
var music_volume := DEFAULT_MUSIC_VOLUME
var sfx_volume := DEFAULT_SFX_VOLUME
var music_stream: AudioStream = null

var _sfx_cache := {}
var _next_player := 0
var _music_loaded := false
var _want_loop := false


# ---------------------------------------------------------------- 单例

static func instance() -> Node:
	if _singleton != null and is_instance_valid(_singleton):
		return _singleton
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not is_instance_valid(tree.root):
		return null
	var script_ref := load("res://scripts/core/audio_manager.gd") as GDScript
	if script_ref == null:
		return null
	var node: Node = script_ref.new()
	node.name = "AudioManager"
	tree.root.add_child(node)
	_singleton = node
	return node


static func sfx(sfx_name: String, pitch: float = 1.0) -> bool:
	var manager: Variant = instance()
	if manager == null:
		return false
	return bool(manager.play_sfx(sfx_name, pitch))


static func music() -> bool:
	var manager: Variant = instance()
	if manager == null:
		return false
	return bool(manager.play_music())


static func volume(value: float) -> void:
	var manager: Variant = instance()
	if manager != null:
		manager.set_music_volume(value)


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_players()


func _exit_tree() -> void:
	if music_player != null and is_instance_valid(music_player):
		music_player.stop()
	for player in sfx_players:
		if player != null and is_instance_valid(player):
			(player as AudioStreamPlayer).stop()


func _ensure_players() -> void:
	if not is_instance_valid(music_player):
		music_player = AudioStreamPlayer.new()
		music_player.name = "Music"
		music_player.bus = "Master"
		add_child(music_player)
	if sfx_players.is_empty():
		for index in range(SFX_POOL_SIZE):
			var player := AudioStreamPlayer.new()
			player.name = "Sfx%d" % index
			player.bus = "Master"
			add_child(player)
			sfx_players.append(player)
	_apply_volumes()


# ---------------------------------------------------------------- 对外 API

## 播放一个音效，返回是否真的播放了。
## 未知名字会返回 false 并 push_warning，不会抛错。
func play_sfx(sfx_name: String, pitch: float = 1.0, volume_db: float = 0.0) -> bool:
	if sfx_name == "":
		return false
	_ensure_players()
	if sfx_players.is_empty():
		return false
	var key := _resolve_name(sfx_name)
	var stream: AudioStream = _sfx_stream(key)
	if stream == null:
		push_warning("AudioManager: 未知音效 \"%s\"" % sfx_name)
		return false
	var player: AudioStreamPlayer = sfx_players[_next_player]
	_next_player = (_next_player + 1) % sfx_players.size()
	player.stream = stream
	player.pitch_scale = clampf(pitch, 0.25, 4.0)
	player.volume_db = _volume_to_db(sfx_volume) + volume_db
	player.play()
	return true


## 播放主界面氛围音乐。restart=true 时从头播放。
func play_music(restart: bool = false, fade_in: float = 0.0) -> bool:
	_ensure_players()
	if music_player == null:
		return false
	if not _music_loaded:
		music_stream = _load_music()
		_music_loaded = true
	if music_stream == null:
		return false
	if music_player.playing and not restart:
		_want_loop = true
		return true
	music_player.stream = music_stream
	_want_loop = true
	if not music_player.finished.is_connected(_on_music_finished):
		music_player.finished.connect(_on_music_finished)
	var target_db := _volume_to_db(music_volume)
	if fade_in > 0.0 and is_inside_tree():
		music_player.volume_db = SILENT_DB
		music_player.play()
		var tween := create_tween()
		tween.tween_property(music_player, "volume_db", target_db, maxf(0.05, fade_in))
	else:
		music_player.volume_db = target_db
		music_player.play()
	return true


func stop_music(fade_out: float = 0.0) -> void:
	_want_loop = false
	if music_player == null or not is_instance_valid(music_player):
		return
	if not music_player.playing:
		return
	if fade_out <= 0.0 or not is_inside_tree():
		music_player.stop()
		return
	var tween := create_tween()
	tween.tween_property(music_player, "volume_db", SILENT_DB, maxf(0.05, fade_out))
	tween.tween_callback(music_player.stop)


## 兜底续播：如果导入后的 wav 没带上循环点（例如被压成 QOA/Disk 且拿不到帧数），
## 播放结束后自动重播，保证 BGM 不会只响一遍。
func _on_music_finished() -> void:
	if not _want_loop or music_stream == null:
		return
	if music_player == null or not is_instance_valid(music_player):
		return
	music_player.stream = music_stream
	music_player.play()


## 音乐音量，0.0–1.0 线性。超过范围自动夹紧。
func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	if music_player != null and is_instance_valid(music_player):
		music_player.volume_db = _volume_to_db(music_volume)


func get_music_volume() -> float:
	return music_volume


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)


func get_sfx_volume() -> float:
	return sfx_volume


func is_music_playing() -> bool:
	return music_player != null and is_instance_valid(music_player) and music_player.playing


func get_music_stream() -> AudioStream:
	return music_stream


## 已经存在的音效文件（调试/QA 用）。
func available_sfx() -> Array:
	var found: Array = []
	for key in SFX_NAMES:
		if _sfx_file_path(String(key)) != "":
			found.append(key)
	return found


## 缺少的正式资源路径（调试/QA 用）。返回空数组表示 assets/audio 已齐。
func missing_assets() -> Array:
	var missing: Array = []
	for key in SFX_NAMES:
		if _sfx_file_path(String(key)) == "":
			missing.append(SFX_DIR + String(key) + ".wav")
	if _music_path() == "":
		missing.append("res://assets/audio/music/main_theme.wav")
	return missing


# ---------------------------------------------------------------- 资源装载

func _resolve_name(raw: String) -> String:
	var key := raw.strip_edges().to_lower()
	if SFX_ALIASES.has(key):
		return String(SFX_ALIASES[key])
	return key


func _sfx_file_path(key: String) -> String:
	for extension in [".wav", ".ogg"]:
		var path := SFX_DIR + key + String(extension)
		if ResourceLoader.exists(path):
			return path
	return ""


func _sfx_stream(key: String) -> AudioStream:
	if _sfx_cache.has(key):
		return _sfx_cache[key] as AudioStream
	if not SFX_NAMES.has(key):
		return null
	var stream: AudioStream = null
	var path := _sfx_file_path(key)
	if path != "":
		stream = load(path) as AudioStream
	if stream == null:
		stream = _synth_sfx(key)
	if stream != null:
		_sfx_cache[key] = stream
	return stream


func _music_path() -> String:
	for path in MUSIC_PATHS:
		if ResourceLoader.exists(String(path)):
			return String(path)
	return ""


func _load_music() -> AudioStream:
	var path := _music_path()
	if path != "":
		var loaded := load(path) as AudioStream
		if loaded != null:
			var looped := _force_loop(loaded)
			if looped != null:
				return looped
	return _synth_music()


## 让外部 wav/ogg 循环：脚本里强制开循环，省得依赖导入面板设置。
func _force_loop(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := stream.duplicate() as AudioStreamWAV
		if wav == null:
			return stream
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			# 优先用时长换算帧数：wav 可能被导入器压成 QOA/Disk，data 大小不一定等于 PCM 帧数。
			var frames := int(round(_stream_length(wav) * float(wav.mix_rate)))
			if frames <= 1:
				frames = _wav_frames(wav)
			if frames > 1:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = frames
		return wav
	if stream is AudioStreamOggVorbis:
		var ogg := stream.duplicate() as AudioStreamOggVorbis
		if ogg == null:
			return stream
		ogg.loop = true
		ogg.loop_offset = 0.0
		return ogg
	return stream


func _stream_length(stream: AudioStream) -> float:
	if stream != null and stream.has_method("get_length"):
		return float(stream.call("get_length"))
	return 0.0


func _wav_frames(wav: AudioStreamWAV) -> int:
	var bytes_per_frame := 1
	if wav.format == AudioStreamWAV.FORMAT_16_BITS:
		bytes_per_frame = 2
	if wav.stereo:
		bytes_per_frame *= 2
	return int(wav.data.size() / float(bytes_per_frame))


func _volume_to_db(value: float) -> float:
	if value <= 0.001:
		return SILENT_DB
	return linear_to_db(clampf(value, 0.0, 1.0))


func _apply_volumes() -> void:
	if music_player != null and is_instance_valid(music_player):
		music_player.volume_db = _volume_to_db(music_volume)
	for player in sfx_players:
		if player != null and is_instance_valid(player):
			(player as AudioStreamPlayer).volume_db = _volume_to_db(sfx_volume)


# ---------------------------------------------------------------- 兜底合成：音效

func _synth_sfx(key: String) -> AudioStream:
	match key:
		"click":
			return _pack_wav(_blip(1760.0, 0.09, 0.012, 0.55), FALLBACK_SFX_RATE)
		"draw":
			return _pack_wav(_swish(0.28, 0.35, 1.0), FALLBACK_SFX_RATE)
		"summon":
			return _pack_wav(_sweep(220.0, 680.0, 0.85, 0.85), FALLBACK_SFX_RATE)
		"attack":
			return _pack_wav(_swish(0.30, 0.85, 2.2), FALLBACK_SFX_RATE)
		"damage":
			return _pack_wav(_thud(0.40), FALLBACK_SFX_RATE)
		"win":
			return _pack_wav(_arpeggio(1.5), FALLBACK_SFX_RATE)
	return null


func _blip(freq: float, seconds: float, decay: float, gain: float) -> PackedFloat32Array:
	var rate := FALLBACK_SFX_RATE
	var total := int(seconds * rate)
	var out := PackedFloat32Array()
	out.resize(total)
	for index in range(total):
		var t := float(index) / float(rate)
		var envelope := exp(-t / maxf(decay, 0.001)) * (1.0 - exp(-t / 0.002))
		out[index] = sin(TAU * freq * t) * envelope * gain
	return out


func _swish(seconds: float, air: float, body: float) -> PackedFloat32Array:
	var rate := FALLBACK_SFX_RATE
	var total := int(seconds * rate)
	var out := PackedFloat32Array()
	out.resize(total)
	var low_pass := 0.0
	var phase := 0.0
	for index in range(total):
		var t := float(index) / float(rate)
		var coefficient := 0.08 + 0.55 * exp(-t / (seconds * 0.4))
		low_pass += coefficient * (randf_range(-1.0, 1.0) - low_pass)
		var freq := 760.0 - 520.0 * minf(t / seconds, 1.0)
		phase += TAU * freq / float(rate)
		var envelope := (1.0 - exp(-t / 0.006)) * exp(-t / (seconds * 0.32))
		out[index] = (low_pass * air + sin(phase) * body * 0.35) * envelope
	return out


func _sweep(freq_from: float, freq_to: float, seconds: float, gain: float) -> PackedFloat32Array:
	var rate := FALLBACK_SFX_RATE
	var total := int(seconds * rate)
	var out := PackedFloat32Array()
	out.resize(total)
	var phase := 0.0
	for index in range(total):
		var t := float(index) / float(rate)
		var ratio := clampf(t / seconds, 0.0, 1.0)
		var freq := freq_from + (freq_to - freq_from) * ratio * ratio
		phase += TAU * freq / float(rate)
		var envelope := (1.0 - exp(-t / 0.03)) * exp(-t / (seconds * 0.55))
		out[index] = (sin(phase) * 0.62 + sin(phase * 2.0) * 0.24 + sin(phase * 3.0) * 0.12) * envelope * gain
	return out


func _thud(seconds: float) -> PackedFloat32Array:
	var rate := FALLBACK_SFX_RATE
	var total := int(seconds * rate)
	var out := PackedFloat32Array()
	out.resize(total)
	var low_pass := 0.0
	var phase := 0.0
	for index in range(total):
		var t := float(index) / float(rate)
		var freq := 96.0 * exp(-t / 0.09) + 46.0
		phase += TAU * freq / float(rate)
		low_pass += 0.06 * (randf_range(-1.0, 1.0) - low_pass)
		var envelope := exp(-t / 0.16)
		out[index] = clampf((sin(phase) * 0.9 + low_pass * 1.6) * 1.8, -1.0, 1.0) * envelope
	return out


func _arpeggio(seconds: float) -> PackedFloat32Array:
	var rate := FALLBACK_SFX_RATE
	var total := int(seconds * rate)
	var out := PackedFloat32Array()
	out.resize(total)
	var notes := [[0.00, 293.66], [0.10, 349.23], [0.20, 392.00], [0.30, 440.00], [0.42, 523.25], [0.56, 587.33]]
	for note in notes:
		var start := int(float(note[0]) * rate)
		var freq := float(note[1])
		for index in range(total - start):
			var t := float(index) / float(rate)
			var envelope := exp(-t / 0.55) * (1.0 - exp(-t / 0.008))
			var value := (sin(TAU * freq * t) * 0.60 + sin(TAU * freq * 2.0 * t) * 0.22 + sin(TAU * freq * 3.0 * t) * 0.10)
			out[start + index] += value * envelope
	return out


# ---------------------------------------------------------------- 兜底合成：音乐

func _synth_music() -> AudioStream:
	var rate := FALLBACK_MUSIC_RATE
	var total := int(FALLBACK_MUSIC_SECONDS * rate)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var voices: Array = []
	for voice in [[73.42, 0.30], [110.0, 0.17], [146.83, 0.13], [196.0, 0.07]]:
		voices.append([_loop_freq(float(voice[0]), FALLBACK_MUSIC_SECONDS), float(voice[1])])
	for index in range(total):
		var t := float(index) / float(rate)
		var tremble := 0.70 + 0.30 * sin(TAU * t / FALLBACK_MUSIC_SECONDS)
		var value := 0.0
		for voice in voices:
			value += float(voice[1]) * tremble * sin(TAU * float(voice[0]) * t)
		samples[index] = value
	var bells := [[0.0, 293.66], [1.5, 440.0], [3.0, 349.23], [4.5, 523.25], [7.0, 392.0], [9.0, 587.33]]
	for bell in bells:
		samples = _add_synth_bell(samples, rate, float(bell[0]), float(bell[1]), 2.0, 0.20)
	var wav := _pack_wav(samples, rate)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav


func _loop_freq(freq: float, seconds: float) -> float:
	var step := 1.0 / seconds
	return round(freq / step) * step


func _add_synth_bell(samples: PackedFloat32Array, rate: int, start: float, freq: float, seconds: float, gain: float) -> PackedFloat32Array:
	var total := int(seconds * rate)
	var offset := int(start * rate)
	var count := samples.size()
	var partials := [[1.0, 1.0, 1.7], [2.76, 0.42, 1.0], [5.40, 0.20, 0.55]]
	var fade := maxi(1, int(0.12 * float(rate)))
	for index in range(total):
		var target := offset + index
		if target >= count:
			break
		var t := float(index) / float(rate)
		var value := 0.0
		for partial in partials:
			value += float(partial[1]) * exp(-t / float(partial[2])) * sin(TAU * freq * float(partial[0]) * t)
		var left := total - index
		if left < fade:
			value *= float(left) / float(fade)
		samples[target] += value * gain
	return samples


# ---------------------------------------------------------------- 打包

func _pack_wav(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var count := samples.size()
	var peak := 0.0001
	for index in range(count):
		peak = maxf(peak, absf(samples[index]))
	var scale := 0.80 / peak
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for index in range(count):
		var value := int(round(clampf(samples[index] * scale, -1.0, 1.0) * 32767.0))
		bytes.encode_s16(index * 2, value)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
