#!/usr/bin/env python3
"""Generate retro RPG forest dungeon music (forest_dungeon.wav) using pure Python stdlib.

Inspired by Ocarina of Time's Forest Temple and classic 16/64-bit RPG forest zones:
- Seamless 19.2s loop at 22050 Hz, 16-bit mono PCM (D Dorian, 75 BPM, 6 bars of 4/4).
- Haunting echoing ocarina / wood-flute lead with soft delay taps.
- Mystic hollow marimba/kalimba arpeggio ostinato.
- Ethereal soft forest choir pad.
- Gentle deep frame-drum pulse.
"""

import math
import os
import wave
import struct

SR = 22050
BPM = 75.0
BEAT = 60.0 / BPM  # 0.8s per beat
BAR = BEAT * 4.0   # 3.2s per bar
BARS = 6
DUR = BAR * BARS   # 19.2s seamless loop
N = int(round(SR * DUR))

NOTE_MAP = {
    "D2": 73.42, "F2": 87.31, "G2": 98.00, "A2": 110.00, "B2": 123.47, "C3": 130.81,
    "D3": 146.83, "E3": 164.81, "F3": 174.61, "G3": 196.00, "A3": 220.00, "B3": 246.94,
    "C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "G4": 392.00, "A4": 440.00,
    "B4": 493.88, "C5": 523.25, "D5": 587.33, "E5": 659.25, "F5": 698.46, "G5": 783.99,
    "A5": 880.00,
}


def wrap_add(buf: list[float], start_idx: int, sample: float) -> None:
    buf[start_idx % N] += sample


def add_pad(buf: list[float], freq: float, t0: float, dur: float, amp: float) -> None:
    i0 = int(t0 * SR)
    length = int(dur * SR)
    fade = min(int(0.55 * SR), length // 3)
    for k in range(length):
        t = k / SR
        if k < fade:
            env = 0.5 - 0.5 * math.cos(math.pi * k / fade)
        elif k > length - fade:
            rem = length - k
            env = 0.5 - 0.5 * math.cos(math.pi * rem / fade)
        else:
            env = 1.0
        # Soft breathy choir/organ blend (fundamental + gentle octave & fifth shimmer)
        w = (
            math.sin(2.0 * math.pi * freq * t) * 0.72
            + math.sin(2.0 * math.pi * (freq * 1.003) * t) * 0.28
            + math.sin(2.0 * math.pi * (freq * 2.0) * t) * 0.12
        )
        wrap_add(buf, i0 + k, w * env * amp)


def add_marimba(buf: list[float], freq: float, t0: float, amp: float) -> None:
    """Hollow woody marimba/kalimba pluck with fast decay."""
    i0 = int(t0 * SR)
    length = int(0.65 * SR)
    for k in range(length):
        t = k / SR
        attack = min(1.0, t / 0.004)
        env = attack * math.exp(-t * 7.8)
        env_over = attack * math.exp(-t * 22.0)
        w = (
            math.sin(2.0 * math.pi * freq * t) * env
            + math.sin(2.0 * math.pi * freq * 3.98 * t) * 0.16 * env_over
        )
        wrap_add(buf, i0 + k, w * amp)


def add_ocarina(buf: list[float], freq: float, t0: float, dur: float, amp: float) -> None:
    """Haunting hollow ocarina / wood-flute note with subtle vibrato & breathy transient."""
    i0 = int(t0 * SR)
    length = int((dur + 0.18) * SR)
    phase = 0.0
    for k in range(length):
        t = k / SR
        attack = min(1.0, t / 0.065)
        if t < dur:
            env = attack * (0.88 + 0.12 * math.exp(-t * 3.0))
        else:
            env = attack * math.exp(-(t - dur) * 14.0)
        vib_depth = 0.006 * min(1.0, t / 0.22)
        inst_freq = freq * (1.0 + vib_depth * math.sin(2.0 * math.pi * 5.2 * t))
        phase += 2.0 * math.pi * inst_freq / SR
        w = math.sin(phase) * 0.86 + math.sin(2.0 * phase) * 0.10 + math.sin(3.0 * phase) * 0.04
        wrap_add(buf, i0 + k, w * env * amp)


def add_frame_drum(buf: list[float], t0: float, amp: float, high: bool = False) -> None:
    i0 = int(t0 * SR)
    length = int(0.28 * SR)
    f0 = 135.0 if high else 88.0
    f1 = 78.0 if high else 46.0
    phase = 0.0
    for k in range(length):
        t = k / SR
        f = f1 + (f0 - f1) * math.exp(-t * 28.0)
        phase += 2.0 * math.pi * f / SR
        env = min(1.0, t / 0.005) * math.exp(-t * (22.0 if high else 13.0))
        wrap_add(buf, i0 + k, math.sin(phase) * env * amp)


def main() -> None:
    dry = [0.0] * N
    lead = [0.0] * N

    # Chord progression (D Dorian mystical forest temple feel):
    # Bar 0: Dm | Bar 1: C | Bar 2: G/B -> G | Bar 3: Dm | Bar 4: F | Bar 5: Em7 -> A(sus)
    chords = [
        (["D3", "A3", "F4"], ["D3", "A3", "D4", "F4", "E4", "D4", "A3", "F3"]),
        (["C3", "G3", "E4"], ["C3", "G3", "C4", "E4", "D4", "C4", "G3", "E3"]),
        (["G2", "D3", "B3"], ["G2", "D3", "G3", "B3", "A3", "B3", "D4", "G3"]),
        (["D3", "A3", "F4"], ["D3", "A3", "C4", "F4", "A4", "F4", "D4", "A3"]),
        (["F2", "C3", "A3"], ["F2", "C3", "F3", "A3", "G3", "A3", "C4", "F3"]),
        (["A2", "E3", "C4"], ["A2", "E3", "G3", "B3", "E4", "B3", "G3", "E3"]),
    ]

    for b_idx, (pad_notes, arp_notes) in enumerate(chords):
        t_bar = b_idx * BAR
        for n in pad_notes:
            add_pad(dry, NOTE_MAP[n], t_bar, BAR + 0.35, 0.075)
        for s_idx, n in enumerate(arp_notes):
            # Syncopated hollow marimba pattern
            t_note = t_bar + s_idx * (BEAT * 0.5)
            accent = 0.145 if s_idx in (0, 3, 6) else 0.095
            add_marimba(dry, NOTE_MAP[n], t_note, accent)
        # Soft echoing temple drum pulse
        add_frame_drum(dry, t_bar, 0.18, high=False)
        add_frame_drum(dry, t_bar + BEAT * 2.5, 0.11, high=True)
        add_frame_drum(dry, t_bar + BEAT * 3.5, 0.09, high=True)

    # Haunting ocarina / wood-flute melody (beat positions in bars)
    melody = [
        # Bar 0: mysterious ascending call
        (0.0, "A4", 1.2), (1.5, "D5", 1.0), (2.5, "E5", 0.7), (3.25, "F5", 0.7),
        # Bar 1: drifting answer
        (4.0, "E5", 1.8), (6.0, "C5", 0.9), (7.0, "D5", 0.9),
        # Bar 2: Dorian lift (B4 natural!)
        (8.0, "B4", 1.5), (9.75, "G4", 0.8), (10.75, "A4", 1.1),
        # Bar 3: echoing forest phrase
        (12.0, "D5", 1.4), (13.5, "F5", 0.9), (14.5, "A5", 1.3),
        # Bar 4: gentle sigh down
        (16.0, "G5", 1.1), (17.25, "F5", 0.8), (18.25, "E5", 1.6),
        # Bar 5: unresolved cadence back into Bar 0
        (20.0, "E5", 1.3), (21.5, "C5", 0.9), (22.5, "B4", 0.8), (23.25, "A4", 0.7),
    ]
    for beat_pos, note, dur_beats in melody:
        add_ocarina(lead, NOTE_MAP[note], beat_pos * BEAT, dur_beats * BEAT, 0.24)

    # Circular delay/echo on the ocarina for cavernous Forest Temple ambience
    delay1 = int(0.375 * BEAT * SR)  # dotted 8th
    delay2 = int(0.75 * BEAT * SR)
    delay3 = int(1.125 * BEAT * SR)
    out = [0.0] * N
    for i in range(N):
        echo = (
            lead[(i - delay1) % N] * 0.36
            + lead[(i - delay2) % N] * 0.19
            + lead[(i - delay3) % N] * 0.09
        )
        out[i] = dry[i] + lead[i] + echo

    # Gentle low-pass smoothing for warm retro N64/SNES tone
    prev = 0.0
    for i in range(N):
        prev = prev + 0.42 * (out[i] - prev)
        out[i] = prev

    peak = max(abs(x) for x in out) or 1.0
    gain = 0.78 / peak

    os.makedirs("art/music", exist_ok=True)
    path = "art/music/forest_dungeon.wav"
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        frames = bytearray()
        for x in out:
            s = max(-32767, min(32767, int(round(x * gain * 32767.0))))
            frames.extend(struct.pack("<h", s))
        wf.writeframes(bytes(frames))
    print(f"Wrote {path}: {DUR:.2f}s, {os.path.getsize(path)} bytes")


if __name__ == "__main__":
    main()
