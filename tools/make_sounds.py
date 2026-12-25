#!/usr/bin/env python3
"""Makes the sword sounds in art/sfx/ from scratch, so they need no credit line:
    python3 tools/make_sounds.py
grunt.wav is a short voiced "hup!" (a buzzing voice shaped into an "uh" vowel), and
swish.wav is a burst of hiss whose pitch sweeps up and back down, like a blade
cutting the air."""
import wave
from pathlib import Path
import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "art" / "sfx"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7)      # fixed seed, so the files come out the same each run


def bandpass(x, center, q):
    """A two-pole resonant filter. center can change over time (an array)."""
    center = np.broadcast_to(center, x.shape)
    y = np.zeros_like(x)
    y1 = y2 = x1 = x2 = 0.0
    for i in range(len(x)):
        w = 2 * np.pi * center[i] / RATE
        alpha = np.sin(w) / (2 * q)
        b0, b2, a0 = alpha, -alpha, 1 + alpha
        a1, a2 = -2 * np.cos(w), 1 - alpha
        y0 = (b0 * x[i] + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x[i], y1, y0
        y[i] = y0
    return y


def envelope(n, attack, release):
    t = np.arange(n) / RATE
    up = np.clip(t / attack, 0, 1)
    down = np.clip((t[-1] - t) / release, 0, 1)
    return up * down


def save(name, x):
    x = x / np.max(np.abs(x)) * 0.8
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype(np.int16).tobytes())


def grunt():
    n = int(0.2 * RATE)
    t = np.arange(n) / RATE
    pitch = 150 - 45 * (t / t[-1])                 # the voice drops as the effort ends
    phase = np.cumsum(pitch / RATE)
    buzz = (phase % 1.0) * 2 - 1                   # a sawtooth, like vocal folds buzzing
    buzz += 0.25 * rng.standard_normal(n)          # some breath
    voice = sum(g * bandpass(buzz, f, q) for f, q, g in [(640, 6, 1.0), (1190, 8, 0.5), (2390, 10, 0.25)])
    return voice * envelope(n, 0.012, 0.11) ** 1.5


def swish():
    n = int(0.26 * RATE)
    t = np.arange(n) / (n - 1)                     # 0 to 1 across the sound
    sweep = 700 + 3800 * np.sin(np.pi * np.clip(t * 1.1, 0, 1)) ** 2
    hiss = bandpass(rng.standard_normal(n), sweep, 2.5)
    return hiss * np.sin(np.pi * t) ** 2


save("grunt.wav", grunt())
save("swish.wav", swish())
print("Made", ", ".join(p.name for p in OUT.glob("*.wav")))
