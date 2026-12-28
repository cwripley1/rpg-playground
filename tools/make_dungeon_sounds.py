#!/usr/bin/env python3
"""Generates synthesized dungeon puzzle and boss sound effects from scratch
(pure Python stdlib) into art/sfx/:
    python3 tools/make_dungeon_sounds.py

Produces:
  - stone_grind.wav   heavy mossy stone sliding / plate sinking / turning stone
  - puzzle_chime.wav  clear rising confirmation chime when a puzzle or door solves
  - pillar_thud.wav   deep earthen stone thud when crystal pillars raise/lower
  - crystal_ping.wav  bright crystalline ping when a root crystal is struck
  - clang.wav         metallic stone deflection when sword hits the Warden's armor
  - warden_stomp.wav  heavy subterranean stomp shockwave
  - warp_chime.wav    warm ethereal ascending chord for the Rootstone warp pad
  - door_reveal.wav   bouncy, cheerful tune for a far-off door opening (Room 1's root door)

Each sound can be made on its own, e.g. python3 tools/make_dungeon_sounds.py door_reveal
"""
import sys
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "art" / "sfx"
OUT.mkdir(parents=True, exist_ok=True)


def bandpass(samples, center_fn, q):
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
    mean = sum(samples) / max(1, len(samples))
    centered = [s - mean for s in samples]
    max_abs = max((abs(s) for s in centered), default=1.0) or 1.0
    scale = peak / max_abs
    pcm = bytearray()
    for s in centered:
        v = max(-1.0, min(1.0, s * scale))
        pcm += struct.pack("<h", int(v * 32767))
    path = OUT / name
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm)
    print(f"Wrote {path.name}: {len(samples)/RATE:.2f}s")


def make_stone_grind():
    rng = random.Random(101)
    n = int(0.34 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    grit_lo = bandpass(noise, lambda i: 165.0 + 40.0 * math.sin(i / 600.0), 2.2)
    grit_mid = bandpass(noise, lambda i: 520.0 - 140.0 * (i / n), 1.8)
    out = []
    for i in range(n):
        t = i / RATE
        u = i / max(1, n - 1)
        env = min(1.0, t / 0.03) * (1.0 - max(0.0, (u - 0.65) / 0.35))
        rumble = math.sin(2.0 * math.pi * (68.0 + 10.0 * math.sin(t * 28.0)) * t) * 0.45
        sig = (grit_lo[i] * 1.9 + grit_mid[i] * 0.9 + rumble) * env
        out.append(math.tanh(sig * 1.8))
    save_wav("stone_grind.wav", out, peak=0.82)


def make_puzzle_chime():
    # Classic bright 4-note secret/puzzle solved chime: G5 -> B5 -> D6 -> G6
    notes = [(784.0, 0.09), (988.0, 0.09), (1175.0, 0.11), (1568.0, 0.48)]
    total = int(sum(d for _, d in notes) * RATE)
    out = [0.0] * total
    cursor = 0
    for freq, dur in notes:
        # Let each note ring past its step slightly for lush overlap
        ring = int(min(dur + 0.25, (total - cursor) / RATE) * RATE)
        for i in range(ring):
            t = i / RATE
            env = min(1.0, t / 0.008) * math.exp(-t * (6.5 if dur < 0.2 else 4.2))
            val = (
                0.62 * math.sin(2.0 * math.pi * freq * t)
                + 0.26 * math.sin(4.0 * math.pi * freq * t) * math.exp(-t * 8.0)
                + 0.12 * math.sin(6.0 * math.pi * freq * t) * math.exp(-t * 14.0)
            ) * env
            if cursor + i < total:
                out[cursor + i] += val
        cursor += int(dur * RATE)
    save_wav("puzzle_chime.wav", out, peak=0.86)


def make_pillar_thud():
    rng = random.Random(202)
    n = int(0.28 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    rock = bandpass(noise, lambda i: 380.0 - 200.0 * (i / n), 1.5)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = 48.0 + 95.0 * math.exp(-t * 26.0)
        ph += 2.0 * math.pi * f / RATE
        boom = math.sin(ph) * math.exp(-t * 11.0)
        crack = rock[i] * math.exp(-t * 18.0) * 1.4
        out.append(math.tanh((boom * 1.4 + crack) * 1.8))
    save_wav("pillar_thud.wav", out, peak=0.90)


def make_crystal_ping():
    n = int(0.42 * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.004) * math.exp(-t * 7.5)
        shimmer = 1.0 + 0.006 * math.sin(2.0 * math.pi * 12.0 * t)
        sig = (
            0.55 * math.sin(2.0 * math.pi * 1318.5 * shimmer * t)
            + 0.35 * math.sin(2.0 * math.pi * 1975.5 * t) * math.exp(-t * 4.0)
            + 0.22 * math.sin(2.0 * math.pi * 2637.0 * t) * math.exp(-t * 9.0)
        ) * env
        out.append(sig)
    save_wav("crystal_ping.wav", out, peak=0.86)


def make_clang():
    rng = random.Random(303)
    n = int(0.26 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    spark = bandpass(noise, 3400.0, 2.5)
    out = []
    # Inharmonic metallic/stone deflection partials
    freqs = [(880.0, 0.55, 16.0), (1410.0, 0.45, 19.0), (2315.0, 0.35, 24.0), (3190.0, 0.22, 32.0)]
    for i in range(n):
        t = i / RATE
        attack = min(1.0, t / 0.003)
        sig = spark[i] * math.exp(-t * 55.0) * 1.6
        for f, amp, dec in freqs:
            sig += amp * math.sin(2.0 * math.pi * f * t) * math.exp(-t * dec)
        out.append(math.tanh(sig * attack * 1.9))
    save_wav("clang.wav", out, peak=0.90)


def make_warden_stomp():
    rng = random.Random(404)
    n = int(0.46 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    crumble = bandpass(noise, lambda i: 460.0 - 280.0 * (i / n), 1.3)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = 36.0 + 110.0 * math.exp(-t * 20.0)
        ph += 2.0 * math.pi * f / RATE
        sub = math.sin(ph) * math.exp(-t * 7.2)
        debris = crumble[i] * math.exp(-t * 10.5) * 1.5
        out.append(math.tanh((sub * 1.6 + debris) * 2.1))
    save_wav("warden_stomp.wav", out, peak=0.94)


def make_warp_chime():
    n = int(0.85 * RATE)
    out = []
    base = [392.0, 493.88, 587.33, 784.0, 987.77]
    for i in range(n):
        t = i / RATE
        u = i / max(1, n - 1)
        sweep = 1.0 + 0.5 * (u ** 1.4)
        env = min(1.0, t / 0.05) * math.exp(-max(0.0, t - 0.15) * 3.0)
        sig = 0.0
        for idx, f in enumerate(base):
            wob = 1.0 + 0.01 * math.sin(2.0 * math.pi * (6.0 + idx) * t)
            sig += math.sin(2.0 * math.pi * f * sweep * wob * t) / len(base)
        out.append(sig * env)
    save_wav("warp_chime.wav", out, peak=0.86)


def make_door_reveal():
    # An original, bouncy major-key tune: a skipping run up, a little turn, and a held top
    # note with a sparkle. Plucked bell notes over a soft low root, about 1.7 seconds.
    # (freq Hz, start s, length s, loudness)
    C5, D5, E5, G5, A5, C6, D6, E6, G6 = 523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.5, 1567.98
    tune = [
        (C5, 0.00, 0.12, 0.8), (E5, 0.10, 0.12, 0.8), (G5, 0.20, 0.12, 0.85),
        (E5, 0.30, 0.10, 0.7), (A5, 0.40, 0.12, 0.85), (C6, 0.50, 0.16, 0.9),
        (D6, 0.68, 0.10, 0.8), (C6, 0.78, 0.10, 0.75), (E6, 0.88, 0.80, 1.0),
        (G6, 0.88, 0.80, 0.45),
    ]
    bass = [(130.81, 0.00, 0.45, 0.5), (174.61, 0.40, 0.45, 0.5), (196.0, 0.86, 0.85, 0.55)]
    total = int(1.75 * RATE)
    out = [0.0] * total

    def pluck(freq, start, length, loud, bright):
        s0 = int(start * RATE)
        ring = int(min(length + 0.35, total / RATE - start) * RATE)
        for i in range(ring):
            t = i / RATE
            env = min(1.0, t / 0.006) * math.exp(-t * (3.2 if length > 0.5 else 7.5))
            val = (
                math.sin(2.0 * math.pi * freq * t)
                + bright * 0.35 * math.sin(4.0 * math.pi * freq * t) * math.exp(-t * 9.0)
                + bright * 0.15 * math.sin(6.0 * math.pi * freq * t) * math.exp(-t * 16.0)
            )
            if s0 + i < total:
                out[s0 + i] += val * env * loud

    for f, st, ln, ld in tune:
        pluck(f, st, ln, ld, 1.0)
    for f, st, ln, ld in bass:
        pluck(f, st, ln, ld * 0.6, 0.2)
    # A sparkle of quick high notes over the last held note.
    rng = random.Random(707)
    for k in range(7):
        pluck(rng.choice([C6 * 2, E6 * 2, G6 * 2]), 0.95 + k * 0.07, 0.05, 0.18, 0.0)
    # Gentle fade at the very end so it never clicks.
    for i in range(total):
        u = i / total
        if u > 0.9:
            out[i] *= (1.0 - u) / 0.1
    save_wav("door_reveal.wav", out, peak=0.80)


ALL = {
    "stone_grind": make_stone_grind,
    "puzzle_chime": make_puzzle_chime,
    "pillar_thud": make_pillar_thud,
    "crystal_ping": make_crystal_ping,
    "clang": make_clang,
    "warden_stomp": make_warden_stomp,
    "warp_chime": make_warp_chime,
    "door_reveal": make_door_reveal,
}


if __name__ == "__main__":
    for name in (sys.argv[1:] or ALL):
        ALL[name]()
