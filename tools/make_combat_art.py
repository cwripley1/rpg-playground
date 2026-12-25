#!/usr/bin/env python3
"""Makes the combat sounds and the hit burst from scratch, so they need no credit line:
    python3 tools/make_combat_art.py
art/sfx/growl.wav  a low, raspy growl: a buzzing voice that rattles about 28 times a
                   second, rising a little and falling away, with breath mixed in.
art/sfx/hit.wav    a punchy hit: a short crack of noise over a thump that drops in pitch.
art/sfx/fall.wav   a falling whistle that slides down in pitch, then a soft, far-off thud.
art/fx/hit_burst.png  five 16 x 16 frames of a small explosion: a white-hot flash that
                   grows into an orange ring with sparks, then fades to smoke."""
import math
import wave
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

RATE = 22050
ROOT = Path(__file__).resolve().parent.parent / "art"
rng = np.random.default_rng(11)     # fixed seed, so the files come out the same each run


def lowpass(x, cutoff):
    a = math.exp(-2 * math.pi * cutoff / RATE)
    y = np.zeros_like(x)
    prev = 0.0
    for i, v in enumerate(x):
        prev = (1 - a) * v + a * prev
        y[i] = prev
    return y


def bandpass(x, center, q):
    y = np.zeros_like(x)
    y1 = y2 = x1 = x2 = 0.0
    w = 2 * np.pi * center / RATE
    alpha = np.sin(w) / (2 * q)
    b0, b2, a0 = alpha, -alpha, 1 + alpha
    a1, a2 = -2 * np.cos(w), 1 - alpha
    for i in range(len(x)):
        y0 = (b0 * x[i] + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x[i], y1, y0
        y[i] = y0
    return y


def save(name, x):
    x = x / np.max(np.abs(x)) * 0.85
    path = ROOT / "sfx" / name
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype(np.int16).tobytes())


def growl():
    n = int(0.55 * RATE)
    t = np.arange(n) / RATE
    # A low voice that rises a little, then sags at the end.
    pitch = 78 + 22 * np.clip(t / 0.15, 0, 1) - 30 * np.clip((t - 0.3) / 0.25, 0, 1)
    pitch *= 1 + 0.04 * np.sin(2 * np.pi * 5 * t)
    phase = np.cumsum(pitch / RATE) % 1.0
    buzz = 2 * phase - 1                           # a sawtooth: rough and full
    # The rasp: the voice rattles on and off about 28 times a second, unevenly.
    rattle_rate = 28 + 6 * rng.standard_normal(n).cumsum() / np.sqrt(n)
    rattle = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(rattle_rate / RATE)))
    rattle = lowpass(rattle, 160)
    breath = rng.standard_normal(n)
    voice = buzz * (0.35 + 0.65 * rattle) + 0.35 * breath * rattle
    # Shape it into a throaty "grrr" with a few resonances.
    shaped = sum(g * bandpass(voice, f, q) for f, q, g in
                 [(260, 3, 1.0), (520, 4, 0.8), (1100, 5, 0.35), (2400, 6, 0.12)])
    env = np.clip(t / 0.05, 0, 1) * np.clip((t[-1] - t) / 0.18, 0, 1)
    save("growl.wav", shaped * env)


def hit():
    n = int(0.22 * RATE)
    t = np.arange(n) / RATE
    # A thump whose pitch drops fast, like a punch landing.
    pitch = 55 + 140 * np.exp(-t / 0.025)
    thump = np.sin(2 * np.pi * np.cumsum(pitch / RATE)) * np.exp(-t / 0.07)
    # A crack of bright noise right at the start.
    crack = bandpass(rng.standard_normal(n), 2600, 1.2) * np.exp(-t / 0.018)
    crunch = lowpass(rng.standard_normal(n), 900) * np.exp(-t / 0.05)
    save("hit.wav", 1.0 * thump + 0.9 * crack + 0.6 * crunch)


def outlined(im):
    src = im.load()
    out = im.copy()
    dst = out.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            near = [src[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                    if 0 <= x + dx < w and 0 <= y + dy < h]
            if any(p[3] > 200 for p in near):
                dst[x, y] = (60, 30, 25, 255)
    return out


def burst():
    size, frames, scale = 16, 5, 4      # drawn 4x bigger, then shrunk with no smoothing
    sheet = Image.new("RGBA", (size * frames, size), (0, 0, 0, 0))
    big = size * scale
    c = big / 2
    spark_angles = [0.3, 1.5, 2.6, 3.7, 4.7, 5.6]
    for f in range(frames):
        im = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        grow = [0.22, 0.42, 0.62, 0.78, 0.9][f]
        r = grow * c
        if f <= 1:
            d.ellipse([c - r, c - r, c + r, c + r], fill=(240, 120, 40, 255))
            r1 = r - scale * 1.5
            d.ellipse([c - r1, c - r1, c + r1, c + r1], fill=(255, 215, 80, 255))
            r2 = r * 0.45
            d.ellipse([c - r2, c - r2, c + r2, c + r2], fill=(255, 255, 235, 255))
        elif f <= 3:
            width = int(scale * (4 if f == 2 else 2.5))
            d.ellipse([c - r, c - r, c + r, c + r], outline=(240, 120, 40, 255), width=width)
            ri = r - width
            d.ellipse([c - ri, c - ri, c + ri, c + ri], outline=(255, 210, 80, 255), width=scale * 2)
            if f == 2:
                core = r * 0.35
                d.ellipse([c - core, c - core, c + core, c + core], fill=(255, 240, 180, 255))
        else:
            for a in spark_angles:      # puffs of smoke where the ring was
                x, y = c + math.cos(a) * r * 0.8, c + math.sin(a) * r * 0.8
                p = scale * 2
                d.ellipse([x - p, y - p, x + p, y + p], fill=(120, 110, 100, 170))
        if 1 <= f <= 3:
            for a in spark_angles:      # sparks flying out
                inner, outer = r * 1.0, min(c - 2, r * 1.0 + scale * 3)
                d.line([c + math.cos(a) * inner, c + math.sin(a) * inner,
                        c + math.cos(a) * outer, c + math.sin(a) * outer],
                       fill=(255, 230, 120, 255), width=scale)
        small = im.resize((size, size), Image.NEAREST)
        if f < frames - 1:
            small = outlined(small)     # a dark edge, so it shows on light and orange ground
        sheet.paste(small, (f * size, 0))
    (ROOT / "fx").mkdir(exist_ok=True)
    sheet.save(ROOT / "fx" / "hit_burst.png")


def fall():
    n = int(0.7 * RATE)
    t = np.arange(n) / RATE
    # A whistle that slides down, getting quieter as it falls away.
    pitch = 1100 * np.exp(-t / 0.28) + 180
    whistle = np.sin(2 * np.pi * np.cumsum(pitch / RATE))
    whistle += 0.3 * np.sin(2 * np.pi * np.cumsum(2 * pitch / RATE))
    whistle *= np.clip(t / 0.02, 0, 1) * np.clip((0.55 - t) / 0.2, 0, 1) * (1 - 0.6 * t / 0.55)
    # A soft thud from far down, at the end.
    land = np.clip(t - 0.56, 0, None)
    thud = np.sin(2 * np.pi * (70 * land - 60 * land ** 2)) * np.exp(-land / 0.04) * (t >= 0.56)
    thud += lowpass(rng.standard_normal(n), 500) * np.exp(-land / 0.03) * (t >= 0.56) * 0.6
    save("fall.wav", 0.55 * whistle + 0.7 * thud)


growl()
hit()
burst()
fall()
