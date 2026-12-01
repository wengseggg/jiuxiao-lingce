#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""九霄灵策 · 程序化音频生成器（纯标准库，无第三方依赖，无外部采样）

用法：
    python3 assets/audio/tools/generate_audio.py                # 生成到 assets/audio/
    python3 assets/audio/tools/generate_audio.py --out /tmp/a   # 生成到指定目录

产物（全部为本次原创合成，不引用任何游戏原声/商业采样）：
    music/main_theme.wav    40.00s 44100Hz mono 16bit 无缝循环（主界面氛围）
    music/battle_theme.wav  36.00s 44100Hz mono 16bit 无缝循环（战斗，120BPM 太鼓+五声 ostinato）
    sfx/click.wav           0.09s   界面点击
    sfx/draw.wav            0.30s   抽牌
    sfx/summon.wav          0.90s   召唤/出牌
    sfx/attack.wav          0.36s   攻击
    sfx/damage.wav          0.42s   受伤
    sfx/win.wav             1.60s   胜利
    sfx/defeat.wav          2.20s   失败（2–4s）
    sfx/turn_start.wav      0.60s   回合开始
    sfx/block.wav           0.30s   护盾/格挡
    sfx/back.wav            0.12s   按钮返回

无缝循环的原理：音乐里所有振荡频率都量化成 1/总长 的整数倍（如 40s 内整数个周期），
鼓/拨弦/钟声用环形缓冲叠加、并把尾部淡到 0，因此首尾相接没有咔嗒声。

耗时：桌面约 40–90s，手机 proot 约 2–5 分钟；只在生成时跑一次，不参与游戏运行。
"""

import array
import math
import os
import random
import sys
import time
import wave

TAU = 2.0 * math.pi

SR = 44100                 # 音乐与音效采样率
MUSIC_SECONDS = 40.0       # 主界面音乐总长（需求 30–45s）
PAD_SR = 8000              # 铺底和声先用低采样率渲染再插值，省时间
PAD_GAIN = 0.34

BATTLE_SECONDS = 36.0      # 战斗 BGM 总长（需求 30–40s）
BATTLE_BPM = 120.0
BATTLE_BEAT = 60.0 / BATTLE_BPM
BATTLE_BAR = BATTLE_BEAT * 4.0


# ---------------------------------------------------------------- 写文件

def write_wav(path, samples, sr=SR, peak=0.86, fade_in=0.0, fade_out=0.0):
    """归一化到 peak 峰值后写成 16bit 单声道 PCM。"""
    n = len(samples)
    if n <= 0:
        raise ValueError("没有采样数据：%s" % path)

    if fade_in > 0.0:
        count = min(n, int(sr * fade_in))
        for i in range(count):
            samples[i] *= i / float(count)
    if fade_out > 0.0:
        count = min(n, int(sr * fade_out))
        for i in range(count):
            samples[n - 1 - i] *= i / float(count)

    top = 0.0
    for value in samples:
        absolute = abs(value)
        if absolute > top:
            top = absolute
    scale = (peak / top) if top > 0.0 else 0.0

    pcm = array.array("h")
    for value in samples:
        clipped = value * scale
        if clipped > 1.0:
            clipped = 1.0
        elif clipped < -1.0:
            clipped = -1.0
        pcm.append(int(round(clipped * 32767.0)))

    folder = os.path.dirname(path)
    if folder:
        os.makedirs(folder, exist_ok=True)

    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(sr)
        handle.writeframes(pcm.tobytes())

    seconds = n / float(sr)
    size_kb = os.path.getsize(path) / 1024.0
    print("    %-46s %6.2fs %8.1f KB" % (os.path.relpath(path), seconds, size_kb))
    return seconds


# ---------------------------------------------------------------- 音乐

def loop_freq(freq, seconds=MUSIC_SECONDS):
    """把频率量化到 1/seconds Hz 的整数倍，保证循环点相位连续。"""
    step = 1.0 / seconds
    return round(freq / step) * step


def render_pad(sr=PAD_SR, seconds=MUSIC_SECONDS):
    """低采样率铺底：D 羽调空五度和声 + 极慢呼吸。"""
    count = int(seconds * sr)
    buf = array.array("f", [0.0]) * count
    voices = (
        (73.42, 0.30, 1.0),   # D2 drone
        (110.00, 0.17, 2.0),  # A2
        (146.83, 0.13, 3.0),  # D3
        (196.00, 0.07, 5.0),  # G3
    )
    prepared = []
    for freq, amp, lfo in voices:
        prepared.append((
            loop_freq(freq),
            amp,
            TAU * (lfo / seconds),
            lfo,
        ))
    for i in range(count):
        t = i / float(sr)
        total = 0.0
        for freq, amp, omega, phase in prepared:
            tremble = 0.70 + 0.30 * math.sin(omega * t + phase)
            total += amp * tremble * math.sin(TAU * freq * t)
        buf[i] = total
    return buf


def upsample_into(dst, src, src_sr, dst_sr, gain=1.0):
    """线性插值升采样（源信号最高不到 500Hz，插值足够干净）。"""
    n = len(src)
    step = float(src_sr) / float(dst_sr)
    total = len(dst)
    for i in range(total):
        x = i * step
        j = int(x)
        frac = x - j
        a = src[j % n]
        b = src[(j + 1) % n]
        dst[i] += (a + (b - a) * frac) * gain


def add_pluck(buf, offset, freq, seconds, gain, seed_value):
    """Karplus-Strong 拨弦：接近古琴/琵琶的东方拨奏音色，叠加进环形缓冲。"""
    rng = random.Random(seed_value)
    period = max(2, int(round(SR / float(freq))))
    line = [rng.uniform(-1.0, 1.0) for _ in range(period)]
    total = max(1, int(seconds * SR))
    fade = int(total * 0.80)
    if fade < 1:
        fade = 1
    n = len(buf)
    index = offset % n
    line_index = 0
    damp = 0.9956
    for i in range(total):
        value = line[line_index]
        nxt = line[line_index + 1 if line_index + 1 < period else 0]
        line[line_index] = damp * 0.5 * (value + nxt)
        if i >= fade:
            value *= float(total - i) / float(total - fade)
        buf[index] += value * gain
        index += 1
        if index >= n:
            index = 0
        line_index += 1
        if line_index >= period:
            line_index = 0


def add_bell(buf, offset, freq, seconds, gain):
    """钟/磬：三个非整数泛音（1 / 2.76 / 5.4），尾部淡出。"""
    total = max(1, int(seconds * SR))
    n = len(buf)
    index = offset % n
    partials = ((1.0, 1.0, 1.7), (2.76, 0.42, 1.0), (5.40, 0.20, 0.55))
    fade = max(1, int(0.12 * SR))
    for i in range(total):
        t = i / float(SR)
        value = 0.0
        for ratio, amp, decay in partials:
            value += amp * math.exp(-t / decay) * math.sin(TAU * freq * ratio * t)
        left = total - i
        if left < fade:
            value *= left / float(fade)
        buf[index] += value * gain
        index += 1
        if index >= n:
            index = 0


def render_music(seconds=MUSIC_SECONDS, sr=SR):
    total = int(seconds * sr)
    buf = array.array("f", [0.0]) * total

    print("  [music] 铺底和声（低采样率渲染）…")
    pad = render_pad(PAD_SR, seconds)
    print("  [music] 插值到 %dHz…" % sr)
    upsample_into(buf, pad, PAD_SR, sr, PAD_GAIN)

    print("  [music] 拨弦声部…")
    d4 = 293.66
    f4 = 349.23
    g4 = 392.00
    a4 = 440.00
    c5 = 523.25
    d5 = 587.33
    melody = (
        (0.00, d4), (4.00, a4), (8.00, f4), (12.00, g4), (16.00, d5),
        (20.00, c5), (24.00, a4), (28.00, g4), (32.00, f4), (36.00, d4),
    )
    for number, (start, freq) in enumerate(melody):
        add_pluck(buf, int(start * sr), freq, 3.2, 0.30, 1000 + number * 7)
        add_pluck(buf, int(start * sr), freq * 0.5, 2.4, 0.10, 2000 + number * 13)

    print("  [music] 钟磬点缀…")
    bells = ((2.0, d5), (10.0, a4), (18.0, c5), (26.0, g4), (34.0, d5))
    for start, freq in bells:
        add_bell(buf, int(start * sr), freq, 2.6, 0.18)

    return buf


# ---------------------------------------------------------------- 战斗 BGM

def add_drum(buf, offset, freq_from, freq_to, seconds, gain, decay, seed_value):
    """合成鼓：下滑正弦 + 极短噪声击打，环形缓冲叠加。"""
    rng = random.Random(seed_value)
    total = max(1, int(seconds * SR))
    n = len(buf)
    index = offset % n
    phase = 0.0
    prev_noise = 0.0
    for i in range(total):
        t = i / float(SR)
        freq = freq_to + (freq_from - freq_to) * math.exp(-t / 0.035)
        phase += TAU * freq / float(SR)
        noise = rng.uniform(-1.0, 1.0)
        click = (noise - prev_noise) * math.exp(-t / 0.004) * 0.35
        prev_noise = noise
        value = math.tanh((math.sin(phase) * 0.9 + click) * 1.6) * math.exp(-t / decay)
        buf[index] += value * gain
        index += 1
        if index >= n:
            index = 0


def add_stab(buf, offset, freq, seconds, gain):
    """短促拨奏（八分音符 ostinato 用），比 Karplus-Strong 便宜。"""
    total = max(1, int(seconds * SR))
    n = len(buf)
    index = offset % n
    fade = max(1, int(0.04 * SR))
    for i in range(total):
        t = i / float(SR)
        envelope = math.exp(-t / (seconds * 0.30)) * (1.0 - math.exp(-t / 0.004))
        value = (math.sin(TAU * freq * t) * 0.70
                 + math.sin(TAU * freq * 2.0 * t) * 0.20
                 + math.sin(TAU * freq * 3.01 * t) * 0.08)
        left = total - i
        if left < fade:
            value *= left / float(fade)
        buf[index] += value * gain * envelope
        index += 1
        if index >= n:
            index = 0


def render_battle_music(seconds=BATTLE_SECONDS, sr=SR):
    """战斗 BGM：120BPM 太鼓 + D 羽五声八分 ostinato + 低音压迫层，紧张但低对比。"""
    total = int(seconds * sr)
    buf = array.array("f", [0.0]) * total
    bars = int(round(seconds / BATTLE_BAR))

    print("  [battle] 低音压迫层…")
    pad = array.array("f", [0.0]) * int(seconds * PAD_SR)
    prepared = []
    for freq, amp, lfo in ((73.42, 0.34, 2.0), (110.00, 0.18, 3.0), (174.61, 0.10, 5.0)):
        prepared.append((loop_freq(freq, seconds), amp, TAU * (lfo / seconds)))
    for i in range(len(pad)):
        t = i / float(PAD_SR)
        value = 0.0
        for freq, amp, omega in prepared:
            value += amp * (0.72 + 0.28 * math.sin(omega * t)) * math.sin(TAU * freq * t)
        pad[i] = value
    upsample_into(buf, pad, PAD_SR, sr, 0.42)

    print("  [battle] 太鼓律动 %d 小节…" % bars)
    for bar in range(bars):
        start = bar * BATTLE_BAR
        add_drum(buf, int((start + 0.00) * sr), 118.0, 47.0, 0.30, 0.55, 0.10, 300 + bar)
        add_drum(buf, int((start + 1.00) * sr), 96.0, 44.0, 0.24, 0.34, 0.08, 400 + bar)
        add_drum(buf, int((start + 1.50) * sr), 150.0, 60.0, 0.18, 0.26, 0.06, 500 + bar)
        if bar % 4 == 3:
            add_drum(buf, int((start + 1.75) * sr), 170.0, 70.0, 0.16, 0.30, 0.05, 600 + bar)

    print("  [battle] 五声 ostinato…")
    pattern = (293.66, 440.00, 349.23, 587.33, 392.00, 440.00, 349.23, 293.66)
    step = BATTLE_BEAT
    steps = int(round(seconds / step))
    for i in range(steps):
        start = i * step
        if start > seconds - 0.6:
            break
        freq = pattern[i % len(pattern)]
        add_stab(buf, int(start * sr), freq, 0.34, 0.115)
        if i % 4 == 0:
            add_stab(buf, int(start * sr), freq * 0.5, 0.50, 0.075)

    print("  [battle] 锣/重音…")
    for start, freq in ((0.0, 293.66), (18.0, 440.00), (34.0, 293.66)):
        add_bell(buf, int(start * sr), freq * 0.5, 2.0, 0.16)

    return buf


# ---------------------------------------------------------------- 音效

def sfx_click(sr=SR):
    """界面点击：木质短促点触。"""
    total = int(0.09 * sr)
    out = array.array("f", [0.0]) * total
    rng = random.Random(7)
    for i in range(total):
        t = i / float(sr)
        body = math.sin(TAU * 1760.0 * t) * math.exp(-t / 0.011)
        low = math.sin(TAU * 430.0 * t) * math.exp(-t / 0.030)
        tick = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0022) * 0.55
        out[i] = body * 0.50 + low * 0.42 + tick
    return out


def sfx_draw(sr=SR):
    """抽牌：纸牌摩擦 + 轻微滑动。"""
    total = int(0.30 * sr)
    out = array.array("f", [0.0]) * total
    rng = random.Random(11)
    low_pass = 0.0
    phase = 0.0
    for i in range(total):
        t = i / float(sr)
        coefficient = 0.10 + 0.55 * math.exp(-t / 0.10)
        low_pass += coefficient * (rng.uniform(-1.0, 1.0) - low_pass)
        envelope = (1.0 - math.exp(-t / 0.004)) * math.exp(-t / 0.10)
        freq = 520.0 - 180.0 * min(t / 0.30, 1.0)
        phase += TAU * freq / float(sr)
        out[i] = low_pass * envelope * 0.9 + math.sin(phase) * 0.12 * math.exp(-t / 0.07)
    return out


def sfx_summon(sr=SR):
    """召唤：220→680Hz 上行，带钟声拖尾。"""
    total = int(0.90 * sr)
    out = array.array("f", [0.0]) * total
    phase = 0.0
    for i in range(total):
        t = i / float(sr)
        freq = 220.0 + 460.0 * math.pow(t / 0.90, 1.5)
        phase += TAU * freq / float(sr)
        envelope = (1.0 - math.exp(-t / 0.03)) * math.exp(-t / 0.45)
        body = (math.sin(phase) * 0.62
                + math.sin(phase * 2.0) * 0.24
                + math.sin(phase * 3.0) * 0.12)
        out[i] = body * envelope
    for delay, gain in ((0.07, 0.30), (0.13, 0.22), (0.21, 0.14)):
        offset = int(delay * sr)
        for i in range(total - offset):
            out[i + offset] += out[i] * gain
    return out


def sfx_attack(sr=SR):
    """攻击：带啸叫的挥击。"""
    total = int(0.36 * sr)
    out = array.array("f", [0.0]) * total
    rng = random.Random(23)
    high_pass = 0.0
    previous = 0.0
    phase = 0.0
    for i in range(total):
        t = i / float(sr)
        noise = rng.uniform(-1.0, 1.0)
        high_pass = 0.92 * (high_pass + noise - previous)
        previous = noise
        freq = 780.0 - 560.0 * min(t / 0.28, 1.0)
        phase += TAU * freq / float(sr)
        envelope = (1.0 - math.exp(-t / 0.006)) * math.exp(-t / 0.09)
        value = high_pass * 0.55 + math.sin(phase) * 0.35
        out[i] = math.tanh(value * 1.8) * envelope
    return out


def sfx_damage(sr=SR):
    """受伤：低频闷响 + 噪声冲击。"""
    total = int(0.42 * sr)
    out = array.array("f", [0.0]) * total
    rng = random.Random(31)
    low_pass = 0.0
    phase = 0.0
    for i in range(total):
        t = i / float(sr)
        freq = 96.0 * math.exp(-t / 0.09) + 46.0
        phase += TAU * freq / float(sr)
        low_pass += 0.06 * (rng.uniform(-1.0, 1.0) - low_pass)
        envelope = math.exp(-t / 0.16)
        thud = math.sin(phase) * math.exp(-t / 0.11)
        out[i] = math.tanh((thud * 0.9 + low_pass * 1.6) * 2.2) * envelope
    return out


def sfx_win(sr=SR):
    """胜利：D 羽五声上行六音 + 余响。"""
    total = int(1.60 * sr)
    out = array.array("f", [0.0]) * total
    notes = ((0.00, 293.66), (0.10, 349.23), (0.20, 392.00),
             (0.30, 440.00), (0.42, 523.25), (0.56, 587.33))
    for start, freq in notes:
        offset = int(start * sr)
        for i in range(total - offset):
            t = i / float(sr)
            envelope = math.exp(-t / 0.55) * (1.0 - math.exp(-t / 0.008))
            value = (math.sin(TAU * freq * t) * 0.60
                     + math.sin(TAU * freq * 2.0 * t) * 0.22
                     + math.sin(TAU * freq * 3.0 * t) * 0.10)
            out[offset + i] += value * envelope
    for delay, gain in ((0.11, 0.26), (0.19, 0.16), (0.31, 0.09)):
        offset = int(delay * sr)
        for i in range(total - offset):
            out[i + offset] += out[i] * gain
    return out


def sfx_defeat(sr=SR):
    """失败：D 羽下行四音（D4→A3→F3→D3）+ 低频余响，2.20s。"""
    total = int(2.20 * sr)
    out = array.array("f", [0.0]) * total
    notes = ((0.00, 293.66), (0.45, 220.00), (0.90, 174.61), (1.35, 146.83))
    for start, freq in notes:
        offset = int(start * sr)
        for i in range(total - offset):
            t = i / float(sr)
            envelope = math.exp(-t / 0.85) * (1.0 - math.exp(-t / 0.010))
            value = (math.sin(TAU * freq * t) * 0.55
                     + math.sin(TAU * freq * 0.5 * t) * 0.22
                     + math.sin(TAU * freq * 1.5 * t) * 0.10)
            out[offset + i] += value * envelope
    phase = 0.0
    for i in range(int(0.9 * sr)):
        t = i / float(sr)
        phase += TAU * (58.0 * math.exp(-t / 0.12) + 40.0) / float(sr)
        out[i] += math.sin(phase) * math.exp(-t / 0.22) * 0.35
    for delay, gain in ((0.13, 0.22), (0.27, 0.13)):
        offset = int(delay * sr)
        for i in range(total - offset):
            out[i + offset] += out[i] * gain
    return out


def sfx_turn_start(sr=SR):
    """回合开始：低鼓 + 两声钟，0.60s。"""
    total = int(0.60 * sr)
    out = array.array("f", [0.0]) * total
    add_drum(out, 0, 120.0, 52.0, 0.30, 0.55, 0.09, 71)
    add_bell(out, 0, 587.33, 0.55, 0.30)
    add_bell(out, int(0.16 * sr), 880.00, 0.42, 0.22)
    return out


def sfx_block(sr=SR):
    """护盾/格挡：金属短促撞击，0.30s。"""
    total = int(0.30 * sr)
    out = array.array("f", [0.0]) * total
    rng = random.Random(53)
    for i in range(total):
        t = i / float(sr)
        envelope = math.exp(-t / 0.075) * (1.0 - math.exp(-t / 0.003))
        value = (math.sin(TAU * 620.0 * t) * 0.55
                 + math.sin(TAU * 931.0 * t) * 0.32
                 + math.sin(TAU * 1480.0 * t) * 0.16)
        value += rng.uniform(-1.0, 1.0) * math.exp(-t / 0.006) * 0.40
        out[i] = math.tanh(value * 1.4) * envelope
    return out


def sfx_back(sr=SR):
    """按钮返回：短促下滑轻响，0.12s。"""
    total = int(0.12 * sr)
    out = array.array("f", [0.0]) * total
    phase = 0.0
    for i in range(total):
        t = i / float(sr)
        freq = 880.0 - 420.0 * min(t / 0.12, 1.0)
        phase += TAU * freq / float(sr)
        envelope = math.exp(-t / 0.035) * (1.0 - math.exp(-t / 0.002))
        out[i] = math.sin(phase) * envelope * 0.60
    return out


# ---------------------------------------------------------------- 入口

SFX_JOBS = (
    ("click", sfx_click, 0.80, 0.002, 0.012),
    ("draw", sfx_draw, 0.74, 0.002, 0.020),
    ("summon", sfx_summon, 0.86, 0.002, 0.030),
    ("attack", sfx_attack, 0.86, 0.002, 0.020),
    ("damage", sfx_damage, 0.88, 0.002, 0.030),
    ("win", sfx_win, 0.85, 0.002, 0.060),
    ("defeat", sfx_defeat, 0.82, 0.002, 0.060),
    ("turn_start", sfx_turn_start, 0.84, 0.002, 0.040),
    ("block", sfx_block, 0.80, 0.002, 0.020),
    ("back", sfx_back, 0.72, 0.002, 0.015),
)


def main(argv):
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if "--out" in argv:
        index = argv.index("--out")
        if index + 1 < len(argv):
            root = argv[index + 1]

    print("九霄灵策 · 程序化音频生成")
    print("输出目录：%s" % os.path.abspath(root))
    started = time.time()

    print("[1/3] 主界面氛围音乐（%.2fs 无缝循环）" % MUSIC_SECONDS)
    music = render_music()
    write_wav(os.path.join(root, "music", "main_theme.wav"), music, SR, 0.86)

    print("[2/3] 战斗 BGM（%.2fs / %d BPM 无缝循环）" % (BATTLE_SECONDS, int(BATTLE_BPM)))
    battle = render_battle_music()
    write_wav(os.path.join(root, "music", "battle_theme.wav"), battle, SR, 0.88)

    print("[3/3] 音效 %d 个" % len(SFX_JOBS))
    for name, make, peak, fade_in, fade_out in SFX_JOBS:
        samples = make()
        write_wav(os.path.join(root, "sfx", name + ".wav"), samples, SR, peak, fade_in, fade_out)

    print("完成，用时 %.1fs" % (time.time() - started))
    print("下一步：重开一次 Godot 编辑器（或 --import）让 .wav 生成导入资源。")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
