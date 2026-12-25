#!/usr/bin/env python3
"""Makes art/sfx/book_beep.wav, the short reward beep when a book is picked up:
two quick rising notes. Made from scratch, so it needs no credit line.
    python3 tools/make_reward_sound.py"""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "art" / "sfx" / "book_beep.wav"


def note(freq, seconds):
    count = int(RATE * seconds)
    samples = []
    for i in range(count):
        t = i / RATE
        fade = min(1.0, i / 200) * (1 - i / count) ** 1.5     # quick start, soft end
        v = 0.6 * math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t)
        samples.append(int(max(-1.0, min(1.0, v * fade)) * 0.45 * 32767))
    return samples


samples = note(988, 0.07) + note(1480, 0.14)        # B5, then F#6
with wave.open(str(OUT), "wb") as f:
    f.setnchannels(1)
    f.setsampwidth(2)
    f.setframerate(RATE)
    f.writeframes(b"".join(struct.pack("<h", s) for s in samples))
print("Wrote", OUT)
