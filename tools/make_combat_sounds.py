#!/usr/bin/env python3
"""Generates all custom synthesized combat and attack WAV sound effects from scratch
(pure Python stdlib, no numpy required) into art/sfx/:
    python3 tools/make_combat_sounds.py

Produces:
  - grunt.wav, grunt_2.wav, grunt_3.wav   (varied "HYAH!" / "HAH!" / "EYAH!" attack shouts)
  - swish.wav                             (crisp steel blade whoosh)
  - sword_crunch.wav, sword_crunch_2.wav  (extra-crunchy multi-grain armor/bone impact hits)
  - enemy_death.wav                       (explosive mist burst + falling groan + sizzle)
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


def highpass(samples, cutoff):
    """Simple one-pole high-pass filter to crisp up transients and remove DC bias."""
    rc = 1.0 / (2.0 * math.pi * cutoff)
    dt = 1.0 / RATE
    alpha = rc / (rc + dt)
    out = [0.0] * len(samples)
    prev_x = prev_y = 0.0
    for i, x in enumerate(samples):
        y = alpha * (prev_y + x - prev_x)
        prev_x, prev_y = x, y
        out[i] = y
    return out


def save_wav(name, samples, peak=0.92):
    # Remove any tiny DC offset before normalizing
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
    print(f"wrote {path.name}: {len(samples)} frames ({len(samples)/RATE:.2f}s)")


def _make_shout(name, seed, dur, pitch_fn, formants, breath_dur=0.045, grit=2.5, vibrato=0.018):
    """Synthesizes a crisp, energetic young-hero melee shout using a Rosenberg glottal pulse,
    subtle pitch vibrato/jitter, breathy 'h'/'y' consonant onset, and 4 tuned vocal formants."""
    rng = random.Random(seed)
    n = int(dur * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]

    # Rosenberg-inspired bright glottal source with natural breath aspiration & micro-rasp
    glottal = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / RATE
        u = i / max(1, n - 1)
        f0 = pitch_fn(u)
        # Subtle expressive vibrato + natural organic vocal jitter
        f0 *= 1.0 + vibrato * math.sin(2.0 * math.pi * 8.5 * t) * min(1.0, t / 0.08)
        f0 *= 1.0 + 0.006 * rng.uniform(-1.0, 1.0)
        ph = (ph + f0 / RATE) % 1.0
        # Open phase 0..0.42 (smooth rise), sharp closure 0.42..0.58 (bright harmonics!), rest closed
        if ph < 0.42:
            g = 0.5 * (1.0 - math.cos(math.pi * ph / 0.42))
        elif ph < 0.58:
            g = math.cos(math.pi * (ph - 0.42) / 0.32)
        else:
            g = 0.0
        # Blend in slight breathy air noise (heavier during initial 'h' onset)
        asp = 0.35 * math.exp(-t / max(0.01, breath_dur)) + 0.06
        glottal[i] = (g - 0.25) + asp * noise[i]

    # Sum 4 vocal tract formants (can sweep over time for 'yah' / 'eyah' glide!)
    voice = [0.0] * n
    for f_fn, q, gain in formants:
        band = bandpass(glottal, f_fn, q)
        for i in range(n):
            voice[i] += band[i] * gain

    # Add crisp high 'h' / 'y' consonant burst at the very front so it punches cleanly on phones
    h_burst = bandpass(noise, lambda i: 2600.0 - 900.0 * (i / n), 1.6)

    vmax = max((abs(s) for s in voice), default=1.0) or 1.0
    out = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / max(1, n - 1)
        attack = min(1.0, t / 0.012)
        release = math.exp(-max(0.0, u - 0.48) * 5.2) if u > 0.48 else 1.0
        if u > 0.88:
            release *= max(0.0, (1.0 - u) / 0.12)
        # Expressive shout grit (asymmetric soft clipping for rich odd/even vocal harmonics)
        v = (voice[i] / vmax) * grit
        shaped = math.tanh(v + 0.18 * v * v) * attack * release
        cons = h_burst[i] * math.exp(-t / max(0.012, breath_dur * 0.72)) * 0.55
        out[i] = math.tanh((shaped + cons) * 1.45)

    save_wav(name, highpass(out, 110.0), peak=0.90)


def make_grunts():
    # 1. "HYAH!" — crisp bright upward glide into a fierce heroic 'ah'
    _make_shout(
        "grunt.wav", seed=11, dur=0.29,
        pitch_fn=lambda u: 295.0 + 135.0 * min(1.0, u / 0.22) - 120.0 * max(0.0, (u - 0.56) / 0.44),
        formants=[
            (lambda i: 460.0 + 420.0 * min(1.0, (i / RATE) / 0.055), 4.5, 1.05),   # F1: i -> ah
            (lambda i: 2050.0 - 720.0 * min(1.0, (i / RATE) / 0.065), 6.0, 0.82),  # F2: y-glide -> ah
            (lambda i: 2750.0, 8.0, 0.40),                                         # F3: singer brilliance
            (lambda i: 3650.0, 9.0, 0.18),                                         # F4: crisp edge
        ],
        breath_dur=0.042, grit=2.7, vibrato=0.018,
    )
    # 2. "HAH!" — short snappy upward bark for rapid slashes
    _make_shout(
        "grunt_2.wav", seed=23, dur=0.23,
        pitch_fn=lambda u: 325.0 + 145.0 * min(1.0, u / 0.18) - 140.0 * max(0.0, (u - 0.52) / 0.48),
        formants=[
            (lambda i: 840.0, 4.2, 1.1),
            (lambda i: 1320.0, 5.8, 0.78),
            (lambda i: 2680.0, 7.5, 0.42),
            (lambda i: 3550.0, 9.0, 0.18),
        ],
        breath_dur=0.048, grit=2.9, vibrato=0.014,
    )
    # 3. "EYAH!" — energetic leaping two-part shout
    _make_shout(
        "grunt_3.wav", seed=37, dur=0.31,
        pitch_fn=lambda u: (
            270.0 + 190.0 * ((u / 0.30) ** 0.75) if u < 0.30
            else 460.0 - 155.0 * max(0.0, (u - 0.50) / 0.50)
        ),
        formants=[
            (lambda i: 520.0 + 380.0 * min(1.0, (i / RATE) / 0.085), 4.6, 1.0),
            (lambda i: 1920.0 - 630.0 * min(1.0, (i / RATE) / 0.095), 5.6, 0.80),
            (lambda i: 2800.0, 8.2, 0.44),
            (lambda i: 3750.0, 9.5, 0.20),
        ],
        breath_dur=0.036, grit=2.6, vibrato=0.022,
    )


def make_swish():
    """Sharper, punchier steel blade air-slice whoosh (~0.24s)."""
    rng = random.Random(55)
    n = int(0.24 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]

    # Dual sweep: weighty lower air rush + bright steel edge whistle
    body_air = bandpass(noise, lambda i: 520.0 + 1950.0 * (math.sin(math.pi * (i / n) ** 0.78) ** 1.6), 1.9)
    steel_edge = bandpass(noise, lambda i: 1650.0 + 3800.0 * (math.sin(math.pi * (i / n) ** 0.72) ** 2.0), 3.0)

    out = [0.0] * n
    for i in range(n):
        u = i / max(1, n - 1)
        env = (math.sin(math.pi * (u ** 0.68)) ** 1.35)
        sig = body_air[i] * 1.15 + steel_edge[i] * 0.92
        out[i] = math.tanh(sig * env * 2.4)
    save_wav("swish.wav", highpass(out, 180.0), peak=0.90)


def _make_extra_crunch(name, seed, crack_times, base_pitch=235.0, crush_step=4, bits=56.0):
    """Visceral, extra-crunchy armor/bone sword impact (~0.27s) designed to pop clearly
    even on small phone speakers: sharp transient snap, 6 staggered bit-crushed crackle pops,
    grit-saturated low-mid punch, and brief metallic ring bite."""
    rng = random.Random(seed)
    n = int(0.27 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]

    # Crisp multi-band crackle filters
    snap_hi = bandpass(noise, lambda i: 4600.0 - 1800.0 * (i / n), 1.6)
    crunch_mid = bandpass(noise, lambda i: 2350.0 - 1150.0 * (i / n), 1.35)
    crunch_lo = bandpass(noise, lambda i: 880.0 - 420.0 * (i / n), 1.55)

    out = [0.0] * n
    thump_ph = 0.0
    ring1_ph = 0.0
    ring2_ph = 0.0
    held = 0.0

    for i in range(n):
        t = i / RATE
        u = i / max(1, n - 1)

        # 1. Instant blade-crack transient spike in first 16ms (makes hit feel lethal & snappy!)
        transient = (snap_hi[i] * 2.8 + noise[i] * 1.1) * math.exp(-t * 145.0)

        # 2. Staggered sharp micro-cracks (reads unmistakably as "CRUNCH!" not smooth hiss!)
        crackle_env = 0.0
        for ct, amp, decay in crack_times:
            dt = t - ct
            if dt >= 0.0:
                crackle_env += amp * math.exp(-dt * decay)
        raw_crunch = (crunch_lo[i] * 1.25 + crunch_mid[i] * 2.15 + snap_hi[i] * 1.15) * crackle_env

        # Sample-and-hold + light quantization grit for extra crispy bone/armor texture
        if i % crush_step == 0:
            held = round(raw_crunch * bits) / bits
        crispy = raw_crunch * 0.42 + held * 0.58

        # 3. Heavy mid-bass punch with harmonic saturation so phone speakers feel the weight
        f_thump = 56.0 + (base_pitch - 56.0) * math.exp(-t * 30.0)
        thump_ph += 2.0 * math.pi * f_thump / RATE
        thump_raw = math.sin(thump_ph) * math.exp(-t * 19.0)
        thump = math.tanh(thump_raw * 2.9 + 0.35 * thump_raw * abs(thump_raw))

        # 4. Crisp steel-armor bite shimmer
        ring1_ph += 2.0 * math.pi * 1340.0 / RATE
        ring2_ph += 2.0 * math.pi * 2190.0 / RATE
        ring = (math.sin(ring1_ph) * 0.6 + math.sin(ring2_ph) * 0.4) * math.exp(-t * 42.0)

        # Mix & aggressively shape for big crunchy punch
        mix = transient * 0.92 + crispy * 1.32 + thump * 0.78 + ring * 0.22
        if i < 24:
            mix *= i / 24.0
        if u > 0.72:
            mix *= max(0.0, (1.0 - u) / 0.28)
        # Hard-knee tanh saturation gives explosive crunchy density without digital harshness
        out[i] = math.tanh(mix * 3.1)

    save_wav(name, highpass(out, 65.0), peak=0.94)


def make_enemy_death():
    """Dramatic enemy defeat sound: wet crunch burst, dropping monstrous groan, and mist hiss (~0.62s)."""
    rng = random.Random(108)
    n = int(0.62 * RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]

    hiss_sweep = bandpass(noise, lambda i: 2200.0 * ((1.0 - i / n) ** 1.3) + 320.0, 1.4)
    pop_noise = bandpass(noise, lambda i: 650.0 * math.exp(-(i / RATE) * 14.0) + 180.0, 1.2)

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

        bf = 42.0 + 150.0 * math.exp(-t * 16.0)
        boom_ph += 2.0 * math.pi * bf / RATE
        boom = (math.sin(boom_ph) * 0.8 + pop_noise[i] * 1.4) * math.exp(-t * 10.5)

        groan_env = min(1.0, t / 0.025) * math.exp(-max(0.0, t - 0.04) * 3.8)
        groan = math.tanh((f1[i] * 1.5 + f2[i] * 0.9) * 3.2) * groan_env * 0.72

        mist_env = min(1.0, max(0.0, t - 0.02) / 0.05) * math.exp(-max(0.0, t - 0.07) * 4.2)
        mist = hiss_sweep[i] * mist_env * 1.15

        mix = boom * 0.82 + groan + mist
        if u > 0.82:
            mix *= max(0.0, (1.0 - u) / 0.18)
        out[i] = math.tanh(mix * 1.85)

    save_wav("enemy_death.wav", out, peak=0.90)


if __name__ == "__main__":
    make_grunts()
    make_swish()
    _make_extra_crunch(
        "sword_crunch.wav", seed=42,
        crack_times=[
            (0.000, 1.15, 58.0),
            (0.020, 0.88, 66.0),
            (0.044, 0.78, 56.0),
            (0.074, 0.62, 52.0),
            (0.112, 0.45, 48.0),
            (0.156, 0.28, 44.0),
        ],
        base_pitch=235.0, crush_step=4, bits=28.0,
    )
    _make_extra_crunch(
        "sword_crunch_2.wav", seed=99,
        crack_times=[
            (0.000, 1.20, 62.0),
            (0.017, 0.92, 60.0),
            (0.039, 0.82, 54.0),
            (0.068, 0.65, 50.0),
            (0.104, 0.42, 46.0),
            (0.148, 0.30, 42.0),
        ],
        base_pitch=210.0, crush_step=5, bits=24.0,
    )
    make_enemy_death()
