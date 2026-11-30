#!/usr/bin/env python3
"""Procedural dark-fantasy card art for missing 九霄灵策 cards.

This is a deterministic, offline fallback for the 157 cards without commissioned
art.  It deliberately matches the existing card-art palette/composition:
600x800 portrait, dark muted background, one glowing faction focal, ink/mist
texture, gold seal.  It is not a replacement for a real illustration pass.
"""
from __future__ import annotations

import hashlib
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
CARD_DATA = ROOT / "data" / "cards.json"
MANIFEST = ROOT / "data" / "art_manifest.json"
OUT = ROOT / "assets" / "cards"
W, H = 600, 800

PALETTES = {
    "玄门": ((6, 18, 22), (18, 70, 68), (204, 166, 82), (75, 45, 110)),
    "四海": ((4, 18, 30), (14, 82, 118), (84, 210, 224), (32, 58, 108)),
    "山精": ((8, 24, 16), (38, 92, 48), (194, 158, 78), (26, 52, 34)),
    "九幽": ((15, 10, 24), (68, 34, 104), (174, 95, 192), (35, 22, 42)),
    "雷部": ((25, 20, 18), (116, 76, 28), (244, 203, 105), (46, 68, 118)),
    "中立": ((13, 18, 20), (56, 78, 72), (196, 174, 120), (45, 46, 50)),
}

MOTIFS = (
    ("龙", "dragon"), ("螭", "dragon"), ("蛟", "dragon"), ("潮", "dragon"),
    ("狐", "fox"), ("月", "fox"), ("星", "astral"), ("观星", "astral"),
    ("雷", "thunder"), ("霆", "thunder"), ("电", "thunder"),
    ("鬼", "ghost"), ("魂", "ghost"), ("冥", "ghost"), ("幽", "ghost"),
    ("山", "mountain"), ("岭", "mountain"), ("森", "mountain"), ("鹿", "beast"),
    ("猿", "beast"), ("虎", "beast"), ("兽", "beast"), ("灵", "beast"),
    ("剑", "sword"), ("符", "seal"), ("阵", "seal"), ("灯", "lantern"),
)


def sha(s: str) -> bytes:
    return hashlib.sha256(s.encode("utf-8")).digest()


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(size, top, bottom):
    w, h = size
    im = Image.new("RGB", (1, h))
    px = im.load()
    for y in range(h):
        px[0, y] = lerp(top, bottom, y / max(1, h - 1))
    return im.resize((w, h))


def add_radial(im, color, cx, cy, radius, strength=0.55):
    glow = Image.new("RGB", im.size, (0, 0, 0))
    d = ImageDraw.Draw(glow)
    for i in range(12, 0, -1):
        r = int(radius * i / 12)
        alpha = int(255 * strength * (1 - i / 13) ** 2)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=tuple(int(c * alpha / 255) for c in color))
    glow = glow.filter(ImageFilter.GaussianBlur(radius * 0.16))
    return Image.blend(im, Image.composite(glow, im, glow.convert("L")), 0.72)


def ridge(seed, y_base, amp, color):
    rng = random.Random(seed)
    pts = [(0, y_base)]
    y = y_base
    for x in range(0, W + 80, 80):
        y = max(H * 0.36, min(H * 0.88, y + rng.uniform(-amp, amp)))
        pts.append((x, y))
    pts += [(W, y_base), (W, H), (0, H)]
    return pts


def draw_landscape(im, pal, seed):
    d = ImageDraw.Draw(im, "RGBA")
    dark = tuple(int(c * 0.32) for c in pal[0])
    mid = tuple(int(c * 0.42) for c in pal[1])
    for i, (amp, alpha, yy) in enumerate(((70, 150, 520), (45, 120, 585), (28, 95, 650))):
        col = dark if i < 2 else mid
        d.polygon(ridge(seed + i * 7, yy, amp, col), fill=(*col, alpha))
    # mist bands
    for i in range(7):
        y = 330 + i * 55 + random.Random(seed + i).randint(-20, 20)
        h = 10 + i * 3
        d.rectangle((0, y, W, y + h), fill=(*pal[2], 10 + i * 2))
    return im.filter(ImageFilter.GaussianBlur(0.4))


def dragon(overlay, pal, seed):
    d = ImageDraw.Draw(overlay)
    rng = random.Random(seed)
    base = (270, 460)
    path = []
    for i in range(40):
        t = i / 39
        x = 90 + t * 430
        y = 600 - t * 430 + math.sin(t * math.pi * 2.4 + rng.random()) * 36
        path.append((x, y))
    # body: tapered circles along the spine
    for i, (x, y) in enumerate(path):
        r = 34 * (1 - i / 55) + 6
        d.ellipse((x - r, y - r, x + r, y + r), fill=pal[1] + (230,))
        if i % 4 == 0:
            d.ellipse((x - r * 0.45, y - r * 0.45, x + r * 0.45, y + r * 0.45), fill=pal[2] + (70,))
    # head
    hx, hy = path[-1]
    d.polygon([(hx - 30, hy + 10), (hx + 8, hy - 22), (hx + 46, hy - 6), (hx + 45, hy + 24), (hx + 4, hy + 38)], fill=pal[1] + (255,))
    d.polygon([(hx + 42, hy - 2), (hx + 82, hy + 8), (hx + 43, hy + 18)], fill=pal[1] + (255,))
    for a in (-1, 1):
        d.line((hx + 5, hy - 24, hx + 20 * a - 38, hy - 62), fill=pal[2] + (220,), width=5)
        d.line((hx + 40, hy + 8, hx + 96, hy + 30 * a), fill=pal[2] + (150,), width=2)
    d.ellipse((hx + 20, hy - 6, hx + 30, hy + 4), fill=(255, 226, 140, 255))
    # claws
    for _ in range(3):
        x = rng.uniform(220, 420)
        y = rng.uniform(580, 710)
        d.line((x, y, x - 50, y + 32), fill=pal[2] + (150,), width=3)


def robed_figure(overlay, pal, seed, ghost=False):
    d = ImageDraw.Draw(overlay)
    cx = 300
    # halo / constellation
    for r, a in ((180, 24), (145, 18)):
        d.ellipse((cx - r, 150, cx + r, 150 + r * 2), outline=pal[2] + (a,), width=2)
    # head + robe silhouette
    head = (cx - 34, 235, cx + 34, 310)
    d.ellipse(head, fill=pal[1] + (235,))
    d.polygon([(cx - 80, 320), (cx + 80, 320), (cx + 148, 710), (cx - 148, 710)], fill=pal[0] + (245,))
    d.polygon([(cx - 58, 330), (cx + 58, 330), (cx + 28, 690), (cx - 28, 690)], fill=pal[1] + (160,))
    # sleeves
    d.line((cx - 52, 390, cx - 150, 530), fill=pal[1] + (220,), width=28)
    d.line((cx + 52, 390, cx + 150, 530), fill=pal[1] + (220,), width=28)
    # face / eyes glow
    if ghost:
        d.ellipse((cx - 30, 252, cx - 4, 274), fill=(20, 10, 30, 240))
        d.ellipse((cx + 4, 252, cx + 30, 274), fill=(20, 10, 30, 240))
        d.ellipse((cx - 22, 260, cx - 12, 270), fill=(200, 120, 255, 255))
        d.ellipse((cx + 12, 260, cx + 22, 270), fill=(200, 120, 255, 255))
    else:
        d.ellipse((cx - 20, 258, cx - 10, 268), fill=pal[2] + (255,))
        d.ellipse((cx + 10, 258, cx + 20, 268), fill=pal[2] + (255,))
    # ornate trim
    d.arc((cx - 60, 350, cx + 60, 500), 200, 340, fill=pal[2] + (160,), width=3)
    d.line((cx, 360, cx, 690), fill=pal[2] + (90,), width=2)
    if ghost:
        for i in range(3):
            lx = cx - 120 + i * 100
            ly = 460 + i * 35
            d.rectangle((lx - 10, ly - 22, lx + 10, ly + 14), fill=(240, 180, 90, 180))
            d.line((lx, ly - 38, lx, ly - 22), fill=(220, 160, 80, 180), width=2)


def beast(overlay, pal, seed):
    d = ImageDraw.Draw(overlay)
    rng = random.Random(seed)
    cx, cy = 300, 500
    d.ellipse((cx - 165, cy - 70, cx + 165, cy + 135), fill=pal[1] + (220,))
    d.ellipse((cx - 235, cy - 155, cx - 25, cy + 15), fill=pal[1] + (235,))
    for i in range(4):
        x = cx - 100 + i * 65
        d.line((x, cy + 85, x - rng.uniform(20, 50), cy + 260), fill=pal[1] + (220,), width=18)
    for i in range(3):
        d.line((cx - 180 + i * 22, cy - 130, cx - 230 + i * 26, cy - 250), fill=pal[2] + (170,), width=6)
    d.ellipse((cx - 190, cy - 125, cx - 170, cy - 105), fill=pal[2] + (255,))
    d.polygon([(cx + 40, cy - 180), (cx + 90, cy - 300), (cx + 125, cy - 170)], fill=pal[2] + (130,))
    d.polygon([(cx + 120, cy - 185), (cx + 205, cy - 270), (cx + 190, cy - 145)], fill=pal[2] + (100,))


def magic_seal(overlay, pal, seed, trap=False):
    d = ImageDraw.Draw(overlay)
    cx, cy, r = 300, 430, 190
    a = pal[2] + (170,)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=a, width=4)
    d.ellipse((cx - r * 0.76, cy - r * 0.76, cx + r * 0.76, cy + r * 0.76), outline=pal[1] + (150,), width=2)
    for i in range(8 if not trap else 3):
        ang = i * math.tau / (8 if not trap else 3) + seed % 7 * 0.1
        x1 = cx + math.cos(ang) * r * 0.78
        y1 = cy + math.sin(ang) * r * 0.78
        x2 = cx + math.cos(ang + math.tau / 8) * r * 0.78
        y2 = cy + math.sin(ang + math.tau / 8) * r * 0.78
        d.line((x1, y1, x2, y2), fill=a, width=2)
    # central focus
    for rr, aa in ((84, 70), (58, 110), (34, 190)):
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=pal[1] + (aa,))
    d.ellipse((cx - 24, cy - 24, cx + 24, cy + 24), fill=(255, 232, 160, 240))
    # talisman strips
    for i in range(5):
        x = 80 + i * 110
        d.rounded_rectangle((x, 600 - i % 2 * 20, x + 18, 720), radius=3, fill=pal[2] + (120,), outline=pal[2] + (200,), width=1)


def torii(overlay, pal, seed):
    d = ImageDraw.Draw(overlay)
    cx = 300
    a = pal[2] + (190,)
    d.rectangle((cx - 170, 320, cx - 150, 660), fill=pal[0] + (250,))
    d.rectangle((cx + 150, 320, cx + 170, 660), fill=pal[0] + (250,))
    d.rectangle((cx - 230, 300, cx + 230, 330), fill=a)
    d.rectangle((cx - 190, 355, cx + 190, 375), fill=a)
    d.arc((cx - 110, 180, cx + 110, 400), 180, 360, fill=a, width=6)
    for i in range(5):
        y = 460 + i * 38
        d.line((cx - 210, y, cx - 120, y + 12), fill=pal[1] + (100,), width=2)
        d.line((cx + 120, y + 12, cx + 210, y), fill=pal[1] + (100,), width=2)


def add_particles(im, pal, seed):
    d = ImageDraw.Draw(im, "RGBA")
    rng = random.Random(seed)
    for _ in range(120):
        x, y = rng.randrange(W), rng.randrange(H)
        r = rng.uniform(0.5, 2.2)
        col = pal[2] if rng.random() < 0.3 else (220, 230, 240)
        a = rng.randint(20, 120)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(*col, a))


def vignette(im):
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.ellipse((-W * 0.18, -H * 0.18, W * 1.18, H * 1.18), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(95))
    dark = Image.new("RGB", (W, H), (0, 0, 0))
    return Image.composite(im, dark, mask)


def seal(im, pal, seed):
    d = ImageDraw.Draw(im, "RGBA")
    x, y = 520, 80
    d.ellipse((x - 34, y - 34, x + 34, y + 34), fill=(8, 10, 12, 170), outline=pal[2] + (210,), width=2)
    rng = random.Random(seed)
    for i in range(4):
        a = rng.uniform(0, math.tau)
        d.line((x - 12, y - 12, x + math.cos(a) * 24, y + math.sin(a) * 24), fill=pal[2] + (170,), width=2)


def make(card):
    cid = card["id"]
    seed = int.from_bytes(sha(cid)[:4], "big")
    faction = card.get("faction") or "中立"
    pal = PALETTES.get(faction, PALETTES["中立"])
    rng = random.Random(seed)
    im = gradient((W, H), pal[0], (2, 3, 5))
    im = add_radial(im, pal[1], 300 + rng.randint(-80, 80), 330 + rng.randint(-60, 60), 330, 0.55)
    im = draw_landscape(im, pal, seed)
    subject = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    name = card.get("name", "")
    ctype = card.get("type", "")
    if ctype == "monster":
        kind = next((k for ch, k in MOTIFS if ch in name or ch in (card.get("text") or "")), "beast")
        if kind == "dragon":
            dragon(subject, pal, seed)
        elif kind == "ghost":
            robed_figure(subject, pal, seed, ghost=True)
        elif kind == "fox" or kind == "astral" or kind == "sword":
            robed_figure(subject, pal, seed, ghost=False)
        elif kind == "thunder":
            robed_figure(subject, pal, seed, ghost=False)
            d = ImageDraw.Draw(subject)
            for i in range(4):
                x = 120 + i * 120
                d.line((x, 90, x + 35, 240, x - 15, 360), fill=pal[2] + (180,), width=3)
        else:
            beast(subject, pal, seed)
    elif ctype == "field":
        torii(subject, pal, seed)
        magic_seal(subject, pal, seed)
    elif ctype == "trap":
        magic_seal(subject, pal, seed, trap=True)
    else:
        magic_seal(subject, pal, seed)
    # rim light: shift silhouette a few pixels and glow
    glow = subject.filter(ImageFilter.GaussianBlur(15))
    im = Image.alpha_composite(im.convert("RGBA"), glow)
    im = Image.alpha_composite(im, subject)
    im = Image.alpha_composite(im, Image.new("RGBA", (W, H), (0, 0, 0, 0)))
    im = add_particles(im.convert("RGB"), pal, seed)
    im = vignette(im)
    im = im.filter(ImageFilter.UnsharpMask(radius=1.2, percent=90, threshold=3))
    seal(im, pal, seed)
    return im.convert("RGB")


def main():
    cards = json.loads(CARD_DATA.read_text(encoding="utf-8"))
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    art = manifest.setdefault("cards", {})
    OUT.mkdir(parents=True, exist_ok=True)
    made = 0
    for card in cards:
        cid = card["id"]
        if cid in art and (OUT / f"{cid}.webp").exists():
            continue
        im = make(card)
        im.save(OUT / f"{cid}.webp", "WEBP", quality=90, method=6)
        art[cid] = f"res://assets/cards/{cid}.webp"
        made += 1
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"generated {made} card arts; manifest entries={len(art)}")


if __name__ == "__main__":
    main()
