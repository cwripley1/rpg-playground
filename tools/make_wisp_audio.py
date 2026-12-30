#!/usr/bin/env python3
"""Generates audio assets for Kit the wisp using pure Python stdlib:
  - art/sfx/kit_listen.wav      (high-pitched two-syllable "Lis-ten!" chime voice)
  - art/sfx/wisp_ambient.wav    (soft ethereal WC3-inspired periodic wisp noise)
  - art/music/wisp_theme.wav    (simple serene Night Elf-inspired harp/flute loop)
"""
import math
import os
import random
import struct
import wave

RATE = 22050


def write_wav(path, samples, sr=RATE):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max((abs(s) for s in samples), default=1.0)
    scale = (0.88 / peak) if peak > 0.88 else 1.0
    data = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * scale))
        data.extend(struct.pack("<h", int(v * 32767.0)))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(data)
    print(f"wrote {path} ({len(samples)/sr:.2f}s, {os.path.getsize(path)} bytes)")


def biquad_bandpass(samples, freq, q, sr=RATE):
    """Simple constant-skirt bandpass filter for vowel formant shaping."""
    w0 = 2.0 * math.pi * max(20.0, min(sr * 0.45, freq)) / sr
    alpha = math.sin(w0) / (2.0 * q)
    b0 = alpha
    b1 = 0.0
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * math.cos(w0)
    a2 = 1.0 - alpha
    b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
    x1 = x2 = y1 = y2 = 0.0
    out = [0.0] * len(samples)
    for i, x in enumerate(samples):
        y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, x
        y2, y1 = y1, y
        out[i] = y
    return out


def mix_formants(exc, formants):
    out = [0.0] * len(exc)
    for freq, q, gain in formants:
        bp = biquad_bandpass(exc, freq, q)
        for i in range(len(out)):
            out[i] += bp[i] * gain
    return out


def make_listen():
    """High-pitched, friendly two-syllable 'Lis-ten!' voice clip."""
    rng = random.Random(7)
    dur = 0.46
    n = int(RATE * dur)
    out = [0.0] * n

    # Pitch contour: gentle high lilt up on 'Lis', bright lift on 'ten!'
    phase = 0.0
    exc_l_i = [0.0] * n
    exc_e_n = [0.0] * n
    noise_s = [0.0] * n

    for i in range(n):
        t = i / RATE
        if t < 0.16:
            f0 = 560.0 + (t / 0.16) * 140.0
        elif t < 0.24:
            f0 = 660.0
        else:
            u = min(1.0, (t - 0.24) / 0.22)
            f0 = 690.0 + math.sin(u * math.pi * 0.72) * 195.0
        phase += 2.0 * math.pi * f0 / RATE
        # Soft glottal pulse + delicate breath
        glottal = (math.sin(phase) + 0.55 * math.sin(2.0 * phase) + 0.28 * math.sin(3.0 * phase)
                   + 0.14 * math.sin(4.0 * phase)) * 0.45
        breath = rng.uniform(-1.0, 1.0) * 0.10

        # Syllable 1: 'l' (0.00-0.04) + 'ih' (0.02-0.16)
        if 0.0 <= t < 0.17:
            env = math.sin(min(1.0, t / 0.03) * math.pi * 0.5)
            if t > 0.11:
                env *= max(0.0, 1.0 - (t - 0.11) / 0.06)
            exc_l_i[i] = (glottal + breath) * env
        # Crisp soft 's' (0.13-0.21)
        if 0.13 <= t < 0.22:
            u = (t - 0.13) / 0.09
            env = math.sin(u * math.pi) * 0.30
            noise_s[i] = rng.uniform(-1.0, 1.0) * env
        # Light 't' puff + Syllable 2: 'eh-n!' (0.22-0.44)
        if 0.21 <= t < 0.45:
            u = (t - 0.21) / 0.24
            env = math.sin(min(1.0, u / 0.12) * math.pi * 0.5) * ((1.0 - u) ** 0.72)
            exc_e_n[i] = (glottal + breath * 1.2) * env

    lis = mix_formants(exc_l_i, [(480, 4.5, 1.2), (2180, 6.5, 0.9), (3050, 8.0, 0.4)])
    s_part = biquad_bandpass(noise_s, 4600, 2.2)
    ten = mix_formants(exc_e_n, [(620, 4.2, 1.15), (1860, 6.0, 0.95), (2780, 7.5, 0.45)])

    for i in range(n):
        t = i / RATE
        # Subtle airy sparkle bell tucked gently underneath
        sparkle = (math.sin(2.0 * math.pi * 1975.5 * t) * 0.06
                   + math.sin(2.0 * math.pi * 2637.0 * t) * 0.04) * math.exp(-t * 8.5)
        out[i] = (lis[i] + s_part[i] * 0.8 + ten[i] + sparkle) * 0.78
    write_wav("art/sfx/kit_listen.wav", out)


def make_wisp_ambient():
    """Soft, ethereal WC3-style wisp chime/warble."""
    dur = 1.65
    n = int(RATE * dur)
    out = [0.0] * n
    p1 = p2 = p3 = 0.0
    for i in range(n):
        t = i / RATE
        u = t / dur
        env = math.sin(min(1.0, u / 0.22) * math.pi * 0.5) * ((1.0 - u) ** 1.45)
        vib = 1.0 + 0.028 * math.sin(2.0 * math.pi * 5.2 * t)
        f1 = (659.25 + 88.0 * math.sin(u * math.pi)) * vib          # E5 gliding up softly
        f2 = f1 * 1.498                                               # warm fifth
        f3 = f1 * 2.005                                               # slight detuned shimmer
        p1 += 2.0 * math.pi * f1 / RATE
        p2 += 2.0 * math.pi * f2 / RATE
        p3 += 2.0 * math.pi * f3 / RATE
        tone = (math.sin(p1) * 0.52 + math.sin(p2) * 0.26 + math.sin(p3) * 0.16)
        swell = 0.65 + 0.35 * math.sin(2.0 * math.pi * 2.8 * t)
        out[i] = tone * env * swell * 0.42
    write_wav("art/sfx/wisp_ambient.wav", out)


def make_wisp_theme():
    """Simple, peaceful Night Elf-inspired harp & soft flute loop (~12s) in E Dorian."""
    dur = 12.0
    n = int(RATE * dur)
    out = [0.0] * n

    def add_harp(start_s, freq, amp=0.18, decay=2.8):
        start_i = int(start_s * RATE)
        length = int(2.2 * RATE)
        for k in range(length):
            idx = (start_i + k) % n
            t = k / RATE
            env = (1.0 - math.exp(-t * 160.0)) * math.exp(-t * decay)
            s = (math.sin(2.0 * math.pi * freq * t)
                 + 0.36 * math.sin(4.0 * math.pi * freq * t) * math.exp(-t * 3.0)
                 + 0.12 * math.sin(6.0 * math.pi * freq * t) * math.exp(-t * 5.0))
            out[idx] += s * env * amp

    def add_flute(start_s, note_dur, freq, amp=0.11):
        start_i = int(start_s * RATE)
        length = int(note_dur * RATE)
        ph = 0.0
        for k in range(length):
            idx = (start_i + k) % n
            t = k / RATE
            u = t / note_dur
            env = math.sin(min(1.0, u / 0.18) * math.pi * 0.5) * math.sin(min(1.0, (1.0 - u) / 0.25) * math.pi * 0.5)
            vib = 1.0 + 0.008 * math.sin(2.0 * math.pi * 4.8 * t) * min(1.0, t * 2.5)
            ph += 2.0 * math.pi * freq * vib / RATE
            s = math.sin(ph) + 0.18 * math.sin(2.0 * ph)
            out[idx] += s * env * amp

    # Soft ambient forest pad in E5/B4/E4
    for i in range(n):
        t = i / RATE
        sw = 0.72 + 0.28 * math.sin(2.0 * math.pi * t / dur)
        pad = (math.sin(2.0 * math.pi * 164.81 * t) * 0.055
               + math.sin(2.0 * math.pi * 246.94 * t) * 0.042
               + math.sin(2.0 * math.pi * 329.63 * t) * 0.025)
        out[i] += pad * sw

    # Elven harp arpeggio chords (E min -> C maj -> D maj -> B min), 3s per bar
    bars = [
        [329.63, 392.00, 493.88, 659.25, 493.88, 392.00],  # Em
        [261.63, 329.63, 392.00, 523.25, 392.00, 329.63],  # C
        [293.66, 369.99, 440.00, 587.33, 440.00, 369.99],  # D
        [246.94, 293.66, 369.99, 493.88, 369.99, 293.66],  # Bm
    ]
    for b_idx, notes in enumerate(bars):
        base_t = b_idx * 3.0
        for s_idx, f in enumerate(notes):
            add_harp(base_t + s_idx * 0.5, f, amp=0.145, decay=2.4)

    # Gentle haunting flute melody drifting over the harp
    melody = [
        (0.25, 1.4, 659.25),   # E5
        (1.75, 1.1, 739.99),   # F#5
        (3.25, 1.4, 783.99),   # G5
        (4.75, 1.1, 659.25),   # E5
        (6.25, 1.5, 587.33),   # D5
        (7.90, 1.0, 659.25),   # E5
        (9.25, 1.4, 587.33),   # D5
        (10.75, 1.1, 493.88),  # B4
    ]
    for start_s, nd, f in melody:
        add_flute(start_s, nd, f, amp=0.105)

    # Gentle soft limit
    write_wav("art/music/wisp_theme.wav", [s * 0.72 for s in out])


if __name__ == "__main__":
    make_listen()
    make_wisp_ambient()
    make_wisp_theme()
