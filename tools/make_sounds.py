#!/usr/bin/env python3
"""Makes the sword sounds in art/sfx/ from scratch, so they need no credit line:
    python3 tools/make_sounds.py
grunt.wav is a sharp, high "ahh!" like a karate shout (a voice shaped into an "ah" vowel), and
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
    """A sharp, high "ahh!" like a karate shout."""
    n = int(0.3 * RATE)
    t = np.arange(n) / RATE
    # The pitch jumps up fast, holds with a little shake, then falls away at the end.
    pitch = 270 + 90 * np.clip(t / 0.04, 0, 1) - 110 * np.clip((t - 0.17) / 0.13, 0, 1)
    pitch *= 1 + 0.015 * np.sin(2 * np.pi * 7 * t)
    phase = np.cumsum(pitch / RATE) % 1.0
    pulses = np.exp(-phase * 9.0) - 0.11             # sharp pulses, brighter than a buzz
    pulses += 0.06 * rng.standard_normal(n)         # a little breath
    voice = sum(g * bandpass(pulses, f, q) for f, q, g in
                [(850, 5, 1.0), (1250, 7, 0.7), (2700, 9, 0.35), (3500, 10, 0.15)])  # an "ah" vowel
    voice = np.tanh(voice / np.max(np.abs(voice)) * 2.2)   # a bit of strain, like shouting
    return voice * envelope(n, 0.006, 0.12)


def swish():
    n = int(0.26 * RATE)
    t = np.arange(n) / (n - 1)                     # 0 to 1 across the sound
    sweep = 700 + 3800 * np.sin(np.pi * np.clip(t * 1.1, 0, 1)) ** 2
    hiss = bandpass(rng.standard_normal(n), sweep, 2.5)
    return hiss * np.sin(np.pi * t) ** 2


save("grunt.wav", grunt())
save("swish.wav", swish())
print("Made", ", ".join(p.name for p in OUT.glob("*.wav")))
