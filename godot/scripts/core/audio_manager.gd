class_name AudioManager
extends Node

## 九霄灵策 · 音频管理器（v2，纯播放层）
##
## 设计约束：
## - 只负责“把声音放出来”，不读战斗状态、不改 UI、不改玩法；是否接入主页/战斗由 UI 侧决定。
## - 未注册 autoload（project.godot 不在本模块修改范围），因此用惰性单例：
##     AudioManager.instance().play_music("home")
##     AudioManager.instance().play_music("battle", true, 0.8)
##     AudioManager.instance().play_sfx("click")
##     AudioManager.instance().play_defeat()
##     AudioManager.instance().set_music_volume(0.6)
##   也可以在别的脚本里 preload 本文件后 load(...).instance()。
## - 静态快捷方法 AudioManager.music("battle") / .sfx("attack") / .defeat() 在拿不到单例时
##   静默返回 false，绝不因为音频问题打断游戏逻辑。
## - 场景切歌：play_music("home" | "battle")；同一首已在播时不会重头开始。
## - 兼容 v1 旧签名：play_music(false, 0.8) 仍按「restart, fade_in」解释（home_screen 已在用）。
## - 资源缺失时用内置程序化合成顶替：没有 assets/audio/** 也不会失声，
##   有正式 wav/ogg 文件时优先用文件。

const MUSIC_TRACKS := {
	"home": [
		"res://assets/audio/music/main_theme.ogg",
		"res://assets/audio/music/main_theme.wav",
	],
	"battle": [
		"res://assets/audio/music/battle_theme.ogg",
		"res://assets/audio/music/battle_theme.wav",
	],
}
const DEFAULT_TRACK := "home"
const SFX_DIR := "res://assets/audio/sfx/"
const SFX_NAMES: Array = [
	"click", "draw", "summon", "attack", "damage", "win",
	"defeat", "turn_start", "block", "back",
]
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
	"defeat": "defeat",
	"lose": "defeat",
	"lost": "defeat",
	"game_over": "defeat",
	"turn": "turn_start",
	"turn_begin": "turn_start",
	"round_start": "turn_start",
	"new_turn": "turn_start",
	"guard": "block",
	"shield": "block",
	"blocked": "block",
	"armor": "block",
	"back": "back",
	"return": "back",
	"cancel": "back",
	"close": "back",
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
var _music_streams := {}
var _next_player := 0
var _current_track := ""
var _want_loop := false
var _music_tween: Tween = null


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


static func music(track: Variant = DEFAULT_TRACK) -> bool:
	var manager: Variant = instance()
	if manager == null:
		return false
	return bool(manager.play_music(track))


static func defeat() -> bool:
	var manager: Variant = instance()
	if manager == null:
		return false
	return bool(manager.play_defeat())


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


## 播放/切换 BGM。track = "home" | "battle"（也接受 main_theme/battle_theme/menu/fight）。
## 同一首已在播放且 restart=false 时直接返回 true，不会重头开始。
## 兼容 v1 旧签名：play_music(false, 0.8) → 第一参数是 bool 时按 (restart, fade_in) 解释，
## 并保持当前曲目（home_screen._on_music() 已在用这种写法）。
func play_music(track: Variant = DEFAULT_TRACK, restart: Variant = false, fade_in: Variant = 0.0) -> bool:
	var track_name := DEFAULT_TRACK
	var do_restart := false
	var fade := 0.0
	if typeof(track) == TYPE_BOOL:
		do_restart = bool(track)
		if typeof(restart) != TYPE_BOOL:
			fade = float(restart)
		track_name = _current_track if _current_track != "" else DEFAULT_TRACK
	else:
		track_name = _normalize_track(track)
		do_restart = bool(restart)
		fade = float(fade_in)
	_ensure_players()
	if music_player == null:
		return false
	var stream := _music_stream_for(track_name)
	if stream == null:
		return false
	if music_player.playing and not do_restart and _current_track == track_name:
		_want_loop = true
		return true
	_current_track = track_name
	music_stream = stream
	music_player.stream = stream
	_want_loop = true
	_kill_music_tween()
	if not music_player.finished.is_connected(_on_music_finished):
		music_player.finished.connect(_on_music_finished)
	var target_db := _volume_to_db(music_volume)
	if fade > 0.0 and is_inside_tree():
		music_player.volume_db = SILENT_DB
		music_player.play()
		_music_tween = create_tween()
		_music_tween.tween_property(music_player, "volume_db", target_db, maxf(0.05, fade))
	else:
		music_player.volume_db = target_db
		music_player.play()
	return true


## 失败结算：BGM 淡出 + 播 2.2s 失败提示音。
func play_defeat(fade_out: float = 0.8) -> bool:
	_want_loop = false
	stop_music(fade_out)
	return play_sfx("defeat")


func stop_music(fade_out: float = 0.0) -> void:
	_want_loop = false
	if music_player == null or not is_instance_valid(music_player):
		return
	_kill_music_tween()
	if not music_player.playing:
		return
	if fade_out <= 0.0 or not is_inside_tree():
		music_player.stop()
		return
	_music_tween = create_tween()
	_music_tween.tween_property(music_player, "volume_db", SILENT_DB, maxf(0.05, fade_out))
	_music_tween.tween_callback(music_player.stop)


## 兜底续播：如果导入后的 wav 没带上循环点（例如被压成 QOA/Disk 且拿不到帧数），
## 播放结束后自动重播，保证 BGM 不会只响一遍。
func _on_music_finished() -> void:
	if not _want_loop or music_stream == null:
		return
	if music_player == null or not is_instance_valid(music_player):
		return
	music_player.stream = music_stream
	music_player.play()


func _kill_music_tween() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null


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


## 当前曲目："home" / "battle"（还没播过时返回空串）。
func get_music_track() -> String:
	return _current_track


## 已经存在的 BGM 曲目（调试/QA 用）。
func available_music() -> Array:
	var found: Array = []
	for track_name in MUSIC_TRACKS.keys():
		if _music_path(String(track_name)) != "":
			found.append(track_name)
	return found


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
	for track_name in MUSIC_TRACKS.keys():
		if _music_path(String(track_name)) != "":
			continue
		var candidates: Array = MUSIC_TRACKS[track_name]
		missing.append(String(candidates[1]))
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


func _normalize_track(value: Variant) -> String:
	if typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME:
		var key := String(value).strip_edges().to_lower()
		if MUSIC_TRACKS.has(key):
			return key
		if key == "main_theme" or key == "main" or key == "menu" or key == "home_theme":
			return "home"
		if key == "battle_theme" or key == "fight" or key == "combat":
			return "battle"
	return DEFAULT_TRACK


func _music_path(track_name: String) -> String:
	if not MUSIC_TRACKS.has(track_name):
		return ""
	var candidates: Array = MUSIC_TRACKS[track_name]
	for path in candidates:
		if ResourceLoader.exists(String(path)):
			return String(path)
	return ""


func _music_stream_for(track_name: String) -> AudioStream:
	if _music_streams.has(track_name):
		return _music_streams[track_name] as AudioStream
	var stream: AudioStream = null
	var path := _music_path(track_name)
	if path != "":
		var loaded := load(path) as AudioStream
		if loaded != null:
			stream = _force_loop(loaded)
	if stream == null:
		stream = _synth_music(track_name)
	if stream != null:
		_music_streams[track_name] = stream
	return stream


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
		"defeat":
			return _pack_wav(_sweep(430.0, 150.0, 1.9, 0.85), FALLBACK_SFX_RATE)
		"turn_start":
			return _pack_wav(_sweep(190.0, 340.0, 0.55, 0.70), FALLBACK_SFX_RATE)
		"block":
			return _pack_wav(_blip(620.0, 0.26, 0.085, 0.75), FALLBACK_SFX_RATE)
		"back":
			return _pack_wav(_sweep(780.0, 420.0, 0.13, 0.60), FALLBACK_SFX_RATE)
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

func _synth_music(track_name: String = DEFAULT_TRACK) -> AudioStream:
	var rate := FALLBACK_MUSIC_RATE
	var total := int(FALLBACK_MUSIC_SECONDS * rate)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var battle := track_name == "battle"
	var base: Array = [[73.42, 0.30], [110.0, 0.17], [146.83, 0.13], [196.0, 0.07]]
	if battle:
		base = [[73.42, 0.34], [110.0, 0.18], [174.61, 0.10], [220.0, 0.06]]
	var voices: Array = []
	for voice in base:
		voices.append([_loop_freq(float(voice[0]), FALLBACK_MUSIC_SECONDS), float(voice[1])])
	for index in range(total):
		var t := float(index) / float(rate)
		var tremble := 0.70 + 0.30 * sin(TAU * t / FALLBACK_MUSIC_SECONDS)
		var pulse := 1.0
		if battle:
			# 0.5s 一拍的压迫脉冲（只在兜底里用，正式战斗曲是太鼓 + ostinato）
			pulse = 0.62 + 0.38 * exp(-fmod(t, 0.5) / 0.10)
		var value := 0.0
		for voice in voices:
			value += float(voice[1]) * tremble * pulse * sin(TAU * float(voice[0]) * t)
		samples[index] = value
	var bells: Array = [[0.0, 293.66], [1.5, 440.0], [3.0, 349.23], [4.5, 523.25], [7.0, 392.0], [9.0, 587.33]]
	if battle:
		bells = [[0.0, 587.33], [3.0, 440.0], [6.0, 523.25], [9.0, 392.0]]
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
