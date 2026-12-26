#!/usr/bin/env python3
"""Generates crunchy sword-hit and enemy-death WAV sound effects from scratch
(pure Python stdlib, no numpy required) into art/sfx/:
    python3 tools/make_combat_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "art" / "sfx"
OUT.mkdir(parents=True, exist_ok=True)


def bandpass(samples, center_fn, q):
    """Two-pole resonant bandpass filter with optional time-varying center frequency."""
    out = [0.0] * len(samples)
    y1 = y2 = x1 = x2 = 0.0
    two_pi_over_r = 2.0 * math.pi / RATE
    for i, x0 in enumerate(samples):
        fc = center_fn(i) if callable(center_fn) else center_fn
        w = max(0.01, min(math.pi - 0.01, two_pi_over_r * fc))
        alpha = math.sin(w) / (2.0 * q)
        a0 = 1.0 + alpha
        a1 = -2.0 * math.cos(w)
        a2 = 1.0 - alpha
        y0 = (alpha * (x0 - x2) - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
        out[i] = y0
    return out


def save_wav(name, samples, peak=0.88):
    max_abs = max((abs(s) for s in samples), default=1.0) or 1.0
    scale = peak / max_abs
    pcm = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * scale))
        pcm += struct.pack("<h", int(v * 32767))
    path = OUT / name
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm)
    print(f"wrote {path.name}: {len(samples)} frames ({len(samples)/RATE:.2f}s)")


def make_sword_crunch():
    """Punchy, crispy, armored-crunch sword hit (~0.24s)."""
    rng = random.Random(42)
    n = int(0.24 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]

    # Multi-band crunch layers (rapid crackle grains + high crisp snap)
    crunch_lo = bandpass(noise, lambda i: 780.0 - 380.0 * (i / n), 1.8)
    crunch_mid = bandpass(noise, lambda i: 2100.0 - 1100.0 * (i / n), 1.5)
    crunch_hi = bandpass(noise, lambda i: 3800.0 - 1600.0 * (i / n), 2.0)

    out = [0.0] * n
    phase_thump = 0.0
    phase_clang1 = 0.0
    phase_clang2 = 0.0
    held = 0.0

    for i in range(n):
        t = i / RATE
        u = i / n

        # 1. Sub-body thump (190 Hz -> 58 Hz pitch drop)
        freq = 58.0 + 132.0 * math.exp(-t * 28.0)
        phase_thump += 2.0 * math.pi * freq / RATE
        thump = math.sin(phase_thump) * math.exp(-t * 22.0)

        # 2. Jagged crunch crackle bursts (sounds like armor/bone cracking under a blade!)
        crackle = (
            math.exp(-t * 24.0) * (0.55 + 0.45 * math.sin(t * 2.0 * math.pi * 68.0) ** 2)
            + 0.45 * math.exp(-max(0.0, t - 0.032) * 32.0)
            + 0.30 * math.exp(-max(0.0, t - 0.068) * 36.0)
        )
        raw_crunch = (crunch_lo[i] * 1.4 + crunch_mid[i] * 2.0 + crunch_hi[i] * 1.2) * crackle
        # Subtle sample-and-hold grit on first 100ms for crispy retro crunch texture
        if i % 3 == 0:
            held = raw_crunch
        gritty = raw_crunch * 0.65 + held * 0.35

        # 3. Brief metallic blade bite
        phase_clang1 += 2.0 * math.pi * 1180.0 / RATE
        phase_clang2 += 2.0 * math.pi * 1790.0 / RATE
        clang = (math.sin(phase_clang1) * 0.6 + math.sin(phase_clang2) * 0.4) * math.exp(-t * 48.0)

        # Mix & soft-clip for fat punch
        mix = thump * 0.72 + gritty * 1.05 + clang * 0.18
        if u < 0.012:
            mix *= u / 0.012
        mix *= math.exp(-max(0.0, u - 0.55) * 4.2)
        out[i] = math.tanh(mix * 2.6)

    save_wav("sword_crunch.wav", out, peak=0.90)


def make_enemy_death():
    """Dramatic enemy defeat sound: wet crunch burst, dropping monstrous groan, and mist hiss (~0.62s)."""
    rng = random.Random(108)
    n = int(0.62 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]

    hiss_sweep = bandpass(noise, lambda i: 2200.0 * ((1.0 - i / n) ** 1.3) + 320.0, 1.4)
    pop_noise = bandpass(noise, lambda i: 650.0 * math.exp(-(i / RATE) * 14.0) + 180.0, 1.2)

    # Monstrous vocal pulse train descending in pitch
    pulses = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = 54.0 + 215.0 * math.exp(-t * 4.8)
        f *= 1.0 + 0.03 * math.sin(2.0 * math.pi * 11.0 * t)
        ph = (ph + f / RATE) % 1.0
        pulses[i] = (math.exp(-ph * 7.5) - 0.13) + 0.08 * noise[i]

    f1 = bandpass(pulses, lambda i: 680.0 - 300.0 * (i / n), 4.0)
    f2 = bandpass(pulses, lambda i: 1180.0 - 520.0 * (i / n), 5.0)

    out = [0.0] * n
    boom_ph = 0.0
    for i in range(n):
        t = i / RATE
        u = i / n

        # 1. Explosive mist burst boom (first 240ms)
        bf = 42.0 + 150.0 * math.exp(-t * 16.0)
        boom_ph += 2.0 * math.pi * bf / RATE
        boom = (math.sin(boom_ph) * 0.8 + pop_noise[i] * 1.4) * math.exp(-t * 10.5)

        # 2. Falling groan/wail
        groan_env = min(1.0, t / 0.025) * math.exp(-max(0.0, t - 0.04) * 3.8)
        groan = math.tanh((f1[i] * 1.5 + f2[i] * 0.9) * 3.2) * groan_env * 0.72

        # 3. Sizzling purple-red mist puff dissipating across 0.04s -> 0.62s
        mist_env = min(1.0, max(0.0, t - 0.02) / 0.05) * math.exp(-max(0.0, t - 0.07) * 4.2)
        mist = hiss_sweep[i] * mist_env * 1.15

        mix = boom * 0.82 + groan + mist
        if u > 0.82:
            mix *= max(0.0, (1.0 - u) / 0.18)
        out[i] = math.tanh(mix * 1.85)

    save_wav("enemy_death.wav", out, peak=0.90)


if __name__ == "__main__":
    make_sword_crunch()
    make_enemy_death()
