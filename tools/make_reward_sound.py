#!/usr/bin/env python3
"""Makes the reward sounds in art/sfx/, from scratch, so they need no credit line:
    python3 tools/make_reward_sound.py
book_beep.wav     a short beep when a book is picked up: two quick rising notes
chest_fanfare.wav a little celebration when a chest opens, about four seconds long:
                  a rising run of four notes, a chord, two lead-in notes, then a
                  bright chord that rings out. The game music pauses while it plays."""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "art" / "sfx"


def tone(freq, t):
    return 0.6 * math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t)


def note(freq, seconds, volume=0.45):
    count = int(RATE * seconds)
    samples = []
    for i in range(count):
        fade = min(1.0, i / 200) * (1 - i / count) ** 1.5     # quick start, soft end
        samples.append(volume * tone(freq, i / RATE) * fade)
    return samples


def chord(freqs, seconds, volume=0.3):
    count = int(RATE * seconds)
    samples = []
    for i in range(count):
        t = i / RATE
        fade = min(1.0, i / 300) * (1 - i / count) ** 2
        wobble = 1 + 0.004 * math.sin(2 * math.pi * 5.5 * t)   # a little shimmer
        samples.append(volume * fade * sum(tone(f * wobble, t) for f in freqs) / len(freqs))
    return samples


def save(name, samples):
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))
    print("Wrote", OUT / name)


save("book_beep.wav", note(988, 0.07) + note(1480, 0.14))                  # B5, then F#6
run = []
for freq in [523, 659, 784, 1047]:                                           # C5 E5 G5 C6
    run += note(freq, 0.11, 0.4)
fanfare = run + chord([523, 659, 784], 0.9)                                  # C major
fanfare += note(880, 0.12, 0.4) + note(988, 0.12, 0.4)                        # A5 B5
fanfare += chord([523, 659, 784, 1047, 1319], 2.4)                            # up to E6
save("chest_fanfare.wav", fanfare)
